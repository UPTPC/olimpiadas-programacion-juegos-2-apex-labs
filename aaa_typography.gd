extends RefCounted
class_name AAATypography
## Minimalist Adult Motorsport Design System (Gran Turismo 7 / Forza / F1 24 aesthetic)
## Palette: Matte Obsidian (#0A0C10) + Pure White (#F6F7F9) + Titanium Silver (#8E97A6) + Motorsport Crimson (#DC1E28)

const FONT_BOLD_PATH: String = "res://assets_pro/fonts/Rajdhani-Bold.ttf"
const FONT_SEMI_PATH: String = "res://assets_pro/fonts/Rajdhani-SemiBold.ttf"

const COL_BG_DARK: Color = Color(0.042, 0.048, 0.062, 0.86)
const COL_SURFACE: Color = Color(0.078, 0.086, 0.106, 0.92)
const COL_HAIRLINE: Color = Color(1.0, 1.0, 1.0, 0.15)
const COL_TEXT_MAIN: Color = Color(0.96, 0.97, 0.99)
const COL_TEXT_MUTED: Color = Color(0.58, 0.62, 0.69)
const COL_ACCENT_RED: Color = Color(0.86, 0.12, 0.16)

static var _title_font: Font = null
static var _bold_font: Font = null
static var _reg_font: Font = null

static func _load_base_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f := load(path) as Font
		if f:
			return f
	return ThemeDB.fallback_font

static func get_title_font() -> Font:
	if not _title_font:
		var fv := FontVariation.new()
		fv.base_font = _load_base_font(FONT_BOLD_PATH)
		fv.variation_transform = Transform2D(Vector2(1.02, 0.0), Vector2(-0.10, 1.0), Vector2.ZERO)
		fv.spacing_glyph = 2
		_title_font = fv
	return _title_font

static func get_bold_font() -> Font:
	if not _bold_font:
		var fv := FontVariation.new()
		fv.base_font = _load_base_font(FONT_BOLD_PATH)
		fv.spacing_glyph = 1
		_bold_font = fv
	return _bold_font

static func get_regular_font() -> Font:
	if not _reg_font:
		var fv := FontVariation.new()
		fv.base_font = _load_base_font(FONT_SEMI_PATH)
		fv.spacing_glyph = 1
		_reg_font = fv
	return _reg_font

static func build_aaa_theme() -> Theme:
	var th := Theme.new()
	th.default_font = get_regular_font()
	th.default_font_size = 18
	th.set_font("font", "Button", get_bold_font())
	th.set_font("font", "Label", get_bold_font())
	th.set_font("font", "LineEdit", get_bold_font())
	return th

static func make_luxury_panel(accent: Color = Color(1.0, 1.0, 1.0, 0.16), radius: int = 8, pad_h: int = 18, pad_v: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BG_DARK
	sb.border_color = Color(accent.r, accent.g, accent.b, minf(accent.a, 0.28))
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0.0, 6.0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

static func style_luxury_button(btn: Button, accent: Color = COL_ACCENT_RED, is_primary: bool = false, radius: int = 6) -> void:
	btn.add_theme_font_override("font", get_bold_font())
	btn.add_theme_color_override("font_color", COL_TEXT_MAIN)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.88, 0.90, 0.94))
	btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.45, 0.50))

	var sb := StyleBoxFlat.new()
	if is_primary:
		sb.bg_color = accent
		sb.border_color = accent.lightened(0.20)
		sb.set_border_width_all(1)
		sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.28)
		sb.shadow_size = 10
		sb.shadow_offset = Vector2(0.0, 3.0)
	else:
		sb.bg_color = COL_SURFACE
		sb.border_color = COL_HAIRLINE
		sb.set_border_width_all(1)
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0.0, 2.0)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8

	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = accent.lightened(0.10) if is_primary else Color(0.14, 0.155, 0.185, 0.96)
	sbh.border_color = Color(1.0, 1.0, 1.0, 0.45)

	var sbp := sb.duplicate() as StyleBoxFlat
	sbp.bg_color = accent.darkened(0.18) if is_primary else Color(0.055, 0.062, 0.078, 0.98)
	sbp.border_color = Color(1.0, 1.0, 1.0, 0.30)
	sbp.shadow_size = 2

	var sbd := sb.duplicate() as StyleBoxFlat
	sbd.bg_color = Color(0.09, 0.10, 0.12, 0.72)
	sbd.border_color = Color(1.0, 1.0, 1.0, 0.08)
	sbd.shadow_size = 0

	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sbh)
	btn.add_theme_stylebox_override("pressed", sbp)
	btn.add_theme_stylebox_override("disabled", sbd)
	btn.add_theme_stylebox_override("focus", sbh)
