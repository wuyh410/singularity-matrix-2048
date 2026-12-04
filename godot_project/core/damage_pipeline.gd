class_name DamagePipeline
extends RefCounted
## v2.1 4-Layer Isolated Multiplier Calculator (Red/Blue Impact-Driven Output)
## Formula: Output = [Sum(V_i + B_flat)] * M_combo(n) * (1 + Sum(m_add)) * Prod(m_mult)

static func _dispatch_hook(hook_name: String, ctx: Dictionary) -> void:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		var tree: SceneTree = ml as SceneTree
		if tree.root != null:
			var eb: Node = tree.root.get_node_or_null("EventBus")
			if eb != null and eb.has_method("dispatch_pipeline"):
				eb.dispatch_pipeline(hook_name, ctx)


static func compute_step_output(merges: Array, ctx_base: Dictionary) -> Dictionary:
	var n: int = merges.size()
	if n == 0:
		return {
			"damage": 0,
			"shield": 0,
			"combo_mult": 1.0,
			"has_red": false,
			"has_blue": false,
			"pure_count": 0,
		}

	var has_red: bool = false
	var has_blue: bool = false
	var pure_count: int = 0
	for m in merges:
		var out_c: String = str(m.get("output_color", "red"))
		if bool(m.get("has_aegis", false)) or bool(ctx_base.get("phase_unity", false)):
			has_red = true
			has_blue = true
		elif out_c == "red":
			has_red = true
		elif out_c == "blue":
			has_blue = true
		if bool(m.get("is_pure_color", false)):
			pure_count += 1

	var step_ctx: Dictionary = {
		"merge_count": n,
		"merges": merges,
		"has_red": has_red,
		"has_blue": has_blue,
		"pure_count": pure_count,
		"combo_mult": 1.0 + 0.2 * float(mini(n - 1, 3)),
		"add_mult_dmg": 1.0 + float(ctx_base.get("supernova_stacks", 0)) * 0.15,
		"add_mult_shd": 1.0 + float(ctx_base.get("supernova_stacks", 0)) * 0.15,
		"ind_mult_dmg": 1.0,
		"ind_mult_shd": 1.0,
		"flat_bonus": int(ctx_base.get("detachment_bonus", 0)),
		"phase_unity": bool(ctx_base.get("phase_unity", false)),
		"last_step_affinity": str(ctx_base.get("last_step_affinity", "")),
		"obstacle_count": int(ctx_base.get("obstacle_count", 0)),
		"red_ratio": float(ctx_base.get("red_ratio", 0.0)),
		"blue_ratio": float(ctx_base.get("blue_ratio", 0.0)),
		"long_axis": int(ctx_base.get("long_axis", 4)),
		"terrain_grid": ctx_base.get("terrain_grid", []),
		"gravity_cells": ctx_base.get("gravity_cells", []),
		"dry_run": bool(ctx_base.get("dry_run", false)),
		"bonus_flat_dmg": 0,
		"bonus_flat_shd": 0,
	}

	_dispatch_hook("on_calc_step_output", step_ctx)

	var total_dmg: float = float(step_ctx["bonus_flat_dmg"])
	var total_shd: float = float(step_ctx["bonus_flat_shd"])
	var terrain_grid: Array = step_ctx["terrain_grid"]
	var gravity_cells: Array = step_ctx["gravity_cells"]

	for m in merges:
		var out_c: String = str(m.get("output_color", "red"))
		var is_aegis: bool = bool(m.get("has_aegis", false))
		var split_atk: float = 0.7 if is_aegis else (1.0 if out_c == "red" else 0.0)
		var split_shd: float = 0.7 if is_aegis else (1.0 if out_c == "blue" else 0.0)
		if bool(step_ctx["phase_unity"]):
			split_atk = 1.0
			split_shd = 1.0

		var unit_mult: float = 1.0
		if bool(m.get("is_pure_color", false)):
			unit_mult *= 1.2
		if bool(m.get("crit_used", false)):
			unit_mult *= 2.0

		# Terrain & Gravity Well multipliers
		var cell: Vector2i = m.get("cell", Vector2i(-1, -1))
		if cell.x >= 0 and cell.y >= 0 and not terrain_grid.is_empty():
			if str(terrain_grid[cell.y][cell.x]) == "amp":
				unit_mult *= 1.4
		if gravity_cells.has(cell):
			unit_mult *= 1.3

		var unit_ctx: Dictionary = {
			"merge": m,
			"output_color": out_c,
			"base_val": float(absi(int(m["val"])) + int(step_ctx["flat_bonus"])),
			"unit_mult": unit_mult,
			"split_atk_ratio": split_atk,
			"split_shd_ratio": split_shd,
			"long_axis": int(step_ctx["long_axis"]),
			"dry_run": bool(step_ctx["dry_run"]),
		}
		_dispatch_hook("on_calc_unit_output", unit_ctx)

		var base_scaled: float = float(unit_ctx["base_val"]) * float(unit_ctx["unit_mult"]) * float(step_ctx["combo_mult"])
		var atk_part: float = base_scaled * float(step_ctx["add_mult_dmg"]) * float(step_ctx["ind_mult_dmg"]) * float(unit_ctx["split_atk_ratio"])
		var shd_part: float = base_scaled * float(step_ctx["add_mult_shd"]) * float(step_ctx["ind_mult_shd"]) * float(unit_ctx["split_shd_ratio"])
		total_dmg += atk_part
		total_shd += shd_part

	return {
		"damage": roundi(total_dmg),
		"shield": roundi(total_shd),
		"combo_mult": float(step_ctx["combo_mult"]),
		"has_red": has_red,
		"has_blue": has_blue,
		"pure_count": pure_count,
	}
