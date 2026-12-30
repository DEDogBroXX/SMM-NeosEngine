class_name HdCharacterArt
extends RefCounted
## Official NSMBU Deluxe HD artwork for Mario, Luigi, Toad and Toadette.

const MARIO: int = 0
const LUIGI: int = 1
const TOAD: int = 2
const TOADETTE: int = 3

const TEX_MARIO: Texture2D = preload("res://assets/characters/nsmbu_mario.png")
const TEX_LUIGI: Texture2D = preload("res://assets/characters/nsmbu_luigi.png")
const TEX_TOAD: Texture2D = preload("res://assets/characters/nsmbu_toad.png")
const TEX_TOADETTE: Texture2D = preload("res://assets/characters/nsmbu_toadette.png")
const HEIGHT_FACTORS: Array[float] = [1.0, 1.08, 0.84, 0.84]
const BASE_HEIGHT_UNITS: float = 18.0
const SMALL_SCALE: float = 1.2
const BIG_SCALE: float = 2.4

const POSE_IDLE: String = "idle"
const POSE_WALK: String = "walk"
const POSE_RUN: String = "run"
const POSE_JUMP: String = "jump"
const POSE_SKID: String = "skid"
const POSE_CROUCH: String = "crouch"
const POSE_SWIM: String = "swim"
const POSE_CLIMB: String = "climb"
const POSE_DEAD: String = "dead"


static func is_hd_character(character_id: int) -> bool:
	return character_id >= MARIO and character_id <= TOADETTE


static func texture_for(character_id: int) -> Texture2D:
	match character_id:
		MARIO:
			return TEX_MARIO
		LUIGI:
			return TEX_LUIGI
		TOAD:
			return TEX_TOAD
		TOADETTE:
			return TEX_TOADETTE
		_:
			return null


static func character_name(character_id: int) -> String:
	match character_id:
		LUIGI:
			return "Luigi"
		TOAD:
			return "Toad"
		TOADETTE:
			return "Toadette"
		_:
			return "Mario"


static func pose_for_state(movement: Dictionary) -> String:
	if bool(movement.get("dead", false)):
		return POSE_DEAD
	if bool(movement.get("crouch", false)):
		return POSE_CROUCH
	if bool(movement.get("climbing", false)):
		return POSE_CLIMB
	if bool(movement.get("swimming", false)):
		return POSE_SWIM
	if not bool(movement.get("on_floor", true)):
		return POSE_JUMP
	if bool(movement.get("skid", false)):
		return POSE_SKID
	var speed: float = absf(float(movement.get("hspeed", 0.0)))
	if speed > 2.6:
		return POSE_RUN
	if speed > 0.15:
		return POSE_WALK
	return POSE_IDLE


static func draw_character(
	canvas: CanvasItem, foot: Vector2, unit: float, character_id: int,
	pose: String, phase: float, facing: int, big: bool
) -> void:
	if canvas == null or not is_hd_character(character_id):
		return
	var texture: Texture2D = texture_for(character_id)
	if texture == null:
		return
	var height: float = (
		BASE_HEIGHT_UNITS * HEIGHT_FACTORS[clampi(character_id, MARIO, TOADETTE)]
		* unit * (BIG_SCALE if big else SMALL_SCALE)
	)
	var width: float = height * float(texture.get_width()) / maxf(1.0, float(texture.get_height()))
	var bob: float = 0.0
	var tilt: float = 0.0
	var scale_x: float = 1.0
	var scale_y: float = 1.0
	match pose:
		POSE_WALK:
			bob = -absf(sin(phase)) * height * 0.025
			tilt = 0.05
		POSE_RUN:
			bob = -absf(sin(phase)) * height * 0.04
			tilt = 0.09
		POSE_JUMP:
			tilt = 0.08
			scale_x = 0.98
			scale_y = 1.04
		POSE_SKID:
			tilt = -0.18
			scale_x = 1.05
			scale_y = 0.95
		POSE_CROUCH:
			scale_x = 1.06
			scale_y = 0.62
		POSE_SWIM:
			bob = sin(phase) * height * 0.02
			tilt = 0.05
		POSE_CLIMB:
			bob = sin(phase) * height * 0.015
		POSE_DEAD:
			tilt = 0.85
			scale_y = 0.96
		_:
			bob = sin(phase * 0.5) * height * 0.006
	var dir: float = -1.0 if facing < 0 else 1.0
	canvas.draw_set_transform(foot, tilt * dir, Vector2(dir * scale_x, scale_y))
	canvas.draw_texture_rect(
		texture, Rect2(Vector2(-width * 0.5, -height + bob), Vector2(width, height)), false
	)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
