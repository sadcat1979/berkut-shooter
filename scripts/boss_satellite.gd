class_name BossSatellite
extends Node2D
## Escort drone orbiting the flagship. Two roles: AEGIS (aimed bursts) and
## STING (close-range fans). Children of the boss, so they inherit its motion.

enum Kind { AEGIS, STING }

var kind: int = Kind.AEGIS
var hp: float = 150.0
var max_hp: float = 150.0
var hit_radius: float = 22.0
var score_value: int = 400
var contact_damage: float = 26.0
var dead: bool = false

var orbit_angle: float = 0.0
var orbit_speed: float = 0.55
var orbit_radius: Vector2 = Vector2(200.0, 112.0)
var bob: float = 0.0

var fire_timer: float = 1.5
var burst_left: int = 0
var burst_cd: float = 0.0
var _spin: float = 0.0
var _flash: float = 0.0
var _t: float = 0.0


static func make(kind_id: int, angle: float, speed: float) -> BossSatellite:
	var s := BossSatellite.new()
	s.kind = kind_id
	s.orbit_angle = angle
	s.orbit_speed = speed
	if kind_id == Kind.AEGIS:
		s.hp = 150.0
		s.hit_radius = 22.0
		s.score_value = 400
		s.fire_timer = 1.6
	else:
		s.hp = 110.0
		s.hit_radius = 20.0
		s.score_value = 350
		s.fire_timer = 1.1
	s.hp *= Settings.hp_mult
	s.max_hp = s.hp
	s.contact_damage *= Settings.damage_mult
	return s


func _ready() -> void:
	add_to_group("enemy_targets")
	z_index = 6
	position = Vector2.from_angle(orbit_angle) * orbit_radius


func _exit_tree() -> void:
	remove_from_group("enemy_targets")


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
	_flash = maxf(0.0, _flash - delta * 7.0)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if dead:
		return
	_t += delta
	orbit_angle += orbit_speed * delta
	bob = sin(_t * 1.7 + orbit_angle) * 8.0
	position = Vector2.from_angle(orbit_angle) * orbit_radius + Vector2(0, 60 + bob)
	_spin += delta * 1.8

	var boss := get_parent()
	if boss != null and boss.has_method("is_engaged") and not boss.is_engaged():
		return

	if burst_left > 0:
		burst_cd -= delta
		if burst_cd <= 0.0:
			_fire()
			burst_left -= 1
			burst_cd = 0.16
	else:
		fire_timer -= delta
		if fire_timer <= 0.0:
			_fire()
			burst_left = 1 if kind == Kind.AEGIS else 0
			fire_timer = 2.6 if kind == Kind.AEGIS else 1.9

	# Contact damage
	var player := get_tree().get_first_node_in_group("player")
	if player != null and is_instance_valid(player) and not player.is_queued_for_deletion():
		if player.is_vulnerable() and global_position.distance_to(player.global_position) < hit_radius * 0.85 + player.hit_radius:
			player.take_hit(contact_damage)
			take_hit(999.0, player.global_position)


func _fire() -> void:
	var layer := get_tree().get_first_node_in_group("bullet_layer")
	if layer == null:
		return
	var player := get_tree().get_first_node_in_group("player")
	var down := Vector2(0.0, 1.0)
	if player != null and is_instance_valid(player) and not player.is_queued_for_deletion():
		var to: Vector2 = player.global_position - global_position
		if to.length_squared() > 1.0:
			down = to.normalized()
	if kind == Kind.AEGIS:
		layer.enemy_shot(global_position + down * 24.0, down * 270.0, 12.0 * Settings.damage_mult, "orb", Palette.CYAN)
		Audio.play("enemy_shoot", -7.0, 1.2)
	else:
		for a in [-0.28, 0.0, 0.28]:
			layer.enemy_shot(global_position + down * 20.0, Vector2.from_angle(down.angle() + a) * 235.0, 12.0 * Settings.damage_mult, "shard", Palette.ORANGE)
		Audio.play("enemy_shoot", -6.0, 1.0)


func _die() -> void:
	if dead:
		return
	dead = true
	remove_from_group("enemy_targets")
	var fx := get_tree().get_first_node_in_group("fx_layer")
	if fx != null:
		fx.spawn("explosion_big", global_position, Palette.ORANGE, 1.6)
	Audio.play("explode_big", -2.0, 1.0)
	var game := get_tree().get_first_node_in_group("game")
	if game != null and game.has_method("_on_enemy_killed"):
		game._on_enemy_killed(self)
	queue_free()


func _c(base: Color) -> Color:
	return Color(1.0, 0.96, 0.9).lerp(base, 1.0 - _flash)


func _draw() -> void:
	if kind == Kind.AEGIS:
		_draw_aegis()
	else:
		_draw_sting()
	# Small health bar
	if hp < max_hp:
		var w := hit_radius * 1.8
		var k := clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(-w * 0.5, -hit_radius - 9.0, w, 3.0), Palette.alpha(Palette.HULL_DEEP, 0.85))
		draw_rect(Rect2(-w * 0.5, -hit_radius - 9.0, w * k, 3.0), Palette.alpha(Palette.CYAN, 0.95))


func _draw_aegis() -> void:
	# Shield ring segments
	draw_arc(Vector2.ZERO, 24.0, _spin, _spin + 2.2, 24, _c(Palette.CYAN), 3.4, true)
	draw_arc(Vector2.ZERO, 24.0, _spin + PI, _spin + PI + 2.2, 24, _c(Palette.alpha(Palette.CYAN, 0.55)), 2.4, true)
	draw_arc(Vector2.ZERO, 17.0, -_spin * 1.4, -_spin * 1.4 + 1.6, 16, _c(Palette.alpha(Palette.CYAN_SOFT, 0.45)), 1.6, true)
	# Hull
	var body: Array = []
	for i in 6:
		body.append(Vector2.from_angle(float(i) * TAU / 6.0) * 13.0)
	Palette.shape(self, body, _c(Palette.HULL_DARK), _c(Palette.CYAN), 1.8)
	draw_circle(Vector2.ZERO, 6.0, _c(Palette.CYAN))
	draw_circle(Vector2.ZERO, 2.8, Palette.alpha(Color.WHITE, 0.95))


func _draw_sting() -> void:
	# Engine glow above
	Palette.fill(self, [Vector2(-3, -14), Vector2(3, -14), Vector2(0, -26)], Palette.alpha(Palette.ORANGE, 0.8))
	# Wings
	var wing: Array = [Vector2(-5, 0), Vector2(-22, -10), Vector2(-19, 4), Vector2(-7, 12)]
	Palette.shape(self, wing, _c(Palette.RED_DEEP), _c(Palette.ORANGE), 1.4)
	Palette.shape(self, Palette.mirror_x(wing), _c(Palette.RED_DEEP), _c(Palette.ORANGE), 1.4)
	# Dart hull
	var body: Array = [Vector2(0, 20), Vector2(5, 6), Vector2(6, -12), Vector2(3, -16), Vector2(-3, -16), Vector2(-6, -12), Vector2(-5, 6)]
	Palette.shape(self, body, _c(Palette.RED), _c(Palette.GOLD), 1.6)
	draw_circle(Vector2(0, 2), 3.0, _c(Palette.GOLD))
	draw_circle(Vector2(0, 2), 1.4, Palette.alpha(Color.WHITE, 0.9))
