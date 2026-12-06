class_name MainRouter
extends Control
## Root Scene Router: Manages Bespoke Deep-Space Singularity Backdrop,
## Screen Post-FX Shader, VfxManager Canvas, Adaptive BGM, Smooth Transitions, & 6-Node Flow.

var _stage_container: Control
var _vfx_manager: VfxManager
var _screen_fx_rect: ColorRect
var _screen_fx_mat: ShaderMaterial
var _fx_overlay: Control

var _char_select: CharacterSelectScreen
var _combat_screen: CombatScreen
var _reward_overlay: RewardOverlay
var _event_screen: EventScreen
var _shop_screen: ShopScreen
var _ending_overlay: Control

var _shake_time: float = 0.0
var _shake_intensity: float = 0.0


func _ready() -> void:
	theme = UiTheme.build_theme()

	# 1. Bespoke Dark Cyber Singularity Backdrop + Backdrop Shader
	var bg_tex_rect: TextureRect = TextureRect.new()
	bg_tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_tex: Texture2D = load("res://assets/art/bg_singularity.png")
	if bg_tex != null:
		bg_tex_rect.texture = bg_tex
	var bg_shader: Shader = load("res://shaders/backdrop_fx.gdshader")
	if bg_shader != null:
		var bg_mat: ShaderMaterial = ShaderMaterial.new()
		bg_mat.shader = bg_shader
		bg_tex_rect.material = bg_mat
	add_child(bg_tex_rect)

	# 2. Main UI Stage Container
	_stage_container = Control.new()
	_stage_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stage_container)

	# 3. Full-Screen Post-FX Layer (hidden when idle so 0% screen-texture blur)
	_screen_fx_rect = ColorRect.new()
	_screen_fx_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_fx_rect.visible = false
	var fx_shader: Shader = load("res://shaders/screen_fx.gdshader")
	if fx_shader != null:
		_screen_fx_mat = ShaderMaterial.new()
		_screen_fx_mat.shader = fx_shader
		_screen_fx_rect.material = _screen_fx_mat
	add_child(_screen_fx_rect)

	# 4. 60fps Homing Bolt & Particle VFX Canvas
	_vfx_manager = VfxManager.new()
	_vfx_manager.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vfx_manager.bind_screen_fx(_screen_fx_mat, _screen_fx_rect)
	add_child(_vfx_manager)

	# 5. Floating Damage / Status Text Layer
	_fx_overlay = Control.new()
	_fx_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx_overlay)

	EventBus.floating_text_requested.connect(_spawn_floating_text)
	EventBus.screen_shake_requested.connect(_trigger_shake)

	_init_screens()
	_show_character_select()


func _process(delta: float) -> void:
	if _shake_time > 0.0:
		_shake_time -= delta
		if _shake_time <= 0.0:
			_stage_container.position = Vector2.ZERO
		else:
			_stage_container.position = Vector2(
				randf_range(-_shake_intensity, _shake_intensity),
				randf_range(-_shake_intensity, _shake_intensity)
			)


func _init_screens() -> void:
	var cs_scene: PackedScene = load("res://scenes/character_select.tscn")
	_char_select = cs_scene.instantiate() as CharacterSelectScreen
	_char_select.character_chosen.connect(_on_character_chosen)
	_stage_container.add_child(_char_select)

	var cb_scene: PackedScene = load("res://scenes/combat_screen.tscn")
	_combat_screen = cb_scene.instantiate() as CombatScreen
	_combat_screen.battle_finished_victory.connect(_on_battle_victory)
	_combat_screen.battle_finished_defeat.connect(_on_battle_defeat)
	_combat_screen.restart_requested.connect(_show_character_select)
	_stage_container.add_child(_combat_screen)

	_reward_overlay = RewardOverlay.new()
	_reward_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reward_overlay.reward_completed.connect(_advance_to_next_node)
	_stage_container.add_child(_reward_overlay)

	_event_screen = EventScreen.new()
	_event_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_event_screen.event_completed.connect(_advance_to_next_node)
	_stage_container.add_child(_event_screen)

	_shop_screen = ShopScreen.new()
	_shop_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop_screen.shop_completed.connect(_advance_to_next_node)
	_stage_container.add_child(_shop_screen)

	_ending_overlay = _build_ending_overlay()
	_stage_container.add_child(_ending_overlay)


func _hide_all() -> void:
	_char_select.visible = false
	_combat_screen.visible = false
	_reward_overlay.visible = false
	_event_screen.visible = false
	_shop_screen.visible = false
	_ending_overlay.visible = false


func _fade_in(ctrl: Control) -> void:
	ctrl.visible = true
	ctrl.modulate.a = 0.0
	var tw: Tween = ctrl.create_tween()
	tw.tween_property(ctrl, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _show_character_select() -> void:
	_hide_all()
	_fade_in(_char_select)
	EventBus.danger_vignette_changed.emit(0.0)
	AudioSynth.play_bgm("lobby")


func _on_character_chosen(char_id: String) -> void:
	RunManager.start_new_run(char_id)
	_enter_current_node()


func _enter_current_node() -> void:
	var node: Dictionary = RunManager.get_current_node()
	if node.is_empty():
		_show_ending(true)
		return

	_hide_all()
	var ntype: String = str(node.get("type", "combat"))
	match ntype:
		"combat":
			var eid: String = str(node.get("enemy_id", "frost_sentry"))
			var edata: Dictionary = DataLoader.get_enemy(eid)
			_fade_in(_combat_screen)
			AudioSynth.play_bgm("boss" if edata.get("tier") == "boss" else "combat")
			_combat_screen.begin_encounter(edata, str(node.get("label", "")))
		"event":
			_fade_in(_event_screen)
			AudioSynth.play_bgm("lobby")
			_event_screen.refresh()
		"shop":
			_fade_in(_shop_screen)
			AudioSynth.play_bgm("lobby")
			_shop_screen.open_shop()


func _on_battle_victory(reward_gold: int) -> void:
	AudioSynth.play_victory()
	var next_node: Dictionary = DataLoader.get_node_info(RunManager.node_index + 1)
	if next_node.is_empty():
		_show_ending(true)
		return
	_fade_in(_reward_overlay)
	_reward_overlay.present_rewards(reward_gold)


func _on_battle_defeat() -> void:
	AudioSynth.play_defeat()
	_show_ending(false)


func _advance_to_next_node() -> void:
	if RunManager.advance_node():
		_enter_current_node()
	else:
		_show_ending(true)


func _build_ending_overlay() -> Control:
	var root: Control = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.05, 0.09, 0.90)
	root.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 320)
	card.add_theme_stylebox_override("panel", UiTheme.make_panel(UiTheme.BG_PANEL, UiTheme.NOVA_GOLD, 18, 2))
	center.add_child(card)

	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 28)
	m.add_theme_constant_override("margin_bottom", 28)
	card.add_child(m)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	m.add_child(v)

	var t: Label = Label.new()
	t.name = "TitleLabel"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 28)
	v.add_child(t)

	var desc: Label = Label.new()
	desc.name = "DescLabel"
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14)
	v.add_child(desc)

	var btn: Button = Button.new()
	btn.text = "返回角色选择，开启新一局"
	btn.custom_minimum_size = Vector2(0, 46)
	btn.pressed.connect(func() -> void:
		AudioSynth.play_ui_click()
		_show_character_select()
	)
	v.add_child(btn)
	return root


func _show_ending(victory: bool) -> void:
	_hide_all()
	_fade_in(_ending_overlay)
	AudioSynth.play_bgm("lobby")
	var title_lbl: Label = _ending_overlay.find_child("TitleLabel", true, false) as Label
	var desc_lbl: Label = _ending_overlay.find_child("DescLabel", true, false) as Label
	if victory:
		title_lbl.text = "✦ 奇点矩阵 · 垂直切片通关！"
		title_lbl.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)
		desc_lbl.text = "恭喜击败终极 Boss「奇点主宰·重力畸变体」！\n\n最终矩阵尺寸：%d×%d | 遗物数量：%d | 剩余 HP：%d / %d" % [
			RunManager.active_rows, RunManager.active_cols, RunManager.owned_relic_ids.size(), RunManager.current_hp, RunManager.max_hp
		]
	else:
		title_lbl.text = "✕ 矩阵崩溃 · 潜入失败"
		title_lbl.add_theme_color_override("font_color", UiTheme.ATK_RED)
		desc_lbl.text = "你在节点 %d / 6 倒下了。\n尝试调整红青攻防撞击节奏，或善用卷轴与 5×5 扩容！" % (RunManager.node_index + 1)


func _trigger_shake(intensity: float, duration: float) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_time = maxf(_shake_time, duration)


func _spawn_floating_text(text: String, color: Color, world_hint: String) -> void:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_overlay.add_child(lbl)

	var y_base: float = 440.0
	if world_hint == "enemy":
		y_base = 170.0
	elif world_hint == "player":
		y_base = 760.0
	var x_pos: float = clampf(size.x * 0.5 - 90.0 + randf_range(-55.0, 55.0), 20.0, size.x - 180.0)
	lbl.position = Vector2(x_pos, y_base + randf_range(-16.0, 16.0))

	var tw: Tween = lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 52.0, 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.78).set_delay(0.25)
	tw.chain().tween_callback(lbl.queue_free)
