class_name TouchPlayControls
extends Control

signal pause_requested

const LABELS: Array[String] = ["◀", "▶", "▲", "▼", "Run", "Jump", "Spin", "Ⅱ", "B"]
const GLYPHS: Array[String] = ["", "", "", "", "BR", "A", "AL", "", "B"]
const RUN_LOCK: int = 4
const PAUSE: int = 7
const GRAB: int = 8
const SOURCE_BASE: int = 1000
const DIR_VECTORS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
const LATIN_FONT: Font = preload("res://assets/fonts/MARIOMAKER.otf")
const PAUSE_SHEET: Texture2D = preload("res://assets/sprites/spr_nkey_pause.png")
const PAUSE_REF_HEIGHT: float = 216.0
const PAUSE_ICON_SIZE: float = 16.0
const PAUSE_DRAW_SIZE: float = 32.0
const PAUSE_MARGIN: float = 0.045
const RING_IDLE: Color = Color(1.0, 1.0, 1.0, 0.42)
const RING_ACTIVE: Color = Color(1.0, 1.0, 1.0, 0.95)
const GLYPH_IDLE: Color = Color(1.0, 1.0, 1.0, 0.55)
const GLYPH_ACTIVE: Color = Color(1.0, 1.0, 1.0, 1.0)
const HOLD_IDLE: Color = Color(1.0, 1.0, 1.0, 0.05)
const HOLD_ACTIVE: Color = Color(1.0, 1.0, 1.0, 0.22)

var _buttons: Array[_TouchButton] = []
var _contacts: Dictionary[int, int] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for index: int in LABELS.size():
		var button: _TouchButton = _TouchButton.new()
		button.text = LABELS[index]
		button.caption = GLYPHS[index]
		button.kind = index
		button.focus_mode = Control.FOCUS_NONE
		if index < DIR_VECTORS.size():
			button.dir_vector = DIR_VECTORS[index]
		button.gui_input.connect(_press.bind(index))
		add_child(button)
		_buttons.append(button)
	resized.connect(_layout)
	visibility_changed.connect(_clear_when_hidden)
	_layout()


func _process(_delta: float) -> void:
	if _buttons.size() > RUN_LOCK:
		var latched: bool = G.key_br == 1.0
		if _buttons[RUN_LOCK].pressed_visual != latched:
			_buttons[RUN_LOCK].pressed_visual = latched


func button_caption(index: int) -> String:
	if index < 0 or index >= _buttons.size():
		return ""
	return _buttons[index].caption


func _layout() -> void:
	if _buttons.is_empty():
		return
	var height: float = maxf(size.y, 1.0)
	var diameter: float = roundf(clampf(height * 0.142, 48.0, 110.0))
	var radius: float = diameter * 0.5
	var arm: float = roundf(diameter * 0.98)
	var center_x: float = roundf(radius + height * 0.085 + arm)
	var center_y: float = roundf(size.y - height * 0.095 - radius - arm)
	var centers: Array[Vector2] = [
		Vector2(center_x - arm, center_y),
		Vector2(center_x + arm, center_y),
		Vector2(center_x, center_y - arm),
		Vector2(center_x, center_y + arm),
	]
	for index: int in 4:
		_buttons[index].size = Vector2(diameter, diameter)
		_buttons[index].position = centers[index] - Vector2(radius, radius)
	var right_x: float = size.x - roundf(height * 0.045) - radius
	var bottom_y: float = size.y - roundf(height * 0.035) - radius
	var spacing: float = roundf(diameter * 1.38)
	var key_centers: Array[Vector2] = [
		Vector2(right_x, bottom_y - spacing),
		Vector2(right_x, bottom_y),
		Vector2(right_x, bottom_y - spacing * 2.0),
	]
	for index: int in 3:
		_buttons[4 + index].size = Vector2(diameter, diameter)
		_buttons[4 + index].position = key_centers[index] - Vector2(radius, radius)
	var grab_center: Vector2 = Vector2(right_x - spacing, bottom_y)
	_buttons[GRAB].size = Vector2(diameter, diameter)
	_buttons[GRAB].position = grab_center - Vector2(radius, radius)
	var pause_size: float = clampf(roundf(height * PAUSE_DRAW_SIZE / PAUSE_REF_HEIGHT), 44.0, 120.0)
	_buttons[PAUSE].size = Vector2(pause_size, pause_size)
	_buttons[PAUSE].position = Vector2(
		roundf(size.x * 0.5 - pause_size * 0.5),
		roundf(size.y - height * PAUSE_MARGIN - pause_size)
	)
	queue_redraw()


func _press(event: InputEvent, action: int) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_buttons[action].accept_event()
		if action == PAUSE:
			_buttons[PAUSE].pressed_visual = true
			pause_requested.emit()
		elif action == RUN_LOCK:
			G.key_br = 0.0 if G.key_br == 1.0 else 1.0
			_sync_pressed_visuals()
		else:
			_contacts[event.index] = action
			GM.set_virtual_key_state(SOURCE_BASE + event.index, _key(action), true)
			_sync_pressed_visuals()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if not event.pressed:
			if _buttons.size() > PAUSE and _buttons[PAUSE].pressed_visual:
				_buttons[PAUSE].pressed_visual = false
			if _contacts.has(event.index):
				_release(event.index)
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _contacts.has(event.index):
		var next_action: int = _hit_button(event.position)
		if next_action == RUN_LOCK or next_action == PAUSE:
			next_action = -1
		var previous: int = _contacts[event.index]
		if previous != next_action:
			_contacts[event.index] = next_action
			GM.set_virtual_key_state(SOURCE_BASE + event.index, _key(next_action), next_action >= 0)
			_sync_pressed_visuals()
		get_viewport().set_input_as_handled()


func _hit_button(point: Vector2) -> int:
	for index: int in _buttons.size():
		if index == PAUSE:
			continue
		if _buttons[index].get_global_rect().has_point(point):
			return index
	return -1


func _key(action: int) -> int:
	var keys: Array[float] = [
		G.config.key_left, G.config.key_right, G.config.key_up, G.config.key_down,
		G.config.key_run, G.config.key_jump, G.config.key_spin_jump,
	]
	if action == GRAB:
		return int(G.config.key_run)
	if action == RUN_LOCK:
		return 0
	return int(keys[action]) if action >= 0 and action < keys.size() else 0


func _release(finger: int) -> void:
	GM.set_virtual_key_state(SOURCE_BASE + finger, 0, false)
	_contacts.erase(finger)
	_sync_pressed_visuals()


func _sync_pressed_visuals() -> void:
	for index: int in _buttons.size():
		if index == PAUSE or index == RUN_LOCK:
			continue
		var active: bool = false
		for finger: int in _contacts:
			if _contacts[finger] == index:
				active = true
				break
		_buttons[index].pressed_visual = active
	if _buttons.size() > RUN_LOCK:
		_buttons[RUN_LOCK].pressed_visual = G.key_br == 1.0


func _clear_when_hidden() -> void:
	if not is_visible_in_tree():
		for finger: int in _contacts.keys():
			_release(finger)
		if _buttons.size() > PAUSE:
			_buttons[PAUSE].pressed_visual = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		for finger: int in _contacts.keys():
			_release(finger)
		if _buttons.size() > PAUSE:
			_buttons[PAUSE].pressed_visual = false


class _TouchButton extends Button:
	var caption: String = ""
	var kind: int = -1
	var dir_vector: Vector2 = Vector2.ZERO:
		set(value):
			if dir_vector != value:
				dir_vector = value
				queue_redraw()
	var pressed_visual: bool = false:
		set(value):
			if pressed_visual != value:
				pressed_visual = value
				queue_redraw()

	func _ready() -> void:
		texture_filter = (
			CanvasItem.TEXTURE_FILTER_NEAREST if kind == PAUSE
			else CanvasItem.TEXTURE_FILTER_LINEAR
		)
		clip_contents = false
		var empty: StyleBoxEmpty = StyleBoxEmpty.new()
		for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(state, empty)
		var transparent: Color = Color(0.0, 0.0, 0.0, 0.0)
		for color_name: String in [
			"font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color",
		]:
			add_theme_color_override(color_name, transparent)

	func _draw() -> void:
		if kind >= 0 and kind < 4:
			_draw_pad()
		elif (kind >= 4 and kind < 7) or kind == GRAB:
			_draw_key()
		elif kind == PAUSE:
			_draw_pause()

	func _draw_pad() -> void:
		var center: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.5 - 1.0
		draw_circle(center, radius, HOLD_ACTIVE if pressed_visual else HOLD_IDLE)
		draw_arc(center, radius, 0.0, TAU, 48, RING_ACTIVE if pressed_visual else RING_IDLE, 2.5, true)
		var dir: Vector2 = dir_vector
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var wing: float = radius * 0.34
		var back: Vector2 = center - dir * (radius * 0.10)
		var points: PackedVector2Array = PackedVector2Array([
			back - dir * wing * 0.45 + perp * wing,
			back + dir * wing * 0.65,
			back - dir * wing * 0.45 - perp * wing,
		])
		draw_polyline(points, GLYPH_ACTIVE if pressed_visual else GLYPH_IDLE, maxf(2.0, radius * 0.115), true)

	func _draw_key() -> void:
		var center: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.5 - 1.0
		draw_circle(center, radius, HOLD_ACTIVE if pressed_visual else HOLD_IDLE)
		draw_arc(center, radius, 0.0, TAU, 56, RING_ACTIVE if pressed_visual else RING_IDLE, 2.5, true)
		var glyph: String = caption
		var font: Font = LATIN_FONT
		var glyph_size: int = int(roundf(radius * (1.02 if glyph.length() > 1 else 1.42)))
		var glyph_w: float = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size).x
		var glyph_shift: float = font.get_ascent(glyph_size) - font.get_descent(glyph_size)
		var glyph_origin: Vector2 = Vector2(center.x - glyph_w * 0.5, center.y + glyph_shift * 0.5)
		draw_string(
			font, glyph_origin, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size,
			GLYPH_ACTIVE if pressed_visual else GLYPH_IDLE
		)

	func _draw_pause() -> void:
		var frame: int = 1 if pressed_visual else 0
		draw_texture_rect_region(
			PAUSE_SHEET,
			Rect2(Vector2.ZERO, size),
			Rect2(frame * PAUSE_ICON_SIZE, 0.0, PAUSE_ICON_SIZE, PAUSE_ICON_SIZE)
		)
