class_name Lava
extends MeshInstance3D
## The sea. While frozen its phase stops and it becomes solid ground.

var waves := false
var frozen := false
var phase := 0.0
var clock := 0.0 ## Tide time; tide 0 is low, 1 is high.
var tide := 0.0

var _look := 0.0
var _shader := ShaderMaterial.new()


func setup(with_waves: bool, center_z: float, size: Vector2) -> void:
	waves = with_waves
	var plane := PlaneMesh.new()
	plane.size = size
	plane.subdivide_width = int(size.x / 0.8)
	plane.subdivide_depth = int(size.y / 0.4)
	mesh = plane
	position.z = center_z
	custom_aabb = AABB(Vector3(-size.x / 2, -3, -size.y / 2), Vector3(size.x, 9, size.y))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shader.shader = preload("res://shaders/lava.gdshader")
	_shader.set_shader_parameter("waves", waves)
	material_override = _shader


## Must stay identical to height() in shaders/lava.gdshader.
func height(x: float, z: float) -> float:
	var d := -z
	var h := 0.42 + 0.09 * sin(x * 0.9 + phase * 1.3) + 0.07 * sin(d * 1.1 - phase * 1.7)
	if waves:
		if d > 18.0 and d < 27.0:
			var s := sin((d - 18.0) / 9.0 * TAU)
			h += tide * 1.35 * smoothstep(0.2, 0.8, s * s)
		elif d >= 31.0 and d <= 41.0:
			var u := (d - 31.0) / 10.0
			h += lerpf(-1.2 * sin(u * PI), 4.0 * u, tide)
	return h


func step(dt: float) -> void:
	if not frozen:
		phase += dt
		clock += dt
		tide = 0.5 - 0.5 * cos(clock / Tuning.TIDE_PERIOD * TAU)
	_look = move_toward(_look, 1.0 if frozen else 0.0, dt * 5.0)
	_shader.set_shader_parameter("tide", tide)
	_shader.set_shader_parameter("phase", phase)
	_shader.set_shader_parameter("frozen", _look)
