class_name FxLayer
extends Node2D
## Holds short-lived vector effects (explosions, sparks, muzzle flashes).


func _ready() -> void:
	add_to_group("fx_layer")


func spawn(kind: String, pos: Vector2, color: Color = Palette.CYAN, size: float = 1.0) -> void:
	var fx := Fx.new()
	fx.setup(kind, color, size)
	fx.position = pos
	add_child(fx)
