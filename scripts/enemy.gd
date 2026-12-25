class_name EnemyShip
extends Node2D
## All enemy airframes. Every ship flies nose-down (+Y) and is drawn as a
## vector shape so the whole game ships without external art assets.

signal killed(enemy: EnemyShip)

const SCREEN_H := 960.0

var type: String = "scout"
var hp: float = 30.0
var max_hp: float = 30.0
var hit_radius: float = 20.0
var score_value: int = 100
var contact_damage: float = 22.0
var dead: bool = false

var t: float = 0.0
var p: Dictionary = {}
var fire_timer: float = 0.0
var burst_left: int = 0
var burst_cd: float = 0.0
var leaving: bool = false
var _hover_t: float = 0.0
var _spin: float = 0.0
var _flash: float = 0.0


static func make(type_id: String, params: Dictionary) -> EnemyShip:
	var e := EnemyShip.new()
	e.type = type_id
	e.p = params
	match type_id:
		"scout":
			e.hp = float(params.get("hp", 30))
			e.hit_radius = 20.0
			e.score_value = 100
			e.contact_damage = 22.0
		"drone":
			e.hp = float(params.get("hp", 10))
			e.hit_radius = 13.0
			e.score_value = 60
			e.contact_damage = 16.0
		"darter":
			e.hp = float(params.get("hp", 25))
			e.hit_radius = 18.0
			e.score_value = 140
			e.contact_damage = 24.0
		"gunship":
			e.hp = float(params.get("hp", 90))
			e.hit_radius = 34.0
			e.score_value = 300
			e.contact_damage = 30.0
		"bomber":
			e.hp = float(params.get("hp", 220))
			e.hit_radius = 48.0
			e.score_value = 700
			e.contact_damage = 36.0
		"sentinel":
			e.hp = float(params.get("hp", 70))
			e.hit_radius = 27.0
			e.score_value = 350
			e.contact_damage = 26.0
		"elite":
			e.hp = float(params.get("hp", 120))
			e.hit_radius = 27.0
			e.score_value = 500
			e.contact_damage = 30.0
	e.max_hp = e.hp
	e.fire_timer = float(params.get("fire_delay", 1.0))
	return e


func _ready() -> void:
	add_to_group("enemy_targets")
	add_to_group("wave_enemies")
	# Difficulty scaling: tougher hulls, heavier hits, faster trigger fingers.
	hp *= Settings.hp_mult
	max_hp = hp
	contact_damage *= Settings.damage_mult
	if float(p.get("fire_interval", 0.0)) > 0.0:
		p["fire_interval"] = float(p.get("fire_interval", 1.0)) / Settings.fire_mult
	position = Vector2(p.get("x", 270.0), p.get("y0", -40.0))
	if type == "darter":
		position = p.get("start", position)
	z_index = 5


func _exit_tree() -> void:
	remove_from_group("enemy_targets")
	remove_from_group("wave_enemies")


func hit_test(pos: Vector2) -> bool:
	return pos.distance_to(global_position) <= hit_radius


func take_hit(dmg: float, _pos: Vector2) -> void:
	if dead:
		return
	hp -= dmg
	_flash = 1.0
	if hp <= 0.0:
		_die()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 7.0)
		queue_redraw()


func _physics_process(delta: float) -> void:
	if dead:
		return
	t += delta

	if not leaving:
		_move(delta)
		if float(p.get("duration", 0.0)) > 0.0 and t >= float(p.get("duration", 0.0)):
			leaving = true
	else:
		_move(delta)

	# Firing
	if not leaving and float(p.get("fire_interval", 0.0)) > 0.0:
		if burst_left > 0:
			burst_cd -= delta
			if burst_cd <= 0.0:
				_fire()
				burst_left -= 1
				burst_cd = float(p.get("burst_gap", 0.15))
		else:
			fire_timer -= delta
			if fire_timer <= 0.0:
				_fire()
				burst_left = int(p.get("burst_count", 0))
				fire_timer = float(p.get("fire_interval", 1.0))

	# Contact damage
	var player := get_tree().get_first_node_in_group("player")
	if player != null and is_instance_valid(player) and not player.is_queued_for_deletion():
		if player.is_vulnerable() and global_position.distance_to(player.global_position) < hit_radius * 0.85 + player.hit_radius:
			player.take_hit(contact_damage)
			take_hit(999.0, player.global_position)

	# Left the playfield?
	if position.y > SCREEN_H + 80.0 or position.y < -220.0 or position.x < -150.0 or position.x > 690.0:
		_leave()


func _move(delta: float) -> void:
	match type:
		"scout":
			var phase := t * float(p.get("freq", 2.1)) + float(p.get("phase", 0.0))
			position.x = float(p.get("x", 270.0)) + sin(phase) * float(p.get("amp", 58.0))
			position.y = float(p.get("y0", -40.0)) + t * float(p.get("speed", 88.0))
			rotation = cos(phase) * 0.22
		"drone":
			var phase2 := t * float(p.get("freq", 3.2)) + float(p.get("phase", 0.0))
			position.x = float(p.get("x", 270.0)) + sin(phase2) * float(p.get("amp", 85.0))
			position.y = float(p.get("y0", -30.0)) + t * float(p.get("speed", 150.0))
			rotation = cos(phase2) * 0.3
		"darter":
			if leaving:
				position.y += 320.0 * delta
				return
			var u := clampf(t / maxf(0.1, float(p.get("duration", 3.2))), 0.0, 1.0)
			var a: Vector2 = p.get("start", Vector2(270.0, -40.0))
			var c: Vector2 = p.get("ctrl", Vector2(270.0, 400.0))
			var b: Vector2 = p.get("exit", Vector2(270.0, 1010.0))
			var inv := 1.0 - u
			position = inv * inv * a + (2.0 * inv * u) * c + u * u * b
			var d := 2.0 * inv * (c - a) + 2.0 * u * (b - c)
			if d.length_squared() > 0.001:
				rotation = d.angle() - PI * 0.5
		"gunship":
			if leaving:
				position.y -= 165.0 * delta
			elif position.y < float(p.get("hover_y", 180.0)):
				position.y = minf(position.y + float(p.get("speed", 110.0)) * delta, float(p.get("hover_y", 180.0)))
			else:
				_hover_t += delta
				position.x = float(p.get("x", 270.0)) + sin(_hover_t * float(p.get("freq", 0.85)) + float(p.get("phase", 0.0))) * float(p.get("amp", 100.0))
				position.y = float(p.get("hover_y", 180.0)) + sin(t * 1.4 + float(p.get("phase", 0.0))) * 7.0
		"bomber":
			if leaving:
				position.y -= 120.0 * delta
			else:
				var phase3 := t * float(p.get("freq", 0.7)) + float(p.get("phase", 0.0))
				position.x = float(p.get("x", 270.0)) + sin(phase3) * float(p.get("amp", 50.0))
				position.y = float(p.get("y0", -70.0)) + t * float(p.get("speed", 42.0))
		"sentinel":
			if leaving:
				position.y -= 175.0 * delta
				_spin += delta * 4.0
			elif position.y < float(p.get("hover_y", 160.0)):
				position.y = minf(position.y + float(p.get("speed", 130.0)) * delta, float(p.get("hover_y", 160.0)))
			else:
				_hover_t += delta
				position.x = float(p.get("x", 270.0)) + sin(_hover_t * 0.6 + float(p.get("phase", 0.0))) * 14.0
				position.y = float(p.get("hover_y", 160.0)) + sin(_hover_t * 1.1) * 6.0
			_spin += delta * 1.5
		"elite":
			if leaving:
				position.y -= 185.0 * delta
			else:
				var phase4 := t * float(p.get("freq", 1.5)) + float(p.get("phase", 0.0))
				position.x = float(p.get("x", 270.0)) + sin(phase4) * float(p.get("amp", 120.0))
				position.y = float(p.get("y0", -50.0)) + t * float(p.get("speed", 70.0))
				rotation = cos(phase4) * 0.2
		_:
			position.y += float(p.get("speed", 90.0)) * delta


func _aim(speed: float) -> Vector2:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not is_instance_valid(player) or player.is_queued_for_deletion():
		return Vector2(0.0, 1.0)
	var to: Vector2 = player.global_position - global_position
	if to.length_squared() < 1.0:
		return Vector2(0.0, 1.0)
	return to.normalized() * speed


## Base shot damage scaled by the selected difficulty.
func _dmg(base: float) -> float:
	return base * Settings.damage_mult


func _fire() -> void:
	var layer := get_tree().get_first_node_in_group("bullet_layer")
	if layer == null:
		return
	match type:
		"scout":
			var dir := _aim(235.0)
			layer.enemy_shot(global_position + Vector2(0, 18), dir, _dmg(10.0), "orb", Palette.ORANGE)
			Audio.play("enemy_shoot", -7.0, randf_range(0.95, 1.1))
		"darter":
			var dir2 := _aim(300.0)
			layer.enemy_shot(global_position + dir2 * 24.0, dir2, _dmg(12.0), "shard", Palette.GOLD)
			Audio.play("enemy_shoot", -8.0, randf_range(1.05, 1.2))
		"gunship":
			for a in [-0.3, 0.0, 0.3]:
				var off := Vector2(28.0 * signf(a) if a != 0.0 else 0.0, 12.0)
				layer.enemy_shot(global_position + off, Vector2.from_angle(PI * 0.5 + a) * 205.0, _dmg(12.0), "orb", Palette.RED)
			Audio.play("enemy_shoot", -4.0, 0.9)
		"bomber":
			for i in 5:
				var a := -0.5 + float(i) * 0.25
				layer.enemy_shot(global_position + Vector2(float(i) - 2.0, 32.0), Vector2.from_angle(PI * 0.5 + a) * 185.0, _dmg(14.0), "plasma", Palette.VIOLET)
			Audio.play("enemy_shoot", -3.0, 0.72)
		"sentinel":
			var dir3 := _aim(265.0)
			layer.enemy_shot(global_position + dir3 * 28.0, dir3, _dmg(12.0), "orb", Palette.ORANGE_HOT)
			Audio.play("enemy_shoot", -5.0, 1.15)
		"elite":
			for a in [-0.34, -0.12, 0.12, 0.34]:
				layer.enemy_shot(global_position + Vector2(0, 22), Vector2.from_angle(PI * 0.5 + a) * 245.0, _dmg(14.0), "plasma", Palette.VIOLET)
			Audio.play("enemy_shoot", -4.0, 1.0)
		_:
			pass


func _leave() -> void:
	if dead:
		return
	dead = true
	remove_from_group("enemy_targets")
	remove_from_group("wave_enemies")
	queue_free()


func _die() -> void:
	if dead:
		return
	dead = true
	remove_from_group("enemy_targets")
	remove_from_group("wave_enemies")

	var fx := get_tree().get_first_node_in_group("fx_layer")
	if fx != null:
		var big := hit_radius >= 34.0
		fx.spawn("explosion_big" if big else "explosion_small", global_position, Palette.ORANGE, clampf(hit_radius / 22.0, 0.8, 2.4))
	Audio.play("explode_big" if hit_radius >= 34.0 else "explode_small", -2.0, randf_range(0.9, 1.12))

	killed.emit(self)
	queue_free()


func _c(base: Color) -> Color:
	return Color(1.0, 0.96, 0.9).lerp(base, 1.0 - _flash)


func _flame(pos: Vector2, length: float, color: Color, width: float) -> void:
	Palette.fill(self, [pos + Vector2(-width, 0), pos + Vector2(width, 0), pos + Vector2(0, -length)], Palette.alpha(color, 0.85))
	Palette.fill(self, [pos + Vector2(-width * 0.5, 0), pos + Vector2(width * 0.5, 0), pos + Vector2(0, -length * 0.6)], Palette.alpha(Color.WHITE, 0.7))


func _draw() -> void:
	match type:
		"scout":
			_draw_scout()
		"drone":
			_draw_drone()
		"darter":
			_draw_darter()
		"gunship":
			_draw_gunship()
		"bomber":
			_draw_bomber()
		"sentinel":
			_draw_sentinel()
		"elite":
			_draw_elite()
	_draw_health_bar()


func _draw_health_bar() -> void:
	if hit_radius < 30.0 or hp >= max_hp:
		return
	var w := hit_radius * 1.7
	var k := clampf(hp / max_hp, 0.0, 1.0)
	var y := -hit_radius - 9.0
	draw_rect(Rect2(-w * 0.5, y, w, 3.0), Palette.alpha(Palette.HULL_DEEP, 0.85))
	draw_rect(Rect2(-w * 0.5, y, w * k, 3.0), Palette.alpha(Palette.RED if k > 0.35 else Palette.GOLD, 0.95))


func _draw_scout() -> void:
	_flame(Vector2(0, -13), 14.0, Palette.ORANGE, 2.6)
	var wing: Array = [Vector2(-6, 2), Vector2(-27, -13), Vector2(-24, -5), Vector2(-8, 12)]
	Palette.shape(self, wing, _c(Palette.RED_DEEP), _c(Palette.alpha(Palette.ORANGE, 0.85)), 1.5)
	Palette.shape(self, Palette.mirror_x(wing), _c(Palette.RED_DEEP), _c(Palette.alpha(Palette.ORANGE, 0.85)), 1.5)
	var body: Array = [Vector2(0, 22), Vector2(5, 8), Vector2(6, -6), Vector2(3, -14), Vector2(-3, -14), Vector2(-6, -6), Vector2(-5, 8)]
	Palette.shape(self, body, _c(Palette.RED), _c(Palette.ORANGE_HOT), 1.7)
	Palette.fill(self, [Vector2(0, 8), Vector2(2.6, 2), Vector2(2, -4), Vector2(0, -7), Vector2(-2, -4), Vector2(-2.6, 2)], _c(Palette.GOLD))
	draw_circle(Vector2(0, 12), 1.6, Palette.alpha(Palette.GOLD, 0.9))


func _draw_drone() -> void:
	_flame(Vector2(0, -9), 10.0, Palette.VIOLET, 2.0)
	var wing: Array = [Vector2(-9, 3), Vector2(-16, -5), Vector2(-8, -3)]
	Palette.shape(self, wing, _c(Palette.VIOLET_DEEP), _c(Palette.VIOLET), 1.2)
	Palette.shape(self, Palette.mirror_x(wing), _c(Palette.VIOLET_DEEP), _c(Palette.VIOLET), 1.2)
	var body: Array = [Vector2(0, 13), Vector2(9, 3), Vector2(8, -7), Vector2(0, -11), Vector2(-8, -7), Vector2(-9, 3)]
	Palette.shape(self, body, _c(Palette.VIOLET_DEEP), _c(Palette.VIOLET), 1.6)
	draw_circle(Vector2(0, 0), 4.0, _c(Palette.VIOLET))
	draw_circle(Vector2(0, 0), 2.0, Palette.alpha(Color.WHITE, 0.9))


func _draw_darter() -> void:
	_flame(Vector2(0, -19), 17.0, Palette.GOLD, 2.8)
	var wing: Array = [Vector2(5, 2), Vector2(25, -13), Vector2(22, -3), Vector2(6, 10)]
	Palette.shape(self, wing, _c(Palette.ORANGE), _c(Palette.GOLD), 1.4)
	Palette.shape(self, Palette.mirror_x(wing), _c(Palette.ORANGE), _c(Palette.GOLD), 1.4)
	var body: Array = [Vector2(0, 24), Vector2(5, 6), Vector2(6, -14), Vector2(3, -19), Vector2(-3, -19), Vector2(-6, -14), Vector2(-5, 6)]
	Palette.shape(self, body, _c(Palette.RED), _c(Palette.GOLD), 1.6)
	Palette.fill(self, [Vector2(0, 10), Vector2(2.2, 2), Vector2(1.6, -5), Vector2(0, -8), Vector2(-1.6, -5), Vector2(-2.2, 2)], _c(Palette.COCKPIT_HI))


func _draw_gunship() -> void:
	_flame(Vector2(-6, -26), 16.0, Palette.ORANGE, 3.0)
	_flame(Vector2(6, -26), 16.0, Palette.ORANGE, 3.0)
	# Wide wings with tip pods
	var wing: Array = [Vector2(-16, -6), Vector2(-38, 0), Vector2(-38, 15), Vector2(-20, 17)]
	Palette.shape(self, wing, _c(Palette.HULL_DEEP), _c(Palette.alpha(Palette.ORANGE, 0.8)), 1.5)
	Palette.shape(self, Palette.mirror_x(wing), _c(Palette.HULL_DEEP), _c(Palette.alpha(Palette.ORANGE, 0.8)), 1.5)
	draw_circle(Vector2(-33, 13), 3.6, _c(Palette.ORANGE_HOT))
	draw_circle(Vector2(33, 13), 3.6, _c(Palette.ORANGE_HOT))
	# Hull
	var hull: Array = [
		Vector2(-10, -26), Vector2(10, -26), Vector2(16, -8), Vector2(20, 14),
		Vector2(12, 28), Vector2(-12, 28), Vector2(-20, 14), Vector2(-16, -8),
	]
	Palette.shape(self, hull, _c(Palette.RED_DEEP), _c(Palette.ORANGE), 2.0)
	# Nose armour
	Palette.shape(self, [Vector2(-8, 14), Vector2(8, 14), Vector2(5, 31), Vector2(-5, 31)], _c(Palette.HULL_DARK), _c(Palette.HULL_DEEP), 1.4)
	# Cockpit + stripe
	Palette.shape(self, [Vector2(-6, -18), Vector2(6, -18), Vector2(4, -8), Vector2(-4, -8)], _c(Palette.COCKPIT), _c(Palette.COCKPIT_HI), 1.2)
	Palette.fill(self, [Vector2(-14, 2), Vector2(14, 2), Vector2(14, 6), Vector2(-14, 6)], _c(Palette.alpha(Palette.ORANGE_HOT, 0.75)))


func _draw_bomber() -> void:
	_flame(Vector2(-30, -14), 20.0, Palette.VIOLET, 3.4)
	_flame(Vector2(30, -14), 20.0, Palette.VIOLET, 3.4)
	_flame(Vector2(-12, -38), 15.0, Palette.VIOLET, 2.6)
	_flame(Vector2(12, -38), 15.0, Palette.VIOLET, 2.6)
	# Outer pods
	for sx in [-1.0, 1.0]:
		var pod: Array = [Vector2(24 * sx, -22), Vector2(38 * sx, -14), Vector2(38 * sx, 12), Vector2(24 * sx, 18)]
		Palette.shape(self, pod, _c(Palette.HULL_DEEP), _c(Palette.VIOLET), 1.6)
	# Main hull
	var hull: Array = [
		Vector2(0, 46), Vector2(18, 38), Vector2(34, 18), Vector2(40, -8),
		Vector2(34, -28), Vector2(16, -40), Vector2(-16, -40), Vector2(-34, -28),
		Vector2(-40, -8), Vector2(-34, 18), Vector2(-18, 38),
	]
	Palette.shape(self, hull, _c(Palette.VIOLET_DEEP), _c(Palette.VIOLET), 2.4)
	# Armour plates
	Palette.shape(self, [
		Vector2(0, 34), Vector2(14, 24), Vector2(22, 0), Vector2(16, -22),
		Vector2(0, -30), Vector2(-16, -22), Vector2(-22, 0), Vector2(-14, 24),
	], _c(Palette.HULL_DARK), _c(Palette.alpha(Palette.VIOLET, 0.7)), 1.4)
	# Core reactor
	draw_circle(Vector2(0, 2), 12.0, _c(Palette.VIOLET))
	draw_circle(Vector2(0, 2), 7.0, _c(Palette.GOLD))
	draw_circle(Vector2(0, 2), 3.4, Palette.alpha(Color.WHITE, 0.95))
	# Cockpit
	Palette.shape(self, [Vector2(0, 30), Vector2(4, 22), Vector2(3, 14), Vector2(-3, 14), Vector2(-4, 22)], _c(Palette.COCKPIT), _c(Palette.COCKPIT_HI), 1.2)


func _draw_sentinel() -> void:
	# Rotating outer ring segments
	draw_arc(Vector2.ZERO, 25.0, _spin, _spin + 1.9, 22, _c(Palette.ORANGE), 3.2, true)
	draw_arc(Vector2.ZERO, 25.0, _spin + PI, _spin + PI + 1.9, 22, _c(Palette.alpha(Palette.ORANGE, 0.6)), 2.2, true)
	draw_arc(Vector2.ZERO, 18.0, -_spin * 1.6, -_spin * 1.6 + 1.5, 18, _c(Palette.alpha(Palette.CYAN, 0.5)), 1.6, true)
	# Claws
	for i in 4:
		var a := _spin * 0.35 + float(i) * PI * 0.5
		var dir := Vector2.from_angle(a)
		draw_line(dir * 10.0, dir * 26.0, _c(Palette.HULL_DEEP), 4.0, true)
		draw_circle(dir * 26.0, 3.2, _c(Palette.ORANGE_HOT))
	# Body
	var body: Array = []
	for i in 6:
		body.append(Vector2.from_angle(float(i) * TAU / 6.0 + PI / 6.0) * 14.0)
	Palette.shape(self, body, _c(Palette.HULL_DARK), _c(Palette.ORANGE), 1.8)
	draw_circle(Vector2.ZERO, 7.0, _c(Palette.GOLD))
	draw_circle(Vector2.ZERO, 3.2, Palette.alpha(Color.WHITE, 0.95))


func _draw_elite() -> void:
	_flame(Vector2(-5, -22), 18.0, Palette.VIOLET, 3.0)
	_flame(Vector2(5, -22), 18.0, Palette.VIOLET, 3.0)
	# Scythe wings
	var wing: Array = [Vector2(-6, -4), Vector2(-31, -25), Vector2(-35, -8), Vector2(-21, 15), Vector2(-10, 10)]
	Palette.shape(self, wing, _c(Palette.VIOLET_DEEP), _c(Palette.VIOLET), 1.8)
	Palette.shape(self, Palette.mirror_x(wing), _c(Palette.VIOLET_DEEP), _c(Palette.VIOLET), 1.8)
	# Gold accents on wings
	Palette.fill(self, [Vector2(-10, -2), Vector2(-30, -20), Vector2(-29, -14), Vector2(-12, 4)], _c(Palette.GOLD))
	Palette.fill(self, [Vector2(10, -2), Vector2(30, -20), Vector2(29, -14), Vector2(12, 4)], _c(Palette.GOLD))
	# Hull
	var body: Array = [Vector2(0, 28), Vector2(6, 10), Vector2(8, -10), Vector2(4, -24), Vector2(-4, -24), Vector2(-8, -10), Vector2(-6, 10)]
	Palette.shape(self, body, _c(Palette.HULL_DARK), _c(Palette.VIOLET), 2.0)
	Palette.shape(self, [Vector2(0, 13), Vector2(3, 4), Vector2(2, -5), Vector2(0, -9), Vector2(-2, -5), Vector2(-3, 4)], _c(Palette.COCKPIT), _c(Palette.COCKPIT_HI), 1.3)
	draw_circle(Vector2(0, 20), 2.4, _c(Palette.GOLD))
