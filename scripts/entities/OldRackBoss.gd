class_name OldRackBoss
extends CharacterBody3D

signal hp_changed(current_hp: float, max_hp: float, phase: int)
signal phase_changed(new_phase: int)
signal ambush_triggered
signal boss_defeated

enum State {
	HIDDEN,
	SIGHTING_IDLE,
	SIGHTING_WALK,
	COMBAT_STALK,
	COMBAT_TELEGRAPH,
	COMBAT_CHARGE,
	COMBAT_LEAP,
	COMBAT_SHADOW_VANISH,
	COMBAT_RECOVER,
	COMBAT_STUNNED,
	DEAD
}

var state: State = State.HIDDEN
var hp: float = 620.0
var max_hp: float = 620.0
var phase: int = 1
var is_burning: bool = false
var burn_timer: float = 0.0
var dazed_bonus_mult: float = 1.0

var _target_player: PlayerController = null
var _state_timer: float = 0.0
var _charge_dir: Vector3 = Vector3.FORWARD
var _charge_hit_player: bool = false
var _combo_charges_left: int = 0
var _attack_cooldown: float = 0.85
var _leap_cooldown: float = 4.5
var _ambush_cooldown: float = 11.0
var _wall_slide_dir: float = 1.0
var _sight_waypoints: Array[Vector3] = []
var _sight_wp_idx: int = 0
var _sight_speed: float = 3.2
var _sight_done_cb: Callable = Callable()

# Procedural PS1 Articulated Rig
var _rig: Node3D
var _torso: Node3D
var _head_pivot: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _eye_l_mat: StandardMaterial3D
var _eye_r_mat: StandardMaterial3D
var _eye_light: OmniLight3D
var _burn_light: OmniLight3D
var _anim_t: float = 0.0
var _hurt_flash_t: float = 0.0
var _hide_mat: StandardMaterial3D


func setup(tex_hide: Texture2D, tex_bone: Texture2D) -> void:
	name = "OldRackBoss"
	collision_layer = 8 # Dedicated boss hurtbox/body layer
	collision_mask = 1  # Collides with solid walls/pumps

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.58
	cap.height = 2.45
	cs.shape = cap
	cs.position.y = 1.25
	add_child(cs)

	_build_stag_rig(tex_hide, tex_bone)
	set_hidden_mode()


func _build_stag_rig(tex_hide: Texture2D, tex_bone: Texture2D) -> void:
	_rig = Node3D.new()
	add_child(_rig)

	_hide_mat = StandardMaterial3D.new()
	_hide_mat.albedo_color = Color(0.75, 0.72, 0.68)
	if tex_hide:
		_hide_mat.albedo_texture = tex_hide
		_hide_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_hide_mat.roughness = 0.92

	var bone_mat := StandardMaterial3D.new()
	bone_mat.albedo_color = Color(0.95, 0.92, 0.85)
	if tex_bone:
		bone_mat.albedo_texture = tex_bone
		bone_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bone_mat.roughness = 0.72

	var hoof_mat := StandardMaterial3D.new()
	hoof_mat.albedo_color = Color(0.08, 0.07, 0.07)
	hoof_mat.roughness = 0.45

	var wire_mat := StandardMaterial3D.new()
	wire_mat.albedo_color = Color(0.45, 0.16, 0.08)
	wire_mat.metallic = 0.65
	wire_mat.roughness = 0.55

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.05, 0.04, 0.04)
	dark_mat.roughness = 0.9

	# Gaunt Digitigrade Sculpted Legs (tapered sinewy muscles + bony hocks + split cloven hooves!)
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.21, 1.18, 0)
		var thigh := _taper_cyl(0.105, 0.068, 0.60, Vector3(0, -0.26, 0.06), _hide_mat)
		thigh.rotation_degrees.x = -16.0
		leg.add_child(thigh)
		# Bony reverse-angled hock joint
		leg.add_child(_sph(0.068, Vector3(0, -0.54, -0.02), Vector3(0.85, 1.0, 1.1), _hide_mat))
		var shin := _taper_cyl(0.060, 0.036, 0.56, Vector3(0, -0.82, -0.04), _hide_mat)
		shin.rotation_degrees.x = 10.0
		leg.add_child(shin)
		# Split dual cloven deer hooves!
		leg.add_child(_box(Vector3(0.062, 0.14, 0.20), Vector3(-0.042, -1.10, 0.04), hoof_mat))
		leg.add_child(_box(Vector3(0.062, 0.14, 0.20), Vector3(0.042, -1.10, 0.04), hoof_mat))
		_rig.add_child(leg)
		if side < 0.0:
			_leg_l = leg
		else:
			_leg_r = leg

	# Hunched Gaunt Ribcage, Narrow Pelvis & Spinal Vertebrae Ridge
	_torso = Node3D.new()
	_torso.position = Vector3(0, 1.2, 0)
	_rig.add_child(_torso)
	var waist := _taper_cyl(0.18, 0.14, 0.42, Vector3(0, 0.18, 0.0), _hide_mat)
	waist.scale = Vector3(1.0, 1.0, 0.72)
	_torso.add_child(waist)
	var ribcage := _taper_cyl(0.29, 0.17, 0.56, Vector3(0, 0.58, 0.05), _hide_mat)
	ribcage.scale = Vector3(1.05, 1.0, 0.76)
	ribcage.rotation_degrees.x = 12.0
	_torso.add_child(ribcage)
	# Hunched matted shoulder hump & scapula
	_torso.add_child(_sph(0.28, Vector3(0, 0.88, 0.08), Vector3(1.25, 0.65, 0.85), _hide_mat))
	# Protruding curved pale bone ribs & knobby dorsal spine vertebrae!
	for r in range(4):
		var rib := _taper_cyl(0.21 + r * 0.015, 0.21 + r * 0.015, 0.032, Vector3(0, 0.26 + r * 0.12, 0.06), bone_mat)
		rib.scale = Vector3(1.12, 1.0, 0.82)
		_torso.add_child(rib)
	for v in range(5):
		_torso.add_child(_sph(0.045, Vector3(0, 0.24 + v * 0.14, -0.14 - v * 0.01), Vector3(0.7, 0.9, 1.4), bone_mat))

	# Unnaturally Long Sinewy Hanging Forelimbs with Gnarled Claws
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.36, 0.86, 0.08)
		arm.rotation_degrees.z = side * 7.0
		arm.add_child(_sph(0.085, Vector3(0, -0.02, 0), Vector3.ONE, _hide_mat))
		arm.add_child(_taper_cyl(0.068, 0.046, 0.52, Vector3(0, -0.26, 0.02), _hide_mat))
		arm.add_child(_sph(0.052, Vector3(0, -0.52, 0.02), Vector3.ONE, _hide_mat))
		var fore := _taper_cyl(0.046, 0.032, 0.52, Vector3(0, -0.78, 0.08), _hide_mat)
		fore.rotation_degrees.x = -14.0
		arm.add_child(fore)
		# Three wicked curved black bone claws at end of hand!
		for cl: float in [-0.045, 0.0, 0.045]:
			var claw := _taper_cyl(0.014, 0.003, 0.20, Vector3(cl, -1.08, 0.16), hoof_mat)
			claw.rotation_degrees.x = 24.0
			arm.add_child(claw)
		_torso.add_child(arm)
		if side < 0.0:
			_arm_l = arm
		else:
			_arm_r = arm

	# Long Sinewy Neck + Elongated Sculpted Cervid Skull Head
	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0, 1.02, 0.16)
	_torso.add_child(_head_pivot)
	var neck := _taper_cyl(0.095, 0.125, 0.42, Vector3(0, 0.16, 0.04), _hide_mat)
	neck.rotation_degrees.x = 14.0
	_head_pivot.add_child(neck)

	# Sculpted Skull Cranium & Tapered Long Snout + Nasal Cavity
	_head_pivot.add_child(_sph(0.165, Vector3(0, 0.39, 0.12), Vector3(0.88, 0.88, 1.22), bone_mat))
	var snout := _taper_cyl(0.058, 0.112, 0.46, Vector3(0, 0.31, 0.42), bone_mat)
	snout.rotation_degrees.x = 96.0
	snout.scale = Vector3(0.85, 1.0, 0.72)
	_head_pivot.add_child(snout)
	# Dark Hollow Jaw & Gaping Mouth with Jagged Pale Teeth
	var jaw := _taper_cyl(0.048, 0.088, 0.36, Vector3(0, 0.20, 0.36), dark_mat)
	jaw.rotation_degrees.x = 104.0
	_head_pivot.add_child(jaw)
	for tz: float in [0.28, 0.36, 0.44]:
		for tx: float in [-0.048, 0.048]:
			_head_pivot.add_child(_taper_cyl(0.010, 0.003, 0.055, Vector3(tx, 0.24, tz), bone_mat))

	# Large Tapered Pointed Deer Ears
	for side: float in [-1.0, 1.0]:
		var ear := _taper_cyl(0.015, 0.068, 0.28, Vector3(side * 0.22, 0.48, 0.04), _hide_mat)
		ear.rotation_degrees = Vector3(-12.0, 0.0, -side * 58.0)
		ear.scale = Vector3(1.0, 1.0, 0.35)
		_head_pivot.add_child(ear)

	# Deep Dark Eye Sockets + Piercing Glowing Pale-Amber Eyes!
	_eye_l_mat = _eye_mat(Color(1.0, 0.88, 0.36), 4.0)
	_eye_r_mat = _eye_mat(Color(1.0, 0.88, 0.36), 4.0)
	for side: float in [-1.0, 1.0]:
		_head_pivot.add_child(_sph(0.056, Vector3(side * 0.105, 0.39, 0.26), Vector3(0.8, 0.75, 0.8), dark_mat))
		_head_pivot.add_child(_sph(0.032, Vector3(side * 0.108, 0.39, 0.295), Vector3(1.0, 0.85, 1.0), _eye_l_mat if side < 0 else _eye_r_mat))

	_eye_light = OmniLight3D.new()
	_eye_light.light_color = Color(1.0, 0.82, 0.35)
	_eye_light.light_energy = 0.75
	_eye_light.omni_range = 4.2
	_eye_light.position = Vector3(0, 0.40, 0.42)
	_head_pivot.add_child(_eye_light)

	# MASSIVE ORGANIC CURVED ASYMMETRIC ANTLER CROWN + COILED BARBED WIRE!
	for side: float in [-1.0, 1.0]:
		var b1 := _taper_cyl(0.030, 0.046, 0.56, Vector3(side * 0.24, 0.68, 0.06), bone_mat)
		b1.rotation_degrees = Vector3(-16.0, 0.0, -side * 42.0)
		_head_pivot.add_child(b1)

		var b2 := _taper_cyl(0.022, 0.030, 0.58, Vector3(side * 0.54, 1.04, 0.08), bone_mat)
		b2.rotation_degrees = Vector3(10.0, 0.0, -side * 22.0)
		_head_pivot.add_child(b2)

		var b3 := _taper_cyl(0.008, 0.022, 0.52, Vector3(side * 0.66, 1.44, 0.18), bone_mat)
		b3.rotation_degrees = Vector3(24.0, 0.0, side * 12.0)
		_head_pivot.add_child(b3)

		# Brow tine + Royal tines jutting forward & upward
		var t1 := _taper_cyl(0.006, 0.020, 0.42, Vector3(side * 0.26, 0.84, 0.28), bone_mat)
		t1.rotation_degrees = Vector3(48.0, 0.0, -side * 14.0)
		_head_pivot.add_child(t1)

		var t2 := _taper_cyl(0.006, 0.018, 0.48, Vector3(side * 0.48, 1.18, 0.28), bone_mat)
		t2.rotation_degrees = Vector3(34.0, 0.0, -side * 16.0)
		_head_pivot.add_child(t2)

		var t3 := _taper_cyl(0.005, 0.016, 0.42, Vector3(side * 0.64, 1.26, -0.08), bone_mat)
		t3.rotation_degrees = Vector3(-28.0, 0.0, -side * 46.0)
		_head_pivot.add_child(t3)

		# Coiled rusted barbed wire wrapped between the beams!
		for w in range(2):
			var wire := _box(Vector3(0.46, 0.018, 0.018), Vector3(side * (0.36 + w * 0.14), 0.90 + w * 0.24, 0.14), wire_mat)
			wire.rotation_degrees = Vector3(16.0 * (w + 1), side * 24.0, -side * 28.0)
			_head_pivot.add_child(wire)

	# Burn fire glow light (lights up brightly when hit by Flare / Gas Trap!)
	_burn_light = OmniLight3D.new()
	_burn_light.light_color = Color(1.0, 0.42, 0.08)
	_burn_light.light_energy = 0.0
	_burn_light.omni_range = 10.0
	_burn_light.position = Vector3(0, 1.6, 0.2)
	_rig.add_child(_burn_light)


func set_hidden_mode() -> void:
	state = State.HIDDEN
	visible = false
	global_position = Vector3(0, -30, 0)
	velocity = Vector3.ZERO
	is_burning = false
	burn_timer = 0.0
	_burn_light.light_energy = 0.0
	_rig.rotation = Vector3.ZERO


func show_sighting_idle(pos: Vector3, look_at_pos: Vector3, eerie_tilt_deg: float = 18.0) -> void:
	state = State.SIGHTING_IDLE
	visible = true
	_rig.rotation = Vector3.ZERO
	global_position = pos
	var d := look_at_pos - pos
	d.y = 0.0
	if d.length_squared() > 0.01:
		rotation.y = atan2(d.x, d.z)
	_head_pivot.rotation_degrees = Vector3(0, 0, eerie_tilt_deg)
	_set_eye_color(Color(1.0, 0.88, 0.36), 3.8)


func start_sighting_walk(waypoints: Array, speed: float, on_done: Callable = Callable()) -> void:
	if waypoints.is_empty():
		return
	state = State.SIGHTING_WALK
	visible = true
	_rig.rotation = Vector3.ZERO
	global_position = waypoints[0]
	_sight_waypoints.clear()
	for i in range(1, waypoints.size()):
		_sight_waypoints.append(waypoints[i])
	_sight_wp_idx = 0
	_sight_speed = speed
	_sight_done_cb = on_done
	_head_pivot.rotation_degrees = Vector3(0, 0, 10.0)


func start_boss_fight(player: PlayerController, spawn_pos: Vector3) -> void:
	_target_player = player
	hp = max_hp
	phase = 1
	is_burning = false
	burn_timer = 0.0
	dazed_bonus_mult = 1.0
	_combo_charges_left = 0
	_attack_cooldown = 0.85
	_leap_cooldown = 3.8
	_ambush_cooldown = 10.0
	visible = true
	_rig.rotation = Vector3.ZERO
	_head_pivot.rotation_degrees = Vector3.ZERO
	global_position = spawn_pos
	velocity = Vector3.ZERO
	state = State.COMBAT_STALK
	_state_timer = 1.65
	_set_eye_color(Color(1.0, 0.85, 0.32), 4.4)
	hp_changed.emit(hp, max_hp, phase)
	AudioManager.play_sfx_3d("sfx_stag_bugle", global_position, 4.5, 0.90, 75.0)


func apply_damage(amount: float, stun_sec: float = 0.0, ignite_sec: float = 0.0) -> void:
	if state == State.DEAD or state == State.HIDDEN or state == State.SIGHTING_IDLE or state == State.SIGHTING_WALK or state == State.COMBAT_SHADOW_VANISH:
		return
	var dmg := amount * dazed_bonus_mult
	hp = maxf(0.0, hp - dmg)
	_hurt_flash_t = 0.14

	if ignite_sec > 0.0:
		is_burning = true
		burn_timer = maxf(burn_timer, ignite_sec)

	# Only major heavy tactical hits (gasoline explosion, floodlight flash, direct flare) can stun Old Rack!
	if stun_sec > 0.0 and state != State.DEAD:
		state = State.COMBAT_STUNNED
		_combo_charges_left = 0
		_state_timer = maxf(_state_timer, stun_sec)
		velocity = Vector3.ZERO
		AudioManager.play_sfx_3d("sfx_stag_bugle", global_position, 2.5, 1.24, 60.0)

	# Check phase thresholds!
	var ratio := hp / max_hp
	if phase == 1 and ratio <= 0.68 and hp > 0.0:
		phase = 2
		_ambush_cooldown = 3.0
		_set_eye_color(Color(1.0, 0.52, 0.14), 5.2)
		phase_changed.emit(2)
		AudioManager.play_sfx_3d("sfx_stag_bugle", global_position, 4.5, 0.84, 75.0)
	elif phase == 2 and ratio <= 0.35 and hp > 0.0:
		phase = 3
		_ambush_cooldown = 2.0
		_set_eye_color(Color(1.0, 0.10, 0.08), 6.8)
		phase_changed.emit(3)
		AudioManager.play_sfx_3d("sfx_stag_bugle", global_position, 5.5, 0.74, 80.0)

	hp_changed.emit(hp, max_hp, phase)

	if hp <= 0.0:
		_enter_death()


func apply_floodlight_daze(duration: float = 4.0) -> void:
	if state == State.DEAD or state == State.HIDDEN:
		return
	visible = true
	state = State.COMBAT_STUNNED
	_combo_charges_left = 0
	_state_timer = duration
	dazed_bonus_mult = 1.65
	velocity = Vector3.ZERO
	AudioManager.play_sfx_3d("sfx_stag_bugle", global_position, 4.5, 1.32, 65.0)


func _enter_death() -> void:
	state = State.DEAD
	visible = true
	velocity = Vector3.ZERO
	is_burning = false
	_burn_light.light_energy = 0.0
	_set_eye_color(Color(0.12, 0.05, 0.05), 0.1)
	AudioManager.play_sfx_3d("sfx_stag_bugle", global_position, 4.5, 0.58, 70.0)
	var tw := create_tween()
	tw.tween_property(_rig, "rotation_degrees:z", 86.0, 1.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	boss_defeated.emit()


func _physics_process(delta: float) -> void:
	if state == State.HIDDEN or state == State.DEAD:
		return

	# Hurt flash visual feedback
	if _hurt_flash_t > 0.0:
		_hurt_flash_t -= delta
		_hide_mat.emission_enabled = true
		_hide_mat.emission = Color(0.95, 0.24, 0.16)
		_hide_mat.emission_energy_multiplier = 1.6
	else:
		_hide_mat.emission_enabled = false

	# Burning DoT from Flares or Gasoline Puddle Trap
	if is_burning:
		burn_timer -= delta
		_burn_light.light_energy = 5.0 + sin(Time.get_ticks_msec() * 0.03) * 1.8
		hp = maxf(1.0, hp - delta * 10.5)
		hp_changed.emit(hp, max_hp, phase)
		if burn_timer <= 0.0:
			is_burning = false
			_burn_light.light_energy = 0.0

	if state == State.SIGHTING_IDLE:
		_anim_t += delta * 1.6
		_torso.position.y = 1.2 + sin(_anim_t) * 0.03
		return

	if state == State.SIGHTING_WALK:
		_tick_sighting_walk(delta)
		return

	# --- HARDCORE 3-PHASE NIGHT 7 COMBAT AI ---
	if _target_player == null:
		return

	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_leap_cooldown = maxf(0.0, _leap_cooldown - delta)
	_ambush_cooldown = maxf(0.0, _ambush_cooldown - delta)

	var to_player := _target_player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	var dir_to_player := to_player / maxf(dist, 0.001)

	match state:
		State.COMBAT_STALK:
			var move_spd := 5.2 if phase == 1 else (5.9 if phase == 2 else 6.6)
			var side_dir := Vector3(-dir_to_player.z, 0, dir_to_player.x)
			var steer_weight := sin(_anim_t * 0.72) * 0.36
			if is_on_wall():
				steer_weight = _wall_slide_dir * 1.25
			else:
				if randf() < delta * 0.6:
					_wall_slide_dir = -_wall_slide_dir
			var move_v := (dir_to_player + side_dir * steer_weight).normalized() * move_spd
			velocity.x = move_v.x
			velocity.z = move_v.z
			velocity.y = -9.8
			rotation.y = lerp_angle(rotation.y, atan2(dir_to_player.x, dir_to_player.z), clampf(delta * 7.5, 0.0, 1.0))
			move_and_slide()
			_animate_gait(delta, 8.2 if phase == 1 else (9.6 if phase == 2 else 11.0))

			# Close antler/claw swipe if Old Rack reaches you
			if dist < 2.35 and _attack_cooldown <= 0.0:
				_attack_cooldown = 1.20 if phase < 3 else 0.95
				var swipe_dmg := 20.0 if phase < 3 else 24.0
				_target_player.take_damage(swipe_dmg, dir_to_player)
				AudioManager.play_sfx_3d("sfx_antler_scrape", global_position, 3.0, 1.15)
				state = State.COMBAT_RECOVER
				_state_timer = 0.68 if phase < 3 else 0.50
				return

			# Phase 2 & 3 Fog Ambush: eerie vanish & flank (fair cooldown & warning distance!)
			if phase >= 2 and _ambush_cooldown <= 0.0 and dist > 10.5 and not is_burning:
				_ambush_cooldown = 15.5 if phase == 2 else 12.0
				state = State.COMBAT_SHADOW_VANISH
				_state_timer = 1.20 if phase == 2 else 1.00
				visible = false
				velocity = Vector3.ZERO
				AudioManager.play_sfx_3d("sfx_antler_scrape", global_position, 3.0, 0.72, 70.0)
				return

			# Predatory lunge at mid-close range (fair speed & dodgeable!)
			if _leap_cooldown <= 0.0 and dist >= 4.6 and dist <= 9.8:
				_leap_cooldown = 6.8 if phase == 1 else (5.5 if phase == 2 else 4.2)
				state = State.COMBAT_LEAP
				_state_timer = 0.52
				_charge_hit_player = false
				var lead := Vector3(_target_player.velocity.x, 0.0, _target_player.velocity.z) * 0.14
				var aim := (_target_player.global_position + lead) - global_position
				aim.y = 0.0
				_charge_dir = aim.normalized() if aim.length_squared() > 0.04 else dir_to_player
				rotation.y = atan2(_charge_dir.x, _charge_dir.z)
				AudioManager.play_sfx_3d("sfx_stag_charge", global_position, 3.5, 1.25, 60.0)
				return

			# Telegraph a fair dodgeable antler charge!
			_state_timer -= delta
			if _state_timer <= 0.0 and dist > 4.0 and dist < 28.0:
				_begin_charge_telegraph(dir_to_player, true)

		State.COMBAT_LEAP:
			var leap_spd := 13.5 if phase == 1 else (14.6 if phase == 2 else 15.6)
			velocity.x = _charge_dir.x * leap_spd
			velocity.z = _charge_dir.z * leap_spd
			velocity.y = -9.8
			_torso.rotation_degrees.x = 24.0
			_arm_l.rotation_degrees.x = -68.0
			_arm_r.rotation_degrees.x = -68.0
			move_and_slide()
			if not _charge_hit_player and dist < 2.25:
				_charge_hit_player = true
				_target_player.take_damage(22.0 if phase < 3 else 26.0, _charge_dir)
				AudioManager.play_sfx_3d("sfx_antler_scrape", global_position, 3.5, 1.25)
				state = State.COMBAT_RECOVER
				_state_timer = 0.65 if phase < 3 else 0.48
				return
			_state_timer -= delta
			if _state_timer <= 0.0 or is_on_wall():
				state = State.COMBAT_RECOVER
				_state_timer = 0.55 if phase < 3 else 0.40

		State.COMBAT_SHADOW_VANISH:
			_state_timer -= delta
			if _state_timer <= 0.0:
				var ppos := _target_player.global_position
				var p_fwd := -_target_player.global_transform.basis.z
				p_fwd.y = 0.0
				p_fwd = p_fwd.normalized() if p_fwd.length_squared() > 0.01 else Vector3.FORWARD
				var p_side := Vector3(-p_fwd.z, 0.0, p_fwd.x) * (1.0 if randf() > 0.5 else -1.0)
				var raw_spot := ppos - p_fwd * randf_range(12.5, 15.5) + p_side * randf_range(6.5, 10.0)
				raw_spot.x = clampf(raw_spot.x, -18.5, 18.5)
				raw_spot.z = clampf(raw_spot.z, 8.2, 26.5)
				raw_spot.y = 0.0
				for px: float in [-4.8, 4.8]:
					if Vector2(raw_spot.x - px, raw_spot.z - 14.5).length() < 3.0:
						raw_spot.z = 21.5
				global_position = raw_spot
				visible = true
				var d := ppos - global_position
				d.y = 0.0
				var aim_dir := d.normalized() if d.length_squared() > 0.01 else Vector3.FORWARD
				rotation.y = atan2(aim_dir.x, aim_dir.z)
				ambush_triggered.emit()
				_begin_charge_telegraph(aim_dir, true)

		State.COMBAT_TELEGRAPH:
			# Locks direction cleanly slightly before launch so timely sprint/bhop ALWAYS dodges!
			var lead := Vector3(_target_player.velocity.x, 0.0, _target_player.velocity.z) * 0.14
			var predicted := (_target_player.global_position + lead) - global_position
			predicted.y = 0.0
			if _state_timer > 0.22:
				_charge_dir = predicted.normalized() if predicted.length_squared() > 0.04 else dir_to_player
				rotation.y = lerp_angle(rotation.y, atan2(_charge_dir.x, _charge_dir.z), clampf(delta * 10.0, 0.0, 1.0))
			_torso.rotation_degrees.x = lerpf(_torso.rotation_degrees.x, 36.0, clampf(delta * 10.0, 0.0, 1.0))
			_head_pivot.rotation_degrees.x = lerpf(_head_pivot.rotation_degrees.x, 34.0, clampf(delta * 10.0, 0.0, 1.0))
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.COMBAT_CHARGE
				_state_timer = 1.20 if phase < 3 else 1.15
				AudioManager.play_sfx_3d("sfx_stag_charge", global_position, 4.0, 1.05 if phase < 3 else 1.18, 65.0)

		State.COMBAT_CHARGE:
			var spd := 15.8 if phase == 1 else (17.5 if phase == 2 else 19.2)
			# Light steering only — clean side-sprint or bunny hop reliably evades the antlers!
			_charge_dir = _charge_dir.lerp(dir_to_player, clampf(delta * (0.28 if phase < 3 else 0.45), 0.0, 1.0)).normalized()
			rotation.y = lerp_angle(rotation.y, atan2(_charge_dir.x, _charge_dir.z), clampf(delta * 10.0, 0.0, 1.0))
			velocity.x = _charge_dir.x * spd
			velocity.z = _charge_dir.z * spd
			velocity.y = -9.8
			move_and_slide()
			_animate_gait(delta, 17.5)

			if not _charge_hit_player and dist < 2.15:
				_charge_hit_player = true
				_combo_charges_left = 0
				var gore_dmg := 28.0 if phase < 3 else 34.0
				_target_player.take_damage(gore_dmg, _charge_dir * 1.2)
				_target_player.add_camera_shake(0.45)
				state = State.COMBAT_RECOVER
				_state_timer = 0.85 if phase < 3 else 0.65
				return

			# Baiting a charge into a Gas Pump or Wall stuns Old Rack for 2.0 seconds!
			if get_slide_collision_count() > 0:
				for i in range(get_slide_collision_count()):
					var col := get_slide_collision(i)
					if absf(col.get_normal().y) < 0.45:
						AudioManager.play_sfx_3d("sfx_door_bang", global_position, 4.5, 0.85, 60.0)
						_target_player.add_camera_shake(0.32)
						_combo_charges_left = 0
						state = State.COMBAT_STUNNED
						_state_timer = 2.0
						velocity = Vector3.ZERO
						return

			_state_timer -= delta
			if _state_timer <= 0.0:
				if _combo_charges_left > 0:
					_combo_charges_left -= 1
					_begin_charge_telegraph(dir_to_player, false)
				else:
					state = State.COMBAT_RECOVER
					_state_timer = 0.72 if phase < 3 else 0.52

		State.COMBAT_RECOVER:
			velocity = Vector3.ZERO
			_torso.rotation_degrees.x = lerpf(_torso.rotation_degrees.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			_head_pivot.rotation_degrees.x = lerpf(_head_pivot.rotation_degrees.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.COMBAT_STALK
				_state_timer = randf_range(1.9, 2.8) if phase == 1 else (randf_range(1.5, 2.3) if phase == 2 else randf_range(1.1, 1.8))

		State.COMBAT_STUNNED:
			velocity = Vector3.ZERO
			_anim_t += delta * 10.0
			_torso.rotation_degrees.x = 20.0
			_head_pivot.rotation_degrees.z = sin(_anim_t) * 24.0
			_state_timer -= delta
			if _state_timer <= 0.0:
				dazed_bonus_mult = 1.0
				_head_pivot.rotation_degrees = Vector3.ZERO
				_torso.rotation_degrees = Vector3.ZERO
				state = State.COMBAT_STALK
				_state_timer = randf_range(1.4, 2.2)


func _begin_charge_telegraph(aim_dir: Vector3, start_new_combo: bool) -> void:
	state = State.COMBAT_TELEGRAPH
	_charge_dir = aim_dir
	_charge_hit_player = false
	velocity = Vector3.ZERO
	if start_new_combo:
		if phase == 1:
			_combo_charges_left = 0
		elif phase == 2:
			_combo_charges_left = 1 if randf() < 0.55 else 0
		else:
			_combo_charges_left = 1
		_state_timer = 0.92 if phase == 1 else (0.78 if phase == 2 else 0.65)
	else:
		_state_timer = 0.62 if phase < 3 else 0.52
	AudioManager.play_sfx_3d("sfx_stag_bugle", global_position, 4.2, 1.08 if phase < 3 else 0.86, 70.0)


func _tick_sighting_walk(delta: float) -> void:
	if _sight_wp_idx >= _sight_waypoints.size():
		state = State.SIGHTING_IDLE
		if _sight_done_cb.is_valid():
			var cb := _sight_done_cb
			_sight_done_cb = Callable()
			cb.call()
		return
	var target := _sight_waypoints[_sight_wp_idx]
	var to_t := target - global_position
	to_t.y = 0.0
	var dist := to_t.length()
	if dist < 0.25:
		_sight_wp_idx += 1
	else:
		var dir := to_t / dist
		global_position += dir * _sight_speed * delta
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 6.0, 0.0, 1.0))
		_animate_gait(delta, 5.8)


func _animate_gait(delta: float, speed_mul: float) -> void:
	_anim_t += delta * speed_mul
	var sw := sin(_anim_t) * 32.0
	_leg_l.rotation_degrees.x = sw
	_leg_r.rotation_degrees.x = -sw
	_arm_l.rotation_degrees.x = -sw * 0.65
	_arm_r.rotation_degrees.x = sw * 0.65
	_torso.position.y = 1.2 + absf(sin(_anim_t)) * 0.09


func _set_eye_color(col: Color, energy: float) -> void:
	_eye_l_mat.albedo_color = col
	_eye_l_mat.emission = col
	_eye_l_mat.emission_energy_multiplier = energy
	_eye_r_mat.albedo_color = col
	_eye_r_mat.emission = col
	_eye_r_mat.emission_energy_multiplier = energy
	_eye_light.light_color = col


func _box(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi


func _cyl(rad: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad * 0.65
	cm.bottom_radius = rad
	cm.height = h
	cm.radial_segments = 6
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	return mi


func _taper_cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 7
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	return mi


func _sph(rad: float, pos: Vector3, scl: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 8
	sm.rings = 5
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	return mi


func _eye_mat(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m
