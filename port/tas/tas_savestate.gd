class_name TasSavestate
extends RefCounted
## TAS 快照引擎：把 GM 运行时的完整状态序列化成可恢复的数据。
##
## 快照内容：全部实例（含脚本变量与动态字段）、RuntimeLoop 记账、G 全局、
## 相机、输入路由、随机数状态与表现层标量。恢复时按相同的 setter 语义重放，
## 因此派生值（hspeed/vspeed/speed/direction）会自动收敛到一致状态。
##
## 取舍：粒子与图层视差属于纯视觉状态，恢复时不回退（粒子清空、背景继续
## 从当前帧滚动）；音频不回退。这与其他模拟器的 savestate 行为一致。

const REF_KEY: String = "@tas_inst"
const SPRITE_KEY: String = "@tas_spr"
const SKIP_VALUE: Dictionary = {"@skip": true}

## 捕获时由 TasManager 注入的簿记信息（录制帧号 / 回放帧号 / 模式）。
var meta: Dictionary = {}


# ------------------------------------------------------------------
# 序列化
# ------------------------------------------------------------------

static func capture() -> Dictionary:
	var runtime: RuntimeLoop = GM.runtime
	var input: InputRouter = GM.runtime._input
	var snap: Dictionary = {}
	snap["meta"] = {}
	snap["runtime"] = _capture_runtime(runtime)
	snap["instances"] = _capture_instances(runtime)
	snap["g_tree"] = _capture_object_tree(G)
	snap["rng"] = {"seed": runtime._compatibility._rng.seed, "state": runtime._compatibility._rng.state}
	snap["camera"] = _serialize_vars(GM.renderer.camera)
	snap["presentation"] = _capture_presentation(runtime._presentation)
	snap["input"] = _capture_input(input)
	snap["paths"] = _serialize_vars(runtime.paths)
	return snap


static func _capture_runtime(runtime: RuntimeLoop) -> Dictionary:
	var data: Dictionary = {}
	data["tick_count"] = runtime.tick_count
	data["current_time"] = runtime.current_time
	data["room"] = runtime.room
	data["room_persistent"] = runtime.room_persistent
	# room_code/room_inst_code/room_setup 存的是 Callable，无法序列化也不属于
	# 游戏状态（随房间定义重建），因此不入快照。
	data["_next_uid"] = runtime._next_uid
	data["_create_counter"] = runtime._create_counter
	data["_game_started"] = runtime._game_started
	data["_activation_stamp"] = runtime._activation_stamp
	data["_fired_pairs"] = _copy_value(runtime._fired_pairs, {})
	data["_pending_room"] = runtime._pending_room
	data["level_editor"] = runtime.level_editor
	data["level_manager"] = _ref_of(runtime.level_manager)
	data["other"] = _ref_of(runtime.other)
	data["_id_solidtop"] = runtime._id_solidtop
	data["_id_deactivation"] = runtime._id_deactivation
	data["_id_modelbgo"] = runtime._id_modelbgo
	data["_id_sound_o"] = runtime._id_sound_o
	return data


static func _capture_instances(runtime: RuntimeLoop) -> Array:
	var out: Array = []
	var spr_ids: Dictionary = {}
	for inst: GMObject in runtime.instances:
		var rec: Dictionary = {}
		rec["obj"] = inst.object_index
		rec["uid"] = inst._uid
		rec["vars"] = _serialize_vars(inst)
		var metas: Dictionary = {}
		for meta_name: StringName in inst.get_meta_list():
			var meta_value: Variant = inst.get_meta(meta_name)
			if meta_value is bool or meta_value is int or meta_value is float \
					or meta_value is String or meta_value is StringName:
				metas[str(meta_name)] = meta_value
		rec["metas"] = metas
		for field: String in ["_uid", "_cc", "_mv", "_active", "_dying", "_room_inst_name"]:
			rec[field] = inst.get(field)
		out.append(rec)
	return out


static func _capture_presentation(presentation: PresentationController) -> Dictionary:
	return {
		"interpolation_auto": presentation.interpolation_auto,
		"interpolation_profile": presentation.interpolation_profile,
		"interpolation_camera_smoothing": presentation.interpolation_camera_smoothing,
		"integer_pixel_scale": presentation.integer_pixel_scale,
		"gm_discrete_frames": presentation.gm_discrete_frames,
		"tracked_actor": _ref_of(presentation.tracked_actor),
	}


static func _capture_input(input: InputRouter) -> Dictionary:
	var data: Dictionary = {}
	for field: String in [
		"_physical_keys", "_virtual_counts", "_key_down", "_key_pressed", "_key_released",
		"_key_pend_press", "_key_pend_release", "_mb_down", "_mb_pressed", "_mb_released",
		"_mb_pend_press", "_mb_pend_release",
	]:
		data[field] = input.get(field).duplicate()
	data["_virtual_sources"] = _copy_value(input._virtual_sources, {})
	data["_any_pressed"] = input._any_pressed
	data["_any_released"] = input._any_released
	data["_wheel_up"] = input._wheel_up
	data["_wheel_down"] = input._wheel_down
	data["_wheel_pend_up"] = input._wheel_pend_up
	data["_wheel_pend_down"] = input._wheel_pend_down
	data["keyboard_lastkey"] = input.keyboard_lastkey
	data["keyboard_key"] = input.keyboard_key
	data["keyboard_string"] = input.keyboard_string
	data["_blocked"] = input.is_ui_modal_blocked()
	data["_pad_down"] = _copy_value(input._pad_down, {})
	data["_pad_prev"] = _copy_value(input._pad_prev, {})
	data["_joy_buttons"] = _copy_value(input._joy_buttons, {})
	data["_joy_axes"] = _copy_value(input._joy_axes, {})
	data["_external_slots"] = _copy_value(input._external_slots, {})
	var slots: Array = []
	for frame: PlayerInputFrame in input.slot_frames:
		slots.append({
			"seq": frame.seq, "held": frame.held, "pressed": frame.pressed,
			"released": frame.released, "_pending": frame._pending,
			"_pending_pressed": frame._pending_pressed, "_pending_released": frame._pending_released,
		})
	data["slot_frames"] = slots
	return data


## 收集一个对象上全部可写脚本变量（含 GMObject._changed_fields 的动态字段）。
static func _serialize_vars(target: Object) -> Dictionary:
	var vars: Dictionary = {}
	for prop: Dictionary in target.get_property_list():
		var usage: int = int(prop.get("usage", 0))
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0 or usage & PROPERTY_USAGE_READ_ONLY != 0:
			continue
		var name: String = prop["name"]
		if name == "script" or name == "meta":
			continue
		vars[name] = _copy_value(target.get(name), {})
	return vars


# ------------------------------------------------------------------
# 全局状态树：G 及其嵌套数据对象（config/session/level/editor/PlayerState…）
# ------------------------------------------------------------------

## 深度优先捕获 root 与全部嵌套数据对象的脚本变量；路径键用于恢复时定位。
static func _capture_object_tree(root: Object) -> Dictionary:
	var out: Dictionary = {}
	_walk_capture(root, "", out, {})
	return out


static func _walk_capture(obj: Object, path: String, out: Dictionary, visited: Dictionary) -> void:
	var id: int = obj.get_instance_id()
	if visited.has(id):
		return
	visited[id] = true
	out[path] = _serialize_vars(obj)
	for prop: Dictionary in obj.get_property_list():
		var usage: int = int(prop.get("usage", 0))
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0 or usage & PROPERTY_USAGE_READ_ONLY != 0:
			continue
		var name: String = prop["name"]
		if name == "script" or name == "meta":
			continue
		_walk_capture_value(obj.get(name), path, name, out, visited)


static func _walk_capture_value(
	value: Variant, path: String, name: String, out: Dictionary, visited: Dictionary
) -> void:
	var child_path: String = path + "/" + name if not path.is_empty() else name
	if value is RefCounted:
		_walk_capture(value, child_path, out, visited)
	elif value is Array:
		for i: int in value.size():
			_walk_capture_value(value[i], child_path + "/" + str(i), "", out, visited)
	elif value is Dictionary:
		for key: Variant in value:
			_walk_capture_value(value[key], child_path + "/" + str(key), "", out, visited)


static func _restore_object_tree(root: Object, tree: Dictionary, inst_map: Dictionary) -> void:
	for path: String in tree:
		var target: Object = _navigate(root, path)
		if target != null:
			_restore_vars(target, tree[path], inst_map)


static func _navigate(root: Object, path: String) -> Object:
	if path.is_empty():
		return root
	var current: Object = root
	for part: String in path.split("/"):
		if current == null:
			return null
		if part.is_valid_int():
			var index: int = int(part)
			var container: Variant = current
			if container is Array and index >= 0 and index < (container as Array).size():
				var next: Variant = container[index]
				current = next if next is Object else null
			else:
				return null
		else:
			var value: Variant = current.get(part)
			current = value if value is Object else null
	return current


# ------------------------------------------------------------------
# 值拷贝 / 引用替换
# ------------------------------------------------------------------

static func _ref_of(inst: GMObject) -> Variant:
	return null if inst == null else {REF_KEY: inst._uid}


static func _copy_value(value: Variant, spr_ids: Dictionary) -> Variant:
	if value == null or value is bool or value is int or value is float or value is String \
			or value is StringName or value is Vector2 or value is Vector2i or value is Vector3 \
			or value is Vector3i or value is Vector4 or value is Rect2 or value is Rect2i \
			or value is Color or value is Transform2D or value is Transform3D or value is Quaternion \
			or value is Basis or value is Plane or value is AABB or value is Projection:
		return value
	if value is GMObject:
		return _ref_of(value)
	if value is GMSprite:
		var index: int = _sprite_index(value, spr_ids)
		return null if index < 0 else {SPRITE_KEY: index}
	if value is Array:
		# 类型化对象数组（如 Array[GMObject]）会被元素替换破坏类型，统一降级
		# 为普通数组；恢复时通过 assign() 按目标属性类型重新收敛。
		var out: Array = []
		out.resize(value.size())
		for i: int in value.size():
			out[i] = _copy_value(value[i], spr_ids)
			if out[i] is Dictionary and out[i].has("@skip"):
				# 元素不可序列化（Callable 等）：整个容器跳过，保留当前值。
				return SKIP_VALUE
		return out
	if value is Dictionary:
		var dict: Dictionary = {}
		for key: Variant in value:
			dict[key] = _copy_value(value[key], spr_ids)
			if dict[key] is Dictionary and dict[key].has("@skip"):
				return SKIP_VALUE
		return dict
	if value is PackedByteArray or value is PackedInt32Array or value is PackedInt64Array \
			or value is PackedFloat32Array or value is PackedFloat64Array \
			or value is PackedStringArray or value is PackedVector2Array \
			or value is PackedVector3Array or value is PackedColorArray:
		return value.duplicate()
	# 其余 Object/RefCounted/Callable/RID 等无法安全序列化，用哨兵标记；恢复时
	# 跳过，避免把 null 写进类型化属性导致崩溃。
	return SKIP_VALUE


static func _sprite_index(sprite: GMSprite, spr_ids: Dictionary) -> int:
	var key: int = sprite.get_instance_id()
	if spr_ids.has(key):
		return int(spr_ids[key])
	var index: int = GM.sprites.find(sprite)
	spr_ids[key] = index
	return index


# ------------------------------------------------------------------
# 恢复
# ------------------------------------------------------------------

static func restore(snap: Dictionary) -> void:
	var runtime: RuntimeLoop = GM.runtime
	var inst_map: Dictionary = _rebuild_instances(runtime, snap.get("instances", []))
	_restore_runtime(runtime, snap.get("runtime", {}), inst_map)
	_restore_presentation(runtime._presentation, snap.get("presentation", {}), inst_map)
	_restore_object_tree(G, snap.get("g_tree", {}), inst_map)
	_restore_vars(runtime._renderer.camera, snap.get("camera", {}), inst_map)
	_restore_vars(runtime.paths, snap.get("paths", {}), inst_map)
	var rng: Dictionary = snap.get("rng", {})
	if rng.has("seed"):
		runtime._compatibility._rng.seed = int(rng["seed"])
		runtime._compatibility._rng.state = int(rng.get("state", 0))
	_restore_input(runtime._input, snap.get("input", {}))
	# 收尾：重建碰撞网格与阶段列表。
	for inst: GMObject in runtime.instances:
		# 网格字典在恢复开始时已清空；快照里的 _in_grid/_gx 坐标全部失效，
		# 必须强制重新入格，否则 flush 会误判“位置未变”而跳过。
		inst._in_grid = false
		inst._grid_dirty = true
		runtime._collision.add_dirty(inst)
	runtime._collision.flush()
	runtime._lists_dirty = true
	# 恢复跟踪对象：手动输入模式下的快照可能没有跟踪目标，按提供者重新定位。
	if runtime._presentation.tracked_actor == null:
		runtime._presentation.update_interpolation_target()
	# 立即同步重建绘制指令：恢复过程中 clear_tracking 会清空全部画布项，
	# 手动输入模式下渲染帧回调不会重绘，画面会一直黑到下一次 tick（回档黑屏）。
	runtime.draw_frame()


static func _rebuild_instances(runtime: RuntimeLoop, records: Array) -> Dictionary:
	_tas_clear_instances(runtime)
	var inst_map: Dictionary = {}
	for rec: Dictionary in records:
		var obj: int = int(rec.get("obj", -1))
		if not runtime.object_exists(obj):
			continue
		var c: GMClass = runtime.class_of(obj)
		var inst: GMObject = c.gd.new() as GMObject
		inst._cls = c
		inst._isa = c.is_a
		inst.object_index = obj
		inst._uid = int(rec.get("uid", 0))
		inst.x = 0.0
		inst.y = 0.0
		inst._cc = int(rec.get("_cc", 0))
		inst._mv = false
		inst._active = bool(rec.get("_active", true))
		inst._dying = bool(rec.get("_dying", false))
		inst._room_inst_name = str(rec.get("_room_inst_name", ""))
		runtime.instances.append(inst)
		var pool_id: int = obj
		while pool_id >= 0:
			(runtime._pools[pool_id] as Array).append(inst)
			pool_id = runtime._compatibility.classes[pool_id].parent_id
		runtime._inst_root.add_child(inst)
		inst_map[inst._uid] = inst
	# 呈现层：按创建顺序重新登记。
	for inst: GMObject in runtime.instances:
		runtime._presentation.add_instance(inst)
	# 脚本变量（setter 语义重放，派生速度值自动收敛）。
	for rec: Dictionary in records:
		var inst: GMObject = inst_map.get(int(rec.get("uid", 0)))
		if inst == null:
			continue
		_restore_vars(inst, rec.get("vars", {}), inst_map)
		var metas: Dictionary = rec.get("metas", {})
		for meta_name: String in metas:
			inst.set_meta(StringName(meta_name), metas[meta_name])
	# 活跃计数与 mover 列表。
	runtime._n_active.fill(0)
	var actives: Array[GMObject] = []
	for inst: GMObject in runtime.instances:
		inst._active_idx = -1
		if inst._active:
			actives.append(inst)
	for index: int in actives.size():
		var inst: GMObject = actives[index]
		inst._active_idx = index
		var p: int = inst.object_index
		while p >= 0:
			runtime._n_active[p] += 1
			p = runtime._compatibility.classes[p].parent_id
	runtime._active_list.clear()
	runtime._active_list.assign(actives)
	runtime._movers.clear()
	for inst: GMObject in runtime.instances:
		if inst._mv:
			runtime.register_mover(inst)
	return inst_map


static func _tas_clear_instances(runtime: RuntimeLoop) -> void:
	for inst: GMObject in runtime.instances.duplicate():
		if is_instance_valid(inst):
			inst.free()
	runtime.instances.clear()
	runtime._active_list.clear()
	runtime.level_manager = null
	runtime.other = null
	for pool: Array in runtime._pools:
		pool.clear()
	runtime._n_active.fill(0)
	runtime._dead.clear()
	runtime._movers.clear()
	runtime._inactive_nogrid.clear()
	runtime._tmp_touched.clear()
	runtime._tmp_cnt.fill(0)
	runtime._act.clear()
	runtime._l_step_begin.clear()
	runtime._l_step.clear()
	runtime._l_step_end.clear()
	runtime._l_alarm.clear()
	runtime._l_coll.clear()
	runtime._l_mouse.clear()
	runtime._l_key.clear()
	runtime._l_other.clear()
	runtime._l_anim_end.clear()
	runtime._fired_pairs.clear()
	runtime._presentation.clear_instances()
	runtime._presentation.clear_tracking()
	runtime._collision.clear()
	runtime._collision.dirty.clear()


static func _restore_runtime(runtime: RuntimeLoop, data: Dictionary, inst_map: Dictionary) -> void:
	runtime.tick_count = int(data.get("tick_count", 0))
	runtime.current_time = float(data.get("current_time", 0.0))
	runtime.room = int(data.get("room", -1))
	runtime.room_persistent = bool(data.get("room_persistent", false))
	runtime._next_uid = int(data.get("_next_uid", 1))
	runtime._create_counter = int(data.get("_create_counter", 0))
	runtime._game_started = bool(data.get("_game_started", true))
	runtime._activation_stamp = int(data.get("_activation_stamp", 0))
	runtime._fired_pairs = _paste_value(data.get("_fired_pairs", {}), inst_map)
	runtime._pending_room = -1
	runtime.level_editor = bool(data.get("level_editor", false))
	runtime.level_manager = _paste_ref(data.get("level_manager"), inst_map)
	runtime.other = _paste_ref(data.get("other"), inst_map)
	runtime._id_solidtop = int(data.get("_id_solidtop", -1))
	runtime._id_deactivation = int(data.get("_id_deactivation", -1))
	runtime._id_modelbgo = int(data.get("_id_modelbgo", -1))
	runtime._id_sound_o = int(data.get("_id_sound_o", -1))


static func _restore_presentation(
	presentation: PresentationController, data: Dictionary, inst_map: Dictionary
) -> void:
	presentation.interpolation_auto = bool(data.get("interpolation_auto", true))
	presentation.interpolation_profile = bool(data.get("interpolation_profile", false))
	presentation.interpolation_camera_smoothing = bool(data.get("interpolation_camera_smoothing", true))
	presentation.integer_pixel_scale = bool(data.get("integer_pixel_scale", false))
	presentation.gm_discrete_frames = bool(data.get("gm_discrete_frames", false))
	presentation.tracked_actor = _paste_ref(data.get("tracked_actor"), inst_map)


static func _restore_input(input: InputRouter, data: Dictionary) -> void:
	for field: String in [
		"_physical_keys", "_virtual_counts", "_key_down", "_key_pressed", "_key_released",
		"_key_pend_press", "_key_pend_release", "_mb_down", "_mb_pressed", "_mb_released",
		"_mb_pend_press", "_mb_pend_release",
	]:
		var value: Variant = data.get(field)
		if value is PackedByteArray:
			var target: PackedByteArray = input.get(field)
			target.resize(value.size())
			for i: int in value.size():
				target[i] = value[i]
			input.set(field, target)
	var virtual_sources: Dictionary[int, int] = {}
	var virtual_raw: Dictionary = data.get("_virtual_sources", {})
	for key: Variant in virtual_raw:
		virtual_sources[int(key)] = int(virtual_raw[key])
	input._virtual_sources = virtual_sources
	input._any_pressed = bool(data.get("_any_pressed", false))
	input._any_released = bool(data.get("_any_released", false))
	input._wheel_up = bool(data.get("_wheel_up", false))
	input._wheel_down = bool(data.get("_wheel_down", false))
	input._wheel_pend_up = bool(data.get("_wheel_pend_up", false))
	input._wheel_pend_down = bool(data.get("_wheel_pend_down", false))
	input.keyboard_lastkey = int(data.get("keyboard_lastkey", 0))
	input.keyboard_key = int(data.get("keyboard_key", 0))
	input.keyboard_string = str(data.get("keyboard_string", ""))
	input.set_ui_modal_blocked(bool(data.get("_blocked", false)))
	input._pad_down = _paste_value(data.get("_pad_down", {}), {})
	input._pad_prev = _paste_value(data.get("_pad_prev", {}), {})
	var joy_buttons: Dictionary[Vector2i, bool] = {}
	var joy_raw: Dictionary = data.get("_joy_buttons", {})
	for key: Variant in joy_raw:
		joy_buttons[Vector2i(key.x, key.y)] = bool(joy_raw[key])
	input._joy_buttons = joy_buttons
	var joy_axes: Dictionary[Vector2i, float] = {}
	var axes_raw: Dictionary = data.get("_joy_axes", {})
	for key: Variant in axes_raw:
		joy_axes[Vector2i(key.x, key.y)] = float(axes_raw[key])
	input._joy_axes = joy_axes
	var external_slots: Dictionary[int, bool] = {}
	var external_raw: Dictionary = data.get("_external_slots", {})
	for key: Variant in external_raw:
		external_slots[int(key)] = bool(external_raw[key])
	input._external_slots = external_slots
	var slots: Array = data.get("slot_frames", [])
	for i: int in mini(slots.size(), input.slot_frames.size()):
		var frame: PlayerInputFrame = input.slot_frames[i]
		var rec: Dictionary = slots[i]
		frame.seq = int(rec.get("seq", 0))
		frame.held = int(rec.get("held", 0))
		frame.pressed = int(rec.get("pressed", 0))
		frame.released = int(rec.get("released", 0))
		frame._pending = int(rec.get("_pending", 0))
		frame._pending_pressed = int(rec.get("_pending_pressed", 0))
		frame._pending_released = int(rec.get("_pending_released", 0))


## 把快照变量写回对象：保留目标属性的容器类型（typed Array 通过 assign 收敛）。
static func _restore_vars(target: Object, vars: Dictionary, inst_map: Dictionary) -> void:
	for name: String in vars:
		var pasted: Variant = _paste_value(vars[name], inst_map)
		if pasted == null or (pasted is Dictionary and pasted.has("@skip")):
			continue  # 无法序列化或本来为空的引用，保留当前值
		var current: Variant = target.get(name)
		if current is Array and pasted is Array and current.is_typed():
			if current.get_typed_builtin() == TYPE_OBJECT:
				var filtered: Array = []
				for item: Variant in pasted:
					if item is Object:
						filtered.append(item)
				current.assign(filtered)
			else:
				current.assign(pasted)
		else:
			target.set(name, pasted)


static func _paste_value(value: Variant, inst_map: Dictionary) -> Variant:
	if value == null or value is bool or value is int or value is float or value is String \
			or value is StringName or value is Vector2 or value is Vector2i or value is Vector3 \
			or value is Vector3i or value is Vector4 or value is Rect2 or value is Rect2i \
			or value is Color or value is Transform2D or value is Transform3D or value is Quaternion \
			or value is Basis or value is Plane or value is AABB or value is Projection:
		return value
	if value is Dictionary:
		if value.has(REF_KEY):
			return inst_map.get(int(value[REF_KEY]))
		if value.has(SPRITE_KEY):
			var index: int = int(value[SPRITE_KEY])
			return GM.sprites[index] if index >= 0 and index < GM.sprites.size() else null
		var dict: Dictionary = {}
		for key: Variant in value:
			dict[key] = _paste_value(value[key], inst_map)
		return dict
	if value is Array:
		var out: Array = []
		out.resize(value.size())
		for i: int in value.size():
			out[i] = _paste_value(value[i], inst_map)
		return out
	if value is PackedByteArray or value is PackedInt32Array or value is PackedInt64Array \
			or value is PackedFloat32Array or value is PackedFloat64Array \
			or value is PackedStringArray or value is PackedVector2Array \
			or value is PackedVector3Array or value is PackedColorArray:
		return value.duplicate()
	return null


static func _paste_ref(value: Variant, inst_map: Dictionary) -> GMObject:
	if value is Dictionary and value.has(REF_KEY):
		return inst_map.get(int(value[REF_KEY]))
	return null
