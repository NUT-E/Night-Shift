class_name CustomerNPC
extends Node3D

signal reached_destination
signal talked_to(customer: CustomerNPC)

# Shared statically cached low-poly PS1 ArrayMeshes (real human proportions, Gouraud-shaded PS1 head!)
static var _mesh_head: ArrayMesh = null
static var _mesh_torso_male: ArrayMesh = null
static var _mesh_torso_female: ArrayMesh = null
static var _mesh_torso_coat: ArrayMesh = null
static var _mesh_pelvis: ArrayMesh = null
static var _mesh_upper_arm: ArrayMesh = null
static var _mesh_forearm: ArrayMesh = null
static var _mesh_hand: ArrayMesh = null
static var _mesh_thigh: ArrayMesh = null
static var _mesh_shin: ArrayMesh = null
static var _mesh_boot: ArrayMesh = null
static var _mesh_cap: ArrayMesh = null
static var _mesh_cop_hat: ArrayMesh = null
static var _mesh_beanie: ArrayMesh = null
static var _mesh_long_hair: ArrayMesh = null

var customer_id: String = ""
var display_name: String = "Customer"
var is_drunk: bool = false
var basket_items: Array = []
var needs_gas: bool = false
var gas_pump_id: int = 1
var gas_dollars: float = 0.0
var gas_completed: bool = false
var paid_at_register: bool = false
var dialogue_stage: int = 0

var _waypoints: Array[Vector3] = []
var _wp_idx: int = 0
var _walk_speed: float = 2.55
var _moving: bool = false
var _walk_t: float = 0.0
var _idle_t: float = 0.0
var _look_target: Node3D = null

var _body_root: Node3D
var _torso_pivot: Node3D
var _head_node: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _forearm_l: Node3D
var _forearm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _shin_l: Node3D
var _shin_r: Node3D
var _interactable: Interactable


func setup(cfg: Dictionary, _tex_flannel: Texture2D = null) -> void:
	_ensure_shared_meshes()

	customer_id = cfg.get("id", "cust")
	display_name = cfg.get("name", "Customer")
	is_drunk = cfg.get("drunk", false)
	needs_gas = cfg.get("needs_gas", false)
	gas_pump_id = cfg.get("pump_id", 1)
	gas_dollars = cfg.get("gas_dollars", 0.0)
	basket_items = []
	for item in cfg.get("items", []):
		basket_items.append(item)

	var shirt_col: Color = cfg.get("shirt_color", Color(0.32, 0.38, 0.46))
	var pants_col: Color = cfg.get("pants_color", Color(0.20, 0.24, 0.32))
	var skin_col: Color  = cfg.get("skin_color", Color(0.75, 0.60, 0.49))
	var hat_type: String = cfg.get("hat", "none")
	var use_flannel: bool = cfg.get("flannel", false)
	var is_female := (hat_type == "hair_long")
	var is_cop := (hat_type == "cop")
	var is_caleb := (customer_id == "n6_caleb")

	var face_name := "tex_face_young"
	if is_drunk:
		face_name = "tex_face_drunk"
	elif is_female:
		face_name = "tex_face_woman"
	elif is_cop:
		face_name = "tex_face_cop"
	elif is_caleb:
		face_name = "tex_face_caleb"
	elif customer_id.contains("dale") or customer_id.contains("gus"):
		face_name = "tex_face_trucker"

	var face_tex := _load_tex(face_name)
	var hair_tex := _load_tex("tex_hair_strands")
	var pants_tex := _load_tex("tex_outfit_pants")

	var outfit_tex: Texture2D
	var outfit_tint := shirt_col.lightened(0.18)
	if is_cop:
		outfit_tex = _load_tex("tex_outfit_cop")
		outfit_tint = Color.WHITE
	elif is_caleb:
		outfit_tex = _load_tex("tex_outfit_coat")
		outfit_tint = Color.WHITE
	elif use_flannel:
		outfit_tex = _load_tex("tex_outfit_flannel")
		outfit_tint = Color(0.95, 0.92, 0.92)
	else:
		outfit_tex = _load_tex("tex_outfit_jacket")

	var torso_mat := _tex_mat(outfit_tex, outfit_tint, 0.92)
	var sleeve_col := Color(0.56, 0.48, 0.34) if is_cop else (Color(0.18, 0.18, 0.16) if is_caleb else (Color(0.50, 0.13, 0.11) if use_flannel else shirt_col))
	var sleeve_mat := _tex_mat(_load_tex("tex_outfit_flannel") if use_flannel else pants_tex, sleeve_col.lightened(0.12), 0.92)
	var pants_mat := _tex_mat(pants_tex, pants_col.lightened(0.24), 0.94)
	var boot_mat := _flat_mat(Color(0.10, 0.08, 0.07), 0.86)
	var skin_mat := _flat_mat(Color(0.56, 0.55, 0.51) if is_caleb else skin_col, 0.86)
	var hair_col := Color(0.14, 0.09, 0.06) if is_female else (Color(0.32, 0.32, 0.30) if is_caleb else Color(0.18, 0.13, 0.10))
	var hair_mat := _tex_mat(hair_tex, hair_col, 0.94)
	var face_mat := _tex_mat(face_tex, Color.WHITE, 0.88)

	_body_root = Node3D.new()
	if is_female:
		_body_root.scale = Vector3(0.93, 0.94, 0.93)
	elif is_caleb:
		_body_root.scale = Vector3(0.94, 1.02, 0.95)
	add_child(_body_root)

	# --- 1. PELVIS & ARTICULATED TROUSER LEGS + SCULPTED BOOTS ---
	var pelvis_mi := MeshInstance3D.new()
	pelvis_mi.mesh = _mesh_pelvis
	pelvis_mi.material_override = pants_mat
	pelvis_mi.position = Vector3(0.0, 0.88, 0.0)
	_body_root.add_child(pelvis_mi)

	var hip_x := 0.090 if is_female else 0.096
	var leg_l_pair := _build_leg(Vector3(-hip_x, 0.88, 0.0), pants_mat, boot_mat)
	_leg_l = leg_l_pair[0]; _shin_l = leg_l_pair[1]
	_body_root.add_child(_leg_l)

	var leg_r_pair := _build_leg(Vector3(hip_x, 0.88, 0.0), pants_mat, boot_mat)
	_leg_r = leg_r_pair[0]; _shin_r = leg_r_pair[1]
	_body_root.add_child(_leg_r)

	# --- 2. SINGLE COHESIVE SCULPTED PS1 JACKET/UNIFORM TORSO ---
	_torso_pivot = Node3D.new()
	_torso_pivot.position = Vector3(0.0, 0.95, 0.0)
	_body_root.add_child(_torso_pivot)

	var torso_mi := MeshInstance3D.new()
	torso_mi.mesh = _mesh_torso_coat if is_caleb else (_mesh_torso_female if is_female else _mesh_torso_male)
	torso_mi.material_override = torso_mat
	_torso_pivot.add_child(torso_mi)

	# --- 3. SEAMLESS ROUND-CAPPED PS1 ARMS & HANDS (tucked flush into torso shoulder line!) ---
	var sh_x := 0.156 if is_female else 0.174
	var arm_l_pair := _build_arm(Vector3(-sh_x, 0.408, -0.004), sleeve_mat, skin_mat, -1.0)
	_arm_l = arm_l_pair[0]; _forearm_l = arm_l_pair[1]
	_torso_pivot.add_child(_arm_l)

	var arm_r_pair := _build_arm(Vector3(sh_x, 0.408, -0.004), sleeve_mat, skin_mat, 1.0)
	_arm_r = arm_r_pair[0]; _forearm_r = arm_r_pair[1]
	_torso_pivot.add_child(_arm_r)

	# --- 4. PROPERLY PROPORTIONED SILENT HILL 1 / FEARS TO FATHOM HEAD (NO GIRAFFE NECK!) ---
	_head_node = Node3D.new()
	_head_node.position = Vector3(0.0, 0.515, 0.008)
	_torso_pivot.add_child(_head_node)

	# Short realistic anatomical neck tucked into jacket collar!
	var neck_mi := MeshInstance3D.new()
	var ncm := CylinderMesh.new()
	ncm.top_radius = 0.048; ncm.bottom_radius = 0.056; ncm.height = 0.072; ncm.radial_segments = 8
	neck_mi.mesh = ncm
	neck_mi.material_override = skin_mat
	neck_mi.position = Vector3(0.0, 0.032, -0.006)
	_head_node.add_child(neck_mi)

	# Unified 2-surface Gouraud-shaded PS1 head (real 1:7.5 human scale!)
	var head_mi := MeshInstance3D.new()
	head_mi.mesh = _mesh_head
	head_mi.set_surface_override_material(0, face_mat)
	head_mi.set_surface_override_material(1, hair_mat)
	head_mi.position = Vector3(0.0, 0.162, 0.008)
	if is_female:
		head_mi.scale = Vector3(0.95, 0.98, 0.96)
	elif is_caleb:
		head_mi.scale = Vector3(0.94, 1.04, 0.98)
	_head_node.add_child(head_mi)

	# Tailored snug headwear / hair matching the exact head proportions!
	match hat_type:
		"cap":
			var cap_col := Color(0.52, 0.11, 0.10) if is_drunk else Color(0.16, 0.22, 0.30)
			var cap_mi := MeshInstance3D.new()
			cap_mi.mesh = _mesh_cap
			cap_mi.material_override = _tex_mat(pants_tex, cap_col.lightened(0.25), 0.92)
			cap_mi.position = Vector3(0.0, 0.162, 0.008)
			_head_node.add_child(cap_mi)
		"cop":
			var cop_mi := MeshInstance3D.new()
			cop_mi.mesh = _mesh_cop_hat
			cop_mi.set_surface_override_material(0, _flat_mat(Color(0.24, 0.21, 0.15), 0.90))
			cop_mi.set_surface_override_material(1, _flat_mat(Color(0.09, 0.08, 0.07), 0.72))
			cop_mi.position = Vector3(0.0, 0.162, 0.008)
			_head_node.add_child(cop_mi)
		"beanie":
			var b_mi := MeshInstance3D.new()
			b_mi.mesh = _mesh_beanie
			b_mi.material_override = _tex_mat(pants_tex, Color(0.22, 0.24, 0.28), 0.96)
			b_mi.position = Vector3(0.0, 0.162, 0.008)
			_head_node.add_child(b_mi)
		"hair_long":
			var lh_mi := MeshInstance3D.new()
			lh_mi.mesh = _mesh_long_hair
			lh_mi.material_override = hair_mat
			lh_mi.position = Vector3(0.0, 0.162, 0.008)
			_head_node.add_child(lh_mi)

	# Subtle unsettling forward hunch for Old Man Caleb (with dark battered drifter fedora hat!)
	if is_caleb:
		var ch_mi := MeshInstance3D.new()
		ch_mi.mesh = _mesh_cop_hat
		ch_mi.set_surface_override_material(0, _flat_mat(Color(0.11, 0.11, 0.10), 0.94))
		ch_mi.set_surface_override_material(1, _flat_mat(Color(0.06, 0.06, 0.05), 0.85))
		ch_mi.position = Vector3(0.0, 0.158, 0.006)
		ch_mi.scale = Vector3(0.86, 0.84, 0.90)
		ch_mi.rotation_degrees.x = 6.0
		_head_node.add_child(ch_mi)
		_torso_pivot.rotation_degrees.x = 7.5
		_head_node.rotation_degrees.x = -5.0

	_interactable = Interactable.new()
	_interactable.interaction_id = "npc_" + customer_id
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.95, 1.95, 0.95)
	cs.shape = sh
	cs.position.y = 0.98
	_interactable.add_child(cs)
	_interactable.custom_prompt_callable = _get_prompt
	_interactable.interacted.connect(func(_p): talked_to.emit(self))
	add_child(_interactable)


func _build_leg(hip_pos: Vector3, pants_mat: Material, boot_mat: Material) -> Array:
	var hip := Node3D.new()
	hip.position = hip_pos
	var thigh := MeshInstance3D.new()
	thigh.mesh = _mesh_thigh
	thigh.material_override = pants_mat
	hip.add_child(thigh)

	var knee := Node3D.new()
	knee.position = Vector3(0.0, -0.44, 0.0)
	hip.add_child(knee)

	var shin := MeshInstance3D.new()
	shin.mesh = _mesh_shin
	shin.material_override = pants_mat
	knee.add_child(shin)

	var boot := MeshInstance3D.new()
	boot.mesh = _mesh_boot
	boot.material_override = boot_mat
	boot.position = Vector3(0.0, -0.44, 0.0)
	knee.add_child(boot)
	return [hip, knee]


func _build_arm(sh_pos: Vector3, sleeve_mat: Material, skin_mat: Material, side: float) -> Array:
	var sh := Node3D.new()
	sh.position = sh_pos
	sh.rotation_degrees.z = side * 6.0
	var ua := MeshInstance3D.new()
	ua.mesh = _mesh_upper_arm
	ua.material_override = sleeve_mat
	sh.add_child(ua)

	var elbow := Node3D.new()
	elbow.position = Vector3(0.0, -0.28, 0.0)
	elbow.rotation_degrees.x = -12.0
	sh.add_child(elbow)

	var fa := MeshInstance3D.new()
	fa.mesh = _mesh_forearm
	fa.material_override = sleeve_mat
	elbow.add_child(fa)

	var hand := MeshInstance3D.new()
	hand.mesh = _mesh_hand
	hand.material_override = skin_mat
	hand.position = Vector3(0.0, -0.26, 0.0)
	elbow.add_child(hand)
	return [sh, elbow]


func set_look_target(target: Node3D) -> void:
	_look_target = target


func walk_along(points: Array, speed: float = 2.55) -> void:
	_waypoints.clear()
	for p in points:
		_waypoints.append(p)
	_wp_idx = 0
	_walk_speed = speed * (0.78 if is_drunk else 1.0)
	_moving = _waypoints.size() > 0


func set_interact_enabled(en: bool) -> void:
	if _interactable:
		_interactable.enabled = en


func get_total_due() -> float:
	var total := 0.0
	for it in basket_items:
		total += float(it.get("price", 0.0))
	if needs_gas and gas_completed:
		total += gas_dollars
	return total


func _get_prompt(_player: Node) -> String:
	if _moving:
		return ""
	if dialogue_stage == 0:
		return "[E] Talk to %s" % display_name
	elif dialogue_stage == 1:
		if needs_gas and not gas_completed:
			return "%s is waiting for $%.0f gas at Pump %d" % [display_name, gas_dollars, gas_pump_id]
		if not paid_at_register:
			return "Ring up %s at the Cash Register" % display_name
		return "[E] Talk to %s" % display_name
	elif dialogue_stage == 2:
		return "[E] Finish Talking with %s" % display_name
	return ""


func _process(delta: float) -> void:
	_idle_t += delta
	if _moving and _wp_idx < _waypoints.size():
		var target := _waypoints[_wp_idx]
		var to_t := target - global_position
		to_t.y = 0.0
		var dist := to_t.length()
		if dist < 0.14:
			_wp_idx += 1
			if _wp_idx >= _waypoints.size():
				_moving = false
				_reset_limbs()
				reached_destination.emit()
		else:
			var dir := to_t / dist
			global_position += dir * _walk_speed * delta
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 7.5, 0.0, 1.0))
			_walk_t += delta * (6.4 if not is_drunk else 4.8)
			var sw := sin(_walk_t) * 24.0
			_leg_l.rotation_degrees.x = sw
			_leg_r.rotation_degrees.x = -sw
			_shin_l.rotation_degrees.x = maxf(0.0, -sw * 0.80)
			_shin_r.rotation_degrees.x = maxf(0.0, sw * 0.80)
			_arm_l.rotation_degrees.x = -sw * 0.55
			_arm_r.rotation_degrees.x = sw * 0.55
			_forearm_l.rotation_degrees.x = -12.0 - maxf(0.0, sw * 0.35)
			_forearm_r.rotation_degrees.x = -12.0 - maxf(0.0, -sw * 0.35)
			_body_root.position.y = absf(sin(_walk_t)) * 0.038
	else:
		_torso_pivot.position.y = 0.95 + sin(_idle_t * 2.0) * 0.006
		_torso_pivot.rotation_degrees.z = sin(_idle_t * 0.8) * 0.85
		if _look_target:
			var to_p := _look_target.global_position - global_position
			to_p.y = 0.0
			if to_p.length_squared() > 0.04:
				rotation.y = lerp_angle(rotation.y, atan2(to_p.x, to_p.z), clampf(delta * 4.2, 0.0, 1.0))

	if is_drunk:
		_body_root.rotation_degrees.z = sin(_idle_t * 2.0) * 5.2
		_body_root.rotation_degrees.x = cos(_idle_t * 1.3) * 2.8


func _reset_limbs() -> void:
	_leg_l.rotation_degrees.x = 0.0; _leg_r.rotation_degrees.x = 0.0
	_shin_l.rotation_degrees.x = 0.0; _shin_r.rotation_degrees.x = 0.0
	_arm_l.rotation_degrees.x = 0.0; _arm_r.rotation_degrees.x = 0.0
	_forearm_l.rotation_degrees.x = -12.0; _forearm_r.rotation_degrees.x = -12.0
	_body_root.position.y = 0.0


# =============================================================================
# AUTHENTIC PS1 HORROR ANATOMICAL LOW-POLY MESHES (GOURAUD-SHADED SILENT HILL STYLE!)
# =============================================================================

static func _ensure_shared_meshes() -> void:
	if _mesh_head != null:
		return
	_mesh_head = _build_ps1_head_mesh()
	_mesh_torso_male = _build_torso_mesh(1.0, false)
	_mesh_torso_female = _build_torso_mesh(0.86, false)
	_mesh_torso_coat = _build_torso_mesh(0.98, true)
	# Compact pelvis tucked cleanly underneath jacket hem!
	_mesh_pelvis = _build_loft_rings([
		{"y": -0.05, "rx": 0.145, "rz": 0.098, "oz": 0.0, "v": 0.18},
		{"y":  0.03, "rx": 0.152, "rz": 0.104, "oz": 0.0, "v": 0.10},
		{"y":  0.09, "rx": 0.146, "rz": 0.098, "oz": 0.0, "v": 0.02}
	], 8, true, false, true)
	# Rounded domed shoulder cap transitioning smoothly into jacket sleeve (ZERO robot corners!)
	_mesh_upper_arm = _build_loft_rings([
		{"y":  0.048, "rx": 0.018, "rz": 0.018, "oz": 0.0, "v": 0.0},
		{"y":  0.025, "rx": 0.048, "rz": 0.052, "oz": 0.0, "v": 0.08},
		{"y": -0.035, "rx": 0.056, "rz": 0.058, "oz": 0.0, "v": 0.25},
		{"y": -0.160, "rx": 0.050, "rz": 0.052, "oz": 0.0, "v": 0.58},
		{"y": -0.290, "rx": 0.044, "rz": 0.046, "oz": 0.0, "v": 0.85}
	], 8, true, false, true)
	_mesh_forearm = _build_loft_rings([
		{"y":  0.02, "rx": 0.044, "rz": 0.046, "oz": 0.0, "v": 0.0},
		{"y": -0.12, "rx": 0.040, "rz": 0.042, "oz": 0.0, "v": 0.5},
		{"y": -0.26, "rx": 0.034, "rz": 0.036, "oz": 0.0, "v": 1.0}
	], 8, true, false, true)
	_mesh_hand = _build_loft_rings([
		{"y":  0.00, "rx": 0.030, "rz": 0.022, "oz": 0.0, "v": 0.0},
		{"y": -0.05, "rx": 0.035, "rz": 0.020, "oz": 0.006, "v": 0.5},
		{"y": -0.105, "rx": 0.026, "rz": 0.013, "oz": 0.004, "v": 1.0}
	], 6, true, false, true)
	_mesh_thigh = _build_loft_rings([
		{"y":  0.02, "rx": 0.082, "rz": 0.086, "oz": 0.0, "v": 0.02},
		{"y": -0.22, "rx": 0.072, "rz": 0.076, "oz": 0.004, "v": 0.30},
		{"y": -0.45, "rx": 0.064, "rz": 0.066, "oz": 0.006, "v": 0.52}
	], 8, true, false, true)
	_mesh_shin = _build_loft_rings([
		{"y":  0.02, "rx": 0.065, "rz": 0.067, "oz": 0.004, "v": 0.52},
		{"y": -0.20, "rx": 0.062, "rz": 0.064, "oz": -0.004, "v": 0.78},
		{"y": -0.39, "rx": 0.060, "rz": 0.064, "oz": 0.0, "v": 0.98}
	], 8, true, false, true)
	_mesh_boot = _build_boot_mesh()
	_mesh_cap = _build_trucker_cap_mesh()
	_mesh_cop_hat = _build_cop_hat_mesh()
	_mesh_beanie = _build_beanie_mesh()
	_mesh_long_hair = _build_long_hair_mesh()


static func _build_torso_mesh(width_mul: float, is_long_coat: bool) -> ArrayMesh:
	# Tailored natural human shoulders (sloped clavicles, ZERO oversized square armor blocks!)
	var rings: Array = []
	if is_long_coat:
		# Wide enough to cleanly drape OVER the pelvis & thighs with zero clipping!
		rings.append({"y": -0.34, "rx": 0.225 * width_mul, "rz": 0.148, "oz": -0.006, "v": 0.99})
		rings.append({"y": -0.10, "rx": 0.198 * width_mul, "rz": 0.136, "oz": -0.002, "v": 0.88})
	else:
		rings.append({"y": -0.04, "rx": 0.172 * width_mul, "rz": 0.118, "oz": 0.0, "v": 0.98})
	rings.append({"y": 0.04, "rx": 0.165 * width_mul, "rz": 0.114, "oz": 0.0, "v": 0.86})
	rings.append({"y": 0.16, "rx": 0.156 * width_mul, "rz": 0.108, "oz": 0.004, "v": 0.65})
	rings.append({"y": 0.30, "rx": 0.184 * width_mul, "rz": 0.118, "oz": 0.008, "v": 0.42})
	rings.append({"y": 0.41, "rx": 0.200 * width_mul, "rz": 0.116, "oz": 0.004, "v": 0.20})
	rings.append({"y": 0.475, "rx": 0.155 * width_mul, "rz": 0.098, "oz": -0.004, "v": 0.09})
	rings.append({"y": 0.525, "rx": 0.070, "rz": 0.068, "oz": -0.006, "v": 0.01})
	return _build_loft_rings(rings, 12, true, true, true)


static func _build_ps1_head_mesh() -> ArrayMesh:
	# Authentic Silent Hill 1 / Fears to Fathom GOURAUD-SHADED low-poly human head!
	# True 1:7.5 human scale (width 0.194m, height 0.252m, depth 0.214m — NO pinhead, NO sharp split crease!)
	var stacks := 10
	var slices := 16
	var verts: Array = []

	for i in range(stacks + 1):
		var t := float(i) / float(stacks) # 0 = top crown, 1 = bottom chin
		var phi := lerpf(PI * 0.485, -PI * 0.485, t)
		var c_p := cos(phi)
		var s_p := sin(phi)
		var row: Array = []
		for j in range(slices + 1):
			var theta := lerpf(-PI, PI, float(j) / float(slices))
			var s_t := sin(theta)
			var c_t := cos(theta)

			var rx := 0.096
			var ry := 0.126
			var rz := 0.106
			var px := s_t * c_p * rx
			var py := s_p * ry
			var pz := c_t * c_p * rz

			# Tapered realistic jaw & chin (not pointy, not a bowling ball!)
			if phi < -0.08:
				var jt := clampf((-0.08 - phi) / 1.12, 0.0, 1.0)
				px *= lerpf(1.0, 0.72, jt)
				if c_t > 0.0:
					var chin := exp(-pow((phi + 0.65) / 0.28, 2.0)) * exp(-pow(theta / 0.48, 2.0))
					pz += 0.010 * chin
				else:
					pz *= lerpf(1.0, 0.72, jt)

			# Soft anatomical facial contours (subtle — lets the painted face shine cleanly without pinching!)
			if c_t > 0.15:
				var brow := exp(-pow((phi - 0.22) / 0.16, 2.0)) * exp(-pow(theta / 0.72, 2.0))
				pz += 0.005 * brow
				var sk_l := exp(-pow((phi - 0.08) / 0.16, 2.0)) * exp(-pow((theta + 0.36) / 0.22, 2.0))
				var sk_r := exp(-pow((phi - 0.08) / 0.16, 2.0)) * exp(-pow((theta - 0.36) / 0.22, 2.0))
				pz -= 0.004 * (sk_l + sk_r)
				var nose := exp(-pow((phi + 0.07) / 0.18, 2.0)) * exp(-pow(theta / 0.18, 2.0))
				pz += 0.011 * nose
			else:
				if phi > -0.10:
					pz -= 0.010 * c_p

			row.append(Vector3(px, py, pz))
		verts.append(row)

	var mesh := ArrayMesh.new()
	var st_face := SurfaceTool.new()
	var st_hair := SurfaceTool.new()
	st_face.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_hair.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 16 slices -> dead front is j = 8 (theta = 0). Front face spans j = 5..10 (6 slices = -67.5°..+67.5°!)
	# 10 stacks -> front face spans i = 2..8 (7 stacks: forehead hairline down to chin, placing EYES at exact mid-head y=0!)
	for i in range(stacks):
		for j in range(slices):
			var is_front_face := (j >= 5 and j <= 10 and i >= 2 and i <= 8)
			var is_under_chin := (j >= 5 and j <= 10 and i == 9)
			var p00: Vector3 = verts[i][j]
			var p01: Vector3 = verts[i][j + 1]
			var p10: Vector3 = verts[i + 1][j]
			var p11: Vector3 = verts[i + 1][j + 1]

			if is_front_face:
				var u0 := float(j - 5) / 6.0
				var u1 := float(j + 1 - 5) / 6.0
				var v0 := float(i - 2) / 7.0
				var v1 := float(i + 1 - 2) / 7.0
				_emit_smooth_quad(st_face, p00, p01, p11, p10, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
			elif is_under_chin:
				var u0 := float(j - 5) / 6.0
				var u1 := float(j + 1 - 5) / 6.0
				_emit_smooth_quad(st_face, p00, p01, p11, p10, Vector2(u0, 0.95), Vector2(u1, 0.95), Vector2(u1, 0.99), Vector2(u0, 0.99))
			else:
				var u0 := float(j) / float(slices)
				var u1 := float(j + 1) / float(slices)
				var v0 := float(i) / float(stacks)
				var v1 := float(i + 1) / float(stacks)
				_emit_smooth_quad(st_hair, p00, p01, p11, p10, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))

	st_face.index()
	st_face.generate_normals()
	st_face.commit(mesh)

	st_hair.index()
	st_hair.generate_normals()
	st_hair.commit(mesh)
	return mesh


static func _build_boot_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.048
	var y_top := 0.08
	var y_mid := 0.042
	var y_bot := 0.0
	var z_back := -0.072
	var z_instep := 0.045
	var z_toe := 0.148
	var b0 := Vector3(-w, y_bot, z_back); var b1 := Vector3(w, y_bot, z_back)
	var b2 := Vector3(w * 0.92, y_bot, z_toe); var b3 := Vector3(-w * 0.92, y_bot, z_toe)
	var bi_r := Vector3(w, y_bot, z_instep); var bi_l := Vector3(-w, y_bot, z_instep)
	var m0 := Vector3(-w, y_top, z_back); var m1 := Vector3(w, y_top, z_back)
	var m2 := Vector3(w, y_top, z_instep); var m3 := Vector3(-w, y_top, z_instep)
	var t2 := Vector3(w * 0.85, y_mid, z_toe); var t3 := Vector3(-w * 0.85, y_mid, z_toe)

	var u := Vector2.ZERO
	_emit_flat_quad(st, m0, m1, m2, m3, u, u, u, u)
	_emit_flat_quad(st, m3, m2, t2, t3, u, u, u, u)
	_emit_flat_quad(st, t3, t2, b2, b3, u, u, u, u)
	_emit_flat_quad(st, m1, m0, b0, b1, u, u, u, u)
	_emit_flat_quad(st, m0, m3, bi_l, b0, u, u, u, u)
	_emit_flat_quad(st, m3, t3, b3, bi_l, u, u, u, u)
	_emit_flat_quad(st, m2, m1, b1, bi_r, u, u, u, u)
	_emit_flat_quad(st, t2, m2, bi_r, b2, u, u, u, u)
	_emit_flat_quad(st, b3, b2, b1, b0, u, u, u, u)
	return st.commit()


static func _build_trucker_cap_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown_rings := [
		{"y": 0.056, "rx": 0.098, "rz": 0.110, "oz": -0.002, "v": 0.8},
		{"y": 0.098, "rx": 0.090, "rz": 0.100, "oz": -0.004, "v": 0.45},
		{"y": 0.132, "rx": 0.056, "rz": 0.062, "oz": -0.006, "v": 0.12},
		{"y": 0.144, "rx": 0.010, "rz": 0.010, "oz": -0.006, "v": 0.0}
	]
	_loft_into_st(st, crown_rings, 12, false, false, true)
	var v_y0 := 0.058; var v_y1 := 0.044
	var l0 := Vector3(-0.088, v_y0, 0.070); var c0 := Vector3(0.0, v_y0 + 0.006, 0.104); var r0 := Vector3(0.088, v_y0, 0.070)
	var l1 := Vector3(-0.074, v_y1, 0.166); var c1 := Vector3(0.0, v_y1 + 0.008, 0.194); var r1 := Vector3(0.074, v_y1, 0.166)
	var th := Vector3(0.0, -0.009, 0.0)
	var uv := Vector2(0.5, 0.5)
	_emit_flat_quad(st, l0, c0, c1, l1, uv, uv, uv, uv)
	_emit_flat_quad(st, c0, r0, r1, c1, uv, uv, uv, uv)
	_emit_flat_quad(st, l1 + th, c1 + th, c0 + th, l0 + th, uv, uv, uv, uv)
	_emit_flat_quad(st, c1 + th, r1 + th, r0 + th, c0 + th, uv, uv, uv, uv)
	_emit_flat_quad(st, l1, c1, c1 + th, l1 + th, uv, uv, uv, uv)
	_emit_flat_quad(st, c1, r1, r1 + th, c1 + th, uv, uv, uv, uv)
	return st.commit()


static func _build_cop_hat_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st_hat := SurfaceTool.new()
	st_hat.begin(Mesh.PRIMITIVE_TRIANGLES)
	_loft_into_st(st_hat, [
		{"y": 0.062, "rx": 0.102, "rz": 0.112, "oz": 0.0, "v": 0.9},
		{"y": 0.070, "rx": 0.198, "rz": 0.208, "oz": 0.0, "v": 0.8},
		{"y": 0.080, "rx": 0.198, "rz": 0.208, "oz": 0.0, "v": 0.7},
		{"y": 0.080, "rx": 0.104, "rz": 0.114, "oz": 0.0, "v": 0.6},
		{"y": 0.162, "rx": 0.084, "rz": 0.094, "oz": 0.0, "v": 0.25},
		{"y": 0.196, "rx": 0.026, "rz": 0.030, "oz": 0.0, "v": 0.0}
	], 12, true, false, false)
	st_hat.commit(mesh)

	var st_band := SurfaceTool.new()
	st_band.begin(Mesh.PRIMITIVE_TRIANGLES)
	_loft_into_st(st_band, [
		{"y": 0.080, "rx": 0.107, "rz": 0.117, "oz": 0.0, "v": 0.0},
		{"y": 0.102, "rx": 0.104, "rz": 0.114, "oz": 0.0, "v": 1.0}
	], 12, false, false, false)
	st_band.commit(mesh)
	return mesh


static func _build_beanie_mesh() -> ArrayMesh:
	return _build_loft_rings([
		{"y": 0.056, "rx": 0.100, "rz": 0.111, "oz": -0.004, "v": 0.95},
		{"y": 0.090, "rx": 0.101, "rz": 0.112, "oz": -0.004, "v": 0.72},
		{"y": 0.094, "rx": 0.095, "rz": 0.105, "oz": -0.005, "v": 0.68},
		{"y": 0.138, "rx": 0.072, "rz": 0.082, "oz": -0.008, "v": 0.28},
		{"y": 0.158, "rx": 0.020, "rz": 0.024, "oz": -0.010, "v": 0.0}
	], 12, true, false, true)


static func _build_long_hair_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [
		{"y":  0.072, "rx": 0.102, "rz": 0.114, "v": 0.0},
		{"y": -0.020, "rx": 0.112, "rz": 0.116, "v": 0.35},
		{"y": -0.115, "rx": 0.120, "rz": 0.112, "v": 0.72},
		{"y": -0.200, "rx": 0.128, "rz": 0.106, "v": 1.0}
	]
	var segs := 10
	var ang_start := deg_to_rad(66.0)
	var ang_end := deg_to_rad(294.0)
	var rows: Array = []
	for r_cfg in rings:
		var row: Array = []
		for j in range(segs + 1):
			var a := lerpf(ang_start, ang_end, float(j) / float(segs))
			var x := sin(a) * float(r_cfg["rx"])
			var z := cos(a) * float(r_cfg["rz"]) - 0.010
			row.append(Vector3(x, float(r_cfg["y"]), z))
		rows.append(row)
	for i in range(rings.size() - 1):
		var v0 := float(rings[i]["v"])
		var v1 := float(rings[i + 1]["v"])
		for j in range(segs):
			var u0 := float(j) / float(segs)
			var u1 := float(j + 1) / float(segs)
			var p00: Vector3 = rows[i][j]
			var p01: Vector3 = rows[i][j + 1]
			var p10: Vector3 = rows[i + 1][j]
			var p11: Vector3 = rows[i + 1][j + 1]
			_emit_flat_quad(st, p00, p01, p11, p10, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
			_emit_flat_quad(st, p01, p00, p10, p11, Vector2(u1, v0), Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1))
	return st.commit()


static func _build_loft_rings(rings: Array, segs: int, cap_ends: bool, torso_shape: bool = false, smooth: bool = false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_loft_into_st(st, rings, segs, cap_ends, torso_shape, smooth)
	if smooth:
		st.index()
		st.generate_normals()
	return st.commit()


static func _loft_into_st(st: SurfaceTool, rings: Array, segs: int, cap_ends: bool, torso_shape: bool, smooth: bool = false) -> void:
	var rows: Array = []
	for r_cfg in rings:
		var y: float = r_cfg["y"]
		var rx: float = r_cfg["rx"]
		var rz: float = r_cfg["rz"]
		var oz: float = r_cfg.get("oz", 0.0)
		var row: Array = []
		for j in range(segs + 1):
			var u := float(j) / float(segs)
			var theta := (u - 0.5) * TAU
			var s_t := sin(theta)
			var c_t := cos(theta)
			var sq := 1.0
			if torso_shape:
				sq = 1.0 + 0.06 * pow(sin(2.0 * theta), 2.0)
			row.append(Vector3(s_t * rx * sq, y, c_t * rz * sq + oz))
		rows.append(row)

	for i in range(rings.size() - 1):
		var v0: float = rings[i]["v"]
		var v1: float = rings[i + 1]["v"]
		var flip := (float(rings[i + 1]["y"]) > float(rings[i]["y"]))
		for j in range(segs):
			var u0 := float(j) / float(segs)
			var u1 := float(j + 1) / float(segs)
			var a: Vector3 = rows[i][j]
			var b: Vector3 = rows[i][j + 1]
			var c: Vector3 = rows[i + 1][j + 1]
			var d: Vector3 = rows[i + 1][j]
			if smooth:
				if flip:
					_emit_smooth_quad(st, d, c, b, a, Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0))
				else:
					_emit_smooth_quad(st, a, b, c, d, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
			else:
				if flip:
					_emit_flat_quad(st, d, c, b, a, Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0))
				else:
					_emit_flat_quad(st, a, b, c, d, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))

	if cap_ends and rings.size() >= 2:
		var first_r: Dictionary = rings[0]
		var last_r: Dictionary = rings[rings.size() - 1]
		var going_up := (float(last_r["y"]) > float(first_r["y"]))
		var c_first := Vector3(0.0, float(first_r["y"]), float(first_r.get("oz", 0.0)))
		var c_last := Vector3(0.0, float(last_r["y"]), float(last_r.get("oz", 0.0)))
		for j in range(segs):
			if smooth:
				if going_up:
					st.set_uv(Vector2.ZERO); st.add_vertex(c_first); st.add_vertex(rows[0][j]); st.add_vertex(rows[0][j + 1])
					st.set_uv(Vector2.ZERO); st.add_vertex(c_last); st.add_vertex(rows[rings.size() - 1][j + 1]); st.add_vertex(rows[rings.size() - 1][j])
				else:
					st.set_uv(Vector2.ZERO); st.add_vertex(c_first); st.add_vertex(rows[0][j + 1]); st.add_vertex(rows[0][j])
					st.set_uv(Vector2.ZERO); st.add_vertex(c_last); st.add_vertex(rows[rings.size() - 1][j]); st.add_vertex(rows[rings.size() - 1][j + 1])
			else:
				if going_up:
					_emit_flat_tri(st, c_first, rows[0][j], rows[0][j + 1], Vector2.ZERO)
					_emit_flat_tri(st, c_last, rows[rings.size() - 1][j + 1], rows[rings.size() - 1][j], Vector2.ZERO)
				else:
					_emit_flat_tri(st, c_first, rows[0][j + 1], rows[0][j], Vector2.ZERO)
					_emit_flat_tri(st, c_last, rows[rings.size() - 1][j], rows[rings.size() - 1][j + 1], Vector2.ZERO)


static func _emit_smooth_quad(st: SurfaceTool, p00: Vector3, p01: Vector3, p11: Vector3, p10: Vector3, uv00: Vector2, uv01: Vector2, uv11: Vector2, uv10: Vector2) -> void:
	st.set_uv(uv00); st.add_vertex(p00)
	st.set_uv(uv01); st.add_vertex(p01)
	st.set_uv(uv11); st.add_vertex(p11)
	st.set_uv(uv00); st.add_vertex(p00)
	st.set_uv(uv11); st.add_vertex(p11)
	st.set_uv(uv10); st.add_vertex(p10)


static func _emit_flat_quad(st: SurfaceTool, p00: Vector3, p01: Vector3, p11: Vector3, p10: Vector3, uv00: Vector2, uv01: Vector2, uv11: Vector2, uv10: Vector2) -> void:
	var n1 := (p11 - p00).cross(p01 - p00).normalized()
	if n1.length_squared() > 0.0001:
		st.set_normal(n1)
		st.set_uv(uv00); st.add_vertex(p00)
		st.set_uv(uv01); st.add_vertex(p01)
		st.set_uv(uv11); st.add_vertex(p11)
	var n2 := (p10 - p00).cross(p11 - p00).normalized()
	if n2.length_squared() > 0.0001:
		st.set_normal(n2)
		st.set_uv(uv00); st.add_vertex(p00)
		st.set_uv(uv11); st.add_vertex(p11)
		st.set_uv(uv10); st.add_vertex(p10)


static func _emit_flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uv: Vector2) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.length_squared() > 0.0001:
		st.set_normal(n)
		st.set_uv(uv); st.add_vertex(a)
		st.set_uv(uv); st.add_vertex(b)
		st.set_uv(uv); st.add_vertex(c)


func _load_tex(tex_name: String) -> Texture2D:
	var p := "res://assets/textures/%s.png" % tex_name
	return load(p) if ResourceLoader.exists(p) else null


func _tex_mat(tex: Texture2D, col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if tex:
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = rough
	return m


func _flat_mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m
