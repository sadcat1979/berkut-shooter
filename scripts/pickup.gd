class_name Pickup
extends Node2D
## Floating weapon upgrade module. Drifts downward with a gentle sway and is
## collected by flying over it.

enum Kind { GUN, SIDE, MISSILE, REPAIR, SCORE }


var kind: int = Kind.GUN
var label: String = "ОРУДИЕ"
var value: int = 0
var speed: float = 105.0
var magnet_radius: float = 92.0
var hit_radius: float = 20.0
var age: float = 0.0
var life: float = 13.0
var taken: bool = false
var phase: float = 0.0


static func make(kind_id: int, label_text: String, value_int: int) -> Pickup:
	var p := Pickup.new()
	p.kind = kind_id
	p.label = label_text
	p.value = value_int
	match kind_id:
		Kind.REPAIR:
			p.speed = 90.0
		Kind.SCORE:
			p.speed = 120.0
	return p


func _ready() -> void:
	add_to_group("pickups")
	z_index = 8
	phase = randf() * TAU


func _exit_tree() -> void:
	remove_from_group("pickups")


func is_collectible() -> bool:
	return not taken


func take() -> void:
	taken = true


func _process(delta: float) -> void:
	age += delta
	if taken:
		queue_free()
		return
	if age > life:
		queue_free()
		return
	queue_redraw()

	# Blink during the last two seconds.
	modulate.a = 1.0 if age < life - 2.0 else (0.35 + 0.65 * absf(sin(age * 18.0)))


func _physics_process(delta: float) -> void:
	if taken:
		return
	position.y += speed * delta
	position.x += sin(age * 2.2 + phase) * 26.0 * delta

	if position.y > 1010.0:
		queue_free()
		return

	# Drift toward the player once they are close enough.
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not is_instance_valid(player) or player.is_queued_for_deletion():
		return
	var to_player: Vector2 = player.global_position - global_position
	var dist := to_player.length()
	if dist < magnet_radius and dist > 0.001:
		position += to_player.normalized() * (1.0 - dist / magnet_radius) * 300.0 * delta
	if dist < hit_radius + player.hit_radius:
		taken = true
		var game := get_tree().get_first_node_in_group("game")
		if game != null and game.has_method("_on_pickup_collected"):
			game._on_pickup_collected(self)


func tint() -> Color:
	match kind:
		Kind.GUN:
			return Palette.CYAN
		Kind.SIDE:
			return Palette.GREEN
		Kind.MISSILE:
			return Palette.VIOLET
		Kind.REPAIR:
			return Palette.RED
		_:
			return Palette.GOLD


func _draw() -> void:
	var c := tint()
	var pulse := 0.86 + 0.14 * sin(age * 6.0)

	# Soft glow
	Palette.glow(self, Vector2.ZERO, 26.0 * pulse, c, 0.30)

	# Rotating hexagon frame
	draw_set_transform(Vector2.ZERO, age * 0.9, Vector2.ONE)
	var hex: Array = []
	for i in 6:
		hex.append(Vector2.from_angle(float(i) * TAU / 6.0) * 15.0)
	Palette.shape(self, hex, Palette.alpha(Palette.PANEL, 0.9), Palette.alpha(c, 0.95), 2.0)
	var hex2: Array = []
	for i in 6:
		hex2.append(Vector2.from_angle(float(i) * TAU / 6.0 + 0.52) * 10.5)
	Palette.outline(self, hex2, Palette.alpha(c, 0.55), 1.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Icon
	_draw_icon(c)

	# Label under the pod
	Palette.text_centered(self, Palette.font_body(), 0.0, 32.0, label, 12, Palette.alpha(c, 0.95))


func _draw_icon(c: Color) -> void:
	match kind:
		Kind.GUN:
			# Two forward bolts
			for sx in [-4.0, 4.0]:
				draw_line(Vector2(sx, 6), Vector2(sx, -6), Palette.alpha(c, 0.95), 3.0, true)
				draw_line(Vector2(sx, 4), Vector2(sx, -5), Color.WHITE, 1.2, true)
		Kind.SIDE:
			# Two diagonal bolts
			for sx in [-1.0, 1.0]:
				draw_line(Vector2(2.0 * sx, 5), Vector2(7.0 * sx, -6), Palette.alpha(c, 0.95), 3.0, true)
				draw_line(Vector2(2.0 * sx, 4), Vector2(6.0 * sx, -5), Color.WHITE, 1.2, true)
		Kind.MISSILE:
			# Warhead with fins
			Palette.fill(self, [Vector2(0, -8), Vector2(3.4, 0), Vector2(3.4, 6), Vector2(-3.4, 6), Vector2(-3.4, 0)], c)
			Palette.fill(self, [Vector2(-3.4, 6), Vector2(-6.5, 8), Vector2(-3.4, 2)], Palette.alpha(c, 0.8))
			Palette.fill(self, [Vector2(3.4, 6), Vector2(6.5, 8), Vector2(3.4, 2)], Palette.alpha(c, 0.8))
			draw_circle(Vector2(0, 7.5), 2.0, Palette.alpha(Palette.ORANGE_HOT, 0.9))
		Kind.REPAIR:
			draw_rect(Rect2(-2.2, -8, 4.4, 16), c)
			draw_rect(Rect2(-8, -2.2, 16, 4.4), c)
		Kind.SCORE:
			Palette.text_centered(self, Palette.font_title(), 0.0, 6.0, "$", 20, Color.WHITE)
