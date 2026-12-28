extends Panel
## Radar GPS Circular estilo Need for Speed (Heat / Underground / Most Wanted)
## - 0 cámaras 3D extra (máximo rendimiento 60 FPS en Android, Web y PC!)
## - Dibuja en vivo el circuito real de las 27 pistas con borde neón cian, cono de radar,
##   marcador de meta, rivales en rojo pulsante y brújula N giratoria con el auto.

@export var target: Node3D = null
@export var rotate_with_car: bool = true
@export var map_zoom: float = 155.0
@export var camera_height: float = 80.0

var _track_pts: PackedVector2Array = PackedVector2Array()
var _radar_canvas: Control = null
var _pulse_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	custom_minimum_size = Vector2(188, 188)

	# Eliminar SubViewport antiguo si vino del .tscn (ahorra 100% de una cámara 3D extra!)
	var old_svc := get_node_or_null("SubViewportContainer")
	if old_svc:
		old_svc.queue_free()
	var old_arr := get_node_or_null("PlayerArrow")
	if old_arr:
		old_arr.queue_free()

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.025, 0.042, 0.075, 0.90)
	sb.border_width_left = 3; sb.border_width_right = 3
	sb.border_width_top = 3; sb.border_width_bottom = 3
	sb.border_color = Color(0.18, 0.90, 1.0, 0.92)
	sb.corner_radius_top_left = 94; sb.corner_radius_top_right = 94
	sb.corner_radius_bottom_left = 94; sb.corner_radius_bottom_right = 94
	sb.shadow_color = Color(0.0, 0.72, 1.0, 0.30)
	sb.shadow_size = 12
	add_theme_stylebox_override("panel", sb)

	_radar_canvas = Control.new()
	_radar_canvas.name = "NFSRadarCanvas"
	_radar_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_radar_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radar_canvas.draw.connect(_draw_nfs_radar)
	add_child(_radar_canvas)

	call_deferred("_cache_track_spline")

func _cache_track_spline() -> void:
	_track_pts.clear()
	var tree := get_tree()
	if not tree or not tree.current_scene:
		return
	var rt := tree.current_scene.get_node_or_null("RaceTrack")
	if rt == null:
		for ch in tree.current_scene.get_children():
			if ch.has_method("get_point_at") and "track_length" in ch:
				rt = ch
				break
	if rt == null or not rt.has_method("get_point_at"):
		return
	var t_len: float = float(rt.get("track_length"))
	if t_len <= 10.0:
		return
	var samples: int = 160
	_track_pts.resize(samples + 1)
	for i in range(samples + 1):
		var d: float = (float(i) / float(samples)) * t_len
		var p: Vector3 = rt.call("get_point_at", d) as Vector3
		_track_pts[i] = Vector2(p.x, p.z)

func _world_to_radar(wx: float, wz: float, car_x: float, car_z: float, cos_a: float, sin_a: float, center: Vector2, scale_px: float) -> Vector2:
	var dx: float = wx - car_x
	var dz: float = wz - car_z
	var rx: float = dx * cos_a - dz * sin_a
	var rz: float = dx * sin_a + dz * cos_a
	return Vector2(center.x + rx * scale_px, center.y + rz * scale_px)

func _draw_nfs_radar() -> void:
	if not _radar_canvas:
		return
	var sz: Vector2 = _radar_canvas.size
	var c: Vector2 = sz * 0.5
	var rad: float = minf(sz.x, sz.y) * 0.5

	# 1. Fondo radar táctico Need for Speed + anillos GPS concéntricos + retícula sutil
	_radar_canvas.draw_circle(c, rad, Color(0.025, 0.045, 0.082, 0.94))
	_radar_canvas.draw_arc(c, rad * 0.36, 0.0, TAU, 36, Color(0.14, 0.52, 0.72, 0.22), 1.2, true)
	_radar_canvas.draw_arc(c, rad * 0.68, 0.0, TAU, 48, Color(0.14, 0.58, 0.78, 0.26), 1.2, true)
	_radar_canvas.draw_line(Vector2(c.x - rad, c.y), Vector2(c.x + rad, c.y), Color(0.12, 0.44, 0.64, 0.16), 1.0)
	_radar_canvas.draw_line(Vector2(c.x, c.y - rad), Vector2(c.x, c.y + rad), Color(0.12, 0.44, 0.64, 0.16), 1.0)

	if _track_pts.is_empty():
		_cache_track_spline()

	var car_x: float = 0.0
	var car_z: float = 0.0
	var yaw: float = 0.0
	if target and is_instance_valid(target):
		car_x = target.global_position.x
		car_z = target.global_position.z
		yaw = target.global_rotation.y

	var rot: float = yaw if rotate_with_car else 0.0
	var cos_a: float = cos(rot)
	var sin_a: float = sin(rot)
	var scale_px: float = (rad * 0.92) / maxf(map_zoom * 0.5, 20.0)

	# 2. Trazado luminoso de la pista estilo NFS (halo cian + asfalto oscuro + línea guía brillante)
	if _track_pts.size() >= 4:
		var scr_pts := PackedVector2Array()
		scr_pts.resize(_track_pts.size())
		for i in range(_track_pts.size()):
			var tp: Vector2 = _track_pts[i]
			scr_pts[i] = _world_to_radar(tp.x, tp.y, car_x, car_z, cos_a, sin_a, c, scale_px)
		_radar_canvas.draw_polyline(scr_pts, Color(0.08, 0.78, 1.0, 0.34), 13.0, true)
		_radar_canvas.draw_polyline(scr_pts, Color(0.14, 0.20, 0.30, 0.96), 8.5, true)
		_radar_canvas.draw_polyline(scr_pts, Color(0.28, 0.94, 1.0, 0.92), 2.4, true)

		# Línea de meta (bandera dorada/blanca en el punto 0)
		var sf: Vector2 = scr_pts[0]
		if sf.distance_to(c) < rad - 6.0:
			_radar_canvas.draw_circle(sf, 5.5, Color(1.0, 0.84, 0.22, 0.98))
			_radar_canvas.draw_circle(sf, 2.8, Color(1.0, 1.0, 1.0, 1.0))

	# 3. Marcadores de autos rivales (rojo/naranja pulsante NFS)
	var tree := get_tree()
	if tree:
		var pulse_r: float = 4.6 + sin(_pulse_t * 6.0) * 0.9
		for rv in tree.get_nodes_in_group("rivals"):
			if rv is Node3D and is_instance_valid(rv):
				var rp: Vector3 = (rv as Node3D).global_position
				var pt2: Vector2 = _world_to_radar(rp.x, rp.z, car_x, car_z, cos_a, sin_a, c, scale_px)
				var dv: Vector2 = pt2 - c
				if dv.length() > rad - 10.0:
					pt2 = c + dv.normalized() * (rad - 10.0)
				_radar_canvas.draw_circle(pt2, pulse_r + 2.4, Color(1.0, 0.22, 0.16, 0.35))
				_radar_canvas.draw_circle(pt2, pulse_r, Color(1.0, 0.28, 0.18, 1.0))
				_radar_canvas.draw_circle(pt2, 2.0, Color(1.0, 0.92, 0.86, 1.0))

	# 4. Cono de visión + Flecha del jugador estilo Need for Speed
	var cone_pts := PackedVector2Array([
		c,
		c + Vector2(-24.0, -48.0),
		c + Vector2(24.0, -48.0),
	])
	_radar_canvas.draw_colored_polygon(cone_pts, Color(0.20, 0.92, 1.0, 0.14))

	var arr_pts := PackedVector2Array([
		c + Vector2(0.0, -12.0),
		c + Vector2(9.0, 9.0),
		c + Vector2(0.0, 4.5),
		c + Vector2(-9.0, 9.0),
	])
	_radar_canvas.draw_colored_polygon(arr_pts, Color(0.24, 0.96, 1.0, 1.0))
	_radar_canvas.draw_polyline(arr_pts + PackedVector2Array([arr_pts[0]]), Color(1.0, 1.0, 1.0, 0.98), 1.8, true)

	# 5. Indicador de Norte (N) en el borde del radar
	var n_dir := Vector2(-sin_a, -cos_a)
	var n_pos: Vector2 = c + n_dir * (rad - 13.0)
	_radar_canvas.draw_circle(n_pos, 9.0, Color(0.04, 0.08, 0.14, 0.92))
	var fnt: Font = AAATypography.get_bold_font()
	if fnt:
		_radar_canvas.draw_string(fnt, n_pos + Vector2(-4.5, 4.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.84, 0.26))

func _process(delta: float) -> void:
	if not visible:
		return
	_pulse_t += delta
	if _radar_canvas:
		_radar_canvas.queue_redraw()
