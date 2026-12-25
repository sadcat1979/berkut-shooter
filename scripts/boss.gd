class_name BossShip
extends Node2D
## Final boss: the flagship "Gorgon" with four escort satellites.
## Three phases, escalating bullet patterns.

signal phase_changed(phase: int)
signal hp_changed(hp: float)
signal boss_died()

const MAX_HP := 2800.0
const HIT_SHAPES := [
	[Vector2(0, 12), 78.0],
	[Vector2(-118, -8), 52.0],
	[Vector2(118, -8), 52.0],
	[Vector2(0, -66), 46.0],
	[Vector2(0, 78), 40.0],
]

var hp: float = MAX_HP
var max_hp: float = MAX_HP
var phase: int = 1
var dead: bool = false
var engaged: bool = false

var t: float = 0.0
var fire_timer: float = 1.6
var side_timer: float = 3.2
var spiral_timer: float = 0.0
var spiral_angle: float = 0.0
var _flash: float = 0.0
var _pulse: float = 0.0
var satellites: Array = []


func _ready() -> void:
	add_to_group("enemy_targets")
	add_to_group("boss")
	z_index = 4
	position = Vector2(270.0, -300.0)
	max_hp = MAX_HP * Settings.boss_hp_mult
	hp = max_hp
	_spawn_satellites()


func _exit_tree() -> void:
	remove_from_group("enemy_targets")
	remove_from_group("boss")


func is_engaged() -> bool:
	return engaged and not dead


func hit_test(pos: Vector2) -> bool:
	for shape in HIT_SHAPES:
		var center: Vector2 = global_position + shape[0]
		if pos.distance_to(center) <= shape[1]:
			return true
	return false


func take_hit(dmg: float, _pos: Vector2) -> void:
	if dead:
		return
	hp -= dmg
	_flash = 1.0
	hp_changed.emit(hp)
	if hp <= 0.0:
		_die()
		return
	var new_phase := 1
	if hp <= max_hp * 0.33:
		new_phase = 3
	elif hp <= max_hp * 0.66:
		new_phase = 2
	if new_phase != phase:
		phase = new_phase
		phase_changed.emit(phase)
		Audio.play("boss_phase", -1.0)
		var fx := get_tree().get_first_node_in_group("fx_layer")
		if fx != null:
			for shape in HIT_SHAPES:
				fx.spawn("explosion_big", global_position + shape[0], Palette.ORANGE, 1.2)
		var game := get_tree().get_first_node_in_group("game")
		if game != null and game.has_method("on_boss_phase"):
			game.on_boss_phase(phase)


func _process(delta: float) -> void:
	_pulse += delta
	_flash = maxf(0.0, _flash - delta * 7.0)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if dead:
		return
	t += delta

	if not engaged:
		position.y = minf(position.y + 150.0 * delta, 172.0)
		if position.y >= 171.0:
			engaged = true
			fire_timer = 1.1
			side_timer = 2.6
		return

	# Movement: slow sweep across the top of the screen
	position.x = 270.0 + sin(t * 0.55) * 132.0
	position.y = 172.0 + sin(t * 0.9) * 16.0

	if phase == 3:
		spiral_timer -= delta
		if spiral_timer <= 0.0:
			spiral_timer = 0.15
			spiral_angle += 0.43
			_fire_spiral()

	fire_timer -= delta
	if fire_timer <= 0.0:
		match phase:
			1:
				_fire_fan(5, 0.34, 215.0)
				fire_timer = 1.5
			2:
				_fire_fan(7, 0.42, 230.0)
				fire_timer = 1.25
			3:
				_fire_fan(9, 0.52, 245.0)
				fire_timer = 1.8

	side_timer -= delta
	if side_timer <= 0.0:
		match phase:
			1:
				_fire_side(3, 0.2, 250.0)
				side_timer = 3.2
			2:
				_fire_side(4, 0.3, 265.0)
				side_timer = 2.4
			3:
				_fire_side(5, 0.42, 280.0)
				side_timer = 1.7


func _spawn_satellites() -> void:
	var aegis_l := BossSatellite.make(BossSatellite.Kind.AEGIS, PI * 0.85, 0.42)
	var sting_l := BossSatellite.make(BossSatellite.Kind.STING, PI * 1.15, 0.42)
	var sting_r := BossSatellite.make(BossSatellite.Kind.STING, PI * 0.15, -0.42)
	var aegis_r := BossSatellite.make(BossSatellite.Kind.AEGIS, PI * -0.15, -0.42)
	satellites = [aegis_l, sting_l, sting_r, aegis_r]
	for s in satellites:
		add_child(s)


func _fire_fan(count: int, spread: float, speed: float) -> void:
	var layer := get_tree().get_first_node_in_group("bullet_layer")
	if layer == null:
		return
	var origin := global_position + Vector2(0, 92.0)
	for i in count:
		var k := 0.0 if count == 1 else (float(i) / float(count - 1) - 0.5)
		var a := PI * 0.5 + k * spread * 2.0
		layer.enemy_shot(origin + Vector2(k * 40.0, 0.0), Vector2.from_angle(a) * speed, 14.0 * Settings.damage_mult, "plasma", Palette.VIOLET)
	Audio.play("enemy_shoot", -3.0, 0.8)


func _fire_side(count: int, spread: float, speed: float) -> void:
	var layer := get_tree().get_first_node_in_group("bullet_layer")
	if layer == null:
		return
	var player := get_tree().get_first_node_in_group("player")
	for sx in [-1.0, 1.0]:
		var origin := global_position + Vector2(118.0 * sx, 26.0)
		var base_angle := PI * 0.5
		if player != null and is_instance_valid(player) and not player.is_queued_for_deletion():
			var to: Vector2 = player.global_position - origin
			if to.length_squared() > 1.0:
				base_angle = to.angle()
		for i in count:
			var k := 0.0 if count == 1 else (float(i) / float(count - 1) - 0.5)
			var a := base_angle + k * spread * 2.0
			layer.enemy_shot(origin, Vector2.from_angle(a) * speed, 13.0 * Settings.damage_mult, "orb", Palette.ORANGE_HOT)
	Audio.play("enemy_shoot", -4.0, 1.0)


func _fire_spiral() -> void:
	var layer := get_tree().get_first_node_in_group("bullet_layer")
	if layer == null:
		return
	var origin := global_position + Vector2(0, 70.0)
	for i in 2:
		var a := spiral_angle + float(i) * PI
		layer.enemy_shot(origin, Vector2.from_angle(a) * 175.0, 12.0 * Settings.damage_mult, "orb", Palette.RED)


func _die() -> void:
	if dead:
		return
	dead = true
	remove_from_group("enemy_targets")
	remove_from_group("boss")

	for s in satellites:
		if is_instance_valid(s) and not s.is_queued_for_deletion():
			s.take_hit(9999.0, s.global_position)

	Audio.play("explode_big", 0.0, 0.8)
	_explode_sequence()


func _explode_sequence() -> void:
	var fx := get_tree().get_first_node_in_group("fx_layer")
	for i in 9:
		if not is_inside_tree():
			return
		if fx != null and is_instance_valid(fx):
			var shape: Array = HIT_SHAPES[randi() % HIT_SHAPES.size()]
			fx.spawn("boss_blast", global_position + shape[0], Palette.ORANGE, randf_range(0.9, 1.7))
			Audio.play("explode_big", -1.0, randf_range(0.85, 1.15))
		await get_tree().create_timer(0.17).timeout
	if not is_inside_tree():
		return
	if fx != null and is_instance_valid(fx):
		fx.spawn("boss_blast", global_position, Palette.CYAN, 2.6)
	Audio.play("explode_big", 1.0, 0.7)
	boss_died.emit()
	queue_free()


func _c(base: Color) -> Color:
	var tint: Color = Palette.VIOLET
	if phase == 2:
		tint = Palette.ORANGE
	elif phase == 3:
		tint = Palette.RED
	return Color(1.0, 0.95, 0.9).lerp(base.lerp(tint, 0.25), 1.0 - _flash)


func _draw() -> void:
	var glow_color: Color = Palette.VIOLET
	if phase == 2:
		glow_color = Palette.ORANGE
	elif phase == 3:
		glow_color = Palette.RED

	# --- Engine flames (four nozzles + wing thrusters) ---
	for sx in [-1.0, 1.0]:
		for x in [16.0, 34.0]:
			_draw_flame(Vector2(x * sx, -74.0), 26.0, glow_color, 5.0)
		_draw_flame(Vector2(150.0 * sx, -46.0), 20.0, glow_color, 4.0)

	# --- Wing shoulders ---
	for sx in [-1.0, 1.0]:
		var shoulder: Array = [
			Vector2(60 * sx, -46), Vector2(104 * sx, -62), Vector2(152 * sx, -40),
			Vector2(166 * sx, -2), Vector2(140 * sx, 30), Vector2(96 * sx, 38), Vector2(64 * sx, 22),
		]
		Palette.shape(self, shoulder, _c(Palette.HULL_DEEP), _c(glow_color), 2.4)
		# Armour ribs
		draw_line(Vector2(72 * sx, -40), Vector2(150 * sx, -30), _c(Palette.alpha(glow_color, 0.5)), 2.0, true)
		draw_line(Vector2(68 * sx, 12), Vector2(158 * sx, 8), _c(Palette.alpha(glow_color, 0.5)), 2.0, true)
		# Side cannon
		Palette.shape(self, [
			Vector2(112 * sx, 24), Vector2(126 * sx, 24), Vector2(124 * sx, 52), Vector2(114 * sx, 52),
		], _c(Palette.HULL_DEEP), _c(Palette.ORANGE_HOT), 1.6)
		draw_circle(Vector2(119 * sx, 52), 4.0, _c(Palette.ORANGE_HOT))

	# --- Main hull ---
	var hull: Array = [
		Vector2(0, 92), Vector2(22, 62), Vector2(34, 20), Vector2(38, -30),
		Vector2(28, -72), Vector2(-28, -72), Vector2(-38, -30), Vector2(-34, 20),
		Vector2(-22, 62),
	]
	Palette.shape(self, hull, _c(Palette.HULL_DARK), _c(glow_color), 2.8)

	# Hull plating
	for y in [-52.0, -18.0, 18.0, 50.0]:
		draw_line(Vector2(-26, y), Vector2(26, y), _c(Palette.alpha(glow_color, 0.35)), 1.6, true)

	# --- Nose wedge ---
	var nose: Array = [Vector2(0, 112), Vector2(16, 80), Vector2(9, 62), Vector2(-9, 62), Vector2(-16, 80)]
	Palette.shape(self, nose, _c(Palette.RED_DEEP), _c(Palette.ORANGE), 2.2)
	draw_line(Vector2(0, 108), Vector2(0, 66), _c(Palette.alpha(Palette.GOLD, 0.7)), 2.0, true)

	# --- Command bridge ---
	Palette.shape(self, [Vector2(-17, 40), Vector2(17, 40), Vector2(13, 68), Vector2(-13, 68)], _c(Palette.COCKPIT), _c(Palette.COCKPIT_HI), 1.6)
	draw_line(Vector2(-13, 54), Vector2(13, 54), _c(Palette.alpha(Color.WHITE, 0.35)), 1.2, true)

	# --- Reactor core ---
	var pulse := 0.85 + 0.15 * sin(_pulse * (3.0 + float(phase) * 1.6))
	draw_circle(Vector2(0, 0), 30.0 * pulse, _c(Palette.alpha(glow_color, 0.25)))
	draw_circle(Vector2(0, 0), 22.0 * pulse, _c(glow_color))
	draw_circle(Vector2(0, 0), 13.0 * pulse, _c(Palette.GOLD))
	draw_circle(Vector2(0, 0), 6.0 * pulse, Palette.alpha(Color.WHITE, 0.95))
	draw_arc(Vector2(0, 0), 34.0, _pulse * 1.2, _pulse * 1.2 + 2.2, 24, _c(Palette.alpha(glow_color, 0.7)), 2.4, true)
	draw_arc(Vector2(0, 0), 34.0, _pulse * 1.2 + PI, _pulse * 1.2 + PI + 2.2, 24, _c(Palette.alpha(glow_color, 0.7)), 2.4, true)


func _draw_flame(pos: Vector2, length: float, color: Color, width: float) -> void:
	var flick := 0.75 + 0.25 * sin(_pulse * 34.0 + pos.x)
	Palette.fill(self, [pos + Vector2(-width, 0), pos + Vector2(width, 0), pos + Vector2(0, -length * flick)], Palette.alpha(color, 0.4))
	Palette.fill(self, [pos + Vector2(-width * 0.6, 0), pos + Vector2(width * 0.6, 0), pos + Vector2(0, -length * flick * 0.7)], Palette.alpha(color, 0.85))
	Palette.fill(self, [pos + Vector2(-width * 0.25, 0), pos + Vector2(width * 0.25, 0), pos + Vector2(0, -length * flick * 0.4)], Palette.alpha(Color.WHITE, 0.8))
