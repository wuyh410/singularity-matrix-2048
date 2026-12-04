extends SceneTree
## Headless Automated Unit Tests for Singularity Matrix 2048 (v2.1)
## Run with: godot --headless --path godot_project --script res://tests/run_unit_tests.gd

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	print("=== Singularity Matrix 2048 (v2.1) Headless Unit Tests ===")
	_test_red_blue_impactor_three_in_a_row()
	_test_pure_color_mastery_and_override()
	_test_5x5_expansion_and_adaptive_dual_spawn()
	_test_rotate_90_cw_rectangular()
	_test_four_layer_damage_pipeline()
	_test_supernova_dual_form_and_threshold()
	_test_antimatter_annihilation()
	_test_boss_50_percent_phase_lock()
	print("=== Summary: %d PASSED, %d FAILED ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s: expected=%s, actual=%s" % [label, str(expected), str(actual)])


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)


func _test_red_blue_impactor_three_in_a_row() -> void:
	# GDD v2.1 Line 41 example: Slide RIGHT on [Blue4, Red4, Blue4, Empty]
	# Wall-side pair is (Blue4 @ col 2, Red4 @ col 1) -> Impactor is Red4 -> Attack 8, resulting tile is Red 8 at col 3!
	var sim: BoardSimulator = BoardSimulator.new()
	var g: Array = sim.create_empty_grid()
	g[0][0] = sim.make_tile(4, "blue")
	g[0][1] = sim.make_tile(4, "red")
	g[0][2] = sim.make_tile(4, "blue")

	var res: Dictionary = sim.simulate_slide(g, "right", {"active_rows": 4, "active_cols": 4})
	_assert_true(bool(res["moved"]), "3-in-a-row right slide moved")
	var merges: Array = res["merges"]
	_assert_eq(merges.size(), 1, "3-in-a-row produces exactly 1 merge")
	_assert_eq(int(merges[0]["val"]), 8, "Merged value is 8")
	_assert_eq(str(merges[0]["output_color"]), "red", "Impactor Red4 dictates Attack (red)")
	_assert_eq(bool(merges[0]["is_cross_override"]), true, "Red4 into Blue4 is cross-color override")

	var new_g: Array = res["grid"]
	var merged_t: TileState = new_g[0][3]
	var trailing_t: TileState = new_g[0][2]
	_assert_true(merged_t != null and merged_t.val == 8 and merged_t.color_type == "red", "Col 3 becomes Red 8")
	_assert_true(trailing_t != null and trailing_t.val == 4 and trailing_t.color_type == "blue", "Col 2 holds trailing Blue 4")


func _test_pure_color_mastery_and_override() -> void:
	var sim: BoardSimulator = BoardSimulator.new()
	var g: Array = sim.create_empty_grid()
	g[0][0] = sim.make_tile(8, "blue")
	g[0][1] = sim.make_tile(8, "blue")

	var res: Dictionary = sim.simulate_slide(g, "left", {"active_rows": 4, "active_cols": 4})
	var merges: Array = res["merges"]
	_assert_eq(merges.size(), 1, "Pure blue slide produces 1 merge")
	_assert_eq(str(merges[0]["output_color"]), "blue", "Output color is blue (shield)")
	_assert_eq(bool(merges[0]["is_pure_color"]), true, "Blue into Blue triggers pure-color mastery (+20%)")

	var out: Dictionary = DamagePipeline.compute_step_output(merges, {"dry_run": true})
	# 16 * 1.2 = 19.2 -> rounded 19 shield, 0 damage
	_assert_eq(int(out["damage"]), 0, "Pure blue merge deals 0 damage")
	_assert_eq(int(out["shield"]), 19, "Pure blue 16 with +20% mastery yields 19 shield")


func _test_5x5_expansion_and_adaptive_dual_spawn() -> void:
	var sim: BoardSimulator = BoardSimulator.new()
	var g: Array = sim.create_empty_grid()
	# In 5x5 empty board (25 empty >= 10), adaptive dual-spawn must spawn 2 tiles: 1 red + 1 blue
	var spawned: Array = sim.spawn_tiles_adaptive(g, 5, 5, 0.5, 0.0, "barton", 1, false)
	_assert_eq(spawned.size(), 2, "5x5 with >=10 empty cells triggers Adaptive Dual-Spawn (2 tiles)")

	# Fill board until only 8 empty cells remain (<10) -> must drop back to 1 spawn
	var g2: Array = sim.create_empty_grid()
	for r in range(4):
		for c in range(2):
			g2[r][c] = sim.make_tile(2, "red")
	var spawned2: Array = sim.spawn_tiles_adaptive(g2, 4, 4, 0.5, 0.0, "barton", 1, false)
	_assert_eq(spawned2.size(), 1, "4x4 with 8 empty cells (<10) spawns 1 tile")


func _test_rotate_90_cw_rectangular() -> void:
	# 4x5 rotated 90 deg CW becomes 5x4, (0, 4) -> (4, 3)
	var sim: BoardSimulator = BoardSimulator.new()
	var g: Array = sim.create_empty_grid()
	var terr: Array = []
	for _r in range(5):
		terr.append(["", "", "", "", ""])
	g[0][4] = sim.make_tile(64, "red")
	terr[0][4] = "amp"

	var rot: Dictionary = sim.rotate_90_cw(g, terr, 4, 5)
	_assert_eq(int(rot["active_rows"]), 5, "4x5 rotated CW has 5 rows")
	_assert_eq(int(rot["active_cols"]), 4, "4x5 rotated CW has 4 cols")
	var rg: Array = rot["grid"]
	var rt: Array = rot["terrain_grid"]
	_assert_true(rg[4][3] != null and rg[4][3].val == 64, "(0,4) tile rotated to (4,3)")
	_assert_eq(str(rt[4][3]), "amp", "(0,4) amp terrain rotated to (4,3)")


func _test_four_layer_damage_pipeline() -> void:
	# 2 merges in one step: Red 16 (pure +20%, amp terrain x1.4) & Blue 8 (cross override)
	var terr: Array = []
	for _r in range(5):
		terr.append(["", "", "", "", ""])
	terr[1][1] = "amp"

	var merges: Array = [
		{
			"val": 16,
			"cell": Vector2i(1, 1),
			"dist": 2,
			"output_color": "red",
			"is_pure_color": true,
			"is_cross_override": false,
			"crit_used": false,
			"has_aegis": false,
		},
		{
			"val": 8,
			"cell": Vector2i(0, 0),
			"dist": 1,
			"output_color": "blue",
			"is_pure_color": false,
			"is_cross_override": true,
			"crit_used": false,
			"has_aegis": false,
		},
	]
	var out: Dictionary = DamagePipeline.compute_step_output(merges, {
		"supernova_stacks": 1, # +15% add_mult = 1.15
		"detachment_bonus": 4, # flat +4 per merge
		"terrain_grid": terr,
		"dry_run": true,
	})
	# Combo mult for 2 merges = 1.2
	# Red dmg = (16+4) * (1.2 * 1.4) * 1.2 * 1.15 = 20 * 1.68 * 1.2 * 1.15 = 46.368 -> 46
	# Blue shd = (8+4) * 1.0 * 1.2 * 1.15 = 16.56 -> 17
	_assert_eq(int(out["damage"]), 46, "4-layer pipeline red damage matches formula (46)")
	_assert_eq(int(out["shield"]), 17, "4-layer pipeline blue shield matches formula (17)")


func _test_supernova_dual_form_and_threshold() -> void:
	var sim: BoardSimulator = BoardSimulator.new()
	var g: Array = sim.create_empty_grid()
	g[0][0] = sim.make_tile(128, "red")
	g[0][1] = sim.make_tile(128, "blue")
	# Slide LEFT -> Blue 128 slams into Red 128 -> Bulwark (blue) Supernova at 256!
	var res: Dictionary = sim.simulate_slide(g, "left", {"active_rows": 4, "active_cols": 4, "supernova_threshold": 256})
	var novas: Array = res["supernovas"]
	_assert_eq(novas.size(), 1, "Merging 128+128 triggers Supernova at threshold 256")
	_assert_eq(str(novas[0]["color_type"]), "blue", "Blue impactor produces Bulwark (blue) Supernova")

	# On 5x5 (threshold 512), 128+128=256 does NOT trigger Supernova yet
	var g2: Array = sim.create_empty_grid()
	g2[0][0] = sim.make_tile(128, "red")
	g2[0][1] = sim.make_tile(128, "red")
	var res2: Dictionary = sim.simulate_slide(g2, "left", {"active_rows": 5, "active_cols": 5, "supernova_threshold": 512})
	_assert_eq(res2["supernovas"].size(), 0, "5x5 threshold 512 prevents early 256 Supernova")


func _test_antimatter_annihilation() -> void:
	var sim: BoardSimulator = BoardSimulator.new()
	var g: Array = sim.create_empty_grid()
	g[0][0] = sim.make_tile(16, "red")
	g[0][1] = sim.make_tile(-16, "void")
	var res: Dictionary = sim.simulate_slide(g, "left", {"active_rows": 4, "active_cols": 4})
	var anns: Array = res["annihilations"]
	_assert_eq(anns.size(), 1, "Positive 16 and Negative -16 annihilate")
	_assert_eq(int(anns[0]["abs_val"]), 16, "Annihilation records abs_val=16 (4x=64 true dmg)")
	var ng: Array = res["grid"]
	_assert_true(ng[0][0] == null and ng[0][1] == null, "Both annihilated tiles disappear")


func _test_boss_50_percent_phase_lock() -> void:
	var ec: EnemyController = EnemyController.new()
	ec.setup({
		"id": "twin_mirror",
		"name": "双生镜魔",
		"tier": "boss",
		"hp": 600,
		"phase_lock": 0.5,
		"intents": [{"steps": 3, "atk": 25, "action": "NONE"}],
		"p2_intents": [{"steps": 2, "atk": 35, "action": "MIRROR_COPY"}],
	})
	var res: Dictionary = ec.apply_damage(999, true)
	_assert_eq(bool(res["phase_triggered"]), true, "Boss 50% phase lock triggers on lethal nuke")
	_assert_eq(ec.current_hp, 300, "Boss HP clamps at exactly 50% (300/600)")
	_assert_eq(ec.phase, 2, "Boss transitions into Phase 2")
