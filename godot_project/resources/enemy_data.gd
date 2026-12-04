class_name EnemyData
extends Resource
## Data-Driven Enemy / Elite / Boss Resource (.tres)

@export var id: String = ""
@export var display_name: String = ""
@export var act: int = 1
@export var max_hp: int = 80
@export var is_boss: bool = false
@export var phase_lock_ratio: float = 0.5
@export var gold_reward: int = 20
@export var intents: Array = []
