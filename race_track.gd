extends Node3D
class_name RaceTrack
## Photorealistic 3D Daytime Coastal Prand Prix Circuit ("APEX VELOCITY PP"):
##   - Closed-loop 3D Curve3D (~940m) with real rolling elevation (hills, crests & viaduct embankments!)
##   - Solid 3D asphalt road collider + PBR Asphalt (micro-normals, rubber groove, PP kerbs)
##   - Lit Coastal Mountain Tunnel with overhead warm LED strips
##   - Concrete Jersey & Armco Steel Puardrails with tall safety collision walls
##   - Sunlit Coastal Meadow Grass, Animated Mediterranean Ocean with gliding Yachts
##   - Orbiting Broadcast Helicopter, Waving Circuit olags, Braking Boards (150/100/50m),
##     Paddock & Race Control Tower, Tire Stacks, Prandstands, Palms, Cypresses & Mountains.

var ROAD_WIDTH: float = 19.0
const SAMPLES: int = 260

var track_id: int = 0 # 0=Costa Dorada, 1=Autopista Costera, 2=Cañón Drift
var track_display_name: String = "Costa Dorada · Avenida"

const AsphaltShader  = preload("res://asphalt_shader.gdshader")
const GrassShader    = preload("res://terrain_grass_shader.gdshader")
const OceanShader    = preload("res://ocean_water_shader.gdshader")
const BuildingShader = preload("res://building_facade_shader.gdshader")
const BarrierShader  = preload("res://barrier_shader.gdshader")

var curve: Curve3D = null
var track_length: float = 1.0
var is_dirt_track: bool = false
var _sample_points: PackedVector3Array = PackedVector3Array()
var _sample_forwards: PackedVector3Array = PackedVector3Array()
var _sample_dists: PackedFloat32Array = PackedFloat32Array()
var _start_lights: Array[StandardMaterial3D] = []

# Living world animated props
var _heli_root: Node3D = null
var _heli_rotor: Node3D = null
var _heli_spotlight: SpotLight3D = null
var _racing_line_mi: MeshInstance3D = null
var pursuit_target: Node3D = null
var _heli_angle: float = 0.0
var _yachts: Array[Dictionary] = []
var _flags: Array[MeshInstance3D] = []
var _traffic_lights: Array[Dictionary] = []
var _real_bldg_mats: Array[ShaderMaterial] = []
var _house_roof_mat: StandardMaterial3D = null
var _house_shingle_mat: StandardMaterial3D = null
var _house_wall_mats: Array[StandardMaterial3D] = []
var _house_trim_mat: StandardMaterial3D = null
var _house_glass_mat: StandardMaterial3D = null
var _house_door_mat: StandardMaterial3D = null
var _house_garage_mat: StandardMaterial3D = null
var _bk_brick_mat: StandardMaterial3D = null
var _bk_brick_dark_mat: StandardMaterial3D = null
var _bk_concrete_mat: StandardMaterial3D = null
var _bk_iron_mat: StandardMaterial3D = null
var _bldg_mat_counter: int = 0
var _anim_time: float = 0.0
var shortcuts: Array[Dictionary] = []
var _boost_pads: Array[Dictionary] = []
var _stunt_ramps: Array[Dictionary] = []
var _breakable_cones: Array[Dictionary] = []
var _spin_turbines: Array[Node3D] = []
var _sky_blimps: Array[Dictionary] = []
var _sky_birds: Array[Dictionary] = []
var _monorail_train: Node3D = null
var _fire_mats: Array[StandardMaterial3D] = []
var _shortcut_chevron_mats: Array[StandardMaterial3D] = []
var _beacon_mats: Array[StandardMaterial3D] = []
var _night_emissive_mats: Array[StandardMaterial3D] = []
var _placed_structures: Array[Vector3] = [] # (x, z, footprint_radius) to guarantee ZERO building overlap!
var _road_mat: ShaderMaterial = null
var _ph_props: Dictionary = {}
var _scenery_glb_cache: Dictionary = {}

func _spawn_blender_scenery(glb_path: String, pos: Vector3, yaw: float, sc: Vector3, vis_end: float = 260.0) -> Node3D:
	if not _scenery_glb_cache.has(glb_path):
		_scenery_glb_cache[glb_path] = (load(glb_path) as PackedScene) if ResourceLoader.exists(glb_path) else null
	var ps: PackedScene = _scenery_glb_cache[glb_path] as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = sc
	var is_mob: bool = OS.has_feature("android") or OS.has_feature("web")
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			mi.visibility_range_end = vis_end if (is_mob and vis_end > 0.0) else 0.0
			mi.extra_cull_margin = 18.0
		for ch in cur.get_children():
			stack.append(ch)
	add_child(inst)
	return inst
var _lamp_toggle: int = 0
var _palm_frond_mat: StandardMaterial3D = null
var _oak_canopy_mat: StandardMaterial3D = null
var _shared_beacon_mat: StandardMaterial3D = null
var _shared_lamp_pole_mat: StandardMaterial3D = null
var _shared_lamp_bulb_mat: StandardMaterial3D = null
var _shared_lamp_cone_mat: StandardMaterial3D = null
var _shared_shrub_mat: StandardMaterial3D = null

func _get_ph_prop(prop_id: String) -> PackedScene:
	if not _ph_props.has(prop_id):
		var path: String = "res://assets_pro/props/%s/%s_1k.gltf" % [prop_id, prop_id]
		_ph_props[prop_id] = (load(path) as PackedScene) if ResourceLoader.exists(path) else null
	return _ph_props[prop_id] as PackedScene

func _spawn_ph_prop(prop_id: String, pos: Vector3, yaw: float, sc: Vector3, max_vis_dist: float = 165.0) -> Node3D:
	# Modelos 3D fotogramétricos reales en PC Forward+ y Android ULTRA (60 FPS sin perder detalles!)
	if (OS.has_feature("android") or OS.has_feature("web")) and not OS.has_feature("ultra_edition"):
		return null
	var ps: PackedScene = _get_ph_prop(prop_id)
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if not inst:
		return null
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = sc
	_optimize_glb_meshes(inst, max_vis_dist)
	add_child(inst)
	return inst

func _optimize_glb_meshes(root_n: Node, _max_vis_dist: float) -> void:
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 0.0
			mi.extra_cull_margin = 32.0
		for ch in cur.get_children():
			stack.append(ch)

func _disable_prop_shadows(root_n: Node) -> void:
	_optimize_glb_meshes(root_n, 220.0)

func set_road_wetness(val: float) -> void:
	if _road_mat:
		_road_mat.set_shader_parameter("wetness", clampf(val, 0.0, 1.0))

func set_night_glow_factor(fac: float) -> void:
	# Smoothly scales city neons, sector LEDs, and track beacons (0.45 Day -> 1.45 Nightfall, 0 FPS cost!)
	var mult: float = clampf(fac, 0.35, 1.65)
	for m in _night_emissive_mats:
		if is_instance_valid(m):
			m.emission_energy_multiplier = 4.2 * mult
	for bm in _beacon_mats:
		if is_instance_valid(bm):
			bm.emission_energy_multiplier = 3.2 * mult

func _ready() -> void:
	_placed_structures.clear()
	shortcuts.clear()
	_boost_pads.clear()
	_shortcut_chevron_mats.clear()
	_init_real_building_materials()
	_build_curve()
	if track_id == 0 and ResourceLoader.exists("res://assets_pro/tracks/miami_blender_aaa.glb"):
		_build_blender_aaa_track0()
		return
	_build_ground_and_water()
	_build_road_and_guardrails()
	_build_racing_line()
	_build_coastal_tunnel()
	_build_start_gantry_and_paddock()
	_build_trackside_scenery()
	_build_living_world()
	_build_coastal_skyline_and_mountains()
	_build_graffiti_photo_backdrops()
	_build_unique_track_signature()
	_build_interactive_track_features()
	_build_roadside_details_and_life()
	# Disable unnecessary directional shadow casting on procedural clutter (keeps 60 FPS!)
	_disable_prop_shadows(self)
	# Merge static trackside meshes by material into batched ArrayMeshes (cuts ~2000+ draw calls -> ~40!)
	_batch_static_meshes()
	# v14.0.0: Inyectar Kit Modular 3D Triple-A de Blender en TODAS las 27 pistas (cerchas FIA, gradas VIP, edificios reales, palmeras emplumadas, reflectores!)
	_build_blender_aaa_kit_for_track()
	# v19.0.0: Marcas de frenado de caucho en curvas + cajones de parrilla de salida FIA (2 draw calls totales!)
	_build_track_skid_and_grid_decals()

func _build_blender_aaa_track0() -> void:
	# OPCIÓN B: Mapa 3D AAA completo generado en Blender (GLB real + físicas exactas + 60 FPS!)
	# 1) Colisionadores físicos invisibles exactos (suelo + carretera + muros de seguridad) + Océano animado
	var ground_body := StaticBody3D.new()
	ground_body.name = "GroundBody"
	var g_col := CollisionShape3D.new()
	var g_sh := BoxShape3D.new()
	g_sh.size = Vector3(1100.0, 1.0, 1100.0)
	g_col.shape = g_sh
	g_col.position = Vector3(130.0, -0.70, 0.0)
	ground_body.add_child(g_col)
	add_child(ground_body)

	var ocean_root := Node3D.new()
	ocean_root.name = "OceanWaterTiles"
	add_child(ocean_root)
	var wp := PlaneMesh.new()
	wp.size = Vector2(600.0, 600.0)
	var wmat := ShaderMaterial.new()
	wmat.shader = OceanShader
	for ox in range(-2, 2):
		for oz in range(-2, 2):
			var wt := MeshInstance3D.new()
			wt.mesh = wp
			wt.material_override = wmat
			wt.position = Vector3(-1620.0 + (float(ox) + 0.5) * 600.0, -0.45, (float(oz) + 0.5) * 600.0)
			wt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ocean_root.add_child(wt)

	var half_w: float = ROAD_WIDTH * 0.5
	var rail_offset: float = half_w + 0.65
	var col_h: float = 3.8
	var road_col_verts := PackedVector3Array()
	var wall_col_verts := PackedVector3Array()
	for i in range(SAMPLES):
		var i_next: int = (i + 1) % SAMPLES
		var p0: Vector3 = _sample_points[i]
		var p1: Vector3 = _sample_points[i_next]
		var f0: Vector3 = _sample_forwards[i]
		var f1: Vector3 = _sample_forwards[i_next]
		var r0: Vector3 = f0.cross(Vector3.UP).normalized()
		var r1: Vector3 = f1.cross(Vector3.UP).normalized()
		var cbl: Vector3 = p0 - r0 * (rail_offset + 0.5) + Vector3(0, -0.35, 0)
		var cbr: Vector3 = p0 + r0 * (rail_offset + 0.5) + Vector3(0, -0.35, 0)
		var ctl: Vector3 = p1 - r1 * (rail_offset + 0.5) + Vector3(0, -0.35, 0)
		var ctr: Vector3 = p1 + r1 * (rail_offset + 0.5) + Vector3(0, -0.35, 0)
		road_col_verts.append(cbl); road_col_verts.append(ctl); road_col_verts.append(ctr)
		road_col_verts.append(cbl); road_col_verts.append(ctr); road_col_verts.append(cbr)
		for side in [-1.0, 1.0]:
			var s: float = float(side)
			if _is_shortcut_portal(i, s):
				continue
			var w_b0: Vector3 = p0 + r0 * (rail_offset * s)
			var w_b1: Vector3 = p1 + r1 * (rail_offset * s)
			var c_t0: Vector3 = w_b0 + Vector3(0, col_h, 0)
			var c_t1: Vector3 = w_b1 + Vector3(0, col_h, 0)
			if s > 0.0:
				wall_col_verts.append(w_b0); wall_col_verts.append(c_t0); wall_col_verts.append(c_t1)
				wall_col_verts.append(w_b0); wall_col_verts.append(c_t1); wall_col_verts.append(w_b1)
			else:
				wall_col_verts.append(w_b0); wall_col_verts.append(c_t1); wall_col_verts.append(c_t0)
				wall_col_verts.append(w_b0); wall_col_verts.append(w_b1); wall_col_verts.append(c_t1)

	var road_body := StaticBody3D.new()
	road_body.name = "RoadSurfaceCollision"
	var rcol := CollisionShape3D.new()
	var rpoly := ConcavePolygonShape3D.new()
	rpoly.set_faces(road_col_verts)
	rcol.shape = rpoly
	road_body.add_child(rcol)
	add_child(road_body)

	var wall_body := StaticBody3D.new()
	wall_body.name = "PuardrailCollision"
	var wcol := CollisionShape3D.new()
	var wpoly := ConcavePolygonShape3D.new()
	wpoly.set_faces(wall_col_verts)
	wcol.shape = wpoly
	wall_body.add_child(wcol)
	add_child(wall_body)

	# 2) Instanciar el mapa 3D completo generado en Blender (60 FPS constantes sin tirones y sin bajar calidad visual!)
	var scene_path: String = "res://scenes/tracks/miami_blender_aaa.tscn" if ResourceLoader.exists("res://scenes/tracks/miami_blender_aaa.tscn") else "res://assets_pro/tracks/miami_blender_aaa.glb"
	var ps: PackedScene = load(scene_path) as PackedScene
	if ps:
		var inst := ps.instantiate() as Node3D
		inst.name = "MiamiBlenderAAA"
		var is_mobile_or_web: bool = OS.has_feature("android") or OS.has_feature("web")
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MeshInstance3D:
				var mi := cur as MeshInstance3D
				var nm: String = mi.name
				# En PC: todos los edificios/pórticos/palmeras proyectan sombra.
				# En Android/Web: pórticos, gradas, túnel y rascacielos ligeros proyectan sombra, pero evitamos
				# shadow-pass en follaje alfa y mallas 20K (cero tirones en GPU móvil, 100% misma calidad visual!)
				var is_heavy_shadow: bool = nm.begins_with("Skyscraper_Hero") or nm.begins_with("Nature_Miami_Palm_Fronds")
				var casts: bool = (nm.begins_with("Skyscraper") or nm.begins_with("Skyline") or nm.begins_with("Arch_") or nm.begins_with("Tunnel_") or nm.begins_with("Nature_Miami_Palm")) and not (is_mobile_or_web and is_heavy_shadow)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
				# Distancia de recorte inteligente por tamaño AABB real en micro-props (farolas, rocas, arbustos, hidrantes, barreras, autos estacionados)
				# ¡100% de calidad y polígonos originales de cerca, cero trabajo inútil de GPU a >150m!
				var is_landmark: bool = nm.begins_with("Road_") or nm.begins_with("Terrain_") or nm.begins_with("Arch_") or nm.begins_with("Tunnel_") or nm.begins_with("Skyscraper") or nm.begins_with("Skyline") or nm.begins_with("City_") or nm.begins_with("Nature_Miami_Palm")
				var aabb_len: float = mi.mesh.get_aabb().size.length() if mi.mesh != null else 0.0
				var is_small_prop: bool = (not is_landmark) and (aabb_len > 0.01 and aabb_len < 11.0)
				if is_small_prop:
					mi.visibility_range_end = 145.0 if is_mobile_or_web else 210.0
					mi.visibility_range_end_margin = 18.0
					mi.extra_cull_margin = 2.0
				else:
					mi.visibility_range_end = 0.0
					mi.extra_cull_margin = 24.0
			for ch in cur.get_children():
				stack.append(ch)
		add_child(inst)

	# 3) Luces de semáforo FIA en el pórtico de salida de Blender (3-2-1-GO)
	_start_lights.clear()
	var p_sf: Vector3 = _sample_points[0]
	var f_sf: Vector3 = _sample_forwards[0]
	var r_sf: Vector3 = f_sf.cross(Vector3.UP).normalized()
	for li in range(4):
		var l_mat := StandardMaterial3D.new()
		l_mat.albedo_color = Color(0.18, 0.18, 0.18)
		l_mat.emission_enabled = true
		l_mat.emission = Color(0.08, 0.08, 0.08)
		l_mat.emission_energy_multiplier = 0.2
		_start_lights.append(l_mat)
		var lamp := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.34; sp.height = 0.68; sp.radial_segments = 10; sp.rings = 6
		sp.material = l_mat
		lamp.mesh = sp
		lamp.position = p_sf + r_sf * ((float(li) - 1.5) * 2.1) - f_sf * 1.15 + Vector3(0.0, 7.85, 0.0)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lamp)

	# 4) Línea de trazada [L], Turbo Pads con flechas 3D, y helicóptero/yates vivos!
	_build_racing_line()
	_build_interactive_track_features()
	_build_living_world()

func _process(delta: float) -> void:
	_anim_time += delta

	# Orbiting broadcast/police helicopter — locks spotlight onto player during Police Pursuit!
	if _heli_root:
		if pursuit_target and is_instance_valid(pursuit_target):
			var tp: Vector3 = pursuit_target.global_position
			var desired_h := Vector3(tp.x + sin(_anim_time * 0.6) * 14.0, tp.y + 26.0, tp.z + cos(_anim_time * 0.6) * 14.0)
			_heli_root.position = _heli_root.position.lerp(desired_h, clampf(delta * 2.8, 0.0, 1.0))
			_heli_root.look_at(tp + Vector3(0.0, 1.0, 0.0), Vector3.UP)
			if _heli_spotlight:
				_heli_spotlight.visible = true
		else:
			_heli_angle += delta * 0.22
			var hx: float = 95.0 + cos(_heli_angle) * 145.0
			var hz: float = -10.0 + sin(_heli_angle) * 135.0
			var hy: float = 52.0 + sin(_anim_time * 0.9) * 2.5
			var next_pos := Vector3(95.0 + cos(_heli_angle + 0.05) * 145.0, hy, -10.0 + sin(_heli_angle + 0.05) * 135.0)
			_heli_root.position = Vector3(hx, hy, hz)
			_heli_root.look_at(next_pos, Vector3.UP)
			if _heli_spotlight:
				_heli_spotlight.visible = false
	if _heli_rotor:
		_heli_rotor.rotation.y += delta * 26.0

	# Vida en movimiento a los lados de la pista (v10.2.0 — 0% costo de FPS!)
	for tb in _spin_turbines:
		if is_instance_valid(tb):
			tb.rotation.z += delta * 2.2
	for bl in _sky_blimps:
		var bn: Node3D = bl["node"] as Node3D
		if is_instance_valid(bn):
			var ba: float = float(bl["angle"]) + delta * float(bl["speed"])
			bl["angle"] = ba
			var rad: float = float(bl["radius"])
			bn.position = Vector3(95.0 + cos(ba) * rad, float(bl["height"]) + sin(_anim_time * 0.7 + ba) * 2.4, sin(ba) * rad)
			bn.rotation.y = -ba
	for bd in _sky_birds:
		var bnode: Node3D = bd["node"] as Node3D
		if is_instance_valid(bnode):
			var a: float = float(bd["angle"]) + delta * float(bd["speed"])
			bd["angle"] = a
			var r_b: float = float(bd["radius"])
			bnode.position = Vector3(float(bd["cx"]) + cos(a) * r_b, float(bd["y"]) + sin(_anim_time * 2.4 + a) * 1.4, float(bd["cz"]) + sin(a) * r_b)
			bnode.rotation.y = -a
	if _monorail_train and is_instance_valid(_monorail_train):
		var m_t: float = fposmod(_anim_time * 24.0, maxf(track_length, 10.0))
		var mp: Vector3 = get_point_at(m_t)
		var mf: Vector3 = get_flat_forward_at(m_t)
		var mr: Vector3 = mf.cross(Vector3.UP).normalized()
		_monorail_train.position = mp + mr * (ROAD_WIDTH * 0.5 + 11.5) + Vector3(0.0, 14.5, 0.0)
		_monorail_train.rotation.y = atan2(mf.x, mf.z)
	if not _fire_mats.is_empty():
		var f_e: float = 3.6 + sin(_anim_time * 13.0) * 1.1 + cos(_anim_time * 21.0) * 0.5
		for fm in _fire_mats:
			if is_instance_valid(fm):
				fm.emission_energy_multiplier = f_e

	# Física ligera de conos rompibles volando al ser golpeados
	for c in _breakable_cones:
		if bool(c["hit"]):
			var n: Node3D = c["node"] as Node3D
			var tm: float = float(c["timer"]) - delta
			c["timer"] = tm
			if is_instance_valid(n):
				if tm > 0.0:
					var v: Vector3 = (c["vel"] as Vector3) + Vector3(0.0, -24.0 * delta, 0.0)
					c["vel"] = v
					n.position += v * delta
					var sp: Vector3 = c["spin"] as Vector3
					n.rotation += sp * delta
				else:
					n.visible = false

	if OS.has_feature("web") or OS.has_feature("android"):
		var web_t: float = float(get_meta("_web_anim_acc", 0.0)) + delta
		if web_t < 0.20:
			set_meta("_web_anim_acc", web_t)
			return
		set_meta("_web_anim_acc", 0.0)

	# Pliding coastal yachts on the Mediterranean bay
	for y in _yachts:
		var node: Node3D = y["node"] as Node3D
		var base_z: float = float(y["base_z"])
		var spd: float = float(y["speed"])
		var z_now: float = fposmod(base_z + _anim_time * spd + 450.0, 900.0) - 450.0
		node.position.z = z_now
		node.position.y = -0.35 + sin(_anim_time * 1.4 + float(y["phase"])) * 0.16
		node.rotation.z = sin(_anim_time * 1.1 + float(y["phase"])) * 0.035

	# Waving circuit flags in the sea breeze
	for i in range(_flags.size()):
		var fl: MeshInstance3D = _flags[i]
		fl.rotation.y = sin(_anim_time * 4.2 + float(i) * 0.9) * 0.28

	# Cycle working urban street traffic lights (Preen -> Amber -> Red)
	var phase: float = fmod(_anim_time, 12.0)
	for tl in _traffic_lights:
		var m_r: StandardMaterial3D = tl["red"]
		var m_y: StandardMaterial3D = tl["amber"]
		var m_g: StandardMaterial3D = tl["green"]
		m_g.emission_energy_multiplier = 6.0 if phase < 6.5 else 0.15
		m_y.emission_energy_multiplier = 6.0 if (phase >= 6.5 and phase < 8.0) else 0.15
		m_r.emission_energy_multiplier = 6.0 if phase >= 8.0 else 0.15

	# Pulse shortcut entry chevrons so players spot secret alleys at 250+ km/h!
	var pulse: float = 2.8 + sin(_anim_time * 7.5) * 2.2
	for cm in _shortcut_chevron_mats:
		cm.emission_energy_multiplier = pulse

	# Blink red rooftop aviation beacons across the Brooklyn/Manhattan skyline!
	var b_on: float = 6.5 if sin(_anim_time * 3.4) > 0.25 else 0.4
	for bm in _beacon_mats:
		bm.emission_energy_multiplier = b_on

func _build_curve() -> void:
	curve = Curve3D.new()
	curve.bake_interval = 1.8

	# Ancho de pista variable por categoría (v10.0.0: calles técnicas estrechas vs autopistas anchas!)
	if track_id in [2, 4, 13, 17, 26]:
		ROAD_WIDTH = 14.2
	elif track_id in [8, 10, 16, 22, 24]:
		ROAD_WIDTH = 23.0
	elif track_id in [3, 6, 11, 15, 19, 20, 25]:
		ROAD_WIDTH = 16.8
	else:
		ROAD_WIDTH = 19.0

	var pts: Array[Vector3] = []
	if track_id == 1:
		# TRACK 1: NEO DISTRITO · AUTOPISTA — Tokio 2 niveles: chicana inmediata + viaducto elevado +18m -> calle 0m -> puente +14m!
		track_display_name = "Neo Distrito · Autopista"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  0.0,  -85.0),
			Vector3( -65.0,  6.0, -135.0),
			Vector3( -55.0, 18.0, -255.0),
			Vector3(-235.0, 18.0, -265.0),
			Vector3(-305.0, 10.0, -175.0),
			Vector3(-285.0,  0.5,  -45.0),
			Vector3(-175.0,  0.5,  -25.0),
			Vector3(-185.0, 14.0,  105.0),
			Vector3(-295.0, 14.0,  185.0),
			Vector3(-215.0,  4.0,  265.0),
			Vector3( -85.0,  0.0,  235.0),
			Vector3( -12.0,  0.0,  115.0),
		]
	elif track_id == 2:
		# TRACK 2: RIVIERA · CIRCUITO GP — Giro inmediato izquierda + horquilla baja + colina Casino +16m + chicane puerto!
		track_display_name = "Riviera · Circuito GP"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  1.0,  -75.0),
			Vector3( -95.0,  6.0, -125.0),
			Vector3(-185.0, 14.0,  -95.0),
			Vector3(-215.0, 16.0, -235.0),
			Vector3( -85.0,  9.0, -315.0),
			Vector3(  65.0,  2.0, -275.0),
			Vector3( 175.0,  2.0, -195.0),
			Vector3(  85.0,  8.5, -115.0),
			Vector3( 195.0, 11.0,  -15.0),
			Vector3( 115.0,  5.0,   75.0),
			Vector3( 175.0,  1.5,  175.0),
			Vector3(  65.0,  0.5,  205.0),
			Vector3( -10.0,  0.0,  105.0),
		]
	elif track_id == 3:
		# TRACK 3: CANYON RALLY · TODO TIERRA — Montaña rusa de 3 crestas altas (+22m -> +3m -> +26m -> +2m -> +18m)!
		track_display_name = "Canyon Rally · Todo Tierra"
		is_dirt_track = true
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0, 12.0, -125.0),
			Vector3( 115.0, 22.0, -215.0),
			Vector3( 255.0,  4.0, -255.0),
			Vector3( 335.0, 16.0, -145.0),
			Vector3( 215.0, 26.0,  -65.0),
			Vector3( 125.0,  3.0,   15.0),
			Vector3( 275.0, 14.0,  105.0),
			Vector3( 265.0, 19.0,  225.0),
			Vector3( 135.0,  3.5,  265.0),
			Vector3(  45.0, 15.0,  155.0),
			Vector3( -85.0,  5.0,  205.0),
			Vector3(-115.0,  1.0,   95.0),
			Vector3( -25.0,  0.0,   45.0),
		]
	elif track_id == 4:
		# TRACK 4: MONTE APEX · MONTAÑA — Escalada alpina inmediata desde la salida (+44m) y horquillas cerradas en bajada!
		track_display_name = "Monte Apex · Montaña"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0, 15.0, -110.0),
			Vector3(-125.0, 30.0, -175.0),
			Vector3(-245.0, 44.0, -135.0),
			Vector3(-265.0, 40.0, -265.0),
			Vector3(-115.0, 32.0, -345.0),
			Vector3(  45.0, 28.0, -295.0),
			Vector3( 165.0, 22.0, -225.0),
			Vector3(  65.0, 16.0, -135.0),
			Vector3( 205.0, 12.0,  -45.0),
			Vector3( 105.0,  7.0,   55.0),
			Vector3( 195.0,  4.0,  155.0),
			Vector3(  85.0,  1.5,  205.0),
			Vector3( -15.0,  0.0,   95.0),
		]
	elif track_id == 5:
		# TRACK 5: VOLCÁN INFERNO · CRÁTER — Arranca en el borde alto (+26m) y cae en picada al cráter de lava (+2m)!
		track_display_name = "Volcán Inferno · Cráter"
		is_dirt_track = false
		pts = [
			Vector3(   0.0, 26.0,    0.0),
			Vector3(   0.0, 24.0, -140.0),
			Vector3( -75.0, 14.0, -285.0),
			Vector3(-225.0,  4.0, -345.0),
			Vector3(-335.0,  2.0, -205.0),
			Vector3(-225.0,  6.0,  -95.0),
			Vector3(-115.0, 12.0, -135.0),
			Vector3(-155.0,  4.0,   35.0),
			Vector3(-255.0,  9.0,  165.0),
			Vector3(-115.0, 19.0,  235.0),
			Vector3(  10.0, 25.0,  120.0),
		]
	elif track_id == 6:
		# TRACK 6: SAHARA DUNAS · RALLY — 4 Olas de dunas rítmicas (0 -> +20 -> +2 -> +24 -> +3 -> +19 -> +2 -> +14 -> 0)!
		track_display_name = "Sahara Dunas · Rally"
		is_dirt_track = true
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0, 10.0, -145.0),
			Vector3(  95.0, 20.0, -295.0),
			Vector3( 265.0,  3.0, -355.0),
			Vector3( 375.0, 24.0, -205.0),
			Vector3( 285.0,  4.0,  -65.0),
			Vector3( 135.0, 19.0,  -75.0),
			Vector3( 145.0,  3.0,   65.0),
			Vector3( 295.0, 15.0,  165.0),
			Vector3( 185.0,  2.0,  275.0),
			Vector3(  35.0, 11.0,  195.0),
			Vector3( -25.0,  0.0,   90.0),
		]
	elif track_id == 7:
		# TRACK 7: SELVA ESMERALDA · JUNGLA — Slalom rápido en S a baja altura (+3..+11m) con curvas enlazadas continuas!
		track_display_name = "Selva Esmeralda · Jungla"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  2.0,  -90.0),
			Vector3( 105.0,  6.0, -155.0),
			Vector3(  -5.0,  2.5, -245.0),
			Vector3( 145.0, 10.5, -315.0),
			Vector3( 255.0,  5.0, -215.0),
			Vector3( 135.0,  9.0, -125.0),
			Vector3( 265.0,  3.0,  -25.0),
			Vector3( 125.0,  8.0,   65.0),
			Vector3( 225.0,  2.0,  165.0),
			Vector3(  75.0,  5.5,  215.0),
			Vector3(  15.0,  1.5,  115.0),
			Vector3( -35.0,  0.0,   65.0),
		]
	elif track_id == 8:
		# TRACK 8: HYPER OVAL · 400 KM/H — Súper Óvalo D-Shape plano de altísima velocidad (curvas peraltadas suaves)!
		track_display_name = "Hyper Oval · 400 KM/H"
		is_dirt_track = false
		pts = [
			Vector3(   0.0, 0.0,    0.0),
			Vector3(   0.0, 0.0, -275.0),
			Vector3( 105.0, 5.5, -385.0),
			Vector3( 285.0, 5.5, -385.0),
			Vector3( 385.0, 0.0, -265.0),
			Vector3( 395.0, 0.0,   95.0),
			Vector3( 285.0, 5.5,  235.0),
			Vector3( 105.0, 5.5,  235.0),
			Vector3(   0.0, 0.0,  110.0),
		]
	elif track_id == 9:
		# TRACK 9: GLACIAR ÁRTICO · HIELO — Estrella Polar de 5 puntas con crestas heladas (+14m) en cada vértice!
		track_display_name = "Glaciar Ártico · Hielo"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  2.0, -125.0),
			Vector3(-145.0, 14.0, -215.0),
			Vector3( -35.0,  3.0, -345.0),
			Vector3( 135.0, 15.0, -295.0),
			Vector3( 255.0,  3.0, -195.0),
			Vector3( 135.0, 12.0,  -75.0),
			Vector3( 265.0,  2.5,   55.0),
			Vector3( 115.0, 11.0,  175.0),
			Vector3(  15.0,  2.0,  105.0),
			Vector3(-115.0,  9.0,  185.0),
			Vector3(-135.0,  1.5,   65.0),
			Vector3( -25.0,  0.0,   30.0),
		]
	elif track_id == 10:
		# TRACK 10: MONZA · TEMPLO VELOCIDAD — 100% Plano F1 con rectas descomunales de 350m, chicana rápida y Parabólica!
		track_display_name = "Monza · Templo Velocidad"
		is_dirt_track = false
		pts = [
			Vector3(   0.0, 0.0,    0.0),
			Vector3(   0.0, 0.0, -330.0),
			Vector3(  75.0, 0.5, -420.0),
			Vector3( 215.0, 0.5, -385.0),
			Vector3( 245.0, 0.0, -235.0),
			Vector3( 375.0, 0.0, -195.0),
			Vector3( 415.0, 0.5,  -35.0),
			Vector3( 265.0, 0.0,   75.0),
			Vector3( 315.0, 0.5,  235.0),
			Vector3( 145.0, 0.0,  285.0),
			Vector3(   5.0, 0.0,  185.0),
		]
	elif track_id == 11:
		# TRACK 11: CAÑÓN NOCTURNO · RALLY — Arranca en meseta (+22m) y desciende a desfiladero profundo en zig-zag (+1.5m)!
		track_display_name = "Cañón Nocturno · Rally"
		is_dirt_track = true
		pts = [
			Vector3(   0.0, 22.0,    0.0),
			Vector3(   0.0, 18.0, -125.0),
			Vector3(-135.0, 10.0, -185.0),
			Vector3( -45.0,  4.0, -295.0),
			Vector3(-215.0,  1.5, -355.0),
			Vector3(-325.0,  5.0, -235.0),
			Vector3(-195.0,  2.5, -125.0),
			Vector3(-315.0,  7.5,   25.0),
			Vector3(-165.0, 12.0,  145.0),
			Vector3( -55.0, 15.0,   85.0),
			Vector3( -55.0, 19.0,  185.0),
			Vector3(  15.0, 21.5,   90.0),
		]
	elif track_id == 12:
		# TRACK 12: PUERTO INDUSTRIAL · MUELLES — Muelles planos 0m con ángulos 90° + UN gran puente levadizo súbito (+14m)!
		track_display_name = "Puerto Industrial · Muelles"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  0.0, -165.0),
			Vector3(-135.0,  0.0, -175.0),
			Vector3(-145.0,  0.0, -325.0),
			Vector3(-295.0,  0.0, -315.0),
			Vector3(-305.0, 14.0, -110.0),
			Vector3(-165.0, 14.0,  -85.0),
			Vector3(-175.0,  0.0,   75.0),
			Vector3(-295.0,  0.0,  125.0),
			Vector3(-245.0,  0.0,  245.0),
			Vector3( -80.0,  0.0,  220.0),
			Vector3( -10.0,  0.0,  105.0),
		]
	elif track_id == 13:
		# TRACK 13: VALLE DE SAKURA · PASO — Touge Japonés en bajada-subida doble (pico +28m al este y +22m al sur)!
		track_display_name = "Valle de Sakura · Paso"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  2.0, -105.0),
			Vector3( 115.0,  8.0, -185.0),
			Vector3(  25.0, 18.0, -295.0),
			Vector3( 175.0, 28.0, -355.0),
			Vector3( 305.0, 16.0, -245.0),
			Vector3( 205.0,  6.0, -135.0),
			Vector3( 325.0, 15.0,  -25.0),
			Vector3( 245.0, 22.0,  105.0),
			Vector3( 115.0, 12.0,   65.0),
			Vector3( 105.0,  4.0,  195.0),
			Vector3( -15.0,  0.0,  110.0),
		]
	elif track_id == 14:
		# TRACK 14: CIUDAD CYBER 2099 · NEÓN — Autopista futurista de 2 pisos planos (+22m y +26m) conectados por rampas rápidas!
		track_display_name = "Ciudad Cyber 2099 · Neón"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0, 12.0, -145.0),
			Vector3( 115.0, 22.0, -175.0),
			Vector3( 125.0, 22.0, -335.0),
			Vector3( 285.0, 22.0, -345.0),
			Vector3( 295.0,  4.0, -165.0),
			Vector3( 165.0,  4.0, -145.0),
			Vector3( 175.0, 26.0,   35.0),
			Vector3( 305.0, 26.0,   55.0),
			Vector3( 280.0, 12.0,  215.0),
			Vector3( 115.0,  1.0,  215.0),
			Vector3(  10.0,  0.0,  125.0),
		]
	elif track_id == 15:
		# TRACK 15: BOSQUE ROJO · OTOÑO — Sendero fluido de rally con 3 colinas suaves y curvas rápidas enlazadas!
		track_display_name = "Bosque Rojo · Otoño"
		is_dirt_track = true
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  6.0, -120.0),
			Vector3(-115.0, 12.0, -195.0),
			Vector3(-215.0,  4.0, -145.0),
			Vector3(-255.0, 16.0, -275.0),
			Vector3(-105.0,  6.0, -355.0),
			Vector3(  65.0, 15.0, -285.0),
			Vector3( 105.0,  5.0, -175.0),
			Vector3( 215.0, 11.0,  -95.0),
			Vector3( 155.0,  3.0,   55.0),
			Vector3(  85.0,  6.0,  175.0),
			Vector3( -25.0,  0.0,   95.0),
		]
	elif track_id == 16:
		# TRACK 16: SALAR DE UYUNI · SALAR — 100% Espejo Plano (0.0m absoluto) con curvas kilométricas de altísima velocidad!
		track_display_name = "Salar de Uyuni · Salar"
		is_dirt_track = false
		pts = [
			Vector3(   0.0, 0.0,    0.0),
			Vector3(   0.0, 0.0, -340.0),
			Vector3( 165.0, 0.0, -435.0),
			Vector3( 365.0, 0.0, -355.0),
			Vector3( 435.0, 0.0, -155.0),
			Vector3( 365.0, 0.0,   85.0),
			Vector3( 225.0, 0.0,  245.0),
			Vector3(  45.0, 0.0,  265.0),
			Vector3( -55.0, 0.0,  135.0),
		]
	elif track_id == 17:
		# TRACK 17: ACANTILADO AZUL · CORNISA — Sube por el este hasta +46m sobre el mar y cae en vértigo al sur!
		track_display_name = "Acantilado Azul · Cornisa"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  3.0, -135.0),
			Vector3(  75.0, 11.0, -235.0),
			Vector3( 225.0, 26.0, -295.0),
			Vector3( 345.0, 46.0, -175.0),
			Vector3( 265.0, 44.0,  -45.0),
			Vector3( 135.0, 32.0,  -15.0),
			Vector3( 255.0, 20.0,  105.0),
			Vector3( 165.0,  8.0,  225.0),
			Vector3(  35.0,  2.0,  195.0),
			Vector3( -20.0,  0.0,   90.0),
		]
	elif track_id == 18:
		# TRACK 18: CIRCUITO FÉNIX · GP DESIERTO — Circuito F1 moderno plano-rápido con 3 horquillas cerradas a la izquierda!
		track_display_name = "Circuito Fénix · GP Desierto"
		is_dirt_track = false
		pts = [
			Vector3(   0.0, 0.0,    0.0),
			Vector3(   0.0, 0.0, -165.0),
			Vector3(-145.0, 2.0, -245.0),
			Vector3(-275.0, 1.0, -175.0),
			Vector3(-155.0, 4.0,  -85.0),
			Vector3(-295.0, 2.0,   35.0),
			Vector3(-195.0, 5.0,  165.0),
			Vector3( -55.0, 1.0,  105.0),
			Vector3(-105.0, 2.0,  245.0),
			Vector3(  55.0, 0.5,  245.0),
			Vector3(  25.0, 0.0,  110.0),
		]
	elif track_id == 19:
		# TRACK 19: TUNDRA BOREAL · RALLY HIELO — Rally nórdico rápido con rasantes y saltos cortos (+14m / +4m / +18m / +5m)!
		track_display_name = "Tundra Boreal · Rally Hielo"
		is_dirt_track = true
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  8.0, -155.0),
			Vector3( 135.0, 14.0, -245.0),
			Vector3( 275.0,  4.0, -195.0),
			Vector3( 305.0, 18.0,  -45.0),
			Vector3( 165.0,  5.0,   25.0),
			Vector3( 275.0, 15.0,  155.0),
			Vector3( 135.0,  3.0,  255.0),
			Vector3(  15.0,  9.0,  195.0),
			Vector3( -95.0,  2.0,  135.0),
			Vector3( -25.0,  0.0,   60.0),
		]
	elif track_id == 20:
		# TRACK 20: PIRÁMIDES GIZA · DUNAS — Triángulo Egipcio de rectas veloces + 2 saltos de duna agudos!
		track_display_name = "Pirámides Giza · Dunas"
		is_dirt_track = true
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  0.5, -245.0),
			Vector3(  95.0, 16.0, -385.0),
			Vector3( 275.0,  2.0, -275.0),
			Vector3( 385.0,  1.0, -105.0),
			Vector3( 265.0, 14.0,   65.0),
			Vector3( 155.0,  1.5,  175.0),
			Vector3(  25.0,  0.5,  225.0),
			Vector3( -65.0,  0.0,  120.0),
		]
	elif track_id == 21:
		# TRACK 21: ISLA ESMERALDA · TRÓPICO — Borde costero antihorario con subida tardía en el sur (+18m)!
		track_display_name = "Isla Esmeralda · Trópico"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  0.5, -155.0),
			Vector3(-115.0,  2.0, -255.0),
			Vector3(-275.0,  3.5, -265.0),
			Vector3(-355.0,  6.0, -125.0),
			Vector3(-265.0, 14.0,   25.0),
			Vector3(-145.0, 18.0,   95.0),
			Vector3(-215.0, 12.0,  225.0),
			Vector3( -65.0,  4.0,  245.0),
			Vector3(  15.0,  0.0,  125.0),
		]
	elif track_id == 22:
		# TRACK 22: AUTOPISTA SOLAR · EXPRÉS — Reloj de Arena gigante con viaducto solar plano a +16m!
		track_display_name = "Autopista Solar · Exprés"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  8.0, -265.0),
			Vector3( 125.0, 16.0, -375.0),
			Vector3( 295.0, 16.0, -335.0),
			Vector3( 345.0, 16.0, -165.0),
			Vector3( 195.0,  3.0,  -45.0),
			Vector3( 345.0, 16.0,  105.0),
			Vector3( 285.0, 16.0,  255.0),
			Vector3( 115.0,  5.0,  265.0),
			Vector3( -15.0,  0.0,  145.0),
		]
	elif track_id == 23:
		# TRACK 23: CUMBRE TITANIO · +52m — Doble Cumbre Extrema (+52m -> valle +16m -> segunda cumbre +46m -> 0)!
		track_display_name = "Cumbre Titanio · +52m"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0, 16.0, -135.0),
			Vector3( 125.0, 34.0, -215.0),
			Vector3(  35.0, 52.0, -335.0),
			Vector3( 185.0, 32.0, -395.0),
			Vector3( 325.0, 16.0, -295.0),
			Vector3( 235.0, 30.0, -165.0),
			Vector3( 345.0, 46.0,  -45.0),
			Vector3( 205.0, 30.0,   65.0),
			Vector3( 275.0, 16.0,  195.0),
			Vector3( 115.0,  5.0,  225.0),
			Vector3( -15.0,  0.0,  110.0),
		]
	elif track_id == 24:
		# TRACK 24: APEX FINALE · GRAN CIRCUITO — Obra Maestra de Campeonato: chicana inicial + estadio elevado + doble ápice!
		track_display_name = "Apex Finale · Gran Circuito"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  0.5, -135.0),
			Vector3( -95.0,  4.0, -225.0),
			Vector3(-265.0, 14.0, -285.0),
			Vector3(-315.0,  6.0, -125.0),
			Vector3(-155.0,  2.0,  -55.0),
			Vector3(-255.0, 12.0,   95.0),
			Vector3(-105.0,  4.0,  225.0),
			Vector3(  65.0, 18.0,  165.0),
			Vector3( 205.0, 18.0,  255.0),
			Vector3( 265.0,  8.0,  105.0),
			Vector3( 135.0,  2.0,   25.0),
			Vector3(  25.0,  0.0,   95.0),
		]
	elif track_id == 25:
		# TRACK 25: AMAZONAS · SELVA PROFUNDA — Arranca en loma selvática (+18m), baja al lecho del río (+2m) y serpentea!
		track_display_name = "Amazonas · Selva Profunda"
		is_dirt_track = true
		pts = [
			Vector3(   0.0, 18.0,    0.0),
			Vector3(   0.0, 14.0, -135.0),
			Vector3(-115.0,  6.0, -205.0),
			Vector3( -25.0,  2.0, -315.0),
			Vector3( 125.0,  2.5, -345.0),
			Vector3( 245.0,  9.0, -245.0),
			Vector3( 135.0,  3.0, -155.0),
			Vector3( 265.0, 12.0,  -45.0),
			Vector3( 195.0,  5.0,   95.0),
			Vector3(  75.0,  3.0,   45.0),
			Vector3( 115.0, 11.0,  195.0),
			Vector3( -35.0, 16.0,  155.0),
			Vector3( -20.0, 18.0,   70.0),
		]
	elif track_id == 26:
		# TRACK 26: TEMPLO MAYA · RUINAS SELVA — Terrazas escalonadas de pirámide (0 -> +16m plano -> +32m plano -> +14m plano -> 0)!
		track_display_name = "Templo Maya · Ruinas Selva"
		is_dirt_track = false
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  8.0, -135.0),
			Vector3( 115.0, 16.0, -245.0),
			Vector3( 255.0, 16.0, -235.0),
			Vector3( 305.0, 32.0,  -95.0),
			Vector3( 195.0, 32.0,   -5.0),
			Vector3( 105.0, 32.0,  -65.0),
			Vector3(  65.0, 14.0,   85.0),
			Vector3( 195.0, 14.0,  185.0),
			Vector3(  65.0, 14.0,  255.0),
			Vector3( -85.0,  4.0,  195.0),
			Vector3( -45.0,  0.0,   80.0),
		]
	else:
		# TRACK 0: COSTA DORADA · AVENIDA — Boulevard Costero Plano y Rápido frente al mar (0..3.5m)!
		track_display_name = "Costa Dorada · Avenida"
		is_dirt_track = false
		pts = [
			Vector3(   0.0, 0.0,    0.0),
			Vector3(   0.0, 0.0, -145.0),
			Vector3(  65.0, 1.5, -205.0),
			Vector3( 175.0, 3.5, -195.0),
			Vector3( 235.0, 3.5, -105.0),
			Vector3( 215.0, 2.0,   25.0),
			Vector3( 140.0, 0.5,  105.0),
			Vector3( 185.0, 1.5,  195.0),
			Vector3(  95.0, 0.5,  235.0),
			Vector3(   5.0, 0.0,  175.0),
			Vector3( -22.0, 0.0,   85.0),
		]

	var n: int = pts.size()
	for i in range(n):
		var p_prev: Vector3 = pts[(i - 1 + n) % n]
		var p_curr: Vector3 = pts[i]
		var p_next: Vector3 = pts[(i + 1) % n]
		var tangent: Vector3 = (p_next - p_prev).normalized()
		var handle_len: float = minf(p_curr.distance_to(p_prev), p_curr.distance_to(p_next)) * 0.34
		curve.add_point(p_curr, -tangent * handle_len, tangent * handle_len)
	var p0: Vector3 = pts[0]
	var t0: Vector3 = (pts[1] - pts[n - 1]).normalized()
	var h0: float = minf(p0.distance_to(pts[n - 1]), p0.distance_to(pts[1])) * 0.34
	curve.add_point(p0, -t0 * h0, t0 * h0)

	track_length = curve.get_baked_length()
	_sample_points.resize(SAMPLES)
	_sample_forwards.resize(SAMPLES)
	_sample_dists.resize(SAMPLES)

	for i in range(SAMPLES):
		var d: float = (float(i) / float(SAMPLES)) * track_length
		var p: Vector3 = curve.sample_baked(d)
		var p_ahead: Vector3 = curve.sample_baked(fmod(d + 1.5, track_length))
		var fwd: Vector3 = (p_ahead - p).normalized()
		if fwd.length_squared() < 0.001:
			fwd = Vector3(0, 0, -1)
		_sample_points[i] = p
		_sample_forwards[i] = fwd
		_sample_dists[i] = d

func get_point_at(dist: float) -> Vector3:
	return curve.sample_baked(fposmod(dist, track_length))

func get_surface_profile() -> Dictionary:
	# Física real por bioma para las 27 pistas (v9.0.0)
	if track_id in [9, 19]:
		return {"name": "HIELO ÁRTICO", "grip": 0.50, "brake": 0.65, "drag": 0.94, "wind": 1.6, "bank": 0.0}
	if track_id == 4:
		return {"name": "NIEVE ALPINA", "grip": 0.68, "brake": 0.76, "drag": 1.05, "wind": 1.8, "bank": 2.0}
	if track_id == 25:
		return {"name": "BARRO AMAZÓNICO", "grip": 0.60, "brake": 0.74, "drag": 1.24, "wind": 0.0, "bank": 0.0}
	if track_id in [6, 20]:
		return {"name": "ARENA DUNAS", "grip": 0.70, "brake": 0.80, "drag": 1.22, "wind": 1.5, "bank": 0.0}
	if track_id in [3, 11, 15]:
		return {"name": "TIERRA RALLY", "grip": 0.76, "brake": 0.84, "drag": 1.14, "wind": 0.8, "bank": 2.5}
	if track_id == 16:
		return {"name": "SALAR ESPEJO", "grip": 0.88, "brake": 0.88, "drag": 0.88, "wind": 2.4, "bank": 0.0}
	if track_id == 5:
		return {"name": "BASALTO VOLCÁNICO", "grip": 0.84, "brake": 0.90, "drag": 1.04, "wind": 1.2, "bank": 0.0}
	if track_id == 26:
		return {"name": "PIEDRA MAYA", "grip": 0.86, "brake": 0.92, "drag": 1.05, "wind": 0.0, "bank": 0.0}
	if track_id == 8:
		return {"name": "SÚPER ÓVALO GP", "grip": 1.20, "brake": 1.12, "drag": 0.86, "wind": 0.5, "bank": 11.5}
	if track_id in [10, 22]:
		return {"name": "ALTA VELOCIDAD GP", "grip": 1.16, "brake": 1.10, "drag": 0.90, "wind": 0.9, "bank": 6.5}
	if track_id in [17, 23]:
		return {"name": "CORNISA ALTURA", "grip": 1.02, "brake": 1.02, "drag": 0.96, "wind": 2.6, "bank": 3.5}
	if track_id in [2, 18, 24]:
		return {"name": "ASFALTO GP PRO", "grip": 1.15, "brake": 1.12, "drag": 0.94, "wind": 0.4, "bank": 4.5}
	if track_id in [1, 14]:
		return {"name": "ASFALTO NEÓN MOJADO", "grip": 0.86, "brake": 0.90, "drag": 0.96, "wind": 0.0, "bank": 2.5}
	return {"name": "ASFALTO URBANO", "grip": 1.0, "brake": 1.0, "drag": 1.0, "wind": 0.3, "bank": 1.5}

func is_in_tunnel(dist_on_track: float) -> bool:
	if not (track_id in [0, 1, 2, 3, 9, 14, 23]) or track_length < 10.0:
		return false
	var frac: float = fposmod(dist_on_track, track_length) / track_length
	return frac >= 0.345 and frac <= 0.455

func hit_breakable_cones(world_pos: Vector3, car_vel: Vector3) -> bool:
	var hit_any: bool = false
	for c in _breakable_cones:
		if bool(c["hit"]):
			continue
		var n: Node3D = c["node"] as Node3D
		if not is_instance_valid(n):
			continue
		if n.global_position.distance_squared_to(world_pos) < 6.8:
			c["hit"] = true
			var push: Vector3 = car_vel.normalized() * clampf(car_vel.length() * 0.75, 12.0, 42.0) + Vector3(randf_range(-4.0, 4.0), randf_range(7.0, 13.0), randf_range(-4.0, 4.0))
			c["vel"] = push
			c["spin"] = Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
			c["timer"] = 2.6
			hit_any = true
	return hit_any

func get_forward_at(dist: float) -> Vector3:
	var d1: float = fposmod(dist, track_length)
	var d2: float = fposmod(dist + 1.5, track_length)
	var f: Vector3 = curve.sample_baked(d2) - curve.sample_baked(d1)
	return f.normalized() if f.length_squared() > 0.0001 else Vector3(0, 0, -1)

func get_flat_forward_at(dist: float) -> Vector3:
	var f: Vector3 = get_forward_at(dist)
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3(0, 0, -1)

func get_closest_distance(world_pos: Vector3) -> float:
	return curve.get_closest_offset(world_pos)

func get_minimap_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, SAMPLES, 3):
		var p: Vector3 = _sample_points[i]
		out.append(Vector2(p.x, p.z))
	return out

func get_shortcut_minimap_paths() -> Array[PackedVector2Array]:
	var paths: Array[PackedVector2Array] = []
	for sc in shortcuts:
		var c: Curve3D = sc["curve"] as Curve3D
		var sc_len: float = float(sc["length"])
		var pts := PackedVector2Array()
		for k in range(13):
			var p: Vector3 = c.sample_baked((float(k) / 12.0) * sc_len)
			pts.append(Vector2(p.x, p.z))
		paths.append(pts)
	return paths

func _build_shortcuts_data() -> void:
	shortcuts.clear()
	_boost_pads.clear()
	_shortcut_chevron_mats.clear()

	# 2 Secret Playable Neighborhood Alley Shortcuts per Circuit (scaled proportionally to SAMPLES!)
	var defs: Array = [
		[int(SAMPLES * 0.145), int(SAMPLES * 0.285), "ATAJO CALLEJÓN OAKWOOD"],
		[int(SAMPLES * 0.635), int(SAMPLES * 0.815), "ATAJO RESIDENCIAL SUR"],
	]
	if track_id == 1:
		defs = [
			[int(SAMPLES * 0.125), int(SAMPLES * 0.265), "ATAJO NEO BAY BACKSTREET"],
			[int(SAMPLES * 0.625), int(SAMPLES * 0.810), "ATAJO EXPRÉS PUERTO"],
		]
	elif track_id == 2:
		defs = [
			[int(SAMPLES * 0.135), int(SAMPLES * 0.275), "ATAJO CASINO ALLEY"],
			[int(SAMPLES * 0.655), int(SAMPLES * 0.840), "ATAJO BAHÍA MÓNACO"],
		]
	elif track_id == 3:
		defs = [
			[int(SAMPLES * 0.140), int(SAMPLES * 0.290), "ATAJO CAÑÓN SECO"],
			[int(SAMPLES * 0.620), int(SAMPLES * 0.800), "ATAJO DUNA RALLY"],
		]
	elif track_id == 4:
		defs = [
			[int(SAMPLES * 0.150), int(SAMPLES * 0.300), "ATAJO CUMBRE ALPINA"],
			[int(SAMPLES * 0.640), int(SAMPLES * 0.820), "ATAJO PASO MONTE APEX"],
		]

	for idx in range(defs.size()):
		var entry_i: int = int(defs[idx][0])
		var exit_i: int = int(defs[idx][1])
		var sc_name: String = str(defs[idx][2])

		var p_in: Vector3 = _sample_points[entry_i]
		var f_in: Vector3 = Vector3(_sample_forwards[entry_i].x, 0.0, _sample_forwards[entry_i].z).normalized()
		var r_in: Vector3 = f_in.cross(Vector3.UP).normalized()

		var p_out: Vector3 = _sample_points[exit_i]
		var f_out: Vector3 = Vector3(_sample_forwards[exit_i].x, 0.0, _sample_forwards[exit_i].z).normalized()
		var r_out: Vector3 = f_out.cross(Vector3.UP).normalized()

		var chord: Vector3 = p_out - p_in
		var side_in: float = 1.0 if chord.dot(r_in) >= 0.0 else -1.0
		var side_out: float = 1.0 if (-chord).dot(r_out) >= 0.0 else -1.0

		var pt0: Vector3 = p_in + r_in * (side_in * (ROAD_WIDTH * 0.5 - 1.2))
		var pt3: Vector3 = p_out + r_out * (side_out * (ROAD_WIDTH * 0.5 - 1.2))
		var pt1: Vector3 = pt0.lerp(pt3, 0.30) + r_in * (side_in * 4.0)
		var pt2: Vector3 = pt0.lerp(pt3, 0.70) + r_out * (side_out * 4.0)
		pt1.y = lerpf(p_in.y, p_out.y, 0.33)
		pt2.y = lerpf(p_in.y, p_out.y, 0.67)

		var sc_curve := Curve3D.new()
		sc_curve.bake_interval = 1.6
		var c_pts: Array[Vector3] = [pt0, pt1, pt2, pt3]
		for k in range(4):
			var prev_p: Vector3 = c_pts[maxi(0, k - 1)]
			var curr_p: Vector3 = c_pts[k]
			var next_p: Vector3 = c_pts[mini(3, k + 1)]
			var tan_v: Vector3 = (next_p - prev_p).normalized()
			var h_len: float = curr_p.distance_to(next_p) * 0.25 if k < 3 else curr_p.distance_to(prev_p) * 0.25
			sc_curve.add_point(curr_p, -tan_v * h_len if k > 0 else Vector3.ZERO, tan_v * h_len if k < 3 else Vector3.ZERO)

		var sc_len: float = sc_curve.get_baked_length()
		var mid_p: Vector3 = sc_curve.sample_baked(sc_len * 0.5)
		shortcuts.append({
			"id": idx,
			"name": sc_name,
			"curve": sc_curve,
			"length": sc_len,
			"half_w": 5.8,
			"entry_idx": entry_i,
			"exit_idx": exit_i,
			"side_in": side_in,
			"side_out": side_out,
			"entry_dist": _sample_dists[entry_i],
			"exit_dist": _sample_dists[exit_i],
			"boost_pos": mid_p,
		})
		_boost_pads.append({"pos": mid_p, "radius": 6.5, "name": sc_name})

func _is_shortcut_portal(sample_i: int, side_s: float) -> bool:
	for sc in shortcuts:
		var ei: int = int(sc["entry_idx"])
		var xi: int = int(sc["exit_idx"])
		var s_in: float = float(sc["side_in"])
		var s_out: float = float(sc["side_out"])
		if absi(sample_i - ei) <= 1 and side_s * s_in > 0.0:
			return true
		if absi(sample_i - xi) <= 1 and side_s * s_out > 0.0:
			return true
	return false

func _is_near_shortcut(world_pos: Vector3, margin: float = 11.5) -> bool:
	for sc in shortcuts:
		var c: Curve3D = sc["curve"] as Curve3D
		var off: float = c.get_closest_offset(world_pos)
		var cp: Vector3 = c.sample_baked(off)
		var dx: float = world_pos.x - cp.x
		var dz: float = world_pos.z - cp.z
		if (dx * dx + dz * dz) < (margin * margin):
			return true
	return false

func _has_structure_overlap(world_pos: Vector3, rad: float) -> bool:
	for st in _placed_structures:
		var dx: float = world_pos.x - st.x
		var dz: float = world_pos.z - st.y
		var min_d: float = rad + st.z
		if (dx * dx + dz * dz) < (min_d * min_d):
			return true
	return false

func _register_structure(world_pos: Vector3, rad: float) -> void:
	_placed_structures.append(Vector3(world_pos.x, world_pos.z, rad))

func is_near_shortcut_portal(track_dist: float, side_s: float) -> bool:
	for sc in shortcuts:
		var ed: float = float(sc["entry_dist"])
		var xd: float = float(sc["exit_dist"])
		var s_in: float = float(sc["side_in"])
		var s_out: float = float(sc["side_out"])
		if absf(track_dist - ed) < 7.5 and side_s * s_in > 0.0:
			return true
		if absf(track_dist - xd) < 7.5 and side_s * s_out > 0.0:
			return true
	return false

func is_in_shortcut(world_pos: Vector3) -> Dictionary:
	for sc in shortcuts:
		var c: Curve3D = sc["curve"] as Curve3D
		var sc_len: float = float(sc["length"])
		var hw: float = float(sc["half_w"])
		var off: float = c.get_closest_offset(world_pos)
		if off < 0.2 or off > sc_len - 0.2:
			continue
		var cp: Vector3 = c.sample_baked(off)
		var dx: float = world_pos.x - cp.x
		var dz: float = world_pos.z - cp.z
		var dist_xz: float = sqrt(dx * dx + dz * dz)
		if dist_xz <= hw + 1.4:
			var cp2: Vector3 = c.sample_baked(minf(off + 1.5, sc_len))
			var fwd: Vector3 = (cp2 - cp).normalized()
			var fwd_flat: Vector3 = Vector3(fwd.x, 0.0, fwd.z).normalized()
			var right_v: Vector3 = fwd_flat.cross(Vector3.UP).normalized()
			return {
				"in_shortcut": true,
				"id": int(sc["id"]),
				"name": str(sc["name"]),
				"center": cp,
				"forward": fwd,
				"forward_flat": fwd_flat,
				"right": right_v,
				"half_w": hw,
				"progress": off / maxf(sc_len, 1.0),
			}
	return {"in_shortcut": false}

func check_boost_pad(world_pos: Vector3) -> String:
	for bp in _boost_pads:
		var p: Vector3 = bp["pos"] as Vector3
		var r: float = float(bp["radius"])
		var dx: float = world_pos.x - p.x
		var dz: float = world_pos.z - p.z
		if (dx * dx + dz * dz) < (r * r):
			return str(bp["name"])
	return ""

func check_stunt_ramp(world_pos: Vector3) -> bool:
	for rm in _stunt_ramps:
		var p: Vector3 = rm["pos"] as Vector3
		var dx: float = world_pos.x - p.x
		var dz: float = world_pos.z - p.z
		if (dx * dx + dz * dz) < 14.5:
			return true
	return false

# ============================================================
# PHOTOREALISTIC SUNLIT GRASS & ANIMATED MEDITERRANEAN OCEAN
# ============================================================
func _build_ground_and_water() -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "GroundBody"
	add_child(ground_body)

	var g_mesh := MeshInstance3D.new()
	var g_box := BoxMesh.new()
	g_box.size = Vector3(1100.0, 1.0, 1100.0)
	if track_id in [3, 6, 11, 15, 18, 20]:
		# Desiertos, Cañones y Bosque Otoñal: Suelo fotográfico PBR real de arena/tierra
		var des_mat := StandardMaterial3D.new()
		if track_id == 11:
			des_mat.albedo_color = Color(0.32, 0.16, 0.12) # Cañón Nocturno
		elif track_id == 15:
			des_mat.albedo_color = Color(0.54, 0.28, 0.14) # Bosque Rojo Otoñal
		elif track_id == 20 or track_id == 6:
			des_mat.albedo_color = Color(1.0, 0.84, 0.54) # Sahara / Giza Dorado
		elif track_id == 18:
			des_mat.albedo_color = Color(0.86, 0.64, 0.44) # Fénix Árido
		else:
			des_mat.albedo_color = Color(0.95, 0.74, 0.54) # Canyon Rally
		des_mat.roughness = 0.92
		des_mat.metallic = 0.0
		des_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if ResourceLoader.exists("res://assets_pro/biomes/sand_color.jpg"):
			des_mat.albedo_texture = load("res://assets_pro/biomes/sand_color.jpg")
			des_mat.uv1_scale = Vector3(75.0, 75.0, 75.0)
		if ResourceLoader.exists("res://assets_pro/biomes/sand_normal.jpg"):
			des_mat.normal_enabled = true
			des_mat.normal_texture = load("res://assets_pro/biomes/sand_normal.jpg")
			des_mat.normal_scale = 1.35
		g_mesh.material_override = des_mat
	elif track_id in [4, 9, 16, 19, 23]:
		# Nieve Alpina (4), Glaciar (9), Salar de Uyuni (16), Tundra (19), Cumbre Titanio (23)
		var snow_mat := StandardMaterial3D.new()
		if track_id == 16:
			snow_mat.albedo_color = Color(0.99, 0.99, 0.98) # Salar blanco brillante
			snow_mat.roughness = 0.22; snow_mat.metallic = 0.12
		elif track_id == 9 or track_id == 19:
			snow_mat.albedo_color = Color(0.82, 0.94, 1.0) # Hielo ártico / Tundra
			snow_mat.roughness = 0.28; snow_mat.metallic = 0.20
		else:
			snow_mat.albedo_color = Color(0.95, 0.98, 1.0)
			snow_mat.roughness = 0.78; snow_mat.metallic = 0.05
		if ResourceLoader.exists("res://assets_pro/biomes/snow_color.jpg"):
			snow_mat.albedo_texture = load("res://assets_pro/biomes/snow_color.jpg")
			snow_mat.uv1_scale = Vector3(65.0, 65.0, 65.0)
		if ResourceLoader.exists("res://assets_pro/biomes/snow_normal.jpg"):
			snow_mat.normal_enabled = true
			snow_mat.normal_texture = load("res://assets_pro/biomes/snow_normal.jpg")
			snow_mat.normal_scale = 1.25
		g_mesh.material_override = snow_mat
	elif track_id == 5:
		# VOLCÁN INFERNO (5): Ceniza volcánica obsidiana con brillo tenue magmático
		var volc_mat := StandardMaterial3D.new()
		volc_mat.albedo_color = Color(0.11, 0.08, 0.08)
		volc_mat.roughness = 0.88
		volc_mat.emission_enabled = true
		volc_mat.emission = Color(0.32, 0.07, 0.02)
		volc_mat.emission_energy_multiplier = 0.35
		if ResourceLoader.exists("res://assets_pro/biomes/sand_normal.jpg"):
			volc_mat.normal_enabled = true
			volc_mat.normal_texture = load("res://assets_pro/biomes/sand_normal.jpg")
			volc_mat.uv1_scale = Vector3(60.0, 60.0, 60.0)
		g_mesh.material_override = volc_mat
	elif track_id in [1, 12, 14]:
		# NEO DISTRITO (1), PUERTO INDUSTRIAL (12), CYBER 2099 (14): Suelo urbano nocturno oscuro reflectante
		var urb_mat := StandardMaterial3D.new()
		urb_mat.albedo_color = Color(0.06, 0.06, 0.14) if track_id == 14 else (Color(0.16, 0.18, 0.20) if track_id == 12 else Color(0.07, 0.08, 0.11))
		urb_mat.roughness = 0.32 if track_id == 14 else 0.44
		urb_mat.metallic = 0.22 if track_id == 14 else 0.16
		g_mesh.material_override = urb_mat
	elif track_id == 13:
		# VALLE DE SAKURA (13): Pradera cálida con pétalos rosados
		var sak_mat := StandardMaterial3D.new()
		sak_mat.albedo_color = Color(0.56, 0.48, 0.50)
		sak_mat.roughness = 0.86
		g_mesh.material_override = sak_mat
	else:
		var g_mat := ShaderMaterial.new()
		g_mat.shader = GrassShader
		var gr_col: String = "res://assets_pro/street/grass/Grass004_1K-JPG_Color.jpg"
		var gr_nrm: String = "res://assets_pro/street/grass/Grass004_1K-JPG_NormalGL.jpg"
		var gr_rgh: String = "res://assets_pro/street/grass/Grass004_1K-JPG_Roughness.jpg"
		if ResourceLoader.exists(gr_col):
			g_mat.set_shader_parameter("tex_albedo", load(gr_col))
			if ResourceLoader.exists(gr_nrm): g_mat.set_shader_parameter("tex_normal", load(gr_nrm))
			if ResourceLoader.exists(gr_rgh): g_mat.set_shader_parameter("tex_roughness", load(gr_rgh))
			g_mat.set_shader_parameter("use_pbr_tex", true)
		g_mesh.material_override = g_mat
	var ground_mat: Material = g_mesh.material_override
	if track_id == 0:
		# Fallback si no está presente el GLB de Blender
		_build_miami_aaa_terrain(ground_body)
	else:
		# v7.3.1: Dividir el suelo visual en 6x6 losas de 185m (evita que el frustum culling de WebGL2/Android oculte el terreno gigante!)
		var tile_sz: float = 185.0
		var tile_box := BoxMesh.new()
		tile_box.size = Vector3(tile_sz, 1.0, tile_sz)
		for tx in range(-3, 3):
			for tz in range(-3, 3):
				var tm := MeshInstance3D.new()
				tm.mesh = tile_box
				tm.material_override = ground_mat
				tm.position = Vector3(130.0 + (float(tx) + 0.5) * tile_sz, -0.95, (float(tz) + 0.5) * tile_sz)
				tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ground_body.add_child(tm)
	g_mesh.free()

	var g_col := CollisionShape3D.new()
	var g_sh := BoxShape3D.new()
	g_sh.size = Vector3(1100.0, 1.0, 1100.0)
	g_col.shape = g_sh
	g_col.position = Vector3(130.0, -0.70, 0.0)
	ground_body.add_child(g_col)

	# Pistas costeras con malecón y océano (0, 2, 12, 17, 21)
	if track_id in [0, 2, 12, 17, 21]:
		var seawall := MeshInstance3D.new()
		var swb := BoxMesh.new()
		swb.size = Vector3(4.0, 1.2, 1100.0)
		var swm := StandardMaterial3D.new()
		swm.albedo_color = Color(0.76, 0.74, 0.68)
		swm.roughness = 0.85
		swb.material = swm
		seawall.mesh = swb
		seawall.position = Vector3(-420.0, -0.1, 0.0)
		add_child(seawall)

		var ocean_root := Node3D.new()
		ocean_root.name = "OceanWaterTiles"
		add_child(ocean_root)
		var wp := PlaneMesh.new()
		wp.size = Vector2(600.0, 600.0)
		var wmat := ShaderMaterial.new()
		wmat.shader = OceanShader
		for ox in range(-2, 2):
			for oz in range(-2, 2):
				var wt := MeshInstance3D.new()
				wt.mesh = wp
				wt.material_override = wmat
				wt.position = Vector3(-1620.0 + (float(ox) + 0.5) * 600.0, -0.45, (float(oz) + 0.5) * 600.0)
				wt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ocean_root.add_child(wt)

func _build_miami_aaa_terrain(parent: Node3D) -> void:
	# Terreno 3D costero esculpido con malla real (SurfaceTool + vertex-color biome blend + AO bajo carretera!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gx_n: int = 52
	var gz_n: int = 52
	var x_min: float = -440.0
	var x_max: float = 680.0
	var z_min: float = -540.0
	var z_max: float = 540.0
	var verts: Array[Vector3] = []
	var cols: Array[Color] = []
	var uvs: Array[Vector2] = []
	verts.resize((gx_n + 1) * (gz_n + 1))
	cols.resize((gx_n + 1) * (gz_n + 1))
	uvs.resize((gx_n + 1) * (gz_n + 1))

	for iz in range(gz_n + 1):
		var fz: float = float(iz) / float(gz_n)
		var wz: float = lerpf(z_min, z_max, fz)
		for ix in range(gx_n + 1):
			var fx: float = float(ix) / float(gx_n)
			var wx: float = lerpf(x_min, x_max, fx)
			var min_d_sq: float = 1e9
			var near_y: float = 0.0
			for si in range(0, _sample_points.size(), 3):
				var sp: Vector3 = _sample_points[si]
				var dx: float = wx - sp.x
				var dz: float = wz - sp.z
				var d2: float = dx * dx + dz * dz
				if d2 < min_d_sq:
					min_d_sq = d2
					near_y = sp.y
			var min_d: float = sqrt(min_d_sq)
			var hill_n: float = (sin(wx * 0.011 + wz * 0.008) * 0.55 + cos(wx * 0.023 - wz * 0.019) * 0.45)
			var inland_fac: float = clampf((wx - 220.0) / 360.0, 0.0, 1.0)
			var beach_fac: float = clampf((-210.0 - wx) / 180.0, 0.0, 1.0)
			var raw_h: float = -0.46 + inland_fac * (4.0 + hill_n * 11.0) + maxf(0.0, hill_n) * 1.8 - beach_fac * 1.65
			var road_blend: float = smoothstep(18.0, 48.0, min_d)
			var h: float = lerpf(near_y - 0.52, raw_h, road_blend)
			if min_d < 22.0:
				h = minf(h, near_y - 0.50)

			var col_grass := Color(0.24, 0.36, 0.20)
			var col_dune := Color(0.76, 0.68, 0.52)
			var col_hill := Color(0.20, 0.30, 0.18)
			var vc: Color = col_grass.lerp(col_hill, inland_fac * 0.7)
			vc = vc.lerp(col_dune, clampf(beach_fac * 1.15, 0.0, 1.0))
			var road_ao: float = lerpf(0.58, 1.0, smoothstep(10.0, 28.0, min_d))
			vc = Color(vc.r * road_ao, vc.g * road_ao, vc.b * road_ao, 1.0)

			var idx: int = iz * (gx_n + 1) + ix
			verts[idx] = Vector3(wx, h, wz)
			cols[idx] = vc
			uvs[idx] = Vector2(fx * 55.0, fz * 55.0)

	for iz in range(gz_n):
		for ix in range(gx_n):
			var i00: int = iz * (gx_n + 1) + ix
			var i10: int = i00 + 1
			var i01: int = i00 + (gx_n + 1)
			var i11: int = i01 + 1
			for tri in [[i00, i10, i11], [i00, i11, i01]]:
				for vi in tri:
					st.set_color(cols[vi])
					st.set_uv(uvs[vi])
					st.add_vertex(verts[vi])

	st.generate_normals()
	var t_mesh := MeshInstance3D.new()
	t_mesh.name = "MiamiAAASculptedTerrain"
	t_mesh.mesh = st.commit()
	var t_mat := StandardMaterial3D.new()
	t_mat.vertex_color_use_as_albedo = true
	t_mat.roughness = 0.90
	t_mat.metallic = 0.0
	t_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ResourceLoader.exists("res://assets_pro/street/grass/Grass004_1K-JPG_Color.jpg"):
		t_mat.albedo_texture = load("res://assets_pro/street/grass/Grass004_1K-JPG_Color.jpg") as Texture2D
	t_mesh.material_override = t_mat
	t_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t_mesh.extra_cull_margin = 60.0
	parent.add_child(t_mesh)

func _build_miami_aaa_reflection_probes() -> void:
	# 4 ReflectionProbes pre-horneados (UPDATE_ONCE = 0 costo por frame!) para reflejos reales de edificios y mar!
	if _sample_points.size() < 20:
		return
	var probes_root := Node3D.new()
	probes_root.name = "MiamiReflectionProbes"
	add_child(probes_root)
	for frac in [0.04, 0.28, 0.54, 0.78]:
		var d: Dictionary = _sig_road_pose(int(float(SAMPLES) * float(frac)))
		var p: Vector3 = d["p"] as Vector3
		var rp := ReflectionProbe.new()
		rp.update_mode = ReflectionProbe.UPDATE_ONCE
		rp.intensity = 0.85
		rp.max_distance = 320.0
		rp.size = Vector3(260.0, 95.0, 260.0)
		rp.box_projection = true
		rp.position = p + Vector3(0.0, 14.0, 0.0)
		probes_root.add_child(rp)

# ============================================================
# 3D ELEVATED ASPHALT RIBBON, VIADUCT EMBANKMENTS & PUARDRAILS
# ============================================================
func _build_road_and_guardrails() -> void:
	# v7.3.1: Construir AsphaltRoad en 26 tramos independientes de ~44m (10 samples/tramo) centrados en su propio origen local
	# Esto elimina al 100% el frustum-culling de malla gigante en WebGL2 y Android y mejora el rendimiento!
	var road_chunk_size: int = 10
	var road_chunks_root := Node3D.new()
	road_chunks_root.name = "AsphaltRoad"
	add_child(road_chunks_root)

	var st_walls := SurfaceTool.new()
	st_walls.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_embank := SurfaceTool.new()
	st_embank.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_w: float = ROAD_WIDTH * 0.5
	var rail_offset: float = half_w + 0.65
	var rail_thick: float = 0.45
	# Low realistic 0.26m American residential concrete curb visually (NO tall highway wall blocking houses!),
	# while keeping the 3.8m invisible safety collision wall so cars still NEVER leave the street!
	var rail_h: float = 0.26
	var col_h: float = 3.8
	var road_col_verts := PackedVector3Array()
	var wall_col_verts := PackedVector3Array()

	var road_chunk_meshes: Array[MeshInstance3D] = []
	for c_start in range(0, SAMPLES, road_chunk_size):
		var c_end: int = mini(c_start + road_chunk_size, SAMPLES)
		var chunk_center := Vector3.ZERO
		for ci in range(c_start, c_end):
			chunk_center += _sample_points[ci]
		chunk_center /= float(maxi(1, c_end - c_start))

		var st_chunk := SurfaceTool.new()
		st_chunk.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(c_start, c_end):
			var i_next: int = (i + 1) % SAMPLES
			var p0: Vector3 = _sample_points[i]
			var p1: Vector3 = _sample_points[i_next]
			var f0: Vector3 = _sample_forwards[i]
			var f1: Vector3 = _sample_forwards[i_next]
			var r0: Vector3 = f0.cross(Vector3.UP).normalized()
			var r1: Vector3 = f1.cross(Vector3.UP).normalized()
			var n0: Vector3 = r0.cross(f0).normalized()
			var n1: Vector3 = r1.cross(f1).normalized()

			var d0: float = _sample_dists[i]
			var d1: float = track_length if i_next == 0 else _sample_dists[i_next]

			var bl: Vector3 = p0 - r0 * half_w + Vector3(0, 0.06, 0) - chunk_center
			var br: Vector3 = p0 + r0 * half_w + Vector3(0, 0.06, 0) - chunk_center
			var tl: Vector3 = p1 - r1 * half_w + Vector3(0, 0.06, 0) - chunk_center
			var tr: Vector3 = p1 + r1 * half_w + Vector3(0, 0.06, 0) - chunk_center

			st_chunk.set_normal(n0); st_chunk.set_uv(Vector2(0.0, d0)); st_chunk.add_vertex(bl)
			st_chunk.set_normal(n1); st_chunk.set_uv(Vector2(0.0, d1)); st_chunk.add_vertex(tl)
			st_chunk.set_normal(n1); st_chunk.set_uv(Vector2(1.0, d1)); st_chunk.add_vertex(tr)

			st_chunk.set_normal(n0); st_chunk.set_uv(Vector2(0.0, d0)); st_chunk.add_vertex(bl)
			st_chunk.set_normal(n1); st_chunk.set_uv(Vector2(1.0, d1)); st_chunk.add_vertex(tr)
			st_chunk.set_normal(n0); st_chunk.set_uv(Vector2(1.0, d0)); st_chunk.add_vertex(br)
		st_chunk.generate_tangents()
		var c_mi := MeshInstance3D.new()
		c_mi.name = "RoadChunk_%d" % c_start
		c_mi.mesh = st_chunk.commit()
		c_mi.position = chunk_center
		c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		road_chunks_root.add_child(c_mi)
		road_chunk_meshes.append(c_mi)

	for i in range(SAMPLES):
		var i_next: int = (i + 1) % SAMPLES
		var p0: Vector3 = _sample_points[i]
		var p1: Vector3 = _sample_points[i_next]
		var f0: Vector3 = _sample_forwards[i]
		var f1: Vector3 = _sample_forwards[i_next]
		var r0: Vector3 = f0.cross(Vector3.UP).normalized()
		var r1: Vector3 = f1.cross(Vector3.UP).normalized()

		# Solid road surface collision triangles placed -0.35m under visual asphalt so uphill move_and_slide NEVER snags!
		var cbl: Vector3 = p0 - r0 * (rail_offset + 0.5) + Vector3(0, -0.35, 0)
		var cbr: Vector3 = p0 + r0 * (rail_offset + 0.5) + Vector3(0, -0.35, 0)
		var ctl: Vector3 = p1 - r1 * (rail_offset + 0.5) + Vector3(0, -0.35, 0)
		var ctr: Vector3 = p1 + r1 * (rail_offset + 0.5) + Vector3(0, -0.35, 0)
		road_col_verts.append(cbl); road_col_verts.append(ctl); road_col_verts.append(ctr)
		road_col_verts.append(cbl); road_col_verts.append(ctr); road_col_verts.append(cbr)

		for side in [-1.0, 1.0]:
			var s: float = float(side)
			if _is_shortcut_portal(i, s):
				continue
			var w_b0: Vector3 = p0 + r0 * (rail_offset * s)
			var w_b1: Vector3 = p1 + r1 * (rail_offset * s)
			var w_t0: Vector3 = w_b0 + Vector3(0, rail_h, 0)
			var w_t1: Vector3 = w_b1 + Vector3(0, rail_h, 0)

			var o_b0: Vector3 = p0 + r0 * ((rail_offset + rail_thick) * s)
			var o_b1: Vector3 = p1 + r1 * ((rail_offset + rail_thick) * s)
			var o_t0: Vector3 = o_b0 + Vector3(0, rail_h, 0)
			var o_t1: Vector3 = o_b1 + Vector3(0, rail_h, 0)

			var c_t0: Vector3 = w_b0 + Vector3(0, col_h, 0)
			var c_t1: Vector3 = w_b1 + Vector3(0, col_h, 0)

			var inward: Vector3 = -r0 * s
			st_walls.set_normal(inward)
			if s > 0.0:
				st_walls.add_vertex(w_b0); st_walls.add_vertex(w_t0); st_walls.add_vertex(w_t1)
				st_walls.add_vertex(w_b0); st_walls.add_vertex(w_t1); st_walls.add_vertex(w_b1)
				wall_col_verts.append(w_b0); wall_col_verts.append(c_t0); wall_col_verts.append(c_t1)
				wall_col_verts.append(w_b0); wall_col_verts.append(c_t1); wall_col_verts.append(w_b1)
			else:
				st_walls.add_vertex(w_b0); st_walls.add_vertex(w_t1); st_walls.add_vertex(w_t0)
				st_walls.add_vertex(w_b0); st_walls.add_vertex(w_b1); st_walls.add_vertex(w_t1)
				wall_col_verts.append(w_b0); wall_col_verts.append(c_t1); wall_col_verts.append(c_t0)
				wall_col_verts.append(w_b0); wall_col_verts.append(w_b1); wall_col_verts.append(c_t1)

			st_walls.set_normal(Vector3.UP)
			st_walls.add_vertex(w_t0); st_walls.add_vertex(w_t1); st_walls.add_vertex(o_t1)
			st_walls.add_vertex(w_t0); st_walls.add_vertex(o_t1); st_walls.add_vertex(o_t0)

			st_walls.set_normal(r0 * s)
			st_walls.add_vertex(o_b0); st_walls.add_vertex(o_t1); st_walls.add_vertex(o_t0)
			st_walls.add_vertex(o_b0); st_walls.add_vertex(o_b1); st_walls.add_vertex(o_t1)

			# Solid concrete viaduct / hillside embankment skirt down to y=-1.0 where track is elevated!
			if p0.y > 0.05 or p1.y > 0.05:
				var e_bot0 := Vector3(o_b0.x, -1.0, o_b0.z) + r0 * (s * 2.2)
				var e_bot1 := Vector3(o_b1.x, -1.0, o_b1.z) + r1 * (s * 2.2)
				st_embank.set_normal(r0 * s)
				st_embank.add_vertex(o_b0); st_embank.add_vertex(e_bot1); st_embank.add_vertex(e_bot0)
				st_embank.add_vertex(o_b0); st_embank.add_vertex(o_b1); st_embank.add_vertex(e_bot1)

	var road_mi := MeshInstance3D.new() # Holder temporal para aplicar AsphaltShader PRO a TODAS las 27 pistas!
	var road_mat := ShaderMaterial.new()
	road_mat.shader = AsphaltShader
	_road_mat = road_mat

	# Perfil de carretera único para cada una de las 27 pistas:
	# [road_style (0=Ciudad, 1=GP Bordillos FIA, 2=Rally/Hielo/Natural), surface_tint, center_line_color, kerb_a, kerb_b, wetness, tex_mode]
	var r_style: float = 0.0
	var s_tint := Vector3(1.0, 1.0, 1.0)
	var l_col := Vector3(0.92, 0.70, 0.14)
	var k_a := Vector3(0.86, 0.14, 0.14)
	var k_b := Vector3(0.95, 0.96, 0.98)
	var r_wet: float = 0.18
	var tex_mode: String = "asphalt"

	if track_id in [3, 6, 11, 15, 19, 20, 25]:
		r_style = 2.0
		tex_mode = "sand" if (track_id in [6, 20]) else "dirt"
		r_wet = 0.55 if track_id == 25 else (0.35 if track_id == 19 else 0.08)
		if track_id == 6 or track_id == 20:
			s_tint = Vector3(1.18, 0.96, 0.62); l_col = Vector3(0.74, 0.56, 0.30); k_a = Vector3(0.82, 0.62, 0.34); k_b = Vector3(0.94, 0.78, 0.48)
		elif track_id == 11:
			s_tint = Vector3(0.68, 0.38, 0.28); l_col = Vector3(1.0, 0.68, 0.14); k_a = Vector3(0.42, 0.20, 0.14); k_b = Vector3(0.62, 0.32, 0.20)
		elif track_id == 25:
			s_tint = Vector3(0.56, 0.42, 0.26); l_col = Vector3(0.32, 0.48, 0.24); k_a = Vector3(0.24, 0.42, 0.18); k_b = Vector3(0.38, 0.28, 0.16)
		elif track_id == 15:
			s_tint = Vector3(0.82, 0.50, 0.28); l_col = Vector3(0.92, 0.42, 0.12); k_a = Vector3(0.78, 0.26, 0.10); k_b = Vector3(0.88, 0.58, 0.16)
		elif track_id == 19:
			s_tint = Vector3(0.86, 0.96, 1.05); l_col = Vector3(0.18, 0.92, 0.68); k_a = Vector3(0.56, 0.76, 0.88); k_b = Vector3(0.86, 0.94, 1.0)
		else:
			s_tint = Vector3(1.08, 0.72, 0.48); l_col = Vector3(0.82, 0.44, 0.22); k_a = Vector3(0.76, 0.34, 0.18); k_b = Vector3(0.92, 0.56, 0.32)
	elif track_id in [4, 9, 16, 23]:
		r_style = 2.0 if track_id in [9, 16] else 1.0
		tex_mode = "snow" if track_id in [9, 16] else "alpine"
		if track_id == 16:
			s_tint = Vector3(1.12, 1.15, 1.18); l_col = Vector3(0.36, 0.84, 0.98); k_a = Vector3(0.82, 0.92, 0.98); k_b = Vector3(0.98, 0.99, 1.0); r_wet = 0.78
		elif track_id == 9:
			s_tint = Vector3(0.72, 0.98, 1.15); l_col = Vector3(0.18, 0.88, 1.0); k_a = Vector3(0.36, 0.80, 0.98); k_b = Vector3(0.84, 0.96, 1.0); r_wet = 0.88
		elif track_id == 23:
			s_tint = Vector3(0.78, 0.84, 0.94); l_col = Vector3(0.22, 0.78, 1.0); k_a = Vector3(0.16, 0.56, 0.92); k_b = Vector3(0.90, 0.94, 0.98); r_wet = 0.32
		else:
			s_tint = Vector3(0.84, 0.88, 0.94); l_col = Vector3(0.92, 0.22, 0.20); k_a = Vector3(0.86, 0.16, 0.16); k_b = Vector3(0.95, 0.97, 1.0); r_wet = 0.26
	elif track_id == 5:
		r_style = 2.0; tex_mode = "asphalt"; r_wet = 0.42
		s_tint = Vector3(0.55, 0.42, 0.40); l_col = Vector3(1.0, 0.32, 0.04); k_a = Vector3(0.96, 0.26, 0.04); k_b = Vector3(0.12, 0.10, 0.10)
	elif track_id == 26:
		r_style = 2.0; tex_mode = "alpine"; r_wet = 0.36
		s_tint = Vector3(0.54, 0.62, 0.48); l_col = Vector3(1.0, 0.62, 0.16); k_a = Vector3(0.36, 0.48, 0.28); k_b = Vector3(0.58, 0.56, 0.44)
	elif track_id in [2, 8, 10, 13, 14, 17, 18, 21, 22, 24]:
		# Circuitos GP, Estadios, Sakura, Cyber 2099, Santorini, Solar, Apex Finale -> Bordillos FIA pintados de alto contraste!
		r_style = 1.0; tex_mode = "asphalt"
		if track_id == 2:
			s_tint = Vector3(0.88, 0.88, 0.90); l_col = Vector3(0.96, 0.96, 0.96); k_a = Vector3(0.88, 0.12, 0.14); k_b = Vector3(0.96, 0.96, 0.96); r_wet = 0.20
		elif track_id == 8:
			s_tint = Vector3(0.92, 0.94, 0.98); l_col = Vector3(1.0, 0.82, 0.14); k_a = Vector3(0.12, 0.42, 0.92); k_b = Vector3(0.96, 0.96, 0.98); r_wet = 0.16
		elif track_id == 10:
			s_tint = Vector3(0.86, 0.88, 0.90); l_col = Vector3(0.96, 0.96, 0.96); k_a = Vector3(0.08, 0.64, 0.28); k_b = Vector3(0.88, 0.14, 0.16); r_wet = 0.18
		elif track_id == 13:
			s_tint = Vector3(0.86, 0.82, 0.86); l_col = Vector3(1.0, 0.62, 0.78); k_a = Vector3(0.90, 0.16, 0.18); k_b = Vector3(0.98, 0.86, 0.90); r_wet = 0.28
		elif track_id == 14:
			s_tint = Vector3(0.62, 0.58, 0.78); l_col = Vector3(0.14, 1.0, 0.56); k_a = Vector3(0.76, 0.16, 1.0); k_b = Vector3(0.10, 0.96, 0.54); r_wet = 0.94
		elif track_id == 17:
			s_tint = Vector3(0.88, 0.92, 0.98); l_col = Vector3(0.98, 0.98, 1.0); k_a = Vector3(0.10, 0.42, 0.94); k_b = Vector3(0.98, 0.98, 1.0); r_wet = 0.24
		elif track_id == 18:
			s_tint = Vector3(0.82, 0.78, 0.74); l_col = Vector3(1.0, 0.76, 0.22); k_a = Vector3(0.68, 0.20, 0.94); k_b = Vector3(1.0, 0.80, 0.24); r_wet = 0.22
		elif track_id == 21:
			s_tint = Vector3(0.82, 0.88, 0.86); l_col = Vector3(1.0, 0.30, 0.56); k_a = Vector3(0.10, 0.78, 0.68); k_b = Vector3(0.98, 0.96, 0.90); r_wet = 0.34
		elif track_id == 22:
			s_tint = Vector3(0.82, 0.88, 0.98); l_col = Vector3(0.24, 0.78, 1.0); k_a = Vector3(0.10, 0.34, 0.78); k_b = Vector3(0.96, 0.82, 0.22); r_wet = 0.24
		else: # 24 Apex Finale
			s_tint = Vector3(0.72, 0.72, 0.76); l_col = Vector3(1.0, 0.82, 0.18); k_a = Vector3(0.98, 0.78, 0.16); k_b = Vector3(0.10, 0.10, 0.12); r_wet = 0.45
	else:
		# Pistas Urbanas / Puerto / Selva Asfalto (0 Miami, 1 Tokyo, 7 Selva, 12 Puerto)
		r_style = 0.0; tex_mode = "asphalt"
		if track_id == 1:
			s_tint = Vector3(0.78, 0.82, 0.92); l_col = Vector3(0.14, 0.92, 1.0); r_wet = 0.96
		elif track_id == 12:
			s_tint = Vector3(0.86, 0.86, 0.84); l_col = Vector3(0.96, 0.74, 0.12); r_wet = 0.44
		elif track_id == 7:
			s_tint = Vector3(0.78, 0.86, 0.78); l_col = Vector3(0.86, 0.92, 0.42); r_wet = 0.62
		else:
			s_tint = Vector3(0.96, 0.94, 0.92); l_col = Vector3(0.96, 0.76, 0.16); r_wet = 0.22

	var p_col: String = "res://assets_pro/brooklyn/asphalt/Asphalt012_1K-JPG_Color.jpg"
	var p_nrm: String = "res://assets_pro/brooklyn/asphalt/Asphalt012_1K-JPG_NormalGL.jpg"
	var p_rgh: String = "res://assets_pro/brooklyn/asphalt/Asphalt012_1K-JPG_Roughness.jpg"
	if tex_mode == "sand":
		p_col = "res://assets_pro/biomes/sand_color.jpg"; p_nrm = "res://assets_pro/biomes/sand_normal.jpg"
	elif tex_mode == "dirt":
		p_col = "res://assets_pro/biomes/dirt_color.jpg"; p_nrm = "res://assets_pro/biomes/dirt_normal.jpg"
	elif tex_mode == "snow":
		p_col = "res://assets_pro/biomes/snow_color.jpg"; p_nrm = "res://assets_pro/biomes/snow_normal.jpg"
	elif tex_mode == "alpine":
		p_col = "res://assets_pro/biomes/alpine_color.jpg"; p_nrm = "res://assets_pro/biomes/alpine_normal.jpg"
	elif not ResourceLoader.exists(p_col):
		p_col = "res://assets_pro/asphalt_2k/Asphalt025C_2K-JPG_Color.jpg"
		p_nrm = "res://assets_pro/asphalt_2k/Asphalt025C_2K-JPG_NormalGL.jpg"
		p_rgh = "res://assets_pro/asphalt_2k/Asphalt025C_2K-JPG_Roughness.jpg"
	if ResourceLoader.exists(p_col) and ResourceLoader.exists(p_nrm):
		road_mat.set_shader_parameter("tex_albedo", load(p_col))
		road_mat.set_shader_parameter("tex_normal", load(p_nrm))
		if ResourceLoader.exists(p_rgh):
			road_mat.set_shader_parameter("tex_roughness", load(p_rgh))
		road_mat.set_shader_parameter("use_pbr_tex", true)
	var sw_col_p: String = "res://assets_pro/street/sidewalk/Concrete034_1K-JPG_Color.jpg"
	if ResourceLoader.exists(sw_col_p):
		road_mat.set_shader_parameter("tex_sidewalk", load(sw_col_p))
		road_mat.set_shader_parameter("use_sidewalk_tex", true)
	road_mat.set_shader_parameter("wetness", r_wet)
	road_mat.set_shader_parameter("surface_tint", s_tint)
	road_mat.set_shader_parameter("center_line_color", l_col)
	road_mat.set_shader_parameter("kerb_col_a", k_a)
	road_mat.set_shader_parameter("kerb_col_b", k_b)
	road_mat.set_shader_parameter("road_style", r_style)
	road_mi.material_override = road_mat
	var chosen_road_mat: Material = road_mi.material_override
	for c_mi in road_chunk_meshes:
		c_mi.material_override = chosen_road_mat
	road_mi.free()

	# Solid 3D elevated road surface collider
	var road_body := StaticBody3D.new()
	road_body.name = "RoadSurfaceCollision"
	var rcol := CollisionShape3D.new()
	var rpoly := ConcavePolygonShape3D.new()
	rpoly.set_faces(road_col_verts)
	rcol.shape = rpoly
	road_body.add_child(rcol)
	add_child(road_body)

	var wall_mi := MeshInstance3D.new()
	wall_mi.name = "Puardrails"
	wall_mi.mesh = st_walls.commit()
	var curb_tints: Array[Color] = [
		Color(0.28, 0.86, 0.86), Color(0.18, 0.24, 0.42), Color(0.88, 0.22, 0.20),
		Color(0.76, 0.40, 0.22), Color(0.84, 0.88, 0.94), Color(0.28, 0.12, 0.10),
		Color(0.92, 0.76, 0.44), Color(0.22, 0.56, 0.28), Color(0.18, 0.48, 0.88),
		Color(0.58, 0.88, 0.98), Color(0.20, 0.68, 0.34), Color(0.42, 0.26, 0.18),
		Color(0.86, 0.66, 0.16), Color(0.92, 0.36, 0.48), Color(0.62, 0.18, 0.92),
		Color(0.82, 0.34, 0.14), Color(0.94, 0.96, 0.99), Color(0.22, 0.52, 0.88),
		Color(0.84, 0.68, 0.46), Color(0.32, 0.84, 0.72), Color(0.90, 0.74, 0.36),
		Color(0.18, 0.78, 0.68), Color(0.22, 0.56, 0.92), Color(0.72, 0.78, 0.88),
		Color(0.92, 0.76, 0.24), Color(0.34, 0.50, 0.26), Color(0.56, 0.60, 0.44),
	]
	var ct: Color = curb_tints[clampi(track_id, 0, curb_tints.size() - 1)]
	var curb_mat: StandardMaterial3D = _make_triplanar_pbr("res://assets_pro/street/sidewalk/Concrete034_1K-JPG", ct, 0.38, 0.82)
	curb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wall_mi.material_override = curb_mat
	add_child(wall_mi)

	var emb_mi := MeshInstance3D.new()
	emb_mi.name = "RoadEmbankments"
	emb_mi.mesh = st_embank.commit()
	var emb_mat: StandardMaterial3D = _make_triplanar_pbr("res://assets_pro/brooklyn/concrete/Concrete031_1K-JPG", Color(0.68, 0.68, 0.66), 0.22, 0.88)
	emb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	emb_mi.material_override = emb_mat
	add_child(emb_mi)

	var wall_body := StaticBody3D.new()
	wall_body.name = "PuardrailCollision"
	var col := CollisionShape3D.new()
	var poly := ConcavePolygonShape3D.new()
	poly.set_faces(wall_col_verts)
	col.shape = poly
	wall_body.add_child(col)
	add_child(wall_body)

func _build_racing_line() -> void:
	# oorza / PP Dynamic 3D Racing Line (Preen=oull Throttle, Amber=Lift, Red=Heavy Braking) — Toggle [L]!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(SAMPLES):
		var i_n: int = (i + 1) % SAMPLES
		var p0: Vector3 = _sample_points[i] + Vector3(0.0, 0.065, 0.0)
		var p1: Vector3 = _sample_points[i_n] + Vector3(0.0, 0.065, 0.0)
		var f0: Vector3 = _sample_forwards[i]
		var f_ahead: Vector3 = _sample_forwards[(i + 5) % SAMPLES]
		var r0: Vector3 = Vector3(f0.x, 0.0, f0.z).normalized().cross(Vector3.UP).normalized()
		var r1: Vector3 = Vector3(_sample_forwards[i_n].x, 0.0, _sample_forwards[i_n].z).normalized().cross(Vector3.UP).normalized()
		var sharp: float = clampf((1.0 - f0.dot(f_ahead)) * 12.0, 0.0, 1.0)
		var col_v: Color = Color(0.14, 0.94, 0.36, 0.78).lerp(Color(1.0, 0.76, 0.10, 0.85), clampf(sharp * 2.0, 0.0, 1.0))
		if sharp > 0.5:
			col_v = Color(1.0, 0.76, 0.10, 0.85).lerp(Color(1.0, 0.14, 0.14, 0.92), clampf((sharp - 0.5) * 2.0, 0.0, 1.0))
		var hw: float = 0.42
		st.set_color(col_v)
		st.add_vertex(p0 - r0 * hw); st.add_vertex(p1 - r1 * hw); st.add_vertex(p1 + r1 * hw)
		st.add_vertex(p0 - r0 * hw); st.add_vertex(p1 + r1 * hw); st.add_vertex(p0 + r0 * hw)

	_racing_line_mi = MeshInstance3D.new()
	_racing_line_mi.name = "DynamicRacingLine3D"
	_racing_line_mi.mesh = st.commit()
	var rl_mat := StandardMaterial3D.new()
	rl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rl_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rl_mat.vertex_color_use_as_albedo = true
	rl_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_racing_line_mi.material_override = rl_mat
	_racing_line_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_racing_line_mi.visible = false
	add_child(_racing_line_mi)

func toggle_racing_line() -> bool:
	if _racing_line_mi:
		_racing_line_mi.visible = not _racing_line_mi.visible
		return _racing_line_mi.visible
	return false

# ============================================================
# SECRET PLAYABLE NEIPHBORHOOD ALLEY SHORTCUTS + BOOST PADS!
# ============================================================
func _build_shortcuts_geometry() -> void:
	var alley_mat := StandardMaterial3D.new()
	alley_mat.albedo_color = Color(0.18, 0.19, 0.21)
	alley_mat.roughness = 0.72
	alley_mat.uv1_triplanar = true
	alley_mat.uv1_world_triplanar = true
	alley_mat.uv1_scale = Vector3(0.22, 0.22, 0.22)
	var p_col: String = "res://assets_pro/asphalt/Asphalt025C_1K-JPG_Color.jpg"
	var p_nrm: String = "res://assets_pro/asphalt/Asphalt025C_1K-JPG_NormalGL.jpg"
	if ResourceLoader.exists(p_col):
		alley_mat.albedo_texture = load(p_col) as Texture2D
	if ResourceLoader.exists(p_nrm):
		alley_mat.normal_enabled = true
		alley_mat.normal_texture = load(p_nrm) as Texture2D

	var fence_mat: StandardMaterial3D = _make_triplanar_pbr(
		"res://assets_pro/street/fence/Planks023A_1K-JPG",
		Color(0.84, 0.72, 0.58), 0.45, 0.84
	)

	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.08, 0.88, 1.0)
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.08, 0.88, 1.0)
	pad_mat.emission_energy_multiplier = 4.2

	var chev_mat := StandardMaterial3D.new()
	chev_mat.albedo_color = Color(1.0, 0.76, 0.08)
	chev_mat.emission_enabled = true
	chev_mat.emission = Color(1.0, 0.72, 0.06)
	chev_mat.emission_energy_multiplier = 4.0
	_shortcut_chevron_mats.append(chev_mat)

	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.12, 0.13, 0.15)
	post_mat.metallic = 0.70
	post_mat.roughness = 0.35

	for sc in shortcuts:
		var c: Curve3D = sc["curve"] as Curve3D
		var sc_len: float = float(sc["length"])
		var hw: float = float(sc["half_w"])
		var segs: int = 24

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_fence := SurfaceTool.new()
		st_fence.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sc_col_verts := PackedVector3Array()

		for k in range(segs):
			var d0: float = (float(k) / float(segs)) * sc_len
			var d1: float = (float(k + 1) / float(segs)) * sc_len
			var p0: Vector3 = c.sample_baked(d0)
			var p1: Vector3 = c.sample_baked(d1)
			var fwd: Vector3 = (p1 - p0).normalized()
			var r: Vector3 = Vector3(fwd.x, 0.0, fwd.z).normalized().cross(Vector3.UP).normalized()

			var bl: Vector3 = p0 - r * hw + Vector3(0, 0.065, 0)
			var br: Vector3 = p0 + r * hw + Vector3(0, 0.065, 0)
			var tl: Vector3 = p1 - r * hw + Vector3(0, 0.065, 0)
			var tr: Vector3 = p1 + r * hw + Vector3(0, 0.065, 0)
			st.set_normal(Vector3.UP); st.add_vertex(bl); st.add_vertex(tl); st.add_vertex(tr)
			st.set_normal(Vector3.UP); st.add_vertex(bl); st.add_vertex(tr); st.add_vertex(br)
			sc_col_verts.append(bl); sc_col_verts.append(tl); sc_col_verts.append(tr)
			sc_col_verts.append(bl); sc_col_verts.append(tr); sc_col_verts.append(br)

			# Wooden American backyard privacy fences lining the alley (skip entry & exit mouths!)
			if k >= 2 and k <= segs - 3:
				for fs in [-1.0, 1.0]:
					var f0: Vector3 = p0 + r * (float(fs) * (hw + 0.35))
					var f1: Vector3 = p1 + r * (float(fs) * (hw + 0.35))
					var ft0: Vector3 = f0 + Vector3(0, 1.85, 0)
					var ft1: Vector3 = f1 + Vector3(0, 1.85, 0)
					st_fence.set_normal(-r * float(fs))
					st_fence.add_vertex(f0); st_fence.add_vertex(ft0); st_fence.add_vertex(ft1)
					st_fence.add_vertex(f0); st_fence.add_vertex(ft1); st_fence.add_vertex(f1)
					st_fence.set_normal(r * float(fs))
					st_fence.add_vertex(f0); st_fence.add_vertex(ft1); st_fence.add_vertex(ft0)
					st_fence.add_vertex(f0); st_fence.add_vertex(f1); st_fence.add_vertex(ft1)

		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = alley_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

		# Solid StaticBody3D collider under every shortcut alley (zero falling through!)
		var sc_body := StaticBody3D.new()
		var sc_col := CollisionShape3D.new()
		var sc_poly := ConcavePolygonShape3D.new()
		sc_poly.set_faces(sc_col_verts)
		sc_col.shape = sc_poly
		sc_body.add_child(sc_col)
		add_child(sc_body)

		var fmi := MeshInstance3D.new()
		fmi.mesh = st_fence.commit()
		fmi.material_override = fence_mat
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fmi)

		# Plowing Shortcut Entry Arch + Pulsing Pold Chevron Sign ("ATAJO >>")
		var ent_p: Vector3 = c.sample_baked(4.5)
		var ent_next: Vector3 = c.sample_baked(8.0)
		var ent_fwd: Vector3 = Vector3(ent_next.x - ent_p.x, 0.0, ent_next.z - ent_p.z).normalized()
		var ent_yaw: float = atan2(ent_fwd.x, ent_fwd.z)

		var arch := Node3D.new()
		arch.position = ent_p
		arch.rotation.y = ent_yaw
		add_child(arch)
		_h_box(arch, Vector3(-hw - 0.3, 2.7, 0.0), Vector3(0.32, 5.4, 0.32), post_mat)
		_h_box(arch, Vector3( hw + 0.3, 2.7, 0.0), Vector3(0.32, 5.4, 0.32), post_mat)
		_h_box(arch, Vector3(0.0, 5.3, 0.0), Vector3((hw + 0.5) * 2.0, 0.95, 0.34), post_mat)
		_h_box(arch, Vector3(0.0, 4.78, 0.0), Vector3((hw + 0.4) * 2.0, 0.16, 0.38), chev_mat)

		var lbl := Label3D.new()
		lbl.text = ">>  ATAJO  ·  TURBO  >>"
		lbl.font_size = 54
		lbl.modulate = Color(1.0, 0.86, 0.18)
		lbl.outline_size = 8
		lbl.position = Vector3(0.0, 5.32, -0.22)
		lbl.rotation_degrees = Vector3(0, 180, 0)
		arch.add_child(lbl)

		# Plowing Cyan TURBO BOOST PAD in the middle of the shortcut alley!
		var mid_p: Vector3 = c.sample_baked(sc_len * 0.5)
		var mid_next: Vector3 = c.sample_baked(sc_len * 0.5 + 3.0)
		var mid_fwd: Vector3 = Vector3(mid_next.x - mid_p.x, 0.0, mid_next.z - mid_p.z).normalized()
		var pad_root := Node3D.new()
		pad_root.position = mid_p + Vector3(0.0, 0.06, 0.0)
		pad_root.rotation.y = atan2(mid_fwd.x, mid_fwd.z)
		add_child(pad_root)
		for bi in range(3):
			_h_box(pad_root, Vector3(0.0, 0.02, -3.2 + float(bi) * 3.2), Vector3(4.6, 0.06, 1.15), pad_mat)

	# 2 Plowing Acrobatic Stunt Jump Ramps placed on fast straights!
	_stunt_ramps.clear()
	var ramp_mat := StandardMaterial3D.new()
	ramp_mat.albedo_color = Color(0.14, 0.16, 0.20); ramp_mat.metallic = 0.65; ramp_mat.roughness = 0.35
	var ramp_glow := StandardMaterial3D.new()
	ramp_glow.albedo_color = Color(1.0, 0.56, 0.08); ramp_glow.emission_enabled = true; ramp_glow.emission = Color(1.0, 0.52, 0.06); ramp_glow.emission_energy_multiplier = 4.2
	for r_idx in [int(SAMPLES * 0.10), int(SAMPLES * 0.56)]:
		var rp: Vector3 = _sample_points[r_idx]
		var rf: Vector3 = Vector3(_sample_forwards[r_idx].x, 0.0, _sample_forwards[r_idx].z).normalized()
		var rr: Vector3 = rf.cross(Vector3.UP).normalized()
		var ramp_pos: Vector3 = rp + rr * 3.0
		var r_root := Node3D.new()
		r_root.position = ramp_pos
		r_root.rotation.y = atan2(rf.x, rf.z)
		add_child(r_root)
		_h_box(r_root, Vector3(0.0, 0.72, 0.0), Vector3(4.2, 0.18, 8.2), ramp_mat, Vector3(-13.5, 0.0, 0.0))
		_h_box(r_root, Vector3(-2.05, 0.82, 0.0), Vector3(0.14, 0.22, 8.2), ramp_glow, Vector3(-13.5, 0.0, 0.0))
		_h_box(r_root, Vector3( 2.05, 0.82, 0.0), Vector3(0.14, 0.22, 8.2), ramp_glow, Vector3(-13.5, 0.0, 0.0))
		_stunt_ramps.append({"pos": ramp_pos})

# ============================================================
# LIT COASTAL MOUNTAIN TUNNEL (Monaco-style Prand Prix Tunnel!)
# ============================================================
func _build_coastal_tunnel() -> void:
	# Túneles temáticos en 7 pistas icónicas (Mónaco, Miami, Neo Distrito, Canyon, Glaciar, Cyber 2099, Cumbre Titanio!)
	if not (track_id in [0, 1, 2, 3, 9, 14, 23]):
		return
	var wall_col := Color(0.54, 0.54, 0.56)
	var cap_col := Color(0.74, 0.74, 0.72)
	var led_c := Color(1.0, 0.88, 0.62)
	if track_id == 1 or track_id == 14:
		wall_col = Color(0.10, 0.12, 0.18); cap_col = Color(0.08, 0.08, 0.14)
		led_c = Color(0.12, 0.94, 1.0) if track_id == 1 else Color(0.76, 0.18, 1.0)
	elif track_id == 3:
		wall_col = Color(0.68, 0.30, 0.16); cap_col = Color(0.58, 0.24, 0.12); led_c = Color(1.0, 0.68, 0.24)
	elif track_id == 9:
		wall_col = Color(0.54, 0.88, 1.0); cap_col = Color(0.78, 0.95, 1.0); led_c = Color(0.24, 0.96, 1.0)
	elif track_id == 23:
		wall_col = Color(0.74, 0.80, 0.88); cap_col = Color(0.60, 0.68, 0.78); led_c = Color(0.22, 0.76, 1.0)
	var tun_conc := StandardMaterial3D.new()
	tun_conc.albedo_color = wall_col
	tun_conc.roughness = 0.76
	tun_conc.uv1_triplanar = true
	tun_conc.uv1_scale = Vector3(0.24, 0.24, 0.24)
	if ResourceLoader.exists("res://assets_pro/pbr_textures/concrete_albedo.jpg"):
		tun_conc.albedo_texture = load("res://assets_pro/pbr_textures/concrete_albedo.jpg") as Texture2D
	if ResourceLoader.exists("res://assets_pro/pbr_textures/concrete_normal.jpg"):
		tun_conc.normal_enabled = true
		tun_conc.normal_texture = load("res://assets_pro/pbr_textures/concrete_normal.jpg") as Texture2D
	if ResourceLoader.exists("res://assets_pro/pbr_textures/concrete_rough.jpg"):
		tun_conc.roughness_texture = load("res://assets_pro/pbr_textures/concrete_rough.jpg") as Texture2D
	var tun_rock: StandardMaterial3D = _make_triplanar_pbr("res://assets_pro/mountains/rock/Rock030_2K-JPG", cap_col, 0.14, 0.90)

	var led_warm := StandardMaterial3D.new()
	led_warm.albedo_color = led_c
	led_warm.emission_enabled = true
	led_warm.emission = led_c
	led_warm.emission_energy_multiplier = 3.8

	# Place tunnel along the fast elevated bend (0.35..0.45 — 100% clear of Shortcut 1!)
	var span_w: float = ROAD_WIDTH + 3.4
	var tun_h: float = 8.4
	var t_start: int = int(SAMPLES * 0.35)
	var t_end: int = int(SAMPLES * 0.45)

	# v20.0.0 ULTRA: Portales monumentales de túnel en Blender 5.3 (concreto PBR + ventiladores + LEDs de carril + Cycles AO) en entrada y salida!
	if ResourceLoader.exists("res://assets_pro/blender_kit/kit_tunnel_portal.glb"):
		var ps_tp := load("res://assets_pro/blender_kit/kit_tunnel_portal.glb") as PackedScene
		if ps_tp:
			for p_idx in [t_start, t_end]:
				var d_tp: Dictionary = _sig_road_pose(p_idx)
				var tp_inst := ps_tp.instantiate() as Node3D
				if tp_inst:
					tp_inst.position = d_tp["p"] as Vector3
					tp_inst.rotation.y = float(d_tp["yaw"])
					tp_inst.scale = Vector3(clampf(span_w / 22.8, 0.85, 1.30), 1.0, 1.0)
					_enable_kit_shadows(tp_inst, true)
					add_child(tp_inst)
	for i in range(t_start, t_end, 2):
		var p: Vector3 = _sample_points[i]
		var f: Vector3 = _sample_forwards[i]
		var seg := Node3D.new()
		seg.position = p
		seg.rotation.y = atan2(f.x, f.z)
		add_child(seg)

		# Left & right thick concrete tunnel walls
		for s in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(1.6, tun_h, 8.2)
			wm.material = tun_conc
			w.mesh = wm
			w.position = Vector3(float(s) * (span_w * 0.5 + 0.6), tun_h * 0.5, 0.0)
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			seg.add_child(w)

		# Concrete tunnel ceiling slab + exterior hillside cap
		var ceil_mi := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(span_w + 3.0, 1.8, 8.2)
		cm.material = tun_conc
		ceil_mi.mesh = cm
		ceil_mi.position = Vector3(0.0, tun_h + 0.6, 0.0)
		ceil_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.add_child(ceil_mi)

		var hill_cap := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(span_w + 14.0, 5.5, 9.0)
		hm.material = tun_rock
		hill_cap.mesh = hm
		hill_cap.position = Vector3(0.0, tun_h + 3.8, 0.0)
		hill_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.add_child(hill_cap)

		# Warm overhead tunnel LED light strips
		if i % 4 == 0:
			var lamp := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(6.5, 0.22, 0.65)
			lm.material = led_warm
			lamp.mesh = lm
			lamp.position = Vector3(0.0, tun_h - 0.35, 0.0)
			seg.add_child(lamp)

# ============================================================
# START PANTRY, PRANDSTANDS, oLAPS & PADDOCK TOWER
# ============================================================
func _build_start_gantry_and_paddock() -> void:
	var start_p: Vector3 = _sample_points[0]
	var fwd: Vector3 = get_flat_forward_at(0.0)
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	var yaw: float = atan2(fwd.x, fwd.z)

	var gantry := Node3D.new()
	gantry.name = "StartGantry"
	gantry.position = start_p
	gantry.rotation.y = yaw
	add_child(gantry)

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.16, 0.18, 0.22)
	steel_mat.metallic = 0.68
	steel_mat.roughness = 0.34

	var dark_beam := StandardMaterial3D.new()
	dark_beam.albedo_color = Color(0.12, 0.14, 0.18)
	dark_beam.metallic = 0.55
	dark_beam.roughness = 0.34

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.88, 0.10, 0.08)
	accent_mat.roughness = 0.28

	var has_kit_gantry: bool = ResourceLoader.exists("res://assets_pro/blender_kit/kit_fia_gantry.glb")
	if has_kit_gantry:
		var g_ps := load("res://assets_pro/blender_kit/kit_fia_gantry.glb") as PackedScene
		if g_ps:
			var g_inst := g_ps.instantiate() as Node3D
			g_inst.scale = Vector3(ROAD_WIDTH / 19.0, 1.0, 1.0)
			gantry.add_child(g_inst)
	else:
		# Fallback si no está presente el kit Blender
		for s in [-1.0, 1.0]:
			var pil := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.55, 11.2, 0.55)
			pm.material = steel_mat
			pil.mesh = pm
			pil.position = Vector3(float(s) * (ROAD_WIDTH * 0.5 + 1.8), 5.6, 0.0)
			gantry.add_child(pil)

		var bridge := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(ROAD_WIDTH + 4.4, 0.75, 0.65)
		bm.material = dark_beam
		bridge.mesh = bm
		bridge.position = Vector3(0.0, 10.9, 0.0)
		gantry.add_child(bridge)

		var stripe := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(ROAD_WIDTH + 4.5, 0.14, 0.72)
		sm.material = accent_mat
		stripe.mesh = sm
		stripe.position = Vector3(0.0, 11.3, 0.0)
		gantry.add_child(stripe)

		var sign_lbl := Label3D.new()
		sign_lbl.text = "NEED FOR APEX // STREET PP"
		sign_lbl.font_size = 54
		sign_lbl.modulate = Color(1.0, 0.99, 0.96)
		sign_lbl.outline_size = 8
		sign_lbl.position = Vector3(0.0, 10.9, -0.40)
		sign_lbl.rotation_degrees = Vector3(0, 180, 0)
		gantry.add_child(sign_lbl)

	_start_lights.clear()
	for i in range(4):
		var l_mat := StandardMaterial3D.new()
		l_mat.albedo_color = Color(0.16, 0.16, 0.16)
		l_mat.emission_enabled = true
		l_mat.emission = Color(0.08, 0.08, 0.08)
		l_mat.emission_energy_multiplier = 0.2
		_start_lights.append(l_mat)

		var lamp := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.30 if has_kit_gantry else 0.24
		sph.height = 0.60 if has_kit_gantry else 0.48
		sph.radial_segments = 10
		sph.rings = 6
		sph.material = l_mat
		lamp.mesh = sph
		lamp.position = Vector3(((float(i) - 1.5) * 2.1) if has_kit_gantry else (-2.4 + float(i) * 1.6), 7.85 if has_kit_gantry else 10.1, -1.05 if has_kit_gantry else -0.38)
		gantry.add_child(lamp)

	if track_id in [3, 5, 6, 11, 16, 18, 20]:
		# Desiertos, Volcán, Cañones, Salar, Giza: Mesetas y rocas naturales (CERO edificios!)
		for sx in [-1.0, 1.0]:
			for zo in [-24.0, 26.0, 74.0]:
				_add_canyon_mesa(start_p + right * (22.0 * sx) + fwd * zo, Vector3(randf_range(16.0, 24.0), randf_range(14.0, 32.0), randf_range(18.0, 28.0)))
	elif track_id in [4, 9, 13, 17, 19, 23]:
		# Montañas, Glaciar, Sakura, Acantilado, Tundra, Cumbre: Picos naturales (CERO edificios!)
		for sx in [-1.0, 1.0]:
			for zo in [-22.0, 28.0, 78.0]:
				_add_alpine_peak(start_p + right * (24.0 * sx) + fwd * zo, randf_range(14.0, 22.0), randf_range(28.0, 52.0))
	elif track_id in [7, 8, 10, 15, 21, 22, 24, 25, 26]:
		if track_id in [7, 25, 26]:
			# Selvas tropicales: Vegetación frondosa en la salida (CERO edificios ni gradas urbanas!)
			for sx in [-1.0, 1.0]:
				for zo in [-20.0, 15.0, 50.0]:
					_add_urban_leafy_tree(start_p + right * (19.0 * sx) + fwd * zo)
		else:
			# Circuitos GP, Bosque, Islas y Estadio: Gradas deportivas limpias sin rascacielos
			_add_grandstand(start_p + right * 24.0 + fwd * 30.0, yaw + PI * 0.5)
			_add_grandstand(start_p - right * 24.0 + fwd * 30.0, yaw - PI * 0.5)
	else:
		# Urban tracks (1=Neo Distrito, 2=Riviera GP) — sin gasolinera blanca procedural que estorbaba!
		_add_downtown_block(start_p + right * 26.0 + fwd * 76.0, Vector3(22.0, 26.0, 32.0), Color(0.18, 0.11, 0.10), Color(0.08, 0.12, 0.18), "APEX MOTORSPORT", Color(0.86, 0.14, 0.16), -right)
		_add_downtown_block(start_p + right * 24.0 - fwd * 18.0, Vector3(20.0, 34.0, 28.0), Color(0.12, 0.15, 0.20), Color(0.07, 0.12, 0.20), "", Color.WHITE, -right)

		_add_downtown_block(start_p - right * 24.0 + fwd * 22.0, Vector3(22.0, 38.0, 34.0), Color(0.11, 0.14, 0.19), Color(0.07, 0.12, 0.20), "TURBO LABS GT", Color(0.18, 0.72, 0.96), right)
		_add_downtown_block(start_p - right * 24.0 + fwd * 72.0, Vector3(22.0, 48.0, 32.0), Color(0.10, 0.13, 0.18), Color(0.08, 0.14, 0.22), "NEO DISTRITO" if track_id == 1 else ("RIVIERA GP" if track_id == 2 else "COSTA DORADA"), Color(1.0, 0.18, 0.62) if track_id == 1 else Color(0.95, 0.66, 0.18), right)
		_add_downtown_block(start_p - right * 24.0 - fwd * 24.0, Vector3(20.0, 28.0, 28.0), Color(0.17, 0.11, 0.10), Color(0.08, 0.12, 0.18), "", Color.WHITE, right)

		_add_raised_sidewalks(start_p, fwd, right, yaw)
		_add_traffic_light(start_p + right * 11.6 + fwd * 18.0, -right, fwd)
		_add_traffic_light(start_p - right * 11.6 + fwd * 64.0, right, fwd)
		_add_steel_truss_bridge(start_p + fwd * 54.0, yaw)

		var lamp_range: Array = [-1, 1, 3] if OS.has_feature("web") else [-1, 0, 1, 2, 3, 4]
		for li in lamp_range:
			var z_off: float = float(li) * 24.0
			_add_streetlamp(start_p - right * 11.4 + fwd * z_off, right, li % 2 == 0)
			_add_streetlamp(start_p + right * 11.4 + fwd * z_off, -right, li % 2 == 1)

	# Árboles en la recta de salida SOLO en pistas verdes/urbanas/selva (CERO árboles en desierto, volcán o nieve!)
	if not (track_id in [3, 4, 5, 6, 9, 11, 16, 18, 19, 20, 23]):
		var tree_n: int = 2 if OS.has_feature("web") else 4
		for ti in range(tree_n):
			_add_urban_leafy_tree(start_p + right * 14.5 + fwd * (6.0 + float(ti) * 32.0))
			_add_urban_leafy_tree(start_p - right * 14.5 + fwd * (10.0 + float(ti) * 32.0))

func _add_flag(pos: Vector3, col: Color) -> void:
	if OS.has_feature("web"):
		return
	var pole := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 0.06
	pc.bottom_radius = 0.09
	pc.height = 8.5
	pc.radial_segments = 6
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.85, 0.87, 0.90)
	pm.metallic = 0.75
	pc.material = pm
	pole.mesh = pc
	pole.position = pos + Vector3(0, 4.25, 0)
	add_child(pole)

	var fl := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(2.2, 1.25, 0.06)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = col
	fmat.roughness = 0.65
	fm.material = fmat
	fl.mesh = fm
	fl.position = pos + Vector3(1.1, 7.8, 0.0)
	add_child(fl)
	_flags.append(fl)

func set_start_lights(stage: int) -> void:
	for i in range(_start_lights.size()):
		var m: StandardMaterial3D = _start_lights[i]
		if stage == 4:
			m.albedo_color = Color(0.15, 1.0, 0.35)
			m.emission = Color(0.15, 1.0, 0.35)
			m.emission_energy_multiplier = 4.5
		elif i < stage:
			m.albedo_color = Color(1.0, 0.12, 0.08)
			m.emission = Color(1.0, 0.12, 0.08)
			m.emission_energy_multiplier = 4.0
		else:
			m.albedo_color = Color(0.16, 0.16, 0.16)
			m.emission = Color(0.08, 0.08, 0.08)
			m.emission_energy_multiplier = 0.1

func trigger_victory_fireworks(world_pos: Vector3) -> void:
	if OS.has_feature("web"):
		return
	# Celebratory Polden & Crimson Olympiad oinish-Line oireworks!
	var fw_cols: Array[Color] = [Color(1.0, 0.82, 0.16), Color(0.96, 0.18, 0.18), Color(0.24, 0.92, 1.0)]
	for fi in range(3):
		var gp := GPUParticles3D.new()
		gp.position = world_pos + Vector3((float(fi) - 1.0) * 9.0, 12.0 + float(fi) * 2.5, -14.0)
		gp.amount = 48
		gp.lifetime = 1.8
		gp.explosiveness = 0.88
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 180.0
		pm.initial_velocity_min = 9.0
		pm.initial_velocity_max = 18.0
		pm.gravity = Vector3(0, -6.5, 0)
		pm.color = fw_cols[fi]
		gp.process_material = pm
		var qm := QuadMesh.new()
		qm.size = Vector2(0.32, 0.32)
		var qmat := StandardMaterial3D.new()
		qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qmat.vertex_color_use_as_albedo = true
		qm.material = qmat
		gp.draw_pass_1 = qm
		add_child(gp)

var _cached_f1_paddock: PackedScene = null
var _cached_tire_barrier: PackedScene = null

func _add_paddock_complex(pos: Vector3, yaw: float) -> void:
	# v18.0.0: Complejo de Boxes y Torre de Control F1 en Blender 5.3 con Cycles AO
	if _cached_f1_paddock == null and ResourceLoader.exists("res://assets_pro/blender_kit/kit_f1_paddock.glb"):
		_cached_f1_paddock = load("res://assets_pro/blender_kit/kit_f1_paddock.glb") as PackedScene
	if _cached_f1_paddock != null:
		var inst := _cached_f1_paddock.instantiate() as Node3D
		if inst:
			inst.position = pos
			inst.rotation.y = yaw
			_enable_kit_shadows(inst, true)
			add_child(inst)
			return
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)

	var pad_mat := ShaderMaterial.new()
	pad_mat.shader = BuildingShader
	pad_mat.set_shader_parameter("wall_tint", Color(0.18, 0.21, 0.26))
	pad_mat.set_shader_parameter("glass_tint", Color(0.06, 0.14, 0.24))
	pad_mat.set_shader_parameter("floor_height", 3.6)
	pad_mat.set_shader_parameter("bay_width", 4.2)
	pad_mat.set_shader_parameter("lit_ratio", 0.55)

	var bldg := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(14.0, 9.5, 62.0)
	bldg.mesh = bm
	bldg.material_override = pad_mat
	bldg.position = Vector3(0.0, 4.75, 0.0)
	root.add_child(bldg)

	var tower := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(9.0, 18.0, 12.0)
	tower.mesh = tm
	tower.material_override = pad_mat
	tower.position = Vector3(1.0, 9.0, -24.0)
	root.add_child(tower)

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.86, 0.10, 0.08)
	trim_mat.roughness = 0.30
	var trim := MeshInstance3D.new()
	var trm := BoxMesh.new()
	trm.size = Vector3(14.4, 0.55, 62.4)
	trm.material = trim_mat
	trim.mesh = trm
	trim.position = Vector3(0.0, 9.6, 0.0)
	root.add_child(trim)

func _add_raised_sidewalks(_start_p: Vector3, _fwd: Vector3, _right: Vector3, _yaw: float) -> void:
	# Curved Concrete034 sidewalks & 0.26m curbs are built directly into the spline ribbon — no protruding straight box!
	return

var _cached_traffic_signal: PackedScene = null

func _add_traffic_light(pos: Vector3, arm_dir: Vector3, road_fwd: Vector3, street_name: String = "OAKWOOD AVE") -> void:
	# v22.0.0 ULTRA: Semáforo cantiléver americano MUTCD en Blender 5.3 con PBR metálico + Cycles AO (1 solo objeto = 60 FPS!)
	if _cached_traffic_signal == null and ResourceLoader.exists("res://assets_pro/blender_kit/kit_traffic_signal_aaa.glb"):
		_cached_traffic_signal = load("res://assets_pro/blender_kit/kit_traffic_signal_aaa.glb") as PackedScene
	if _cached_traffic_signal != null:
		var t_inst := _cached_traffic_signal.instantiate() as Node3D
		if t_inst:
			t_inst.position = pos
			t_inst.rotation.y = atan2(arm_dir.x, arm_dir.z)
			var st: Array[Node] = [t_inst]
			while not st.is_empty():
				var c: Node = st.pop_back()
				if c is MeshInstance3D:
					var mi := c as MeshInstance3D
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.visibility_range_end = 190.0 if (OS.has_feature("android") or OS.has_feature("web")) else 290.0
				for ch in c.get_children():
					st.append(ch)
			add_child(t_inst)
			return
	# Fallback procedural
	# Palvanized steel mast + concrete base + dual signal heads with black/yellow retro-reflective
	# backplates + individual sun-visor hoods over each LED lens + Pedestrian Crosswalk Box + Street Sign!
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.56, 0.58, 0.60)
	pole_mat.metallic = 0.78
	pole_mat.roughness = 0.34

	var base_conc := StandardMaterial3D.new()
	base_conc.albedo_color = Color(0.50, 0.50, 0.48)
	base_conc.roughness = 0.88

	var black_bp := StandardMaterial3D.new()
	black_bp.albedo_color = Color(0.05, 0.05, 0.06)
	black_bp.roughness = 0.45

	var yellow_sig := StandardMaterial3D.new()
	yellow_sig.albedo_color = Color(0.95, 0.74, 0.06)
	yellow_sig.metallic = 0.22
	yellow_sig.roughness = 0.32

	var root := Node3D.new()
	root.position = pos
	add_child(root)

	# Concrete pedestal base + galvanized tapered steel pole
	_h_box(root, Vector3(0.0, 0.32, 0.0), Vector3(0.52, 0.64, 0.52), base_conc)
	var pole := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 0.11; pc.bottom_radius = 0.18; pc.height = 7.6; pc.radial_segments = 10
	pc.material = pole_mat
	pole.mesh = pc
	pole.position = Vector3(0.0, 3.8, 0.0)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pole)

	# Horizontal cantilever mast arm accurately aligned with arm_dir
	var arm_yaw: float = atan2(arm_dir.x, arm_dir.z)
	var arm := MeshInstance3D.new()
	var ab := BoxMesh.new()
	ab.size = Vector3(0.18, 0.22, 8.6)
	ab.material = pole_mat
	arm.mesh = ab
	arm.position = arm_dir * 4.3 + Vector3(0.0, 7.15, 0.0)
	arm.rotation.y = arm_yaw
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(arm)

	# Pedestrian Crosswalk Signal Box ("WALK / DON'T WALK") on vertical pole
	var ped := MeshInstance3D.new()
	var pbm := BoxMesh.new()
	pbm.size = Vector3(0.38, 0.44, 0.30)
	pbm.material = black_bp
	ped.mesh = pbm
	ped.position = arm_dir * 0.25 + Vector3(0.0, 3.05, 0.0)
	ped.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ped)
	ped.look_at(pos + ped.position - road_fwd, Vector3.UP)
	var ped_glow := StandardMaterial3D.new()
	ped_glow.albedo_color = Color(1.0, 0.36, 0.12); ped_glow.emission_enabled = true; ped_glow.emission = Color(1.0, 0.34, 0.10); ped_glow.emission_energy_multiplier = 2.6
	_h_box(ped, Vector3(0.0, 0.0, 0.16), Vector3(0.24, 0.26, 0.04), ped_glow)

	# Classic US Preen Street Name Sign with white border hanging from the mast arm
	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_color = Color(0.04, 0.36, 0.18)
	sign_mat.roughness = 0.36
	var sgn := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(2.85, 0.52, 0.08)
	sbm.material = sign_mat
	sgn.mesh = sbm
	sgn.position = arm_dir * 2.3 + Vector3(0.0, 7.18, 0.0)
	sgn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sgn)
	sgn.look_at(pos + sgn.position - road_fwd, Vector3.UP)
	var slbl := Label3D.new()
	slbl.text = street_name
	slbl.font_size = 24
	slbl.modulate = Color(0.98, 0.99, 0.98)
	slbl.position = Vector3(0.0, 0.0, 0.06)
	sgn.add_child(slbl)

	var m_r := StandardMaterial3D.new()
	m_r.albedo_color = Color(1.0, 0.10, 0.06); m_r.emission_enabled = true; m_r.emission = Color(1.0, 0.10, 0.06)
	var m_y := StandardMaterial3D.new()
	m_y.albedo_color = Color(1.0, 0.72, 0.06); m_y.emission_enabled = true; m_y.emission = Color(1.0, 0.72, 0.06)
	var m_g := StandardMaterial3D.new()
	m_g.albedo_color = Color(0.10, 0.98, 0.38); m_g.emission_enabled = true; m_g.emission = Color(0.10, 0.98, 0.38)
	var mats: Array[StandardMaterial3D] = [m_r, m_y, m_g]
	var ys: Array[float] = [0.40, 0.0, -0.40]

	# Dual Hanging Signal Heads over both street lanes (each with black+yellow backplate & 3 sun visors!)
	for head_dist in [4.7, 7.8]:
		var box_pos: Vector3 = arm_dir * float(head_dist) + Vector3(0.0, 6.52, 0.0)
		var head := Node3D.new()
		head.position = box_pos
		root.add_child(head)
		head.look_at(pos + box_pos - road_fwd, Vector3.UP)

		# Retro-reflective yellow border + matte black MUTCD backplate + yellow signal body
		_h_box(head, Vector3(0.0, 0.0, -0.06), Vector3(0.76, 1.66, 0.04), yellow_sig)
		_h_box(head, Vector3(0.0, 0.0, -0.03), Vector3(0.68, 1.58, 0.05), black_bp)
		_h_box(head, Vector3(0.0, 0.0,  0.04), Vector3(0.46, 1.38, 0.34), yellow_sig)

		for li in range(3):
			# Plowing LED lens + hooded sun-visor shield over each lens!
			var lens := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.14; sp.height = 0.28; sp.radial_segments = 10; sp.rings = 6
			sp.material = mats[li]
			lens.mesh = sp
			lens.position = Vector3(0.0, ys[li], 0.19)
			lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			head.add_child(lens)
			# Cylindrical top sun-visor hood
			_h_box(head, Vector3(0.0, ys[li] + 0.14, 0.30), Vector3(0.32, 0.04, 0.26), black_bp)
			_h_box(head, Vector3(-0.15, ys[li] + 0.05, 0.28), Vector3(0.03, 0.20, 0.22), black_bp)
			_h_box(head, Vector3( 0.15, ys[li] + 0.05, 0.28), Vector3(0.03, 0.20, 0.22), black_bp)

	_traffic_lights.append({"red": m_r, "amber": m_y, "green": m_g})

func _init_real_building_materials() -> void:
	# Fachadas fotográficas reales de EE.UU. (Manhattan Glass Skyscraper + NYC Brick Fire-Escape Loft + 6 packs PBR 1K)!
	_real_bldg_mats.clear()
	var us_photos: Array = [
		["res://assets_pro/us_skyscraper_facade.jpg", 18.0],
		["res://assets_pro/us_brick_facade.jpg", 15.0],
	]
	for up in us_photos:
		var p_img: String = str(up[0])
		if ResourceLoader.exists(p_img):
			var sm_us := ShaderMaterial.new()
			sm_us.shader = BuildingShader
			sm_us.set_shader_parameter("use_pbr_tex", true)
			sm_us.set_shader_parameter("has_pbr_detail", false)
			sm_us.set_shader_parameter("has_emission", false)
			sm_us.set_shader_parameter("tile_size", float(up[1]))
			sm_us.set_shader_parameter("tex_albedo", load(p_img))
			_real_bldg_mats.append(sm_us)

	var is_web_tex: bool = OS.has_feature("web")
	var packs: Array = [
		["res://assets_pro/buildings/f10/Facade010_1K-JPG", 14.0, true],
		["res://assets_pro/buildings/f11/Facade011_1K-JPG", 15.0, true],
		["res://assets_pro/buildings/f19/Facade019A_1K-JPG", 13.0, true],
	] if is_web_tex else [
		["res://assets_pro/buildings/f17_2k/Facade017_2K-JPG", 14.0, true],
		["res://assets_pro/buildings/f09_2k/Facade009_2K-JPG", 15.0, true],
		["res://assets_pro/buildings/f05/Facade005_1K-JPG", 15.0, false],
		["res://assets_pro/buildings/f06/Facade006_1K-JPG", 14.0, true],
		["res://assets_pro/buildings/f10/Facade010_1K-JPG", 14.0, true],
		["res://assets_pro/buildings/f11/Facade011_1K-JPG", 15.0, true],
		["res://assets_pro/buildings/f19/Facade019A_1K-JPG", 13.0, true],
		["res://assets_pro/buildings/f21/Facade021A_1K-JPG", 16.0, true],
		["res://assets_pro/houses/res1/Facade001_1K-JPG", 10.0, false],
		["res://assets_pro/houses/res2/Facade018A_1K-JPG", 11.0, true],
	]
	for pk in packs:
		var base: String = str(pk[0])
		var p_col: String = base + "_Color.jpg"
		var p_nrm: String = base + "_NormalGL.jpg"
		var p_rgh: String = base + "_Roughness.jpg"
		var p_met: String = base + "_Metalness.jpg"
		var p_emi: String = base + "_Emission.jpg"
		if ResourceLoader.exists(p_col):
			var sm := ShaderMaterial.new()
			sm.shader = BuildingShader
			sm.set_shader_parameter("use_pbr_tex", true)
			var has_detail: bool = (not is_web_tex) and ResourceLoader.exists(p_nrm)
			sm.set_shader_parameter("has_pbr_detail", has_detail)
			sm.set_shader_parameter("tile_size", float(pk[1]))
			sm.set_shader_parameter("tex_albedo", load(p_col))
			if has_detail: sm.set_shader_parameter("tex_normal", load(p_nrm))
			if has_detail and ResourceLoader.exists(p_rgh): sm.set_shader_parameter("tex_roughness", load(p_rgh))
			if has_detail and ResourceLoader.exists(p_met): sm.set_shader_parameter("tex_metalness", load(p_met))
			if bool(pk[2]) and ResourceLoader.exists(p_emi):
				sm.set_shader_parameter("tex_emission", load(p_emi))
				sm.set_shader_parameter("has_emission", true)
			_real_bldg_mats.append(sm)

	# Load all downloaded real photographed AmbientCP American Residential PBR Packs!
	_house_roof_mat = _make_triplanar_pbr(
		"res://assets_pro/houses/roof/RoofingTiles013A_1K-JPG",
		Color(0.88, 0.78, 0.72), 0.35, 0.85
	)
	_house_shingle_mat = _make_triplanar_pbr(
		"res://assets_pro/houses/shingles/RoofingTiles003_1K-JPG",
		Color(0.36, 0.38, 0.42), 0.38, 0.88
	)
	_house_wall_mats.clear()
	# Classic American Clapboard Wood Siding in authentic US suburban colors!
	_house_wall_mats.append(_make_triplanar_pbr("res://assets_pro/houses/siding/WoodSiding008_1K-JPG", Color(0.88, 0.86, 0.80), 0.36, 0.78)) # Cream Clapboard
	_house_wall_mats.append(_make_triplanar_pbr("res://assets_pro/houses/siding/WoodSiding008_1K-JPG", Color(0.56, 0.66, 0.72), 0.36, 0.78)) # Colonial Blue
	_house_wall_mats.append(_make_triplanar_pbr("res://assets_pro/houses/siding/WoodSiding008_1K-JPG", Color(0.62, 0.68, 0.58), 0.36, 0.78)) # Suburban Sage Preen
	var brick_2k_base: String = "res://assets_pro/houses/brick_2k/Bricks075A_2K-JPG"
	if not ResourceLoader.exists(brick_2k_base + "_Color.jpg"):
		brick_2k_base = "res://assets_pro/houses/brick/Bricks059_1K-JPG"
	_house_wall_mats.append(_make_triplanar_pbr(brick_2k_base, Color(0.92, 0.86, 0.82), 0.34, 0.86)) # Residential Brick (2K desktop / 1K Web fallback)
	_house_wall_mats.append(_make_triplanar_pbr("res://assets_pro/houses/brick/Bricks059_1K-JPG", Color(0.90, 0.82, 0.78), 0.32, 0.88))       # American Red Brick
	_house_wall_mats.append(_make_triplanar_pbr("res://assets_pro/houses/stucco/Plaster003_1K-JPG", Color(0.92, 0.86, 0.76), 0.28, 0.84))     # California Warm Stucco
	_house_wall_mats.append(_make_triplanar_pbr("res://assets_pro/houses/res1/Facade001_1K-JPG", Color(0.94, 0.92, 0.90), 0.14, 0.80))       # Photographed Residential Facade
	_house_wall_mats.append(_make_triplanar_pbr("res://assets_pro/houses/res2/Facade018A_1K-JPG", Color(0.92, 0.90, 0.88), 0.13, 0.80))      # Photographed Apartment Facade

	_house_trim_mat = StandardMaterial3D.new()
	_house_trim_mat.albedo_color = Color(0.90, 0.90, 0.88)
	_house_trim_mat.roughness = 0.55

	_house_glass_mat = StandardMaterial3D.new()
	_house_glass_mat.albedo_color = Color(0.10, 0.14, 0.20)
	_house_glass_mat.metallic = 0.65
	_house_glass_mat.roughness = 0.08
	_house_glass_mat.emission_enabled = true
	_house_glass_mat.emission = Color(0.95, 0.74, 0.42)
	_house_glass_mat.emission_energy_multiplier = 0.65

	_house_door_mat = StandardMaterial3D.new()
	_house_door_mat.albedo_color = Color(0.28, 0.16, 0.10)
	_house_door_mat.roughness = 0.60

	_house_garage_mat = StandardMaterial3D.new()
	_house_garage_mat.albedo_color = Color(0.84, 0.85, 0.86)
	_house_garage_mat.roughness = 0.52

	# Pritty Real Photographed Brooklyn / NYC Brick & Concrete PBR Materials!
	_bk_brick_mat = _make_triplanar_pbr("res://assets_pro/brooklyn/brick/Bricks051_1K-JPG", Color(0.82, 0.68, 0.62), 0.34, 0.90)
	_bk_brick_dark_mat = _make_triplanar_pbr("res://assets_pro/brooklyn/brick/Bricks051_1K-JPG", Color(0.56, 0.44, 0.38), 0.34, 0.92)
	_bk_concrete_mat = _make_triplanar_pbr("res://assets_pro/brooklyn/concrete/Concrete031_1K-JPG", Color(0.72, 0.72, 0.70), 0.28, 0.88)
	_bk_iron_mat = StandardMaterial3D.new()
	_bk_iron_mat.albedo_color = Color(0.08, 0.09, 0.10)
	_bk_iron_mat.metallic = 0.78
	_bk_iron_mat.roughness = 0.46

func _make_triplanar_pbr(base_path: String, tint: Color, tri_scale: float, fallback_rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var is_web_m: bool = OS.has_feature("web")
	mat.albedo_color = tint
	mat.roughness = fallback_rough
	if not is_web_m:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3(tri_scale, tri_scale, tri_scale)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var p_col: String = base_path + "_Color.jpg"
	var p_nrm: String = base_path + "_NormalGL.jpg"
	var p_rgh: String = base_path + "_Roughness.jpg"
	if ResourceLoader.exists(p_col):
		mat.albedo_texture = load(p_col) as Texture2D
	else:
		# Avoid bright untextured white blocks when heavy textures are excluded in WebGL2 export
		mat.albedo_color = Color(tint.r * 0.44, tint.g * 0.39, tint.b * 0.36)
	if not is_web_m and ResourceLoader.exists(p_nrm):
		mat.normal_enabled = true
		mat.normal_texture = load(p_nrm) as Texture2D
		mat.normal_scale = 0.65
	if not is_web_m and ResourceLoader.exists(p_rgh):
		mat.roughness_texture = load(p_rgh) as Texture2D
	return mat

func _get_next_building_mat(fallback_wall: Color, fallback_glass: Color) -> ShaderMaterial:
	if not _real_bldg_mats.is_empty():
		var m: ShaderMaterial = _real_bldg_mats[_bldg_mat_counter % _real_bldg_mats.size()]
		_bldg_mat_counter += 1
		return m
	var bmat := ShaderMaterial.new()
	bmat.shader = BuildingShader
	bmat.set_shader_parameter("wall_tint", fallback_wall)
	bmat.set_shader_parameter("glass_tint", fallback_glass)
	return bmat

var _bldg_trim_mat_shared: StandardMaterial3D = null
var _bldg_shop_glow_shared: StandardMaterial3D = null
var _bldg_crown_glow_shared: StandardMaterial3D = null
var _bldg_water_tower_mesh_shared: CylinderMesh = null
var _bldg_spire_mesh_shared: CylinderMesh = null
var _bldg_beacon_mesh_shared: SphereMesh = null

func _ensure_shared_bldg_mats() -> void:
	if _bldg_trim_mat_shared == null:
		_bldg_trim_mat_shared = StandardMaterial3D.new()
		_bldg_trim_mat_shared.albedo_color = Color(0.11, 0.13, 0.17)
		_bldg_trim_mat_shared.metallic = 0.45
		_bldg_trim_mat_shared.roughness = 0.38
	if _bldg_shop_glow_shared == null:
		_bldg_shop_glow_shared = StandardMaterial3D.new()
		_bldg_shop_glow_shared.albedo_color = Color(0.14, 0.16, 0.20)
		_bldg_shop_glow_shared.metallic = 0.65
		_bldg_shop_glow_shared.roughness = 0.08
		_bldg_shop_glow_shared.emission_enabled = true
		_bldg_shop_glow_shared.emission = Color(0.95, 0.68, 0.36)
		_bldg_shop_glow_shared.emission_energy_multiplier = 0.72
	if _bldg_crown_glow_shared == null:
		_bldg_crown_glow_shared = StandardMaterial3D.new()
		_bldg_crown_glow_shared.albedo_color = Color(0.20, 0.86, 1.0)
		_bldg_crown_glow_shared.emission_enabled = true
		_bldg_crown_glow_shared.emission = Color(0.22, 0.88, 1.0)
		_bldg_crown_glow_shared.emission_energy_multiplier = 2.4
	if _bldg_water_tower_mesh_shared == null:
		var wt_mat := StandardMaterial3D.new()
		wt_mat.albedo_color = Color(0.28, 0.21, 0.16)
		wt_mat.roughness = 0.84
		_bldg_water_tower_mesh_shared = CylinderMesh.new()
		_bldg_water_tower_mesh_shared.top_radius = 1.85
		_bldg_water_tower_mesh_shared.bottom_radius = 1.95
		_bldg_water_tower_mesh_shared.height = 3.8
		_bldg_water_tower_mesh_shared.radial_segments = 10
		_bldg_water_tower_mesh_shared.material = wt_mat
	if _bldg_spire_mesh_shared == null:
		_bldg_spire_mesh_shared = CylinderMesh.new()
		_bldg_spire_mesh_shared.top_radius = 0.06
		_bldg_spire_mesh_shared.bottom_radius = 0.32
		_bldg_spire_mesh_shared.height = 8.5
		_bldg_spire_mesh_shared.radial_segments = 6
		_bldg_spire_mesh_shared.material = _bldg_trim_mat_shared
	if _bldg_beacon_mesh_shared == null:
		var bm_mat := StandardMaterial3D.new()
		bm_mat.albedo_color = Color(1.0, 0.16, 0.14)
		bm_mat.emission_enabled = true
		bm_mat.emission = Color(1.0, 0.12, 0.10)
		bm_mat.emission_energy_multiplier = 4.5
		_bldg_beacon_mesh_shared = SphereMesh.new()
		_bldg_beacon_mesh_shared.radius = 0.32
		_bldg_beacon_mesh_shared.height = 0.64
		_bldg_beacon_mesh_shared.radial_segments = 8
		_bldg_beacon_mesh_shared.rings = 6
		_bldg_beacon_mesh_shared.material = bm_mat

const CITY_GLB_PATHS: Array[String] = [
	"res://assets_pro/city_glbs/modern-office-skyscraper.glb",
	"res://assets_pro/city_glbs/new-york-city-building.glb",
	"res://assets_pro/city_glbs/modern-office-building.glb",
	"res://assets_pro/city_glbs/brick-apartment-building.glb",
	"res://assets_pro/city_glbs/city-block-corner-building.glb",
	"res://assets_pro/blender_kit/kit_city_hero_a.glb",
	"res://assets_pro/blender_kit/kit_city_hero_b.glb",
]
var _city_glb_scenes: Array[PackedScene] = []
var _city_glb_aabbs: Array[AABB] = []
var _city_glb_loaded: bool = false
var _city_glb_counter: int = 0

func _ensure_city_glbs_loaded() -> void:
	if _city_glb_loaded:
		return
	_city_glb_loaded = true
	# Cargar rascacielos 3D .glb reales en PC ULTRA, Android ULTRA y en Web si están incluidos en el paquete!
	if OS.has_feature("android") and not OS.has_feature("ultra_edition"):
		return
	for p in CITY_GLB_PATHS:
		if ResourceLoader.exists(p):
			var ps := load(p) as PackedScene
			if ps:
				var probe := ps.instantiate() as Node3D
				if probe:
					var acc := AABB()
					var has_b: bool = false
					var st: Array = [[probe, Transform3D.IDENTITY]]
					while not st.is_empty():
						var item: Array = st.pop_back()
						var cur: Node = item[0]
						var xf: Transform3D = item[1]
						if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
							var lb: AABB = (cur as MeshInstance3D).mesh.get_aabb()
							for ci in range(8):
								var pt: Vector3 = xf * lb.get_endpoint(ci)
								if not has_b:
									acc = AABB(pt, Vector3.ZERO); has_b = true
								else:
									acc = acc.expand(pt)
						for ch in cur.get_children():
							var nxf: Transform3D = xf * (ch as Node3D).transform if ch is Node3D else xf
							st.append([ch, nxf])
					probe.free()
					if has_b and acc.size.y > 0.01:
						_city_glb_scenes.append(ps)
						_city_glb_aabbs.append(acc)

func _add_downtown_block(pos: Vector3, sz: Vector3, wall_c: Color, glass_c: Color, billboard_txt: String = "", bb_col: Color = Color.WHITE, face_dir: Vector3 = Vector3.RIGHT, yaw: float = 0.0) -> void:
	_ensure_shared_bldg_mats()
	_ensure_city_glbs_loaded()
	if not _city_glb_scenes.is_empty():
		var idx: int = _city_glb_counter % _city_glb_scenes.size()
		_city_glb_counter += 1
		var ps: PackedScene = _city_glb_scenes[idx]
		var ab: AABB = _city_glb_aabbs[idx]
		var inst := ps.instantiate() as Node3D
		if inst:
			var root_g := Node3D.new()
			root_g.position = pos
			root_g.rotation.y = yaw
			add_child(root_g)
			_register_structure(pos, maxf(sz.x, sz.z) * 0.55)
			# v21.0.0 ULTRA: Escala arquitectónica proporcional limpia (nunca aplasta ni estira los rascacielos de Blender!)
			var base_w: float = maxf(ab.size.x, ab.size.z)
			var xz_sc: float = clampf(minf(sz.x, sz.z) / maxf(base_w, 0.01), 0.72, 1.38)
			var sy: float = clampf(sz.y / maxf(ab.size.y, 0.01), 0.78, 1.35)
			inst.scale = Vector3(xz_sc, sy, xz_sc)
			var cx: float = (ab.position.x + ab.size.x * 0.5) * xz_sc
			var cz: float = (ab.position.z + ab.size.z * 0.5) * xz_sc
			var min_y: float = ab.position.y * sy
			inst.position = Vector3(-cx, -min_y - 0.35, -cz)
			var bldg_vis: float = 220.0 if (OS.has_feature("web") or OS.has_feature("android")) else 360.0
			_optimize_glb_meshes(inst, bldg_vis)
			root_g.add_child(inst)
			# Sombra de contacto (Ambient Occlusion) en la base del edificio para integrarlo al suelo sin parecer pegado!
			var ao_mi := MeshInstance3D.new()
			var ao_pm := PlaneMesh.new()
			ao_pm.size = Vector2(sz.x + 5.5, sz.z + 5.5)
			var ao_mat := StandardMaterial3D.new()
			ao_mat.albedo_color = Color(0.03, 0.035, 0.045, 0.52)
			ao_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			ao_mat.roughness = 1.0
			ao_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ao_pm.material = ao_mat
			ao_mi.mesh = ao_pm
			ao_mi.position = Vector3(0.0, 0.09, 0.0)
			ao_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root_g.add_child(ao_mi)
			return
	var bmat: ShaderMaterial = _get_next_building_mat(wall_c, glass_c)
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	_register_structure(pos, maxf(sz.x, sz.z) * 0.55)

	var trim_mat: StandardMaterial3D = _bldg_trim_mat_shared
	var shop_glow: StandardMaterial3D = _bldg_shop_glow_shared
	var is_lean: bool = (OS.has_feature("web") or OS.has_feature("android")) and not OS.has_feature("ultra_edition")
	var b_style: int = int(absf(pos.x * 0.7 + pos.z * 1.3)) % 4

	# 1. Podio comercial de planta baja estilo avenida de EE.UU. (1 sola malla en Web/Android para 60 FPS!)
	_h_box(root, Vector3(0.0, -1.5, 0.0), Vector3(sz.x + 1.8, 13.0, sz.z + 1.8), trim_mat)
	if not is_lean:
		_h_box(root, Vector3(0.0, 2.3, 0.0), Vector3(sz.x + 1.95, 3.2, sz.z - 2.0), shop_glow)
		_h_box(root, Vector3(0.0, 4.6, 0.0), Vector3(sz.x + 2.4, 0.55, sz.z + 2.4), trim_mat)

	# 2. Torre principal con fachada fotográfica de EE.UU. (SIN pop-in: visible a distancia completa!)
	var main_h: float = sz.y * (0.76 if b_style == 0 else 0.88)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(sz.x, main_h, sz.z)
	mi.mesh = bm
	mi.material_override = bmat
	mi.position = Vector3(0.0, main_h * 0.5 - 0.5, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_lean else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi)

	if b_style == 0:
		# ESTILO 0: Rascacielos Art-Deco escalonado de Manhattan / Chicago (2 niveles + antena!)
		var s2_h: float = maxf(sz.y * 0.28, 7.0)
		var tier2 := MeshInstance3D.new()
		var t2m := BoxMesh.new()
		t2m.size = Vector3(sz.x * 0.72, s2_h, sz.z * 0.72)
		tier2.mesh = t2m; tier2.material_override = bmat
		tier2.position = Vector3(0.0, main_h + s2_h * 0.5 - 0.4, 0.0)
		tier2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(tier2)
		var spire := MeshInstance3D.new()
		spire.mesh = _bldg_spire_mesh_shared
		spire.position = Vector3(0.0, main_h + s2_h + 4.0, 0.0)
		spire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(spire)
	elif b_style == 1:
		# ESTILO 1: Edificio clásico de ladrillo de Nueva York / Brooklyn con tanque de agua en azotea!
		var wt := MeshInstance3D.new()
		wt.mesh = _bldg_water_tower_mesh_shared
		wt.position = Vector3(sz.x * 0.22, main_h + 2.2, sz.z * 0.12)
		wt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(wt)
	elif b_style == 2:
		# ESTILO 2: Torre moderna de cristal estilo Miami / Los Ángeles con penthouse + voladizo superior!
		var ph := MeshInstance3D.new()
		var phm := BoxMesh.new()
		phm.size = Vector3(sz.x * 0.68, 6.2, sz.z * 0.68)
		ph.mesh = phm; ph.material_override = bmat
		ph.position = Vector3(0.0, main_h + 2.8, 0.0)
		ph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ph)
		_h_box(root, Vector3(0.0, main_h + 6.1, 0.0), Vector3(sz.x * 0.92, 0.95, sz.z * 0.92), trim_mat)
	else:
		# ESTILO 3: Plaza corporativa americana escalonada asimétrica!
		var wing := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(sz.x * 0.56, 7.6, sz.z * 0.78)
		wing.mesh = wm; wing.material_override = bmat
		wing.position = Vector3(sz.x * 0.16, main_h + 3.4, 0.0)
		wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(wing)
		_h_box(root, Vector3(sz.x * 0.16, main_h + 7.3, 0.0), Vector3(sz.x * 0.62, 0.9, sz.z * 0.84), trim_mat)

	if is_lean:
		return

	# 3. 3D Projecting Corner Pilasters & Mid-Tower Horizontal Ledge Band (extra detail on PC)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			_h_box(root, Vector3(float(cx) * (sz.x * 0.5), main_h * 0.5 - 0.5, float(cz) * (sz.z * 0.5)), Vector3(1.1, main_h, 1.1), trim_mat)
	_h_box(root, Vector3(0.0, main_h * 0.52, 0.0), Vector3(sz.x + 0.9, 0.75, sz.z + 0.9), trim_mat)

	if sz.y >= 32.0:
		var beacon := MeshInstance3D.new()
		var bsp := SphereMesh.new()
		bsp.radius = 0.35; bsp.height = 0.70; bsp.radial_segments = 8; bsp.rings = 4
		if _shared_beacon_mat == null:
			_shared_beacon_mat = StandardMaterial3D.new()
			_shared_beacon_mat.albedo_color = Color(1.0, 0.12, 0.10)
			_shared_beacon_mat.emission_enabled = true
			_shared_beacon_mat.emission = Color(1.0, 0.10, 0.08)
			_shared_beacon_mat.emission_energy_multiplier = 6.0
			_beacon_mats.append(_shared_beacon_mat)
		bsp.material = _shared_beacon_mat
		beacon.mesh = bsp
		beacon.position = Vector3(0.0, sz.y + 4.5, 0.0)
		beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(beacon)

	# 5. Optional Plowing LED Architectural Billboard mounted on the street-facing wall
	if not billboard_txt.is_empty():
		var bb_mat := StandardMaterial3D.new()
		bb_mat.albedo_color = Color(0.05, 0.06, 0.09)
		bb_mat.emission_enabled = true
		bb_mat.emission = bb_col * 0.45
		bb_mat.emission_energy_multiplier = 1.7

		var bb_pos := Vector3(pos.x, pos.y + 13.5, pos.z) + face_dir * (sz.x * 0.5 + 0.55)
		var bb := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(13.0, 3.5, 0.38)
		bbm.material = bb_mat
		bb.mesh = bbm
		bb.position = bb_pos
		bb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bb)
		bb.look_at(bb_pos + face_dir, Vector3.UP)

		var lbl := Label3D.new()
		lbl.text = billboard_txt
		lbl.font_size = 64
		lbl.modulate = bb_col.lightened(0.35)
		lbl.outline_size = 8
		lbl.position = Vector3(0.0, 0.0, -0.22)
		lbl.rotation_degrees = Vector3(0, 180, 0)
		bb.add_child(lbl)

var _cached_led_streetlamp: PackedScene = null
var _cached_steel_bridge: PackedScene = null

func _add_streetlamp(pos: Vector3, inward_dir: Vector3, with_light: bool) -> void:
	_lamp_toggle += 1
	# v19.0.0: Farola LED arquitectónica de autopista en Blender 5.3 con PBR de metal (220 tris = 60 FPS!)
	if _cached_led_streetlamp == null and ResourceLoader.exists("res://assets_pro/blender_kit/kit_led_streetlamp.glb"):
		_cached_led_streetlamp = load("res://assets_pro/blender_kit/kit_led_streetlamp.glb") as PackedScene
	if _cached_led_streetlamp != null:
		var l_inst := _cached_led_streetlamp.instantiate() as Node3D
		if l_inst:
			l_inst.position = pos
			l_inst.rotation.y = atan2(inward_dir.x, inward_dir.z)
			var st: Array[Node] = [l_inst]
			while not st.is_empty():
				var c: Node = st.pop_back()
				if c is MeshInstance3D:
					var mi := c as MeshInstance3D
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.visibility_range_end = 210.0
				for ch in c.get_children():
					st.append(ch)
			add_child(l_inst)
			return
	if _shared_lamp_bulb_mat == null:
		_shared_lamp_bulb_mat = StandardMaterial3D.new()
		_shared_lamp_bulb_mat.albedo_color = Color(1.0, 0.86, 0.56)
		_shared_lamp_bulb_mat.emission_enabled = true
		_shared_lamp_bulb_mat.emission = Color(1.0, 0.80, 0.40)
		_shared_lamp_bulb_mat.emission_energy_multiplier = 6.2
	if _shared_lamp_pole_mat == null:
		_shared_lamp_pole_mat = StandardMaterial3D.new()
		_shared_lamp_pole_mat.albedo_color = Color(0.11, 0.12, 0.15)
		_shared_lamp_pole_mat.metallic = 0.74
		_shared_lamp_pole_mat.roughness = 0.36
	if _shared_lamp_cone_mat == null:
		_shared_lamp_cone_mat = StandardMaterial3D.new()
		_shared_lamp_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_lamp_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_lamp_cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_shared_lamp_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shared_lamp_cone_mat.albedo_color = Color(1.0, 0.72, 0.32, 0.05)

	# Sleek procedural urban streetlamp (~40 tris vs 30,600-tri raw photogrammetry GLTF; batches into 3 draw calls!)
	var pole := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 0.08; pc.bottom_radius = 0.14; pc.height = 7.4; pc.radial_segments = 6; pc.rings = 1; pc.material = _shared_lamp_pole_mat
	pole.mesh = pc
	pole.position = pos + Vector3(0, 3.7, 0)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pole)

	var head_pos: Vector3 = pos + Vector3(0, 7.25, 0) + inward_dir * 1.35
	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.12, 0.10, 1.55); am.material = _shared_lamp_pole_mat
	arm.mesh = am
	arm.position = pos + Vector3(0, 7.30, 0) + inward_dir * 0.70
	arm.rotation.y = atan2(inward_dir.x, inward_dir.z)
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arm)

	var bulb := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.16, 0.85); bm.material = _shared_lamp_bulb_mat
	bulb.mesh = bm
	bulb.position = head_pos
	bulb.rotation.y = atan2(inward_dir.x, inward_dir.z)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bulb)

	# Soft volumetric-look warm amber light cone through the rain (Apex Velocity atmosphere!)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.34
	cm.bottom_radius = 3.4
	cm.height = 6.2
	cm.radial_segments = 8
	cm.rings = 1
	cm.material = _shared_lamp_cone_mat
	cone.mesh = cm
	cone.position = head_pos + Vector3(0.0, -3.2, 0.0)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cone)

	# Emissive lamp head + volumetric light cone illuminate the road at 0 dynamic light cost!
	if false and with_light:
		var ol := OmniLight3D.new()
		ol.position = head_pos + Vector3(0, -0.6, 0)
		ol.light_color = Color(1.0, 0.72, 0.34)
		ol.light_energy = 5.0
		ol.omni_range = 24.0
		ol.shadow_enabled = false
		add_child(ol)

var _tree_trunk_mesh_shared: CylinderMesh = null
var _tree_branch_mesh_shared: CylinderMesh = null
var _tree_crown_meshes_shared: Array[CylinderMesh] = []

func _ensure_shared_tree_meshes() -> void:
	if _tree_trunk_mesh_shared != null:
		return
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.18, 0.15, 0.12)
	trunk_mat.roughness = 0.94
	if ResourceLoader.exists("res://assets_pro/nature/bark_2k/Bark007_2K-JPG_Color.jpg"):
		trunk_mat.albedo_texture = load("res://assets_pro/nature/bark_2k/Bark007_2K-JPG_Color.jpg") as Texture2D

	_tree_trunk_mesh_shared = CylinderMesh.new()
	_tree_trunk_mesh_shared.top_radius = 0.13; _tree_trunk_mesh_shared.bottom_radius = 0.30; _tree_trunk_mesh_shared.height = 6.2; _tree_trunk_mesh_shared.radial_segments = 7
	_tree_trunk_mesh_shared.material = trunk_mat

	_tree_branch_mesh_shared = CylinderMesh.new()
	_tree_branch_mesh_shared.top_radius = 0.06; _tree_branch_mesh_shared.bottom_radius = 0.13; _tree_branch_mesh_shared.height = 2.8; _tree_branch_mesh_shared.radial_segments = 6
	_tree_branch_mesh_shared.material = trunk_mat

	# Follaje botánico orgánico escalonado (conos irregulares desaturados estilo bosque real, CERO esferas de juguete!)
	_tree_crown_meshes_shared.clear()
	var leaf_tones: Array[Color] = [Color(0.10, 0.15, 0.09), Color(0.13, 0.18, 0.11), Color(0.08, 0.12, 0.08)]
	var crown_specs: Array = [[0.45, 2.55, 2.6], [0.35, 2.15, 2.5], [0.10, 1.55, 2.4]]
	for ci in range(3):
		var lm := StandardMaterial3D.new()
		lm.albedo_color = leaf_tones[ci]
		lm.roughness = 0.90
		var cm := CylinderMesh.new()
		cm.top_radius = float(crown_specs[ci][0])
		cm.bottom_radius = float(crown_specs[ci][1])
		cm.height = float(crown_specs[ci][2])
		cm.radial_segments = 7
		cm.material = lm
		_tree_crown_meshes_shared.append(cm)

func _add_urban_leafy_tree(pos: Vector3) -> void:
	var g_pos := Vector3(pos.x, minf(pos.y, -0.75), pos.z)
	# v15.1.0: Reemplaza los conos/esferas infantiles con árboles 3D fotorrealistas de Blender (60 FPS!)
	var use_pine: bool = track_id in [4, 9, 15, 19, 23]
	var tree_glb: String = "res://assets_pro/blender_scenery/scenery_pine_tree.glb" if use_pine else "res://assets_pro/blender_scenery/scenery_tropical_tree.glb"
	var sc_t: float = randf_range(0.85, 1.25)
	if _spawn_blender_scenery(tree_glb, g_pos, randf_range(0.0, TAU), Vector3(sc_t, sc_t, sc_t), 230.0) != null:
		return
	if ResourceLoader.exists("res://assets_pro/tree_real.glb"):
		var packed := load("res://assets_pro/tree_real.glb") as PackedScene
		if packed:
			var t_inst := packed.instantiate() as Node3D
			if t_inst:
				t_inst.position = g_pos
				add_child(t_inst)
				return
	pos = g_pos
	_ensure_shared_tree_meshes()

	var trunk := MeshInstance3D.new()
	trunk.mesh = _tree_trunk_mesh_shared
	trunk.position = pos + Vector3(0, 3.1, 0)
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trunk)

	# 3 copas botánicas escalonadas con ligera rotación orgánica (aspecto de pino/ciprés natural adulto!)
	var tier_y: Array[float] = [4.4, 6.2, 7.8]
	for ti in range(3):
		var cr := MeshInstance3D.new()
		cr.mesh = _tree_crown_meshes_shared[ti]
		cr.position = pos + Vector3(0.0, tier_y[ti], 0.0)
		cr.rotation.y = float(ti) * 0.95 + fmod(absf(pos.x + pos.z), 3.14)
		cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cr)

func _add_gas_station(pos: Vector3, yaw: float) -> void:
	# Iconic Apex Velocity illuminated blue/red coastal gas station reflecting onto the damp street!
	var root := Node3D.new()
	root.name = "StreetPasStation"
	root.position = pos
	root.rotation.y = yaw
	add_child(root)

	var blue_glow := StandardMaterial3D.new()
	blue_glow.albedo_color = Color(0.14, 0.45, 1.0)
	blue_glow.emission_enabled = true
	blue_glow.emission = Color(0.14, 0.48, 1.0)
	blue_glow.emission_energy_multiplier = 2.6

	var red_glow := StandardMaterial3D.new()
	red_glow.albedo_color = Color(0.95, 0.14, 0.16)
	red_glow.emission_enabled = true
	red_glow.emission = Color(0.95, 0.14, 0.16)
	red_glow.emission_energy_multiplier = 2.4

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.92, 0.94, 0.96)
	white_mat.roughness = 0.35

	var shop_glass := StandardMaterial3D.new()
	shop_glass.albedo_color = Color(0.08, 0.11, 0.16)
	shop_glass.metallic = 0.68
	shop_glass.roughness = 0.08
	shop_glass.emission_enabled = true
	shop_glass.emission = Color(0.55, 0.68, 0.85)
	shop_glass.emission_energy_multiplier = 0.28

	# Illuminated ouel Canopy + Blue/Red oascia
	var canopy := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(14.0, 0.9, 22.0)
	cm.material = white_mat
	canopy.mesh = cm
	canopy.position = Vector3(0.0, 5.4, 0.0)
	root.add_child(canopy)

	var fascia := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(14.3, 0.65, 22.3)
	fm.material = blue_glow
	fascia.mesh = fm
	fascia.position = Vector3(0.0, 5.8, 0.0)
	root.add_child(fascia)

	# 4 Support Pillars + ouel Pumps
	for px in [-4.5, 4.5]:
		for pz in [-6.5, 6.5]:
			var pil := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.65, 5.4, 0.65)
			pm.material = white_mat
			pil.mesh = pm
			pil.position = Vector3(float(px), 2.7, float(pz))
			root.add_child(pil)

			var pump := MeshInstance3D.new()
			var ppm := BoxMesh.new()
			ppm.size = Vector3(1.1, 1.9, 0.8)
			ppm.material = red_glow
			pump.mesh = ppm
			pump.position = Vector3(float(px), 0.95, float(pz) + 1.4)
			root.add_child(pump)

	# Convenience store behind the canopy
	var shop := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(9.0, 4.4, 20.0)
	sm.material = white_mat
	shop.mesh = sm
	shop.position = Vector3(11.5, 2.2, 0.0)
	root.add_child(shop)

	var win := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.2, 2.4, 15.0)
	wm.material = shop_glass
	win.mesh = wm
	win.position = Vector3(6.95, 2.0, 0.0)
	root.add_child(win)

	# Emissive canopy illuminates the gas station at 0 dynamic light cost!
	if false:
		var glow_l := OmniLight3D.new()
		glow_l.position = Vector3(-2.0, 4.6, 0.0)
		glow_l.light_color = Color(0.45, 0.72, 1.0)
		glow_l.light_energy = 5.5
		glow_l.omni_range = 28.0
		glow_l.shadow_enabled = false
		root.add_child(glow_l)

func _add_steel_truss_bridge(pos: Vector3, yaw: float) -> void:
	# v19.0.0: Puente metálico de cerchas Warren en Blender 5.3 con texturas PBR reales de PolyHaven + Cycles AO!
	if _cached_steel_bridge == null and ResourceLoader.exists("res://assets_pro/blender_kit/kit_steel_bridge.glb"):
		_cached_steel_bridge = load("res://assets_pro/blender_kit/kit_steel_bridge.glb") as PackedScene
	if _cached_steel_bridge != null:
		var b_inst := _cached_steel_bridge.instantiate() as Node3D
		if b_inst:
			b_inst.name = "SteelTrussBridge_Blender"
			b_inst.position = pos
			b_inst.rotation.y = yaw
			b_inst.scale = Vector3(clampf((ROAD_WIDTH + 10.0) / 29.0, 0.85, 1.35), 1.0, 1.0)
			_enable_kit_shadows(b_inst, true)
			add_child(b_inst)
			return
	# Fallback procedural
	var root := Node3D.new()
	root.name = "SteelTrussBridge"
	root.position = pos
	root.rotation.y = yaw
	add_child(root)

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.22, 0.21, 0.20)
	steel.metallic = 0.65
	steel.roughness = 0.58

	var warm_lamp := StandardMaterial3D.new()
	warm_lamp.albedo_color = Color(1.0, 0.82, 0.48)
	warm_lamp.emission_enabled = true
	warm_lamp.emission = Color(1.0, 0.78, 0.36)
	warm_lamp.emission_energy_multiplier = 3.5

	var span: float = ROAD_WIDTH + 10.0
	# Main lower & upper bridge girders
	for gy in [7.2, 10.4]:
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(span, 0.65, 3.8)
		bm.material = steel
		beam.mesh = bm
		beam.position = Vector3(0.0, float(gy), 0.0)
		root.add_child(beam)

	# Side piers & diagonal X-truss struts
	for s in [-1.0, 1.0]:
		var pier := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(2.2, 10.5, 4.2)
		pm.material = steel
		pier.mesh = pm
		pier.position = Vector3(float(s) * (span * 0.5), 5.25, 0.0)
		root.add_child(pier)

	for ti in range(-4, 5):
		var strut := MeshInstance3D.new()
		var stm := BoxMesh.new()
		stm.size = Vector3(0.35, 3.8, 3.6)
		stm.material = steel
		strut.mesh = stm
		strut.position = Vector3(float(ti) * 3.1, 8.8, 0.0)
		strut.rotation_degrees = Vector3(0.0, 0.0, 32.0 if ti % 2 == 0 else -32.0)
		root.add_child(strut)

	# Hanging warm amber street lights beneath the bridge
	for lx in [-6.0, 0.0, 6.0]:
		var lb := MeshInstance3D.new()
		var lbm := BoxMesh.new()
		lbm.size = Vector3(1.4, 0.22, 0.45)
		lbm.material = warm_lamp
		lb.mesh = lbm
		lb.position = Vector3(float(lx), 6.8, 0.0)
		root.add_child(lb)

var _gs_conc_shared: StandardMaterial3D = null
var _gs_red_shared: StandardMaterial3D = null
var _gs_blue_shared: StandardMaterial3D = null
var _gs_roof_shared: StandardMaterial3D = null

var _cached_vip_grandstand: PackedScene = null
var _cached_bus_shelter: PackedScene = null

func _add_grandstand(pos: Vector3, yaw: float) -> void:
	# v23.0.0 ULTRA: Grada VIP de Blender 5.3 con Cycles AO reemplazando las cajas procedurales antiguas!
	if _cached_vip_grandstand == null and ResourceLoader.exists("res://assets_pro/blender_kit/kit_vip_grandstand.glb"):
		_cached_vip_grandstand = load("res://assets_pro/blender_kit/kit_vip_grandstand.glb") as PackedScene
	if _cached_vip_grandstand != null:
		var gs_inst := _cached_vip_grandstand.instantiate() as Node3D
		if gs_inst:
			gs_inst.position = pos
			gs_inst.rotation.y = yaw
			_enable_kit_shadows(gs_inst, true, 240.0 if (OS.has_feature("android") or OS.has_feature("web")) else 0.0)
			add_child(gs_inst)
			return
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)

	if _gs_conc_shared == null:
		# Tribuna arquitectónica FIA seria (concreto oscuro + gradas grafito + acero cepillado + luz estadio blanca!)
		_gs_conc_shared = StandardMaterial3D.new(); _gs_conc_shared.albedo_color = Color(0.18, 0.19, 0.22); _gs_conc_shared.roughness = 0.86
		_gs_red_shared = StandardMaterial3D.new(); _gs_red_shared.albedo_color = Color(0.12, 0.13, 0.16); _gs_red_shared.roughness = 0.68; _gs_red_shared.metallic = 0.15
		_gs_blue_shared = StandardMaterial3D.new(); _gs_blue_shared.albedo_color = Color(0.24, 0.25, 0.29); _gs_blue_shared.roughness = 0.62; _gs_blue_shared.metallic = 0.22
		_gs_roof_shared = StandardMaterial3D.new(); _gs_roof_shared.albedo_color = Color(0.14, 0.15, 0.18); _gs_roof_shared.metallic = 0.65; _gs_roof_shared.roughness = 0.28
	var conc := _gs_conc_shared
	var seat_red := _gs_red_shared
	var seat_blue := _gs_blue_shared
	var roof_mat := _gs_roof_shared

	# Base sólida de concreto enterrada -10m para que las gradas NUNCA floten en pistas elevadas!
	var plinth := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(38.4, 10.0, 10.2)
	pm.material = conc
	plinth.mesh = pm
	plinth.position = Vector3(0.0, -5.0, 3.2)
	root.add_child(plinth)

	for step_i in range(5):
		var tier := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(38.0, 1.05, 2.0)
		bm.material = conc if step_i == 0 else (seat_red if step_i % 2 == 1 else seat_blue)
		tier.mesh = bm
		tier.position = Vector3(0.0, 0.55 + float(step_i) * 1.05, float(step_i) * 1.65)
		root.add_child(tier)
		# Público colorido en las filas superiores (agrupado en StaticTrackBatches -> 0 costo FPS!)
		if step_i >= 1:
			var crowd_cols: Array[Color] = [Color(0.92, 0.22, 0.22), Color(0.18, 0.56, 0.94), Color(0.96, 0.82, 0.18), Color(0.92, 0.94, 0.96), Color(0.22, 0.84, 0.46)]
			for ci in range(11):
				var sp_mi := MeshInstance3D.new()
				var sbm := BoxMesh.new()
				sbm.size = Vector3(0.55, 0.85, 0.42)
				sbm.material = _sig_mat(crowd_cols[(ci + step_i * 3) % crowd_cols.size()], 0.78, 0.0)
				sp_mi.mesh = sbm
				sp_mi.position = Vector3(-16.0 + float(ci) * 3.2 + float(step_i % 2) * 1.1, 1.45 + float(step_i) * 1.05, float(step_i) * 1.65)
				sp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(sp_mi)

	var canopy := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(39.0, 0.32, 10.5)
	cm.material = roof_mat
	canopy.mesh = cm
	canopy.position = Vector3(0.0, 8.2, 3.2)
	canopy.rotation_degrees = Vector3(-11, 0, 0)
	root.add_child(canopy)

# ============================================================
# TIRE BARRIERS, BRAKINP BOARDS, CHEVRONS, BRIDPES & TREES
# ============================================================
func _build_trackside_scenery() -> void:
	var chev_red := StandardMaterial3D.new()
	chev_red.albedo_color = Color(0.18, 0.20, 0.23)
	chev_red.roughness = 0.45

	var chev_white := StandardMaterial3D.new()
	chev_white.albedo_color = Color(0.76, 0.78, 0.80)
	chev_white.roughness = 0.45

	var bridge_red := StandardMaterial3D.new()
	bridge_red.albedo_color = Color(0.14, 0.15, 0.18)
	bridge_red.metallic = 0.65
	bridge_red.roughness = 0.34

	var bridge_blue := StandardMaterial3D.new()
	bridge_blue.albedo_color = Color(0.18, 0.20, 0.24)
	bridge_blue.metallic = 0.65
	bridge_blue.roughness = 0.34

	var frame_white := StandardMaterial3D.new()
	frame_white.albedo_color = Color(0.20, 0.22, 0.26)
	frame_white.metallic = 0.70
	frame_white.roughness = 0.36

	var trunk_mat: StandardMaterial3D = _make_triplanar_pbr("res://assets_pro/nature/bark_2k/Bark007_2K-JPG", Color(0.76, 0.66, 0.56), 0.55, 0.90)

	var palm_leaf := StandardMaterial3D.new()
	palm_leaf.albedo_color = Color(0.16, 0.42, 0.15)
	palm_leaf.roughness = 0.74

	var cypress_leaf := StandardMaterial3D.new()
	cypress_leaf.albedo_color = Color(0.11, 0.30, 0.12)
	cypress_leaf.roughness = 0.82

	# Place PP Braking Distance Boards (150m, 100m, 50m) approaching Turn 1 (scaled to SAMPLES!)
	for brk in [[int(SAMPLES * 0.08), "150"], [int(SAMPLES * 0.115), "100"], [int(SAMPLES * 0.15), "50"]]:
		var idx: int = int(brk[0])
		var p_b: Vector3 = _sample_points[idx]
		var f_b: Vector3 = _sample_forwards[idx]
		var r_b: Vector3 = f_b.cross(Vector3.UP).normalized()
		_add_braking_board(p_b - r_b * (ROAD_WIDTH * 0.5 + 2.6) + Vector3(0, 1.7, 0), f_b, str(brk[1]), chev_white)

	# Official GP Sector 1 (31%) & Sector 2 (66%) Overhead Timing Gantries!
	_add_sector_gantry(int(SAMPLES * 0.31), "SECTOR 1  ·  CRONO GP", Color(0.18, 0.92, 0.48))
	_add_sector_gantry(int(SAMPLES * 0.66), "SECTOR 2  ·  CRONO GP", Color(0.76, 0.28, 1.0))

	# Distinct Architectural Identity per City (Miami Art Deco / Tokyo Shibuya Neon / Monaco Mediterranean PP!)
	var urban_palettes: Array = [
		[Color(0.24, 0.23, 0.22), Color(0.10, 0.16, 0.24)],
		[Color(0.16, 0.18, 0.22), Color(0.08, 0.14, 0.22)],
		[Color(0.26, 0.18, 0.15), Color(0.09, 0.13, 0.19)],
	]
	if track_id == 0:
		# COSTA DORADA · AVENIDA: Warm coastal Art Deco pastels & turquoise glass
		urban_palettes = [
			[Color(0.32, 0.30, 0.28), Color(0.08, 0.26, 0.30)],
			[Color(0.34, 0.24, 0.22), Color(0.10, 0.20, 0.28)],
			[Color(0.26, 0.28, 0.30), Color(0.06, 0.28, 0.32)],
		]
	elif track_id == 1:
		# NEO DISTRITO · AUTOPISTA: Dark slate cyberpunk steel & electric indigo glass
		urban_palettes = [
			[Color(0.10, 0.11, 0.15), Color(0.06, 0.12, 0.24)],
			[Color(0.12, 0.10, 0.16), Color(0.12, 0.08, 0.22)],
			[Color(0.08, 0.10, 0.14), Color(0.05, 0.16, 0.26)],
		]
	elif track_id == 3:
		# CANYON RALLY · TODO TIERRA: Warm sandstone canyon rocks & ochre mesas
		urban_palettes = [
			[Color(0.54, 0.30, 0.18), Color(0.36, 0.20, 0.12)],
			[Color(0.46, 0.26, 0.16), Color(0.32, 0.18, 0.11)],
			[Color(0.60, 0.36, 0.20), Color(0.42, 0.24, 0.14)],
		]
	elif track_id == 4:
		# MONTE APEX · MONTAÑA: Alpine granite peaks & glacial steel chalets
		urban_palettes = [
			[Color(0.28, 0.32, 0.38), Color(0.64, 0.72, 0.80)],
			[Color(0.22, 0.26, 0.32), Color(0.48, 0.56, 0.66)],
			[Color(0.34, 0.36, 0.40), Color(0.76, 0.82, 0.88)],
		]
	else:
		# RIVIERA · CIRCUITO PP: Warm Riviera cream, limestone & terracotta
		urban_palettes = [
			[Color(0.38, 0.34, 0.28), Color(0.12, 0.18, 0.24)],
			[Color(0.40, 0.28, 0.22), Color(0.10, 0.16, 0.22)],
			[Color(0.34, 0.32, 0.29), Color(0.14, 0.20, 0.26)],
		]
	var b_step: int = 11 if (OS.has_feature("web") or OS.has_feature("android")) else 7
	for i in range(6, SAMPLES, b_step):
		if i >= int(SAMPLES * 0.33) and i <= int(SAMPLES * 0.47):
			continue
		var p_u: Vector3 = _sample_points[i]
		var f_u: Vector3 = _sample_forwards[i]
		var f_flat: Vector3 = Vector3(f_u.x, 0.0, f_u.z).normalized()
		var r_u: Vector3 = f_flat.cross(Vector3.UP).normalized()
		for s in [-1.0, 1.0]:
			var side_f: float = float(s)
			# Placed cleanly beside the street sidewalk with ZERO overlap check!
			var h_pos: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 10.6) * side_f
			h_pos.y = -0.50
			if _is_near_shortcut(h_pos, 13.5):
				continue
			var c_d: float = curve.get_closest_offset(h_pos)
			if curve.sample_baked(c_d).distance_to(h_pos) > ROAD_WIDTH * 0.5 + 7.2:
				var face_road_yaw: float = atan2(-r_u.x * side_f, -r_u.z * side_f)
				var lot_k: int = absi(i + int(s + 2)) % 5
				if track_id in [3, 5, 6, 11, 16, 18, 20]:
					# Desiertos, Volcán, Cañones, Salar, Giza: Mesetas y rocas naturales ancladas al suelo!
					var m_pos: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 16.0) * side_f
					m_pos.y = -0.50
					if not _has_structure_overlap(m_pos, 12.0) and curve.sample_baked(curve.get_closest_offset(m_pos)).distance_to(m_pos) > ROAD_WIDTH * 0.5 + 10.0:
						_register_structure(m_pos, 12.0)
						_add_canyon_mesa(m_pos, Vector3(randf_range(14.0, 24.0), randf_range(10.0, 28.0), randf_range(14.0, 24.0)))
				elif track_id in [4, 9, 13, 17, 19, 23]:
					# Montañas, Glaciar, Sakura, Acantilado, Tundra, Cumbre: Picos naturales anclados al suelo!
					var pk_pos: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 18.0) * side_f
					pk_pos.y = -0.50
					if not _has_structure_overlap(pk_pos, 13.0) and curve.sample_baked(curve.get_closest_offset(pk_pos)).distance_to(pk_pos) > ROAD_WIDTH * 0.5 + 11.0:
						_register_structure(pk_pos, 13.0)
						_add_alpine_peak(pk_pos, randf_range(12.0, 20.0), randf_range(22.0, 48.0))
				elif track_id in [7, 15, 21, 25, 26]:
					# Selvas (7, 21, 25 Amazonas, 26 Templo Maya) y Bosque Rojo (15): Vegetación anclada al suelo!
					var tr_pos: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 12.0) * side_f
					tr_pos.y = -0.50
					if not _has_structure_overlap(tr_pos, 7.5):
						_register_structure(tr_pos, 7.5)
						_add_urban_leafy_tree(tr_pos)
						if track_id in [25, 26]:
							var tr_pos2: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 22.0) * side_f
							tr_pos2.y = -0.50
							_add_urban_leafy_tree(tr_pos2)
				elif track_id in [8, 10, 22, 24]:
					# Circuitos de Estadio / GP / Autopista: Gradas deportivas ancladas al suelo
					if i % 22 == 6:
						var gr_pos: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 22.0) * side_f
						gr_pos.y = -0.50
						if not _has_structure_overlap(gr_pos, 16.0) and _is_clear_of_road(gr_pos, ROAD_WIDTH * 0.5 + 14.0):
							_register_structure(gr_pos, 16.0)
							_add_grandstand(gr_pos, face_road_yaw)
				elif track_id in [0, 1, 2]:
					# Solo Miami (0), Tokyo (1) y Mónaco (2) usan torres urbanas ancladas al suelo!
					var b_pos_t: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 17.5) * side_f
					b_pos_t.y = -0.50
					if not _has_structure_overlap(b_pos_t, 13.5) and _is_clear_of_road(b_pos_t, ROAD_WIDTH * 0.5 + 14.5):
						_register_structure(b_pos_t, 13.5)
						var pal_t: Array = urban_palettes[(i + int(s + 2)) % urban_palettes.size()]
						var bh_min: float = 34.0 if track_id == 1 else (14.0 if track_id == 2 else 18.0)
						var bh_max: float = 76.0 if track_id == 1 else (30.0 if track_id == 2 else 44.0)
						_add_downtown_block(b_pos_t, Vector3(randf_range(14.0, 18.0), randf_range(bh_min, bh_max), randf_range(14.0, 18.0)), pal_t[0] as Color, pal_t[1] as Color, "", Color.WHITE, Vector3.RIGHT, face_road_yaw)
						if track_id == 1 and i % 14 == 6:
							var shib_texts: Array[String] = ["NEO BAY", "WANGAN", "APEX GT", "TURBO", "APEX"]
							var shib_cols: Array[Color] = [Color(1.0, 0.14, 0.62), Color(0.14, 0.90, 1.0), Color(1.0, 0.78, 0.12), Color(0.66, 0.24, 1.0)]
							var s_idx: int = absi(i + int(s + 2))
							_add_city_neon_sign(p_u + r_u * (ROAD_WIDTH * 0.5 + 6.4) * side_f + Vector3(0, 7.5, 0), face_road_yaw, shib_texts[s_idx % shib_texts.size()], shib_cols[s_idx % shib_cols.size()], true)
						elif track_id == 0 and i % 22 == 6:
							var m_col: Color = Color(0.14, 0.96, 0.88) if (i % 2 == 0) else Color(1.0, 0.34, 0.52)
							_add_city_neon_sign(p_u + r_u * (ROAD_WIDTH * 0.5 + 6.2) * side_f + Vector3(0, 5.2, 0), face_road_yaw, "COSTA DORADA", m_col, false)
						elif track_id == 2 and i % 22 == 6:
							_add_city_neon_sign(p_u + r_u * (ROAD_WIDTH * 0.5 + 6.2) * side_f + Vector3(0, 5.2, 0), face_road_yaw, "RIVIERA GP", Color(1.0, 0.82, 0.24), false)
				elif false:
					if not _has_structure_overlap(h_pos, 7.4):
						_register_structure(h_pos, 7.4)
						_add_brooklyn_brownstone(h_pos, face_road_yaw, i + int(s + 2))
						if track_id == 0 and i % 21 == 6:
							# MIAMI Art Deco Turquoise/Coral Neon Marquee Strip!
							var m_col: Color = Color(0.14, 0.96, 0.88) if (i % 2 == 0) else Color(1.0, 0.34, 0.52)
							_add_city_neon_sign(p_u + r_u * (ROAD_WIDTH * 0.5 + 6.2) * side_f + Vector3(0, 5.2, 0), face_road_yaw, "COSTA DORADA", m_col, false)
						elif track_id == 2 and i % 21 == 6:
							# MÓNACO PP Riviera Pold & Crimson Banner!
							_add_city_neon_sign(p_u + r_u * (ROAD_WIDTH * 0.5 + 6.2) * side_f + Vector3(0, 5.2, 0), face_road_yaw, "RIVIERA GP", Color(1.0, 0.82, 0.24), false)
				elif lot_k == 3:
					if not _has_structure_overlap(h_pos, 7.6):
						_register_structure(h_pos, 7.6)
						_add_neighborhood_house(h_pos, face_road_yaw, i + int(s + 2))
				else:
					var b_pos: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 16.8) * side_f
					b_pos.y = -0.50
					if not _is_near_shortcut(b_pos, 17.0) and not _has_structure_overlap(b_pos, 12.2) and curve.sample_baked(curve.get_closest_offset(b_pos)).distance_to(b_pos) > ROAD_WIDTH * 0.5 + 12.0:
						var pal: Array = urban_palettes[(i + int(s + 2)) % urban_palettes.size()]
						_add_downtown_block(b_pos, Vector3(randf_range(16.0, 20.0), randf_range(28.0, 64.0), randf_range(16.0, 20.0)), pal[0] as Color, pal[1] as Color, "", Color.WHITE, Vector3.RIGHT, face_road_yaw)
		# Curbside urban micro-props ONLY on urban tracks (0, 1, 2) — ZERO city props in Desert (3) or Mountain (4)!
		if track_id < 3:
			if not OS.has_feature("web"):
				if i % 15 == 5:
					var dm_pos: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 3.2)
					if not _is_near_shortcut(dm_pos, 9.0):
						_add_street_dumpster(dm_pos, atan2(-r_u.x, -r_u.z))
				if i % 40 == 20:
					var bs_pos: Vector3 = p_u - r_u * (ROAD_WIDTH * 0.5 + 3.0)
					if not _is_near_shortcut(bs_pos, 10.0):
						_add_bus_shelter(bs_pos, atan2(r_u.x, r_u.z))
			if i % (22 if OS.has_feature("web") else 15) == 0:
				var lp_r: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 1.9)
				var lp_l: Vector3 = p_u - r_u * (ROAD_WIDTH * 0.5 + 1.9)
				if not _is_near_shortcut(lp_r, 9.0):
					_add_streetlamp(lp_r, -r_u, false)
				if not _is_near_shortcut(lp_l, 9.0):
					_add_streetlamp(lp_l, r_u, false)
			if not OS.has_feature("web"):
				if i % 25 == 0:
					var sp_pos: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 1.65)
					if not _is_near_shortcut(sp_pos, 9.0):
						_add_us_stop_sign(sp_pos, f_flat)
				if i % 35 == 15:
					var street_names: Array[String] = ["FLATBUSH AVE", "BEDFORD AVE", "FULTON ST", "ATLANTIC AVE", "BROOKLYN BLVD"]
					var tl_pos: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 1.85)
					if not _is_near_shortcut(tl_pos, 10.0):
						_add_traffic_light(tl_pos, -r_u, f_flat, street_names[(i / 35) % street_names.size()])
				if i % 20 == 10:
					var up_pos: Vector3 = p_u - r_u * (ROAD_WIDTH * 0.5 + 2.4)
					if not _is_near_shortcut(up_pos, 9.5):
						_add_utility_pole(up_pos, f_flat)

	for i in range(0, SAMPLES, 6):
		# Skip scenery inside the tunnel (0.33..0.47)
		if i >= int(SAMPLES * 0.33) and i <= int(SAMPLES * 0.47):
			continue
		var p: Vector3 = _sample_points[i]
		var f: Vector3 = _sample_forwards[i]
		var f_next: Vector3 = _sample_forwards[(i + 5) % SAMPLES]
		var right: Vector3 = f.cross(Vector3.UP).normalized()
		var turn_dot: float = f.dot(f_next)

		if turn_dot < 0.965:
			var turn_side: float = 1.0 if f.cross(f_next).y > 0.0 else -1.0
			var sign_pos: Vector3 = p + right * (ROAD_WIDTH * 0.5 + 2.5) * turn_side + Vector3(0, 2.0, 0)
			var board := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(3.2, 1.45, 0.22)
			# NFS / US Highway reflective amber-on-black chevron arrow board (0 extra draw calls!)
			bm.material = _get_nfs_chevron_material()
			board.mesh = bm
			board.position = sign_pos
			add_child(board)
			board.look_at(sign_pos - Vector3(f.x, 0.0, f.z), Vector3.UP)

			# Crisp low-poly PBR Jersey Concrete Road Barriers (24 tris vs 60,928-tri raw photogrammetry GLTF!)
			var br_pos: Vector3 = p + right * (ROAD_WIDTH * 0.5 + 1.55) * turn_side
			var bar_mat: Material = _bk_concrete_mat if _bk_concrete_mat else chev_white
			var bar_yaw: float = atan2(f.x, f.z)
			var bar_base := MeshInstance3D.new()
			var bbm := BoxMesh.new()
			bbm.size = Vector3(0.72, 0.45, 3.2); bbm.material = bar_mat
			bar_base.mesh = bbm
			bar_base.position = br_pos + Vector3(0.0, 0.225, 0.0)
			bar_base.rotation.y = bar_yaw
			add_child(bar_base)
			var bar_top := MeshInstance3D.new()
			var btm := BoxMesh.new()
			btm.size = Vector3(0.36, 0.65, 3.15); btm.material = bar_mat
			bar_top.mesh = btm
			bar_top.position = br_pos + Vector3(0.0, 0.75, 0.0)
			bar_top.rotation.y = bar_yaw
			add_child(bar_top)

			# Alpha-cutout botanical roadside shrubs (PC Forward+ uses real 3D photogrammetry shrub_02 + fire_hydrant + metal_trash_can!)
			if i % 18 == 0 and not (track_id in [3, 4, 5, 6, 9, 16, 18, 19, 20, 23]):
				var sh_pos: Vector3 = p + right * (ROAD_WIDTH * 0.5 + 4.8) * (-turn_side)
				var ph_shrub := _spawn_ph_prop("shrub_02", sh_pos, randf_range(0.0, TAU), Vector3(1.8, 1.8, 1.8), 115.0)
				if ph_shrub == null:
					_ensure_botanical_foliage_mats()
					var s_sz: float = randf_range(2.2, 3.2)
					for ci_s in range(2):
						var sh := MeshInstance3D.new()
						var qm_s := QuadMesh.new()
						qm_s.size = Vector2(s_sz, s_sz * 0.78)
						qm_s.material = _oak_canopy_mat
						sh.mesh = qm_s
						sh.position = sh_pos + Vector3(0.0, s_sz * 0.34, 0.0)
						sh.rotation.y = float(ci_s) * PI * 0.5 + randf_range(-0.2, 0.2)
						sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						add_child(sh)
			# PC Forward+ UE5 Urban Curb Details: Real 3D Photogrammetry Fire Hydrants, Trash Cans & Concrete Barriers!
			if i % 24 == 0 and not (track_id in [3, 4, 5, 6, 7, 9, 16, 18, 19, 20, 23, 25, 26]):
				var curb_pos: Vector3 = p + right * (ROAD_WIDTH * 0.5 + 1.35) * (-turn_side)
				var curb_yaw: float = atan2(f.x, f.z)
				if (i / 24) % 3 == 0:
					_spawn_ph_prop("fire_hydrant", curb_pos, curb_yaw, Vector3(1.25, 1.25, 1.25), 95.0)
				elif (i / 24) % 3 == 1:
					_spawn_ph_prop("metal_trash_can", curb_pos, curb_yaw, Vector3(1.2, 1.2, 1.2), 95.0)
				else:
					_spawn_ph_prop("utility_box_01", curb_pos + right * 0.6 * (-turn_side), curb_yaw, Vector3(1.3, 1.3, 1.3), 105.0)
			if i % 36 == 0:
				var bld_pos: Vector3 = p + right * (ROAD_WIDTH * 0.5 + 11.5) * turn_side
				var bld := MeshInstance3D.new()
				var bldm := SphereMesh.new()
				var b_rad: float = randf_range(1.6, 2.6)
				bldm.radius = b_rad; bldm.height = b_rad * 1.3; bldm.radial_segments = 7; bldm.rings = 4; bldm.material = bar_mat
				bld.mesh = bldm
				bld.position = bld_pos + Vector3(0.0, b_rad * 0.35, 0.0)
				bld.rotation.y = randf_range(0.0, TAU)
				add_child(bld)

			if not OS.has_feature("web"):
				var tire_pos: Vector3 = p + right * (ROAD_WIDTH * 0.5 + 2.35) * turn_side
				_add_tire_stack(tire_pos, chev_red if (i / 6) % 2 == 0 else chev_white)

		if i > 0 and i % 52 == 0:
			var arch_mat: Material = bridge_red if (i / 52) % 2 == 0 else bridge_blue
			_add_sponsor_arch(p, f, arch_mat, frame_white)

	var t_step: int = 26 if (OS.has_feature("web") or OS.has_feature("android")) else 16
	for i in range(0, SAMPLES, t_step):
		if i >= int(SAMPLES * 0.33) and i <= int(SAMPLES * 0.47):
			continue
		var pt: Vector3 = _sample_points[i]
		var ft: Vector3 = _sample_forwards[i]
		var rt: Vector3 = ft.cross(Vector3.UP).normalized()
		for s in [-1.0, 1.0]:
			var tree_pos: Vector3 = pt + rt * (ROAD_WIDTH * 0.5 + randf_range(7.5, 22.0)) * float(s)
			tree_pos.y = 0.0
			var closest_d: float = curve.get_closest_offset(tree_pos)
			if curve.sample_baked(closest_d).distance_to(tree_pos) > ROAD_WIDTH * 0.85:
				if track_id == 0:
					_add_palm_tree(tree_pos, trunk_mat, palm_leaf) # Costa Dorada: Palmeras tropicales
				elif track_id == 2 or track_id == 4:
					_add_cypress_tree(tree_pos, trunk_mat, cypress_leaf) # Riviera & Monte Apex: Cipreses / Pinos alpinos
				elif track_id == 3:
					_add_canyon_mesa(tree_pos, Vector3(randf_range(3.5, 6.0), randf_range(2.2, 4.8), randf_range(3.5, 6.0))) # Canyon Rally: Rocas de desierto
				else:
					_add_cypress_tree(tree_pos, trunk_mat, cypress_leaf)

var _canyon_rock_mat: StandardMaterial3D = null
var _alpine_rock_mat: StandardMaterial3D = null
var _alpine_snow_mat: StandardMaterial3D = null

func _add_canyon_mesa(pos: Vector3, sz: Vector3) -> void:
	# Anclar mesetas al suelo (y = -0.9) para que NUNCA floten sobre la arena!
	pos = Vector3(pos.x, minf(pos.y, -0.9), pos.z)
	# v15.1.0: Mesetas estratificadas esculpidas en Blender con PBR real (reemplaza los cilindros naranjas!)
	var sc_m := Vector3(sz.x / 20.0, sz.y / 24.0, sz.z / 20.0)
	if _spawn_blender_scenery("res://assets_pro/blender_scenery/scenery_canyon_mesa.glb", pos, randf_range(0.0, TAU), sc_m, 0.0) != null:
		return
	var bld := _spawn_ph_prop("boulder_01", pos + Vector3(0.0, sz.y * 0.22, 0.0), randf_range(0.0, TAU), Vector3(sz.x * 0.55, sz.y * 0.45, sz.z * 0.55))
	if bld != null:
		return
	if _canyon_rock_mat == null:
		_canyon_rock_mat = StandardMaterial3D.new()
		_canyon_rock_mat.albedo_color = Color(0.94, 0.62, 0.44)
		_canyon_rock_mat.roughness = 0.92
		if ResourceLoader.exists("res://assets_pro/biomes/canyon_color.jpg"):
			_canyon_rock_mat.albedo_texture = load("res://assets_pro/biomes/canyon_color.jpg")
			_canyon_rock_mat.uv1_scale = Vector3(2.0, 2.0, 2.0)
		if ResourceLoader.exists("res://assets_pro/biomes/canyon_normal.jpg"):
			_canyon_rock_mat.normal_enabled = true
			_canyon_rock_mat.normal_texture = load("res://assets_pro/biomes/canyon_normal.jpg")
			_canyon_rock_mat.normal_scale = 1.65
	# Formación rocosa orgánica facetada (NO caja plana!)
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = sz.x * 0.44; cm.bottom_radius = sz.x * 0.62; cm.height = sz.y; cm.radial_segments = 7
	base.mesh = cm
	base.material_override = _canyon_rock_mat
	base.position = pos + Vector3(0.0, sz.y * 0.46, 0.0)
	base.rotation.y = randf_range(0.0, TAU)
	add_child(base)
	var cap := MeshInstance3D.new()
	var cm2 := CylinderMesh.new()
	cm2.top_radius = sz.x * 0.28; cm2.bottom_radius = sz.x * 0.45; cm2.height = sz.y * 0.48; cm2.radial_segments = 6
	cap.mesh = cm2
	cap.material_override = _canyon_rock_mat
	cap.position = pos + Vector3(sz.x * 0.08, sz.y * 0.94, -sz.x * 0.06)
	cap.rotation.y = base.rotation.y + 0.6
	add_child(cap)

func _add_alpine_peak(pos: Vector3, radius: float, height: float) -> void:
	# Anclar picos alpinos al suelo (y = -0.9) para que NUNCA floten!
	pos = Vector3(pos.x, minf(pos.y, -0.9), pos.z)
	# v15.1.0: Picos alpinos escarpados nevados esculpidos en Blender con PBR real!
	var sc_a := Vector3(radius / 14.0, height / 35.0, radius / 14.0)
	if _spawn_blender_scenery("res://assets_pro/blender_scenery/scenery_alpine_peak.glb", pos, randf_range(0.0, TAU), sc_a, 0.0) != null:
		return
	_spawn_ph_prop("boulder_01", pos + Vector3(0.0, height * 0.14, 0.0), randf_range(0.0, TAU), Vector3(radius * 0.65, height * 0.28, radius * 0.65))
	if _alpine_rock_mat == null:
		_alpine_rock_mat = StandardMaterial3D.new()
		_alpine_rock_mat.albedo_color = Color(0.68, 0.74, 0.82)
		_alpine_rock_mat.roughness = 0.88
		if ResourceLoader.exists("res://assets_pro/biomes/alpine_color.jpg"):
			_alpine_rock_mat.albedo_texture = load("res://assets_pro/biomes/alpine_color.jpg")
			_alpine_rock_mat.uv1_scale = Vector3(2.5, 2.5, 2.5)
		if ResourceLoader.exists("res://assets_pro/biomes/alpine_normal.jpg"):
			_alpine_rock_mat.normal_enabled = true
			_alpine_rock_mat.normal_texture = load("res://assets_pro/biomes/alpine_normal.jpg")
			_alpine_rock_mat.normal_scale = 1.6
	if _alpine_snow_mat == null:
		_alpine_snow_mat = StandardMaterial3D.new()
		_alpine_snow_mat.albedo_color = Color(0.96, 0.98, 1.0)
		_alpine_snow_mat.roughness = 0.72
		if ResourceLoader.exists("res://assets_pro/biomes/snow_color.jpg"):
			_alpine_snow_mat.albedo_texture = load("res://assets_pro/biomes/snow_color.jpg")
			_alpine_snow_mat.uv1_scale = Vector3(2.0, 2.0, 2.0)
		if ResourceLoader.exists("res://assets_pro/biomes/snow_normal.jpg"):
			_alpine_snow_mat.normal_enabled = true
			_alpine_snow_mat.normal_texture = load("res://assets_pro/biomes/snow_normal.jpg")
			_alpine_snow_mat.normal_scale = 1.2
	var rock := MeshInstance3D.new()
	var rc := CylinderMesh.new()
	rc.top_radius = radius * 0.16; rc.bottom_radius = radius; rc.height = height; rc.radial_segments = 7
	rock.mesh = rc
	rock.material_override = _alpine_rock_mat
	rock.position = pos + Vector3(0.0, height * 0.46, 0.0)
	add_child(rock)
	var snow := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.4; sc.bottom_radius = radius * 0.48; sc.height = height * 0.46; sc.radial_segments = 7
	snow.mesh = sc
	snow.material_override = _alpine_snow_mat
	snow.position = pos + Vector3(0.0, height * 0.78, 0.0)
	add_child(snow)

func _add_sector_gantry(sample_i: int, title_txt: String, accent_col: Color) -> void:
	var p: Vector3 = _sample_points[sample_i % SAMPLES]
	var f: Vector3 = _sample_forwards[sample_i % SAMPLES]
	var f_flat: Vector3 = Vector3(f.x, 0.0, f.z).normalized()
	var g := Node3D.new()
	g.position = p
	add_child(g)
	g.look_at(p + f_flat, Vector3.UP)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.11, 0.12, 0.15); steel.metallic = 0.78; steel.roughness = 0.30
	var led := StandardMaterial3D.new()
	led.albedo_color = accent_col; led.emission_enabled = true; led.emission = accent_col; led.emission_energy_multiplier = 4.5
	_night_emissive_mats.append(led)
	var hw: float = ROAD_WIDTH * 0.5 + 1.5
	for sx in [-hw, hw]:
		_h_box(g, Vector3(float(sx), 3.6, 0.0), Vector3(0.45, 7.2, 0.55), steel)
	_h_box(g, Vector3(0.0, 6.9, 0.0), Vector3(hw * 2.0 + 0.8, 1.05, 0.60), steel)
	_h_box(g, Vector3(0.0, 6.32, 0.0), Vector3(hw * 2.0, 0.14, 0.64), led)
	var lbl := Label3D.new()
	lbl.text = title_txt
	lbl.position = Vector3(0.0, 6.95, 0.34)
	lbl.font_size = 54
	lbl.modulate = Color(0.97, 0.98, 1.0)
	lbl.outline_size = 8
	g.add_child(lbl)

func _add_city_neon_sign(pos: Vector3, yaw: float, txt: String, col: Color, vertical: bool) -> void:
	var sn := Node3D.new()
	sn.position = pos
	sn.rotation.y = yaw
	add_child(sn)
	var bg := StandardMaterial3D.new()
	bg.albedo_color = Color(0.05, 0.06, 0.09); bg.metallic = 0.5; bg.roughness = 0.3
	var rim := StandardMaterial3D.new()
	rim.albedo_color = col; rim.emission_enabled = true; rim.emission = col; rim.emission_energy_multiplier = 4.2
	_night_emissive_mats.append(rim)
	# Poste metálico de soporte hasta el suelo (-0.65m) para que ningún letrero flote en el aire!
	var bot_off: float = -2.75 if vertical else -0.68
	var pole_h: float = maxf(1.5, (pos.y + bot_off) + 0.65)
	_h_box(sn, Vector3(0.0, bot_off - pole_h * 0.5, -0.08), Vector3(0.26, pole_h, 0.26), bg)
	if vertical:
		_h_box(sn, Vector3(0.0, 0.0, 0.0), Vector3(1.5, 5.4, 0.24), bg)
		_h_box(sn, Vector3(0.0, 2.75, 0.02), Vector3(1.6, 0.14, 0.28), rim)
		_h_box(sn, Vector3(0.0, -2.75, 0.02), Vector3(1.6, 0.14, 0.28), rim)
		var lbl := Label3D.new()
		lbl.text = "\n".join(txt.split(""))
		lbl.position = Vector3(0.0, 0.0, 0.16)
		lbl.font_size = 52; lbl.modulate = col; lbl.outline_size = 6
		sn.add_child(lbl)
	else:
		_h_box(sn, Vector3(0.0, 0.0, 0.0), Vector3(5.6, 1.3, 0.22), bg)
		_h_box(sn, Vector3(0.0, -0.68, 0.02), Vector3(5.7, 0.14, 0.26), rim)
		var lbl := Label3D.new()
		lbl.text = txt
		lbl.position = Vector3(0.0, 0.0, 0.15)
		lbl.font_size = 56; lbl.modulate = col; lbl.outline_size = 6
		sn.add_child(lbl)

var _cached_modern_villa: PackedScene = null

func _add_neighborhood_house(pos: Vector3, yaw: float, seed_i: int) -> void:
	# v25.0.0 ULTRA: Edificios residenciales REALES modelados por artistas (city_glbs) en lugar de cajas de Python!
	if _cached_modern_villa == null and ResourceLoader.exists("res://assets_pro/city_glbs/city-block-corner-building.glb"):
		_cached_modern_villa = load("res://assets_pro/city_glbs/city-block-corner-building.glb") as PackedScene
	if _cached_modern_villa != null:
		var v_inst := _cached_modern_villa.instantiate() as Node3D
		if v_inst:
			v_inst.position = pos + Vector3(0.0, -0.35, 0.0)
			v_inst.rotation.y = yaw + (PI if (absi(seed_i) % 2 == 1) else 0.0)
			var sc: float = 0.85 + float(absi(seed_i) % 3) * 0.08
			v_inst.scale = Vector3(sc, sc, sc)
			_enable_kit_shadows(v_inst, true, 210.0 if (OS.has_feature("android") or OS.has_feature("web")) else 0.0)
			add_child(v_inst)
			return
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)

	var h_type: int = absi(seed_i) % 5
	var wall_mat: Material = _house_wall_mats[absi(seed_i) % _house_wall_mats.size()] if not _house_wall_mats.is_empty() else _house_trim_mat
	var wall_mat2: Material = _house_wall_mats[absi(seed_i + 3) % _house_wall_mats.size()] if not _house_wall_mats.is_empty() else _house_trim_mat
	var roof_mat: Material = _house_shingle_mat if (h_type == 0 or h_type == 2 or h_type == 4) else _house_roof_mat
	if not roof_mat:
		roof_mat = _house_trim_mat

	var w_main: float = 12.6 if h_type == 1 else (10.6 if h_type == 4 else 11.4)
	var d_main: float = 9.4 if h_type == 3 else 8.8
	var h_main: float = 4.1 if h_type == 1 else (7.0 if h_type == 0 or h_type == 3 else 6.2)

	# 1. Unique House Body Architecture + Solid Concrete Basement ooundation (never floats on hills!)
	_h_box(root, Vector3(0.0, -3.5, 0.0), Vector3(w_main + 0.4, 7.2, d_main + 0.4), _bk_concrete_mat if _bk_concrete_mat else _house_trim_mat)
	if h_type == 2:
		# Craftsman: Red Brick 1st floor + Wood Siding 2nd floor!
		var brick_m: Material = _house_wall_mats[3] if _house_wall_mats.size() > 3 else wall_mat
		_h_box(root, Vector3(0.0, 1.8, 0.0), Vector3(w_main, 3.6, d_main), brick_m)
		_h_box(root, Vector3(0.0, 4.9, 0.0), Vector3(w_main - 0.2, 2.6, d_main - 0.2), wall_mat)
	elif h_type == 3:
		# Modern Contemporary US Villa: Two offset interlocking volumes + dark trim!
		_h_box(root, Vector3(-1.8, 3.4, 0.0), Vector3(8.2, 6.8, d_main), wall_mat)
		_h_box(root, Vector3(3.4, 2.2, 0.8), Vector3(4.8, 4.4, d_main - 1.2), wall_mat2)
	else:
		_h_box(root, Vector3(0.0, h_main * 0.5, 0.0), Vector3(w_main, h_main, d_main), wall_mat)

	# 2. Unique Roof Style per House Type!
	if h_type == 3:
		# Modern flat cantilevered overhang roof with dark fascia
		_h_box(root, Vector3(-1.8, 6.95, 0.3), Vector3(9.4, 0.38, d_main + 1.6), _house_shingle_mat)
		_h_box(root, Vector3(3.4, 4.55, 1.0), Vector3(5.6, 0.32, d_main), _house_shingle_mat)
	else:
		var pitch: float = 34.0 if h_type == 4 else (22.0 if h_type == 1 else 27.0)
		var roof_y: float = h_main + (1.55 if h_type == 4 else 1.20)
		_h_box(root, Vector3(0.0, roof_y,  2.45), Vector3(w_main + 1.2, 0.28, 5.8), roof_mat, Vector3(pitch, 0.0, 0.0))
		_h_box(root, Vector3(0.0, roof_y, -2.45), Vector3(w_main + 1.2, 0.28, 5.8), roof_mat, Vector3(-pitch, 0.0, 0.0))
		_h_box(root, Vector3(0.0, h_main + 0.08, d_main * 0.5 + 0.15), Vector3(w_main + 1.2, 0.22, 0.22), _house_trim_mat)
		# Cape Cod & Craftsman Rooftop Dormer Windows!
		if h_type == 4 or h_type == 2:
			for dx in ([-2.6, 2.6] if h_type == 4 else [0.0]):
				_h_box(root, Vector3(float(dx), h_main + 1.35, 2.8), Vector3(2.2, 1.8, 2.2), wall_mat)
				_h_box(root, Vector3(float(dx), h_main + 1.35, 3.92), Vector3(1.4, 1.2, 0.12), _house_glass_mat)
				_h_box(root, Vector3(float(dx), h_main + 2.35, 2.8), Vector3(2.5, 0.22, 2.5), roof_mat)

	# 3. Attached Parage with Slatted Panels, Top Plass Strip & Concrete Driveway
	var g_side: float = -1.0 if h_type == 1 else 1.0
	var gx: float = g_side * (w_main * 0.30)
	var px: float = -g_side * (w_main * 0.22)
	_h_box(root, Vector3(gx, 1.50, d_main * 0.5 + 0.06), Vector3(4.0, 2.65, 0.16), _house_garage_mat)
	for g_rib in [0.75, 1.45, 2.15]:
		_h_box(root, Vector3(gx, float(g_rib), d_main * 0.5 + 0.14), Vector3(3.85, 0.06, 0.05), _house_trim_mat)
	_h_box(root, Vector3(gx, 2.52, d_main * 0.5 + 0.14), Vector3(3.55, 0.32, 0.05), _house_glass_mat)
	_h_box(root, Vector3(gx, 2.90, d_main * 0.5 + 0.12), Vector3(4.2, 0.18, 0.22), _house_trim_mat)
	_h_box(root, Vector3(gx, 0.05, d_main * 0.5 + 2.2), Vector3(4.4, 0.10, 4.4), _house_trim_mat)

	# 4. Covered American oront Porch, Steps, Railings, Columns, Wooden Door & Warm Porch Lantern
	_h_box(root, Vector3(px, 0.24, d_main * 0.5 + 0.9), Vector3(4.4, 0.48, 1.8), _house_trim_mat)
	_h_box(root, Vector3(px, 0.14, d_main * 0.5 + 2.05), Vector3(1.8, 0.26, 0.55), _house_trim_mat)
	_h_box(root, Vector3(px - 1.35, 0.88, d_main * 0.5 + 1.65), Vector3(1.4, 0.10, 0.10), _house_trim_mat)
	_h_box(root, Vector3(px + 1.35, 0.88, d_main * 0.5 + 1.65), Vector3(1.4, 0.10, 0.10), _house_trim_mat)
	_h_box(root, Vector3(px, 3.22, d_main * 0.5 + 0.9), Vector3(4.6, 0.22, 2.0), roof_mat, Vector3(10.0, 0.0, 0.0))
	_h_box(root, Vector3(px - 1.9, 1.75, d_main * 0.5 + 1.6), Vector3(0.22, 3.0, 0.22), _house_trim_mat)
	_h_box(root, Vector3(px + 1.9, 1.75, d_main * 0.5 + 1.6), Vector3(0.22, 3.0, 0.22), _house_trim_mat)
	_h_box(root, Vector3(px, 1.55, d_main * 0.5 + 0.06), Vector3(1.15, 2.35, 0.14), _house_door_mat)

	var lan_mat := StandardMaterial3D.new()
	lan_mat.albedo_color = Color(1.0, 0.84, 0.52)
	lan_mat.emission_enabled = true
	lan_mat.emission = Color(1.0, 0.78, 0.38)
	lan_mat.emission_energy_multiplier = 3.0
	_h_box(root, Vector3(px + 0.95, 2.35, d_main * 0.5 + 0.14), Vector3(0.20, 0.32, 0.18), lan_mat)

	# 5. Architectural Windows with Mullions, Sills & Colonial Shutters!
	var shut_mat := StandardMaterial3D.new()
	shut_mat.albedo_color = Color(0.10, 0.14, 0.22) if h_type % 2 == 0 else Color(0.12, 0.20, 0.14)
	shut_mat.roughness = 0.65
	if h_type == 3:
		_h_box(root, Vector3(-1.8, 5.0, d_main * 0.5 + 0.06), Vector3(6.4, 2.2, 0.14), _house_glass_mat)
		_h_box(root, Vector3(-1.8, 5.0, d_main * 0.5 + 0.13), Vector3(0.12, 2.2, 0.06), _house_trim_mat)
	else:
		_add_house_window(root, Vector3(px - 1.8, 1.85, d_main * 0.5 + 0.06), 1.4, 1.35, shut_mat)
		if h_main > 5.0:
			for wx in [-3.4, 0.0, 3.4]:
				_add_house_window(root, Vector3(float(wx), 4.95, d_main * 0.5 + 0.06), 1.65, 1.45, shut_mat)

	# 6. Classic American Suburban Yard Details: ooundation Shrubs, Picket oence, Mailbox, Hydrant & Parked Car!
	var hedge_mat := StandardMaterial3D.new()
	hedge_mat.albedo_color = Color(0.12, 0.28, 0.12)
	hedge_mat.roughness = 0.88
	_h_box(root, Vector3(px - 1.8, 0.45, d_main * 0.5 + 0.85), Vector3(2.2, 0.85, 0.95), hedge_mat)
	_h_box(root, Vector3(-3.4, h_main + 2.3, -1.6), Vector3(0.95, 2.5, 0.95), wall_mat)
	_h_box(root, Vector3(px, 0.58, d_main * 0.5 + 3.2), Vector3(5.6, 1.05, 0.22), _house_trim_mat if h_type % 2 == 0 else wall_mat)
	# US Curbside Mailbox on wooden post
	_h_box(root, Vector3(gx + g_side * 2.4, 0.55, d_main * 0.5 + 4.1), Vector3(0.12, 1.1, 0.12), _house_door_mat)
	_h_box(root, Vector3(gx + g_side * 2.4, 1.15, d_main * 0.5 + 4.1), Vector3(0.24, 0.26, 0.50), _house_garage_mat)
	# Parked Neighborhood Sedan in every 4th driveway!
	if seed_i % 4 == 1:
		var pc_colors: Array[Color] = [Color(0.16, 0.24, 0.36), Color(0.58, 0.12, 0.12), Color(0.76, 0.78, 0.80), Color(0.14, 0.15, 0.17)]
		var pc_mat := StandardMaterial3D.new()
		pc_mat.albedo_color = pc_colors[absi(seed_i) % pc_colors.size()]
		pc_mat.metallic = 0.55
		pc_mat.roughness = 0.24
		_h_box(root, Vector3(gx, 0.55, d_main * 0.5 + 2.3), Vector3(1.85, 0.65, 4.1), pc_mat)
		_h_box(root, Vector3(gx, 1.08, d_main * 0.5 + 2.1), Vector3(1.60, 0.52, 2.0), _house_glass_mat)
	# Iconic American Red oire Hydrant every 3rd house!
	if seed_i % 3 == 0:
		var hyd_mat := StandardMaterial3D.new()
		hyd_mat.albedo_color = Color(0.84, 0.12, 0.10)
		hyd_mat.roughness = 0.35
		var hyd := MeshInstance3D.new()
		var hc := CylinderMesh.new()
		hc.top_radius = 0.16; hc.bottom_radius = 0.20; hc.height = 0.85; hc.radial_segments = 8
		hc.material = hyd_mat
		hyd.mesh = hc
		hyd.position = Vector3(px - 2.6, 0.42, d_main * 0.5 + 4.1)
		hyd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(hyd)

func _add_house_window(parent: Node3D, pos: Vector3, w: float, h: float, shut_mat: Material) -> void:
	_h_box(parent, pos, Vector3(w, h, 0.14), _house_glass_mat)
	# White window sill & sash crossbars (mullions)
	_h_box(parent, pos + Vector3(0.0, -h * 0.52, 0.08), Vector3(w + 0.22, 0.12, 0.22), _house_trim_mat)
	_h_box(parent, pos + Vector3(0.0, 0.0, 0.08), Vector3(w, 0.07, 0.04), _house_trim_mat)
	_h_box(parent, pos + Vector3(0.0, 0.0, 0.08), Vector3(0.07, h, 0.04), _house_trim_mat)
	# olanking Colonial Shutters!
	_h_box(parent, pos + Vector3(-w * 0.5 - 0.24, 0.0, 0.04), Vector3(0.42, h + 0.06, 0.08), shut_mat)
	_h_box(parent, pos + Vector3( w * 0.5 + 0.24, 0.0, 0.04), Vector3(0.42, h + 0.06, 0.08), shut_mat)

func _add_us_stop_sign(pos: Vector3, road_fwd: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	root.look_at(pos - Vector3(road_fwd.x, 0.0, road_fwd.z), Vector3.UP)
	var pole_m := StandardMaterial3D.new()
	pole_m.albedo_color = Color(0.55, 0.58, 0.60); pole_m.metallic = 0.65; pole_m.roughness = 0.40
	var red_m := StandardMaterial3D.new()
	red_m.albedo_color = Color(0.84, 0.08, 0.08); red_m.roughness = 0.32
	_h_box(root, Vector3(0.0, 1.45, 0.0), Vector3(0.08, 2.9, 0.08), pole_m)
	var oct := MeshInstance3D.new()
	var oc := CylinderMesh.new()
	oc.top_radius = 0.48; oc.bottom_radius = 0.48; oc.height = 0.06; oc.radial_segments = 8
	oc.material = red_m
	oct.mesh = oc
	oct.position = Vector3(0.0, 2.85, 0.05)
	oct.rotation_degrees = Vector3(90, 22.5, 0)
	oct.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(oct)
	var lbl := Label3D.new()
	lbl.text = "STOP"
	lbl.font_size = 34
	lbl.modulate = Color(1.0, 1.0, 1.0)
	lbl.position = Vector3(0.0, 2.85, 0.10)
	root.add_child(lbl)

func _add_utility_pole(pos: Vector3, road_fwd: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = atan2(road_fwd.x, road_fwd.z)
	add_child(root)
	var wood_m := StandardMaterial3D.new()
	wood_m.albedo_color = Color(0.32, 0.24, 0.16); wood_m.roughness = 0.90
	var p := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 0.11; pc.bottom_radius = 0.17; pc.height = 9.4; pc.radial_segments = 7
	pc.material = wood_m
	p.mesh = pc
	p.position = Vector3(0.0, 4.7, 0.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(p)
	_h_box(root, Vector3(0.0, 8.6, 0.0), Vector3(2.4, 0.16, 0.16), wood_m)
	_h_box(root, Vector3(0.0, 7.8, 0.0), Vector3(1.8, 0.14, 0.14), wood_m)

var _cached_brooklyn_loft: PackedScene = null

func _add_brooklyn_brownstone(pos: Vector3, yaw: float, seed_i: int) -> void:
	# v25.0.0 ULTRA: Edificio de ladrillo REAL modelado por artistas (brick-apartment-building.glb)!
	if _cached_brooklyn_loft == null and ResourceLoader.exists("res://assets_pro/city_glbs/brick-apartment-building.glb"):
		_cached_brooklyn_loft = load("res://assets_pro/city_glbs/brick-apartment-building.glb") as PackedScene
	if _cached_brooklyn_loft != null:
		var inst := _cached_brooklyn_loft.instantiate() as Node3D
		if inst:
			inst.position = pos + Vector3(0.0, -0.35, 0.0)
			inst.rotation.y = yaw
			var sc: float = 0.90 + float(absi(seed_i) % 3) * 0.08
			inst.scale = Vector3(sc, sc, sc)
			_enable_kit_shadows(inst, true, 210.0 if (OS.has_feature("android") or OS.has_feature("web")) else 0.0)
			add_child(inst)
			return
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)

	var variant: int = absi(seed_i) % 3
	var floors: int = 3 + (absi(seed_i) % 2) # 3 or 4 stories
	var w: float = 11.8
	var d: float = 9.2
	var h: float = float(floors) * 3.35 + 1.2

	var brick_m: Material = _bk_brick_mat if variant == 0 else (_bk_brick_dark_mat if variant == 1 else (_house_wall_mats[3] if _house_wall_mats.size() > 3 else _bk_brick_mat))
	var conc_m: Material = _bk_concrete_mat if _bk_concrete_mat else _house_trim_mat
	var iron_m: Material = _bk_iron_mat if _bk_iron_mat else _house_door_mat

	# 1. Main Aged Brick Tenement Body (casts real crisp shadow onto the Brooklyn street!)
	_h_box(root, Vector3(0.0, -3.5, 0.0), Vector3(w + 0.3, 7.2, d + 0.3), conc_m)
	_h_box(root, Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d), brick_m, Vector3.ZERO, true)
	_h_box(root, Vector3(0.0, h + 0.35, 0.15), Vector3(w + 0.55, 0.72, d + 0.45), conc_m)
	_h_box(root, Vector3(0.0, h + 0.85, d * 0.5), Vector3(w + 0.25, 0.45, 0.35), brick_m)

	# 2. Pround oloor: Either Pritty Corner Bodega/Deli Storefront OR Classic Brownstone Stone Stoop!
	if variant != 2:
		var shop_names: Array[String] = ["BODEGA 24H", "BROOKLYN DELI", "BARBER SHOP", "AUTO PARTS", "LAUNDROMAT"]
		var awn_cols: Array[Color] = [Color(0.76, 0.12, 0.12), Color(0.08, 0.38, 0.20), Color(0.10, 0.26, 0.56), Color(0.82, 0.46, 0.08)]
		var awn_mat := StandardMaterial3D.new()
		awn_mat.albedo_color = awn_cols[absi(seed_i) % awn_cols.size()]
		awn_mat.roughness = 0.72

		var neon_shop := StandardMaterial3D.new()
		neon_shop.albedo_color = Color(0.12, 0.14, 0.16)
		neon_shop.metallic = 0.50; neon_shop.roughness = 0.12
		neon_shop.emission_enabled = true
		neon_shop.emission = Color(0.95, 0.76, 0.44)
		neon_shop.emission_energy_multiplier = 0.95

		# Storefront base, glowing window, roll-up metal shutter & angled canvas awning
		_h_box(root, Vector3(-1.4, 1.55, d * 0.5 + 0.06), Vector3(6.6, 2.75, 0.16), neon_shop)
		_h_box(root, Vector3(3.6, 1.45, d * 0.5 + 0.06), Vector3(2.8, 2.55, 0.16), _house_garage_mat) # Metal security gate
		_h_box(root, Vector3(-1.4, 3.15, d * 0.5 + 0.75), Vector3(7.0, 0.24, 1.55), awn_mat, Vector3(18.0, 0.0, 0.0))

		var slbl := Label3D.new()
		slbl.text = shop_names[absi(seed_i) % shop_names.size()]
		slbl.font_size = 34
		slbl.modulate = Color(1.0, 0.96, 0.86)
		slbl.outline_size = 6
		slbl.position = Vector3(-1.4, 3.22, d * 0.5 + 1.58)
		root.add_child(slbl)
	else:
		# Classic Brooklyn Brownstone Raised Stone Stoop Steps + Black Iron Handrails!
		for st_i in range(4):
			var sy: float = 0.25 + float(st_i) * 0.35
			var sz: float = d * 0.5 + 2.2 - float(st_i) * 0.45
			_h_box(root, Vector3(-2.2, sy * 0.5, sz), Vector3(2.8, sy, 0.55), conc_m)
		_h_box(root, Vector3(-3.55, 1.35, d * 0.5 + 1.2), Vector3(0.10, 1.15, 2.4), iron_m)
		_h_box(root, Vector3(-0.85, 1.35, d * 0.5 + 1.2), Vector3(0.10, 1.15, 2.4), iron_m)
		_h_box(root, Vector3(-2.2, 2.45, d * 0.5 + 0.06), Vector3(1.4, 2.35, 0.16), _house_door_mat)

	# 3. Upper-oloor Pritty Apartment Windows (clean 1-box + lintel per window -> 2x fewer draw calls!)
	for fl in range(1, floors):
		var wy: float = 1.65 + float(fl) * 3.35
		for wx in [-3.4, 0.0, 3.4]:
			_h_box(root, Vector3(float(wx), wy, d * 0.5 + 0.06), Vector3(1.45, 1.85, 0.14), _house_glass_mat)
			_h_box(root, Vector3(float(wx), wy + 1.02, d * 0.5 + 0.12), Vector3(1.72, 0.20, 0.22), conc_m)

	# 4. Iconic NYC Black Iron oire Escapes (Balconies + Railings + Diagonal Ladders!)
	var fe_x: float = 1.3 if seed_i % 2 == 0 else -1.3
	for fl in range(1, floors):
		var fy: float = 0.72 + float(fl) * 3.35
		# Balcony grating platform + outer iron safety rail
		_h_box(root, Vector3(fe_x, fy, d * 0.5 + 0.62), Vector3(4.2, 0.10, 1.15), iron_m)
		_h_box(root, Vector3(fe_x, fy + 0.92, d * 0.5 + 1.18), Vector3(4.2, 0.07, 0.07), iron_m)
		_h_box(root, Vector3(fe_x - 2.05, fy + 0.46, d * 0.5 + 1.18), Vector3(0.07, 0.92, 0.07), iron_m)
		_h_box(root, Vector3(fe_x + 2.05, fy + 0.46, d * 0.5 + 1.18), Vector3(0.07, 0.92, 0.07), iron_m)
		_h_box(root, Vector3(fe_x, fy + 0.46, d * 0.5 + 1.18), Vector3(0.07, 0.92, 0.07), iron_m)
		# Diagonal iron fire-escape ladder connecting floors!
		if fl < floors - 1:
			_h_box(root, Vector3(fe_x, fy + 1.75, d * 0.5 + 0.75), Vector3(0.14, 3.7, 0.10), iron_m, Vector3(0.0, 0.0, 26.0))

	# 5. Rooftop NYC Wooden Water Tower on select buildings
	if seed_i % 3 == 0:
		var wt := MeshInstance3D.new()
		var wtc := CylinderMesh.new()
		wtc.top_radius = 1.35; wtc.bottom_radius = 1.40; wtc.height = 2.8; wtc.radial_segments = 10
		wtc.material = _house_door_mat
		wt.mesh = wtc
		wt.position = Vector3(2.8, h + 2.6, -1.6)
		wt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(wt)

func _add_street_dumpster(pos: Vector3, yaw: float) -> void:
	# Lightweight procedural curbside dumpster & trash bags (batches cleanly into 2 draw calls!)
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_color = Color(0.10, 0.28, 0.16)
	d_mat.metallic = 0.45; d_mat.roughness = 0.62
	var lid_mat := StandardMaterial3D.new()
	lid_mat.albedo_color = Color(0.06, 0.06, 0.07); lid_mat.roughness = 0.75
	_h_box(root, Vector3(0.0, 0.72, 0.0), Vector3(2.1, 1.35, 1.25), d_mat)
	_h_box(root, Vector3(0.0, 1.44, 0.0), Vector3(2.18, 0.12, 1.32), lid_mat)
	# Black curbside trash bags beside dumpster
	_h_box(root, Vector3(1.45, 0.28, 0.15), Vector3(0.55, 0.55, 0.55), lid_mat)
	_h_box(root, Vector3(1.85, 0.22, -0.22), Vector3(0.48, 0.44, 0.48), lid_mat)

func _add_bus_shelter(pos: Vector3, yaw: float) -> void:
	# v23.0.0 ULTRA: Parada de autobús acristalada con mupi luminoso en Blender 5.3 + Cycles AO (1 objeto = 60 FPS!)
	if _cached_bus_shelter == null and ResourceLoader.exists("res://assets_pro/blender_kit/kit_bus_shelter_aaa.glb"):
		_cached_bus_shelter = load("res://assets_pro/blender_kit/kit_bus_shelter_aaa.glb") as PackedScene
	if _cached_bus_shelter != null:
		var bs_inst := _cached_bus_shelter.instantiate() as Node3D
		if bs_inst:
			bs_inst.position = pos
			bs_inst.rotation.y = yaw
			var st: Array[Node] = [bs_inst]
			while not st.is_empty():
				var c: Node = st.pop_back()
				if c is MeshInstance3D:
					var mi := c as MeshInstance3D
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.visibility_range_end = 175.0 if (OS.has_feature("android") or OS.has_feature("web")) else 270.0
				for ch in c.get_children():
					st.append(ch)
			add_child(bs_inst)
			return
	# Fallback procedural
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var steel_m: Material = _bk_iron_mat if _bk_iron_mat else _house_door_mat
	var glass_m := StandardMaterial3D.new()
	glass_m.albedo_color = Color(0.16, 0.24, 0.30, 0.42)
	glass_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_m.roughness = 0.08
	var ad_m := StandardMaterial3D.new()
	ad_m.albedo_color = Color(0.95, 0.86, 0.72)
	ad_m.emission_enabled = true
	ad_m.emission = Color(0.92, 0.78, 0.54)
	ad_m.emission_energy_multiplier = 1.6

	_h_box(root, Vector3(0.0, 2.55, 0.0), Vector3(3.8, 0.14, 1.55), steel_m)
	_h_box(root, Vector3(0.0, 1.25, -0.68), Vector3(3.6, 2.4, 0.08), glass_m)
	_h_box(root, Vector3(-1.82, 1.28, 0.0), Vector3(0.10, 2.55, 0.10), steel_m)
	_h_box(root, Vector3( 1.82, 1.28, 0.0), Vector3(0.18, 2.50, 1.35), steel_m)
	_h_box(root, Vector3( 1.92, 1.32, 0.0), Vector3(0.04, 1.85, 1.10), ad_m) # Lit transit ad lightbox!
	_h_box(root, Vector3(-0.2, 0.48, -0.25), Vector3(2.2, 0.10, 0.45), steel_m) # Bench seat

func _h_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 0.0
	parent.add_child(mi)

func _add_braking_board(pos: Vector3, fwd: Vector3, label_txt: String, board_mat: Material) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	root.look_at(pos - Vector3(fwd.x, 0.0, fwd.z), Vector3.UP)

	var use_mat: Material = board_mat
	var txt_col := Color(0.10, 0.10, 0.12)
	if track_id in [1, 14]:
		use_mat = _sig_mat(Color(0.06, 0.08, 0.14), 0.3, 0.6, Color(0.08, 0.88, 1.0), 0.9)
		txt_col = Color(0.16, 0.96, 1.0)
	elif track_id in [7, 15, 25]:
		use_mat = _sig_mat(Color(0.36, 0.22, 0.12), 0.88, 0.0)
		txt_col = Color(0.98, 0.92, 0.72)
	elif track_id == 26:
		use_mat = _sig_mat(Color(0.42, 0.46, 0.36), 0.92, 0.0)
		txt_col = Color(1.0, 0.62, 0.14)
	elif track_id == 5:
		use_mat = _sig_mat(Color(0.12, 0.08, 0.08), 0.7, 0.2)
		txt_col = Color(1.0, 0.38, 0.08)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 1.1, 0.14)
	bm.material = use_mat
	mi.mesh = bm
	root.add_child(mi)

	var lbl := Label3D.new()
	lbl.text = label_txt
	lbl.font_size = 56
	lbl.modulate = txt_col
	lbl.position = Vector3(0.0, 0.0, 0.09)
	root.add_child(lbl)

func _add_tire_stack(pos: Vector3, mat: Material) -> void:
	# v18.0.0: Barrera de neumáticos FIA 3D esculpida en Blender 5.3 (toros con banda FIA roja/blanca y Cycles AO)
	if _cached_tire_barrier == null and ResourceLoader.exists("res://assets_pro/blender_kit/kit_tire_barrier.glb"):
		_cached_tire_barrier = load("res://assets_pro/blender_kit/kit_tire_barrier.glb") as PackedScene
	if _cached_tire_barrier != null:
		var inst := _cached_tire_barrier.instantiate() as Node3D
		if inst:
			inst.position = pos
			var st: Array[Node] = [inst]
			while not st.is_empty():
				var c: Node = st.pop_back()
				if c is MeshInstance3D:
					var mi := c as MeshInstance3D
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.visibility_range_end = 185.0
				for ch in c.get_children():
					st.append(ch)
			add_child(inst)
			return
	for row in range(2):
		var tire := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = 0.44
		tc.bottom_radius = 0.44
		tc.height = 0.38
		tc.radial_segments = 14
		tc.material = mat
		tire.mesh = tc
		tire.position = pos + Vector3(0.0, 0.22 + float(row) * 0.40, 0.0)
		add_child(tire)

var _nfs_chevron_mat: StandardMaterial3D = null
var _highway_steel_mat: StandardMaterial3D = null
var _highway_green_mat: StandardMaterial3D = null
var _highway_beacon_mat: StandardMaterial3D = null

func _get_nfs_chevron_material() -> StandardMaterial3D:
	if _nfs_chevron_mat != null:
		return _nfs_chevron_mat
	var img := Image.create(128, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.07, 0.075, 0.085, 1.0))
	for y in range(64):
		var dy: float = absf(float(y) - 32.0)
		for x in range(128):
			var u: float = fposmod(float(x) - dy * 1.05, 42.0)
			if y < 4 or y > 59:
				img.set_pixel(x, y, Color(0.18, 0.19, 0.21, 1.0))
			elif u > 12.0 and u < 26.0:
				img.set_pixel(x, y, Color(0.98, 0.72, 0.10, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_nfs_chevron_mat = StandardMaterial3D.new()
	_nfs_chevron_mat.albedo_texture = tex
	_nfs_chevron_mat.emission_enabled = true
	_nfs_chevron_mat.emission_texture = tex
	_nfs_chevron_mat.emission_energy_multiplier = 1.65
	_nfs_chevron_mat.roughness = 0.28
	return _nfs_chevron_mat

func _add_sponsor_arch(pos: Vector3, fwd: Vector3, _accent_mat: Material, _frame_mat: Material) -> void:
	# Authentic US Interstate / Need for Speed Galvanized Steel Overhead Highway Gantry!
	if _highway_steel_mat == null:
		_highway_steel_mat = StandardMaterial3D.new()
		_highway_steel_mat.albedo_color = Color(0.26, 0.28, 0.31)
		_highway_steel_mat.metallic = 0.74
		_highway_steel_mat.roughness = 0.36
	if _highway_green_mat == null:
		_highway_green_mat = StandardMaterial3D.new()
		_highway_green_mat.albedo_color = Color(0.03, 0.26, 0.14)
		_highway_green_mat.roughness = 0.32
		_highway_green_mat.metallic = 0.12
	if _highway_beacon_mat == null:
		_highway_beacon_mat = StandardMaterial3D.new()
		_highway_beacon_mat.albedo_color = Color(1.0, 0.68, 0.14)
		_highway_beacon_mat.emission_enabled = true
		_highway_beacon_mat.emission = Color(1.0, 0.64, 0.12)
		_highway_beacon_mat.emission_energy_multiplier = 3.2
		_night_emissive_mats.append(_highway_beacon_mat)

	var arch := Node3D.new()
	arch.position = pos
	arch.rotation.y = atan2(fwd.x, fwd.z)
	add_child(arch)

	var half_span: float = ROAD_WIDTH * 0.5 + 2.2
	for s in [-1.0, 1.0]:
		_h_box(arch, Vector3(float(s) * half_span, 4.1, 0.0), Vector3(0.42, 8.2, 0.42), _highway_steel_mat)
		_h_box(arch, Vector3(float(s) * half_span, 8.25, 0.0), Vector3(0.28, 0.28, 0.28), _highway_beacon_mat)

	# Twin galvanized steel truss beams
	_h_box(arch, Vector3(0.0, 7.65, 0.0), Vector3(half_span * 2.0 + 0.6, 0.26, 0.34), _highway_steel_mat)
	_h_box(arch, Vector3(0.0, 8.45, 0.0), Vector3(half_span * 2.0 + 0.6, 0.26, 0.34), _highway_steel_mat)

	# Authentic US Interstate green highway signboards mounted on the steel gantry
	for sx in [-half_span * 0.42, half_span * 0.42]:
		_h_box(arch, Vector3(float(sx), 8.05, 0.24), Vector3(5.4, 1.75, 0.12), _highway_green_mat)
		_h_box(arch, Vector3(float(sx), 8.05, -0.24), Vector3(5.4, 1.75, 0.12), _highway_green_mat)

func _ensure_botanical_foliage_mats() -> void:
	if _palm_frond_mat == null:
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in range(128):
			var v: float = float(y) / 127.0 # 0 = base stem, 1 = tip
			var spine_w: float = lerpf(4.0, 1.5, v)
			var half_span: float = sin(v * PI) * 56.0
			for x in range(128):
				var dx: float = absf(float(x) - 64.0)
				if dx <= spine_w:
					img.set_pixel(x, y, Color(0.24, 0.34, 0.14, 1.0))
				elif dx <= half_span:
					# Individual serrated feathery palm leaflets sweeping outward!
					var leaflet_wave: float = sin((float(y) - dx * 0.55) * 0.85)
					if leaflet_wave > -0.22:
						var shade: float = lerpf(0.75, 1.15, clampf(dx / maxf(half_span, 1.0), 0.0, 1.0))
						img.set_pixel(x, y, Color(0.14 * shade, 0.36 * shade, 0.11 * shade, 1.0))
		var tex := ImageTexture.create_from_image(img)
		_palm_frond_mat = StandardMaterial3D.new()
		_palm_frond_mat.albedo_texture = tex
		_palm_frond_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_palm_frond_mat.alpha_scissor_threshold = 0.45
		_palm_frond_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_palm_frond_mat.roughness = 0.62
		_palm_frond_mat.backlight_enabled = true
		_palm_frond_mat.backlight = Color(0.28, 0.44, 0.14)

	if _oak_canopy_mat == null:
		var img2 := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		img2.fill(Color(0, 0, 0, 0))
		# Paint 95 natural layered oak/maple foliage leaves with deep shadow interior & DSLR olive-green tones!
		var rng := RandomNumberGenerator.new()
		rng.seed = 202607
		for _li in range(95):
			var lx: float = 64.0 + rng.randf_range(-44.0, 44.0)
			var ly: float = 64.0 + rng.randf_range(-44.0, 44.0)
			var dist_c: float = Vector2(lx - 64.0, ly - 64.0).length()
			if dist_c > 48.0:
				continue
			var r_leaf: float = rng.randf_range(5.5, 12.5)
			var depth_ao: float = lerpf(0.62, 1.12, clampf(dist_c / 48.0, 0.0, 1.0))
			var tone: float = rng.randf_range(0.72, 1.18) * depth_ao
			var col := Color(0.11 * tone, 0.24 * tone, 0.09 * tone, 1.0)
			var x0: int = maxi(0, int(lx - r_leaf))
			var x1: int = mini(127, int(lx + r_leaf))
			var y0: int = maxi(0, int(ly - r_leaf))
			var y1: int = mini(127, int(ly + r_leaf))
			for py in range(y0, y1 + 1):
				for px in range(x0, x1 + 1):
					var dx_l: float = (float(px) - lx) * 1.15
					var dy_l: float = (float(py) - ly) * 0.85
					if (dx_l * dx_l + dy_l * dy_l) <= r_leaf * r_leaf:
						img2.set_pixel(px, py, col)
		var tex2 := ImageTexture.create_from_image(img2)
		_oak_canopy_mat = StandardMaterial3D.new()
		_oak_canopy_mat.albedo_texture = tex2
		_oak_canopy_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_oak_canopy_mat.alpha_scissor_threshold = 0.45
		_oak_canopy_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_oak_canopy_mat.roughness = 0.74
		_oak_canopy_mat.backlight_enabled = true
		_oak_canopy_mat.backlight = Color(0.24, 0.38, 0.12)

func _add_palm_tree(pos: Vector3, trunk_mat: Material, _leaf_mat: Material) -> void:
	# v15.1.0: Palmera emplumada fotorrealista de Blender (corteza anillada + 16 hojas alfa, 60 FPS!)
	var sc_p: float = randf_range(0.85, 1.22)
	if _spawn_blender_scenery("res://assets_pro/blender_kit/kit_palm_tree.glb", pos, randf_range(0.0, TAU), Vector3(sc_p, sc_p, sc_p), 240.0) != null:
		return
	# PC Forward+ UE5 Showcase: Real 3D Photogrammetry Coastal Tree (island_tree_01) with 175m LOD culling!
	var s_ph: float = randf_range(1.45, 2.05)
	if _spawn_ph_prop("island_tree_01", pos, randf_range(0.0, TAU), Vector3(s_ph, s_ph, s_ph), 175.0) != null:
		return
	_ensure_botanical_foliage_mats()
	# Realistic curved 2-segment coastal palm trunk + 8 feathery botanical alpha-cutout fronds!
	var h: float = randf_range(9.5, 14.2)
	var lean_ang: float = randf_range(0.0, TAU)
	var lean_v := Vector3(cos(lean_ang) * 0.75, 0.0, sin(lean_ang) * 0.75)

	var t1 := MeshInstance3D.new()
	var c1 := CylinderMesh.new()
	c1.top_radius = 0.22; c1.bottom_radius = 0.34; c1.height = h * 0.55; c1.radial_segments = 7; c1.material = trunk_mat
	t1.mesh = c1
	t1.position = pos + Vector3(0.0, h * 0.27, 0.0) + lean_v * 0.25
	t1.rotation = Vector3(lean_v.z * 0.08, 0.0, -lean_v.x * 0.08)
	t1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(t1)

	var t2 := MeshInstance3D.new()
	var c2 := CylinderMesh.new()
	c2.top_radius = 0.14; c2.bottom_radius = 0.22; c2.height = h * 0.50; c2.radial_segments = 7; c2.material = trunk_mat
	t2.mesh = c2
	t2.position = pos + Vector3(0.0, h * 0.76, 0.0) + lean_v * 0.75
	t2.rotation = Vector3(lean_v.z * 0.14, 0.0, -lean_v.x * 0.14)
	t2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(t2)

	var top_pos: Vector3 = pos + Vector3(0.0, h, 0.0) + lean_v
	for fi in range(8):
		var ang: float = (float(fi) / 8.0) * TAU + randf_range(-0.12, 0.12)
		var droop: float = -0.32 if fi % 2 == 0 else -0.58
		var f_card := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.35, 4.4)
		qm.material = _palm_frond_mat
		f_card.mesh = qm
		f_card.position = top_pos + Vector3(cos(ang) * 1.85, -0.35 if fi % 2 == 0 else -0.75, sin(ang) * 1.85)
		f_card.rotation = Vector3(PI * 0.5 + droop, -ang + PI * 0.5, 0.0)
		f_card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(f_card)

func _add_cypress_tree(pos: Vector3, trunk_mat: Material, _leaf_mat: Material) -> void:
	# v15.1.0: Pino emplumado o árbol frondoso real de Blender (cero conos ni esferas!)
	var use_fir_b: bool = track_id in [4, 8, 9, 15, 19, 23]
	var c_glb: String = "res://assets_pro/blender_scenery/scenery_pine_tree.glb" if use_fir_b else "res://assets_pro/blender_scenery/scenery_tropical_tree.glb"
	var sc_c: float = randf_range(0.88, 1.25)
	if _spawn_blender_scenery(c_glb, pos, randf_range(0.0, TAU), Vector3(sc_c, sc_c, sc_c), 230.0) != null:
		return
	# PC Forward+ UE5 Showcase: Real 3D Photogrammetry Pine (fir_tree_01) or Broad Urban Tree (jacaranda_tree) with 175m LOD culling!
	var use_fir: bool = track_id in [4, 8, 9, 15, 19, 23]
	var tree_id: String = "fir_tree_01" if use_fir else "jacaranda_tree"
	var s_ph: float = randf_range(1.35, 1.85) if use_fir else randf_range(1.25, 1.75)
	if _spawn_ph_prop(tree_id, pos, randf_range(0.0, TAU), Vector3(s_ph, s_ph, s_ph), 175.0) != null:
		return
	_ensure_botanical_foliage_mats()
	# Realistic Urban Oak / Maple Street Tree: PBR bark trunk + 6 crossed organic alpha-leaf canopies!
	var h: float = randf_range(7.8, 12.0)
	var trunk := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.18; tc.bottom_radius = 0.34; tc.height = h * 0.55; tc.radial_segments = 7; tc.material = trunk_mat
	trunk.mesh = tc
	trunk.position = pos + Vector3(0.0, h * 0.27, 0.0)
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trunk)

	var c_base: Vector3 = pos + Vector3(0.0, h * 0.66, 0.0)
	var c_sz: float = randf_range(4.8, 6.8)
	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.6, 0.0), Vector3(0.9, 0.1, 0.6), Vector3(-0.9, 0.1, -0.5),
		Vector3(0.5, -0.3, -0.9), Vector3(-0.6, -0.2, 0.9), Vector3(0.0, 1.3, 0.0)
	]
	for ci in range(offsets.size()):
		var card := MeshInstance3D.new()
		var qm := QuadMesh.new()
		var s: float = c_sz * (0.95 if ci == 0 else 0.78)
		qm.size = Vector2(s, s)
		qm.material = _oak_canopy_mat
		card.mesh = qm
		card.position = c_base + offsets[ci]
		card.rotation = Vector3(randf_range(-0.35, 0.35), (float(ci) / 6.0) * PI + randf_range(-0.2, 0.2), randf_range(-0.25, 0.25))
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(card)

# ============================================================
# LIVINP WORLD: BROADCAST HELICOPTER & COASTAL YACHTS
# ============================================================
func _build_living_world() -> void:
	# 1. Orbiting Motorsport Broadcast Helicopter
	_heli_root = Node3D.new()
	_heli_root.name = "BroadcastHelicopter"
	add_child(_heli_root)

	var h_white := StandardMaterial3D.new()
	h_white.albedo_color = Color(0.95, 0.96, 0.97)
	h_white.roughness = 0.25

	var h_red := StandardMaterial3D.new()
	h_red.albedo_color = Color(0.88, 0.12, 0.10)
	h_red.roughness = 0.30

	var h_dark := StandardMaterial3D.new()
	h_dark.albedo_color = Color(0.10, 0.12, 0.16)
	h_dark.roughness = 0.20

	var body := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(2.2, 1.9, 5.2)
	bbm.material = h_white
	body.mesh = bbm
	_heli_root.add_child(body)

	var tail := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(0.5, 0.65, 5.5)
	tbm.material = h_red
	tail.mesh = tbm
	tail.position = Vector3(0, 0.25, 4.8)
	_heli_root.add_child(tail)

	_heli_rotor = Node3D.new()
	_heli_rotor.position = Vector3(0, 1.35, 0)
	_heli_root.add_child(_heli_rotor)
	for ri in range(2):
		var blade := MeshInstance3D.new()
		var blm := BoxMesh.new()
		blm.size = Vector3(9.6, 0.08, 0.35) if ri == 0 else Vector3(0.35, 0.08, 9.6)
		blm.material = h_dark
		blade.mesh = blm
		_heli_rotor.add_child(blade)

	# Police Helicopter White Searchlight Beam (skipped on WebGL2 to prevent dynamic SpotLight3D shader stalls!)
	if not OS.has_feature("web"):
		_heli_spotlight = SpotLight3D.new()
		_heli_spotlight.position = Vector3(0.0, -1.1, -1.8)
		_heli_spotlight.light_color = Color(0.95, 0.98, 1.0)
		_heli_spotlight.light_energy = 18.0
		_heli_spotlight.spot_range = 65.0
		_heli_spotlight.spot_angle = 26.0
		_heli_spotlight.shadow_enabled = false
		_heli_spotlight.visible = false
		_heli_root.add_child(_heli_spotlight)

	# 2. 3 Luxury Mediterranean Yachts ONLY on ocean coastal tracks (0, 2, 12, 17, 21) — ZERO boats in deserts/volcanoes/snow!
	if not (track_id in [0, 2, 12, 17, 21]):
		return
	var yacht_specs: Array = [
		[-485.0, -200.0, 5.5, 0.0],
		[-560.0,  110.0, 4.2, 2.1],
		[-640.0,  -40.0, 6.4, 4.2],
	]
	for ys in yacht_specs:
		var yroot := Node3D.new()
		yroot.position = Vector3(float(ys[0]), -0.35, float(ys[1]))
		add_child(yroot)

		var hull := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(5.2, 2.2, 18.0)
		hm.material = h_white
		hull.mesh = hm
		hull.position = Vector3(0, 1.0, 0)
		yroot.add_child(hull)

		var cabin := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(3.8, 2.0, 9.5)
		cm.material = h_dark
		cabin.mesh = cm
		cabin.position = Vector3(0, 2.8, 1.0)
		yroot.add_child(cabin)

		var deck := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(4.0, 0.45, 9.8)
		dm.material = h_white
		deck.mesh = dm
		deck.position = Vector3(0, 3.9, 1.0)
		yroot.add_child(deck)

		_yachts.append({
			"node": yroot,
			"base_z": float(ys[1]),
			"speed": float(ys[2]),
			"phase": float(ys[3]),
		})

# ============================================================
# ARCHITECTURAL COASTAL SKYLINE & SCULPTED MOUNTAIN RANPE
# ============================================================
func _build_coastal_skyline_and_mountains() -> void:
	# 3 realistic Apex Velocity downtown architectural palettes (Dark Steel-Plass, Warm Brick, Slate Concrete)
	var bldg_mats: Array[ShaderMaterial] = []
	var palettes: Array = [
		[Color(0.10, 0.13, 0.18), Color(0.06, 0.11, 0.19)],
		[Color(0.18, 0.11, 0.10), Color(0.08, 0.12, 0.18)],
		[Color(0.13, 0.15, 0.19), Color(0.07, 0.13, 0.21)],
	]
	for pal in palettes:
		var bm := ShaderMaterial.new()
		bm.shader = BuildingShader
		bm.set_shader_parameter("wall_tint", pal[0])
		bm.set_shader_parameter("glass_tint", pal[1])
		bm.set_shader_parameter("floor_height", randf_range(3.4, 4.2))
		bm.set_shader_parameter("bay_width", randf_range(2.6, 3.4))
		bm.set_shader_parameter("lit_ratio", 0.36)
		bldg_mats.append(bm)

	var roof_mech_mat := StandardMaterial3D.new()
	roof_mech_mat.albedo_color = Color(0.65, 0.67, 0.68)
	roof_mech_mat.roughness = 0.78

	# Cordillera de horizonte adaptada al bioma de cada pista (Desierto Rojo / Nieve Alpina / Costa)!
	var mtn_mat := StandardMaterial3D.new()
	mtn_mat.roughness = 0.92
	mtn_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if track_id == 3 or track_id == 6:
		mtn_mat.albedo_color = Color(0.96, 0.72, 0.42) if track_id == 6 else Color(0.88, 0.54, 0.34)
		if ResourceLoader.exists("res://assets_pro/biomes/canyon_color.jpg"):
			mtn_mat.albedo_texture = load("res://assets_pro/biomes/canyon_color.jpg")
			mtn_mat.uv1_scale = Vector3(12.0, 4.0, 12.0)
	elif track_id == 5:
		mtn_mat.albedo_color = Color(0.18, 0.12, 0.12)
		mtn_mat.emission_enabled = true
		mtn_mat.emission = Color(0.65, 0.14, 0.03)
		mtn_mat.emission_energy_multiplier = 0.42
	elif track_id == 4 or track_id == 9:
		mtn_mat.albedo_color = Color(0.84, 0.94, 1.0) if track_id == 9 else Color(0.92, 0.96, 1.0)
		if ResourceLoader.exists("res://assets_pro/biomes/snow_color.jpg"):
			mtn_mat.albedo_texture = load("res://assets_pro/biomes/snow_color.jpg")
			mtn_mat.uv1_scale = Vector3(12.0, 4.0, 12.0)
	elif track_id == 7:
		mtn_mat.albedo_color = Color(0.14, 0.34, 0.18)
	else:
		mtn_mat.albedo_color = Color(0.38, 0.42, 0.48)
		if ResourceLoader.exists("res://assets_pro/biomes/alpine_color.jpg"):
			mtn_mat.albedo_texture = load("res://assets_pro/biomes/alpine_color.jpg")
			mtn_mat.uv1_scale = Vector3(12.0, 4.0, 12.0)

	# v7.3.2: Dividir MountainHorizonRidge en 12 arcos locales de 30 grados (cero frustum culling de anillo gigante!)
	var mtn_root := Node3D.new()
	mtn_root.name = "MountainHorizonRidge"
	add_child(mtn_root)
	var segs: int = 144
	var chunks_mtn: int = 12
	var segs_per_chunk: int = segs / chunks_mtn
	var inner_r: float = 395.0
	var mid_r: float = 520.0
	var outer_r: float = 690.0
	for mc in range(chunks_mtn):
		var mid_a: float = ((float(mc) + 0.5) / float(chunks_mtn)) * TAU
		var chunk_c := Vector3(110.0 + cos(mid_a) * mid_r, 0.0, sin(mid_a) * mid_r)
		var st_mtn := SurfaceTool.new()
		st_mtn.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_mtn.set_smooth_group(0)
		for local_s in range(segs_per_chunk):
			var si: int = mc * segs_per_chunk + local_s
			var a0: float = (float(si) / float(segs)) * TAU
			var a1: float = (float(si + 1) / float(segs)) * TAU
			var west0: float = clampf((cos(a0) + 0.38) * 0.92, 0.0, 1.0)
			var west1: float = clampf((cos(a1) + 0.38) * 0.92, 0.0, 1.0)
			var m0: float = (26.0 + sin(a0 * 7.0) * 14.0 + cos(a0 * 15.0) * 8.0) * west0
			var m1: float = (26.0 + sin(a1 * 7.0) * 14.0 + cos(a1 * 15.0) * 8.0) * west1
			var h0: float = (62.0 + sin(a0 * 5.0) * 28.0 + cos(a0 * 11.0 + 1.2) * 18.0 + sin(a0 * 23.0) * 9.0) * west0
			var h1: float = (62.0 + sin(a1 * 5.0) * 28.0 + cos(a1 * 11.0 + 1.2) * 18.0 + sin(a1 * 23.0) * 9.0) * west1

			var b0 := Vector3(110.0 + cos(a0) * inner_r, -4.0, sin(a0) * inner_r) - chunk_c
			var b1 := Vector3(110.0 + cos(a1) * inner_r, -4.0, sin(a1) * inner_r) - chunk_c
			var p0 := Vector3(110.0 + cos(a0) * mid_r, m0, sin(a0) * mid_r) - chunk_c
			var p1 := Vector3(110.0 + cos(a1) * mid_r, m1, sin(a1) * mid_r) - chunk_c
			var t0 := Vector3(110.0 + cos(a0) * outer_r, h0, sin(a0) * outer_r) - chunk_c
			var t1 := Vector3(110.0 + cos(a1) * outer_r, h1, sin(a1) * outer_r) - chunk_c

			st_mtn.add_vertex(b0); st_mtn.add_vertex(p0); st_mtn.add_vertex(p1)
			st_mtn.add_vertex(b0); st_mtn.add_vertex(p1); st_mtn.add_vertex(b1)
			st_mtn.add_vertex(p0); st_mtn.add_vertex(t0); st_mtn.add_vertex(t1)
			st_mtn.add_vertex(p0); st_mtn.add_vertex(t1); st_mtn.add_vertex(p1)
		st_mtn.generate_normals()
		var mtn_mi := MeshInstance3D.new()
		mtn_mi.name = "MountainArc_%d" % mc
		mtn_mi.mesh = st_mtn.commit()
		mtn_mi.position = chunk_c
		mtn_mi.material_override = mtn_mat
		mtn_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mtn_root.add_child(mtn_mi)

	# CERO rascacielos en el horizonte salvo ciudades (0, 1, 2, 12, 14)!
	if not (track_id in [0, 1, 2, 12, 14]):
		return

	# Distant Manhattan / Brooklyn Metropolitan Skyline Ring (16 lean towers on WebGL2 -> -48 draw calls!)
	var sky_n: int = 16 if (OS.has_feature("web") or OS.has_feature("android")) else 32
	for i in range(sky_n):
		var ang: float = (float(i) / float(sky_n)) * TAU + randf_range(-0.05, 0.05)
		var dist: float = randf_range(235.0, 355.0)
		var bx: float = 95.0 + cos(ang) * dist
		var bz: float = sin(ang) * dist
		var bpos := Vector3(bx, 0.0, bz)
		var closest_d: float = curve.get_closest_offset(bpos)
		if curve.sample_baked(closest_d).distance_to(bpos) < ROAD_WIDTH * 2.2:
			continue
		if _is_near_shortcut(bpos, 26.0) or _has_structure_overlap(bpos, 18.0):
			continue
		_register_structure(bpos, 18.0)

		var bw: float = randf_range(16.0, 30.0)
		var bd: float = randf_range(16.0, 30.0)
		var bh: float = randf_range(32.0, 112.0)

		var tower := MeshInstance3D.new()
		var bxm := BoxMesh.new()
		bxm.size = Vector3(bw, bh, bd)
		tower.mesh = bxm
		tower.material_override = _get_next_building_mat(Color(0.12, 0.14, 0.18), Color(0.08, 0.14, 0.22))
		tower.position = Vector3(bx, bh * 0.5 - 1.0, bz)
		tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tower)

		if not OS.has_feature("web"):
			var pent := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(bw * 0.55, randf_range(3.5, 7.0), bd * 0.55)
			pm.material = roof_mech_mat
			pent.mesh = pm
			pent.position = Vector3(bx, bh + 1.0, bz)
			pent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(pent)

func get_upcoming_turn_info(dist: float, lookahead: float = 65.0) -> Dictionary:
	# Computes real upcoming road curvature 65m ahead along the 3D spline for PP Pro Corner Advisories!
	var f0: Vector3 = get_flat_forward_at(dist)
	var f1: Vector3 = get_flat_forward_at(dist + lookahead * 0.55)
	var f2: Vector3 = get_flat_forward_at(dist + lookahead)
	var cross_y: float = f0.cross(f2).y
	var angle_rad: float = acos(clampf(f0.dot(f2), -1.0, 1.0))
	var mid_ang: float = acos(clampf(f0.dot(f1), -1.0, 1.0))
	var total_deg: float = rad_to_deg(maxf(angle_rad, mid_ang * 1.15))
	if total_deg < 24.0:
		return {"severity": 0, "dir": 0, "label": ""}
	var is_left: bool = cross_y > 0.0
	var dir_txt: String = "IZQUIERDA" if is_left else "DERECHA"
	var arrow: String = "<<<" if is_left else ">>>"
	if total_deg >= 62.0:
		return {"severity": 3, "dir": 1 if is_left else -1, "label": "%s  HORQUILLA %s  ·  FRENA  %s" % [arrow, dir_txt, arrow]}
	elif total_deg >= 40.0:
		return {"severity": 2, "dir": 1 if is_left else -1, "label": "%s  CURVA CERRADA %s  ·  REDUCE  %s" % [arrow, dir_txt, arrow]}
	return {"severity": 1, "dir": 1 if is_left else -1, "label": "%s  CURVA %s  %s" % [arrow, dir_txt, arrow]}

func _batch_static_meshes() -> void:
	# Build set of animated/dynamic subtrees to exclude from static batching
	var skip_nodes: Dictionary = {}
	if _heli_root:
		skip_nodes[_heli_root.get_instance_id()] = true
	if _racing_line_mi:
		skip_nodes[_racing_line_mi.get_instance_id()] = true
	for y in _yachts:
		var yn: Node = y.get("node", null) as Node
		if yn:
			skip_nodes[yn.get_instance_id()] = true
	for fl in _flags:
		if fl:
			skip_nodes[fl.get_instance_id()] = true

	# Build set of animated materials (keep their exact instance ID so emission animations still work!)
	var anim_mats: Dictionary = {}
	for m in _start_lights:
		if m: anim_mats[m.get_instance_id()] = true
	for m in _beacon_mats:
		if m: anim_mats[m.get_instance_id()] = true
	for m in _shortcut_chevron_mats:
		if m: anim_mats[m.get_instance_id()] = true
	for m in _night_emissive_mats:
		if m: anim_mats[m.get_instance_id()] = true
	for tl in _traffic_lights:
		for k in ["red", "amber", "green"]:
			var tm: Material = tl.get(k, null) as Material
			if tm: anim_mats[tm.get_instance_id()] = true

	# Exclude our spatially-chunked worlds from being re-merged into one giant AABB!
	for keep_name in ["AsphaltRoad", "GroundBody", "MountainHorizonRidge", "BiomePhotoSkylineRing", "OceanWaterTiles", "BreakableCones", "LivingTrackProps"]:
		var kn: Node = get_node_or_null(keep_name)
		if kn:
			skip_nodes[kn.get_instance_id()] = true

	var buckets: Dictionary = {} # cell + mat key -> { "mat": StandardMaterial3D, "items": Array[Dictionary] }
	var stack: Array = [[self, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var cur: Node = pair[0] as Node
		var xf: Transform3D = pair[1] as Transform3D
		if cur != self and skip_nodes.has(cur.get_instance_id()):
			continue
		var cur_xf: Transform3D = xf if cur == self else (xf * (cur as Node3D).transform if cur is Node3D else xf)
		if cur is MeshInstance3D and cur.get_child_count() == 0:
			var mi := cur as MeshInstance3D
			var m: Mesh = mi.mesh
			if m != null and (m is PrimitiveMesh or m is ArrayMesh) and m.get_surface_count() == 1:
				var mat: Material = mi.material_override
				if mat == null:
					mat = mi.get_surface_override_material(0)
				if mat == null:
					mat = m.surface_get_material(0)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					# v7.3.2: Agrupar por celda espacial de 120m para evitar mallas gigantes que parpadeen por frustum culling!
					var gx: int = floori(cur_xf.origin.x / 120.0)
					var gz: int = floori(cur_xf.origin.z / 120.0)
					var key: String = "%d_%d|%s" % [gx, gz, _std_mat_batch_key(sm, anim_mats.has(sm.get_instance_id()))]
					if not buckets.has(key):
						buckets[key] = {"mat": sm, "items": []}
					(buckets[key]["items"] as Array).append({"mi": mi, "xf": cur_xf})
		for ch in cur.get_children():
			stack.append([ch, cur_xf])

	var batch_root := Node3D.new()
	batch_root.name = "StaticTrackBatches"
	add_child(batch_root)

	for key in buckets.keys():
		var entry: Dictionary = buckets[key]
		var items: Array = entry["items"] as Array
		if items.size() < 2:
			continue
		var sm: StandardMaterial3D = entry["mat"] as StandardMaterial3D
		var cell_center := Vector3.ZERO
		for it in items:
			cell_center += (it["xf"] as Transform3D).origin
		cell_center /= float(items.size())
		var inv_center := Transform3D(Basis.IDENTITY, -cell_center)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var added: int = 0
		for it in items:
			var mi: MeshInstance3D = it["mi"] as MeshInstance3D
			var xf_i: Transform3D = inv_center * (it["xf"] as Transform3D)
			if mi.mesh:
				st.append_from(mi.mesh, 0, xf_i)
				added += 1
		if added < 2:
			continue
		var merged: ArrayMesh = st.commit()
		merged.surface_set_material(0, sm)
		var bmi := MeshInstance3D.new()
		bmi.mesh = merged
		bmi.position = cell_center
		bmi.extra_cull_margin = 48.0
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch_root.add_child(bmi)
		for it in items:
			var mi: MeshInstance3D = it["mi"] as MeshInstance3D
			if mi.get_parent():
				mi.get_parent().remove_child(mi)
			mi.queue_free()

func _std_mat_batch_key(sm: StandardMaterial3D, is_anim: bool) -> String:
	if is_anim:
		return "A_%d" % sm.get_instance_id()
	var c: Color = sm.albedo_color
	var e: Color = sm.emission if sm.emission_enabled else Color.BLACK
	var at_id: int = sm.albedo_texture.get_instance_id() if sm.albedo_texture else 0
	var nt_id: int = sm.normal_texture.get_instance_id() if sm.normal_texture else 0
	var rt_id: int = sm.roughness_texture.get_instance_id() if sm.roughness_texture else 0
	return "S_%d_%d_%d_%d|%d_%d|%d_%d_%d_%d|%d_%d_%d_%d|%d_%d_%d|%d_%d" % [
		int(round(c.r * 255.0)), int(round(c.g * 255.0)), int(round(c.b * 255.0)), int(round(c.a * 255.0)),
		int(round(sm.metallic * 100.0)), int(round(sm.roughness * 100.0)),
		1 if sm.emission_enabled else 0, int(round(e.r * 100.0)), int(round(e.g * 100.0)), int(round(sm.emission_energy_multiplier * 10.0)),
		sm.transparency, sm.blend_mode, sm.cull_mode, sm.shading_mode,
		at_id, nt_id, rt_id,
		1 if sm.uv1_triplanar else 0, int(round(sm.uv1_scale.x * 100.0))
	]

func _build_graffiti_photo_backdrops() -> void:
	# Fondo fotográfico panorámico 360° continuo DETRÁS de las montañas 3D (radio 710m > 690m -> cero cortes!)
	# y edificios urbanos con grafitis EXCLUSIVAMENTE en ciudades reales [0, 1, 2, 12, 14]!
	var tex_path: String = "res://assets_pro/garage_graffiti_street.jpg"
	var add_urban_murals: bool = (track_id in [0, 1, 2, 12, 14])
	if track_id in [7, 13, 15, 21, 25, 26]:
		tex_path = "res://assets_pro/panorama_jungle.jpg"
	elif track_id in [3, 5, 6, 11, 18, 20]:
		tex_path = "res://assets_pro/panorama_desert.jpg"
	elif track_id in [4, 9, 16, 17, 19, 23]:
		tex_path = "res://assets_pro/panorama_alpine.jpg"

	if not ResourceLoader.exists(tex_path):
		return
	var g_tex := load(tex_path) as Texture2D
	if g_tex == null:
		return

	# 1. Horizonte panorámico 360° dividido en 12 arcos curvos locales (cero frustum culling en las 27 pistas!)
	var cx: float = 110.0
	var cz: float = 0.0
	var span_r: float = 720.0
	var ring_h: float = 240.0
	var y_bot: float = 92.0 - ring_h * 0.5
	var y_top: float = 92.0 + ring_h * 0.5

	var sky_mat := ShaderMaterial.new()
	var h_sh := load("res://shaders/horizon_blend.gdshader") as Shader
	if h_sh:
		sky_mat.shader = h_sh
		sky_mat.set_shader_parameter("tex_pano", g_tex)
		sky_mat.set_shader_parameter("uv_repeat", 4.0)
		var f_col := Color(0.08, 0.12, 0.22)
		if track_id in [7, 13, 15, 21, 25, 26]:
			f_col = Color(0.12, 0.24, 0.18)
		elif track_id in [3, 5, 6, 11, 18, 20]:
			f_col = Color(0.56, 0.36, 0.22) if track_id != 5 else Color(0.24, 0.08, 0.06)
		elif track_id in [4, 9, 16, 17, 19, 23]:
			f_col = Color(0.52, 0.62, 0.74)
		sky_mat.set_shader_parameter("fog_tint", f_col)
		sky_mat.set_shader_parameter("fog_mix", 0.38 if add_urban_murals else 0.22)

	var sky_ring_root := Node3D.new()
	sky_ring_root.name = "BiomePhotoSkylineRing"
	add_child(sky_ring_root)
	var arc_panels: int = 12
	var sub_segs: int = 3
	var total_segs: int = arc_panels * sub_segs
	for pi in range(arc_panels):
		var mid_a: float = ((float(pi) + 0.5) / float(arc_panels)) * TAU
		var p_center := Vector3(cx + cos(mid_a) * span_r, 92.0, cz + sin(mid_a) * span_r)
		var st_sky := SurfaceTool.new()
		st_sky.begin(Mesh.PRIMITIVE_TRIANGLES)
		for si in range(sub_segs):
			var gi: int = pi * sub_segs + si
			var u0: float = float(gi) / float(total_segs)
			var u1: float = float(gi + 1) / float(total_segs)
			var a0: float = u0 * TAU
			var a1: float = u1 * TAU
			var v_b0 := Vector3(cx + cos(a0) * span_r, y_bot, cz + sin(a0) * span_r) - p_center
			var v_b1 := Vector3(cx + cos(a1) * span_r, y_bot, cz + sin(a1) * span_r) - p_center
			var v_t0 := Vector3(cx + cos(a0) * span_r, y_top, cz + sin(a0) * span_r) - p_center
			var v_t1 := Vector3(cx + cos(a1) * span_r, y_top, cz + sin(a1) * span_r) - p_center
			st_sky.set_uv(Vector2(u0, 1.0)); st_sky.add_vertex(v_b0)
			st_sky.set_uv(Vector2(u0, 0.0)); st_sky.add_vertex(v_t0)
			st_sky.set_uv(Vector2(u1, 0.0)); st_sky.add_vertex(v_t1)
			st_sky.set_uv(Vector2(u0, 1.0)); st_sky.add_vertex(v_b0)
			st_sky.set_uv(Vector2(u1, 0.0)); st_sky.add_vertex(v_t1)
			st_sky.set_uv(Vector2(u1, 1.0)); st_sky.add_vertex(v_b1)
		st_sky.generate_normals()
		var p_mi := MeshInstance3D.new()
		p_mi.name = "SkyArc_%d" % pi
		p_mi.mesh = st_sky.commit()
		p_mi.position = p_center
		p_mi.extra_cull_margin = 60.0
		p_mi.material_override = sky_mat
		p_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sky_ring_root.add_child(p_mi)

	if not add_urban_murals or not (track_id in [0, 1]):
		return

	# 2. Grafitis individuales pintados directamente en la fachada baja de edificios SEPARADOS (nunca agrupados!)
	var mural_tex: Texture2D = g_tex
	var wall_tex_path: String = "res://assets_pro/graffiti_mural_wall.jpg"
	if ResourceLoader.exists(wall_tex_path):
		var wt := load(wall_tex_path) as Texture2D
		if wt:
			mural_tex = wt
	var mural_mat := StandardMaterial3D.new()
	mural_mat.albedo_texture = mural_tex
	mural_mat.roughness = 0.88
	mural_mat.metallic = 0.03
	mural_mat.albedo_color = Color(0.90, 0.91, 0.94)
	mural_mat.uv1_scale = Vector3(1.0, 1.0, 1.0)

	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.08, 0.09, 0.12)
	roof_mat.metallic = 0.35
	roof_mat.roughness = 0.58

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.16, 0.14)
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(1.0, 0.12, 0.10)
	beacon_mat.emission_energy_multiplier = 4.5

	# 8 edificios urbanos con grafiti SOLO en Miami (0) y Tokyo (1), verificando distancia libre XZ contra toda la pista!
	var bldg_count: int = 8
	var lat_dist: float = ROAD_WIDTH * 0.5 + 16.5
	for wi in range(bldg_count):
		var d: float = (float(wi) + 0.45) / float(bldg_count) * track_length
		var frac: float = d / maxf(track_length, 1.0)
		if frac < 0.06 or frac > 0.94 or (frac > 0.34 and frac < 0.46):
			continue
		var pt: Vector3 = get_point_at(d)
		var fwd: Vector3 = get_flat_forward_at(d)
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var side: float = -1.0 if (wi % 2 == 0) else 1.0

		var b_w: float = 16.5 + float((wi * 3) % 5)
		var b_d: float = 11.5
		var b_h: float = 20.0 + float((wi * 7) % 16)
		var b_pos: Vector3 = pt + right * (side * lat_dist)
		if not _is_clear_of_road(b_pos, ROAD_WIDTH * 0.5 + 13.5) or _has_structure_overlap(b_pos, 13.0):
			continue
		_register_structure(b_pos, 13.0)
		var face_target: Vector3 = pt
		var photo_bmat: ShaderMaterial = _get_next_building_mat(Color(0.22, 0.24, 0.28), Color(0.10, 0.18, 0.28))

		# Cuerpo del edificio fotorrealista PBR (anclado hasta y=-1.5m para que NUNCA flote en tramos elevados!)
		var ext_down: float = maxf(b_pos.y + 1.5, 1.5)
		var full_h: float = b_h + ext_down
		var b_mi := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(b_w, full_h, b_d)
		b_mi.mesh = bbm
		b_mi.material_override = photo_bmat
		b_mi.position = Vector3(b_pos.x, b_pos.y + b_h * 0.5 - ext_down * 0.5, b_pos.z)
		b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b_mi)
		var look_p := Vector3(face_target.x, b_mi.position.y, face_target.z)
		if b_mi.position.distance_squared_to(look_p) > 0.01:
			b_mi.look_at(look_p, Vector3.UP)

		# Cornisa arquitectónica + Penthouse escalonado + baliza roja de aviación
		var cap_mi := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(b_w + 0.9, 0.9, b_d + 0.9)
		cbm.material = roof_mat
		cap_mi.mesh = cbm
		cap_mi.position = Vector3(b_pos.x, b_pos.y + b_h + 0.45, b_pos.z)
		cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cap_mi)
		var look_c := Vector3(face_target.x, b_pos.y + b_h + 0.45, face_target.z)
		if cap_mi.position.distance_squared_to(look_c) > 0.01:
			cap_mi.look_at(look_c, Vector3.UP)

		var ph_mi := MeshInstance3D.new()
		var phm := BoxMesh.new()
		phm.size = Vector3(b_w * 0.62, 5.2, b_d * 0.62)
		ph_mi.mesh = phm
		ph_mi.material_override = photo_bmat
		ph_mi.position = Vector3(b_pos.x, b_pos.y + b_h + 3.4, b_pos.z)
		ph_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ph_mi)
		var look_ph := Vector3(face_target.x, b_pos.y + b_h + 3.4, face_target.z)
		if ph_mi.position.distance_squared_to(look_ph) > 0.01:
			ph_mi.look_at(look_ph, Vector3.UP)

		var bcn := MeshInstance3D.new()
		var bsp := SphereMesh.new()
		bsp.radius = 0.32; bsp.height = 0.64; bsp.radial_segments = 8; bsp.rings = 6; bsp.material = beacon_mat
		bcn.mesh = bsp
		bcn.position = Vector3(b_pos.x, b_pos.y + b_h + 6.4, b_pos.z)
		bcn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bcn)

		# Grafiti pintado al ras de la planta baja del edificio (mirando hacia la calle!)
		var to_road: Vector3 = (face_target - b_pos)
		to_road.y = 0.0
		if to_road.length_squared() > 0.01:
			to_road = to_road.normalized()
		var mural_mi := MeshInstance3D.new()
		var mq := QuadMesh.new()
		mq.size = Vector2(b_w * 0.88, 6.2)
		mq.material = mural_mat
		mural_mi.mesh = mq
		mural_mi.position = Vector3(b_pos.x, b_pos.y + 3.4, b_pos.z) + to_road * (b_d * 0.5 + 0.08)
		mural_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mural_mi)
		var look_m := Vector3(face_target.x, b_pos.y + 3.4, face_target.z)
		if mural_mi.position.distance_squared_to(look_m) > 0.01:
			mural_mi.look_at(look_m, Vector3.UP)

# ==============================================================================
# 27 IDENTIDADES ÚNICAS Y MONUMENTOS 3D POR PISTA (v8.1.0 - Batched 60 FPS!)
# ==============================================================================
func _is_clear_of_road(pos: Vector3, min_xz_dist: float) -> bool:
	var min_sq: float = min_xz_dist * min_xz_dist
	var px: float = pos.x
	var pz: float = pos.z
	for idx in range(0, _sample_points.size(), 2):
		var sp: Vector3 = _sample_points[idx]
		var dx: float = px - sp.x
		var dz: float = pz - sp.z
		if (dx * dx + dz * dz) < min_sq:
			return false
	return true

func _sig_mat(col: Color, rough: float = 0.65, metal: float = 0.05, em_col: Color = Color.BLACK, em_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if em_e > 0.0:
		m.emission_enabled = true
		m.emission = em_col
		m.emission_energy_multiplier = em_e
	return m

func _sig_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_y: float = 0.0, rot_x: float = 0.0, rot_z: float = 0.0, skip_road_chk: bool = false) -> void:
	if not skip_road_chk:
		var foot_r: float = maxf(sz.x, sz.z) * 0.5
		if not _is_clear_of_road(pos, ROAD_WIDTH * 0.5 + foot_r + 1.5):
			return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation = Vector3(rot_x, rot_y, rot_z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _sig_cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material, segs: int = 10, rot_x: float = 0.0, rot_y: float = 0.0, rot_z: float = 0.0, skip_road_chk: bool = false) -> void:
	if not skip_road_chk:
		var foot_r: float = maxf(top_r, bot_r)
		if not _is_clear_of_road(pos, ROAD_WIDTH * 0.5 + foot_r + 1.5):
			return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	mi.rotation = Vector3(rot_x, rot_y, rot_z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _sig_sphere(parent: Node3D, pos: Vector3, rad: float, mat: Material, sc: Vector3 = Vector3.ONE, skip_road_chk: bool = false) -> void:
	if not skip_road_chk:
		var foot_r: float = rad * maxf(sc.x, sc.z)
		if not _is_clear_of_road(pos, ROAD_WIDTH * 0.5 + foot_r + 1.5):
			return
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	sm.material = mat
	mi.mesh = sm
	mi.position = pos
	mi.scale = sc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _sig_road_pose(idx: int) -> Dictionary:
	var ii: int = clampi(idx, 0, SAMPLES - 1)
	var p: Vector3 = _sample_points[ii]
	var f: Vector3 = _sample_forwards[ii]
	var ff := Vector3(f.x, 0.0, f.z)
	ff = ff.normalized() if ff.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)
	var r: Vector3 = ff.cross(Vector3.UP).normalized()
	var yaw: float = atan2(ff.x, ff.z)
	return {"p": p, "f": ff, "r": r, "yaw": yaw}

func _sig_ground_pose(idx: int) -> Dictionary:
	var d: Dictionary = _sig_road_pose(idx)
	var p: Vector3 = d["p"] as Vector3
	d["p"] = Vector3(p.x, -0.50, p.z)
	return d

func _sig_arch(root: Node3D, idx: int, span: float, h: float, thick: float, col_mat: Material, top_mat: Material, neon_mat: Material = null) -> void:
	var d: Dictionary = _sig_road_pose(idx)
	var p: Vector3 = d["p"] as Vector3
	var r: Vector3 = d["r"] as Vector3
	var yaw: float = float(d["yaw"])
	var half_s: float = span * 0.5
	var top_y: float = p.y + h
	var leg_h: float = maxf(h, top_y + 0.65)
	var leg_cy: float = top_y - leg_h * 0.5
	var p_left: Vector3 = Vector3(p.x - r.x * half_s, leg_cy, p.z - r.z * half_s)
	var p_right: Vector3 = Vector3(p.x + r.x * half_s, leg_cy, p.z + r.z * half_s)
	if not _is_clear_of_road(p_left, ROAD_WIDTH * 0.5 + 0.6) or not _is_clear_of_road(p_right, ROAD_WIDTH * 0.5 + 0.6):
		return
	_sig_box(root, p_left, Vector3(thick, leg_h, thick), col_mat, yaw, 0.0, 0.0, true)
	_sig_box(root, p_right, Vector3(thick, leg_h, thick), col_mat, yaw, 0.0, 0.0, true)
	_sig_box(root, p + Vector3(0.0, h, 0.0), Vector3(span + thick * 1.4, thick * 1.1, thick * 1.1), top_mat, yaw, 0.0, 0.0, true)
	if neon_mat:
		_sig_box(root, p + Vector3(0.0, h - thick * 0.55, 0.0), Vector3(span - thick, 0.35, 0.35), neon_mat, yaw, 0.0, 0.0, true)

func _build_unique_track_signature() -> void:
	if _sample_points.size() < 20:
		return
	var root := Node3D.new()
	root.name = "UniqueTrackSignature_%d" % track_id
	add_child(root)

	var arch_idxs: Array[int] = [int(SAMPLES * 0.14), int(SAMPLES * 0.30), int(SAMPLES * 0.52), int(SAMPLES * 0.72), int(SAMPLES * 0.88)]
	var step_side: int = maxi(10, SAMPLES / 18)

	match track_id:
		0: # COSTA DORADA · MIAMI AAA (bulevar arquitectónico de acero + iluminación costera + props 3D reales!)
			var deco_w := _sig_mat(Color(0.86, 0.85, 0.82), 0.42, 0.18)
			var steel_m := _sig_mat(Color(0.14, 0.16, 0.20), 0.32, 0.72)
			var warm_led := _sig_mat(Color(1.0, 0.86, 0.62), 0.18, 0.1, Color(1.0, 0.82, 0.52), 2.8)
			var tq_led := _sig_mat(Color(0.18, 0.82, 0.88), 0.2, 0.1, Color(0.14, 0.78, 0.86), 2.4)
			for ai in [int(SAMPLES * 0.22), int(SAMPLES * 0.56), int(SAMPLES * 0.84)]:
				_sig_arch(root, ai, ROAD_WIDTH + 4.4, 10.5, 0.75, steel_m, deco_w, tq_led)
			for i in range(4, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s_side: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 4.6) * s_side
				if not _is_clear_of_road(p, ROAD_WIDTH * 0.5 + 2.5):
					continue
				# Farolas 3D fotogramétricas reales en ULTRA; postes arquitectónicos modernos en Web Demo
				if _spawn_ph_prop("street_lamp_01" if (i % 4 == 0) else "street_lamp_02", p, float(d["yaw"]), Vector3(1.15, 1.15, 1.15), 220.0) == null:
					_sig_cyl(root, p + Vector3(0, 3.6, 0), 0.10, 0.15, 7.2, steel_m, 8, 0.0, 0.0, 0.0, true)
					_sig_box(root, p - d["r"] * (1.2 * s_side) + Vector3(0, 7.1, 0), Vector3(2.4, 0.14, 0.35), steel_m, float(d["yaw"]), 0.0, 0.0, true)
					_sig_box(root, p - d["r"] * (2.0 * s_side) + Vector3(0, 6.96, 0), Vector3(0.85, 0.10, 0.32), warm_led, float(d["yaw"]), 0.0, 0.0, true)
				if i % 8 == 0:
					_spawn_ph_prop("concrete_road_barrier", p - d["r"] * (1.8 * s_side), float(d["yaw"]), Vector3(1.1, 1.1, 1.1), 190.0)
					_spawn_ph_prop("shrub_02", p + d["r"] * (2.8 * s_side), float(d["yaw"]), Vector3(1.6, 1.4, 1.6), 190.0)
		1: # NEO DISTRITO · TOKYO MIDNIGHT (monorriel elevado + torres neón cian/magenta verticales)
			var steel := _sig_mat(Color(0.12, 0.14, 0.20), 0.35, 0.75)
			var n_cy := _sig_mat(Color(0.10, 0.92, 1.0), 0.15, 0.1, Color(0.08, 0.88, 1.0), 4.2)
			var n_mg := _sig_mat(Color(1.0, 0.12, 0.62), 0.15, 0.1, Color(1.0, 0.10, 0.60), 4.2)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 5.0, 12.0, 1.2, steel, steel, n_cy)
			for i in range(6, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				for s in [-1.0, 1.0]:
					var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 7.5) * s
					_sig_box(root, p + Vector3(0, 9.0, 0), Vector3(0.9, 18.0, 0.9), steel, float(d["yaw"]))
					_sig_box(root, p + Vector3(0, 10.0, 0), Vector3(0.35, 13.0, 1.05), n_cy if s < 0 else n_mg, float(d["yaw"]))
		2: # RIVIERA · CIRCUITO GP MONACO (arcos clásicos rojo/blanco + tribunas mediterráneas + mástiles de yates)
			var m_red := _sig_mat(Color(0.86, 0.12, 0.14), 0.4, 0.15)
			var m_wht := _sig_mat(Color(0.96, 0.95, 0.92), 0.42, 0.08)
			var m_gld := _sig_mat(Color(0.92, 0.76, 0.32), 0.28, 0.78)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 3.6, 9.5, 0.8, m_wht, m_red, m_gld)
			for i in range(5, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 14.0) * (1.0 if (i % 2 == 0) else -1.0)
				_sig_cyl(root, p + Vector3(0, 8.0, 0), 0.12, 0.28, 16.0, m_wht, 8)
				_sig_box(root, p + Vector3(0, 11.0, 0), Vector3(0.14, 7.5, 3.6), m_wht, float(d["yaw"]))
		3: # CANYON RALLY · MONUMENT VALLEY (arcos naturales gigantes de arenisca roja sobre la pista!)
			var rock1 := _sig_mat(Color(0.74, 0.32, 0.16), 0.92, 0.0)
			var rock2 := _sig_mat(Color(0.58, 0.24, 0.12), 0.94, 0.0)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 8.0, 13.5, 3.6, rock1, rock2)
			for i in range(3, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 13.0) * s
				_sig_cyl(root, p + Vector3(0, 9.0, 0), 3.4, 6.2, 18.0, rock1 if (i % 4 == 0) else rock2, 7)
		4: # MONTE APEX · ALPES SUIZOS (torres de teleférico + chalets de madera y techos nevados)
			var wood := _sig_mat(Color(0.38, 0.22, 0.12), 0.85, 0.0)
			var snow := _sig_mat(Color(0.95, 0.97, 1.0), 0.72, 0.05)
			var red_p := _sig_mat(Color(0.88, 0.16, 0.16), 0.42, 0.2)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 6.0, 14.0, 0.9, red_p, wood)
			for i in range(6, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 11.5) * s
				_sig_box(root, p + Vector3(0, 3.0, 0), Vector3(7.0, 6.0, 6.5), wood, float(d["yaw"]))
				_sig_cyl(root, p + Vector3(0, 7.6, 0), 0.3, 5.8, 3.4, snow, 4, 0.0, float(d["yaw"]))
		5: # VOLCÁN INFERNO · CRÁTER (ríos de lava incandescente + agujas de obsidiana negra + arcos magmáticos)
			var obs := _sig_mat(Color(0.08, 0.07, 0.08), 0.65, 0.25)
			var lava := _sig_mat(Color(1.0, 0.30, 0.04), 0.25, 0.0, Color(1.0, 0.28, 0.02), 4.8)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 6.5, 13.0, 2.6, obs, obs, lava)
			for i in range(4, SAMPLES, maxi(6, SAMPLES / 28)):
				var d := _sig_ground_pose(i)
				for s in [-1.0, 1.0]:
					var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 8.5) * s
					_sig_box(root, p + Vector3(0, 0.12, 0), Vector3(5.0, 0.24, 14.0), lava, float(d["yaw"]))
					if i % 2 == 0:
						_sig_cyl(root, p + d["r"] * (5.0 * s) + Vector3(0, 8.5, 0), 0.25, 3.2, 17.0, obs, 6)
		6: # SAHARA DUNAS · RALLY (carpas beduinas a rayas + dunas doradas + arcos de madera y tela)
			var sand := _sig_mat(Color(0.95, 0.76, 0.42), 0.90, 0.0)
			var tent_r := _sig_mat(Color(0.84, 0.22, 0.16), 0.85, 0.0)
			var tent_w := _sig_mat(Color(0.96, 0.92, 0.82), 0.85, 0.0)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 5.0, 9.5, 0.7, tent_r, tent_w)
			for i in range(5, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 11.0) * s
				_sig_cyl(root, p + Vector3(0, 3.0, 0), 0.4, 5.2, 6.0, tent_r if (i % 4 == 0) else tent_w, 6)
				_sig_sphere(root, p + d["r"] * (9.0 * s) + Vector3(0, -1.0, 0), 10.0, sand, Vector3(1.6, 0.55, 1.4))
		7: # SELVA ESMERALDA · JUNGLA (arcos de piedra cubierta de musgo + lianas + árboles colosales)
			var moss := _sig_mat(Color(0.14, 0.44, 0.18), 0.88, 0.0)
			var stone := _sig_mat(Color(0.32, 0.36, 0.30), 0.90, 0.0)
			var bark := _sig_mat(Color(0.28, 0.18, 0.10), 0.90, 0.0)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 6.0, 12.0, 2.2, stone, moss)
			for i in range(4, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				for s in [-1.0, 1.0]:
					var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 10.5) * s
					_sig_cyl(root, p + Vector3(0, 8.0, 0), 0.9, 1.6, 16.0, bark, 7)
					_sig_sphere(root, p + Vector3(0, 16.0, 0), 6.5, moss, Vector3(1.3, 0.65, 1.3))
		8: # HYPER OVAL · 400 KM/H (estadio NASCAR/Indy con torres de reflectores gigantes y gradas continuas)
			var st_blue := _sig_mat(Color(0.10, 0.36, 0.84), 0.42, 0.35)
			var st_wht := _sig_mat(Color(0.92, 0.94, 0.98), 0.38, 0.4)
			var flood := _sig_mat(Color(1.0, 0.98, 0.90), 0.1, 0.0, Color(1.0, 0.97, 0.88), 4.5)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 4.5, 11.5, 1.0, st_wht, st_blue, flood)
			for i in range(4, SAMPLES, maxi(8, SAMPLES / 22)):
				var d := _sig_ground_pose(i)
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 11.0)
				_sig_cyl(root, p + Vector3(0, 12.0, 0), 0.35, 0.65, 24.0, st_wht, 8)
				_sig_box(root, p + Vector3(0, 24.0, 0), Vector3(5.5, 2.2, 0.8), flood, float(d["yaw"]))
		9: # GLACIAR ÁRTICO · HIELO (arcos cristalinos de hielo cian + icebergs translúcidos brillantes)
			var ice1 := _sig_mat(Color(0.56, 0.90, 1.0), 0.12, 0.25, Color(0.18, 0.62, 0.88), 0.85)
			var ice2 := _sig_mat(Color(0.82, 0.96, 1.0), 0.18, 0.15)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 6.0, 13.0, 2.4, ice1, ice2, ice1)
			for i in range(4, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 13.5) * s
				_sig_cyl(root, p + Vector3(0, 10.0, 0), 0.3, 6.4, 20.0, ice1 if (i % 4 == 0) else ice2, 5)
		10: # MONZA · TEMPLO VELOCIDAD (pórticos tricolore italiano verde-blanco-rojo + cipreses altos)
			var it_g := _sig_mat(Color(0.08, 0.62, 0.26), 0.42, 0.15)
			var it_w := _sig_mat(Color(0.96, 0.96, 0.96), 0.42, 0.1)
			var it_r := _sig_mat(Color(0.86, 0.14, 0.16), 0.42, 0.15)
			var cyp := _sig_mat(Color(0.10, 0.28, 0.12), 0.85, 0.0)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 4.0, 10.0, 0.9, it_g, it_w, it_r)
			for i in range(4, SAMPLES, maxi(7, SAMPLES / 26)):
				var d := _sig_ground_pose(i)
				for s in [-1.0, 1.0]:
					var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 8.5) * s
					_sig_cyl(root, p + Vector3(0, 6.5, 0), 0.4, 1.5, 13.0, cyp, 7)
		11: # CAÑÓN NOCTURNO · RALLY (tótems LED ámbar de rally nocturno + puentes metálicos iluminados)
			var dark_s := _sig_mat(Color(0.14, 0.12, 0.16), 0.6, 0.5)
			var amb := _sig_mat(Color(1.0, 0.68, 0.10), 0.2, 0.1, Color(1.0, 0.64, 0.06), 4.6)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 4.5, 10.0, 0.85, dark_s, dark_s, amb)
			for i in range(3, SAMPLES, maxi(6, SAMPLES / 30)):
				var d := _sig_ground_pose(i)
				for s in [-1.0, 1.0]:
					var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 3.8) * s
					_sig_box(root, p + Vector3(0, 2.2, 0), Vector3(0.45, 4.4, 0.45), dark_s, float(d["yaw"]))
					_sig_box(root, p + Vector3(0, 3.8, 0), Vector3(0.55, 1.2, 0.55), amb, float(d["yaw"]))
		12: # PUERTO INDUSTRIAL · MUELLES (grúas pórtico amarillas gigantes + murallas de contenedores de colores!)
			var crane_y := _sig_mat(Color(0.94, 0.72, 0.10), 0.42, 0.55)
			var c_red := _sig_mat(Color(0.76, 0.16, 0.14), 0.62, 0.35)
			var c_blu := _sig_mat(Color(0.12, 0.34, 0.66), 0.62, 0.35)
			var c_grn := _sig_mat(Color(0.14, 0.50, 0.28), 0.62, 0.35)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 8.0, 16.5, 1.6, crane_y, crane_y)
			for i in range(4, SAMPLES, maxi(8, SAMPLES / 22)):
				var d := _sig_ground_pose(i)
				for s in [-1.0, 1.0]:
					var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 9.5) * s
					var cm := c_red if ((i + int(s + 2)) % 3 == 0) else (c_blu if ((i + int(s + 2)) % 3 == 1) else c_grn)
					_sig_box(root, p + Vector3(0, 2.0, 0), Vector3(3.2, 4.0, 9.5), cm, float(d["yaw"]))
					if i % 2 == 0:
						_sig_box(root, p + Vector3(0, 6.0, 0), Vector3(3.2, 4.0, 9.5), c_blu if cm == c_red else c_red, float(d["yaw"]))
		13: # VALLE DE SAKURA · JAPÓN (puertas Torii bermellón gigantes + cerezos en flor rosa vibrante!)
			var torii_r := _sig_mat(Color(0.88, 0.14, 0.12), 0.42, 0.1)
			var torii_b := _sig_mat(Color(0.10, 0.10, 0.12), 0.55, 0.1)
			var pink1 := _sig_mat(Color(1.0, 0.58, 0.74), 0.78, 0.0, Color(0.95, 0.42, 0.62), 0.25)
			var pink2 := _sig_mat(Color(0.98, 0.72, 0.84), 0.78, 0.0)
			var trunk := _sig_mat(Color(0.28, 0.16, 0.12), 0.88, 0.0)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 5.0, 11.5, 1.05, torii_r, torii_r, torii_b)
			for i in range(4, SAMPLES, maxi(6, SAMPLES / 28)):
				var d := _sig_ground_pose(i)
				for s in [-1.0, 1.0]:
					var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 8.5) * s
					_sig_cyl(root, p + Vector3(0, 3.5, 0), 0.4, 0.7, 7.0, trunk, 6)
					_sig_sphere(root, p + Vector3(0, 7.8, 0), 4.6, pink1 if (i % 2 == 0) else pink2, Vector3(1.3, 0.75, 1.3))
		14: # CIUDAD CYBER 2099 · NEÓN (túneles de arcos láser holográficos violeta y verde neón!)
			var dark_m := _sig_mat(Color(0.06, 0.05, 0.12), 0.25, 0.8)
			var holo_v := _sig_mat(Color(0.76, 0.16, 1.0), 0.1, 0.1, Color(0.74, 0.12, 1.0), 5.0)
			var holo_g := _sig_mat(Color(0.14, 1.0, 0.52), 0.1, 0.1, Color(0.10, 1.0, 0.48), 4.8)
			for i in range(5, SAMPLES, maxi(8, SAMPLES / 16)):
				_sig_arch(root, i, ROAD_WIDTH + 3.8, 10.5, 0.65, dark_m, holo_v if (i % 2 == 0) else holo_g, holo_g if (i % 2 == 0) else holo_v)
		15: # BOSQUE ROJO · OTOÑO (arces rojo fuego, naranja y dorado + puentes rústicos de madera)
			var wood := _sig_mat(Color(0.36, 0.20, 0.10), 0.88, 0.0)
			var red_l := _sig_mat(Color(0.86, 0.18, 0.10), 0.80, 0.0)
			var org_l := _sig_mat(Color(0.95, 0.46, 0.10), 0.80, 0.0)
			var gld_l := _sig_mat(Color(0.96, 0.74, 0.16), 0.80, 0.0)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 5.0, 10.5, 1.1, wood, wood)
			for i in range(3, SAMPLES, maxi(6, SAMPLES / 30)):
				var d := _sig_ground_pose(i)
				for s in [-1.0, 1.0]:
					var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 8.5) * s
					_sig_cyl(root, p + Vector3(0, 4.0, 0), 0.45, 0.75, 8.0, wood, 6)
					var lm := red_l if (i % 3 == 0) else (org_l if (i % 3 == 1) else gld_l)
					_sig_sphere(root, p + Vector3(0, 9.2, 0), 4.8, lm, Vector3(1.2, 0.85, 1.2))
		16: # SALAR DE UYUNI · ESPEJO BLANCO (islotes de sal con cactus gigantes + arcos minimalistas espejo)
			var salt_w := _sig_mat(Color(0.96, 0.98, 1.0), 0.12, 0.35)
			var mirror := _sig_mat(Color(0.55, 0.88, 0.98), 0.08, 0.75, Color(0.35, 0.78, 0.96), 1.4)
			var cact := _sig_mat(Color(0.20, 0.48, 0.24), 0.82, 0.0)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 5.0, 10.0, 0.7, salt_w, mirror, mirror)
			for i in range(6, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 12.0) * s
				_sig_cyl(root, p + Vector3(0, 4.0, 0), 0.45, 0.55, 8.0, cact, 7)
				_sig_cyl(root, p + Vector3(0.9, 4.6, 0), 0.32, 0.38, 3.0, cact, 6)
		17: # ACANTILADO AZUL · SANTORINI (casas blancas encaladas con cúpulas azul cobalto!)
			var wht := _sig_mat(Color(0.97, 0.97, 0.98), 0.65, 0.0)
			var dome_b := _sig_mat(Color(0.08, 0.38, 0.92), 0.35, 0.15)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 4.5, 10.0, 1.0, wht, wht, dome_b)
			for i in range(5, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 11.5) * s
				_sig_box(root, p + Vector3(0, 3.5, 0), Vector3(7.0, 7.0, 7.0), wht, float(d["yaw"]))
				_sig_sphere(root, p + Vector3(0, 7.2, 0), 3.2, dome_b, Vector3(1.0, 0.75, 1.0))
		18: # CIRCUITO FÉNIX · GP DESIERTO LUX (velas futuristas blancas + torres LED morado/dorado)
			var sail := _sig_mat(Color(0.96, 0.95, 0.92), 0.30, 0.25)
			var lux_p := _sig_mat(Color(0.68, 0.22, 0.96), 0.2, 0.1, Color(0.66, 0.18, 0.95), 3.5)
			var lux_g := _sig_mat(Color(1.0, 0.78, 0.22), 0.2, 0.5, Color(1.0, 0.74, 0.18), 3.0)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 4.8, 12.0, 0.9, sail, lux_g, lux_p)
			for i in range(5, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 12.0) * s
				_sig_cyl(root, p + Vector3(0, 10.0, 0), 0.3, 4.8, 20.0, sail, 4, 0.0, float(d["yaw"]))
		19: # TUNDRA BOREAL · AURORA (cintas brillantes de Aurora Boreal verde/violeta en el cielo + domos árticos!)
			var aur_g := _sig_mat(Color(0.12, 1.0, 0.62), 0.1, 0.0, Color(0.10, 1.0, 0.58), 4.2)
			var aur_v := _sig_mat(Color(0.58, 0.22, 1.0), 0.1, 0.0, Color(0.54, 0.18, 1.0), 3.8)
			var dome := _sig_mat(Color(0.88, 0.92, 0.96), 0.40, 0.35)
			for i in range(4, SAMPLES, maxi(10, SAMPLES / 14)):
				var d := _sig_ground_pose(i)
				var p: Vector3 = d["p"] + Vector3(0, 42.0, 0)
				_sig_box(root, p, Vector3(42.0, 4.5, 1.2), aur_g if (i % 2 == 0) else aur_v, float(d["yaw"]), 0.0, 0.18, true)
			for i in range(6, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 13.0) * s
				_sig_sphere(root, p + Vector3(0, 2.0, 0), 5.5, dome, Vector3(1.0, 0.7, 1.0))
		20: # PIRÁMIDES DE GIZA · EGIPTO (pirámides escalonadas colosales + obeliscos con punta de oro + columnatas!)
			var lime := _sig_mat(Color(0.88, 0.74, 0.46), 0.88, 0.0)
			var gold := _sig_mat(Color(1.0, 0.82, 0.22), 0.22, 0.88, Color(0.95, 0.72, 0.14), 1.2)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 6.0, 12.5, 1.8, lime, lime, gold)
			for i in range(6, SAMPLES, maxi(14, SAMPLES / 10)):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 26.0) * s
				_sig_cyl(root, p + Vector3(0, 18.0, 0), 0.4, 24.0, 36.0, lime, 4, 0.0, float(d["yaw"]))
				_sig_cyl(root, p + Vector3(0, 36.5, 0), 0.1, 2.2, 3.6, gold, 4, 0.0, float(d["yaw"]))
			for i in range(4, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s: float = -1.0 if (i % 2 == 0) else 1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 8.0) * s
				_sig_cyl(root, p + Vector3(0, 6.0, 0), 0.65, 1.15, 12.0, lime, 4)
				_sig_cyl(root, p + Vector3(0, 12.8, 0), 0.05, 0.65, 1.8, gold, 4)
		21: # ISLA ESMERALDA · TRÓPICO (arcos de bambú tiki + chozas playeras + flores hibisco fucsia)
			var bamb := _sig_mat(Color(0.66, 0.48, 0.22), 0.82, 0.0)
			var tiki_r := _sig_mat(Color(0.76, 0.62, 0.30), 0.88, 0.0)
			var hib := _sig_mat(Color(1.0, 0.24, 0.52), 0.55, 0.0, Color(0.95, 0.20, 0.48), 1.4)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 4.5, 9.5, 0.85, bamb, tiki_r, hib)
			for i in range(5, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 10.5) * s
				_sig_cyl(root, p + Vector3(0, 2.5, 0), 0.3, 0.35, 5.0, bamb, 6)
				_sig_cyl(root, p + Vector3(0, 6.2, 0), 0.2, 4.6, 2.8, tiki_r, 8)
		22: # AUTOPISTA SOLAR · EXPRÉS (kilómetros de paneles solares azul silicio + turbinas eólicas gigantes!)
			var sil := _sig_mat(Color(0.08, 0.22, 0.56), 0.16, 0.72, Color(0.06, 0.24, 0.62), 0.45)
			var alu := _sig_mat(Color(0.90, 0.92, 0.95), 0.28, 0.65)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 5.0, 10.5, 0.9, alu, sil)
			for i in range(4, SAMPLES, maxi(7, SAMPLES / 24)):
				var d := _sig_ground_pose(i)
				for s in [-1.0, 1.0]:
					var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 9.5) * s
					_sig_box(root, p + Vector3(0, 2.2, 0), Vector3(6.5, 0.28, 4.2), sil, float(d["yaw"]), 0.45 * s)
					if i % 3 == 0 and s > 0:
						_sig_cyl(root, p + d["r"] * 9.0 + Vector3(0, 16.0, 0), 0.45, 0.95, 32.0, alu, 8)
						_sig_box(root, p + d["r"] * 9.0 + Vector3(0, 32.0, 0), Vector3(14.0, 0.85, 0.4), alu, float(d["yaw"]), 0.0, 0.45)
						_sig_box(root, p + d["r"] * 9.0 + Vector3(0, 32.0, 0), Vector3(0.85, 14.0, 0.4), alu, float(d["yaw"]), 0.0, 0.45)
		23: # CUMBRE TITANIO · +48m (pilonos gigantes de puente colgante de titanio + observatorios espaciales!)
			var tit := _sig_mat(Color(0.76, 0.82, 0.90), 0.22, 0.85)
			var cyan_b := _sig_mat(Color(0.22, 0.76, 1.0), 0.18, 0.2, Color(0.18, 0.72, 1.0), 3.4)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 5.5, 18.0, 1.35, tit, tit, cyan_b)
			for i in range(6, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 14.0) * s
				_sig_sphere(root, p + Vector3(0, 4.0, 0), 6.5, tit, Vector3(1.0, 0.85, 1.0))
		24: # APEX FINALE · GRAN CIRCUITO (arcos monumentales de oro y obsidiana + obeliscos de campeonato!)
			var ob_m := _sig_mat(Color(0.06, 0.06, 0.09), 0.20, 0.75)
			var ch_g := _sig_mat(Color(1.0, 0.80, 0.18), 0.18, 0.90, Color(1.0, 0.76, 0.14), 2.8)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 4.8, 12.5, 1.25, ob_m, ch_g, ch_g)
			for i in range(5, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				for s in [-1.0, 1.0]:
					var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 8.0) * s
					_sig_cyl(root, p + Vector3(0, 6.5, 0), 0.4, 0.9, 13.0, ob_m, 8)
					_sig_sphere(root, p + Vector3(0, 13.5, 0), 0.85, ch_g)
		25: # AMAZONAS · SELVA PROFUNDA (puentes colgantes de madera y cuerda + ceibas gigantes + río esmeralda)
			var timber := _sig_mat(Color(0.34, 0.20, 0.10), 0.90, 0.0)
			var amz_g := _sig_mat(Color(0.08, 0.36, 0.14), 0.85, 0.0)
			var river := _sig_mat(Color(0.10, 0.42, 0.32), 0.18, 0.25)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 5.5, 11.0, 1.1, timber, timber)
			for i in range(4, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 11.5) * s
				_sig_cyl(root, p + Vector3(0, 11.0, 0), 1.4, 2.6, 22.0, timber, 7)
				_sig_sphere(root, p + Vector3(0, 21.0, 0), 8.5, amz_g, Vector3(1.4, 0.65, 1.4))
				if i % 2 == 0:
					_sig_box(root, p - d["r"] * (3.5 * s) + Vector3(0, 0.08, 0), Vector3(8.0, 0.16, 18.0), river, float(d["yaw"]))
		26: # TEMPLO MAYA · RUINAS SELVA (pirámides escalonadas mayas con musgo + braseros con fuego ceremonial!)
			var maya_s := _sig_mat(Color(0.46, 0.48, 0.38), 0.92, 0.0)
			var maya_d := _sig_mat(Color(0.32, 0.36, 0.26), 0.94, 0.0)
			var fire := _sig_mat(Color(1.0, 0.44, 0.06), 0.15, 0.0, Color(1.0, 0.40, 0.04), 5.0)
			for ai in arch_idxs:
				_sig_arch(root, ai, ROAD_WIDTH + 6.0, 12.0, 2.2, maya_s, maya_d, fire)
			for i in range(6, SAMPLES, maxi(14, SAMPLES / 10)):
				var d := _sig_ground_pose(i)
				var s: float = 1.0 if (i % 2 == 0) else -1.0
				var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 22.0) * s
				# Ziggurat escalonado maya de 4 niveles
				_sig_box(root, p + Vector3(0, 2.5, 0), Vector3(22.0, 5.0, 22.0), maya_s, float(d["yaw"]))
				_sig_box(root, p + Vector3(0, 7.0, 0), Vector3(16.0, 4.0, 16.0), maya_d, float(d["yaw"]))
				_sig_box(root, p + Vector3(0, 11.0, 0), Vector3(11.0, 4.0, 11.0), maya_s, float(d["yaw"]))
				_sig_box(root, p + Vector3(0, 14.5, 0), Vector3(6.0, 3.0, 6.0), maya_d, float(d["yaw"]))
				_sig_sphere(root, p + Vector3(0, 16.8, 0), 1.4, fire)
			for i in range(4, SAMPLES, step_side):
				var d := _sig_ground_pose(i)
				for s in [-1.0, 1.0]:
					var p: Vector3 = d["p"] + d["r"] * (ROAD_WIDTH * 0.5 + 6.5) * s
					_sig_box(root, p + Vector3(0, 2.0, 0), Vector3(1.4, 4.0, 1.4), maya_s, float(d["yaw"]))
					_sig_sphere(root, p + Vector3(0, 4.5, 0), 0.75, fire)

# ==============================================================================
# TURBO PADS LUMINOSOS + RAMPAS DE SALTO + FLECHAS LED DE CURVA (v9.0.0)
# ==============================================================================
func _build_interactive_track_features() -> void:
	if _sample_points.size() < 24:
		return
	var feat_root := Node3D.new()
	feat_root.name = "InteractiveTrackFeatures"
	add_child(feat_root)

	# 1. TURBO BOOST PADS con 3 FLECHAS 3D LUMINOSAS (>>>) sobre la calzada (2-3 por pista!)
	var pad_frame := _sig_mat(Color(0.06, 0.08, 0.12), 0.35, 0.72)
	var pad_rail := _sig_mat(Color(0.08, 0.86, 1.0), 0.18, 0.25, Color(0.08, 0.88, 1.0), 3.4)
	var pad_arrow := _sig_mat(Color(0.65, 0.98, 1.0), 0.10, 0.15, Color(0.30, 0.96, 1.0), 5.0)
	var pad_fracs: Array = [0.22, 0.58, 0.82] if (track_id in [1, 8, 10, 14, 16, 22, 24]) else [0.26, 0.74]
	for pi in range(pad_fracs.size()):
		var d: Dictionary = _sig_road_pose(int(float(SAMPLES) * float(pad_fracs[pi])))
		var p: Vector3 = d["p"] as Vector3
		var fwd_d: Vector3 = (d["f"] as Vector3)
		var right_d: Vector3 = (d["r"] as Vector3)
		var yaw: float = float(d["yaw"])
		# Base oscura de carbono + dos rieles cian laterales
		_sig_box(feat_root, p + Vector3(0.0, 0.06, 0.0), Vector3(5.2, 0.08, 11.4), pad_frame, yaw, 0.0, 0.0, true)
		_sig_box(feat_root, p + right_d * 2.38 + Vector3(0.0, 0.10, 0.0), Vector3(0.24, 0.06, 10.8), pad_rail, yaw, 0.0, 0.0, true)
		_sig_box(feat_root, p - right_d * 2.38 + Vector3(0.0, 0.10, 0.0), Vector3(0.24, 0.06, 10.8), pad_rail, yaw, 0.0, 0.0, true)
		# 3 Flechas direccionales 3D (>>>) apuntando en el sentido de la pista!
		for z_off in [-3.4, 0.0, 3.4]:
			var ac: Vector3 = p + fwd_d * float(z_off) + Vector3(0.0, 0.13, 0.0)
			_sig_box(feat_root, ac - right_d * 0.78 - fwd_d * 0.35, Vector3(0.46, 0.07, 2.15), pad_arrow, yaw + 0.68, 0.0, 0.0, true)
			_sig_box(feat_root, ac + right_d * 0.78 - fwd_d * 0.35, Vector3(0.46, 0.07, 2.15), pad_arrow, yaw - 0.68, 0.0, 0.0, true)
		_boost_pads.append({"pos": p, "radius": 5.5, "name": "TURBO PAD +%d" % (pi + 1)})

	# 2. RAMPAS DE SALTO en pistas de rally, dunas, puerto y volcán!
	if track_id in [3, 5, 6, 11, 12, 19, 20]:
		var r_body := _sig_mat(Color(0.24, 0.26, 0.30), 0.45, 0.55)
		var r_edge := _sig_mat(Color(1.0, 0.68, 0.10), 0.20, 0.20, Color(1.0, 0.64, 0.08), 3.8)
		for r_frac in [0.18, 0.64]:
			var d: Dictionary = _sig_road_pose(int(float(SAMPLES) * float(r_frac)))
			var p: Vector3 = d["p"] as Vector3
			var yaw: float = float(d["yaw"])
			_sig_box(feat_root, p + Vector3(0.0, 0.58, 0.0), Vector3(4.8, 0.20, 8.6), r_body, yaw, -0.22, 0.0, true)
			_sig_box(feat_root, p + Vector3(0.0, 0.72, 0.0), Vector3(4.9, 0.12, 1.4), r_edge, yaw, -0.22, 0.0, true)
			_sig_box(feat_root, p + (d["f"] as Vector3) * 2.2 + Vector3(0.0, 0.32, 0.0), Vector3(4.6, 0.85, 3.6), r_body, yaw, 0.0, 0.0, true)
			_stunt_ramps.append({"pos": p})

	# 3. FLECHAS LED REFLECTANTES AUTOMÁTICAS EN CURVAS CERRADAS (con postes reales anclados al suelo!)
	var chev_bg := _sig_mat(Color(0.07, 0.08, 0.10), 0.50, 0.40)
	var chev_col: Color = Color(0.14, 0.94, 1.0) if (track_id in [1, 9, 14, 23]) else (Color(1.0, 0.30, 0.12) if (track_id in [5, 15, 26]) else Color(1.0, 0.76, 0.12))
	var chev_led := _sig_mat(chev_col, 0.18, 0.10, chev_col, 3.6)
	var last_chev: int = -10
	for i in range(6, SAMPLES - 6, 3):
		if i - last_chev < 9:
			continue
		var f0: Vector3 = _sample_forwards[i]
		var f1: Vector3 = _sample_forwards[(i + 6) % SAMPLES]
		var flat0 := Vector3(f0.x, 0.0, f0.z).normalized()
		var flat1 := Vector3(f1.x, 0.0, f1.z).normalized()
		var ang: float = flat0.angle_to(flat1)
		if ang > 0.28:
			last_chev = i
			var turn_dir: float = signf(flat0.cross(flat1).y) # + = izq, - = der -> poner cartel en el exterior!
			var out_side: float = 1.0 if turn_dir > 0.0 else -1.0
			var d: Dictionary = _sig_road_pose(i + 2)
			var p: Vector3 = (d["p"] as Vector3) + (d["r"] as Vector3) * ((ROAD_WIDTH * 0.5 + 2.4) * out_side)
			var yaw: float = float(d["yaw"])
			var post_top: float = p.y + 1.1
			var post_h: float = maxf(1.6, post_top + 0.65)
			var post_cy: float = post_top - post_h * 0.5
			var pr: Vector3 = d["r"] as Vector3
			_sig_box(feat_root, Vector3(p.x - pr.x * 0.9, post_cy, p.z - pr.z * 0.9), Vector3(0.18, post_h, 0.18), chev_bg, yaw, 0.0, 0.0, true)
			_sig_box(feat_root, Vector3(p.x + pr.x * 0.9, post_cy, p.z + pr.z * 0.9), Vector3(0.18, post_h, 0.18), chev_bg, yaw, 0.0, 0.0, true)
			_sig_box(feat_root, p + Vector3(0.0, 1.8, 0.0), Vector3(2.8, 1.6, 0.25), chev_bg, yaw, 0.0, 0.0, true)
			_sig_box(feat_root, p + Vector3(0.0, 1.8, 0.0), Vector3(2.2, 0.55, 0.32), chev_led, yaw, 0.0, 0.0, true)

	# 4. CONOS Y BARRERAS ROMPIBLES en bordes de curvas y atajos (salen volando al golpearlos!)
	_breakable_cones.clear()
	var cones_root := Node3D.new()
	cones_root.name = "BreakableCones"
	add_child(cones_root)
	var cone_mat := _sig_mat(Color(1.0, 0.36, 0.06), 0.42, 0.05, Color(1.0, 0.32, 0.04), 0.35)
	for cf in [0.12, 0.28, 0.48, 0.68, 0.84]:
		var d: Dictionary = _sig_road_pose(int(float(SAMPLES) * float(cf)))
		var p: Vector3 = d["p"] as Vector3
		var r: Vector3 = d["r"] as Vector3
		for ci in range(3):
			var c_node := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.08; cm.bottom_radius = 0.32; cm.height = 0.85; cm.radial_segments = 8
			cm.material = cone_mat
			c_node.mesh = cm
			c_node.position = p + r * ((ROAD_WIDTH * 0.5 - 1.4) * (1.0 if int(cf * 100.0) % 2 == 0 else -1.0)) + (d["f"] as Vector3) * (float(ci) * 1.8) + Vector3(0.0, 0.42, 0.0)
			c_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cones_root.add_child(c_node)
			_breakable_cones.append({"node": c_node, "hit": false, "vel": Vector3.ZERO, "spin": Vector3.ZERO, "timer": 0.0})

# ==============================================================================
# 6 MEJORAS COMPLETAS DE PISTAS Y DETALLES LATERALES (v10.2.0 - 60 FPS!)
# ==============================================================================
func _build_roadside_details_and_life() -> void:
	if _sample_points.size() < 30:
		return
	_spin_turbines.clear()
	_sky_blimps.clear()
	_sky_birds.clear()
	_fire_mats.clear()
	_monorail_train = null

	var det_root := Node3D.new()
	det_root.name = "RoadsideProDetails"
	add_child(det_root)

	var live_root := Node3D.new()
	live_root.name = "LivingTrackProps"
	add_child(live_root)

	var is_gp: bool = track_id in [2, 8, 10, 18, 22, 24]
	var is_urban: bool = track_id in [0, 1, 12, 14]
	var is_snow: bool = track_id in [4, 9, 16, 19, 23]
	var is_desert: bool = track_id in [3, 6, 11, 20]
	var is_jungle: bool = track_id in [7, 13, 15, 21, 25, 26]

	# Materiales compartidos (agrupados en StaticTrackBatches -> 0% impacto en FPS!)
	var brake_skid_mat := _sig_mat(Color(0.05, 0.05, 0.06), 0.92, 0.0)
	var kerb_a_mat := _sig_mat(Color(0.86, 0.14, 0.14) if not (track_id in [8, 17, 22]) else Color(0.12, 0.44, 0.92), 0.55, 0.05)
	var kerb_b_mat := _sig_mat(Color(0.95, 0.96, 0.98), 0.55, 0.05)
	var gravel_col: Color = Color(0.90, 0.94, 0.98) if is_snow else (Color(0.82, 0.62, 0.36) if is_desert else (Color(0.24, 0.34, 0.18) if is_jungle else Color(0.54, 0.52, 0.48)))
	var gravel_mat := _sig_mat(gravel_col, 0.94, 0.0)
	var tire_mat := _sig_mat(Color(0.08, 0.08, 0.09), 0.88, 0.02)
	var steel_mat := _sig_mat(Color(0.26, 0.28, 0.32), 0.42, 0.72)
	var wht_mat := _sig_mat(Color(0.94, 0.95, 0.96), 0.45, 0.12)
	var led_col: Color = Color(0.12, 0.92, 1.0) if (track_id in [1, 9, 14, 22, 23]) else (Color(1.0, 0.76, 0.14) if (track_id in [0, 18, 24]) else Color(0.94, 0.20, 0.20))
	var led_mat := _sig_mat(led_col, 0.18, 0.1, led_col, 3.2)

	# 1. BORDILLOS 3D EN RELIEVE + MARCAS DE FRENADA + ESCAPATORIAS + MUROS DE LLANTAS EN CURVAS CERRADAS
	var last_apex: int = -12
	for i in range(8, SAMPLES - 8, 3):
		if i - last_apex < 11:
			continue
		var f0: Vector3 = _sample_forwards[i]
		var f1: Vector3 = _sample_forwards[(i + 6) % SAMPLES]
		var flat0 := Vector3(f0.x, 0.0, f0.z).normalized()
		var flat1 := Vector3(f1.x, 0.0, f1.z).normalized()
		var ang: float = flat0.angle_to(flat1)
		if ang > 0.24:
			last_apex = i
			var turn_dir: float = signf(flat0.cross(flat1).y) # + = izq, - = der
			var in_side: float = -1.0 if turn_dir > 0.0 else 1.0
			var out_side: float = -in_side

			# A) Marcas de frenada negras permanentes justo antes del vértice (5..2 muestras antes!)
			for bi in range(maxi(2, i - 5), i):
				var bd: Dictionary = _sig_road_pose(bi)
				var bp: Vector3 = bd["p"] as Vector3
				var br: Vector3 = bd["r"] as Vector3
				var byaw: float = float(bd["yaw"])
				_sig_box(det_root, bp + br * (-1.05 + in_side * 1.4) + Vector3(0.0, 0.06, 0.0), Vector3(0.32, 0.03, 5.8), brake_skid_mat, byaw, 0.0, 0.0, true)
				_sig_box(det_root, bp + br * ( 1.05 + in_side * 1.4) + Vector3(0.0, 0.06, 0.0), Vector3(0.32, 0.03, 5.8), brake_skid_mat, byaw, 0.0, 0.0, true)

			# B) Bordillos 3D elevados en el vértice interior (apex)
			for ki in range(i, mini(SAMPLES - 2, i + 5)):
				var kd: Dictionary = _sig_road_pose(ki)
				var kp: Vector3 = (kd["p"] as Vector3) + (kd["r"] as Vector3) * ((ROAD_WIDTH * 0.5 - 0.55) * in_side)
				_sig_box(det_root, kp + Vector3(0.0, 0.14, 0.0), Vector3(1.1, 0.24, 3.8), kerb_a_mat if (ki % 2 == 0) else kerb_b_mat, float(kd["yaw"]), 0.0, 0.0, true)

			# C) Escapatoria lateral sólida hasta el suelo (-0.65m) + Muro de llantas en el exterior (CERO alfombras flotantes!)
			var od: Dictionary = _sig_road_pose(i + 2)
			var op: Vector3 = (od["p"] as Vector3) + (od["r"] as Vector3) * ((ROAD_WIDTH * 0.5 + 3.4) * out_side)
			var oyaw: float = float(od["yaw"])
			var run_h: float = maxf(0.28, op.y + 0.65)
			_sig_box(det_root, Vector3(op.x, op.y + 0.04 - run_h * 0.5, op.z), Vector3(5.6, run_h, 16.0), gravel_mat, oyaw, 0.0, 0.0, true)
			if is_gp or is_urban:
				for ti in range(-2, 3):
					var tp: Vector3 = op + (od["r"] as Vector3) * (2.6 * out_side) + (od["f"] as Vector3) * (float(ti) * 1.35)
					_sig_cyl(det_root, tp + Vector3(0.0, 0.55, 0.0), 0.55, 0.55, 1.1, tire_mat, 8, 0.0, 0.0, 0.0, true)

	# 2. MOBILIARIO REALISTA A PIE DE PISTA + PANTALLAS LED DEPORTIVAS + CAMIONES DE PADDOCK (100% anclados al suelo!)
	var mob_step: int = maxi(14, SAMPLES / 14)
	for i in range(10, SAMPLES - 8, mob_step):
		var d: Dictionary = _sig_road_pose(i)
		var p: Vector3 = d["p"] as Vector3
		var r: Vector3 = d["r"] as Vector3
		var yaw: float = float(d["yaw"])
		var s: float = 1.0 if ((i / mob_step) % 2 == 0) else -1.0
		var pos_side: Vector3 = p + r * ((ROAD_WIDTH * 0.5 + 5.2) * s)
		var ped_h: float = maxf(0.0, pos_side.y + 0.60)

		if is_gp:
			# Caseta de comisarios (Marshal) + Torre de cámara TV o Pantalla LED de sector con base al suelo
			if (i / mob_step) % 2 == 0:
				if ped_h > 0.15:
					_sig_box(det_root, Vector3(pos_side.x, pos_side.y - ped_h * 0.5, pos_side.z), Vector3(2.6, ped_h, 2.6), steel_mat, yaw)
				_sig_box(det_root, pos_side + Vector3(0.0, 1.4, 0.0), Vector3(2.4, 2.8, 2.4), wht_mat, yaw)
				_sig_box(det_root, pos_side + Vector3(0.0, 2.95, 0.0), Vector3(2.8, 0.28, 2.8), kerb_a_mat, yaw)
			else:
				var st_h: float = 5.6 + ped_h
				_sig_box(det_root, Vector3(pos_side.x, pos_side.y + 5.6 - st_h * 0.5, pos_side.z), Vector3(0.5, st_h, 0.5), steel_mat, yaw)
				_sig_box(det_root, pos_side + Vector3(0.0, 5.4, 0.0), Vector3(6.8, 2.4, 0.45), steel_mat, yaw)
				_sig_box(det_root, pos_side + Vector3(0.0, 5.4, 0.0), Vector3(6.2, 1.9, 0.52), led_mat, yaw)
		elif is_urban:
			# Pantalla LED urbana anclada al suelo
			var u_h: float = 6.4 + ped_h
			_sig_box(det_root, Vector3(pos_side.x, pos_side.y + 6.4 - u_h * 0.5, pos_side.z), Vector3(0.45, u_h, 0.45), steel_mat, yaw)
			_sig_box(det_root, pos_side + Vector3(0.0, 5.6, 0.0), Vector3(5.8, 2.2, 0.40), led_mat, yaw)
		else:
			# Postes de madera de Rally anclados al suelo!
			var stake_m := _sig_mat(Color(0.42, 0.26, 0.14), 0.88, 0.0)
			var sk_h: float = 1.8 + ped_h
			_sig_cyl(det_root, Vector3(pos_side.x, pos_side.y + 1.8 - sk_h * 0.5, pos_side.z), 0.12, 0.14, sk_h, stake_m, 6)
			_sig_box(det_root, pos_side + Vector3(0.0, 1.5, 0.0), Vector3(0.32, 0.28, 0.32), led_mat, yaw)

	# Camiones de escudería en el Paddock (anclados al suelo -0.50m!)
	if is_gp:
		var pd: Dictionary = _sig_road_pose(3)
		var truck_cols: Array[Color] = [Color(0.86, 0.12, 0.14), Color(0.10, 0.38, 0.88), Color(0.96, 0.76, 0.14)]
		for ti in range(3):
			var tp: Vector3 = (pd["p"] as Vector3) - (pd["r"] as Vector3) * (ROAD_WIDTH * 0.5 + 14.5) + (pd["f"] as Vector3) * (float(ti - 1) * 14.5)
			tp.y = -0.50
			var tm := _sig_mat(truck_cols[ti], 0.36, 0.45)
			_sig_box(det_root, tp + Vector3(0.0, 2.0, 0.0), Vector3(2.8, 3.8, 10.5), tm, float(pd["yaw"]))
			_sig_box(det_root, tp + (pd["f"] as Vector3) * 6.4 + Vector3(0.0, 1.6, 0.0), Vector3(2.6, 3.0, 2.6), wht_mat, float(pd["yaw"]))

	# 3. VEGETACIÓN LATERAL VARIADA Y ROCAS DE BORDE (ancladas al suelo -0.50m!)
	var rock_mat := _sig_mat(Color(0.46, 0.46, 0.48) if is_snow else (Color(0.68, 0.36, 0.20) if is_desert else Color(0.36, 0.38, 0.34)), 0.92, 0.0)
	var bush_col: Color = Color(0.88, 0.36, 0.12) if track_id == 15 else (Color(0.96, 0.58, 0.74) if track_id == 13 else (Color(0.24, 0.52, 0.24) if is_desert else Color(0.14, 0.44, 0.18)))
	var bush_mat := _sig_mat(bush_col, 0.86, 0.0)
	var veg_step: int = maxi(9, SAMPLES / 24)
	for i in range(5, SAMPLES - 5, veg_step):
		var d: Dictionary = _sig_road_pose(i)
		for s in [-1.0, 1.0]:
			var lat_r: float = ROAD_WIDTH * 0.5 + 5.0 + float((i * 7 + int(s + 2)) % 6) * 1.4
			var vp: Vector3 = (d["p"] as Vector3) + (d["r"] as Vector3) * (lat_r * s)
			vp.y = -0.50
			if not _is_clear_of_road(vp, ROAD_WIDTH * 0.5 + 3.2):
				continue
			var sc_v: float = 0.75 + float((i * 11) % 5) * 0.28
			if is_desert or is_snow or track_id == 5:
				_sig_sphere(det_root, vp + Vector3(0.0, 0.55 * sc_v, 0.0), 1.4 * sc_v, rock_mat, Vector3(1.3, 0.72, 1.1))
			else:
				_sig_sphere(det_root, vp + Vector3(0.0, 0.65 * sc_v, 0.0), 1.5 * sc_v, bush_mat, Vector3(1.25, 0.78, 1.15))

	# 4. VIDA EN MOVIMIENTO A LOS LADOS DE LA PISTA (Turbinas, Dirigibles, Aves, Monorriel, Fuego!)
	# A) Turbinas eólicas con aspas girando realmente (ancladas al suelo -0.50m!)
	if track_id in [22, 23]:
		for tf in [0.16, 0.38, 0.62, 0.84]:
			var d: Dictionary = _sig_road_pose(int(float(SAMPLES) * float(tf)))
			var tp: Vector3 = (d["p"] as Vector3) + (d["r"] as Vector3) * (ROAD_WIDTH * 0.5 + 22.0)
			tp.y = -0.50
			if not _is_clear_of_road(tp, ROAD_WIDTH * 0.5 + 10.0):
				continue
			_sig_cyl(live_root, tp + Vector3(0.0, 18.0, 0.0), 0.45, 0.95, 36.0, wht_mat, 8, 0.0, 0.0, 0.0, true)
			var hub := Node3D.new()
			hub.position = tp + Vector3(0.0, 36.0, 0.0)
			hub.rotation.y = float(d["yaw"])
			live_root.add_child(hub)
			for b_i in range(3):
				var blade := MeshInstance3D.new()
				var bbm := BoxMesh.new(); bbm.size = Vector3(0.75, 13.5, 0.28); bbm.material = wht_mat
				blade.mesh = bbm
				var ang_b: float = float(b_i) * (TAU / 3.0)
				blade.position = Vector3(sin(ang_b) * 6.5, cos(ang_b) * 6.5, 0.4)
				blade.rotation.z = -ang_b
				blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				hub.add_child(blade)
			_spin_turbines.append(hub)

	# B) Dirigibles / Globos deportivos flotando en circuitos GP (Monza, Hyper Oval, Apex Finale, Riviera, Fénix)
	if track_id in [2, 8, 10, 18, 24]:
		var blimp_mat := _sig_mat(Color(0.94, 0.95, 0.98), 0.35, 0.2)
		var blimp_acc := _sig_mat(led_col, 0.25, 0.2, led_col, 1.8)
		for bi in range(2):
			var blimp := Node3D.new()
			var hull := MeshInstance3D.new()
			var sm := SphereMesh.new(); sm.radius = 7.0; sm.height = 14.0; sm.radial_segments = 12; sm.rings = 8; sm.material = blimp_mat
			hull.mesh = sm; hull.scale = Vector3(1.0, 0.85, 2.8)
			blimp.add_child(hull)
			var band := MeshInstance3D.new()
			var bbm := BoxMesh.new(); bbm.size = Vector3(14.5, 2.2, 18.0); bbm.material = blimp_acc
			band.mesh = bbm
			blimp.add_child(band)
			live_root.add_child(blimp)
			_sky_blimps.append({"node": blimp, "angle": float(bi) * PI, "speed": 0.08 + float(bi) * 0.03, "radius": 180.0 + float(bi) * 65.0, "height": 78.0 + float(bi) * 18.0})

	# C) Aves / Gaviotas planeando en pistas costeras e islas (Miami, Isla Esmeralda, Acantilado Azul)
	if track_id in [0, 17, 21]:
		for bi in range(5):
			var bird := Node3D.new()
			var w1 := MeshInstance3D.new()
			var bm1 := BoxMesh.new(); bm1.size = Vector3(2.2, 0.08, 0.45); bm1.material = wht_mat
			w1.mesh = bm1; w1.rotation_degrees = Vector3(0.0, 0.0, 12.0)
			bird.add_child(w1)
			live_root.add_child(bird)
			_sky_birds.append({"node": bird, "cx": 80.0 + float(bi) * 28.0, "cz": -60.0 + float(bi) * 35.0, "y": 32.0 + float(bi) * 5.0, "radius": 45.0 + float(bi) * 14.0, "angle": float(bi) * 1.2, "speed": 0.42 + float(bi) * 0.06})

	# D) Monorriel / Tren elevado en movimiento (Neo Distrito 1 y Puerto Industrial 12)
	if track_id in [1, 12]:
		var train := Node3D.new()
		var tr_mat := _sig_mat(Color(0.14, 0.16, 0.22), 0.3, 0.7)
		var tr_win := _sig_mat(Color(0.16, 0.94, 1.0), 0.1, 0.1, Color(0.14, 0.92, 1.0), 3.6)
		for ci in range(3):
			var car_m := MeshInstance3D.new()
			var cbm := BoxMesh.new(); cbm.size = Vector3(3.0, 3.2, 12.0); cbm.material = tr_mat
			car_m.mesh = cbm; car_m.position = Vector3(0.0, 0.0, float(ci - 1) * 13.0)
			train.add_child(car_m)
			var win_m := MeshInstance3D.new()
			var wbm := BoxMesh.new(); wbm.size = Vector3(3.15, 0.95, 10.5); wbm.material = tr_win
			win_m.mesh = wbm; win_m.position = Vector3(0.0, 0.45, float(ci - 1) * 13.0)
			train.add_child(win_m)
		live_root.add_child(train)
		_monorail_train = train

	# E) Antorchas y braseros con fuego animado parpadeante (Templo Maya 26 y Volcán Inferno 5)
	if track_id in [5, 26]:
		var f_mat := _sig_mat(Color(1.0, 0.46, 0.08), 0.15, 0.0, Color(1.0, 0.42, 0.04), 4.2)
		_fire_mats.append(f_mat)
		for fi in range(6, SAMPLES - 6, maxi(14, SAMPLES / 12)):
			var d: Dictionary = _sig_road_pose(fi)
			for s in [-1.0, 1.0]:
				var fp: Vector3 = (d["p"] as Vector3) + (d["r"] as Vector3) * ((ROAD_WIDTH * 0.5 + 3.2) * s)
				_sig_cyl(live_root, fp + Vector3(0.0, 1.3, 0.0), 0.22, 0.35, 2.6, steel_mat, 6, 0.0, 0.0, 0.0, true)
				_sig_sphere(live_root, fp + Vector3(0.0, 2.9, 0.0), 0.62, f_mat, Vector3(0.85, 1.35, 0.85), true)

func _enable_kit_shadows(root_n: Node, cast_on: bool, vis_end: float = 0.0) -> void:
	var is_mobile_or_web: bool = OS.has_feature("android") or OS.has_feature("web")
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var skip_alpha_sh: bool = is_mobile_or_web and (mi.name.find("Frond") != -1 or mi.name.find("Plane") != -1)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (cast_on and not skip_alpha_sh) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			mi.visibility_range_end = vis_end
			mi.extra_cull_margin = 16.0 if vis_end > 0.0 else 32.0
		for ch in cur.get_children():
			stack.append(ch)

func _build_blender_aaa_kit_for_track() -> void:
	# v14.0.0: Kit Modular 3D Triple-A de Blender aplicado a TODAS las pistas 1..26 (instanciado en GPU = 60 FPS!)
	if track_id == 0:
		return
	var kit_root := Node3D.new()
	kit_root.name = "BlenderAAAKit"
	add_child(kit_root)

	var is_urban_or_gp: bool = track_id in [1, 2, 8, 10, 12, 14, 17, 18, 22, 24]
	var is_palm_biome: bool = track_id in [2, 6, 7, 17, 20, 21, 25, 26]

	# 0. MONUMENTOS 3D ÚNICOS POR BIOMA (Blender 5.3): ¡Cada una de las 27 pistas impacta desde el primer segundo!
	var biome_glb: String = "res://assets_pro/blender_biomes/biome_f1_suspension_bridge.glb"
	if track_id in [1, 14]:
		biome_glb = "res://assets_pro/blender_biomes/biome_cyber_torii_arch.glb"
	elif track_id in [3, 6, 11, 20]:
		biome_glb = "res://assets_pro/blender_biomes/biome_canyon_rock_arch.glb"
	elif track_id in [4, 9, 16, 19, 23]:
		biome_glb = "res://assets_pro/blender_biomes/biome_alpine_glacier_arch.glb"
	elif track_id == 5:
		biome_glb = "res://assets_pro/blender_biomes/biome_volcano_obsidian_gate.glb"
	elif track_id in [7, 25, 26]:
		biome_glb = "res://assets_pro/blender_biomes/biome_mayan_temple_gate.glb"
	elif track_id in [13, 15]:
		biome_glb = "res://assets_pro/blender_biomes/biome_sakura_shrine_gate.glb"
	elif track_id in [12, 17, 21]:
		biome_glb = "res://assets_pro/blender_biomes/biome_harbor_crane_arch.glb"

	if ResourceLoader.exists(biome_glb):
		var ps_bio := load(biome_glb) as PackedScene
		if ps_bio:
			# 3 monumentos épicos por circuito: 1 visible en la recta de salida (frac 0.055) + 2 en curvas clave!
			for frac in [0.055, 0.49, 0.80]:
				var idx: int = int(float(SAMPLES) * float(frac))
				if is_in_tunnel(_sample_dists[idx]):
					continue
				var d: Dictionary = _sig_road_pose(idx)
				var inst := ps_bio.instantiate() as Node3D
				inst.position = d["p"] as Vector3
				inst.rotation.y = float(d["yaw"])
				var w_sc: float = clampf(ROAD_WIDTH / 19.0, 0.82, 1.25)
				inst.scale = Vector3(w_sc, 1.0, 1.0)
				_enable_kit_shadows(inst, true)
				kit_root.add_child(inst)

	# 1. Dos puentes de sector con cerchas metálicas FIA de Blender
	var p_gantry: String = "res://assets_pro/blender_kit/kit_fia_gantry.glb"
	if ResourceLoader.exists(p_gantry):
		var ps_g := load(p_gantry) as PackedScene
		if ps_g:
			for frac in [0.28, 0.72]:
				var idx: int = int(float(SAMPLES) * float(frac))
				if is_in_tunnel(_sample_dists[idx]):
					continue
				var d: Dictionary = _sig_road_pose(idx)
				var inst := ps_g.instantiate() as Node3D
				inst.position = d["p"] as Vector3
				inst.rotation.y = float(d["yaw"])
				inst.scale = Vector3(ROAD_WIDTH / 19.0, 1.0, 1.0)
				_enable_kit_shadows(inst, true)
				kit_root.add_child(inst)

	# 1b. v23.0.0 ULTRA: Puente peatonal acristalado urbano (Skybridge) en pistas urbanas y GP (estilo Singapur/Tokio/Miami!)
	var p_skyb: String = "res://assets_pro/blender_kit/kit_glass_skybridge_aaa.glb"
	if is_urban_or_gp and ResourceLoader.exists(p_skyb):
		var ps_sb := load(p_skyb) as PackedScene
		if ps_sb:
			var idx_sb: int = int(float(SAMPLES) * 0.62)
			if not is_in_tunnel(_sample_dists[idx_sb]):
				var d_sb: Dictionary = _sig_road_pose(idx_sb)
				var inst_sb := ps_sb.instantiate() as Node3D
				inst_sb.position = d_sb["p"] as Vector3
				inst_sb.rotation.y = float(d_sb["yaw"])
				inst_sb.scale = Vector3(clampf((ROAD_WIDTH + 8.0) / 27.0, 0.85, 1.32), 1.0, 1.0)
				_enable_kit_shadows(inst_sb, true)
				kit_root.add_child(inst_sb)

	# 2. Dos Gradas VIP acristaladas con cerchas de acero (recta principal y sector final)
	var p_gs: String = "res://assets_pro/blender_kit/kit_vip_grandstand.glb"
	if ResourceLoader.exists(p_gs):
		var ps_gs := load(p_gs) as PackedScene
		if ps_gs:
			for spot in [[10, -1.0], [int(SAMPLES * 0.88), 1.0]]:
				var idx: int = int(spot[0])
				var side: float = float(spot[1])
				var d: Dictionary = _sig_road_pose(idx)
				var pos: Vector3 = (d["p"] as Vector3) + (d["r"] as Vector3) * (side * (ROAD_WIDTH * 0.5 + 14.0))
				if not _is_clear_of_road(pos, ROAD_WIDTH * 0.5 + 8.0):
					continue
				var inst := ps_gs.instantiate() as Node3D
				inst.position = pos
				inst.rotation.y = float(d["yaw"]) + (PI * 0.5 if side > 0.0 else -PI * 0.5)
				_enable_kit_shadows(inst, true)
				kit_root.add_child(inst)

	# 2b. v18.0.0: Complejo de Boxes y Torre de Control F1 (Blender 5.3 + Cycles AO) frente a la Grada VIP en la recta de salida!
	var p_pad: String = "res://assets_pro/blender_kit/kit_f1_paddock.glb"
	if ResourceLoader.exists(p_pad):
		var ps_pad := load(p_pad) as PackedScene
		if ps_pad:
			var d_pad: Dictionary = _sig_road_pose(10)
			var pos_pad: Vector3 = (d_pad["p"] as Vector3) + (d_pad["r"] as Vector3) * (ROAD_WIDTH * 0.5 + 14.5)
			if _is_clear_of_road(pos_pad, ROAD_WIDTH * 0.5 + 8.0):
				var inst_pad := ps_pad.instantiate() as Node3D
				inst_pad.position = pos_pad
				inst_pad.rotation.y = float(d_pad["yaw"])
				_enable_kit_shadows(inst_pad, true)
				kit_root.add_child(inst_pad)

	# 2c. v24.0.0 ULTRA: Pantalla gigante LED de Telemetría y Clasificación FIA (Blender 5.3 + Cycles AO) junto a la recta principal!
	var p_jmb: String = "res://assets_pro/blender_kit/kit_fia_jumbotron_aaa.glb"
	if ResourceLoader.exists(p_jmb):
		var ps_jmb := load(p_jmb) as PackedScene
		if ps_jmb:
			var idx_j: int = mini(22, SAMPLES - 4)
			var d_j: Dictionary = _sig_road_pose(idx_j)
			var pos_j: Vector3 = (d_j["p"] as Vector3) + (d_j["r"] as Vector3) * (ROAD_WIDTH * 0.5 + 11.5)
			if _is_clear_of_road(pos_j, ROAD_WIDTH * 0.5 + 5.5):
				var inst_j := ps_jmb.instantiate() as Node3D
				inst_j.position = pos_j
				inst_j.rotation.y = float(d_j["yaw"]) - 0.35
				_enable_kit_shadows(inst_j, true, 280.0 if (OS.has_feature("android") or OS.has_feature("web")) else 0.0)
				kit_root.add_child(inst_j)

	# 3. Seis torres altas de reflectores LED de estadio alrededor del circuito
	var p_fl: String = "res://assets_pro/blender_kit/kit_floodlight_tower.glb"
	if ResourceLoader.exists(p_fl):
		var ps_fl := load(p_fl) as PackedScene
		if ps_fl:
			for fi in range(6):
				var idx: int = int(float(SAMPLES) * (0.08 + float(fi) * 0.16)) % SAMPLES
				if is_in_tunnel(_sample_dists[idx]):
					continue
				var side: float = 1.0 if (fi % 2 == 0) else -1.0
				var d: Dictionary = _sig_road_pose(idx)
				var pos: Vector3 = (d["p"] as Vector3) + (d["r"] as Vector3) * (side * (ROAD_WIDTH * 0.5 + 9.5))
				if not _is_clear_of_road(pos, ROAD_WIDTH * 0.5 + 5.0):
					continue
				var inst := ps_fl.instantiate() as Node3D
				inst.position = pos
				inst.rotation.y = float(d["yaw"]) + (PI * 0.5 if side > 0.0 else -PI * 0.5)
				_enable_kit_shadows(inst, false)
				kit_root.add_child(inst)

	# 4. Palmeras fotorrealistas emplumadas con recorte alfa en biomas costeros/tropicales/desierto
	var p_palm: String = "res://assets_pro/blender_kit/kit_palm_tree.glb"
	if is_palm_biome and ResourceLoader.exists(p_palm):
		var ps_p := load(p_palm) as PackedScene
		if ps_p:
			var step_p: int = maxi(10, SAMPLES / 22)
			for idx in range(6, SAMPLES - 6, step_p):
				if is_in_tunnel(_sample_dists[idx]):
					continue
				var d: Dictionary = _sig_road_pose(idx)
				var side: float = 1.0 if ((idx / step_p) % 2 == 0) else -1.0
				var pos: Vector3 = (d["p"] as Vector3) + (d["r"] as Vector3) * (side * (ROAD_WIDTH * 0.5 + 7.2))
				if not _is_clear_of_road(pos, ROAD_WIDTH * 0.5 + 5.0):
					continue
				var inst := ps_p.instantiate() as Node3D
				inst.position = pos + Vector3(0.0, -0.45, 0.0)
				inst.rotation.y = float(idx) * 1.3
				var sc_p: float = 0.85 + float(idx % 4) * 0.12
				inst.scale = Vector3(sc_p, sc_p, sc_p)
				_enable_kit_shadows(inst, true)
				kit_root.add_child(inst)

	# 5. Bloques urbanos reales de artistas (SourceCityToolkit) en pistas urbanas y GP (solo ULTRA/PC para 60 FPS!)
	var allow_city_hero: bool = is_urban_or_gp and (not OS.has_feature("web") or OS.has_feature("ultra_edition"))
	if allow_city_hero:
		var hero_paths: Array[String] = [
			"res://assets_pro/blender_kit/kit_city_hero_a.glb",
			"res://assets_pro/blender_kit/kit_city_hero_b.glb",
		]
		var hero_scenes: Array[PackedScene] = []
		for hp in hero_paths:
			if ResourceLoader.exists(hp):
				var hps := load(hp) as PackedScene
				if hps:
					hero_scenes.append(hps)
		if not hero_scenes.is_empty():
			var step_c: int = maxi(18, SAMPLES / 12)
			var hc: int = 0
			for idx in range(14, SAMPLES - 14, step_c):
				if is_in_tunnel(_sample_dists[idx]):
					continue
				var d: Dictionary = _sig_road_pose(idx)
				var side: float = 1.0 if (hc % 2 == 0) else -1.0
				var pos: Vector3 = (d["p"] as Vector3) + (d["r"] as Vector3) * (side * (ROAD_WIDTH * 0.5 + 34.0))
				if not _is_clear_of_road(pos, ROAD_WIDTH * 0.5 + 24.0):
					continue
				var inst := hero_scenes[hc % hero_scenes.size()].instantiate() as Node3D
				inst.position = pos + Vector3(0.0, -0.5, 0.0)
				inst.rotation.y = float(d["yaw"]) + (0.0 if side > 0.0 else PI)
				_enable_kit_shadows(inst, false, 240.0 if (OS.has_feature("android") or OS.has_feature("web")) else 0.0)
				kit_root.add_child(inst)
				hc += 1

func _build_track_skid_and_grid_decals() -> void:
	# v19.0.0: Calcomanías de asfalto AAA (marcas de frenado de caucho antes de curvas cerradas + cajones de parrilla FIA P1..P8)
	# Todo fusionado en 2 únicos ArrayMesh -> 2 draw calls para todo el circuito = 60 FPS!
	if _sample_points.size() < 24:
		return

	var st_skid := SurfaceTool.new()
	st_skid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skid_tris: int = 0
	var n_pts: int = _sample_points.size()
	for i in range(4, n_pts - 4):
		var p_prev: Vector3 = _sample_points[(i - 2 + n_pts) % n_pts]
		var p_cur: Vector3 = _sample_points[i]
		var p_next: Vector3 = _sample_points[(i + 2) % n_pts]
		var f0: Vector3 = (p_cur - p_prev).normalized()
		var f1: Vector3 = (p_next - p_cur).normalized()
		var turn_dot: float = f0.dot(f1)
		if turn_dot < 0.988:
			var right_v: Vector3 = f0.cross(Vector3.UP).normalized()
			var p_a: Vector3 = p_cur + Vector3(0.0, 0.032, 0.0)
			var p_b: Vector3 = _sample_points[(i + 1) % n_pts] + Vector3(0.0, 0.032, 0.0)
			for wheel_off in [-1.05, 0.65, -0.35, 1.35]:
				var hw: float = 0.22
				var c_a: Vector3 = p_a + right_v * float(wheel_off)
				var c_b: Vector3 = p_b + right_v * float(wheel_off)
				var v0: Vector3 = c_a - right_v * hw
				var v1: Vector3 = c_a + right_v * hw
				var v2: Vector3 = c_b + right_v * hw
				var v3: Vector3 = c_b - right_v * hw
				st_skid.set_normal(Vector3.UP); st_skid.add_vertex(v0)
				st_skid.set_normal(Vector3.UP); st_skid.add_vertex(v1)
				st_skid.set_normal(Vector3.UP); st_skid.add_vertex(v2)
				st_skid.set_normal(Vector3.UP); st_skid.add_vertex(v0)
				st_skid.set_normal(Vector3.UP); st_skid.add_vertex(v2)
				st_skid.set_normal(Vector3.UP); st_skid.add_vertex(v3)
				skid_tris += 2

	if skid_tris > 0:
		var skid_mat := StandardMaterial3D.new()
		skid_mat.albedo_color = Color(0.02, 0.02, 0.025, 0.42)
		skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		skid_mat.roughness = 0.34
		skid_mat.metallic = 0.05
		var skid_mi := MeshInstance3D.new()
		skid_mi.name = "AsphaltBrakingSkidMarks"
		skid_mi.mesh = st_skid.commit()
		skid_mi.material_override = skid_mat
		skid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(skid_mi)

	var st_grid := SurfaceTool.new()
	st_grid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start_d: Dictionary = _sig_road_pose(0)
	var s_p: Vector3 = start_d["p"] as Vector3
	var s_f: Vector3 = (start_d["f"] as Vector3).normalized()
	var s_r: Vector3 = (start_d["r"] as Vector3).normalized()
	var add_quad := func(center: Vector3, half_w: float, half_l: float) -> void:
		var y_off := Vector3(0.0, 0.036, 0.0)
		var q0: Vector3 = center + y_off - s_r * half_w - s_f * half_l
		var q1: Vector3 = center + y_off + s_r * half_w - s_f * half_l
		var q2: Vector3 = center + y_off + s_r * half_w + s_f * half_l
		var q3: Vector3 = center + y_off - s_r * half_w + s_f * half_l
		st_grid.set_normal(Vector3.UP); st_grid.add_vertex(q0)
		st_grid.set_normal(Vector3.UP); st_grid.add_vertex(q1)
		st_grid.set_normal(Vector3.UP); st_grid.add_vertex(q2)
		st_grid.set_normal(Vector3.UP); st_grid.add_vertex(q0)
		st_grid.set_normal(Vector3.UP); st_grid.add_vertex(q2)
		st_grid.set_normal(Vector3.UP); st_grid.add_vertex(q3)

	for slot in range(8):
		var lat: float = -3.2 if (slot % 2 == 0) else 3.2
		var back_dist: float = 5.5 + float(slot) * 5.2
		var slot_c: Vector3 = s_p - s_f * back_dist + s_r * lat
		add_quad.call(slot_c + s_f * 1.4, 1.35, 0.14)
		add_quad.call(slot_c - s_r * 1.25 + s_f * 0.45, 0.12, 0.95)
		add_quad.call(slot_c + s_r * 1.25 + s_f * 0.45, 0.12, 0.95)

	var grid_mat := StandardMaterial3D.new()
	grid_mat.albedo_color = Color(0.92, 0.93, 0.95, 0.82)
	grid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grid_mat.roughness = 0.62
	var grid_mi := MeshInstance3D.new()
	grid_mi.name = "FIAStartingGridPaint"
	grid_mi.mesh = st_grid.commit()
	grid_mi.material_override = grid_mat
	grid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grid_mi)
