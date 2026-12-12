## (loaded by main.gd via preload)
extends RefCounted
## Trailer director. Each shot is recorded silently with Godot's Movie Maker:
##   godot --path . --write-movie out.avi --fixed-fps 30 --resolution 1920x1080 -- --autotest=trailer:<shot>
## It prints "MARK <label> <frame>" so tools/make_trailer.py can cut the clip.

static var main: Node

static func mark(label: String) -> void:
	print("MARK ", label, " ", Engine.get_frames_drawn())

static func wait(t: float) -> void:
	await main.get_tree().create_timer(t, true, false, true).timeout

## Drives the camera directly: the rig eases toward whatever we put in _desired.
static func hold(cam: CameraRig, pos: Vector3, look: Vector3, fov := 50.0) -> void:
	cam.mode = "free"
	cam._desired = Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)
	cam.global_transform = cam._desired
	cam.smooth = 30.0
	cam.fov = fov

static func dolly(cam: CameraRig, p0: Vector3, l0: Vector3, p1: Vector3, l1: Vector3, secs: float, fov0 := 50.0, fov1 := 50.0) -> void:
	cam.mode = "free"; cam.smooth = 30.0
	var t := 0.0
	while t < secs:
		var k := smoothstep(0.0, 1.0, t / secs)
		var p := p0.lerp(p1, k)
		cam._desired = Transform3D(Basis.looking_at(l0.lerp(l1, k) - p, Vector3.UP), p)
		cam.fov = lerpf(fov0, fov1, k)
		await main.get_tree().process_frame
		t += main.get_process_delta_time() / maxf(Engine.time_scale, 0.05)

static func open_level(id: String, hud := false) -> Level:
	Game.progress["tutorial_done"] = true
	Game.progress["seen_heroes"] = ["santa", "elf", "reindeer", "gingerbread", "snowman"]
	main._switch("level", {"id": id})
	await wait(2.5)
	var lv := main.current as Level
	lv.skip_intro()
	await wait(1.0)
	lv.hud.visible = hud
	if not hud:
		# a clean plate: no aiming arc or reticle in the cinematic shots
		lv.sling.set_process(false)
		for n in [lv.sling._dots, lv.sling._ghost, lv.sling._reticle, lv.sling._beam]:
			if n: n.visible = false
	return lv

static func enemies(lv: Level) -> Array:
	var out := []
	for n in lv.get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e and not e.dead: out.append(e)
	return out

## One real shot, played like the bot, with the in-game chase camera.
static func play_shot(lv: Level, rng: RandomNumberGenerator, target: Node3D = null, pull := 0.92, slow_pull := true) -> void:
	if target == null: target = Bot.pick_target(lv)
	if target == null: return
	lv._mouse_aim = false; lv._aim_locked = false
	lv.aim_point = target.global_position + Vector3(0, 0.6, 0)
	if slow_pull:
		# let the viewer see the arc stretch out as the sling is drawn back
		for i in 24:
			lv.sling.pull = pull * (i + 1) / 24.0
			await main.get_tree().process_frame
		await wait(0.35)
	else:
		lv.sling.pull = pull
		await wait(0.2)
	if lv.state != "aim": return
	lv.fire()
	var h := lv.current
	var used := false
	while lv.state == "flying" and is_instance_valid(h):
		await main.get_tree().physics_frame
		if not used and h.can_use_ability() and is_instance_valid(target):
			var d := h.global_position.distance_to(target.global_position)
			var lead := 7.0 if h.type in ["reindeer", "elf"] else 3.2
			if h.type == "santa": lead = 2.2
			if d < lead and (h.type != "santa" or h.global_position.y > target.global_position.y):
				h.use_ability(); used = true

static func run(m: Node, shot: String) -> void:
	main = m
	# keep game sound effects in the recording, but not the game's own music
	var mb := AudioServer.get_bus_index("Music")
	if mb >= 0: AudioServer.set_bus_mute(mb, true)
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	match shot:
		"title":
			# the heroes by the campfire, menu hidden
			main._switch("title", {}); await wait(5.0)
			main.current.ui.visible = false
			mark("in"); await wait(7.0); mark("out")
		"vista_village":
			var lv := await open_level("1-2")
			var fc := lv._fort_center()
			mark("in")
			await dolly(lv.cam, fc + Vector3(-22, 5.5, 44), fc + Vector3(-2, 3, 0), fc + Vector3(-6, 3.2, 21), fc + Vector3(1, 2.5, 0), 9.0, 50, 42)
			mark("out")
		"vista_pines":
			var lv := await open_level("2-1")
			var fc := lv._fort_center()
			mark("in")
			await dolly(lv.cam, fc + Vector3(-16, 2.2, 34), fc + Vector3(-4, 3, 0), fc + Vector3(7, 3.2, 17), fc + Vector3(0, 2.5, 0), 7.0, 52, 44)
			mark("out")
		"vista_peak":
			var lv := await open_level("3-1")
			var fc := lv._fort_center()
			mark("in")
			await dolly(lv.cam, fc + Vector3(26, 13, 44), fc + Vector3(0, 6, -30), fc + Vector3(-6, 8, 30), fc + Vector3(0, 5, -40), 7.0, 50, 46)
			mark("out")
		"vista_citadel":
			var lv := await open_level("3-4")
			var fc := lv._fort_center()
			var bp: Vector3 = lv.boss.global_position if lv.boss else fc
			mark("in")
			await dolly(lv.cam, fc + Vector3(0, 3.0, 42), bp + Vector3(0, 2, 0), bp + Vector3(2, 2.2, 11), bp + Vector3(0, 1.6, 0), 7.0, 45, 38)
			mark("out")
		"raider":
			# follow a shade as it walks to a lantern and snuffs it
			var lv := await open_level("1-2")
			var r: Dictionary = lv.life.raiders[0]
			var e: Enemy = r.e
			var side := float(r.side)
			mark("in")
			var t := 0.0
			while t < 16.0 and is_instance_valid(e):
				var p := e.global_position
				var cp := p + Vector3(side * 3.2, 1.4, 3.4)
				lv.cam.mode = "free"; lv.cam.smooth = 3.0; lv.cam.fov = 42.0
				lv.cam._desired = Transform3D(Basis.looking_at(p + Vector3(0, 0.9, 0) - cp, Vector3.UP), cp)
				if r.state == "wreck" and t > 4.0 and not r.has("_marked"):
					r["_marked"] = true; mark("wreck")
				await main.get_tree().process_frame
				t += main.get_process_delta_time()
			mark("out")
		"cheer":
			# a raider goes down and the villagers cheer
			var lv := await open_level("1-2")
			await wait(7.0)
			var r: Dictionary = lv.life.raiders[0]
			var e: Enemy = r.e
			var vp: Vector3 = e.global_position
			hold(lv.cam, vp + Vector3(float(r.side) * -6.0, 2.6, 8.0), vp + Vector3(0, 0.8, 0), 48)
			mark("in")
			await wait(1.2)
			e.take_damage(999.0, "hero")
			await wait(4.0)
			mark("out")
		_ when shot.begins_with("play:"):
			# real gameplay with the HUD on: "play:<level>:<shots>"
			var parts := shot.split(":")
			var lv := await open_level(parts[1], true)
			var n := int(parts[2]) if parts.size() > 2 else 3
			mark("in")
			for i in n:
				while lv.state not in ["aim", "won", "lost"]:
					await main.get_tree().process_frame
				if lv.state != "aim": break
				await wait(0.6)
				mark("shot%d" % i)
				await play_shot(lv, rng)
			var t0 := 0.0
			while lv.state not in ["aim", "won", "lost"] and t0 < 12.0:
				await main.get_tree().process_frame; t0 += main.get_process_delta_time()
			if lv.state == "won": await wait(9.0)
			else: await wait(1.0)
			mark("out")
		_ when shot.begins_with("finish:"):
			# clear a level down to its last shade, then film the winning shot, kill-cam and beacon
			var lv := await open_level(shot.substr(7), true)
			var es := enemies(lv)
			es.sort_custom(func(a, b): return a.global_position.y > b.global_position.y)
			for i in es.size() - 1:
				(es[i] as Enemy).take_damage(99999.0, "test")
			if lv.life: for r in lv.life.raiders:
				if is_instance_valid(r.e) and not (r.e as Enemy).dead: (r.e as Enemy).take_damage(999.0, "hero")
			await wait(2.0)
			lv.hud.visible = true
			mark("in")
			var last := enemies(lv)
			for tries in 4:
				if lv.state != "aim" or last.is_empty(): break
				await play_shot(lv, rng, last[0])
				while lv.state == "flying": await main.get_tree().process_frame
				last = enemies(lv)
			mark("won")
			await wait(12.0)
			mark("out")
	await wait(0.3)
