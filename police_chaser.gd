extends Node3D
class_name PoliceChaser
## Apex Velocity Police Interceptor AI:
##   - Black/White Interceptor Supercar with rooftop flashing Red & Blue LED lightbar
##   - Real alternating Red & Blue OmniLight3D strobe reflections on wet asphalt
##   - Pursues the player aggressively when speeding; awards Escape bonus when shaken off!

const SupercarBuilder = preload("res://supercar_mesh.gd")
const RealCarMaker = preload("res://real_car_factory.gd")

signal pursuit_started()
signal heat_level_changed(new_heat: int)
signal pursuit_escaped(bonus_cash: int)
signal roadblock_deployed()
signal roadblock_evaded(bonus_cash: int)
signal roadblock_smashed(bonus_cash: int)

var track_ref: Node3D = null
var player_ref: Node3D = null
var active: bool = false
var in_pursuit: bool = false
var heat_level: int = 0
var _pursuit_duration: float = 0.0

var track_dist: float = 0.0
var lane_offset: float = -4.2
var _speed: float = 0.0
var _wheels: Array[Node3D] = []
var _red_mat: StandardMaterial3D = null
var _blue_mat: StandardMaterial3D = null
var _strobe_light: OmniLight3D = null
var _strobe_t: float = 0.0
var _escape_timer: float = 0.0
var _rb_root: Node3D = null
var _rb_active: bool = false
var _rb_dist: float = 0.0
var _rb_gap_x: float = 0.0
var _rb_cooldown: float = 10.0
var _rb_resolved: bool = false

func setup(track: Node3D, player: Node3D, start_dist: float) -> void:
	track_ref = track
	player_ref = player
	track_dist = start_dist
	add_to_group("ai_racer")
	_build_police_visual()
	_place_on_spline()

func _build_police_visual() -> void:
	# Obsidian Black Police Interceptor (lightweight sculpted chassis on all platforms — saves ~217k tris & ~140 draw calls!)
	var parts: Dictionary = SupercarBuilder.build_supercar(self, Color(0.06, 0.07, 0.09), false, 0, false, true)
	_wheels.assign(parts["wheels"])

	# Rooftop Police Lightbar housing
	var bar_base := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(1.12, 0.12, 0.24)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.10, 0.10, 0.12)
	bmat.metallic = 0.7
	bb.material = bmat
	bar_base.mesh = bb
	bar_base.position = Vector3(0.0, 1.30, 0.12)
	bar_base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bar_base)

	_red_mat = StandardMaterial3D.new()
	_red_mat.albedo_color = Color(1.0, 0.08, 0.08)
	_red_mat.emission_enabled = true
	_red_mat.emission = Color(1.0, 0.06, 0.06)
	_red_mat.emission_energy_multiplier = 6.0

	_blue_mat = StandardMaterial3D.new()
	_blue_mat.albedo_color = Color(0.08, 0.42, 1.0)
	_blue_mat.emission_enabled = true
	_blue_mat.emission = Color(0.08, 0.45, 1.0)
	_blue_mat.emission_energy_multiplier = 6.0

	var l_red := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(0.48, 0.13, 0.26)
	rm.material = _red_mat
	l_red.mesh = rm
	l_red.position = Vector3(-0.30, 1.31, 0.12)
	l_red.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(l_red)

	var l_blue := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.48, 0.13, 0.26)
	bm.material = _blue_mat
	l_blue.mesh = bm
	l_blue.position = Vector3(0.30, 1.31, 0.12)
	l_blue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(l_blue)

	# Apex Rivals Front Grille & Rear Bumper Red/Blue Tactical Strobe LEDs!
	for gz in [-2.28, 2.28]:
		var gr_r := MeshInstance3D.new()
		var grm := BoxMesh.new()
		grm.size = Vector3(0.24, 0.07, 0.06); grm.material = _red_mat
		gr_r.mesh = grm; gr_r.position = Vector3(-0.42, 0.48, float(gz))
		gr_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(gr_r)
		var gr_b := MeshInstance3D.new()
		var gbm := BoxMesh.new()
		gbm.size = Vector3(0.24, 0.07, 0.06); gbm.material = _blue_mat
		gr_b.mesh = gbm; gr_b.position = Vector3(0.42, 0.48, float(gz))
		gr_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(gr_b)

	# Alternating High-Energy Red/Blue Strobe OmniLight (skipped on WebGL2 to prevent shader compile freezes!)
	if not (OS.has_feature("web") or OS.has_feature("android")):
		_strobe_light = OmniLight3D.new()
		_strobe_light.position = Vector3(0.0, 1.65, 0.12)
		_strobe_light.light_color = Color(1.0, 0.12, 0.12)
		_strobe_light.light_energy = 11.5
		_strobe_light.omni_range = 32.0
		_strobe_light.shadow_enabled = false
		add_child(_strobe_light)

	var lbl := Label3D.new()
	lbl.text = "INTERCEPTOR"
	lbl.position = Vector3(0, 2.05, 0)
	lbl.font_size = 32
	lbl.modulate = Color(0.35, 0.72, 1.0)
	lbl.outline_size = 6
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(lbl)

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
	# Always flash the red/blue police lightbar!
	_strobe_t += delta * 11.0
	var red_on: bool = sin(_strobe_t) >= 0.0
	if _red_mat and _blue_mat:
		_red_mat.emission_energy_multiplier = 7.5 if red_on else 0.4
		_blue_mat.emission_energy_multiplier = 0.4 if red_on else 7.5
	if _strobe_light:
		_strobe_light.light_color = Color(1.0, 0.10, 0.10) if red_on else Color(0.10, 0.45, 1.0)

	if not active or not track_ref or not player_ref:
		return

	var t_len: float = float(track_ref.track_length)
	var dist_to_player: float = global_position.distance_to(player_ref.global_position)
	var player_kmh: int = player_ref.get_speed_kmh() if player_ref.has_method("get_speed_kmh") else 0

	# Trigger Pursuit when player speeds past or near the Interceptor!
	if not in_pursuit and dist_to_player < 55.0 and player_kmh > 140:
		in_pursuit = true
		heat_level = 1
		_pursuit_duration = 0.0
		_escape_timer = 0.0
		emit_signal("pursuit_started")

	# Pursue aggressively along the spline, escalating HEAT 1 -> HEAT 2 -> HEAT 3!
	var f_now: Vector3 = track_ref.get_forward_at(track_dist)
	var f_ahead: Vector3 = track_ref.get_forward_at(track_dist + 26.0)
	var sharpness: float = clampf(1.0 - f_now.dot(f_ahead), 0.0, 1.0)

	var target_spd: float = 52.0
	if in_pursuit:
		_pursuit_duration += delta
		var new_heat: int = 3 if _pursuit_duration > 24.0 else (2 if _pursuit_duration > 11.0 else 1)
		if new_heat > heat_level:
			heat_level = new_heat
			emit_signal("heat_level_changed", heat_level)

		var heat_boost: float = float(heat_level - 1) * 7.0
		var p_d: float = float(player_ref.track_dist)
		var delta_d: float = fposmod(p_d - track_dist + t_len * 0.5, t_len) - t_len * 0.5
		if delta_d > 6.0:
			target_spd = (96.0 + heat_boost) * (1.0 - sharpness * 0.35)
		elif delta_d < -12.0:
			target_spd = 62.0
		else:
			target_spd = (84.0 + heat_boost) * (1.0 - sharpness * 0.35)

		# Track player's lateral lane smoothly
		var p_center: Vector3 = track_ref.get_point_at(p_d)
		var p_r: Vector3 = track_ref.get_flat_forward_at(p_d).cross(Vector3.UP).normalized()
		var p_lat: float = clampf((player_ref.global_position - p_center).dot(p_r), -4.6, 4.6)
		lane_offset = clampf(lerpf(lane_offset, p_lat, clampf(delta * 2.2, 0.0, 1.0)), -4.6, 4.6)

		if dist_to_player > 95.0:
			_escape_timer += delta
			if _escape_timer > 3.5:
				var bounty: int = 500 if heat_level == 1 else (1000 if heat_level == 2 else 1800)
				in_pursuit = false
				heat_level = 0
				_clear_roadblock()
				emit_signal("pursuit_escaped", bounty)
		else:
			_escape_timer = 0.0

		# Apex Rivals Heat 2 & Heat 3 Tactical Police Roadblocks!
		_rb_cooldown = maxf(0.0, _rb_cooldown - delta)
		if heat_level >= 2 and not _rb_active and _rb_cooldown <= 0.0:
			_spawn_roadblock(fposmod(p_d + 165.0, t_len))
		if _rb_active and _rb_root:
			_check_roadblock_interaction(p_d, t_len)
	elif _rb_active:
		_clear_roadblock()

	_speed = lerpf(_speed, target_spd, clampf(delta * 2.2, 0.0, 1.0))
	track_dist = fposmod(track_dist + _speed * delta, t_len)
	_place_on_spline()

	var w_step: float = clampf((_speed / 0.34) * delta, 0.0, 0.72)
	for w in _wheels:
		w.rotation.x = fposmod(w.rotation.x - w_step, TAU)

func apply_shockwave_blast() -> void:
	if not track_ref:
		return
	var t_len: float = float(track_ref.track_length)
	track_dist = fposmod(track_dist - 16.0, t_len)
	_speed *= 0.35
	lane_offset = clampf(lane_offset + (3.6 if lane_offset <= 0.0 else -3.6), -4.6, 4.6)
	_place_on_spline()

func _spawn_roadblock(rb_d: float) -> void:
	_clear_roadblock()
	if not track_ref:
		return
	_rb_active = true
	_rb_resolved = false
	_rb_dist = rb_d
	var gap_opts: Array[float] = [-4.2, 0.0, 4.2]
	_rb_gap_x = gap_opts[randi() % gap_opts.size()]

	var p: Vector3 = track_ref.get_point_at(rb_d)
	var f: Vector3 = track_ref.get_flat_forward_at(rb_d)
	var r: Vector3 = f.cross(Vector3.UP).normalized()

	_rb_root = Node3D.new()
	_rb_root.name = "PoliceRoadblock"
	_rb_root.top_level = true
	add_child(_rb_root)
	_rb_root.global_position = p + Vector3(0.0, 0.05, 0.0)
	_rb_root.look_at(_rb_root.global_position + f, Vector3.UP)

	var bar_mat := StandardMaterial3D.new()
	bar_mat.albedo_color = Color(0.92, 0.14, 0.12)
	bar_mat.emission_enabled = true; bar_mat.emission = Color(0.95, 0.12, 0.10); bar_mat.emission_energy_multiplier = 2.4
	var cruiser_mat := StandardMaterial3D.new()
	cruiser_mat.albedo_color = Color(0.06, 0.07, 0.09); cruiser_mat.metallic = 0.72; cruiser_mat.roughness = 0.18; cruiser_mat.clearcoat_enabled = true
	var flare_mat := StandardMaterial3D.new()
	flare_mat.albedo_color = Color(1.0, 0.25, 0.08); flare_mat.emission_enabled = true; flare_mat.emission = Color(1.0, 0.18, 0.04); flare_mat.emission_energy_multiplier = 7.5

	# Block the 2 lanes that are NOT the escape gap with Police Cruisers + Barriers + Flares!
	for lane_x in [-4.2, 0.0, 4.2]:
		if absf(float(lane_x) - _rb_gap_x) < 1.0:
			# Mark the narrow escape gap with glowing orange roadside flares!
			for side_f in [-2.1, 2.1]:
				var fl := MeshInstance3D.new()
				var sp := SphereMesh.new()
				sp.radius = 0.16; sp.height = 0.32; sp.material = flare_mat
				fl.mesh = sp
				fl.position = Vector3(float(lane_x) + float(side_f), 0.18, 1.8)
				fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_rb_root.add_child(fl)
			continue
		# Angled Police Interceptor Cruiser blocking this lane
		var blk := Node3D.new()
		blk.position = Vector3(float(lane_x), 0.0, 0.0)
		blk.rotation_degrees.y = 68.0 if float(lane_x) >= 0.0 else -68.0
		_rb_root.add_child(blk)
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.9, 0.92, 4.2); bm.material = cruiser_mat
		body.mesh = bm; body.position = Vector3(0.0, 0.56, 0.0)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		blk.add_child(body)
		var cab := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(1.62, 0.46, 2.0); cm.material = cruiser_mat
		cab.mesh = cm; cab.position = Vector3(0.0, 1.18, 0.15)
		cab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		blk.add_child(cab)
		var lb_r := MeshInstance3D.new()
		var lrm := BoxMesh.new(); lrm.size = Vector3(0.45, 0.14, 0.24); lrm.material = _red_mat
		lb_r.mesh = lrm; lb_r.position = Vector3(-0.30, 1.48, 0.15)
		lb_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		blk.add_child(lb_r)
		var lb_b := MeshInstance3D.new()
		var lbm := BoxMesh.new(); lbm.size = Vector3(0.45, 0.14, 0.24); lbm.material = _blue_mat
		lb_b.mesh = lbm; lb_b.position = Vector3(0.30, 1.48, 0.15)
		lb_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		blk.add_child(lb_b)
		# Red/White Tactical Police Barrier in front of cruiser
		var barr := MeshInstance3D.new()
		var brm := BoxMesh.new(); brm.size = Vector3(3.6, 0.72, 0.22); brm.material = bar_mat
		barr.mesh = brm; barr.position = Vector3(float(lane_x), 0.40, 2.0)
		barr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rb_root.add_child(barr)

	if not (OS.has_feature("web") or OS.has_feature("android")):
		var rb_light := OmniLight3D.new()
		rb_light.position = Vector3(0.0, 2.4, 1.5)
		rb_light.light_color = Color(1.0, 0.16, 0.18)
		rb_light.light_energy = 10.0
		rb_light.omni_range = 30.0
		rb_light.shadow_enabled = false
		_rb_root.add_child(rb_light)
	emit_signal("roadblock_deployed")

func _check_roadblock_interaction(p_d: float, t_len: float) -> void:
	if not player_ref or not _rb_active:
		return
	var diff_d: float = fposmod(p_d - _rb_dist + t_len * 0.5, t_len) - t_len * 0.5
	if not _rb_resolved and absf(diff_d) < 3.6:
		_rb_resolved = true
		var rb_center: Vector3 = track_ref.get_point_at(_rb_dist)
		var rb_r: Vector3 = track_ref.get_flat_forward_at(_rb_dist).cross(Vector3.UP).normalized()
		var p_lat: float = (player_ref.global_position - rb_center).dot(rb_r)
		if absf(p_lat - _rb_gap_x) <= 2.45:
			# Cleanly threaded the needle through the Police Roadblock gap!
			emit_signal("roadblock_evaded", 750)
		else:
			var esf_on: bool = bool(player_ref.esf_active) if "esf_active" in player_ref else false
			var nitro_fast: bool = bool(player_ref.is_nitro_active) and absf(float(player_ref.current_speed)) > 68.0
			if esf_on or nitro_fast:
				# Smashed right through the Police Roadblock!
				if player_ref.has_method("apply_collision_impact"):
					player_ref.apply_collision_impact(0.75, 0.0)
				_clear_roadblock()
				_rb_cooldown = 22.0
				emit_signal("roadblock_smashed", 900)
				return
			else:
				# Hard collision with Roadblock cruiser!
				if "current_speed" in player_ref:
					player_ref.current_speed *= 0.45
				if player_ref.has_method("apply_collision_impact"):
					player_ref.apply_collision_impact(1.0, 12.0)
	elif diff_d > 35.0 or diff_d < -240.0:
		_clear_roadblock()
		_rb_cooldown = 22.0

func _clear_roadblock() -> void:
	_rb_active = false
	_rb_resolved = false
	if _rb_root and is_instance_valid(_rb_root):
		_rb_root.queue_free()
	_rb_root = null
