extends Control
## HOW TO PLAY: four illustrated steps plus every hero's special. Opened from title, pause and H.

const Levels := preload("res://scripts/data/levels.gd")

const STEPS := [
	["1", "POINT", "Move the mouse over a shade. The dotted arc shows exactly where you'll land. A RED ring means a hit."],
	["2", "DRAG DOWN", "Hold the left button and drag down. A short drag LOBS high over walls; a long drag SMASHES flat and fast."],
	["3", "LET GO", "Release to launch. Right-click while pulling cancels the shot."],
	["4", "CLICK!", "Click while your hero is flying to fire their special move."],
]

var _t := 0.0
var _pics: Array[Control] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UI.theme()
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel_box())
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 14)
	var t := UI.title("HOW TO PLAY", 52); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var goal := UI.label("Knock out every shade with as few heroes as you can. Fewer heroes = more stars.", 21, "body", 900, UI.ICE)
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(goal)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in STEPS.size():
		row.add_child(_step_card(i))
	vb.add_child(row)
	var hh := UI.label("HEROES", 28, "display", 400, UI.GOLD); hh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hh)
	var grid := GridContainer.new(); grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30); grid.add_theme_constant_override("v_separation", 8)
	for k in Levels.HEROES:
		var h: Dictionary = Levels.HEROES[k]
		var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 10)
		var tr := TextureRect.new()
		tr.texture = Portraits.get_tex(self, k)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(56, 56)
		hb.add_child(tr)
		var tv := VBoxContainer.new(); tv.add_theme_constant_override("separation", -4)
		tv.add_child(UI.label("%s · %s" % [h.name, h.ability], 20, "display", 400, UI.INK))
		tv.add_child(UI.label(h.hint, 17, "body", 700, UI.ICE))
		hb.add_child(tv)
		grid.add_child(hb)
	var gc := CenterContainer.new(); gc.add_child(grid)
	vb.add_child(gc)
	var keys := UI.label("Keyboard: arrows aim · hold SPACE to pull, release to fire    Gamepad: stick aims · trigger pulls · A = special", 16, "body", 700, Color(1, 1, 1, 0.7))
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(keys)
	var ok := UI.button("GOT IT!", queue_free, 28, "green")
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(ok)
	panel.add_child(vb)
	UI.modal(self, panel)
	ok.grab_focus.call_deferred()

func _step_card(i: int) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UI.NAVY, 0.9); sb.set_corner_radius_all(20); sb.set_border_width_all(3); sb.border_color = Color(UI.RIM, 1.0)
	sb.set_content_margin_all(14)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(250, 0)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 6)
	var pic := Control.new(); pic.custom_minimum_size = Vector2(220, 130)
	pic.draw.connect(_draw_pic.bind(pic, i))
	_pics.append(pic)
	v.add_child(pic)
	var head := UI.label("%s  %s" % [STEPS[i][0], STEPS[i][1]], 26, "display", 400, UI.GOLD)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var body := UI.label(STEPS[i][2], 17, "body", 700, UI.INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.custom_minimum_size.x = 220
	v.add_child(body)
	pc.add_child(v)
	return pc

func _process(dt: float) -> void:
	_t += dt
	for p in _pics: p.queue_redraw()

## Tiny animated diagrams of each step.
func _draw_pic(c: Control, i: int) -> void:
	var w := c.size.x; var h := c.size.y
	c.draw_rect(Rect2(0, 0, w, h), Color(0.05, 0.1, 0.22), true)
	c.draw_rect(Rect2(0, h * 0.72, w, h * 0.28), Color(0.75, 0.85, 1.0, 0.25), true)
	var sling := Vector2(38, h * 0.72)
	var target := Vector2(w - 44, h * 0.72 - 14)
	# sling and shade
	c.draw_line(sling, sling + Vector2(-8, -26), Color(0.55, 0.35, 0.2), 5)
	c.draw_line(sling, sling + Vector2(8, -26), Color(0.55, 0.35, 0.2), 5)
	c.draw_circle(target, 11, Color(0.2, 0.25, 0.45))
	c.draw_circle(target + Vector2(-4, -2), 2.5, Color(0.6, 0.9, 1.0))
	c.draw_circle(target + Vector2(4, -2), 2.5, Color(0.6, 0.9, 1.0))
	var k := fmod(_t * 0.6, 1.0)
	match i:
		0:
			var cur := target.lerp(Vector2(w * 0.5, 30), 1.0 - smoothstep(0.0, 0.6, k))
			_arc(c, sling + Vector2(0, -26), cur, 1.0)
			c.draw_arc(cur, 14, 0, TAU, 24, UI.RED if k > 0.6 else UI.GOLD, 4, true)
			_cursor(c, cur + Vector2(10, 10), false)
		1:
			_arc(c, sling + Vector2(0, -26), target, 1.0)
			var y := lerpf(30, 100, smoothstep(0.1, 0.8, k))
			c.draw_dashed_line(Vector2(w * 0.5, 30), Vector2(w * 0.5, 100), Color(1, 1, 1, 0.5), 3, 8)
			_cursor(c, Vector2(w * 0.5, y), true)
			c.draw_line(sling + Vector2(-8, -26), sling + Vector2(-2, -26 + k * 14), Color(0.9, 0.9, 0.9), 2)
			c.draw_line(sling + Vector2(8, -26), sling + Vector2(-2, -26 + k * 14), Color(0.9, 0.9, 0.9), 2)
		2:
			var p := _arc_point(sling + Vector2(0, -26), target, k)
			_arc(c, sling + Vector2(0, -26), target, 0.35)
			c.draw_circle(p, 9, UI.RED)
			_cursor(c, Vector2(w * 0.5, 100), false)
		3:
			var p2 := _arc_point(sling + Vector2(0, -26), target, minf(k * 1.4, 1.0))
			_arc(c, sling + Vector2(0, -26), target, 0.35)
			c.draw_circle(p2, 9, UI.RED)
			if k > 0.45 and k < 0.75:
				c.draw_arc(p2, 18 + (k - 0.45) * 60, 0, TAU, 24, UI.GOLD, 4, true)
				_cursor(c, p2 + Vector2(14, 14), true)

func _arc_point(a: Vector2, b: Vector2, t: float) -> Vector2:
	var p := a.lerp(b, t)
	p.y -= sin(t * PI) * 60.0
	return p

func _arc(c: Control, a: Vector2, b: Vector2, alpha: float) -> void:
	for j in 14:
		c.draw_circle(_arc_point(a, b, (j + 0.5) / 14.0), 3.0, Color(1.0, 0.86, 0.55, alpha))

func _cursor(c: Control, p: Vector2, pressed: bool) -> void:
	var pts := PackedVector2Array([p, p + Vector2(0, 22), p + Vector2(6, 16), p + Vector2(11, 26), p + Vector2(15, 24), p + Vector2(10, 14), p + Vector2(18, 14)])
	c.draw_colored_polygon(pts, Color.WHITE)
	var o := pts.duplicate(); o.append(p)
	c.draw_polyline(o, Color(0.05, 0.08, 0.2), 2, true)
	if pressed: c.draw_arc(p, 16, 0, TAU, 24, Color(UI.GOLD, 0.9), 3, true)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		queue_free()
