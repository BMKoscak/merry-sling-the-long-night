class_name Enemy
extends RigidBody3D
## Perchta's minions (shade, golem) and Perchta herself (boss, kinematic).

const DATA := {
	"shade": {"model": "res://assets/characters/shade.glb", "hp": 28.0, "mass": 1.0, "radius": 0.42, "height": 1.15, "score": 5000},
	"golem": {"model": "res://assets/characters/frost_golem.glb", "hp": 85.0, "mass": 4.0, "radius": 0.62, "height": 1.5, "score": 8000},
	"perchta": {"model": "res://assets/characters/perchta.glb", "hp": 560.0, "mass": 50.0, "radius": 1.25, "height": 3.1, "score": 30000},
}

var kind := "shade"
var hp := 30.0
var max_hp := 30.0
var dead := false
var boss := false
var model: Node3D
var _t := 0.0
var _eyes: Array[Node3D] = []
var _hit_squash := 0.0
var _blink_t := 2.0
## roaming raiders are moved by LivingWorld instead of physics
var roam := false
var max_hp_override := 0.0
var walk_vel := Vector3.ZERO
var _face_yaw := 0.0
var _agitate := 0.0

func face(dir: Vector3) -> void:
	if dir.length() > 0.01: _face_yaw = atan2(dir.x, dir.z)

## Shake with menace (while snuffing a light or winding up a throw).
func agitate(t: float) -> void:
	_agitate = maxf(_agitate, t)

signal hp_changed(hp: float, max_hp: float)

func setup(k: String) -> Enemy:
	kind = k
	boss = k == "perchta"
	return self

func _ready() -> void:
	add_to_group("damageable")
	add_to_group("enemies")
	var d: Dictionary = DATA[kind]
	hp = d.hp if max_hp_override <= 0.0 else max_hp_override; max_hp = hp
	mass = d.mass
	contact_monitor = true
	max_contacts_reported = 6
	can_sleep = true
	sleeping = true
	angular_damp = 1.5
	var pm := PhysicsMaterial.new(); pm.friction = 0.8; pm.bounce = 0.1
	physics_material_override = pm
	if boss or roam:
		freeze = true
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = d.radius; cap.height = maxf(d.height, d.radius * 2.0)
	cs.shape = cap
	cs.position.y = d.height * 0.5
	add_child(cs)
	model = Node3D.new()
	add_child(model)
	if ResourceLoader.exists(d.model):
		var m: Node3D = (load(d.model) as PackedScene).instantiate()
		model.add_child(m)
		m.rotation.y = PI  # face +Z (toward the sling)
		for e in m.find_children("Eye_*", "", true, false): _eyes.append(e)
	if kind != "shade":
		var l := OmniLight3D.new()
		l.light_color = Color(0.4, 0.8, 1.0)
		l.light_energy = 1.5 if not boss else 4.0
		l.omni_range = 3.5 if not boss else 10.0
		l.position = Vector3(0, d.height * 0.55, 0.6)
		add_child(l)
	else:
		var l := OmniLight3D.new()
		l.light_color = Color(0.45, 0.85, 1.0); l.light_energy = 0.5; l.omni_range = 2.0
		l.position = Vector3(0, 0.95, 0.5)
		add_child(l)
	_t = randf() * 10.0

func _process(dt: float) -> void:
	if dead: return
	_t += dt
	# idle hover/sway, hit squash and blink
	var bob := sin(_t * (2.0 if kind == "shade" else 1.2)) * (0.04 if not boss else 0.15)
	_hit_squash = move_toward(_hit_squash, 0.0, dt * 3.0)
	model.position.y = bob + (0.25 if boss else 0.0)
	var sq := 1.0 - _hit_squash * 0.35
	model.scale = Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))
	model.rotation.z = sin(_t * 1.3) * 0.04
	_blink_t -= dt
	var open := 1.0
	if _blink_t < 0.0:
		open = 0.1
		if _blink_t < -0.12: _blink_t = randf_range(2.0, 5.0)
	for e in _eyes: e.scale.y = open
	if roam:
		# walk cycle: waddle and bounce while moving, jitter while wrecking things
		var spd := walk_vel.length()
		_agitate = maxf(_agitate - dt, 0.0)
		model.position.y += absf(sin(_t * 9.0)) * 0.14 * clampf(spd, 0.0, 1.0)
		model.rotation.z = sin(_t * 9.0) * 0.12 * clampf(spd, 0.0, 1.0) + sin(_t * 40.0) * 0.08 * signf(_agitate)
		model.rotation.y = lerp_angle(model.rotation.y, _face_yaw, dt * 6.0)
		if _agitate > 0.0: model.scale *= 1.0 + sin(_t * 30.0) * 0.06
		return
	# face the sling
	var cam := get_viewport().get_camera_3d()
	if cam and not boss:
		var to := cam.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z) - global_rotation.y, dt * 2.0)
	if global_position.y < -20.0: die()

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not Block.armed or dead or boss: return
	var total := 0.0
	for i in state.get_contact_count():
		total += state.get_contact_impulse(i).length()
	var dmg := (total / mass - 1.4) * 12.0
	if dmg > 0.0: take_damage.call_deferred(dmg)

func take_damage(amount: float, _source := "") -> void:
	if dead or amount <= 0.0: return
	if boss and _source == "hero": amount *= 2.0  # a clean hit on the witch is the payoff
	hp -= amount
	_hit_squash = clamp(amount / 30.0, 0.3, 1.0)
	hp_changed.emit(max(hp, 0.0), max_hp)
	if boss:
		Audio.sfx_at("boss_hurt", global_position)
	if hp < 1.0: die()

func die() -> void:
	if dead: return
	dead = true
	var parent := get_parent()
	var pos := global_position + Vector3(0, DATA[kind].height * 0.5, 0)
	Fx.puff(parent, pos, Color(0.05, 0.06, 0.1), 1.6 if not boss else 4.0)
	Fx.frost_burst(parent, pos, 2.5 if not boss else 8.0)
	Audio.sfx_at("shade_die" if kind == "shade" else "golem_die", pos, 2.0)
	var level := get_tree().get_first_node_in_group("level")
	if level: level.on_enemy_defeated(self)
	var tw := create_tween()
	tw.tween_property(model, "scale", Vector3(1.4, 0.05, 1.4), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
