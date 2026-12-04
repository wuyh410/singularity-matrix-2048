class_name RelicData
extends Resource
## Data-Driven Relic Resource (.tres)

enum Rarity { COMMON, RARE, BOSS, STARTER }

@export var id: String = ""
@export var display_name: String = ""
@export var rarity: Rarity = Rarity.COMMON
@export var owner_class: String = "common" # common | barton | vera | solen
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var hook_event: String = ""
@export var priority: int = 50
@export var params: Dictionary = {}
