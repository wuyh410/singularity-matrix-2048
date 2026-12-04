extends Node
## End-to-End Integration Smoke Test (Instantiates real Main.tscn with all Autoloads)
## Run via: godot --headless --path godot_project res://tests/e2e_runner.tscn

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		push_error("[FAIL] %s" % msg)


func _run_all() -> void:
	print("=== Starting Full End-to-End Scene Integration Test ===")
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	_assert(main_scene != null, "Load res://scenes/main.tscn")
	var main: MainRouter = main_scene.instantiate() as MainRouter
	get_tree().root.add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	_assert(main._char_select.visible, "Boot opens CharacterSelectScreen")
	_assert(DataLoader.characters.size() == 3, "3 characters loaded from characters.json")
	_assert(DataLoader.common_relics.size() == 14, "14 common relics loaded from relics.json")
	_assert(DataLoader.vertical_slice_nodes.size() == 6, "6 vertical slice nodes loaded")

	# Verify 9 bespoke PNG art assets, 4 shaders, SoundBank & VfxManager
	var art_files: Array[String] = [
		"char_barton.png", "char_vera.png", "char_solen.png",
		"enemy_frost_sentry.png", "enemy_void_bomber.png",
		"boss_twin_mirror.png", "boss_gravity_overlord.png",
		"bg_singularity.png", "art_event_clock.png",
	]
	for af in art_files:
		var tex: Texture2D = load("res://assets/art/" + af)
		_assert(tex != null, "Art texture loads: " + af)

	for sh in ["hit_flash.gdshader", "tile_holo_glow.gdshader", "screen_fx.gdshader", "backdrop_fx.gdshader"]:
		var shader: Shader = load("res://shaders/" + sh)
		_assert(shader != null, "Shader compiles: " + sh)

	_assert(AudioSynth.bank.baked and AudioSynth.bank.bgm_lobby != null and AudioSynth.bank.bgm_combat != null, "AudioSynth SoundBank baked BGM & SFX")
	_assert(main._vfx_manager != null, "VfxManager mounted on MainRouter")
	main._vfx_manager.spawn_attack_bolt(Vector2(100, 500), Vector2(200, 180), Color.RED, 16)
	main._vfx_manager.spawn_shield_arc(Vector2(100, 500), Vector2(250, 780), 16)
	main._vfx_manager.spawn_burst(Vector2(270, 480), Color.GOLD, 24, "supernova")
	main._vfx_manager.trigger_shockwave(Vector2(270, 480), 0.05)

	# Verify bespoke App Icon, 4 Scroll Icons, 17 Relic SVGs & 6 HUD SVGs
	_assert(IconHelper.get_app_icon() != null, "App icon loads: app_icon.png")
	for sid in ["hammer", "swap", "hourglass", "phase_unity"]:
		_assert(IconHelper.get_scroll_icon(sid) != null, "Scroll icon loads: " + sid)
	for r in DataLoader.common_relics:
		var rid: String = str(r["id"])
		_assert(IconHelper.get_relic_icon(rid) != null, "Relic icon loads: " + rid)
	for cr_id in ["masterwork_anvil", "chrono_rebound", "blood_distiller"]:
		_assert(IconHelper.get_relic_icon(cr_id) != null, "Class relic icon loads: " + cr_id)
	for hname in ["atk", "shield", "gold", "nova", "bgm", "sfx"]:
		_assert(IconHelper.get_hud_icon(hname) != null, "HUD icon loads: " + hname)

	# 1. Test all 3 characters entering battle & running preview + turns
	for cid in ["barton", "vera", "solen"]:
		main._on_character_chosen(cid)
		await get_tree().process_frame
		_assert(main._combat_screen.visible, "Character '%s' enters CombatScreen" % cid)
		var sm: CombatStateMachine = main._combat_screen.combat_sm
		_assert(sm.enemy.enemy_id == "frost_sentry", "Node 0 is frost_sentry for %s" % cid)

		# Test 1ms drag preview in all 4 dirs
		var any_valid_preview: bool = false
		for d in ["left", "right", "up", "down"]:
			var p: Dictionary = sm.preview_slide(d)
			main._combat_screen._on_preview_updated(p)
			if bool(p.get("valid", false)):
				any_valid_preview = true
		_assert(any_valid_preview, "At least one valid drag preview dir for %s" % cid)

		# Execute 4 turns to trigger enemy countdown -> attack + freeze
		for step_i in range(4):
			var dirs: Array = ["left", "down", "right", "up"]
			sm.request_slide(str(dirs[step_i % 4]))
			await get_tree().process_frame
		_assert(sm.turn_count >= 1, "Turns executed cleanly for %s (turns=%d)" % [cid, sm.turn_count])

	# 2. Full Relic Stress Test + Scrolls + Targeting + Active Abilities
	main._on_character_chosen("solen")
	await get_tree().process_frame
	for r in DataLoader.common_relics:
		RunManager.add_relic(str(r["id"]))
	RunManager.add_relic("blood_distiller")
	RunManager.add_relic("masterwork_anvil")
	RunManager.add_relic("chrono_rebound")

	# Restart combat with ALL relics active
	var edata0: Dictionary = DataLoader.get_enemy("frost_sentry")
	main._combat_screen.begin_encounter(edata0, "Relic Stress Test")
	await get_tree().process_frame
	var sm: CombatStateMachine = main._combat_screen.combat_sm

	# Place a 64 tile & test Alchemy Crucible + Scrolls + Solen Flask
	sm.grid[0][0] = sm.simulator.make_tile(64, "red")
	sm.grid[0][1] = sm.simulator.make_tile(16, "blue")
	sm.grid[1][0] = sm.simulator.make_tile(16, "blue")
	sm.relics.solen_flask_charge = 5
	main._combat_screen._refresh_all()

	# Test Hourglass & Phase Unity scrolls
	var cd_before: int = sm.enemy.countdown
	sm.activate_scroll("hourglass")
	_assert(sm.enemy.countdown == cd_before + 2, "Hourglass scroll extends enemy countdown by +2")
	sm.activate_scroll("phase_unity")
	_assert(sm.phase_unity_active, "Phase Unity scroll activates dual 100% output")

	# Test Hammer scroll targeting
	sm.activate_scroll("hammer")
	_assert(sm.current_state == CombatStateMachine.State.TARGET_SELECT, "Hammer enters TARGET_SELECT")
	sm.handle_cell_clicked(Vector2i(1, 0)) # destroys grid[0][1]
	_assert(sm.current_state == CombatStateMachine.State.IDLE_INPUT, "Hammer resolves back to IDLE_INPUT")

	# Test Swap scroll targeting
	sm.activate_scroll("swap")
	sm.handle_cell_clicked(Vector2i(0, 0))
	sm.handle_cell_clicked(Vector2i(0, 1))
	_assert(sm.current_state == CombatStateMachine.State.IDLE_INPUT, "Swap resolves two-click exchange")

	# Test Solen Flask invert + Alchemy Crucible
	sm.relics.solen_flask_charge = 5
	sm.grid[2][2] = sm.simulator.make_tile(8, "red")
	sm.activate_solen_flask("invert")
	sm.handle_cell_clicked(Vector2i(2, 2))
	_assert(sm.grid[2][2].val == -8, "Solen Flask inverts tile to antimatter -8")

	sm.grid[0][0] = sm.simulator.make_tile(64, "red")
	sm.activate_alchemy_crucible()
	var ehp_before: int = sm.enemy.current_hp
	sm.handle_cell_clicked(Vector2i(0, 0))
	_assert(sm.enemy.current_hp < ehp_before or sm.current_state == CombatStateMachine.State.BATTLE_END, "Alchemy Crucible detonates >=64 tile")

	# 3. Verify Reward Overlay
	if sm.current_state != CombatStateMachine.State.BATTLE_END:
		sm.deal_true_damage_to_enemy(9999, "Test Kill")
		sm._check_victory()
	await get_tree().process_frame
	_assert(main._reward_overlay.visible, "Victory opens RewardOverlay")

	# 4. Advance through Node 1 (Void Bomber), Node 2 (Event), Node 3 (Twin Mirror), Node 4 (Shop), Node 5 (Gravity Overlord)
	main._advance_to_next_node() # Node 1: Void Bomber
	await get_tree().process_frame
	_assert(main._combat_screen.visible and main._combat_screen.combat_sm.enemy.enemy_id == "void_bomber", "Node 1 loads Void Bomber")
	main._combat_screen.combat_sm.request_slide("left")
	await get_tree().process_frame

	main._advance_to_next_node() # Node 2: Event
	await get_tree().process_frame
	_assert(main._event_screen.visible, "Node 2 loads EventScreen")
	RunManager.apply_singularity_clock_choice("compress_128")
	_assert(RunManager.supernova_threshold == 128, "Event compresses Supernova threshold to 128")
	RunManager.supernova_event_override = false
	RunManager.supernova_threshold = 256

	main._advance_to_next_node() # Node 3: Twin Mirror Boss
	await get_tree().process_frame
	var tm_sm: CombatStateMachine = main._combat_screen.combat_sm
	_assert(tm_sm.enemy.enemy_id == "twin_mirror", "Node 3 loads Twin Mirror Boss")
	tm_sm.deal_true_damage_to_enemy(9999, "Nuke P1")
	_assert(tm_sm.enemy.phase == 2 and tm_sm.enemy.current_hp == 310, "Twin Mirror 50% lock transitions to P2 at 310 HP")

	main._advance_to_next_node() # Node 4: Black Market Shop
	await get_tree().process_frame
	_assert(main._shop_screen.visible, "Node 4 loads ShopScreen")
	RunManager.add_gold(500)
	main._shop_screen.refresh()
	main._shop_screen._on_buy_expand_col()
	_assert(RunManager.active_rows == 4 and RunManager.active_cols == 5, "Shop expands matrix to 4x5")
	main._shop_screen._on_buy_expand_row()
	_assert(RunManager.active_rows == 5 and RunManager.active_cols == 5, "Shop expands matrix to 5x5")
	_assert(RunManager.supernova_threshold == 512, "5x5 auto-scales Supernova threshold to 512")
	main._shop_screen._buy_ratio_tune(0.15)
	_assert(is_equal_approx(RunManager.red_spawn_ratio, 0.65), "Shop tunes Red spawn ratio to 65%")
	RunManager.set_terrain_at(2, 2, "amp")
	_assert(str(RunManager.terrain_grid[2][2]) == "amp", "Permanent amp terrain embedded at (2,2)")

	main._advance_to_next_node() # Node 5: Gravity Overlord Final Boss
	await get_tree().process_frame
	var go_sm: CombatStateMachine = main._combat_screen.combat_sm
	_assert(go_sm.enemy.enemy_id == "gravity_overlord", "Node 5 loads Gravity Overlord Final Boss")
	go_sm.deal_true_damage_to_enemy(9999, "Trigger P2")
	_assert(go_sm.enemy.phase == 2 and go_sm.enemy.gravity_well_active, "Gravity Overlord P2 activates Gravity Well")
	# Force a 90 deg rotation action
	go_sm._apply_enemy_disruption("ROTATE_90")
	await get_tree().process_frame
	_assert(RunManager.active_rows == 5 and RunManager.active_cols == 5, "5x5 survives 90 deg CW rotation cleanly")

	# Defeat Final Boss -> Ending Victory Screen
	go_sm.deal_true_damage_to_enemy(9999, "Finish Boss")
	go_sm._check_victory()
	await get_tree().process_frame
	_assert(main._ending_overlay.visible, "Defeating Final Boss opens Victory Ending Overlay")

	# Test Defeat Screen
	main._on_battle_defeat()
	await get_tree().process_frame
	_assert(main._ending_overlay.visible, "Defeat opens Defeat Ending Overlay")

	print("=== E2E Integration Summary: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
