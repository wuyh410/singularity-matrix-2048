class_name BoardView
extends Control
## Renders the 5x5 Implicit Mother-Grid, Permanent Terrains, 1-Step Red Crosshairs,
## TileViews with 85ms Tween Slide, 1ms Real-Time Drag Collision Preview Arrows,
## Directional Energy Wave, & Homing Attack/Shield VFX emission.

signal slide_requested(dir: String)
signal cell_clicked(cell: Vector2i)
signal preview_updated(preview_data: Dictionary)

const GRID_MAX: int = 5
const PAD: float = 23.0
const GAP: float = 7.0
const DRAG_TRIGGER_PX: float = 18.0
const DRAG_CANCEL_PX: float = 12.0

var combat_sm: CombatStateMachine = null
var enemy_hit_target_cb: Callable
var player_shield_target_cb: Callable

var _shell: Panel
var _cells_layer: Control
var _tiles_layer: Control
var _wave_layer: _WaveOverlay
var _preview_layer: _PreviewOverlay

var _cell_panels: Array = []
var _cell_labels: Array = []
var _tile_views: Dictionary = {} # tile_id -> TileView
var _last_events: Array = []

var _dragging: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _preview_dir: String = ""
var _targeting_active: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_layers()
	EventBus.action_events_emitted.connect(_on_action_events)


func _build_layers() -> void:
	_shell = Panel.new()
	_shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shell.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#342a28f8"), Color("#af8e66ad"), 16, 2))
	add_child(_shell)
	var mat := TextureRect.new()
	mat.texture = preload("res://assets/interface/battle_mat.svg")
	mat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shell.add_child(mat)

	_cells_layer = Control.new()
	_cells_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cells_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cells_layer)

	_cell_panels.clear()
	_cell_labels.clear()
	for r in range(GRID_MAX):
		var row_p: Array = []
		var row_l: Array = []
		for c in range(GRID_MAX):
			var p: Panel = Panel.new()
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_cells_layer.add_child(p)
			var lbl: Label = Label.new()
			lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl.add_theme_font_size_override("font_size", 11)
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.add_child(lbl)
			row_p.append(p)
			row_l.append(lbl)
		_cell_panels.append(row_p)
		_cell_labels.append(row_l)

	_tiles_layer = Control.new()
	_tiles_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tiles_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tiles_layer)

	_wave_layer = _WaveOverlay.new()
	_wave_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wave_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wave_layer)

	_preview_layer = _PreviewOverlay.new()
	_preview_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_preview_layer)


func bind_combat(sm: CombatStateMachine) -> void:
	combat_sm = sm
	if not sm.board_rotated_90.is_connected(_on_board_rotated):
		sm.board_rotated_90.connect(_on_board_rotated)
	if not sm.supernova_triggered.is_connected(_on_supernova_triggered):
		sm.supernova_triggered.connect(_on_supernova_triggered)
	if not sm.targeting_changed.is_connected(_on_targeting_changed):
		sm.targeting_changed.connect(_on_targeting_changed)


func _on_targeting_changed(mode: String, _prompt: String) -> void:
	_targeting_active = (mode != "")
	var border_col: Color = UiTheme.NOVA_GOLD if _targeting_active else Color("#af8e66ad")
	_shell.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#342a28f8"), border_col, 3, 2))
	_shell.modulate = Color(1.15, 1.12, 0.88) if _targeting_active else Color.WHITE
	_clear_preview()


func _on_action_events(events: Array) -> void:
	_last_events = events
	if not is_visible_in_tree():
		return

	var enemy_pos: Vector2 = enemy_hit_target_cb.call() if enemy_hit_target_cb.is_valid() else (global_position + Vector2(size.x * 0.5, -140.0))
	var shield_pos: Vector2 = player_shield_target_cb.call() if player_shield_target_cb.is_valid() else (global_position + Vector2(size.x * 0.5, size.y + 45.0))

	var merge_index := 0
	var dominant_red: int = 0
	var dominant_blue: int = 0

	for ev in events:
		var etype: String = str(ev.get("type", ""))
		if etype == "TILE_MERGED":
			var cell: Vector2i = ev.get("to", Vector2i.ZERO)
			var g_pos: Vector2 = global_position + get_cell_rect(cell.y, cell.x).get_center()
			var out_c: String = str(ev.get("output_color", "red"))
			var is_pure: bool = bool(ev.get("is_pure_color", false))
			var val: int = int(ev.get("val", 4))
			var width := get_cell_rect(cell.y, cell.x).size.x
			var defused := bool(ev.get("bomb_defused", false))
			if defused:
				EventBus.battle_accent_requested.emit("latch", g_pos, width * 1.25, 0, g_pos)
				EventBus.battle_accent_requested.emit("counter", g_pos, width, 106, enemy_pos)
				EventBus.battle_accent_requested.emit("impact", enemy_pos, width * 1.55, 192, enemy_pos)
			else:
				EventBus.battle_accent_requested.emit("pure" if is_pure else out_c, g_pos, width * 1.25, mini(3, merge_index) * 45, g_pos)
			merge_index += 1
			if out_c == "red" or ev.get("has_aegis", false):
				dominant_red += val
				if not defused:
					EventBus.vfx_bolt_requested.emit(g_pos, enemy_pos, UiTheme.ATK_RED, val, "strike", 0)
			if out_c == "blue" or ev.get("has_aegis", false):
				dominant_blue += val
				EventBus.vfx_shield_requested.emit(g_pos, shield_pos, val)

		elif etype == "ANNIHILATE":
			var acell: Vector2i = ev.get("cell", Vector2i.ZERO)
			var ag_pos: Vector2 = global_position + get_cell_rect(acell.y, acell.x).get_center()
			EventBus.vfx_burst_requested.emit(ag_pos, UiTheme.VOID_PURPLE, 26, "annihilate")
			EventBus.vfx_bolt_requested.emit(ag_pos, enemy_pos, UiTheme.VOID_PURPLE, int(ev.get("abs_val", 8)) * 4, "void", 0)

	if dominant_red > 0 or dominant_blue > 0:
		_wave_layer.trigger_wave(UiTheme.ATK_RED if dominant_red >= dominant_blue else UiTheme.SHD_CYAN)


func _on_board_rotated() -> void:
	AudioSynth.play_rotate_90()
	pivot_offset = size * 0.5
	rotation_degrees = -90.0
	var tw: Tween = create_tween()
	tw.tween_property(self, "rotation_degrees", 0.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_supernova_triggered(color_type: String, cell: Vector2i, _power: int) -> void:
	var g_pos: Vector2 = global_position + get_cell_rect(cell.y, cell.x).get_center()
	var blue := color_type == "blue"
	var cue := "nova_blue" if blue else "nova_red"
	var target_cb := player_shield_target_cb if blue else enemy_hit_target_cb
	var target: Vector2 = target_cb.call() if target_cb.is_valid() else g_pos
	EventBus.battle_accent_requested.emit(cue, g_pos, get_cell_size() * 3.0, 0, g_pos)
	EventBus.battle_accent_requested.emit("guard" if blue else "strike", target, get_cell_size() * 1.85, 205, target)
	AudioSynth.play_contact(cue)


func get_cell_size() -> float:
	var side: float = minf(size.x, size.y)
	if side <= 0.0:
		side = 420.0
	return (side - PAD * 2.0 - GAP * float(GRID_MAX - 1)) / float(GRID_MAX)


func get_cell_rect(r: int, c: int) -> Rect2:
	var cs: float = get_cell_size()
	var total_w: float = cs * float(GRID_MAX) + GAP * float(GRID_MAX - 1)
	var offset_x: float = (size.x - total_w) * 0.5
	var offset_y: float = (size.y - total_w) * 0.5
	var pos: Vector2 = Vector2(offset_x + float(c) * (cs + GAP), offset_y + float(r) * (cs + GAP))
	return Rect2(pos, Vector2(cs, cs))


func pixel_to_cell(local_pos: Vector2) -> Vector2i:
	for r in range(GRID_MAX):
		for c in range(GRID_MAX):
			if get_cell_rect(r, c).has_point(local_pos):
				return Vector2i(c, r)
	return Vector2i(-1, -1)


func render_board() -> void:
	if combat_sm == null or size.x < 10.0:
		return

	var grav_cells: Array = combat_sm.enemy.get_gravity_well_cells(RunManager.active_rows, RunManager.active_cols)
	var is_compact: bool = RunManager.active_rows >= 5 or RunManager.active_cols >= 5

	for r in range(GRID_MAX):
		for c in range(GRID_MAX):
			var p: Panel = _cell_panels[r][c]
			var lbl: Label = _cell_labels[r][c]
			var rect: Rect2 = get_cell_rect(r, c)
			p.position = rect.position
			p.size = rect.size

			var active: bool = RunManager.is_cell_active(r, c)
			if not active:
				p.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#251c19ac"), Color("#8f704c55"), 3, 1))
				lbl.text = "锁"
				lbl.add_theme_color_override("font_color", Color(0.45, 0.52, 0.62, 0.35))
			else:
				var terr: String = str(RunManager.terrain_grid[r][c])
				var pt: Vector2i = Vector2i(c, r)
				if grav_cells.has(pt):
					p.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.32, 0.08, 0.48, 0.45), UiTheme.VOID_PURPLE, 10, 2))
					lbl.text = "引力+30%"
					lbl.add_theme_color_override("font_color", Color("#E9D5FF"))
				elif terr == "amp":
					p.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.45, 0.25, 0.05, 0.42), UiTheme.NOVA_GOLD, 10, 2))
					lbl.text = "增幅×1.4"
					lbl.add_theme_color_override("font_color", UiTheme.NOVA_GOLD)
				elif terr == "recycle":
					p.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.05, 0.32, 0.18, 0.42), UiTheme.TOXIC_GREEN, 10, 2))
					lbl.text = "回收格"
					lbl.add_theme_color_override("font_color", UiTheme.TOXIC_GREEN)
				elif terr == "shield":
					p.add_theme_stylebox_override("panel", UiTheme.make_panel(Color(0.04, 0.26, 0.38, 0.42), UiTheme.SHD_CYAN, 10, 2))
					lbl.text = "护盾+4"
					lbl.add_theme_color_override("font_color", UiTheme.SHD_CYAN)
				else:
					p.add_theme_stylebox_override("panel", UiTheme.make_panel(Color("#28284288"), Color("#c0a4bfaa"), 3, 1))
					lbl.text = ""

	var merged_ids: Dictionary = {}
	for ev in _last_events:
		if str(ev.get("type", "")) == "TILE_MERGED":
			merged_ids[int(ev.get("tile_id", -1))] = mini(3, merged_ids.size()) * 0.045
	_last_events = []

	var alive_ids: Dictionary = {}
	for r in range(RunManager.active_rows):
		for c in range(RunManager.active_cols):
			var t: TileState = combat_sm.grid[r][c]
			if t == null:
				continue
			alive_ids[t.id] = true
			var rect: Rect2 = get_cell_rect(r, c)
			var tv: TileView = _tile_views.get(t.id, null)
			if tv == null:
				tv = TileView.new()
				tv.position = rect.position
				tv.size = rect.size
				_tiles_layer.add_child(tv)
				_tile_views[t.id] = tv
				tv.setup(t, is_compact)
				if merged_ids.has(t.id):
					tv.play_merge_pop(merged_ids[t.id])
				else:
					tv.play_spawn_pop()
			else:
				tv.size = rect.size
				tv.setup(t, is_compact)
				if tv.position.distance_to(rect.position) > 2.0:
					var tw: Tween = tv.create_tween()
					tw.tween_property(tv, "position", rect.position, 0.085).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				if merged_ids.has(t.id):
					tv.play_merge_pop(merged_ids[t.id])

	for old_id in _tile_views.keys():
		if not alive_ids.has(old_id):
			var old_tv: TileView = _tile_views[old_id]
			if is_instance_valid(old_tv):
				old_tv.queue_free()
			_tile_views.erase(old_id)

	_preview_layer.set_telegraphs(combat_sm.enemy.telegraph_targets, self)


func _gui_input(event: InputEvent) -> void:
	if combat_sm == null:
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _targeting_active:
					var c: Vector2i = pixel_to_cell(mb.position)
					if c.x >= 0:
						cell_clicked.emit(c)
					return
				_dragging = true
				_drag_start = mb.position
				_preview_dir = ""
			else:
				if _dragging:
					var chosen_dir: String = _preview_dir
					_dragging = false
					_clear_preview()
					if chosen_dir != "":
						AudioSynth.play_slide()
						slide_requested.emit(chosen_dir)

	elif event is InputEventMouseMotion and _dragging and not _targeting_active:
		var mm: InputEventMouseMotion = event
		var delta: Vector2 = mm.position - _drag_start
		var dist: float = delta.length()
		if dist < DRAG_CANCEL_PX:
			if _preview_dir != "":
				_clear_preview()
			return
		if dist >= DRAG_TRIGGER_PX:
			var dir: String = ""
			if absf(delta.x) >= absf(delta.y):
				dir = "right" if delta.x > 0.0 else "left"
			else:
				dir = "down" if delta.y > 0.0 else "up"
			if dir != _preview_dir:
				_preview_dir = dir
				_update_drag_preview(dir)


func _unhandled_input(event: InputEvent) -> void:
	if combat_sm == null or not is_visible_in_tree() or _targeting_active:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo:
			var dir: String = ""
			match ke.keycode:
				KEY_LEFT, KEY_A:
					dir = "left"
				KEY_RIGHT, KEY_D:
					dir = "right"
				KEY_UP, KEY_W:
					dir = "up"
				KEY_DOWN, KEY_S:
					dir = "down"
			if dir != "":
				AudioSynth.play_slide()
				slide_requested.emit(dir)
				get_viewport().set_input_as_handled()


func _update_drag_preview(dir: String) -> void:
	var pdata: Dictionary = combat_sm.preview_slide(dir)
	_preview_layer.set_preview(pdata, self)
	preview_updated.emit(pdata)
	EventBus.drag_preview_updated.emit(pdata)


func _clear_preview() -> void:
	_preview_dir = ""
	_preview_layer.clear_preview()
	var empty: Dictionary = {"valid": false, "blocked": false}
	preview_updated.emit(empty)
	EventBus.drag_preview_updated.emit(empty)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		render_board()


class _WaveOverlay extends Control:
	var _t: float = 0.0
	var _active: bool = false
	var _col: Color = UiTheme.ATK_RED

	func trigger_wave(col: Color) -> void:
		_col = col
		_t = 0.0
		_active = true
		queue_redraw()

	func _process(delta: float) -> void:
		if not _active:
			return
		_t += delta / 0.24
		if _t >= 1.0:
			_active = false
		queue_redraw()

	func _draw() -> void:
		if not _active:
			return
		var alpha: float = (1.0 - _t) * 0.35
		draw_rect(Rect2(Vector2.ZERO, size), Color(_col.r, _col.g, _col.b, alpha), false, 6.0)


class _PreviewOverlay extends Control:
	var _telegraphs: Array = []
	var _preview: Dictionary = {}
	var _board_ref: BoardView = null
	var _pulse_t: float = 0.0

	func _process(delta: float) -> void:
		if not _telegraphs.is_empty() or bool(_preview.get("valid", false)):
			_pulse_t += delta * 5.0
			queue_redraw()

	func set_telegraphs(tlist: Array, board: BoardView) -> void:
		_telegraphs = tlist
		_board_ref = board
		queue_redraw()

	func set_preview(pdata: Dictionary, board: BoardView) -> void:
		_preview = pdata
		_board_ref = board
		queue_redraw()

	func clear_preview() -> void:
		_preview = {}
		queue_redraw()

	func _draw() -> void:
		if _board_ref == null:
			return
		var font: Font = get_theme_default_font()

		var pulse_alpha: float = 0.55 + 0.40 * sin(_pulse_t)
		for tg in _telegraphs:
			var cell: Vector2i = tg["cell"]
			var kind: String = str(tg["kind"])
			var rect: Rect2 = _board_ref.get_cell_rect(cell.y, cell.x).grow(-2.0)
			draw_rect(rect, Color(1.0, 0.30, 0.31, 0.16 * pulse_alpha), true)
			draw_rect(rect, Color(1.0, 0.30, 0.31, pulse_alpha), false, 2.5)
			var tag: String = "❄预警" if kind == "FREEZE" else ("💣预警" if kind == "BOMB" else "🪨预警")
			if font != null:
				draw_string(font, rect.position + Vector2(6, 15), tag, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 8, 11, Color("#FECACA"))

		if not bool(_preview.get("valid", false)):
			return

		var merges: Array = _preview.get("merges", [])
		for m in merges:
			var from_b: Vector2i = m["from_b"]
			var to_cell: Vector2i = m["cell"]
			var p_start: Vector2 = _board_ref.get_cell_rect(from_b.y, from_b.x).get_center()
			var p_end: Vector2 = _board_ref.get_cell_rect(to_cell.y, to_cell.x).get_center()
			var out_c: String = str(m.get("output_color", "red"))
			var col: Color = UiTheme.ATK_RED if out_c == "red" else UiTheme.SHD_CYAN
			if bool(m.get("has_aegis", false)):
				col = UiTheme.NOVA_GOLD

			draw_line(p_start, p_end, Color(col.r, col.g, col.b, 0.38), 10.0, true)
			draw_line(p_start, p_end, col, 3.4, true)
			var dir_vec: Vector2 = (p_end - p_start).normalized()
			if dir_vec.length() > 0.1:
				var tip: Vector2 = p_end
				var left_wing: Vector2 = tip - dir_vec * 11.0 + Vector2(-dir_vec.y, dir_vec.x) * 6.5
				var right_wing: Vector2 = tip - dir_vec * 11.0 + Vector2(dir_vec.y, -dir_vec.x) * 6.5
				draw_colored_polygon(PackedVector2Array([tip, left_wing, right_wing]), col)

			draw_circle(p_end, 14.0, Color(col.r, col.g, col.b, 0.30))
			if bool(m.get("bomb_defused", false)) and font != null:
				draw_string(font, p_end + Vector2(-20, 19), "拆弹", HORIZONTAL_ALIGNMENT_CENTER, 40, 12, Color("#FFE3A5"))
			if bool(m.get("is_pure_color", false)) and font != null:
				draw_string(font, p_end + Vector2(-24, -14), "★+20%", HORIZONTAL_ALIGNMENT_CENTER, 48, 11, UiTheme.NOVA_GOLD)

		var anns: Array = _preview.get("annihilations", [])
		for a in anns:
			var to_c: Vector2i = a["cell"]
			var ctr: Vector2 = _board_ref.get_cell_rect(to_c.y, to_c.x).get_center()
			draw_circle(ctr, 20.0, Color(0.66, 0.33, 0.97, 0.45))
			if font != null:
				draw_string(font, ctr + Vector2(-22, 4), "⚡湮灭", HORIZONTAL_ALIGNMENT_CENTER, 44, 12, Color("#F3E8FF"))
