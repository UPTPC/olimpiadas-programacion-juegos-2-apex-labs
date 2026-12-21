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

const ROAD_WIDTH: float = 19.0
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
var _shortcut_chevron_mats: Array[StandardMaterial3D] = []
var _beacon_mats: Array[StandardMaterial3D] = []
var _night_emissive_mats: Array[StandardMaterial3D] = []
var _placed_structures: Array[Vector3] = [] # (x, z, footprint_radius) to guarantee ZERO building overlap!
var _road_mat: ShaderMaterial = null
var _ph_props: Dictionary = {}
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

func _spawn_ph_prop(prop_id: String, pos: Vector3, yaw: float, sc: Vector3) -> Node3D:
	var ps: PackedScene = _get_ph_prop(prop_id)
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if not inst:
		return null
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = sc
	_disable_prop_shadows(inst)
	add_child(inst)
	return inst

func _disable_prop_shadows(root_n: Node) -> void:
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			(cur as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for ch in cur.get_children():
			stack.append(ch)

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
	_build_ground_and_water()
	_build_road_and_guardrails()
	_build_racing_line()
	_build_coastal_tunnel()
	_build_start_gantry_and_paddock()
	_build_trackside_scenery()
	_build_living_world()
	_build_coastal_skyline_and_mountains()
	# Disable unnecessary directional shadow casting on all trackside meshes (zero messy road shadows + higher iGPU FPS!)
	_disable_prop_shadows(self)
	# Merge static trackside meshes by material into batched ArrayMeshes (cuts ~2000+ draw calls -> ~40!)
	_batch_static_meshes()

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

	if OS.has_feature("web"):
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

	var pts: Array[Vector3] = []
	if track_id == 1:
		# TRACK 1: NEO DISTRITO · AUTOPISTA — High-Speed Metropolitan Highway!
		track_display_name = "Neo Distrito · Autopista"
		pts = [
			Vector3(   0.0, 0.0,    0.0),
			Vector3(   0.0, 0.0, -210.0),
			Vector3(  60.0, 2.5, -310.0),
			Vector3( 195.0, 5.5, -315.0),
			Vector3( 290.0, 4.0, -210.0),
			Vector3( 290.0, 1.5,   40.0),
			Vector3( 220.0, 0.5,  195.0),
			Vector3(  90.0, 0.0,  220.0),
			Vector3( -15.0, 0.0,  140.0),
		]
	elif track_id == 2:
		# TRACK 2: RIVIERA · CIRCUITO GP — Mediterranean Coastal Street Circuit!
		track_display_name = "Riviera · Circuito GP"
		pts = [
			Vector3(   0.0,  0.0,    0.0),
			Vector3(   0.0,  0.5, -105.0),
			Vector3(  55.0,  5.5, -165.0),
			Vector3(  15.0,  9.5, -230.0),
			Vector3( 115.0, 14.0, -265.0),
			Vector3( 205.0, 14.5, -195.0),
			Vector3( 140.0, 10.5, -110.0),
			Vector3( 225.0,  7.0,  -20.0),
			Vector3( 160.0,  4.0,   75.0),
			Vector3(  80.0,  2.0,   45.0),
			Vector3(  95.0,  1.5,  145.0),
			Vector3(  10.0,  0.2,  140.0),
			Vector3( -25.0,  0.0,   75.0),
		]
	else:
		# TRACK 0: COSTA DORADA · AVENIDA — Iconic Sunlit Coastal Boulevard & Downtown!
		track_display_name = "Costa Dorada · Avenida"
		pts = [
			Vector3(   0.0, 0.0,   0.0),
			Vector3(   0.0, 0.0, -110.0),
			Vector3(  45.0, 3.2, -175.0),
			Vector3( 130.0, 7.2, -180.0),
			Vector3( 195.0, 8.2, -120.0),
			Vector3( 185.0, 5.4,  -30.0),
			Vector3( 125.0, 2.5,   15.0),
			Vector3( 155.0, 4.0,   95.0),
			Vector3( 110.0, 2.2,  160.0),
			Vector3(  20.0, 0.4,  150.0),
			Vector3( -20.0, 0.0,   85.0),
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
	var g_mat := ShaderMaterial.new()
	g_mat.shader = GrassShader
	var gr_col: String = "res://assets_pro/street/grass/Grass004_1K-JPG_Color.jpg"
	var gr_nrm: String = "res://assets_pro/street/grass/Grass004_1K-JPG_NormalGL.jpg"
	var gr_rgh: String = "res://assets_pro/street/grass/Grass004_1K-JPG_Roughness.jpg"
	if ResourceLoader.exists(gr_col) and ResourceLoader.exists(gr_nrm):
		g_mat.set_shader_parameter("tex_albedo", load(gr_col))
		g_mat.set_shader_parameter("tex_normal", load(gr_nrm))
		if ResourceLoader.exists(gr_rgh): g_mat.set_shader_parameter("tex_roughness", load(gr_rgh))
		g_mat.set_shader_parameter("use_pbr_tex", true)
	g_mesh.mesh = g_box
	g_mesh.material_override = g_mat
	g_mesh.position = Vector3(130.0, -0.75, 0.0)
	ground_body.add_child(g_mesh)

	var g_col := CollisionShape3D.new()
	var g_sh := BoxShape3D.new()
	g_sh.size = Vector3(1100.0, 1.0, 1100.0)
	g_col.shape = g_sh
	g_col.position = Vector3(130.0, -0.70, 0.0)
	ground_body.add_child(g_col)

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

	var water := MeshInstance3D.new()
	var wp := PlaneMesh.new()
	wp.size = Vector2(2400.0, 2400.0)
	var wmat := ShaderMaterial.new()
	wmat.shader = OceanShader
	water.mesh = wp
	water.material_override = wmat
	water.position = Vector3(-1620.0, -0.45, 0.0)
	add_child(water)

# ============================================================
# 3D ELEVATED ASPHALT RIBBON, VIADUCT EMBANKMENTS & PUARDRAILS
# ============================================================
func _build_road_and_guardrails() -> void:
	var st_road := SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)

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

	for i in range(SAMPLES):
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

		# Road surface quad following 3D elevation (raised cleanly +0.04m above ground to eliminate Z-fighting!)
		var bl: Vector3 = p0 - r0 * half_w + Vector3(0, 0.04, 0)
		var br: Vector3 = p0 + r0 * half_w + Vector3(0, 0.04, 0)
		var tl: Vector3 = p1 - r1 * half_w + Vector3(0, 0.04, 0)
		var tr: Vector3 = p1 + r1 * half_w + Vector3(0, 0.04, 0)

		st_road.set_normal(n0); st_road.set_uv(Vector2(0.0, d0)); st_road.add_vertex(bl)
		st_road.set_normal(n1); st_road.set_uv(Vector2(0.0, d1)); st_road.add_vertex(tl)
		st_road.set_normal(n1); st_road.set_uv(Vector2(1.0, d1)); st_road.add_vertex(tr)

		st_road.set_normal(n0); st_road.set_uv(Vector2(0.0, d0)); st_road.add_vertex(bl)
		st_road.set_normal(n1); st_road.set_uv(Vector2(1.0, d1)); st_road.add_vertex(tr)
		st_road.set_normal(n0); st_road.set_uv(Vector2(1.0, d0)); st_road.add_vertex(br)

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

	st_road.generate_tangents()
	var road_mi := MeshInstance3D.new()
	road_mi.name = "AsphaltRoad"
	road_mi.mesh = st_road.commit()
	var road_mat := ShaderMaterial.new()
	road_mat.shader = AsphaltShader
	_road_mat = road_mat
	# Bind clean smooth urban Brooklyn Asphalt012 PBR (zero speckled gravel dots!)
	var p_col: String = "res://assets_pro/brooklyn/asphalt/Asphalt012_1K-JPG_Color.jpg"
	var p_nrm: String = "res://assets_pro/brooklyn/asphalt/Asphalt012_1K-JPG_NormalGL.jpg"
	var p_rgh: String = "res://assets_pro/brooklyn/asphalt/Asphalt012_1K-JPG_Roughness.jpg"
	if not ResourceLoader.exists(p_col):
		p_col = "res://assets_pro/asphalt_2k/Asphalt025C_2K-JPG_Color.jpg"
		p_nrm = "res://assets_pro/asphalt_2k/Asphalt025C_2K-JPG_NormalGL.jpg"
		p_rgh = "res://assets_pro/asphalt_2k/Asphalt025C_2K-JPG_Roughness.jpg"
	if ResourceLoader.exists(p_col) and ResourceLoader.exists(p_nrm) and ResourceLoader.exists(p_rgh):
		road_mat.set_shader_parameter("tex_albedo", load(p_col))
		road_mat.set_shader_parameter("tex_normal", load(p_nrm))
		road_mat.set_shader_parameter("tex_roughness", load(p_rgh))
		road_mat.set_shader_parameter("use_pbr_tex", true)
	var sw_col_p: String = "res://assets_pro/street/sidewalk/Concrete034_1K-JPG_Color.jpg"
	if ResourceLoader.exists(sw_col_p):
		road_mat.set_shader_parameter("tex_sidewalk", load(sw_col_p))
		road_mat.set_shader_parameter("use_sidewalk_tex", true)
	road_mi.material_override = road_mat
	add_child(road_mi)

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
	var curb_mat: StandardMaterial3D = _make_triplanar_pbr("res://assets_pro/street/sidewalk/Concrete034_1K-JPG", Color(0.74, 0.74, 0.72), 0.38, 0.86)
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
	var tun_conc: StandardMaterial3D = _make_triplanar_pbr("res://assets_pro/brooklyn/concrete/Concrete031_1K-JPG", Color(0.54, 0.54, 0.56), 0.24, 0.86)
	var tun_rock: StandardMaterial3D = _make_triplanar_pbr("res://assets_pro/mountains/rock/Rock030_2K-JPG", Color(0.74, 0.74, 0.72), 0.14, 0.94)

	var led_warm := StandardMaterial3D.new()
	led_warm.albedo_color = Color(1.0, 0.92, 0.72)
	led_warm.emission_enabled = true
	led_warm.emission = Color(1.0, 0.88, 0.62)
	led_warm.emission_energy_multiplier = 3.2

	# Place tunnel along the fast elevated bend (0.35..0.45 — 100% clear of Shortcut 1!)
	var span_w: float = ROAD_WIDTH + 3.4
	var tun_h: float = 8.4
	var t_start: int = int(SAMPLES * 0.35)
	var t_end: int = int(SAMPLES * 0.45)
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

	# Sleek high urban street-race gantry so it never blocks the skyline, gas station, or truss bridge!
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
		sph.radius = 0.24
		sph.height = 0.48
		sph.radial_segments = 10
		sph.rings = 6
		sph.material = l_mat
		lamp.mesh = sph
		lamp.position = Vector3(-2.4 + float(i) * 1.6, 10.1, -0.38)
		gantry.add_child(lamp)

	# Replace toy grandstands/paddock with authentic Apex Velocity downtown corridor!
	# Right side: Iconic glowing blue/red Pas Station + dark brick downtown blocks with LED Billboards!
	_add_gas_station(start_p + right * 20.5 + fwd * 30.0, yaw)
	_add_downtown_block(start_p + right * 24.0 + fwd * 76.0, Vector3(22.0, 26.0, 32.0), Color(0.18, 0.11, 0.10), Color(0.08, 0.12, 0.18), "APEX MOTORSPORT", Color(0.86, 0.14, 0.16), -right)
	_add_downtown_block(start_p + right * 24.0 - fwd * 18.0, Vector3(20.0, 34.0, 28.0), Color(0.12, 0.15, 0.20), Color(0.07, 0.12, 0.20), "", Color.WHITE, -right)

	# Left side: Dark steel & brick downtown blocks with LED Billboards + lush urban trees
	_add_downtown_block(start_p - right * 24.0 + fwd * 22.0, Vector3(22.0, 38.0, 34.0), Color(0.11, 0.14, 0.19), Color(0.07, 0.12, 0.20), "TURBO LABS PT", Color(0.18, 0.72, 0.96), right)
	_add_downtown_block(start_p - right * 24.0 + fwd * 72.0, Vector3(22.0, 48.0, 32.0), Color(0.10, 0.13, 0.18), Color(0.08, 0.14, 0.22), "COSTA DORADA", Color(0.95, 0.66, 0.18), right)
	_add_downtown_block(start_p - right * 24.0 - fwd * 24.0, Vector3(20.0, 28.0, 28.0), Color(0.17, 0.11, 0.10), Color(0.08, 0.12, 0.18), "", Color.WHITE, right)

	# 3D Raised Urban Concrete Sidewalks along both sides of the main boulevard!
	_add_raised_sidewalks(start_p, fwd, right, yaw)

	# Working Urban Traffic Lights at boulevard intersections!
	_add_traffic_light(start_p + right * 11.6 + fwd * 18.0, -right, fwd)
	_add_traffic_light(start_p - right * 11.6 + fwd * 64.0, right, fwd)

	# Spanning ahead: Industrial Steel Truss Railway Overpass Bridge (exact Apex Velocity silhouette!)
	_add_steel_truss_bridge(start_p + fwd * 54.0, yaw)

	# Warm amber urban streetlamps along both sides of the main boulevard (leaner count on WebGL2)
	var lamp_range: Array = [-1, 1, 3] if OS.has_feature("web") else [-1, 0, 1, 2, 3, 4]
	for li in lamp_range:
		var z_off: float = float(li) * 24.0
		_add_streetlamp(start_p - right * 11.4 + fwd * z_off, right, li % 2 == 0)
		_add_streetlamp(start_p + right * 11.4 + fwd * z_off, -right, li % 2 == 1)

	# Dense leafy urban street trees framing the gas station & boulevard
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

func _add_paddock_complex(pos: Vector3, yaw: float) -> void:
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

func _add_traffic_light(pos: Vector3, arm_dir: Vector3, road_fwd: Vector3, street_name: String = "OAKWOOD AVE") -> void:
	# Hyper-Realistic American MUTCD Cantilever Traffic Signal Assembly:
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
	# On WebGL2, load only 3 crisp illuminated urban facade packs (Color + Emission) to keep VRAM tiny (~25 MB vs ~200 MB)!
	_real_bldg_mats.clear()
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
		if ResourceLoader.exists(p_col) and (is_web_tex or ResourceLoader.exists(p_nrm)):
			var sm := ShaderMaterial.new()
			sm.shader = BuildingShader
			sm.set_shader_parameter("use_pbr_tex", true)
			var is_mob_web: bool = is_web_tex and (OS.has_feature("web_android") or OS.has_feature("web_ios") or DisplayServer.is_touchscreen_available())
			var has_detail: bool = (not is_mob_web) and ResourceLoader.exists(p_nrm)
			sm.set_shader_parameter("has_pbr_detail", has_detail)
			sm.set_shader_parameter("tile_size", float(pk[1]))
			sm.set_shader_parameter("tex_albedo", load(p_col))
			if has_detail: sm.set_shader_parameter("tex_normal", load(p_nrm))
			if not is_mob_web and ResourceLoader.exists(p_rgh): sm.set_shader_parameter("tex_roughness", load(p_rgh))
			if not is_mob_web and ResourceLoader.exists(p_met): sm.set_shader_parameter("tex_metalness", load(p_met))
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

func _add_downtown_block(pos: Vector3, sz: Vector3, wall_c: Color, glass_c: Color, billboard_txt: String = "", bb_col: Color = Color.WHITE, face_dir: Vector3 = Vector3.RIGHT, yaw: float = 0.0) -> void:
	var bmat: ShaderMaterial = _get_next_building_mat(wall_c, glass_c)
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	_register_structure(pos, maxf(sz.x, sz.z) * 0.55)

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = wall_c.darkened(0.25)
	trim_mat.metallic = 0.42
	trim_mat.roughness = 0.42

	var shop_glow := StandardMaterial3D.new()
	shop_glow.albedo_color = Color(0.14, 0.16, 0.20)
	shop_glow.metallic = 0.65
	shop_glow.roughness = 0.08
	shop_glow.emission_enabled = true
	shop_glow.emission = Color(0.85, 0.60, 0.32)
	shop_glow.emission_energy_multiplier = 0.45

	# 1. Pround-oloor Architectural Lobby Podium (extends downward -8m so elevated streets never float!)
	_h_box(root, Vector3(0.0, -1.5, 0.0), Vector3(sz.x + 1.4, 13.0, sz.z + 1.4), trim_mat)
	_h_box(root, Vector3(0.0, 2.2, 0.0), Vector3(sz.x + 1.55, 3.0, sz.z - 2.4), shop_glow)

	# 2. Main Architectural Tower Shaft (2-mesh lean skyscraper on WebGL2 -> 6x fewer draw calls!)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = bmat
	mi.position = Vector3(0.0, sz.y * 0.5 - 0.5, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if OS.has_feature("web") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi)

	if OS.has_feature("web"):
		_h_box(root, Vector3(0.0, sz.y - 0.4, 0.0), Vector3(sz.x + 1.2, 1.1, sz.z + 1.2), trim_mat)
		return

	# 3. 3D Projecting Corner Pilasters & Mid-Tower Horizontal Ledge Band
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			_h_box(root, Vector3(float(cx) * (sz.x * 0.5), sz.y * 0.5 - 0.5, float(cz) * (sz.z * 0.5)), Vector3(1.1, sz.y, 1.1), trim_mat)
	_h_box(root, Vector3(0.0, sz.y * 0.52, 0.0), Vector3(sz.x + 0.9, 0.75, sz.z + 0.9), trim_mat)

	# 4. Unique Architectural Rooftop Silhouette (4 distinct styles so NO two buildings look identical!)
	var b_style: int = int(absf(pos.x + pos.z)) % 4
	_h_box(root, Vector3(0.0, sz.y - 0.4, 0.0), Vector3(sz.x + 1.3, 1.2, sz.z + 1.3), trim_mat)

	if b_style == 0:
		var tier2 := MeshInstance3D.new()
		var t2m := BoxMesh.new()
		t2m.size = Vector3(sz.x * 0.66, 8.5, sz.z * 0.66)
		tier2.mesh = t2m
		tier2.material_override = bmat
		tier2.position = Vector3(0.0, sz.y + 4.0, 0.0)
		tier2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(tier2)
	elif b_style == 1:
		for tx in [-0.26, 0.26]:
			_h_box(root, Vector3(sz.x * float(tx), sz.y + 3.0, 0.0), Vector3(sz.x * 0.34, 6.2, sz.z * 0.55), trim_mat)
	elif b_style == 2:
		var wt := MeshInstance3D.new()
		var wtc := CylinderMesh.new()
		wtc.top_radius = 2.0; wtc.bottom_radius = 2.0; wtc.height = 4.2; wtc.radial_segments = 10
		wtc.material = _house_door_mat if _house_door_mat else trim_mat
		wt.mesh = wtc
		wt.position = Vector3(sz.x * 0.22, sz.y + 3.2, 0.0)
		wt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(wt)
	else:
		_h_box(root, Vector3(0.0, sz.y + 2.2, 0.0), Vector3(sz.x * 0.58, 4.8, sz.z * 0.58), trim_mat)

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

func _add_streetlamp(pos: Vector3, inward_dir: Vector3, with_light: bool) -> void:
	_lamp_toggle += 1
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

func _add_urban_leafy_tree(pos: Vector3) -> void:
	# Auto-loads a real 3D tree (.glb) if placed in assets_pro/tree_real.glb; otherwise builds a branched organic tree!
	if ResourceLoader.exists("res://assets_pro/tree_real.glb"):
		var packed := load("res://assets_pro/tree_real.glb") as PackedScene
		if packed:
			var t_inst := packed.instantiate() as Node3D
			if t_inst:
				t_inst.position = pos
				add_child(t_inst)
				return

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.16, 0.13, 0.10)
	trunk_mat.roughness = 0.92

	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.07, 0.14, 0.08)
	leaf_mat.roughness = 0.88

	var trunk := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.14; tc.bottom_radius = 0.28; tc.height = 5.4; tc.radial_segments = 7
	tc.material = trunk_mat
	trunk.mesh = tc
	trunk.position = pos + Vector3(0, 2.7, 0)
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trunk)

	# 3 Angled organic main branches supporting layered foliage clusters
	var b_specs: Array = [
		[Vector3(-1.1, 4.8, 0.6), Vector3(14, 0, 28), 1.9],
		[Vector3( 1.2, 5.1, -0.5), Vector3(-12, 0, -26), 2.1],
		[Vector3( 0.2, 6.2, 0.3), Vector3(8, 0, -6), 2.3],
	]
	for bs in b_specs:
		var br := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.07; bc.bottom_radius = 0.12; bc.height = 2.6; bc.radial_segments = 6
		bc.material = trunk_mat
		br.mesh = bc
		br.position = pos + (bs[0] as Vector3) * 0.72 + Vector3(0, 1.0, 0)
		br.rotation_degrees = bs[1] as Vector3
		br.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(br)

		var cr := MeshInstance3D.new()
		var sp := SphereMesh.new()
		var rad: float = float(bs[2])
		sp.radius = rad; sp.height = rad * 1.45; sp.radial_segments = 10; sp.rings = 6
		sp.material = leaf_mat
		cr.mesh = sp
		cr.position = pos + (bs[0] as Vector3) + Vector3(0, 1.2, 0)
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
	# Industrial Steel Truss Railway Overpass Bridge (signature Apex Velocity street skyline!)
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

func _add_grandstand(pos: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)

	var conc := StandardMaterial3D.new()
	conc.albedo_color = Color(0.82, 0.83, 0.84)
	conc.roughness = 0.85

	var seat_red := StandardMaterial3D.new()
	seat_red.albedo_color = Color(0.82, 0.12, 0.10)
	seat_red.roughness = 0.55

	var seat_blue := StandardMaterial3D.new()
	seat_blue.albedo_color = Color(0.12, 0.34, 0.72)
	seat_blue.roughness = 0.55

	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.94, 0.95, 0.96)
	roof_mat.metallic = 0.25
	roof_mat.roughness = 0.32

	for step_i in range(5):
		var tier := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(38.0, 1.05, 2.0)
		bm.material = conc if step_i == 0 else (seat_red if step_i % 2 == 1 else seat_blue)
		tier.mesh = bm
		tier.position = Vector3(0.0, 0.55 + float(step_i) * 1.05, float(step_i) * 1.65)
		root.add_child(tier)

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

	# Official PP Sector 1 (31%) & Sector 2 (66%) Overhead Timing Pantries!
	_add_sector_gantry(int(SAMPLES * 0.31), "SECTOR 1  ·  CRONO PP", Color(0.18, 0.92, 0.48))
	_add_sector_gantry(int(SAMPLES * 0.66), "SECTOR 2  ·  CRONO PP", Color(0.76, 0.28, 1.0))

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
	else:
		# RIVIERA · CIRCUITO PP: Warm Riviera cream, limestone & terracotta
		urban_palettes = [
			[Color(0.38, 0.34, 0.28), Color(0.12, 0.18, 0.24)],
			[Color(0.40, 0.28, 0.22), Color(0.10, 0.16, 0.22)],
			[Color(0.34, 0.32, 0.29), Color(0.14, 0.20, 0.26)],
		]
	var b_step: int = 11 if OS.has_feature("web") else 7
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
			h_pos.y = p_u.y
			if _is_near_shortcut(h_pos, 13.5):
				continue
			var c_d: float = curve.get_closest_offset(h_pos)
			if curve.sample_baked(c_d).distance_to(h_pos) > ROAD_WIDTH * 0.5 + 7.2:
				var face_road_yaw: float = atan2(-r_u.x * side_f, -r_u.z * side_f)
				var lot_k: int = absi(i + int(s + 2)) % 5
				if track_id == 1 or OS.has_feature("web"):
					# Sleek illuminated high-rises & mid-rises (3 draw calls each vs ~45 boxes per brownstone!)
					var b_pos_t: Vector3 = p_u + r_u * (ROAD_WIDTH * 0.5 + 14.5) * side_f
					b_pos_t.y = p_u.y
					if not _has_structure_overlap(b_pos_t, 11.5) and curve.sample_baked(curve.get_closest_offset(b_pos_t)).distance_to(b_pos_t) > ROAD_WIDTH * 0.5 + 10.5:
						var pal_t: Array = urban_palettes[(i + int(s + 2)) % urban_palettes.size()]
						var bh_min: float = 34.0 if track_id == 1 else 18.0
						var bh_max: float = 76.0 if track_id == 1 else 46.0
						_add_downtown_block(b_pos_t, Vector3(randf_range(15.0, 19.0), randf_range(bh_min, bh_max), randf_range(15.0, 19.0)), pal_t[0] as Color, pal_t[1] as Color, "", Color.WHITE, Vector3.RIGHT, face_road_yaw)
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
				elif lot_k == 0 or lot_k == 1 or lot_k == 2:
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
					b_pos.y = p_u.y
					if not _is_near_shortcut(b_pos, 17.0) and not _has_structure_overlap(b_pos, 12.2) and curve.sample_baked(curve.get_closest_offset(b_pos)).distance_to(b_pos) > ROAD_WIDTH * 0.5 + 12.0:
						var pal: Array = urban_palettes[(i + int(s + 2)) % urban_palettes.size()]
						_add_downtown_block(b_pos, Vector3(randf_range(16.0, 20.0), randf_range(28.0, 64.0), randf_range(16.0, 20.0)), pal[0] as Color, pal[1] as Color, "", Color.WHITE, Vector3.RIGHT, face_road_yaw)
		# Curbside micro-props (skipped on WebGL2 to save ~180 draw calls while keeping landmarks & streetlamps!)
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
			bm.material = chev_red if (i / 6) % 2 == 0 else chev_white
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

			# Low-poly roadside foliage shrubs & coastal boulders (batches cleanly into 1 draw call!)
			if i % 18 == 0:
				var sh_pos: Vector3 = p + right * (ROAD_WIDTH * 0.5 + 4.8) * (-turn_side)
				if _shared_shrub_mat == null:
					_shared_shrub_mat = StandardMaterial3D.new()
					_shared_shrub_mat.albedo_color = Color(0.14, 0.34, 0.14)
					_shared_shrub_mat.roughness = 0.86
				var sh := MeshInstance3D.new()
				var shm := SphereMesh.new()
				var s_rad: float = randf_range(0.95, 1.45)
				shm.radius = s_rad; shm.height = s_rad * 1.4; shm.radial_segments = 8; shm.rings = 4; shm.material = _shared_shrub_mat
				sh.mesh = shm
				sh.position = sh_pos + Vector3(0.0, s_rad * 0.5, 0.0)
				add_child(sh)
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

	var t_step: int = 26 if OS.has_feature("web") else 16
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
					_add_palm_tree(tree_pos, trunk_mat, palm_leaf) # Miami: Iconic coastal palms!
				elif track_id == 2:
					_add_cypress_tree(tree_pos, trunk_mat, cypress_leaf) # Monaco: European coastal trees!
				else:
					if (i + int(s + 2)) % 2 == 0:
						_add_cypress_tree(tree_pos, trunk_mat, cypress_leaf)
					else:
						_add_palm_tree(tree_pos, trunk_mat, palm_leaf)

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

func _add_neighborhood_house(pos: Vector3, yaw: float, seed_i: int) -> void:
	# 5 Completely Distinct Hyper-Realistic American Suburban House Styles!
	# (0=Colonial Clapboard, 1=California Ranch, 2=Craftsman Brick, 3=Modern US Villa, 4=Cape Cod Dormer)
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

func _add_brooklyn_brownstone(pos: Vector3, yaw: float, seed_i: int) -> void:
	# Authentic Pritty Brooklyn / NYC Brick Tenement, Brownstone Walk-Up & Corner Bodega!
	# oeatures: Real aged Bricks051 PBR, Concrete031 lintels/parapet, Black Iron oire Escapes
	# with diagonal ladders, Corner Bodega / Deli Awnings & glowing storefronts, Brownstone Stoops!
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
	# Authentic NYC / Brooklyn Plass & Steel Transit Bus Shelter with Illuminated City Ad Box!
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
	# Aggressive Smart LOD Culling for 60+ FPS: tiny micro-details cull at 90m, medium props at 145m!
	var max_dim: float = maxf(sz.x, maxf(sz.y, sz.z))
	if max_dim < 2.6:
		mi.visibility_range_end = 90.0
		mi.visibility_range_end_margin = 14.0
	elif max_dim < 5.2:
		mi.visibility_range_end = 145.0
		mi.visibility_range_end_margin = 18.0
	parent.add_child(mi)

func _add_braking_board(pos: Vector3, fwd: Vector3, label_txt: String, board_mat: Material) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	root.look_at(pos - Vector3(fwd.x, 0.0, fwd.z), Vector3.UP)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 1.1, 0.14)
	bm.material = board_mat
	mi.mesh = bm
	root.add_child(mi)

	var lbl := Label3D.new()
	lbl.text = label_txt
	lbl.font_size = 56
	lbl.modulate = Color(0.10, 0.10, 0.12)
	lbl.position = Vector3(0.0, 0.0, 0.09)
	root.add_child(lbl)

func _add_tire_stack(pos: Vector3, mat: Material) -> void:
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

func _add_sponsor_arch(pos: Vector3, fwd: Vector3, accent_mat: Material, frame_mat: Material) -> void:
	var arch := Node3D.new()
	arch.position = pos
	arch.rotation.y = atan2(fwd.x, fwd.z)
	add_child(arch)

	var half_span: float = ROAD_WIDTH * 0.5 + 2.2
	for s in [-1.0, 1.0]:
		var pil := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.75, 8.2, 0.75)
		pm.material = frame_mat
		pil.mesh = pm
		pil.position = Vector3(float(s) * half_span, 4.1, 0.0)
		arch.add_child(pil)

	var top_bar := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(half_span * 2.0 + 0.9, 1.45, 0.9)
	tm.material = accent_mat
	top_bar.mesh = tm
	top_bar.position = Vector3(0.0, 8.2, 0.0)
	arch.add_child(top_bar)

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
		# Paint 54 overlapping organic oak/maple leaf clusters with natural sun/shadow depth!
		var rng := RandomNumberGenerator.new()
		rng.seed = 202607
		for _li in range(54):
			var lx: float = 64.0 + rng.randf_range(-40.0, 40.0)
			var ly: float = 64.0 + rng.randf_range(-40.0, 40.0)
			if Vector2(lx - 64.0, ly - 64.0).length() > 44.0:
				continue
			var r_leaf: float = rng.randf_range(9.0, 17.0)
			var tone: float = rng.randf_range(0.68, 1.24)
			var col := Color(0.13 * tone, 0.31 * tone, 0.10 * tone, 1.0)
			var x0: int = maxi(0, int(lx - r_leaf))
			var x1: int = mini(127, int(lx + r_leaf))
			var y0: int = maxi(0, int(ly - r_leaf))
			var y1: int = mini(127, int(ly + r_leaf))
			for py in range(y0, y1 + 1):
				for px in range(x0, x1 + 1):
					var d2: float = (float(px) - lx) * (float(px) - lx) + (float(py) - ly) * (float(py) - ly)
					if d2 <= r_leaf * r_leaf:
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

	# 2. 3 Luxury Mediterranean Yachts gliding across the bay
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

	# High-Resolution Sculpted Multi-Layered Mountain Range with Real Downloaded 2K Rock030 PBR!
	var mtn_mat: StandardMaterial3D = _make_triplanar_pbr(
		"res://assets_pro/mountains/rock/Rock030_2K-JPG",
		Color(0.76, 0.78, 0.82), 0.032, 0.92
	)
	mtn_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var st_mtn := SurfaceTool.new()
	st_mtn.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_mtn.set_smooth_group(0)
	var segs: int = 144
	var inner_r: float = 395.0
	var mid_r: float = 520.0
	var outer_r: float = 690.0
	for si in range(segs):
		var a0: float = (float(si) / float(segs)) * TAU
		var a1: float = (float(si + 1) / float(segs)) * TAU
		var west0: float = clampf((cos(a0) + 0.38) * 0.92, 0.0, 1.0)
		var west1: float = clampf((cos(a1) + 0.38) * 0.92, 0.0, 1.0)
		var m0: float = (26.0 + sin(a0 * 7.0) * 14.0 + cos(a0 * 15.0) * 8.0) * west0
		var m1: float = (26.0 + sin(a1 * 7.0) * 14.0 + cos(a1 * 15.0) * 8.0) * west1
		var h0: float = (62.0 + sin(a0 * 5.0) * 28.0 + cos(a0 * 11.0 + 1.2) * 18.0 + sin(a0 * 23.0) * 9.0) * west0
		var h1: float = (62.0 + sin(a1 * 5.0) * 28.0 + cos(a1 * 11.0 + 1.2) * 18.0 + sin(a1 * 23.0) * 9.0) * west1

		var b0 := Vector3(110.0 + cos(a0) * inner_r, -4.0, sin(a0) * inner_r)
		var b1 := Vector3(110.0 + cos(a1) * inner_r, -4.0, sin(a1) * inner_r)
		var p0 := Vector3(110.0 + cos(a0) * mid_r, m0, sin(a0) * mid_r)
		var p1 := Vector3(110.0 + cos(a1) * mid_r, m1, sin(a1) * mid_r)
		var t0 := Vector3(110.0 + cos(a0) * outer_r, h0, sin(a0) * outer_r)
		var t1 := Vector3(110.0 + cos(a1) * outer_r, h1, sin(a1) * outer_r)

		# ooothill slope + towering rocky mountain face
		st_mtn.add_vertex(b0); st_mtn.add_vertex(p0); st_mtn.add_vertex(p1)
		st_mtn.add_vertex(b0); st_mtn.add_vertex(p1); st_mtn.add_vertex(b1)
		st_mtn.add_vertex(p0); st_mtn.add_vertex(t0); st_mtn.add_vertex(t1)
		st_mtn.add_vertex(p0); st_mtn.add_vertex(t1); st_mtn.add_vertex(p1)

	st_mtn.generate_normals()
	var mtn_mi := MeshInstance3D.new()
	mtn_mi.name = "MountainHorizonRidge"
	mtn_mi.mesh = st_mtn.commit()
	mtn_mi.material_override = mtn_mat
	mtn_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mtn_mi)

	# Distant Manhattan / Brooklyn Metropolitan Skyline Ring (16 lean towers on WebGL2 -> -48 draw calls!)
	var sky_n: int = 16 if OS.has_feature("web") else 32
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

	var buckets: Dictionary = {} # key -> { "mat": StandardMaterial3D, "items": Array[Dictionary] }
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
					var key: String = _std_mat_batch_key(sm, anim_mats.has(sm.get_instance_id()))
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
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var added: int = 0
		for it in items:
			var mi: MeshInstance3D = it["mi"] as MeshInstance3D
			var xf_i: Transform3D = it["xf"] as Transform3D
			if mi.mesh:
				st.append_from(mi.mesh, 0, xf_i)
				added += 1
		if added < 2:
			continue
		var merged: ArrayMesh = st.commit()
		merged.surface_set_material(0, sm)
		var bmi := MeshInstance3D.new()
		bmi.mesh = merged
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
