extends Node3D
## Journey: pick a chapter (each has its own live 3D backdrop and beacon) and a level.

const Levels := preload("res://scripts/data/levels.gd")

var args := {}
var world: WorldBuilder
var cam: Camera3D
var ui: Control
var chapter_idx := 0
var list_box: HBoxContainer
var detail: VBoxContainer
var tabs: HBoxContainer
var title_lbl: Label
var blurb_lbl: Label
var selected := ""
var _t := 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var want: String = args.get("chapter", "")
	if want == "":
		# open on the furthest unlocked chapter
		for i in Levels.CHAPTERS.size():
			if Game.level_unlocked(Levels.levels_in(Levels.CHAPTERS[i].id)[0].id): chapter_idx = i
	else:
		for i in Levels.CHAPTERS.size():
			if Levels.CHAPTERS[i].id == want: chapter_idx = i
	cam = Camera3D.new(); cam.fov = 55; cam.far = 9000
	add_child(cam)
	_build_ui()
	_show_chapter(chapter_idx)
	Audio.music("journey")

func _process(dt: float) -> void:
	_t += dt
	if world:
		var a := _t * 0.03
		var c := Vector3(0, 0, -45)
		cam.position = c + Vector3(sin(a) * 55.0, 26.0, cos(a) * 55.0 + 20.0)
		cam.position.y = world.height_at(cam.position.x, cam.position.z) + 18.0
		var b: Node3D = world.beacons.values()[0] if world.beacons.size() > 0 else null
		cam.look_at(b.global_position + Vector3(0, 6, 0) if b else c)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("skip") and e is InputEventKey and e.physical_keycode == KEY_ESCAPE:
		Game.go("title")
	if e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_LEFT_SHOULDER: _show_chapter(max(chapter_idx - 1, 0))
		if e.button_index == JOY_BUTTON_RIGHT_SHOULDER: _show_chapter(min(chapter_idx + 1, Levels.CHAPTERS.size() - 1))

func _build_ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	ui = Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); ui.theme = UI.theme()
	cl.add_child(ui)
	ui.add_child(UI.vignette())
	var g := Gradient.new(); g.set_color(0, Color(0, 0.01, 0.03, 0.0)); g.set_color(1, Color(0, 0.02, 0.08, 0.75))
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1); gt.width = 4; gt.height = 256
	var shade := TextureRect.new(); shade.texture = gt; shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)
	var top := HBoxContainer.new(); top.position = Vector2(80, 48)
	top.add_theme_constant_override("separation", 30)
	var back := UI.icon_button("‹", func(): Game.go("title"), "slate")
	back.tooltip_text = "Back to title (Esc)"
	back.add_theme_font_size_override("font_size", 34)
	top.add_child(back)
	tabs = HBoxContainer.new(); tabs.add_theme_constant_override("separation", 12)
	top.add_child(tabs)
	ui.add_child(top)
	var head := VBoxContainer.new(); head.position = Vector2(96, 250)
	head.add_child(UI.label("CHAPTER", 24, "body", 900, UI.ICE))
	title_lbl = UI.title("", 96)
	head.add_child(title_lbl)
	blurb_lbl = UI.label("", 26, "body", 900, UI.INK)
	blurb_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.14)); blurb_lbl.add_theme_constant_override("outline_size", 8)
	head.add_child(blurb_lbl)
	ui.add_child(head)
	list_box = HBoxContainer.new()
	list_box.add_theme_constant_override("separation", 18)
	list_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	list_box.position = Vector2(96, -350)
	ui.add_child(list_box)
	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", UI.panel_box())
	dp.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	dp.position = Vector2(-640, -360)
	dp.custom_minimum_size = Vector2(540, 0)
	detail = VBoxContainer.new(); detail.add_theme_constant_override("separation", 10)
	dp.add_child(detail)
	ui.add_child(dp)
	UI.add_snow_cap(dp, 18, true)

func _show_chapter(i: int) -> void:
	chapter_idx = i
	var ch: Dictionary = Levels.CHAPTERS[i]
	if world: world.queue_free()
	world = WorldBuilder.new(ch.env)
	add_child(world)
	world.add_beacon(ch.beacon, Vector3(-38, 0, -118), Game.progress.beacons.has(ch.beacon))
	for c in tabs.get_children(): c.queue_free()
	for k in Levels.CHAPTERS.size():
		var c2: Dictionary = Levels.CHAPTERS[k]
		var unlocked := Game.level_unlocked(Levels.levels_in(c2.id)[0].id)
		var lit: bool = Game.progress.beacons.has(c2.beacon)
		var b := UI.button(("★ " if lit else "") + c2.name.to_upper(), _show_chapter.bind(k), 20, "red" if k == i else "slate")
		b.custom_minimum_size = Vector2(210, 54)
		b.disabled = not unlocked
		if not unlocked: b.text = "🔒 " + c2.name.to_upper()
		tabs.add_child(b)
	title_lbl.text = ch.name.get_slice("·", 1).strip_edges()
	blurb_lbl.text = ch.blurb
	for c in list_box.get_children(): c.queue_free()
	var first_open: Control
	for lv in Levels.levels_in(ch.id):
		var card := _level_card(lv)
		list_box.add_child(card)
		if Game.level_unlocked(lv.id) and not Game.progress.stars.has(lv.id) and first_open == null: first_open = card
	if first_open == null and list_box.get_child_count() > 0: first_open = list_box.get_child(0)
	_select(Levels.levels_in(ch.id)[list_box.get_children().find(first_open)].id)
	(first_open as Button).grab_focus.call_deferred()

func _level_card(lv: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(250, 180)
	var unlocked := Game.level_unlocked(lv.id)
	var sb := UI.glass(22, 0.85)
	sb.bg_color = UI.NAVY_L.lerp(UI.NAVY, 0.4) if unlocked else Color(0.08, 0.11, 0.2, 0.9)
	sb.border_width_bottom = 8
	if not unlocked: sb.border_color = Color(1, 1, 1, 0.35)
	var sbh := sb.duplicate() as StyleBoxFlat; sbh.set_border_width_all(5); sbh.border_width_bottom = 9; sbh.border_color = UI.GOLD
	sbh.shadow_color = Color(UI.GOLD, 0.45); sbh.shadow_size = 18; sbh.shadow_offset = Vector2.ZERO
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("focus", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_stylebox_override("disabled", sb)
	b.disabled = not unlocked
	var vb := VBoxContainer.new(); vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 22; vb.offset_top = 18; vb.offset_right = -22; vb.offset_bottom = -18
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(UI.label(lv.id + ("  ·  BOSS" if lv.has("boss") else ""), 20, "body", 900, UI.ICE if unlocked else Color(1, 1, 1, 0.35)))
	var n := UI.label(lv.name if unlocked else "🔒 Locked", 30, "display", 400, UI.GOLD if unlocked else Color(1, 1, 1, 0.35))
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(n)
	var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(sp)
	var row := HBoxContainer.new()
	var got := int(Game.progress.stars.get(lv.id, 0))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for k in 3: row.add_child(UI.star_icon(k < got, 44 if k == 1 else 36))
	vb.add_child(row)
	for c in vb.find_children("*", "Control", true, false): (c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)
	b.focus_entered.connect(func(): _select(lv.id); Audio.sfx("ui_move", -6.0))
	b.mouse_entered.connect(func():
		if not b.disabled: b.grab_focus())
	b.pressed.connect(func(): _play(lv.id))
	return b

func _select(id: String) -> void:
	selected = id
	var lv := Levels.get_level(id)
	for c in detail.get_children(): c.queue_free()
	detail.add_child(UI.label("LEVEL " + id, 22, "body", 900, UI.ICE))
	detail.add_child(UI.title(lv.name, 52))
	var st := UI.label(lv.story, 21, "body", 700, UI.INK)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(st)
	var team := HBoxContainer.new(); team.add_theme_constant_override("separation", 4)
	for h in lv.heroes:
		var tr := TextureRect.new(); tr.texture = Portraits.get_tex(self, h)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.custom_minimum_size = Vector2(54, 54)
		team.add_child(tr)
	detail.add_child(UI.label("YOUR TEAM", 20, "body", 900, UI.ICE))
	detail.add_child(team)
	var best := int(Game.progress.best.get(id, 0))
	detail.add_child(UI.label("Best: %d" % best if best > 0 else "Not played yet", 21, "body", 900, UI.GOLD if best > 0 else UI.ICE))
	var play := UI.button("PLAY", func(): _play(id), 36, "green")
	play.disabled = not Game.level_unlocked(id)
	detail.add_child(play)

func _play(id: String) -> void:
	if not Game.level_unlocked(id): return
	Game.go("level", {"id": id})
