extends "res://objects/blocks/obj_solid.gd"

var direct_t: float = 0.0


func _create() -> void:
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
	image_speed = 0.0
	direct_t = 1.0


func _blocked_below() -> bool:
	for solid: int in [A.obj_solid, A.obj_physicssolid, A.obj_solidphy, A.obj_bullebill_base]:
		if collision_rectangle(bbox_left, (y + 32.0), bbox_right, (y + 42.0), solid, false, true) != null:
			return true
	return false


func _step() -> void:
	if direct_t != 0.0 and not _blocked_below():
		for inst in GM.with_list(GM.instance_create(x, y, A.obj_torpedo_glove)):
			inst.redireccion = self.direct_t
		direct_t = 0.0
