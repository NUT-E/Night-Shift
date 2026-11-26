class_name VehicleNPC
extends Node3D

signal arrived_at_pump
signal departed

var vehicle_style: String = "sedan" # "sedan", "pickup", "cruiser", "damaged_pickup"
var _is_cruiser: bool = false
var _red_light: OmniLight3D = null
var _blue_light: OmniLight3D = null
var _siren_t: float = 0.0
var _wheel_pivots: Array[Node3D] = []
var _is_moving: bool = false

# Clearly marked Fuel Tank Filler Cap (on pump-facing side z = -0.97!)
var linked_pump: GasPump = null
var _fuel_marker_root: Node3D = null
var _fuel_ring_mat: StandardMaterial3D = null
var _fuel_label: Label3D = null
var _fuel_light: OmniLight3D = null
var _fuel_inter: Interactable = null
var _fuel_pulse_t: float = 0.0


func setup(style: String, body_color: Color, tex_fur: Texture2D = null, tex_plate: Texture2D = null) -> void:
	vehicle_style = style
	_is_cruiser = (style == "cruiser")

	var ch_mat := _mat(body_color, 0.42, 0.28)
	var trim_mat := _mat(Color(0.14, 0.14, 0.16), 0.72, 0.15)
	var chrome_mat := _mat(Color(0.72, 0.74, 0.78), 0.28, 0.8)
	var win_mat := _mat(Color(0.10, 0.15, 0.22), 0.15, 0.45)

	# Sculpted Lower Body, Tapered Hood Nose, Rocker Skirts & Side Door Trim
	add_child(_box(Vector3(4.32, 0.68, 1.92), Vector3(0, 0.64, 0), ch_mat))
	add_child(_box(Vector3(4.38, 0.12, 1.96), Vector3(0, 0.34, 0), trim_mat))
	# Slight sloped hood top contour & side chrome body trim strip
	var hood := _box(Vector3(1.15, 0.10, 1.76), Vector3(1.52, 0.98, 0), ch_mat)
	hood.rotation_degrees.z = -5.5
	add_child(hood)
	for sz: float in [-0.97, 0.97]:
		add_child(_box(Vector3(3.6, 0.045, 0.03), Vector3(0, 0.68, sz), trim_mat))
		# Door handles!
		add_child(_box(Vector3(0.16, 0.035, 0.04), Vector3(0.10, 0.88, sz), chrome_mat))

	# Front Radiator Grille + Amber Turn Signals
	add_child(_box(Vector3(0.08, 0.34, 1.12), Vector3(2.18, 0.68, 0), trim_mat))
	for gy: float in [0.58, 0.68, 0.78]:
		add_child(_box(Vector3(0.10, 0.03, 1.06), Vector3(2.19, gy, 0), chrome_mat))
	for az: float in [-0.88, 0.88]:
		add_child(_box(Vector3(0.10, 0.11, 0.14), Vector3(2.14, 0.62, az), _emissive(Color(1.0, 0.56, 0.08), 1.4)))

	# Sculpted Cabin with Sloped Windshields, Pillars & Truck Bed!
	if style == "pickup" or style == "damaged_pickup":
		# Main Cab roof & rear wall
		add_child(_box(Vector3(1.32, 0.74, 1.76), Vector3(0.18, 1.36, 0), ch_mat))
		# Sloped front windshield + angled A-pillars!
		var ws := _box(Vector3(0.08, 0.74, 1.56), Vector3(0.96, 1.32, 0), win_mat)
		ws.rotation_degrees.z = 26.0
		add_child(ws)
		for pz: float in [-0.82, 0.82]:
			var ap := _box(Vector3(0.10, 0.76, 0.10), Vector3(0.96, 1.32, pz), ch_mat)
			ap.rotation_degrees.z = 26.0
			add_child(ap)
		# Windshield wipers
		add_child(_box(Vector3(0.03, 0.03, 0.48), Vector3(1.12, 1.06, -0.35), trim_mat))
		add_child(_box(Vector3(0.03, 0.03, 0.48), Vector3(1.12, 1.06, 0.35), trim_mat))
		# Rear truck bed liner, side rails & tailgate trim
		add_child(_box(Vector3(1.78, 0.16, 1.72), Vector3(-1.26, 0.96, 0), trim_mat))
		add_child(_box(Vector3(1.72, 0.07, 0.07), Vector3(-1.26, 1.06, -0.88), chrome_mat))
		add_child(_box(Vector3(1.72, 0.07, 0.07), Vector3(-1.26, 1.06, 0.88), chrome_mat))
		add_child(_box(Vector3(0.10, 0.48, 1.54), Vector3(-0.48, 1.38, 0), win_mat))
		add_child(_box(Vector3(0.98, 0.48, 1.80), Vector3(0.22, 1.36, 0), win_mat))
	else:
		# Sculpted Sedan / Cruiser Roof with Sloped Front & Rear Glass!
		add_child(_box(Vector3(1.62, 0.66, 1.74), Vector3(-0.18, 1.34, 0), ch_mat))
		var ws_f := _box(Vector3(0.08, 0.74, 1.54), Vector3(0.76, 1.30, 0), win_mat)
		ws_f.rotation_degrees.z = 32.0
		add_child(ws_f)
		var ws_b := _box(Vector3(0.08, 0.74, 1.54), Vector3(-1.14, 1.30, 0), win_mat)
		ws_b.rotation_degrees.z = -32.0
		add_child(ws_b)
		for pz: float in [-0.81, 0.81]:
			var ap := _box(Vector3(0.10, 0.76, 0.10), Vector3(0.76, 1.30, pz), ch_mat)
			ap.rotation_degrees.z = 32.0
			add_child(ap)
			var cp := _box(Vector3(0.10, 0.76, 0.10), Vector3(-1.14, 1.30, pz), ch_mat)
			cp.rotation_degrees.z = -32.0
			add_child(cp)
		add_child(_box(Vector3(1.42, 0.46, 1.78), Vector3(-0.18, 1.34, 0), win_mat))
		# Subtle trunk deck bevel
		add_child(_box(Vector3(0.75, 0.08, 1.76), Vector3(-1.72, 0.98, 0), ch_mat))

	# Chrome Exhaust Tailpipe underneath rear bumper!
	var pipe := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 0.045; pc.bottom_radius = 0.045; pc.height = 0.42; pc.radial_segments = 8
	pipe.mesh = pc; pipe.material_override = chrome_mat
	pipe.position = Vector3(-2.20, 0.30, 0.56); pipe.rotation_degrees.z = 90.0
	add_child(pipe)

	# Side Wing Mirrors with stalks
	for mz: float in [-1.02, 1.02]:
		add_child(_box(Vector3(0.12, 0.11, 0.18), Vector3(0.84, 1.08, mz), trim_mat))

	# Front & Rear Chrome Bumpers
	add_child(_box(Vector3(0.18, 0.24, 1.98), Vector3(2.22, 0.44, 0), chrome_mat))
	add_child(_box(Vector3(0.18, 0.24, 1.98), Vector3(-2.22, 0.44, 0), chrome_mat))

	# PROPERLY CENTERED FRONT & REAR LICENSE PLATES!
	var plate_mat := StandardMaterial3D.new()
	if tex_plate:
		plate_mat.albedo_texture = tex_plate
		plate_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	else:
		plate_mat.albedo_color = Color(0.86, 0.88, 0.90)
	plate_mat.roughness = 0.45

	var pm := QuadMesh.new()
	pm.size = Vector2(0.42, 0.20)
	var plate_front := MeshInstance3D.new()
	plate_front.mesh = pm
	plate_front.material_override = plate_mat
	plate_front.position = Vector3(2.32, 0.44, 0.0)
	plate_front.rotation_degrees.y = 90.0
	add_child(plate_front)

	var plate_back := MeshInstance3D.new()
	plate_back.mesh = pm
	plate_back.material_override = plate_mat
	plate_back.position = Vector3(-2.32, 0.44, 0.0)
	plate_back.rotation_degrees.y = -90.0
	add_child(plate_back)

	# 4 PROPERLY ORIENTED WHEELS + SILVER ALLOY RIMS (pivots roll cleanly around Z axle!)
	var tire_mat := _mat(Color(0.07, 0.07, 0.08), 0.9, 0.0)
	var rim_mat := _mat(Color(0.76, 0.78, 0.80), 0.32, 0.72)
	for wx: float in [-1.36, 1.36]:
		for wz: float in [-0.90, 0.90]:
			# Dark wheel-arch recess behind tire
			add_child(_box(Vector3(0.82, 0.42, 0.22), Vector3(wx, 0.46, wz * 0.92), trim_mat))

			var pivot := Node3D.new()
			pivot.position = Vector3(wx, 0.36, wz)
			add_child(pivot)

			var tire := MeshInstance3D.new()
			var tc := CylinderMesh.new()
			tc.top_radius = 0.36
			tc.bottom_radius = 0.36
			tc.height = 0.24
			tc.radial_segments = 12
			tire.mesh = tc
			tire.material_override = tire_mat
			tire.rotation_degrees.x = 90.0
			pivot.add_child(tire)

			var rim := MeshInstance3D.new()
			var rc := CylinderMesh.new()
			rc.top_radius = 0.20
			rc.bottom_radius = 0.20
			rc.height = 0.26
			rc.radial_segments = 8
			rim.mesh = rc
			rim.material_override = rim_mat
			rim.rotation_degrees.x = 90.0
			pivot.add_child(rim)

			# Cross spoke bar so wheel rotation is visibly clear!
			pivot.add_child(_box(Vector3(0.32, 0.05, 0.27), Vector3.ZERO, trim_mat))
			_wheel_pivots.append(pivot)

	# Headlights (Night 3 damaged_pickup has right headlight smashed!)
	for hz: float in [-0.72, 0.72]:
		var broken: bool = (style == "damaged_pickup" and hz > 0.0)
		add_child(_box(Vector3(0.10, 0.22, 0.34), Vector3(2.18, 0.72, hz), _emissive(Color(0.14, 0.14, 0.15) if broken else Color(1.0, 0.95, 0.78), 0.0 if broken else 2.5)))
		if not broken:
			var spot := SpotLight3D.new()
			spot.light_color = Color(1.0, 0.94, 0.76)
			spot.light_energy = 5.4
			spot.spot_range = 26.0
			spot.spot_angle = 42.0
			spot.position = Vector3(2.26, 0.74, hz)
			spot.rotation_degrees.y = -90.0
			add_child(spot)

	# Red Brake Taillights
	for tz: float in [-0.72, 0.72]:
		add_child(_box(Vector3(0.10, 0.20, 0.34), Vector3(-2.18, 0.72, tz), _emissive(Color(1.0, 0.14, 0.1), 1.8)))

	# Night 3 Marcus's truck: coarse gray deer fur & dark blood smeared on smashed right fender!
	if style == "damaged_pickup":
		var fur_mat := _mat(Color(0.55, 0.48, 0.44), 0.95, 0.0)
		if tex_fur:
			fur_mat.albedo_texture = tex_fur
			fur_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		add_child(_box(Vector3(0.14, 0.42, 0.68), Vector3(2.24, 0.72, 0.42), fur_mat))
		add_child(_box(Vector3(0.16, 0.28, 0.52), Vector3(2.26, 0.66, 0.48), _mat(Color(0.45, 0.04, 0.04), 0.3, 0.0)))

	# Night 5 Sheriff Cruiser roof lightbar + white doors!
	if _is_cruiser:
		add_child(_box(Vector3(1.45, 0.66, 1.95), Vector3(-0.08, 0.68, 0), _mat(Color(0.86, 0.86, 0.84), 0.45, 0.15)))
		add_child(_box(Vector3(0.32, 0.16, 0.62), Vector3(-0.1, 1.76, -0.35), _emissive(Color(1.0, 0.12, 0.1), 2.5)))
		add_child(_box(Vector3(0.32, 0.16, 0.62), Vector3(-0.1, 1.76, 0.35), _emissive(Color(0.12, 0.38, 1.0), 2.5)))
		_red_light = OmniLight3D.new()
		_red_light.light_color = Color(1.0, 0.12, 0.1)
		_red_light.omni_range = 16.0
		_red_light.position = Vector3(-0.1, 2.1, -0.4)
		add_child(_red_light)
		_blue_light = OmniLight3D.new()
		_blue_light.light_color = Color(0.15, 0.45, 1.0)
		_blue_light.omni_range = 16.0
		_blue_light.position = Vector3(-0.1, 2.1, 0.4)
		add_child(_blue_light)

	# Solid Jolt-safe collider (scale = 1)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(4.45, 1.55, 2.0)
	cs.shape = sh
	cs.position = Vector3(0, 0.85, 0)
	sb.add_child(cs)
	add_child(sb)

	# --- CLEARLY MARKED 3D FUEL TANK FILLER CAP (pump-facing rear panel z = -0.97) ---
	var cap_pos := Vector3(-1.18, 0.82, -0.97)
	add_child(_box(Vector3(0.28, 0.24, 0.04), cap_pos, _mat(Color(0.14, 0.14, 0.16), 0.5, 0.4)))
	var nozzle_hole := MeshInstance3D.new()
	var nhc := CylinderMesh.new()
	nhc.top_radius = 0.065; nhc.bottom_radius = 0.065; nhc.height = 0.05
	nozzle_hole.mesh = nhc
	nozzle_hole.material_override = _mat(Color(0.04, 0.04, 0.05), 0.3, 0.7)
	nozzle_hole.position = cap_pos + Vector3(0, 0, -0.015)
	nozzle_hole.rotation_degrees.x = 90.0
	add_child(nozzle_hole)

	_fuel_marker_root = Node3D.new()
	_fuel_marker_root.position = cap_pos + Vector3(0, 0, -0.06)
	_fuel_marker_root.visible = false
	add_child(_fuel_marker_root)

	_fuel_ring_mat = _emissive(Color(0.25, 1.0, 0.42), 2.8)
	# Glowing square highlight frame around the fuel tank cap!
	_fuel_marker_root.add_child(_box(Vector3(0.36, 0.04, 0.03), Vector3(0, 0.16, 0), _fuel_ring_mat))
	_fuel_marker_root.add_child(_box(Vector3(0.36, 0.04, 0.03), Vector3(0, -0.16, 0), _fuel_ring_mat))
	_fuel_marker_root.add_child(_box(Vector3(0.04, 0.34, 0.03), Vector3(-0.16, 0, 0), _fuel_ring_mat))
	_fuel_marker_root.add_child(_box(Vector3(0.04, 0.34, 0.03), Vector3(0.16, 0, 0), _fuel_ring_mat))

	_fuel_label = Label3D.new()
	_fuel_label.text = "▼ FUEL TANK ▼"
	_fuel_label.font_size = 42
	_fuel_label.pixel_size = 0.0042
	_fuel_label.modulate = Color(0.38, 1.0, 0.50)
	_fuel_label.outline_size = 8
	_fuel_label.position = Vector3(0, 0.44, -0.04)
	_fuel_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_fuel_marker_root.add_child(_fuel_label)

	_fuel_light = OmniLight3D.new()
	_fuel_light.light_color = Color(0.28, 1.0, 0.45)
	_fuel_light.light_energy = 1.8
	_fuel_light.omni_range = 3.8
	_fuel_light.position = Vector3(0, 0.05, -0.35)
	_fuel_marker_root.add_child(_fuel_light)

	# Direct Car Fuel-Cap Interactable (so player pumps directly at the car's fuel tank!)
	_fuel_inter = Interactable.new()
	_fuel_inter.interaction_id = "car_fuel_tank"
	_fuel_inter.is_hold_action = true
	_fuel_inter.enabled = false
	_fuel_inter.position = cap_pos + Vector3(0, 0, -0.35)
	var fcs := CollisionShape3D.new()
	var fsh := BoxShape3D.new()
	fsh.size = Vector3(1.65, 1.55, 1.55)
	fcs.shape = fsh
	_fuel_inter.add_child(fcs)
	_fuel_inter.custom_prompt_callable = _get_fuel_prompt
	_fuel_inter.held_tick.connect(_on_fuel_hold)
	add_child(_fuel_inter)


func bind_fuel_pump(pump: GasPump) -> void:
	linked_pump = pump


func _get_fuel_prompt(_player: Node) -> String:
	if linked_pump == null or not linked_pump.is_request_active:
		return ""
	if not linked_pump.nozzle_taken:
		return "Car Fuel Tank — Grab Nozzle from Pump %d First!" % linked_pump.pump_id
	if linked_pump.current_dollars >= linked_pump.target_dollars - 0.01:
		return "Tank Full! Hang Nozzle back on Pump %d [E]" % linked_pump.pump_id
	var pct := int((linked_pump.current_dollars / maxf(0.1, linked_pump.target_dollars)) * 100.0)
	return "[HOLD E / LMB] Pump Fuel into Car — $%.2f / $%.2f (%d%%)" % [linked_pump.current_dollars, linked_pump.target_dollars, pct]


func _on_fuel_hold(player: Node, delta: float) -> void:
	if linked_pump != null:
		linked_pump.pump_tick_external(player, delta)


func drive_in_to(target_pos: Vector3) -> void:
	global_position = Vector3(-42.0, 0.0, target_pos.z)
	rotation_degrees.y = 0.0
	_is_moving = true
	AudioManager.play_sfx_3d("sfx_car_arrive", target_pos, -1.0, randf_range(0.92, 1.08), 44.0)
	var tw := create_tween()
	tw.tween_property(self, "global_position", target_pos, 3.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_is_moving = false
		arrived_at_pump.emit()
	)


func drive_away() -> void:
	_is_moving = true
	AudioManager.play_sfx_3d("sfx_car_leave", global_position, -1.0, randf_range(0.94, 1.06), 44.0)
	var tw := create_tween()
	tw.tween_property(self, "global_position", Vector3(46.0, 0.0, global_position.z), 3.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_is_moving = false
		departed.emit()
		queue_free()
	)


func _process(delta: float) -> void:
	if _is_moving:
		# Pivot sits cleanly with Z-axle — rolling around Z rotates wheels forward with ZERO wobble!
		for wp in _wheel_pivots:
			wp.rotation_degrees.z -= delta * 460.0
	if _is_cruiser and _red_light and _blue_light:
		_siren_t += delta * 7.5
		var red_on := sin(_siren_t) > 0.0
		_red_light.light_energy = 2.8 if red_on else 0.1
		_blue_light.light_energy = 0.1 if red_on else 2.8

	# Update clearly visible Fuel Tank Marker on car!
	if _fuel_marker_root and _fuel_inter:
		var need_fuel := (linked_pump != null and linked_pump.is_request_active and not _is_moving)
		_fuel_marker_root.visible = need_fuel
		_fuel_inter.enabled = need_fuel
		if need_fuel:
			_fuel_pulse_t += delta * 4.8
			var done := linked_pump.current_dollars >= linked_pump.target_dollars - 0.01
			var col := Color(1.0, 0.88, 0.28) if done else (Color(0.25, 1.0, 0.42) if linked_pump.nozzle_taken else Color(1.0, 0.65, 0.18))
			_fuel_ring_mat.albedo_color = col
			_fuel_ring_mat.emission = col
			_fuel_ring_mat.emission_energy_multiplier = 2.0 + 1.4 * (sin(_fuel_pulse_t) * 0.5 + 0.5)
			_fuel_light.light_color = col
			_fuel_light.light_energy = 1.2 + 0.9 * (sin(_fuel_pulse_t) * 0.5 + 0.5)
			_fuel_label.modulate = col
			if done:
				_fuel_label.text = "✓ FULL! HANG NOZZLE"
			elif linked_pump.nozzle_taken:
				var pct := int((linked_pump.current_dollars / maxf(0.1, linked_pump.target_dollars)) * 100.0)
				_fuel_label.text = "▼ PUMP HERE (%d%%) ▼" % pct
			else:
				_fuel_label.text = "▼ FUEL TANK ▼"


func _box(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi


func _mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _emissive(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m
