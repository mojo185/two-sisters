class_name Crumb
extends Node3D
## One of the sofa folk. Walks from island to island while the lava is frozen.

enum Kind { COIN, MARBLE, KNIGHT, COOKIE, BUTTON, PIECE }

var kind := Kind.COIN
var island := 0 ## Index of the last island reached.
var walking := false
var progress := 0.0
var offset := Vector3.ZERO

var _look := Node3D.new()
var _anim := 0.0
var _flight := {}


static func create(new_kind: Kind, place: Vector3) -> Crumb:
	var c := Crumb.new()
	c.kind = new_kind
	c.offset = place
	c._anim = new_kind * 1.3
	c.add_child(c._look)
	c._build()
	return c


func flying() -> bool:
	return not _flight.is_empty()


func fly_to(target: Vector3) -> void:
	walking = false
	progress = 0.0
	_flight = {"from": position, "to": target, "time": 0.0}


func step(dt: float) -> void:
	_anim += dt * (14.0 if walking else 3.0)
	if flying():
		_flight.time += dt
		var t := minf(_flight.time / 1.0, 1.0)
		position = _flight.from.lerp(_flight.to, t) + Vector3.UP * 3.0 * 4.0 * t * (1.0 - t)
		_look.rotation.x = t * TAU
		if t >= 1.0:
			_flight = {}
			_look.rotation.x = 0.0
	_look.position.y = absf(sin(_anim)) * (0.18 if walking else 0.04)
	if kind == Kind.MARBLE and walking:
		_look.rotation.x -= dt * 8.0
	elif not flying():
		_look.rotation.x = 0.0


func _build() -> void:
	match kind:
		Kind.COIN:
			var coin := Kit.add(_look, Kit.soft_disc(0.42, 0.14), Color("ffd257"), Vector3(0, 0.45, 0))
			coin.rotation.x = PI / 2
			Kit.add(coin, Kit.soft_disc(0.27, 0.17), Color("e8edf2"))
			_face(Vector3(0, 0.5, 0.1))
		Kind.MARBLE:
			Kit.add(_look, Kit.ball(0.35), Color("8a6be0"), Vector3(0, 0.35, 0))
			Kit.add(_look, Kit.soft_disc(0.355, 0.12), Color("c9f0ff"), Vector3(0, 0.35, 0)).rotation.z = 0.6
			_face(Vector3(0, 0.42, 0.32))
		Kind.KNIGHT:
			Kit.add(_look, Kit.soft_box(Vector3(0.45, 0.55, 0.35), 0.4), Color("cfd8e3"), Vector3(0, 0.45, 0))
			Kit.add(_look, Kit.soft_disc(0.2, 0.36), Color("aab6c4"), Vector3(0, 0.9, 0))
			Kit.add(_look, Kit.capsule(0.06, 0.4), Color("d95d5d"), Vector3(0, 1.15, -0.05)).rotation.x = -0.6
			_face(Vector3(0, 0.92, 0.18))
		Kind.COOKIE:
			var cookie := Kit.add(_look, Kit.soft_disc(0.4, 0.18), Color("c98d4e"), Vector3(0, 0.42, 0))
			cookie.rotation.x = PI / 2
			for p in [Vector3(-0.2, 0.09, 0.15), Vector3(0.2, 0.09, 0.2), Vector3(0.05, 0.09, -0.25)]:
				Kit.add(cookie, Kit.ball(0.06), Color("5a3420"), p)
			_face(Vector3(0, 0.48, 0.1))
		Kind.BUTTON:
			var button := Kit.add(_look, Kit.soft_disc(0.36, 0.14), Color("5fa86b"), Vector3(0, 0.4, 0))
			button.rotation.x = PI / 2
			_face(Vector3(0, 0.45, 0.08))
		Kind.PIECE:
			Kit.add(_look, Kit.soft_box(Vector3(0.5, 0.5, 0.14), 0.15), Color("6fb7e8"), Vector3(0, 0.38, 0))
			Kit.add(_look, Kit.ball(0.12), Color("6fb7e8"), Vector3(0, 0.7, 0))
			Kit.add(_look, Kit.ball(0.12), Color("6fb7e8"), Vector3(0.32, 0.38, 0))
			_face(Vector3(0, 0.42, 0.06))


func _face(at: Vector3) -> void:
	for side in [-1, 1]:
		Kit.add(_look, Kit.ball(0.075), Color.WHITE, at + Vector3(side * 0.11, 0, 0))
		Kit.add(_look, Kit.ball(0.04), Color("2a1a25"), at + Vector3(side * 0.11, 0, 0.055))
