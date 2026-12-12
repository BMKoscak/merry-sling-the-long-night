extends CanvasLayer
## In-battle HUD: score, star meter, shades left, hero roster with live portraits,
## power gauge, ability prompt, banners, subtitles, boss bar, level card, pause and results.

const Levels := preload("res://scripts/data/levels.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")

var level
var root: Control
var score_label: Label
var score_shown := 0.0
var score_target := 0
var star_bar: ProgressBar
var star_marks: Array[Label] = []
var enemies_label: Label
var lights_label: Label
var lights_pill: PanelContainer
var _splats: Array[Control] = []
var roster_box: HBoxContainer
var power_ring: Control
var power := 0.0
var ability_label: Label
var banner_label: Label
var hint_panel: PanelContainer
var tip_label: Label
var subtitle_label: Label
var boss_box: VBoxContainer
var boss_fill: ProgressBar
var card: Control
var bars: Array[ColorRect] = []
var pause_layer: Control
var results_layer: Control

func setup(l) -> void:
	level = l
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UI.theme()
	add_child(root)
	root.add_child(UI.vignette())
	_build_letterbox()
	_build_top()
	_build_bottom()
	_build_center()
	Audio.subtitle.connect(_on_subtitle)
	set_score(0)
	set_enemies(level.enemies_left)

func _pill() -> StyleBoxFlat:
	var sb := UI.glass(22, 0.8)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = 22; sb.content_margin_right = 22; sb.content_margin_top = 8; sb.content_margin_bottom = 10
	return sb

func _anchor(c: Control, preset: int, offset := Vector2.ZERO) -> Control:
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 0)
	c.position += offset
	return c

# ------------------------------------------------------------------ build
func _build_top() -> void:
	# top-left: level identity
	var tl := PanelContainer.new()
	tl.position = Vector2(36, 30)
	tl.add_theme_stylebox_override("panel", _pill())
	var tlv := VBoxContainer.new(); tlv.add_theme_constant_override("separation", -4)
	var ch := Levels.chapter(level.data.chapter)
	tlv.add_child(UI.label("LEVEL %s  ·  %s" % [level.data.id, ch.name.to_upper()], 15, "body", 900, UI.ICE))
	tlv.add_child(UI.label(level.data.name, 30, "display", 400, UI.GOLD))
	tl.add_child(tlv)
	root.add_child(tl)
	# top-center: score + star meter
	var tc := VBoxContainer.new()
	tc.alignment = BoxContainer.ALIGNMENT_CENTER
	tc.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tc.custom_minimum_size = Vector2(420, 0)
	tc.position = Vector2(-210, 26)
	score_label = UI.label("0", 50, "display", 400, UI.INK)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.add_theme_constant_override("outline_size", 12)
	tc.add_child(score_label)
	var meter := Control.new(); meter.custom_minimum_size = Vector2(420, 22)
	star_bar = ProgressBar.new()
	star_bar.show_percentage = false
	star_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	star_bar.offset_top = 5; star_bar.offset_bottom = -5
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(UI.NAVY, 0.85); bg.set_corner_radius_all(8); bg.set_border_width_all(2); bg.border_color = Color(1, 1, 1, 0.9)
	var fg := StyleBoxFlat.new(); fg.bg_color = UI.GOLD; fg.set_corner_radius_all(8)
	star_bar.add_theme_stylebox_override("background", bg); star_bar.add_theme_stylebox_override("fill", fg)
	star_bar.max_value = level.data.stars[2]
	meter.add_child(star_bar)
	for i in 3:
		var s := UI.star_icon(false, 30)
		s.position = Vector2(420.0 * level.data.stars[i] / level.data.stars[2] - 15, -10)
		meter.add_child(s); star_marks.append(s)
	tc.add_child(meter)
	root.add_child(tc)
	# top-right: shades remaining
	var trow := HBoxContainer.new(); trow.add_theme_constant_override("separation", 12)
	trow.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	trow.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	trow.offset_right = -36; trow.offset_top = 30
	var tr := PanelContainer.new()
	tr.add_theme_stylebox_override("panel", _pill())
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 10)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", -6)
	vb.add_child(UI.label("SHADES LEFT", 14, "body", 900, UI.ICE))
	enemies_label = UI.label("0", 34, "display", 400, UI.INK)
	enemies_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(enemies_label)
	hb.add_child(vb)
	tr.add_child(hb)
	trow.add_child(tr)
	lights_pill = PanelContainer.new()
	lights_pill.add_theme_stylebox_override("panel", _pill())
	var lv2 := VBoxContainer.new(); lv2.add_theme_constant_override("separation", -6)
	lv2.add_child(UI.label("VILLAGE LIGHTS", 14, "body", 900, UI.GOLD))
	lights_label = UI.label("0", 34, "display", 400, UI.INK)
	lights_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv2.add_child(lights_label)
	lights_pill.add_child(lv2)
	lights_pill.visible = false
	trow.add_child(lights_pill)
	trow.move_child(lights_pill, 0)
	var pb := UI.icon_button("II", func(): toggle_pause(), "red")
	pb.tooltip_text = "Pause (Esc)"
	pb.focus_mode = Control.FOCUS_NONE
	trow.add_child(pb)
	root.add_child(trow)
	# boss bar
	boss_box = VBoxContainer.new()
	boss_box.visible = false
	boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_box.custom_minimum_size = Vector2(760, 0)
	boss_box.position = Vector2(-380, 138)
	var bl := UI.label("", 26, "display", 400, UI.GOLD)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bl.name = "Name"
	boss_box.add_child(bl)
	boss_fill = ProgressBar.new(); boss_fill.show_percentage = false; boss_fill.custom_minimum_size = Vector2(760, 24)
	var bbg := StyleBoxFlat.new(); bbg.bg_color = Color(UI.NAVY, 0.9); bbg.set_corner_radius_all(12); bbg.set_border_width_all(4); bbg.border_color = Color.WHITE
	var bfg := StyleBoxFlat.new(); bfg.bg_color = Color("#8a5cff"); bfg.set_corner_radius_all(12); bfg.border_width_bottom = 6; bfg.border_color = Color("#4a2aa8")
	boss_fill.add_theme_stylebox_override("background", bbg); boss_fill.add_theme_stylebox_override("fill", bfg)
	boss_box.add_child(boss_fill)
	root.add_child(boss_box)

func _build_bottom() -> void:
	roster_box = HBoxContainer.new()
	roster_box.add_theme_constant_override("separation", 10)
	roster_box.alignment = BoxContainer.ALIGNMENT_CENTER
	roster_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	roster_box.custom_minimum_size = Vector2(900, 120)
	roster_box.position = Vector2(-450, -150)
	root.add_child(roster_box)
	ability_label = UI.label("", 30, "display", 400, UI.GOLD)
	ability_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ability_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ability_label.custom_minimum_size = Vector2(900, 0)
	ability_label.position = Vector2(-450, -200)
	root.add_child(ability_label)
	power_ring = Control.new()
	power_ring.custom_minimum_size = Vector2(140, 140)
	power_ring.size = Vector2(140, 140)
	power_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	power_ring.draw.connect(_draw_power)
	root.add_child(power_ring)
	# controls legend
	var legend := UI.label("POINT at a target  ·  PRESS + DRAG DOWN to pull  ·  LET GO to fire\nCLICK in flight: special  ·  RIGHT-CLICK: cancel / view fort  ·  R: restart  ·  H: how to play", 15, "body", 900, Color(1, 1, 1, 0.7))
	legend.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	legend.position = Vector2(40, -96)
	root.add_child(legend)
	subtitle_label = UI.label("", 26, "body", 600, UI.INK)
	subtitle_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.custom_minimum_size = Vector2(1400, 0)
	subtitle_label.position = Vector2(-700, -260)
	subtitle_label.add_theme_constant_override("outline_size", 10)
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(subtitle_label)

func _build_center() -> void:
	banner_label = UI.label("", 64, "display", 800, UI.EMBER_HOT, 6)
	banner_label.set_anchors_preset(Control.PRESET_CENTER)
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.custom_minimum_size = Vector2(1600, 0)
	banner_label.position = Vector2(-800, -260)
	banner_label.add_theme_constant_override("outline_size", 16)
	banner_label.add_theme_color_override("font_outline_color", Color(0.1, 0.04, 0.0, 0.6))
	banner_label.modulate.a = 0.0
	banner_label.pivot_offset = Vector2(800, 40)
	root.add_child(banner_label)
	hint_panel = PanelContainer.new()
	hint_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	hint_panel.position = Vector2(-480, -60)
	hint_panel.custom_minimum_size = Vector2(420, 0)
	hint_panel.modulate.a = 0.0
	hint_panel.add_theme_stylebox_override("panel", UI.glass(22, 0.85))
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(UI.label("", 26, "display", 400, UI.GOLD))
	var hl := UI.label("", 20, "body", 900, UI.ICE)
	hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(hl)
	hint_panel.add_child(vb)
	root.add_child(hint_panel)
	tip_label = UI.label("", 24, "body", 900, UI.INK)
	tip_label.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.16))
	tip_label.add_theme_constant_override("outline_size", 8)
	tip_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_label.custom_minimum_size = Vector2(1200, 0)
	tip_label.position = Vector2(-600, 150)
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	tip_label.add_theme_constant_override("shadow_outline_size", 6)
	root.add_child(tip_label)

func _build_letterbox() -> void:
	for top in [true, false]:
		var r := ColorRect.new()
		r.color = Color(0, 0, 0, 1)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		root.add_child(r); bars.append(r)
		r.offset_top = 0; r.offset_bottom = 0

# ------------------------------------------------------------------ updates
func _process(dt: float) -> void:
	var real_dt := dt / maxf(Engine.time_scale, 0.05)
	score_shown = lerp(score_shown, float(score_target), clamp(real_dt * 8.0, 0.0, 1.0))
	score_label.text = _fmt(int(round(score_shown)))
	star_bar.value = score_shown
	for i in 3:
		var lit: bool = score_shown >= level.data.stars[i]
		star_marks[i].add_theme_color_override("font_color", UI.GOLD if lit else Color("#25324f"))
	power_ring.queue_redraw()

func _fmt(n: int) -> String:
	var s := str(n); var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0: out += ","
		out += s[i]
	return out

func set_score(s: int) -> void:
	score_target = s
	var tw := score_label.create_tween()
	score_label.pivot_offset = score_label.size * 0.5
	tw.tween_property(score_label, "scale", Vector2.ONE * 1.12, 0.06)
	tw.tween_property(score_label, "scale", Vector2.ONE, 0.18)

func set_lights(lit: int, total: int) -> void:
	lights_pill.visible = total > 0
	var was := lights_label.text
	lights_label.text = "%d / %d" % [lit, total]
	lights_label.add_theme_color_override("font_color", UI.INK if lit * 2 > total else Color(1.0, 0.55, 0.5))
	if was != "" and was != lights_label.text and was != "0":
		lights_pill.pivot_offset = lights_pill.size * 0.5
		var tw := lights_pill.create_tween()
		tw.tween_property(lights_pill, "scale", Vector2.ONE * 1.25, 0.1)
		tw.tween_property(lights_pill, "scale", Vector2.ONE, 0.25)

## A snowball hit the camera: white splats that slide and melt away.
func snow_splat() -> void:
	var vs := get_viewport().get_visible_rect().size
	for i in 2:
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var r := randf_range(55.0, 100.0)
		# splats land toward the edges so they sting without hiding the fort
		var left := randf() < 0.5
		var center := Vector2((randf_range(0.04, 0.22) if left else randf_range(0.78, 0.96)) * vs.x, randf_range(0.3, 0.8) * vs.y)
		var blobs: Array = []
		for k in 9: blobs.append([Vector2(randf_range(-1, 1), randf_range(-1, 1)) * r * 0.7, r * randf_range(0.25, 0.6)])
		c.draw.connect(func():
			for b in blobs: c.draw_circle(b[0], b[1], Color(0.96, 0.98, 1.0, 0.92))
			for b in blobs: c.draw_circle(b[0] + Vector2(-b[1] * 0.25, -b[1] * 0.25), b[1] * 0.4, Color(1, 1, 1, 0.9)))
		c.position = center
		root.add_child(c)
		var tw := c.create_tween().set_ignore_time_scale(true)
		tw.tween_interval(0.6)
		tw.tween_property(c, "position:y", center.y + 50.0, 1.0).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(c, "modulate:a", 0.0, 1.0)
		tw.tween_callback(c.queue_free)

func set_enemies(n: int) -> void:
	enemies_label.text = str(max(n, 0))

func set_power(p: float) -> void:
	power = p
	# the meter rides next to the cursor while pulling, where the player is already looking
	power_ring.position = level.last_pointer + Vector2(30, -40) if level else Vector2.ZERO
	power_ring.queue_redraw()

func _draw_power() -> void:
	if level == null or level.state != "aim" or power < 0.01: return
	var c := Vector2(40, 40)
	power_ring.draw_circle(c, 34, Color(0.02, 0.06, 0.16, 0.75))
	power_ring.draw_arc(c, 30, 0, TAU, 48, Color(1, 1, 1, 0.25), 7, true)
	var col := UI.GREEN.lerp(UI.GOLD, smoothstep(0.3, 0.65, power)).lerp(UI.RED, smoothstep(0.75, 1.0, power))
	power_ring.draw_arc(c, 30, -PI / 2, -PI / 2 + TAU * power, 48, col, 7, true)
	var f := UI.font("display")
	var txt := "LOB" if power < 0.5 else ("SHOT" if power < 0.85 else "SMASH")
	power_ring.draw_string_outline(f, c + Vector2(-40, 8), txt, HORIZONTAL_ALIGNMENT_CENTER, 80, 18, 5, Color(0, 0, 0, 0.8))
	power_ring.draw_string(f, c + Vector2(-40, 8), txt, HORIZONTAL_ALIGNMENT_CENTER, 80, 18, Color(1, 1, 1))

func set_roster(list: Array, idx: int, launched := false) -> void:
	for c in roster_box.get_children(): c.queue_free()
	for i in list.size():
		var used := i < idx
		var active := i == idx and not launched
		var slot := PanelContainer.new()
		var sb := UI.glass(60, 0.8)
		sb.set_corner_radius_all(60)
		sb.set_content_margin_all(4)
		if active:
			sb.set_border_width_all(5); sb.border_color = UI.GOLD
			sb.shadow_color = Color(UI.GOLD, 0.45); sb.shadow_size = 18
		slot.add_theme_stylebox_override("panel", sb)
		var tr := TextureRect.new()
		tr.texture = Portraits.get_tex(self, list[i])
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var big := list.size() <= 7
		var s := (96 if active else 72) if big else (76 if active else 54)
		tr.custom_minimum_size = Vector2(s, s)
		if used: tr.modulate = Color(1, 1, 1, 0.18)
		slot.add_child(tr)
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_END
		col.add_child(slot)
		if active:
			var n := UI.label(Levels.HEROES[list[i]].name.to_upper(), 20, "display", 400, UI.GOLD)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(n)
		roster_box.add_child(col)

func ability_prompt(name: String) -> void:
	if name == "":
		ability_label.text = ""
		return
	ability_label.text = "CLICK  ·  %s" % name.to_upper()
	var tw := ability_label.create_tween().set_loops(3)
	tw.tween_property(ability_label, "modulate:a", 0.4, 0.35)
	tw.tween_property(ability_label, "modulate:a", 1.0, 0.35)

func banner(text: String, color := UI.EMBER_HOT, hold := 1.2) -> void:
	banner_label.text = text
	banner_label.add_theme_color_override("font_color", color)
	banner_label.scale = Vector2.ONE * 1.3
	var tw := banner_label.create_tween().set_parallel(true)
	tw.tween_property(banner_label, "modulate:a", 1.0, 0.15)
	tw.tween_property(banner_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(hold)
	tw.chain().tween_property(banner_label, "modulate:a", 0.0, 0.4)

func hint(title: String, body: String) -> void:
	(hint_panel.get_child(0).get_child(0) as Label).text = title.to_upper()
	(hint_panel.get_child(0).get_child(1) as Label).text = body
	var tw := hint_panel.create_tween()
	tw.tween_property(hint_panel, "modulate:a", 1.0, 0.4)
	tw.tween_interval(4.5)
	tw.tween_property(hint_panel, "modulate:a", 0.0, 0.6)

func tip(text: String) -> void:
	tip_label.text = text
	var tw := tip_label.create_tween()
	tip_label.modulate.a = 0.0
	tw.tween_property(tip_label, "modulate:a", 1.0, 0.4)
	tw.tween_interval(6.0)
	tw.tween_property(tip_label, "modulate:a", 0.0, 0.8)

func _on_subtitle(text: String, speaker: String, dur: float) -> void:
	subtitle_label.text = ("%s:  %s" % [speaker.to_upper(), text]) if speaker != "" else text
	subtitle_label.modulate.a = 1.0
	var tw := subtitle_label.create_tween()
	tw.tween_interval(dur)
	tw.tween_property(subtitle_label, "modulate:a", 0.0, 0.4)

func boss_bar(hp: float, max_hp: float, name := "") -> void:
	boss_box.visible = true
	tip_label.position.y = 200
	if name != "": (boss_box.get_node("Name") as Label).text = name
	boss_fill.max_value = max_hp
	boss_box.create_tween().tween_property(boss_fill, "value", hp, 0.4)

func letterbox(on: bool) -> void:
	for i in 2:
		var r := bars[i]
		var h := 110.0 if on else 0.0
		var tw := r.create_tween().set_ignore_time_scale(true)
		if i == 0: tw.tween_property(r, "offset_bottom", h, 0.4)
		else: tw.tween_property(r, "offset_top", -h, 0.4)

func level_card(d: Dictionary) -> void:
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.panel_box())
	card.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	card.position = Vector2(90, -170)
	card.custom_minimum_size = Vector2(820, 0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cv := VBoxContainer.new(); cv.add_theme_constant_override("separation", 6)
	cv.add_child(UI.label("LEVEL " + d.id, 22, "body", 900, UI.ICE))
	cv.add_child(UI.title(d.name, 72))
	var st := UI.label(d.story, 24, "body", 700, UI.INK)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size = Vector2(740, 0)
	cv.add_child(st)
	var skip := UI.label("CLICK TO BEGIN", 18, "body", 900, Color(1, 1, 1, 0.55))
	cv.add_child(skip)
	card.add_child(cv)
	root.add_child(card)
	UI.add_snow_cap(card, 18, true)
	UI.fade_in(card, 0.6)
	var tw := card.create_tween()
	tw.tween_interval(3.6)
	tw.tween_callback(hide_level_card)

func cinematic_mode() -> void:
	for c in [hint_panel, tip_label]:
		c.create_tween().tween_property(c, "modulate:a", 0.0, 0.3)

func hide_level_card() -> void:
	if card and is_instance_valid(card):
		var c := card; card = null
		var tw := c.create_tween()
		tw.tween_property(c, "modulate:a", 0.0, 0.25)
		tw.tween_callback(c.queue_free)

# ------------------------------------------------------------------ pause
func toggle_pause() -> void:
	if pause_layer and is_instance_valid(pause_layer):
		pause_layer.queue_free(); pause_layer = null
		get_tree().paused = false
		pass
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_layer = Control.new()
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel_box())
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	var t := UI.title("PAUSED", 56); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var sub := UI.label("Level %s · %s" % [level.data.id, level.data.name], 22, "body", 900, UI.ICE)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	var gap := Control.new(); gap.custom_minimum_size.y = 8; vb.add_child(gap)
	var resume := UI.button("RESUME", toggle_pause)
	vb.add_child(resume)
	vb.add_child(UI.button("HOW TO PLAY", func(): _open_howto()))
	vb.add_child(UI.button("RESTART", level.restart))
	vb.add_child(UI.button("SETTINGS", func(): _open_settings()))
	vb.add_child(UI.button("QUIT TO MAP", level.quit_to_map, 26, "slate"))
	for b2 in vb.get_children():
		if b2 is Button: b2.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; b2.custom_minimum_size.x = 320
	panel.add_child(vb)
	panel.custom_minimum_size = Vector2(460, 0)
	root.add_child(pause_layer)
	UI.modal(pause_layer, panel, 0.6)
	resume.grab_focus.call_deferred()

func _open_howto() -> void:
	var hp := preload("res://scripts/ui/howto_panel.gd").new()
	(pause_layer if pause_layer and is_instance_valid(pause_layer) else root).add_child(hp)

func _open_settings() -> void:
	var sp := SettingsPanel.new()
	pause_layer.add_child(sp)

# ------------------------------------------------------------------ results
func show_results(won: bool, score: int, stars: int, new_best: bool, d: Dictionary) -> void:
	ability_label.text = ""
	results_layer = Control.new()
	var panel := PanelContainer.new()
	var sb := UI.panel_box(); sb.content_margin_left = 56; sb.content_margin_right = 56; sb.content_margin_top = 36; sb.content_margin_bottom = 40
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(720, 0)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	var kick := UI.label(("LEVEL %s COMPLETE!" % d.id) if won else "THE DARK HOLDS...", 24, "body", 900, UI.ICE)
	kick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(kick)
	var title := UI.title(d.name if won else "Out of heroes", 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var stars_row := HBoxContainer.new(); stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", 18)
	var star_nodes := []
	for i in 3:
		var s := UI.star_icon(won and i < stars, 110 if i == 1 else 84)
		if i != 1: s.custom_minimum_size.y = 150; s.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		s.modulate.a = 0.0
		stars_row.add_child(s); star_nodes.append(s)
	vb.add_child(stars_row)
	var sc := UI.label("0", 64, "display", 400, UI.INK)
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sc)
	var sub := UI.label("NEW BEST!" if new_best and won else "Best: " + _fmt(int(Game.progress.best.get(d.id, 0))), 22, "body", 900, UI.GOLD if new_best and won else UI.ICE)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	if not won:
		var t := UI.label(d.get("tip", ""), 20, "body", 700, UI.ICE)
		t.custom_minimum_size.x = 600
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(t)
	var gap := Control.new(); gap.custom_minimum_size.y = 18; vb.add_child(gap)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var first: Button
	if won:
		first = UI.button("NEXT LEVEL", level.next_level, 26, "green"); row.add_child(first)
		row.add_child(UI.icon_button("↻", level.restart, "red"))
	else:
		first = UI.button("TRY AGAIN", level.restart, 26, "green"); row.add_child(first)
	row.add_child(UI.icon_button("☰", level.quit_to_map, "slate"))
	vb.add_child(row)
	panel.add_child(vb)
	root.add_child(results_layer)
	UI.modal(results_layer, panel, 0.5)
	var tw := sc.create_tween()
	tw.tween_method(func(v): sc.text = _fmt(int(v)), 0.0, float(score), 1.2).set_delay(0.4).set_ease(Tween.EASE_OUT)
	for i in 3:
		var s: Control = star_nodes[i]
		s.pivot_offset = s.get_combined_minimum_size() * 0.5
		var st := s.create_tween()
		st.tween_interval(0.7 + i * 0.35)
		if won and i < stars: st.tween_callback(Audio.sfx.bind("star_%d" % (i + 1)))
		st.tween_property(s, "modulate:a", 1.0, 0.01)
		s.scale = Vector2.ONE * 2.0
		st.tween_property(s, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	first.grab_focus.call_deferred()
