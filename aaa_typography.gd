extends RefCounted
class_name AAATypography
## Triple-A Motorsport Typography System (Need for Speed / Forza style)
## Uses crisp geometric bold & italic system fonts (Bahnschrift / Segoe UI / Arial)
## with LCD antialiasing so every title, speedometer digit & button looks razor-sharp.

static var _title_font: Font = null
static var _bold_font: Font = null
static var _reg_font: Font = null

static func get_title_font() -> Font:
	if not _title_font:
		if OS.has_feature("web"):
			var fv := FontVariation.new()
			fv.base_font = ThemeDB.fallback_font
			fv.variation_embolden = 0.65
			fv.variation_transform = Transform2D(Vector2(1.03, 0.0), Vector2(-0.16, 1.0), Vector2.ZERO)
			fv.spacing_glyph = 2
			_title_font = fv
		else:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial Black", "Impact"])
			sf.font_weight = 900
			sf.font_italic = true
			sf.antialiasing = TextServer.FONT_ANTIALIASING_LCD
			sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
			_title_font = sf
	return _title_font

static func get_bold_font() -> Font:
	if not _bold_font:
		if OS.has_feature("web"):
			var fv := FontVariation.new()
			fv.base_font = ThemeDB.fallback_font
			fv.variation_embolden = 0.42
			fv.spacing_glyph = 1
			_bold_font = fv
		else:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
			sf.font_weight = 700
			sf.font_italic = false
			sf.antialiasing = TextServer.FONT_ANTIALIASING_LCD
			sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
			_bold_font = sf
	return _bold_font

static func get_regular_font() -> Font:
	if not _reg_font:
		if OS.has_feature("web"):
			var fv := FontVariation.new()
			fv.base_font = ThemeDB.fallback_font
			fv.variation_embolden = 0.14
			_reg_font = fv
		else:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["Segoe UI", "Bahnschrift", "Arial"])
			sf.font_weight = 500
			sf.font_italic = false
			sf.antialiasing = TextServer.FONT_ANTIALIASING_LCD
			sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
			_reg_font = sf
	return _reg_font

static func build_aaa_theme() -> Theme:
	var th := Theme.new()
	th.default_font = get_regular_font()
	th.default_font_size = 14
	th.set_font("font", "Button", get_bold_font())
	th.set_font("font", "Label", get_bold_font())
	th.set_font("font", "LineEdit", get_bold_font())
	return th
