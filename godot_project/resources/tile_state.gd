class_name TileState
extends Resource
## Pure Data Model for a Single 5x5 Matrix Tile (v2.1 Red/Blue Impact Rules)

@export var id: int = 0
@export var val: int = 2
## "red" (Attack) | "blue" (Shield) | "neutral" (Holo/Prism/Aegis) | "void" (Antimatter/Bomb/Stone)
@export var color_type: String = "red"
@export var is_aegis: bool = false      # Barton: 70% Atk + 70% Shield on any collision
@export var is_anvil: bool = false      # Barton: Immovable bumper + cross shockwave
@export var is_prism: bool = false      # Vera: Wildcard merge with any positive <= 32, pure +20%
@export var is_holo: bool = false       # Vera: Temporary tile, excluded from deadlock, pure +20%
@export var holo_turns: int = 0
@export var is_flask: bool = false      # Solen: Poison on merge, 2.5x AoE on timeout
@export var flask_turns: int = 0
@export var is_crit: bool = false       # 2x output multiplier on next merge
@export var frozen_turns: int = 0
@export var ice_hp: int = 0             # Cracks on 2 bumps or adjacent merges
@export var is_bomb: bool = false
@export var bomb_turns: int = 0
@export var is_stone: bool = false
@export var gravity_turns: int = 0      # Final Boss P2 gravity well stay counter


func duplicate_state() -> TileState:
	var copy: TileState = TileState.new()
	copy.id = id
	copy.val = val
	copy.color_type = color_type
	copy.is_aegis = is_aegis
	copy.is_anvil = is_anvil
	copy.is_prism = is_prism
	copy.is_holo = is_holo
	copy.holo_turns = holo_turns
	copy.is_flask = is_flask
	copy.flask_turns = flask_turns
	copy.is_crit = is_crit
	copy.frozen_turns = frozen_turns
	copy.ice_hp = ice_hp
	copy.is_bomb = is_bomb
	copy.bomb_turns = bomb_turns
	copy.is_stone = is_stone
	copy.gravity_turns = gravity_turns
	return copy


func is_positive_regular() -> bool:
	return val > 0 and not is_bomb and not is_stone
