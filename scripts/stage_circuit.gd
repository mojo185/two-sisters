class_name StageCircuit
extends Stage
## Scene 4: two batteries and Zap make a circuit that freezes the lava.
## First close together, then with a gap that needs something that conducts.

enum Phase { LEARN, FOLLOW, BUILD, DASH, DONE }

const TABLE_TOP := 4.0
const LAND := 0.8
const ITEMS := [
	{"id": "lepel", "name": "de lepel", "conducts": true},
	{"id": "pollepel", "name": "de houten pollepel", "conducts": false},
	{"id": "sleutel", "name": "de sleutel", "conducts": true},
	{"id": "zilverpapier", "name": "het zilverpapier", "conducts": true},
]
## Where the crumbs gather on each island.
const STOPS := [Vector3(0, LAND, 0.6), Vector3(0, LAND, -16.0), Vector3(0, LAND, -29.0), Vector3(0, TABLE_TOP, -44.5)]

var phase := Phase.LEARN
var crumbs: Array[Crumb] = []
var items: Array[Dictionary] = [] # ITEMS entries plus "node" and "home"
var placed := -1 ## Index in items of what bridges the gap.
var taped := false
var tape_left := 0.0
var pads: Array[Vector3] = []
var holders := [-1, -1] ## Which pad each sister holds.

var _zap := Node3D.new()
var _zap_flight := {}
var _slot := Vector3.ZERO
var _slot_look: MeshInstance3D
var _tape_look: MeshInstance3D
var _pad_nodes: Array[MeshInstance3D] = []
var _wires: Array[MeshInstance3D] = []
var _spark: OmniLight3D
var _was_held := false
var _end_clock := 0.0
var _bobbel: Node3D


func build() -> void:
	goal = "Help de Kruimelaars naar het tafeltje"
	lava.setup(true, -20.0, Vector2(90, 84))
	add_backdrop(-56.0)
	var wood := Color("c08a5a")
	add_block(Vector3(0, LAND, 1), Vector3(14.6, 2.4, 8), Color("a8485c")).half.y = 4.0
	for x in [-2.6, 2.6]:
		add_block(Vector3(x, LAND, -5.5), Vector3(2, 1.6, 2), Color("c98d4e"), true)
	add_block(Vector3(0, LAND, -13), Vector3(14.6, 2.4, 10), Color("5f7fb0"))
	add_block(Vector3(0, LAND, -29), Vector3(9, 2.4, 4), Color("8d8792"))
	add_block(Vector3(0, TABLE_TOP, -45), Vector3(14.6, 0.9, 8), wood)
	for x in [-6.2, 6.2]:
		Kit.add(self, Kit.soft_disc(0.5, 6), wood.darkened(0.2), Vector3(x, 1.0, -42))
	Kit.add(self, Kit.soft_box(Vector3(14, 5, 0.6), 0.1), wood.darkened(0.35), Vector3(0, 1.3, -41.8))
	var places := [Vector3(-0.8, 0, 0.6), Vector3(0.9, 0, 0.7), Vector3(-1.7, 0, 1.4), Vector3(1.8, 0, 1.5), Vector3(0, 0, 1.6), Vector3(0.1, 0, 2.6)]
	for kind in 6:
		var c := Crumb.create(kind, places[kind])
		c.position = STOPS[0] + c.offset
		crumbs.append(c)
		add_child(c)
	_build_zap()
	for i in 2:
		_pad_nodes.append(Kit.add(self, Kit.soft_disc(0.62, 0.16), Color("ffd257"), Vector3.ZERO, 0.25))
		var battery := Kit.add(_pad_nodes[i], Kit.soft_disc(0.2, 0.8), Cast.COLORS[i], Vector3(0, 0.5, 0))
		Kit.add(battery, Kit.soft_disc(0.09, 0.16), Color("e8edf2"), Vector3(0, 0.44, 0))
	for i in 3:
		_wires.append(Kit.add(self, Kit.soft_box(Vector3(1, 0.1, 0.18), 0.3), Color("ffb03c")))
	_slot_look = Kit.add(self, Kit.soft_box(Vector3(1.9, 0.12, 0.9), 0.2), Color("33263a"))
	_tape_look = Kit.add(self, Kit.soft_box(Vector3(0.35, 0.3, 1.0), 0.2), Color("f5efc8"))
	_spark = OmniLight3D.new()
	_spark.light_color = Color("8fd3ff")
	_spark.omni_range = 9.0
	add_child(_spark)
	_place_circuit(false)
	_bobbel = add_bobbel(Vector3(5.6, LAND, -10.2))


func _build_zap() -> void:
	add_child(_zap)
	Kit.add(_zap, Kit.soft_box(Vector3(0.8, 1.9, 0.45), 0.2), Color("2f3850"), Vector3(0, 1.0, 0))
	var keys := [Color("d95d5d"), Color("5fa86b"), Color("ffd257"), Color("8fd3ff"), Color.WHITE, Color.WHITE]
	for i in 6:
		Kit.add(_zap, Kit.ball(0.09), keys[i], Vector3(-0.17 + (i % 2) * 0.34, 0.95 - (i / 2) * 0.27, 0.23), 0.3)
	for side in [-1, 1]:
		Kit.add(_zap, Kit.ball(0.15), Color.WHITE, Vector3(side * 0.18, 1.5, 0.2))
		Kit.add(_zap, Kit.ball(0.075), Color("1b2030"), Vector3(side * 0.18, 1.5, 0.32))
	Kit.add(_zap, Kit.soft_box(Vector3(0.5, 0.12, 0.2), 0.3), Color("ff6f91"), Vector3(0, 0.02, 0.25))


## On island one both pads touch Zap. On island two the right one is too far.
func _place_circuit(gap: bool) -> void:
	var y := LAND + 0.05
	if gap:
		_zap.position = Vector3(-1.0, LAND, -12.5)
		pads = [Vector3(-2.9, y, -12.5), Vector3(3.6, y, -12.5)]
		_slot = Vector3(1.0, y, -12.5)
		_wire(0, -2.3, -1.4, -12.5)
		_wire(1, -0.6, 0.2, -12.5)
		_wire(2, 1.8, 3.0, -12.5)
	else:
		_zap.position = Vector3(0, LAND, -1.6)
		pads = [Vector3(-1.9, y, -1.6), Vector3(1.9, y, -1.6)]
		_slot = Vector3(0, -50, 0)
		_wire(0, -1.3, -0.4, -1.6)
		_wire(1, 0.4, 1.3, -1.6)
		_wires[2].visible = false
	_slot_look.position = _slot
	for i in 2:
		_pad_nodes[i].position = pads[i]
	_spark.position = _zap.position + Vector3(0, 2.5, 0.5)


func _wire(i: int, from: float, to: float, z: float) -> void:
	_wires[i].visible = true
	_wires[i].position = Vector3((from + to) / 2, LAND + 0.05, z)
	_wires[i].scale.x = to - from


func begin() -> void:
	sisters[0].enter(self, Vector3(-3.5, LAND, 0.8))
	sisters[1].enter(self, Vector3(3.5, LAND, 0.8))
	game.say([
		["Zap", "Goedenavond, dames en heren, en welkom bij dit volstrekt normale moment."],
		[Cast.NAMES[1], "Jullie wonen in onze zetel!"],
		["Mevrouw Munt", "Jullie zitten op ons dak."],
		["Zap", "Ik kan de lava stilzetten. Een klein technisch detail: ik heb geen batterijen."],
		["Zap", "Ga elk bij een batterij staan en hou de actieknop ingedrukt."],
	])


func _spawn_items() -> void:
	var xs := [-5.2, 5.4, -4.6, 0.6]
	var zs := [-14.6, -14.8, -9.8, -15.6]
	for i in ITEMS.size():
		var item: Dictionary = ITEMS[i].duplicate()
		var node := Node3D.new()
		add_child(node)
		match item.id:
			"lepel":
				Kit.add(node, Kit.soft_box(Vector3(1.2, 0.1, 0.16), 0.3), Color("dfe6ee"), Vector3(0.25, 0.1, 0))
				Kit.add(node, Kit.soft_box(Vector3(0.65, 0.16, 0.45), 0.9), Color("dfe6ee"), Vector3(-0.6, 0.1, 0))
			"pollepel":
				Kit.add(node, Kit.soft_box(Vector3(1.3, 0.16, 0.2), 0.4), Color("b9793f"), Vector3(0.25, 0.1, 0))
				Kit.add(node, Kit.soft_box(Vector3(0.7, 0.2, 0.6), 0.8), Color("b9793f"), Vector3(-0.6, 0.1, 0))
			"sleutel":
				Kit.add(node, Kit.soft_box(Vector3(1.1, 0.14, 0.16), 0.3), Color("e8b43f"), Vector3(0.25, 0.1, 0))
				Kit.add(node, Kit.ring(0.2, 0.36), Color("e8b43f"), Vector3(-0.55, 0.1, 0))
				for x in [0.5, 0.72]:
					Kit.add(node, Kit.soft_box(Vector3(0.12, 0.13, 0.3), 0.2), Color("e8b43f"), Vector3(x, 0.1, 0.17))
			"zilverpapier":
				var foil := Kit.add(node, Kit.soft_box(Vector3(1.5, 0.12, 0.7), 0.15), Color("eef3f8"), Vector3(0, 0.1, 0))
				foil.rotation.x = 0.12
				Kit.add(node, Kit.soft_box(Vector3(0.12, 0.2, 0.72), 0.2), Color("c8d2dc"), Vector3(0.2, 0.12, 0))
		item.home = Vector3(xs[i], LAND, zs[i])
		item.node = node
		node.position = item.home
		items.append(item)


func step(dt: float) -> void:
	_step_circuit(dt)
	super(dt)
	for c in crumbs:
		_step_crumb(c, dt)
	_step_zap(dt)
	for s in sisters:
		if s.input.act and not s.busy() and not s.holding:
			_act(s)
	_step_story(dt)


# --- The circuit -----------------------------------------------------------

func pad_near(s: Sister) -> int:
	if not s.grounded or s.busy() or s.carrying or phase == Phase.DONE or not _zap_flight.is_empty():
		return -1
	for i in 2:
		if Vector2(s.position.x - pads[i].x, s.position.z - pads[i].z).length() < 1.35 \
				and absf(s.position.y - LAND) < 0.3 and holders[1 - s.index] != i:
			return i
	return -1


func _step_circuit(dt: float) -> void:
	for s in sisters:
		holders[s.index] = pad_near(s) if s.input.act_held else -1
		s.holding = holders[s.index] >= 0
	var hands := holders.count(0) + holders.count(1)
	var needed := 1 if phase == Phase.DASH else 2
	var held := hands >= needed
	if held and not _was_held and not _is_closed():
		_explain_open()
	_was_held = held
	var on := held and _is_closed()
	if on and phase == Phase.DASH:
		tape_left = Tuning.TAPE_TIME
	elif not on:
		tape_left = maxf(tape_left - dt, 0.0)
	_set_frozen(on or tape_left > 0.0 or phase == Phase.DONE)


func _is_closed() -> bool:
	if phase == Phase.LEARN:
		return true
	return phase != Phase.FOLLOW and placed >= 0 and taped and items[placed].conducts


## Called once when both batteries touch and nothing happens.
func _explain_open() -> void:
	game.sfx.play("wrong")
	if phase != Phase.BUILD:
		return
	if placed < 0:
		game.say([["Zap", "De stroom raakt niet over het gat. Er moet iets tussen."]], true)
	elif not items[placed].conducts:
		game.say([["Zap", "Hout? Ik ben een toestel, geen kampvuur."]], true)
	else:
		game.say([["Zap", "Het kriebelt, maar het schuift weg. Iemand met plakband?"]], true)


func _set_frozen(on: bool) -> void:
	if on == lava.frozen:
		return
	lava.frozen = on
	game.sfx.play("freeze" if on else "melt")
	if on:
		_comment_on_tide()
	else:
		for c in crumbs:
			if c.walking:
				c.fly_to(STOPS[c.island] + c.offset)


func _comment_on_tide() -> void:
	if phase != Phase.BUILD:
		return
	var from := _rearmost()
	if from == 1 and lava.tide >= Tuning.LOW_TIDE:
		game.say([["Rik", "Te steil! Wacht tot de golven laag zijn."]], true)
	elif from == 2 and lava.tide <= Tuning.HIGH_TIDE:
		game.say([["Ridder Roderik", "Het tafeltje is te hoog. Misschien bij hoog water?"]], true)


func slot_spot() -> Vector3:
	return _slot


# --- Items -----------------------------------------------------------------

func _near(s: Sister, at: Vector3, reach: float) -> bool:
	return s.grounded and s.position.distance_to(at) < reach


func _item_near(s: Sister) -> int:
	var best := -1
	var best_distance := 1.5
	for i in items.size():
		if i == placed or items[i].node == sisters[1 - s.index].carrying:
			continue
		var gap := s.position.distance_to(items[i].node.position)
		if gap < best_distance:
			best = i
			best_distance = gap
	return best


func prompt(s: Sister) -> String:
	if s.busy() or phase == Phase.DONE:
		return ""
	if s.holding:
		return "Vasthouden"
	if s.carrying:
		return "Leg neer"
	if pad_near(s) >= 0:
		return "Houd vast"
	if phase >= Phase.BUILD:
		if placed >= 0 and _near(s, _slot, 1.6) and phase == Phase.BUILD:
			return "Plak vast" if s.index == Cast.OLDEST and not taped else "Neem weg"
		if _item_near(s) >= 0:
			return "Raap op"
	return ""


func _act(s: Sister) -> void:
	if phase < Phase.BUILD or phase == Phase.DONE or pad_near(s) >= 0:
		return
	if s.carrying:
		var i := items.find_custom(func(item: Dictionary) -> bool: return item.node == s.carrying)
		s.carrying = null
		if _near(s, _slot, 1.9) and placed < 0:
			placed = i
			taped = false
			items[i].node.position = _slot + Vector3.UP * 0.06
			if s.index == Cast.YOUNGEST:
				say_once("tape", [[Cast.NAMES[1], "%s, plakband!" % Cast.NAMES[0]]])
		else:
			items[i].node.position = Vector3(s.position.x, s.position.y, s.position.z)
			if s.position.z < -18.0 or s.position.z > -8.0 or s.ground == null:
				items[i].node.position = items[i].home
		game.sfx.play("land")
	elif placed >= 0 and phase == Phase.BUILD and _near(s, _slot, 1.6):
		if s.index == Cast.OLDEST and not taped:
			taped = true
			game.sfx.play("tape")
		else:
			s.carrying = items[placed].node
			placed = -1
			taped = false
			game.sfx.play("pick")
	else:
		var i := _item_near(s)
		if i >= 0:
			s.carrying = items[i].node
			game.sfx.play("pick")


func on_burn(s: Sister) -> void:
	for item in items:
		if s.carrying == item.node:
			item.node.position = item.home
			s.carrying = null
	if s.burns == 1:
		game.say([["Zap", "Wij onderbreken deze uitzending."]])


# --- The crumbs ------------------------------------------------------------

func _passable(island: int) -> bool:
	if not lava.frozen or phase == Phase.DONE:
		return false
	match island:
		0: return true
		1: return phase == Phase.BUILD and lava.tide < Tuning.LOW_TIDE
		2: return lava.tide > Tuning.HIGH_TIDE
	return false


func _rearmost() -> int:
	var low := 3
	for c in crumbs:
		low = mini(low, c.island)
	return low


func _step_crumb(c: Crumb, dt: float) -> void:
	c.step(dt)
	if c.flying():
		return
	if not c.walking and _passable(c.island):
		c.walking = true
		c.progress = 0.0
	if not c.walking:
		c.position = STOPS[c.island] + c.offset
		return
	var from: Vector3 = STOPS[c.island] + c.offset
	var to: Vector3 = STOPS[c.island + 1] + c.offset
	c.progress += dt * Tuning.CRUMB_SPEED / from.distance_to(to)
	var at := from.lerp(to, minf(c.progress, 1.0))
	at.y = ground_height(at.x, at.z)
	c.position = at
	if c.progress >= 1.0:
		c.walking = false
		c.island += 1


func _step_zap(dt: float) -> void:
	if not _zap_flight.is_empty():
		_zap_flight.time += dt
		var t := minf(_zap_flight.time / 1.4, 1.0)
		_zap.position = _zap_flight.from.lerp(_zap_flight.to, t) + Vector3.UP * 4.0 * 4.0 * t * (1.0 - t)
		_zap.rotation.y = t * TAU
		if t >= 1.0:
			_zap_flight = {}
			_zap.rotation.y = 0.0
	var live := lava.frozen
	_spark.light_energy = 3.0 if live else 0.0
	_zap.scale = Vector3.ONE * (1.0 + (0.04 * sin(time * 30.0) if live else 0.0))
	for i in 2:
		_pad_nodes[i].material_override = Kit.material(Color("8fd3ff") if holders.has(i) else Color("ffd257"), 0.9 if holders.has(i) else 0.25)
	for w in _wires:
		w.material_override = Kit.material(Color("8fd3ff") if live else Color("a87434"), 1.2 if live else 0.0)
	_tape_look.visible = taped or tape_left > 0.0
	_tape_look.position = _slot + Vector3(0, 0.1, 0)


# --- Story -----------------------------------------------------------------

func _step_story(dt: float) -> void:
	match phase:
		Phase.LEARN:
			if _rearmost() >= 1:
				phase = Phase.FOLLOW
				game.say([["Rik", "Sorry alvast. O, het ging goed."],
					["Zap", "Beste kijkers, nu de dames nog. Spring maar over de koekjes."]])
		Phase.FOLLOW:
			if sisters.all(func(s: Sister) -> bool: return s.grounded and s.ground and s.position.z < -8.0):
				phase = Phase.BUILD
				var from := _zap.position
				_place_circuit(true)
				_zap_flight = {"from": from, "to": _zap.position, "time": 0.0}
				_spawn_items()
				goal = "Maak de stroomkring en kies het goede moment"
				game.say([["Zap", "Hier staat de ene batterij te ver weg. Leg iets in het gat."],
					["Mevrouw Munt", "Iets duurs, graag."]])
		Phase.BUILD:
			if _rearmost() == 2:
				say_once("halfway", [["Ridder Roderik", "Een droge steen! Nu nog naar boven, bij hoog water."]])
			if _rearmost() == 3:
				phase = Phase.DASH
				goal = "Zet de lava stil en ren zelf naar het tafeltje"
				game.sfx.play("win")
				game.say([["Zap", "Plak de batterijen vast! Dan blijft de lava tien tellen stil zonder jullie."],
					["Rik", "Hoog water! En dan rennen!"]])
		Phase.DASH:
			if sisters.all(func(s: Sister) -> bool: return s.grounded and s.ground and s.ground.top == TABLE_TOP):
				phase = Phase.DONE
				_zap_flight = {"from": _zap.position, "to": Vector3(-2.5, TABLE_TOP, -43.5), "time": 0.0}
				game.sfx.play("win")
				game.say([["Zap", "Applaus voor deze twee ontdekkingsreizigers!"],
					[Cast.NAMES[0], "...drie, vier, vijf, zes. Iedereen is er."],
					[Cast.NAMES[1], "Kijk, daar lag een brug. Lag."]])
		Phase.DONE:
			_end_clock += dt
			if _end_clock > 9.0:
				_end_clock = -INF
				finished.emit()


func hint_key() -> String:
	if phase == Phase.DONE:
		return ""
	return "%d %d %s %s" % [phase, _rearmost(), placed, taped]


func hints() -> Array:
	match phase:
		Phase.LEARN:
			return ["Twee batterijen, twee zussen. Toeval?", "Allebei tegelijk, en niet loslaten."]
		Phase.FOLLOW:
			return ["Ik ruik koekjes.", "Koekjes drijven. Je kunt erop springen."]
		Phase.DASH:
			return ["Zonder ladder is een golf ook een ladder.", "Zet stil bij hoog water en spring over de golven."]
	if placed < 0:
		return ["Wat een mooie lepel ligt daar.", "Blinkende dingen kriebelen."]
	if not items[placed].conducts:
		return ["Hout brandt goed. Voor de rest kan het niet veel.", "Blinkende dingen kriebelen."]
	if not taped:
		return ["Losse dingen worden weggelopen dingen.", "%s heeft plakband." % Cast.NAMES[0]]
	if _rearmost() == 1:
		return ["De golven gaan op en neer. Net als mijn buik.", "Zet de lava stil als ze laag staat."]
	return ["Hoger dan hoog bestaat, bij hoog water.", "Zet de lava stil als ze hoog staat."]


func do_hint() -> void:
	if phase == Phase.BUILD and placed < 0 and not sisters.any(func(s: Sister) -> bool: return s.carrying == items[0].node):
		placed = 0
		taped = false
		items[0].node.position = _slot + Vector3.UP * 0.06
		game.sfx.play("land")
		game.say([["Bobbel", "Oeps. Ik struikelde over een lepel."]])
