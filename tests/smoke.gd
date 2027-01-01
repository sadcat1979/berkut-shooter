extends Node
## Automated test harness for the game.
##
## Full logic run (headless, no screenshots):
##   godot --headless --path . res://tests/smoke.tscn -- full
## Visual run (opens a window, saves screenshots to the user data dir):
##   godot --path . res://tests/smoke.tscn -- quick

const GOD_MODE_HP := 100000.0

var main: Node = null
var shots_dir: String = ""
var quick: bool = false
var no_shots: bool = false
var lines: Array[String] = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	quick = args.has("quick")
	no_shots = args.has("full") or not _has_display()

	shots_dir = OS.get_user_data_dir()
	if not shots_dir.ends_with("/"):
		shots_dir += "/"
	DirAccess.make_dir_recursive_absolute(shots_dir)

	# Let the root finish setting up its children before attaching the game.
	await get_tree().process_frame

	# Tests always run on the lowest difficulty (not persisted to disk).
	Settings.set_difficulty(Settings.Level.NOVICE, false)
	lines.append("difficulty=%s damage_x=%.2f drop_x=%.2f" % [Settings.level_name(), Settings.damage_mult, Settings.drop_mult])

	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	if quick:
		await _run_quick()
	else:
		await _run_full()


func _has_display() -> bool:
	return DisplayServer.get_name() != "headless"


func _wait(seconds: float) -> void:
	# process_always=true: the timer must also fire while the tree is paused
	# (the pause-button test waits after pausing the game).
	await get_tree().create_timer(seconds, true, false, true).timeout


# --------------------------------------------------------------------------
# Full playthrough (logic only)
# --------------------------------------------------------------------------
func _run_full() -> void:
	lines.append("display=%s quick=%s no_shots=%s" % [DisplayServer.get_name(), quick, no_shots])
	_shot("01_menu")
	lines.append("menu state=%d overlay_visible=%s" % [main.state, main.overlay.is_screen_visible()])

	main.overlay.start_requested.emit()
	await get_tree().process_frame
	main.player.max_hp = GOD_MODE_HP
	main.player.hp = GOD_MODE_HP
	main.player.invuln = 1e9
	Engine.time_scale = 3.0

	var director: WaveDirector = main.director
	director.wave_started.connect(_on_wave_started)
	director.boss_arrived.connect(_on_boss_arrived)
	main.player.died.connect(_on_player_died)

	# Verify the fire input actually reaches the player before trusting kills.
	Input.action_press("fire")
	await _wait(0.5)
	var player_bullets := _count_children(main.bullet_layer)
	Input.action_release("fire")
	lines.append("input check: player fired %d bullets in 0.5s" % player_bullets)
	Input.action_press("fire")

	for i in 120:
		if main.boss != null or main.state == 4:
			break
		_aim_at_nearest_enemy()
		await _wait(1.0)

	lines.append("after waves: index=%d state=%d enemies=%d bullets=%d score=%d kills=%d" % [
		director.index, main.state, _count("wave_enemies"), _count_children(main.bullet_layer),
		main.score, main.kills])
	if main.player != null and is_instance_valid(main.player):
		var w0: WeaponSystem = main.player.weapons
		lines.append("weapons after waves: gun=%d side=%d missile=%d" % [w0.level, w0.side_level, w0.missile_level])

	if main.boss == null:
		lines.append("FAIL: boss never spawned")
		_finish()
		return

	_shot("04_boss")
	lines.append("boss arrived hp=%.0f satellites=%d phase=%d" % [main.boss.hp, main.boss.satellites.size(), main.boss.phase])

	for i in 120:
		if main.state == 4:
			break
		await _wait(1.0)

	_shot("05_end")
	lines.append("final: state=%d score=%d kills=%d time=%.1f" % [main.state, main.score, main.kills, main.run_time])
	if main.player != null and is_instance_valid(main.player):
		var w: WeaponSystem = main.player.weapons
		lines.append("weapons: gun=%d side=%d missile=%d" % [w.level, w.side_level, w.missile_level])
	lines.append("pickups left=%d missiles=%d" % [_count("pickups"), _count("missiles")])
	var boss_gone: bool = main.boss == null or not is_instance_valid(main.boss) or main.boss.is_queued_for_deletion()
	lines.append("boss removed=%s overlay_visible=%s" % [boss_gone, main.overlay.is_screen_visible()])
	_finish()


# --------------------------------------------------------------------------
# Visual check: every enemy type + boss + endings
# --------------------------------------------------------------------------
func _run_quick() -> void:
	Engine.time_scale = 1.0
	_shot("01_menu")
	lines.append("menu state=%d" % main.state)

	main.overlay.show_settings()
	await _wait(0.3)
	_shot("01b_settings")
	lines.append("settings screen: diff=%s music=%.2f" % [Settings.level_name(), Settings.music_level])
	main.overlay.show_menu()
	await _wait(0.2)

	main.overlay.start_requested.emit()
	await get_tree().process_frame
	main.director.set_process(false)
	main.player.max_hp = GOD_MODE_HP
	main.player.hp = GOD_MODE_HP
	main.player.invuln = 1e9
	main.hud.set_hp(GOD_MODE_HP, GOD_MODE_HP)
	main.hud.set_score(12345)
	main.hud.set_wave(3, 7)
	main.hud.show_wave_title("КЛИНКИ", "Перехватчики пикируют с флангов")

	# One of every enemy type, parked for the camera.
	var spawns: Array = [
		["scout", {"x": 80.0, "y0": 210.0, "amp": 0.0, "speed": 0.0, "phase": 0.0}],
		["drone", {"x": 165.0, "y0": 210.0, "amp": 0.0, "speed": 0.0, "phase": 0.0}],
		["darter", {"x": 250.0, "y0": 210.0, "start": Vector2(250.0, 210.0), "ctrl": Vector2(250.0, 420.0), "exit": Vector2(250.0, 420.0), "duration": 999.0}],
		["gunship", {"x": 370.0, "y0": 210.0, "hover_y": 210.0, "amp": 0.0, "speed": 0.0, "phase": 0.0}],
		["bomber", {"x": 110.0, "y0": 400.0, "amp": 0.0, "speed": 0.0, "phase": 0.0}],
		["sentinel", {"x": 270.0, "y0": 420.0, "hover_y": 420.0, "speed": 0.0, "phase": 0.0}],
		["elite", {"x": 440.0, "y0": 400.0, "amp": 0.0, "speed": 0.0, "phase": 0.0}],
	]
	for s in spawns:
		var params: Dictionary = s[1].duplicate()
		params["fire_interval"] = 0.0
		main.enemy_parent.add_child(EnemyShip.make(s[0], params))

	await _wait(1.2)
	_shot("02_enemies")
	lines.append("enemy types spawned=%d" % _count_children(main.enemy_parent))

	# Upgrade modules + an upgraded fighter for the camera.
	for k in 5:
		var p: Pickup = Pickup.make([Pickup.Kind.GUN, Pickup.Kind.SIDE, Pickup.Kind.MISSILE, Pickup.Kind.REPAIR, Pickup.Kind.SCORE][k], ["ОРУДИЕ", "БОКОВЫЕ", "РАКЕТЫ", "РЕМОНТ", "БОНУС"][k], 30)
		p.position = Vector2(80.0 + float(k) * 95.0, 640.0)
		p.speed = 0.0
		p.life = 999.0
		main.world.add_child(p)
	main.player.apply_pickup("gun")
	main.player.apply_pickup("gun")
	main.player.apply_pickup("side")
	main.player.apply_pickup("side")
	main.player.apply_pickup("missile")
	main.hud.set_weapons(main.player.weapons)
	Input.action_press("fire")
	await _wait(0.7)
	_shot("02b_upgrades")
	Input.action_release("fire")
	lines.append("upgrade test: gun=%d side=%d missile=%d pickups=%d" % [
		main.player.weapons.level, main.player.weapons.side_level, main.player.weapons.missile_level, _count("pickups")])

	# Touch input: a held finger must move the ship AND fire at the same time.
	var touch_from: Vector2 = main.player.position
	var touch_from_bullets: int = _count_children(main.bullet_layer)
	_send_touch(Vector2(150.0, 700.0), true)
	await _wait(0.6)
	lines.append("touch: held=%s pos=(%.0f,%.0f)->(%.0f,%.0f) bullets=%d->%d" % [
		main.player._touch_fire, touch_from.x, touch_from.y,
		main.player.position.x, main.player.position.y,
		touch_from_bullets, _count_children(main.bullet_layer)])
	_send_touch(Vector2(150.0, 700.0), false)
	await _wait(0.2)
	lines.append("touch: after release held=%s" % main.player._touch_fire)

	# On-screen pause / mute buttons (the web build has no ESC key).
	_shot("02c_hud_buttons")
	lines.append("hud buttons during play: pause=%s mute=%s state=%d" % [
		main.overlay._pause_btn.visible, main.overlay._mute_btn.visible, main.state])
	lines.append("pause btn rect: %s" % main.overlay._pause_btn.get_global_rect())
	lines.append("mute btn rect: %s" % main.overlay._mute_btn.get_global_rect())
	var mute_before: bool = Audio.muted
	main.overlay._mute_btn.pressed.emit()
	await _wait(0.1)
	lines.append("mute button: %s -> %s glyph=%s" % [mute_before, Audio.muted, main.overlay._mute_btn.text])
	main.overlay._mute_btn.pressed.emit()
	await _wait(0.1)

	main.overlay._pause_btn.pressed.emit()
	await _wait(0.2)
	lines.append("pause button: state=%d paused=%s overlay=%s hud_buttons=%s" % [
		main.state, get_tree().paused, main.overlay.is_screen_visible(), main.overlay._pause_btn.visible])
	_shot("02d_pause")

	# From the pause screen the "В меню" button must return to the title screen.
	var menu_btn: Button = null
	for c in main.overlay._box.get_children():
		if c is Button and (c as Button).text == "В меню":
			menu_btn = c as Button
	if menu_btn != null:
		menu_btn.pressed.emit()
	else:
		lines.append("ERROR: menu button not found on pause screen")
	await _wait(0.3)
	lines.append("menu button: state=%d paused=%s overlay=%s hud_buttons=%s" % [
		main.state, get_tree().paused, main.overlay.is_screen_visible(), main.overlay._pause_btn.visible])

	# And the pause button must work again in a fresh run.
	main.overlay.start_requested.emit()
	await _wait(0.3)
	main.overlay._pause_btn.pressed.emit()
	await _wait(0.2)
	lines.append("pause in new run: state=%d paused=%s" % [main.state, get_tree().paused])
	main.overlay._pause_btn.pressed.emit()
	await _wait(0.2)
	lines.append("resume in new run: state=%d paused=%s" % [main.state, get_tree().paused])

	# Boss
	var b := BossShip.new()
	main.enemy_parent.add_child(b)
	main._on_boss_arrived(b)
	await _wait(2.6)
	lines.append("boss check: valid=%s state=%d paused=%s" % [is_instance_valid(b), main.state, get_tree().paused])
	_shot("03_boss")
	lines.append("boss hp=%.0f phase=%d satellites=%d" % [b.hp, b.phase, b.satellites.size()])

	b.take_hit(b.max_hp * 0.4, b.global_position)
	await _wait(0.8)
	_shot("04_boss_phase2")
	lines.append("after damage: hp=%.0f phase=%d" % [b.hp, b.phase])

	b.take_hit(b.max_hp * 0.4, b.global_position)
	await _wait(0.8)
	_shot("05_boss_phase3")
	lines.append("after damage: hp=%.0f phase=%d" % [b.hp, b.phase])

	# Kill the flagship and watch the explosion + victory screen.
	b.take_hit(1e6, b.global_position)
	lines.append("after lethal hit: hp=%.0f dead=%s" % [b.hp, b.dead])
	await _wait(0.7)
	_shot("06_explosion")
	await _wait(4.2)
	_shot("07_victory")
	lines.append("final state=%d score=%d overlay=%s boss_in_tree=%s" % [
		main.state, main.score, main.overlay.is_screen_visible(),
		is_instance_valid(b) and b.is_inside_tree()])
	_finish()


# --------------------------------------------------------------------------
## Drags the ship under the nearest enemy so the autopilot test can actually
## score hits (the game follows the mouse when it moves).
func _aim_at_nearest_enemy() -> void:
	if main.player == null or not is_instance_valid(main.player):
		return
	var best: Node = null
	var best_d := 1e18
	for e in get_tree().get_nodes_in_group("enemy_targets"):
		if not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		var d: float = e.global_position.distance_squared_to(main.player.global_position)
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		return
	var target: Vector2 = best.global_position
	target.y = clampf(target.y, 120.0, 900.0)
	target.x = clampf(target.x, 32.0, 508.0)
	main.player.position = target


func _on_wave_started(index: int, _total: int, title: String, _subtitle: String) -> void:
	lines.append("wave %d: %s" % [index, title])


func _on_boss_arrived(_boss: BossShip) -> void:
	lines.append("boss_arrived signal received")


func _on_player_died() -> void:
	lines.append("player died (unexpected in god mode)")


func _count(group: String) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group(group):
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			n += 1
	return n


func _count_children(node: Node) -> int:
	var n := 0
	for c in node.get_children():
		if not c.is_queued_for_deletion():
			n += 1
	return n


## Injects a synthetic finger press / release into the input pipeline.
func _send_touch(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = pos
	ev.pressed = pressed
	Input.parse_input_event(ev)
	if pressed:
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = pos
		drag.relative = Vector2.ZERO
		Input.parse_input_event(drag)


func _shot(name: String) -> void:
	if no_shots:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var img := vp.get_texture().get_image()
	if img == null:
		lines.append("screenshot failed: %s" % name)
		return
	var path := shots_dir + "smoke_%s.png" % name
	var err := img.save_png(path)
	lines.append("shot %s -> %s (err=%d)" % [name, path, err])


func _finish() -> void:
	Input.action_release("fire")
	Engine.time_scale = 1.0
	print("\n===== SMOKE TEST REPORT =====")
	for l in lines:
		print("  " + l)
	print("===== END REPORT =====\n")
	get_tree().quit()
