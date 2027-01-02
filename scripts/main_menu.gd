extends Node3D
## Menú Principal 3D — Garaje Callejero con Fondo Fotográfico de Grafitis estilo Need for Speed
## - Diseño 100% adaptativo (Landscape y Portrait) con tipografía y botones GRANDES legibles en teléfono, itch.io y PC
## - Música urbana en bucle (epic_menu_music.ogg) con botón de sonido/silencio
## - 10 superdeportivos 3D reales (.glb) con acabados, calipers y alerones GT3 diferenciados
## - Actualización OTA Doble Ranura (A/B) con círculo giratorio profesional "ACTUALIZANDO"

const GRAFFITI_BG_PATH: String = "res://assets_pro/garage_graffiti_street.jpg"
const MENU_MUSIC_PATH: String = "res://audio/epic_menu_music.ogg"
const OTA_PATCH_URL: String = "https://github.com/UPTPC/olimpiadas-programacion-juegos-2-apex-labs/releases/download/v1.0.0/apex_patch.pck"

const TRACK_NAMES: Array[String] = [
	"01 · COSTA DORADA MIAMI",
	"02 · NEO DISTRITO TOKYO",
	"03 · RIVIERA MONACO GP",
	"04 · GRAN CAÑÓN RALLY",
	"05 · ALPES SUIZOS NIEVE",
	"06 · VOLCÁN INFERNO",
	"07 · SAHARA DUNAS 4x4",
	"08 · SELVA TROPICAL",
	"09 · AUTOBAHN VELOCIDAD",
	"10 · GLACIAR ÁRTICO",
	"11 · CIRCUIT DUBAI GP",
	"12 · CAÑÓN NOCTURNO",
	"13 · PUERTO INDUSTRIAL",
	"14 · VALLE DE SAKURA",
	"15 · CYBER 2099 NEON",
	"16 · BOSQUE ROJO OTOÑO",
	"17 · SALAR DE UYUNI",
	"18 · ACANTILADO COSTERO",
	"19 · RUTA 66 DESIERTO",
	"20 · TUNDRA HIELO RALLY",
	"21 · GIZA PIRÁMIDES 4x4",
	"22 · RÍO SELVA COSTERA",
	"23 · ESTADIO SILVERSTONE",
	"24 · CUMBRE TITANIO NIEVE",
	"25 · LE MANS 24H GP",
	"26 · SELVA AMAZONAS",
	"27 · TEMPLO MAYA SELVA",
]

const TRACK_BIOMES: Array[String] = [
	"URBANO",   # 01 Costa Dorada Miami
	"URBANO",   # 02 Neo Distrito Tokyo
	"URBANO",   # 03 Riviera Monaco GP
	"DESIERTO", # 04 Gran Cañón Rally
	"NIEVE",    # 05 Alpes Suizos Nieve
	"DESIERTO", # 06 Volcán Inferno
	"DESIERTO", # 07 Sahara Dunas 4x4
	"SELVA",    # 08 Selva Tropical
	"URBANO",   # 09 Autobahn Velocidad
	"NIEVE",    # 10 Glaciar Ártico
	"URBANO",   # 11 Circuit Dubai GP
	"DESIERTO", # 12 Cañón Nocturno
	"URBANO",   # 13 Puerto Industrial
	"SELVA",    # 14 Valle de Sakura
	"URBANO",   # 15 Cyber 2099 Neon
	"RALLY",    # 16 Bosque Rojo Otoño
	"NIEVE",    # 17 Salar de Uyuni
	"NIEVE",    # 18 Acantilado Costero
	"DESIERTO", # 19 Ruta 66 Desierto
	"NIEVE",    # 20 Tundra Hielo Rally
	"DESIERTO", # 21 Giza Pirámides 4x4
	"SELVA",    # 22 Río Selva Costera
	"URBANO",   # 23 Estadio Silverstone
	"NIEVE",    # 24 Cumbre Titanio Nieve
	"URBANO",   # 25 Le Mans 24H GP
	"SELVA",    # 26 Selva Amazonas
	"SELVA",    # 27 Templo Maya Selva
]

const BIOME_COLORS: Dictionary = {
	"TODAS":    Color(0.74, 0.80, 0.88),
	"URBANO":   Color(0.32, 0.58, 0.86),
	"DESIERTO": Color(0.84, 0.54, 0.24),
	"SELVA":    Color(0.24, 0.66, 0.42),
	"NIEVE":    Color(0.64, 0.78, 0.90),
	"RALLY":    Color(0.76, 0.44, 0.24),
}

const PAINT_SWATCHES: Array[Dictionary] = [
	{"name": "Rosso Corsa", "color": Color(0.72, 0.06, 0.07)},
	{"name": "Blu Corsa", "color": Color(0.07, 0.28, 0.68)},
	{"name": "Obsidian Carbon", "color": Color(0.06, 0.065, 0.08)},
	{"name": "Bianco Fuji", "color": Color(0.88, 0.89, 0.91)},
	{"name": "Giallo Modena", "color": Color(0.88, 0.68, 0.08)},
	{"name": "British Racing", "color": Color(0.05, 0.28, 0.16)},
	{"name": "Papaya Spark", "color": Color(0.86, 0.32, 0.05)},
	{"name": "Viola Midnight", "color": Color(0.28, 0.08, 0.44)},
]

const CAR_TRIMS: Array[Dictionary] = [
	{"glb": 0, "wing": true,  "caliper": Color(0.96, 0.14, 0.12), "scale": Vector3(1.15, 1.15, 1.15), "rough": 0.11, "metal": 0.82},
	{"glb": 1, "wing": false, "caliper": Color(1.00, 0.76, 0.10), "scale": Vector3(1.18, 1.12, 1.20), "rough": 0.09, "metal": 0.86},
	{"glb": 1, "wing": true,  "caliper": Color(0.18, 0.92, 1.00), "scale": Vector3(1.16, 1.08, 1.22), "rough": 0.08, "metal": 0.90},
	{"glb": 0, "wing": false, "caliper": Color(0.98, 0.84, 0.12), "scale": Vector3(1.14, 1.16, 1.12), "rough": 0.12, "metal": 0.78},
	{"glb": 0, "wing": false, "caliper": Color(0.98, 0.44, 0.08), "scale": Vector3(1.20, 1.24, 1.16), "rough": 0.18, "metal": 0.65},
	{"glb": 1, "wing": true,  "caliper": Color(0.96, 0.10, 0.16), "scale": Vector3(1.22, 1.04, 1.26), "rough": 0.07, "metal": 0.92},
	{"glb": 1, "wing": true,  "caliper": Color(0.22, 0.98, 0.56), "scale": Vector3(1.20, 1.06, 1.28), "rough": 0.09, "metal": 0.88},
	{"glb": 0, "wing": false, "caliper": Color(0.18, 0.96, 1.00), "scale": Vector3(1.18, 1.10, 1.20), "rough": 0.06, "metal": 0.94},
	{"glb": 0, "wing": true,  "caliper": Color(0.98, 0.22, 0.78), "scale": Vector3(1.24, 1.14, 1.14), "rough": 0.12, "metal": 0.80},
	{"glb": 1, "wing": true,  "caliper": Color(0.24, 0.64, 1.00), "scale": Vector3(1.22, 1.12, 1.24), "rough": 0.06, "metal": 0.96},
]

@onready var _car_pivot: Node3D = $CarPivot
@onready var _cam_pivot: Node3D = $CameraPivot
@onready var _camera: Camera3D = $CameraPivot/Camera3D
@onready var _world_env: WorldEnvironment = $WorldEnvironment

var _preview_car: Node3D = null
var _preview_paint_mat: Material = null
var _target_car_yaw: float = 0.58
var _current_car_yaw: float = 0.58
var _dragging: bool = false
var _last_mouse_x: float = 0.0

var _ui_layer: CanvasLayer = null
var _top_panel: PanelContainer = null
var _paint_panel: PanelContainer = null
var _money_lbl: Label = null
var _record_lbl: Label = null
var _pilot_lbl: Label = null
var _car_name_lbl: Label = null
var _car_price_lbl: Label = null
var _bar_speed: ProgressBar = null
var _bar_accel: ProgressBar = null
var _bar_nitro: ProgressBar = null
var _start_btn: Button = null
var _track_lbl: Label = null
var _diff_btns: Dictionary = {}
var _paint_btns: Array[Button] = []
var _paint_name_lbl: Label = null
var _track_modal: ColorRect = null
var _track_grid: GridContainer = null
var _track_filter: String = "TODAS"
var _track_filter_btns: Dictionary = {}
var _profile_modal: ColorRect = null
var _profile_input: LineEdit = null
var _profile_stats_lbl: Label = null
var _ui_sfx: AudioStreamPlayer = null
var _mute_btn: Button = null
var _ota_btn: Button = null
var _music_player: AudioStreamPlayer = null
var _music_muted: bool = false
var _ota_http: HTTPRequest = null
var _ota_running: bool = false
var _ota_overlay: Control = null
var _ota_restart_modal: ColorRect = null
var _ota_spinner_angle: float = 0.0
var _ota_pct: int = 0
var _ota_title: String = "ACTUALIZANDO"
var _ota_sub: String = "Conectando con el servidor..."
var _ota_target_slot: String = "a"
var _ota_target_path: String = "user://apex_patch_a.pck"
var _is_loading_scene: bool = false
var _last_is_portrait: bool = false

func _ready() -> void:
	get_tree().paused = false
	_configure_environment()
	_build_graffiti_street_backdrop()
	_setup_menu_music()
	_build_menu_ui()
	_spawn_preview_car()
	_refresh_ui()
	_check_legacy_free_apk_block()
	if get_viewport():
		get_viewport().size_changed.connect(_on_viewport_resized)

func _on_viewport_resized() -> void:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var now_portrait: bool = vs.y > vs.x * 1.05
	if now_portrait != _last_is_portrait:
		_build_menu_ui()
		_refresh_ui()
		_check_legacy_free_apk_block()

func _check_legacy_free_apk_block() -> void:
	# Bloqueo oficial para APKs gratuitas antiguas al actualizar por OTA (NO afecta ULTRA pagada, PC ni Web Demo!)
	if not (OS.has_feature("android") and not OS.has_feature("ultra_edition")):
		return
	if not _ui_layer:
		return
	if _ui_layer.get_node_or_null("LegacyFreeBlockedOverlay") != null:
		return
	if _music_player:
		_music_player.stop()
	var ov := ColorRect.new()
	ov.name = "LegacyFreeBlockedOverlay"
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.color = Color(0.02, 0.025, 0.04, 0.96)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui_layer.add_child(ov)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	card.add_theme_stylebox_override("panel", AAATypography.make_luxury_panel(AAATypography.COL_ACCENT_RED, 14, 28, 24))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var ttl := Label.new()
	ttl.text = "🔒 VERSIÓN GRATUITA FINALIZADA"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_size_override("font_size", 28)
	ttl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30))
	vb.add_child(ttl)

	var msg := Label.new()
	msg.text = "Esta edición gratuita de prueba de APEX VELOCITY: GRAND PRIX ha sido descontinuada.\n\nObtén la EDICIÓN ULTRA OFICIAL (27 circuitos, 10 superdeportivos 3D, 5 modos — Android ULTRA + PC Windows ULTRA) por un único pago de $3.99 USD en APEX LABS:"
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_font_size_override("font_size", 18)
	msg.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	vb.add_child(msg)

	var buy_cta := Button.new()
	buy_cta.text = "💳  COMPRAR EDICIÓN ULTRA ($3.99 USD)"
	buy_cta.custom_minimum_size = Vector2(0, 58)
	buy_cta.add_theme_font_size_override("font_size", 20)
	AAATypography.style_luxury_button(buy_cta, AAATypography.COL_ACCENT_RED, true, 8)
	buy_cta.pressed.connect(func():
		var g := _get_gc()
		if g and g.has_method("open_full_store_page"):
			g.call("open_full_store_page")
		else:
			OS.shell_open("https://apex-labs.itch.io/apex-velocity-grand-prix")
	)
	vb.add_child(buy_cta)

	var demo_cta := Button.new()
	demo_cta.text = "🎮  PROBAR DEMO GRATIS EN NAVEGADOR"
	demo_cta.custom_minimum_size = Vector2(0, 48)
	demo_cta.add_theme_font_size_override("font_size", 17)
	AAATypography.style_luxury_button(demo_cta, Color(0.24, 0.86, 0.62), false, 8)
	demo_cta.pressed.connect(func():
		OS.shell_open("https://apex-labs.itch.io/apex-velocity-grand-prix")
	)
	vb.add_child(demo_cta)

	var exit_b := _make_top_util_btn("SALIR", AAATypography.COL_HAIRLINE, func(): get_tree().quit(), 160.0)
	vb.add_child(exit_b)

func _setup_menu_music() -> void:
	_setup_ui_click_sfx()
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "GarageMusic"
	_music_player.volume_db = -9.0
	add_child(_music_player)
	if ResourceLoader.exists(MENU_MUSIC_PATH):
		var st := load(MENU_MUSIC_PATH) as AudioStream
		if st:
			_music_player.stream = st.duplicate(true)
			_music_player.finished.connect(func():
				if _music_player and not _music_muted:
					_music_player.play()
			)
			_music_player.play()

func _setup_ui_click_sfx() -> void:
	_ui_sfx = AudioStreamPlayer.new()
	_ui_sfx.name = "UIClickSFX"
	_ui_sfx.volume_db = -10.0
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var n_samp: int = 1320
	var pcm := PackedByteArray()
	pcm.resize(n_samp * 2)
	for i in range(n_samp):
		var t: float = float(i) / 22050.0
		var env: float = exp(-t * 58.0)
		var s: float = sin(TAU * (880.0 + 420.0 * env) * t) * env * 0.45
		var v: int = clampi(int(s * 32767.0), -32768, 32767)
		pcm[i * 2] = v & 0xFF
		pcm[i * 2 + 1] = (v >> 8) & 0xFF
	wav.data = pcm
	_ui_sfx.stream = wav
	add_child(_ui_sfx)

func _play_ui_click(pitch: float = 1.0) -> void:
	if _ui_sfx and not _music_muted:
		_ui_sfx.pitch_scale = pitch
		_ui_sfx.play()

func _exit_tree() -> void:
	if _music_player:
		_music_player.stop()

func _toggle_music_mute() -> void:
	_music_muted = not _music_muted
	if _music_player:
		_music_player.stream_paused = _music_muted
	if _mute_btn:
		_mute_btn.text = "SONIDO: OFF" if _music_muted else "SONIDO: ON"

func _configure_environment() -> void:
	if _camera:
		# Telephoto automotive photography lens (40° FOV, low dramatic angle like Gran Turismo 7 / Porsche Showroom!)
		_camera.fov = 40.0
		_camera.position = Vector3(0.0, 1.48, 5.75)
		_camera.look_at(Vector3(0.0, 0.72, 0.0), Vector3.UP)
	if not _world_env or not _world_env.environment:
		return
	var env: Environment = _world_env.environment
	var is_pc: bool = not OS.has_feature("web") and not OS.has_feature("android")
	var is_ultra_gfx: bool = OS.has_feature("ultra_edition") or is_pc
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.032, 0.036, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.80, 0.88)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if is_pc else Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = is_ultra_gfx
	env.glow_hdr_threshold = 1.15
	env.glow_intensity = 0.45
	env.glow_bloom = 0.12
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.96
	env.ssr_enabled = is_pc
	env.ssao_enabled = is_pc
	var rp := get_node_or_null("GarageReflectionProbe") as ReflectionProbe
	if rp:
		rp.update_mode = ReflectionProbe.UPDATE_ONCE
		rp.visible = true

func _build_graffiti_street_backdrop() -> void:
	# =========================================================================
	# SHOWROOM 3D ARQUITECTÓNICO DE LUJO (ESTILO GRAN TURISMO 7 / FORZA)
	# Adiós telón 2D de grafiti: estudio fotográfico 3D real con luces LED de techo!
	# =========================================================================
	# 1. Piso amplio de concreto pulido oscuro satinado (refleja el auto y las luces LED)
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "StudioConcreteFloor"
	var fp := PlaneMesh.new()
	fp.size = Vector2(46.0, 46.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.045, 0.050, 0.060)
	fmat.metallic = 0.30
	fmat.roughness = 0.22
	fp.material = fmat
	floor_mi.mesh = fp
	floor_mi.position = Vector3(0.0, 0.0, 0.0)
	add_child(floor_mi)

	# 2. Plataforma giratoria minimalista de acero cepillado oscuro bajo el superdeportivo
	var pad := MeshInstance3D.new()
	pad.name = "StudioTurntable"
	var cm := CylinderMesh.new()
	cm.top_radius = 3.35
	cm.bottom_radius = 3.50
	cm.height = 0.045
	cm.radial_segments = 48
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.068, 0.074, 0.086)
	pmat.metallic = 0.55
	pmat.roughness = 0.16
	cm.material = pmat
	pad.mesh = cm
	pad.position = Vector3(0.0, 0.022, 0.0)
	add_child(pad)

	# Aro luminoso sutil blanco platino alrededor de la plataforma
	var ring_mi := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 3.44
	rm.outer_radius = 3.50
	rm.rings = 48
	rm.ring_segments = 12
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.92, 0.94, 0.98)
	rmat.emission_enabled = true
	rmat.emission = Color(0.85, 0.90, 0.98)
	rmat.emission_energy_multiplier = 1.6
	rm.material = rmat
	ring_mi.mesh = rm
	ring_mi.position = Vector3(0.0, 0.03, 0.0)
	add_child(ring_mi)

	# 3. Paredes arquitectónicas oscuras de estudio (concreto grafito mate + columnas verticales)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.052, 0.056, 0.068)
	wall_mat.roughness = 0.84
	wall_mat.metallic = 0.08

	var back_wall := MeshInstance3D.new()
	var bwm := BoxMesh.new()
	bwm.size = Vector3(34.0, 12.0, 0.5)
	bwm.material = wall_mat
	back_wall.mesh = bwm
	back_wall.position = Vector3(0.0, 6.0, -9.8)
	add_child(back_wall)

	var slit_mat := StandardMaterial3D.new()
	slit_mat.albedo_color = Color(0.96, 0.97, 1.0)
	slit_mat.emission_enabled = true
	slit_mat.emission = Color(0.90, 0.94, 1.0)
	slit_mat.emission_energy_multiplier = 2.6

	for px in [-9.0, -4.5, 4.5, 9.0]:
		var pil := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.95, 11.5, 0.85)
		pm.material = wall_mat
		pil.mesh = pm
		pil.position = Vector3(float(px), 5.75, -9.2)
		add_child(pil)

		var slit := MeshInstance3D.new()
		var sm_box := BoxMesh.new()
		sm_box.size = Vector3(0.07, 8.8, 0.06)
		sm_box.material = slit_mat
		slit.mesh = sm_box
		slit.position = Vector3(float(px), 4.8, -8.74)
		add_child(slit)

	# 4. Paneles LED Softbox de techo (reflejan tiras de luz fotográficas reales sobre el capó!)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(1.0, 1.0, 1.0)
	led_mat.emission_enabled = true
	led_mat.emission = Color(0.96, 0.98, 1.0)
	led_mat.emission_energy_multiplier = 4.5

	for lx in [-2.6, 0.0, 2.6]:
		var softbox := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.55, 0.08, 7.6)
		sbm.material = led_mat
		softbox.mesh = sbm
		softbox.position = Vector3(float(lx), 4.45, 0.0)
		add_child(softbox)

	# 5. Iluminación fotográfica automotriz de 3 puntos (Key champaña cálido + Rim acero azulado + AgX!)
	if _world_env and _world_env.environment:
		_world_env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
		_world_env.environment.tonemap_exposure = 1.04
		_world_env.environment.adjustment_enabled = true
		_world_env.environment.adjustment_brightness = 1.00
		_world_env.environment.adjustment_contrast = 1.06
		_world_env.environment.adjustment_saturation = 1.02
	var key_l := SpotLight3D.new()
	key_l.position = Vector3(2.8, 5.2, 4.4)
	key_l.light_color = Color(1.0, 0.96, 0.90)
	key_l.light_energy = 7.8
	key_l.spot_range = 18.0
	key_l.spot_angle = 48.0
	key_l.shadow_enabled = not OS.has_feature("web")
	if OS.has_feature("web"):
		var wvp := get_viewport()
		if wvp:
			wvp.msaa_3d = Viewport.MSAA_2X
			wvp.scaling_3d_scale = 1.0
	add_child(key_l)
	key_l.look_at(Vector3(0.0, 0.65, 0.0), Vector3.UP)

	var rim_l := SpotLight3D.new()
	rim_l.position = Vector3(-4.2, 3.4, -4.2)
	rim_l.light_color = Color(0.74, 0.86, 1.0)
	rim_l.light_energy = 5.6
	rim_l.spot_range = 16.0
	rim_l.spot_angle = 52.0
	add_child(rim_l)
	rim_l.look_at(Vector3(0.0, 0.75, 0.0), Vector3.UP)

func _get_gc() -> Node:
	return get_node_or_null("/root/GameConfig")

func _get_saved_pilot_name() -> String:
	var cfg := ConfigFile.new()
	if cfg.load("user://apex_profile.cfg") == OK:
		var pn: String = str(cfg.get_value("profile", "driver_name", "PILOTO-01")).strip_edges()
		if not pn.is_empty():
			return pn.to_upper()
	return "PILOTO-01"

func _attach_gt3_wing(parent: Node3D, accent_col: Color) -> void:
	var w_root := Node3D.new()
	w_root.name = "TrimGT3Wing"
	w_root.position = Vector3(0.0, 0.94, 1.98)
	parent.add_child(w_root)

	var carbon := StandardMaterial3D.new()
	carbon.albedo_color = Color(0.07, 0.08, 0.10)
	carbon.metallic = 0.55; carbon.roughness = 0.22; carbon.clearcoat_enabled = true; carbon.clearcoat = 0.85
	var acc := StandardMaterial3D.new()
	acc.albedo_color = accent_col; acc.metallic = 0.65; acc.roughness = 0.18

	var blade := MeshInstance3D.new()
	var bbm := BoxMesh.new(); bbm.size = Vector3(1.88, 0.045, 0.32); bbm.material = carbon
	blade.mesh = bbm; blade.position = Vector3(0.0, 0.24, 0.06); blade.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
	w_root.add_child(blade)

	for sx in [-0.46, 0.46]:
		var strut := MeshInstance3D.new()
		var sbm := BoxMesh.new(); sbm.size = Vector3(0.045, 0.32, 0.16); sbm.material = carbon
		strut.mesh = sbm; strut.position = Vector3(float(sx), 0.08, -0.02); strut.rotation_degrees = Vector3(14.0, 0.0, 0.0)
		w_root.add_child(strut)
	for ex in [-0.94, 0.94]:
		var ep := MeshInstance3D.new()
		var ebm := BoxMesh.new(); ebm.size = Vector3(0.03, 0.22, 0.38); ebm.material = acc
		ep.mesh = ebm; ep.position = Vector3(float(ex), 0.22, 0.06)
		w_root.add_child(ep)

func _spawn_preview_car() -> void:
	if not _car_pivot:
		return
	for ch in _car_pivot.get_children():
		ch.queue_free()
	_preview_car = null
	_preview_paint_mat = null

	var gc := _get_gc()
	var col: Color = Color(0.85, 0.10, 0.10)
	var car_idx: int = 0
	var style_idx: int = 0
	if gc:
		col = gc.get("selected_car_color") as Color
		car_idx = clampi(int(gc.get("selected_car_index")), 0, CAR_TRIMS.size() - 1)
		var car_d: Dictionary = gc.call("get_selected_car") as Dictionary
		style_idx = int(car_d.get("car_style", 0))

	var trim: Dictionary = CAR_TRIMS[car_idx]
	var rcf := load("res://real_car_factory.gd")
	var loaded_real: bool = false
	if rcf:
		var real_parts: Dictionary = rcf.build_real_supercar(_car_pivot, col, int(trim["glb"]), trim["caliper"] as Color, true)
		if not real_parts.is_empty():
			_preview_car = real_parts.get("root", null) as Node3D
			_preview_paint_mat = real_parts.get("paint_mat", null) as Material
			if _preview_paint_mat is StandardMaterial3D:
				var pm := _preview_paint_mat as StandardMaterial3D
				pm.metallic = float(trim["metal"])
				pm.roughness = float(trim["rough"])
			if _preview_car:
				_preview_car.position = Vector3(0.0, 0.04, 0.0)
				_preview_car.scale = trim["scale"] as Vector3
				if bool(trim["wing"]):
					_attach_gt3_wing(_preview_car, trim["caliper"] as Color)
				loaded_real = true

	if not loaded_real:
		var sb := load("res://supercar_mesh.gd")
		if sb:
			var is_lite: bool = OS.has_feature("web") or OS.has_feature("android")
			var parts: Dictionary = sb.build_supercar(_car_pivot, col, false, style_idx, false, is_lite)
			_preview_car = parts.get("root", null) as Node3D
			_preview_paint_mat = parts.get("paint_mat", null) as Material
			if _preview_car:
				_preview_car.position = Vector3(0.0, 0.04, 0.0)
				_preview_car.scale = _preview_car.scale * 1.12
	_apply_showroom_visual_mods()

func _apply_preview_color(col: Color) -> void:
	_play_ui_click(1.12)
	var gc := _get_gc()
	if gc:
		gc.set("selected_car_color", col)
		if gc.has_method("save_data"):
			gc.call("save_data")
	if _preview_paint_mat is StandardMaterial3D:
		(_preview_paint_mat as StandardMaterial3D).albedo_color = col
	elif _preview_paint_mat is ShaderMaterial:
		(_preview_paint_mat as ShaderMaterial).set_shader_parameter("paint_color", col)
	_refresh_paint_selection()

func _refresh_paint_selection() -> void:
	var gc := _get_gc()
	var active_col: Color = gc.get("selected_car_color") as Color if gc else Color(0.85, 0.10, 0.10)
	var best_idx: int = 0
	var best_d: float = 999.0
	for i in range(PAINT_SWATCHES.size()):
		var c: Color = PAINT_SWATCHES[i]["color"] as Color
		var d: float = absf(c.r - active_col.r) + absf(c.g - active_col.g) + absf(c.b - active_col.b)
		if d < best_d:
			best_d = d
			best_idx = i
	if _paint_name_lbl:
		_paint_name_lbl.text = "PINTURA: %s" % str(PAINT_SWATCHES[best_idx]["name"])
	for i in range(_paint_btns.size()):
		var b: Button = _paint_btns[i]
		var c: Color = PAINT_SWATCHES[i]["color"] as Color
		var is_sel: bool = (i == best_idx)
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = c
		bsb.border_color = Color(0.24, 0.96, 1.0, 1.0) if is_sel else Color(1.0, 1.0, 1.0, 0.55)
		bsb.set_border_width_all(5 if is_sel else 2)
		bsb.set_corner_radius_all(10)
		b.add_theme_stylebox_override("normal", bsb)
		b.add_theme_stylebox_override("hover", bsb)
		b.add_theme_stylebox_override("pressed", bsb)

func _input(event: InputEvent) -> void:
	if (_ota_overlay and _ota_overlay.visible) or (_ota_restart_modal and _ota_restart_modal.visible) or (_track_modal and _track_modal.visible) or (_profile_modal and _profile_modal.visible):
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var vp_size := get_viewport().get_visible_rect().size
				var top_lim: float = _top_panel.size.y + 24.0 if _top_panel else 300.0
				if mb.position.y > top_lim and mb.position.y < vp_size.y - 120.0:
					_dragging = true
					_last_mouse_x = mb.position.x
			else:
				_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var dx: float = mm.position.x - _last_mouse_x
		_last_mouse_x = mm.position.x
		_target_car_yaw += dx * 0.010

func _process(delta: float) -> void:
	if not _dragging:
		_target_car_yaw += delta * 0.28
	_current_car_yaw = lerpf(_current_car_yaw, _target_car_yaw, clampf(delta * 7.5, 0.0, 1.0))
	if _car_pivot:
		_car_pivot.rotation.y = _current_car_yaw
	if _ota_overlay and _ota_overlay.visible:
		_ota_spinner_angle = fmod(_ota_spinner_angle + delta * 4.8, TAU)
		if _ota_running and _ota_http:
			var dl: int = _ota_http.get_downloaded_bytes()
			var tot: int = _ota_http.get_body_size()
			if tot > 0:
				_ota_pct = clampi(int((float(dl) / float(tot)) * 100.0), 0, 99)
				_ota_sub = "Descargando v5.1.0...  %d%%  (%.1f / %.1f MB)" % [_ota_pct, float(dl) / 1048576.0, float(tot) / 1048576.0]
			elif dl > 0:
				_ota_sub = "Descargando v5.1.0...  %.1f MB" % (float(dl) / 1048576.0)
		_ota_overlay.queue_redraw()

func _make_panel_sb(border_col: Color = Color(0.22, 0.86, 1.0, 0.78), radius: int = 16, pad_h: int = 20, pad_v: int = 14) -> StyleBoxFlat:
	return AAATypography.make_luxury_panel(border_col, radius, pad_h, pad_v)

func _make_top_util_btn(txt: String, col: Color, cb: Callable, min_w: float = 130.0) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(min_w, 48)
	b.add_theme_font_size_override("font_size", 20)
	AAATypography.style_luxury_button(b, col, false, 10)
	b.pressed.connect(cb)
	return b

func _build_menu_ui() -> void:
	if _ui_layer and is_instance_valid(_ui_layer):
		_ui_layer.queue_free()
	_diff_btns.clear()
	_paint_btns.clear()
	_track_filter_btns.clear()

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "MenuUI"
	add_child(_ui_layer)

	var vs: Vector2 = get_viewport().get_visible_rect().size
	var is_portrait: bool = vs.y > vs.x * 1.05
	_last_is_portrait = is_portrait

	# =========================================================================
	# MENÚ PRINCIPAL DESPLEGADO ARRIBA (GRANDE, CLARO Y 100% ADAPTATIVO!)
	# =========================================================================
	_top_panel = PanelContainer.new()
	_top_panel.name = "TopGarageMenu"
	_top_panel.theme = AAATypography.build_aaa_theme()
	_top_panel.anchor_left = 0.0
	_top_panel.anchor_right = 1.0
	_top_panel.anchor_top = 0.0
	_top_panel.anchor_bottom = 0.0
	_top_panel.offset_left = 18.0
	_top_panel.offset_right = -18.0
	_top_panel.offset_top = 14.0
	_top_panel.add_theme_stylebox_override("panel", _make_panel_sb(Color(0.22, 0.86, 1.0, 0.82), 18, 22, 16))
	_ui_layer.add_child(_top_panel)

	var top_vb := VBoxContainer.new()
	top_vb.add_theme_constant_override("separation", 14)
	_top_panel.add_child(top_vb)

	# --- FILA 1: TÍTULO GRANDE + PILOTO + SALDO + RÉCORD + BOTONES (HFlowContainer 100% RESPONSIVE!) ---
	var hdr_hb := HFlowContainer.new()
	hdr_hb.add_theme_constant_override("h_separation", 14)
	hdr_hb.add_theme_constant_override("v_separation", 10)
	top_vb.add_child(hdr_hb)

	var t_lbl := Label.new()
	var gc_hdr := _get_gc()
	var is_demo_hdr: bool = (gc_hdr != null and gc_hdr.has_method("is_demo_build") and bool(gc_hdr.call("is_demo_build")))
	var is_ultra_lbl: bool = OS.has_feature("ultra_edition") or (not OS.has_feature("web") and not OS.has_feature("android"))
	const MENU_BUILD_VERSION: String = "23.0.0"
	t_lbl.text = ("APEX VELOCITY · v" + MENU_BUILD_VERSION + " DEMO") if is_demo_hdr else (("APEX VELOCITY · v" + MENU_BUILD_VERSION + " ULTRA") if is_ultra_lbl else ("APEX VELOCITY · v" + MENU_BUILD_VERSION))
	t_lbl.add_theme_font_override("font", AAATypography.get_title_font())
	t_lbl.add_theme_font_size_override("font_size", 28)
	t_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	t_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.70))
	t_lbl.add_theme_constant_override("outline_size", 2)
	hdr_hb.add_child(t_lbl)

	_pilot_lbl = Label.new()
	_pilot_lbl.text = "PILOTO: %s" % _get_saved_pilot_name()
	_pilot_lbl.add_theme_font_size_override("font_size", 20)
	_pilot_lbl.add_theme_color_override("font_color", AAATypography.COL_TEXT_MUTED)
	hdr_hb.add_child(_pilot_lbl)

	_money_lbl = Label.new()
	_money_lbl.text = "$ 0"
	_money_lbl.add_theme_font_size_override("font_size", 24)
	_money_lbl.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99))
	hdr_hb.add_child(_money_lbl)

	_record_lbl = Label.new()
	_record_lbl.text = "RÉCORD: --:--.--"
	_record_lbl.add_theme_font_size_override("font_size", 19)
	_record_lbl.add_theme_color_override("font_color", AAATypography.COL_TEXT_MUTED)
	hdr_hb.add_child(_record_lbl)

	_mute_btn = _make_top_util_btn("SONIDO: OFF" if _music_muted else "SONIDO: ON", AAATypography.COL_HAIRLINE, _toggle_music_mute, 140.0)
	hdr_hb.add_child(_mute_btn)

	var prof_btn := _make_top_util_btn("PERFIL", AAATypography.COL_HAIRLINE, _open_profile_modal, 104.0)
	hdr_hb.add_child(prof_btn)

	var full_btn := _make_top_util_btn("TALLER", AAATypography.COL_HAIRLINE, _open_tuning_modal, 108.0)
	hdr_hb.add_child(full_btn)

	var rank_btn := _make_top_util_btn("TOP / LOGROS", AAATypography.COL_HAIRLINE, _open_ranking_modal, 146.0)
	hdr_hb.add_child(rank_btn)

	if is_demo_hdr:
		var buy_btn := _make_top_util_btn("⭐ FULL / ULTRA ($3.99)", Color(0.98, 0.78, 0.22), _open_buy_full_modal, 210.0)
		hdr_hb.add_child(buy_btn)
		var lm_hdr := get_node_or_null("/root/LicenseManager")
		if not OS.has_feature("web") and lm_hdr and lm_hdr.has_method("is_enforcement_active") and bool(lm_hdr.call("is_enforcement_active")):
			var act_btn := _make_top_util_btn("🔑 ACTIVAR LICENCIA", Color(0.28, 0.94, 0.62), _open_license_modal, 195.0)
			hdr_hb.add_child(act_btn)

	if not OS.has_feature("web"):
		var quit_btn := _make_top_util_btn("SALIR", AAATypography.COL_ACCENT_RED, func(): get_tree().quit(), 98.0)
		hdr_hb.add_child(quit_btn)

	# --- CONTENEDOR PRINCIPAL ADAPTATIVO (4 COLUMNAS EN HORIZONTAL / 2 FILAS EN VERTICAL) ---
	var main_grid := GridContainer.new()
	main_grid.columns = 2 if is_portrait else 4
	main_grid.add_theme_constant_override("h_separation", 22)
	main_grid.add_theme_constant_override("v_separation", 14)
	top_vb.add_child(main_grid)

	# COL 1: SELECTOR GRANDE DE CARRO
	var col_car := VBoxContainer.new()
	col_car.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_car.alignment = BoxContainer.ALIGNMENT_CENTER
	col_car.add_theme_constant_override("separation", 6)
	main_grid.add_child(col_car)

	var car_hb := HBoxContainer.new()
	car_hb.add_theme_constant_override("separation", 12)
	col_car.add_child(car_hb)

	car_hb.add_child(_make_big_arrow_btn("<", func(): _cycle_car(-1), Vector2(54, 58)))

	var car_txt_vb := VBoxContainer.new()
	car_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	car_txt_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	car_hb.add_child(car_txt_vb)

	_car_name_lbl = Label.new()
	_car_name_lbl.text = "APEX GT3 · Street Tuner"
	_car_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_car_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_car_name_lbl.add_theme_font_size_override("font_size", 24)
	_car_name_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	car_txt_vb.add_child(_car_name_lbl)

	_car_price_lbl = Label.new()
	_car_price_lbl.text = "EN TU GARAJE · LISTO"
	_car_price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_car_price_lbl.add_theme_font_size_override("font_size", 17)
	_car_price_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 0.58))
	car_txt_vb.add_child(_car_price_lbl)

	car_hb.add_child(_make_big_arrow_btn(">", func(): _cycle_car(1), Vector2(54, 58)))

	# COL 2: ESTADÍSTICAS GRANDES Y LEGIBLES
	var col_stats := VBoxContainer.new()
	col_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_stats.alignment = BoxContainer.ALIGNMENT_CENTER
	col_stats.add_theme_constant_override("separation", 8)
	main_grid.add_child(col_stats)

	_bar_speed = _add_stat_bar(col_stats, "VELOCIDAD", Color(0.92, 0.94, 0.97))
	_bar_accel = _add_stat_bar(col_stats, "ACELERACIÓN", Color(0.86, 0.14, 0.18))
	_bar_nitro = _add_stat_bar(col_stats, "NITRO", Color(0.72, 0.76, 0.82))

	# COL 3: CIRCUITO (27 PISTAS) + DIFICULTAD IA GRANDE
	var col_track := VBoxContainer.new()
	col_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_track.alignment = BoxContainer.ALIGNMENT_CENTER
	col_track.add_theme_constant_override("separation", 10)
	main_grid.add_child(col_track)

	var tr_hb := HBoxContainer.new()
	tr_hb.add_theme_constant_override("separation", 8)
	col_track.add_child(tr_hb)
	tr_hb.add_child(_make_big_arrow_btn("<", func(): _cycle_track(-1), Vector2(52, 54)))
	var tr_pick_btn := Button.new()
	tr_pick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr_pick_btn.custom_minimum_size = Vector2(0, 54)
	tr_pick_btn.tooltip_text = "Toca para ver las 27 pistas por clima"
	var tpsb := StyleBoxFlat.new()
	tpsb.bg_color = Color(0.08, 0.14, 0.26, 0.92)
	tpsb.border_color = Color(0.28, 0.86, 1.0, 0.72)
	tpsb.set_border_width_all(2)
	tpsb.set_corner_radius_all(10)
	tr_pick_btn.add_theme_stylebox_override("normal", tpsb)
	var tpsbh := tpsb.duplicate() as StyleBoxFlat
	tpsbh.bg_color = Color(0.14, 0.26, 0.44, 0.96)
	tr_pick_btn.add_theme_stylebox_override("hover", tpsbh)
	tr_pick_btn.pressed.connect(_open_track_modal)
	tr_hb.add_child(tr_pick_btn)

	_track_lbl = Label.new()
	_track_lbl.text = TRACK_NAMES[0] + "  ▾"
	_track_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_track_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_track_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_track_lbl.clip_text = true
	_track_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track_lbl.add_theme_font_size_override("font_size", 21)
	_track_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	tr_pick_btn.add_child(_track_lbl)

	tr_hb.add_child(_make_big_arrow_btn(">", func(): _cycle_track(1), Vector2(52, 54)))

	var diff_hb := HBoxContainer.new()
	diff_hb.add_theme_constant_override("separation", 10)
	col_track.add_child(diff_hb)
	for d_name in ["Fácil", "Normal", "Difícil"]:
		var d_btn := Button.new()
		d_btn.text = d_name
		d_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_btn.custom_minimum_size = Vector2(0, 52)
		d_btn.add_theme_font_size_override("font_size", 21)
		var dn: String = d_name
		d_btn.pressed.connect(func(): _select_difficulty(dn))
		diff_hb.add_child(d_btn)
		_diff_btns[d_name] = d_btn

	# Selector rápido de Modo de Juego (5 modos) + Clima / Hora del Día (4 opciones)
	var mw_hb := HBoxContainer.new()
	mw_hb.add_theme_constant_override("separation", 10)
	col_track.add_child(mw_hb)

	_mode_btn = Button.new()
	_mode_btn.text = "MODO: CARRERA ▸"
	_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_btn.custom_minimum_size = Vector2(0, 44)
	_mode_btn.add_theme_font_size_override("font_size", 16)
	AAATypography.style_luxury_button(_mode_btn, AAATypography.COL_HAIRLINE, false, 6)
	_mode_btn.pressed.connect(_cycle_game_mode)
	mw_hb.add_child(_mode_btn)

	_weather_btn = Button.new()
	_weather_btn.text = "CLIMA: ATARDECER ▸"
	_weather_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weather_btn.custom_minimum_size = Vector2(0, 44)
	_weather_btn.add_theme_font_size_override("font_size", 16)
	AAATypography.style_luxury_button(_weather_btn, AAATypography.COL_HAIRLINE, false, 6)
	_weather_btn.pressed.connect(_cycle_weather_mode)
	mw_hb.add_child(_weather_btn)

	# COL 4: BOTÓN PRINCIPAL GIGANTE INICIAR CARRERA / DESBLOQUEAR
	_start_btn = Button.new()
	_start_btn.text = "INICIAR CARRERA"
	_start_btn.custom_minimum_size = Vector2(236, 94)
	_start_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_start_btn.add_theme_font_size_override("font_size", 25)
	_start_btn.pressed.connect(_on_start_or_unlock_pressed)
	main_grid.add_child(_start_btn)

	# =========================================================================
	# BARRA INFERIOR IZQUIERDA: PINTURA METÁLICA GRANDE (ADAPTADA A 1280x720)
	# =========================================================================
	_paint_panel = PanelContainer.new()
	_paint_panel.name = "PaintBar"
	_paint_panel.theme = AAATypography.build_aaa_theme()
	_paint_panel.anchor_left = 0.0
	_paint_panel.anchor_right = 0.0
	_paint_panel.anchor_top = 1.0
	_paint_panel.anchor_bottom = 1.0
	_paint_panel.offset_left = 16.0
	_paint_panel.offset_right = 680.0
	_paint_panel.offset_top = -86.0
	_paint_panel.offset_bottom = -14.0
	_paint_panel.add_theme_stylebox_override("panel", _make_panel_sb(Color(0.22, 0.84, 1.0, 0.68), 14, 14, 10))
	_ui_layer.add_child(_paint_panel)

	var p_hb := HBoxContainer.new()
	p_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	p_hb.add_theme_constant_override("separation", 8)
	_paint_panel.add_child(p_hb)

	_paint_name_lbl = Label.new()
	_paint_name_lbl.text = "PINTURA: Rojo Racing"
	_paint_name_lbl.custom_minimum_size = Vector2(185, 0)
	_paint_name_lbl.add_theme_font_size_override("font_size", 18)
	_paint_name_lbl.add_theme_color_override("font_color", Color(0.78, 0.94, 1.0))
	p_hb.add_child(_paint_name_lbl)

	for sw in PAINT_SWATCHES:
		var c: Color = sw["color"] as Color
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 44)
		b.tooltip_text = str(sw["name"])
		b.pressed.connect(func(): _apply_preview_color(c))
		p_hb.add_child(b)
		_paint_btns.append(b)

	# =========================================================================
	# BOTÓN GRANDE DESTACADO "ACTUALIZAR JUEGO" EN ESQUINA INFERIOR DERECHA
	# =========================================================================
	_ota_btn = Button.new()
	_ota_btn.name = "UpdateGameButton"
	_ota_btn.text = "ACTUALIZAR JUEGO"
	_ota_btn.anchor_left = 1.0
	_ota_btn.anchor_right = 1.0
	_ota_btn.anchor_top = 1.0
	_ota_btn.anchor_bottom = 1.0
	_ota_btn.offset_left = -268.0
	_ota_btn.offset_right = -16.0
	_ota_btn.offset_top = -82.0
	_ota_btn.offset_bottom = -14.0
	_ota_btn.add_theme_font_size_override("font_size", 19)
	AAATypography.style_luxury_button(_ota_btn, AAATypography.COL_HAIRLINE, false, 6)
	_ota_btn.pressed.connect(_on_ota_update_pressed)
	_ui_layer.add_child(_ota_btn)

	# =========================================================================
	# PANTALLA CIRCULAR PROFESIONAL "ACTUALIZANDO" (SPINNER ANIMADO EN VIVO)
	# =========================================================================
	_ota_overlay = Control.new()
	_ota_overlay.name = "OTASpinnerOverlay"
	_ota_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ota_overlay.visible = false
	_ota_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_ota_overlay.draw.connect(_draw_ota_spinner_overlay)
	_ui_layer.add_child(_ota_overlay)

	_build_track_picker_modal()
	_build_profile_modal()
	_build_ota_restart_modal()

func _build_ota_restart_modal() -> void:
	_ota_restart_modal = ColorRect.new()
	_ota_restart_modal.name = "OTARestartModal"
	_ota_restart_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ota_restart_modal.color = Color(0.02, 0.03, 0.07, 0.90)
	_ota_restart_modal.visible = false
	_ui_layer.add_child(_ota_restart_modal)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ota_restart_modal.add_child(cc)

	var card := PanelContainer.new()
	card.theme = AAATypography.build_aaa_theme()
	card.custom_minimum_size = Vector2(540, 0)
	card.add_theme_stylebox_override("panel", AAATypography.make_luxury_panel(Color(0.20, 0.96, 0.62, 0.95), 20, 28, 24))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	card.add_child(vb)

	var ttl := Label.new()
	ttl.text = "¡ACTUALIZACIÓN LISTA!"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_override("font", AAATypography.get_title_font())
	ttl.add_theme_font_size_override("font_size", 32)
	ttl.add_theme_color_override("font_color", Color(0.26, 0.98, 0.66))
	vb.add_child(ttl)

	var sub := Label.new()
	sub.text = "El parche nuevo ya se guardó en tu dispositivo.\nPulsa REINICIAR AHORA para abrir la versión nueva."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	vb.add_child(sub)

	var btn_rst := Button.new()
	btn_rst.text = "REINICIAR AHORA"
	btn_rst.custom_minimum_size = Vector2(0, 62)
	btn_rst.add_theme_font_size_override("font_size", 24)
	AAATypography.style_luxury_button(btn_rst, Color(0.12, 0.84, 0.56), true, 14)
	btn_rst.pressed.connect(func():
		_play_ui_click(1.22)
		OS.set_restart_on_exit(true)
		get_tree().quit()
	)
	vb.add_child(btn_rst)

	var btn_apk := Button.new()
	btn_apk.text = "DESCARGAR APK DIRECTA"
	btn_apk.custom_minimum_size = Vector2(0, 50)
	btn_apk.add_theme_font_size_override("font_size", 19)
	AAATypography.style_luxury_button(btn_apk, Color(0.24, 0.78, 1.0), false, 12)
	btn_apk.pressed.connect(func():
		_play_ui_click(1.05)
		OS.shell_open("https://tinyurl.com/2btpb9jj")
	)
	vb.add_child(btn_apk)

func _build_track_picker_modal() -> void:
	_track_modal = ColorRect.new()
	_track_modal.name = "TrackPickerModal"
	_track_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_track_modal.color = Color(0.02, 0.03, 0.07, 0.86)
	_track_modal.visible = false
	_ui_layer.add_child(_track_modal)

	var m_panel := PanelContainer.new()
	m_panel.theme = AAATypography.build_aaa_theme()
	m_panel.anchor_left = 0.06
	m_panel.anchor_right = 0.94
	m_panel.anchor_top = 0.08
	m_panel.anchor_bottom = 0.92
	m_panel.add_theme_stylebox_override("panel", _make_panel_sb(Color(0.24, 0.88, 1.0, 0.90), 20, 24, 20))
	_track_modal.add_child(m_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	m_panel.add_child(vb)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 14)
	vb.add_child(top_hb)

	var title := Label.new()
	title.text = "SELECCIONAR CIRCUITO (27 PISTAS)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	top_hb.add_child(title)

	var close_b := _make_top_util_btn("CERRAR  ✕", Color(0.92, 0.28, 0.30), func():
		_play_ui_click(0.88)
		_track_modal.visible = false
	, 148.0)
	top_hb.add_child(close_b)

	var filt_hb := HFlowContainer.new()
	filt_hb.add_theme_constant_override("h_separation", 10)
	filt_hb.add_theme_constant_override("v_separation", 8)
	vb.add_child(filt_hb)
	for cat in ["TODAS", "URBANO", "DESIERTO", "SELVA", "NIEVE", "RALLY"]:
		var cname: String = str(cat)
		var cb_btn := _make_top_util_btn(cname, BIOME_COLORS.get(cname, Color(0.24, 0.88, 1.0)) as Color, func():
			_play_ui_click(1.06)
			_track_filter = cname
			_populate_track_modal_grid()
		, 128.0)
		filt_hb.add_child(cb_btn)
		_track_filter_btns[cname] = cb_btn

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)

	_track_grid = GridContainer.new()
	_track_grid.columns = 2 if _last_is_portrait else 3
	_track_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_track_grid.add_theme_constant_override("h_separation", 14)
	_track_grid.add_theme_constant_override("v_separation", 14)
	sc.add_child(_track_grid)

func _open_track_modal() -> void:
	_play_ui_click(1.05)
	_populate_track_modal_grid()
	if _track_modal:
		_track_modal.visible = true

func _populate_track_modal_grid() -> void:
	if not _track_grid:
		return
	for ch in _track_grid.get_children():
		ch.queue_free()
	var gc := _get_gc()
	var cur_idx: int = int(gc.get("selected_track_index")) if gc else 0
	for i in range(TRACK_NAMES.size()):
		var biome: String = TRACK_BIOMES[i] if i < TRACK_BIOMES.size() else "URBANO"
		if _track_filter != "TODAS" and biome != _track_filter:
			continue
		var idx_cap: int = i
		var is_cur: bool = (i == cur_idx)
		var is_demo_locked: bool = (gc != null and gc.has_method("is_track_locked_by_demo") and bool(gc.call("is_track_locked_by_demo", i)))
		var bcol: Color = Color(0.96, 0.76, 0.22) if is_demo_locked else (BIOME_COLORS.get(biome, Color(0.26, 0.82, 1.0)) as Color)
		var btn := Button.new()
		btn.text = ("🔒 %s\n[%s · EDICIÓN FULL]" % [TRACK_NAMES[i], biome]) if is_demo_locked else ("%s\n[%s]" % [TRACK_NAMES[i], biome])
		btn.custom_minimum_size = Vector2(0, 78)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 20)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.07, 0.04, 0.88) if is_demo_locked else (bcol.darkened(0.32) if is_cur else Color(0.06, 0.09, 0.16, 0.94))
		sb.border_color = Color(0.34, 1.0, 0.72) if is_cur else bcol
		sb.set_border_width_all(4 if is_cur else 2)
		sb.set_corner_radius_all(12)
		btn.add_theme_stylebox_override("normal", sb)
		var sbh := sb.duplicate() as StyleBoxFlat
		sbh.bg_color = bcol.darkened(0.18)
		btn.add_theme_stylebox_override("hover", sbh)
		btn.pressed.connect(func():
			if is_demo_locked:
				if _track_modal:
					_track_modal.visible = false
				_open_buy_full_modal()
				return
			_play_ui_click(1.18)
			if gc:
				gc.set("selected_track_index", idx_cap)
				if gc.has_method("save_data"):
					gc.call("save_data")
			if _track_modal:
				_track_modal.visible = false
			_refresh_ui()
		)
		_track_grid.add_child(btn)

func _build_profile_modal() -> void:
	_profile_modal = ColorRect.new()
	_profile_modal.name = "ProfileModal"
	_profile_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_profile_modal.color = Color(0.02, 0.03, 0.07, 0.86)
	_profile_modal.visible = false
	_ui_layer.add_child(_profile_modal)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_profile_modal.add_child(cc)

	var card := PanelContainer.new()
	card.theme = AAATypography.build_aaa_theme()
	card.custom_minimum_size = Vector2(540, 0)
	card.add_theme_stylebox_override("panel", _make_panel_sb(Color(0.24, 0.94, 0.68, 0.90), 20, 28, 24))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var title := Label.new()
	title.text = "PERFIL DE PILOTO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.32, 0.98, 0.68))
	vb.add_child(title)

	_profile_stats_lbl = Label.new()
	_profile_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_profile_stats_lbl.add_theme_font_size_override("font_size", 20)
	_profile_stats_lbl.add_theme_color_override("font_color", Color(0.90, 0.95, 1.0))
	vb.add_child(_profile_stats_lbl)

	var n_lbl := Label.new()
	n_lbl.text = "NOMBRE DEL PILOTO:"
	n_lbl.add_theme_font_size_override("font_size", 18)
	n_lbl.add_theme_color_override("font_color", Color(0.72, 0.88, 1.0))
	vb.add_child(n_lbl)

	_profile_input = LineEdit.new()
	_profile_input.text = _get_saved_pilot_name()
	_profile_input.max_length = 18
	_profile_input.custom_minimum_size = Vector2(0, 54)
	_profile_input.add_theme_font_size_override("font_size", 24)
	vb.add_child(_profile_input)

	var btn_hb := HBoxContainer.new()
	btn_hb.add_theme_constant_override("separation", 14)
	vb.add_child(btn_hb)

	var save_b := _make_top_util_btn("GUARDAR PERFIL", Color(0.18, 0.84, 0.52), _save_profile_modal, 230.0)
	save_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_hb.add_child(save_b)

	var cancel_b := _make_top_util_btn("CERRAR", Color(0.84, 0.28, 0.30), func():
		_play_ui_click(0.88)
		_profile_modal.visible = false
	, 140.0)
	btn_hb.add_child(cancel_b)

func _open_profile_modal() -> void:
	_play_ui_click(1.05)
	var gc := _get_gc()
	var money: int = int(gc.get("player_money")) if gc else 0
	var best_t: float = float(gc.get("best_lap_time")) if gc else 0.0
	var unl: Array = gc.get("unlocked_cars") as Array if gc else [0]
	if _profile_input:
		_profile_input.text = _get_saved_pilot_name()
	if _profile_stats_lbl:
		var bt_str: String = str(gc.call("format_time", best_t)) if gc else "--:--.--"
		_profile_stats_lbl.text = "SALDO: $%d  ·  AUTOS: %d / 10\nRÉCORD DE VUELTA: %s" % [money, unl.size(), bt_str]
	if _profile_modal:
		_profile_modal.visible = true

func _save_profile_modal() -> void:
	_play_ui_click(1.20)
	var nm: String = _profile_input.text.strip_edges().to_upper() if _profile_input else "PILOTO-01"
	if nm.is_empty():
		nm = "PILOTO-01"
	var cfg := ConfigFile.new()
	cfg.load("user://apex_profile.cfg")
	cfg.set_value("profile", "driver_name", nm)
	cfg.save("user://apex_profile.cfg")
	if _pilot_lbl:
		_pilot_lbl.text = "PILOTO: %s" % nm
	if _profile_modal:
		_profile_modal.visible = false

func _draw_ota_spinner_overlay() -> void:
	if not _ota_overlay:
		return
	var sz: Vector2 = _ota_overlay.size
	var c: Vector2 = sz * 0.5
	_ota_overlay.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.02, 0.035, 0.07, 0.90), true)
	var card_sz := Vector2(minf(sz.x - 60.0, 560.0), 320.0)
	var card_rect := Rect2(c - card_sz * 0.5, card_sz)
	_ota_overlay.draw_rect(card_rect, Color(0.05, 0.08, 0.14, 0.96), true)
	_ota_overlay.draw_rect(card_rect, Color(0.20, 0.86, 1.0, 0.85), false, 3.0)

	var ring_c := Vector2(c.x, c.y - 44.0)
	var radius: float = 56.0
	_ota_overlay.draw_arc(ring_c, radius, 0.0, TAU, 48, Color(0.16, 0.24, 0.36, 0.85), 9.0, true)
	_ota_overlay.draw_arc(ring_c, radius, _ota_spinner_angle, _ota_spinner_angle + PI * 1.15, 36, Color(0.22, 0.94, 1.0, 1.0), 9.5, true)
	_ota_overlay.draw_arc(ring_c, radius, _ota_spinner_angle + PI * 0.85, _ota_spinner_angle + PI * 1.18, 16, Color(0.85, 0.98, 1.0, 1.0), 10.0, true)

	var fnt: Font = AAATypography.get_bold_font()
	if fnt:
		if _ota_pct > 0:
			var pct_txt: String = "%d%%" % _ota_pct
			var psz: Vector2 = fnt.get_string_size(pct_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 24)
			_ota_overlay.draw_string(fnt, Vector2(ring_c.x - psz.x * 0.5, ring_c.y + 8.0), pct_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.95, 0.99, 1.0))
		var tsz: Vector2 = fnt.get_string_size(_ota_title, HORIZONTAL_ALIGNMENT_CENTER, -1, 32)
		_ota_overlay.draw_string(fnt, Vector2(c.x - tsz.x * 0.5, c.y + 62.0), _ota_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.28, 0.95, 1.0))
		var ssz: Vector2 = fnt.get_string_size(_ota_sub, HORIZONTAL_ALIGNMENT_CENTER, -1, 20)
		_ota_overlay.draw_string(fnt, Vector2(c.x - ssz.x * 0.5, c.y + 102.0), _ota_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.86, 0.92, 0.98))

func _make_big_arrow_btn(txt: String, cb: Callable, min_sz: Vector2 = Vector2(64, 64)) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", 32)
	AAATypography.style_luxury_button(b, Color(0.24, 0.88, 1.0), false, 12)
	b.pressed.connect(cb)
	return b

func _add_stat_bar(parent: Node, title: String, col: Color) -> ProgressBar:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	parent.add_child(hb)

	var lbl := Label.new()
	lbl.text = title
	lbl.custom_minimum_size = Vector2(138, 0)
	lbl.add_theme_font_override("font", AAATypography.get_regular_font())
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.96))
	hb.add_child(lbl)

	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = 50.0
	pb.show_percentage = false
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.custom_minimum_size = Vector2(0, 16)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.09, 0.15, 0.95)
	bg.border_color = Color(0.22, 0.30, 0.44, 0.55)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)
	var fl := StyleBoxFlat.new()
	fl.bg_color = col
	fl.set_corner_radius_all(5)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fl)
	hb.add_child(pb)
	return pb

func _on_ota_update_pressed() -> void:
	if _ota_running:
		return
	if OS.has_feature("web"):
		_ota_running = true
		_ota_pct = 50
		_ota_title = "ACTUALIZANDO"
		_ota_sub = "Cargando última versión en itch.io..."
		if _ota_overlay:
			_ota_overlay.visible = true
		# Navegación directa del marco superior (síncrona en el clic del usuario!) para salir del iframe de versión vieja en itch.io
		JavaScriptBridge.eval("var u='https://oviedodeivis194-debug.itch.io/apex-velocity-grand-prix?v='+Date.now(); try{window.top.location.href=u;}catch(e){window.open(u,'_top');}")
		await get_tree().create_timer(2.5).timeout
		_ota_running = false
		if _ota_overlay:
			_ota_overlay.visible = false
		return
	_ota_running = true
	_ota_pct = 0
	_ota_title = "ACTUALIZANDO"
	_ota_sub = "Conectando con el servidor..."
	if _ota_overlay:
		_ota_overlay.visible = true
	if _ota_btn:
		_ota_btn.disabled = true

	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("get_next_ota_slot"):
		_ota_target_slot = str(sm.call("get_next_ota_slot"))
		_ota_target_path = str(sm.call("get_next_ota_path"))
	else:
		_ota_target_slot = "b" if FileAccess.file_exists("user://apex_patch_a.pck") else "a"
		_ota_target_path = "user://apex_patch_%s.pck" % _ota_target_slot

	if FileAccess.file_exists(_ota_target_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_ota_target_path))

	if _ota_http != null and is_instance_valid(_ota_http):
		_ota_http.queue_free()
	_ota_http = HTTPRequest.new()
	_ota_http.use_threads = true
	_ota_http.max_redirects = 10
	_ota_http.timeout = 120.0
	_ota_http.download_file = _ota_target_path
	_ota_http.request_completed.connect(_on_ota_download_done)
	add_child(_ota_http)

	var cache_bust: String = "%s?t=%d" % [OTA_PATCH_URL, int(Time.get_unix_time_from_system())]
	var err: int = _ota_http.request(cache_bust, PackedStringArray(["User-Agent: ApexVelocityGP/5.0.2", "Cache-Control: no-cache"]))
	if err != OK:
		_ota_running = false
		_ota_title = "SIN CONEXIÓN"
		_ota_sub = "Revisa tu internet e intenta de nuevo (err %d)." % err
		await get_tree().create_timer(1.8).timeout
		if _ota_overlay:
			_ota_overlay.visible = false
		if _ota_btn:
			_ota_btn.disabled = false

func _on_ota_download_done(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_ota_running = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_ota_title = "ERROR DE DESCARGA"
		_ota_sub = "No se pudo descargar el parche (res %d / HTTP %d)." % [result, response_code]
		await get_tree().create_timer(2.0).timeout
		if _ota_overlay:
			_ota_overlay.visible = false
		if _ota_btn:
			_ota_btn.disabled = false
		return

	var f_chk := FileAccess.open(_ota_target_path, FileAccess.READ)
	var sz_b: int = f_chk.get_length() if f_chk else 0
	if f_chk:
		f_chk.close()
	if sz_b < 500000:
		_ota_title = "PARCHE INCOMPLETO"
		_ota_sub = "Descarga incompleta (%.1f KB). Intenta de nuevo." % (float(sz_b) / 1024.0)
		await get_tree().create_timer(2.0).timeout
		if _ota_overlay:
			_ota_overlay.visible = false
		if _ota_btn:
			_ota_btn.disabled = false
		return

	_ota_pct = 100
	_ota_title = "APLICANDO ACTUALIZACIÓN"
	_ota_sub = "Guardando nueva versión..."
	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("commit_ota_slot"):
		sm.call("commit_ota_slot", _ota_target_slot)
	else:
		var fa := FileAccess.open("user://apex_active_slot.txt", FileAccess.WRITE)
		if fa:
			fa.store_string(_ota_target_slot)
			fa.close()

	# Compatibilidad con APKs viejas que solo leen user://apex_patch.pck al reiniciar
	var abs_src: String = ProjectSettings.globalize_path(_ota_target_path)
	var abs_leg: String = ProjectSettings.globalize_path("user://apex_patch.pck")
	DirAccess.copy_absolute(abs_src, abs_leg)

	var ok_load: bool = ProjectSettings.load_resource_pack(_ota_target_path, true)
	if ok_load:
		if _ota_overlay:
			_ota_overlay.visible = false
		if _ota_btn:
			_ota_btn.disabled = false
		if OS.has_feature("android") and _ota_restart_modal:
			_ota_restart_modal.visible = true
			return
		if sm and sm.has_method("apply_ota_and_reload"):
			sm.call("apply_ota_and_reload")
		else:
			get_tree().reload_current_scene()
	else:
		_ota_title = "ERROR AL APLICAR"
		_ota_sub = "No se pudo montar el paquete OTA."
		await get_tree().create_timer(2.0).timeout
		if _ota_overlay:
			_ota_overlay.visible = false
		if _ota_btn:
			_ota_btn.disabled = false

func _cycle_car(dir: int) -> void:
	_play_ui_click(1.04 if dir > 0 else 0.94)
	var gc := _get_gc()
	if not gc:
		return
	var cars_arr: Array = gc.get("cars") as Array
	var cur: int = int(gc.get("selected_car_index"))
	cur = posmod(cur + dir, cars_arr.size())
	gc.set("selected_car_index", cur)
	if gc.has_method("save_data"):
		gc.call("save_data")
	_spawn_preview_car()
	_refresh_ui()

func _cycle_track(dir: int) -> void:
	_play_ui_click(1.06 if dir > 0 else 0.96)
	var gc := _get_gc()
	if not gc:
		return
	var cur: int = int(gc.get("selected_track_index"))
	var max_t: int = int(gc.get("DEMO_MAX_TRACKS")) if (gc.has_method("is_demo_build") and bool(gc.call("is_demo_build"))) else TRACK_NAMES.size()
	cur = posmod(cur + dir, maxi(1, max_t))
	gc.set("selected_track_index", cur)
	if gc.has_method("save_data"):
		gc.call("save_data")
	_refresh_ui()

func _select_difficulty(d_name: String) -> void:
	_play_ui_click(1.10)
	var gc := _get_gc()
	if gc:
		gc.set("ai_difficulty", d_name)
		if gc.has_method("save_data"):
			gc.call("save_data")
	_refresh_ui()

func _refresh_ui() -> void:
	var gc := _get_gc()
	if not gc:
		return
	var money: int = int(gc.get("player_money"))
	var best_t: float = float(gc.get("best_lap_time"))
	var idx: int = int(gc.get("selected_car_index"))
	var tr_idx: int = clampi(int(gc.get("selected_track_index")), 0, TRACK_NAMES.size() - 1)
	var diff: String = str(gc.get("ai_difficulty"))
	var car_d: Dictionary = gc.call("get_tuned_car_stats") as Dictionary if gc.has_method("get_tuned_car_stats") else (gc.call("get_selected_car") as Dictionary)
	var raw_car_d: Dictionary = gc.call("get_selected_car") as Dictionary
	var unlocked: bool = bool(gc.call("is_car_unlocked", idx))
	var price: int = int(raw_car_d.get("price", 0))

	if _mode_btn:
		_mode_btn.text = "MODO: %s ▸" % str(gc.get("game_mode")).to_upper()
	if _weather_btn:
		_weather_btn.text = "CLIMA: %s ▸" % str(gc.get("weather_mode")).to_upper()

	if _money_lbl:
		_money_lbl.text = "$ %d" % money
	if _record_lbl:
		_record_lbl.text = "RÉCORD: %s" % str(gc.call("format_time", best_t))
	if _car_name_lbl:
		_car_name_lbl.text = str(car_d.get("name", "SUPERCAR"))
	if _track_lbl:
		_track_lbl.text = TRACK_NAMES[tr_idx] + "  ▾"
	_refresh_paint_selection()

	var tw := create_tween().set_parallel(true)
	if _bar_speed:
		tw.tween_property(_bar_speed, "value", float(car_d.get("stat_speed", 80)), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _bar_accel:
		tw.tween_property(_bar_accel, "value", float(car_d.get("stat_accel", 80)), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _bar_nitro:
		tw.tween_property(_bar_nitro, "value", float(car_d.get("stat_nitro", 80)), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	for d_name in _diff_btns.keys():
		var b: Button = _diff_btns[d_name] as Button
		var active: bool = (str(d_name) == diff)
		AAATypography.style_luxury_button(b, AAATypography.COL_ACCENT_RED if active else AAATypography.COL_HAIRLINE, active, 6)

	var is_demo_car_locked: bool = (gc.has_method("is_car_locked_by_demo") and bool(gc.call("is_car_locked_by_demo", idx)))
	if is_demo_car_locked:
		if _car_price_lbl:
			_car_price_lbl.text = "🔒 EXCLUSIVO EDICIÓN FULL / ULTRA ($3.99)"
			_car_price_lbl.add_theme_color_override("font_color", Color(0.98, 0.80, 0.28))
		if _start_btn:
			_start_btn.text = "⭐ DESBLOQUEAR EN FULL ($3.99)"
			_start_btn.disabled = false
			AAATypography.style_luxury_button(_start_btn, Color(0.96, 0.76, 0.20), true, 8)
	elif unlocked:
		if _car_price_lbl:
			_car_price_lbl.text = "EN TU GARAJE · LISTO"
			_car_price_lbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.88))
		if _start_btn:
			_start_btn.text = "INICIAR CARRERA"
			_start_btn.disabled = false
			AAATypography.style_luxury_button(_start_btn, AAATypography.COL_ACCENT_RED, true, 8)
	else:
		if _car_price_lbl:
			var faltan: int = maxi(0, price - money)
			if faltan > 0:
				_car_price_lbl.text = "BLOQUEADO · $%d (Faltan $%d)" % [price, faltan]
			else:
				_car_price_lbl.text = "DISPONIBLE · $%d" % price
			_car_price_lbl.add_theme_color_override("font_color", Color(0.88, 0.72, 0.42))
		if _start_btn:
			_start_btn.text = "DESBLOQUEAR ($%d)" % price
			_start_btn.disabled = (money < price)
			AAATypography.style_luxury_button(_start_btn, AAATypography.COL_ACCENT_RED if money >= price else AAATypography.COL_HAIRLINE, money >= price, 8)

var _mode_btn: Button = null
var _weather_btn: Button = null
var _tuning_modal: ColorRect = null
var _tuning_list_vb: VBoxContainer = null
var _tuning_money_lbl: Label = null
var _ranking_modal: ColorRect = null
var _ranking_lb_lbl: Label = null
var _ranking_ach_vb: VBoxContainer = null
var _buy_full_modal: ColorRect = null
var _license_modal: ColorRect = null
var _license_input: LineEdit = null
var _license_status_lbl: Label = null
var _license_submit_btn: Button = null
var _turso_db: Node = null

func _cycle_game_mode() -> void:
	_play_ui_click(1.06)
	var gc := _get_gc()
	if not gc:
		return
	var modes: Array = (gc.get("DEMO_ALLOWED_MODES") as Array) if (gc.has_method("is_demo_build") and bool(gc.call("is_demo_build"))) else (gc.get("GAME_MODES") as Array)
	var cur: String = str(gc.get("game_mode"))
	var idx: int = modes.find(cur)
	var nxt: String = str(modes[(idx + 1) % modes.size()])
	gc.set("game_mode", nxt)
	gc.call("save_data")
	_refresh_ui()

func _open_buy_full_modal() -> void:
	_play_ui_click(1.14)
	var gc := _get_gc()
	if _buy_full_modal == null:
		_buy_full_modal = ColorRect.new()
		_buy_full_modal.name = "BuyFullModal"
		_buy_full_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
		_buy_full_modal.color = Color(0.02, 0.025, 0.04, 0.88)
		_ui_layer.add_child(_buy_full_modal)

		var cc := CenterContainer.new()
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		_buy_full_modal.add_child(cc)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(600, 0)
		card.add_theme_stylebox_override("panel", AAATypography.make_luxury_panel(Color(0.98, 0.78, 0.22, 0.92), 12, 26, 22))
		cc.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 12)
		card.add_child(vb)

		var ttl := Label.new()
		ttl.text = "⭐ APEX VELOCITY · EDICIÓN COMPLETA / ULTRA"
		ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ttl.add_theme_font_size_override("font_size", 24)
		ttl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30))
		vb.add_child(ttl)

		var sub := Label.new()
		sub.text = "Estás jugando la DEMO GRATUITA en navegador (4 pistas · 3 autos).\nDesbloquea la experiencia completa sin límites por un solo pago de $3.99 USD:"
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 16)
		sub.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
		vb.add_child(sub)

		var feats := Label.new()
		feats.text = "✅  Los 27 circuitos únicos (Mónaco, Tokio, Alpes, Volcán, Sahara, Dubai, Cyber 2099...)\n✅  Los 10 superdeportivos 3D (Formula GP, Bugatti W16, Hyper EV, Le Mans, JDM...)\n✅  Los 5 modos de juego (Persecución Policial, Drift, Campeonato de Copa, Carrera, Contrarreloj)\n✅  Descarga directa: PC Windows ULTRA (Forward+ 2K/4K) + APK Android ULTRA 64-bit"
		feats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		feats.add_theme_font_size_override("font_size", 15)
		feats.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
		vb.add_child(feats)

		var cta_btn := Button.new()
		cta_btn.text = "💳  COMPRAR EN ITCH.IO ($3.99 USD)"
		cta_btn.custom_minimum_size = Vector2(0, 56)
		cta_btn.add_theme_font_size_override("font_size", 20)
		AAATypography.style_luxury_button(cta_btn, AAATypography.COL_ACCENT_RED, true, 8)
		cta_btn.pressed.connect(func():
			_play_ui_click(1.22)
			var g := _get_gc()
			if g and g.has_method("open_full_store_page"):
				g.call("open_full_store_page")
		)
		vb.add_child(cta_btn)

		var close_b := _make_top_util_btn("SEGUIR PROBANDO LA DEMO", AAATypography.COL_HAIRLINE, func(): _buy_full_modal.visible = false, 260.0)
		vb.add_child(close_b)
	_buy_full_modal.visible = true

func _open_license_modal() -> void:
	_play_ui_click(1.12)
	var lm := get_node_or_null("/root/LicenseManager")
	if _license_modal == null:
		_license_modal = ColorRect.new()
		_license_modal.name = "LicenseModal"
		_license_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
		_license_modal.color = Color(0.02, 0.025, 0.04, 0.90)
		_ui_layer.add_child(_license_modal)

		var cc := CenterContainer.new()
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		_license_modal.add_child(cc)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(560, 0)
		card.add_theme_stylebox_override("panel", AAATypography.make_luxury_panel(Color(0.28, 0.94, 0.62, 0.92), 12, 26, 22))
		cc.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 12)
		card.add_child(vb)

		var ttl := Label.new()
		ttl.text = "🔑 ACTIVAR LICENCIA ULTRA (ITCH.IO)"
		ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ttl.add_theme_font_size_override("font_size", 24)
		ttl.add_theme_color_override("font_color", Color(0.32, 0.98, 0.66))
		vb.add_child(ttl)

		var desc := Label.new()
		desc.text = "Ingresa el correo con el que compraste en itch.io o tu Download Key.\nCada compra permite activar hasta 2 dispositivos (1 Android + 1 PC)."
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 15)
		desc.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
		vb.add_child(desc)

		_license_input = LineEdit.new()
		_license_input.placeholder_text = "tucorreo@gmail.com  o  clave de descarga"
		_license_input.custom_minimum_size = Vector2(0, 50)
		_license_input.add_theme_font_size_override("font_size", 18)
		vb.add_child(_license_input)

		_license_status_lbl = Label.new()
		_license_status_lbl.text = ""
		_license_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_license_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_license_status_lbl.add_theme_font_size_override("font_size", 15)
		vb.add_child(_license_status_lbl)

		_license_submit_btn = Button.new()
		_license_submit_btn.text = "ACTIVAR EN ESTE DISPOSITIVO"
		_license_submit_btn.custom_minimum_size = Vector2(0, 52)
		_license_submit_btn.add_theme_font_size_override("font_size", 18)
		AAATypography.style_luxury_button(_license_submit_btn, Color(0.22, 0.88, 0.56), true, 8)
		_license_submit_btn.pressed.connect(func():
			var l := get_node_or_null("/root/LicenseManager")
			if l and l.has_method("activate_license") and _license_input:
				_license_submit_btn.disabled = true
				_license_status_lbl.text = "Verificando compra con itch.io..."
				_license_status_lbl.add_theme_color_override("font_color", Color(0.82, 0.90, 1.0))
				l.call("activate_license", _license_input.text)
		)
		vb.add_child(_license_submit_btn)

		var close_l := _make_top_util_btn("CERRAR", AAATypography.COL_HAIRLINE, func(): _license_modal.visible = false, 180.0)
		vb.add_child(close_l)

		if lm and lm.has_signal("activation_finished"):
			lm.connect("activation_finished", Callable(self, "_on_license_activation_finished"))
	_license_modal.visible = true

func _on_license_activation_finished(ok: bool, message: String, _used: int, _max_s: int) -> void:
	if _license_submit_btn:
		_license_submit_btn.disabled = false
	if _license_status_lbl:
		_license_status_lbl.text = message
		_license_status_lbl.add_theme_color_override("font_color", Color(0.32, 0.98, 0.62) if ok else Color(1.0, 0.34, 0.30))
	if ok:
		_refresh_ui()
		get_tree().call_deferred("reload_current_scene")

func _cycle_weather_mode() -> void:
	_play_ui_click(1.04)
	var gc := _get_gc()
	if not gc:
		return
	var weathers: Array = gc.get("WEATHER_MODES") as Array
	var cur: String = str(gc.get("weather_mode"))
	var idx: int = weathers.find(cur)
	var nxt: String = str(weathers[(idx + 1) % weathers.size()])
	gc.set("weather_mode", nxt)
	gc.call("save_data")
	_refresh_ui()

func _open_tuning_modal() -> void:
	_play_ui_click(1.08)
	if _tuning_modal == null:
		_tuning_modal = ColorRect.new()
		_tuning_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tuning_modal.color = Color(0.02, 0.025, 0.04, 0.84)
		_ui_layer.add_child(_tuning_modal)
		var cc := CenterContainer.new()
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tuning_modal.add_child(cc)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(560, 0)
		card.add_theme_stylebox_override("panel", AAATypography.make_luxury_panel(AAATypography.COL_HAIRLINE, 10, 22, 18))
		cc.add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 10)
		card.add_child(vb)
		var hdr := HBoxContainer.new()
		vb.add_child(hdr)
		var ttl := Label.new()
		ttl.text = "TALLER DE MEJORAS MECÁNICAS (NV. 1 - 5)"
		ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ttl.add_theme_font_size_override("font_size", 22)
		ttl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
		hdr.add_child(ttl)
		_tuning_money_lbl = Label.new()
		_tuning_money_lbl.text = "$ 0"
		_tuning_money_lbl.add_theme_font_size_override("font_size", 20)
		_tuning_money_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 0.56))
		hdr.add_child(_tuning_money_lbl)
		_tuning_list_vb = VBoxContainer.new()
		_tuning_list_vb.add_theme_constant_override("separation", 8)
		vb.add_child(_tuning_list_vb)
		var close_b := _make_top_util_btn("CERRAR TALLER", AAATypography.COL_ACCENT_RED, func(): _tuning_modal.visible = false, 200.0)
		vb.add_child(close_b)
	_refresh_tuning_modal()
	_tuning_modal.visible = true

func _refresh_tuning_modal() -> void:
	var gc := _get_gc()
	if not gc or not _tuning_list_vb:
		return
	var car_idx: int = int(gc.get("selected_car_index"))
	var money: int = int(gc.get("player_money"))
	if _tuning_money_lbl:
		_tuning_money_lbl.text = "SALDO: $%d" % money
	for ch in _tuning_list_vb.get_children():
		ch.queue_free()
	var keys: Array = gc.get("UPGRADE_KEYS") as Array
	var labels: Dictionary = gc.get("UPGRADE_LABELS") as Dictionary
	for k in keys:
		var ks: String = str(k)
		var lv: int = int(gc.call("get_upgrade_level", car_idx, ks))
		var cost: int = int(gc.call("get_upgrade_cost", lv))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_tuning_list_vb.add_child(row)
		var nl := Label.new()
		nl.text = "%s   [NV. %d / 5]" % [str(labels.get(ks, ks)), lv]
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.add_theme_font_size_override("font_size", 17)
		nl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
		row.add_child(nl)
		var b := Button.new()
		b.custom_minimum_size = Vector2(180, 40)
		b.add_theme_font_size_override("font_size", 15)
		if lv >= 5:
			b.text = "MÁXIMO"
			b.disabled = true
			AAATypography.style_luxury_button(b, AAATypography.COL_HAIRLINE, false, 6)
		else:
			b.text = "MEJORAR ($%d)" % cost
			b.disabled = (money < cost)
			AAATypography.style_luxury_button(b, AAATypography.COL_ACCENT_RED if money >= cost else AAATypography.COL_HAIRLINE, money >= cost, 6)
			b.pressed.connect(func():
				if bool(gc.call("buy_upgrade", car_idx, ks)):
					_play_ui_click(1.22)
					_refresh_tuning_modal()
					_refresh_ui()
			)
		row.add_child(b)

	# Personalización Visual Estilo Need for Speed (Neón Inferior, Alerón GT3 y Rines)
	var sep := HSeparator.new()
	_tuning_list_vb.add_child(sep)
	var v_hdr := Label.new()
	v_hdr.text = "ESTÉTICA VISUAL (APLICADO EN VIVO AL AUTO)"
	v_hdr.add_theme_font_size_override("font_size", 16)
	v_hdr.add_theme_color_override("font_color", Color(0.24, 0.88, 1.0))
	_tuning_list_vb.add_child(v_hdr)

	var vis_hb := HBoxContainer.new()
	vis_hb.add_theme_constant_override("separation", 8)
	_tuning_list_vb.add_child(vis_hb)

	var ug_names: Array[String] = ["OFF", "CIAN", "MAGENTA", "VERDE", "ROJO", "ORO"]
	var ug_cur: int = clampi(int(gc.get("underglow_idx")), 0, 5)
	var b_ug := _make_top_util_btn("NEÓN: " + ug_names[ug_cur], AAATypography.COL_HAIRLINE, func():
		gc.set("underglow_idx", (int(gc.get("underglow_idx")) + 1) % 6)
		gc.call("save_data")
		_play_ui_click(1.12)
		_apply_showroom_visual_mods()
		_refresh_tuning_modal()
	, 165.0)
	vis_hb.add_child(b_ug)

	var sp_names: Array[String] = ["SERIE", "GT3 CARBON"]
	var sp_cur: int = clampi(int(gc.get("spoiler_idx")), 0, 1)
	var b_sp := _make_top_util_btn("ALERÓN: " + sp_names[sp_cur], AAATypography.COL_HAIRLINE, func():
		gc.set("spoiler_idx", (int(gc.get("spoiler_idx")) + 1) % 2)
		gc.call("save_data")
		_play_ui_click(1.12)
		_apply_showroom_visual_mods()
		_refresh_tuning_modal()
	, 175.0)
	vis_hb.add_child(b_sp)

	var rm_names: Array[String] = ["NEGRO", "PLATA", "ORO", "BRONCE"]
	var rm_cur: int = clampi(int(gc.get("rim_idx")), 0, 3)
	var b_rm := _make_top_util_btn("RINES: " + rm_names[rm_cur], AAATypography.COL_HAIRLINE, func():
		gc.set("rim_idx", (int(gc.get("rim_idx")) + 1) % 4)
		gc.call("save_data")
		_play_ui_click(1.12)
		_apply_showroom_visual_mods()
		_refresh_tuning_modal()
	, 165.0)
	vis_hb.add_child(b_rm)

func _apply_showroom_visual_mods() -> void:
	var gc := _get_gc()
	if not gc or not _car_pivot:
		return
	var old_ug := _car_pivot.get_node_or_null("ShowroomUnderglow")
	if old_ug:
		old_ug.queue_free()
	var ug_idx: int = int(gc.get("underglow_idx"))
	var ug_cols: Array[Color] = [Color.TRANSPARENT, Color(0.08, 0.92, 1.0), Color(1.0, 0.14, 0.68), Color(0.14, 1.0, 0.42), Color(1.0, 0.16, 0.16), Color(1.0, 0.80, 0.14)]
	if ug_idx > 0:
		var u_mi := MeshInstance3D.new()
		u_mi.name = "ShowroomUnderglow"
		var pm := PlaneMesh.new(); pm.size = Vector2(2.65, 5.10)
		var um := StandardMaterial3D.new()
		um.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		um.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		um.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var c: Color = ug_cols[clampi(ug_idx, 0, ug_cols.size() - 1)]
		um.albedo_color = Color(c.r, c.g, c.b, 0.58)
		um.cull_mode = BaseMaterial3D.CULL_DISABLED
		pm.material = um
		u_mi.mesh = pm
		u_mi.position = Vector3(0.0, 0.08, 0.0)
		_car_pivot.add_child(u_mi)
	var old_sp := _car_pivot.get_node_or_null("ShowroomGT3Spoiler")
	if old_sp:
		old_sp.queue_free()
	if int(gc.get("spoiler_idx")) == 1:
		var sp_root := Node3D.new()
		sp_root.name = "ShowroomGT3Spoiler"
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
		_car_pivot.add_child(sp_root)

	# Aplicar color de rines en vivo en el Showroom 3D (0=Negro, 1=Plata, 2=Oro, 3=Bronce)
	var rim_idx: int = clampi(int(gc.get("rim_idx")), 0, 3)
	var rim_cols: Array[Color] = [Color(0.10, 0.11, 0.13), Color(0.84, 0.87, 0.92), Color(0.95, 0.76, 0.22), Color(0.62, 0.42, 0.24)]
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = rim_cols[rim_idx]
	r_mat.metallic = 0.88
	r_mat.roughness = 0.20
	_apply_showroom_rim_color(_car_pivot, r_mat)

func _apply_showroom_rim_color(n: Node, mat: StandardMaterial3D) -> void:
	if n is MeshInstance3D:
		var nm: String = n.name.to_lower()
		if "rim" in nm or "spoke" in nm or "hub" in nm or "wheel" in nm:
			if not ("tire" in nm or "rubber" in nm):
				(n as MeshInstance3D).material_override = mat
	for ch in n.get_children():
		_apply_showroom_rim_color(ch, mat)

func _open_ranking_modal() -> void:
	_play_ui_click(1.06)
	var gc := _get_gc()
	if _ranking_modal == null:
		_ranking_modal = ColorRect.new()
		_ranking_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
		_ranking_modal.color = Color(0.02, 0.025, 0.04, 0.84)
		_ui_layer.add_child(_ranking_modal)
		var cc := CenterContainer.new()
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		_ranking_modal.add_child(cc)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(640, 0)
		card.add_theme_stylebox_override("panel", AAATypography.make_luxury_panel(AAATypography.COL_HAIRLINE, 10, 22, 18))
		cc.add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 10)
		card.add_child(vb)
		var ttl := Label.new()
		ttl.text = "TOP 10 MUNDIAL & LOGROS DE PILOTO"
		ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ttl.add_theme_font_size_override("font_size", 22)
		ttl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
		vb.add_child(ttl)
		_ranking_lb_lbl = Label.new()
		_ranking_lb_lbl.text = "Cargando Top 10 Global..."
		_ranking_lb_lbl.add_theme_font_size_override("font_size", 15)
		_ranking_lb_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92))
		vb.add_child(_ranking_lb_lbl)
		var ach_ttl := Label.new()
		ach_ttl.text = "LOGROS Y RECOMPENSAS"
		ach_ttl.add_theme_font_size_override("font_size", 17)
		ach_ttl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.34))
		vb.add_child(ach_ttl)
		_ranking_ach_vb = VBoxContainer.new()
		_ranking_ach_vb.add_theme_constant_override("separation", 4)
		vb.add_child(_ranking_ach_vb)
		var close_b := _make_top_util_btn("CERRAR", AAATypography.COL_ACCENT_RED, func(): _ranking_modal.visible = false, 180.0)
		vb.add_child(close_b)

	if gc and _ranking_ach_vb:
		for ch in _ranking_ach_vb.get_children():
			ch.queue_free()
		var achs: Dictionary = gc.get("achievements") as Dictionary
		var defs: Array = gc.get("ACHIEVEMENT_DEFS") as Array
		for d in defs:
			var dd: Dictionary = d as Dictionary
			var done: bool = bool(achs.get(str(dd["id"]), false))
			var al := Label.new()
			al.text = "%s  %s — %s (+$%d)" % ["✅" if done else "🔒", str(dd["title"]), str(dd["desc"]), int(dd["reward"])]
			al.add_theme_font_size_override("font_size", 14)
			al.add_theme_color_override("font_color", Color(0.42, 0.96, 0.62) if done else Color(0.68, 0.72, 0.78))
			_ranking_ach_vb.add_child(al)
		if _ranking_lb_lbl:
			var tr_i: int = int(gc.get("selected_track_index"))
			var loc_best: float = float(gc.call("get_track_best_lap", tr_i))
			_ranking_lb_lbl.text = "CIRCUITO: %s  ·  TU RÉCORD LOCAL: %s\nConsultando ranking online..." % [TRACK_NAMES[clampi(tr_i, 0, TRACK_NAMES.size() - 1)], str(gc.call("format_time", loc_best))]
			if _turso_db == null and ResourceLoader.exists("res://turso_db.gd"):
				var tscr := load("res://turso_db.gd")
				if tscr:
					_turso_db = tscr.new()
					add_child(_turso_db)
					if _turso_db.has_signal("leaderboard_loaded"):
						_turso_db.connect("leaderboard_loaded", Callable(self, "_on_showroom_lb_loaded"))
			if _turso_db and _turso_db.has_method("fetch_leaderboard"):
				_turso_db.call("fetch_leaderboard", tr_i)
	_ranking_modal.visible = true

func _on_showroom_lb_loaded(rows: Array) -> void:
	if not _ranking_lb_lbl:
		return
	var gc := _get_gc()
	if rows.is_empty():
		_ranking_lb_lbl.text = "Aún no hay tiempos online registrados en este circuito. ¡Sé el primero!"
		return
	var lines: Array[String] = ["— TOP MUNDIAL DEL CIRCUITO —"]
	var lim: int = mini(6, rows.size())
	for i in range(lim):
		var r: Dictionary = rows[i] as Dictionary
		var nm: String = str(r.get("driver_name", r.get("name", "PILOTO")))
		var tm: float = float(r.get("best_time", r.get("time", 0.0)))
		var tf: String = str(gc.call("format_time", tm)) if gc else ("%.2fs" % tm)
		lines.append("#%d  %s  ·  %s" % [i + 1, nm, tf])
	_ranking_lb_lbl.text = "\n".join(lines)

func _on_start_or_unlock_pressed() -> void:
	if _is_loading_scene:
		return
	var gc := _get_gc()
	if not gc:
		_is_loading_scene = true
		if _music_player:
			_music_player.stop()
		if _start_btn:
			_start_btn.text = "CARGANDO..."
			_start_btn.disabled = true
		get_tree().call_deferred("change_scene_to_file", "res://main.tscn")
		return
	var idx: int = int(gc.get("selected_car_index"))
	if gc.has_method("is_car_locked_by_demo") and bool(gc.call("is_car_locked_by_demo", idx)):
		_open_buy_full_modal()
		return
	if not bool(gc.call("is_car_unlocked", idx)):
		if bool(gc.call("unlock_car", idx)):
			_refresh_ui()
		return
	_is_loading_scene = true
	if _music_player:
		_music_player.stop()
	if _start_btn:
		_start_btn.text = "CARGANDO CIRCUITO..."
		_start_btn.disabled = true
	gc.set("launched_from_3d_menu", true)
	gc.set("opened_full_garage", false)
	if gc.has_method("save_data"):
		gc.call("save_data")
	var r_path: String = str(gc.get("race_scene_path"))
	if r_path.is_empty():
		r_path = "res://main.tscn"
	# Mostrar overlay inmediato y ceder 2 frames al navegador para evitar sensación de congelamiento
	var ld := ColorRect.new()
	ld.set_anchors_preset(Control.PRESET_FULL_RECT)
	ld.color = Color(0.03, 0.035, 0.05, 0.82)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	ld.add_child(cc)
	var lb := Label.new()
	lb.text = "CARGANDO CIRCUITO 3D..."
	lb.add_theme_font_size_override("font_size", 32)
	lb.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	cc.add_child(lb)
	if _ui_layer:
		_ui_layer.add_child(ld)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(r_path)

func _on_open_full_garage() -> void:
	if _is_loading_scene:
		return
	_is_loading_scene = true
	if _music_player:
		_music_player.stop()
	var gc := _get_gc()
	if gc:
		gc.set("launched_from_3d_menu", false)
		gc.set("opened_full_garage", true)
		var r_path: String = str(gc.get("race_scene_path"))
		if r_path.is_empty():
			r_path = "res://main.tscn"
		get_tree().call_deferred("change_scene_to_file", r_path)
	else:
		get_tree().call_deferred("change_scene_to_file", "res://main.tscn")
