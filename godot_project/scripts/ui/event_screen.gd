class_name EventScreen
extends Control
## Node 3: Matrix Mystery Event with Bespoke Singularity Clock Illustration Banner

signal event_completed()

var _clock_choices := VBoxContainer.new()
var _matrix_choices := VBoxContainer.new()
var _status_lbl: Label
var _art_rect: TextureRect


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.painted_style(preload("res://assets/interface/ink.svg")))
	margin.add_child(card)

	var cm: MarginContainer = MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 16)
	cm.add_theme_constant_override("margin_right", 16)
	cm.add_theme_constant_override("margin_top", 16)
	cm.add_theme_constant_override("margin_bottom", 16)
	card.add_child(cm)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	cm.add_child(v)

	var title: Label = Label.new()
	title.text = "◈ 矩阵奇遇 · 静止的奇点钟"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.VOID_PURPLE)
	v.add_child(title)

	# Event Key Art Banner
	var art_frame: PanelContainer = PanelContainer.new()
	art_frame.custom_minimum_size = Vector2(0, 148)
	art_frame.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#19191e"), UiTheme.NOVA_GOLD, 12, 1))
	v.add_child(art_frame)

	var art_clip: Control = Control.new()
	art_clip.clip_contents = true
	art_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art_frame.add_child(art_clip)

	_art_rect = TextureRect.new()
	_art_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var tex: Texture2D = load("res://assets/art/art_event_clock.png")
	if tex != null:
		_art_rect.texture = tex
	art_clip.add_child(_art_rect)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)
	v.add_child(_status_lbl)

	var flavor: Label = Label.new()
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flavor.add_theme_font_size_override("font_size", 12)
	flavor.text = "你在畸变中枢的裂隙中发现了一座悬浮的鎏金钟摆，其表盘刻着 128 与 512 两个量子刻度。旁边还有一枚发烫的贪婪磁芯，正低频共鸣着你的矩阵底盘。"
	v.add_child(_clock_choices)
	_clock_choices.add_child(flavor)
	v.add_child(_matrix_choices)
	_matrix_choices.hide()

	_clock_choices.add_child(_make_choice(
		"【压缩奇点钟】超新星阈值降至 128（基础威力 85%）",
		"高频引爆红莲/壁垒超新星，快速叠满光环并持续清障。",
		UiTheme.SHD_CYAN,
		func() -> void:
			RunManager.apply_singularity_clock_choice("compress_128")
			_show_matrix_choices()
	))

	_clock_choices.add_child(_make_choice(
		"【延展奇点钟】立刻回满 HP，超新星阈值升至 512（2.0× 毁灭威力）",
		"大幅提升续航，等待终局一发 1024+ 核爆秒杀 Boss。",
		UiTheme.NOVA_GOLD,
		func() -> void:
			RunManager.apply_singularity_clock_choice("expand_512")
			_show_matrix_choices()
	))

	_clock_choices.add_child(_make_choice(
		"【嵌入贪婪磁芯】扣 12 HP，在 (1,1) 永久嵌入双倍增幅格并获 +55 G",
		"高风险高回报，为后续黑市 5×5 扩容攒足启动资金。",
		UiTheme.ATK_RED,
		func() -> void:
			RunManager.take_direct_damage(mini(12, RunManager.current_hp - 1))
			RunManager.set_terrain_at(1, 1, "amp")
			RunManager.add_gold(55)
			_show_matrix_choices()
	))

	_clock_choices.add_child(_make_choice(
		"【稳妥离开】获得 1 张「时停沙漏」卷轴与 +35 G",
		"无任何副作用，稳健备战双生镜魔 Boss。",
		UiTheme.TOXIC_GREEN,
		func() -> void:
			RunManager.add_scroll("hourglass", 1)
			RunManager.add_gold(35)
			_show_matrix_choices()
	))

	var prompt := Label.new()
	prompt.text = "进入双生镜魔前，选择矩阵形状"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_matrix_choices.add_child(prompt)
	_matrix_choices.add_child(_make_choice("横向扩列 · 4 行 × 5 列", "免费增加一列，左右滑动有更长的助跑距离。", UiTheme.SHD_CYAN, _choose_matrix.bind("column")))
	_matrix_choices.add_child(_make_choice("纵向扩行 · 5 行 × 4 列", "免费增加一行，上下滑动有更长的助跑距离。", UiTheme.SHD_CYAN, _choose_matrix.bind("row")))
	_matrix_choices.add_child(_make_choice("保持紧凑 · 4 行 × 4 列", "立即回复 18 HP，稍后仍可在黑市扩盘。", UiTheme.TOXIC_GREEN, _choose_matrix.bind("compact")))


func _show_matrix_choices() -> void:
	_clock_choices.hide()
	_matrix_choices.show()
	_update_status()


func _choose_matrix(axis: String) -> void:
	if not _matrix_choices.is_visible_in_tree():
		return
	_matrix_choices.hide()
	match axis:
		"row": RunManager.expand_rows()
		"column": RunManager.expand_cols()
		"compact": RunManager.heal(18)
	event_completed.emit()


func refresh() -> void:
	_clock_choices.show()
	_matrix_choices.hide()
	_update_status()


func _update_status() -> void:
	_status_lbl.text = "当前 HP：%d / %d  |  金币：%d G  |  超新星阈值：%d" % [
		RunManager.current_hp, RunManager.max_hp, RunManager.gold, RunManager.supernova_threshold
	]
	var tex: Texture2D = load("res://assets/art/art_event_clock.png")
	if tex != null and _art_rect != null:
		_art_rect.texture = tex


func _make_choice(title_text: String, desc_text: String, accent: Color, on_pick: Callable) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#111A2E"), accent, 10, 1))

	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 7)
	m.add_theme_constant_override("margin_bottom", 7)
	panel.add_child(m)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	m.add_child(v)

	var t: Label = Label.new()
	t.text = title_text
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_font_size_override("font_size", 13)
	t.add_theme_color_override("font_color", accent)
	v.add_child(t)

	var d: Label = Label.new()
	d.text = desc_text
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_theme_font_size_override("font_size", 11)
	d.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	v.add_child(d)

	var b: Button = Button.new()
	b.text = "选择此项"
	b.pressed.connect(func() -> void:
		AudioSynth.play_ui_click()
		on_pick.call()
	)
	v.add_child(b)
	return panel
