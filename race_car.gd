extends CharacterBody3D
class_name RaceCar
## High-Craft Sculpted Clearcoat Supercar with:
##   - 3 Selectable Supercar Classes (APEX GT-R, VALKYRIE V12, DRIFT-X PRO)
##   - 3D Elevation Slope Tracking + Bulletproof Spline Track Containment
##   - Persistent Asphalt Tire Skid Marks (drifting & hard braking)
##   - Slipstream / Drafting (Rebufo) behind AI rivals
##   - Gear-Shift Exhaust Backfire Pops & Flames
##   - Live ReflectionProbe for real-time environment reflections on clearcoat paint
##   - Smooth World-Space Spring Chase / Hood / Bumper Camera [C]

const EngineSynthScript = preload("res://engine_audio.gd")
const RealCarMaker = preload("res://real_car_factory.gd")
const SkidmarkTrailScript = preload("res://scripts/skidmark_trail.gd")
const REAL_CAR_GLB_PATH: String = "res://assets_pro/supercar_real.glb"

@export var max_speed: float = 92.0
@export var nitro_max_speed: float = 122.0
@export var acceleration: float = 22.0
@export var brake_force: float = 38.0
@export var turn_speed: float = 1.24
@export var engine_stream: AudioStream = null
@export var skid_stream: AudioStream = null
@export var nitro_stream: AudioStream = null
@export var nitro_start_stream: AudioStream = null

var _base_max_speed: float = 92.0
var _base_nitro_max: float = 122.0
var _base_accel: float = 22.0
var _base_turn_speed: float = 1.24
var _brake_phys: float = 0.0
var steer_sensitivity: float = 1.0
var stability_assist: bool = true
var _impact_shake: float = 0.0
var _impact_audio_cd: float = 0.0

signal shortcut_entered(sc_name: String)
signal boost_pad_hit(pad_name: String)
signal rewind_used()
signal jump_landed(meters: int, bonus_cash: int)
signal chassis_repaired()
signal shockwave_fired()
signal esf_activated()
signal esf_takedown(target_name: String)
signal vehicle_wrecked()

var car_style: int = 0
var in_shortcut: bool = false
var wet_road: bool = false
var chassis_hp: float = 100.0
var _air_height: float = 0.0
var _air_vel_y: float = 0.0
var _air_time: float = 0.0
var _jump_cooldown: float = 0.0
var _repair_cooldown: float = 0.0
var is_rewinding: bool = false
var _rewind_buf: Array = []
var _rewind_accum: float = 0.0
var _rewind_emitted: bool = false
var _shortcut_cooldown: float = 0.0
var _boost_cooldown: float = 0.0
var _prev_spd_for_g: float = 0.0
var live_g_lon: float = 0.0
var live_g_lat: float = 0.0
var _paint_col_saved: Color = Color(0.58, 0.62, 0.68)
var _caliper_col_saved: Color = Color(0.84, 0.10, 0.10)
var _headlights_saved: bool = true
var _paint_finish_mode: int = 0 # 0=Clearcoat, 1=Chrome, 2=Chameleon, 3=Matte Carbon
var _gt3_wing_enabled: bool = false
var _gt3_wing_node: Node3D = null
var _carbon_tex: ImageTexture = null
var _refl_probe: ReflectionProbe = null
var _refl_timer: float = 0.0
var _brake_glow_mat: StandardMaterial3D = null
var _brake_heat: float = 0.0
var _rev_mat: StandardMaterial3D = null
var _susp_y: float = 0.0
var _susp_vel: float = 0.0
var _esf_shell: MeshInstance3D = null
var _esf_light: OmniLight3D = null
var esf_active: bool = false
var esf_timer: float = 0.0
var esf_cooldown: float = 0.0
var _x_prev: bool = false
var _vortex_l: Array[Vector3] = []
var _vortex_r: Array[Vector3] = []

var controls_enabled: bool = false
var can_drive: bool = true
var control_scheme: int = 0 # 0=All (WASD+Arrows+Pad), 1=P1 Split (WASD+Space+LShift/Enter), 2=P2 Split (Arrows+RShift+RCtrl/Numpad0)
var throttle_input: float = 0.0
var brake_input: float = 0.0
var steer_input: float = 0.0
var current_speed: float = 0.0
var nitro: float = 100.0
var nitro_amount: float = 100.0
var is_drifting: bool = false
var is_nitro_active: bool = false
var is_braking: bool = false
var is_slipstreaming: bool = false
var is_wrong_way: bool = false
var drift_points: int = 0
var current_drift_chain: float = 0.0
var steer_visual: float = 0.0
var cam_mode: int = 0
var wall_hit_count: int = 0
var setup_gears: float = 0.5 # 0=Aceleración Corta, 1=Velocidad Punta
var setup_susp: float = 0.5  # 0=Drift Suave, 1=Circuito Rígido
var setup_aero: float = 0.5  # 0=Baja Carga Recta, 1=Máx Downforce Curva
var _lvl_eng_s: int = 0
var _lvl_nit_s: int = 0
var _lvl_grp_s: int = 0

# Race progress tracking
var current_lap: int = 1
var track_dist: float = 0.0
var total_progress: float = 0.0
var _prev_track_dist: float = 0.0
var _passed_halfway: bool = false
var track_ref: Node3D = null

var _car_root: Node3D = null
var _paint_mat: Material = null
var _caliper_mat: StandardMaterial3D = null
var _taillight_mat: StandardMaterial3D = null
var _wheels: Array[Node3D] = []
var _front_pivots: Array[Node3D] = []
var _wheel_blur_mat: StandardMaterial3D = null
var _wheel_spin_sign: float = -1.0
var _flame_l: Node3D = null
var _flame_r: Node3D = null
var _nitro_light: OmniLight3D = null
var _brake_light: OmniLight3D = null
var _underglow_light: OmniLight3D = null
var _plate_lbl: Label3D = null
var _plate_text_saved: String = "APEX-01"
var _driver_head: Node3D = null
var _driver_wheel: Node3D = null
var autopilot_enabled: bool = false
var manual_transmission: bool = false
var manual_gear: int = 1
var _e_prev: bool = false
var _z_prev: bool = false
var _joy_y_prev: bool = false
var _drift_smoke: GPUParticles3D = null
var _drift_smoke_rl: GPUParticles3D = null
var _drift_smoke_rr: GPUParticles3D = null
var _nitro_flame_gpu: GPUParticles3D = null
var _nitro_omni: OmniLight3D = null
var _skid_ray_rl: RayCast3D = null
var _skid_ray_rr: RayCast3D = null
var _skid_trail_rl: MeshInstance3D = null
var _skid_trail_rr: MeshInstance3D = null
var _audio_engine_3d: AudioStreamPlayer3D = null
var _audio_skid_3d: AudioStreamPlayer3D = null
var _audio_nitro_3d: AudioStreamPlayer3D = null
var _audio_nitro_start_3d: AudioStreamPlayer3D = null
var _prev_nitro_3d: bool = false
var _drift_sparks: GPUParticles3D = null
var _damage_smoke: GPUParticles3D = null
var _damage_fire: GPUParticles3D = null
var _wreck_timer: float = 0.0
var _wet_spray: GPUParticles3D = null
var _shockwave_ring: MeshInstance3D = null
var _shockwave_mat: StandardMaterial3D = null
var _shockwave_anim: float = 0.0
var shockwave_cooldown: float = 0.0
var _f_prev: bool = false
var _headlights: Array[SpotLight3D] = []
var _engine_synth: AudioStreamPlayer = null
var camera: Camera3D = null

var _c_prev: bool = false
var _r_prev: bool = false
var _prev_gear: int = 1
var _prev_throttle_on: bool = false
var _bov_cooldown: float = 0.0
var _phys_tick: int = 0
var _rivals_cache: Array[Node] = []
var _last_closest_dist: float = 0.0
var _showroom_rev_timer: float = 0.0
var _backfire_timer: float = 0.0
var _shift_kick: float = 0.0
var _drift_slip_visual: float = 0.0
var _steer_phys: float = 0.0
var _throttle_phys: float = 0.0
var _cam_yaw_smooth: float = 0.0
var _wall_spark_timer: float = 0.0
var _wall_hit_cd: float = 0.0
var _cam_world_pos: Vector3 = Vector3.ZERO
var _cam_initialized: bool = false
var _prewarm_frames: int = 4
var _tunnel_reverb: AudioEffectReverb = null
var _jump_slowmo_t: float = 0.0
var _scrape_sparks: CPUParticles3D = null
var _underglow_mi: MeshInstance3D = null
var _biome_smoke_tinted: bool = false

# Persistent Asphalt Tire Skid Marks (World-space ring buffer)
var _skid_mi: MeshInstance3D = null
var _skid_mesh: ImmediateMesh = null
var _skid_quads: Array = []
var _skid_active: bool = false
var _skid_prev_l: Vector3 = Vector3.ZERO
var _skid_prev_r: Vector3 = Vector3.ZERO
const MAX_SKID_QUADS: int = 240

# Apex Velocity Glowing Red Taillight Motion Trails + Lightweight Rain Streaks
var _trail_mi: MeshInstance3D = null
var _trail_mesh: ImmediateMesh = null
var _trail_pts_l: Array[Vector3] = []
var _trail_pts_r: Array[Vector3] = []
var _rain_particles: GPUParticles3D = null
const MAX_TRAIL_PTS: int = 18

func _ready() -> void:
	add_to_group("player_car")
	_apply_game_config_profile()
	_build_collider()
	_build_supercar_mesh(_paint_col_saved, car_style)
	_build_camera()
	_build_reflection_probe()
	_build_skid_marks()
	_build_per_wheel_skidmarks()
	_build_taillight_trails_and_rain()
	_build_3d_audio_players()
	_setup_tunnel_reverb_and_sparks()
	_engine_synth = EngineSynthScript.new()
	add_child(_engine_synth)

func _apply_game_config_profile() -> void:
	var gc := get_node_or_null("/root/GameConfig")
	if not gc:
		return
	var saved_col: Variant = gc.get("selected_car_color")
	if saved_col is Color:
		_paint_col_saved = saved_col as Color
	if gc.has_method("get_selected_car"):
		var cdict: Dictionary = gc.call("get_selected_car") as Dictionary
		if not cdict.is_empty():
			car_style = int(cdict.get("car_style", car_style)) % 10
			_base_max_speed = float(cdict.get("max_speed", _base_max_speed))
			_base_accel = float(cdict.get("acceleration", _base_accel))
			_base_nitro_max = _base_max_speed + float(cdict.get("nitro_power", 30.0))
			max_speed = _base_max_speed
			acceleration = _base_accel
			nitro_max_speed = _base_nitro_max

func _build_per_wheel_skidmarks() -> void:
	_skid_ray_rl = RayCast3D.new()
	_skid_ray_rl.name = "SkidRayRL"
	_skid_ray_rl.position = Vector3(-0.96, 0.45, 1.38)
	_skid_ray_rl.target_position = Vector3(0.0, -0.95, 0.0)
	_skid_ray_rl.enabled = true
	add_child(_skid_ray_rl)

	_skid_ray_rr = RayCast3D.new()
	_skid_ray_rr.name = "SkidRayRR"
	_skid_ray_rr.position = Vector3(0.96, 0.45, 1.38)
	_skid_ray_rr.target_position = Vector3(0.0, -0.95, 0.0)
	_skid_ray_rr.enabled = true
	add_child(_skid_ray_rr)

	_skid_trail_rl = SkidmarkTrailScript.new()
	_skid_trail_rl.name = "SkidmarkTrailRL"
	_skid_trail_rl.tire_width = 0.34
	add_child(_skid_trail_rl)

	_skid_trail_rr = SkidmarkTrailScript.new()
	_skid_trail_rr.name = "SkidmarkTrailRR"
	_skid_trail_rr.tire_width = 0.34
	add_child(_skid_trail_rr)

func _make_loop_noise_wav(freq_hz: float, noise_mix: float) -> AudioStreamWAV:
	var rate: int = 16000
	var count: int = 8000
	var data := PackedByteArray()
	data.resize(count * 2)
	var ph: float = 0.0
	for i in range(count):
		ph += TAU * freq_hz / float(rate)
		var tone: float = sin(ph) * 0.5 + sin(ph * 2.0) * 0.25
		var n: float = randf_range(-1.0, 1.0)
		var s: float = clampf(lerpf(tone, n, noise_mix) * 0.45, -0.95, 0.95)
		var si: int = int(s * 32767.0)
		data[i * 2] = si & 0xFF
		data[i * 2 + 1] = (si >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav

func _build_3d_audio_players() -> void:
	_audio_engine_3d = AudioStreamPlayer3D.new()
	_audio_engine_3d.name = "EngineAudio"
	_audio_engine_3d.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	_audio_engine_3d.unit_size = 18.0
	_audio_engine_3d.max_distance = 120.0
	_audio_engine_3d.volume_db = -60.0
	if engine_stream == null and ResourceLoader.exists("res://audio/car_engine_real.ogg"):
		engine_stream = load("res://audio/car_engine_real.ogg")
	if engine_stream != null:
		_audio_engine_3d.stream = engine_stream
	add_child(_audio_engine_3d)
	# Pre-calentar decodificador OGG en silencio para evitar tirón al encender el motor!
	if _audio_engine_3d.stream != null:
		_audio_engine_3d.play()

	_audio_skid_3d = AudioStreamPlayer3D.new()
	_audio_skid_3d.name = "SkidAudio"
	_audio_skid_3d.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	_audio_skid_3d.unit_size = 14.0
	_audio_skid_3d.max_distance = 90.0
	_audio_skid_3d.volume_db = -40.0
	if skid_stream == null:
		if ResourceLoader.exists("res://audio/tire_skid.wav"):
			skid_stream = load("res://audio/tire_skid.wav") as AudioStream
			if skid_stream is AudioStreamWAV:
				(skid_stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		else:
			skid_stream = _make_loop_noise_wav(1120.0, 0.55)
	if skid_stream != null:
		_audio_skid_3d.stream = skid_stream
	add_child(_audio_skid_3d)

	_audio_nitro_3d = AudioStreamPlayer3D.new()
	_audio_nitro_3d.name = "NitroAudio"
	_audio_nitro_3d.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	_audio_nitro_3d.unit_size = 16.0
	_audio_nitro_3d.max_distance = 100.0
	_audio_nitro_3d.volume_db = -40.0
	if nitro_stream == null:
		if ResourceLoader.exists("res://audio/nitro_boost.wav"):
			nitro_stream = load("res://audio/nitro_boost.wav") as AudioStream
			if nitro_stream is AudioStreamWAV:
				(nitro_stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		else:
			nitro_stream = _make_loop_noise_wav(260.0, 0.78)
	if nitro_stream != null:
		_audio_nitro_3d.stream = nitro_stream
	add_child(_audio_nitro_3d)

	_audio_nitro_start_3d = AudioStreamPlayer3D.new()
	_audio_nitro_start_3d.name = "NitroStartAudio"
	_audio_nitro_start_3d.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	_audio_nitro_start_3d.volume_db = -6.0
	if nitro_start_stream == null and ResourceLoader.exists("res://audio/nitro_ignite.wav"):
		nitro_start_stream = load("res://audio/nitro_ignite.wav") as AudioStream
	if nitro_start_stream != null:
		_audio_nitro_start_3d.stream = nitro_start_stream
	add_child(_audio_nitro_start_3d)

func _build_collider() -> void:
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.08, 1.05, 4.55)
	col.shape = sh
	col.position = Vector3(0.0, 0.62, 0.0)
	add_child(col)

func _build_reflection_probe() -> void:
	# Bake once instead of every frame (UPDATE_ALWAYS rendered 6 extra scenes/frame & tanked FPS!)
	# On WebGL2 skip it entirely: 6 extra scene renders + per-pixel probe blending is too costly in browsers.
	if OS.has_feature("web"):
		return
	var rp := ReflectionProbe.new()
	rp.name = "CarReflectionProbe"
	rp.size = Vector3(24.0, 14.0, 24.0)
	rp.position = Vector3(0.0, 1.5, 0.0)
	rp.update_mode = ReflectionProbe.UPDATE_ONCE
	rp.intensity = 0.70
	rp.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	add_child(rp)

func _build_skid_marks() -> void:
	_skid_mi = MeshInstance3D.new()
	_skid_mi.name = "TireSkidMarks"
	_skid_mi.top_level = true
	_skid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skid_mesh = ImmediateMesh.new()
	_skid_mi.mesh = _skid_mesh
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.04, 0.04, 0.045, 0.68)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_skid_mi.material_override = smat
	add_child(_skid_mi)

func _build_taillight_trails_and_rain() -> void:
	# 1. Iconic Apex Velocity Glowing Red Taillight Motion Trails (1 single draw call!)
	_trail_mi = MeshInstance3D.new()
	_trail_mi.name = "TaillightTrails"
	_trail_mi.top_level = true
	_trail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_mesh = ImmediateMesh.new()
	_trail_mi.mesh = _trail_mesh
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tmat.vertex_color_use_as_albedo = true
	_trail_mi.material_override = tmat
	add_child(_trail_mi)

	# 2. Lightweight Cinematic Rain Streaks (skipped on WebGL2 to avoid Transform Feedback stalls)
	if OS.has_feature("web"):
		return
	_rain_particles = GPUParticles3D.new()
	_rain_particles.name = "CinematicRain"
	_rain_particles.emitting = false
	_rain_particles.amount = 140
	_rain_particles.lifetime = 0.75
	_rain_particles.position = Vector3(0.0, 9.5, -10.0)
	_rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rpm := ParticleProcessMaterial.new()
	rpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rpm.emission_box_extents = Vector3(16.0, 2.0, 18.0)
	rpm.direction = Vector3(0.08, -1.0, 0.25)
	rpm.spread = 4.0
	rpm.initial_velocity_min = 24.0
	rpm.initial_velocity_max = 32.0
	rpm.gravity = Vector3(0, -8.0, 0)
	rpm.color = Color(0.74, 0.84, 0.96, 0.28)
	_rain_particles.process_material = rpm
	var rqm := QuadMesh.new()
	rqm.size = Vector2(0.025, 0.78)
	var rqmat := StandardMaterial3D.new()
	rqmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rqmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rqmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rqmat.vertex_color_use_as_albedo = true
	rqm.material = rqmat
	_rain_particles.draw_pass_1 = rqm
	add_child(_rain_particles)

func set_car_style(style_idx: int) -> void:
	car_style = style_idx % 10
	if car_style == 0:
		# 0. APEX GT3 (Equilibrado y preciso — ~331 km/h normal, ~439 km/h Nitro)
		_base_max_speed = 92.0; _base_nitro_max = 122.0; _base_accel = 22.0; _base_turn_speed = 1.22
	elif car_style == 1:
		# 1. VALKYRIE V12 (Hypercar estable a alta velocidad)
		_base_max_speed = 100.0; _base_nitro_max = 128.0; _base_accel = 23.8; _base_turn_speed = 1.15
	elif car_style == 2:
		# 2. STRADALE 458 RS (Agilidad progresiva y derrape controlable)
		_base_max_speed = 88.0; _base_nitro_max = 118.0; _base_accel = 25.0; _base_turn_speed = 1.32
	elif car_style == 3:
		# 3. TITAN 4x4 RALLY (Todoterreno Rally — tracción brutal en Todo Tierra!)
		_base_max_speed = 90.0; _base_nitro_max = 120.0; _base_accel = 26.2; _base_turn_speed = 1.36
	elif car_style == 4:
		# 4. APEX F1 FORMULA (Monoplaza GP — velocidad y paso por curva extremos!)
		_base_max_speed = 106.0; _base_nitro_max = 134.0; _base_accel = 27.5; _base_turn_speed = 1.38
	elif car_style == 5:
		# 5. VENOM HYPER-X (Prototipo Le Mans LMP1 — aerodinámica y punta extrema!)
		_base_max_speed = 105.0; _base_nitro_max = 135.0; _base_accel = 26.0; _base_turn_speed = 1.30
	elif car_style == 6:
		# 6. MUSTANG GT-R MUSCLE (V8 Supercargado — torque brutal en salida!)
		_base_max_speed = 96.0; _base_nitro_max = 126.0; _base_accel = 27.0; _base_turn_speed = 1.20
	elif car_style == 7:
		# 7. CYBER BLADE EV (Hyper-EV Eléctrico — aceleración instantánea!)
		_base_max_speed = 102.0; _base_nitro_max = 132.0; _base_accel = 29.0; _base_turn_speed = 1.28
	elif car_style == 8:
		# 8. DRIFT KING JDM (Widebody Tuner — rey absoluto del derrape!)
		_base_max_speed = 91.0; _base_nitro_max = 123.0; _base_accel = 25.8; _base_turn_speed = 1.42
	else:
		# 9. PHANTOM BUGATTI W16 (Megacar Quad-Turbo — velocidad máxima absoluta!)
		_base_max_speed = 110.0; _base_nitro_max = 140.0; _base_accel = 28.0; _base_turn_speed = 1.26
	max_speed = _base_max_speed
	nitro_max_speed = _base_nitro_max
	acceleration = _base_accel
	turn_speed = _base_turn_speed
	_build_supercar_mesh(_paint_col_saved, car_style)
	set_underglow_color(_caliper_col_saved)
	set_headlights_enabled(_headlights_saved)

func set_paint_color(col: Color) -> void:
	_paint_col_saved = col
	_apply_paint_finish_to_mat()

func set_paint_finish(mode: int) -> void:
	_paint_finish_mode = clampi(mode, 0, 3)
	_apply_paint_finish_to_mat()

func _apply_paint_finish_to_mat() -> void:
	if not _paint_mat:
		return
	if _paint_mat is ShaderMaterial:
		(_paint_mat as ShaderMaterial).set_shader_parameter("paint_color", _paint_col_saved)
	elif _paint_mat is StandardMaterial3D:
		var m := _paint_mat as StandardMaterial3D
		if _paint_finish_mode == 0:
			# Ultra-Photorealistic Showroom Liquid-Mirror Clearcoat Paint (0 FPS cost!)
			m.albedo_color = _paint_col_saved
			m.metallic = 0.82; m.roughness = 0.11; m.clearcoat_enabled = true; m.clearcoat = 1.0; m.clearcoat_roughness = 0.025
			m.rim_enabled = true; m.rim = 0.48; m.rim_tint = 0.65
		elif _paint_finish_mode == 1:
			# Liquid Mirror Chrome
			m.albedo_texture = null
			m.albedo_color = _paint_col_saved.lerp(Color(0.92, 0.95, 0.98), 0.55)
			m.metallic = 1.0; m.roughness = 0.04; m.clearcoat_enabled = true; m.clearcoat = 1.0; m.clearcoat_roughness = 0.01
		elif _paint_finish_mode == 2:
			# Chameleon Iridescent (shifts hue smoothly in _physics_process!)
			m.albedo_texture = null
			m.albedo_color = _paint_col_saved
			m.metallic = 0.90; m.roughness = 0.08; m.clearcoat_enabled = true; m.clearcoat = 1.0; m.clearcoat_roughness = 0.02
		else:
			# Authentic Woven 2x2 Twill Carbon Fiber PBR Finish!
			if _carbon_tex == null:
				_carbon_tex = _make_woven_carbon_tex()
			m.albedo_texture = _carbon_tex
			m.uv1_scale = Vector3(24.0, 24.0, 24.0)
			m.albedo_color = _paint_col_saved.lerp(Color(0.28, 0.30, 0.33), 0.72)
			m.metallic = 0.42; m.roughness = 0.28; m.clearcoat_enabled = true; m.clearcoat = 0.75; m.clearcoat_roughness = 0.12

func _make_woven_carbon_tex() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in range(32):
		for x in range(32):
			var diag: int = (x + y) % 8
			var weave: float = 0.24 if diag < 4 else 0.12
			var sub: float = 0.05 if ((x % 4 == 0) or (y % 4 == 0)) else 0.0
			var v: float = clampf(weave + sub, 0.08, 0.34)
			img.set_pixel(x, y, Color(v, v * 1.02, v * 1.08))
	return ImageTexture.create_from_image(img)

func set_gt3_wing_enabled(enabled: bool) -> void:
	_gt3_wing_enabled = enabled
	if _gt3_wing_node and is_instance_valid(_gt3_wing_node):
		_gt3_wing_node.visible = enabled

func set_underglow_color(col: Color) -> void:
	_caliper_col_saved = col
	if _caliper_mat:
		_caliper_mat.albedo_color = col
	if _underglow_light and is_instance_valid(_underglow_light):
		_underglow_light.light_color = col

func set_headlights_enabled(enabled: bool) -> void:
	_headlights_saved = enabled
	for hl in _headlights:
		if is_instance_valid(hl):
			hl.visible = enabled

func _build_supercar_mesh(paint_col: Color, style_idx: int = 0) -> void:
	if _car_root and is_instance_valid(_car_root):
		remove_child(_car_root)
		_car_root.free()
		_car_root = null

	_wheels.clear()
	_front_pivots.clear()
	_headlights.clear()
	_wheel_spin_sign = -1.0
	_paint_mat = null
	_taillight_mat = null
	_caliper_mat = null

	# Usar modelos 3D REALES fotorrealistas (.glb: Supercar Real / Lamborghini Aventador V12) en PC, Web y Android!
	var loaded_real: bool = false
	var is_web_car: bool = OS.has_feature("web") or OS.has_feature("android")
	var glb_idx: int = style_idx % 2
	var real_parts: Dictionary = RealCarMaker.build_real_supercar(self, paint_col, glb_idx, _caliper_col_saved, true)
	if not real_parts.is_empty():
		_car_root = real_parts["root"] as Node3D
		_paint_mat = real_parts["paint_mat"] as Material
		_caliper_mat = real_parts["caliper_mat"] as StandardMaterial3D
		_taillight_mat = real_parts["taillight_mat"] as StandardMaterial3D
		_wheel_blur_mat = real_parts.get("wheel_blur_mat", null) as StandardMaterial3D
		_wheels.assign(real_parts["wheels"])
		_front_pivots.assign(real_parts["front_pivots"])
		if not is_web_car:
			var hl := SpotLight3D.new()
			hl.position = Vector3(0.0, 0.65, -2.28)
			hl.light_color = Color(0.92, 0.97, 1.0)
			hl.light_energy = 14.0
			hl.spot_range = 65.0
			hl.spot_angle = 44.0
			hl.shadow_enabled = false
			hl.visible = _headlights_saved
			_car_root.add_child(hl)
			_headlights.append(hl)
		loaded_real = true

	if not loaded_real:
		var sb_scr := load("res://supercar_mesh.gd")
		var parts: Dictionary = sb_scr.build_supercar(self, paint_col, not is_web_car, style_idx, false, is_web_car)
		_car_root = parts["root"] as Node3D
		_paint_mat = parts["paint_mat"] as Material
		_taillight_mat = parts["taillight_mat"] as StandardMaterial3D
		_caliper_mat = parts["caliper_mat"] as StandardMaterial3D
		_wheels.assign(parts["wheels"])
		_front_pivots.assign(parts["front_pivots"])
		_headlights.assign(parts["headlights"])
		# On WebGL2 skip dynamic SpotLight3D headlights (emissive LEDs stay bright without mid-race shader recompiles!)

	# Authentic Need for Speed Twin-Exhaust Nitro Flame Cross-Cards + Real Blue Rear-Diffuser Glow!
	var flame_sh := load("res://shaders/nitro_flame.gdshader") as Shader
	var flame_mat := ShaderMaterial.new()
	if flame_sh:
		flame_mat.shader = flame_sh
		flame_mat.set_shader_parameter("intensity", 1.35)

	for idx in range(2):
		var fl_root := Node3D.new()
		fl_root.name = "NFSNitroFlameL" if idx == 0 else "NFSNitroFlameR"
		fl_root.position = Vector3(-0.42 if idx == 0 else 0.42, 0.28, 2.34)
		fl_root.visible = false

		# 3 crossed flame-dagger quads per exhaust pipe (volumetric from every camera angle, compact 1.05m NFS length!)
		for ang_deg in [0.0, 60.0, 120.0]:
			var card := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.40, 1.08)
			card.mesh = qm
			card.material_override = flame_mat
			# Align quad along +Z (backwards from exhaust): rotate X +90 so UV.y=1 is at exhaust nozzle, UV.y=0 at tail!
			card.rotation_degrees = Vector3(90.0, 0.0, float(ang_deg))
			card.position = Vector3(0.0, 0.0, 0.52)
			card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fl_root.add_child(card)

		_car_root.add_child(fl_root)
		if idx == 0:
			_flame_l = fl_root
		else:
			_flame_r = fl_root

	# Dual Rear-Tire Drift Smoke GPUParticles3D (local_coords = false) + Exhaust Nitro Flame GPUParticles3D (lifetime 0.12s, Add, white->cyan->transparent) + 3m Blue OmniLight3D
	_drift_smoke_rl = null
	_drift_smoke_rr = null
	_nitro_flame_gpu = null
	_nitro_omni = null
	if not (OS.has_feature("web") or OS.has_feature("android")):
		var radial_tex := GradientTexture2D.new()
		radial_tex.fill = GradientTexture2D.FILL_RADIAL
		radial_tex.fill_from = Vector2(0.5, 0.5)
		radial_tex.fill_to = Vector2(0.5, 0.0)
		radial_tex.width = 64
		radial_tex.height = 64
		var rgrad := Gradient.new()
		rgrad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.92), Color(1.0, 1.0, 1.0, 0.36), Color(1.0, 1.0, 1.0, 0.0)])
		rgrad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		radial_tex.gradient = rgrad

		for side_i in range(2):
			var dsmoke := GPUParticles3D.new()
			dsmoke.name = "DriftSmokeRL" if side_i == 0 else "DriftSmokeRR"
			dsmoke.local_coords = false
			dsmoke.emitting = false
			dsmoke.amount = 36
			dsmoke.lifetime = 0.75
			dsmoke.position = Vector3(-0.96 if side_i == 0 else 0.96, 0.18, 1.48)
			var dpm := ParticleProcessMaterial.new()
			dpm.direction = Vector3(0.0, 0.35, 1.0)
			dpm.spread = 28.0
			dpm.initial_velocity_min = 1.6
			dpm.initial_velocity_max = 4.2
			dpm.gravity = Vector3(0.0, 1.2, 0.0)
			var sc_curve := Curve.new()
			sc_curve.add_point(Vector2(0.0, 0.45))
			sc_curve.add_point(Vector2(1.0, 1.85))
			var sc_tex := CurveTexture.new()
			sc_tex.curve = sc_curve
			dpm.scale_curve = sc_tex
			var dg := Gradient.new()
			dg.colors = PackedColorArray([Color(0.92, 0.94, 0.97, 0.55), Color(0.86, 0.88, 0.92, 0.0)])
			var dramp := GradientTexture1D.new()
			dramp.gradient = dg
			dpm.color_ramp = dramp
			dsmoke.process_material = dpm
			var dqm := QuadMesh.new()
			dqm.size = Vector2(1.1, 1.1)
			var dqmat := StandardMaterial3D.new()
			dqmat.albedo_texture = radial_tex
			dqmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			dqmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dqmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			dqmat.vertex_color_use_as_albedo = true
			dqm.material = dqmat
			dsmoke.draw_pass_1 = dqm
			_car_root.add_child(dsmoke)
			if side_i == 0:
				_drift_smoke_rl = dsmoke
			else:
				_drift_smoke_rr = dsmoke

		_nitro_flame_gpu = GPUParticles3D.new()
		_nitro_flame_gpu.name = "NitroFlameParticles"
		_nitro_flame_gpu.local_coords = true
		_nitro_flame_gpu.emitting = false
		_nitro_flame_gpu.amount = 32
		_nitro_flame_gpu.lifetime = 0.12
		_nitro_flame_gpu.position = Vector3(0.0, 0.30, 2.34)
		var npm := ParticleProcessMaterial.new()
		npm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		npm.emission_box_extents = Vector3(0.38, 0.06, 0.04)
		npm.direction = Vector3(0.0, 0.0, 1.0)
		npm.spread = 8.0
		npm.initial_velocity_min = 12.0
		npm.initial_velocity_max = 18.0
		npm.gravity = Vector3.ZERO
		var ng := Gradient.new()
		ng.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(0.16, 0.88, 1.0, 0.92), Color(0.06, 0.50, 1.0, 0.0)])
		ng.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		var nramp := GradientTexture1D.new()
		nramp.gradient = ng
		npm.color_ramp = nramp
		_nitro_flame_gpu.process_material = npm
		var nqm := QuadMesh.new()
		nqm.size = Vector2(0.42, 0.42)
		var nqmat := StandardMaterial3D.new()
		nqmat.albedo_texture = radial_tex
		nqmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		nqmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		nqmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		nqmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		nqmat.vertex_color_use_as_albedo = true
		nqm.material = nqmat
		_nitro_flame_gpu.draw_pass_1 = nqm
		_car_root.add_child(_nitro_flame_gpu)

		_nitro_omni = OmniLight3D.new()
		_nitro_omni.name = "NitroOmniLight"
		_nitro_omni.position = Vector3(0.0, 0.36, 2.65)
		_nitro_omni.light_color = Color(0.16, 0.82, 1.0)
		_nitro_omni.light_energy = 4.5
		_nitro_omni.omni_range = 3.0
		_nitro_omni.shadow_enabled = false
		_nitro_omni.visible = false
		_car_root.add_child(_nitro_omni)

	# Real compact blue OmniLight3D behind rear bumper (illuminates asphalt & diffuser in NFS electric blue on ALL platforms!)
	_nitro_omni = OmniLight3D.new()
	_nitro_omni.name = "NitroOmniLight"
	_nitro_omni.position = Vector3(0.0, 0.36, 2.65)
	_nitro_omni.light_color = Color(0.12, 0.56, 1.0)
	_nitro_omni.light_energy = 0.0
	_nitro_omni.omni_range = 3.6
	_nitro_omni.shadow_enabled = false
	_nitro_omni.visible = true
	_car_root.add_child(_nitro_omni)
	_nitro_light = _nitro_omni
	_brake_light = null
	_underglow_light = null

	# 3D Personalized Rear License Plate showing the player's pilot name (Apex Velocity style!)
	var plate_bg := MeshInstance3D.new()
	var pbm := BoxMesh.new()
	pbm.size = Vector3(0.56, 0.16, 0.03)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.08, 0.10, 0.14); pmat.metallic = 0.65; pmat.roughness = 0.28
	pbm.material = pmat
	plate_bg.mesh = pbm
	plate_bg.position = Vector3(0.0, 0.48, 2.34)
	plate_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_car_root.add_child(plate_bg)

	_plate_lbl = Label3D.new()
	_plate_lbl.text = _plate_text_saved
	_plate_lbl.font_size = 24
	_plate_lbl.modulate = Color(1.0, 0.94, 0.72)
	_plate_lbl.outline_size = 4
	_plate_lbl.position = Vector3(0.0, 0.48, 2.365)
	_car_root.add_child(_plate_lbl)

	# Animated GP Pro / GP Race Driver in the Cockpit Seat (skip on WebGL2 to cut draw calls!)
	if not OS.has_feature("web"):
		_build_f1_driver(_car_root)

	# Skip 5 GPUParticles3D emitters on WebGL2 & Android mobile GPUs (eliminates mid-race stutters!)
	if not (OS.has_feature("web") or OS.has_feature("android")):
		# Soft Billowing White Tire Drift Smoke Clouds (Radial Gradient Texture — ZERO square cards!)
		_drift_smoke = GPUParticles3D.new()
		_drift_smoke.emitting = false
		_drift_smoke.amount = 48
		_drift_smoke.lifetime = 0.85
		_drift_smoke.position = Vector3(0.0, 0.24, 1.65)
		var spm := ParticleProcessMaterial.new()
		spm.direction = Vector3(0, 0.45, 1.0)
		spm.spread = 36.0
		spm.initial_velocity_min = 2.0
		spm.initial_velocity_max = 5.5
		spm.gravity = Vector3(0, 1.4, 0)
		spm.scale_min = 0.60
		spm.scale_max = 1.65
		var smoke_grad := Gradient.new()
		smoke_grad.colors = PackedColorArray([Color(0.95, 0.96, 0.98, 0.48), Color(0.90, 0.92, 0.95, 0.0)])
		var smoke_ramp := GradientTexture1D.new()
		smoke_ramp.gradient = smoke_grad
		spm.color_ramp = smoke_ramp
		_drift_smoke.process_material = spm

		var puff_tex := GradientTexture2D.new()
		puff_tex.fill = GradientTexture2D.FILL_RADIAL
		puff_tex.fill_from = Vector2(0.5, 0.5)
		puff_tex.fill_to = Vector2(0.5, 0.0)
		puff_tex.width = 64; puff_tex.height = 64
		var pgrad := Gradient.new()
		pgrad.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.0)])
		pgrad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		puff_tex.gradient = pgrad

		var sqm := QuadMesh.new()
		sqm.size = Vector2(1.25, 1.25)
		var sqmat := StandardMaterial3D.new()
		sqmat.albedo_texture = puff_tex
		sqmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sqmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sqmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		sqmat.vertex_color_use_as_albedo = true
		sqm.material = sqmat
		_drift_smoke.draw_pass_1 = sqm
		_car_root.add_child(_drift_smoke)

		# Hyper-Realistic Incandescent Metallic Spark Streaks (Velocity-aligned glowing white-orange streaks!)
		_drift_sparks = GPUParticles3D.new()
		_drift_sparks.emitting = false
		_drift_sparks.amount = 36
		_drift_sparks.lifetime = 0.38
		_drift_sparks.position = Vector3(0.0, 0.22, 1.75)
		var spk_m := ParticleProcessMaterial.new()
		spk_m.particle_flag_align_y = true
		spk_m.direction = Vector3(0, 0.32, 1.0)
		spk_m.spread = 28.0
		spk_m.initial_velocity_min = 12.0
		spk_m.initial_velocity_max = 22.0
		spk_m.gravity = Vector3(0, -24.0, 0)
		spk_m.scale_min = 0.65
		spk_m.scale_max = 1.25
		var spk_grad := Gradient.new()
		spk_grad.colors = PackedColorArray([Color(1.0, 0.98, 0.82, 1.0), Color(1.0, 0.56, 0.10, 0.95), Color(0.85, 0.16, 0.02, 0.0)])
		spk_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		var spk_ramp := GradientTexture1D.new()
		spk_ramp.gradient = spk_grad
		spk_m.color_ramp = spk_ramp
		_drift_sparks.process_material = spk_m
		var spk_cyl := CylinderMesh.new()
		spk_cyl.top_radius = 0.006; spk_cyl.bottom_radius = 0.012; spk_cyl.height = 0.38; spk_cyl.radial_segments = 5
		var spk_mat := StandardMaterial3D.new()
		spk_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spk_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		spk_mat.vertex_color_use_as_albedo = true
		spk_mat.emission_enabled = true
		spk_mat.emission = Color(1.0, 0.62, 0.16)
		spk_mat.emission_energy_multiplier = 5.5
		spk_cyl.material = spk_mat
		_drift_sparks.draw_pass_1 = spk_cyl
		_car_root.add_child(_drift_sparks)

		# Apex Rivals High-Speed Wet Asphalt Tire Water-Spray Mist!
		_wet_spray = GPUParticles3D.new()
		_wet_spray.emitting = false
		_wet_spray.amount = 28
		_wet_spray.lifetime = 0.45
		_wet_spray.position = Vector3(0.0, 0.28, 2.25)
		var ws_m := ParticleProcessMaterial.new()
		ws_m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		ws_m.emission_box_extents = Vector3(0.95, 0.12, 0.15)
		ws_m.direction = Vector3(0, 0.25, 1.0)
		ws_m.spread = 22.0
		ws_m.initial_velocity_min = 6.0
		ws_m.initial_velocity_max = 12.0
		ws_m.gravity = Vector3(0, -1.5, 0)
		ws_m.scale_min = 0.7
		ws_m.scale_max = 1.6
		var ws_grad := Gradient.new()
		ws_grad.colors = PackedColorArray([Color(0.82, 0.88, 0.96, 0.26), Color(0.75, 0.84, 0.94, 0.12), Color(0.70, 0.80, 0.92, 0.0)])
		ws_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		var ws_ramp := GradientTexture1D.new()
		ws_ramp.gradient = ws_grad
		ws_m.color_ramp = ws_ramp
		_wet_spray.process_material = ws_m
		var ws_quad := QuadMesh.new()
		ws_quad.size = Vector2(1.45, 1.05)
		var ws_qmat := StandardMaterial3D.new()
		ws_qmat.albedo_texture = puff_tex
		ws_qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ws_qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ws_qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		ws_qmat.vertex_color_use_as_albedo = true
		ws_quad.material = ws_qmat
		_wet_spray.draw_pass_1 = ws_quad
		_car_root.add_child(_wet_spray)

		# Progressive Engine Damage Smoke (<55% Integrity) & Critical Hood Fire Sparks (<30% Integrity)!
		_damage_smoke = GPUParticles3D.new()
		_damage_smoke.emitting = false
		_damage_smoke.amount = 26
		_damage_smoke.lifetime = 0.95
		_damage_smoke.position = Vector3(0.0, 0.88, -1.65)
		var ds_m := ParticleProcessMaterial.new()
		ds_m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		ds_m.emission_box_extents = Vector3(0.55, 0.10, 0.35)
		ds_m.direction = Vector3(0, 1.0, 0.45)
		ds_m.spread = 24.0
		ds_m.initial_velocity_min = 2.8
		ds_m.initial_velocity_max = 5.5
		ds_m.gravity = Vector3(0, 1.2, 0)
		ds_m.scale_min = 0.75; ds_m.scale_max = 1.95
		var ds_grad := Gradient.new()
		ds_grad.colors = PackedColorArray([Color(0.14, 0.14, 0.16, 0.65), Color(0.22, 0.22, 0.24, 0.38), Color(0.25, 0.25, 0.27, 0.0)])
		ds_grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		var ds_ramp := GradientTexture1D.new(); ds_ramp.gradient = ds_grad
		ds_m.color_ramp = ds_ramp
		_damage_smoke.process_material = ds_m
		var ds_q := QuadMesh.new(); ds_q.size = Vector2(1.25, 1.25)
		var ds_qm := StandardMaterial3D.new()
		ds_qm.albedo_texture = puff_tex; ds_qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ds_qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; ds_qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; ds_qm.vertex_color_use_as_albedo = true
		ds_q.material = ds_qm
		_damage_smoke.draw_pass_1 = ds_q
		_car_root.add_child(_damage_smoke)

		_damage_fire = GPUParticles3D.new()
		_damage_fire.emitting = false
		_damage_fire.amount = 22
		_damage_fire.lifetime = 0.42
		_damage_fire.position = Vector3(0.0, 0.90, -1.68)
		var df_m := ParticleProcessMaterial.new()
		df_m.direction = Vector3(0, 1.0, 0.5)
		df_m.spread = 32.0
		df_m.initial_velocity_min = 3.5; df_m.initial_velocity_max = 7.5
		df_m.gravity = Vector3(0, -4.0, 0)
		var df_grad := Gradient.new()
		df_grad.colors = PackedColorArray([Color(1.0, 0.92, 0.35, 0.95), Color(1.0, 0.38, 0.04, 0.85), Color(0.6, 0.06, 0.0, 0.0)])
		df_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		var df_ramp := GradientTexture1D.new(); df_ramp.gradient = df_grad
		df_m.color_ramp = df_ramp
		_damage_fire.process_material = df_m
		var df_q := QuadMesh.new(); df_q.size = Vector2(0.45, 0.45)
		var df_qm := StandardMaterial3D.new()
		df_qm.albedo_texture = puff_tex; df_qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		df_qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; df_qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		df_qm.vertex_color_use_as_albedo = true; df_qm.emission_enabled = true; df_qm.emission = Color(1.0, 0.45, 0.06); df_qm.emission_energy_multiplier = 4.5
		df_q.material = df_qm
		_damage_fire.draw_pass_1 = df_q
		_car_root.add_child(_damage_fire)

	# Apex Rivals Signature Electromagnetic SHOCKWAVE Ring [F]!
	_shockwave_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.45; tm.outer_radius = 1.85; tm.rings = 24; tm.ring_segments = 10
	_shockwave_mat = StandardMaterial3D.new()
	_shockwave_mat.albedo_color = Color(0.22, 0.92, 1.0, 0.85)
	_shockwave_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shockwave_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shockwave_mat.emission_enabled = true
	_shockwave_mat.emission = Color(0.18, 0.88, 1.0)
	_shockwave_mat.emission_energy_multiplier = 7.5
	tm.material = _shockwave_mat
	_shockwave_ring.mesh = tm
	_shockwave_ring.position = Vector3(0.0, 0.55, 0.0)
	_shockwave_ring.visible = false
	_shockwave_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_car_root.add_child(_shockwave_ring)

	# Apex Rivals Pursuit Tech #2: Electrostatic Field (ESF) Protective Ramming Aura [X]!
	_esf_shell = MeshInstance3D.new()
	var esf_cap := CapsuleMesh.new()
	esf_cap.radius = 1.25; esf_cap.height = 5.2; esf_cap.radial_segments = 18; esf_cap.rings = 6
	var esf_m := StandardMaterial3D.new()
	esf_m.albedo_color = Color(0.14, 0.78, 1.0, 0.22)
	esf_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	esf_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	esf_m.emission_enabled = true
	esf_m.emission = Color(0.16, 0.84, 1.0)
	esf_m.emission_energy_multiplier = 4.2
	esf_cap.material = esf_m
	_esf_shell.mesh = esf_cap
	_esf_shell.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_esf_shell.position = Vector3(0.0, 0.65, 0.0)
	_esf_shell.visible = false
	_esf_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_car_root.add_child(_esf_shell)

	if not (OS.has_feature("web") or OS.has_feature("android")):
		_esf_light = OmniLight3D.new()
		_esf_light.position = Vector3(0.0, 0.85, 0.0)
		_esf_light.light_color = Color(0.18, 0.86, 1.0)
		_esf_light.light_energy = 0.0
		_esf_light.omni_range = 16.0
		_esf_light.shadow_enabled = false
		_esf_light.visible = true
		_car_root.add_child(_esf_light)

	# Incandescent Red-Hot Brake Rotors (glow orange-red inside wheel hubs during hard high-speed braking!)
	_brake_glow_mat = StandardMaterial3D.new()
	_brake_glow_mat.albedo_color = Color(1.0, 0.26, 0.04, 0.0)
	_brake_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brake_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_brake_glow_mat.emission_enabled = true
	_brake_glow_mat.emission = Color(1.0, 0.28, 0.02)
	_brake_glow_mat.emission_energy_multiplier = 0.0
	for bpos in [Vector3(-0.84, 0.34, -1.42), Vector3(0.84, 0.34, -1.42), Vector3(-0.84, 0.34, 1.38), Vector3(0.84, 0.34, 1.38)]:
		var dm := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.22; cm.bottom_radius = 0.22; cm.height = 0.06; cm.radial_segments = 14
		cm.material = _brake_glow_mat
		dm.mesh = cm
		dm.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		dm.position = bpos
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_car_root.add_child(dm)

	# Mountable Swan-Neck Woven Carbon Fiber GT3 Rear Wing (toggled live in Garage Showroom!)
	if _carbon_tex == null:
		_carbon_tex = _make_woven_carbon_tex()
	_gt3_wing_node = Node3D.new()
	_gt3_wing_node.name = "GT3CarbonWing"
	_gt3_wing_node.position = Vector3(0.0, 0.98, 2.08)
	_gt3_wing_node.visible = _gt3_wing_enabled
	_car_root.add_child(_gt3_wing_node)
	var carb_mat := StandardMaterial3D.new()
	carb_mat.albedo_texture = _carbon_tex
	carb_mat.uv1_scale = Vector3(12.0, 12.0, 12.0)
	carb_mat.albedo_color = Color(0.45, 0.47, 0.50); carb_mat.metallic = 0.55; carb_mat.roughness = 0.22; carb_mat.clearcoat_enabled = true; carb_mat.clearcoat = 0.85

	# ReflectionProbe removed so car paint stays 100% color-true without flickering building tints (also faster on iGPU!)
	if _refl_probe and is_instance_valid(_refl_probe):
		_refl_probe.queue_free()
		_refl_probe = null
	var fia_red := StandardMaterial3D.new()
	fia_red.albedo_color = Color(0.88, 0.10, 0.12); fia_red.metallic = 0.4; fia_red.roughness = 0.25
	_d_box(_gt3_wing_node, Vector3(0.0, 0.26, 0.06), Vector3(1.88, 0.045, 0.32), carb_mat, Vector3(-8.0, 0.0, 0.0))
	for wx in [-0.46, 0.46]:
		_d_box(_gt3_wing_node, Vector3(float(wx), 0.10, -0.02), Vector3(0.045, 0.34, 0.18), carb_mat, Vector3(14.0, 0.0, 0.0))
	for ex in [-0.94, 0.94]:
		_d_box(_gt3_wing_node, Vector3(float(ex), 0.24, 0.06), Vector3(0.03, 0.24, 0.40), fia_red)

	# White LED Reverse Lights (illuminate brightly when reversing!)
	_rev_mat = StandardMaterial3D.new()
	_rev_mat.albedo_color = Color(0.95, 0.98, 1.0)
	_rev_mat.emission_enabled = true
	_rev_mat.emission = Color(0.95, 0.98, 1.0)
	_rev_mat.emission_energy_multiplier = 0.0
	for rx in [-0.48, 0.48]:
		_d_box(_car_root, Vector3(float(rx), 0.66, 2.26), Vector3(0.18, 0.07, 0.05), _rev_mat)

	_apply_paint_finish_to_mat()

func apply_collision_impact(intensity: float = 0.75, _hp_loss: float = 0.0) -> void:
	# Crash deterioration disabled: supercars stay 100% glossy, pristine and full speed!
	chassis_hp = 100.0
	if intensity >= 0.30:
		wall_hit_count += 1
	_wall_spark_timer = maxf(_wall_spark_timer, 0.20)
	_impact_shake = maxf(_impact_shake, clampf(intensity * 0.65, 0.15, 0.70))
	if OS.has_feature("android") and _impact_audio_cd <= 0.0:
		Input.vibrate_handheld(clampi(int(intensity * 75.0), 25, 95))
	if _impact_audio_cd <= 0.0:
		_impact_audio_cd = 0.28
		if _engine_synth and _engine_synth.has_method("trigger_impact"):
			_engine_synth.trigger_impact(clampf(intensity, 0.25, 0.85))
		_trigger_haptic(intensity * 0.55, intensity * 0.85, 0.22)

func trigger_showroom_rev() -> void:
	_showroom_rev_timer = 1.35
	if _engine_synth:
		_engine_synth.engine_type = car_style
		if _engine_synth.has_method("trigger_backfire"):
			_engine_synth.trigger_backfire()
		if _engine_synth.has_method("trigger_bov"):
			_engine_synth.trigger_bov()

func _trigger_haptic(weak_mag: float, strong_mag: float, dur: float) -> void:
	if not Input.get_connected_joypads().is_empty():
		Input.start_joy_vibration(0, clampf(weak_mag, 0.0, 1.0), clampf(strong_mag, 0.0, 1.0), dur)

func _update_damage_visuals() -> void:
	chassis_hp = 100.0
	if _damage_smoke:
		_damage_smoke.emitting = false
	if _damage_fire:
		_damage_fire.emitting = false
	if _headlights.size() >= 1 and is_instance_valid(_headlights[0]):
		_headlights[0].visible = _headlights_saved

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "RaceCamera"
	camera.fov = 70.0
	camera.near = 0.25
	camera.far = 1800.0
	camera.cull_mask &= ~(1 << 19)
	add_child(camera)
	camera.position = Vector3(0.0, 2.55, 6.4)

var touch_left: bool = false
var touch_right: bool = false
var touch_steer_analog: float = 0.0
var touch_gas: bool = false
var touch_auto_gas: bool = false
var touch_brake: bool = false
var touch_nitro: bool = false
var touch_handbrake: bool = false

func reset_onto_track() -> void:
	if track_ref and track_ref.has_method("get_point_at"):
		var d_reset: float = track_ref.get_closest_distance(global_position)
		global_position = track_ref.get_point_at(d_reset) + Vector3(0, 0.08, 0)
		var f_reset: Vector3 = track_ref.get_flat_forward_at(d_reset)
		look_at(global_position + f_reset, Vector3.UP)
		current_speed = 0.0
		velocity = Vector3.ZERO
		_cam_initialized = false

func _process(raw_delta: float) -> void:
	# Run kinematic car + camera in 1:1 lockstep inside _process (eliminates 30Hz/60Hz judder when accelerating!)
	var delta: float = minf(raw_delta, 0.05)
	if not controls_enabled or not can_drive:
		velocity = Vector3.ZERO
		current_speed = move_toward(current_speed, 0.0, brake_force * delta)
		is_nitro_active = false
		is_drifting = false
		if _prewarm_frames > 0:
			_prewarm_frames -= 1
			if _flame_l and _flame_r:
				_flame_l.visible = true; _flame_r.visible = true
				_flame_l.scale = Vector3(0.001, 0.001, 0.001)
				_flame_r.scale = Vector3(0.001, 0.001, 0.001)
			if _nitro_flame_gpu: _nitro_flame_gpu.emitting = true
			if _drift_smoke_rl: _drift_smoke_rl.emitting = true
			if _drift_smoke_rr: _drift_smoke_rr.emitting = true
		else:
			if _drift_smoke_rl: _drift_smoke_rl.emitting = false
			if _drift_smoke_rr: _drift_smoke_rr.emitting = false
			if _nitro_flame_gpu: _nitro_flame_gpu.emitting = false
		if _nitro_omni: _nitro_omni.light_energy = 0.0
		if _esf_light: _esf_light.light_energy = 0.0
		if _skid_trail_rl and _skid_trail_rl.has_method("end_stroke"): _skid_trail_rl.call("end_stroke")
		if _skid_trail_rr and _skid_trail_rr.has_method("end_stroke"): _skid_trail_rr.call("end_stroke")
		# Allow dramatic 3-2-1 Countdown Engine Revving + Garage "PROBAR MOTOR" interactive rev!
		var rev_in: bool = (Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.15)
		var showroom_rev: bool = _showroom_rev_timer > 0.0
		if showroom_rev:
			_showroom_rev_timer = maxf(0.0, _showroom_rev_timer - delta)
		_update_3d_audio(delta, 1.0 if (rev_in or showroom_rev) else 0.0)
		if _engine_synth:
			_engine_synth.engine_type = car_style
			_engine_synth.active_engine = showroom_rev or (rev_in and not (camera == null or not camera.current))
			if _engine_synth.active_engine:
				var tgt_rpm: float = (0.94 if _showroom_rev_timer > 0.45 else 0.42) if showroom_rev else 0.92
				_engine_synth.rpm_ratio = lerpf(_engine_synth.rpm_ratio, tgt_rpm, clampf(delta * 7.0, 0.0, 1.0))
				_engine_synth.speed_ratio = 0.25
		if _flame_l and _flame_r and _prewarm_frames <= 0:
			var s_flame: bool = showroom_rev and _showroom_rev_timer > 0.35 and _showroom_rev_timer < 1.15
			_flame_l.visible = s_flame
			_flame_r.visible = s_flame
			if s_flame:
				var flk: float = randf_range(0.65, 1.25)
				_flame_l.scale = Vector3(1.0, flk, 1.0)
				_flame_r.scale = Vector3(1.0, flk, 1.0)
		if _drift_smoke:
			_drift_smoke.emitting = false
		if camera and camera.current:
			_update_camera(delta)
		return

	if _wreck_timer > 0.0:
		_wreck_timer -= delta
		current_speed = move_toward(current_speed, 0.0, 45.0 * delta)
		velocity = Vector3.ZERO
		if _wreck_timer <= 0.0:
			chassis_hp = 65.0
			_update_damage_visuals()
		if camera and camera.current:
			_update_camera(delta)
		return

	# Camera mode toggle [C] or Gamepad [Y/Triangle] (0=Chase, 1=Hood, 2=Bumper, 3=TV Drone, 4=GP Cockpit!)
	var c_down: bool = Input.is_physical_key_pressed(KEY_C) or Input.is_joy_button_pressed(0, JOY_BUTTON_Y)
	if c_down and not _c_prev:
		cam_mode = (cam_mode + 1) % 5
		camera.top_level = (cam_mode == 0 or cam_mode == 3)
		_cam_initialized = false
	_c_prev = c_down

	# Manual Transmission Gear Shifts [E]/[Z] or Gamepad [RB]/[X]
	if manual_transmission:
		var up_d: bool = Input.is_physical_key_pressed(KEY_E) or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER)
		var dn_d: bool = Input.is_physical_key_pressed(KEY_Z) or Input.is_joy_button_pressed(0, JOY_BUTTON_X)
		if up_d and not _e_prev:
			manual_gear = mini(6, manual_gear + 1)
			_shift_kick = 0.85
			_backfire_timer = 0.14
		if dn_d and not _z_prev:
			manual_gear = maxi(1, manual_gear - 1)
		_e_prev = up_d
		_z_prev = dn_d

	# Flashback Rewind [B] or [BACKSPACE] (last 6 seconds!)
	var b_down: bool = Input.is_physical_key_pressed(KEY_B) or Input.is_physical_key_pressed(KEY_BACKSPACE)
	if b_down and _rewind_buf.size() > 2:
		is_rewinding = true
		if not _rewind_emitted:
			_rewind_emitted = true
			rewind_used.emit()
		var snap: Array = _rewind_buf.pop_back()
		if _rewind_buf.size() > 1:
			snap = _rewind_buf.pop_back()
		global_position = snap[0] as Vector3
		global_transform.basis = snap[1] as Basis
		current_speed = float(snap[2])
		nitro = float(snap[3])
		velocity = Vector3.ZERO
		_update_camera(delta)
		return
	else:
		is_rewinding = false
		_rewind_emitted = false
		if not (OS.has_feature("web") or OS.has_feature("android")):
			_rewind_accum += delta
			if _rewind_accum >= 0.033:
				_rewind_accum = 0.0
				_rewind_buf.append([global_position, global_transform.basis, current_speed, nitro])
				if _rewind_buf.size() > 180:
					_rewind_buf.pop_front()

	var r_down: bool = Input.is_physical_key_pressed(KEY_R) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER)
	if r_down and not _r_prev:
		reset_onto_track()
	_r_prev = r_down

	var throttle: float = 0.0
	var steer: float = 0.0
	var handbrake: bool = false
	var nitro_key: bool = false

	if autopilot_enabled and track_ref and track_ref.has_method("get_point_at"):
		# Olympiad Showcase AI Autopilot [F6]: smooth high-speed spline driving + straightaway Nitro!
		var aim_p: Vector3 = track_ref.get_point_at(track_dist + 22.0)
		var to_aim: Vector3 = aim_p - global_position
		to_aim.y = 0.0
		var my_f: Vector3 = -global_transform.basis.z; my_f.y = 0.0
		var my_r: Vector3 = global_transform.basis.x; my_r.y = 0.0
		if to_aim.length_squared() > 0.1 and my_f.length_squared() > 0.01:
			var lat_err: float = to_aim.normalized().dot(my_r.normalized())
			steer = clampf(-lat_err * 2.4, -1.0, 1.0)
		throttle = 1.0 if absf(steer) < 0.55 else 0.45
		nitro_key = (absf(steer) < 0.14 and nitro > 45.0)
	else:
		if control_scheme == 1:
			# Player 1 Split-Screen: W/S/A/D + Space (Drift) + Left Shift / Enter (Nitro)
			if Input.is_physical_key_pressed(KEY_W): throttle += 1.0
			if Input.is_physical_key_pressed(KEY_S): throttle -= 1.0
			if Input.is_physical_key_pressed(KEY_A): steer += 1.0
			if Input.is_physical_key_pressed(KEY_D): steer -= 1.0
			handbrake = Input.is_physical_key_pressed(KEY_SPACE)
			nitro_key = Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_E)
		elif control_scheme == 2:
			# Player 2 Split-Screen: Arrow Keys + Numpad0/M (Drift) + Right Shift / KP_Enter (Nitro)
			if Input.is_physical_key_pressed(KEY_UP): throttle += 1.0
			if Input.is_physical_key_pressed(KEY_DOWN): throttle -= 1.0
			if Input.is_physical_key_pressed(KEY_LEFT): steer += 1.0
			if Input.is_physical_key_pressed(KEY_RIGHT): steer -= 1.0
			handbrake = Input.is_physical_key_pressed(KEY_M) or Input.is_physical_key_pressed(KEY_KP_0)
			nitro_key = Input.is_physical_key_pressed(KEY_KP_ENTER) or Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_physical_key_pressed(KEY_CTRL)
		else:
			if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) or touch_gas or (touch_auto_gas and not touch_brake):
				throttle += 1.0
			if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) or touch_brake:
				throttle -= 1.0
			if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) or touch_left:
				steer += 1.0
			if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) or touch_right:
				steer -= 1.0
			if absf(touch_steer_analog) > 0.04:
				steer = clampf(steer - touch_steer_analog, -1.0, 1.0)
			# Full Analog Mando / Gamepad USB & Bluetooth Support (R2/L2 + Stick + D-Pad + ✕/○/△/□)!
			var joy_rt: float = Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
			var joy_lt: float = Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
			var joy_lx: float = Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
			if joy_rt > 0.08: throttle = maxf(throttle, joy_rt)
			if joy_lt > 0.08 or Input.is_joy_button_pressed(0, JOY_BUTTON_X): throttle -= maxf(joy_lt, 0.85 if Input.is_joy_button_pressed(0, JOY_BUTTON_X) else 0.0)
			if absf(joy_lx) > 0.12: steer = clampf(steer - joy_lx, -1.0, 1.0)
			if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT): steer += 1.0
			if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT): steer -= 1.0
			steer = clampf(steer, -1.0, 1.0)
			throttle = clampf(throttle, -1.0, 1.0)

			handbrake = Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_B) or touch_handbrake
			# Activate NITRO with action "nitro" (Shift), INTRO, N, Touch NITRO, or Gamepad [A/Cross]!
			nitro_key = (
				(InputMap.has_action("nitro") and Input.is_action_pressed("nitro"))
				or Input.is_physical_key_pressed(KEY_ENTER)
				or Input.is_physical_key_pressed(KEY_KP_ENTER)
				or Input.is_physical_key_pressed(KEY_SHIFT)
				or Input.is_physical_key_pressed(KEY_N)
				or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
				or touch_nitro
			)
	var want_nitro: bool = nitro_key and nitro > 1.5
	if want_nitro:
		throttle = 1.0

	# Progressive, Realistic Supercar Pedal & Steering Simulation (zero twitchy digital snapping!)
	var target_thr: float = maxf(throttle, 0.0)
	var thr_rate: float = 2.6 if target_thr > _throttle_phys else 5.5
	_throttle_phys = move_toward(_throttle_phys, target_thr, delta * thr_rate)

	var target_brk: float = 1.0 if (throttle < -0.05 or handbrake) else 0.0
	var brk_rate: float = 3.6 if target_brk > _brake_phys else 6.8
	_brake_phys = move_toward(_brake_phys, target_brk, delta * brk_rate)

	_impact_audio_cd = maxf(0.0, _impact_audio_cd - delta)
	_impact_shake = move_toward(_impact_shake, 0.0, delta * 3.8)

	# Crisp responsive steering ramp scaled by user Sensitivity Slider (50% - 150%)!
	var sens_clamped: float = clampf(steer_sensitivity, 0.5, 1.5)
	var steer_rate: float = 3.85 * lerpf(0.76, 1.26, (sens_clamped - 0.5))
	if absf(steer) < 0.05:
		steer_rate = 6.6 # Crisp natural caster self-centering on release
	elif signf(steer) != signf(_steer_phys) and absf(_steer_phys) > 0.08:
		steer_rate = 6.2 # Fast counter-steer when changing direction in chicanes
	_steer_phys = move_toward(_steer_phys, steer, delta * steer_rate)

	# Expose smooth live driver control telemetry for the HUD steering wheel & pedals
	throttle_input = _throttle_phys
	brake_input = _brake_phys
	steer_input = _steer_phys

	is_nitro_active = want_nitro
	is_drifting = handbrake and absf(current_speed) > 16.0 and absf(_steer_phys) > 0.14
	is_braking = (throttle < 0.0 and current_speed > 2.0) or handbrake

	# Check Slipstream / Drafting behind AI rivals (15 Hz throttle + cached rival list avoids 60 Hz group allocation)
	_phys_tick += 1
	if (_phys_tick % 30) == 1 or _rivals_cache.is_empty():
		_rivals_cache = get_tree().get_nodes_in_group("ai_racer")
	if (_phys_tick & 3) == 0:
		is_slipstreaming = _check_slipstream()

	# Perfil físico real por superficie del bioma (v9.0.0: hielo, arena, barro, GP, peralte, viento lateral!)
	var surf: Dictionary = track_ref.call("get_surface_profile") if (track_ref and track_ref.has_method("get_surface_profile")) else {}
	var surf_grip: float = float(surf.get("grip", 1.0))
	var surf_brake: float = float(surf.get("brake", 1.0))
	var surf_drag: float = float(surf.get("drag", 1.0))
	var surf_wind: float = float(surf.get("wind", 0.0))
	var surf_bank_deg: float = float(surf.get("bank", 0.0))

	# Progressive Supercar Acceleration & Braking Curve (100% full engine power always!)
	var slip_bonus: float = 1.14 if is_slipstreaming else 1.0
	var top_spd: float = (nitro_max_speed if is_nitro_active else max_speed) * slip_bonus
	var spd_frac: float = clampf(absf(current_speed) / maxf(max_speed, 1.0), 0.0, 1.2)
	var launch_curve: float = lerpf(0.62, 1.0, clampf(absf(current_speed) / 16.0, 0.0, 1.0))
	var aero_taper: float = clampf(1.0 - spd_frac * 0.44, 0.46, 1.0)
	var eff_accel: float = acceleration * launch_curve * aero_taper * (1.05 if manual_transmission else 1.0)

	if is_nitro_active:
		nitro = maxf(0.0, nitro - delta * 22.0)
		var nitro_accel: float = eff_accel + 16.0
		current_speed = move_toward(current_speed, top_spd, nitro_accel * delta)
	elif _throttle_phys > 0.02:
		var acc_mult: float = 1.16 if is_slipstreaming else 1.0
		if absf(current_speed) > 50.0:
			nitro = minf(100.0, nitro + delta * (8.5 if is_slipstreaming else 3.2))
		current_speed = move_toward(current_speed, top_spd, eff_accel * _throttle_phys * acc_mult * delta)
	elif throttle < 0.0:
		if current_speed > 0.5:
			current_speed = move_toward(current_speed, 0.0, brake_force * surf_brake * maxf(_brake_phys, 0.25) * delta)
		else:
			current_speed = move_toward(current_speed, -16.0, 10.5 * maxf(_brake_phys, 0.25) * delta)
	else:
		var coast_drag: float = (4.6 + spd_frac * 5.2) * surf_drag
		current_speed = move_toward(current_speed, 0.0, coast_drag * delta)

	# Recharge Nitro passively (+ faster when drifting or slipstreaming!)
	if not is_nitro_active:
		var drift_regen: float = 24.0 if car_style == 2 else 17.5
		var regen: float = drift_regen if is_drifting else (12.0 if is_slipstreaming else 6.0)
		nitro = minf(100.0, nitro + regen * delta)

	if is_drifting:
		current_speed = move_toward(current_speed, current_speed * 0.92, 5.5 * delta)

	# Responsive High-Speed Precision Curve Steering (no understeer into walls in fast corners!)
	var low_spd_ramp: float = clampf(absf(current_speed) / 8.0, 0.0, 1.0)
	var high_spd_weight: float = lerpf(1.0, 0.56, clampf((absf(current_speed) - 18.0) / maxf(max_speed - 18.0, 1.0), 0.0, 1.0))
	var steer_curved: float = signf(_steer_phys) * pow(absf(_steer_phys), 1.18)
	var dir_sign: float = 1.0 if current_speed >= -0.1 else -1.0
	var drift_mult: float = 1.26 if is_drifting else 1.0
	rotate_y(steer_curved * (turn_speed * sens_clamped) * high_spd_weight * drift_mult * low_spd_ramp * dir_sign * delta)

	# Subtle Straight-Line Stability Assist when coasting/driving straight (keeps car planted on highways!)
	if stability_assist and absf(steer) < 0.05 and not is_drifting and current_speed > 18.0 and track_ref and track_ref.has_method("get_flat_forward_at"):
		var road_fwd: Vector3 = track_ref.get_flat_forward_at(track_dist)
		var cur_fwd: Vector3 = -global_transform.basis.z; cur_fwd.y = 0.0
		if cur_fwd.length_squared() > 0.01 and road_fwd.length_squared() > 0.01:
			var align_dot: float = cur_fwd.normalized().dot(road_fwd.normalized())
			if align_dot > 0.92:
				var cross_y: float = cur_fwd.normalized().cross(road_fwd.normalized()).y
				rotate_y(clampf(cross_y, -0.35, 0.35) * 0.65 * delta)

	# Crisp planted tire grip (no floaty sliding unless holding SPACE for handbrake drift!)
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.001:
		fwd = fwd.normalized()
	var desired_vel: Vector3 = fwd * current_speed
	var wet_mult: float = 0.74 if wet_road else 1.0
	var grip: float = (3.4 if is_drifting else 15.0) * wet_mult * surf_grip
	velocity.x = lerpf(velocity.x, desired_vel.x, clampf(grip * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, desired_vel.z, clampf(grip * delta, 0.0, 1.0))
	# Ráfagas de viento lateral en cumbres, acantilados y salar
	if surf_wind > 0.1 and absf(current_speed) > 25.0:
		var right_v: Vector3 = fwd.cross(Vector3.UP).normalized()
		var gust: float = sin(float(Time.get_ticks_msec()) * 0.0014) * surf_wind * clampf(absf(current_speed) / 70.0, 0.0, 1.2)
		velocity.x += right_v.x * gust * delta
		velocity.z += right_v.z * gust * delta
	velocity.y = 0.0

	# Compute live GP G-Forces for Telemetry Monitor [F4]
	if delta > 0.0001:
		live_g_lon = clampf(((current_speed - _prev_spd_for_g) / delta) / 9.81, -2.5, 2.5)
		live_g_lat = clampf((_steer_phys * current_speed * 0.032), -2.5, 2.5)
	_prev_spd_for_g = current_speed

	# Direct kinematic XZ integration + bulletproof spline containment (zero Jolt trimesh seam snagging at 350+ km/h!)
	global_position.x += velocity.x * delta
	global_position.z += velocity.z * delta
	_wall_hit_cd = maxf(0.0, _wall_hit_cd - delta)

	# 3D Elevation Tracking + Bulletproof Spline Track Containment!
	var slope_pitch: float = _enforce_track_bounds_and_elevation(delta)

	# Soft car-to-car bump physics with AI rivals
	_resolve_rival_bumps()

	# Detect gear upshift & high-RPM throttle lift-off -> Exhaust Backfire Pop + Turbo BOV Flutter!
	var cur_gear: int = get_gear()
	_bov_cooldown = maxf(0.0, _bov_cooldown - delta)
	if cur_gear > _prev_gear and current_speed > 20.0:
		_backfire_timer = 0.16
		_shift_kick = 1.0
		if _engine_synth and _engine_synth.has_method("trigger_backfire"):
			_engine_synth.trigger_backfire()
		if _engine_synth and _engine_synth.has_method("trigger_bov") and _bov_cooldown <= 0.0:
			_engine_synth.trigger_bov()
			_bov_cooldown = 0.55
	var thr_on: bool = throttle > 0.25
	if _prev_throttle_on and not thr_on and current_speed > 30.0 and _bov_cooldown <= 0.0:
		if _engine_synth and _engine_synth.has_method("trigger_bov"):
			_engine_synth.trigger_bov()
			_bov_cooldown = 0.85
	_prev_throttle_on = thr_on
	_prev_gear = cur_gear
	_backfire_timer = maxf(0.0, _backfire_timer - delta)
	_shift_kick = move_toward(_shift_kick, 0.0, delta * 5.5)

	# Clean GTA-style visual yaw (only swings out when actively handbrake-drifting!)
	var target_slip: float = (-_steer_phys * 0.22) if is_drifting else 0.0
	_drift_slip_visual = lerpf(_drift_slip_visual, target_slip, clampf(delta * 9.0, 0.0, 1.0))

	# Realistic Speed-Weighted Front Wheel Steering Angle (25 deg low-speed -> 8 deg at 300 km/h, zero unnatural flapping!)
	var wheel_spd_t: float = clampf((absf(current_speed) - 12.0) / maxf(max_speed - 12.0, 1.0), 0.0, 1.0)
	var max_wheel_rad: float = lerpf(0.44, 0.14, wheel_spd_t)
	var target_wheel_steer: float = (-_steer_phys * 0.34) if is_drifting else (_steer_phys * max_wheel_rad)
	steer_visual = lerpf(steer_visual, target_wheel_steer, clampf(delta * 9.5, 0.0, 1.0))
	for fp in _front_pivots:
		fp.rotation.y = steer_visual
	if _driver_head and is_instance_valid(_driver_head):
		_driver_head.rotation.y = steer_visual * 0.65
	if _driver_wheel and is_instance_valid(_driver_wheel):
		_driver_wheel.rotation.z = _steer_phys * 1.15

	# True 1:1 Ground-Locked Tire Rotation (omega = v / R, R = 0.34m) + Anti-Aliasing High-Speed Motion Blur!
	var raw_step: float = (current_speed / 0.34) * delta
	# Prevent 60 FPS wagon-wheel backwards optical aliasing above 110 km/h while smoothly accelerating rim blur!
	var max_step: float = 0.72
	var visual_step: float = clampf(raw_step, -max_step, max_step)
	for w in _wheels:
		w.rotation.x = fposmod(w.rotation.x + _wheel_spin_sign * visual_step, TAU)
	if _wheel_blur_mat:
		var blur_alpha: float = clampf((absf(current_speed) * 3.6 - 120.0) / 220.0, 0.0, 0.22)
		_wheel_blur_mat.albedo_color.a = blur_alpha

	if _car_root:
		# Spring-damper visual coilover suspension (compresses on jump landings, Nitro squat & bumps!)
		var susp_target: float = -0.032 if is_nitro_active else (0.014 if is_braking else 0.0)
		var susp_force: float = (susp_target - _susp_y) * 76.0 - _susp_vel * 11.5
		_susp_vel += susp_force * delta
		_susp_y = clampf(_susp_y + _susp_vel * delta, -0.13, 0.08)
		_car_root.position.y = _susp_y

		_car_root.rotation.y = _drift_slip_visual
		var roll_stiff: float = lerpf(1.30, 0.62, setup_susp)
		var bank_rad: float = deg_to_rad(surf_bank_deg) * _steer_phys * clampf(absf(current_speed) / max_speed, 0.0, 1.0)
		var target_roll: float = -_steer_phys * clampf(current_speed / max_speed, 0.0, 1.0) * (0.075 if is_drifting else 0.048) * roll_stiff + bank_rad
		_car_root.rotation.z = lerpf(_car_root.rotation.z, target_roll, clampf(delta * 7.5, 0.0, 1.0))
		var dyn_pitch: float = -0.042 if is_nitro_active else (0.038 if is_braking else (-0.018 * _shift_kick))
		_car_root.rotation.x = lerpf(_car_root.rotation.x, slope_pitch + dyn_pitch, clampf(delta * 10.0, 0.0, 1.0))

	if _rev_mat:
		_rev_mat.emission_energy_multiplier = 7.5 if (current_speed < -0.5 or (throttle < -0.1 and current_speed <= 0.5)) else 0.0

	if _flame_l and _flame_r:
		var show_flame: bool = is_nitro_active or (_backfire_timer > 0.0)
		_flame_l.visible = show_flame
		_flame_r.visible = show_flame
		if show_flame:
			var flicker_len: float = randf_range(0.88, 1.32) if is_nitro_active else randf_range(0.40, 0.72)
			var flicker_w: float = randf_range(0.90, 1.16) if is_nitro_active else randf_range(0.75, 1.0)
			_flame_l.scale = Vector3(flicker_w, flicker_w, flicker_len)
			_flame_r.scale = Vector3(flicker_w, flicker_w, flicker_len * randf_range(0.90, 1.10))
			_flame_l.rotation.z = randf_range(-0.18, 0.18)
			_flame_r.rotation.z = randf_range(-0.18, 0.18)
	if _nitro_light:
		var n_on: bool = is_nitro_active or (_backfire_timer > 0.0)
		_nitro_light.light_energy = (randf_range(7.0, 11.5) if is_nitro_active else 4.0) if n_on else 0.0

	if _taillight_mat:
		_taillight_mat.emission_energy_multiplier = 7.8 if is_braking else 2.4
	if _brake_light:
		_brake_light.visible = is_braking
		if is_braking:
			_brake_light.light_energy = 5.4

	_wall_spark_timer = maxf(0.0, _wall_spark_timer - delta)
	shockwave_cooldown = maxf(0.0, shockwave_cooldown - delta)
	esf_cooldown = maxf(0.0, esf_cooldown - delta)
	var f_down: bool = Input.is_physical_key_pressed(KEY_F)
	if f_down and not _f_prev and shockwave_cooldown <= 0.0:
		shockwave_cooldown = 12.0
		_shockwave_anim = 1.0
		_impact_shake = maxf(_impact_shake, 0.55)
		if OS.has_feature("android"):
			Input.vibrate_handheld(60)
		if _engine_synth and _engine_synth.has_method("trigger_impact"):
			_engine_synth.trigger_impact(0.90)
		shockwave_fired.emit()
	_f_prev = f_down

	# Pursuit Tech #2: Electrostatic Field [X] (3.5s ramming shield + speed surge!)
	var x_down: bool = Input.is_physical_key_pressed(KEY_X)
	if x_down and not _x_prev and esf_cooldown <= 0.0 and not esf_active:
		esf_active = true
		esf_timer = 3.5
		esf_cooldown = 14.0
		current_speed = minf(nitro_max_speed, current_speed + 16.0)
		esf_activated.emit()
	_x_prev = x_down
	if esf_active:
		esf_timer -= delta
		if esf_timer <= 0.0:
			esf_active = false
	if _esf_shell:
		_esf_shell.visible = esf_active
		if esf_active:
			var pulse: float = 1.0 + sin(float(Time.get_ticks_msec()) * 0.025) * 0.04
			_esf_shell.scale = Vector3(pulse, pulse, pulse)
	if _esf_light:
		_esf_light.light_energy = 9.0 if esf_active else 0.0

	# Chameleon Iridescent Paint Live Hue Shift
	if _paint_finish_mode == 2 and _paint_mat is StandardMaterial3D:
		var hue_t: float = fmod(absf(rotation.y) * 0.25 + float(Time.get_ticks_msec()) * 0.00008, 1.0)
		(_paint_mat as StandardMaterial3D).albedo_color = Color.from_hsv(hue_t, 0.78, 0.85)

	# Red-Hot Incandescent Brake Discs Glow during hard braking!
	if is_braking and absf(current_speed) > 36.0:
		_brake_heat = minf(1.0, _brake_heat + delta * 2.2)
	else:
		_brake_heat = maxf(0.0, _brake_heat - delta * 0.75)
	if _brake_glow_mat:
		_brake_glow_mat.albedo_color.a = _brake_heat * 0.85
		_brake_glow_mat.emission_energy_multiplier = _brake_heat * 8.5
	if _shockwave_ring and _shockwave_mat:
		if _shockwave_anim > 0.0:
			_shockwave_anim = maxf(0.0, _shockwave_anim - delta * 2.2)
			var prog: float = 1.0 - _shockwave_anim
			var sc_ring: float = lerpf(1.0, 9.5, prog)
			_shockwave_ring.scale = Vector3(sc_ring, 0.45, sc_ring)
			_shockwave_mat.albedo_color.a = _shockwave_anim * 0.85
			_shockwave_ring.visible = true
		else:
			_shockwave_ring.visible = false
	if _drift_smoke:
		_drift_smoke.emitting = false
	if _drift_smoke_rl:
		_drift_smoke_rl.emitting = is_drifting
	if _drift_smoke_rr:
		_drift_smoke_rr.emitting = is_drifting
	if _nitro_flame_gpu:
		_nitro_flame_gpu.emitting = is_nitro_active or (_backfire_timer > 0.0)
	nitro_amount = nitro
	_update_per_wheel_skidmarks()
	_update_3d_audio(delta, _throttle_phys)
	if is_nitro_active:
		_trigger_haptic(0.28, 0.14, 0.08)
	elif is_drifting:
		_trigger_haptic(0.32, 0.08, 0.08)
	if _drift_sparks:
		_drift_sparks.emitting = false
	if _wet_spray:
		_wet_spray.emitting = false

	# Skip per-frame ImmediateMesh skid/trail rebuilds to eliminate high-speed GPU vertex buffer stalls!

	# Accumulate Drift Points
	if is_drifting:
		var pts: float = absf(current_speed) * 4.5 * delta
		current_drift_chain += pts
		drift_points += int(pts)
	else:
		current_drift_chain = move_toward(current_drift_chain, 0.0, delta * 180.0)

	# Drive Multi-Layer Synth (solo efectos de backfire/BOV/impactos si EngineAudio 3D está sonando, evitando doble motor!)
	if _engine_synth:
		_engine_synth.engine_type = car_style
		var has_real_3d: bool = (_audio_engine_3d != null and _audio_engine_3d.stream != null)
		_engine_synth.active_engine = not has_real_3d
		_engine_synth.nitro_on = is_nitro_active
		_engine_synth.drifting_on = is_drifting
		_engine_synth.speed_ratio = clampf(absf(current_speed) / nitro_max_speed, 0.0, 1.0)
		_engine_synth.rpm_ratio = get_rpm_ratio()

	_update_track_progress()
	if camera and camera.current:
		_update_camera(delta)

func _check_slipstream() -> bool:
	if current_speed < 34.0:
		return false
	var my_fwd: Vector3 = -global_transform.basis.z
	my_fwd.y = 0.0
	if my_fwd.length_squared() < 0.001:
		return false
	my_fwd = my_fwd.normalized()
	var my_right: Vector3 = my_fwd.cross(Vector3.UP).normalized()

	for r in _rivals_cache:
		if not is_instance_valid(r) or not (r is Node3D):
			continue
		var diff: Vector3 = (r as Node3D).global_position - global_position
		diff.y = 0.0
		var ahead: float = diff.dot(my_fwd)
		var lateral: float = absf(diff.dot(my_right))
		if ahead > 4.5 and ahead < 28.0 and lateral < 3.1:
			return true
	return false

func _update_skid_marks() -> void:
	if OS.has_feature("web") or OS.has_feature("android"):
		return
	var lay_mark: bool = (is_drifting or (is_braking and absf(current_speed) > 26.0))
	if not lay_mark:
		_skid_active = false
		return

	var rear_l: Vector3 = to_global(Vector3(-0.96, 0.055, 1.38))
	var rear_r: Vector3 = to_global(Vector3( 0.96, 0.055, 1.38))

	if not _skid_active:
		_skid_prev_l = rear_l
		_skid_prev_r = rear_r
		_skid_active = true
		return

	if rear_l.distance_squared_to(_skid_prev_l) < 0.35:
		return

	var side_vec: Vector3 = global_transform.basis.x * 0.17
	_skid_quads.append([_skid_prev_l - side_vec, _skid_prev_l + side_vec, rear_l + side_vec, rear_l - side_vec])
	_skid_quads.append([_skid_prev_r - side_vec, _skid_prev_r + side_vec, rear_r + side_vec, rear_r - side_vec])
	while _skid_quads.size() > MAX_SKID_QUADS:
		_skid_quads.pop_front()

	_skid_prev_l = rear_l
	_skid_prev_r = rear_r

	_skid_mesh.clear_surfaces()
	_skid_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in _skid_quads:
		var a: Vector3 = q[0]
		var b: Vector3 = q[1]
		var c: Vector3 = q[2]
		var d: Vector3 = q[3]
		_skid_mesh.surface_add_vertex(a)
		_skid_mesh.surface_add_vertex(b)
		_skid_mesh.surface_add_vertex(c)
		_skid_mesh.surface_add_vertex(a)
		_skid_mesh.surface_add_vertex(c)
		_skid_mesh.surface_add_vertex(d)
	_skid_mesh.surface_end()

func _update_taillight_trails() -> void:
	if OS.has_feature("web") or OS.has_feature("android") or not _trail_mesh:
		return
	var kmh: float = absf(current_speed) * 3.6
	if kmh > 125.0 or is_nitro_active or is_braking:
		var pl: Vector3 = to_global(Vector3(-0.72, 0.72, 2.26))
		var pr: Vector3 = to_global(Vector3( 0.72, 0.72, 2.26))
		_trail_pts_l.append(pl)
		_trail_pts_r.append(pr)
		while _trail_pts_l.size() > MAX_TRAIL_PTS:
			_trail_pts_l.pop_front()
			_trail_pts_r.pop_front()
	elif not _trail_pts_l.is_empty():
		_trail_pts_l.pop_front()
		_trail_pts_r.pop_front()

	# High-Speed Wingtip Vapor Vortices (>265 km/h) + Slipstream 3D Airflow Ribbons!
	if kmh > 265.0 or is_slipstreaming:
		var vx_z: float = -0.35 if is_slipstreaming else 2.15
		var vx_y: float = 1.08 if is_slipstreaming else (1.24 if _gt3_wing_enabled else 0.96)
		_vortex_l.append(to_global(Vector3(-1.02 if is_slipstreaming else -0.96, vx_y, vx_z)))
		_vortex_r.append(to_global(Vector3( 1.02 if is_slipstreaming else  0.96, vx_y, vx_z)))
		while _vortex_l.size() > 14:
			_vortex_l.pop_front()
			_vortex_r.pop_front()
	elif not _vortex_l.is_empty():
		_vortex_l.pop_front()
		_vortex_r.pop_front()

	_trail_mesh.clear_surfaces()
	if _trail_pts_l.size() < 2 and _vortex_l.size() < 2:
		return

	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_col: Color = Color(0.22, 0.78, 1.0) if is_nitro_active else Color(1.0, 0.14, 0.04)
	var intensity: float = 0.85 if (is_nitro_active or is_braking) else clampf((kmh - 125.0) / 140.0, 0.15, 0.65)
	var up_off := Vector3(0.0, 0.045, 0.0)

	if _trail_pts_l.size() >= 2:
		for pts in [_trail_pts_l, _trail_pts_r]:
			var n: int = pts.size()
			for i in range(n - 1):
				var t0: float = float(i) / float(n - 1)
				var t1: float = float(i + 1) / float(n - 1)
				var a0: float = t0 * t0 * intensity
				var a1: float = t1 * t1 * intensity
				var c0 := Color(base_col.r, base_col.g, base_col.b, a0)
				var c1 := Color(base_col.r, base_col.g, base_col.b, a1)
				var p0: Vector3 = pts[i]
				var p1: Vector3 = pts[i + 1]
				var w0: Vector3 = up_off * (0.4 + 0.8 * t0)
				var w1: Vector3 = up_off * (0.4 + 0.8 * t1)

				_trail_mesh.surface_set_color(c0); _trail_mesh.surface_add_vertex(p0 - w0)
				_trail_mesh.surface_set_color(c0); _trail_mesh.surface_add_vertex(p0 + w0)
				_trail_mesh.surface_set_color(c1); _trail_mesh.surface_add_vertex(p1 + w1)

				_trail_mesh.surface_set_color(c0); _trail_mesh.surface_add_vertex(p0 - w0)
				_trail_mesh.surface_set_color(c1); _trail_mesh.surface_add_vertex(p1 + w1)
				_trail_mesh.surface_set_color(c1); _trail_mesh.surface_add_vertex(p1 - w1)

	if _vortex_l.size() >= 2:
		var v_off := Vector3(0.0, 0.025, 0.0)
		for vpts in [_vortex_l, _vortex_r]:
			var vn: int = vpts.size()
			for i in range(vn - 1):
				var vt0: float = float(i) / float(vn - 1)
				var vt1: float = float(i + 1) / float(vn - 1)
				var vc0 := Color(0.45, 0.94, 1.0, vt0 * vt0 * 0.62) if is_slipstreaming else Color(0.92, 0.96, 1.0, vt0 * vt0 * 0.42)
				var vc1 := Color(0.92, 0.96, 1.0, vt1 * vt1 * 0.42)
				var vp0: Vector3 = vpts[i]
				var vp1: Vector3 = vpts[i + 1]
				_trail_mesh.surface_set_color(vc0); _trail_mesh.surface_add_vertex(vp0 - v_off)
				_trail_mesh.surface_set_color(vc0); _trail_mesh.surface_add_vertex(vp0 + v_off)
				_trail_mesh.surface_set_color(vc1); _trail_mesh.surface_add_vertex(vp1 + v_off)
				_trail_mesh.surface_set_color(vc0); _trail_mesh.surface_add_vertex(vp0 - v_off)
				_trail_mesh.surface_set_color(vc1); _trail_mesh.surface_add_vertex(vp1 + v_off)
				_trail_mesh.surface_set_color(vc1); _trail_mesh.surface_add_vertex(vp1 - v_off)

	_trail_mesh.surface_end()

func _enforce_track_bounds_and_elevation(delta: float) -> float:
	if not track_ref or not track_ref.has_method("get_closest_distance"):
		return 0.0
	var d: float = track_ref.get_closest_distance(global_position)
	_last_closest_dist = d
	var center: Vector3 = track_ref.get_point_at(d)
	var fwd_3d: Vector3 = track_ref.get_forward_at(d)
	var fwd_flat: Vector3 = Vector3(fwd_3d.x, 0.0, fwd_3d.z).normalized()
	if fwd_flat.length_squared() < 0.001:
		fwd_flat = Vector3(0, 0, -1)
	var right: Vector3 = fwd_flat.cross(Vector3.UP).normalized()

	_shortcut_cooldown = maxf(0.0, _shortcut_cooldown - delta)
	_boost_cooldown = maxf(0.0, _boost_cooldown - delta)
	_jump_cooldown = maxf(0.0, _jump_cooldown - delta)
	_repair_cooldown = maxf(0.0, _repair_cooldown - delta)

	# Gas Station Instant Drive-Thru Repair & Nitro Refill on Start Straight!
	if _repair_cooldown <= 0.0 and track_dist >= 16.0 and track_dist <= 44.0 and (chassis_hp < 95.0 or nitro < 85.0):
		chassis_hp = 100.0
		nitro = 100.0
		_repair_cooldown = 18.0
		_update_damage_visuals()
		chassis_repaired.emit()

	# Check Acrobatic Stunt Jump Ramps!
	if _jump_cooldown <= 0.0 and _air_height <= 0.01 and current_speed > 26.0 and track_ref.has_method("check_stunt_ramp"):
		if track_ref.check_stunt_ramp(global_position):
			_air_vel_y = clampf(current_speed * 0.19, 7.5, 16.0)
			_air_time = 0.0
			_jump_cooldown = 3.5
			_jump_slowmo_t = 0.42

	# Check Breakable Cones!
	if track_ref.has_method("hit_breakable_cones") and absf(current_speed) > 8.0:
		if track_ref.call("hit_breakable_cones", global_position, velocity):
			_impact_shake = maxf(_impact_shake, 0.18)

	# Update Tunnel Acoustic Reverb (eco real del motor dentro de los 7 túneles!)
	if _tunnel_reverb and track_ref.has_method("is_in_tunnel"):
		var in_tun: bool = bool(track_ref.call("is_in_tunnel", d))
		_tunnel_reverb.wet = lerpf(_tunnel_reverb.wet, 0.38 if in_tun else 0.0, clampf(delta * 5.0, 0.0, 1.0))

	# Update Cinematic Jump Slow-Mo (vuelve suavemente a 1.0)
	if _jump_slowmo_t > 0.0:
		_jump_slowmo_t = maxf(0.0, _jump_slowmo_t - delta)
		Engine.time_scale = lerpf(Engine.time_scale, 0.68 if _jump_slowmo_t > 0.12 else 1.0, clampf(delta * 10.0, 0.0, 1.0))
	elif absf(Engine.time_scale - 1.0) > 0.01 and not get_tree().paused:
		Engine.time_scale = move_toward(Engine.time_scale, 1.0, delta * 3.5)

	# Tint tire smoke/dust/snow/mud once per track biome!
	if not _biome_smoke_tinted and track_ref.has_method("get_surface_profile"):
		_biome_smoke_tinted = true
		var s_nm: String = str((track_ref.call("get_surface_profile") as Dictionary).get("name", ""))
		var d_col := Color(0.76, 0.78, 0.80, 0.45)
		if "HIELO" in s_nm or "NIEVE" in s_nm:
			d_col = Color(0.95, 0.98, 1.0, 0.62)
		elif "ARENA" in s_nm or "TIERRA" in s_nm:
			d_col = Color(0.86, 0.66, 0.36, 0.56)
		elif "BARRO" in s_nm:
			d_col = Color(0.42, 0.30, 0.18, 0.58)
		for smk in [_drift_smoke_rl, _drift_smoke_rr]:
			if smk and smk.process_material is ParticleProcessMaterial:
				(smk.process_material as ParticleProcessMaterial).color = d_col

	# Integrate smooth parabolic Air-Time Jump physics!
	if _air_height > 0.0 or _air_vel_y > 0.0:
		_air_vel_y -= 24.0 * delta
		_air_height += _air_vel_y * delta
		_air_time += delta
		if _air_height <= 0.0:
			_air_height = 0.0
			_air_vel_y = 0.0
			if _air_time > 0.20:
				_susp_vel = -clampf(_air_time * 3.4, 1.1, 2.8)
			if _air_time > 0.35:
				var air_m: int = maxi(12, int(_air_time * absf(current_speed)))
				var bonus: int = air_m * 15
				nitro = minf(100.0, nitro + 35.0)
				jump_landed.emit(air_m, bonus)
			_air_time = 0.0

	# Check glowing Turbo Boost Pads inside shortcuts!
	if _boost_cooldown <= 0.0 and track_ref.has_method("check_boost_pad"):
		var hit_pad: String = track_ref.check_boost_pad(global_position)
		if not hit_pad.is_empty():
			_boost_cooldown = 4.0
			current_speed = minf(nitro_max_speed, maxf(current_speed + 24.0, max_speed * 0.95))
			nitro = minf(100.0, nitro + 30.0)
			_backfire_timer = 0.35
			_shift_kick = 1.35
			boost_pad_hit.emit(hit_pad)

	# Pure circuit containment (shortcuts disabled -> 100% continuous unbroken barriers!)
	in_shortcut = false

	# Lock all 4 tires cleanly ON TOP of the 260-segment road mesh (+0.045m matches road +0.04m with zero clipping!)
	global_position.y = center.y + 0.045 + _air_height

	var offset := Vector3(global_position.x - center.x, 0.0, global_position.z - center.z)
	var lat: float = offset.dot(right)
	var half_road: float = float(track_ref.ROAD_WIDTH) * 0.5
	# Keep all 4 tires strictly inside the asphalt street & curb with smooth Arcade-Sim curb-sliding!
	var max_lat: float = half_road - 1.45

	if _scrape_sparks:
		_scrape_sparks.emitting = false
	if absf(lat) > max_lat:
		var side: float = 1.0 if lat >= 0.0 else -1.0
		var clamped_xz: Vector3 = center + right * (side * (max_lat - 0.08))
		global_position.x = clamped_xz.x
		global_position.z = clamped_xz.z
		if _scrape_sparks and absf(current_speed) > 16.0:
			_scrape_sparks.position = Vector3(side * 1.02, 0.48, 0.0)
			_scrape_sparks.emitting = true

		var out_dir: Vector3 = right * side
		var out_v: float = velocity.dot(out_dir)
		if out_v > 0.0:
			velocity -= out_dir * out_v

		var car_fwd: Vector3 = -global_transform.basis.z
		car_fwd.y = 0.0
		if car_fwd.length_squared() > 0.001:
			car_fwd = car_fwd.normalized()
		var into_curb: float = maxf(0.0, car_fwd.dot(out_dir))
		if into_curb > 0.04:
			var align_dir: Vector3 = fwd_flat if car_fwd.dot(fwd_flat) >= 0.0 else -fwd_flat
			if align_dir.length_squared() > 0.001:
				var target_basis: Basis = Basis.looking_at(align_dir, Vector3.UP)
				global_transform.basis = global_transform.basis.slerp(target_basis, clampf(delta * 12.0, 0.0, 1.0))

		# Smooth delta-scaled curb friction (car glides smoothly along barriers without sticking!)
		if into_curb >= 0.55 and _wall_hit_cd <= 0.0:
			current_speed *= 0.90
			apply_collision_impact(clampf(absf(current_speed) / 85.0, 0.25, 0.75), 2.5)
			_wall_hit_cd = 0.35
		else:
			current_speed = move_toward(current_speed, maxf(current_speed * 0.96, 20.0), 3.0 * delta)
			_wall_spark_timer = maxf(_wall_spark_timer, 0.10)

	# Return road pitch relative to car heading + detect Wrong Way driving!
	var car_dir: Vector3 = -global_transform.basis.z
	var heading_dot: float = clampf(Vector2(car_dir.x, car_dir.z).normalized().dot(Vector2(fwd_flat.x, fwd_flat.z)), -1.0, 1.0)
	is_wrong_way = (heading_dot < -0.35 and current_speed > 5.0)
	return asin(clampf(fwd_3d.y * heading_dot, -0.35, 0.35))

func _resolve_rival_bumps() -> void:
	for r in _rivals_cache:
		if not is_instance_valid(r) or not (r is Node3D) or not (r as Node3D).visible:
			continue
		var r_node := r as Node3D
		var diff: Vector3 = global_position - r_node.global_position
		diff.y = 0.0
		var dist_sq: float = diff.length_squared()
		# Radio real de carrocería (3.05m -> colisión física real entre superdeportivos!)
		if dist_sq > 0.0001 and dist_sq < 9.3025:
			var dist: float = sqrt(dist_sq)
			var n_dir: Vector3 = diff / dist
			var overlap: float = 3.05 - dist
			# Rebote físico bidireccional: separa ambos carros y transfiere momento
			global_position.x += n_dir.x * overlap * 0.72
			global_position.z += n_dir.z * overlap * 0.72
			r_node.global_position.x -= n_dir.x * overlap * 0.45
			r_node.global_position.z -= n_dir.z * overlap * 0.45
			if esf_active:
				if r.has_method("apply_shockwave_blast"):
					r.apply_shockwave_blast()
					esf_takedown.emit("INTERCEPTOR POLICIAL")
				elif "_speed" in r:
					r._speed *= 0.35
					esf_takedown.emit(str(r.racer_name) if "racer_name" in r else "RIVAL")
				_impact_shake = maxf(_impact_shake, 0.85)
				apply_collision_impact(0.95, 0.0)
			else:
				var rel_spd: float = absf(current_speed)
				if "_speed" in r:
					rel_spd = maxf(rel_spd * 0.55, absf(current_speed - float(r._speed)))
					r._speed = maxf(10.0, float(r._speed) * 0.84)
				if "_lane_offset" in r:
					r._lane_offset = clampf(float(r._lane_offset) + (1.4 if n_dir.x < 0.0 else -1.4), -6.5, 6.5)
				current_speed *= 0.88
				var hit_int: float = clampf(0.45 + rel_spd / 75.0, 0.48, 1.0)
				_impact_shake = maxf(_impact_shake, hit_int * 0.85)
				apply_collision_impact(hit_int, 4.0)

func _update_camera(delta: float) -> void:
	if not camera:
		return
	var spd_norm: float = clampf(absf(current_speed) / max_speed, 0.0, 1.0)
	# Gran Turismo / Forza Telephoto Cinematic FOV (60° -> 76°): makes the supercar look wide, low & heavy!
	var fov_spd_add: float = 8.5 if OS.has_feature("web") else 10.5
	var fov_n2o_add: float = 5.5 if OS.has_feature("web") else 6.5
	var target_fov: float = 60.0 + spd_norm * fov_spd_add + (fov_n2o_add if is_nitro_active else 0.0) + (1.5 if is_slipstreaming else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 5.5, 0.0, 1.0))

	if cam_mode == 0:
		if not camera.top_level:
			camera.top_level = true
			_cam_initialized = false
		var car_yaw: float = rotation.y
		if not _cam_initialized:
			_cam_yaw_smooth = car_yaw
		else:
			var yaw_lag: float = 4.8 if is_drifting else 7.4
			_cam_yaw_smooth = lerp_angle(_cam_yaw_smooth, car_yaw, clampf(delta * yaw_lag, 0.0, 1.0))

		var cam_back := Vector3(sin(_cam_yaw_smooth), 0.0, cos(_cam_yaw_smooth)).normalized()
		var cam_right := Vector3(cos(_cam_yaw_smooth), 0.0, -sin(_cam_yaw_smooth)).normalized()
		# Low, Wide, Heroic Motorsport Chase Camera (clamped above track hills so camera NEVER clips under the road!)
		var cam_dist: float = 4.75 + (0.85 if is_nitro_active else 0.0) + spd_norm * 0.42
		var cam_h: float = 1.58 - (0.08 if is_nitro_active else 0.0)
		var desired_world: Vector3 = global_position + cam_back * cam_dist + Vector3(0.0, cam_h, 0.0) + cam_right * (_drift_slip_visual * 0.58)
		if track_ref and "curve" in track_ref and track_ref.curve != null:
			var c_off: float = track_ref.curve.get_closest_offset(desired_world)
			var road_y_cam: float = track_ref.curve.sample_baked(c_off).y
			desired_world.y = maxf(desired_world.y, road_y_cam + 1.18)
		desired_world.y = maxf(desired_world.y, 1.15)

		if not _cam_initialized:
			_cam_world_pos = desired_world
			_cam_initialized = true
		else:
			var cam_t: float = 1.0 - exp(-20.0 * delta)
			_cam_world_pos = Vector3(desired_world.x, lerpf(_cam_world_pos.y, desired_world.y, cam_t), desired_world.z)

		var shake := Vector3.ZERO
		var speed_shake: float = maxf(0.0, spd_norm - 0.68) * 0.035 + (0.038 if is_nitro_active else 0.0)
		var total_amp: float = (_impact_shake * 0.14 if _impact_shake > 0.04 else 0.0) + speed_shake
		if total_amp > 0.002:
			shake = Vector3(randf_range(-total_amp, total_amp), randf_range(-total_amp, total_amp), 0.0)

		camera.global_position = _cam_world_pos + shake
		var look_target: Vector3 = global_position + Vector3(0.0, 0.94, 0.0) - cam_back * 12.0
		camera.look_at(look_target, Vector3.UP)
		camera.rotation.z = lerpf(camera.rotation.z, -steer_input * spd_norm * 0.032, clampf(delta * 5.0, 0.0, 1.0))
	elif cam_mode == 1:
		camera.top_level = false
		camera.position = Vector3(0.0, 1.24, -0.52)
		camera.rotation = Vector3(-0.04, 0.0, 0.0)
	elif cam_mode == 2:
		camera.top_level = false
		camera.position = Vector3(0.0, 0.62, -2.35)
		camera.rotation = Vector3.ZERO
	elif cam_mode == 3:
		# Mode 3: TV Broadcast Drone Camera (sweeping elevated aerial Motorsport angle!)
		if not camera.top_level:
			camera.top_level = true
			_cam_initialized = false
		var car_yaw: float = rotation.y
		_cam_yaw_smooth = lerp_angle(_cam_yaw_smooth, car_yaw, clampf(delta * 4.5, 0.0, 1.0)) if _cam_initialized else car_yaw
		var back_d := Vector3(sin(_cam_yaw_smooth), 0.0, cos(_cam_yaw_smooth)).normalized()
		var right_d := Vector3(cos(_cam_yaw_smooth), 0.0, -sin(_cam_yaw_smooth)).normalized()
		var desired_tv: Vector3 = global_position + back_d * 11.5 + right_d * 9.5 + Vector3(0.0, 9.8, 0.0)
		_cam_world_pos = desired_tv if not _cam_initialized else _cam_world_pos.lerp(desired_tv, clampf(delta * 6.5, 0.0, 1.0))
		_cam_initialized = true
		camera.global_position = _cam_world_pos
		camera.look_at(global_position + Vector3(0.0, 0.85, 0.0) - back_d * 4.0, Vector3.UP)
	else:
		# Mode 4: First-Person GP Cockpit Camera (inside visor watching turning carbon wheel & gloves!)
		camera.top_level = false
		camera.position = Vector3(-0.34, 1.02, -0.02)
		camera.rotation = Vector3(-0.07, 0.0, -steer_input * 0.025)
	if _driver_head and is_instance_valid(_driver_head):
		_driver_head.visible = (cam_mode != 4)

func _update_track_progress() -> void:
	if not track_ref or not track_ref.has_method("get_closest_distance"):
		return
	var t_len: float = float(track_ref.track_length)
	var new_d: float = _last_closest_dist
	if new_d > t_len * 0.35 and new_d < t_len * 0.65:
		_passed_halfway = true
	if _passed_halfway and _prev_track_dist > t_len * 0.78 and new_d < t_len * 0.22:
		current_lap += 1
		_passed_halfway = false
	_prev_track_dist = new_d
	track_dist = new_d
	total_progress = float(current_lap - 1) * t_len + track_dist

	# Auto-activate twin LED Headlight beams inside the Coastal Mountain Tunnel (0.34..0.46)!
	var frac: float = new_d / maxf(t_len, 1.0)
	var in_tunnel: bool = (frac >= 0.34 and frac <= 0.46)
	var want_hl: bool = _headlights_saved or in_tunnel
	for hl in _headlights:
		if is_instance_valid(hl) and hl.visible != want_hl:
			hl.visible = want_hl

func get_speed_kmh() -> int:
	return int(absf(current_speed) * 3.6)

func trigger_perfect_launch() -> void:
	current_speed = maxf(current_speed, 32.0)
	_backfire_timer = 0.50
	_shift_kick = 1.65
	if _engine_synth and _engine_synth.has_method("trigger_backfire"):
		_engine_synth.trigger_backfire()

func apply_tuning(lvl_engine: int, lvl_nitro: int, lvl_grip: int) -> void:
	_lvl_eng_s = lvl_engine
	_lvl_nit_s = lvl_nitro
	_lvl_grp_s = lvl_grip
	_recalc_vehicle_physics()

func apply_engineering_setup(gears: float, susp: float, aero: float) -> void:
	setup_gears = clampf(gears, 0.0, 1.0)
	setup_susp = clampf(susp, 0.0, 1.0)
	setup_aero = clampf(aero, 0.0, 1.0)
	_recalc_vehicle_physics()

func _recalc_vehicle_physics() -> void:
	var g_m: float = (setup_gears - 0.5) * 2.0
	var a_m: float = (setup_aero - 0.5) * 2.0
	var s_m: float = (setup_susp - 0.5) * 2.0
	max_speed = (_base_max_speed + float(_lvl_eng_s) * 4.5) * (1.0 + g_m * 0.08 - a_m * 0.04)
	acceleration = (_base_accel + float(_lvl_eng_s) * 2.2) * (1.0 - g_m * 0.12)
	nitro_max_speed = (_base_nitro_max + float(_lvl_nit_s) * 6.0) * (1.0 + g_m * 0.06 - a_m * 0.03)
	turn_speed = (_base_turn_speed + float(_lvl_grp_s) * 0.05) * (1.0 + a_m * 0.14 + s_m * 0.05)

func _build_f1_driver(parent: Node3D) -> void:
	# Detailed Monoplaza / GT3 Race Driver seated in the left-hand cockpit!
	var drv := Node3D.new()
	drv.name = "F1RaceDriver"
	drv.position = Vector3(-0.34, 0.52, 0.08)
	parent.add_child(drv)

	var suit_red := StandardMaterial3D.new()
	suit_red.albedo_color = Color(0.84, 0.08, 0.10); suit_red.roughness = 0.72
	var suit_white := StandardMaterial3D.new()
	suit_white.albedo_color = Color(0.95, 0.96, 0.98); suit_white.roughness = 0.65
	var carbon_m := StandardMaterial3D.new()
	carbon_m.albedo_color = Color(0.08, 0.09, 0.10); carbon_m.metallic = 0.45; carbon_m.roughness = 0.35
	var helm_mat := StandardMaterial3D.new()
	helm_mat.albedo_color = Color(0.96, 0.97, 0.98); helm_mat.metallic = 0.35; helm_mat.roughness = 0.12; helm_mat.clearcoat_enabled = true; helm_mat.clearcoat = 1.0
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.04, 0.14, 0.24); visor_mat.metallic = 0.92; visor_mat.roughness = 0.05; visor_mat.clearcoat_enabled = true; visor_mat.clearcoat = 1.0

	# Carbon Bucket Seat Backrest + GP Red/White Racing Suit Torso & Harness Straps
	_d_box(drv, Vector3(0.0, 0.20, 0.16), Vector3(0.42, 0.52, 0.08), carbon_m, Vector3(-16.0, 0.0, 0.0))
	_d_box(drv, Vector3(0.0, 0.18, 0.04), Vector3(0.36, 0.38, 0.20), suit_red, Vector3(-14.0, 0.0, 0.0))
	_d_box(drv, Vector3(0.0, 0.26, -0.05), Vector3(0.37, 0.10, 0.04), suit_white)
	for sx in [-0.11, 0.11]:
		_d_box(drv, Vector3(float(sx), 0.20, -0.06), Vector3(0.05, 0.34, 0.03), carbon_m) # GP 6-point harness!
		# Shoulders + Arms reaching forward to the GP steering wheel + Racing Gloves
		_d_box(drv, Vector3(float(sx) * 1.9, 0.28, -0.08), Vector3(0.11, 0.11, 0.28), suit_red, Vector3(12.0, -float(sx) * 140.0, 0.0))
		_d_box(drv, Vector3(float(sx) * 1.45, 0.23, -0.28), Vector3(0.085, 0.085, 0.22), suit_white, Vector3(0.0, float(sx) * 70.0, 0.0))
		_d_box(drv, Vector3(float(sx) * 1.15, 0.22, -0.39), Vector3(0.08, 0.08, 0.09), suit_red) # Racing gloves

	# HANS Carbon Neck Collar + Animated GP Helmet that turns into corners!
	_d_box(drv, Vector3(0.0, 0.38, 0.02), Vector3(0.24, 0.07, 0.22), carbon_m)
	_driver_head = Node3D.new()
	_driver_head.position = Vector3(0.0, 0.48, 0.0)
	drv.add_child(_driver_head)

	var helm := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.135; hs.height = 0.26; hs.radial_segments = 14; hs.rings = 10
	hs.material = helm_mat
	helm.mesh = hs
	helm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_driver_head.add_child(helm)
	# GP Crimson Helmet Stripe + Iridium Tinted Visor
	_d_box(_driver_head, Vector3(0.0, 0.06, 0.0), Vector3(0.06, 0.16, 0.27), suit_red)
	_d_box(_driver_head, Vector3(0.0, 0.01, -0.11), Vector3(0.21, 0.08, 0.08), visor_mat)

	# Turning GP Butterfly Carbon Steering Wheel with RPM LED Strip!
	_driver_wheel = Node3D.new()
	_driver_wheel.position = Vector3(0.0, 0.22, -0.42)
	_driver_wheel.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
	drv.add_child(_driver_wheel)
	_d_box(_driver_wheel, Vector3(0.0, 0.0, 0.0), Vector3(0.28, 0.16, 0.03), carbon_m)
	var led_m := StandardMaterial3D.new()
	led_m.albedo_color = Color(0.18, 0.96, 0.42); led_m.emission_enabled = true; led_m.emission = Color(0.18, 0.96, 0.42); led_m.emission_energy_multiplier = 3.5
	_d_box(_driver_wheel, Vector3(0.0, 0.06, 0.02), Vector3(0.14, 0.02, 0.015), led_m)

func _d_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func set_license_plate(txt: String) -> void:
	_plate_text_saved = txt.strip_edges().to_upper().left(10)
	if _plate_text_saved.is_empty():
		_plate_text_saved = "APEX-01"
	if _plate_lbl and is_instance_valid(_plate_lbl):
		_plate_lbl.text = _plate_text_saved

func get_gear() -> int:
	if manual_transmission:
		return clampi(manual_gear, 1, 6)
	var kmh: float = absf(current_speed) * 3.6
	if kmh < 45.0: return 1
	if kmh < 95.0: return 2
	if kmh < 150.0: return 3
	if kmh < 205.0: return 4
	if kmh < 260.0: return 5
	return 6

func get_gear_label() -> String:
	if not can_drive or not controls_enabled:
		return "N"
	if current_speed < -0.5:
		return "R"
	if absf(current_speed) < 0.8 and throttle_input < 0.05:
		return "N"
	return str(get_gear())

func get_rpm_ratio() -> float:
	var kmh: float = absf(current_speed) * 3.6
	var g: int = get_gear()
	var g_min: float = float((g - 1) * 50)
	var g_max: float = float(g * 54)
	var band: float = clampf((kmh - g_min) / maxf(g_max - g_min, 1.0), 0.0, 1.0)
	return clampf(0.16 + band * 0.76 + (0.12 if is_nitro_active else 0.0), 0.12, 1.0)

func _update_per_wheel_skidmarks() -> void:
	var lay: bool = (is_drifting or (is_braking and absf(current_speed) > 22.0)) and _air_height <= 0.05
	var intensity: float = 0.92 if is_drifting else 0.65
	var pairs: Array = [[_skid_ray_rl, _skid_trail_rl, Vector3(-0.96, 0.02, 1.38)], [_skid_ray_rr, _skid_trail_rr, Vector3(0.96, 0.02, 1.38)]]
	for p in pairs:
		var ray: RayCast3D = p[0] as RayCast3D
		var trail: MeshInstance3D = p[1] as MeshInstance3D
		var loc_off: Vector3 = p[2] as Vector3
		if not trail:
			continue
		if not lay:
			if trail.has_method("end_stroke"):
				trail.call("end_stroke")
			continue
		var pt: Vector3 = to_global(loc_off)
		var nrm: Vector3 = Vector3.UP
		if ray and ray.is_colliding():
			pt = ray.get_collision_point()
			nrm = ray.get_collision_normal()
		if trail.has_method("add_point"):
			trail.call("add_point", pt, nrm, intensity)

func _update_3d_audio(delta: float, thr: float) -> void:
	var rpm: float = get_rpm_ratio()
	if _audio_engine_3d and _audio_engine_3d.stream != null:
		if not _audio_engine_3d.playing:
			_audio_engine_3d.play()
		var eng_on: bool = controls_enabled or thr > 0.05
		var target_pitch: float = lerpf(0.70, 2.20, rpm if controls_enabled and can_drive else clampf(0.20 + thr * 0.72, 0.0, 1.0))
		_audio_engine_3d.pitch_scale = lerpf(_audio_engine_3d.pitch_scale, target_pitch, clampf(delta * 8.0, 0.0, 1.0))
		var target_db: float = lerpf(-16.0, -7.0, clampf(thr, 0.0, 1.0)) if eng_on else -60.0
		_audio_engine_3d.volume_db = lerpf(_audio_engine_3d.volume_db, target_db, clampf(delta * 8.0, 0.0, 1.0))

	if _audio_skid_3d and _audio_skid_3d.stream != null:
		var skidding: bool = is_drifting or (is_braking and absf(current_speed) > 24.0)
		if skidding and not _audio_skid_3d.playing:
			_audio_skid_3d.play()
		var skid_db: float = -4.0 if is_drifting else (-10.0 if skidding else -40.0)
		_audio_skid_3d.volume_db = lerpf(_audio_skid_3d.volume_db, skid_db, clampf(delta * 10.0, 0.0, 1.0))
		_audio_skid_3d.pitch_scale = lerpf(0.88, 1.24, clampf(absf(current_speed) / maxf(max_speed, 1.0), 0.0, 1.0))
		if not skidding and _audio_skid_3d.playing and _audio_skid_3d.volume_db < -38.0:
			_audio_skid_3d.stop()

	if _audio_nitro_3d and _audio_nitro_3d.stream != null:
		if is_nitro_active and not _prev_nitro_3d:
			if _audio_nitro_start_3d and _audio_nitro_start_3d.stream != null:
				_audio_nitro_start_3d.play()
		_prev_nitro_3d = is_nitro_active
		if is_nitro_active and not _audio_nitro_3d.playing:
			_audio_nitro_3d.play()
		var n_db: float = -5.0 if is_nitro_active else -40.0
		_audio_nitro_3d.volume_db = lerpf(_audio_nitro_3d.volume_db, n_db, clampf(delta * (10.0 if is_nitro_active else 14.0), 0.0, 1.0))
		if not is_nitro_active and _audio_nitro_3d.playing and _audio_nitro_3d.volume_db < -38.0:
			_audio_nitro_3d.stop()

func _setup_tunnel_reverb_and_sparks() -> void:
	# 1. Eco acústico real en túneles sobre el bus Master (sin crear buses extra)
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		for ei in range(AudioServer.get_bus_effect_count(bus_idx)):
			var eff := AudioServer.get_bus_effect(bus_idx, ei)
			if eff is AudioEffectReverb:
				_tunnel_reverb = eff as AudioEffectReverb
				break
		if _tunnel_reverb == null:
			_tunnel_reverb = AudioEffectReverb.new()
			_tunnel_reverb.room_size = 0.72
			_tunnel_reverb.damping = 0.35
			_tunnel_reverb.wet = 0.0
			AudioServer.add_bus_effect(bus_idx, _tunnel_reverb)

	# 2. Chispas metálicas incandescentes estilo F1/NFS (estiradas por velocidad + degradado térmico blanco->oro->naranja->rojo!)
	_scrape_sparks = CPUParticles3D.new()
	_scrape_sparks.name = "WallScrapeSparks"
	_scrape_sparks.amount = 52
	_scrape_sparks.lifetime = 0.42
	_scrape_sparks.explosiveness = 0.15
	_scrape_sparks.randomness = 0.45
	_scrape_sparks.emitting = false
	_scrape_sparks.particle_flag_align_y = true
	_scrape_sparks.direction = Vector3(0.0, 0.28, 1.0)
	_scrape_sparks.spread = 22.0
	_scrape_sparks.initial_velocity_min = 16.0
	_scrape_sparks.initial_velocity_max = 34.0
	_scrape_sparks.gravity = Vector3(0.0, -24.0, 0.0)
	_scrape_sparks.scale_amount_min = 0.65
	_scrape_sparks.scale_amount_max = 1.35
	var spark_grad := Gradient.new()
	spark_grad.offsets = PackedFloat32Array([0.0, 0.22, 0.62, 1.0])
	spark_grad.colors = PackedColorArray([
		Color(1.0, 0.98, 0.88, 1.0),
		Color(1.0, 0.76, 0.22, 0.96),
		Color(1.0, 0.30, 0.04, 0.72),
		Color(0.45, 0.05, 0.0, 0.0),
	])
	_scrape_sparks.color_ramp = spark_grad

	# Textura procedural de chispa incandescente con núcleo blanco brillante y bordes suaves
	var simg := Image.create(16, 48, false, Image.FORMAT_RGBA8)
	for py in range(48):
		var vy: float = (float(py) / 47.0) * 2.0 - 1.0
		for px in range(16):
			var vx: float = (float(px) / 15.0) * 2.0 - 1.0
			var d_e: float = sqrt(vx * vx * 1.4 + vy * vy)
			var a_v: float = clampf(pow(maxf(0.0, 1.0 - d_e), 1.85), 0.0, 1.0)
			var core: float = clampf(pow(maxf(0.0, 1.0 - d_e * 1.6), 2.2), 0.0, 1.0)
			simg.set_pixel(px, py, Color(1.0, lerpf(0.72, 1.0, core), lerpf(0.28, 0.95, core), a_v))
	var stex := ImageTexture.create_from_image(simg)

	var qm := QuadMesh.new()
	qm.size = Vector2(0.09, 0.72)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.vertex_color_use_as_albedo = true
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.albedo_texture = stex
	qm.material = sm
	_scrape_sparks.mesh = qm
	add_child(_scrape_sparks)

	# 3. Aplicar personalización visual del Taller (neón inferior, alerón, pinzas, rines)
	apply_visual_customization()

func apply_visual_customization() -> void:
	var gc := get_node_or_null("/root/GameConfig")
	if not gc or not _car_root:
		return
	var ug_idx: int = int(gc.get("underglow_idx"))
	var ug_cols: Array[Color] = [
		Color.TRANSPARENT,
		Color(0.08, 0.92, 1.0),
		Color(1.0, 0.14, 0.68),
		Color(0.14, 1.0, 0.42),
		Color(1.0, 0.16, 0.16),
		Color(1.0, 0.80, 0.14),
	]
	var ug_col: Color = ug_cols[clampi(ug_idx, 0, ug_cols.size() - 1)]
	if _underglow_mi and is_instance_valid(_underglow_mi):
		_underglow_mi.queue_free()
		_underglow_mi = null
	if ug_idx > 0:
		_underglow_mi = MeshInstance3D.new()
		_underglow_mi.name = "NeonUnderglowHalo"
		var pm := PlaneMesh.new()
		pm.size = Vector2(2.65, 5.10)
		var um := StandardMaterial3D.new()
		um.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		um.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		um.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		um.albedo_color = Color(ug_col.r, ug_col.g, ug_col.b, 0.58)
		um.cull_mode = BaseMaterial3D.CULL_DISABLED
		pm.material = um
		_underglow_mi.mesh = pm
		_underglow_mi.position = Vector3(0.0, 0.08, 0.0)
		_underglow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_car_root.add_child(_underglow_mi)

	# Alerón trasero extra GT3 / Drag según spoiler_idx (0=Estándar, 1=GT3 Alto Carbono, 2=Limpio)
	var sp_idx: int = int(gc.get("spoiler_idx"))
	var old_sp := _car_root.get_node_or_null("CustomGT3Spoiler")
	if old_sp:
		old_sp.queue_free()
	if sp_idx == 1:
		var sp_root := Node3D.new()
		sp_root.name = "CustomGT3Spoiler"
		sp_root.position = Vector3(0.0, 1.08, 2.02)
		var carb := StandardMaterial3D.new()
		carb.albedo_color = Color(0.08, 0.09, 0.11); carb.roughness = 0.28; carb.metallic = 0.65
		var wing := MeshInstance3D.new()
		var wb := BoxMesh.new(); wb.size = Vector3(1.98, 0.08, 0.36); wb.material = carb
		wing.mesh = wb; wing.position = Vector3(0.0, 0.32, 0.0); wing.rotation_degrees = Vector3(10.0, 0.0, 0.0)
		sp_root.add_child(wing)
		for sx in [-0.62, 0.62]:
			var strut := MeshInstance3D.new()
			var sb := BoxMesh.new(); sb.size = Vector3(0.06, 0.34, 0.24); sb.material = carb
			strut.mesh = sb; strut.position = Vector3(sx, 0.16, 0.0)
			sp_root.add_child(strut)
		for ex in [-0.99, 0.99]:
			var endp := MeshInstance3D.new()
			var eb := BoxMesh.new(); eb.size = Vector3(0.05, 0.26, 0.44); eb.material = carb
			endp.mesh = eb; endp.position = Vector3(ex, 0.30, 0.0)
			sp_root.add_child(endp)
		_car_root.add_child(sp_root)

	# Acabado de rines (0=Negro Forjado, 1=Plata CNC, 2=Oro Racing, 3=Bronce)
	var rim_idx: int = int(gc.get("rim_idx"))
	var rim_cols: Array[Color] = [Color(0.14, 0.15, 0.18), Color(0.84, 0.87, 0.92), Color(0.92, 0.74, 0.22), Color(0.56, 0.38, 0.22)]
	var r_col: Color = rim_cols[clampi(rim_idx, 0, rim_cols.size() - 1)]
	for w in _wheels:
		if is_instance_valid(w):
			for ch in w.get_children():
				if ch is MeshInstance3D and ("Rim" in ch.name or "Spoke" in ch.name or "Hub" in ch.name):
					var m_dup := StandardMaterial3D.new()
					m_dup.albedo_color = r_col; m_dup.metallic = 0.88; m_dup.roughness = 0.22
					(ch as MeshInstance3D).material_override = m_dup
