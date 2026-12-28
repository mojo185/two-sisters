class_name InputHub
extends Node
## Turns keyboards, gamepads and touch into two PlayerInputs.
## Presses are latched from events so that a quick tap is never lost at low
## frame rates.

signal second_player_joined

const KEYS := [
	{
		"left": [KEY_A], "right": [KEY_D], "up": [KEY_W], "down": [KEY_S],
		"jump": [KEY_SPACE], "act": [KEY_E], "knock": [KEY_F],
	},
	{
		"left": [KEY_LEFT, KEY_KP_4], "right": [KEY_RIGHT, KEY_KP_6],
		"up": [KEY_UP, KEY_KP_8], "down": [KEY_DOWN, KEY_KP_5],
		"jump": [KEY_ENTER, KEY_KP_0], "act": [KEY_P, KEY_KP_1], "knock": [KEY_O, KEY_KP_2],
	},
]
const PAD := {"jump": JOY_BUTTON_A, "act": JOY_BUTTON_X, "knock": JOY_BUTTON_B}
const STICK_DEADZONE := 0.25

var inputs: Array[PlayerInput] = [PlayerInput.new(), PlayerInput.new()]
var touch: TouchControls
var enabled := false
var solo := false ## One person plays, the computer is the other sister.
var active := 0 ## The sister the person plays in solo mode.
var swap_pads := false
var main_pad := -1 ## Solo: the gamepad in use; another one can join.
var last_device := ["key", "key"]

var _latched := [{}, {}]


func reset() -> void:
	_latched = [{}, {}]
	for i in inputs:
		i.clear()


func pad_player(device: int) -> int:
	if solo:
		return active
	var order := Input.get_connected_joypads().find(device)
	return (maxi(order, 0) + (1 if swap_pads else 0)) % 2


## A second gamepad takes over from the computer; both keep their sister.
func _join() -> void:
	solo = false
	var order := maxi(Input.get_connected_joypads().find(main_pad), 0)
	swap_pads = order % 2 != active
	_latched = [{}, {}]
	second_player_joined.emit()


func press(player: int, action: String) -> void:
	_latched[player][action] = true


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		for p in 2:
			for action in ["jump", "act", "knock"]:
				if event.physical_keycode in KEYS[p][action]:
					var who := active if solo else p
					last_device[who] = "key"
					press(who, action)
	elif event is InputEventJoypadButton and event.pressed:
		if solo and main_pad < 0:
			main_pad = event.device
		if solo and event.device != main_pad:
			if event.button_index == JOY_BUTTON_A:
				_join()
			return
		for action in PAD:
			if event.button_index == PAD[action]:
				var who := pad_player(event.device)
				last_device[who] = "pad"
				press(who, action)


func poll() -> void:
	for i in inputs:
		i.clear()
	if not enabled:
		_latched = [{}, {}]
		return
	for p in 2:
		var target := inputs[active if solo else p]
		var keys: Dictionary = KEYS[p]
		target.move += Vector2(
			_down(keys.right) - _down(keys.left), _down(keys.down) - _down(keys.up))
		target.act_held = target.act_held or _down(keys.act) > 0.0
	for device in Input.get_connected_joypads():
		if solo and main_pad >= 0 and device != main_pad:
			continue
		var target := inputs[pad_player(device)]
		var stick := Vector2(
			Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		if stick.length() > STICK_DEADZONE:
			target.move += stick
		target.move += Vector2(
			_pad(device, JOY_BUTTON_DPAD_RIGHT) - _pad(device, JOY_BUTTON_DPAD_LEFT),
			_pad(device, JOY_BUTTON_DPAD_DOWN) - _pad(device, JOY_BUTTON_DPAD_UP))
		target.act_held = target.act_held or Input.is_joy_button_pressed(device, PAD.act)
	if touch and touch.visible:
		for zone in touch.zones:
			var target := inputs[active if solo else zone.player]
			target.move += zone.stick
			target.act_held = target.act_held or zone.act_held
	for p in 2:
		var i := inputs[p]
		i.move = i.move.limit_length(1.0)
		i.jump = _latched[p].has("jump")
		i.act = _latched[p].has("act")
		i.knock = _latched[p].has("knock")
		i.act_held = i.act_held or i.act
	_latched = [{}, {}]


func _down(codes: Array) -> float:
	for code in codes:
		if Input.is_physical_key_pressed(code):
			return 1.0
	return 0.0


func _pad(device: int, button: JoyButton) -> float:
	return 1.0 if Input.is_joy_button_pressed(device, button) else 0.0
