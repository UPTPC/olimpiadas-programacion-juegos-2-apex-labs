extends Node3D
class_name AIRacer
## Smart AI Rival Supercar that follows the 3D elevated spline,
## dynamically changes lanes to overtake, and illuminates working LED brake lights in corners!

const SupercarBuilder = preload("res://supercar_mesh.gd")
const RealCarMaker = preload("res://real_car_factory.gd")

var racer_name: String = "RIVAL"
var personality: int = 0 # 0=Defensivo Trazada, 1=Especialista Nitro, 2=Agresivo Curva
var track_ref: Node3D = null
var player_ref: Node3D = null
var racing_enabled: bool = false

var base_speed: float = 64.0
var lane_offset: float = 0.0
var _target_lane: float = 0.0
var _lane_timer: float = 2.5
var track_dist: float = 0.0
var current_lap: int = 1
var total_progress: float = 0.0
var _speed: float = 0.0
var _wheels: Array[Node3D] = []
var _taillight_mat: StandardMaterial3D = null
var _name_lbl: Label3D = null
var _flame_l: MeshInstance3D = null
var _flame_r: MeshInstance3D = null

func _ready() -> void:
	add_to_group("ai_racer")

func setup(r_name: String, paint_col: Color, start_dist: float, lane_x: float, speed_val: float, track: Node3D, player: Node3D, style_idx: int = 0) -> void:
	racer_name = r_name
	track_dist = start_dist
	lane_offset = lane_x
	_target_lane = lane_x
	_lane_timer = randf_range(2.0, 5.5)
	base_speed = speed_val
	track_ref = track
	player_ref = player
	_build_visual(paint_col, style_idx)
	_place_on_spline()

func _build_visual(paint_col: Color, style_idx: int) -> void:
	# Each AI rival drives one of the 3 real 3D GLB Supercars (APEX GT3, Valkyrie V12, Stradale 458 RS)!
	var parts: Dictionary = RealCarMaker.build_real_supercar(self, paint_col, style_idx, paint_col.lightened(0.25), false)
	if parts.is_empty():
		parts = SupercarBuilder.build_supercar(self, paint_col, false, style_idx, false)
	_wheels.assign(parts["wheels"])
	_taillight_mat = parts["taillight_mat"] as StandardMaterial3D

	_name_lbl = Label3D.new()
	_name_lbl.text = racer_name
	_name_lbl.position = Vector3(0, 1.95, 0)
	_name_lbl.font_size = 36
	_name_lbl.modulate = Color(1.0, 0.98, 0.90)
	_name_lbl.outline_size = 7
	_name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_name_lbl)

	# Twin Cyan NITRO Exhaust Flames for AI Straightaway Boosts!
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.albedo_color = Color(0.28, 0.90, 1.0, 0.92)
	fmat.emission_enabled = true
	fmat.emission = Color(0.18, 0.84, 1.0)
	fmat.emission_energy_multiplier = 5.2
	for idx in range(2):
		var fl := MeshInstance3D.new()
		var fc := CylinderMesh.new()
		fc.top_radius = 0.01; fc.bottom_radius = 0.13; fc.height = 1.35; fc.radial_segments = 8
		fc.material = fmat
		fl.mesh = fc
		fl.rotation_degrees = Vector3(90, 0, 0)
		fl.position = Vector3(-0.38 if idx == 0 else 0.38, 0.30, 2.95)
		fl.visible = false
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fl)
		if idx == 0:
			_flame_l = fl
		else:
			_flame_r = fl

func set_display_name(new_name: String, col: Color = Color(1.0, 0.98, 0.90)) -> void:
	racer_name = new_name
	if _name_lbl and is_instance_valid(_name_lbl):
		_name_lbl.text = new_name
		_name_lbl.modulate = col

func get_personality_tag() -> String:
	if personality == 1:
		return "ESPECIALISTA NITRO"
	elif personality == 2:
		return "FRENADA AGRESIVA"
	return "TRAZADA DEFENSIVA"

func _place_on_spline() -> void:
	if not track_ref:
		return
	var p: Vector3 = track_ref.get_point_at(track_dist)
	var f: Vector3 = track_ref.get_forward_at(track_dist)
	var f_flat: Vector3 = Vector3(f.x, 0.0, f.z).normalized()
	if f_flat.length_squared() < 0.001:
		f_flat = Vector3(0, 0, -1)
	var r: Vector3 = f_flat.cross(Vector3.UP).normalized()
	global_position = p + r * lane_offset + Vector3(0, 0.042, 0)
	look_at(global_position + f, Vector3.UP)

func _process(delta: float) -> void:
	if not racing_enabled or not track_ref:
		return

	var t_len: float = float(track_ref.track_length)
	# Corner detection: brake smoothly into sharp turns (modulated by AI driver personality!)
	var f_now: Vector3 = track_ref.get_forward_at(track_dist)
	var look_d: float = 20.0 if personality == 2 else (30.0 if personality == 0 else 26.0)
	var f_ahead: Vector3 = track_ref.get_forward_at(track_dist + look_d)
	var sharpness: float = clampf(1.0 - f_now.dot(f_ahead), 0.0, 1.0)
	var corner_pen: float = 0.34 if personality == 2 else (0.48 if personality == 0 else 0.44)
	var target_spd: float = base_speed * (1.0 - sharpness * corner_pen)
	var is_braking_ai: bool = (target_spd < _speed - 2.0) or (sharpness > 0.14)

	if _taillight_mat:
		_taillight_mat.emission_energy_multiplier = 7.8 if is_braking_ai else 2.2

	# Dynamic racing line & overtaking lane changes (strictly inside asphalt lanes!)
	_lane_timer -= delta
	if _lane_timer <= 0.0:
		_lane_timer = randf_range(1.8, 3.6) if personality == 2 else randf_range(3.2, 6.2)
		_target_lane = randf_range(-2.6, 2.6) if personality == 0 else randf_range(-4.5, 4.5)

	# Avoid player car & urban traffic smoothly when closing in from behind!
	var r_vec: Vector3 = f_now.cross(Vector3.UP).normalized()
	if player_ref:
		var diff: Vector3 = player_ref.global_position - global_position
		if diff.length() < 12.0:
			var side_of_player: float = diff.dot(r_vec)
			_target_lane = clampf(lane_offset - signf(side_of_player) * 3.4, -4.8, 4.8)

	for tr in get_tree().get_nodes_in_group("traffic_car"):
		if not (tr is Node3D):
			continue
		var td: Vector3 = (tr as Node3D).global_position - global_position
		td.y = 0.0
		var ahead_t: float = td.dot(f_now)
		var lat_t: float = td.dot(r_vec)
		if ahead_t > 2.0 and ahead_t < 24.0 and absf(lat_t) < 2.9:
			_target_lane = clampf(-4.4 if lat_t >= 0.0 else 4.4, -4.8, 4.8)
			if ahead_t < 9.0:
				target_spd *= 0.78
			break

	lane_offset = clampf(lerpf(lane_offset, _target_lane, clampf(delta * 2.2, 0.0, 1.0)), -4.8, 4.8)

	# Smooth proportional rubber-banding + straightaway AI Nitro boost so battles stay thrilling!
	var ai_nitro_on: bool = false
	if player_ref and "total_progress" in player_ref:
		var gap: float = float(player_ref.total_progress) - total_progress
		var rb_mult: float = clampf(1.0 + (gap / 260.0), 0.88, 1.15)
		target_spd *= rb_mult
		var nitro_gap_req: float = 4.0 if personality == 1 else 18.0
		if sharpness < 0.035 and gap > nitro_gap_req and _speed > 45.0:
			ai_nitro_on = true
			target_spd += (16.0 if personality == 1 else 12.0)
	if _flame_l and _flame_r:
		_flame_l.visible = ai_nitro_on
		_flame_r.visible = ai_nitro_on
		if ai_nitro_on:
			var flick: float = randf_range(0.85, 1.35)
			_flame_l.scale = Vector3(1.0, flick, 1.0)
			_flame_r.scale = Vector3(1.0, flick, 1.0)

	# Realistic progressive acceleration off the grid & out of corners
	var accel_rate: float = 1.05 if target_spd > _speed else 2.2
	_speed = lerpf(_speed, target_spd, clampf(delta * accel_rate, 0.0, 1.0))
	track_dist += _speed * delta
	if track_dist >= t_len:
		track_dist -= t_len
		current_lap += 1
	total_progress = float(current_lap - 1) * t_len + track_dist

	_place_on_spline()
	var w_step: float = clampf((_speed / 0.34) * delta, 0.0, 0.72)
	for w in _wheels:
		w.rotation.x = fposmod(w.rotation.x - w_step, TAU)
