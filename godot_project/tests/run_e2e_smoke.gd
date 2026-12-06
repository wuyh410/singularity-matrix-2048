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

	_assert(AudioSynth.bank.baked and not AudioSynth.bank.sfx.is_empty(), "Sound effects baked")
	for track_path in AudioSynth.TRACKS.values():
		var track: AudioStreamOggVorbis = load(track_path)
		_assert(track.loop and track.get_length() > 24.0, "Music stream loops: %s" % track.resource_path)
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
		var tab := main._char_select._tabs.get_node(str(cid)) as Button
		tab.button_pressed = true
		tab.pressed.emit()
		_assert(main._char_select._selected_id == cid, "Roster selects %s" % cid)
		var embark := main._char_select.find_child("EnterBattle", true, false) as Button
		embark.pressed.emit()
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

	# Play the opening encounters using legal slides selected from their previews.
	seed(291)
	main._on_character_chosen("barton")
	var opening_sm: CombatStateMachine = main._combat_screen.combat_sm
	_assert(opening_sm.preview_slide("left").shield > 0 and opening_sm.preview_slide("right").damage > 0, "Opening pair demonstrates opposite outputs")
	for encounter in range(2):
		var defused := 0
		for step in range(100):
			if opening_sm.current_state == CombatStateMachine.State.BATTLE_END:
				break
			var best_score := -1.0
			var chosen := ""
			var chosen_defuses := 0
			for d in ["right", "down", "left", "up"]:
				var forecast := opening_sm.preview_slide(d)
				if not forecast.valid:
					continue
				var bombs := 0
				for merge in forecast.merges:
					if merge.bomb_defused:
						bombs += 1
				var need := maxi(0, opening_sm.enemy.get_projected_attack() - opening_sm.player_shield)
				var score := float(forecast.damage) + 1.45 * mini(need, forecast.shield) + 42 * bombs - float(forecast.blast_damage)
				if score > best_score:
					best_score = score
					chosen = d
					chosen_defuses = bombs
			if chosen.is_empty():
				break
			if chosen_defuses > 0:
				main._combat_screen._on_preview_updated(opening_sm.preview_slide(chosen))
				_assert("拆弹" in main._combat_screen._preview_lbl.text, "Defuse visible before committing slide")
			defused += chosen_defuses
			opening_sm.request_slide(chosen)
		_assert(opening_sm.enemy.current_hp == 0 and RunManager.current_hp > 0, "Legal slide victory: %s turns=%d defused=%d" % [opening_sm.enemy.enemy_id, opening_sm.turn_count, defused])
		if encounter == 1:
			_assert(defused > 0, "Bomber route triggers the defuse counter")
		if encounter == 0:
			# Keep this opening independent of cosmetic RNG consumed in the first fight.
			seed(1)
			main._advance_to_next_node()
	randomize()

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
	main._event_screen._clock_choices.find_children("*", "Button", true, false)[0].pressed.emit()
	_assert(main._event_screen._matrix_choices.visible, "Clock reward opens matrix selection")
	_assert(RunManager.supernova_threshold == 128, "Event compresses Supernova threshold to 128")
	RunManager.supernova_event_override = false
	RunManager.supernova_threshold = 256

	var before_expansion := RunManager.gold
	main._event_screen._matrix_choices.find_children("*", "Button", true, false)[0].pressed.emit()
	_assert(RunManager.active_rows == 4 and RunManager.active_cols == 5 and RunManager.gold == before_expansion, "Free column expansion before Twin Mirror")
	await get_tree().process_frame
	var tm_sm: CombatStateMachine = main._combat_screen.combat_sm
	_assert(tm_sm.enemy.enemy_id == "twin_mirror", "Node 3 loads Twin Mirror Boss")
	var stage := main._combat_screen._enemy_stage
	for sheet in ["red", "blue", "pure", "latch", "impact", "mirror", "gravity"]:
		var atlas := main._vfx_manager._sheets[sheet] as Texture2D
		_assert(atlas != null and atlas.get_width() == 896, "Battle animation sheet loads: " + sheet)
	_assert(tm_sm.enemy.filter_hit(48) == 36, "High-frequency shield caps a normal hit")
	tm_sm._apply_enemy_disruption("TOGGLE_FILTER")
	_assert(tm_sm.enemy.filter_hit(15) == 0 and tm_sm.enemy.filter_hit(16) == 16, "Low-frequency shield has an inclusive 16 damage threshold")
	tm_sm.deal_true_damage_to_enemy(9999, "Nuke P1")
	_assert(main._combat_screen._impact.visible and main._combat_screen._impact_label.text == "裂镜觉醒", "Mirror phase transition displays its cut-in")
	stage.refresh()
	_assert(stage._portrait_tex.texture.resource_path.ends_with("boss_twin_mirror_p2.jpg") and stage._crest_id == "mirror_split", "Mirror portrait and crest change at half health")
	_assert(tm_sm.enemy.phase == 2 and tm_sm.enemy.current_hp == 310, "Twin Mirror 50% lock transitions to P2 at 310 HP")

	main._advance_to_next_node() # Node 4: Black Market Shop
	await get_tree().process_frame
	_assert(main._shop_screen.visible, "Node 4 loads ShopScreen")
	RunManager.add_gold(500)
	main._shop_screen.refresh()
	_assert(main._shop_screen._expand_col_btn.disabled, "Black market recognizes the free column")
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
	stage.refresh()
	_assert(stage._portrait_tex.texture.resource_path.ends_with("boss_gravity_overlord_p2.jpg") and stage._crest_id == "orbit_open", "Gravity portrait and crest change at half health")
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
