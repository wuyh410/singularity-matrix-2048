class_name SoundBank
extends RefCounted
## Pre-bakes 16-bit Stereo AudioStreamWAV assets in memory:
## - 2 seamless looping Synthwave BGM tracks (Lobby & Combat)
## - 15+ layered SFX (FM bells, sub thumps, filtered noise bursts, stereo reverb tails)

const MIX_RATE: int = 22050
const PENTATONIC: Array[float] = [261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 587.33, 659.25]

var bgm_lobby: AudioStreamWAV
var bgm_combat: AudioStreamWAV
var sfx: Dictionary = {}
var baked: bool = false


func bake_all() -> void:
	if baked:
		return
	baked = true
	bgm_lobby = _bake_bgm_lobby()
	bgm_combat = _bake_bgm_combat()

	for i in range(8):
		sfx["merge_%d" % i] = _bake_merge_bell(PENTATONIC[i], false)
	sfx["pure_chime"] = _bake_merge_bell(659.25, true)
	sfx["slide"] = _bake_slide_whoosh()
	sfx["laser"] = _bake_laser()
	sfx["hit"] = _bake_impact_hit()
	sfx["shield"] = _bake_shield_up()
	sfx["ice_freeze"] = _bake_ice_freeze()
	sfx["ice_shatter"] = _bake_ice_shatter()
	sfx["annihilate"] = _bake_annihilate()
	sfx["supernova"] = _bake_supernova()
	sfx["boss_phase"] = _bake_boss_phase()
	sfx["rotate_90"] = _bake_rotate_90()
	sfx["ui_click"] = _bake_ui_click()
	sfx["shop_buy"] = _bake_shop_buy()
	sfx["victory"] = _bake_victory()
	sfx["defeat"] = _bake_defeat()


func _make_wav(left: PackedFloat32Array, right: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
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
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav


func _bake_bgm_lobby() -> AudioStreamWAV:
	# 8.0s seamless loop: warm D-minor dark synth pad + gentle cyber pluck arp
	var dur: float = 8.0
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)

	var chords: Array = [
		[146.83, 220.00, 261.63, 329.63], # Dm9
		[116.54, 174.61, 220.00, 293.66], # Bbmaj7
		[130.81, 196.00, 246.94, 293.66], # C6/9
		[110.00, 164.81, 196.00, 261.63], # Am7
	]
	var arp_freqs: Array[float] = [293.66, 349.23, 440.00, 523.25, 440.00, 349.23, 329.63, 261.63]
	var dt: float = 1.0 / float(MIX_RATE)

	for i in range(n):
		var t: float = float(i) * dt
		var chord_idx: int = int(floor(t / 2.0)) % 4
		var c: Array = chords[chord_idx]
		var chord_t: float = fmod(t, 2.0)
		var pad_env: float = sin(PI * clampf(chord_t / 2.0, 0.0, 1.0)) * 0.55 + 0.45

		var pad_l: float = 0.0
		var pad_r: float = 0.0
		for f_idx in range(c.size()):
			var f: float = float(c[f_idx])
			# Slight stereo detune for lush cyber pad
			pad_l += sin(TAU * f * t) * 0.075
			pad_r += sin(TAU * (f * 1.003) * t) * 0.075
		pad_l *= pad_env
		pad_r *= pad_env

		# Pluck arpeggio every 0.25s
		var step_t: float = fmod(t, 0.25)
		var step_idx: int = int(floor(t / 0.25)) % arp_freqs.size()
		var af: float = arp_freqs[step_idx]
		var pluck_env: float = exp(-step_t * 9.5) * 0.11
		var pluck: float = (sin(TAU * af * t + 0.6 * sin(TAU * af * 2.0 * t))) * pluck_env
		var pan: float = 0.5 + 0.35 * sin(float(step_idx) * 1.1)

		l[i] = pad_l + pluck * (1.0 - pan * 0.5)
		r[i] = pad_r + pluck * (0.5 + pan * 0.5)

	return _make_wav(l, r, true)


func _bake_bgm_combat() -> AudioStreamWAV:
	# 8.27586s (~116 BPM, 16 beats) driving dark synthwave combat loop
	var beat: float = 60.0 / 116.0
	var dur: float = beat * 16.0
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)

	var bass_notes: Array[float] = [73.42, 73.42, 87.31, 65.41] # D2, D2, F2, C2 (4 beats each)
	var lead_notes: Array[float] = [293.66, 349.23, 440.00, 392.00, 523.25, 440.00, 349.23, 329.63]
	var dt: float = 1.0 / float(MIX_RATE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2048

	for i in range(n):
		var t: float = float(i) * dt
		var b_pos: float = fmod(t, beat)
		var beat_idx: int = int(floor(t / beat)) % 16
		var eighth_t: float = fmod(t, beat * 0.5)
		var sixteenth_idx: int = int(floor(t / (beat * 0.25))) % 8

		# Kick on every beat (punchy sub drop)
		var kick_f: float = lerpf(135.0, 44.0, clampf(b_pos / 0.14, 0.0, 1.0))
		var kick: float = sin(TAU * kick_f * b_pos) * exp(-b_pos * 18.0) * 0.34

		# Crisp snare/hat on off-beats
		var hat: float = rng.randf_range(-1.0, 1.0) * exp(-eighth_t * 36.0) * 0.08
		var snare: float = 0.0
		if beat_idx % 2 == 1 and b_pos < 0.16:
			snare = rng.randf_range(-1.0, 1.0) * exp(-b_pos * 22.0) * 0.16

		# Driving 8th-note synthwave bass
		var bf: float = bass_notes[int(floor(float(beat_idx) / 4.0)) % 4]
		var saw_b: float = 2.0 * fmod(bf * t, 1.0) - 1.0
		var bass: float = (sin(TAU * bf * t) * 0.65 + saw_b * 0.35) * exp(-eighth_t * 6.5) * 0.24

		# Tension 16th-note cyber arp
		var lf: float = lead_notes[sixteenth_idx]
		var s16_t: float = fmod(t, beat * 0.25)
		var arp: float = sin(TAU * lf * t + 0.9 * sin(TAU * lf * 2.0 * t)) * exp(-s16_t * 14.0) * 0.13

		l[i] = kick + bass + hat * 0.8 + snare + arp * 0.85
		r[i] = kick + bass + hat * 1.1 + snare + arp * 1.15

	return _make_wav(l, r, true)


func _bake_merge_bell(freq: float, is_pure: bool) -> AudioStreamWAV:
	var dur: float = 0.28 if is_pure else 0.22
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var dt: float = 1.0 / float(MIX_RATE)
	for i in range(n):
		var t: float = float(i) * dt
		var env: float = exp(-t * 13.0) * minf(1.0, t / 0.005)
		var sub: float = sin(TAU * (freq * 0.5) * t) * exp(-t * 22.0) * 0.25
		var bell_l: float = sin(TAU * freq * t + 0.8 * exp(-t * 18.0) * sin(TAU * freq * 2.0 * t)) * env * 0.42
		var bell_r: float = sin(TAU * (freq * 1.004) * t + 0.8 * exp(-t * 18.0) * sin(TAU * freq * 2.0 * t)) * env * 0.42
		if is_pure:
			var shimmer: float = sin(TAU * freq * 2.0 * t) * exp(-t * 9.0) * 0.22
			bell_l += shimmer
			bell_r += shimmer * 0.9
		l[i] = sub + bell_l
		r[i] = sub + bell_r
	return _make_wav(l, r)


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


func _bake_boss_phase() -> AudioStreamWAV:
	var dur: float = 0.55
	var n: int = int(dur * float(MIX_RATE))
	var l: PackedFloat32Array = PackedFloat32Array()
	var r: PackedFloat32Array = PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var dt: float = 1.0 / float(MIX_RATE)
	for i in range(n):
		var t: float = float(i) * dt
		var s: float = (sin(TAU * 92.5 * t) * 0.5 + sin(TAU * 138.59 * t) * 0.35 + sin(TAU * 277.18 * t) * 0.2) * exp(-t * 4.2) * 0.45
		l[i] = s
		r[i] = s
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
