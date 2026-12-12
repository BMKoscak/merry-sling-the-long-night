class_name Level
extends Node3D
## Runs one sling battle: world, fort, heroes, turn flow, scoring, boss logic, win/lose.

const Levels := preload("res://scripts/data/levels.gd")
const HUDScript := preload("res://scripts/ui/hud.gd")

var data: Dictionary
var world: WorldBuilder
var sling: Sling
var cam: CameraRig
var hud
var fort_root: Node3D
var builder: FortBuilder
var roster: Array = []
var hero_index := 0
var current: Hero
var clones: Array[Hero] = []
var state := "intro"
var score := 0
var enemies_left := 0
var boss: Enemy
var _pulling := false
var _settle_t := 0.0
var _last_kill_pos := Vector3.ZERO
var _kb_pull := false
var _pad_pull_prev := 0.0
var _combo := 0
var _combo_t := 0.0
var _boss_turns := 0
var _ability_hint_shown := {}
## where the player is pointing; the sling solves its angle to land there
var aim_point := Vector3(0, 1, -40)
var _aim_locked := false   # debug/bot fire sets angles directly
var _press_y := 0.0
var _mouse_aim := true
var _kb_power := 0.0
var tutorial: Node
var life: LivingWorld
var last_pointer := Vector2(960, 700)   # last mouse position, viewport space

func _ready() -> void:
	add_to_group("level")
	Block.armed = false
	data = Levels.get_level(Game.current_level)
	if data.is_empty(): data = Levels.LEVELS[0]
	roster = data.heroes.duplicate()
	world = WorldBuilder.new(data.env)
	add_child(world)
	var gy := world.height_at(0, 0)
	sling = Sling.new()
	sling.position = Vector3(0, gy - 0.1, 0)
	add_child(sling)
	world.add_campfire(Vector3(-4.5, 0, 3.0))
	var ch := Levels.chapter(data.chapter)
	world.add_beacon(ch.beacon, Vector3(-38, 0, -118), Game.progress.beacons.has(ch.beacon))
	fort_root = Node3D.new(); fort_root.name = "Fort"
	add_child(fort_root)
	builder = FortBuilder.new(fort_root, world)
	builder.build(data.pieces)
	boss = builder.boss
	# the valley comes alive: villagers, festival lights and roaming raiders
	life = LivingWorld.new()
	add_child(life)
	var raid_n: int = data.get("raiders", 0 if boss or str(data.id) == "1-1" else (2 if data.chapter != "peak" else 3))
	life.setup(self, raid_n, 0 if boss else (4 if data.env == "peak" else 8))
	for i in raid_n: roster.append(roster[i % roster.size()])  # an extra hero for every raider
	enemies_left = builder.enemies.size() + raid_n
	if boss:
		enemies_left += 1
		boss.hp_changed.connect(func(h, m): hud.boss_bar(h, m))
	cam = CameraRig.new()
	cam.sling = sling
	add_child(cam)
	cam.current = true
	hud = HUDScript.new()
	add_child(hud)
	hud.setup(self)
	if boss: hud.boss_bar(boss.hp, boss.max_hp, "PERCHTA, THE WINTER WITCH")
	hud.set_lights(life.lights_lit(), life.lights_total)
	life.lights_changed.connect(func(lit, total): hud.set_lights(lit, total))
	tutorial = preload("res://scripts/ui/tutorial.gd").new()
	add_child(tutorial)
	tutorial.setup(self)
	Audio.music("battle_" + data.chapter if not boss else "boss")
	_intro()

func _fort_center() -> Vector3:
	var c := Vector3.ZERO; var n := 0
	for b in get_tree().get_nodes_in_group("blocks"):
		c += (b as Node3D).global_position; n += 1
	return c / max(n, 1) if n > 0 else Vector3(0, 2, -45)

# ------------------------------------------------------------------ flow
func _intro() -> void:
	state = "intro"
	var fc := _fort_center()
	cam.focus = fc
	var from := Transform3D(Basis.looking_at(Vector3(-1, -0.25, -0.4), Vector3.UP), fc + Vector3(18, 9, 12))
	var to := Transform3D(Basis.looking_at(Vector3(0.5, -0.2, -1.0), Vector3.UP), fc + Vector3(-14, 5, 16))
	cam.start_flyover(from, to, 5.0)
	hud.level_card(data)
	await get_tree().create_timer(0.5 if Game.autotest != "" else 4.2).timeout
	if state != "intro": return
	Block.armed = true
	_next_hero()

func skip_intro() -> void:
	if state == "intro":
		hud.hide_level_card()
		Block.armed = true
		_next_hero()

func _next_hero() -> void:
	if hero_index >= roster.size():
		_lose(); return
	var t: String = roster[hero_index]
	current = Hero.new().setup(t)
	add_child(current)
	sling.load_hero(current)
	sling.set_preview_visible(true)
	state = "aim"
	cam.mode = "aim"
	cam.focus = _fort_center()
	hud.set_roster(roster, hero_index)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_aim_locked = false
	if hero_index == 0: aim_point = _default_aim_point()
	var walkthrough: bool = tutorial != null and tutorial.full
	if not _ability_hint_shown.has(t) and not walkthrough:
		_ability_hint_shown[t] = true
		hud.hint("%s · %s" % [Levels.HEROES[t].name, Levels.HEROES[t].ability], Levels.HEROES[t].hint)
	if hero_index == 0 and data.has("tip") and not walkthrough: hud.tip(data.tip)

func _default_aim_point() -> Vector3:
	# start aimed at the nearest enemy so the very first arc already shows the idea
	var best := _fort_center(); var bd := INF
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e and not e.dead:
			var d := e.global_position.distance_to(sling.global_position)
			if d < bd: bd = d; best = e.global_position + Vector3(0, 0.6, 0)
	return best

## World point under a screen position: physics first, then the ground plane, then a far wall.
func point_under(screen: Vector2) -> Vector3:
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 400.0)
	var ex: Array[RID] = []
	if sling.loaded: ex.append(sling.loaded.get_rid())
	q.exclude = ex
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r:
		var hp: Vector3 = r.position
		if hp.distance_to(sling.global_position) > 6.0: return hp
	# no useful hit (sky): use a vertical plane through the fort so the aim keeps working
	var fc := _fort_center()
	var plane := Plane(Vector3(0, 0, 1), fc.z)
	var ip: Variant = plane.intersects_ray(from, dir)
	return ip if ip != null else fc

func fire() -> void:
	if state != "aim" or sling.pull < 0.08: return
	if tutorial and tutorial.has_method("on_fired"): tutorial.on_fired()
	var h := sling.fire()
	if h == null: return
	_pulling = false
	current = h
	hero_index += 1
	h.settled.connect(_on_hero_settled)
	state = "flying"
	cam.target = h
	cam.mode = "chase"
	cam.fov += 9.0  # launch kick, eased back by the chase camera
	hud.set_roster(roster, hero_index, true)
	hud.ability_prompt(Levels.HEROES[h.type].ability)

func register_clone(c: Hero) -> void:
	clones.append(c)
	c.settled.connect(func(_h): pass)

func _on_hero_settled(_h: Hero) -> void:
	if state != "flying": return
	state = "settle"
	_settle_t = 0.0
	hud.ability_prompt("")
	cam.focus = _fort_center()
	cam.mode = "overview"

func _process(dt: float) -> void:
	_combo_t -= dt
	if _combo_t <= 0.0: _combo = 0
	match state:
		"aim": _aim_process(dt)
		"flying":
			if Input.is_action_just_pressed("ability") and current and current.can_use_ability():
				current.use_ability()
		"settle":
			_settle_t += dt
			var moving := 0
			for b in get_tree().get_nodes_in_group("damageable"):
				if b is RigidBody3D and not (b as RigidBody3D).sleeping and (b as RigidBody3D).linear_velocity.length() > 0.4: moving += 1
			if (_settle_t > 1.5 and moving == 0) or _settle_t > 4.5:
				_end_turn()

func _end_turn() -> void:
	for c in clones:
		if is_instance_valid(c): c.queue_free()
	clones.clear()
	if is_instance_valid(current): current.queue_free()
	if enemies_left <= 0: return
	if boss and is_instance_valid(boss) and not boss.dead:
		state = "boss_turn"
		await _boss_turn()
	_next_hero()

func _boss_turn() -> void:
	_boss_turns += 1
	cam.focus = boss.global_position
	cam.mode = "killcam"
	var lines := [["perchta_taunt_1", "Little lights, gone out in my long dark."], ["perchta_taunt_2", "Every dawn ends. I am what comes after."],
		["perchta_taunt_3", "Stack the ice higher, my shades!"], ["perchta_taunt_4", "You will freeze before the sun ever comes back."]]
	var l: Array = lines[(_boss_turns - 1) % lines.size()]
	Audio.voice(l[0], l[1], "Perchta")
	Fx.frost_burst(self, boss.global_position + Vector3(0, 2, 0), 6.0)
	await get_tree().create_timer(1.0).timeout
	if _boss_turns % 2 == 1:
		var z := -48.0 - randf() * 2.0  # authored scale, builder applies 0.72
		builder.build([["wall", randf_range(-3, 3), z, {"len": 5, "height": 1, "mat": "ice"}]])
	else:
		var e := builder.enemy("shade", Vector3(randf_range(-6, 6), world.height_at(0, -38) + 6.0, -38))
		e.sleeping = false
		enemies_left += 1
		hud.set_enemies(enemies_left)
	await get_tree().create_timer(1.6).timeout

func _aim_process(dt: float) -> void:
	var sens: float = Game.settings.sensitivity
	# keyboard / stick nudge the aim point across the ground (left/right and nearer/farther)
	var ax := Input.get_axis("aim_left", "aim_right")
	var ay := Input.get_axis("aim_up", "aim_down")
	if absf(ax) > 0.05 or absf(ay) > 0.05:
		_mouse_aim = false
		var fwd := (aim_point - sling.global_position); fwd.y = 0
		var dist := fwd.length(); fwd = fwd.normalized()
		var right := fwd.cross(Vector3.UP)
		aim_point += right * ax * dt * 12.0 * sens
		var inv := -1.0 if Game.settings.invert_y else 1.0
		aim_point += fwd * (-ay * inv) * dt * 14.0 * sens * clampf(dist / 30.0, 0.5, 2.0)
		var y := _ground_y(aim_point)
		aim_point.y = maxf(aim_point.y, y)
		aim_point.y = lerpf(aim_point.y, y + 0.6, dt * 6.0)
	elif _mouse_aim and not _pulling and _kb_power <= 0.0:
		aim_point = point_under(last_pointer)
	# keyboard: hold space to pull, let go to fire
	if Input.is_physical_key_pressed(KEY_SPACE):
		_kb_power = minf(_kb_power + dt * 0.75, 1.0)
		sling.pull = _kb_power
	elif _kb_power > 0.0:
		_kb_power = 0.0
		_release()
	# gamepad trigger pull
	var trig := Input.get_action_strength("pull")
	if trig > 0.05:
		sling.pull = trig
	elif _pad_pull_prev > 0.15:
		_release()
	_pad_pull_prev = trig
	if not _aim_locked:
		var power := sling.pull if sling.pull > 0.02 else sling.preview_power
		sling.aim_at(aim_point, power)
	hud.set_power(sling.pull)

func _ground_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 60, 0), p - Vector3(0, 60, 0))
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return (r.position as Vector3).y if r else world.height_at(p.x, p.z)

func _release() -> void:
	_pulling = false
	if sling.pull < 0.08:
		sling.pull = 0.0
		hud.tip("Hold the left mouse button and drag DOWN to pull the sling back, then let go.")
		return
	fire()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and state not in ["won", "lost"]:
		hud.toggle_pause(); get_viewport().set_input_as_handled(); return
	if get_tree().paused: return
	if state == "intro" and (event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		skip_intro(); return
	if event.is_action_pressed("restart") and state not in ["won"]:
		restart(); return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_H:
		hud.toggle_pause(); hud._open_howto(); return
	if state == "aim":
		var vh := get_viewport().get_visible_rect().size.y
		if event is InputEventMouseMotion:
			_mouse_aim = true
			last_pointer = event.position
			if _pulling:
				# drag down = pull back; 22% of the screen height is a full pull
				sling.pull = clampf(((event as InputEventMouseMotion).position.y - _press_y) / (vh * 0.22), 0.0, 1.0)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pulling = true
				_mouse_aim = true
				aim_point = point_under(event.position)
				last_pointer = event.position
				_press_y = event.position.y
				sling.pull = 0.0
				Audio.sfx("stretch")
				if tutorial and tutorial.has_method("on_grab"): tutorial.on_grab()
			elif _pulling:
				_release()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and _pulling:
			_pulling = false; sling.pull = 0.0   # cancel the pull
			get_viewport().set_input_as_handled(); return
	if event.is_action_pressed("overview") and state == "aim":
		cam.focus = _fort_center()
		cam.mode = "overview" if cam.mode == "aim" else "aim"

# ------------------------------------------------------------------ events
func on_block_destroyed(b: Block) -> void:
	var pts: int = Block.SCORE.get(b.kind, 300)
	_add_score(pts, b.global_position, false)

## Brief freeze-frame on big hits, the classic "hit-stop" that sells impact weight.
func hit_stop(duration := 0.06, scale := 0.05) -> void:
	if state in ["won", "lost"] or Engine.time_scale < 0.9: return
	Engine.time_scale = scale
	await get_tree().create_timer(duration, true, false, true).timeout
	if state not in ["won", "lost"]: Engine.time_scale = 1.0

func on_enemy_defeated(e: Enemy) -> void:
	enemies_left -= 1
	if enemies_left > 0: hit_stop(0.07 if not e.boss else 0.2)
	_last_kill_pos = e.global_position + Vector3(0, 1, 0)
	_combo += 1; _combo_t = 2.0
	_add_score(int(Enemy.DATA[e.kind].score), e.global_position + Vector3(0, 1.5, 0), true)
	cam.add_trauma(0.35 if not e.boss else 0.9)
	hud.set_enemies(enemies_left)
	if _combo >= 2:
		hud.banner(["", "", "DOUBLE!", "TRIPLE!", "QUAD!", "UNSTOPPABLE!"][min(_combo, 5)], Color(1.0, 0.8, 0.4))
	if e.boss:
		# Perchta falls: her shades come apart with her
		for n in get_tree().get_nodes_in_group("enemies"):
			var m := n as Enemy
			if m and m != e and not m.dead: m.die()
	if enemies_left <= 0 and state not in ["won", "lost"]:
		_win()

func on_ability(_h: Hero) -> void:
	hud.ability_prompt("")
	cam.add_trauma(0.2)

func _add_score(pts: int, pos: Vector3, big: bool) -> void:
	score += pts
	hud.set_score(score)
	Fx.popup(self, pos, str(pts), Color(1.0, 0.85, 0.5) if big else Color(0.9, 0.95, 1.0), 96 if big else 56)

func explode(pos: Vector3, radius: float, force: float, dmg: float, color := Color(1.0, 0.55, 0.2), visual := true) -> void:
	if visual:
		Fx.explosion(self, pos, radius * 0.7, color)
	else:
		Fx.shockwave(self, pos, radius, color)
		Fx.puff(self, pos, Color(0.9, 0.93, 1.0), 2.0)
	Audio.sfx_at("explosion" if visual else "slam", pos, 3.0)
	cam.add_trauma(0.6 if visual else 0.45)
	hit_stop(0.05)
	for n in get_tree().get_nodes_in_group("damageable"):
		var b := n as RigidBody3D
		if b == null or not is_instance_valid(b): continue
		var d := b.global_position.distance_to(pos)
		if d > radius: continue
		var fall := 1.0 - d / radius
		var dir := (b.global_position - pos + Vector3(0, 0.5, 0)).normalized()
		if not b.freeze:
			b.sleeping = false
			b.apply_central_impulse(dir * force * fall * sqrt(b.mass))
		b.call("take_damage", dmg * fall, "explosion")

func flash_freeze(pos: Vector3, radius: float) -> void:
	Fx.frost_burst(self, pos, radius)
	Audio.sfx_at("freeze", pos, 2.0)
	cam.add_trauma(0.3)
	for n in get_tree().get_nodes_in_group("damageable"):
		var d := (n as Node3D).global_position.distance_to(pos)
		if d > radius: continue
		if n is Block: (n as Block).freeze_solid()
		elif n is Enemy: (n as Enemy).take_damage(22.0 * (1.0 - d / radius) + 8.0, "freeze")

# ------------------------------------------------------------------ end states
func _win() -> void:
	state = "won"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.ability_prompt("")
	hud.cinematic_mode()
	if boss: hud.boss_bar(0.0, boss.max_hp)
	# slow-motion kill cam on the final blow
	cam.focus = _last_kill_pos
	cam.mode = "killcam"
	Engine.time_scale = 0.25
	hud.letterbox(true)
	Audio.sfx("final_blow", 2.0)
	await get_tree().create_timer(0.45, true, false, true).timeout
	Engine.time_scale = 1.0
	await get_tree().create_timer(1.2, true, false, true).timeout
	hud.letterbox(false)
	# bonus for every village light still burning
	var lit := life.lights_lit()
	if lit > 0:
		score += lit * 2000
		hud.set_score(score)
		hud.banner("+%s  %d LIGHTS SAVED" % [hud._fmt(lit * 2000), lit], UI.GOLD)
		Audio.sfx("bonus")
		await get_tree().create_timer(0.9, true, false, true).timeout
	# bonus for every hero left on the sling
	var unused := roster.size() - hero_index
	for i in unused:
		score += 10000
		hud.set_score(score)
		hud.banner("+10,000  UNUSED HERO", Color(0.7, 0.9, 1.0))
		Audio.sfx("bonus")
		await get_tree().create_timer(0.55).timeout
	var stars := 0
	for s in data.stars:
		if score >= s: stars += 1
	stars = max(stars, 1)
	var res: Dictionary = Game.record_result(data.id, score, stars)
	if res.beacon_lit != "":
		await _beacon_cinematic(res.beacon_lit)
	Audio.music("victory")
	hud.show_results(true, score, stars, res.new_best, data)

func _beacon_cinematic(id: String) -> void:
	var b: Node3D = world.beacons.get(id)
	if b == null: return
	var bp := b.global_position + Vector3(0, 9, 0)
	cam.start_flyover(cam.global_transform, Transform3D(Basis.looking_at(bp - (bp + Vector3(14, 2, 22)), Vector3.UP), bp + Vector3(14, 2, 22)), 2.2)
	await get_tree().create_timer(2.0).timeout
	world.light_beacon(id)
	Audio.sfx("beacon_ignite", 4.0)
	cam.add_trauma(0.3)
	var names := {"hearth": "THE HEARTH BEACON BURNS", "pines": "THE PINE BEACON BURNS", "peak": "THE PEAK BEACON BURNS"}
	hud.banner(names.get(id, "A BEACON BURNS"), Color(1.0, 0.7, 0.35), 3.0)
	Audio.voice("narr_beacon_" + id, "One more light against the dark.", "Narrator")
	await get_tree().create_timer(3.2).timeout

func _lose() -> void:
	state = "lost"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.music("defeat")
	Audio.voice("bark_lose", "The dark holds... for now.", "Santa")
	hud.show_results(false, score, 0, false, data)

func restart() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	Game.go("level", {"id": data.id})

func quit_to_map() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.go("journey", {"chapter": data.chapter})

func next_level() -> void:
	Engine.time_scale = 1.0
	var n := Game.next_level(data.id)
	if data.has("boss"):
		Game.go("story", {"id": "finale"})
	elif n == "":
		Game.go("journey", {})
	elif Levels.get_level(n).chapter != data.chapter:
		Game.go("story", {"id": "chapter_" + Levels.get_level(n).chapter, "then": n})
	else:
		Game.go("level", {"id": n})

# ------------------------------------------------------------------ automation (silent tests)
func debug_fire(yaw_deg: float, pitch_deg: float, power: float) -> void:
	if state == "intro": skip_intro()
	await get_tree().process_frame
	_aim_locked = true
	sling.yaw = deg_to_rad(yaw_deg); sling.pitch = deg_to_rad(pitch_deg); sling.pull = power
	fire()
