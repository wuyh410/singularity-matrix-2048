class_name SoundBank
extends RefCounted
## Pre-bakes the layered sound effects; music is streamed from the soundtracks.

const MIX_RATE: int = 22050

var sfx: Dictionary = {}
var baked: bool = false


func bake_all() -> void:
	if baked:
		return
	baked = true

	for cue in ["merge", "pure", "defuse", "boss_phase", "strike", "charge", "guard", "fracture", "nova_red", "nova_blue"]:
		sfx[cue] = load("res://assets/sfx/%s.wav" % cue)
	sfx["slide"] = _bake_slide_whoosh()
	sfx["laser"] = _bake_laser()
	sfx["hit"] = _bake_impact_hit()
	sfx["shield"] = _bake_shield_up()
	sfx["ice_freeze"] = _bake_ice_freeze()
	sfx["ice_shatter"] = _bake_ice_shatter()
	sfx["annihilate"] = _bake_annihilate()
	sfx["supernova"] = _bake_supernova()
	sfx["rotate_90"] = _bake_rotate_90()
	sfx["ui_click"] = _bake_ui_click()
	sfx["shop_buy"] = _bake_shop_buy()
	sfx["victory"] = _bake_victory()
	sfx["defeat"] = _bake_defeat()


func _make_wav(left: PackedFloat32Array, right: PackedFloat32Array) -> AudioStreamWAV:
	var n: int = left.size()
	var data: PackedByteArray = PackedByteArray()
	data.resize(n * 4)
	for i in range(n):
		var l_s: int = clampi(int(clampf(left[i], -0.96, 0.96) * 32767.0), -32768, 32767)
		var r_s: int = clampi(int(clampf(right[i], -0.96, 0.96) * 32767.0), -32768, 32767)
		var off: int = i * 4
		data[off] = l_s & 0xFF
		data[off + 1] = (l_s >> 8) & 0xFF
		data[off + 2] = r_s & 0xFF
		data[off + 3] = (r_s >> 8) & 0xFF

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = true
	wav.data = data
	return wav


func _bake_slide_whoosh() -> AudioStreamWAV:
	var dur: float = 0.12
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 101
	var lp: float = 0.0
	for i in range(n):
		var p: float = float(i) / float(n)
		var env: float = sin(PI * p) * 0.22
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18 + 0.35 * (1.0 - p))
		l[i] = lp * env
		r[i] = lp * env * 0.92
	return _make_wav(l, r)


func _bake_laser() -> AudioStreamWAV:
	var dur: float = 0.18
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var phase: float = 0.0
	var dt: float = 1.0 / float(MIX_RATE)
	for i in range(n):
		var p: float = float(i) / float(n)
		var f: float = lerpf(980.0, 220.0, p * p)
		phase += TAU * f * dt
		var s: float = (sin(phase) * 0.6 + sin(phase * 2.0) * 0.3) * exp(-p * 4.5) * 0.32
		l[i] = s
		r[i] = s * 0.95
	return _make_wav(l, r)


func _bake_impact_hit() -> AudioStreamWAV:
	var dur: float = 0.20
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 303
	var dt: float = 1.0 / float(MIX_RATE)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) * dt
		var f: float = lerpf(190.0, 48.0, clampf(t / 0.14, 0.0, 1.0))
		phase += TAU * f * dt
		var thump: float = sin(phase) * exp(-t * 16.0) * 0.55
		var crunch: float = rng.randf_range(-1.0, 1.0) * exp(-t * 32.0) * 0.28
		l[i] = thump + crunch
		r[i] = thump - crunch * 0.8
	return _make_wav(l, r)


func _bake_shield_up() -> AudioStreamWAV:
	var dur: float = 0.24
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var dt: float = 1.0 / float(MIX_RATE)
	for i in range(n):
		var t: float = float(i) * dt
		var env: float = exp(-t * 10.0) * minf(1.0, t / 0.01)
		var s: float = (sin(TAU * 392.0 * t) + sin(TAU * 587.33 * t) * 0.7 + sin(TAU * 783.99 * t) * 0.4) * env * 0.20
		l[i] = s
		r[i] = s * 1.05
	return _make_wav(l, r)


func _bake_ice_freeze() -> AudioStreamWAV:
	var dur: float = 0.26
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var dt: float = 1.0 / float(MIX_RATE)
	for i in range(n):
		var t: float = float(i) * dt
		var f: float = lerpf(1800.0, 920.0, t / dur)
		var s: float = sin(TAU * f * t) * exp(-t * 11.0) * 0.26
		l[i] = s
		r[i] = s * 0.9
	return _make_wav(l, r)


func _bake_ice_shatter() -> AudioStreamWAV:
	var dur: float = 0.24
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 404
	var dt: float = 1.0 / float(MIX_RATE)
	for i in range(n):
		var t: float = float(i) * dt
		var glass: float = (sin(TAU * 2400.0 * t) + sin(TAU * 3180.0 * t)) * exp(-t * 18.0) * 0.22
		var crack: float = rng.randf_range(-1.0, 1.0) * exp(-t * 26.0) * 0.28
		l[i] = glass + crack
		r[i] = glass * 0.85 - crack
	return _make_wav(l, r)


func _bake_annihilate() -> AudioStreamWAV:
	var dur: float = 0.36
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var dt: float = 1.0 / float(MIX_RATE)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) * dt
		var p: float = t / dur
		var f: float = lerpf(960.0, 110.0, p)
		phase += TAU * f * dt
		var s: float = (sin(phase) * 0.6 + sin(phase * 1.5) * 0.4) * exp(-t * 7.0) * 0.38
		l[i] = s
		r[i] = s
	return _make_wav(l, r)


func _bake_supernova() -> AudioStreamWAV:
	var dur: float = 0.72
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var dt: float = 1.0 / float(MIX_RATE)
	var sub_phase: float = 0.0
	for i in range(n):
		var t: float = float(i) * dt
		var sub_f: float = lerpf(130.0, 34.0, clampf(t / 0.55, 0.0, 1.0))
		sub_phase += TAU * sub_f * dt
		var sub: float = sin(sub_phase) * exp(-t * 3.4) * 0.52
		var chime: float = (sin(TAU * 523.25 * t) + sin(TAU * 1046.5 * t) * 0.7 + sin(TAU * 1567.98 * t) * 0.5) * exp(-t * 4.5) * 0.22
		l[i] = sub + chime
		r[i] = sub + chime * 0.94
	return _make_wav(l, r)


func _bake_rotate_90() -> AudioStreamWAV:
	var dur: float = 0.34
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var dt: float = 1.0 / float(MIX_RATE)
	var phase: float = 0.0
	for i in range(n):
		var p: float = float(i) / float(n)
		var f: float = lerpf(220.0, 660.0, sin(PI * p * 0.5))
		phase += TAU * f * dt
		var s: float = sin(phase) * sin(PI * p) * 0.30
		l[i] = s * (1.0 - p * 0.4)
		r[i] = s * (0.6 + p * 0.4)
	return _make_wav(l, r)


func _bake_ui_click() -> AudioStreamWAV:
	var dur: float = 0.055
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var dt: float = 1.0 / float(MIX_RATE)
	for i in range(n):
		var t: float = float(i) * dt
		var s: float = sin(TAU * 820.0 * t) * exp(-t * 55.0) * 0.22
		l[i] = s
		r[i] = s
	return _make_wav(l, r)


func _bake_shop_buy() -> AudioStreamWAV:
	var dur: float = 0.22
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var dt: float = 1.0 / float(MIX_RATE)
	for i in range(n):
		var t: float = float(i) * dt
		var f: float = 880.0 if t < 0.08 else 1318.51
		var s: float = sin(TAU * f * t) * exp(-t * 14.0) * 0.28
		l[i] = s
		r[i] = s
	return _make_wav(l, r)


func _bake_victory() -> AudioStreamWAV:
	var dur: float = 0.65
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
	var dt: float = 1.0 / float(MIX_RATE)
	for i in range(n):
		var t: float = float(i) * dt
		var idx: int = mini(3, int(floor(t / 0.11)))
		var s: float = sin(TAU * notes[idx] * t) * exp(-maxf(0.0, t - float(idx) * 0.11) * 7.5) * 0.30
		l[i] = s
		r[i] = s
	return _make_wav(l, r)


func _bake_defeat() -> AudioStreamWAV:
	var dur: float = 0.60
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var dt: float = 1.0 / float(MIX_RATE)
	var phase: float = 0.0
	for i in range(n):
		var p: float = float(i) / float(n)
		var f: float = lerpf(260.0, 62.0, p)
		phase += TAU * f * dt
		var s: float = sin(phase) * (1.0 - p) * 0.34
		l[i] = s
		r[i] = s
	return _make_wav(l, r)
