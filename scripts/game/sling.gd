class_name Sling
extends Node3D
## The giant slingshot: aiming, pulling, elastic bands and trajectory preview.

const MIN_SPEED := 12.0
const MAX_SPEED := 30.0
const PULL_DIST := 2.4
const MODEL_SCALE := 1.45

var yaw := 0.0
var pitch := deg_to_rad(28.0)
var pull := 0.0
var loaded: Hero
var fork_l := Vector3(-0.58, 3.15, 0) * MODEL_SCALE
var fork_r := Vector3(0.58, 3.15, 0) * MODEL_SCALE
var _bands: Array[MeshInstance3D] = []
var _pouch: MeshInstance3D
var _dots: MultiMeshInstance3D
var _reticle: MeshInstance3D
var _wobble := 0.0
var _wobble_v := 0.0
## power the preview uses while the sling is not being pulled (the last shot's power)
var preview_power := 0.75
## what the predicted shot hits first: "enemy", "block", "ground" or ""
var preview_hit_kind := ""
var preview_hit_point := Vector3.INF
var _ghost: MultiMeshInstance3D
var _last_arc: PackedVector3Array = []
var _cur_arc: PackedVector3Array = []
var _beam: MeshInstance3D
const ARC_DOTS := 100
const LOB_BELOW := 0.5
const ARC_DT := 0.055

## Pitch that sends a projectile from `from` through `to` at `speed` (low arc), or NAN.
static func solve_pitch(from: Vector3, to: Vector3, speed: float, high := false) -> float:
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	var d := Vector2(to.x - from.x, to.z - from.z).length()
	var h := to.y - from.y
	var v2 := speed * speed
	var disc := v2 * v2 - g * (g * d * d + 2.0 * h * v2)
	if disc < 0.0 or d < 0.01: return NAN
	var r := sqrt(disc)
	return atan((v2 + r) / (g * d)) if high else atan((v2 - r) / (g * d))

func launch_origin() -> Vector3:
	return to_global(rest_point() + aim_dir() * 0.4)

func speed_for(power: float) -> float:
	return lerpf(MIN_SPEED, MAX_SPEED, power)

## Points the sling so a shot at `power` lands on `world_point`. Returns false if out of reach
## (then it aims at 45 degrees, the longest throw, so the arc visibly falls short).
func aim_at(world_point: Vector3, power: float) -> bool:
	var from := to_global(rest_point())
	var local := global_basis.inverse() * (world_point - from)
	yaw = clampf(atan2(-local.x, -local.z), deg_to_rad(-55), deg_to_rad(55))
	# a soft pull lobs high over walls, a hard pull fires flat and fast
	var p := solve_pitch(from, world_point, speed_for(power), power < LOB_BELOW)
	if is_nan(p):
		pitch = deg_to_rad(45); return false
	pitch = clampf(p, deg_to_rad(-10), deg_to_rad(80))
	return true

func _ready() -> void:
	var path := "res://assets/characters/slingshot.glb"
	if ResourceLoader.exists(path):
		var m: Node3D = (load(path) as PackedScene).instantiate()
		m.scale = Vector3.ONE * MODEL_SCALE
		add_child(m)
		var fl := m.find_child("ForkL", true, false) as Node3D
		var fr := m.find_child("ForkR", true, false) as Node3D
		if fl and fr:
			fork_l = fl.position * MODEL_SCALE; fork_r = fr.position * MODEL_SCALE
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.22, 0.09, 0.05)
	band_mat.roughness = 0.45
	band_mat.clearcoat_enabled = true
	for i in 2:
		var b := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.07; cm.bottom_radius = 0.07; cm.height = 1.0; cm.radial_segments = 10
		b.mesh = cm; b.material_override = band_mat
		add_child(b); _bands.append(b)
	_pouch = MeshInstance3D.new()
	var pm := SphereMesh.new(); pm.radius = 0.5; pm.height = 0.5; pm.is_hemisphere = false
	_pouch.mesh = pm
	var leather := StandardMaterial3D.new(); leather.albedo_color = Color(0.3, 0.16, 0.08); leather.roughness = 0.6
	_pouch.material_override = leather
	_pouch.scale = Vector3(1.4, 0.45, 0.6)
	add_child(_pouch)
	# trajectory dots
	_dots = MultiMeshInstance3D.new()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	var dm := SphereMesh.new(); dm.radius = 0.16; dm.height = 0.32; dm.radial_segments = 10; dm.rings = 5
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.vertex_color_use_as_albedo = true
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.emission_enabled = true; dmat.emission = Color(1.0, 0.85, 0.55); dmat.emission_energy_multiplier = 1.2
	dmat.no_depth_test = true
	dmat.render_priority = 2
	dm.material = dmat
	mm.mesh = dm; mm.instance_count = ARC_DOTS
	_dots.multimesh = mm
	_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dots.top_level = true
	add_child(_dots)
	# faint arc of the previous shot, for correcting the next one
	_ghost = MultiMeshInstance3D.new()
	var gmm := MultiMesh.new(); gmm.transform_format = MultiMesh.TRANSFORM_3D
	var gdm := SphereMesh.new(); gdm.radius = 0.09; gdm.height = 0.18; gdm.radial_segments = 6; gdm.rings = 3
	var gmat := StandardMaterial3D.new(); gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color(0.75, 0.88, 1.0, 0.35); gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gdm.material = gmat
	gmm.mesh = gdm; gmm.instance_count = 0
	_ghost.multimesh = gmm
	_ghost.top_level = true
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ghost)
	# light pillar over the impact point so it reads from far away
	_beam = MeshInstance3D.new()
	var bm := CylinderMesh.new(); bm.top_radius = 0.06; bm.bottom_radius = 0.14; bm.height = 5.0; bm.radial_segments = 8
	_beam.mesh = bm
	var beam_mat := StandardMaterial3D.new(); beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; beam_mat.albedo_color = Color(1.0, 0.8, 0.4, 0.35)
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam.material_override = beam_mat
	_beam.top_level = true
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	_reticle = MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.7; tm.outer_radius = 1.0; tm.rings = 32
	_reticle.mesh = tm
	var rmat := (Mats.emissive(Color(1.0, 0.75, 0.4), 2.0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	rmat.no_depth_test = true; rmat.render_priority = 3
	_reticle.material_override = rmat
	_reticle.top_level = true
	_reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_reticle)

func rest_point() -> Vector3:
	return (fork_l + fork_r) * 0.5 + Vector3(0, -0.15, 0)

func aim_dir() -> Vector3:
	return (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD).normalized()

func launch_velocity() -> Vector3:
	return global_basis * aim_dir() * speed_for(pull)

func pouch_point() -> Vector3:
	var back := -aim_dir()
	var p := rest_point() + back * (pull * PULL_DIST)
	p.y += _wobble
	return p

func load_hero(h: Hero) -> void:
	loaded = h
	if h.get_parent() == null: get_parent().add_child(h)
	h.global_position = to_global(pouch_point())
	_wobble_v = 2.0

func fire() -> Hero:
	if loaded == null: return null
	var h := loaded
	var v := launch_velocity()
	h.global_position = to_global(rest_point() + aim_dir() * 0.4)
	h.launch(v)
	loaded = null
	_wobble_v = -6.0 * pull
	preview_power = pull
	_set_ghost(_cur_arc)
	pull = 0.0
	set_preview_visible(false)
	return h

func set_preview_visible(v: bool) -> void:
	_dots.visible = v
	_reticle.visible = v
	_beam.visible = v
	_ghost.visible = v

func _set_ghost(arc: PackedVector3Array) -> void:
	_last_arc = arc.duplicate()
	var mm := _ghost.multimesh
	mm.instance_count = 0
	var n := 0
	for i in range(0, _last_arc.size(), 2): n += 1
	mm.instance_count = n
	var k := 0
	for i in range(0, _last_arc.size(), 2):
		mm.set_instance_transform(k, Transform3D(Basis(), _last_arc[i])); k += 1

func _process(dt: float) -> void:
	# springy pouch after release
	_wobble_v += (-_wobble * 60.0 - _wobble_v * 6.0) * dt
	_wobble += _wobble_v * dt
	var p := pouch_point()
	_pouch.position = p
	_pouch.basis = Basis.looking_at(aim_dir(), Vector3.UP) * Basis.from_scale(Vector3(1.4, 0.45, 0.6))
	_stretch(_bands[0], fork_l, p + Vector3(-0.3, 0, 0).rotated(Vector3.UP, yaw))
	_stretch(_bands[1], fork_r, p + Vector3(0.3, 0, 0).rotated(Vector3.UP, yaw))
	if loaded:
		loaded.global_position = to_global(p + aim_dir() * 0.15)
		loaded.pivot.global_basis = Basis.looking_at(-(global_basis * aim_dir()), Vector3.UP)
		if _dots.visible: _update_preview()

func _stretch(b: MeshInstance3D, a: Vector3, c: Vector3) -> void:
	var mid := (a + c) * 0.5
	var len := a.distance_to(c)
	b.position = mid
	var up := (c - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	b.basis = Basis(side, up, side.cross(up)) * Basis.from_scale(Vector3(1.0 - pull * 0.35, len, 1.0 - pull * 0.35))

func _update_preview() -> void:
	var mm := _dots.multimesh
	var p0 := launch_origin()
	var power := pull if pull > 0.02 else preview_power
	var v := global_basis * aim_dir() * speed_for(power)
	var g := Vector3(0, -ProjectSettings.get_setting("physics/3d/default_gravity", 9.8), 0)
	var space := get_world_3d().direct_space_state
	var prev := p0
	var hit := Vector3.INF
	var kind := ""
	var cam := get_viewport().get_camera_3d()
	_cur_arc.clear()
	var phase := fmod(Time.get_ticks_msec() * 0.0012, 1.0)
	for i in ARC_DOTS:
		var t := (i + phase) * ARC_DT
		var p := p0 + v * t + 0.5 * g * t * t
		if hit == Vector3.INF:
			var q := PhysicsRayQueryParameters3D.create(prev, p)
			if loaded: q.exclude = [loaded.get_rid()]
			var r := space.intersect_ray(q)
			if r:
				hit = r.position
				var col: Object = r.collider
				if col is Enemy: kind = "enemy"
				elif col is Block: kind = "block"
				else: kind = "ground"
		if hit != Vector3.INF:
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), hit))
		else:
			_cur_arc.append(p)
			# keep dots a readable size on screen however far away they are
			var dist := cam.global_position.distance_to(p) if cam else 10.0
			var sz := clampf(dist / 14.0, 0.7, 2.6)
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * sz), p))
			var fade := 1.0 - float(i) / ARC_DOTS * 0.4
			mm.set_instance_color(i, Color(1.0, 0.86, 0.55, fade))
		prev = p
	preview_hit_kind = kind
	preview_hit_point = hit
	var col := Color(1.0, 0.8, 0.35)
	if kind == "enemy": col = Color(1.0, 0.25, 0.2)
	elif kind == "ground": col = Color(0.75, 0.85, 1.0)
	_reticle.visible = hit != Vector3.INF and _dots.visible
	_beam.visible = _reticle.visible
	if hit != Vector3.INF:
		var dist := cam.global_position.distance_to(hit) if cam else 20.0
		var rs := clampf(dist / 22.0, 0.8, 2.6) * (1.0 + sin(Time.get_ticks_msec() * 0.01) * 0.08)
		_reticle.global_position = hit + Vector3(0, 0.12, 0)
		_reticle.global_basis = Basis().scaled(Vector3.ONE * rs)
		(_reticle.material_override as StandardMaterial3D).albedo_color = col
		(_reticle.material_override as StandardMaterial3D).emission = col
		_beam.global_position = hit + Vector3(0, 2.5, 0)
		(_beam.material_override as StandardMaterial3D).albedo_color = Color(col, 0.35)
