extends Control
class_name NFSTachometer
## Photorealistic Apex Velocity Instrument Cluster & Live Control Telemetry:
##   - Translucent circular glass RPM dial with numbered 1..10 ticks & crimson redline
##   - Crisp 3-digit digital KM/H readout + rounded Gear badge (AAA Motorsport Typography)
##   - Left-attached curved segmented Boost/Nitro wing gauge with needle
##   - Integrated real-time Steering Wheel + Gas/Brake Pedal bars so controls feel alive!

const AAAType = preload("res://aaa_typography.gd")

var speed_kmh: int = 0
var gear: int = 1
var rpm_ratio: float = 0.0
var nitro_ratio: float = 1.0
var is_boosting: bool = false

# Live real-time driver control inputs
var throttle_in: float = 0.0
var brake_in: float = 0.0
var steer_in: float = 0.0
var drift_in: bool = false

func set_values(kmh: int, g: int, rpm: float, nitro: float, boosting: bool, thr: float = 0.0, brk: float = 0.0, str_val: float = 0.0, drf: bool = false) -> void:
	speed_kmh = kmh
	gear = g
	rpm_ratio = clampf(rpm, 0.0, 1.0)
	nitro_ratio = clampf(nitro / 100.0, 0.0, 1.0)
	is_boosting = boosting
	throttle_in = clampf(thr, 0.0, 1.0)
	brake_in = clampf(brk, 0.0, 1.0)
	steer_in = clampf(str_val, -1.0, 1.0)
	drift_in = drf
	queue_redraw()

func _draw() -> void:
	var fnt: Font = AAAType.get_bold_font()
	var title_fnt: Font = AAAType.get_title_font()
	# Main circular RPM dial sits on the right side of the 350x220 widget
	var c := Vector2(size.x - 108.0, size.y - 106.0)
	var r: float = 82.0
	var start_a: float = deg_to_rad(135.0)
	var sweep: float = deg_to_rad(250.0)

	# --- 1. LEFT-ATTACHED CURVED NITRO / BOOST WING GAUGE (Apex Velocity Style!) ---
	var wing_c: Vector2 = c + Vector2(-88.0, 26.0)
	var wing_r: float = 72.0
	var w_start: float = deg_to_rad(180.0)
	var w_end: float = deg_to_rad(256.0)
	# Wing dark translucent housing
	draw_arc(wing_c, wing_r - 12.0, w_start, w_end, 24, Color(0.05, 0.08, 0.14, 0.72), 26.0, true)
	draw_arc(wing_c, wing_r + 1.0, w_start, w_end, 24, Color(0.75, 0.90, 1.0, 0.70), 2.0, true)

	# Segmented cyan-blue Boost bars (5 blocks)
	var segs: int = 5
	for si in range(segs):
		var t0: float = float(si) / float(segs)
		var t1: float = float(si + 1) / float(segs) - 0.035
		var a0: float = lerpf(w_start, w_end, t0)
		var a1: float = lerpf(w_start, w_end, t1)
		var filled: bool = nitro_ratio >= (t0 + 0.05)
		var scol: Color = Color(0.28, 0.96, 1.0, 0.95) if is_boosting else (Color(0.14, 0.76, 1.0, 0.92) if filled else Color(0.16, 0.22, 0.30, 0.55))
		draw_arc(wing_c, wing_r - 12.0, a0, a1, 8, scol, 16.0, true)

	# Nitro gauge mini pivot & needle + unmistakable percentage & INTRO key prompt!
	var n_ang: float = lerpf(w_start, w_end, nitro_ratio)
	var n_pivot: Vector2 = wing_c + Vector2(-12.0, 32.0)
	draw_line(n_pivot, wing_c + Vector2(cos(n_ang), sin(n_ang)) * (wing_r - 8.0), Color(0.92, 0.98, 1.0, 0.95), 2.2, true)
	draw_circle(n_pivot, 6.0, Color(0.08, 0.12, 0.18, 0.95))
	draw_arc(n_pivot, 6.0, 0.0, TAU, 16, Color(0.95, 0.98, 1.0, 0.9), 2.0, true)
	var pct: int = int(round(nitro_ratio * 100.0))
	var n_label: String = "N2O %d%% [INTRO]" % pct
	var n_col: Color = Color(0.35, 1.0, 1.0) if (nitro_ratio > 0.20) else Color(0.75, 0.42, 0.35)
	draw_string(fnt, wing_c + Vector2(-84.0, 12.0), n_label, HORIZONTAL_ALIGNMENT_LEFT, 120.0, 11, n_col)

	# --- 2. MAIN TRANSLUCENT GLASS TACHOMETER DIAL ---
	draw_circle(c, r + 6.0, Color(0.05, 0.07, 0.11, 0.68))

	# GP Pro Steering Wheel 10-LED Shift Light Bar above the dial (4 Green -> 3 Red -> 3 Blue!)
	var led_count: int = 10
	var led_w: float = 9.0
	var led_gap: float = 3.0
	var strip_w: float = float(led_count) * led_w + float(led_count - 1) * led_gap
	var strip_x: float = c.x - strip_w * 0.5
	var strip_y: float = c.y - r - 18.0
	draw_rect(Rect2(strip_x - 5.0, strip_y - 3.0, strip_w + 10.0, 12.0), Color(0.05, 0.06, 0.09, 0.88), true)
	draw_rect(Rect2(strip_x - 5.0, strip_y - 3.0, strip_w + 10.0, 12.0), Color(0.55, 0.62, 0.72, 0.45), false, 1.0)
	var shift_blink: bool = rpm_ratio > 0.88 and (int(Time.get_ticks_msec() / 65) % 2 == 0)
	for li in range(led_count):
		var thresh: float = 0.42 + float(li) * 0.055
		var lit: bool = (rpm_ratio >= thresh) and (not (rpm_ratio > 0.88 and shift_blink))
		var l_col: Color
		if li < 4:
			l_col = Color(0.18, 0.96, 0.42, 0.98) if lit else Color(0.10, 0.20, 0.14, 0.65)
		elif li < 7:
			l_col = Color(1.0, 0.20, 0.18, 0.98) if lit else Color(0.24, 0.10, 0.10, 0.65)
		else:
			l_col = Color(0.24, 0.84, 1.0, 0.98) if lit else Color(0.10, 0.18, 0.26, 0.65)
		draw_rect(Rect2(strip_x + float(li) * (led_w + led_gap), strip_y, led_w, 6.0), l_col, true)

	var redline_flash: bool = rpm_ratio > 0.88 and (int(Time.get_ticks_msec() / 75) % 2 == 0)
	var bezel_col: Color = Color(1.0, 0.20, 0.18, 0.98) if redline_flash else Color(0.88, 0.92, 0.96, 0.80)
	draw_arc(c, r + 6.0, 0.0, TAU, 56, bezel_col, 3.2 if redline_flash else 2.2, true)
	draw_arc(c, r - 22.0, 0.0, TAU, 48, Color(0.65, 0.74, 0.84, 0.20), 1.2, true)

	# Background RPM track
	draw_arc(c, r - 6.0, start_a, start_a + sweep, 48, Color(0.16, 0.20, 0.26, 0.65), 11.0, true)

	# Redline zone (8..10)
	var red_start: float = start_a + sweep * 0.78
	draw_arc(c, r - 6.0, red_start, start_a + sweep, 20, Color(0.95, 0.14, 0.18, 0.55), 11.0, true)

	# Active RPM glowing sweep
	var rpm_end: float = start_a + sweep * maxf(rpm_ratio, 0.02)
	var rpm_col: Color = Color(0.96, 0.98, 1.0, 0.95)
	if rpm_ratio > 0.78:
		rpm_col = Color(1.0, 0.16, 0.20, 0.98)
	elif is_boosting:
		rpm_col = Color(0.24, 0.94, 1.0, 0.98)
	draw_arc(c, r - 6.0, start_a, rpm_end, 48, rpm_col, 9.0, true)

	# Numbered RPM ticks (1..10) just like Apex Velocity!
	for i in range(11):
		var frac: float = float(i) / 10.0
		var a: float = start_a + sweep * frac
		var p1: Vector2 = c + Vector2(cos(a), sin(a)) * (r - 13.0)
		var p2: Vector2 = c + Vector2(cos(a), sin(a)) * (r + 1.0)
		var is_red: bool = i >= 8
		var t_col: Color = Color(1.0, 0.22, 0.24) if is_red else Color(0.94, 0.96, 1.0, 0.92)
		draw_line(p1, p2, t_col, 2.0, true)

		if i > 0:
			var np: Vector2 = c + Vector2(cos(a), sin(a)) * (r - 22.0)
			draw_string(fnt, np + Vector2(-7.0, 4.0), str(i), HORIZONTAL_ALIGNMENT_CENTER, 14.0, 10, t_col)

	# Analog RPM indicator tip on outer ring
	var tip_in: Vector2 = c + Vector2(cos(rpm_end), sin(rpm_end)) * (r - 17.0)
	var tip_out: Vector2 = c + Vector2(cos(rpm_end), sin(rpm_end)) * (r + 5.0)
	draw_line(tip_in, tip_out, Color(1.0, 0.26, 0.18), 3.2, true)

	# 3-Digit Digital KM/H Readout ("079", "248") in AAA Bold-Italic Motorsport Font
	var spd_str: String = "%03d" % mini(speed_kmh, 999)
	draw_string(title_fnt, c + Vector2(-56.0, 9.0), spd_str, HORIZONTAL_ALIGNMENT_CENTER, 112.0, 42, Color(1.0, 1.0, 1.0))
	draw_string(fnt, c + Vector2(-30.0, 26.0), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 60.0, 11, Color(0.76, 0.84, 0.92))

	# Clean Rounded-Style Gear Badge
	var gr := Rect2(c + Vector2(-15.0, 34.0), Vector2(30.0, 26.0))
	draw_rect(gr, Color(0.14, 0.18, 0.24, 0.90), true)
	draw_rect(gr, Color(0.92, 0.95, 1.0, 0.85), false, 1.8)
	draw_string(title_fnt, c + Vector2(-15.0, 53.0), str(gear), HORIZONTAL_ALIGNMENT_CENTER, 30.0, 18, Color(1.0, 1.0, 1.0))

	# --- 3. REAL-LIFE DRIVER CONTROL CLUSTER (Live Steering Wheel + Gas/Brake Pedals) ---
	var ctrl_origin: Vector2 = Vector2(18.0, size.y - 68.0)
	# Mini Steering Wheel that rotates live with A/D input!
	var wc: Vector2 = ctrl_origin + Vector2(24.0, 24.0)
	var wr: float = 19.0
	draw_circle(wc, wr + 3.0, Color(0.05, 0.07, 0.11, 0.72))
	draw_arc(wc, wr, 0.0, TAU, 28, Color(0.88, 0.92, 0.96, 0.92), 3.4, true)
	# Red top-center motorsport stripe on steering wheel
	var steer_ang: float = -steer_in * 1.45 - PI * 0.5
	var top_pt: Vector2 = wc + Vector2(cos(steer_ang), sin(steer_ang)) * wr
	draw_circle(top_pt, 3.0, Color(1.0, 0.22, 0.16))
	# 3 Steering wheel spokes
	for sa_off in [PI * 0.5, -PI * 0.18, PI + PI * 0.18]:
		var sa: float = steer_ang + float(sa_off) + PI * 0.5
		draw_line(wc, wc + Vector2(cos(sa), sin(sa)) * (wr - 2.0), Color(0.70, 0.75, 0.82, 0.85), 2.5, true)
	draw_circle(wc, 4.5, Color(0.22, 0.25, 0.30))

	# Live Gas (Green) & Brake (Red) Pedal Bars
	var ped_x: float = ctrl_origin.x + 56.0
	var ped_y: float = ctrl_origin.y + 4.0
	var ped_h: float = 40.0
	# Brake bar
	draw_rect(Rect2(ped_x, ped_y, 11.0, ped_h), Color(0.08, 0.10, 0.14, 0.78), true)
	if brake_in > 0.02:
		var bh: float = ped_h * brake_in
		draw_rect(Rect2(ped_x + 1.0, ped_y + ped_h - bh, 9.0, bh), Color(1.0, 0.18, 0.18, 0.95), true)
	draw_rect(Rect2(ped_x, ped_y, 11.0, ped_h), Color(0.75, 0.80, 0.86, 0.55), false, 1.2)
	draw_string(fnt, Vector2(ped_x - 1.0, ped_y + ped_h + 12.0), "F", HORIZONTAL_ALIGNMENT_CENTER, 13.0, 10, Color(1.0, 0.45, 0.45))

	# Throttle bar
	var gx: float = ped_x + 17.0
	draw_rect(Rect2(gx, ped_y, 11.0, ped_h), Color(0.08, 0.10, 0.14, 0.78), true)
	if throttle_in > 0.02:
		var gh: float = ped_h * throttle_in
		draw_rect(Rect2(gx + 1.0, ped_y + ped_h - gh, 9.0, gh), Color(0.18, 0.96, 0.44, 0.95), true)
	draw_rect(Rect2(gx, ped_y, 11.0, ped_h), Color(0.75, 0.80, 0.86, 0.55), false, 1.2)
	draw_string(fnt, Vector2(gx - 1.0, ped_y + ped_h + 12.0), "A", HORIZONTAL_ALIGNMENT_CENTER, 13.0, 10, Color(0.35, 1.0, 0.55))

	# Handbrake / Drift live badge
	if drift_in:
		draw_string(fnt, Vector2(ctrl_origin.x + 2.0, ctrl_origin.y - 6.0), "DRIFT", HORIZONTAL_ALIGNMENT_LEFT, 55.0, 11, Color(1.0, 0.65, 0.16))
