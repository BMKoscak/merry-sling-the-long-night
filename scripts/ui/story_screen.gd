extends Node3D
## Cinematic story beats. Each shot plays a Google Flow video if one exists in
## res://assets/video/<story>_<n>.ogv, otherwise a real-time 3D shot, with voiced narration and subtitles.

var args := {}
var world: WorldBuilder
var cam: Camera3D
var ui: Control
var line_lbl: Label
var speaker_lbl: Label
var video: VideoStreamPlayer
var _skip := false
var _shot_from := Transform3D()
var _shot_to := Transform3D()
var _shot_t := 0.0
var _shot_len := 1.0
var _props: Array[Node] = []

const STORIES := {
	"intro": [
		{"env": "village", "from": [Vector3(60, 30, 40), Vector3(0, 10, -60)], "to": [Vector3(40, 22, 10), Vector3(-20, 8, -90)], "lines": [
			["narr_intro_1", "Last winter, Krampus was beaten and every stolen present went home.", "Narrator"],
			["narr_intro_2", "Then came the longest night of the year, and the sun never rose.", "Narrator"]]},
		{"env": "citadel", "cast": {"perchta": Vector3(0, 0, -30)}, "from": [Vector3(10, 4, -18), Vector3(0, 3, -30)], "to": [Vector3(4, 3.2, -23), Vector3(0, 3.2, -30)], "lines": [
			["narr_intro_3", "Under the mountain, Krampus's mother woke up. Perchta, the winter witch.", "Narrator"],
			["perchta_intro", "My son was too soft. I will not be. The Star is mine, and the dawn with it.", "Perchta"]]},
		{"env": "village", "cast": {"santa": Vector3(-2, 0, -12), "elf": Vector3(0, 0, -11.4), "reindeer": Vector3(1.8, 0, -12.8)}, "fire": Vector3(0, 0, -14.5),
		 "from": [Vector3(0, 2.0, -4), Vector3(0, 1.2, -13)], "to": [Vector3(-1.5, 1.6, -7), Vector3(0, 1.0, -13)], "lines": [
			["santa_intro_1", "Three beacons stand between that witch and a night that never ends.", "Santa"],
			["santa_intro_2", "We light them one at a time. Load the sling.", "Santa"]]},
	],
	"chapter_pines": [
		{"env": "forest", "from": [Vector3(30, 20, 30), Vector3(0, 6, -60)], "to": [Vector3(-10, 14, 10), Vector3(0, 6, -80)], "lines": [
			["narr_pines_1", "The Hearth Beacon is burning again. Past it, the pines are thick with frost.", "Narrator"],
			["narr_pines_2", "Ginger has come to help. Shades build with ice here, and ice doesn't burn.", "Narrator"]]},
	],
	"chapter_peak": [
		{"env": "peak", "from": [Vector3(-40, 35, 20), Vector3(0, 20, -120)], "to": [Vector3(20, 28, -10), Vector3(0, 25, -140)], "lines": [
			["narr_peak_1", "Two beacons are lit. High above the clouds, Perchta's citadel catches the moonlight.", "Narrator"],
			["narr_peak_2", "Frostbert waits on the pass. He says he isn't afraid of the cold.", "Narrator"]]},
	],
	"finale": [
		{"env": "citadel", "star": Vector3(0, 6, -30), "from": [Vector3(8, 4, -18), Vector3(0, 6, -30)], "to": [Vector3(3, 12, -22), Vector3(0, 30, -60)], "lines": [
			["narr_finale_1", "The witch is gone. The Solstice Star climbs back into the sky.", "Narrator"]]},
		{"env": "dawn", "cast": {"santa": Vector3(-2, 0, -12), "elf": Vector3(0, 0, -11.4), "reindeer": Vector3(1.8, 0, -12.8), "gingerbread": Vector3(-3.6, 0, -11.2), "snowman": Vector3(3.4, 0, -11.6)},
		 "from": [Vector3(0, 1.8, -3), Vector3(0, 1.0, -12)], "to": [Vector3(0, 8, 6), Vector3(0, 12, -80)], "lines": [
			["narr_finale_2", "And for the first time in a very long night, the sun came up over the valley.", "Narrator"],
			["santa_finale", "Merry Christmas, everyone. Now let's get some sleep.", "Santa"]]},
	],
}

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	cam = Camera3D.new(); cam.fov = 42; cam.far = 9000
	add_child(cam)
	_build_ui()
	var id: String = args.get("id", "intro")
	Audio.music("story_" + id if id in ["intro", "finale"] else "story")
	_play(id)

func _build_ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	ui = Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); ui.theme = UI.theme()
	cl.add_child(ui)
	video = VideoStreamPlayer.new()
	video.set_anchors_preset(Control.PRESET_FULL_RECT)
	video.expand = true
	video.visible = false
	video.bus = "SFX"
	video.volume_db = -6.0
	video.loop = true
	ui.add_child(video)
	ui.add_child(UI.vignette())
	for top in [true, false]:
		var r := ColorRect.new(); r.color = Color.BLACK
		r.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		r.custom_minimum_size.y = 120
		if not top: r.position.y = -120
		ui.add_child(r)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.custom_minimum_size = Vector2(1400, 0)
	box.position = Vector2(-700, -250)
	speaker_lbl = UI.label("", 16, "display", 700, UI.EMBER, 8)
	speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(speaker_lbl)
	line_lbl = UI.label("", 38, "display", 500, UI.INK, 1)
	line_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line_lbl.add_theme_constant_override("outline_size", 10)
	box.add_child(line_lbl)
	ui.add_child(box)
	var hint := UI.label("CLICK or ENTER to skip", 20, "body", 900, Color(1, 1, 1, 0.6))
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); hint.position = Vector2(-200, -80)
	ui.add_child(hint)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("skip") or (e is InputEventMouseButton and e.pressed):
		_skip = true

func _play(id: String) -> void:
	var shots: Array = STORIES.get(id, [])
	for i in shots.size():
		if _skip: break
		await _shot(id, i, shots[i])
	Game.progress.seen_intro = true
	Game.save_game()
	var then: String = args.get("then", "")
	if id == "finale":
		Game.go("title")
	elif then != "":
		Game.go("level", {"id": then})
	else:
		Game.go("journey", {})

func _shot(id: String, idx: int, s: Dictionary) -> void:
	for p in _props:
		if is_instance_valid(p): p.queue_free()
	_props.clear()
	var vpath := "res://assets/video/%s_%d.ogv" % [id, idx + 1]
	var has_video := ResourceLoader.exists(vpath)
	if has_video:
		video.stream = load(vpath); video.visible = true; video.play()
	else:
		video.visible = false
		if world == null or world.preset != s.env:
			if world: world.queue_free()
			world = WorldBuilder.new(s.env)
			add_child(world)
		for h in s.get("cast", {}):
			var p: Vector3 = s.cast[h]
			p.y = world.height_at(p.x, p.z) + (0.4 if h == "perchta" else 0.0)
			var m: Node3D = (load("res://assets/characters/%s.glb" % h) as PackedScene).instantiate()
			m.position = p; m.scale = Vector3.ONE * (1.4 if h != "perchta" else 1.2)
			add_child(m); _props.append(m)
		if s.has("fire"): _props.append(world.add_campfire(s.fire))
		if s.has("star"):
			var st: Node3D = (load("res://assets/characters/solstice_star.glb") as PackedScene).instantiate()
			st.position = s.star; st.scale = Vector3.ONE * 3.0
			add_child(st); _props.append(st)
			var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.8, 0.45); l.light_energy = 8; l.omni_range = 40
			st.add_child(l)
			st.create_tween().tween_property(st, "position:y", 40.0, 9.0).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
		var f: Array = s.from; var t: Array = s.to
		var y0 := world.height_at(f[0].x, f[0].z); var y1 := world.height_at(t[0].x, t[0].z)
		_shot_from = Transform3D(Basis.looking_at(f[1] - f[0]), f[0] + Vector3(0, max(y0, 0.0), 0))
		_shot_to = Transform3D(Basis.looking_at(t[1] - t[0]), t[0] + Vector3(0, max(y1, 0.0), 0))
		_shot_t = 0.0
	var total := 0.0
	for line in s.lines: total += 2.5 + line[1].length() * 0.05
	_shot_len = total + 1.0
	for line in s.lines:
		if _skip: return
		speaker_lbl.text = "" if line[2] == "Narrator" else line[2].to_upper()
		line_lbl.text = line[1]
		line_lbl.modulate.a = 0.0
		line_lbl.create_tween().tween_property(line_lbl, "modulate:a", 1.0, 0.4)
		var d := Audio.voice(line[0])
		d = max(d, 2.5 + line[1].length() * 0.05)
		if Game.autotest != "": d = min(d, 1.2)
		await _wait_or_skip(d)
	line_lbl.create_tween().tween_property(line_lbl, "modulate:a", 0.0, 0.4)
	await _wait_or_skip(0.6)
	if has_video: video.stop()

func _wait_or_skip(t: float) -> void:
	var e := 0.0
	while e < t and not _skip:
		await get_tree().process_frame
		e += get_process_delta_time()

func _process(dt: float) -> void:
	if video.visible: return
	_shot_t += dt / _shot_len
	cam.global_transform = _shot_from.interpolate_with(_shot_to, smoothstep(0.0, 1.0, clamp(_shot_t, 0.0, 1.0)))
