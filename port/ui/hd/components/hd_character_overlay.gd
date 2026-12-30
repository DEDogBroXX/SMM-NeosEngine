class_name HdCharacterOverlay
extends CanvasLayer
## Draws crisp HD artwork for Luigi, Toad and Toadette over the pixel NSMBU sprites.

static var overlay_active: bool = false
static var overlay_slot: int = -1

var _view: _CharacterCanvas
var _active: bool = false
var _character_id: int = 0
var _pose: String = HdCharacterArt.POSE_IDLE
var _phase: float = 0.0
var _facing: int = 1
var _big: bool = false
var _foot_px: Vector2 = Vector2.ZERO
var _unit: float = 1.0
var _view_size: Vector2 = Vector2(384.0, 216.0)
var _camera_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	layer = 90
	_view = _CharacterCanvas.new()
	_view.name = "CharacterCanvas"
	_view.owner_overlay = self
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.hide()
	add_child(_view)


func is_overlay_active() -> bool:
	return _active


func current_character() -> int:
	return _character_id


func current_pose() -> String:
	return _pose


func _find_player() -> GMObject:
	var fallback: GMObject = null
	for obj_id: int in [A.obj_marioU, A.obj_mario]:
		for inst: GMObject in GM.with_list(obj_id):
			if not (inst is PlayerBase):
				continue
			var player: PlayerBase = inst as PlayerBase
			if player._destroyed or not player._active:
				continue
			if player.player_slot == 0:
				return player
			if fallback == null:
				fallback = player
	return fallback


func _process(delta: float) -> void:
	var room_ok: bool = GM.room == A.rm_guardabot_play or GM.room == A.rm_template
	var headless: bool = DisplayServer.get_name() == "headless"
	var player: GMObject = _find_player() if room_ok else null
	var character_id: int = 0
	var profile_ok: bool = false
	if player != null:
		var state: PlayerState = player.get("player_state") as PlayerState
		if state != null:
			character_id = int(state.character)
		if not PlayerRegistry.is_multi_player_active():
			character_id = int(G.jugador)
		profile_ok = int(G.apariencia) == int(Scr.NSMBU)
	_active = (
		room_ok and not headless and player != null and profile_ok
		and HdCharacterArt.is_hd_character(character_id) and not bool(player.get("_destroyed"))
	)
	overlay_active = _active and visible
	overlay_slot = int(player.get("player_slot")) if _active else -1
	_view.visible = _active
	if not _active:
		return
	_character_id = character_id
	var hspeed: float = float(player.get("hspeed"))
	var vspeed: float = float(player.get("vspeed"))
	var on_floor: bool = absf(vspeed) < 0.4 and not bool(player.get("isdead") if player.get("isdead") != null else false)
	var movement: Dictionary = {
		"on_floor": on_floor,
		"crouch": float(player.get("isduck")) == 1.0,
		"skid": float(player.get("skidnow")) == 1.0 if player.get("skidnow") != null else false,
		"swimming": float(player.get("isswim")) == 1.0,
		"climbing": false,
		"hspeed": hspeed,
		"vspeed": vspeed,
		"dead": bool(player.get("isdead") if player.get("isdead") != null else false),
	}
	_pose = HdCharacterArt.pose_for_state(movement)
	_phase += delta * clampf(4.0 + absf(hspeed) * 3.5, 4.0, 20.0)
	_facing = -1 if float(player.get("direct") if player.get("direct") != null else 1.0) < 0.0 else 1
	var powerup: float = float(G.powerup)
	_big = powerup != float(Scr.cs_small)
	_foot_px = _player_foot(player)
	_camera_pos = Vector2(
		GM.camera_get_view_x(GM.view_get_camera(0)),
		GM.camera_get_view_y(GM.view_get_camera(0))
	)
	var view_w: float = maxf(1.0, GM.camera_get_view_width(GM.view_get_camera(0)))
	var view_h: float = maxf(1.0, GM.camera_get_view_height(GM.view_get_camera(0)))
	_view_size = Vector2(view_w, view_h)
	_view.queue_redraw()


func _player_foot(player: GMObject) -> Vector2:
	var pos: Vector2 = Vector2(float(player.get("x")), float(player.get("y")))
	var spr: int = int(player.get("sprite_index"))
	if not GM.sprite_exists(spr):
		return pos
	var dir_raw: Variant = player.get("direct")
	var dir_scale: float = float(dir_raw) if dir_raw != null else 1.0
	var y_scale: float = float(player.get("image_yscale"))
	var mid_x: float = (GM.sprite_get_bbox_left(spr) + GM.sprite_get_bbox_right(spr)) * 0.5
	var offset_x: float = (mid_x - GM.sprite_get_xoffset(spr)) * dir_scale
	var offset_y: float = (GM.sprite_get_bbox_bottom(spr) - GM.sprite_get_yoffset(spr)) * y_scale
	return Vector2(pos.x + offset_x, pos.y + 1.0 + offset_y)


class _CharacterCanvas extends Control:
	var owner_overlay: HdCharacterOverlay = null

	func _draw() -> void:
		if owner_overlay == null or not owner_overlay._active:
			return
		var canvas_rect: Rect2 = HdUiFonts.canvas_rect(self)
		if not canvas_rect.has_area():
			return
		var view: Vector2 = owner_overlay._view_size
		var unit: float = minf(canvas_rect.size.x / view.x, canvas_rect.size.y / view.y)
		var world_offset: Vector2 = (owner_overlay._foot_px - owner_overlay._camera_pos).rotated(0.0)
		var foot: Vector2 = canvas_rect.position + world_offset * unit
		HdCharacterArt.draw_character(
			self, foot, unit, owner_overlay._character_id, owner_overlay._pose,
			owner_overlay._phase, owner_overlay._facing, owner_overlay._big
		)
