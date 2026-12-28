class_name Sister
extends Node3D
## One sister: movement, jumping, being launched and landing in the lava.
## The stage calls step() so the whole game can run without a screen.

signal landed(impact: float)

var index := 0
var input: PlayerInput
var stage: Stage
var velocity := Vector3.ZERO
var grounded := false
var ground: Surface = null ## null while on frozen lava or in the air.
var facing := Vector3(0, 0, -1)
var carrying: Node3D = null
var holding := false ## Holding a battery against the circuit; cannot walk.
var burns := 0

var _coyote := 0.0
var _jump_buffer := 0.0
var _stun := 0.0
var _arc := {} # from, to (Callable), height, time, duration, done
var _smoke := 0.0
var _anim := 0.0
var _body := Node3D.new()
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _shadow: MeshInstance3D
var _puff: MeshInstance3D
var _knock_ring: MeshInstance3D
var _knock_time := 1.0


func setup(who: int, player_input: PlayerInput) -> void:
	index = who
	input = player_input
	_build()


func enter(new_stage: Stage, at: Vector3) -> void:
	stage = new_stage
	position = at
	velocity = Vector3.ZERO
	facing = Vector3(0, 0, -1)
	grounded = true
	carrying = null
	holding = false
	burns = 0
	_arc = {}
	_stun = 0.0
	_smoke = 0.0


func busy() -> bool:
	return not _arc.is_empty() or _stun > 0.0


## Fly along an arc to wherever `target` points, even if that place moves.
func fly_to(target: Callable, height: float, duration: float, done := Callable()) -> void:
	_arc = {"from": position, "to": target, "height": height, "time": 0.0, "duration": duration, "done": done}
	grounded = false
	ground = null
	holding = false


func launch(speed: float) -> void:
	velocity.y = speed
	grounded = false
	ground = null
	_coyote = 0.0


func burn() -> void:
	burns += 1
	_smoke = 2.5
	velocity = Vector3.ZERO
	stage.game.sfx.play("burn")
	var target := stage.rescue_surface(self)
	fly_to(func() -> Vector3: return target.spot(), 4.5, Tuning.BURN_FLIGHT, func() -> void: _stun = Tuning.BURN_STUN)
	stage.on_burn(self)


func step(dt: float) -> void:
	_smoke = maxf(_smoke - dt, 0.0)
	_knock_time += dt
	if input.knock:
		_knock_time = 0.0
		stage.on_knock(self)
	if not _arc.is_empty():
		_step_arc(dt)
	else:
		_stun = maxf(_stun - dt, 0.0)
		_step_move(dt)
	_animate(dt)


func _step_arc(dt: float) -> void:
	_arc.time += dt
	var t := minf(_arc.time / _arc.duration, 1.0)
	var to: Vector3 = _arc.to.call()
	position = _arc.from.lerp(to, t) + Vector3.UP * _arc.height * 4.0 * t * (1.0 - t)
	if t >= 1.0:
		var done: Callable = _arc.done
		_arc = {}
		velocity = Vector3.ZERO
		grounded = true
		ground = stage.surface_at(position.x, position.z)
		if done.is_valid():
			done.call()


func _step_move(dt: float) -> void:
	var free := _stun <= 0.0 and not holding
	var wish := Vector3(input.move.x, 0, input.move.y) * Tuning.SPEED if free else Vector3.ZERO
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wish, Tuning.ACCEL * dt)
	velocity.x = flat.x
	velocity.z = flat.z
	if wish.length() > 0.5:
		facing = wish.normalized()

	_try_axis(Vector3(velocity.x * dt, 0, 0))
	_try_axis(Vector3(0, 0, velocity.z * dt))

	_jump_buffer = Tuning.JUMP_BUFFER if input.jump and free else maxf(_jump_buffer - dt, 0.0)
	_coyote = Tuning.COYOTE_TIME if grounded else maxf(_coyote - dt, 0.0)
	if _jump_buffer > 0.0 and _coyote > 0.0:
		_jump_buffer = 0.0
		launch(stage.jump_speed(self))
		stage.game.sfx.play("jump")

	var floor_y := stage.ground_height(position.x, position.z)
	if grounded:
		if floor_y < position.y - Tuning.STEP_UP:
			grounded = false
			ground = null
			velocity.y = 0.0
		else:
			position.y = floor_y
			ground = stage.surface_at(position.x, position.z)
	if not grounded:
		velocity.y -= Tuning.GRAVITY * dt
		position.y += velocity.y * dt
		if velocity.y <= 0.0 and position.y <= floor_y:
			var impact := -velocity.y
			position.y = floor_y
			velocity.y = 0.0
			grounded = true
			ground = stage.surface_at(position.x, position.z)
			if impact > 3.0:
				stage.game.sfx.play("land")
			landed.emit(impact)
	if stage.is_burning(self):
		burn()


func _try_axis(delta: Vector3) -> void:
	var distance := delta.length()
	if distance == 0.0:
		return
	var to := position + delta
	to.x = clampf(to.x, -stage.half_width, stage.half_width)
	var h := stage.ground_height(to.x, to.z)
	if h > position.y + Tuning.STEP_UP:
		return
	if grounded and stage.surface_at(to.x, to.z) == null \
			and (h - position.y) / distance > Tuning.MAX_WAVE_SLOPE and h - position.y > 0.03:
		return
	position = to
	if not grounded and velocity.y <= 0.0 and h > position.y:
		position.y = h # Catch the edge: forgiving on purpose.


func _build() -> void:
	add_child(_body)
	var older := index == Cast.OLDEST
	var tall := 1.0 if older else 0.84
	var skin := Color("ffd9b8")
	var hair := Color("f7d774") if older else Color("ffe394")
	var main: Color = Cast.COLORS[index]
	_body.scale = Vector3.ONE * tall
	Kit.add(_body, Kit.soft_box(Vector3(0.62, 0.7, 0.42), 0.5), main, Vector3(0, 0.95, 0))
	if older:
		Kit.add(_body, Kit.soft_box(Vector3(0.5, 0.55, 0.28), 0.4), Color("8a5a3c"), Vector3(0, 1.0, 0.3))
	else:
		Kit.add(_body, Kit.soft_disc(0.42, 0.3), main.lightened(0.15), Vector3(0, 0.68, 0))
		Kit.add(_body, Kit.soft_box(Vector3(0.6, 0.8, 0.1), 0.5), Color("ffd257"), Vector3(0, 0.88, 0.27))
	Kit.add(_body, Kit.ball(0.34), skin, Vector3(0, 1.58, 0))
	var cap := Kit.add(_body, Kit.ball(0.375), hair, Vector3(0, 1.65, 0.07))
	cap.scale = Vector3(1, 0.95, 0.95)
	if older:
		Kit.add(_body, Kit.ball(0.15), hair, Vector3(0, 1.75, 0.42))
		Kit.add(_body, Kit.capsule(0.11, 0.6), hair, Vector3(0, 1.45, 0.5)).rotation.x = 0.25
		Kit.add(_body, Kit.soft_disc(0.46, 0.09), Color("8a5a3c"), Vector3(0, 1.88, 0.02))
		Kit.add(_body, Kit.soft_disc(0.27, 0.32), Color("a06c48"), Vector3(0, 2.0, 0.02))
	else:
		for side in [-1, 1]:
			Kit.add(_body, Kit.ball(0.1), Color("ff6f91"), Vector3(side * 0.36, 1.7, 0.1))
			Kit.add(_body, Kit.capsule(0.11, 0.5), hair, Vector3(side * 0.5, 1.5, 0.12)).rotation.z = side * 0.5
	for side in [-1, 1]:
		Kit.add(_body, Kit.ball(0.045), Color("3a2530"), Vector3(side * 0.12, 1.57, -0.32))
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.16, 0.65, 0)
		_body.add_child(leg)
		Kit.add(leg, Kit.capsule(0.12, 0.6), Color("4a5a8a") if older else skin, Vector3(0, -0.3, 0))
		Kit.add(leg, Kit.soft_box(Vector3(0.24, 0.18, 0.4), 0.5), Color("6b3f2a"), Vector3(0, -0.56, -0.06))
		_legs.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.36, 1.2, 0)
		_body.add_child(arm)
		Kit.add(arm, Kit.capsule(0.09, 0.55), main.darkened(0.1), Vector3(0, -0.22, 0))
		Kit.add(arm, Kit.ball(0.1), skin, Vector3(0, -0.5, 0))
		_arms.append(arm)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.45
	disc.bottom_radius = 0.45
	disc.height = 0.02
	_shadow = Kit.add(self, disc, Color(0.05, 0, 0.08, 0.45))
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puff = Kit.add(_body, Kit.ball(0.22), Color(0.25, 0.22, 0.25, 0.7), Vector3(0, 0.7, 0.45))
	_knock_ring = Kit.add(self, Kit.ring(0.9, 1.0), Color("fff2b0"), Vector3(0, 0.08, 0), 1.0)


func _animate(dt: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	_anim += dt * (4.0 + speed * 2.2)
	var flying := not _arc.is_empty()
	var angle := atan2(-facing.x, -facing.z)
	_body.rotation.y = lerp_angle(_body.rotation.y, angle, minf(dt * 14.0, 1.0))
	_body.rotation.x = _arc.time * 9.0 if flying and _smoke > 0.0 else 0.0
	_body.position.y = absf(sin(_anim)) * 0.05 * minf(speed, 1.0) if grounded else 0.0
	var swing := sin(_anim) * minf(speed / Tuning.SPEED, 1.0) * 0.8
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_legs[i].rotation.x = swing * side if grounded else 0.5 * side
		if carrying:
			_arms[i].rotation = Vector3(2.9, 0, 0)
		elif holding:
			_arms[i].rotation = Vector3(1.5, 0, 0)
		elif not grounded:
			_arms[i].rotation = Vector3(0, 0, side * 2.2)
		else:
			_arms[i].rotation = Vector3(-swing * side, 0, side * 0.15)
	_puff.visible = _smoke > 0.0
	_puff.scale = Vector3.ONE * (0.8 + 0.4 * sin(_anim * 3.0))
	_puff.position.y = 0.7 + fmod(_smoke * 1.5, 0.8)
	_knock_ring.visible = _knock_time < 0.4
	_knock_ring.scale = Vector3.ONE * (0.4 + _knock_time * 4.0)
	var below := stage.ground_height(position.x, position.z)
	_shadow.visible = position.y >= below - 0.05
	_shadow.position.y = below - position.y + 0.04
	_shadow.scale = Vector3.ONE * clampf(1.2 - (position.y - below) * 0.12, 0.4, 1.2)
	if carrying:
		carrying.global_position = position + Vector3.UP * (2.35 if index == Cast.OLDEST else 2.0)
