extends "res://objects/editor/obj_parent_resource_block.gd"


func _create() -> void:
	super._create()
	grid_selected = A.spr_grid_selected_32x32
	direct_t = 1.0
	image_speed = 0.0


func _step_end() -> void:
	var dark
	if G.bg_level == "castle" or G.bg_level == "ghost" or G.bg_level == "underground" or G.modo_noche == 1.0:
		dark = 1
	else:
		dark = 0
	match G.apariencia:
		Scr.SMB:
			image_index = 4.0 if dark == 1 else 0.0
		Scr.SMB3:
			image_index = 5.0 if dark == 1 else 1.0
		Scr.SMW:
			image_index = 2.0
		Scr.NSMBU:
			image_index = 3.0


func _gm_draw() -> void:
	if not GM.instance_exists(A.obj_levelmanager) or GM.instance_find(A.obj_levelmanager, 0).editor == 0.0:
		return
	if drag == 1.0:
		GM.draw_sprite_ext(grid_selected, drop_lock, x, y, image_xscale, image_yscale, 0.0, GM.c_white, 1.0)
	elif mouse_up == 1.0 and G.cursor == 0.0:
		GM.draw_sprite_ext(grid_selected, 0.0, x, y, image_xscale, image_yscale, 0.0, GM.c_white, 1.0)
	GM.draw_sprite_ext(sprite_index, image_index, x_draw, y_draw, s_scaley, s_scaley, 0.0, GM.c_white, 1.0)
	if drag == 0.0:
		GM.draw_sprite(A.spr_button_change_torpedo, clampf(direct_t - 1.0, 0.0, 2.0), x + 16.0, y + 16.0)
	if mouse_up == 1.0 and drag == 0.0 and G.cursor == 2.0:
		GM.draw_sprite_ext(grid_selected, 0.0, x, y, 1.0, 1.0, 0.0, GM.c_white, 1.0)


func _can_edit() -> bool:
	var level_manager: GMObject = GM.instance_find(A.obj_levelmanager, 0)
	if level_manager == null or level_manager.editor != 1.0:
		return false
	if G.resource_create != 0.0 or level_manager.editor_sonidos != 0.0:
		return false
	if object_index == A.obj_resource_empty:
		return false
	var editor_manager: GMObject = GM.instance_find(A.obj_editormanager, 0)
	if editor_manager == null or editor_manager.expand_open != 0.0:
		return false
	var cursor: GMObject = GM.instance_find(A.obj_cursor, 0)
	return cursor != null and cursor.dont_move == 0.0


func _in_direction_button() -> bool:
	if GM.mouse_x <= (x + 16.0 - 9.0) or GM.mouse_y <= (y + 16.0 - 9.0):
		return false
	if GM.mouse_x >= (x + 16.0 + 9.0) or GM.mouse_y >= (y + 16.0 + 9.0):
		return false
	return true


func _mouse_4() -> void:
	if not _can_edit():
		return
	if G.editor_activity != 1.0 or G.cursor != 0.0:
		return
	var family: GMObject = GM.instance_find(A.obj_parent_resource, 0)
	if family == null or family.alarm[0] != -1.0 or alarm[0] != -1.0:
		return
	if _in_direction_button():
		GM.audio_play_sound(A.snd_change_arrow, 0.0, false)
		if direct_t >= 3.0:
			direct_t = 1.0
		else:
			direct_t += 1.0
		return
	GM.audio_play_sound(A.snd_ground_bomb, 0.0, false)
	xx = (x - GM.mouse_x)
	yy = (y - GM.mouse_y)
	for inst in GM.with_list(A.obj_creation_preview):
		inst.xx = self.xx
		inst.yy = self.yy
	x_start = x
	y_start = y
	G.resource_block = 1.0
	drag = 1.0
	for inst in GM.with_list(A.obj_cursor):
		inst.move = 1.0
	ventana = 1.0
	G.cursor = 1.0
	var previous_other: GMObject = GM.other
	GM.other = self
	for inst in GM.with_list(A.obj_cursor):
		inst.event_user(0)
	GM.other = previous_other
	if not GM.instance_exists(A.obj_effect_touch):
		GM.instance_create(GM.mouse_x, GM.mouse_y, A.obj_effect_touch)
	G.resource_move = object_index
	alarm[0] = 1.0


func _user_3() -> void:
	for inst in GM.with_list(GM.instance_create(x, y, A.obj_torpedo_base)):
		inst.direct_t = self.direct_t
