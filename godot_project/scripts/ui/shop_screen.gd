class_name ShopScreen
extends Control
## Node 5: Matrix Black Market Shop (v2.1)
## Features 5x5 Rectangular Dimension Expansion, Red/Blue Ratio Tuning, Interactive 5x5 Terrain Embedding, Relics, Scrolls, & Repair.

signal shop_completed()

var _header_lbl: Label
var _expand_col_btn: Button
var _expand_row_btn: Button
var _tune_red_btn: Button
var _tune_blue_btn: Button
var _calibrate_btn: Button
var _repair_btn: Button
var _terrain_mode_lbl: Label
var _terrain_grid_box: GridContainer
var _relics_box: VBoxContainer
var _scrolls_row: HBoxContainer

var _selected_terrain_type: String = "amp"
var _shop_relics: Array = []


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)

	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 20)
	scroll.add_child(margin)

	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)

	var title: Label = Label.new()
	title.text = "❖ 矩阵黑市 · 维度扩容与构筑调谐"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)
	v.add_child(title)

	_header_lbl = Label.new()
	_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header_lbl.add_theme_font_size_override("font_size", 13)
	v.add_child(_header_lbl)

	# --- Section 1: 5x5 Rectangular Dimension Expansion ---
	var exp_panel: PanelContainer = _make_section(v, "【v2.1 维度扩容】逐轴矩形解锁 5×5 母盘（空格≥10 激活自适应双刷）", UiTheme.SHD_CYAN)
	var exp_row: HBoxContainer = HBoxContainer.new()
	exp_row.add_theme_constant_override("separation", 8)
	exp_panel.get_child(0).get_child(0).add_child(exp_row)

	_expand_col_btn = Button.new()
	_expand_col_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_expand_col_btn.pressed.connect(_on_buy_expand_col)
	exp_row.add_child(_expand_col_btn)

	_expand_row_btn = Button.new()
	_expand_row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_expand_row_btn.pressed.connect(_on_buy_expand_row)
	exp_row.add_child(_expand_row_btn)

	# --- Section 2: Deck Ratio Tuning & Calibration & Repair ---
	var tune_panel: PanelContainer = _make_section(v, "【牌库调谐与战备】偏移红/青刷出比、提高 4 刷出率或回血", UiTheme.ATK_RED)
	var tune_grid: GridContainer = GridContainer.new()
	tune_grid.columns = 2
	tune_grid.add_theme_constant_override("h_separation", 8)
	tune_grid.add_theme_constant_override("v_separation", 8)
	tune_panel.get_child(0).get_child(0).add_child(tune_grid)

	_tune_red_btn = Button.new()
	_tune_red_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tune_red_btn.pressed.connect(func() -> void: _buy_ratio_tune(0.15))
	tune_grid.add_child(_tune_red_btn)

	_tune_blue_btn = Button.new()
	_tune_blue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tune_blue_btn.pressed.connect(func() -> void: _buy_ratio_tune(-0.15))
	tune_grid.add_child(_tune_blue_btn)

	_calibrate_btn = Button.new()
	_calibrate_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_calibrate_btn.pressed.connect(_on_buy_calibrate)
	tune_grid.add_child(_calibrate_btn)

	_repair_btn = Button.new()
	_repair_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_repair_btn.pressed.connect(_on_buy_repair)
	tune_grid.add_child(_repair_btn)

	# --- Section 3: Interactive 5x5 Permanent Terrain Embedding ---
	var terr_panel: PanelContainer = _make_section(v, "【交互式棋盘改造】选择地形后点击下方激活格永久嵌入", UiTheme.NOVA_GOLD)
	var terr_v: VBoxContainer = terr_panel.get_child(0).get_child(0)

	var terr_type_row: HBoxContainer = HBoxContainer.new()
	terr_type_row.add_theme_constant_override("separation", 6)
	terr_v.add_child(terr_type_row)

	for td in [
		{"id": "amp", "txt": "增幅格(×1.4)"},
		{"id": "shield", "txt": "护盾格(+4盾)"},
		{"id": "recycle", "txt": "回收格(清2)"},
	]:
		var tid: String = str(td["id"])
		var tb: Button = Button.new()
		tb.text = str(td["txt"])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(func() -> void:
			_selected_terrain_type = tid
			AudioSynth.play_ui_click()
			refresh()
		)
		terr_type_row.add_child(tb)

	_terrain_mode_lbl = Label.new()
	_terrain_mode_lbl.add_theme_font_size_override("font_size", 12)
	_terrain_mode_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	terr_v.add_child(_terrain_mode_lbl)

	var center_g: CenterContainer = CenterContainer.new()
	terr_v.add_child(center_g)
	_terrain_grid_box = GridContainer.new()
	_terrain_grid_box.columns = 5
	_terrain_grid_box.add_theme_constant_override("h_separation", 4)
	_terrain_grid_box.add_theme_constant_override("v_separation", 4)
	center_g.add_child(_terrain_grid_box)

	# --- Section 4: Relics Shelf ---
	var rel_panel: PanelContainer = _make_section(v, "【遗物货架】战前补齐核心乘区", UiTheme.VOID_PURPLE)
	_relics_box = VBoxContainer.new()
	_relics_box.add_theme_constant_override("separation", 6)
	rel_panel.get_child(0).get_child(0).add_child(_relics_box)

	# --- Section 5: Tactical Scrolls ---
	var scr_panel: PanelContainer = _make_section(v, "【战术卷轴】不耗步救场微操", UiTheme.TOXIC_GREEN)
	_scrolls_row = HBoxContainer.new()
	_scrolls_row.add_theme_constant_override("separation", 6)
	scr_panel.get_child(0).get_child(0).add_child(_scrolls_row)

	# Continue Button
	var done_btn: Button = Button.new()
	done_btn.text = "整备完毕 → 挑战终极 Boss：奇点主宰"
	done_btn.custom_minimum_size = Vector2(0, 48)
	UiTheme.style_primary_button(done_btn, UiTheme.NOVA_GOLD)
	done_btn.pressed.connect(func() -> void:
		AudioSynth.play_ui_click()
		shop_completed.emit()
	)
	v.add_child(done_btn)


func _make_section(parent: VBoxContainer, heading: String, accent: Color) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.painted_style(preload("res://assets/interface/ink.svg")))
	parent.add_child(p)

	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	p.add_child(m)

	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	m.add_child(bv)

	var lbl: Label = Label.new()
	lbl.text = heading
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", accent)
	bv.add_child(lbl)
	return p


func open_shop() -> void:
	var pool: Array = DataLoader.get_implemented_relic_pool(RunManager.owned_relic_ids)
	pool.shuffle()
	_shop_relics.clear()
	for i in range(mini(3, pool.size())):
		var item: Dictionary = pool[i].duplicate(true)
		var base_p: int = int(item.get("price", 120))
		item["sale_price"] = roundi(float(base_p) * 0.6) if i == 0 else base_p
		item["sold"] = false
		_shop_relics.append(item)
	refresh()


func refresh() -> void:
	var red_pct: int = roundi(RunManager.red_spawn_ratio * 100.0)
	_header_lbl.text = "💰 %d G | HP %d/%d | 矩阵 %d×%d | 超新星 %d | 红%d%%/青%d%%" % [
		RunManager.gold, RunManager.current_hp, RunManager.max_hp,
		RunManager.active_rows, RunManager.active_cols, RunManager.supernova_threshold,
		red_pct, 100 - red_pct
	]

	var exp_cost: int = RunManager.get_expansion_cost()
	_expand_col_btn.text = "横向 +1 列 (%d G)" % exp_cost if RunManager.can_expand_cols() else "横向列已满 (5列)"
	_expand_col_btn.disabled = (not RunManager.can_expand_cols()) or (RunManager.gold < exp_cost)

	_expand_row_btn.text = "纵向 +1 行 (%d G)" % exp_cost if RunManager.can_expand_rows() else "纵向行已满 (5行)"
	_expand_row_btn.disabled = (not RunManager.can_expand_rows()) or (RunManager.gold < exp_cost)

	var ratio_cost: int = 55 + RunManager.ratio_tune_count * 25
	_tune_red_btn.text = "红攻 +15%% (%d G)" % ratio_cost
	_tune_red_btn.disabled = (RunManager.gold < ratio_cost) or (RunManager.red_spawn_ratio >= 0.79)
	_tune_blue_btn.text = "青盾 +15%% (%d G)" % ratio_cost
	_tune_blue_btn.disabled = (RunManager.gold < ratio_cost) or (RunManager.red_spawn_ratio <= 0.21)

	var cal_cost: int = 65 + RunManager.spawn_calibrate_count * 30
	_calibrate_btn.text = "4刷出率 +12%% (%d G)" % cal_cost
	_calibrate_btn.disabled = (RunManager.gold < cal_cost)

	var rep_cost: int = 50 + RunManager.repair_count * 25
	var heal_amt: int = roundi(float(RunManager.max_hp) * 0.30)
	_repair_btn.text = "维修 +%d HP (%d G)" % [heal_amt, rep_cost]
	_repair_btn.disabled = (RunManager.gold < rep_cost) or (RunManager.current_hp >= RunManager.max_hp)

	# Interactive 5x5 terrain embedding grid
	var terr_cost: int = 80 + RunManager.terrain_buy_count * 35
	var t_label: String = "增幅格" if _selected_terrain_type == "amp" else ("护盾格" if _selected_terrain_type == "shield" else "回收格")
	_terrain_mode_lbl.text = "当前画笔：【%s】  单格费用：%d G（点击任意已解锁格子嵌入）" % [t_label, terr_cost]

	for child in _terrain_grid_box.get_children():
		child.queue_free()
	for r in range(5):
		for c in range(5):
			var btn: Button = Button.new()
			btn.custom_minimum_size = Vector2(54, 42)
			var active: bool = RunManager.is_cell_active(r, c)
			var cur_t: String = str(RunManager.terrain_grid[r][c])
			if not active:
				btn.text = "锁"
				btn.disabled = true
			else:
				btn.text = "增幅" if cur_t == "amp" else ("护盾" if cur_t == "shield" else ("回收" if cur_t == "recycle" else "%d,%d" % [r, c]))
				btn.disabled = (RunManager.gold < terr_cost)
				var rr: int = r
				var cc: int = c
				btn.pressed.connect(func() -> void:
					if RunManager.spend_gold(terr_cost):
						RunManager.terrain_buy_count += 1
						RunManager.set_terrain_at(rr, cc, _selected_terrain_type)
						AudioSynth.play_shop_buy()
						refresh()
				)
			_terrain_grid_box.add_child(btn)

	# Relics shelf
	for child in _relics_box.get_children():
		child.queue_free()
	for idx in range(_shop_relics.size()):
		var item: Dictionary = _shop_relics[idx]
		var price: int = int(item["sale_price"])
		var sold: bool = bool(item["sold"])
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_relics_box.add_child(row)

		var r_icon_frame: PanelContainer = PanelContainer.new()
		r_icon_frame.custom_minimum_size = Vector2(40, 40)
		r_icon_frame.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#19191e"), UiTheme.VOID_PURPLE, 8, 1))
		row.add_child(r_icon_frame)

		var r_icon: TextureRect = TextureRect.new()
		r_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r_icon.texture = IconHelper.get_relic_icon(str(item.get("id", "")))
		r_icon_frame.add_child(r_icon)

		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 12)
		var disc: String = " [6折!]" if idx == 0 else ""
		lbl.text = "%s%s：%s" % [str(item.get("name", "")), disc, str(item.get("desc", ""))]
		row.add_child(lbl)

		var b: Button = Button.new()
		b.text = "已购" if sold else "%d G" % price
		b.disabled = sold or (RunManager.gold < price)
		var captured_idx: int = idx
		b.pressed.connect(func() -> void:
			var it: Dictionary = _shop_relics[captured_idx]
			if RunManager.spend_gold(int(it["sale_price"])):
				it["sold"] = true
				RunManager.add_relic(str(it["id"]))
				AudioSynth.play_shop_buy()
				refresh()
		)
		row.add_child(b)

	# Scrolls row
	for child in _scrolls_row.get_children():
		child.queue_free()
	for sd in [
		{"id": "hammer", "name": "重锤", "cost": 35},
		{"id": "swap", "name": "换位", "cost": 40},
		{"id": "hourglass", "name": "时停", "cost": 40},
		{"id": "phase_unity", "name": "合一", "cost": 60},
	]:
		var sid: String = str(sd["id"])
		var cost: int = int(sd["cost"])
		var b: Button = Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.expand_icon = true
		b.icon = IconHelper.get_scroll_icon(sid)
		b.text = "%s %dG" % [str(sd["name"]), cost]
		b.disabled = (RunManager.gold < cost)
		b.pressed.connect(func() -> void:
			if RunManager.spend_gold(cost):
				RunManager.add_scroll(sid, 1)
				AudioSynth.play_ui_click()
				refresh()
		)
		_scrolls_row.add_child(b)


func _on_buy_expand_col() -> void:
	var cost: int = RunManager.get_expansion_cost()
	if RunManager.can_expand_cols() and RunManager.spend_gold(cost):
		RunManager.expand_cols()
		AudioSynth.play_supernova()
		refresh()


func _on_buy_expand_row() -> void:
	var cost: int = RunManager.get_expansion_cost()
	if RunManager.can_expand_rows() and RunManager.spend_gold(cost):
		RunManager.expand_rows()
		AudioSynth.play_supernova()
		refresh()


func _buy_ratio_tune(delta: float) -> void:
	var cost: int = 55 + RunManager.ratio_tune_count * 25
	if RunManager.spend_gold(cost):
		RunManager.tune_red_ratio(delta)
		AudioSynth.play_ui_click()
		refresh()


func _on_buy_calibrate() -> void:
	var cost: int = 65 + RunManager.spawn_calibrate_count * 30
	if RunManager.spend_gold(cost):
		RunManager.spawn_calibrate_count += 1
		RunManager.high_spawn_bonus = minf(0.40, RunManager.high_spawn_bonus + 0.12)
		AudioSynth.play_ui_click()
		refresh()


func _on_buy_repair() -> void:
	var cost: int = 50 + RunManager.repair_count * 25
	if RunManager.spend_gold(cost):
		RunManager.repair_count += 1
		RunManager.heal(roundi(float(RunManager.max_hp) * 0.30))
		AudioSynth.play_shield()
		refresh()
