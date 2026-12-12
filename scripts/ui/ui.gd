class_name UI
extends RefCounted
## Design system carried over from Merry Sling: chunky Lilita One display type with a thick
## outline, Nunito body text, glossy candy buttons with a solid 3D lip and a cap of snow,
## and navy panels framed in white. The sequel keeps that family and leans into night blues.

# palette (from the original)
const RED := Color("#d6293a")
const RED_D := Color("#8e1220")
const GREEN := Color("#2fae4e")
const GREEN_D := Color("#16672b")
const GOLD := Color("#ffc93c")
const GOLD_D := Color("#5b2a00")
const ICE := Color("#bfe9ff")
const NAVY := Color("#0f2148")
const NAVY_L := Color("#1d3a6e")
const RIM := Color("#2c5aa8")
const CREAM := Color("#fff7e6")
const SLATE := Color("#5d6578")
const SLATE_D := Color("#2c3140")

# legacy names used across the screens
const EMBER := GOLD
const EMBER_HOT := Color("#ffe08a")
const FROST := ICE
const INK := Color(1, 1, 1)
const DIM := Color(0.82, 0.89, 1.0)

static var _theme: Theme
static var _fonts := {}
static var _snow_tex: Texture2D

static func font(kind := "body", weight := 700, spacing := 0) -> Font:
	var key := "%s|%d|%d" % [kind, weight, spacing]
	if _fonts.has(key): return _fonts[key]
	var path := "res://assets/fonts/LilitaOne.woff2"
	if kind == "body": path = "res://assets/fonts/Nunito-900.woff2" if weight >= 800 else "res://assets/fonts/Nunito-700.woff2"
	var fv := FontVariation.new()
	fv.base_font = load(path)
	fv.spacing_glyph = int(spacing * 0.4) if kind != "body" else spacing
	_fonts[key] = fv
	return fv

## Navy panel framed in white (the original's .panel). Small/translucent variants for HUD chips.
static func glass(radius := 18, alpha := 0.66, border := true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(NAVY.r, NAVY.g, NAVY.b, clampf(alpha + 0.2, 0.0, 0.96))
	s.set_corner_radius_all(maxi(radius, 14))
	if border:
		s.set_border_width_all(4 if radius >= 18 else 3)
		s.border_color = Color(1, 1, 1, 0.95 if alpha > 0.6 else 0.7)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 18
	s.shadow_offset = Vector2(0, 8)
	s.content_margin_left = 28; s.content_margin_right = 28; s.content_margin_top = 22; s.content_margin_bottom = 22
	s.anti_aliasing = true
	return s

## Big panel: navy fill, thick white frame, inner blue rim (drawn as an expand margin trick).
static func panel_box() -> StyleBoxFlat:
	var s := glass(28, 0.9, true)
	s.bg_color = NAVY_L.lerp(NAVY, 0.45)
	s.set_border_width_all(5)
	s.border_color = Color(1, 1, 1)
	s.content_margin_left = 44; s.content_margin_right = 44; s.content_margin_top = 34; s.content_margin_bottom = 34
	return s

static func _btn_box(face: Color, lip: Color, pressed := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = face
	s.set_corner_radius_all(18)
	s.border_width_bottom = 2 if pressed else 7
	s.border_color = lip
	s.border_blend = false
	s.shadow_color = Color(0, 0, 0, 0.4)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0, 6)
	s.content_margin_left = 30; s.content_margin_right = 30
	s.content_margin_top = 13 + (5 if pressed else 0); s.content_margin_bottom = 11
	s.anti_aliasing = true
	return s

static func button_styles(kind := "red") -> Dictionary:
	var face: Color; var lip: Color
	match kind:
		"green": face = GREEN; lip = GREEN_D
		"gold": face = GOLD; lip = Color("#c98a00")
		"slate": face = SLATE; lip = SLATE_D
		"ice": face = Color("#3f7fd0"); lip = Color("#1b3a6b")
		_: face = RED; lip = RED_D
	var normal := _btn_box(face, lip)
	var hover := _btn_box(face.lightened(0.14), lip)
	var focus := hover.duplicate() as StyleBoxFlat
	focus.set_border_width_all(4); focus.border_width_bottom = 7
	focus.border_color = GOLD
	focus.expand_margin_left = 3; focus.expand_margin_right = 3; focus.expand_margin_top = 3; focus.expand_margin_bottom = 3
	focus.shadow_color = Color(GOLD, 0.55); focus.shadow_size = 16; focus.shadow_offset = Vector2.ZERO
	var pressed := _btn_box(face.darkened(0.08), lip, true)
	var disabled := _btn_box(Color(0.3, 0.33, 0.4), Color(0.18, 0.2, 0.25))
	return {"normal": normal, "hover": hover, "pressed": pressed, "focus": focus, "disabled": disabled, "hover_pressed": pressed}

static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = font("body", 700)
	t.default_font_size = 22
	t.set_color("font_color", "Label", INK)
	t.set_color("font_outline_color", "Label", Color(0.02, 0.05, 0.14))
	t.set_constant("outline_size", "Label", 0)
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	var bs := button_styles("red")
	for st in bs: t.set_stylebox(st, "Button", bs[st])
	t.set_font("font", "Button", font("display"))
	t.set_font_size("font_size", "Button", 28)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", Color(1, 1, 1))
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.4))
	t.set_color("font_outline_color", "Button", Color(0, 0, 0, 0.35))
	t.set_constant("outline_size", "Button", 4)
	# Sliders: chunky gold
	var track := StyleBoxFlat.new(); track.bg_color = Color(0.03, 0.08, 0.2); track.set_corner_radius_all(8)
	track.set_border_width_all(2); track.border_color = Color(1, 1, 1, 0.6)
	track.content_margin_top = 6; track.content_margin_bottom = 6
	var fill := StyleBoxFlat.new(); fill.bg_color = GOLD; fill.set_corner_radius_all(8)
	fill.content_margin_top = 6; fill.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _circle_tex(30, Color(1, 1, 1), GOLD_D))
	t.set_icon("grabber_highlight", "HSlider", _circle_tex(34, CREAM, GOLD))
	# CheckButton / OptionButton
	t.set_font("font", "CheckButton", font("body", 900))
	t.set_font_size("font_size", "CheckButton", 22)
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var cb := StyleBoxFlat.new(); cb.bg_color = Color(0, 0, 0, 0); cb.content_margin_left = 0; cb.content_margin_right = 0
		if st == "focus" or st == "hover":
			cb.bg_color = Color(1, 1, 1, 0.08); cb.set_corner_radius_all(10)
		t.set_stylebox(st, "CheckButton", cb)
	t.set_font("font", "OptionButton", font("body", 900))
	t.set_font_size("font_size", "OptionButton", 20)
	var ob := StyleBoxFlat.new(); ob.bg_color = NAVY; ob.set_corner_radius_all(12); ob.set_border_width_all(3); ob.border_color = Color(1, 1, 1, 0.9)
	ob.content_margin_top = 8; ob.content_margin_bottom = 8; ob.content_margin_left = 16; ob.content_margin_right = 16
	var obf := ob.duplicate() as StyleBoxFlat; obf.border_color = GOLD
	for st in ["normal", "pressed", "hover_pressed"]: t.set_stylebox(st, "OptionButton", ob)
	t.set_stylebox("hover", "OptionButton", obf); t.set_stylebox("focus", "OptionButton", obf)
	var pm := StyleBoxFlat.new(); pm.bg_color = NAVY; pm.set_corner_radius_all(12); pm.set_border_width_all(3); pm.border_color = Color(1, 1, 1)
	pm.content_margin_top = 8; pm.content_margin_bottom = 8; pm.content_margin_left = 8; pm.content_margin_right = 8
	t.set_stylebox("panel", "PopupMenu", pm)
	var ph := StyleBoxFlat.new(); ph.bg_color = RED; ph.set_corner_radius_all(8)
	t.set_stylebox("hover", "PopupMenu", ph)
	t.set_font("font", "PopupMenu", font("body", 900))
	t.set_font_size("font_size", "PopupMenu", 20)
	t.set_stylebox("panel", "TooltipPanel", glass(10, 0.9))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	_theme = t
	return t

static func _circle_tex(d: int, c: Color, edge := Color(0, 0, 0, 0)) -> ImageTexture:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var r := d * 0.5
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			var a := clampf(r - dist, 0.0, 1.0)
			var col := c if dist < r - 3.5 else (edge if edge.a > 0 else c)
			img.set_pixel(x, y, Color(col, a))
	return ImageTexture.create_from_image(img)

## Scalloped snow strip laid along the top of buttons and panels.
static func snow_cap_texture() -> Texture2D:
	if _snow_tex: return _snow_tex
	var w := 22; var h := 14
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var d := Vector2(x + 0.5 - w * 0.5, y + 0.5 - h).length()
			img.set_pixel(x, y, Color(1, 1, 1, clampf(8.5 - d, 0.0, 1.0)))
	_snow_tex = ImageTexture.create_from_image(img)
	return _snow_tex

static func add_snow_cap(c: Control, inset := 12.0, big := false) -> void:
	# drawn on the control itself: a child would be stretched over the whole panel by containers
	var tex := snow_cap_texture()
	var h := 14.0
	c.draw.connect(func():
		var w := c.size.x - inset * 2.0
		if w <= 0.0: return
		c.draw_texture_rect(tex, Rect2(inset, -h * 0.5 - (2.0 if big else 0.0), w, h), true))
	c.queue_redraw()

## Display text gets the original's thick outline; body text stays clean.
static func label(text: String, size := 22, kind := "body", weight := 700, color := INK, spacing := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind, weight, spacing))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if kind != "body":
		var dark := GOLD_D if color.is_equal_approx(GOLD) or color.is_equal_approx(EMBER_HOT) else Color(0.02, 0.06, 0.16)
		l.add_theme_color_override("font_outline_color", dark)
		l.add_theme_constant_override("outline_size", clampi(int(size * 0.16), 4, 14))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
		l.add_theme_constant_override("shadow_offset_y", clampi(int(size * 0.08), 2, 6))
		l.add_theme_constant_override("shadow_offset_x", 0)
	else:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_offset_x", 0)
	return l

## Title in the original's style: gold Lilita with a heavy brown outline.
static func title(text: String, size := 48) -> Label:
	var l := label(text, size, "display", 400, GOLD)
	return l

static func button(text: String, cb: Callable, size := 26, kind := "") -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_ALL
	if kind == "":
		kind = "green" if text.begins_with("PLAY") or text.begins_with("BEGIN") or text.begins_with("CONTINUE") or text.begins_with("NEXT") or text == "GOT IT" or text.begins_with("RESUME") else "red"
	# styles go on the button itself so it looks right in any scene, themed or not
	var st := button_styles(kind)
	for s in st: b.add_theme_stylebox_override(s, st[s])
	b.add_theme_font_override("font", font("display"))
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.35))
	b.add_theme_constant_override("outline_size", 4)
	if size >= 24: add_snow_cap(b)
	b.custom_minimum_size = Vector2(0, size * 2.0 + 12)
	b.pressed.connect(func(): Audio.sfx("ui_confirm"); cb.call())
	b.mouse_entered.connect(func(): b.grab_focus())
	b.focus_entered.connect(func():
		Audio.sfx("ui_move", -6.0)
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween(); tw.tween_property(b, "scale", Vector2(1.04, 1.04), 0.1))
	b.focus_exited.connect(func():
		var tw := b.create_tween(); tw.tween_property(b, "scale", Vector2.ONE, 0.1))
	return b

## Small square icon button (pause, restart...).
static func icon_button(text: String, cb: Callable, kind := "slate") -> Button:
	var b := button(text, cb, 22, kind)
	b.custom_minimum_size = Vector2(58, 58)
	for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var sb := b.get_theme_stylebox(s).duplicate() as StyleBoxFlat
		sb.content_margin_left = 8; sb.content_margin_right = 8; sb.set_corner_radius_all(16)
		b.add_theme_stylebox_override(s, sb)
	return b

static func vignette() -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0)); g.set_color(1, Color(0, 0, 0, 0.7))
	g.add_point(0.55, Color(0, 0, 0, 0.0))
	var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.15, 0.5); t.width = 256; t.height = 256
	var r := TextureRect.new(); r.texture = t; r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func star_icon(filled: bool, size := 48) -> Control:
	var l := label("★", size, "display", 400, GOLD if filled else Color("#25324f"))
	l.add_theme_color_override("font_outline_color", Color("#8a4b00") if filled else Color("#0a1226"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func fade_in(c: CanvasItem, t := 0.35, delay := 0.0) -> Tween:
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(c, "modulate:a", 1.0, t)
	return tw

## Pop-in like the original's panels (scale from 0.6 with overshoot).
static func pop_in(c: Control, delay := 0.0) -> void:
	c.modulate.a = 0.0
	c.scale = Vector2(0.6, 0.6)
	var go := func():
		c.pivot_offset = c.size * 0.5
		var tw := c.create_tween().set_parallel()
		tw.tween_property(c, "modulate:a", 1.0, 0.2).set_delay(delay)
		tw.tween_property(c, "scale", Vector2.ONE, 0.45).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	go.call_deferred()

## A full-screen modal layer that always centres its panel, whatever container it is added to.
static func modal(owner: Control, panel: Control, dim := 0.6) -> void:
	owner.top_level = true
	owner.position = Vector2.ZERO
	owner.size = owner.get_viewport_rect().size
	owner.get_viewport().size_changed.connect(func(): owner.size = owner.get_viewport_rect().size)
	owner.mouse_filter = Control.MOUSE_FILTER_STOP
	var d := ColorRect.new(); d.color = Color(0.01, 0.03, 0.08, dim); d.set_anchors_preset(Control.PRESET_FULL_RECT)
	owner.add_child(d)
	var sc := ScrollContainer.new(); sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL; center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pad := MarginContainer.new()
	for m in ["margin_left", "margin_right", "margin_top", "margin_bottom"]: pad.add_theme_constant_override(m, 30)
	pad.add_child(panel)
	center.add_child(pad)
	sc.add_child(center)
	owner.add_child(sc)
	# keep the centre container at least screen-sized so small panels sit in the middle
	var fit := func(): center.custom_minimum_size = owner.size
	fit.call_deferred()
	owner.resized.connect(fit)
	add_snow_cap(panel, 18, true)
	pop_in(panel)
