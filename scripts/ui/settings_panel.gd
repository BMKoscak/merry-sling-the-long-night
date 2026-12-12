extends Control
## Settings overlay usable from the title screen and the pause menu (mouse, keyboard or pad).

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UI.theme()
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel_box())
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 12)
	var t := UI.title("SETTINGS", 52); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var cols := HBoxContainer.new(); cols.add_theme_constant_override("separation", 48)
	var left := VBoxContainer.new(); left.add_theme_constant_override("separation", 10)
	var right := VBoxContainer.new(); right.add_theme_constant_override("separation", 10)
	left.custom_minimum_size.x = 420; right.custom_minimum_size.x = 420
	left.add_child(_section("SOUND"))
	left.add_child(_slider("Master", "master"))
	left.add_child(_slider("Music", "music"))
	left.add_child(_slider("Effects", "sfx"))
	left.add_child(_slider("Voices", "voice"))
	left.add_child(_toggle("Subtitles", "subtitles"))
	right.add_child(_section("VIDEO"))
	right.add_child(_option("Quality", "quality", ["Performance", "Balanced", "High", "Ultra"]))
	right.add_child(_toggle("Fullscreen", "fullscreen"))
	right.add_child(_section("CONTROLS"))
	right.add_child(_slider("Aim sensitivity", "sensitivity", 0.3, 2.0))
	right.add_child(_toggle("Invert vertical aim", "invert_y"))
	right.add_child(_slider("Camera shake", "camera_shake", 0.0, 1.0))
	cols.add_child(left); cols.add_child(right)
	vb.add_child(cols)
	var gap := Control.new(); gap.custom_minimum_size.y = 8; vb.add_child(gap)
	var back := UI.button("DONE", func(): queue_free(), 28, "green")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size.x = 260
	vb.add_child(back)
	panel.add_child(vb)
	UI.modal(self, panel)
	(left.get_child(1).get_child(1) as Control).grab_focus.call_deferred()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("skip") and not e is InputEventKey or (e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		queue_free()

func _section(t: String) -> Control:
	var l := UI.label(t, 24, "display", 400, UI.ICE)
	l.custom_minimum_size.y = 34
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l

func _row(t: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := UI.label(t, 20, "body", 900)
	l.custom_minimum_size.x = 190
	h.add_child(l)
	return h

func _slider(t: String, key: String, mn := 0.0, mx := 1.0) -> Control:
	var h := _row(t)
	var s := HSlider.new()
	s.min_value = mn; s.max_value = mx; s.step = 0.01
	s.value = float(Game.settings.get(key, 1.0))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size.y = 32
	s.focus_mode = Control.FOCUS_ALL
	s.value_changed.connect(func(v): Game.set_setting(key, v))
	h.add_child(s)
	return h

func _toggle(t: String, key: String) -> Control:
	var h := _row(t)
	var c := CheckButton.new()
	c.button_pressed = bool(Game.settings.get(key, false))
	c.toggled.connect(func(v): Game.set_setting(key, v))
	h.add_child(c)
	return h

func _option(t: String, key: String, items: Array) -> Control:
	var h := _row(t)
	var o := OptionButton.new()
	for i in items: o.add_item(i)
	o.selected = int(Game.settings.get(key, 2))
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.item_selected.connect(func(i): Game.set_setting(key, i))
	h.add_child(o)
	return h
