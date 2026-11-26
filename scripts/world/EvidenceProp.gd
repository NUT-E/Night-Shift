class_name EvidenceProp
extends Node3D

signal inspected(evidence_id: String)

var evidence_id: String = ""
var already_inspected: bool = false
var _interactable: Interactable


func setup(id: String, tex_bone: Texture2D, tex_flannel: Texture2D) -> void:
	evidence_id = id
	name = "Evidence_%s" % id

	match id:
		"n2_antler_scrapes":
			# 3 deep metallic gouges + ragged crimson antler velvet clumps beside dumpster
			for i in range(3):
				var gouge := _box(Vector3(0.042, 0.78 - i * 0.06, 0.032), Vector3(i * 0.14 - 0.14, 0.42, 0), _mat(Color(0.76, 0.74, 0.70), null, 0.30, 0.85))
				gouge.rotation_degrees.z = -16.0 - i * 2.5
				add_child(gouge)
			for v in range(3):
				var velvet := _sphere(0.08 + (v % 2) * 0.03, Vector3(-0.08 + v * 0.12, 0.03, 0.22 + (v % 2) * 0.06), Vector3(1.4, 0.32, 1.0), _mat(Color(0.42, 0.06, 0.06), null, 0.75, 0.0))
				add_child(velvet)

		"n3_trophy_pile":
			# Neatly arranged roadside trophy pile: layered flannel rags, crushed reflectors, sculpted dead crows!
			var flannel_mat := _mat(Color(0.85, 0.85, 0.85), tex_flannel, 0.9, 0.0)
			add_child(_sphere(0.28, Vector3(0, 0.04, 0), Vector3(1.15, 0.24, 0.95), flannel_mat))
			var strip := _box(Vector3(0.48, 0.022, 0.14), Vector3(0.06, 0.07, -0.05), flannel_mat)
			strip.rotation_degrees.y = 32.0
			add_child(strip)
			for k in range(2):
				var ref := _box(Vector3(0.18, 0.04, 0.075), Vector3(-0.22 + k * 0.44, 0.06, 0.16), _mat(Color(1.0, 0.38, 0.06), null, 0.3, 0.2, true))
				ref.rotation_degrees.y = 28.0 * (k * 2 - 1)
				add_child(ref)
			var crow_mat := _mat(Color(0.07, 0.07, 0.09), null, 0.82, 0.0)
			var beak_mat := _mat(Color(0.22, 0.20, 0.16), null, 0.6, 0.0)
			for c in range(3):
				var ang := c * TAU / 3.0
				var crow := Node3D.new()
				crow.position = Vector3(cos(ang) * 0.38, 0.05, sin(ang) * 0.38)
				crow.rotation_degrees.y = rad_to_deg(ang)
				crow.add_child(_sphere(0.095, Vector3.ZERO, Vector3(1.45, 0.55, 0.85), crow_mat))
				crow.add_child(_sphere(0.050, Vector3(0.14, 0.015, 0.0), Vector3(1.1, 0.8, 0.8), crow_mat))
				var bk := _cyl(0.005, 0.018, 0.065, Vector3(0.20, 0.01, 0.0), beak_mat, 6)
				bk.rotation_degrees.z = -90.0
				crow.add_child(bk)
				var wing := _box(Vector3(0.18, 0.016, 0.14), Vector3(-0.02, 0.02, 0.10), crow_mat)
				wing.rotation_degrees.y = -24.0
				crow.add_child(wing)
				add_child(crow)

		"n4_hanks_cap":
			# Hank's sculpted torn red flannel cap + crushed blue beer tallboy + glossy dark blood splatter
			var cap_crown := _sphere(0.145, Vector3(0, 0.055, 0), Vector3(0.95, 0.62, 1.05), _mat(Color(0.95, 0.85, 0.85), tex_flannel, 0.9, 0.0))
			var cap_brim := _cyl(0.125, 0.128, 0.016, Vector3(0, 0.02, 0.125), _mat(Color(0.42, 0.07, 0.07), null, 0.9, 0.0), 10)
			cap_brim.scale = Vector3(0.92, 1.0, 0.72)
			add_child(cap_crown)
			add_child(cap_brim)
			var can := _cyl(0.044, 0.044, 0.20, Vector3(0.32, 0.045, 0.10), _mat(Color(0.16, 0.36, 0.72), null, 0.35, 0.6), 10)
			can.scale = Vector3(1.0, 1.0, 0.62) # Dented/crushed tallboy!
			can.rotation_degrees = Vector3(86, 25, 12)
			add_child(can)
			var stain := _cyl(0.34, 0.36, 0.012, Vector3(0.08, 0.008, -0.05), _mat(Color(0.32, 0.02, 0.02), null, 0.22, 0.0), 10)
			add_child(stain)

		"n5_blood_window":
			# Thick dripping crimson smear streaks down frosted back storage window
			var bmat := _mat(Color(0.50, 0.02, 0.02), null, 0.18, 0.0)
			for s in range(5):
				var streak := _box(Vector3(0.05 + (s % 2) * 0.028, 0.48 + (s % 3) * 0.16, 0.025), Vector3(-0.36 + s * 0.18, -0.04 * (s % 2), 0.0), bmat)
				add_child(streak)

		"n6_wire_antler":
			# Snapped forked pale antler bone tip tightly coiled with rusty barbed wire!
			var bone_mat := _mat(Color(0.92, 0.89, 0.82), tex_bone, 0.72, 0.0)
			var wire_mat := _mat(Color(0.34, 0.16, 0.09), null, 0.6, 0.75)
			var b1 := _cyl(0.024, 0.046, 0.34, Vector3(-0.10, 0.05, 0.0), bone_mat, 8)
			b1.rotation_degrees = Vector3(88, 22, 0)
			add_child(b1)
			var b2 := _cyl(0.008, 0.024, 0.32, Vector3(0.14, 0.07, 0.09), bone_mat, 8)
			b2.rotation_degrees = Vector3(78, 42, 0)
			add_child(b2)
			var fork := _cyl(0.007, 0.018, 0.22, Vector3(0.04, 0.09, -0.08), bone_mat, 6)
			fork.rotation_degrees = Vector3(72, -18, 12)
			add_child(fork)
			for w in range(5):
				var wr := _cyl(0.042, 0.042, 0.016, Vector3(-0.12 + w * 0.07, 0.06, -0.02 + w * 0.025), wire_mat, 8)
				wr.rotation_degrees = Vector3(12, 35 * w, 72)
				add_child(wr)

	# Very subtle close-range inspection glint (stays eerie in pitch-black darkness!)
	var glint := OmniLight3D.new()
	glint.light_color = Color(0.95, 0.28, 0.18)
	glint.light_energy = 0.14
	glint.omni_range = 1.6
	glint.position = Vector3(0, 0.38, 0)
	add_child(glint)

	_interactable = Interactable.new()
	_interactable.interaction_id = "evidence_" + id
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.5, 1.5, 1.5)
	cs.shape = sh
	cs.position.y = 0.45
	_interactable.add_child(cs)
	_interactable.custom_prompt_callable = _get_prompt
	_interactable.interacted.connect(_on_inspect)
	add_child(_interactable)


func _get_prompt(_player: Node) -> String:
	var info: Dictionary = DialogueData.EVIDENCE.get(evidence_id, {})
	var title: String = info.get("title", "Strange Remains")
	if already_inspected:
		return "[E] Inspect Again: %s" % title
	return "[E] INSPECT: %s" % title


func _on_inspect(_player: Node) -> void:
	var first_time := not already_inspected
	already_inspected = true
	if first_time:
		AudioManager.play_sfx("sfx_scare_sting", -5.0, randf_range(0.92, 1.05))
	inspected.emit(evidence_id)


func _box(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.material_override = mat
	m.position = pos
	return m


func _cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, segs: int = 8) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r_top; c.bottom_radius = r_bot; c.height = h; c.radial_segments = segs
	m.mesh = c
	m.material_override = mat
	m.position = pos
	return m


func _sphere(rad: float, pos: Vector3, scl: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = rad; s.height = rad * 2.0; s.radial_segments = 8; s.rings = 5
	m.mesh = s
	m.material_override = mat
	m.position = pos
	m.scale = scl
	return m


func _mat(col: Color, tex: Texture2D, rough: float, metal: float, emissive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if tex:
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = rough
	m.metallic = metal
	if emissive:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.8
	return m
