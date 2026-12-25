class_name WaveDirector
extends Node
## Plays the seven enemy waves and then the flagship. Waves are data-driven
## timelines of spawn events; a wave ends when its enemies are gone.

signal wave_started(index: int, total: int, title: String, subtitle: String)
signal wave_cleared(index: int, total: int)
signal boss_arrived(boss: BossShip)
signal all_cleared()
signal enemy_killed(enemy: Node)

enum State { IDLE, WAIT_NEXT, SPAWNING, CLEARING, BOSS_WAIT, BOSS, DONE }

const TOTAL_WAVES := 7

var enemy_parent: Node = null
var state: int = State.IDLE
var index: int = 0
var wave_t: float = 0.0
var _timer: float = 0.0
var _events: Array = []
var _waves: Array = []


func _ready() -> void:
	_build_waves()


func start() -> void:
	index = 0
	_events.clear()
	wave_t = 0.0
	state = State.WAIT_NEXT
	_timer = 1.6


func _process(delta: float) -> void:
	match state:
		State.WAIT_NEXT:
			_timer -= delta
			if _timer <= 0.0:
				_begin_wave()
		State.SPAWNING:
			wave_t += delta
			while not _events.is_empty() and float(_events[0].t) <= wave_t:
				_spawn(_events.pop_front())
			if _events.is_empty():
				state = State.CLEARING
		State.CLEARING:
			if _alive_wave_enemies() == 0:
				_finish_wave()
		State.BOSS_WAIT:
			_timer -= delta
			if _timer <= 0.0:
				_spawn_boss()
		State.BOSS:
			if not _has_boss():
				state = State.DONE
				all_cleared.emit()


func _begin_wave() -> void:
	var wave: Dictionary = _waves[index]
	state = State.SPAWNING
	wave_t = 0.0
	_events = (wave.events as Array).duplicate(true)
	_events.sort_custom(func(a, b): return float(a.t) < float(b.t))
	wave_started.emit(index + 1, TOTAL_WAVES, wave.title, wave.subtitle)


func _finish_wave() -> void:
	wave_cleared.emit(index + 1, TOTAL_WAVES)
	index += 1
	if index < TOTAL_WAVES:
		state = State.WAIT_NEXT
		_timer = 2.2
	else:
		state = State.BOSS_WAIT
		_timer = 1.9


func _spawn(event: Dictionary) -> void:
	if enemy_parent == null:
		return
	var e := EnemyShip.make(event.type, event.params)
	e.killed.connect(_on_enemy_killed)
	enemy_parent.add_child(e)


func _on_enemy_killed(enemy: EnemyShip) -> void:
	enemy_killed.emit(enemy)


func _spawn_boss() -> void:
	state = State.BOSS
	var b := BossShip.new()
	if enemy_parent != null:
		enemy_parent.add_child(b)
	boss_arrived.emit(b)


func _alive_wave_enemies() -> int:
	var count := 0
	for e in get_tree().get_nodes_in_group("wave_enemies"):
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			count += 1
	return count


func _has_boss() -> bool:
	for b in get_tree().get_nodes_in_group("boss"):
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			return true
	return false


# --------------------------------------------------------------------------
# Wave data
# --------------------------------------------------------------------------
func _squad(type_id: String, count: int, x0: float, step: float, t0: float, dt: float, base: Dictionary) -> Array:
	var out: Array = []
	for i in count:
		var params := base.duplicate(true)
		params["x"] = x0 + step * float(i)
		params["phase"] = float(i) * 0.6
		params["fire_delay"] = float(base.get("fire_delay", 1.0)) + float(i) * 0.24
		out.append({"t": t0 + dt * float(i), "type": type_id, "params": params})
	return out


func _darters(count: int, from_left: bool, t0: float, dt: float, duration: float) -> Array:
	var out: Array = []
	for i in count:
		var sx := 60.0 if from_left else 480.0
		var cx := 210.0 + float(i) * 14.0 if from_left else 330.0 - float(i) * 14.0
		var ex := 470.0 if from_left else 70.0
		var params := {
			"start": Vector2(sx + float(i) * 18.0, -40.0 - float(i) * 34.0),
			"ctrl": Vector2(cx, 300.0 + float(i) * 26.0),
			"exit": Vector2(ex, 1010.0),
			"duration": duration + float(i) * 0.14,
			"fire_interval": 1.7,
			"fire_delay": 0.9 + float(i) * 0.3,
		}
		out.append({"t": t0 + dt * float(i), "type": "darter", "params": params})
	return out


func _build_waves() -> void:
	_waves = []

	# --- Wave 1: scouts in two crossing lines ---
	_waves.append({
		"title": "АВАНГАРД",
		"subtitle": "Разведчики первого звена",
		"events": _squad("scout", 5, 130.0, 70.0, 0.6, 0.14, {
			"amp": 55.0, "freq": 2.0, "speed": 90.0,
			"fire_interval": 1.9, "fire_delay": 1.2,
		}) + _squad("scout", 5, 410.0, -70.0, 2.4, 0.14, {
			"amp": 55.0, "freq": 2.2, "speed": 92.0,
			"fire_interval": 2.1, "fire_delay": 1.1,
		}),
	})

	# --- Wave 2: drone swarm from both flanks ---
	_waves.append({
		"title": "РОЙ",
		"subtitle": "Тараны «Оса» идут стеной",
		"events": _squad("drone", 8, 90.0, 52.0, 0.4, 0.08, {
			"amp": 80.0, "freq": 3.0, "speed": 155.0,
		}) + _squad("drone", 8, 450.0, -52.0, 1.9, 0.08, {
			"amp": 80.0, "freq": 3.4, "speed": 160.0,
		}) + _squad("scout", 2, 200.0, 140.0, 4.2, 0.4, {
			"amp": 60.0, "freq": 2.1, "speed": 95.0,
			"fire_interval": 2.0, "fire_delay": 1.3,
		}),
	})

	# --- Wave 3: darters diving in arcs ---
	_waves.append({
		"title": "КЛИНКИ",
		"subtitle": "Перехватчики пикируют с флангов",
		"events": _darters(4, true, 0.5, 0.35, 3.0) + _darters(4, false, 2.8, 0.35, 3.0)
			+ _squad("scout", 2, 250.0, 40.0, 5.4, 0.4, {
				"amp": 50.0, "freq": 2.3, "speed": 96.0,
				"fire_interval": 2.0, "fire_delay": 1.2,
			}),
	})

	# --- Wave 4: gunship battery with scout screen ---
	_waves.append({
		"title": "БАТАРЕЯ",
		"subtitle": "Штурмовики держат верх экрана",
		"events": [
			{"t": 0.4, "type": "gunship", "params": {
				"x": 110.0, "hover_y": 190.0, "amp": 100.0, "freq": 0.85, "phase": 0.0,
				"speed": 110.0, "fire_interval": 2.0, "fire_delay": 1.6, "duration": 15.0}},
			{"t": 1.2, "type": "gunship", "params": {
				"x": 430.0, "hover_y": 210.0, "amp": 100.0, "freq": 0.8, "phase": 1.6,
				"speed": 110.0, "fire_interval": 2.0, "fire_delay": 1.6, "duration": 15.0}},
			{"t": 2.0, "type": "gunship", "params": {
				"x": 270.0, "hover_y": 150.0, "amp": 110.0, "freq": 0.9, "phase": 3.1,
				"speed": 115.0, "fire_interval": 1.9, "fire_delay": 1.7, "duration": 15.0}},
		] + _squad("scout", 4, 150.0, 60.0, 3.2, 0.14, {
			"amp": 58.0, "freq": 2.1, "speed": 92.0,
			"fire_interval": 2.0, "fire_delay": 1.2,
		}) + _squad("scout", 4, 390.0, -60.0, 5.4, 0.14, {
			"amp": 58.0, "freq": 2.4, "speed": 94.0,
			"fire_interval": 2.0, "fire_delay": 1.2,
		}),
	})

	# --- Wave 5: bomber escort ---
	_waves.append({
		"title": "ЭСКАДРА",
		"subtitle": "Тяжёлые бомбардировщики под прикрытием",
		"events": [
			{"t": 0.5, "type": "bomber", "params": {
				"x": 170.0, "amp": 50.0, "freq": 0.7, "phase": 0.0, "speed": 42.0,
				"fire_interval": 2.5, "fire_delay": 1.4, "duration": 19.0}},
			{"t": 3.4, "type": "bomber", "params": {
				"x": 370.0, "amp": 50.0, "freq": 0.7, "phase": 2.1, "speed": 42.0,
				"fire_interval": 2.5, "fire_delay": 1.4, "duration": 19.0}},
		] + _darters(2, true, 2.0, 0.5, 3.1) + _darters(2, false, 5.2, 0.5, 3.1)
			+ _squad("scout", 3, 180.0, 70.0, 6.4, 0.14, {
				"amp": 56.0, "freq": 2.2, "speed": 92.0,
				"fire_interval": 2.0, "fire_delay": 1.2,
			}) + _squad("scout", 3, 360.0, -70.0, 7.0, 0.14, {
				"amp": 56.0, "freq": 2.2, "speed": 92.0,
				"fire_interval": 2.0, "fire_delay": 1.2,
			}),
	})

	# --- Wave 6: sentinels, swarms and knives at once ---
	_waves.append({
		"title": "МЯСОРУБКА",
		"subtitle": "Орудия, рой и перехватчики",
		"events": [
			{"t": 0.4, "type": "sentinel", "params": {
				"x": 130.0, "hover_y": 150.0, "speed": 130.0, "phase": 0.0,
				"fire_interval": 2.6, "fire_delay": 1.5, "burst_count": 2, "burst_gap": 0.17, "duration": 18.0}},
			{"t": 0.9, "type": "sentinel", "params": {
				"x": 410.0, "hover_y": 170.0, "speed": 130.0, "phase": 1.4,
				"fire_interval": 2.6, "fire_delay": 1.5, "burst_count": 2, "burst_gap": 0.17, "duration": 18.0}},
		] + _squad("drone", 8, 90.0, 52.0, 1.5, 0.08, {
			"amp": 85.0, "freq": 3.1, "speed": 160.0,
		}) + _squad("drone", 8, 450.0, -52.0, 3.0, 0.08, {
			"amp": 85.0, "freq": 3.3, "speed": 165.0,
		}) + _darters(3, true, 4.2, 0.4, 3.0) + _darters(3, false, 5.6, 0.4, 3.0),
	})

	# --- Wave 7: elites before the flagship ---
	_waves.append({
		"title": "ЭЛИТА",
		"subtitle": "Гвардия флагмана «Горгона»",
		"events": [
			{"t": 0.5, "type": "elite", "params": {
				"x": 100.0, "amp": 120.0, "freq": 1.5, "phase": 0.0, "speed": 70.0,
				"fire_interval": 1.5, "fire_delay": 1.4, "duration": 16.0}},
			{"t": 1.1, "type": "elite", "params": {
				"x": 200.0, "amp": 120.0, "freq": 1.5, "phase": 1.2, "speed": 72.0,
				"fire_interval": 1.5, "fire_delay": 1.4, "duration": 16.0}},
			{"t": 1.7, "type": "elite", "params": {
				"x": 340.0, "amp": 120.0, "freq": 1.5, "phase": 2.4, "speed": 72.0,
				"fire_interval": 1.5, "fire_delay": 1.4, "duration": 16.0}},
			{"t": 2.3, "type": "elite", "params": {
				"x": 440.0, "amp": 120.0, "freq": 1.5, "phase": 3.6, "speed": 70.0,
				"fire_interval": 1.5, "fire_delay": 1.4, "duration": 16.0}},
			{"t": 3.6, "type": "gunship", "params": {
				"x": 150.0, "hover_y": 200.0, "amp": 100.0, "freq": 0.85, "phase": 0.4,
				"speed": 110.0, "fire_interval": 2.0, "fire_delay": 1.6, "duration": 16.0}},
			{"t": 4.2, "type": "gunship", "params": {
				"x": 390.0, "hover_y": 230.0, "amp": 100.0, "freq": 0.85, "phase": 2.0,
				"speed": 110.0, "fire_interval": 2.0, "fire_delay": 1.6, "duration": 16.0}},
		] + _squad("drone", 8, 120.0, 48.0, 5.6, 0.08, {
			"amp": 78.0, "freq": 3.2, "speed": 158.0,
		}),
	})
