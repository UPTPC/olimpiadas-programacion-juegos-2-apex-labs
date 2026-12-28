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
	["APEX GT3",            "Concept GT3 · Equilibrado",           86, 84, 85],
	["VALKYRIE V12",        "V12 Biturbo · Hypercar",              96, 89, 78],
	["STRADALE 458 RS",     "Track & Drift · V8 RS",               88, 92, 95],
	["TITAN 4x4 RALLY",     "Todo Terreno · Rey en Tierra",        89, 93, 96],
	["APEX F1 FORMULA",     "Monoplaza GP · Velocidad Máx",        98, 96, 97],
	["VENOM HYPER-X",       "Prototipo LMP1 · Le Mans",            98, 94, 93],
	["MUSTANG GT-R MUSCLE", "V8 Supercargado · Torque Brutal",     92, 95, 84],
	["CYBER BLADE EV",      "Hyper-EV · Aceleración Instantánea",  96, 100, 91],
	["DRIFT KING JDM",      "Widebody Tuner · Rey del Drift",      89, 93, 100],
	["PHANTOM BUGATTI W16", "Megacar W16 · Velocidad Absoluta",   100, 98, 90],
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
var gold_coins: int = 20
var vip_pass: bool = false
var ads_removed: bool = false
var daily_streak: int = 1
var last_daily_day: String = ""
var unlocked_cars: Array = [0]
var car_damage: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const CAR_PRICES_CASH: Array[int] = [0, 4500, 3200, 3800, 6500, 5500, 4200, 5800, 3600, 8500]
const CAR_PRICES_GOLD: Array[int] = [0, 25, 20, 22, 35, 30, 24, 32, 21, 45]
var _car_unlock_row: HBoxContainer = null
var _car_buy_cash_btn: Button = null
var _car_buy_gold_btn: Button = null
var _car_repair_row: HBoxContainer = null
var _car_repair_cash_btn: Button = null
var _car_repair_ad_btn: Button = null
var _car_status_lbl: Label = null
var _vip_wallet_lbl: Label = null
var _daily_reward_btn: Button = null
var _used_car_lbl: Label = null
var _used_car_buy_btn: Button = null
var _used_car_flip_btn: Button = null
var _owned_flip_car: Dictionary = {}
var _market_flip_offer: Dictionary = {}
var _double_ad_btn: Button = null
var _last_finish_cash: int = 0
var _finish_doubled: bool = false
var _ad_overlay: PanelContainer = null
var _ad_title_lbl: Label = null
var _ad_timer_lbl: Label = null
var _ad_bar: ProgressBar = null
var _ad_active: bool = false
var _ad_elapsed: float = 0.0
var _ad_placement: String = ""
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
var _turso_db: Node = null
var _turso_status_lbl: Label = null
var _garage_wallet_lbl: Label = null
var _garage_avatar: Control = null
var _race_avatar: Control = null
var _race_pilot_lbl: Label = null
var _races_played_count: int = 0
var _last_best_lap_sec: float = 0.0
var _update_btn: Button = null
var _ota_http: HTTPRequest = null
var _ota_busy: bool = false
var _ota_overlay: Control = null
var _ota_angle: float = 0.0
var _ota_pct: int = -1
var _ota_title: String = "ACTUALIZANDO"
var _ota_sub: String = "Conectando con el servidor..."
const OTA_PATCH_URL: String = "https://github.com/UPTPC/olimpiadas-programacion-juegos-2-apex-labs/releases/download/v1.0.0/apex_patch.pck"
const OTA_PATCH_TMP: String = "user://apex_patch_tmp.pck"
const OTA_PATCH_FINAL: String = "user://apex_patch.pck"
var _profile_hdr_lbl: Label = null
var _track_desc_lbl: Label = null
var _garage_map_canvas: Control = null
var _garage_map_pts: PackedVector2Array = PackedVector2Array()
var _garage_map_name: String = "COSTA DORADA"
var _garage_hide_btn: Button = null
var _garage_hidden_for_3d: bool = false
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
	# Animar anuncio recompensado AdMob (modo prueba 3s -> acredita premio real al instante)
	if _ad_active:
		_ad_elapsed += delta
		var ad_pct: float = clampf(_ad_elapsed / 3.0, 0.0, 1.0)
		if _ad_bar:
			_ad_bar.value = ad_pct * 100.0
		if _ad_timer_lbl:
			_ad_timer_lbl.text = "Recompensa lista en %ds..." % maxi(0, int(ceil(3.0 - _ad_elapsed)))
		if _ad_elapsed >= 3.0:
			_ad_active = false
			if _ad_overlay:
				_ad_overlay.visible = false
			_complete_rewarded_ad(_ad_placement)
	# Actualizar progreso y animar círculo giratorio profesional OTA
	if _ota_overlay and is_instance_valid(_ota_overlay) and _ota_overlay.visible:
		_ota_angle = fmod(_ota_angle + delta * 5.2, TAU)
		if _ota_busy and _ota_http and is_instance_valid(_ota_http):
			var dl_b: int = _ota_http.get_downloaded_bytes()
			var tot_b: int = _ota_http.get_body_size()
			if tot_b > 0:
				_ota_pct = clampi(int(float(dl_b) * 100.0 / float(tot_b)), 0, 100)
				_ota_title = "ACTUALIZANDO"
				_ota_sub = "Descargando %.1f / %.1f MB" % [float(dl_b) / 1048576.0, float(tot_b) / 1048576.0]
			elif dl_b > 0:
				_ota_pct = -1
				_ota_sub = "Descargando %.1f MB..." % (float(dl_b) / 1048576.0)
		_ota_overlay.queue_redraw()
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

	_turso_status_lbl = Label.new()
	_turso_status_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_turso_status_lbl.add_theme_font_size_override("font_size", 12)
	var t_script: Variant = load("res://turso_db.gd")
	if t_script is Script:
		_turso_db = (t_script as Script).new()
		add_child(_turso_db)
		if _turso_db.has_signal("auth_completed"):
			_turso_db.connect("auth_completed", _on_turso_auth_completed)
	if _turso_db and _turso_db.call("is_cloud_configured"):
		_turso_status_lbl.text = "● TURSO CLOUD CONECTADO  ·  v5.0.0"
		_turso_status_lbl.add_theme_color_override("font_color", Color(0.28, 0.96, 0.58))
	else:
		_turso_status_lbl.text = "● REGISTRO DE PILOTOS (TURSO LISTO)  ·  v5.0.0"
		_turso_status_lbl.add_theme_color_override("font_color", Color(0.36, 0.88, 1.0))
	vbox.add_child(_turso_status_lbl)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(sp)

	var auth_row := HBoxContainer.new()
	auth_row.add_theme_constant_override("separation", 12)
	vbox.add_child(auth_row)

	var login_btn := Button.new()
	login_btn.text = "INICIAR SESIÓN"
	login_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	login_btn.custom_minimum_size = Vector2(0, 48)
	login_btn.add_theme_font_size_override("font_size", 15)
	login_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.84, 0.12, 0.14, 1.0), Color(0.96, 0.26, 0.26, 1.0)))
	login_btn.add_theme_stylebox_override("hover", _make_pro_button_style(Color(0.95, 0.18, 0.18, 1.0), Color(1.0, 0.40, 0.40, 1.0)))
	login_btn.pressed.connect(func(): _submit_login(false, false))
	auth_row.add_child(login_btn)

	var reg_btn := Button.new()
	reg_btn.text = "CREAR CUENTA"
	reg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reg_btn.custom_minimum_size = Vector2(0, 48)
	reg_btn.add_theme_font_override("font", AAAType.get_bold_font())
	reg_btn.add_theme_font_size_override("font_size", 15)
	reg_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.08, 0.44, 0.28, 1.0), Color(0.26, 0.96, 0.62, 1.0), 3))
	reg_btn.add_theme_stylebox_override("hover", _make_pro_button_style(Color(0.12, 0.56, 0.36, 1.0), Color(0.40, 1.0, 0.72, 1.0), 3))
	reg_btn.add_theme_color_override("font_color", Color(0.96, 1.0, 0.98))
	reg_btn.pressed.connect(func(): _submit_login(false, true))
	auth_row.add_child(reg_btn)

	var guest_btn := Button.new()
	guest_btn.text = "ACCESO RÁPIDO (INVITADO)"
	guest_btn.custom_minimum_size = Vector2(0, 78)
	guest_btn.add_theme_font_size_override("font_size", 26)
	_style_subtle_button(guest_btn)
	guest_btn.pressed.connect(func(): _submit_login(true, false))
	vbox.add_child(guest_btn)

	_update_btn = Button.new()
	_update_btn.text = "ACTUALIZAR JUEGO (EN LÍNEA)"
	_update_btn.custom_minimum_size = Vector2(0, 72)
	_update_btn.add_theme_font_override("font", AAAType.get_bold_font())
	_update_btn.add_theme_font_size_override("font_size", 24)
	_update_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.06, 0.28, 0.44, 0.96), Color(0.20, 0.88, 1.0, 1.0), 3))
	_update_btn.add_theme_stylebox_override("hover", _make_pro_button_style(Color(0.10, 0.38, 0.58, 1.0), Color(0.36, 0.95, 1.0, 1.0), 3))
	_update_btn.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0))
	_update_btn.pressed.connect(_start_online_ota_update)
	vbox.add_child(_update_btn)

	# Escalar toda la pantalla de inicio de sesión al mismo tamaño gigante y legible que el Garaje
	_enlarge_garage_ui(_login_panel, brand)
	login_btn.custom_minimum_size.y = 84.0
	login_btn.add_theme_font_size_override("font_size", 26)
	reg_btn.custom_minimum_size.y = 84.0
	reg_btn.add_theme_font_size_override("font_size", 26)
	_update_btn.custom_minimum_size.y = 74.0
	_update_btn.add_theme_font_size_override("font_size", 24)
	_login_user_input.custom_minimum_size.y = 74.0
	_login_user_input.add_theme_font_size_override("font_size", 26)
	_login_pass_input.custom_minimum_size.y = 74.0
	_login_pass_input.add_theme_font_size_override("font_size", 26)

func _ensure_ota_spinner_overlay() -> void:
	if _ota_overlay and is_instance_valid(_ota_overlay):
		return
	_ota_overlay = Control.new()
	_ota_overlay.name = "ProOTASpinnerOverlay"
	_ota_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ota_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_ota_overlay.z_index = 250
	_ota_overlay.visible = false
	_ota_overlay.draw.connect(func():
		var sz: Vector2 = _ota_overlay.size
		if sz.x < 40.0 or sz.y < 40.0:
			return
		# Fondo oscuro elegante en lugar de pantalla negra vacía
		_ota_overlay.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.032, 0.042, 0.068, 0.96), true)
		var cx: float = sz.x * 0.5
		var cy: float = sz.y * 0.44
		var r: float = clampf(minf(sz.x, sz.y) * 0.11, 52.0, 92.0)

		# Anillo base metálico + aro giratorio cian + contragiro carmesí GP
		_ota_overlay.draw_arc(Vector2(cx, cy), r, 0.0, TAU, 48, Color(0.18, 0.24, 0.34, 0.72), 9.0, true)
		_ota_overlay.draw_arc(Vector2(cx, cy), r, _ota_angle, _ota_angle + PI * 1.35, 40, Color(0.18, 0.92, 1.0, 1.0), 9.5, true)
		_ota_overlay.draw_arc(Vector2(cx, cy), r - 15.0, -_ota_angle * 1.4, -_ota_angle * 1.4 + PI * 0.85, 32, Color(0.96, 0.18, 0.24, 0.92), 5.0, true)

		var f_title: Font = AAAType.get_title_font()
		var f_bold: Font = AAAType.get_bold_font()
		# Porcentaje nítido en el centro del círculo
		if _ota_pct >= 0:
			_ota_overlay.draw_string(f_title, Vector2(cx - r, cy + 12.0), "%d%%" % _ota_pct, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 32, Color(0.96, 0.99, 1.0, 1.0))

		# Título principal ACTUALIZANDO debajo del círculo
		_ota_overlay.draw_string(f_title, Vector2(0.0, cy + r + 52.0), _ota_title, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 38, Color(0.98, 0.99, 1.0, 1.0))
		# Subtítulo de estado
		_ota_overlay.draw_string(f_bold, Vector2(0.0, cy + r + 94.0), _ota_sub, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 22, Color(0.36, 0.88, 1.0, 0.95))
	)
	add_child(_ota_overlay)

func _start_online_ota_update() -> void:
	if _ota_busy:
		return
	if OS.has_feature("web"):
		if _login_err_lbl:
			_login_err_lbl.add_theme_color_override("font_color", Color(0.26, 0.94, 1.0))
			_login_err_lbl.text = "Recargando última versión web..."
		JavaScriptBridge.eval("var u='https://oviedodeivis194-debug.itch.io/apex-velocity-grand-prix?v='+Date.now(); try{window.top.location.href=u;}catch(e){window.open(u,'_top');}")
		return
	_ensure_ota_spinner_overlay()
	_ota_busy = true
	_ota_pct = 0
	_ota_title = "ACTUALIZANDO"
	_ota_sub = "Conectando con el servidor..."
	if _ota_overlay:
		_ota_overlay.visible = true
	if _update_btn:
		_update_btn.disabled = true
	if _ota_http and is_instance_valid(_ota_http):
		_ota_http.queue_free()
	_ota_http = HTTPRequest.new()
	_ota_http.use_threads = true
	_ota_http.max_redirects = 8
	_ota_http.timeout = 90.0
	_ota_http.download_file = OTA_PATCH_TMP
	_ota_http.request_completed.connect(_on_ota_download_finished)
	add_child(_ota_http)
	var cache_bust_url: String = "%s?t=%d" % [OTA_PATCH_URL, int(Time.get_unix_time_from_system())]
	var err: Error = _ota_http.request(cache_bust_url, PackedStringArray(["User-Agent: ApexVelocityGP-OTA", "Cache-Control: no-cache"]))
	if err != OK:
		_ota_busy = false
		if _ota_overlay:
			_ota_overlay.visible = false
		if _update_btn:
			_update_btn.disabled = false
			_update_btn.text = "ACTUALIZAR JUEGO (EN LÍNEA)"
		if _login_err_lbl:
			_login_err_lbl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30))
			_login_err_lbl.text = "Error al conectar (%d). Verifica tu internet." % int(err)

func _on_ota_download_finished(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_ota_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or not FileAccess.file_exists(OTA_PATCH_TMP):
		if _ota_overlay:
			_ota_overlay.visible = false
		if _update_btn:
			_update_btn.disabled = false
			_update_btn.text = "REINTENTAR ACTUALIZACIÓN"
		if _login_err_lbl:
			_login_err_lbl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30))
			_login_err_lbl.text = "No se pudo descargar (HTTP %d). Revisa tu conexión." % response_code
		return
	var f_chk := FileAccess.open(OTA_PATCH_TMP, FileAccess.READ)
	var sz_bytes: int = f_chk.get_length() if f_chk else 0
	if f_chk:
		f_chk.close()
	if sz_bytes < 50000:
		if _ota_overlay:
			_ota_overlay.visible = false
		if _update_btn:
			_update_btn.disabled = false
			_update_btn.text = "REINTENTAR ACTUALIZACIÓN"
		if _login_err_lbl:
			_login_err_lbl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30))
			_login_err_lbl.text = "Parche incompleto. Intenta nuevamente."
		return
	_ota_pct = 100
	_ota_title = "ACTUALIZANDO"
	_ota_sub = "Aplicando nueva versión..."
	var sm := get_node_or_null("/root/SoundManager")
	var slot_name: String = "b" if FileAccess.file_exists("user://apex_patch_a.pck") else "a"
	var slot_path: String = "user://apex_patch_%s.pck" % slot_name
	if sm and sm.has_method("get_next_ota_slot"):
		slot_name = str(sm.call("get_next_ota_slot"))
		slot_path = str(sm.call("get_next_ota_path"))
	var abs_tmp: String = ProjectSettings.globalize_path(OTA_PATCH_TMP)
	var abs_slot: String = ProjectSettings.globalize_path(slot_path)
	var abs_fin: String = ProjectSettings.globalize_path(OTA_PATCH_FINAL)
	DirAccess.remove_absolute(abs_slot)
	DirAccess.rename_absolute(abs_tmp, abs_slot)
	DirAccess.copy_absolute(abs_slot, abs_fin)
	if sm and sm.has_method("commit_ota_slot"):
		sm.call("commit_ota_slot", slot_name)
	var ok_pck: bool = ProjectSettings.load_resource_pack(slot_path, true)
	if ok_pck:
		_ota_title = "¡ACTUALIZADO v5.0.2!"
		_ota_sub = "Aplicando mejoras ahora mismo..."
		await get_tree().create_timer(0.8).timeout
		if sm and sm.has_method("apply_ota_and_reload"):
			sm.call("apply_ota_and_reload")
		else:
			get_tree().reload_current_scene()
	else:
		if _ota_overlay:
			_ota_overlay.visible = false
		if _update_btn:
			_update_btn.disabled = false
			_update_btn.text = "ACTUALIZAR JUEGO (EN LÍNEA)"
		if _login_err_lbl:
			_login_err_lbl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30))
			_login_err_lbl.text = "Error al aplicar el paquete OTA."

func _submit_login(as_guest: bool, is_register: bool = false) -> void:
	if as_guest:
		driver_name = "INVITADO"
		_login_err_lbl.text = ""
		_refresh_driver_license_header()
		_login_panel.visible = false
		_garage_panel.visible = true
		return

	var raw_u: String = _login_user_input.text.strip_edges().to_upper()
	var raw_p: String = _login_pass_input.text.strip_edges()
	if raw_u.length() < 3:
		_login_err_lbl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30))
		_login_err_lbl.text = "El nombre de piloto debe tener mínimo 3 caracteres."
		return
	if raw_p.length() < 4:
		_login_err_lbl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30))
		_login_err_lbl.text = "La contraseña debe tener mínimo 4 caracteres."
		return

	if _turso_db:
		_login_err_lbl.add_theme_color_override("font_color", Color(0.36, 0.88, 1.0))
		_login_err_lbl.text = "Registrando piloto..." if is_register else "Verificando credenciales..."
		if is_register:
			_turso_db.call("register_player", raw_u, raw_p)
		else:
			_turso_db.call("login_player", raw_u, raw_p)
		return

	driver_name = raw_u
	if _login_remember == null or _login_remember.button_pressed:
		_save_session(driver_name)
	else:
		_clear_session(driver_name)
	_login_err_lbl.text = ""
	_refresh_driver_license_header()
	_login_panel.visible = false
	_garage_panel.visible = true
	if _garage_hide_btn:
		_garage_hide_btn.visible = true

func _on_turso_auth_completed(ok: bool, _mode: String, message: String, profile: Dictionary) -> void:
	if not ok:
		if _login_err_lbl:
			_login_err_lbl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30))
			_login_err_lbl.text = message
		return
	driver_name = str(profile.get("username", _login_user_input.text.strip_edges().to_upper()))
	if profile.has("cash"):
		bank_cash = maxi(bank_cash, int(profile.get("cash", bank_cash)))
	if profile.has("gold"):
		gold_coins = maxi(gold_coins, int(profile.get("gold", gold_coins)))
	if profile.has("races_played"):
		_races_played_count = int(profile.get("races_played", 0))
	if _login_remember == null or _login_remember.button_pressed:
		_save_session(driver_name)
	else:
		_clear_session(driver_name)
	if _login_err_lbl:
		_login_err_lbl.add_theme_color_override("font_color", Color(0.28, 0.96, 0.58))
		_login_err_lbl.text = message
	_refresh_tuning_ui()
	_refresh_driver_license_header()
	_login_panel.visible = false
	_garage_panel.visible = true
	if _garage_hide_btn:
		_garage_hide_btn.visible = true

func _load_saved_session() -> void:
	if not FileAccess.file_exists(SESSION_PATH):
		return
	var f := FileAccess.open(SESSION_PATH, FileAccess.READ)
	if not f:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		var saved_u: String = str(d.get("user", "")).strip_edges().to_upper()
		var is_active: bool = bool(d.get("active", true))
		if not saved_u.is_empty():
			if _login_user_input:
				_login_user_input.text = saved_u
			if is_active:
				driver_name = saved_u
				if d.has("cash"):
					bank_cash = maxi(bank_cash, int(d.get("cash", bank_cash)))
				if d.has("gold"):
					gold_coins = maxi(gold_coins, int(d.get("gold", gold_coins)))
				if d.has("races_played"):
					_races_played_count = maxi(_races_played_count, int(d.get("races_played", 0)))
				_refresh_tuning_ui()
				_refresh_driver_license_header()
				if _login_panel:
					_login_panel.visible = false
				if _garage_panel:
					_garage_panel.visible = true

func _save_session(u_name: String) -> void:
	var f := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"user": u_name,
			"active": true,
			"cash": bank_cash,
			"gold": gold_coins,
			"races_played": _races_played_count,
		}))
		f.close()

func _clear_session(keep_user: String = "") -> void:
	var f := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"user": keep_user, "active": false}))
		f.close()

# ============================================================
# 2. LUXURY MOTORSPORT GARAGE LOBBY
# ============================================================
func _build_garage_login() -> void:
	_garage_panel = PanelContainer.new()
	_garage_panel.anchor_left = 0.015
	_garage_panel.anchor_right = 0.42
	_garage_panel.anchor_top = 0.025
	_garage_panel.anchor_bottom = 0.975
	_garage_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.20, 0.86, 1.0, 0.85), 0.64))
	_garage_panel.theme = _aaa_theme
	add_child(_garage_panel)

	# Floating top-right 1-tap toggle to admire the 3D Car & Track in 100% fullscreen!
	_garage_hide_btn = Button.new()
	_garage_hide_btn.text = "VER 3D"
	_garage_hide_btn.anchor_left = 1.0; _garage_hide_btn.anchor_right = 1.0
	_garage_hide_btn.anchor_top = 0.0; _garage_hide_btn.anchor_bottom = 0.0
	_garage_hide_btn.offset_left = -126; _garage_hide_btn.offset_right = -16
	_garage_hide_btn.offset_top = 16; _garage_hide_btn.offset_bottom = 58
	_garage_hide_btn.add_theme_font_override("font", AAAType.get_bold_font())
	_garage_hide_btn.add_theme_font_size_override("font_size", 15)
	_garage_hide_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.05, 0.08, 0.14, 0.82), Color(0.24, 0.88, 1.0, 0.92), 2))
	_garage_hide_btn.add_theme_stylebox_override("hover", _make_pro_button_style(Color(0.10, 0.16, 0.26, 0.92), Color(0.45, 0.95, 1.0, 1.0), 2))
	_garage_hide_btn.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	_garage_hide_btn.visible = false
	_garage_hide_btn.pressed.connect(func():
		_garage_hidden_for_3d = not _garage_hidden_for_3d
		if _garage_panel:
			_garage_panel.visible = not _garage_hidden_for_3d
		_garage_hide_btn.text = "MENÚ" if _garage_hidden_for_3d else "VER 3D"
	)
	add_child(_garage_hide_btn)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_garage_panel.add_child(vbox)

	# Session Profile Bar (AAA Motorsport Top Strip with Pilot License + Live Wallet)
	var prof_panel := PanelContainer.new()
	var prof_sb := StyleBoxFlat.new()
	prof_sb.bg_color = Color(0.055, 0.072, 0.115, 0.96)
	prof_sb.border_width_left = 4
	prof_sb.border_color = Color(0.20, 0.86, 1.0, 0.95)
	prof_sb.corner_radius_top_left = 8; prof_sb.corner_radius_top_right = 8
	prof_sb.corner_radius_bottom_left = 8; prof_sb.corner_radius_bottom_right = 8
	prof_sb.content_margin_left = 14; prof_sb.content_margin_right = 12
	prof_sb.content_margin_top = 8; prof_sb.content_margin_bottom = 8
	prof_panel.add_theme_stylebox_override("panel", prof_sb)
	vbox.add_child(prof_panel)

	var prof_row := HBoxContainer.new()
	prof_row.add_theme_constant_override("separation", 10)
	prof_panel.add_child(prof_row)

	_garage_avatar = _create_pilot_avatar_badge(44.0)
	prof_row.add_child(_garage_avatar)

	_profile_hdr_lbl = Label.new()
	_profile_hdr_lbl.text = "PILOTO: PILOTO-01  ·  LICENCIA S+  ·  v5.0.0"
	_profile_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_hdr_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_profile_hdr_lbl.add_theme_font_size_override("font_size", 16)
	_profile_hdr_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))
	prof_row.add_child(_profile_hdr_lbl)

	_garage_wallet_lbl = Label.new()
	_garage_wallet_lbl.text = "$%d  ·  ORO %d" % [bank_cash, gold_coins]
	_garage_wallet_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_garage_wallet_lbl.add_theme_font_size_override("font_size", 16)
	_garage_wallet_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
	prof_row.add_child(_garage_wallet_lbl)

	var ota_garage_btn := Button.new()
	ota_garage_btn.text = "ACTUALIZAR"
	ota_garage_btn.custom_minimum_size = Vector2(108, 34)
	ota_garage_btn.add_theme_font_override("font", AAAType.get_bold_font())
	ota_garage_btn.add_theme_font_size_override("font_size", 13)
	ota_garage_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.06, 0.28, 0.44, 0.96), Color(0.20, 0.88, 1.0, 1.0), 2))
	ota_garage_btn.add_theme_stylebox_override("hover", _make_pro_button_style(Color(0.10, 0.38, 0.58, 1.0), Color(0.36, 0.95, 1.0, 1.0), 2))
	ota_garage_btn.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0))
	ota_garage_btn.pressed.connect(_start_online_ota_update)
	prof_row.add_child(ota_garage_btn)

	var logout_btn := Button.new()
	logout_btn.text = "CERRAR SESIÓN"
	logout_btn.custom_minimum_size = Vector2(128, 34)
	logout_btn.add_theme_font_override("font", AAAType.get_bold_font())
	logout_btn.add_theme_font_size_override("font_size", 13)
	_style_subtle_button(logout_btn)
	logout_btn.pressed.connect(func():
		_clear_session(driver_name if driver_name != "INVITADO" else "")
		if _login_pass_input:
			_login_pass_input.text = ""
		if _login_err_lbl:
			_login_err_lbl.text = ""
		_garage_hidden_for_3d = false
		_garage_panel.visible = false
		if _garage_hide_btn:
			_garage_hide_btn.visible = false
			_garage_hide_btn.text = "VER 3D"
		_login_panel.visible = true
	)
	prof_row.add_child(logout_btn)

	var title := Label.new()
	title.text = "APEX SHOWROOM · GARAJE PRO"
	title.add_theme_font_override("font", AAAType.get_title_font())
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	vbox.add_child(title)

	var guide_lbl := Label.new()
	guide_lbl.text = "PASO 1: Elige tu auto  |  PASO 2: Elige pista y modo  |  PASO 3: Pulsa el botón rojo abajo para CORRER"
	guide_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	guide_lbl.add_theme_font_size_override("font_size", 16)
	guide_lbl.add_theme_color_override("font_color", Color(0.46, 0.86, 1.0, 0.95))
	vbox.add_child(guide_lbl)

	vbox.add_child(HSeparator.new())

	# 5-Tab Clean Separated Garage Navigation (Zero Clutter, Crystal Clear!)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	vbox.add_child(tab_row)
	_tab_btns.clear()
	_tab_pages.clear()
	var tab_titles: Array[String] = ["AUTOS", "TUNING", "PISTAS", "MODO", "TIENDA"]
	for tbi in range(5):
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

	var car_row := GridContainer.new()
	car_row.columns = 2
	car_row.add_theme_constant_override("h_separation", 10)
	car_row.add_theme_constant_override("v_separation", 10)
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
			_refresh_car_ownership_ui()
			emit_signal("car_preview_changed", idx_c)
		)
		car_row.add_child(cbtn)
		_car_btns.append(cbtn)

	_car_stats_lbl = Label.new()
	_car_stats_lbl.add_theme_font_size_override("font_size", 18)
	_car_stats_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	page_veh.add_child(_car_stats_lbl)

	_car_status_lbl = Label.new()
	_car_status_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_car_status_lbl.add_theme_font_size_override("font_size", 18)
	_car_status_lbl.add_theme_color_override("font_color", Color(0.32, 0.94, 0.56))
	page_veh.add_child(_car_status_lbl)

	_car_unlock_row = HBoxContainer.new()
	_car_unlock_row.add_theme_constant_override("separation", 12)
	_car_unlock_row.visible = false
	page_veh.add_child(_car_unlock_row)

	_car_buy_cash_btn = Button.new()
	_car_buy_cash_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_car_buy_cash_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.12, 0.44, 0.22, 1.0), Color(0.30, 0.96, 0.54, 1.0), 3))
	_car_buy_cash_btn.pressed.connect(func(): _unlock_selected_car(false))
	_car_unlock_row.add_child(_car_buy_cash_btn)

	_car_buy_gold_btn = Button.new()
	_car_buy_gold_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_car_buy_gold_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.56, 0.36, 0.06, 1.0), Color(1.0, 0.84, 0.24, 1.0), 3))
	_car_buy_gold_btn.pressed.connect(func(): _unlock_selected_car(true))
	_car_unlock_row.add_child(_car_buy_gold_btn)

	_car_repair_row = HBoxContainer.new()
	_car_repair_row.add_theme_constant_override("separation", 12)
	_car_repair_row.visible = false
	page_veh.add_child(_car_repair_row)

	_car_repair_cash_btn = Button.new()
	_car_repair_cash_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_car_repair_cash_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.12, 0.38, 0.52, 1.0), Color(0.28, 0.88, 1.0, 1.0), 3))
	_car_repair_cash_btn.pressed.connect(func(): _repair_selected_car(false))
	_car_repair_row.add_child(_car_repair_cash_btn)

	_car_repair_ad_btn = Button.new()
	_car_repair_ad_btn.text = "REPARAR GRATIS (VER ANUNCIO)"
	_car_repair_ad_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_car_repair_ad_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.68, 0.44, 0.06, 1.0), Color(1.0, 0.84, 0.24, 1.0), 3))
	_car_repair_ad_btn.pressed.connect(func(): _start_rewarded_ad("free_workshop_repair", "REPARACIÓN 100% GRATIS"))
	_car_repair_row.add_child(_car_repair_ad_btn)

	var stat_grid := GridContainer.new()
	stat_grid.columns = 2
	stat_grid.add_theme_constant_override("h_separation", 14)
	stat_grid.add_theme_constant_override("v_separation", 10)
	page_veh.add_child(stat_grid)
	_stat_spd_bar = _add_stat_row(stat_grid, "VELOCIDAD", Color(0.92, 0.94, 0.96))
	_stat_acc_bar = _add_stat_row(stat_grid, "ACELERACIÓN", Color(0.92, 0.22, 0.24))
	_stat_drf_bar = _add_stat_row(stat_grid, "MANEJO", Color(0.32, 0.84, 1.0))
	_update_car_stats_label()

	# ==================== TAB 1: TUNING & PERSONALIZACIÓN (SEPARADO!) ====================
	var page_tune := VBoxContainer.new()
	page_tune.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_tune.add_theme_constant_override("separation", 14)
	page_tune.visible = false
	scroll_host.add_child(page_tune)
	_tab_pages.append(page_tune)

	var paint_lbl := Label.new()
	paint_lbl.text = "COLOR DE PINTURA"
	paint_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	paint_lbl.add_theme_font_size_override("font_size", 20)
	paint_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	page_tune.add_child(paint_lbl)

	var paint_row := GridContainer.new()
	paint_row.columns = 3
	paint_row.add_theme_constant_override("h_separation", 8)
	paint_row.add_theme_constant_override("v_separation", 8)
	page_tune.add_child(paint_row)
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
	page_tune.add_child(fin_lbl)

	var fin_row := GridContainer.new()
	fin_row.columns = 2
	fin_row.add_theme_constant_override("h_separation", 8)
	fin_row.add_theme_constant_override("v_separation", 8)
	page_tune.add_child(fin_row)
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
	page_tune.add_child(_wing_btn)

	var ug_lbl := Label.new()
	ug_lbl.text = "PINZAS DE FRENO Y NEÓN"
	ug_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	ug_lbl.add_theme_font_size_override("font_size", 20)
	ug_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	page_tune.add_child(ug_lbl)

	var ug_row := GridContainer.new()
	ug_row.columns = 3
	ug_row.add_theme_constant_override("h_separation", 8)
	ug_row.add_theme_constant_override("v_separation", 8)
	page_tune.add_child(ug_row)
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

	page_tune.add_child(HSeparator.new())

	# Persistent Garage Tuning Shop ($ Upgrades saved to disk!)
	_load_tuning()
	_bank_lbl = Label.new()
	_bank_lbl.text = "TUNING DE RENDIMIENTO  ·  SALDO: $%d" % bank_cash
	_bank_lbl.add_theme_font_size_override("font_size", 10)
	_bank_lbl.add_theme_color_override("font_color", Color(0.95, 0.80, 0.24))
	page_tune.add_child(_bank_lbl)

	var tune_row := HBoxContainer.new()
	tune_row.add_theme_constant_override("separation", 6)
	page_tune.add_child(tune_row)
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
	eng_hdr.text = "AJUSTES DE CONDUCCIÓN (DESLIZA A TU GUSTO)"
	eng_hdr.add_theme_font_size_override("font_size", 10)
	eng_hdr.add_theme_color_override("font_color", Color(0.32, 0.90, 1.0))
	page_tune.add_child(eng_hdr)

	var setup_defs: Array = [
		["ACELERACIÓN <-> VELOCIDAD", setup_gears, 0],
		["DERRAPE <-> AGARRE", setup_susp, 1],
		["RECTAS <-> CURVAS", setup_aero, 2],
	]
	for sd in setup_defs:
		var s_row := HBoxContainer.new()
		s_row.add_theme_constant_override("separation", 6)
		page_tune.add_child(s_row)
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

	# ==================== TAB 2: PISTAS (SEPARADO!) ====================
	var page_tracks := VBoxContainer.new()
	page_tracks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_tracks.add_theme_constant_override("separation", 14)
	page_tracks.visible = false
	scroll_host.add_child(page_tracks)
	_tab_pages.append(page_tracks)

	var trk_lbl := Label.new()
	trk_lbl.text = "ELIGE EN QUÉ PISTA CORRER (27 CIRCUITOS ÚNICOS · MAPA EN VIVO)"
	trk_lbl.add_theme_font_size_override("font_size", 10)
	trk_lbl.add_theme_color_override("font_color", Color(0.32, 0.90, 1.0))
	page_tracks.add_child(trk_lbl)

	# Visual Live 2D Circuit Map Preview (draws the exact silhouette of the selected track!)
	_garage_map_canvas = Control.new()
	_garage_map_canvas.custom_minimum_size = Vector2(0, 132)
	_garage_map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_garage_map_canvas.draw.connect(_draw_garage_map_preview)
	page_tracks.add_child(_garage_map_canvas)

	var trk_row := GridContainer.new()
	trk_row.columns = 2
	trk_row.add_theme_constant_override("h_separation", 8)
	trk_row.add_theme_constant_override("v_separation", 8)
	page_tracks.add_child(trk_row)
	_trk_btns.clear()
	var trk_names: Array[String] = [
		"1. COSTA DORADA",
		"2. NEO DISTRITO",
		"3. RIVIERA GP",
		"4. CANYON RALLY",
		"5. MONTE APEX",
		"6. VOLCÁN INFERNO",
		"7. SAHARA DUNAS",
		"8. SELVA ESMERALDA",
		"9. HYPER OVAL",
		"10. GLACIAR ÁRTICO",
		"11. MONZA VELOCIDAD",
		"12. CAÑÓN NOCTURNO",
		"13. PUERTO INDUSTRIAL",
		"14. VALLE DE SAKURA",
		"15. CIUDAD CYBER 2099",
		"16. BOSQUE ROJO",
		"17. SALAR DE UYUNI",
		"18. ACANTILADO AZUL",
		"19. CIRCUITO FÉNIX",
		"20. TUNDRA BOREAL",
		"21. PIRÁMIDES GIZA",
		"22. ISLA ESMERALDA",
		"23. AUTOPISTA SOLAR",
		"24. CUMBRE TITANIO",
		"25. APEX FINALE GP",
		"26. AMAZONAS SELVA",
		"27. TEMPLO MAYA SELVA",
	]
	var trk_descs: Array[String] = [
		"1. COSTA DORADA: Boulevard costero rápido frente al mar (Miami soleado · Asfalto).",
		"2. NEO DISTRITO: Ciudad de noche con curvas de 90° bajo lluvia y neón (Tokio).",
		"3. RIVIERA GP: Circuito técnico de Fórmula 1 con curvas en S y horquillas.",
		"4. CANYON RALLY: Pista 100% de tierra roja y cañones del desierto (Sin edificios).",
		"5. MONTE APEX: Puerto de montaña nevada con subida extrema de +36m.",
		"6. VOLCÁN INFERNO: Cráter volcánico en L sobre ceniza y lava.",
		"7. SAHARA DUNAS: Rally extremo en arena dorada con doble bucle y dunas altas.",
		"8. SELVA ESMERALDA: Slalom continuo en S dentro de una jungla tropical.",
		"9. HYPER OVAL: Súper óvalo de estadio para correr a más de 400 km/h.",
		"10. GLACIAR ÁRTICO: Circuito polar en estrella sobre hielo puro para drift.",
		"11. MONZA VELOCIDAD: Templo de la velocidad con rectas gigantes y parabólica.",
		"12. CAÑÓN NOCTURNO: Desfiladero oscuro de tierra roja en zig-zag técnico.",
		"13. PUERTO INDUSTRIAL: Laberinto portuario antihorario de horquillas 90°.",
		"14. VALLE DE SAKURA: Paso japonés de montaña (+32m) con curvas fluidas.",
		"15. CIUDAD CYBER 2099: Metrópolis futurista en doble H con chicanas neón.",
		"16. BOSQUE ROJO: Sendero otoñal de grava rápida entre secuoyas.",
		"17. SALAR DE UYUNI: Planicie blanca infinita de altísima velocidad (2,050m).",
		"18. ACANTILADO AZUL: Cornisa costera extrema a +42m sobre el océano.",
		"19. CIRCUITO FÉNIX: Circuito técnico del desierto con doble horquilla.",
		"20. TUNDRA BOREAL: Rally nórdico de nieve y grava helada.",
		"21. PIRÁMIDES GIZA: Triángulo monumental de arena dorada del desierto.",
		"22. ISLA ESMERALDA: Perímetro costero de isla tropical volcánica.",
		"23. AUTOPISTA SOLAR: Reloj de arena de ultra-velocidad (2,080m).",
		"24. CUMBRE TITANIO: Escalada alpina extrema hasta +48 metros de altura.",
		"25. APEX FINALE GP: Gran circuito maestro de campeonato (2,150m).",
		"26. AMAZONAS SELVA: Sendero serpenteante de tierra húmeda y barro en selva densa.",
		"27. TEMPLO MAYA SELVA: Circuito elevado de piedra musgosa entre selva y acantilados (+30m).",
	]
	for ti in range(27):
		var tbtn := Button.new()
		tbtn.text = trk_names[ti]
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(0, 56)
		_style_subtle_button(tbtn)
		var ti_copy: int = ti
		tbtn.pressed.connect(func():
			selected_track = ti_copy
			_highlight_group(_trk_btns, ti_copy)
			if _track_desc_lbl:
				_track_desc_lbl.text = trk_descs[ti_copy % trk_descs.size()]
			_refresh_start_cta()
			emit_signal("track_preview_changed", ti_copy)
		)
		trk_row.add_child(tbtn)
		_trk_btns.append(tbtn)

	_track_desc_lbl = Label.new()
	_track_desc_lbl.text = trk_descs[0]
	_track_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_track_desc_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_track_desc_lbl.add_theme_font_size_override("font_size", 14)
	_track_desc_lbl.add_theme_color_override("font_color", Color(0.42, 0.92, 1.0))
	page_tracks.add_child(_track_desc_lbl)
	_refresh_track_medals_ui()

	var w_lbl := Label.new()
	w_lbl.text = "CLIMA DE LA CARRERA (OPCIONAL)"
	w_lbl.add_theme_font_size_override("font_size", 10)
	w_lbl.add_theme_color_override("font_color", Color(0.60, 0.64, 0.70))
	page_tracks.add_child(w_lbl)

	var w_row := GridContainer.new()
	w_row.columns = 3
	w_row.add_theme_constant_override("h_separation", 8)
	w_row.add_theme_constant_override("v_separation", 8)
	page_tracks.add_child(w_row)
	_weather_btns.clear()
	var w_names: Array[String] = ["CLIMA DE PISTA", "ATARDECER", "SOLEADO", "LLUVIA", "CAMBIANTE"]
	for wi in range(5):
		var w_btn := Button.new()
		w_btn.text = w_names[wi]
		w_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		w_btn.custom_minimum_size = Vector2(0, 52)
		_style_subtle_button(w_btn)
		var idx_copy: int = wi
		w_btn.pressed.connect(func():
			selected_weather = idx_copy
			_highlight_group(_weather_btns, idx_copy)
			emit_signal("weather_preview_changed", idx_copy)
		)
		w_row.add_child(w_btn)
		_weather_btns.append(w_btn)

	# ==================== TAB 3: MODO DE CARRERA (SEPARADO!) ====================
	var page_race := VBoxContainer.new()
	page_race.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_race.add_theme_constant_override("separation", 14)
	page_race.visible = false
	scroll_host.add_child(page_race)
	_tab_pages.append(page_race)

	var mode_lbl := Label.new()
	mode_lbl.text = "ELIGE CÓMO QUIERES JUGAR (PULSA UNO PARA VER QUÉ ES)"
	mode_lbl.add_theme_font_size_override("font_size", 10)
	mode_lbl.add_theme_color_override("font_color", Color(0.60, 0.64, 0.70))
	page_race.add_child(mode_lbl)

	var mode_row := GridContainer.new()
	mode_row.columns = 2
	mode_row.add_theme_constant_override("h_separation", 8)
	mode_row.add_theme_constant_override("v_separation", 8)
	page_race.add_child(mode_row)
	_mode_btns.clear()
	var mode_names: Array[String] = [
		"CARRERA NORMAL",
		"CONTRARRELOJ",
		"MODO DRIFT",
		"PERSECUCIÓN POLICIAL",
		"DUELO CONTRA JEFE",
		"COPA 3 PISTAS",
		"2 JUGADORES (PC)",
		"RETO 45 SEGUNDOS",
	]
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

	var dl_lbl := Label.new()
	dl_lbl.text = "DIFICULTAD IA Y NÚMERO DE VUELTAS"
	dl_lbl.add_theme_font_size_override("font_size", 10)
	dl_lbl.add_theme_color_override("font_color", Color(0.60, 0.64, 0.70))
	page_race.add_child(dl_lbl)

	var cfg_row := GridContainer.new()
	cfg_row.columns = 3
	cfg_row.add_theme_constant_override("h_separation", 8)
	cfg_row.add_theme_constant_override("v_separation", 8)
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
		l_btn.text = "%d VUELTAS" % lv
		l_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_btn.custom_minimum_size = Vector2(0, 30)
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

	# ==================== TAB 4: TIENDA VIP, CONCESIONARIO Y ONLINE ====================
	var page_vip := VBoxContainer.new()
	page_vip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_vip.add_theme_constant_override("separation", 14)
	page_vip.visible = false
	scroll_host.add_child(page_vip)
	_tab_pages.append(page_vip)

	var page_info := VBoxContainer.new()
	page_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_info.add_theme_constant_override("separation", 10)
	page_vip.add_child(page_info)

	var net_lbl := Label.new()
	net_lbl.text = "JUGAR CON AMIGOS EN RED LOCAL (MISMO WIFI)"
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

	page_vip.add_child(HSeparator.new())
	page_vip.move_child(page_info, -1)

	_vip_wallet_lbl = Label.new()
	_vip_wallet_lbl.text = "TU SALDO: $%d   |   %d ORO" % [bank_cash, gold_coins]
	_vip_wallet_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_vip_wallet_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
	page_vip.add_child(_vip_wallet_lbl)

	_daily_reward_btn = Button.new()
	_daily_reward_btn.text = "REGALO DIARIO GRATIS (+$2,000 y +8 ORO)"
	_daily_reward_btn.add_theme_font_override("font", AAAType.get_bold_font())
	_daily_reward_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.68, 0.44, 0.06, 1.0), Color(1.0, 0.84, 0.24, 1.0), 3))
	_daily_reward_btn.pressed.connect(_claim_daily_reward)
	page_vip.add_child(_daily_reward_btn)

	# Subasta de Autos Usados (Compra barato -> Repara -> Revende con ganancia!)
	var auc_hdr := Label.new()
	auc_hdr.text = "COMPRA Y VENTA DE AUTOS USADOS (GANA DINERO EXTRA)"
	auc_hdr.add_theme_color_override("font_color", Color(0.32, 0.90, 1.0))
	page_vip.add_child(auc_hdr)

	_used_car_lbl = Label.new()
	_used_car_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_used_car_lbl.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	page_vip.add_child(_used_car_lbl)

	var auc_row := HBoxContainer.new()
	auc_row.add_theme_constant_override("separation", 12)
	page_vip.add_child(auc_row)

	_used_car_buy_btn = Button.new()
	_used_car_buy_btn.text = "COMPRAR AUTO USADO"
	_used_car_buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_used_car_buy_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.10, 0.34, 0.48, 1.0), Color(0.28, 0.88, 1.0, 1.0), 3))
	_used_car_buy_btn.pressed.connect(_on_buy_used_car)
	auc_row.add_child(_used_car_buy_btn)

	_used_car_flip_btn = Button.new()
	_used_car_flip_btn.text = "REPARAR Y REVENDER"
	_used_car_flip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_used_car_flip_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.12, 0.46, 0.24, 1.0), Color(0.30, 0.96, 0.52, 1.0), 3))
	_used_car_flip_btn.pressed.connect(_on_flip_used_car)
	auc_row.add_child(_used_car_flip_btn)

	# Anuncios Recompensados (AdMob)
	var ad_hdr := Label.new()
	ad_hdr.text = "GANA DINERO U ORO GRATIS VIENDO UN ANUNCIO"
	ad_hdr.add_theme_color_override("font_color", Color(0.32, 0.96, 0.56))
	page_vip.add_child(ad_hdr)

	var ad_row := HBoxContainer.new()
	ad_row.add_theme_constant_override("separation", 12)
	page_vip.add_child(ad_row)

	var ad_cash_btn := Button.new()
	ad_cash_btn.text = "VER ANUNCIO: +$2,500"
	ad_cash_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ad_cash_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.12, 0.42, 0.22, 1.0), Color(0.30, 0.96, 0.54, 1.0), 3))
	ad_cash_btn.pressed.connect(func(): _start_rewarded_ad("store_cash", "+$2,500 CASH"))
	ad_row.add_child(ad_cash_btn)

	var ad_gold_btn := Button.new()
	ad_gold_btn.text = "VER ANUNCIO: +15 ORO"
	ad_gold_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ad_gold_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.46, 0.30, 0.06, 1.0), Color(1.0, 0.84, 0.24, 1.0), 3))
	ad_gold_btn.pressed.connect(func(): _start_rewarded_ad("store_gold", "+15 ORO"))
	ad_row.add_child(ad_gold_btn)

	# Compras In-App (Google Play Billing)
	var iap_hdr := Label.new()
	iap_hdr.text = "PAQUETES VIP DE LA TIENDA"
	iap_hdr.add_theme_color_override("font_color", Color(0.84, 0.58, 1.0))
	page_vip.add_child(iap_hdr)

	var iap_items: Array = [
		["remove_ads", "QUITAR ANUNCIOS ($2.99) + $5,000 + 10 ORO"],
		["gold_60",    "PAQUETE 60 ORO ($1.99) + $4,000"],
		["gold_250",   "COFRE 250 ORO ($6.99) + $25,000"],
		["vip_pass",   "PASE VIP +50% GANANCIAS ($4.99) · +80 ◆"],
	]
	for item in iap_items:
		var pid: String = item[0]
		var ib := Button.new()
		ib.text = item[1]
		ib.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.16, 0.10, 0.28, 1.0), Color(0.72, 0.44, 1.0, 1.0), 3))
		ib.pressed.connect(func(): _buy_iap_pack(pid))
		page_vip.add_child(ib)

	_roll_used_car_offer()
	_refresh_vip_ui()
	page_vip.move_child(page_info, -1)

	# Pinned Bottom CTA Button (GIANT, unmistakable on PC & Mobile!)
	_start_cta_btn = Button.new()
	_start_cta_btn.text = "INICIAR GRAN PREMIO  ·  3V · NORMAL"
	_start_cta_btn.custom_minimum_size = Vector2(0, 92)
	_start_cta_btn.add_theme_font_override("font", AAAType.get_bold_font())
	_start_cta_btn.add_theme_font_size_override("font_size", 32)
	_start_cta_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.84, 0.12, 0.14, 1.0), Color(0.96, 0.28, 0.28, 1.0)))
	_start_cta_btn.add_theme_stylebox_override("hover", _make_pro_button_style(Color(0.96, 0.18, 0.18, 1.0), Color(1.0, 0.42, 0.42, 1.0)))
	_start_cta_btn.pressed.connect(func():
		if not _is_car_unlocked(selected_car):
			_select_garage_tab(0)
			_refresh_car_ownership_ui()
			return
		_garage_hidden_for_3d = false
		_garage_panel.visible = false
		if _garage_hide_btn:
			_garage_hide_btn.visible = false
			_garage_hide_btn.text = "VER 3D"
		_hud_root.visible = true
		emit_signal("race_started", driver_name, selected_paint, selected_underglow, selected_weather, selected_car, selected_difficulty, selected_laps, selected_track)
	)
	vbox.add_child(_start_cta_btn)

	# Escalar masivamente TODAS las letras y botones en las 4 pestañas del Garaje para visibilidad perfecta
	_enlarge_garage_ui(_garage_panel, title)
	_refresh_car_ownership_ui()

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
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if btn == _start_cta_btn:
			btn.custom_minimum_size.y = 86.0
			btn.add_theme_font_size_override("font_size", 28)
		else:
			btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, 64.0)
			var cur_bsz: int = btn.get_theme_font_size("font_size")
			btn.add_theme_font_size_override("font_size", clampi(maxi(cur_bsz, 20), 18, 22))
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
	var trk_short: Array[String] = [
		"COSTA DORADA", "NEO DISTRITO", "RIVIERA GP", "CANYON RALLY", "MONTE APEX",
		"VOLCÁN INFERNO", "SAHARA DUNAS", "SELVA ESMERALDA", "HYPER OVAL", "GLACIAR ÁRTICO",
		"MONZA", "CAÑÓN NOCTURNO", "PUERTO", "SAKURA", "CYBER 2099",
		"BOSQUE ROJO", "UYUNI", "ACANTILADO", "FÉNIX", "TUNDRA",
		"GIZA", "ISLA ESMERALDA", "SOLAR", "CUMBRE +48m", "APEX FINALE",
		"AMAZONAS", "TEMPLO MAYA",
	]
	var t_lbl: String = trk_short[selected_track % 27]
	_start_cta_btn.text = "INICIAR %s · %s · %dV" % [mnames[selected_mode], t_lbl, selected_laps]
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

	# In-Race Pilot Avatar Logo + Username Badge (visible while racing!)
	var race_pilot_row := HBoxContainer.new()
	race_pilot_row.add_theme_constant_override("separation", 8)
	tl_box.add_child(race_pilot_row)

	_race_avatar = _create_pilot_avatar_badge(42.0)
	race_pilot_row.add_child(_race_avatar)

	_race_pilot_lbl = Label.new()
	_race_pilot_lbl.text = "PILOTO-01 · NOVATO GT"
	_race_pilot_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_race_pilot_lbl.add_theme_font_size_override("font_size", 22)
	_race_pilot_lbl.add_theme_color_override("font_color", Color(0.36, 0.92, 1.0))
	race_pilot_row.add_child(_race_pilot_lbl)

	var obj_hdr := Label.new()
	obj_hdr.text = "TELEMETRÍA DE CARRERA"
	obj_hdr.add_theme_font_size_override("font_size", 16)
	obj_hdr.add_theme_color_override("font_color", Color(0.72, 0.78, 0.84))
	tl_box.add_child(obj_hdr)

	_time_lbl = Label.new()
	_time_lbl.text = "TIEMPO  00:00.0"
	_time_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_time_lbl.add_theme_font_size_override("font_size", 26)
	_time_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 0.99))
	tl_box.add_child(_time_lbl)

	_best_lap_lbl = Label.new()
	_best_lap_lbl.text = "MEJOR VUELTA  --:--.-"
	_best_lap_lbl.add_theme_font_size_override("font_size", 19)
	_best_lap_lbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.88))
	tl_box.add_child(_best_lap_lbl)

	# Official GP GP Sector Timing Mini-Badges (S1 · S2 · S3)
	var sec_row := HBoxContainer.new()
	sec_row.add_theme_constant_override("separation", 12)
	tl_box.add_child(sec_row)
	_sector_lbls.clear()
	for si in range(3):
		var sl := Label.new()
		sl.text = "S%d --.-" % (si + 1)
		sl.add_theme_font_size_override("font_size", 17)
		sl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
		sec_row.add_child(sl)
		_sector_lbls.append(sl)

	# Live Engineering Acceleration Benchmarks (0-100 / 0-200 / 0-300 KM/H!)
	_accel_bench_lbl = Label.new()
	_accel_bench_lbl.text = "0-100 --.-s  ·  0-200 --.-s  ·  0-300 --.-s"
	_accel_bench_lbl.add_theme_font_size_override("font_size", 15)
	_accel_bench_lbl.add_theme_color_override("font_color", Color(0.64, 0.80, 0.92))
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
	if OS.has_feature("web") or OS.has_feature("android"):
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

	# Top-Right: Sleek Broadcast Position / Lap / Rep Pill (large readable typography for mobile & desktop)
	var tr_panel := PanelContainer.new()
	tr_panel.anchor_left = 1.0
	tr_panel.anchor_right = 1.0
	tr_panel.offset_left = -640
	tr_panel.offset_right = -20
	tr_panel.offset_top = 18
	tr_panel.offset_bottom = 78
	var pill_sb := _make_card_style(Color(0.86, 0.12, 0.14, 0.92), 0.78)
	pill_sb.content_margin_top = 8
	pill_sb.content_margin_bottom = 8
	pill_sb.content_margin_left = 18
	pill_sb.content_margin_right = 18
	tr_panel.add_theme_stylebox_override("panel", pill_sb)
	_hud_root.add_child(tr_panel)

	var tr_row := HBoxContainer.new()
	tr_row.add_theme_constant_override("separation", 20)
	tr_panel.add_child(tr_row)

	var cls_lbl := Label.new()
	cls_lbl.text = "GT3"
	cls_lbl.add_theme_font_override("font", AAAType.get_title_font())
	cls_lbl.add_theme_font_size_override("font_size", 26)
	cls_lbl.add_theme_color_override("font_color", Color(0.95, 0.22, 0.24))
	tr_row.add_child(cls_lbl)

	_pos_lbl = Label.new()
	_pos_lbl.text = "POS 1 / 4"
	_pos_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_pos_lbl.add_theme_font_size_override("font_size", 26)
	_pos_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	tr_row.add_child(_pos_lbl)

	_lap_lbl = Label.new()
	_lap_lbl.text = "VUELTA 1/3"
	_lap_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_lap_lbl.add_theme_font_size_override("font_size", 23)
	_lap_lbl.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	tr_row.add_child(_lap_lbl)

	_drift_score_lbl = Label.new()
	_drift_score_lbl.text = "$0"
	_drift_score_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_drift_score_lbl.add_theme_font_size_override("font_size", 24)
	_drift_score_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.32))
	tr_row.add_child(_drift_score_lbl)

	_fps_lbl = Label.new()
	_fps_lbl.text = "60 FPS"
	_fps_lbl.add_theme_font_size_override("font_size", 19)
	_fps_lbl.add_theme_color_override("font_color", Color(0.72, 0.80, 0.88))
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
	_tech_panel.offset_left = 24
	_tech_panel.offset_right = 310
	_tech_panel.offset_top = -355
	_tech_panel.offset_bottom = -263
	_tech_panel.add_theme_stylebox_override("panel", _make_broadcast_pill(Color(0.86, 0.14, 0.16, 0.90), 0.82))
	_hud_root.add_child(_tech_panel)

	var tech_v := VBoxContainer.new()
	tech_v.add_theme_constant_override("separation", 4)
	_tech_panel.add_child(tech_v)

	_tech_f_lbl = Label.new()
	_tech_f_lbl.text = "F  ·  ONDA DE CHOQUE  |  LISTA"
	_tech_f_lbl.add_theme_font_size_override("font_size", 15)
	_tech_f_lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0))
	tech_v.add_child(_tech_f_lbl)

	_tech_x_lbl = Label.new()
	_tech_x_lbl.text = "X  ·  CAMPO ESF  |  LISTO"
	_tech_x_lbl.add_theme_font_size_override("font_size", 15)
	_tech_x_lbl.add_theme_color_override("font_color", Color(0.82, 0.90, 0.96))
	tech_v.add_child(_tech_x_lbl)

	_sp_risk_lbl = Label.new()
	_sp_risk_lbl.text = "SPEEDPOINTS  $0  ·  x1"
	_sp_risk_lbl.add_theme_font_size_override("font_size", 15)
	_sp_risk_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.34))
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

	# Bottom-Center: Minimalist Broadcast NITRO & SPEEDBREAKER Capsule (large & readable on phones!)
	var n_card := PanelContainer.new()
	n_card.anchor_left = 0.35
	n_card.anchor_right = 0.65
	n_card.anchor_top = 0.865
	n_card.anchor_bottom = 0.978
	n_card.add_theme_stylebox_override("panel", _make_broadcast_pill(Color(0.24, 0.76, 0.96, 0.88), 0.82))
	_hud_root.add_child(n_card)

	var n_box := VBoxContainer.new()
	n_box.add_theme_constant_override("separation", 6)
	n_card.add_child(n_box)

	_nitro_status_lbl = Label.new()
	_nitro_status_lbl.text = "NITRO  100%   |   [INTRO]"
	_nitro_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nitro_status_lbl.add_theme_font_override("font", AAAType.get_bold_font())
	_nitro_status_lbl.add_theme_font_size_override("font_size", 20)
	_nitro_status_lbl.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	n_box.add_child(_nitro_status_lbl)

	_nitro_bar = ProgressBar.new()
	_nitro_bar.min_value = 0.0
	_nitro_bar.max_value = 100.0
	_nitro_bar.value = 100.0
	_nitro_bar.show_percentage = false
	_nitro_bar.custom_minimum_size = Vector2(0, 14)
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

	_double_ad_btn = Button.new()
	_double_ad_btn.text = "DUPLICAR GANANCIA x2 (VER ANUNCIO)"
	_double_ad_btn.custom_minimum_size = Vector2(0, 74)
	_double_ad_btn.add_theme_font_override("font", AAAType.get_title_font())
	_double_ad_btn.add_theme_font_size_override("font_size", 26)
	_double_ad_btn.add_theme_stylebox_override("normal", _make_pro_button_style(Color(0.68, 0.44, 0.06, 1.0), Color(1.0, 0.84, 0.24, 1.0), 3))
	_double_ad_btn.pressed.connect(func():
		_start_rewarded_ad("double_finish_cash", "DUPLICAR PREMIO x2")
	)
	fv.add_child(_double_ad_btn)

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
	if _garage_hide_btn:
		_garage_hide_btn.visible = false
	if _finish_panel:
		_finish_panel.visible = false
	if _hud_root:
		_hud_root.visible = true
		if OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available():
			layer = 25
			for ch in _hud_root.get_children():
				if ch is CanvasItem:
					var cn: String = ch.name
					(ch as CanvasItem).visible = (cn == "MobileTouchControls" or "Touch" in cn)
	if _touch_root and (OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()):
		_touch_root.visible = true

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
	var final_amt: int = maxi(0, amount)
	if vip_pass:
		final_amt = int(float(final_amt) * 1.5)
	bank_cash += final_amt
	_save_tuning()
	_refresh_tuning_ui()
	_refresh_vip_ui()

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
	_refresh_vip_ui()
	emit_signal("tuning_changed", lvl_engine, lvl_nitro, lvl_grip)

func _refresh_tuning_ui() -> void:
	if _bank_lbl:
		var vip_tag: String = "  ·  VIP +50%" if vip_pass else ""
		_bank_lbl.text = "TUNING  ·  SALDO: $%d  ·  ◆ %d%s" % [bank_cash, gold_coins, vip_tag]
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
		gold_coins = int(parsed.get("gold", 20))
		vip_pass = bool(parsed.get("vip", false))
		ads_removed = bool(parsed.get("no_ads", false))
		daily_streak = int(parsed.get("streak", 1))
		last_daily_day = str(parsed.get("daily_day", ""))
		if parsed.get("unlocked_cars", null) is Array and not (parsed["unlocked_cars"] as Array).is_empty():
			unlocked_cars = parsed["unlocked_cars"]
		if parsed.get("car_damage", null) is Array:
			var loaded_dmg: Array = parsed["car_damage"]
			car_damage = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
			for di in range(mini(loaded_dmg.size(), 10)):
				car_damage[di] = float(loaded_dmg[di])
		lvl_engine = clampi(int(parsed.get("eng", 0)), 0, 3)
		lvl_nitro = clampi(int(parsed.get("n2o", 0)), 0, 3)
		lvl_grip = clampi(int(parsed.get("grip", 0)), 0, 3)

func _save_tuning() -> void:
	var f := FileAccess.open(TUNING_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"cash": bank_cash,
			"gold": gold_coins,
			"vip": vip_pass,
			"no_ads": ads_removed,
			"streak": daily_streak,
			"daily_day": last_daily_day,
			"unlocked_cars": unlocked_cars,
			"car_damage": car_damage,
			"eng": lvl_engine,
			"n2o": lvl_nitro,
			"grip": lvl_grip,
		}))
	if _garage_wallet_lbl:
		_garage_wallet_lbl.text = "$%d  ·  ORO %d" % [bank_cash, gold_coins]
	if _turso_db and driver_name != "INVITADO":
		_turso_db.call("sync_player_stats", driver_name, bank_cash, gold_coins, _races_played_count, _last_best_lap_sec)

func _is_car_unlocked(car_idx: int) -> bool:
	for u in unlocked_cars:
		if int(u) == car_idx:
			return true
	return false

func get_selected_car_damage() -> float:
	if selected_car >= 0 and selected_car < car_damage.size():
		return clampf(float(car_damage[selected_car]), 0.0, 85.0)
	return 0.0

func _get_selected_repair_cost() -> int:
	var dmg: float = get_selected_car_damage()
	if dmg <= 1.0:
		return 0
	return maxi(200, int(dmg * 16.0))

func _unlock_selected_car(use_gold: bool) -> void:
	if _is_car_unlocked(selected_car):
		return
	var p_cash: int = CAR_PRICES_CASH[selected_car] if selected_car < CAR_PRICES_CASH.size() else 4000
	var p_gold: int = CAR_PRICES_GOLD[selected_car] if selected_car < CAR_PRICES_GOLD.size() else 20
	if use_gold:
		if gold_coins < p_gold:
			return
		gold_coins -= p_gold
	else:
		if bank_cash < p_cash:
			return
		bank_cash -= p_cash
	unlocked_cars.append(selected_car)
	_save_tuning()
	_refresh_tuning_ui()
	_refresh_vip_ui()
	_refresh_car_ownership_ui()

func _repair_selected_car(free_via_ad: bool) -> void:
	var cost: int = 0 if free_via_ad else _get_selected_repair_cost()
	if cost > 0 and bank_cash < cost:
		return
	bank_cash -= cost
	if selected_car >= 0 and selected_car < car_damage.size():
		car_damage[selected_car] = 0.0
	_save_tuning()
	_refresh_tuning_ui()
	_refresh_vip_ui()
	_refresh_car_ownership_ui()

func _refresh_car_ownership_ui() -> void:
	for i in range(_car_btns.size()):
		var base_n: String = str(CAR_SPECS[i][0])
		_car_btns[i].text = base_n if _is_car_unlocked(i) else ("🔒 " + base_n)
	var unlocked: bool = _is_car_unlocked(selected_car)
	var dmg: float = get_selected_car_damage()
	var hp_pct: int = clampi(int(round(100.0 - dmg)), 15, 100)
	if _car_status_lbl:
		if not unlocked:
			_car_status_lbl.text = "BLOQUEADO EN CONCESIONARIO · COMPRA PARA CONDUCIR"
			_car_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.22))
		elif dmg > 1.0:
			_car_status_lbl.text = "CHASIS AL %d%% (DAÑO: %d%%) · REPÁRALO ANTES DE CORRER" % [hp_pct, int(round(dmg))]
			_car_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.44, 0.24))
		else:
			_car_status_lbl.text = "EN PROPIEDAD · CHASIS AL 100% (ÓPTIMO)"
			_car_status_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 0.56))
	if _car_unlock_row and _car_buy_cash_btn and _car_buy_gold_btn:
		_car_unlock_row.visible = not unlocked
		if not unlocked:
			var pc: int = CAR_PRICES_CASH[selected_car] if selected_car < CAR_PRICES_CASH.size() else 4000
			var pg: int = CAR_PRICES_GOLD[selected_car] if selected_car < CAR_PRICES_GOLD.size() else 20
			_car_buy_cash_btn.text = "COMPRAR ($%d)" % pc
			_car_buy_cash_btn.disabled = (bank_cash < pc)
			_car_buy_gold_btn.text = "DESBLOQUEAR (%d ◆)" % pg
			_car_buy_gold_btn.disabled = (gold_coins < pg)
	if _car_repair_row and _car_repair_cash_btn:
		_car_repair_row.visible = (unlocked and dmg > 1.0)
		if unlocked and dmg > 1.0:
			var rc: int = _get_selected_repair_cost()
			_car_repair_cash_btn.text = "REPARAR ($%d)" % rc
			_car_repair_cash_btn.disabled = (bank_cash < rc)
	if _start_cta_btn:
		if not unlocked:
			_start_cta_btn.text = "BLOQUEADO · COMPRA ESTE COCHE O ELIGE OTRO"
		else:
			_refresh_start_cta()

func _ensure_ad_overlay() -> void:
	if _ad_overlay and is_instance_valid(_ad_overlay):
		return
	_ad_overlay = PanelContainer.new()
	_ad_overlay.anchor_left = 0.18; _ad_overlay.anchor_right = 0.82
	_ad_overlay.anchor_top = 0.26; _ad_overlay.anchor_bottom = 0.74
	_ad_overlay.z_index = 260
	_ad_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_ad_overlay.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.05, 0.085, 0.98)
	sb.border_color = Color(0.22, 0.88, 1.0, 0.95)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(28)
	_ad_overlay.add_theme_stylebox_override("panel", sb)
	add_child(_ad_overlay)

	var av := VBoxContainer.new()
	av.alignment = BoxContainer.ALIGNMENT_CENTER
	av.add_theme_constant_override("separation", 18)
	_ad_overlay.add_child(av)

	var badge := Label.new()
	badge.text = "ADMOB REWARDED VIDEO  ·  RECOMPENSA OFICIAL"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 18)
	badge.add_theme_color_override("font_color", Color(0.26, 0.90, 1.0))
	av.add_child(badge)

	_ad_title_lbl = Label.new()
	_ad_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ad_title_lbl.add_theme_font_override("font", AAAType.get_title_font())
	_ad_title_lbl.add_theme_font_size_override("font_size", 30)
	_ad_title_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	av.add_child(_ad_title_lbl)

	_ad_bar = ProgressBar.new()
	_ad_bar.custom_minimum_size = Vector2(0, 22)
	_ad_bar.show_percentage = false
	av.add_child(_ad_bar)

	_ad_timer_lbl = Label.new()
	_ad_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ad_timer_lbl.add_theme_font_size_override("font_size", 22)
	_ad_timer_lbl.add_theme_color_override("font_color", Color(0.82, 0.90, 0.98))
	av.add_child(_ad_timer_lbl)

func _start_rewarded_ad(placement_id: String, label_txt: String) -> void:
	if _ad_active:
		return
	_ensure_ad_overlay()
	_ad_placement = placement_id
	_ad_elapsed = 0.0
	_ad_active = true
	if _ad_title_lbl:
		_ad_title_lbl.text = label_txt
	if _ad_overlay:
		_ad_overlay.visible = true

func _complete_rewarded_ad(placement_id: String) -> void:
	if placement_id == "store_cash":
		bank_cash += 2500
	elif placement_id == "store_gold":
		gold_coins += 15
	elif placement_id == "free_workshop_repair":
		_repair_selected_car(true)
		return
	elif placement_id == "double_finish_cash" and not _finish_doubled:
		_finish_doubled = true
		var bonus: int = maxi(1500, _last_finish_cash)
		bank_cash += bonus
		if _double_ad_btn:
			_double_ad_btn.disabled = true
			_double_ad_btn.text = "¡GANANCIA DUPLICADA (+$%d EXTRA)!" % bonus
	_save_tuning()
	_refresh_tuning_ui()
	_refresh_vip_ui()
	_refresh_car_ownership_ui()

func _claim_daily_reward() -> void:
	var today: String = Time.get_date_string_from_system()
	if today == last_daily_day:
		return
	last_daily_day = today
	var c_bonus: int = 1500 + daily_streak * 500
	var g_bonus: int = 5 + daily_streak * 3
	bank_cash += c_bonus
	gold_coins += g_bonus
	daily_streak = (daily_streak % 7) + 1
	_save_tuning()
	_refresh_tuning_ui()
	_refresh_vip_ui()

func _buy_iap_pack(pid: String) -> void:
	if pid == "remove_ads":
		ads_removed = true; bank_cash += 5000; gold_coins += 10
	elif pid == "gold_60":
		bank_cash += 4000; gold_coins += 60
	elif pid == "gold_250":
		bank_cash += 25000; gold_coins += 250
	elif pid == "vip_pass":
		vip_pass = true; ads_removed = true; bank_cash += 12000; gold_coins += 80
	_save_tuning()
	_refresh_tuning_ui()
	_refresh_vip_ui()

func _roll_used_car_offer() -> void:
	var names: Array[String] = ["KAZE S15 TURBO", "APEX GT3 USADO", "STRADALE 458 RS", "VALKYRIE V12"]
	var idx: int = randi() % names.size()
	var buy_p: int = 1000 + idx * 1400
	var rep_p: int = 400 + idx * 450
	var sell_p: int = buy_p + rep_p + 1100 + idx * 750
	_market_flip_offer = {"name": names[idx], "buy": buy_p, "repair": rep_p, "sell": sell_p}

func _on_buy_used_car() -> void:
	if not _owned_flip_car.is_empty():
		return
	var cost: int = int(_market_flip_offer.get("buy", 1200))
	if bank_cash < cost:
		return
	bank_cash -= cost
	_owned_flip_car = _market_flip_offer.duplicate()
	_save_tuning()
	_refresh_tuning_ui()
	_refresh_vip_ui()

func _on_flip_used_car() -> void:
	if _owned_flip_car.is_empty():
		return
	var rep: int = int(_owned_flip_car.get("repair", 400))
	if bank_cash < rep:
		return
	bank_cash -= rep
	bank_cash += int(_owned_flip_car.get("sell", 2600))
	_owned_flip_car.clear()
	_roll_used_car_offer()
	_save_tuning()
	_refresh_tuning_ui()
	_refresh_vip_ui()

func _refresh_vip_ui() -> void:
	_refresh_car_ownership_ui()
	if _vip_wallet_lbl:
		var vtag: String = "  ·  VIP ACTIVO (+50% $)" if vip_pass else ""
		_vip_wallet_lbl.text = "SALDO: $%d   ·   ◆ %d ORO%s" % [bank_cash, gold_coins, vtag]
	if _daily_reward_btn:
		var can_claim: bool = (Time.get_date_string_from_system() != last_daily_day)
		_daily_reward_btn.disabled = not can_claim
		_daily_reward_btn.text = "RECLAMAR RECOMPENSA DIARIA (DÍA %d)" % daily_streak if can_claim else "RECOMPENSA DIARIA YA RECLAMADA HOY"
	if _used_car_lbl and _used_car_buy_btn and _used_car_flip_btn:
		if _owned_flip_car.is_empty():
			_used_car_lbl.text = "SUBASTA DISPONIBLE: %s · Compra: $%d · Reparación: $%d · Venta estimada: $%d" % [_market_flip_offer["name"], _market_flip_offer["buy"], _market_flip_offer["repair"], _market_flip_offer["sell"]]
			_used_car_buy_btn.disabled = (bank_cash < int(_market_flip_offer["buy"]))
			_used_car_flip_btn.disabled = true
		else:
			var profit: int = int(_owned_flip_car["sell"]) - int(_owned_flip_car["buy"]) - int(_owned_flip_car["repair"])
			_used_car_lbl.text = "EN TU TALLER: %s · Repara ($%d) y revende por $%d (+$%d ganancia neta)" % [_owned_flip_car["name"], _owned_flip_car["repair"], _owned_flip_car["sell"], profit]
			_used_car_buy_btn.disabled = true
			_used_car_flip_btn.disabled = (bank_cash < int(_owned_flip_car["repair"]))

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

func _create_pilot_avatar_badge(sz: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var r: float = sz * 0.46
		var center := Vector2(sz * 0.5, sz * 0.5)
		var clean_u: String = driver_name.strip_edges().to_upper()
		if clean_u.is_empty():
			clean_u = "AP"
		var initials: String = clean_u.substr(0, mini(2, clean_u.length()))
		var h_hue: float = fposmod(float(clean_u.hash() & 0xFFFF) * 0.00137, 1.0)
		var ring_col: Color = Color.from_hsv(h_hue, 0.82, 1.0, 1.0)
		if clean_u == "INVITADO":
			ring_col = Color(0.24, 0.84, 1.0, 1.0)
		# Dark carbon shield circle + glowing personalized pilot ring + initials + status dot
		c.draw_circle(center, r, Color(0.06, 0.08, 0.13, 0.98))
		c.draw_arc(center, r, 0.0, TAU, 36, ring_col, maxf(2.2, sz * 0.075), true)
		c.draw_arc(center, r * 0.78, -PI * 0.25, PI * 0.75, 24, Color(1.0, 1.0, 1.0, 0.22), 1.4, true)
		var f_b: Font = AAAType.get_title_font()
		var f_sz: int = maxi(11, int(sz * 0.40))
		c.draw_string(f_b, Vector2(0.0, center.y + float(f_sz) * 0.36), initials, HORIZONTAL_ALIGNMENT_CENTER, sz, f_sz, Color(0.98, 0.99, 1.0, 1.0))
		var dot_col: Color = Color(0.22, 0.98, 0.54, 1.0) if (_turso_db and _turso_db.call("is_cloud_configured")) else Color(0.32, 0.88, 1.0, 1.0)
		c.draw_circle(Vector2(center.x + r * 0.72, center.y + r * 0.72), maxf(3.0, sz * 0.11), dot_col)
	)
	return c

func _refresh_driver_license_header() -> void:
	var lic: String = _get_driver_license_title()
	var lic_col: Color = Color(1.0, 0.84, 0.22) if lic == "LEYENDA GP" else (Color(0.30, 0.92, 1.0) if lic == "ÉLITE GP" else (Color(0.24, 0.94, 0.54) if lic == "PRO GT" else Color(0.86, 0.94, 1.0)))
	if _profile_hdr_lbl:
		_profile_hdr_lbl.text = "PILOTO: %s  ·  %s  ·  v5.0.0" % [driver_name, lic]
		_profile_hdr_lbl.add_theme_color_override("font_color", lic_col)
	if _race_pilot_lbl:
		_race_pilot_lbl.text = "%s  ·  %s" % [driver_name, lic]
		_race_pilot_lbl.add_theme_color_override("font_color", lic_col)
	if _garage_avatar:
		_garage_avatar.queue_redraw()
	if _race_avatar:
		_race_avatar.queue_redraw()
	if _garage_wallet_lbl:
		_garage_wallet_lbl.text = "$%d  ·  ORO %d" % [bank_cash, gold_coins]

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

func _draw_garage_map_preview() -> void:
	if not _garage_map_canvas:
		return
	var sz: Vector2 = _garage_map_canvas.size
	if sz.x < 40.0 or sz.y < 40.0:
		return
	# Motorsport dark glass radar card
	_garage_map_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.055, 0.09, 0.88), true)
	_garage_map_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.20, 0.86, 1.0, 0.55), false, 1.5)
	if _garage_map_pts.size() < 3:
		return
	var min_v := Vector2(1e9, 1e9)
	var max_v := Vector2(-1e9, -1e9)
	for p in _garage_map_pts:
		min_v.x = minf(min_v.x, p.x); min_v.y = minf(min_v.y, p.y)
		max_v.x = maxf(max_v.x, p.x); max_v.y = maxf(max_v.y, p.y)
	var span: Vector2 = Vector2(maxf(max_v.x - min_v.x, 1.0), maxf(max_v.y - min_v.y, 1.0))
	var pad: float = 18.0
	var avail := Vector2(maxf(sz.x - pad * 2.0, 10.0), maxf(sz.y - pad * 2.0 - 16.0, 10.0))
	var sc: float = minf(avail.x / span.x, avail.y / span.y)
	var off := Vector2((sz.x - span.x * sc) * 0.5, 22.0 + (avail.y - span.y * sc) * 0.5)
	var poly := PackedVector2Array()
	for p in _garage_map_pts:
		poly.append(Vector2((p.x - min_v.x) * sc, (p.y - min_v.y) * sc) + off)
	poly.append(poly[0])
	_garage_map_canvas.draw_polyline(poly, Color(0.10, 0.55, 0.85, 0.35), 7.5, true)
	_garage_map_canvas.draw_polyline(poly, Color(0.28, 0.94, 1.0, 0.98), 3.0, true)
	# Start/Finish crimson dot
	_garage_map_canvas.draw_circle(poly[0], 5.5, Color(1.0, 0.22, 0.24, 1.0))
	_garage_map_canvas.draw_arc(poly[0], 7.5, 0.0, TAU, 16, Color(1.0, 1.0, 1.0, 0.90), 1.5, true)
	var f_b: Font = AAAType.get_bold_font()
	_garage_map_canvas.draw_string(f_b, Vector2(10.0, 16.0), "MAPA DEL CIRCUITO: " + _garage_map_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, sz.x - 20.0, 12, Color(0.82, 0.94, 1.0, 0.95))

func set_minimap_track(pts: PackedVector2Array, d_name: String = "Costa Dorada · Avenida", sc_paths: Array[PackedVector2Array] = []) -> void:
	_garage_map_pts = pts
	_garage_map_name = d_name
	if _garage_map_canvas:
		_garage_map_canvas.queue_redraw()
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
	_last_finish_cash = maxi(1500, drift_cash + (2000 if rank == 1 else 1000))
	_finish_doubled = false
	if selected_car >= 0 and selected_car < car_damage.size():
		car_damage[selected_car] = clampf(100.0 - chassis_hp, 0.0, 85.0)
		_save_tuning()
	if _double_ad_btn:
		_double_ad_btn.disabled = false
		_double_ad_btn.text = "DUPLICAR GANANCIA x2 (+$%d · VER ANUNCIO)" % _last_finish_cash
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
	var base_names: Array[String] = [
		"1. COSTA DORADA", "2. NEO DISTRITO", "3. RIVIERA GP", "4. CANYON RALLY", "5. MONTE APEX",
		"6. VOLCÁN INFERNO", "7. SAHARA DUNAS", "8. SELVA ESMERALDA", "9. HYPER OVAL", "10. GLACIAR ÁRTICO",
		"11. MONZA VELOCIDAD", "12. CAÑÓN NOCTURNO", "13. PUERTO INDUSTRIAL", "14. VALLE DE SAKURA", "15. CIUDAD CYBER 2099",
		"16. BOSQUE ROJO", "17. SALAR DE UYUNI", "18. ACANTILADO AZUL", "19. CIRCUITO FÉNIX", "20. TUNDRA BOREAL",
		"21. PIRÁMIDES GIZA", "22. ISLA ESMERALDA", "23. AUTOPISTA SOLAR", "24. CUMBRE TITANIO", "25. APEX FINALE GP",
		"26. AMAZONAS SELVA", "27. TEMPLO MAYA SELVA",
	]
	for ti in range(mini(_trk_btns.size(), 27)):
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
	var city_names: Array[String] = [
		"COSTA DORADA · AVENIDA",
		"NEO DISTRITO · AUTOPISTA",
		"RIVIERA · CIRCUITO GP",
		"CANYON RALLY · TODO TIERRA",
		"MONTE APEX · MONTAÑA",
	]
	var cname: String = city_names[selected_track % 5]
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
		var fnt: Font = AAAType.get_bold_font()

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

			# Silueta aerodinámica esculpida tipo leva de volante F1/GT3 (apunta hacia su dirección)
			var poly: PackedVector2Array
			if is_left:
				poly = PackedVector2Array([
					Vector2(x0 + cut_outer, y0),
					Vector2(x1 - cut_inner, y0),
					Vector2(x1, y0 + cut_inner),
					Vector2(x1, y1 - cut_inner),
					Vector2(x1 - cut_inner, y1),
					Vector2(x0 + cut_outer, y1),
					Vector2(x0, y1 - cut_outer),
					Vector2(x0, y0 + cut_outer),
				])
			else:
				poly = PackedVector2Array([
					Vector2(x0 + cut_inner, y0),
					Vector2(x1 - cut_outer, y0),
					Vector2(x1, y0 + cut_outer),
					Vector2(x1, y1 - cut_outer),
					Vector2(x1 - cut_outer, y1),
					Vector2(x0 + cut_inner, y1),
					Vector2(x0, y1 - cut_inner),
					Vector2(x0, y0 + cut_inner),
				])

			# Sombra 3D proyectada
			if not pressed:
				var sh_poly := PackedVector2Array()
				for p in poly:
					sh_poly.append(p + Vector2(0.0, 6.0))
				cluster.draw_colored_polygon(sh_poly, Color(0.0, 0.0, 0.0, 0.62))

			# Carcasa exterior de fibra de carbono forjado
			var body_col := Color(0.06, 0.24, 0.38, 0.96) if pressed else Color(0.055, 0.070, 0.105, 0.90)
			cluster.draw_colored_polygon(poly, body_col)

			# Placa interior biselada de titanio oscuro cepillado
			var inset: float = 5.0
			var inner_poly := PackedVector2Array()
			var cx: float = (x0 + x1) * 0.5
			var cy: float = (y0 + y1) * 0.5
			for p in poly:
				var dir_c: Vector2 = (Vector2(cx, cy) - p).normalized()
				inner_poly.append(p + dir_c * inset)
			var plate_col := Color(0.10, 0.36, 0.56, 0.94) if pressed else Color(0.11, 0.135, 0.19, 0.92)
			cluster.draw_colored_polygon(inner_poly, plate_col)

			# Textura sutil diagonal de carbono cepillado (líneas limpias)
			var stripe_col := Color(0.75, 0.88, 1.0, 0.10 if pressed else 0.05)
			for si in range(4):
				var frac: float = 0.20 + float(si) * 0.18
				var sx0: float = x0 + w * frac
				cluster.draw_line(Vector2(sx0, y0 + 10.0), Vector2(sx0 - h * 0.22, y1 - 24.0), stripe_col, 1.6, true)

			# Reflejo superior de cristal / metal
			var gloss := PackedVector2Array([
				Vector2(x0 + (cut_outer if is_left else cut_inner), y0 + 3.0),
				Vector2(x1 - (cut_inner if is_left else cut_outer), y0 + 3.0),
				Vector2(x1 - 4.0, y0 + h * 0.34),
				Vector2(x0 + 4.0, y0 + h * 0.34),
			])
			cluster.draw_colored_polygon(gloss, Color(0.92, 0.97, 1.0, 0.20 if pressed else 0.11))

			# Borde exterior metálico + halo LED cian al pulsar
			var accent: Color = Color(0.18, 0.95, 1.0, 1.0) if pressed else Color(0.70, 0.80, 0.92, 0.88)
			var closed := PackedVector2Array(poly)
			closed.append(poly[0])
			cluster.draw_polyline(closed, accent, 3.4 if pressed else 2.4, true)

			# Barra LED indicadora lateral en el borde de giro (estilo volante F1)
			var led_x: float = (x0 + 7.0) if is_left else (x1 - 12.0)
			var led_col: Color = Color(0.20, 0.98, 1.0, 1.0) if pressed else Color(0.24, 0.68, 0.92, 0.55)
			cluster.draw_rect(Rect2(Vector2(led_x, y0 + h * 0.24), Vector2(5.0, h * 0.44)), led_col, true)

			# Remaches Torx en las esquinas internas (haciendo juego con los pedales GT3)
			var bx_in: float = (x1 - 11.0) if is_left else (x0 + 11.0)
			for by in [y0 + 11.0, y1 - 11.0]:
				cluster.draw_circle(Vector2(bx_in, by), 2.4, Color(0.18, 0.22, 0.28, 0.95))
				cluster.draw_arc(Vector2(bx_in, by), 2.4, 0.0, TAU, 10, Color(0.92, 0.96, 1.0, 0.65), 1.0, true)

			# Doble chevron deportivo de alta precisión (‹‹ / ›› estilo superdeportivo)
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

			# Franja inferior limpia con etiqueta profesional grande y legible en móvil
			var lbl_txt: String = "IZQUIERDA" if is_left else "DERECHA"
			var lbl_col: Color = Color(0.26, 0.98, 1.0, 1.0) if pressed else Color(0.92, 0.96, 1.0, 0.98)
			cluster.draw_string(fnt, Vector2(x0, y1 - 12.0), lbl_txt, HORIZONTAL_ALIGNMENT_CENTER, w, 24, lbl_col)
	)
	return cluster

func _make_car_pedal(is_gas: bool, key_name: String, al: float, ar: float, at: float, ab: float) -> Control:
	# 100% Pro Motorsport GT3/F1 CNC-Machined Carbon & Titanium Pedals (matching ProSteerCluster!)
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
		var fnt: Font = AAAType.get_bold_font()

		# Brazo hidráulico doble CNC superior (estilo pedalera Tilton / F1 real)
		var arm_w: float = sz.x * 0.28
		var arm_x: float = (sz.x - arm_w) * 0.5
		var arm_h: float = sz.y * 0.14 + press_shift
		ctrl.draw_rect(Rect2(Vector2(arm_x, 0.0), Vector2(arm_w, arm_h)), Color(0.08, 0.10, 0.14, 0.95), true)
		ctrl.draw_rect(Rect2(Vector2(arm_x + 3.0, 0.0), Vector2(arm_w * 0.28, arm_h)), Color(0.72, 0.80, 0.90, 0.55), true)
		ctrl.draw_rect(Rect2(Vector2(arm_x + arm_w - 3.0 - arm_w * 0.22, 0.0), Vector2(arm_w * 0.22, arm_h)), Color(0.55, 0.62, 0.72, 0.40), true)

		# Silueta biselada octogonal-trapezoidal deportiva GT3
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

		# Sombra 3D proyectada
		if not pressed:
			var sh_p := PackedVector2Array()
			for p in outer_poly:
				sh_p.append(p + Vector2(3.0, 7.0))
			ctrl.draw_colored_polygon(sh_p, Color(0.0, 0.0, 0.0, 0.65))

		# Carcasa exterior de fibra de carbono forjado oscuro
		var body_col := Color(accent.r * 0.22, accent.g * 0.24, accent.b * 0.22, 0.96) if pressed else Color(0.055, 0.068, 0.098, 0.94)
		ctrl.draw_colored_polygon(outer_poly, body_col)

		# Placa interior CNC de titanio oscuro cepillado
		var cx: float = sz.x * 0.5
		var cy: float = (top_y + bot_y) * 0.5
		var inner_poly := PackedVector2Array()
		for p in outer_poly:
			var d_c: Vector2 = (Vector2(cx, cy) - p).normalized()
			inner_poly.append(p + d_c * 5.0)
		var plate_col := Color(accent.r * 0.30 + 0.08, accent.g * 0.30 + 0.09, accent.b * 0.28 + 0.10, 0.96) if pressed else Color(0.13, 0.16, 0.22, 0.94)
		ctrl.draw_colored_polygon(inner_poly, plate_col)

		# Reflejo metálico diagonal de titanio cepillado
		var sheen := PackedVector2Array([
			inner_poly[0],
			Vector2(lerpf(inner_poly[0].x, inner_poly[1].x, 0.56), inner_poly[0].y),
			Vector2(lerpf(inner_poly[5].x, inner_poly[4].x, 0.32), inner_poly[5].y),
			inner_poly[6],
			inner_poly[7],
		])
		ctrl.draw_colored_polygon(sheen, Color(0.94, 0.98, 1.0, 0.16 if pressed else 0.10))

		# Contorno metálico biselado + halo LED al pisar
		var rim := PackedVector2Array(outer_poly)
		rim.append(outer_poly[0])
		ctrl.draw_polyline(rim, accent if pressed else Color(0.72, 0.80, 0.92, 0.86), 3.4 if pressed else 2.3, true)

		# Barra LED superior de telemetría (verde brillante = acelerar, rojo carmesí = frenar)
		var led_l: float = top_in + cut + 4.0
		var led_w: float = maxf((sz.x - (top_in + cut) * 2.0) - 8.0, 14.0)
		ctrl.draw_rect(Rect2(Vector2(led_l, top_y + 7.0), Vector2(led_w, 5.5)), accent if pressed else Color(accent.r, accent.g, accent.b, 0.72), true)

		# 4 remaches Torx en las esquinas
		for rp in [
			Vector2(top_in + 12.0, top_y + 18.0),
			Vector2(sz.x - top_in - 12.0, top_y + 18.0),
			Vector2(sz.x - bot_in - 12.0, bot_y - 30.0),
			Vector2(bot_in + 12.0, bot_y - 30.0),
		]:
			ctrl.draw_circle(rp, 2.5, Color(0.16, 0.20, 0.26, 0.96))
			ctrl.draw_arc(rp, 2.5, 0.0, TAU, 10, Color(0.92, 0.96, 1.0, 0.70), 1.0, true)

		# Ranuras de goma antideslizantes + perforaciones de aligeramiento GT3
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
			# Banda de goma vulcanizada antideslizante + filo metálico
			ctrl.draw_rect(Rect2(Vector2(lx, ry - 4.0), Vector2(gw, 8.0)), Color(0.05, 0.06, 0.09, 0.96), true)
			ctrl.draw_rect(Rect2(Vector2(lx + 2.0, ry - 4.0), Vector2(maxf(gw - 4.0, 6.0), 1.8)), Color(accent.r, accent.g, accent.b, 0.55) if pressed else Color(0.60, 0.70, 0.84, 0.48), true)
			# Orificios CNC perforados entre bandas
			var cols: int = 2 if is_gas else 3
			var hy: float = ry + step_y * 0.48
			if hy < end_y - 6.0:
				for c_idx in range(cols):
					var hx: float = lerpf(lx + 4.0, rx - 4.0, float(c_idx + 1) / float(cols + 1))
					ctrl.draw_circle(Vector2(hx, hy), 3.8, Color(0.05, 0.06, 0.09, 0.98))
					ctrl.draw_arc(Vector2(hx, hy), 3.8, 0.0, TAU, 12, Color(0.84, 0.90, 0.98, 0.62), 1.1, true)

		# Placa inferior oscura de alto contraste + etiqueta profesional grande (25px para móvil!)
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
	# 100% Pro Motorsport Vector Icon Buttons (carbon-titanium housing + crisp custom icon, 0% FPS cost!)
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
		var fnt: Font = AAAType.get_bold_font()

		if is_circle:
			# Sombra 3D circular
			if not pressed:
				ctrl.draw_circle(Vector2(cx, cy + 5.0), r + 1.0, Color(0.0, 0.0, 0.0, 0.62))
			# Carcasa exterior de fibra de carbono oscuro
			var outer_c := Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.28, 0.96) if pressed else Color(0.055, 0.070, 0.105, 0.92)
			ctrl.draw_circle(Vector2(cx, cy), r, outer_c)
			# Placa interior CNC de titanio oscuro
			var inner_c := Color(accent.r * 0.40 + 0.06, accent.g * 0.40 + 0.06, accent.b * 0.40 + 0.08, 0.95) if pressed else Color(0.11, 0.14, 0.20, 0.94)
			ctrl.draw_circle(Vector2(cx, cy), r - 5.0, inner_c)
			# Reflejo superior tipo cristal
			ctrl.draw_arc(Vector2(cx, cy), r - 6.0, -PI * 0.85, -PI * 0.15, 24, Color(0.95, 0.98, 1.0, 0.26 if pressed else 0.16), 3.0, true)
			# Anillo LED exterior + bisel interior
			ctrl.draw_arc(Vector2(cx, cy), r, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 1.0) if pressed else accent, 3.6 if pressed else 2.6, true)
			ctrl.draw_arc(Vector2(cx, cy), r - 4.5, 0.0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.45), 1.4, true)
		else:
			# Pod octogonal deportivo CNC (para Cámara y Volver a Pista)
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

		# === FIGURA VECTORIAL PROFESIONAL SEGÚN FUNCIÓN ===
		var ic_y: float = cy - r * 0.14
		var s: float = r * 0.56
		var ic_col: Color = Color(1.0, 1.0, 1.0, 1.0) if pressed else Color(0.95, 0.98, 1.0, 0.96)
		var hi_col: Color = Color(1.0, 1.0, 1.0, 1.0) if pressed else accent

		if icon_type == "nitro":
			# Emblema profesional: Tanque N2O + Llama/Rayo Turbo
			var bw: float = s * 0.58
			var bh: float = s * 0.92
			var bx: float = cx - bw * 0.62
			var by: float = ic_y - bh * 0.46
			# Válvula superior del cilindro
			ctrl.draw_rect(Rect2(Vector2(bx + bw * 0.30, by - bh * 0.20), Vector2(bw * 0.40, bh * 0.18)), ic_col, true)
			ctrl.draw_rect(Rect2(Vector2(bx + bw * 0.14, by - bh * 0.26), Vector2(bw * 0.72, bh * 0.09)), hi_col, true)
			# Cuerpo presurizado N2O
			ctrl.draw_rect(Rect2(Vector2(bx, by), Vector2(bw, bh)), hi_col, true)
			ctrl.draw_rect(Rect2(Vector2(bx + 2.0, by + bh * 0.22), Vector2(bw - 4.0, bh * 0.34)), Color(0.05, 0.08, 0.13, 0.92), true)
			ctrl.draw_string(fnt, Vector2(bx, by + bh * 0.49), "N2O", HORIZONTAL_ALIGNMENT_CENTER, bw, int(maxf(s * 0.32, 9.0)), ic_col)
			# Rayo / llama turbo al costado derecho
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
			# Emblema automotriz real de Freno de Mano / Derrape: (( P ))
			var dr: float = s * 0.56
			ctrl.draw_arc(Vector2(cx, ic_y), dr, 0.0, TAU, 28, ic_col, 3.0, true)
			# Pinzas de freno curvas a izquierda y derecha
			ctrl.draw_arc(Vector2(cx, ic_y), dr + s * 0.24, PI * 0.72, PI * 1.28, 16, hi_col, 3.6, true)
			ctrl.draw_arc(Vector2(cx, ic_y), dr + s * 0.24, -PI * 0.28, PI * 0.28, 16, hi_col, 3.6, true)
			ctrl.draw_string(fnt, Vector2(cx - dr, ic_y + dr * 0.42), "P", HORIZONTAL_ALIGNMENT_CENTER, dr * 2.0, int(maxf(dr * 1.25, 14.0)), hi_col)

		elif icon_type == "camera":
			# Emblema profesional de Cámara Deportiva con lente óptico
			var cw: float = s * 1.28
			var ch: float = s * 0.80
			var cx0: float = cx - cw * 0.5
			var cy0: float = ic_y - ch * 0.44
			# Visor superior trapezoidal
			var hump := PackedVector2Array([
				Vector2(cx - cw * 0.24, cy0),
				Vector2(cx - cw * 0.16, cy0 - ch * 0.22),
				Vector2(cx + cw * 0.16, cy0 - ch * 0.22),
				Vector2(cx + cw * 0.24, cy0),
			])
			ctrl.draw_colored_polygon(hump, ic_col)
			# Cuerpo de la cámara
			ctrl.draw_rect(Rect2(Vector2(cx0, cy0), Vector2(cw, ch)), ic_col, true)
			# Lente óptico concéntrico + destello
			var lr: float = ch * 0.34
			ctrl.draw_circle(Vector2(cx, cy0 + ch * 0.52), lr + 2.5, Color(0.06, 0.08, 0.12, 0.96))
			ctrl.draw_arc(Vector2(cx, cy0 + ch * 0.52), lr, 0.0, TAU, 24, hi_col, 2.4, true)
			ctrl.draw_circle(Vector2(cx - lr * 0.28, cy0 + ch * 0.52 - lr * 0.28), lr * 0.22, Color(1.0, 1.0, 1.0, 0.88))
			# Luz piloto roja de grabación
			ctrl.draw_circle(Vector2(cx0 + cw * 0.84, cy0 + ch * 0.22), 2.8, Color(1.0, 0.22, 0.24, 1.0))

		elif icon_type == "reset":
			# Emblema profesional de Retorno / Reinicio a Pista (flecha circular 270°)
			var rr: float = s * 0.58
			ctrl.draw_arc(Vector2(cx, ic_y), rr, -PI * 0.35, PI * 1.25, 28, ic_col, 3.8, true)
			# Punta de flecha nítida al final del arco
			var ang: float = -PI * 0.35
			var tip := Vector2(cx + cos(ang) * rr, ic_y + sin(ang) * rr)
			var head := PackedVector2Array([
				tip + Vector2(s * 0.12, -s * 0.26),
				tip + Vector2(s * 0.16, s * 0.24),
				tip + Vector2(-s * 0.28, s * 0.06),
			])
			ctrl.draw_colored_polygon(head, hi_col)

		# Etiqueta profesional nítida debajo del ícono (compacta para no tapar la pista)
		var lbl_y: float = (cy + r * 0.78) if is_circle else (sz.y - (8.0 if pressed else 11.0))
		ctrl.draw_string(fnt, Vector2(0.0, lbl_y), label_txt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 15, hi_col)
	)
	return ctrl

func _build_mobile_touch_controls() -> void:
	var show_by_default: bool = OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()
	var show_toggle_bar: bool = OS.has_feature("web") or show_by_default
	_touch_root = Control.new()
	_touch_root.name = "MobileTouchControls"
	_touch_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_root.modulate = Color(1.0, 1.0, 1.0, 0.84)
	_touch_root.z_index = 50
	_touch_root.visible = show_by_default
	_hud_root.add_child(_touch_root)

	var ps_blue := Color(0.20, 0.82, 1.0, 0.96)
	var ps_amb  := Color(1.0, 0.68, 0.18, 0.96)
	var ps_grn  := Color(0.22, 0.92, 0.62, 0.95)
	var ps_wht  := Color(0.86, 0.90, 0.96, 0.92)

	# === LADO IZQUIERDO: LEVAS DE DIRECCIÓN COMPACTAS Y ERGONÓMICAS (DEJAN LA PISTA LIBRE!) ===
	_touch_root.add_child(_make_pro_steer_cluster(0.015, 0.245, 0.74, 0.96))

	# === LADO DERECHO: PEDALES COMPACTOS PRO (FRENO A LA IZQ · ACELERADOR A LA DER) ===
	_touch_root.add_child(_make_car_pedal(false, "brake", 0.755, 0.860, 0.74, 0.96))
	_touch_root.add_child(_make_car_pedal(true,  "gas",   0.875, 0.985, 0.68, 0.96))

	# === BOTONES SECUNDARIOS COMPACTOS CON FIGURAS PRO (NITRO · DRIFT · CÁMARA · PISTA) ===
	_touch_root.add_child(_make_pro_icon_pad("nitro",  "NITRO",  ps_blue, "nitro", 0.890, 0.985, 0.52, 0.66, true))
	_touch_root.add_child(_make_pro_icon_pad("drift",  "DRIFT",  ps_amb,  "drift", 0.765, 0.860, 0.58, 0.72, true))
	_touch_root.add_child(_make_pro_icon_pad("camera", "CÁMARA", ps_wht,  "",      0.015, 0.115, 0.59, 0.72, false, func(): touch_cam_requested.emit()))
	_touch_root.add_child(_make_pro_icon_pad("reset",  "PISTA",  ps_blue, "",      0.125, 0.225, 0.59, 0.72, false, func(): touch_reset_requested.emit()))

	# === BARRA SUPERIOR DE CONTROLES (GRANDE Y CLARA PARA TELÉFONO) ===
	var top_bar := HBoxContainer.new()
	top_bar.anchor_left = 1.0; top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0; top_bar.anchor_bottom = 0.0
	top_bar.offset_left = -860; top_bar.offset_right = -18
	top_bar.offset_top = 88; top_bar.offset_bottom = 152
	top_bar.alignment = BoxContainer.ALIGNMENT_END
	top_bar.add_theme_constant_override("separation", 12)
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
	b_auto.add_theme_font_size_override("font_size", 24)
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
	b_pause.add_theme_font_size_override("font_size", 24)
	b_pause.add_theme_stylebox_override("normal", pill_sb)
	b_pause.add_theme_stylebox_override("hover", pill_sb)
	b_pause.add_theme_stylebox_override("pressed", pill_on)
	b_pause.pressed.connect(func(): touch_pause_requested.emit())
	top_bar.add_child(b_pause)

	var b_tog := Button.new()
	b_tog.text = "CONTROLES: ON" if show_by_default else "CONTROLES: OFF"
	b_tog.focus_mode = Control.FOCUS_NONE
	b_tog.add_theme_font_override("font", AAAType.get_bold_font())
	b_tog.add_theme_font_size_override("font_size", 24)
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

func _rescale_responsive_tree(node: Node, scale_f: float, is_narrow: bool) -> void:
	if node is GridContainer:
		var gc := node as GridContainer
		if not gc.has_meta("_base_cols"):
			gc.set_meta("_base_cols", gc.columns)
		var base_c: int = int(gc.get_meta("_base_cols"))
		if is_narrow and base_c >= 3:
			gc.columns = 2
		elif is_narrow and base_c == 2:
			gc.columns = 1
		else:
			gc.columns = base_c
	elif node is Button:
		var btn := node as Button
		if not btn.has_meta("_base_h"):
			btn.set_meta("_base_h", btn.custom_minimum_size.y)
			btn.set_meta("_base_w", btn.custom_minimum_size.x)
			btn.set_meta("_base_fs", btn.get_theme_font_size("font_size"))
		var bh: float = float(btn.get_meta("_base_h"))
		var bw: float = float(btn.get_meta("_base_w"))
		var bfs: int = int(btn.get_meta("_base_fs"))
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if bh > 0.0:
			btn.custom_minimum_size.y = clampf(bh * scale_f, 54.0, maxf(bh * 1.35, 96.0))
		if bw > 0.0:
			btn.custom_minimum_size.x = clampf(bw * scale_f, 84.0, maxf(bw * 1.35, 220.0))
		if bfs > 0:
			btn.add_theme_font_size_override("font_size", clampi(int(round(float(bfs) * scale_f)), 18, maxi(int(round(float(bfs) * 1.35)), 34)))
	elif node is Label:
		var lbl := node as Label
		if not lbl.has_meta("_base_fs"):
			lbl.set_meta("_base_fs", lbl.get_theme_font_size("font_size"))
			lbl.set_meta("_base_w", lbl.custom_minimum_size.x)
		var lfs: int = int(lbl.get_meta("_base_fs"))
		var lw: float = float(lbl.get_meta("_base_w"))
		if lfs > 0:
			lbl.add_theme_font_size_override("font_size", clampi(int(round(float(lfs) * scale_f)), 18, maxi(int(round(float(lfs) * 1.35)), 64)))
		if lw > 0.0:
			lbl.custom_minimum_size.x = clampf(lw * scale_f, 110.0, maxf(lw * 1.35, 260.0))
	elif node is LineEdit:
		var le := node as LineEdit
		if not le.has_meta("_base_h"):
			le.set_meta("_base_h", le.custom_minimum_size.y)
			le.set_meta("_base_fs", le.get_theme_font_size("font_size"))
		le.custom_minimum_size.y = clampf(float(le.get_meta("_base_h")) * scale_f, 56.0, 96.0)
		var lefs: int = int(le.get_meta("_base_fs"))
		if lefs > 0:
			le.add_theme_font_size_override("font_size", clampi(int(round(float(lefs) * scale_f)), 20, maxi(int(round(float(lefs) * 1.35)), 34)))
	elif node is CheckBox:
		var cb := node as CheckBox
		if not cb.has_meta("_base_fs"):
			cb.set_meta("_base_fs", cb.get_theme_font_size("font_size"))
		var cbfs: int = int(cb.get_meta("_base_fs"))
		if cbfs > 0:
			cb.add_theme_font_size_override("font_size", clampi(int(round(float(cbfs) * scale_f)), 18, maxi(int(round(float(cbfs) * 1.35)), 30)))
	elif node is ProgressBar:
		var pb := node as ProgressBar
		if not pb.has_meta("_base_h"):
			pb.set_meta("_base_h", pb.custom_minimum_size.y)
		pb.custom_minimum_size.y = clampf(float(pb.get_meta("_base_h")) * scale_f, 12.0, 28.0)
	for ch in node.get_children():
		_rescale_responsive_tree(ch, scale_f, is_narrow)

func _apply_responsive_layout() -> void:
	var vp := get_viewport()
	if not vp:
		return
	var sz: Vector2 = vp.get_visible_rect().size
	if sz.x < 10.0 or sz.y < 10.0:
		return
	var is_portrait: bool = sz.y > sz.x
	var is_touch_dev: bool = DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("ios")
	var is_mobile_landscape: bool = (not is_portrait) and (is_touch_dev or sz.y < 620.0 or sz.x < 960.0)
	# En teléfono/tablet AGRANDAMOS botones y texto (1.18x) en vez de encogerlos sobre el lienzo 1080p!
	var scale_f: float = 1.18 if is_touch_dev else clampf(minf(sz.x / 1280.0, sz.y / 720.0), 0.85, 1.0)
	var is_narrow: bool = is_portrait or sz.x < 680.0
	if is_portrait:
		if _login_panel:
			_login_panel.anchor_left = 0.03; _login_panel.anchor_right = 0.97
			_login_panel.anchor_top = 0.24; _login_panel.anchor_bottom = 0.98
		if _garage_panel:
			# En vertical: la mitad superior (0%..43%) queda 100% libre para ver el carro y la pista 3D!
			_garage_panel.anchor_left = 0.015; _garage_panel.anchor_right = 0.985
			_garage_panel.anchor_top = 0.43; _garage_panel.anchor_bottom = 0.99
		if _finish_panel:
			_finish_panel.anchor_left = 0.02; _finish_panel.anchor_right = 0.98
			_finish_panel.anchor_top = 0.02; _finish_panel.anchor_bottom = 0.98
		if _pause_panel:
			_pause_panel.anchor_left = 0.06; _pause_panel.anchor_right = 0.94
			_pause_panel.anchor_top = 0.12; _pause_panel.anchor_bottom = 0.88
	elif is_mobile_landscape:
		if _login_panel:
			_login_panel.anchor_left = 0.015; _login_panel.anchor_right = 0.50
			_login_panel.anchor_top = 0.02; _login_panel.anchor_bottom = 0.98
		if _garage_panel:
			# En celular horizontal: barra izquierda 48%, dejando toda la derecha libre para el carro 3D!
			_garage_panel.anchor_left = 0.015; _garage_panel.anchor_right = 0.48
			_garage_panel.anchor_top = 0.02; _garage_panel.anchor_bottom = 0.98
		if _finish_panel:
			_finish_panel.anchor_left = 0.02; _finish_panel.anchor_right = 0.98
			_finish_panel.anchor_top = 0.02; _finish_panel.anchor_bottom = 0.98
		if _pause_panel:
			_pause_panel.anchor_left = 0.18; _pause_panel.anchor_right = 0.82
			_pause_panel.anchor_top = 0.08; _pause_panel.anchor_bottom = 0.92
	else:
		if _login_panel:
			_login_panel.anchor_left = 0.015; _login_panel.anchor_right = 0.44
			_login_panel.anchor_top = 0.03; _login_panel.anchor_bottom = 0.97
		if _garage_panel:
			# En PC: panel flotante sleek de vidrio (42% izquierda), 58% derecho 100% despejado!
			_garage_panel.anchor_left = 0.015; _garage_panel.anchor_right = 0.42
			_garage_panel.anchor_top = 0.025; _garage_panel.anchor_bottom = 0.975
		if _finish_panel:
			_finish_panel.anchor_left = 0.12; _finish_panel.anchor_right = 0.88
			_finish_panel.anchor_top = 0.04; _finish_panel.anchor_bottom = 0.96
		if _pause_panel:
			_pause_panel.anchor_left = 0.34; _pause_panel.anchor_right = 0.66
			_pause_panel.anchor_top = 0.18; _pause_panel.anchor_bottom = 0.82
	if _login_panel:
		_rescale_responsive_tree(_login_panel, scale_f, is_narrow)
	if _garage_panel:
		_rescale_responsive_tree(_garage_panel, scale_f, is_narrow)
	if _pause_panel:
		_rescale_responsive_tree(_pause_panel, scale_f, is_narrow)
	if _finish_panel:
		_rescale_responsive_tree(_finish_panel, scale_f, is_narrow)
