class_name EnemyStage
extends Control
## Zone 2: Framed Cyber-Anime Enemy/Boss Portrait with Hit-Flash & Recoil,
## Delayed Gold HP Drain Trail Bar, 50% Phase Lock Tick, & Prominent Countdown Box.

var _enemy: EnemyController = null
var _portrait_frame: PanelContainer
var _portrait_tex: TextureRect
var _crest := TextureRect.new()
var _crest_id := ""
var _flash_mat: ShaderMaterial
var _name_lbl: Label
var _tier_lbl: Label
var _hp_trail_bar: ProgressBar
var _hp_bar: ProgressBar
var _hp_text: Label
var _phase_line: ColorRect
var _intent_panel: PanelContainer
var _intent_lbl: Label
var _countdown_box: PanelContainer
var _countdown_lbl: Label
var _status_lbl: Label
var _last_hp: int = -1
var _last_phase: int = 1
var _breath_t: float = 0.0
var _lunging: bool = false


func _ready() -> void:
	_build_ui()


func _process(delta: float) -> void:
	_breath_t += delta * 2.4
	if _portrait_tex != null and not _lunging:
		_portrait_tex.position.y = sin(_breath_t) * 2.5
		if _enemy != null and _enemy.countdown <= 1:
			# Aggressive wind-up tremble when enemy is about to strike next step
			_portrait_tex.position.x = sin(_breath_t * 14.0) * 2.4
		else:
			_portrait_tex.position.x = 0.0

	if _enemy != null and _countdown_box != null and _intent_panel != null:
		if _enemy.countdown <= 1:
			var pulse: float = 0.5 + 0.5 * sin(_breath_t * 4.2)
			_countdown_box.pivot_offset = _countdown_box.size * 0.5
			_countdown_box.scale = Vector2.ONE * (1.0 + 0.11 * pulse)
			var border_c: Color = UiTheme.ATK_RED.lerp(UiTheme.NOVA_GOLD, pulse)
			_intent_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#450A0A"), border_c, 8, 2))
		else:
			_countdown_box.scale = Vector2.ONE


func play_attack_lunge() -> void:
	if _portrait_frame == null:
		return
	_lunging = true
	_portrait_frame.pivot_offset = _portrait_frame.size * 0.5
	var orig_y: float = _portrait_frame.position.y
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(_portrait_frame, "position:y", orig_y + 20.0, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_portrait_frame, "scale", Vector2(1.10, 1.10), 0.08)
	tw.chain().set_parallel(true)
	tw.tween_property(_portrait_frame, "position:y", orig_y, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_portrait_frame, "scale", Vector2.ONE, 0.18)
	tw.chain().tween_callback(func() -> void: _lunging = false)


func _build_ui() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", UiTheme.painted_style(preload("res://assets/interface/ink.svg")))
	add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	margin.add_child(hbox)

	# Left: Framed Enemy / Boss Illustration with hit_flash.gdshader
	_portrait_frame = PanelContainer.new()
	_portrait_frame.custom_minimum_size = Vector2(104, 114)
	_portrait_frame.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#19191e"), UiTheme.ATK_RED, 12, 2))
	hbox.add_child(_portrait_frame)

	var port_clip: Control = Control.new()
	port_clip.clip_contents = true
	port_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait_frame.add_child(port_clip)

	_portrait_tex = TextureRect.new()
	_portrait_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var shader: Shader = load("res://shaders/hit_flash.gdshader")
	if shader != null:
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = shader
		_portrait_tex.material = _flash_mat
	port_clip.add_child(_portrait_tex)
	_crest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_clip.add_child(_crest)

	# Middle: Name, Delayed Trail HP bar + 50% Phase Lock, Intent & Statuses
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 5)
	hbox.add_child(vbox)

	var header: HBoxContainer = HBoxContainer.new()
	vbox.add_child(header)

	_name_lbl = Label.new()
	_name_lbl.add_theme_font_size_override("font_size", 17)
	_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_name_lbl)

	_tier_lbl = Label.new()
	_tier_lbl.add_theme_font_size_override("font_size", 12)
	header.add_child(_tier_lbl)

	# HP Bar with Gold Drain Trail
	var hp_holder: Control = Control.new()
	hp_holder.custom_minimum_size = Vector2(0, 22)
	vbox.add_child(hp_holder)

	_hp_trail_bar = ProgressBar.new()
	_hp_trail_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_trail_bar.show_percentage = false
	_hp_trail_bar.add_theme_stylebox_override("background", UiTheme.make_panel(Color("#0F172A"), Color(1, 1, 1, 0.12), 6, 1))
	_hp_trail_bar.add_theme_stylebox_override("fill", UiTheme.make_panel(UiTheme.NOVA_GOLD, UiTheme.NOVA_GOLD, 6, 0))
	hp_holder.add_child(_hp_trail_bar)

	_hp_bar = ProgressBar.new()
	_hp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_bar.show_percentage = false
	_hp_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	_hp_bar.add_theme_stylebox_override("fill", UiTheme.make_panel(UiTheme.ATK_RED, Color("#FCA5A5"), 6, 1))
	hp_holder.add_child(_hp_bar)

	_phase_line = ColorRect.new()
	_phase_line.color = UiTheme.NOVA_GOLD
	_phase_line.anchor_left = 0.5
	_phase_line.anchor_right = 0.5
	_phase_line.anchor_top = 0.0
	_phase_line.anchor_bottom = 1.0
	_phase_line.offset_left = -1.5
	_phase_line.offset_right = 1.5
	_phase_line.visible = false
	hp_holder.add_child(_phase_line)

	_hp_text = Label.new()
	_hp_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_text.add_theme_font_size_override("font_size", 12)
	_hp_text.add_theme_color_override("font_outline_color", Color.BLACK)
	_hp_text.add_theme_constant_override("outline_size", 3)
	hp_holder.add_child(_hp_text)

	var mid_row: HBoxContainer = HBoxContainer.new()
	mid_row.add_theme_constant_override("separation", 8)
	vbox.add_child(mid_row)

	_intent_panel = PanelContainer.new()
	_intent_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_row.add_child(_intent_panel)

	var imargin: MarginContainer = MarginContainer.new()
	imargin.add_theme_constant_override("margin_left", 8)
	imargin.add_theme_constant_override("margin_right", 8)
	imargin.add_theme_constant_override("margin_top", 4)
	imargin.add_theme_constant_override("margin_bottom", 4)
	_intent_panel.add_child(imargin)

	_intent_lbl = Label.new()
	_intent_lbl.add_theme_font_size_override("font_size", 12)
	_intent_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	imargin.add_child(_intent_lbl)

	# Prominent Countdown Box
	_countdown_box = PanelContainer.new()
	_countdown_box.custom_minimum_size = Vector2(54, 46)
	mid_row.add_child(_countdown_box)

	var cd_v: VBoxContainer = VBoxContainer.new()
	cd_v.alignment = BoxContainer.ALIGNMENT_CENTER
	cd_v.add_theme_constant_override("separation", 0)
	_countdown_box.add_child(cd_v)

	var cd_cap: Label = Label.new()
	cd_cap.text = "倒计时"
	cd_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd_cap.add_theme_font_size_override("font_size", 9)
	cd_cap.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	cd_v.add_child(cd_cap)

	_countdown_lbl = Label.new()
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_lbl.add_theme_font_size_override("font_size", 18)
	cd_v.add_child(_countdown_lbl)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_status_lbl)


func get_hit_global_pos() -> Vector2:
	if _portrait_frame != null:
		return _portrait_frame.global_position + _portrait_frame.size * 0.5
	return global_position + Vector2(60, 60)


func bind_enemy(ec: EnemyController) -> void:
	_enemy = ec
	_last_hp = ec.current_hp
	_last_phase = ec.phase
	_hp_trail_bar.max_value = ec.max_hp
	_hp_trail_bar.value = ec.current_hp
	var tex_path: String = _resolve_enemy_texture(ec.enemy_id)
	var tex: Texture2D = load(tex_path)
	if tex != null:
		_portrait_tex.texture = tex
	_portrait_frame.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#19191e"), ec.accent_color, 12, 2))
	refresh()


func _resolve_enemy_texture(eid: String) -> String:
	match eid:
		"frost_sentry":
			return "res://assets/art/enemy_frost_sentry.png"
		"void_bomber":
			return "res://assets/art/enemy_void_bomber.png"
		"twin_mirror":
			return "res://assets/art/boss_twin_mirror.png"
		_:
			return "res://assets/art/boss_gravity_overlord.png"


func refresh() -> void:
	if _enemy == null:
		return
	if _last_hp > _enemy.current_hp:
		_trigger_hit_reaction()
	if _last_phase != _enemy.phase and _enemy.phase == 2:
		_portrait_tex.texture = load("res://assets/art/boss_%s_p2.jpg" % _enemy.enemy_id)
	_last_hp = _enemy.current_hp
	_last_phase = _enemy.phase

	var crest_id := ""
	if _enemy.enemy_id == "twin_mirror":
		crest_id = "mirror_split" if _enemy.phase == 2 else ("mirror_cap" if _enemy.filter_mode == "HIGH_CAP_36" else "mirror_gate")
	elif _enemy.enemy_id == "gravity_overlord":
		crest_id = "orbit_open" if _enemy.phase == 2 else "orbit"
	if crest_id != _crest_id:
		_crest_id = crest_id
		_crest.texture = load("res://assets/boss_frames/%s.svg" % crest_id) if crest_id != "" else null
	_name_lbl.text = _enemy.display_name

	var tier_text: String = "普通"
	if _enemy.tier == "elite":
		tier_text = "★ 精英"
		_tier_lbl.add_theme_color_override("font_color", UiTheme.VOID_PURPLE)
	elif _enemy.is_boss:
		tier_text = "◆ BOSS · P%d" % _enemy.phase
		_tier_lbl.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)
	else:
		_tier_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	_tier_lbl.text = tier_text

	_hp_bar.max_value = _enemy.max_hp
	_hp_bar.value = _enemy.current_hp
	_hp_trail_bar.max_value = _enemy.max_hp
	var tw_trail: Tween = _hp_trail_bar.create_tween()
	tw_trail.tween_property(_hp_trail_bar, "value", float(_enemy.current_hp), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_hp_text.text = "HP %d / %d" % [_enemy.current_hp, _enemy.max_hp]
	_phase_line.visible = _enemy.is_boss and _enemy.phase == 1

	var urgent: bool = (_enemy.countdown <= 1)
	_countdown_lbl.text = str(_enemy.countdown)
	if urgent:
		_intent_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#450A0A"), UiTheme.ATK_RED, 8, 2))
		_intent_lbl.add_theme_color_override("font_color", Color("#FECACA"))
		_intent_lbl.text = "⚠ 即将发动：%s" % _enemy.get_intent_summary()
		_countdown_box.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#7F1D1D"), UiTheme.ATK_RED, 10, 2))
		_countdown_lbl.add_theme_color_override("font_color", Color("#FECACA"))
	else:
		_intent_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#383032"), Color(0.58, 0.64, 0.72, 0.35), 8, 1))
		_intent_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MAIN)
		_intent_lbl.text = "意图：%s" % _enemy.get_intent_summary()
		_countdown_box.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#282528"), UiTheme.NOVA_GOLD, 10, 1))
		_countdown_lbl.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)

	var tags: Array = []
	if _enemy.is_boss:
		if _enemy.phase == 1:
			tags.append("半血转阶段")
		elif _enemy.enemy_id == "twin_mirror":
			tags.append("裂镜 · 滤波解除，反击借用最高单击")
	if _enemy.poison > 0:
		tags.append("☠剧毒 %d" % _enemy.poison)
	if _enemy.filter_mode == "HIGH_CAP_36":
		tags.append("高频盾 · 每次普通伤害最多 36")
	elif _enemy.filter_mode == "LOW_IMMUNE_16":
		tags.append("低频盾 · 普通伤害不足 16 全免")
	if _enemy.gravity_well_active:
		tags.append("🌀中心引力井(+30%,滞留3步压碎)")
	if _enemy.locked_direction != "":
		tags.append("🔒封锁[%s](%d步)" % [_enemy.locked_direction.to_upper(), _enemy.locked_dir_turns])
	if _enemy.enrage_stacks > 0:
		tags.append("🔥狂暴+%d%%" % (_enemy.enrage_stacks * 25))
	_status_lbl.text = "  ".join(tags) if not tags.is_empty() else _enemy.description


func _trigger_hit_reaction() -> void:
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", 0.85)
		var tw_f: Tween = create_tween()
		tw_f.tween_method(func(val: float) -> void:
			_flash_mat.set_shader_parameter("flash_amount", val)
		, 0.85, 0.0, 0.14)
	if _portrait_frame != null:
		_portrait_frame.pivot_offset = _portrait_frame.size * 0.5
		var tw_s: Tween = create_tween()
		tw_s.tween_property(_portrait_frame, "scale", Vector2(0.92, 0.92), 0.05)
		tw_s.tween_property(_portrait_frame, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
