class_name EnemyController
extends RefCounted
## Manages Enemy HP, 50% Boss Phase Lock, Intent Cycle, 1-Step Telegraph Targets, Filter Shields, & Enrage.

var enemy_id: String = ""
var display_name: String = ""
var tier: String = "normal"
var max_hp: int = 80
var current_hp: int = 80
var shield: int = 0
var poison: int = 0
var gold_reward: int = 40
var accent_color: Color = Color("#FF4D4F")
var description: String = ""

var is_boss: bool = false
var phase: int = 1
var phase_lock_ratio: float = 0.5
var phase_locked_triggered: bool = false

var intents: Array = []
var p2_intents: Array = []
var intent_index: int = 0
var countdown: int = 3
var current_intent: Dictionary = {}

# Boss / Enemy Special Mechanics
var filter_mode: String = "" # "" | "HIGH_CAP_36" | "LOW_IMMUNE_16"
var last_player_max_hit: int = 0
var locked_direction: String = ""
var locked_dir_turns: int = 0
var gravity_well_active: bool = false
var enrage_turn: int = 20
var enrage_stacks: int = 0

# 1-step telegraph targets: Array of { "cell": Vector2i, "kind": String }
var telegraph_targets: Array = []


func setup(enemy_data: Dictionary) -> void:
	enemy_id = str(enemy_data.get("id", "frost_sentry"))
	display_name = str(enemy_data.get("name", "未知敌人"))
	tier = str(enemy_data.get("tier", "normal"))
	is_boss = (tier == "boss")
	max_hp = int(enemy_data.get("hp", 80))
	current_hp = max_hp
	shield = 0
	poison = 0
	gold_reward = int(enemy_data.get("gold", 40))
	accent_color = Color(str(enemy_data.get("color", "#FF4D4F")))
	description = str(enemy_data.get("desc", ""))
	phase = 1
	phase_lock_ratio = float(enemy_data.get("phase_lock", 0.5))
	phase_locked_triggered = false
	intents = enemy_data.get("intents", [])
	p2_intents = enemy_data.get("p2_intents", [])
	intent_index = 0
	filter_mode = "HIGH_CAP_36" if enemy_id == "twin_mirror" else ""
	last_player_max_hit = 0
	locked_direction = ""
	locked_dir_turns = 0
	gravity_well_active = false
	enrage_turn = int(enemy_data.get("enrage_turn", 20))
	enrage_stacks = 0
	telegraph_targets.clear()
	_load_next_intent()


func _load_next_intent() -> void:
	var pool: Array = p2_intents if (phase == 2 and not p2_intents.is_empty()) else intents
	if pool.is_empty():
		current_intent = {"steps": 3, "atk": 12, "action": "NONE", "label": "攻击 12"}
	else:
		current_intent = pool[intent_index % pool.size()]
		intent_index += 1
	countdown = int(current_intent.get("steps", 3))
	telegraph_targets.clear()


func get_projected_attack() -> int:
	var base_atk: int = int(current_intent.get("atk", 0))
	if str(current_intent.get("action", "")) == "MIRROR_COPY":
		var mirror_bonus: int = mini(48, roundi(float(last_player_max_hit) * 0.4))
		base_atk += mirror_bonus
	var mult: float = 1.0 + 0.25 * float(enrage_stacks)
	return roundi(float(base_atk) * mult)


func get_intent_summary() -> String:
	var atk: int = get_projected_attack()
	var act: String = str(current_intent.get("action", "NONE"))
	match act:
		"FREEZE":
			return "寒冰冻结 + 攻 %d" % atk
		"BOMB_4":
			return "掷炸弹[4] + 攻 %d" % atk
		"BOMB_4_DOUBLE":
			return "双炸弹[4] + 攻 %d" % atk
		"TOGGLE_FILTER":
			return "切滤波盾 + 攻 %d" % atk
		"MIRROR_COPY":
			return "镜像反击 + 攻 %d" % atk
		"LOCK_DIR":
			return "封锁方向 + 攻 %d" % atk
		"DROP_STONE":
			return "坠落碎石 + 攻 %d" % atk
		"ROTATE_90":
			return "90°旋转矩阵 + 攻 %d" % atk
		_:
			return "重击 %d" % atk


func filter_hit(raw: int) -> int:
	if filter_mode == "HIGH_CAP_36":
		return mini(36, raw)
	if filter_mode == "LOW_IMMUNE_16" and raw < 16:
		return 0
	return raw


func apply_damage(raw_amount: int, is_true_damage: bool = false) -> Dictionary:
	if raw_amount <= 0 or current_hp <= 0:
		return {"actual_hp_dmg": 0, "blocked_by_filter": false, "phase_triggered": false}

	var dmg: int = raw_amount
	var blocked_by_filter: bool = false

	if not is_true_damage:
		dmg = filter_hit(raw_amount)
		blocked_by_filter = dmg != raw_amount
		if dmg == 0:
			return {"actual_hp_dmg": 0, "blocked_by_filter": true, "phase_triggered": false}

	if not is_true_damage and dmg > last_player_max_hit:
		last_player_max_hit = dmg

	if not is_true_damage and shield > 0:
		var absorbed: int = mini(shield, dmg)
		shield -= absorbed
		dmg -= absorbed

	var phase_triggered: bool = false
	var lock_hp: int = int(floor(float(max_hp) * phase_lock_ratio))
	if is_boss and phase == 1 and not phase_locked_triggered and (current_hp - dmg) <= lock_hp:
		dmg = maxi(0, current_hp - lock_hp)
		current_hp = lock_hp
		phase = 2
		phase_locked_triggered = true
		poison = 0
		filter_mode = ""
		intent_index = 0
		if enemy_id == "gravity_overlord":
			gravity_well_active = true
		_load_next_intent()
		phase_triggered = true
	else:
		current_hp = maxi(0, current_hp - dmg)

	return {
		"actual_hp_dmg": dmg,
		"blocked_by_filter": blocked_by_filter,
		"phase_triggered": phase_triggered,
	}


func get_gravity_well_cells(active_rows: int, active_cols: int) -> Array:
	if not gravity_well_active:
		return []
	var cells: Array = []
	var r0: int = int(floor(float(active_rows - 1) / 2.0))
	var c0: int = int(floor(float(active_cols - 1) / 2.0))
	for dr in range(2):
		for dc in range(2):
			var rr: int = clampi(r0 + dr, 0, active_rows - 1)
			var cc: int = clampi(c0 + dc, 0, active_cols - 1)
			var pt: Vector2i = Vector2i(cc, rr)
			if not cells.has(pt):
				cells.append(pt)
	return cells


func update_telegraph_if_needed(grid: Array, active_rows: int, active_cols: int) -> void:
	telegraph_targets.clear()
	if countdown != 1:
		return
	var act: String = str(current_intent.get("action", "NONE"))
	var target_count: int = 2 if (active_rows >= 5 and active_cols >= 5) else 1
	if act == "BOMB_4_DOUBLE":
		target_count = 2

	if act == "FREEZE":
		var candidates: Array = []
		for r in range(active_rows):
			for c in range(active_cols):
				var t: TileState = grid[r][c]
				if t != null and t.frozen_turns == 0 and not t.is_stone:
					candidates.append(Vector2i(c, r))
		candidates.shuffle()
		for i in range(mini(target_count, candidates.size())):
			telegraph_targets.append({"cell": candidates[i], "kind": "FREEZE"})
	elif act == "BOMB_4" or act == "BOMB_4_DOUBLE" or act == "DROP_STONE":
		var empties: Array = []
		for r in range(active_rows):
			for c in range(active_cols):
				if grid[r][c] == null:
					empties.append(Vector2i(c, r))
		empties.shuffle()
		var kind_label: String = "STONE" if act == "DROP_STONE" else "BOMB"
		for i in range(mini(target_count, empties.size())):
			telegraph_targets.append({"cell": empties[i], "kind": kind_label})


func tick_enrage(turn_count: int) -> void:
	if turn_count > enrage_turn and (turn_count - enrage_turn) % 5 == 0:
		enrage_stacks += 1


func tick_locked_direction() -> void:
	if locked_dir_turns > 0:
		locked_dir_turns -= 1
		if locked_dir_turns <= 0:
			locked_direction = ""


func advance_after_action() -> void:
	_load_next_intent()
