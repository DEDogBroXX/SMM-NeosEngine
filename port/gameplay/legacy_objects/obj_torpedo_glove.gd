extends "res://objects/blocks/obj_solid.gd"

var redireccion: float = 0.0
var mytorpedo = null


func _create() -> void:
	var dark
	if G.bg_level == "castle" or G.bg_level == "ghost" or G.bg_level == "underground" or G.modo_noche == 1.0:
		dark = 1
	else:
		dark = 0
	match G.apariencia:
		Scr.SMB:
			sprite_index = A.spr_SMB_torpedoglove_n if dark == 1 else A.spr_SMB_torpedoglove
		Scr.SMB3:
			sprite_index = A.spr_SMB3_torpedoglove_n if dark == 1 else A.spr_SMB3_torpedoglove
		Scr.SMW:
			sprite_index = A.spr_torpedoglove
		Scr.NSMBU:
			sprite_index = A.spr_NSMBU_torpedoglove
	image_speed = 0.0
	image_index = 0.0
	redireccion = 1.0
	mytorpedo = GM.noone
	alarm[0] = 20.0


func _step() -> void:
	if G.apariencia == 3.0 and image_speed > 0.0 and image_index >= (image_number - 1.0):
		image_speed = 0.0
		image_index = image_number - 1.0


func _blocked_below() -> bool:
	for solid: int in [A.obj_solid, A.obj_physicssolid, A.obj_solidphy, A.obj_bullebill_base]:
		if collision_rectangle(bbox_left, (y + 32.0), bbox_right, (y + 42.0), solid, false, true) != null:
			return true
	return false


func _alarm_0() -> void:
	if _blocked_below():
		alarm[0] = 20.0
		return
	mytorpedo = GM.instance_create((x + 16.0), (y + 18.0), A.obj_torpedo_ted)
	var launch_dir: float = -1.0
	if redireccion == 2.0:
		launch_dir = 1.0
	elif redireccion == 3.0:
		if GM.instance_exists(A.obj_mario) and GM.instance_find(A.obj_mario, 0).x > (x + 16.0):
			launch_dir = 1.0
		else:
			launch_dir = -1.0
	mytorpedo.tdir = launch_dir
	mytorpedo.direct = launch_dir
	mytorpedo.vspeed = 1.0
	vspeed = 1.0
	alarm[1] = 32.0


func _alarm_1() -> void:
	vspeed = 0.0
	y = (ystart + 32.0)
	if GM.instance_exists(mytorpedo):
		for inst in GM.with_list(mytorpedo):
			inst.vspeed = 0.0
			inst.y = (inst.ystart + 32.0)
	alarm[2] = 10.0


func _alarm_2() -> void:
	if G.apariencia == 3.0:
		image_speed = 0.5
	else:
		image_index = 1.0
	if GM.instance_exists(mytorpedo):
		for inst in GM.with_list(mytorpedo):
			inst._canacc = 1.0
			if G.apariencia == 3.0:
				inst.image_speed = 1.0
			else:
				inst.image_speed = 0.15
			inst.alarm[0] = 4.0
	mytorpedo = GM.noone
	alarm[3] = 10.0


func _alarm_3() -> void:
	vspeed = -1.0
	alarm[4] = 32.0


func _alarm_4() -> void:
	vspeed = 0.0
	y = ystart
	image_speed = 0.0
	image_index = 0.0
	alarm[0] = 150.0
