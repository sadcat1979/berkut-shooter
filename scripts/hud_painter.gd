class_name HudPainter
extends Control
## Draws the HUD. All data lives in the owning Hud; this node only paints.

var hud: Hud


func _draw() -> void:
	if hud != null:
		hud.paint(self)
