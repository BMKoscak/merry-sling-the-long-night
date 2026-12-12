extends Control
## Credits overlay opened from the title screen. Lists who and what made the game.

const LINES := [
	["A SEQUEL TO", "Merry Sling"],
	["GAME DESIGN, STORY, CODE", "BMKoscak, with Claude"],
	["ENGINE", "Godot 4.8  ·  Jolt Physics"],
	["CHARACTERS & PROPS", "Built procedurally in Blender"],
	["ENVIRONMENTS", "Poly Haven  ·  HDRIs, textures and models (CC0)"],
	["MUSIC", "Generated with Google Flow Music"],
	["CINEMATICS", "Generated with Google Flow"],
	["VOICES", "Microsoft neural voices via edge-tts"],
	["SOUND EFFECTS", "Synthesized in Python"],
	["TYPE", "Lilita One and Nunito (SIL Open Font License)"],
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UI.theme()
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel_box())
	panel.custom_minimum_size.x = 760
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 6)
	var t := UI.title("CREDITS", 52); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	for l in LINES:
		var head := UI.label(l[0], 20, "display", 400, UI.ICE); head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var body := UI.label(l[1], 19, "body", 700, UI.INK); body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(head); vb.add_child(body)
	var gap := Control.new(); gap.custom_minimum_size.y = 10; vb.add_child(gap)
	var back := UI.button("BACK", queue_free, 28, "green")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; back.custom_minimum_size.x = 240
	vb.add_child(back)
	panel.add_child(vb)
	UI.modal(self, panel)
	back.grab_focus.call_deferred()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		queue_free()
