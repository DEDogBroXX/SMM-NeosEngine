# gdlint:ignore=max-public-methods
class_name TasManager
extends RefCounted
## SMM:NE 完整 TAS 工具核心：录制、回放、逐帧、快照、时间轴编辑与文件导入导出。
##
## 帧语义：frames[i] 保存第 i 个 tick 期间处于按下状态的 legacy 虚拟键码集合。
## 录制从 GM.tick 之后采样（该 tick 真正生效的输入）；回放在 tick 之前注入。
## 回放是纯按键模式：只把录像按键注入当前会话，不恢复任何快照/状态，
## 回放结束后引擎与输入都保持当前会话原样（不卡住、不污染输入路由）。

signal state_changed
signal message(text: String)

enum Mode { IDLE, RECORD, PLAY, PLAY_PAUSE }

const FORMAT_ID: String = "SMMNE-TAS"
const FORMAT_VERSION: int = 1
const FILE_EXT: String = ".smtas"
const SLOT_COUNT: int = 10
const MIN_SPEED: float = 0.03125
const MAX_SPEED: float = 8.0
## HUD/输入显示用：常用 legacy 键码到名称的映射。
const KEY_NAMES: Dictionary = {
	37: "←", 39: "→", 38: "↑", 40: "↓", 32: "A", 65: "B", 16: "RUN", 17: "CTRL", 27: "ESC",
	13: "ENTER", 112: "F1", 113: "F2", 114: "F3", 115: "F4", 116: "F5", 117: "F6",
	118: "F7", 119: "F8", 120: "F9", 121: "F10", 122: "F11", 123: "F12",
}

var mode: int = Mode.IDLE
var frames: Array[PackedInt32Array] = []
var playback_index: int = 0
## 录制开始时的运行时快照；导入回放与状态分支都依赖它。
var start_snapshot: Dictionary = {}
var savestates: Array[Dictionary] = []
## 最近一次快照槽位：quick_save 轮换、quick_load 读取。
var last_state_slot: int = -1
var speed: float = 1.0
var show_input_display: bool = true
var hotkeys_enabled: bool = true
var level_hint: String = ""
var last_error: String = ""
## 手动输入（虚拟手柄）：开启后每个 tick 注入 manual_keys，逐帧步进时同步录制。
var manual_active: bool = false
var manual_keys: PackedInt32Array = PackedInt32Array()
## 自动播放：进入游玩关卡后自动从录像开头回放（TAS 面板开关）。
var auto_play: bool = false
## 进关自动手柄：进入游玩关卡第一时间开启 TAS 虚拟手柄（手动输入+录制），
## 抢在自动播放之前，保证从第 0 帧就能逐帧接管。
var auto_manual: bool = false
## RNG 种子控制：启用后每次进入游玩关卡重设游戏随机数种子，保证可复现。
var rng_seed_active: bool = false
var rng_seed: int = 0
## 录制/导入时所在的房间号：纯按键回放用它判断能否直接注入。
var room_hint: int = -1
## 回放待命：已请求回放但开场卡片（obj_mariostart）尚未播完，
## 等卡片结束后再开始注入按键（与录制起点对齐，马里奥进场动画+背景音乐完整）。
var _pending_playback_frame: int = -1
var _pending_playback_auto: bool = false
var _auto_play_busy: bool = false
var _manual_prev_auto_tick: bool = true

var _was_auto_tick: bool = true


# ------------------------------------------------------------------
# 每 tick 钩子（由 GM.tick 调用）
# ------------------------------------------------------------------

func before_tick() -> void:
	var router: InputRouter = GM.runtime._input
	if mode == Mode.PLAY:
		if playback_index >= 0 and playback_index < frames.size():
			router.tas_override_keys = frames[playback_index]
			router.tas_override_active = true
		else:
			router.tas_override_active = false
		return
	if manual_active:
		router.tas_override_keys = manual_keys
		router.tas_override_active = true


func after_tick() -> void:
	var router: InputRouter = GM.runtime._input
	# 回放待命：开场卡片播完（obj_mariostart 销毁）后开始注入按键。
	if _pending_playback_frame >= 0 and mode == Mode.IDLE and not manual_active:
		if not GM.instance_exists(A.obj_mariostart):
			var frame: int = _pending_playback_frame
			_pending_playback_frame = -1
			playback_index = clampi(frame, 0, frames.size())
			_set_mode(Mode.PLAY)
	if mode == Mode.PLAY:
		playback_index += 1
		if playback_index >= frames.size():
			_finish_playback(true)
	elif mode == Mode.RECORD:
		frames.append(router.tas_capture_held())


## 原生暂停菜单打开：回放中先暂停 TAS（引擎一并冻结），菜单语义与
## 普通暂停一致；否则菜单开着游戏还在跑，菜单按钮也无法正常操作。
func on_native_pause_opened() -> void:
	if mode == Mode.PLAY:
		mode = Mode.PLAY_PAUSE
		GM.runtime._input.tas_override_active = false
		GM.auto_tick = false
		state_changed.emit()


## 原生暂停菜单关闭（继续）：恢复回放。
func on_native_pause_closed() -> void:
	if mode == Mode.PLAY_PAUSE:
		mode = Mode.PLAY
		GM.auto_tick = _was_auto_tick
		state_changed.emit()


# ------------------------------------------------------------------
# 手动输入（虚拟手柄，Mupen TAS Input 风格）
# ------------------------------------------------------------------

## 开启手动输入：必须已在关卡内；自动开始录制并暂停引擎等待逐帧。
func start_manual_input() -> String:
	last_error = ""
	if manual_active:
		return ""
	if not can_record():
		return _fail("TAS 输入需要先进入关卡")
	if mode == Mode.PLAY or mode == Mode.PLAY_PAUSE:
		stop_all()
	_manual_prev_auto_tick = GM.auto_tick
	if mode != Mode.RECORD:
		toggle_record()
	if mode != Mode.RECORD:
		return last_error
	GM.auto_tick = false
	manual_active = true
	state_changed.emit()
	_notify("TAS 输入已开启：勾选按键后逐帧步进")
	return ""


## 关闭手动输入并结束本次录制。
func stop_manual_input() -> void:
	if not manual_active:
		return
	manual_active = false
	GM.runtime._input.tas_override_active = false
	if mode == Mode.RECORD:
		_set_mode(Mode.IDLE)
	GM.auto_tick = _manual_prev_auto_tick
	state_changed.emit()
	_notify("TAS 输入已结束（共 %d 帧）" % frames.size())


func manual_key(vk: int) -> bool:
	return manual_keys.has(vk)


func set_manual_key(vk: int, pressed: bool) -> void:
	if vk <= 0 or vk >= 256:
		return
	if manual_keys.has(vk) == pressed:
		return
	if pressed:
		manual_keys.append(vk)
		manual_keys.sort()
	else:
		manual_keys.erase(vk)
	state_changed.emit()


func toggle_manual_key(vk: int) -> void:
	set_manual_key(vk, not manual_keys.has(vk))


func clear_manual_keys() -> void:
	if manual_keys.is_empty():
		return
	manual_keys = PackedInt32Array()
	state_changed.emit()


## 手动输入：按当前勾选按键推进 count 帧，逐帧录制。
func step_manual(count: int = 1) -> void:
	if not manual_active:
		return
	GM.auto_tick = false
	for i: int in maxi(count, 1):
		GM.tick()
	state_changed.emit()


## 连续运行/暂停连续运行（自动 tick 仍由主循环驱动）。
func set_manual_running(running: bool) -> void:
	if not manual_active:
		return
	GM.auto_tick = running
	state_changed.emit()


func is_manual_running() -> bool:
	return manual_active and GM.auto_tick


# ------------------------------------------------------------------
# 自动播放 / RNG 随机输入
# ------------------------------------------------------------------

## 开关自动播放；开启时若已在游玩关卡内立即触发一次。
func set_auto_play(enabled: bool) -> void:
	if auto_play == enabled:
		return
	auto_play = enabled
	if not enabled:
		# 关闭自动播放只取消自动路径的待命，手动触发的回放待命不受影响。
		if _pending_playback_auto:
			_pending_playback_frame = -1
			_pending_playback_auto = false
	state_changed.emit()
	if enabled:
		_notify("自动播放已开启：进入关卡后自动回放")
		maybe_auto_play()
	else:
		_notify("自动播放已关闭")


## 开关「进关自动手柄」；开启时若已在游玩关卡内立即触发一次。
func set_auto_manual(enabled: bool) -> void:
	if auto_manual == enabled:
		return
	auto_manual = enabled
	state_changed.emit()
	if enabled:
		_notify("进关自动手柄已开启：进入关卡第一时间接管输入")
		if GM.runtime.room == A.rm_guardabot_play and not manual_active:
			start_manual_input()
	else:
		_notify("进关自动手柄已关闭")
	_persist_auto_manual()


## 启动读档时恢复「进关自动手柄」开关（不提示、不立刻接管，等进关卡时生效）。
func restore_auto_manual(enabled: bool) -> void:
	if auto_manual != enabled:
		auto_manual = enabled
		state_changed.emit()


## 把开关状态写入持久设置，重启游戏后仍然记住。
func _persist_auto_manual() -> void:
	var persistent: GMObject = GM.instance_find(A.obj_persistent, 0)
	if persistent != null:
		persistent.call("save_settings")


## 刚进入游玩关卡（或开启开关时已在关卡内）自动开始回放。
## 由房间切换钩子调用；离开关卡时负责复位回放状态。
func maybe_auto_play() -> void:
	if GM.runtime.room != A.rm_guardabot_play:
		# 离开游玩关卡：回放/暂停态直接复位，避免 TAS 接管状态泄漏到其它房间。
		if mode == Mode.PLAY or mode == Mode.PLAY_PAUSE:
			stop_all()
		return
	# RNG 种子：每次进入游玩关卡重新播种，保证随机事件可复现。
	if rng_seed_active:
		GM.random_set_seed(rng_seed)
	# 进关自动手柄：等开场演出（obj_mariostart）播完再接管，与浮窗弹出时机一致；
	# 无演出（如重试本关）时立即开启。优先于自动播放，manual_active 会拦住下方回放路径。
	if auto_manual and not manual_active and not GM.instance_exists(A.obj_mariostart):
		start_manual_input()
	if not auto_play or _auto_play_busy or manual_active:
		return
	if frames.is_empty():
		return
	if mode != Mode.IDLE:
		stop_all()
	# 开场卡片（obj_mariostart：关卡名/作者卡 + 马里奥进场动画）还在播放时
	# 不能立即注入按键——先等卡片自然播完（与录制起点对齐）。
	if GM.instance_exists(A.obj_mariostart):
		_pending_playback_frame = 0
		_pending_playback_auto = true
		return
	start_playback(0)


## 开场卡片播完后的实际回放启动（自动播放路径）。
func _begin_auto_playback() -> void:
	_auto_play_busy = true
	var err: String = start_playback(0)
	_auto_play_busy = false
	if err.is_empty():
		_notify(Locale.tr_key(&"tas.auto_play_start") % frames.size())


## RNG 种子控制：设置种子并立即对游戏随机数源播种。
## 种子只影响游戏内随机事件（GM.random/irandom），与回放按键无关。
func set_rng_seed(seed_value: int) -> void:
	rng_seed = maxi(seed_value, 0)
	rng_seed_active = true
	GM.random_set_seed(rng_seed)
	state_changed.emit()
	_notify(Locale.tr_key(&"tas.rng_applied") % rng_seed)


## 关闭种子控制（恢复随机播种）。
func clear_rng_seed() -> void:
	rng_seed_active = false
	GM.randomise()
	state_changed.emit()
	_notify(Locale.tr_key(&"tas.rng_cleared"))


# ------------------------------------------------------------------
# 模式控制
# ------------------------------------------------------------------

func can_record() -> bool:
	return GM.runtime._game_started


## 首次录制清空时间轴并捕获起始快照；已有录制时继续追加。
func toggle_record() -> void:
	last_error = ""
	if mode == Mode.RECORD:
		_set_mode(Mode.IDLE)
		_notify("TAS 录制已停止（%d 帧）" % frames.size())
		return
	if mode != Mode.IDLE:
		stop_all()
	if not can_record():
		last_error = "TAS 录制需要先进入关卡"
		_notify(last_error)
		return
	if start_snapshot.is_empty():
		frames.clear()
		start_snapshot = TasSavestate.capture()
		level_hint = str(G.editor.guardabot_filename)
		if level_hint.is_empty():
			level_hint = str(G.levelguardabot)
		room_hint = GM.runtime.room
		savestates.clear()
	_set_mode(Mode.RECORD)
	_notify("TAS 录制开始%s" % ("（继续追加）" if not frames.is_empty() else ""))


func toggle_play() -> void:
	last_error = ""
	if mode == Mode.PLAY or mode == Mode.PLAY_PAUSE:
		stop_all()
		_notify("TAS 回放已停止")
		return
	if start_playback(0).is_empty():
		_notify("TAS 回放开始（%d 帧）" % frames.size())


## 从指定帧开始回放（纯按键模式）。
## 只把录像按键注入当前会话，不恢复任何快照/状态：
## - 房间与录制/导入时一致：直接注入。
## - 房间不一致且来源关卡已知：先走原版载关流程再注入（跨会话导入回放）。
## - 开场卡片还在播放：转入待命，卡片播完自动开始。
func start_playback(from_frame: int) -> String:
	if frames.is_empty():
		last_error = "没有可回放的 TAS 录像，请先录制或导入"
		_notify(last_error)
		return last_error
	# 显式取消旧待命（避免回放结束后待命钩子再次触发）。
	_pending_playback_frame = -1
	_pending_playback_auto = false
	var target_frame: int = clampi(from_frame, 0, frames.size())
	if GM.runtime.room != room_hint:
		if room_hint != A.rm_guardabot_play or level_hint.is_empty():
			last_error = "当前房间与录像不一致（%d != %d），无法按键回放" % [GM.runtime.room, room_hint]
			_notify(last_error)
			return last_error
		# 跨会话：按来源关卡载入游玩关卡。
		G.levelguardabot = level_hint
		G.nm_play = 0.0
		GM.room_goto(A.rm_guardabot_play)
		GM.tick()
	if GM.instance_exists(A.obj_mariostart):
		# 开场卡片播放中：待命，卡片播完后由 after_tick 启动注入。
		_pending_playback_frame = target_frame
		state_changed.emit()
		return ""
	playback_index = target_frame
	_set_mode(Mode.PLAY)
	return ""


func toggle_pause() -> void:
	last_error = ""
	if manual_active:
		set_manual_running(not is_manual_running())
		return
	if mode == Mode.PLAY:
		mode = Mode.PLAY_PAUSE
		GM.runtime._input.tas_override_active = false
		GM.auto_tick = false
		state_changed.emit()
		_notify("TAS 已暂停（第 %d 帧）" % playback_index)
	elif mode == Mode.PLAY_PAUSE:
		mode = Mode.PLAY
		GM.auto_tick = _was_auto_tick
		state_changed.emit()
		_notify("TAS 继续回放")
	elif mode == Mode.IDLE:
		# 自由逐帧：暂停引擎，等待手动步进。
		# TAS 主动暂停记为“可恢复到运行”，避免污染 _was_auto_tick
		# 导致回放结束后引擎停在暂停态（卡住）。
		_was_auto_tick = true
		GM.auto_tick = false
		state_changed.emit()
		_notify("逐帧模式（F9/步进推进）")


## 暂停或逐帧模式下推进一帧。
func step_frame() -> void:
	last_error = ""
	if manual_active:
		step_manual(1)
		return
	if mode == Mode.IDLE and GM.auto_tick:
		_was_auto_tick = true
		GM.auto_tick = false
	if mode == Mode.PLAY_PAUSE or (mode == Mode.IDLE and not GM.auto_tick):
		var router: InputRouter = GM.runtime._input
		if mode == Mode.PLAY_PAUSE and playback_index < frames.size():
			router.tas_override_keys = frames[playback_index]
			router.tas_override_active = true
		GM.tick()
		if mode == Mode.PLAY_PAUSE:
			router.tas_override_active = false
			playback_index += 1
			if playback_index >= frames.size():
				# 逐帧走完录像：引擎保持当前暂停态（用户在逐帧操作中）。
				_finish_playback(false)
		state_changed.emit()


func stop_all() -> void:
	_pending_playback_frame = -1
	_pending_playback_auto = false
	var was_manual: bool = manual_active
	manual_active = false
	_set_mode(Mode.IDLE)
	if was_manual:
		GM.auto_tick = _manual_prev_auto_tick


## 回放结束。resume_running=true（连续回放跑完）：引擎恢复运行；
## false（逐帧步进走完）：保持当前暂停态。纯按键回放不碰任何游戏状态，
## 输入路由立即交还玩家，不会出现回放后卡住/按键失效。
func _finish_playback(resume_running: bool = true) -> void:
	mode = Mode.IDLE
	GM.runtime._input.tas_override_active = false
	if resume_running:
		GM.auto_tick = true
	state_changed.emit()
	_notify("TAS 回放结束（%d 帧）" % frames.size())


func _set_mode(new_mode: int) -> void:
	var leaving_active: bool = mode != Mode.IDLE
	mode = new_mode
	GM.runtime._input.tas_override_active = false
	# 仅在 TAS 会话真正接管/交还引擎时调整 auto_tick；
	# game_start 等处对空闲状态调用 stop_all 不得改动引擎的暂停状态。
	if new_mode == Mode.IDLE:
		if leaving_active:
			GM.auto_tick = _was_auto_tick
	else:
		_was_auto_tick = GM.auto_tick
		GM.auto_tick = true
	state_changed.emit()


func _notify(text: String) -> void:
	message.emit(text)


## 对外提示：供界面层复用同一套 TAS 提示通道。
func notify(text: String) -> void:
	_notify(text)


# ------------------------------------------------------------------
# 快照槽位
# ------------------------------------------------------------------

## 模拟器风格快捷存档：轮换写入下一个快照槽位。
func quick_save() -> void:
	save_state((last_state_slot + 1) % SLOT_COUNT)


## 模拟器风格快捷回档：恢复最近一次保存的快照槽位。
func quick_load() -> void:
	if not has_state(last_state_slot):
		last_state_slot = -1
		for slot: int in savestates.size():
			if not savestates[slot].is_empty():
				last_state_slot = slot
				break
	if not has_state(last_state_slot):
		last_error = "没有可回档的快照"
		_notify(last_error)
		return
	load_state(last_state_slot)


func save_state(slot: int) -> void:
	if slot < 0 or slot >= SLOT_COUNT:
		return
	last_error = ""
	var snap: Dictionary = TasSavestate.capture()
	snap["meta"] = {
		"rec_frame": frames.size() if mode == Mode.RECORD else -1,
		"play_frame": playback_index if mode == Mode.PLAY_PAUSE else -1,
		"tick": GM.runtime.tick_count,
	}
	while savestates.size() < SLOT_COUNT:
		savestates.append({})
	savestates[slot] = snap
	last_state_slot = slot
	_notify("快照已保存到槽位 %d" % slot)


func has_state(slot: int) -> bool:
	return slot >= 0 and slot < savestates.size() and not savestates[slot].is_empty()


func load_state(slot: int) -> void:
	last_error = ""
	if not has_state(slot):
		last_error = "槽位 %d 没有快照" % slot
		_notify(last_error)
		return
	var snap: Dictionary = savestates[slot]
	var meta: Dictionary = snap.get("meta", {})
	GM.runtime._input.tas_override_active = false
	TasSavestate.restore(snap)
	if mode == Mode.RECORD:
		var rec_frame: int = int(meta.get("rec_frame", -1))
		if rec_frame >= 0 and rec_frame <= frames.size():
			frames.resize(rec_frame)
	elif mode == Mode.PLAY_PAUSE:
		playback_index = clampi(int(meta.get("play_frame", playback_index)), 0, frames.size())
	_notify("已加载槽位 %d 的快照" % slot)


# ------------------------------------------------------------------
# 时间轴编辑
# ------------------------------------------------------------------

func frame_count() -> int:
	return frames.size()


func delete_frames(from: int, count: int) -> void:
	last_error = ""
	var end: int = mini(from + count, frames.size())
	if from < 0 or from >= end:
		last_error = "删除区间无效"
		_notify(last_error)
		return
	for i: int in range(end, frames.size()):
		frames[i - count] = frames[i]
	frames.resize(frames.size() - count)
	_notify("已删除第 %d 帧起的 %d 帧（剩 %d 帧）" % [from, count, frames.size()])


func truncate_frames(at: int) -> void:
	last_error = ""
	if at < 0 or at > frames.size():
		last_error = "截断位置无效"
		_notify(last_error)
		return
	frames.resize(at)
	_notify("已截断到 %d 帧" % at)


func insert_blank(from: int, count: int) -> void:
	last_error = ""
	if from < 0 or from > frames.size() or count <= 0:
		last_error = "插入位置无效"
		_notify(last_error)
		return
	for i: int in count:
		frames.insert(from, PackedInt32Array())
	_notify("已在第 %d 帧前插入 %d 个空白帧" % [from, count])


func append_frame(keys: PackedInt32Array) -> void:
	frames.append(keys)


func set_frame(index: int, keys: PackedInt32Array) -> void:
	if index >= 0 and index < frames.size():
		frames[index] = keys


# ------------------------------------------------------------------
# 变速
# ------------------------------------------------------------------

func set_speed(value: float) -> void:
	speed = clampf(value, MIN_SPEED, MAX_SPEED)
	Engine.time_scale = speed
	_notify("回放速度 %.3fx" % speed)


func speed_up() -> void:
	set_speed(speed * 2.0)


func speed_down() -> void:
	set_speed(speed / 2.0)


func reset_speed() -> void:
	set_speed(1.0)


# ------------------------------------------------------------------
# 文件导入 / 导出
# ------------------------------------------------------------------

func export_tas(filename: String) -> String:
	last_error = ""
	if frames.is_empty():
		last_error = "没有可导出的帧数据"
		_notify(last_error)
		return last_error
	var safe: String = _safe_name(filename)
	var tas_dir: String = SmmDirs.tas_dir()
	DirAccess.make_dir_recursive_absolute(tas_dir)
	var path: String = tas_dir + "/" + safe + FILE_EXT
	var legend: Dictionary = {}
	for vk: int in KEY_NAMES:
		legend[str(vk)] = KEY_NAMES[vk]
	var doc: Dictionary = {
		"format": FORMAT_ID,
		"version": FORMAT_VERSION,
		"created": Time.get_datetime_string_from_system(true),
		"level": level_hint,
		"room": GM.runtime.room,
		"frame_count": frames.size(),
		"keys_legend": legend,
		"frames": _frames_to_json(),
		"state": _snapshot_to_base64(start_snapshot),
	}
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		last_error = "无法写入 %s" % path
		_notify(last_error)
		return last_error
	file.store_string(JSON.stringify(doc, "  "))
	file.close()
	_notify("已导出 %s（%d 帧）" % [safe + FILE_EXT, frames.size()])
	return ""


func import_tas(filename: String) -> String:
	# gdlint:disable=max-returns
	last_error = ""
	var path: String = _tas_path(filename)
	if not path.ends_with(FILE_EXT):
		path += FILE_EXT
	if not FileAccess.file_exists(path):
		last_error = _fail("找不到 TAS 文件 %s" % path)
		return last_error
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		last_error = _fail("无法读取 %s" % path)
		return last_error
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		last_error = _fail("TAS 文件格式错误")
		return last_error
	var doc: Dictionary = parsed
	if str(doc.get("format", "")) != FORMAT_ID:
		last_error = _fail("不是 SMM:NE TAS 文件")
		return last_error
	if int(doc.get("version", 0)) > FORMAT_VERSION:
		last_error = _fail("TAS 文件版本过新")
		return last_error
	var imported: Array[PackedInt32Array] = []
	for raw: Variant in doc.get("frames", []):
		if raw is Array:
			var keys: PackedInt32Array = PackedInt32Array()
			for vk: Variant in raw:
				var code: int = int(vk)
				if code > 0 and code < 256:
					keys.append(code)
			imported.append(keys)
	if imported.is_empty():
		last_error = _fail("TAS 文件没有帧数据")
		return last_error
	var snapshot: Dictionary = _snapshot_from_base64(str(doc.get("state", "")))
	if snapshot.is_empty():
		# 纯按键回放不依赖快照；缺快照仅提示，不影响回放。
		_notify("录像无起始快照，按纯按键模式回放")
	frames = imported
	playback_index = 0
	level_hint = str(doc.get("level", ""))
	room_hint = int(doc.get("room", -1))
	start_snapshot = snapshot
	savestates.clear()
	stop_all()
	_notify("已导入 %s（%d 帧），按播放开始回放" % [path.get_file(), frames.size()])
	return ""


## TAS 文件目录（Android: SMM_NE/TAS；桌面: user://SMM_NE/TAS）。
func tas_dir() -> String:
	return SmmDirs.tas_dir()


func list_tas_files() -> Array[String]:
	var tas_dir: String = SmmDirs.tas_dir()
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(tas_dir):
		return out
	var dir: DirAccess = DirAccess.open(tas_dir)
	if dir == null:
		return out
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while not name.is_empty():
		if not dir.current_is_dir() and name.ends_with(FILE_EXT):
			out.append(name)
		name = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func delete_tas_file(filename: String) -> String:
	var path: String = _tas_path(filename)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return ""


## 相对文件名 -> TAS 目录内绝对路径；已是路径的按原样使用。
func _tas_path(filename: String) -> String:
	if filename.begins_with("user://") or filename.begins_with("/") or filename.contains("/"):
		return filename
	return SmmDirs.tas_dir() + "/" + filename


func _frames_to_json() -> Array:
	var out: Array = []
	for frame: PackedInt32Array in frames:
		var keys: Array = []
		keys.assign(frame)
		out.append(keys)
	return out


func _snapshot_to_base64(snap: Dictionary) -> String:
	if snap.is_empty():
		return ""
	return Marshalls.raw_to_base64(var_to_bytes(snap))


func _fail(text: String) -> String:
	_notify(text)
	return text


func _snapshot_from_base64(text: String) -> Dictionary:
	if text.is_empty():
		return {}
	var bytes: PackedByteArray = Marshalls.base64_to_raw(text)
	if bytes.is_empty():
		return {}
	var value: Variant = bytes_to_var(bytes)
	return value if value is Dictionary else {}


func _safe_name(filename: String) -> String:
	var name: String = filename.strip_edges()
	if name.is_empty():
		name = "tas_" + Time.get_datetime_string_from_system(true).replace(":", "").replace("-", "")
	for ch: String in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|", " "]:
		name = name.replace(ch, "_")
	return name


# ------------------------------------------------------------------
# HUD 信息
# ------------------------------------------------------------------

func status_text() -> String:
	match mode:
		Mode.RECORD:
			return "REC %d" % frames.size()
		Mode.PLAY:
			return "PLAY %d/%d" % [playback_index, frames.size()]
		Mode.PLAY_PAUSE:
			return "PAUSE %d/%d" % [playback_index, frames.size()]
		_:
			return ""


func held_key_names() -> String:
	var keys: PackedInt32Array = manual_keys if manual_active else GM.runtime._input.tas_capture_held()
	var parts: Array[String] = []
	for vk: int in keys:
		parts.append(str(KEY_NAMES.get(vk, str(vk))))
	return " ".join(parts)


func reset() -> void:
	mode = Mode.IDLE
	frames.clear()
	playback_index = 0
	start_snapshot = {}
	savestates.clear()
	speed = 1.0
	Engine.time_scale = 1.0
	last_error = ""
	level_hint = ""
	room_hint = -1
	_pending_playback_frame = -1
	_pending_playback_auto = false
	last_state_slot = -1
	manual_active = false
	manual_keys = PackedInt32Array()
	_manual_prev_auto_tick = true
	if GM != null and is_instance_valid(GM.runtime) and GM.runtime._input != null:
		GM.runtime._input.tas_override_active = false
		GM.runtime._input.tas_override_keys = PackedInt32Array()
