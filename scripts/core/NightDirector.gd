class_name NightDirector
extends Node

signal night_completed(night_num: int, recap_text: String)
signal game_victory

var station: StationBuilder
var player: PlayerController
var hud: GameHUD
var boss: OldRackBoss

var current_night: int = 1
var is_running: bool = false
var tasks: Array = [] # [{"id": String, "text": String, "done": bool}]

var active_customer: CustomerNPC = null
var active_vehicle: VehicleNPC = null
var dynamic_nodes: Array[Node] = []
var active_flares: Array = []

# Dialogue state
var _dlg_queue: Array = []
var _dlg_index: int = 0
var _dlg_done_cb: Callable = Callable()
var _dlg_choices: Array = []
var _dlg_choice_cb: Callable = Callable()
var _dlg_auto_timer: float = 0.0

# Night-specific flags
var _voicemail_played: bool = false
var _elena_sighting_done: bool = false
var _night3_trophy_blackout_done: bool = false
var _night6_siege_started: bool = false
var _night6_siege_done: bool = false
var _night7_waiting_outdoor_valve: bool = false
var _boss_fight_active: bool = false
var _shift_finish_triggered: bool = false

# CB Radio Broadcast state
var _cb_pending_task_id: String = ""
var _cb_pending_night: int = 0

# Live 4-Cam CCTV Anomaly Hunt state
var _cctv_anomaly_active: bool = false
var _cctv_anomaly_cam: int = -1
var _cctv_anomaly_task_id: String = ""
var _cctv_anomaly_type: String = ""
var _cctv_anomaly_world_pos: Vector3 = Vector3.ZERO
var _cctv_anomaly_has_entity: bool = false
var _cctv_scan_timer: float = 0.0
var _cctv_scan_duration: float = 2.6
var _cctv_anomaly_eyes: Node3D = null
var _ammo_crate_cooldown: float = 0.0

# Fleeting Forest Sightings (disappears INSTANTLY if player approaches!)
var _fleeting_active: bool = false
var _fleeting_pos: Vector3 = Vector3.ZERO
var _fleeting_timer: float = 0.0
var _fleeting_vanish_dist: float = 17.5
var _n3_trevor_fleeting_done: bool = false
var _n3_marcus_fleeting_done: bool = false
var _n4_shed_fleeting_done: bool = false


func bind(st: StationBuilder, pl: PlayerController, h: GameHUD, b: OldRackBoss) -> void:
	station = st
	player = pl
	hud = h
	boss = b

	# Connect world signals
	station.voicemail_interacted.connect(_on_voicemail_interacted)
	station.register_interacted.connect(_on_register_interacted)
	station.cctv_interacted.connect(_on_cctv_interacted)
	station.cb_radio_interacted.connect(_on_cb_radio_interacted)
	station.lockbox_interacted.connect(_on_lockbox_interacted)
	station.front_door_lock_toggled.connect(_on_front_door_lock_toggled)
	station.ammo_crate_interacted.connect(_on_ammo_crate_interacted)

	station.pump_1.fueling_completed.connect(_on_fueling_completed)
	station.pump_2.fueling_completed.connect(_on_fueling_completed)
	station.pump_1.fueling_ticked.connect(_on_fueling_ticked)
	station.pump_2.fueling_ticked.connect(_on_fueling_ticked)
	station.pump_1.fuel_puddle_ignited.connect(_on_fuel_puddle_ignited)
	station.pump_2.fuel_puddle_ignited.connect(_on_fuel_puddle_ignited)
	station.pump_1.emergency_valve_touched.connect(_on_night7_emergency_valve_touched)
	station.breaker_box.power_restored.connect(_on_power_restored)
	station.breaker_box.floodlight_override_triggered.connect(_on_floodlight_override)

	for slot_id in station.shelf_slots.keys():
		var slot: ShelfSlot = station.shelf_slots[slot_id]
		slot.restocked.connect(_on_shelf_restocked)

	# Connect player combat signals
	player.weapon_fired_shotgun.connect(_on_shotgun_fired)
	player.weapon_fired_flare.connect(_on_flare_fired)

	# Connect boss signals
	boss.hp_changed.connect(_on_boss_hp_changed)
	boss.phase_changed.connect(_on_boss_phase_changed)
	boss.ambush_triggered.connect(_on_boss_ambush)
	boss.boss_defeated.connect(_on_boss_defeated)

	# Connect HUD overlay signals
	hud.register_checkout_confirmed.connect(_on_register_checkout_confirmed)
	hud.register_closed.connect(_restore_fps_controls)
	hud.cctv_closed.connect(_on_cctv_closed)
	hud.cctv_camera_changed.connect(_on_cctv_camera_changed)
	hud.evidence_closed.connect(_on_evidence_closed)
	hud.dialogue_advance_requested.connect(_advance_dialogue)
	hud.dialogue_choice_selected.connect(_on_dialogue_choice_selected)


func start_night(night_num: int) -> void:
	cleanup_night()
	current_night = clampi(night_num, 1, 7)
	is_running = true
	_voicemail_played = false
	_elena_sighting_done = false
	_night3_trophy_blackout_done = false
	_night6_siege_started = false
	_night6_siege_done = false
	_night7_waiting_outdoor_valve = false
	_boss_fight_active = false
	_shift_finish_triggered = false
	_cb_pending_task_id = ""
	_cb_pending_night = 0
	_cctv_anomaly_active = false
	_cctv_anomaly_cam = -1
	_cctv_anomaly_has_entity = false
	_cctv_scan_timer = 0.0
	_ammo_crate_cooldown = 0.0
	_fleeting_active = false
	_n3_trevor_fleeting_done = false
	_n3_marcus_fleeting_done = false
	_n4_shed_fleeting_done = false

	# Reset world state cleanly
	station.set_dawn_lighting(false)
	station.set_power_state(true)
	station.set_front_shutter_closed(false, false)
	station.set_front_door_locked(false)
	station.knock_over_trash_bin(false)
	station.set_trash_chore_active(false)
	station.set_cb_radio_alert(false)
	station.set_cctv_alert(false)
	station.set_cctv_active_camera(-1)
	station.set_radio_station((current_night - 1) % 3)
	station.set_dumpster_lid_anomaly(false)
	station.pump_1.clear_request()
	station.pump_2.clear_request()
	station.pump_1.enable_boss_trap(false)
	station.pump_2.enable_boss_trap(false)
	station.breaker_box.set_boss_floodlight_mode(false)
	station.lockbox_unlocked = (current_night >= 6)
	station.lockbox_taken = (current_night == 7)
	station.ammo_crate_indoor.visible = (current_night == 7)
	station.ammo_crate_outdoor.visible = (current_night == 7)
	for s in station.shelf_slots.values():
		s.set_depleted(false)
	boss.set_hidden_mode()
	hud.show_boss_bar(false)
	hud.hide_dialogue()
	hud.set_cctv_anomaly_status("SIGNAL NOMINAL — CYCLE CAMERAS [1-4]", false)

	player.reset_for_night(Vector3(-5.6, 0.14, 0.4), -90.0, current_night == 7)

	if current_night <= 3:
		AudioManager.play_music("mus_ambient_night_calm", 1.8)
	else:
		AudioManager.play_music("mus_dread_late_nights", 1.8)

	station.set_voicemail_blinking(true)
	AudioManager.play_sfx_3d("sfx_phone_ring", Vector3(-4.2, 1.18, -1.25), -4.0)

	match current_night:
		1: _setup_night_1()
		2: _setup_night_2()
		3: _setup_night_3()
		4: _setup_night_4()
		5: _setup_night_5()
		6: _setup_night_6()
		7: _setup_night_7()

	_refresh_hud_tasks()


func cleanup_night() -> void:
	is_running = false
	_fleeting_active = false
	_cctv_anomaly_active = false
	AudioManager.stop_voice()
	if is_instance_valid(_cctv_anomaly_eyes):
		_cctv_anomaly_eyes.queue_free()
		_cctv_anomaly_eyes = null
	for n in dynamic_nodes:
		if is_instance_valid(n):
			n.queue_free()
	dynamic_nodes.clear()
	for f in active_flares:
		if is_instance_valid(f["node"]):
			f["node"].queue_free()
	active_flares.clear()
	active_customer = null
	active_vehicle = null
	tasks.clear()


# =============================================================================
# 7 TENSION-PACKED NIGHTS (CB RADIO + CCTV ANOMALY HUNT + FLEETING SIGHTINGS!)
# =============================================================================

func _setup_night_1() -> void:
	tasks = [
		{"id": "vm", "text": "Play Roy's voicemail on the counter phone", "done": false},
		{"id": "stock_snacks", "text": "Restock empty Snacks shelf (Crate in Back Room)", "done": false},
		{"id": "brenda", "text": "Serve Brenda at the Register", "done": false},
		{"id": "dale", "text": "Serve Dale (Pump 1 Gas + Register)", "done": false},
		{"id": "hank1", "text": "Serve Hank at the Register", "done": false},
		{"id": "mop1", "text": "Grab Mop from Back Room & clean muddy footprints", "done": false},
		{"id": "cctv1", "text": "MOTION ALERT! Scan 4-Cam CCTV Monitor to find the anomaly", "done": false}
	]
	station.shelf_slots["snacks"].set_depleted(true)


func _setup_night_2() -> void:
	tasks = [
		{"id": "vm", "text": "Play Roy's voicemail on the counter phone", "done": false},
		{"id": "carla", "text": "Serve Carla (Pump 2 Gas + Register)", "done": false},
		{"id": "gus", "text": "Serve Gus (Pump 1 Gas + Motor Oil)", "done": false},
		{"id": "power2", "text": "Restore power at NW Exterior Generator Shed", "done": false},
		{"id": "ev_n2", "text": "Inspect the Gouged Steel Dumpster out back", "done": false},
		{"id": "mop_blood2", "text": "Mop bloody cloven hoofprints near Pump 2", "done": false},
		{"id": "kyle", "text": "Serve Kyle at the Register", "done": false},
		{"id": "cctv2", "text": "CCTV MOTION SPIKE! Scan cameras [1-4] to locate source", "done": false}
	]


func _setup_night_3() -> void:
	tasks = [
		{"id": "vm", "text": "Play Roy's voicemail on the counter phone", "done": false},
		{"id": "stock_drinks", "text": "Restock empty Drinks shelf", "done": false},
		{"id": "stock_oil", "text": "Restock empty Motor Oil shelf", "done": false},
		{"id": "trevor", "text": "Serve Trevor (Pump 2 Gas + Energy Drinks)", "done": false},
		{"id": "marcus", "text": "Serve Marcus (Pump 1 Gas + Smokes)", "done": false},
		{"id": "mop3", "text": "Mop dark smear Marcus tracked inside", "done": false},
		{"id": "cctv3", "text": "CCTV MOTION ALERT! Scan cameras [1-4] for anomaly", "done": false},
		{"id": "ev_n3", "text": "Inspect stacked trophy pile outside back steel door", "done": false},
		{"id": "power3", "text": "Reset Main Breaker at NW Generator Shed", "done": false}
	]
	station.shelf_slots["drinks"].set_depleted(true)
	station.shelf_slots["oil"].set_depleted(true)


func _setup_night_4() -> void:
	tasks = [
		{"id": "vm", "text": "Play Roy's voicemail on the counter phone", "done": false},
		{"id": "sam", "text": "Serve Sam at the Register", "done": false},
		{"id": "hank4", "text": "Ring up Hank at the Register", "done": false},
		{"id": "ev_n4", "text": "Check behind the Exterior Dumpster", "done": false},
		{"id": "power4", "text": "Restore power at NW Generator Shed", "done": false},
		{"id": "mop4", "text": "Mop bloody drag marks outside back steel door", "done": false},
		{"id": "cctv4", "text": "CCTV STATIC SPIKE! Scan cameras [1-4] immediately!", "done": false}
	]


func _setup_night_5() -> void:
	tasks = [
		{"id": "vm", "text": "Play Roy's voicemail on the counter phone", "done": false},
		{"id": "stock_snacks", "text": "Restock empty Snacks shelf", "done": false},
		{"id": "miller", "text": "Serve Deputy Miller's black coffee", "done": false},
		{"id": "elena", "text": "Go outside & pump gas for Elena at Pump 1", "done": false},
		{"id": "ev_n5", "text": "Inspect the Back Storage Room Window", "done": false},
		{"id": "power5", "text": "Reset Main Breaker at NW Generator Shed", "done": false}
	]
	station.shelf_slots["snacks"].set_depleted(true)


func _setup_night_6() -> void:
	tasks = [
		{"id": "vm", "text": "Play Roy's urgent voicemail", "done": false},
		{"id": "caleb", "text": "Serve the Drifter (Wooden Matches)", "done": false},
		{"id": "lock6", "text": "LOCK the Front Door Deadbolt immediately!", "done": false},
		{"id": "lockbox6", "text": "Unlock Roy's Weapon Lockbox under counter", "done": false},
		{"id": "power6", "text": "Reset Main Breaker at NW Generator Shed", "done": false},
		{"id": "ev_n6", "text": "Inspect what was left outside the front doors", "done": false}
	]


func _setup_night_7() -> void:
	tasks = [
		{"id": "vm", "text": "Answer the ringing counter phone", "done": false},
		{"id": "valve7", "text": "GO OUTSIDE & shut off Pump 1 Emergency Fuel Valve!", "done": false},
		{"id": "boss", "text": "SURVIVE & DEFEAT OLD RACK IN THE FORECOURT!", "done": false}
	]
	hud.show_toast("NIGHT 7 — Shotgun [1] (5 Shells), Flare Gun [2]. Outdoor Ammo Crate beside East Canopy Pillar!", 6.5)


# =============================================================================
# CB RADIO SYSTEM & LIVE 4-CAMERA CCTV ANOMALY HUNT
# =============================================================================

func _trigger_cb_broadcast(night_key: int, task_id: String) -> void:
	_cb_pending_night = night_key
	_cb_pending_task_id = task_id
	station.set_cb_radio_alert(true)
	hud.show_toast("CB RADIO CH. 19 CRACKLING! Tune the radio behind the counter [E]!", 6.0)


func _on_cb_radio_interacted() -> void:
	if not is_running or _cb_pending_task_id.is_empty():
		return
	var task_id := _cb_pending_task_id
	var nkey := _cb_pending_night
	_cb_pending_task_id = ""
	station.set_cb_radio_alert(false)

	var lines: Array = DialogueData.CB_BROADCASTS.get(nkey, [])
	_play_dialogue_sequence(lines, func():
		_complete_task(task_id)
		match task_id:
			"cb1":
				get_tree().create_timer(2.8).timeout.connect(func():
					if is_running and current_night == 1: _spawn_hank_n1()
				)
			"cb2":
				get_tree().create_timer(2.8).timeout.connect(func():
					if is_running and current_night == 2: _spawn_gus_n2()
				)
			"cb3":
				get_tree().create_timer(2.6).timeout.connect(func():
					if is_running and current_night == 3: _spawn_marcus_n3()
				)
			"cb5":
				get_tree().create_timer(2.6).timeout.connect(func():
					if is_running and current_night == 5: _spawn_elena_n5()
				)
	)


func _arm_cctv_anomaly(cam_idx: int, task_id: String, anomaly_type: String, toast_msg: String) -> void:
	_cctv_anomaly_active = true
	_cctv_anomaly_cam = cam_idx
	_cctv_anomaly_task_id = task_id
	_cctv_anomaly_type = anomaly_type
	_cctv_scan_timer = 0.0
	station.set_cctv_alert(true)
	AudioManager.play_sfx("sfx_cctv_switch", -1.0)
	hud.show_toast(toast_msg, 6.5)

	# Prepare live 3D visual anomaly on the target camera (plus proximity-vanish tracking so it NEVER freezes if player walks up!)
	_cctv_anomaly_has_entity = false
	_cctv_anomaly_world_pos = Vector3.ZERO
	match anomaly_type:
		"n1_eyes":
			_spawn_glowing_eyes_prop(Vector3(1.5, 2.35, 36.2))
			_cctv_anomaly_world_pos = Vector3(1.5, 0.0, 36.2)
			_cctv_anomaly_has_entity = true
		"n2_dumpster":
			station.set_dumpster_lid_anomaly(true)
			boss.show_sighting_idle(Vector3(-8.8, 0.0, -17.8), Vector3(-5.0, 2.0, -12.0), 16.0)
			_cctv_anomaly_world_pos = Vector3(-8.8, 0.0, -17.8)
			_cctv_anomaly_has_entity = true
		"n3_trophy":
			_spawn_evidence("n3_trophy_pile", Vector3(-3.0, 0.02, -13.2))
		"n4_mile44":
			boss.show_sighting_idle(Vector3(1.5, 0.0, 36.2), Vector3(0.0, 2.0, 18.0), 20.0)
			_cctv_anomaly_world_pos = Vector3(1.5, 0.0, 36.2)
			_cctv_anomaly_has_entity = true


func _spawn_glowing_eyes_prop(pos: Vector3) -> void:
	if is_instance_valid(_cctv_anomaly_eyes):
		_cctv_anomaly_eyes.queue_free()
	var n := Node3D.new()
	station.add_child(n)
	n.global_position = pos
	var emat := StandardMaterial3D.new()
	emat.albedo_color = Color(1.0, 0.88, 0.36)
	emat.emission_enabled = true
	emat.emission = Color(1.0, 0.88, 0.36)
	emat.emission_energy_multiplier = 5.0
	for ox: float in [-0.14, 0.14]:
		var m := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.065; sp.height = 0.10
		m.mesh = sp; m.material_override = emat
		m.position = Vector3(ox, 0, 0)
		n.add_child(m)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.85, 0.35)
	l.light_energy = 1.4
	l.omni_range = 6.0
	n.add_child(l)
	_cctv_anomaly_eyes = n


func _resolve_cctv_anomaly() -> void:
	var tid := _cctv_anomaly_task_id
	var atype := _cctv_anomaly_type
	_cctv_anomaly_active = false
	_cctv_anomaly_cam = -1
	_cctv_anomaly_has_entity = false
	_cctv_scan_timer = 0.0
	station.set_cctv_alert(false)
	hud.trigger_cctv_glitch(1.0)
	AudioManager.play_sfx("sfx_scare_sting", -2.5)
	hud.set_cctv_anomaly_status("ANOMALY LOGGED — FEED CLEARED", false)

	match atype:
		"n1_eyes":
			if is_instance_valid(_cctv_anomaly_eyes):
				_cctv_anomaly_eyes.queue_free()
				_cctv_anomaly_eyes = null
			hud.show_toast("Two pale eyes blinked deep inside the Mile 44 pines... then vanished.", 5.0)
		"n2_dumpster":
			station.set_dumpster_lid_anomaly(false)
			boss.set_hidden_mode()
			hud.show_toast("Antlers ducked behind the generator shed right as it vanished into the dark!", 5.0)
		"n3_trophy":
			hud.show_toast("Something piled torn flannel & dead crows outside your back steel door! Go inspect it.", 5.5)
		"n4_mile44":
			boss.set_hidden_mode()
			hud.show_toast("OLD RACK WAS STARING DEAD AHEAD FROM MILE 44 — THEN VANISHED!", 5.0)

	_complete_task(tid)


# =============================================================================
# FLEETING FOREST SIGHTINGS WHILE PUMPING GAS (VANISHES IF YOU APPROACH!)
# =============================================================================

func _spawn_fleeting_forest_sighting(pos: Vector3, look_pos: Vector3) -> void:
	if _fleeting_active or _boss_fight_active or _cctv_anomaly_active:
		return
	_fleeting_active = true
	_fleeting_pos = pos
	_fleeting_timer = 6.5
	boss.show_sighting_idle(pos, look_pos, 18.0)
	# Subtle eerie whisper/scrape in the trees so attentive players look toward the treeline!
	AudioManager.play_sfx_3d("sfx_antler_scrape", pos, -5.0, 0.85, 65.0)


func _vanish_fleeting_sighting(approached: bool) -> void:
	if not _fleeting_active:
		return
	_fleeting_active = false
	boss.set_hidden_mode()
	if approached:
		# Sudden snap + brief VHS panic glitch when you walk closer and it vanishes in an instant!
		hud.trigger_panic_glitch(0.62)
		AudioManager.play_sfx_3d("sfx_scare_sting", _fleeting_pos, -4.5, 1.15, 65.0)
		hud.show_toast("...Nothing there. Whatever was standing in the pines just vanished.", 3.8)


func _on_fueling_ticked(pump_id: int, cur_dollars: float, _target_dollars: float) -> void:
	if not is_running:
		return
	# Night 3 Trevor (Pump 2): Fleeting sighting at East treeline while pumping!
	if current_night == 3 and pump_id == 2 and not _n3_trevor_fleeting_done and cur_dollars >= 9.0:
		_n3_trevor_fleeting_done = true
		_spawn_fleeting_forest_sighting(Vector3(24.0, 0.0, 16.5), player.global_position)
	# Night 3 Marcus (Pump 1): Fleeting sighting across Highway 9 at Mile 44 while pumping!
	elif current_night == 3 and pump_id == 1 and not _n3_marcus_fleeting_done and cur_dollars >= 12.0:
		_n3_marcus_fleeting_done = true
		_spawn_fleeting_forest_sighting(Vector3(-4.0, 0.0, 35.8), player.global_position)
	# Night 5 Elena (Pump 1): Full dramatic highway sighting!
	elif current_night == 5 and pump_id == 1 and not _elena_sighting_done and cur_dollars >= 10.5:
		_trigger_night5_live_sighting()


# =============================================================================
# VOICEMAIL & SEQUENTIAL NIGHT TRIGGERS
# =============================================================================

func _on_voicemail_interacted() -> void:
	if not is_running:
		return
	station.set_voicemail_blinking(false)
	AudioManager.play_sfx_3d("sfx_voicemail_beep", Vector3(-4.2, 1.18, -1.25), -5.5)
	var lines: Array = DialogueData.VOICEMAILS.get(current_night, [])
	_play_dialogue_sequence(lines, func():
		if not _voicemail_played:
			_voicemail_played = true
			_complete_task("vm")
			_on_voicemail_finished_first_time()
	)


func _on_voicemail_finished_first_time() -> void:
	match current_night:
		1:
			hud.show_toast("Grab a Snacks Crate from the Back Storage Room to restock Aisle 1!", 5.0)
		2:
			_spawn_carla_n2()
		3:
			hud.show_toast("Restock the empty Drinks & Motor Oil shelves from the Back Room!", 5.0)
		4:
			_spawn_sam_n4()
		5:
			hud.show_toast("Restock the empty Snacks shelf before traffic picks up.", 4.5)
		6:
			_spawn_caleb_n6()
		7:
			_trigger_night7_outdoor_emergency()


# =============================================================================
# CUSTOMER SPAWNERS & NIGHT EVENT SEQUENCES
# =============================================================================

func _spawn_brenda_n1() -> void:
	_spawn_vehicle_and_customer({
		"car_style": "sedan", "car_color": Color(0.56, 0.28, 0.34), "pump_id": 2,
		"cust": {
			"id": "n1_brenda", "name": "Brenda", "needs_gas": false, "pump_id": 2,
			"shirt_color": Color(0.68, 0.34, 0.44), "hat": "hair_long",
			"items": [{"name": "Large Black Coffee", "price": 1.99}, {"name": "Mint Gum", "price": 1.25}]
		}
	})


func _spawn_dale_n1() -> void:
	_spawn_vehicle_and_customer({
		"car_style": "pickup", "car_color": Color(0.24, 0.30, 0.36), "pump_id": 1,
		"cust": {
			"id": "n1_dale", "name": "Dale", "needs_gas": true, "pump_id": 1, "gas_dollars": 30.0,
			"shirt_color": Color(0.32, 0.28, 0.24), "hat": "cap", "flannel": false,
			"items": [{"name": "Red Smokes", "price": 8.50}, {"name": "Beef Jerky", "price": 4.75}]
		}
	})


func _spawn_hank_n1() -> void:
	_spawn_vehicle_and_customer({
		"car_style": "pickup", "car_color": Color(0.48, 0.16, 0.14), "pump_id": 2,
		"cust": {
			"id": "n1_hank", "name": "Hank", "drunk": true, "needs_gas": false, "pump_id": 2,
			"shirt_color": Color(0.7, 0.2, 0.2), "hat": "cap", "flannel": true,
			"items": [{"name": "Blue Tallboy Beer x2", "price": 7.50}]
		}
	})
	_spawn_mess("mop1", "mud", Vector3(-1.4, 0.0, 2.8), 1.9, true)


func _spawn_carla_n2() -> void:
	_spawn_vehicle_and_customer({
		"car_style": "sedan", "car_color": Color(0.58, 0.62, 0.68), "pump_id": 2,
		"cust": {
			"id": "n2_carla", "name": "Carla", "needs_gas": true, "pump_id": 2, "gas_dollars": 20.0,
			"shirt_color": Color(0.22, 0.56, 0.58), "pants_color": Color(0.20, 0.50, 0.52), "hat": "hair_long",
			"items": [{"name": "Green Energy Drink", "price": 3.50}]
		}
	})


func _spawn_gus_n2() -> void:
	_spawn_vehicle_and_customer({
		"car_style": "pickup", "car_color": Color(0.72, 0.52, 0.18), "pump_id": 1,
		"cust": {
			"id": "n2_gus", "name": "Gus", "needs_gas": true, "pump_id": 1, "gas_dollars": 35.0,
			"shirt_color": Color(0.24, 0.34, 0.44), "hat": "cap",
			"items": [{"name": "10W-30 Motor Oil", "price": 6.99}]
		}
	})


func _trigger_night2_outage_and_evidence() -> void:
	station.set_power_state(false)
	AudioManager.play_music("mus_blackout_stalk", 1.2)
	hud.trigger_panic_glitch(0.55)
	hud.show_toast("POWER OUT! Press [F] for Flashlight & go to the NW Generator Shed out back!", 6.5)
	_spawn_evidence("n2_antler_scrapes", Vector3(0.5, 0.65, -15.85))
	_spawn_mess("mop_blood2", "blood", Vector3(4.8, 0.0, 11.4), 2.0, false)


func _spawn_kyle_n2() -> void:
	_spawn_vehicle_and_customer({
		"car_style": "sedan", "car_color": Color(0.18, 0.38, 0.26), "pump_id": 1,
		"cust": {
			"id": "n2_kyle", "name": "Kyle", "needs_gas": false, "pump_id": 1,
			"shirt_color": Color(0.28, 0.26, 0.36), "hat": "beanie",
			"items": [{"name": "Corn Chips", "price": 3.25}, {"name": "Cold Soda", "price": 2.50}]
		}
	})


func _spawn_trevor_n3() -> void:
	_spawn_vehicle_and_customer({
		"car_style": "pickup", "car_color": Color(0.78, 0.78, 0.76), "pump_id": 2,
		"cust": {
			"id": "n3_trevor", "name": "Trevor", "needs_gas": true, "pump_id": 2, "gas_dollars": 25.0,
			"shirt_color": Color(0.26, 0.22, 0.18), "hat": "cap",
			"items": [{"name": "Energy Drink x2", "price": 6.50}]
		}
	})


func _spawn_marcus_n3() -> void:
	_spawn_vehicle_and_customer({
		"car_style": "damaged_pickup", "car_color": Color(0.20, 0.26, 0.38), "pump_id": 1,
		"cust": {
			"id": "n3_marcus", "name": "Marcus", "needs_gas": true, "pump_id": 1, "gas_dollars": 30.0,
			"shirt_color": Color(0.38, 0.42, 0.34), "hat": "none",
			"items": [{"name": "Cheap Smokes", "price": 6.50}]
		}
	})
	_spawn_mess("mop3", "mud", Vector3(-1.8, 0.0, 1.8), 1.8, true)


func _spawn_sam_n4() -> void:
	var npc := CustomerNPC.new()
	npc.setup({
		"id": "n4_sam", "name": "Sam", "needs_gas": false,
		"shirt_color": Color(0.26, 0.48, 0.30), "pants_color": Color(0.32, 0.28, 0.22), "hat": "beanie",
		"items": [{"name": "Bottled Water", "price": 2.25}, {"name": "AA Batteries", "price": 5.50}]
	})
	station.add_child(npc)
	npc.global_position = Vector3(4.0, 0.0, 24.0)
	npc.set_look_target(player)
	npc.talked_to.connect(_on_customer_talked_to)
	dynamic_nodes.append(npc)
	active_customer = npc
	npc.walk_along([Vector3(0.0, 0.0, 6.8), Vector3(0.0, 0.0, 3.8), Vector3(-2.55, 0.08, 0.4)], 3.1)
	npc.reached_destination.connect(func():
		hud.show_toast("A rattled hiker hurried inside. Press [E] to talk to Sam.", 4.5)
	, CONNECT_ONE_SHOT)


func _spawn_hank_n4() -> void:
	_spawn_vehicle_and_customer({
		"car_style": "pickup", "car_color": Color(0.48, 0.16, 0.14), "pump_id": 1,
		"cust": {
			"id": "n4_hank", "name": "Hank", "drunk": true, "needs_gas": false, "pump_id": 1,
			"shirt_color": Color(0.7, 0.2, 0.2), "hat": "cap", "flannel": true,
			"items": [{"name": "Blue Tallboy Beer x3", "price": 11.25}]
		}
	})


func _trigger_night4_hank_incident() -> void:
	get_tree().create_timer(1.8).timeout.connect(func():
		if not is_running or current_night != 4:
			return
		AudioManager.play_sfx_3d("sfx_door_bang", Vector3(0.5, 1.2, -16.8), 5.0, 0.85, 70.0)
		AudioManager.play_sfx_3d("sfx_stag_bugle", Vector3(0.5, 1.8, -19.0), 3.0, 0.92, 70.0)
		hud.trigger_panic_glitch(0.85)
		player.add_camera_shake(0.35)
		station.set_power_state(false)
		AudioManager.play_music("mus_blackout_stalk", 1.1)
		hud.show_toast("A VIOLENT CRASH HIT THE BACK DUMPSTER! Grab your flashlight & check out back!", 6.5)
		_spawn_evidence("n4_hanks_cap", Vector3(0.5, 0.02, -15.2))
		_spawn_mess("mop4", "blood", Vector3(-5.0, 0.0, -12.6), 2.0, false)
	)


func _spawn_miller_n5() -> void:
	_spawn_vehicle_and_customer({
		"car_style": "cruiser", "car_color": Color(0.14, 0.16, 0.22), "pump_id": 2,
		"cust": {
			"id": "n5_miller", "name": "Deputy Miller", "needs_gas": false, "pump_id": 2,
			"shirt_color": Color(0.42, 0.36, 0.24), "pants_color": Color(0.16, 0.14, 0.10), "hat": "cop",
			"items": [{"name": "Large Black Coffee", "price": 2.25}]
		}
	})


func _spawn_elena_n5() -> void:
	var veh := VehicleNPC.new()
	veh.setup("sedan", Color(0.64, 0.24, 0.22), null, station.get_tex("tex_license_plate"))
	veh.bind_fuel_pump(station.pump_1)
	station.add_child(veh)
	dynamic_nodes.append(veh)
	active_vehicle = veh
	veh.drive_in_to(Vector3(-4.8, 0.0, 17.5))
	veh.arrived_at_pump.connect(func():
		if not is_running or current_night != 5:
			return
		var npc := CustomerNPC.new()
		npc.setup({
			"id": "n5_elena", "name": "Elena", "needs_gas": true, "pump_id": 1, "gas_dollars": 25.0,
			"shirt_color": Color(0.68, 0.42, 0.26), "hat": "hair_long", "items": []
		}, station.get_tex("tex_flannel_red"))
		station.add_child(npc)
		npc.global_position = Vector3(-4.8, 0.0, 16.0)
		npc.set_look_target(player)
		npc.talked_to.connect(_on_customer_talked_to)
		dynamic_nodes.append(npc)
		active_customer = npc
		hud.show_toast("A car pulled up to Pump 1. Go outside and talk to Elena.", 5.0)
	)


func _trigger_night5_live_sighting() -> void:
	_elena_sighting_done = true
	boss.show_sighting_idle(Vector3(-1.5, 0.0, 35.8), player.global_position, 22.0)
	AudioManager.play_sfx_3d("sfx_stag_bugle", Vector3(-1.5, 2.0, 35.8), 3.0, 0.88, 75.0)
	hud.trigger_panic_glitch(0.8)
	station.pump_1.clear_request()
	player.set_held_item("none")

	var panic_lines: Array = DialogueData.CUSTOMERS["n5_elena"]["panic"]
	_play_dialogue_sequence(panic_lines, func():
		_complete_task("elena")
		boss.start_sighting_walk([Vector3(-1.5, 0.0, 35.8), Vector3(-18.0, 0.0, 39.0), Vector3(-30.0, 0.0, 42.0)], 3.8, func():
			boss.set_hidden_mode()
		)
		if is_instance_valid(active_customer):
			active_customer.queue_free()
			active_customer = null
		if is_instance_valid(active_vehicle):
			active_vehicle.drive_away()
			active_vehicle = null
		get_tree().create_timer(3.5).timeout.connect(func():
			if not is_running or current_night != 5:
				return
			AudioManager.play_sfx_3d("sfx_door_bang", Vector3(-5.2, 1.3, -11.5), 5.0, 0.9, 55.0)
			player.add_camera_shake(0.45)
			station.set_power_state(false)
			AudioManager.play_music("mus_blackout_stalk", 1.1)
			_spawn_evidence("n5_blood_window", Vector3(1.7, 2.0, -11.40))
			hud.show_toast("SOMETHING SLAMMED THE BACK DOOR! Check the Back Storage Window & reset the Generator Shed!", 6.5)
		)
	)


func _spawn_caleb_n6() -> void:
	var npc := CustomerNPC.new()
	npc.setup({
		"id": "n6_caleb", "name": "Old Man Caleb", "needs_gas": false,
		"shirt_color": Color(0.18, 0.18, 0.16), "pants_color": Color(0.12, 0.12, 0.11),
		"skin_color": Color(0.72, 0.70, 0.66), "hat": "none",
		"items": [{"name": "Wooden Strike Matches", "price": 1.50}]
	})
	station.add_child(npc)
	npc.global_position = Vector3(2.0, 0.0, 26.0)
	npc.set_look_target(player)
	npc.talked_to.connect(_on_customer_talked_to)
	dynamic_nodes.append(npc)
	active_customer = npc
	npc.walk_along([Vector3(0.0, 0.0, 7.2), Vector3(0.0, 0.0, 4.0), Vector3(-2.55, 0.08, 0.4)], 1.9)
	hud.show_toast("Someone is walking toward the store out of the fog...", 5.0)


func _trigger_night6_siege() -> void:
	if _night6_siege_started:
		return
	_night6_siege_started = true
	station.set_power_state(false)
	AudioManager.play_music("mus_night6_siege", 0.9)
	hud.trigger_panic_glitch(0.85)
	hud.show_toast("IT'S OUTSIDE THE PUMPS! LOCK THE FRONT DOOR DEADBOLT IMMEDIATELY!", 7.0)

	boss.start_sighting_walk([
		Vector3(-14.0, 0.0, 16.0),
		Vector3(5.8, 0.0, 8.2),
		Vector3(0.0, 0.0, 6.8)
	], 3.5, func():
		if not is_running or current_night != 6:
			return
		station.knock_over_trash_bin(true)
		AudioManager.play_sfx_3d("sfx_door_bang", Vector3(6.2, 0.5, 6.6), 4.5, 0.9, 55.0)
		AudioManager.play_sfx_3d("sfx_antler_scrape", Vector3(0.0, 1.8, 5.7), 4.5, 0.95, 55.0)
		player.add_camera_shake(0.55)
		hud.trigger_panic_glitch(0.9)
		if not station.front_door_locked:
			hud.show_toast("IT'S SCRAPING THE GLASS! LOCK THE DOOR NOW!", 4.0)
		else:
			hud.show_toast("The deadbolt held! It's peering straight through the glass...", 4.5)
		get_tree().create_timer(4.2).timeout.connect(func():
			if not is_running or current_night != 6:
				return
			_complete_task("lock6")
			AudioManager.play_sfx_3d("sfx_stag_bugle", Vector3(0.0, 2.0, 7.5), 3.0, 0.86, 65.0)
			boss.start_sighting_walk([Vector3(0.0, 0.0, 6.8), Vector3(-14.0, 0.0, 14.0), Vector3(-26.0, 0.0, 22.0)], 4.8, func():
				boss.set_hidden_mode()
				_night6_siege_done = true
				_spawn_evidence("n6_wire_antler", Vector3(0.0, 0.07, 6.8))
				hud.show_toast("It retreated into the fog. Unlock Roy's Weapon Lockbox under the counter & restore power!", 6.5)
			)
		)
	)


# --- NIGHT 7: FORCED OUTDOOR ARENA BOSS FIGHT ---

func _trigger_night7_outdoor_emergency() -> void:
	_night7_waiting_outdoor_valve = true
	AudioManager.play_sfx_3d("sfx_door_bang", Vector3(-4.8, 1.2, 14.5), 5.0, 0.78, 70.0)
	player.add_camera_shake(0.45)
	station.set_power_state(false)
	AudioManager.play_music("mus_blackout_stalk", 0.9)
	station.pump_1.set_emergency_alarm(true)
	hud.trigger_panic_glitch(0.75)
	hud.show_toast("PUMP 1 FUEL REGULATOR SMASHED! Run OUTSIDE and shut off Pump 1's Emergency Valve!", 7.5)


func _on_night7_emergency_valve_touched(_pump_id: int) -> void:
	if not _night7_waiting_outdoor_valve:
		return
	_night7_waiting_outdoor_valve = false
	_complete_task("valve7")
	_begin_night7_boss_fight()


func _begin_night7_boss_fight() -> void:
	_boss_fight_active = true
	station.set_front_shutter_closed(true, true)
	station.set_power_state(true)
	station.pump_1.enable_boss_trap(true)
	station.pump_2.enable_boss_trap(true)
	station.ammo_crate_outdoor.visible = true

	AudioManager.play_music("mus_boss_old_rack", 0.6)
	hud.trigger_panic_glitch(0.95)
	player.add_camera_shake(0.60)
	hud.show_boss_bar(true, boss.max_hp, boss.max_hp, 1)
	boss.start_boss_fight(player, Vector3(0.0, 0.0, 26.5))
	hud.show_toast("THE STORE SHUTTER SLAMMED SHUT! Fight Old Rack outside — Spill Gas at Pumps + Ignite with Flare [2]!", 7.5)


# =============================================================================
# VEHICLE + CUSTOMER HELPER & INTERACTION HANDLERS
# =============================================================================

func _spawn_vehicle_and_customer(spec: Dictionary) -> void:
	var pump_id: int = spec.get("pump_id", 1)
	var car_pos := Vector3(-4.8 if pump_id == 1 else 4.8, 0.0, 17.5)

	var veh := VehicleNPC.new()
	veh.setup(spec["car_style"], spec["car_color"], station.get_tex("tex_deer_hide"), station.get_tex("tex_license_plate"))
	veh.bind_fuel_pump(station.pump_1 if pump_id == 1 else station.pump_2)
	station.add_child(veh)
	dynamic_nodes.append(veh)
	active_vehicle = veh
	veh.drive_in_to(car_pos)

	veh.arrived_at_pump.connect(func():
		if not is_running:
			return
		var cspec: Dictionary = spec["cust"]
		var npc := CustomerNPC.new()
		npc.setup(cspec, station.get_tex("tex_flannel_red"))
		station.add_child(npc)
		npc.global_position = car_pos + Vector3(0, 0, -2.0)
		npc.set_look_target(player)
		npc.talked_to.connect(_on_customer_talked_to)
		dynamic_nodes.append(npc)
		active_customer = npc
		npc.walk_along([Vector3(0.0, 0.0, 7.2), Vector3(0.0, 0.08, 4.0), Vector3(-2.55, 0.08, 0.4)], 2.65)
		npc.reached_destination.connect(func():
			hud.show_toast("%s is at the counter. Press [E] to talk." % npc.display_name, 4.0)
		, CONNECT_ONE_SHOT)
	)


func _on_customer_talked_to(cust: CustomerNPC) -> void:
	if not is_running or cust != active_customer:
		return
	var cdata: Dictionary = DialogueData.CUSTOMERS.get(cust.customer_id, {})
	if cdata.is_empty():
		return

	if cust.dialogue_stage == 0:
		cust.dialogue_stage = 1
		var intro_lines: Array = cdata.get("intro", [])
		_play_dialogue_sequence(intro_lines, func():
			if cust.needs_gas and not cust.gas_completed:
				var p := station.pump_1 if cust.gas_pump_id == 1 else station.pump_2
				p.start_request(cust.gas_dollars)
				hud.show_toast("Go outside to Pump %d, grab the nozzle [E], and fill the car's glowing FUEL TANK!" % cust.gas_pump_id, 5.5)
			else:
				hud.show_toast("Use the Cash Register [E] on the right side of the counter to ring up %s." % cust.display_name, 5.0)
		)
	elif cust.dialogue_stage == 2:
		_trigger_customer_lore_and_exit(cust)


func _on_fueling_completed(pump_id: int, _dollars: float, _gallons: float) -> void:
	if not is_running or active_customer == null:
		return
	if active_customer.needs_gas and active_customer.gas_pump_id == pump_id:
		active_customer.gas_completed = true
		hud.show_toast("Fueling complete! Ring up %s at the Cash Register inside." % active_customer.display_name, 5.0)


func _on_register_interacted() -> void:
	if not is_running:
		return
	if active_customer == null:
		hud.show_toast("No customer waiting at the register.", 2.5)
		return
	if active_customer.dialogue_stage == 0:
		hud.show_toast("Talk to %s first [E] to hear what they need." % active_customer.display_name, 3.2)
		return
	if active_customer.needs_gas and not active_customer.gas_completed:
		hud.show_toast("Pump $%.0f at Pump %d before ringing up %s!" % [active_customer.gas_dollars, active_customer.gas_pump_id, active_customer.display_name], 4.0)
		return
	if active_customer.paid_at_register:
		hud.show_toast("%s already paid." % active_customer.display_name, 2.5)
		return

	var items: Array = []
	if active_customer.needs_gas:
		items.append({"name": "Gas Pump #%d" % active_customer.gas_pump_id, "price": active_customer.gas_dollars})
	for it in active_customer.basket_items:
		items.append(it)
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.open_register(active_customer.display_name, items, active_customer.get_total_due())


func _on_register_checkout_confirmed() -> void:
	hud.close_register()
	AudioManager.play_sfx("sfx_register_beep", -2.0)
	get_tree().create_timer(0.18).timeout.connect(func(): AudioManager.play_sfx("sfx_register_cash", -1.5))
	if active_customer == null:
		_restore_fps_controls()
		return
	active_customer.paid_at_register = true
	active_customer.dialogue_stage = 2
	SaveManager.stats["customers_served"] += 1
	_trigger_customer_lore_and_exit(active_customer)


func _trigger_customer_lore_and_exit(cust: CustomerNPC) -> void:
	var cdata: Dictionary = DialogueData.CUSTOMERS.get(cust.customer_id, {})
	var choices: Array = cdata.get("choices_after_service", [])
	if choices.size() > 0:
		player.controls_enabled = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_dlg_choices = choices
		_dlg_choice_cb = func(_idx: int):
			var lore: Array = cdata.get("lore", [])
			_play_dialogue_sequence(lore, func(): _dismiss_customer(cust))
		hud.show_dialogue_choices("YOU", "Say something to %s:" % cust.display_name, choices)
	else:
		var lore: Array = cdata.get("lore", [])
		_play_dialogue_sequence(lore, func(): _dismiss_customer(cust))


func _dismiss_customer(cust: CustomerNPC) -> void:
	var cid := cust.customer_id
	cust.dialogue_stage = 3
	cust.set_interact_enabled(false)

	var exit_pts: Array[Vector3] = [Vector3(0.0, 0.08, 4.2), Vector3(0.0, 0.0, 8.2)]
	if cid == "n6_caleb" or cid == "n4_sam":
		exit_pts.append(Vector3(3.0, 0.0, 26.0))
	else:
		exit_pts.append(Vector3(-4.8 if cust.gas_pump_id == 1 else 4.8, 0.0, 15.5))

	var veh_ref := active_vehicle
	cust.walk_along(exit_pts, 2.7)
	cust.reached_destination.connect(func():
		if is_instance_valid(cust):
			cust.queue_free()
		if active_customer == cust:
			active_customer = null
		if is_instance_valid(veh_ref):
			if cid == "n4_hank":
				veh_ref.departed.connect(func():
					if is_running and current_night == 4:
						_trigger_night4_hank_incident()
				, CONNECT_ONE_SHOT)
			veh_ref.drive_away()
			if active_vehicle == veh_ref:
				active_vehicle = null
	, CONNECT_ONE_SHOT)

	# Creative, non-filler event chaining across all 7 nights!
	match cid:
		"n1_brenda":
			_complete_task("brenda")
			get_tree().create_timer(3.6).timeout.connect(func():
				if is_running and current_night == 1: _spawn_dale_n1()
			)
		"n1_dale":
			_complete_task("dale")
			get_tree().create_timer(3.2).timeout.connect(func():
				if is_running and current_night == 1: _spawn_hank_n1()
			)
		"n1_hank":
			_complete_task("hank1")
			hud.show_toast("Hank tracked thick mud inside! Grab the Mop from the Back Room!", 5.0)
		"n2_carla":
			_complete_task("carla")
			get_tree().create_timer(3.2).timeout.connect(func():
				if is_running and current_night == 2: _spawn_gus_n2()
			)
		"n2_gus":
			_complete_task("gus")
			get_tree().create_timer(3.4).timeout.connect(func():
				if is_running and current_night == 2: _trigger_night2_outage_and_evidence()
			)
		"n2_kyle":
			_complete_task("kyle")
			get_tree().create_timer(2.8).timeout.connect(func():
				if is_running and current_night == 2:
					_arm_cctv_anomaly(2, "cctv2", "n2_dumpster", "CCTV MOTION SPIKE! Open the Security Monitor & scan all 4 cameras!")
			)
		"n3_trevor":
			_complete_task("trevor")
			get_tree().create_timer(3.2).timeout.connect(func():
				if is_running and current_night == 3: _spawn_marcus_n3()
			)
		"n3_marcus":
			_complete_task("marcus")
			hud.show_toast("Mop up the dark smear Marcus tracked inside.", 4.5)
		"n4_sam":
			_complete_task("sam")
			get_tree().create_timer(4.0).timeout.connect(func():
				if is_running and current_night == 4: _spawn_hank_n4()
			)
		"n4_hank":
			_complete_task("hank4")
		"n5_miller":
			_complete_task("miller")
			get_tree().create_timer(3.0).timeout.connect(func():
				if is_running and current_night == 5: _spawn_elena_n5()
			)
		"n6_caleb":
			_complete_task("caleb")
			get_tree().create_timer(3.5).timeout.connect(func():
				if is_running and current_night == 6: _trigger_night6_siege()
			)


# =============================================================================
# CHORES, EVIDENCE, CCTV, BREAKER & LOCKBOX HANDLERS
# =============================================================================

func _spawn_mess(task_id: String, mess_type: String, pos: Vector3, sz: float, is_indoors: bool) -> void:
	var m := MessDecal.new()
	m.position = pos
	var tname := "tex_stain_mud"
	if mess_type == "soda": tname = "tex_stain_soda"
	elif mess_type == "blood": tname = "tex_stain_blood_hoof"
	m.setup(task_id, mess_type, station.get_tex(tname), sz, 0.098 if is_indoors else 0.028)
	m.cleaned.connect(func(mid: String):
		_complete_task(mid)
		hud.show_toast("Cleaned up!", 2.5)
		if current_night == 1 and mid == "mop1":
			_arm_cctv_anomaly(3, "cctv1", "n1_eyes", "CCTV MOTION ALERT! Check the 4-Cam Security Monitor behind the counter!")
		elif current_night == 3 and mid == "mop3":
			AudioManager.play_music("mus_dread_late_nights", 2.0)
			_arm_cctv_anomaly(2, "cctv3", "n3_trophy", "CCTV MOTION ALERT! Scan all 4 cameras on the Security Monitor!")
	)
	station.add_child(m)
	dynamic_nodes.append(m)


func _spawn_evidence(ev_id: String, pos: Vector3) -> void:
	var ev := EvidenceProp.new()
	ev.position = pos
	ev.setup(ev_id, station.get_tex("tex_antler_bone"), station.get_tex("tex_flannel_red"))
	ev.inspected.connect(_on_evidence_inspected)
	station.add_child(ev)
	dynamic_nodes.append(ev)


func _on_evidence_inspected(ev_id: String) -> void:
	var info: Dictionary = DialogueData.EVIDENCE.get(ev_id, {})
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.open_evidence(info.get("title", "EVIDENCE"), info.get("body", ""))
	if ev_id == "n2_antler_scrapes":
		_complete_task("ev_n2")
	elif ev_id == "n3_trophy_pile":
		_complete_task("ev_n3")
		if not _night3_trophy_blackout_done and station.power_is_on:
			_night3_trophy_blackout_done = true
			station.set_power_state(false)
			AudioManager.play_music("mus_blackout_stalk", 1.2)
			hud.trigger_panic_glitch(0.75)
			hud.show_toast("THE LIGHTS CUT OUT! Head to the NW Generator Shed to flip the breaker!", 6.0)
	elif ev_id == "n4_hanks_cap":
		_complete_task("ev_n4")
	elif ev_id == "n5_blood_window":
		_complete_task("ev_n5")
	elif ev_id == "n6_wire_antler":
		_complete_task("ev_n6")


func _on_evidence_closed() -> void:
	_restore_fps_controls()
	_check_night_complete()


func _on_shelf_restocked(_slot_id: String, stock_type: String) -> void:
	_complete_task("stock_" + stock_type)
	hud.show_toast("%s shelf restocked!" % stock_type.capitalize(), 2.6)

	if current_night == 1 and stock_type == "snacks" and active_customer == null:
		get_tree().create_timer(2.4).timeout.connect(func():
			if is_running and current_night == 1 and not _is_task_done("brenda"): _spawn_brenda_n1()
		)
	elif current_night == 3 and _is_task_done("stock_drinks") and _is_task_done("stock_oil") and active_customer == null:
		get_tree().create_timer(2.4).timeout.connect(func():
			if is_running and current_night == 3 and not _is_task_done("trevor"): _spawn_trevor_n3()
		)
	elif current_night == 5 and stock_type == "snacks" and active_customer == null:
		get_tree().create_timer(2.4).timeout.connect(func():
			if is_running and current_night == 5 and not _is_task_done("miller"): _spawn_miller_n5()
		)


func _on_power_restored() -> void:
	station.set_power_state(true)
	if not _boss_fight_active:
		AudioManager.play_music("mus_ambient_night_calm" if current_night <= 2 else "mus_dread_late_nights", 2.0)
	hud.show_toast("Generator & Station Power Restored!", 3.2)
	match current_night:
		2:
			_complete_task("power2")
			AudioManager.play_sfx_3d("sfx_antler_scrape", Vector3(2.0, 1.5, -21.0), 0.0, 0.9, 50.0)
			if active_customer == null:
				get_tree().create_timer(3.2).timeout.connect(func():
					if is_running and current_night == 2: _spawn_kyle_n2()
				)
		3:
			_complete_task("power3")
		4:
			_complete_task("power4")
			if not _n4_shed_fleeting_done:
				_n4_shed_fleeting_done = true
				# Fleeting silhouette at the West treeline right as you restore the generator!
				_spawn_fleeting_forest_sighting(Vector3(-23.5, 0.0, -5.0), player.global_position)
			_arm_cctv_anomaly(3, "cctv4", "n4_mile44", "STATIC SPIKE ON CCTV! Scan all 4 cameras inside the store!")
		5:
			_complete_task("power5")
		6:
			_complete_task("power6")


func _on_cctv_interacted() -> void:
	if not is_running:
		return
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_cctv_scan_timer = 0.0
	station.set_cctv_active_camera(0)
	hud.open_cctv(0)
	_update_cctv_status_text(0)


func _on_cctv_camera_changed(cam_idx: int) -> void:
	_cctv_scan_timer = 0.0
	station.set_cctv_active_camera(cam_idx)
	_update_cctv_status_text(cam_idx)


func _update_cctv_status_text(cam_idx: int) -> void:
	if not _cctv_anomaly_active:
		hud.set_cctv_anomaly_status("SIGNAL NOMINAL — CYCLE CAMERAS [1-4]", false)
	elif cam_idx == _cctv_anomaly_cam:
		hud.set_cctv_anomaly_status("▲ ANOMALY DETECTED ON THIS FEED — HOLD CAMERA TO LOCK SIGNAL...", true)
	else:
		hud.set_cctv_anomaly_status("NO MOVEMENT HERE — CHECK OTHER CAMERAS [1-4]", false)


func _on_cctv_closed() -> void:
	_cctv_scan_timer = 0.0
	station.set_cctv_active_camera(-1)
	_restore_fps_controls()
	_check_night_complete()


func _on_front_door_lock_toggled(is_locked: bool) -> void:
	if current_night == 6 and is_locked and _night6_siege_started:
		_complete_task("lock6")
		hud.show_toast("Front doors bolted! Stay back from the glass!", 3.5)


func _on_lockbox_interacted() -> void:
	if not is_running:
		return
	if current_night < 6:
		hud.show_toast("Roy's steel lockbox. Padlocked shut — sticky note says 'BEARS ONLY'.", 4.0)
		return
	if not station.lockbox_taken:
		station.lockbox_taken = true
		player.unlock_boss_weapons()
		AudioManager.play_sfx("sfx_shotgun_reload", 0.0)
		_complete_task("lockbox6")
		hud.show_toast("Equipped Roy's 5-Shot 12-Gauge Shotgun [1] & Marine Flare Gun [2]!", 5.5)


func _on_ammo_crate_interacted() -> void:
	if current_night == 7:
		if _ammo_crate_cooldown > 0.0:
			hud.show_toast("Ammo crate resupplying — wait %.0fs!" % _ammo_crate_cooldown, 2.2)
			return
		_ammo_crate_cooldown = 14.0
		player.refill_ammo()
		hud.show_toast("Grabbed +12 12-Gauge Shells & +3 Flares!", 3.2)


# =============================================================================
# NIGHT 7 BALANCED TACTICAL BOSS COMBAT
# =============================================================================

func _on_shotgun_fired(origin: Vector3, direction: Vector3, focused: bool) -> void:
	if not _boss_fight_active or boss.state == OldRackBoss.State.DEAD or boss.state == OldRackBoss.State.COMBAT_SHADOW_VANISH:
		return
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var spread := 0.026 if focused else 0.068
	var total_dmg := 0.0
	var pellets_hit := 0

	for _p in range(8):
		var jitter := Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))
		var ray_dir := (direction + jitter).normalized()
		var q := PhysicsRayQueryParameters3D.create(origin, origin + ray_dir * 44.0)
		q.collision_mask = 1 | 8
		var hit: Dictionary = space.intersect_ray(q)
		if hit and hit.get("collider") == boss:
			var d := origin.distance_to(hit["position"])
			var falloff := clampf(1.20 - d / 32.0, 0.32, 1.0)
			var headshot := 1.38 if hit["position"].y > boss.global_position.y + 1.95 else 1.0
			total_dmg += 5.0 * falloff * headshot
			pellets_hit += 1

	if pellets_hit > 0:
		boss.apply_damage(total_dmg, 0.0, 0.0)
		hud.trigger_panic_glitch(0.14)


func _on_flare_fired(origin: Vector3, direction: Vector3) -> void:
	var flare := Node3D.new()
	var mesh := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.11; sp.height = 0.22
	mesh.mesh = sp
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.25, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.22, 0.08)
	mat.emission_energy_multiplier = 6.0
	mesh.material_override = mat
	flare.add_child(mesh)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.26, 0.1)
	light.light_energy = 7.5
	light.omni_range = 16.0
	flare.add_child(light)

	station.add_child(flare)
	flare.global_position = origin
	active_flares.append({
		"node": flare,
		"vel": direction.normalized() * 26.0 + Vector3(0, 1.8, 0),
		"life": 4.0,
		"landed": false
	})


func _process(delta: float) -> void:
	if not is_running:
		return

	# Auto-open double sliding glass doors right as customers pass through
	if is_instance_valid(active_customer) and not station.front_door_open and not station.front_door_locked and not station.front_shutter_closed:
		var cz := active_customer.global_position.z
		if cz > 4.4 and cz < 7.2 and absf(active_customer.global_position.x) < 2.0:
			station.toggle_front_door(true)

	if _ammo_crate_cooldown > 0.0:
		_ammo_crate_cooldown = maxf(0.0, _ammo_crate_cooldown - delta)

	# Live CCTV Anomaly Lock-On Timer (AND instant proximity vanish if player physically walks up!)
	if _cctv_anomaly_active:
		if hud.cctv_panel.visible and hud.current_cctv_idx == _cctv_anomaly_cam:
			_cctv_scan_timer += delta
			var pct := clampi(int((_cctv_scan_timer / _cctv_scan_duration) * 100.0), 0, 100)
			hud.set_cctv_anomaly_status("▲ ANOMALY DETECTED — LOCKING SIGNAL... %d%%" % pct, true)
			if _cctv_scan_timer >= _cctv_scan_duration:
				_resolve_cctv_anomaly()
		elif _cctv_anomaly_has_entity and player.global_position.distance_to(_cctv_anomaly_world_pos) < 14.5:
			hud.trigger_panic_glitch(0.75)
			_resolve_cctv_anomaly()

	# Fleeting Forest Sightings: VANISHES INSTANTLY if player walks closer (or after timeout)!
	if _fleeting_active:
		_fleeting_timer -= delta
		var p_dist := player.global_position.distance_to(_fleeting_pos)
		if p_dist < _fleeting_vanish_dist:
			_vanish_fleeting_sighting(true)
		elif _fleeting_timer <= 0.0:
			_vanish_fleeting_sighting(false)

	# Auto-advance dialogue after voice finishes
	if _dlg_auto_timer > 0.0 and hud.is_dialogue_visible() and not hud.is_dialogue_choices_visible():
		_dlg_auto_timer -= delta
		if _dlg_auto_timer <= 0.0 and not AudioManager.is_voice_playing():
			_advance_dialogue()

	# Simulate active flares WITH REAL SOLID WALL/FLOOR/PUMP COLLISION RAYCAST!
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var i := active_flares.size() - 1
	while i >= 0:
		var f: Dictionary = active_flares[i]
		var node: Node3D = f["node"]
		f["life"] -= delta
		if not is_instance_valid(node) or f["life"] <= 0.0:
			if is_instance_valid(node):
				node.queue_free()
			active_flares.remove_at(i)
			i -= 1
			continue

		if not f["landed"]:
			var prev_pos := node.global_position
			var vel: Vector3 = f["vel"]
			vel.y -= 9.8 * delta
			f["vel"] = vel
			var next_pos := prev_pos + vel * delta

			var wall_q := PhysicsRayQueryParameters3D.create(prev_pos, next_pos)
			wall_q.collision_mask = 1
			var wall_hit: Dictionary = space.intersect_ray(wall_q)
			if not wall_hit.is_empty():
				var hit_pos: Vector3 = wall_hit["position"]
				var hit_norm: Vector3 = wall_hit["normal"]
				node.global_position = hit_pos + hit_norm * 0.12
				for pump in [station.pump_1, station.pump_2]:
					if pump.fuel_puddle_active and node.global_position.distance_to(pump.get_puddle_world_pos()) < 3.4:
						pump.ignite_puddle()
						node.queue_free()
						active_flares.remove_at(i)
						i -= 1
						break
				if i >= 0 and i < active_flares.size() and active_flares[i]["node"] == node:
					f["landed"] = true
					f["vel"] = Vector3.ZERO
					AudioManager.play_sfx_3d("sfx_gas_nozzle_click", node.global_position, -4.0, 1.4, 24.0)
				i -= 1
				continue

			node.global_position = next_pos

			if _boss_fight_active and boss.state != OldRackBoss.State.DEAD and boss.state != OldRackBoss.State.COMBAT_SHADOW_VANISH:
				var boss_center := boss.global_position + Vector3(0, 1.4, 0)
				if node.global_position.distance_to(boss_center) < 1.50:
					boss.apply_damage(42.0, 1.0 if boss.phase < 3 else 0.55, 6.5)
					hud.show_toast("DIRECT FLARE HIT! Old Rack is burning!", 2.8)
					node.queue_free()
					active_flares.remove_at(i)
					i -= 1
					continue

			for pump in [station.pump_1, station.pump_2]:
				if pump.fuel_puddle_active and node.global_position.distance_to(pump.get_puddle_world_pos()) < 3.4 and node.global_position.y < 1.5:
					pump.ignite_puddle()
					node.queue_free()
					active_flares.remove_at(i)
					i -= 1
					continue

			if node.global_position.y <= 0.14:
				node.global_position.y = 0.14
				f["landed"] = true
		i -= 1


func _on_fuel_puddle_ignited(puddle_pos: Vector3) -> void:
	player.add_camera_shake(0.65)
	hud.trigger_panic_glitch(0.55)
	if _boss_fight_active and boss.state != OldRackBoss.State.DEAD:
		var d := boss.global_position.distance_to(puddle_pos)
		if d < 8.0:
			boss.apply_damage(165.0, 2.5, 8.0)
			hud.show_toast("GASOLINE FIREBALL DIRECT HIT! MASSIVE DAMAGE & STUN!", 4.5)
		else:
			hud.show_toast("Gasoline puddle ignited! Lure Old Rack closer next time!", 3.5)


func _on_boss_hp_changed(cur: float, mx: float, phase: int) -> void:
	hud.show_boss_bar(_boss_fight_active and cur > 0.0, cur, mx, phase)


func _on_boss_ambush() -> void:
	hud.trigger_panic_glitch(0.70)
	player.add_camera_shake(0.32)
	hud.show_toast("IT VANISHED INTO THE FOG — WATCH YOUR FLANK!", 2.8)


func _on_boss_phase_changed(new_phase: int) -> void:
	if new_phase == 2:
		station.set_power_state(false)
		station.breaker_box.set_boss_floodlight_mode(true)
		hud.trigger_panic_glitch(0.92)
		player.add_camera_shake(0.55)
		hud.show_toast("PHASE II: PITCH BLACKOUT! Watch for fog ambushes & hit the NW Generator Floodlights!", 7.5)
	elif new_phase == 3:
		hud.trigger_panic_glitch(0.95)
		player.add_camera_shake(0.55)
		hud.show_toast("PHASE III: BERSERK! Double-chain charges & crimson eyes — DODGE AND FINISH IT!", 6.5)


func _on_floodlight_override() -> void:
	station.set_power_state(true)
	station.trigger_floodlight_flash()
	boss.apply_floodlight_daze(4.5)
	hud.show_toast("FLOODLIGHTS BLASTED! Old Rack is BLINDED (1.65x DAMAGE)!", 4.8)


func _on_boss_defeated() -> void:
	_boss_fight_active = false
	_complete_task("boss")
	hud.show_boss_bar(false)
	AudioManager.play_music("mus_dawn_victory", 2.4)
	station.set_dawn_lighting(true)
	station.set_power_state(true)
	station.set_front_shutter_closed(false, false)
	hud.update_clock_and_night(7, "06:00 AM")
	station.set_clock_text("06:00 AM")
	hud.show_toast("OLD RACK IS DOWN... DAWN IS BREAKING OVER MILE 44!", 5.5)
	SaveManager.mark_game_completed()
	get_tree().create_timer(4.6).timeout.connect(func():
		if is_running:
			is_running = false
			game_victory.emit()
	)


# =============================================================================
# DIALOGUE ENGINE & SEQUENTIAL TASK TRACKING
# =============================================================================

func _play_dialogue_sequence(lines: Array, on_done: Callable) -> void:
	if lines.is_empty():
		if on_done.is_valid():
			on_done.call()
		return
	_dlg_queue = []
	for l in lines:
		_dlg_queue.append(l)
	_dlg_index = 0
	_dlg_done_cb = on_done
	_show_current_dialogue_line()


func _show_current_dialogue_line() -> void:
	if _dlg_index >= _dlg_queue.size():
		hud.hide_dialogue()
		AudioManager.stop_voice()
		var cb := _dlg_done_cb
		_dlg_done_cb = Callable()
		if cb.is_valid():
			cb.call()
		return

	var line: Dictionary = _dlg_queue[_dlg_index]
	var speaker: String = line.get("speaker", "")
	var text: String = line.get("text", "")
	var voice_id: String = line.get("id", "")
	hud.show_dialogue_line(speaker, text)
	var vlen := AudioManager.play_voice(voice_id)
	_dlg_auto_timer = (vlen + 0.6) if vlen > 0.5 else float(line.get("duration", 5.5))


func _advance_dialogue() -> void:
	if not hud.is_dialogue_visible() or hud.is_dialogue_choices_visible():
		return
	AudioManager.stop_voice()
	_dlg_index += 1
	_show_current_dialogue_line()


func _on_dialogue_choice_selected(idx: int) -> void:
	hud.hide_dialogue()
	_restore_fps_controls()
	var cb := _dlg_choice_cb
	_dlg_choice_cb = Callable()
	if cb.is_valid():
		cb.call(idx)


func _restore_fps_controls() -> void:
	player.controls_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _complete_task(task_id: String) -> void:
	var changed := false
	for t in tasks:
		if t["id"] == task_id and not t["done"]:
			t["done"] = true
			changed = true
	if changed:
		_refresh_hud_tasks()
		_check_night_complete()


func _is_task_done(task_id: String) -> bool:
	for t in tasks:
		if t["id"] == task_id:
			return bool(t["done"])
	return false


func _refresh_hud_tasks() -> void:
	hud.update_checklist(tasks)
	var done_cnt := 0
	for t in tasks:
		if t["done"]:
			done_cnt += 1
	var ratio := float(done_cnt) / maxf(1.0, float(tasks.size()))
	var clocks := ["11:00 PM", "12:15 AM", "01:30 AM", "02:45 AM", "04:00 AM", "05:15 AM", "06:00 AM"]
	var idx := clampi(int(round(ratio * float(clocks.size() - 1))), 0, clocks.size() - 1)
	var clk: String = clocks[idx]
	hud.update_clock_and_night(current_night, clk)
	station.set_clock_text(clk)


func _check_night_complete() -> void:
	if not is_running or current_night == 7 or _shift_finish_triggered:
		return
	if hud.cctv_panel.visible or hud.evidence_panel.visible or hud.register_panel.visible:
		return
	for t in tasks:
		if not t["done"]:
			return

	_shift_finish_triggered = true
	SaveManager.unlock_night(current_night + 1)
	AudioManager.play_sfx("sfx_shift_complete", -2.0)

	if current_night == 1:
		AudioManager.play_sfx_3d("sfx_stag_bugle", Vector3(0, 2, 46), -10.0, 0.9, 85.0)

	var recaps := {
		1: "First shift survived. Dale swore something unnatural was stalking Route 9—and just before dawn, CAM 04 caught two pale eyes blinking deep inside the Mile 44 pine treeline.",
		2: "After the generator tripped, something gouged deep parallel slashes into your steel dumpster and left bloody cloven hoofprints near Pump 2 before slipping behind the shed.",
		3: "Twice while pumping gas in the fog, something tall watched from the edge of the pines—only to vanish the instant you moved closer. Marcus barely escaped with gray fur across his smashed grille.",
		4: "Hank roared off down Route 9 swearing he'd shoot the big buck—minutes later his torn cap landed behind your dumpster. On CAM 04, Old Rack stared dead into the security lens before vanishing.",
		5: "Deputy Miller warned that Route 9 isn't safe after dark. You saw Old Rack step out across Highway 9 while pumping Elena's gas—and when the back door shook, blood was smeared across your storage window.",
		6: "Old Rack tested your glass tonight—barbed wire scraping right across the storefront inches from your face. You have Roy's 5-shot 12-gauge shotgun and marine flare gun now. Tomorrow is Sunday. Your final shift."
	}

	get_tree().create_timer(2.4).timeout.connect(func():
		if is_running:
			is_running = false
			night_completed.emit(current_night, recaps.get(current_night, "Shift complete."))
	)
