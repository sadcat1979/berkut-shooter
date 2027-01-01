extends Node2D
## Main game controller: builds the scene, runs the wave director and the
## boss, owns the run state machine (menu / playing / paused / ended).

const VIEWPORT := Vector2(540.0, 960.0)
const BOSS_NAME := "ФЛАГМАН «ГОРГОНА»"

## Chance that a destroyed enemy leaves a weapon module behind.
## Multiplied by Settings.drop_mult (difficulty).
const DROP_CHANCE := {
	"scout": 0.10,
	"drone": 0.04,
	"darter": 0.10,
	"gunship": 0.38,
	"bomber": 0.90,
	"sentinel": 0.24,
	"elite": 0.42,
}

enum State { MENU, PLAYING, PAUSED, ENDING, ENDED }

var state: int = State.MENU
var score: int = 0
var kills: int = 0
var run_time: float = 0.0

var _rng := RandomNumberGenerator.new()
var _pickup_serial: int = 0

var background: ColorRect
var world: Node2D
var enemy_parent: Node2D
var bullet_layer: BulletLayer
var fx_layer: FxLayer
var player: PlayerShip
var director: WaveDirector
var hud: Hud
var overlay: UiOverlay
var boss: BossShip = null

var _flash_rect: ColorRect
var _shake: float = 0.0
var _flash_alpha: float = 0.0
var _flash_color: Color = Color.WHITE
var _boss_ref: BossShip = null


func _ready() -> void:
	add_to_group("game")
	# Must keep running while paused so ESC can resume the game.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_scene()
	_connect_overlay()

	Audio.play_music("music")
	hud.visible = false
	overlay.set_hud_buttons(false)
	overlay.show_menu()
	state = State.MENU


func _build_scene() -> void:
	# Animated space backdrop
	background = ColorRect.new()
	background.name = "Background"
	background.position = Vector2.ZERO
	background.size = VIEWPORT
	background.color = Palette.BG
	# Controls consume mouse/touch events in the GUI phase; without IGNORE the
	# full-screen backdrop would swallow mouse motion and the ship could not
	# follow the cursor (mouse or touch on the web build).
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/space.gdshader")
	background.material = mat
	add_child(background)

	# Everything that shakes lives in "world". Main itself runs while paused
	# (to handle input), so the gameplay world must opt back into pausing.
	world = Node2D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)

	fx_layer = FxLayer.new()
	fx_layer.name = "FxLayer"
	world.add_child(fx_layer)

	bullet_layer = BulletLayer.new()
	bullet_layer.name = "BulletLayer"
	world.add_child(bullet_layer)

	enemy_parent = Node2D.new()
	enemy_parent.name = "Enemies"
	world.add_child(enemy_parent)

	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)

	# Fullscreen damage flash
	var flash_layer := CanvasLayer.new()
	flash_layer.layer = 30
	flash_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(flash_layer)
	_flash_rect = ColorRect.new()
	_flash_rect.color = Palette.alpha(Color.WHITE, 0.0)
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_layer.add_child(_flash_rect)

	overlay = UiOverlay.new()
	overlay.name = "Overlay"
	add_child(overlay)


func _connect_overlay() -> void:
	overlay.start_requested.connect(_start_run)
	overlay.resume_requested.connect(_resume)
	overlay.restart_requested.connect(_start_run)
	overlay.menu_requested.connect(_go_to_menu)
	overlay.fullscreen_requested.connect(_toggle_fullscreen)
	overlay.pause_requested.connect(_on_pause_button)
	overlay.mute_requested.connect(_on_mute_button)


## On-screen pause button (touch screens and the web build have no ESC key).
func _on_pause_button() -> void:
	if state == State.PLAYING:
		_pause()
	elif state == State.PAUSED:
		_resume()


func _on_mute_button() -> void:
	Audio.toggle_mute()
	overlay.refresh_mute_label()


# --------------------------------------------------------------------------
# Run lifecycle
# --------------------------------------------------------------------------
func _start_run() -> void:
	_clear_world()
	get_tree().paused = false
	state = State.PLAYING

	score = 0
	kills = 0
	run_time = 0.0
	_shake = 0.0
	_flash_alpha = 0.0

	player = PlayerShip.new()
	player.position = Vector2(270.0, 780.0)
	world.add_child(player)
	player.died.connect(_on_player_died)

	director = WaveDirector.new()
	director.enemy_parent = enemy_parent
	director.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(director)
	director.wave_started.connect(_on_wave_started)
	director.wave_cleared.connect(_on_wave_cleared)
	director.boss_arrived.connect(_on_boss_arrived)
	director.all_cleared.connect(_on_all_cleared)
	director.enemy_killed.connect(_on_enemy_killed)

	hud.visible = true
	hud.clear_all()
	hud.set_hp(player.hp, player.max_hp)
	hud.set_score(0)
	hud.set_weapons(player.weapons)
	hud.show_hint()
	_rng.randomize()

	overlay.hide_all()
	Audio.play_music("music")
	director.start()


func _clear_world() -> void:
	if director != null and is_instance_valid(director):
		director.queue_free()
		director = null
	if player != null and is_instance_valid(player):
		player.queue_free()
		player = null
	if _boss_ref != null and is_instance_valid(_boss_ref):
		_boss_ref.queue_free()
		_boss_ref = null
	boss = null
	for c in enemy_parent.get_children():
		c.queue_free()
	bullet_layer.clear_all()
	for c in fx_layer.get_children():
		c.queue_free()
	for g in ["pickups", "missiles"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n):
				n.queue_free()


func _go_to_menu() -> void:
	get_tree().paused = false
	_clear_world()
	state = State.MENU
	hud.clear_all()
	hud.visible = false
	Audio.play_music("music")
	overlay.set_hud_buttons(false)
	overlay.show_menu()


func _pause() -> void:
	if state != State.PLAYING:
		return
	state = State.PAUSED
	get_tree().paused = true
	overlay.show_pause()


func _resume() -> void:
	if state != State.PAUSED:
		return
	state = State.PLAYING
	get_tree().paused = false
	overlay.hide_all()


func _toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _stats() -> Dictionary:
	return {"score": score, "kills": kills, "time": run_time}


# --------------------------------------------------------------------------
# Input
# --------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if state == State.PLAYING:
			_pause()
		elif state == State.PAUSED:
			_resume()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("mute"):
		Audio.toggle_mute()
		overlay.refresh_mute_label()
	elif event.is_action_pressed("toggle_fullscreen"):
		_toggle_fullscreen()
	elif event.is_action_pressed("confirm"):
		if state == State.MENU:
			_start_run()
			get_viewport().set_input_as_handled()
		elif state == State.ENDED:
			_start_run()
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == State.PLAYING:
		_pause()


# --------------------------------------------------------------------------
# Frame update
# --------------------------------------------------------------------------
func _process(delta: float) -> void:
	if state == State.PLAYING:
		run_time += delta

	# Screen shake
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - 42.0 * delta)
		world.position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake
		if _shake <= 0.0:
			world.position = Vector2.ZERO
	else:
		world.position = Vector2.ZERO

	# Damage flash
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - 2.6 * delta)
		_flash_rect.color = Palette.alpha(_flash_color, _flash_alpha)

	# Keep the HUD in sync with the player's armour
	if player != null and is_instance_valid(player) and state != State.MENU:
		hud.set_hp(player.hp, player.max_hp)


# --------------------------------------------------------------------------
# Callbacks
# --------------------------------------------------------------------------
func _on_wave_started(index: int, total: int, title: String, subtitle: String) -> void:
	hud.set_wave(index, total)
	hud.show_wave_title(title, subtitle)
	Audio.play("wave_start", -2.0)
	_shake_screen(4.0)


func _on_wave_cleared(_index: int, _total: int) -> void:
	hud.show_cleared()
	Audio.play("wave_clear", -2.0)


func _on_boss_arrived(b: BossShip) -> void:
	boss = b
	_boss_ref = b
	b.boss_died.connect(_on_boss_died)
	b.phase_changed.connect(_on_boss_phase)
	b.hp_changed.connect(_on_boss_hp)

	Audio.play("boss_alarm", -1.0)
	Audio.play_music("music_boss")
	_shake_screen(12.0)
	_flash_screen(Palette.alpha(Palette.RED, 0.5), 0.45)
	hud.show_boss(BOSS_NAME, b.max_hp)


func _on_boss_hp(hp: float) -> void:
	hud.update_boss(hp)


func _on_all_cleared() -> void:
	# Safety net: if the boss died outside the normal path, end the run.
	if state == State.PLAYING and _boss_ref == null:
		_end_run(true)


func _on_boss_died() -> void:
	hud.hide_boss()
	_end_run(true)


func _on_boss_phase(_phase: int) -> void:
	_shake_screen(16.0)
	_flash_screen(Palette.alpha(Palette.ORANGE, 0.5), 0.4)


func _on_player_hit(_dmg: float) -> void:
	_shake_screen(9.0)
	_flash_screen(Palette.alpha(Palette.RED, 0.45), 0.28)


func _on_enemy_killed(enemy: Node) -> void:
	score += int(enemy.score_value)
	kills += 1
	hud.set_score(score)
	_shake_screen(2.0)

	# Weapon modules: dropped by certain ships, guaranteed for heavy hulls.
	var drop_pos: Vector2 = enemy.global_position
	var chance := 0.55
	if enemy is EnemyShip:
		chance = float(DROP_CHANCE.get((enemy as EnemyShip).type, 0.1))
	chance *= Settings.drop_mult
	if _rng.randf() <= chance:
		_spawn_pickup(drop_pos)

	# Score milestones grant a free upgrade as well.
	if player != null and is_instance_valid(player):
		if player.weapons.check_score(score):
			_on_weapon_upgraded(player.weapons.last_upgrade)


## Spawns a floating upgrade module. kind_hint forces a specific module.
func _spawn_pickup(pos: Vector2, kind_hint: String = "") -> void:
	if player == null or not is_instance_valid(player):
		return
	var kind := kind_hint
	if kind == "":
		kind = WeaponSystem.pick_drop(_rng, player.weapons.level, player.weapons.side_level, player.weapons.missile_level)

	var pickup: Pickup
	match kind:
		"gun":
			pickup = Pickup.make(Pickup.Kind.GUN, "ОРУДИЕ", 0)
		"side":
			pickup = Pickup.make(Pickup.Kind.SIDE, "БОКОВЫЕ", 0)
		"missile":
			pickup = Pickup.make(Pickup.Kind.MISSILE, "РАКЕТЫ", 0)
		"repair":
			pickup = Pickup.make(Pickup.Kind.REPAIR, "РЕМОНТ", 30)
		_:
			pickup = Pickup.make(Pickup.Kind.SCORE, "БОНУС", 250)

	pickup.position = Vector2(clampf(pos.x, 40.0, VIEWPORT.x - 40.0), clampf(pos.y, 90.0, VIEWPORT.y - 160.0))
	pickup.phase = _rng.randf() * TAU
	pickup.speed = 95.0 + _rng.randf() * 25.0
	world.add_child(pickup)
	_pickup_serial += 1


func _on_pickup_collected(pickup: Pickup) -> void:
	if state != State.PLAYING:
		return
	if player == null or not is_instance_valid(player) or not player.alive:
		return
	var kind_str := "gun"
	match pickup.kind:
		Pickup.Kind.GUN:
			kind_str = "gun"
		Pickup.Kind.SIDE:
			kind_str = "side"
		Pickup.Kind.MISSILE:
			kind_str = "missile"
		Pickup.Kind.REPAIR:
			kind_str = "repair"
		Pickup.Kind.SCORE:
			kind_str = "score"

	var result: String = player.apply_pickup(kind_str)
	if pickup.kind == Pickup.Kind.SCORE:
		score += pickup.value
		hud.set_score(score)
		hud.show_toast("+%d ОЧКОВ" % pickup.value, Palette.GOLD)
	elif pickup.kind == Pickup.Kind.REPAIR:
		hud.show_toast("КОРПУС +%d" % pickup.value, Palette.RED)
	else:
		_on_weapon_upgraded(result)

	Audio.play("hit", 0.0, 1.25)
	var fx := get_tree().get_first_node_in_group("fx_layer")
	if fx != null:
		fx.spawn("spark", pickup.global_position, pickup.tint(), 1.3)


func _on_weapon_upgraded(text: String) -> void:
	hud.set_weapons(player.weapons)
	hud.show_toast(text, player.weapons.color())
	Audio.play("wave_start", -8.0, 1.25)


func _on_player_died() -> void:
	if state != State.PLAYING:
		return
	state = State.ENDING
	_shake_screen(22.0)
	_flash_screen(Palette.alpha(Palette.RED, 0.6), 0.55)
	Audio.stop_music()
	await get_tree().create_timer(1.7).timeout
	if state != State.ENDING:
		return
	for p in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(p):
			p.queue_free()
	Audio.play("game_over", 0.0)
	overlay.show_end(false, _stats())
	state = State.ENDED


func _end_run(victory: bool) -> void:
	if state == State.ENDING or state == State.ENDED:
		return
	state = State.ENDING
	_shake_screen(26.0 if victory else 12.0)
	_flash_screen(Color.WHITE, 0.6 if victory else 0.3)
	Audio.stop_music()
	await get_tree().create_timer(2.4 if victory else 1.4).timeout
	if state != State.ENDING:
		return
	for p in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(p):
			p.queue_free()
	if victory:
		Audio.play("victory", 0.0)
	overlay.show_end(victory, _stats())
	state = State.ENDED


# --------------------------------------------------------------------------
# Effects
# --------------------------------------------------------------------------
func _shake_screen(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _flash_screen(color: Color, alpha: float) -> void:
	_flash_color = color
	_flash_alpha = maxf(_flash_alpha, alpha)
