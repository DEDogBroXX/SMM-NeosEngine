extends Node
## Runs the Mario Endurance Challenge: a gauntlet of courses with shared lives and time.

signal run_started(difficulty: String)
signal run_changed
signal run_finished(summary: Dictionary)

enum State { IDLE, PLAYING, FINISHED }

const CHALLENGE_ID: String = "endurance-mario"
const STAGE_COUNTS: Dictionary[String, int] = {
	"easy": 4, "normal": 5, "expert": 6, "super_expert": 8,
}
const LIVES_BY_DIFFICULTY: Dictionary[String, int] = {
	"easy": 5, "normal": 15, "expert": 5, "super_expert": 5,
}
const LOCAL_BEST_PATH: String = "user://endurance_best.cfg"

var state: int = State.IDLE
var difficulty: String = "normal"
var lives_left: int = 0
var lives_max: int = 0
var cleared_count: int = 0
var total_count: int = 0
var elapsed_ms: int = 0
var current_index: int = 0
var last_summary: Dictionary = {}
var _documents: Array[Dictionary] = []
var _titles: Array[String] = []
var _hud: HdEnduranceHud
var _clock: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)


func is_playing() -> bool:
	return state == State.PLAYING


func start_run(requested_difficulty: String = "normal") -> bool:
	if state == State.PLAYING:
		return false
	difficulty = requested_difficulty if STAGE_COUNTS.has(requested_difficulty) else "normal"
	_documents = _build_gauntlet(difficulty)
	if _documents.is_empty():
		return false
	total_count = _documents.size()
	lives_max = int(LIVES_BY_DIFFICULTY.get(difficulty, 5))
	lives_left = lives_max
	cleared_count = 0
	current_index = 0
	elapsed_ms = 0
	_clock = 0.0
	last_summary = {}
	state = State.PLAYING
	_ensure_hud()
	_hud.hide_result()
	_hud.set_bar_visible(true)
	_refresh_hud()
	run_started.emit(difficulty)
	call_deferred("_play_current")
	return true


func notify_course_cleared() -> void:
	if state != State.PLAYING:
		return
	cleared_count += 1
	_refresh_hud()
	if cleared_count >= total_count:
		_finish(true)
		return
	current_index = cleared_count
	call_deferred("_play_next_after_clear")


func _play_next_after_clear() -> void:
	var expected: int = cleared_count
	var expected_total: int = total_count
	await get_tree().create_timer(1.0).timeout
	if state != State.PLAYING or cleared_count != expected or total_count != expected_total:
		return
	_play_current()


func notify_player_died() -> void:
	if state != State.PLAYING:
		return
	lives_left = maxi(0, lives_left - 1)
	_refresh_hud()
	if lives_left <= 0:
		_finish(false)


func abandon() -> void:
	if state == State.IDLE:
		return
	state = State.IDLE
	if _hud != null:
		_hud.set_bar_visible(false)


func best_cleared() -> int:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(LOCAL_BEST_PATH) != OK:
		return 0
	return int(cfg.get_value("endurance", "best_cleared", 0))


func best_time_ms() -> int:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(LOCAL_BEST_PATH) != OK:
		return 0
	return int(cfg.get_value("endurance", "best_time_ms", 0))


func _process(delta: float) -> void:
	if state != State.PLAYING:
		return
	elapsed_ms += int(round(delta * 1000.0))
	_clock += delta
	if _clock >= 0.25:
		_clock = 0.0
		_refresh_hud()


func _build_gauntlet(requested_difficulty: String) -> Array[Dictionary]:
	var summaries: Array[CourseWorldService.CourseSummary] = FeaturedCourseCatalog.list_summaries("popular")
	var docs: Array[Dictionary] = []
	_titles.clear()
	if summaries.is_empty():
		return docs
	var stages: int = int(STAGE_COUNTS.get(requested_difficulty, 4))
	var pool: Array[Dictionary] = []
	for summary: CourseWorldService.CourseSummary in summaries:
		var doc: Dictionary = FeaturedCourseCatalog.get_document(summary.course_id)
		if doc.is_empty():
			doc = summary.document
		if doc.is_empty():
			continue
		pool.append({"doc": doc, "title": summary.title})
	if pool.is_empty():
		return docs
	for index: int in range(stages):
		var entry: Dictionary = pool[index % pool.size()]
		docs.append(entry["doc"] as Dictionary)
		_titles.append(str(entry.get("title", "")))
	return docs


func _play_current() -> void:
	if state != State.PLAYING or current_index < 0 or current_index >= _documents.size():
		return
	NativeUI.play_course_world_level("", "", _documents[current_index], "hub")


func _finish(cleared: bool) -> void:
	if state != State.PLAYING:
		return
	state = State.FINISHED
	var summary: Dictionary = {
		"challenge_id": CHALLENGE_ID,
		"difficulty": difficulty,
		"cleared": cleared,
		"cleared_count": cleared_count,
		"total_count": total_count,
		"time_ms": elapsed_ms,
		"lives_lost": maxi(0, lives_max - lives_left),
		"player_name": _player_name(),
		"uploaded": false,
	}
	last_summary = summary
	_save_local_best(summary)
	run_finished.emit(summary)
	if _hud != null:
		_hud.show_result(summary)
	_submit_run(summary)


func _player_name() -> String:
	var author: String = str(G.config.profile_author).strip_edges()
	return author if not author.is_empty() else "Mario"


func _save_local_best(summary: Dictionary) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(LOCAL_BEST_PATH)
	var cleared_count: int = int(summary.get("cleared_count", 0))
	var previous: int = int(cfg.get_value("endurance", "best_cleared", 0))
	var previous_time: int = int(cfg.get_value("endurance", "best_time_ms", 0))
	var time_ms: int = int(summary.get("time_ms", 0))
	var faster: bool = cleared_count == previous and cleared_count > 0 and (previous_time <= 0 or time_ms < previous_time)
	if cleared_count > previous or faster:
		cfg.set_value("endurance", "best_cleared", cleared_count)
		cfg.set_value("endurance", "best_time_ms", int(summary.get("time_ms", 0)))
		cfg.save(LOCAL_BEST_PATH)


func _base_url() -> String:
	var env_url: String = OS.get_environment("SMMNE_COURSE_WORLD_URL").strip_edges()
	if not env_url.is_empty():
		return GameConfig.normalize_course_world_url(env_url)
	return GameConfig.normalize_course_world_url(G.config.course_world_url)


func _submit_run(summary: Dictionary) -> void:
	var request: HTTPRequest = HTTPRequest.new()
	request.timeout = 6.0
	add_child(request)
	var payload: Dictionary = {
		"player_name": summary.get("player_name", "Mario"),
		"cleared": summary.get("cleared", false),
		"cleared_count": int(summary.get("cleared_count", 0)),
		"total_count": maxi(1, int(summary.get("total_count", 1))),
		"time_ms": int(summary.get("time_ms", 0)),
		"lives_lost": int(summary.get("lives_lost", 0)),
	}
	var url: String = "%s/api/v1/endurance/%s/runs" % [_base_url(), str(summary.get("challenge_id", CHALLENGE_ID))]
	var headers: PackedStringArray = PackedStringArray(["Content-Type: application/json"])
	var error: Error = request.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if error != OK:
		request.queue_free()
		return
	var response: Array = await request.request_completed
	request.queue_free()
	if state == State.FINISHED and not last_summary.is_empty():
		var status: int = int(response[1])
		if status == 200 or status == 201:
			last_summary["uploaded"] = true
			if _hud != null and _hud.visible:
				_hud.show_result(last_summary)


func _ensure_hud() -> void:
	if _hud != null and is_instance_valid(_hud):
		return
	_hud = HdEnduranceHud.new()
	_hud.name = "EnduranceHud"
	add_child(_hud)
	_hud.retry_requested.connect(func() -> void:
		var next_difficulty: String = difficulty
		abandon()
		start_run(next_difficulty)
	)
	_hud.exit_requested.connect(func() -> void:
		abandon()
		GM.room_goto(A.rm_title)
	)


func _refresh_hud() -> void:
	run_changed.emit()
	if _hud == null or not is_instance_valid(_hud):
		return
	_hud.refresh({
		"stage": mini(cleared_count + 1, total_count),
		"total": total_count,
		"lives": lives_left,
		"time_ms": elapsed_ms,
	})
