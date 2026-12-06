extends Node
## Global Signal Hub & 12-Hook Priority Interceptor Pipeline + VFX Signal Bus

signal action_events_emitted(events: Array)
signal combat_state_changed(new_state: int)
signal drag_preview_updated(preview_data: Dictionary)
signal floating_text_requested(text: String, color: Color, world_hint: String)
signal screen_shake_requested(intensity: float, duration: float)
signal run_state_changed()

# Decoupled VFX Signals consumed by VfxManager
signal vfx_bolt_requested(from_pos: Vector2, to_pos: Vector2, color: Color, power: int, kind: String, hp_loss: int)
signal vfx_shield_requested(from_pos: Vector2, to_pos: Vector2, amount: int)
signal vfx_burst_requested(pos: Vector2, color: Color, count: int, kind: String)
signal battle_accent_requested(kind: String, origin: Vector2, width: float, delay_ms: int, target: Vector2)
signal battle_accents_cleared()
signal vfx_shockwave_requested(screen_pos: Vector2, strength: float)
signal danger_vignette_changed(level: float)

const HOOKS: Array[String] = [
	"on_battle_start",
	"on_can_merge",
	"on_post_slide",
	"on_calc_unit_output",
	"on_calc_step_output",
	"on_pre_enemy_damage",
	"on_tile_destroyed",
	"on_supernova_trigger",
	"on_turn_end_check_extra",
	"on_enemy_attack_after",
	"on_enemy_delay",
	"on_battle_victory",
]

var _pipelines: Dictionary = {}


func _ready() -> void:
	_init_pipelines()


func _init_pipelines() -> void:
	if _pipelines.is_empty():
		for hook_name in HOOKS:
			_pipelines[hook_name] = []


func register_hook(hook_name: String, priority: int, callback: Callable, owner_id: String = "") -> void:
	_init_pipelines()
	if not _pipelines.has(hook_name):
		push_error("EventBus: Unknown hook '%s'" % hook_name)
		return
	var list: Array = _pipelines[hook_name]
	list.append({
		"priority": priority,
		"callback": callback,
		"owner_id": owner_id,
	})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["priority"]) < int(b["priority"])
	)


func unregister_owner(owner_id: String) -> void:
	_init_pipelines()
	for hook_name in _pipelines.keys():
		var list: Array = _pipelines[hook_name]
		var kept: Array = []
		for entry in list:
			if str(entry["owner_id"]) != owner_id:
				kept.append(entry)
		_pipelines[hook_name] = kept


func clear_all_hooks() -> void:
	for hook_name in HOOKS:
		_pipelines[hook_name] = []


func dispatch_pipeline(hook_name: String, ctx: Dictionary) -> Dictionary:
	_init_pipelines()
	if not _pipelines.has(hook_name):
		return ctx
	var list: Array = _pipelines[hook_name]
	for entry in list:
		var cb: Callable = entry["callback"]
		if cb.is_valid():
			cb.call(ctx)
	return ctx
