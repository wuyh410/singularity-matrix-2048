class_name BoardSimulator
extends RefCounted
## Pure Logic 5x5 Implicit Mother-Grid Simulator (v2.1 Red/Blue Impact Rules)
## Zero Node Dependency - Unit Testable - Runs <1ms for both real turns and silent drag preview.

const MAX_SIZE: int = 5
var _next_id: int = 1


func next_tile_id() -> int:
	var tid: int = _next_id
	_next_id += 1
	return tid


func create_empty_grid() -> Array:
	var g: Array = []
	for _r in range(MAX_SIZE):
		var row: Array = [null, null, null, null, null]
		g.append(row)
	return g


func clone_grid(grid: Array) -> Array:
	var g: Array = create_empty_grid()
	for r in range(MAX_SIZE):
		for c in range(MAX_SIZE):
			var t: TileState = grid[r][c]
			if t != null:
				g[r][c] = t.duplicate_state()
	return g


func make_tile(val: int, color_type: String = "red") -> TileState:
	var t: TileState = TileState.new()
	t.id = next_tile_id()
	t.val = val
	t.color_type = color_type
	return t


func can_merge(target: TileState, impactor: TileState) -> bool:
	if target == null or impactor == null:
		return false
	if target.frozen_turns > 0 or impactor.frozen_turns > 0:
		return false
	if target.is_stone or impactor.is_stone or target.is_anvil or impactor.is_anvil:
		return false
	if target.is_bomb and impactor.is_bomb:
		return false
	if target.is_prism and not impactor.is_bomb and impactor.val > 0 and impactor.val <= 32:
		return true
	if impactor.is_prism and not target.is_bomb and target.val > 0 and target.val <= 32:
		return true
	return target.val == impactor.val and target.val > 0


func can_annihilate(a: TileState, b: TileState) -> bool:
	if a == null or b == null:
		return false
	if a.frozen_turns > 0 or b.frozen_turns > 0:
		return false
	if a.is_stone or b.is_stone or a.is_bomb or b.is_bomb or a.is_anvil or b.is_anvil:
		return false
	return (a.val < 0 and b.val == -a.val) or (b.val < 0 and a.val == -b.val)


func _line_count(dir: String, active_rows: int, active_cols: int) -> int:
	if dir == "left" or dir == "right":
		return active_rows
	return active_cols


func _line_len(dir: String, active_rows: int, active_cols: int) -> int:
	if dir == "left" or dir == "right":
		return active_cols
	return active_rows


func _coord(dir: String, line: int, pos: int, active_rows: int, active_cols: int) -> Vector2i:
	match dir:
		"left":
			return Vector2i(pos, line)
		"right":
			return Vector2i(active_cols - 1 - pos, line)
		"up":
			return Vector2i(line, pos)
		_:
			return Vector2i(line, active_rows - 1 - pos)


func _resolve_impact_affinity(target: TileState, impactor: TileState) -> Dictionary:
	# Impactor (trailing tile sliding into leading target) determines output color & resulting tile color.
	var output_color: String = "red"
	if impactor.color_type == "red" or impactor.color_type == "blue":
		output_color = impactor.color_type
	elif target.color_type == "red" or target.color_type == "blue":
		output_color = target.color_type
	else:
		output_color = "red"

	var both_colored: bool = (
		(impactor.color_type == "red" or impactor.color_type == "blue")
		and (target.color_type == "red" or target.color_type == "blue")
	)
	var has_wild_pure: bool = impactor.is_holo or target.is_holo or impactor.is_prism or target.is_prism
	var is_pure_color: bool = has_wild_pure or (both_colored and impactor.color_type == target.color_type)
	var is_cross_override: bool = both_colored and impactor.color_type != target.color_type and not has_wild_pure

	return {
		"output_color": output_color,
		"is_pure_color": is_pure_color,
		"is_cross_override": is_cross_override,
	}


func simulate_slide(grid: Array, dir: String, options: Dictionary = {}) -> Dictionary:
	var active_rows: int = int(options.get("active_rows", 4))
	var active_cols: int = int(options.get("active_cols", 4))
	var supernova_threshold: int = int(options.get("supernova_threshold", 256))
	var has_spatial_warper: bool = bool(options.get("has_spatial_warper", false))
	var dry_run: bool = bool(options.get("dry_run", false))
	var terrain_grid: Array = options.get("terrain_grid", [])

	var src_grid: Array = clone_grid(grid) if dry_run else grid
	var new_grid: Array = create_empty_grid()
	var events: Array = []
	var merges: Array = []
	var annihilations: Array = []
	var ice_cracks: Array = []
	var anvil_shocks: Array = []
	var supernovas: Array = []
	var moved: bool = false

	var lines: int = _line_count(dir, active_rows, active_cols)
	var llen: int = _line_len(dir, active_rows, active_cols)

	for line in range(lines):
		var static_positions: Array = []
		for p in range(llen):
			var pt: Vector2i = _coord(dir, line, p, active_rows, active_cols)
			var t: TileState = src_grid[pt.y][pt.x]
			if t != null and (t.frozen_turns > 0 or t.is_anvil):
				static_positions.append(p)
				new_grid[pt.y][pt.x] = t

		var bounds: Array = [-1]
		for sp in static_positions:
			bounds.append(sp)
		bounds.append(llen)

		var line_merged_endpoints: bool = false

		for b_idx in range(bounds.size() - 1):
			var seg_start: int = int(bounds[b_idx]) + 1
			var seg_end: int = int(bounds[b_idx + 1]) - 1
			if seg_start > seg_end:
				continue

			var items: Array = []
			for p in range(seg_start, seg_end + 1):
				var pt: Vector2i = _coord(dir, line, p, active_rows, active_cols)
				if src_grid[pt.y][pt.x] != null:
					items.append({"tile": src_grid[pt.y][pt.x], "orig_pos": p, "orig_pt": pt})

			var wall_pos: int = int(bounds[b_idx])
			var start_idx: int = 0

			# Check bump against frozen wall or matching anvil
			if wall_pos >= 0 and not items.is_empty():
				var wpt: Vector2i = _coord(dir, line, wall_pos, active_rows, active_cols)
				var wall_tile: TileState = new_grid[wpt.y][wpt.x]
				if wall_tile != null and wall_tile.frozen_turns > 0:
					ice_cracks.append(wpt)
				elif wall_tile != null and wall_tile.is_anvil:
					var first_item: Dictionary = items[0]
					var imp_tile: TileState = first_item["tile"]
					if imp_tile.val == wall_tile.val and imp_tile.is_positive_regular():
						var aff: Dictionary = _resolve_impact_affinity(wall_tile, imp_tile)
						var new_val: int = wall_tile.val * 2
						wall_tile.val = new_val
						wall_tile.color_type = str(aff["output_color"])
						moved = true
						var dist: int = absi(int(first_item["orig_pos"]) - wall_pos)
						var m_info: Dictionary = {
							"val": new_val,
							"cell": wpt,
							"from_a": wpt,
							"from_b": first_item["orig_pt"],
							"dist": dist,
							"output_color": str(aff["output_color"]),
							"is_pure_color": bool(aff["is_pure_color"]),
							"is_cross_override": bool(aff["is_cross_override"]),
							"crit_used": imp_tile.is_crit or wall_tile.is_crit,
							"bomb_defused": false,
							"has_aegis": imp_tile.is_aegis,
							"has_flask": imp_tile.is_flask,
							"has_prism": imp_tile.is_prism,
							"is_warp_crit": false,
						}
						wall_tile.is_crit = false
						merges.append(m_info)
						anvil_shocks.append(wpt)
						events.append({
							"type": "TILE_MERGED",
							"from_a": wpt,
							"from_b": first_item["orig_pt"],
							"to": wpt,
							"val": new_val,
							"output_color": str(aff["output_color"]),
							"is_pure_color": bool(aff["is_pure_color"]),
							"has_aegis": merges.back()["has_aegis"],
							"tile_id": wall_tile.id,
						})
						if absi(new_val) >= supernova_threshold:
							supernovas.append({"cell": wpt, "color_type": str(aff["output_color"]), "val": new_val})
						start_idx = 1

			var write_pos: int = seg_start
			var i: int = start_idx
			while i < items.size():
				var cur: Dictionary = items[i]
				var cur_t: TileState = cur["tile"]
				var has_next: bool = (i + 1) < items.size()
				var next_item: Dictionary = items[i + 1] if has_next else {}
				var next_t: TileState = next_item["tile"] if has_next else null

				if has_next and can_merge(cur_t, next_t):
					var dest: Vector2i = _coord(dir, line, write_pos, active_rows, active_cols)
					var dist: int = maxi(
						absi(int(cur["orig_pos"]) - write_pos),
						absi(int(next_item["orig_pos"]) - write_pos)
					)
					var new_val: int = 4
					if cur_t.is_prism and next_t.is_prism:
						new_val = 4
					elif cur_t.is_prism:
						new_val = next_t.val * 2
					else:
						new_val = cur_t.val * 2

					var aff: Dictionary = _resolve_impact_affinity(cur_t, next_t)
					var out_color: String = str(aff["output_color"])

					var merged: TileState = TileState.new()
					merged.id = next_tile_id() if not dry_run else cur_t.id
					merged.val = new_val
					merged.color_type = out_color
					merged.is_flask = cur_t.is_flask or next_t.is_flask
					merged.flask_turns = 3 if merged.is_flask else 0

					new_grid[dest.y][dest.x] = merged
					moved = true
					if write_pos == 0 or write_pos == llen - 1:
						line_merged_endpoints = true

					var m_info: Dictionary = {
						"val": new_val,
						"cell": dest,
						"from_a": cur["orig_pt"],
						"from_b": next_item["orig_pt"],
						"dist": dist,
						"output_color": out_color,
						"is_pure_color": bool(aff["is_pure_color"]),
						"is_cross_override": bool(aff["is_cross_override"]),
						"crit_used": cur_t.is_crit or next_t.is_crit,
						"bomb_defused": cur_t.is_bomb or next_t.is_bomb,
						"has_aegis": cur_t.is_aegis or next_t.is_aegis,
						"has_flask": merged.is_flask,
						"has_prism": cur_t.is_prism or next_t.is_prism,
						"is_warp_crit": false,
					}
					merges.append(m_info)
					events.append({
						"type": "TILE_MERGED",
						"from_a": cur["orig_pt"],
						"from_b": next_item["orig_pt"],
						"to": dest,
						"val": new_val,
						"output_color": out_color,
						"is_pure_color": bool(aff["is_pure_color"]),
						"has_aegis": merges.back()["has_aegis"],
						"tile_id": merged.id,
						"bomb_defused": merges.back()["bomb_defused"],
					})
					if absi(new_val) >= supernova_threshold:
						supernovas.append({"cell": dest, "color_type": out_color, "val": new_val})
					write_pos += 1
					i += 2
				elif has_next and can_annihilate(cur_t, next_t):
					var dest: Vector2i = _coord(dir, line, write_pos, active_rows, active_cols)
					moved = true
					var abs_v: int = absi(cur_t.val)
					annihilations.append({"abs_val": abs_v, "cell": dest, "from_a": cur["orig_pt"], "from_b": next_item["orig_pt"]})
					events.append({
						"type": "ANNIHILATE",
						"cell": dest,
						"from_a": cur["orig_pt"],
						"from_b": next_item["orig_pt"],
						"abs_val": abs_v,
					})
					i += 2
				else:
					var target_pos: int = write_pos
					# Optional slime check: if sliding across a slime tile, stop on it
					if not terrain_grid.is_empty():
						var orig_p: int = int(cur["orig_pos"])
						for scan_p in range(orig_p - 1, write_pos - 1, -1):
							var spt: Vector2i = _coord(dir, line, scan_p, active_rows, active_cols)
							if str(terrain_grid[spt.y][spt.x]) == "slime":
								target_pos = scan_p
								break
					var dest: Vector2i = _coord(dir, line, target_pos, active_rows, active_cols)
					if target_pos != int(cur["orig_pos"]):
						moved = true
						events.append({
							"type": "TILE_MOVED",
							"tile_id": cur_t.id,
							"from": cur["orig_pt"],
							"to": dest,
						})
					new_grid[dest.y][dest.x] = cur_t
					write_pos = target_pos + 1
					i += 1

		# Spatial Warper relic: wrap-around edge merge if endpoints are open & match
		if has_spatial_warper and static_positions.is_empty() and not line_merged_endpoints and llen >= 3:
			var pt_head: Vector2i = _coord(dir, line, 0, active_rows, active_cols)
			var pt_tail: Vector2i = _coord(dir, line, llen - 1, active_rows, active_cols)
			var head_t: TileState = new_grid[pt_head.y][pt_head.x]
			var tail_t: TileState = new_grid[pt_tail.y][pt_tail.x]
			if head_t != null and tail_t != null and can_merge(head_t, tail_t):
				var aff: Dictionary = _resolve_impact_affinity(head_t, tail_t)
				var out_color: String = str(aff["output_color"])
				var new_val: int = head_t.val * 2
				var merged: TileState = TileState.new()
				merged.id = next_tile_id() if not dry_run else head_t.id
				merged.val = new_val
				merged.color_type = out_color
				new_grid[pt_head.y][pt_head.x] = merged
				new_grid[pt_tail.y][pt_tail.x] = null
				moved = true
				merges.append({
					"val": new_val,
					"cell": pt_head,
					"from_a": pt_head,
					"from_b": pt_tail,
					"dist": llen - 1,
					"output_color": out_color,
					"is_pure_color": bool(aff["is_pure_color"]),
					"is_cross_override": bool(aff["is_cross_override"]),
					"crit_used": true,
					"bomb_defused": head_t.is_bomb or tail_t.is_bomb,
					"has_aegis": head_t.is_aegis or tail_t.is_aegis,
					"has_flask": head_t.is_flask or tail_t.is_flask,
					"has_prism": head_t.is_prism or tail_t.is_prism,
					"is_warp_crit": true,
				})
				events.append({
					"type": "TILE_MERGED",
					"from_a": pt_head,
					"from_b": pt_tail,
					"to": pt_head,
					"val": new_val,
					"output_color": out_color,
					"is_pure_color": bool(aff["is_pure_color"]),
					"has_aegis": merges.back()["has_aegis"],
					"tile_id": merged.id,
					"bomb_defused": merges.back()["bomb_defused"],
				})
				if absi(new_val) >= supernova_threshold:
					supernovas.append({"cell": pt_head, "color_type": out_color, "val": new_val})

	return {
		"moved": moved or not ice_cracks.is_empty(),
		"grid": new_grid,
		"merges": merges,
		"annihilations": annihilations,
		"ice_cracks": ice_cracks,
		"anvil_shocks": anvil_shocks,
		"supernovas": supernovas,
		"events": events,
	}


func get_empty_cells(grid: Array, active_rows: int, active_cols: int) -> Array:
	var empties: Array = []
	for r in range(active_rows):
		for c in range(active_cols):
			if grid[r][c] == null:
				empties.append(Vector2i(c, r))
	return empties


func spawn_tiles_adaptive(
	grid: Array,
	active_rows: int,
	active_cols: int,
	red_ratio: float,
	high_spawn_bonus: float,
	char_id: String,
	act: int,
	force_double: bool = false
) -> Array:
	var empties: Array = get_empty_cells(grid, active_rows, active_cols)
	if empties.is_empty():
		return []

	var spawn_count: int = 2 if (empties.size() >= 10 or force_double) else 1
	spawn_count = mini(spawn_count, empties.size())

	var colors: Array = []
	if spawn_count == 2:
		# Guaranteed 1 Red + 1 Blue on adaptive dual-spawn to prevent color drought
		colors = ["red", "blue"]
		if randf() < 0.5:
			colors.reverse()
	else:
		colors.append("red" if randf() < red_ratio else "blue")

	var spawned: Array = []
	var base_four_chance: float = 0.10 if act == 1 else (0.30 if act == 2 else 0.45)
	var four_chance: float = clampf(base_four_chance + high_spawn_bonus, 0.0, 0.85)

	for idx in range(spawn_count):
		var pick_i: int = randi() % empties.size()
		var cell: Vector2i = empties[pick_i]
		empties.remove_at(pick_i)

		var val: int = 4 if randf() < four_chance else 2
		var t: TileState = make_tile(val, str(colors[idx]))

		# Character-exclusive special tile chance
		var sp_roll: float = randf()
		if char_id == "barton" and sp_roll < 0.12:
			t.is_aegis = true
			t.color_type = "neutral"
		elif char_id == "vera" and sp_roll < 0.11:
			t.is_prism = true
			t.color_type = "neutral"
		elif char_id == "solen" and sp_roll < 0.13:
			t.is_flask = true
			t.flask_turns = 3

		grid[cell.y][cell.x] = t
		spawned.append({"cell": cell, "tile": t})

	return spawned


func rotate_90_cw(grid: Array, terrain_grid: Array, active_rows: int, active_cols: int) -> Dictionary:
	# Rotates active (R x C) rectangle 90 deg clockwise into (C x R), anchored at (0, 0).
	var new_grid: Array = create_empty_grid()
	var new_terrain: Array = []
	for _r in range(MAX_SIZE):
		new_terrain.append(["", "", "", "", ""])

	for r in range(active_rows):
		for c in range(active_cols):
			var nr: int = c
			var nc: int = active_rows - 1 - r
			new_grid[nr][nc] = grid[r][c]
			if not terrain_grid.is_empty():
				new_terrain[nr][nc] = str(terrain_grid[r][c])

	return {
		"grid": new_grid,
		"terrain_grid": new_terrain,
		"active_rows": active_cols,
		"active_cols": active_rows,
	}


func has_any_valid_move(grid: Array, active_rows: int, active_cols: int, has_spatial_warper: bool = false) -> bool:
	for dir in ["left", "right", "up", "down"]:
		var sim: Dictionary = simulate_slide(grid, dir, {
			"active_rows": active_rows,
			"active_cols": active_cols,
			"has_spatial_warper": has_spatial_warper,
			"dry_run": true,
		})
		if bool(sim["moved"]):
			return true
	return false


func count_obstacles(grid: Array, active_rows: int, active_cols: int) -> int:
	var count: int = 0
	for r in range(active_rows):
		for c in range(active_cols):
			var t: TileState = grid[r][c]
			if t != null and (t.frozen_turns > 0 or t.is_stone or t.is_bomb):
				count += 1
	return count


func get_color_ratios(grid: Array, active_rows: int, active_cols: int) -> Dictionary:
	var red_cnt: int = 0
	var blue_cnt: int = 0
	var total: int = 0
	for r in range(active_rows):
		for c in range(active_cols):
			var t: TileState = grid[r][c]
			if t != null and t.is_positive_regular():
				total += 1
				if t.color_type == "red":
					red_cnt += 1
				elif t.color_type == "blue":
					blue_cnt += 1
	if total == 0:
		return {"red_ratio": 0.0, "blue_ratio": 0.0}
	return {
		"red_ratio": float(red_cnt) / float(total),
		"blue_ratio": float(blue_cnt) / float(total),
	}
