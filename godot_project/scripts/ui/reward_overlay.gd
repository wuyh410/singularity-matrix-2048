class_name RewardOverlay
extends Control
## Post-Battle Reward Screen: Gold Summary, Carry-Over Decayed Tiles Preview, & 3-Choice Relic Draft.

signal reward_completed()

var _summary_lbl: Label
var _carry_lbl: Label
var _choices_box: VBoxContainer


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.05, 0.09, 0.92)
	add_child(dim)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 60)
	margin.add_theme_constant_override("margin_bottom", 40)
	add_child(margin)

	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.painted_style(preload("res://assets/interface/ink.svg")))
	margin.add_child(card)

	var cm: MarginContainer = MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 18)
	cm.add_theme_constant_override("margin_right", 18)
	cm.add_theme_constant_override("margin_top", 20)
	cm.add_theme_constant_override("margin_bottom", 20)
	card.add_child(cm)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	cm.add_child(v)

	var title: Label = Label.new()
	title.text = "✦ 战斗胜利 · 战后构筑三选一"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)
	v.add_child(title)

	_summary_lbl = Label.new()
	_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_lbl.add_theme_font_size_override("font_size", 14)
	v.add_child(_summary_lbl)

	_carry_lbl = Label.new()
	_carry_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_carry_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_carry_lbl.add_theme_font_size_override("font_size", 12)
	_carry_lbl.add_theme_color_override("font_color", UiTheme.SHD_CYAN)
	v.add_child(_carry_lbl)

	_choices_box = VBoxContainer.new()
	_choices_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_choices_box.add_theme_constant_override("separation", 10)
	v.add_child(_choices_box)

	var skip_btn: Button = Button.new()
	skip_btn.text = "跳过遗物（改为回复 18 HP 并继续）"
	skip_btn.custom_minimum_size = Vector2(0, 42)
	skip_btn.pressed.connect(func() -> void:
		AudioSynth.play_ui_click()
		RunManager.heal(18)
		reward_completed.emit()
	)
	v.add_child(skip_btn)


func present_rewards(gold_gained: int) -> void:
	_summary_lbl.text = "获得赏金 +%d G（当前金币：%d G）  |  剩余 HP：%d / %d" % [
		gold_gained, RunManager.gold, RunManager.current_hp, RunManager.max_hp
	]

	var carry_parts: Array = []
	for ct in RunManager.carry_tiles:
		var ctag: String = "红" if str(ct["color_type"]) == "red" else "青"
		carry_parts.append("[%s %d]" % [ctag, int(ct["val"])])
	if carry_parts.is_empty():
		_carry_lbl.text = "棋盘半衰继承：无高阶方块留存"
	else:
		_carry_lbl.text = "棋盘半衰继承（带入下场起手）：" + "  ".join(carry_parts)

	for child in _choices_box.get_children():
		child.queue_free()

	var pool: Array = DataLoader.get_implemented_relic_pool(RunManager.owned_relic_ids)
	# Also mix in character-specific relic if not owned yet
	var cls_list: Array = DataLoader.class_relics.get(RunManager.character_id, [])
	for cr in cls_list:
		if typeof(cr) == TYPE_DICTIONARY and not RunManager.has_relic(str(cr.get("id", ""))):
			pool.append(cr)

	pool.shuffle()
	var picks: int = mini(3, pool.size())
	for i in range(picks):
		var rdata: Dictionary = pool[i]
		_choices_box.add_child(_make_relic_choice_button(rdata))


func _make_relic_choice_button(rdata: Dictionary) -> Control:
	var rid: String = str(rdata.get("id", ""))
	var is_rare: bool = str(rdata.get("rarity", "common")) == "rare"
	var border: Color = UiTheme.NOVA_GOLD if is_rare else UiTheme.SHD_CYAN

	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#111A2E"), border, 12, 2))

	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_top", 10)
	m.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(m)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	m.add_child(hbox)

	var icon_frame: PanelContainer = PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(56, 56)
	icon_frame.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#19191e"), border, 10, 2))
	hbox.add_child(icon_frame)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture = IconHelper.get_relic_icon(rid)
	icon_frame.add_child(icon_rect)

	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	hbox.add_child(v)

	var head: Label = Label.new()
	head.text = "%s  [%s]" % [str(rdata.get("name", "")), "稀有" if is_rare else "普通"]
	head.add_theme_font_size_override("font_size", 16)
	head.add_theme_color_override("font_color", border)
	v.add_child(head)

	var desc: Label = Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 13)
	desc.text = str(rdata.get("desc", ""))
	v.add_child(desc)

	var btn: Button = Button.new()
	btn.text = "装配此遗物"
	btn.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_primary_button(btn, border)
	btn.pressed.connect(func() -> void:
		AudioSynth.play_ui_click()
		RunManager.add_relic(rid)
		reward_completed.emit()
	)
	v.add_child(btn)
	return panel
