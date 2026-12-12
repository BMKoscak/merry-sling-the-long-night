class_name Block
extends RigidBody3D
## A destructible physics block. Damage comes from contact impulses, explosions and heroes.

const DENSITY := {"wood": 0.9, "ice": 1.3, "stone": 2.6, "keg": 1.0, "crate": 0.8}
const HP := {"wood": 70.0, "ice": 45.0, "stone": 135.0, "keg": 18.0, "crate": 50.0}
const SCORE := {"wood": 300, "ice": 400, "stone": 500, "keg": 800, "crate": 300}
const DUST := {"wood": Color(0.55, 0.42, 0.3), "ice": Color(0.75, 0.9, 1.0), "stone": Color(0.55, 0.55, 0.58), "keg": Color(0.4, 0.3, 0.2), "crate": Color(0.55, 0.42, 0.3)}

static var armed := false
static var _crack_mat: ShaderMaterial

var kind := "wood"
var size := Vector3.ONE
var hp := 50.0
var max_hp := 50.0
var frozen_state := false
var dead := false
var _mesh: MeshInstance3D
var _model_path := ""

func setup(k: String, s: Vector3, model := "") -> Block:
	kind = k; size = s; _model_path = model
	return self

func _ready() -> void:
	add_to_group("damageable")
	add_to_group("blocks")
	var vol := size.x * size.y * size.z
	mass = max(0.15, vol * DENSITY.get(kind, 1.0))
	max_hp = HP.get(kind, 50.0) * clamp(vol * 1.6, 0.5, 2.5)
	hp = max_hp
	var pm := PhysicsMaterial.new()
	pm.friction = 0.75 if kind != "ice" else 0.25
	pm.bounce = 0.04
	physics_material_override = pm
	contact_monitor = true
	max_contacts_reported = 6
	can_sleep = true
	sleeping = true
	continuous_cd = false
	linear_damp = 0.05
	angular_damp = 0.15
	var cs := CollisionShape3D.new()
	if kind == "keg":
		var cyl := CylinderShape3D.new(); cyl.radius = size.x * 0.5; cyl.height = size.y
		cs.shape = cyl
	else:
		var bs := BoxShape3D.new(); bs.size = size
		cs.shape = bs
	add_child(cs)
	if _model_path != "" and ResourceLoader.exists(_model_path):
		var m: Node3D = (load(_model_path) as PackedScene).instantiate()
		add_child(m)
		_fit_model(m)
	else:
		_mesh = MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = size
		_mesh.mesh = bm
		_mesh.material_override = Mats.block(kind)
		if not _crack_mat:
			_crack_mat = ShaderMaterial.new(); _crack_mat.shader = load("res://shaders/cracks.gdshader")
		_mesh.material_overlay = _crack_mat
		_mesh.set_instance_shader_parameter("seed", randf())
		add_child(_mesh)
	if kind == "keg":
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.5, 0.2); l.light_energy = 0.8; l.omni_range = 3.0
		l.position.y = size.y * 0.6
		add_child(l)

func _fit_model(m: Node3D) -> void:
	var aabb := _aabb(m)
	if aabb.size.length() < 0.001: return
	var s := size.y / aabb.size.y
	m.scale = Vector3.ONE * s
	m.position = -aabb.get_center() * s

func _aabb(n: Node) -> AABB:
	var out := AABB(); var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var a := mi.get_aabb()
		var xf := (n as Node3D).global_transform.affine_inverse() * mi.global_transform if mi.is_inside_tree() else mi.transform
		a = xf * a
		if first: out = a; first = false
		else: out = out.merge(a)
	return out

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not armed or dead: return
	var total := 0.0
	for i in state.get_contact_count():
		total += state.get_contact_impulse(i).length()
	if total > 0.0:
		# impulses scale with mass; normalise so light planks and heavy stone both feel right
		var dmg := (total / maxf(mass, 0.5) - 1.6) * 9.0
		if dmg > 0.0:
			take_damage.call_deferred(dmg)

func take_damage(amount: float, _source := "") -> void:
	if dead: return
	hp -= amount
	if _mesh: _mesh.set_instance_shader_parameter("damage", 1.0 - clamp(hp / max_hp, 0.0, 1.0))
	if hp <= 0.0: shatter()

func freeze_solid() -> void:
	if dead or kind == "keg": return
	frozen_state = true
	hp = min(hp, 8.0)
	max_hp = max(max_hp, 1.0)
	if _mesh: _mesh.material_override = Mats.frozen()

func shatter() -> void:
	if dead: return
	dead = true
	var level := get_tree().get_first_node_in_group("level")
	var parent := get_parent()
	var pos := global_position
	Fx.puff(parent, pos, DUST.get(kind, Color.GRAY), clamp(size.length() * 0.5, 0.6, 2.0))
	Audio.sfx_at("break_" + ("ice" if frozen_state else kind), pos)
	_spawn_debris(parent)
	if level: level.on_block_destroyed(self)
	if kind == "keg" and level:
		level.explode(pos, 5.5, 26.0, 160.0)
	queue_free()

## Debris is budgeted: chunks share meshes and shapes, cast no shadows, and the total count
## alive is capped so a castle-wide chain reaction never tanks the frame rate.
const DEBRIS_CAP := 140
static var _debris_alive := 0
static var _unit_box: BoxMesh
static var _shapes := {}

static func _debris_shape(q: int) -> BoxShape3D:
	if not _shapes.has(q):
		var bs := BoxShape3D.new(); bs.size = Vector3.ONE * (0.12 + q * 0.08); _shapes[q] = bs
	return _shapes[q]

func _spawn_debris(parent: Node) -> void:
	if _unit_box == null: _unit_box = BoxMesh.new()
	var want := clampi(int(size.length() * 3.0), 3, 8)
	var n := mini(want, DEBRIS_CAP - _debris_alive)
	if n <= 0: return
	var mat: Material = Mats.frozen() if frozen_state else Mats.block(kind if kind != "keg" and kind != "crate" else "wood")
	var scale_k := clampf(size.length() * 0.4, 0.6, 1.5)
	for i in n:
		var d := RigidBody3D.new()
		var chunk := Vector3(randf_range(0.15, 0.4), randf_range(0.15, 0.4), randf_range(0.15, 0.4)) * scale_k
		var mi := MeshInstance3D.new(); mi.mesh = _unit_box; mi.scale = chunk; mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cs := CollisionShape3D.new()
		cs.shape = _debris_shape(clampi(int((chunk.x + chunk.y + chunk.z) / 3.0 / 0.08), 0, 6))
		d.add_child(mi); d.add_child(cs)
		d.mass = 0.1
		d.collision_layer = 4  # debris layer: collides with world, not with other debris
		d.collision_mask = 1
		d.can_sleep = true
		parent.add_child(d)
		_debris_alive += 1
		d.tree_exited.connect(func(): _debris_alive -= 1)
		d.global_position = global_position + Vector3(randf_range(-0.5, 0.5) * size.x, randf_range(-0.5, 0.5) * size.y, randf_range(-0.5, 0.5) * size.z)
		d.linear_velocity = linear_velocity * 0.6 + Vector3(randf_range(-3, 3), randf_range(1, 5), randf_range(-3, 3))
		d.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
		var tw := d.create_tween()
		tw.tween_interval(randf_range(2.5, 4.5))
		tw.tween_property(mi, "scale", chunk * 0.01, 0.6)
		tw.tween_callback(d.queue_free)
