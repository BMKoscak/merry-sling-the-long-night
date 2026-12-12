extends Node
const Levels := preload("res://scripts/data/levels.gd")
## Screen router with a cinematic fade between screens, plus silent automated test hooks.

const SCREENS := {
	"title": "res://scripts/ui/title_screen.gd",
	"journey": "res://scripts/ui/journey_screen.gd",
	"level": "res://scripts/game/level.gd",
	"story": "res://scripts/ui/story_screen.gd",
}

var current: Node
var fader: ColorRect
var _busy := false

func _ready() -> void:
	var cl := CanvasLayer.new(); cl.layer = 100
	add_child(cl)
	fader = ColorRect.new()
	fader.color = Color(0, 0, 0, 1)
	fader.set_anchors_preset(Control.PRESET_FULL_RECT)
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(fader)
	Game.screen_requested.connect(_switch)
	if Game.autotest != "":
		_run_autotest.call_deferred()
	else:
		_switch("title", {})

func _switch(screen: String, args: Dictionary) -> void:
	if _busy: return
	_busy = true
	get_tree().paused = false
	Engine.time_scale = 1.0
	var tw := create_tween()
	tw.tween_property(fader, "color:a", 1.0, 0.35 if current else 0.0)
	await tw.finished
	if current: current.queue_free()
	await get_tree().process_frame
	if screen == "level": Game.current_level = args.get("id", "1-1")
	var s: Node = (load(SCREENS[screen]) as GDScript).new()
	if "args" in s: s.set("args", args)
	add_child(s)
	current = s
	await get_tree().create_timer(0.15).timeout
	var tw2 := create_tween()
	tw2.tween_property(fader, "color:a", 0.0, 0.8)
	_busy = false

# ------------------------------------------------------------------ silent autotest
# godot --audio-driver Dummy -- --autotest=<mode>  (see tools/screenshot.ps1)
## Injects a real mouse event so tests exercise the same input path a player does.
func _mouse(button: MouseButton, pressed: bool, vpos: Vector2, drag := false) -> void:
	# tests think in viewport (1920x1080 design) space; real events arrive in window pixels
	var pos: Vector2 = get_viewport().get_final_transform() * vpos
	if button == MOUSE_BUTTON_NONE:
		var m := InputEventMouseMotion.new()
		m.position = pos; m.global_position = pos
		if drag: m.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(m)
	else:
		var b := InputEventMouseButton.new()
		b.button_index = button; b.pressed = pressed; b.position = pos; b.global_position = pos
		Input.parse_input_event(b)

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://").path_join("_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join(name + ".png"))
	print("SHOT ", name)

func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout

func _run_autotest() -> void:
	var mode := Game.autotest
	print("AUTOTEST ", mode)
	match mode:
		"title":
			_switch("title", {}); await _wait(9.0); await _shot("title")
		"journey":
			_switch("journey", {}); await _wait(8.0); await _shot("journey")
		"tutorial":
			# a brand-new player in level 1-1, doing exactly what the coach asks
			Game.progress.erase("tutorial_done"); Game.progress.erase("seen_heroes")
			_switch("level", {"id": "1-1"}); await _wait(2.0)
			var lv := current as Level
			lv.skip_intro(); await _wait(3.0)
			var vh := get_viewport().get_visible_rect().size.y
			var off := Vector2(560, 760)
			_mouse(MOUSE_BUTTON_NONE, false, off); await _wait(1.0); await _shot("tut_1_point")
			var tgt := lv.cam.unproject_position(lv._default_aim_point())
			for i in 10:
				tgt = lv.cam.unproject_position(lv._default_aim_point())
				_mouse(MOUSE_BUTTON_NONE, false, off.lerp(tgt, (i + 1) / 10.0)); await get_tree().process_frame
			await _wait(0.8); await _shot("tut_2_on_target")
			_mouse(MOUSE_BUTTON_LEFT, true, tgt); await _wait(0.6); await _shot("tut_3_pull")
			for i in 10:
				_mouse(MOUSE_BUTTON_NONE, false, tgt + Vector2(0, vh * 0.2 * (i + 1) / 10.0), true); await get_tree().process_frame
			await _wait(0.4); await _shot("tut_4_release")
			_mouse(MOUSE_BUTTON_LEFT, false, tgt + Vector2(0, vh * 0.2))
			await _wait(0.1)
			var t0 := Time.get_ticks_msec()
			while not lv.tutorial._slowmo and Time.get_ticks_msec() - t0 < 6000 and lv.state == "flying":
				await get_tree().process_frame
			print("FLIGHT ts=", Engine.time_scale, " slowmo=", lv.tutorial._slowmo, " state=", lv.state, " hero=", lv.current.global_position if lv.current else Vector3.ZERO, " v=", lv.current.linear_velocity if lv.current else Vector3.ZERO, " frozen=", lv.current.freeze if lv.current else false, " t=", Time.get_ticks_msec() - t0)
			await _wait(0.15); await _shot("tut_5_click")
			Input.action_press("ability"); await get_tree().process_frame; Input.action_release("ability")
			while lv.state not in ["aim", "won", "lost"] and Time.get_ticks_msec() - t0 < 15000:
				await get_tree().process_frame
			await _wait(0.6); await _shot("tut_6_done")
			print("TUTORIAL step=", lv.tutorial.step, " score=", lv.score, " enemies=", lv.enemies_left)
		"credits":
			_switch("title", {}); await _wait(3.0)
			current.ui.add_child(preload("res://scripts/ui/credits_panel.gd").new()); await _wait(1.0); await _shot("credits")
		"settings":
			_switch("title", {}); await _wait(3.0)
			current.ui.add_child(preload("res://scripts/ui/settings_panel.gd").new()); await _wait(1.0); await _shot("settings")
		"howto":
			_switch("title", {}); await _wait(3.0)
			current.ui.add_child(preload("res://scripts/ui/howto_panel.gd").new()); await _wait(1.5); await _shot("howto")
		"life":
			# watch the village for a while: raiders walk, snuff lights, throw snowballs
			_switch("level", {"id": "1-2"}); await _wait(2.0)
			var lv := current as Level
			lv.skip_intro(); await _wait(2.0); await _shot("life_0")
			lv.cam.mode = "overview"; await _wait(5.0); await _shot("life_overview")
			lv.cam.mode = "aim"; await _wait(5.0); await _shot("life_5")
			await _wait(8.0); await _shot("life_13")
			print("LIFE lights=", lv.life.lights_lit(), "/", lv.life.lights_total, " raiders=", lv.life.raiders.size(), " villagers=", lv.life.villagers.size(), " enemies=", lv.enemies_left, " roster=", lv.roster.size(), " fps=", Engine.get_frames_per_second())
		"pause":
			_switch("level", {"id": "2-1"}); await _wait(2.0)
			(current as Level).skip_intro(); await _wait(2.5); await _shot("hud")
			(current as Level).hud.toggle_pause(); await _wait(1.0); await _shot("pause")
		"story":
			_switch("story", {"id": "intro"}); await _wait(6.0); await _shot("story")
		"portraits":
			_switch("level", {"id": "1-2"}); await _wait(7.0); await _shot("roster")
		_ when mode.begins_with("trailer:"):
			await preload("res://scripts/debug/trailer.gd").run(self, mode.substr(8))
		_ when mode.begins_with("perf:"):
			var pid := mode.substr(5)
			_switch("level", {"id": pid}); await _wait(2.5)
			var pl := current as Level
			pl.skip_intro(); await _wait(2.0)
			var env: Environment = pl.world.env
			var vp := get_viewport()
			var tests := [
				["baseline", func(): pass],
				["no_sdfgi", func(): env.sdfgi_enabled = false],
				["no_volfog", func(): env.volumetric_fog_enabled = false],
				["no_ssao", func(): env.ssao_enabled = false],
				["no_glow", func(): env.glow_enabled = false],
				["no_taa", func(): vp.use_taa = false],
				["no_shadows", func(): pl.world.sun.shadow_enabled = false],
				["no_dof", func(): for c in pl.world.get_children(): if c is WorldEnvironment: c.camera_attributes = null],
				["hide_trees", func(): for c in pl.world.get_children(): if c is MultiMeshInstance3D: c.visible = false],
				["hide_snow", func(): if pl.world.snow: pl.world.snow.visible = false],
			]
			for t in tests:
				Game.apply_settings(); pl.world._apply_quality()
				env.glow_enabled = true; vp.use_taa = true
				t[1].call()
				await _wait(1.0)
				var f := 0.0
				for i in 30:
					await _wait(0.05); f += Engine.get_frames_per_second()
				print("PERF %-12s fps %5.1f  draw %d  prims %d" % [t[0], f / 30.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		_ when mode.begins_with("bot:"):
			var which := mode.substr(4)
			var ids: Array = Levels.order() if which == "all" else which.split(",")
			var rng := RandomNumberGenerator.new(); rng.seed = int(OS.get_environment("BOT_SEED")) if OS.get_environment("BOT_SEED") != "" else 4242
			for lid in ids:
				_switch("level", {"id": lid}); await _wait(2.5)
				var bl := current as Level
				bl.skip_intro(); await _wait(1.2)
				var r: Dictionary = await Bot.play(self, bl, rng)
				print("BOT ", JSON.stringify(r))
				if r.result == "won": await _wait(2.0); await _shot("bot_" + lid)
		_ when mode.begins_with("win:"):
			var wid := mode.substr(4)
			_switch("level", {"id": wid}); await _wait(3.0)
			var wl := current as Level
			wl.skip_intro(); await _wait(1.0)
			for e in wl.get_tree().get_nodes_in_group("damageable"):
				if e is Enemy: (e as Enemy).take_damage(99999.0, "test")
			await _wait(0.25); await _shot(wid + "_killcam")
			await _wait(8.0); await _shot(wid + "_win")
			await _wait(4.0); await _shot(wid + "_results")
			print("WIN SCORE ", wl.score, " STATE ", wl.state)
		_:
			# level ids: play one shot and capture key moments
			var id := mode if mode.contains("-") else "1-1"
			_switch("level", {"id": id})
			await _wait(1.6); await _shot(id + "_intro")
			await _wait(1.6)
			var lv := current as Level
			if lv:
				lv.skip_intro()
				await _wait(3.0)
				# play it like a person: point at the nearest shade, press, drag down, let go
				var tgt := lv._default_aim_point()
				var sp := lv.cam.unproject_position(tgt)
				Input.warp_mouse(get_viewport().get_final_transform() * sp)
				_mouse(MOUSE_BUTTON_NONE, false, sp)
				await _wait(1.0); await _shot(id + "_point")
				_mouse(MOUSE_BUTTON_LEFT, true, sp)
				var vh := get_viewport().get_visible_rect().size.y
				for i in 12:
					var p2 := sp + Vector2(0, vh * 0.22 * 0.85 * (i + 1) / 12.0)
					_mouse(MOUSE_BUTTON_NONE, false, p2, true)
					await get_tree().process_frame
				await _wait(0.5); await _shot(id + "_aim")
				lv.hud.visible = false; await _shot(id + "_aim_clean"); lv.hud.visible = true
				_mouse(MOUSE_BUTTON_LEFT, false, sp + Vector2(0, vh * 0.22 * 0.85))
				await _wait(0.9); await _shot(id + "_flight")
				await _wait(1.2); await _shot(id + "_impact")
				await _wait(3.0); lv.hud.visible = false; await _shot(id + "_after")
				print("SCORE ", lv.score, " ENEMIES ", lv.enemies_left, " STATE ", lv.state)
	await _wait(0.5)
	get_tree().quit()
