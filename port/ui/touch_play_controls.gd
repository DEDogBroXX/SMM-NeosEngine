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
const PAUSE_ICON_SIZE: float = 16.0

## 1:1 SMM:WE 3.6.0 原版 Android 虚拟按键矩形（obj_persistent Other_12 / Other_13
## 的 virtual_key_add 参数，单位为 384×216 逻辑像素；原版运行时乘 s=filter+1）。
## 顺序与 LABELS 对齐：0..3 方向，4=BR 冲刺锁，5=A 跳，6=AL 旋转跳，7=暂停，8=B 抓/投。
const ORIGINAL_KEYS: Array[Rect2] = [
	Rect2(-6.0, 138.0, 48.0, 32.0),   # ◀   mobile_keys[2]
	Rect2(59.0, 138.0, 48.0, 32.0),   # ▶   mobile_keys[3]
	Rect2(34.0, 102.0, 32.0, 48.0),   # ▲   mobile_keys[0]
	Rect2(34.0, 158.0, 32.0, 48.0),   # ▼   mobile_keys[1]
	Rect2(318.0, 118.0, 32.0, 32.0),  # BR  mobile_keys[8]
	Rect2(300.0, 158.0, 32.0, 32.0),  # A   mobile_keys[4]
	Rect2(340.0, 176.0, 32.0, 32.0),  # AL  mobile_keys[5]
	Rect2(184.0, 193.0, 16.0, 16.0),  # P   mobile_keys[7]
	Rect2(337.0, 35.0, 36.0, 51.0),   # B   mobile_keys[6]
]

## 原版 SM4J 画风对应的虚拟按键矩形（obj_persistent Other_12 / Other_13 的 sm4j_style 分支）。
const SM4J_KEYS: Array[Rect2] = [
	Rect2(-34.0, 144.0, 64.0, 32.0),  # ◀
	Rect2(66.0, 144.0, 64.0, 32.0),   # ▶
	Rect2(32.0, 80.0, 32.0, 64.0),    # ▲
	Rect2(32.0, 178.0, 32.0, 64.0),   # ▼
	Rect2(320.0, 94.0, 64.0, 64.0),   # BR
	Rect2(320.0, 158.0, 64.0, 64.0),  # A
	Rect2(320.0, 30.0, 64.0, 64.0),   # AL
	Rect2(336.0, 0.0, 32.0, 32.0),    # P
	Rect2(256.0, 158.0, 64.0, 64.0),  # B
]

const HOLD_IDLE: Color = Color(0.12, 0.12, 0.16, 0.28)
const HOLD_ACTIVE: Color = Color(0.95, 0.95, 1.0, 0.45)
const RING_IDLE: Color = Color(1.0, 1.0, 1.0, 0.55)
const RING_ACTIVE: Color = Color(1.0, 1.0, 1.0, 0.95)
const GLYPH_IDLE: Color = Color(1.0, 1.0, 1.0, 0.72)
const GLYPH_ACTIVE: Color = Color(0.08, 0.08, 0.10, 1.0)

var _buttons: Array[_TouchButton] = []
var _contacts: Dictionary[int, int] = {}
var _last_sm4j_style: float = -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	_last_sm4j_style = G.sm4j_style
	resized.connect(_layout)
	visibility_changed.connect(_clear_when_hidden)
	_layout()


func _process(_delta: float) -> void:
	if _last_sm4j_style != G.sm4j_style:
		_last_sm4j_style = G.sm4j_style
		_layout()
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
	var base_w: float = G.gw if G.gw > 0.0 else 384.0
	var base_h: float = G.gh if G.gh > 0.0 else 216.0
	var scale_x: float = maxf(size.x, 1.0) / base_w
	var scale_y: float = maxf(size.y, 1.0) / base_h
	var rects: Array[Rect2] = SM4J_KEYS if G.sm4j_style == 1.0 else ORIGINAL_KEYS
	for index: int in rects.size():
		var r: Rect2 = rects[index]
		_buttons[index].position = Vector2(r.position.x * scale_x, r.position.y * scale_y)
		_buttons[index].size = Vector2(r.size.x * scale_x, r.size.y * scale_y)
		_buttons[index].queue_redraw()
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
	var caption: String = "":
		set(value):
			if caption != value:
				caption = value
				queue_redraw()
	var kind: int = -1:
		set(value):
			if kind != value:
				kind = value
				queue_redraw()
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
		if kind == PAUSE:
			_draw_pause()
		elif kind >= 0 and kind < 4:
			_draw_pad()
		elif (kind >= 4 and kind < 7) or kind == GRAB:
			_draw_key()

	func _draw_pad() -> void:
		_draw_frame()
		var center: Vector2 = size * 0.5
		var dir: Vector2 = dir_vector
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var wing: float = minf(size.x, size.y) * 0.22
		var back: Vector2 = center - dir * (wing * 0.10)
		var points: PackedVector2Array = PackedVector2Array([
			back - dir * wing * 0.45 + perp * wing,
			back + dir * wing * 0.65,
			back - dir * wing * 0.45 - perp * wing,
		])
		draw_polyline(points, RING_ACTIVE if pressed_visual else RING_IDLE, maxf(1.5, wing * 0.24), true)

	func _draw_key() -> void:
		_draw_frame()
		var center: Vector2 = size * 0.5
		var glyph: String = caption
		var font: Font = LATIN_FONT
		var glyph_size: int = maxi(6, int(roundf(minf(size.x, size.y) * (0.44 if glyph.length() > 1 else 0.60))))
		var glyph_w: float = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size).x
		var glyph_shift: float = font.get_ascent(glyph_size) - font.get_descent(glyph_size)
		draw_string(
			font, Vector2(center.x - glyph_w * 0.5, center.y + glyph_shift * 0.5),
			glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size,
			GLYPH_ACTIVE if pressed_visual else GLYPH_IDLE
		)

	func _draw_frame() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		draw_rect(r, HOLD_ACTIVE if pressed_visual else HOLD_IDLE)
		var border: float = clampf(minf(size.x, size.y) * 0.06, 1.0, 3.0)
		draw_rect(Rect2(r.position, Vector2(r.size.x, border)), RING_ACTIVE if pressed_visual else RING_IDLE)
		draw_rect(Rect2(r.position, Vector2(border, r.size.y)), RING_ACTIVE if pressed_visual else RING_IDLE)
		var bottom: Rect2 = Rect2(Vector2(r.position.x, r.end.y - border), Vector2(r.size.x, border))
		var right_edge: Rect2 = Rect2(Vector2(r.end.x - border, r.position.y), Vector2(border, r.size.y))
		var edge_color: Color = RING_ACTIVE if pressed_visual else RING_IDLE
		draw_rect(bottom, edge_color)
		draw_rect(right_edge, edge_color)

	func _draw_pause() -> void:
		var frame: int = 1 if pressed_visual else 0
		draw_texture_rect_region(
			PAUSE_SHEET,
			Rect2(Vector2.ZERO, size),
			Rect2(frame * PAUSE_ICON_SIZE, 0.0, PAUSE_ICON_SIZE, PAUSE_ICON_SIZE)
		)
