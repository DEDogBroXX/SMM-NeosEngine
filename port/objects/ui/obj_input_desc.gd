extends GMObject

var can_write: float = 0.0
var TX: float = 0.0
var TY: float = 0.0
var texto = null
var new_texto = null
var active: float = 0.0
var wrap: float = 0.0
var c_title: float = 0.0
var text_temp = null
var _touch_input: LineEdit
var _touch_raw: String = ""


# from objects/obj_input_desc/Create_0.gml
func _create() -> void:
	can_write = 1.0
	TX = 344.0
	TY = 21.0
	texto = ""
	new_texto = ""
	active = 0.0
	GM.keyboard_string = ""
	image_speed = 0.0
	wrap = 0.0
	c_title = GM.make_colour_rgb(89.0, 15.0, 16.0)
	if OS.has_feature("android"):
		_create_touch_input()


# from objects/obj_input_desc/Destroy_0.gml
func _destroy() -> void:
	GM.keyboard_string = ""


func _cleanup() -> void:
	if _touch_input != null:
		_touch_input.release_focus()
		DisplayServer.virtual_keyboard_hide()
		_touch_input.hide()


func _create_touch_input() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	_touch_input = LineEdit.new()
	var style: StyleBoxEmpty = StyleBoxEmpty.new()
	style.content_margin_left = 32.0
	style.content_margin_right = 24.0
	for state: String in ["normal", "focus"]:
		_touch_input.add_theme_stylebox_override(state, style)
	var text_color: Color = Color(89.0 / 255.0, 15.0 / 255.0, 16.0 / 255.0)
	_touch_input.add_theme_color_override("font_color", text_color)
	_touch_input.add_theme_color_override("caret_color", text_color)
	_touch_input.add_theme_font_size_override("font_size", 14)
	_touch_input.text = _touch_raw
	_touch_input.text_changed.connect(_touch_text_changed)
	_touch_input.text_submitted.connect(func(_text: String) -> void: _touch_input.release_focus())
	layer.add_child(_touch_input)
	_touch_input.size = Vector2(TX - 26.0, TY)
	get_viewport().size_changed.connect(_position_touch_input)
	_position_touch_input()


func _position_touch_input() -> void:
	if _touch_input == null:
		return
	var camera: int = GM.view_get_camera(0)
	var camera_position: Vector2 = Vector2(GM.camera_get_view_x(camera), GM.camera_get_view_y(camera))
	var camera_size: Vector2 = Vector2(GM.camera_get_view_width(camera), GM.camera_get_view_height(camera))
	_touch_input.scale = GM.output_rect().size / camera_size
	_touch_input.position = GM.output_rect().position + (Vector2(x, y) - camera_position) * _touch_input.scale


func _touch_text_changed(text: String) -> void:
	var raw: String = text.replace("#", "").replace("\n", "")
	var max_length: int = 90 if raw.length() > 48 else 91
	if raw.length() > max_length:
		var caret: int = clampi(
			_touch_input.caret_column - (text.length() - _touch_raw.length()), 0, _touch_raw.length()
		)
		_touch_input.text = _touch_raw
		_touch_input.caret_column = caret
		return
	_touch_raw = raw
	if raw != text:
		var prefix: String = text.left(_touch_input.caret_column).replace("#", "").replace("\n", "")
		_touch_input.text = raw
		_touch_input.caret_column = prefix.length()
	new_texto = raw.substr(0, 48) + "\n" + raw.substr(48) if raw.length() > 48 else raw
	G.desc = new_texto


# from objects/obj_input_desc/Step_0.gml
func _step() -> void:
	var buff
	if _touch_input != null:
		_position_touch_input()
		G.desc = new_texto
		return
	if float(GM.instance_prop(A.obj_persistent, &"modo_android", 0.0)) == 0.0:
		if can_write == 1.0 and GM.instance_exists(A.obj_window_alert):
			if GM.string_length(GM.string_hash_to_newline(new_texto)) <= 91.0 or GM.keyboard_check(GM.vk_backspace):
				buff = GM.string_replace_all(GM.keyboard_string, "#", "")
				new_texto = buff
			else:
				GM.keyboard_string = new_texto
		if GM.mouse_check_button_pressed(GM.mb_left):
			if GM.mouse_x >= x and GM.mouse_x <= (x + (TX - 26.0)) and GM.mouse_y >= y and GM.mouse_y <= (y + TY):
				var _with_target2 = A.obj_input
				var _other1: GMObject = GM.other
				GM.other = self
				for inst in GM.with_list(_with_target2):
					inst.can_write = 0.0
				GM.other = _other1
				can_write = 1.0
				GM.keyboard_string = new_texto
			else:
				can_write = 0.0
		if GM.string_length(GM.string_hash_to_newline(new_texto)) == 48.0 and wrap == 0.0:
			GM.keyboard_string += "\n"
			wrap = 1.0
		elif GM.string_length(GM.string_hash_to_newline(new_texto)) == 48.0 and wrap == 1.0:
			wrap = 0.0
	G.desc = new_texto


# from objects/obj_input_desc/Draw_0.gml
func _gm_draw() -> void:
	draw_self()
	GM.draw_set_font(G.font_google)
	GM.draw_set_color(c_title)
	if _touch_input == null:
		GM.draw_text((x + 32.0), (y + 3.0), GM.string_hash_to_newline(new_texto))
	GM.draw_text((x + 320.0), (y + 20.0), GM.string(GM.string_hash_to_newline(GM.string_length(new_texto))) + GM.string("/92"))


# from objects/obj_input_desc/Mouse_4.gml
func _mouse_4() -> void:
	pass  # Android native input is excluded; desktop uses the in-game text field.
