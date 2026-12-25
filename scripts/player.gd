class_name PlayerShip
extends Node2D
## Player fighter — a Su-47 "Berkut" style jet with forward-swept wings.
## Twin cannons sit under the wing roots, so every shot leaves from under the wings.
## Weapon upgrades live in WeaponSystem: forward guns, wingtip side pods and homing missiles.

signal died()

const GUN_LEFT := Vector2(-26.5, -20.0)
const GUN_RIGHT := Vector2(26.5, -20.0)
const SIDE_LEFT := Vector2(-34.0, -8.0)
const SIDE_RIGHT := Vector2(34.0, -8.0)
const BOUNDS := Rect2(32.0, 122.0, 476.0, 778.0)

var speed: float = 360.0
var max_hp: float = 100.0
var hp: float = 100.0
var hit_radius: float = 9.0
var invuln: float = 0.0
var alive: bool = true
## When true the ship is only decoration (title screen): no input, no firing.
var decorative: bool = false

var weapons: WeaponSystem = WeaponSystem.new()

var _vel: Vector2 = Vector2.ZERO
var _tilt: float = 0.0
var _time: float = 0.0
var _mouse_mode: bool = false
var _last_mouse: Vector2 = Vector2.ZERO
## Touch input state: while a finger is on the screen the ship flies to it
## and fires continuously (mobile web builds do not always emulate a mouse button).
var _touch_fire: bool = false
var _touch_index: int = -1
var _touch_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	if not decorative:
		add_to_group("player")
	weapons.step = Settings.score_step
	weapons.next_score_step = Settings.score_step
	hp = max_hp
	_last_mouse = get_viewport().get_mouse_position()
	position.x = clampf(position.x, BOUNDS.position.x, BOUNDS.end.x)
	position.y = clampf(position.y, BOUNDS.position.y, BOUNDS.end.y)


func _input(event: InputEvent) -> void:
	if not alive or decorative:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touch_index = st.index
			_touch_pos = st.position
			_touch_fire = true
			_mouse_mode = true
		elif st.index == _touch_index:
			_touch_fire = false
			_touch_index = -1
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _touch_index == -1 or sd.index == _touch_index:
			_touch_index = sd.index
			_touch_pos = sd.position
			_touch_fire = true
			_mouse_mode = true


func _unhandled_input(event: InputEvent) -> void:
	if not alive or decorative:
		return
	if event is InputEventMouseMotion:
		# Any real pointer movement switches the ship to pointer-following mode.
		if (event as InputEventMouseMotion).relative.length_squared() > 0.0001:
			_mouse_mode = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_mouse_mode = true


func is_vulnerable() -> bool:
	return alive and invuln <= 0.0


func is_max_weapons() -> bool:
	return weapons.level >= WeaponSystem.MAX_LEVEL \
		and weapons.side_level >= WeaponSystem.SIDE_LEVELS.size() \
		and weapons.missile_level >= WeaponSystem.MISSILE_LEVELS.size()


## Applies a pickup module. Called by the game controller.
func apply_pickup(kind: String) -> String:
	var result := weapons.apply(kind)
	if kind == "repair":
		heal(30.0)
	return result


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func _physics_process(delta: float) -> void:
	if not alive or decorative:
		return
	_time += delta
	invuln = maxf(0.0, invuln - delta)
	weapons.gun_timer = maxf(0.0, weapons.gun_timer - delta)
	weapons.side_timer = maxf(0.0, weapons.side_timer - delta)
	weapons.missile_timer = maxf(0.0, weapons.missile_timer - delta)

	var prev := position
	var key_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	# Pointer tracking does not depend on GUI event routing: any real movement
	# of the cursor (mouse, or touch drag emulated as mouse on the web) puts
	# the ship into follow-the-pointer mode.
	var mouse_pos := get_viewport().get_mouse_position()
	if mouse_pos.distance_squared_to(_last_mouse) > 0.25:
		_mouse_mode = true
	_last_mouse = mouse_pos

	if key_dir.length_squared() > 0.01:
		_mouse_mode = false
		var target_vel := key_dir.limit_length(1.0) * speed
		_vel = _vel.lerp(target_vel, 1.0 - exp(-20.0 * delta))
		position += _vel * delta
	elif _mouse_mode:
		# Viewport coordinates map 1:1 to the playfield, and (unlike the global
		# mouse position) they are not shifted by screen shake.
		var target := _touch_pos if _touch_fire else mouse_pos
		target.x = clampf(target.x, BOUNDS.position.x, BOUNDS.end.x)
		target.y = clampf(target.y, BOUNDS.position.y, BOUNDS.end.y)
		position = position.lerp(target, 1.0 - exp(-22.0 * delta))
		_vel = (position - prev) / maxf(delta, 0.0001)
	else:
		_vel = _vel.lerp(Vector2.ZERO, 1.0 - exp(-16.0 * delta))
		position += _vel * delta

	position.x = clampf(position.x, BOUNDS.position.x, BOUNDS.end.x)
	position.y = clampf(position.y, BOUNDS.position.y, BOUNDS.end.y)

	# A held finger fires continuously, exactly like holding the fire button.
	if Input.is_action_pressed("fire") or _touch_fire:
		_try_fire()


func _process(delta: float) -> void:
	if not alive:
		return
	if decorative:
		_time += delta
		_tilt = sin(_time * 0.9) * 0.07
		queue_redraw()
		return
	var target_tilt := clampf(_vel.x / speed, -1.0, 1.0) * 0.17
	_tilt = lerpf(_tilt, target_tilt, 1.0 - exp(-12.0 * delta))
	modulate.a = (0.5 + 0.5 * absf(sin(invuln * 30.0))) if invuln > 0.0 else 1.0
	if weapons.last_upgrade_t > 0.0:
		weapons.last_upgrade_t = maxf(0.0, weapons.last_upgrade_t - delta)
	queue_redraw()


# --------------------------------------------------------------------------
# Firing
# --------------------------------------------------------------------------
func _try_fire() -> void:
	var layer := get_tree().get_first_node_in_group("bullet_layer")
	if layer == null:
		return
	var any := false
	if weapons.gun_timer <= 0.0:
		_fire_guns(layer)
		any = true
	if weapons.side_level > 0 and weapons.side_timer <= 0.0:
		_fire_side(layer)
		any = true
	if weapons.missile_level > 0 and weapons.missile_timer <= 0.0:
		_fire_missiles()
		any = true
	if any:
		Audio.play("shoot", -5.0, randf_range(0.95, 1.06))


func _fire_guns(layer: BulletLayer) -> void:
	var cfg: Dictionary = weapons.gun_config()
	weapons.gun_timer = float(cfg.interval)
	var speed: float = float(cfg.speed)
	var dmg: float = float(cfg.damage)
	var col := weapons.color()
	var fx := get_tree().get_first_node_in_group("fx_layer")

	match weapons.level:
		1:
			# Twin wing-root cannons.
			layer.player_shot(global_position + GUN_LEFT, Vector2(0, -speed), dmg, col)
			layer.player_shot(global_position + GUN_RIGHT, Vector2(0, -speed), dmg, col)
			if fx != null:
				fx.spawn("muzzle", global_position + GUN_LEFT, col, 0.75)
				fx.spawn("muzzle", global_position + GUN_RIGHT, col, 0.75)
		2:
			# Tighter, faster twin stream.
			layer.player_shot(global_position + GUN_LEFT, Vector2(0, -speed), dmg, col)
			layer.player_shot(global_position + GUN_RIGHT, Vector2(0, -speed), dmg, col)
			if fx != null:
				fx.spawn("muzzle", global_position + GUN_LEFT, col, 0.8)
				fx.spawn("muzzle", global_position + GUN_RIGHT, col, 0.8)
		3:
			# Quad: each cannon fires a paired, slightly splayed bolt.
			for sx in [-1.0, 1.0]:
				var base: Vector2 = GUN_LEFT if sx < 0.0 else GUN_RIGHT
				layer.player_shot(global_position + base, Vector2.from_angle(-PI * 0.5 - 0.06 * sx) * speed, dmg, col)
				layer.player_shot(global_position + base + Vector2(0, 4), Vector2.from_angle(-PI * 0.5 + 0.06 * sx) * speed, dmg, col)
				if fx != null:
					fx.spawn("muzzle", global_position + base, col, 0.9)
		4:
			# Vulcan: wide fan from both cannons plus a straight stream.
			for sx in [-1.0, 1.0]:
				var base2: Vector2 = GUN_LEFT if sx < 0.0 else GUN_RIGHT
				layer.player_shot(global_position + base2, Vector2.from_angle(-PI * 0.5 - 0.11 * sx) * speed, dmg, col)
				layer.player_shot(global_position + base2, Vector2.from_angle(-PI * 0.5 - 0.04 * sx) * speed, dmg, col)
				if fx != null:
					fx.spawn("muzzle", global_position + base2, col, 1.0)
		5:
			# Maximum: dense wall of fire from the wing roots.
			for sx in [-1.0, 1.0]:
				var base3: Vector2 = GUN_LEFT if sx < 0.0 else GUN_RIGHT
				layer.player_shot(global_position + base3, Vector2(0, -speed), dmg, col)
				layer.player_shot(global_position + base3, Vector2.from_angle(-PI * 0.5 - 0.10 * sx) * speed, dmg, col)
				layer.player_shot(global_position + base3 + Vector2(0, 5), Vector2.from_angle(-PI * 0.5 + 0.07 * sx) * speed * 0.96, dmg, col)
				if fx != null:
					fx.spawn("muzzle", global_position + base3, col, 1.15)


func _fire_side(layer: BulletLayer) -> void:
	var cfg: Dictionary = weapons.side_config()
	weapons.side_timer = float(cfg.interval)
	var speed: float = float(cfg.speed)
	var dmg: float = float(cfg.damage)
	var spread: float = float(cfg.spread)
	var col := weapons.side_color()
	# Wingtip pods fire diagonally outward-forward; higher levels add a straight shot.
	for sx in [-1.0, 1.0]:
		var pos: Vector2 = SIDE_LEFT if sx < 0.0 else SIDE_RIGHT
		layer.player_shot(global_position + pos, Vector2.from_angle(-PI * 0.5 - spread * sx) * speed, dmg, col)
		if weapons.side_level >= 2:
			layer.player_shot(global_position + pos, Vector2.from_angle(-PI * 0.5 - spread * 0.45 * sx) * speed, dmg, col)


func _fire_missiles() -> void:
	var cfg: Dictionary = weapons.missile_config()
	weapons.missile_timer = float(cfg.interval)
	for sx in [-1.0, 1.0]:
		var m := Missile.new()
		m.damage = float(cfg.damage)
		m.speed = float(cfg.speed)
		m.turn_rate = float(cfg.turn)
		m.position = global_position + Vector2(22.0 * sx, -4.0)
		m.velocity = Vector2(90.0 * sx, -float(cfg.speed) * 0.55)
		m.rotation = m.velocity.angle() + PI * 0.5
		add_sibling(m)
	Audio.play("enemy_shoot", -10.0, 1.5)


func take_hit(dmg: float) -> void:
	if not alive or invuln > 0.0:
		return
	hp = maxf(0.0, hp - dmg)
	invuln = Settings.invuln_time
	Audio.play("player_hit", -1.0)

	var fx := get_tree().get_first_node_in_group("fx_layer")
	if fx != null:
		fx.spawn("spark", global_position, Palette.CYAN, 1.8)

	var game := get_tree().get_first_node_in_group("game")
	if game != null and game.has_method("on_player_hit"):
		game.on_player_hit(dmg)

	if hp <= 0.0:
		_die()


func _die() -> void:
	alive = false
	remove_from_group("player")
	visible = false
	_touch_fire = false
	_touch_index = -1
	var fx := get_tree().get_first_node_in_group("fx_layer")
	if fx != null:
		fx.spawn("player_death", global_position, Palette.CYAN, 1.0)
	Audio.play("explode_big", 0.0, 0.9)
	died.emit()


# --------------------------------------------------------------------------
# Drawing (all shapes come from ShipArt so the menu preview matches)
# --------------------------------------------------------------------------
func _draw() -> void:
	draw_set_transform(Vector2.ZERO, _tilt, Vector2.ONE)

	var accent := weapons.color()
	var hull := Palette.HULL_LIGHT
	var line := Palette.HULL_DEEP

	ShipArt.draw_engines(self, _time, _vel.y, speed, Palette.CYAN)
	ShipArt.draw_wings(self, accent, Palette.HULL_MID)

	# Wingtip side pods appear once the side upgrade is installed.
	if weapons.side_level > 0:
		var sc := weapons.side_color()
		for sx in [-1.0, 1.0]:
			var x: float = sx
			Palette.shape(self, [
				Vector2(31 * x, -13), Vector2(38 * x, -14), Vector2(38 * x, -5), Vector2(32 * x, -3),
			], Palette.HULL_DEEP, Palette.alpha(sc, 0.85), 1.3)
			draw_circle(Vector2(35 * x, -8), 2.6, sc)
			if weapons.side_level >= 3:
				draw_circle(Vector2(35 * x, -8), 1.2, Color.WHITE)

	ShipArt.draw_fuselage(self, hull, line)
	ShipArt.draw_guns(self, accent, Palette.alpha(Palette.CYAN_SOFT, 0.9))

	# Extra gun heat glow on high levels
	if weapons.level >= 3:
		var g := 0.5 + 0.5 * sin(_time * 20.0)
		for sx in [-1.0, 1.0]:
			draw_circle(Vector2(26.5 * sx, -21.5), 3.0 + g * 1.6, Palette.alpha(accent, 0.35))

	# Missile pods under the wings once the missile upgrade is installed.
	if weapons.missile_level > 0:
		var mc := weapons.missile_color()
		for sx in [-1.0, 1.0]:
			var x2: float = sx
			Palette.shape(self, [
				Vector2(18 * x2, 2), Vector2(24 * x2, 1), Vector2(24 * x2, 10), Vector2(18 * x2, 11),
			], Palette.HULL_DARK, Palette.alpha(mc, 0.85), 1.2)
			draw_circle(Vector2(21 * x2, 11), 2.2, mc)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
