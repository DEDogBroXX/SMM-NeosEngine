extends "res://objects/core/obj_deactenemyparent.gd"

var edible: float = 0.0
var w_wings: float = 0.0
var tdir: float = 0.0
var _maxspd: float = 0.0
var _canacc: float = 0.0
var _xspd: float = 0.0


func _create() -> void:
	var dark
	if G.bg_level == "castle" or G.bg_level == "ghost" or G.bg_level == "underground" or G.modo_noche == 1.0:
		dark = 1
	else:
		dark = 0
	match G.apariencia:
		Scr.SMB:
			sprite_index = A.spr_SMB_torpedo_n if dark == 1 else A.spr_SMB_torpedo
		Scr.SMB3:
			sprite_index = A.spr_SMB3_torpedo_n if dark == 1 else A.spr_SMB3_torpedo
		Scr.SMW:
			sprite_index = A.spr_torpedo
		Scr.NSMBU:
			sprite_index = A.spr_NSMBU_torpedo
	hardness = 99.0
	stomp = 1.0
	edible = 0.0
	direct = -1.0
	dead_h = 0.0
	wings = 0.0
	w_wings = 0.0
	apilar = 0.0
	modo_lava = 0.0
	paracaidas = 0.0
	key = 0.0
	tdir = -1.0
	_maxspd = 2.6
	_canacc = 0.0
	_xspd = 0.0
	swimming = 0.0
	image_speed = 0.0
	image_index = 0.0
	depth = -3.0


func _is_swimming() -> bool:
	if G.bg_level == "underwater":
		return true
	if G.modo_noche == 1.0 and (G.bg_level == "sky" or G.bg_level == "airship"):
		return true
	if not GM.instance_exists(A.obj_lava_water):
		return false
	var lava_y: float = GM.instance_find(A.obj_lava_water, 0).y
	if y <= (lava_y + 4.0):
		return false
	return (G.bg_level == "forest" and G.modo_noche == 0.0) or G.bg_level == "beach"


func _step() -> void:
	direct = tdir
	hardness = 99.0
	stomp = 1.0
	swimming = 1.0 if _is_swimming() else 0.0
	if _canacc == 1.0:
		var accel: float = 0.04 if swimming == 1.0 else 0.1
		var limit: float = (_maxspd / 1.2) if swimming == 1.0 else _maxspd
		_xspd = minf((_xspd + accel), limit)
		hspeed = (_xspd * direct)


func _gm_draw() -> void:
	GM.draw_sprite_ext(sprite_index, image_index, GM.gm_round(x), GM.gm_round(y), direct, 1.0, 0.0, GM.c_white, 1.0)


func _user_0() -> void:
	imdead = GM.instance_create(x, y, A.obj_enemy_dead)
	imdead.girar = 1.0
	imdead.direct = direct
	imdead.sprite_index = sprite_index
	imdead.image_speed = 0.0
	imdead.image_index = image_index
	if dead_h == 0.0:
		if GM.other.hspeed == 0.0:
			if (GM.other.bbox_left + (bbox_right / 2.0)) < (bbox_left + (bbox_right / 2.0)):
				imdead.hspeed = 1.0
			elif (GM.other.bbox_left + (bbox_right / 2.0)) > (bbox_left + (bbox_right / 2.0)):
				imdead.hspeed = -1.0
		elif GM.other.hspeed > 0.0:
			imdead.hspeed = 1.0
		elif GM.other.hspeed < 0.0:
			imdead.hspeed = -1.0
	else:
		imdead.hspeed = 0.0
		for inst in GM.with_list(GM.instance_create(x, (y - 5.0), A.obj_smoke)):
			inst.sprite_index = A.spr_spinthump
	instance_destroy()


func _alarm_0() -> void:
	var smoke_x: float = (x - (direct * 12.0))
	if swimming == 1.0:
		for inst in GM.with_list(GM.instance_create(smoke_x, (y - 4.0), A.obj_smoke)):
			inst.sprite_index = A.spr_tedbubbles
			inst.image_index = 0.0
			inst.image_speed = 0.2
			inst.vspeed = -0.4
			inst.depth = (depth + 1.0)
	elif G.apariencia == 3.0:
		for inst in GM.with_list(GM.instance_create(smoke_x, (y - 4.0), A.obj_smoke)):
			inst.image_index = 6.0
			inst.depth = (depth + 1.0)
	else:
		for inst in GM.with_list(GM.instance_create(smoke_x, (y - 8.0), A.obj_smoke)):
			inst.sprite_index = A.spr_smoke_bulletbill
			inst.depth = (depth + 1.0)
	alarm[0] = 4.0


func _alarm_10() -> void:
	return
