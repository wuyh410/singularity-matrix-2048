class_name RelicRuntime
extends RefCounted
## Registers & executes character starter passives + owned relics on EventBus 12-hook pipeline.

const OWNER_ID: String = "relic_runtime"

var combat_ref: Node = null
var detachment_stacks: int = 0
var barton_carry_shield_bonus: int = 0
var vera_alt_counter: int = 0
var solen_flask_charge: int = 0
var quantum_cooldown: int = 0


func bind_battle(combat_node: Node) -> void:
	unbind_battle()
	combat_ref = combat_node
	detachment_stacks = 0
	barton_carry_shield_bonus = 0
	vera_alt_counter = 0
	solen_flask_charge = 0
	quantum_cooldown = 0

	# Register character starter passive
	match RunManager.character_id:
		"barton":
			_register_barton_passive()
		"vera":
			_register_vera_passive()
		"solen":
			_register_solen_passive()

	# Register owned common & class relics
	for rid in RunManager.owned_relic_ids:
		_register_relic(str(rid))


func unbind_battle() -> void:
	EventBus.unregister_owner(OWNER_ID)
	combat_ref = null


# --- Character Starter Passives ---

func _register_barton_passive() -> void:
	# 重锤惯性: Long-axis slide >= N-1 gets +40%; leftover shield up to 15 adds 50% to next red attack
	EventBus.register_hook("on_calc_unit_output", 30, func(ctx: Dictionary) -> void:
		var m: Dictionary = ctx["merge"]
		var req_dist: int = int(ctx.get("long_axis", 4)) - 1
		if int(m.get("dist", 0)) >= req_dist:
			ctx["unit_mult"] = float(ctx["unit_mult"]) * 1.4
	, OWNER_ID)

	EventBus.register_hook("on_calc_step_output", 40, func(ctx: Dictionary) -> void:
		if bool(ctx.get("has_red", false)) and barton_carry_shield_bonus > 0:
			ctx["bonus_flat_dmg"] = int(ctx["bonus_flat_dmg"]) + barton_carry_shield_bonus
			if not bool(ctx.get("dry_run", false)):
				EventBus.floating_text_requested.emit("重锤余盾 +%d!" % barton_carry_shield_bonus, Color("#F59E0B"), "player")
				barton_carry_shield_bonus = 0
	, OWNER_ID)

	EventBus.register_hook("on_enemy_attack_after", 40, func(ctx: Dictionary) -> void:
		var leftover: int = int(ctx.get("leftover_shield", 0))
		if leftover > 0:
			var kept: int = mini(leftover, 15)
			ctx["shield_to_keep"] = maxi(int(ctx.get("shield_to_keep", 0)), kept)
			barton_carry_shield_bonus = maxi(1, roundi(float(kept) * 0.5))
	, OWNER_ID)


func _register_vera_passive() -> void:
	# 相位残影: Alternating Red/Blue or dual-color step spawns Holo 2 (2 turns); every 3 alternations delays enemy +1
	EventBus.register_hook("on_post_slide", 40, func(ctx: Dictionary) -> void:
		if bool(ctx.get("dry_run", false)) or combat_ref == null:
			return
		var has_red: bool = bool(ctx.get("has_red", false))
		var has_blue: bool = bool(ctx.get("has_blue", false))
		var last_aff: String = str(ctx.get("last_step_affinity", ""))
		var alternated: bool = (has_red and has_blue) or (has_red and last_aff == "blue") or (has_blue and last_aff == "red")
		if alternated:
			combat_ref.spawn_holo_tile(2, 2)
			vera_alt_counter += 1
			if vera_alt_counter >= 3:
				vera_alt_counter = 0
				combat_ref.delay_enemy(1, "相位残影 倒计时+1")
	, OWNER_ID)


func _register_solen_passive() -> void:
	# 等价烧瓶: Any destroyed/annihilated tile heals 2 HP & adds +1 charge (max 5)
	EventBus.register_hook("on_tile_destroyed", 20, func(ctx: Dictionary) -> void:
		if combat_ref == null:
			return
		var count: int = int(ctx.get("count", 1))
		for _i in range(count):
			var before_hp: int = RunManager.current_hp
			var healed: int = RunManager.heal(2)
			var overheal: int = 2 - healed
			if overheal > 0 and RunManager.has_relic("blood_distiller") and before_hp >= RunManager.max_hp:
				combat_ref.gain_player_shield(overheal * 3)
				combat_ref.deal_true_damage_to_enemy(overheal * 3, "鲜血蒸馏")
			solen_flask_charge = mini(5, solen_flask_charge + 1)
	, OWNER_ID)


# --- Owned Relics ---

func _register_relic(rid: String) -> void:
	match rid:
		"twin_dice":
			EventBus.register_hook("on_calc_step_output", 45, func(ctx: Dictionary) -> void:
				if int(ctx.get("merge_count", 0)) >= 2:
					ctx["bonus_flat_shd"] = int(ctx["bonus_flat_shd"]) + 6
			, OWNER_ID)

		"combo_metronome":
			EventBus.register_hook("on_calc_step_output", 20, func(ctx: Dictionary) -> void:
				var n: int = int(ctx.get("merge_count", 0))
				if n >= 2:
					ctx["combo_mult"] = pow(1.4, float(mini(n - 1, 4)))
			, OWNER_ID)

		"bipolar_resonance":
			EventBus.register_hook("on_calc_step_output", 50, func(ctx: Dictionary) -> void:
				var has_red: bool = bool(ctx.get("has_red", false))
				var has_blue: bool = bool(ctx.get("has_blue", false))
				var last_aff: String = str(ctx.get("last_step_affinity", ""))
				var trigger: bool = (has_red and has_blue) or (has_red and last_aff == "blue") or (has_blue and last_aff == "red")
				if trigger:
					ctx["ind_mult_dmg"] = float(ctx["ind_mult_dmg"]) * 2.0
					ctx["ind_mult_shd"] = float(ctx["ind_mult_shd"]) * 2.0
					if not bool(ctx.get("dry_run", false)):
						EventBus.floating_text_requested.emit("双极共振 ×2!", Color("#FF4D4F"), "board")
			, OWNER_ID)

		"overload_scavenger":
			EventBus.register_hook("on_post_slide", 60, func(ctx: Dictionary) -> void:
				if bool(ctx.get("dry_run", false)) or combat_ref == null:
					return
				if int(ctx.get("merge_count", 0)) <= 0:
					return
				var total_cells: int = RunManager.active_rows * RunManager.active_cols
				var empty_cnt: int = int(ctx.get("empty_count", 16))
				if float(empty_cnt) / float(total_cells) <= 0.21:
					combat_ref.deal_true_damage_to_enemy(15, "清道夫飞弹")
					combat_ref.destroy_random_value_tile(2)
			, OWNER_ID)

		"detachment_blade":
			EventBus.register_hook("on_tile_destroyed", 30, func(ctx: Dictionary) -> void:
				detachment_stacks += int(ctx.get("count", 1))
			, OWNER_ID)

		"phoenix_ash":
			EventBus.register_hook("on_tile_destroyed", 50, func(ctx: Dictionary) -> void:
				if combat_ref == null:
					return
				var destroyed_val: int = int(ctx.get("val", 0))
				var cell: Vector2i = ctx.get("cell", Vector2i(-1, -1))
				var ctype: String = str(ctx.get("color_type", "red"))
				if destroyed_val >= 4 and cell.x >= 0 and not bool(ctx.get("is_phoenix_spawn", false)):
					var new_val: int = maxi(2, int(floor(float(destroyed_val) / 4.0)))
					combat_ref.spawn_phoenix_tile(cell, new_val, ctype)
			, OWNER_ID)

		"absolute_zero_core":
			EventBus.register_hook("on_calc_step_output", 35, func(ctx: Dictionary) -> void:
				var obs: int = int(ctx.get("obstacle_count", 0))
				if obs > 0:
					ctx["add_mult_dmg"] = float(ctx["add_mult_dmg"]) + 0.25 * float(obs)
					ctx["add_mult_shd"] = float(ctx["add_mult_shd"]) + 0.50 * float(obs)
			, OWNER_ID)

		"equivalent_scale":
			EventBus.register_hook("on_enemy_attack_after", 60, func(ctx: Dictionary) -> void:
				var leftover: int = int(ctx.get("leftover_shield", 0))
				if leftover > 0 and combat_ref != null:
					combat_ref.deal_true_damage_to_enemy(leftover, "等价天平反击")
			, OWNER_ID)

		"counter_takeover":
			EventBus.register_hook("on_calc_unit_output", 35, func(ctx: Dictionary) -> void:
				var m: Dictionary = ctx["merge"]
				if bool(m.get("is_cross_override", false)):
					ctx["unit_mult"] = float(ctx["unit_mult"]) * 1.35
			, OWNER_ID)

		"pure_domain":
			EventBus.register_hook("on_calc_step_output", 42, func(ctx: Dictionary) -> void:
				if float(ctx.get("red_ratio", 0.0)) >= 0.65:
					ctx["add_mult_dmg"] = float(ctx["add_mult_dmg"]) + 0.30
				if float(ctx.get("blue_ratio", 0.0)) >= 0.65:
					ctx["add_mult_shd"] = float(ctx["add_mult_shd"]) + 0.30
			, OWNER_ID)

		"prism_assimilate":
			EventBus.register_hook("on_post_slide", 55, func(ctx: Dictionary) -> void:
				if bool(ctx.get("dry_run", false)) or combat_ref == null:
					return
				var merges: Array = ctx.get("merges", [])
				for m in merges:
					if bool(m.get("is_pure_color", false)):
						var cell: Vector2i = m.get("cell", Vector2i(-1, -1))
						var out_c: String = str(m.get("output_color", "red"))
						combat_ref.assimilate_adjacent_tile(cell, out_c)
			, OWNER_ID)

		"quantum_entanglement":
			EventBus.register_hook("on_turn_end_check_extra", 50, func(ctx: Dictionary) -> void:
				if quantum_cooldown > 0:
					quantum_cooldown -= 1
					return
				if int(ctx.get("merge_count", 0)) >= 3:
					ctx["grant_extra_turn"] = true
					quantum_cooldown = 2
					EventBus.floating_text_requested.emit("量子纠缠: 免费追加步!", Color("#00E5FF"), "board")
			, OWNER_ID)

		"masterwork_anvil":
			EventBus.register_hook("on_battle_start", 30, func(_ctx: Dictionary) -> void:
				if combat_ref != null:
					combat_ref.spawn_anvil_tile(4)
			, OWNER_ID)

		"chrono_rebound":
			EventBus.register_hook("on_enemy_delay", 30, func(ctx: Dictionary) -> void:
				if combat_ref != null:
					var delta_steps: int = int(ctx.get("delta_steps", 1))
					combat_ref.deal_true_damage_to_enemy(14 * delta_steps, "时空折返")
					combat_ref.gain_player_shield(10 * delta_steps)
			, OWNER_ID)
