class_name Cushion
extends Surface
## Floats, sinks under weight, can be thrown and pretended into a trampoline.

enum State { STORED, FLOATING, CARRIED, FLYING }

const SIZE := 2.3
const AFLOAT := 1.0
const SUNK := 0.45

var state := State.STORED
var slot := 0
var soak := 0.0 ## 0 = floating high, 1 = under.
var trampoline := 0.0

var _look: MeshInstance3D
var _springs := Node3D.new()
var _wobble := 0.0
var _flight := {}


static func create(color: Color, at: Vector3) -> Cushion:
	var c := Cushion.new()
	c.position = at
	c.half = Vector2(SIZE, SIZE) / 2.0
	c.enabled = false
	c._look = Kit.add(c, Kit.soft_box(Vector3(SIZE, 0.75, SIZE), 0.45), color, Vector3(0, -0.38, 0))
	c.add_child(c._springs)
	Kit.add(c._springs, Kit.ring(0.85, 1.0), Color("fff2b0"), Vector3(0, 0.02, 0), 0.6)
	Kit.add(c._springs, Kit.ring(0.4, 0.5), Color("fff2b0"), Vector3(0, 0.02, 0), 0.6)
	return c


func throw_to(new_slot: int, target: Vector3) -> void:
	slot = new_slot
	state = State.FLYING
	enabled = false
	_flight = {"from": position, "to": target, "time": 0.0}


func bounce() -> void:
	_wobble = 1.0


func step(dt: float, weight: int) -> void:
	_wobble = maxf(_wobble - dt * 2.5, 0.0)
	trampoline = maxf(trampoline - dt, 0.0)
	_springs.visible = trampoline > 0.0
	match state:
		State.FLYING:
			_flight.time += dt
			var t := minf(_flight.time / 0.8, 1.0)
			position = _flight.from.lerp(_flight.to, t) + Vector3.UP * 3.5 * 4.0 * t * (1.0 - t)
			_look.rotation.y = t * TAU
			if t >= 1.0:
				state = State.FLOATING
				enabled = true
				soak = 0.0
				bounce()
		State.FLOATING:
			if weight > 0 and trampoline <= 0.0:
				soak += dt / (Tuning.SINK_TIME_BOTH if weight > 1 else Tuning.SINK_TIME_ONE)
			else:
				soak -= dt / Tuning.RISE_TIME
			soak = clampf(soak, 0.0, 1.0)
			top = lerpf(AFLOAT, SUNK, soak)
			position.y = top
	var squash := sin(_wobble * 18.0) * _wobble * 0.25
	_look.scale = Vector3(1 + squash * 0.4, 1 - squash, 1 + squash * 0.4)
	_look.rotation.z = sin(soak * 40.0) * soak * 0.04
