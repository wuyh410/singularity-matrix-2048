extends Node
## Pre-Baked Polyphonic Audio Engine (2 Looping Synthwave BGMs + 12-Voice SFX Pool + Toggle API)

var bank: SoundBank = SoundBank.new()
var bgm_enabled: bool = true
var sfx_enabled: bool = true

var _bgm_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _current_bgm_mode: String = ""
var _headless: bool = false


func _ready() -> void:
	_headless = (DisplayServer.get_name() == "headless")
	bank.bake_all()

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -11.0
	add_child(_bgm_player)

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
	if _bgm_player != null:
		if bgm_enabled:
			if _current_bgm_mode != "" and not _headless:
				_bgm_player.play()
		else:
			_bgm_player.stop()
	return bgm_enabled


func toggle_sfx() -> bool:
	sfx_enabled = not sfx_enabled
	return sfx_enabled


func play_bgm(mode: String) -> void:
	if mode == _current_bgm_mode:
		return
	_current_bgm_mode = mode
	if _headless or _bgm_player == null:
		return

	var target_stream: AudioStreamWAV = bank.bgm_lobby if mode == "lobby" else bank.bgm_combat
	var target_pitch: float = 1.07 if mode == "boss_p2" else 1.0
	_bgm_player.pitch_scale = target_pitch

	if _bgm_player.stream != target_stream:
		_bgm_player.stream = target_stream
	if bgm_enabled and not _bgm_player.playing:
		_bgm_player.play()


func _play_sfx(key: String, pitch_jitter: float = 0.0, vol_offset_db: float = 0.0) -> void:
	if _headless or not sfx_enabled or _sfx_pool.is_empty():
		return
	var stream: AudioStreamWAV = bank.sfx.get(key, null)
	if stream == null:
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	p.stream = stream
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.volume_db = -5.0 + vol_offset_db
	p.play()


func play_slide() -> void:
	_play_sfx("slide", 0.05, -3.0)


func play_merge(combo_idx: int, is_pure: bool = false) -> void:
	var idx: int = clampi(combo_idx, 0, 7)
	_play_sfx("merge_%d" % idx, 0.03, 0.0)
	if is_pure:
		_play_sfx("pure_chime", 0.02, -2.0)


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
	_play_sfx("boss_phase", 0.0, 2.0)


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
