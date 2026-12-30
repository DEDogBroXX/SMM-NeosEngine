class_name HdEnduranceHud
extends CanvasLayer
## Compact heads-up display and result panel for the Mario Endurance Challenge.

signal retry_requested
signal exit_requested

var _bar: PanelContainer
var _title_label: Label
var _stage_label: Label
var _lives_label: Label
var _time_label: Label
var _result: PanelContainer
var _result_label: Label
var _retry_btn: Button
var _exit_btn: Button


func _ready() -> void:
	layer = 120
	_build()


func _build() -> void:
	_bar = PanelContainer.new()
	_bar.name = "EnduranceBar"
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("panel", HdSmm1Style.panel_style(16, HdSmm1Style.PAPER))
	add_child(_bar)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_bar.add_child(row)
	_title_label = _make_label("EnduranceTitle", HdSmm1Style.RED_DARK)
	row.add_child(_title_label)
	_stage_label = _make_label("EnduranceStage", HdSmm1Style.TEXT_DARK)
	row.add_child(_stage_label)
	_lives_label = _make_label("EnduranceLives", HdSmm1Style.RED_DARK)
	row.add_child(_lives_label)
	_time_label = _make_label("EnduranceTime", HdSmm1Style.BLUE_DARK)
	row.add_child(_time_label)

	_result = PanelContainer.new()
	_result.name = "EnduranceResult"
	_result.add_theme_stylebox_override("panel", HdSmm1Style.panel_style(24, HdSmm1Style.PAPER_TINT))
	_result.hide()
	add_child(_result)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	_result.add_child(column)
	_result_label = Label.new()
	_result_label.name = "EnduranceResultLabel"
	_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_label.add_theme_color_override("font_color", HdSmm1Style.TEXT_DARK)
	column.add_child(_result_label)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	column.add_child(buttons)
	_retry_btn = Button.new()
	_retry_btn.name = "EnduranceRetryButton"
	_retry_btn.focus_mode = Control.FOCUS_NONE
	_retry_btn.pressed.connect(func() -> void: retry_requested.emit())
	buttons.add_child(_retry_btn)
	_exit_btn = Button.new()
	_exit_btn.name = "EnduranceExitButton"
	_exit_btn.focus_mode = Control.FOCUS_NONE
	_exit_btn.pressed.connect(func() -> void: exit_requested.emit())
	buttons.add_child(_exit_btn)
	HdSmm1Style.style_tree(_bar)
	HdSmm1Style.style_tree(_result)
	_layout()


func _make_label(node_name: String, color: Color) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.add_theme_color_override("font_color", color)
	return label


func refresh(info: Dictionary) -> void:
	_title_label.text = Locale.tr_key(&"endurance.hud_title")
	_stage_label.text = Locale.tr_key(&"endurance.hud_stage") % [int(info.get("stage", 1)), int(info.get("total", 1))]
	_lives_label.text = Locale.tr_key(&"endurance.hud_lives") % int(info.get("lives", 0))
	var time_ms: int = int(info.get("time_ms", 0))
	var seconds: int = time_ms / 1000
	_time_label.text = Locale.tr_key(&"endurance.hud_time") % ("%d:%02d" % [seconds / 60, seconds % 60])
	_layout()


func show_result(summary: Dictionary) -> void:
	var cleared: bool = bool(summary.get("cleared", false))
	var text: String = Locale.tr_key(&"endurance.result_cleared") if cleared else Locale.tr_key(&"endurance.result_failed")
	_result_label.text = text % [int(summary.get("cleared_count", 0)), int(summary.get("total_count", 0))]
	if bool(summary.get("uploaded", false)):
		_result_label.text += "\n" + Locale.tr_key(&"endurance.result_saved")
	else:
		_result_label.text += "\n" + Locale.tr_key(&"endurance.result_local")
	_retry_btn.text = Locale.tr_key(&"endurance.result_retry")
	_exit_btn.text = Locale.tr_key(&"endurance.result_exit")
	_result.show()
	_layout()


func hide_result() -> void:
	_result.hide()


func set_bar_visible(visible_now: bool) -> void:
	_bar.visible = visible_now
	if not visible_now:
		_result.hide()


func _layout() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(768.0, 432.0)
	var font_size: int = maxi(12, int(round(view.y * 0.036)))
	for label: Label in [_title_label, _stage_label, _lives_label, _time_label]:
		label.add_theme_font_size_override("font_size", font_size)
	_bar.reset_size()
	_bar.position = Vector2((view.x - _bar.size.x) * 0.5, view.y * 0.03)
	_result_label.add_theme_font_size_override("font_size", maxi(14, int(round(view.y * 0.05))))
	for button: Button in [_retry_btn, _exit_btn]:
		button.add_theme_font_size_override("font_size", font_size)
	_result.reset_size()
	_result.position = (view - _result.size) * 0.5
