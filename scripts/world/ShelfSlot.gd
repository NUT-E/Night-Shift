class_name ShelfSlot
extends Node3D

signal restocked(slot_id: String, stock_type: String)

static var _shared_mats: Dictionary = {}
static var _shared_tex_mats: Dictionary = {}
static var _shared_boxes: Dictionary = {}
static var _shared_can_mesh: CylinderMesh = null
static var _shared_can_top_mesh: CylinderMesh = null
static var _shared_bottle_body_mesh: CylinderMesh = null
static var _shared_bottle_neck_mesh: CylinderMesh = null
static var _shared_bottle_cap_mesh: CylinderMesh = null
static var _shared_chip_bag_mesh: ArrayMesh = null
static var _shared_oil_jug_mesh: ArrayMesh = null
static var _shared_price_quad: QuadMesh = null

var slot_id: String = ""
var stock_type: String = "snacks" # "snacks", "drinks", "oil"
var needs_stock: bool = false

var _products_root: Node3D
var _empty_marker: MeshInstance3D
var _interactable: Interactable
var _pulse: float = 0.0


func setup(id: String, kind: String, _tex: Texture2D, box_size: Vector3, facing_dir_x: float = -1.0) -> void:
	slot_id = id
	stock_type = kind
	name = "ShelfSlot_%s" % id
	_ensure_shared_meshes()

	# --- 1. HIGH-DETAIL 4-TIER METAL GONDOLA SHELVING + BRACKETS + PRICE STRIPS + WIRE LIP ---
	var shelf_steel := _mat(Color(0.76, 0.75, 0.71), 0.58, 0.25) # Classic off-white enamel convenience store shelf
	var bracket_mat := _mat(Color(0.28, 0.29, 0.31), 0.52, 0.45)
	var wire_mat := _mat(Color(0.66, 0.68, 0.70), 0.34, 0.75)
	var price_mat := _tex_mat("tex_price_strip", Color.WHITE, 0.60, Vector3(2.0, 1.0, 1.0))

	var span_z := box_size.z
	var depth_x := 0.38
	var tier_ys := [-0.66, -0.26, 0.14, 0.54]

	for ty: float in tier_ys:
		# Main enamel steel deck
		add_child(_box(Vector3(depth_x, 0.032, span_z), Vector3(facing_dir_x * (depth_x * 0.5), ty, 0.0), shelf_steel))
		# Metal front price channel rail
		add_child(_box(Vector3(0.022, 0.044, span_z), Vector3(facing_dir_x * (depth_x + 0.008), ty - 0.004, 0.0), bracket_mat))
		# Crisp 1:1 readable printed price-tag strip facing the aisle!
		var pstrip := MeshInstance3D.new()
		pstrip.mesh = _shared_price_quad
		pstrip.material_override = price_mat
		pstrip.position = Vector3(facing_dir_x * (depth_x + 0.022), ty - 0.004, 0.0)
		pstrip.rotation_degrees.y = -90.0 if facing_dir_x < 0.0 else 90.0
		add_child(pstrip)
		# Thin chrome front retaining wire lip so products look securely shelved
		add_child(_box(Vector3(0.008, 0.010, span_z - 0.04), Vector3(facing_dir_x * (depth_x - 0.015), ty + 0.042, 0.0), wire_mat))
		# Steel L-support brackets underneath shelf at left, middle & right!
		for bz: float in [-span_z * 0.46, 0.0, span_z * 0.46]:
			add_child(_box(Vector3(depth_x * 0.86, 0.07, 0.022), Vector3(facing_dir_x * (depth_x * 0.43), ty - 0.048, bz), bracket_mat))
			# Thin chrome product divider rails between categories
			if absf(bz) < 0.05:
				add_child(_box(Vector3(depth_x * 0.85, 0.055, 0.008), Vector3(facing_dir_x * (depth_x * 0.46), ty + 0.044, bz), wire_mat))

	# --- 2. DENSE 2-ROW 3D TEXTURED RETAIL PRODUCTS (Hidden when depleted!) ---
	_products_root = Node3D.new()
	add_child(_products_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)

	var alum_mat := _mat(Color(0.76, 0.78, 0.80), 0.30, 0.78)
	var cap_red := _mat(Color(0.76, 0.16, 0.14), 0.45, 0.05)
	var cap_yellow := _mat(Color(0.88, 0.70, 0.12), 0.45, 0.05)
	var cap_blue := _mat(Color(0.18, 0.44, 0.78), 0.45, 0.05)
	var tray_mat := _mat(Color(0.20, 0.17, 0.15), 0.75, 0.0)

	var m_chips_red  := _tex_mat("tex_prod_chips_red",  Color.WHITE, 0.46)
	var m_chips_gold := _tex_mat("tex_prod_chips_gold", Color.WHITE, 0.46)
	var m_snack_box  := _tex_mat("tex_prod_snack_box",  Color.WHITE, 0.76)
	var m_soda_red   := _tex_mat("tex_prod_soda_red",   Color.WHITE, 0.36)
	var m_soda_green := _tex_mat("tex_prod_soda_green", Color.WHITE, 0.36)
	var m_soda_blue  := _tex_mat("tex_prod_soda_blue",  Color.WHITE, 0.36)
	var m_oil_gold   := _tex_mat("tex_prod_oil_gold",   Color.WHITE, 0.48)
	var m_oil_blue   := _tex_mat("tex_prod_oil_blue",   Color.WHITE, 0.48)

	var face_yaw := -90.0 if facing_dir_x < 0.0 else 90.0
	var cyl_yaw := face_yaw + 180.0 # Godot CylinderMesh centers UV u=0.5 (front brand logo!) on -Z!

	for t_idx in range(tier_ys.size()):
		var base_y: float = tier_ys[t_idx] + 0.016
		if kind == "drinks":
			if t_idx == 3:
				# Top shelf: Tall 3D PET Soda Bottles (2 rows deep!)
				for row in range(2):
					var px := facing_dir_x * (0.28 - row * 0.14)
					for i in range(9):
						var pz := -span_z * 0.44 + (float(i) / 8.0) * (span_z * 0.88)
						var bm := m_soda_blue if (i < 5) else m_soda_red
						var cm := cap_blue if (i < 5) else cap_red
						var b := MeshInstance3D.new()
						b.mesh = _shared_bottle_body_mesh; b.material_override = bm
						b.position = Vector3(px, base_y + 0.10, pz); b.rotation_degrees.y = cyl_yaw + rng.randf_range(-10.0, 10.0)
						_products_root.add_child(b)
						var nk := MeshInstance3D.new()
						nk.mesh = _shared_bottle_neck_mesh; nk.material_override = bm
						nk.position = Vector3(px, base_y + 0.235, pz)
						_products_root.add_child(nk)
						var cp := MeshInstance3D.new()
						cp.mesh = _shared_bottle_cap_mesh; cp.material_override = cm
						cp.position = Vector3(px, base_y + 0.28, pz)
						_products_root.add_child(cp)
			elif t_idx == 1 or t_idx == 2:
				# Middle 2 shelves: Dense 3D Energy Drink & Cola Cans (2 rows deep!)
				for row in range(2):
					var px := facing_dir_x * (0.29 - row * 0.13)
					for i in range(10):
						var pz := -span_z * 0.45 + (float(i) / 9.0) * (span_z * 0.90)
						var cm := m_soda_green if ((t_idx == 2 and i < 5) or (t_idx == 1 and i >= 5)) else m_soda_red
						var can := MeshInstance3D.new()
						can.mesh = _shared_can_mesh; can.material_override = cm
						can.position = Vector3(px, base_y + 0.11, pz); can.rotation_degrees.y = cyl_yaw + rng.randf_range(-14.0, 14.0)
						_products_root.add_child(can)
						var rim := MeshInstance3D.new()
						rim.mesh = _shared_can_top_mesh; rim.material_override = alum_mat
						rim.position = Vector3(px, base_y + 0.23, pz)
						_products_root.add_child(rim)
			else:
				# Bottom shelf: Heavy 12-Pack Soda & Beer Cardboard Cases!
				for i in range(5):
					var pz := -span_z * 0.40 + (float(i) / 4.0) * (span_z * 0.80)
					var pm := m_soda_red if (i % 2 == 0) else m_soda_blue
					var pack := _box(Vector3(0.28, 0.22, 0.30), Vector3(facing_dir_x * 0.20, base_y + 0.11, pz), pm)
					pack.rotation_degrees.y = rng.randf_range(-3.0, 3.0)
					_products_root.add_child(pack)

		elif kind == "oil":
			if t_idx == 3:
				# Top shelf: Tall Automotive Aerosol Spray Cans (Brake Cleaner / Lube!)
				for row in range(2):
					var px := facing_dir_x * (0.28 - row * 0.13)
					for i in range(9):
						var pz := -span_z * 0.44 + (float(i) / 8.0) * (span_z * 0.88)
						var sm := m_oil_blue if (i % 2 == 0) else m_oil_gold
						var can := MeshInstance3D.new()
						can.mesh = _shared_can_mesh; can.material_override = sm
						can.position = Vector3(px, base_y + 0.115, pz); can.scale = Vector3(0.88, 1.12, 0.88)
						can.rotation_degrees.y = cyl_yaw
						_products_root.add_child(can)
						var cap := MeshInstance3D.new()
						cap.mesh = _shared_can_top_mesh; cap.material_override = cap_red if (i % 2 == 0) else cap_yellow
						cap.position = Vector3(px, base_y + 0.255, pz); cap.scale = Vector3(0.88, 1.6, 0.88)
						_products_root.add_child(cap)
			else:
				# Lower 3 shelves: Sculpted Sloped-Shoulder Motor Oil Jugs (2 rows deep!)
				for row in range(2):
					var px := facing_dir_x * (0.26 - row * 0.15)
					for i in range(6):
						var pz := -span_z * 0.41 + (float(i) / 5.0) * (span_z * 0.82)
						var jm := m_oil_gold if ((t_idx + i) % 2 == 0) else m_oil_blue
						var jug := MeshInstance3D.new()
						jug.mesh = _shared_oil_jug_mesh
						jug.material_override = jm
						jug.position = Vector3(px, base_y, pz)
						jug.rotation_degrees.y = face_yaw + rng.randf_range(-4.0, 4.0)
						_products_root.add_child(jug)
						var jcap := MeshInstance3D.new()
						jcap.mesh = _shared_bottle_cap_mesh
						jcap.material_override = cap_red if ((t_idx + i) % 2 == 0) else cap_yellow
						jcap.position = Vector3(0.055, 0.288, 0.0)
						jug.add_child(jcap)
		else:
			# SNACKS AISLE
			if t_idx >= 2:
				# Upper 2 shelves: Sculpted Puffed 3D Foil Chip Bags (BBQ + Nacho Cheese, 2 rows deep!)
				for row in range(2):
					var px := facing_dir_x * (0.27 - row * 0.13)
					for i in range(7):
						var pz := -span_z * 0.42 + (float(i) / 6.0) * (span_z * 0.84)
						var bm := m_chips_red if (i < 4) else m_chips_gold
						var bag := MeshInstance3D.new()
						bag.mesh = _shared_chip_bag_mesh
						bag.material_override = bm
						bag.position = Vector3(px, base_y, pz)
						bag.rotation_degrees.y = face_yaw + rng.randf_range(-6.0, 6.0)
						bag.rotation_degrees.x = -rng.randf_range(4.0, 9.0) # Leaning back naturally toward pegboard!
						_products_root.add_child(bag)
			elif t_idx == 1:
				# Shelf 2: Printed Cracker, Cookie & Jerky Cardboard Boxes!
				for row in range(2):
					var px := facing_dir_x * (0.27 - row * 0.14)
					for i in range(7):
						var pz := -span_z * 0.42 + (float(i) / 6.0) * (span_z * 0.84)
						var xm := m_snack_box if (i % 3 != 0) else m_chips_gold
						var bx := _box(Vector3(0.11, 0.27, 0.20), Vector3(px, base_y + 0.135, pz), xm)
						bx.rotation_degrees.y = rng.randf_range(-3.0, 3.0)
						_products_root.add_child(bx)
			else:
				# Bottom shelf: Candy Bar Retail Display Trays + Family-Size Chip Packs!
				for i in range(5):
					var pz := -span_z * 0.40 + (float(i) / 4.0) * (span_z * 0.80)
					_products_root.add_child(_box(Vector3(0.26, 0.08, 0.30), Vector3(facing_dir_x * 0.20, base_y + 0.04, pz), tray_mat))
					for k in range(3):
						var bar_m := m_chips_red if (k % 2 == 0) else m_snack_box
						var bar := _box(Vector3(0.14, 0.16, 0.06), Vector3(facing_dir_x * 0.20, base_y + 0.11, pz - 0.08 + k * 0.08), bar_m)
						bar.rotation_degrees.z = facing_dir_x * 16.0
						_products_root.add_child(bar)

	# Empty slot outline glow when depleted
	_empty_marker = MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.36, 1.50, span_z * 0.94)
	_empty_marker.mesh = em
	var emat := StandardMaterial3D.new()
	emat.albedo_color = Color(0.95, 0.78, 0.25, 0.22)
	emat.emission_enabled = true
	emat.emission = Color(0.95, 0.72, 0.18)
	emat.emission_energy_multiplier = 0.72
	emat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_empty_marker.material_override = emat
	_empty_marker.position = Vector3(facing_dir_x * 0.20, 0.05, 0.0)
	_empty_marker.visible = false
	add_child(_empty_marker)

	_interactable = Interactable.new()
	_interactable.interaction_id = "shelf_" + id
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.85, 1.75, span_z + 0.35)
	cs.shape = sh
	cs.position = Vector3(facing_dir_x * 0.24, 0.05, 0.0)
	_interactable.add_child(cs)
	_interactable.custom_prompt_callable = _get_prompt
	_interactable.interacted.connect(_on_interact)
	_interactable.enabled = false
	add_child(_interactable)


func set_depleted(depleted: bool) -> void:
	needs_stock = depleted
	_products_root.visible = not depleted
	_empty_marker.visible = depleted
	_interactable.enabled = depleted


func _process(delta: float) -> void:
	if needs_stock and _empty_marker.visible:
		_pulse += delta * 3.5
		var mat: StandardMaterial3D = _empty_marker.material_override
		mat.albedo_color.a = 0.14 + 0.14 * (sin(_pulse) * 0.5 + 0.5)


func _get_prompt(player: Node) -> String:
	if not needs_stock:
		return ""
	var nice := stock_type.capitalize()
	var held: String = player.held_item if "held_item" in player else "none"
	if held == "box_" + stock_type:
		return "[E] Restock %s Shelf" % nice
	return "Empty %s Shelf — Grab %s Box from Back Room" % [nice, nice]


func _on_interact(player: Node) -> void:
	if not needs_stock:
		return
	var held: String = player.held_item if "held_item" in player else "none"
	if held != "box_" + stock_type:
		return
	set_depleted(false)
	if player.has_method("set_held_item"):
		player.set_held_item("none")
	AudioManager.play_sfx_3d("sfx_shelf_restock", global_position, 0.0, randf_range(0.95, 1.05))
	SaveManager.stats["shelves_restocked"] += 1
	restocked.emit(slot_id, stock_type)


static func _ensure_shared_meshes() -> void:
	if _shared_can_mesh != null:
		return
	_shared_can_mesh = CylinderMesh.new()
	_shared_can_mesh.top_radius = 0.044; _shared_can_mesh.bottom_radius = 0.044
	_shared_can_mesh.height = 0.21; _shared_can_mesh.radial_segments = 8

	_shared_can_top_mesh = CylinderMesh.new()
	_shared_can_top_mesh.top_radius = 0.036; _shared_can_top_mesh.bottom_radius = 0.043
	_shared_can_top_mesh.height = 0.022; _shared_can_top_mesh.radial_segments = 8

	_shared_bottle_body_mesh = CylinderMesh.new()
	_shared_bottle_body_mesh.top_radius = 0.044; _shared_bottle_body_mesh.bottom_radius = 0.045
	_shared_bottle_body_mesh.height = 0.20; _shared_bottle_body_mesh.radial_segments = 8

	_shared_bottle_neck_mesh = CylinderMesh.new()
	_shared_bottle_neck_mesh.top_radius = 0.018; _shared_bottle_neck_mesh.bottom_radius = 0.043
	_shared_bottle_neck_mesh.height = 0.07; _shared_bottle_neck_mesh.radial_segments = 8

	_shared_bottle_cap_mesh = CylinderMesh.new()
	_shared_bottle_cap_mesh.top_radius = 0.020; _shared_bottle_cap_mesh.bottom_radius = 0.020
	_shared_bottle_cap_mesh.height = 0.024; _shared_bottle_cap_mesh.radial_segments = 8

	_shared_price_quad = QuadMesh.new()
	_shared_price_quad.size = Vector2(1.90, 0.040)

	_shared_chip_bag_mesh = _build_chip_bag_mesh()
	_shared_oil_jug_mesh = _build_oil_jug_mesh()


static func _build_chip_bag_mesh() -> ArrayMesh:
	# Authentic puffed pillow-shaped 3D Foil Chip Bag (crimped thin top & bottom, full puffed center, front-mapped UV!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [
		{"y": 0.00, "w": 0.092, "d": 0.012, "v": 1.00},
		{"y": 0.04, "w": 0.095, "d": 0.048, "v": 0.85},
		{"y": 0.14, "w": 0.092, "d": 0.056, "v": 0.50},
		{"y": 0.24, "w": 0.088, "d": 0.044, "v": 0.15},
		{"y": 0.28, "w": 0.090, "d": 0.008, "v": 0.00}
	]
	for i in range(rings.size() - 1):
		var r0: Dictionary = rings[i]
		var r1: Dictionary = rings[i + 1]
		var y0: float = r0["y"]; var w0: float = r0["w"]; var d0: float = r0["d"]; var v0: float = r0["v"]
		var y1: float = r1["y"]; var w1: float = r1["w"]; var d1: float = r1["d"]; var v1: float = r1["v"]
		# Front (+Z), Back (-Z), Left (-X), Right (+X) quads
		_quad(st, Vector3(-w1, y1, d1), Vector3(w1, y1, d1), Vector3(w0, y0, d0), Vector3(-w0, y0, d0), Vector2(0, v1), Vector2(1, v1), Vector2(1, v0), Vector2(0, v0))
		_quad(st, Vector3(w1, y1, -d1), Vector3(-w1, y1, -d1), Vector3(-w0, y0, -d0), Vector3(w0, y0, -d0), Vector2(0, v1), Vector2(1, v1), Vector2(1, v0), Vector2(0, v0))
		_quad(st, Vector3(-w1, y1, -d1), Vector3(-w1, y1, d1), Vector3(-w0, y0, d0), Vector3(-w0, y0, -d0), Vector2(0, v1), Vector2(0.15, v1), Vector2(0.15, v0), Vector2(0, v0))
		_quad(st, Vector3(w1, y1, d1), Vector3(w1, y1, -d1), Vector3(w0, y0, -d0), Vector3(w0, y0, d0), Vector2(0.85, v1), Vector2(1, v1), Vector2(1, v0), Vector2(0.85, v0))
	# Top crimp closure quad so bags look sealed from above
	_quad(st, Vector3(-0.090, 0.28, -0.008), Vector3(0.090, 0.28, -0.008), Vector3(0.090, 0.28, 0.008), Vector3(-0.090, 0.28, 0.008), Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.04), Vector2(0, 0.04))
	st.generate_normals()
	return st.commit()


static func _build_oil_jug_mesh() -> ArrayMesh:
	# Authentic Sloped-Shoulder Motor Oil Jug (wide rectangular base tapering up to offset pouring spout!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [
		{"y": 0.00, "x0": -0.092, "x1": 0.092, "d": 0.056, "v": 1.00},
		{"y": 0.20, "x0": -0.092, "x1": 0.092, "d": 0.056, "v": 0.26},
		{"y": 0.25, "x0": -0.025, "x1": 0.088, "d": 0.044, "v": 0.10},
		{"y": 0.28, "x0":  0.028, "x1": 0.082, "d": 0.032, "v": 0.00}
	]
	for i in range(rings.size() - 1):
		var a: Dictionary = rings[i]
		var b: Dictionary = rings[i + 1]
		var y0: float = a["y"]; var xa0: float = a["x0"]; var xa1: float = a["x1"]; var d0: float = a["d"]; var v0: float = a["v"]
		var y1: float = b["y"]; var xb0: float = b["x0"]; var xb1: float = b["x1"]; var d1: float = b["d"]; var v1: float = b["v"]
		_quad(st, Vector3(xb0, y1, d1), Vector3(xb1, y1, d1), Vector3(xa1, y0, d0), Vector3(xa0, y0, d0), Vector2(0, v1), Vector2(1, v1), Vector2(1, v0), Vector2(0, v0))
		_quad(st, Vector3(xb1, y1, -d1), Vector3(xb0, y1, -d1), Vector3(xa0, y0, -d0), Vector3(xa1, y0, -d0), Vector2(0, v1), Vector2(1, v1), Vector2(1, v0), Vector2(0, v0))
		_quad(st, Vector3(xb0, y1, -d1), Vector3(xb0, y1, d1), Vector3(xa0, y0, d0), Vector3(xa0, y0, -d0), Vector2(0, v1), Vector2(0.15, v1), Vector2(0.15, v0), Vector2(0, v0))
		_quad(st, Vector3(xb1, y1, d1), Vector3(xb1, y1, -d1), Vector3(xa1, y0, -d0), Vector3(xa1, y0, d0), Vector2(0.85, v1), Vector2(1, v1), Vector2(1, v0), Vector2(0.85, v0))
	# Top spout deck closure quad
	_quad(st, Vector3(0.028, 0.28, -0.032), Vector3(0.082, 0.28, -0.032), Vector3(0.082, 0.28, 0.032), Vector3(0.028, 0.28, 0.032), Vector2(0.3, 0), Vector2(0.7, 0), Vector2(0.7, 0.08), Vector2(0.3, 0.08))
	st.generate_normals()
	return st.commit()


static func get_chip_bag_mesh() -> ArrayMesh:
	_ensure_shared_meshes()
	return _shared_chip_bag_mesh


static func get_oil_jug_mesh() -> ArrayMesh:
	_ensure_shared_meshes()
	return _shared_oil_jug_mesh


static func get_bottle_meshes() -> Dictionary:
	_ensure_shared_meshes()
	return {
		"can": _shared_can_mesh,
		"can_top": _shared_can_top_mesh,
		"body": _shared_bottle_body_mesh,
		"neck": _shared_bottle_neck_mesh,
		"cap": _shared_bottle_cap_mesh,
	}


static func _quad(st: SurfaceTool, p00: Vector3, p01: Vector3, p11: Vector3, p10: Vector3, uv00: Vector2, uv01: Vector2, uv11: Vector2, uv10: Vector2) -> void:
	st.set_uv(uv00); st.add_vertex(p00)
	st.set_uv(uv01); st.add_vertex(p01)
	st.set_uv(uv11); st.add_vertex(p11)
	st.set_uv(uv00); st.add_vertex(p00)
	st.set_uv(uv11); st.add_vertex(p11)
	st.set_uv(uv10); st.add_vertex(p10)


func _box(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var key := "%.3f|%.3f|%.3f" % [sz.x, sz.y, sz.z]
	var bm: BoxMesh
	if _shared_boxes.has(key):
		bm = _shared_boxes[key]
	else:
		bm = BoxMesh.new()
		bm.size = sz
		_shared_boxes[key] = bm
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi


func _mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [col.to_html(false), rough, metal]
	if _shared_mats.has(key):
		return _shared_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	_shared_mats[key] = m
	return m


func _tex_mat(tex_name: String, col: Color, rough: float, uv_scale: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var key := "%s|%s|%.2f|%s" % [tex_name, col.to_html(false), rough, str(uv_scale)]
	if _shared_tex_mats.has(key):
		return _shared_tex_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	var p := "res://assets/textures/%s.png" % tex_name
	if ResourceLoader.exists(p):
		m.albedo_texture = load(p)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.uv1_scale = uv_scale
	_shared_tex_mats[key] = m
	return m
