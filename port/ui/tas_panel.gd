class_name TasPanel
extends NativePanel
## TAS 工具面板：只保留回放调速、逐帧回放、TAS 文件导入导出与虚拟手柄入口。
## 存档/回档、录制/播放、时间轴编辑等完整功能都在虚拟手柄（TasInputPanel）里。

var _status: Label
var _file_rows: VBoxContainer
var _name_edit: LineEdit
var _speed_label: Label


func preferred_panel_size(available: Vector2) -> Vector2:
	return Vector2(minf(560.0, available.x - 24.0), minf(420.0, available.y - 24.0))


func _ready() -> void:
	super._ready()
	localize_text(&"tas.title", heading("").set_text)
	var form: VBoxContainer = scrolling_form()
	_status = _label()
	form.add_child(_status)

	_add_input_button(form)
	_add_step_button(form)
	_add_speed_buttons(form)
	_add_file_section(form)

	var close: Button = action(form, "", func() -> void: dismissed.emit())
	close.name = "TasClose"
	localize_text(&"tas.close", close.set_text)
	GM.tas.state_changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	if GM.tas.state_changed.is_connected(_refresh):
		GM.tas.state_changed.disconnect(_refresh)


func _add_input_button(form: VBoxContainer) -> void:
	var row: HBoxContainer = _row(form)
	var button: Button = action(row, "", _open_tas_input, true)
	button.name = "TasInput"
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	localize_text(&"tas.input_open", button.set_text)


## 打开手动输入（虚拟手柄）浮窗：先建立手动录制会话，再收起本面板。
func _open_tas_input() -> void:
	var err: String = GM.tas.start_manual_input()
	if not err.is_empty():
		_refresh()
		return
	dismissed.emit()
	NativeUI.show_tas_input()


## 回放逐帧：暂停回放并推进一帧（完整录制/播放控制移入虚拟手柄）。
func _add_step_button(form: VBoxContainer) -> void:
	var row: HBoxContainer = _row(form)
	var step: Button = action(row, "", _on_step)
	step.name = "TasStep"
	step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	localize_text(&"tas.step", step.set_text)


func _add_speed_buttons(form: VBoxContainer) -> void:
	var row: HBoxContainer = _row(form)
	var down: Button = action(row, "", func() -> void: GM.tas.speed_down())
	down.name = "TasSpeedDown"
	down.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	localize_text(&"tas.speed_down", down.set_text)
	_speed_label = _label("1.000x")
	_speed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_speed_label)
	var up: Button = action(row, "", func() -> void: GM.tas.speed_up())
	up.name = "TasSpeedUp"
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	localize_text(&"tas.speed_up", up.set_text)


func _add_file_section(form: VBoxContainer) -> void:
	var export_row: HBoxContainer = _row(form)
	var label: Label = _label()
	localize_text(&"tas.export", label.set_text)
	export_row.add_child(label)
	_name_edit = LineEdit.new()
	_name_edit.custom_minimum_size = Vector2(160, 40)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	localize_text(&"tas.name_placeholder", _name_edit.set_placeholder)
	export_row.add_child(_name_edit)
	var export: Button = action(export_row, "", _on_export)
	export.name = "TasExport"
	localize_text(&"tas.export", export.set_text)
	# 底部显式导入入口：TAS 目录里没有文件时也始终可见。
	var import_row: HBoxContainer = _row(form)
	var import: Button = action(import_row, "", func() -> void: _add_file_rows())
	import.name = "TasImportFile"
	import.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	localize_text(&"tas.import_file", import.set_text)
	var files_label: Label = _label()
	localize_text(&"tas.files", files_label.set_text)
	form.add_child(files_label)
	_file_rows = VBoxContainer.new()
	_file_rows.add_theme_constant_override("separation", 4)
	form.add_child(_file_rows)


func _add_file_rows() -> void:
	for child: Node in _file_rows.get_children():
		child.queue_free()
	for filename: String in GM.tas.list_tas_files():
		var row: HBoxContainer = _row(_file_rows)
		var name_label: Label = _label(filename, 14)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var import: Button = action(row, "", func() -> void: GM.tas.import_tas(filename))
		import.name = "TasImport_" + filename
		localize_text(&"tas.import", import.set_text)
		var delete: Button = action(row, "", func() -> void:
			GM.tas.delete_tas_file(filename)
			_add_file_rows()
		)
		delete.name = "TasDelete_" + filename
		localize_text(&"tas.delete", delete.set_text)


## 面板底色是奶油色，默认 Label 字体颜色接近白色会看不清；统一用深红标题色。
func _label(text: String = "", font_size: int = 15) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", HdUiFonts.MAROON)
	label.add_theme_font_override("font", HdUiFonts.for_locale())
	return label


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	return row


func _on_step() -> void:
	GM.tas.step_frame()


func _on_export() -> void:
	GM.tas.export_tas(_name_edit.text)
	_add_file_rows()


func _refresh() -> void:
	var tas: TasManager = GM.tas
	var state: String = Locale.tr_key(&"tas.status_idle")
	match tas.mode:
		TasManager.Mode.RECORD:
			state = Locale.tr_key(&"tas.status_recording") % tas.frames.size()
		TasManager.Mode.PLAY:
			state = Locale.tr_key(&"tas.status_playing") % [tas.playback_index, tas.frames.size()]
		TasManager.Mode.PLAY_PAUSE:
			state = Locale.tr_key(&"tas.status_paused") % [tas.playback_index, tas.frames.size()]
	if not GM.auto_tick:
		state += " · " + Locale.tr_key(&"tas.frame_step_mode")
	if not tas.last_error.is_empty():
		state += " · " + tas.last_error
	_status.text = state
	_speed_label.text = Locale.tr_key(&"tas.speed_display") % tas.speed
