class_name CombatStateMachine
extends Node
## 7-Stage Turn State Machine with 80ms Input Buffering, 80ms Hitstop, Scroll Targeting, & Space Overload Guard.

signal state_updated()
signal impact_cue(label: String, boss_portrait: bool)
signal battle_won(reward_gold: int)
signal battle_lost()
signal targeting_changed(active_mode: String, prompt_text: String)
signal board_rotated_90()
signal supernova_triggered(color_type: String, cell: Vector2i, power: int)
signal enemy_attack_executed(damage: int, absorbed: int)

enum State {
	IDLE_INPUT,
	TARGET_SELECT,
	SLIDE_COMPUTE,
	OUTPUT_PIPELINE,
	SUPERNOVA_AND_CHECK,
	BOARD_TICK_AND_SPAWN,
	ENEMY_ACTION_RESOLVE,
	DEADLOCK_GUARD,
	BATTLE_END,
}

var current_state: State = State.IDLE_INPUT
var buffered_dir: String = ""
var _buffer_timer: float = 0.0
const INPUT_BUFFER_WINDOW: float = 0.08

var simulator: BoardSimulator = BoardSimulator.new()
var enemy: EnemyController = EnemyController.new()
var relics: RelicRuntime = RelicRuntime.new()

var grid: Array = []
var player_shield: int = 0
var turn_count: int = 0
var supernova_stacks: int = 0
var phase_unity_active: bool = false
var last_step_affinity: String = ""

# Targeting state for scrolls / active abilities
var target_mode: String = "" # "" | "hammer" | "swap_1" | "swap_2" | "crucible" | "solen_double" | "solen_invert"
var swap_first_cell: Vector2i = Vector2i(-1, -1)


func _process(delta: float) -> void:
	if _buffer_timer > 0.0:
		_buffer_timer -= delta
		if _buffer_timer <= 0.0:
			buffered_dir = ""


func start_battle(enemy_data: Dictionary) -> void:
	current_state = State.IDLE_INPUT
	buffered_dir = ""
	target_mode = ""
	swap_first_cell = Vector2i(-1, -1)
	player_shield = 0
	turn_count = 0
	supernova_stacks = 0
	phase_unity_active = false
	last_step_affinity = ""

	enemy.setup(enemy_data)
	grid = simulator.create_empty_grid()
	relics.bind_battle(self)

	# Place carry-over tiles from previous battle
	var placed: int = 0
	var empties: Array = simulator.get_empty_cells(grid, RunManager.active_rows, RunManager.active_cols)
	empties.shuffle()
	if enemy.enemy_id == "frost_sentry" and RunManager.carry_tiles.is_empty():
		empties = [Vector2i(0, 3), Vector2i(3, 0), Vector2i(2, 1), Vector2i(1, 1)]
	for ct in RunManager.carry_tiles:
		if empties.is_empty():
			break
		var cell: Vector2i = empties.pop_back()
		var t: TileState = simulator.make_tile(int(ct.get("val", 4)), str(ct.get("color_type", "red")))
		grid[cell.y][cell.x] = t
		placed += 1

	# Ensure at least 4 starting tiles (balanced red & blue)
	var needed: int = maxi(2, 4 - placed)
	for i in range(needed):
		if empties.is_empty():
			break
		var cell: Vector2i = empties.pop_back()
		var col_t: String = "red" if (i % 2 == 0) else "blue"
		var start_val: int = 4 if (RunManager.current_act >= 2 and i == 0) else 2
		grid[cell.y][cell.x] = simulator.make_tile(start_val, col_t)

	EventBus.dispatch_pipeline("on_battle_start", {"grid": grid})
	enemy.update_telegraph_if_needed(grid, RunManager.active_rows, RunManager.active_cols)
	EventBus.combat_state_changed.emit(current_state)
	state_updated.emit()


func cleanup_battle() -> void:
	relics.unbind_battle()


func preview_slide(dir: String) -> Dictionary:
	if current_state != State.IDLE_INPUT:
		return {"valid": false, "blocked": false}
	if enemy.locked_direction == dir:
		return {"valid": false, "blocked": true, "dir": dir}

	var sim: Dictionary = simulator.simulate_slide(grid, dir, {
		"active_rows": RunManager.active_rows,
		"active_cols": RunManager.active_cols,
		"supernova_threshold": RunManager.supernova_threshold,
		"has_spatial_warper": RunManager.has_relic("spatial_warper"),
		"terrain_grid": RunManager.terrain_grid,
		"dry_run": true,
	})
	if not bool(sim["moved"]):
		return {"valid": false, "blocked": false, "dir": dir}

	var ratios: Dictionary = simulator.get_color_ratios(sim["grid"], RunManager.active_rows, RunManager.active_cols)
	var out: Dictionary = DamagePipeline.compute_step_output(sim["merges"], {
		"supernova_stacks": supernova_stacks,
		"detachment_bonus": relics.detachment_stacks * 4,
		"phase_unity": phase_unity_active,
		"last_step_affinity": last_step_affinity,
		"obstacle_count": simulator.count_obstacles(sim["grid"], RunManager.active_rows, RunManager.active_cols),
		"red_ratio": float(ratios["red_ratio"]),
		"blue_ratio": float(ratios["blue_ratio"]),
		"long_axis": RunManager.get_long_axis(),
		"terrain_grid": RunManager.terrain_grid,
		"gravity_cells": enemy.get_gravity_well_cells(RunManager.active_rows, RunManager.active_cols),
		"dry_run": true,
	})
	var blast_damage := 0
	if enemy.enemy_id == "void_bomber" and sim["supernovas"].is_empty():
		for row in sim["grid"]:
			for tile in row:
				if tile != null and tile.is_bomb and tile.bomb_turns <= 1:
					blast_damage += 26
	return {
		"blast_damage": blast_damage,
		"valid": true,
		"blocked": false,
		"dir": dir,
		"merges": sim["merges"],
		"annihilations": sim["annihilations"],
		"damage": int(out["damage"]),
		"shield": int(out["shield"]),
		"pure_count": int(out["pure_count"]),
		"supernovas": sim["supernovas"],
	}


func request_slide(dir: String) -> void:
	if current_state == State.IDLE_INPUT:
		_execute_turn(dir)
	elif current_state != State.BATTLE_END and current_state != State.TARGET_SELECT:
		buffered_dir = dir
		_buffer_timer = INPUT_BUFFER_WINDOW


func trigger_hitstop(duration_sec: float = 0.08) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration_sec, true, false, true).timeout
	Engine.time_scale = 1.0


func _set_state(new_state: State) -> void:
	current_state = new_state
	EventBus.combat_state_changed.emit(new_state)


func _execute_turn(dir: String) -> void:
	if enemy.locked_direction == dir:
		EventBus.floating_text_requested.emit("该方向已被封锁!", Color("#FF4D4F"), "board")
		AudioSynth.play_hit()
		return

	_set_state(State.SLIDE_COMPUTE)
	var sim: Dictionary = simulator.simulate_slide(grid, dir, {
		"active_rows": RunManager.active_rows,
		"active_cols": RunManager.active_cols,
		"supernova_threshold": RunManager.supernova_threshold,
		"has_spatial_warper": RunManager.has_relic("spatial_warper"),
		"terrain_grid": RunManager.terrain_grid,
		"dry_run": false,
	})

	if not bool(sim["moved"]):
		_set_state(State.IDLE_INPUT)
		return

	grid = sim["grid"]
	turn_count += 1
	EventBus.action_events_emitted.emit(sim["events"])

	# Ice cracks from bumping or adjacent merges
	_process_ice_cracks(sim["ice_cracks"], sim["merges"])
	# Anvil cross shockwaves
	for shock_cell in sim["anvil_shocks"]:
		_process_anvil_shockwave(shock_cell)

	# --- Stage 3: OUTPUT_PIPELINE ---
	_set_state(State.OUTPUT_PIPELINE)
	var merges: Array = sim["merges"]
	var ratios: Dictionary = simulator.get_color_ratios(grid, RunManager.active_rows, RunManager.active_cols)
	var out: Dictionary = DamagePipeline.compute_step_output(merges, {
		"supernova_stacks": supernova_stacks,
		"detachment_bonus": relics.detachment_stacks * 4,
		"phase_unity": phase_unity_active,
		"last_step_affinity": last_step_affinity,
		"obstacle_count": simulator.count_obstacles(grid, RunManager.active_rows, RunManager.active_cols),
		"red_ratio": float(ratios["red_ratio"]),
		"blue_ratio": float(ratios["blue_ratio"]),
		"long_axis": RunManager.get_long_axis(),
		"terrain_grid": RunManager.terrain_grid,
		"gravity_cells": enemy.get_gravity_well_cells(RunManager.active_rows, RunManager.active_cols),
		"dry_run": false,
	})
	phase_unity_active = false

	var played_defuse := false
	for m_i in range(merges.size()):
		if bool(merges[m_i].get("bomb_defused", false)):
			impact_cue.emit("拆弹反击", false)
			deal_true_damage_to_enemy(32, "拆弹反伤")
			if not played_defuse:
				AudioSynth.play_defuse()
				played_defuse = true
		else:
			AudioSynth.play_merge(m_i, bool(merges[m_i].get("is_pure_color", false)))
		if bool(merges[m_i].get("has_flask", false)):
			var poison_add: int = maxi(4, int(floor(float(int(merges[m_i]["val"])) * 0.5)))
			enemy.poison += poison_add
			EventBus.floating_text_requested.emit("剧毒 +%d" % poison_add, Color("#4ADE80"), "enemy")

	# Annihilations (Antimatter 4x true damage)
	for ann in sim["annihilations"]:
		var true_dmg: int = int(ann["abs_val"]) * 4
		deal_true_damage_to_enemy(true_dmg, "物质湮灭")
		AudioSynth.play_annihilate()
		EventBus.screen_shake_requested.emit(6.0, 0.12)
		_notify_tile_destroyed(int(ann["abs_val"]), ann["cell"], "void", 2)

	# Apply merge shield & damage
	var shd_gain: int = int(out["shield"])
	if shd_gain > 0:
		gain_player_shield(shd_gain)

	var dmg_gain: int = int(out["damage"])
	if dmg_gain > 0:
		_deal_standard_damage_to_enemy(dmg_gain)

	# Trigger post-slide hooks (Vera Holo, Overload Scavenger, Prism Assimilate)
	var empty_now: int = simulator.get_empty_cells(grid, RunManager.active_rows, RunManager.active_cols).size()
	EventBus.dispatch_pipeline("on_post_slide", {
		"merges": merges,
		"merge_count": merges.size(),
		"has_red": bool(out["has_red"]),
		"has_blue": bool(out["has_blue"]),
		"last_step_affinity": last_step_affinity,
		"empty_count": empty_now,
		"dry_run": false,
	})

	# Update last step affinity
	if bool(out["has_red"]) and not bool(out["has_blue"]):
		last_step_affinity = "red"
	elif bool(out["has_blue"]) and not bool(out["has_red"]):
		last_step_affinity = "blue"
	elif bool(out["has_red"]) and bool(out["has_blue"]):
		last_step_affinity = "dual"

	# --- Stage 4: SUPERNOVA_AND_CHECK ---
	_set_state(State.SUPERNOVA_AND_CHECK)
	var novas: Array = sim["supernovas"]
	for nv in novas:
		var nv_cell: Vector2i = nv["cell"]
		var nv_color: String = str(nv["color_type"])
		var nv_val: int = int(nv["val"])
		var power: int = roundi(float(nv_val) * RunManager.supernova_mult)
		supernova_stacks += 1
		trigger_hitstop(0.08)
		supernova_triggered.emit(nv_color, nv_cell, power)
		impact_cue.emit("壁垒超新星" if nv_color == "blue" else "红莲超新星", false)

		# Clear all ice / stones / bombs on board
		_clear_all_obstacles()

		# Collapse into Crit 16 of impactor color
		var collapsed: TileState = simulator.make_tile(16, nv_color)
		collapsed.is_crit = true
		grid[nv_cell.y][nv_cell.x] = collapsed

		if nv_color == "blue":
			gain_player_shield(power)
			EventBus.floating_text_requested.emit("壁垒超新星 +%d盾!" % power, Color("#00E5FF"), "player")
		else:
			_deal_standard_damage_to_enemy(power)
			EventBus.floating_text_requested.emit("红莲超新星 %d!" % power, Color("#FACC15"), "enemy")

	if _check_victory():
		return

	# Check extra turn hook (Quantum Entanglement)
	var extra_ctx: Dictionary = {"merge_count": merges.size(), "grant_extra_turn": false}
	EventBus.dispatch_pipeline("on_turn_end_check_extra", extra_ctx)
	var is_extra_turn: bool = bool(extra_ctx["grant_extra_turn"])

	# --- Stage 5: BOARD_TICK_AND_SPAWN ---
	_set_state(State.BOARD_TICK_AND_SPAWN)
	_tick_board_timers_and_terrains()
	if _check_victory():
		return
	if RunManager.current_hp <= 0:
		_trigger_defeat()
		return

	simulator.spawn_tiles_adaptive(
		grid,
		RunManager.active_rows,
		RunManager.active_cols,
		RunManager.red_spawn_ratio,
		RunManager.high_spawn_bonus,
		RunManager.character_id,
		RunManager.current_act,
		RunManager.has_relic("twin_dice")
	)

	# --- Stage 6: ENEMY_ACTION_RESOLVE ---
	_set_state(State.ENEMY_ACTION_RESOLVE)
	if not is_extra_turn:
		enemy.tick_locked_direction()
		enemy.tick_enrage(turn_count)
		enemy.countdown -= 1
		if enemy.countdown <= 0:
			_resolve_enemy_turn()
			if _check_victory():
				return
			if RunManager.current_hp <= 0:
				_trigger_defeat()
				return
		enemy.update_telegraph_if_needed(grid, RunManager.active_rows, RunManager.active_cols)

	# --- Stage 7: DEADLOCK_GUARD ---
	_set_state(State.DEADLOCK_GUARD)
	_run_deadlock_guard()
	if RunManager.current_hp <= 0:
		_trigger_defeat()
		return

	state_updated.emit()
	_set_state(State.IDLE_INPUT)

	if buffered_dir != "":
		var next_dir: String = buffered_dir
		buffered_dir = ""
		_execute_turn(next_dir)


func _deal_standard_damage_to_enemy(amount: int) -> void:
	var res: Dictionary = enemy.apply_damage(amount, false)
	var actual: int = int(res["actual_hp_dmg"])
	if bool(res["blocked_by_filter"]):
		EventBus.floating_text_requested.emit("滤波限制 -> %d" % actual, Color("#A855F7"), "enemy")
	elif actual > 0:
		EventBus.floating_text_requested.emit("-%d" % actual, Color("#FF4D4F"), "enemy")
	if bool(res["phase_triggered"]):
		impact_cue.emit("裂镜觉醒" if enemy.enemy_id == "twin_mirror" else "引力觉醒", true)
		EventBus.floating_text_requested.emit("裂镜 · 滤波解除，复制反击蓄力" if enemy.enemy_id == "twin_mirror" else "重力核心开启 · 留意矩阵旋转", Color("#FACC15"), "enemy")
		EventBus.screen_shake_requested.emit(4.0, 0.12)


func deal_true_damage_to_enemy(amount: int, reason: String = "") -> void:
	if amount <= 0:
		return
	var res: Dictionary = enemy.apply_damage(amount, true)
	var actual: int = int(res["actual_hp_dmg"])
	var tag: String = "%s -%d" % [reason, actual] if reason != "" else "-%d 真伤" % actual
	EventBus.floating_text_requested.emit(tag, Color("#A855F7"), "enemy")
	if bool(res["phase_triggered"]):
		impact_cue.emit("裂镜觉醒" if enemy.enemy_id == "twin_mirror" else "引力觉醒", true)
		EventBus.floating_text_requested.emit("裂镜 · 滤波解除，复制反击蓄力" if enemy.enemy_id == "twin_mirror" else "重力核心开启 · 留意矩阵旋转", Color("#FACC15"), "enemy")


func gain_player_shield(amount: int) -> void:
	if amount <= 0:
		return
	player_shield += amount
	EventBus.floating_text_requested.emit("+%d 护盾" % amount, Color("#00E5FF"), "player")


func delay_enemy(steps: int, reason: String = "") -> void:
	enemy.countdown += steps
	enemy.telegraph_targets.clear()
	EventBus.dispatch_pipeline("on_enemy_delay", {"delta_steps": steps})
	if reason != "":
		EventBus.floating_text_requested.emit(reason, Color("#00E5FF"), "enemy")


func _resolve_enemy_turn() -> void:
	# 1. Poison ticks before enemy attacks
	if enemy.poison > 0:
		deal_true_damage_to_enemy(enemy.poison, "剧毒")
		enemy.poison = maxi(0, enemy.poison - 2)
		if enemy.current_hp <= 0:
			return

	# 2. Enemy attack vs player shield
	var atk: int = enemy.get_projected_attack()
	if atk > 0:
		var blocked: int = mini(player_shield, atk)
		player_shield -= blocked
		var hp_loss: int = atk - blocked
		enemy_attack_executed.emit(atk, blocked)
		if hp_loss > 0:
			RunManager.take_direct_damage(hp_loss)

	# 3. Post-attack leftover shield hooks (Barton carry shield / Equivalent Scale reflect)
	var after_ctx: Dictionary = {
		"leftover_shield": player_shield,
		"shield_to_keep": 0,
	}
	EventBus.dispatch_pipeline("on_enemy_attack_after", after_ctx)
	player_shield = int(after_ctx["shield_to_keep"])

	# 4. Enemy disruption skill
	var action: String = str(enemy.current_intent.get("action", "NONE"))
	_apply_enemy_disruption(action)

	enemy.advance_after_action()


func _apply_enemy_disruption(action: String) -> void:
	match action:
		"FREEZE":
			for tg in enemy.telegraph_targets:
				var c: Vector2i = tg["cell"]
				var t: TileState = grid[c.y][c.x]
				if t != null:
					t.frozen_turns = 2
					t.ice_hp = 2
			EventBus.floating_text_requested.emit("冰霜冻结!", Color("#7AA2F7"), "board")

		"BOMB_4", "BOMB_4_DOUBLE":
			for tg in enemy.telegraph_targets:
				var c: Vector2i = tg["cell"]
				if grid[c.y][c.x] == null:
					var b: TileState = simulator.make_tile(4, "void")
					b.is_bomb = true
					b.bomb_turns = 4
					grid[c.y][c.x] = b
			EventBus.floating_text_requested.emit("投掷腐化炸弹!", Color("#A855F7"), "board")

		"TOGGLE_FILTER":
			enemy.filter_mode = "LOW_IMMUNE_16" if enemy.filter_mode == "HIGH_CAP_36" else "HIGH_CAP_36"
			var fname: String = "高频滤波(限伤36)" if enemy.filter_mode == "HIGH_CAP_36" else "低频滤波(免<16)"
			EventBus.floating_text_requested.emit(fname, Color("#C084FC"), "enemy")

		"LOCK_DIR":
			var dirs: Array = ["left", "right", "up", "down"]
			enemy.locked_direction = str(dirs[randi() % dirs.size()])
			enemy.locked_dir_turns = 2
			EventBus.floating_text_requested.emit("方向封锁!", Color("#FF4D4F"), "board")

		"DROP_STONE":
			for tg in enemy.telegraph_targets:
				var c: Vector2i = tg["cell"]
				if grid[c.y][c.x] == null:
					var st: TileState = simulator.make_tile(0, "void")
					st.is_stone = true
					grid[c.y][c.x] = st
			EventBus.floating_text_requested.emit("陨石坠落!", Color("#94A3B8"), "board")

		"ROTATE_90":
			var rot: Dictionary = simulator.rotate_90_cw(grid, RunManager.terrain_grid, RunManager.active_rows, RunManager.active_cols)
			grid = rot["grid"]
			RunManager.terrain_grid = rot["terrain_grid"]
			RunManager.active_rows = int(rot["active_rows"])
			RunManager.active_cols = int(rot["active_cols"])
			EventBus.floating_text_requested.emit("90° 维度翻转!", Color("#FACC15"), "board")
			EventBus.screen_shake_requested.emit(8.0, 0.25)
			board_rotated_90.emit()


func _process_ice_cracks(bump_cells: Array, merges: Array) -> void:
	var cracked: Array = []
	for bc in bump_cells:
		cracked.append(bc)
	# Adjacent merges also crack ice & stones
	var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for m in merges:
		var mc: Vector2i = m["cell"]
		for d in dirs:
			var nb: Vector2i = mc + d
			if RunManager.is_cell_active(nb.y, nb.x):
				var nt: TileState = grid[nb.y][nb.x]
				if nt != null and nt.frozen_turns > 0:
					cracked.append(nb)
				elif nt != null and nt.is_stone:
					grid[nb.y][nb.x] = null
					_notify_tile_destroyed(0, nb, "void", 1)

	for cell in cracked:
		var t: TileState = grid[cell.y][cell.x]
		if t != null and t.frozen_turns > 0:
			t.ice_hp -= 1
			if t.ice_hp <= 0:
				t.frozen_turns = 0
				t.ice_hp = 0
				EventBus.floating_text_requested.emit("破冰!", Color("#7AA2F7"), "board")


func _process_anvil_shockwave(center: Vector2i) -> void:
	var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var hits: int = 0
	for d in dirs:
		var nb: Vector2i = center + d
		if not RunManager.is_cell_active(nb.y, nb.x):
			hits += 1
			continue
		var nt: TileState = grid[nb.y][nb.x]
		if nt != null and (nt.is_stone or nt.frozen_turns > 0):
			if nt.is_stone:
				grid[nb.y][nb.x] = null
			else:
				nt.frozen_turns = 0
				nt.ice_hp = 0
			hits += 1
	if hits > 0 and RunManager.has_relic("masterwork_anvil"):
		gain_player_shield(hits * 10)


func _tick_board_timers_and_terrains() -> void:
	var grav_cells: Array = enemy.get_gravity_well_cells(RunManager.active_rows, RunManager.active_cols)
	for r in range(RunManager.active_rows):
		for c in range(RunManager.active_cols):
			var t: TileState = grid[r][c]
			if t == null:
				continue
			var cell: Vector2i = Vector2i(c, r)

			# Permanent terrains
			var terr: String = str(RunManager.terrain_grid[r][c])
			if terr == "shield" and t.is_positive_regular():
				gain_player_shield(4)
			elif terr == "recycle" and t.val == 2 and not t.is_bomb and (turn_count % 3 == 0):
				grid[r][c] = null
				_notify_tile_destroyed(2, cell, t.color_type, 1)
				continue

			# Frozen countdown
			if t.frozen_turns > 0:
				t.frozen_turns -= 1
				if t.frozen_turns <= 0:
					t.ice_hp = 0

			# Holo tile expiration
			if t.is_holo:
				t.holo_turns -= 1
				if t.holo_turns <= 0:
					grid[r][c] = null
					continue

			# Solen unstable flask explosion
			if t.is_flask:
				t.flask_turns -= 1
				if t.flask_turns <= 0:
					var blast: int = roundi(float(t.val) * 2.5)
					deal_true_damage_to_enemy(blast, "药瓶自爆")
					grid[r][c] = null
					_notify_tile_destroyed(t.val, cell, t.color_type, 1)
					continue

			# Void bomber bomb detonation
			if t.is_bomb:
				t.bomb_turns -= 1
				if t.bomb_turns <= 0:
					RunManager.take_direct_damage(26)
					EventBus.floating_text_requested.emit("炸弹引爆 -26HP!", Color("#FF4D4F"), "player")
					EventBus.screen_shake_requested.emit(8.0, 0.2)
					AudioSynth.play_hit()
					var st: TileState = simulator.make_tile(0, "void")
					st.is_stone = true
					grid[r][c] = st
					continue

			# Gravity well crush (>3 turns stay)
			if grav_cells.has(cell):
				t.gravity_turns += 1
				if t.gravity_turns > 3 and t.is_positive_regular():
					EventBus.floating_text_requested.emit("引力压碎!", Color("#A855F7"), "board")
					grid[r][c] = null
					_notify_tile_destroyed(t.val, cell, t.color_type, 1)
			else:
				t.gravity_turns = 0


func _clear_all_obstacles() -> void:
	for r in range(RunManager.active_rows):
		for c in range(RunManager.active_cols):
			var t: TileState = grid[r][c]
			if t == null:
				continue
			if t.is_stone or t.is_bomb:
				grid[r][c] = null
				_notify_tile_destroyed(t.val, Vector2i(c, r), "void", 1)
			elif t.frozen_turns > 0:
				t.frozen_turns = 0
				t.ice_hp = 0


func _run_deadlock_guard() -> void:
	if simulator.has_any_valid_move(grid, RunManager.active_rows, RunManager.active_cols, RunManager.has_relic("spatial_warper")):
		return
	# First clear temporary holo tiles
	for r in range(RunManager.active_rows):
		for c in range(RunManager.active_cols):
			var t: TileState = grid[r][c]
			if t != null and t.is_holo:
				grid[r][c] = null
	if simulator.has_any_valid_move(grid, RunManager.active_rows, RunManager.active_cols, RunManager.has_relic("spatial_warper")):
		return

	# Space Overload protection: lose 25% max HP, wipe stones & tiles <= 8
	var hp_cost: int = maxi(1, roundi(float(RunManager.max_hp) * 0.25))
	RunManager.take_direct_damage(hp_cost)
	EventBus.floating_text_requested.emit("空间过载! -%d HP 清盘" % hp_cost, Color("#FF4D4F"), "board")
	EventBus.screen_shake_requested.emit(9.0, 0.24)
	AudioSynth.play_hit()
	for r in range(RunManager.active_rows):
		for c in range(RunManager.active_cols):
			var t: TileState = grid[r][c]
			if t != null and (t.is_stone or t.val <= 8):
				grid[r][c] = null


func _notify_tile_destroyed(val: int, cell: Vector2i, color_type: String, count: int = 1) -> void:
	EventBus.dispatch_pipeline("on_tile_destroyed", {
		"val": val,
		"cell": cell,
		"color_type": color_type,
		"count": count,
	})


func _check_victory() -> bool:
	if enemy.current_hp <= 0:
		_set_state(State.BATTLE_END)
		RunManager.save_carry_tiles_from_board(grid)
		var bonus: int = 12 if turn_count <= 12 else 0
		var total_gold: int = enemy.gold_reward + bonus
		RunManager.add_gold(total_gold)
		state_updated.emit()
		battle_won.emit(total_gold)
		return true
	return false


func _trigger_defeat() -> void:
	_set_state(State.BATTLE_END)
	state_updated.emit()
	battle_lost.emit()


# --- Relic & Character Helper Callbacks ---

func spawn_holo_tile(val: int, turns: int) -> void:
	var empties: Array = simulator.get_empty_cells(grid, RunManager.active_rows, RunManager.active_cols)
	if empties.is_empty():
		return
	var cell: Vector2i = empties[randi() % empties.size()]
	var h: TileState = simulator.make_tile(val, "neutral")
	h.is_holo = true
	h.holo_turns = turns
	grid[cell.y][cell.x] = h


func spawn_anvil_tile(val: int) -> void:
	var empties: Array = simulator.get_empty_cells(grid, RunManager.active_rows, RunManager.active_cols)
	if empties.is_empty():
		return
	var cell: Vector2i = empties[randi() % empties.size()]
	var a: TileState = simulator.make_tile(val, "red")
	a.is_anvil = true
	grid[cell.y][cell.x] = a


func spawn_phoenix_tile(cell: Vector2i, val: int, color_type: String) -> void:
	if RunManager.is_cell_active(cell.y, cell.x) and grid[cell.y][cell.x] == null:
		var p: TileState = simulator.make_tile(val, color_type if (color_type == "red" or color_type == "blue") else "red")
		p.is_crit = true
		grid[cell.y][cell.x] = p


func destroy_random_value_tile(target_val: int) -> void:
	var candidates: Array = []
	for r in range(RunManager.active_rows):
		for c in range(RunManager.active_cols):
			var t: TileState = grid[r][c]
			if t != null and t.val == target_val and not t.is_bomb:
				candidates.append(Vector2i(c, r))
	if candidates.is_empty():
		return
	var cell: Vector2i = candidates[randi() % candidates.size()]
	var old_t: TileState = grid[cell.y][cell.x]
	grid[cell.y][cell.x] = null
	_notify_tile_destroyed(old_t.val, cell, old_t.color_type, 1)


func assimilate_adjacent_tile(center: Vector2i, new_color: String) -> void:
	var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	dirs.shuffle()
	for d in dirs:
		var nb: Vector2i = center + d
		if RunManager.is_cell_active(nb.y, nb.x):
			var nt: TileState = grid[nb.y][nb.x]
			if nt != null and nt.is_positive_regular() and nt.color_type != new_color and nt.val <= 16:
				nt.color_type = new_color
				return


# --- Tactical Scrolls & Active Abilities (Zero Step Cost) ---

func activate_scroll(scroll_id: String) -> void:
	if current_state != State.IDLE_INPUT:
		return
	if int(RunManager.scrolls.get(scroll_id, 0)) <= 0:
		return

	match scroll_id:
		"hourglass":
			RunManager.scrolls["hourglass"] = int(RunManager.scrolls["hourglass"]) - 1
			delay_enemy(2, "时停沙漏 +2步!")
			AudioSynth.play_ui_click()
			EventBus.run_state_changed.emit()
			state_updated.emit()
		"phase_unity":
			RunManager.scrolls["phase_unity"] = int(RunManager.scrolls["phase_unity"]) - 1
			phase_unity_active = true
			EventBus.floating_text_requested.emit("相位合一: 下步双效 100%!", Color("#FACC15"), "player")
			AudioSynth.play_ui_click()
			EventBus.run_state_changed.emit()
			state_updated.emit()
		"hammer":
			enter_target_mode("hammer", "【碎石重锤】点击任意方块或障碍物直接销毁/破冰")
		"swap":
			enter_target_mode("swap_1", "【量子换位】点击第 1 个要交换的格子")


func activate_alchemy_crucible() -> void:
	if current_state != State.IDLE_INPUT or not RunManager.has_relic("alchemy_crucible"):
		return
	enter_target_mode("crucible", "【炼金坩埚】点击任意 ≥64 方块立刻引爆（3×伤害+十字清障）")


func activate_solen_flask(mode: String) -> void:
	if current_state != State.IDLE_INPUT or RunManager.character_id != "solen":
		return
	if relics.solen_flask_charge < 5:
		return
	if mode == "double":
		enter_target_mode("solen_double", "【等价烧瓶】点击任意正数方块使其翻倍")
	else:
		enter_target_mode("solen_invert", "【等价烧瓶】点击任意正数方块翻转为反物质负块")


func enter_target_mode(mode: String, prompt: String) -> void:
	target_mode = mode
	swap_first_cell = Vector2i(-1, -1)
	_set_state(State.TARGET_SELECT)
	targeting_changed.emit(mode, prompt)


func cancel_target_mode() -> void:
	if current_state == State.TARGET_SELECT:
		target_mode = ""
		swap_first_cell = Vector2i(-1, -1)
		_set_state(State.IDLE_INPUT)
		targeting_changed.emit("", "")


func handle_cell_clicked(cell: Vector2i) -> void:
	if current_state != State.TARGET_SELECT:
		return
	if not RunManager.is_cell_active(cell.y, cell.x):
		return
	var t: TileState = grid[cell.y][cell.x]

	match target_mode:
		"hammer":
			if t == null:
				return
			RunManager.scrolls["hammer"] = int(RunManager.scrolls["hammer"]) - 1
			if t.frozen_turns > 0:
				t.frozen_turns = 0
				t.ice_hp = 0
				EventBus.floating_text_requested.emit("重锤破冰!", Color("#7AA2F7"), "board")
			else:
				var old_v: int = t.val
				var old_c: String = t.color_type
				grid[cell.y][cell.x] = null
				_notify_tile_destroyed(old_v, cell, old_c, 1)
				EventBus.floating_text_requested.emit("重锤粉碎!", Color("#FACC15"), "board")
			AudioSynth.play_hit()
			EventBus.run_state_changed.emit()
			cancel_target_mode()
			state_updated.emit()

		"swap_1":
			swap_first_cell = cell
			target_mode = "swap_2"
			targeting_changed.emit("swap_2", "【量子换位】点击第 2 个格子完成互换")

		"swap_2":
			if cell == swap_first_cell:
				return
			RunManager.scrolls["swap"] = int(RunManager.scrolls["swap"]) - 1
			var tmp: TileState = grid[swap_first_cell.y][swap_first_cell.x]
			grid[swap_first_cell.y][swap_first_cell.x] = grid[cell.y][cell.x]
			grid[cell.y][cell.x] = tmp
			AudioSynth.play_ui_click()
			EventBus.run_state_changed.emit()
			cancel_target_mode()
			state_updated.emit()

		"crucible":
			if t == null or t.val < 64:
				EventBus.floating_text_requested.emit("需选择 ≥64 方块!", Color("#FF4D4F"), "board")
				return
			var blast: int = t.val * 3
			var old_v: int = t.val
			var old_c: String = t.color_type
			grid[cell.y][cell.x] = null
			_deal_standard_damage_to_enemy(blast)
			_process_anvil_shockwave(cell)
			_notify_tile_destroyed(old_v, cell, old_c, 1)
			AudioSynth.play_supernova()
			EventBus.screen_shake_requested.emit(8.0, 0.2)
			cancel_target_mode()
			if not _check_victory():
				state_updated.emit()

		"solen_double":
			if t == null or not t.is_positive_regular():
				return
			t.val *= 2
			relics.solen_flask_charge = 0
			EventBus.floating_text_requested.emit("烧瓶倍增 -> %d!" % t.val, Color("#A855F7"), "board")
			AudioSynth.play_annihilate()
			cancel_target_mode()
			state_updated.emit()

		"solen_invert":
			if t == null or not t.is_positive_regular():
				return
			t.val = -t.val
			t.color_type = "void"
			relics.solen_flask_charge = 0
			EventBus.floating_text_requested.emit("反物质化 %d!" % t.val, Color("#A855F7"), "board")
			AudioSynth.play_annihilate()
			cancel_target_mode()
			state_updated.emit()
