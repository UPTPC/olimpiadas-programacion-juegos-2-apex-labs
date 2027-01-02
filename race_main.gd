extends Node3D
## APEX VELOCITY GRAND PRIX — Main Race Controller
## Orchestrates the 3D Showroom Camera, 3 Selectable Supercars, Starting Grid,
## 3-2-1-GO Countdown, Smart Overtaking AI Rivals, Best-Lap Ghost Car Replay,
## Photo Mode [P], Live Daytime Weather [F3], Lap/Position Telemetry & Podium.

# Scripts cargados dinámicamente (sin preload fijo) para que las actualizaciones OTA en línea
# reemplacen botones, música, física y HUD al instante sin tener que cerrar la app.
const REAL_HDRI_PATH: String = "res://assets_pro/tracks/venice_sunset_2k.hdr"

static func _load_script(path: String) -> GDScript:
	return load(path) as GDScript

var total_laps: int = 3
var _in_pause: bool = false
var _esc_prev: bool = false
var _top_speed_kmh: int = 0
var _prev_rank: int = 4
var _combo_mult: int = 1
var _combo_timer: float = 0.0

var track: Node3D = null
var player_car: CharacterBody3D = null
var rivals: Array = []
var police_car: Node3D = null
var traffic_mgr: Node3D = null
var hud: CanvasLayer = null
var _hdri_sky_mat: PanoramaSkyMaterial = null

var _showroom_cam: Camera3D = null
var _photo_cam: Camera3D = null
var _showroom_angle: float = 0.65
var _showroom_pitch: float = 1.80
var _showroom_dragging: bool = false
var _photo_dist: float = 5.4
var _photo_height: float = 1.65
var _photo_taking_shot: bool = false
var _in_garage: bool = true
var _in_photo_mode: bool = false
var _race_running: bool = false
var _race_finished: bool = false
var _race_time: float = 0.0

# Lap timing & Best-Lap Ghost Car recording/replay
var _current_lap_start: float = 0.0
var _last_recorded_lap: int = 1
var _best_lap_time: float = 9999.0
var _cur_lap_samples: Array = []
var _best_lap_samples: Array = []
var _ghost_sample_accum: float = 0.0
var _ghost_node: Node3D = null

var _weather_idx: int = 0
var _gfx_quality: int = 0 # 0=ALTO, 1=MEDIO, 2=ULTRA-LIGERO
var _f1_prev: bool = false
var _f2_prev: bool = false
var _f3_prev: bool = false
var _f4_prev: bool = false
var _f6_prev: bool = false
var _f7_prev: bool = false
var _l_prev: bool = false
var _t_prev: bool = false
var _spectate_idx: int = 0
var _spectate_cam: Camera3D = null
var _low_fps_accum: float = 0.0
var _auto_downgraded: bool = false
var _m_prev: bool = false
var _v_prev: bool = false
var _p_prev: bool = false
var _music: AudioStreamPlayer = null
var _siren: AudioStreamPlayer = null
var _online_mgr: Node = null
var _sb_charge: float = 100.0
var _sb_active: bool = false
var _game_mode: int = 0 # 0=GP, 1=RELOJ, 2=DRIFT, 3=FUGA, 4=JEFE 1v1, 5=COPA 3C, 6=2P LOCAL
var _cup_round: int = 0
var _cup_points: int = 0
var _drift_gold_awarded: bool = false
var _skip_rpc_broadcast: bool = false
var _sp_at_risk: int = 0
var _sp_mult: int = 1
var _sp_bank_cd: float = 0.0
var _sp_bust_cd: float = 0.0
var _lightning_timer: float = 7.5
var _lightning_flash: float = 0.0
var _cine_slowmo_timer: float = 0.0
var _lap_splits: Array[String] = []
var _cur_lap_top_kmh: int = 0
var _idle_garage_timer: float = 0.0
var _in_attract_mode: bool = false
var _saved_race_cfg: Array = []
var _radio_cooldown: float = 6.0
var _finish_cam: Camera3D = null
var _rain_particles: GPUParticles3D = null
var _biome_particles: CPUParticles3D = null
var _sky_mat: ShaderMaterial = null
var _sun: DirectionalLight3D = null
var _env: Environment = null

# GP Official Sector Timing (S1 / S2 / S3)
var _cur_sector: int = 0
var _sector_start_t: float = 0.0
var _best_sectors: Array[float] = [999.0, 999.0, 999.0]

# Instant TV Action Replay (15s ring buffer at 20 Hz)
var _replay_buf: Array = []
var _replay_accum: float = 0.0
var _in_replay: bool = false
var _replay_idx: float = 0.0
var _replay_cam: Camera3D = null
var _replay_saved_pos: Vector3 = Vector3.ZERO
var _replay_saved_basis: Basis = Basis.IDENTITY
var _replay_last_cam_idx: int = -1

# Engineering Performance Profiler [F8] + Adaptive WebGL2 Quality Engine
var _f8_prev: bool = false
var _prof_accum: float = 0.0
var _web_auto_enabled: bool = true
var _is_mobile_web: bool = false
var _web_auto_tier: int = 2 # PC Web starts at ALTO (100% + MSAA 2x + Shadows + Glow); Mobile Web auto-starts at fast Tier 0!
var _web_downgrades: int = 0
var _web_fps_accum: float = 0.0
var _web_fps_frames: int = 0
var _web_good_streak: int = 0
var _web_cooldown: float = 1.8

# Local 2-Player Split-Screen Mode (_game_mode == 6)
var player2_car: CharacterBody3D = null
var _split_layer: CanvasLayer = null
var _split_cam1: Camera3D = null
var _split_cam2: Camera3D = null
var _split_p1_lbl: Label = null
var _split_p2_lbl: Label = null

# Dynamic Time-of-Day Cycle, AI Radio & 45s Jury Challenges (_game_mode == 7)
var _dyn_cycle_t: float = 0.0
var _ai_radio_cd: float = 12.0
var _challenge_idx: int = 0
var _challenge_timer: float = 45.0
var _challenge_done: bool = false
var _challenge_won: bool = false

# TV Broadcast Grid Intro Camera (3-2-1 sweep) & 0-100 / 0-200 / 0-300 KM/H Benchmarks
var _in_grid_intro: bool = false
var _grid_intro_t: float = 0.0
var _grid_intro_cam: Camera3D = null
var _t_0_100: float = 0.0
var _t_0_200: float = 0.0
var _t_0_300: float = 0.0
var _whoosh_cd: float = 0.0

# Event-driven Web HUD bridge state (zero per-frame JavaScriptBridge calls!)
var _web_hud_state: String = ""
var _web_hud_lap: int = -1
var _web_hud_pos: int = -1
var _web_cb_pause: Variant = null
var _web_cb_mute: Variant = null

# AAA Need for Speed Modular Systems (v5.0.0)
var _race_path: Path3D = null
var _checkpoints_root: Node3D = null
var _race_mgr: Node = null
var _nitro_fx_rect: ColorRect = null
var _nitro_fx_mat: ShaderMaterial = null
var _nitro_fx_intensity: float = 0.0
var _nfs_hud: CanvasLayer = null
var _nfs_rivals: Array[Node3D] = []
var _use_nfs_mode: bool = false
var _slipstream_toast_cd: float = 0.0
var _busted_timer: float = 0.0
var _busted_triggered: bool = false
var _nfs_ghost_samples: Array = []
var _nfs_best_ghost: Array = []
var _nfs_ghost_accum: float = 0.0
var _nfs_ghost_lap_t: float = 0.0
var _nfs_ghost_prev_lap: int = 1
var _nfs_ghost_mi: MeshInstance3D = null

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var is_ultra: bool = OS.has_feature("ultra_edition") or (not OS.has_feature("web") and not OS.has_feature("android"))
	_is_mobile_web = (OS.has_feature("android") and not is_ultra) or (OS.has_feature("web") and (OS.has_feature("web_android") or OS.has_feature("web_ios") or DisplayServer.is_touchscreen_available()))
	if is_ultra:
		_web_auto_enabled = false
		call_deferred("_apply_ultra_photoreal_pipeline")
	elif OS.has_feature("android"):
		_web_auto_tier = 1
		call_deferred("_apply_web_auto_tier", 1)
	elif _is_mobile_web:
		_web_auto_tier = 0

	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we:
		_env = we.environment
		if _env and _env.sky and _env.sky.sky_material is ShaderMaterial:
			_sky_mat = _env.sky.sky_material as ShaderMaterial
	_sun = get_node_or_null("SunLight") as DirectionalLight3D

	# Cargar cielo fotográfico HDRI 2K real en TODAS las plataformas para reflejos reales en la carrocería!
	if ResourceLoader.exists(REAL_HDRI_PATH):
		var hdr_tex := load(REAL_HDRI_PATH) as Texture2D
		if hdr_tex:
			_hdri_sky_mat = PanoramaSkyMaterial.new()
			_hdri_sky_mat.panorama = hdr_tex
			_hdri_sky_mat.energy_multiplier = 0.78

	# Load .glb supercars on-demand (avoids loading all 42MB of 3 models upfront -> faster boot & less RAM!)

	# 1. Build Selected Circuit ONCE (avoids double-building Track 0 + Track N when coming from 3D Garage!)
	var gc_init := get_node_or_null("/root/GameConfig")
	var from_3d_menu: bool = (gc_init != null and bool(gc_init.get("launched_from_3d_menu")))
	var init_track_idx: int = 0
	if from_3d_menu:
		init_track_idx = clampi(int(gc_init.get("selected_track_index")), 0, 26)
	_build_track_and_grid(init_track_idx)

	# 4. Orbiting 3D Showroom Camera
	_showroom_cam = Camera3D.new()
	_showroom_cam.name = "ShowroomCamera"
	_showroom_cam.fov = 50.0
	_showroom_cam.far = 1800.0
	_showroom_cam.cull_mask &= ~(1 << 19)
	add_child(_showroom_cam)
	_showroom_cam.current = true

	# Wire AAA Modular Nodes from main.tscn
	_race_path = get_node_or_null("RacePath") as Path3D
	_checkpoints_root = get_node_or_null("Checkpoints") as Node3D
	_race_mgr = get_node_or_null("RaceManager")
	var nfx_rect := get_node_or_null("NitroFXLayer/NitroFXRect") as ColorRect
	if nfx_rect and nfx_rect.material is ShaderMaterial:
		_nitro_fx_rect = nfx_rect
		_nitro_fx_mat = nfx_rect.material as ShaderMaterial
		_nitro_fx_rect.visible = false
	_nfs_hud = get_node_or_null("NFSRacingHUD") as CanvasLayer
	if _nfs_hud and _nfs_hud.has_method("set_race_hud_visible"):
		_nfs_hud.call("set_race_hud_visible", false)
	_sync_race_path_from_track()

	# 5. Build Legacy Racing HUD & Garage Login ONLY when NOT launching from 3D Showroom (eliminates double HUD overhead!)
	if not from_3d_menu:
		hud = _load_script("res://racing_hud.gd").new()
		hud.name = "RacingHUD"
		add_child(hud)
		hud.set_minimap_track(track.get_minimap_points(), str(track.track_display_name), track.get_shortcut_minimap_paths())
		hud.track_preview_changed.connect(_on_track_changed)
		hud.car_preview_changed.connect(func(style_idx: int):
			if player_car and player_car.has_method("set_car_style"):
				player_car.set_car_style(style_idx)
		)
		hud.paint_preview_changed.connect(func(c: Color):
			if player_car and player_car.has_method("set_paint_color"):
				player_car.set_paint_color(c)
		)
		hud.paint_finish_preview_changed.connect(func(fmode: int):
			if player_car and player_car.has_method("set_paint_finish"):
				player_car.set_paint_finish(fmode)
		)
		hud.gt3_wing_preview_changed.connect(func(en: bool):
			if player_car and player_car.has_method("set_gt3_wing_enabled"):
				player_car.set_gt3_wing_enabled(en)
		)
		hud.underglow_preview_changed.connect(func(c: Color):
			if player_car and player_car.has_method("set_underglow_color"):
				player_car.set_underglow_color(c)
		)
		hud.weather_preview_changed.connect(_apply_weather)
		hud.tuning_changed.connect(func(e: int, n: int, g: int):
			if player_car and player_car.has_method("apply_tuning"):
				player_car.apply_tuning(e, n, g)
		)
		hud.engineering_setup_changed.connect(func(g_val: float, s_val: float, a_val: float):
			if player_car and player_car.has_method("apply_engineering_setup"):
				player_car.apply_engineering_setup(g_val, s_val, a_val)
		)
		if player_car and player_car.has_method("apply_engineering_setup"):
			player_car.apply_engineering_setup(float(hud.setup_gears), float(hud.setup_susp), float(hud.setup_aero))
		hud.audio_volumes_changed.connect(func(eng_p: float, mus_p: float):
			if player_car and player_car._engine_synth:
				player_car._engine_synth.volume_db = -80.0 if eng_p <= 0.02 else lerpf(-28.0, -4.0, eng_p)
			if _music:
				_music.volume_db = -80.0 if mus_p <= 0.02 else lerpf(-30.0, -6.0, mus_p)
		)
		hud.steering_settings_changed.connect(func(sens: float, assist_on: bool):
			if player_car:
				player_car.steer_sensitivity = sens
				player_car.stability_assist = assist_on
		)
		if player_car:
			player_car.steer_sensitivity = float(hud.steer_sensitivity)
			player_car.stability_assist = bool(hud.stability_assist)
		hud.next_cup_round_requested.connect(_start_next_cup_round)
		hud.replay_tv_requested.connect(_start_tv_replay)
		hud.photo_capture_requested.connect(_capture_photo_png)
		hud.showroom_rev_requested.connect(func():
			if player_car and player_car.has_method("trigger_showroom_rev"):
				player_car.trigger_showroom_rev()
		)
		hud.online_host_requested.connect(func():
			if _online_mgr:
				_online_mgr.local_driver_name = str(hud.driver_name)
				_online_mgr.local_paint = hud.selected_paint
				_online_mgr.host_room()
		)
		hud.online_join_requested.connect(func(ip_s: String):
			if _online_mgr:
				_online_mgr.local_driver_name = str(hud.driver_name)
				_online_mgr.local_paint = hud.selected_paint
				_online_mgr.join_room(ip_s)
		)
		hud.race_started.connect(_on_race_started)
		hud.pause_resume_requested.connect(_toggle_pause)
		hud.photo_mode_requested.connect(func():
			if _in_pause:
				_toggle_pause()
			_toggle_photo_mode()
		)
		hud.restart_requested.connect(func():
			Engine.time_scale = 1.0
			get_tree().reload_current_scene()
		)
		hud.touch_input_changed.connect(func(tl: bool, tr: bool, tg: bool, tb: bool, tn: bool, td: bool, steer_ana: float, auto_g: bool):
			if player_car:
				player_car.touch_left = tl
				player_car.touch_right = tr
				player_car.touch_gas = tg
				player_car.touch_brake = tb
				player_car.touch_nitro = tn
				player_car.touch_handbrake = td
				player_car.touch_steer_analog = steer_ana
				player_car.touch_auto_gas = auto_g
		)
		hud.touch_cam_requested.connect(func():
			if player_car and player_car.camera:
				player_car.cam_mode = (player_car.cam_mode + 1) % 5
				player_car.camera.top_level = (player_car.cam_mode == 0 or player_car.cam_mode == 3)
				player_car._cam_initialized = false
		)
		hud.touch_reset_requested.connect(func():
			if player_car and player_car.has_method("reset_onto_track"):
				player_car.reset_onto_track()
		)
		hud.touch_pause_requested.connect(_toggle_pause)

	_build_rain_emitter()
	if not from_3d_menu:
		_music = _load_script("res://music_synth.gd").new()
		_music.name = "DynamicMusic"
		add_child(_music)
		_siren = _load_script("res://siren_synth.gd").new()
		_siren.name = "PoliceSiren"
		add_child(_siren)
		_online_mgr = _load_script("res://multiplayer_mgr.gd").new()
		_online_mgr.name = "OnlineMultiplayer"
		_online_mgr.remote_root = self
		_online_mgr.local_car_ref = player_car
		add_child(_online_mgr)
		_online_mgr.status_changed.connect(func(msg: String, ok: bool):
			if hud and hud.has_method("set_online_status"):
				hud.set_online_status(msg, ok)
			if hud and _race_running:
				hud.show_event_banner(msg, Color(0.28, 0.96, 0.56) if ok else Color(1.0, 0.36, 0.30))
		)
		_online_mgr.remote_race_start_received.connect(func(r_track: int, r_weather: int, r_laps: int):
			if hud:
				hud.force_enter_race_hud()
				hud.show_event_banner("SALA ONLINE SINCRONIZADA  ·  INICIANDO CARRERA", Color(0.28, 0.96, 0.56))
				_skip_rpc_broadcast = true
				_on_race_started(
					str(hud.driver_name), hud.selected_paint, hud.selected_underglow,
					r_weather, int(hud.selected_car), int(hud.selected_difficulty), r_laps, r_track
				)
				_skip_rpc_broadcast = false
		)
	else:
		if gc_init and str(gc_init.get("game_mode")) == "Persecución":
			_siren = _load_script("res://siren_synth.gd").new()
			_siren.name = "PoliceSiren"
			add_child(_siren)
	_apply_weather(0)
	_apply_graphics_quality(0)
	_apply_desktop_aaa_environment()
	if OS.has_feature("web"):
		_init_web_hud_bridge()
		if not from_3d_menu:
			_warmup_web_shaders()
	var gc := get_node_or_null("/root/GameConfig")
	if gc:
		if bool(gc.get("launched_from_3d_menu")):
			call_deferred("_launch_from_3d_garage")
		elif not bool(gc.get("opened_full_garage")) and ResourceLoader.exists("res://scenes/main_menu.tscn"):
			# Si una APK anterior arrancó en main.tscn tras actualizar por OTA a v5.0.0, abrir directo el nuevo Garaje 3D!
			get_tree().call_deferred("change_scene_to_file", "res://scenes/main_menu.tscn")
	elif ResourceLoader.exists("res://scenes/main_menu.tscn"):
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main_menu.tscn")

func _apply_desktop_aaa_environment() -> void:
	if not _env:
		return
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 0.78
	_env.background_energy_multiplier = 0.72
	_env.ambient_light_sky_contribution = 0.35
	_env.adjustment_enabled = true
	_env.adjustment_brightness = 0.98
	_env.adjustment_contrast = 1.12
	_env.adjustment_saturation = 1.04
	if not OS.has_feature("web") and not OS.has_feature("android"):
		_env.glow_enabled = true
		_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		_env.glow_hdr_threshold = 1.55
		_env.glow_intensity = 0.28
		_env.glow_bloom = 0.08
		_env.ssr_enabled = true
		_env.ssao_enabled = true
		_env.volumetric_fog_enabled = true
		_env.volumetric_fog_density = 0.0022
		_env.volumetric_fog_albedo = Color(0.62, 0.70, 0.80)

func _sync_race_path_from_track() -> void:
	if not _race_path or not track:
		return
	if "curve" in track and track.curve is Curve3D:
		_race_path.curve = (track.curve as Curve3D).duplicate()

func _spawn_nfs_ai_rivals() -> void:
	for r in _nfs_rivals:
		if is_instance_valid(r):
			r.queue_free()
	_nfs_rivals.clear()
	var ai_scene := load("res://scenes/ai_car.tscn") as PackedScene
	if not ai_scene or not _race_path or not track:
		return
	var specs: Array = [
		{"color": Color(0.10, 0.45, 0.98), "lane": -2.5, "speed": 74.0, "style": 1, "dist_off": 18.0},
		{"color": Color(0.98, 0.72, 0.10), "lane": 0.0, "speed": 78.0, "style": 2, "dist_off": 26.0},
		{"color": Color(0.12, 0.88, 0.42), "lane": 2.5, "speed": 70.0, "style": 5, "dist_off": 34.0},
	]
	var t_len: float = float(track.track_length)
	for i in range(specs.size()):
		var sp: Dictionary = specs[i]
		var ai_car := ai_scene.instantiate() as Node3D
		ai_car.name = "NFSRival_%d" % (i + 1)
		ai_car.set("car_color", sp["color"])
		ai_car.set("car_style", int(sp["style"]))
		ai_car.set("race_path", _race_path)
		ai_car.set("max_speed", float(sp["speed"]))
		ai_car.set("lane_offset", float(sp["lane"]))
		ai_car.set("can_drive", false)
		add_child(ai_car)
		_place_car_on_grid(ai_car, fposmod(t_len - float(sp["dist_off"]), t_len), float(sp["lane"]))
		_nfs_rivals.append(ai_car)

func _launch_from_3d_garage() -> void:
	var gc := get_node_or_null("/root/GameConfig")
	if not gc:
		return
	_use_nfs_mode = true
	_in_garage = false
	_race_running = true
	_race_finished = false
	var t_idx: int = clampi(int(gc.get("selected_track_index")), 0, 26)
	if track and int(track.track_id) != t_idx:
		_on_track_changed(t_idx)
	_sync_race_path_from_track()
	_apply_track_biome_atmosphere(t_idx)
	_apply_desktop_aaa_environment()

	# Liberar rivales legacy, policía y tráfico cuando se juega desde el Garaje 3D (ahorra ~30% CPU/GPU para 60 FPS!)
	for old_r in rivals:
		if is_instance_valid(old_r):
			old_r.queue_free()
	rivals.clear()
	if police_car and is_instance_valid(police_car):
		police_car.queue_free()
		police_car = null
	var gmode: String = str(gc.get("game_mode")) if gc else "Carrera"
	var wmode: String = str(gc.get("weather_mode")) if gc else "Atardecer"
	var w_idx: int = 0 if wmode == "Día" else (2 if wmode == "Noche" else (3 if wmode == "Lluvia" else 1))
	_apply_weather(w_idx)

	# Tráfico civil ligero en pistas urbanas y autopistas (Miami, Neo Distrito, Puerto, Cyber 2099, Autopista Solar)
	var cur_tid: int = int(track.track_id) if track else 0
	var want_traffic: bool = (gmode != "Contrarreloj") and (cur_tid in [0, 1, 12, 14, 22])
	if want_traffic and traffic_mgr and is_instance_valid(traffic_mgr):
		traffic_mgr.active = true
	elif traffic_mgr and is_instance_valid(traffic_mgr):
		traffic_mgr.queue_free()
		traffic_mgr = null
	_setup_biome_ambient_particles(cur_tid)

	if gmode != "Contrarreloj":
		_spawn_nfs_ai_rivals()

	# Configurar vehículo del jugador con estadísticas mejoradas del Taller (Tuning Nv. 1-5)!
	var car_d: Dictionary = gc.call("get_tuned_car_stats") as Dictionary if gc.has_method("get_tuned_car_stats") else (gc.call("get_selected_car") as Dictionary)
	var col: Color = gc.get("selected_car_color") as Color
	var desired_style: int = int(car_d.get("car_style", 0))
	if player_car:
		if player_car.car_style != desired_style and player_car.has_method("set_car_style"):
			player_car.set_car_style(desired_style)
		if player_car.has_method("set_paint_color"):
			player_car.set_paint_color(col)
		player_car.max_speed = float(car_d.get("max_speed", 92.0))
		player_car.acceleration = float(car_d.get("acceleration", 23.0))
		player_car.nitro_max_speed = player_car.max_speed + float(car_d.get("nitro_power", 30.0))
		player_car.brake_force = float(car_d.get("brake_force", 38.0))
		player_car.turn_speed = float(car_d.get("turn_speed", 1.24))
		player_car.nitro = 100.0
		_place_car_on_grid(player_car, float(track.track_length) - 10.0, 2.5)
		player_car.controls_enabled = true
		player_car.can_drive = false

	# Modo Persecución Policial (Most Wanted): activar patrulla interceptora y helicóptero!
	if gmode == "Persecución" and player_car:
		police_car = _load_script("res://police_chaser.gd").new()
		police_car.name = "PoliceInterceptor"
		add_child(police_car)
		if police_car.has_method("setup"):
			police_car.call("setup", track, player_car)
		if track and "pursuit_target" in track:
			track.set("pursuit_target", player_car)
	elif track and "pursuit_target" in track:
		track.set("pursuit_target", null)

	# HUD Unificado v8.0.0: ocultar completamente el HUD legacy (0 sobrecarga!) y conectar controles táctiles nativos de _nfs_hud!
	if hud:
		hud.visible = false
	if _showroom_cam and is_instance_valid(_showroom_cam):
		_showroom_cam.current = false
	if player_car and player_car.camera:
		player_car.camera.current = true
	if _nfs_hud:
		if player_car and not player_car.is_connected("boost_pad_hit", Callable(self, "_on_nfs_boost_pad")):
			player_car.connect("boost_pad_hit", Callable(self, "_on_nfs_boost_pad"))
		if player_car and not player_car.is_connected("jump_landed", Callable(self, "_on_nfs_jump_landed")):
			player_car.connect("jump_landed", Callable(self, "_on_nfs_jump_landed"))
		if track and track.has_method("get_surface_profile") and _nfs_hud.has_method("show_event_toast"):
			var sp_n: String = str((track.call("get_surface_profile") as Dictionary).get("name", "ASFALTO"))
			_nfs_hud.call("show_event_toast", "SUPERFICIE: " + sp_n, Color(0.86, 0.94, 1.0))
		if not _nfs_hud.is_connected("touch_input_changed", Callable(self, "_on_unified_touch_input")):
			_nfs_hud.connect("touch_input_changed", Callable(self, "_on_unified_touch_input"))
		if not _nfs_hud.is_connected("touch_cam_requested", Callable(self, "_on_unified_touch_cam")):
			_nfs_hud.connect("touch_cam_requested", Callable(self, "_on_unified_touch_cam"))
		if not _nfs_hud.is_connected("touch_reset_requested", Callable(self, "_on_unified_touch_reset")):
			_nfs_hud.connect("touch_reset_requested", Callable(self, "_on_unified_touch_reset"))
		if _nfs_hud.has_method("set_minimap_target"):
			_nfs_hud.call("set_minimap_target", player_car)
		if _nfs_hud.has_method("set_race_hud_visible"):
			_nfs_hud.call("set_race_hud_visible", true)
		if _nfs_hud.has_method("update_mode_status"):
			if gmode == "Persecución":
				_nfs_hud.call("update_mode_status", "🚨 PERSECUCIÓN POLICIAL · ESCAPA A TODA VELOCIDAD", Color(1.0, 0.28, 0.28))
			elif gmode == "Contrarreloj":
				_nfs_hud.call("update_mode_status", "⏱ CONTRARRELOJ · SUPERA EL RÉCORD DEL CIRCUITO", Color(0.88, 0.92, 1.0))
			elif gmode == "Drift":
				_nfs_hud.call("update_mode_status", "🔥 MODO DRIFT · PUNTOS: 0", Color(0.98, 0.78, 0.22))
			elif gmode == "Campeonato":
				var rnd: int = maxi(1, int(gc.get("championship_round")))
				gc.set("championship_round", rnd)
				_nfs_hud.call("update_mode_status", "🏆 CAMPEONATO · RONDA %d / 3 · %d PTS" % [rnd, int(gc.get("championship_pts"))], Color(0.98, 0.84, 0.30))
			else:
				_nfs_hud.call("update_mode_status", "%s · %s" % [gmode.to_upper(), wmode.to_upper()], Color(0.76, 0.80, 0.86))
	if _race_mgr and _race_mgr.has_method("setup_race"):
		if not _race_mgr.is_connected("race_finished", Callable(self, "_on_nfs_race_finished_db")):
			_race_mgr.connect("race_finished", Callable(self, "_on_nfs_race_finished_db"))
		var laps_n: int = 2 if gmode == "Contrarreloj" else 3
		_race_mgr.call("setup_race", player_car, _race_path, _nfs_hud, _checkpoints_root, laps_n)
		_race_mgr.call("start_countdown_sequence")

func _on_unified_touch_input(tl: bool, tr: bool, tg: bool, tb: bool, tn: bool, td: bool, steer_ana: float, auto_g: bool) -> void:
	if player_car and is_instance_valid(player_car):
		player_car.touch_left = tl
		player_car.touch_right = tr
		player_car.touch_gas = tg
		player_car.touch_brake = tb
		player_car.touch_nitro = tn
		player_car.touch_handbrake = td
		player_car.touch_steer_analog = steer_ana
		player_car.touch_auto_gas = auto_g

func _on_unified_touch_cam() -> void:
	if player_car and is_instance_valid(player_car) and player_car.camera:
		player_car.cam_mode = (player_car.cam_mode + 1) % 5
		player_car.camera.top_level = (player_car.cam_mode == 0 or player_car.cam_mode == 3)
		player_car._cam_initialized = false

func _on_unified_touch_reset() -> void:
	if player_car and is_instance_valid(player_car) and player_car.has_method("reset_onto_track"):
		player_car.reset_onto_track()

func _on_nfs_boost_pad(_pad_name: String) -> void:
	if _nfs_hud and _nfs_hud.has_method("show_event_toast"):
		_nfs_hud.call("show_event_toast", "⚡ TURBO PAD  +30% NITRO!", Color(0.14, 0.96, 1.0))

func _on_nfs_jump_landed(air_m: int, _bonus: int) -> void:
	if _nfs_hud and _nfs_hud.has_method("show_event_toast"):
		_nfs_hud.call("show_event_toast", "🚀 GRAN SALTO  %dm  +35%% NITRO!" % air_m, Color(1.0, 0.80, 0.20))

func _update_nfs_ghost_and_alerts(delta: float) -> void:
	if not _use_nfs_mode or not player_car or not is_instance_valid(player_car):
		return
	# 1. Alertas de rival cerca (◀ RIVAL / RIVAL ▶) + aviso de Rebufo
	var l_near: bool = false
	var r_near: bool = false
	var pf: Vector3 = -player_car.global_transform.basis.z; pf.y = 0.0
	if pf.length_squared() > 0.001:
		pf = pf.normalized()
	var pr: Vector3 = pf.cross(Vector3.UP).normalized()
	for rv in _nfs_rivals:
		if not is_instance_valid(rv) or not rv.visible:
			continue
		var rel: Vector3 = rv.global_position - player_car.global_position
		var d_sq: float = rel.x * rel.x + rel.z * rel.z
		if d_sq < 210.0:
			var f_proj: float = rel.dot(pf)
			if f_proj > -14.0 and f_proj < 4.0:
				if rel.dot(pr) < 0.0:
					l_near = true
				else:
					r_near = true
	if _nfs_hud and _nfs_hud.has_method("update_rival_alerts"):
		_nfs_hud.call("update_rival_alerts", l_near, r_near)
	_slipstream_toast_cd = maxf(0.0, _slipstream_toast_cd - delta)
	if player_car.is_slipstreaming and _slipstream_toast_cd <= 0.0 and _nfs_hud and _nfs_hud.has_method("show_event_toast"):
		_slipstream_toast_cd = 3.2
		_nfs_hud.call("show_event_toast", "💨 REBUFO  +14% VELOCIDAD!", Color(0.28, 0.96, 0.72))

	# 1b. Modo Persecución Policial: mecánica real de ARRESTO (BUSTED) si la patrulla te inmoviliza 3s!
	if police_car and is_instance_valid(police_car) and player_car.can_drive and not _busted_triggered:
		var gc_p := get_node_or_null("/root/GameConfig")
		if gc_p and str(gc_p.get("game_mode")) == "Persecución":
			var dp: Vector3 = police_car.global_position - player_car.global_position
			var p_dist: float = sqrt(dp.x * dp.x + dp.z * dp.z)
			var spd_kmh: float = absf(float(player_car.current_speed)) * 3.6
			if p_dist < 11.5 and spd_kmh < 22.0:
				_busted_timer += delta
				if _nfs_hud and _nfs_hud.has_method("update_mode_status"):
					_nfs_hud.call("update_mode_status", "🚨 ¡ARRESTO EN PROGRESO! ACELERA (%.1fs)" % maxf(0.0, 3.0 - _busted_timer), Color(1.0, 0.16, 0.16))
				if _busted_timer >= 3.0:
					_busted_triggered = true
					player_car.can_drive = false
					player_car.controls_enabled = false
					if _race_mgr:
						_race_mgr.set("is_finished", true)
					if _nfs_hud and _nfs_hud.has_method("show_finish_screen"):
						var r_t: float = float(_race_mgr.get("race_time")) if _race_mgr else 0.0
						var bal: int = int(gc_p.get("player_money"))
						_nfs_hud.call("show_finish_screen", 0, _nfs_rivals.size() + 1, r_t, 0, bal, "🚔 LA POLICÍA TE ARRESTÓ · SIN RECOMPENSA")
			elif _busted_timer > 0.0:
				_busted_timer = maxf(0.0, _busted_timer - delta * 1.5)
				if _busted_timer <= 0.01 and _nfs_hud and _nfs_hud.has_method("update_mode_status"):
					_nfs_hud.call("update_mode_status", "🚨 PERSECUCIÓN POLICIAL · ESCAPA A TODA VELOCIDAD", Color(1.0, 0.28, 0.28))

	# 2. Auto Fantasma (Ghost Car) de tu mejor vuelta en tiempo real!
	if not player_car.can_drive:
		return
	_nfs_ghost_lap_t += delta
	_nfs_ghost_accum += delta
	if _nfs_ghost_accum >= 0.10:
		_nfs_ghost_accum = 0.0
		_nfs_ghost_samples.append([_nfs_ghost_lap_t, player_car.global_position, player_car.rotation.y])
	var cur_lap: int = int(player_car.current_lap)
	if cur_lap > _nfs_ghost_prev_lap:
		_nfs_ghost_prev_lap = cur_lap
		if _nfs_ghost_samples.size() > 15 and (_nfs_best_ghost.is_empty() or _nfs_ghost_samples.size() < _nfs_best_ghost.size()):
			_nfs_best_ghost = _nfs_ghost_samples.duplicate()
		_nfs_ghost_samples.clear()
		_nfs_ghost_lap_t = 0.0
	if not _nfs_best_ghost.is_empty():
		if _nfs_ghost_mi == null or not is_instance_valid(_nfs_ghost_mi):
			_nfs_ghost_mi = MeshInstance3D.new()
			_nfs_ghost_mi.name = "BestLapGhostCar"
			var bm := BoxMesh.new(); bm.size = Vector3(1.98, 0.95, 4.45)
			var gm := StandardMaterial3D.new()
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			gm.albedo_color = Color(0.16, 0.92, 1.0, 0.34)
			gm.emission_enabled = true; gm.emission = Color(0.12, 0.88, 1.0); gm.emission_energy_multiplier = 1.4
			bm.material = gm
			_nfs_ghost_mi.mesh = bm
			_nfs_ghost_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_nfs_ghost_mi)
		var g_idx: int = clampi(int(_nfs_ghost_lap_t / 0.10), 0, _nfs_best_ghost.size() - 1)
		var sample: Array = _nfs_best_ghost[g_idx] as Array
		_nfs_ghost_mi.global_position = (sample[1] as Vector3) + Vector3(0.0, 0.52, 0.0)
		_nfs_ghost_mi.rotation.y = float(sample[2])
		_nfs_ghost_mi.visible = true

func _on_nfs_race_finished_db(_final_pos: int, total_time: float, _reward: int) -> void:
	var db := get_node_or_null("/root/TursoDB")
	var gc := get_node_or_null("/root/GameConfig")
	if not db or not gc:
		return
	var p_name: String = str(gc.get("pilot_name"))
	var t_idx: int = int(gc.get("selected_track_index"))
	var car_nm: String = str((gc.call("get_selected_car") as Dictionary).get("name", "APEX GT3"))
	if db.has_method("submit_record"):
		db.call("submit_record", p_name, car_nm, total_time, t_idx)
	if db.has_method("fetch_leaderboard"):
		if not db.is_connected("leaderboard_loaded", Callable(self, "_on_finish_lb_loaded")):
			db.connect("leaderboard_loaded", Callable(self, "_on_finish_lb_loaded"))
		db.call("fetch_leaderboard", t_idx)

func _on_finish_lb_loaded(rows: Array) -> void:
	if _nfs_hud and _nfs_hud.has_method("update_finish_leaderboard"):
		_nfs_hud.call("update_finish_leaderboard", rows)

func _init_web_hud_bridge() -> void:
	if not OS.has_feature("web"):
		return
	var win = JavaScriptBridge.get_interface("window")
	if win and win.ApexWebHUD:
		_web_cb_pause = JavaScriptBridge.create_callback(func(_args):
			if _race_running and not _race_finished:
				_toggle_pause()
		)
		_web_cb_mute = JavaScriptBridge.create_callback(func(args):
			var muted: bool = (args.size() > 0 and int(args[0]) == 1)
			AudioServer.set_bus_mute(0, muted)
		)
		win.ApexWebHUD.registerHandlers(_web_cb_pause, _web_cb_mute)
	_push_web_hud_event("GARAGE", 1, total_laps, 1, 4)

func _push_web_hud_event(state: String, lap: int, tot_laps: int, pos: int, tot_cars: int) -> void:
	if not OS.has_feature("web"):
		return
	if state == _web_hud_state and lap == _web_hud_lap and pos == _web_hud_pos:
		return
	_web_hud_state = state
	_web_hud_lap = lap
	_web_hud_pos = pos
	var win = JavaScriptBridge.get_interface("window")
	if win and win.ApexWebHUD:
		win.ApexWebHUD.update(state, lap, tot_laps, pos, tot_cars)

func _warmup_web_shaders() -> void:
	# Pre-compila shaders WebGL2 en 1 frame oculto durante el garaje para evitar tirones en la vuelta 1
	var shader_paths: Array[String] = [
		"res://car_paint.gdshader",
		"res://asphalt_shader.gdshader",
		"res://building_facade_shader.gdshader",
		"res://barrier_shader.gdshader",
		"res://ocean_water_shader.gdshader",
		"res://terrain_grass_shader.gdshader",
	]
	var warm_root := Node3D.new()
	warm_root.name = "WebShaderWarmup"
	add_child(warm_root)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.02, 0.02)
	for i in range(shader_paths.size()):
		if ResourceLoader.exists(shader_paths[i]):
			var sh := load(shader_paths[i]) as Shader
			if sh:
				var mi := MeshInstance3D.new()
				mi.mesh = quad
				var sm := ShaderMaterial.new()
				sm.shader = sh
				mi.material_override = sm
				mi.position = Vector3(float(i) * 0.03, -20.0, 0.0)
				warm_root.add_child(mi)
	get_tree().create_timer(0.45).timeout.connect(func():
		if is_instance_valid(warm_root):
			warm_root.queue_free()
	)

func _build_track_and_grid(t_idx: int) -> void:
	if track and is_instance_valid(track):
		remove_child(track)
		track.free()
		track = null
	for ai in rivals:
		if is_instance_valid(ai):
			remove_child(ai)
			ai.free()
	rivals.clear()
	if police_car and is_instance_valid(police_car):
		remove_child(police_car)
		police_car.free()
		police_car = null
	if traffic_mgr and is_instance_valid(traffic_mgr):
		remove_child(traffic_mgr)
		traffic_mgr.free()
		traffic_mgr = null

	track = _load_script("res://race_track.gd").new()
	track.name = "RaceTrack"
	track.track_id = t_idx
	add_child(track)

	if not player_car or not is_instance_valid(player_car):
		player_car = _load_script("res://race_car.gd").new()
		player_car.name = "PlayerCar"
		add_child(player_car)
		player_car.boost_pad_hit.connect(func(_pad_name: String):
			var bonus: int = _award_combo_cash(400)
			var sm := get_node_or_null("/root/SoundManager")
			if sm and sm.has_method("play_ui_select"): sm.play_ui_select()
			if hud: hud.show_event_banner("TURBO PAD  ·  +$%d  ·  +30%% N2O  ·  COMBO x%d" % [bonus, _combo_mult], Color(0.24, 0.94, 1.0))
		)
		player_car.rewind_used.connect(func():
			if hud:
				hud.show_event_banner("REBOBINADO TEMPORAL [B]", Color(0.32, 0.92, 1.0))
				hud.unlock_achievement("REWIND", "VIAJERO DEL TIEMPO")
		)
		player_car.jump_landed.connect(func(meters: int, bonus: int):
			var total_b: int = _award_combo_cash(bonus)
			_add_sp_risk(total_b)
			if meters >= 35:
				_trigger_cine_takedown()
			var sm := get_node_or_null("/root/SoundManager")
			if sm and sm.has_method("play_ui_deploy"): sm.play_ui_deploy()
			if hud: hud.show_event_banner("SALTO ACROBÁTICO: %dM  ·  +$%d SP  ·  +35%% N2O" % [meters, total_b], Color(1.0, 0.68, 0.14))
		)
		player_car.chassis_repaired.connect(func():
			var sm := get_node_or_null("/root/SoundManager")
			if sm and sm.has_method("play_ui_select"): sm.play_ui_select()
			var banked: int = _bank_speedpoints()
			if hud:
				if banked > 0:
					hud.show_event_banner("ESCONDITE GASOLINERA  ·  CHASIS 100%  ·  SP ASEGURADOS: +$%d" % banked, Color(1.0, 0.84, 0.22))
				else:
					hud.show_event_banner("GASOLINERA  ·  CHASIS REPARADO 100%  ·  N2O LLENO", Color(0.24, 0.96, 0.48))
		)
		player_car.shockwave_fired.connect(func():
			var hits: int = 0
			if police_car and is_instance_valid(police_car):
				if police_car.global_position.distance_to(player_car.global_position) < 28.0:
					if police_car.has_method("apply_shockwave_blast"):
						police_car.apply_shockwave_blast()
					hits += 1
			for ai in rivals:
				if is_instance_valid(ai) and ai.visible and ai.global_position.distance_to(player_car.global_position) < 24.0:
					ai._speed *= 0.45
					hits += 1
			if hits > 0:
				var sw_b: int = _award_combo_cash(450 * hits)
				_add_sp_risk(sw_b)
				_trigger_cine_takedown()
				if hud: hud.show_event_banner("ONDA DE CHOQUE [F]  ·  %d TAKEDOWN(S)  ·  +$%d SP" % [hits, sw_b], Color(0.24, 0.96, 1.0))
			else:
				if hud: hud.show_event_banner("ONDA DE CHOQUE [F] ACTIVADA", Color(0.24, 0.92, 1.0))
		)
		player_car.esf_activated.connect(func():
			if hud:
				hud.trigger_camera_flash()
				hud.show_event_banner("CAMPO ESF [X] ACTIVO  ·  ESCUDO ELÉCTRICO + EMBESTIDA (3.5S)", Color(0.22, 0.94, 1.0))
		)
		player_car.esf_takedown.connect(func(target_n: String):
			var td_b: int = _award_combo_cash(600)
			_add_sp_risk(td_b)
			_trigger_cine_takedown()
			if hud: hud.show_event_banner("TAKEDOWN ESF  ·  %s DERRIBADO  ·  +$%d SP" % [target_n, td_b], Color(0.20, 1.0, 0.72))
		)
		player_car.vehicle_wrecked.connect(func():
			var lost_sp: int = int(_sp_at_risk * 0.5)
			_sp_at_risk -= lost_sp
			_sp_mult = 1
			if hud:
				hud.trigger_camera_flash()
				hud.show_event_banner("VEHÍCULO DESTRUIDO POR CHOQUE VIOLENTO  ·  ASISTENCIA EN PISTA (-$%d SP)" % lost_sp, Color(1.0, 0.16, 0.16))
		)
	player_car.track_ref = track
	_place_car_on_grid(player_car, float(track.track_length) - 10.0, 3.0)

	var gc_grid := get_node_or_null("/root/GameConfig")
	var skip_legacy_ai: bool = (gc_grid != null and bool(gc_grid.get("launched_from_3d_menu")))
	if not skip_legacy_ai:
		var rival_specs: Array = [
			["APEX-V12", Color(0.96, 0.72, 0.08), -18.0, -3.2, 74.0, 1],
			["NITRO-X",  Color(0.06, 0.74, 0.96), -26.0,  3.2, 78.0, 2],
			["VALKYRIE", Color(0.98, 0.38, 0.06), -34.0, -3.2, 82.0, 0],
		]
		var ai_scr := _load_script("res://ai_racer.gd")
		for ri_s in range(rival_specs.size()):
			var spec: Array = rival_specs[ri_s]
			var ai: Node3D = ai_scr.new()
			add_child(ai)
			var start_d: float = float(track.track_length) + float(spec[2])
			ai.setup(str(spec[0]), spec[1] as Color, start_d, float(spec[3]), float(spec[4]), track, player_car, int(spec[5]))
			if "personality" in ai:
				ai.personality = ri_s % 3
			rivals.append(ai)

		# Spawn Apex Velocity Police Interceptor & Urban Traffic + Speed Traps!
		police_car = _load_script("res://police_chaser.gd").new()
		police_car.name = "PoliceInterceptor"
		add_child(police_car)
		police_car.setup(track, player_car, float(track.track_length) * 0.22)
		police_car.pursuit_started.connect(func():
			if track and "pursuit_target" in track:
				track.pursuit_target = player_car
			if hud: hud.show_event_banner("PERSECUCIÓN POLICIAL ACTIVA  ·  HEAT 1  ·  HELICÓPTERO", Color(0.96, 0.20, 0.22))
		)
		police_car.heat_level_changed.connect(func(h_lvl: int):
			if hud:
				hud.show_event_banner("ALERTA POLICIAL  ·  NIVEL HEAT %d" % h_lvl, Color(1.0, 0.16, 0.16))
				if h_lvl >= 3:
					hud.unlock_achievement("HEAT3", "SUPERVIVIENTE HEAT 3")
		)
		police_car.pursuit_escaped.connect(func(cash: int):
			if track and "pursuit_target" in track:
				track.pursuit_target = null
			_add_sp_risk(cash)
			if player_car and "drift_points" in player_car:
				player_car.drift_points += int(cash / 5)
			if hud: hud.show_event_banner("PERSECUCIÓN EVADIDA  ·  +$%d SP" % cash, Color(0.32, 0.92, 1.0))
		)
		police_car.roadblock_deployed.connect(func():
			if hud: hud.show_event_banner("ALERTA  ·  RETÉN POLICIAL ADELANTE · BUSCA EL HUECO O ROMPE CON [X]/[INTRO]", Color(1.0, 0.22, 0.20))
		)
		police_car.roadblock_evaded.connect(func(cash: int):
			var ev_b: int = _award_combo_cash(cash)
			_add_sp_risk(ev_b)
			if hud: hud.show_event_banner("EVASIÓN DE RETÉN POLICIAL  ·  +$%d SP" % ev_b, Color(0.28, 0.96, 1.0))
		)
		police_car.roadblock_smashed.connect(func(cash: int):
			var sm_b: int = _award_combo_cash(cash)
			_add_sp_risk(sm_b)
			_trigger_cine_takedown()
			if hud: hud.show_event_banner("RETÉN DESTROZADO  ·  +$%d SP" % sm_b, Color(1.0, 0.78, 0.18))
		)

	var spawn_traffic_now: bool = (not skip_legacy_ai) or ((int(track.track_id) in [0, 1, 12, 14, 22]) and str(gc_grid.get("game_mode")) != "Contrarreloj")
	if spawn_traffic_now:
		traffic_mgr = _load_script("res://traffic_manager.gd").new()
		traffic_mgr.name = "UrbanTraffic"
		add_child(traffic_mgr)
		traffic_mgr.setup(track, player_car)
		traffic_mgr.near_miss_triggered.connect(func(cash: int, _n: float):
			var bonus: int = _award_combo_cash(cash)
			_add_sp_risk(bonus)
			if player_car and player_car._engine_synth and player_car._engine_synth.has_method("trigger_whoosh"):
				player_car._engine_synth.trigger_whoosh(0.92)
			var sm := get_node_or_null("/root/SoundManager")
			if sm and sm.has_method("play_ui_select"): sm.play_ui_select()
			if hud: hud.show_event_banner("CASI CHOQUE  ·  +$%d SP  ·  +20%% N2O  ·  x%d" % [bonus, _combo_mult], Color(0.96, 0.86, 0.28))
		)
		traffic_mgr.speed_trap_triggered.connect(func(kmh: int, cash: int):
			var bonus: int = _award_combo_cash(cash)
			_add_sp_risk(bonus)
			var sm := get_node_or_null("/root/SoundManager")
			if sm and sm.has_method("play_ui_deploy"): sm.play_ui_deploy()
			if hud:
				hud.trigger_camera_flash()
				hud.show_event_banner("RADAR: %d KM/H  ·  +$%d SP  ·  x%d" % [kmh, bonus, _combo_mult], Color(0.30, 0.92, 1.0))
		)

func _add_sp_risk(amount: int) -> void:
	_sp_mult = clampi(maxi(_sp_mult, _combo_mult + (int(police_car.heat_level) if (police_car and police_car.in_pursuit) else 0)), 1, 10)
	_sp_at_risk += maxi(0, int(amount * (1.0 + float(_sp_mult - 1) * 0.15)))

func _bank_speedpoints() -> int:
	if _sp_at_risk <= 0:
		return 0
	var out: int = _sp_at_risk
	_sp_at_risk = 0
	_sp_mult = 1
	if hud and hud.has_method("add_bank_cash"):
		hud.add_bank_cash(out)
	return out

func _trigger_cine_takedown() -> void:
	_cine_slowmo_timer = 0.50
	if hud and hud.has_method("trigger_camera_flash"):
		hud.trigger_camera_flash()

func _award_combo_cash(base_cash: int) -> int:
	_combo_mult = mini(5, _combo_mult + 1)
	_combo_timer = 7.0
	if _combo_mult >= 5 and hud and hud.has_method("unlock_achievement"):
		hud.unlock_achievement("COMBO5", "MAESTRO COMBO x5")
	var total: int = base_cash * _combo_mult
	if player_car and "drift_points" in player_car:
		player_car.drift_points += int(total / 5)
	return total

func _on_track_changed(t_idx: int) -> void:
	_build_track_and_grid(t_idx)
	_apply_track_biome_atmosphere(t_idx)
	if hud and track:
		hud.set_minimap_track(track.get_minimap_points(), str(track.track_display_name), track.get_shortcut_minimap_paths())

func _apply_track_biome_atmosphere(t_idx: int) -> void:
	# 27 Atmósferas Cinematográficas ÚNICAS (calibradas en AgX: contraste cálido/frío real sin lavado!)
	# Formato: [weather_idx, amb_col, amb_e, fog_col, fog_d, sun_col, sun_e, night_glow]
	var profiles: Array = [
		[0, Color(0.54, 0.68, 0.86), 0.70, Color(0.70, 0.80, 0.90), 0.00014, Color(1.00, 0.94, 0.84), 1.36, 0.95], # 0 Costa Dorada Miami (sol tropical + sombras azul cielo)
		[2, Color(0.18, 0.28, 0.48), 0.62, Color(0.08, 0.13, 0.26), 0.00028, Color(0.54, 0.74, 1.00), 0.68, 1.85], # 1 Neo Distrito Tokyo (noche zafiro + neón urbano)
		[1, Color(0.46, 0.56, 0.74), 0.68, Color(0.76, 0.68, 0.62), 0.00016, Color(1.00, 0.84, 0.64), 1.32, 0.85], # 2 Riviera GP Mónaco (atardecer mediterráneo dorado)
		[1, Color(0.48, 0.54, 0.68), 0.68, Color(0.76, 0.58, 0.44), 0.00022, Color(1.00, 0.80, 0.56), 1.38, 0.65], # 3 Canyon Rally (sol ocre + sombras frescas)
		[0, Color(0.58, 0.72, 0.90), 0.74, Color(0.76, 0.84, 0.94), 0.00020, Color(0.98, 0.99, 1.00), 1.30, 0.55], # 4 Monte Apex Alpes (aire alpino cristalino)
		[1, Color(0.42, 0.24, 0.22), 0.66, Color(0.44, 0.18, 0.12), 0.00032, Color(1.00, 0.58, 0.28), 1.36, 1.70], # 5 Volcán Inferno (bruma magmática carmesí)
		[1, Color(0.52, 0.58, 0.70), 0.70, Color(0.84, 0.72, 0.50), 0.00022, Color(1.00, 0.88, 0.62), 1.40, 0.50], # 6 Sahara Dunas (oro cálido realista)
		[0, Color(0.42, 0.62, 0.56), 0.70, Color(0.48, 0.66, 0.58), 0.00022, Color(0.98, 0.96, 0.82), 1.32, 0.70], # 7 Selva Esmeralda (luz húmeda natural)
		[0, Color(0.56, 0.68, 0.84), 0.72, Color(0.74, 0.80, 0.90), 0.00012, Color(1.00, 0.97, 0.90), 1.38, 0.85], # 8 Hyper Oval (estadio mediodía cristalino)
		[0, Color(0.52, 0.72, 0.88), 0.72, Color(0.68, 0.84, 0.94), 0.00024, Color(0.90, 0.96, 1.00), 1.28, 1.15], # 9 Glaciar Ártico (azul glacial limpio)
		[0, Color(0.54, 0.66, 0.82), 0.70, Color(0.76, 0.80, 0.84), 0.00014, Color(1.00, 0.94, 0.84), 1.36, 0.65], # 10 Monza Italia (sol clásico europeo)
		[2, Color(0.22, 0.20, 0.34), 0.58, Color(0.12, 0.11, 0.20), 0.00030, Color(0.86, 0.68, 0.44), 0.72, 1.75], # 11 Cañón Nocturno (índigo estrellado + ámbar)
		[3, Color(0.46, 0.56, 0.68), 0.68, Color(0.50, 0.58, 0.68), 0.00022, Color(0.84, 0.90, 0.96), 1.12, 1.15], # 12 Puerto Industrial (bruma marítima metálica)
		[1, Color(0.56, 0.58, 0.72), 0.70, Color(0.84, 0.74, 0.78), 0.00018, Color(1.00, 0.88, 0.84), 1.30, 0.85], # 13 Valle de Sakura (luz suave de cerezo)
		[2, Color(0.22, 0.16, 0.38), 0.60, Color(0.10, 0.08, 0.22), 0.00030, Color(0.66, 0.48, 0.96), 0.72, 1.95], # 14 Ciudad Cyber 2099 (noche violeta/neón)
		[1, Color(0.48, 0.50, 0.62), 0.68, Color(0.74, 0.54, 0.38), 0.00022, Color(1.00, 0.76, 0.48), 1.32, 0.70], # 15 Bosque Rojo Otoño (ámbar otoñal)
		[0, Color(0.62, 0.74, 0.88), 0.76, Color(0.80, 0.88, 0.96), 0.00014, Color(1.00, 0.99, 0.97), 1.36, 0.75], # 16 Salar de Uyuni (espejo blanco natural)
		[0, Color(0.54, 0.70, 0.88), 0.72, Color(0.68, 0.82, 0.94), 0.00014, Color(1.00, 0.95, 0.86), 1.36, 0.70], # 17 Acantilado Azul Santorini (azul egeo)
		[1, Color(0.46, 0.46, 0.62), 0.66, Color(0.60, 0.48, 0.58), 0.00020, Color(1.00, 0.78, 0.56), 1.28, 1.35], # 18 Circuito Fénix GP (crepúsculo violeta/oro)
		[2, Color(0.18, 0.34, 0.38), 0.62, Color(0.10, 0.20, 0.24), 0.00026, Color(0.42, 0.86, 0.74), 0.78, 1.75], # 19 Tundra Boreal (noche aurora verde)
		[1, Color(0.52, 0.58, 0.70), 0.70, Color(0.84, 0.74, 0.54), 0.00020, Color(1.00, 0.86, 0.58), 1.38, 0.65], # 20 Pirámides Giza (sol egipcio dorado)
		[0, Color(0.48, 0.72, 0.76), 0.72, Color(0.58, 0.80, 0.82), 0.00016, Color(1.00, 0.96, 0.84), 1.34, 0.75], # 21 Isla Esmeralda (laguna turquesa tropical)
		[0, Color(0.56, 0.70, 0.88), 0.72, Color(0.72, 0.82, 0.94), 0.00012, Color(1.00, 0.97, 0.88), 1.38, 0.85], # 22 Autopista Solar (azul cielo limpio)
		[0, Color(0.54, 0.68, 0.88), 0.72, Color(0.68, 0.78, 0.92), 0.00018, Color(0.96, 0.98, 1.00), 1.32, 0.95], # 23 Cumbre Titanio (estratosfera zafiro)
		[1, Color(0.48, 0.54, 0.68), 0.70, Color(0.76, 0.66, 0.48), 0.00016, Color(1.00, 0.86, 0.54), 1.38, 1.45], # 24 Apex Finale (oro de campeonato)
		[0, Color(0.38, 0.58, 0.48), 0.68, Color(0.38, 0.56, 0.46), 0.00026, Color(0.94, 0.95, 0.80), 1.26, 0.80], # 25 Amazonas (selva húmeda profunda)
		[1, Color(0.48, 0.56, 0.50), 0.68, Color(0.58, 0.60, 0.44), 0.00024, Color(1.00, 0.84, 0.54), 1.32, 1.25], # 26 Templo Maya (oro ancestral selvático)
	]
	var pf: Array = profiles[clampi(t_idx, 0, profiles.size() - 1)] as Array
	_apply_weather(int(pf[0]))
	if _env:
		_env.ambient_light_color = pf[1] as Color
		_env.ambient_light_energy = clampf(float(pf[2]) * 0.56, 0.24, 0.44)
		_env.ambient_light_sky_contribution = 0.34
		_env.background_energy_multiplier = 0.72
		_env.fog_light_color = pf[3] as Color
		_env.fog_density = float(pf[4])
		_env.tonemap_mode = Environment.TONE_MAPPER_AGX
		_env.tonemap_exposure = 0.78
		_env.adjustment_enabled = true
		_env.adjustment_brightness = 0.98
		_env.adjustment_contrast = 1.12
		_env.adjustment_saturation = 1.05
	if _sun:
		_sun.light_color = pf[5] as Color
		_sun.light_energy = clampf(float(pf[6]) * 0.72, 0.42, 1.02)
	if track and track.has_method("set_night_glow_factor"):
		track.set_night_glow_factor(float(pf[7]))

func _place_car_on_grid(car: Node3D, dist: float, lane_x: float) -> void:
	var p: Vector3 = track.get_point_at(dist)
	var f: Vector3 = track.get_flat_forward_at(dist)
	var r: Vector3 = f.cross(Vector3.UP).normalized()
	car.global_position = p + r * lane_x + Vector3(0, 0.05, 0)
	car.look_at(car.global_position + f, Vector3.UP)

func _build_rain_emitter() -> void:
	# Skip GPUParticles3D on WebGL2 to prevent Transform Feedback shader stalls
	if OS.has_feature("web"):
		return
	# Ultra-lightweight 3D GPU Rain Streaks (follows player car during Weather 3: TORMENTA LLUVIA!)
	_rain_particles = GPUParticles3D.new()
	_rain_particles.name = "UrbanRain3D"
	_rain_particles.amount = 260
	_rain_particles.lifetime = 0.75
	_rain_particles.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22.0, 2.0, 28.0)
	pm.direction = Vector3(-0.18, -1.0, 0.0)
	pm.spread = 4.0
	pm.initial_velocity_min = 30.0
	pm.initial_velocity_max = 38.0
	pm.gravity = Vector3(0.0, -18.0, 0.0)
	pm.color = Color(0.76, 0.86, 0.98, 0.45)
	_rain_particles.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.04, 0.95)
	var qmat := StandardMaterial3D.new()
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	qmat.vertex_color_use_as_albedo = true
	qm.material = qmat
	_rain_particles.draw_pass_1 = qm
	add_child(_rain_particles)

func _setup_biome_ambient_particles(t_idx: int) -> void:
	# Partículas ambientales 3D por bioma con CPUParticles3D (0% stall en WebGL2/Android, 60 FPS!)
	if _biome_particles and is_instance_valid(_biome_particles):
		_biome_particles.queue_free()
		_biome_particles = null
	var p_col := Color.TRANSPARENT
	var grav := Vector3(0.0, -2.5, 0.0)
	var p_sz := Vector2(0.24, 0.24)
	if t_idx == 13: # Valle de Sakura: pétalos rosas cayendo
		p_col = Color(1.0, 0.64, 0.82, 0.88); grav = Vector3(1.2, -1.8, 0.6); p_sz = Vector2(0.26, 0.16)
	elif t_idx in [4, 9, 19, 23]: # Alpes / Glaciar / Tundra / Cumbre: nieve cayendo
		p_col = Color(0.95, 0.98, 1.0, 0.82); grav = Vector3(0.8, -2.6, 0.4); p_sz = Vector2(0.20, 0.20)
	elif t_idx == 5: # Volcán Inferno: brasas incandescentes subiendo
		p_col = Color(1.0, 0.36, 0.06, 0.92); grav = Vector3(0.4, 2.8, 0.2); p_sz = Vector2(0.22, 0.22)
	elif t_idx == 15: # Bosque Rojo: hojas otoñales cayendo
		p_col = Color(0.96, 0.42, 0.10, 0.86); grav = Vector3(1.4, -2.2, 0.5); p_sz = Vector2(0.30, 0.18)
	elif t_idx in [3, 6, 11, 20]: # Desiertos / Cañones / Giza: polvo dorado arrastrado por el viento
		p_col = Color(0.96, 0.78, 0.44, 0.46); grav = Vector3(4.5, -0.4, 1.2); p_sz = Vector2(0.36, 0.18)
	elif t_idx in [7, 21, 25, 26]: # Selvas / Amazonas / Templo Maya: luciérnagas esmeralda/doradas flotando
		p_col = Color(0.66, 1.0, 0.34, 0.88); grav = Vector3(0.2, 0.5, 0.2); p_sz = Vector2(0.20, 0.20)
	else:
		return

	_biome_particles = CPUParticles3D.new()
	_biome_particles.name = "BiomeAmbientParticles"
	_biome_particles.amount = 65 if (OS.has_feature("web") or OS.has_feature("android")) else 130
	_biome_particles.lifetime = 2.6
	_biome_particles.preprocess = 1.5
	_biome_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_biome_particles.emission_box_extents = Vector3(26.0, 9.0, 32.0)
	_biome_particles.gravity = grav
	_biome_particles.initial_velocity_min = 0.6
	_biome_particles.initial_velocity_max = 2.2
	var qm := QuadMesh.new()
	qm.size = p_sz
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = p_col
	if t_idx in [5, 7, 21, 25, 26]:
		mat.emission_enabled = true
		mat.emission = Color(p_col.r, p_col.g, p_col.b)
		mat.emission_energy_multiplier = 2.4
	qm.material = mat
	_biome_particles.mesh = qm
	add_child(_biome_particles)

func _apply_weather(idx: int) -> void:
	_weather_idx = idx % 5
	var is_rain: bool = (_weather_idx == 3)
	if _weather_idx == 4:
		_dyn_cycle_t = 0.0
	if _rain_particles:
		_rain_particles.emitting = is_rain
	if hud and hud.has_method("set_rain_lens_amount"):
		hud.set_rain_lens_amount(0.85 if is_rain else 0.0)
	if player_car and "wet_road" in player_car:
		player_car.wet_road = is_rain
	if track and track.has_method("set_road_wetness"):
		var wet_v: float = 0.68 if _weather_idx == 0 else (0.44 if (_weather_idx == 1 or _weather_idx == 4) else (0.24 if _weather_idx == 2 else 0.96))
		track.set_road_wetness(wet_v)
	if track and track.has_method("set_night_glow_factor"):
		var ng: float = 1.28 if (_weather_idx == 0 or _weather_idx == 3) else (0.92 if _weather_idx == 1 else (0.45 if _weather_idx == 2 else 0.55))
		track.set_night_glow_factor(ng)
	if _env and _env.sky:
		if OS.has_feature("web"):
			_env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		if _weather_idx == 0 and _hdri_sky_mat != null:
			_env.sky.sky_material = _hdri_sky_mat
		elif _sky_mat != null:
			_env.sky.sky_material = _sky_mat
	if _sky_mat:
		var web_day_mode: float = 1.78 if (OS.has_feature("web") and _weather_idx == 0) else float(_weather_idx)
		_sky_mat.set_shader_parameter("time_mode", 0.0 if is_rain else (1.75 if _weather_idx == 4 else web_day_mode))

	var is_web_w: bool = OS.has_feature("web")
	if _weather_idx == 0:
		# Día Soleado AAA 5600K (Exposición controlada 0.78 AgX — cero deslumbramiento, contraste nítido!)
		if _sun:
			_sun.light_color = Color(1.0, 0.95, 0.88)
			_sun.light_energy = 1.02 if is_web_w else 0.96
			_sun.rotation_degrees = Vector3(-28, 48, 0)
		if _env:
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			_env.ambient_light_sky_contribution = 0.34
			_env.background_energy_multiplier = 0.72
			_env.ambient_light_color = Color(0.42, 0.54, 0.72)
			_env.ambient_light_energy = 0.42 if is_web_w else 0.38
			_env.tonemap_mode = Environment.TONE_MAPPER_AGX
			_env.tonemap_exposure = 0.80 if is_web_w else 0.78
			_env.adjustment_enabled = true
			_env.adjustment_brightness = 0.98
			_env.adjustment_contrast = 1.12
			_env.adjustment_saturation = 1.04
			_env.fog_aerial_perspective = 0.24
			_env.fog_light_color = Color(0.62, 0.70, 0.82)
			_env.fog_density = 0.00018 if is_web_w else 0.00024
			_env.fog_sun_scatter = 0.24
		if player_car and player_car.has_method("set_headlights_enabled"):
			player_car.set_headlights_enabled(false)
	elif _weather_idx == 1:
		# Atardecer Golden Hour AAA (Forza/NFS Miami: Sol dorado balanceado, cero sobreexposición!)
		if _sun:
			_sun.light_color = Color(1.0, 0.80, 0.54)
			_sun.light_energy = 1.05
			_sun.rotation_degrees = Vector3(-18, 52, 0)
		if _env:
			_env.tonemap_mode = Environment.TONE_MAPPER_AGX
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			_env.ambient_light_sky_contribution = 0.32
			_env.background_energy_multiplier = 0.68
			_env.ambient_light_color = Color(0.34, 0.42, 0.60)
			_env.ambient_light_energy = 0.36
			_env.fog_light_color = Color(0.68, 0.56, 0.48)
			_env.fog_density = 0.00028
			_env.fog_sun_scatter = 0.32
			_env.tonemap_exposure = 0.78
			_env.adjustment_enabled = true
			_env.adjustment_brightness = 0.98
			_env.adjustment_contrast = 1.14
			_env.adjustment_saturation = 1.06
		if player_car and player_car.has_method("set_headlights_enabled"):
			player_car.set_headlights_enabled(true)
	elif _weather_idx == 2:
		# Noche Real Motorsport (Cielo zafiro profundo + luz lunar fría + faros LED encendidos!)
		if _sun:
			_sun.light_color = Color(0.56, 0.70, 0.95)
			_sun.light_energy = 0.40
			_sun.rotation_degrees = Vector3(-34, -40, 0)
		if _env:
			_env.tonemap_mode = Environment.TONE_MAPPER_AGX
			_env.background_energy_multiplier = 0.42
			_env.ambient_light_sky_contribution = 0.25
			_env.ambient_light_color = Color(0.18, 0.24, 0.38)
			_env.ambient_light_energy = 0.38
			_env.fog_light_color = Color(0.08, 0.12, 0.20)
			_env.fog_density = 0.00018
			_env.tonemap_exposure = 0.84
		if player_car and player_car.has_method("set_headlights_enabled"):
			player_car.set_headlights_enabled(true)
	elif _weather_idx == 3:
		# Lluvia / Tormenta Urbana (Gris pizarra frío + reflejos mojados + faros encendidos!)
		if _sun:
			_sun.light_color = Color(0.72, 0.80, 0.92)
			_sun.light_energy = 0.56
			_sun.rotation_degrees = Vector3(-34, -40, 0)
		if _env:
			_env.tonemap_mode = Environment.TONE_MAPPER_AGX
			_env.background_energy_multiplier = 0.55
			_env.ambient_light_sky_contribution = 0.30
			_env.ambient_light_color = Color(0.32, 0.40, 0.52)
			_env.ambient_light_energy = 0.40
			_env.fog_light_color = Color(0.38, 0.44, 0.54)
			_env.fog_density = 0.00020
			_env.tonemap_exposure = 0.80
		if player_car and player_car.has_method("set_headlights_enabled"):
			player_car.set_headlights_enabled(true)
		if hud and _race_running:
			hud.show_event_banner("CLIMA: TORMENTA URBANA  ·  PISO MOJADO", Color(0.45, 0.82, 1.0))
	else:
		# 5th Weather: Live Dynamic Time-of-Day Cycle (Golden Afternoon -> Sunset -> Blue-Hour Dusk!)
		_update_dynamic_time_of_day(0.0)
		if hud and _race_running:
			hud.show_event_banner("CLIMA: CICLO DINÁMICO EN VIVO  ·  OCASO -> CREPÚSCULO", Color(1.0, 0.76, 0.34))

func _update_dynamic_time_of_day(delta: float) -> void:
	_dyn_cycle_t = minf(1.0, _dyn_cycle_t + delta / 75.0)
	var t_mode: float = lerpf(1.75, 0.0, _dyn_cycle_t)
	if _sky_mat:
		_sky_mat.set_shader_parameter("time_mode", t_mode)
	if _sun:
		_sun.rotation_degrees = Vector3(lerpf(-36.0, -16.0, _dyn_cycle_t), lerpf(-42.0, -56.0, _dyn_cycle_t), 0.0)
		_sun.light_color = Color(1.0, 0.82, 0.56).lerp(Color(0.86, 0.78, 0.92), _dyn_cycle_t)
		_sun.light_energy = lerpf(1.02, 0.74, _dyn_cycle_t)
	if _env:
		_env.ambient_light_color = Color(0.74, 0.62, 0.54).lerp(Color(0.46, 0.58, 0.78), _dyn_cycle_t)
		_env.ambient_light_energy = lerpf(0.68, 0.56, _dyn_cycle_t)
		_env.fog_light_color = Color(0.80, 0.64, 0.52).lerp(Color(0.58, 0.68, 0.82), _dyn_cycle_t)
		_env.tonemap_exposure = 0.86
	if player_car and player_car.has_method("set_headlights_enabled"):
		player_car.set_headlights_enabled(_dyn_cycle_t > 0.42)
	if track and track.has_method("set_night_glow_factor"):
		track.set_night_glow_factor(lerpf(0.50, 1.45, _dyn_cycle_t))

func _on_race_started(_driver: String, paint_col: Color, caliper_col: Color, weather_idx: int, car_style: int, difficulty_idx: int, laps_count: int, track_idx: int) -> void:
	_cleanup_split_screen()
	if _in_replay:
		_stop_tv_replay()
	_in_garage = false
	_race_finished = false
	_race_time = 0.0
	_push_web_hud_event("RACE", 1, laps_count, 4, 4)
	_drift_gold_awarded = false
	_sp_at_risk = 0
	_sp_mult = 1
	_cine_slowmo_timer = 0.0
	_lap_splits.clear()
	_cur_lap_top_kmh = 0
	_cur_sector = 0
	_sector_start_t = 0.0
	_best_sectors = [999.0, 999.0, 999.0]
	_replay_buf.clear()
	_replay_accum = 0.0
	_t_0_100 = 0.0
	_t_0_200 = 0.0
	_t_0_300 = 0.0
	if hud and hud.has_method("reset_sector_badges"):
		hud.reset_sector_badges()
	if hud and hud.has_method("reset_accel_benchmarks"):
		hud.reset_accel_benchmarks()
	if hud and hud.has_method("play_cinematic_fade"):
		hud.play_cinematic_fade(0.42)
	if _finish_cam and is_instance_valid(_finish_cam):
		_finish_cam.current = false
		_finish_cam.queue_free()
		_finish_cam = null
	_game_mode = int(hud.selected_mode) if (hud and "selected_mode" in hud) else 0
	var use_track: int = _cup_round if _game_mode == 5 else track_idx
	if _game_mode == 5 and _saved_race_cfg.is_empty():
		_cup_round = 0
		_cup_points = 0
		use_track = 0
	_saved_race_cfg = [_driver, paint_col, caliper_col, weather_idx, car_style, difficulty_idx, laps_count]
	if track and int(track.track_id) != use_track:
		_on_track_changed(use_track)
	else:
		_place_car_on_grid(player_car, float(track.track_length) - 10.0, 3.0)
	player_car.control_scheme = 1 if _game_mode == 6 else 0
	player_car.current_lap = 1
	player_car.total_progress = 0.0
	player_car.drift_points = 0
	var saved_dmg: float = float(hud.get_selected_car_damage()) if (hud and hud.has_method("get_selected_car_damage")) else 0.0
	player_car.chassis_hp = clampf(100.0 - saved_dmg, 25.0, 100.0)
	player_car.nitro = 100.0
	player_car.wall_hit_count = 0
	_challenge_idx = int(hud.selected_challenge) if (hud and "selected_challenge" in hud) else 0
	_challenge_timer = 45.0
	_challenge_done = false
	_challenge_won = false
	_ai_radio_cd = 10.0
	total_laps = 1 if (_game_mode == 7 and _challenge_idx == 2) else clampi(laps_count, 1, 10)
	_top_speed_kmh = 0
	_prev_rank = rivals.size() + 1

	# Configure 8 Game Modes + exclude hidden rivals from group "ai_racer" so they NEVER bump or appear on minimap!
	var hide_rivals: bool = (_game_mode == 1 or _game_mode == 2 or _game_mode == 6 or _game_mode == 7)
	for ri in range(rivals.size()):
		var ai = rivals[ri]
		var is_vis: bool = (ri == 0) if _game_mode == 4 else (not hide_rivals)
		ai.visible = is_vis
		if is_vis:
			if not ai.is_in_group("ai_racer"): ai.add_to_group("ai_racer")
		else:
			if ai.is_in_group("ai_racer"): ai.remove_from_group("ai_racer")
		if _game_mode == 4 and ri == 0:
			if ai.has_method("set_display_name"):
				ai.set_display_name("JEFE · APEX PHANTOM", Color(1.0, 0.84, 0.18))
			if "base_speed" in ai:
				ai.base_speed = 92.0
		elif is_vis and "base_speed" in ai:
			var diff_mult: float = 0.86 if difficulty_idx == 0 else (1.0 if difficulty_idx == 1 else 1.13)
			ai.base_speed = float(ai.base_speed) * diff_mult
	if _game_mode == 3 and police_car:
		police_car.in_pursuit = true
		police_car.heat_level = 2
		if track and "pursuit_target" in track:
			track.pursuit_target = player_car

	if player_car and player_car.has_method("set_license_plate"):
		player_car.set_license_plate(_driver)
	if _online_mgr:
		_online_mgr.local_driver_name = _driver
		_online_mgr.local_paint = paint_col
		_online_mgr.local_car_ref = player_car
		if _online_mgr.is_online and _online_mgr.is_host and not _skip_rpc_broadcast:
			_online_mgr.broadcast_race_start(use_track, weather_idx, total_laps)

	if player_car and player_car.has_method("set_car_style"):
		player_car.set_car_style(car_style)
	if player_car and player_car.has_method("set_paint_color"):
		player_car.set_paint_color(paint_col)
	if player_car and player_car.has_method("set_paint_finish") and hud:
		player_car.set_paint_finish(int(hud.selected_finish))
	if player_car and player_car.has_method("set_gt3_wing_enabled") and hud:
		player_car.set_gt3_wing_enabled(bool(hud.selected_wing))
	if player_car and player_car.has_method("set_underglow_color"):
		player_car.set_underglow_color(caliper_col)
	if player_car and player_car.has_method("apply_tuning") and hud:
		player_car.apply_tuning(int(hud.lvl_engine), int(hud.lvl_nitro), int(hud.lvl_grip))
	if player_car and player_car.has_method("apply_engineering_setup") and hud:
		player_car.apply_engineering_setup(float(hud.setup_gears), float(hud.setup_susp), float(hud.setup_aero))
	if weather_idx == 0:
		_apply_track_biome_atmosphere(use_track)
	else:
		_apply_weather(weather_idx)

	if _showroom_cam and is_instance_valid(_showroom_cam):
		_showroom_cam.current = false
		_showroom_cam.queue_free()
		_showroom_cam = null
	if player_car and player_car.camera:
		player_car.camera.current = true

	if _game_mode == 6:
		_setup_split_screen(car_style, paint_col)
	else:
		# Dramatic GP TV Broadcast Grid Intro Camera sweeping around supercar during 3-2-1!
		if _grid_intro_cam and is_instance_valid(_grid_intro_cam):
			_grid_intro_cam.queue_free()
		_grid_intro_cam = Camera3D.new()
		_grid_intro_cam.name = "GridIntroTVCam"
		_grid_intro_cam.fov = 48.0
		_grid_intro_cam.far = 420.0 if OS.has_feature("web") else 1200.0
		add_child(_grid_intro_cam)
		_grid_intro_cam.current = true
		_in_grid_intro = true
		_grid_intro_t = 0.0

	_start_countdown()

func _toggle_pause() -> void:
	if _in_photo_mode:
		_toggle_photo_mode()
		return
	_in_pause = not _in_pause
	hud.set_pause_visible(_in_pause)
	player_car.controls_enabled = not _in_pause
	_push_web_hud_event("PAUSED" if _in_pause else "RACE", maxi(1, _web_hud_lap), total_laps, maxi(1, _web_hud_pos), 4)
	if player2_car and is_instance_valid(player2_car):
		player2_car.controls_enabled = not _in_pause
	for ai in rivals:
		ai.racing_enabled = not _in_pause
	if police_car: police_car.active = not _in_pause
	if traffic_mgr: traffic_mgr.active = not _in_pause

func _start_countdown() -> void:
	var sm := get_node_or_null("/root/SoundManager")

	track.set_start_lights(1)
	hud.show_countdown("3", Color(1.0, 0.22, 0.14))
	if player_car and player_car._engine_synth and player_car._engine_synth.has_method("trigger_fia_beep"):
		player_car._engine_synth.trigger_fia_beep(false)
	if sm and sm.has_method("play_ui_select"): sm.play_ui_select()
	await get_tree().create_timer(0.85).timeout

	track.set_start_lights(2)
	hud.show_countdown("2", Color(1.0, 0.62, 0.12))
	if player_car and player_car._engine_synth and player_car._engine_synth.has_method("trigger_fia_beep"):
		player_car._engine_synth.trigger_fia_beep(false)
	if sm and sm.has_method("play_ui_select"): sm.play_ui_select()
	await get_tree().create_timer(0.85).timeout

	track.set_start_lights(3)
	hud.show_countdown("1", Color(1.0, 0.88, 0.14))
	if player_car and player_car._engine_synth and player_car._engine_synth.has_method("trigger_fia_beep"):
		player_car._engine_synth.trigger_fia_beep(false)
	if sm and sm.has_method("play_ui_select"): sm.play_ui_select()
	await get_tree().create_timer(0.85).timeout

	track.set_start_lights(4)
	hud.show_countdown("¡YA!", Color(0.18, 1.0, 0.42))
	if _in_grid_intro:
		_in_grid_intro = false
		if _grid_intro_cam and is_instance_valid(_grid_intro_cam):
			_grid_intro_cam.current = false
			_grid_intro_cam.queue_free()
			_grid_intro_cam = null
		if player_car and player_car.camera and _game_mode != 6:
			player_car.camera.current = true
	if player_car and player_car._engine_synth and player_car._engine_synth.has_method("trigger_fia_beep"):
		player_car._engine_synth.trigger_fia_beep(true)
	if sm and sm.has_method("play_ui_deploy"): sm.play_ui_deploy()

	_race_running = true
	_current_lap_start = 0.0
	_sector_start_t = 0.0
	_cur_sector = 0
	_last_recorded_lap = 1
	player_car.controls_enabled = true
	if player2_car and is_instance_valid(player2_car):
		player2_car.controls_enabled = true
	# Perfect Launch Boost if player revs [W]/[UP] right on GO!
	if Input.is_physical_key_pressed(KEY_W) or (player_car.control_scheme == 0 and Input.is_physical_key_pressed(KEY_UP)):
		if player_car.has_method("trigger_perfect_launch"):
			player_car.trigger_perfect_launch()
		var lb: int = _award_combo_cash(350)
		hud.show_event_banner("SALIDA PERFECTA  ·  +TURBO INICIAL  ·  +$%d" % lb, Color(0.28, 0.96, 1.0))
		hud.unlock_achievement("LAUNCH", "SALIDA PERFECTA")
	for ri in range(rivals.size()):
		var ai = rivals[ri]
		ai.racing_enabled = ai.visible
	if police_car: police_car.active = (_game_mode == 0 or _game_mode == 3 or _game_mode == 5)
	if traffic_mgr: traffic_mgr.active = (_game_mode != 1 and _game_mode != 6 and _game_mode != 7)
	if _game_mode == 4:
		_apply_weather(3)
		hud.show_event_banner("DUELO JEFE 1v1  ·  VENCE A APEX PHANTOM (+$3,000)", Color(1.0, 0.82, 0.16))
	elif _game_mode == 2:
		hud.show_event_banner("DESAFÍO DRIFT  ·  META ORO: $4,000 (BRONCE $1,500 · PLATA $2,800)", Color(1.0, 0.82, 0.20))
	elif _game_mode == 5:
		hud.show_event_banner("COPA OLIMPIADA · RONDA %d/3 · %s" % [_cup_round + 1, str(track.track_display_name)], Color(0.32, 0.92, 1.0))
	elif _game_mode == 6:
		hud.show_event_banner("PANTALLA DIVIDIDA 2P  ·  J1 (WASD + INTRO) vs J2 (FLECHAS + SHIFT)", Color(0.96, 0.24, 0.24))
	elif _game_mode == 7:
		var c_banners: Array[String] = [
			"RETO JURADO (45S)  ·  SUPERA 340 KM/H EN RADAR (+$1,800)",
			"RETO JURADO (45S)  ·  ALCANZA $1,500 EN DRIFT PRO (+$1,800)",
			"RETO JURADO GP  ·  COMPLETA 1 VUELTA CON 0 CHOQUES (+$2,000)"
		]
		hud.show_event_banner(c_banners[_challenge_idx % 3], Color(0.32, 0.94, 1.0))

	await get_tree().create_timer(0.75).timeout
	hud.show_countdown("", Color.WHITE)

func _start_next_cup_round() -> void:
	if _saved_race_cfg.size() < 7:
		return
	_cup_round += 1
	_on_race_started(
		str(_saved_race_cfg[0]), _saved_race_cfg[1] as Color, _saved_race_cfg[2] as Color,
		int(_saved_race_cfg[3]), int(_saved_race_cfg[4]), int(_saved_race_cfg[5]), int(_saved_race_cfg[6]), _cup_round
	)

func _record_sector_split(sec_idx: int, sec_t: float) -> void:
	var col: Color
	var tag: String
	if sec_t < _best_sectors[sec_idx]:
		var was_first: bool = _best_sectors[sec_idx] > 900.0
		_best_sectors[sec_idx] = sec_t
		col = Color(0.22, 0.94, 0.48) if was_first else Color(0.80, 0.34, 1.0)
		tag = "REFERENCIA GP" if was_first else "RÉCORD MORADO"
	else:
		var delta_s: float = sec_t - _best_sectors[sec_idx]
		col = Color(0.96, 0.80, 0.24) if delta_s <= 0.8 else Color(0.84, 0.88, 0.94)
		tag = "+%.1fS" % delta_s
	if hud and hud.has_method("update_sector_badge"):
		hud.update_sector_badge(sec_idx, sec_t, col)
	if hud and _race_running and not _race_finished:
		hud.show_event_banner("SECTOR %d  ·  %04.1fS  ·  %s" % [sec_idx + 1, sec_t, tag], col)

func _start_tv_replay() -> void:
	if _replay_buf.size() < 10 or not player_car:
		if hud:
			hud.show_finish_again()
			hud.show_event_banner("SIN DATOS SUFICIENTES PARA REPETICIÓN TV", Color(0.96, 0.78, 0.20))
		return
	_in_replay = true
	_replay_idx = 0.0
	_replay_last_cam_idx = -1
	player_car.autopilot_enabled = false
	player_car.controls_enabled = false
	_replay_saved_pos = player_car.global_position
	_replay_saved_basis = player_car.global_transform.basis
	if _finish_cam and is_instance_valid(_finish_cam):
		_finish_cam.current = false
	_replay_cam = Camera3D.new()
	_replay_cam.name = "TVReplayCamera"
	_replay_cam.fov = 44.0
	_replay_cam.far = 420.0 if OS.has_feature("web") else 1200.0
	add_child(_replay_cam)
	_replay_cam.current = true
	if hud and hud.has_method("set_replay_banner"):
		hud.set_replay_banner(true, "CÁMARA 1/3 · TELEOBJETIVO RAS DE PISTA")
	if hud and hud.has_method("play_cinematic_fade"):
		hud.play_cinematic_fade(0.35)

func _stop_tv_replay() -> void:
	_in_replay = false
	if player_car and is_instance_valid(player_car):
		player_car.global_position = _replay_saved_pos
		player_car.global_transform.basis = _replay_saved_basis
	if _replay_cam and is_instance_valid(_replay_cam):
		_replay_cam.current = false
		_replay_cam.queue_free()
		_replay_cam = null
	if _finish_cam and is_instance_valid(_finish_cam):
		_finish_cam.current = true
	if hud and hud.has_method("show_finish_again"):
		hud.show_finish_again()
	if hud and hud.has_method("play_cinematic_fade"):
		hud.play_cinematic_fade(0.30)

func _update_tv_replay(delta: float) -> void:
	if _replay_buf.size() < 2 or not player_car or not _replay_cam or not is_instance_valid(_replay_cam):
		return
	var max_f: float = float(_replay_buf.size() - 1)
	_replay_idx = fmod(_replay_idx + delta * 20.0, max_f)
	var f0: int = clampi(int(_replay_idx), 0, _replay_buf.size() - 2)
	var f1: int = f0 + 1
	var frac: float = _replay_idx - float(f0)
	var pos: Vector3 = (_replay_buf[f0][0] as Vector3).lerp(_replay_buf[f1][0] as Vector3, frac)
	var bas: Basis = (_replay_buf[f0][1] as Basis).orthonormalized().slerp((_replay_buf[f1][1] as Basis).orthonormalized(), frac)
	player_car.global_position = pos
	player_car.global_transform.basis = bas

	var seg: int = clampi(int((_replay_idx / maxf(max_f, 1.0)) * 3.0), 0, 2)
	if seg != _replay_last_cam_idx:
		_replay_last_cam_idx = seg
		var cam_names: Array[String] = [
			"CÁMARA 1/3 · TELEOBJETIVO RAS DE PISTA",
			"CÁMARA 2/3 · GRÚA TV DE CURVA",
			"CÁMARA 3/3 · DRON AÉREO DE LLEGADA"
		]
		if hud and hud.has_method("set_replay_banner"):
			hud.set_replay_banner(true, cam_names[seg])

	var look_t: Vector3 = pos + Vector3(0.0, 0.85, 0.0)
	if seg == 0:
		var a0: int = clampi(int(max_f * 0.28), 0, _replay_buf.size() - 1)
		var ap0: Vector3 = _replay_buf[a0][0] as Vector3
		var ab0: Basis = _replay_buf[a0][1] as Basis
		_replay_cam.fov = 38.0
		_replay_cam.global_position = ap0 + ab0.x * 8.2 + Vector3(0.0, 1.35, 0.0)
	elif seg == 1:
		var a1: int = clampi(int(max_f * 0.62), 0, _replay_buf.size() - 1)
		var ap1: Vector3 = _replay_buf[a1][0] as Vector3
		var ab1: Basis = _replay_buf[a1][1] as Basis
		_replay_cam.fov = 44.0
		_replay_cam.global_position = ap1 - ab1.x * 10.5 + Vector3(0.0, 6.4, 0.0)
	else:
		_replay_cam.fov = 52.0
		var drone_t: Vector3 = pos + bas.z * 9.5 + bas.x * 5.2 + Vector3(0.0, 6.8, 0.0)
		_replay_cam.global_position = _replay_cam.global_position.lerp(drone_t, clampf(delta * 5.5, 0.0, 1.0))
	_replay_cam.look_at(look_t, Vector3.UP)

func _setup_split_screen(p1_style: int, p1_paint: Color) -> void:
	_cleanup_split_screen()
	if _gfx_quality <= 1:
		_apply_graphics_quality(2)

	player2_car = _load_script("res://race_car.gd").new()
	player2_car.name = "Player2Car"
	player2_car.control_scheme = 2
	add_child(player2_car)
	player2_car.track_ref = track
	player2_car.set_car_style((p1_style + 1) % 3)
	var p2_col: Color = Color(0.92, 0.14, 0.16) if p1_paint.r < 0.5 else Color(0.08, 0.58, 0.96)
	player2_car.set_paint_color(p2_col)
	player2_car.set_license_plate("PILOTO 2")
	player2_car.steer_sensitivity = player_car.steer_sensitivity
	player2_car.stability_assist = player_car.stability_assist
	player2_car.controls_enabled = false
	player2_car.current_lap = 1
	player2_car.total_progress = 0.0
	player2_car.nitro = 100.0
	if player2_car.camera:
		player2_car.camera.current = false
	if player2_car._engine_synth:
		player2_car._engine_synth.volume_db = -18.0
	_place_car_on_grid(player2_car, float(track.track_length) - 10.0, -3.0)

	_split_layer = CanvasLayer.new()
	_split_layer.name = "SplitScreen2PLayer"
	_split_layer.layer = 0
	add_child(_split_layer)

	var shared_w3d: World3D = get_viewport().world_3d

	var left_c := SubViewportContainer.new()
	left_c.anchor_left = 0.0; left_c.anchor_right = 0.5
	left_c.anchor_top = 0.0; left_c.anchor_bottom = 1.0
	left_c.stretch = true
	left_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_split_layer.add_child(left_c)

	var vp1 := SubViewport.new()
	vp1.world_3d = shared_w3d
	vp1.msaa_3d = Viewport.MSAA_DISABLED
	vp1.handle_input_locally = false
	vp1.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	left_c.add_child(vp1)

	_split_cam1 = Camera3D.new()
	_split_cam1.fov = 66.0; _split_cam1.far = 900.0
	vp1.add_child(_split_cam1)
	_split_cam1.current = true

	var right_c := SubViewportContainer.new()
	right_c.anchor_left = 0.5; right_c.anchor_right = 1.0
	right_c.anchor_top = 0.0; right_c.anchor_bottom = 1.0
	right_c.stretch = true
	right_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_split_layer.add_child(right_c)

	var vp2 := SubViewport.new()
	vp2.world_3d = shared_w3d
	vp2.msaa_3d = Viewport.MSAA_DISABLED
	vp2.handle_input_locally = false
	vp2.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	right_c.add_child(vp2)

	_split_cam2 = Camera3D.new()
	_split_cam2.fov = 66.0; _split_cam2.far = 900.0
	vp2.add_child(_split_cam2)
	_split_cam2.current = true

	var divider := ColorRect.new()
	divider.anchor_left = 0.5; divider.anchor_right = 0.5
	divider.anchor_top = 0.0; divider.anchor_bottom = 1.0
	divider.offset_left = -2; divider.offset_right = 2
	divider.color = Color(0.88, 0.14, 0.16, 0.95)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_split_layer.add_child(divider)

	var sb_badge := StyleBoxFlat.new()
	sb_badge.bg_color = Color(0.05, 0.06, 0.08, 0.86)
	sb_badge.border_color = Color(0.88, 0.14, 0.16, 0.90)
	sb_badge.border_width_left = 3
	sb_badge.content_margin_left = 10; sb_badge.content_margin_right = 10
	sb_badge.content_margin_top = 6; sb_badge.content_margin_bottom = 6

	var p1_card := PanelContainer.new()
	p1_card.anchor_left = 0.015; p1_card.anchor_top = 0.84
	p1_card.add_theme_stylebox_override("panel", sb_badge)
	p1_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_split_layer.add_child(p1_card)
	_split_p1_lbl = Label.new()
	_split_p1_lbl.text = "J1 · WASD + INTRO\n0 KM/H  |  V1/3  |  N2O 100%"
	_split_p1_lbl.add_theme_font_size_override("font_size", 14)
	_split_p1_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 0.99))
	p1_card.add_child(_split_p1_lbl)

	var sb_badge2 := sb_badge.duplicate() as StyleBoxFlat
	sb_badge2.border_color = Color(0.24, 0.80, 1.0, 0.92)
	var p2_card := PanelContainer.new()
	p2_card.anchor_left = 0.515; p2_card.anchor_top = 0.84
	p2_card.add_theme_stylebox_override("panel", sb_badge2)
	p2_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_split_layer.add_child(p2_card)
	_split_p2_lbl = Label.new()
	_split_p2_lbl.text = "J2 · FLECHAS + SHIFT\n0 KM/H  |  V1/3  |  N2O 100%"
	_split_p2_lbl.add_theme_font_size_override("font_size", 14)
	_split_p2_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 0.99))
	p2_card.add_child(_split_p2_lbl)

	if hud and "_hud_root" in hud and hud._hud_root:
		hud._hud_root.visible = false

func _cleanup_split_screen() -> void:
	if _split_layer and is_instance_valid(_split_layer):
		_split_layer.queue_free()
	_split_layer = null
	_split_cam1 = null
	_split_cam2 = null
	_split_p1_lbl = null
	_split_p2_lbl = null
	if player2_car and is_instance_valid(player2_car):
		player2_car.queue_free()
	player2_car = null
	if player_car and is_instance_valid(player_car):
		player_car.control_scheme = 0
	if hud and "_hud_root" in hud and hud._hud_root and not _in_garage:
		hud._hud_root.visible = true

func _update_split_screen(delta: float) -> void:
	if _split_cam1 and is_instance_valid(_split_cam1) and player_car:
		var back1: Vector3 = player_car.global_transform.basis.z
		var tgt1: Vector3 = player_car.global_position + back1 * 6.4 + Vector3(0.0, 2.25, 0.0)
		_split_cam1.global_position = _split_cam1.global_position.lerp(tgt1, clampf(delta * 10.0, 0.0, 1.0)) if _split_cam1.global_position.length() > 0.1 else tgt1
		_split_cam1.look_at(player_car.global_position + Vector3(0.0, 0.9, 0.0) - back1 * 5.0, Vector3.UP)
		_split_cam1.fov = lerpf(_split_cam1.fov, 78.0 if bool(player_car.is_nitro_active) else (64.0 + clampf(float(player_car.get_speed_kmh()) / 320.0, 0.0, 1.0) * 10.0), clampf(delta * 6.0, 0.0, 1.0))
	if _split_cam2 and is_instance_valid(_split_cam2) and player2_car and is_instance_valid(player2_car):
		var back2: Vector3 = player2_car.global_transform.basis.z
		var tgt2: Vector3 = player2_car.global_position + back2 * 6.4 + Vector3(0.0, 2.25, 0.0)
		_split_cam2.global_position = _split_cam2.global_position.lerp(tgt2, clampf(delta * 10.0, 0.0, 1.0)) if _split_cam2.global_position.length() > 0.1 else tgt2
		_split_cam2.look_at(player2_car.global_position + Vector3(0.0, 0.9, 0.0) - back2 * 5.0, Vector3.UP)
		_split_cam2.fov = lerpf(_split_cam2.fov, 78.0 if bool(player2_car.is_nitro_active) else (64.0 + clampf(float(player2_car.get_speed_kmh()) / 320.0, 0.0, 1.0) * 10.0), clampf(delta * 6.0, 0.0, 1.0))
	if _split_p1_lbl and player_car and player2_car and is_instance_valid(player2_car):
		var p1_pos: String = "1°" if float(player_car.total_progress) >= float(player2_car.total_progress) else "2°"
		var p2_pos: String = "1°" if float(player2_car.total_progress) > float(player_car.total_progress) else "2°"
		_split_p1_lbl.text = "J1 · %s · WASD + INTRO\n%3d KM/H  |  V%d/%d  |  N2O %d%%" % [p1_pos, player_car.get_speed_kmh(), mini(int(player_car.current_lap), total_laps), total_laps, int(round(float(player_car.nitro)))]
		_split_p2_lbl.text = "J2 · %s · FLECHAS + SHIFT\n%3d KM/H  |  V%d/%d  |  N2O %d%%" % [p2_pos, player2_car.get_speed_kmh(), mini(int(player2_car.current_lap), total_laps), total_laps, int(round(float(player2_car.nitro)))]

func _toggle_photo_mode() -> void:
	_in_photo_mode = not _in_photo_mode
	if hud:
		hud.set_photo_mode_visible(_in_photo_mode)
	player_car.controls_enabled = not _in_photo_mode
	for ai in rivals:
		ai.racing_enabled = not _in_photo_mode
	if police_car: police_car.active = not _in_photo_mode
	if traffic_mgr: traffic_mgr.active = not _in_photo_mode

	if _in_photo_mode:
		_photo_cam = Camera3D.new()
		_photo_cam.fov = 46.0
		_photo_cam.far = 1200.0
		add_child(_photo_cam)
		_photo_cam.current = true
		_showroom_angle = 0.8
		_photo_dist = 5.4
		_photo_height = 1.65
	else:
		if _photo_cam and is_instance_valid(_photo_cam):
			_photo_cam.current = false
			_photo_cam.queue_free()
			_photo_cam = null
		if player_car and player_car.camera:
			player_car.camera.current = true

func _capture_photo_png() -> void:
	if _photo_taking_shot or not _in_photo_mode:
		return
	_photo_taking_shot = true
	if hud and hud.has_method("set_photo_toolbar_hidden_for_shot"):
		hud.set_photo_toolbar_hidden_for_shot(true)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("user://fotos")
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var path: String = "user://fotos/apex_foto_%04d%02d%02d_%02d%02d%02d.png" % [
		int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1)),
		int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0))
	]
	var err: Error = img.save_png(path) if img else ERR_CANT_CREATE
	if hud and hud.has_method("set_photo_toolbar_hidden_for_shot"):
		hud.set_photo_toolbar_hidden_for_shot(false)
	if hud:
		if err == OK:
			hud.trigger_camera_flash()
			hud.show_event_banner("FOTO GUARDADA EN: %s" % path, Color(0.24, 0.94, 0.54))
		else:
			hud.show_event_banner("ERROR AL GUARDAR FOTO (.PNG)", Color(1.0, 0.30, 0.28))
	_photo_taking_shot = false

func _spawn_ghost_car() -> void:
	# Blue holographic ghost car disabled per user preference (keeps pista 100% realistic!)
	if _ghost_node and is_instance_valid(_ghost_node):
		_ghost_node.queue_free()
		_ghost_node = null
	return

func _update_ghost_replay(lap_elapsed: float) -> void:
	if _best_lap_samples.size() < 2 or not _ghost_node:
		return
	# Find the pair of recorded samples bracketing lap_elapsed
	var idx: int = 0
	var count: int = _best_lap_samples.size()
	while idx < count - 2 and float(_best_lap_samples[idx + 1][0]) < lap_elapsed:
		idx += 1
	var s0: Array = _best_lap_samples[idx]
	var s1: Array = _best_lap_samples[idx + 1]
	var dt: float = maxf(float(s1[0]) - float(s0[0]), 0.001)
	var t: float = clampf((lap_elapsed - float(s0[0])) / dt, 0.0, 1.0)
	_ghost_node.global_position = (s0[1] as Vector3).lerp(s1[1] as Vector3, t)
	_ghost_node.global_transform.basis = (s0[2] as Basis).slerp(s1[2] as Basis, t)

func _apply_ultra_photoreal_pipeline() -> void:
	# Edición ULTRA (PC Forward+ / Android Gama Alta): Iluminación fotográfica real, sombras 4K, reflejos SSR, SSAO, SDFGI y HDRI 2K!
	var vp := get_viewport()
	var is_pc_ultra: bool = not OS.has_feature("android") and not OS.has_feature("web")
	if vp:
		vp.scaling_3d_scale = 1.0 if is_pc_ultra else 0.85
		vp.msaa_3d = Viewport.MSAA_2X if is_pc_ultra else Viewport.MSAA_DISABLED
		vp.use_taa = is_pc_ultra
		vp.use_debanding = is_pc_ultra
	if _sun:
		_sun.shadow_enabled = true
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if is_pc_ultra else DirectionalLight3D.SHADOW_ORTHOGONAL
		_sun.directional_shadow_max_distance = 165.0 if is_pc_ultra else 78.0
		_sun.shadow_blur = 1.25 if is_pc_ultra else 0.0
		_sun.shadow_bias = 0.04 if is_pc_ultra else 0.07
		if not is_pc_ultra:
			RenderingServer.directional_shadow_atlas_set_size(1024, false)
	if _env:
		if _hdri_sky_mat and _env.sky:
			_env.sky.sky_material = _hdri_sky_mat
		_env.tonemap_mode = Environment.TONE_MAPPER_AGX if is_pc_ultra else Environment.TONE_MAPPER_ACES
		_env.tonemap_exposure = 0.78 if is_pc_ultra else 0.76
		_env.background_energy_multiplier = 0.72
		_env.ambient_light_sky_contribution = 0.34
		_env.adjustment_enabled = true
		_env.adjustment_brightness = 0.98
		_env.adjustment_contrast = 1.12
		_env.adjustment_saturation = 1.04
		_env.fog_enabled = true
		_env.fog_light_color = Color(0.20, 0.24, 0.32)
		_env.fog_density = 0.00065
		_env.fog_sky_affect = 0.24
		_env.glow_enabled = is_pc_ultra
		_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		_env.glow_hdr_threshold = 1.55
		_env.glow_intensity = 0.28 if is_pc_ultra else 0.0
		_env.glow_bloom = 0.08 if is_pc_ultra else 0.0
		if is_pc_ultra:
			# v7.1.1 High-FPS UE5 Forward+ Pipeline: SDFGI (3 cascades) + SSR (32-step) + SSAO + Volumetric Fog (sin doble GI!)
			_env.ssr_enabled = true
			_env.ssr_max_steps = 32
			_env.ssr_fade_in = 0.14
			_env.ssr_fade_out = 1.8
			_env.ssao_enabled = true
			_env.ssao_radius = 1.5
			_env.ssao_intensity = 1.85
			_env.ssao_power = 1.4
			_env.ssil_enabled = false
			_env.sdfgi_enabled = true
			_env.sdfgi_use_occlusion = true
			_env.sdfgi_bounce_feedback = 0.60
			_env.sdfgi_cascades = 3
			_env.volumetric_fog_enabled = true
			_env.volumetric_fog_density = 0.0045
			_env.volumetric_fog_anisotropy = 0.62
			_env.volumetric_fog_gi_inject = 1.0
			_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
			_env.glow_bloom = 0.20
	if _showroom_cam and is_instance_valid(_showroom_cam):
		_showroom_cam.far = 1100.0
	if player_car and is_instance_valid(player_car) and player_car.camera:
		player_car.camera.far = 1100.0

func _apply_web_auto_tier(tier: int) -> void:
	# Web tiers capped at 2: real-time shadows + MSAA on WebGL2 trigger shader recompiles (big stutters)
	# and keep weak GPUs stuck at 35-45 FPS, which feels "slow". We favour silky 60 FPS over extra sharpness.
	_web_auto_tier = clampi(tier, 0, 2)
	var vp := get_viewport()
	var dpr: float = maxf(DisplayServer.screen_get_scale(), 1.0)
	var sc: float = clampf(0.95 / dpr, 0.42, 0.78)
	var far_d: float = 1800.0
	var use_msaa: bool = false
	var use_glow: bool = false
	var use_shadow: bool = false
	if _web_auto_tier == 2 and not _is_mobile_web:
		# AUTO ALTO WEB (PC): nitidez ULTRA 100% nativa + MSAA 2X + mundo completo sin pop-in
		sc = 1.0
		far_d = 1800.0
		use_msaa = true
		use_glow = false
		use_shadow = false
	elif _web_auto_tier >= 1:
		# AUTO MEDIO WEB/ANDROID: mundo completo sin pop-in y 60 FPS constantes
		sc = clampf(1.0 / dpr, 0.78, 0.90) if _is_mobile_web else clampf(0.90 / dpr, 0.78, 0.90)
		far_d = 1800.0
		use_glow = false
	else:
		# AUTO LIGERO WEB/ANDROID: mundo 100% visible sin pop-in y 60 FPS
		sc = clampf(0.90 / dpr, 0.72, 0.84) if _is_mobile_web else clampf(0.82 / dpr, 0.72, 0.82)
		far_d = 1800.0
		use_glow = false

	if vp:
		vp.msaa_3d = Viewport.MSAA_2X if use_msaa else Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_taa = false
		vp.use_debanding = false
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = sc
	if _sun:
		_sun.shadow_enabled = use_shadow
		if use_shadow:
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			_sun.directional_shadow_max_distance = 62.0
			_sun.shadow_bias = 0.06
			_sun.shadow_normal_bias = 1.4
	if _env:
		_env.glow_enabled = use_glow
		if use_glow:
			_env.glow_intensity = 0.45
			_env.glow_bloom = 0.12
			_env.glow_hdr_threshold = 1.08
		_env.ssr_enabled = false
		_env.ssao_enabled = false
	if _showroom_cam and is_instance_valid(_showroom_cam):
		_showroom_cam.far = far_d
	if player_car and is_instance_valid(player_car) and player_car.camera:
		player_car.camera.far = far_d

func _update_web_adaptive_quality(delta: float) -> void:
	if (not OS.has_feature("web") and not OS.has_feature("android")) or not _web_auto_enabled or delta <= 0.0001 or delta > 0.5:
		return
	if _web_cooldown > 0.0:
		_web_cooldown -= delta
		return
	_web_fps_accum += delta
	_web_fps_frames += 1
	if _web_fps_accum < 1.4:
		return
	var avg_fps: float = float(_web_fps_frames) / _web_fps_accum
	_web_fps_accum = 0.0
	_web_fps_frames = 0

	var max_tier: int = 1 if _is_mobile_web else 2
	if avg_fps >= 58.0 and _web_auto_tier < max_tier and _web_downgrades < 2:
		# Upgrade only after a sustained ~4s of rock-solid FPS (and never after repeated drops -> no ping-pong stutter)
		_web_good_streak += 1
		if _web_good_streak >= 3:
			_web_good_streak = 0
			_apply_web_auto_tier(_web_auto_tier + 1)
			_web_cooldown = 3.0
	elif avg_fps < 30.0 and _web_auto_tier > 0:
		_web_good_streak = 0
		_web_downgrades += 1
		_apply_web_auto_tier(0)
		_web_cooldown = 3.5
	elif avg_fps < 38.0 and _web_auto_tier > 1:
		# Drop quickly as soon as FPS dips below ~52 so the game never "se pone lento"
		_web_good_streak = 0
		_web_downgrades += 1
		_apply_web_auto_tier(_web_auto_tier - 1)
		_web_cooldown = 2.5
	else:
		_web_good_streak = 0

func _apply_graphics_quality(q_idx: int) -> void:
	_gfx_quality = q_idx % 4
	var vp := get_viewport()
	var is_web: bool = OS.has_feature("web")
	var is_android: bool = OS.has_feature("android")
	if is_web and _web_auto_enabled and q_idx == 0:
		_apply_web_auto_tier(_web_auto_tier)
		return
	if _gfx_quality == 0:
		# ALTO OPTIMIZADO (Máxima fluidez 60 FPS en PC / Android HD 100% sin renderizado doble!)
		if vp:
			var dpr_a: float = clampf(DisplayServer.screen_get_scale(), 1.0, 3.0) if is_android else 1.0
			vp.msaa_3d = Viewport.MSAA_2X if (is_web and not _is_mobile_web) else Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if (is_web or is_android) else Viewport.SCREEN_SPACE_AA_FXAA
			vp.use_taa = false
			vp.use_debanding = false
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = (0.90 if _is_mobile_web else (1.0 if is_web else (clampf(1.25 / dpr_a, 0.72, 0.90) if is_android else 0.90)))
		if _sun:
			_sun.shadow_enabled = false
		if _env:
			_env.glow_enabled = false
			_env.ssr_enabled = false
			_env.ssao_enabled = false
		if player_car and is_instance_valid(player_car) and player_car.camera:
			player_car.camera.far = 1800.0
		if _showroom_cam and is_instance_valid(_showroom_cam):
			_showroom_cam.far = 1800.0
		if hud and _race_running: hud.show_event_banner("GRÁFICOS: ALTO OPTIMIZADO iGPU  [F2]", Color(0.92, 0.95, 0.98))
	elif _gfx_quality == 1:
		# ULTRA CINEMATOGRÁFICO (GPU Dedicada: SSR Reflejos Espejo + SSAO + Sombras HD 4-Split!)
		if vp:
			vp.msaa_3d = Viewport.MSAA_DISABLED if is_web else Viewport.MSAA_2X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			vp.use_taa = false
			vp.use_debanding = not is_web
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 0.72 if is_web else 1.0
		if _sun:
			_sun.shadow_enabled = true
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			_sun.directional_shadow_max_distance = 125.0
		if _env:
			_env.glow_enabled = not is_web
			_env.ssr_enabled = not is_web
			_env.ssr_max_steps = 24
			_env.ssr_fade_in = 0.15
			_env.ssr_fade_out = 2.0
			_env.ssao_enabled = not is_web
			_env.ssao_radius = 1.5
			_env.ssao_intensity = 1.65
		if hud and _race_running: hud.show_event_banner("GRÁFICOS: ULTRA CINEMATOGRÁFICO (SSR + SSAO + SOMBRAS HD)  [F2]", Color(0.28, 0.96, 1.0))
	elif _gfx_quality == 2:
		# MEDIO RÁPIDO
		if vp:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if is_web else Viewport.SCREEN_SPACE_AA_FXAA
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if is_web else Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = 0.64 if is_web else 0.78
		if _sun:
			_sun.shadow_enabled = false
		if _env:
			_env.glow_enabled = not is_web
			_env.ssr_enabled = false
			_env.ssao_enabled = false
		if hud and _race_running: hud.show_event_banner("GRÁFICOS: MEDIO RÁPIDO  [F2]", Color(0.88, 0.90, 0.94))
	else:
		# ULTRA-LIGERO (Máximo FPS en cualquier PC o navegador!)
		if vp:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if is_web else Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = 0.50 if is_web else 0.68
		if _sun: _sun.shadow_enabled = false
		if _env:
			_env.glow_enabled = false
			_env.ssr_enabled = false
			_env.ssao_enabled = false
		if hud and _race_running: hud.show_event_banner("GRÁFICOS: ULTRA-LIGERO (MÁX FPS)  [F2]", Color(0.90, 0.94, 0.98))

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		_idle_garage_timer = 0.0
		if _in_attract_mode and ((event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed)):
			_in_attract_mode = false
			Engine.time_scale = 1.0
			get_tree().reload_current_scene()
	if _in_garage:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
				var vp_w: float = get_viewport().get_visible_rect().size.x
				_showroom_dragging = mb.pressed and (mb.position.x > vp_w * 0.36)
		elif event is InputEventMouseMotion and _showroom_dragging:
			var mm := event as InputEventMouseMotion
			_showroom_angle += mm.relative.x * 0.0085
			_showroom_pitch = clampf(_showroom_pitch + mm.relative.y * 0.008, 0.95, 3.45)

func _process(delta: float) -> void:
	# 1. Post-procesado Realista de Alta Velocidad (Radial Motion Blur progresivo >210 km/h + Nitro!)
	if _nitro_fx_mat and player_car:
		var spd_kmh_fx: float = absf(player_car.current_speed) * 3.6
		var speed_blur: float = clampf((spd_kmh_fx - 210.0) / 145.0, 0.0, 0.58)
		var nitro_on: bool = player_car.is_nitro_active and absf(player_car.current_speed) > 6.0 and player_car.nitro > 1.0
		var target_i: float = 1.0 if nitro_on else speed_blur
		var rate: float = 6.0 if nitro_on else 3.5
		_nitro_fx_intensity = lerpf(_nitro_fx_intensity, target_i, clampf(delta * rate, 0.0, 1.0))
		if _nitro_fx_intensity < 0.002 and not nitro_on:
			_nitro_fx_intensity = 0.0
		if _nitro_fx_rect:
			_nitro_fx_rect.visible = (_nitro_fx_intensity > 0.01)
		if _nitro_fx_intensity > 0.01:
			_nitro_fx_mat.set_shader_parameter("intensity", _nitro_fx_intensity)

	# 2. Actualizar HUD Modular Need for Speed (Velocímetro, Marcha, RPM, Barra Nitro + Logro 300 KM/H + Modo Drift)
	if _nfs_hud and _nfs_hud.visible and player_car and _nfs_hud.has_method("update_hud"):
		var live_kmh: float = absf(player_car.current_speed) * 3.6
		_nfs_hud.call(
			"update_hud",
			live_kmh,
			player_car.get_rpm_ratio(),
			player_car.get_gear_label(),
			player_car.nitro / 100.0,
			player_car.is_nitro_active
		)
		var gc_live := get_node_or_null("/root/GameConfig")
		if gc_live:
			if live_kmh >= 300.0 and not bool((gc_live.get("achievements") as Dictionary).get("speed_300", false)):
				var a300: Dictionary = gc_live.call("unlock_achievement", "speed_300") as Dictionary
				if not a300.is_empty() and _nfs_hud.has_method("show_achievement_banner"):
					_nfs_hud.call("show_achievement_banner", str(a300["title"]), int(a300["reward"]))
			if str(gc_live.get("game_mode")) == "Drift" and _nfs_hud.has_method("update_mode_status"):
				var mult: int = mini(5, 1 + int(player_car.current_drift_chain / 1.8)) if player_car.is_drifting else 1
				_nfs_hud.call("update_mode_status", "🔥 MODO DRIFT · %d PTS  (x%d)" % [player_car.drift_points, mult], Color(0.98, 0.78, 0.22))
		_update_nfs_ghost_and_alerts(delta)

	# GP Quick Olympiad Controls Guide toggle!
	var f1: bool = Input.is_physical_key_pressed(KEY_F1)
	if f1 and not _f1_prev and hud and hud.has_method("toggle_help_guide"):
		hud.toggle_help_guide()
	_f1_prev = f1

	# T key Manual / Automatic Transmission toggle (syncs current gear smoothly!)
	var t_down: bool = Input.is_physical_key_pressed(KEY_T)
	if t_down and not _t_prev and player_car and "manual_transmission" in player_car:
		if not player_car.manual_transmission:
			player_car.manual_gear = player_car.get_gear()
		player_car.manual_transmission = not player_car.manual_transmission
		if hud and _race_running:
			hud.show_event_banner("TRANSMISIÓN: %s" % ("MANUAL [E/Z] (+6% ACEL)" if player_car.manual_transmission else "AUTOMÁTICA"), Color(0.95, 0.86, 0.24))
	_t_prev = t_down

	# Adaptive WebGL2 quality auto-tuner (raises graphics when browser has headroom, lowers smoothly if FPS drops!)
	_update_web_adaptive_quality(delta)

	# F2 live graphics quality toggle anytime (on Web, toggles manual override or re-enables AUTO on wrap!)
	var f2: bool = Input.is_physical_key_pressed(KEY_F2)
	if f2 and not _f2_prev:
		if OS.has_feature("web"):
			if _web_auto_enabled:
				_web_auto_enabled = false
				_apply_graphics_quality(0)
			elif _gfx_quality == 3:
				_web_auto_enabled = true
				_web_auto_tier = 2
				_web_cooldown = 1.5
				_apply_web_auto_tier(2)
				if hud and _race_running: hud.show_event_banner("GRÁFICOS: AUTO ADAPTATIVO WEB  [F2]", Color(0.28, 0.96, 1.0))
			else:
				_apply_graphics_quality(_gfx_quality + 1)
		else:
			_apply_graphics_quality(_gfx_quality + 1)
	_f2_prev = f2

	# F3 live weather toggle anytime (4 modes incl. Urban Rainstorm!)
	var f3: bool = Input.is_physical_key_pressed(KEY_F3)
	if f3 and not _f3_prev:
		_apply_weather(_weather_idx + 1)
	_f3_prev = f3

	# F4 live GP GP Scientific Telemetry toggle!
	var f4: bool = Input.is_physical_key_pressed(KEY_F4)
	if f4 and not _f4_prev and hud and hud.has_method("toggle_fia_telemetry"):
		hud.toggle_fia_telemetry()
	_f4_prev = f4

	# F8 live Engineering Performance Monitor (FPS / Frame ms / Draw Calls / Primitives / RAM / VRAM)!
	var f8: bool = Input.is_physical_key_pressed(KEY_F8)
	if f8 and not _f8_prev and hud and hud.has_method("toggle_profiler"):
		hud.toggle_profiler()
		_prof_accum = 0.25
	_f8_prev = f8
	if hud and hud.has_method("is_profiler_visible") and hud.is_profiler_visible():
		_prof_accum += delta
		if _prof_accum >= 0.25:
			_prof_accum = 0.0
			var fps_v: int = int(Engine.get_frames_per_second())
			var ft_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			var ram_mb: float = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
			var vram_mb: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
			var q_names: Array[String] = ["ALTO iGPU", "ULTRA", "MEDIO", "LIGERO"]
			var q_str: String = q_names[_gfx_quality % q_names.size()]
			if OS.has_feature("web") and _web_auto_enabled:
				var auto_names: Array[String] = ["AUTO LIGERO 68%", "AUTO MEDIO 85% GLOW", "AUTO ALTO 100% MSAA+SOMBRAS"]
				q_str = auto_names[clampi(_web_auto_tier, 0, 2)]
			var ren_str: String = "WebGL2" if OS.has_feature("web") else "Forward+"
			hud.update_profiler((
				"MONITOR DE INGENIERÍA  [F8]\n" +
				"FPS: %d   |   FRAME: %.1f ms\n" +
				"DRAW CALLS: %d   |   PRIMS: %.1fK\n" +
				"RAM: %.0f MB   |   VRAM: %.0f MB\n" +
				"PERFIL: %s  (%s)"
			) % [fps_v, ft_ms, dc, float(prims) / 1000.0, ram_mb, vram_mb, q_str, ren_str])

	# F6 Olympiad Showcase AI Autopilot toggle!
	var f6: bool = Input.is_physical_key_pressed(KEY_F6)
	if f6 and not _f6_prev and player_car and "autopilot_enabled" in player_car:
		player_car.autopilot_enabled = not player_car.autopilot_enabled
		if hud and _race_running:
			hud.show_event_banner("PILOTO AUTOMÁTICO DEMO IA: %s  [F6]" % ("ACTIVO" if player_car.autopilot_enabled else "MANUAL"), Color(0.28, 0.94, 1.0))
	_f6_prev = f6

	# L key Dynamic 3D Racing Line toggle (GP Pro style)!
	var l_down: bool = Input.is_physical_key_pressed(KEY_L)
	if l_down and not _l_prev and track and track.has_method("toggle_racing_line"):
		var rl_on: bool = track.toggle_racing_line()
		if hud and _race_running:
			hud.show_event_banner("LÍNEA DE TRAZADA 3D: %s  [L]" % ("ACTIVADA" if rl_on else "OCULTA"), Color(0.24, 0.96, 0.44))
	_l_prev = l_down

	# F7 AI & Police Spectator Camera toggle!
	var f7: bool = Input.is_physical_key_pressed(KEY_F7)
	if f7 and not _f7_prev and _race_running and not _race_finished:
		_spectate_idx = (_spectate_idx + 1) % (rivals.size() + 2)
		if _spectate_idx == 0:
			if _spectate_cam and is_instance_valid(_spectate_cam):
				_spectate_cam.current = false
			if player_car and player_car.camera:
				player_car.camera.current = true
			if hud: hud.show_event_banner("CÁMARA: TU SUPERDEPORTIVO  [F7]", Color(0.92, 0.96, 1.0))
		else:
			if not _spectate_cam or not is_instance_valid(_spectate_cam):
				_spectate_cam = Camera3D.new()
				_spectate_cam.fov = 58.0; _spectate_cam.far = 1200.0
				add_child(_spectate_cam)
			_spectate_cam.current = true
			var s_label: String = "INTERCEPTOR POLICIAL" if _spectate_idx > rivals.size() else str(rivals[_spectate_idx - 1].racer_name)
			if hud: hud.show_event_banner("ESPECTADOR IA: %s  [F7]" % s_label, Color(1.0, 0.84, 0.20))
	_f7_prev = f7

	# Update AI/Police Spectator Camera when active
	if _spectate_idx > 0 and _spectate_cam and is_instance_valid(_spectate_cam) and _spectate_cam.current:
		var tgt: Node3D = police_car if _spectate_idx > rivals.size() else (rivals[_spectate_idx - 1] as Node3D)
		if tgt and is_instance_valid(tgt):
			var back_s: Vector3 = tgt.global_transform.basis.z
			_spectate_cam.global_position = _spectate_cam.global_position.lerp(tgt.global_position + back_s * 6.2 + Vector3(0.0, 2.3, 0.0), clampf(delta * 9.0, 0.0, 1.0))
			_spectate_cam.look_at(tgt.global_position + Vector3(0.0, 0.9, 0.0) - back_s * 5.0, Vector3.UP)

	# M key Rear-View Mirror toggle (disabled in 2P Split-Screen so P2 can use M for Drift)!
	var m_down: bool = Input.is_physical_key_pressed(KEY_M)
	if m_down and not _m_prev and _game_mode != 6 and hud and hud.has_method("toggle_mirror"):
		hud.toggle_mirror()
	_m_prev = m_down

	# V key Dynamic Synthwave Music mute toggle!
	var v_down: bool = Input.is_physical_key_pressed(KEY_V)
	if v_down and not _v_prev and _music:
		_music.music_enabled = not _music.music_enabled
		if hud and _race_running:
			hud.show_event_banner("MÚSICA SYNTHWAVE: %s  [V]" % ("ACTIVADA" if _music.music_enabled else "SILENCIADA"), Color(0.88, 0.92, 0.96))
	_v_prev = v_down

	# Update Live Rear-View Mirror Camera only while racing & mirror is visible
	if _race_running and not _in_garage and hud and "mirror_cam" in hud and hud.mirror_cam and is_instance_valid(hud.mirror_cam) and player_car and hud.has_method("is_mirror_visible") and hud.is_mirror_visible():
		var back_dir: Vector3 = player_car.global_transform.basis.z
		var m_pos: Vector3 = player_car.global_position + Vector3(0.0, 1.55, 0.0) + back_dir * 0.4
		hud.mirror_cam.global_position = m_pos
		hud.mirror_cam.look_at(m_pos + back_dir * 24.0, Vector3.UP)
	if _music:
		_music.racing_active = _race_running and not _in_pause and not _race_finished
		var high_inten: bool = (player_car and bool(player_car.is_nitro_active)) or (police_car and bool(police_car.in_pursuit)) or (_last_recorded_lap >= total_laps)
		_music.intensity = 1.0 if high_inten else 0.35
	if _siren:
		var pursuing: bool = _race_running and not _in_pause and not _race_finished and police_car != null and bool(police_car.in_pursuit)
		_siren.siren_active = pursuing
		if pursuing and player_car:
			var p_dist_pol: float = police_car.global_position.distance_to(player_car.global_position)
			_siren.proximity = clampf(1.0 - (p_dist_pol / 85.0), 0.15, 1.0)

	# Keep 3D Rain emitter centered above the player's supercar
	if _rain_particles and _rain_particles.emitting and player_car:
		_rain_particles.global_position = player_car.global_position + Vector3(0.0, 14.0, 0.0)
	if _biome_particles and is_instance_valid(_biome_particles) and player_car:
		_biome_particles.global_position = player_car.global_position + Vector3(0.0, 6.5, 0.0)

	# ESC exits TV Replay or toggles legacy Pause Menu (bypassed when NFSRacingHUD handles PauseMenu!)
	var esc_down: bool = Input.is_physical_key_pressed(KEY_ESCAPE) or Input.is_joy_button_pressed(0, JOY_BUTTON_START)
	if esc_down and not _esc_prev:
		if _in_replay:
			_stop_tv_replay()
		elif _race_running and not _race_finished and not _use_nfs_mode:
			_toggle_pause()
	_esc_prev = esc_down

	# P key Photo Mode toggle during race
	var p_down: bool = Input.is_physical_key_pressed(KEY_P)
	if p_down and not _p_prev and _race_running and not _race_finished and not _in_pause:
		_toggle_photo_mode()
	_p_prev = p_down

	if _in_pause:
		Engine.time_scale = 1.0
		return

	if _in_garage and _showroom_cam and is_instance_valid(_showroom_cam) and player_car:
		if not _showroom_dragging:
			_showroom_angle += delta * 0.30
		var vp_sz: Vector2 = get_viewport().get_visible_rect().size
		var is_port: bool = vp_sz.y > vp_sz.x
		var center: Vector3 = player_car.global_position + Vector3(0.0, 0.82 if not is_port else -0.65, 0.0)
		var cam_dist: float = 6.4 if not is_port else 7.4
		var cam_pos: Vector3 = center + Vector3(cos(_showroom_angle) * cam_dist, _showroom_pitch + (0.30 if not is_port else 1.20), sin(_showroom_angle) * cam_dist)
		_showroom_cam.global_position = cam_pos
		var right_offset: Vector3 = _showroom_cam.global_transform.basis.x * (-1.55 if not is_port else 0.0)
		_showroom_cam.look_at(center + right_offset, Vector3.UP)
		# Olympiad Stand Attract Mode: after 25s idle in Garage (offline), launch automatic TV Drone showcase!
		if not _in_attract_mode and (not _online_mgr or not _online_mgr.is_online):
			_idle_garage_timer += delta
			if _idle_garage_timer >= 25.0:
				_in_attract_mode = true
				_idle_garage_timer = 0.0
				if hud:
					hud.force_enter_race_hud()
					_on_race_started("DEMO OLIMPIADA", hud.selected_paint, hud.selected_underglow, int(hud.selected_weather), int(hud.selected_car), 1, 2, int(hud.selected_track))
					player_car.autopilot_enabled = true
					player_car.cam_mode = 3
					hud.show_event_banner("MODO EXHIBICIÓN AUTOMÁTICA  ·  PULSA CUALQUIER TECLA PARA JUGAR", Color(0.28, 0.96, 1.0))
		return

	if _in_photo_mode and _photo_cam and is_instance_valid(_photo_cam) and player_car:
		var orbit_in: float = (1.0 if (Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) else 0.0) - (1.0 if (Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)) else 0.0)
		var zoom_in: float = (1.0 if (Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) else 0.0) - (1.0 if (Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) else 0.0)
		var elev_in: float = (1.0 if Input.is_physical_key_pressed(KEY_E) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_Q) else 0.0)
		_showroom_angle += delta * (orbit_in * 1.45 if absf(orbit_in) > 0.01 else 0.14)
		_photo_dist = clampf(_photo_dist + zoom_in * delta * 4.5, 3.0, 12.0)
		_photo_height = clampf(_photo_height + elev_in * delta * 2.8, 0.50, 5.2)
		var p_center: Vector3 = player_car.global_position + Vector3(0.0, 0.82, 0.0)
		_photo_cam.global_position = p_center + Vector3(cos(_showroom_angle) * _photo_dist, _photo_height, sin(_showroom_angle) * _photo_dist)
		_photo_cam.look_at(p_center, Vector3.UP)
		return

	if _in_replay:
		_update_tv_replay(delta)
		return

	if _race_finished and _finish_cam and is_instance_valid(_finish_cam) and player_car:
		_showroom_angle += delta * 0.65
		var fc: Vector3 = player_car.global_position + Vector3(0.0, 0.9, 0.0)
		_finish_cam.global_position = fc + Vector3(cos(_showroom_angle) * 6.5, 2.2, sin(_showroom_angle) * 6.5)
		_finish_cam.look_at(fc, Vector3.UP)
		return

	if _game_mode == 6 and _split_layer and is_instance_valid(_split_layer) and not _race_finished:
		_update_split_screen(delta)

	if _in_grid_intro and _grid_intro_cam and is_instance_valid(_grid_intro_cam) and player_car:
		_grid_intro_t = clampf(_grid_intro_t + delta / 2.55, 0.0, 1.0)
		var e: float = _grid_intro_t * _grid_intro_t * (3.0 - 2.0 * _grid_intro_t)
		var fwd_c: Vector3 = -player_car.global_transform.basis.z
		var right_c: Vector3 = player_car.global_transform.basis.x
		var ang_s: float = lerpf(-0.92, PI, e)
		var rad_s: float = lerpf(4.9, 6.0, e)
		var h_s: float = lerpf(1.22, 2.15, e)
		var focus_p: Vector3 = player_car.global_position + Vector3(0.0, 0.85, 0.0)
		_grid_intro_cam.global_position = focus_p + (fwd_c * cos(ang_s) + right_c * sin(ang_s)) * rad_s + Vector3(0.0, h_s - 0.85, 0.0)
		_grid_intro_cam.look_at(focus_p, Vector3.UP)
		return

	if not _race_running or _race_finished or not player_car:
		return

	_race_time += delta
	# Tactical Speedbreaker Slow-Motion [Q] or Gamepad [LB] (disabled in 2P Split-Screen!)
	var q_down: bool = (_game_mode != 6) and (Input.is_physical_key_pressed(KEY_Q) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER))
	if q_down and _sb_charge > 4.0 and player_car.controls_enabled:
		if not _sb_active and _sb_charge >= 15.0:
			_sb_active = true
			if hud: hud.show_event_banner("SPEEDBREAKER ACTIVO  ·  CÁMARA LENTA [Q]", Color(0.28, 0.94, 1.0))
	else:
		_sb_active = false
	if _sb_active:
		_sb_charge = maxf(0.0, _sb_charge - (delta / maxf(Engine.time_scale, 0.2)) * 32.0)
		Engine.time_scale = lerpf(Engine.time_scale, 0.36, 0.25)
		if _sb_charge <= 1.0:
			_sb_active = false
	elif _cine_slowmo_timer > 0.0:
		# Apex Rivals Cinematic Micro-SlowMo on Takedown / Roadblock Smash / Big Jump!
		_cine_slowmo_timer = maxf(0.0, _cine_slowmo_timer - (delta / maxf(Engine.time_scale, 0.2)))
		Engine.time_scale = lerpf(Engine.time_scale, 0.55, 0.30)
	else:
		_sb_charge = minf(100.0, _sb_charge + delta * (14.0 if bool(player_car.is_drifting) else 7.5))
		Engine.time_scale = lerpf(Engine.time_scale, 1.0, 0.22)

	# Live Dynamic Time-of-Day Cycle (Weather 4: Golden Afternoon -> Sunset -> Blue-Hour Dusk!)
	if _weather_idx == 4:
		_update_dynamic_time_of_day(delta)

	# Storm Lightning Flash + Procedural Thunder Rumble in Weather 3 (Tormenta Urbana!)
	if _weather_idx == 3 and _sun:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(6.5, 13.5)
			_lightning_flash = 1.0
			if player_car and player_car._engine_synth and player_car._engine_synth.has_method("trigger_thunder"):
				player_car._engine_synth.trigger_thunder()
		if _lightning_flash > 0.0:
			_lightning_flash = maxf(0.0, _lightning_flash - delta * 4.5)
			var dbl_pulse: float = _lightning_flash if _lightning_flash > 0.55 else (_lightning_flash * 1.4 if _lightning_flash > 0.2 else _lightning_flash)
			_sun.light_energy = 0.72 + dbl_pulse * 4.6
			_sun.light_color = Color(0.62, 0.74, 0.92).lerp(Color(0.88, 0.95, 1.0), clampf(dbl_pulse, 0.0, 1.0))

	# Apex Rivals SpeedPoints Banking at Gas Station!
	_sp_bank_cd = maxf(0.0, _sp_bank_cd - delta)
	if _sp_at_risk > 0 and _sp_bank_cd <= 0.0 and float(player_car.track_dist) >= 16.0 and float(player_car.track_dist) <= 44.0:
		_sp_bank_cd = 14.0
		var b_sp: int = _bank_speedpoints()
		if b_sp > 0 and hud:
			hud.show_event_banner("ESCONDITE GASOLINERA  ·  SP ASEGURADOS: +$%d" % b_sp, Color(1.0, 0.84, 0.22))

	var lap_elapsed: float = _race_time - _current_lap_start

	# Record current lap trajectory for Ghost Car & 15s TV Replay (skip on Web to eliminate GC stutter when accelerating!)
	if not (OS.has_feature("web") or OS.has_feature("android")):
		_ghost_sample_accum += delta
		if _ghost_sample_accum >= 0.08:
			_ghost_sample_accum = 0.0
			_cur_lap_samples.append([lap_elapsed, player_car.global_position, player_car.global_transform.basis])
		_replay_accum += delta
		if _replay_accum >= 0.05:
			_replay_accum = 0.0
			_replay_buf.append([player_car.global_position, player_car.global_transform.basis, float(player_car.current_speed), bool(player_car.is_nitro_active)])
			if _replay_buf.size() > 300:
				_replay_buf.pop_front()

	# Official GP Sector Timing (S1 at 31%, S2 at 66%, S3 at Start/Finish Line)
	if track and float(track.track_length) > 10.0:
		var t_frac: float = float(player_car.track_dist) / float(track.track_length)
		if _cur_sector == 0 and t_frac >= 0.31 and t_frac < 0.62:
			_record_sector_split(0, maxf(0.1, _race_time - _sector_start_t))
			_cur_sector = 1
			_sector_start_t = _race_time
		elif _cur_sector == 1 and t_frac >= 0.66 and t_frac < 0.94:
			_record_sector_split(1, maxf(0.1, _race_time - _sector_start_t))
			_cur_sector = 2
			_sector_start_t = _race_time

	# Detect lap completion -> save Best Lap, Post-Race Split Telemetry & activate Ghost Car!
	var cur_lap: int = int(player_car.current_lap)
	if cur_lap > _last_recorded_lap:
		if _cur_sector == 2:
			_record_sector_split(2, maxf(0.1, _race_time - _sector_start_t))
		_cur_sector = 0
		_sector_start_t = _race_time
		var sm := get_node_or_null("/root/SoundManager")
		var was_best: bool = false
		if lap_elapsed < _best_lap_time and _cur_lap_samples.size() > 10:
			_best_lap_time = lap_elapsed
			_best_lap_samples = _cur_lap_samples.duplicate()
			_spawn_ghost_car()
			was_best = true
		var split_tag: String = "V%d: %02d:%04.1f (%d KM/H)%s" % [_last_recorded_lap, int(lap_elapsed / 60.0), fmod(lap_elapsed, 60.0), _cur_lap_top_kmh, " [MEJOR]" if was_best else ""]
		_lap_splits.append(split_tag)
		_cur_lap_top_kmh = 0
		_cur_lap_samples.clear()
		_current_lap_start = _race_time
		_last_recorded_lap = cur_lap

		if cur_lap <= total_laps:
			if sm and sm.has_method("play_ui_deploy"): sm.play_ui_deploy()
			if cur_lap == total_laps:
				hud.show_event_banner("ÚLTIMA VUELTA  ·  %d / %d" % [cur_lap, total_laps], Color(0.94, 0.22, 0.20))
			elif was_best:
				hud.show_event_banner("VUELTA RÁPIDA  ·  %02d:%04.1f" % [int(lap_elapsed / 60.0), fmod(lap_elapsed, 60.0)], Color(0.95, 0.97, 0.99))
			else:
				hud.show_event_banner("VUELTA %d / %d" % [cur_lap, total_laps], Color(0.88, 0.92, 0.96))

	# Update Best-Lap Ghost Car
	_update_ghost_replay(_race_time - _current_lap_start)

	# Track Top Speed & Live Race Rank (trigger Overtake Banner when climbing positions!)
	var cur_kmh: int = player_car.get_speed_kmh()
	if cur_kmh > _top_speed_kmh:
		_top_speed_kmh = cur_kmh
	if cur_kmh > _cur_lap_top_kmh:
		_cur_lap_top_kmh = cur_kmh
	if cur_kmh >= 360 and hud and hud.has_method("unlock_achievement"):
		hud.unlock_achievement("MACH360", "VELOCIDAD +360 KM/H")

	# Live Engineering Acceleration Benchmarks (0-100 / 0-200 / 0-300 KM/H from standstill!)
	if _t_0_100 <= 0.0 and cur_kmh >= 100:
		_t_0_100 = _race_time
		if hud and hud.has_method("update_accel_benchmarks"):
			hud.update_accel_benchmarks(_t_0_100, _t_0_200, _t_0_300)
			hud.show_event_banner("MARCA DE INGENIERÍA  ·  0–100 KM/H EN %.2fS" % _t_0_100, Color(0.28, 0.94, 1.0))
	if _t_0_200 <= 0.0 and cur_kmh >= 200:
		_t_0_200 = _race_time
		if hud and hud.has_method("update_accel_benchmarks"):
			hud.update_accel_benchmarks(_t_0_100, _t_0_200, _t_0_300)
			hud.show_event_banner("MARCA DE INGENIERÍA  ·  0–200 KM/H EN %.2fS" % _t_0_200, Color(0.24, 0.96, 0.56))
	if _t_0_300 <= 0.0 and cur_kmh >= 300:
		_t_0_300 = _race_time
		if hud and hud.has_method("update_accel_benchmarks"):
			hud.update_accel_benchmarks(_t_0_100, _t_0_200, _t_0_300)
			hud.show_event_banner("MARCA DE INGENIERÍA  ·  0–300 KM/H EN %.2fS" % _t_0_300, Color(1.0, 0.82, 0.20))

	# Smart GP Pro Corner Advisory (throttled to ~10 Hz to avoid per-frame spline queries above 115 km/h!)
	if hud and hud.has_method("update_turn_advisory"):
		var now_turn_ms: int = Time.get_ticks_msec()
		if now_turn_ms - int(get_meta("_turn_adv_ms", 0)) >= 100:
			set_meta("_turn_adv_ms", now_turn_ms)
			if _game_mode != 6 and cur_kmh > 115 and track and track.has_method("get_upcoming_turn_info"):
				var t_info: Dictionary = track.get_upcoming_turn_info(float(player_car.track_dist), 65.0)
				var sev: int = int(t_info.get("severity", 0))
				if sev >= 2:
					var c_col: Color = Color(1.0, 0.26, 0.22) if sev >= 3 else Color(1.0, 0.80, 0.18)
					hud.update_turn_advisory(true, str(t_info.get("label", "")), c_col)
				else:
					hud.update_turn_advisory(false, "", Color.WHITE)
			else:
				hud.update_turn_advisory(false, "", Color.WHITE)

	# Tactical AI Rival Personality Radio Callouts + High-Speed Doppler Whoosh on close overtakes!
	_whoosh_cd = maxf(0.0, _whoosh_cd - delta)
	_ai_radio_cd = maxf(0.0, _ai_radio_cd - delta)
	if _race_time > 4.0 and _game_mode != 6:
		for ai in rivals:
			if not is_instance_valid(ai) or not ai.visible:
				continue
			var d_ai: float = ai.global_position.distance_to(player_car.global_position)
			if d_ai < 9.5 and cur_kmh >= 180 and _whoosh_cd <= 0.0:
				_whoosh_cd = 1.25
				if player_car._engine_synth and player_car._engine_synth.has_method("trigger_whoosh"):
					player_car._engine_synth.trigger_whoosh(clampf(float(cur_kmh) / 320.0, 0.55, 1.0))
			if _ai_radio_cd <= 0.0 and _race_time > 8.0 and d_ai < 20.0:
				var p_tag: String = ai.get_personality_tag() if ai.has_method("get_personality_tag") else "RIVAL"
				var msg_r: String = "RADIO INGENIERO  ·  %s (%s) A MENOS DE 20M · DEFIENDE TRAZADA" % [str(ai.racer_name), p_tag]
				hud.show_event_banner(msg_r, Color(0.96, 0.80, 0.24))
				_ai_radio_cd = 16.0
				break

	# Smart Race Engineer Radio Tactical Callouts (Pit-Stop / Chassis Advisory!)
	_radio_cooldown = maxf(0.0, _radio_cooldown - delta)
	if _radio_cooldown <= 0.0 and float(player_car.chassis_hp) < 50.0:
		_radio_cooldown = 18.0
		hud.show_event_banner("RADIO INGENIERO · CHASIS AL %d%% · PASA POR LA GASOLINERA EN META" % int(player_car.chassis_hp), Color(0.96, 0.78, 0.20))

	var rank: int = 1
	var p_prog: float = float(player_car.total_progress)
	var ahead_gap: float = 99999.0
	var behind_gap: float = 99999.0
	var active_rivals: Array = []
	for ai in rivals:
		if not ai.visible:
			continue
		active_rivals.append(ai)
		var ai_prog: float = float(ai.total_progress)
		if ai_prog > p_prog:
			rank += 1
			ahead_gap = minf(ahead_gap, ai_prog - p_prog)
		else:
			behind_gap = minf(behind_gap, p_prog - ai_prog)
	if _online_mgr and _online_mgr.is_online:
		for r_node in _online_mgr.get_remote_car_nodes():
			active_rivals.append(r_node)
		for rp in _online_mgr.get_remote_progress_list():
			if rp > p_prog:
				rank += 1
	var gap_txt: String = ("VENTAJA +%dm" % int(behind_gap)) if (rank == 1 and behind_gap < 9000.0) else (("RIVAL -%dm" % int(ahead_gap)) if ahead_gap < 9000.0 else "")
	if _game_mode == 2:
		var live_drift_cash: int = int(player_car.drift_points) * 5
		if live_drift_cash >= 4000:
			gap_txt = "ORO DRIFT COMPLETADO ($%d)" % live_drift_cash
			if not _drift_gold_awarded:
				_drift_gold_awarded = true
				if hud:
					if hud.has_method("add_bank_cash"): hud.add_bank_cash(1500)
					hud.show_event_banner("MEDALLA ORO DRIFT ALCANZADA  ·  +$1,500 BONO", Color(1.0, 0.86, 0.20))
					if hud.has_method("unlock_achievement"): hud.unlock_achievement("DRIFTGOLD", "REY DEL DRIFT (ORO)")
		elif live_drift_cash >= 2800:
			gap_txt = "PLATA OK · META ORO: $%d / $4,000" % live_drift_cash
		elif live_drift_cash >= 1500:
			gap_txt = "BRONCE OK · META PLATA: $%d / $2,800" % live_drift_cash
		else:
			gap_txt = "META DRIFT BRONCE: $%d / $1,500" % live_drift_cash
	elif _game_mode == 7:
		if _challenge_idx == 0:
			_challenge_timer = maxf(0.0, _challenge_timer - delta)
			gap_txt = "RETO RADAR 340 KM/H · %dS" % int(ceil(_challenge_timer))
			if cur_kmh >= 340:
				_challenge_done = true; _challenge_won = true
			elif _challenge_timer <= 0.0:
				_challenge_done = true; _challenge_won = false
		elif _challenge_idx == 1:
			_challenge_timer = maxf(0.0, _challenge_timer - delta)
			var c_drift: int = int(player_car.drift_points) * 5
			gap_txt = "RETO DRIFT $%d / $1,500 · %dS" % [c_drift, int(ceil(_challenge_timer))]
			if c_drift >= 1500:
				_challenge_done = true; _challenge_won = true
			elif _challenge_timer <= 0.0:
				_challenge_done = true; _challenge_won = false
		else:
			gap_txt = "VUELTA LIMPIA GP · CHOQUES: %d (META: 0)" % int(player_car.wall_hit_count)
			if cur_lap > total_laps:
				_challenge_done = true
				_challenge_won = (int(player_car.wall_hit_count) == 0)

	if _combo_timer > 0.0:
		_combo_timer = maxf(0.0, _combo_timer - delta)
		if _combo_timer <= 0.0:
			_combo_mult = 1

	if rank < _prev_rank and _race_time > 3.5:
		var ov_bonus: int = _award_combo_cash(300)
		var sm2 := get_node_or_null("/root/SoundManager")
		if sm2 and sm2.has_method("play_ui_select"): sm2.play_ui_select()
		hud.show_event_banner("ADELANTAMIENTO  ·  POS %d  ·  +$%d  ·  x%d" % [rank, ov_bonus, _combo_mult], Color(0.96, 0.97, 0.99))
	_prev_rank = rank

	hud.set_wrong_way(bool(player_car.is_wrong_way))

	# Throttle 15+ HUD string/layout/canvas redraw updates (20 Hz Web / 30 Hz Desktop — cuts UI CPU in half!)
	var now_hud_ms: int = Time.get_ticks_msec()
	var hud_interval_ms: int = 50 if (OS.has_feature("web") or OS.has_feature("android")) else 33
	if now_hud_ms - int(get_meta("_web_hud_ms", 0)) < hud_interval_ms:
		return
	set_meta("_web_hud_ms", now_hud_ms)

	hud.update_telemetry(
		rank,
		active_rivals.size() + 1,
		cur_lap,
		total_laps,
		_race_time,
		_best_lap_time,
		cur_kmh,
		player_car.get_gear(),
		float(player_car.nitro),
		bool(player_car.is_drifting),
		bool(player_car.is_nitro_active),
		bool(player_car.is_slipstreaming),
		int(player_car.drift_points),
		int(player_car.current_drift_chain),
		player_car.global_position,
		player_car.rotation.y,
		float(player_car.throttle_input),
		float(player_car.brake_input),
		float(player_car.steer_input),
		active_rivals,
		_combo_mult,
		gap_txt
	)

	if hud and hud.has_method("update_minimap_specials"):
		var pol_vis: bool = (police_car != null and is_instance_valid(police_car) and bool(police_car.active) and bool(police_car.in_pursuit))
		var pol_p: Vector3 = police_car.global_position if pol_vis else Vector3.ZERO
		var gh_vis: bool = (_ghost_node != null and is_instance_valid(_ghost_node))
		var gh_p: Vector3 = _ghost_node.global_position if gh_vis else Vector3.ZERO
		hud.update_minimap_specials(pol_vis, pol_p, gh_vis, gh_p)

	if hud and hud.has_method("update_micro_bars"):
		hud.update_micro_bars(_sb_charge, float(player_car.chassis_hp))
	_push_web_hud_event("RACE", mini(cur_lap, total_laps), total_laps, rank, 4)
	if hud and hud.has_method("update_pursuit_bar"):
		var chase_on: bool = (police_car != null and bool(police_car.in_pursuit))
		var p_heat: int = int(police_car.heat_level) if chase_on else 0
		var p_dist_m: float = police_car.global_position.distance_to(player_car.global_position) if chase_on else 0.0
		hud.update_pursuit_bar(chase_on, p_heat, p_dist_m, float(player_car.shockwave_cooldown))
	if hud and hud.has_method("update_pursuit_tech"):
		hud.update_pursuit_tech(float(player_car.shockwave_cooldown), float(player_car.esf_cooldown), bool(player_car.esf_active), _sp_at_risk, _sp_mult)
	if hud and hud.has_method("update_fia_telemetry"):
		var cur_heat: int = int(police_car.heat_level) if (police_car and "heat_level" in police_car) else 0
		var slip_deg: float = absf(rad_to_deg(float(player_car._drift_slip_visual))) * 2.2
		hud.update_fia_telemetry(float(cur_kmh), float(player_car.live_g_lat), float(player_car.live_g_lon), slip_deg, bool(player_car.is_braking), _sb_charge, cur_heat, delta)

	# GP Live Timing Tower when holding [TAB]
	var tab_down: bool = Input.is_physical_key_pressed(KEY_TAB)
	if hud and hud.has_method("update_timing_tower"):
		if tab_down:
			var board: Array = [[p_prog, str(hud.driver_name) + " (TÚ)"]]
			for ai in active_rivals:
				if "total_progress" in ai and "racer_name" in ai:
					board.append([float(ai.total_progress), str(ai.racer_name)])
			board.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
			var lines: Array[String] = ["CLASIFICACIÓN EN VIVO  [TAB]"]
			var lead_p: float = float(board[0][0]) if not board.is_empty() else 0.0
			for bi in range(board.size()):
				var diff_m: int = int(lead_p - float(board[bi][0]))
				var gap_s: String = "LÍDER" if bi == 0 else ("-%dm" % diff_m)
				lines.append("%d°  %-16s  %s" % [bi + 1, str(board[bi][1]).left(16), gap_s])
			hud.update_timing_tower(true, "\n".join(lines))
		else:
			hud.update_timing_tower(false, "")

	# Smart Auto-FPS Safeguard for any University PC (steps down smoothly if <42 FPS for 3s)
	var web_auto_active: bool = OS.has_feature("web") and _web_auto_enabled
	if not web_auto_active and not _auto_downgraded and _gfx_quality != 3 and _race_time > 4.0:
		if Engine.get_frames_per_second() < 42:
			_low_fps_accum += delta
			if _low_fps_accum >= 3.0:
				_low_fps_accum = 0.0
				var next_q: int = 3 if (OS.has_feature("web") or _gfx_quality == 2) else 2
				if next_q == 3:
					_auto_downgraded = true
				_apply_graphics_quality(next_q)
				if hud: hud.show_event_banner("AUTO-OPTIMIZACIÓN ACTIVADA · MODO FLUIDO [F2]", Color(0.32, 0.92, 1.0))
		else:
			_low_fps_accum = maxf(0.0, _low_fps_accum - delta)

	var p2_won_split: bool = (_game_mode == 6 and player2_car != null and is_instance_valid(player2_car) and int(player2_car.current_lap) > total_laps)
	if cur_lap > total_laps or p2_won_split or _challenge_done:
		_race_finished = true
		Engine.time_scale = 1.0
		if hud and hud.has_method("update_turn_advisory"):
			hud.update_turn_advisory(false, "", Color.WHITE)
		# Automatic Victory Lap Cruise while Orbital Finish Camera films under fireworks!
		player_car.controls_enabled = true
		player_car.autopilot_enabled = true
		player_car.current_speed = minf(player_car.current_speed, 38.0)
		if player2_car and is_instance_valid(player2_car):
			player2_car.controls_enabled = false
		var p1_won_split: bool = (_game_mode == 6 and cur_lap > total_laps)
		if _game_mode == 6:
			rank = 1 if p1_won_split else 2
			_cleanup_split_screen()
		if track and track.has_method("trigger_victory_fireworks"):
			track.trigger_victory_fireworks(player_car.global_position)
		# Epic Orbital Finish Camera circling the supercar under fireworks!
		_finish_cam = Camera3D.new()
		_finish_cam.fov = 50.0
		_finish_cam.far = 420.0 if OS.has_feature("web") else 1200.0
		add_child(_finish_cam)
		_finish_cam.current = true
		var sm_fin := get_node_or_null("/root/SoundManager")
		if sm_fin and sm_fin.has_method("play_ui_deploy"): sm_fin.play_ui_deploy()
		if rank == 1 and hud and hud.has_method("unlock_achievement"):
			hud.unlock_achievement("WINNER", "CAMPEÓN DE OLIMPIADA")
			if _weather_idx == 3:
				hud.unlock_achievement("RAINWIN", "VICTORIA BAJO LA LLUVIA")
		var boss_prize: int = 3000 if (_game_mode == 4 and rank == 1) else (1500 if rank == 1 else (900 if rank == 2 else 500))
		var finish_cash: int = int(player_car.drift_points) * 5 + boss_prize + _sp_at_risk
		_sp_at_risk = 0
		_sp_mult = 1
		var cup_txt: String = ""
		var has_next_cup: bool = false
		if _game_mode == 6:
			cup_txt = "DUELO 2P PANTALLA DIVIDIDA  ·  %s" % ("VICTORIA JUGADOR 1 (WASD)" if p1_won_split else "VICTORIA JUGADOR 2 (FLECHAS)")
		elif _game_mode == 7:
			var ch_titles: Array[String] = ["RADAR 340 KM/H", "DRIFT PRO 45S", "VUELTA LIMPIA GP"]
			if _challenge_won:
				var c_bonus: int = 2000 if _challenge_idx == 2 else 1800
				finish_cash += c_bonus
				rank = 1
				cup_txt = "RETO JURADO SUPERADO (%s)  ·  +$%d BONO OFICIAL" % [ch_titles[_challenge_idx % 3], c_bonus]
			else:
				rank = 2
				cup_txt = "RETO JURADO NO COMPLETADO (%s)  ·  INTÉNTALO DE NUEVO" % ch_titles[_challenge_idx % 3]
		elif _game_mode == 2:
			var dc: int = int(player_car.drift_points) * 5
			if dc >= 4000:
				cup_txt = "DESAFÍO DRIFT  ·  MEDALLA ORO ($%d / $4,000)  ·  BONO COMPLETO" % dc
			elif dc >= 2800:
				cup_txt = "DESAFÍO DRIFT  ·  MEDALLA PLATA ($%d / $2,800)  ·  +$800" % dc
				finish_cash += 800
			elif dc >= 1500:
				cup_txt = "DESAFÍO DRIFT  ·  MEDALLA BRONCE ($%d / $1,500)  ·  +$400" % dc
				finish_cash += 400
			else:
				cup_txt = "DESAFÍO DRIFT  ·  META NO ALCANZADA ($%d / $1,500 BRONCE)" % dc
		elif _game_mode == 5:
			var f1_pts: int = 25 if rank == 1 else (18 if rank == 2 else (15 if rank == 3 else 12))
			_cup_points += f1_pts
			has_next_cup = (_cup_round < 2)
			if has_next_cup:
				cup_txt = "COPA OLIMPIADA RONDA %d/3  ·  +%d PTS  ·  TOTAL: %d PTS" % [_cup_round + 1, f1_pts, _cup_points]
			else:
				cup_txt = "FIN COPA OLIMPIADA 2026  ·  PUNTOS FINALES: %d PTS (+$2,500)" % _cup_points
				finish_cash += 2500
		if hud and hud.has_method("add_bank_cash"):
			hud.add_bank_cash(finish_cash)
		var tele_str: String = ("TELEMETRÍA DE VUELTAS:  " + "  |  ".join(_lap_splits)) if not _lap_splits.is_empty() else ""
		_push_web_hud_event("FINISH", total_laps, total_laps, rank, 4)
		hud.show_finish(rank, _race_time, _best_lap_time, _top_speed_kmh, int(player_car.drift_points) * 5, float(player_car.chassis_hp), cup_txt, has_next_cup, tele_str)
