extends Node2D
## Mundo de juego de Órbita: planetas, chispa, cámara, peligros y dibujo.

signal scored(score: int, mult: int, perfect: bool)
signal coins_changed(run_coins: int)
signal died
signal started

const W := 720.0
const SPARK_R := 9.0
const MAX_FLIGHT := 2.6
const ZONE_EVERY := 15

## Paletas por zonas: fondo arriba, fondo abajo, acento.
const PALETTES := [
	[Color(0.03, 0.05, 0.13), Color(0.05, 0.12, 0.25), Color(0.35, 0.75, 1.0)],
	[Color(0.07, 0.03, 0.14), Color(0.16, 0.06, 0.28), Color(0.75, 0.5, 1.0)],
	[Color(0.12, 0.04, 0.06), Color(0.28, 0.09, 0.08), Color(1.0, 0.6, 0.35)],
	[Color(0.02, 0.09, 0.08), Color(0.04, 0.2, 0.16), Color(0.4, 1.0, 0.75)],
	[Color(0.1, 0.03, 0.1), Color(0.25, 0.05, 0.2), Color(1.0, 0.45, 0.75)],
	[Color(0.08, 0.08, 0.02), Color(0.2, 0.18, 0.04), Color(1.0, 0.85, 0.35)],
]

enum State { IDLE, ORBIT, FLY, DEAD }

var state := State.IDLE
var playing := false
var cam: Camera2D
var planets: Array[Dictionary] = []
var coins: Array[Dictionary] = []
var rocks: Array[Dictionary] = []
var holes: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var stars: Array[Vector3] = []
var trail: PackedVector2Array = []

var cur := -1 ## planeta actual (índice en planets)
var left_planet := -1 ## planeta del que acabamos de salir (no captura hasta alejarnos)
var angle := 0.0
var orbit_r_now := 0.0
var spark := Vector2.ZERO
var vel := Vector2.ZERO
var flight_t := 0.0
var cam_y := 0.0
var creep_pause := 0.0
var intro := 0.0
var invuln := 0.0
var shake := 0.0
var time := 0.0
var run_time := 0.0

var score := 0
var reached := 0 ## planetas alcanzados (marca la dificultad)
var streak := 0
var mult := 1
var run_coins := 0
var revived := false
var death_reason := ""
var last_index := 0 ## índice global del último planeta generado
var _rng := RandomNumberGenerator.new()
var bg_top := Color()
var bg_bot := Color()
var accent := Color()


func _ready() -> void:
	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	for i in 140:
		stars.append(Vector3(randf() * 1600.0, randf() * 2600.0, randf_range(0.15, 1.0)))
	_set_palette_instant(0)
	reset()


func view_size() -> Vector2:
	return get_viewport_rect().size


func cam_top() -> float:
	return cam_y - view_size().y * 0.5


func cam_bottom() -> float:
	return cam_y + view_size().y * 0.5


## Prepara una partida nueva (la chispa ya orbita el primer planeta, esperando).
func reset() -> void:
	_rng.randomize()
	planets.clear()
	coins.clear()
	rocks.clear()
	holes.clear()
	particles.clear()
	trail.clear()
	score = 0
	reached = 0
	streak = 0
	mult = 1
	run_coins = 0
	revived = false
	run_time = 0.0
	last_index = 0
	invuln = 0.0
	creep_pause = 0.0
	_set_palette_instant(0)
	planets.append(_make_planet(Vector2(W * 0.5, 0.0), 0))
	cur = 0
	left_planet = -1
	orbit_r_now = planets[0].orbit_r
	angle = -PI * 0.5
	cam_y = planets[0].pos.y
	_generate()
	state = State.ORBIT
	playing = false
	_update_spark_on_orbit(0.0)


func begin() -> void:
	playing = true
	intro = 0.8
	started.emit()


func _make_planet(pos: Vector2, idx: int) -> Dictionary:
	var tier := _tier(idx)
	var small := tier >= 1
	var r := _rng.randf_range(16.0, 26.0) if not small else _rng.randf_range(12.0, 20.0)
	var orbit := _rng.randf_range(78.0, 112.0) if not small else _rng.randf_range(62.0, 92.0)
	if idx == 0:
		orbit = 100.0
		r = 24.0
	var lin := _rng.randf_range(250.0, 330.0) + minf(idx, 120) * 0.9
	var dir := 1.0
	if tier >= 2 and _rng.randf() < 0.45:
		dir = -1.0
	var p := {
		"pos": pos, "base_x": pos.x, "r": r, "orbit_r": orbit, "spin": dir * lin / orbit,
		"idx": idx, "amp": 0.0, "mspeed": 0.0, "phase": _rng.randf() * TAU,
		"vary": false, "hue": _rng.randf(), "pulse": 0.0,
	}
	if tier >= 3 and idx > 0 and _rng.randf() < 0.4:
		var room := minf(p.base_x - orbit - 20.0, W - p.base_x - orbit - 20.0)
		p.amp = clampf(_rng.randf_range(50.0, 140.0), 0.0, maxf(room, 0.0) + 60.0)
		p.base_x = clampf(p.base_x, 60.0 + p.amp, W - 60.0 - p.amp)
		p.mspeed = _rng.randf_range(0.8, 1.6)
	if tier >= 6 and _rng.randf() < 0.4:
		p.vary = true
	return p


## Nivel de dificultad según el número de planeta.
func _tier(idx: int) -> int:
	if idx >= 85: return 6
	if idx >= 65: return 5
	if idx >= 48: return 4
	if idx >= 32: return 3
	if idx >= 18: return 2
	if idx >= 8: return 1
	return 0


func _generate() -> void:
	var top := cam_top() - view_size().y * 1.2
	while planets.back().pos.y > top:
		var prev: Dictionary = planets.back()
		last_index += 1
		var idx := last_index
		var t := minf(idx / 90.0, 1.0)
		var gap := _rng.randf_range(lerpf(250.0, 330.0, t), lerpf(320.0, 440.0, t))
		var x := _rng.randf_range(110.0, W - 110.0)
		# Evita saltos casi verticales repetidos y saltos laterales imposibles.
		if absf(x - prev.base_x) < 60.0:
			x = clampf(x + (120.0 if x < W * 0.5 else -120.0), 110.0, W - 110.0)
		var p := _make_planet(Vector2(x, prev.pos.y - gap), idx)
		planets.append(p)
		var mid: Vector2 = (prev.pos + p.pos) * 0.5
		# Monedas entre planetas.
		if _rng.randf() < 0.55:
			var off := Vector2(_rng.randf_range(-90.0, 90.0), _rng.randf_range(-30.0, 30.0))
			coins.append({"pos": mid + off, "t": _rng.randf() * TAU})
		var tier := _tier(idx)
		var clear_gap: float = gap - prev.orbit_r - p.orbit_r
		# Asteroides que cruzan entre planetas.
		if tier >= 4 and _rng.randf() < 0.45 and clear_gap > 70.0:
			var ry: float = prev.pos.y - prev.orbit_r - clear_gap * 0.5
			rocks.append({"pos": Vector2(_rng.randf() * W, ry), "v": _rng.randf_range(90.0, 170.0) * (1.0 if _rng.randf() < 0.5 else -1.0), "r": _rng.randf_range(12.0, 18.0), "rot": 0.0})
		# Agujeros negros que curvan la trayectoria.
		if tier >= 5 and _rng.randf() < 0.35 and clear_gap > 60.0:
			var hx: float = W - mid.x + _rng.randf_range(-60.0, 60.0)
			holes.append({"pos": Vector2(clampf(hx, 80.0, W - 80.0), mid.y), "s": _rng.randf_range(3.5e6, 5.5e6)})
	# Limpia lo que quedó muy abajo.
	var limit := cam_bottom() + 600.0
	while planets.size() > 2 and planets[0].pos.y > limit and cur > 0 and left_planet != 0:
		planets.pop_front()
		cur -= 1
		if left_planet >= 0:
			left_planet -= 1
	coins = coins.filter(func(c): return c.pos.y < limit)
	rocks = rocks.filter(func(r): return r.pos.y < limit)
	holes = holes.filter(func(h): return h.pos.y < limit)


func tap() -> void:
	if state != State.ORBIT or not playing:
		return
	var p: Dictionary = planets[cur]
	var dir := signf(_spin(p))
	var tangent := Vector2(-sin(angle), cos(angle)) * dir
	var speed := 900.0 + minf(reached, 100) * 2.0
	vel = tangent * speed
	# La chispa hereda el movimiento lateral del planeta.
	vel.x += _planet_vx(p)
	left_planet = cur
	state = State.FLY
	flight_t = 0.0
	Sfx.jump()


func _spin(p: Dictionary) -> float:
	var s: float = p.spin
	if p.vary:
		s *= 1.0 + 0.6 * sin(time * 1.7 + p.phase)
	return s


func _planet_vx(p: Dictionary) -> float:
	if p.amp <= 0.0:
		return 0.0
	return cos(time * p.mspeed + p.phase) * p.mspeed * p.amp


func _process(delta: float) -> void:
	time += delta
	_update_palette(delta)
	for p in planets:
		if p.amp > 0.0:
			p.pos = Vector2(p.base_x + sin(time * p.mspeed + p.phase) * p.amp, p.pos.y)
		p.pulse = maxf(0.0, p.pulse - delta * 2.5)
	for r in rocks:
		var rx: float = r.pos.x + r.v * delta
		if rx > W + 60.0:
			rx = -60.0
		elif rx < -60.0:
			rx = W + 60.0
		r.pos = Vector2(rx, r.pos.y)
		r.rot += delta * 2.0
	for c in coins:
		c.t += delta * 3.0
	_update_particles(delta)

	if playing and state != State.DEAD:
		run_time += delta
		invuln = maxf(0.0, invuln - delta)
		match state:
			State.ORBIT:
				angle += _spin(planets[cur]) * delta
				orbit_r_now = lerpf(orbit_r_now, planets[cur].orbit_r, 1.0 - exp(-8.0 * delta))
				_update_spark_on_orbit(delta)
			State.FLY:
				_update_flight(delta)
		_check_coins()
		_check_hazards()
		_update_camera(delta)
		_check_bottom()
		_generate()
	elif state == State.ORBIT:
		angle += _spin(planets[cur]) * delta
		_update_spark_on_orbit(delta)

	trail.append(spark)
	if trail.size() > 26:
		trail.remove_at(0)
	shake = maxf(0.0, shake - delta * 3.0)
	cam.position = Vector2(W * 0.5, cam_y) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 14.0
	queue_redraw()


func _update_spark_on_orbit(_delta: float) -> void:
	var p: Dictionary = planets[cur]
	spark = p.pos + Vector2(cos(angle), sin(angle)) * orbit_r_now


func _update_flight(delta: float) -> void:
	flight_t += delta
	for h in holes:
		var d: Vector2 = h.pos - spark
		var d2 := maxf(d.length_squared(), 900.0)
		vel += d.normalized() * (h.s / d2) * delta
	spark += vel * delta
	# Captura por el campo de gravedad de otro planeta.
	for i in planets.size():
		var p: Dictionary = planets[i]
		var dist := spark.distance_to(p.pos)
		if i == left_planet:
			if dist > p.orbit_r + 6.0:
				left_planet = -1
			continue
		if dist <= p.orbit_r:
			_capture(i)
			return
	var vs := view_size()
	var half_w := vs.x * 0.5
	if spark.x < W * 0.5 - half_w - 30.0 or spark.x > W * 0.5 + half_w + 30.0 \
			or spark.y > cam_bottom() + 30.0 or spark.y < cam_top() - 500.0 or flight_t > MAX_FLIGHT:
		die("lost")


func _capture(i: int) -> void:
	var p: Dictionary = planets[i]
	var to_center: Vector2 = p.pos - spark
	var miss := absf(vel.normalized().cross(to_center))
	var perfect: bool = miss < p.orbit_r * 0.32
	var from_idx: int = planets[cur].idx
	var back: bool = p.idx <= from_idx
	cur = i
	angle = (spark - p.pos).angle()
	orbit_r_now = spark.distance_to(p.pos)
	state = State.ORBIT
	p.pulse = 1.0
	if back:
		return
	var jumped: int = p.idx - from_idx
	reached = maxi(reached, p.idx)
	if perfect:
		streak += 1
		mult = mini(1 + streak, 5)
	else:
		streak = 0
		mult = 1
	score += mult * maxi(1, jumped)
	Sfx.note(score if not perfect else 4 + streak)
	_burst(spark, 14 if perfect else 7, Save.skin_color(time))
	if perfect:
		_burst(p.pos, 22, accent)
		shake = 0.25
	scored.emit(score, mult, perfect)


func _check_coins() -> void:
	for c in coins.duplicate():
		if spark.distance_to(c.pos) < 30.0:
			coins.erase(c)
			run_coins += 1
			Sfx.coin()
			_burst(c.pos, 8, Color(1.0, 0.85, 0.3))
			coins_changed.emit(run_coins)


func _check_hazards() -> void:
	if invuln > 0.0:
		return
	for r in rocks:
		if spark.distance_to(r.pos) < r.r + SPARK_R - 2.0:
			die("rock")
			return
	for h in holes:
		if spark.distance_to(h.pos) < 22.0:
			die("hole")
			return


func _update_camera(delta: float) -> void:
	var target: float = planets[cur].pos.y - view_size().y * 0.18
	if intro > 0.0:
		intro -= delta
		cam_y = lerpf(cam_y, target, 1.0 - exp(-6.0 * delta))
	elif state == State.ORBIT and target < cam_y:
		cam_y = lerpf(cam_y, target, 1.0 - exp(-2.5 * delta))
	if creep_pause > 0.0:
		creep_pause -= delta
	elif reached > 0:
		cam_y -= (24.0 + minf(reached, 80) * 0.6) * delta


func _check_bottom() -> void:
	if state == State.ORBIT and invuln <= 0.0 and planets[cur].pos.y > cam_bottom() - 10.0:
		die("bottom")


func die(reason := "") -> void:
	if state == State.DEAD:
		return
	death_reason = reason
	state = State.DEAD
	_burst(spark, 30, Save.skin_color(time))
	shake = 0.8
	Sfx.death()
	died.emit()


func can_revive() -> bool:
	return not revived


## Vuelve a la última órbita alcanzada, con un margen de tiempo.
func revive() -> void:
	revived = true
	var best_i := 0
	for i in planets.size():
		if planets[i].idx <= reached:
			best_i = i
	cur = best_i
	left_planet = -1
	orbit_r_now = planets[cur].orbit_r
	angle = -PI * 0.5
	cam_y = planets[cur].pos.y - view_size().y * 0.18
	# Quita peligros cercanos para que revivir sea justo.
	rocks = rocks.filter(func(r): return absf(r.pos.y - planets[cur].pos.y) > 260.0)
	invuln = 2.0
	creep_pause = 2.5
	streak = 0
	mult = 1
	trail.clear()
	state = State.ORBIT
	_update_spark_on_orbit(0.0)


func _burst(at: Vector2, n: int, col: Color) -> void:
	for i in n:
		var a := randf() * TAU
		var s := randf_range(60.0, 260.0)
		particles.append({"p": at, "v": Vector2(cos(a), sin(a)) * s, "life": randf_range(0.4, 0.9), "max": 0.9, "c": col})


func _update_particles(delta: float) -> void:
	for pt in particles:
		pt.p += pt.v * delta
		pt.v *= 0.94
		pt.life -= delta
	particles = particles.filter(func(pt): return pt.life > 0.0)


func _set_palette_instant(z: int) -> void:
	var pal: Array = PALETTES[z % PALETTES.size()]
	bg_top = pal[0]
	bg_bot = pal[1]
	accent = pal[2]


func _update_palette(delta: float) -> void:
	var pal: Array = PALETTES[(reached / ZONE_EVERY) % PALETTES.size()]
	var k := 1.0 - exp(-1.5 * delta)
	bg_top = bg_top.lerp(pal[0], k)
	bg_bot = bg_bot.lerp(pal[1], k)
	accent = accent.lerp(pal[2], k)


# ---------------------------------------------------------------- dibujo

func _draw() -> void:
	var vs := view_size()
	var tl := Vector2(W * 0.5 - vs.x * 0.5 - 40.0, cam_top() - 40.0)
	var br := Vector2(W * 0.5 + vs.x * 0.5 + 40.0, cam_bottom() + 40.0)
	# Fondo degradado.
	draw_polygon(PackedVector2Array([tl, Vector2(br.x, tl.y), br, Vector2(tl.x, br.y)]),
		PackedColorArray([bg_top, bg_top, bg_bot, bg_bot]))
	# Estrellas con paralaje.
	for s in stars:
		var y := fposmod(s.y - cam_y * s.z * 0.35, 2600.0) - 1300.0 + cam_y
		var x := fposmod(s.x, vs.x + 80.0) + tl.x
		var tw := 0.55 + 0.45 * sin(time * (1.0 + s.z * 2.0) + s.x)
		draw_circle(Vector2(x, y), 0.8 + s.z * 1.4, Color(1, 1, 1, 0.12 + 0.45 * s.z * tw))
	# Zona de peligro abajo.
	if playing:
		var dz := 140.0
		var b := cam_bottom()
		var red := Color(1.0, 0.2, 0.25)
		draw_polygon(PackedVector2Array([Vector2(tl.x, b - dz), Vector2(br.x, b - dz), Vector2(br.x, b), Vector2(tl.x, b)]),
			PackedColorArray([Color(red, 0.0), Color(red, 0.0), Color(red, 0.28), Color(red, 0.28)]))
	# Agujeros negros.
	for h in holes:
		for k in 6:
			draw_circle(h.pos, 70.0 - k * 9.0, Color(accent, 0.035 + k * 0.01))
		draw_circle(h.pos, 22.0, Color(0, 0, 0, 0.95))
		for k in 3:
			var a := time * 2.0 + k * TAU / 3.0
			draw_arc(h.pos, 30.0 + k * 6.0, a, a + 2.0, 24, Color(accent, 0.55), 2.0, true)
	# Planetas y órbitas.
	for i in planets.size():
		var p: Dictionary = planets[i]
		var col := Color.from_hsv(fmod(p.hue * 0.25 + accent.h, 1.0), 0.45, 1.0)
		var active := i == cur
		var oa := 0.75 if active else 0.4
		_dashed_circle(p.pos, p.orbit_r, Color(accent, oa + p.pulse * 0.5), 2.0 + p.pulse * 2.0, 1.0 if _spin(p) > 0 else -1.0)
		for k in 4:
			draw_circle(p.pos, p.r + 14.0 - k * 3.5, Color(col, 0.05 + k * 0.03))
		draw_circle(p.pos, p.r, col.darkened(0.15))
		draw_circle(p.pos - Vector2(p.r, p.r) * 0.25, p.r * 0.55, Color(1, 1, 1, 0.18))
		if p.vary:
			draw_arc(p.pos, p.r + 6.0, time * 3.0, time * 3.0 + PI, 16, Color(1, 1, 1, 0.5), 2.0, true)
	# Monedas.
	for c in coins:
		var sx := absf(cos(c.t)) * 9.0 + 2.0
		draw_circle(c.pos, 16.0, Color(1.0, 0.8, 0.25, 0.12))
		draw_set_transform(c.pos, 0.0, Vector2(sx / 11.0, 1.0))
		draw_circle(Vector2.ZERO, 11.0, Color(1.0, 0.82, 0.3))
		draw_circle(Vector2.ZERO, 6.5, Color(1.0, 0.93, 0.6))
		draw_set_transform(Vector2.ZERO)
	# Asteroides.
	for r in rocks:
		var pts := PackedVector2Array()
		for k in 7:
			var a: float = r.rot + k * TAU / 7.0
			var rr: float = r.r * (0.8 + 0.25 * sin(k * 2.3))
			pts.append(r.pos + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, Color(0.55, 0.5, 0.55))
		pts.append(pts[0])
		draw_polyline(pts, Color(1.0, 0.45, 0.4, 0.8), 2.0, true)
	# Estela.
	var sc := Save.skin_color(time)
	if state != State.DEAD:
		for k in range(1, trail.size()):
			var f := float(k) / trail.size()
			draw_line(trail[k - 1], trail[k], Color(sc, f * 0.6), SPARK_R * 1.6 * f, true)
		# Chispa.
		var blink := invuln > 0.0 and int(time * 12.0) % 2 == 0
		if not blink:
			for k in 5:
				draw_circle(spark, SPARK_R + 18.0 - k * 4.0, Color(sc, 0.06 + k * 0.04))
			draw_circle(spark, SPARK_R, sc)
			draw_circle(spark, SPARK_R * 0.5, Color(1, 1, 1))
		# Guía de dirección en la primera partida.
		if state == State.ORBIT and reached == 0 and Save.runs_total < 2:
			var p: Dictionary = planets[cur]
			var tg := Vector2(-sin(angle), cos(angle)) * signf(_spin(p))
			for k in 6:
				draw_circle(spark + tg * (28.0 + k * 22.0), 3.0 - k * 0.35, Color(1, 1, 1, 0.45 - k * 0.07))
	# Partículas.
	for pt in particles:
		var a: float = clampf(pt.life / pt.max, 0.0, 1.0)
		draw_circle(pt.p, 2.0 + 3.0 * a, Color(pt.c, a))


func _dashed_circle(c: Vector2, r: float, col: Color, w: float, dir: float) -> void:
	var n := 28
	var off := time * 0.4 * dir
	for k in n:
		var a0 := off + k * TAU / n
		draw_arc(c, r, a0, a0 + TAU / n * 0.55, 4, col, w, true)
