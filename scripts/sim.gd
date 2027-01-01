class_name Sim
extends RefCounted
## The whole game without graphics: board, scoring and the motion of knight and tiles.
## Constants come from the 2014 original. Advance it with tick() at a fixed 60 Hz.

signal jumped(from: int, to: int)
signal landed(tile: int)
signal scored(tile: int, points: int)
signal bombed(tile: int)
signal teleported(from: int, to: int)
signal leveled_up(level: int)
signal game_over

enum Kind { ONE, TWO, THREE, FOUR, FIVE, BOMB, TELEPORT }
enum Phase { IDLE, RISE, TRAVEL, DROP, OVER }

const SIZE := 8
const PITCH := 2.5
const DT := 1.0 / 60.0
const GRAVITY := 9.81
const KNIGHT_DRAG := 1.0
const REST := 1.7 ## knight centre above tile centre when standing
const TILE_GONE := -15.0
const TILE_REACHABLE := -12.0
const LOSE_Y := -10.0
const BOMB_SPEED := 4.0
const TELEPORT_MIN_Y := -2.0
const TELEPORT_DROP := 3.0
const LEVEL_STEP := 60
const HEAVIER_PER_LEVEL := 0.15 ## level 1 is the 2014 speed
const HEAVIEST := 2.5
const HINT_LEVELS := 3 ## legal moves glow up to this level
const WEIGHTS := [4, 4, 2, 2, 1, 2, 2] ## in Kind order
const MOVES: Array[Vector2i] = [
	Vector2i(1, 2), Vector2i(1, -2), Vector2i(-1, 2), Vector2i(-1, -2),
	Vector2i(2, 1), Vector2i(2, -1), Vector2i(-2, 1), Vector2i(-2, -1),
]

var rng := RandomNumberGenerator.new()
var kind := PackedInt32Array()
var tile_y := PackedFloat64Array()
var tile_v := PackedFloat64Array()
var loose := PackedByteArray()

var phase := Phase.IDLE
var at := 0 ## tile the knight stands on or is heading to
var pos := Vector3.ZERO
var vy := 0.0
var airborne := false

var score := 0
var level := 1
var level_points := 0
var pending_level := false


func _init(rng_seed: int = -1) -> void:
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	kind.resize(64)
	tile_y.resize(64)
	tile_v.resize(64)
	loose.resize(64)
	at = rng.randi_range(0, 63)
	rebuild()


static func row(t: int) -> int:
	return t >> 3


static func col(t: int) -> int:
	return t & 7


static func tile_xz(t: int) -> Vector2:
	return Vector2((col(t) - 3.5) * PITCH, (3.5 - row(t)) * PITCH)


static func knight_targets(t: int) -> Array[int]:
	var out: Array[int] = []
	for m in MOVES:
		var r := row(t) + m.x
		var c := col(t) + m.y
		if r >= 0 and r < SIZE and c >= 0 and c < SIZE:
			out.append(r * SIZE + c)
	return out


static func neighbours(t: int) -> Array[int]:
	var out: Array[int] = []
	for dr in range(-1, 2):
		for dc in range(-1, 2):
			var r := row(t) + dr
			var c := col(t) + dc
			if (dr != 0 or dc != 0) and r >= 0 and r < SIZE and c >= 0 and c < SIZE:
				out.append(r * SIZE + c)
	return out


func random_kind() -> int:
	var n := rng.randi_range(0, 16)
	for k in WEIGHTS.size():
		n -= WEIGHTS[k]
		if n < 0:
			return k
	return Kind.ONE


## New tiles for a new level. The knight's own tile is solid and never a teleport.
func rebuild() -> void:
	for t in 64:
		kind[t] = random_kind()
		tile_y[t] = 0.0
		tile_v[t] = 0.0
		loose[t] = 0
	while kind[at] == Kind.TELEPORT:
		kind[at] = random_kind()
	var xz := tile_xz(at)
	pos = Vector3(xz.x, REST, xz.y)
	vy = 0.0
	airborne = false


## How hard the knight presses on a tile. Grows with the level.
func weight() -> float:
	return minf(1.0 + HEAVIER_PER_LEVEL * (level - 1), HEAVIEST)


func hints() -> bool:
	return level <= HINT_LEVELS


func level_goal() -> int:
	return LEVEL_STEP * level


## Total score shown as the target for the next level.
func next_level_score() -> int:
	return score + level_goal() - level_points


func legal_targets() -> Array[int]:
	var out: Array[int] = []
	if phase == Phase.OVER:
		return out
	for t in knight_targets(at):
		if tile_y[t] > TILE_REACHABLE:
			out.append(t)
	return out


func jump(t: int) -> bool:
	if phase != Phase.IDLE or not legal_targets().has(t):
		return false
	var from := at
	at = t
	phase = Phase.RISE
	airborne = true
	loose[t] = 1
	jumped.emit(from, t)
	_touch(t)
	return true


func tick() -> void:
	_move_tiles()
	if phase == Phase.OVER:
		vy = (vy - GRAVITY * DT) * (1.0 - KNIGHT_DRAG * DT)
		pos.y += vy * DT
		return
	if phase != Phase.TRAVEL:
		var standing := phase == Phase.IDLE and not airborne
		vy -= GRAVITY * (weight() if standing else 1.0) * DT
	vy *= 1.0 - KNIGHT_DRAG * DT
	pos.y += vy * DT
	var goal := tile_xz(at)
	match phase:
		Phase.RISE:
			pos.y += (7.0 - pos.y) * 2.0 * DT + 12.0 * DT
			if pos.y > 5.0:
				phase = Phase.TRAVEL
				vy = maxf(vy, 0.0)
		Phase.TRAVEL:
			pos = pos.lerp(Vector3(goal.x, 7.0, goal.y), 4.0 * DT)
			if pos.y > 6.5:
				phase = Phase.DROP
		Phase.DROP:
			pos = pos.lerp(Vector3(goal.x, tile_y[at] + REST + 0.05, goal.y), 3.0 * DT)
		Phase.IDLE:
			pos.x = lerpf(pos.x, goal.x, 6.0 * DT)
			pos.z = lerpf(pos.z, goal.y, 6.0 * DT)
	if phase == Phase.DROP or phase == Phase.IDLE:
		_contact()
	if phase == Phase.DROP and pos.y < 1.0:
		phase = Phase.IDLE
	if phase == Phase.IDLE:
		if pending_level:
			pending_level = false
			rebuild()
			leveled_up.emit(level)
		elif kind[at] == Kind.TELEPORT:
			_teleport()
	if pos.y < LOSE_Y:
		phase = Phase.OVER
		game_over.emit()


func _move_tiles() -> void:
	for t in 64:
		if loose[t]:
			tile_y[t] += tile_v[t] * DT
			if tile_y[t] < TILE_GONE:
				tile_y[t] = TILE_GONE
				tile_v[t] = 0.0
				loose[t] = 0


func _contact() -> void:
	var top := tile_y[at] + REST
	if pos.y > top or tile_y[at] <= TILE_GONE:
		return
	pos.y = top
	if loose[at]:
		if vy < tile_v[at]:
			var shared := (vy + tile_v[at]) * 0.5
			vy = shared
			tile_v[at] = shared
	else:
		vy = 0.0
	if airborne:
		airborne = false
		landed.emit(at)


## Points and bombs count as soon as a tile is chosen, as in the original.
func _touch(t: int) -> void:
	if kind[t] <= Kind.FIVE:
		var points := (kind[t] + 1) * level
		score += points
		level_points += points
		scored.emit(t, points)
		while level_points >= level_goal():
			level_points -= level_goal()
			level += 1
			pending_level = true
	elif kind[t] == Kind.BOMB:
		for n in neighbours(t):
			if tile_y[n] > TILE_GONE:
				loose[n] = 1
				tile_v[n] -= BOMB_SPEED
		bombed.emit(t)


func _teleport() -> void:
	var options: Array[int] = []
	for t in 64:
		if t != at and tile_y[t] > TELEPORT_MIN_Y:
			options.append(t)
	if options.is_empty():
		return
	var from := at
	at = options[rng.randi_range(0, options.size() - 1)]
	var xz := tile_xz(at)
	pos = Vector3(xz.x, tile_y[at] + TELEPORT_DROP, xz.y)
	vy = 0.0
	airborne = true
	loose[at] = 1
	teleported.emit(from, at)
	_touch(at)
