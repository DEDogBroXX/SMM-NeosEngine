extends Node
## TAS 工具完整链路测试：录制 → 快照 → 编辑 → 导出 → 重置 → 导入 → 回放，
## 验证确定性回放与savestate往返的像素级一致。
## 运行：godot --headless --path port res://tests/test_tas.tscn

var _fails: int = 0
var _checks: int = 0


func ok(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		printerr("FAIL ", msg)


func _mario() -> GMObject:
	return GM.instance_find(A.obj_mario, 0)


func _load_level() -> void:
	GM.auto_tick = false
	GM._reset_for_test()
	GM.random_set_seed(1)
	GM.game_start(A.rm_logo)
	var src: String = ProjectSettings.globalize_path("res://").path_join("../docs/samples/3.5.1level1.swe")
	GM.directory_create(G.directorio)
	var dst: String = GM._fix_path(G.directorio + "3.5.1level1.swe")
	DirAccess.copy_absolute(src, dst)
	G.levelguardabot = "3.5.1level1.swe"
	G.nm_play = 0.0
	GM.room_goto(A.rm_guardabot_play)
	GM.tick()
	var p: GMObject = GM.instance_find(A.obj_persistent, 0)
	p.alarm[4] = -1.0
	var n: int = 0
	while n < 400 and not GM.instance_exists(A.obj_mario):
		GM.tick()
		n += 1
	var m: GMObject = _mario()
	while n < 400 and (m == null or not m._active):
		GM.tick()
		n += 1
		m = _mario()
	ok(m != null and m._active, "开场结束后 Mario 已激活（等了 %d 步）" % n)
	for i: int in 30:
		GM.tick()


func _record_pass() -> Dictionary:
	_load_level()
	var m: GMObject = _mario()
	ok(m != null, "录制前 obj_mario 存在")
	GM.tas.toggle_record()
	ok(GM.tas.mode == TasManager.Mode.RECORD, "录制模式已启动")
	var mid: Vector2 = Vector2.ZERO
	for i: int in 90:
		# 保守输入：只短促走一小段并跳一次，确保马里奥在整个录制中存活。
		if i == 5:
			GM.keyboard_key_press(int(G.derecha))
		if i == 15:
			GM.keyboard_key_release(int(G.derecha))
		if i == 20:
			GM.keyboard_key_press(int(G.saltar))
		if i == 23:
			GM.keyboard_key_release(int(G.saltar))
		GM.tick()
		if not is_instance_valid(m) or m._destroyed:
			ok(false, "录制中 Mario 消失（帧 %d）" % i)
			return {"mid": mid, "end": Vector2.ZERO}
		if i == 59:
			mid = Vector2(m.x, m.y)
		if i == 60:
			GM.tas.save_state(5)
			ok(GM.tas.has_state(5), "第 60 帧已保存槽位 5 快照")
	GM.tas.stop_all()
	ok(GM.tas.mode == TasManager.Mode.IDLE, "录制停止后回到空闲")
	ok(GM.tas.frames.size() == 90, "录制 90 帧（实际 %d）" % GM.tas.frames.size())
	var active_frames: int = 0
	for frame: PackedInt32Array in GM.tas.frames:
		if not frame.is_empty():
			active_frames += 1
	ok(active_frames > 10, "录到有效的按键帧（%d）" % active_frames)
	ok(is_instance_valid(m) and not m._destroyed, "录制结束时 Mario 存活")
	var end_pos: Vector2 = Vector2(m.x, m.y)
	ok(end_pos != Vector2.ZERO, "采样到终点位置")
	ok(GM.tas.level_hint == "3.5.1level1.swe", "记录来源关卡（%s）" % GM.tas.level_hint)
	# 快照往返：读档恢复到第 60 帧状态，再从第 60 帧续放，终点应与原始一致。
	GM.tas.load_state(5)
	var restored: GMObject = _mario()
	ok(restored != null and not restored._destroyed, "快照恢复后 obj_mario 存在")
	var after_load: Vector2 = Vector2(restored.x, restored.y)
	ok(after_load == mid, "读档后 Mario 位置与存档时一致 (%s vs %s)" % [after_load, mid])
	ok(GM.runtime.tick_count == int(GM.tas.savestates[5]["meta"]["tick"]), "读档恢复 tick 计数")
	var err: String = GM.tas.start_playback(60)
	ok(err.is_empty(), "从第 60 帧续放成功")
	while GM.tas.mode == TasManager.Mode.PLAY:
		GM.tick()
	var resumed_pos: Vector2 = Vector2(_mario().x, _mario().y)
	ok(resumed_pos == end_pos, "续放 30 帧后位置与原始一致 (%s vs %s)" % [resumed_pos, end_pos])
	return {"mid": mid, "end": end_pos}


## 手动输入（虚拟手柄）：勾选按键 → 逐帧注入并录制；模态 UI 屏蔽不得吞掉注入输入。
func _manual_input_pass() -> void:
	_load_level()
	var right_key: int = int(G.derecha)
	var jump_key: int = int(G.saltar)
	ok(right_key > 0 and jump_key > 0, "方向/跳跃键配置有效（%d / %d）" % [right_key, jump_key])
	var start_x: float = _mario().x
	var err: String = GM.tas.start_manual_input()
	ok(err.is_empty() and GM.tas.manual_active, "TAS 手动输入已开启")
	ok(GM.tas.mode == TasManager.Mode.RECORD, "手动输入自动开始录制")
	ok(not GM.auto_tick, "手动输入暂停自动运行等待逐帧")
	GM.tas.toggle_manual_key(right_key)
	ok(GM.tas.manual_key(right_key), "按键已勾选")
	GM.tas.step_manual(6)
	ok(GM.tas.frames.size() == 6, "逐帧 6 步录制 6 帧（实际 %d）" % GM.tas.frames.size())
	ok(GM.tas.frames[0].has(right_key), "录制帧包含勾选项")
	ok(_mario().x > start_x, "手动注入让马里奥向右移动")
	GM.tas.clear_manual_keys()
	ok(GM.tas.manual_keys.is_empty(), "清空后没有勾选按键")
	GM.tas.toggle_manual_key(jump_key)
	GM.set_ui_modal_blocked(true)
	GM.tas.step_manual(3)
	ok(GM.keyboard_check(jump_key), "模态屏蔽下注入按键仍可读取")
	ok(GM.tas.frames.size() == 9, "模态屏蔽下逐帧仍继续录制")
	ok(GM.tas.frames[6].has(jump_key), "录到跳跃按键")
	GM.set_ui_modal_blocked(false)
	GM.tas.clear_manual_keys()
	GM.tas.stop_manual_input()
	ok(not GM.tas.manual_active and GM.tas.mode == TasManager.Mode.IDLE, "退出输入结束录制")

	_load_level()
	ok(NativeUI.show_tas_input(), "TAS 输入浮窗可以打开")
	ok(NativeUI.has_tas_input() and GM.tas.manual_active, "浮窗与手动输入会话绑定")
	ok(NativeUI.find_child("TasInputWindow", true, false) != null, "浮窗包含手柄窗口")
	GM.tas.toggle_manual_key(right_key)
	GM.tas.step_manual(1)
	ok(GM.tas.frames.size() == 1, "浮窗打开时逐帧可录制")
	NativeUI.close_tas_input()
	ok(not NativeUI.has_tas_input() and not GM.tas.manual_active, "关闭浮窗同时结束手动输入")
	await get_tree().process_frame
	ok(NativeUI.find_child("TasInputWindow", true, false) == null, "关闭后手柄窗口已移除")


## RNG 种子控制：设置后游戏随机源可复现，进入关卡自动重播种。
func _rng_input_pass() -> void:
	_load_level()
	GM.tas.set_rng_seed(12345)
	ok(GM.tas.rng_seed_active and GM.tas.rng_seed == 12345, "RNG 种子已设置")
	ok(GM.runtime._compatibility._rng.seed == 12345, "游戏随机源已按种子播种")
	var seq_a: Array[float] = []
	for i: int in 8:
		seq_a.append(GM.random(1.0))
	GM.tas.set_rng_seed(12345)
	var seq_b: Array[float] = []
	for i: int in 8:
		seq_b.append(GM.random(1.0))
	ok(seq_a == seq_b, "同种子随机序列完全一致（可复现）")
	GM.tas.set_rng_seed(777)
	GM.room_goto(A.rm_logo)
	GM.tick()
	GM.room_goto(A.rm_guardabot_play)
	GM.tick()
	ok(GM.runtime._compatibility._rng.seed == 777, "进入游玩关卡自动重设种子")
	GM.tas.clear_rng_seed()
	ok(not GM.tas.rng_seed_active, "清除种子后恢复随机播种")
	# 录制几帧，给自动播放测试提供可回放录像与起始快照。
	var record_err: String = GM.tas.start_manual_input()
	if record_err.is_empty():
		for i: int in 3:
			GM.tas.step_manual(1)
		GM.tas.stop_manual_input()
	ok(GM.tas.frames.size() > 0 and not GM.tas.start_snapshot.is_empty(),
		"种子测试结束已补录回放素材")


## 自动播放：开启开关后进入游玩关卡自动开始回放，完整跑完回空闲。
func _auto_play_pass() -> void:
	ok(GM.tas.frames.size() > 0, "自动播放测试：已有可回放录像（%d 帧）" % GM.tas.frames.size())
	ok(not GM.tas.start_snapshot.is_empty(), "自动播放测试：起始快照存在")
	GM.tas.stop_all()
	GM.auto_tick = false
	GM.room_goto(A.rm_logo)
	GM.tick()
	ok(GM.runtime.room == A.rm_logo, "已离开游玩关卡")
	GM.tas.set_auto_play(true)
	ok(GM.tas.auto_play, "自动播放已开启")
	ok(GM.tas.mode == TasManager.Mode.IDLE, "不在关卡内不会误触发回放")
	GM.room_goto(A.rm_guardabot_play)
	GM.tick()
	# 开场卡片（obj_mariostart）播放期间处于待命，不立即恢复快照。
	if GM.instance_exists(A.obj_mariostart):
		ok(GM.tas.mode == TasManager.Mode.IDLE and GM.tas._pending_playback_frame >= 0,
			"开场卡片播放中不注入按键（待命）")
		for inst: GMObject in GM.with_list(A.obj_mariostart):
			inst.instance_destroy()
		GM.tick()
	ok(GM.tas.mode == TasManager.Mode.PLAY, "进入关卡自动开始回放")
	var steps: int = 0
	while GM.tas.mode == TasManager.Mode.PLAY and steps < 400:
		GM.tick()
		steps += 1
	ok(GM.tas.mode == TasManager.Mode.IDLE, "自动回放完整跑完（%d 步）" % steps)
	ok(GM.tas.auto_play, "回放结束后自动播放开关保持开启")
	# 回放结束后不卡住：引擎继续运行，输入路由交还玩家。
	ok(GM.auto_tick, "回放结束后引擎继续运行（不卡住）")
	ok(not GM.runtime._input.is_ui_modal_blocked(), "回放结束后输入不被模态锁阻塞")
	ok(GM.runtime._input.tas_override_active == false, "回放结束后按键注入已关闭")
	GM.tas.set_auto_play(false)
	ok(not GM.tas.auto_play, "自动播放已关闭")


## 进关自动手柄：开关开启后进入游玩关卡第一时间接管输入（录制+暂停待步进）。
func _auto_manual_pass() -> void:
	GM.tas.stop_all()
	GM.auto_tick = false
	GM.room_goto(A.rm_logo)
	GM.tick()
	ok(GM.runtime.room == A.rm_logo, "自动手柄测试：已离开游玩关卡")
	GM.tas.set_auto_manual(true)
	ok(GM.tas.auto_manual, "进关自动手柄已开启")
	ok(not GM.tas.manual_active, "不在关卡内不会误触发手动输入")
	# 开关写进持久设置：重启游戏后仍保持开启。
	var persistent: GMObject = GM.instance_find(A.obj_persistent, 0)
	ok(persistent != null, "自动手柄测试：常驻对象存在")
	if persistent != null:
		var cfg: ConfigFile = ConfigFile.new()
		var cfg_err: Error = cfg.load("user://settings.cfg")
		ok(cfg_err == OK and bool(cfg.get_value("settings", "tas_auto_manual", false)),
			"进关自动手柄开关已写入持久设置")
	# 模拟从关卡机器人选关进入：每次选关都会复位标志并重演开场演出。
	G.mariostart = 0.0
	GM.room_goto(A.rm_guardabot_play)
	GM.tick()
	ok(GM.instance_exists(A.obj_mariostart), "进关出现开场演出")
	var start_inst: GMObject = GM.instance_find(A.obj_mariostart, 0)
	ok(start_inst != null and start_inst.alarm[1] >= 100.0,
		"自动手柄开启时开场演出时长保持原样（未被压缩跳过）")
	ok(not GM.tas.manual_active, "开场演出期间 TAS 虚拟手柄不弹出")
	for inst: GMObject in GM.with_list(A.obj_mariostart):
		inst.instance_destroy()
	GM.tick()
	await get_tree().physics_frame
	await get_tree().physics_frame
	ok(GM.tas.manual_active, "演出结束后第一时间开启 TAS 虚拟手柄")
	ok(GM.tas.mode == TasManager.Mode.RECORD, "自动手柄同步开始录制")
	ok(not GM.auto_tick, "引擎暂停等待逐帧步进")
	await get_tree().physics_frame
	await get_tree().physics_frame
	ok(NativeUI.has_tas_input(), "自动模式下虚拟手柄浮窗自动出现")
	# 用户在本关内主动关掉浮窗（退出输入/返回键）：只隐藏本关浮窗，
	# 不能把「进关自动手柄」开关带关（否则退出重进关卡就不会自动接管了）。
	NativeUI.close_tas_input(true)
	ok(GM.tas.auto_manual, "用户关窗不会关闭进关自动手柄开关")
	ok(not GM.tas.manual_active, "用户关窗结束手动输入")
	await get_tree().physics_frame
	await get_tree().physics_frame
	ok(not NativeUI.has_tas_input(), "本关内关窗后不会立刻弹回")
	# 退出关卡再重新进入：开关仍为开启，浮窗必须再次自动弹出并接管输入。
	GM.room_goto(A.rm_logo)
	GM.tick()
	await get_tree().physics_frame
	await get_tree().physics_frame
	ok(GM.tas.auto_manual, "离开关卡后进关自动手柄开关保持开启")
	ok(not NativeUI.has_tas_input(), "离开关卡后浮窗保持隐藏")
	G.mariostart = 0.0
	GM.room_goto(A.rm_guardabot_play)
	GM.tick()
	ok(not GM.tas.manual_active, "重新进入关卡演出期间不弹出")
	for inst: GMObject in GM.with_list(A.obj_mariostart):
		inst.instance_destroy()
	GM.tick()
	await get_tree().physics_frame
	await get_tree().physics_frame
	ok(GM.tas.manual_active, "重新进入关卡演出结束后再次第一时间接管输入")
	await get_tree().physics_frame
	await get_tree().physics_frame
	ok(NativeUI.has_tas_input(), "重新进入关卡浮窗再次自动弹出")
	# 手动输入优先：同时开启自动播放时不会被回放抢走。
	GM.tas.set_auto_play(true)
	ok(GM.tas.mode == TasManager.Mode.RECORD and GM.tas.manual_active,
		"自动播放与自动手柄并存时手柄优先")
	GM.tas.set_auto_play(false)
	GM.tas.set_auto_manual(false)
	ok(not GM.tas.auto_manual, "进关自动手柄已关闭")
	NativeUI.close_tas_input()
	ok(not NativeUI.has_tas_input() and not GM.tas.manual_active, "关闭浮窗结束手动输入")


## 回档黑屏回归：读档恢复时必须同步重建绘制状态，不再黑屏等下一次 tick。
func _restore_draw_pass() -> void:
	_load_level()
	var m: GMObject = _mario()
	ok(m != null, "回档黑屏测试：关卡已加载")
	for i: int in 30:
		GM.tick()
	GM.tas.save_state(3)
	for i: int in 5:
		GM.tick()
	GM.tas.load_state(3)
	var presentation: PresentationController = GM.runtime._presentation
	ok(presentation._has_actor_sample, "回档后绘制状态已同步重建（无黑屏窗口）")
	ok(is_instance_valid(presentation.tracked_actor), "回档后跟踪对象有效")
	var bucket_count: int = 0
	for key: Variant in presentation._buckets:
		bucket_count += (presentation._buckets[key] as Array).size()
	ok(bucket_count > 0, "回档后存在可绘制实例（%d 个）" % bucket_count)
	var restored: GMObject = _mario()
	ok(restored != null and not restored._destroyed, "回档后 obj_mario 存在")


func _ready() -> void:
	GM.auto_tick = false
	GM.tas.delete_tas_file("tas_selftest.smtas")
	var reference: Dictionary = _record_pass()

	# 导出 → 完全重置 → 只从 logo 房间重新启动 → 导入 → 整段回放。
	var files_before: int = GM.tas.list_tas_files().size()
	var export_err: String = GM.tas.export_tas("tas_selftest")
	ok(export_err.is_empty(), "TAS 导出成功")
	ok(GM.tas.list_tas_files().size() == files_before + 1, "TAS 文件出现在列表中")
	GM.auto_tick = false
	GM._reset_for_test()
	GM.game_start(A.rm_logo)
	GM.tick()
	ok(GM.tas.mode == TasManager.Mode.IDLE, "game_start 自动停止 TAS")
	var import_err: String = GM.tas.import_tas("tas_selftest.smtas")
	ok(import_err.is_empty(), "TAS 导入成功（%s）" % GM.tas.last_error)
	ok(GM.tas.frames.size() == 90, "导入 90 帧")
	ok(not GM.tas.start_snapshot.is_empty(), "导入包含起始快照")
	# 纯按键回放：手动复现录制时的载关时序（等开场卡结束、马里奥激活并
	# 稳定 30 tick），对齐种子后跨会话确定性复现。
	GM.random_set_seed(1)
	GM.directory_create(G.directorio)
	var dst2: String = GM._fix_path(G.directorio + "3.5.1level1.swe")
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://").path_join("../docs/samples/3.5.1level1.swe"), dst2)
	G.levelguardabot = "3.5.1level1.swe"
	G.nm_play = 0.0
	GM.room_goto(A.rm_guardabot_play)
	GM.tick()
	var p2: GMObject = GM.instance_find(A.obj_persistent, 0)
	p2.alarm[4] = -1.0
	var n2: int = 0
	while n2 < 400 and not GM.instance_exists(A.obj_mario):
		GM.tick()
		n2 += 1
	var m2: GMObject = _mario()
	while n2 < 400 and (m2 == null or not m2._active):
		GM.tick()
		n2 += 1
		m2 = _mario()
	ok(m2 != null and m2._active, "导入回放：开场结束后 Mario 已激活（等了 %d 步）" % n2)
	for i: int in 30:
		GM.tick()
	var play_err: String = GM.tas.start_playback(0)
	ok(play_err.is_empty(), "导入后开始整段回放（房间已就绪）")
	while GM.tas.mode == TasManager.Mode.PLAY:
		GM.tick()
	ok(GM.runtime.room == A.rm_guardabot_play, "回放进行中位于游玩关卡")
	var final_mario: GMObject = _mario()
	ok(final_mario != null and not final_mario._destroyed, "回放后 obj_mario 存在")
	if final_mario == null or final_mario._destroyed:
		print("tas tests: %d checks, %d failed" % [_checks, _fails])
		await GM._quit_for_test(1)
		return
	var final_pos: Vector2 = Vector2(final_mario.x, final_mario.y)
	ok(final_pos == reference["end"], "跨会话回放终点一致 (%s vs %s)" % [final_pos, reference["end"]])
	ok(GM.tas.status_text() == "", "回放结束后状态清空")

	# 时间轴编辑。
	GM.tas.truncate_frames(50)
	ok(GM.tas.frames.size() == 50, "截断到 50 帧")
	GM.tas.insert_blank(10, 5)
	ok(GM.tas.frames.size() == 55, "插入 5 个空白帧后 55 帧")
	ok(GM.tas.frames[10].is_empty(), "插入的帧是空白帧")
	GM.tas.delete_frames(10, 5)
	ok(GM.tas.frames.size() == 50, "删除后回到 50 帧")

	# 变速。
	GM.tas.set_speed(0.25)
	ok(Engine.time_scale == 0.25, "减速到 0.25x")
	GM.tas.speed_up()
	ok(Engine.time_scale == 0.5, "加速一档到 0.5x")
	GM.tas.reset_speed()
	ok(Engine.time_scale == 1.0, "复位到 1x")

	await _manual_input_pass()

	_rng_input_pass()
	_auto_play_pass()
	await _auto_manual_pass()
	_restore_draw_pass()

	# 清理测试文件。
	GM.tas.delete_tas_file("tas_selftest.smtas")
	ok(GM.tas.list_tas_files().size() == files_before, "测试文件已删除")

	print("tas tests: %d checks, %d failed" % [_checks, _fails])
	await GM._quit_for_test(1 if _fails > 0 else 0)
