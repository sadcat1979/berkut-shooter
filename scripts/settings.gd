extends Node
## Autoload "Settings": difficulty level and music volume.
## Both are persisted to user://settings.cfg so they survive restarts.

signal settings_changed()

const SAVE_PATH := "user://settings.cfg"

enum Level { NOVICE, PILOT, ACE }

const LEVEL_NAMES := ["НОВИЧОК", "ПИЛОТ", "АС"]
const LEVEL_HINTS := [
	"Урон врагов ниже, модули оружия выпадают чаще",
	"Сбалансированный бой: урон выше, дроп реже",
	"Тяжёлый бой: много урона, улучшения почти не падают",
]

## Base damage values before the difficulty multiplier is applied.
const BASE := {
	# difficulty -> {damage, fire_rate, hp, drop, score_step, boss_hp, invuln}
	0: {"damage": 1.6, "fire_rate": 1.0, "hp": 1.0, "drop": 0.70, "score_step": 1800, "boss_hp": 1.0, "invuln": 1.25},
	1: {"damage": 2.1, "fire_rate": 1.25, "hp": 1.25, "drop": 0.50, "score_step": 2400, "boss_hp": 1.25, "invuln": 1.10},
	2: {"damage": 2.7, "fire_rate": 1.50, "hp": 1.50, "drop": 0.35, "score_step": 3200, "boss_hp": 1.50, "invuln": 1.00},
}

var difficulty: int = Level.NOVICE
var music_level: float = 0.7

var damage_mult: float = 1.6
var fire_mult: float = 1.0
var hp_mult: float = 1.0
var drop_mult: float = 0.7
var score_step: int = 1500
var boss_hp_mult: float = 1.0
var invuln_time: float = 1.25


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	_refresh()
	apply_music_volume()


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	difficulty = clampi(int(cfg.get_value("game", "difficulty", Level.NOVICE)), 0, LEVEL_NAMES.size() - 1)
	music_level = clampf(float(cfg.get_value("game", "music", 0.7)), 0.0, 1.0)


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "difficulty", difficulty)
	cfg.set_value("game", "music", music_level)
	cfg.save(SAVE_PATH)


func _refresh() -> void:
	var d: Dictionary = BASE[difficulty]
	damage_mult = float(d.damage)
	fire_mult = float(d.fire_rate)
	hp_mult = float(d.hp)
	drop_mult = float(d.drop)
	score_step = int(d.score_step)
	boss_hp_mult = float(d.boss_hp)
	invuln_time = float(d.invuln)


func set_difficulty(level: int, save: bool = true) -> void:
	var next := clampi(level, 0, LEVEL_NAMES.size() - 1)
	if next == difficulty:
		return
	difficulty = next
	_refresh()
	if save:
		_save()
	settings_changed.emit()


func cycle_difficulty(step: int) -> void:
	set_difficulty((difficulty + step + LEVEL_NAMES.size()) % LEVEL_NAMES.size())


func level_name() -> String:
	return LEVEL_NAMES[difficulty]


func level_hint() -> String:
	return LEVEL_HINTS[difficulty]


func set_music_volume(value: float, save: bool = true) -> void:
	var next := clampf(value, 0.0, 1.0)
	if is_equal_approx(next, music_level):
		return
	music_level = next
	if save:
		_save()
	Audio.set_music_volume(music_level)
	settings_changed.emit()


func apply_music_volume() -> void:
	Audio.set_music_volume(music_level)