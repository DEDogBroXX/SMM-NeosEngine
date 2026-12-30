extends ModernEnemy
## Shared runtime for the seven Koopalings: hops, chases and casts wand blasts.

const KOOPALING_NAMES: Array[String] = [
	"Larry", "Morton", "Wendy", "Iggy", "Lemmy", "Roy", "Ludwig",
]
const WALK_SPEEDS: Array[float] = [0.42, 0.30, 0.4, 0.46, 0.5, 0.34, 0.38]
const HOP_SPEEDS: Array[float] = [-3.0, -2.4, -3.2, -3.4, -3.6, -2.6, -3.0]
const CAST_INTERVALS: Array[int] = [150, 170, 140, 120, 130, 160, 145]
const MAX_HITS: int = 3
const HURT_INVULNERABLE_TICKS: int = 50

var variant_id: int = 0
var koopaling_name: String = "Larry"
var style_tag: String = "nsmbu"
var koopaling_key: String = "larry"
var play_sprite_id: int = -1
var hits_taken: int = 0
var max_hits: int = MAX_HITS
var invulnerable_ticks: int = 0
var cast_count: int = 0
var _cast_timer: int = 0
var _hop_timer: int = 90
var _home_y: float = 0.0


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
			return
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


func face_toward(mario: GMObject) -> void:
	direct = -1.0 if mario.x < x else 1.0
	image_xscale = direct


func cast_wand_blast() -> void:
	cast_count += 1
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
