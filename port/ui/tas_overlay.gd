class_name TasOverlay
extends CanvasLayer
## TAS HUD：状态、帧计数、按键显示与消息提示，含桌面快捷键。
##
## 快捷键：F5 存快照 / F8 读快照 / F9 暂停·继续·逐帧 / F10 录制 / F11 播放 /
## F12 打开 TAS 工具面板。触屏设备从暂停菜单进入 TAS 面板。

const SLOT_KEY: int = 0

var _status: Label
var _keys: Label
var _actor: Label
var _toast: Label
var _toast_until_ms: int = 0
var _corner: VBoxContainer


func _ready() -> void:
	layer = 24
	var root: Control = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# 状态块不再挤在左上角 HUD 里，放到画面内并放大（触屏可读）。
	_corner = VBoxContainer.new()
	_corner.position = _status_block_pos()
	_corner.add_theme_constant_override("separation", 4)
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_corner)
	_status = _hud_label()
	_keys = _hud_label()
	_actor = _hud_label()
	_corner.add_child(_status)
	_corner.add_child(_keys)
	_corner.add_child(_actor)
	_toast = _hud_label()
	_toast.position = Vector2(8.0, 60.0)
	root.add_child(_toast)
	GM.tas.message.connect(_on_message)


## 状态块位置：画面左侧偏下（约 10% 宽、36% 高处），随分辨率自适应。
func _status_block_pos() -> Vector2:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	return Vector2(vp.x * 0.10, vp.y * 0.36)


## 马里奥状态大字标签（比普通 HUD 大一号，带描边保证亮暗背景都可读）。
static func _hud_label() -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _process(_delta: float) -> void:
	_corner.position = _status_block_pos()
	var tas: TasManager = GM.tas
	var active: bool = tas.mode != TasManager.Mode.IDLE or tas.has_state(SLOT_KEY)
	_status.visible = active
	_keys.visible = active and tas.show_input_display
	_actor.visible = active and tas.show_input_display
	if active:
		var status: String = tas.status_text()
		if tas.has_state(SLOT_KEY):
			status += "  [快照%d]" % SLOT_KEY
		_status.text = "TAS " + status
		_keys.text = tas.held_key_names()
		_actor.text = _actor_status_text()
	if _toast.visible and Time.get_ticks_msec() > _toast_until_ms:
		_toast.hide()


## 马里奥状态检测：动作（当前精灵）、水平速度、垂直速度与坐标。
func _actor_status_text() -> String:
	var presentation: PresentationController = GM.runtime._presentation
	var actor: GMObject = presentation.tracked_actor
	if actor == null or not is_instance_valid(actor):
		return Locale.tr_key(&"tas.actor_none")
	var action: String = Locale.tr_key(&"tas.actor_action_none")
	if actor.sprite_index >= 0 and actor.sprite_index < GM.sprites.size():
		var sprite_name: String = str(GM.sprites[actor.sprite_index].name)
		if not sprite_name.is_empty():
			action = sprite_name
	return Locale.tr_key(&"tas.actor_status") % [action, actor.hspeed, actor.vspeed, actor.x, actor.y]


func _on_message(text: String) -> void:
	_toast.text = text
	_toast.show()
	_toast_until_ms = Time.get_ticks_msec() + 2600


func _unhandled_input(event: InputEvent) -> void:
	var tas: TasManager = GM.tas
	if not tas.hotkeys_enabled or NativeUI.is_modal_open():
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var tas_active: bool = tas.mode != TasManager.Mode.IDLE or not tas.frames.is_empty()
	match event.keycode:
		KEY_F5:
			tas.save_state(SLOT_KEY)
			get_viewport().set_input_as_handled()
		KEY_F8:
			tas.load_state(SLOT_KEY)
			get_viewport().set_input_as_handled()
		KEY_F9:
			if tas.mode == TasManager.Mode.PLAY_PAUSE or not GM.auto_tick:
				if tas.mode == TasManager.Mode.PLAY_PAUSE:
					tas.step_frame()
				else:
					tas.toggle_pause()
					tas.step_frame()
			else:
				tas.toggle_pause()
			get_viewport().set_input_as_handled()
		KEY_F10:
			tas.toggle_record()
			get_viewport().set_input_as_handled()
		KEY_F11:
			if tas_active:
				tas.toggle_play()
			get_viewport().set_input_as_handled()
		KEY_F12:
			_open_panel()
			get_viewport().set_input_as_handled()


func _open_panel() -> void:
	NativeUI.show_tas()
