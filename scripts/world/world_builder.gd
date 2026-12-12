class_name WorldBuilder
extends Node3D
## Builds a complete lit Alpine night environment: HDRI sky, moon, aurora, volumetric fog,
## terrain with collision, forest, rocks, village cabins, campfire, distant beacons and snowfall.

const PRESETS := {
	"village": {"hdri": "qwantani_night_puresky", "sky_energy": 0.35, "fog": 0.0035, "fog_color": Color(0.55, 0.66, 0.9),
		"moon_color": Color(0.55, 0.68, 1.0), "moon_energy": 1.5, "trees": 520, "hills": 34.0, "ridge": 18.0, "cabins": 9,
		"aurora": 0.7, "snow": 2500, "ambient": 0.55, "exposure": 1.25},
	"forest": {"hdri": "kloppenheim_02_puresky", "sky_energy": 0.4, "fog": 0.005, "fog_color": Color(0.5, 0.65, 0.85),
		"moon_color": Color(0.5, 0.66, 1.0), "moon_energy": 1.4, "trees": 1500, "hills": 42.0, "ridge": 24.0, "cabins": 0,
		"aurora": 1.4, "snow": 4500, "ambient": 0.55, "exposure": 1.25},
	"peak": {"hdri": "qwantani_moonrise_puresky", "sky_energy": 0.35, "fog": 0.003, "fog_color": Color(0.6, 0.65, 0.85),
		"moon_color": Color(0.7, 0.68, 1.0), "moon_energy": 1.5, "trees": 160, "hills": 80.0, "ridge": 60.0, "cabins": 0,
		"aurora": 0.8, "snow": 6000, "ambient": 0.55, "exposure": 1.25, "wind": 4.0},
	"citadel": {"hdri": "qwantani_night_puresky", "sky_energy": 0.3, "fog": 0.002, "fog_color": Color(0.5, 0.45, 0.95),
		"moon_color": Color(0.6, 0.7, 1.0), "moon_energy": 1.3, "trees": 60, "hills": 90.0, "ridge": 70.0, "cabins": 0,
		"aurora": 2.2, "snow": 7000, "ambient": 0.5, "exposure": 1.2, "wind": 6.0, "aurora_b": Color(0.8, 0.2, 1.0)},
	"dawn": {"hdri": "stierberg_sunrise", "sky_energy": 1.0, "fog": 0.002, "fog_color": Color(1.0, 0.75, 0.55),
		"moon_color": Color(1.0, 0.72, 0.45), "moon_energy": 2.2, "trees": 520, "hills": 34.0, "ridge": 18.0, "cabins": 9,
		"aurora": 0.0, "snow": 300, "ambient": 1.0, "exposure": 1.0, "sun": true},
}

var preset := "village"
var cfg: Dictionary
var env: Environment
var sun: DirectionalLight3D
var snow: GPUParticles3D
var beacons := {}
var _n_low := FastNoiseLite.new()
var _n_hill := FastNoiseLite.new()
var _n_ridge := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()

const NEAR_SIZE := 640.0
const NEAR_RES := 257
const FAR_SIZE := 7000.0
const FAR_RES := 301

func _init(p := "village") -> void:
	preset = p

func _ready() -> void:
	cfg = PRESETS.get(preset, PRESETS.village)
	rng.seed = hash(preset)
	_n_low.seed = 11; _n_low.frequency = 0.015
	_n_hill.seed = 23; _n_hill.frequency = 0.006; _n_hill.fractal_octaves = 5
	_n_ridge.seed = 37; _n_ridge.frequency = 0.0025; _n_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED; _n_ridge.fractal_octaves = 5
	_build_environment()
	_build_lights()
	_build_terrain()
	_build_far_mountains()
	_build_moon()
	if cfg.aurora > 0.0: _build_aurora()
	_scatter_trees()
	_scatter_rocks()
	if cfg.cabins > 0: _build_village()
	if preset == "citadel": _build_citadel(Vector3(0, 0, -128), 1.25)
	elif preset == "peak": _build_citadel(Vector3(35, 0, -260), 1.6)
	_build_snow()
	Game.settings_changed.connect(_apply_quality)
	_apply_quality()

# ------------------------------------------------------------------ heights
func play_mask(x: float, z: float) -> float:
	var d := Vector2(x / 46.0, (z + 34.0) / 78.0).length()
	return smoothstep(1.0, 2.3, d)

func height_at(x: float, z: float) -> float:
	var flat := play_mask(x, z)
	var gentle := _n_low.get_noise_2d(x, z) * 0.9 * (0.35 + flat)
	var hills := _n_hill.get_noise_2d(x, z) * 0.5 + 0.5
	hills = hills * hills * cfg.hills
	var ridge := _n_ridge.get_noise_2d(x, z) * 0.5 + 0.5
	ridge = pow(ridge, 2.2) * cfg.ridge
	return gentle + flat * (hills + ridge * flat)

func far_height(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var ring := smoothstep(300.0, 1400.0, r)
	var m := _n_ridge.get_noise_2d(x * 0.35, z * 0.35) * 0.5 + 0.5
	var big := pow(m, 1.6) * 520.0 + (_n_hill.get_noise_2d(x * 0.2, z * 0.2) * 0.5 + 0.5) * 160.0
	return lerp(-30.0, big, ring)

# ------------------------------------------------------------------ environment
func _build_environment() -> void:
	env = Environment.new()
	var sky := Sky.new()
	var hdri_path := "res://assets/hdri/%s.hdr" % cfg.hdri
	if cfg.get("sun", false):
		var pm := PanoramaSkyMaterial.new()
		if ResourceLoader.exists(hdri_path): pm.panorama = load(hdri_path)
		pm.energy_multiplier = cfg.sky_energy
		sky.sky_material = pm
	else:
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/night_sky.gdshader")
		if ResourceLoader.exists(hdri_path): sm.set_shader_parameter("panorama", load(hdri_path))
		sm.set_shader_parameter("energy", cfg.sky_energy * 2.2)
		sm.set_shader_parameter("tint", cfg.get("sky_tint", Color(0.5, 0.65, 1.0)))
		sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.sky_rotation = Vector3(0, deg_to_rad(110), 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = cfg.ambient
	env.ambient_light_sky_contribution = 0.6
	env.ambient_light_color = cfg.fog_color
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = cfg.exposure
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(1, 0.0); env.set_glow_level(2, 0.6); env.set_glow_level(3, 1.0); env.set_glow_level(4, 0.8); env.set_glow_level(5, 0.6)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = cfg.fog_color * 0.12
	env.fog_density = 0.0009
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.6
	env.fog_height = 30.0
	env.fog_height_density = 0.02
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = cfg.fog
	env.volumetric_fog_albedo = cfg.fog_color
	env.volumetric_fog_emission = cfg.fog_color * 0.002
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 120.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssr_enabled = false
	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_energy = 0.8
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	var cam_attr := CameraAttributesPractical.new()
	cam_attr.dof_blur_far_enabled = true
	cam_attr.dof_blur_far_distance = 260.0
	cam_attr.dof_blur_far_transition = 120.0
	cam_attr.dof_blur_amount = 0.06
	we.camera_attributes = cam_attr
	add_child(we)

func _apply_quality() -> void:
	var q: int = Game.settings.quality
	env.sdfgi_enabled = q >= 2
	env.ssao_enabled = q >= 1
	env.volumetric_fog_enabled = q >= 1
	env.ssil_enabled = q >= 3
	env.ssr_enabled = q >= 3
	if sun: sun.directional_shadow_max_distance = [80.0, 140.0, 220.0, 300.0][q]
	if snow: snow.amount_ratio = [0.25, 0.5, 1.0, 1.0][q]
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if q <= 1 else Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = [0.67, 0.8, 1.0, 1.0][q]

func _build_lights() -> void:
	sun = DirectionalLight3D.new()
	sun.light_color = cfg.moon_color
	sun.light_energy = cfg.moon_energy
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 220.0
	sun.light_angular_distance = 0.6
	sun.light_volumetric_fog_energy = 0.5
	sun.rotation_degrees = Vector3(-34, 152 if not cfg.get("sun", false) else 168, 0)
	add_child(sun)
	# soft cool fill from the camera side so the heroes always read
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.55, 0.65, 1.0) if not cfg.get("sun", false) else Color(1.0, 0.85, 0.7)
	fill.light_energy = 0.4
	fill.shadow_enabled = false
	fill.light_specular = 0.2
	fill.rotation_degrees = Vector3(-20, -25, 0)
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)

# ------------------------------------------------------------------ terrain
func _terrain_material(sparkle := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/terrain.gdshader")
	m.set_shader_parameter("snow_albedo", Mats.tex("snow_02", "diff"))
	m.set_shader_parameter("snow_normal", Mats.tex("snow_02", "nor_gl"))
	m.set_shader_parameter("snow_rough", Mats.tex("snow_02", "arm") if Mats.tex("snow_02", "arm") else Mats.tex("snow_02", "rough"))
	m.set_shader_parameter("rock_albedo", Mats.tex("rock_face_03", "diff"))
	m.set_shader_parameter("rock_normal", Mats.tex("rock_face_03", "nor_gl"))
	m.set_shader_parameter("rock_rough", Mats.tex("rock_face_03", "arm") if Mats.tex("rock_face_03", "arm") else Mats.tex("rock_face_03", "rough"))
	m.set_shader_parameter("sparkle", sparkle)
	if cfg.get("sun", false): m.set_shader_parameter("snow_tint", Color(1.0, 0.97, 0.95))
	return m

func _grid_mesh(size: float, res: int, hfunc: Callable) -> Array:
	var step := size / float(res - 1)
	var half := size * 0.5
	var heights := PackedFloat32Array(); heights.resize(res * res)
	for j in res:
		for i in res:
			heights[j * res + i] = hfunc.call(-half + i * step, -half + j * step)
	var verts := PackedVector3Array(); verts.resize(res * res)
	var norms := PackedVector3Array(); norms.resize(res * res)
	var tans := PackedFloat32Array(); tans.resize(res * res * 4)
	for j in res:
		for i in res:
			var k := j * res + i
			var hl := heights[j * res + maxf(i - 1, 0)]; var hr := heights[j * res + minf(i + 1, res - 1)]
			var hd := heights[maxf(j - 1, 0) * res + i]; var hu := heights[minf(j + 1, res - 1) * res + i]
			verts[k] = Vector3(-half + i * step, heights[k], -half + j * step)
			var n := Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
			norms[k] = n
			var t := Vector3(1, 0, 0); t = (t - n * n.dot(t)).normalized()
			tans[k * 4] = t.x; tans[k * 4 + 1] = t.y; tans[k * 4 + 2] = t.z; tans[k * 4 + 3] = 1.0
	var idx := PackedInt32Array(); idx.resize((res - 1) * (res - 1) * 6)
	var c := 0
	for j in res - 1:
		for i in res - 1:
			var a := j * res + i
			idx[c] = a; idx[c + 1] = a + 1; idx[c + 2] = a + res
			idx[c + 3] = a + 1; idx[c + 4] = a + res + 1; idx[c + 5] = a + res
			c += 6
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = norms; arr[Mesh.ARRAY_TANGENT] = tans; arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return [mesh, heights]

func _build_terrain() -> void:
	var res := _grid_mesh(NEAR_SIZE, NEAR_RES, height_at)
	var mi := MeshInstance3D.new()
	mi.mesh = res[0]
	mi.material_override = _terrain_material()
	mi.name = "Terrain"
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.add_to_group("ground")
	var shape := HeightMapShape3D.new()
	shape.map_width = NEAR_RES; shape.map_depth = NEAR_RES
	shape.map_data = res[1]
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var step := NEAR_SIZE / float(NEAR_RES - 1)
	cs.scale = Vector3(step, 1, step)
	body.add_child(cs)
	var pm := PhysicsMaterial.new(); pm.friction = 0.9; pm.bounce = 0.05
	body.physics_material_override = pm
	add_child(body)

func _build_far_mountains() -> void:
	var res := _grid_mesh(FAR_SIZE, FAR_RES, far_height)
	var mi := MeshInstance3D.new()
	mi.mesh = res[0]
	var m := _terrain_material(0.0)
	m.set_shader_parameter("snow_scale", 0.02)
	m.set_shader_parameter("rock_scale", 0.008)
	m.set_shader_parameter("slope_start", 0.55)
	m.set_shader_parameter("slope_end", 0.7)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = -2.0
	add_child(mi)

func _build_moon() -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(160, 160)
	q.mesh = qm
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/moon.gdshader")
	sm.set_shader_parameter("tint", Color(1.0, 0.8, 0.55) if cfg.get("sun", false) else Color(0.85, 0.9, 1.0))
	sm.set_shader_parameter("energy", 6.0 if cfg.get("sun", false) else 2.6)
	q.material_override = sm
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dir := (-(Basis.from_euler(sun.rotation) * Vector3.FORWARD)).normalized()
	q.position = dir * 2600.0
	add_child(q)
	q.look_at_from_position(q.position, Vector3.ZERO, Vector3.UP)
	q.rotate_object_local(Vector3.UP, PI)
	q.name = "Moon"

func _build_aurora() -> void:
	for i in 2:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new(); pm.size = Vector2(2600, 700); pm.orientation = PlaneMesh.FACE_Z
		pm.subdivide_width = 32
		mi.mesh = pm
		var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/aurora.gdshader")
		sm.set_shader_parameter("intensity", cfg.aurora * (1.0 - i * 0.4))
		sm.set_shader_parameter("color_b", cfg.get("aurora_b", Color(0.45, 0.25, 1.0)))
		sm.set_shader_parameter("speed", 0.015 + i * 0.01)
		mi.material_override = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(-300 + i * 500, 520 + i * 80, -1500 - i * 300)
		mi.rotation_degrees = Vector3(18, -12 + i * 25, 0)
		add_child(mi)

# ------------------------------------------------------------------ citadel
func _build_citadel(pos: Vector3, s: float) -> void:
	var path := "res://assets/models/citadel/citadel.glb"
	if not ResourceLoader.exists(path): return
	var c: Node3D = (load(path) as PackedScene).instantiate()
	c.position = Vector3(pos.x, height_at(pos.x, pos.z) - 2.0 * s, pos.z)
	c.scale = Vector3.ONE * s
	add_child(c)
	# cold light pooling around the gate and the crown
	for p: Vector3 in [Vector3(0, 6, 6), Vector3(0, 40, 4)]:
		var l := OmniLight3D.new()
		l.light_color = Color(0.45, 0.7, 1.0)
		l.light_energy = 6.0 if p.y < 10 else 10.0
		l.omni_range = 26.0 * s
		l.shadow_enabled = false
		l.position = p
		c.add_child(l)

# ------------------------------------------------------------------ scatter
func _multimesh_from_scene(path: String, transforms: Array) -> void:
	if not ResourceLoader.exists(path) or transforms.is_empty(): return
	var inst: Node = (load(path) as PackedScene).instantiate()
	var meshes: Array = []
	_collect_meshes(inst, Transform3D.IDENTITY, meshes)
	for entry in meshes:
		var xfs: Array = []
		for t: Transform3D in transforms: xfs.append(t * entry[1])
		_chunked_multimesh(entry[0], xfs, 420.0, 60.0, 110.0)
	inst.free()

func _collect_meshes(n: Node, xf: Transform3D, out: Array) -> void:
	var t := xf
	if n is Node3D: t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out.append([(n as MeshInstance3D).mesh, t])
	for c in n.get_children(): _collect_meshes(c, t, out)

func _random_outside(min_mask: float, radius: float) -> Vector3:
	for attempt in 40:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var x := cos(a) * r
		var z := sin(a) * r - 40.0
		if play_mask(x, z) < min_mask: continue
		var h := height_at(x, z)
		var slope := absf(height_at(x + 2, z) - height_at(x - 2, z)) + absf(height_at(x, z + 2) - height_at(x, z - 2))
		if slope > 5.0: continue
		return Vector3(x, h, z)
	return Vector3.INF

func _scatter_trees() -> void:
	var snow_amt := 0.15 if cfg.get("sun", false) else 0.6
	var variants: Array[ArrayMesh] = []
	for i in 4: variants.append(TreeFactory.build(100 + i, [12.0, 10.0, 14.0, 7.0][i], snow_amt))
	var sets: Array = [[], [], [], []]
	for i in int(cfg.trees):
		var p := _random_outside(0.12, 300.0)
		if p == Vector3.INF: continue
		var v := rng.randi() % 4
		var s := rng.randf_range(0.75, 1.45)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.2), s))
		sets[v].append(Transform3D(b, p - Vector3(0, 0.3, 0)))
	for i in 4:
		_chunked_multimesh(variants[i], sets[i], 600.0)

## Splits instances into a grid of MultiMeshes so the renderer can frustum-cull each cell,
## and lets distant cells skip the shadow pass entirely (the biggest cost with 4 cascades).
func _chunked_multimesh(mesh: Mesh, transforms: Array, vis_end := 420.0, cell := 60.0, shadow_dist := 150.0) -> void:
	var cells := {}
	for t: Transform3D in transforms:
		var key := Vector2i(floori(t.origin.x / cell), floori(t.origin.z / cell))
		if not cells.has(key): cells[key] = []
		cells[key].append(t)
	for key: Vector2i in cells:
		var list: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for k in list.size(): mm.set_instance_transform(k, list[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = vis_end
		var center := Vector2((key.x + 0.5) * cell, (key.y + 0.5) * cell)
		if center.distance_to(Vector2(0, -40)) > shadow_dist:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)

func _scatter_rocks() -> void:
	var sets := {"res://assets/models/boulder_01/boulder_01.gltf": [], "res://assets/models/rock_moss_set_01/rock_moss_set_01.gltf": [],
		"res://assets/models/tree_stump_01/tree_stump_01.gltf": [], "res://assets/models/dead_tree_trunk/dead_tree_trunk.gltf": []}
	var keys := sets.keys()
	var n := 70 if preset != "peak" and preset != "citadel" else 160
	for i in n:
		var p := _random_outside(0.05, 220.0)
		if p == Vector3.INF: continue
		var k: String = keys[rng.randi() % keys.size()]
		var s := rng.randf_range(1.0, 3.5) if k.contains("boulder") else rng.randf_range(0.8, 1.6)
		sets[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p - Vector3(0, 0.3, 0)))
	for k in sets: _multimesh_from_scene(k, sets[k])

# ------------------------------------------------------------------ village
func _build_village() -> void:
	var spots := [Vector3(-55, 0, -20), Vector3(-62, 0, -60), Vector3(58, 0, -30), Vector3(66, 0, -72), Vector3(-62, 0, -112),
		Vector3(30, 0, -130), Vector3(-80, 0, 10), Vector3(85, 0, 0), Vector3(0, 0, -150)]
	for i in min(int(cfg.cabins), spots.size()):
		var p: Vector3 = spots[i]
		p.y = height_at(p.x, p.z)
		var c := _cabin(rng.randf_range(0.9, 1.3))
		c.position = p
		c.look_at_from_position(p, Vector3(0, p.y, -35), Vector3.UP)
		add_child(c)

func _cabin(s: float) -> Node3D:
	var root := Node3D.new()
	var wall := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(6, 3.4, 5) * s
	wall.mesh = bm; wall.material_override = Mats.pbr("brown_planks_04", 0.4, Color(0.75, 0.62, 0.52)); wall.position.y = 1.7 * s
	root.add_child(wall)
	var roof := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(7.0, 2.6, 6.0) * s
	roof.mesh = pm; roof.material_override = Mats.pbr("roof_planks", 0.4, Color(0.6, 0.5, 0.45)); roof.position.y = 4.7 * s
	root.add_child(roof)
	var snowcap := MeshInstance3D.new(); var sp := PrismMesh.new(); sp.size = Vector3(7.3, 2.75, 6.2) * s
	snowcap.mesh = sp; snowcap.position.y = 4.85 * s
	snowcap.material_override = Mats.pbr("snow_02", 0.3, Color(0.95, 0.97, 1.0))
	root.add_child(snowcap)
	var chim := MeshInstance3D.new(); var cb := BoxMesh.new(); cb.size = Vector3(0.9, 2.6, 0.9) * s
	chim.mesh = cb; chim.material_override = Mats.pbr("castle_brick_07", 0.7); chim.position = Vector3(1.8, 5.6, 0.8) * s
	root.add_child(chim)
	root.add_child(Fx.smoke_column(Vector3(1.8, 7.0, 0.8) * s))
	var win_mat := Mats.emissive(Color(1.0, 0.62, 0.28), 3.5)
	for wx in [-1.6, 1.6]:
		var w := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(1.0, 1.1) * s
		w.mesh = q; w.material_override = win_mat; w.position = Vector3(wx * s, 1.9 * s, -2.51 * s); w.rotation_degrees.y = 180
		root.add_child(w)
	var door := MeshInstance3D.new(); var dq := BoxMesh.new(); dq.size = Vector3(1.1, 2.1, 0.1) * s
	door.mesh = dq; door.material_override = Mats.pbr("brown_planks_04", 0.8, Color(0.4, 0.3, 0.25)); door.position = Vector3(0, 1.05 * s, -2.52 * s)
	root.add_child(door)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.3); light.light_energy = 2.5; light.omni_range = 9.0 * s
	light.position = Vector3(0, 2.0 * s, -3.6 * s); light.shadow_enabled = false
	light.light_volumetric_fog_energy = 2.0
	root.add_child(light)
	return root

func add_campfire(pos: Vector3) -> Node3D:
	pos.y = height_at(pos.x, pos.z)
	var root := Node3D.new(); root.position = pos
	var path := "res://assets/models/stone_fire_pit/stone_fire_pit.gltf"
	if ResourceLoader.exists(path): root.add_child((load(path) as PackedScene).instantiate())
	root.add_child(Fx.fire(Vector3(0, 0.25, 0), 0.8))
	add_child(root)
	return root

func add_beacon(id: String, pos: Vector3, lit: bool) -> Node3D:
	pos.y = height_at(pos.x, pos.z) - 0.5
	var root := Node3D.new(); root.position = pos; root.scale = Vector3.ONE * 2.2
	var path := "res://assets/characters/beacon.glb"
	if ResourceLoader.exists(path): root.add_child((load(path) as PackedScene).instantiate())
	add_child(root)
	beacons[id] = root
	if lit: light_beacon(id, false)
	return root

func light_beacon(id: String, animate := true) -> void:
	var b: Node3D = beacons.get(id)
	if b == null or b.has_node("Fire"): return
	var f := Fx.fire(Vector3(0, 4.1, 0), 2.2, true)
	f.name = "Fire"
	b.add_child(f)
	if animate:
		f.scale = Vector3.ONE * 0.01
		create_tween().tween_property(f, "scale", Vector3.ONE, 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ------------------------------------------------------------------ snow
func _build_snow() -> void:
	snow = GPUParticles3D.new()
	snow.amount = int(cfg.snow)
	snow.lifetime = 7.0
	snow.preprocess = 7.0
	snow.visibility_aabb = AABB(Vector3(-60, -40, -60), Vector3(120, 80, 120))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(45, 2, 45)
	pm.direction = Vector3(0.3, -1, 0.1)
	pm.spread = 12.0
	pm.initial_velocity_min = 1.2; pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(cfg.get("wind", 1.2), -0.6, 0.4)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.4
	pm.turbulence_noise_scale = 6.0
	pm.turbulence_influence_min = 0.05; pm.turbulence_influence_max = 0.15
	pm.scale_min = 0.5; pm.scale_max = 1.4
	pm.color = Color(1, 1, 1, 0.85)
	snow.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.07, 0.07)
	q.material = Mats.soft_particle(Color(0.95, 0.97, 1.0, 0.9), 1.4)
	snow.draw_pass_1 = q
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(snow)

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and snow:
		snow.global_position = cam.global_position + Vector3(0, 18, 0) - cam.global_transform.basis.z * 18.0
