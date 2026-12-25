class_name Palette
extends RefCounted
## Shared colours, fonts and tiny vector-drawing helpers used by every ship.

const BG := Color("050818")
const CYAN := Color("58e6ff")
const CYAN_SOFT := Color("a8f4ff")
const CYAN_DEEP := Color("1d7fb8")
const ORANGE := Color("ff8a3d")
const ORANGE_HOT := Color("ffb347")
const RED := Color("ff4d5e")
const RED_DEEP := Color("b0203a")
const VIOLET := Color("b06bff")
const VIOLET_DEEP := Color("5a2ca8")
const GOLD := Color("ffd166")
const GREEN := Color("6dffb0")
const HULL_LIGHT := Color("eef5ff")
const HULL_MID := Color("a9bdd8")
const HULL_DARK := Color("4a5d7e")
const HULL_DEEP := Color("1c2740")
const COCKPIT := Color("2f9fd8")
const COCKPIT_HI := Color("b8f1ff")
const PANEL := Color("0a1230")

static var _font_title: Font = null
static var _font_body: Font = null


static func alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


static func font_title() -> Font:
	if _font_title == null:
		_font_title = load("res://assets/fonts/RussoOne-Regular.ttf")
	return _font_title


static func font_body() -> Font:
	if _font_body == null:
		_font_body = load("res://assets/fonts/Play-Regular.ttf")
	return _font_body


## Filled polygon from an untyped Array of Vector2.
static func fill(ci: CanvasItem, pts: Array, color: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), color)


## Closed outline around an untyped Array of Vector2.
static func outline(ci: CanvasItem, pts: Array, color: Color, width: float = 2.0) -> void:
	var arr := PackedVector2Array(pts)
	arr.append(pts[0])
	ci.draw_polyline(arr, color, width, true)


## Horizontal mirror of a polygon (x -> -x).
static func mirror_x(pts: Array) -> Array:
	var out: Array = []
	for p in pts:
		out.append(Vector2(-p.x, p.y))
	return out


## Draws a filled + outlined shape.
static func shape(ci: CanvasItem, pts: Array, fill_color: Color, line_color: Color, width: float = 1.6) -> void:
	fill(ci, pts, fill_color)
	if width > 0.0 and line_color.a > 0.0:
		outline(ci, pts, line_color, width)


## Soft radial glow built from concentric circles.
static func glow(ci: CanvasItem, center: Vector2, radius: float, color: Color, strength: float = 0.35) -> void:
	for i in 4:
		var k := float(i + 1) / 4.0
		ci.draw_circle(center, radius * k, alpha(color, strength * (1.0 - k * 0.72)))


## Centred text helper; returns the drawn width.
static func text_centered(ci: CanvasItem, font: Font, center_x: float, baseline_y: float, text: String, size: int, color: Color) -> float:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(font, Vector2(center_x - w * 0.5, baseline_y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return w
