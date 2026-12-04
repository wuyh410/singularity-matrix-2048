class_name VfxManager
extends Control
## Full-screen 60fps VFX Canvas: Homing Bézier Attack Bolts, Cyan Shield Arcs,
## Pooled Particle Bursts (Merge/Pure/Ice/Antimatter/Supernova), & Post-FX Shader Driver.

var _bolts: Array = []
var _particles: Array = []
var _rings: Array = []
var _screen_fx_rect: ColorRect = null
var _screen_fx_mat: ShaderMaterial = null
var _shock_t: float = 1.0
var _shock_active: bool = false
var _danger_level: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.vfx_bolt_requested.connect(spawn_attack_bolt)
	EventBus.vfx_shield_requested.connect(spawn_shield_arc)
	EventBus.vfx_burst_requested.connect(spawn_burst)
	EventBus.vfx_shockwave_requested.connect(trigger_shockwave)
	EventBus.danger_vignette_changed.connect(set_danger_vignette)


func bind_screen_fx(mat: ShaderMaterial, rect: ColorRect = null) -> void:
	_screen_fx_mat = mat
	_screen_fx_rect = rect
	_sync_screen_fx_visibility()


func _sync_screen_fx_visibility() -> void:
	if _screen_fx_rect != null:
		_screen_fx_rect.visible = (_shock_active or _danger_level > 0.01)


func set_danger_vignette(level: float) -> void:
	_danger_level = clampf(level, 0.0, 1.0)
	if _screen_fx_mat != null:
		_screen_fx_mat.set_shader_parameter("danger_vignette", _danger_level)
	_sync_screen_fx_visibility()


func trigger_shockwave(screen_pos: Vector2, strength: float = 0.045) -> void:
	if _screen_fx_mat == null:
		return
	var vp_size: Vector2 = get_viewport_rect().size
	var uv: Vector2 = Vector2(0.5, 0.5)
	if vp_size.x > 1.0 and vp_size.y > 1.0:
		uv = Vector2(screen_pos.x / vp_size.x, screen_pos.y / vp_size.y)
	_screen_fx_mat.set_shader_parameter("shock_center", uv)
	_screen_fx_mat.set_shader_parameter("shock_strength", strength)
	_screen_fx_mat.set_shader_parameter("shock_time", 0.0)
	_shock_t = 0.0
	_shock_active = true
	_sync_screen_fx_visibility()


func spawn_attack_bolt(from_pos: Vector2, to_pos: Vector2, color: Color, power: int = 8) -> void:
	var mid: Vector2 = (from_pos + to_pos) * 0.5 + Vector2(randf_range(-90.0, 90.0), randf_range(-40.0, 40.0))
	_bolts.append({
		"p0": from_pos,
		"p1": mid,
		"p2": to_pos,
		"t": 0.0,
		"dur": 0.24,
		"color": color,
		"kind": "bolt",
		"trail": [],
		"size": clampf(4.0 + float(power) * 0.03, 4.5, 9.5),
	})
	AudioSynth.play_laser()
	queue_redraw()


func spawn_shield_arc(from_pos: Vector2, to_pos: Vector2, _amount: int = 8) -> void:
	var mid: Vector2 = (from_pos + to_pos) * 0.5 + Vector2(randf_range(-70.0, 70.0), 30.0)
	_bolts.append({
		"p0": from_pos,
		"p1": mid,
		"p2": to_pos,
		"t": 0.0,
		"dur": 0.26,
		"color": UiTheme.SHD_CYAN,
		"kind": "shield",
		"trail": [],
		"size": 5.5,
	})
	queue_redraw()


func spawn_burst(pos: Vector2, color: Color, count: int = 16, kind: String = "merge") -> void:
	if kind == "supernova":
		_rings.append({"pos": pos, "r": 12.0, "max_r": 420.0, "t": 0.0, "dur": 0.62, "color": color, "width": 8.0})
		_rings.append({"pos": pos, "r": 6.0, "max_r": 260.0, "t": 0.0, "dur": 0.45, "color": Color.WHITE, "width": 4.0})
	elif kind == "annihilate" or kind == "pure":
		_rings.append({"pos": pos, "r": 8.0, "max_r": 76.0, "t": 0.0, "dur": 0.28, "color": color, "width": 3.5})

	for _i in range(count):
		var ang: float = randf_range(0.0, TAU)
		var spd: float = randf_range(90.0, 260.0)
		if kind == "supernova":
			spd = randf_range(160.0, 520.0)
		elif kind == "ice":
			spd = randf_range(110.0, 280.0)
		_particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"t": 0.0,
			"dur": randf_range(0.28, 0.58) if kind != "supernova" else randf_range(0.45, 0.85),
			"color": color if randf() > 0.22 else Color.WHITE,
			"size": randf_range(2.5, 5.5) if kind != "supernova" else randf_range(3.5, 8.0),
			"drag": 0.92,
		})
	queue_redraw()


func _process(delta: float) -> void:
	var dirty: bool = false

	if _shock_active and _screen_fx_mat != null:
		_shock_t += delta / 0.52
		if _shock_t >= 1.0:
			_shock_active = false
			_screen_fx_mat.set_shader_parameter("shock_time", 1.0)
			_screen_fx_mat.set_shader_parameter("shock_strength", 0.0)
			_sync_screen_fx_visibility()
		else:
			_screen_fx_mat.set_shader_parameter("shock_time", _shock_t)

	for i in range(_bolts.size() - 1, -1, -1):
		dirty = true
		var b: Dictionary = _bolts[i]
		b["t"] = float(b["t"]) + delta / float(b["dur"])
		var t: float = clampf(float(b["t"]), 0.0, 1.0)
		var p0: Vector2 = b["p0"]
		var p1: Vector2 = b["p1"]
		var p2: Vector2 = b["p2"]
		var one_m: float = 1.0 - t
		var pos: Vector2 = (one_m * one_m) * p0 + (2.0 * one_m * t) * p1 + (t * t) * p2
		var trail: Array = b["trail"]
		trail.append(pos)
		if trail.size() > 8:
			trail.pop_front()
		if t >= 1.0:
			var col: Color = b["color"]
			if str(b["kind"]) == "bolt":
				spawn_burst(p2, col, 12, "merge")
				AudioSynth.play_hit()
			else:
				_rings.append({"pos": p2, "r": 6.0, "max_r": 46.0, "t": 0.0, "dur": 0.25, "color": UiTheme.SHD_CYAN, "width": 3.0})
			_bolts.remove_at(i)

	for i in range(_particles.size() - 1, -1, -1):
		dirty = true
		var pt: Dictionary = _particles[i]
		pt["t"] = float(pt["t"]) + delta / float(pt["dur"])
		if float(pt["t"]) >= 1.0:
			_particles.remove_at(i)
			continue
		var vel: Vector2 = pt["vel"]
		pt["pos"] = pt["pos"] + vel * delta
		pt["vel"] = vel * pow(float(pt["drag"]), delta * 60.0)

	for i in range(_rings.size() - 1, -1, -1):
		dirty = true
		var rg: Dictionary = _rings[i]
		rg["t"] = float(rg["t"]) + delta / float(rg["dur"])
		if float(rg["t"]) >= 1.0:
			_rings.remove_at(i)

	if dirty:
		queue_redraw()


func _draw() -> void:
	# 1. Expanding Rings
	for rg in _rings:
		var t: float = float(rg["t"])
		var alpha: float = 1.0 - t
		var rad: float = lerpf(float(rg["r"]), float(rg["max_r"]), 1.0 - pow(1.0 - t, 2.0))
		var col: Color = rg["color"]
		draw_arc(rg["pos"], rad, 0.0, TAU, 40, Color(col.r, col.g, col.b, alpha * 0.9), float(rg["width"]) * alpha + 1.0, true)

	# 2. Homing Bolts & Trails
	for b in _bolts:
		var trail: Array = b["trail"]
		var col: Color = b["color"]
		var sz: float = float(b["size"])
		for j in range(trail.size()):
			var frac: float = float(j + 1) / float(trail.size())
			draw_circle(trail[j], sz * frac * 0.75, Color(col.r, col.g, col.b, frac * 0.65))
		if not trail.is_empty():
			var head: Vector2 = trail[trail.size() - 1]
			draw_circle(head, sz * 1.4, Color(col.r, col.g, col.b, 0.35))
			draw_circle(head, sz * 0.85, Color.WHITE)

	# 3. Particle Shards
	for pt in _particles:
		var t: float = float(pt["t"])
		var alpha: float = 1.0 - t * t
		var col: Color = pt["color"]
		var sz: float = float(pt["size"]) * (1.0 - t * 0.5)
		draw_circle(pt["pos"], sz, Color(col.r, col.g, col.b, alpha))
