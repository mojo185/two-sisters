class_name StageCushions
extends Stage
## Scene 2: six jumps to the pouf, three cushions, one trampoline.

const POUF_TOP := 4.0
const REACH := 4.2

var cushions: Array[Cushion] = []
var sofa: Surface
var pouf: Surface

var _marker: MeshInstance3D
var _last_burn := [-100.0, -100.0]
var _thrown := 0
var _done := 0.0
var _stranded := 0.0
var _scarf: MeshInstance3D


func slot_position(slot: int) -> Vector3:
	return Vector3(0, Cushion.AFLOAT, -(0.6 + Tuning.CUSHION_SPACING * slot))


## 0 on the sofa, 1..5 on a cushion, 6 on the pouf.
func slot_of(s: Sister) -> int:
	return clampi(roundi((-s.position.z - 0.6) / Tuning.CUSHION_SPACING), 0, Tuning.CUSHION_SLOTS + 1)


func build() -> void:
	goal = "Breng elkaar naar de poef"
	lava.setup(false, -14.0, Vector2(90, 70))
	add_backdrop(-26.0)
	var velvet := Color("a8485c")
	sofa = add_block(Vector3(0, 1.4, 1.8), Vector3(15, 3.0, 5.6), velvet)
	Kit.add(self, Kit.soft_box(Vector3(19, 9, 3), 0.2), velvet.darkened(0.12), Vector3(0, -1.7, 5.6))
	add_wall(Vector3(0, 7, 5.6), Vector2(9.5, 1.5))
	for side in [-1, 1]:
		Kit.add(self, Kit.soft_box(Vector3(2.6, 5, 7), 0.3), velvet.lightened(0.06), Vector3(side * 8.8, 1.2, 2.8))
	var end := slot_position(Tuning.CUSHION_SLOTS).z - Cushion.SIZE / 2 - 0.6 - 3.5
	pouf = add_block(Vector3(0, POUF_TOP, end), Vector3(7, 5, 7), Color("4c86b8"), true)
	Kit.add(self, Kit.ring(3.3, 3.62), Color("ffd257"), Vector3(0, POUF_TOP - 0.7, end))
	add_bobbel(Vector3(-4.6, 1.4, 1.6))
	var colors := [Color("ffd257"), Color("7fd1c7"), Color("ff9d76")]
	for i in Tuning.CUSHION_COUNT:
		var c := Cushion.create(colors[i % 3], Vector3(2.6 + i * 0.35, 2.05 + i * 0.7, 2.4))
		cushions.append(c)
		surfaces.append(c)
		add_child(c)
	_marker = Kit.add(self, Kit.ring(0.95, 1.15), Color("ffffff"), Vector3.ZERO, 0.8)
	_scarf = Kit.add(self, Kit.soft_box(Vector3(0.35, 0.08, 1.0), 0.3), Color("ff6f91"))
	_scarf.visible = false


func begin() -> void:
	sisters[0].enter(self, Vector3(-1.2, 1.4, 2.0))
	sisters[1].enter(self, Vector3(1.0, 1.4, 1.4))
	for s in sisters:
		s.landed.connect(_on_landed.bind(s))
	var o := Cast.NAMES[0]
	var y := Cast.NAMES[1]
	game.say([[o, "%s, dat kussen ligt op de grond." % y], [y, "Welke grond?"],
		[o, "Ik heb bergschoenen aan."], [y, "Ik heb een litteken!"],
		[o, "Dat is chocolade."], [y, "Een litteken van chocolade."]])


func _exit_tree() -> void:
	for s in sisters:
		for link in s.landed.get_connections():
			s.landed.disconnect(link.callable)


func step(dt: float) -> void:
	for c in cushions:
		var weight := 0
		for s in sisters:
			if s.ground == c:
				weight += 1
		c.step(dt, weight)
	super(dt)
	for s in sisters:
		if s.input.act and not s.busy():
			_act(s)
	_show_marker()
	_bring_back(dt)
	if sisters[0].ground == pouf and sisters[1].ground == pouf:
		if _done == 0.0:
			game.sfx.play("win")
			game.say([[Cast.NAMES[1], "Nog eens!"], [Cast.NAMES[0], "Dit stond dus niet op de lijst."]])
		_done += dt
		if _done > 3.5:
			finished.emit()


## If both end up on the sofa with every cushion out of reach, a wave helps.
func _bring_back(dt: float) -> void:
	var out_of_reach := cushions.all(func(c: Cushion) -> bool: return c.state == Cushion.State.FLOATING and c.slot > 1)
	var both_back := sisters.all(func(s: Sister) -> bool: return s.ground == sofa)
	_stranded = _stranded + dt if out_of_reach and both_back else 0.0
	if _stranded > 2.5:
		_stranded = 0.0
		var nearest := cushions[0]
		for c in cushions:
			if c.slot < nearest.slot:
				nearest = c
		nearest.throw_to(1, slot_position(1))
		game.say([["Bobbel", "Kijk, een golf brengt er een terug. Alsof het zo gepland was."]])


func is_burning(s: Sister) -> bool:
	if s.ground is Cushion and s.ground.soak >= 1.0:
		return true
	return super(s)


func can_rescue_to(surface: Surface, _s: Sister) -> bool:
	return surface != pouf


func rescue_surface(s: Sister) -> Surface:
	# Falling twice in a row usually means being cut off, so land beside your sister.
	var again: bool = time - _last_burn[s.index] < 12.0
	_last_burn[s.index] = time
	var other := sisters[1 - s.index]
	if again and other.ground and other.ground != pouf and other.ground.enabled:
		return other.ground
	return super(s)


func on_burn(s: Sister) -> void:
	var o := Cast.NAMES[0]
	var y := Cast.NAMES[1]
	if s.index == Cast.YOUNGEST and s.burns == 1:
		game.say([[o, "Gaat het?"], [y, "Het prikt lekker."]])
	elif s.index == Cast.YOUNGEST and s.burns == 3:
		game.say([[y, "Ik test de lava."]])
	elif s.index == Cast.OLDEST and s.burns == 1:
		game.say([[y, "Je rookt een beetje."]])


func jump_speed(s: Sister) -> float:
	if s.ground is Cushion and s.ground.trampoline > 0.0:
		s.ground.bounce()
		return Tuning.TRAMPOLINE_JUMP
	return super(s)


func _on_landed(impact: float, s: Sister) -> void:
	if not s.ground is Cushion:
		return
	var c: Cushion = s.ground
	c.bounce()
	if c.trampoline <= 0.0 or impact < Tuning.LAUNCH_MIN_IMPACT:
		return
	var other := sisters[1 - s.index]
	if other.ground == c and not other.busy():
		other.launch(Tuning.LAUNCH_SPEED)
		game.sfx.play("launch")
		c.trampoline = maxf(c.trampoline, 2.0)


func grab_target(s: Sister) -> Cushion:
	if s.index != Cast.OLDEST or s.carrying or not s.grounded:
		return null
	var best: Cushion = null
	for c in cushions:
		if c.state == Cushion.State.STORED:
			if s.ground == sofa and s.position.distance_to(c.position) < REACH + 1.5:
				if best == null or c.position.y > best.position.y:
					best = c
	if best:
		return best
	var taken := sisters[1 - s.index].ground
	for c in cushions:
		if c.state != Cushion.State.FLOATING or c == s.ground or c == taken:
			continue
		if absi(c.slot - slot_of(s)) <= 1 and (best == null or c.slot < best.slot):
			best = c
	return best


## The first empty place in the direction she faces, or else behind her.
func throw_slot(s: Sister) -> int:
	var forward := 1 if s.facing.z < 0.3 else -1
	for direction: int in [forward, -forward]:
		for i in range(1, Tuning.THROW_SLOTS + 1):
			var slot := slot_of(s) + i * direction
			if slot >= 1 and slot <= Tuning.CUSHION_SLOTS and _is_free(slot, s.carrying):
				return slot
	return 0


func _is_free(slot: int, except: Node3D) -> bool:
	return not cushions.any(func(c: Cushion) -> bool: return c.slot == slot and c != except)


func prompt(s: Sister) -> String:
	if s.busy():
		return ""
	if s.ground == pouf:
		return "Sjaal" if _can_pull(s) else ""
	if s.index == Cast.OLDEST:
		if s.carrying:
			return "Gooi" if throw_slot(s) > 0 else ""
		return "Raap op" if grab_target(s) else ""
	return "Trampoline!" if s.ground is Cushion and s.ground.trampoline <= 0.0 else ""


func _act(s: Sister) -> void:
	if s.ground == pouf:
		if _can_pull(s):
			_pull(sisters[1 - s.index])
		return
	if s.index == Cast.OLDEST:
		if s.carrying:
			var slot := throw_slot(s)
			if slot > 0:
				var c: Cushion = s.carrying
				s.carrying = null
				c.throw_to(slot, slot_position(slot))
				game.sfx.play("throw")
				_thrown += 1
				if _thrown == 2:
					game.say([[Cast.NAMES[0], "Dit staat dus niet op de lijst."]])
		else:
			var c := grab_target(s)
			if c:
				c.state = Cushion.State.CARRIED
				c.enabled = false
				c.slot = 0
				c.trampoline = 0.0
				s.carrying = c
				game.sfx.play("pick")
	elif s.ground is Cushion and s.ground.trampoline <= 0.0:
		s.ground.trampoline = Tuning.TRAMPOLINE_TIME
		s.ground.soak = 0.0
		s.ground.bounce()
		game.sfx.play("launch")
		say_once("trampoline", [[Cast.NAMES[1], "En nu is het een trampoline."]])


func _can_pull(s: Sister) -> bool:
	var other := sisters[1 - s.index]
	return other.ground is Cushion and not other.busy() and slot_of(other) >= Tuning.CUSHION_SLOTS - 1


func _pull(other: Sister) -> void:
	if other.carrying:
		var c: Cushion = other.carrying
		other.carrying = null
		for slot in range(1, Tuning.CUSHION_SLOTS + 1):
			if _is_free(slot, c):
				c.throw_to(slot, slot_position(slot))
				break
	game.sfx.play("throw")
	var target := pouf.spot() + Vector3(0, 0, 2.4)
	other.fly_to(func() -> Vector3: return target, 1.6, 1.0)


func _show_marker() -> void:
	var s := sisters[Cast.OLDEST]
	var slot := throw_slot(s) if s.carrying and not s.busy() else 0
	_marker.visible = slot > 0
	if slot > 0:
		_marker.position = slot_position(slot) + Vector3.UP * (-0.25 + 0.1 * sin(time * 6.0))
	_scarf.visible = false
	for sister in sisters:
		var other := sisters[1 - sister.index]
		if sister.ground == pouf and other.ground != pouf and slot_of(other) >= Tuning.CUSHION_SLOTS - 1:
			var a := sister.position + Vector3.UP * 0.8
			var b := other.position + Vector3.UP * 1.4
			if a.distance_to(b) > 0.5:
				_scarf.visible = true
				_scarf.position = (a + b) / 2.0
				_scarf.scale = Vector3(1, 1, a.distance_to(b))
				_scarf.look_at(b, Vector3.UP)


func hint_key() -> String:
	if sisters.any(func(s: Sister) -> bool: return s.ground == pouf):
		return "sjaal"
	if sisters.all(func(s: Sister) -> bool: return slot_of(s) >= Tuning.CUSHION_SLOTS - 1):
		return "trampoline"
	return "kussens %d" % (maxi(slot_of(sisters[0]), slot_of(sisters[1])) / 2)


func hints() -> Array:
	match _hint_key:
		"sjaal":
			return ["Mooie sjaal heb je daar.", "Een sjaal is eigenlijk een touw met franjes."]
		"trampoline":
			return ["Die poef is hoog. Ik ken een weg. Naar links. Of omhoog.",
				"Als iemand hard op een trampoline valt, vliegt de ander."]
	return ["Een kussen achter je is ook een kussen voor je.",
		"%s kan een leeg kussen oprapen en over %s heen gooien." % [Cast.NAMES[0], Cast.NAMES[1]]]


func do_hint() -> void:
	if game.hub.solo and _hint_key != "sjaal":
		var her := Cast.NAMES[1 - game.hub.active]
		game.say([["Bobbel", ("%s doet haar deel als je een keer klopt in de goede richting." if _hint_key != "trampoline"
			else "Spring naar het laatste kussen bij %s, of klop een keer naar haar.") % her]])
		return
	match _hint_key:
		"sjaal":
			game.say([["Bobbel", "Sta op de poef en gebruik de actieknop."]])
		"trampoline":
			game.say([["Bobbel", "%s maakt de trampoline op het laatste kussen. %s springt erop." % [Cast.NAMES[1], Cast.NAMES[0]]]])
		_:
			game.say([["Bobbel", "%s, loop voorop. %s, raap het achterste kussen op en gooi." % [Cast.NAMES[1], Cast.NAMES[0]]]])
