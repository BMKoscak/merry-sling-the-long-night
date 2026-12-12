class_name LivingWorld
extends Node3D
## Makes a battle map feel alive. The valley is dressed for the festival (lantern posts, string
## lights, a decorated tree, present piles) and villagers potter about. Roaming shades raid it:
## they walk to lanterns and snuff them, smash presents, scare villagers and lob snowballs at the
## sling. Raiders count as enemies; every light still burning at the end pays a bonus.

const VILLAGER_MODEL := "res://assets/characters/elf.glb"
const SHADE_SPEED := 1.7
const BULB_COLORS := [Color(2.2, 0.35, 0.3), Color(0.4, 2.0, 0.5), Color(2.4, 1.7, 0.4), Color(0.5, 0.9, 2.4)]

var level: Level
var world: WorldBuilder
var lanterns: Array[Dictionary] = []   # {root, light, bulb, pos, lit, side}
var presents: Array[Dictionary] = []   # {root, pos, intact, side}
var villagers: Array[Dictionary] = []  # {node, pos, target, state, t, side, base}
var raiders: Array[Dictionary] = []    # {e, side, target, state, t, throw_t}
var lights_total := 0
var _rng := RandomNumberGenerator.new()
var _bulb_on: StandardMaterial3D
var _bulb_off: StandardMaterial3D
var _strings: Array[MultiMeshInstance3D] = []
var _fc := Vector3(0, 0, -45)
var _half := 12.0

signal lights_changed(lit: int, total: int)

func setup(l: Level, raider_count: int, villager_count: int) -> LivingWorld:
	level = l
	world = l.world
	_rng.seed = hash(str(l.data.id))
	_fc = l._fort_center()
	# how wide the fort is, so all the life stays clear of it and of the firing line
	var minx := 0.0; var maxx := 0.0
	for b in get_tree().get_nodes_in_group("blocks"):
		var x := (b as Node3D).global_position.x - _fc.x
		minx = minf(minx, x); maxx = maxf(maxx, x)
	_half = clampf(maxf(-minx, maxx) + 5.0, 9.0, 22.0)
	_bulb_on = Mats.emissive(Color(1.0, 0.72, 0.35), 5.0)
	_bulb_off = StandardMaterial3D.new(); _bulb_off.albedo_color = Color(0.12, 0.16, 0.22); _bulb_off.roughness = 0.4
	_dress()
	for i in villager_count: _spawn_villager(-1 if i % 2 == 0 else 1)
	for i in raider_count: _spawn_raider(-1 if i % 2 == 0 else 1)
	lights_total = lanterns.size()
	return self

func lights_lit() -> int:
	var n := 0
	for L in lanterns: if L.lit: n += 1
	return n

func _ground(p: Vector3) -> Vector3:
	p.y = world.height_at(p.x, p.z)
	return p

# ------------------------------------------------------------------ dressing
func _dress() -> void:
	var z_near := -12.0
	var z_far := _fc.z - 10.0
	for side: int in [-1, 1]:
		var x := _fc.x + side * (_half + 4.0)
		var posts: Array[Vector3] = []
		var z := z_near
		while z >= z_far:
			var p := _ground(Vector3(x + _rng.randf_range(-1.0, 1.0), 0, z))
			posts.append(p)
			_lantern(p, side)
			z -= 7.5
		_string_lights(posts)
		# presents tucked beside every other post
		for i in range(1, posts.size(), 2):
			_presents(posts[i] + Vector3(-side * 1.8, 0, _rng.randf_range(-1.0, 1.0)), side)
		# a decorated tree on each flank of the fort
		_xmas_tree(_ground(Vector3(_fc.x + side * (_half + 9.0), 0, _fc.z + _rng.randf_range(-4.0, 4.0))))

func _lantern(p: Vector3, side: int) -> void:
	var root := Node3D.new(); root.position = p
	var post := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.07; cm.bottom_radius = 0.1; cm.height = 3.2
	post.mesh = cm; post.position.y = 1.6; post.material_override = Mats.pbr("brown_planks_04", 0.6, Color(0.35, 0.25, 0.2))
	root.add_child(post)
	var arm := MeshInstance3D.new(); var am := BoxMesh.new(); am.size = Vector3(0.9, 0.08, 0.08)
	arm.mesh = am; arm.position = Vector3(-side * 0.4, 3.1, 0); arm.material_override = post.material_override
	root.add_child(arm)
	var cage := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.32, 0.42, 0.32)
	cage.mesh = bm; cage.position = Vector3(-side * 0.8, 2.82, 0)
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color(0.1, 0.08, 0.06)
	cage.material_override = glass
	root.add_child(cage)
	var bulb := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.13; sm.height = 0.26
	bulb.mesh = sm; bulb.position = cage.position; bulb.material_override = _bulb_on
	root.add_child(bulb)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.36); light.light_energy = 3.2; light.omni_range = 9.0
	light.omni_attenuation = 1.4
	light.position = cage.position + Vector3(0, -0.2, 0)
	light.light_volumetric_fog_energy = 1.5
	root.add_child(light)
	# snow cap on top
	var cap := MeshInstance3D.new(); var cb := BoxMesh.new(); cb.size = Vector3(0.4, 0.08, 0.4)
	cap.mesh = cb; cap.position = cage.position + Vector3(0, 0.25, 0); cap.material_override = Mats.pbr("snow_02", 0.3)
	root.add_child(cap)
	add_child(root)
	lanterns.append({"root": root, "light": light, "bulb": bulb, "pos": p, "lit": true, "side": side, "targeted": false})

func _string_lights(posts: Array[Vector3]) -> void:
	if posts.size() < 2: return
	var pts: Array[Vector3] = []
	for i in posts.size() - 1:
		var a := posts[i] + Vector3(0, 3.15, 0)
		var b := posts[i + 1] + Vector3(0, 3.15, 0)
		for k in 12:
			var t := k / 12.0
			pts.append(a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.9, 0))
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	var sm := SphereMesh.new(); sm.radius = 0.07; sm.height = 0.14; sm.radial_segments = 6; sm.rings = 3
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.vertex_color_use_as_albedo = true
	sm.material = mat
	mm.mesh = sm; mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(Basis(), pts[i]))
		mm.set_instance_color(i, BULB_COLORS[i % BULB_COLORS.size()])
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_strings.append(mmi)

func _presents(p: Vector3, side: int) -> void:
	p = _ground(p)
	var root := Node3D.new(); root.position = p
	var cols := [Color(0.85, 0.12, 0.15), Color(0.15, 0.6, 0.25), Color(0.95, 0.75, 0.2), Color(0.2, 0.45, 0.9)]
	for i in 3:
		var s := _rng.randf_range(0.45, 0.75)
		var box := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(s, s * 0.8, s)
		box.mesh = bm
		var m := StandardMaterial3D.new(); m.albedo_color = cols[_rng.randi() % cols.size()]; m.roughness = 0.5
		box.material_override = m
		box.position = Vector3(_rng.randf_range(-0.5, 0.5), s * 0.4 + (0.6 if i == 2 else 0.0), _rng.randf_range(-0.5, 0.5))
		box.rotation.y = _rng.randf() * TAU
		var rib := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(s * 1.02, s * 0.82, 0.08)
		rib.mesh = rm; rib.material_override = Mats.emissive(Color(1.0, 0.9, 0.6), 0.6)
		box.add_child(rib)
		root.add_child(box)
	add_child(root)
	presents.append({"root": root, "pos": p, "intact": true, "side": side, "targeted": false})

func _xmas_tree(p: Vector3) -> void:
	var root := Node3D.new(); root.position = p
	var trunk := MeshInstance3D.new(); var tm := CylinderMesh.new(); tm.top_radius = 0.25; tm.bottom_radius = 0.3; tm.height = 1.2
	trunk.mesh = tm; trunk.position.y = 0.6; trunk.material_override = Mats.pbr("brown_planks_04", 0.6, Color(0.35, 0.25, 0.2))
	root.add_child(trunk)
	var green := StandardMaterial3D.new(); green.albedo_color = Color(0.08, 0.28, 0.14); green.roughness = 0.8
	var snowm := Mats.pbr("snow_02", 0.3)
	var bulbs: Array[Vector3] = []
	for i in 4:
		var c := MeshInstance3D.new(); var cn := CylinderMesh.new()
		var r := 2.4 - i * 0.5
		cn.top_radius = 0.0; cn.bottom_radius = r; cn.height = 2.0; cn.radial_segments = 10
		c.mesh = cn; c.position.y = 1.6 + i * 1.25; c.material_override = green
		root.add_child(c)
		var sc := MeshInstance3D.new(); var sn := CylinderMesh.new()
		sn.top_radius = 0.0; sn.bottom_radius = r * 0.55; sn.height = 0.9; sn.radial_segments = 10
		sc.mesh = sn; sc.position.y = c.position.y + 0.6; sc.material_override = snowm
		root.add_child(sc)
		for k in 9:
			var a := k / 9.0 * TAU + i
			bulbs.append(Vector3(cos(a) * r * 0.62, c.position.y - 0.35, sin(a) * r * 0.62))
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	var sm := SphereMesh.new(); sm.radius = 0.12; sm.height = 0.24; sm.radial_segments = 6; sm.rings = 3
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.vertex_color_use_as_albedo = true
	sm.material = mat
	mm.mesh = sm; mm.instance_count = bulbs.size()
	for i in bulbs.size():
		mm.set_instance_transform(i, Transform3D(Basis(), bulbs[i]))
		mm.set_instance_color(i, BULB_COLORS[i % BULB_COLORS.size()])
	mmi.multimesh = mm
	root.add_child(mmi)
	var star := MeshInstance3D.new(); var st := PrismMesh.new(); st.size = Vector3(0.6, 0.6, 0.15)
	star.mesh = st; star.position.y = 7.0; star.material_override = Mats.emissive(Color(1.0, 0.85, 0.3), 6.0)
	root.add_child(star)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.75, 0.45); l.light_energy = 2.5; l.omni_range = 11.0
	l.position.y = 3.0
	root.add_child(l)
	add_child(root)

# ------------------------------------------------------------------ villagers
func _spawn_villager(side: int) -> void:
	if not ResourceLoader.exists(VILLAGER_MODEL): return
	var n := Node3D.new()
	var m: Node3D = (load(VILLAGER_MODEL) as PackedScene).instantiate()
	m.scale = Vector3.ONE * 0.85
	n.add_child(m)
	var base := _ground(Vector3(_fc.x + side * (_half + _rng.randf_range(1.0, 8.0)), 0, _rng.randf_range(-14.0, _fc.z - 6.0)))
	n.position = base
	add_child(n)
	villagers.append({"node": n, "model": m, "target": base, "state": "idle", "t": _rng.randf_range(0.5, 3.0), "side": side, "hop": _rng.randf() * 10.0, "shout": 0.0})

func _villager_point(side: int) -> Vector3:
	return _ground(Vector3(_fc.x + side * (_half + _rng.randf_range(1.0, 9.0)), 0, _rng.randf_range(-14.0, _fc.z - 6.0)))

func _update_villagers(dt: float) -> void:
	for v in villagers:
		var n: Node3D = v.node
		v.t -= dt; v.hop += dt; v.shout -= dt
		# nearest raider decides whether we panic
		var threat := Vector3.INF; var td := 9.0
		for r in raiders:
			if not is_instance_valid(r.e): continue
			var e: Enemy = r.e
			if not e.dead:
				var d := e.global_position.distance_to(n.position)
				if d < td: td = d; threat = e.global_position
		var speed := 1.2
		if threat != Vector3.INF:
			if v.state != "flee" and v.shout <= 0.0:
				Fx.popup(level, n.position + Vector3(0, 2.0, 0), "!", Color(1.0, 0.4, 0.3), 72)
				v.shout = 3.0
			v.state = "flee"
			var away := n.position - threat; away.y = 0
			v.target = _ground(n.position + away.normalized() * 6.0)
			v.target.x = clampf(v.target.x, _fc.x - _half - 12.0, _fc.x + _half + 12.0) if absf(v.target.x - _fc.x) > _half else _fc.x + v.side * (_half + 1.0)
			speed = 4.8
		elif v.state == "flee":
			v.state = "idle"; v.t = 1.0
		elif v.state == "cheer":
			if v.t <= 0.0: v.state = "idle"
		elif v.t <= 0.0:
			v.state = "walk"; v.target = _villager_point(v.side); v.t = _rng.randf_range(4.0, 8.0)
		var to: Vector3 = v.target - n.position; to.y = 0
		var moving: bool = to.length() > 0.3 and v.state in ["walk", "flee"]
		if moving:
			n.position += to.normalized() * minf(speed * dt, to.length())
			n.position.y = world.height_at(n.position.x, n.position.z)
			n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), dt * 8.0)
		elif v.state == "walk":
			v.state = "idle"; v.t = _rng.randf_range(1.5, 4.0)
		var m: Node3D = v.model
		var hop_rate := 14.0 if v.state == "flee" else (10.0 if v.state == "cheer" else 8.0)
		var hop_h := 0.0
		if moving or v.state == "cheer": hop_h = absf(sin(v.hop * hop_rate)) * (0.35 if v.state == "cheer" else 0.12)
		m.position.y = hop_h
		m.rotation.z = sin(v.hop * hop_rate * 0.5) * (0.15 if moving else 0.03)

func _cheer_near(p: Vector3) -> void:
	var any := false
	for v in villagers:
		if (v.node as Node3D).position.distance_to(p) < 16.0:
			v.state = "cheer"; v.t = 2.5; any = true
	if any: Fx.popup(level, p + Vector3(0, 2.6, 0), "HOORAY!", Color(0.6, 1.0, 0.6), 60)

# ------------------------------------------------------------------ raiders
func _spawn_raider(side: int) -> void:
	var e := Enemy.new().setup("shade")
	e.roam = true
	e.max_hp_override = 8.0
	var p := _ground(Vector3(_fc.x + side * (_half + 2.0), 0, _fc.z + _rng.randf_range(-6.0, 6.0)))
	e.position = p
	level.fort_root.add_child(e)
	var r := {"e": e, "side": side, "target": {}, "state": "seek", "t": _rng.randf_range(6.0, 10.0), "throw_t": _rng.randf_range(5.0, 9.0), "snuffed": []}
	e.tree_exiting.connect(func():
		if e.dead and is_inside_tree() and level.state not in ["won", "lost"]:
			_cheer_near(e.global_position)
			_relight(r)
		if not r.target.is_empty() and r.target.has("ref"): r.target.ref.targeted = false)
	raiders.append(r)

## Beating a raider gives back every light it put out.
func _relight(r: Dictionary) -> void:
	var n := 0
	for L in r.snuffed:
		if L.lit: continue
		L.lit = true; L.targeted = false
		(L.bulb as MeshInstance3D).material_override = _bulb_on
		var light: OmniLight3D = L.light
		light.create_tween().tween_property(light, "light_energy", 3.2, 0.6)
		Fx.sparks(level, L.pos + Vector3(0, 2.8, 0), 20, 3.0, Color(1.0, 0.8, 0.4))
		n += 1
	r.snuffed.clear()
	if n > 0:
		var at: Vector3 = (r.e as Node3D).global_position if is_instance_valid(r.e) else (r.snuffed[0].pos if r.snuffed.size() > 0 else _fc)
		Fx.popup(level, at + Vector3(0, 3.4, 0), "LIGHTS RESTORED!", Color(1.0, 0.85, 0.4), 60)
		lights_changed.emit(lights_lit(), lights_total)

func _pick_target(r: Dictionary) -> Dictionary:
	var e: Enemy = r.e
	var best := {}; var bd := INF
	for L in lanterns:
		if L.lit and not L.targeted and L.side == r.side:
			var d := e.global_position.distance_to(L.pos)
			if d < bd: bd = d; best = {"kind": "lantern", "ref": L}
	for P in presents:
		if P.intact and not P.targeted and P.side == r.side:
			var d := e.global_position.distance_to(P.pos) + 4.0
			if d < bd: bd = d; best = {"kind": "present", "ref": P}
	if best.is_empty():
		best = {"kind": "wander", "pos": _ground(Vector3(_fc.x + r.side * (_half + _rng.randf_range(1.0, 6.0)), 0, _rng.randf_range(-16.0, _fc.z)))}
	else:
		best.ref.targeted = true
	return best

func _update_raiders(dt: float) -> void:
	var active := level.state in ["aim", "flying", "settle"]
	for r in raiders:
		if not is_instance_valid(r.e): continue
		var e: Enemy = r.e
		if e.dead: continue
		e.walk_vel = Vector3.ZERO
		if not active: continue
		r.t -= dt
		r.throw_t -= dt
		if r.target.is_empty(): r.target = _pick_target(r)
		var tgt: Vector3 = r.target.pos if r.target.kind == "wander" else r.target.ref.pos
		var to := tgt - e.global_position; to.y = 0
		match r.state:
			"seek":
				if to.length() > 1.4:
					if r.t <= 0.0:
						var step := to.normalized() * SHADE_SPEED
						e.walk_vel = step
						var np := e.global_position + step * dt
						np.y = world.height_at(np.x, np.z)
						e.global_position = np
						e.face(to)
					if r.t < -6.0: r.t = _rng.randf_range(0.6, 1.4)  # pause now and then to look around
				else:
					r.state = "wreck"; r.t = 3.5
					if r.target.kind != "wander":
						Fx.popup(level, e.global_position + Vector3(0, 2.0, 0), "HEHEHE", Color(0.6, 0.85, 1.0), 48)
			"wreck":
				e.agitate(dt)
				if r.t <= 0.0:
					_wreck(r)
					r.target = {}; r.state = "seek"; r.t = _rng.randf_range(2.5, 4.5)
		# snowballs at the sling, only while the player is lining up a shot
		if r.throw_t <= 0.0 and level.state == "aim":
			r.throw_t = _rng.randf_range(7.0, 11.0)
			_throw_snowball(e)

func _wreck(r: Dictionary) -> void:
	var e: Enemy = r.e
	match r.target.kind:
		"lantern":
			var L: Dictionary = r.target.ref
			if not L.lit: return
			L.lit = false
			r.snuffed.append(L)
			(L.bulb as MeshInstance3D).material_override = _bulb_off
			var light: OmniLight3D = L.light
			light.create_tween().tween_property(light, "light_energy", 0.0, 0.5)
			Fx.frost_burst(level, L.pos + Vector3(0, 2.8, 0), 2.0)
			Audio.sfx_at("freeze", L.pos, -4.0)
			Fx.popup(level, L.pos + Vector3(0, 3.6, 0), "LIGHT SNUFFED!", Color(0.55, 0.75, 1.0), 52)
			lights_changed.emit(lights_lit(), lights_total)
		"present":
			var P: Dictionary = r.target.ref
			if not P.intact: return
			P.intact = false
			var root: Node3D = P.root
			Fx.puff(level, P.pos + Vector3(0, 0.6, 0), Color(0.9, 0.9, 1.0), 1.2)
			Audio.sfx_at("break_crate", P.pos, -4.0)
			var tw := root.create_tween()
			tw.tween_property(root, "scale", Vector3(1.4, 0.15, 1.4), 0.25)
			Fx.popup(level, P.pos + Vector3(0, 2.0, 0), "PRESENTS!", Color(1.0, 0.5, 0.45), 48)

func _throw_snowball(e: Enemy) -> void:
	var cam := level.cam
	if cam == null: return
	var from := e.global_position + Vector3(0, 1.3, 0)
	var to := cam.global_position + cam.global_basis.z * -1.2 + Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.3, 0.1), 0)
	var ball := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.22; sm.height = 0.44
	ball.mesh = sm; ball.material_override = Mats.pbr("snow_02", 0.3)
	level.add_child(ball)
	ball.global_position = from
	e.agitate(0.5)
	var dur := clampf(from.distance_to(to) / 26.0, 1.0, 2.4)
	var arc := from.distance_to(to) * 0.12
	var tw := ball.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(ball): return
		var p := from.lerp(to, t)
		p.y += sin(t * PI) * arc
		ball.global_position = p, 0.0, 1.0, dur)
	tw.tween_callback(func():
		if is_instance_valid(ball): ball.queue_free()
		if level.state in ["aim", "flying", "settle"]:
			level.hud.snow_splat()
			level.cam.add_trauma(0.25)
			Audio.sfx("hero_hit", -6.0))

func _physics_process(dt: float) -> void:
	if level == null: return
	_update_raiders(dt)
	# any hero (or clone) that lands near a raider knocks it out: near misses still count
	var heroes: Array = level.clones.duplicate()
	if is_instance_valid(level.current): heroes.append(level.current)
	for h in heroes:
		if not is_instance_valid(h) or (h as Hero).freeze: continue
		var hp: Vector3 = (h as Node3D).global_position
		for r in raiders:
			if not is_instance_valid(r.e): continue
			var e: Enemy = r.e
			if not e.dead and hp.distance_to(e.global_position + Vector3(0, 0.6, 0)) < 2.4:
				e.take_damage(999.0, "hero")

func _process(dt: float) -> void:
	if level == null: return
	_update_villagers(dt)
