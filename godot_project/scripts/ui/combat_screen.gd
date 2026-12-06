class_name CombatScreen
extends Control
## Five-Zone Portrait Combat Screen (GDD 8.1) with Top Bar Audio/Restart Controls,
## Player Portrait + Delayed HP Drain Trail, Danger Vignette Driver, & Exact VFX Target Coordinates.

signal battle_finished_victory(reward_gold: int)
signal battle_finished_defeat()
signal restart_requested()

var combat_sm: CombatStateMachine
var _impact := PanelContainer.new()
var _impact_art := TextureRect.new()
var _impact_label := Label.new()
var _impact_tween: Tween
var _node_lbl: Label
var _gold_lbl: Label
var _meta_lbl: Label
var _relic_bar: HBoxContainer
var _bgm_btn: Button
var _sfx_btn: Button

var _enemy_stage: EnemyStage
var _preview_capsule: PanelContainer
var _preview_lbl: Label

var _board_view: BoardView

var _player_avatar: TextureRect
var _hp_trail_bar: ProgressBar
var _hp_bar: ProgressBar
var _hp_lbl: Label
var _shield_lbl: Label
var _predict_lbl: Label
var _passive_lbl: Label
var _solen_btn_row: HBoxContainer
var _solen_dbl_btn: Button
var _solen_inv_btn: Button

var _target_banner: PanelContainer
var _target_lbl: Label
var _boss_cut_until := 0
var _scroll_buttons: Dictionary = {}
var _crucible_btn: Button


func _ready() -> void:
	combat_sm = CombatStateMachine.new()
	add_child(combat_sm)
	combat_sm.state_updated.connect(_refresh_all)
	combat_sm.battle_won.connect(_on_battle_won)
	combat_sm.battle_lost.connect(_on_battle_lost)
	combat_sm.targeting_changed.connect(_on_targeting_changed)
	combat_sm.enemy_attack_executed.connect(_on_enemy_attack_executed)

	_build_five_zone_ui()
	_build_impact_panel()
	combat_sm.impact_cue.connect(_show_impact)
	_board_view.bind_combat(combat_sm)
	_board_view.enemy_hit_target_cb = Callable(self, "get_enemy_hit_global_pos")
	_board_view.player_shield_target_cb = Callable(self, "get_player_shield_global_pos")
	_board_view.slide_requested.connect(func(d: String) -> void: combat_sm.request_slide(d))
	_board_view.cell_clicked.connect(func(c: Vector2i) -> void: combat_sm.handle_cell_clicked(c))
	_board_view.preview_updated.connect(_on_preview_updated)


func get_enemy_hit_global_pos() -> Vector2:
	return _enemy_stage.get_hit_global_pos()


func get_player_shield_global_pos() -> Vector2:
	if _shield_lbl != null:
		return _shield_lbl.global_position + _shield_lbl.size * 0.5
	return global_position + Vector2(270, 790)


func begin_encounter(enemy_data: Dictionary, node_label: String) -> void:
	EventBus.battle_accents_cleared.emit()
	_boss_cut_until = 0
	if _impact_tween:
		_impact_tween.kill()
	_impact.hide()
	_node_lbl.text = node_label
	var c_tex: Texture2D = load("res://assets/art/char_%s.png" % RunManager.character_id)
	if c_tex != null and _player_avatar != null:
		_player_avatar.texture = c_tex
	_hp_trail_bar.max_value = RunManager.max_hp
	_hp_trail_bar.value = RunManager.current_hp
	combat_sm.start_battle(enemy_data)
	_enemy_stage.bind_enemy(combat_sm.enemy)
	_refresh_all()
	call_deferred("_deferred_render")


func _build_impact_panel() -> void:
	_enemy_stage.add_child(_impact)
	_impact.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_impact.offset_left = 8
	_impact.offset_right = -8
	_impact.offset_top = 10
	_impact.offset_bottom = -10
	_impact.add_theme_stylebox_override("panel", UiTheme.painted_style(preload("res://assets/interface/ink.svg")))
	_impact.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var strip := HBoxContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_impact.add_child(strip)
	_impact_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_impact_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_impact_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_impact_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(_impact_art)
	_impact_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_impact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_impact_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_impact_label.add_theme_font_size_override("font_size", 30)
	_impact_label.add_theme_color_override("font_color", Color("#ffdc8d"))
	_impact_label.add_theme_constant_override("outline_size", 5)
	strip.add_child(_impact_label)
	_impact.hide()


func _show_impact(label: String, boss_portrait: bool) -> void:
	if not boss_portrait and Time.get_ticks_msec() < _boss_cut_until:
		return
	if boss_portrait:
		_boss_cut_until = Time.get_ticks_msec() + 650
		AudioSynth.play_boss_phase()
		AudioSynth.play_bgm("boss_p2")
		var anchor := get_enemy_hit_global_pos()
		EventBus.battle_accent_requested.emit("mirror" if combat_sm.enemy.enemy_id == "twin_mirror" else "gravity", anchor, _enemy_stage.size.y * 1.4, 0, anchor)
	if _impact_tween:
		_impact_tween.kill()
	_impact_art.texture = load("res://assets/art/boss_%s_p2.jpg" % combat_sm.enemy.enemy_id) if boss_portrait else _player_avatar.texture
	_impact_label.text = label
	_impact.show()
	_impact.modulate.a = 0.0
	_impact.offset_left = -16
	_impact_tween = create_tween()
	_impact_tween.tween_property(_impact, "offset_left", 8.0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_impact_tween.parallel().tween_property(_impact, "modulate:a", 1.0, 0.1)
	_impact_tween.tween_interval(0.60)
	_impact_tween.tween_property(_impact, "modulate:a", 0.0, 0.20)
	_impact_tween.tween_callback(_impact.hide)


func _deferred_render() -> void:
	_board_view.render_board()


func _build_five_zone_ui() -> void:
	var root_margin: MarginContainer = MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 14)
	root_margin.add_theme_constant_override("margin_right", 14)
	root_margin.add_theme_constant_override("margin_top", 10)
	root_margin.add_theme_constant_override("margin_bottom", 10)
	add_child(root_margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	root_margin.add_child(vbox)

	# --- Zone 1: Top Run Status Bar + Audio/Restart Controls ---
	var z1: PanelContainer = PanelContainer.new()
	z1.add_theme_stylebox_override("panel", UiTheme.painted_style(preload("res://assets/interface/ink.svg")))
	vbox.add_child(z1)

	var z1_m: MarginContainer = MarginContainer.new()
	z1_m.add_theme_constant_override("margin_left", 10)
	z1_m.add_theme_constant_override("margin_right", 8)
	z1_m.add_theme_constant_override("margin_top", 5)
	z1_m.add_theme_constant_override("margin_bottom", 5)
	z1.add_child(z1_m)

	var z1_v: VBoxContainer = VBoxContainer.new()
	z1_v.add_theme_constant_override("separation", 4)
	z1_m.add_child(z1_v)

	var z1_top: HBoxContainer = HBoxContainer.new()
	z1_top.add_theme_constant_override("separation", 6)
	z1_v.add_child(z1_top)

	_node_lbl = Label.new()
	_node_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_node_lbl.add_theme_font_size_override("font_size", 13)
	_node_lbl.add_theme_color_override("font_color", UiTheme.SHD_CYAN)
	z1_top.add_child(_node_lbl)

	var gold_icon: TextureRect = TextureRect.new()
	gold_icon.custom_minimum_size = Vector2(18, 18)
	gold_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gold_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gold_icon.texture = IconHelper.get_hud_icon("gold")
	z1_top.add_child(gold_icon)

	_gold_lbl = Label.new()
	_gold_lbl.add_theme_font_size_override("font_size", 13)
	_gold_lbl.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)
	z1_top.add_child(_gold_lbl)

	_bgm_btn = Button.new()
	_bgm_btn.text = "🎵音"
	_bgm_btn.tooltip_text = "开启/关闭背景音乐"
	_bgm_btn.custom_minimum_size = Vector2(46, 26)
	_bgm_btn.add_theme_font_size_override("font_size", 11)
	_bgm_btn.pressed.connect(func() -> void:
		var on: bool = AudioSynth.toggle_bgm()
		_bgm_btn.text = "🎵音" if on else "🔇静"
	)
	_bgm_btn.flat = true
	z1_top.add_child(_bgm_btn)

	_sfx_btn = Button.new()
	_sfx_btn.text = "🔊效"
	_sfx_btn.tooltip_text = "开启/关闭音效"
	_sfx_btn.custom_minimum_size = Vector2(46, 26)
	_sfx_btn.add_theme_font_size_override("font_size", 11)
	_sfx_btn.pressed.connect(func() -> void:
		var on: bool = AudioSynth.toggle_sfx()
		_sfx_btn.text = "🔊效" if on else "🔈静"
	)
	_sfx_btn.flat = true
	z1_top.add_child(_sfx_btn)

	var restart_btn: Button = Button.new()
	restart_btn.text = "↺重开"
	restart_btn.tooltip_text = "返回角色选择"
	restart_btn.custom_minimum_size = Vector2(48, 26)
	restart_btn.add_theme_font_size_override("font_size", 11)
	restart_btn.pressed.connect(func() -> void:
		AudioSynth.play_ui_click()
		combat_sm.cleanup_battle()
		EventBus.danger_vignette_changed.emit(0.0)
		restart_requested.emit()
	)
	restart_btn.flat = true
	z1_top.add_child(restart_btn)

	var z1_bot: HBoxContainer = HBoxContainer.new()
	z1_bot.add_theme_constant_override("separation", 8)
	z1_v.add_child(z1_bot)

	_meta_lbl = Label.new()
	_meta_lbl.add_theme_font_size_override("font_size", 11)
	_meta_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	z1_bot.add_child(_meta_lbl)

	_relic_bar = HBoxContainer.new()
	_relic_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_relic_bar.alignment = BoxContainer.ALIGNMENT_END
	_relic_bar.add_theme_constant_override("separation", 4)
	z1_bot.add_child(_relic_bar)

	# --- Zone 2: Enemy Stage ---
	_enemy_stage = EnemyStage.new()
	_enemy_stage.custom_minimum_size = Vector2(0, 146)
	vbox.add_child(_enemy_stage)

	# Drag Preview Capsule
	_preview_capsule = PanelContainer.new()
	_preview_capsule.custom_minimum_size = Vector2(0, 28)
	_preview_capsule.add_theme_stylebox_override("panel", UiTheme.painted_style(preload("res://assets/interface/ink.svg")))


	_preview_lbl = Label.new()
	_preview_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_lbl.add_theme_font_size_override("font_size", 12)
	_preview_lbl.text = "拖拽棋盘预演红蓝撞击（或方向键 / WASD 滑动）"
	_preview_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	_preview_capsule.add_child(_preview_lbl)

	# --- Zone 3: Core 5x5 Board ---
	var board_center: CenterContainer = CenterContainer.new()
	board_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(board_center)

	_board_view = BoardView.new()
	_board_view.custom_minimum_size = Vector2(452, 452)
	board_center.add_child(_board_view)
	vbox.add_child(_preview_capsule)

	# --- Zone 4: Player Avatar + HP Trail + Shield + Predictor ---
	var z4: PanelContainer = PanelContainer.new()
	z4.add_theme_stylebox_override("panel", UiTheme.painted_style(preload("res://assets/interface/ink.svg")))
	vbox.add_child(z4)

	var z4_m: MarginContainer = MarginContainer.new()
	z4_m.add_theme_constant_override("margin_left", 10)
	z4_m.add_theme_constant_override("margin_right", 10)
	z4_m.add_theme_constant_override("margin_top", 7)
	z4_m.add_theme_constant_override("margin_bottom", 7)
	z4.add_child(z4_m)

	var z4_hbox: HBoxContainer = HBoxContainer.new()
	z4_hbox.add_theme_constant_override("separation", 10)
	z4_m.add_child(z4_hbox)

	var av_frame: PanelContainer = PanelContainer.new()
	av_frame.custom_minimum_size = Vector2(48, 48)
	av_frame.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#19191e"), UiTheme.SHD_CYAN, 10, 1))
	z4_hbox.add_child(av_frame)

	_player_avatar = TextureRect.new()
	_player_avatar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_player_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_player_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	av_frame.add_child(_player_avatar)

	var z4_v: VBoxContainer = VBoxContainer.new()
	z4_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z4_v.add_theme_constant_override("separation", 5)
	z4_hbox.add_child(z4_v)

	var z4_row1: HBoxContainer = HBoxContainer.new()
	z4_row1.add_theme_constant_override("separation", 8)
	z4_v.add_child(z4_row1)

	var hp_wrap: Control = Control.new()
	hp_wrap.custom_minimum_size = Vector2(150, 22)
	z4_row1.add_child(hp_wrap)

	_hp_trail_bar = ProgressBar.new()
	_hp_trail_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_trail_bar.show_percentage = false
	_hp_trail_bar.add_theme_stylebox_override("background", UiTheme.make_panel(Color("#0F172A"), Color(1, 1, 1, 0.1), 6, 1))
	_hp_trail_bar.add_theme_stylebox_override("fill", UiTheme.make_panel(UiTheme.NOVA_GOLD, UiTheme.NOVA_GOLD, 6, 0))
	hp_wrap.add_child(_hp_trail_bar)

	_hp_bar = ProgressBar.new()
	_hp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_bar.show_percentage = false
	_hp_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	_hp_bar.add_theme_stylebox_override("fill", UiTheme.make_panel(Color("#649b81"), Color("#88b9a2"), 6, 1))
	hp_wrap.add_child(_hp_bar)

	_hp_lbl = Label.new()
	_hp_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_lbl.add_theme_font_size_override("font_size", 11)
	_hp_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_hp_lbl.add_theme_constant_override("outline_size", 2)
	hp_wrap.add_child(_hp_lbl)

	var shd_icon: TextureRect = TextureRect.new()
	shd_icon.custom_minimum_size = Vector2(18, 18)
	shd_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shd_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shd_icon.texture = IconHelper.get_hud_icon("shield")
	z4_row1.add_child(shd_icon)

	_shield_lbl = Label.new()
	_shield_lbl.add_theme_font_size_override("font_size", 14)
	_shield_lbl.add_theme_color_override("font_color", UiTheme.SHD_CYAN)
	z4_row1.add_child(_shield_lbl)

	_predict_lbl = Label.new()
	_predict_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_predict_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_predict_lbl.add_theme_font_size_override("font_size", 12)
	z4_row1.add_child(_predict_lbl)

	var z4_row2: HBoxContainer = HBoxContainer.new()
	z4_row2.add_theme_constant_override("separation", 6)
	z4_v.add_child(z4_row2)

	_passive_lbl = Label.new()
	_passive_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_passive_lbl.add_theme_font_size_override("font_size", 11)
	_passive_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	z4_row2.add_child(_passive_lbl)

	_solen_btn_row = HBoxContainer.new()
	_solen_btn_row.add_theme_constant_override("separation", 4)
	_solen_btn_row.visible = false
	z4_row2.add_child(_solen_btn_row)

	_solen_dbl_btn = Button.new()
	_solen_dbl_btn.text = "翻倍"
	_solen_dbl_btn.pressed.connect(func() -> void: combat_sm.activate_solen_flask("double"))
	_solen_btn_row.add_child(_solen_dbl_btn)

	_solen_inv_btn = Button.new()
	_solen_inv_btn.text = "反物质"
	_solen_inv_btn.pressed.connect(func() -> void: combat_sm.activate_solen_flask("invert"))
	_solen_btn_row.add_child(_solen_inv_btn)

	# --- Zone 5: Tactical Dock ---
	_target_banner = PanelContainer.new()
	_target_banner.visible = false
	_target_banner.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#422006"), UiTheme.NOVA_GOLD, 10, 2))
	vbox.add_child(_target_banner)

	var tb_row: HBoxContainer = HBoxContainer.new()
	_target_banner.add_child(tb_row)
	_target_lbl = Label.new()
	_target_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_lbl.add_theme_font_size_override("font_size", 12)
	_target_lbl.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)
	tb_row.add_child(_target_lbl)

	var cancel_btn: Button = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.pressed.connect(func() -> void: combat_sm.cancel_target_mode())
	tb_row.add_child(cancel_btn)

	var dock: HBoxContainer = HBoxContainer.new()
	dock.add_theme_constant_override("separation", 6)
	dock.custom_minimum_size = Vector2(0, 58)
	vbox.add_child(dock)

	var scroll_defs: Array = [
		{"id": "hammer", "label": "重锤", "tip": "销毁任意格或破冰（不耗步）"},
		{"id": "swap", "label": "换位", "tip": "互换任意两格位置（不耗步）"},
		{"id": "hourglass", "label": "时停", "tip": "敌人倒计时 +2 步（不耗步）"},
		{"id": "phase_unity", "label": "合一", "tip": "下步红青均产 100% 攻+盾"},
	]
	for sd in scroll_defs:
		var sid: String = str(sd["id"])
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.expand_icon = true
		btn.icon = IconHelper.get_scroll_icon(sid)
		btn.add_theme_font_size_override("font_size", 13)
		btn.tooltip_text = str(sd["tip"])
		UiTheme.painted_button(btn, true)
		btn.pressed.connect(func() -> void: combat_sm.activate_scroll(sid))
		dock.add_child(btn)
		_scroll_buttons[sid] = {"btn": btn, "label": str(sd["label"])}

	_crucible_btn = Button.new()
	_crucible_btn.text = "坩埚"
	_crucible_btn.expand_icon = true
	_crucible_btn.icon = IconHelper.get_relic_icon("alchemy_crucible")
	_crucible_btn.add_theme_font_size_override("font_size", 13)
	_crucible_btn.tooltip_text = "【炼金坩埚】点击 ≥64 方块引爆 3× 伤害"
	UiTheme.painted_button(_crucible_btn, true)
	_crucible_btn.visible = false
	_crucible_btn.pressed.connect(func() -> void: combat_sm.activate_alchemy_crucible())
	dock.add_child(_crucible_btn)


func _on_targeting_changed(mode: String, prompt: String) -> void:
	_target_banner.visible = (mode != "")
	_target_lbl.text = "  " + prompt


func _battle_hint() -> String:
	match combat_sm.enemy.enemy_id:
		"void_bomber":
			var fuse := 99
			for row in combat_sm.grid:
				for tile in row:
					if tile != null and tile.is_bomb:
						fuse = mini(fuse, tile.bomb_turns)
			if fuse < 99:
				return "最近引信剩 %d 步 · 用普通 4 拆弹，反击 32 真伤" % fuse
			return "留一个 4 撞炸弹 4 · 拆除造成 32 真伤"
		"frost_sentry": return "左右拖动试试：后方红块撞出攻击，青块撞出护盾" if combat_sm.turn_count == 0 else "撞冰或在冰旁合并可破冰 · 拖动预览，松手行动"
	return "拖动预览攻防 · 方向键 / WASD 直接滑动"


func _on_preview_updated(pdata: Dictionary) -> void:
	if bool(pdata.get("blocked", false)):
		_preview_capsule.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#450A0A"), UiTheme.ATK_RED, 14, 1))
		_preview_lbl.text = "🔒 该滑动方向已被 Boss 封锁！"
		_preview_lbl.add_theme_color_override("font_color", Color("#FCA5A5"))
		return
	if not bool(pdata.get("valid", false)):
		_preview_capsule.add_theme_stylebox_override("panel", UiTheme.painted_style(preload("res://assets/interface/ink.svg")))
		_preview_lbl.text = _battle_hint()
		_preview_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		return

	var dmg: int = int(pdata.get("damage", 0))
	var shd: int = int(pdata.get("shield", 0))
	var pure: int = int(pdata.get("pure_count", 0))
	var novas: Array = pdata.get("supernovas", [])
	var parts: Array = []
	var defuse_damage := 0
	for merge in pdata.get("merges", []):
		if merge.get("bomb_defused", false):
			defuse_damage += 32
	if defuse_damage > 0:
		parts.append("拆弹 +%d 真伤" % defuse_damage)
	if dmg > 0:
		if combat_sm.enemy.filter_mode != "":
			var filtered := combat_sm.enemy.filter_hit(dmg)
			parts.append("合并攻 %d → 滤后 %d" % [dmg, filtered])
			if filtered >= combat_sm.enemy.current_hp - floori(combat_sm.enemy.max_hp * combat_sm.enemy.phase_lock_ratio):
				parts.append("触达半血 · 裂镜")
		else:
			parts.append("⚔ 预计伤害 %d" % dmg)
	if shd > 0:
		parts.append("🛡 预计护盾 +%d" % shd)
	if pure > 0:
		parts.append("★纯色×%d" % pure)
	if not novas.is_empty():
		parts.append("☀ 触发超新星!!")
	if parts.is_empty():
		parts.append("仅位移（无合并）")

	var enemy_survives := dmg + defuse_damage < combat_sm.enemy.current_hp
	if enemy_survives and int(pdata.get("blast_damage", 0)) > 0:
		parts.append("引爆 −%d HP" % int(pdata.blast_damage))
	if enemy_survives and combat_sm.enemy.countdown == 1 and combat_sm.enemy.enemy_id in ["frost_sentry", "void_bomber"]:
		var missing := maxi(0, combat_sm.enemy.get_projected_attack() - combat_sm.player_shield - shd)
		parts.append("迎击缺盾 %d" % missing if missing > 0 else "盾可挡本击")
	var border_col: Color = UiTheme.NOVA_GOLD if not novas.is_empty() else (UiTheme.ATK_RED if dmg >= shd and dmg > 0 else UiTheme.SHD_CYAN)
	_preview_capsule.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#383032"), border_col, 14, 2))
	_preview_lbl.text = "   ".join(parts)
	_preview_lbl.add_theme_color_override("font_color", Color.WHITE)


func _refresh_all() -> void:
	if combat_sm == null:
		return

	_bgm_btn.text = "🎵音" if AudioSynth.is_bgm_enabled() else "🔇静"
	_sfx_btn.text = "🔊效" if AudioSynth.is_sfx_enabled() else "🔈静"

	_preview_lbl.text = _battle_hint()
	_gold_lbl.text = "%d G" % RunManager.gold
	var grid_tag: String = "%d×%d" % [RunManager.active_rows, RunManager.active_cols]
	var red_pct: int = roundi(RunManager.red_spawn_ratio * 100.0)
	_meta_lbl.text = "步:%d | 矩阵:%s | 超新星:%d | 光环:+%d%% | 红%d%%/青%d%%" % [
		combat_sm.turn_count,
		grid_tag,
		RunManager.supernova_threshold,
		combat_sm.supernova_stacks * 15,
		red_pct,
		100 - red_pct,
	]

	for child in _relic_bar.get_children():
		child.queue_free()
	for rid in RunManager.owned_relic_ids:
		var rdata: Dictionary = DataLoader.get_relic(str(rid))
		var rname: String = str(rdata.get("name", rid))
		var is_rare: bool = str(rdata.get("rarity", "common")) == "rare"
		var frame: PanelContainer = PanelContainer.new()
		frame.custom_minimum_size = Vector2(24, 24)
		frame.tooltip_text = "%s：%s" % [rname, str(rdata.get("desc", ""))]
		frame.mouse_filter = Control.MOUSE_FILTER_PASS
		frame.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#19191e"), UiTheme.NOVA_GOLD if is_rare else UiTheme.SHD_CYAN, 5, 1))
		var tex_r: TextureRect = TextureRect.new()
		tex_r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_r.texture = IconHelper.get_relic_icon(str(rid))
		frame.add_child(tex_r)
		_relic_bar.add_child(frame)

	_enemy_stage.refresh()
	_board_view.render_board()

	_hp_bar.max_value = RunManager.max_hp
	_hp_bar.value = RunManager.current_hp
	_hp_trail_bar.max_value = RunManager.max_hp
	var tw_hp: Tween = _hp_trail_bar.create_tween()
	tw_hp.tween_property(_hp_trail_bar, "value", float(RunManager.current_hp), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_hp_lbl.text = "%d / %d" % [RunManager.current_hp, RunManager.max_hp]
	_shield_lbl.text = "%d" % combat_sm.player_shield

	var incoming: int = combat_sm.enemy.get_projected_attack()
	var net_loss: int = maxi(0, incoming - combat_sm.player_shield)
	if combat_sm.enemy.countdown <= 1:
		if net_loss == 0:
			_predict_lbl.text = "✓ 安全抵挡 (%d)" % incoming
			_predict_lbl.add_theme_color_override("font_color", UiTheme.SHD_CYAN)
			EventBus.danger_vignette_changed.emit(0.0)
		else:
			_predict_lbl.text = "⚠ 破防 -%d HP" % net_loss
			_predict_lbl.add_theme_color_override("font_color", UiTheme.ATK_RED)
			EventBus.danger_vignette_changed.emit(1.0)
	else:
		_predict_lbl.text = "来袭 %d (%d步)" % [incoming, combat_sm.enemy.countdown]
		_predict_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		EventBus.danger_vignette_changed.emit(0.0)

	_solen_btn_row.visible = false
	match RunManager.character_id:
		"barton":
			var req: int = RunManager.get_long_axis() - 1
			_passive_lbl.text = "重锤惯性：滑≥%d格+40%% | 余盾 +%d 伤" % [req, combat_sm.relics.barton_carry_shield_bonus]
		"vera":
			_passive_lbl.text = "相位残影：交替生全息2 | 延后 %d/3" % combat_sm.relics.vera_alt_counter
		"solen":
			var ch: int = combat_sm.relics.solen_flask_charge
			_passive_lbl.text = "等价烧瓶：销毁回2HP | 充能 %d/5" % ch
			_solen_btn_row.visible = true
			_solen_dbl_btn.disabled = (ch < 5)
			_solen_inv_btn.disabled = (ch < 5)

	for sid in _scroll_buttons.keys():
		var info: Dictionary = _scroll_buttons[sid]
		var btn: Button = info["btn"]
		var cnt: int = int(RunManager.scrolls.get(sid, 0))
		btn.text = "%s×%d" % [str(info["label"]), cnt]
		btn.disabled = (cnt <= 0)
	_crucible_btn.visible = RunManager.has_relic("alchemy_crucible")


func _on_enemy_attack_executed(dmg: int, absorbed: int) -> void:
	_enemy_stage.play_attack_lunge()
	var from_p: Vector2 = get_enemy_hit_global_pos()
	var to_p: Vector2 = get_player_shield_global_pos()
	var kind := "guard" if absorbed == dmg else ("fracture" if absorbed > 0 else "hurt")
	EventBus.vfx_bolt_requested.emit(from_p, to_p, UiTheme.ATK_RED, dmg, kind, dmg - absorbed)


func _on_battle_won(reward_gold: int) -> void:
	EventBus.danger_vignette_changed.emit(0.0)
	combat_sm.cleanup_battle()
	battle_finished_victory.emit(reward_gold)


func _on_battle_lost() -> void:
	EventBus.danger_vignette_changed.emit(0.0)
	combat_sm.cleanup_battle()
	battle_finished_defeat.emit()
