extends CanvasLayer
## Teach-by-doing coach. In the first level it walks the player through aim -> pull -> fire ->
## special, waiting for them to actually do each step. In every level it also coaches the special
## the first time a new hero flies: time slows near the target and a big CLICK prompt appears.

const Levels := preload("res://scripts/data/levels.gd")

var level: Level
var full := false            # the complete walkthrough (first level, first time)
var step := ""
var _t := 0.0
var _ok_t := 0.0
var _overlay: Control
var _card: PanelContainer
var _card_title: Label
var _card_body: Label
var _step_dots: HBoxContainer
var _slowmo := false
var _flight_hero: Hero
var _coach_ability := false

const STEPS := ["point", "pull", "release", "flight", "done"]

func setup(l: Level) -> void:
	level = l
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	var seen: Array = Game.progress.get("seen_heroes", [])
	full = str(l.data.id) == "1-1" and not bool(Game.progress.get("tutorial_done", false))
	if Game.autotest != "" and not Game.autotest.begins_with("tutorial"): full = false
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	# coach card, top centre
	_card = PanelContainer.new()
	var sb := UI.panel_box(); sb.content_margin_top = 18; sb.content_margin_bottom = 18; sb.content_margin_left = 34; sb.content_margin_right = 34
	_card.add_theme_stylebox_override("panel", sb)
	_card.anchor_left = 0.5; _card.anchor_right = 0.5; _card.anchor_top = 0.0
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.offset_top = 170
	_card.custom_minimum_size = Vector2(760, 0)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 4)
	_step_dots = HBoxContainer.new(); _step_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_step_dots.add_theme_constant_override("separation", 8)
	vb.add_child(_step_dots)
	_card_title = UI.title("", 46); _card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_body = UI.label("", 24, "body", 900, UI.ICE); _card_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_card_title); vb.add_child(_card_body)
	_card.add_child(vb)
	_card.visible = false
	add_child(_card)
	UI.add_snow_cap(_card, 18, true)
	if full: _go("wait")

func _go(s: String) -> void:
	step = s; _t = 0.0; _ok_t = 0.0
	match s:
		"point": _show("AIM", "Move the mouse over a shade. The glowing dots show exactly where your shot will land.", 0)
		"pull": _show("PULL BACK", "Press the left mouse button and DRAG DOWN. A short drag lobs high, a long drag smashes flat.", 1)
		"release": _show("LET GO!", "Release the button to launch Santa.", 2)
		"flight": _show("NICE SHOT!", "While he flies, watch for the CLICK prompt. It fires Santa's special move.", 3)
		"done":
			_show("KNOCK OUT EVERY SHADE", "You have a few heroes per level. Use fewer of them for more stars. Good luck!", 4)
			Game.progress["tutorial_done"] = true
			if Game.autotest == "": Game.save_game()
			get_tree().create_timer(5.0, true, false, true).timeout.connect(func(): if step == "done": _hide())
		_: _hide()

func _show(t: String, b: String, idx: int) -> void:
	_card_title.text = t
	_card_body.text = b
	for c in _step_dots.get_children(): c.queue_free()
	for i in 5:
		var d := ColorRect.new(); d.custom_minimum_size = Vector2(34 if i == idx else 12, 12)
		d.color = UI.GOLD if i <= idx else Color(1, 1, 1, 0.25)
		_step_dots.add_child(d)
	_card.visible = true
	UI.pop_in(_card)

func _hide() -> void:
	if not _card.visible: return
	var tw := _card.create_tween()
	tw.tween_property(_card, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func(): _card.visible = false; _card.modulate.a = 1.0)

func on_grab() -> void:
	if step == "point": _go("pull")

func on_fired() -> void:
	if step in ["point", "pull", "release"]: _go("flight")

func _process(dt: float) -> void:
	if level == null or not is_instance_valid(level): return
	var real_dt := dt / maxf(Engine.time_scale, 0.05)
	_t += real_dt
	if full:
		match step:
			"wait":
				if level.state == "aim": _go("point")
			"point":
				if level.sling.preview_hit_kind == "enemy": _ok_t += real_dt
				else: _ok_t = 0.0
			"pull":
				if level.sling.pull >= 0.45: _go("release")
			"release":
				if level.sling.pull < 0.05 and not level._pulling: _go("pull")
	_flight_coach(real_dt)
	_overlay.queue_redraw()

## Slow time and prompt the click the first time each hero type flies (and in the walkthrough).
func _flight_coach(_dt: float) -> void:
	if level.state == "flying" and is_instance_valid(level.current):
		var h := level.current
		if h != _flight_hero:
			_flight_hero = h
			var seen: Array = Game.progress.get("seen_heroes", [])
			_coach_ability = not seen.has(h.type) or (full and step == "flight")
		if _coach_ability and h.can_use_ability():
			var tgt := _nearest_enemy(h.global_position)
			var flat := Vector2(h.global_position.x - tgt.x, h.global_position.z - tgt.z).length() if tgt != Vector3.INF else 99.0
			var hv := Vector2(h.linear_velocity.x, h.linear_velocity.z).length()
			# start the slow-mo about half a second before the hero reaches the target
			var lead := maxf(4.0, hv * (0.6 if h.type in ["reindeer", "elf"] else 0.4))
			if flat < lead and h.linear_velocity.length() > 2.0 and not _slowmo:
				_slowmo = true
				Engine.time_scale = 0.25
		elif _slowmo:
			_end_slowmo(h)
		if _coach_ability and not h.can_use_ability() and h.ability_used:
			_mark_seen(h.type)
			_coach_ability = false
	elif _slowmo:
		_end_slowmo(null)
	if full and step == "flight" and level.state in ["aim", "won", "lost"]:
		_go("done")

func _end_slowmo(h: Hero) -> void:
	_slowmo = false
	if level.state not in ["won", "lost"]: Engine.time_scale = 1.0
	if h: _mark_seen(h.type)

func _mark_seen(t: String) -> void:
	var seen: Array = Game.progress.get("seen_heroes", [])
	if not seen.has(t):
		seen.append(t)
		Game.progress["seen_heroes"] = seen

func _nearest_enemy(from: Vector3) -> Vector3:
	var best := Vector3.INF; var bd := INF
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e and not e.dead:
			var d := e.global_position.distance_to(from)
			if d < bd: bd = d; best = e.global_position
	return best

# ------------------------------------------------------------------ drawing
func _draw_overlay() -> void:
	var cam := level.cam
	if cam == null: return
	var pulse := 0.5 + 0.5 * sin(_t * 6.0)
	if full and step == "point" and level.state == "aim":
		var e := _nearest_enemy(level.sling.global_position)
		if e != Vector3.INF and not cam.is_position_behind(e):
			var sp := cam.unproject_position(e + Vector3(0, 0.7, 0))
			_ring(sp, 46 + pulse * 10, UI.GOLD)
			_arrow(sp + Vector2(0, -70 - pulse * 14), Vector2(0, 1))
			if _ok_t > 0.0:
				_text(sp + Vector2(0, 92), "ON TARGET!", UI.GREEN)
	if full and step == "pull" and level.state == "aim":
		var mp := level.last_pointer
		var k := fmod(_t * 0.8, 1.0)
		var a := mp + Vector2(70, -10)
		var b := a + Vector2(0, 150)
		_dashes(a, b)
		_hand(a.lerp(b, smoothstep(0.0, 0.8, k)), k < 0.85)
		_text(b + Vector2(0, 40), "DRAG DOWN", UI.GOLD)
	if _slowmo and is_instance_valid(level.current):
		var sp := cam.unproject_position(level.current.global_position)
		var s := 1.0 + pulse * 0.15
		_ring(sp, 60 * s, UI.RED)
		var ab: String = Levels.HEROES[level.current.type].ability.to_upper()
		_text(sp + Vector2(0, -110), "CLICK!", UI.GOLD, 72)
		_text(sp + Vector2(0, -52), ab, Color(1, 1, 1), 30)

func _ring(c: Vector2, r: float, col: Color) -> void:
	_overlay.draw_arc(c, r + 3, 0, TAU, 48, Color(0, 0, 0, 0.5), 10, true)
	_overlay.draw_arc(c, r, 0, TAU, 48, col, 7, true)

func _arrow(tip: Vector2, dir: Vector2) -> void:
	var d := dir.normalized(); var n := Vector2(-d.y, d.x)
	var base := tip - d * 54
	var pts := PackedVector2Array([tip, base + n * 30, base + n * 12, base - d * 40 + n * 12, base - d * 40 - n * 12, base - n * 12, base - n * 30])
	var outline := pts.duplicate(); outline.append(pts[0])
	_overlay.draw_colored_polygon(pts, UI.GOLD)
	_overlay.draw_polyline(outline, UI.GOLD_D, 5, true)

func _hand(p: Vector2, pressed: bool) -> void:
	# a chunky cursor dot with a press ring
	_overlay.draw_circle(p, 20, Color(1, 1, 1))
	_overlay.draw_arc(p, 20, 0, TAU, 32, Color(0.05, 0.1, 0.25), 4, true)
	if pressed: _overlay.draw_arc(p, 32, 0, TAU, 32, Color(UI.GOLD, 0.9), 5, true)

func _dashes(a: Vector2, b: Vector2) -> void:
	var n := 8
	for i in n:
		if i % 2 == 0: _overlay.draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), Color(1, 1, 1, 0.8), 5, true)

func _text(c: Vector2, t: String, col: Color, size := 34) -> void:
	var f := UI.font("display")
	var w := 600.0
	_overlay.draw_string_outline(f, c + Vector2(-w / 2, 0), t, HORIZONTAL_ALIGNMENT_CENTER, w, size, 10, Color(0.02, 0.05, 0.14))
	_overlay.draw_string(f, c + Vector2(-w / 2, 0), t, HORIZONTAL_ALIGNMENT_CENTER, w, size, col)
