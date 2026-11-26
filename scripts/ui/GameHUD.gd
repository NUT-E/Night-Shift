class_name GameHUD
extends CanvasLayer

signal start_night_requested(night_num: int, is_new_run: bool)
signal resume_requested
signal quit_to_menu_requested
signal register_checkout_confirmed
signal register_closed
signal cctv_closed
signal cctv_camera_changed(cam_idx: int)
signal evidence_closed
signal dialogue_advance_requested
signal dialogue_choice_selected(choice_idx: int)
signal next_night_requested
signal retry_night_requested

# Layer 1: PS1 Post-process shader (placed on separate CanvasLayer underneath crisp UI)
var post_layer: CanvasLayer
var post_rect: ColorRect
var post_mat: ShaderMaterial

# HUD elements
var gameplay_root: Control
var night_clock_label: Label
var checklist_label: RichTextLabel
var held_item_label: Label
var prompt_panel: PanelContainer
var prompt_label: Label
var focus_label: Label
var stamina_bar: ProgressBar
var hp_container: VBoxContainer
var hp_bar: ProgressBar
var toast_panel: PanelContainer
var toast_label: Label
var crosshair: ColorRect

# Boss Bar (Night 7)
var boss_bar_panel: PanelContainer
var boss_title_label: Label
var boss_hp_bar: ProgressBar

# Dialogue & Choices
var dialogue_panel: PanelContainer
var speaker_label: Label
var dialogue_text_label: Label
var dialogue_hint_label: Label
var choices_box: VBoxContainer

# Overlays
var register_panel: PanelContainer
var register_title: Label
var register_items_label: RichTextLabel
var register_total_label: Label
var register_btn: Button

var cctv_panel: Control
var cctv_screen: TextureRect
var cctv_cam_label: Label
var cctv_time_label: Label
var cctv_anomaly_label: Label
var cctv_shader_mat: ShaderMaterial
var cctv_buttons: Array[Button] = []
var current_cctv_idx: int = 0
var _cctv_viewports: Array[SubViewport] = []
var _cctv_names: Array[String] = []

var evidence_panel: PanelContainer
var evidence_title: Label
var evidence_body: Label

# Screens
var main_menu_root: Control
var night_select_panel: PanelContainer
var night_select_grid: VBoxContainer
var continue_btn: Button
var settings_panel: PanelContainer
var pause_panel: PanelContainer
var transition_overlay: ColorRect
var transition_title: Label
var transition_sub: Label
var summary_panel: PanelContainer
var summary_title: Label
var summary_body: Label
var summary_btn: Button
var gameover_panel: PanelContainer
var victory_panel: PanelContainer
var victory_stats_label: Label

var _toast_timer: float = 0.0
var _hurt_flash: float = 0.0
var _panic_glitch: float = 0.0
var _dialogue_full_text: String = ""
var _dialogue_reveal_chars: float = 0.0
var _dialogue_showing: bool = false


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_post_process()
	_build_gameplay_hud()
	_build_dialogue_box()
	_build_register_modal()
	_build_cctv_modal()
	_build_evidence_modal()
	_build_menus()
	_build_transitions_and_endings()
	show_main_menu()


func _build_post_process() -> void:
	post_layer = CanvasLayer.new()
	post_layer.layer = 1
	add_child(post_layer)

	post_rect = ColorRect.new()
	post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/shaders/ps1_post.gdshader"):
		post_mat = ShaderMaterial.new()
		post_mat.shader = load("res://assets/shaders/ps1_post.gdshader")
		post_rect.material = post_mat
	post_rect.visible = SaveManager.ps1_filter_enabled
	post_layer.add_child(post_rect)


func _build_gameplay_hud() -> void:
	gameplay_root = Control.new()
	gameplay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	gameplay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gameplay_root)

	# Crosshair dot
	crosshair = ColorRect.new()
	crosshair.size = Vector2(4, 4)
	crosshair.color = Color(0.95, 0.95, 0.88, 0.85)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -2
	crosshair.offset_right = 2
	crosshair.offset_top = -2
	crosshair.offset_bottom = 2
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay_root.add_child(crosshair)

	# Top-Left: Night, Clock & Shift Checklist
	var tl_panel := _styled_panel(Color(0.05, 0.06, 0.07, 0.72), Color(0.28, 0.34, 0.30, 0.7))
	tl_panel.position = Vector2(18, 16)
	tl_panel.custom_minimum_size = Vector2(315, 0)
	tl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay_root.add_child(tl_panel)

	var tl_vb := VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 6)
	tl_panel.add_child(tl_vb)

	night_clock_label = _make_label("NIGHT 1 — 11:00 PM", 18, Color(0.96, 0.84, 0.44))
	tl_vb.add_child(night_clock_label)

	checklist_label = RichTextLabel.new()
	checklist_label.bbcode_enabled = true
	checklist_label.fit_content = true
	checklist_label.scroll_active = false
	checklist_label.custom_minimum_size = Vector2(295, 24)
	checklist_label.add_theme_font_size_override("normal_font_size", 14)
	checklist_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_vb.add_child(checklist_label)

	# Top-Right: Held Item / Weapons & Controls
	var tr_panel := _styled_panel(Color(0.05, 0.06, 0.07, 0.72), Color(0.28, 0.34, 0.30, 0.7))
	tr_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_panel.offset_left = -330
	tr_panel.offset_right = -18
	tr_panel.offset_top = 16
	tr_panel.offset_bottom = 104
	tr_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay_root.add_child(tr_panel)

	var tr_vb := VBoxContainer.new()
	tr_panel.add_child(tr_vb)
	held_item_label = _make_label("HANDS: EMPTY", 16, Color(0.86, 0.94, 0.86))
	held_item_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr_vb.add_child(held_item_label)
	var ctrl_hint := _make_label("[WASD] Move  [SPACE] Jump / Bhop  [SHIFT] Sprint / Focus\n[E] Interact  [F] Flashlight  [C] Crouch  [ESC] Menu", 12, Color(0.68, 0.72, 0.68))
	ctrl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr_vb.add_child(ctrl_hint)

	# Center-Top: Night 7 Boss Health Bar
	boss_bar_panel = _styled_panel(Color(0.10, 0.02, 0.02, 0.86), Color(0.88, 0.18, 0.14, 0.9))
	boss_bar_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_bar_panel.offset_left = -260
	boss_bar_panel.offset_right = 260
	boss_bar_panel.offset_top = 18
	boss_bar_panel.offset_bottom = 86
	boss_bar_panel.visible = false
	boss_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay_root.add_child(boss_bar_panel)

	var bvb := VBoxContainer.new()
	boss_bar_panel.add_child(bvb)
	boss_title_label = _make_label("OLD RACK — THE MILE-44 STAG", 17, Color(1.0, 0.32, 0.24))
	boss_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bvb.add_child(boss_title_label)
	boss_hp_bar = _make_bar(Color(0.82, 0.12, 0.10), 420.0)
	boss_hp_bar.custom_minimum_size = Vector2(480, 18)
	bvb.add_child(boss_hp_bar)

	# Toast Banner
	toast_panel = _styled_panel(Color(0.12, 0.05, 0.03, 0.88), Color(0.95, 0.62, 0.22, 0.9))
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_panel.offset_left = -310
	toast_panel.offset_right = 310
	toast_panel.offset_top = 100
	toast_panel.offset_bottom = 148
	toast_panel.visible = false
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay_root.add_child(toast_panel)
	toast_label = _make_label("", 16, Color(1.0, 0.90, 0.62))
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	toast_panel.add_child(toast_label)

	# Center Interaction Prompt (below crosshair)
	prompt_panel = _styled_panel(Color(0.04, 0.05, 0.05, 0.82), Color(0.82, 0.82, 0.72, 0.65))
	prompt_panel.set_anchors_preset(Control.PRESET_CENTER)
	prompt_panel.offset_left = -220
	prompt_panel.offset_right = 220
	prompt_panel.offset_top = 26
	prompt_panel.offset_bottom = 66
	prompt_panel.visible = false
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay_root.add_child(prompt_panel)
	prompt_label = _make_label("", 15, Color(0.98, 0.96, 0.84))
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_panel.add_child(prompt_label)

	# SHIFT Focus badge
	focus_label = _make_label("[SHIFT] FOCUSING / STEADY AIM", 13, Color(0.75, 0.92, 1.0, 0.85))
	focus_label.set_anchors_preset(Control.PRESET_CENTER)
	focus_label.offset_left = -150
	focus_label.offset_right = 150
	focus_label.offset_top = -52
	focus_label.offset_bottom = -28
	focus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	focus_label.visible = false
	gameplay_root.add_child(focus_label)

	# Bottom-Left: Stamina & Health Bars
	var bl_vb := VBoxContainer.new()
	bl_vb.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_vb.offset_left = 20
	bl_vb.offset_right = 240
	bl_vb.offset_top = -104
	bl_vb.offset_bottom = -20
	bl_vb.add_theme_constant_override("separation", 6)
	bl_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay_root.add_child(bl_vb)

	hp_container = VBoxContainer.new()
	hp_container.visible = false
	hp_container.add_child(_make_label("HEALTH", 12, Color(1.0, 0.52, 0.48)))
	hp_bar = _make_bar(Color(0.84, 0.16, 0.14), 100.0)
	hp_container.add_child(hp_bar)
	bl_vb.add_child(hp_container)

	bl_vb.add_child(_make_label("SHIFT STAMINA", 12, Color(0.95, 0.82, 0.45)))
	stamina_bar = _make_bar(Color(0.88, 0.68, 0.22), 100.0)
	bl_vb.add_child(stamina_bar)


func _build_dialogue_box() -> void:
	dialogue_panel = _styled_panel(Color(0.03, 0.04, 0.04, 0.88), Color(0.65, 0.62, 0.52, 0.8))
	dialogue_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue_panel.offset_left = -380
	dialogue_panel.offset_right = 380
	dialogue_panel.offset_top = -195
	dialogue_panel.offset_bottom = -22
	dialogue_panel.visible = false
	add_child(dialogue_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	dialogue_panel.add_child(vb)

	speaker_label = _make_label("SPEAKER", 16, Color(1.0, 0.82, 0.38))
	vb.add_child(speaker_label)

	dialogue_text_label = _make_label("", 16, Color(0.95, 0.94, 0.90))
	dialogue_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	dialogue_text_label.custom_minimum_size = Vector2(720, 62)
	vb.add_child(dialogue_text_label)

	choices_box = VBoxContainer.new()
	choices_box.add_theme_constant_override("separation", 6)
	choices_box.visible = false
	vb.add_child(choices_box)

	dialogue_hint_label = _make_label("[SPACE / CLICK] Continue", 12, Color(0.65, 0.72, 0.68))
	dialogue_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(dialogue_hint_label)


func _build_register_modal() -> void:
	register_panel = _styled_panel(Color(0.04, 0.06, 0.05, 0.95), Color(0.32, 0.85, 0.42, 0.9))
	register_panel.set_anchors_preset(Control.PRESET_CENTER)
	register_panel.offset_left = -220
	register_panel.offset_right = 220
	register_panel.offset_top = -190
	register_panel.offset_bottom = 190
	register_panel.visible = false
	add_child(register_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	register_panel.add_child(vb)

	register_title = _make_label("ROY'S POS REGISTER #01", 20, Color(0.38, 0.98, 0.48))
	register_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(register_title)

	register_items_label = RichTextLabel.new()
	register_items_label.bbcode_enabled = true
	register_items_label.custom_minimum_size = Vector2(390, 170)
	register_items_label.add_theme_font_size_override("normal_font_size", 15)
	vb.add_child(register_items_label)

	register_total_label = _make_label("TOTAL: $0.00", 22, Color(1.0, 0.92, 0.42))
	register_total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(register_total_label)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)

	register_btn = _make_button("SCAN & RING UP", Color(0.16, 0.48, 0.22))
	register_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	register_btn.pressed.connect(func(): register_checkout_confirmed.emit())
	hb.add_child(register_btn)

	var cancel_btn := _make_button("CLOSE [ESC]", Color(0.26, 0.24, 0.24))
	cancel_btn.pressed.connect(func():
		close_register()
		register_closed.emit()
	)
	hb.add_child(cancel_btn)


func _build_cctv_modal() -> void:
	cctv_panel = Control.new()
	cctv_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	cctv_panel.visible = false
	add_child(cctv_panel)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.02, 0.96)
	cctv_panel.add_child(bg)

	cctv_screen = TextureRect.new()
	cctv_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	cctv_screen.offset_left = 48
	cctv_screen.offset_right = -48
	cctv_screen.offset_top = 48
	cctv_screen.offset_bottom = -92
	cctv_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cctv_screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists("res://assets/shaders/cctv_feed.gdshader"):
		cctv_shader_mat = ShaderMaterial.new()
		cctv_shader_mat.shader = load("res://assets/shaders/cctv_feed.gdshader")
		cctv_screen.material = cctv_shader_mat
	cctv_panel.add_child(cctv_screen)

	cctv_cam_label = _make_label("● REC   CAM 01 — GAS PUMPS", 22, Color(0.65, 1.0, 0.68))
	cctv_cam_label.position = Vector2(72, 64)
	cctv_panel.add_child(cctv_cam_label)

	cctv_time_label = _make_label("ROUTE 9 CCTV // 11:15 PM", 18, Color(0.65, 1.0, 0.68))
	cctv_time_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cctv_time_label.offset_left = -360
	cctv_time_label.offset_right = -72
	cctv_time_label.offset_top = 64
	cctv_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cctv_panel.add_child(cctv_time_label)

	cctv_anomaly_label = _make_label("SIGNAL NOMINAL — CYCLE CAMERAS [1-4]", 18, Color(0.58, 0.92, 0.64))
	cctv_anomaly_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cctv_anomaly_label.offset_left = 72
	cctv_anomaly_label.offset_right = 820
	cctv_anomaly_label.offset_top = -132
	cctv_anomaly_label.offset_bottom = -96
	cctv_panel.add_child(cctv_anomaly_label)

	var btn_bar := HBoxContainer.new()
	btn_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	btn_bar.offset_left = 48
	btn_bar.offset_right = -48
	btn_bar.offset_top = -76
	btn_bar.offset_bottom = -20
	btn_bar.add_theme_constant_override("separation", 10)
	cctv_panel.add_child(btn_bar)

	var labels := ["[1] CAM 01 PUMPS", "[2] CAM 02 FRONT", "[3] CAM 03 BACK ALLEY", "[4] CAM 04 MILE 44 WOODS"]
	for i in range(4):
		var b := _make_button(labels[i], Color(0.12, 0.22, 0.14))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		b.pressed.connect(func(): select_cctv_camera(idx))
		btn_bar.add_child(b)
		cctv_buttons.append(b)

	var exit_b := _make_button("EXIT MONITOR [E / ESC]", Color(0.45, 0.14, 0.12))
	exit_b.pressed.connect(func():
		close_cctv()
		cctv_closed.emit()
	)
	btn_bar.add_child(exit_b)


func _build_evidence_modal() -> void:
	evidence_panel = _styled_panel(Color(0.06, 0.05, 0.04, 0.94), Color(0.85, 0.28, 0.20, 0.9))
	evidence_panel.set_anchors_preset(Control.PRESET_CENTER)
	evidence_panel.offset_left = -280
	evidence_panel.offset_right = 280
	evidence_panel.offset_top = -150
	evidence_panel.offset_bottom = 150
	evidence_panel.visible = false
	add_child(evidence_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	evidence_panel.add_child(vb)

	evidence_title = _make_label("EVIDENCE", 20, Color(1.0, 0.45, 0.35))
	evidence_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(evidence_title)

	evidence_body = _make_label("", 16, Color(0.94, 0.92, 0.86))
	evidence_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	evidence_body.custom_minimum_size = Vector2(510, 150)
	vb.add_child(evidence_body)

	var ok_b := _make_button("CLOSE [E / ESC]", Color(0.32, 0.18, 0.15))
	ok_b.pressed.connect(func():
		evidence_panel.visible = false
		evidence_closed.emit()
	)
	vb.add_child(ok_b)


func _build_menus() -> void:
	# MAIN MENU (transparent left-aligned panel over the live 3D foggy gas station!)
	main_menu_root = Control.new()
	main_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(main_menu_root)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 470
	shade.color = Color(0.02, 0.025, 0.03, 0.78)
	main_menu_root.add_child(shade)

	var vb := VBoxContainer.new()
	vb.position = Vector2(46, 80)
	vb.custom_minimum_size = Vector2(360, 0)
	vb.add_theme_constant_override("separation", 12)
	main_menu_root.add_child(vb)

	var badge := _make_label("ROY'S LAST-STOP GAS & MART // HIGHWAY 9", 13, Color(0.92, 0.46, 0.24))
	vb.add_child(badge)
	var title := _make_label("NIGHT SHIFT:\nMILE 44", 44, Color(0.98, 0.95, 0.84))
	vb.add_child(title)
	var sub := _make_label("7 Nights of Graveyard Shift Horror\nPump fuel. Stock shelves. Survive Old Rack.", 14, Color(0.72, 0.76, 0.72))
	vb.add_child(sub)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 18)
	vb.add_child(sp)

	continue_btn = _make_button("CONTINUE (NIGHT 1)", Color(0.58, 0.18, 0.14))
	continue_btn.pressed.connect(func(): start_night_requested.emit(SaveManager.highest_unlocked_night, false))
	vb.add_child(continue_btn)

	var new_btn := _make_button("NEW SHIFT (NIGHT 1)", Color(0.22, 0.26, 0.24))
	new_btn.pressed.connect(func():
		SaveManager.reset_run_stats()
		start_night_requested.emit(1, true)
	)
	vb.add_child(new_btn)

	var sel_btn := _make_button("SELECT NIGHT (1 – 7)", Color(0.18, 0.22, 0.26))
	sel_btn.pressed.connect(func():
		_refresh_night_select()
		night_select_panel.visible = not night_select_panel.visible
		settings_panel.visible = false
	)
	vb.add_child(sel_btn)

	var set_btn := _make_button("SETTINGS", Color(0.18, 0.20, 0.20))
	set_btn.pressed.connect(func():
		settings_panel.visible = not settings_panel.visible
		night_select_panel.visible = false
	)
	vb.add_child(set_btn)

	var quit_btn := _make_button("QUIT", Color(0.16, 0.14, 0.14))
	quit_btn.pressed.connect(func(): get_tree().quit())
	vb.add_child(quit_btn)

	# NIGHT SELECT PANEL
	night_select_panel = _styled_panel(Color(0.04, 0.05, 0.06, 0.94), Color(0.78, 0.56, 0.28, 0.85))
	night_select_panel.position = Vector2(490, 90)
	night_select_panel.custom_minimum_size = Vector2(410, 420)
	night_select_panel.visible = false
	main_menu_root.add_child(night_select_panel)

	var nsvb := VBoxContainer.new()
	nsvb.add_theme_constant_override("separation", 8)
	night_select_panel.add_child(nsvb)
	nsvb.add_child(_make_label("SHIFT SCHEDULE (SELECT ANY NIGHT)", 18, Color(1.0, 0.84, 0.42)))
	night_select_grid = VBoxContainer.new()
	night_select_grid.add_theme_constant_override("separation", 6)
	nsvb.add_child(night_select_grid)

	# PAUSE PANEL
	pause_panel = _styled_panel(Color(0.03, 0.04, 0.05, 0.92), Color(0.75, 0.65, 0.45, 0.85))
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.offset_left = -180
	pause_panel.offset_right = 180
	pause_panel.offset_top = -150
	pause_panel.offset_bottom = 150
	pause_panel.visible = false
	add_child(pause_panel)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 10)
	pause_panel.add_child(pvb)
	var pt := _make_label("SHIFT PAUSED", 24, Color(0.98, 0.92, 0.74))
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pvb.add_child(pt)

	var res_b := _make_button("RESUME SHIFT", Color(0.20, 0.42, 0.24))
	res_b.pressed.connect(func():
		pause_panel.visible = false
		settings_panel.visible = false
		resume_requested.emit()
	)
	pvb.add_child(res_b)

	var pset_b := _make_button("SETTINGS", Color(0.22, 0.24, 0.26))
	pset_b.pressed.connect(func():
		pause_panel.visible = false
		settings_panel.visible = true
	)
	pvb.add_child(pset_b)

	var ret_b := _make_button("RETURN TO TITLE", Color(0.45, 0.16, 0.14))
	ret_b.pressed.connect(func():
		pause_panel.visible = false
		settings_panel.visible = false
		quit_to_menu_requested.emit()
	)
	pvb.add_child(ret_b)

	# SETTINGS PANEL (placed AFTER pause_panel so it ALWAYS sits cleanly on top!)
	settings_panel = _styled_panel(Color(0.04, 0.05, 0.06, 0.96), Color(0.55, 0.65, 0.60, 0.88))
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.offset_left = -210
	settings_panel.offset_right = 210
	settings_panel.offset_top = -185
	settings_panel.offset_bottom = 185
	settings_panel.visible = false
	add_child(settings_panel)
	_populate_settings_panel()


func _populate_settings_panel() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	settings_panel.add_child(vb)

	var t := _make_label("SETTINGS", 20, Color(0.95, 0.88, 0.65))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)

	vb.add_child(_make_label("Master Volume", 14, Color.WHITE))
	var mv := HSlider.new()
	mv.min_value = 0.0; mv.max_value = 1.0; mv.step = 0.05; mv.value = SaveManager.master_volume
	mv.value_changed.connect(func(v): SaveManager.master_volume = v; AudioManager.apply_volumes(); SaveManager.save_data())
	vb.add_child(mv)

	vb.add_child(_make_label("Music Volume", 14, Color.WHITE))
	var mus := HSlider.new()
	mus.min_value = 0.0; mus.max_value = 1.0; mus.step = 0.05; mus.value = SaveManager.music_volume
	mus.value_changed.connect(func(v): SaveManager.music_volume = v; AudioManager.apply_volumes(); SaveManager.save_data())
	vb.add_child(mus)

	vb.add_child(_make_label("Mouse Sensitivity", 14, Color.WHITE))
	var ms := HSlider.new()
	ms.min_value = 0.0008; ms.max_value = 0.006; ms.step = 0.0002; ms.value = SaveManager.mouse_sensitivity
	ms.value_changed.connect(func(v): SaveManager.mouse_sensitivity = v; SaveManager.save_data())
	vb.add_child(ms)

	var ps1_chk := CheckButton.new()
	ps1_chk.text = "PS1 Retro Dither & CRT Filter"
	ps1_chk.button_pressed = SaveManager.ps1_filter_enabled
	ps1_chk.toggled.connect(func(on): SaveManager.ps1_filter_enabled = on; post_rect.visible = on; SaveManager.save_data())
	vb.add_child(ps1_chk)

	var v_chk := CheckButton.new()
	v_chk.text = "Character Voice Acting"
	v_chk.button_pressed = SaveManager.voice_enabled
	v_chk.toggled.connect(func(on): SaveManager.voice_enabled = on; SaveManager.save_data())
	vb.add_child(v_chk)

	var close_s := _make_button("CLOSE", Color(0.26, 0.26, 0.28))
	close_s.pressed.connect(func():
		settings_panel.visible = false
		if get_tree().paused:
			pause_panel.visible = true
	)
	vb.add_child(close_s)


func _build_transitions_and_endings() -> void:
	# Night Intro Black Fade Card
	transition_overlay = ColorRect.new()
	transition_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	transition_overlay.color = Color(0.01, 0.01, 0.012, 1.0)
	transition_overlay.visible = false
	add_child(transition_overlay)

	var tvb := VBoxContainer.new()
	tvb.set_anchors_preset(Control.PRESET_CENTER)
	tvb.offset_left = -360
	tvb.offset_right = 360
	tvb.offset_top = -70
	tvb.offset_bottom = 70
	tvb.alignment = BoxContainer.ALIGNMENT_CENTER
	transition_overlay.add_child(tvb)
	transition_title = _make_label("NIGHT 1 — FIRST SHIFT", 34, Color(0.98, 0.90, 0.70))
	transition_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tvb.add_child(transition_title)
	transition_sub = _make_label("", 16, Color(0.75, 0.78, 0.75))
	transition_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	transition_sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	tvb.add_child(transition_sub)

	# Shift Complete Summary Panel
	summary_panel = _styled_panel(Color(0.03, 0.04, 0.05, 0.95), Color(0.95, 0.76, 0.34, 0.9))
	summary_panel.set_anchors_preset(Control.PRESET_CENTER)
	summary_panel.offset_left = -270
	summary_panel.offset_right = 270
	summary_panel.offset_top = -170
	summary_panel.offset_bottom = 170
	summary_panel.visible = false
	add_child(summary_panel)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 12)
	summary_panel.add_child(svb)
	summary_title = _make_label("06:00 AM — SHIFT COMPLETE", 26, Color(1.0, 0.86, 0.42))
	summary_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	svb.add_child(summary_title)
	summary_body = _make_label("", 16, Color(0.92, 0.92, 0.88))
	summary_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	summary_body.custom_minimum_size = Vector2(490, 145)
	svb.add_child(summary_body)
	summary_btn = _make_button("CLOCK IN FOR NEXT NIGHT", Color(0.22, 0.46, 0.26))
	summary_btn.pressed.connect(func():
		summary_panel.visible = false
		next_night_requested.emit()
	)
	svb.add_child(summary_btn)

	# Game Over Panel (Night 7)
	gameover_panel = _styled_panel(Color(0.08, 0.01, 0.01, 0.95), Color(0.95, 0.16, 0.12, 0.95))
	gameover_panel.set_anchors_preset(Control.PRESET_CENTER)
	gameover_panel.offset_left = -250
	gameover_panel.offset_right = 250
	gameover_panel.offset_top = -140
	gameover_panel.offset_bottom = 140
	gameover_panel.visible = false
	add_child(gameover_panel)
	var gvb := VBoxContainer.new()
	gvb.add_theme_constant_override("separation", 12)
	gameover_panel.add_child(gvb)
	var gt := _make_label("SHIFT TERMINATED", 32, Color(1.0, 0.22, 0.18))
	gt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gvb.add_child(gt)
	var gs := _make_label("Old Rack dragged you into the Mile 44 timber.\nTip: Lure it over a spilled gas puddle & shoot a Flare [2], or stun it on the gas pumps!", 15, Color(0.92, 0.85, 0.82))
	gs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gs.autowrap_mode = TextServer.AUTOWRAP_WORD
	gvb.add_child(gs)
	var rbtn := _make_button("RETRY NIGHT 7", Color(0.62, 0.16, 0.14))
	rbtn.pressed.connect(func():
		gameover_panel.visible = false
		retry_night_requested.emit()
	)
	gvb.add_child(rbtn)
	var qbtn := _make_button("MAIN MENU", Color(0.22, 0.22, 0.24))
	qbtn.pressed.connect(func():
		gameover_panel.visible = false
		quit_to_menu_requested.emit()
	)
	gvb.add_child(qbtn)

	# Victory Epilogue Panel (Survived All 7 Nights!)
	victory_panel = _styled_panel(Color(0.06, 0.04, 0.02, 0.94), Color(1.0, 0.78, 0.36, 0.95))
	victory_panel.set_anchors_preset(Control.PRESET_CENTER)
	victory_panel.offset_left = -300
	victory_panel.offset_right = 300
	victory_panel.offset_top = -220
	victory_panel.offset_bottom = 220
	victory_panel.visible = false
	add_child(victory_panel)
	var vvb := VBoxContainer.new()
	vvb.add_theme_constant_override("separation", 12)
	victory_panel.add_child(vvb)
	var vt := _make_label("06:00 AM — YOU SURVIVED ALL 7 NIGHTS", 26, Color(1.0, 0.85, 0.42))
	vt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vvb.add_child(vt)
	var vs := _make_label("Dawn breaks across Highway 9. Old Rack lies motionless in the smoking asphalt.\nSheriff sirens wail in the distance. You toss Roy's keys on the counter and walk into the morning light.\nYou quit.", 15, Color(0.95, 0.92, 0.86))
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs.autowrap_mode = TextServer.AUTOWRAP_WORD
	vvb.add_child(vs)
	victory_stats_label = _make_label("", 15, Color(0.84, 0.94, 0.82))
	victory_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vvb.add_child(victory_stats_label)
	var vmbtn := _make_button("RETURN TO MAIN MENU", Color(0.28, 0.44, 0.28))
	vmbtn.pressed.connect(func():
		victory_panel.visible = false
		quit_to_menu_requested.emit()
	)
	vvb.add_child(vmbtn)


# --- PUBLIC API ---

func show_main_menu() -> void:
	main_menu_root.visible = true
	night_select_panel.visible = false
	settings_panel.visible = false
	gameplay_root.visible = false
	pause_panel.visible = false
	dialogue_panel.visible = false
	register_panel.visible = false
	cctv_panel.visible = false
	evidence_panel.visible = false
	summary_panel.visible = false
	gameover_panel.visible = false
	victory_panel.visible = false
	continue_btn.text = "CONTINUE (NIGHT %d)" % SaveManager.highest_unlocked_night


func show_gameplay_hud() -> void:
	main_menu_root.visible = false
	settings_panel.visible = false
	pause_panel.visible = false
	gameplay_root.visible = true


func show_pause(paused: bool) -> void:
	pause_panel.visible = paused
	if not paused:
		settings_panel.visible = false


func show_night_intro(night_num: int, on_done: Callable) -> void:
	var meta: Dictionary = DialogueData.NIGHT_META.get(night_num, {})
	transition_title.text = "%s\n%s" % [meta.get("day", "NIGHT"), meta.get("title", "SHIFT %d" % night_num)]
	transition_sub.text = meta.get("hint", "")
	transition_overlay.visible = true
	transition_overlay.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.7)
	tw.tween_property(transition_overlay, "modulate:a", 0.0, 0.9)
	tw.tween_callback(func():
		transition_overlay.visible = false
		if on_done.is_valid():
			on_done.call()
	)


func update_clock_and_night(night_num: int, clock_str: String) -> void:
	night_clock_label.text = "NIGHT %d/7  —  %s" % [night_num, clock_str]
	if cctv_time_label:
		cctv_time_label.text = "ROUTE 9 CCTV // NIGHT %d // %s" % [night_num, clock_str]


func update_checklist(tasks: Array) -> void:
	# Sequential objective display: shows ONLY the current active step (never spoils upcoming horror events!)
	var total := tasks.size()
	var done_cnt := 0
	var active_txt := ""
	for t in tasks:
		if t.get("done", false):
			done_cnt += 1
		elif active_txt.is_empty():
			active_txt = str(t.get("text", ""))

	if active_txt.is_empty():
		checklist_label.text = "[color=#66cc77]✓ All shift duties complete! Wrapping up...[/color]"
	else:
		checklist_label.text = "[color=#a8b8aa]CURRENT TASK (%d/%d)[/color]\n[color=#ffe89c]► %s[/color]" % [done_cnt + 1, total, active_txt]


func update_player_status(player: PlayerController, show_hp: bool) -> void:
	stamina_bar.value = player.stamina
	hp_container.visible = show_hp or player.hp < player.max_hp
	hp_bar.value = player.hp
	focus_label.visible = player.is_focusing and player.controls_enabled

	match player.held_item:
		"mop":
			held_item_label.text = "HOLDING: WET MOP"
		"trash_bag":
			held_item_label.text = "CARRYING: TRASH BAG (Toss in Dumpster)"
		"box_snacks":
			held_item_label.text = "CARRYING: SNACKS CRATE"
		"box_drinks":
			held_item_label.text = "CARRYING: DRINKS CRATE"
		"box_oil":
			held_item_label.text = "CARRYING: MOTOR OIL CRATE"
		"nozzle":
			held_item_label.text = "HOLDING: FUEL NOZZLE"
		"shotgun":
			if player.is_reloading:
				var pct := int((1.0 - player.reload_timer / maxf(0.1, player.reload_duration)) * 100.0)
				held_item_label.text = "[1] 12-GAUGE: RELOADING... (%d%%)" % clampi(pct, 0, 100)
			else:
				held_item_label.text = "[1] 12-GAUGE: %d / %d  (Res: %d | R)" % [player.shotgun_mag, player.shotgun_max_mag, player.shotgun_reserve]
		"flare":
			held_item_label.text = "[2] FLARE GUN: %d FLARES" % player.flare_ammo
		_:
			held_item_label.text = "HANDS: EMPTY" + ("  ([1] Shotgun  [2] Flare)" if player.weapons_unlocked else "")


func set_prompt(txt: String) -> void:
	prompt_panel.visible = not txt.is_empty() and gameplay_root.visible
	prompt_label.text = txt


func show_toast(msg: String, duration: float = 4.2) -> void:
	toast_label.text = msg
	toast_panel.visible = true
	_toast_timer = duration


func show_boss_bar(visible_flag: bool, hp: float = 420.0, max_hp: float = 420.0, phase: int = 1) -> void:
	boss_bar_panel.visible = visible_flag
	if visible_flag:
		boss_hp_bar.max_value = max_hp
		boss_hp_bar.value = hp
		var p_txt := "PHASE I: THE HUNT"
		if phase == 2:
			p_txt = "PHASE II: BLACKOUT AMBUSH"
		elif phase == 3:
			p_txt = "PHASE III: BERSERK"
		boss_title_label.text = "OLD RACK — %s" % p_txt


func trigger_hurt_flash() -> void:
	_hurt_flash = 0.85


func trigger_panic_glitch(amount: float = 0.75) -> void:
	_panic_glitch = maxf(_panic_glitch, amount)


# --- DIALOGUE ---

func show_dialogue_line(speaker: String, text: String) -> void:
	dialogue_panel.visible = true
	choices_box.visible = false
	dialogue_hint_label.visible = true
	speaker_label.text = speaker
	_dialogue_full_text = text
	_dialogue_reveal_chars = 0.0
	_dialogue_showing = true
	dialogue_text_label.text = ""


func show_dialogue_choices(speaker: String, prompt: String, choices: Array) -> void:
	dialogue_panel.visible = true
	speaker_label.text = speaker
	_dialogue_full_text = prompt
	_dialogue_reveal_chars = float(prompt.length())
	_dialogue_showing = false
	dialogue_text_label.text = prompt
	dialogue_hint_label.visible = false
	choices_box.visible = true

	for c in choices_box.get_children():
		c.queue_free()
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var btn := _make_button("→ " + str(ch.get("label", "Continue")), Color(0.18, 0.24, 0.20))
		var idx := i
		btn.pressed.connect(func(): dialogue_choice_selected.emit(idx))
		choices_box.add_child(btn)


func hide_dialogue() -> void:
	dialogue_panel.visible = false
	choices_box.visible = false
	_dialogue_showing = false


func is_dialogue_visible() -> bool:
	return dialogue_panel.visible


func is_dialogue_choices_visible() -> bool:
	return dialogue_panel.visible and choices_box.visible


# --- REGISTER ---

func open_register(cust_name: String, items: Array, total: float) -> void:
	register_panel.visible = true
	register_title.text = "CHECKOUT — %s" % cust_name
	var lines := PackedStringArray()
	for it in items:
		lines.append("• %-28s  $%5.2f" % [str(it["name"]), float(it["price"])])
	register_items_label.text = "\n".join(lines)
	register_total_label.text = "TOTAL DUE: $%.2f" % total


func close_register() -> void:
	register_panel.visible = false


# --- LIVE 4-CAM CCTV ---

func bind_cctv_sources(viewports: Array[SubViewport], names: Array[String]) -> void:
	_cctv_viewports = viewports
	_cctv_names = names


func open_cctv(start_idx: int = 0) -> void:
	cctv_panel.visible = true
	select_cctv_camera(start_idx)


func close_cctv() -> void:
	cctv_panel.visible = false


func select_cctv_camera(idx: int) -> void:
	if _cctv_viewports.is_empty():
		return
	current_cctv_idx = clampi(idx, 0, _cctv_viewports.size() - 1)
	cctv_screen.texture = _cctv_viewports[current_cctv_idx].get_texture()
	cctv_cam_label.text = "● REC   %s" % _cctv_names[current_cctv_idx]
	AudioManager.play_sfx("sfx_cctv_switch", -3.0, randf_range(0.95, 1.06))
	trigger_cctv_glitch(0.65)
	cctv_camera_changed.emit(current_cctv_idx)


func trigger_cctv_glitch(strength: float = 0.85) -> void:
	if cctv_shader_mat:
		cctv_shader_mat.set_shader_parameter("glitch_burst", strength)
		var tw := create_tween()
		tw.tween_method(func(v): cctv_shader_mat.set_shader_parameter("glitch_burst", v), strength, 0.0, 0.45)


func set_cctv_anomaly_status(txt: String, is_alert: bool) -> void:
	if cctv_anomaly_label:
		cctv_anomaly_label.text = txt
		cctv_anomaly_label.add_theme_color_override("font_color", Color(1.0, 0.32, 0.24) if is_alert else Color(0.58, 0.92, 0.64))


# --- EVIDENCE / SUMMARY / ENDINGS ---

func open_evidence(title: String, body: String) -> void:
	evidence_title.text = title
	evidence_body.text = body
	evidence_panel.visible = true


func show_shift_summary(night_num: int, recap: String) -> void:
	summary_title.text = "06:00 AM — NIGHT %d COMPLETE" % night_num
	summary_body.text = recap
	summary_btn.text = "START NIGHT %d" % (night_num + 1)
	summary_panel.visible = true


func show_game_over() -> void:
	gameover_panel.visible = true


func show_victory() -> void:
	var s := SaveManager.stats
	victory_stats_label.text = "Customers Served: %d  |  Gallons Pumped: %.1f gal\nMesses Mopped: %d  |  Shelves Restocked: %d\nBreakers Flipped: %d  |  Shots Fired: %d" % [
		int(s["customers_served"]), float(s["gallons_pumped"]),
		int(s["messes_cleaned"]), int(s["shelves_restocked"]),
		int(s["breakers_flipped"]), int(s["shots_fired"])
	]
	victory_panel.visible = true


func _refresh_night_select() -> void:
	for c in night_select_grid.get_children():
		c.queue_free()
	for n in range(1, 8):
		var meta: Dictionary = DialogueData.NIGHT_META[n]
		var unlocked := n <= SaveManager.highest_unlocked_night
		var tag := "" if unlocked else " [SKIP]"
		var b := _make_button("%s%s" % [meta["title"], tag], Color(0.18, 0.28, 0.22) if unlocked else Color(0.20, 0.18, 0.16))
		var night_idx := n
		b.pressed.connect(func():
			night_select_panel.visible = false
			start_night_requested.emit(night_idx, false)
		)
		night_select_grid.add_child(b)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_panel.visible = false

	if _dialogue_showing:
		_dialogue_reveal_chars = minf(float(_dialogue_full_text.length()), _dialogue_reveal_chars + delta * 52.0)
		dialogue_text_label.text = _dialogue_full_text.substr(0, int(_dialogue_reveal_chars))

	if _hurt_flash > 0.0:
		_hurt_flash = maxf(0.0, _hurt_flash - delta * 1.8)
	if _panic_glitch > 0.0:
		_panic_glitch = maxf(0.0, _panic_glitch - delta * 1.4)
	if post_mat:
		post_mat.set_shader_parameter("red_hurt", _hurt_flash)
		post_mat.set_shader_parameter("panic_glitch", _panic_glitch)


func _input(event: InputEvent) -> void:
	if register_panel.visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_E:
			close_register()
			register_closed.emit()
			get_viewport().set_input_as_handled()
		return

	if cctv_panel.visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1: select_cctv_camera(0)
		elif event.keycode == KEY_2: select_cctv_camera(1)
		elif event.keycode == KEY_3: select_cctv_camera(2)
		elif event.keycode == KEY_4: select_cctv_camera(3)
		elif event.keycode == KEY_E or event.keycode == KEY_ESCAPE:
			close_cctv()
			cctv_closed.emit()
			get_viewport().set_input_as_handled()
		return

	if evidence_panel.visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E or event.keycode == KEY_ESCAPE or event.keycode == KEY_SPACE:
			evidence_panel.visible = false
			evidence_closed.emit()
			get_viewport().set_input_as_handled()
		return

	if dialogue_panel.visible and not choices_box.visible:
		var adv := false
		if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER):
			adv = true
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			adv = true
		if adv:
			if _dialogue_reveal_chars < float(_dialogue_full_text.length()) - 2.0:
				_dialogue_reveal_chars = float(_dialogue_full_text.length())
				dialogue_text_label.text = _dialogue_full_text
			else:
				dialogue_advance_requested.emit()
			get_viewport().set_input_as_handled()


# --- STYLING HELPERS ---

func _styled_panel(bg: Color, border: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", sb)
	return pc


func _make_label(txt: String, size_px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	return l


func _make_button(txt: String, bg: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 38)
	b.add_theme_font_size_override("font_size", 15)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bg.lightened(0.35)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(8)
	var h := sb.duplicate()
	h.bg_color = bg.lightened(0.18)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	return b


func _make_bar(fill_col: Color, max_v: float) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = max_v
	pb.value = max_v
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(210, 12)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.10, 0.12, 0.85)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	return pb
