extends Node
## Global state: progress, settings, screen routing.

signal screen_requested(screen: String, args: Dictionary)
signal settings_changed

const SAVE_PATH := "user://long_night_save.json"
const Levels := preload("res://scripts/data/levels.gd")

var progress := {
	"stars": {},        # level_id -> int
	"best": {},         # level_id -> int score
	"beacons": [],      # lit beacon ids
	"seen_intro": false,
	"seen_cutscenes": [],
}
var settings := {
	"master": 0.8, "music": 0.7, "sfx": 0.9, "voice": 1.0,
	"fullscreen": false, "quality": 2,  # 0 low, 1 medium, 2 high, 3 ultra
	"sensitivity": 1.0, "invert_y": false, "camera_shake": 1.0, "subtitles": true,
}
## Set from the command line for silent automated tests: --autotest / --shot=<name>
var autotest := ""
var current_level := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_game()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="): autotest = a.get_slice("=", 1)
	apply_settings()

# ------------------------------------------------------------ routing
func go(screen: String, args := {}) -> void:
	screen_requested.emit(screen, args)

# ------------------------------------------------------------ progress
func level_unlocked(id: String) -> bool:
	var order: Array = Levels.order()
	var i := order.find(id)
	if i <= 0: return true
	return progress.stars.has(order[i - 1])

func record_result(id: String, score: int, stars: int) -> Dictionary:
	var new_best: bool = score > int(progress.best.get(id, 0))
	progress.best[id] = max(score, int(progress.best.get(id, 0)))
	progress.stars[id] = max(stars, int(progress.stars.get(id, 0)))
	var lit := ""
	var lv: Dictionary = Levels.get_level(id)
	if lv.has("lights_beacon") and not progress.beacons.has(lv.lights_beacon):
		progress.beacons.append(lv.lights_beacon)
		lit = lv.lights_beacon
	save_game()
	return {"new_best": new_best, "beacon_lit": lit}

func total_stars() -> int:
	var t := 0
	for k in progress.stars: t += int(progress.stars[k])
	return t

func next_level(id: String) -> String:
	var order: Array = Levels.order()
	var i := order.find(id)
	return order[i + 1] if i >= 0 and i + 1 < order.size() else ""

func has_progress() -> bool:
	return progress.stars.size() > 0 or progress.seen_intro

func reset_progress() -> void:
	progress = {"stars": {}, "best": {}, "beacons": [], "seen_intro": false, "seen_cutscenes": []}
	save_game()

# ------------------------------------------------------------ persistence
func save_game() -> void:
	if autotest != "": return  # tests never touch the player's save
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"progress": progress, "settings": settings}, "\t"))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY: return
	for k in d.get("progress", {}): progress[k] = d.progress[k]
	for k in d.get("settings", {}): settings[k] = d.settings[k]

func set_setting(key: String, value) -> void:
	settings[key] = value
	apply_settings()
	save_game()

func apply_settings() -> void:
	if not autotest:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	for bus in ["Master", "Music", "SFX", "Voice"]:
		var idx := AudioServer.get_bus_index(bus)
		if idx < 0: continue
		var v: float = settings.get(bus.to_lower(), 1.0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(max(v, 0.0001)))
	if autotest:
		AudioServer.set_bus_mute(0, true)
	settings_changed.emit()

# ------------------------------------------------------------ input
func _setup_input() -> void:
	var map := {
		"fire": [_mb(MOUSE_BUTTON_LEFT), _key(KEY_SPACE), _joy(JOY_BUTTON_A)],
		"ability": [_mb(MOUSE_BUTTON_LEFT), _key(KEY_SPACE), _joy(JOY_BUTTON_A)],
		"aim_left": [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1)],
		"aim_right": [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1)],
		"aim_up": [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1)],
		"aim_down": [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1)],
		"pull": [_axis(JOY_AXIS_TRIGGER_RIGHT, 1)],
		"pause": [_key(KEY_ESCAPE), _key(KEY_P), _joy(JOY_BUTTON_START)],
		"restart": [_key(KEY_R), _joy(JOY_BUTTON_BACK)],
		"next_hero": [_key(KEY_TAB), _joy(JOY_BUTTON_RIGHT_SHOULDER)],
		"overview": [_mb(MOUSE_BUTTON_RIGHT), _key(KEY_V), _joy(JOY_BUTTON_Y)],
		"skip": [_key(KEY_ENTER), _key(KEY_ESCAPE), _joy(JOY_BUTTON_B)],
	}
	for action in map:
		if not InputMap.has_action(action): InputMap.add_action(action, 0.25)
		for ev in map[action]: InputMap.action_add_event(action, ev)

func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new(); e.physical_keycode = k; return e
func _mb(b: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new(); e.button_index = b; return e
func _joy(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new(); e.button_index = b; return e
func _axis(a: JoyAxis, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new(); e.axis = a; e.axis_value = v; return e
