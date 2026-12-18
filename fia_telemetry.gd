extends Control
class_name FIATelemetryPanel
## Live GP / GP Engineering Telemetry Monitor (Toggle with [F4]):
##   - Real-time 2D G-Force Circle (Lateral & Longitudinal G-load)
##   - Rolling 60-sample Speed (km/h) & RPM line graph
##   - Live Drift Angle (deg), Brake Disc Temperature (C) & Speedbreaker %

const AAAType = preload("res://aaa_typography.gd")

var g_lat: float = 0.0
var g_lon: float = 0.0
var drift_deg: float = 0.0
var brake_temp: float = 120.0
var speedbreaker_pct: float = 100.0
var heat_level: int = 0
var _speed_hist: PackedFloat32Array = PackedFloat32Array()
var _max_hist: int = 60

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_hist.resize(_max_hist)
	for i in range(_max_hist):
		_speed_hist[i] = 0.0

func push_sample(kmh: float, lat_g: float, lon_g: float, slip_deg: float, braking: bool, sb_pct: float, heat: int, delta: float) -> void:
	g_lat = lerpf(g_lat, clampf(lat_g, -2.5, 2.5), clampf(delta * 10.0, 0.0, 1.0))
	g_lon = lerpf(g_lon, clampf(lon_g, -2.5, 2.5), clampf(delta * 10.0, 0.0, 1.0))
	drift_deg = lerpf(drift_deg, absf(slip_deg), clampf(delta * 12.0, 0.0, 1.0))
	speedbreaker_pct = clampf(sb_pct, 0.0, 100.0)
	heat_level = heat

	# Realistic carbon-ceramic brake disc thermal model (heats under braking, cools with airflow!)
	if braking and kmh > 25.0:
		brake_temp = minf(840.0, brake_temp + (140.0 + kmh * 0.9) * delta)
	else:
		var cool: float = 48.0 + kmh * 0.25
		brake_temp = maxf(110.0, brake_temp - cool * delta)

	for i in range(_max_hist - 1):
		_speed_hist[i] = _speed_hist[i + 1]
	_speed_hist[_max_hist - 1] = clampf(kmh / 420.0, 0.0, 1.0)
	queue_redraw()

func _draw() -> void:
	var fnt: Font = AAAType.get_bold_font()
	var w: float = size.x
	var h: float = size.y

	# Sleek Obsidian GP Telemetry Panel
	draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.05, 0.07, 0.86), true)
	draw_rect(Rect2(0, 0, 3, h), Color(0.88, 0.14, 0.16, 1.0), true)
	draw_rect(Rect2(0, 0, w, h), Color(0.24, 0.28, 0.34, 0.65), false, 1.2)

	draw_string(fnt, Vector2(12, 18), "TELEMETRÍA GP EN VIVO  [F4]", HORIZONTAL_ALIGNMENT_LEFT, w - 20, 11, Color(0.92, 0.95, 0.98))

	# 1. Circular G-Force Meter (Left side)
	var gc := Vector2(62, 82)
	var gr: float = 44.0
	draw_circle(gc, gr, Color(0.08, 0.10, 0.14, 0.95))
	draw_arc(gc, gr, 0.0, TAU, 36, Color(0.35, 0.42, 0.52, 0.8), 1.4, true)
	draw_arc(gc, gr * 0.5, 0.0, TAU, 24, Color(0.25, 0.30, 0.38, 0.55), 1.0, true)
	draw_line(gc + Vector2(-gr, 0), gc + Vector2(gr, 0), Color(0.30, 0.36, 0.44, 0.45), 1.0)
	draw_line(gc + Vector2(0, -gr), gc + Vector2(0, gr), Color(0.30, 0.36, 0.44, 0.45), 1.0)

	var dot_p: Vector2 = gc + Vector2(g_lat / 2.2, -g_lon / 2.2) * (gr - 5.0)
	draw_line(gc, dot_p, Color(0.95, 0.24, 0.22, 0.7), 2.0, true)
	draw_circle(dot_p, 4.5, Color(1.0, 0.86, 0.20, 1.0))
	var g_tot: float = sqrt(g_lat * g_lat + g_lon * g_lon)
	draw_string(fnt, Vector2(16, 142), "G-LOAD %.2f G" % g_tot, HORIZONTAL_ALIGNMENT_LEFT, 100, 10, Color(0.86, 0.90, 0.95))

	# 2. Rolling Speed Graph (Right side)
	var gx: float = 122.0
	var gy: float = 34.0
	var gw: float = w - gx - 12.0
	var gh: float = 64.0
	draw_rect(Rect2(gx, gy, gw, gh), Color(0.07, 0.09, 0.12, 0.92), true)
	draw_rect(Rect2(gx, gy, gw, gh), Color(0.22, 0.26, 0.32, 0.7), false, 1.0)

	var pts := PackedVector2Array()
	for i in range(_max_hist):
		var px: float = gx + (float(i) / float(_max_hist - 1)) * gw
		var py: float = gy + gh - _speed_hist[i] * (gh - 6.0) - 3.0
		pts.append(Vector2(px, py))
	if pts.size() >= 2:
		draw_polyline(pts, Color(0.24, 0.88, 1.0, 0.95), 2.0, true)

	# 3. Live Engineering Readouts (Brake Temp, Drift Angle, Speedbreaker & Heat)
	var b_col: Color = Color(1.0, 0.24, 0.16) if brake_temp > 520.0 else (Color(1.0, 0.72, 0.20) if brake_temp > 300.0 else Color(0.74, 0.80, 0.88))
	draw_string(fnt, Vector2(gx, 114), "FRENOS: %d°C  |  DRIFT: %d°" % [int(brake_temp), int(drift_deg)], HORIZONTAL_ALIGNMENT_LEFT, gw + 4, 10, b_col)
	var sb_col: Color = Color(0.28, 0.94, 1.0) if speedbreaker_pct >= 20.0 else Color(0.55, 0.58, 0.64)
	var heat_str: String = ("  |  HEAT %d" % heat_level) if heat_level > 0 else ""
	draw_string(fnt, Vector2(gx, 130), "CÁMARA LENTA [Q]: %d%%%s" % [int(speedbreaker_pct), heat_str], HORIZONTAL_ALIGNMENT_LEFT, gw + 4, 10, sb_col)
