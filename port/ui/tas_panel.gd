class_name TasPanel
extends NativePanel
## TAS 工具面板：录制/回放/逐帧、快照槽位、速度、时间轴编辑与 TAS 文件导入导出。

const SLOT_COUNT: int = TasManager.SLOT_COUNT

var _status: Label
var _file_rows: VBoxContainer
var _name_edit: LineEdit
var _speed_label: Label


func preferred_panel_size(available: Vector2) -> Vector2:
	return Vector2(minf(560.0, available.x - 24.0), minf(540.0, available.y - 24.0))


func _ready() -> void:
	super._ready()
	localize_text(&"tas.title", heading("").set_text)
	var form: VBoxContainer = scrolling_form()
	_status = _label()
	form.add_child(_status)

	_add_quick_state_buttons(form)
	_add_slot_buttons(form)
	_add_input_button(form)
	_add_mode_buttons(form)
	_add_speed_buttons(form)
	_add_edit_buttons(form)
	_add_file_section(form)

	var toggle_keys: Button = action(form, "", _toggle_input_display)
	toggle_keys.name = "TasToggleKeys"
	localize_text(&"tas.input_display", toggle_keys.set_text)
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


## 顶部快捷快照行：模拟器风格的“存档 / 回档”。
func _add_quick_state_buttons(form: VBoxContainer) -> void:
	var row: HBoxContainer = _row(form)
	var save: Button = action(row, "", func() -> void: GM.tas.quick_save())
	save.name = "TasQuickSave"
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	localize_text(&"tas.quick_save", save.set_text)
	var load: Button = action(row, "", func() -> void: GM.tas.quick_load())
	load.name = "TasQuickLoad"
	load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	localize_text(&"tas.quick_load", load.set_text)


func _add_mode_buttons(form: VBoxContainer) -> void:
	var row: HBoxContainer = _row(form)
	var rec: Button = action(row, "", _on_record)
	rec.name = "TasRecord"
	localize_text(&"tas.record", rec.set_text)
	var play: Button = action(row, "", _on_play)
	play.name = "TasPlay"
	localize_text(&"tas.play", play.set_text)
	var pause: Button = action(row, "", _on_pause)
	pause.name = "TasPause"
	localize_text(&"tas.pause", pause.set_text)
	var step: Button = action(row, "", _on_step)
	step.name = "TasStep"
	localize_text(&"tas.step", step.set_text)
	var stop: Button = action(row, "", _on_stop)
	stop.name = "TasStop"
	localize_text(&"tas.stop", stop.set_text)


func _add_speed_buttons(form: VBoxContainer) -> void:
	var row: HBoxContainer = _row(form)
	_speed_label = _label("1.000x")
	_speed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_speed_label)
	var down: Button = action(row, "", func() -> void: GM.tas.speed_down())
	down.name = "TasSpeedDown"
	localize_text(&"tas.speed_down", down.set_text)
	var reset: Button = action(row, "", func() -> void: GM.tas.reset_speed())
	reset.name = "TasSpeedReset"
	localize_text(&"tas.speed_reset", reset.set_text)
	var up: Button = action(row, "", func() -> void: GM.tas.speed_up())
	up.name = "TasSpeedUp"
	localize_text(&"tas.speed_up", up.set_text)


func _add_slot_buttons(form: VBoxContainer) -> void:
	var save_row: HBoxContainer = _row(form)
	var save_label: Label = _label()
	localize_text(&"tas.save", save_label.set_text)
	save_row.add_child(save_label)
	for slot: int in SLOT_COUNT:
		var button: Button = Button.new()
		button.text = str(slot)
		button.custom_minimum_size = Vector2(34, 34)
		button.pressed.connect(func() -> void: GM.tas.save_state(slot))
		save_row.add_child(button)
	var load_row: HBoxContainer = _row(form)
	var load_label: Label = _label()
	localize_text(&"tas.load", load_label.set_text)
	load_row.add_child(load_label)
	for slot: int in SLOT_COUNT:
		var button: Button = Button.new()
		button.text = str(slot)
		button.custom_minimum_size = Vector2(34, 34)
		button.pressed.connect(func() -> void: GM.tas.load_state(slot))
		load_row.add_child(button)


func _add_edit_buttons(form: VBoxContainer) -> void:
	var row: HBoxContainer = _row(form)
	var label: Label = _label()
	localize_text(&"tas.edit", label.set_text)
	row.add_child(label)
	var del: Button = action(row, "", func() -> void:
		GM.tas.delete_frames(maxi(GM.tas.frame_count() - 10, 0), 10)
	)
	del.name = "TasDelLast10"
	localize_text(&"tas.del_last10", del.set_text)
	var truncate: Button = action(row, "", func() -> void:
		GM.tas.truncate_frames(GM.tas.frame_count() / 2)
	)
	truncate.name = "TasTruncate"
	localize_text(&"tas.truncate", truncate.set_text)
	var insert: Button = action(row, "", func() -> void:
		GM.tas.insert_blank(GM.tas.playback_index, 10)
	)
	insert.name = "TasInsertBlank"
	localize_text(&"tas.insert_blank", insert.set_text)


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


func _on_record() -> void:
	GM.tas.toggle_record()
	_add_file_rows()


func _on_play() -> void:
	GM.tas.toggle_play()


func _on_pause() -> void:
	GM.tas.toggle_pause()


func _on_step() -> void:
	GM.tas.step_frame()


func _on_stop() -> void:
	GM.tas.stop_all()


func _on_export() -> void:
	GM.tas.export_tas(_name_edit.text)
	_add_file_rows()


func _toggle_input_display() -> void:
	GM.tas.show_input_display = not GM.tas.show_input_display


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
