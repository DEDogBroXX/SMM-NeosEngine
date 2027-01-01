class_name TasInputPanel
extends Control
## Mupen TAS Input 风格的虚拟手柄窗口：勾选按键后逐帧步进，步进即注入并录制。
## 非模态浮窗，可拖动标题栏移动，不影响关卡的输入注入。

signal closed

const DIR_TEXTS: Array[String] = ["←", "→", "↑", "↓"]
const KEY_CONFIG_NAMES: Array[String] = [
	"key_left", "key_right", "key_up", "key_down", "key_jump", "key_run", "key_spin_jump",
]
const ACTION_LOCALE_KEYS: Array[StringName] = [
	&"tas.input_act_jump", &"tas.input_act_run", &"tas.input_act_spin",
]

var _window: PanelContainer
var _header: PanelContainer
var _title: Label
var _frame_label: Label
var _legend: Label
var _exit_button: Button
var _step_one: Button
var _step_ten: Button
var _run_button: Button
var _clear_button: Button
var _import_button: Button
var _file_box: VBoxContainer
var _key_buttons: Dictionary[int, Button] = {}
var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _placed: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_window()
	GM.tas.state_changed.connect(_refresh)
	G.config.language_changed.connect(_apply_locale)
	_apply_locale()
	_refresh()
	resized.connect(_on_resized)
	_on_resized()


func _exit_tree() -> void:
	if GM.tas.state_changed.is_connected(_refresh):
		GM.tas.state_changed.disconnect(_refresh)
	if G.config.language_changed.is_connected(_apply_locale):
		G.config.language_changed.disconnect(_apply_locale)


func _build_window() -> void:
	_window = PanelContainer.new()
	_window.name = "TasInputWindow"
	_window.mouse_filter = Control.MOUSE_FILTER_STOP
	_window.add_theme_stylebox_override("panel", _flat_style(Color(0.05, 0.08, 0.13, 0.94), Color("#fdcb00"), 12, 10.0))
	add_child(_window)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_window.add_child(column)
	_build_header(column)
	_build_key_row(column)
	_build_action_row(column)
	_legend = Label.new()
	_legend.add_theme_font_size_override("font_size", 12)
	_legend.add_theme_color_override("font_color", Color("#b9c6da"))
	column.add_child(_legend)
	_build_import_section(column)
	_window.reset_size()
	_window.position = Vector2(10.0, 10.0)


func _build_header(parent: Control) -> void:
	_header = PanelContainer.new()
	_header.name = "TasInputHeader"
	_header.add_theme_stylebox_override("panel", _flat_style(Color("#1d2739"), Color("#33415a"), 8, 6.0))
	_header.gui_input.connect(_on_header_gui_input)
	parent.add_child(_header)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_header.add_child(row)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 17)
	_title.add_theme_color_override("font_color", Color("#fdcb00"))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_title)
	_frame_label = Label.new()
	_frame_label.add_theme_font_size_override("font_size", 15)
	_frame_label.add_theme_color_override("font_color", Color("#e6edf7"))
	row.add_child(_frame_label)
	_exit_button = _make_button("", Vector2(84.0, 34.0), false)
	_exit_button.name = "TasInputExit"
	_exit_button.pressed.connect(func() -> void: closed.emit())
	row.add_child(_exit_button)


func _build_key_row(parent: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	for key_id: int in KEY_CONFIG_NAMES.size():
		var button_width: float = 50.0 if key_id < DIR_TEXTS.size() else 68.0
		var button: Button = _make_button("", Vector2(button_width, 50.0), true)
		button.name = "TasKey%d" % key_id
		if key_id < DIR_TEXTS.size():
			# 拉丁标题字体里的箭头字形是空的，方向键统一用带箭头的 CJK 字体。
			button.add_theme_font_size_override("font_size", 22)
		button.pressed.connect(_on_key_pressed.bind(key_id))
		row.add_child(button)
		_key_buttons[key_id] = button


## 底部“导入 TAS 文件”入口：展开 SMM_NE/TAS 里的录像列表。
func _build_import_section(parent: Control) -> void:
	_import_button = _make_button("", Vector2(0.0, 36.0), false)
	_import_button.name = "TasImportFile"
	_import_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_import_button.pressed.connect(_toggle_file_list)
	parent.add_child(_import_button)
	_file_box = VBoxContainer.new()
	_file_box.add_theme_constant_override("separation", 4)
	_file_box.visible = false
	parent.add_child(_file_box)


func _toggle_file_list() -> void:
	_file_box.visible = not _file_box.visible
	if _file_box.visible:
		_refresh_file_list()
		_clamp_window()


func _refresh_file_list() -> void:
	for child: Node in _file_box.get_children():
		child.queue_free()
	for filename: String in GM.tas.list_tas_files():
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_file_box.add_child(row)
		var name_label: Label = Label.new()
		name_label.text = filename
		name_label.add_theme_font_size_override("font_size", 13)
		name_label.add_theme_color_override("font_color", Color("#eef2f8"))
		name_label.add_theme_font_override("font", HdUiFonts.for_locale())
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var import: Button = _make_button(Locale.tr_key(&"tas.import"), Vector2(64.0, 34.0), false)
		import.pressed.connect(func() -> void:
			GM.tas.import_tas(filename)
			_refresh_file_list()
		)
		row.add_child(import)


func _build_action_row(parent: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	_step_one = _make_button("", Vector2(86.0, 42.0), false)
	_step_one.name = "TasStepOne"
	_step_one.pressed.connect(func() -> void: GM.tas.step_manual(1))
	row.add_child(_step_one)
	_step_ten = _make_button("", Vector2(72.0, 42.0), false)
	_step_ten.name = "TasStepTen"
	_step_ten.pressed.connect(func() -> void: GM.tas.step_manual(10))
	row.add_child(_step_ten)
	_run_button = _make_button("", Vector2(0.0, 42.0), false)
	_run_button.name = "TasRun"
	_run_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_run_button.pressed.connect(func() -> void: GM.tas.set_manual_running(not GM.tas.is_manual_running()))
	row.add_child(_run_button)
	_clear_button = _make_button("", Vector2(66.0, 42.0), false)
	_clear_button.name = "TasClear"
	_clear_button.pressed.connect(func() -> void: GM.tas.clear_manual_keys())
	row.add_child(_clear_button)


func _make_button(text: String, min_size: Vector2, toggle: bool) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.toggle_mode = toggle
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", 16)
	_set_font_color(button, "font_color", Color("#eef2f8"))
	_set_font_color(button, "font_hover_color", Color("#ffffff"))
	_set_font_color(button, "font_pressed_color", Color("#1b1b1b"))
	_set_font_color(button, "font_hover_pressed_color", Color("#1b1b1b"))
	_set_font_color(button, "font_focus_color", Color("#eef2f8"))
	_set_font_color(button, "font_disabled_color", Color("#6b7789"))
	button.add_theme_stylebox_override("normal", _flat_style(Color("#2a3345"), Color("#4a5a76"), 8, 4.0))
	button.add_theme_stylebox_override("hover", _flat_style(Color("#36425a"), Color("#6d82a6"), 8, 4.0))
	button.add_theme_stylebox_override("pressed", _flat_style(Color("#fdcb00"), Color("#c89500"), 8, 4.0))
	button.add_theme_stylebox_override("hover_pressed", _flat_style(Color("#ffe047"), Color("#c89500"), 8, 4.0))
	button.add_theme_stylebox_override("disabled", _flat_style(Color("#1c2433"), Color("#2b374b"), 8, 4.0))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button


static func _set_font_color(button: Button, key: String, color: Color) -> void:
	button.add_theme_color_override(key, color)


static func _flat_style(bg: Color, border: Color, radius: int, pad: float) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = pad * 0.6
	style.content_margin_bottom = pad * 0.6
	return style


func _apply_locale() -> void:
	var font: Font = HdUiFonts.for_locale()
	_title.text = Locale.tr_key(&"tas.input_title")
	_legend.text = Locale.tr_key(&"tas.input_hint")
	_title.add_theme_font_override("font", font)
	_frame_label.add_theme_font_override("font", font)
	_legend.add_theme_font_override("font", font)
	_exit_button.text = Locale.tr_key(&"tas.input_exit")
	_step_one.text = Locale.tr_key(&"tas.input_step1")
	_step_ten.text = Locale.tr_key(&"tas.input_step10")
	_clear_button.text = Locale.tr_key(&"tas.input_clear")
	_import_button.text = Locale.tr_key(&"tas.import_file")
	for button: Button in [_exit_button, _step_one, _step_ten, _run_button, _clear_button, _import_button]:
		button.add_theme_font_override("font", font)
	for key_id: int in _key_buttons:
		var key_button: Button = _key_buttons[key_id]
		if key_id < DIR_TEXTS.size():
			key_button.add_theme_font_override("font", HdUiFonts.CJK_FONT)
			key_button.text = DIR_TEXTS[key_id]
		else:
			key_button.add_theme_font_override("font", font)
			key_button.text = Locale.tr_key(ACTION_LOCALE_KEYS[key_id - DIR_TEXTS.size()])
	_refresh()


func _vk(key_id: int) -> int:
	if key_id < 0 or key_id >= KEY_CONFIG_NAMES.size():
		return 0
	return int(G.config.get(KEY_CONFIG_NAMES[key_id]))


func _on_key_pressed(key_id: int) -> void:
	var vk: int = _vk(key_id)
	if vk > 0:
		GM.tas.toggle_manual_key(vk)
	_refresh()


func _refresh() -> void:
	if not is_instance_valid(_frame_label):
		return
	var tas: TasManager = GM.tas
	_frame_label.text = Locale.tr_key(&"tas.input_frames") % tas.frames.size()
	for key_id: int in _key_buttons:
		var button: Button = _key_buttons[key_id]
		var vk: int = _vk(key_id)
		button.disabled = vk <= 0
		button.set_pressed_no_signal(vk > 0 and tas.manual_key(vk))
	_run_button.text = Locale.tr_key(&"tas.pause") if tas.is_manual_running() else Locale.tr_key(&"tas.input_go")
	_clear_button.disabled = tas.manual_keys.is_empty()


func _on_header_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_begin_drag(event.pressed, event)
	elif event is InputEventMouseMotion and _dragging:
		_drag_to(event)
	elif event is InputEventScreenTouch:
		_begin_drag(event.pressed, event)
	elif event is InputEventScreenDrag and _dragging:
		_drag_to(event)


func _begin_drag(pressed: bool, event: InputEvent) -> void:
	_dragging = pressed
	if pressed:
		_drag_offset = _pointer_global(event) - _window.global_position
		_header.accept_event()


func _drag_to(event: InputEvent) -> void:
	_window.global_position = _pointer_global(event) - _drag_offset
	_clamp_window()
	_header.accept_event()


func _pointer_global(event: InputEvent) -> Vector2:
	if event is InputEventMouse:
		return get_global_mouse_position()
	return _header.global_position + event.position


## 首次完成布局时停靠底部居中：避开左侧方向键、右侧跳跃键与顶部 HUD。
func _on_resized() -> void:
	if not _placed and size.x > 0.0:
		_placed = true
		_window.reset_size()
		_window.position = Vector2(
			maxf((size.x - _window.size.x) * 0.5, 0.0),
			maxf(size.y - _window.size.y - 10.0, 0.0),
		)
	_clamp_window()


func _clamp_window() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var max_position: Vector2 = (size - _window.size).max(Vector2.ZERO)
	_window.position = Vector2(
		clampf(_window.position.x, 0.0, max_position.x),
		clampf(_window.position.y, 0.0, max_position.y)
	)
