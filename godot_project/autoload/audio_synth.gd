extends Node
## Two music players crossfade the score independently of the sound effects.

var bank: SoundBank = SoundBank.new()
var bgm_enabled: bool = true
var sfx_enabled: bool = true

const MERGE_STEPS := [0, 3, 7, 12]
const MUSIC_LEVEL := 0.44
const TRACKS := {
	"lobby": "res://assets/music/lobby.ogg",
	"combat": "res://assets/music/combat.ogg",
	"boss": "res://assets/music/boss.ogg",
	"boss_p2": "res://assets/music/boss_p2.ogg",
}
var _music_players: Array[AudioStreamPlayer] = []
var _music_index := 0
var _fade: Tween
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _current_bgm_mode: String = ""
var _headless: bool = false


func _ready() -> void:
	_headless = (DisplayServer.get_name() == "headless")
	bank.bake_all()

	for i in range(2):
		var player := AudioStreamPlayer.new()
		player.volume_linear = 0.0
		add_child(player)
		_music_players.append(player)

	for _i in range(12):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.volume_db = -5.0
		add_child(p)
		_sfx_pool.append(p)


func is_bgm_enabled() -> bool:
	return bgm_enabled


func is_sfx_enabled() -> bool:
	return sfx_enabled


func toggle_bgm() -> bool:
	bgm_enabled = not bgm_enabled
	if _fade:
		_fade.kill()
	if bgm_enabled and _current_bgm_mode != "":
		_start_music(_current_bgm_mode)
	else:
		for player in _music_players:
			player.stop()
	return bgm_enabled


func toggle_sfx() -> bool:
	sfx_enabled = not sfx_enabled
	return sfx_enabled


func play_bgm(mode: String) -> void:
	if mode == _current_bgm_mode:
		return
	_current_bgm_mode = mode
	if bgm_enabled:
		_start_music(mode)


func _start_music(mode: String) -> void:
	if _headless:
		return
	if _fade:
		_fade.kill()
	var previous := _music_players[_music_index]
	_music_index = 1 - _music_index
	var next := _music_players[_music_index]
	next.stream = load(TRACKS[mode])
	next.volume_linear = 0.0
	next.play()
	_fade = create_tween().set_parallel()
	_fade.tween_property(previous, "volume_linear", 0.0, 0.38)
	_fade.tween_property(next, "volume_linear", MUSIC_LEVEL, 0.38)
	_fade.chain().tween_callback(previous.stop)


func _play_sfx(key: String, pitch_jitter: float = 0.0, vol_offset_db: float = 0.0, pitch: float = 1.0) -> void:
	if _headless or not sfx_enabled or _sfx_pool.is_empty():
		return
	var stream: AudioStreamWAV = bank.sfx.get(key, null)
	if stream == null:
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	p.stream = stream
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else pitch
	p.volume_db = -5.0 + vol_offset_db
	p.play()


func play_slide() -> void:
	_play_sfx("slide", 0.05, -3.0)


func play_merge(combo_idx: int, is_pure: bool = false) -> void:
	if not sfx_enabled or _headless or combo_idx >= MERGE_STEPS.size():
		return
	if combo_idx > 0:
		await get_tree().create_timer(0.045 * combo_idx).timeout
	var pitch := pow(2.0, float(MERGE_STEPS[combo_idx]) / 12.0)
	_play_sfx("pure" if is_pure else "merge", 0.0, linear_to_db(pow(0.85, combo_idx)), pitch)


func play_contact(cue: String) -> void:
	_play_sfx(cue)


func play_defuse() -> void:
	_play_sfx("defuse")


func play_laser() -> void:
	_play_sfx("laser", 0.05, -2.0)


func play_hit() -> void:
	_play_sfx("hit", 0.06, 1.0)


func play_shield() -> void:
	_play_sfx("shield", 0.03, -1.0)


func play_ice_freeze() -> void:
	_play_sfx("ice_freeze", 0.03, -1.0)


func play_ice_shatter() -> void:
	_play_sfx("ice_shatter", 0.05, 0.0)


func play_annihilate() -> void:
	_play_sfx("annihilate", 0.02, 1.0)


func play_supernova() -> void:
	_play_sfx("supernova", 0.0, 2.5)


func play_boss_phase() -> void:
	_play_sfx("boss_phase")


func play_rotate_90() -> void:
	_play_sfx("rotate_90", 0.0, 0.5)


func play_ui_click() -> void:
	_play_sfx("ui_click", 0.04, -2.0)


func play_shop_buy() -> void:
	_play_sfx("shop_buy", 0.0, 0.0)


func play_victory() -> void:
	_play_sfx("victory", 0.0, 1.0)


func play_defeat() -> void:
	_play_sfx("defeat", 0.0, 1.0)
