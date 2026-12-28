class_name Surface
extends Node3D
## Something to stand on: an upright box or cylinder whose top is flat.

var half := Vector2.ONE ## Half extents in x and z; x is the radius if round.
var is_round := false
var top := 0.0
var enabled := true
var is_wall := false ## Blocks the way; nobody is ever put on top of it.


static func make(center: Vector3, half_size: Vector2, round_shape := false) -> Surface:
	var s := Surface.new()
	s.position = Vector3(center.x, 0, center.z)
	s.top = center.y
	s.half = half_size
	s.is_round = round_shape
	return s


func contains(x: float, z: float, margin := 0.0) -> bool:
	if not enabled:
		return false
	var dx := x - position.x
	var dz := z - position.z
	if is_round:
		return Vector2(dx, dz).length() <= half.x + margin
	return absf(dx) <= half.x + margin and absf(dz) <= half.y + margin


func spot() -> Vector3:
	return Vector3(position.x, top, position.z)
