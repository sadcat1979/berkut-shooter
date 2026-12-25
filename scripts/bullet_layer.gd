class_name BulletLayer
extends Node2D
## Spawns and stores all projectiles. Bullets test themselves against targets.

const SCREEN_W := 540.0
const SCREEN_H := 960.0


func _ready() -> void:
	add_to_group("bullet_layer")


func spawn(team: int, pos: Vector2, velocity: Vector2, damage: float, radius: float, kind: String, color: Color, life: float = 5.0) -> Bullet:
	var b := Bullet.new()
	b.team = team
	b.position = pos
	b.velocity = velocity
	b.damage = damage
	b.radius = radius
	b.kind = kind
	b.color = color
	b.life = life
	b.rotation = velocity.angle() + PI * 0.5
	add_child(b)
	return b


## Player cannon shot fired from under the wings (colour follows the gun level).
func player_shot(pos: Vector2, velocity: Vector2, damage: float = 10.0, color: Color = Palette.CYAN) -> Bullet:
	return spawn(0, pos, velocity, damage, 5.0, "laser", color)


func enemy_shot(pos: Vector2, velocity: Vector2, damage: float = 12.0, kind: String = "orb", color: Color = Palette.ORANGE) -> Bullet:
	var r := 7.0
	if kind == "plasma":
		r = 9.5
	elif kind == "heavy":
		r = 13.0
	elif kind == "shard":
		r = 6.0
	return spawn(1, pos, velocity, damage, r, kind, color)


func clear_all() -> void:
	for c in get_children():
		c.queue_free()
