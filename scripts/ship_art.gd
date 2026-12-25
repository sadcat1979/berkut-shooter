class_name ShipArt
extends RefCounted
## Shared vector drawing for the Berkut fighter, so the player ship and the
## upgrade-weapon preview iterator always look identical.
## Local space: -Y points forward (up the screen).



static func draw_fuselage(ci: CanvasItem, hull: Color, hull_line: Color) -> void:
	var hull_line_a := Palette.alpha(hull_line, 0.9)
	var fuselage: Array = [
		Vector2(0, -43), Vector2(4, -31), Vector2(7, -11), Vector2(9, 11),
		Vector2(8, 30), Vector2(4, 37), Vector2(-4, 37), Vector2(-8, 30),
		Vector2(-9, 11), Vector2(-7, -11), Vector2(-4, -31),
	]
	Palette.shape(ci, fuselage, hull, hull_line_a, 2.0)
	# Right half shading
	Palette.fill(ci, [
		Vector2(0, -43), Vector2(4, -31), Vector2(7, -11), Vector2(9, 11),
		Vector2(8, 30), Vector2(4, 37), Vector2(0, 37),
	], Palette.alpha(Palette.HULL_MID, 0.72))
	ci.draw_line(Vector2(0, -34), Vector2(0, 34), Palette.alpha(Palette.HULL_DARK, 0.5), 1.2, true)

	# Cockpit canopy
	var canopy: Array = [Vector2(0, -25), Vector2(3.2, -17), Vector2(3.5, -6), Vector2(0, -1), Vector2(-3.5, -6), Vector2(-3.2, -17)]
	Palette.shape(ci, canopy, Palette.COCKPIT, Palette.COCKPIT_HI, 1.4)
	Palette.fill(ci, [Vector2(0, -22), Vector2(-2.3, -16), Vector2(-1.9, -9), Vector2(0, -5)], Palette.alpha(Palette.COCKPIT_HI, 0.85))


static func draw_wings(ci: CanvasItem, accent: Color, hull: Color) -> void:
	var hull_line := Palette.alpha(Palette.HULL_DEEP, 0.9)
	# Forward-swept wings (the signature Berkut silhouette)
	var wing_l: Array = [Vector2(-5, -8), Vector2(-37, -25), Vector2(-34, -17), Vector2(-11, 20), Vector2(-6, 16)]
	var wing_r: Array = Palette.mirror_x(wing_l)
	Palette.shape(ci, wing_l, hull, hull_line, 1.8)
	Palette.shape(ci, wing_r, hull, hull_line, 1.8)
	# Darker inner wing panels for volume
	Palette.fill(ci, [Vector2(-6, -4), Vector2(-33, -19), Vector2(-31, -14), Vector2(-9, 12)], Palette.alpha(Palette.HULL_DARK, 0.55))
	Palette.fill(ci, [Vector2(6, -4), Vector2(33, -19), Vector2(31, -14), Vector2(9, 12)], Palette.alpha(Palette.HULL_DARK, 0.55))
	# Wingtip stripes in the weapon accent colour
	Palette.fill(ci, [Vector2(-36, -24), Vector2(-33, -22), Vector2(-24, -9), Vector2(-27, -8)], accent)
	Palette.fill(ci, [Vector2(36, -24), Vector2(33, -22), Vector2(24, -9), Vector2(27, -8)], accent)

	# Canards (forward horizontal stabilisers)
	var canard_l: Array = [Vector2(-5, -27), Vector2(-17, -20), Vector2(-16, -17), Vector2(-5, -18)]
	var canard_r: Array = Palette.mirror_x(canard_l)
	Palette.shape(ci, canard_l, hull, hull_line, 1.5)
	Palette.shape(ci, canard_r, hull, hull_line, 1.5)


static func draw_guns(ci: CanvasItem, accent: Color, tip_color: Color, muzzle_y: float = -21.5) -> void:
	# Twin cannons mounted under the wing roots
	for side in [-1.0, 1.0]:
		var sx: float = side
		Palette.shape(ci, [
			Vector2(23 * sx, -15), Vector2(30 * sx, -17), Vector2(31 * sx, -10), Vector2(24 * sx, -8),
		], Palette.HULL_DEEP, Palette.alpha(accent, 0.55), 1.2)
		ci.draw_line(Vector2(26.5 * sx, -14), Vector2(26.5 * sx, muzzle_y), Palette.HULL_DEEP, 3.4, true)
		ci.draw_line(Vector2(26.5 * sx, -17), Vector2(26.5 * sx, muzzle_y + 0.5), Palette.alpha(tip_color, 0.9), 1.4, true)


static func draw_engines(ci: CanvasItem, time: float, vel_y: float, speed: float, accent: Color) -> void:
	var flicker := 0.75 + 0.25 * sin(time * 42.0) + 0.12 * sin(time * 71.0 + 1.3)
	var boost := 1.0 + clampf(-vel_y / maxf(1.0, speed), -0.4, 0.7) * 0.35
	for sx in [-4.5, 4.5]:
		var length: float = 26.0 * flicker * boost
		var x: float = sx
		Palette.fill(ci, [Vector2(x - 3.2, 37), Vector2(x + 3.2, 37), Vector2(x, 37 + length)], Palette.alpha(accent, 0.35))
		Palette.fill(ci, [Vector2(x - 2.0, 37), Vector2(x + 2.0, 37), Vector2(x, 37 + length * 0.72)], Palette.alpha(accent, 0.8))
		Palette.fill(ci, [Vector2(x - 1.0, 37), Vector2(x + 1.0, 37), Vector2(x, 37 + length * 0.42)], Palette.alpha(Color.WHITE, 0.95))
