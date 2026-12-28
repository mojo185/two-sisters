class_name Game
extends Control
## Split screen, menus, captions and the order of the scenes.

const CAMERA_OFFSET := Vector3(0, 5.4, 7.6)
const CAMERA_LOOK := Vector3(0, 1.4, -3.4)
var _stages: Array = [StageCushions, StageCircuit]

var sisters: Array[Sister] = []
var hub := InputHub.new()
var sfx := Sfx.new()
var stage: Stage
var stage_index := 0
var running := false
var auto_step := true ## The playthrough test turns this off and calls step().

var _world := Node3D.new()
var _views: Array[TextureRect] = []
var _viewports: Array[SubViewport] = []
var _cameras: Array[Camera3D] = []
var _prompts: Array[Label] = []
var _names: Array[Label] = []
var _seam := ColorRect.new()
var _gauge := TideGauge.new()
var _touch := TouchControls.new()
var _goal := Label.new()
var _caption := PanelContainer.new()
var _caption_name := Label.new()
var _caption_text := Label.new()
var _queue: Array = []
var _caption_left := 0.0
var _curtain := ColorRect.new()
var _menu := PanelContainer.new()
var _menu_box := VBoxContainer.new()
var _pause_button := Button.new()
var _play_time := 0.0
var _burns := 0
var _portrait := false
var _touch_seen := false
var _changing := false
var _companion: Companion
var _first_stage := 0 ## Chosen on the title screen.


## Shows where the tide is, on the seam between the two halves.
class TideGauge:
	extends Control
	var tide := 0.0
	var frozen := false

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r.grow(5), Color(0.14, 0.07, 0.13, 0.9))
		draw_rect(Rect2(0, 0, size.x, size.y * (1 - Tuning.HIGH_TIDE)), Color("5a4a8a"))
		draw_rect(Rect2(0, size.y * (1 - Tuning.LOW_TIDE), size.x, size.y * Tuning.LOW_TIDE), Color("2f5f6a"))
		var y := size.y * (1 - tide)
		draw_rect(Rect2(0, y, size.x, size.y - y), Color(0.56, 0.83, 1, 0.75) if frozen else Color(1, 0.45, 0.1, 0.75))
		draw_rect(Rect2(-6, y - 3, size.x + 12, 6), Color.WHITE)


func _ready() -> void:
	add_child(hub)
	add_child(sfx)
	hub.touch = _touch
	hub.second_player_joined.connect(_on_second_player)
	_touch.hub = hub
	_build_views()
	_build_overlay()
	for i in 2:
		var s := Sister.new()
		_world.add_child(s)
		s.setup(i, hub.inputs[i])
		sisters.append(s)
	get_tree().root.size_changed.connect(_layout)
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: _touch.queue_redraw())
	_touch_seen = DisplayServer.is_touchscreen_available()
	if _touch_seen and Input.get_connected_joypads().is_empty():
		hub.last_device = ["touch", "touch"]
	_layout()
	load_stage(0)
	show_title()


# --- Flow ------------------------------------------------------------------

func load_stage(i: int) -> void:
	if stage:
		_world.remove_child(stage)
		stage.queue_free()
	stage_index = i
	stage = _stages[i].new()
	_world.add_child(stage)
	stage.setup(self)
	_queue.clear()
	_caption_left = 0.0
	hub.reset()
	stage.begin()
	stage.step(0.0) # Puts everything in place for the first frame.
	_companion = Companion.create(self, stage, 1 - hub.active) if hub.solo else null
	stage.finished.connect(_on_stage_finished)
	_goal.text = stage.goal
	for c in 2:
		_cameras[c].position = _camera_goal(c)


## `alone_as` is the sister a single player chose, or -1 for two players.
func start(from_stage: int, alone_as := -1) -> void:
	hub.solo = alone_as >= 0
	hub.active = maxi(alone_as, 0)
	hub.main_pad = -1
	_play_time = 0.0
	_burns = 0
	load_stage(from_stage)
	if hub.solo:
		say([["Bobbel", "Klop een keer om %s iets te wijzen. Klop twee keer en ze komt naar je toe." % Cast.NAMES[1 - hub.active]]])
	_set_running(true)
	_layout()


## Hand a sister to the computer, or back to a person, on the spot.
func set_alone(alone_as: int) -> void:
	hub.solo = alone_as >= 0
	hub.active = maxi(alone_as, 0)
	hub.main_pad = -1
	hub.reset()
	_companion = Companion.create(self, stage, 1 - hub.active) if hub.solo else null
	_set_running(true)
	_layout()


func _on_second_player() -> void:
	_companion = null
	say([["Zap", "Een nieuwe kandidaat betreedt de studio!"]], true)
	_layout()


func _on_stage_finished() -> void:
	if _changing:
		return
	_changing = true
	for s in sisters:
		_burns += s.burns
	if stage_index + 1 < _stages.size():
		await _fade(1.0)
		load_stage(stage_index + 1)
		_changing = false
		await _fade(0.0)
	else:
		_changing = false
		_set_running(false)
		show_end()


func _fade(to: float) -> void:
	if not auto_step:
		_curtain.modulate.a = to
		return
	var t := create_tween()
	t.tween_property(_curtain, "modulate:a", to, 0.5)
	await t.finished


func _set_running(on: bool) -> void:
	running = on
	hub.enabled = on
	_menu.visible = not on
	_touch.release_all()
	_refresh_touch()


func _physics_process(dt: float) -> void:
	if auto_step and running and not _changing:
		hub.poll()
		step(dt)


## One tick of the whole game. Input must be filled in beforehand.
func step(dt: float) -> void:
	_play_time += dt
	if _companion:
		_companion.step(dt)
	stage.step(dt)
	_step_captions(dt)


func _process(dt: float) -> void:
	for i in 2:
		_cameras[i].position = _cameras[i].position.lerp(_camera_goal(i), minf(dt * 5.0, 1.0))
		var text := stage.prompt(sisters[i]) if running else ""
		_touch.set_act_label(0 if hub.solo else i, text if not hub.solo or i == hub.active else _touch.zones[0].act_label)
		var key: String = {"key": ["E", "P"][i], "pad": "X", "touch": ""}[hub.last_device[i]]
		if hub.solo and hub.last_device[i] == "key":
			key = "E of P" # Alone, both halves of the keyboard are yours.
		_prompts[i].text = text if key == "" or text == "" else "[%s]  %s" % [key, text]
		_prompts[i].visible = text != "" and (not hub.solo or i == hub.active)
		_names[i].text = Cast.NAMES[i] + (" (computer)" if hub.solo and i != hub.active else "")
	_goal.text = stage.goal
	_goal.visible = running
	var circuit := stage as StageCircuit
	_gauge.visible = running and circuit != null and circuit.phase >= StageCircuit.Phase.BUILD
	if circuit:
		_gauge.tide = stage.lava.tide
		_gauge.frozen = stage.lava.frozen
		_gauge.queue_redraw()
		if circuit.tape_left > 0.0 and circuit.phase == StageCircuit.Phase.DASH:
			_goal.text = "Plakband houdt nog %d tellen" % ceili(circuit.tape_left)
	if not running:
		stage.lava.step(dt)


func _camera_goal(i: int) -> Vector3:
	var p := sisters[i].position
	return Vector3(p.x * 0.7, maxf(p.y, 0.6) * 0.75 + 0.4, p.z) + CAMERA_OFFSET


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not _touch_seen:
		_touch_seen = true
		_refresh_touch()
	var pause: bool = event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE
	pause = pause or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START)
	if pause and running and not _changing:
		show_pause()
		get_viewport().set_input_as_handled()


# --- Captions --------------------------------------------------------------

## `now` is for reactions to what a player just did: they skip the chatter.
func say(lines: Array, now := false) -> void:
	if now or _queue.size() > 2:
		_queue.clear()
	if now:
		_caption_left = 0.0
	_queue.append_array(lines)


func _step_captions(dt: float) -> void:
	_caption_left -= dt
	if _caption_left <= 0.0 and not _queue.is_empty():
		var line: Array = _queue.pop_front()
		_caption_name.text = line[0]
		_caption_name.add_theme_color_override("font_color", Cast.color_of(line[0]))
		_caption_text.text = line[1]
		_caption_left = 1.5 + line[1].length() * 0.05
	_caption.visible = _caption_left > 0.0


# --- Screen ----------------------------------------------------------------

func _build_views() -> void:
	for i in 2:
		var viewport := SubViewport.new()
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport.handle_input_locally = false
		add_child(viewport)
		_viewports.append(viewport)
		if i == 0:
			viewport.own_world_3d = true
			viewport.add_child(_world)
		else:
			viewport.world_3d = _viewports[0].find_world_3d()
		var camera := Camera3D.new()
		camera.fov = 58
		camera.far = 160
		viewport.add_child(camera)
		camera.look_at_from_position(CAMERA_OFFSET, CAMERA_LOOK)
		camera.current = true
		_cameras.append(camera)
		var view := TextureRect.new()
		view.texture = viewport.get_texture()
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_SCALE
		view.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(view)
		_views.append(view)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, 0.5, 0)
	sun.light_color = Color("ffe6c8")
	sun.light_energy = 1.1
	_world.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("5a2b48")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffb79a")
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color("a04a4a")
	env.fog_density = 0.006
	var holder := WorldEnvironment.new()
	holder.environment = env
	_world.add_child(holder)


func _build_overlay() -> void:
	for i in 2:
		_names.append(_make_label(26, Cast.COLORS[i].lightened(0.35)))
		_names[i].text = Cast.NAMES[i]
		_prompts.append(_make_label(28, Color.WHITE))
		_prompts[i].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seam.color = Color("241221")
	_seam.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_seam)
	_gauge.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_gauge)
	add_child(_touch)
	_goal = _make_label(22, Color("ffe9b8"))
	_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_stylebox_override("panel", _box(Color(0.14, 0.07, 0.13, 0.88), 18, 14))
	_caption.mouse_filter = MOUSE_FILTER_IGNORE
	_caption.visible = false
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", -2)
	_caption.add_child(lines)
	_caption_name.add_theme_font_size_override("font_size", 20)
	_caption_text.add_theme_font_size_override("font_size", 26)
	_caption_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_caption_name)
	lines.add_child(_caption_text)
	add_child(_caption)
	_pause_button.text = "Pauze"
	_pause_button.focus_mode = FOCUS_NONE
	_style_button(_pause_button, 20)
	_pause_button.pressed.connect(show_pause)
	add_child(_pause_button)
	_curtain.color = Color("241221")
	_curtain.set_anchors_preset(PRESET_FULL_RECT)
	_curtain.mouse_filter = MOUSE_FILTER_IGNORE
	_curtain.modulate.a = 0.0
	add_child(_curtain)
	_menu.add_theme_stylebox_override("panel", _box(Color(0.14, 0.07, 0.13, 0.93), 28, 26))
	_menu_box.add_theme_constant_override("separation", 10)
	_menu.add_child(_menu_box)
	add_child(_menu)


func _make_label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.14, 0.07, 0.13, 0.9))
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _box(color: Color, radius: int, padding: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(padding)
	return b


func _style_button(b: Button, font_size: int) -> void:
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_stylebox_override("normal", _box(Color("4a2a45"), 16, 12))
	b.add_theme_stylebox_override("hover", _box(Color("6b3d62"), 16, 12))
	b.add_theme_stylebox_override("pressed", _box(Color("ff7a2f"), 16, 12))
	var focus := _box(Color("ff7a2f"), 16, 12)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_color_override("font_focus_color", Color.WHITE)


func _refresh_touch() -> void:
	_touch.visible = _touch_seen and running
	_pause_button.visible = running


func _layout() -> void:
	var window := get_tree().root
	_portrait = window.size.y > window.size.x
	var base := Vector2i(720, 1280) if _portrait else Vector2i(1280, 720)
	if window.content_scale_size != base:
		window.content_scale_size = base
	var full := Vector2(window.size) / minf(float(window.size.x) / base.x, float(window.size.y) / base.y)
	var halves: Array[Rect2] = []
	if _portrait:
		var h := full.y / 2
		halves = [Rect2(0, 0, full.x, h - 3), Rect2(0, h + 3, full.x, h - 3)]
		_seam.position = Vector2(0, h - 3)
		_seam.size = Vector2(full.x, 6)
	else:
		var w := full.x / 2
		halves = [Rect2(0, 0, w - 3, full.y), Rect2(w + 3, 0, w - 3, full.y)]
		_seam.position = Vector2(w - 3, 0)
		_seam.size = Vector2(6, full.y)
	# Draw at window resolution, but never more than phones can handle.
	var density := minf(window.size.y / full.y, (900.0 if _touch_seen else 1200.0) / full.y)
	for i in 2:
		_viewports[i].size = Vector2i(halves[i].size * density)
		_views[i].position = halves[i].position
		_views[i].size = halves[i].size
		_names[i].position = halves[i].position + Vector2(18, 8)
		_names[i].size = Vector2(halves[i].size.x - 36, 36)
		_prompts[i].position = halves[i].position + Vector2(0, halves[i].size.y * (0.62 if _portrait else 0.68))
		_prompts[i].size = Vector2(halves[i].size.x, 40)
	_gauge.size = Vector2(16, 200)
	_gauge.position = Vector2(full.x - 40, full.y / 2 - 230) if _portrait else Vector2(full.x / 2 - 8, full.y / 2 - 60)
	var band := minf(full.x - 40, 760)
	_goal.position = Vector2(0, 46 if _portrait else 10)
	_goal.size = Vector2(full.x, 30)
	_caption.position = Vector2((full.x - band) / 2, 82 if _portrait else 44)
	_caption.size = Vector2(band, 0)
	_caption.custom_minimum_size = Vector2(band, 0)
	# Side by side, the right name sits next to the pause button: the goal is in the middle.
	_names[1].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _portrait else HORIZONTAL_ALIGNMENT_RIGHT
	if not _portrait:
		_names[1].size.x -= 100
	_pause_button.reset_size()
	_pause_button.position = Vector2(full.x - _pause_button.size.x - 12, 8)
	if hub.solo:
		_touch.layout([Rect2(Vector2.ZERO, full)] as Array[Rect2], true)
	else:
		_touch.layout(halves, false)
	_refresh_touch()
	_place_menu.call_deferred(full)


func _place_menu(full: Vector2) -> void:
	_menu.custom_minimum_size = Vector2(minf(full.x - 40, 680), 0)
	await get_tree().process_frame # Wrapped text knows its height a frame later.
	_menu.reset_size()
	_menu.position = (full - _menu.size) / 2


# --- Menus -----------------------------------------------------------------

func _open_menu(title: String, text: String, buttons: Array) -> void:
	for child in _menu_box.get_children():
		_menu_box.remove_child(child)
		child.queue_free()
	var head := Label.new()
	head.text = title
	head.add_theme_font_size_override("font_size", 44)
	head.add_theme_color_override("font_color", Color("ffb03c"))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_box.add_child(head)
	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 400
	body.add_theme_font_size_override("font_size", 21)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_box.add_child(body)
	var first: Button = null
	for entry in buttons:
		var b := Button.new()
		b.text = entry[0]
		_style_button(b, 26)
		b.pressed.connect(entry[1])
		_menu_box.add_child(b)
		if first == null:
			first = b
	_set_running(false)
	first.grab_focus()
	_layout()


func show_title() -> void:
	var places := ["de kussensprong", "de stroomkring"]
	hub.solo = false
	_open_menu("De vloer is lava", _controls_text(), [
		["Samen spelen", func() -> void: start(_first_stage)],
		["Alleen, als %s" % Cast.NAMES[0], func() -> void: start(_first_stage, 0)],
		["Alleen, als %s" % Cast.NAMES[1], func() -> void: start(_first_stage, 1)],
		["Begin bij: %s" % places[_first_stage], func() -> void:
			_first_stage = 1 - _first_stage
			show_title()
			_menu_box.get_child(-1).grab_focus()],
	])


func _controls_text() -> String:
	var knocking := "\nKlop een keer om te wijzen, twee keer om %s te roepen." % Cast.NAMES[1 - hub.active] if hub.solo else ""
	if _touch_seen and Input.get_connected_joypads().is_empty():
		return "%s raapt op, gooit en plakt.\n%s maakt trampolines." % [Cast.NAMES[0], Cast.NAMES[1]] + knocking
	return ("%s: WASD of ZQSD, spatie springt, E doet, F klopt.\n%s: pijltjes, Enter springt, P doet, O klopt.\n" \
		+ "Controller: A springt, X doet, B klopt.") % [Cast.NAMES[0], Cast.NAMES[1]] + knocking


func show_pause() -> void:
	var buttons := [["Verder", _set_running.bind(true)]]
	if hub.solo:
		buttons.append(["Tweede speler wordt %s" % Cast.NAMES[1 - hub.active], set_alone.bind(-1)])
		buttons.append(["Verder als %s" % Cast.NAMES[1 - hub.active], set_alone.bind(1 - hub.active)])
	else:
		buttons.append(["Computer speelt %s" % Cast.NAMES[1], set_alone.bind(0)])
		buttons.append(["Computer speelt %s" % Cast.NAMES[0], set_alone.bind(1)])
		if Input.get_connected_joypads().size() > 0:
			buttons.append(["Controllers wisselen", func() -> void:
				hub.swap_pads = not hub.swap_pads
				_set_running(true)])
	buttons.append(["Dit stuk opnieuw", func() -> void:
		load_stage(stage_index)
		_set_running(true)])
	buttons.append(["Naar het begin", _to_title])
	_open_menu("Pauze", _controls_text(), buttons)


func _to_title() -> void:
	hub.solo = false
	load_stage(0)
	show_title()


func show_end() -> void:
	var minutes := int(_play_time) / 60
	_open_menu("Iedereen is over!", "Jullie deden er %d min %02d over en vielen samen %d keer in de lava.\nHier stopt het prototype." % [
		minutes, int(_play_time) % 60, _burns], [
		["Nog eens", func() -> void: start(0, hub.active if hub.solo else -1)],
		["Naar het begin", _to_title],
	])
