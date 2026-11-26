class_name GasPump
extends Node3D

signal fueling_completed(pump_id: int, dollars: float, gallons: float)
signal fueling_ticked(pump_id: int, current_dollars: float, target_dollars: float)
signal fuel_puddle_spilled(puddle_pos: Vector3)
signal fuel_puddle_ignited(puddle_pos: Vector3)
signal emergency_valve_touched(pump_id: int)

var pump_id: int = 1
var is_request_active: bool = false
var target_dollars: float = 0.0
var current_dollars: float = 0.0
var nozzle_taken: bool = false
var price_per_gallon: float = 3.25

# Night 7 outdoor trigger + tactical gasoline trap
var emergency_alarm_active: bool = false
var boss_trap_enabled: bool = false
var fuel_puddle_active: bool = false
var fuel_puddle_cooldown: float = 0.0
var _puddle_mesh: MeshInstance3D = null
var _puddle_fire_light: OmniLight3D = null
var _alarm_light: OmniLight3D = null
var _puddle_pos_local := Vector3(0.0, 0.03, 2.35)

var _readout_front: Label3D
var _readout_back: Label3D
var _nozzle_mesh: Node3D
var _pump_audio: AudioStreamPlayer3D
var _interactable: Interactable
var _pumping_this_frame: bool = false
var _alarm_t: float = 0.0


func setup(id: int, tex_pump: Texture2D, tex_fuel: Texture2D, tex_metal: Texture2D) -> void:
	pump_id = id
	name = "GasPump_%d" % id

	# Concrete island pad with rounded-feel bevel & yellow curb trim
	add_child(_make_box(Vector3(1.9, 0.20, 1.25), Vector3(0, 0.10, 0), _mat_color(Color(0.46, 0.45, 0.42), tex_metal, 0.88)))
	add_child(_make_box(Vector3(1.94, 0.06, 1.29), Vector3(0, 0.19, 0), _mat_color(Color(0.84, 0.66, 0.14), null, 0.72)))

	# Protective yellow steel crash bollards at both ends of pump island
	for bx: float in [-0.82, 0.82]:
		var bol := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.075
		bc.bottom_radius = 0.08
		bc.height = 0.92
		bc.radial_segments = 8
		bol.mesh = bc
		bol.material_override = _mat_color(Color(0.86, 0.64, 0.12), null, 0.55)
		bol.position = Vector3(bx, 0.66, 0.0)
		add_child(bol)

	# Main retro pump steel housing (clean solid sides + top cap!)
	var shell_mat := _mat_color(Color(0.76, 0.74, 0.68), tex_metal, 0.55)
	add_child(_make_box(Vector3(0.86, 1.72, 0.58), Vector3(0, 1.06, 0), shell_mat))
	# Red retro overhanging cap
	add_child(_make_box(Vector3(0.96, 0.16, 0.68), Vector3(0, 1.98, 0), _mat_color(Color(0.68, 0.14, 0.12), null, 0.48)))
	# Dark pump number header plate above cap
	add_child(_make_box(Vector3(0.54, 0.24, 0.10), Vector3(0, 2.18, 0), _mat_color(Color(0.14, 0.14, 0.16), null, 0.5)))
	for dir_z: float in [1.0, -1.0]:
		var num_lbl := Label3D.new()
		num_lbl.text = "PUMP %d" % id
		num_lbl.font_size = 38
		num_lbl.pixel_size = 0.0038
		num_lbl.modulate = Color(1.0, 0.88, 0.36)
		num_lbl.outline_size = 6
		num_lbl.position = Vector3(0, 2.18, dir_z * 0.065)
		if dir_z < 0.0:
			num_lbl.rotation_degrees.y = 180.0
		add_child(num_lbl)

	# CRISP 1:1 UNDISTORTED QUAD FACEPLATES ON BOTH FRONT (+Z) AND BACK (-Z)!
	var face_mat := StandardMaterial3D.new()
	face_mat.albedo_texture = tex_pump
	face_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	face_mat.roughness = 0.55

	var q_front := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.82, 1.64)
	q_front.mesh = qm
	q_front.material_override = face_mat
	q_front.position = Vector3(0, 1.06, 0.302)
	add_child(q_front)

	var q_back := MeshInstance3D.new()
	q_back.mesh = qm
	q_back.material_override = face_mat
	q_back.position = Vector3(0, 1.06, -0.302)
	q_back.rotation_degrees.y = 180.0
	add_child(q_back)

	# Live glowing digital price readouts seated EXACTLY inside the dark LED window on BOTH faces!
	_readout_front = _make_readout_label(Vector3(0.0, 1.32, 0.315), 0.0, id)
	add_child(_readout_front)
	_readout_back = _make_readout_label(Vector3(0.0, 1.32, -0.315), 180.0, id)
	add_child(_readout_back)

	# Solid Jolt-safe physics collider (scale = 1)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.85, 2.1, 1.15)
	cs.shape = sh
	cs.position = Vector3(0, 1.05, 0)
	sb.add_child(cs)
	add_child(sb)

	# Nozzle holster boot, handle, trigger guard, spout & multi-segment curved hanging rubber fuel hose!
	var rubber_mat := _mat_color(Color(0.06, 0.06, 0.07), null, 0.85)
	var chrome_mat := _mat_color(Color(0.72, 0.74, 0.78), null, 0.28)
	# Recessed steel holster cradle on right face of pump
	add_child(_make_box(Vector3(0.08, 0.34, 0.22), Vector3(0.45, 1.24, 0.0), _mat_color(Color(0.18, 0.19, 0.21), null, 0.48)))
	# Top hose swivel coupling emerging cleanly from upper right side of pump
	var swivel := _make_cyl(0.036, 0.036, 0.10, Vector3(0.47, 1.74, -0.06), chrome_mat, 8)
	swivel.rotation_degrees.z = 90.0
	add_child(swivel)

	_nozzle_mesh = Node3D.new()
	_nozzle_mesh.position = Vector3(0.50, 1.24, 0.0)
	_nozzle_mesh.add_child(_make_box(Vector3(0.08, 0.24, 0.14), Vector3.ZERO, rubber_mat))
	_nozzle_mesh.add_child(_make_box(Vector3(0.04, 0.14, 0.04), Vector3(0.05, -0.02, 0.02), chrome_mat))
	var spout := _make_cyl(0.016, 0.018, 0.26, Vector3(0.02, 0.18, 0.02), chrome_mat, 8)
	spout.rotation_degrees.z = -18.0
	_nozzle_mesh.add_child(spout)
	add_child(_nozzle_mesh)

	# Multi-segment curved hanging rubber hose loop (swivel -> downward arc -> bottom U-loop -> nozzle base!)
	var h1 := _make_cyl(0.024, 0.024, 0.62, Vector3(0.55, 1.44, -0.10), rubber_mat, 8)
	h1.rotation_degrees.z = -12.0; h1.rotation_degrees.x = 7.0
	add_child(h1)
	var h2 := _make_cyl(0.024, 0.024, 0.62, Vector3(0.60, 0.88, -0.13), rubber_mat, 8)
	h2.rotation_degrees.z = 6.0
	add_child(h2)
	var h_bot := _make_cyl(0.024, 0.024, 0.22, Vector3(0.56, 0.58, -0.08), rubber_mat, 8)
	h_bot.rotation_degrees.x = 72.0; h_bot.rotation_degrees.z = 36.0
	add_child(h_bot)
	var h3 := _make_cyl(0.024, 0.024, 0.56, Vector3(0.52, 0.86, -0.02), rubber_mat, 8)
	h3.rotation_degrees.z = 8.0; h3.rotation_degrees.x = -8.0
	add_child(h3)

	# Colored 87 / 89 / 93 octane grade selector buttons on front & back faces!
	var grade_cols := [Color(0.84, 0.66, 0.14), Color(0.18, 0.44, 0.78), Color(0.76, 0.18, 0.14)]
	for gz: float in [0.312, -0.312]:
		for gi in range(3):
			add_child(_make_box(Vector3(0.15, 0.11, 0.024), Vector3(-0.20 + gi * 0.20, 0.86, gz), _mat_color(grade_cols[gi], null, 0.42)))

	# Audio player for fuel pumping loop
	_pump_audio = AudioStreamPlayer3D.new()
	_pump_audio.stream = AudioManager.load_wav("res://assets/audio/sfx/sfx_gas_pump_loop.wav", true)
	_pump_audio.volume_db = -2.0
	_pump_audio.max_distance = 18.0
	_pump_audio.position = Vector3(0, 1.2, 0)
	add_child(_pump_audio)

	# Night 7 Red Leak Alarm Beacon Light
	_alarm_light = OmniLight3D.new()
	_alarm_light.light_color = Color(1.0, 0.16, 0.08)
	_alarm_light.light_energy = 0.0
	_alarm_light.omni_range = 12.0
	_alarm_light.position = Vector3(0, 2.4, 0)
	add_child(_alarm_light)

	# Gasoline trap puddle (hidden until Night 7 valve is turned)
	_puddle_mesh = MeshInstance3D.new()
	var pq := PlaneMesh.new()
	pq.size = Vector2(4.8, 4.8)
	_puddle_mesh.mesh = pq
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = tex_fuel
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pmat.roughness = 0.16
	pmat.metallic = 0.38
	_puddle_mesh.material_override = pmat
	_puddle_mesh.position = _puddle_pos_local
	_puddle_mesh.visible = false
	add_child(_puddle_mesh)

	_puddle_fire_light = OmniLight3D.new()
	_puddle_fire_light.light_color = Color(1.0, 0.48, 0.12)
	_puddle_fire_light.light_energy = 0.0
	_puddle_fire_light.omni_range = 18.0
	_puddle_fire_light.position = _puddle_pos_local + Vector3(0, 1.4, 0)
	add_child(_puddle_fire_light)

	# Interaction volume
	_interactable = Interactable.new()
	_interactable.interaction_id = "pump_%d" % id
	_interactable.is_hold_action = true
	var ics := CollisionShape3D.new()
	var ish := BoxShape3D.new()
	ish.size = Vector3(3.0, 2.2, 3.2)
	ics.shape = ish
	ics.position = Vector3(0, 1.1, 0.4)
	_interactable.add_child(ics)
	_interactable.custom_prompt_callable = _get_prompt
	_interactable.interacted.connect(_on_tap)
	_interactable.held_tick.connect(_on_hold)
	add_child(_interactable)


func _make_readout_label(pos: Vector3, yaw: float, id: int) -> Label3D:
	var l := Label3D.new()
	l.text = "$ 00.00\nGAL 00.0"
	l.font_size = 34
	l.pixel_size = 0.0036
	l.modulate = Color(0.35, 1.0, 0.42)
	l.outline_size = 5
	l.position = pos
	l.rotation_degrees.y = yaw
	return l


func start_request(dollars: float) -> void:
	is_request_active = true
	target_dollars = dollars
	current_dollars = 0.0
	nozzle_taken = false
	_nozzle_mesh.visible = true
	_update_display()


func clear_request() -> void:
	is_request_active = false
	emergency_alarm_active = false
	target_dollars = 0.0
	current_dollars = 0.0
	nozzle_taken = false
	_nozzle_mesh.visible = true
	_alarm_light.light_energy = 0.0
	if _pump_audio.playing:
		_pump_audio.stop()
	_set_readout("READY\n$ 00.00", Color(0.35, 1.0, 0.42))


func set_emergency_alarm(active: bool) -> void:
	emergency_alarm_active = active
	if active:
		_set_readout("FUEL LEAK!\nSHUT OFF", Color(1.0, 0.22, 0.16))
		if not _pump_audio.playing:
			_pump_audio.play()
	else:
		_alarm_light.light_energy = 0.0
		if _pump_audio.playing:
			_pump_audio.stop()


func enable_boss_trap(active: bool) -> void:
	boss_trap_enabled = active
	emergency_alarm_active = false
	fuel_puddle_active = false
	fuel_puddle_cooldown = 0.0
	if _puddle_mesh:
		_puddle_mesh.visible = false
	if _alarm_light:
		_alarm_light.light_energy = 0.0
	if active:
		_set_readout("TRAP READY\nOPEN VALVE", Color(1.0, 0.42, 0.22))


func get_puddle_world_pos() -> Vector3:
	return to_global(_puddle_pos_local)


func ignite_puddle() -> bool:
	if not fuel_puddle_active:
		return false
	fuel_puddle_active = false
	fuel_puddle_cooldown = 12.0
	_puddle_mesh.visible = false
	AudioManager.play_sfx_3d("sfx_explosion_fuel", get_puddle_world_pos(), 5.0, randf_range(0.94, 1.06), 70.0)
	_puddle_fire_light.light_energy = 15.0
	var tw := create_tween()
	tw.tween_property(_puddle_fire_light, "light_energy", 0.0, 1.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	fuel_puddle_ignited.emit(get_puddle_world_pos())
	return true


func _process(delta: float) -> void:
	if fuel_puddle_cooldown > 0.0:
		fuel_puddle_cooldown = maxf(0.0, fuel_puddle_cooldown - delta)
	if emergency_alarm_active:
		_alarm_t += delta * 7.5
		_alarm_light.light_energy = 4.5 if sin(_alarm_t) > 0.0 else 0.4
	elif not _pumping_this_frame and _pump_audio and _pump_audio.playing:
		_pump_audio.stop()
	_pumping_this_frame = false


func _get_prompt(_player: Node) -> String:
	if emergency_alarm_active:
		return "[E] SHUT OFF PUMP %d EMERGENCY FUEL VALVE!" % pump_id
	if boss_trap_enabled:
		if fuel_puddle_active:
			return "Gasoline Spilled! Shoot puddle with Flare Gun [2]"
		if fuel_puddle_cooldown > 0.0:
			return "Pump %d Pressure Rebuilding (%.0fs)" % [pump_id, fuel_puddle_cooldown]
		return "[E] Open Fuel Valve (Spill Gas Trap)"
	if not is_request_active:
		return "Pump %d (No car waiting)" % pump_id
	if not nozzle_taken:
		return "[E] Grab Fuel Nozzle (Target: $%.0f)" % target_dollars
	if current_dollars < target_dollars:
		var pct := int((current_dollars / maxf(0.1, target_dollars)) * 100.0)
		return "[HOLD E / LMB] Pump at Car's Glowing FUEL TANK ($%.2f / $%.2f — %d%%)" % [current_dollars, target_dollars, pct]
	return "[E] Hang Up Nozzle (Done!)"


func _on_tap(player: Node) -> void:
	if emergency_alarm_active:
		set_emergency_alarm(false)
		AudioManager.play_sfx_3d("sfx_gas_nozzle_click", global_position, 2.0, 0.85)
		emergency_valve_touched.emit(pump_id)
		return

	if boss_trap_enabled:
		if not fuel_puddle_active and fuel_puddle_cooldown <= 0.0:
			fuel_puddle_active = true
			_puddle_mesh.visible = true
			AudioManager.play_sfx_3d("sfx_gas_nozzle_click", global_position, 2.0)
			fuel_puddle_spilled.emit(get_puddle_world_pos())
		return

	if not is_request_active:
		return

	if not nozzle_taken:
		nozzle_taken = true
		_nozzle_mesh.visible = false
		if player.has_method("set_held_item"):
			player.set_held_item("nozzle")
		AudioManager.play_sfx_3d("sfx_gas_nozzle_click", global_position, 0.0)
		_update_display()
	elif current_dollars >= target_dollars - 0.01:
		var gallons := target_dollars / price_per_gallon
		SaveManager.stats["gallons_pumped"] += gallons
		AudioManager.play_sfx_3d("sfx_gas_nozzle_click", global_position, 0.0, 1.1)
		if player.has_method("set_held_item"):
			player.set_held_item("none")
		clear_request()
		fueling_completed.emit(pump_id, target_dollars, gallons)


func pump_tick_external(player: Node, delta: float) -> void:
	_on_hold(player, delta)


func _on_hold(_player: Node, delta: float) -> void:
	if emergency_alarm_active or boss_trap_enabled or not is_request_active or not nozzle_taken:
		return
	if current_dollars >= target_dollars:
		return
	_pumping_this_frame = true
	if not _pump_audio.playing:
		_pump_audio.play()
	# Slower, suspenseful fill rate (~6-9s outside under the canopy!)
	current_dollars = minf(target_dollars, current_dollars + delta * 4.2)
	_update_display()
	fueling_ticked.emit(pump_id, current_dollars, target_dollars)
	if current_dollars >= target_dollars:
		_pump_audio.stop()
		AudioManager.play_sfx_3d("sfx_gas_nozzle_click", global_position, 1.0, 0.85)


func _update_display() -> void:
	var gal := current_dollars / price_per_gallon
	var col := Color(1.0, 0.92, 0.25) if (current_dollars >= target_dollars - 0.01) else Color(0.35, 1.0, 0.42)
	_set_readout("$%05.2f / $%.0f\nGAL %04.1f" % [current_dollars, target_dollars, gal], col)


func _set_readout(txt: String, col: Color) -> void:
	if _readout_front:
		_readout_front.text = txt
		_readout_front.modulate = col
	if _readout_back:
		_readout_back.text = txt
		_readout_back.modulate = col


func _make_box(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi


func _make_cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, segs: int = 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top; cm.bottom_radius = r_bot; cm.height = h; cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	return mi


func _mat_color(col: Color, tex: Texture2D, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if tex:
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = rough
	return m
