class_name StationBuilder
extends Node3D

signal voicemail_interacted
signal register_interacted
signal cctv_interacted
signal cb_radio_interacted
signal lockbox_interacted
signal front_door_lock_toggled(is_locked: bool)
signal ammo_crate_interacted
signal trash_dumped

var textures: Dictionary = {}

# Key world references accessed by NightDirector / GameController
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var interior_lights: Array[Light3D] = []
var canopy_lights: Array[Light3D] = []
var emergency_red_light: OmniLight3D
var flood_override_lights: Array[SpotLight3D] = []
var back_alley_light: OmniLight3D
var generator_beacon_light: OmniLight3D

var pump_1: GasPump
var pump_2: GasPump
var breaker_box: BreakerBox
var shelf_slots: Dictionary = {} # slot_id -> ShelfSlot
var radio_player: AudioStreamPlayer3D
var fluorescent_hum_player: AudioStreamPlayer3D
var voicemail_led_mat: StandardMaterial3D
var voicemail_led_on: bool = false
var cb_radio_led_mat: StandardMaterial3D
var cb_radio_light: OmniLight3D
var cb_alert_active: bool = false
var cctv_alert_mat: StandardMaterial3D
var cctv_alert_active: bool = false
var dumpster_lid_pivot: Node3D
var _dumpster_lid_rattling: bool = false

# Double Automatic Sliding Front Glass Doors + Night 7 Steel Security Shutter
var front_door_left: Node3D
var front_door_right: Node3D
var front_shutter: Node3D
var front_door_open: bool = false
var front_door_locked: bool = false
var front_shutter_closed: bool = false
var front_door_lock_mat: StandardMaterial3D

var back_door_pivot: Node3D
var back_door_open: bool = false
var storage_door_pivot: Node3D
var storage_door_open: bool = false

var lockbox_node: Node3D
var lockbox_unlocked: bool = false
var lockbox_taken: bool = false
var ammo_crate_indoor: Node3D
var ammo_crate_outdoor: Node3D
var trash_bin_node: Node3D
var shift_clock_label: Label3D
var open_sign_mat: StandardMaterial3D
var beer_sign_mat: StandardMaterial3D

# Trash chore state
var trash_chore_active: bool = false
var _trash_bin_visual: Node3D

# Live 4-Cam CCTV SubViewports & Textures
var cctv_viewports: Array[SubViewport] = []
var cctv_cameras: Array[Camera3D] = []
var cctv_names: Array[String] = [
	"CAM 01 — GAS PUMPS",
	"CAM 02 — STOREFRONT",
	"CAM 03 — BACK ALLEY & SHED",
	"CAM 04 — MILE 44 WOODS"
]
var counter_monitor_mat: StandardMaterial3D

var power_is_on: bool = true
var radio_is_on: bool = true
var radio_station_idx: int = 0
const RADIO_TRACKS := ["mus_radio_lofi", "mus_radio_country_noir", "mus_radio_synth_night"]
const RADIO_NAMES  := ["FM 94.4 Late-Night Blues", "AM 880 Country Noir", "FM 102.9 Highway Synth"]

var _cctv_active_cam_idx: int = -1 # -1 = CCTV modal closed (only CAM 01 previews slowly!)
var _cctv_refresh_accum: float = 0.0
var _mat_cache: Dictionary = {}
var _powered_emissive_mats: Array = [] # [{"mat": StandardMaterial3D, "energy": float}]
var _beacon_dome_mat: StandardMaterial3D
var _flicker_t: float = 0.0
var _voicemail_blink_t: float = 0.0
var _passing_car: Node3D
var _passing_car_timer: float = 16.0
var _passing_car_active: bool = false
var _passing_car_dir: float = 1.0


func build_world() -> void:
	_load_textures()
	_build_environment()
	_build_ground_and_highway()
	_build_store_structure()
	_build_store_interior()
	_build_back_room()
	_build_forecourt_and_canopy()
	_build_east_rest_area()
	_build_back_alley_and_generator_shed()
	_build_pine_forest()
	_build_cctv_system()
	_build_passing_highway_car()
	_build_ambient_audio()


func _load_textures() -> void:
	var names := [
		"tex_floor_linoleum", "tex_wall_store", "tex_ceiling_tile",
		"tex_asphalt", "tex_highway_stripe", "tex_brick_ext",
		"tex_metal_rust", "tex_wood_counter", "tex_canopy_stripe",
		"tex_sign_roys", "tex_poster_missing", "tex_poster_coffee",
		"tex_poster_map", "tex_sign_employees", "tex_sign_nosmoking",
		"tex_sign_generator", "tex_license_plate",
		"tex_shelf_snacks", "tex_shelf_drinks", "tex_shelf_oil",
		"tex_shelf_beer", "tex_shelf_cigs", "tex_cardboard",
		"tex_pegboard", "tex_price_strip",
		"tex_prod_chips_red", "tex_prod_chips_gold", "tex_prod_snack_box",
		"tex_prod_soda_red", "tex_prod_soda_green", "tex_prod_soda_blue",
		"tex_prod_oil_gold", "tex_prod_oil_blue",
		"tex_pump_face", "tex_breaker_panel", "tex_pine_bark",
		"tex_pine_needles", "tex_stain_mud", "tex_stain_soda",
		"tex_stain_blood_hoof", "tex_stain_fuel", "tex_deer_hide",
		"tex_antler_bone", "tex_flannel_red", "tex_forest_ground",
		"tex_concrete"
	]
	for n in names:
		var p := "res://assets/textures/%s.png" % n
		if ResourceLoader.exists(p):
			textures[n] = load(p)


func get_tex(n: String) -> Texture2D:
	return textures.get(n, null)


func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.003, 0.005, 0.009)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.028, 0.036, 0.052)
	env.ambient_light_energy = 0.065
	env.fog_enabled = true
	env.fog_light_color = Color(0.008, 0.011, 0.018)
	env.fog_density = 0.044
	env.fog_sky_affect = 0.88
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.36
	env.glow_bloom = 0.14
	world_env.environment = env
	add_child(world_env)

	# Very faint cold moonlight — true rural midnight darkness outside lit fixtures!
	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(0.22, 0.32, 0.54)
	sun_light.light_energy = 0.032
	sun_light.rotation_degrees = Vector3(-42, 32, 0)
	sun_light.shadow_enabled = false
	add_child(sun_light)


func _build_ground_and_highway() -> void:
	# Vast Pine Forest Ground
	_add_static_box(Vector3(160, 0.4, 160), Vector3(0, -0.22, 6), _mat("tex_forest_ground", Color(0.58, 0.64, 0.58), 0.96, Vector3(32, 32, 1)))
	# Expanded Wet Asphalt Forecourt, Lot & Back Alley
	_add_static_box(Vector3(54, 0.08, 48), Vector3(0, -0.04, 4.0), _mat("tex_asphalt", Color(0.76, 0.76, 0.80), 0.86, Vector3(16, 15, 1)))
	# Highway 9 running East-West at z = +30.0
	_add_static_box(Vector3(160, 0.10, 9.0), Vector3(0, -0.02, 30.0), _mat("tex_highway_stripe", Color(0.86, 0.86, 0.86), 0.84, Vector3(26, 1, 1)))

	# Store Concrete Sidewalk Pad (y top = 0.06)
	_add_static_box(Vector3(17.4, 0.12, 19.4), Vector3(0, 0.0, -2.8), _mat("tex_concrete", Color(0.82, 0.82, 0.80), 0.9, Vector3(7, 7, 1)))

	# Painted white parking stripes on East lot
	var stripe_mat := _mat("", Color(0.78, 0.78, 0.72), 0.85)
	for sx: float in [9.5, 12.2, 14.9]:
		add_child(_mesh_box(Vector3(0.14, 0.02, 4.4), Vector3(sx, 0.015, 2.5), stripe_mat))

	# Mile 44 wooden reflector post + weathered roadside shelter across Highway 9
	var post := _mesh_box(Vector3(0.16, 1.45, 0.16), Vector3(1.8, 0.72, 35.6), _mat("tex_pine_bark", Color(0.55, 0.48, 0.42), 0.9))
	add_child(post)
	add_child(_mesh_box(Vector3(0.18, 0.30, 0.18), Vector3(1.8, 1.22, 35.6), _emissive_mat(Color(1.0, 0.42, 0.08), 1.5)))
	var mile_lbl := Label3D.new()
	mile_lbl.text = "MILE 44"
	mile_lbl.font_size = 34
	mile_lbl.position = Vector3(1.8, 0.88, 35.42)
	mile_lbl.rotation_degrees.y = 180.0
	mile_lbl.modulate = Color(0.95, 0.92, 0.82)
	add_child(mile_lbl)

	# Roadside wooden utility poles along Highway 9
	for px: float in [-32.0, -14.0, 4.0, 22.0, 38.0]:
		add_child(_mesh_box(Vector3(0.28, 7.8, 0.28), Vector3(px, 3.9, 24.8), _mat("tex_pine_bark", Color(0.42, 0.35, 0.3), 0.92)))
		add_child(_mesh_box(Vector3(1.9, 0.16, 0.16), Vector3(px, 7.2, 24.8), _mat("tex_pine_bark", Color(0.42, 0.35, 0.3), 0.92)))


func _build_store_structure() -> void:
	var wall_int := _mat("tex_wall_store", Color(0.92, 0.9, 0.85), 0.88, Vector3(5, 1, 1))
	var wall_ext := _mat("tex_brick_ext", Color(0.76, 0.75, 0.72), 0.92, Vector3(6, 2, 1))
	var floor_mat := _mat("tex_floor_linoleum", Color(0.95, 0.95, 0.92), 0.62, Vector3(6, 5, 1))
	var ceil_mat := _mat("tex_ceiling_tile", Color(0.86, 0.86, 0.82), 0.92, Vector3(6, 6, 1))
	var frame_mat := _mat("tex_metal_rust", Color(0.52, 0.54, 0.56), 0.42)

	# Expanded Store & Back Room Floor (x: -7.5..+7.5, z: -11.5..+5.5 -> top surface y = 0.08!)
	_add_static_box(Vector3(15.2, 0.14, 17.2), Vector3(0, 0.01, -3.0), floor_mat)
	# Ceiling & Roof (y = 3.85)
	_add_static_box(Vector3(15.6, 0.35, 17.6), Vector3(0, 3.98, -3.0), ceil_mat)
	# Architectural Roof Parapet + Red-Cream Gas Fascia Trim + Rooftop AC Unit
	_add_static_box(Vector3(16.0, 0.72, 18.0), Vector3(0, 4.48, -3.0), _mat("tex_canopy_stripe", Color(0.88, 0.85, 0.80), 0.72, Vector3(6, 1, 1)))
	add_child(_mesh_box(Vector3(1.9, 0.95, 1.5), Vector3(3.5, 5.2, -5.5), _mat("tex_metal_rust", Color(0.45, 0.48, 0.50), 0.65)))

	# West Wall (x = -7.5)
	_add_static_box(Vector3(0.32, 3.8, 17.2), Vector3(-7.66, 1.9, -3.0), wall_ext)
	add_child(_mesh_box(Vector3(0.06, 3.76, 16.8), Vector3(-7.47, 1.9, -3.0), wall_int))

	# East Wall (x = +7.5)
	_add_static_box(Vector3(0.32, 3.8, 17.2), Vector3(7.66, 1.9, -3.0), wall_ext)
	add_child(_mesh_box(Vector3(0.06, 3.76, 16.8), Vector3(7.47, 1.9, -3.0), wall_int))

	# North Back Exterior Wall (z = -11.5) with Back Exit Door (x: -6.0..-4.4) and Frosted Window (x: +0.6..+2.8)
	_add_static_box(Vector3(1.6, 3.8, 0.32), Vector3(-6.8, 1.9, -11.66), wall_ext)
	_add_static_box(Vector3(1.6, 1.25, 0.32), Vector3(-5.2, 3.18, -11.66), wall_ext)
	_add_static_box(Vector3(5.0, 3.8, 0.32), Vector3(-1.9, 1.9, -11.66), wall_ext)
	_add_static_box(Vector3(2.2, 1.45, 0.32), Vector3(1.7, 0.725, -11.66), wall_ext)
	_add_static_box(Vector3(2.2, 1.25, 0.32), Vector3(1.7, 3.18, -11.66), wall_ext)
	_add_static_box(Vector3(4.8, 3.8, 0.32), Vector3(5.2, 1.9, -11.66), wall_ext)
	# Frosted Window Pane + Window Frame
	var frost_mat := StandardMaterial3D.new()
	frost_mat.albedo_color = Color(0.62, 0.72, 0.76, 0.42)
	frost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frost_mat.roughness = 0.65
	_add_static_box(Vector3(2.2, 1.12, 0.08), Vector3(1.7, 2.0, -11.62), frost_mat)
	add_child(_mesh_box(Vector3(2.34, 0.08, 0.18), Vector3(1.7, 1.44, -11.56), frame_mat))
	add_child(_mesh_box(Vector3(2.34, 0.08, 0.18), Vector3(1.7, 2.56, -11.56), frame_mat))

	# Partition Wall between Store & Back Storage Room (z = -6.0) with doorway gap (x: -6.0..-4.4)
	_add_static_box(Vector3(1.5, 3.8, 0.24), Vector3(-6.75, 1.9, -6.0), wall_int)
	_add_static_box(Vector3(1.6, 1.28, 0.24), Vector3(-5.2, 3.16, -6.0), wall_int)
	_add_static_box(Vector3(11.9, 3.8, 0.24), Vector3(1.55, 1.9, -6.0), wall_int)

	# South Storefront Wall (z = +5.5) with Wide Glass Windows + Double Sliding Doorway (x: -1.4..+1.4)
	_add_static_box(Vector3(6.1, 0.94, 0.28), Vector3(-4.45, 0.47, 5.5), wall_ext)
	_add_static_box(Vector3(6.1, 0.94, 0.28), Vector3(4.45, 0.47, 5.5), wall_ext)
	_add_static_box(Vector3(15.2, 1.12, 0.28), Vector3(0.0, 3.28, 5.5), wall_ext)
	# Aluminum storefront mullions & awning drip edge
	for mx: float in [-7.4, -4.4, -1.45, 1.45, 4.4, 7.4]:
		_add_static_box(Vector3(0.14, 2.8, 0.18), Vector3(mx, 1.88, 5.5), frame_mat)
	# Overhead silver automatic door sensor header housing!
	add_child(_mesh_box(Vector3(3.2, 0.22, 0.26), Vector3(0.0, 2.74, 5.5), frame_mat))
	add_child(_mesh_box(Vector3(0.32, 0.08, 0.08), Vector3(0.0, 2.66, 5.64), _mat("", Color(0.08, 0.08, 0.09), 0.3)))

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.68, 0.82, 0.88, 0.16)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.15
	_add_static_box(Vector3(5.9, 1.80, 0.08), Vector3(-4.45, 1.84, 5.5), glass_mat)
	_add_static_box(Vector3(5.9, 1.80, 0.08), Vector3(4.45, 1.84, 5.5), glass_mat)

	# Glowing "OPEN 24H" & "COLD BEER" Exterior Neon Signs (mounted OUTSIDE storefront facade!)
	open_sign_mat = _emissive_mat(Color(1.0, 0.20, 0.16), 2.2)
	add_child(_mesh_box(Vector3(1.55, 0.56, 0.12), Vector3(-4.4, 3.22, 5.70), _mat("", Color(0.10, 0.10, 0.12), 0.5)))
	add_child(_mesh_box(Vector3(1.44, 0.44, 0.06), Vector3(-4.4, 3.22, 5.76), open_sign_mat))
	var open_lbl := Label3D.new()
	open_lbl.text = "OPEN 24H"
	open_lbl.font_size = 54
	open_lbl.modulate = Color(1.0, 0.94, 0.86)
	open_lbl.outline_size = 7
	open_lbl.position = Vector3(-4.4, 3.22, 5.81)
	add_child(open_lbl)

	beer_sign_mat = _emissive_mat(Color(0.18, 0.58, 1.0), 1.9)
	add_child(_mesh_box(Vector3(1.55, 0.56, 0.12), Vector3(4.4, 3.22, 5.70), _mat("", Color(0.10, 0.10, 0.12), 0.5)))
	add_child(_mesh_box(Vector3(1.44, 0.44, 0.06), Vector3(4.4, 3.22, 5.76), beer_sign_mat))
	var beer_lbl := Label3D.new()
	beer_lbl.text = "COLD BEER"
	beer_lbl.font_size = 48
	beer_lbl.modulate = Color(0.86, 0.96, 1.0)
	beer_lbl.outline_size = 7
	beer_lbl.position = Vector3(4.4, 3.22, 5.81)
	add_child(beer_lbl)

	# --- 1. DOUBLE AUTOMATIC SLIDING GLASS FRONT DOORS (Center -> Left & Right!) ---
	front_door_left = _build_sliding_door_panel(Vector3(-0.68, 0.0, 5.5), 1.34, glass_mat, frame_mat, true)
	front_door_right = _build_sliding_door_panel(Vector3(0.68, 0.0, 5.5), 1.34, glass_mat, frame_mat, false)

	# Shared doorway interaction zone in the center
	var fd_inter := Interactable.new()
	fd_inter.position = Vector3(0.0, 1.3, 5.5)
	var fd_ics := CollisionShape3D.new()
	var fd_ish := BoxShape3D.new()
	fd_ish.size = Vector3(2.7, 2.5, 1.1)
	fd_ics.shape = fd_ish
	fd_inter.add_child(fd_ics)
	fd_inter.custom_prompt_callable = func(_p):
		if front_shutter_closed:
			return "HEAVY STEEL SHUTTER JAMMED SHUT — FIGHT OUTSIDE!"
		if front_door_locked:
			return "Sliding Doors LOCKED (Flip Deadbolt on Right Frame)"
		return "[E] Close Sliding Doors" if front_door_open else "[E] Open Sliding Doors"
	fd_inter.interacted.connect(func(_p): toggle_front_door(false))
	add_child(fd_inter)

	# Night 7 Heavy Steel Security Shutter (rolled up above entrance until boss outdoor lock-in!)
	front_shutter = Node3D.new()
	front_shutter.position = Vector3(0.0, 3.9, 5.66)
	add_child(front_shutter)
	front_shutter.add_child(_mesh_box(Vector3(3.05, 2.75, 0.14), Vector3(0, 0, 0), _mat("tex_metal_rust", Color(0.36, 0.38, 0.40), 0.62, Vector3(2, 2, 1))))
	var sh_body := StaticBody3D.new()
	sh_body.collision_layer = 1
	var sh_cs := CollisionShape3D.new()
	var sh_box := BoxShape3D.new()
	sh_box.size = Vector3(3.05, 2.75, 0.18)
	sh_cs.shape = sh_box
	sh_body.add_child(sh_cs)
	front_shutter.add_child(sh_body)

	# Front Door Deadbolt Lock Switch on right door frame (x = +1.76, z = 5.32)
	add_child(_mesh_box(Vector3(0.22, 0.34, 0.12), Vector3(1.76, 1.32, 5.32), _mat("tex_metal_rust", Color(0.32, 0.34, 0.36), 0.5)))
	front_door_lock_mat = _emissive_mat(Color(0.2, 0.95, 0.3), 1.8)
	add_child(_mesh_box(Vector3(0.10, 0.10, 0.06), Vector3(1.76, 1.38, 5.24), front_door_lock_mat))
	var lock_inter := Interactable.new()
	lock_inter.position = Vector3(1.76, 1.32, 5.24)
	var lcs := CollisionShape3D.new()
	var lsh := BoxShape3D.new()
	lsh.size = Vector3(0.60, 0.80, 0.60)
	lcs.shape = lsh
	lock_inter.add_child(lcs)
	lock_inter.custom_prompt_callable = func(_p):
		if front_shutter_closed:
			return "Shutter Sealed"
		return "[E] UNLOCK Front Door Deadbolt" if front_door_locked else "[E] LOCK Front Door Deadbolt"
	lock_inter.interacted.connect(func(_p):
		if not front_shutter_closed:
			set_front_door_locked(not front_door_locked)
	)
	add_child(lock_inter)

	# 2. Interior Storage Door (z = -6.0, pivot at x = -6.0)
	storage_door_pivot = _make_hinged_door(Vector3(-6.0, 0.0, -6.0), 1.56, _mat("tex_wood_counter", Color(0.58, 0.50, 0.42), 0.78), "Back Room Door", func():
		storage_door_open = not storage_door_open
		_tween_door(storage_door_pivot, -95.0 if storage_door_open else 0.0)
		AudioManager.play_sfx_3d("sfx_door_open", storage_door_pivot.global_position, -3.0)
	)
	# Crisp EMPLOYEES ONLY sign mounted on store side of partition right next to door!
	_add_framed_poster(Vector3(-3.3, 1.88, -5.85), Vector2(0.76, 0.30), 0.0, "tex_sign_employees", false)

	# 3. Back Steel Exit Door (z = -11.55, pivot at x = -6.0)
	back_door_pivot = _make_hinged_door(Vector3(-6.0, 0.0, -11.55), 1.56, _mat("tex_metal_rust", Color(0.45, 0.48, 0.50), 0.65), "Back Steel Exit Door", func():
		back_door_open = not back_door_open
		_tween_door(back_door_pivot, 95.0 if back_door_open else 0.0)
		AudioManager.play_sfx_3d("sfx_door_open", back_door_pivot.global_position, -1.5, 0.82)
	)


func _build_sliding_door_panel(pos: Vector3, width: float, glass_mat: Material, frame_mat: Material, is_left: bool) -> Node3D:
	var panel := Node3D.new()
	panel.position = pos
	add_child(panel)
	# Glass pane
	panel.add_child(_mesh_box(Vector3(width - 0.14, 2.48, 0.06), Vector3(0, 1.32, 0), glass_mat))
	# Aluminum perimeter frame
	panel.add_child(_mesh_box(Vector3(width, 0.10, 0.10), Vector3(0, 2.58, 0), frame_mat))
	panel.add_child(_mesh_box(Vector3(width, 0.14, 0.10), Vector3(0, 0.10, 0), frame_mat))
	panel.add_child(_mesh_box(Vector3(0.08, 2.60, 0.10), Vector3(-width * 0.5 + 0.04, 1.32, 0), frame_mat))
	panel.add_child(_mesh_box(Vector3(0.08, 2.60, 0.10), Vector3(width * 0.5 - 0.04, 1.32, 0), frame_mat))
	# Horizontal safety bar & vertical steel handle near center seam
	panel.add_child(_mesh_box(Vector3(width - 0.10, 0.07, 0.12), Vector3(0, 1.08, 0), frame_mat))
	var hx := (width * 0.5 - 0.16) if is_left else (-width * 0.5 + 0.16)
	panel.add_child(_mesh_box(Vector3(0.05, 0.42, 0.16), Vector3(hx, 1.24, 0), _mat("", Color(0.82, 0.84, 0.86), 0.3)))
	# Physics solid collider
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(width, 2.62, 0.14)
	cs.shape = sh
	cs.position = Vector3(0, 1.32, 0)
	sb.add_child(cs)
	panel.add_child(sb)
	return panel


func _make_hinged_door(pos: Vector3, width: float, mat: Material, label: String, on_toggle: Callable) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	add_child(pivot)
	pivot.add_child(_mesh_box(Vector3(width, 2.48, 0.10), Vector3(width * 0.5, 1.24, 0.0), mat))
	# Door handle bar
	pivot.add_child(_mesh_box(Vector3(0.24, 0.06, 0.18), Vector3(width - 0.24, 1.12, 0.0), _mat("", Color(0.75, 0.76, 0.78), 0.35)))
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(width, 2.48, 0.14)
	cs.shape = sh
	cs.position = Vector3(width * 0.5, 1.24, 0.0)
	sb.add_child(cs)
	pivot.add_child(sb)

	var inter := Interactable.new()
	var ics := CollisionShape3D.new()
	var ish := BoxShape3D.new()
	ish.size = Vector3(width, 2.35, 0.85)
	ics.shape = ish
	ics.position = Vector3(width * 0.5, 1.2, 0.0)
	inter.add_child(ics)
	inter.prompt_text = "[E] Open / Close " + label
	inter.interacted.connect(func(_p): on_toggle.call())
	pivot.add_child(inter)
	return pivot


func _tween_door(pivot: Node3D, deg_y: float) -> void:
	var tw := create_tween()
	tw.tween_property(pivot, "rotation_degrees:y", deg_y, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _tween_sliding_doors(open_state: bool) -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(front_door_left, "position:x", -1.96 if open_state else -0.68, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(front_door_right, "position:x", 1.96 if open_state else 0.68, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func toggle_front_door(by_customer: bool = false) -> void:
	if front_shutter_closed or front_door_locked:
		AudioManager.play_sfx_3d("sfx_door_lock", Vector3(0, 1.4, 5.5), -2.0, 0.7)
		return
	front_door_open = not front_door_open
	_tween_sliding_doors(front_door_open)
	AudioManager.play_sfx_3d("sfx_door_open", Vector3(0, 1.4, 5.5), -3.5, 1.15)
	if front_door_open:
		AudioManager.play_sfx_3d("sfx_door_chime", Vector3(0, 2.9, 5.2), -3.5)
	if by_customer and front_door_open:
		get_tree().create_timer(2.8).timeout.connect(func():
			if front_door_open and not front_door_locked and not front_shutter_closed:
				front_door_open = false
				_tween_sliding_doors(false)
		)


func set_front_door_locked(locked: bool) -> void:
	front_door_locked = locked
	if locked and front_door_open:
		front_door_open = false
		_tween_sliding_doors(false)
	AudioManager.play_sfx_3d("sfx_door_lock", Vector3(1.76, 1.32, 5.3), 0.0)
	if locked:
		front_door_lock_mat.albedo_color = Color(1.0, 0.16, 0.12)
		front_door_lock_mat.emission = Color(1.0, 0.16, 0.12)
	else:
		front_door_lock_mat.albedo_color = Color(0.2, 0.95, 0.3)
		front_door_lock_mat.emission = Color(0.2, 0.95, 0.3)
	front_door_lock_toggled.emit(locked)


func set_front_shutter_closed(closed: bool, dramatic: bool = false) -> void:
	front_shutter_closed = closed
	if closed:
		front_door_open = false
		_tween_sliding_doors(false)
		# Also close back exit door so boss fight stays strictly in the outdoor arena!
		back_door_open = false
		_tween_door(back_door_pivot, 0.0)
	var target_y := 1.38 if closed else 3.92
	if dramatic:
		AudioManager.play_sfx_3d("sfx_door_bang", Vector3(0, 1.5, 5.6), 5.0, 0.72, 60.0)
		var tw := create_tween()
		tw.tween_property(front_shutter, "position:y", target_y, 0.36).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	else:
		front_shutter.position.y = target_y


func _build_store_interior() -> void:
	# 6 Moody Fluorescent Ceiling Tube Housings + Atmospheric OmniLights (NOT lighthouse bright!)
	var tube_positions := [
		Vector3(-4.0, 3.74, 3.0), Vector3(0.8, 3.74, 3.0), Vector3(4.5, 3.74, 3.0),
		Vector3(-4.0, 3.74, -2.2), Vector3(0.8, 3.74, -2.2), Vector3(4.5, 3.74, -2.2)
	]
	var tube_bulb_mat := _powered_emissive_mat(Color(0.90, 0.96, 0.90), 1.9)
	var tube_housing_mat := _mat("", Color(0.36, 0.37, 0.36), 0.72)
	for p in tube_positions:
		add_child(_mesh_box(Vector3(1.85, 0.10, 0.42), p + Vector3(0, 0.04, 0), tube_housing_mat))
		add_child(_mesh_box(Vector3(1.72, 0.06, 0.28), p, tube_bulb_mat))
		var omni := OmniLight3D.new()
		omni.light_color = Color(0.86, 0.95, 0.87)
		omni.light_energy = 0.82
		omni.omni_range = 7.4
		omni.position = p + Vector3(0, -0.35, 0)
		add_child(omni)
		interior_lights.append(omni)

	# Red Emergency Exit Sign Lamp above front doors (dim eerie crimson glow ONLY above doorway during blackouts!)
	emergency_red_light = OmniLight3D.new()
	emergency_red_light.light_color = Color(1.0, 0.10, 0.06)
	emergency_red_light.light_energy = 0.0
	emergency_red_light.omni_range = 4.2
	emergency_red_light.position = Vector3(0.0, 3.4, 4.9)
	add_child(emergency_red_light)

	# --- REDESIGNED UNOBSTRUCTED CHECKOUT COUNTER (x = -4.2, z: -1.8..+3.4) ---
	# Center z = -0.5..+1.1 is COMPLETELY OPEN so talking face-to-face with customers is effortless!
	var wood := _mat("tex_wood_counter", Color(0.95, 0.92, 0.86), 0.72, Vector3(3, 1, 1))
	var top_mat := _mat("", Color(0.24, 0.24, 0.26), 0.45)
	_add_static_box(Vector3(0.95, 1.0, 5.2), Vector3(-4.2, 0.5, 0.8), wood)
	add_child(_mesh_box(Vector3(1.04, 0.07, 5.28), Vector3(-4.2, 1.02, 0.8), top_mat))
	# South L-return counter closing behind checkout
	_add_static_box(Vector3(3.1, 1.0, 0.85), Vector3(-5.85, 0.5, 3.05), wood)
	add_child(_mesh_box(Vector3(3.16, 0.07, 0.92), Vector3(-5.85, 1.02, 3.05), top_mat))

	# Detailed 3D Multi-Tier Cigarette & Lotto Backwall Merchandiser behind counter (x = -7.15)
	_build_cigarette_backwall()

	# Framed Crisp Posters on Store Walls!
	_add_framed_poster(Vector3(-7.40, 2.02, 4.15), Vector2(0.84, 1.04), 90.0, "tex_poster_missing", true)
	_add_framed_poster(Vector3(-1.4, 2.10, -5.84), Vector2(1.22, 0.96), 0.0, "tex_poster_map", true)
	_add_framed_poster(Vector3(1.2, 2.15, -5.84), Vector2(0.82, 1.02), 0.0, "tex_poster_coffee", true)

	# Detailed Coffee Bar & Hot Dog Roller Station along North Wall (x = +1.2, z = -5.42)
	_add_static_box(Vector3(3.0, 0.98, 0.82), Vector3(1.2, 0.49, -5.42), wood)
	add_child(_mesh_box(Vector3(3.08, 0.07, 0.88), Vector3(1.2, 1.0, -5.42), top_mat))
	# Commercial dual-burner drip coffee brewer + glass carafes + cup stack
	var steel_dark := _mat("", Color(0.18, 0.19, 0.21), 0.40)
	var chrome_mat := _mat("", Color(0.74, 0.76, 0.78), 0.28)
	var hotplate_mat := _powered_emissive_mat(Color(1.0, 0.28, 0.08), 1.4)
	add_child(_mesh_box(Vector3(0.56, 0.56, 0.34), Vector3(0.35, 1.32, -5.52), steel_dark))
	add_child(_mesh_box(Vector3(0.58, 0.10, 0.44), Vector3(0.35, 1.56, -5.46), chrome_mat))
	for cx: float in [0.21, 0.49]:
		add_child(_mesh_cyl(0.085, 0.085, 0.025, Vector3(cx, 1.05, -5.32), hotplate_mat, 10))
		add_child(_mesh_cyl(0.072, 0.092, 0.20, Vector3(cx, 1.16, -5.32), _mat("", Color(0.12, 0.07, 0.04), 0.18), 10))
		add_child(_mesh_box(Vector3(0.025, 0.12, 0.07), Vector3(cx + 0.085, 1.18, -5.32), steel_dark))
	# Stacked white paper coffee cups beside brewer
	add_child(_mesh_cyl(0.048, 0.036, 0.24, Vector3(0.84, 1.16, -5.36), _mat("", Color(0.88, 0.86, 0.80), 0.75), 10))
	# Chrome hot-dog roller grill + curved sneeze-guard glass + 4 sausages
	add_child(_mesh_box(Vector3(0.78, 0.18, 0.46), Vector3(1.62, 1.13, -5.42), chrome_mat))
	var hd_mat := _mat("", Color(0.58, 0.22, 0.14), 0.45)
	for hz: float in [-5.54, -5.46, -5.38, -5.30]:
		var roller := _mesh_cyl(0.016, 0.016, 0.66, Vector3(1.62, 1.24, hz), hd_mat, 8)
		roller.rotation_degrees.z = 90.0
		add_child(roller)
	var sneeze_mat := StandardMaterial3D.new()
	sneeze_mat.albedo_color = Color(0.82, 0.90, 0.94, 0.24)
	sneeze_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sneeze_mat.roughness = 0.12
	add_child(_mesh_box(Vector3(0.76, 0.26, 0.03), Vector3(1.62, 1.35, -5.20), sneeze_mat))
	var sneeze_top := _mesh_box(Vector3(0.76, 0.03, 0.42), Vector3(1.62, 1.48, -5.40), sneeze_mat)
	sneeze_top.rotation_degrees.x = 12.0
	add_child(sneeze_top)

	# Wall Shift Clock above Cigarette Rack
	shift_clock_label = Label3D.new()
	shift_clock_label.text = "11:00 PM"
	shift_clock_label.font_size = 48
	shift_clock_label.modulate = Color(1.0, 0.25, 0.18)
	shift_clock_label.outline_size = 6
	shift_clock_label.position = Vector3(-7.38, 2.92, 0.8)
	shift_clock_label.rotation_degrees.y = 90.0
	add_child(shift_clock_label)

	# --- COUNTER PROPS (High-Detail Sculpted 3D Models, Spaced Neatly Around Open Customer Window!) ---
	# 1. VOICEMAIL LANDLINE PHONE (Left end: x = -4.2, z = -1.25)
	var ph_body_mat := _mat("tex_metal_rust", Color(0.18, 0.19, 0.21), 0.48)
	var ph_dark_mat := _mat("", Color(0.10, 0.10, 0.12), 0.42)
	add_child(_mesh_box(Vector3(0.32, 0.08, 0.34), Vector3(-4.20, 1.09, -1.25), ph_body_mat))
	var ph_wedge := _mesh_box(Vector3(0.28, 0.07, 0.26), Vector3(-4.22, 1.15, -1.25), ph_body_mat)
	ph_wedge.rotation_degrees.z = -14.0
	add_child(ph_wedge)
	# Contoured handset grip + earpiece & mouthpiece cups on cradle
	add_child(_mesh_box(Vector3(0.055, 0.045, 0.24), Vector3(-4.33, 1.22, -1.25), ph_dark_mat))
	add_child(_mesh_cyl(0.042, 0.038, 0.055, Vector3(-4.33, 1.195, -1.36), ph_dark_mat, 8))
	add_child(_mesh_cyl(0.042, 0.038, 0.055, Vector3(-4.33, 1.195, -1.14), ph_dark_mat, 8))
	# Keypad button plate
	add_child(_mesh_box(Vector3(0.12, 0.018, 0.15), Vector3(-4.14, 1.165, -1.24), _mat("", Color(0.68, 0.68, 0.64), 0.6)))
	voicemail_led_mat = _emissive_mat(Color(0.25, 0.04, 0.04), 0.2)
	add_child(_mesh_cyl(0.024, 0.026, 0.032, Vector3(-4.09, 1.175, -1.35), voicemail_led_mat, 8))
	var vm_inter := Interactable.new()
	vm_inter.position = Vector3(-4.2, 1.15, -1.25)
	var vcs := CollisionShape3D.new()
	var vsh := BoxShape3D.new()
	vsh.size = Vector3(0.58, 0.45, 0.58)
	vcs.shape = vsh
	vm_inter.add_child(vcs)
	vm_inter.custom_prompt_callable = func(_p):
		return "[E] Play New Voicemail from Roy!" if voicemail_led_on else "[E] Replay Roy's Voicemail"
	vm_inter.interacted.connect(func(_p): voicemail_interacted.emit())
	add_child(vm_inter)

	# 2. CASH REGISTER (Right-of-center: x = -4.2, z = +1.68)
	var reg_mat := _mat("tex_metal_rust", Color(0.26, 0.28, 0.30), 0.52)
	var reg_key_mat := _mat("", Color(0.76, 0.74, 0.68), 0.6)
	# Heavy steel cash drawer base + key lock
	add_child(_mesh_box(Vector3(0.54, 0.14, 0.54), Vector3(-4.20, 1.12, 1.68), reg_mat))
	add_child(_mesh_box(Vector3(0.03, 0.03, 0.03), Vector3(-4.48, 1.12, 1.68), chrome_mat))
	# Angled upper register housing + keypad deck + white paper receipt roll
	var reg_top := _mesh_box(Vector3(0.42, 0.18, 0.44), Vector3(-4.18, 1.26, 1.68), reg_mat)
	reg_top.rotation_degrees.z = -18.0
	add_child(reg_top)
	var reg_keys := _mesh_box(Vector3(0.24, 0.03, 0.28), Vector3(-4.30, 1.32, 1.66), reg_key_mat)
	reg_keys.rotation_degrees.z = -18.0
	add_child(reg_keys)
	var receipt := _mesh_cyl(0.035, 0.035, 0.09, Vector3(-4.12, 1.40, 1.84), _mat("", Color(0.92, 0.90, 0.84), 0.8), 8)
	receipt.rotation_degrees.x = 90.0
	add_child(receipt)
	# Raised swivel LED total display pole
	add_child(_mesh_cyl(0.022, 0.022, 0.22, Vector3(-4.04, 1.42, 1.56), ph_dark_mat, 8))
	add_child(_mesh_box(Vector3(0.14, 0.12, 0.28), Vector3(-4.04, 1.54, 1.56), ph_dark_mat))
	var reg_led_mat := _powered_emissive_mat(Color(0.22, 0.96, 0.42), 1.3)
	add_child(_mesh_box(Vector3(0.15, 0.075, 0.24), Vector3(-4.04, 1.54, 1.56), reg_led_mat))
	var reg_inter := Interactable.new()
	reg_inter.position = Vector3(-4.2, 1.25, 1.68)
	var rcs := CollisionShape3D.new()
	var rsh := BoxShape3D.new()
	rsh.size = Vector3(0.68, 0.56, 0.68)
	rcs.shape = rsh
	reg_inter.add_child(rcs)
	reg_inter.prompt_text = "[E] Use Cash Register"
	reg_inter.interacted.connect(func(_p): register_interacted.emit())
	add_child(reg_inter)

	# 3. CCTV CRT SECURITY MONITOR (Far right corner: x = -4.28, z = +2.78)
	var crt_mat := _mat("tex_metal_rust", Color(0.22, 0.24, 0.23), 0.55)
	# Front bezel cabinet + tapered CRT rear cathode housing + rubber base pedestal
	add_child(_mesh_box(Vector3(0.32, 0.05, 0.36), Vector3(-4.28, 1.07, 2.78), ph_dark_mat))
	add_child(_mesh_box(Vector3(0.34, 0.42, 0.48), Vector3(-4.34, 1.29, 2.78), crt_mat))
	add_child(_mesh_box(Vector3(0.22, 0.28, 0.32), Vector3(-4.08, 1.29, 2.78), crt_mat))
	# Recessed monitor bezel trim + dual rotary dials
	add_child(_mesh_box(Vector3(0.05, 0.05, 0.48), Vector3(-4.52, 1.48, 2.78), ph_dark_mat))
	add_child(_mesh_box(Vector3(0.05, 0.07, 0.48), Vector3(-4.52, 1.11, 2.78), ph_dark_mat))
	for kz: float in [2.66, 2.74]:
		var knob := _mesh_cyl(0.018, 0.018, 0.025, Vector3(-4.53, 1.11, kz), chrome_mat, 8)
		knob.rotation_degrees.z = 90.0
		add_child(knob)
	counter_monitor_mat = StandardMaterial3D.new()
	counter_monitor_mat.albedo_color = Color(0.8, 0.95, 0.85)
	counter_monitor_mat.emission_enabled = true
	counter_monitor_mat.emission = Color(0.65, 0.85, 0.72)
	counter_monitor_mat.emission_energy_multiplier = 0.78
	counter_monitor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var scr := MeshInstance3D.new()
	var sqm := QuadMesh.new()
	sqm.size = Vector2(0.38, 0.30)
	scr.mesh = sqm
	scr.material_override = counter_monitor_mat
	scr.position = Vector3(-4.515, 1.31, 2.78)
	scr.rotation_degrees.y = -90.0
	add_child(scr)
	var cctv_inter := Interactable.new()
	cctv_inter.position = Vector3(-4.28, 1.28, 2.78)
	var ccs := CollisionShape3D.new()
	var csh := BoxShape3D.new()
	csh.size = Vector3(0.65, 0.58, 0.65)
	ccs.shape = csh
	cctv_inter.add_child(ccs)
	cctv_inter.custom_prompt_callable = func(_p):
		return "[E] CCTV MOTION ALERT! Open 4-Cam Security Monitor" if cctv_alert_active else "[E] Open 4-Cam CCTV Security Monitor"
	cctv_inter.interacted.connect(func(_p): cctv_interacted.emit())
	add_child(cctv_inter)
	cctv_alert_mat = _emissive_mat(Color(0.18, 0.04, 0.04), 0.2)
	add_child(_mesh_cyl(0.022, 0.024, 0.03, Vector3(-4.50, 1.52, 2.62), cctv_alert_mat, 8))

	# 4. VINTAGE 3-STATION FM RADIO + CB TRUCKER TRANSCEIVER (Back shelf behind checkout: x = -7.0, z = -1.8)
	_add_static_box(Vector3(0.62, 1.0, 1.0), Vector3(-7.0, 0.5, -1.8), wood)
	add_child(_mesh_box(Vector3(0.30, 0.26, 0.50), Vector3(-6.98, 1.14, -1.8), _mat("tex_wood_counter", Color(0.46, 0.32, 0.22), 0.7)))
	add_child(_mesh_box(Vector3(0.03, 0.20, 0.44), Vector3(-6.83, 1.14, -1.8), ph_dark_mat))
	var radio_dial_mat := _powered_emissive_mat(Color(1.0, 0.72, 0.28), 0.95)
	add_child(_mesh_box(Vector3(0.02, 0.08, 0.26), Vector3(-6.81, 1.19, -1.84), radio_dial_mat))
	# Rotary brass tuning knobs + CB mic handset clipped to side
	for rkz: float in [-1.64, -1.72]:
		var rk := _mesh_cyl(0.022, 0.022, 0.03, Vector3(-6.80, 1.10, rkz), chrome_mat, 8)
		rk.rotation_degrees.z = 90.0
		add_child(rk)
	add_child(_mesh_box(Vector3(0.06, 0.13, 0.08), Vector3(-6.86, 1.15, -1.51), ph_dark_mat))
	# Chrome telescopic whip antenna + CB incoming broadcast alert LED
	var ant := _mesh_cyl(0.006, 0.011, 0.56, Vector3(-7.08, 1.52, -1.98), chrome_mat, 6)
	ant.rotation_degrees.z = -12.0
	add_child(ant)
	cb_radio_led_mat = _emissive_mat(Color(0.25, 0.18, 0.04), 0.2)
	add_child(_mesh_cyl(0.020, 0.022, 0.03, Vector3(-6.82, 1.29, -1.64), cb_radio_led_mat, 8))
	cb_radio_light = OmniLight3D.new()
	cb_radio_light.light_color = Color(1.0, 0.72, 0.16)
	cb_radio_light.light_energy = 0.0
	cb_radio_light.omni_range = 2.6
	cb_radio_light.position = Vector3(-6.65, 1.32, -1.8)
	add_child(cb_radio_light)
	var rad_inter := Interactable.new()
	rad_inter.position = Vector3(-6.95, 1.18, -1.8)
	var rad_cs := CollisionShape3D.new()
	var rad_sh := BoxShape3D.new()
	rad_sh.size = Vector3(0.85, 0.75, 0.85)
	rad_cs.shape = rad_sh
	rad_inter.add_child(rad_cs)
	rad_inter.custom_prompt_callable = func(_p):
		if cb_alert_active:
			return "[E] TUNE CB RADIO CH. 19 — Incoming Highway 9 Broadcast!"
		if not radio_is_on:
			return "[E] Turn Radio ON (%s)" % RADIO_NAMES[0]
		return "[E] Switch Radio Station (%s)" % RADIO_NAMES[radio_station_idx]
	rad_inter.interacted.connect(func(_p):
		if cb_alert_active:
			cb_radio_interacted.emit()
		else:
			toggle_radio()
	)
	add_child(rad_inter)

	# 5. ROY'S UNDER-COUNTER WEAPON LOCKBOX (Behind counter: x = -5.25, z = +2.3)
	lockbox_node = Node3D.new()
	lockbox_node.position = Vector3(-5.25, 0.28, 2.3)
	add_child(lockbox_node)
	lockbox_node.add_child(_mesh_box(Vector3(0.95, 0.36, 0.52), Vector3.ZERO, _mat("tex_metal_rust", Color(0.35, 0.38, 0.42), 0.55)))
	lockbox_node.add_child(_mesh_box(Vector3(0.14, 0.09, 0.05), Vector3(0.0, 0.04, -0.27), chrome_mat))
	var lb_inter := Interactable.new()
	var lb_cs := CollisionShape3D.new()
	var lb_sh := BoxShape3D.new()
	lb_sh.size = Vector3(1.05, 0.75, 0.85)
	lb_cs.shape = lb_sh
	lb_inter.add_child(lb_cs)
	lb_inter.custom_prompt_callable = func(_p):
		if lockbox_taken:
			return "Roy's Lockbox (Empty — Shotgun & Flare Gun Equipped)"
		if not lockbox_unlocked:
			return "Roy's Steel Lockbox (Locked — 'Bears Only')"
		return "[E] Open Roy's Lockbox (Take 12-Gauge Shotgun & Flare Gun!)"
	lb_inter.interacted.connect(func(_p): lockbox_interacted.emit())
	lockbox_node.add_child(lb_inter)

	# --- HIGH-DETAIL COMMERCIAL GONDOLA AISLES WITH PEGBOARDS, OVERHEAD SIGNS & ENDCAPS ---
	_build_aisle(Vector3(0.8, 0.0, 0.2), "snacks", "tex_shelf_snacks", "oil", "tex_shelf_oil", "AISLE 1", "SNACKS  •  MOTOR OIL", "2 FOR $5\nCHIPS & OIL")
	_build_aisle(Vector3(4.0, 0.0, 0.2), "drinks", "tex_shelf_drinks", "snacks2", "tex_shelf_snacks", "AISLE 2", "DRINKS  •  CANDY & CHIPS", "COLD DEALS\n$1.99 SODA")

	# East Wall Recessed Walk-In Glass-Door Beer & Soda Cooler (x = +6.9)
	_build_walkin_cooler()


func _build_cigarette_backwall() -> void:
	# Authentic 1990s Gas Station Overhead Cigarette Pusher Merchandiser + Lotto Header (x = -7.15, z = +0.8)
	var cab_dark := _mat("tex_metal_rust", Color(0.16, 0.16, 0.18), 0.55)
	var trim_alum := _mat("", Color(0.68, 0.70, 0.72), 0.32)
	var price_mat := _mat("tex_price_strip", Color.WHITE, 0.62, Vector3(3.0, 1.0, 1.0))

	# Outer recessed steel cabinet frame (back wall, top, bottom, left/right side cheeks)
	_add_static_box(Vector3(0.08, 1.88, 3.44), Vector3(-7.34, 1.66, 0.8), cab_dark)
	add_child(_mesh_box(Vector3(0.46, 0.08, 3.46), Vector3(-7.15, 2.58, 0.8), cab_dark))
	add_child(_mesh_box(Vector3(0.46, 0.08, 3.46), Vector3(-7.15, 0.74, 0.8), cab_dark))
	for sz: float in [-0.90, 2.50]:
		add_child(_mesh_box(Vector3(0.46, 1.88, 0.07), Vector3(-7.15, 1.66, sz), cab_dark))
		add_child(_mesh_box(Vector3(0.03, 1.86, 0.04), Vector3(-6.91, 1.66, sz), trim_alum))

	# Backlit amber/white top tobacco signage fascia (shuts OFF cleanly during blackouts!)
	var cig_fascia := _powered_emissive_mat(Color(0.95, 0.86, 0.54), 0.55)
	add_child(_mesh_box(Vector3(0.04, 0.24, 3.30), Vector3(-6.93, 2.42, 0.8), cig_fascia))
	var cig_lbl := Label3D.new()
	cig_lbl.text = "TOBACCO  •  CIGARETTES  •  STATE LOTTO  (18+ ID REQ.)"
	cig_lbl.font_size = 24
	cig_lbl.modulate = Color(0.10, 0.08, 0.06)
	cig_lbl.outline_size = 0
	cig_lbl.position = Vector3(-6.905, 2.42, 0.8)
	cig_lbl.rotation_degrees.y = 90.0
	add_child(cig_lbl)

	# 5 stepped pusher trays stocked with shared-mesh 3D cigarette packs & cartons
	var pack_mesh := BoxMesh.new()
	pack_mesh.size = Vector3(0.18, 0.14, 0.085)
	var strip_mesh := BoxMesh.new()
	strip_mesh.size = Vector3(0.02, 0.035, 3.28)
	var pack_mats: Array[StandardMaterial3D] = [
		_mat("", Color(0.76, 0.15, 0.13), 0.55), # Red full-flavor
		_mat("", Color(0.86, 0.74, 0.34), 0.55), # Gold lights
		_mat("", Color(0.16, 0.52, 0.30), 0.55), # Menthol green
		_mat("", Color(0.18, 0.36, 0.66), 0.55), # Blue ultra-lights
		_mat("", Color(0.84, 0.82, 0.78), 0.58), # Silver/white
		_mat("", Color(0.56, 0.28, 0.14), 0.60), # Cigarillos brown
	]
	var foil_cap_mesh := BoxMesh.new()
	foil_cap_mesh.size = Vector3(0.185, 0.04, 0.087)
	var white_mat := _mat("", Color(0.92, 0.90, 0.86), 0.50)

	var tray_ys: Array[float] = [0.90, 1.18, 1.46, 1.74, 2.02]
	for t_i in range(tray_ys.size()):
		var ty: float = tray_ys[t_i]
		add_child(_mesh_box(Vector3(0.38, 0.024, 3.30), Vector3(-7.13, ty, 0.8), cab_dark))
		var pstrip := MeshInstance3D.new()
		pstrip.mesh = strip_mesh
		pstrip.material_override = price_mat
		pstrip.position = Vector3(-6.935, ty - 0.004, 0.8)
		add_child(pstrip)
		for p_i in range(24):
			var pz: float = -0.76 + float(p_i) * 0.134
			var mat_idx: int = (t_i * 2 + int(p_i / 4)) % pack_mats.size()
			var pk := MeshInstance3D.new()
			pk.mesh = pack_mesh
			pk.material_override = pack_mats[mat_idx]
			pk.position = Vector3(-7.06, ty + 0.084, pz)
			add_child(pk)
			if p_i % 2 == 0:
				var top_band := MeshInstance3D.new()
				top_band.mesh = foil_cap_mesh
				top_band.material_override = white_mat
				top_band.position = Vector3(-7.06, ty + 0.135, pz)
				add_child(top_band)


func _build_walkin_cooler() -> void:
	# Authentic Walk-In Glass-Door Beer & Soda Cooler along East Wall (x = 6.45 .. 7.42, z = -3.3 .. +2.9)
	var casing_mat := _mat("tex_metal_rust", Color(0.22, 0.25, 0.29), 0.44)
	var interior_mat := _mat("", Color(0.11, 0.14, 0.18), 0.65)
	var alum_mat := _mat("", Color(0.72, 0.75, 0.78), 0.28)
	var rubber_mat := _mat("", Color(0.08, 0.09, 0.10), 0.80)
	var wire_mat := _mat("", Color(0.76, 0.78, 0.80), 0.30)

	# Solid collider envelope matching old footprint so nav/player collision stays 100% identical
	_add_invisible_wall(Vector3(0.95, 2.55, 6.2), Vector3(6.95, 1.28, -0.2))

	# Recessed cold interior box (back, top, bottom, north & south insulated walls)
	add_child(_mesh_box(Vector3(0.12, 2.55, 6.20), Vector3(7.36, 1.28, -0.2), interior_mat))
	add_child(_mesh_box(Vector3(0.96, 0.22, 6.24), Vector3(6.94, 0.11, -0.2), casing_mat))
	add_child(_mesh_box(Vector3(0.98, 0.38, 6.26), Vector3(6.94, 2.40, -0.2), casing_mat))
	for end_z: float in [-3.24, 2.84]:
		add_child(_mesh_box(Vector3(0.96, 2.55, 0.16), Vector3(6.94, 1.28, end_z), casing_mat))

	# Illuminated Backlit Top Fascia Banner (shuts OFF cleanly during power blackouts!)
	var fascia_mat := _powered_emissive_mat(Color(0.22, 0.62, 0.96), 0.95)
	add_child(_mesh_box(Vector3(0.04, 0.26, 5.96), Vector3(6.45, 2.40, -0.2), fascia_mat))
	var fascia_lbl := Label3D.new()
	fascia_lbl.text = "ICE COLD DRINKS   •   BEER   •   ENERGY   •   MILK"
	fascia_lbl.font_size = 34
	fascia_lbl.modulate = Color(0.96, 0.98, 1.0)
	fascia_lbl.outline_size = 5
	fascia_lbl.outline_modulate = Color(0.06, 0.16, 0.32)
	fascia_lbl.position = Vector3(6.425, 2.40, -0.2)
	fascia_lbl.rotation_degrees.y = -90.0
	add_child(fascia_lbl)

	# 4 Interior Wire Cooler Racks stocked with 3D cans, PET bottles & 12-pack beer cases!
	var bmeshes := ShelfSlot.get_bottle_meshes()
	var m_red   := _mat("tex_prod_soda_red",   Color.WHITE, 0.34)
	var m_green := _mat("tex_prod_soda_green", Color.WHITE, 0.34)
	var m_blue  := _mat("tex_prod_soda_blue",  Color.WHITE, 0.34)
	var m_cap_r := _mat("", Color(0.78, 0.16, 0.14), 0.42)
	var m_cap_b := _mat("", Color(0.18, 0.46, 0.80), 0.42)
	var case_mesh := BoxMesh.new()
	case_mesh.size = Vector3(0.32, 0.26, 0.36)
	var price_mat := _mat("tex_price_strip", Color.WHITE, 0.58, Vector3(6.0, 1.0, 1.0))

	var cooler_price_quad := QuadMesh.new()
	cooler_price_quad.size = Vector2(5.86, 0.036)
	var rail_dark := _mat("", Color(0.24, 0.26, 0.28), 0.50)

	var cooler_tiers: Array[float] = [0.34, 0.82, 1.30, 1.76]
	for t_i in range(cooler_tiers.size()):
		var ty: float = cooler_tiers[t_i]
		# Wire rack shelf deck + dark metal edge rail + crisp front-facing price strip quad
		add_child(_mesh_box(Vector3(0.68, 0.025, 5.88), Vector3(6.92, ty, -0.2), wire_mat))
		add_child(_mesh_box(Vector3(0.022, 0.040, 5.88), Vector3(6.58, ty - 0.004, -0.2), rail_dark))
		var cpq := MeshInstance3D.new()
		cpq.mesh = cooler_price_quad
		cpq.material_override = price_mat
		cpq.position = Vector3(6.566, ty - 0.004, -0.2)
		cpq.rotation_degrees.y = -90.0
		add_child(cpq)
		var base_y := ty + 0.014

		if t_i == 0:
			# Bottom rack: Heavy 12-Pack Beer & Soda Cases lined up across all 4 cooler doors
			for k in range(13):
				var pz := -2.90 + float(k) * 0.45
				var pm := m_blue if (k % 3 == 0) else (m_red if k % 3 == 1 else m_green)
				var cs_box := MeshInstance3D.new()
				cs_box.mesh = case_mesh
				cs_box.material_override = pm
				cs_box.position = Vector3(6.88, base_y + 0.13, pz)
				add_child(cs_box)
		elif t_i == 3:
			# Top rack: Tall PET Soda Bottles (2 rows deep, brand logo facing -X toward store!)
			for row in range(2):
				var px := 6.72 + float(row) * 0.16
				for k in range(24):
					var pz := -2.96 + float(k) * 0.24
					var bm := m_blue if (k < 8) else (m_red if k < 16 else m_green)
					var cm := m_cap_b if (k < 8) else m_cap_r
					var b := MeshInstance3D.new()
					b.mesh = bmeshes["body"]; b.material_override = bm
					b.position = Vector3(px, base_y + 0.10, pz); b.rotation_degrees.y = 90.0
					add_child(b)
					var nk := MeshInstance3D.new()
					nk.mesh = bmeshes["neck"]; nk.material_override = bm
					nk.position = Vector3(px, base_y + 0.235, pz)
					add_child(nk)
					var cp := MeshInstance3D.new()
					cp.mesh = bmeshes["cap"]; cp.material_override = cm
					cp.position = Vector3(px, base_y + 0.28, pz)
					add_child(cp)
		else:
			# Middle 2 racks: Dense rows of Cold Aluminum Cans (2 rows deep, front logo facing -X!)
			for row in range(2):
				var px := 6.70 + float(row) * 0.15
				for k in range(28):
					var pz := -2.98 + float(k) * 0.205
					var cm := m_green if ((t_i == 2 and k < 14) or (t_i == 1 and k >= 18)) else (m_red if k % 2 == 0 else m_blue)
					var can := MeshInstance3D.new()
					can.mesh = bmeshes["can"]; can.material_override = cm
					can.position = Vector3(px, base_y + 0.11, pz); can.rotation_degrees.y = 90.0
					add_child(can)
					var rim := MeshInstance3D.new()
					rim.mesh = bmeshes["can_top"]; rim.material_override = alum_mat
					rim.position = Vector3(px, base_y + 0.228, pz)
					add_child(rim)

	# 4 Semi-Transparent Glass Cooler Doors + Brushed Aluminum Frames + Chrome Pull Handles
	var cooler_glass := StandardMaterial3D.new()
	cooler_glass.albedo_color = Color(0.76, 0.90, 0.96, 0.18)
	cooler_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cooler_glass.roughness = 0.08
	cooler_glass.metallic = 0.15
	cooler_glass.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	# Horizontal top & bottom aluminum door tracks
	add_child(_mesh_box(Vector3(0.07, 0.06, 6.02), Vector3(6.46, 2.22, -0.2), alum_mat))
	add_child(_mesh_box(Vector3(0.07, 0.06, 6.02), Vector3(6.46, 0.24, -0.2), alum_mat))

	# 5 vertical mullions dividing 4 glass doors + tubular chrome door handles
	var mullions: Array[float] = [-3.15, -1.675, -0.20, 1.275, 2.75]
	for mz: float in mullions:
		add_child(_mesh_box(Vector3(0.07, 2.02, 0.085), Vector3(6.46, 1.23, mz), alum_mat))
		add_child(_mesh_box(Vector3(0.075, 1.98, 0.025), Vector3(6.45, 1.23, mz), rubber_mat))

	for d_i in range(4):
		var z0: float = mullions[d_i]
		var z1: float = mullions[d_i + 1]
		var z_mid: float = (z0 + z1) * 0.5
		var door_w: float = (z1 - z0) - 0.11
		# Glass pane
		add_child(_mesh_box(Vector3(0.018, 1.90, door_w), Vector3(6.47, 1.23, z_mid), cooler_glass))
		# Vertical tubular chrome pull handle + upper/lower standoffs on right side of each door
		var hz: float = z0 + 0.16
		add_child(_mesh_cyl(0.014, 0.014, 0.62, Vector3(6.37, 1.22, hz), alum_mat, 8))
		add_child(_mesh_box(Vector3(0.09, 0.024, 0.024), Vector3(6.415, 1.50, hz), alum_mat))
		add_child(_mesh_box(Vector3(0.09, 0.024, 0.024), Vector3(6.415, 0.94, hz), alum_mat))

	# Cool interior fluorescent cooler lights (shut OFF cleanly during blackouts!)
	for clz: float in [-1.6, 1.2]:
		var cooler_light := OmniLight3D.new()
		cooler_light.light_color = Color(0.62, 0.90, 1.0)
		cooler_light.light_energy = 0.56
		cooler_light.omni_range = 4.2
		cooler_light.position = Vector3(6.15, 1.85, clz)
		add_child(cooler_light)
		interior_lights.append(cooler_light)


func _build_aisle(center: Vector3, slot_a_type: String, tex_a: String, slot_b_type: String, tex_b: String, aisle_num: String, aisle_sub: String, promo_text: String) -> void:
	# Commercial Steel Gondola Fixture: Spine + Perforated Pegboard Backing + Slotted Uprights + Kickplate + Cap Rail
	var spine_mat := _mat("tex_metal_rust", Color(0.24, 0.25, 0.27), 0.58)
	var kick_mat := _mat("", Color(0.14, 0.15, 0.17), 0.68)
	var trim_chrome := _mat("", Color(0.66, 0.68, 0.70), 0.30)
	var peg_mat := _mat("tex_pegboard", Color(0.92, 0.90, 0.86), 0.72, Vector3(4.0, 2.0, 1.0))

	# Center steel spine + static collider
	_add_static_box(Vector3(0.14, 1.86, 4.20), center + Vector3(0.0, 0.93, 0.0), spine_mat)
	# Perforated pegboard backing sheets on both sides of the spine!
	var peg_quad := QuadMesh.new()
	peg_quad.size = Vector2(4.12, 1.62)
	for side_x: float in [-1.0, 1.0]:
		var pq := MeshInstance3D.new()
		pq.mesh = peg_quad
		pq.material_override = peg_mat
		pq.position = center + Vector3(side_x * 0.074, 1.05, 0.0)
		pq.rotation_degrees.y = -90.0 if side_x < 0.0 else 90.0
		add_child(pq)

	# Heavy steel base kickplate deck + brushed chrome floor scuff molding
	_add_static_box(Vector3(0.92, 0.22, 4.26), center + Vector3(0.0, 0.11, 0.0), kick_mat)
	for side_x: float in [-0.465, 0.465]:
		add_child(_mesh_box(Vector3(0.015, 0.04, 4.26), center + Vector3(side_x, 0.04, 0.0), trim_chrome))
	# Vertical slotted steel T-upright posts (South, Center, North) + top metal header cap
	for uz: float in [-2.08, 0.0, 2.08]:
		add_child(_mesh_box(Vector3(0.20, 1.88, 0.065), center + Vector3(0.0, 0.94, uz), spine_mat))
	add_child(_mesh_box(Vector3(0.22, 0.055, 4.26), center + Vector3(0.0, 1.89, 0.0), spine_mat))

	# Double-Sided Hanging Overhead Aisle Category Sign mounted on twin chrome rods!
	var sign_board_mat := _mat("", Color(0.13, 0.26, 0.18), 0.55)
	var sign_border_mat := _mat("", Color(0.84, 0.72, 0.32), 0.48)
	for rz: float in [-0.52, 0.52]:
		add_child(_mesh_cyl(0.012, 0.012, 0.42, center + Vector3(0.0, 2.10, rz), trim_chrome, 6))
	add_child(_mesh_box(Vector3(0.07, 0.34, 1.38), center + Vector3(0.0, 2.26, 0.0), sign_border_mat))
	add_child(_mesh_box(Vector3(0.08, 0.29, 1.32), center + Vector3(0.0, 2.26, 0.0), sign_board_mat))
	for s_dir: float in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = "%s\n%s" % [aisle_num, aisle_sub]
		lbl.font_size = 24
		lbl.modulate = Color(0.96, 0.93, 0.82)
		lbl.outline_size = 4
		lbl.outline_modulate = Color(0.05, 0.10, 0.07)
		lbl.position = center + Vector3(s_dir * 0.046, 2.26, 0.0)
		lbl.rotation_degrees.y = -90.0 if s_dir < 0.0 else 90.0
		add_child(lbl)

	# Clean static 3D shelf displays on South half (y = 1.04 so bottom shelf clears kickplate cleanly!)
	var s_static_a := ShelfSlot.new()
	s_static_a.position = center + Vector3(-0.08, 1.04, 1.04)
	s_static_a.setup(slot_a_type + "_static", "snacks" if slot_a_type.begins_with("snacks") else slot_a_type, get_tex(tex_a), Vector3(0.16, 1.48, 1.92), -1.0)
	add_child(s_static_a)

	var s_static_b := ShelfSlot.new()
	s_static_b.position = center + Vector3(0.08, 1.04, 1.04)
	s_static_b.setup(slot_b_type + "_static", "snacks" if slot_b_type.begins_with("snacks") else slot_b_type, get_tex(tex_b), Vector3(0.16, 1.48, 1.92), 1.0)
	add_child(s_static_b)

	# Interactive restockable 3D shelf slots on North half
	var s1 := ShelfSlot.new()
	s1.position = center + Vector3(-0.08, 1.04, -1.04)
	s1.setup(slot_a_type, "snacks" if slot_a_type.begins_with("snacks") else slot_a_type, get_tex(tex_a), Vector3(0.16, 1.48, 1.92), -1.0)
	add_child(s1)
	shelf_slots[slot_a_type] = s1

	var s2 := ShelfSlot.new()
	s2.position = center + Vector3(0.08, 1.04, -1.04)
	s2.setup(slot_b_type, "snacks" if slot_b_type.begins_with("snacks") else slot_b_type, get_tex(tex_b), Vector3(0.16, 1.48, 1.92), 1.0)
	add_child(s2)
	shelf_slots[slot_b_type] = s2

	# 3-Tier South Endcap Promo Stand facing the Storefront Entrance (+Z)!
	_build_endcap(center + Vector3(0.0, 0.0, 2.13), slot_a_type, promo_text)


func _build_endcap(base_pos: Vector3, style_type: String, promo_text: String) -> void:
	# Authentic Promotional Endcap Display facing +Z toward the front doors
	var shelf_steel := _mat("", Color(0.76, 0.75, 0.71), 0.56)
	var frame_dark := _mat("tex_metal_rust", Color(0.24, 0.25, 0.27), 0.58)
	var promo_red := _mat("", Color(0.76, 0.14, 0.12), 0.48)
	var promo_gold := _mat("", Color(0.92, 0.76, 0.16), 0.45)
	var price_mat := _mat("tex_price_strip", Color.WHITE, 0.60, Vector3(1.0, 1.0, 1.0))

	# Endcap back pegboard + kickplate + side cheek trim
	_add_static_box(Vector3(0.92, 0.22, 0.46), base_pos + Vector3(0.0, 0.11, 0.23), _mat("", Color(0.14, 0.15, 0.17), 0.68))
	add_child(_mesh_box(Vector3(0.92, 1.86, 0.05), base_pos + Vector3(0.0, 0.93, 0.02), frame_dark))
	var ec_peg := QuadMesh.new()
	ec_peg.size = Vector2(0.86, 1.56)
	var ec_pmi := MeshInstance3D.new()
	ec_pmi.mesh = ec_peg
	ec_pmi.material_override = _mat("tex_pegboard", Color(0.92, 0.90, 0.86), 0.72, Vector3(1.0, 2.0, 1.0))
	ec_pmi.position = base_pos + Vector3(0.0, 1.02, 0.052)
	add_child(ec_pmi)

	# Bold Red/Yellow "SPECIAL" Promo Header Card at top of Endcap
	add_child(_mesh_box(Vector3(0.90, 0.30, 0.045), base_pos + Vector3(0.0, 1.76, 0.06), promo_red))
	add_child(_mesh_box(Vector3(0.84, 0.24, 0.05), base_pos + Vector3(0.0, 1.76, 0.065), promo_gold))
	var plbl := Label3D.new()
	plbl.text = promo_text
	plbl.font_size = 24
	plbl.modulate = Color(0.58, 0.06, 0.04)
	plbl.outline_size = 3
	plbl.outline_modulate = Color(1.0, 0.96, 0.82)
	plbl.position = base_pos + Vector3(0.0, 1.76, 0.096)
	add_child(plbl)

	# 3 Endcap Metal Shelves + Price Strips + Stocked 3D Promo Goods!
	var chip_mesh := ShelfSlot.get_chip_bag_mesh()
	var jug_mesh := ShelfSlot.get_oil_jug_mesh()
	var bmeshes := ShelfSlot.get_bottle_meshes()
	var m_chips_r := _mat("tex_prod_chips_red", Color.WHITE, 0.46)
	var m_chips_g := _mat("tex_prod_chips_gold", Color.WHITE, 0.46)
	var m_soda_r  := _mat("tex_prod_soda_red", Color.WHITE, 0.36)
	var m_soda_g  := _mat("tex_prod_soda_green", Color.WHITE, 0.36)
	var m_oil_g   := _mat("tex_prod_oil_gold", Color.WHITE, 0.48)
	var alum_mat  := _mat("", Color(0.76, 0.78, 0.80), 0.30)
	var cap_red   := _mat("", Color(0.78, 0.16, 0.14), 0.45)

	var ec_price_quad := QuadMesh.new()
	ec_price_quad.size = Vector2(0.86, 0.036)
	var ec_rail_dark := _mat("", Color(0.24, 0.26, 0.28), 0.50)

	var ec_ys: Array[float] = [0.40, 0.82, 1.24]
	for t_i in range(ec_ys.size()):
		var ty: float = ec_ys[t_i]
		add_child(_mesh_box(Vector3(0.88, 0.032, 0.38), base_pos + Vector3(0.0, ty, 0.24), shelf_steel))
		add_child(_mesh_box(Vector3(0.88, 0.042, 0.020), base_pos + Vector3(0.0, ty - 0.004, 0.435), ec_rail_dark))
		var epq := MeshInstance3D.new()
		epq.mesh = ec_price_quad
		epq.material_override = price_mat
		epq.position = base_pos + Vector3(0.0, ty - 0.004, 0.448)
		add_child(epq)
		var by := ty + 0.016

		if style_type == "snacks":
			if t_i == 0:
				# Bottom tier: Motor Oil Promo Jugs
				for k in range(4):
					var px := -0.30 + float(k) * 0.20
					var jug := MeshInstance3D.new()
					jug.mesh = jug_mesh; jug.material_override = m_oil_g
					jug.position = base_pos + Vector3(px, by, 0.28)
					add_child(jug)
					var jc := MeshInstance3D.new()
					jc.mesh = bmeshes["cap"]; jc.material_override = cap_red
					jc.position = Vector3(0.055, 0.288, 0.0)
					jug.add_child(jc)
			else:
				# Upper 2 tiers: Puffed BBQ & Nacho Chip Bags facing front entrance!
				for k in range(4):
					var px := -0.30 + float(k) * 0.20
					var bag := MeshInstance3D.new()
					bag.mesh = chip_mesh
					bag.material_override = m_chips_r if (t_i == 2) else m_chips_g
					bag.position = base_pos + Vector3(px, by, 0.27)
					bag.rotation_degrees.x = -6.0
					add_child(bag)
		else:
			if t_i == 0:
				# Bottom tier: Stacked 12-Pack Soda Promo Cases
				for k in range(2):
					var px := -0.21 + float(k) * 0.42
					add_child(_mesh_box(Vector3(0.36, 0.24, 0.30), base_pos + Vector3(px, by + 0.12, 0.25), m_soda_r))
			else:
				# Upper 2 tiers: Promo Energy & Cola Cans (2 rows deep, front logo facing +Z!)
				for row in range(2):
					var pz := 0.32 - float(row) * 0.13
					for k in range(6):
						var px := -0.33 + float(k) * 0.132
						var can := MeshInstance3D.new()
						can.mesh = bmeshes["can"]
						can.material_override = m_soda_g if (t_i == 2) else m_soda_r
						can.position = base_pos + Vector3(px, by + 0.11, pz)
						can.rotation_degrees.y = 180.0
						add_child(can)
						var rim := MeshInstance3D.new()
						rim.mesh = bmeshes["can_top"]; rim.material_override = alum_mat
						rim.position = base_pos + Vector3(px, by + 0.228, pz)
						add_child(rim)


func _build_back_room() -> void:
	# Warm Caged Industrial Ceiling Lamp + Overhead Pipes
	add_child(_mesh_box(Vector3(0.24, 0.24, 0.24), Vector3(0.0, 3.66, -8.8), _mat("", Color(0.28, 0.28, 0.30), 0.6)))
	add_child(_mesh_box(Vector3(0.16, 0.14, 0.16), Vector3(0.0, 3.52, -8.8), _powered_emissive_mat(Color(1.0, 0.88, 0.62), 2.1)))
	var back_light := OmniLight3D.new()
	back_light.light_color = Color(0.98, 0.84, 0.60)
	back_light.light_energy = 0.94
	back_light.omni_range = 8.8
	back_light.position = Vector3(0.0, 3.32, -8.8)
	add_child(back_light)
	interior_lights.append(back_light)

	# Overhead Utility Steel Pipes along ceiling
	var pipe_mat := _mat("tex_metal_rust", Color(0.45, 0.46, 0.48), 0.55)
	for pz: float in [-7.2, -10.4]:
		var pipe := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.06; pc.bottom_radius = 0.06; pc.height = 14.5
		pipe.mesh = pc
		pipe.material_override = pipe_mat
		pipe.position = Vector3(0.0, 3.62, pz)
		pipe.rotation_degrees.z = 90.0
		add_child(pipe)

	# Heavy-Duty Industrial Steel Warehouse Pallet Rack along East Back Wall (x = +6.4, z = -8.7)
	var rack_blue := _mat("tex_metal_rust", Color(0.18, 0.34, 0.50), 0.54)
	var beam_orange := _mat("tex_metal_rust", Color(0.92, 0.40, 0.14), 0.50)
	var pallet_wood := _mat("tex_wood_counter", Color(0.62, 0.50, 0.34), 0.88)
	var tape_mat := _mat("", Color(0.76, 0.66, 0.44), 0.65)
	var label_mat := _mat("", Color(0.92, 0.90, 0.84), 0.80)
	_add_invisible_wall(Vector3(1.55, 2.8, 4.35), Vector3(6.35, 1.4, -8.7))

	# 6 slotted vertical uprights + base footplates + diagonal steel X-bracing at north/south end frames
	for rz: float in [-10.8, -8.7, -6.6]:
		for rx: float in [5.6, 7.1]:
			add_child(_mesh_box(Vector3(0.095, 2.86, 0.095), Vector3(rx, 1.43, rz), rack_blue))
			add_child(_mesh_box(Vector3(0.18, 0.03, 0.18), Vector3(rx, 0.02, rz), rack_blue))
		if absf(rz + 8.7) > 0.5:
			for by: float in [0.55, 1.45, 2.35]:
				var brace_a := _mesh_box(Vector3(1.55, 0.04, 0.04), Vector3(6.35, by, rz), rack_blue)
				brace_a.rotation_degrees.z = 26.0
				add_child(brace_a)
				var brace_b := _mesh_box(Vector3(1.55, 0.04, 0.04), Vector3(6.35, by, rz), rack_blue)
				brace_b.rotation_degrees.z = -26.0
				add_child(brace_b)

	# Safety-orange front/rear load beams + slatted plywood decking + shipping pallets
	for ry: float in [0.98, 1.92, 2.80]:
		for rx: float in [5.6, 7.1]:
			add_child(_mesh_box(Vector3(0.07, 0.11, 4.30), Vector3(rx, ry, -8.7), beam_orange))
		add_child(_mesh_box(Vector3(1.44, 0.045, 4.22), Vector3(6.35, ry + 0.04, -8.7), pallet_wood))
		# Slatted wooden pallets on the middle tiers
		if ry < 2.5:
			for pz: float in [-9.8, -7.6]:
				add_child(_mesh_box(Vector3(1.22, 0.08, 1.24), Vector3(6.32, ry + 0.10, pz), pallet_wood))

	# Stacked taped cardboard stock boxes with white shipping labels!
	var box_specs := [
		{"pos": Vector3(6.28, 1.44, -10.0), "sz": Vector3(0.72, 0.62, 0.72), "yaw": 3.0},
		{"pos": Vector3(6.32, 1.40, -9.15), "sz": Vector3(0.68, 0.54, 0.64), "yaw": -4.0},
		{"pos": Vector3(6.26, 1.44, -7.90), "sz": Vector3(0.76, 0.62, 0.78), "yaw": 2.0},
		{"pos": Vector3(6.34, 1.38, -7.05), "sz": Vector3(0.64, 0.50, 0.62), "yaw": -6.0},
		{"pos": Vector3(6.30, 2.34, -9.75), "sz": Vector3(0.74, 0.60, 0.74), "yaw": -2.0},
		{"pos": Vector3(6.28, 2.32, -8.75), "sz": Vector3(0.70, 0.56, 0.70), "yaw": 5.0},
		{"pos": Vector3(6.32, 2.34, -7.55), "sz": Vector3(0.78, 0.60, 0.74), "yaw": -3.0},
	]
	var cardboard_mat := _mat("tex_cardboard", Color.WHITE, 0.88)
	for bs in box_specs:
		var sz: Vector3 = bs["sz"]
		var bx := _mesh_box(sz, bs["pos"], cardboard_mat)
		bx.rotation_degrees.y = bs["yaw"]
		bx.add_child(_mesh_box(Vector3(sz.x + 0.01, 0.01, 0.08), Vector3(0.0, sz.y * 0.5 + 0.004, 0.0), tape_mat))
		bx.add_child(_mesh_box(Vector3(0.01, 0.14, 0.22), Vector3(-sz.x * 0.5 - 0.005, 0.06, 0.10), label_mat))
		add_child(bx)

	# Banded 55-Gallon Blue & Red Steel Oil Drums under lower beam with rolling ribs & top bung caps!
	var drum_rim_mat := _mat("", Color(0.12, 0.14, 0.16), 0.45)
	var drum_colors := [Color(0.16, 0.36, 0.58), Color(0.16, 0.36, 0.58), Color(0.58, 0.18, 0.16)]
	var drum_zs: Array[float] = [-10.1, -9.2, -7.8]
	for di in range(drum_zs.size()):
		var dz: float = drum_zs[di]
		var dmat := _mat("tex_metal_rust", drum_colors[di], 0.50)
		var drum := _mesh_cyl(0.31, 0.31, 0.86, Vector3(6.32, 0.45, dz), dmat, 10)
		for ry_off: float in [-0.16, 0.16]:
			drum.add_child(_mesh_cyl(0.326, 0.326, 0.035, Vector3(0.0, ry_off, 0.0), drum_rim_mat, 10))
		drum.add_child(_mesh_cyl(0.032, 0.032, 0.03, Vector3(-0.14, 0.44, 0.08), drum_rim_mat, 8))
		add_child(drum)

	# Stacked Spare Tires in NW Corner (x = -6.8, z = -7.0)
	for ty: float in [0.22, 0.48, 0.74]:
		var tire := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = 0.38; tc.bottom_radius = 0.38; tc.height = 0.24; tc.radial_segments = 10
		tire.mesh = tc
		tire.material_override = _mat("", Color(0.08, 0.08, 0.09), 0.9)
		tire.position = Vector3(-6.75, ty, -7.0)
		add_child(tire)

	# MOP & BUCKET STATION + Yellow "WET FLOOR" A-Frame Caution Cone (x = -2.2, z = -10.3)
	var bucket := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.25; bcyl.bottom_radius = 0.19; bcyl.height = 0.44
	bucket.mesh = bcyl
	bucket.material_override = _mat("", Color(0.88, 0.70, 0.14), 0.48)
	bucket.position = Vector3(-2.2, 0.28, -10.3)
	add_child(bucket)
	var mop_stick := MeshInstance3D.new()
	var mcyl := CylinderMesh.new()
	mcyl.top_radius = 0.025; mcyl.bottom_radius = 0.025; mcyl.height = 1.48
	mop_stick.mesh = mcyl
	mop_stick.material_override = _mat("tex_wood_counter", Color(0.85, 0.72, 0.5), 0.7)
	mop_stick.position = Vector3(-2.14, 0.92, -10.3)
	mop_stick.rotation_degrees.z = -12.0
	add_child(mop_stick)
	# Yellow A-frame wet floor sign prop beside bucket
	var wf_a := _mesh_box(Vector3(0.38, 0.64, 0.04), Vector3(-1.45, 0.38, -10.35), _mat("", Color(0.92, 0.76, 0.10), 0.55))
	wf_a.rotation_degrees.x = -14.0
	var wf_b := _mesh_box(Vector3(0.38, 0.64, 0.04), Vector3(-1.45, 0.38, -10.18), _mat("", Color(0.92, 0.76, 0.10), 0.55))
	wf_b.rotation_degrees.x = 14.0
	add_child(wf_a)
	add_child(wf_b)

	var mop_inter := Interactable.new()
	mop_inter.position = Vector3(-2.2, 0.75, -10.3)
	var mcs := CollisionShape3D.new()
	var msh := BoxShape3D.new()
	msh.size = Vector3(1.1, 1.5, 1.1)
	mcs.shape = msh
	mop_inter.add_child(mcs)
	mop_inter.custom_prompt_callable = func(p):
		var held: String = p.held_item if "held_item" in p else "none"
		return "[E] Put Mop Back in Bucket" if held == "mop" else "[E] Grab Mop"
	mop_inter.interacted.connect(func(p):
		if p.has_method("set_held_item"):
			p.set_held_item("none" if p.held_item == "mop" else "mop")
			AudioManager.play_sfx_3d("sfx_box_pickup", Vector3(-2.2, 0.75, -10.3), -3.0, 1.2)
	)
	add_child(mop_inter)

	# INTERACTIVE TRASH BIN IN BACK ROOM (for Taking Out Trash Chore! x = -6.5, z = -9.6)
	var tbin := MeshInstance3D.new()
	var tbc := CylinderMesh.new()
	tbc.top_radius = 0.34; tbc.bottom_radius = 0.28; tbc.height = 0.78
	tbin.mesh = tbc
	tbin.material_override = _mat("", Color(0.28, 0.30, 0.32), 0.65)
	tbin.position = Vector3(-6.5, 0.45, -9.6)
	add_child(tbin)
	_trash_bin_visual = Node3D.new()
	_trash_bin_visual.position = Vector3(-6.5, 0.86, -9.6)
	var tbag := MeshInstance3D.new()
	var tsp := SphereMesh.new()
	tsp.radius = 0.30; tsp.height = 0.46
	tbag.mesh = tsp
	tbag.material_override = _mat("", Color(0.07, 0.08, 0.09), 0.32)
	_trash_bin_visual.add_child(tbag)
	_trash_bin_visual.visible = false
	add_child(_trash_bin_visual)

	var trash_inter := Interactable.new()
	trash_inter.position = Vector3(-6.5, 0.75, -9.6)
	var tcs := CollisionShape3D.new()
	var tsh := BoxShape3D.new()
	tsh.size = Vector3(1.1, 1.3, 1.1)
	tcs.shape = tsh
	trash_inter.add_child(tcs)
	trash_inter.custom_prompt_callable = func(p):
		if not trash_chore_active:
			return "Storage Trash Bin (Empty)"
		var held: String = p.held_item if "held_item" in p else "none"
		return "[E] Put Trash Bag Down" if held == "trash_bag" else "[E] Grab Full Trash Bag (Take to Exterior Dumpster)"
	trash_inter.interacted.connect(func(p):
		if not trash_chore_active:
			return
		if p.has_method("set_held_item"):
			if p.held_item == "trash_bag":
				p.set_held_item("none")
				_trash_bin_visual.visible = true
			else:
				p.set_held_item("trash_bag")
				_trash_bin_visual.visible = false
			AudioManager.play_sfx_3d("sfx_box_pickup", Vector3(-6.5, 0.75, -9.6), -2.5, 0.85)
	)
	add_child(trash_inter)

	# STOCK CRATES ON WOODEN PALLET (Snacks, Drinks, Oil)
	add_child(_mesh_box(Vector3(4.9, 0.14, 1.15), Vector3(2.3, 0.13, -10.3), _mat("tex_wood_counter", Color(0.62, 0.48, 0.32), 0.9)))
	var crates := [
		{"pos": Vector3(0.6, 0.56, -10.3), "type": "snacks", "label": "SNACKS"},
		{"pos": Vector3(2.3, 0.56, -10.3), "type": "drinks", "label": "DRINKS"},
		{"pos": Vector3(4.0, 0.56, -10.3), "type": "oil",    "label": "MOTOR OIL"}
	]
	for c in crates:
		_add_static_box(Vector3(0.84, 0.74, 0.84), c["pos"], _mat("tex_cardboard", Color.WHITE, 0.88))
		var lbl := Label3D.new()
		lbl.text = c["label"] + "\nCRATE"
		lbl.font_size = 32
		lbl.position = c["pos"] + Vector3(0, 0.58, 0.45)
		lbl.modulate = Color(1.0, 0.92, 0.65)
		lbl.outline_size = 5
		add_child(lbl)

		var inter := Interactable.new()
		inter.position = c["pos"] + Vector3(0, 0.15, 0)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.2, 1.2, 1.2)
		cs.shape = sh
		inter.add_child(cs)
		var ctype: String = c["type"]
		var clbl: String = c["label"]
		inter.custom_prompt_callable = func(p):
			var held: String = p.held_item if "held_item" in p else "none"
			return "[E] Drop %s Box" % clbl if held == "box_" + ctype else "[E] Pick Up %s Stock Box" % clbl
		inter.interacted.connect(func(p):
			if p.has_method("set_held_item"):
				p.set_held_item("none" if p.held_item == "box_" + ctype else "box_" + ctype)
				AudioManager.play_sfx_3d("sfx_box_pickup", c["pos"], -2.0)
		)
		add_child(inter)

	# Indoor Ammo Crate (kept in back room)
	ammo_crate_indoor = _build_ammo_crate(Vector3(4.6, 0.40, -7.2))
	ammo_crate_indoor.visible = false


func _build_ammo_crate(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	var olive := _mat("tex_metal_rust", Color(0.32, 0.42, 0.26), 0.65)
	var strap := _mat("", Color(0.18, 0.19, 0.20), 0.5)
	n.add_child(_mesh_box(Vector3(0.95, 0.54, 0.62), Vector3(0, -0.04, 0), olive))
	n.add_child(_mesh_box(Vector3(0.99, 0.12, 0.66), Vector3(0, 0.28, 0), olive))
	for sx: float in [-0.34, 0.34]:
		n.add_child(_mesh_box(Vector3(0.08, 0.68, 0.68), Vector3(sx, 0.02, 0), strap))
	var albl := Label3D.new()
	albl.text = "12G SHELLS\n& FLARES"
	albl.font_size = 32
	albl.modulate = Color(1.0, 0.48, 0.24)
	albl.outline_size = 6
	albl.position = Vector3(0, 0.64, 0)
	albl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	n.add_child(albl)
	var a_light := OmniLight3D.new()
	a_light.light_color = Color(1.0, 0.52, 0.20)
	a_light.light_energy = 0.55
	a_light.omni_range = 3.8
	a_light.position = Vector3(0, 0.8, 0)
	n.add_child(a_light)
	var a_inter := Interactable.new()
	var a_cs := CollisionShape3D.new()
	var a_sh := BoxShape3D.new()
	a_sh.size = Vector3(1.5, 1.3, 1.5)
	a_cs.shape = a_sh
	a_inter.add_child(a_cs)
	a_inter.prompt_text = "[E] Refill 12-Gauge Shells & Flares"
	a_inter.interacted.connect(func(_p): ammo_crate_interacted.emit())
	n.add_child(a_inter)
	return n


func _build_forecourt_and_canopy() -> void:
	# Expanded High-Detail Overhead Gas Canopy (x: -11..+11, z: +10..+19, y = 4.95)
	_add_static_box(Vector3(21.0, 0.82, 9.2), Vector3(0, 5.1, 14.5), _mat("tex_canopy_stripe", Color(0.96, 0.94, 0.90), 0.72, Vector3(6, 1, 1)))
	# Dark underside metal ceiling deck & steel beam ribs
	add_child(_mesh_box(Vector3(20.6, 0.10, 8.8), Vector3(0, 4.66, 14.5), _mat("", Color(0.76, 0.76, 0.74), 0.75)))

	# 4 Sturdy Canopy Pillars with concrete base curbs & NO SMOKING signs!
	for px: float in [-8.2, 8.2]:
		for pz: float in [11.2, 17.8]:
			_add_static_box(Vector3(0.50, 4.7, 0.50), Vector3(px, 2.35, pz), _mat("tex_metal_rust", Color(0.74, 0.22, 0.18), 0.58))
			_add_static_box(Vector3(0.78, 0.45, 0.78), Vector3(px, 0.225, pz), _mat("tex_concrete", Color(0.72, 0.70, 0.66), 0.88))
			if pz < 14.0:
				_add_quad_panel(Vector3(px, 1.75, pz + 0.27), Vector2(0.42, 0.56), 0.0, "tex_sign_nosmoking")
				_add_quad_panel(Vector3(px, 1.75, pz - 0.27), Vector2(0.42, 0.56), 180.0, "tex_sign_nosmoking")

	# 6 Canopy Overhead Recessed LED Fixtures (Atmospheric pools of light surrounded by deep dark woods!)
	var canopy_bulb_mat := _powered_emissive_mat(Color(1.0, 0.94, 0.82), 2.1)
	for lx: float in [-5.2, 0.0, 5.2]:
		for lz: float in [12.4, 16.6]:
			add_child(_mesh_box(Vector3(1.15, 0.08, 0.65), Vector3(lx, 4.60, lz), canopy_bulb_mat))
			var sl := SpotLight3D.new()
			sl.light_color = Color(1.0, 0.91, 0.76)
			sl.light_energy = 2.45
			sl.spot_range = 14.2
			sl.spot_angle = 58.0
			sl.position = Vector3(lx, 4.50, lz)
			sl.rotation_degrees.x = -90.0
			add_child(sl)
			canopy_lights.append(sl)

	# Emergency Halogen Floodlights (for Night 7 Generator Shed Floodlight Override!)
	for fx: float in [-6.5, 0.0, 6.5]:
		var fl := SpotLight3D.new()
		fl.light_color = Color(0.96, 0.99, 1.0)
		fl.light_energy = 0.0
		fl.spot_range = 46.0
		fl.spot_angle = 78.0
		fl.position = Vector3(fx, 4.8, 5.8)
		fl.rotation_degrees = Vector3(-22.0, 180.0, 0.0)
		add_child(fl)
		flood_override_lights.append(fl)

	# GAS PUMP 1 & GAS PUMP 2 (Wider spacing for cars & Night 7 Boss Kiting!)
	pump_1 = GasPump.new()
	pump_1.position = Vector3(-4.8, 0.0, 14.5)
	pump_1.setup(1, get_tex("tex_pump_face"), get_tex("tex_stain_fuel"), get_tex("tex_metal_rust"))
	add_child(pump_1)

	pump_2 = GasPump.new()
	pump_2.position = Vector3(4.8, 0.0, 14.5)
	pump_2.setup(2, get_tex("tex_pump_face"), get_tex("tex_stain_fuel"), get_tex("tex_metal_rust"))
	add_child(pump_2)

	# OUTDOOR NIGHT 7 EMERGENCY AMMO & FLARE CRATE (beside East canopy pillar!)
	ammo_crate_outdoor = _build_ammo_crate(Vector3(9.4, 0.34, 12.0))
	ammo_crate_outdoor.visible = false

	# ROADSIDE ILLUMINATED POLE SIGN ("ROY'S GAS — HWY 9 MILE 44" — Dual Crisp QuadMesh Faces!)
	_add_static_box(Vector3(0.42, 6.8, 0.42), Vector3(-15.5, 3.4, 23.0), _mat("tex_metal_rust", Color(0.32, 0.34, 0.36), 0.7))
	_add_static_box(Vector3(5.0, 2.5, 0.40), Vector3(-15.5, 6.8, 23.0), _mat("tex_metal_rust", Color(0.24, 0.24, 0.26), 0.6))
	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_texture = get_tex("tex_sign_roys")
	sign_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sign_mat.roughness = 0.45
	sign_mat.emission_enabled = true
	sign_mat.emission_texture = get_tex("tex_sign_roys")
	sign_mat.emission_energy_multiplier = 1.15
	_powered_emissive_mats.append({"mat": sign_mat, "energy": 1.15})
	var sq := QuadMesh.new()
	sq.size = Vector2(4.8, 2.38)
	var sf := MeshInstance3D.new()
	sf.mesh = sq; sf.material_override = sign_mat; sf.position = Vector3(-15.5, 6.8, 23.22)
	add_child(sf)
	var sb := MeshInstance3D.new()
	sb.mesh = sq; sb.material_override = sign_mat; sb.position = Vector3(-15.5, 6.8, 22.78); sb.rotation_degrees.y = 180.0
	add_child(sb)
	var sign_glow := OmniLight3D.new()
	sign_glow.light_color = Color(1.0, 0.78, 0.42)
	sign_glow.light_energy = 1.15
	sign_glow.omni_range = 10.5
	sign_glow.position = Vector3(-15.5, 6.8, 24.4)
	add_child(sign_glow)
	canopy_lights.append(sign_glow)

	# Exterior Trash Bin beside Storefront (knocked over on Night 6!)
	trash_bin_node = Node3D.new()
	trash_bin_node.position = Vector3(6.2, 0.0, 6.6)
	add_child(trash_bin_node)
	trash_bin_node.add_child(_mesh_box(Vector3(0.68, 1.05, 0.68), Vector3(0, 0.525, 0), _mat("tex_metal_rust", Color(0.26, 0.34, 0.28), 0.7)))


func _build_east_rest_area() -> void:
	# 1. Detailed Vintage Glass & Aluminum Roadside Payphone Booth (x = +15.0, z = +10.5)
	var booth := Node3D.new()
	booth.position = Vector3(15.0, 0.0, 10.5)
	add_child(booth)
	var alum := _mat("", Color(0.56, 0.58, 0.60), 0.42)
	var steel_dark := _mat("", Color(0.14, 0.15, 0.17), 0.42)
	var bglass := StandardMaterial3D.new()
	bglass.albedo_color = Color(0.75, 0.85, 0.88, 0.20)
	bglass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	booth.add_child(_mesh_box(Vector3(1.18, 0.18, 1.18), Vector3(0, 2.38, 0), _mat("", Color(0.16, 0.32, 0.54), 0.5)))
	booth.add_child(_mesh_box(Vector3(1.12, 0.10, 1.12), Vector3(0, 0.05, 0), _mat("tex_concrete", Color(0.6, 0.6, 0.58), 0.9)))
	for cx: float in [-0.52, 0.52]:
		for cz: float in [-0.52, 0.52]:
			booth.add_child(_mesh_box(Vector3(0.08, 2.35, 0.08), Vector3(cx, 1.18, cz), alum))
	booth.add_child(_mesh_box(Vector3(1.0, 2.1, 0.05), Vector3(0, 1.18, -0.52), bglass))
	booth.add_child(_mesh_box(Vector3(0.05, 2.1, 1.0), Vector3(0.52, 1.18, 0), bglass))
	# Detailed coin-op payphone body + keypad plate + hanging contoured handset + steel cord!
	booth.add_child(_mesh_box(Vector3(0.32, 0.58, 0.22), Vector3(0.28, 1.40, -0.34), steel_dark))
	booth.add_child(_mesh_box(Vector3(0.18, 0.22, 0.03), Vector3(0.28, 1.48, -0.22), alum))
	booth.add_child(_mesh_box(Vector3(0.06, 0.24, 0.06), Vector3(0.09, 1.44, -0.30), steel_dark))
	booth.add_child(_mesh_cyl(0.012, 0.012, 0.36, Vector3(0.14, 1.18, -0.29), alum, 6))
	booth.add_child(_mesh_box(Vector3(0.46, 0.04, 0.28), Vector3(0.22, 0.96, -0.30), alum))
	var pl := OmniLight3D.new()
	pl.light_color = Color(1.0, 0.84, 0.48)
	pl.light_energy = 0.65
	pl.omni_range = 5.4
	pl.position = Vector3(0, 2.15, 0)
	booth.add_child(pl)
	canopy_lights.append(pl)

	# 2. Detailed Coin-Op Air & Water Tire Pump (x = +14.5, z = +16.5)
	_add_static_box(Vector3(0.56, 1.32, 0.46), Vector3(14.5, 0.66, 16.5), _mat("", Color(0.18, 0.42, 0.68), 0.55))
	add_child(_mesh_cyl(0.24, 0.26, 0.16, Vector3(14.5, 1.40, 16.5), alum, 10))
	# Coiled black air hose hanging cleanly on side hook
	add_child(_mesh_cyl(0.02, 0.02, 0.58, Vector3(14.5, 0.92, 16.78), steel_dark, 6))
	add_child(_mesh_cyl(0.02, 0.02, 0.52, Vector3(14.5, 0.90, 16.84), steel_dark, 6))
	var aw_lbl := Label3D.new()
	aw_lbl.text = "AIR / WATER\n50¢"
	aw_lbl.font_size = 28
	aw_lbl.position = Vector3(14.20, 1.05, 16.5)
	aw_lbl.rotation_degrees.y = -90.0
	aw_lbl.modulate = Color(1.0, 0.94, 0.72)
	add_child(aw_lbl)

	# 3. Weathered Wooden Picnic Table near East Pine Treeline (x = +17.8, z = -2.2)
	var wood := _mat("tex_wood_counter", Color(0.56, 0.44, 0.34), 0.92)
	_add_static_box(Vector3(2.2, 0.12, 1.0), Vector3(17.8, 0.78, -2.2), wood)
	_add_static_box(Vector3(2.2, 0.10, 0.36), Vector3(17.8, 0.44, -3.0), wood)
	_add_static_box(Vector3(2.2, 0.10, 0.36), Vector3(17.8, 0.44, -1.4), wood)
	for lx: float in [17.0, 18.6]:
		add_child(_mesh_box(Vector3(0.14, 0.76, 1.8), Vector3(lx, 0.38, -2.2), wood))


func _build_back_alley_and_generator_shed() -> void:
	# Flickering dim sodium lamp above back steel door
	back_alley_light = OmniLight3D.new()
	back_alley_light.light_color = Color(1.0, 0.70, 0.28)
	back_alley_light.light_energy = 0.88
	back_alley_light.omni_range = 8.4
	back_alley_light.position = Vector3(-5.0, 3.25, -12.3)
	add_child(back_alley_light)
	canopy_lights.append(back_alley_light)
	# Steel caged lamp fixture above back exit door
	add_child(_mesh_box(Vector3(0.28, 0.14, 0.34), Vector3(-5.0, 3.44, -12.0), _mat("tex_metal_rust", Color(0.24, 0.25, 0.26), 0.6)))
	add_child(_mesh_cyl(0.08, 0.06, 0.14, Vector3(-5.0, 3.30, -12.08), _powered_emissive_mat(Color(1.0, 0.78, 0.38), 2.0), 8))

	# --- CONCRETE DUMPSTER ENCLOSURE & RIBBED STEEL DUMPSTER (x = +0.5, z = -16.8) ---
	var conc := _mat("tex_brick_ext", Color(0.58, 0.56, 0.52), 0.92)
	_add_static_box(Vector3(4.2, 1.75, 0.24), Vector3(0.5, 0.875, -18.2), conc)
	_add_static_box(Vector3(0.24, 1.75, 2.8), Vector3(-1.55, 0.875, -16.8), conc)
	_add_static_box(Vector3(0.24, 1.75, 2.8), Vector3(2.55, 0.875, -16.8), conc)

	var dump_green := _mat("tex_metal_rust", Color(0.20, 0.38, 0.24), 0.75)
	var dump_dark := _mat("tex_metal_rust", Color(0.14, 0.15, 0.16), 0.62)
	_add_static_box(Vector3(2.6, 1.48, 1.60), Vector3(0.5, 0.74, -16.8), dump_green)
	# Steel reinforcing ribs + side forklift pockets on dumpster!
	for rx: float in [-0.45, 0.50, 1.45]:
		add_child(_mesh_box(Vector3(0.10, 1.40, 1.66), Vector3(rx, 0.74, -16.8), dump_green))
	add_child(_mesh_box(Vector3(2.84, 0.22, 0.34), Vector3(0.5, 0.78, -16.8), dump_dark))
	dumpster_lid_pivot = Node3D.new()
	dumpster_lid_pivot.position = Vector3(0.5, 1.52, -17.6)
	add_child(dumpster_lid_pivot)
	dumpster_lid_pivot.add_child(_mesh_box(Vector3(1.28, 0.10, 1.70), Vector3(-0.68, 0.04, 0.80), dump_dark))
	dumpster_lid_pivot.add_child(_mesh_box(Vector3(1.28, 0.10, 1.70), Vector3(0.68, 0.04, 0.80), dump_dark))
	for bp in [Vector3(-1.1, 0.32, -16.4), Vector3(2.05, 0.30, -16.6)]:
		var bag := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.34; sp.height = 0.56
		bag.mesh = sp
		bag.material_override = _mat("", Color(0.07, 0.08, 0.09), 0.35)
		bag.position = bp
		add_child(bag)

	# Interactive Dumpster Trash Drop-Off
	var dump_inter := Interactable.new()
	dump_inter.position = Vector3(0.5, 1.1, -15.6)
	var dcs := CollisionShape3D.new()
	var dsh := BoxShape3D.new()
	dsh.size = Vector3(3.0, 1.8, 1.8)
	dcs.shape = dsh
	dump_inter.add_child(dcs)
	dump_inter.custom_prompt_callable = func(p):
		var held: String = p.held_item if "held_item" in p else "none"
		if held == "trash_bag":
			return "[E] Toss Trash Bag into Dumpster"
		return ""
	dump_inter.interacted.connect(func(p):
		if p.has_method("set_held_item") and p.held_item == "trash_bag":
			p.set_held_item("none")
			trash_chore_active = false
			AudioManager.play_sfx_3d("sfx_box_pickup", Vector3(0.5, 1.1, -16.5), 0.0, 0.72)
			trash_dumped.emit()
	)
	add_child(dump_inter)

	# --- REBUILT INDUSTRIAL DIESEL GENERATOR & CIRCUIT BREAKER SHED (NW: x = -12.8, z = -15.2) ---
	# Concrete foundation slab (top surface y = 0.20)
	_add_static_box(Vector3(4.5, 0.20, 3.8), Vector3(-12.8, 0.10, -15.2), _mat("tex_concrete", Color(0.64, 0.62, 0.58), 0.92, Vector3(2, 2, 1)))

	var shed_wall_mat := _mat("tex_metal_rust", Color(0.46, 0.48, 0.46), 0.74, Vector3(2, 2, 1))
	var steel_beam_mat := _mat("tex_metal_rust", Color(0.24, 0.25, 0.27), 0.62)
	var roof_mat := _mat("tex_metal_rust", Color(0.32, 0.21, 0.18), 0.72)

	# Open-front steel shelter walls (North back wall, West wall, East wall) + 4 vertical I-beam posts!
	_add_static_box(Vector3(4.2, 2.70, 0.20), Vector3(-12.8, 1.55, -16.90), shed_wall_mat)
	_add_static_box(Vector3(0.20, 2.70, 3.4), Vector3(-14.80, 1.55, -15.20), shed_wall_mat)
	_add_static_box(Vector3(0.20, 2.70, 3.4), Vector3(-10.80, 1.55, -15.20), shed_wall_mat)
	for px: float in [-14.78, -10.82]:
		for pz: float in [-16.86, -13.56]:
			add_child(_mesh_box(Vector3(0.18, 2.76, 0.18), Vector3(px, 1.56, pz), steel_beam_mat))
	# Solid right-front electrical control wall panel holding yellow sign + BreakerBox (x = -11.58, z = -13.56)
	_add_static_box(Vector3(1.56, 2.70, 0.18), Vector3(-11.58, 1.55, -13.56), shed_wall_mat)

	# Pitched corrugated metal roof overhang
	var sroof := _mesh_box(Vector3(4.7, 0.14, 4.1), Vector3(-12.8, 2.94, -15.2), roof_mat)
	sroof.rotation_degrees.x = 5.5
	add_child(sroof)

	# --- HIGH-DETAIL 3D INDUSTRIAL DIESEL GENERATOR UNIT INSIDE OPEN LEFT BAY ---
	var gen_skid_mat := _mat("", Color(0.14, 0.15, 0.16), 0.58)
	var gen_body_mat := _mat("tex_metal_rust", Color(0.72, 0.54, 0.14), 0.52) # Caterpillar industrial yellow-ochre
	var gen_eng_mat := _mat("tex_metal_rust", Color(0.28, 0.30, 0.32), 0.50)
	var fuel_red_mat := _mat("tex_metal_rust", Color(0.62, 0.14, 0.12), 0.48)
	var pipe_steel := _mat("tex_metal_rust", Color(0.38, 0.40, 0.42), 0.42)

	# Heavy steel base skid frame seated on concrete slab (y = 0.20..0.38)
	_add_static_box(Vector3(1.90, 0.18, 2.20), Vector3(-13.55, 0.29, -15.10), gen_skid_mat)
	# Main diesel engine & alternator housing block
	_add_static_box(Vector3(1.36, 1.18, 1.72), Vector3(-13.55, 0.96, -15.10), gen_body_mat)
	# Slatted dark front radiator grille (faces South +Z)
	add_child(_mesh_box(Vector3(0.96, 0.78, 0.08), Vector3(-13.55, 0.98, -14.22), gen_skid_mat))
	for ry: float in [0.70, 0.82, 0.94, 1.06, 1.18, 1.30]:
		add_child(_mesh_box(Vector3(0.92, 0.028, 0.10), Vector3(-13.55, ry, -14.20), pipe_steel))
	# Alternator drum protruding on North end + side inspection louvres
	var alt_drum := _mesh_cyl(0.36, 0.36, 0.54, Vector3(-13.55, 0.88, -16.12), gen_eng_mat, 10)
	alt_drum.rotation_degrees.x = 90.0
	add_child(alt_drum)
	# Red horizontal cylindrical auxiliary diesel fuel tank along West side + brass filler cap
	var ftank := _mesh_cyl(0.26, 0.26, 1.24, Vector3(-14.34, 0.74, -15.05), fuel_red_mat, 10)
	ftank.rotation_degrees.x = 90.0
	add_child(ftank)
	add_child(_mesh_cyl(0.05, 0.05, 0.10, Vector3(-14.34, 1.02, -14.70), _mat("", Color(0.76, 0.62, 0.22), 0.35), 8))
	# Properly routed exhaust muffler drum & vertical exhaust stack exiting cleanly through WEST-REAR roof!
	var muffler := _mesh_cyl(0.14, 0.14, 0.78, Vector3(-13.95, 1.78, -15.65), pipe_steel, 10)
	muffler.rotation_degrees.x = 90.0
	add_child(muffler)
	# Vertical manifold elbow rising from engine top into muffler
	add_child(_mesh_cyl(0.055, 0.055, 0.34, Vector3(-13.95, 1.62, -15.32), pipe_steel, 8))
	# Vertical exhaust stack pipe rising cleanly from rear of muffler THROUGH roof corner (+ angled rain cap)!
	add_child(_mesh_cyl(0.062, 0.062, 1.95, Vector3(-13.95, 2.75, -15.96), pipe_steel, 8))
	add_child(_mesh_cyl(0.11, 0.11, 0.09, Vector3(-13.95, 3.04, -15.96), gen_skid_mat, 8)) # Weatherproof roof collar!
	var rain_cap := _mesh_box(Vector3(0.18, 0.025, 0.18), Vector3(-13.95, 3.74, -15.96), gen_skid_mat)
	rain_cap.rotation_degrees.x = -22.0
	add_child(rain_cap)

	# Electrical Conduit Junction Box on East face of generator — cleanly mates with BreakerBox side pipe!
	add_child(_mesh_box(Vector3(0.42, 0.52, 0.56), Vector3(-12.70, 1.06, -13.66), gen_eng_mat))
	# Horizontal armored power feed conduit connecting generator block -> junction box
	var jfeed := _mesh_cyl(0.042, 0.042, 0.82, Vector3(-12.82, 1.06, -14.22), pipe_steel, 8)
	jfeed.rotation_degrees.x = 90.0
	add_child(jfeed)

	# Crisp Yellow DANGER AUX GENERATOR sign mounted cleanly on right-front panel ABOVE BreakerBox!
	_add_quad_panel(Vector3(-11.58, 2.24, -13.45), Vector2(1.36, 0.66), 0.0, "tex_sign_generator")

	# Caged Red Rooftop Generator Fault Beacon Lamp + Tight Blinking Light
	_beacon_dome_mat = _emissive_mat(Color(0.28, 0.04, 0.03), 0.0)
	add_child(_mesh_cyl(0.08, 0.09, 0.10, Vector3(-12.8, 3.12, -13.55), gen_skid_mat, 8))
	add_child(_mesh_cyl(0.065, 0.075, 0.14, Vector3(-12.8, 3.24, -13.55), _beacon_dome_mat, 8))
	generator_beacon_light = OmniLight3D.new()
	generator_beacon_light.light_color = Color(1.0, 0.14, 0.08)
	generator_beacon_light.light_energy = 0.0
	generator_beacon_light.omni_range = 6.5
	generator_beacon_light.position = Vector3(-12.8, 3.36, -13.45)
	add_child(generator_beacon_light)

	# CIRCUIT BREAKER BOX mounted cleanly below the yellow sign on right-front steel panel!
	breaker_box = BreakerBox.new()
	breaker_box.position = Vector3(-11.58, 1.24, -13.42)
	breaker_box.rotation_degrees.y = 0.0
	breaker_box.setup(get_tex("tex_breaker_panel"))
	add_child(breaker_box)


func _build_pine_forest() -> void:
	# GPU-INSTANCED MULTIMESH FOREST (Reduces ~504 individual MeshInstance3D draw calls down to 2!)
	var bark_mat := _mat("tex_pine_bark", Color(0.5, 0.44, 0.38), 0.92)
	var leaf_mat := _mat("tex_pine_needles", Color(0.50, 0.62, 0.52), 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 441999

	var positions: Array[Vector3] = []
	for i in range(54):
		positions.append(Vector3(rng.randf_range(-52.0, 52.0), 0.0, rng.randf_range(37.5, 54.0)))
	for i in range(44):
		positions.append(Vector3(rng.randf_range(-46.0, 46.0), 0.0, rng.randf_range(-40.0, -22.5)))
	for i in range(28):
		positions.append(Vector3(rng.randf_range(-46.0, -26.0), 0.0, rng.randf_range(-21.0, 24.0)))
		positions.append(Vector3(rng.randf_range(26.0, 46.0), 0.0, rng.randf_range(-21.0, 24.0)))

	var tree_count := positions.size()

	# 1. Shared Trunk MultiMesh
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16; trunk_mesh.bottom_radius = 0.34; trunk_mesh.height = 1.0; trunk_mesh.radial_segments = 6
	var trunk_mm := MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunk_mm.mesh = trunk_mesh
	trunk_mm.instance_count = tree_count
	var trunk_mmi := MultiMeshInstance3D.new()
	trunk_mmi.multimesh = trunk_mm
	trunk_mmi.material_override = bark_mat
	add_child(trunk_mmi)

	# 2. Shared Foliage Cone MultiMesh (3 tiers per tree)
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.05; cone_mesh.bottom_radius = 1.0; cone_mesh.height = 1.0; cone_mesh.radial_segments = 6
	var leaf_mm := MultiMesh.new()
	leaf_mm.transform_format = MultiMesh.TRANSFORM_3D
	leaf_mm.mesh = cone_mesh
	leaf_mm.instance_count = tree_count * 3
	var leaf_mmi := MultiMeshInstance3D.new()
	leaf_mmi.multimesh = leaf_mm
	leaf_mmi.material_override = leaf_mat
	add_child(leaf_mmi)

	for idx in range(tree_count):
		var p: Vector3 = positions[idx]
		var h := rng.randf_range(7.2, 13.0)
		var yaw := rng.randf_range(0.0, TAU)
		var rot_b := Basis(Vector3.UP, yaw)

		var t_basis := rot_b.scaled(Vector3(1.0, h * 0.42, 1.0))
		trunk_mm.set_instance_transform(idx, Transform3D(t_basis, p + Vector3(0.0, h * 0.21, 0.0)))

		for tier in range(3):
			var r_bot := (2.3 - tier * 0.44) * rng.randf_range(0.85, 1.15)
			var c_basis := rot_b.scaled(Vector3(r_bot, h * 0.34, r_bot))
			var c_pos := p + Vector3(0.0, h * (0.38 + tier * 0.22), 0.0)
			leaf_mm.set_instance_transform(idx * 3 + tier, Transform3D(c_basis, c_pos))

	# Expanded perimeter boundary walls
	_add_invisible_wall(Vector3(110, 7, 1), Vector3(0, 3.5, 34.8))
	_add_invisible_wall(Vector3(110, 7, 1), Vector3(0, 3.5, -22.5))
	_add_invisible_wall(Vector3(1, 7, 70), Vector3(-26.0, 3.5, 6.0))
	_add_invisible_wall(Vector3(1, 7, 70), Vector3(26.0, 3.5, 6.0))


func _build_cctv_system() -> void:
	var cam_configs := [
		{"pos": Vector3(-7.0, 3.9, 6.2),    "look": Vector3(0.0, 1.2, 15.0),   "fov": 70.0}, # CAM 01 PUMPS
		{"pos": Vector3(10.0, 4.4, 18.0),   "look": Vector3(0.0, 1.7, 6.0),    "fov": 66.0}, # CAM 02 STOREFRONT
		{"pos": Vector3(-7.0, 3.9, -12.0),  "look": Vector3(-4.5, 1.1, -16.2), "fov": 76.0}, # CAM 03 BACK ALLEY & SHED
		{"pos": Vector3(0.0, 4.6, 19.2),    "look": Vector3(1.5, 2.0, 36.5),   "fov": 44.0}  # CAM 04 MILE 44 WOODS
	]
	for cfg in cam_configs:
		var vp := SubViewport.new()
		vp.size = Vector2i(288, 180)
		vp.own_world_3d = false
		# Optimized: never burn GPU rendering all 4 hidden cameras every frame; throttled on-demand in _process()!
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var cam := Camera3D.new()
		cam.fov = cfg["fov"]
		cam.far = 95.0
		cam.current = true
		vp.add_child(cam)
		add_child(vp)
		cam.global_position = cfg["pos"]
		cam.look_at(cfg["look"], Vector3.UP)
		cctv_viewports.append(vp)
		cctv_cameras.append(cam)

	if cctv_viewports.size() > 0 and counter_monitor_mat:
		cctv_viewports[0].render_target_update_mode = SubViewport.UPDATE_ONCE
		counter_monitor_mat.albedo_texture = cctv_viewports[0].get_texture()
		counter_monitor_mat.emission_texture = cctv_viewports[0].get_texture()


func _build_passing_highway_car() -> void:
	_passing_car = Node3D.new()
	_passing_car.position = Vector3(-68, 0.35, 28.6)
	_passing_car.visible = false
	var body_m := _mat("", Color(0.14, 0.16, 0.22), 0.44)
	var glass_m := _mat("", Color(0.06, 0.08, 0.11), 0.16)
	var tire_m := _mat("", Color(0.06, 0.06, 0.07), 0.90)
	_passing_car.add_child(_mesh_box(Vector3(4.5, 0.66, 1.92), Vector3(0, 0.54, 0), body_m))
	_passing_car.add_child(_mesh_box(Vector3(1.85, 0.54, 1.66), Vector3(-0.20, 1.12, 0), body_m))
	var wf := _mesh_box(Vector3(0.08, 0.60, 1.58), Vector3(0.84, 1.08, 0), glass_m)
	wf.rotation_degrees.z = 32.0
	_passing_car.add_child(wf)
	var wr := _mesh_box(Vector3(0.08, 0.58, 1.58), Vector3(-1.26, 1.08, 0), glass_m)
	wr.rotation_degrees.z = -34.0
	_passing_car.add_child(wr)
	for wx: float in [-1.35, 1.35]:
		for wz: float in [-0.94, 0.94]:
			var wh := _mesh_cyl(0.36, 0.36, 0.24, Vector3(wx, 0.32, wz), tire_m, 10)
			wh.rotation_degrees.x = 90.0
			_passing_car.add_child(wh)
	for hz: float in [-0.68, 0.68]:
		_passing_car.add_child(_mesh_box(Vector3(0.10, 0.18, 0.30), Vector3(2.26, 0.60, hz), _emissive_mat(Color(1.0, 0.95, 0.78), 2.5)))
		_passing_car.add_child(_mesh_box(Vector3(0.10, 0.18, 0.30), Vector3(-2.26, 0.60, hz), _emissive_mat(Color(1.0, 0.12, 0.1), 2.0)))
		var hl := SpotLight3D.new()
		hl.light_color = Color(1.0, 0.95, 0.78)
		hl.light_energy = 5.5
		hl.spot_range = 34.0
		hl.spot_angle = 40.0
		hl.position = Vector3(2.38, 0.64, hz)
		hl.rotation_degrees.y = -90.0
		_passing_car.add_child(hl)
	add_child(_passing_car)


func _build_ambient_audio() -> void:
	radio_player = AudioStreamPlayer3D.new()
	radio_player.stream = AudioManager.load_wav("res://assets/audio/music/mus_radio_lofi.wav", true)
	radio_player.volume_db = -8.5
	radio_player.max_distance = 19.0
	radio_player.position = Vector3(-6.9, 1.25, -1.8)
	add_child(radio_player)
	radio_player.play()

	fluorescent_hum_player = AudioStreamPlayer3D.new()
	fluorescent_hum_player.stream = AudioManager.load_wav("res://assets/audio/sfx/sfx_fluorescent_hum.wav", true)
	fluorescent_hum_player.volume_db = -18.0
	fluorescent_hum_player.max_distance = 17.0
	fluorescent_hum_player.position = Vector3(0.0, 3.5, 0.0)
	add_child(fluorescent_hum_player)
	fluorescent_hum_player.play()


func set_trash_chore_active(active: bool) -> void:
	trash_chore_active = active
	if _trash_bin_visual:
		_trash_bin_visual.visible = active


func set_power_state(is_on: bool) -> void:
	power_is_on = is_on
	for l in interior_lights:
		l.visible = is_on
	for l in canopy_lights:
		l.visible = is_on

	# Kill ALL glowing light bulbs, signs, and screens during blackouts — true pitch-black horror!
	for entry in _powered_emissive_mats:
		var pm: StandardMaterial3D = entry["mat"]
		pm.emission_energy_multiplier = float(entry["energy"]) if is_on else 0.0
	open_sign_mat.emission_energy_multiplier = 2.0 if is_on else 0.0
	if beer_sign_mat:
		beer_sign_mat.emission_energy_multiplier = 1.7 if is_on else 0.0
	if counter_monitor_mat:
		counter_monitor_mat.emission_energy_multiplier = 0.78 if is_on else 0.04

	# Drop ambient & moonlight to NEAR PITCH BLACK (zifiri karanlık) when power cuts out!
	if world_env and world_env.environment:
		var env := world_env.environment
		if is_on:
			env.background_color = Color(0.003, 0.005, 0.009)
			env.ambient_light_color = Color(0.028, 0.036, 0.052)
			env.ambient_light_energy = 0.065
			env.fog_light_color = Color(0.008, 0.011, 0.018)
			env.fog_density = 0.044
			sun_light.light_energy = 0.032
		else:
			env.background_color = Color(0.001, 0.001, 0.002)
			env.ambient_light_color = Color(0.010, 0.012, 0.018)
			env.ambient_light_energy = 0.005
			env.fog_light_color = Color(0.001, 0.0015, 0.003)
			env.fog_density = 0.056
			sun_light.light_energy = 0.003

	emergency_red_light.light_energy = 0.0 if is_on else 0.24
	if fluorescent_hum_player:
		if is_on and not fluorescent_hum_player.playing:
			fluorescent_hum_player.play()
		elif not is_on and fluorescent_hum_player.playing:
			fluorescent_hum_player.stop()
	if radio_player:
		if is_on and radio_is_on and not radio_player.playing:
			radio_player.play()
		elif not is_on and radio_player.playing:
			radio_player.stop()
	if not is_on:
		breaker_box.trip_power()
		AudioManager.play_sfx("sfx_breaker_trip", -1.0)
	else:
		breaker_box.reset_power()
		if generator_beacon_light:
			generator_beacon_light.light_energy = 0.0
		if _beacon_dome_mat:
			_beacon_dome_mat.emission_energy_multiplier = 0.0


func trigger_floodlight_flash() -> void:
	for fl in flood_override_lights:
		fl.light_energy = 18.0
		var tw := create_tween()
		tw.tween_interval(7.5)
		tw.tween_property(fl, "light_energy", 0.0, 2.5)


func set_radio_station(idx: int) -> void:
	radio_station_idx = posmod(idx, RADIO_TRACKS.size())
	radio_is_on = true
	if radio_player:
		var track: String = RADIO_TRACKS[radio_station_idx]
		var stream := AudioManager.load_wav("res://assets/audio/music/%s.wav" % track, true)
		if stream:
			radio_player.stream = stream
			if power_is_on:
				radio_player.play()


func toggle_radio() -> void:
	AudioManager.play_sfx_3d("sfx_flashlight_click", radio_player.global_position, -3.0)
	if not radio_is_on:
		set_radio_station(0)
	elif radio_station_idx < RADIO_TRACKS.size() - 1:
		set_radio_station(radio_station_idx + 1)
	else:
		radio_is_on = false
		if radio_player:
			radio_player.stop()


func set_cctv_active_camera(idx: int) -> void:
	_cctv_active_cam_idx = idx
	_cctv_refresh_accum = 1.0 # Force immediate frame refresh on switch!
	if idx >= 0 and idx < cctv_viewports.size():
		cctv_viewports[idx].render_target_update_mode = SubViewport.UPDATE_ONCE


func trigger_radio_static_burst() -> void:
	AudioManager.play_sfx_3d("sfx_radio_static", radio_player.global_position, 2.0, randf_range(0.9, 1.1), 26.0)


func set_voicemail_blinking(active: bool) -> void:
	voicemail_led_on = active
	if not active:
		voicemail_led_mat.emission_energy_multiplier = 0.15


func set_cb_radio_alert(active: bool) -> void:
	cb_alert_active = active
	if active:
		trigger_radio_static_burst()
	else:
		if cb_radio_led_mat:
			cb_radio_led_mat.emission_energy_multiplier = 0.2
		if cb_radio_light:
			cb_radio_light.light_energy = 0.0


func set_cctv_alert(active: bool) -> void:
	cctv_alert_active = active
	if not active and cctv_alert_mat:
		cctv_alert_mat.albedo_color = Color(0.18, 0.04, 0.04)
		cctv_alert_mat.emission = Color(0.18, 0.04, 0.04)
		cctv_alert_mat.emission_energy_multiplier = 0.2


func set_dumpster_lid_anomaly(rattling: bool) -> void:
	_dumpster_lid_rattling = rattling
	if dumpster_lid_pivot and not rattling:
		dumpster_lid_pivot.rotation_degrees.x = 0.0


func set_clock_text(text_str: String) -> void:
	if shift_clock_label:
		shift_clock_label.text = text_str


func knock_over_trash_bin(knocked: bool) -> void:
	if trash_bin_node:
		trash_bin_node.rotation_degrees = Vector3(0, 25, 86) if knocked else Vector3.ZERO
		trash_bin_node.position = Vector3(6.4, 0.34, 7.0) if knocked else Vector3(6.2, 0.0, 6.6)


func set_dawn_lighting(is_dawn: bool) -> void:
	if not world_env or not world_env.environment:
		return
	var env := world_env.environment
	if is_dawn:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(env, "background_color", Color(0.58, 0.38, 0.28), 3.5)
		tw.tween_property(env, "fog_light_color", Color(0.68, 0.48, 0.34), 3.5)
		tw.tween_property(env, "fog_density", 0.014, 3.5)
		tw.tween_property(env, "ambient_light_color", Color(0.85, 0.66, 0.50), 3.5)
		tw.tween_property(env, "ambient_light_energy", 1.15, 3.5)
		tw.tween_property(sun_light, "light_color", Color(1.0, 0.74, 0.46), 3.5)
		tw.tween_property(sun_light, "light_energy", 1.35, 3.5)
	else:
		env.background_color = Color(0.003, 0.005, 0.009)
		env.fog_light_color = Color(0.008, 0.011, 0.018)
		env.fog_density = 0.044
		env.ambient_light_color = Color(0.028, 0.036, 0.052)
		env.ambient_light_energy = 0.065
		sun_light.light_color = Color(0.22, 0.32, 0.54)
		sun_light.light_energy = 0.032


func _process(delta: float) -> void:
	# Throttled CCTV SubViewport Rendering (~20 FPS active cam when open, ~5.5 FPS CAM 01 preview when closed!)
	if cctv_viewports.size() > 0:
		_cctv_refresh_accum += delta
		var interval := 0.05 if _cctv_active_cam_idx >= 0 else 0.18
		if _cctv_refresh_accum >= interval:
			_cctv_refresh_accum = 0.0
			var target_idx := _cctv_active_cam_idx if (_cctv_active_cam_idx >= 0 and _cctv_active_cam_idx < cctv_viewports.size()) else 0
			cctv_viewports[target_idx].render_target_update_mode = SubViewport.UPDATE_ONCE

	if voicemail_led_on:
		_voicemail_blink_t += delta * 4.5
		var on := sin(_voicemail_blink_t) > 0.0
		voicemail_led_mat.albedo_color = Color(1.0, 0.14, 0.1) if on else Color(0.22, 0.04, 0.04)
		voicemail_led_mat.emission = voicemail_led_mat.albedo_color
		voicemail_led_mat.emission_energy_multiplier = 3.2 if on else 0.15

	_flicker_t += delta
	if cb_alert_active and cb_radio_led_mat and cb_radio_light:
		var cb_on := sin(_flicker_t * 6.5) > 0.0
		cb_radio_led_mat.albedo_color = Color(1.0, 0.78, 0.16) if cb_on else Color(0.24, 0.16, 0.04)
		cb_radio_led_mat.emission = cb_radio_led_mat.albedo_color
		cb_radio_led_mat.emission_energy_multiplier = 3.8 if cb_on else 0.25
		cb_radio_light.light_energy = 1.0 if cb_on else 0.10

	if cctv_alert_active and cctv_alert_mat:
		var cc_on := sin(_flicker_t * 7.8) > 0.0
		cctv_alert_mat.albedo_color = Color(1.0, 0.14, 0.10) if cc_on else Color(0.18, 0.04, 0.04)
		cctv_alert_mat.emission = cctv_alert_mat.albedo_color
		cctv_alert_mat.emission_energy_multiplier = 3.6 if cc_on else 0.2

	if _dumpster_lid_rattling and dumpster_lid_pivot:
		dumpster_lid_pivot.rotation_degrees.x = -58.0 + sin(_flicker_t * 14.0) * 18.0
	if power_is_on and back_alley_light:
		var fl := sin(_flicker_t * 23.0) * sin(_flicker_t * 7.3)
		back_alley_light.light_energy = 0.18 if fl > 0.88 else 0.88
	elif not power_is_on:
		if emergency_red_light:
			emergency_red_light.light_energy = 0.16 + 0.12 * (sin(_flicker_t * 3.8) * 0.5 + 0.5)
		if generator_beacon_light:
			var b_on := sin(_flicker_t * 5.2) > 0.0
			generator_beacon_light.light_energy = 0.95 if b_on else 0.05
			if _beacon_dome_mat:
				_beacon_dome_mat.albedo_color = Color(1.0, 0.14, 0.08) if b_on else Color(0.22, 0.03, 0.02)
				_beacon_dome_mat.emission = _beacon_dome_mat.albedo_color
				_beacon_dome_mat.emission_energy_multiplier = 4.2 if b_on else 0.1

	if _passing_car_active:
		_passing_car.position.x += _passing_car_dir * 36.0 * delta
		if absf(_passing_car.position.x) > 74.0:
			_passing_car_active = false
			_passing_car.visible = false
	else:
		_passing_car_timer -= delta
		if _passing_car_timer <= 0.0:
			_passing_car_timer = randf_range(26.0, 46.0)
			_passing_car_active = true
			_passing_car_dir = 1.0 if randf() > 0.5 else -1.0
			_passing_car.position = Vector3(-70.0 * _passing_car_dir, 0.35, 28.4 if _passing_car_dir > 0 else 31.6)
			_passing_car.rotation_degrees.y = 0.0 if _passing_car_dir > 0 else 180.0
			_passing_car.visible = true


# --- MESH, FRAMED POSTER & SHARED CACHED MATERIAL HELPERS (Strictly Jolt-safe scale = 1.0) ---

func _add_framed_poster(pos: Vector3, sz: Vector2, yaw_deg: float, tex_name: String, with_frame: bool) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	add_child(holder)
	if with_frame:
		holder.add_child(_mesh_box(Vector3(sz.x + 0.08, sz.y + 0.08, 0.04), Vector3(0, 0, -0.025), _mat("", Color(0.18, 0.14, 0.11), 0.72)))
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	q.mesh = qm
	q.material_override = _mat(tex_name, Color.WHITE, 0.72)
	q.position = Vector3(0, 0, 0.005)
	holder.add_child(q)


func _add_quad_panel(pos: Vector3, sz: Vector2, yaw_deg: float, tex_name: String) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	q.mesh = qm
	q.material_override = _mat(tex_name, Color.WHITE, 0.65)
	q.position = pos
	q.rotation_degrees.y = yaw_deg
	add_child(q)


func _add_static_box(sz: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	sb.add_child(cs)
	sb.add_child(_mesh_box(sz, Vector3.ZERO, mat))
	add_child(sb)
	return sb


func _add_invisible_wall(sz: Vector3, pos: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)


func _mesh_box(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi


func _mesh_cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, segs: int = 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top; cm.bottom_radius = r_bot; cm.height = h; cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	return mi


func _mat(tex_name: String, col: Color, rough: float, uv_scale: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var key := "%s|%s|%.2f|%s" % [tex_name, col.to_html(false), rough, str(uv_scale)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if not tex_name.is_empty() and textures.has(tex_name):
		m.albedo_texture = textures[tex_name]
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.uv1_scale = uv_scale
	_mat_cache[key] = m
	return m


func _emissive_mat(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.35
	return m


func _powered_emissive_mat(col: Color, energy: float) -> StandardMaterial3D:
	var m := _emissive_mat(col, energy)
	_powered_emissive_mats.append({"mat": m, "energy": energy})
	return m
