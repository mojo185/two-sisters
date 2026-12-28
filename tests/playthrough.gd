extends SceneTree
## Plays the whole prototype without a screen: two bots use the same inputs
## as real players. Run with:
##   godot --headless --path . -s tests/playthrough.gd

const DT := 1.0 / 60.0

var game: Node
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.auto_step = false
	_test_lava_rescue()
	_test_rest_on_cushion_sinks()
	_test_cushions()
	_test_circuit()
	for who in 2:
		_test_cushions(who)
		_test_circuit_with_computer(who)
	_test_call()
	_test_stranded()
	_test_forgotten_cushion()
	_test_takeover()
	print("FAILED: %d" % failures if failures else "All playthrough checks passed")
	quit(1 if failures else 0)


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1


func tick() -> void:
	game.step(DT)
	for i in game.hub.inputs:
		i.clear()


func begin(stage: int, alone_as := -1) -> Stage:
	game.start(stage, alone_as)
	return game.stage


func go(s: Sister, target: Vector3) -> bool:
	return Companion.steer(s, target)


func _test_lava_rescue() -> void:
	var stage := begin(0)
	var s: Sister = game.sisters[1]
	for i in 600:
		if s.burns == 0:
			s.input.move = Vector2(0, -1)
		tick()
	check(s.burns == 1 and s.grounded and s.ground == stage.sofa, "falling in the lava puts you back on the sofa")


func _test_rest_on_cushion_sinks() -> void:
	var stage := begin(0)
	var c: Cushion = stage.cushions[0]
	c.throw_to(1, stage.slot_position(1))
	var s: Sister = game.sisters[1]
	var stood := 0.0
	for i in 900:
		if s.burns > 0:
			break
		if c.enabled:
			go(s, c.spot())
		if s.ground == c:
			stood += DT
		tick()
	check(absf(stood - Tuning.SINK_TIME_ONE) < 0.2, "a cushion holds one sister for %.1f s" % stood)


## With `alone_as` a bot plays that sister and the computer the other.
func _test_cushions(alone_as := -1) -> void:
	var stage: StageCushions = begin(0, alone_as)
	_aims.clear()
	var older: Sister = game.sisters[0]
	var younger: Sister = game.sisters[1]
	var ticks := 0
	var stored := func(c: Cushion) -> bool: return c.state == Cushion.State.STORED
	while game.stage == stage and ticks < 60 * 180:
		ticks += 1
		# Oldest: throw everything from the sofa, then keep bringing the last cushion forward.
		if alone_as == 1:
			pass
		elif not older.busy() and older.grounded:
			var slot := stage.slot_of(older)
			if older.carrying:
				if older.facing.z > -0.9:
					older.input.move = Vector2(0, -0.3)
				elif stage.throw_slot(older) > 0:
					older.input.act = true
			elif stage.cushions.any(stored):
				if go(older, Vector3(1.0, 0, 1.2)):
					older.input.act = true
			else:
				var grab := stage.grab_target(older)
				if grab and grab.slot < slot and stage.cushions.all(func(c: Cushion) -> bool: return c.slot <= 4):
					older.input.act = true
				elif slot >= 4 and stage.slot_of(younger) == 5:
					if younger.ground is Cushion and younger.ground.trampoline > 1.0:
						_aims[older] = 5
						if go(older, stage.slot_position(5)):
							older.input.jump = true
					elif alone_as == 0 and ticks % 90 == 0:
						older.input.knock = true
				elif slot < 4 and stage.slot_of(younger) >= mini(slot + 2, 5):
					_hop(stage, older, slot + 1)
		elif not older.busy():
			_hop(stage, older, _aim_slot(older))
		# Youngest: stay in front.
		if alone_as != 0 and not younger.busy():
			if younger.position.z < stage.slot_position(5).z - 0.3 or younger.velocity.y > 11.0 or younger.ground == stage.pouf:
				if go(younger, stage.pouf.spot()) and stage.prompt(younger) == "Sjaal":
					younger.input.act = true
			elif younger.grounded:
				var slot := stage.slot_of(younger)
				if slot == 5 and stage.slot_of(older) >= 4 and stage.prompt(younger) != "":
					younger.input.act = true
				elif slot < 5:
					_hop(stage, younger, slot + 1)
				if alone_as == 1:
					if slot < 5 and ticks % 90 == 0:
						younger.input.move = Vector2(0, -0.1)
						younger.input.knock = true
					elif younger.ground is Cushion and younger.ground.soak > 0.5 and younger.ground.trampoline <= 0.0:
						younger.input.jump = true
			elif younger.velocity.y < 0.0 or younger.position.y < 3.0:
				_hop(stage, younger, _aim_slot(younger))
		tick()
	check(game.stage is StageCircuit, "%s reach the pouf in %.0f s, burns %d/%d" % ["bots" if alone_as < 0 else Cast.NAMES[alone_as] + " and the computer", ticks * DT, older.burns, younger.burns])


var _aims := {}


func _hop(stage: StageCushions, s: Sister, slot: int) -> void:
	_aims[s] = slot
	for c in stage.cushions:
		if c.slot == slot and c.enabled and (not s.grounded or c.soak < 0.5):
			go(s, c.spot())


func _aim_slot(s: Sister) -> int:
	return _aims.get(s, 1)


func _hold_both(stage: StageCircuit) -> void:
	for i in 2:
		if go(game.sisters[i], stage.pads[i]):
			game.sisters[i].input.act_held = true


func _wait(_stage: Stage, condition: Callable, action: Callable, limit := 60.0) -> bool:
	for i in int(limit / DT):
		if condition.call():
			return true
		action.call()
		tick()
	return false


func _bring(stage: StageCircuit, s: Sister, id: String) -> void:
	var i := stage.items.find_custom(func(item: Dictionary) -> bool: return item.id == id)
	if s.carrying == stage.items[i].node:
		if go(s, stage._slot + Vector3(0, 0, 1.0)):
			s.input.act = true
	elif go(s, stage.items[i].node.position + Vector3(0, 0, 0.6)):
		s.input.act = true


func _test_circuit() -> void:
	var stage: StageCircuit = begin(1)
	var older: Sister = game.sisters[0]
	var younger: Sister = game.sisters[1]
	var nothing := func() -> void: pass
	var hold := _hold_both.bind(stage)

	check(_wait(stage, func() -> bool: return stage.lava.frozen, hold, 10), "holding both batteries freezes the lava")
	_wait(stage, func() -> bool: return stage.crumbs[0].walking and stage.crumbs[0].progress > 0.4, hold, 10)
	tick()
	_wait(stage, func() -> bool: return false, nothing, 2)
	check(stage._rearmost() == 0 and not stage.lava.frozen, "letting go sends the crumbs back")
	check(_wait(stage, func() -> bool: return stage.phase == StageCircuit.Phase.FOLLOW, hold, 20), "crumbs cross the first gap")

	var route := func() -> void:
		for s in [older, younger]:
			var x := -2.6 if s == older else 2.6
			if s.position.z > -4.0:
				go(s, Vector3(x, 0, -5.5) if absf(s.position.x - x) < 0.4 else Vector3(x, 0, 0.5))
			else:
				go(s, Vector3(x, 0, -10.5))
	check(_wait(stage, func() -> bool: return stage.phase == StageCircuit.Phase.BUILD, route, 30), "sisters hop over the cookies")
	_wait(stage, func() -> bool: return false, nothing, 2)

	_wait(stage, func() -> bool: return stage.placed >= 0, _bring.bind(stage, younger, "pollepel"), 20)
	check(stage.placed >= 0, "the youngest puts the wooden ladle in the gap")
	var tape := func() -> void:
		if go(older, stage._slot + Vector3(0, 0, 1.0)):
			older.input.act = true
	_wait(stage, func() -> bool: return stage.taped, tape, 20)
	_wait(stage, func() -> bool: return older.holding and younger.holding, hold, 20)
	tick()
	check(not stage.lava.frozen, "wood does not conduct")
	var remove := func() -> void:
		if go(younger, stage._slot + Vector3(0, 0, 1.0)):
			younger.input.act = true
	_wait(stage, func() -> bool: return stage.placed < 0, remove, 20)
	_wait(stage, func() -> bool: return younger.carrying == null, func() -> void:
		if go(younger, Vector3(5.5, 0, -16.5)): younger.input.act = true, 20)
	_wait(stage, func() -> bool: return stage.placed >= 0, _bring.bind(stage, younger, "lepel"), 20)
	_wait(stage, func() -> bool: return older.holding and younger.holding, hold, 20)
	check(not stage.lava.frozen, "an untaped spoon slides away")
	_wait(stage, func() -> bool: return stage.taped, tape, 20)

	var to_pads := func() -> void:
		for i in 2:
			go(game.sisters[i], stage.pads[i])
	var freeze_when := func(ready: Callable) -> void:
		if stage.lava.frozen or ready.call():
			_hold_both(stage)
		else:
			to_pads.call()
	_wait(stage, func() -> bool: return stage.lava.frozen, freeze_when.bind(func() -> bool: return stage.lava.tide > 0.9), 40)
	_wait(stage, func() -> bool: return false, hold, 3)
	check(stage._rearmost() == 1, "at high tide the first waves are too steep")
	tick()
	_wait(stage, func() -> bool: return stage._rearmost() == 2, freeze_when.bind(func() -> bool: return stage.lava.tide < 0.15), 40)
	check(stage._rearmost() == 2, "at low tide the crumbs reach the stone")
	tick()
	_wait(stage, func() -> bool: return stage._rearmost() == 3, freeze_when.bind(func() -> bool: return stage.lava.tide > 0.88), 40)
	check(stage.phase == StageCircuit.Phase.DASH, "at high tide the crumbs reach the table")
	tick()
	_wait(stage, func() -> bool: return stage.lava.tide > 0.95 and stage.tape_left <= 0.0, to_pads, 40)
	_wait(stage, func() -> bool: return stage.tape_left > 0.0, hold, 10)
	var clock := [0.0]
	var dash := func() -> void:
		clock[0] += DT
		for s in [older, younger]:
			go(s, Vector3(-2 if s == older else 2, 0, -44))
	check(_wait(stage, func() -> bool: return stage.phase == StageCircuit.Phase.DONE, dash, Tuning.TAPE_TIME),
		"sisters make the dash in %.1f of %.0f s" % [clock[0], Tuning.TAPE_TIME])
	_wait(stage, func() -> bool: return not game.running, nothing, 15)
	check(not game.running, "the end screen appears")


func _knock_at(s: Sister, target: Vector3) -> void:
	var gap := target - s.position
	s.input.move = Vector2(gap.x, gap.z).normalized() * 0.2
	tick()
	s.input.knock = true
	tick()
	for i in 30:
		tick()


func _test_circuit_with_computer(who: int) -> void:
	var stage: StageCircuit = begin(1, who)
	var me: Sister = game.sisters[who]
	var she: Sister = game.sisters[1 - who]
	var label := "computer as %s: " % Cast.NAMES[1 - who]
	var nothing := func() -> void: pass
	_wait(stage, func() -> bool: return false, nothing, 3)
	check(not she.holding, label + "waits for the idea")
	var hold := func() -> void:
		if go(me, stage.pads[who]):
			me.input.act_held = true
	check(_wait(stage, func() -> bool: return stage.phase == StageCircuit.Phase.FOLLOW, hold, 20), label + "takes the other battery")
	var route := func() -> void:
		var x := -2.6 if who == 0 else 2.6
		if me.position.z < -4.0:
			go(me, Vector3(x, 0, -10.5))
		elif absf(me.position.x - x) > 0.4:
			go(me, Vector3(x, 0, 0.5))
		else:
			go(me, Vector3(x, 0, -5.5))
	check(_wait(stage, func() -> bool: return stage.phase == StageCircuit.Phase.BUILD, route, 30), label + "crosses the cookies")
	_wait(stage, func() -> bool: return false, nothing, 3)
	check(stage.placed < 0, label + "does not choose an object herself")
	var beside := func() -> void: go(me, Vector3(-3.6, 0, -15.4))
	_wait(stage, func() -> bool: return false, beside, 3)
	_knock_at(me, stage.items[0].node.position)
	check(_wait(stage, func() -> bool: return stage.placed == 0, nothing, 12), label + "fetches the spoon when you point at it")
	if who == Cast.OLDEST:
		_wait(stage, func() -> bool: return stage.taped, func() -> void:
			if go(me, stage.slot_spot() + Vector3(0, 0, 1.0)): me.input.act = true, 20)
	else:
		_wait(stage, func() -> bool: return stage.taped, nothing, 12)
	check(stage.taped, label + "spoon is taped")
	_wait(stage, func() -> bool: return stage.lava.frozen, hold, 10)
	check(she.holding, label + "holds her battery")
	_wait(stage, func() -> bool: return false, nothing, 2)
	check(she.holding and not stage.lava.frozen, label + "keeps holding when you let go")
	me.input.knock = true
	tick()
	_wait(stage, func() -> bool: return false, nothing, 0.15)
	me.input.knock = true
	tick()
	_wait(stage, func() -> bool: return false, nothing, 1)
	check(not she.holding, label + "lets go after two knocks")
	# She takes hold again, and then the player alone decides the moment.
	_wait(stage, func() -> bool: return she.holding, hold, 10)
	tick()
	var ready_pad := func(ready: Callable) -> void:
		if go(me, stage.pads[who]) and (stage.lava.frozen or ready.call()):
			me.input.act_held = true
	_wait(stage, func() -> bool: return stage._rearmost() == 2, ready_pad.bind(func() -> bool: return stage.lava.tide < 0.15), 60)
	tick()
	_wait(stage, func() -> bool: return stage._rearmost() == 3, ready_pad.bind(func() -> bool: return stage.lava.tide > 0.88), 60)
	check(stage.phase == StageCircuit.Phase.DASH, label + "all crumbs cross")
	_wait(stage, func() -> bool: return stage.lava.tide > 0.95 and stage.tape_left <= 0.0, func() -> void: go(me, stage.pads[who]), 40)
	_wait(stage, func() -> bool: return stage.tape_left > 0.0, hold, 10)
	var dash := func() -> void: go(me, Vector3(-2, 0, -44))
	check(_wait(stage, func() -> bool: return stage.phase == StageCircuit.Phase.DONE, dash, 12),
		label + "runs along to the table, burns %d" % she.burns)


func _test_call() -> void:
	var stage: StageCushions = begin(0, 0)
	for i in 3:
		stage.cushions[i].throw_to(i + 3, stage.slot_position(i + 3))
	var she: Sister = game.sisters[1]
	_wait(null, func() -> bool: return false, func() -> void: pass, 1)
	she.position = stage.slot_position(5)
	_wait(null, func() -> bool: return false, func() -> void: pass, 1)
	for i in 2:
		game.sisters[0].input.knock = true
		tick()
		_wait(null, func() -> bool: return false, func() -> void: pass, 0.15)
	check(_wait(null, func() -> bool: return she.ground == stage.sofa, func() -> void: pass, 12), "two knocks bring her back, even without a way")


func _test_stranded() -> void:
	var stage: StageCushions = begin(0)
	for i in 3:
		stage.cushions[i].throw_to(i + 3, stage.slot_position(i + 3))
	_wait(null, func() -> bool: return false, func() -> void: pass, 5)
	check(stage.cushions[0].slot == 1, "a wave brings a cushion back when both are stranded")


func _test_forgotten_cushion() -> void:
	var stage: StageCushions = begin(0, 1)
	var older: Sister = game.sisters[0]
	var younger: Sister = game.sisters[1]
	var nothing := func() -> void: pass
	stage.cushions[2].throw_to(1, stage.slot_position(1))
	stage.cushions[1].throw_to(2, stage.slot_position(2))
	_wait(null, func() -> bool: return false, nothing, 1)
	older.position = stage.slot_position(1)
	younger.position = stage.slot_position(2)
	tick()
	younger.input.knock = true
	tick()
	var stay := func() -> void:
		if younger.ground is Cushion and younger.ground.soak > 0.5:
			younger.input.jump = true
	check(_wait(null, func() -> bool: return stage.cushions[0].slot == 3 and stage.cushions[0].enabled, stay, 15),
		"the computer goes back for a cushion left on the sofa")


func _test_takeover() -> void:
	begin(0, 0)
	game.set_alone(-1)
	check(game._companion == null and not game.hub.solo, "a second player can take over")
	game.set_alone(1)
	check(game._companion.me == game.sisters[0], "the computer can take over again")
