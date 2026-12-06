class_name UiTheme
extends RefCounted
## Centralized Cyberpunk Color Semantics (GDD 8.2), Crisp HiDPI Font & High-Contrast Tactile Buttons

const BG_DEEP: Color = Color("#19191e")
const BG_PANEL: Color = Color("#302b44f5")
const BG_CARD: Color = Color("#282528")
const BORDER_SUBTLE: Color = Color("#b8a1c783")
const TEXT_MAIN: Color = Color("#fff1db")
const TEXT_MUTED: Color = Color("#bcb5ae")

const ATK_RED: Color = Color("#ff8182")
const SHD_CYAN: Color = Color("#8de3d7")
const NOVA_GOLD: Color = Color("#ffcf78")
const VOID_PURPLE: Color = Color("#c39ac9")
const ICE_BLUE: Color = Color("#a2c9dd")
const TOXIC_GREEN: Color = Color("#9ac998")
const AMBER_FORGE: Color = Color("#e7ad72")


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

	var btn_hover: StyleBoxFlat = make_tactile_button(Color("#50413a"), SHD_CYAN, 9, 2, 3)
	btn_hover.shadow_color = Color(0.0, 0.90, 1.0, 0.28)
	btn_hover.shadow_size = 5
	var btn_pressed: StyleBoxFlat = make_tactile_button(Color("#0F172A"), NOVA_GOLD, 9, 2, 2)
	var btn_disabled: StyleBoxFlat = make_tactile_button(Color(0.07, 0.10, 0.16, 0.78), Color("#334155"), 9, 1, 1)

	theme.set_stylebox("normal", "Button", painted_style(preload("res://assets/interface/ink.svg")))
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
	var p: StyleBoxFlat = make_tactile_button(Color("#19191e"), accent, 10, 2, 2)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 14)


static func painted_style(texture: Texture2D) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_texture_margin(side, 14)
		style.set_content_margin(side, 8 if side in [SIDE_LEFT, SIDE_RIGHT] else 4)
	return style


static func painted_button(button: Button, paper: bool = false) -> void:
	var texture: Texture2D = preload("res://assets/interface/paper.svg") if paper else preload("res://assets/interface/seal.svg")
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := painted_style(texture)
		match state:
			"hover": style.modulate_color = Color(1.1, 1.08, 1.02)
			"pressed": style.modulate_color = Color(0.82, 0.77, 0.7)
			"disabled": style.modulate_color = Color(0.62, 0.61, 0.59)
		button.add_theme_stylebox_override(state, style)
	var ink := Color("#372820") if paper else Color("#fff1d4")
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(key, ink)
	button.add_theme_constant_override("outline_size", 0)
