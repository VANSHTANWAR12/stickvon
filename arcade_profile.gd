extends RefCounted

const DATA_FILE := "user://overdrive.cfg"
const CONFIG := {
	"master": 0.8, "music": 0.52, "sfx": 0.9,
	"fullscreen": false, "resolution": 0, "vsync": true, "fps": 60,
	"shake": 0.65, "particles": 2, "glow": 0.8, "crt": false, "chromatic": false,
	"reduced_motion": false, "reduced_flashing": false, "slowmo": false,
	"theme": 0, "name1": "PLAYER 01", "name2": "PLAYER 02",
	"paddle1": Color("#4eeaff"), "paddle2": Color("#ff559f"), "ball_color": Color("#e6f8ff"),
	"trail": true, "impacts": true, "win_score": 7, "ball_speed": 420.0,
	"difficulty": 1, "powers": true, "dash": true
}
const RESOLUTIONS := [Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]
const ACTIONS := {
	&"p1_up": "P1 Up", &"p1_down": "P1 Down", &"p1_dash": "P1 Dash", &"p1_charge": "P1 Charge",
	&"p2_up": "P2 Up", &"p2_down": "P2 Down", &"p2_dash": "P2 Dash", &"p2_charge": "P2 Charge",
	&"restart": "Rematch", &"match_pause": "Pause"
}

var values: Dictionary = CONFIG.duplicate()
var bindings: Dictionary = {}
var totals: Dictionary = {"matches": 0, "wins": 0, "hits": 0, "best": 0, "powers": 0}
var storage_path := DATA_FILE

func load_profile() -> void:
	var file := ConfigFile.new()
	if file.load(storage_path) != OK:
		return
	for key in CONFIG:
		values[key] = file.get_value("settings", key, CONFIG[key])
	for action in ACTIONS:
		var keycode := int(file.get_value("keys", String(action), 0))
		if keycode > 0:
			bind_key(action, keycode)
	for key in totals:
		totals[key] = int(file.get_value("stats", key, 0))

func save_profile() -> Error:
	var file := ConfigFile.new()
	for key in values:
		file.set_value("settings", key, values[key])
	for action in bindings:
		file.set_value("keys", String(action), bindings[action])
	for key in totals:
		file.set_value("stats", key, totals[key])
	return file.save(storage_path)

func bind_key(action: StringName, keycode: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode as Key
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	bindings[action] = keycode

func apply_settings(window: Window) -> void:
	for pair in [[&"Master", "master"], [&"Music", "music"], [&"SFX", "sfx"]]:
		var bus := AudioServer.get_bus_index(pair[0])
		if bus >= 0:
			var level := float(values[pair[1]])
			AudioServer.set_bus_mute(bus, is_zero_approx(level))
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(level, 0.001)))
	Engine.max_fps = int(values.fps)
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
	if OS.has_feature("mobile"):
		return
	window.mode = Window.MODE_FULLSCREEN if values.fullscreen else Window.MODE_WINDOWED
	if not values.fullscreen:
		window.size = RESOLUTIONS[clampi(int(values.resolution), 0, RESOLUTIONS.size() - 1)]

func record_match(winner: int, hits: int, best: int, collected: int) -> void:
	totals.matches += 1
	totals.wins += int(winner == 1)
	totals.hits += hits
	totals.best = maxi(totals.best, best)
	totals.powers += collected
	save_profile()
