class_name IconHelper
extends RefCounted
## Centralized Icon Loader for App Icon, 4 Tactical Scrolls, 17 Relic SVGs, & 6 HUD Badges.

const SCROLL_PATHS: Dictionary = {
	"hammer": "res://assets/icons/scroll_hammer.svg",
	"swap": "res://assets/icons/scroll_swap.png",
	"hourglass": "res://assets/icons/scroll_hourglass.svg",
	"phase_unity": "res://assets/icons/scroll_phase_unity.svg",
}

static var _cache: Dictionary = {}


static func get_app_icon() -> Texture2D:
	return _load_cached("res://assets/icons/app_icon.png")


static func get_scroll_icon(scroll_id: String) -> Texture2D:
	var p: String = str(SCROLL_PATHS.get(scroll_id, ""))
	if p == "":
		return null
	return _load_cached(p)


static func get_relic_icon(relic_id: String) -> Texture2D:
	var p: String = "res://assets/icons/relics/%s.svg" % relic_id
	if ResourceLoader.exists(p):
		return _load_cached(p)
	return _load_cached("res://assets/icons/hud/hud_nova.svg")


static func get_hud_icon(hud_name: String) -> Texture2D:
	var p: String = "res://assets/icons/hud/hud_%s.svg" % hud_name
	return _load_cached(p)


static func _load_cached(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		if tex != null:
			_cache[path] = tex
			return tex
	return null
