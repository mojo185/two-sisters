class_name Companion
extends RefCounted
## The computer sister. She plays through the same PlayerInput as a person and
## only does her own part: the ideas have to come from the player.
##
## The player talks to her by knocking: once points at something ahead, twice
## calls her back. She answers a call with one knock: I'm here.

const DOUBLE_KNOCK := 0.35
const POINT_REACH := 11.0
const BORED_AFTER := 25.0

var game: Game
var me: Sister
var other: Sister
var coming := false

var _knock_clock := -1.0
var _answer_in := -1.0
var _act_pause := 0.0
var _bored := 0.0


static func create(owner_game: Game, stage: Stage, who: int) -> Companion:
	var c: Companion = CompanionCushions.new() if stage is StageCushions else CompanionCircuit.new()
	c.game = owner_game
	c.me = owner_game.sisters[who]
	c.other = owner_game.sisters[1 - who]
	c.setup(stage)
	return c


func setup(_stage: Stage) -> void:
	pass


## Fill in her input for this tick.
func step(dt: float) -> void:
	me.input.clear()
	_act_pause -= dt
	_listen(dt)
	_get_bored(dt)
	if _answer_in > 0.0:
		_answer_in -= dt
		if _answer_in <= 0.0:
			me.input.knock = true
	if not me.busy():
		think(dt)


func think(_dt: float) -> void:
	pass


func pointed() -> void:
	pass


func called() -> void:
	coming = true


## Steer towards a point, jumping when the ground ahead ends or rises.
## True once she is there.
static func steer(s: Sister, target: Vector3) -> bool:
	var gap := target - s.position
	gap.y = 0
	if gap.length() < 0.25:
		return true
	var dir := gap.normalized()
	s.input.move = Vector2(dir.x, dir.z) * clampf(gap.length() * 2.0, 0.3, 1.0)
	if s.grounded and gap.length() > 0.8:
		var ahead := s.position + dir * 0.55
		var next := s.stage.surface_at(ahead.x, ahead.z)
		var height := s.stage.ground_height(ahead.x, ahead.z)
		if (next != s.ground and not s.stage.lava.frozen) or height > s.position.y + 0.45:
			s.input.jump = true
	return false


func press_act() -> bool:
	if _act_pause > 0.0:
		return false
	_act_pause = 0.4
	me.input.act = true
	return true


func answer() -> void:
	coming = false
	_answer_in = 0.25


func _listen(dt: float) -> void:
	if _knock_clock >= 0.0:
		_knock_clock += dt
	if other.input.knock:
		if _knock_clock >= 0.0:
			_knock_clock = -1.0
			called()
			return
		_knock_clock = 0.0
	elif _knock_clock > DOUBLE_KNOCK:
		_knock_clock = -1.0
		coming = false
		pointed()


func _get_bored(dt: float) -> void:
	_bored = 0.0 if other.input.move != Vector2.ZERO or other.busy() or other.holding else _bored + dt
	if _bored > BORED_AFTER:
		_bored = -40.0
		if me.index == Cast.YOUNGEST:
			game.say([[Cast.NAMES[1], "Ben jij een standbeeld? Ik kan ook een standbeeld."]])
		else:
			game.say([[Cast.NAMES[0], "Achtentwintig, negenentwintig... O, ik tel maar wat."]])
