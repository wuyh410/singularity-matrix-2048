extends Node
## Persistent Run State across the 6-Node Vertical Slice (v2.1)
## Manages 5x5 implicit mother-grid expansion, red/blue spawn deck, carry-over tiles, relics, scrolls, and terrains.

const MAX_GRID_SIZE: int = 5

var character_id: String = "barton"
var current_act: int = 1
var node_index: int = 0
var gold: int = 45
var max_hp: int = 95
var current_hp: int = 95

# 5x5 implicit mother-grid active rectangle (starts 4x4, expands to 4x5/5x4 -> 5x5)
var active_rows: int = 4
var active_cols: int = 4
var expansion_count: int = 0

# Supernova rules (auto-scales to 512 / 1.8x on full 5x5 unless overridden by event)
var supernova_threshold: int = 256
var supernova_mult: float = 1.5
var supernova_event_override: bool = false

# Spawn pool tuning (v2.1 deck-building)
var red_spawn_ratio: float = 0.50
var high_spawn_bonus: float = 0.0

# Shop escalating costs
var ratio_tune_count: int = 0
var terrain_buy_count: int = 0
var spawn_calibrate_count: int = 0
var repair_count: int = 0

# Carry-over tiles: Array of { "val": int, "color_type": String }
var carry_tiles: Array = []
var owned_relic_ids: Array = []

var scrolls: Dictionary = {
	"hammer": 1,
	"swap": 1,
	"hourglass": 1,
	"phase_unity": 0,
}

# 5x5 permanent terrain matrix: "" | "amp" | "recycle" | "shield"
var terrain_grid: Array = []


func _ready() -> void:
	reset_terrain()


func start_new_run(selected_char_id: String) -> void:
	character_id = selected_char_id
	var cdata: Dictionary = DataLoader.get_character(selected_char_id)
	max_hp = int(cdata.get("hp", 95))
	current_hp = max_hp
	current_act = 1
	node_index = 0
	gold = 45
	active_rows = 4
	active_cols = 4
	expansion_count = 0
	supernova_threshold = 256
	supernova_mult = 1.5
	supernova_event_override = false
	red_spawn_ratio = 0.50
	high_spawn_bonus = 0.0
	ratio_tune_count = 0
	terrain_buy_count = 0
	spawn_calibrate_count = 0
	repair_count = 0
	carry_tiles.clear()
	owned_relic_ids.clear()
	scrolls = {
		"hammer": 1,
		"swap": 1,
		"hourglass": 1,
		"phase_unity": 1,
	}
	reset_terrain()
	EventBus.run_state_changed.emit()


func reset_terrain() -> void:
	terrain_grid.clear()
	for r in range(MAX_GRID_SIZE):
		var row: Array = []
		for c in range(MAX_GRID_SIZE):
			row.append("")
		terrain_grid.append(row)


func is_cell_active(r: int, c: int) -> bool:
	return r >= 0 and r < active_rows and c >= 0 and c < active_cols


func get_long_axis() -> int:
	return maxi(active_rows, active_cols)


func is_full_5x5() -> bool:
	return active_rows >= 5 and active_cols >= 5


func get_expansion_cost() -> int:
	return 90 if expansion_count == 0 else 110


func can_expand_cols() -> bool:
	return active_cols < 5


func can_expand_rows() -> bool:
	return active_rows < 5


func expand_cols() -> bool:
	if active_cols >= 5:
		return false
	active_cols = 5
	expansion_count += 1
	_sync_supernova_for_grid_size()
	EventBus.run_state_changed.emit()
	return true


func expand_rows() -> bool:
	if active_rows >= 5:
		return false
	active_rows = 5
	expansion_count += 1
	_sync_supernova_for_grid_size()
	EventBus.run_state_changed.emit()
	return true


func _sync_supernova_for_grid_size() -> void:
	if supernova_event_override:
		return
	if is_full_5x5():
		supernova_threshold = 512
		supernova_mult = 1.8
	else:
		supernova_threshold = 256
		supernova_mult = 1.5


func apply_singularity_clock_choice(mode: String) -> void:
	supernova_event_override = true
	if mode == "compress_128":
		supernova_threshold = 128
		supernova_mult = 0.85
	elif mode == "expand_512":
		supernova_threshold = 512
		supernova_mult = 2.0
		heal(max_hp)
	EventBus.run_state_changed.emit()


func tune_red_ratio(delta: float) -> void:
	red_spawn_ratio = clampf(red_spawn_ratio + delta, 0.20, 0.80)
	ratio_tune_count += 1
	EventBus.run_state_changed.emit()


func set_terrain_at(r: int, c: int, terrain_type: String) -> void:
	if r >= 0 and r < MAX_GRID_SIZE and c >= 0 and c < MAX_GRID_SIZE:
		terrain_grid[r][c] = terrain_type
		EventBus.run_state_changed.emit()


func add_relic(relic_id: String) -> void:
	if relic_id != "" and not owned_relic_ids.has(relic_id):
		owned_relic_ids.append(relic_id)
		EventBus.run_state_changed.emit()


func has_relic(relic_id: String) -> bool:
	return owned_relic_ids.has(relic_id)


func add_gold(amount: int) -> void:
	gold = maxi(0, gold + amount)
	EventBus.run_state_changed.emit()


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	EventBus.run_state_changed.emit()
	return true


func heal(amount: int) -> int:
	var before: int = current_hp
	current_hp = mini(max_hp, current_hp + amount)
	EventBus.run_state_changed.emit()
	return current_hp - before


func take_direct_damage(amount: int) -> void:
	current_hp = maxi(0, current_hp - amount)
	EventBus.run_state_changed.emit()


func add_scroll(scroll_id: String, count: int = 1) -> void:
	scrolls[scroll_id] = int(scrolls.get(scroll_id, 0)) + count
	EventBus.run_state_changed.emit()


func get_act_carry_cap() -> int:
	match current_act:
		1:
			return 32
		2:
			return 64
		_:
			return 128


func save_carry_tiles_from_board(grid: Array) -> void:
	var positives: Array = []
	for r in range(active_rows):
		for c in range(active_cols):
			var t: TileState = grid[r][c]
			if t != null and t.val > 0 and not t.is_bomb and not t.is_holo and not t.is_stone and not t.is_anvil:
				positives.append({
					"val": t.val,
					"color_type": t.color_type if (t.color_type == "red" or t.color_type == "blue") else "red",
				})
	positives.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["val"]) > int(b["val"])
	)
	var cap: int = get_act_carry_cap()
	carry_tiles.clear()
	for i in range(mini(2, positives.size())):
		var raw_val: int = int(positives[i]["val"])
		var decayed: int = clampi(int(floor(float(raw_val) / 2.0)), 4, cap)
		carry_tiles.append({
			"val": decayed,
			"color_type": str(positives[i]["color_type"]),
		})


func get_current_node() -> Dictionary:
	return DataLoader.get_node_info(node_index)


func advance_node() -> bool:
	node_index += 1
	var node: Dictionary = get_current_node()
	if node.is_empty():
		return false
	current_act = int(node.get("act", current_act))
	EventBus.run_state_changed.emit()
	return true
