class_name TasInputPanel
extends Control
## Mupen TAS Input 风格的虚拟手柄窗口：勾选按键后逐帧步进，步进即注入并录制。
## 集成 TAS 工具面板的全部功能：存档/回档槽位、录制/播放/暂停/停止/逐帧、
## 回放调速、时间轴编辑与 TAS 文件导入导出。非模态浮窗，可拖动标题栏移动。

signal closed

const DIR_TEXTS: Array[String] = ["←", "→", "↑", "↓"]
const KEY_CONFIG_NAMES: Array[String] = [
	"key_left", "key_right", "key_up", "key_down", "key_jump", "key_run", "key_spin_jump",
]
const ACTION_LOCALE_KEYS: Array[StringName] = [
	&"tas.input_act_jump", &"tas.input_act_run", &"tas.input_act_spin",
]
const SLOT_COUNT: int = TasManager.SLOT_COUNT
const BODY_MIN_HEIGHT: float = 300.0

var _window: PanelContainer
var _header: PanelContainer
var _title: Label
var _frame_label: Label
var _legend: Label
var _body_scroll: ScrollContainer
var _body: VBoxContainer
var _exit_button: Button
var _step_one: Button
var _step_ten: Button
var _run_button: Button
var _clear_button: Button
var _import_button: Button
var _auto_button: Button
var _auto_manual_button: Button
var _rng_edit: LineEdit
var _rng_apply: Button
var _speed_label: Label
var _name_edit: LineEdit
var _export_button: Button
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
	# 正文放进可滚动容器：功能多窗口高，小屏上也能全部够到。
	_body_scroll = ScrollContainer.new()
	_body_scroll.name = "TasInputBodyScroll"
	_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body_scroll.custom_minimum_size = Vector2(0.0, BODY_MIN_HEIGHT)
	_body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_body_scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 6)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_scroll.add_child(_body)
	_build_key_row(_body)
	_build_action_row(_body)
	_build_state_row(_body)
	_build_auto_row(_body)
	_build_auto_manual_row(_body)
	_build_slot_rows(_body)
	_build_mode_row(_body)
	_build_speed_row(_body)
	_build_edit_row(_body)
	_build_export_row(_body)
	_legend = Label.new()
	_legend.add_theme_font_size_override("font_size", 12)
	_legend.add_theme_color_override("font_color", Color("#b9c6da"))
	_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(_legend)
	_build_import_section(_body)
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


## 存档/回档快捷行：模拟器风格的快速快照。
func _build_state_row(parent: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TasQuickStateRow"
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var save: Button = _make_button("", Vector2(0.0, 42.0), false)
	save.name = "TasQuickSave"
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.pressed.connect(func() -> void: GM.tas.quick_save())
	row.add_child(save)
	save.text = Locale.tr_key(&"tas.quick_save")
	var load: Button = _make_button("", Vector2(0.0, 42.0), false)
	load.name = "TasQuickLoad"
	load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load.pressed.connect(func() -> void: GM.tas.quick_load())
	row.add_child(load)
	load.text = Locale.tr_key(&"tas.quick_load")


## 自动播放开关行 + RNG 种子输入行。
func _build_auto_row(parent: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TasAutoRow"
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	_auto_button = _make_button("", Vector2(0.0, 42.0), true)
	_auto_button.name = "TasAutoPlay"
	_auto_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auto_button.toggled.connect(func(on: bool) -> void: GM.tas.set_auto_play(on))
	row.add_child(_auto_button)

	# RNG 种子控制：输入数字种子并应用；清空后应用则恢复随机播种。
	var seed_row: HBoxContainer = HBoxContainer.new()
	seed_row.name = "TasSeedRow"
	seed_row.add_theme_constant_override("separation", 6)
	parent.add_child(seed_row)
	_rng_edit = LineEdit.new()
	_rng_edit.name = "TasRngSeed"
	_rng_edit.custom_minimum_size = Vector2(120, 42)
	_rng_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rng_edit.add_theme_font_size_override("font_size", 15)
	_rng_edit.placeholder_text = Locale.tr_key(&"tas.rng_placeholder")
	_rng_edit.max_length = 10
	seed_row.add_child(_rng_edit)
	_rng_apply = _make_button("", Vector2(96.0, 42.0), false)
	_rng_apply.name = "TasRngApply"
	_rng_apply.pressed.connect(_on_rng_apply)
	seed_row.add_child(_rng_apply)


## 进关自动手柄开关行：进入游玩关卡第一时间启用 TAS 虚拟手柄。
func _build_auto_manual_row(parent: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TasAutoManualRow"
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	_auto_manual_button = _make_button("", Vector2(0.0, 42.0), true)
	_auto_manual_button.name = "TasAutoManual"
	_auto_manual_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auto_manual_button.toggled.connect(func(on: bool) -> void: GM.tas.set_auto_manual(on))
	row.add_child(_auto_manual_button)


## 应用 RNG 种子：输入为空时清除种子（恢复随机）。
func _on_rng_apply() -> void:
	var text: String = _rng_edit.text.strip_edges()
	if text.is_empty():
		GM.tas.clear_rng_seed()
	else:
		if text.is_valid_int():
			GM.tas.set_rng_seed(int(text))
		else:
			GM.tas.clear_rng_seed()
	_refresh()


## 存档槽 0-9 / 回读槽 0-9。
func _build_slot_rows(parent: Control) -> void:
	var save_row: HBoxContainer = HBoxContainer.new()
	save_row.name = "TasSaveSlotRow"
	save_row.add_theme_constant_override("separation", 4)
	parent.add_child(save_row)
	var save_label: Label = _body_label()
	save_label.text = Locale.tr_key(&"tas.save")
	save_row.add_child(save_label)
	for slot: int in SLOT_COUNT:
		save_row.add_child(_slot_button("TasSaveSlot%d" % slot, slot, true))
	var load_row: HBoxContainer = HBoxContainer.new()
	load_row.name = "TasLoadSlotRow"
	load_row.add_theme_constant_override("separation", 4)
	parent.add_child(load_row)
	var load_label: Label = _body_label()
	load_label.text = Locale.tr_key(&"tas.load")
	load_row.add_child(load_label)
	for slot: int in SLOT_COUNT:
		load_row.add_child(_slot_button("TasLoadSlot%d" % slot, slot, false))


func _slot_button(name: String, slot: int, saving: bool) -> Button:
	var button: Button = _make_button(str(slot), Vector2(34, 34), false)
	button.name = name
	if saving:
		button.pressed.connect(func() -> void: GM.tas.save_state(slot))
	else:
		button.pressed.connect(func() -> void: GM.tas.load_state(slot))
	return button


## 录制 / 播放 / 暂停 / 逐帧 / 停止。
func _build_mode_row(parent: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TasModeRow"
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var rec: Button = _make_button("", Vector2(0.0, 42.0), false)
	rec.name = "TasRecord"
	rec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rec.pressed.connect(func() -> void: GM.tas.toggle_record())
	row.add_child(rec)
	rec.text = Locale.tr_key(&"tas.record")
	var play: Button = _make_button("", Vector2(0.0, 42.0), false)
	play.name = "TasPlay"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.pressed.connect(func() -> void: GM.tas.toggle_play())
	row.add_child(play)
	play.text = Locale.tr_key(&"tas.play")
	var pause: Button = _make_button("", Vector2(0.0, 42.0), false)
	pause.name = "TasPause"
	pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause.pressed.connect(func() -> void: GM.tas.toggle_pause())
	row.add_child(pause)
	pause.text = Locale.tr_key(&"tas.pause")
	var step: Button = _make_button("", Vector2(0.0, 42.0), false)
	step.name = "TasStepFrame"
	step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	step.pressed.connect(func() -> void: GM.tas.step_frame())
	row.add_child(step)
	step.text = Locale.tr_key(&"tas.step")
	var stop: Button = _make_button("", Vector2(0.0, 42.0), false)
	stop.name = "TasStop"
	stop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stop.pressed.connect(func() -> void: GM.tas.stop_all())
	row.add_child(stop)
	stop.text = Locale.tr_key(&"tas.stop")


## 回放调速行：减速 / 1x / 速度显示 / 加速。
func _build_speed_row(parent: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TasSpeedRow"
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var down: Button = _make_button("", Vector2(0.0, 42.0), false)
	down.name = "TasSpeedDown"
	down.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	down.pressed.connect(func() -> void: GM.tas.speed_down())
	row.add_child(down)
	down.text = Locale.tr_key(&"tas.speed_down")
	var reset: Button = _make_button("", Vector2(52.0, 42.0), false)
	reset.name = "TasSpeedReset"
	reset.pressed.connect(func() -> void: GM.tas.reset_speed())
	row.add_child(reset)
	reset.text = Locale.tr_key(&"tas.speed_reset")
	_speed_label = _body_label("1.000x")
	_speed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_speed_label)
	var up: Button = _make_button("", Vector2(0.0, 42.0), false)
	up.name = "TasSpeedUp"
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up.pressed.connect(func() -> void: GM.tas.speed_up())
	row.add_child(up)
	up.text = Locale.tr_key(&"tas.speed_up")


## 时间轴编辑行：删末 10 帧 / 截取一半 / 补空白 10 帧。
func _build_edit_row(parent: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TasEditRow"
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var del: Button = _make_button("", Vector2(0.0, 42.0), false)
	del.name = "TasDelLast10"
	del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	del.pressed.connect(func() -> void:
		GM.tas.delete_frames(maxi(GM.tas.frame_count() - 10, 0), 10)
	)
	row.add_child(del)
	del.text = Locale.tr_key(&"tas.del_last10")
	var truncate: Button = _make_button("", Vector2(0.0, 42.0), false)
	truncate.name = "TasTruncate"
	truncate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	truncate.pressed.connect(func() -> void:
		GM.tas.truncate_frames(GM.tas.frame_count() / 2)
	)
	row.add_child(truncate)
	truncate.text = Locale.tr_key(&"tas.truncate")
	var insert: Button = _make_button("", Vector2(0.0, 42.0), false)
	insert.name = "TasInsertBlank"
	insert.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insert.pressed.connect(func() -> void:
		GM.tas.insert_blank(GM.tas.playback_index, 10)
	)
	row.add_child(insert)
	insert.text = Locale.tr_key(&"tas.insert_blank")


## 导出 TAS：文件名输入 + 导出按钮。
func _build_export_row(parent: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TasExportRow"
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var label: Label = _body_label()
	label.text = Locale.tr_key(&"tas.export")
	row.add_child(label)
	_name_edit = LineEdit.new()
	_name_edit.name = "TasNameEdit"
	_name_edit.custom_minimum_size = Vector2(120, 42)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.add_theme_font_size_override("font_size", 15)
	_name_edit.placeholder_text = Locale.tr_key(&"tas.name_placeholder")
	row.add_child(_name_edit)
	_export_button = _make_button("", Vector2(0.0, 42.0), false)
	_export_button.name = "TasExport"
	_export_button.pressed.connect(_on_export)
	row.add_child(_export_button)


func _on_export() -> void:
	GM.tas.export_tas(_name_edit.text)
	_refresh_file_list()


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


func _body_label(text: String = "") -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color("#eef2f8"))
	label.add_theme_font_override("font", HdUiFonts.for_locale())
	return label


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
	if _auto_button != null:
		_auto_button.text = Locale.tr_key(&"tas.auto_play")
		_auto_button.add_theme_font_override("font", font)
	if _auto_manual_button != null:
		_auto_manual_button.text = Locale.tr_key(&"tas.auto_manual")
		_auto_manual_button.add_theme_font_override("font", font)
	if _rng_apply != null:
		_rng_apply.text = Locale.tr_key(&"tas.rng_apply")
		_rng_apply.add_theme_font_override("font", font)
	if _rng_edit != null:
		_rng_edit.placeholder_text = Locale.tr_key(&"tas.rng_placeholder")
	if _name_edit != null:
		_name_edit.placeholder_text = Locale.tr_key(&"tas.name_placeholder")
	if _export_button != null:
		_export_button.text = Locale.tr_key(&"tas.export")
	for button: Button in [_exit_button, _step_one, _step_ten, _run_button, _clear_button, _import_button, _export_button]:
		if button != null:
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
	if _auto_button != null:
		_auto_button.set_pressed_no_signal(tas.auto_play)
	if _auto_manual_button != null:
		_auto_manual_button.set_pressed_no_signal(tas.auto_manual)
	if _rng_edit != null:
		_rng_edit.text = str(GM.tas.rng_seed) if GM.tas.rng_seed_active else ""
		_rng_edit.placeholder_text = Locale.tr_key(&"tas.rng_placeholder")
	if _speed_label != null:
		_speed_label.text = Locale.tr_key(&"tas.speed_display") % tas.speed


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
