class_name GameController
extends Node3D

enum AppMode { MENU, TRANSITION, PLAYING, PAUSED, SUMMARY, GAMEOVER, VICTORY }

var mode: AppMode = AppMode.MENU

var station: StationBuilder
var player: PlayerController
var boss: OldRackBoss
var hud: GameHUD
var director: NightDirector
var menu_camera: Camera3D

var _menu_cam_t: float = 0.0
var _active_night: int = 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Build 3D World
	station = StationBuilder.new()
	add_child(station)
	station.build_world()

	# Spawn Player
	player = PlayerController.new()
	add_child(player)
	player.global_position = Vector3(-5.6, 0.14, 0.4)
	player.controls_enabled = false

	# Spawn Old Rack Entity / Boss
	boss = OldRackBoss.new()
	station.add_child(boss)
	boss.setup(station.get_tex("tex_deer_hide"), station.get_tex("tex_antler_bone"))

	# Cinematic Main Menu Camera drifting over foggy Roy's Gas & Mart
	menu_camera = Camera3D.new()
	menu_camera.fov = 62.0
	menu_camera.far = 125.0
	add_child(menu_camera)
	menu_camera.current = true
	menu_camera.global_position = Vector3(-14.5, 3.8, 25.5)
	menu_camera.look_at(Vector3(0.0, 2.4, 8.0), Vector3.UP)

	# Build UI HUD
	hud = GameHUD.new()
	add_child(hud)
	hud.bind_cctv_sources(station.cctv_viewports, station.cctv_names)

	# Build Night Director
	director = NightDirector.new()
	add_child(director)
	director.bind(station, player, hud, boss)

	# Wire Signals
	player.prompt_changed.connect(hud.set_prompt)
	player.player_damaged.connect(_on_player_damaged)
	player.player_died.connect(_on_player_died)

	hud.start_night_requested.connect(_on_start_night_requested)
	hud.resume_requested.connect(_resume_game)
	hud.quit_to_menu_requested.connect(_return_to_menu)
	hud.next_night_requested.connect(_on_next_night_requested)
	hud.retry_night_requested.connect(_on_retry_night_requested)

	director.night_completed.connect(_on_night_completed)
	director.game_victory.connect(_on_game_victory)

	_enter_main_menu()


func _enter_main_menu() -> void:
	get_tree().paused = false
	mode = AppMode.MENU
	director.cleanup_night()
	station.set_dawn_lighting(false)
	station.set_power_state(true)
	station.set_cctv_active_camera(-1)
	station.set_front_shutter_closed(false, false)
	boss.show_sighting_idle(Vector3(1.8, 0.0, 36.2), Vector3(-6.0, 2.0, 20.0), 16.0)
	player.controls_enabled = false
	menu_camera.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_main_menu()
	AudioManager.play_music("mus_menu_mile44", 1.2)


func _on_start_night_requested(night_num: int, _is_new_run: bool) -> void:
	_launch_night(night_num)


func _launch_night(night_num: int) -> void:
	get_tree().paused = false
	_active_night = clampi(night_num, 1, 7)
	mode = AppMode.TRANSITION
	player.controls_enabled = false
	player.camera.current = true
	hud.show_gameplay_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	director.start_night(_active_night)
	hud.show_night_intro(_active_night, func():
		if mode == AppMode.TRANSITION:
			mode = AppMode.PLAYING
			player.controls_enabled = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)


func _on_night_completed(night_num: int, recap_text: String) -> void:
	mode = AppMode.SUMMARY
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.set_prompt("")
	hud.show_shift_summary(night_num, recap_text)


func _on_next_night_requested() -> void:
	_launch_night(mini(7, _active_night + 1))


func _on_retry_night_requested() -> void:
	_launch_night(_active_night)


func _on_player_damaged(_hp: float, _max_hp: float) -> void:
	hud.trigger_hurt_flash()
	hud.trigger_panic_glitch(0.45)


func _on_player_died() -> void:
	if mode == AppMode.GAMEOVER:
		return
	mode = AppMode.GAMEOVER
	director.is_running = false
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.set_prompt("")
	hud.show_boss_bar(false)
	AudioManager.play_music("mus_dread_late_nights", 1.2)
	hud.show_game_over()


func _on_game_victory() -> void:
	mode = AppMode.VICTORY
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.set_prompt("")
	hud.show_victory()


func _pause_game() -> void:
	if mode != AppMode.PLAYING:
		return
	mode = AppMode.PAUSED
	get_tree().paused = true
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_pause(true)


func _resume_game() -> void:
	if mode != AppMode.PAUSED:
		return
	mode = AppMode.PLAYING
	get_tree().paused = false
	hud.show_pause(false)
	var modal_open := hud.register_panel.visible or hud.cctv_panel.visible or hud.evidence_panel.visible or hud.is_dialogue_choices_visible()
	player.controls_enabled = not modal_open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if modal_open else Input.MOUSE_MODE_CAPTURED


func _return_to_menu() -> void:
	_enter_main_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if mode == AppMode.PLAYING:
			if hud.cctv_panel.visible or hud.register_panel.visible or hud.evidence_panel.visible:
				return # Handled by HUD modal close
			_pause_game()
			get_viewport().set_input_as_handled()
		elif mode == AppMode.PAUSED:
			if hud.settings_panel.visible:
				hud.settings_panel.visible = false
				hud.pause_panel.visible = true
			else:
				_resume_game()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if mode == AppMode.MENU:
		_menu_cam_t += delta * 0.16
		var cx := -13.0 + sin(_menu_cam_t) * 6.5
		var cz := 25.5 + cos(_menu_cam_t * 0.8) * 3.5
		menu_camera.global_position = Vector3(cx, 3.6 + sin(_menu_cam_t * 1.4) * 0.35, cz)
		menu_camera.look_at(Vector3(-0.5, 2.2, 10.0), Vector3.UP)
	elif mode == AppMode.PLAYING or mode == AppMode.TRANSITION:
		hud.update_player_status(player, _active_night >= 6)
