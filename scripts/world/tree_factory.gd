class_name TreeFactory
extends RefCounted
## Builds game-ready snowy conifers from branch cards (a few thousand tris each), so whole forests
## can be drawn with MultiMesh. Surface 0 = trunk (bark PBR), surface 1 = branch cards (foliage shader).

static var _foliage_mat: ShaderMaterial
static var _bark_mat: StandardMaterial3D

static func foliage_material(snow := 0.55) -> ShaderMaterial:
	if _foliage_mat == null:
		_foliage_mat = ShaderMaterial.new()
		_foliage_mat.shader = load("res://shaders/foliage.gdshader")
		_foliage_mat.set_shader_parameter("albedo_tex", load("res://assets/textures/foliage/fir_branch.png"))
	_foliage_mat.set_shader_parameter("snow", snow)
	return _foliage_mat

static func bark_material() -> StandardMaterial3D:
	if _bark_mat == null:
		_bark_mat = StandardMaterial3D.new()
		_bark_mat.albedo_texture = load("res://assets/textures/bark/fir_tree_01_bark_diff_1k.jpg")
		_bark_mat.normal_enabled = true
		_bark_mat.normal_texture = load("res://assets/textures/bark/fir_tree_01_bark_nor_gl_1k.jpg")
		_bark_mat.roughness = 0.95
		_bark_mat.uv1_scale = Vector3(2, 4, 1)
	return _bark_mat

static func build(seed: int, height := 11.0, snow := 0.55) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	var mesh := ArrayMesh.new()
	# trunk
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 8
	var r0 := height * 0.028
	for i in sides:
		var a0 := TAU * i / sides; var a1 := TAU * (i + 1) / sides
		var b0 := Vector3(cos(a0), 0, sin(a0)); var b1 := Vector3(cos(a1), 0, sin(a1))
		var p := [b0 * r0 + Vector3(0, -0.5, 0), b1 * r0 + Vector3(0, -0.5, 0), b1 * r0 * 0.15 + Vector3(0, height, 0), b0 * r0 * 0.15 + Vector3(0, height, 0)]
		var uv := [Vector2(float(i) / sides, 1), Vector2(float(i + 1) / sides, 1), Vector2(float(i + 1) / sides, 0), Vector2(float(i) / sides, 0)]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal((b0 if k in [0, 3] else b1))
			st.set_uv(uv[k]); st.add_vertex(p[k])
	st.generate_tangents()
	st.set_material(bark_material())
	st.commit(mesh)
	# branch cards
	var sf := SurfaceTool.new()
	sf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := height * 0.12
	var whorl := 0
	while y < height * 0.97:
		var t := y / height
		var n := int(lerpf(9.0, 4.0, t))
		var spin := rng.randf() * TAU
		for i in n:
			var a := spin + TAU * i / n + rng.randf_range(-0.25, 0.25)
			var length := (pow(1.0 - t, 0.85) * height * 0.33 + 0.35) * rng.randf_range(0.85, 1.12)
			var droop := length * rng.randf_range(0.25, 0.45)
			var dir := Vector3(cos(a), 0, sin(a))
			_card(sf, Vector3(0, y, 0) + dir * r0 * 0.5, dir, length, droop, length * 0.85, t)
		y += lerp(0.55, 0.32, t) * height / 11.0 * rng.randf_range(0.85, 1.15)
		whorl += 1
	# crown: crossed upright cards
	for i in 3:
		var a := TAU * i / 3.0
		var dir := Vector3(cos(a), 0, sin(a))
		_upright(sf, Vector3(0, height * 0.9, 0), dir, height * 0.16)
	sf.generate_tangents()
	sf.set_material(foliage_material(snow))
	sf.commit(mesh)
	return mesh

static func _card(sf: SurfaceTool, base: Vector3, dir: Vector3, length: float, droop: float, width: float, t: float) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	var tip := base + dir * length - Vector3(0, droop, 0)
	var mid := base + dir * length * 0.5 - Vector3(0, droop * 0.2, 0)
	# folded card: edges lifted a little for volume
	var lift := Vector3(0, width * 0.12, 0)
	var verts := [base, mid + side * width * 0.5 + lift, tip, mid - side * width * 0.5 + lift]
	var uvs := [Vector2(0.5, 1.0), Vector2(1.0, 0.5), Vector2(0.5, 0.0), Vector2(0.0, 0.5)]
	var along := [0.0, 0.55, 1.0, 0.55]
	var axis_up := (dir.cross(side)).normalized()
	if axis_up.y < 0: axis_up = -axis_up
	for k in [0, 1, 2, 0, 2, 3]:
		# normals bent outward from the trunk give soft, volumetric shading
		var nrm: Vector3 = (axis_up * 0.8 + (verts[k] - Vector3(0, verts[k].y, 0)).normalized() * 0.6).normalized()
		sf.set_normal(nrm)
		sf.set_color(Color(along[k], t, 0, 1))
		sf.set_uv(uvs[k])
		sf.add_vertex(verts[k])

static func _upright(sf: SurfaceTool, base: Vector3, dir: Vector3, h: float) -> void:
	var side := dir * h * 0.35
	var verts := [base - side, base + side, base + Vector3(0, h, 0) + side * 0.2, base + Vector3(0, h, 0) - side * 0.2]
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(0.6, 0), Vector2(0.4, 0)]
	for k in [0, 1, 2, 0, 2, 3]:
		sf.set_normal((dir.cross(Vector3.UP).normalized() * 0.5 + Vector3.UP * 0.5).normalized())
		sf.set_color(Color(0.8 * (1.0 - uvs[k].y), 1.0, 0, 1))
		sf.set_uv(uvs[k])
		sf.add_vertex(verts[k])
