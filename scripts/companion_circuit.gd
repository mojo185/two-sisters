class_name CompanionCircuit
extends Companion
## At the circuit. She takes the other battery as soon as the player holds one,
## and keeps holding it until she is called. Which object conducts is for the
## player to find out: she only fetches what is pointed at.

enum Task { FOLLOW, HOLD, FETCH, CLEAR }

var stage: StageCircuit
var task := Task.FOLLOW

var _phase := StageCircuit.Phase.LEARN
var _pad := 0
var _item := -1
var _task_clock := 0.0
var _apart := 0.0
var _was_holding := false
var _marker: MeshInstance3D
var _marker_left := 0.0


func setup(for_stage: Stage) -> void:
	stage = for_stage
	_phase = stage.phase
	_marker = Kit.add(stage, Kit.ring(0.8, 0.95), Color("fff2b0"), Vector3.ZERO, 1.0)
	_marker.visible = false


func step(dt: float) -> void:
	_marker_left -= dt
	_marker.visible = _marker_left > 0.0
	if stage.phase != _phase:
		_phase = stage.phase
		_start(Task.FOLLOW)
	# The player reaching for a battery is the idea; she takes the other one.
	if other.holding and not _was_holding and (_phase == StageCircuit.Phase.LEARN or _phase == StageCircuit.Phase.BUILD):
		_pad = 1 - stage.holders[other.index]
		_start(Task.HOLD)
	_was_holding = other.holding
	super(dt)


func called() -> void:
	super()
	_start(Task.FOLLOW)


func pointed() -> void:
	var targets := []
	if _phase != StageCircuit.Phase.FOLLOW and _phase != StageCircuit.Phase.DONE:
		for i in 2:
			targets.append(["pad", i, stage.pads[i]])
	if _phase == StageCircuit.Phase.BUILD:
		if stage.placed >= 0:
			targets.append(["slot", 0, stage.slot_spot()])
		for i in stage.items.size():
			if i != stage.placed and stage.items[i].node != other.carrying:
				targets.append(["item", i, stage.items[i].node.position])
	var best := []
	var best_score := INF
	for t in targets:
		var gap: Vector3 = t[2] - other.position
		gap.y = 0
		var angle := other.facing.angle_to(gap) if gap.length() > 0.5 else 0.0
		var score := gap.length() * (1.0 + angle * 2.0)
		if angle < 0.8 and gap.length() < POINT_REACH and score < best_score:
			best = t
			best_score = score
	if best.is_empty():
		return
	_marker.position = Vector3(best[2].x, best[2].y + 0.1, best[2].z)
	_marker_left = 1.5
	match best[0]:
		"pad":
			_pad = best[1]
			_start(Task.HOLD)
		"slot":
			_start(Task.CLEAR)
		"item":
			_item = best[1]
			_start(Task.FETCH)


func _start(new_task: Task) -> void:
	task = new_task
	_task_clock = 0.0
	coming = coming and new_task == Task.FOLLOW


func think(dt: float) -> void:
	_task_clock += dt
	if _phase == StageCircuit.Phase.FOLLOW:
		_cross_cookies()
		return
	if _phase == StageCircuit.Phase.DASH and _dash(dt):
		return
	if _wants_tape():
		if steer(me, stage.slot_spot() + Vector3(0, 0, 1.0)):
			press_act()
		return
	match task:
		Task.HOLD: _hold()
		Task.FETCH: _fetch()
		Task.CLEAR: _clear()
		Task.FOLLOW: _follow(dt)


func _wants_tape() -> bool:
	return me.index == Cast.OLDEST and _phase == StageCircuit.Phase.BUILD and stage.placed >= 0 \
		and not stage.taped and not me.carrying and task != Task.CLEAR


func _hold() -> void:
	if me.carrying:
		_put_away()
		return
	if stage.holders[other.index] == _pad:
		_pad = 1 - _pad
	if me.holding or steer(me, stage.pads[_pad]):
		me.input.act_held = true


func _fetch() -> void:
	var node: Node3D = stage.items[_item].node
	if _task_clock > 12.0 or _item == stage.placed or node == other.carrying:
		_start(Task.FOLLOW)
	elif me.carrying == node:
		if steer(me, stage.slot_spot() + Vector3(0, 0, 1.0)):
			press_act()
	elif me.carrying:
		_put_away()
	elif steer(me, node.position + Vector3(0, 0, 0.6)):
		press_act()


## Take whatever bridges the gap out again and put it back where it was.
func _clear() -> void:
	if me.carrying:
		_put_away()
	elif stage.placed < 0 or _task_clock > 12.0:
		_start(Task.FOLLOW)
	elif steer(me, stage.slot_spot() + Vector3(0, 0, 1.0)):
		press_act()


func _put_away() -> void:
	var i := stage.items.find_custom(func(item: Dictionary) -> bool: return item.node == me.carrying)
	if steer(me, stage.items[i].home + Vector3(0, 0, 0.3)):
		press_act()


func _follow(dt: float) -> void:
	if me.carrying:
		_put_away()
		return
	if not _together():
		_apart += dt
		if _apart > (0.5 if coming else 4.0):
			_leap_to(other.position)
		return
	_apart = 0.0
	var gap := other.position - me.position
	gap.y = 0
	if gap.length() > (1.8 if coming else 3.5):
		steer(me, other.position)
	elif coming:
		answer()


func _together() -> bool:
	return me.ground == other.ground or not other.grounded or other.ground == null


func _leap_to(place: Vector3) -> void:
	_apart = 0.0
	var side := 0.9 if me.position.x > place.x else -0.9
	var target := Vector3(place.x + side, stage.ground_height(place.x, place.z), place.z)
	if stage.surface_at(target.x, target.z) == null:
		target.x = place.x
	me.fly_to(func() -> Vector3: return target, 4.0, 1.2)
	game.sfx.play("jump")


func _cross_cookies() -> void:
	if _task_clock < 1.5:
		return
	var x := 2.6 if other.position.x < 0.0 else -2.6
	if me.position.z < -1.0:
		x = 2.6 if me.position.x > 0.0 else -2.6 # Already on her way: no turning back.
	if me.position.z < -4.0:
		steer(me, Vector3(x, 0, -10.0))
	elif absf(me.position.x - x) > 0.4:
		steer(me, Vector3(x, 0, 0.5))
	else:
		steer(me, Vector3(x, 0, -5.5))


## Run when the player runs. If she is left behind she still gets there:
## her mistakes never cost the player anything.
func _dash(dt: float) -> bool:
	var there := other.grounded and other.ground != null and other.ground.top == StageCircuit.TABLE_TOP
	var running := stage.lava.frozen and not other.holding and other.position.z < -17.0
	if me.ground and me.ground.top == StageCircuit.TABLE_TOP:
		steer(me, Vector3(2.5, 0, -43.8))
		return true
	if there:
		_apart += dt
		if _apart > 1.2 and not (stage.lava.frozen and me.position.z < -18.0):
			game.say([[Cast.NAMES[me.index], "Wacht op mij!"]], true)
			_leap_to(Vector3(1.6, 0, -43.5))
			return true
	if stage.lava.frozen and (running or there or me.position.z < -18.0) and task != Task.HOLD:
		steer(me, Vector3(1.8 if other.position.x < 1.0 else -1.8, 0, -44.0))
		return true
	return false
