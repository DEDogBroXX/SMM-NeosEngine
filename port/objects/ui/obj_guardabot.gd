extends GMObject

const IMPORT_BUTTON_RECT: Rect2 = Rect2(42.0, 32.0, 62.0, 16.0)
const IMPORT_BG_RGB: Array[float] = [28.0, 65.0, 109.0]
const IMPORT_BG_HOVER_RGB: Array[float] = [47.0, 86.0, 150.0]
const IMPORT_BORDER_RGB: Array[float] = [152.0, 150.0, 164.0]

var c_cont: float = 0.0
var active: float = 0.0
var can_anim: float = 0.0
var anim: float = 0.0
var pos_x: float = 0.0
var pos_y: float = 0.0
var list_post: float = 0.0
var cont_scroll: float = 0.0
var my_list: Array = []
var gb_head: int = 0
var gb_text_level = null
var cantidad: String = ""
var can_x: float = 0.0
var import_hover: bool = false
var import_dialog_open: bool = false
var texto = null
var ancho = null
var xx = null
var yy = null
var toast = null


# from objects/obj_guardabot/Create_0.gml
func _create() -> void:
	#
	# audio_bus_main.effects[0] = undefined;
	# /*
	G.powerup = Scr.cs_small
	G.mariostart = 0.0
	G.modojuego = 0.0
	G.level_g = 1.0
	c_cont = GM.make_colour_rgb(255.0, 215.0, 91.0)
	active = 1.0
	if NativeUI.show_library():
		visible = false
		GM.audio_play_sound(A.snd_guardabot, 99.0, true)
		return
	GM.instance_create((GM.camera_get_view_x(GM.view_get_camera(0)) + 361.0), GM.camera_get_view_y(GM.view_get_camera(0)) + 4.0, A.obj_menu_editor_ext)
	GM.instance_create(376.0, 58.0, A.obj_scrollbar2)
	can_anim = 1.0
	anim = 0.0
	GM.audio_play_sound(A.snd_guardabot, 99.0, true)
	pos_x = 38.0
	pos_y = 55.0
	list_post = 0.0
	cont_scroll = 1.0
	my_list = []
	if G.idioma == 1.0:
		gb_head = A.spr_guardabot_head_en
	elif G.idioma == 3.0:
		gb_head = A.spr_guardabot_head_it
	elif G.idioma == 4.0:
		gb_head = A.spr_guardabot_head_ch
	else:
		gb_head = A.spr_guardabot_head
	gb_text_level = Scr.scr_language(self, 172.0)
	my_list.assign(LevelFiles.list(GM._fix_path(G.directorio)))
	cantidad = GM.string(float(my_list.size()))
	# PORT: 原版截图显示 9/90 和 11/90 分别使用一位和两位数量的对齐。
	if my_list.size() > 9:
		can_x = 306.0
	else:
		can_x = 310.0
	_user_0()
	alarm[0] = 60.0


# from objects/obj_guardabot/Alarm_0.gml
func _alarm_0() -> void:
	if G.press_load == 1.0:
		if GM.instance_number(A.obj_gb_button) < 1:
			GM.room_goto(A.rm_editor)


# from objects/obj_guardabot/Other_4.gml
func _room_start() -> void:
	for inst in GM.with_list(A.obj_rainmaker):
		inst.instance_destroy()


# from objects/obj_guardabot/Other_5.gml
func _room_end() -> void:
	GM.audio_stop_sound(A.snd_guardabot)


# from objects/obj_guardabot/Other_10.gml
func _user_0() -> void:
	var cont
	var i
	var item
	if my_list.size() > 99:
		cont = 99
	else:
		cont = my_list.size()
	i = 0
	while i < cont:
		item = GM.instance_create((GM.camera_get_view_x(GM.view_get_camera(0)) + pos_x), (GM.camera_get_view_y(GM.view_get_camera(0)) + pos_y), A.obj_gb_button)
		item.texto = my_list[i]
		if list_post == 2.0:
			pos_x = 38.0
			pos_y += 52.0
			list_post = 0.0
			cont_scroll += 1.0
		else:
			list_post += 1.0
			pos_x += 104.0
		i += 1


# from objects/obj_guardabot/Draw_0.gml
func _gm_draw() -> void:
	if can_anim == 1.0:
		anim += 0.3
	GM.draw_sprite(A.spr_gb_cover1, 0.0, (GM.camera_get_view_x(GM.view_get_camera(0)) + 34.0), GM.camera_get_view_y(GM.view_get_camera(0)))
	GM.draw_sprite(A.spr_gb_cover2, 0.0, (GM.camera_get_view_x(GM.view_get_camera(0)) + 34.0), (GM.camera_get_view_y(GM.view_get_camera(0)) + 206.0))
	GM.draw_sprite(gb_head, anim, (GM.camera_get_view_x(GM.view_get_camera(0)) + 94.0), GM.camera_get_view_y(GM.view_get_camera(0)))
	GM.draw_set_font(G.font_google)
	GM.draw_text_color((GM.camera_get_view_x(GM.view_get_camera(0)) + can_x), (GM.camera_get_view_y(GM.view_get_camera(0)) + 6.0), GM.string_hash_to_newline((cantidad + "/90")), c_cont, c_cont, c_cont, c_cont, 1.0)
	GM.draw_sprite(A.spr_guardabot_tabs, 0.0, (GM.camera_get_view_x(GM.view_get_camera(0)) + 34.0), (GM.camera_get_view_y(GM.view_get_camera(0)) + 30.0))
	GM.draw_set_color(GM.c_white)
	GM.draw_text((GM.camera_get_view_x(GM.view_get_camera(0)) + 176.0), (GM.camera_get_view_y(GM.view_get_camera(0)) + 32.0), GM.string_hash_to_newline(gb_text_level))
	# PORT: 导入关卡按钮（像素版关卡库）。
	_draw_import_button(
		GM.camera_get_view_x(GM.view_get_camera(0)), GM.camera_get_view_y(GM.view_get_camera(0))
	)


func _step() -> void:
	if active != 1.0 or import_dialog_open:
		return
	var vx: float = GM.camera_get_view_x(GM.view_get_camera(0))
	var vy: float = GM.camera_get_view_y(GM.view_get_camera(0))
	var hovered: bool = _can_import() and IMPORT_BUTTON_RECT.has_point(Vector2(GM.mouse_x - vx, GM.mouse_y - vy))
	if hovered and not import_hover:
		GM.audio_play_sound(A.snd_panel_right_move, 0.0, false)
	import_hover = hovered
	if hovered and GM.mouse_check_button_pressed(GM.mb_left):
		_open_import_dialog()


func _can_import() -> bool:
	return (
		not NativeUI.uses_native_ui()
		and G.press_load == 0.0
		and G.cursor == 0.0
		and not GM.instance_exists(A.obj_edit_menu)
		and not GM.instance_exists(A.obj_settings_panel)
		and not GM.instance_exists(A.obj_gb_level)
	)


func _draw_import_button(vx: float, vy: float) -> void:
	var rect: Rect2 = Rect2(
		vx + IMPORT_BUTTON_RECT.position.x, vy + IMPORT_BUTTON_RECT.position.y,
		IMPORT_BUTTON_RECT.size.x, IMPORT_BUTTON_RECT.size.y
	)
	var bg_rgb: Array[float] = IMPORT_BG_HOVER_RGB if import_hover else IMPORT_BG_RGB
	var border_rgb: Array[float] = [255.0, 255.0, 255.0] if import_hover else IMPORT_BORDER_RGB
	GM.draw_set_color(GM.make_colour_rgb(bg_rgb[0], bg_rgb[1], bg_rgb[2]))
	GM.draw_rectangle(rect.position.x, rect.position.y, rect.end.x - 1.0, rect.end.y - 1.0, false)
	GM.draw_set_color(GM.make_colour_rgb(border_rgb[0], border_rgb[1], border_rgb[2]))
	GM.draw_rectangle(rect.position.x, rect.position.y, rect.end.x - 1.0, rect.end.y - 1.0, true)
	var label: String = Locale.tr_key(&"level_import.button")
	GM.draw_set_font(G.font_google)
	GM.draw_set_halign(GM.fa_left)
	GM.draw_set_valign(GM.fa_top)
	GM.draw_set_color(GM.c_white)
	var text_w: float = GM.string_width(label)
	var text_h: float = GM.string_height(label)
	GM.draw_text(
		rect.position.x + (rect.size.x - text_w) * 0.5,
		rect.position.y + (rect.size.y - text_h) * 0.5 + 1.0,
		label
	)


func _open_import_dialog() -> void:
	GM.audio_play_sound(A.snd_aceptar, 0.0, false)
	if not LevelImport.can_choose_file():
		Scr.scr_toast(self, 1.0, Locale.tr_key(&"level_import.error") % Locale.tr_key(&"level_import.choose"))
		return
	import_dialog_open = true
	alarm[1] = 900.0
	LevelImport.choose_file(_on_import_file_chosen)


func _alarm_1() -> void:
	import_dialog_open = false


func _on_import_file_chosen(path: String) -> void:
	import_dialog_open = false
	alarm[1] = -1.0
	if path.is_empty():
		return
	var result: Dictionary = LevelImport.import_file(path, G.directorio, G.drez)
	if bool(result.get("ok", false)):
		Scr.scr_toast(self, 0.0, Locale.tr_key(&"level_import.success") % String(result.get("title", "")))
		_reload_list()
	else:
		Scr.scr_toast(self, 1.0, Locale.tr_key(&"level_import.error") % String(result.get("error", "")))


func _reload_list() -> void:
	for inst in GM.with_list(A.obj_gb_button):
		inst.instance_destroy()
	if GM.instance_exists(A.obj_scrollbar2):
		GM.instance_find(A.obj_scrollbar2, 0).button_y = 0.0
	my_list.assign(LevelFiles.list(GM._fix_path(G.directorio)))
	cantidad = GM.string(float(my_list.size()))
	if my_list.size() > 9:
		can_x = 306.0
	else:
		can_x = 310.0
	pos_x = 38.0
	pos_y = 55.0
	list_post = 0.0
	cont_scroll = 1.0
	_user_0()
