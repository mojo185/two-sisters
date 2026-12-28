class_name Stage
extends Node3D
## Shared rules for a scene: ground, lava, rescue and hints.

signal finished

var game: Game
var lava := Lava.new()
var surfaces: Array[Surface] = []
var sisters: Array[Sister] = []
var half_width := 7.0
var goal := ""
var time := 0.0

var _hint_key := ""
var _hint_clock := 0.0
var _hint_level := 0
var _said := {}


func setup(owner_game: Game) -> void:
	game = owner_game
	sisters = game.sisters
	add_child(lava)
	build()


func build() -> void:
	pass


func begin() -> void:
	pass


func step(dt: float) -> void:
	time += dt
	lava.step(dt)
	for s in sisters:
		s.step(dt)
	_separate()
	_step_hints(dt)


func surface_at(x: float, z: float) -> Surface:
	var best: Surface = null
	for s in surfaces:
		if s.contains(x, z) and (best == null or s.top > best.top):
			best = s
	if best and lava.frozen and lava.height(x, z) > best.top:
		return null
	return best


## Lava counts as ground too; is_burning() decides whether it hurts.
func ground_height(x: float, z: float) -> float:
	var h := lava.height(x, z)
	for s in surfaces:
		if s.top > h and s.contains(x, z):
			h = s.top
	return h


func is_burning(s: Sister) -> bool:
	return s.grounded and s.ground == null and not lava.frozen


func rescue_surface(s: Sister) -> Surface:
	var best: Surface = null
	var best_distance := INF
	for surface in surfaces:
		if surface.is_wall or not surface.enabled or not can_rescue_to(surface, s):
			continue
		var gap := Vector2(surface.position.x - s.position.x, surface.position.z - s.position.z).length()
		gap -= maxf(surface.half.x, surface.half.y)
		if gap < best_distance:
			best_distance = gap
			best = surface
	return best


func can_rescue_to(_surface: Surface, _s: Sister) -> bool:
	return true


func jump_speed(_s: Sister) -> float:
	return Tuning.JUMP_SPEED


func on_burn(_s: Sister) -> void:
	pass


func on_knock(_s: Sister) -> void:
	game.sfx.play("knock")


## Text for the action button, or "" when there is nothing to do.
func prompt(_s: Sister) -> String:
	return ""


## Three hints per step: [look, almost says it]. do_hint() shows the rest.
func hints() -> Array:
	return []


func hint_key() -> String:
	return ""


func do_hint() -> void:
	pass


## In solo mode the sister who is not being played should not be punished.
func is_passive(s: Sister) -> bool:
	return game.hub.solo and game.hub.active != s.index


func say_once(key: String, lines: Array) -> void:
	if not _said.has(key):
		_said[key] = true
		game.say(lines)


func add_surface(center: Vector3, half_size: Vector2, is_round := false) -> Surface:
	var s := Surface.make(center, half_size, is_round)
	surfaces.append(s)
	add_child(s)
	return s


func add_wall(center: Vector3, half_size: Vector2) -> void:
	add_surface(center, half_size).is_wall = true


## A solid block with a walkable top.
func add_block(center: Vector3, size: Vector3, color: Color, is_round := false) -> Surface:
	var s := add_surface(center, Vector2(size.x, size.z) / 2.0, is_round)
	var mesh := Kit.soft_disc(size.x / 2.0, size.y) if is_round else Kit.soft_box(size, 0.12)
	Kit.add(s, mesh, color, Vector3(0, center.y - size.y / 2.0, 0))
	return s


func _separate() -> void:
	var a := sisters[0]
	var b := sisters[1]
	if a.busy() or b.busy() or not a.grounded or not b.grounded:
		return
	if a.holding or b.holding:
		return
	var gap := b.position - a.position
	gap.y = 0
	if gap.length() < 0.7:
		var push := (gap.normalized() if gap.length() > 0.01 else Vector3.RIGHT) * (0.7 - gap.length()) * 0.25
		for pair in [[a, -push], [b, push]]:
			var to: Vector3 = pair[0].position + pair[1]
			if surface_at(to.x, to.z) == pair[0].ground:
				pair[0].position = to


func _step_hints(dt: float) -> void:
	var key := hint_key()
	if key != _hint_key:
		_hint_key = key
		_hint_clock = 0.0
		_hint_level = 0
	if key == "":
		return
	_hint_clock += dt
	var texts := hints()
	if _hint_level < 2 and _hint_clock > [Tuning.HINT_1, Tuning.HINT_2][_hint_level]:
		if _hint_level < texts.size():
			game.say([["Bobbel", texts[_hint_level]]])
		_hint_level += 1
	elif _hint_level == 2 and _hint_clock > Tuning.HINT_3:
		_hint_level = 3
		do_hint()


## The living room seen from the floor: far away, huge and slightly dramatic.
func add_backdrop(back_z: float) -> void:
	var wall := Color("6b3550")
	Kit.add(self, Kit.soft_box(Vector3(120, 60, 2), 0.05), wall, Vector3(0, 20, back_z - 22))
	var window := Kit.add(self, Kit.soft_box(Vector3(16, 18, 1), 0.1), Color("ffcf8a"), Vector3(-24, 22, back_z - 20.5), 0.9)
	Kit.add(window, Kit.soft_box(Vector3(0.8, 18, 1.4), 0.1), Color("fff0dc"))
	Kit.add(window, Kit.soft_box(Vector3(16, 0.8, 1.4), 0.1), Color("fff0dc"))
	# The bookcase: mountains of the High Country.
	var colors := [Color("d95d5d"), Color("e8a13f"), Color("5fa86b"), Color("4c86b8"), Color("9a6bb5"), Color("efe0c0")]
	for shelf in 3:
		var y := shelf * 9.0
		Kit.add(self, Kit.soft_box(Vector3(40, 1, 7), 0.1), Color("7a4a30"), Vector3(6, y, back_z - 16))
		var x := -12.0
		var n := shelf * 7
		while x < 24.0:
			var w := 1.4 + fmod(n * 0.77, 1.3)
			var tall := 5.0 + fmod(n * 1.9, 2.8)
			Kit.add(self, Kit.soft_box(Vector3(w, tall, 5), 0.12), colors[n % 6], Vector3(x + w / 2, y + 0.5 + tall / 2, back_z - 16))
			x += w + 0.08
			n += 1
	for side in [-14.5, 26.5]:
		Kit.add(self, Kit.soft_box(Vector3(1, 32, 7), 0.1), Color("7a4a30"), Vector3(side, 14, back_z - 16))
	# The standing lamp: a volcano.
	var lamp := Vector3(-19, 0, back_z - 8)
	Kit.add(self, Kit.soft_disc(3.4, 2.4), Color("4a3040"), lamp + Vector3(0, 0.6, 0))
	Kit.add(self, Kit.soft_disc(0.5, 20), Color("4a3040"), lamp + Vector3(0, 10, 0))
	var shade := CylinderMesh.new()
	shade.top_radius = 2.4
	shade.bottom_radius = 5.0
	shade.height = 6.0
	Kit.add(self, shade, Color("ff8a3c"), lamp + Vector3(0, 21, 0), 0.8)
	# Toys nobody has tidied up yet.
	for toy in [[Vector3(-13, 1.0, back_z + 14), Color("4c86b8")], [Vector3(14, 0.8, back_z + 9), Color("5fa86b")],
			[Vector3(15, 1.0, back_z + 26), Color("e8a13f")], [Vector3(-15, 0.9, back_z + 30), Color("d95d5d")]]:
		var block := Kit.add(self, Kit.soft_box(Vector3.ONE * 3.2, 0.15), toy[1], toy[0])
		block.rotation = Vector3(0.2, toy[0].z, 0.25)


func add_bobbel(at: Vector3) -> Node3D:
	var bear := Node3D.new()
	bear.position = at
	add_child(bear)
	var fur := Color("b07a4a")
	Kit.add(bear, Kit.ball(0.5), fur, Vector3(0, 0.5, 0))
	Kit.add(bear, Kit.ball(0.3), Color("e0b080"), Vector3(0, 0.5, 0.27))
	Kit.add(bear, Kit.ball(0.38), fur, Vector3(0, 1.2, 0))
	Kit.add(bear, Kit.ball(0.17), Color("e0b080"), Vector3(0, 1.12, 0.3))
	Kit.add(bear, Kit.ball(0.06), Color("3a2530"), Vector3(0, 1.17, 0.46))
	for side in [-1, 1]:
		Kit.add(bear, Kit.ball(0.14), fur, Vector3(side * 0.3, 1.5, 0))
		Kit.add(bear, Kit.ball(0.05), Color("3a2530"), Vector3(side * 0.14, 1.28, 0.34))
		Kit.add(bear, Kit.ball(0.17), fur, Vector3(side * 0.5, 0.65, 0.1))
		Kit.add(bear, Kit.ball(0.2), fur, Vector3(side * 0.28, 0.12, 0.35))
	Kit.add(bear, Kit.soft_disc(0.4, 0.12), Color("d95d5d"), Vector3(0, 0.92, 0))
	return bear
