class_name TileView
extends Control
## Visual representation of a single TileState with custom GLSL holographic metallic shader,
## v2.1 Color Semantics (Hue = Attribute, Brightness & Material = Value Tier), & 90ms merge flash.

var tile_state: TileState
var compact_mode: bool = false

var _shader_rect: ColorRect
var _tile_mat: ShaderMaterial
const STRIKE = preload("res://assets/tiles/strike.svg")
const GUARD = preload("res://assets/tiles/guard.svg")
const CHARGE = preload("res://assets/tiles/charge.svg")
var _plate := TextureRect.new()
var _val_label: Label
var _badge_tl: Label
var _badge_tr: Label
var _badge_bottom: Label
var _ice_overlay: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shader_rect = ColorRect.new()
	_shader_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shader_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shader_rect)

	var shader: Shader = load("res://shaders/tile_holo_glow.gdshader")
	if shader != null:
		_tile_mat = ShaderMaterial.new()
		_tile_mat.shader = shader
		_shader_rect.material = _tile_mat

	_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate)
	_val_label = Label.new()
	_val_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_val_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_val_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.92))
	_val_label.add_theme_constant_override("outline_size", 4)
	_val_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_val_label)

	_badge_tl = _make_badge(HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	_badge_tr = _make_badge(HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_TOP)
	_badge_bottom = _make_badge(HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_BOTTOM)
	add_child(_badge_tl)
	add_child(_badge_tr)
	add_child(_badge_bottom)

	_ice_overlay = _IceCrackLayer.new()
	_ice_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ice_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ice_overlay.visible = false
	add_child(_ice_overlay)


func _make_badge(h_align: HorizontalAlignment, v_align: VerticalAlignment) -> Label:
	var lbl: Label = Label.new()
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lbl.offset_left = 5
	lbl.offset_right = -5
	lbl.offset_top = 3
	lbl.offset_bottom = -3
	lbl.horizontal_alignment = h_align
	lbl.vertical_alignment = v_align
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.85))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func setup(state: TileState, is_compact: bool) -> void:
	tile_state = state
	compact_mode = is_compact
	_refresh_visual()


func _refresh_visual() -> void:
	if tile_state == null:
		return

	var v: int = tile_state.val
	var abs_v: int = absi(v)
	var bg: Color = Color("#1F2937")
	var accent: Color = Color("#64748B")
	var text_col: Color = Color.WHITE
	var tier_lvl: float = 0.0
	var sp_mode: float = 0.0

	_plate.texture = null
	_badge_tl.text = ""
	_badge_tr.text = ""
	_badge_bottom.text = ""

	if tile_state.is_stone:
		bg = Color("#2D3748")
		accent = Color("#bcb5ae")
		_val_label.text = "碎石"
		text_col = Color("#CBD5E1")
	elif tile_state.is_bomb:
		bg = Color("#450A0A")
		accent = UiTheme.ATK_RED
		tier_lvl = 1.0
		_val_label.text = str(v)
		_plate.texture = CHARGE
		_badge_tl.text = "引信"
		_badge_bottom.text = "%d步爆" % tile_state.bomb_turns
		_badge_bottom.add_theme_color_override("font_color", Color("#FCA5A5"))
	elif v < 0:
		bg = Color("#2E064E")
		accent = UiTheme.VOID_PURPLE
		tier_lvl = 1.0
		sp_mode = 3.0
		_val_label.text = str(v)
		text_col = Color("#F3E8FF")
		_badge_tr.text = "反"
		_badge_tr.add_theme_color_override("font_color", Color("#D8B4FE"))
	elif tile_state.is_anvil:
		bg = Color("#451A03")
		accent = UiTheme.AMBER_FORGE
		tier_lvl = 2.0
		_val_label.text = str(v)
		_badge_tl.text = "铁砧"
		_badge_tl.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)
	elif tile_state.is_aegis:
		bg = Color("#1E293B")
		accent = UiTheme.NOVA_GOLD
		tier_lvl = 2.0
		sp_mode = 4.0
		_val_label.text = str(v)
		_badge_tl.text = "⚔"
		_badge_tr.text = "🛡"
		_badge_bottom.text = "双效" if not compact_mode else ""
		_badge_bottom.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)
	elif tile_state.is_prism:
		bg = Color("#1E1B4B")
		accent = UiTheme.SHD_CYAN
		tier_lvl = 1.0
		sp_mode = 2.0
		_val_label.text = "★"
		text_col = Color.WHITE
		_badge_bottom.text = "幻影" if not compact_mode else "通配"
		_badge_bottom.add_theme_color_override("font_color", Color("#BAE6FD"))
	elif tile_state.is_holo:
		bg = Color(0.02, 0.32, 0.42, 0.85)
		accent = UiTheme.SHD_CYAN
		tier_lvl = 1.0
		sp_mode = 1.0
		_val_label.text = str(v)
		_badge_tl.text = "全息"
		_badge_bottom.text = "%d步" % tile_state.holo_turns
		_badge_bottom.add_theme_color_override("font_color", UiTheme.SHD_CYAN)
	else:
		var is_red: bool = (tile_state.color_type == "red")
		_plate.texture = STRIKE if is_red else GUARD
		if abs_v <= 4:
			bg = Color("#3A131A") if is_red else Color("#0B2A3B")
			accent = Color("#DC2626") if is_red else Color("#0284C7")
			tier_lvl = 0.0
			text_col = Color("#FEE2E2") if is_red else Color("#E0F2FE")
		elif abs_v <= 32:
			bg = Color("#7F1D1D") if is_red else Color("#0C4A6E")
			accent = UiTheme.ATK_RED if is_red else UiTheme.SHD_CYAN
			tier_lvl = 1.0
			text_col = Color.WHITE
			_badge_tr.text = "⚔" if is_red else "🛡"
			_badge_tr.add_theme_color_override("font_color", Color("#FCA5A5") if is_red else Color("#7DD3FC"))
		else:
			bg = Color("#991B1B") if is_red else Color("#0369A1")
			accent = UiTheme.NOVA_GOLD
			tier_lvl = 2.0
			text_col = Color("#FEF08A")
			_badge_tr.text = "⚔" if is_red else "🛡"
			_badge_tr.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)
		_val_label.text = str(v)

	if tile_state.is_flask:
		accent = UiTheme.TOXIC_GREEN
		_badge_bottom.text = "🧪%d步" % tile_state.flask_turns
		_badge_bottom.add_theme_color_override("font_color", UiTheme.TOXIC_GREEN)

	if tile_state.is_crit:
		accent = UiTheme.NOVA_GOLD
		tier_lvl = 2.0
		_badge_tl.text = "2×"
		_badge_tl.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)

	if _tile_mat != null:
		_tile_mat.set_shader_parameter("base_color", bg)
		_tile_mat.set_shader_parameter("accent_color", accent)
		_tile_mat.set_shader_parameter("tier_level", tier_lvl)
		_tile_mat.set_shader_parameter("special_mode", sp_mode)
	_shader_rect.color = bg

	var font_sz: int = 25 if not compact_mode else 19
	if _val_label.text.length() >= 3:
		font_sz = 19 if not compact_mode else 15
	if tile_state.is_stone:
		font_sz = 14 if not compact_mode else 12
	_val_label.add_theme_font_size_override("font_size", font_sz)
	_val_label.add_theme_color_override("font_color", text_col)

	_ice_overlay.visible = tile_state.frozen_turns > 0
	if tile_state.frozen_turns > 0:
		_badge_bottom.text = "❄撞%d" % tile_state.ice_hp
		_badge_bottom.add_theme_color_override("font_color", Color.WHITE)


func play_merge_pop(delay: float = 0.0) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout

	pivot_offset = size * 0.5
	var tw: Tween = create_tween()
	scale = Vector2(1.13, 0.88)
	tw.tween_property(self, "scale", Vector2(0.97, 1.10), 0.055).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _tile_mat != null:
		_tile_mat.set_shader_parameter("flash_amount", 0.85)
		var tw_f: Tween = create_tween()
		tw_f.tween_method(func(val: float) -> void:
			_tile_mat.set_shader_parameter("flash_amount", val)
		, 0.85, 0.0, 0.12)


func play_spawn_pop() -> void:
	pivot_offset = size * 0.5
	scale = Vector2(0.35, 0.35)
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


class _IceCrackLayer extends Control:
	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.48, 0.64, 0.97, 0.45), true)
		draw_rect(r.grow(-1.0), Color("#BAE6FD"), false, 2.5)
		var c: Color = Color(1.0, 1.0, 1.0, 0.88)
		draw_line(Vector2(6, 6), Vector2(size.x * 0.42, size.y * 0.35), c, 1.8)
		draw_line(Vector2(size.x * 0.42, size.y * 0.35), Vector2(size.x * 0.28, size.y * 0.62), c, 1.5)
		draw_line(Vector2(size.x - 6, 8), Vector2(size.x * 0.62, size.y * 0.44), c, 1.8)
		draw_line(Vector2(size.x * 0.62, size.y * 0.44), Vector2(size.x * 0.78, size.y * 0.72), c, 1.5)
