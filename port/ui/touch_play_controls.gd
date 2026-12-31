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

## 1:1 SMM:WE 3.6.0 原版圆形虚拟按键中心（384×216 逻辑像素）。
## 方向键取 obj_persistent Other_12 默认 virtual_key_add 矩形中心，动作键取
## obj_persistent Other_13 sm4j_style 分支的 virtual_key_add 矩形中心，与实机截图一致。
const ORIGINAL_CENTERS: Array[Vector2] = [
	Vector2(18.0, 154.0),   # ◀
	Vector2(83.0, 154.0),   # ▶
	Vector2(50.0, 126.0),   # ▲
	Vector2(50.0, 182.0),   # ▼
	Vector2(288.0, 190.0),  # BR 冲刺锁
	Vector2(352.0, 190.0),  # A 跳跃
	Vector2(352.0, 62.0),   # AL 旋转跳
	Vector2(352.0, 16.0),   # P 暂停
	Vector2(352.0, 126.0),  # B 抓/投
]

const BUTTON_DIAMETER: float = 32.0
const SPRITE_ALPHA: float = 0.2

## 原版 spr_key*_sm4j 精灵条带中的 32×32 圆形帧（[未按下, 按下]）。
const BUTTON_TEXTURES: Array[Texture2D] = [
	preload("res://assets/sprites/spr_keyleft_sm4j.png"),
	preload("res://assets/sprites/spr_keyright_sm4j.png"),
	preload("res://assets/sprites/spr_keyup_sm4j.png"),
	preload("res://assets/sprites/spr_keydown_sm4j.png"),
	preload("res://assets/sprites/spr_key_br_sm4j.png"),
	preload("res://assets/sprites/spr_key_a_sm4j.png"),
	preload("res://assets/sprites/spr_key_al_sm4j.png"),
	preload("res://assets/sprites/spr_key_p_sm4j.png"),
	preload("res://assets/sprites/spr_keyu_b_sm4j.png"),
]
const BUTTON_FRAMES: Array[Rect2i] = [
	Rect2i(32, 0, 32, 32), Rect2i(96, 0, 32, 32),    # ◀
	Rect2i(0, 0, 32, 32), Rect2i(64, 0, 32, 32),     # ▶
	Rect2i(0, 32, 32, 32), Rect2i(32, 32, 32, 32),   # ▲
	Rect2i(0, 0, 32, 32), Rect2i(32, 0, 32, 32),     # ▼
	Rect2i(16, 16, 32, 32), Rect2i(80, 16, 32, 32),  # BR
	Rect2i(16, 16, 32, 32), Rect2i(80, 16, 32, 32),  # A
	Rect2i(16, 16, 32, 32), Rect2i(80, 16, 32, 32),  # AL
	Rect2i(0, 0, 32, 32), Rect2i(32, 0, 32, 32),     # P
	Rect2i(16, 16, 32, 32), Rect2i(80, 16, 32, 32),  # B
]

## 多人对战中右上角由 HUD 网络徽章占用，P 键需要让位隐藏。
var pause_button_hidden: bool = false:
	set(value):
		if pause_button_hidden != value:
			pause_button_hidden = value
			_layout()
var _buttons: Array[_TouchButton] = []
var _contacts: Dictionary[int, int] = {}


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
	var base_w: float = G.gw if G.gw > 0.0 else 384.0
	var base_h: float = G.gh if G.gh > 0.0 else 216.0
	var scale_x: float = maxf(size.x, 1.0) / base_w
	var scale_y: float = maxf(size.y, 1.0) / base_h
	var w: float = BUTTON_DIAMETER * scale_x
	var h: float = BUTTON_DIAMETER * scale_y
	for index: int in ORIGINAL_CENTERS.size():
		var center: Vector2 = ORIGINAL_CENTERS[index]
		_buttons[index].size = Vector2(w, h)
		_buttons[index].position = Vector2(center.x * scale_x - w * 0.5, center.y * scale_y - h * 0.5)
		if index == PAUSE and pause_button_hidden:
			_buttons[index].visible = false
			_buttons[index].position = Vector2(size.x + 64.0, size.y + 64.0)
		else:
			_buttons[index].visible = true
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
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
		if kind < 0 or kind >= BUTTON_TEXTURES.size():
			return
		var frame: int = 1 if pressed_visual else 0
		var src: Rect2i = BUTTON_FRAMES[kind * 2 + frame]
		draw_texture_rect_region(
			BUTTON_TEXTURES[kind],
			Rect2(Vector2.ZERO, size),
			Rect2(src),
			Color(1.0, 1.0, 1.0, SPRITE_ALPHA)
		)
