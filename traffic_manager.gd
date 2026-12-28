extends Node3D
class_name TrafficAndSpeedTraps
## Apex Velocity Street Mechanics:
##   - 6 Realistic Sculpted Urban Traffic Coupes cruising along the outer lanes
##   - "NEAR MISS" (CASI CHOQUE) detection when weaving past traffic at >150 km/h -> +$250 & +20% NITRO!
##   - 2 Roadside Speed Traps (RADAR DE VELOCIDAD) that clock your top speed & award cash!

const SupercarBuilder = preload("res://supercar_mesh.gd")
const RealCarMaker = preload("res://real_car_factory.gd")

signal near_miss_triggered(bonus_cash: int, nitro_gain: float)
signal speed_trap_triggered(kmh: int, bonus_cash: int)

var track_ref: Node3D = null
var player_ref: Node3D = null
var active: bool = false

var _traffic: Array[Dictionary] = []
var _speed_traps: Array[Dictionary] = []

func setup(track: Node3D, player: Node3D) -> void:
	track_ref = track
	player_ref = player
	_spawn_traffic()
	_spawn_speed_traps()

func _spawn_traffic() -> void:
	if not track_ref:
		return
	var t_len: float = float(track_ref.track_length)
	var colors: Array[Color] = [
		Color(0.24, 0.26, 0.30),
		Color(0.55, 0.56, 0.58),
		Color(0.16, 0.22, 0.32),
		Color(0.38, 0.14, 0.14),
		Color(0.18, 0.24, 0.20),
		Color(0.45, 0.42, 0.36),
	]
	var traffic_count: int = 3 if (OS.has_feature("web") or OS.has_feature("android")) else 5
	for i in range(traffic_count):
		var built: Dictionary = _build_civilian_sedan(colors[i % colors.size()], i % 3)
		var car: Node3D = built["root"] as Node3D
		car.add_to_group("traffic_car")
		add_child(car)
		var d: float = fposmod(115.0 + float(i) * (t_len / float(traffic_count)), t_len)
		var lane: float = -4.2 if i % 2 == 0 else 4.2
		var spd: float = randf_range(24.0, 34.0)
		var entry: Dictionary = {
			"node": car,
			"wheels": built["wheels"],
			"sig_l": built.get("sig_l", null),
			"sig_r": built.get("sig_r", null),
			"dist": d,
			"lane": lane,
			"target_lane": lane,
			"lane_cd": randf_range(5.0, 11.0),
			"speed": spd,
			"cooldown": 0.0,
		}
		_traffic.append(entry)
		_place_traffic_car(entry)

func _build_civilian_sedan(col: Color, style_idx: int = 0) -> Dictionary:
	# Use lightweight sculpted supercar (~1.8k tris vs ~250k GLB) for civilian traffic on all platforms (saves ~1.2M tris & ~600 draw calls!)
	var root := Node3D.new()
	var parts: Dictionary = SupercarBuilder.build_supercar(root, col, false, style_idx % 3, false, true)
	# Amber Left/Right Turn-Signal Blinker LEDs for realistic urban lane changes!
	var sig_l_mat := StandardMaterial3D.new()
	sig_l_mat.albedo_color = Color(1.0, 0.62, 0.05); sig_l_mat.emission_enabled = true; sig_l_mat.emission = Color(1.0, 0.58, 0.04); sig_l_mat.emission_energy_multiplier = 0.0
	var sig_r_mat := StandardMaterial3D.new()
	sig_r_mat.albedo_color = Color(1.0, 0.62, 0.05); sig_r_mat.emission_enabled = true; sig_r_mat.emission = Color(1.0, 0.58, 0.04); sig_r_mat.emission_energy_multiplier = 0.0
	_add_mesh(root, Vector3(-0.82, 0.68,  2.26), Vector3(0.16, 0.08, 0.06), sig_l_mat)
	_add_mesh(root, Vector3(-0.82, 0.62, -2.26), Vector3(0.16, 0.08, 0.06), sig_l_mat)
	_add_mesh(root, Vector3( 0.82, 0.68,  2.26), Vector3(0.16, 0.08, 0.06), sig_r_mat)
	_add_mesh(root, Vector3( 0.82, 0.62, -2.26), Vector3(0.16, 0.08, 0.06), sig_r_mat)
	return {"root": root, "wheels": parts["wheels"], "sig_l": sig_l_mat, "sig_r": sig_r_mat}

func _add_mesh(p: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)

func _spawn_speed_traps() -> void:
	if not track_ref:
		return
	var t_len: float = float(track_ref.track_length)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.16, 0.18, 0.22)
	pole_mat.metallic = 0.7

	var flash_mat := StandardMaterial3D.new()
	flash_mat.albedo_color = Color(0.24, 0.90, 1.0)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color(0.20, 0.86, 1.0)
	flash_mat.emission_energy_multiplier = 3.5

	for frac in [0.10, 0.56]:
		var d: float = t_len * float(frac)
		var pos: Vector3 = track_ref.get_point_at(d)
		var fwd: Vector3 = track_ref.get_flat_forward_at(d)
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()

		var post := Node3D.new()
		post.position = pos + right * (float(track_ref.ROAD_WIDTH) * 0.5 + 2.0)
		add_child(post)
		post.look_at(post.global_position - fwd, Vector3.UP)

		_add_mesh(post, Vector3(0, 2.2, 0), Vector3(0.28, 4.4, 0.28), pole_mat)
		# Real Poly Haven Blender 3D Security/Radar Camera atop Speed Trap Pole!
		if ResourceLoader.exists("res://assets_pro/props/security_camera_01/security_camera_01_1k.gltf"):
			var cam_ps := load("res://assets_pro/props/security_camera_01/security_camera_01_1k.gltf") as PackedScene
			if cam_ps:
				var ci := cam_ps.instantiate() as Node3D
				if ci:
					ci.position = Vector3(0.0, 4.25, 0.12)
					ci.scale = Vector3(3.2, 3.2, 3.2)
					post.add_child(ci)
		_add_mesh(post, Vector3(0, 4.45, 0.28), Vector3(0.32, 0.14, 0.14), flash_mat)

		_speed_traps.append({
			"pos": pos,
			"cooldown": 0.0,
		})

func _place_traffic_car(entry: Dictionary) -> void:
	var d: float = float(entry["dist"])
	var lane: float = float(entry["lane"])
	var p: Vector3 = track_ref.get_point_at(d)
	var f: Vector3 = track_ref.get_forward_at(d)
	var f_flat: Vector3 = Vector3(f.x, 0.0, f.z).normalized()
	if f_flat.length_squared() < 0.001:
		f_flat = Vector3(0, 0, -1)
	var r: Vector3 = f_flat.cross(Vector3.UP).normalized()
	var node: Node3D = entry["node"] as Node3D
	node.global_position = p + r * lane + Vector3(0, 0.042, 0)
	node.look_at(node.global_position + f, Vector3.UP)

func _process(delta: float) -> void:
	if not active or not track_ref or not player_ref:
		return
	if OS.has_feature("web") or OS.has_feature("android"):
		var t_acc: float = float(get_meta("_web_tr_acc", 0.0)) + delta
		if t_acc < 0.033:
			set_meta("_web_tr_acc", t_acc)
			return
		set_meta("_web_tr_acc", 0.0)
		delta = t_acc

	var t_len: float = float(track_ref.track_length)
	var p_pos: Vector3 = player_ref.global_position
	var p_kmh: int = player_ref.get_speed_kmh() if player_ref.has_method("get_speed_kmh") else 0

	# Move civilian traffic + realistic turn-signal lane changes + Near Miss & real collision
	var blink_on: bool = (int(Time.get_ticks_msec() / 280) % 2) == 0
	for entry in _traffic:
		entry["dist"] = fposmod(float(entry["dist"]) + float(entry["speed"]) * delta, t_len)
		entry["cooldown"] = maxf(0.0, float(entry["cooldown"]) - delta)
		entry["lane_cd"] = float(entry["lane_cd"]) - delta
		if float(entry["lane_cd"]) <= 0.0:
			entry["lane_cd"] = randf_range(7.0, 14.0)
			entry["target_lane"] = -4.2 if float(entry["target_lane"]) > 0.0 else 4.2
		var cur_l: float = float(entry["lane"])
		var tgt_l: float = float(entry["target_lane"])
		var lane_diff: float = tgt_l - cur_l
		entry["lane"] = move_toward(cur_l, tgt_l, delta * 1.4)
		var sl: StandardMaterial3D = entry.get("sig_l", null) as StandardMaterial3D
		var sr: StandardMaterial3D = entry.get("sig_r", null) as StandardMaterial3D
		if sl: sl.emission_energy_multiplier = 7.0 if (lane_diff < -0.25 and blink_on) else 0.0
		if sr: sr.emission_energy_multiplier = 7.0 if (lane_diff > 0.25 and blink_on) else 0.0
		_place_traffic_car(entry)
		var tw_step: float = clampf((float(entry["speed"]) / 0.34) * delta, 0.0, 0.72)
		for w in entry["wheels"]:
			if is_instance_valid(w):
				(w as Node3D).rotation.x = fposmod((w as Node3D).rotation.x - tw_step, TAU)

		var t_node: Node3D = entry["node"] as Node3D
		var diff: Vector3 = p_pos - t_node.global_position
		diff.y = 0.0
		var dist: float = diff.length()

		if dist < 2.35 and dist > 0.01:
			# Real physical traffic collision: pushback, chassis damage, metallic crunch audio + camera shake!
			var push: Vector3 = diff.normalized() * (2.35 - dist)
			player_ref.global_position.x += push.x * 0.85
			player_ref.global_position.z += push.z * 0.85
			if "current_speed" in player_ref:
				player_ref.current_speed *= 0.76
			if float(entry["cooldown"]) <= 0.0 and player_ref.has_method("apply_collision_impact"):
				player_ref.apply_collision_impact(0.95, 7.5)
			entry["cooldown"] = 2.0
		elif dist >= 2.35 and dist < 4.85 and p_kmh >= 150 and float(entry["cooldown"]) <= 0.0:
			entry["cooldown"] = 3.0
			if "nitro" in player_ref:
				player_ref.nitro = minf(100.0, float(player_ref.nitro) + 20.0)
			if "drift_points" in player_ref:
				player_ref.drift_points += 50
			emit_signal("near_miss_triggered", 250, 20.0)

	# Check Roadside Speed Traps
	for trap in _speed_traps:
		trap["cooldown"] = maxf(0.0, float(trap["cooldown"]) - delta)
		if float(trap["cooldown"]) <= 0.0 and p_pos.distance_to(trap["pos"] as Vector3) < 12.0 and p_kmh >= 140:
			trap["cooldown"] = 8.0
			var bonus: int = int(p_kmh * 1.5)
			if "drift_points" in player_ref:
				player_ref.drift_points += int(bonus / 5)
			emit_signal("speed_trap_triggered", p_kmh, bonus)
