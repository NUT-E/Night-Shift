class_name MessDecal
extends Node3D

signal cleaned(mess_id: String)

var mess_id: String = ""
var mess_type: String = "mud" # "mud", "soda", "blood"
var clean_progress: float = 0.0
var is_cleaned: bool = false

var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _interactable: Interactable
var _scrub_timer: float = 0.0


func setup(id: String, type_name: String, tex: Texture2D, size_m: float = 1.75, height_offset: float = 0.098) -> void:
	mess_id = id
	mess_type = type_name
	name = "Mess_%s" % id

	_mesh = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size_m, size_m)
	_mesh.mesh = pm

	_mat = StandardMaterial3D.new()
	_mat.albedo_texture = tex
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat.roughness = 0.28 if type_name != "mud" else 0.72
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh.material_override = _mat
	_mesh.position.y = height_offset
	add_child(_mesh)

	_interactable = Interactable.new()
	_interactable.interaction_id = "mess_" + id
	_interactable.is_hold_action = true
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(size_m + 0.55, 0.9, size_m + 0.55)
	cs.shape = sh
	cs.position.y = height_offset + 0.35
	_interactable.add_child(cs)
	_interactable.custom_prompt_callable = _get_prompt
	_interactable.held_tick.connect(_on_scrub)
	add_child(_interactable)


func _get_prompt(player: Node) -> String:
	if is_cleaned:
		return ""
	var label_name := "Muddy Footprints"
	if mess_type == "soda":
		label_name = "Spilled Soda"
	elif mess_type == "blood":
		label_name = "Bloody Hoofprints"
	var held: String = player.held_item if "held_item" in player else "none"
	if held != "mop":
		return "%s — Grab Mop from Back Room" % label_name
	return "[HOLD E / LMB] Mop %s (%d%%)" % [label_name, int(clean_progress * 100.0)]


func _on_scrub(player: Node, delta: float) -> void:
	if is_cleaned:
		return
	var held: String = player.held_item if "held_item" in player else "none"
	if held != "mop":
		return
	clean_progress = minf(1.0, clean_progress + delta * 0.52)
	_scrub_timer -= delta
	if _scrub_timer <= 0.0:
		_scrub_timer = 0.44
		AudioManager.play_sfx_3d("sfx_mop_scrub", global_position, -2.0, randf_range(0.92, 1.1))
		if player.has_method("trigger_mop_anim"):
			player.trigger_mop_anim()

	var rem := 1.0 - clean_progress
	_mat.albedo_color.a = clampf(rem, 0.0, 1.0)
	_mesh.scale = Vector3.ONE * lerpf(0.35, 1.0, rem)

	if clean_progress >= 1.0:
		is_cleaned = true
		_interactable.enabled = false
		visible = false
		SaveManager.stats["messes_cleaned"] += 1
		cleaned.emit(mess_id)
