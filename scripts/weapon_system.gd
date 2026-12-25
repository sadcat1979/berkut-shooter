class_name WeaponSystem
extends RefCounted
## Player weapon upgrades. Levels are collected as floating pickups dropped by
## destroyed enemies (and awarded for score milestones).
##
## Two independent barrels chains:
##   * "gun"  — forward cannons under the wing roots (single, twin, quad, vulcan)
##   * "side" — wingtip pods that unlock on level 2 and fire diagonally
## "missile" adds homing warheads on a separate timer.


const MAX_LEVEL := 5
const SCORE_STEP := 1500

## Per-level tuning: fire interval, damage, shot speed, side-gun params.
const GUN_LEVELS := [
	{"interval": 0.115, "damage": 10.0, "speed": 840.0},
	{"interval": 0.105, "damage": 10.0, "speed": 880.0},
	{"interval": 0.098, "damage": 11.0, "speed": 900.0},
	{"interval": 0.088, "damage": 12.0, "speed": 940.0},
	{"interval": 0.072, "damage": 13.5, "speed": 1000.0},
]

const SIDE_LEVELS := [
	{"interval": 0.30, "damage": 8.0, "speed": 720.0, "spread": 0.34},
	{"interval": 0.24, "damage": 9.0, "speed": 780.0, "spread": 0.28},
	{"interval": 0.20, "damage": 10.0, "speed": 820.0, "spread": 0.22},
]

const MISSILE_LEVELS := [
	{"interval": 1.5, "damage": 34.0, "speed": 430.0, "turn": 3.2},
	{"interval": 1.15, "damage": 40.0, "speed": 480.0, "turn": 4.0},
]

const COLOR_BY_LEVEL := {
	1: Palette.CYAN,
	2: Palette.GREEN,
	3: Palette.GOLD,
	4: Palette.ORANGE,
	5: Palette.RED,
}

var level: int = 1
var side_level: int = 0
var missile_level: int = 0
var next_score_step: int = SCORE_STEP
## Points needed for the next free upgrade (set from the difficulty settings).
var step: int = SCORE_STEP

var gun_timer: float = 0.0
var side_timer: float = 0.0
var missile_timer: float = 0.0

var last_upgrade: String = ""
var last_upgrade_t: float = 0.0


func reset() -> void:
	level = 1
	side_level = 0
	missile_level = 0
	step = SCORE_STEP
	next_score_step = SCORE_STEP
	gun_timer = 0.0
	side_timer = 0.0
	missile_timer = 0.0
	last_upgrade = ""
	last_upgrade_t = 0.0


func color() -> Color:
	return COLOR_BY_LEVEL.get(level, Palette.CYAN)


func side_color() -> Color:
	return COLOR_BY_LEVEL.get(side_level, Palette.GREEN)


func missile_color() -> Color:
	return Palette.VIOLET


func gun_config() -> Dictionary:
	return GUN_LEVELS[clampi(level - 1, 0, GUN_LEVELS.size() - 1)]


func side_config() -> Dictionary:
	if side_level <= 0:
		return {}
	return SIDE_LEVELS[clampi(side_level - 1, 0, SIDE_LEVELS.size() - 1)]


func missile_config() -> Dictionary:
	if missile_level <= 0:
		return {}
	return MISSILE_LEVELS[clampi(missile_level - 1, 0, MISSILE_LEVELS.size() - 1)]


func total_level() -> int:
	return level + side_level + missile_level


func describe() -> String:
	return "ОРУДИЕ УР.%d" % level


## Applies a pickup. Returns a short human-readable result line.
func apply(mod: String) -> String:
	match mod:
		"gun":
			if level < MAX_LEVEL:
				level += 1
				last_upgrade = "ОРУДИЕ УР.%d" % level
			else:
				last_upgrade = "МАКС. ОРУДИЕ"
		"side":
			if side_level < SIDE_LEVELS.size():
				side_level += 1
				last_upgrade = "БОКОВЫЕ УР.%d" % side_level
			else:
				last_upgrade = "БОКОВЫЕ МАКС."
		"missile":
			if missile_level < MISSILE_LEVELS.size():
				missile_level += 1
				last_upgrade = "РАКЕТЫ УР.%d" % missile_level
			else:
				last_upgrade = "РАКЕТЫ МАКС."
		"repair":
			last_upgrade = "РЕМОНТ КОРПУСА"
		"score":
			last_upgrade = "БОНУС"
	last_upgrade_t = 2.4
	return last_upgrade


## Score milestones grant a free upgrade. Returns true if something was granted.
func check_score(score: int) -> bool:
	if score < next_score_step:
		return false
	next_score_step += maxi(1, step)
	# Prefer the main cannon until maxed, then side pods, then missiles.
	if level < MAX_LEVEL:
		apply("gun")
	elif side_level < SIDE_LEVELS.size():
		apply("side")
	elif missile_level < MISSILE_LEVELS.size():
		apply("missile")
	else:
		apply("score")
	return true


## Picks a pickup type weighted by what still has room to grow.
static func pick_drop(rng: RandomNumberGenerator, gun_lv: int, side_lv: int, missile_lv: int) -> String:
	var table := [
		["gun", 34.0],
		["side", 0.0 if side_lv >= SIDE_LEVELS.size() else 22.0],
		["missile", 0.0 if missile_lv >= MISSILE_LEVELS.size() else 16.0],
		["repair", 10.0 if gun_lv >= MAX_LEVEL else 18.0],
		["score", 10.0],
	]
	var total := 0.0
	for row in table:
		total += float(row[1])
	if total <= 0.0:
		return "score"
	var roll := rng.randf() * total
	for row in table:
		roll -= float(row[1])
		if roll <= 0.0:
			return row[0]
	return "score"
