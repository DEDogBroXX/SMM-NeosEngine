extends Node
## 第 10 批：TAS 录制→回放→点创作→退出重进 的全链路回归。
##
## 曾有两个真实缺陷（均由快照重建引发）：
## 1. TasSavestate._rebuild_instances 只注册精确对象的池子，祖先池
##    （obj_parent_save 等）变空 → 回创作后 with_list 找不到资源，
##    visible 无法恢复，表现为“建的东西全没了”、重进创作卡死。
## 2. Godot meta（PLAYTEST_INSTANCE）不入快照 → 试玩克隆体清不掉。
## 本测试逐项覆盖：录制期间相机跟随、回放期间相机跟随、回放后创作
## 内容完整可见、试玩克隆体清理、退出重进创作不卡死。

var _checks: int = 0
var _fails: int = 0


func ok(value: bool, message: String) -> void:
	_checks += 1
	if not value:
		_fails += 1
		printerr("FAIL ", message)


func ticks(count: int) -> void:
	for i: int in count:
		GM.tick()


func first(obj: int) -> Variant:
	return GM.instance_find(obj, 0)


func _key(code: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	GM._input(event)



func _hidden_ground_count() -> int:
	var hidden: int = 0
	for inst: GMObject in GM.instances:
		if not inst._destroyed and inst.object_index == A.obj_ground and not inst.visible:
			hidden += 1
	return hidden


func _live_of(obj: int) -> int:
	var count: int = 0
	for inst: GMObject in GM.instances:
		if not inst._destroyed and inst.object_index == obj:
			count += 1
	return count


func _ready() -> void:
	GM.auto_tick = false
	GM._reset_for_test()
	GM.game_start(A.rm_logo)
	first(A.obj_persistent).alarm[4] = -1.0
	G.my1 = "editor-test"
	G.levelguardabot = ""
	GM.room_goto(A.rm_editor)
	GM.tick()
	ticks(100)
	ok(GM.room == A.rm_editor and first(A.obj_levelmanager).editor == 1.0, "editor ready")
	for px: int in range(64, 1600, 16):
		GM.instance_create(float(px), 400.0, A.obj_ground)
	GM.instance_create(700.0, 384.0, A.obj_goomba_res)
	G.select_resource = A.obj_resource_empty

	# 先做一次普通试玩往返作为对照
	var toggle: GMObject = first(A.obj_creator_jugar_editar)
	toggle._user_2()
	ticks(100)
	toggle.return_to_editor()
	ticks(100)
	ok(_hidden_ground_count() == 0, "normal playtest roundtrip keeps every ground visible")
	# 再次进入试玩
	toggle._user_2()
	ticks(100)
	ok(first(A.obj_levelmanager).editor == 0.0, "playtest active")
	ok(GM.instance_exists(A.obj_mario), "mario spawned")

	# 录制：按住右方向 + 跳
	var cam0: float = GM.camera_get_view_x(0)
	var tas: TasManager = GM.tas
	tas.toggle_record()
	ok(tas.mode == TasManager.Mode.RECORD, "recording")
	_key(KEY_D, true)
	for i: int in 90:
		GM.tick()
		if i % 10 == 0:
			var lm: GMObject = first(A.obj_levelmanager)
			print("DBG t=%d room=%d mario=%s lm.x=%s follow=%s fallow=%s cam=%.1f" % [
				i, GM.runtime.room, str(first(A.obj_mario)), str(lm.x),
				str(lm.follow), str(lm.fallow_mario), GM.camera_get_view_x(0)])
	_key(KEY_D, false)
	ticks(2)
	tas.toggle_record()
	ok(tas.mode == TasManager.Mode.IDLE, "recording stopped")
	ok(_live_of(A.obj_goomba_res) == 1, "record start keeps the placed resource")
	ok(tas.frames.size() >= 80, "frames captured: %d" % tas.frames.size())
	var lm_end: float = first(A.obj_levelmanager).x
	ok(lm_end > cam0 + 8.0, "camera rig followed during recording (%f -> %f)" % [cam0, lm_end])

	# 回放
	var mario_x0: float = first(A.obj_mario).x
	tas.toggle_play()
	ok(tas.mode == TasManager.Mode.PLAY, "playback started")
	var rcam0: float = first(A.obj_levelmanager).x
	for i: int in 20:
		GM.tick()
	var rcam_mid: float = first(A.obj_levelmanager).x
	ok(rcam_mid > rcam0 + 2.0, "camera rig followed during replay (%f -> %f)" % [rcam0, rcam_mid])
	for i: int in 90:
		GM.tick()
	ok(tas.mode == TasManager.Mode.IDLE, "playback finished")
	ok(_live_of(A.obj_goomba_res) == 1, "playback restore keeps the placed resource")
	var replay_dx: float = first(A.obj_mario).x - mario_x0
	ok(replay_dx > 8.0, "mario replayed movement dx=%f" % replay_dx)

	# 回放结束后点“创作”
	toggle = first(A.obj_creator_jugar_editar)
	ok(toggle != null, "create toggle alive after replay")
	toggle.return_to_editor()
	ticks(100)
	ok(first(A.obj_levelmanager).editor == 1.0, "back in editor after replay")
	ok(GM.instance_exists(A.obj_mario_editor), "editor mario restored")
	ok(_hidden_ground_count() == 0, "returning to edit after a replay shows every ground")
	ok(_live_of(A.obj_galoomba) == 0, "playtest clones are cleaned up after a replay")
	GM.camera_set_view_pos(0, 600.0, 216.0)
	ticks(10)
	var placed_live: bool = false
	for inst: GMObject in GM.instances:
		if not inst._destroyed and inst.object_index == A.obj_goomba_res and inst.visible and inst._active:
			placed_live = true
	ok(placed_live, "placed resource restored")
	var goomba: GMObject = first(A.obj_goomba_res)
	if goomba != null:
		ok(goomba.visible, "placed resource visible")

	# 退出关卡，重新进入创作模式（模拟重新载入）
	G.last_level = G.last_level
	GM.room_goto(A.rm_editor)
	GM.tick()
	ticks(200)
	ok(GM.room == A.rm_editor, "re-entered editor room without hanging")
	ok(first(A.obj_levelmanager) != null and first(A.obj_levelmanager).editor == 1.0, "re-entered editor mode")
	ticks(100)
	ok(GM.room == A.rm_editor, "editor stays alive after settle")

	print("tas replay tests: %d checks, %d failed" % [_checks, _fails])
	GM._reset_for_test()
	await GM._quit_for_test(1 if _fails else 0)
