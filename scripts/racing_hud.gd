extends CanvasLayer
## HUD Unificado Motorsport GT7 / F1 24 (res://scripts/racing_hud.gd)
## - Esquina Inferior Derecha (o Centro Abajo en móvil): Velocímetro digital KM/H, marcha, tacómetro RPM y barra BOOST
## - Esquina Superior Derecha: Posición, Vuelta, Cronómetro MM:SS.ms y Récord
## - Esquina Superior Izquierda: Radar GPS circular
## - Centro Arriba: Pill de Modo de Juego (Persecución / Drift / Contrarreloj / Copa) + Banner de Logro Desbloqueado
## - Controles Táctiles Nativos Multi-Touch (Android / iOS / Móvil) integrados sin depender del HUD legacy!

signal touch_input_changed(left: bool, right: bool, gas: bool, brake: bool, nitro: bool, drift: bool, steer_analog: float, auto_gas: bool)
signal touch_cam_requested()
signal touch_reset_requested()

var _speed_lbl: Label = null
var _gear_lbl: Label = null
var _gear_panel: PanelContainer = null
var _rpm_bar: ProgressBar = null
var _rpm_fill_sb: StyleBoxFlat = null
var _nitro_bar: ProgressBar = null
var _nitro_fill_sb: StyleBoxFlat = null
var _nitro_lbl: Label = null

var _pos_lbl: Label = null
var _lap_lbl: Label = null
var _timer_lbl: Label = null
var _record_lbl: Label = null
var _new_record_lbl: Label = null
var _mode_banner_lbl: Label = null
var _ach_banner_panel: PanelContainer = null
var _ach_banner_lbl: Label = null
var _ach_banner_timer: float = 0.0
var _toast_lbl: Label = null
var _toast_timer: float = 0.0
var _rival_l_lbl: Label = null
var _rival_r_lbl: Label = null
var _speed_lines_ctrl: Control = null
var _last_kmh: float = 0.0

var _countdown_lbl: Label = null
var _pause_btn: Button = null
var _pause_sound_btn: Button = null
var _pause_overlay: ColorRect = null
var _finish_overlay: ColorRect = null
var _finish_title_lbl: Label = null
var _finish_details_lbl: Label = null
var _finish_reward_lbl: Label = null
var _finish_lb_lbl: Label = null
var _finish_next_btn: Button = null
var _minimap: Control = null

var _touch_root: Control = null
var _touch_state: Dictionary = {"left": false, "right": false, "gas": false, "brake": false, "nitro": false, "drift": false}
var _touch_fingers: Dictionary = {}
var _pad_controls: Dictionary = {}

var _rpm_smooth: float = 0.0
var _nitro_smooth: float = 1.0
var _is_using_nitro: bool = false
var _redline_flash_t: float = 0.0
var _race_finished_flag: bool = false
var _record_banner_timer: float = 0.0
var _hud_visible_state: bool = true

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_refresh_record_label()

func set_race_hud_visible(v: bool) -> void:
	_hud_visible_state = v
	visible = v
	if not v and _pause_overlay:
		_pause_overlay.visible = false

func set_minimap_target(t: Node3D) -> void:
	if _minimap and "target" in _minimap:
		_minimap.set("target", t)

func get_minimap() -> Control:
	return _minimap

func _make_glass_panel(border_col: Color = Color(0.18, 0.78, 1.0, 0.55), radius: int = 12) -> StyleBoxFlat:
	return AAATypography.make_luxury_panel(border_col, radius, 16, 12)

func _build_ui() -> void:
	# 1. Esquina Superior Izquierda: Minimapa circular 3D (si existe hijo Minimap en .tscn lo usamos)
	_minimap = get_node_or_null("Minimap") as Control
	if _minimap == null:
		var mm_scr := load("res://scripts/minimap.gd")
		if mm_scr:
			_minimap = Panel.new()
			_minimap.name = "Minimap"
			_minimap.set_script(mm_scr)
			add_child(_minimap)

	# 2. Velocímetro + Marcha + RPM + Nitro (en móvil centrado abajo para NO tapar los pedales ACELERAR/FRENAR!)
	var br_panel := PanelContainer.new()
	br_panel.name = "SpeedoPanel"
	br_panel.theme = AAATypography.build_aaa_theme()
	var is_touch_dev: bool = OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()
	if is_touch_dev:
		br_panel.anchor_left = 0.5
		br_panel.anchor_top = 1.0
		br_panel.anchor_right = 0.5
		br_panel.anchor_bottom = 1.0
		br_panel.offset_left = -145.0
		br_panel.offset_top = -156.0
		br_panel.offset_right = 145.0
		br_panel.offset_bottom = -12.0
	else:
		br_panel.anchor_left = 1.0
		br_panel.anchor_top = 1.0
		br_panel.anchor_right = 1.0
		br_panel.anchor_bottom = 1.0
		br_panel.offset_left = -310.0
		br_panel.offset_top = -172.0
		br_panel.offset_right = -18.0
		br_panel.offset_bottom = -18.0
	br_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br_panel.add_theme_stylebox_override("panel", _make_glass_panel(AAATypography.COL_HAIRLINE, 6))
	add_child(br_panel)

	var br_vb := VBoxContainer.new()
	br_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br_vb.add_theme_constant_override("separation", 6)
	br_panel.add_child(br_vb)

	var top_hb := HBoxContainer.new()
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hb.alignment = BoxContainer.ALIGNMENT_END
	top_hb.add_theme_constant_override("separation", 12)
	br_vb.add_child(top_hb)

	var spd_vb := VBoxContainer.new()
	spd_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spd_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(spd_vb)

	_speed_lbl = Label.new()
	_speed_lbl.text = "0"
	_speed_lbl.add_theme_font_override("font", AAATypography.get_title_font())
	_speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speed_lbl.add_theme_font_size_override("font_size", 52)
	_speed_lbl.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99))
	_speed_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.72))
	_speed_lbl.add_theme_constant_override("outline_size", 3)
	_speed_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spd_vb.add_child(_speed_lbl)

	var unit_lbl := Label.new()
	unit_lbl.text = "KM/H"
	unit_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	unit_lbl.add_theme_font_size_override("font_size", 14)
	unit_lbl.add_theme_color_override("font_color", Color(0.66, 0.70, 0.76))
	unit_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spd_vb.add_child(unit_lbl)

	_gear_panel = PanelContainer.new()
	_gear_panel.custom_minimum_size = Vector2(56, 62)
	_gear_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = Color(0.06, 0.065, 0.08, 0.95)
	gsb.border_color = AAATypography.COL_ACCENT_RED
	gsb.border_width_bottom = 3
	gsb.border_width_top = 1
	gsb.border_width_left = 1
	gsb.border_width_right = 1
	gsb.set_corner_radius_all(4)
	_gear_panel.add_theme_stylebox_override("panel", gsb)
	top_hb.add_child(_gear_panel)

	_gear_lbl = Label.new()
	_gear_lbl.text = "N"
	_gear_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gear_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gear_lbl.add_theme_font_size_override("font_size", 32)
	_gear_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	_gear_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gear_panel.add_child(_gear_lbl)

	# Tacómetro RPM (telemetría seria: blanco -> ámbar -> carmesí)
	_rpm_bar = ProgressBar.new()
	_rpm_bar.min_value = 0.0
	_rpm_bar.max_value = 100.0
	_rpm_bar.value = 0.0
	_rpm_bar.show_percentage = false
	_rpm_bar.custom_minimum_size = Vector2(0, 10)
	_rpm_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rpm_bg := StyleBoxFlat.new()
	rpm_bg.bg_color = Color(0.11, 0.12, 0.14, 0.95)
	rpm_bg.set_corner_radius_all(2)
	_rpm_fill_sb = StyleBoxFlat.new()
	_rpm_fill_sb.bg_color = Color(0.88, 0.90, 0.94)
	_rpm_fill_sb.set_corner_radius_all(2)
	_rpm_bar.add_theme_stylebox_override("background", rpm_bg)
	_rpm_bar.add_theme_stylebox_override("fill", _rpm_fill_sb)
	br_vb.add_child(_rpm_bar)

	# Barra NITRO (acero azulado motorsport)
	var nit_hb := HBoxContainer.new()
	nit_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nit_hb.add_theme_constant_override("separation", 8)
	br_vb.add_child(nit_hb)

	_nitro_lbl = Label.new()
	_nitro_lbl.text = "BOOST"
	_nitro_lbl.add_theme_font_size_override("font_size", 13)
	_nitro_lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
	_nitro_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nit_hb.add_child(_nitro_lbl)

	_nitro_bar = ProgressBar.new()
	_nitro_bar.min_value = 0.0
	_nitro_bar.max_value = 100.0
	_nitro_bar.value = 100.0
	_nitro_bar.show_percentage = false
	_nitro_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nitro_bar.custom_minimum_size = Vector2(0, 10)
	_nitro_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nbg := StyleBoxFlat.new()
	nbg.bg_color = Color(0.10, 0.11, 0.14, 0.95)
	nbg.set_corner_radius_all(2)
	_nitro_fill_sb = StyleBoxFlat.new()
	_nitro_fill_sb.bg_color = Color(0.32, 0.62, 0.92)
	_nitro_fill_sb.set_corner_radius_all(2)
	_nitro_bar.add_theme_stylebox_override("background", nbg)
	_nitro_bar.add_theme_stylebox_override("fill", _nitro_fill_sb)
	nit_hb.add_child(_nitro_bar)

	# 3. Esquina Superior Derecha: Posición, Vuelta, Cronómetro y Récord + Botón táctil PAUSA
	_pause_btn = Button.new()
	_pause_btn.name = "TouchPauseBtn"
	_pause_btn.text = "❚❚ PAUSA"
	_pause_btn.anchor_left = 1.0
	_pause_btn.anchor_top = 0.0
	_pause_btn.anchor_right = 1.0
	_pause_btn.anchor_bottom = 0.0
	_pause_btn.offset_left = -410.0
	_pause_btn.offset_top = 18.0
	_pause_btn.offset_right = -278.0
	_pause_btn.offset_bottom = 72.0
	_pause_btn.add_theme_font_size_override("font_size", 18)
	AAATypography.style_luxury_button(_pause_btn, AAATypography.COL_HAIRLINE, false, 6)
	_pause_btn.pressed.connect(func():
		if not _race_finished_flag:
			_set_paused(not get_tree().paused)
	)
	add_child(_pause_btn)

	var tr_panel := PanelContainer.new()
	tr_panel.name = "RaceInfoPanel"
	tr_panel.theme = AAATypography.build_aaa_theme()
	tr_panel.anchor_left = 1.0
	tr_panel.anchor_top = 0.0
	tr_panel.anchor_right = 1.0
	tr_panel.anchor_bottom = 0.0
	tr_panel.offset_left = -266.0
	tr_panel.offset_top = 18.0
	tr_panel.offset_right = -18.0
	tr_panel.offset_bottom = 166.0
	tr_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_panel.add_theme_stylebox_override("panel", _make_glass_panel(AAATypography.COL_HAIRLINE, 6))
	add_child(tr_panel)

	var tr_vb := VBoxContainer.new()
	tr_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_vb.add_theme_constant_override("separation", 4)
	tr_panel.add_child(tr_vb)

	_pos_lbl = Label.new()
	_pos_lbl.text = "1° / 4"
	_pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pos_lbl.add_theme_font_size_override("font_size", 32)
	_pos_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	_pos_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_vb.add_child(_pos_lbl)

	_lap_lbl = Label.new()
	_lap_lbl.text = "VUELTA 1 / 3"
	_lap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lap_lbl.add_theme_font_size_override("font_size", 17)
	_lap_lbl.add_theme_color_override("font_color", Color(0.74, 0.78, 0.84))
	_lap_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_vb.add_child(_lap_lbl)

	_timer_lbl = Label.new()
	_timer_lbl.text = "00:00.00"
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_timer_lbl.add_theme_font_size_override("font_size", 22)
	_timer_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_vb.add_child(_timer_lbl)

	_record_lbl = Label.new()
	_record_lbl.text = "RÉCORD: --:--.--"
	_record_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_record_lbl.add_theme_font_size_override("font_size", 14)
	_record_lbl.add_theme_color_override("font_color", Color(0.78, 0.72, 0.52))
	_record_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_vb.add_child(_record_lbl)

	# 4. Banner Temporal de Nuevo Récord
	_new_record_lbl = Label.new()
	_new_record_lbl.name = "NewRecordBanner"
	_new_record_lbl.text = "¡NUEVO RÉCORD DE VUELTA!"
	_new_record_lbl.anchor_left = 0.5
	_new_record_lbl.anchor_right = 0.5
	_new_record_lbl.anchor_top = 0.16
	_new_record_lbl.offset_left = -240.0
	_new_record_lbl.offset_right = 240.0
	_new_record_lbl.offset_top = 0.0
	_new_record_lbl.offset_bottom = 48.0
	_new_record_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_new_record_lbl.add_theme_font_size_override("font_size", 28)
	_new_record_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.22))
	_new_record_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_new_record_lbl.add_theme_constant_override("outline_size", 6)
	_new_record_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_new_record_lbl.visible = false
	add_child(_new_record_lbl)

	# 5. Cuenta Regresiva Central (3 - 2 - 1 - ¡YA!)
	_countdown_lbl = Label.new()
	_countdown_lbl.name = "CountdownLabel"
	_countdown_lbl.text = ""
	_countdown_lbl.anchor_left = 0.5
	_countdown_lbl.anchor_right = 0.5
	_countdown_lbl.anchor_top = 0.5
	_countdown_lbl.anchor_bottom = 0.5
	_countdown_lbl.offset_left = -200.0
	_countdown_lbl.offset_right = 200.0
	_countdown_lbl.offset_top = -70.0
	_countdown_lbl.offset_bottom = 70.0
	_countdown_lbl.pivot_offset = Vector2(200.0, 70.0)
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_lbl.add_theme_font_size_override("font_size", 96)
	_countdown_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22))
	_countdown_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
	_countdown_lbl.add_theme_constant_override("outline_size", 10)
	_countdown_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_countdown_lbl.visible = false
	add_child(_countdown_lbl)

	# 6. Menú de Pausa (Esc) — PROCESS_MODE_ALWAYS
	_pause_overlay = ColorRect.new()
	_pause_overlay.name = "PauseMenu"
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.color = Color(0.02, 0.03, 0.06, 0.72)
	_pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_overlay.visible = false
	add_child(_pause_overlay)

	var p_center := CenterContainer.new()
	p_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(p_center)

	var p_card := PanelContainer.new()
	p_card.theme = AAATypography.build_aaa_theme()
	p_card.custom_minimum_size = Vector2(360, 0)
	p_card.add_theme_stylebox_override("panel", _make_glass_panel(AAATypography.COL_HAIRLINE, 8))
	p_center.add_child(p_card)

	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 12)
	p_card.add_child(p_vb)

	var p_title := Label.new()
	p_title.text = "PAUSA"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_title.add_theme_font_size_override("font_size", 30)
	p_title.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99))
	p_vb.add_child(p_title)

	_add_menu_btn(p_vb, "REANUDAR CARRERA", AAATypography.COL_ACCENT_RED, func(): _set_paused(false))
	_pause_sound_btn = _add_menu_btn(p_vb, "SONIDO: OFF" if AudioServer.is_bus_mute(0) else "SONIDO: ON", AAATypography.COL_HAIRLINE, func():
		var m: bool = not AudioServer.is_bus_mute(0)
		AudioServer.set_bus_mute(0, m)
		if _pause_sound_btn:
			_pause_sound_btn.text = "SONIDO: OFF" if m else "SONIDO: ON"
	)
	_add_menu_btn(p_vb, "REINICIAR CARRERA", AAATypography.COL_HAIRLINE, func():
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	_add_menu_btn(p_vb, "VOLVER AL SHOWROOM", AAATypography.COL_HAIRLINE, func():
		get_tree().paused = false
		var gc := get_node_or_null("/root/GameConfig")
		var mp: String = str(gc.get("main_menu_scene_path")) if gc else "res://scenes/main_menu.tscn"
		get_tree().change_scene_to_file(mp)
	)
	if not OS.has_feature("web"):
		_add_menu_btn(p_vb, "SALIR DEL JUEGO", AAATypography.COL_HAIRLINE, func():
			get_tree().paused = false
			get_tree().quit()
		)

	# 7. Panel de Fin de Carrera
	_finish_overlay = ColorRect.new()
	_finish_overlay.name = "FinishPanel"
	_finish_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish_overlay.color = Color(0.02, 0.03, 0.06, 0.78)
	_finish_overlay.visible = false
	add_child(_finish_overlay)

	var f_center := CenterContainer.new()
	f_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish_overlay.add_child(f_center)

	var f_card := PanelContainer.new()
	f_card.theme = AAATypography.build_aaa_theme()
	f_card.custom_minimum_size = Vector2(420, 0)
	f_card.add_theme_stylebox_override("panel", _make_glass_panel(AAATypography.COL_HAIRLINE, 8))
	f_center.add_child(f_card)

	var f_vb := VBoxContainer.new()
	f_vb.add_theme_constant_override("separation", 12)
	f_card.add_child(f_vb)

	_finish_title_lbl = Label.new()
	_finish_title_lbl.text = "CARRERA FINALIZADA"
	_finish_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_title_lbl.add_theme_font_size_override("font_size", 28)
	_finish_title_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	f_vb.add_child(_finish_title_lbl)

	_finish_details_lbl = Label.new()
	_finish_details_lbl.text = "POSICIÓN: 1° / 4\nTIEMPO: 00:00.00"
	_finish_details_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_details_lbl.add_theme_font_size_override("font_size", 18)
	_finish_details_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	f_vb.add_child(_finish_details_lbl)

	_finish_reward_lbl = Label.new()
	_finish_reward_lbl.text = "RECOMPENSA: +$1000\nSALDO TOTAL: $1000"
	_finish_reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_reward_lbl.add_theme_font_size_override("font_size", 20)
	_finish_reward_lbl.add_theme_color_override("font_color", Color(0.32, 0.98, 0.56))
	f_vb.add_child(_finish_reward_lbl)

	_finish_lb_lbl = Label.new()
	_finish_lb_lbl.text = ""
	_finish_lb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_lb_lbl.add_theme_font_size_override("font_size", 14)
	_finish_lb_lbl.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86))
	_finish_lb_lbl.visible = false
	f_vb.add_child(_finish_lb_lbl)

	# 8. Pill de Modo de Juego (Centro Arriba) + Banner de Logro Desbloqueado
	_mode_banner_lbl = Label.new()
	_mode_banner_lbl.name = "ModeBannerLabel"
	_mode_banner_lbl.text = ""
	_mode_banner_lbl.anchor_left = 0.5
	_mode_banner_lbl.anchor_right = 0.5
	_mode_banner_lbl.anchor_top = 0.0
	_mode_banner_lbl.offset_left = -260.0
	_mode_banner_lbl.offset_right = 260.0
	_mode_banner_lbl.offset_top = 16.0
	_mode_banner_lbl.offset_bottom = 48.0
	_mode_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_banner_lbl.add_theme_font_size_override("font_size", 18)
	_mode_banner_lbl.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99))
	_mode_banner_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_mode_banner_lbl.add_theme_constant_override("outline_size", 4)
	_mode_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mode_banner_lbl)

	_ach_banner_panel = PanelContainer.new()
	_ach_banner_panel.name = "AchievementToast"
	_ach_banner_panel.theme = AAATypography.build_aaa_theme()
	_ach_banner_panel.anchor_left = 0.5
	_ach_banner_panel.anchor_right = 0.5
	_ach_banner_panel.anchor_top = 0.08
	_ach_banner_panel.offset_left = -220.0
	_ach_banner_panel.offset_right = 220.0
	_ach_banner_panel.offset_top = 0.0
	_ach_banner_panel.offset_bottom = 54.0
	_ach_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ach_banner_panel.add_theme_stylebox_override("panel", _make_glass_panel(Color(0.95, 0.78, 0.24, 0.90), 8))
	_ach_banner_panel.visible = false
	add_child(_ach_banner_panel)

	_ach_banner_lbl = Label.new()
	_ach_banner_lbl.text = ""
	_ach_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ach_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ach_banner_lbl.add_theme_font_size_override("font_size", 17)
	_ach_banner_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.34))
	_ach_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ach_banner_panel.add_child(_ach_banner_lbl)

	# 9. Controles Táctiles Nativos Multi-Touch (Android / iOS / Tablet — integrados en el HUD unificado!)
	_build_native_touch_controls()

	_finish_next_btn = _add_menu_btn(f_vb, "SIGUIENTE CIRCUITO  ▶", AAATypography.COL_ACCENT_RED, func():
		get_tree().paused = false
		var gc := get_node_or_null("/root/GameConfig")
		if gc:
			var cur_t: int = int(gc.get("selected_track_index"))
			var max_t: int = int(gc.get("DEMO_MAX_TRACKS")) if (gc.has_method("is_demo_build") and bool(gc.call("is_demo_build"))) else 27
			gc.set("selected_track_index", (cur_t + 1) % maxi(1, max_t))
			gc.set("launched_from_3d_menu", true)
			if gc.has_method("save_data"):
				gc.call("save_data")
		get_tree().reload_current_scene()
	)
	_add_menu_btn(f_vb, "REINICIAR CARRERA", AAATypography.COL_HAIRLINE, func():
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	_add_menu_btn(f_vb, "VOLVER AL SHOWROOM", AAATypography.COL_HAIRLINE, func():
		get_tree().paused = false
		var gc := get_node_or_null("/root/GameConfig")
		var mp: String = str(gc.get("main_menu_scene_path")) if gc else "res://scenes/main_menu.tscn"
		get_tree().change_scene_to_file(mp)
	)
	var gc_demo_f := get_node_or_null("/root/GameConfig")
	if gc_demo_f and gc_demo_f.has_method("is_demo_build") and bool(gc_demo_f.call("is_demo_build")):
		_add_menu_btn(f_vb, "⭐ COMPRAR FULL · 27 PISTAS + ULTRA ($3.99)", Color(0.96, 0.76, 0.20), func():
			var g := get_node_or_null("/root/GameConfig")
			if g and g.has_method("open_full_store_page"):
				g.call("open_full_store_page")
		)

func _add_menu_btn(parent: Node, title: String, accent: Color, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.custom_minimum_size = Vector2(0, 50)
	btn.add_theme_font_size_override("font_size", 20)
	var is_prim: bool = (accent == AAATypography.COL_ACCENT_RED)
	AAATypography.style_luxury_button(btn, accent, is_prim, 6)
	btn.pressed.connect(cb)
	parent.add_child(btn)
	return btn

func _unhandled_input(event: InputEvent) -> void:
	if not _hud_visible_state or _race_finished_flag:
		return
	var is_esc: bool = false
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		is_esc = true
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		is_esc = true
	if is_esc:
		_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()

func _set_paused(p: bool) -> void:
	get_tree().paused = p
	if _pause_overlay:
		_pause_overlay.visible = p

func update_hud(speed_kmh: float, rpm_ratio: float, gear: String, nitro_ratio: float, is_using_nitro: bool) -> void:
	_last_kmh = maxf(0.0, speed_kmh)
	if _speed_lbl:
		_speed_lbl.text = "%d" % int(round(_last_kmh))
	if _speed_lines_ctrl:
		_speed_lines_ctrl.visible = false
	if _gear_lbl:
		_gear_lbl.text = gear
	_rpm_smooth = lerpf(_rpm_smooth, clampf(rpm_ratio, 0.0, 1.0), 0.22)
	_nitro_smooth = lerpf(_nitro_smooth, clampf(nitro_ratio, 0.0, 1.0), 0.20)
	_is_using_nitro = is_using_nitro
	if _rpm_bar:
		_rpm_bar.value = _rpm_smooth * 100.0
	if _nitro_bar:
		_nitro_bar.value = _nitro_smooth * 100.0

func update_race_info(position: int, total_racers: int, lap: int, total_laps: int, time_sec: float) -> void:
	if _pos_lbl:
		_pos_lbl.text = "%d° / %d" % [position, total_racers]
	if _lap_lbl:
		_lap_lbl.text = "VUELTA %d / %d" % [lap, total_laps]
	if _timer_lbl:
		_timer_lbl.text = _format_time(time_sec)

func show_new_record_banner(lap_time: float) -> void:
	_refresh_record_label()
	if _new_record_lbl:
		_new_record_lbl.text = "¡NUEVO RÉCORD DE VUELTA! (%s)" % _format_time(lap_time)
		_new_record_lbl.visible = true
		_record_banner_timer = 2.5

func show_countdown_step(text_step: String, is_go: bool) -> void:
	if not _countdown_lbl:
		return
	_countdown_lbl.text = text_step
	_countdown_lbl.visible = true
	_countdown_lbl.add_theme_color_override("font_color", Color(0.22, 1.0, 0.62) if is_go else Color(1.0, 0.86, 0.22))
	_countdown_lbl.scale = Vector2(1.45, 1.45)
	var tw := create_tween()
	tw.tween_property(_countdown_lbl, "scale", Vector2(1.0, 1.0), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func hide_countdown() -> void:
	if _countdown_lbl:
		_countdown_lbl.visible = false

func show_finish_screen(final_pos: int, total_racers: int, total_time: float, reward: int, total_bal: int, extra_note: String = "") -> void:
	_race_finished_flag = true
	if _pause_overlay:
		_pause_overlay.visible = false
	if _touch_root:
		_touch_root.visible = false
	if _finish_title_lbl:
		if final_pos == 0:
			_finish_title_lbl.text = "🚔 ARRESTADO (BUSTED)"
			_finish_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.22, 0.22))
		else:
			_finish_title_lbl.text = "CARRERA FINALIZADA"
			_finish_title_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	if _finish_next_btn:
		var gc_fn := get_node_or_null("/root/GameConfig")
		var gm_fn: String = str(gc_fn.get("game_mode")) if gc_fn else "Carrera"
		var ch_rnd: int = int(gc_fn.get("championship_round")) if gc_fn else 0
		if gm_fn == "Campeonato" and ch_rnd >= 2 and ch_rnd <= 3:
			_finish_next_btn.text = "🏆 SIGUIENTE RONDA (%d / 3)  ▶" % ch_rnd
		else:
			_finish_next_btn.text = "SIGUIENTE CIRCUITO  ▶"
	if _finish_details_lbl:
		var det: String = ("ESTADO: CAPTURADO POR LA POLICÍA\nTIEMPO DE FUGA: %s" % _format_time(total_time)) if final_pos == 0 else ("POSICIÓN FINAL: %d° / %d\nTIEMPO TOTAL: %s" % [final_pos, total_racers, _format_time(total_time)])
		if not extra_note.is_empty():
			det += "\n" + extra_note
		_finish_details_lbl.text = det
	if _finish_reward_lbl:
		_finish_reward_lbl.text = "RECOMPENSA: +$%d\nSALDO TOTAL: $%d" % [reward, total_bal]
	if _finish_overlay:
		_finish_overlay.visible = true
	_refresh_record_label()

func update_finish_leaderboard(rows: Array) -> void:
	if not _finish_lb_lbl:
		return
	if rows.is_empty():
		_finish_lb_lbl.visible = false
		return
	var lines: Array[String] = ["— TOP MUNDIAL DEL CIRCUITO —"]
	var lim: int = mini(5, rows.size())
	for i in range(lim):
		var r: Dictionary = rows[i] as Dictionary
		var nm: String = str(r.get("driver_name", r.get("name", "PILOTO")))
		var tm: float = float(r.get("best_time", r.get("time", 0.0)))
		lines.append("#%d  %s  ·  %s" % [i + 1, nm, _format_time(tm)])
	_finish_lb_lbl.text = "\n".join(lines)
	_finish_lb_lbl.visible = true

func update_mode_status(text_val: String, accent_col: Color = Color(0.96, 0.97, 0.99)) -> void:
	if _mode_banner_lbl:
		_mode_banner_lbl.text = text_val
		_mode_banner_lbl.add_theme_color_override("font_color", accent_col)

func show_achievement_banner(title_txt: String, reward_cash: int) -> void:
	if _ach_banner_panel and _ach_banner_lbl:
		_ach_banner_lbl.text = "🏆 LOGRO: %s  (+$%d)" % [title_txt, reward_cash]
		_ach_banner_panel.visible = true
		_ach_banner_timer = 3.5

func show_event_toast(msg: String, accent_col: Color = Color(0.22, 0.94, 1.0)) -> void:
	if _toast_lbl == null:
		_toast_lbl = Label.new()
		_toast_lbl.anchor_left = 0.5; _toast_lbl.anchor_right = 0.5
		_toast_lbl.anchor_top = 0.24; _toast_lbl.anchor_bottom = 0.24
		_toast_lbl.offset_left = -260.0; _toast_lbl.offset_right = 260.0
		_toast_lbl.offset_top = 0.0; _toast_lbl.offset_bottom = 44.0
		_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast_lbl.add_theme_font_size_override("font_size", 26)
		_toast_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
		_toast_lbl.add_theme_constant_override("outline_size", 6)
		_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_toast_lbl)
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", accent_col)
	_toast_lbl.visible = true
	_toast_timer = 1.9

func update_rival_alerts(left_near: bool, right_near: bool) -> void:
	if _rival_l_lbl == null:
		_rival_l_lbl = Label.new()
		_rival_l_lbl.text = "◀ RIVAL"
		_rival_l_lbl.anchor_left = 0.02; _rival_l_lbl.anchor_top = 0.48
		_rival_l_lbl.add_theme_font_size_override("font_size", 22)
		_rival_l_lbl.add_theme_color_override("font_color", Color(1.0, 0.22, 0.22))
		_rival_l_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
		_rival_l_lbl.add_theme_constant_override("outline_size", 5)
		_rival_l_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_rival_l_lbl)
		_rival_r_lbl = Label.new()
		_rival_r_lbl.text = "RIVAL ▶"
		_rival_r_lbl.anchor_left = 0.86; _rival_r_lbl.anchor_right = 0.98; _rival_r_lbl.anchor_top = 0.48
		_rival_r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_rival_r_lbl.add_theme_font_size_override("font_size", 22)
		_rival_r_lbl.add_theme_color_override("font_color", Color(1.0, 0.22, 0.22))
		_rival_r_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
		_rival_r_lbl.add_theme_constant_override("outline_size", 5)
		_rival_r_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_rival_r_lbl)
	if _speed_lines_ctrl == null:
		_speed_lines_ctrl = Control.new()
		_speed_lines_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
		_speed_lines_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_speed_lines_ctrl.visible = false
		_speed_lines_ctrl.draw.connect(func():
			var sz: Vector2 = _speed_lines_ctrl.size
			var c: Vector2 = sz * 0.5
			var alpha: float = clampf((_last_kmh - 275.0) / 110.0, 0.0, 0.55)
			var col := Color(0.82, 0.94, 1.0, alpha)
			for i in range(18):
				var ang: float = (float(i) / 18.0) * TAU + sin(_redline_flash_t * 0.4 + float(i)) * 0.04
				var dir := Vector2(cos(ang), sin(ang))
				var p0: Vector2 = c + dir * (minf(sz.x, sz.y) * 0.40)
				var p1: Vector2 = c + dir * (maxf(sz.x, sz.y) * 0.68)
				_speed_lines_ctrl.draw_line(p0, p1, col, 2.2, true)
		)
		add_child(_speed_lines_ctrl)
	_rival_l_lbl.visible = left_near
	_rival_r_lbl.visible = right_near

func _emit_touch_state() -> void:
	touch_input_changed.emit(
		bool(_touch_state["left"]), bool(_touch_state["right"]),
		bool(_touch_state["gas"]), bool(_touch_state["brake"]),
		bool(_touch_state["nitro"]), bool(_touch_state["drift"]),
		0.0, false
	)

func _set_pad_finger(key_name: String, finger_id: int, pressed: bool) -> void:
	if not _touch_fingers.has(key_name):
		_touch_fingers[key_name] = []
	var arr: Array = _touch_fingers[key_name] as Array
	if pressed:
		if not arr.has(finger_id):
			arr.append(finger_id)
	else:
		arr.erase(finger_id)
	_touch_fingers[key_name] = arr
	_touch_state[key_name] = not arr.is_empty()
	if _pad_controls.has(key_name):
		var c: Control = _pad_controls[key_name] as Control
		if c and is_instance_valid(c):
			c.queue_redraw()
	_emit_touch_state()

func _attach_multitouch(ctrl: Control, key_name: String) -> void:
	_pad_controls[key_name] = ctrl
	ctrl.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventScreenTouch:
			var te := ev as InputEventScreenTouch
			_set_pad_finger(key_name, te.index, te.pressed)
		elif ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_set_pad_finger(key_name, -100, mb.pressed)
	)
	ctrl.mouse_exited.connect(func():
		if _touch_fingers.has(key_name) and (_touch_fingers[key_name] as Array).has(-100):
			_set_pad_finger(key_name, -100, false)
	)

func _make_pro_steer_cluster(al: float, ar: float, at: float, ab: float) -> Control:
	# 100% Pro Motorsport GT3/F1 Carbon-Fiber Directional Paddles with seamless thumb-slide support!
	var cluster := Control.new()
	cluster.name = "ProSteerCluster"
	cluster.anchor_left = al; cluster.anchor_right = ar
	cluster.anchor_top = at; cluster.anchor_bottom = ab
	cluster.offset_left = 0; cluster.offset_right = 0; cluster.offset_top = 0; cluster.offset_bottom = 0
	cluster.mouse_filter = Control.MOUSE_FILTER_STOP
	_pad_controls["left"] = cluster
	_pad_controls["right"] = cluster

	var update_cluster_dir := func(finger_id: int, local_pos: Vector2, is_down: bool):
		if not is_down:
			_set_pad_finger("left", finger_id, false)
			_set_pad_finger("right", finger_id, false)
			return
		var mid_x: float = cluster.size.x * 0.5
		var on_left: bool = local_pos.x < mid_x
		_set_pad_finger("left", finger_id, on_left)
		_set_pad_finger("right", finger_id, not on_left)

	cluster.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventScreenTouch:
			var te := ev as InputEventScreenTouch
			update_cluster_dir.call(te.index, te.position, te.pressed)
		elif ev is InputEventScreenDrag:
			var dr := ev as InputEventScreenDrag
			update_cluster_dir.call(dr.index, dr.position, true)
		elif ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				update_cluster_dir.call(-100, mb.position, mb.pressed)
		elif ev is InputEventMouseMotion:
			var mm := ev as InputEventMouseMotion
			if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
				update_cluster_dir.call(-100, mm.position, true)
	)
	cluster.mouse_exited.connect(func():
		_set_pad_finger("left", -100, false)
		_set_pad_finger("right", -100, false)
	)

	cluster.draw.connect(func():
		var sz: Vector2 = cluster.size
		if sz.x < 40.0 or sz.y < 24.0:
			return
		var gap: float = maxf(sz.x * 0.045, 10.0)
		var pad_w: float = (sz.x - gap) * 0.5
		var fnt: Font = AAATypography.get_bold_font()

		for side in range(2):
			var is_left: bool = (side == 0)
			var key_name: String = "left" if is_left else "right"
			var pressed: bool = bool(_touch_state.get(key_name, false))
			var press_y: float = 5.0 if pressed else 0.0
			var x0: float = 2.0 if is_left else (pad_w + gap)
			var x1: float = (pad_w - 2.0) if is_left else (sz.x - 2.0)
			var y0: float = 4.0 + press_y
			var y1: float = sz.y - (2.0 if pressed else 7.0)
			var w: float = x1 - x0
			var h: float = y1 - y0
			var cut_outer: float = minf(w, h) * 0.24
			var cut_inner: float = minf(w, h) * 0.10

			var poly: PackedVector2Array
			if is_left:
				poly = PackedVector2Array([
					Vector2(x0 + cut_outer, y0), Vector2(x1 - cut_inner, y0),
					Vector2(x1, y0 + cut_inner), Vector2(x1, y1 - cut_inner),
					Vector2(x1 - cut_inner, y1), Vector2(x0 + cut_outer, y1),
					Vector2(x0, y1 - cut_outer), Vector2(x0, y0 + cut_outer),
				])
			else:
				poly = PackedVector2Array([
					Vector2(x0 + cut_inner, y0), Vector2(x1 - cut_outer, y0),
					Vector2(x1, y0 + cut_outer), Vector2(x1, y1 - cut_outer),
					Vector2(x1 - cut_outer, y1), Vector2(x0 + cut_inner, y1),
					Vector2(x0, y1 - cut_inner), Vector2(x0, y0 + cut_inner),
				])

			if not pressed:
				var sh_poly := PackedVector2Array()
				for p in poly:
					sh_poly.append(p + Vector2(0.0, 6.0))
				cluster.draw_colored_polygon(sh_poly, Color(0.0, 0.0, 0.0, 0.62))

			var body_col := Color(0.06, 0.24, 0.38, 0.96) if pressed else Color(0.055, 0.070, 0.105, 0.90)
			cluster.draw_colored_polygon(poly, body_col)

			var inset: float = 5.0
			var inner_poly := PackedVector2Array()
			var cx: float = (x0 + x1) * 0.5
			var cy: float = (y0 + y1) * 0.5
			for p in poly:
				var dir_c: Vector2 = (Vector2(cx, cy) - p).normalized()
				inner_poly.append(p + dir_c * inset)
			var plate_col := Color(0.10, 0.36, 0.56, 0.94) if pressed else Color(0.11, 0.135, 0.19, 0.92)
			cluster.draw_colored_polygon(inner_poly, plate_col)

			var stripe_col := Color(0.75, 0.88, 1.0, 0.10 if pressed else 0.05)
			for si in range(4):
				var frac: float = 0.20 + float(si) * 0.18
				var sx0: float = x0 + w * frac
				cluster.draw_line(Vector2(sx0, y0 + 10.0), Vector2(sx0 - h * 0.22, y1 - 24.0), stripe_col, 1.6, true)

			var gloss := PackedVector2Array([
				Vector2(x0 + (cut_outer if is_left else cut_inner), y0 + 3.0),
				Vector2(x1 - (cut_inner if is_left else cut_outer), y0 + 3.0),
				Vector2(x1 - 4.0, y0 + h * 0.34),
				Vector2(x0 + 4.0, y0 + h * 0.34),
			])
			cluster.draw_colored_polygon(gloss, Color(0.92, 0.97, 1.0, 0.20 if pressed else 0.11))

			var accent: Color = Color(0.18, 0.95, 1.0, 1.0) if pressed else Color(0.70, 0.80, 0.92, 0.88)
			var closed := PackedVector2Array(poly)
			closed.append(poly[0])
			cluster.draw_polyline(closed, accent, 3.4 if pressed else 2.4, true)

			var led_x: float = (x0 + 7.0) if is_left else (x1 - 12.0)
			var led_col: Color = Color(0.20, 0.98, 1.0, 1.0) if pressed else Color(0.24, 0.68, 0.92, 0.55)
			cluster.draw_rect(Rect2(Vector2(led_x, y0 + h * 0.24), Vector2(5.0, h * 0.44)), led_col, true)

			var bx_in: float = (x1 - 11.0) if is_left else (x0 + 11.0)
			for by in [y0 + 11.0, y1 - 11.0]:
				cluster.draw_circle(Vector2(bx_in, by), 2.4, Color(0.18, 0.22, 0.28, 0.95))
				cluster.draw_arc(Vector2(bx_in, by), 2.4, 0.0, TAU, 10, Color(0.92, 0.96, 1.0, 0.65), 1.0, true)

			var dir_x: float = -1.0 if is_left else 1.0
			var acy: float = y0 + h * 0.45
			var ah: float = minf(w, h) * 0.24
			var aw: float = minf(w, h) * 0.16
			var thick: float = maxf(minf(w, h) * 0.065, 5.5)
			for ci in range(2):
				var off_x: float = (float(ci) - 0.5) * aw * 1.15 * (-dir_x)
				var tip_x: float = cx + dir_x * aw * 0.58 + off_x
				var back_x: float = cx - dir_x * aw * 0.48 + off_x
				var chev := PackedVector2Array([
					Vector2(back_x, acy - ah),
					Vector2(tip_x, acy),
					Vector2(back_x, acy + ah),
				])
				var c_col: Color
				if ci == 0:
					c_col = Color(1.0, 1.0, 1.0, 1.0) if pressed else Color(0.94, 0.97, 1.0, 0.96)
				else:
					c_col = Color(0.24, 0.96, 1.0, 0.98) if pressed else Color(0.55, 0.72, 0.88, 0.72)
				cluster.draw_polyline(chev, c_col, thick, true)

			var lbl_txt: String = "IZQUIERDA" if is_left else "DERECHA"
			var lbl_col: Color = Color(0.26, 0.98, 1.0, 1.0) if pressed else Color(0.92, 0.96, 1.0, 0.98)
			cluster.draw_string(fnt, Vector2(x0, y1 - 12.0), lbl_txt, HORIZONTAL_ALIGNMENT_CENTER, w, 24, lbl_col)
	)
	return cluster

func _make_car_pedal(is_gas: bool, key_name: String, al: float, ar: float, at: float, ab: float) -> Control:
	# 100% Pro Motorsport GT3/F1 CNC-Machined Carbon & Titanium Pedals
	var ctrl := Control.new()
	ctrl.name = "RealGasPedal" if is_gas else "RealBrakePedal"
	ctrl.anchor_left = al; ctrl.anchor_right = ar
	ctrl.anchor_top = at; ctrl.anchor_bottom = ab
	ctrl.offset_left = 0; ctrl.offset_right = 0; ctrl.offset_top = 0; ctrl.offset_bottom = 0
	ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	_attach_multitouch(ctrl, key_name)
	ctrl.draw.connect(func():
		var sz: Vector2 = ctrl.size
		if sz.x < 18.0 or sz.y < 18.0:
			return
		var pressed: bool = bool(_touch_state.get(key_name, false))
		var press_shift: float = 8.0 if pressed else 0.0
		var accent: Color = Color(0.14, 0.96, 0.56, 1.0) if is_gas else Color(1.0, 0.20, 0.26, 1.0)
		var fnt: Font = AAATypography.get_bold_font()

		var arm_w: float = sz.x * 0.28
		var arm_x: float = (sz.x - arm_w) * 0.5
		var arm_h: float = sz.y * 0.14 + press_shift
		ctrl.draw_rect(Rect2(Vector2(arm_x, 0.0), Vector2(arm_w, arm_h)), Color(0.08, 0.10, 0.14, 0.95), true)
		ctrl.draw_rect(Rect2(Vector2(arm_x + 3.0, 0.0), Vector2(arm_w * 0.28, arm_h)), Color(0.72, 0.80, 0.90, 0.55), true)
		ctrl.draw_rect(Rect2(Vector2(arm_x + arm_w - 3.0 - arm_w * 0.22, 0.0), Vector2(arm_w * 0.22, arm_h)), Color(0.55, 0.62, 0.72, 0.40), true)

		var top_y: float = sz.y * 0.09 + press_shift
		var bot_y: float = sz.y - (2.0 if pressed else 7.0)
		var h: float = bot_y - top_y
		var top_in: float = sz.x * (0.06 if is_gas else 0.03)
		var bot_in: float = sz.x * (0.13 if is_gas else 0.08)
		var cut: float = minf(sz.x, h) * 0.11
		var outer_poly := PackedVector2Array([
			Vector2(top_in + cut, top_y),
			Vector2(sz.x - top_in - cut, top_y),
			Vector2(sz.x - top_in, top_y + cut),
			Vector2(sz.x - bot_in, bot_y - cut),
			Vector2(sz.x - bot_in - cut, bot_y),
			Vector2(bot_in + cut, bot_y),
			Vector2(bot_in, bot_y - cut),
			Vector2(top_in, top_y + cut),
		])

		if not pressed:
			var sh_p := PackedVector2Array()
			for p in outer_poly:
				sh_p.append(p + Vector2(3.0, 7.0))
			ctrl.draw_colored_polygon(sh_p, Color(0.0, 0.0, 0.0, 0.65))

		var body_col := Color(accent.r * 0.22, accent.g * 0.24, accent.b * 0.22, 0.96) if pressed else Color(0.055, 0.068, 0.098, 0.94)
		ctrl.draw_colored_polygon(outer_poly, body_col)

		var cx: float = sz.x * 0.5
		var cy: float = (top_y + bot_y) * 0.5
		var inner_poly := PackedVector2Array()
		for p in outer_poly:
			var d_c: Vector2 = (Vector2(cx, cy) - p).normalized()
			inner_poly.append(p + d_c * 5.0)
		var plate_col := Color(accent.r * 0.30 + 0.08, accent.g * 0.30 + 0.09, accent.b * 0.28 + 0.10, 0.96) if pressed else Color(0.13, 0.16, 0.22, 0.94)
		ctrl.draw_colored_polygon(inner_poly, plate_col)

		var sheen := PackedVector2Array([
			inner_poly[0],
			Vector2(lerpf(inner_poly[0].x, inner_poly[1].x, 0.56), inner_poly[0].y),
			Vector2(lerpf(inner_poly[5].x, inner_poly[4].x, 0.32), inner_poly[5].y),
			inner_poly[6],
			inner_poly[7],
		])
		ctrl.draw_colored_polygon(sheen, Color(0.94, 0.98, 1.0, 0.16 if pressed else 0.10))

		var rim := PackedVector2Array(outer_poly)
		rim.append(outer_poly[0])
		ctrl.draw_polyline(rim, accent if pressed else Color(0.72, 0.80, 0.92, 0.86), 3.4 if pressed else 2.3, true)

		var led_l: float = top_in + cut + 4.0
		var led_w: float = maxf((sz.x - (top_in + cut) * 2.0) - 8.0, 14.0)
		ctrl.draw_rect(Rect2(Vector2(led_l, top_y + 7.0), Vector2(led_w, 5.5)), accent if pressed else Color(accent.r, accent.g, accent.b, 0.72), true)

		for rp in [
			Vector2(top_in + 12.0, top_y + 18.0),
			Vector2(sz.x - top_in - 12.0, top_y + 18.0),
			Vector2(sz.x - bot_in - 12.0, bot_y - 30.0),
			Vector2(bot_in + 12.0, bot_y - 30.0),
		]:
			ctrl.draw_circle(rp, 2.5, Color(0.16, 0.20, 0.26, 0.96))
			ctrl.draw_arc(rp, 2.5, 0.0, TAU, 10, Color(0.92, 0.96, 1.0, 0.70), 1.0, true)

		var rows: int = 5 if is_gas else 3
		var start_y: float = top_y + 24.0
		var end_y: float = bot_y - 34.0
		var usable_h: float = maxf(end_y - start_y, 26.0)
		var step_y: float = usable_h / float(rows)
		for i in range(rows):
			var frac: float = (float(i) + 0.35) / float(rows)
			var ry: float = start_y + float(i) * step_y + step_y * 0.24
			var lx: float = lerpf(top_in + 13.0, bot_in + 13.0, frac)
			var rx: float = lerpf(sz.x - top_in - 13.0, sz.x - bot_in - 13.0, frac)
			var gw: float = maxf(rx - lx, 12.0)
			ctrl.draw_rect(Rect2(Vector2(lx, ry - 4.0), Vector2(gw, 8.0)), Color(0.05, 0.06, 0.09, 0.96), true)
			ctrl.draw_rect(Rect2(Vector2(lx + 2.0, ry - 4.0), Vector2(maxf(gw - 4.0, 6.0), 1.8)), Color(accent.r, accent.g, accent.b, 0.55) if pressed else Color(0.60, 0.70, 0.84, 0.48), true)
			var cols: int = 2 if is_gas else 3
			var hy: float = ry + step_y * 0.48
			if hy < end_y - 6.0:
				for c_idx in range(cols):
					var hx: float = lerpf(lx + 4.0, rx - 4.0, float(c_idx + 1) / float(cols + 1))
					ctrl.draw_circle(Vector2(hx, hy), 3.8, Color(0.05, 0.06, 0.09, 0.98))
					ctrl.draw_arc(Vector2(hx, hy), 3.8, 0.0, TAU, 12, Color(0.84, 0.90, 0.98, 0.62), 1.1, true)

		var badge_l: float = bot_in + 6.0
		var badge_w: float = maxf(sz.x - (bot_in + 6.0) * 2.0, 24.0)
		var badge_y: float = bot_y - 38.0
		ctrl.draw_rect(Rect2(Vector2(badge_l, badge_y), Vector2(badge_w, 34.0)), Color(0.04, 0.05, 0.08, 0.94), true)
		ctrl.draw_rect(Rect2(Vector2(badge_l, badge_y), Vector2(badge_w, 2.5)), accent if pressed else Color(accent.r, accent.g, accent.b, 0.78), true)
		var lbl_txt: String = "ACELERAR" if is_gas else "FRENAR"
		var txt_col := accent if pressed else Color(0.96, 0.98, 1.0, 0.98)
		ctrl.draw_string(fnt, Vector2(badge_l, bot_y - 11.0), lbl_txt, HORIZONTAL_ALIGNMENT_CENTER, badge_w, 25, txt_col)
	)
	return ctrl

func _make_pro_icon_pad(icon_type: String, label_txt: String, accent: Color, key_name: String, al: float, ar: float, at: float, ab: float, is_circle: bool = true, on_click_cb: Callable = Callable()) -> Control:
	# 100% Pro Motorsport Vector Icon Buttons (carbon-titanium housing + crisp custom icon)
	var ctrl := Control.new()
	ctrl.name = "ProIconPad_" + icon_type
	ctrl.anchor_left = al; ctrl.anchor_right = ar
	ctrl.anchor_top = at; ctrl.anchor_bottom = ab
	ctrl.offset_left = 0; ctrl.offset_right = 0; ctrl.offset_top = 0; ctrl.offset_bottom = 0
	ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	ctrl.set_meta("_tap_pressed", false)

	if on_click_cb.is_valid():
		ctrl.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventScreenTouch:
				var te := ev as InputEventScreenTouch
				ctrl.set_meta("_tap_pressed", te.pressed)
				ctrl.queue_redraw()
				if te.pressed:
					on_click_cb.call()
			elif ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT:
					ctrl.set_meta("_tap_pressed", mb.pressed)
					ctrl.queue_redraw()
					if mb.pressed:
						on_click_cb.call()
		)
		ctrl.mouse_exited.connect(func():
			if bool(ctrl.get_meta("_tap_pressed", false)):
				ctrl.set_meta("_tap_pressed", false)
				ctrl.queue_redraw()
		)
	elif not key_name.is_empty():
		_attach_multitouch(ctrl, key_name)

	ctrl.draw.connect(func():
		var sz: Vector2 = ctrl.size
		if sz.x < 24.0 or sz.y < 24.0:
			return
		var pressed: bool = bool(_touch_state.get(key_name, false)) if not key_name.is_empty() else bool(ctrl.get_meta("_tap_pressed", false))
		var press_y: float = 4.0 if pressed else 0.0
		var cx: float = sz.x * 0.5
		var cy: float = sz.y * 0.5 + press_y * 0.6
		var r: float = minf(sz.x, sz.y) * 0.46
		var fnt: Font = AAATypography.get_bold_font()

		if is_circle:
			if not pressed:
				ctrl.draw_circle(Vector2(cx, cy + 5.0), r + 1.0, Color(0.0, 0.0, 0.0, 0.62))
			var outer_c := Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.28, 0.96) if pressed else Color(0.055, 0.070, 0.105, 0.92)
			ctrl.draw_circle(Vector2(cx, cy), r, outer_c)
			var inner_c := Color(accent.r * 0.40 + 0.06, accent.g * 0.40 + 0.06, accent.b * 0.40 + 0.08, 0.95) if pressed else Color(0.11, 0.14, 0.20, 0.94)
			ctrl.draw_circle(Vector2(cx, cy), r - 5.0, inner_c)
			ctrl.draw_arc(Vector2(cx, cy), r - 6.0, -PI * 0.85, -PI * 0.15, 24, Color(0.95, 0.98, 1.0, 0.26 if pressed else 0.16), 3.0, true)
			ctrl.draw_arc(Vector2(cx, cy), r, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 1.0) if pressed else accent, 3.6 if pressed else 2.6, true)
			ctrl.draw_arc(Vector2(cx, cy), r - 4.5, 0.0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.45), 1.4, true)
		else:
			var m: float = 3.0
			var x0: float = m
			var x1: float = sz.x - m
			var y0: float = m + press_y
			var y1: float = sz.y - (2.0 if pressed else 6.0)
			var cut: float = minf(x1 - x0, y1 - y0) * 0.22
			var poly := PackedVector2Array([
				Vector2(x0 + cut, y0), Vector2(x1 - cut, y0),
				Vector2(x1, y0 + cut), Vector2(x1, y1 - cut),
				Vector2(x1 - cut, y1), Vector2(x0 + cut, y1),
				Vector2(x0, y1 - cut), Vector2(x0, y0 + cut),
			])
			if not pressed:
				var shp := PackedVector2Array()
				for p in poly:
					shp.append(p + Vector2(0.0, 5.0))
				ctrl.draw_colored_polygon(shp, Color(0.0, 0.0, 0.0, 0.60))
			var bg_o := Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.24, 0.96) if pressed else Color(0.055, 0.070, 0.105, 0.92)
			ctrl.draw_colored_polygon(poly, bg_o)
			var in_p := PackedVector2Array()
			var pc := Vector2((x0 + x1) * 0.5, (y0 + y1) * 0.5)
			for p in poly:
				in_p.append(p + (pc - p).normalized() * 4.5)
			var bg_i := Color(accent.r * 0.36 + 0.08, accent.g * 0.36 + 0.08, accent.b * 0.36 + 0.08, 0.95) if pressed else Color(0.11, 0.14, 0.20, 0.94)
			ctrl.draw_colored_polygon(in_p, bg_i)
			var closed := PackedVector2Array(poly)
			closed.append(poly[0])
			ctrl.draw_polyline(closed, Color(1.0, 1.0, 1.0, 1.0) if pressed else accent, 3.2 if pressed else 2.3, true)

		var ic_y: float = cy - r * 0.14
		var s: float = r * 0.56
		var ic_col: Color = Color(1.0, 1.0, 1.0, 1.0) if pressed else Color(0.95, 0.98, 1.0, 0.96)
		var hi_col: Color = Color(1.0, 1.0, 1.0, 1.0) if pressed else accent

		if icon_type == "nitro":
			var bw: float = s * 0.58
			var bh: float = s * 0.92
			var bx: float = cx - bw * 0.62
			var by: float = ic_y - bh * 0.46
			ctrl.draw_rect(Rect2(Vector2(bx + bw * 0.30, by - bh * 0.20), Vector2(bw * 0.40, bh * 0.18)), ic_col, true)
			ctrl.draw_rect(Rect2(Vector2(bx + bw * 0.14, by - bh * 0.26), Vector2(bw * 0.72, bh * 0.09)), hi_col, true)
			ctrl.draw_rect(Rect2(Vector2(bx, by), Vector2(bw, bh)), hi_col, true)
			ctrl.draw_rect(Rect2(Vector2(bx + 2.0, by + bh * 0.22), Vector2(bw - 4.0, bh * 0.34)), Color(0.05, 0.08, 0.13, 0.92), true)
			ctrl.draw_string(fnt, Vector2(bx, by + bh * 0.49), "N2O", HORIZONTAL_ALIGNMENT_CENTER, bw, int(maxf(s * 0.32, 9.0)), ic_col)
			var lx: float = cx + s * 0.34
			var bolt := PackedVector2Array([
				Vector2(lx + s * 0.16, ic_y - s * 0.58),
				Vector2(lx - s * 0.24, ic_y + s * 0.02),
				Vector2(lx + s * 0.02, ic_y + s * 0.02),
				Vector2(lx - s * 0.18, ic_y + s * 0.58),
				Vector2(lx + s * 0.30, ic_y - s * 0.08),
				Vector2(lx + s * 0.02, ic_y - s * 0.08),
			])
			ctrl.draw_colored_polygon(bolt, ic_col)

		elif icon_type == "drift":
			var dr: float = s * 0.56
			ctrl.draw_arc(Vector2(cx, ic_y), dr, 0.0, TAU, 28, ic_col, 3.0, true)
			ctrl.draw_arc(Vector2(cx, ic_y), dr + s * 0.24, PI * 0.72, PI * 1.28, 16, hi_col, 3.6, true)
			ctrl.draw_arc(Vector2(cx, ic_y), dr + s * 0.24, -PI * 0.28, PI * 0.28, 16, hi_col, 3.6, true)
			ctrl.draw_string(fnt, Vector2(cx - dr, ic_y + dr * 0.42), "P", HORIZONTAL_ALIGNMENT_CENTER, dr * 2.0, int(maxf(dr * 1.25, 14.0)), hi_col)

		elif icon_type == "camera":
			var cw: float = s * 1.28
			var ch: float = s * 0.80
			var cx0: float = cx - cw * 0.5
			var cy0: float = ic_y - ch * 0.44
			var hump := PackedVector2Array([
				Vector2(cx - cw * 0.24, cy0),
				Vector2(cx - cw * 0.16, cy0 - ch * 0.22),
				Vector2(cx + cw * 0.16, cy0 - ch * 0.22),
				Vector2(cx + cw * 0.24, cy0),
			])
			ctrl.draw_colored_polygon(hump, ic_col)
			ctrl.draw_rect(Rect2(Vector2(cx0, cy0), Vector2(cw, ch)), ic_col, true)
			var lr: float = ch * 0.34
			ctrl.draw_circle(Vector2(cx, cy0 + ch * 0.52), lr + 2.5, Color(0.06, 0.08, 0.12, 0.96))
			ctrl.draw_arc(Vector2(cx, cy0 + ch * 0.52), lr, 0.0, TAU, 24, hi_col, 2.4, true)
			ctrl.draw_circle(Vector2(cx - lr * 0.28, cy0 + ch * 0.52 - lr * 0.28), lr * 0.22, Color(1.0, 1.0, 1.0, 0.88))
			ctrl.draw_circle(Vector2(cx0 + cw * 0.84, cy0 + ch * 0.22), 2.8, Color(1.0, 0.22, 0.24, 1.0))

		elif icon_type == "reset":
			var rr: float = s * 0.58
			ctrl.draw_arc(Vector2(cx, ic_y), rr, -PI * 0.35, PI * 1.25, 28, ic_col, 3.8, true)
			var ang: float = -PI * 0.35
			var tip := Vector2(cx + cos(ang) * rr, ic_y + sin(ang) * rr)
			var head := PackedVector2Array([
				tip + Vector2(s * 0.12, -s * 0.26),
				tip + Vector2(s * 0.16, s * 0.24),
				tip + Vector2(-s * 0.28, s * 0.06),
			])
			ctrl.draw_colored_polygon(head, hi_col)

		var lbl_y: float = (cy + r * 0.78) if is_circle else (sz.y - (8.0 if pressed else 11.0))
		ctrl.draw_string(fnt, Vector2(0.0, lbl_y), label_txt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 15, hi_col)
	)
	return ctrl

func _build_native_touch_controls() -> void:
	var show_touch: bool = OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()
	_touch_root = Control.new()
	_touch_root.name = "UnifiedTouchControls"
	_touch_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_root.modulate = Color(1.0, 1.0, 1.0, 0.84)
	_touch_root.z_index = 50
	_touch_root.visible = show_touch
	add_child(_touch_root)

	var ps_blue := Color(0.20, 0.82, 1.0, 0.96)
	var ps_amb  := Color(1.0, 0.68, 0.18, 0.96)
	var ps_wht  := Color(0.86, 0.90, 0.96, 0.92)

	# === LADO IZQUIERDO: LEVAS DE DIRECCIÓN GT3/F1 EN FIBRA DE CARBONO ===
	_touch_root.add_child(_make_pro_steer_cluster(0.015, 0.245, 0.74, 0.96))

	# === LADO DERECHO: PEDALES CNC DE TITANIO Y CARBONO (FRENAR · ACELERAR) ===
	_touch_root.add_child(_make_car_pedal(false, "brake", 0.755, 0.860, 0.74, 0.96))
	_touch_root.add_child(_make_car_pedal(true,  "gas",   0.875, 0.985, 0.68, 0.96))

	# === BOTONES SECUNDARIOS CON FIGURAS VECTORIALES PRO (NITRO · DRIFT · CÁMARA · PISTA) ===
	_touch_root.add_child(_make_pro_icon_pad("nitro",  "NITRO",  ps_blue, "nitro", 0.890, 0.985, 0.52, 0.66, true))
	_touch_root.add_child(_make_pro_icon_pad("drift",  "DRIFT",  ps_amb,  "drift", 0.765, 0.860, 0.58, 0.72, true))
	_touch_root.add_child(_make_pro_icon_pad("camera", "CÁMARA", ps_wht,  "",      0.015, 0.115, 0.59, 0.72, false, func(): touch_cam_requested.emit()))
	_touch_root.add_child(_make_pro_icon_pad("reset",  "PISTA",  ps_blue, "",      0.125, 0.225, 0.59, 0.72, false, func(): touch_reset_requested.emit()))

func _refresh_record_label() -> void:
	if not _record_lbl:
		return
	var gc := get_node_or_null("/root/GameConfig")
	var best_t: float = float(gc.get("best_lap_time")) if gc else 0.0
	_record_lbl.text = "RÉCORD: %s" % _format_time(best_t)

func _format_time(t_sec: float) -> String:
	if t_sec <= 0.0:
		return "--:--.--"
	var mins: int = int(t_sec / 60.0)
	var secs: int = int(fmod(t_sec, 60.0))
	var cs: int = int(fmod(t_sec * 100.0, 100.0))
	return "%02d:%02d.%02d" % [mins, secs, cs]

func _process(delta: float) -> void:
	if not visible:
		return
	_redline_flash_t += delta * 14.0
	if _rpm_fill_sb:
		if _rpm_smooth > 0.88:
			var pulse: bool = sin(_redline_flash_t) > 0.0
			_rpm_fill_sb.bg_color = Color(0.92, 0.12, 0.16) if pulse else Color(0.96, 0.42, 0.14)
			if _gear_lbl:
				_gear_lbl.add_theme_color_override("font_color", Color(0.96, 0.18, 0.20) if pulse else Color(0.98, 0.98, 1.0))
		elif _rpm_smooth > 0.65:
			_rpm_fill_sb.bg_color = Color(0.92, 0.72, 0.20)
			if _gear_lbl:
				_gear_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
		else:
			_rpm_fill_sb.bg_color = Color(0.88, 0.90, 0.94)
			if _gear_lbl:
				_gear_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))

	if _nitro_fill_sb:
		if _is_using_nitro:
			_nitro_fill_sb.bg_color = Color(0.76, 0.88, 1.0)
		else:
			_nitro_fill_sb.bg_color = Color(0.32, 0.62, 0.92)

	if _record_banner_timer > 0.0:
		_record_banner_timer -= delta
		if _record_banner_timer <= 0.0 and _new_record_lbl:
			_new_record_lbl.visible = false
	if _ach_banner_timer > 0.0:
		_ach_banner_timer -= delta
		if _ach_banner_timer <= 0.0 and _ach_banner_panel:
			_ach_banner_panel.visible = false
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_lbl:
			_toast_lbl.visible = false
