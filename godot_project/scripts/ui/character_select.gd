class_name CharacterSelectScreen
extends Control
## Character Selection Screen with Bespoke Cyber-Anime Portraits (Barton / Vera / Solen)

signal character_chosen(char_id: String)

var _bgm_btn: Button
var _sfx_btn: Button
var _hero := TextureRect.new()
var _hero_name := Label.new()
var _role := Label.new()
var _stats := Label.new()
var _relic := Label.new()
var _description := Label.new()
var _special := Label.new()
var _selected_id := ""
var _tabs := HBoxContainer.new()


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
	title.add_theme_color_override("font_color", Color("#fff0cf"))
	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Noto Sans CJK SC", "sans-serif"])
	title_font.font_weight = 900
	title_font.font_italic = true
	title.add_theme_font_override("font", title_font)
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
	_bgm_btn.flat = true
	top_bar.add_child(_bgm_btn)

	_sfx_btn = Button.new()
	_sfx_btn.text = "🔊"
	_sfx_btn.custom_minimum_size = Vector2(34, 34)
	_sfx_btn.pressed.connect(func() -> void:
		_sfx_btn.text = "🔊" if AudioSynth.toggle_sfx() else "🔈"
	)
	_sfx_btn.flat = true
	top_bar.add_child(_sfx_btn)

	# v2.1 Core Rule Quick Card
	var rule_panel: PanelContainer = PanelContainer.new()
	rule_panel.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#302a2bef"), Color(0.0, 0.9, 1.0, 0.35), 12, 1))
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
	rule_lbl.text = "同数相合，撞入的一方决定攻防。\n朱红主攻，青玉护身。同色合并加成 20%。拖动可预览。"
	rm.add_child(rule_lbl)

	DataLoader.ensure_loaded()
	var painting := Control.new()
	painting.size_flags_vertical = Control.SIZE_EXPAND_FILL
	painting.clip_contents = true
	vbox.add_child(painting)
	_hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	painting.add_child(_hero)
	var frame := TextureRect.new()
	frame.texture = preload("res://assets/interface/portrait_frame.svg")
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painting.add_child(frame)

	var caption := PanelContainer.new()
	caption.add_theme_stylebox_override("panel", UiTheme.painted_style(preload("res://assets/interface/ink.svg")))
	painting.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	caption.offset_left = 10
	caption.offset_top = -97
	caption.offset_right = 202
	caption.offset_bottom = -10
	var titles := VBoxContainer.new()
	caption.add_child(titles)
	titles.add_child(_role)
	_role.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)
	titles.add_child(_hero_name)
	_hero_name.add_theme_font_override("font", title_font)
	_hero_name.add_theme_font_size_override("font_size", 42)
	_hero_name.add_theme_constant_override("outline_size", 4)

	vbox.add_child(_tabs)
	var group := ButtonGroup.new()
	for cdata in DataLoader.characters:
		var tab := Button.new()
		tab.toggle_mode = true
		tab.button_group = group
		tab.name = str(cdata.id)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 52
		tab.expand_icon = true
		tab.add_theme_constant_override("icon_max_width", 40)
		tab.text = str(cdata.name).get_slice(" · ", 1)
		tab.icon = load("res://assets/art/char_%s.png" % cdata.id)
		UiTheme.painted_button(tab, true)
		tab.pressed.connect(func() -> void:
			AudioSynth.play_ui_click()
			_select_character(cdata)
		)
		_tabs.add_child(tab)

	var paper := PanelContainer.new()
	var sheet := UiTheme.painted_style(preload("res://assets/interface/paper.svg"))
	sheet.content_margin_left = 18
	sheet.content_margin_right = 18
	sheet.content_margin_top = 11
	sheet.content_margin_bottom = 13
	paper.add_theme_stylebox_override("panel", sheet)
	vbox.add_child(paper)
	var notes := VBoxContainer.new()
	notes.add_theme_constant_override("separation", 5)
	paper.add_child(notes)
	for label in [_stats, _relic, _description, _special]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override("font_color", Color("#362820"))
		notes.add_child(label)
	_stats.add_theme_font_size_override("font_size", 13)
	_relic.add_theme_font_size_override("font_size", 23)
	_relic.add_theme_font_override("font", title_font)
	_description.custom_minimum_size.y = 40
	var start := Button.new()
	start.name = "EnterBattle"
	start.text = "出 战"
	start.custom_minimum_size.y = 58
	start.add_theme_font_override("font", title_font)
	start.add_theme_font_size_override("font_size", 23)
	UiTheme.painted_button(start)
	start.pressed.connect(func() -> void:
		AudioSynth.play_ui_click()
		character_chosen.emit(_selected_id)
	)
	vbox.add_child(start)
	_tabs.get_child(0).button_pressed = true
	_select_character(DataLoader.characters[0])


func _select_character(cdata: Dictionary) -> void:
	_selected_id = str(cdata.id)
	for tab in _tabs.get_children():
		UiTheme.painted_button(tab, str(tab.name) != _selected_id)
	_hero.texture = load("res://assets/art/char_%s.png" % _selected_id)
	_role.text = str(cdata.name).get_slice(" · ", 0)
	_hero_name.text = str(cdata.name).get_slice(" · ", 1)
	_stats.text = "体力 %d   ·   %s" % [cdata.hp, cdata.difficulty]
	_relic.text = str(cdata.starter_relic.name)
	_description.text = str(cdata.starter_relic.desc)
	_special.text = "专属方块 · " + str(cdata.special_tiles)
