class_name UiOverlay
extends CanvasLayer
## Menu, pause and end-of-run screens.

signal start_requested
signal resume_requested
signal restart_requested
signal menu_requested
signal fullscreen_requested
signal pause_requested
signal mute_requested

const VIEWPORT := Vector2(540.0, 960.0)

var _root: Control
var _bg: ColorRect
var _box: VBoxContainer
var _ship_preview: PlayerShip
var _diff_name: Label = null
var _diff_hint: Label = null
var _vol_value: Label = null
## On-screen pause / mute buttons for touch screens (no ESC key on mobile).
var _pause_btn: Button = null
var _mute_btn: Button = null


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS

	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_bg = ColorRect.new()
	_bg.color = Palette.alpha(Palette.BG, 0.86)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.z_index = -2
	_root.add_child(_bg)

	# Decorative ship shown on the title screen (kept clear of the text block)
	_ship_preview = PlayerShip.new()
	_ship_preview.decorative = true
	_ship_preview.position = Vector2(270, 868)
	_ship_preview.scale = Vector2(1.4, 1.4)
	_ship_preview.z_index = -1
	_root.add_child(_ship_preview)

	_box = VBoxContainer.new()
	_box.set_anchors_preset(Control.PRESET_CENTER)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_box.add_theme_constant_override("separation", 14)
	_root.add_child(_box)

	_build_hud_buttons()


## Small always-on buttons in the top-right corner. Needed on touch screens and
## in the web build, where there is no ESC key to open the pause menu.
## NOTE: parented to the CanvasLayer itself, NOT to _root — _root is hidden
## during gameplay while these buttons must stay visible and clickable.
func _build_hud_buttons() -> void:
	var bar := HBoxContainer.new()
	bar.name = "HudButtons"
	# Below the boss HP bar (HUD draws it at y=88..114).
	# NOTE: zero anchors + explicit position/size on purpose. PRESET_TOP_WIDE
	# would anchor the right edge to the viewport edge (540), and offset_right
	# is added to it — the bar would end up at x=280..1064, off-screen.
	bar.anchor_left = 0.0
	bar.anchor_top = 0.0
	bar.anchor_right = 0.0
	bar.anchor_bottom = 0.0
	bar.position = Vector2(280.0, 122.0)
	bar.size = Vector2(244.0, 38.0)
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)

	_pause_btn = _icon_button("II", "Пауза")
	_pause_btn.pressed.connect(func(): pause_requested.emit())
	bar.add_child(_pause_btn)

	# NOTE: ASCII glyphs only — Russo One / Play have no U+266A (♪) etc.
	_mute_btn = _icon_button("M", "Звук")
	_mute_btn.pressed.connect(func(): mute_requested.emit())
	bar.add_child(_mute_btn)


## Square button with a text glyph (ASCII only: the bundled fonts have no
## geometric symbols) and a tooltip.
func _icon_button(glyph: String, hint: String) -> Button:
	var b := Button.new()
	b.text = glyph
	b.tooltip_text = hint
	b.custom_minimum_size = Vector2(38, 38)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.add_theme_font_override("font", Palette.font_title())
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Palette.alpha(Palette.CYAN_SOFT, 0.9))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _style(Palette.alpha(Palette.PANEL, 0.75), Palette.alpha(Palette.CYAN, 0.45), 4.0))
	b.add_theme_stylebox_override("hover", _style(Palette.alpha(Palette.CYAN, 0.25), Palette.CYAN_SOFT, 4.0))
	b.add_theme_stylebox_override("pressed", _style(Palette.alpha(Palette.CYAN, 0.4), Palette.CYAN_SOFT, 4.0))
	b.add_theme_stylebox_override("focus", _style(Palette.alpha(Palette.PANEL, 0.75), Palette.alpha(Palette.CYAN, 0.45), 4.0))
	return b


## Shows / hides the on-screen pause and mute buttons.
func set_hud_buttons(visible_flag: bool) -> void:
	if _pause_btn != null:
		_pause_btn.visible = visible_flag
	if _mute_btn != null:
		_mute_btn.visible = visible_flag
	_refresh_mute_label()


## Keeps the mute glyph in sync with the Audio autoload (M key, button, etc.).
func refresh_mute_label() -> void:
	_refresh_mute_label()


func _refresh_mute_label() -> void:
	if _mute_btn != null:
		var muted: bool = Audio.muted
		_mute_btn.text = "M"
		_mute_btn.tooltip_text = "Звук: выкл" if muted else "Звук: вкл"
		_mute_btn.add_theme_color_override("font_color",
			Palette.RED if muted else Palette.alpha(Palette.CYAN_SOFT, 0.9))
		_mute_btn.add_theme_color_override("font_hover_color", Color.WHITE)


func _clear_box() -> void:
	_diff_name = null
	_diff_hint = null
	_vol_value = null
	set_hud_buttons(false)
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()


func _label(text: String, size: int, color: Color, font: Font = null, sep: float = 6.0) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font if font != null else Palette.font_body())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Palette.alpha(Palette.BG, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_constant_override("line_spacing", int(sep))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, size: Vector2, accent: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Palette.font_title())
	b.add_theme_font_size_override("font_size", int(size.y * 0.42))
	b.add_theme_color_override("font_color", Palette.GOLD if accent else Palette.CYAN_SOFT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Palette.GOLD if accent else Palette.CYAN_SOFT)
	b.add_theme_stylebox_override("normal", _style(Palette.alpha(Palette.CYAN, 0.10), Palette.alpha(Palette.CYAN, 0.55)))
	b.add_theme_stylebox_override("hover", _style(Palette.alpha(Palette.CYAN, 0.26), Palette.CYAN_SOFT))
	b.add_theme_stylebox_override("pressed", _style(Palette.alpha(Palette.CYAN, 0.45), Palette.CYAN_SOFT))
	b.add_theme_stylebox_override("focus", _style(Palette.alpha(Palette.CYAN, 0.10), Palette.alpha(Palette.CYAN, 0.55)))
	b.add_theme_stylebox_override("disabled", _style(Palette.alpha(Palette.HULL_DARK, 0.2), Palette.alpha(Palette.HULL_DARK, 0.4)))
	return b


func _style(bg: Color, border: Color, corner: float = 10.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(int(corner))
	s.content_margin_left = 22.0
	s.content_margin_right = 22.0
	s.content_margin_top = 10.0
	s.content_margin_bottom = 10.0
	if corner < 10.0:
		s.content_margin_left = 6.0
		s.content_margin_right = 6.0
		s.content_margin_top = 4.0
		s.content_margin_bottom = 4.0
	return s


func _spacer(px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


# --- Screens ---
func show_menu() -> void:
	_clear_box()
	_ship_preview.visible = true
	_root.visible = true

	_box.add_child(_label("БЕРКУТ", 68, Palette.CYAN_SOFT, Palette.font_title(), 0))
	_box.add_child(_label("ЗВЁЗДНЫЙ РУБЕЖ", 21, Palette.GOLD, Palette.font_title(), 0))
	_box.add_child(_spacer(6))
	_box.add_child(_label("7 волн противников  ·  флагман «Горгона»  ·  4 спутника", 16, Palette.alpha(Palette.HULL_LIGHT, 0.85)))
	_box.add_child(_spacer(26))
	_box.add_child(_label("W A S D  /  стрелки — манёвр\nМЫШЬ / ПАЛЕЦ — наведение\nПРОБЕЛ / ЛКМ — огонь\nESC — пауза   ·   M — звук   ·   F11 — во весь экран\nНа телефоне: удержание пальца ведёт корабль и стреляет,\nкнопка паузы — в правом верхнем углу", 16, Palette.alpha(Palette.CYAN, 0.9)))
	_box.add_child(_spacer(30))

	var start := _button("В БОЙ", Vector2(320, 64), true)
	start.pressed.connect(func(): start_requested.emit())
	_box.add_child(start)

	var settings_btn := _button("Настройка", Vector2(320, 46), false)
	settings_btn.pressed.connect(show_settings)
	_box.add_child(settings_btn)

	var fs := _button("Полный экран", Vector2(320, 46), false)
	fs.pressed.connect(func(): fullscreen_requested.emit())
	_box.add_child(fs)

	_box.add_child(_spacer(18))
	_box.add_child(_label("Godot 4  ·  WebGL / PC", 14, Palette.alpha(Palette.HULL_MID, 0.7)))


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


func _refresh_settings_labels() -> void:
	if _diff_name != null:
		_diff_name.text = Settings.level_name()
	if _diff_hint != null:
		_diff_hint.text = Settings.level_hint()
	if _vol_value != null:
		_vol_value.text = "%d%%" % int(round(Settings.music_level * 100.0))


func _on_diff_step(step: int) -> void:
	Settings.cycle_difficulty(step)
	_refresh_settings_labels()


func _on_volume_changed(value: float) -> void:
	Settings.set_music_volume(value)
	_refresh_settings_labels()


func show_settings() -> void:
	_clear_box()
	_ship_preview.visible = false
	_root.visible = true

	_box.add_child(_label("НАСТРОЙКА", 46, Palette.CYAN_SOFT, Palette.font_title(), 0))
	_box.add_child(_spacer(16))

	# --- Difficulty ---
	_box.add_child(_label("СЛОЖНОСТЬ", 16, Palette.alpha(Palette.CYAN, 0.85)))

	var diff_row := _row()
	# NOTE: ASCII arrows only — the bundled Russo One / Play fonts have no
	# geometric triangle glyphs (U+25C0 / U+25B6), they render as tofu boxes.
	var prev := _button("<", Vector2(64, 52), false)
	prev.pressed.connect(func(): _on_diff_step(-1))
	diff_row.add_child(prev)

	_diff_name = _label(Settings.level_name(), 26, Palette.GOLD, Palette.font_title(), 0)
	_diff_name.custom_minimum_size = Vector2(200, 0)
	diff_row.add_child(_diff_name)

	var next := _button(">", Vector2(64, 52), false)
	next.pressed.connect(func(): _on_diff_step(1))
	diff_row.add_child(next)
	_box.add_child(diff_row)

	_diff_hint = _label(Settings.level_hint(), 15, Palette.alpha(Palette.HULL_LIGHT, 0.85))
	_diff_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_diff_hint.custom_minimum_size = Vector2(420, 0)
	_box.add_child(_diff_hint)

	_box.add_child(_spacer(20))

	# --- Music volume ---
	_box.add_child(_label("ГРОМКОСТЬ МУЗЫКИ", 16, Palette.alpha(Palette.CYAN, 0.85)))

	var vol_row := _row()
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Settings.music_level
	slider.custom_minimum_size = Vector2(260, 32)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(_on_volume_changed)
	vol_row.add_child(slider)

	_vol_value = _label("%d%%" % int(round(Settings.music_level * 100.0)), 20, Palette.GOLD, Palette.font_title(), 0)
	_vol_value.custom_minimum_size = Vector2(70, 0)
	vol_row.add_child(_vol_value)
	_box.add_child(vol_row)

	_box.add_child(_spacer(26))

	var back := _button("Назад", Vector2(320, 52), false)
	back.pressed.connect(show_menu)
	_box.add_child(back)


func show_pause() -> void:
	_clear_box()
	_ship_preview.visible = false
	_root.visible = true

	_box.add_child(_label("ПАУЗА", 52, Palette.CYAN_SOFT, Palette.font_title(), 0))
	_box.add_child(_spacer(24))

	var resume := _button("Продолжить", Vector2(320, 58), true)
	resume.pressed.connect(func(): resume_requested.emit())
	_box.add_child(resume)

	var restart := _button("Начать заново", Vector2(320, 52), false)
	restart.pressed.connect(func(): restart_requested.emit())
	_box.add_child(restart)

	var menu := _button("В меню", Vector2(320, 52), false)
	menu.pressed.connect(func(): menu_requested.emit())
	_box.add_child(menu)


func show_end(victory: bool, stats: Dictionary) -> void:
	_clear_box()
	_ship_preview.visible = false
	_root.visible = true

	var title_color := Palette.GREEN if victory else Palette.RED
	_box.add_child(_label("СЕКТОР ЗАЧИЩЕН" if victory else "КОРАБЛЬ УНИЧТОЖЕН", 40, title_color, Palette.font_title(), 0))
	_box.add_child(_label("Флагман «Горгона» повержен" if victory else "Беркут потерян в бою у флагмана", 17, Palette.alpha(Palette.HULL_LIGHT, 0.85)))
	_box.add_child(_spacer(16))

	var minutes := int(stats.get("time", 0.0)) / 60
	var seconds := int(stats.get("time", 0.0)) % 60
	_box.add_child(_label("СЧЁТ: %d" % int(stats.get("score", 0)), 26, Palette.GOLD, Palette.font_title(), 0))
	_box.add_child(_label("УНИЧТОЖЕНО ЦЕЛЕЙ: %d" % int(stats.get("kills", 0)), 18, Palette.alpha(Palette.CYAN_SOFT, 0.9)))
	_box.add_child(_label("ВРЕМЯ ВЫЛЕТА: %d:%02d" % [minutes, seconds], 18, Palette.alpha(Palette.CYAN_SOFT, 0.9)))
	_box.add_child(_spacer(26))

	var again := _button("Ещё раз", Vector2(320, 58), true)
	again.pressed.connect(func(): restart_requested.emit())
	_box.add_child(again)

	var menu := _button("В меню", Vector2(320, 52), false)
	menu.pressed.connect(func(): menu_requested.emit())
	_box.add_child(menu)


func hide_all() -> void:
	_root.visible = false
	_ship_preview.visible = false
	# During gameplay only the on-screen pause / mute buttons stay visible.
	set_hud_buttons(true)


func is_screen_visible() -> bool:
	return _root.visible
