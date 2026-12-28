class_name TouchPlayControls
extends Control

signal pause_requested

const LABELS: Array[String] = ["◀", "▶", "▲", "▼", "Run", "Jump", "Spin", "Ⅱ"]
const GLYPHS: Array[String] = ["", "", "", "", "B", "A", "BR", ""]
const PAUSE: int = 7
const SOURCE_BASE: int = 1000
const DIR_VECTORS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
const LATIN_FONT: Font = preload("res://assets/fonts/MARIOMAKER.otf")
const CJK_FONT: Font = preload("res://assets/fonts/fontcjk.ttf")
const PAD_FILL: Color = Color(0.09, 0.09, 0.11, 0.62)
const PAD_ACTIVE: Color = Color(0.20, 0.17, 0.08, 0.84)
const PAD_EDGE: Color = Color(1.0, 1.0, 1.0, 0.92)
const PAD_EDGE_ACTIVE: Color = Color(1.0, 0.82, 0.25, 1.0)
const KEY_FILL: Color = Color(0.97, 0.97, 0.97, 0.97)
const KEY_PRESSED: Color = Color(1.0, 0.83, 0.25, 0.98)
const KEY_EDGE: Color = Color(0.08, 0.08, 0.1, 0.95)
const KEY_INK: Color = Color(0.07, 0.07, 0.09, 1.0)
const CREATE_FILL: Color = Color(0.05, 0.05, 0.06, 0.92)
const CREATE_PRESSED: Color = Color(0.18, 0.18, 0.2, 0.96)
const MENU_FILL: Color = Color("#f2c21a")
const MENU_PRESSED: Color = Color("#dfae12")

var _buttons: Array[_TouchButton] = []
var _contacts: Dictionary[int, int] = {}
var _menu_rect: Rect2 = Rect2()
var _menu_pressed: bool = false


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


func button_caption(index: int) -> String:
	if index < 0 or index >= _buttons.size():
		return ""
	return _buttons[index].caption


func _layout() -> void:
	if _buttons.is_empty():
		return
	var height: float = maxf(size.y, 1.0)
	var pad: float = roundf(clampf(height * 0.132, 44.0, 104.0))
	var pad_h: float = roundf(pad * 0.82)
	var pad_dx: float = roundf(pad * 0.80)
	var pad_dy: float = roundf(pad * 0.56)
	var margin_left: float = roundf(height * 0.045)
	var margin_bottom: float = roundf(height * 0.145)
	var center_x: float = margin_left + pad_dx + pad * 0.5
	var center_y: float = size.y - margin_bottom - pad * 0.5 - pad_dy
	var centers: Array[Vector2] = [
		Vector2(center_x - pad_dx, center_y),
		Vector2(center_x + pad_dx, center_y),
		Vector2(center_x, center_y - pad_dy),
		Vector2(center_x, center_y + pad_dy),
	]
	for index: int in 4:
		_buttons[index].size = Vector2(pad, pad_h)
		_buttons[index].position = centers[index] - _buttons[index].size * 0.5
	var key_d: float = roundf(clampf(height * 0.118, 40.0, 96.0))
	var key_r: float = key_d * 0.5
	var right_edge: float = size.x - roundf(height * 0.045)
	var bottom_edge: float = size.y - roundf(height * 0.05)
	var br: Vector2 = Vector2(right_edge - key_r, bottom_edge - key_r)
	var b: Vector2 = Vector2(br.x - key_d * 0.94, br.y)
	var a: Vector2 = Vector2(br.x, br.y - key_d * 0.92)
	var key_positions: Array[Vector2] = [b, a, br]
	for index: int in 3:
		_buttons[4 + index].size = Vector2(key_d, key_d)
		_buttons[4 + index].position = key_positions[index] - Vector2(key_r, key_r)
	var create_size: Vector2 = Vector2(roundf(height * 0.185), roundf(height * 0.090))
	_buttons[PAUSE].size = create_size
	_buttons[PAUSE].position = Vector2(roundf(height * 0.035), size.y - roundf(height * 0.03) - create_size.y)
	var menu_d: float = roundf(clampf(height * 0.105, 36.0, 80.0))
	_menu_rect = Rect2(Vector2(size.x - roundf(height * 0.045) - menu_d, roundf(height * 0.045)), Vector2(menu_d, menu_d))
	queue_redraw()


func _draw() -> void:
	if _menu_rect.size.x <= 0.0:
		return
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = MENU_PRESSED if _menu_pressed else MENU_FILL
	style.border_color = Color(0.08, 0.07, 0.05, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(int(roundf(_menu_rect.size.x * 0.22)))
	style.anti_aliasing = true
	draw_style_box(style, _menu_rect)
	var bar_w: float = _menu_rect.size.x * 0.56
	var bar_h: float = maxf(2.0, _menu_rect.size.y * 0.085)
	var center_x: float = _menu_rect.get_center().x
	for row: int in 3:
		var y: float = _menu_rect.position.y + _menu_rect.size.y * (0.30 + 0.20 * float(row)) - bar_h * 0.5
		draw_rect(Rect2(center_x - bar_w * 0.5, y, bar_w, bar_h), Color(1.0, 1.0, 1.0, 0.98))


func _press(event: InputEvent, action: int) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_buttons[action].accept_event()
		if action == PAUSE:
			_buttons[PAUSE].pressed_visual = true
			pause_requested.emit()
		else:
			_contacts[event.index] = action
			GM.set_virtual_key_state(SOURCE_BASE + event.index, _key(action), true)
			_sync_pressed_visuals()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _menu_hit_rect().has_point(event.position):
				_menu_pressed = true
				queue_redraw()
				pause_requested.emit()
				get_viewport().set_input_as_handled()
				return
		elif _menu_pressed:
			_menu_pressed = false
			queue_redraw()
		if not event.pressed:
			if _buttons.size() > PAUSE and _buttons[PAUSE].pressed_visual:
				_buttons[PAUSE].pressed_visual = false
			if _contacts.has(event.index):
				_release(event.index)
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _contacts.has(event.index):
		var next_action: int = _hit_button(event.position)
		var previous: int = _contacts[event.index]
		if previous != next_action:
			_contacts[event.index] = next_action
			GM.set_virtual_key_state(SOURCE_BASE + event.index, _key(next_action), next_action >= 0)
			_sync_pressed_visuals()
		get_viewport().set_input_as_handled()


func _menu_hit_rect() -> Rect2:
	return Rect2(global_position + _menu_rect.position, _menu_rect.size)


func _hit_button(point: Vector2) -> int:
	for index: int in range(PAUSE):
		if _buttons[index].get_global_rect().has_point(point):
			return index
	return -1


func _key(action: int) -> int:
	var keys: Array[float] = [
		G.config.key_left, G.config.key_right, G.config.key_up, G.config.key_down,
		G.config.key_run, G.config.key_jump, G.config.key_spin_jump,
	]
	return int(keys[action]) if action >= 0 else 0


func _release(finger: int) -> void:
	GM.set_virtual_key_state(SOURCE_BASE + finger, 0, false)
	_contacts.erase(finger)
	_sync_pressed_visuals()


func _sync_pressed_visuals() -> void:
	for index: int in _buttons.size():
		if index == PAUSE:
			continue
		var active: bool = false
		for finger: int in _contacts:
			if _contacts[finger] == index:
				active = true
				break
		_buttons[index].pressed_visual = active


func _clear_when_hidden() -> void:
	if not is_visible_in_tree():
		for finger: int in _contacts.keys():
			_release(finger)
		if _buttons.size() > PAUSE:
			_buttons[PAUSE].pressed_visual = false
		_menu_pressed = false
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		for finger: int in _contacts.keys():
			_release(finger)
		if _buttons.size() > PAUSE:
			_buttons[PAUSE].pressed_visual = false
		_menu_pressed = false
		queue_redraw()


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
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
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
		elif kind >= 4 and kind < 7:
			_draw_key()
		elif kind == PAUSE:
			_draw_create()

	func _draw_pad() -> void:
		var side: float = minf(size.x, size.y)
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = PAD_ACTIVE if pressed_visual else PAD_FILL
		box.border_color = PAD_EDGE_ACTIVE if pressed_visual else PAD_EDGE
		box.set_border_width_all(3)
		box.set_corner_radius_all(int(roundf(side * 0.22)))
		box.anti_aliasing = true
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		var center: Vector2 = size * 0.5
		var tip: float = side * 0.21
		var perp: Vector2 = Vector2(-dir_vector.y, dir_vector.x)
		var shift: Vector2 = -dir_vector * (side * 0.02)
		var points: PackedVector2Array = PackedVector2Array([
			center + shift + dir_vector * tip,
			center + shift - dir_vector * (tip * 0.72) + perp * (tip * 0.86),
			center + shift - dir_vector * (tip * 0.72) - perp * (tip * 0.86),
		])
		draw_colored_polygon(points, PAD_EDGE_ACTIVE if pressed_visual else Color(1.0, 1.0, 1.0, 0.97))

	func _draw_key() -> void:
		var center: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.5
		draw_circle(center + Vector2(0.0, radius * 0.08), radius * 1.01, Color(0.0, 0.0, 0.0, 0.32))
		draw_circle(center, radius, KEY_PRESSED if pressed_visual else KEY_FILL)
		draw_arc(center, radius - 1.5, 0.0, TAU, 48, KEY_EDGE, 3.0, true)
		var glyph: String = caption
		var font: Font = LATIN_FONT
		var glyph_size: int = int(roundf(radius * (0.98 if glyph.length() > 1 else 1.42)))
		var glyph_w: float = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size).x
		var glyph_shift: float = font.get_ascent(glyph_size) - font.get_descent(glyph_size)
		var baseline_y: float = center.y + glyph_shift * 0.5
		var glyph_origin: Vector2 = Vector2(center.x - glyph_w * 0.5, baseline_y)
		draw_string(font, glyph_origin, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size, KEY_INK)

	func _draw_create() -> void:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = CREATE_PRESSED if pressed_visual else CREATE_FILL
		box.border_color = Color(1.0, 1.0, 1.0, 0.22)
		box.set_border_width_all(2)
		box.set_corner_radius_all(int(roundf(size.y * 0.22)))
		box.anti_aliasing = true
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		var bar_w: float = maxf(3.0, size.y * 0.11)
		var bar_h: float = size.y * 0.40
		var icon_x: float = size.x * 0.15
		var icon_y: float = (size.y - bar_h) * 0.5
		draw_rect(Rect2(icon_x, icon_y, bar_w, bar_h), Color(1.0, 1.0, 1.0, 0.96))
		draw_rect(Rect2(icon_x + bar_w * 2.2, icon_y, bar_w, bar_h), Color(1.0, 1.0, 1.0, 0.96))
		var label: String = _create_label()
		var is_cjk: bool = label.unicode_at(0) > 127
		var font: Font = CJK_FONT if is_cjk else LATIN_FONT
		var font_size: int = int(roundf(size.y * (0.70 if is_cjk else 0.42)))
		var text_w: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var text_span: float = size.x - icon_x - bar_w * 3.2 - text_w
		var text_x: float = icon_x + bar_w * 3.2 + maxf(0.0, text_span * 0.5 - size.x * 0.05)
		var font_shift: float = font.get_ascent(font_size) - font.get_descent(font_size)
		var baseline_y: float = size.y * 0.5 + font_shift * 0.5
		var label_pos: Vector2 = Vector2(text_x, baseline_y)
		draw_string(font, label_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1.0, 1.0, 1.0, 0.97))

	func _create_label() -> String:
		return Locale.tr_key(&"touch.create")
