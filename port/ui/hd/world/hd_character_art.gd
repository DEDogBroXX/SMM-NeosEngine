class_name HdCharacterArt
extends RefCounted
## High-resolution vector artwork for NSMBU-style Luigi, Toad and Toadette.

const LUIGI: int = 1
const TOAD: int = 2
const TOADETTE: int = 3

const POSE_IDLE: String = "idle"
const POSE_WALK: String = "walk"
const POSE_RUN: String = "run"
const POSE_JUMP: String = "jump"
const POSE_SKID: String = "skid"
const POSE_CROUCH: String = "crouch"
const POSE_SWIM: String = "swim"
const POSE_CLIMB: String = "climb"
const POSE_DEAD: String = "dead"

const SKIN: Color = Color("#ffd6ae")
const SKIN_SHADE: Color = Color("#eab183")
const SHOE: Color = Color("#7a4a22")
const OUTLINE: Color = Color("#3a2414")

const LUIGI_GREEN: Color = Color("#54b64b")
const LUIGI_GREEN_DARK: Color = Color("#2f8a3c")
const LUIGI_OVERALL: Color = Color("#4259c9")
const LUIGI_OVERALL_DARK: Color = Color("#2c3d9b")
const LUIGI_HAIR: Color = Color("#5a3210")

const TOAD_BLUE: Color = Color("#2f8fe0")
const TOAD_CAP: Color = Color("#fbfdff")
const TOAD_PANTS: Color = Color("#f2f4f8")
const TOAD_SPOT: Color = Color("#2f8fe0")

const TOADETTE_PINK: Color = Color("#ef6aa8")
const TOADETTE_DARK: Color = Color("#c94d88")
const TOADETTE_CREAM: Color = Color("#fff2f8")


static func is_hd_character(character_id: int) -> bool:
	return character_id == LUIGI or character_id == TOAD or character_id == TOADETTE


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
	var scale_factor: float = unit * (2.4 if big else 1.2)
	var dir: float = -1.0 if facing < 0 else 1.0
	var bob: float = 0.0
	var lean: float = 0.0
	var squash: float = 1.0
	var leg_swing: float = 0.0
	var stride: float = 0.0
	var arm_up: float = 0.0
	var front_x: float = 0.0
	match pose:
		POSE_WALK, POSE_RUN:
			stride = sin(phase)
			leg_swing = stride * (0.9 if pose == POSE_WALK else 1.3)
			bob = -absf(cos(phase)) * 0.35
			front_x = stride * 0.4
			arm_up = 0.25
		POSE_JUMP:
			leg_swing = 0.9
			arm_up = 1.0
			lean = 0.12
		POSE_SKID:
			lean = -0.35
			leg_swing = -1.2
			arm_up = 0.4
		POSE_CROUCH:
			squash = 0.62
			leg_swing = 0.0
		POSE_SWIM:
			leg_swing = sin(phase) * 0.9
			arm_up = sin(phase * 1.3) * 0.6 + 0.5
			bob = -0.4
		POSE_CLIMB:
			leg_swing = sin(phase) * 0.7
			arm_up = 0.9 + cos(phase) * 0.25
		POSE_DEAD:
			lean = 0.75
		_:
			bob = sin(phase * 0.5) * 0.18
	if character_id == TOAD:
		_draw_toad(canvas, foot, scale_factor, dir, pose, phase, bob, lean, squash, leg_swing, front_x, arm_up)
	elif character_id == TOADETTE:
		_draw_toadette(canvas, foot, scale_factor, dir, pose, phase, bob, lean, squash, leg_swing, front_x, arm_up)
	else:
		_draw_luigi(canvas, foot, scale_factor, dir, pose, phase, bob, lean, squash, leg_swing, front_x, arm_up)


static func _point(foot: Vector2, unit: float, dir: float, lx: float, ly: float, bob: float,
		lean: float, squash: float) -> Vector2:
	var y: float = ly * squash + bob
	var rotated_x: float = lx * cos(lean) - y * sin(lean)
	var rotated_y: float = lx * sin(lean) + y * cos(lean)
	return foot + Vector2(rotated_x * dir, -rotated_y) * unit


static func _blob(
	canvas: CanvasItem, center: Vector2, rx: float, ry: float, color: Color,
	rotation: float = 0.0
) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var steps: int = 20
	for i: int in range(steps):
		var angle: float = TAU * float(i) / float(steps)
		var offset: Vector2 = Vector2(cos(angle) * rx, sin(angle) * ry).rotated(rotation)
		pts.append(center + offset)
	canvas.draw_colored_polygon(pts, color)


static func _capsule(canvas: CanvasItem, a: Vector2, b: Vector2, radius: float, color: Color) -> void:
	var direction: Vector2 = b - a
	if direction.length() < 0.001:
		_blob(canvas, a, radius, radius, color)
		return
	var angle: float = direction.angle()
	var pts: PackedVector2Array = PackedVector2Array()
	var steps: int = 10
	for i: int in range(steps + 1):
		var t0: float = PI * float(i) / float(steps)
		pts.append(a + Vector2(cos(angle + PI * 0.5 + t0), sin(angle + PI * 0.5 + t0)) * radius)
	for i: int in range(steps + 1):
		var t1: float = PI * float(i) / float(steps)
		pts.append(b + Vector2(cos(angle - PI * 0.5 + t1), sin(angle - PI * 0.5 + t1)) * radius)
	canvas.draw_colored_polygon(pts, color)


static func _rect(canvas: CanvasItem, center: Vector2, half: Vector2, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		center + Vector2(-half.x, -half.y), center + Vector2(half.x, -half.y),
		center + Vector2(half.x, half.y), center + Vector2(-half.x, half.y),
	])
	canvas.draw_colored_polygon(pts, color)


static func _foot_shoes(
	canvas: CanvasItem, foot: Vector2, u: float, dir: float, leg_swing: float,
	front_x: float, color: Color
) -> void:
	var left: Vector2 = _point(foot, u, dir, -1.9 + front_x * leg_swing, 1.1, 0.0, 0.0, 1.0)
	var right: Vector2 = _point(foot, u, dir, 1.9 - front_x * leg_swing, 1.1, 0.0, 0.0, 1.0)
	_blob(canvas, left, 2.4 * u, 1.5 * u, color)
	_blob(canvas, right, 2.4 * u, 1.5 * u, color)


static func _draw_luigi(canvas: CanvasItem, foot: Vector2, u: float, dir: float, pose: String, phase: float,
		bob: float, lean: float, squash: float, leg_swing: float, front_x: float, arm_up: float) -> void:
	_foot_shoes(canvas, foot, u, dir, leg_swing, front_x, SHOE)
	var hip: Vector2 = _point(foot, u, dir, 0.0, 5.6, bob, lean, squash)
	_rect(canvas, hip, Vector2(3.4, 3.0) * u, LUIGI_OVERALL)
	_blob(canvas, _point(foot, u, dir, -3.2, 3.2, bob, lean, squash), 2.2 * u, 2.6 * u, LUIGI_OVERALL_DARK)
	_blob(canvas, _point(foot, u, dir, 3.2, 3.2, bob, lean, squash), 2.2 * u, 2.6 * u, LUIGI_OVERALL_DARK)
	var torso: Vector2 = _point(foot, u, dir, 0.0, 8.2, bob, lean, squash)
	_blob(canvas, torso, 3.7 * u, 3.6 * u, LUIGI_GREEN)
	_blob(canvas, _point(foot, u, dir, 0.0, 6.6, bob, lean, squash), 3.1 * u, 2.2 * u, LUIGI_OVERALL)
	_blob(canvas, _point(foot, u, dir, -1.4, 8.2, bob, lean, squash), 0.6 * u, 0.6 * u, Color("#ffd24a"))
	var arm_y: float = 8.4 + arm_up * 2.6
	var hand_back: Vector2 = _point(foot, u, dir, -4.2, 7.6 + arm_up, bob, lean, squash)
	var hand_front_y: float = 7.4 + arm_up * (1.0 + 0.15 * sin(phase))
	var hand_front: Vector2 = _point(foot, u, dir, 4.2 - front_x * 0.6, hand_front_y, bob, lean, squash)
	if pose == POSE_JUMP:
		hand_back = _point(foot, u, dir, -4.6, 11.6, bob, lean, squash)
		hand_front = _point(foot, u, dir, 4.6, 11.4, bob, lean, squash)
	var shoulder_back: Vector2 = _point(foot, u, dir, -3.2, arm_y, bob, lean, squash)
	var shoulder_front: Vector2 = _point(foot, u, dir, 3.2, arm_y, bob, lean, squash)
	_capsule(canvas, shoulder_back, hand_back, 1.15 * u, LUIGI_GREEN)
	_capsule(canvas, shoulder_front, hand_front, 1.15 * u, LUIGI_GREEN)
	_blob(canvas, hand_back, 1.3 * u, 1.3 * u, Color("#ffffff"))
	_blob(canvas, hand_front, 1.3 * u, 1.3 * u, Color("#ffffff"))
	var head: Vector2 = _point(foot, u, dir, 0.4, 12.6, bob, lean, squash)
	_blob(canvas, head, 4.1 * u, 4.0 * u, SKIN)
	_blob(canvas, _point(foot, u, dir, -1.4, 11.6, bob, lean, squash), 1.0 * u, 0.7 * u, SKIN_SHADE)
	_blob(canvas, head + Vector2(2.6, -1.6) * u * dir, 2.5 * u, 2.0 * u, LUIGI_HAIR)
	_blob(canvas, head + Vector2(1.4, 0.0) * u * dir, 1.3 * u, 1.0 * u, LUIGI_HAIR)
	_blob(canvas, head + Vector2(1.0, 0.9) * u * dir, 3.4 * u, 1.3 * u, LUIGI_HAIR)
	_blob(canvas, _point(foot, u, dir, 1.4, 13.6, bob, lean, squash), 1.0 * u, 1.3 * u, Color.WHITE)
	_blob(canvas, _point(foot, u, dir, 1.9, 13.5, bob, lean, squash), 0.5 * u, 0.75 * u, Color("#2b2b2b"))
	_blob(canvas, _point(foot, u, dir, 0.6, 11.2, bob, lean, squash), 2.4 * u, 1.0 * u, LUIGI_HAIR)
	_blob(canvas, _point(foot, u, dir, 0.0, 14.9, bob, lean, squash), 4.4 * u, 2.6 * u, LUIGI_GREEN)
	_rect(canvas, _point(foot, u, dir, 3.6, 14.4, bob, lean, squash), Vector2(1.8, 1.2) * u, LUIGI_GREEN_DARK)
	_blob(canvas, _point(foot, u, dir, 1.4, 15.3, bob, lean, squash), 1.5 * u, 1.4 * u, Color.WHITE)
	_blob(canvas, _point(foot, u, dir, 1.4, 15.3, bob, lean, squash), 0.9 * u, 0.9 * u, LUIGI_GREEN)
	_blob(canvas, _point(foot, u, dir, 1.4, 15.3, bob, lean, squash), 0.45 * u, 0.45 * u, Color.WHITE)


static func _draw_toad(canvas: CanvasItem, foot: Vector2, u: float, dir: float, pose: String, phase: float,
		bob: float, lean: float, squash: float, leg_swing: float, front_x: float, arm_up: float) -> void:
	_foot_shoes(canvas, foot, u, dir, leg_swing, front_x, Color("#8b5a2b"))
	var pants: Vector2 = _point(foot, u, dir, 0.0, 4.6, bob, lean, squash)
	_blob(canvas, pants, 3.4 * u, 3.1 * u, TOAD_PANTS)
	var torso: Vector2 = _point(foot, u, dir, 0.0, 8.0, bob, lean, squash)
	_blob(canvas, torso, 3.5 * u, 3.4 * u, Color("#f4f7ff"))
	_blob(canvas, _point(foot, u, dir, 0.0, 7.4, bob, lean, squash), 3.4 * u, 2.8 * u, TOAD_BLUE)
	_blob(canvas, _point(foot, u, dir, 0.0, 8.3, bob, lean, squash), 2.3 * u, 1.7 * u, Color("#f4f7ff"))
	_blob(canvas, _point(foot, u, dir, 0.0, 9.0, bob, lean, squash), 0.7 * u, 0.7 * u, Color("#ffd24a"))
	_blob(canvas, _point(foot, u, dir, -2.2, 6.8, bob, lean, squash), 0.55 * u, 0.55 * u, Color("#ffd24a"))
	_blob(canvas, _point(foot, u, dir, 2.2, 6.8, bob, lean, squash), 0.55 * u, 0.55 * u, Color("#ffd24a"))
	var hand_back: Vector2 = _point(foot, u, dir, -4.0, 7.2 + arm_up, bob, lean, squash)
	var hand_front_y: float = 7.0 + arm_up * (1.0 + 0.15 * sin(phase))
	var hand_front: Vector2 = _point(foot, u, dir, 4.0 - front_x * 0.6, hand_front_y, bob, lean, squash)
	if pose == POSE_JUMP:
		hand_back = _point(foot, u, dir, -4.5, 11.2, bob, lean, squash)
		hand_front = _point(foot, u, dir, 4.5, 11.0, bob, lean, squash)
	_capsule(canvas, _point(foot, u, dir, -3.0, 8.2, bob, lean, squash), hand_back, 1.0 * u, TOAD_BLUE)
	_capsule(canvas, _point(foot, u, dir, 3.0, 8.2, bob, lean, squash), hand_front, 1.0 * u, TOAD_BLUE)
	_blob(canvas, hand_back, 1.35 * u, 1.35 * u, Color.WHITE)
	_blob(canvas, hand_front, 1.35 * u, 1.35 * u, Color.WHITE)
	var head: Vector2 = _point(foot, u, dir, 0.4, 11.6, bob, lean, squash)
	_blob(canvas, head, 3.9 * u, 3.6 * u, SKIN)
	_blob(canvas, head + Vector2(1.5, -0.9) * u * dir, 0.95 * u, 1.25 * u, Color.WHITE)
	_blob(canvas, head + Vector2(2.0, -0.8) * u * dir, 0.45 * u, 0.7 * u, Color("#2b2b2b"))
	_blob(canvas, head + Vector2(-0.4, -0.7) * u * dir, 0.75 * u, 1.0 * u, Color.WHITE)
	_blob(canvas, head + Vector2(-0.1, -0.6) * u * dir, 0.35 * u, 0.55 * u, Color("#2b2b2b"))
	_blob(canvas, head + Vector2(2.2, 1.0) * u * dir, 0.9 * u, 0.6 * u, Color("#ff9aa8"))
	_blob(canvas, head + Vector2(0.6, 1.6) * u * dir, 0.9 * u, 0.55 * u, Color("#b9473f"))
	var cap_center: Vector2 = _point(foot, u, dir, 0.0, 14.6, bob, lean, squash)
	_blob(canvas, cap_center, 5.6 * u, 3.6 * u, TOAD_CAP)
	_blob(canvas, _point(foot, u, dir, 0.0, 17.1, bob, lean, squash), 4.6 * u, 2.4 * u, TOAD_CAP)
	_blob(canvas, _point(foot, u, dir, -2.4, 17.2, bob, lean, squash), 1.7 * u, 1.5 * u, TOAD_SPOT)
	_blob(canvas, _point(foot, u, dir, 2.3, 16.4, bob, lean, squash), 1.9 * u, 1.7 * u, TOAD_SPOT)
	_blob(canvas, _point(foot, u, dir, 0.2, 18.4, bob, lean, squash), 1.3 * u, 1.1 * u, TOAD_SPOT)


static func _draw_toadette(canvas: CanvasItem, foot: Vector2, u: float, dir: float, pose: String, phase: float,
		bob: float, lean: float, squash: float, leg_swing: float, front_x: float, arm_up: float) -> void:
	_foot_shoes(canvas, foot, u, dir, leg_swing, front_x, Color("#a04a6a"))
	var pants: Vector2 = _point(foot, u, dir, 0.0, 4.4, bob, lean, squash)
	_blob(canvas, pants, 3.2 * u, 2.9 * u, TOADETTE_CREAM)
	var dress: Vector2 = _point(foot, u, dir, 0.0, 7.4, bob, lean, squash)
	_blob(canvas, dress, 4.4 * u, 3.6 * u, TOADETTE_PINK)
	_blob(canvas, _point(foot, u, dir, 0.0, 6.2, bob, lean, squash), 4.2 * u, 2.2 * u, TOADETTE_DARK)
	_blob(canvas, _point(foot, u, dir, 0.0, 8.4, bob, lean, squash), 2.6 * u, 2.2 * u, TOADETTE_CREAM)
	_blob(canvas, _point(foot, u, dir, 0.0, 8.6, bob, lean, squash), 1.1 * u, 1.1 * u, TOADETTE_PINK)
	var hand_back: Vector2 = _point(foot, u, dir, -4.4, 7.0 + arm_up, bob, lean, squash)
	var hand_front_y: float = 6.8 + arm_up * (1.0 + 0.15 * sin(phase))
	var hand_front: Vector2 = _point(foot, u, dir, 4.4 - front_x * 0.6, hand_front_y, bob, lean, squash)
	if pose == POSE_JUMP:
		hand_back = _point(foot, u, dir, -4.8, 11.0, bob, lean, squash)
		hand_front = _point(foot, u, dir, 4.8, 10.8, bob, lean, squash)
	_capsule(canvas, _point(foot, u, dir, -3.2, 8.2, bob, lean, squash), hand_back, 1.0 * u, SKIN)
	_capsule(canvas, _point(foot, u, dir, 3.2, 8.2, bob, lean, squash), hand_front, 1.0 * u, SKIN)
	_blob(canvas, hand_back, 1.4 * u, 1.4 * u, Color.WHITE)
	_blob(canvas, hand_front, 1.4 * u, 1.4 * u, Color.WHITE)
	var head: Vector2 = _point(foot, u, dir, 0.3, 11.4, bob, lean, squash)
	_blob(canvas, head, 3.9 * u, 3.6 * u, SKIN)
	_blob(canvas, head + Vector2(1.5, -0.9) * u * dir, 0.95 * u, 1.25 * u, Color.WHITE)
	_blob(canvas, head + Vector2(2.0, -0.8) * u * dir, 0.45 * u, 0.7 * u, Color("#2b2b2b"))
	_blob(canvas, head + Vector2(-0.4, -0.7) * u * dir, 0.75 * u, 1.0 * u, Color.WHITE)
	_blob(canvas, head + Vector2(-0.1, -0.6) * u * dir, 0.35 * u, 0.55 * u, Color("#2b2b2b"))
	_blob(canvas, head + Vector2(2.1, 1.1) * u * dir, 0.95 * u, 0.65 * u, Color("#ff9aa8"))
	_blob(canvas, head + Vector2(0.5, 1.5) * u * dir, 0.8 * u, 0.5 * u, Color("#c9556f"))
	var pigtail_l: Vector2 = _point(foot, u, dir, -4.4, 12.2, bob, lean, squash)
	var pigtail_r: Vector2 = _point(foot, u, dir, 4.4, 12.0, bob, lean, squash)
	_blob(canvas, pigtail_l, 1.9 * u, 2.6 * u, TOADETTE_PINK)
	_blob(canvas, pigtail_r, 1.9 * u, 2.6 * u, TOADETTE_PINK)
	_blob(canvas, pigtail_l + Vector2(0.0, 1.6) * u * dir, 1.2 * u, 1.3 * u, TOADETTE_DARK)
	_blob(canvas, pigtail_r + Vector2(0.0, 1.6) * u * dir, 1.2 * u, 1.3 * u, TOADETTE_DARK)
	var cap: Vector2 = _point(foot, u, dir, 0.0, 14.4, bob, lean, squash)
	_blob(canvas, cap, 5.6 * u, 3.6 * u, TOADETTE_PINK)
	_blob(canvas, _point(foot, u, dir, 0.0, 16.9, bob, lean, squash), 4.6 * u, 2.4 * u, TOADETTE_PINK)
	_blob(canvas, _point(foot, u, dir, -2.4, 17.0, bob, lean, squash), 1.8 * u, 1.6 * u, Color.WHITE)
	_blob(canvas, _point(foot, u, dir, 2.3, 16.2, bob, lean, squash), 2.0 * u, 1.8 * u, Color.WHITE)
	_blob(canvas, _point(foot, u, dir, 0.2, 18.2, bob, lean, squash), 1.4 * u, 1.2 * u, Color.WHITE)
