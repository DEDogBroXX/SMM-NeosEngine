# gdlint:ignore=max-public-methods
class_name RuntimeLoop
extends RefCounted

# gdlint:disable=max-file-lines

var activation_region_provider: Callable
## 每个 tick 预先解析一次的编辑器状态，避免地形等热点对象反复做反射查询。
var level_editor: bool = false
## 关卡管理器自行登记，运行时层不直接引用玩法层的对象常量。
var level_manager: GMObject = null

var other: GMObject = null
var tick_count: int = 0
var current_time: float = 0.0
var room: int = -1
var room_persistent: bool = false
var room_code: Dictionary = {}
var room_inst_code: Dictionary = {}
var room_setup: Dictionary = {}
var instances: Array[GMObject] = []
var paths: PathStore = PathStore.new()
## 只保存当前活跃实例；刷新阶段列表时无需再扫描成百上千个休眠地形。
var _active_list: Array[GMObject] = []
var _id_solidtop: int = -1
var _id_deactivation: int = -1
var _id_modelbgo: int = -1
var _id_sound_o: int = -1
var _pools: Array = []
var _n_active: Array[int] = []
var _dead: Array[GMObject] = []
var _movers: Array[GMObject] = []
var _inactive_nogrid: Dictionary = {}
var _tmp_cnt: PackedInt32Array = PackedInt32Array()
var _tmp_touched: Array[int] = []
var _next_uid: int = 1
var _create_counter: int = 0
var _inst_root: Node = null
var _shell_script: GDScript = null
var _shell_warned: Dictionary = {}
var _pending_room: int = -1
var _game_started: bool = false
var _quit_requested: bool = false
var _lists_dirty: bool = true
var _act: Array[GMObject] = []
var _l_step_begin: Array[GMObject] = []
var _l_step: Array[GMObject] = []
var _l_step_end: Array[GMObject] = []
var _l_alarm: Array[GMObject] = []
var _l_coll: Array[GMObject] = []
var _l_mouse: Array[GMObject] = []
var _l_mouse_global: Array[GMObject] = []
## 上一 tick 处于 mouse-over 状态的实例，用于发送 Mouse_11 离开事件。
var _mouse_over_list: Array[GMObject] = []
var _l_key: Array[GMObject] = []
var _l_other: Array[GMObject] = []
var _l_anim_end: Array[GMObject] = []
## 复用碰撞对去重表，避免每帧分配 Dictionary 与 Vector3i 键
var _fired_pairs: Dictionary = {}
## 激活区域查询的负向去重标记（CollisionWorld 使用正向 _qstamp）。
var _activation_stamp: int = 0

var _compatibility: GMCompatibility
var _collision: CollisionWorld
var _input: InputRouter
var _particles: ParticleSystem
var _layer_manager: LayerManager
var _renderer: WorldRenderer
var _presentation: PresentationController
var _request_quit: Callable
var _load_object_script: Callable
var _configure_class: Callable


func initialize(
	parent: Node,
	compatibility: GMCompatibility,
	collision: CollisionWorld,
	input: InputRouter,
	particles: ParticleSystem,
	layers: LayerManager,
	renderer: WorldRenderer,
	presentation: PresentationController,
	request_quit: Callable
) -> void:
	_compatibility = compatibility
	_collision = collision
	_input = input
	_particles = particles
	_layer_manager = layers
	_renderer = renderer
	_presentation = presentation
	_request_quit = request_quit
	_pools.resize(compatibility.classes.size())
	for i: int in compatibility.classes.size():
		_pools[i] = []
	_n_active.resize(compatibility.classes.size())
	_n_active.fill(0)
	_tmp_cnt.resize(compatibility.classes.size())
	_shell_script = load("res://gm/gm_shell.gd") as GDScript
	_inst_root = Node.new()
	_inst_root.name = "GMInstances"
	parent.add_child(_inst_root)
	_collision.bind_active_counts(_n_active)


func configure_objects(loader: Callable, configure_class: Callable) -> void:
	_load_object_script = loader
	_configure_class = configure_class


func mouse_x() -> float:
	var camera: CameraState = _renderer.camera
	return camera.camera_get_view_x(0) + _input.view_pointer().x * camera.camera_get_view_width(0) / CameraState.VIEW_W


func mouse_y() -> float:
	var camera: CameraState = _renderer.camera
	return camera.camera_get_view_y(0) + _input.view_pointer().y * camera.camera_get_view_height(0) / CameraState.VIEW_H


func register_mover(instance: GMObject) -> void:
	_movers.append(instance)


func depth_changed(instance: GMObject, old: float) -> void:
	if not instance._destroyed:
		_presentation.depth_changed(instance, old)


func draw_frame() -> void:
	update_view_follow()
	_update_editor_flag()
	_presentation.draw_frame(tick_count, _set_event_other)


func configure_level_activation(
	solidtop_id: int, deactivation_id: int, modelbgo_id: int, sound_o_id: int
) -> void:
	_id_solidtop = solidtop_id
	_id_deactivation = deactivation_id
	_id_modelbgo = modelbgo_id
	_id_sound_o = sound_o_id


func _update_editor_flag() -> void:
	var lm: GMObject = level_manager
	if not is_instance_valid(lm) or lm._destroyed:
		level_manager = null
		level_editor = false
		return
	var state: Variant = lm.get("editor")
	level_editor = state != null and float(state) == 1.0


func _set_event_other(instance: GMObject) -> void:
	other = instance


func dispose() -> void:
	paths.dispose()
	if is_instance_valid(_inst_root):
		_inst_root.queue_free()
	_inst_root = null
	instances.clear()
	_active_list.clear()
	level_manager = null
	other = null
	_pools.clear()
	_dead.clear()
	_movers.clear()
	_inactive_nogrid.clear()
	_act.clear()
	_l_step_begin.clear()
	_l_step.clear()
	_l_step_end.clear()
	_l_alarm.clear()
	_l_coll.clear()
	_l_mouse.clear()
	_l_key.clear()
	_l_other.clear()
	_l_anim_end.clear()
	_fired_pairs.clear()
	room_code.clear()
	room_inst_code.clear()
	room_setup.clear()
	_load_object_script = Callable()
	_configure_class = Callable()
	_request_quit = Callable()
	activation_region_provider = Callable()


func class_of(obj: int) -> GMClass:
	var c: GMClass = _compatibility.classes[obj]
	if c.gd == null:
		if _load_object_script.is_valid():
			c.gd = _load_object_script.call(c.script_path)
		if c.gd == null:
			if not _shell_warned.has(obj):
				_shell_warned[obj] = true
				push_warning("GM: Missing object script for %s; using the compatibility shell" % c.name)
			c.gd = _shell_script
		elif _configure_class.is_valid():
			_configure_class.call(c)
	return c


func register_object(
	obj_name: String, script: GDScript, parent: int = -1, sprite: int = -1, mask: int = -1, obj_depth: float = 0.0
) -> int:
	var c: GMClass = GMClass.new()
	c.id = _compatibility.classes.size()
	c.name = obj_name
	c.gd = script
	c.parent_id = parent
	c.sprite = sprite
	c.mask = mask
	c.depth = obj_depth
	_compatibility.classes.append(c)
	_compatibility.obj_name_to_id[obj_name] = c.id
	_pools.append([])
	_n_active.append(0)
	_tmp_cnt.append(0)
	_compatibility.rebuild_class_ancestry()
	for inst: GMObject in instances:
		inst._isa = inst._cls.is_a
	return c.id


func object_get_name(obj: int) -> String:
	return _compatibility.classes[obj].name if obj >= 0 and obj < _compatibility.classes.size() else "<undefined>"


func object_get_parent(obj: int) -> int:
	var p: int = _compatibility.classes[obj].parent_id
	return p if p >= 0 else -100


func object_is_ancestor(obj: int, par: int) -> bool:
	return obj != par and obj >= 0 and par >= 0 and _compatibility.classes[obj].is_a[par] != 0


func object_exists(obj: int) -> bool:
	return obj >= 0 and obj < _compatibility.classes.size()


func object_get_depth(obj: int) -> float:
	return _compatibility.classes[obj].depth if obj >= 0 and obj < _compatibility.classes.size() else 0.0


func asset_get_index(asset_name: String) -> int:
	if _compatibility.obj_name_to_id.has(asset_name):
		return _compatibility.obj_name_to_id[asset_name]
	if _compatibility.sprite_name_to_id.has(asset_name):
		return _compatibility.sprite_name_to_id[asset_name]
	if _compatibility.sound_name_to_id.has(asset_name):
		return _compatibility.sound_name_to_id[asset_name]
	if _compatibility.room_name_to_id.has(asset_name):
		return _compatibility.room_name_to_id[asset_name]
	return -1




func instance_create(px: float, py: float, obj: int) -> GMObject:
	if not object_exists(obj):
		push_error("GM.instance_create: invalid object %d" % obj)
		return null
	return _spawn(px, py, _compatibility.classes[obj].depth, obj, {})


func instance_create_depth(px: float, py: float, obj_depth: float, obj: int) -> GMObject:
	return _spawn(px, py, obj_depth, obj, {})


func instance_change_inst(inst: GMObject, obj: int, perform_events: bool) -> void:
	if inst._destroyed or not object_exists(obj):
		return
	if perform_events:
		if inst._cls.has_destroy:
			inst.call(&"_destroy")
		if inst._cls.has_cleanup:
			inst.call(&"_cleanup")
	var saved: Dictionary = {}
	var readonly: Array[String] = [
		"bbox_left",
		"bbox_top",
		"bbox_right",
		"bbox_bottom",
		"image_number",
		"sprite_width",
		"sprite_height",
		"sprite_xoffset",
		"sprite_yoffset"
	]
	_collision.remove(inst)
	_collision.remove_dirty(inst)
	inst._grid_dirty = false
	for prop: Dictionary in inst.get_property_list():
		var key: String = prop["name"]
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and not readonly.has(key):
			saved[key] = inst.get(key)
	var p: int = inst.object_index
	while p >= 0:
		(_pools[p] as Array).erase(inst)
		if inst._active:
			_n_active[p] -= 1
		p = _compatibility.classes[p].parent_id
	var c: GMClass = class_of(obj)
	inst.set_script(c.gd)
	var declared: Dictionary = {}
	for prop: Dictionary in inst.get_property_list():
		declared[prop["name"]] = true
	inst._sp_lock = true
	for key: String in saved:
		if key in ["_uid", "_sp_lock", "_cls", "_isa", "object_index"]:
			continue
		if declared.has(key):
			inst.set(key, saved[key])
		else:
			inst._changed_fields[key] = saved[key]
	inst._sp_lock = bool(saved["_sp_lock"])
	inst._uid = int(saved["_uid"])
	inst._cls = c
	inst._isa = c.is_a
	inst.object_index = obj
	inst.sprite_index = c.sprite
	inst.mask_index = c.mask
	inst.visible = c.visible
	inst.persistent = c.persistent
	p = obj
	while p >= 0:
		var pool: Array = _pools[p]
		var at_index: int = 0
		while at_index < pool.size() and pool[at_index]._uid < inst._uid:
			at_index += 1
		pool.insert(at_index, inst)
		if inst._active:
			_n_active[p] += 1
		p = _compatibility.classes[p].parent_id
	if not c.scanned:
		c.scan(inst, _compatibility.obj_name_to_id)
	_lists_dirty = true
	inst._touch()
	if perform_events and c.has_create:
		inst.call(&"_create")


func _spawn(px: float, py: float, obj_depth: float, obj: int, preset: Dictionary) -> GMObject:
	if not object_exists(obj):
		push_error("GM.instance_create_depth: invalid object %d" % obj)
		return null
	var c: GMClass = class_of(obj)
	var inst: GMObject = c.gd.new() as GMObject
	inst._cls = c
	inst._isa = c.is_a
	inst.object_index = obj
	inst._cc = _create_counter
	inst.x = px
	inst.y = py
	inst.xstart = px
	inst.ystart = py
	inst.xprevious = px
	inst.yprevious = py
	inst.sprite_index = c.sprite
	inst.mask_index = c.mask
	inst.visible = c.visible
	inst.persistent = c.persistent
	inst.depth = obj_depth
	if not preset.is_empty():
		inst.image_xscale = float(preset["scaleX"])
		inst.image_yscale = float(preset["scaleY"])
		inst.image_angle = float(preset["rotation"])
		inst.image_index = float(preset["imageIndex"])
		inst.image_speed = float(preset["imageSpeed"])
		var raw: int = int(preset["colour"])
		inst.image_blend = raw & 0xFFFFFF
		inst.image_alpha = float((raw >> 24) & 255) / 255.0
		inst._room_inst_name = preset["name"]
	inst._uid = _next_uid
	_next_uid += 1
	instances.append(inst)
	inst._active_idx = _active_list.size()
	_active_list.append(inst)
	var p: int = obj
	while p >= 0:
		(_pools[p] as Array).append(inst)
		_n_active[p] += 1
		p = _compatibility.classes[p].parent_id
	if not c.scanned:
		c.scan(inst, _compatibility.obj_name_to_id)
	if not _lists_dirty:
		_list_add(inst)
	_presentation.add_instance(inst)
	inst._grid_dirty = true
	_collision.add_dirty(inst)
	_inst_root.add_child(inst)
	if c.has_create:
		inst.call(&"_create")
	return inst


func instance_destroy(target: Variant, execute_event: bool = true) -> void:
	if target is GMObject:
		_destroy_one(target, execute_event)
	elif target != null:
		for inst: GMObject in with_list(target):
			_destroy_one(inst, execute_event)


func _destroy_one(inst: GMObject, execute_event: bool) -> void:
	if not is_instance_valid(inst) or inst._destroyed or inst._dying:
		return
	inst._dying = true
	if execute_event and inst._cls.has_destroy:
		inst.call(&"_destroy")
	if inst._cls.has_cleanup:
		inst.call(&"_cleanup")
	_mark_dead(inst)


func _mark_dead(inst: GMObject) -> void:
	if inst._destroyed:
		return
	inst._destroyed = true
	if inst == level_manager:
		level_manager = null
	if inst._active_idx >= 0:
		_active_remove(inst)
	if inst._active:
		var p: int = inst.object_index
		while p >= 0:
			_n_active[p] -= 1
			p = _compatibility.classes[p].parent_id
	_collision.remove(inst)
	if inst._grid_dirty:
		_collision.remove_dirty(inst)
		inst._grid_dirty = false
	_dead.append(inst)
	_lists_dirty = true


func _sweep() -> void:
	if _dead.is_empty():
		return
	var movers_dirty: bool = false
	for inst: GMObject in _dead:
		instances.erase(inst)
		var p: int = inst.object_index
		while p >= 0:
			(_pools[p] as Array).erase(inst)
			p = _compatibility.classes[p].parent_id
		_presentation.remove_instance(inst, inst.depth)
		if inst._mv:
			movers_dirty = true
		_inactive_nogrid.erase(inst)
		inst.queue_free()
	_dead.clear()
	if movers_dirty:
		var keep: Array[GMObject] = []
		for inst: GMObject in _movers:
			if not inst._destroyed:
				keep.append(inst)
		_movers = keep


func instance_exists(obj: Variant) -> bool:
	if typeof(obj) == TYPE_OBJECT:
		return (
			is_instance_valid(obj)
			and obj is GMObject
			and not (obj as GMObject)._destroyed
			and (obj as GMObject)._active
		)
	if obj == null:
		return false
	var id: int = int(obj)
	if id == GMCompatibility.all:
		return _count_active_all() > 0
	if id < 0 or id >= _compatibility.classes.size():
		return false
	return _n_active[id] > 0


func instance_number(obj: int) -> int:
	if obj == GMCompatibility.all:
		return _count_active_all()
	if obj < 0 or obj >= _compatibility.classes.size():
		return 0
	return _n_active[obj]


func _count_active_all() -> int:
	return _active_list.size()


func instance_find(obj: int, n: int) -> GMObject:
	if n < 0:
		return null
	var pool: Array = instances
	if obj != GMCompatibility.all:
		if obj < 0 or obj >= _pools.size() or n >= _n_active[obj]:
			return null
		pool = _pools[obj]
	for inst: GMObject in pool:
		if inst._active and not inst._destroyed:
			if n == 0:
				return inst
			n -= 1
	return null


func with_list(obj: Variant) -> Array:
	if typeof(obj) == TYPE_OBJECT:
		if not is_instance_valid(obj) or not (obj is GMObject):
			return []
		var o: GMObject = obj
		return [o] if not o._destroyed and o._active else []
	if obj == null:
		return []
	var id: int = int(obj)
	var out: Array = []
	if id == GMCompatibility.all:
		for inst: GMObject in _active_list:
			if not inst._destroyed:
				out.append(inst)
		return out
	if id < 0 or id >= _compatibility.classes.size():
		return out
	for inst: GMObject in _pools[id]:
		if inst._active and not inst._destroyed:
			out.append(inst)
	return out


func instance_furthest(px: float, py: float, obj: Variant) -> GMObject:
	var best: GMObject = null
	var bd: float = -1.0
	for inst: GMObject in with_list(obj):
		var d: float = (inst.x - px) * (inst.x - px) + (inst.y - py) * (inst.y - py)
		if d > bd:
			bd = d
			best = inst
	return best


func instance_nearest(px: float, py: float, obj: Variant) -> GMObject:
	var best: GMObject = null
	var bd: float = INF
	for inst: GMObject in with_list(obj):
		var d: float = (inst.x - px) * (inst.x - px) + (inst.y - py) * (inst.y - py)
		if d < bd:
			bd = d
			best = inst
	return best


func variable_instance_exists(inst: Variant, var_name: String) -> bool:
	if not (inst is Object) or not is_instance_valid(inst):
		return false
	return var_name in inst and (inst as Object).get(var_name) != null


func show_debug_message(v: Variant) -> void:
	print(_compatibility.string(v))




func _set_active(inst: GMObject, flag: bool) -> void:
	if inst._active == flag or inst._destroyed:
		return
	_flip(inst, flag)
	_flip_commit(flag)


func _active_add(inst: GMObject) -> void:
	if inst._active_idx >= 0:
		return
	inst._active_idx = _active_list.size()
	_active_list.append(inst)


func _active_remove(inst: GMObject) -> void:
	var idx: int = inst._active_idx
	if idx < 0:
		return
	var last: int = _active_list.size() - 1
	if idx != last:
		var moved: GMObject = _active_list[last]
		_active_list[idx] = moved
		moved._active_idx = idx
	_active_list.resize(last)
	inst._active_idx = -1


func _flip(inst: GMObject, flag: bool) -> void:
	if inst._active == flag:
		return
	inst._active = flag
	var oi: int = inst.object_index
	if _tmp_cnt[oi] == 0:
		_tmp_touched.append(oi)
	_tmp_cnt[oi] += 1
	if flag:
		_active_add(inst)
		if not inst._in_grid:
			_inactive_nogrid.erase(inst)
	else:
		_active_remove(inst)
		if not inst._in_grid:
			_inactive_nogrid[inst] = true


func _flip_commit(flag: bool) -> void:
	if _tmp_touched.is_empty():
		return
	for oi: int in _tmp_touched:
		var n: int = _tmp_cnt[oi] if flag else -_tmp_cnt[oi]
		_tmp_cnt[oi] = 0
		var p: int = oi
		while p >= 0:
			_n_active[p] += n
			p = _compatibility.classes[p].parent_id
	_tmp_touched.clear()
	_lists_dirty = true


func instance_deactivate_object(obj: Variant) -> void:
	if typeof(obj) == TYPE_OBJECT and not is_instance_valid(obj):
		return
	_collision.flush()
	if obj is GMObject:
		_set_active(obj, false)
		return
	if obj == null:
		return
	var id: int = int(obj)
	if id == GMCompatibility.all:
		var i: int = _active_list.size() - 1
		while i >= 0:
			var inst: GMObject = _active_list[i]
			if not inst._destroyed:
				_flip(inst, false)
			i -= 1
	elif id >= 0 and id < _compatibility.classes.size():
		if _n_active[id] <= 0:
			return
		# 只扫描当前活跃实例；休眠中的上千个地形无需逐个检查。
		if _active_list.size() < _pools[id].size():
			var i2: int = _active_list.size() - 1
			while i2 >= 0:
				var inst2: GMObject = _active_list[i2]
				if not inst2._destroyed and inst2._isa[id] != 0:
					_flip(inst2, false)
				i2 -= 1
		else:
			for inst3: GMObject in _pools[id]:
				if inst3._active and not inst3._destroyed:
					_flip(inst3, false)
	_flip_commit(false)


func instance_activate_object(obj: Variant) -> void:
	if typeof(obj) == TYPE_OBJECT and not is_instance_valid(obj):
		return
	if obj is GMObject:
		_set_active(obj, true)
		return
	if obj == null:
		return
	var id: int = int(obj)
	if id == GMCompatibility.all:
		for inst: GMObject in instances:
			if not inst._active and not inst._destroyed:
				_flip(inst, true)
	elif id >= 0 and id < _compatibility.classes.size():
		if _n_active[id] >= _pools[id].size():
			return
		for inst: GMObject in _pools[id]:
			if not inst._active and not inst._destroyed:
				_flip(inst, true)
	_flip_commit(true)


func instance_deactivate_all(notme: bool, me: GMObject) -> void:
	_collision.flush()
	var i: int = _active_list.size() - 1
	while i >= 0:
		var inst: GMObject = _active_list[i]
		if not inst._destroyed and (not notme or inst != me):
			_flip(inst, false)
		i -= 1
	_flip_commit(false)


func instance_activate_all() -> void:
	for inst: GMObject in instances:
		if not inst._active and not inst._destroyed:
			_flip(inst, true)
	_flip_commit(true)


func _in_region(inst: GMObject, left: float, top: float, w: float, h: float) -> bool:
	if inst._bb_dirty:
		inst._bb_update()
	return not (inst._br < left or inst._bl > left + w or inst._bbm < top or inst._bt > top + h)


func activate_for_regions(left: float, top: float, width: float, height: float) -> void:
	if not activation_region_provider.is_valid():
		instance_activate_region(left, top, width, height, true)
		return
	var windows: Array[Rect2] = activation_region_provider.call(Rect2(left, top, width, height))
	for window: Rect2 in windows:
		instance_activate_region(window.position.x, window.position.y, window.size.x, window.size.y, true)


func instance_activate_region(left: float, top: float, w: float, h: float, inside: bool) -> void:
	_collision.flush()
	var x0: int = floori(left * CollisionWorld.INV_CELL)
	var y0: int = floori(top * CollisionWorld.INV_CELL)
	var x1: int = floori((left + w) * CollisionWorld.INV_CELL)
	var y1: int = floori((top + h) * CollisionWorld.INV_CELL)
	var right: float = left + w
	var bottom: float = top + h
	if inside and (x1 - x0 + 1) * (y1 - y0 + 1) < instances.size():
		var grid: Dictionary = _collision.grid
		for gy: int in range(y0, y1 + 1):
			var row_key: int = ((gy + 32768) & 0xFFFFFFFF) << 32
			for gx: int in range(x0, x1 + 1):
				# 与 CollisionWorld._key 完全一致的 64 位键；内联避免每格一次静态函数调用。
				var c: Variant = grid.get(row_key | ((gx + 32768) & 0xFFFFFFFF))
				if c == null:
					continue
				var cell: Array[GMObject] = c
				for inst: GMObject in cell:
					if inst._active or inst._destroyed:
						continue
					if not (inst._br < left or inst._bl > right or inst._bbm < top or inst._bt > bottom):
						_flip(inst, true)
		if not _inactive_nogrid.is_empty():
			for inst2: GMObject in _inactive_nogrid.keys():
				if not inst2._active and _in_region(inst2, left, top, w, h):
					_flip(inst2, true)
		_flip_commit(true)
		return
	for inst: GMObject in instances:
		if inst._active or inst._destroyed:
			continue
		if _in_region(inst, left, top, w, h) == inside:
			_flip(inst, true)
	_flip_commit(true)


func _activation_windows(left: float, top: float, width: float, height: float) -> Array[Rect2]:
	if activation_region_provider.is_valid():
		var provided: Array[Rect2] = activation_region_provider.call(Rect2(left, top, width, height))
		if not provided.is_empty():
			return provided
	var fallback: Array[Rect2] = [Rect2(left, top, width, height)]
	return fallback


func _rects_hit(inst: GMObject, rects: Array[Rect2]) -> bool:
	for rect: Rect2 in rects:
		if not (
			inst._br < rect.position.x or inst._bl > rect.end.x
			or inst._bbm < rect.position.y or inst._bt > rect.end.y
		):
			return true
	return false


func _final_level_active(inst: GMObject, in_big: bool, in_small: bool) -> bool:
	var isa: PackedByteArray = inst._isa
	var state: bool = inst._active
	if isa[_id_solidtop] != 0:
		state = false
	if in_big:
		state = true
	if isa[_id_deactivation] != 0:
		state = false
	if in_big:
		state = true
	if isa[_id_modelbgo] != 0:
		state = false
	if isa[_id_sound_o] != 0:
		state = false
	if in_small:
		state = true
	return state


## 关卡管理器的地形/敌人激活序列每 2 帧执行一次。逐条执行会产生 3 次全区域
## 网格扫描和数百次“关掉又立刻唤醒”的抖动；这里按相同顺序推导最终状态，
## 只对真正改变状态的实例做一次翻转。
func refresh_level_regions(
	big_left: float, big_top: float, big_width: float, big_height: float,
	small_left: float, small_top: float, small_width: float, small_height: float
) -> void:
	if _id_solidtop < 0 or _id_deactivation < 0 or _id_modelbgo < 0 or _id_sound_o < 0:
		return
	_collision.flush()
	var big_rects: Array[Rect2] = _activation_windows(big_left, big_top, big_width, big_height)
	var small_rects: Array[Rect2] = _activation_windows(small_left, small_top, small_width, small_height)
	var isa_solid: int = _id_solidtop
	var isa_deact: int = _id_deactivation
	var isa_bgo: int = _id_modelbgo
	var isa_sound: int = _id_sound_o
	var big_one: bool = big_rects.size() == 1
	var small_one: bool = small_rects.size() == 1
	var b0: Rect2 = big_rects[0]
	var s0: Rect2 = small_rects[0]
	var b0l: float = b0.position.x
	var b0t: float = b0.position.y
	var b0r: float = b0.end.x
	var b0b: float = b0.end.y
	var s0l: float = s0.position.x
	var s0t: float = s0.position.y
	var s0r: float = s0.end.x
	var s0b: float = s0.end.y
	# 先处理需要休眠的活跃实例（倒序扫描，swap-remove 时不会漏项）。
	var i: int = _active_list.size() - 1
	while i >= 0:
		var inst: GMObject = _active_list[i]
		var isa: PackedByteArray = inst._isa
		var is_bgo: bool = isa[isa_bgo] != 0
		var is_sound: bool = isa[isa_sound] != 0
		var is_solid: bool = isa[isa_solid] != 0
		var is_deact: bool = isa[isa_deact] != 0
		if inst._destroyed or not (is_bgo or is_sound or is_solid or is_deact):
			i -= 1
			continue
		if inst._bb_dirty:
			inst._bb_update()
		var keep: bool
		if is_bgo or is_sound:
			# 模型 BGO / 声音对象最终只保留在视野小窗口内。
			if small_one:
				keep = not (inst._br < s0l or inst._bl > s0r or inst._bbm < s0t or inst._bt > s0b)
			else:
				keep = _rects_hit(inst, small_rects)
		else:
			# 实心地形与可休眠对象最终保留在大窗口内。
			if big_one:
				keep = not (inst._br < b0l or inst._bl > b0r or inst._bbm < b0t or inst._bt > b0b)
			else:
				keep = _rects_hit(inst, big_rects)
		if not keep:
			_flip(inst, false)
		i -= 1
	_flip_commit(false)
	# 再唤醒处于目标区域内、且最终应为活跃的休眠实例。
	_activation_stamp -= 1
	var stamp: int = _activation_stamp
	var grid: Dictionary = _collision.grid
	var scan_rects: Array[Rect2] = []
	scan_rects.assign(big_rects)
	var small_covered: bool = true
	for small_rect: Rect2 in small_rects:
		var covered: bool = false
		for big_rect: Rect2 in big_rects:
			if big_rect.encloses(small_rect):
				covered = true
				break
		if not covered:
			small_covered = false
			break
	if not small_covered:
		scan_rects.append_array(small_rects)
	var multiple_windows: bool = scan_rects.size() > 1
	var visited: Dictionary = {}
	for rect: Rect2 in scan_rects:
		var x0: int = floori(rect.position.x * CollisionWorld.INV_CELL)
		var y0: int = floori(rect.position.y * CollisionWorld.INV_CELL)
		var x1: int = floori(rect.end.x * CollisionWorld.INV_CELL)
		var y1: int = floori(rect.end.y * CollisionWorld.INV_CELL)
		var rl: float = rect.position.x
		var rt: float = rect.position.y
		var rr: float = rect.end.x
		var rb: float = rect.end.y
		for gy: int in range(y0, y1 + 1):
			var row_key: int = ((gy + 32768) & 0xFFFFFFFF) << 32
			for gx: int in range(x0, x1 + 1):
				var cell_key: int = row_key | ((gx + 32768) & 0xFFFFFFFF)
				if multiple_windows:
					if visited.has(cell_key):
						continue
					visited[cell_key] = true
				var c: Variant = grid.get(cell_key)
				if c == null:
					continue
				var cell2: Array[GMObject] = c
				for inst2: GMObject in cell2:
					if inst2._active or inst2._destroyed or inst2._qstamp == stamp:
						continue
					inst2._qstamp = stamp
					if inst2._bb_dirty:
						inst2._bb_update()
					var in_big: bool
					var in_small: bool
					if big_one:
						in_big = not (inst2._br < b0l or inst2._bl > b0r or inst2._bbm < b0t or inst2._bt > b0b)
					else:
						in_big = _rects_hit(inst2, big_rects)
					if small_one:
						in_small = not (inst2._br < s0l or inst2._bl > s0r or inst2._bbm < s0t or inst2._bt > s0b)
					else:
						in_small = _rects_hit(inst2, small_rects)
					var wake: bool
					if in_small:
						wake = true
					elif in_big:
						wake = inst2._isa[isa_bgo] == 0 and inst2._isa[isa_sound] == 0
					else:
						wake = false
					if wake:
						_flip(inst2, true)
	_flip_commit(true)
	if not _inactive_nogrid.is_empty():
		_activation_stamp -= 1
		var stamp2: int = _activation_stamp
		for inst3: GMObject in _inactive_nogrid.keys():
			if inst3._active or inst3._destroyed or inst3._qstamp == stamp2:
				continue
			inst3._qstamp = stamp2
			if inst3._bb_dirty:
				inst3._bb_update()
			if _final_level_active(inst3, _rects_hit(inst3, big_rects), _rects_hit(inst3, small_rects)):
				_flip(inst3, true)
		_flip_commit(true)


func instance_deactivate_region(
	left: float, top: float, w: float, h: float, inside: bool, notme: bool, me: GMObject
) -> void:
	_collision.flush()
	var i: int = _active_list.size() - 1
	while i >= 0:
		var inst: GMObject = _active_list[i]
		if not inst._destroyed and (not notme or inst != me):
			if _in_region(inst, left, top, w, h) == inside:
				_flip(inst, false)
		i -= 1
	_flip_commit(false)




func _list_add(inst: GMObject) -> void:
	_act.append(inst)
	var m: int = inst._cls.list_mask
	if m == 0:
		return
	if m & 1:
		_l_step_begin.append(inst)
	if m & 2:
		_l_step.append(inst)
	if m & 4:
		_l_step_end.append(inst)
	if m & 8:
		_l_alarm.append(inst)
	if m & 16:
		_l_coll.append(inst)
	if m & 32:
		if not inst._cls.mouse_inst.is_empty():
			_l_mouse.append(inst)
		if not inst._cls.mouse_global.is_empty():
			_l_mouse_global.append(inst)
	if m & 64:
		_l_key.append(inst)
	if m & 128:
		_l_other.append(inst)
	if m & 256:
		_l_anim_end.append(inst)


func _refresh_lists() -> void:
	if not _lists_dirty:
		return
	_lists_dirty = false
	_act = []
	_l_step_begin = []
	_l_step = []
	_l_step_end = []
	_l_alarm = []
	_l_coll = []
	_l_mouse = []
	_l_mouse_global = []
	_l_key = []
	_l_other = []
	_l_anim_end = []
	if _active_list.size() > 1:
		# 恢复按创建序号排序，保证同阶段事件顺序与原版一致。
		_active_list.sort_custom(_compare_uid)
		for index: int in _active_list.size():
			_active_list[index]._active_idx = index
	for inst: GMObject in _active_list:
		if not inst._destroyed:
			if inst._cls.list_mask == 0:
				_act.append(inst)
			else:
				_list_add(inst)


func _phase_begin() -> int:
	_refresh_lists()
	var c: int = _create_counter
	_create_counter += 1
	return c




func tick(automatic_presentation: bool = false) -> void:
	var guard: int = 0
	while guard < 10:
		guard += 1
		step_once(automatic_presentation)
		if _pending_room < 0:
			break
		var r: int = _pending_room
		_pending_room = -1
		_switch_room(r)
	if _quit_requested:
		_request_quit.call()


# gdlint:disable=max-returns
func step_once(automatic_presentation: bool = false) -> void:
	tick_count += 1
	_update_editor_flag()
	current_time = float(tick_count) * 1000.0 / GMCompatibility.room_speed
	_input.begin_step()
	_phase_remember_and_animate()
	if _pending_room >= 0:
		_sweep()
		return
	_refresh_lists()
	_run_list(_l_step_begin, &"_step_begin")
	if _pending_room >= 0:
		_sweep()
		return
	_phase_alarm()
	if _pending_room >= 0:
		_sweep()
		return
	_phase_keyboard()
	_phase_mouse()
	if _pending_room >= 0:
		_sweep()
		return
	_refresh_lists()
	_run_list(_l_step, &"_step")
	if _pending_room >= 0:
		_sweep()
		return
	_phase_positions()
	_phase_other()
	if _pending_room >= 0:
		_sweep()
		return
	_phase_collision()
	if _pending_room >= 0:
		_sweep()
		return
	_refresh_lists()
	_run_list(_l_step_end, &"_step_end")
	if _pending_room >= 0:
		_sweep()
		return
	_particles.update_all()
	_sweep()
	if automatic_presentation and _presentation.interpolation_auto:
		_presentation.update_interpolation_target()
	# 自动运行时由渲染帧前的 frame_pre_draw 回调重建绘制指令：
	# 低帧率设备上一次渲染可能跑 2 个物理步，按步重建会白白多做一倍绘制工作。
	# 手动 tick（测试/截图）仍同步绘制，保证调用方立刻拿到绘制状态。
	if not automatic_presentation:
		draw_frame()


# gdlint:enable=max-returns
static func _compare_uid(p: GMObject, q: GMObject) -> bool:
	return p._uid < q._uid


static func _sort_by_uid_desc_small(items: Array) -> void:
	for i: int in range(1, items.size()):
		var current: GMObject = items[i]
		var key: int = current._uid
		var j: int = i - 1
		while j >= 0 and (items[j] as GMObject)._uid < key:
			items[j + 1] = items[j]
			j -= 1
		items[j + 1] = current


## 碰撞候选通常只有几个；插入排序避免 sort_custom 的 Callable 调用开销。
static func _sort_by_uid_small(items: Array) -> void:
	if items.size() > 32:
		items.sort_custom(_compare_uid)
		return
	for i: int in range(1, items.size()):
		var current: GMObject = items[i]
		var key: int = current._uid
		var j: int = i - 1
		while j >= 0 and (items[j] as GMObject)._uid > key:
			items[j + 1] = items[j]
			j -= 1
		items[j + 1] = current


func _run_list(list: Array[GMObject], method: StringName) -> void:
	var c: int = _create_counter
	_create_counter += 1
	for inst: GMObject in list:
		if inst._cc > c or inst._destroyed or not inst._active:
			continue
		var cls: GMClass = inst._cls
		if cls.scanned:
			if not cls.methods.has(method):
				continue
		elif not inst.has_method(method):
			continue
		other = inst
		if inst._has_actor_context:
			inst._enter_actor_context()
		inst.call(method)
		if inst._has_actor_context:
			inst._exit_actor_context()
		other = null
		if _pending_room >= 0:
			return


func _phase_remember_and_animate() -> void:
	var c: int = _phase_begin()
	var sprites: Array[GMSprite] = _compatibility.sprites
	for inst: GMObject in _act:
		if inst._advance_animation(sprites) and inst._cc <= c:
			other = inst
			if inst._has_actor_context:
				inst._enter_actor_context()
			inst.call(&"_animation_end")
			if inst._has_actor_context:
				inst._exit_actor_context()
			other = null
		if _pending_room >= 0:
			return


func _phase_alarm() -> void:
	var c: int = _phase_begin()
	for inst: GMObject in _l_alarm:
		if inst._cc > c or inst._destroyed or not inst._active:
			continue
		for a: int in inst._cls.alarms:
			var al: float = float(int(inst.alarm[a]))
			if al >= 0.0:
				al -= 1.0
				inst.alarm[a] = al
			if al == 0.0:
				other = inst
				if inst._has_actor_context:
					inst._enter_actor_context()
				inst.call(GMCompatibility.ALARM_NAMES[a])
				if inst._has_actor_context:
					inst._exit_actor_context()
				other = null
				if _pending_room >= 0:
					return


func _phase_keyboard() -> void:
	if not _input.keyboard_check_pressed(GMCompatibility.vk_anykey):
		return
	var c: int = _phase_begin()
	for inst: GMObject in _l_key:
		if _input.is_ui_modal_blocked():
			return
		if inst._cc > c or inst._destroyed or not inst._active:
			continue
		var kp: Dictionary = inst._cls.keypress
		for vk: int in kp:
			if vk == GMCompatibility.vk_anykey or _input.keyboard_check_pressed(vk):
				inst.call(kp[vk])
				if _input.is_ui_modal_blocked():
					return


func _phase_mouse() -> void:
	if _input.is_ui_modal_blocked():
		return
	if _l_mouse.is_empty() and _l_mouse_global.is_empty() and not _lists_dirty:
		return
	var c: int = _phase_begin()
	var mx: float = mouse_x()
	var my: float = mouse_y()
	var none_down: bool = _input.mouse_check_button(GMCompatibility.mb_none)
	_collision.flush()
	# 只有指针所在格子里的实例（以及上一 tick 悬停中的实例）可能命中 point_test，
	# 逐个遍历全部带鼠标事件的实例在大关卡里非常昂贵。
	var candidates: Array[GMObject] = []
	for b: GMObject in _collision._collect(mx, my, mx, my):
		if b._cc > c or b._destroyed or not b._active or b._cls.mouse_inst.is_empty():
			continue
		if b._bb_dirty:
			b._bb_update()
		if _collision.point_test(b, mx, my, true) and not candidates.has(b):
			candidates.append(b)
	var kept_over: Array[GMObject] = []
	for b: GMObject in _mouse_over_list:
		if not is_instance_valid(b) or b._destroyed or not b._active or b._cc > c:
			continue
		kept_over.append(b)
		if not b._cls.mouse_inst.is_empty() and not candidates.has(b):
			candidates.append(b)
	_mouse_over_list = kept_over
	if candidates.size() > 1:
		_sort_by_uid_desc_small(candidates)
	for inst: GMObject in candidates:
		if _input.is_ui_modal_blocked():
			return
		if inst._cc > c or inst._destroyed or not inst._active:
			continue
		var m: Dictionary = inst._cls.mouse_inst
		if m.is_empty():
			continue
		if inst._bb_dirty:
			inst._bb_update()
		if _collision.point_test(inst, mx, my, true):
			for b: int in range(1, 4):
				if _input.mouse_check_button(b) and m.has(b - 1):
					inst.call(m[b - 1])
				if _input.mouse_check_button_pressed(b) and m.has(b + 3):
					inst.call(m[b + 3])
				if _input.mouse_check_button_released(b) and m.has(b + 6):
					inst.call(m[b + 6])
			if _input.is_ui_modal_blocked():
				return
			if none_down and m.has(3):
				inst.call(m[3])
			if not inst._mouse_over:
				inst._mouse_over = true
				if not _mouse_over_list.has(inst):
					_mouse_over_list.append(inst)
				if m.has(10):
					inst.call(m[10])
		elif inst._mouse_over:
			inst._mouse_over = false
			_mouse_over_list.erase(inst)
			if m.has(11):
				inst.call(m[11])
	for inst: GMObject in _l_mouse_global:
		if _input.is_ui_modal_blocked():
			return
		if inst._cc > c or inst._destroyed or not inst._active:
			continue
		var g: Dictionary = inst._cls.mouse_global
		if g.is_empty():
			continue
		for b: int in range(1, 4):
			if _input.mouse_check_button(b) and g.has(49 + b):
				inst.call(g[49 + b])
			if _input.mouse_check_button_pressed(b) and g.has(52 + b):
				inst.call(g[52 + b])
			if _input.mouse_check_button_released(b) and g.has(55 + b):
				inst.call(g[55 + b])
		if _input.mouse_wheel_up() and g.has(60):
			inst.call(g[60])
		if _input.mouse_wheel_down() and g.has(61):
			inst.call(g[61])


func _phase_positions() -> void:
	for inst: GMObject in _movers:
		if inst._destroyed or not inst._active:
			continue
		if inst.friction != 0.0 or inst.gravity != 0.0:
			inst._adapt_speed()
		if inst.hspeed != 0.0 or inst.vspeed != 0.0:
			inst.x += inst.hspeed
			inst.y += inst.vspeed
		if inst.path_index >= 0:
			if paths.step(inst) and inst._cls.has_path_end and not inst._destroyed:
				inst.call(&"_path_end")


func _phase_other() -> void:
	_refresh_lists()
	if _l_other.is_empty():
		return
	var c: int = _phase_begin()
	for inst: GMObject in _l_other:
		if inst._cc > c or inst._destroyed or not inst._active:
			continue
		if inst._bb_dirty:
			inst._bb_update()
		var cls: GMClass = inst._cls
		if cls.has_outside_room:
			var outside: bool = (
				inst._br < 0.0
				or inst._bl > _renderer.camera.room_width
				or inst._bbm < 0.0
				or inst._bt > _renderer.camera.room_height
			)
			if outside and not inst._was_outside:
				inst._was_outside = true
				if inst._has_actor_context:
					inst._enter_actor_context()
				inst.call(&"_outside_room")
				if inst._has_actor_context:
					inst._exit_actor_context()
			else:
				inst._was_outside = outside
		if (
			cls.has_outside_view0
			and _renderer.camera.view_enabled
			and _renderer.camera.view_visible[0]
			and not inst._destroyed
		):
			if inst._bb_dirty:
				inst._bb_update()
			if (
				inst._br < _renderer.camera.camera_get_view_x(0)
				or inst._bl > _renderer.camera.camera_get_view_x(0) + _renderer.camera.camera_get_view_width(0)
				or inst._bbm < _renderer.camera.camera_get_view_y(0)
				or inst._bt > _renderer.camera.camera_get_view_y(0) + _renderer.camera.camera_get_view_height(0)
			):
				if inst._has_actor_context:
					inst._enter_actor_context()
				inst.call(&"_outside_view_0")
				if inst._has_actor_context:
					inst._exit_actor_context()


func _coll_most_specific(cls: GMClass, other_cls: GMClass, target: int) -> bool:
	if cls.collisions.size() < 2:
		return true
	for h: Array in cls.collisions:
		var t2: int = h[0]
		if t2 != target and other_cls.is_a[t2] != 0 and _compatibility.classes[t2].is_a[target] != 0:
			return false
	return true


func _phase_collision() -> void:
	_refresh_lists()
	if _l_coll.is_empty():
		return
	var c: int = _phase_begin()
	var fired: Dictionary = _fired_pairs
	fired.clear()
	for a: GMObject in _l_coll:
		if a._cc > c or a._destroyed or not a._active:
			continue
		for h: Array in a._cls.collisions:
			var target: int = h[0]
			if _n_active[target] == 0:
				continue
			if a._destroyed or not a._active:
				break
			if not a._cls.guarded_collisions.is_empty() and a._cls.guarded_collisions.has(h[1]):
				if a.call(&"_skip_collision_event", target, h[1]):
					continue
			_collision.flush()
			if a._bb_dirty:
				a._bb_update()
			if a._mask_spr == null:
				break
			var cands: Array = []
			if _n_active[target] <= 8:
				# 目标类活跃实例很少（例如马里奥）：直接查目标池/活跃集合，
				# 避免为每个地形块都做一次网格重叠收集再过滤。
				if _pools[target].size() <= _active_list.size():
					for b: GMObject in _pools[target]:
						if not b._active or b._destroyed or b._cc > c:
							continue
						if b != a and not (
							b._bl >= a._br + 1.0 or b._br + 1.0 <= a._bl
							or b._bt >= a._bbm + 1.0 or b._bbm + 1.0 <= a._bt
						):
							cands.append(b)
				else:
					for b: GMObject in _active_list:
						if not b._active or b._destroyed or b._cc > c or b._isa[target] == 0:
							continue
						if b != a and not (
							b._bl >= a._br + 1.0 or b._br + 1.0 <= a._bl
							or b._bt >= a._bbm + 1.0 or b._bbm + 1.0 <= a._bt
						):
							cands.append(b)
			else:
				for b: GMObject in _collision.overlapping(a):
					if b != a and b._active and not b._destroyed and b._cc <= c and b._cls.is_a[target] != 0:
						cands.append(b)
			if cands.is_empty():
				continue
			if cands.size() > 1:
				_sort_by_uid_small(cands)
			for b: GMObject in cands:
				if a._bb_dirty:
					a._bb_update()
				if b._bb_dirty:
					b._bb_update()
				if not _collision.pair_test(a, b):
					continue
				if not _coll_most_specific(a._cls, b._cls, target):
					continue
				var key: int = (a._uid << 40) | (b._uid << 10) | (target & 1023)
				if fired.has(key):
					continue
				fired[key] = true
				other = b
				var ctx_a: GMObject = a if a._has_actor_context else (b if b._has_actor_context else null)
				if ctx_a != null:
					ctx_a._enter_actor_context()
				a.call(h[1], b)
				if ctx_a != null:
					ctx_a._exit_actor_context()
				for hb: Array in b._cls.collisions:
					if a._cls.is_a[hb[0]] != 0 and _coll_most_specific(b._cls, a._cls, hb[0]):
						var key2: int = (b._uid << 40) | (a._uid << 10) | (int(hb[0]) & 1023)
						if not fired.has(key2):
							fired[key2] = true
							other = a
							var ctx_b: GMObject = b if b._has_actor_context else (a if a._has_actor_context else null)
							if ctx_b != null:
								ctx_b._enter_actor_context()
							b.call(hb[1], a)
							if ctx_b != null:
								ctx_b._exit_actor_context()
				other = null
				if _pending_room >= 0:
					return




func update_view_follow() -> void:
	_presentation.set_camera_follow(
		Vector2(_renderer.camera.camera_get_view_x(0), _renderer.camera.camera_get_view_y(0))
	)
	var t: Variant = _renderer.camera.camera_get_view_target(_renderer.camera.view_camera[0])
	var inst: GMObject = null
	if typeof(t) == TYPE_OBJECT and not is_instance_valid(t):
		return
	if t is GMObject:
		if instance_exists(t):
			inst = t
	elif t != null and int(t) >= 0:
		var l: Array = with_list(int(t))
		if not l.is_empty():
			inst = l[0]
	if inst != null:
		var cam: int = _renderer.camera.view_camera[0]
		var visual_target: Vector2 = Vector2(inst.x, inst.y)
		if _presentation.tracked_actor != null:
			visual_target += inst._presentation_camera_bias(tick_count)
		var follow: Vector2 = _renderer.camera.camera_follow_position(cam, visual_target.x, visual_target.y)
		_presentation.set_camera_follow(follow)
		_renderer.camera.camera_follow(cam, inst.x, inst.y)


func room_goto(r: int) -> void:
	if r < 0 or r >= _compatibility.room_defs.size():
		push_error("GM.room_goto: invalid room %d" % r)
		return
	_pending_room = r


func room_goto_next() -> void:
	room_goto(room + 1)


func room_restart() -> void:
	room_goto(room)


func room_exists(r: int) -> bool:
	return r >= 0 and r < _compatibility.room_defs.size()


func room_get_name(r: int) -> String:
	return _compatibility.room_defs[r]["name"] if room_exists(r) else "<undefined>"


func game_end() -> void:
	if _quit_requested:
		return
	_quit_requested = true
	for inst: GMObject in with_list(GMCompatibility.all):
		if inst._cls.has_game_end:
			inst.call(&"_game_end")
	_quit_requested = true


func game_start(first_room: int) -> void:
	_switch_room(first_room)


func _switch_room(r: int) -> void:
	_presentation.clear_tracking()
	if room >= 0:
		for inst: GMObject in with_list(GMCompatibility.all):
			if inst._cls.has_room_end:
				inst.call(&"_room_end")
		for inst: GMObject in instances.duplicate():
			if not inst.persistent and not inst._destroyed:
				if inst._cls.has_cleanup:
					inst.call(&"_cleanup")
				_mark_dead(inst)
		GM.audio_stop_loops()
		_sweep()
	room = r
	var def: Dictionary = _compatibility.room_defs[r]
	_renderer.camera.room_width = float(def["width"])
	_renderer.camera.room_height = float(def["height"])
	room_persistent = bool(def["persistent"])
	_layer_manager.load_room_layers(def.get("layers", []))
	var setup: Variant = room_setup.get(def["name"])
	if setup != null:
		(setup as Callable).call()
	for it: Dictionary in def["instances"]:
		var inst: GMObject = _spawn(float(it["x"]), float(it["y"]), float(it["depth"]), int(it["object"]), it)
		var code: Variant = room_inst_code.get(it["name"])
		if code != null and not inst._destroyed:
			(code as Callable).call(inst)
	var rc: Variant = room_code.get(def["name"])
	if rc != null:
		(rc as Callable).call()
	if not _game_started:
		_game_started = true
		for inst: GMObject in with_list(GMCompatibility.all):
			if inst._cls.has_game_start:
				inst.call(&"_game_start")
	var room_start_index: int = 0
	while room_start_index < _active_list.size():
		var inst: GMObject = _active_list[room_start_index]
		room_start_index += 1
		if not inst._destroyed and inst._cls.has_room_start:
			other = inst
			inst.call(&"_room_start")
			other = null


func reset_for_test() -> void:
	_presentation.clear_tracking()
	for inst: GMObject in instances.duplicate():
		_mark_dead(inst)
	_sweep()
	_renderer.clear_surfaces()
	_renderer.dynamic_sprites.dispose()
	_collision.clear()
	_presentation.clear_instances()
	_particles.reset()
	_movers.clear()
	_inactive_nogrid.clear()
	_fired_pairs.clear()
	_lists_dirty = true
	level_editor = false
	level_manager = null
	_pending_room = -1
	room = -1
	_game_started = false
	tick_count = 0
	_create_counter = 0
	_renderer.camera.camera_set_view_pos(0, 0.0, 0.0)
	_renderer.camera.camera_set_view_target(0, GMCompatibility.noone)
