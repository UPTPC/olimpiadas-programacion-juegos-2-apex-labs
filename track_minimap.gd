extends Control
class_name TrackMinimap
## Apex Velocity Style Circular GPS Radar Minimap (Bottom-Left)
## with crisp white bezel, directional yellow player arrow, rival markers & district label.

const AAAType = preload("res://aaa_typography.gd")

var track_pts: PackedVector2Array = PackedVector2Array()
var shortcut_paths: Array[PackedVector2Array] = []
var player_pos: Vector2 = Vector2.ZERO
var player_yaw: float = 0.0
var rival_positions: Array[Vector2] = []
var police_active: bool = false
var police_pos: Vector2 = Vector2.ZERO
var ghost_active: bool = false
var ghost_pos: Vector2 = Vector2.ZERO
var district_name: String = "Costa Dorada GP"
var _min_b: Vector2 = Vector2(-50, -200)
var _max_b: Vector2 = Vector2(220, 180)

func set_track_points(pts: PackedVector2Array) -> void:
	track_pts = pts
	if pts.is_empty():
		return
	_min_b = pts[0]
	_max_b = pts[0]
	for p in pts:
		_min_b.x = minf(_min_b.x, p.x)
		_min_b.y = minf(_min_b.y, p.y)
		_max_b.x = maxf(_max_b.x, p.x)
		_max_b.y = maxf(_max_b.y, p.y)
	queue_redraw()

func update_cars(p_pos: Vector3, rivals: Array, p_yaw: float = 0.0) -> void:
	player_pos = Vector2(p_pos.x, p_pos.z)
	player_yaw = p_yaw
	rival_positions.clear()
	for r in rivals:
		if is_instance_valid(r) and r is Node3D:
			var rp: Vector3 = (r as Node3D).global_position
			rival_positions.append(Vector2(rp.x, rp.z))
	queue_redraw()

func update_special_markers(pol_active: bool, pol_pos: Vector3, gh_active: bool, gh_pos: Vector3) -> void:
	police_active = pol_active
	police_pos = Vector2(pol_pos.x, pol_pos.z)
	ghost_active = gh_active
	ghost_pos = Vector2(gh_pos.x, gh_pos.z)

func _world_to_ui(wp: Vector2, c: Vector2, rad: float) -> Vector2:
	var pad: float = 24.0
	var span: Vector2 = (_max_b - _min_b).max(Vector2(1.0, 1.0))
	var dia: float = (rad - pad) * 2.0
	var scale_f: float = minf(dia / span.x, dia / span.y)
	var mid_w: Vector2 = (_min_b + _max_b) * 0.5
	return c + (wp - mid_w) * scale_f

func _draw() -> void:
	var rad: float = minf(size.x, size.y - 24.0) * 0.48
	var c := Vector2(size.x * 0.5, rad + 4.0)

	# Circular dark blue-slate GPS glass background + crisp Apex white outer bezel
	draw_circle(c, rad, Color(0.06, 0.09, 0.15, 0.78))
	draw_arc(c, rad, 0.0, TAU, 64, Color(0.92, 0.95, 1.0, 0.88), 2.4, true)
	draw_arc(c, rad - 5.0, 0.0, TAU, 56, Color(0.45, 0.62, 0.85, 0.25), 1.0, true)

	# Subtle GPS radar crosshair lines
	draw_line(c + Vector2(-rad + 8.0, 0), c + Vector2(rad - 8.0, 0), Color(0.45, 0.60, 0.80, 0.14), 1.0)
	draw_line(c + Vector2(0, -rad + 8.0), c + Vector2(0, rad - 8.0), Color(0.45, 0.60, 0.80, 0.14), 1.0)

	var fnt: Font = AAAType.get_bold_font()
	if track_pts.size() >= 3:
		var ui_pts := PackedVector2Array()
		for p in track_pts:
			ui_pts.append(_world_to_ui(p, c, rad))
		ui_pts.append(ui_pts[0])

		draw_polyline(ui_pts, Color(0.24, 0.34, 0.48, 0.92), 7.5, true)
		draw_polyline(ui_pts, Color(0.84, 0.90, 0.96, 0.95), 2.6, true)

		# Start/Finish Line + Official GP Sector 1 (31%) & Sector 2 (66%) markers on the radar!
		var sf_p: Vector2 = ui_pts[0]
		draw_circle(sf_p, 4.2, Color(0.96, 0.98, 1.0, 1.0))
		draw_circle(sf_p, 2.0, Color(0.88, 0.14, 0.16, 1.0))
		var s1_idx: int = clampi(int(float(track_pts.size()) * 0.31), 0, track_pts.size() - 1)
		var s2_idx: int = clampi(int(float(track_pts.size()) * 0.66), 0, track_pts.size() - 1)
		var s1_p: Vector2 = ui_pts[s1_idx]
		var s2_p: Vector2 = ui_pts[s2_idx]
		draw_circle(s1_p, 3.6, Color(0.24, 0.90, 1.0, 0.95))
		draw_string(fnt, s1_p + Vector2(5.0, -3.0), "S1", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.45, 0.94, 1.0, 0.92))
		draw_circle(s2_p, 3.6, Color(0.80, 0.36, 1.0, 0.95))
		draw_string(fnt, s2_p + Vector2(5.0, -3.0), "S2", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.86, 0.56, 1.0, 0.92))

	# Ghost Car marker (translucent cyan diamond)
	if ghost_active:
		var gp: Vector2 = _world_to_ui(ghost_pos, c, rad)
		draw_circle(gp, 5.2, Color(0.18, 0.90, 1.0, 0.35))
		draw_circle(gp, 3.2, Color(0.32, 0.96, 1.0, 0.95))

	# Rivals (bright coral-orange markers)
	for rp in rival_positions:
		var sp: Vector2 = _world_to_ui(rp, c, rad)
		draw_circle(sp, 4.8, Color(1.0, 0.32, 0.14, 1.0))
		draw_arc(sp, 4.8, 0.0, TAU, 12, Color(1.0, 1.0, 1.0, 0.8), 1.2, true)

	# Police Interceptor flashing red/blue radar beacon!
	if police_active:
		var pol_p: Vector2 = _world_to_ui(police_pos, c, rad)
		var flash_red: bool = (int(Time.get_ticks_msec() / 170) % 2) == 0
		var p_col: Color = Color(1.0, 0.14, 0.16, 1.0) if flash_red else Color(0.14, 0.56, 1.0, 1.0)
		draw_arc(pol_p, 8.8, 0.0, TAU, 18, Color(p_col.r, p_col.g, p_col.b, 0.65), 1.6, true)
		draw_circle(pol_p, 5.2, p_col)
		draw_arc(pol_p, 5.2, 0.0, TAU, 14, Color(1.0, 1.0, 1.0, 0.9), 1.2, true)

	# Player directional yellow GPS arrow (Apex Velocity style!)
	var pp: Vector2 = _world_to_ui(player_pos, c, rad)
	var fwd2d := Vector2(-sin(player_yaw), -cos(player_yaw)).normalized()
	var right2d := Vector2(-fwd2d.y, fwd2d.x)
	var tri := PackedVector2Array([
		pp + fwd2d * 8.5,
		pp - fwd2d * 6.0 + right2d * 5.8,
		pp - fwd2d * 3.2,
		pp - fwd2d * 6.0 - right2d * 5.8,
	])
	draw_colored_polygon(tri, Color(1.0, 0.88, 0.16, 1.0))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color(0.10, 0.10, 0.12, 0.9), 1.4, true)

	# District / Circuit label underneath circular radar (AAA Bold Typography)
	draw_string(fnt, Vector2(0.0, c.y + rad + 19.0), district_name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color(0.96, 0.98, 1.0, 0.95))
