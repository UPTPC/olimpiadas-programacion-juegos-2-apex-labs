extends CanvasLayer
class_name RacingHUD
## Motorsport Pro / Motorsport Pro Inspired Professional Racing Interface:
##   - Strict luxury motorsport palette: Obsidian Matte Glass, Titanium White, Brushed Silver, GP Crimson
##   - Zero cartoon emojis — crisp uppercase geometric typography & clean hairline dividers
##   - 2-Step Pilot Sign-In -> Motorsport Garage Lobby -> Minimalist Broadcast HUD -> Podium Report

const MinimapScript = preload("res://track_minimap.gd")
const TachoScript = preload("res://nfs_tachometer.gd")
const FIATelemetryScript = preload("res://fia_telemetry.gd")
const AAAType = preload("res://aaa_typography.gd")
const PostShader = preload("res://cinematic_post.gdshader")

signal race_started(driver_name: String, paint_color: Color, caliper_color: Color, weather_idx: int, car_style: int, difficulty_idx: int, total_laps: int, track_idx: int)
signal track_preview_changed(track_idx: int)
signal car_preview_changed(car_style: int)
signal paint_preview_changed(paint_color: Color)
signal paint_finish_preview_changed(finish_mode: int)
signal gt3_wing_preview_changed(enabled: bool)
signal underglow_preview_changed(caliper_color: Color)
signal weather_preview_changed(weather_idx: int)
signal tuning_changed(lvl_engine: int, lvl_nitro: int, lvl_grip: int)
signal engineering_setup_changed(gears: float, susp: float, aero: float)
signal audio_volumes_changed(eng_pct: float, mus_pct: float)
signal steering_settings_changed(sens: float, assist_on: bool)
signal next_cup_round_requested()
signal online_host_requested()
signal online_join_requested(ip_addr: String)
signal pause_resume_requested()
signal photo_mode_requested()
signal photo_filter_changed(filter_idx: int)
signal photo_capture_requested()
signal replay_tv_requested()
signal showroom_rev_requested()
signal restart_requested()
signal touch_input_changed(left: bool, right: bool, gas: bool, brake: bool, nitro: bool, drift: bool, steer_analog: float, auto_gas: bool)
signal touch_cam_requested()
signal touch_reset_requested()
signal touch_pause_requested()

const CAR_SPECS: Array = [
	["APEX GT3",       "Concept GT3 · Equilibrado",   86, 84, 85],
	["VALKYRIE V12",  "V12 Biturbo · Hypercar",  99, 90, 78],
	["STRADALE 458 RS", "Track & Drift · V8 RS", 88, 96, 98],
]

const PAINT_OPTIONS: Array = [
	["TITANIO",    Color(0.58, 0.62, 0.68)],
	["OBSIDIANA",  Color(0.10, 0.11, 0.13)],
	["ROSSO GT",   Color(0.68, 0.07, 0.09)],
	["AZUL ACERO", Color(0.10, 0.24, 0.38)],
	["VERDE BRG",  Color(0.07, 0.24, 0.19)],
]

const CALIPER_OPTIONS: Array = [
	["ROJO",    Color(0.84, 0.10, 0.10)],
	["ORO",     Color(0.82, 0.64, 0.14)],
	["PLATA",   Color(0.76, 0.78, 0.82)],
	["AZUL",    Color(0.14, 0.56, 0.88)],
	["AMBAR",   Color(0.88, 0.42, 0.08)],
]

const RECORDS_PATH: String = "user://apex_gp_records.json"
const TUNING_PATH: String = "user://apex_tuning.json"
const ACH_PATH: String = "user://apex_achievements.json"
const CONTROLS_PATH: String = "user://apex_controls.json"

const TROPHY_CATALOG: Array = [
	["LAUNCH",    "SALIDA PERFECTA",        "Acelera [W] justo al apagarse el semáforo ¡YA!"],
	["REWIND",    "VIAJERO DEL TIEMPO",     "Usa Flashback Rewind [B] durante una carrera"],
	["COMBO5",    "MAESTRO COMBO x5",       "Encadena 5 bonos seguidos (adelanto, radar o casi choque)"],
	["MACH360",   "VELOCIDAD +360 KM/H",    "Supera los 360 km/h activando Nitro [INTRO]"],
	["DRIFTGOLD", "REY DEL DRIFT (ORO)",    "Alcanza $4,000 en el modo Desafío Drift"],
	["HEAT3",     "SUPERVIVIENTE HEAT 3",   "Llega a Nivel Heat 3 en persecución policial"],
	["WINNER",    "CAMPEÓN DE OLIMPIADA",   "Cruza la meta en 1° Lugar oficial"],
	["RAINWIN",   "VICTORIA BAJO LA LLUVIA","Gana en 1° Lugar bajo clima de Tormenta Urbana"],
]

var selected_mode: int = 0 # 0=GP, 1=RELOJ, 2=DRIFT, 3=FUGA, 4=JEFE, 5=COPA, 6=2P, 7=RETO 45S
var selected_challenge: int = 0 # 0=RADAR 340 KM/H, 1=DRIFT 45S, 2=VUELTA LIMPIA GP
var setup_gears: float = 0.5
var setup_susp: float = 0.5
var setup_aero: float = 0.5
const SETUP_PATH: String = "user://setup_f1.json"
var _chal_row: HBoxContainer = null
var _chal_btns: Array[Button] = []
var _turn_alert_panel: PanelContainer = null
var _turn_alert_sb: StyleBoxFlat = null
var _turn_alert_lbl: Label = null
var bank_cash: int = 1200
var lvl_engine: int = 0
var lvl_nitro: int = 0
var lvl_grip: int = 0
var _bank_lbl: Label = null
var _ach_lbl: Label = null
var _tune_btns: Array[Button] = []
var _fia_panel: Control = null
var _mirror_panel: PanelContainer = null
var _mirror_vp: SubViewport = null
var _mirror_accum: float = 0.0
var mirror_cam: Camera3D = null
var _flash_rect: ColorRect = null
var _flash_alpha: float = 0.0
var _fade_rect: ColorRect = null
var _help_panel: PanelContainer = null
var _about_panel: PanelContainer = null
var _trophy_panel: PanelContainer = null
var _trophy_list_lbl: Label = null
var _tower_panel: PanelContainer = null
var _tower_lbl: Label = null
var _prof_panel: PanelContainer = null
var _prof_lbl: Label = null
var _replay_banner: PanelContainer = null
var _replay_banner_lbl: Label = null
var _sector_lbls: Array[Label] = []
var _accel_bench_lbl: Label = null
var _next_cup_btn: Button = null
var _online_ip_edit: LineEdit = null
var _online_status_lbl: Label = null
var _vol_eng: float = 0.85
var _vol_mus: float = 0.75
var steer_sensitivity: float = 1.0
var stability_assist: bool = true
var _sens_lbl: Label = null
var _unlocked_ach: Dictionary = {}
const SESSION_PATH: String = "user://apex_gp_session.json"

var selected_car: int = 0
var selected_track: int = 0
var selected_paint: Color = Color(0.58, 0.62, 0.68)
var selected_underglow: Color = Color(0.84, 0.10, 0.10)
var selected_weather: int = 0
var selected_difficulty: int = 1
var selected_laps: int = 3
var driver_name: String = "PILOTO-01"

var _login_panel: PanelContainer = null
var _login_user_input: LineEdit = null
var _login_pass_input: LineEdit = null
var _login_remember: CheckBox = null
var _login_err_lbl: Label = null
var _profile_hdr_lbl: Label = null
var _start_cta_btn: Button = null

var _garage_panel: PanelContainer = null
var _hud_root: Control = null
var _pause_panel: PanelContainer = null
var _countdown_panel: PanelContainer = null
var _countdown_lbl: Label = null
var _countdown_sub_lbl: Label = null
var _countdown_lights: Array[Panel] = []
var _finish_panel: PanelContainer = null
var _finish_title_lbl: Label = null
var _finish_stats_lbl: Label = null
var _photo_banner: PanelContainer = null
var _photo_filter_btn: Button = null
var _photo_filter_idx: int = 0
var _last_finish_data: Dictionary = {}
var _event_toast: PanelContainer = null
var _event_toast_sb: StyleBoxFlat = null
var _event_toast_kicker: Label = null
var _event_toast_lbl: Label = null
var _event_toast_timer: float = 0.0
var _pursuit_panel: PanelContainer = null
var _pursuit_lbl: Label = null
var _pursuit_bar: ProgressBar = null
var _pursuit_border_sb: StyleBoxFlat = null
var _wrong_way_panel: PanelContainer = null
var _wrong_way_lbl: Label = null

var _car_stats_lbl: Label = null
var _stat_spd_bar: ProgressBar = null
var _stat_acc_bar: ProgressBar = null
var _stat_drf_bar: ProgressBar = null
var _pos_lbl: Label = null
var _lap_lbl: Label = null
var _time_lbl: Label = null
var _best_lap_lbl: Label = null
var _drift_score_lbl: Label = null
var _fps_lbl: Label = null
var _tacho: Control = null
var _drift_lbl: Label = null
var _nitro_bar: ProgressBar = null
var _nitro_status_lbl: Label = null
var _sb_bar: ProgressBar = null
var _hp_bar: ProgressBar = null
var _hp_lbl: Label = null
var _hp_fill: StyleBoxFlat = null
var _tab_btns: Array[Button] = []
var _tab_pages: Array[Control] = []
var _car_btns: Array[Button] = []
var _trk_btns: Array[Button] = []
var _mode_btns: Array[Button] = []
var _weather_btns: Array[Button] = []
var _diff_btns: Array[Button] = []
var _lap_btns: Array[Button] = []
var _finish_btns: Array[Button] = []
var _wing_btn: Button = null
var selected_finish: int = 0
var selected_wing: bool = false
var _tech_panel: PanelContainer = null
var _tech_f_lbl: Label = null
var _tech_x_lbl: Label = null
var _sp_risk_lbl: Label = null
var _mode_desc_lbl: Label = null
var _minimap: Control = null
var _lb_label: Label = null
var _speed_overlay: Control = null
var _post_rect: ColorRect = null
var _post_mat: ShaderMaterial = null
var _rain_lens_amt: float = 0.0
var _speed_intensity: float = 0.0
var _nitro_fx: float = 0.0
var _aaa_theme: Theme = null

func _ready() -> void:
	layer = 10
	_aaa_theme = AAAType.build_aaa_theme()
	_build_cinematic_post_fx()
	_build_speed_lines_overlay()
	_build_login_screen()
	_build_garage_login()
	_build_racing_hud()
	_build_countdown_and_finish()
	_build_pause_menu()
	_hud_root.visible = false
	_garage_panel.visible = false
	_login_panel.visible = true
	_load_saved_session()
	var vp := get_viewport()
	if vp:
		vp.size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()

func _process(delta: float) -> void:
	if _event_toast_timer > 0.0:
		_event_toast_timer -= delta
		if _event_toast_timer <= 0.0 and _event_toast:
			_event_toast.visible = false
		elif _event_toast and _event_toast_timer < 0.5:
			_event_toast.modulate.a = clampf(_event_toast_timer * 2.0, 0.0, 1.0)
	if _flash_alpha > 0.0 and _flash_rect:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 3.8)
		_flash_rect.color.a = _flash_alpha
		_flash_rect.visible = _flash_alpha > 0.01
	# Throttle Rear-View Mirror SubViewport to 15 FPS only while HUD & mirror are visible (saves ~50% GPU/CPU!)
	if _mirror_vp and _hud_root and _hud_root.visible and _mirror_panel and _mirror_panel.visible:
		_mirror_accum += delta
		if _mirror_accum >= 0.066:
			_mirror_accum = 0.0
			_mirror_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _build_cinematic_post_fx() -> void:
	# On-demand post-FX overlay: HIDDEN during normal dry driving (0% GPU cost & 100% native sharpness!),
	# automatically enabled ONLY during Storm (raindrops on lens) or Photo Mode Cinema Filters!
	_post_rect = ColorRect.new()
	_post_rect.anchor_left = 0.0; _post_rect.anchor_right = 1.0
	_post_rect.anchor_top = 0.0; _post_rect.anchor_bottom = 1.0
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = PostShader
	_post_rect.material = _post_mat
	_post_rect.visible = false
	add_child(_post_rect)

func _make_card_style(accent_col: Color, bg_alpha: float = 0.88) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.050, 0.062, bg_alpha)
	sb.border_width_left = 3
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = accent_col
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 0 if OS.has_feature("web") else 14
	return sb

func _make_pro_button_style(bg_col: Color, border_col: Color, bottom_accent: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = bottom_accent
	sb.border_color = border_col
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	return sb

func _make_broadcast_pill(accent_col: Color, alpha: float = 0.86) -> StyleBoxFlat:
	# Sleek GP / Motorsport Pro Broadcast HUD Pill: matte obsidian glass + crisp 3px left accent stripe!
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.07, alpha)
	sb.border_width_left = 3
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.22, 0.26, 0.32, 0.55)
	sb.border_color = accent_col
	sb.corner_radius_top_left = 2; sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2; sb.corner_radius_bottom_right = 2
	sb.content_margin_left = 14; sb.content_margin_right = 14
	sb.content_margin_top = 6; sb.content_margin_bottom = 6
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 8
	return sb

func _style_subtle_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.09, 0.10, 0.13, 0.92), Color(0.26, 0.29, 0.35, 0.70)))
	btn.add_theme_stylebox_override("hover", _make_pro_button_style(Color(0.14, 0.16, 0.21, 0.96), Color(0.86, 0.14, 0.16, 0.95), 2))
	btn.add_theme_stylebox_override("pressed", _make_pro_button_style(Color(0.18, 0.10, 0.12, 1.0), Color(0.95, 0.20, 0.20, 1.0), 2))
	btn.add_theme_color_override("font_color", Color(0.78, 0.82, 0.88))

func _highlight_group(btns: Array[Button], active_idx: int) -> void:
	for i in range(btns.size()):
		var b: Button = btns[i]
		if not b:
			continue
		if i == active_idx:
			b.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.56, 0.08, 0.10, 0.98), Color(0.98, 0.24, 0.24, 1.0), 3))
			b.add_theme_stylebox_override("hover", _make_pro_button_style(Color(0.68, 0.11, 0.13, 1.0), Color(1.0, 0.34, 0.34, 1.0), 3))
			b.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
		else:
			_style_subtle_button(b)

func _select_garage_tab(tab_idx: int) -> void:
	for i in range(_tab_pages.size()):
		_tab_pages[i].visible = (i == tab_idx)
	_highlight_group(_tab_btns, tab_idx)

func _build_speed_lines_overlay() -> void:
	_speed_overlay = Control.new()
	_speed_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speed_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_overlay.draw.connect(_draw_speed_lines)
	add_child(_speed_overlay)

func _draw_speed_lines() -> void:
	# Desactivado para mantener máxima nitidez a alta velocidad y ahorrar redibujado 2D
	return
	var sz: Vector2 = _speed_overlay.size
	var center: Vector2 = sz * 0.5
	var max_r: float = center.length()
	var count: int = 24
	var t: float = float(Time.get_ticks_msec()) * 0.012
	for i in range(count):
		var ang: float = (float(i) / float(count)) * TAU + sin(t + float(i)) * 0.02
		var inner_r: float = max_r * lerpf(0.78, 0.58, _speed_intensity) + fmod(t * 45.0 + float(i) * 37.0, 90.0)
		var outer_r: float = max_r * 1.05
		var p1: Vector2 = center + Vector2(cos(ang), sin(ang)) * inner_r
		var p2: Vector2 = center + Vector2(cos(ang), sin(ang)) * outer_r
		_speed_overlay.draw_line(p1, p2, Color(0.90, 0.94, 0.98, _speed_intensity * 0.26), 1.6, true)

# ============================================================
# 1. PROFESSIONAL MOTORSPORT SIGN-IN SCREEN
# ============================================================
func _build_login_screen() -> void:
	_login_panel = PanelContainer.new()
	_login_panel.anchor_left = 0.01
	_login_panel.anchor_right = 0.72
	_login_panel.anchor_top = 0.01
	_login_panel.anchor_bottom = 0.99
	_login_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.86, 0.12, 0.14, 0.95), 0.90))
	_login_panel.theme = _aaa_theme
	add_child(_login_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	_login_panel.add_child(vbox)

	var srv := Label.new()
	srv.text = "APEX MOTORSPORT NETWORK  ·  TEMPORADA 2026"
	srv.add_theme_font_size_override("font_size", 10)
	srv.add_theme_color_override("font_color", Color(0.62, 0.66, 0.72))
	vbox.add_child(srv)

	var brand := Label.new()
	brand.text = "APEX VELOCITY"
	brand.add_theme_font_override("font", AAAType.get_title_font())
	brand.add_theme_font_size_override("font_size", 40)
	brand.add_theme_color_override("font_color", Color(0.97, 0.98, 0.99))
	vbox.add_child(brand)

	var subtitle := Label.new()
	subtitle.text = "ACCESO DE PILOTO  /  INICIO DE SESIÓN"
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color(0.88, 0.16, 0.18))
	vbox.add_child(subtitle)

	vbox.add_child(HSeparator.new())

	var u_lbl := Label.new()
	u_lbl.text = "IDENTIFICADOR DE PILOTO"
	u_lbl.add_theme_font_size_override("font_size", 11)
	u_lbl.add_theme_color_override("font_color", Color(0.72, 0.76, 0.82))
	vbox.add_child(u_lbl)

	var inp_sb := _make_pro_button_style(Color(0.08, 0.09, 0.12, 0.96), Color(0.32, 0.36, 0.44, 0.85), 2)
	inp_sb.content_margin_left = 12
	inp_sb.content_margin_right = 12

	_login_user_input = LineEdit.new()
	_login_user_input.placeholder_text = "Ej. VELOCITY_GT"
	_login_user_input.custom_minimum_size = Vector2(0, 42)
	_login_user_input.add_theme_font_size_override("font_size", 14)
	_login_user_input.add_theme_stylebox_override("normal", inp_sb)
	_login_user_input.text_submitted.connect(func(_t: String): _submit_login(false))
	vbox.add_child(_login_user_input)

	var p_lbl := Label.new()
	p_lbl.text = "CLAVE DE ACCESO"
	p_lbl.add_theme_font_size_override("font_size", 11)
	p_lbl.add_theme_color_override("font_color", Color(0.72, 0.76, 0.82))
	vbox.add_child(p_lbl)

	_login_pass_input = LineEdit.new()
	_login_pass_input.placeholder_text = "••••••••"
	_login_pass_input.secret = true
	_login_pass_input.custom_minimum_size = Vector2(0, 42)
	_login_pass_input.add_theme_font_size_override("font_size", 14)
	_login_pass_input.add_theme_stylebox_override("normal", inp_sb)
	_login_pass_input.text_submitted.connect(func(_t: String): _submit_login(false))
	vbox.add_child(_login_pass_input)

	_login_remember = CheckBox.new()
	_login_remember.text = "Mantener sesión iniciada en este equipo"
	_login_remember.button_pressed = true
	_login_remember.add_theme_font_size_override("font_size", 12)
	_login_remember.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86))
	vbox.add_child(_login_remember)

	_login_err_lbl = Label.new()
	_login_err_lbl.text = ""
	_login_err_lbl.add_theme_font_size_override("font_size", 12)
	_login_err_lbl.add_theme_color_override("font_color", Color(0.95, 0.28, 0.26))
	vbox.add_child(_login_err_lbl)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(sp)

	var login_btn := Button.new()
	login_btn.text = "INICIAR SESIÓN"
	login_btn.custom_minimum_size = Vector2(0, 48)
	login_btn.add_theme_font_size_override("font_size", 15)
	login_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.84, 0.12, 0.14, 1.0), Color(0.96, 0.26, 0.26, 1.0)))
	login_btn.add_theme_stylebox_override("hover", _make_pro_button_style(Color(0.95, 0.18, 0.18, 1.0), Color(1.0, 0.40, 0.40, 1.0)))
	login_btn.pressed.connect(func(): _submit_login(false))
	vbox.add_child(login_btn)

	var guest_btn := Button.new()
	guest_btn.text = "ACCESO RÁPIDO (INVITADO)"
	guest_btn.custom_minimum_size = Vector2(0, 78)
	guest_btn.add_theme_font_size_override("font_size", 26)
	_style_subtle_button(guest_btn)
	guest_btn.pressed.connect(func(): _submit_login(true))
	vbox.add_child(guest_btn)

	# Escalar toda la pantalla de inicio de sesión al mismo tamaño gigante y legible que el Garaje
	_enlarge_garage_ui(_login_panel, brand)
	login_btn.custom_minimum_size.y = 88.0
	login_btn.add_theme_font_size_override("font_size", 30)
	_login_user_input.custom_minimum_size.y = 74.0
	_login_user_input.add_theme_font_size_override("font_size", 26)
	_login_pass_input.custom_minimum_size.y = 74.0
	_login_pass_input.add_theme_font_size_override("font_size", 26)

func _submit_login(as_guest: bool) -> void:
	if as_guest:
		driver_name = "INVITADO"
	else:
		var raw: String = _login_user_input.text.strip_edges().to_upper()
		if raw.is_empty():
			_login_err_lbl.text = "Ingresa un nombre de piloto o utiliza Acceso Rápido."
			return
		driver_name = raw
		if _login_remember and _login_remember.button_pressed:
			_save_session(driver_name)

	_login_err_lbl.text = ""
	_refresh_driver_license_header()
	_login_panel.visible = false
	_garage_panel.visible = true

func _load_saved_session() -> void:
	if not FileAccess.file_exists(SESSION_PATH):
		return
	var f := FileAccess.open(SESSION_PATH, FileAccess.READ)
	if not f:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary and _login_user_input:
		var saved_u: String = str((parsed as Dictionary).get("user", ""))
		if not saved_u.is_empty():
			_login_user_input.text = saved_u
			driver_name = saved_u

func _save_session(u_name: String) -> void:
	var f := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"user": u_name}))
		f.close()

# ============================================================
# 2. LUXURY MOTORSPORT GARAGE LOBBY
# ============================================================
func _build_garage_login() -> void:
	_garage_panel = PanelContainer.new()
	_garage_panel.anchor_left = 0.02
	_garage_panel.anchor_right = 0.58
	_garage_panel.anchor_top = 0.02
	_garage_panel.anchor_bottom = 0.98
	_garage_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.86, 0.12, 0.14, 0.92), 0.89))
	_garage_panel.theme = _aaa_theme
	add_child(_garage_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_garage_panel.add_child(vbox)

	# Session Profile Bar
	var prof_row := HBoxContainer.new()
	prof_row.add_theme_constant_override("separation", 8)
	vbox.add_child(prof_row)

	_profile_hdr_lbl = Label.new()
	_profile_hdr_lbl.text = "PILOTO: PILOTO-01  ·  LICENCIA S+"
	_profile_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_hdr_lbl.add_theme_font_size_override("font_size", 11)
	_profile_hdr_lbl.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86))
	prof_row.add_child(_profile_hdr_lbl)

	var logout_btn := Button.new()
	logout_btn.text = "SALIR"
	logout_btn.custom_minimum_size = Vector2(68, 24)
	logout_btn.add_theme_font_size_override("font_size", 10)
	_style_subtle_button(logout_btn)
	logout_btn.pressed.connect(func():
		_garage_panel.visible = false
		_login_panel.visible = true
	)
	prof_row.add_child(logout_btn)

	var title := Label.new()
	title.text = "GARAJE · CONFIGURA TU COCHE"
	title.add_theme_font_override("font", AAAType.get_title_font())
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	vbox.add_child(title)

	var guide_lbl := Label.new()
	guide_lbl.text = "1. Elige tu coche y color  ·  2. Elige pista y modo  ·  3. Pulsa INICIAR CARRERA"
	guide_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide_lbl.add_theme_font_size_override("font_size", 18)
	guide_lbl.add_theme_color_override("font_color", Color(0.56, 0.84, 1.0, 0.95))
	vbox.add_child(guide_lbl)

	vbox.add_child(HSeparator.new())

	# 3-Tab Professional Garage Navigation (Extra Large & Crystal Clear!)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 12)
	vbox.add_child(tab_row)
	_tab_btns.clear()
	_tab_pages.clear()
	var tab_titles: Array[String] = ["1. MI COCHE", "2. PISTA Y MODO", "3. MULTIJUGADOR"]
	for tbi in range(3):
		var tb := Button.new()
		tb.text = tab_titles[tbi]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 58)
		tb.add_theme_font_override("font", AAAType.get_bold_font())
		tb.add_theme_font_size_override("font_size", 18)
		_style_subtle_button(tb)
		var tbi_copy: int = tbi
		tb.pressed.connect(func(): _select_garage_tab(tbi_copy))
		tab_row.add_child(tb)
		_tab_btns.append(tb)

	# Scrollable Tab Body (keeps INICIAR CARRERA button permanently pinned at bottom!)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var scroll_host := VBoxContainer.new()
	scroll_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_host.add_theme_constant_override("separation", 16)
	scroll.add_child(scroll_host)

	# ==================== TAB 0: VEHÍCULO & TUNING ====================
	var page_veh := VBoxContainer.new()
	page_veh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_veh.add_theme_constant_override("separation", 15)
	scroll_host.add_child(page_veh)
	_tab_pages.append(page_veh)

	var car_hdr_row := HBoxContainer.new()
	car_hdr_row.add_theme_constant_override("separation", 12)
	page_veh.add_child(car_hdr_row)

	var car_lbl := Label.new()
	car_lbl.text = "ELIGE TU SUPERDEPORTIVO"
	car_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	car_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	car_lbl.add_theme_font_size_override("font_size", 20)
	car_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	car_hdr_row.add_child(car_lbl)

	var rev_btn := Button.new()
	rev_btn.text = "PROBAR MOTOR"
	rev_btn.custom_minimum_size = Vector2(176, 44)
	rev_btn.add_theme_font_override("font", AAAType.get_bold_font())
	rev_btn.add_theme_font_size_override("font_size", 15)
	_style_subtle_button(rev_btn)
	rev_btn.pressed.connect(func(): emit_signal("showroom_rev_requested"))
	car_hdr_row.add_child(rev_btn)

	var car_row := HBoxContainer.new()
	car_row.add_theme_constant_override("separation", 12)
	page_veh.add_child(car_row)
	_car_btns.clear()
	for ci in range(CAR_SPECS.size()):
		var cbtn := Button.new()
		cbtn.text = str(CAR_SPECS[ci][0])
		cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cbtn.custom_minimum_size = Vector2(0, 58)
		cbtn.add_theme_font_override("font", AAAType.get_bold_font())
		cbtn.add_theme_font_size_override("font_size", 18)
		_style_subtle_button(cbtn)
		var idx_c: int = ci
		cbtn.pressed.connect(func():
			selected_car = idx_c
			_highlight_group(_car_btns, idx_c)
			_update_car_stats_label()
			emit_signal("car_preview_changed", idx_c)
		)
		car_row.add_child(cbtn)
		_car_btns.append(cbtn)

	_car_stats_lbl = Label.new()
	_car_stats_lbl.add_theme_font_size_override("font_size", 18)
	_car_stats_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	page_veh.add_child(_car_stats_lbl)

	var stat_grid := GridContainer.new()
	stat_grid.columns = 2
	stat_grid.add_theme_constant_override("h_separation", 14)
	stat_grid.add_theme_constant_override("v_separation", 10)
	page_veh.add_child(stat_grid)
	_stat_spd_bar = _add_stat_row(stat_grid, "VELOCIDAD", Color(0.92, 0.94, 0.96))
	_stat_acc_bar = _add_stat_row(stat_grid, "ACELERACIÓN", Color(0.92, 0.22, 0.24))
	_stat_drf_bar = _add_stat_row(stat_grid, "MANEJO", Color(0.32, 0.84, 1.0))
	_update_car_stats_label()

	var paint_lbl := Label.new()
	paint_lbl.text = "COLOR DE PINTURA"
	paint_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	paint_lbl.add_theme_font_size_override("font_size", 20)
	paint_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	page_veh.add_child(paint_lbl)

	var paint_row := HBoxContainer.new()
	paint_row.add_theme_constant_override("separation", 10)
	page_veh.add_child(paint_row)
	for opt in PAINT_OPTIONS:
		var p_name: String = opt[0]
		var p_col: Color = opt[1]
		var btn := Button.new()
		btn.text = p_name
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 54)
		btn.add_theme_font_override("font", AAAType.get_bold_font())
		btn.add_theme_font_size_override("font_size", 16)
		btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.08, 0.09, 0.12, 0.95), p_col.lightened(0.20), 3))
		btn.add_theme_stylebox_override("hover", _make_pro_button_style(Color(0.14, 0.16, 0.20, 0.98), p_col.lightened(0.35), 3))
		btn.pressed.connect(func():
			selected_paint = p_col
			emit_signal("paint_preview_changed", p_col)
		)
		paint_row.add_child(btn)

	# Special Luxury Finishes (Clearcoat / Mirror Chrome / Chameleon / Matte Carbon) + Mountable GT3 Wing!
	var fin_lbl := Label.new()
	fin_lbl.text = "ACABADO Y ALERÓN GT3"
	fin_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	fin_lbl.add_theme_font_size_override("font_size", 20)
	fin_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	page_veh.add_child(fin_lbl)

	var fin_row := HBoxContainer.new()
	fin_row.add_theme_constant_override("separation", 10)
	page_veh.add_child(fin_row)
	_finish_btns.clear()
	var fin_names: Array[String] = ["ESTÁNDAR", "CROMO", "CAMALEÓN", "CARBONO"]
	for fi in range(4):
		var fbtn := Button.new()
		fbtn.text = fin_names[fi]
		fbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fbtn.custom_minimum_size = Vector2(0, 54)
		fbtn.add_theme_font_override("font", AAAType.get_bold_font())
		fbtn.add_theme_font_size_override("font_size", 16)
		_style_subtle_button(fbtn)
		var fi_copy: int = fi
		fbtn.pressed.connect(func():
			selected_finish = fi_copy
			_highlight_group(_finish_btns, fi_copy)
			emit_signal("paint_finish_preview_changed", fi_copy)
		)
		fin_row.add_child(fbtn)
		_finish_btns.append(fbtn)

	_wing_btn = Button.new()
	_wing_btn.text = "ALERÓN TRASERO GT3: DESACTIVADO"
	_wing_btn.custom_minimum_size = Vector2(0, 54)
	_wing_btn.add_theme_font_override("font", AAAType.get_bold_font())
	_wing_btn.add_theme_font_size_override("font_size", 16)
	_style_subtle_button(_wing_btn)
	_wing_btn.pressed.connect(func():
		selected_wing = not selected_wing
		_wing_btn.text = "ALERÓN TRASERO GT3: MONTADO" if selected_wing else "ALERÓN TRASERO GT3: DESACTIVADO"
		if selected_wing:
			_wing_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.56, 0.08, 0.10, 0.98), Color(0.98, 0.24, 0.24, 1.0), 3))
		else:
			_style_subtle_button(_wing_btn)
		emit_signal("gt3_wing_preview_changed", selected_wing)
	)
	page_veh.add_child(_wing_btn)

	var ug_lbl := Label.new()
	ug_lbl.text = "PINZAS DE FRENO Y NEÓN"
	ug_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	ug_lbl.add_theme_font_size_override("font_size", 20)
	ug_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	page_veh.add_child(ug_lbl)

	var ug_row := HBoxContainer.new()
	ug_row.add_theme_constant_override("separation", 6)
	page_veh.add_child(ug_row)
	for uopt in CALIPER_OPTIONS:
		var u_name: String = uopt[0]
		var u_col: Color = uopt[1]
		var ubtn := Button.new()
		ubtn.text = u_name
		ubtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ubtn.custom_minimum_size = Vector2(0, 28)
		ubtn.add_theme_font_size_override("font_size", 10)
		ubtn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.08, 0.09, 0.12, 0.95), u_col, 3))
		ubtn.pressed.connect(func():
			selected_underglow = u_col
			emit_signal("underglow_preview_changed", u_col)
		)
		ug_row.add_child(ubtn)

	page_veh.add_child(HSeparator.new())

	# Persistent Garage Tuning Shop ($ Upgrades saved to disk!)
	_load_tuning()
	_bank_lbl = Label.new()
	_bank_lbl.text = "TUNING DE RENDIMIENTO  ·  SALDO: $%d" % bank_cash
	_bank_lbl.add_theme_font_size_override("font_size", 10)
	_bank_lbl.add_theme_color_override("font_color", Color(0.95, 0.80, 0.24))
	page_veh.add_child(_bank_lbl)

	var tune_row := HBoxContainer.new()
	tune_row.add_theme_constant_override("separation", 6)
	page_veh.add_child(tune_row)
	_tune_btns.clear()
	for ti in range(3):
		var tb := Button.new()
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 32)
		_style_subtle_button(tb)
		var t_copy: int = ti
		tb.pressed.connect(func(): _buy_tuning(t_copy))
		tune_row.add_child(tb)
		_tune_btns.append(tb)
	_refresh_tuning_ui()

	# Engineering GP / GT3 Vehicle Setup (Gears / Suspension / Downforce)
	_load_eng_setup()
	var eng_hdr := Label.new()
	eng_hdr.text = "SETUP DE INGENIERÍA (GP / GT3)"
	eng_hdr.add_theme_font_size_override("font_size", 10)
	eng_hdr.add_theme_color_override("font_color", Color(0.32, 0.90, 1.0))
	page_veh.add_child(eng_hdr)

	var setup_defs: Array = [
		["CAJA DE CAMBIOS (ACEL <-> PUNTA)", setup_gears, 0],
		["SUSPENSIÓN (DRIFT <-> CIRCUITO)", setup_susp, 1],
		["CARGA AERO (RECTA <-> CURVA)", setup_aero, 2],
	]
	for sd in setup_defs:
		var s_row := HBoxContainer.new()
		s_row.add_theme_constant_override("separation", 6)
		page_veh.add_child(s_row)
		var s_lbl := Label.new()
		s_lbl.text = str(sd[0])
		s_lbl.custom_minimum_size = Vector2(205, 0)
		s_lbl.add_theme_font_size_override("font_size", 9)
		s_lbl.add_theme_color_override("font_color", Color(0.74, 0.78, 0.84))
		s_row.add_child(s_lbl)
		var sl := HSlider.new()
		sl.min_value = 0.0; sl.max_value = 1.0; sl.step = 0.05; sl.value = float(sd[1])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var s_idx: int = int(sd[2])
		sl.value_changed.connect(func(v: float):
			if s_idx == 0: setup_gears = v
			elif s_idx == 1: setup_susp = v
			else: setup_aero = v
			_save_eng_setup()
			emit_signal("engineering_setup_changed", setup_gears, setup_susp, setup_aero)
		)
		s_row.add_child(sl)

	# ==================== TAB 1: CARRERA & CIRCUITO ====================
	var page_race := VBoxContainer.new()
	page_race.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_race.add_theme_constant_override("separation", 8)
	scroll_host.add_child(page_race)
	_tab_pages.append(page_race)

	var trk_lbl := Label.new()
	trk_lbl.text = "CIRCUITO URBANO (CALLES FAMOSAS)"
	trk_lbl.add_theme_font_size_override("font_size", 10)
	trk_lbl.add_theme_color_override("font_color", Color(0.60, 0.64, 0.70))
	page_race.add_child(trk_lbl)

	var trk_row := HBoxContainer.new()
	trk_row.add_theme_constant_override("separation", 6)
	page_race.add_child(trk_row)
	_trk_btns.clear()
	var trk_names: Array[String] = ["COSTA DORADA · AVENIDA", "NEO DISTRITO · AUTOPISTA", "RIVIERA · CIRCUITO GP"]
	for ti in range(3):
		var tbtn := Button.new()
		tbtn.text = trk_names[ti]
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(0, 32)
		_style_subtle_button(tbtn)
		var ti_copy: int = ti
		tbtn.pressed.connect(func():
			selected_track = ti_copy
			_highlight_group(_trk_btns, ti_copy)
			emit_signal("track_preview_changed", ti_copy)
		)
		trk_row.add_child(tbtn)
		_trk_btns.append(tbtn)
	_refresh_track_medals_ui()

	var mode_lbl := Label.new()
	mode_lbl.text = "MODO DE COMPETICIÓN (8 DISCIPLINAS)"
	mode_lbl.add_theme_font_size_override("font_size", 10)
	mode_lbl.add_theme_color_override("font_color", Color(0.60, 0.64, 0.70))
	page_race.add_child(mode_lbl)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 2)
	page_race.add_child(mode_row)
	_mode_btns.clear()
	var mode_names: Array[String] = ["GP", "RELOJ", "DRIFT", "FUGA", "JEFE", "COPA", "2P", "RETO"]
	for mi in range(8):
		var m_btn := Button.new()
		m_btn.text = mode_names[mi]
		m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_btn.custom_minimum_size = Vector2(0, 30)
		m_btn.add_theme_font_size_override("font_size", 9)
		_style_subtle_button(m_btn)
		var mi_copy: int = mi
		m_btn.pressed.connect(func():
			selected_mode = mi_copy
			_highlight_group(_mode_btns, mi_copy)
			if _chal_row: _chal_row.visible = (selected_mode == 7)
			_refresh_start_cta()
		)
		mode_row.add_child(m_btn)
		_mode_btns.append(m_btn)

	_chal_row = HBoxContainer.new()
	_chal_row.add_theme_constant_override("separation", 4)
	_chal_row.visible = false
	page_race.add_child(_chal_row)
	_chal_btns.clear()
	var chal_names: Array[String] = ["RADAR 340 (45S)", "DRIFT PRO (45S)", "VUELTA LIMPIA GP"]
	for ci in range(3):
		var cb := Button.new()
		cb.text = chal_names[ci]
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(0, 26)
		cb.add_theme_font_size_override("font_size", 9)
		_style_subtle_button(cb)
		var ci_copy: int = ci
		cb.pressed.connect(func():
			selected_challenge = ci_copy
			_highlight_group(_chal_btns, ci_copy)
			_refresh_start_cta()
		)
		_chal_row.add_child(cb)
		_chal_btns.append(cb)
	_highlight_group(_chal_btns, selected_challenge)

	_mode_desc_lbl = Label.new()
	_mode_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_desc_lbl.add_theme_font_size_override("font_size", 10)
	_mode_desc_lbl.add_theme_color_override("font_color", Color(0.34, 0.90, 1.0))
	page_race.add_child(_mode_desc_lbl)

	var w_lbl := Label.new()
	w_lbl.text = "CLIMA Y AMBIENTACIÓN"
	w_lbl.add_theme_font_size_override("font_size", 10)
	w_lbl.add_theme_color_override("font_color", Color(0.60, 0.64, 0.70))
	page_race.add_child(w_lbl)

	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 4)
	page_race.add_child(w_row)
	_weather_btns.clear()
	var w_names: Array[String] = ["CREPÚSCULO", "OCASO", "DÍA", "LLUVIA", "DINÁMICO"]
	for wi in range(5):
		var w_btn := Button.new()
		w_btn.text = w_names[wi]
		w_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		w_btn.custom_minimum_size = Vector2(0, 30)
		w_btn.add_theme_font_size_override("font_size", 9)
		_style_subtle_button(w_btn)
		var idx_copy: int = wi
		w_btn.pressed.connect(func():
			selected_weather = idx_copy
			_highlight_group(_weather_btns, idx_copy)
			emit_signal("weather_preview_changed", idx_copy)
		)
		w_row.add_child(w_btn)
		_weather_btns.append(w_btn)

	var dl_lbl := Label.new()
	dl_lbl.text = "DIFICULTAD IA Y NÚMERO DE VUELTAS"
	dl_lbl.add_theme_font_size_override("font_size", 10)
	dl_lbl.add_theme_color_override("font_color", Color(0.60, 0.64, 0.70))
	page_race.add_child(dl_lbl)

	var cfg_row := HBoxContainer.new()
	cfg_row.add_theme_constant_override("separation", 6)
	page_race.add_child(cfg_row)
	_diff_btns.clear()
	var diff_names: Array[String] = ["FÁCIL", "NORMAL", "PRO"]
	for di in range(3):
		var d_btn := Button.new()
		d_btn.text = diff_names[di]
		d_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_btn.custom_minimum_size = Vector2(0, 30)
		_style_subtle_button(d_btn)
		var di_copy: int = di
		d_btn.pressed.connect(func():
			selected_difficulty = di_copy
			_highlight_group(_diff_btns, di_copy)
			_refresh_start_cta()
		)
		cfg_row.add_child(d_btn)
		_diff_btns.append(d_btn)

	_lap_btns.clear()
	var lap_vals: Array[int] = [2, 3, 5]
	for li in range(lap_vals.size()):
		var lv: int = lap_vals[li]
		var l_btn := Button.new()
		l_btn.text = "%dV" % lv
		l_btn.custom_minimum_size = Vector2(44, 30)
		_style_subtle_button(l_btn)
		var lv_copy: int = lv
		var li_copy: int = li
		l_btn.pressed.connect(func():
			selected_laps = lv_copy
			_highlight_group(_lap_btns, li_copy)
			_refresh_start_cta()
		)
		cfg_row.add_child(l_btn)
		_lap_btns.append(l_btn)

	# ==================== TAB 2: ONLINE / INFO / PERFIL DEMO ====================
	var page_info := VBoxContainer.new()
	page_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_info.add_theme_constant_override("separation", 8)
	scroll_host.add_child(page_info)
	_tab_pages.append(page_info)

	var net_lbl := Label.new()
	net_lbl.text = "MULTIJUGADOR ONLINE LAN / INTERNET (INICIO SINCRONIZADO RPC)"
	net_lbl.add_theme_font_size_override("font_size", 10)
	net_lbl.add_theme_color_override("font_color", Color(0.60, 0.64, 0.70))
	page_info.add_child(net_lbl)

	var on_row := HBoxContainer.new()
	on_row.add_theme_constant_override("separation", 5)
	page_info.add_child(on_row)

	var host_btn := Button.new()
	host_btn.text = "CREAR SALA"
	host_btn.custom_minimum_size = Vector2(102, 30)
	_style_subtle_button(host_btn)
	host_btn.pressed.connect(func(): emit_signal("online_host_requested"))
	on_row.add_child(host_btn)

	_online_ip_edit = LineEdit.new()
	_online_ip_edit.text = "127.0.0.1"
	_online_ip_edit.placeholder_text = "IP del Servidor"
	_online_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_online_ip_edit.custom_minimum_size = Vector2(0, 30)
	on_row.add_child(_online_ip_edit)

	var join_btn := Button.new()
	join_btn.text = "UNIRSE"
	join_btn.custom_minimum_size = Vector2(72, 30)
	_style_subtle_button(join_btn)
	join_btn.pressed.connect(func(): emit_signal("online_join_requested", _online_ip_edit.text))
	on_row.add_child(join_btn)

	_online_status_lbl = Label.new()
	_online_status_lbl.text = "MODO RED: OFFLINE  ·  PUERTO 7777 LISTO PARA LAN / INTERNET"
	_online_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_online_status_lbl.add_theme_font_size_override("font_size", 10)
	_online_status_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.76))
	page_info.add_child(_online_status_lbl)

	page_info.add_child(HSeparator.new())

	_load_achievements()
	_ach_lbl = Label.new()
	_ach_lbl.text = "TROFEOS DE OLIMPIADA DESBLOQUEADOS: %d / 8" % _unlocked_ach.size()
	_ach_lbl.add_theme_font_size_override("font_size", 11)
	_ach_lbl.add_theme_color_override("font_color", Color(0.32, 0.90, 1.0))
	page_info.add_child(_ach_lbl)

	var info_btns := HBoxContainer.new()
	info_btns.add_theme_constant_override("separation", 6)
	page_info.add_child(info_btns)

	var trophy_btn := Button.new()
	trophy_btn.text = "VER TROFEOS"
	trophy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trophy_btn.custom_minimum_size = Vector2(0, 30)
	_style_subtle_button(trophy_btn)
	trophy_btn.pressed.connect(func():
		if _trophy_panel:
			_refresh_trophy_modal()
			_trophy_panel.visible = not _trophy_panel.visible
	)
	info_btns.add_child(trophy_btn)

	var about_btn := Button.new()
	about_btn.text = "FICHA TÉCNICA"
	about_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about_btn.custom_minimum_size = Vector2(0, 30)
	_style_subtle_button(about_btn)
	about_btn.pressed.connect(func():
		if _about_panel:
			_about_panel.visible = not _about_panel.visible
	)
	info_btns.add_child(about_btn)

	var reset_demo_btn := Button.new()
	reset_demo_btn.text = "REINICIAR DEMO"
	reset_demo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_demo_btn.custom_minimum_size = Vector2(0, 30)
	_style_subtle_button(reset_demo_btn)
	reset_demo_btn.pressed.connect(_reset_demo_profile)
	info_btns.add_child(reset_demo_btn)

	var ctrl_lbl := Label.new()
	ctrl_lbl.text = "W/S Acelerar · A/D Girar · INTRO Nitro · B Rebobinar · Q Cámara Lenta · C Cámara TV · GP Ayuda · F4 Telemetría GP"
	ctrl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctrl_lbl.add_theme_font_size_override("font_size", 10)
	ctrl_lbl.add_theme_color_override("font_color", Color(0.65, 0.70, 0.76))
	page_info.add_child(ctrl_lbl)

	_lb_label = Label.new()
	_lb_label.text = _format_records()
	_lb_label.add_theme_font_size_override("font_size", 11)
	_lb_label.add_theme_color_override("font_color", Color(0.86, 0.88, 0.92))
	page_info.add_child(_lb_label)

	# Pinned Bottom CTA Button (GIANT, unmistakable on PC & Mobile!)
	_start_cta_btn = Button.new()
	_start_cta_btn.text = "INICIAR GRAN PREMIO  ·  3V · NORMAL"
	_start_cta_btn.custom_minimum_size = Vector2(0, 92)
	_start_cta_btn.add_theme_font_override("font", AAAType.get_bold_font())
	_start_cta_btn.add_theme_font_size_override("font_size", 32)
	_start_cta_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.84, 0.12, 0.14, 1.0), Color(0.96, 0.28, 0.28, 1.0)))
	_start_cta_btn.add_theme_stylebox_override("hover", _make_pro_button_style(Color(0.96, 0.18, 0.18, 1.0), Color(1.0, 0.42, 0.42, 1.0)))
	_start_cta_btn.pressed.connect(func():
		_garage_panel.visible = false
		_hud_root.visible = true
		emit_signal("race_started", driver_name, selected_paint, selected_underglow, selected_weather, selected_car, selected_difficulty, selected_laps, selected_track)
	)
	vbox.add_child(_start_cta_btn)

	# Escalar masivamente TODAS las letras y botones en las 3 pestañas del Garaje para visibilidad perfecta
	_enlarge_garage_ui(_garage_panel, title)

	# Activate default highlights
	_select_garage_tab(0)
	_highlight_group(_car_btns, selected_car)
	_highlight_group(_trk_btns, selected_track)
	_highlight_group(_mode_btns, selected_mode)
	_highlight_group(_weather_btns, selected_weather)
	_highlight_group(_diff_btns, selected_difficulty)
	_highlight_group(_lap_btns, 1)
	_highlight_group(_finish_btns, selected_finish)
	_refresh_start_cta()

func _enlarge_garage_ui(node: Node, title_lbl: Label) -> void:
	if node is Label:
		var lbl := node as Label
		if lbl == title_lbl:
			lbl.add_theme_font_size_override("font_size", 52)
		else:
			var cur_sz: int = lbl.get_theme_font_size("font_size")
			lbl.add_theme_font_size_override("font_size", maxi(cur_sz, 26))
	elif node is Button:
		var btn := node as Button
		if btn == _start_cta_btn:
			btn.custom_minimum_size.y = 92.0
			btn.add_theme_font_size_override("font_size", 32)
		else:
			btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, 72.0)
			var cur_bsz: int = btn.get_theme_font_size("font_size")
			btn.add_theme_font_size_override("font_size", maxi(cur_bsz, 24))
	elif node is LineEdit:
		var le := node as LineEdit
		le.custom_minimum_size.y = maxf(le.custom_minimum_size.y, 70.0)
		le.add_theme_font_size_override("font_size", 26)
	elif node is CheckBox:
		var cb := node as CheckBox
		cb.add_theme_font_size_override("font_size", 24)
	elif node is ProgressBar:
		var pb := node as ProgressBar
		pb.custom_minimum_size.y = maxf(pb.custom_minimum_size.y, 26.0)
	for ch in node.get_children():
		_enlarge_garage_ui(ch, title_lbl)

func _refresh_start_cta() -> void:
	if not _start_cta_btn:
		return
	var dnames: Array[String] = ["FÁCIL", "NORMAL", "PRO"]
	var mnames: Array[String] = ["GRAN PREMIO", "CONTRARRELOJ", "DESAFÍO DRIFT", "FUGA POLICIAL", "DUELO JEFE 1v1", "COPA OLIMPIADA", "2P SPLIT-SCREEN", "RETO JURADO"]
	var chal_descs: Array[String] = [
		"RETO RADAR (45S) · Supera 340 KM/H antes de que acabe el reloj (+$1,800).",
		"RETO DRIFT PRO (45S) · Alcanza $1,500 en derrapes continuos antes de 45s (+$1,800).",
		"RETO VUELTA LIMPIA GP · Completa 1 vuelta entera con 0 choques contra muros (+$2,000)."
	]
	var mdescs: Array[String] = [
		"GRAN PREMIO · Carrera oficial contra 3 rivales IA, tráfico urbano y policía.",
		"CONTRARRELOJ · Pista despejada contra tu propio coche fantasma de vuelta rápida.",
		"DESAFÍO DRIFT · Acumula puntos derrapando (BRONCE $1,500 · PLATA $2,800 · ORO $4,000).",
		"FUGA POLICIAL · Persecución Heat Nv.2 desde la salida con helicóptero y sirena.",
		"DUELO JEFE 1v1 · Enfrenta al campeón APEX PHANTOM bajo tormenta (+$3,000).",
		"COPA OLIMPIADA · Campeonato de 3 ciudades seguidas (Costa Dorada -> Neo Distrito -> Riviera GP).",
		"PANTALLA DIVIDIDA 2P · J1 (WASD + INTRO) vs J2 (FLECHAS + SHIFT) en la misma PC.",
		chal_descs[selected_challenge % 3]
	]
	_start_cta_btn.text = "INICIAR %s  ·  %dV · %s" % [mnames[selected_mode], selected_laps, dnames[selected_difficulty]]
	if _mode_desc_lbl:
		_mode_desc_lbl.text = mdescs[selected_mode]

func _add_stat_row(grid: GridContainer, title_txt: String, col: Color) -> ProgressBar:
	var lbl := Label.new()
	lbl.text = title_txt
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", Color(0.72, 0.76, 0.82))
	grid.add_child(lbl)

	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.show_percentage = false
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.custom_minimum_size = Vector2(0, 7)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.11, 0.12, 0.15, 0.95)
	pb.add_theme_stylebox_override("background", bg)
	var fl := StyleBoxFlat.new()
	fl.bg_color = col
	pb.add_theme_stylebox_override("fill", fl)
	grid.add_child(pb)
	return pb

func _update_car_stats_label() -> void:
	if not _car_stats_lbl:
		return
	var spec: Array = CAR_SPECS[selected_car]
	_car_stats_lbl.text = "%s  —  %s" % [str(spec[0]), str(spec[1])]
	if _stat_spd_bar: _stat_spd_bar.value = float(spec[2])
	if _stat_acc_bar: _stat_acc_bar.value = float(spec[3])
	if _stat_drf_bar: _stat_drf_bar.value = float(spec[4])

# ============================================================
# 3. MINIMALIST BROADCAST RACING HUD
# ============================================================
func _build_racing_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.theme = _aaa_theme
	add_child(_hud_root)

	# Top-Left: Clean Broadcast Timing Strip
	var tl_panel := PanelContainer.new()
	tl_panel.position = Vector2(24, 20)
	tl_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.86, 0.12, 0.14, 0.90), 0.68))
	_hud_root.add_child(tl_panel)

	var tl_box := VBoxContainer.new()
	tl_box.add_theme_constant_override("separation", 2)
	tl_panel.add_child(tl_box)

	var obj_hdr := Label.new()
	obj_hdr.text = "TELEMETRÍA DE CARRERA"
	obj_hdr.add_theme_font_size_override("font_size", 10)
	obj_hdr.add_theme_color_override("font_color", Color(0.65, 0.70, 0.76))
	tl_box.add_child(obj_hdr)

	_time_lbl = Label.new()
	_time_lbl.text = "TIEMPO  00:00.0"
	_time_lbl.add_theme_font_size_override("font_size", 15)
	_time_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 0.99))
	tl_box.add_child(_time_lbl)

	_best_lap_lbl = Label.new()
	_best_lap_lbl.text = "MEJOR VUELTA  --:--.-"
	_best_lap_lbl.add_theme_font_size_override("font_size", 11)
	_best_lap_lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.80))
	tl_box.add_child(_best_lap_lbl)

	# Official GP GP Sector Timing Mini-Badges (S1 · S2 · S3)
	var sec_row := HBoxContainer.new()
	sec_row.add_theme_constant_override("separation", 10)
	tl_box.add_child(sec_row)
	_sector_lbls.clear()
	for si in range(3):
		var sl := Label.new()
		sl.text = "S%d --.-" % (si + 1)
		sl.add_theme_font_size_override("font_size", 10)
		sl.add_theme_color_override("font_color", Color(0.52, 0.58, 0.66))
		sec_row.add_child(sl)
		_sector_lbls.append(sl)

	# Live Engineering Acceleration Benchmarks (0-100 / 0-200 / 0-300 KM/H!)
	_accel_bench_lbl = Label.new()
	_accel_bench_lbl.text = "0-100 --.-s  ·  0-200 --.-s  ·  0-300 --.-s"
	_accel_bench_lbl.add_theme_font_size_override("font_size", 9)
	_accel_bench_lbl.add_theme_color_override("font_color", Color(0.56, 0.72, 0.84))
	tl_box.add_child(_accel_bench_lbl)

	# Engineering Performance Diagnostics Monitor (Toggle with [F8] for Olympiad Jury!)
	_prof_panel = PanelContainer.new()
	_prof_panel.anchor_left = 1.0; _prof_panel.anchor_right = 1.0
	_prof_panel.offset_left = -310; _prof_panel.offset_right = -24
	_prof_panel.offset_top = 72; _prof_panel.offset_bottom = 178
	_prof_panel.add_theme_stylebox_override("panel", _make_broadcast_pill(Color(0.24, 0.90, 0.56, 0.95), 0.88))
	_prof_panel.visible = false
	add_child(_prof_panel)
	_prof_lbl = Label.new()
	_prof_lbl.add_theme_font_size_override("font_size", 10)
	_prof_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 0.90))
	_prof_panel.add_child(_prof_lbl)

	# Instant TV Replay Broadcast Banner
	_replay_banner = PanelContainer.new()
	_replay_banner.position = Vector2(24, 20)
	_replay_banner.add_theme_stylebox_override("panel", _make_broadcast_pill(Color(0.92, 0.14, 0.16, 0.98), 0.90))
	_replay_banner.visible = false
	add_child(_replay_banner)
	_replay_banner_lbl = Label.new()
	_replay_banner_lbl.text = "REPETICIÓN TV OFICIAL  ·  CÁMARA 1/3  ·  [ESC] VOLVER AL PODIO"
	_replay_banner_lbl.add_theme_font_override("font", AAAType.get_title_font())
	_replay_banner_lbl.add_theme_font_size_override("font_size", 13)
	_replay_banner_lbl.add_theme_color_override("font_color", Color(0.98, 0.98, 1.0))
	_replay_banner.add_child(_replay_banner_lbl)

	# Live GP GP Scientific Telemetry Panel (Toggle with [F4])
	_fia_panel = FIATelemetryScript.new()
	_fia_panel.position = Vector2(24, 114)
	_fia_panel.size = Vector2(310, 152)
	_fia_panel.visible = false
	_hud_root.add_child(_fia_panel)

	# GP Live Race Timing Tower (Hold [TAB] to view full standings & intervals!)
	_tower_panel = PanelContainer.new()
	_tower_panel.position = Vector2(24, 276)
	_tower_panel.custom_minimum_size = Vector2(265, 130)
	_tower_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.86, 0.14, 0.16, 0.92), 0.86))
	_tower_panel.visible = false
	_hud_root.add_child(_tower_panel)

	_tower_lbl = Label.new()
	_tower_lbl.add_theme_font_size_override("font_size", 12)
	_tower_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	_tower_panel.add_child(_tower_lbl)

	# Live Top-Center Motorsport Rear-View Mirror (Toggle with [M], lightweight 300x76 SubViewport!)
	_mirror_panel = PanelContainer.new()
	_mirror_panel.anchor_left = 0.5
	_mirror_panel.anchor_right = 0.5
	_mirror_panel.offset_left = -158
	_mirror_panel.offset_right = 158
	_mirror_panel.offset_top = 14
	_mirror_panel.offset_bottom = 96
	var msb := _make_card_style(Color(0.86, 0.14, 0.16, 0.90), 0.85)
	msb.content_margin_left = 4; msb.content_margin_right = 4; msb.content_margin_top = 4; msb.content_margin_bottom = 4
	_mirror_panel.add_theme_stylebox_override("panel", msb)
	_hud_root.add_child(_mirror_panel)

	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(300, 74)
	_mirror_panel.add_child(svc)

	_mirror_vp = SubViewport.new()
	_mirror_vp.size = Vector2i(240, 60)
	_mirror_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror_vp.msaa_3d = Viewport.MSAA_DISABLED
	if OS.has_feature("web"):
		_mirror_panel.visible = false
	svc.add_child(_mirror_vp)

	mirror_cam = Camera3D.new()
	mirror_cam.fov = 68.0
	mirror_cam.far = 220.0
	_mirror_vp.add_child(mirror_cam)

	# Speed-Trap Radar White Camera Flash Overlay
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1.0, 0.98, 0.94, 0.0)
	_flash_rect.visible = false
	_hud_root.add_child(_flash_rect)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.02, 0.025, 0.035, 0.0)
	_fade_rect.visible = false
	add_child(_fade_rect)

	# Interactive Quick Controls & Features Guide for Olympiad Judges (Toggle with [F1])
	_help_panel = PanelContainer.new()
	_help_panel.anchor_left = 0.5; _help_panel.anchor_right = 0.5
	_help_panel.anchor_top = 0.5; _help_panel.anchor_bottom = 0.5
	_help_panel.offset_left = -280; _help_panel.offset_right = 280
	_help_panel.offset_top = -185; _help_panel.offset_bottom = 185
	_help_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.88, 0.14, 0.16, 0.96), 0.92))
	_help_panel.visible = false
	add_child(_help_panel)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	_help_panel.add_child(hv)

	var h_title := Label.new()
	h_title.text = "GUÍA RÁPIDA DE CONTROLES Y FUNCIONES  [F1]"
	h_title.add_theme_font_override("font", AAAType.get_title_font())
	h_title.add_theme_font_size_override("font_size", 16)
	h_title.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	hv.add_child(h_title)
	hv.add_child(HSeparator.new())

	var h_body := Label.new()
	h_body.text = (
		"CONDUCCIÓN (TECLADO / MANDO GAMEPAD):\n" +
		"  [W/S] o [RT/LT]       Acelerar / Frenar y Reversa\n" +
		"  [A/D] o [Stick Izq]   Dirección de precisión\n" +
		"  [INTRO] o [A/X]       Activar NITRO Overdrive\n" +
		"  [ESPACIO] o [B/O]     Freno de Mano / Derrape (Drift)\n\n" +
		"SISTEMAS ESPECIALES DE OLIMPIADA:\n" +
		"  [Q] o [LB]            Speedbreaker (Cámara Lenta Táctica)\n" +
		"  [B] o [BACKSPACE]     Rebobinado Temporal (Flashback 6s)\n" +
		"  [C] o [Y]             5 Cámaras (incl. Dron TV y Cabina F1)\n" +
		"  [T] · [E/Z]           Transmisión Manual (+6% Acel) / Auto\n" +
		"  [M] · [V] · [P]       Espejo Retrovisor · Música · Modo Foto\n" +
		"  [F2] · [F3]           Gráficos/FPS · 5 Climas (incl. Dinámico y Lluvia)\n" +
		"  [F4] · [F6] · [F8]    Telemetría GP · Piloto Auto · Monitor Ingeniería\n" +
		"  MANDO / GAMEPAD       [RT/LT] Gas/Freno · [A] Nitro · [B] Drift · [LB] Lenta"
	)
	h_body.add_theme_font_size_override("font_size", 12)
	h_body.add_theme_color_override("font_color", Color(0.86, 0.90, 0.95))
	hv.add_child(h_body)

	# Top-Right: Sleek Broadcast Position / Lap / Rep Pill
	var tr_panel := PanelContainer.new()
	tr_panel.anchor_left = 1.0
	tr_panel.anchor_right = 1.0
	tr_panel.offset_left = -390
	tr_panel.offset_right = -24
	tr_panel.offset_top = 20
	tr_panel.offset_bottom = 60
	var pill_sb := _make_card_style(Color(0.86, 0.12, 0.14, 0.92), 0.74)
	pill_sb.content_margin_top = 6
	pill_sb.content_margin_bottom = 6
	pill_sb.content_margin_left = 16
	pill_sb.content_margin_right = 16
	tr_panel.add_theme_stylebox_override("panel", pill_sb)
	_hud_root.add_child(tr_panel)

	var tr_row := HBoxContainer.new()
	tr_row.add_theme_constant_override("separation", 16)
	tr_panel.add_child(tr_row)

	var cls_lbl := Label.new()
	cls_lbl.text = "GT3"
	cls_lbl.add_theme_font_override("font", AAAType.get_title_font())
	cls_lbl.add_theme_font_size_override("font_size", 17)
	cls_lbl.add_theme_color_override("font_color", Color(0.88, 0.16, 0.18))
	tr_row.add_child(cls_lbl)

	_pos_lbl = Label.new()
	_pos_lbl.text = "POS 1 / 4"
	_pos_lbl.add_theme_font_size_override("font_size", 16)
	_pos_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	tr_row.add_child(_pos_lbl)

	_lap_lbl = Label.new()
	_lap_lbl.text = "VUELTA 1/3"
	_lap_lbl.add_theme_font_size_override("font_size", 14)
	_lap_lbl.add_theme_color_override("font_color", Color(0.78, 0.82, 0.88))
	tr_row.add_child(_lap_lbl)

	_drift_score_lbl = Label.new()
	_drift_score_lbl.text = "$0"
	_drift_score_lbl.add_theme_font_size_override("font_size", 15)
	_drift_score_lbl.add_theme_color_override("font_color", Color(0.94, 0.96, 0.98))
	tr_row.add_child(_drift_score_lbl)

	_fps_lbl = Label.new()
	_fps_lbl.text = "60 FPS"
	_fps_lbl.add_theme_font_size_override("font_size", 11)
	_fps_lbl.add_theme_color_override("font_color", Color(0.58, 0.64, 0.72))
	tr_row.add_child(_fps_lbl)

	# Bottom-Left: Circular GPS Minimap
	_minimap = MinimapScript.new()
	_minimap.anchor_left = 0.0
	_minimap.anchor_right = 0.0
	_minimap.anchor_top = 1.0
	_minimap.anchor_bottom = 1.0
	_minimap.offset_left = 26
	_minimap.offset_right = 236
	_minimap.offset_top = -255
	_minimap.offset_bottom = -20
	_hud_root.add_child(_minimap)

	# Sleek Motorsport Systems & Risk Telemetry Module (above Minimap — Motorsport Pro / GP Broadcast style!)
	_tech_panel = PanelContainer.new()
	_tech_panel.anchor_left = 0.0
	_tech_panel.anchor_right = 0.0
	_tech_panel.anchor_top = 1.0
	_tech_panel.anchor_bottom = 1.0
	_tech_panel.offset_left = 26
	_tech_panel.offset_right = 236
	_tech_panel.offset_top = -326
	_tech_panel.offset_bottom = -263
	_tech_panel.add_theme_stylebox_override("panel", _make_broadcast_pill(Color(0.86, 0.14, 0.16, 0.90), 0.82))
	_hud_root.add_child(_tech_panel)

	var tech_v := VBoxContainer.new()
	tech_v.add_theme_constant_override("separation", 3)
	_tech_panel.add_child(tech_v)

	_tech_f_lbl = Label.new()
	_tech_f_lbl.text = "F  ·  ONDA DE CHOQUE  |  LISTA"
	_tech_f_lbl.add_theme_font_size_override("font_size", 9)
	_tech_f_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	tech_v.add_child(_tech_f_lbl)

	_tech_x_lbl = Label.new()
	_tech_x_lbl.text = "X  ·  CAMPO ESF  |  LISTO"
	_tech_x_lbl.add_theme_font_size_override("font_size", 9)
	_tech_x_lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
	tech_v.add_child(_tech_x_lbl)

	_sp_risk_lbl = Label.new()
	_sp_risk_lbl.text = "SPEEDPOINTS  $0  ·  x1"
	_sp_risk_lbl.add_theme_font_size_override("font_size", 9)
	_sp_risk_lbl.add_theme_color_override("font_color", Color(0.92, 0.78, 0.30))
	tech_v.add_child(_sp_risk_lbl)

	# Bottom-Right: Tachometer + Boost Wing + Steering/Pedals
	_tacho = TachoScript.new()
	_tacho.anchor_left = 1.0
	_tacho.anchor_right = 1.0
	_tacho.anchor_top = 1.0
	_tacho.anchor_bottom = 1.0
	_tacho.offset_left = -385
	_tacho.offset_right = -20
	_tacho.offset_top = -232
	_tacho.offset_bottom = -16
	_hud_root.add_child(_tacho)

	# Bottom-Center: Minimalist Broadcast NITRO & SPEEDBREAKER Capsule
	var n_card := PanelContainer.new()
	n_card.anchor_left = 0.38
	n_card.anchor_right = 0.62
	n_card.anchor_top = 0.892
	n_card.anchor_bottom = 0.974
	n_card.add_theme_stylebox_override("panel", _make_broadcast_pill(Color(0.24, 0.76, 0.96, 0.88), 0.78))
	_hud_root.add_child(n_card)

	var n_box := VBoxContainer.new()
	n_box.add_theme_constant_override("separation", 4)
	n_card.add_child(n_box)

	_nitro_status_lbl = Label.new()
	_nitro_status_lbl.text = "NITRO  100%   |   [INTRO]"
	_nitro_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nitro_status_lbl.add_theme_font_size_override("font_size", 10)
	_nitro_status_lbl.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	n_box.add_child(_nitro_status_lbl)

	_nitro_bar = ProgressBar.new()
	_nitro_bar.min_value = 0.0
	_nitro_bar.max_value = 100.0
	_nitro_bar.value = 100.0
	_nitro_bar.show_percentage = false
	_nitro_bar.custom_minimum_size = Vector2(0, 6)
	_nitro_bar.add_theme_stylebox_override("background", _make_pro_button_style(Color(0.08, 0.10, 0.14, 0.90), Color(0.24, 0.28, 0.34, 0.50)))
	var nb_fill := StyleBoxFlat.new()
	nb_fill.bg_color = Color(0.22, 0.78, 0.98, 0.96)
	nb_fill.corner_radius_top_left = 1; nb_fill.corner_radius_top_right = 1
	nb_fill.corner_radius_bottom_left = 1; nb_fill.corner_radius_bottom_right = 1
	_nitro_bar.add_theme_stylebox_override("fill", nb_fill)
	n_box.add_child(_nitro_bar)

	var micro_row := HBoxContainer.new()
	micro_row.add_theme_constant_override("separation", 8)
	n_box.add_child(micro_row)

	var sb_lbl := Label.new()
	sb_lbl.text = "SPEEDBREAKER [Q]"
	sb_lbl.add_theme_font_size_override("font_size", 9)
	sb_lbl.add_theme_color_override("font_color", Color(0.64, 0.72, 0.80))
	micro_row.add_child(sb_lbl)
	_sb_bar = ProgressBar.new()
	_sb_bar.min_value = 0.0; _sb_bar.max_value = 100.0; _sb_bar.value = 100.0
	_sb_bar.show_percentage = false
	_sb_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sb_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sb_bar.custom_minimum_size = Vector2(0, 4)
	_sb_bar.add_theme_stylebox_override("background", _make_pro_button_style(Color(0.08, 0.10, 0.14, 0.85), Color(0.24, 0.28, 0.34, 0.45)))
	var sb_fl := StyleBoxFlat.new()
	sb_fl.bg_color = Color(0.76, 0.86, 0.96, 0.92)
	_sb_bar.add_theme_stylebox_override("fill", sb_fl)
	micro_row.add_child(_sb_bar)

	# Center-bottom Refined Motorsport Status Indicator (Nitro / Slipstream / Drift)
	_drift_lbl = Label.new()
	_drift_lbl.anchor_left = 0.34
	_drift_lbl.anchor_right = 0.66
	_drift_lbl.anchor_top = 0.835
	_drift_lbl.anchor_bottom = 0.882
	_drift_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drift_lbl.add_theme_font_override("font", AAAType.get_title_font())
	_drift_lbl.add_theme_font_size_override("font_size", 15)
	_drift_lbl.add_theme_constant_override("outline_size", 3)
	_drift_lbl.visible = false
	_hud_root.add_child(_drift_lbl)

	_photo_banner = PanelContainer.new()
	_photo_banner.anchor_left = 0.22
	_photo_banner.anchor_right = 0.78
	_photo_banner.anchor_top = 0.87
	_photo_banner.anchor_bottom = 0.96
	_photo_banner.add_theme_stylebox_override("panel", _make_card_style(Color(0.86, 0.12, 0.14, 0.92), 0.90))
	_photo_banner.visible = false
	add_child(_photo_banner)

	var ph_box := HBoxContainer.new()
	ph_box.add_theme_constant_override("separation", 12)
	ph_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_photo_banner.add_child(ph_box)

	var ph_lbl := Label.new()
	ph_lbl.text = "ESTUDIO FOTO  ·  [A/D] ÓRBITA  ·  [W/S] ZOOM  ·  [Q/E] ALTURA  ·  [P] SALIR"
	ph_lbl.add_theme_font_size_override("font_size", 11)
	ph_lbl.add_theme_color_override("font_color", Color(0.90, 0.93, 0.97))
	ph_box.add_child(ph_lbl)

	_photo_filter_btn = Button.new()
	_photo_filter_btn.text = "FILTRO: ORIGINAL"
	_photo_filter_btn.custom_minimum_size = Vector2(150, 30)
	_photo_filter_btn.add_theme_font_size_override("font_size", 11)
	_style_subtle_button(_photo_filter_btn)
	_photo_filter_btn.pressed.connect(func():
		set_photo_filter((_photo_filter_idx + 1) % 4)
		emit_signal("photo_filter_changed", _photo_filter_idx)
	)
	ph_box.add_child(_photo_filter_btn)

	var ph_save_btn := Button.new()
	ph_save_btn.text = "GUARDAR FOTO (.PNG)"
	ph_save_btn.custom_minimum_size = Vector2(165, 30)
	_style_subtle_button(ph_save_btn)
	ph_save_btn.add_theme_font_size_override("font_size", 11)
	ph_save_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.84, 0.12, 0.14, 1.0), Color(0.96, 0.28, 0.28, 1.0)))
	ph_save_btn.pressed.connect(func(): emit_signal("photo_capture_requested"))
	ph_box.add_child(ph_save_btn)

	# Top-Center Pro F1/GT Broadcast Event Ticker (crisp obsidian glass + dynamic 6px accent stripe + kicker)
	_event_toast = PanelContainer.new()
	_event_toast.anchor_left = 0.14
	_event_toast.anchor_right = 0.86
	_event_toast.anchor_top = 0.082
	_event_toast.anchor_bottom = 0.172
	_event_toast_sb = StyleBoxFlat.new()
	_event_toast_sb.bg_color = Color(0.035, 0.045, 0.068, 0.94)
	_event_toast_sb.border_width_left = 6
	_event_toast_sb.border_width_right = 2
	_event_toast_sb.border_width_top = 1
	_event_toast_sb.border_width_bottom = 2
	_event_toast_sb.border_color = Color(0.86, 0.14, 0.16, 0.98)
	_event_toast_sb.corner_radius_top_left = 6; _event_toast_sb.corner_radius_top_right = 6
	_event_toast_sb.corner_radius_bottom_left = 6; _event_toast_sb.corner_radius_bottom_right = 6
	_event_toast_sb.content_margin_left = 22; _event_toast_sb.content_margin_right = 22
	_event_toast_sb.content_margin_top = 8; _event_toast_sb.content_margin_bottom = 10
	_event_toast_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	_event_toast_sb.shadow_size = 0 if OS.has_feature("web") else 12
	_event_toast.add_theme_stylebox_override("panel", _event_toast_sb)
	_event_toast.theme = _aaa_theme
	_event_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_toast.visible = false
	add_child(_event_toast)

	var toast_v := VBoxContainer.new()
	toast_v.alignment = BoxContainer.ALIGNMENT_CENTER
	toast_v.add_theme_constant_override("separation", 2)
	toast_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_toast.add_child(toast_v)

	_event_toast_kicker = Label.new()
	_event_toast_kicker.text = "DIRECCIÓN DE CARRERA  ·  APEX VELOCITY GP"
	_event_toast_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_toast_kicker.add_theme_font_override("font", AAAType.get_bold_font())
	_event_toast_kicker.add_theme_font_size_override("font_size", 12)
	_event_toast_kicker.add_theme_color_override("font_color", Color(0.68, 0.74, 0.84, 0.92))
	toast_v.add_child(_event_toast_kicker)

	_event_toast_lbl = Label.new()
	_event_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_event_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_toast_lbl.add_theme_font_override("font", AAAType.get_title_font())
	_event_toast_lbl.add_theme_font_size_override("font_size", 26)
	_event_toast_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	_event_toast_lbl.add_theme_constant_override("shadow_offset_x", 2)
	_event_toast_lbl.add_theme_constant_override("shadow_offset_y", 2)
	toast_v.add_child(_event_toast_lbl)

	# Sleek Top-Center Police Pursuit Broadcast Strip
	_pursuit_panel = PanelContainer.new()
	_pursuit_panel.anchor_left = 0.30
	_pursuit_panel.anchor_right = 0.70
	_pursuit_panel.anchor_top = 0.016
	_pursuit_panel.anchor_bottom = 0.068
	_pursuit_border_sb = _make_broadcast_pill(Color(0.92, 0.16, 0.18, 0.96), 0.88)
	_pursuit_panel.add_theme_stylebox_override("panel", _pursuit_border_sb)
	_pursuit_panel.visible = false
	_hud_root.add_child(_pursuit_panel)

	var pur_v := VBoxContainer.new()
	pur_v.add_theme_constant_override("separation", 3)
	_pursuit_panel.add_child(pur_v)

	_pursuit_lbl = Label.new()
	_pursuit_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pursuit_lbl.add_theme_font_override("font", AAAType.get_title_font())
	_pursuit_lbl.add_theme_font_size_override("font_size", 11)
	_pursuit_lbl.add_theme_color_override("font_color", Color(0.98, 0.98, 1.0))
	pur_v.add_child(_pursuit_lbl)

	_pursuit_bar = ProgressBar.new()
	_pursuit_bar.min_value = 0.0; _pursuit_bar.max_value = 95.0; _pursuit_bar.value = 0.0
	_pursuit_bar.show_percentage = false
	_pursuit_bar.custom_minimum_size = Vector2(0, 5)
	_pursuit_bar.add_theme_stylebox_override("background", _make_pro_button_style(Color(0.06, 0.07, 0.10, 0.9), Color(0.32, 0.36, 0.44, 0.5)))
	var pbf := StyleBoxFlat.new()
	pbf.bg_color = Color(0.22, 0.72, 1.0, 0.98)
	_pursuit_bar.add_theme_stylebox_override("fill", pbf)
	pur_v.add_child(_pursuit_bar)

	# Pro FIA Race Control Wrong-Way Banner
	_wrong_way_panel = PanelContainer.new()
	_wrong_way_panel.anchor_left = 0.16
	_wrong_way_panel.anchor_right = 0.84
	_wrong_way_panel.anchor_top = 0.25
	_wrong_way_panel.anchor_bottom = 0.35
	var ww_sb := StyleBoxFlat.new()
	ww_sb.bg_color = Color(0.14, 0.02, 0.03, 0.94)
	ww_sb.border_width_left = 6; ww_sb.border_width_right = 6
	ww_sb.border_width_top = 2; ww_sb.border_width_bottom = 2
	ww_sb.border_color = Color(1.0, 0.20, 0.22, 0.98)
	ww_sb.corner_radius_top_left = 6; ww_sb.corner_radius_top_right = 6
	ww_sb.corner_radius_bottom_left = 6; ww_sb.corner_radius_bottom_right = 6
	ww_sb.content_margin_left = 20; ww_sb.content_margin_right = 20
	ww_sb.content_margin_top = 8; ww_sb.content_margin_bottom = 8
	_wrong_way_panel.add_theme_stylebox_override("panel", ww_sb)
	_wrong_way_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wrong_way_panel.visible = false
	add_child(_wrong_way_panel)

	var ww_v := VBoxContainer.new()
	ww_v.alignment = BoxContainer.ALIGNMENT_CENTER
	ww_v.add_theme_constant_override("separation", 2)
	_wrong_way_panel.add_child(ww_v)

	var ww_k := Label.new()
	ww_k.text = "ALERTA DE SEGURIDAD  ·  DIRECCIÓN DE PISTA"
	ww_k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ww_k.add_theme_font_override("font", AAAType.get_bold_font())
	ww_k.add_theme_font_size_override("font_size", 12)
	ww_k.add_theme_color_override("font_color", Color(1.0, 0.72, 0.72, 0.95))
	ww_v.add_child(ww_k)

	_wrong_way_lbl = Label.new()
	_wrong_way_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wrong_way_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wrong_way_lbl.text = "SENTIDO CONTRARIO  ·  PULSA VOLVER A PISTA"
	_wrong_way_lbl.add_theme_font_override("font", AAAType.get_title_font())
	_wrong_way_lbl.add_theme_font_size_override("font_size", 28)
	_wrong_way_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.96))
	_wrong_way_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_wrong_way_lbl.add_theme_constant_override("shadow_offset_x", 2)
	_wrong_way_lbl.add_theme_constant_override("shadow_offset_y", 2)
	ww_v.add_child(_wrong_way_lbl)

	# Smart GP Pro Corner Advisory Badge (Broadcast TV style)
	_turn_alert_panel = PanelContainer.new()
	_turn_alert_panel.anchor_left = 0.24
	_turn_alert_panel.anchor_right = 0.76
	_turn_alert_panel.anchor_top = 0.180
	_turn_alert_panel.anchor_bottom = 0.246
	_turn_alert_sb = StyleBoxFlat.new()
	_turn_alert_sb.bg_color = Color(0.04, 0.05, 0.08, 0.90)
	_turn_alert_sb.border_width_left = 5; _turn_alert_sb.border_width_right = 1
	_turn_alert_sb.border_width_top = 1; _turn_alert_sb.border_width_bottom = 2
	_turn_alert_sb.border_color = Color(0.98, 0.74, 0.16, 0.96)
	_turn_alert_sb.corner_radius_top_left = 5; _turn_alert_sb.corner_radius_top_right = 5
	_turn_alert_sb.corner_radius_bottom_left = 5; _turn_alert_sb.corner_radius_bottom_right = 5
	_turn_alert_sb.content_margin_left = 18; _turn_alert_sb.content_margin_right = 18
	_turn_alert_sb.content_margin_top = 6; _turn_alert_sb.content_margin_bottom = 6
	_turn_alert_panel.add_theme_stylebox_override("panel", _turn_alert_sb)
	_turn_alert_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_alert_panel.visible = false
	_hud_root.add_child(_turn_alert_panel)

	_turn_alert_lbl = Label.new()
	_turn_alert_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_alert_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_turn_alert_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_turn_alert_lbl.add_theme_font_override("font", AAAType.get_title_font())
	_turn_alert_lbl.add_theme_font_size_override("font_size", 23)
	_turn_alert_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
	_turn_alert_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_turn_alert_lbl.add_theme_constant_override("shadow_offset_x", 2)
	_turn_alert_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_turn_alert_panel.add_child(_turn_alert_lbl)

	_build_mobile_touch_controls()

func _build_countdown_and_finish() -> void:
	# Pro FIA / F1 Starting Gantry Countdown Panel (5 starting lights + crisp motorsport numeral)
	_countdown_panel = PanelContainer.new()
	_countdown_panel.anchor_left = 0.28
	_countdown_panel.anchor_right = 0.72
	_countdown_panel.anchor_top = 0.20
	_countdown_panel.anchor_bottom = 0.50
	var cd_sb := StyleBoxFlat.new()
	cd_sb.bg_color = Color(0.035, 0.045, 0.068, 0.90)
	cd_sb.border_width_left = 2; cd_sb.border_width_right = 2
	cd_sb.border_width_top = 4; cd_sb.border_width_bottom = 2
	cd_sb.border_color = Color(0.88, 0.16, 0.18, 0.95)
	cd_sb.corner_radius_top_left = 10; cd_sb.corner_radius_top_right = 10
	cd_sb.corner_radius_bottom_left = 10; cd_sb.corner_radius_bottom_right = 10
	cd_sb.content_margin_left = 24; cd_sb.content_margin_right = 24
	cd_sb.content_margin_top = 16; cd_sb.content_margin_bottom = 14
	_countdown_panel.add_theme_stylebox_override("panel", cd_sb)
	_countdown_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_countdown_panel.visible = false
	add_child(_countdown_panel)

	var cd_v := VBoxContainer.new()
	cd_v.alignment = BoxContainer.ALIGNMENT_CENTER
	cd_v.add_theme_constant_override("separation", 6)
	cd_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_countdown_panel.add_child(cd_v)

	var lights_row := HBoxContainer.new()
	lights_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lights_row.add_theme_constant_override("separation", 14)
	cd_v.add_child(lights_row)
	_countdown_lights.clear()
	for _li in range(5):
		var lp := Panel.new()
		lp.custom_minimum_size = Vector2(28, 28)
		var lsb := StyleBoxFlat.new()
		lsb.bg_color = Color(0.14, 0.16, 0.20, 0.95)
		lsb.border_width_left = 2; lsb.border_width_right = 2
		lsb.border_width_top = 2; lsb.border_width_bottom = 2
		lsb.border_color = Color(0.32, 0.36, 0.44, 0.85)
		lsb.corner_radius_top_left = 14; lsb.corner_radius_top_right = 14
		lsb.corner_radius_bottom_left = 14; lsb.corner_radius_bottom_right = 14
		lp.add_theme_stylebox_override("panel", lsb)
		lights_row.add_child(lp)
		_countdown_lights.append(lp)

	_countdown_lbl = Label.new()
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_lbl.add_theme_font_override("font", AAAType.get_title_font())
	_countdown_lbl.add_theme_font_size_override("font_size", 104)
	_countdown_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.88))
	_countdown_lbl.add_theme_constant_override("shadow_offset_x", 4)
	_countdown_lbl.add_theme_constant_override("shadow_offset_y", 4)
	cd_v.add_child(_countdown_lbl)

	_countdown_sub_lbl = Label.new()
	_countdown_sub_lbl.text = "SECUENCIA DE LARGADA  ·  PREPÁRATE"
	_countdown_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_sub_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_countdown_sub_lbl.add_theme_font_size_override("font_size", 15)
	_countdown_sub_lbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.90, 0.96))
	cd_v.add_child(_countdown_sub_lbl)

	_finish_panel = PanelContainer.new()
	_finish_panel.anchor_left = 0.12
	_finish_panel.anchor_right = 0.88
	_finish_panel.anchor_top = 0.04
	_finish_panel.anchor_bottom = 0.96
	_finish_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.86, 0.12, 0.14, 0.96), 0.95))
	_finish_panel.theme = _aaa_theme
	_finish_panel.visible = false
	add_child(_finish_panel)

	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 18)
	_finish_panel.add_child(fv)

	_finish_title_lbl = Label.new()
	_finish_title_lbl.text = "CLASIFICACIÓN FINAL"
	_finish_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_finish_title_lbl.add_theme_font_override("font", AAAType.get_title_font())
	_finish_title_lbl.add_theme_font_size_override("font_size", 52)
	_finish_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	_finish_title_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_finish_title_lbl.add_theme_constant_override("shadow_offset_x", 3)
	_finish_title_lbl.add_theme_constant_override("shadow_offset_y", 3)
	fv.add_child(_finish_title_lbl)

	fv.add_child(HSeparator.new())

	var fin_scroll := ScrollContainer.new()
	fin_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fin_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fin_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fv.add_child(fin_scroll)

	_finish_stats_lbl = Label.new()
	_finish_stats_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_finish_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_finish_stats_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_finish_stats_lbl.add_theme_font_size_override("font_size", 26)
	_finish_stats_lbl.add_theme_color_override("font_color", Color(0.90, 0.93, 0.97))
	fin_scroll.add_child(_finish_stats_lbl)

	_next_cup_btn = Button.new()
	_next_cup_btn.text = "SIGUIENTE RONDA  ·  COPA OLIMPIADA"
	_next_cup_btn.custom_minimum_size = Vector2(0, 76)
	_next_cup_btn.add_theme_font_override("font", AAAType.get_title_font())
	_next_cup_btn.add_theme_font_size_override("font_size", 26)
	_next_cup_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.10, 0.56, 0.24, 1.0), Color(0.24, 0.90, 0.44, 1.0), 3))
	_next_cup_btn.visible = false
	_next_cup_btn.pressed.connect(func():
		_finish_panel.visible = false
		emit_signal("next_cup_round_requested")
	)
	fv.add_child(_next_cup_btn)

	var fin_extra_row := HBoxContainer.new()
	fin_extra_row.add_theme_constant_override("separation", 14)
	fv.add_child(fin_extra_row)

	var tv_btn := Button.new()
	tv_btn.text = "VER REPETICIÓN TV"
	tv_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv_btn.custom_minimum_size = Vector2(0, 72)
	tv_btn.add_theme_font_override("font", AAAType.get_bold_font())
	tv_btn.add_theme_font_size_override("font_size", 22)
	_style_subtle_button(tv_btn)
	tv_btn.pressed.connect(func():
		_finish_panel.visible = false
		emit_signal("replay_tv_requested")
	)
	fin_extra_row.add_child(tv_btn)

	var rep_btn := Button.new()
	rep_btn.text = "EXPORTAR REPORTE"
	rep_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rep_btn.custom_minimum_size = Vector2(0, 72)
	rep_btn.add_theme_font_override("font", AAAType.get_bold_font())
	rep_btn.add_theme_font_size_override("font_size", 22)
	_style_subtle_button(rep_btn)
	rep_btn.pressed.connect(_export_html_race_report)
	fin_extra_row.add_child(rep_btn)

	var replay_btn := Button.new()
	replay_btn.text = "VOLVER AL GARAJE  /  NUEVA CARRERA"
	replay_btn.custom_minimum_size = Vector2(0, 88)
	replay_btn.add_theme_font_override("font", AAAType.get_title_font())
	replay_btn.add_theme_font_size_override("font_size", 28)
	replay_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.84, 0.12, 0.14, 1.0), Color(0.96, 0.28, 0.28, 1.0), 4))
	replay_btn.pressed.connect(func(): emit_signal("restart_requested"))
	fv.add_child(replay_btn)

func _build_pause_menu() -> void:
	_load_controls()
	_pause_panel = PanelContainer.new()
	_pause_panel.anchor_left = 0.34
	_pause_panel.anchor_right = 0.66
	_pause_panel.anchor_top = 0.18
	_pause_panel.anchor_bottom = 0.82
	_pause_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.86, 0.12, 0.14, 0.95), 0.94))
	_pause_panel.theme = _aaa_theme
	_pause_panel.visible = false
	add_child(_pause_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(pv)

	var pt := Label.new()
	pt.text = "PAUSA"
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pt.add_theme_font_override("font", AAAType.get_title_font())
	pt.add_theme_font_size_override("font_size", 30)
	pt.add_theme_color_override("font_color", Color(0.97, 0.98, 0.99))
	pv.add_child(pt)

	pv.add_child(HSeparator.new())

	var btn_resume := Button.new()
	btn_resume.text = "REANUDAR CARRERA  [ESC]"
	btn_resume.custom_minimum_size = Vector2(0, 44)
	btn_resume.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.84, 0.12, 0.14, 1.0), Color(0.96, 0.28, 0.28, 1.0)))
	btn_resume.pressed.connect(func(): emit_signal("pause_resume_requested"))
	pv.add_child(btn_resume)

	var btn_photo := Button.new()
	btn_photo.text = "MODO FOTO  [P]"
	btn_photo.custom_minimum_size = Vector2(0, 40)
	_style_subtle_button(btn_photo)
	btn_photo.pressed.connect(func(): emit_signal("photo_mode_requested"))
	pv.add_child(btn_photo)

	var btn_restart := Button.new()
	btn_restart.text = "REINICIAR / VOLVER AL GARAJE"
	btn_restart.custom_minimum_size = Vector2(0, 40)
	_style_subtle_button(btn_restart)
	btn_restart.pressed.connect(func(): emit_signal("restart_requested"))
	pv.add_child(btn_restart)

	pv.add_child(HSeparator.new())
	# Pause Menu Live Audio Mixer (Motor & Música)
	var v_eng_lbl := Label.new()
	v_eng_lbl.text = "VOLUMEN MOTOR"
	v_eng_lbl.add_theme_font_size_override("font_size", 10)
	pv.add_child(v_eng_lbl)
	var sl_eng := HSlider.new()
	sl_eng.min_value = 0.0; sl_eng.max_value = 1.0; sl_eng.step = 0.05; sl_eng.value = _vol_eng
	sl_eng.value_changed.connect(func(v: float):
		_vol_eng = v
		emit_signal("audio_volumes_changed", _vol_eng, _vol_mus)
	)
	pv.add_child(sl_eng)

	var v_mus_lbl := Label.new()
	v_mus_lbl.text = "VOLUMEN MÚSICA"
	v_mus_lbl.add_theme_font_size_override("font_size", 10)
	pv.add_child(v_mus_lbl)
	var sl_mus := HSlider.new()
	sl_mus.min_value = 0.0; sl_mus.max_value = 1.0; sl_mus.step = 0.05; sl_mus.value = _vol_mus
	sl_mus.value_changed.connect(func(v: float):
		_vol_mus = v
		emit_signal("audio_volumes_changed", _vol_eng, _vol_mus)
	)
	pv.add_child(sl_mus)

	# Live Steering Sensitivity Slider (50% - 150%) + Straight-Line Stability Assist Toggle!
	_sens_lbl = Label.new()
	_sens_lbl.text = "SENSIBILIDAD DEL VOLANTE: %d%%" % int(round(steer_sensitivity * 100.0))
	_sens_lbl.add_theme_font_size_override("font_size", 10)
	_sens_lbl.add_theme_color_override("font_color", Color(0.32, 0.92, 1.0))
	pv.add_child(_sens_lbl)
	var sl_sens := HSlider.new()
	sl_sens.min_value = 0.50; sl_sens.max_value = 1.50; sl_sens.step = 0.05; sl_sens.value = steer_sensitivity
	sl_sens.value_changed.connect(func(v: float):
		steer_sensitivity = v
		if _sens_lbl:
			_sens_lbl.text = "SENSIBILIDAD DEL VOLANTE: %d%%" % int(round(v * 100.0))
		_save_controls()
		emit_signal("steering_settings_changed", steer_sensitivity, stability_assist)
	)
	pv.add_child(sl_sens)

	var chk_stab := CheckBox.new()
	chk_stab.text = "Asistencia de Estabilidad en Recta (Recomendado)"
	chk_stab.button_pressed = stability_assist
	chk_stab.add_theme_font_size_override("font_size", 11)
	chk_stab.toggled.connect(func(on: bool):
		stability_assist = on
		_save_controls()
		emit_signal("steering_settings_changed", steer_sensitivity, stability_assist)
	)
	pv.add_child(chk_stab)

	# 8-Trophy Olympiad Showcase Modal
	_trophy_panel = PanelContainer.new()
	_trophy_panel.anchor_left = 0.5; _trophy_panel.anchor_right = 0.5
	_trophy_panel.anchor_top = 0.5; _trophy_panel.anchor_bottom = 0.5
	_trophy_panel.offset_left = -310; _trophy_panel.offset_right = 310
	_trophy_panel.offset_top = -215; _trophy_panel.offset_bottom = 215
	_trophy_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.95, 0.78, 0.20, 0.96), 0.96))
	_trophy_panel.visible = false
	add_child(_trophy_panel)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	_trophy_panel.add_child(tv)
	var tt := Label.new()
	tt.text = "TROFEOS DE OLIMPIADA  ·  8 RETOS OFICIALES"
	tt.add_theme_font_override("font", AAAType.get_title_font())
	tt.add_theme_font_size_override("font_size", 16)
	tt.add_theme_color_override("font_color", Color(1.0, 0.84, 0.22))
	tv.add_child(tt)
	tv.add_child(HSeparator.new())
	_trophy_list_lbl = Label.new()
	_trophy_list_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trophy_list_lbl.add_theme_font_size_override("font_size", 12)
	_trophy_list_lbl.add_theme_color_override("font_color", Color(0.90, 0.93, 0.97))
	tv.add_child(_trophy_list_lbl)
	_refresh_trophy_modal()
	var t_close := Button.new()
	t_close.text = "CERRAR TROFEOS"
	t_close.custom_minimum_size = Vector2(0, 34)
	_style_subtle_button(t_close)
	t_close.pressed.connect(func(): _trophy_panel.visible = false)
	tv.add_child(t_close)

	# Olympiad Engineering Ficha Técnica Modal
	_about_panel = PanelContainer.new()
	_about_panel.anchor_left = 0.5; _about_panel.anchor_right = 0.5
	_about_panel.anchor_top = 0.5; _about_panel.anchor_bottom = 0.5
	_about_panel.offset_left = -290; _about_panel.offset_right = 290
	_about_panel.offset_top = -195; _about_panel.offset_bottom = 195
	_about_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.24, 0.84, 1.0, 0.96), 0.95))
	_about_panel.visible = false
	add_child(_about_panel)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 8)
	_about_panel.add_child(av)
	var at := Label.new()
	at.text = "APEX VELOCITY GP  ·  FICHA TÉCNICA DE OLIMPIADA"
	at.add_theme_font_override("font", AAAType.get_title_font())
	at.add_theme_font_size_override("font_size", 16)
	at.add_theme_color_override("font_color", Color(0.32, 0.92, 1.0))
	av.add_child(at)
	av.add_child(HSeparator.new())
	var ab := Label.new()
	ab.text = (
		"• MOTOR Y FÍSICA: Godot 4.7 Forward+ · Jolt Physics 3D · MSAA 2X · Anisotrópico 16x\n" +
		"• GRÁFICOS PBR: 10 fachadas fotográficas reales + Asfalto, Roca 2K, Ladrillo 2K y HDRI 2K\n" +
		"• VEHÍCULOS 3D: 3 Superdeportivos GLB reales (APEX GT3, Valkyrie V12, Stradale 458 RS) con piloto GP\n" +
		"• CIRCUITOS: 3 ciudades (Miami, Tokio, Mónaco) con Túnel Costero, Línea Ideal [L] y Rampas\n" +
		"• SISTEMAS DE INGENIERÍA: Telemetría GP [F4] (Fuerzas G + temperatura térmica de frenos),\n" +
		"  Speedbreaker [Q], Flashback Rewind [B], IA con adelantamientos, Helicóptero + Heat 1-3\n" +
		"• AUDIO PROCEDURAL: Sintetizador V8/V10/V12 en tiempo real, sirena policial y Synthwave"
	)
	ab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ab.add_theme_font_size_override("font_size", 12)
	ab.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	av.add_child(ab)
	var a_close := Button.new()
	a_close.text = "CERRAR FICHA TÉCNICA"
	a_close.custom_minimum_size = Vector2(0, 34)
	_style_subtle_button(a_close)
	a_close.pressed.connect(func(): _about_panel.visible = false)
	av.add_child(a_close)

func unlock_achievement(ach_id: String, title: String) -> void:
	if _unlocked_ach.has(ach_id):
		return
	_unlocked_ach[ach_id] = true
	_save_achievements()
	if _ach_lbl:
		_ach_lbl.text = "TROFEOS DE OLIMPIADA DESBLOQUEADOS: %d / 8" % _unlocked_ach.size()
	_refresh_trophy_modal()
	add_bank_cash(500)
	show_event_banner("TROFEO DESBLOQUEADO: %s  ·  +$500" % title, Color(1.0, 0.86, 0.20))

func _refresh_trophy_modal() -> void:
	if not _trophy_list_lbl:
		return
	var lines: Array[String] = []
	for item in TROPHY_CATALOG:
		var aid: String = str(item[0])
		var atitle: String = str(item[1])
		var adesc: String = str(item[2])
		var mark: String = "[OK]" if _unlocked_ach.has(aid) else "[  ]"
		lines.append("%s  %s  —  %s" % [mark, atitle, adesc])
	_trophy_list_lbl.text = "\n".join(lines)

func _load_controls() -> void:
	if not FileAccess.file_exists(CONTROLS_PATH):
		return
	var f := FileAccess.open(CONTROLS_PATH, FileAccess.READ)
	if not f:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		steer_sensitivity = clampf(float(parsed.get("sens", 1.0)), 0.50, 1.50)
		stability_assist = bool(parsed.get("assist", true))

func _save_controls() -> void:
	var f := FileAccess.open(CONTROLS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"sens": steer_sensitivity, "assist": stability_assist}))

func _load_achievements() -> void:
	if not FileAccess.file_exists(ACH_PATH):
		return
	var f := FileAccess.open(ACH_PATH, FileAccess.READ)
	if not f:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_unlocked_ach = parsed

func _save_achievements() -> void:
	var f := FileAccess.open(ACH_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_unlocked_ach))

func toggle_fia_telemetry() -> void:
	if _fia_panel:
		_fia_panel.visible = not _fia_panel.visible

func toggle_mirror() -> void:
	if _mirror_panel:
		_mirror_panel.visible = not _mirror_panel.visible
		if _mirror_vp:
			_mirror_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if _mirror_panel.visible else SubViewport.UPDATE_DISABLED

func is_mirror_visible() -> bool:
	return _hud_root != null and _hud_root.visible and _mirror_panel != null and _mirror_panel.visible

func trigger_camera_flash() -> void:
	_flash_alpha = 0.62
	if _flash_rect:
		_flash_rect.color.a = _flash_alpha
		_flash_rect.visible = true

func play_cinematic_fade(dur: float = 0.38) -> void:
	if not _fade_rect:
		return
	_fade_rect.visible = true
	_fade_rect.color.a = 0.92
	var tw: Tween = create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, maxf(dur, 0.15)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func():
		if _fade_rect:
			_fade_rect.visible = false
	)

func toggle_help_guide() -> void:
	if _help_panel:
		_help_panel.visible = not _help_panel.visible

func toggle_profiler() -> void:
	if _prof_panel:
		_prof_panel.visible = not _prof_panel.visible

func is_profiler_visible() -> bool:
	return _prof_panel != null and _prof_panel.visible

func update_profiler(txt: String) -> void:
	if _prof_lbl:
		_prof_lbl.text = txt

func set_replay_banner(active: bool, cam_label: String = "") -> void:
	if _replay_banner:
		_replay_banner.visible = active
	if _hud_root and active:
		_hud_root.visible = false
	if _replay_banner_lbl and not cam_label.is_empty():
		_replay_banner_lbl.text = "REPETICIÓN TV OFICIAL  ·  %s  ·  [ESC] VOLVER AL PODIO" % cam_label

func show_finish_again() -> void:
	if _replay_banner:
		_replay_banner.visible = false
	if _finish_panel:
		_finish_panel.visible = true

func update_sector_badge(sec_idx: int, sec_time: float, col: Color) -> void:
	if sec_idx >= 0 and sec_idx < _sector_lbls.size():
		_sector_lbls[sec_idx].text = "S%d %04.1f" % [sec_idx + 1, sec_time]
		_sector_lbls[sec_idx].add_theme_color_override("font_color", col)

func reset_sector_badges() -> void:
	for i in range(_sector_lbls.size()):
		_sector_lbls[i].text = "S%d --.-" % (i + 1)
		_sector_lbls[i].add_theme_color_override("font_color", Color(0.52, 0.58, 0.66))

func update_accel_benchmarks(t100: float, t200: float, t300: float) -> void:
	if not _accel_bench_lbl:
		return
	var s1: String = "%.2fs" % t100 if t100 > 0.0 else "--.-s"
	var s2: String = "%.2fs" % t200 if t200 > 0.0 else "--.-s"
	var s3: String = "%.2fs" % t300 if t300 > 0.0 else "--.-s"
	_accel_bench_lbl.text = "0-100 %s  ·  0-200 %s  ·  0-300 %s" % [s1, s2, s3]

func reset_accel_benchmarks() -> void:
	update_accel_benchmarks(0.0, 0.0, 0.0)

func update_timing_tower(visible_now: bool, text_str: String) -> void:
	if _tower_panel:
		_tower_panel.visible = visible_now
	if _tower_lbl and visible_now:
		_tower_lbl.text = text_str

func set_online_status(msg: String, ok: bool) -> void:
	if _online_status_lbl:
		_online_status_lbl.text = msg
		_online_status_lbl.add_theme_color_override("font_color", Color(0.26, 0.96, 0.56) if ok else Color(1.0, 0.45, 0.36))

func force_enter_race_hud() -> void:
	if _login_panel:
		_login_panel.visible = false
	if _garage_panel:
		_garage_panel.visible = false
	if _finish_panel:
		_finish_panel.visible = false
	if _hud_root:
		_hud_root.visible = true

func update_micro_bars(sb_pct: float, hp_pct: float) -> void:
	if _sb_bar:
		_sb_bar.value = clampf(sb_pct, 0.0, 100.0)
	if _hp_bar:
		var clamped_hp: float = clampf(hp_pct, 0.0, 100.0)
		_hp_bar.value = clamped_hp
		var hp_i: int = int(round(clamped_hp))
		if _hp_fill:
			if clamped_hp >= 65.0:
				_hp_fill.bg_color = Color(0.24, 0.90, 0.48, 0.96)
			elif clamped_hp >= 35.0:
				_hp_fill.bg_color = Color(0.96, 0.74, 0.16, 0.96)
			else:
				_hp_fill.bg_color = Color(0.96, 0.22, 0.20, 0.98)
		if _hp_lbl:
			if hp_i <= 0:
				_hp_lbl.text = "DESTRUIDO 0%"
				_hp_lbl.add_theme_color_override("font_color", Color(1.0, 0.20, 0.20))
			elif hp_i < 35:
				_hp_lbl.text = "CRÍTICO %d%%" % hp_i
				_hp_lbl.add_theme_color_override("font_color", Color(1.0, 0.24, 0.20))
			elif hp_i < 65:
				_hp_lbl.text = "DAÑO %d%%" % hp_i
				_hp_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.18))
			else:
				_hp_lbl.text = "VALIDEZ %d%%" % hp_i
				_hp_lbl.add_theme_color_override("font_color", Color(0.24, 0.94, 0.52))

func update_pursuit_bar(active_chase: bool, heat_lvl: int, dist_m: float, sw_cd: float) -> void:
	if not _pursuit_panel:
		return
	_pursuit_panel.visible = active_chase
	if not active_chase:
		return
	var sw_txt: String = "[F] ONDA DE CHOQUE LISTA" if sw_cd <= 0.1 else ("EMP %ds" % int(ceil(sw_cd)))
	if _pursuit_lbl:
		_pursuit_lbl.text = "PERSECUCIÓN POLICIAL  ·  HEAT %d  ·  INTERCEPTOR A %dM  ·  %s" % [heat_lvl, int(dist_m), sw_txt]
	if _pursuit_bar:
		_pursuit_bar.value = clampf(dist_m, 0.0, 95.0)
	if _pursuit_border_sb:
		var pulse_red: bool = (int(Time.get_ticks_msec() / 220) % 2) == 0
		_pursuit_border_sb.border_color = Color(1.0, 0.14, 0.16, 0.98) if pulse_red else Color(0.14, 0.56, 1.0, 0.98)

func update_pursuit_tech(sw_cd: float, esf_cd: float, esf_on: bool, sp_risk: int, sp_mult: int) -> void:
	if _tech_f_lbl:
		if sw_cd <= 0.1:
			_tech_f_lbl.text = "F  ·  ONDA DE CHOQUE  |  LISTA"
			_tech_f_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))
		else:
			_tech_f_lbl.text = "F  ·  ONDA DE CHOQUE  |  %dS" % int(ceil(sw_cd))
			_tech_f_lbl.add_theme_color_override("font_color", Color(0.48, 0.54, 0.62))
	if _tech_x_lbl:
		if esf_on:
			_tech_x_lbl.text = "X  ·  CAMPO ESF  |  ACTIVO"
			_tech_x_lbl.add_theme_color_override("font_color", Color(0.28, 0.92, 0.98))
		elif esf_cd <= 0.1:
			_tech_x_lbl.text = "X  ·  CAMPO ESF  |  LISTO"
			_tech_x_lbl.add_theme_color_override("font_color", Color(0.82, 0.90, 0.96))
		else:
			_tech_x_lbl.text = "X  ·  CAMPO ESF  |  %dS" % int(ceil(esf_cd))
			_tech_x_lbl.add_theme_color_override("font_color", Color(0.48, 0.54, 0.62))
	if _sp_risk_lbl:
		if sp_risk > 0:
			_sp_risk_lbl.text = "SPEEDPOINTS  $%d  ·  x%d" % [sp_risk, sp_mult]
			_sp_risk_lbl.add_theme_color_override("font_color", Color(0.95, 0.80, 0.28))
		else:
			_sp_risk_lbl.text = "SPEEDPOINTS  $0  ·  x%d" % sp_mult
			_sp_risk_lbl.add_theme_color_override("font_color", Color(0.56, 0.62, 0.70))

func _reset_demo_profile() -> void:
	bank_cash = 1200
	lvl_engine = 0
	lvl_nitro = 0
	lvl_grip = 0
	_unlocked_ach.clear()
	_save_tuning()
	_save_achievements()
	_refresh_tuning_ui()
	if _ach_lbl:
		_ach_lbl.text = "TROFEOS DE OLIMPIADA DESBLOQUEADOS: 0 / 8"
	_refresh_trophy_modal()
	emit_signal("tuning_changed", 0, 0, 0)
	show_event_banner("PERFIL DEMO REINICIADO  ·  SALDO $1,200 · TUNING NV.0 · 0 TROFEOS", Color(0.32, 0.94, 1.0))

func update_fia_telemetry(kmh: float, lat_g: float, lon_g: float, slip_deg: float, braking: bool, sb_pct: float, heat: int, delta: float) -> void:
	if _fia_panel and _fia_panel.visible and _fia_panel.has_method("push_sample"):
		_fia_panel.push_sample(kmh, lat_g, lon_g, slip_deg, braking, sb_pct, heat, delta)

func add_bank_cash(amount: int) -> void:
	bank_cash += maxi(0, amount)
	_save_tuning()
	_refresh_tuning_ui()

func _buy_tuning(idx: int) -> void:
	var cost: int = 800
	if idx == 0 and lvl_engine < 3 and bank_cash >= cost:
		bank_cash -= cost; lvl_engine += 1
	elif idx == 1 and lvl_nitro < 3 and bank_cash >= cost:
		bank_cash -= cost; lvl_nitro += 1
	elif idx == 2 and lvl_grip < 3 and bank_cash >= cost:
		bank_cash -= cost; lvl_grip += 1
	else:
		return
	_save_tuning()
	_refresh_tuning_ui()
	emit_signal("tuning_changed", lvl_engine, lvl_nitro, lvl_grip)

func _refresh_tuning_ui() -> void:
	if _bank_lbl:
		_bank_lbl.text = "TUNING DE RENDIMIENTO  ·  SALDO: $%d" % bank_cash
	if _tune_btns.size() == 3:
		_tune_btns[0].text = "MOTOR Nv.%d %s" % [lvl_engine, "(MÁX)" if lvl_engine >= 3 else "$800"]
		_tune_btns[1].text = "NITRO Nv.%d %s" % [lvl_nitro, "(MÁX)" if lvl_nitro >= 3 else "$800"]
		_tune_btns[2].text = "AGARRE Nv.%d %s" % [lvl_grip, "(MÁX)" if lvl_grip >= 3 else "$800"]

func _load_tuning() -> void:
	if not FileAccess.file_exists(TUNING_PATH):
		return
	var f := FileAccess.open(TUNING_PATH, FileAccess.READ)
	if not f:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		bank_cash = int(parsed.get("cash", 1200))
		lvl_engine = clampi(int(parsed.get("eng", 0)), 0, 3)
		lvl_nitro = clampi(int(parsed.get("n2o", 0)), 0, 3)
		lvl_grip = clampi(int(parsed.get("grip", 0)), 0, 3)

func _save_tuning() -> void:
	var f := FileAccess.open(TUNING_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"cash": bank_cash, "eng": lvl_engine, "n2o": lvl_nitro, "grip": lvl_grip}))

func set_pause_visible(active: bool) -> void:
	if _pause_panel:
		_pause_panel.visible = active

func show_event_banner(text_str: String, col: Color) -> void:
	if not _event_toast or not _event_toast_lbl:
		return
	if _event_toast_sb:
		_event_toast_sb.border_color = Color(col.r, col.g, col.b, 0.98)
	if _event_toast_kicker:
		_event_toast_kicker.add_theme_color_override("font_color", col.lerp(Color(0.86, 0.90, 0.96), 0.45))
	_event_toast_lbl.text = text_str
	_event_toast_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	_event_toast.modulate.a = 1.0
	_event_toast.visible = true
	_event_toast_timer = 2.8

func set_wrong_way(active: bool) -> void:
	if _wrong_way_panel:
		_wrong_way_panel.visible = active

func update_turn_advisory(active: bool, txt: String, col: Color) -> void:
	if _turn_alert_panel:
		_turn_alert_panel.visible = active
	if _turn_alert_sb and active:
		_turn_alert_sb.border_color = Color(col.r, col.g, col.b, 0.98)
	if _turn_alert_lbl and active:
		_turn_alert_lbl.text = txt
		_turn_alert_lbl.add_theme_color_override("font_color", col)

func _load_eng_setup() -> void:
	if not FileAccess.file_exists(SETUP_PATH):
		return
	var f := FileAccess.open(SETUP_PATH, FileAccess.READ)
	if not f:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		setup_gears = clampf(float(parsed.get("gears", 0.5)), 0.0, 1.0)
		setup_susp = clampf(float(parsed.get("susp", 0.5)), 0.0, 1.0)
		setup_aero = clampf(float(parsed.get("aero", 0.5)), 0.0, 1.0)

func _save_eng_setup() -> void:
	var f := FileAccess.open(SETUP_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"gears": setup_gears, "susp": setup_susp, "aero": setup_aero}))

func set_photo_mode_visible(active: bool) -> void:
	if _photo_banner:
		_photo_banner.visible = active
	if _hud_root:
		_hud_root.visible = not active
	if not active:
		set_photo_filter(0)

func set_photo_toolbar_hidden_for_shot(hidden: bool) -> void:
	if _photo_banner:
		_photo_banner.visible = not hidden

func set_photo_filter(f_idx: int) -> void:
	_photo_filter_idx = f_idx % 4
	if _post_mat:
		_post_mat.set_shader_parameter("photo_filter", _photo_filter_idx)
	if _post_rect:
		_post_rect.visible = (_rain_lens_amt > 0.01 or _photo_filter_idx > 0)
	var f_names: Array[String] = ["ORIGINAL", "CINE 35MM", "NEÓN URBANO", "B&N ALTO CONTRASTE"]
	if _photo_filter_btn:
		_photo_filter_btn.text = "FILTRO: %s" % f_names[_photo_filter_idx]

func set_rain_lens_amount(amt: float) -> void:
	_rain_lens_amt = clampf(amt, 0.0, 1.0)
	if _post_mat:
		_post_mat.set_shader_parameter("rain_amount", _rain_lens_amt)
	if _post_rect:
		_post_rect.visible = (_rain_lens_amt > 0.01 or _photo_filter_idx > 0)

func update_minimap_specials(pol_active: bool, pol_pos: Vector3, gh_active: bool, gh_pos: Vector3) -> void:
	if _minimap and _minimap.has_method("update_special_markers"):
		_minimap.update_special_markers(pol_active, pol_pos, gh_active, gh_pos)

func _get_driver_license_title() -> String:
	var recs: Array = _load_records()
	var wins: int = 0
	for r in recs:
		if r is Dictionary and int(r.get("rank", 9)) == 1:
			wins += 1
	var score: int = wins * 2 + _unlocked_ach.size()
	if score >= 10:
		return "LEYENDA GP"
	elif score >= 6:
		return "ÉLITE GP"
	elif score >= 3:
		return "PRO GT"
	return "NOVATO GT"

func _refresh_driver_license_header() -> void:
	if _profile_hdr_lbl:
		var lic: String = _get_driver_license_title()
		_profile_hdr_lbl.text = "PILOTO: %s  ·  LICENCIA %s" % [driver_name, lic]
		var lic_col: Color = Color(1.0, 0.84, 0.22) if lic == "LEYENDA GP" else (Color(0.30, 0.92, 1.0) if lic == "ÉLITE GP" else (Color(0.24, 0.94, 0.54) if lic == "PRO GT" else Color(0.76, 0.80, 0.86)))
		_profile_hdr_lbl.add_theme_color_override("font_color", lic_col)

func _export_html_race_report() -> void:
	DirAccess.make_dir_recursive_absolute("user://reportes")
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var fname: String = "user://reportes/reporte_apex_%04d%02d%02d_%02d%02d%02d.html" % [
		int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1)),
		int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0))
	]
	var sec_arr: Array[String] = []
	for lbl in _sector_lbls:
		sec_arr.append(lbl.text)
	var d_lic: String = _get_driver_license_title()
	var html: String = """<!DOCTYPE html>
<html lang="es"><head><meta charset="utf-8"><title>APEX VELOCITY · Reporte Oficial GP</title>
<style>
body{background:#0b0d12;color:#f1f5f9;font-family:Segoe UI,Arial,sans-serif;margin:0;padding:36px}
.card{max-width:780px;margin:auto;background:#131722;border:1px solid #2b3245;border-top:4px solid #dc2626;border-radius:6px;padding:28px}
h1{margin:0 0 6px;letter-spacing:2px;font-size:26px}
.sub{color:#94a3b8;font-size:13px;margin-bottom:22px}
.grid{display:grid;grid-template-columns:repeat(3,1fr);gap:14px;margin:18px 0}
.box{background:#0e1118;border:1px solid #1f2738;padding:14px;border-radius:4px}
.k{font-size:11px;color:#94a3b8;text-transform:uppercase;letter-spacing:1px}
.v{font-size:20px;font-weight:700;margin-top:4px;color:#f8fafc}
.acc{color:#f87171}
pre{background:#0e1118;border:1px solid #1f2738;padding:14px;border-radius:4px;color:#cbd5e1;font-size:13px;white-space:pre-wrap}
</style></head><body><div class="card">
<h1>APEX VELOCITY: GRAND PRIX</h1>
<div class="sub">REPORTE OFICIAL DE TELEMETRÍA · OLIMPIADA UNIVERSITARIA · LICENCIA %s</div>
<div class="grid">
  <div class="box"><div class="k">Piloto</div><div class="v">%s</div></div>
  <div class="box"><div class="k">Posición / Rango</div><div class="v acc">%s° · %s</div></div>
  <div class="box"><div class="k">Circuito</div><div class="v">%s</div></div>
  <div class="box"><div class="k">Tiempo Total</div><div class="v">%s</div></div>
  <div class="box"><div class="k">Mejor Vuelta</div><div class="v">%s</div></div>
  <div class="box"><div class="k">Velocidad Máxima</div><div class="v">%s KM/H</div></div>
</div>
<div class="box"><div class="k">Sectores Oficiales GP</div><div class="v">%s</div></div>
<p style="margin-top:18px;font-size:12px;color:#94a3b8">PARCIALES Y RÉCORDS DEL CIRCUITO</p>
<pre>%s\n\n%s</pre>
</div></body></html>""" % [
		d_lic,
		str(_last_finish_data.get("driver", driver_name)),
		str(_last_finish_data.get("rank", 1)),
		str(_last_finish_data.get("grade", "S")),
		str(_last_finish_data.get("track", "APEX GP")),
		str(_last_finish_data.get("total_time", "00:00.0")),
		str(_last_finish_data.get("best_lap", "--:--.-")),
		str(_last_finish_data.get("top_speed", 0)),
		"  |  ".join(sec_arr),
		str(_last_finish_data.get("splits", "Sin parciales registrados.")),
		_format_records()
	]
	var f := FileAccess.open(fname, FileAccess.WRITE)
	if f:
		f.store_string(html)
		f.close()
		var abs_p: String = ProjectSettings.globalize_path(fname)
		show_event_banner("REPORTE HTML GUARDADO EN: %s" % fname, Color(0.24, 0.94, 0.54))
		if not OS.has_feature("web"):
			OS.shell_open(abs_p)
	else:
		show_event_banner("ERROR AL EXPORTAR REPORTE HTML", Color(1.0, 0.30, 0.28))

func set_minimap_track(pts: PackedVector2Array, d_name: String = "Costa Dorada · Avenida", sc_paths: Array[PackedVector2Array] = []) -> void:
	if _minimap and _minimap.has_method("set_track_points"):
		_minimap.district_name = d_name
		_minimap.shortcut_paths = sc_paths
		_minimap.set_track_points(pts)

func show_countdown(text_str: String, col: Color) -> void:
	if not _countdown_panel or not _countdown_lbl:
		return
	var is_vis: bool = not text_str.is_empty()
	_countdown_panel.visible = is_vis
	if not is_vis:
		return
	_countdown_lbl.text = text_str
	_countdown_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0) if text_str != "¡YA!" else Color(0.20, 1.0, 0.52))
	var panel_sb := _countdown_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if panel_sb:
		panel_sb.border_color = Color(col.r, col.g, col.b, 0.98)
	var lit_count: int = 0
	var is_go: bool = (text_str == "¡YA!" or text_str == "GO!")
	if text_str == "3":
		lit_count = 2
	elif text_str == "2":
		lit_count = 4
	elif text_str == "1":
		lit_count = 5
	elif is_go:
		lit_count = 5
	for i in range(_countdown_lights.size()):
		var lsb := _countdown_lights[i].get_theme_stylebox("panel") as StyleBoxFlat
		if not lsb:
			continue
		if is_go:
			lsb.bg_color = Color(0.16, 0.96, 0.44, 1.0)
			lsb.border_color = Color(0.75, 1.0, 0.85, 1.0)
		elif i < lit_count:
			lsb.bg_color = Color(0.96, 0.16, 0.16, 1.0)
			lsb.border_color = Color(1.0, 0.65, 0.65, 1.0)
		else:
			lsb.bg_color = Color(0.14, 0.16, 0.20, 0.95)
			lsb.border_color = Color(0.32, 0.36, 0.44, 0.85)
	if _countdown_sub_lbl:
		if is_go:
			_countdown_sub_lbl.text = "LARGADA OFICIAL  ·  ¡ACELERA A FONDO!"
			_countdown_sub_lbl.add_theme_color_override("font_color", Color(0.34, 1.0, 0.62, 1.0))
		else:
			_countdown_sub_lbl.text = "SECUENCIA DE LARGADA  ·  PREPÁRATE"
			_countdown_sub_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92, 0.96))

func update_telemetry(pos_rank: int, total_cars: int, lap: int, total_laps: int, elapsed: float, best_lap: float, kmh: int, gear: int, nitro_val: float, drifting: bool, boosting: bool, slipstreaming: bool, drift_pts: int, drift_chain: int, p_world: Vector3, p_yaw: float, thr_in: float, brk_in: float, str_in: float, rivals: Array, combo_mult: int = 1, gap_txt: String = "") -> void:
	if _pos_lbl: _pos_lbl.text = "POS %d / %d" % [pos_rank, total_cars]
	if _lap_lbl: _lap_lbl.text = "VUELTA %d/%d" % [mini(lap, total_laps), total_laps]
	if _time_lbl:
		_time_lbl.text = "TIEMPO  %02d:%04.1f%s" % [int(elapsed / 60.0), fmod(elapsed, 60.0), ("   |   " + gap_txt) if not gap_txt.is_empty() else ""]
	if _best_lap_lbl and best_lap < 9000.0:
		_best_lap_lbl.text = "MEJOR VUELTA  %02d:%04.1f" % [int(best_lap / 60.0), fmod(best_lap, 60.0)]
	if _drift_score_lbl:
		if combo_mult > 1:
			_drift_score_lbl.text = "$%d  ·  COMBO x%d" % [drift_pts * 5, combo_mult]
			_drift_score_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.20))
		else:
			_drift_score_lbl.text = "$%d" % (drift_pts * 5)
			_drift_score_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))
	if _fps_lbl:
		_fps_lbl.text = "%d FPS" % int(Engine.get_frames_per_second())
	if _tacho and _tacho.has_method("set_values"):
		var rpm_val: float = clampf(fmod(float(kmh), 60.0) / 60.0 * 0.85 + 0.15, 0.10, 1.0)
		if kmh < 5:
			rpm_val = 0.08
		_tacho.set_values(kmh, gear, rpm_val, nitro_val, boosting, thr_in, brk_in, str_in, drifting)

	if _nitro_bar:
		_nitro_bar.value = nitro_val
	if _nitro_status_lbl:
		var npct: int = int(round(nitro_val))
		if boosting:
			_nitro_status_lbl.text = "N2O ACTIVO  ·  %d%%" % npct
			_nitro_status_lbl.add_theme_color_override("font_color", Color(0.32, 0.90, 1.0))
		elif npct >= 20:
			_nitro_status_lbl.text = "N2O %d%%  ·  PULSA [INTRO]" % npct
			_nitro_status_lbl.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
		else:
			_nitro_status_lbl.text = "RECARGANDO N2O  ·  %d%%" % npct
			_nitro_status_lbl.add_theme_color_override("font_color", Color(0.62, 0.66, 0.72))

	var target_lines: float = clampf((float(kmh) - 220.0) / 150.0, 0.0, 1.0)
	if boosting:
		target_lines = maxf(target_lines, 0.76)
	_speed_intensity = lerpf(_speed_intensity, target_lines, 0.18)
	_nitro_fx = lerpf(_nitro_fx, 1.0 if boosting else 0.0, 0.16)
	# Avoid full-screen 1080p CanvasItem redraws at >220 km/h (prevents high-speed stutter!)
	if _post_mat and _post_rect and _post_rect.visible:
		_post_mat.set_shader_parameter("speed_amount", _speed_intensity)
		_post_mat.set_shader_parameter("nitro_amount", _nitro_fx)

	if _drift_lbl:
		if boosting:
			_drift_lbl.text = "NITRO OVERDRIVE  ·  %d KM/H" % kmh
			_drift_lbl.add_theme_color_override("font_color", Color(0.32, 0.90, 1.0))
			_drift_lbl.visible = true
		elif slipstreaming:
			_drift_lbl.text = "REBUFO ACTIVO  ·  +VELOCIDAD"
			_drift_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
			_drift_lbl.visible = true
		elif drifting:
			_drift_lbl.text = "DRIFT  +$%d" % (drift_chain * 5)
			_drift_lbl.add_theme_color_override("font_color", Color(0.94, 0.78, 0.32))
			_drift_lbl.visible = true
		else:
			_drift_lbl.visible = false

	if _minimap and _minimap.has_method("update_cars"):
		_minimap.update_cars(p_world, rivals, p_yaw)

func show_finish(rank: int, total_time: float, best_lap: float, top_speed: int, drift_cash: int, chassis_hp: float = 100.0, cup_info: String = "", show_next_round: bool = false, telemetry_splits: String = "") -> void:
	_speed_intensity = 0.0
	_nitro_fx = 0.0
	if _post_mat:
		_post_mat.set_shader_parameter("speed_amount", 0.0)
		_post_mat.set_shader_parameter("nitro_amount", 0.0)
	if _speed_overlay and not OS.has_feature("web"):
		_speed_overlay.queue_redraw()
	set_wrong_way(false)
	_save_record(driver_name, rank, total_time)

	if _next_cup_btn:
		_next_cup_btn.visible = show_next_round

	# Calculate Official Olympiad Motorsport Driving Grade (S+ / S / A / B / C)!
	var score_pts: int = (40 if rank == 1 else (25 if rank == 2 else 12)) + mini(25, int(top_speed / 14)) + mini(20, int(drift_cash / 150)) + int(chassis_hp * 0.15)
	var grade: String = "S+" if score_pts >= 88 else ("S" if score_pts >= 76 else ("A" if score_pts >= 62 else ("B" if score_pts >= 46 else "C")))

	var header: String = "1° LUGAR  ·  VICTORIA  ·  RANGO %s" % grade if rank == 1 else ("%d° LUGAR  ·  CLASIFICACIÓN  ·  RANGO %s" % [rank, grade])
	if _finish_title_lbl:
		_finish_title_lbl.text = header

	var m: int = int(total_time / 60.0)
	var s: float = fmod(total_time, 60.0)
	var best_str: String = "%02d:%04.1f" % [int(best_lap / 60.0), fmod(best_lap, 60.0)] if best_lap < 9000.0 else "--:--.-"
	var cup_line: String = ("\n" + cup_info) if not cup_info.is_empty() else ""
	var tele_line: String = ("\n" + telemetry_splits) if not telemetry_splits.is_empty() else ""
	var tot_str: String = "%02d:%04.1f" % [m, s]
	_last_finish_data = {
		"driver": driver_name,
		"rank": rank,
		"grade": grade,
		"track": str(_minimap.district_name) if (_minimap and "district_name" in _minimap) else "APEX GP",
		"total_time": tot_str,
		"best_lap": best_str,
		"top_speed": top_speed,
		"splits": telemetry_splits if not telemetry_splits.is_empty() else cup_info
	}
	_refresh_driver_license_header()
	_finish_stats_lbl.text = "PILOTO: %s   |   RANGO OFICIAL: %s   |   LICENCIA: %s\nTIEMPO TOTAL: %s   |   MEJOR VUELTA: %s\nVELOCIDAD MÁXIMA: %d KM/H   |   BONO ESTILO: $%d%s%s\n\n%s" % [
		driver_name, grade, _get_driver_license_title(), tot_str, best_str, top_speed, drift_cash, cup_line, tele_line, _format_records()
	]
	_finish_panel.visible = true

func _load_records() -> Array:
	if not FileAccess.file_exists(RECORDS_PATH):
		return []
	var f := FileAccess.open(RECORDS_PATH, FileAccess.READ)
	if not f:
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Array else []

func _get_track_medal(trk_id: int) -> String:
	var arr: Array = _load_records()
	var best_t: float = 9999.0
	var any_win: bool = false
	for r in arr:
		if r is Dictionary and int(r.get("track", 0)) == trk_id:
			var ts: float = float(r.get("time", 9999.0))
			if ts < best_t:
				best_t = ts
			if int(r.get("rank", 9)) == 1:
				any_win = true
	if best_t <= 72.0:
		return "ORO"
	elif best_t <= 96.0:
		return "PLATA"
	elif best_t < 9000.0 or any_win:
		return "BRONCE"
	return ""

func _refresh_track_medals_ui() -> void:
	var base_names: Array[String] = ["COSTA DORADA · AVENIDA", "NEO DISTRITO · AUTOPISTA", "RIVIERA · CIRCUITO GP"]
	for ti in range(mini(_trk_btns.size(), 3)):
		var med: String = _get_track_medal(ti)
		_trk_btns[ti].text = ("%s [%s]" % [base_names[ti], med]) if not med.is_empty() else base_names[ti]

func _save_record(d_name: String, rank: int, t_sec: float) -> void:
	var arr: Array = _load_records()
	arr.append({"driver": d_name, "rank": rank, "time": t_sec, "track": selected_track})
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("time", 999.0)) < float(b.get("time", 999.0))
	)
	if arr.size() > 15:
		arr = arr.slice(0, 15)
	var f := FileAccess.open(RECORDS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(arr, "\t"))
		f.close()
	_refresh_track_medals_ui()

func _format_records() -> String:
	var arr: Array = _load_records()
	var city_names: Array[String] = ["COSTA DORADA · AVENIDA", "NEO DISTRITO · AUTOPISTA", "RIVIERA · CIRCUITO GP"]
	var cname: String = city_names[selected_track % 3]
	var filtered: Array = []
	for r in arr:
		if r is Dictionary and int(r.get("track", 0)) == selected_track:
			filtered.append(r)
	if filtered.is_empty():
		return "RÉCORDS DE %s: SIN REGISTROS  (ORO <= 01:12 · PLATA <= 01:36)" % cname
	var med: String = _get_track_medal(selected_track)
	var out: String = "MEJORES TIEMPOS · %s%s:\n" % [cname, ("  [MEDALLA %s]" % med) if not med.is_empty() else ""]
	var lim: int = mini(filtered.size(), 5)
	for i in range(lim):
		var r: Dictionary = filtered[i]
		var ts: float = float(r.get("time", 0.0))
		out += "0%d.  %s  —  %02d:%04.1f  (P%d)\n" % [i + 1, str(r.get("driver", "PILOTO")), int(ts / 60.0), fmod(ts, 60.0), int(r.get("rank", 1))]
	return out.strip_edges()

# ============================================================
# CONTROLES TÁCTILES REALISTAS DE SUPERDEPORTIVO (FLECHAS + PEDALES GT3 DE ALUMINIO)
# ============================================================
var _touch_root: Control = null
var _touch_state: Dictionary = {"left": false, "right": false, "gas": false, "brake": false, "nitro": false, "drift": false}
var _touch_steer_analog: float = 0.0
var _touch_auto_gas: bool = false
var _steer_finger_id: int = -1
var _steer_pad: Control = null
var _pad_fingers: Dictionary = {} # key_name -> Array[int] active touch finger IDs
var _pad_controls: Dictionary = {} # key_name -> Control to queue_redraw on press/release

func _emit_touch_state() -> void:
	touch_input_changed.emit(
		bool(_touch_state["left"]),
		bool(_touch_state["right"]),
		bool(_touch_state["gas"]),
		bool(_touch_state["brake"]),
		bool(_touch_state["nitro"]),
		bool(_touch_state["drift"]),
		_touch_steer_analog,
		_touch_auto_gas
	)

func _set_pad_finger(key_name: String, finger_id: int, pressed: bool) -> void:
	if not _pad_fingers.has(key_name):
		_pad_fingers[key_name] = []
	var arr: Array = _pad_fingers[key_name]
	if pressed:
		if not arr.has(finger_id):
			arr.append(finger_id)
	else:
		arr.erase(finger_id)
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
		if _pad_fingers.has(key_name) and (_pad_fingers[key_name] as Array).has(-100):
			_set_pad_finger(key_name, -100, false)
	)

func _make_steer_arrow_pad(is_left: bool, key_name: String, al: float, ar: float, at: float, ab: float) -> Control:
	var ctrl := Control.new()
	ctrl.name = "SteerLeftArrow" if is_left else "SteerRightArrow"
	ctrl.anchor_left = al; ctrl.anchor_right = ar
	ctrl.anchor_top = at; ctrl.anchor_bottom = ab
	ctrl.offset_left = 0; ctrl.offset_right = 0; ctrl.offset_top = 0; ctrl.offset_bottom = 0
	ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	_attach_multitouch(ctrl, key_name)
	ctrl.draw.connect(func():
		var sz: Vector2 = ctrl.size
		if sz.x < 12.0 or sz.y < 12.0:
			return
		var pressed: bool = bool(_touch_state.get(key_name, false))
		var press_y: float = 4.0 if pressed else 0.0
		var m: float = 3.0
		var cut: float = minf(sz.x, sz.y) * 0.16
		var x0: float = m
		var y0: float = m + press_y
		var x1: float = sz.x - m
		var y1: float = sz.y - m - (2.0 if pressed else 5.0)
		var poly := PackedVector2Array([
			Vector2(x0 + cut, y0), Vector2(x1 - cut, y0),
			Vector2(x1, y0 + cut), Vector2(x1, y1 - cut),
			Vector2(x1 - cut, y1), Vector2(x0 + cut, y1),
			Vector2(x0, y1 - cut), Vector2(x0, y0 + cut),
		])
		# Sombra 3D proyectada
		if not pressed:
			var sh_poly := PackedVector2Array()
			for p in poly:
				sh_poly.append(p + Vector2(0.0, 5.0))
			ctrl.draw_colored_polygon(sh_poly, Color(0.0, 0.0, 0.0, 0.55))
		# Cuerpo carbono oscuro con brillo metálico al pulsar
		var bg_col := Color(0.08, 0.30, 0.48, 0.92) if pressed else Color(0.07, 0.09, 0.13, 0.84)
		ctrl.draw_colored_polygon(poly, bg_col)
		# Reflejo superior tipo cristal/metal
		var gloss := PackedVector2Array([
			Vector2(x0 + cut, y0 + 2.0), Vector2(x1 - cut, y0 + 2.0),
			Vector2(x1 - 2.0, y0 + cut), Vector2(x1 - 2.0, y0 + (y1 - y0) * 0.36),
			Vector2(x0 + 2.0, y0 + (y1 - y0) * 0.36), Vector2(x0 + 2.0, y0 + cut),
		])
		ctrl.draw_colored_polygon(gloss, Color(0.88, 0.95, 1.0, 0.18 if pressed else 0.10))
		# Borde metálico biselado + halo LED cian
		var rim_col := Color(0.26, 0.94, 1.0, 1.0) if pressed else Color(0.66, 0.76, 0.88, 0.82)
		var closed := PackedVector2Array(poly)
		closed.append(poly[0])
		ctrl.draw_polyline(closed, rim_col, 3.0 if pressed else 2.2, true)
		# Barra LED superior indicadora
		var led_w: float = (x1 - x0) * 0.44
		var led_x: float = x0 + ((x1 - x0) - led_w) * 0.5
		ctrl.draw_rect(Rect2(Vector2(led_x, y0 + 6.0), Vector2(led_w, 4.0)), Color(0.22, 0.96, 1.0, 1.0) if pressed else Color(0.24, 0.62, 0.86, 0.60), true)
		# Flecha vectorial deportiva con doble chevron
		var cx: float = (x0 + x1) * 0.5
		var cy: float = (y0 + y1) * 0.52
		var aw: float = minf(x1 - x0, y1 - y0) * 0.30
		var ah: float = minf(x1 - x0, y1 - y0) * 0.27
		var dir_x: float = -1.0 if is_left else 1.0
		var arrow_pts := PackedVector2Array([
			Vector2(cx + dir_x * aw * 1.05, cy),
			Vector2(cx - dir_x * aw * 0.08, cy - ah),
			Vector2(cx - dir_x * aw * 0.08, cy - ah * 0.42),
			Vector2(cx - dir_x * aw * 0.95, cy - ah * 0.42),
			Vector2(cx - dir_x * aw * 0.95, cy + ah * 0.42),
			Vector2(cx - dir_x * aw * 0.08, cy + ah * 0.42),
			Vector2(cx - dir_x * aw * 0.08, cy + ah),
		])
		var arrow_col := Color(1.0, 1.0, 1.0, 1.0) if pressed else Color(0.90, 0.95, 1.0, 0.94)
		ctrl.draw_colored_polygon(arrow_pts, arrow_col)
		# Etiqueta sutil inferior
		var fnt: Font = AAAType.get_bold_font()
		ctrl.draw_string(fnt, Vector2(x0, y1 - 7.0), "IZQ" if is_left else "DER", HORIZONTAL_ALIGNMENT_CENTER, x1 - x0, 11, rim_col)
	)
	return ctrl

func _make_car_pedal(is_gas: bool, key_name: String, al: float, ar: float, at: float, ab: float) -> Control:
	var ctrl := Control.new()
	ctrl.name = "RealGasPedal" if is_gas else "RealBrakePedal"
	ctrl.anchor_left = al; ctrl.anchor_right = ar
	ctrl.anchor_top = at; ctrl.anchor_bottom = ab
	ctrl.offset_left = 0; ctrl.offset_right = 0; ctrl.offset_top = 0; ctrl.offset_bottom = 0
	ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	_attach_multitouch(ctrl, key_name)
	ctrl.draw.connect(func():
		var sz: Vector2 = ctrl.size
		if sz.x < 14.0 or sz.y < 14.0:
			return
		var pressed: bool = bool(_touch_state.get(key_name, false))
		var press_shift: float = 7.0 if pressed else 0.0
		var accent: Color = Color(0.16, 0.96, 0.56, 1.0) if is_gas else Color(1.0, 0.22, 0.26, 1.0)

		# Brazo metálico articulado superior (igual a pedales deportivos reales)
		var arm_w: float = sz.x * 0.22
		var arm_x: float = (sz.x - arm_w) * 0.5
		ctrl.draw_rect(Rect2(Vector2(arm_x, 0.0), Vector2(arm_w, sz.y * 0.16 + press_shift)), Color(0.16, 0.19, 0.24, 0.94), true)
		ctrl.draw_rect(Rect2(Vector2(arm_x + 2.0, 0.0), Vector2(arm_w * 0.36, sz.y * 0.16 + press_shift)), Color(0.76, 0.82, 0.90, 0.52), true)

		# Silueta trapezoidal realista (más ancha arriba, ligeramente estilizada abajo)
		var top_y: float = sz.y * 0.10 + press_shift
		var bot_y: float = sz.y - (2.0 if pressed else 6.0)
		var top_inset: float = sz.x * (0.08 if is_gas else 0.03)
		var bot_inset: float = sz.x * (0.16 if is_gas else 0.10)
		var outer_poly := PackedVector2Array([
			Vector2(top_inset, top_y),
			Vector2(sz.x - top_inset, top_y),
			Vector2(sz.x - bot_inset, bot_y),
			Vector2(bot_inset, bot_y),
		])

		# Sombra 3D realista debajo del pedal
		if not pressed:
			var sh_p := PackedVector2Array()
			for p in outer_poly:
				sh_p.append(p + Vector2(3.0, 6.0))
			ctrl.draw_colored_polygon(sh_p, Color(0.0, 0.0, 0.0, 0.60))

		# Base negra de goma antideslizante + placa interior de aluminio cepillado GT3
		ctrl.draw_colored_polygon(outer_poly, Color(0.09, 0.10, 0.13, 0.95))
		var inner_poly := PackedVector2Array([
			Vector2(top_inset + 4.5, top_y + 4.5),
			Vector2(sz.x - top_inset - 4.5, top_y + 4.5),
			Vector2(sz.x - bot_inset - 4.5, bot_y - 4.5),
			Vector2(bot_inset + 4.5, bot_y - 4.5),
		])
		var metal_col := Color(0.70, 0.76, 0.84, 0.96) if not pressed else Color(0.50, 0.58, 0.68, 0.98)
		ctrl.draw_colored_polygon(inner_poly, metal_col)
		# Brillo especular diagonal de aluminio cepillado
		var sheen := PackedVector2Array([
			inner_poly[0],
			Vector2(lerpf(inner_poly[0].x, inner_poly[1].x, 0.48), inner_poly[0].y),
			Vector2(lerpf(inner_poly[3].x, inner_poly[2].x, 0.34), inner_poly[3].y),
			inner_poly[3],
		])
		ctrl.draw_colored_polygon(sheen, Color(0.96, 0.98, 1.0, 0.28))

		# Contorno metálico / LED luminoso al pisar
		var rim := PackedVector2Array(outer_poly)
		rim.append(outer_poly[0])
		ctrl.draw_polyline(rim, accent if pressed else Color(0.88, 0.92, 0.98, 0.85), 3.2 if pressed else 2.2, true)

		# Barra LED superior (verde al acelerar, rojo al frenar)
		var led_l: float = top_inset + 10.0
		var led_w: float = (sz.x - top_inset * 2.0) - 20.0
		ctrl.draw_rect(Rect2(Vector2(led_l, top_y + 8.0), Vector2(maxf(led_w, 10.0), 5.0)), accent if pressed else Color(accent.r, accent.g, accent.b, 0.58), true)

		# Remaches metálicos en las 4 esquinas del pedal
		for rp in [
			inner_poly[0] + Vector2(6.0, 12.0),
			inner_poly[1] + Vector2(-6.0, 12.0),
			inner_poly[2] + Vector2(-6.0, -20.0),
			inner_poly[3] + Vector2(6.0, -20.0),
		]:
			ctrl.draw_circle(rp, 2.3, Color(0.18, 0.21, 0.26, 0.95))
			ctrl.draw_arc(rp, 2.3, 0.0, TAU, 10, Color(0.95, 0.97, 1.0, 0.70), 1.0, true)

		# Tacos de goma antideslizantes y perforaciones deportivas GT3
		var rows: int = 5 if is_gas else 3
		var start_y: float = top_y + 22.0
		var usable_h: float = maxf((bot_y - 28.0) - start_y, 24.0)
		var step_y: float = usable_h / float(rows)
		for i in range(rows):
			var frac: float = (float(i) + 0.35) / float(rows)
			var ry: float = start_y + float(i) * step_y + step_y * 0.28
			var lx: float = lerpf(top_inset + 11.0, bot_inset + 11.0, frac)
			var rx: float = lerpf(sz.x - top_inset - 11.0, sz.x - bot_inset - 11.0, frac)
			# Banda de goma negra antideslizante con brillo sutil
			ctrl.draw_rect(Rect2(Vector2(lx, ry - 3.5), Vector2(maxf(rx - lx, 10.0), 7.0)), Color(0.08, 0.10, 0.13, 0.94), true)
			ctrl.draw_rect(Rect2(Vector2(lx + 2.0, ry - 3.5), Vector2(maxf(rx - lx - 4.0, 6.0), 1.6)), Color(0.42, 0.48, 0.56, 0.55), true)
			# Orificios metálicos perforados entre bandas
			var cols: int = 2 if is_gas else 3
			var hy: float = ry + step_y * 0.46
			if hy < bot_y - 26.0:
				for c_idx in range(cols):
					var hx: float = lerpf(lx, rx, float(c_idx + 1) / float(cols + 1))
					ctrl.draw_circle(Vector2(hx, hy), 3.6, Color(0.10, 0.12, 0.16, 0.96))
					ctrl.draw_arc(Vector2(hx, hy), 3.6, 0.0, TAU, 12, Color(0.92, 0.96, 1.0, 0.65), 1.1, true)

		# Etiqueta clara en la base del pedal
		var lbl_txt: String = "ACELERAR" if is_gas else "FRENAR"
		var fnt: Font = AAAType.get_bold_font()
		var txt_col := accent if pressed else Color(0.06, 0.08, 0.12, 0.98)
		ctrl.draw_string(fnt, Vector2(bot_inset, bot_y - 9.0), lbl_txt, HORIZONTAL_ALIGNMENT_CENTER, maxf(sz.x - bot_inset * 2.0, 20.0), 11, txt_col)
	)
	return ctrl

func _make_ps5_pad(label_txt: String, sub_txt: String, accent: Color, key_name: String, al: float, ar: float, at: float, ab: float, is_circle: bool = false, is_trigger: bool = false, on_click_cb: Callable = Callable()) -> Button:
	var btn := Button.new()
	btn.text = label_txt if sub_txt.is_empty() else ("%s\n%s" % [label_txt, sub_txt])
	btn.focus_mode = Control.FOCUS_NONE
	btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	btn.anchor_left = al; btn.anchor_right = ar
	btn.anchor_top = at; btn.anchor_bottom = ab
	btn.offset_left = 0; btn.offset_right = 0; btn.offset_top = 0; btn.offset_bottom = 0
	btn.add_theme_font_override("font", AAAType.get_bold_font())
	btn.add_theme_font_size_override("font_size", 20 if not sub_txt.is_empty() else 22)
	btn.add_theme_color_override("font_color", Color(0.97, 0.99, 1.0))

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.13, 0.88)
	sb.border_width_left = 3; sb.border_width_right = 3
	sb.border_width_top = 3; sb.border_width_bottom = 4
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.96)
	var rad: int = 20 if is_circle else 14
	sb.corner_radius_top_left = rad; sb.corner_radius_top_right = rad
	sb.corner_radius_bottom_left = rad; sb.corner_radius_bottom_right = rad
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.34)
	sb.shadow_size = 9
	sb.content_margin_left = 8; sb.content_margin_right = 8
	sb.content_margin_top = 6; sb.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)

	var sb_p := sb.duplicate() as StyleBoxFlat
	sb_p.bg_color = Color(accent.r, accent.g, accent.b, 0.55)
	sb_p.border_color = Color(1.0, 1.0, 1.0, 1.0)
	sb_p.shadow_size = 14
	btn.add_theme_stylebox_override("pressed", sb_p)

	if on_click_cb.is_valid():
		btn.pressed.connect(on_click_cb)
	elif not key_name.is_empty():
		btn.button_down.connect(func():
			_set_pad_finger(key_name, -100, true)
		)
		btn.button_up.connect(func():
			_set_pad_finger(key_name, -100, false)
		)
		btn.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventScreenTouch:
				var te := ev as InputEventScreenTouch
				_set_pad_finger(key_name, te.index, te.pressed)
		)
	return btn

func _build_mobile_touch_controls() -> void:
	var show_by_default: bool = DisplayServer.is_touchscreen_available()
	var show_toggle_bar: bool = OS.has_feature("web") or show_by_default
	_touch_root = Control.new()
	_touch_root.name = "MobileTouchControls"
	_touch_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_root.z_index = 50
	_touch_root.visible = show_by_default
	_hud_root.add_child(_touch_root)

	var ps_blue := Color(0.20, 0.82, 1.0, 0.96)
	var ps_amb  := Color(1.0, 0.68, 0.18, 0.96)
	var ps_grn  := Color(0.22, 0.92, 0.62, 0.95)
	var ps_wht  := Color(0.86, 0.90, 0.96, 0.92)

	# === LADO IZQUIERDO: FLECHAS DE DIRECCIÓN DEPORTIVAS (◀ IZQUIERDA · DERECHA ▶) ===
	_touch_root.add_child(_make_steer_arrow_pad(true,  "left",  0.025, 0.145, 0.72, 0.94))
	_touch_root.add_child(_make_steer_arrow_pad(false, "right", 0.160, 0.280, 0.72, 0.94))

	# === LADO DERECHO: PEDALES REALISTAS GT3 (FRENO A LA IZQ · ACELERADOR LARGO A LA DER) ===
	_touch_root.add_child(_make_car_pedal(false, "brake", 0.735, 0.840, 0.73, 0.95))
	_touch_root.add_child(_make_car_pedal(true,  "gas",   0.858, 0.972, 0.61, 0.95))

	# === BOTONES SECUNDARIOS GRANDES, CLAROS Y ESPECÍFICOS ===
	_touch_root.add_child(_make_ps5_pad("TURBO",   "NITRO",      ps_blue, "nitro", 0.835, 0.975, 0.44, 0.58, true, false))
	_touch_root.add_child(_make_ps5_pad("DERRAPE", "FRENO MANO", ps_amb,  "drift", 0.675, 0.820, 0.55, 0.69, true, false))
	_touch_root.add_child(_make_ps5_pad("CAMBIAR", "CÁMARA",     ps_wht,  "",      0.020, 0.155, 0.56, 0.69, false, false, func(): touch_cam_requested.emit()))
	_touch_root.add_child(_make_ps5_pad("VOLVER",  "A PISTA",    ps_wht,  "",      0.168, 0.305, 0.56, 0.69, false, false, func(): touch_reset_requested.emit()))

	# === BARRA SUPERIOR DE CONTROLES (GRANDE Y CLARA) ===
	var top_bar := HBoxContainer.new()
	top_bar.anchor_left = 1.0; top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0; top_bar.anchor_bottom = 0.0
	top_bar.offset_left = -650; top_bar.offset_right = -18
	top_bar.offset_top = 70; top_bar.offset_bottom = 118
	top_bar.alignment = BoxContainer.ALIGNMENT_END
	top_bar.add_theme_constant_override("separation", 10)
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	top_bar.z_index = 51
	top_bar.visible = show_toggle_bar
	_hud_root.add_child(top_bar)

	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(0.07, 0.09, 0.14, 0.90)
	pill_sb.border_width_left = 2; pill_sb.border_width_right = 2
	pill_sb.border_width_top = 2; pill_sb.border_width_bottom = 3
	pill_sb.border_color = ps_wht
	pill_sb.corner_radius_top_left = 12; pill_sb.corner_radius_top_right = 12
	pill_sb.corner_radius_bottom_left = 12; pill_sb.corner_radius_bottom_right = 12
	pill_sb.content_margin_left = 14; pill_sb.content_margin_right = 14
	pill_sb.content_margin_top = 6; pill_sb.content_margin_bottom = 6

	var pill_on := pill_sb.duplicate() as StyleBoxFlat
	pill_on.bg_color = Color(0.10, 0.44, 0.24, 0.95)
	pill_on.border_color = ps_grn

	var b_auto := Button.new()
	b_auto.text = "AUTO-ACELERAR: OFF"
	b_auto.focus_mode = Control.FOCUS_NONE
	b_auto.visible = show_by_default
	b_auto.add_theme_font_override("font", AAAType.get_bold_font())
	b_auto.add_theme_font_size_override("font_size", 17)
	b_auto.add_theme_stylebox_override("normal", pill_sb)
	b_auto.add_theme_stylebox_override("hover", pill_sb)
	b_auto.add_theme_stylebox_override("pressed", pill_on)
	b_auto.pressed.connect(func():
		_touch_auto_gas = not _touch_auto_gas
		b_auto.text = "AUTO-ACELERAR: ON" if _touch_auto_gas else "AUTO-ACELERAR: OFF"
		b_auto.add_theme_stylebox_override("normal", pill_on if _touch_auto_gas else pill_sb)
		b_auto.add_theme_stylebox_override("hover", pill_on if _touch_auto_gas else pill_sb)
		_emit_touch_state()
	)
	top_bar.add_child(b_auto)

	var b_pause := Button.new()
	b_pause.text = "PAUSA  II"
	b_pause.focus_mode = Control.FOCUS_NONE
	b_pause.visible = show_by_default
	b_pause.add_theme_font_override("font", AAAType.get_bold_font())
	b_pause.add_theme_font_size_override("font_size", 17)
	b_pause.add_theme_stylebox_override("normal", pill_sb)
	b_pause.add_theme_stylebox_override("hover", pill_sb)
	b_pause.add_theme_stylebox_override("pressed", pill_on)
	b_pause.pressed.connect(func(): touch_pause_requested.emit())
	top_bar.add_child(b_pause)

	var b_tog := Button.new()
	b_tog.text = "CONTROLES: ON" if show_by_default else "CONTROLES: OFF"
	b_tog.focus_mode = Control.FOCUS_NONE
	b_tog.add_theme_font_override("font", AAAType.get_bold_font())
	b_tog.add_theme_font_size_override("font_size", 17)
	b_tog.add_theme_stylebox_override("normal", pill_on if show_by_default else pill_sb)
	b_tog.add_theme_stylebox_override("hover", pill_on if show_by_default else pill_sb)
	b_tog.add_theme_stylebox_override("pressed", pill_on)
	b_tog.pressed.connect(func():
		if _touch_root:
			_touch_root.visible = not _touch_root.visible
			var is_on: bool = _touch_root.visible
			b_auto.visible = is_on
			b_pause.visible = is_on
			b_tog.text = "CONTROLES: ON" if is_on else "CONTROLES: OFF"
			b_tog.add_theme_stylebox_override("normal", pill_on if is_on else pill_sb)
			b_tog.add_theme_stylebox_override("hover", pill_on if is_on else pill_sb)
	)
	top_bar.add_child(b_tog)

func _apply_responsive_layout() -> void:
	var vp := get_viewport()
	if not vp:
		return
	var sz: Vector2 = vp.get_visible_rect().size
	var is_portrait: bool = sz.y > sz.x
	var is_mobile_landscape: bool = (not is_portrait) and (DisplayServer.is_touchscreen_available() or sz.y < 620.0 or sz.x < 960.0)
	if is_portrait:
		if _login_panel:
			_login_panel.anchor_left = 0.01; _login_panel.anchor_right = 0.99
			_login_panel.anchor_top = 0.01; _login_panel.anchor_bottom = 0.99
		if _garage_panel:
			_garage_panel.anchor_left = 0.01; _garage_panel.anchor_right = 0.99
			_garage_panel.anchor_top = 0.01; _garage_panel.anchor_bottom = 0.99
		if _finish_panel:
			_finish_panel.anchor_left = 0.02; _finish_panel.anchor_right = 0.98
			_finish_panel.anchor_top = 0.02; _finish_panel.anchor_bottom = 0.98
		if _pause_panel:
			_pause_panel.anchor_left = 0.06; _pause_panel.anchor_right = 0.94
			_pause_panel.anchor_top = 0.12; _pause_panel.anchor_bottom = 0.88
	elif is_mobile_landscape:
		if _login_panel:
			_login_panel.anchor_left = 0.01; _login_panel.anchor_right = 0.99
			_login_panel.anchor_top = 0.01; _login_panel.anchor_bottom = 0.99
		if _garage_panel:
			_garage_panel.anchor_left = 0.01; _garage_panel.anchor_right = 0.99
			_garage_panel.anchor_top = 0.01; _garage_panel.anchor_bottom = 0.99
		if _finish_panel:
			_finish_panel.anchor_left = 0.02; _finish_panel.anchor_right = 0.98
			_finish_panel.anchor_top = 0.02; _finish_panel.anchor_bottom = 0.98
		if _pause_panel:
			_pause_panel.anchor_left = 0.18; _pause_panel.anchor_right = 0.82
			_pause_panel.anchor_top = 0.08; _pause_panel.anchor_bottom = 0.92
	else:
		if _login_panel:
			_login_panel.anchor_left = 0.01; _login_panel.anchor_right = 0.72
			_login_panel.anchor_top = 0.01; _login_panel.anchor_bottom = 0.99
		if _garage_panel:
			_garage_panel.anchor_left = 0.01; _garage_panel.anchor_right = 0.72
			_garage_panel.anchor_top = 0.01; _garage_panel.anchor_bottom = 0.99
		if _finish_panel:
			_finish_panel.anchor_left = 0.12; _finish_panel.anchor_right = 0.88
			_finish_panel.anchor_top = 0.04; _finish_panel.anchor_bottom = 0.96
		if _pause_panel:
			_pause_panel.anchor_left = 0.34; _pause_panel.anchor_right = 0.66
			_pause_panel.anchor_top = 0.18; _pause_panel.anchor_bottom = 0.82
