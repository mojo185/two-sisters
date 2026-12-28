class_name TouchControls
extends Control
## On-screen stick and buttons: one set per half, or one full-width set in
## solo mode.


class Zone:
	var player := 0
	var rect := Rect2()
	var stick := Vector2.ZERO
	var act_held := false
	var stick_finger := -1
	var act_finger := -1
	var origin := Vector2.ZERO
	var buttons := {} # name -> [center, radius]
	var act_label := ""


var zones: Array[Zone] = []
var hub: InputHub


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func layout(rects: Array[Rect2], solo: bool) -> void:
	zones.clear()
	for i in rects.size():
		var z := Zone.new()
		z.player = i
		z.rect = rects[i]
		var corner := z.rect.end
		z.buttons = {
			"jump": [corner - Vector2(105, 105), 72.0],
			"act": [corner - Vector2(255, 85), 62.0],
			"knock": [corner - Vector2(85, 240), 44.0],
		}
		if solo:
			z.buttons["switch"] = [corner - Vector2(215, 235), 50.0]
		z.origin = _home(z)
		zones.append(z)
	queue_redraw()


func _home(z: Zone) -> Vector2:
	return Vector2(z.rect.position.x + 130, z.rect.end.y - 130)


func _input(event: InputEvent) -> void:
	if not visible or not hub.enabled:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
		queue_redraw()
	elif event is InputEventScreenDrag:
		for z in zones:
			if z.stick_finger == event.index:
				z.stick = ((event.position - z.origin) / 80.0).limit_length(1.0)
				queue_redraw()


func release_all() -> void:
	for z in zones:
		z.stick = Vector2.ZERO
		z.stick_finger = -1
		z.act_finger = -1
		z.act_held = false
		z.origin = _home(z)
	queue_redraw()


func _press(finger: int, at: Vector2) -> void:
	for z in zones:
		if not z.rect.has_point(at):
			continue
		var who := hub.active if hub.solo else z.player
		for b in z.buttons:
			if at.distance_to(z.buttons[b][0]) < z.buttons[b][1] * 1.15:
				hub.last_device[who] = "touch"
				if b == "switch":
					hub.switch_sister()
				else:
					hub.press(who, b)
				if b == "act":
					z.act_finger = finger
					z.act_held = true
				return
		if at.x < z.rect.get_center().x and at.y > z.rect.position.y + z.rect.size.y * 0.25:
			z.stick_finger = finger
			z.origin = at
			z.stick = Vector2.ZERO
		return


func _release(finger: int) -> void:
	for z in zones:
		if z.stick_finger == finger:
			z.stick_finger = -1
			z.stick = Vector2.ZERO
			z.origin = _home(z)
		if z.act_finger == finger:
			z.act_finger = -1
			z.act_held = false


func set_act_label(zone_index: int, text: String) -> void:
	if zone_index < zones.size() and zones[zone_index].act_label != text:
		zones[zone_index].act_label = text
		queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	for z in zones:
		var tint: Color = Cast.COLORS[hub.active if hub.solo else z.player]
		draw_circle(z.origin, 84, Color(0, 0, 0, 0.25))
		draw_arc(z.origin, 84, 0, TAU, 48, Color(1, 1, 1, 0.45), 3, true)
		draw_circle(z.origin + z.stick * 55, 38, Color(tint, 0.85))
		for b in z.buttons:
			var c: Vector2 = z.buttons[b][0]
			var r: float = z.buttons[b][1]
			var text: String = {"jump": "Spring", "knock": "Klop", "switch": "Wissel", "act": z.act_label}[b]
			var strong: bool = b == "jump" or b == "switch" or (b == "act" and text != "")
			draw_circle(c, r, Color(tint, 0.8) if strong else Color(0, 0, 0, 0.25))
			draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.6), 3, true)
			var fs := 24 if r > 50 else 20
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if w > r * 1.8:
				fs = int(fs * r * 1.8 / w)
				w = r * 1.8
			draw_string(font, c + Vector2(-w / 2, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
