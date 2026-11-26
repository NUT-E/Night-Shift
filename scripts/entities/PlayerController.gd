class_name PlayerController
extends CharacterBody3D

signal prompt_changed(text: String)
signal player_damaged(current_hp: float, max_hp: float)
signal player_died
signal weapon_fired_shotgun(origin: Vector3, direction: Vector3, focused: bool)
signal weapon_fired_flare(origin: Vector3, direction: Vector3)
signal held_item_changed(item_name: String)

const WALK_SPEED := 4.4
const SPRINT_SPEED := 7.3
const CROUCH_SPEED := 2.4
const GRAVITY := 19.5
const JUMP_VELOCITY := 6.6
const GROUND_ACCEL := 14.0
const GROUND_FRICTION := 7.5
const AIR_ACCEL := 38.0
const AIR_WISH_CAP := 1.45
const MAX_BHOP_SPEED := 11.8
const STAND_EYE_Y := 1.66
const CROUCH_EYE_Y := 1.05

var hp: float = 100.0
var max_hp: float = 100.0
var stamina: float = 100.0
var max_stamina: float = 100.0
var is_exhausted: bool = false
var is_focusing: bool = false
var controls_enabled: bool = false

# Items & Combat
var held_item: String = "none" # "none", "mop", "trash_bag", "box_snacks", "box_drinks", "box_oil", "nozzle", "shotgun", "flare"
var weapons_unlocked: bool = false
var shotgun_mag: int = 5
var shotgun_max_mag: int = 5
var shotgun_reserve: int = 15
var flare_ammo: int = 4
var _fire_cooldown: float = 0.0
var is_reloading: bool = false
var reload_timer: float = 0.0
var reload_duration: float = 2.25
var _reload_click_stage: int = 0

var head: Node3D
var camera: Camera3D
var interact_ray: RayCast3D
var flashlight: SpotLight3D
var flashlight_on: bool = false
var muzzle_light: OmniLight3D

var _viewmodel_root: Node3D
var _vm_mop: Node3D
var _vm_box: Node3D
var _vm_trash: Node3D
var _vm_nozzle: Node3D
var _vm_shotgun: Node3D
var _vm_flare: Node3D

var _yaw: float = 0.0
var _pitch: float = 0.0
var _bob_t: float = 0.0
var _step_accum: float = 0.0
var _recoil_offset: float = 0.0
var _mop_swing_t: float = 0.0
var _shake_trauma: float = 0.0
var _jump_buffer_t: float = 0.0
var _coyote_t: float = 0.0
var _was_on_floor: bool = true
var _bhop_chain: int = 0
var _land_dip: float = 0.0
var _current_interactable: Interactable = null
var _last_prompt: String = ""


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	_build_player_rig()


func _build_player_rig() -> void:
	# Jolt-safe capsule collider (scale = 1)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.76
	cs.shape = cap
	cs.position.y = 0.88
	add_child(cs)

	head = Node3D.new()
	head.position.y = STAND_EYE_Y
	add_child(head)

	camera = Camera3D.new()
	camera.fov = 74.0
	camera.near = 0.06
	camera.far = 110.0
	camera.current = true
	head.add_child(camera)

	# RayCast hits Layer 1 (solid walls) + Layer 2 (Interactables) so walls block interaction!
	interact_ray = RayCast3D.new()
	interact_ray.target_position = Vector3(0, 0, -3.65)
	interact_ray.collision_mask = 3
	interact_ray.collide_with_areas = true
	interact_ray.collide_with_bodies = true
	camera.add_child(interact_ray)

	# Tactical Horror Flashlight (tight piercing hot-spot cone + soft near-spill in pitch black!)
	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(1.0, 0.94, 0.82)
	flashlight.light_energy = 7.4
	flashlight.spot_range = 36.0
	flashlight.spot_angle = 26.5
	flashlight.spot_attenuation = 1.15
	flashlight.shadow_enabled = false
	flashlight.position = Vector3(0.18, -0.14, -0.1)
	flashlight.visible = false
	camera.add_child(flashlight)
	var spill := OmniLight3D.new()
	spill.light_color = Color(0.95, 0.88, 0.74)
	spill.light_energy = 0.28
	spill.omni_range = 3.4
	spill.position = Vector3(0, 0, -0.25)
	flashlight.add_child(spill)

	# Muzzle flash light
	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.72, 0.28)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 16.0
	muzzle_light.position = Vector3(0.22, -0.16, -0.95)
	camera.add_child(muzzle_light)

	_build_viewmodels()


func _build_viewmodels() -> void:
	_viewmodel_root = Node3D.new()
	camera.add_child(_viewmodel_root)

	# 1. MOP Viewmodel (wood handle + steel clamp + multi-strand wet yarn head!)
	_vm_mop = Node3D.new()
	_vm_mop.position = Vector3(0.32, -0.32, -0.58)
	_vm_mop.rotation_degrees = Vector3(-18, 0, 12)
	_vm_mop.add_child(_make_vm_cyl(0.017, 0.96, Vector3(0, 0.12, 0), Color(0.68, 0.52, 0.34)))
	_vm_mop.add_child(_make_vm_box(Vector3(0.18, 0.05, 0.08), Vector3(0, -0.34, 0), Color(0.38, 0.40, 0.44)))
	for mx: float in [-0.08, -0.04, 0.0, 0.04, 0.08]:
		_vm_mop.add_child(_make_vm_cyl(0.024, 0.16, Vector3(mx, -0.43, randf_range(-0.02, 0.02)), Color(0.76, 0.73, 0.64)))
	_vm_mop.visible = false
	_viewmodel_root.add_child(_vm_mop)

	# 2. CARDBOARD STOCK BOX Viewmodel
	_vm_box = Node3D.new()
	_vm_box.position = Vector3(0.0, -0.36, -0.58)
	var bx := _make_vm_box(Vector3(0.46, 0.34, 0.38), Vector3.ZERO, Color(0.66, 0.50, 0.32))
	var tape := _make_vm_box(Vector3(0.47, 0.06, 0.09), Vector3(0, 0.16, 0), Color(0.82, 0.72, 0.52))
	_vm_box.add_child(bx)
	_vm_box.add_child(tape)
	_vm_box.visible = false
	_viewmodel_root.add_child(_vm_box)

	# 3. FUEL NOZZLE Viewmodel (detailed grip, trigger guard, curved chrome spout!)
	_vm_nozzle = Node3D.new()
	_vm_nozzle.position = Vector3(0.26, -0.24, -0.52)
	_vm_nozzle.add_child(_make_vm_box(Vector3(0.075, 0.12, 0.22), Vector3(0, 0.02, 0), Color(0.12, 0.13, 0.15)))
	_vm_nozzle.add_child(_make_vm_box(Vector3(0.06, 0.14, 0.06), Vector3(0, -0.07, 0.06), Color(0.72, 0.16, 0.14)))
	_vm_nozzle.add_child(_make_vm_box(Vector3(0.02, 0.09, 0.12), Vector3(0, -0.06, -0.03), Color(0.55, 0.56, 0.58)))
	var spout := _make_vm_cyl(0.015, 0.28, Vector3(0, 0.05, -0.23), Color(0.72, 0.74, 0.78))
	spout.rotation_degrees.x = 74.0
	_vm_nozzle.add_child(spout)
	_vm_nozzle.visible = false
	_viewmodel_root.add_child(_vm_nozzle)

	# 4. 12-GAUGE PUMP SHOTGUN Viewmodel (vented barrel rib, brass port, ribbed wood pump, trigger guard!)
	_vm_shotgun = Node3D.new()
	_vm_shotgun.position = Vector3(0.24, -0.24, -0.56)
	var barrel := _make_vm_cyl(0.023, 0.80, Vector3(0, 0.044, -0.22), Color(0.16, 0.17, 0.20))
	barrel.rotation_degrees.x = 90.0
	var rib := _make_vm_box(Vector3(0.014, 0.012, 0.74), Vector3(0, 0.068, -0.22), Color(0.12, 0.13, 0.15))
	var tube := _make_vm_cyl(0.019, 0.64, Vector3(0, -0.008, -0.16), Color(0.13, 0.13, 0.15))
	tube.rotation_degrees.x = 90.0
	var clamp := _make_vm_box(Vector3(0.05, 0.085, 0.03), Vector3(0, 0.02, -0.46), Color(0.24, 0.25, 0.28))
	var pump := _make_vm_cyl(0.036, 0.25, Vector3(0, -0.008, -0.22), Color(0.44, 0.24, 0.11))
	pump.rotation_degrees.x = 90.0
	var receiver := _make_vm_box(Vector3(0.064, 0.098, 0.27), Vector3(0, 0.014, 0.14), Color(0.14, 0.15, 0.17))
	var eject := _make_vm_box(Vector3(0.01, 0.036, 0.11), Vector3(-0.032, 0.03, 0.10), Color(0.76, 0.64, 0.28))
	var tguard := _make_vm_box(Vector3(0.024, 0.045, 0.09), Vector3(0, -0.055, 0.16), Color(0.12, 0.12, 0.14))
	var stock := _make_vm_box(Vector3(0.056, 0.115, 0.36), Vector3(0, -0.048, 0.40), Color(0.42, 0.23, 0.11))
	stock.rotation_degrees.x = -8.0
	var bead := _make_vm_box(Vector3(0.010, 0.016, 0.010), Vector3(0, 0.080, -0.59), Color(0.98, 0.85, 0.28))
	for part in [barrel, rib, tube, clamp, pump, receiver, eject, tguard, stock, bead]:
		_vm_shotgun.add_child(part)
	_vm_shotgun.visible = false
	_viewmodel_root.add_child(_vm_shotgun)

	# 5. EMERGENCY MARINE FLARE GUN Viewmodel (flared muzzle ring, top steel latch, hammer, safety-orange body!)
	_vm_flare = Node3D.new()
	_vm_flare.position = Vector3(0.25, -0.24, -0.48)
	var f_barrel := _make_vm_cyl(0.030, 0.27, Vector3(0, 0.042, -0.10), Color(0.96, 0.34, 0.06))
	f_barrel.rotation_degrees.x = 90.0
	var f_ring := _make_vm_cyl(0.038, 0.04, Vector3(0, 0.042, -0.22), Color(0.98, 0.42, 0.10))
	f_ring.rotation_degrees.x = 90.0
	var f_latch := _make_vm_box(Vector3(0.036, 0.024, 0.06), Vector3(0, 0.082, 0.02), Color(0.28, 0.30, 0.34))
	var f_body := _make_vm_box(Vector3(0.068, 0.092, 0.16), Vector3(0, 0.02, 0.04), Color(0.92, 0.30, 0.05))
	var f_grip := _make_vm_box(Vector3(0.056, 0.155, 0.082), Vector3(0, -0.082, 0.082), Color(0.14, 0.14, 0.16))
	f_grip.rotation_degrees.x = 18.0
	for fp in [f_barrel, f_ring, f_latch, f_body, f_grip]:
		_vm_flare.add_child(fp)
	_vm_flare.visible = false
	_viewmodel_root.add_child(_vm_flare)

	# 6. HEAVY BLACK TRASH BAG Viewmodel
	_vm_trash = Node3D.new()
	_vm_trash.position = Vector3(0.28, -0.34, -0.54)
	var bag_mesh := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.22
	sp.height = 0.40
	bag_mesh.mesh = sp
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.08, 0.09, 0.10)
	bmat.roughness = 0.32
	bag_mesh.material_override = bmat
	_vm_trash.add_child(bag_mesh)
	_vm_trash.add_child(_make_vm_box(Vector3(0.08, 0.08, 0.08), Vector3(0, 0.22, 0), Color(0.76, 0.16, 0.14)))
	_vm_trash.visible = false
	_viewmodel_root.add_child(_vm_trash)


func reset_for_night(spawn_pos: Vector3, yaw_deg: float, unlock_weapons: bool) -> void:
	global_position = spawn_pos
	velocity = Vector3.ZERO
	_yaw = deg_to_rad(yaw_deg)
	_pitch = 0.0
	rotation.y = _yaw
	head.rotation.x = 0.0
	hp = max_hp
	stamina = max_stamina
	is_exhausted = false
	is_focusing = false
	weapons_unlocked = unlock_weapons
	shotgun_mag = shotgun_max_mag
	shotgun_reserve = 15
	flare_ammo = 4
	is_reloading = false
	reload_timer = 0.0
	_fire_cooldown = 0.0
	set_held_item("shotgun" if unlock_weapons else "none")
	flashlight_on = false
	flashlight.visible = false


func unlock_boss_weapons() -> void:
	weapons_unlocked = true
	shotgun_mag = shotgun_max_mag
	shotgun_reserve = 15
	flare_ammo = 4
	set_held_item("shotgun")


func refill_ammo() -> void:
	shotgun_reserve = mini(20, shotgun_reserve + 12)
	flare_ammo = mini(5, flare_ammo + 3)
	AudioManager.play_sfx("sfx_shotgun_reload", -2.0)


func set_held_item(item_name: String) -> void:
	if item_name != "shotgun":
		is_reloading = false
		reload_timer = 0.0
	held_item = item_name
	_vm_mop.visible = (item_name == "mop")
	_vm_box.visible = item_name.begins_with("box_")
	_vm_trash.visible = (item_name == "trash_bag")
	_vm_nozzle.visible = (item_name == "nozzle")
	_vm_shotgun.visible = (item_name == "shotgun")
	_vm_flare.visible = (item_name == "flare")
	held_item_changed.emit(item_name)


func trigger_mop_anim() -> void:
	_mop_swing_t = 0.4


func add_camera_shake(amount: float) -> void:
	_shake_trauma = minf(1.0, _shake_trauma + amount)


func take_damage(amount: float, knockback_dir: Vector3 = Vector3.ZERO) -> void:
	if hp <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	add_camera_shake(0.65)
	if knockback_dir.length_squared() > 0.01:
		velocity += knockback_dir.normalized() * 8.5 + Vector3.UP * 2.5
	AudioManager.play_sfx("sfx_player_hurt", 0.0, randf_range(0.92, 1.06))
	player_damaged.emit(hp, max_hp)
	if hp <= 0.0:
		SaveManager.stats["deaths"] += 1
		SaveManager.save_data()
		player_died.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * SaveManager.mouse_sensitivity
		_pitch = clampf(_pitch - event.relative.y * SaveManager.mouse_sensitivity, deg_to_rad(-82.0), deg_to_rad(82.0))
		rotation.y = _yaw
		head.rotation.x = _pitch
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F:
			flashlight_on = not flashlight_on
			flashlight.visible = flashlight_on
			AudioManager.play_sfx("sfx_flashlight_click", -4.0, 1.05 if flashlight_on else 0.92)
		elif event.keycode == KEY_E:
			if _current_interactable and _current_interactable.enabled:
				_current_interactable.trigger(self)
		elif event.keycode == KEY_1 and weapons_unlocked:
			set_held_item("shotgun")
			AudioManager.play_sfx("sfx_box_pickup", -5.0, 1.3)
		elif event.keycode == KEY_2 and weapons_unlocked:
			set_held_item("flare")
			AudioManager.play_sfx("sfx_box_pickup", -5.0, 1.5)
		elif event.keycode == KEY_3 and weapons_unlocked:
			set_held_item("none")
		elif event.keycode == KEY_R and held_item == "shotgun":
			_try_reload_shotgun()
		elif event.keycode == KEY_SPACE:
			_jump_buffer_t = 0.14
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if held_item == "shotgun" or held_item == "flare":
				_try_fire_weapon()
			elif _current_interactable and _current_interactable.enabled and not _current_interactable.is_hold_action:
				_current_interactable.trigger(self)


func _physics_process(delta: float) -> void:
	if not controls_enabled:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		return

	# Movement input
	var ix := Input.get_axis("move_left", "move_right")
	var iz := Input.get_axis("move_forward", "move_back")
	var move_dir := (transform.basis * Vector3(ix, 0.0, iz)).normalized()
	var is_moving := move_dir.length_squared() > 0.01

	var shift_held := Input.is_action_pressed("shift_action") or Input.is_key_pressed(KEY_SHIFT)
	var crouch_held := Input.is_action_pressed("crouch") or Input.is_key_pressed(KEY_C) or Input.is_key_pressed(KEY_CTRL)

	# SHIFT THEME MECHANIC: Sprint when moving, Focus/Listen/Steady Aim when standing or crouching!
	var sprinting := shift_held and is_moving and not crouch_held and not is_exhausted
	is_focusing = shift_held and (not is_moving or crouch_held)

	if sprinting:
		stamina = maxf(0.0, stamina - delta * 26.0)
		if stamina <= 1.0:
			is_exhausted = true
	else:
		stamina = minf(max_stamina, stamina + delta * (19.0 if not is_moving else 12.0))
		if is_exhausted and stamina >= 24.0:
			is_exhausted = false

	var speed := CROUCH_SPEED if crouch_held else (SPRINT_SPEED if sprinting else WALK_SPEED)
	if is_focusing:
		speed *= 0.72

	# --- JUMP + SOURCE/QUAKE BUNNY HOP & AIR-STRAFE PHYSICS ---
	var on_floor := is_on_floor()
	var jump_held := Input.is_action_pressed("jump") or Input.is_key_pressed(KEY_SPACE)
	if on_floor:
		_coyote_t = 0.10
		if not _was_on_floor:
			_land_dip = -0.095
			var ind := absf(global_position.x) < 7.4 and global_position.z > -11.4 and global_position.z < 5.4
			AudioManager.play_sfx("sfx_footstep_tile" if ind else "sfx_footstep_asphalt", -6.5, randf_range(0.76, 0.86))
	else:
		_coyote_t = maxf(0.0, _coyote_t - delta)
	_jump_buffer_t = maxf(0.0, _jump_buffer_t - delta)

	var wants_jump := _jump_buffer_t > 0.0 or (jump_held and not crouch_held and (not _was_on_floor or is_moving))
	var did_jump := false
	if (on_floor or _coyote_t > 0.0) and wants_jump:
		# Execute Jump / Bunny Hop — SKIPS ground friction on landing frame to preserve & build momentum!
		velocity.y = JUMP_VELOCITY
		_jump_buffer_t = 0.0
		_coyote_t = 0.0
		did_jump = true
		var hvel := Vector2(velocity.x, velocity.z)
		var hspd := hvel.length()
		if is_moving and hspd >= WALK_SPEED * 0.85:
			_bhop_chain = mini(_bhop_chain + 1, 10)
			var boost_spd := minf(MAX_BHOP_SPEED, maxf(hspd, speed) + 0.52)
			var steer_dir := (hvel.normalized().lerp(Vector2(move_dir.x, move_dir.z), 0.35)).normalized()
			velocity.x = steer_dir.x * boost_spd
			velocity.z = steer_dir.y * boost_spd
		elif is_moving:
			_bhop_chain = 0
			velocity.x = move_dir.x * maxf(hspd, speed)
			velocity.z = move_dir.z * maxf(hspd, speed)
		var ind_j := absf(global_position.x) < 7.4 and global_position.z > -11.4 and global_position.z < 5.4
		AudioManager.play_sfx("sfx_footstep_tile" if ind_j else "sfx_footstep_asphalt", -7.5, randf_range(1.12, 1.24))

	if on_floor and not did_jump:
		# Standard grounded movement with friction (only resets bhop chain once you stay grounded!)
		_bhop_chain = 0
		var hvel := Vector2(velocity.x, velocity.z)
		var hspd := hvel.length()
		if hspd > 0.001:
			var drop := maxf(hspd, 2.0) * GROUND_FRICTION * delta
			var new_spd := maxf(0.0, hspd - drop)
			hvel *= (new_spd / hspd)
		if is_moving:
			var wish2 := Vector2(move_dir.x, move_dir.z)
			var add_spd := speed - hvel.dot(wish2)
			if add_spd > 0.0:
				var acc := minf(GROUND_ACCEL * speed * delta, add_spd)
				hvel += wish2 * acc
		velocity.x = hvel.x
		velocity.z = hvel.y
	else:
		# Mid-air gravity + TRUE Source/Quake Air-Strafe Acceleration!
		if not did_jump:
			velocity.y -= GRAVITY * delta
		if is_moving:
			var wish2 := Vector2(move_dir.x, move_dir.z)
			var hvel := Vector2(velocity.x, velocity.z)
			var cur_proj := hvel.dot(wish2)
			var add_spd := AIR_WISH_CAP - cur_proj
			if add_spd > 0.0:
				var acc := minf(AIR_ACCEL * AIR_WISH_CAP * delta, add_spd)
				hvel += wish2 * acc
			if hvel.length() > MAX_BHOP_SPEED:
				hvel = hvel.normalized() * MAX_BHOP_SPEED
			velocity.x = hvel.x
			velocity.z = hvel.y

	_was_on_floor = on_floor
	move_and_slide()

	# Smooth crouch eye height, landing dip & dynamic speed FOV for Bunny Hop!
	_land_dip = lerpf(_land_dip, 0.0, clampf(delta * 12.0, 0.0, 1.0))
	var target_eye := (CROUCH_EYE_Y if crouch_held else STAND_EYE_Y) + _land_dip
	head.position.y = lerpf(head.position.y, target_eye, clampf(delta * 12.0, 0.0, 1.0))
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var bhop_fov_bonus := clampf((horiz_speed - SPRINT_SPEED) * 1.45, 0.0, 7.5)
	var target_fov := 56.0 if is_focusing else ((79.0 + bhop_fov_bonus) if (sprinting or horiz_speed > SPRINT_SPEED + 0.3) else 74.0)
	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 8.0, 0.0, 1.0))

	# Headbob + Dynamic Footsteps (Tile indoors vs Asphalt outdoors!)
	if is_on_floor() and horiz_speed > 0.35:
		var freq := 10.5 if sprinting else 7.0
		_bob_t += delta * freq
		camera.position.y = sin(_bob_t) * (0.065 if sprinting else 0.036)
		camera.position.x = cos(_bob_t * 0.5) * 0.025
		_step_accum += delta * horiz_speed
		if _step_accum >= (2.35 if sprinting else 1.85):
			_step_accum = 0.0
			var indoors := absf(global_position.x) < 7.4 and global_position.z > -11.4 and global_position.z < 5.4
			var sfx := "sfx_footstep_tile" if indoors else "sfx_footstep_asphalt"
			AudioManager.play_sfx(sfx, -9.0 if not sprinting else -5.5, randf_range(0.88, 1.14))
	else:
		camera.position.y = lerpf(camera.position.y, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		camera.position.x = lerpf(camera.position.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	# Camera trauma shake
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 1.9)
		var sh := _shake_trauma * _shake_trauma * 0.09
		camera.rotation.z = randf_range(-sh, sh)
	else:
		camera.rotation.z = lerpf(camera.rotation.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))

	# Tactical 2.25s Shell-by-Shell Shotgun Reload!
	if is_reloading:
		reload_timer -= delta
		var elapsed := reload_duration - reload_timer
		if _reload_click_stage == 0 and elapsed >= 0.55:
			_reload_click_stage = 1
			AudioManager.play_sfx("sfx_flashlight_click", -2.0, 0.72)
		elif _reload_click_stage == 1 and elapsed >= 1.10:
			_reload_click_stage = 2
			AudioManager.play_sfx("sfx_flashlight_click", -2.0, 0.78)
		elif _reload_click_stage == 2 and elapsed >= 1.65:
			_reload_click_stage = 3
			AudioManager.play_sfx("sfx_shotgun_reload", -1.0, 0.94)
		if reload_timer <= 0.0:
			var need := shotgun_max_mag - shotgun_mag
			var load_cnt := mini(need, shotgun_reserve)
			shotgun_mag += load_cnt
			shotgun_reserve -= load_cnt
			is_reloading = false
			reload_timer = 0.0

	# Viewmodel recoil, reload dip & mop swing
	_recoil_offset = lerpf(_recoil_offset, 0.0, clampf(delta * 10.0, 0.0, 1.0))
	var reload_dip := -0.18 if is_reloading else 0.0
	var reload_tilt := -0.42 if is_reloading else 0.0
	_viewmodel_root.position.y = lerpf(_viewmodel_root.position.y, reload_dip, clampf(delta * 8.0, 0.0, 1.0))
	_viewmodel_root.position.z = _recoil_offset * 0.14
	_viewmodel_root.rotation.x = lerpf(_viewmodel_root.rotation.x, _recoil_offset * 0.24 + reload_tilt, clampf(delta * 10.0, 0.0, 1.0))
	if _mop_swing_t > 0.0:
		_mop_swing_t = maxf(0.0, _mop_swing_t - delta)
		_vm_mop.position.x = 0.32 + sin(_mop_swing_t * 24.0) * 0.16
	else:
		_vm_mop.position.x = lerpf(_vm_mop.position.x, 0.32, clampf(delta * 8.0, 0.0, 1.0))

	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - delta)

	# Raycast Interaction Check
	_update_interaction(delta)


func _update_interaction(delta: float) -> void:
	_current_interactable = null
	var new_prompt := ""
	if interact_ray.is_colliding():
		var col := interact_ray.get_collider()
		if col is Interactable and col.enabled:
			_current_interactable = col
			new_prompt = col.get_prompt(self)

	if new_prompt != _last_prompt:
		_last_prompt = new_prompt
		prompt_changed.emit(new_prompt)

	# Hold-to-pump / Hold-to-mop
	if _current_interactable and _current_interactable.is_hold_action:
		var holding := Input.is_key_pressed(KEY_E) or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and held_item != "shotgun" and held_item != "flare")
		if holding:
			_current_interactable.tick_hold(self, delta)


func _try_fire_weapon() -> void:
	if _fire_cooldown > 0.0 or is_reloading:
		return
	var origin := camera.global_position
	var dir := -camera.global_transform.basis.z

	if held_item == "shotgun":
		if shotgun_mag <= 0:
			_try_reload_shotgun()
			return
		shotgun_mag -= 1
		_fire_cooldown = 0.80
		_recoil_offset = 1.0
		add_camera_shake(0.38)
		SaveManager.stats["shots_fired"] += 1
		AudioManager.play_sfx("sfx_shotgun_fire", 1.5, randf_range(0.95, 1.05))
		_flash_muzzle(Color(1.0, 0.72, 0.25), 8.5, 0.12)
		weapon_fired_shotgun.emit(origin, dir, is_focusing)
		if shotgun_mag == 0 and shotgun_reserve > 0:
			_try_reload_shotgun()
	elif held_item == "flare":
		if flare_ammo <= 0:
			AudioManager.play_sfx("sfx_flashlight_click", -2.0, 0.7)
			return
		flare_ammo -= 1
		_fire_cooldown = 1.15
		_recoil_offset = 0.75
		add_camera_shake(0.24)
		SaveManager.stats["shots_fired"] += 1
		AudioManager.play_sfx("sfx_flare_fire", 1.0, randf_range(0.96, 1.04))
		_flash_muzzle(Color(1.0, 0.16, 0.08), 10.0, 0.22)
		weapon_fired_flare.emit(origin + dir * 0.5, dir)


func _try_reload_shotgun() -> void:
	if is_reloading or shotgun_mag >= shotgun_max_mag or shotgun_reserve <= 0:
		return
	is_reloading = true
	reload_timer = reload_duration
	_reload_click_stage = 0
	AudioManager.play_sfx("sfx_box_pickup", -2.0, 1.25)


func _flash_muzzle(col: Color, energy: float, dur: float) -> void:
	muzzle_light.light_color = col
	muzzle_light.light_energy = energy
	var tw := create_tween()
	tw.tween_property(muzzle_light, "light_energy", 0.0, dur)


func _make_vm_box(sz: Vector3, pos: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.65
	mi.material_override = m
	mi.position = pos
	return mi


func _make_vm_cyl(rad: float, h: float, pos: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad
	cm.height = h
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.5
	mi.material_override = m
	mi.position = pos
	return mi
