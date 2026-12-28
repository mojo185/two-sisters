class_name PlayerInput
extends RefCounted
## What one sister wants to do this tick. Keyboard, gamepad, touch and the
## automated playthrough all write to this same object.

var move := Vector2.ZERO # x = right, y = towards the camera
var act_held := false
var jump := false
var act := false
var knock := false


func clear() -> void:
	move = Vector2.ZERO
	act_held = false
	jump = false
	act = false
	knock = false
