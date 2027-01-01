extends GMObject

const TOUCH_BANNED_CHARS: Array[String] = [
	"<", ">", ":", "\"", "/", "\\", "|", "?", "*",
	"ñ", "Ñ", "á", "à", "â", "ã", "å", "ā", "ä", "ç", "ć", "č",
	"é", "è", "ë", "ê", "ę", "ė", "ē", "í", "ï", "ì", "î", "į", "ī",
	"ó", "ò", "ö", "ô", "õ", "ø", "ú", "ü", "ù", "û", "ū",
]

var can_write: float = 0.0
var TX: float = 0.0
var TY: float = 0.0
var texto = null
var new_texto = null
var active: float = 0.0
var c_title: float = 0.0
var text_temp = null
var _touch_input: LineEdit


# from objects/obj_input/Create_0.gml
func _create() -> void:
	can_write = 1.0
	TX = 344.0
	TY = 21.0
	texto = ""
	new_texto = ""
	GM.keyboard_string = ""
	image_speed = 0.0
	active = 0.0
	c_title = GM.make_colour_rgb(89.0, 15.0, 16.0)
	if OS.has_feature("android"):
		_create_touch_input()
	#
	# +            buff = string_replace_all(buff, "<", "")
	# +            buff = string_replace_all(buff, ">", "")
	# +            buff = string_replace_all(buff, ":", "")
	# +            buff = string_replace_all(buff, "\"", "")
	# +            buff = string_replace_all(buff, "/", "")
	# +            buff = string_replace_all(buff, "\\", "")
	# +            buff = string_replace_all(buff, "|", "")
	# +            buff = string_replace_all(buff, "?", "")
	# +            buff = string_replace_all(buff, "*", "")


# from objects/obj_input/Destroy_0.gml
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
	style.content_margin_left = 16.0
	style.content_margin_right = 3.0
	for state: String in ["normal", "focus"]:
		_touch_input.add_theme_stylebox_override(state, style)
	var text_color: Color = Color(89.0 / 255.0, 15.0 / 255.0, 16.0 / 255.0)
	_touch_input.add_theme_color_override("font_color", text_color)
	_touch_input.add_theme_color_override("caret_color", text_color)
	_touch_input.add_theme_font_size_override("font_size", 14)
	_touch_input.text = new_texto if new_texto is String else ""
	_touch_input.text_changed.connect(_touch_text_changed)
	_touch_input.text_submitted.connect(func(_text: String) -> void: _touch_input.release_focus())
	layer.add_child(_touch_input)
	_touch_input.size = Vector2(TX, TY)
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


func _clean_text(text: String) -> String:
	var cleaned: String = text.replace("#", "")
	for banned: String in TOUCH_BANNED_CHARS:
		cleaned = cleaned.replace(banned, "")
	return cleaned


func _touch_text_changed(text: String) -> void:
	var cleaned: String = _clean_text(text)
	var previous: String = str(new_texto)
	var previous_caret: int = clampi(
		_touch_input.caret_column - (text.length() - previous.length()), 0, previous.length()
	)
	if cleaned != "" and GM.string_width(GM.string_hash_to_newline(cleaned)) >= (TX - 48.0):
		_touch_input.text = previous
		_touch_input.caret_column = previous_caret
		return
	new_texto = cleaned
	if cleaned != text:
		var prefix: String = _clean_text(text.left(_touch_input.caret_column))
		_touch_input.text = cleaned
		_touch_input.caret_column = prefix.length()


# from objects/obj_input/Step_0.gml
func _step() -> void:
	if _touch_input != null:
		_position_touch_input()
		return
	if float(GM.instance_prop(A.obj_persistent, &"modo_android", 0.0)) == 0.0:
		if can_write == 1.0 and GM.instance_exists(A.obj_window_alert):
			if GM.string_width(GM.string_hash_to_newline((new_texto))) < (TX - 48.0) or GM.keyboard_check(GM.vk_backspace):
				var buff = GM.string_replace_all(GM.keyboard_string, "#", "")
				new_texto = buff
			else:
				GM.keyboard_string = new_texto
		if GM.mouse_check_button_pressed(GM.mb_left):
			if GM.mouse_x >= x and GM.mouse_x <= (x + TX) and GM.mouse_y >= y and GM.mouse_y <= (y + TY):
				var _with_target2 = A.obj_input_desc
				var _other1: GMObject = GM.other
				GM.other = self
				for inst in GM.with_list(_with_target2):
					inst.can_write = 0.0
				GM.other = _other1
				can_write = 1.0
				GM.keyboard_string = new_texto
			else:
				can_write = 0.0
		var banned_chars = ["<", ">", ":", "\"", "/", "\\", "|", "?", "*", "ñ", "Ñ", "á", "à", "â", "ã", "å", "ā", "ä", "ç", "ć", "č", "é", "è", "ë", "ê", "ę", "ė", "ē", "í", "ï", "ì", "î", "į", "ī", "ó", "ò", "ö", "ô", "õ", "ø", "ú", "ü", "ù", "û", "ū"]
		var i = 0.0
		while i < GM.array_length(banned_chars):
			new_texto = GM.string_replace_all(new_texto, banned_chars[i], "")
			i += 1.0


# from objects/obj_input/Draw_0.gml
func _gm_draw() -> void:
	draw_self()
	if _touch_input != null:
		return
	GM.draw_set_font(G.font_google)
	GM.draw_set_color(c_title)
	GM.draw_text((x + 16.0), (y + 3.0), GM.string_hash_to_newline(new_texto))


# from objects/obj_input/Mouse_4.gml
func _mouse_4() -> void:
	pass  # Android native input is excluded; desktop uses the in-game text field.
