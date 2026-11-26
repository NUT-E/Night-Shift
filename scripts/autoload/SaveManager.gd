extends Node

const SAVE_PATH := "user://mile44_shift_save.cfg"

var highest_unlocked_night: int = 1
var completed_game: bool = false
var mouse_sensitivity: float = 0.0024
var ps1_filter_enabled: bool = true
var voice_enabled: bool = true
var master_volume: float = 0.9
var music_volume: float = 0.78

# Cumulative run stats
var stats := {
	"customers_served": 0,
	"gallons_pumped": 0.0,
	"messes_cleaned": 0,
	"shelves_restocked": 0,
	"breakers_flipped": 0,
	"shots_fired": 0,
	"deaths": 0
}


func _ready() -> void:
	_register_input_actions()
	load_data()


func _register_input_actions() -> void:
	var bindings := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back":    [KEY_S, KEY_DOWN],
		"move_left":    [KEY_A, KEY_LEFT],
		"move_right":   [KEY_D, KEY_RIGHT],
		"shift_action": [KEY_SHIFT],
		"jump":         [KEY_SPACE],
		"crouch":       [KEY_C, KEY_CTRL],
		"interact":     [KEY_E],
		"flashlight":   [KEY_F],
		"reload":       [KEY_R]
	}
	for action_name: String in bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		for kc: int in bindings[action_name]:
			var ev := InputEventKey.new()
			ev.physical_keycode = kc
			InputMap.action_add_event(action_name, ev)


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	highest_unlocked_night = clampi(int(cfg.get_value("progress", "highest_night", 1)), 1, 7)
	completed_game = bool(cfg.get_value("progress", "completed_game", false))
	mouse_sensitivity = clampf(float(cfg.get_value("settings", "mouse_sens", 0.0024)), 0.0008, 0.008)
	ps1_filter_enabled = bool(cfg.get_value("settings", "ps1_filter", true))
	voice_enabled = bool(cfg.get_value("settings", "voice_enabled", true))
	master_volume = clampf(float(cfg.get_value("settings", "master_vol", 0.9)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("settings", "music_vol", 0.78)), 0.0, 1.0)
	for key in stats.keys():
		stats[key] = cfg.get_value("stats", key, stats[key])


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "highest_night", highest_unlocked_night)
	cfg.set_value("progress", "completed_game", completed_game)
	cfg.set_value("settings", "mouse_sens", mouse_sensitivity)
	cfg.set_value("settings", "ps1_filter", ps1_filter_enabled)
	cfg.set_value("settings", "voice_enabled", voice_enabled)
	cfg.set_value("settings", "master_vol", master_volume)
	cfg.set_value("settings", "music_vol", music_volume)
	for key in stats.keys():
		cfg.set_value("stats", key, stats[key])
	cfg.save(SAVE_PATH)


func unlock_night(night_num: int) -> void:
	if night_num > highest_unlocked_night:
		highest_unlocked_night = clampi(night_num, 1, 7)
	save_data()


func mark_game_completed() -> void:
	completed_game = true
	highest_unlocked_night = 7
	save_data()


func reset_run_stats() -> void:
	stats = {
		"customers_served": 0,
		"gallons_pumped": 0.0,
		"messes_cleaned": 0,
		"shelves_restocked": 0,
		"breakers_flipped": 0,
		"shots_fired": 0,
		"deaths": 0
	}
	save_data()
