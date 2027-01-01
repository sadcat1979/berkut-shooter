class_name Hud
extends CanvasLayer
## In-game interface: armour, score, wave counter, boss bar and wave banners.

const VIEWPORT := Vector2(540.0, 960.0)

var score: int = 0
var boss_visible: bool = false
var boss_hp: float = 1.0
var boss_max_hp: float = 1.0
var boss_name: String = ""

var _hp: float = 1.0
var _hp_max: float = 1.0
var _wave_text: String = ""
var _banner_title: String = ""
var _banner_sub: String = ""
var _banner_t: float = 0.0
var _banner_on: bool = false
var _cleared_t: float = 0.0
var _cleared_on: bool = false
var _hint_t: float = 0.0
var _hint_on: bool = false
var _boss_alpha: float = 0.0

var _weapons: WeaponSystem = null
var _toast_text: String = ""
var _toast_color: Color = Palette.CYAN_SOFT
var _toast_t: float = 0.0
var _toast_on: bool = false

var _painter: HudPainter


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_painter = HudPainter.new()
	_painter.hud = self
	_painter.set_anchors_preset(Control.PRESET_FULL_RECT)
	_painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_painter)


func _process(delta: float) -> void:
	var dirty := false
	if _banner_on:
		_banner_t += delta
		if _banner_t > 2.6:
			_banner_on = false
		dirty = true
	if _cleared_on:
		_cleared_t += delta
		if _cleared_t > 1.9:
			_cleared_on = false
		dirty = true
	if _hint_on:
		_hint_t += delta
		if _hint_t > 9.0:
			_hint_on = false
		dirty = true
	if _toast_on:
		_toast_t += delta
		if _toast_t > 2.4:
			_toast_on = false
		dirty = true
	var boss_target := 1.0 if boss_visible else 0.0
	if absf(_boss_alpha - boss_target) > 0.001:
		_boss_alpha = move_toward(_boss_alpha, boss_target, delta * 3.0)
		dirty = true
	if dirty:
		_redraw()


func _redraw() -> void:
	if _painter != null:
		_painter.queue_redraw()


func paint(root: Control) -> void:
	# --- Top plate ---
	root.draw_rect(Rect2(0, 0, VIEWPORT.x, 74.0), Palette.alpha(Palette.PANEL, 0.82))
	root.draw_rect(Rect2(0, 72.0, VIEWPORT.x, 2.0), Palette.alpha(Palette.CYAN, 0.35))

	# --- Armour bar (left) ---
	var font := Palette.font_title()
	root.draw_string(font, Vector2(18, 26), "БРОНЯ", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.alpha(Palette.CYAN, 0.85))
	var bar := Rect2(18.0, 34.0, 168.0, 15.0)
	root.draw_rect(bar, Palette.alpha(Palette.HULL_DEEP, 0.9))
	var k := clampf(_hp / maxf(1.0, _hp_max), 0.0, 1.0)
	var bar_color := Palette.CYAN
	if k <= 0.35:
		bar_color = Palette.RED
	elif k <= 0.6:
		bar_color = Palette.GOLD
	root.draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), bar_color)
	for i in range(1, 5):
		var sx := bar.position.x + bar.size.x * float(i) / 5.0
		root.draw_line(Vector2(sx, bar.position.y), Vector2(sx, bar.end.y), Palette.alpha(Palette.PANEL, 0.85), 1.5, true)
	root.draw_rect(bar, Palette.alpha(Palette.CYAN, 0.55), false, 1.5)
	root.draw_string(font, Vector2(18, 66), "%d%%" % int(round(k * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.alpha(Palette.HULL_LIGHT, 0.75))

	# --- Score (centre) ---
	# NOTE: draw_string aligns inside [pos.x, pos.x + width], so centred and
	# right-aligned text needs a rectangle, not a single point.
	root.draw_string(font, Vector2(170, 46), str(score), HORIZONTAL_ALIGNMENT_CENTER, 200, 34, Palette.HULL_LIGHT)
	root.draw_string(Palette.font_body(), Vector2(170, 64), "СЧЁТ", HORIZONTAL_ALIGNMENT_CENTER, 200, 13, Palette.alpha(Palette.CYAN, 0.7))

	# --- Wave counter (right) ---
	root.draw_string(font, Vector2(VIEWPORT.x - 18.0 - 230.0, 30), _wave_text, HORIZONTAL_ALIGNMENT_RIGHT, 230, 19, Palette.GOLD)

	# --- Weapon status (right, under the wave counter) ---
	if _weapons != null:
		var wtext := "ОРУД. %d/5   БОК. %d/3   РАК. %d/2" % [_weapons.level, _weapons.side_level, _weapons.missile_level]
		root.draw_string(Palette.font_body(), Vector2(VIEWPORT.x - 18.0 - 300.0, 60), wtext, HORIZONTAL_ALIGNMENT_RIGHT, 300, 13, Palette.alpha(Palette.CYAN_SOFT, 0.9))

	# --- Boss bar ---
	if _boss_alpha > 0.001:
		_paint_boss(root)

	# --- Wave banner ---
	if _banner_on:
		_paint_banner(root)
	if _cleared_on:
		_paint_cleared(root)

	# --- Upgrade toast ---
	if _toast_on:
		_paint_toast(root)

	# --- Hint ---
	if _hint_on:
		var a := clampf((9.0 - _hint_t) / 2.0, 0.0, 1.0)
		root.draw_string(Palette.font_body(), Vector2(20, 930), "WASD / мышь — манёвр   ·   ПРОБЕЛ / ЛКМ — огонь   ·   ESC — пауза", HORIZONTAL_ALIGNMENT_CENTER, 500, 15, Palette.alpha(Palette.CYAN_SOFT, 0.65 * a))

	# --- Mute indicator ---
	if Audio.muted:
		root.draw_string(Palette.font_body(), Vector2(422, 930), "MUTE", HORIZONTAL_ALIGNMENT_RIGHT, 100, 14, Palette.alpha(Palette.RED, 0.9))


# --- Public API ---


func _paint_boss(root: Control) -> void:
	var a := _boss_alpha
	var w := 470.0
	var x := (VIEWPORT.x - w) * 0.5
	var y := 88.0
	root.draw_rect(Rect2(x, y, w, 26.0), Palette.alpha(Palette.PANEL, 0.75 * a))
	root.draw_rect(Rect2(x, y, w, 26.0), Palette.alpha(Palette.RED, 0.35 * a), false, 1.5)

	var k := clampf(boss_hp / maxf(1.0, boss_max_hp), 0.0, 1.0)
	var fill_color := Palette.RED
	if k <= 0.33:
		fill_color = Palette.GOLD
	root.draw_rect(Rect2(x + 2, y + 12, (w - 4) * k, 12.0), Palette.alpha(fill_color, 0.95 * a))

	for f in [0.33, 0.66]:
		var px: float = x + w * float(f)
		root.draw_line(Vector2(px, y + 8), Vector2(px, y + 26), Palette.alpha(Palette.HULL_LIGHT, 0.8 * a), 2.0, true)

	root.draw_string(Palette.font_title(), Vector2(x + 2, y - 4), boss_name, HORIZONTAL_ALIGNMENT_LEFT, w - 80.0, 16, Palette.alpha(Palette.RED, 0.95 * a))
	root.draw_string(Palette.font_body(), Vector2(x + w - 70.0, y - 4), "%d%%" % int(round(k * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, 70.0, 14, Palette.alpha(Palette.HULL_LIGHT, 0.8 * a))


func _paint_banner(root: Control) -> void:
	var t := _banner_t
	var a := 1.0
	if t < 0.25:
		a = t / 0.25
	elif t > 2.0:
		a = clampf((2.6 - t) / 0.6, 0.0, 1.0)
	var slide := (1.0 - minf(1.0, t / 0.25)) * 26.0

	var y := 360.0 + slide
	root.draw_rect(Rect2(0, y - 46.0, VIEWPORT.x, 96.0), Palette.alpha(Palette.PANEL, 0.55 * a))
	root.draw_rect(Rect2(0, y - 46.0, VIEWPORT.x, 2.0), Palette.alpha(Palette.CYAN, 0.6 * a))
	root.draw_rect(Rect2(0, y + 48.0, VIEWPORT.x, 2.0), Palette.alpha(Palette.CYAN, 0.6 * a))

	root.draw_string(Palette.font_title(), Vector2(20, y + 4), _banner_title, HORIZONTAL_ALIGNMENT_CENTER, 500, 46, Palette.alpha(Palette.CYAN_SOFT, a))
	root.draw_string(Palette.font_body(), Vector2(20, y + 34), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, 500, 18, Palette.alpha(Palette.GOLD, a * 0.9))


func _paint_cleared(root: Control) -> void:
	var t := _cleared_t
	var a := 1.0
	if t < 0.2:
		a = t / 0.2
	elif t > 1.4:
		a = clampf((1.9 - t) / 0.5, 0.0, 1.0)
	root.draw_string(Palette.font_title(), Vector2(20, 300.0), "ВОЛНА ЗАЧИЩЕНА", HORIZONTAL_ALIGNMENT_CENTER, 500, 30, Palette.alpha(Palette.GREEN, a))


func _paint_toast(root: Control) -> void:
	var t := _toast_t
	var a := 1.0
	if t < 0.18:
		a = t / 0.18
	elif t > 1.8:
		a = clampf((2.4 - t) / 0.6, 0.0, 1.0)
	var rise := (1.0 - minf(1.0, t / 0.18)) * 10.0
	var y := 118.0 + rise
	var w := 320.0
	var x := (VIEWPORT.x - w) * 0.5
	root.draw_rect(Rect2(x, y - 20.0, w, 34.0), Palette.alpha(Palette.PANEL, 0.72 * a))
	root.draw_rect(Rect2(x, y - 20.0, w, 34.0), Palette.alpha(_toast_color, 0.65 * a), false, 1.5)
	root.draw_string(Palette.font_title(), Vector2(20, y + 4.0), _toast_text, HORIZONTAL_ALIGNMENT_CENTER, 500, 17, Palette.alpha(_toast_color, a))


# --- Public API ---
func set_weapons(w: WeaponSystem) -> void:
	_weapons = w
	_redraw()


func show_toast(text: String, color: Color) -> void:
	_toast_text = text
	_toast_color = color
	_toast_t = 0.0
	_toast_on = true
	_redraw()


func set_score(v: int) -> void:
	if score == v:
		return
	score = v
	_redraw()


func set_hp(hp: float, max_hp: float) -> void:
	if is_equal_approx(hp, _hp) and is_equal_approx(max_hp, _hp_max):
		return
	_hp = hp
	_hp_max = max_hp
	_redraw()


func set_wave(index: int, total: int) -> void:
	_wave_text = "ВОЛНА %d / %d" % [index, total]
	_redraw()


func show_wave_title(title: String, subtitle: String) -> void:
	_banner_title = title
	_banner_sub = subtitle
	_banner_t = 0.0
	_banner_on = true
	_redraw()


func show_cleared() -> void:
	_cleared_t = 0.0
	_cleared_on = true
	_redraw()


func show_hint() -> void:
	_hint_t = 0.0
	_hint_on = true


func show_boss(display_name: String, max_hp: float) -> void:
	boss_name = display_name
	boss_max_hp = max_hp
	boss_hp = max_hp
	boss_visible = true
	_redraw()


func update_boss(hp: float) -> void:
	boss_hp = hp
	_redraw()


func hide_boss() -> void:
	boss_visible = false
	_redraw()


func clear_all() -> void:
	score = 0
	_hp = 1.0
	_hp_max = 1.0
	_wave_text = ""
	_banner_on = false
	_cleared_on = false
	_hint_on = false
	_toast_on = false
	_weapons = null
	boss_visible = false
	_boss_alpha = 0.0
	_redraw()
