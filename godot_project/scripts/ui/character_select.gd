class_name CharacterSelectScreen
extends Control
## Character Selection Screen with Bespoke Cyber-Anime Portraits (Barton / Vera / Solen)

signal character_chosen(char_id: String)

var _bgm_btn: Button
var _sfx_btn: Button


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	# Top Title + Audio Controls
	var top_bar: HBoxContainer = HBoxContainer.new()
	vbox.add_child(top_bar)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	top_bar.add_child(title_row)

	var app_logo: TextureRect = TextureRect.new()
	app_logo.custom_minimum_size = Vector2(46, 46)
	app_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	app_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var logo_tex: Texture2D = IconHelper.get_app_icon()
	if logo_tex != null:
		app_logo.texture = logo_tex
	title_row.add_child(app_logo)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	title_row.add_child(title_box)
	title_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var title: Label = Label.new()
	title.text = "奇点矩阵 2048"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UiTheme.SHD_CYAN)
	title_box.add_child(title)

	var subtitle: Label = Label.new()
	subtitle.text = "SINGULARITY MATRIX · v2.1 垂直切片"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	title_box.add_child(subtitle)

	_bgm_btn = Button.new()
	_bgm_btn.text = "🎵"
	_bgm_btn.custom_minimum_size = Vector2(34, 34)
	_bgm_btn.pressed.connect(func() -> void:
		_bgm_btn.text = "🎵" if AudioSynth.toggle_bgm() else "🔇"
	)
	top_bar.add_child(_bgm_btn)

	_sfx_btn = Button.new()
	_sfx_btn.text = "🔊"
	_sfx_btn.custom_minimum_size = Vector2(34, 34)
	_sfx_btn.pressed.connect(func() -> void:
		_sfx_btn.text = "🔊" if AudioSynth.toggle_sfx() else "🔈"
	)
	top_bar.add_child(_sfx_btn)

	# v2.1 Core Rule Quick Card
	var rule_panel: PanelContainer = PanelContainer.new()
	rule_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.06, 0.09, 0.16, 0.90), Color(0.0, 0.9, 1.0, 0.35), 12, 1))
	vbox.add_child(rule_panel)

	var rm: MarginContainer = MarginContainer.new()
	rm.add_theme_constant_override("margin_left", 12)
	rm.add_theme_constant_override("margin_right", 12)
	rm.add_theme_constant_override("margin_top", 8)
	rm.add_theme_constant_override("margin_bottom", 8)
	rule_panel.add_child(rm)

	var rule_lbl: Label = Label.new()
	rule_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule_lbl.add_theme_font_size_override("font_size", 12)
	rule_lbl.text = "【v2.1 核心法则】同数皆可合，撞击方决定属性与染色：\n• 熔岩红撞入 → 发动攻击并染红  |  赛博青撞入 → 叠加护盾并染青\n• 同色碰撞触发「纯色专精 +20%」  |  拖拽棋盘可 1ms 实时预演碰撞箭头"
	rm.add_child(rule_lbl)

	DataLoader.ensure_loaded()
	for cdata in DataLoader.characters:
		vbox.add_child(_create_char_card(cdata))


func _create_char_card(cdata: Dictionary) -> Control:
	var cid: String = str(cdata.get("id", "barton"))
	var accent: Color = Color(str(cdata.get("accent", "#00E5FF")))
	var starter: Dictionary = cdata.get("starter_relic", {})

	var card: PanelContainer = PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.05, 0.08, 0.15, 0.92), accent, 14, 2))

	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 10)
	m.add_theme_constant_override("margin_bottom", 10)
	card.add_child(m)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	m.add_child(hbox)

	# Left: Character Portrait Frame
	var p_frame: PanelContainer = PanelContainer.new()
	p_frame.custom_minimum_size = Vector2(124, 150)
	p_frame.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#090D16"), accent, 12, 2))
	hbox.add_child(p_frame)

	var p_clip: Control = Control.new()
	p_clip.clip_contents = true
	p_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p_frame.add_child(p_clip)

	var tex_rect: TextureRect = TextureRect.new()
	tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var tex: Texture2D = load("res://assets/art/char_%s.png" % cid)
	if tex != null:
		tex_rect.texture = tex
	p_clip.add_child(tex_rect)

	# Right: Character Details & Start Button
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 5)
	hbox.add_child(v)

	var name_lbl: Label = Label.new()
	name_lbl.text = "%s  (HP %d)" % [str(cdata.get("name", "")), int(cdata.get("hp", 80))]
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.add_theme_color_override("font_color", accent)
	v.add_child(name_lbl)

	var diff_lbl: Label = Label.new()
	diff_lbl.text = str(cdata.get("difficulty", ""))
	diff_lbl.add_theme_font_size_override("font_size", 11)
	diff_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	v.add_child(diff_lbl)

	var relic_lbl: Label = Label.new()
	relic_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	relic_lbl.add_theme_font_size_override("font_size", 11)
	relic_lbl.text = "初始遗物【%s】：%s" % [str(starter.get("name", "")), str(starter.get("desc", ""))]
	v.add_child(relic_lbl)

	var tile_lbl: Label = Label.new()
	tile_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tile_lbl.add_theme_font_size_override("font_size", 10)
	tile_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	tile_lbl.text = "专属：%s" % str(cdata.get("special_tiles", ""))
	v.add_child(tile_lbl)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)

	var btn: Button = Button.new()
	btn.text = "潜入奇点矩阵 →"
	btn.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_primary_button(btn, accent)
	btn.pressed.connect(func() -> void:
		AudioSynth.play_ui_click()
		character_chosen.emit(cid)
	)
	v.add_child(btn)
	return card
