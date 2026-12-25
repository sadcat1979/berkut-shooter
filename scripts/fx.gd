class_name Fx
extends Node2D
## A single procedural effect: flying sparks plus expanding shockwave rings.

var _sparks: Array = []
var _rings: Array = []
var _flashes: Array = []
var _done: bool = true


func setup(kind: String, color: Color, size: float) -> void:
	z_index = 20
	match kind:
		"muzzle":
			_add_flash(Vector2.ZERO, 11.0 * size, Palette.CYAN_SOFT, 0.07)
			_add_ring(2.0 * size, 150.0 * size, 0.09, Palette.CYAN_SOFT, 2.2)
			for i in 3:
				_add_spark(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(60.0, 170.0) * size, 0.10, 2.2 * size, Palette.CYAN_SOFT)
		"spark":
			_add_flash(Vector2.ZERO, 9.0 * size, color, 0.07)
			_add_ring(3.0 * size, 120.0 * size, 0.14, color, 2.0)
			for i in 6:
				_add_spark(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(70.0, 240.0) * size, randf_range(0.14, 0.28), randf_range(2.0, 3.4) * size, color)
		"explosion_small":
			_add_flash(Vector2.ZERO, 26.0 * size, Palette.ORANGE_HOT, 0.09)
			_add_ring(8.0 * size, 190.0 * size, 0.34, Palette.ORANGE_HOT, 3.4)
			_add_ring(3.0 * size, 95.0 * size, 0.22, Palette.CYAN_SOFT, 2.2)
			for i in 16:
				var c: Color = Palette.ORANGE_HOT if i % 3 != 0 else Palette.CYAN_SOFT
				_add_spark(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(60.0, 300.0) * size, randf_range(0.28, 0.62), randf_range(2.2, 4.2) * size, c)
		"explosion_big":
			_add_flash(Vector2.ZERO, 62.0 * size, Palette.ORANGE_HOT, 0.12)
			_add_flash(Vector2.ZERO, 34.0 * size, Color.WHITE, 0.08)
			_add_ring(14.0 * size, 330.0 * size, 0.55, Palette.ORANGE_HOT, 5.0)
			_add_ring(8.0 * size, 210.0 * size, 0.42, Palette.RED, 3.6)
			_add_ring(4.0 * size, 130.0 * size, 0.30, Palette.CYAN_SOFT, 2.6)
			for i in 38:
				var c: Color = Palette.ORANGE_HOT if i % 4 != 0 else Palette.CYAN_SOFT
				if i % 7 == 0:
					c = Palette.GOLD
				_add_spark(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(80.0, 520.0) * size, randf_range(0.4, 0.95), randf_range(2.6, 5.6) * size, c)
		"boss_blast":
			_add_flash(Vector2.ZERO, 150.0 * size, Palette.ORANGE_HOT, 0.16)
			_add_flash(Vector2.ZERO, 90.0 * size, Color.WHITE, 0.10)
			_add_ring(20.0 * size, 520.0 * size, 0.85, Palette.ORANGE_HOT, 7.0)
			_add_ring(12.0 * size, 360.0 * size, 0.65, Palette.RED, 5.0)
			_add_ring(6.0 * size, 240.0 * size, 0.5, Palette.CYAN_SOFT, 3.6)
			for i in 70:
				var c: Color = Palette.ORANGE_HOT
				if i % 3 == 0:
					c = Palette.GOLD
				elif i % 5 == 0:
					c = Palette.CYAN_SOFT
				_add_spark(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(120.0, 820.0) * size, randf_range(0.6, 1.4), randf_range(3.0, 7.0) * size, c)
		"player_death":
			_add_flash(Vector2.ZERO, 80.0, Palette.CYAN_SOFT, 0.16)
			_add_flash(Vector2.ZERO, 46.0, Color.WHITE, 0.10)
			_add_ring(12.0, 420.0, 0.75, Palette.CYAN, 6.0)
			_add_ring(8.0, 260.0, 0.55, Palette.ORANGE_HOT, 4.2)
			_add_ring(4.0, 150.0, 0.4, Color.WHITE, 2.8)
			for i in 52:
				var c: Color = Palette.CYAN_SOFT if i % 2 == 0 else Palette.ORANGE_HOT
				if i % 9 == 0:
					c = Color.WHITE
				_add_spark(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(90.0, 620.0), randf_range(0.5, 1.2), randf_range(2.6, 6.0), c)
		"warp":
			_add_ring(30.0, 420.0, 0.5, color, 3.0)
			_add_flash(Vector2.ZERO, 70.0, color, 0.14)
		_:
			_add_ring(4.0, 140.0, 0.2, color, 2.0)


func _add_spark(pos: Vector2, vel: Vector2, life: float, size: float, color: Color) -> void:
	_sparks.append({
		"pos": pos, "vel": vel, "life": life, "max": life, "size": size, "color": color,
	})
	_done = false


func _add_ring(radius: float, speed: float, life: float, color: Color, width: float) -> void:
	_rings.append({
		"r": radius, "speed": speed, "life": life, "max": life, "color": color, "width": width,
	})
	_done = false


func _add_flash(offset: Vector2, radius: float, color: Color, life: float) -> void:
	_flashes.append({
		"offset": offset, "r": radius, "life": life, "max": life, "color": color,
	})
	_done = false


func _process(delta: float) -> void:
	if _done:
		return
	var alive := false
	for s in _sparks:
		if s.life > 0.0:
			s.life -= delta
			s.vel = s.vel.lerp(Vector2.ZERO, clampf(2.6 * delta, 0.0, 1.0))
			s.pos += s.vel * delta
			if s.life > 0.0:
				alive = true
	for r in _rings:
		if r.life > 0.0:
			r.life -= delta
			r.r += r.speed * delta
			if r.life > 0.0:
				alive = true
	for f in _flashes:
		if f.life > 0.0:
			f.life -= delta
			if f.life > 0.0:
				alive = true
	queue_redraw()
	if not alive:
		_done = true
		queue_free()


func _draw() -> void:
	# Flashes first (soft circles)
	for f in _flashes:
		if f.life <= 0.0:
			continue
		var k: float = f.life / f.max
		var c: Color = f.color
		draw_circle(f.offset, f.r * (0.65 + 0.35 * k), Palette.alpha(c, 0.55 * k))
		draw_circle(f.offset, f.r * 0.55 * (0.65 + 0.35 * k), Palette.alpha(Color.WHITE, 0.55 * k))

	# Shockwave rings
	for r in _rings:
		if r.life <= 0.0:
			continue
		var k: float = r.life / r.max
		var c: Color = r.color
		draw_arc(Vector2.ZERO, r.r, 0.0, TAU, 36, Palette.alpha(c, 0.9 * k), maxf(0.6, r.width * k), true)

	# Sparks as short hot streaks
	for s in _sparks:
		if s.life <= 0.0:
			continue
		var k: float = s.life / s.max
		var c: Color = s.color
		var p: Vector2 = s.pos
		var tail: Vector2 = p - s.vel * 0.045
		draw_line(tail, p, Palette.alpha(c, 0.85 * k), maxf(1.0, s.size * k), true)
		draw_circle(p, maxf(0.8, s.size * 0.55 * k), Palette.alpha(Color.WHITE, 0.9 * k))
