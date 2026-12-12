extends Node3D
## Title: the heroes keep watch around a campfire under the endless night while the camera drifts.

const Levels := preload("res://scripts/data/levels.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
const CreditsPanel := preload("res://scripts/ui/credits_panel.gd")

var args := {}
var world: WorldBuilder
var cam: Camera3D
var ui: Control
var menu: VBoxContainer
var _t := 0.0
var _heroes: Array[Node3D] = []

func _ready() -> void:
	world = WorldBuilder.new("dawn" if Game.progress.beacons.size() >= 3 and Game.progress.stars.has("3-4") else "village")
	add_child(world)
	var fire_pos := Vector3(-2, 0, -14)
	world.add_campfire(fire_pos)
	var spots := {"santa": Vector3(-3.6, 0, -13.2), "elf": Vector3(-0.6, 0, -12.6), "reindeer": Vector3(0.2, 0, -15.6), "snowman": Vector3(-4.5, 0, -16.2), "gingerbread": Vector3(-1.6, 0, -11.9)}
	for h in spots:
		var p: Vector3 = spots[h]
		p.y = world.height_at(p.x, p.z)
		var path := "res://assets/characters/%s.glb" % h
		if not ResourceLoader.exists(path): continue
		var m: Node3D = (load(path) as PackedScene).instantiate()
		m.position = p
		m.scale = Vector3.ONE * (1.2 if h != "reindeer" else 1.3)
		add_child(m)
		var fp := Vector3(fire_pos.x, p.y, fire_pos.z)
		m.look_at(m.position + (m.position - fp), Vector3.UP)  # model faces +Z, so look away = face fire
		_heroes.append(m)
	var s := Sling.new(); s.position = Vector3(6, world.height_at(6, -18) - 0.1, -18); s.rotation.y = 0.5
	add_child(s)
	cam = Camera3D.new(); cam.fov = 50; cam.far = 9000
	add_child(cam)
	var attr := CameraAttributesPractical.new()
	attr.dof_blur_far_enabled = true; attr.dof_blur_far_distance = 40.0; attr.dof_blur_far_transition = 60.0; attr.dof_blur_amount = 0.08
	cam.attributes = attr
	Audio.music("title")
	_build_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(dt: float) -> void:
	_t += dt
	var a := _t * 0.035
	var center := Vector3(-2, world.height_at(-2, -14) + 1.0, -14)
	cam.position = center + Vector3(sin(a) * 4.0 + 7.0, 2.2 + sin(_t * 0.2) * 0.3, cos(a) * 3.0 + 9.0)
	cam.look_at(center + Vector3(-4.0, 4.6, -6.0))
	for i in _heroes.size():
		var h := _heroes[i]
		h.position.y = world.height_at(h.position.x, h.position.z) + absf(sin(_t * 2.0 + i)) * 0.04

func _build_ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	ui = Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); ui.theme = UI.theme()
	cl.add_child(ui)
	ui.add_child(UI.vignette())
	# top shade so the logo reads against the aurora
	var g := Gradient.new(); g.set_color(0, Color(0.0, 0.02, 0.08, 0.75)); g.set_color(1, Color(0, 0, 0, 0))
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1); gt.width = 4; gt.height = 256
	var shade := TextureRect.new(); shade.texture = gt; shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_TOP_WIDE); shade.offset_bottom = 560
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)
	# chunky logo, like the first game's
	var logo := VBoxContainer.new()
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.grow_horizontal = Control.GROW_DIRECTION_BOTH
	logo.offset_top = 50
	logo.add_theme_constant_override("separation", -26)
	var l1 := UI.label("MERRY SLING", 132, "display", 400, UI.GOLD)
	l1.add_theme_constant_override("outline_size", 26)
	l1.add_theme_color_override("font_shadow_color", Color(0.15, 0.05, 0.0, 0.8))
	l1.add_theme_constant_override("shadow_offset_x", 0); l1.add_theme_constant_override("shadow_offset_y", 10)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_child(l1)
	var l2 := UI.label("THE LONG NIGHT", 64, "display", 400, UI.ICE)
	l2.add_theme_color_override("font_outline_color", UI.NAVY)
	l2.add_theme_constant_override("outline_size", 18)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_child(l2)
	var tag := UI.label("Perchta stole the Solstice Star. Light the beacons and bring back the dawn!", 24, "body", 900, UI.INK)
	tag.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.14)); tag.add_theme_constant_override("outline_size", 8)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tag_box := MarginContainer.new(); tag_box.add_theme_constant_override("margin_top", 34); tag_box.add_child(tag)
	logo.add_child(tag_box)
	ui.add_child(logo)
	UI.fade_in(logo, 1.0, 0.2)
	logo.pivot_offset = Vector2(0, 0)
	# menu: big green PLAY, red buttons, then a row of icon tiles
	menu = VBoxContainer.new()
	menu.set_anchors_preset(Control.PRESET_CENTER)
	menu.grow_horizontal = Control.GROW_DIRECTION_BOTH; menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu.offset_top = -10
	menu.add_theme_constant_override("separation", 16)
	var first: Button
	if Game.has_progress():
		first = UI.button("CONTINUE", _continue, 40, "green"); menu.add_child(first)
		menu.add_child(UI.button("NEW JOURNEY", _new))
	else:
		first = UI.button("PLAY", _new, 44, "green"); menu.add_child(first)
	menu.add_child(UI.button("CHAPTERS", func(): Game.go("journey", {})))
	for b2 in menu.get_children(): (b2 as Button).custom_minimum_size.x = 340
	var tiles := HBoxContainer.new(); tiles.alignment = BoxContainer.ALIGNMENT_CENTER
	tiles.add_theme_constant_override("separation", 26)
	tiles.add_child(_tile("?", "HOW TO PLAY", func(): ui.add_child(preload("res://scripts/ui/howto_panel.gd").new())))
	tiles.add_child(_tile("⚙", "SETTINGS", func(): ui.add_child(SettingsPanel.new())))
	tiles.add_child(_tile("♪", "CREDITS", func(): ui.add_child(CreditsPanel.new())))
	tiles.add_child(_tile("✕", "QUIT", func(): get_tree().quit()))
	menu.add_child(tiles)
	ui.add_child(menu)
	UI.fade_in(menu, 0.6, 0.6)
	first.grab_focus.call_deferred()
	var pill := PanelContainer.new()
	var sb := UI.glass(22, 0.8); sb.set_corner_radius_all(26)
	sb.content_margin_left = 22; sb.content_margin_right = 22; sb.content_margin_top = 6; sb.content_margin_bottom = 8
	pill.add_theme_stylebox_override("panel", sb)
	pill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN; pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pill.offset_right = -40; pill.offset_bottom = -36
	var stars := UI.label("★ %d / %d" % [Game.total_stars(), Levels.order().size() * 3], 30, "display", 400, UI.GOLD)
	pill.add_child(stars)
	ui.add_child(pill)
	var ver := UI.label("v2.0  ·  the sequel to Merry Sling", 16, "body", 700, Color(1, 1, 1, 0.5))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); ver.position = Vector2(40, -50)
	ui.add_child(ver)

func _tile(icon: String, tip: String, cb: Callable) -> Control:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 4)
	var b := UI.icon_button(icon, cb, "slate")
	b.custom_minimum_size = Vector2(76, 70)
	b.add_theme_font_size_override("font_size", 30)
	b.tooltip_text = tip
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)
	var l := UI.label(tip, 15, "body", 900, UI.INK)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.14)); l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 96
	v.add_child(l)
	return v

func _continue() -> void:
	Game.go("journey", {})

func _new() -> void:
	if Game.has_progress(): Game.reset_progress()
	Game.go("story", {"id": "intro", "then": "1-1"})
