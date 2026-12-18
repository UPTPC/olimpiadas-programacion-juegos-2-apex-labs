extends RefCounted
class_name AAATypography
## Triple-A Motorsport Typography System (Need for Speed / Forza style)
## Uses crisp geometric bold & italic system fonts (Bahnschrift / Segoe UI / Arial)
## with LCD antialiasing so every title, speedometer digit & button looks razor-sharp.

static var _title_font: SystemFont = null
static var _bold_font: SystemFont = null
static var _reg_font: SystemFont = null

static func get_title_font() -> Font:
	if OS.has_feature("web"):
		return ThemeDB.fallback_font
	if not _title_font:
		_title_font = SystemFont.new()
		_title_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial Black", "Impact"])
		_title_font.font_weight = 900
		_title_font.font_italic = true
		_title_font.antialiasing = TextServer.FONT_ANTIALIASING_LCD
		_title_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return _title_font

static func get_bold_font() -> Font:
	if OS.has_feature("web"):
		return ThemeDB.fallback_font
	if not _bold_font:
		_bold_font = SystemFont.new()
		_bold_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
		_bold_font.font_weight = 700
		_bold_font.font_italic = false
		_bold_font.antialiasing = TextServer.FONT_ANTIALIASING_LCD
		_bold_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return _bold_font

static func get_regular_font() -> Font:
	if OS.has_feature("web"):
		return ThemeDB.fallback_font
	if not _reg_font:
		_reg_font = SystemFont.new()
		_reg_font.font_names = PackedStringArray(["Segoe UI", "Bahnschrift", "Arial"])
		_reg_font.font_weight = 500
		_reg_font.font_italic = false
		_reg_font.antialiasing = TextServer.FONT_ANTIALIASING_LCD
		_reg_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return _reg_font

static func build_aaa_theme() -> Theme:
	var th := Theme.new()
	th.default_font = get_regular_font()
	th.default_font_size = 14
	th.set_font("font", "Button", get_bold_font())
	th.set_font("font", "Label", get_bold_font())
	th.set_font("font", "LineEdit", get_bold_font())
	return th
