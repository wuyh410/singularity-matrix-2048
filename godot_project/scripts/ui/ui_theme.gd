class_name UiTheme
extends RefCounted
## Centralized Cyberpunk Color Semantics (GDD 8.2), Crisp HiDPI Font & High-Contrast Tactile Buttons

const BG_DEEP: Color = Color("#090D16")
const BG_PANEL: Color = Color(0.06, 0.09, 0.16, 0.94)
const BG_CARD: Color = Color("#111827")
const BORDER_SUBTLE: Color = Color(0.58, 0.64, 0.72, 0.28)
const TEXT_MAIN: Color = Color("#F8FAFC")
const TEXT_MUTED: Color = Color("#94A3B8")

const ATK_RED: Color = Color("#FF4D4F")
const SHD_CYAN: Color = Color("#00E5FF")
const NOVA_GOLD: Color = Color("#FACC15")
const VOID_PURPLE: Color = Color("#A855F7")
const ICE_BLUE: Color = Color("#7AA2F7")
const TOXIC_GREEN: Color = Color("#4ADE80")
const AMBER_FORGE: Color = Color("#F59E0B")


static func build_theme() -> Theme:
	var theme: Theme = Theme.new()
	var sys_font: SystemFont = SystemFont.new()
	sys_font.font_names = PackedStringArray([
		"Microsoft YaHei UI",
		"Microsoft YaHei",
		"PingFang SC",
		"Noto Sans SC",
		"SimHei",
		"Segoe UI",
		"Sans-Serif",
	])
	sys_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	sys_font.hinting = TextServer.HINTING_LIGHT
	sys_font.oversampling = 2.0
	sys_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	theme.default_font = sys_font
	theme.default_font_size = 14

	var btn_normal: StyleBoxFlat = make_tactile_button(Color("#1C2B47"), Color("#38BDF8"), 9, 2, 3)
	var btn_hover: StyleBoxFlat = make_tactile_button(Color("#273D66"), SHD_CYAN, 9, 2, 3)
	btn_hover.shadow_color = Color(0.0, 0.90, 1.0, 0.28)
	btn_hover.shadow_size = 5
	var btn_pressed: StyleBoxFlat = make_tactile_button(Color("#0F172A"), NOVA_GOLD, 9, 2, 2)
	var btn_disabled: StyleBoxFlat = make_tactile_button(Color(0.07, 0.10, 0.16, 0.78), Color("#334155"), 9, 1, 1)

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)
	theme.set_stylebox("focus", "Button", btn_hover)
	theme.set_color("font_color", "Button", TEXT_MAIN)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", NOVA_GOLD)
	theme.set_color("font_disabled_color", "Button", Color("#64748B"))
	theme.set_color("font_outline_color", "Button", Color(0.02, 0.04, 0.08, 0.92))
	theme.set_constant("outline_size", "Button", 2)
	theme.set_color("font_color", "Label", TEXT_MAIN)
	return theme


static func make_panel(bg: Color, border: Color, radius: int = 10, border_w: int = 1) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb


static func make_tactile_button(bg: Color, border: Color, radius: int = 9, border_w: int = 2, bottom_w: int = 3) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = bottom_w
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func style_primary_button(btn: Button, accent: Color) -> void:
	var bg_n: Color = Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.24, 0.96).lerp(Color("#16233B"), 0.45)
	var bg_h: Color = bg_n.lightened(0.18)
	var n: StyleBoxFlat = make_tactile_button(bg_n, accent, 10, 2, 4)
	n.shadow_color = Color(accent.r, accent.g, accent.b, 0.22)
	n.shadow_size = 4
	var h: StyleBoxFlat = make_tactile_button(bg_h, Color.WHITE, 10, 2, 4)
	h.shadow_color = Color(accent.r, accent.g, accent.b, 0.40)
	h.shadow_size = 6
	var p: StyleBoxFlat = make_tactile_button(Color("#090D16"), accent, 10, 2, 2)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 14)
