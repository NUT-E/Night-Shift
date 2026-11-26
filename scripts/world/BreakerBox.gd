class_name BreakerBox
extends Node3D

signal power_restored
signal floodlight_override_triggered

var is_tripped: bool = false
var is_boss_floodlight_mode: bool = false
var floodlight_cooldown: float = 0.0

var _led_mat: StandardMaterial3D
var _led_light: OmniLight3D
var _lever_pivot: Node3D
var _interactable: Interactable
var _blink_t: float = 0.0


func setup(tex_panel: Texture2D) -> void:
	name = "BreakerBox"

	# Industrial steel cabinet body
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.74, 0.94, 0.26)
	body.mesh = bm
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.28, 0.30, 0.32)
	steel.roughness = 0.55
	steel.metallic = 0.45
	body.material_override = steel
	add_child(body)

	# Crisp 1:1 QuadMesh front faceplate (zero UV skew!)
	var face := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.68, 0.88)
	face.mesh = qm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_texture = tex_panel
	fmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fmat.roughness = 0.55
	face.material_override = fmat
	face.position = Vector3(0, 0, 0.138)
	add_child(face)

	# Properly routed conduit pipes running cleanly DOWN into concrete slab & LEFT into generator!
	for px: float in [-0.18, 0.18]:
		var down_pipe := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.028
		pc.bottom_radius = 0.028
		pc.height = 0.92
		pc.radial_segments = 8
		down_pipe.mesh = pc
		down_pipe.material_override = steel
		down_pipe.position = Vector3(px, -0.88, -0.02)
		add_child(down_pipe)
	var side_pipe := MeshInstance3D.new()
	var spc := CylinderMesh.new()
	spc.top_radius = 0.032
	spc.bottom_radius = 0.032
	spc.height = 0.72
	spc.radial_segments = 8
	side_pipe.mesh = spc
	side_pipe.material_override = steel
	side_pipe.position = Vector3(-0.70, -0.18, -0.02)
	side_pipe.rotation_degrees.z = 90.0
	add_child(side_pipe)

	# Heavy throw-switch lever handle + black insulated grip
	_lever_pivot = Node3D.new()
	_lever_pivot.position = Vector3(0.41, 0.04, 0.04)
	add_child(_lever_pivot)
	var arm := MeshInstance3D.new()
	var ab := BoxMesh.new()
	ab.size = Vector3(0.055, 0.30, 0.055)
	arm.mesh = ab
	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.84, 0.18, 0.14)
	red_mat.roughness = 0.4
	arm.material_override = red_mat
	arm.position = Vector3(0, 0.14, 0)
	_lever_pivot.add_child(arm)
	var grip := MeshInstance3D.new()
	var gc := CylinderMesh.new()
	gc.top_radius = 0.034; gc.bottom_radius = 0.034; gc.height = 0.14; gc.radial_segments = 8
	grip.mesh = gc
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.10, 0.10, 0.12)
	gmat.roughness = 0.85
	grip.material_override = gmat
	grip.position = Vector3(0.04, 0.28, 0)
	grip.rotation_degrees.z = 90.0
	_lever_pivot.add_child(grip)

	# Status LED bulb
	var led := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.10
	led.mesh = sm
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(0.15, 0.95, 0.25)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(0.15, 0.95, 0.25)
	_led_mat.emission_energy_multiplier = 2.4
	led.material_override = _led_mat
	led.position = Vector3(0.24, 0.36, 0.16)
	add_child(led)

	_led_light = OmniLight3D.new()
	_led_light.light_color = Color(0.2, 1.0, 0.3)
	_led_light.light_energy = 0.32
	_led_light.omni_range = 3.2
	_led_light.position = Vector3(0.24, 0.36, 0.38)
	add_child(_led_light)

	_interactable = Interactable.new()
	_interactable.interaction_id = "breaker_box"
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.5, 1.7, 1.5)
	cs.shape = sh
	cs.position = Vector3(0, 0, 0.45)
	_interactable.add_child(cs)
	_interactable.custom_prompt_callable = _get_prompt
	_interactable.interacted.connect(_on_interact)
	add_child(_interactable)


func trip_power() -> void:
	is_tripped = true
	_lever_pivot.rotation_degrees.x = 135.0
	_led_mat.albedo_color = Color(1.0, 0.12, 0.1)
	_led_mat.emission = Color(1.0, 0.12, 0.1)
	_led_light.light_color = Color(1.0, 0.15, 0.1)
	_led_light.light_energy = 0.95


func reset_power() -> void:
	is_tripped = false
	_lever_pivot.rotation_degrees.x = 0.0
	_led_mat.albedo_color = Color(0.15, 0.95, 0.25)
	_led_mat.emission = Color(0.15, 0.95, 0.25)
	_led_light.light_color = Color(0.2, 1.0, 0.3)
	_led_light.light_energy = 0.32


func set_boss_floodlight_mode(active: bool) -> void:
	is_boss_floodlight_mode = active
	floodlight_cooldown = 0.0
	if active:
		trip_power()


func _process(delta: float) -> void:
	if floodlight_cooldown > 0.0:
		floodlight_cooldown = maxf(0.0, floodlight_cooldown - delta)
	if is_tripped:
		_blink_t += delta * 5.2
		var on := sin(_blink_t) > -0.15
		_led_light.light_energy = 0.95 if on else 0.06
		_led_mat.emission_energy_multiplier = 3.2 if on else 0.25


func _get_prompt(_player: Node) -> String:
	if is_boss_floodlight_mode:
		if floodlight_cooldown > 0.0:
			return "Floodlight Capacitor Charging (%.0fs)" % floodlight_cooldown
		return "[E] TRIGGER EMERGENCY FLOODLIGHTS (Daze Old Rack!)"
	if is_tripped:
		return "[E] Flip Main Circuit Breaker (Restore Power)"
	return "Main Circuit Breaker (Power Online)"


func _on_interact(_player: Node) -> void:
	if is_boss_floodlight_mode:
		if floodlight_cooldown > 0.0:
			return
		floodlight_cooldown = 18.0
		AudioManager.play_sfx_3d("sfx_breaker_flip", global_position, 2.0)
		reset_power()
		floodlight_override_triggered.emit()
		return

	if not is_tripped:
		return
	reset_power()
	SaveManager.stats["breakers_flipped"] += 1
	AudioManager.play_sfx_3d("sfx_breaker_flip", global_position, 1.5)
	power_restored.emit()
