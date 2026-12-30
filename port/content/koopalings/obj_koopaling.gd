extends ModernEnemy
## Shared runtime for the seven Koopalings: hops, chases and casts wand blasts.
## Every style ships a single still image, so the walk, jump, landing, hurt and
## cast motions are animated procedurally on top of that sprite.

const KOOPALING_NAMES: Array[String] = [
	"Larry", "Morton", "Wendy", "Iggy", "Lemmy", "Roy", "Ludwig",
]
const WALK_SPEEDS: Array[float] = [0.42, 0.30, 0.4, 0.46, 0.5, 0.34, 0.38]
const HOP_SPEEDS: Array[float] = [-3.0, -2.4, -3.2, -3.4, -3.6, -2.6, -3.0]
const CAST_INTERVALS: Array[int] = [150, 170, 140, 120, 130, 160, 145]
const MAX_HITS: int = 3
const HURT_INVULNERABLE_TICKS: int = 50
const CAST_WINDUP_TICKS: int = 14
const CAST_FLASH_TICKS: int = 10
const HURT_FLASH_ALPHA: float = 0.45

var variant_id: int = 0
var koopaling_name: String = "Larry"
var style_tag: String = "nsmbu"
var koopaling_key: String = "larry"
var play_sprite_id: int = -1
var hits_taken: int = 0
var max_hits: int = MAX_HITS
var invulnerable_ticks: int = 0
var cast_count: int = 0
var anim_tick: int = 0
var body_angle: float = 0.0
var body_scale: Vector2 = Vector2.ONE
var body_offset: Vector2 = Vector2.ZERO
var _cast_timer: int = 0
var _hop_timer: int = 90
var _home_y: float = 0.0
var _squash: float = 0.0
var _cast_flash: int = 0
var _was_grounded: bool = true
var _air_fall_speed: float = 0.0


func _on_spawn() -> void:
	hardness = 0.0
	stomp = 0.0
	gravity = 0.35
	turns_at_ledges = false
	image_speed = 0.0
	image_index = 0.0
	var active_style: String = KoopalingEntities.current_style()
	var styled_sprite: int = KoopalingEntities.play_sprite_for(active_style, koopaling_key)
	if styled_sprite >= 0 and GM.sprite_exists(styled_sprite):
		sprite_index = styled_sprite
	elif play_sprite_id >= 0 and GM.sprite_exists(play_sprite_id):
		sprite_index = play_sprite_id
	var idx: int = clampi(variant_id, 0, KOOPALING_NAMES.size() - 1)
	koopaling_name = KOOPALING_NAMES[idx]
	hits_taken = 0
	max_hits = MAX_HITS
	invulnerable_ticks = 0
	anim_tick = 0
	body_angle = 0.0
	body_scale = Vector2.ONE
	body_offset = Vector2.ZERO
	_squash = 0.0
	_cast_flash = 0
	_was_grounded = true
	_air_fall_speed = 0.0
	_home_y = y
	_cast_timer = CAST_INTERVALS[idx]
	_hop_timer = 70 + idx * 10


func _on_tick() -> void:
	if invulnerable_ticks > 0:
		invulnerable_ticks -= 1
	step_standard_physics()
	var idx: int = clampi(variant_id, 0, KOOPALING_NAMES.size() - 1)
	var grounded: bool = absf(vspeed) < 0.05 and y >= (_home_y - 2.0)
	if grounded:
		if not GM.instance_exists(A.obj_mario):
			hspeed = 0.0
		else:
			var mario: GMObject = GM.instance_find(A.obj_mario, 0)
			var toward: float = signf(mario.x - x)
			if toward == 0.0:
				toward = float(facing)
			direct = toward
			face_toward(mario)
			hspeed = toward * WALK_SPEEDS[idx]
			if invulnerable_ticks > 0:
				hspeed = -toward * WALK_SPEEDS[idx] * 0.9
			_hop_timer -= 1
			if _hop_timer <= 0:
				_hop_timer = 130 + idx * 14
				vspeed = HOP_SPEEDS[idx]
			_cast_timer -= 1
			if _cast_timer <= 0:
				_cast_timer = CAST_INTERVALS[idx]
				cast_wand_blast()
	_update_animation(grounded)


func face_toward(mario: GMObject) -> void:
	direct = -1.0 if mario.x < x else 1.0
	image_xscale = direct


func cast_wand_blast() -> void:
	cast_count += 1
	_cast_flash = CAST_FLASH_TICKS
	var direction: float = -1.0 if image_xscale < 0.0 else 1.0
	var blast: GMObject = GM.instance_create(x + direction * 12.0, y - 22.0, A.obj_NSMBU_bowserjr_fire)
	if blast != null:
		blast.direct = direction


func _on_stomped(player: PlayerBase) -> void:
	if invulnerable_ticks > 0:
		return
	hits_taken += 1
	if hits_taken >= max_hits:
		super._on_stomped(player)
		return
	invulnerable_ticks = HURT_INVULNERABLE_TICKS
	_cast_timer = maxi(_cast_timer, 60)
	image_index = 0.0


func is_vulnerable() -> bool:
	return invulnerable_ticks <= 0


## Builds a pose for this tick: waddle while walking, stretch in the air, squash
## on landing, lean back before a cast and blink while hurt.
func _update_animation(grounded: bool) -> void:
	anim_tick += 1
	if not grounded:
		_air_fall_speed = maxf(_air_fall_speed, vspeed)
	elif not _was_grounded:
		_squash = clampf(0.10 + maxf(_air_fall_speed, 0.0) * 0.045, 0.10, 0.30)
		_air_fall_speed = 0.0
	_was_grounded = grounded
	if _squash > 0.0:
		_squash = maxf(0.0, _squash - 0.035)
	if _cast_flash > 0:
		_cast_flash -= 1
	var dir: float = -1.0 if image_xscale < 0.0 else 1.0
	var sx: float = 1.0
	var sy: float = 1.0
	var ang: float = 0.0
	var off: Vector2 = Vector2.ZERO
	if not grounded:
		if vspeed < -0.3:
			sx = 0.93
			sy = 1.10
			ang = -7.0 * dir
		else:
			sx = 0.97
			sy = 1.05
			ang = 6.0 * dir
	else:
		var speed: float = absf(hspeed)
		if speed > 0.01:
			var phase: float = float(anim_tick) * (0.26 + clampf(speed * 0.16, 0.0, 0.15))
			var wave: float = sin(phase)
			ang = 6.0 * dir * wave
			sy = 1.0 - 0.06 * absf(wave)
			sx = 1.0 + 0.04 * absf(wave)
			off.y = -absf(wave) * 1.4
		else:
			ang = 1.8 * dir * sin(float(anim_tick) * 0.09)
			sy = 1.0 + 0.02 * sin(float(anim_tick) * 0.11)
		if _cast_timer > 0 and _cast_timer <= CAST_WINDUP_TICKS:
			var wind: float = 1.0 - float(_cast_timer) / float(CAST_WINDUP_TICKS)
			ang -= 10.0 * dir * wind
			sy *= 1.0 + 0.07 * wind
			sx *= 1.0 - 0.05 * wind
		if _cast_flash > 0:
			var k: float = float(_cast_flash) / float(CAST_FLASH_TICKS)
			ang += 12.0 * dir * k
			sy *= 1.0 + 0.09 * k
			sx *= 1.0 - 0.06 * k
		if _squash > 0.0:
			sy *= 1.0 - _squash
			sx *= 1.0 + _squash * 0.8
			off.y += _squash * 2.0
	body_angle = ang
	body_scale = Vector2(sx, sy)
	body_offset = off


func _gm_draw() -> void:
	if sprite_index < 0:
		return
	var alpha: float = clampf(image_alpha, 0.0, 1.0)
	if invulnerable_ticks > 0:
		alpha = HURT_FLASH_ALPHA + (1.0 - HURT_FLASH_ALPHA) * absf(sin(float(anim_tick) * 0.85))
	GM.draw_sprite_ext(
		sprite_index, 0.0,
		GM.gm_round(x) + body_offset.x, y + body_offset.y,
		image_xscale * body_scale.x, image_yscale * body_scale.y,
		image_angle + body_angle, GM.c_white, alpha
	)
