class_name EditorTouchPan
extends RefCounted
## 触屏平移编辑器视角（安卓没有键盘方向键）。
## 双指拖动任意位置，或单指拖动空白编辑区；平移期间按手指起点冻结游戏内指针，
## 避免同时拖动物件或触发点击。

const VIEW_WIDTH: float = 384.0
const VIEW_HEIGHT: float = 216.0
const PAN_AREA_LEFT: float = 54.0
const PAN_AREA_TOP: float = 36.0
const PAN_AREA_RIGHT: float = 344.0
const PAN_AREA_BOTTOM: float = 216.0
## 连续这么多帧没有任何触摸事件，视为抬起事件丢失（切后台/系统吞事件），
## 自动取消平移/清理残留手指，防止永久吞掉所有点击或冻结指针。
const PAN_STALE_FRAMES: int = 45

var _points: Dictionary[int, Vector2] = {}
var _panning: bool = false
var _two_fingers: bool = false
var _center: Vector2 = Vector2.ZERO
var _frozen_world: Vector2 = Vector2.ZERO
var _manager: EditorManager = null
var _release_override: bool = false
var _quiet_frames: int = 0
## 手指按在编辑器马里奥（出生点）上时，不延迟鼠标按下边沿：
## 否则拖动一旦开始，延迟后的 pressed 会在手指已移开的坐标派发，马里奥永远拖不动。
var _skip_hold: bool = false


func before_step() -> void:
	if _panning or not _points.is_empty():
		_quiet_frames += 1
		if _quiet_frames > PAN_STALE_FRAMES or (_panning and _manager == null):
			# 平移卡死兜底：抬起事件丢失会让 _panning 卡 true 并每帧吞掉全部鼠标点击，
			# 或让指针永久冻结在旧锚点导致点击全部落空。
			_points.clear()
			_panning = false
			_two_fingers = false
			_manager = null
			_skip_hold = false
			if GM.mouse_override != null:
				_release_override = true
		elif _panning:
			_sync_override()
			GM.clear_mouse_buttons()
	elif _release_override:
		_release_override = false
		GM.mouse_override = null


## 编辑区（无弹窗）内才延迟单指按下的鼠标边沿，用来区分点击与双指平移。
## 按住出生点马里奥时立即派发，保证拖拽不丢边沿。
func should_hold_press() -> bool:
	return _allowed() and not _skip_hold


func is_panning() -> bool:
	return _panning


func release() -> void:
	_points.clear()
	_panning = false
	_manager = null
	_release_override = false
	_skip_hold = false
	if GM.mouse_override != null:
		GM.mouse_override = null


func handle_event(manager: EditorManager, event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	_quiet_frames = 0
	if GM.room != A.rm_editor:
		return
	if not _allowed():
		_cancel()
		return
	if event is InputEventScreenTouch:
		_handle_touch(manager, event)
	elif event is InputEventScreenDrag:
		_handle_drag(manager, event)


func _handle_touch(manager: EditorManager, touch: InputEventScreenTouch) -> void:
	if touch.pressed:
		_points[touch.index] = touch.position
		if _points.size() == 1:
			_skip_hold = _on_mario(manager, touch.position)
			if _can_start_single(manager, touch.position):
				_begin(manager, false)
		elif _points.size() == 2:
			_begin(manager, true)
		return
	var was_two: bool = _two_fingers
	_points.erase(touch.index)
	if _points.is_empty():
		_skip_hold = false
	if _panning and (_points.is_empty() or was_two):
		_panning = false
	if _points.is_empty() and GM.mouse_override != null:
		_release_override = true


func _handle_drag(manager: EditorManager, drag: InputEventScreenDrag) -> void:
	if _points.has(drag.index):
		_points[drag.index] = drag.position
	if not _panning:
		return
	var center: Vector2 = _center_of_points()
	var delta: Vector2 = center - _center
	_center = center
	_apply_delta(manager, delta)


func _center_of_points() -> Vector2:
	if _points.is_empty():
		return Vector2.ZERO
	var total: Vector2 = Vector2.ZERO
	for point: Vector2 in _points.values():
		total += point
	return total / float(_points.size())


func _allowed() -> bool:
	if not GM.runtime.level_editor:
		return false
	var blockers: Array[int] = [
		A.obj_window_alert, A.obj_panel_save_load, A.obj_ventana, A.obj_panelparent,
		A.obj_edit_menu, A.obj_gb_level, A.obj_apariencia, A.obj_bg_selection,
		A.obj_ventana_mario, A.obj_ventana_water,
		# 选项/设置窗口：背景与标签画在相机固定坐标，按钮在世界坐标。
		# 若不屏蔽触屏平移，手指拖动会平移相机导致按钮整体错位移动、点击被吞。
		A.obj_settings_panel, A.obj_configurar_controles, A.obj_window_select,
		A.obj_settings_controls, A.obj_settings_custom, A.obj_ventana_water,
		# 分类道具轮盘：打开时手指点击/拖动属于轮盘操作，绝不能触发视角平移或延迟按下边沿。
		A.obj_panel_expand, A.obj_panel_circle, A.obj_card_circle,
	]
	for blocker: int in blockers:
		if GM.instance_exists(blocker):
			return false
	return true


func _view_point(screen_position: Vector2) -> Vector2:
	var output: Rect2 = GM.output_rect()
	if output.size.x <= 0.0 or output.size.y <= 0.0:
		return Vector2(-1.0, -1.0)
	return Vector2(
		(screen_position.x - output.position.x) / output.size.x * VIEW_WIDTH,
		(screen_position.y - output.position.y) / output.size.y * VIEW_HEIGHT
	)


func _world_point(_manager: EditorManager, screen_position: Vector2) -> Vector2:
	var view: Vector2 = _view_point(screen_position)
	var camera: int = GM.view_get_camera(0)
	return Vector2(GM.camera_get_view_x(camera), GM.camera_get_view_y(camera)) + view * Vector2(
		GM.camera_get_view_width(camera),
		GM.camera_get_view_height(camera),
	) / Vector2(VIEW_WIDTH, VIEW_HEIGHT)


func _can_start_single(manager: EditorManager, screen_position: Vector2) -> bool:
	if G.cursor != 0.0 or G.select_resource != A.obj_resource_empty:
		return false
	if not G.editor.selected_entity_id.is_empty():
		return false
	var view: Vector2 = _view_point(screen_position)
	var inside_area: bool = (
		view.x >= PAN_AREA_LEFT and view.x <= PAN_AREA_RIGHT
		and view.y >= PAN_AREA_TOP and view.y <= PAN_AREA_BOTTOM
	)
	if not inside_area:
		return false
	var world: Vector2 = _world_point(manager, screen_position)
	if manager.collision_point(world.x, world.y, A.obj_parent_resource, false, false) != null:
		return false
	# 按在编辑器马里奥身上是"拖动出生点"，绝不能当作空白区开始平移，
	# 否则拖拽点击被吞、视角反而跟着手指跑。
	if _on_mario(manager, screen_position):
		return false
	return manager.collision_point(world.x, world.y, A.obj_parent_save, false, false) == null


func _on_mario(manager: EditorManager, screen_position: Vector2) -> bool:
	var world: Vector2 = _world_point(manager, screen_position)
	return manager.collision_point(world.x, world.y, A.obj_mario_editor, false, false) != null


func _begin(manager: EditorManager, two_fingers: bool) -> void:
	if two_fingers and (G.cursor == 1.0 or _skip_hold):
		# 拖拽马里奥进行中第二根手指到达：继续拖拽，不抢成双指平移。
		return
	if not _panning:
		# 以手指中心对应的世界坐标作为锚点：平移时该点始终停在手指下方。
		_frozen_world = _world_point(manager, _center_of_points())
		_manager = manager
		_sync_override()
		GM.clear_mouse_buttons()
	_panning = true
	_two_fingers = two_fingers
	_center = _center_of_points()


func _cancel() -> void:
	_points.clear()
	_panning = false
	_manager = null
	_skip_hold = false
	if GM.mouse_override != null:
		_release_override = true


func _sync_override() -> void:
	var camera: int = GM.view_get_camera(0)
	var camera_size: Vector2 = Vector2(
		maxf(GM.camera_get_view_width(camera), 1.0), maxf(GM.camera_get_view_height(camera), 1.0)
	)
	var camera_position: Vector2 = Vector2(GM.camera_get_view_x(camera), GM.camera_get_view_y(camera))
	GM.mouse_override = Vector2(
		(_frozen_world.x - camera_position.x) * VIEW_WIDTH / camera_size.x,
		(_frozen_world.y - camera_position.y) * VIEW_HEIGHT / camera_size.y,
	)


func _apply_delta(manager: EditorManager, delta_screen: Vector2) -> void:
	if delta_screen == Vector2.ZERO:
		return
	manager.hspeed = 0.0
	manager.vspeed = 0.0
	var output: Rect2 = GM.output_rect()
	if output.size.x <= 0.0 or output.size.y <= 0.0:
		return
	var camera: int = GM.view_get_camera(0)
	var view_size: Vector2 = Vector2(GM.camera_get_view_width(camera), GM.camera_get_view_height(camera))
	manager.x -= delta_screen.x * view_size.x / output.size.x
	manager.y -= delta_screen.y * view_size.y / output.size.y
	GM.runtime.update_view_follow()
	var margin: Vector2 = view_size * 0.5 if manager.zoom == 0.0 else EditorCamera.OVERVIEW_MARGIN
	EditorCamera._clamp_center(manager, margin)
	GM.runtime.update_view_follow()
	_sync_override()
