class_name Hero
extends RigidBody3D
## A launched hero. Holds per-hero ability logic.

const Levels := preload("res://scripts/data/levels.gd")

signal settled(hero: Hero)

var type := "santa"
var info: Dictionary
var state := "loaded"   # loaded, flying, spent
var ability_used := false
var touched := false
var model: Node3D
var pivot: Node3D
var squash: Node3D
var trail: GPUParticles3D
var _flight_t := 0.0
var _still_t := 0.0
var _slam := false
var is_clone := false
var _blink_t := 1.5
var _eyes: Array[Node3D] = []

func setup(t: String, clone := false) -> Hero:
	type = t; is_clone = clone
	return self

func _ready() -> void:
	add_to_group("heroes")
	info = Levels.HEROES[type]
	mass = info.mass * (0.6 if is_clone else 1.0)
	var r: float = info.radius * (0.75 if is_clone else 1.0)
	var cs := CollisionShape3D.new(); var sp := SphereShape3D.new(); sp.radius = r; cs.shape = sp
	add_child(cs)
	var pm := PhysicsMaterial.new(); pm.friction = 0.6; pm.bounce = 0.25; pm.rough = true
	physics_material_override = pm
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true
	angular_damp = 0.6
	body_entered.connect(_on_body_entered)
	pivot = Node3D.new(); add_child(pivot)
	squash = Node3D.new(); pivot.add_child(squash)
	var path := "res://assets/characters/%s.glb" % type
	if ResourceLoader.exists(path):
		model = (load(path) as PackedScene).instantiate()
		squash.add_child(model)
		var s := r / 0.55
		model.scale = Vector3.ONE * s
		model.position.y = -r * 0.95
		for e in model.find_children("Eye_*", "", true, false): _eyes.append(e)
	if state == "loaded":
		freeze = true
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC

func launch(v: Vector3) -> void:
	state = "flying"
	freeze = false
	linear_velocity = v
	angular_velocity = Vector3.ZERO
	trail = Fx.trail(info.color)
	add_child(trail)
	Audio.sfx("launch")
	Audio.voice("bark_%s_launch_%d" % [type, randi() % 3 + 1])

func _physics_process(dt: float) -> void:
	if state == "loaded": return
	_flight_t += dt
	# keep the model oriented along its flight while airborne, tumble naturally after impact
	if not touched and linear_velocity.length() > 2.0:
		var v := linear_velocity.normalized()
		var cur := pivot.global_basis.orthonormalized()
		var target := Basis.looking_at(-v, Vector3.UP) if absf(v.y) < 0.98 else cur
		pivot.global_basis = cur.slerp(target.orthonormalized(), clampf(dt * 8.0, 0.0, 1.0))
		# squash & stretch with speed
		var st := clampf(linear_velocity.length() / 30.0, 0.0, 0.25)
		squash.scale = Vector3(1.0 - st * 0.5, 1.0 - st * 0.5, 1.0 + st)
	else:
		squash.scale = squash.scale.lerp(Vector3.ONE, dt * 6.0)
	if state == "flying":
		if linear_velocity.length() < 0.6: _still_t += dt
		else: _still_t = 0.0
		if _still_t > 0.8 or _flight_t > 14.0 or global_position.y < -30.0:
			state = "spent"
			if trail: trail.emitting = false
			settled.emit(self)
	_blink_t -= dt
	var open := 0.1 if _blink_t < 0.0 else 1.0
	if _blink_t < -0.12: _blink_t = randf_range(1.5, 4.0)
	for e in _eyes: e.scale.y = open

func _on_body_entered(body: Node) -> void:
	if state != "flying": return
	var speed := linear_velocity.length()
	if not touched:
		touched = true
		Audio.sfx_at("hero_hit", global_position)
		if body.is_in_group("ground"):
			Fx.puff(get_parent(), global_position, Color(0.9, 0.93, 1.0), 1.2)
	if _slam:
		_slam = false
		var level := get_tree().get_first_node_in_group("level")
		if level: level.explode(global_position, 5.0, 22.0, 90.0, Color(1.0, 0.85, 0.5), false)
	# heroes hit harder than plain physics would suggest
	if body.has_method("take_damage") and speed > 3.0:
		var bonus := speed * mass * 1.6
		if type == "elf" and body is Block and (body as Block).kind == "wood": bonus *= 1.6
		if type == "reindeer": bonus *= 1.3
		if type == "santa" and body is Block and (body as Block).kind == "stone": bonus *= 1.5
		body.take_damage(bonus, "hero")

func can_use_ability() -> bool:
	return state == "flying" and not ability_used and not touched and not is_clone

func use_ability() -> void:
	if not can_use_ability(): return
	ability_used = true
	var level := get_tree().get_first_node_in_group("level")
	Audio.voice("bark_%s_ability" % type)
	match type:
		"santa":
			_slam = true
			linear_velocity = Vector3(linear_velocity.x * 0.15, -38.0, linear_velocity.z * 0.15)
			mass *= 2.5
			Audio.sfx("slam_whoosh")
		"elf":
			for off in [-1, 1]:
				var c: Hero = (load("res://scripts/game/hero.gd") as GDScript).new().setup("elf", true)
				c.state = "flying"
				get_parent().add_child(c)
				c.global_position = global_position
				var side := linear_velocity.cross(Vector3.UP).normalized()
				c.launch(linear_velocity.rotated(Vector3.UP, off * 0.16) + Vector3(0, off * 0.0 + 1.5, 0) + side * off * 1.5)
				if level: level.register_clone(c)
			Fx.sparks(self, Vector3.ZERO, 30, 6.0, Color(0.4, 1.0, 0.5))
			Audio.sfx("split")
		"reindeer":
			linear_velocity = linear_velocity.normalized() * max(linear_velocity.length() * 2.0, 34.0)
			gravity_scale = 0.35
			Fx.shockwave(get_parent(), global_position, 3.0, Color(1.0, 0.35, 0.3))
			Audio.sfx("dash")
			var tw := create_tween(); tw.tween_interval(0.7); tw.tween_callback(func(): gravity_scale = 1.0)
		"gingerbread":
			if level: level.explode(global_position, 6.0, 30.0, 140.0, Color(1.0, 0.55, 0.2))
			state = "spent"
			if trail: trail.emitting = false
			visible = false
			freeze = true
			settled.emit(self)
		"snowman":
			if level: level.flash_freeze(global_position, 6.5)
			linear_velocity *= 0.4
	if level: level.on_ability(self)
