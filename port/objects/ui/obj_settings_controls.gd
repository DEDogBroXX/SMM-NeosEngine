extends GMObject

const ZH_KEYS: Array[StringName] = [
	&"settings.key_run", &"settings.key_jump", &"settings.key_up", &"settings.key_down",
	&"settings.key_left", &"settings.key_right", &"settings.key_spin_jump",
]

var key: float = 0.0
var text = null
var xx: float = 0.0
var yy: float = 0.0
var col: float = 0.0
var anim: float = 0.0
var effect_hover: float = 0.0
var ID = null


func _create() -> void:
	key = 0.0
	text = ""
	xx = 0.0
	yy = 0.0
	col = GM.make_colour_rgb(0.0, 149.0, 233.0)
	image_speed = 0.0
	anim = 0.0
	effect_hover = 0.0


func _step() -> void:
	match key:
		0.0:
			text = Scr.key_to_string(self, G.lanzar_agarrar)
			image_index = 5.0
		1.0:
			text = Scr.key_to_string(self, G.saltar)
			image_index = 4.0
		2.0:
			text = Scr.key_to_string(self, G.arriba)
		3.0:
			text = Scr.key_to_string(self, G.abajo)
			image_index = 1.0
		4.0:
			text = Scr.key_to_string(self, G.izquierda)
			image_index = 2.0
		5.0:
			text = Scr.key_to_string(self, G.derecha)
			image_index = 3.0
		6.0:
			text = Scr.key_to_string(self, G.saltar_spin)
			image_index = 6.0


func _gm_draw() -> void:
	if Locale.language_index() == HdUiFonts.CHINESE_LANGUAGE:
		_draw_zh()
		return
	GM.draw_set_halign(GM.fa_center)
	GM.draw_sprite(sprite_index, -1.0, x, y)
	GM.draw_text(((GM.camera_get_view_x(GM.view_get_camera(0)) + 100.0) + xx), ((GM.camera_get_view_y(GM.view_get_camera(0)) + 10.0) + yy), GM.string_hash_to_newline(text))
	GM.draw_set_halign(GM.fa_left)
	if effect_hover == 1.0:
		anim += 0.3
		Scr.scr_anim_hover(self, x, y, anim, 2.0)


func _zh_label() -> String:
	var index: int = clampi(int(key), 0, ZH_KEYS.size() - 1)
	return Locale.tr_key(ZH_KEYS[index])


func _zh_key_text() -> String:
	if Locale.language_index() != HdUiFonts.CHINESE_LANGUAGE:
		return str(text)
	match str(text):
		"up":
			return Locale.tr_key(&"settings.key_up")
		"down":
			return Locale.tr_key(&"settings.key_down")
		"left":
			return Locale.tr_key(&"settings.key_left")
		"right":
			return Locale.tr_key(&"settings.key_right")
	return str(text)


func _draw_zh() -> void:
	var label: String = _zh_label()
	var key_text: String = _zh_key_text()
	GM.draw_set_color(GM.make_colour_rgb(253.0, 195.0, 3.0))
	GM.draw_rectangle(x + 3.0, y + 2.0, x + 79.0, y + 25.0, false)
	GM.draw_set_color(GM.make_colour_rgb(255.0, 255.0, 255.0))
	GM.draw_rectangle(x + 80.0, y + 2.0, x + 120.0, y + 25.0, false)
	GM.draw_set_color(GM.make_colour_rgb(89.0, 15.0, 16.0))
	GM.draw_set_font(G.font_google)
	GM.draw_set_halign(GM.fa_center)
	GM.draw_text(x + 41.0, y + 7.0, label)
	GM.draw_text(x + 100.0, y + 10.0, key_text)
	GM.draw_set_halign(GM.fa_left)
	if effect_hover == 1.0:
		anim += 0.3
		Scr.scr_anim_hover(self, x, y, anim, 2.0)


func _mouse_4() -> void:
	match key:
		0.0:
			Scr.set_keys(self, 0.0, Locale.tr_key(&"settings.press_key"), 88.0)
		1.0:
			Scr.set_keys(self, 1.0, Locale.tr_key(&"settings.press_key"), 90.0)
		2.0:
			Scr.set_keys(self, 4.0, Locale.tr_key(&"settings.press_key"), 38.0)
		3.0:
			Scr.set_keys(self, 5.0, Locale.tr_key(&"settings.press_key"), 40.0)
		4.0:
			Scr.set_keys(self, 6.0, Locale.tr_key(&"settings.press_key"), 37.0)
		5.0:
			Scr.set_keys(self, 7.0, Locale.tr_key(&"settings.press_key"), 39.0)
		6.0:
			Scr.set_keys(self, 8.0, Locale.tr_key(&"settings.press_key"), 40.0)


func _mouse_10() -> void:
	if effect_hover == 0.0:
		GM.audio_stop_sound(A.snd_settings_move)
		GM.audio_play_sound(A.snd_settings_move, 0.0, false)
	effect_hover = 1.0


func _mouse_11() -> void:
	effect_hover = 0.0
