class_name Bullet
extends Node2D
## A projectile. team 0 = player, team 1 = enemies. Drawn in local space:
## local -Y points along the velocity vector.

var velocity: Vector2 = Vector2.ZERO
var damage: float = 10.0
var team: int = 0
var radius: float = 5.0
var kind: String = "laser"
var color: Color = Palette.CYAN
var life: float = 5.0
var age: float = 0.0


func _ready() -> void:
	z_index = 10


func _physics_process(delta: float) -> void:
	age += delta
	if age >= life:
		queue_free()
		return
	position += velocity * delta

	var p := global_position
	if p.x < -40.0 or p.x > 580.0 or p.y < -60.0 or p.y > 1020.0:
		queue_free()
		return

	if team == 0:
		for target in get_tree().get_nodes_in_group("enemy_targets"):
			if not is_instance_valid(target) or target.is_queued_for_deletion():
				continue
			if target.hit_test(p):
				target.take_hit(damage, p)
				_impact()
				queue_free()
				return
	else:
		var player := get_tree().get_first_node_in_group("player")
		if player != null and is_instance_valid(player) and not player.is_queued_for_deletion():
			if player.is_vulnerable() and p.distance_to(player.global_position) < radius + player.hit_radius:
				player.take_hit(damage)
				_impact()
				queue_free()
				return


func _impact() -> void:
	var fx := get_tree().get_first_node_in_group("fx_layer")
	if fx != null:
		fx.spawn("spark", global_position, color, clampf(radius / 5.0, 0.7, 1.6))


func _draw() -> void:
	match kind:
		"laser":
			# Twin-cannon bolt: long cyan streak with a white-hot core.
			draw_line(Vector2(0, 18), Vector2(0, -22), Palette.alpha(color, 0.20), 12.0, true)
			draw_line(Vector2(0, 15), Vector2(0, -19), Palette.alpha(color, 0.88), 6.0, true)
			draw_line(Vector2(0, 12), Vector2(0, -16), Palette.alpha(Palette.CYAN_SOFT, 0.95), 3.2, true)
			draw_line(Vector2(0, 10), Vector2(0, -13), Color.WHITE, 1.6, true)
		"orb":
			draw_circle(Vector2.ZERO, radius * 2.3, Palette.alpha(color, 0.16))
			draw_circle(Vector2.ZERO, radius * 1.55, Palette.alpha(color, 0.34))
			draw_circle(Vector2.ZERO, radius, Palette.alpha(color, 0.95))
			draw_circle(Vector2.ZERO, radius * 0.5, Palette.alpha(Color.WHITE, 0.92))
		"shard":
			var pts: Array = [Vector2(0, 13), Vector2(5, 0), Vector2(0, -11), Vector2(-5, 0)]
			Palette.fill(self, pts, Palette.alpha(color, 0.9))
			Palette.outline(self, pts, Palette.alpha(Color.WHITE, 0.55), 1.2)
			draw_circle(Vector2.ZERO, 2.2, Color.WHITE)
		"plasma":
			draw_circle(Vector2.ZERO, radius * 2.2, Palette.alpha(color, 0.16))
			var pts2: Array = [Vector2(0, 14), Vector2(8, 0), Vector2(0, -13), Vector2(-8, 0)]
			Palette.fill(self, pts2, Palette.alpha(color, 0.92))
			Palette.outline(self, pts2, Palette.alpha(Color.WHITE, 0.65), 1.5)
			draw_circle(Vector2.ZERO, 3.4, Color.WHITE)
		"heavy":
			draw_circle(Vector2.ZERO, radius * 2.4, Palette.alpha(color, 0.16))
			draw_circle(Vector2.ZERO, radius * 1.6, Palette.alpha(color, 0.36))
			draw_circle(Vector2.ZERO, radius, Palette.alpha(color, 0.96))
			draw_arc(Vector2.ZERO, radius * 0.7, 0.0, TAU, 20, Palette.alpha(Color.WHITE, 0.75), 2.0, true)
			draw_circle(Vector2.ZERO, radius * 0.36, Color.WHITE)
		_:
			draw_circle(Vector2.ZERO, radius, color)
