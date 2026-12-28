extends CharacterBody3D
## Auto Rival controlado por IA sobre Path3D (RacePath) — Conducción Spline Continua Ultra-Fluida (v8.0.4)
## - Avance continuo por distancia sobre la curva (_path_dist) en _process(delta): CERO tirones, CERO teletransportes contra muros.
## - Lectura anticipada de curvas a 18m y 42m para frenar suavemente antes de girar y tomar el vértice (apex).
## - Cambio de carril suave para adelantar rivales o al jugador + inclinación real en cuestas y balanceo en curvas.

@export var car_color: Color = Color(0.95, 0.25, 0.12)
@export var car_style: int = 1
@export var race_path: Path3D = null
@export var max_speed: float = 74.0
@export var lookahead_distance: float = 24.0
@export var lane_offset: float = 0.0

var can_drive: bool = false
var racer_name: String = "RIVAL IA"
var _speed: float = 0.0
var _path_dist: float = -1.0
var _current_lane: float = 0.0
var _target_lane: float = 0.0
var _overtake_bias: float = 0.0
var _overtake_cd: float = 0.0
var _roll_vis: float = 0.0
var _smooth_basis: Basis = Basis.IDENTITY
var _basis_init: bool = false
var _visual_root: Node3D = null
var _wheels: Array[Node3D] = []
var _marker_mi: MeshInstance3D = null

const SupercarBuilder = preload("res://supercar_mesh.gd")

func _ready() -> void:
	add_to_group("rivals")
	add_to_group("ai_racer")
	_current_lane = lane_offset
	_target_lane = lane_offset

	# Aplicar multiplicador de dificultad global desde GameConfig si existe
	var gc := get_node_or_null("/root/GameConfig")
	if gc and gc.has_method("get_ai_speed_multiplier"):
		max_speed *= float(gc.call("get_ai_speed_multiplier"))

	# Colisión base del auto rival (suave y sin trabar al jugador)
	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = Vector3(2.0, 1.15, 4.5)
		col.shape = box
		col.position = Vector3(0.0, 0.65, 0.0)
		add_child(col)

	_build_visual()
	_build_minimap_marker()

func _build_visual() -> void:
	if _visual_root and is_instance_valid(_visual_root):
		_visual_root.queue_free()
	var parts: Dictionary = {}
	var is_lite: bool = OS.has_feature("web") or OS.has_feature("android")
	# En PC Desktop usar .glb; en WebGL2/Android usar carrocería PBR ligera (mismos detalles, 60 FPS fluidos)
	if not is_lite:
		var rcf := load("res://real_car_factory.gd")
		if rcf:
			parts = rcf.build_real_supercar(self, car_color, car_style % 2, Color(0.95, 0.25, 0.10), false)
	if parts.is_empty():
		parts = SupercarBuilder.build_supercar(self, car_color, false, car_style % 10, false, is_lite)
	_visual_root = parts.get("root", null)
	_wheels.clear()
	if parts.has("wheels"):
		_wheels.assign(parts["wheels"])

func _build_minimap_marker() -> void:
	# Marcador circular rojo/naranja Unshaded visible ÚNICAMENTE en Capa 20 (MinimapCamera)
	_marker_mi = MeshInstance3D.new()
	_marker_mi.name = "MinimapMarker"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.6
	cyl.bottom_radius = 2.6
	cyl.height = 0.25
	cyl.radial_segments = 16
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.26, 0.12, 1.0)
	cyl.material = m
	_marker_mi.mesh = cyl
	_marker_mi.position = Vector3(0.0, 3.2, 0.0)
	_marker_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker_mi.layers = 1 << 19 # Capa 20 exclusiva del minimapa
	add_child(_marker_mi)

func _init_spline_state(curve: Curve3D, c_len: float) -> void:
	var local_p: Vector3 = race_path.to_local(global_position)
	_path_dist = fposmod(curve.get_closest_offset(local_p), c_len)
	var p0: Vector3 = race_path.to_global(curve.sample_baked(_path_dist))
	var p1: Vector3 = race_path.to_global(curve.sample_baked(fposmod(_path_dist + 3.0, c_len)))
	var fwd: Vector3 = p1 - p0
	fwd.y = 0.0
	if fwd.length_squared() > 0.001:
		var r_vec: Vector3 = fwd.normalized().cross(Vector3.UP).normalized()
		var off: Vector3 = global_position - p0
		off.y = 0.0
		_current_lane = clampf(off.dot(r_vec), -5.6, 5.6)
	else:
		_current_lane = lane_offset
	_target_lane = clampf(lane_offset, -5.2, 5.2)
	_smooth_basis = global_transform.basis.orthonormalized()
	_basis_init = true

func _process(delta: float) -> void:
	if not visible or delta <= 0.0:
		return
	var dt: float = minf(delta, 0.05)
	if race_path == null or race_path.curve == null:
		return
	var curve: Curve3D = race_path.curve
	var c_len: float = curve.get_baked_length()
	if c_len < 10.0:
		return

	if not can_drive:
		_speed = move_toward(_speed, 0.0, 45.0 * dt)
		velocity = Vector3.ZERO
		_path_dist = -1.0 # Recalibrar exactamente al arrancar tras 3-2-1-¡YA!
		_basis_init = false
		return

	if _path_dist < 0.0:
		_init_spline_state(curve, c_len)

	# 1. Leer la geometría real de la pista por delante (ahora, +16m y +42m) para anticipar curvas
	var p_now: Vector3 = race_path.to_global(curve.sample_baked(_path_dist))
	var p_short: Vector3 = race_path.to_global(curve.sample_baked(fposmod(_path_dist + 5.0, c_len)))
	var p_mid: Vector3 = race_path.to_global(curve.sample_baked(fposmod(_path_dist + 18.0, c_len)))
	var p_far: Vector3 = race_path.to_global(curve.sample_baked(fposmod(_path_dist + 42.0, c_len)))

	var f_now: Vector3 = (p_short - p_now)
	var f_now_flat := Vector3(f_now.x, 0.0, f_now.z)
	if f_now_flat.length_squared() < 0.0001:
		f_now_flat = Vector3(0.0, 0.0, -1.0)
	f_now_flat = f_now_flat.normalized()

	var f_mid_flat := Vector3(p_mid.x - p_now.x, 0.0, p_mid.z - p_now.z)
	f_mid_flat = f_mid_flat.normalized() if f_mid_flat.length_squared() > 0.0001 else f_now_flat

	var f_far_flat := Vector3(p_far.x - p_mid.x, 0.0, p_far.z - p_mid.z)
	f_far_flat = f_far_flat.normalized() if f_far_flat.length_squared() > 0.0001 else f_mid_flat

	# Curvatura con signo (+ = giro a la derecha, - = giro a la izquierda)
	var cross_near: float = f_now_flat.cross(f_mid_flat).y
	var cross_far: float = f_mid_flat.cross(f_far_flat).y
	var turn_angle_near: float = f_now_flat.angle_to(f_mid_flat)
	var turn_angle_far: float = f_mid_flat.angle_to(f_far_flat)
	var peak_turn: float = maxf(turn_angle_near, turn_angle_far * 0.92)

	# 2. Control de velocidad fluido: acelera progresivamente en recta y frena con naturalidad antes de la curva
	var turn_sev: float = clampf(peak_turn / 0.72, 0.0, 1.0)
	var target_spd: float = lerpf(max_speed, max_speed * 0.48, turn_sev * turn_sev)
	var accel_rate: float = 22.0 if target_spd > _speed else 34.0
	_speed = move_toward(_speed, target_spd, accel_rate * dt)

	# 3. Adelantamiento suave: si hay otro auto justo delante en el mismo carril, abrirse con naturalidad
	_overtake_cd -= dt
	if _overtake_cd <= 0.0:
		_overtake_cd = 0.25
		var avoid: float = 0.0
		var r_now: Vector3 = f_now_flat.cross(Vector3.UP).normalized()
		for grp in ["rivals", "player_car"]:
			for other in get_tree().get_nodes_in_group(grp):
				if other == self or not is_instance_valid(other) or not (other is Node3D):
					continue
				var rel: Vector3 = (other as Node3D).global_position - global_position
				var fwd_d: float = rel.dot(f_now_flat)
				if fwd_d > 1.0 and fwd_d < 15.0:
					var lat_d: float = rel.dot(r_now)
					if absf(lat_d) < 3.1:
						avoid = -3.0 if lat_d >= 0.0 else 3.0
						break
		_overtake_bias = lerpf(_overtake_bias, avoid, 0.65)

	# Trazada deportiva (se acerca suavemente al vértice interior en curvas)
	var apex_shift: float = clampf(-(cross_near + cross_far * 0.6) * 4.5, -2.4, 2.4)
	_target_lane = clampf(lane_offset + apex_shift + _overtake_bias, -5.4, 5.4)
	var prev_lane: float = _current_lane
	_current_lane = lerpf(_current_lane, _target_lane, clampf(dt * 2.8, 0.0, 1.0))
	var lane_vel: float = (_current_lane - prev_lane) / maxf(dt, 0.001)

	# 4. Avanzar continuamente sobre la curva sin ningún salto ni teletransporte
	_path_dist = fposmod(_path_dist + _speed * dt, c_len)
	var p_new: Vector3 = race_path.to_global(curve.sample_baked(_path_dist))
	var p_look: Vector3 = race_path.to_global(curve.sample_baked(fposmod(_path_dist + 4.5, c_len)))
	var seg_vec: Vector3 = p_look - p_new
	var seg_flat := Vector3(seg_vec.x, 0.0, seg_vec.z)
	if seg_flat.length_squared() < 0.0001:
		seg_flat = f_now_flat
	else:
		seg_flat = seg_flat.normalized()
	var right_vec: Vector3 = seg_flat.cross(Vector3.UP).normalized()

	var target_pos: Vector3 = p_new + right_vec * _current_lane
	target_pos.y = p_new.y + 0.045
	global_position = target_pos

	# 5. Orientación 3D sedosa (incluye ángulo de cambio de carril + pendiente real de la pista + balanceo en curvas)
	var travel_dir: Vector3 = (seg_vec.normalized() * maxf(_speed, 4.0) + right_vec * clampf(lane_vel, -6.0, 6.0)).normalized()
	if travel_dir.length_squared() > 0.001:
		var z_axis: Vector3 = -travel_dir
		var x_axis: Vector3 = Vector3.UP.cross(z_axis)
		if x_axis.length_squared() < 0.0001:
			x_axis = right_vec
		else:
			x_axis = x_axis.normalized()
		var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
		var desired_basis := Basis(x_axis, y_axis, z_axis).orthonormalized()

		# Balanceo realista de suspensión al tomar curvas rápidas
		var target_roll: float = clampf(-cross_near * (_speed / maxf(max_speed, 1.0)) * 0.14, -0.09, 0.09)
		_roll_vis = lerpf(_roll_vis, target_roll, clampf(dt * 7.0, 0.0, 1.0))
		desired_basis = desired_basis.rotated(z_axis, _roll_vis).orthonormalized()

		if not _basis_init:
			_smooth_basis = desired_basis
			_basis_init = true
		else:
			_smooth_basis = _smooth_basis.slerp(desired_basis, clampf(dt * 9.5, 0.0, 1.0)).orthonormalized()
		global_transform.basis = _smooth_basis

	velocity = travel_dir * _speed

	# 6. Girar las 4 ruedas con fluidez proporcional a la velocidad
	var wheel_spin: float = (_speed / 0.36) * dt
	for w in _wheels:
		if is_instance_valid(w):
			w.rotation.x -= wheel_spin
