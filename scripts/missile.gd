class_name Missile
extends Node2D
## Homing warhead fired by the missile upgrade. Locks onto the nearest enemy
## target and steers toward it, detonating with a small blast.

var damage: float = 34.0
var speed: float = 460.0
var turn_rate: float = 3.6
var radius: float = 8.0
var life: float = 4.5
var age: float = 0.0
var velocity: Vector2 = Vector2.ZERO
var target: Node = null
var _trail_t: float = 0.0


func _ready() -> void:
	add_to_group("missiles")
	z_index = 11
	rotation = 0.0


func _exit_tree() -> void:
	remove_from_group("missiles")


func _physics_process(delta: float) -> void:
	age += delta
	if age >= life:
		_explode()
		return

	if target == null or not is_instance_valid(target) or target.is_queued_for_deletion():
		target = _acquire()

	if target != null:
		var to: Vector2 = target.global_position - global_position
		if to.length_squared() > 1.0:
			var desired: Vector2 = to.normalized()
			var current: Vector2 = velocity.normalized() if velocity.length_squared() > 1.0 else Vector2.UP
			var blended: Vector2 = current.lerp(desired, clampf(turn_rate * delta, 0.0, 1.0)).normalized()
			velocity = blended * speed
	else:
		velocity = velocity.lerp(Vector2(0, -speed), clampf(2.0 * delta, 0.0, 1.0))

	position += velocity * delta

	var p := global_position
	if p.x < -30.0 or p.x > 570.0 or p.y < -50.0 or p.y > 1010.0:
		queue_free()
		return

	for t in get_tree().get_nodes_in_group("enemy_targets"):
		if not is_instance_valid(t) or t.is_queued_for_deletion():
			continue
		if t.hit_test(p):
			t.take_hit(damage, p)
			_explode()
			return

	queue_redraw()


func _acquire() -> Node:
	var best: Node = null
	var best_score := 1e18
	for t in get_tree().get_nodes_in_group("enemy_targets"):
		if not is_instance_valid(t) or t.is_queued_for_deletion():
			continue
		var to: Vector2 = t.global_position - global_position
		# Prefer enemies ahead (above) of the missile.
		var bias := to.y if to.y < 0.0 else to.y * 3.0
		var d: float = to.length() + absf(bias) * 0.35
		if d < best_score:
			best_score = d
			best = t
	return best


func _explode() -> void:
	var fx := get_tree().get_first_node_in_group("fx_layer")
	if fx != null:
		fx.spawn("explosion_small", global_position, Palette.VIOLET, 1.1)
	Audio.play("explode_small", -6.0, 1.2)
	queue_free()


func _draw() -> void:
	var c := Palette.VIOLET
	# Exhaust
	Palette.glow(self, Vector2(0, 12), 12.0, Palette.ORANGE_HOT, 0.35)
	# Body: local -Y is forward
	Palette.fill(self, [Vector2(0, -12), Vector2(4, -2), Vector2(4, 10), Vector2(-4, 10), Vector2(-4, -2)], c)
	Palette.fill(self, [Vector2(-4, 10), Vector2(-7, 13), Vector2(-4, 4)], Palette.alpha(Palette.ORANGE, 0.85))
	Palette.fill(self, [Vector2(4, 10), Vector2(7, 13), Vector2(4, 4)], Palette.alpha(Palette.ORANGE, 0.85))
	draw_circle(Vector2(0, -6), 2.0, Color.WHITE)
