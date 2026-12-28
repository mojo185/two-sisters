class_name CompanionCushions
extends Companion
## On the cushions. The youngest runs ahead onto whatever is thrown for her.
## The oldest follows, and throws when the player points.

var stage: StageCushions

var _aim := Vector3.ZERO
var _to_pouf := false
var _waiting := false ## Called back: stay until something new happens.
var _known := 0 ## Which slots held a cushion, as bits.
var _order := 0 ## Throw forward (1), back (-1) or nothing (0).
var _order_clock := 0.0
var _pull_clock := 0.0


func setup(for_stage: Stage) -> void:
	stage = for_stage


func pointed() -> void:
	_waiting = false
	if me.ground == stage.pouf:
		return
	if me.index == Cast.OLDEST:
		_order = -1 if other.facing.z > 0.3 or stage.slot_of(other) < stage.slot_of(me) else 1
		_order_clock = 0.0
	elif me.ground is Cushion and _cushion(stage.slot_of(me) + 1) == null:
		press_act()


func called() -> void:
	super()
	_order = 0


func think(dt: float) -> void:
	if me.velocity.y > 11.0:
		_to_pouf = true
	if me.ground == stage.pouf:
		_on_pouf(dt)
		return
	if not me.grounded:
		steer(me, stage.pouf.spot() + Vector3(0, 0, 1.5) if _to_pouf else _aim)
		return
	_to_pouf = false
	_notice_new_cushions()
	if coming and _come():
		return
	if me.index == Cast.YOUNGEST:
		_think_youngest()
	else:
		_think_oldest(dt)


func _on_pouf(dt: float) -> void:
	coming = false
	steer(me, stage.pouf.spot() + Vector3(1.6, 0, 1.6))
	_pull_clock = _pull_clock + dt if stage.prompt(me) != "" else 0.0
	if _pull_clock > 1.0:
		press_act()


func _think_youngest() -> void:
	var slot := stage.slot_of(me)
	var last := Tuning.CUSHION_SLOTS
	if slot == last and me.ground is Cushion:
		# Her sister joining her on the last cushion is the idea she was waiting for.
		if other.ground == me.ground and me.ground.trampoline <= 0.0:
			press_act()
	elif slot == last - 1 and other.ground is Cushion and stage.slot_of(other) == last:
		_hop(last, true)
		return
	elif not _waiting and _hop(slot + 1):
		return
	_rest()


func _think_oldest(dt: float) -> void:
	var slot := stage.slot_of(me)
	var hers := stage.slot_of(other)
	if other.ground is Cushion and hers == Tuning.CUSHION_SLOTS and other.ground.trampoline > 0.8:
		if other.ground == me.ground:
			me.input.jump = true
			_aim = me.ground.spot()
			return
		if slot == hers - 1:
			_hop(hers, true)
			return
	if me.carrying:
		_throw()
		return
	# Never leave the sofa while there are cushions on it: nobody else can throw them.
	var leaving := me.ground == stage.sofa and _any_stored()
	if not _waiting and not leaving and hers > slot + 1 and _hop(slot + 1):
		return
	if _order != 0:
		_order_clock += dt
		if _fetch(hers):
			return
		if _order_clock > 1.5:
			_order = 0
			game.say([[Cast.NAMES[0], "Daar kan ik niet bij."]])
	_rest()


## Pick up a cushion nobody needs. True while busy walking to it.
func _fetch(hers: int) -> bool:
	if me.ground == stage.sofa and _any_stored():
		if steer(me, Vector3(-1.2, 0, 0.8)):
			press_act()
		return true
	var c := stage.grab_target(me)
	if c and (_order < 0 or c.slot < hers):
		press_act()
	elif _any_stored() and _step_back():
		_order_clock = 0.0
		return true
	return c != null and _order_clock < 1.0


func _any_stored() -> bool:
	return stage.cushions.any(func(c: Cushion) -> bool: return c.state == Cushion.State.STORED)


## One hop towards the sofa, if there is something to land on.
func _step_back() -> bool:
	var slot := stage.slot_of(me)
	if slot > 1:
		return _hop(slot - 1)
	_aim = Vector3(1.4 if me.index == Cast.YOUNGEST else -1.4, 0, 0.2)
	steer(me, _aim)
	return true


func _throw() -> void:
	var direction := _order if _order != 0 else 1
	if signf(-me.facing.z) != direction or absf(me.facing.z) < 0.9:
		me.input.move = Vector2(0, -0.2 * direction)
	elif press_act():
		_order = 0


## Follow a call one hop at a time, or in one great leap if there is no way.
func _come() -> bool:
	var slot := stage.slot_of(me)
	var hers := stage.slot_of(other)
	if other.ground == null or other.ground == stage.pouf:
		coming = false
		return false
	if absi(slot - hers) <= 1:
		_waiting = true
		answer()
		return false
	var next := slot + signi(hers - slot)
	if not (_step_back() if next < slot else _hop(next)):
		var target := other.ground
		me.fly_to(func() -> Vector3: return target.spot(), 4.0, 1.1)
		game.sfx.play("jump")
	return true


func _hop(slot: int, share := false) -> bool:
	var c := _cushion(slot)
	if c == null or c.soak > 0.5 or (other.ground == c and not share):
		return false
	_aim = c.spot()
	steer(me, _aim)
	return true


## Stand still, but bounce on the spot rather than sink.
func _rest() -> void:
	if not me.ground is Cushion:
		_aim = me.position
		return
	_aim = me.ground.spot()
	steer(me, _aim)
	if me.ground.soak > 0.45 and me.ground.trampoline <= 0.0:
		me.input.jump = true


func _cushion(slot: int) -> Cushion:
	for c in stage.cushions:
		if c.slot == slot and c.enabled:
			return c
	return null


func _notice_new_cushions() -> void:
	var now := 0
	for c in stage.cushions:
		if c.enabled:
			now |= 1 << c.slot
	if now & ~_known:
		_waiting = false
	_known = now
