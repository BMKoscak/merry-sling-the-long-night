class_name FortBuilder
extends RefCounted
## Turns level piece specs into stacked physics blocks and enemy spawns.
## Every piece sits on a static stone foundation so uneven snow can't topple it.

var root: Node3D
var world: WorldBuilder
var enemies: Array[Enemy] = []
var boss: Enemy

const PILLAR := Vector3(0.45, 2.2, 0.45)
const SLAB_T := 0.32

func _init(r: Node3D, w: WorldBuilder) -> void:
	root = r; world = w

func build(pieces: Array) -> void:
	for p in pieces:
		var opts: Dictionary = p[3] if p.size() > 3 else {}
		var at := Vector3(p[1], 0, p[2] * 0.72)  # campaign data is authored at 1.39x range
		match p[0]:
			"hut": _hut(at, opts.get("floors", 1), opts.get("mat", "wood"), 3.2, 2.2, opts)
			"tower": _hut(at, opts.get("floors", 2), opts.get("mat", "wood"), 2.5, 2.4, opts, true)
			"wall": _wall(at, opts.get("len", 4), opts.get("height", 2), opts.get("mat", "wood"))
			"pyramid": _pyramid(at, opts.get("size", 3), opts.get("mat", "ice"), opts)
			"crate_stack": _crates(at, opts)
			"keg": _keg(at)
			"bridge": _bridge(at, opts)
			"castle": _castle(at, opts)
			"throne": _throne(at)

func _foundation(center: Vector3, footprint: Vector2) -> float:
	var top := -INF
	for dx in [-0.5, 0.0, 0.5]:
		for dz in [-0.5, 0.0, 0.5]:
			top = max(top, world.height_at(center.x + dx * footprint.x, center.z + dz * footprint.y))
	top += 0.15
	var body := StaticBody3D.new()
	body.add_to_group("ground")
	var size := Vector3(footprint.x + 0.8, 1.6, footprint.y + 0.8)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	mi.material_override = Mats.pbr("castle_brick_07", 0.35, Color(0.6, 0.62, 0.68))
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs
	body.add_child(mi); body.add_child(cs)
	root.add_child(body)
	body.global_position = Vector3(center.x, top - size.y * 0.5, center.z)
	_torch(Vector3(center.x + footprint.x * 0.5 + 0.2, top, center.z + footprint.y * 0.5 + 0.2))
	return top

## Iron torch stands bathe each fort in warm light against the blue night.
func _torch(pos: Vector3) -> void:
	var stand := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.05; cm.bottom_radius = 0.07; cm.height = 1.8
	stand.mesh = cm
	var iron := StandardMaterial3D.new(); iron.albedo_color = Color(0.08, 0.08, 0.09); iron.metallic = 0.8; iron.roughness = 0.5
	stand.material_override = iron
	root.add_child(stand)
	stand.global_position = pos + Vector3(0, 0.9, 0)
	var f := Fx.fire(Vector3.ZERO, 0.45)
	root.add_child(f)
	f.global_position = pos + Vector3(0, 1.85, 0)

func block(kind: String, size: Vector3, pos: Vector3, rot_y := 0.0, model := "") -> Block:
	var b := Block.new().setup(kind, size, model)
	root.add_child(b)
	b.global_position = pos
	b.rotation.y = rot_y
	return b

func enemy(kind: String, pos: Vector3) -> Enemy:
	var e := Enemy.new().setup(kind)
	root.add_child(e)
	e.global_position = pos
	if kind == "perchta": boss = e
	else: enemies.append(e)
	return e

func _slot(kind, pos: Vector3) -> void:
	if kind is String and kind != "": enemy(kind, pos + Vector3(0, 0.02, 0))

func _hut(at: Vector3, floors: int, mat: String, w: float, ph: float, opts: Dictionary, tower := false) -> void:
	var y := _foundation(at, Vector2(w + 0.3, w + 0.3))
	var pil := Vector3(PILLAR.x, ph, PILLAR.z)
	var h := (w * 0.5 - pil.x * 0.5)
	for f in floors:
		if f == 0 or (f == 2 and floors >= 3): _slot(opts.get("inner", ""), Vector3(at.x, y, at.z))
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				block(mat, pil, Vector3(at.x + sx * h, y + pil.y * 0.5, at.z + sz * h))
		if tower:
			# side planks make towers feel walled without blocking the shot completely
			block(mat, Vector3(w - pil.x * 2.0 - 0.05, 0.3, 0.2), Vector3(at.x, y + 0.15, at.z + h), 0.0)
		y += pil.y
		block(mat if mat != "ice" else "ice", Vector3(w + 0.3, SLAB_T, w + 0.3), Vector3(at.x, y + SLAB_T * 0.5, at.z))
		y += SLAB_T
	if tower:
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				block(mat, Vector3(0.6, 0.6, 0.6), Vector3(at.x + sx * (w * 0.5 - 0.15), y + 0.3, at.z + sz * (w * 0.5 - 0.15)))
	_slot(opts.get("top", ""), Vector3(at.x, y, at.z))

func _wall(at: Vector3, length: int, height: int, mat: String) -> void:
	var y := _foundation(at, Vector2(length * 1.0, 1.0))
	for r in height:
		for i in length:
			var x := at.x + (i - (length - 1) * 0.5) * 1.0
			block(mat, Vector3(0.98, 0.98, 0.98), Vector3(x, y + r * 0.98 + 0.49, at.z))

func _pyramid(at: Vector3, size: int, mat: String, opts: Dictionary) -> void:
	var y := _foundation(at, Vector2(size * 1.0, 1.2))
	for r in size:
		var n := size - r
		for i in n:
			var x := at.x + (i - (n - 1) * 0.5) * 1.0
			block(mat, Vector3(0.98, 0.98, 1.2), Vector3(x, y + r * 0.98 + 0.49, at.z))
	_slot(opts.get("top", ""), Vector3(at.x, y + size * 0.98, at.z))

func _crates(at: Vector3, opts: Dictionary) -> void:
	var y := _foundation(at, Vector2(2.2, 1.1))
	var m := "res://assets/models/wooden_crate_01/wooden_crate_01.gltf"
	block("crate", Vector3(1, 1, 1), Vector3(at.x - 0.55, y + 0.5, at.z), 0.1, m)
	block("crate", Vector3(1, 1, 1), Vector3(at.x + 0.55, y + 0.5, at.z), -0.08, m)
	block("crate", Vector3(1, 1, 1), Vector3(at.x, y + 1.5, at.z), 0.3, m)
	_slot(opts.get("top", ""), Vector3(at.x, y + 2.0, at.z))

func _keg(at: Vector3) -> void:
	var y := world.height_at(at.x, at.z)
	var gy := _foundation(at, Vector2(0.9, 0.9))
	block("keg", Vector3(0.8, 1.1, 0.8), Vector3(at.x, max(y, gy) + 0.56, at.z), randf() * TAU, "res://assets/models/wine_barrel_01/wine_barrel_01.gltf")

func _bridge(at: Vector3, opts: Dictionary) -> void:
	var span: float = opts.get("span", 8.0)
	var mat: String = opts.get("mat", "ice")
	var w := 2.4
	var top := 0.0
	for sx in [-1, 1]:
		var c := Vector3(at.x + sx * span * 0.5, 0, at.z)
		var y := _foundation(c, Vector2(w + 0.3, w + 0.3))
		var h := w * 0.5 - 0.225
		for f in 2:
			if f == 0: _slot(opts.get("inner", ""), Vector3(c.x, y, c.z))
			for px in [-1, 1]:
				for pz in [-1, 1]:
					block(mat, PILLAR, Vector3(c.x + px * h, y + PILLAR.y * 0.5, c.z + pz * h))
			y += PILLAR.y
			if f == 0:
				block(mat, Vector3(w + 0.3, SLAB_T, w + 0.3), Vector3(c.x, y + SLAB_T * 0.5, c.z))
				y += SLAB_T
		top = max(top, y)
	block("wood", Vector3(span + w, SLAB_T, w), Vector3(at.x, top + SLAB_T * 0.5, at.z))
	_slot(opts.get("top", ""), Vector3(at.x, top + SLAB_T, at.z))
	_slot("shade", Vector3(at.x - span * 0.4, top + SLAB_T, at.z))

func _castle(at: Vector3, opts: Dictionary) -> void:
	var width: int = opts.get("width", 10)
	var height: int = opts.get("height", 3)
	var mat: String = opts.get("mat", "stone")
	var y := _foundation(at, Vector2(width * 1.0, 3.0))
	for r in height:
		for i in width:
			var x := at.x + (i - (width - 1) * 0.5) * 1.0
			block(mat, Vector3(0.98, 0.98, 0.98), Vector3(x, y + r * 0.98 + 0.49, at.z + 1.0))
	for i in range(0, width, 2):
		var x := at.x + (i - (width - 1) * 0.5) * 1.0
		block(mat, Vector3(0.98, 0.7, 0.98), Vector3(x, y + height * 0.98 + 0.35, at.z + 1.0))
	# a walkway behind the wall where the shades stand watch
	for i in range(-1, 2):
		block("wood", Vector3(0.45, height * 0.98, 0.45), Vector3(at.x + i * width * 0.33, y + height * 0.49, at.z - 0.6))
	block("wood", Vector3(width * 0.9, SLAB_T, 1.6), Vector3(at.x, y + height * 0.98 + SLAB_T * 0.5, at.z - 0.4))
	_slot(opts.get("top", ""), Vector3(at.x - width * 0.25, y + height * 0.98 + SLAB_T, at.z - 0.4))
	_slot(opts.get("top", ""), Vector3(at.x + width * 0.25, y + height * 0.98 + SLAB_T, at.z - 0.4))

func _throne(at: Vector3) -> void:
	var y := _foundation(at, Vector2(6.0, 6.0))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			block("ice", Vector3(0.8, 3.0, 0.8), Vector3(at.x + sx * 2.2, y + 1.5, at.z + sz * 2.2))
	block("ice", Vector3(5.6, 0.5, 5.6), Vector3(at.x, y + 3.25, at.z))
	enemy("perchta", Vector3(at.x, y + 3.55, at.z))
	_slot("golem", Vector3(at.x - 1.2, y, at.z))
	_slot("shade", Vector3(at.x + 1.2, y, at.z))
