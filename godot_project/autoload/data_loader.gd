extends Node
## Loads and caches JSON game data (characters, relics, enemies, vertical-slice nodes)

var characters: Array = []
var common_relics: Array = []
var class_relics: Dictionary = {}
var enemies_by_id: Dictionary = {}
var vertical_slice_nodes: Array = []
var _loaded: bool = false


func _ready() -> void:
	ensure_loaded()


func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var char_data: Dictionary = _load_json("res://data/characters.json")
	characters = char_data.get("characters", [])

	var relic_data: Dictionary = _load_json("res://data/relics.json")
	common_relics = relic_data.get("common_relics", [])
	class_relics = relic_data.get("class_relics", {})

	var enemy_data: Dictionary = _load_json("res://data/enemies.json")
	enemies_by_id.clear()
	for act_block in enemy_data.get("acts", []):
		for e in act_block.get("enemies", []):
			var eid: String = str(e.get("id", ""))
			if eid != "":
				enemies_by_id[eid] = e
	vertical_slice_nodes = enemy_data.get("vertical_slice_nodes", [])


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataLoader: Missing JSON file at %s" % path)
		return {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("DataLoader: Failed to open %s" % path)
		return {}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	push_error("DataLoader: Invalid JSON root in %s" % path)
	return {}


func get_character(char_id: String) -> Dictionary:
	ensure_loaded()
	for c in characters:
		if str(c.get("id", "")) == char_id:
			return c
	return characters[0] if not characters.is_empty() else {}


func get_relic(relic_id: String) -> Dictionary:
	ensure_loaded()
	for r in common_relics:
		if str(r.get("id", "")) == relic_id:
			return r
	for cls_key in class_relics.keys():
		for r in class_relics[cls_key]:
			if typeof(r) == TYPE_DICTIONARY and str(r.get("id", "")) == relic_id:
				return r
	return {}


func get_enemy(enemy_id: String) -> Dictionary:
	ensure_loaded()
	return enemies_by_id.get(enemy_id, {})


func get_implemented_relic_pool(exclude_ids: Array) -> Array:
	ensure_loaded()
	var pool: Array = []
	for r in common_relics:
		var rid: String = str(r.get("id", ""))
		if bool(r.get("implemented", true)) and not exclude_ids.has(rid):
			pool.append(r)
	return pool


func get_node_info(node_index: int) -> Dictionary:
	ensure_loaded()
	if node_index >= 0 and node_index < vertical_slice_nodes.size():
		return vertical_slice_nodes[node_index]
	return {}
