extends Node

const SAMPLE: String = "res://../docs/samples/3.5.1level1.swe"
const TEST_DIR: String = "user://import_test/"

var _failures: int = 0
var _created: Array[String] = []


func _ready() -> void:
	GM.auto_tick = false
	NativeUI.use_hd_ui = false
	GM.game_start(A.rm_logo)
	_test_paths()
	_test_import_files()
	await _test_pixel_ui_flow()
	_cleanup()
	print("Level import tests: %d failed" % _failures)
	await GM._quit_for_test(1 if _failures else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)


func _test_paths() -> void:
	_check(LevelImport.is_supported_path("my level.swe"), "Accept .swe paths.")
	_check(LevelImport.is_supported_path("my level.smmne.json"), "Accept .json paths.")
	_check(LevelImport.is_supported_path("my level.smm"), "Accept .smm level paths.")
	_check(LevelImport.title_for("my level.smm") == "my level", ".smm suffix is stripped from the title.")
	_check(not LevelImport.is_supported_path("notes.txt"), "Reject unrelated files.")
	var uri: String = "content://com.android.providers.downloads.documents/document/" \
		+ "raw%3A%2Fstorage%2Femulated%2F0%2FDownload%2FMy%20Level.swe"
	_check(LevelImport.title_for(uri) == "My Level", "Decode Android SAF content URIs into titles.")
	_check(LevelImport.is_supported_path(uri), "Accept Android SAF content URIs.")
	_check(LevelImport.title_for(TEST_DIR + "a:b?.swe") == "a_b_", "Sanitize invalid title characters.")


func _test_import_files() -> void:
	GM.directory_create(TEST_DIR)
	var directory: String = GM._fix_path(TEST_DIR)
	var sample: String = ProjectSettings.globalize_path(SAMPLE)
	var first: Dictionary = LevelImport.import_file(sample, directory, G.editor.drez)
	_check(bool(first.get("ok", false)), "Legacy .swe level imports: %s" % first.get("error", ""))
	_check(String(first.get("filename", "")).ends_with(".smmne.json"), "Imported level uses the v1 container.")
	_check(FileAccess.file_exists(directory.path_join(String(first.get("filename", "")))), "Imported level is written.")
	_created.append(directory.path_join(String(first.get("filename", ""))))
	var second: Dictionary = LevelImport.import_file(sample, directory, G.editor.drez)
	_check(bool(second.get("ok", false)), "Duplicate import succeeds.")
	_check(
		String(second.get("filename", "")) != String(first.get("filename", "")),
		"Duplicate import picks a fresh filename.",
	)
	_created.append(directory.path_join(String(second.get("filename", ""))))
	var listed: Array[String] = LevelFiles.list(directory)
	_check(
		listed.has(String(first.get("filename", ""))) and listed.has(String(second.get("filename", ""))),
		"Library lists both imports.",
	)
	var broken: Dictionary = LevelImport.import_file(directory.path_join("missing.swe"), directory, G.editor.drez)
	_check(not bool(broken.get("ok", true)), "Missing files fail cleanly.")
	var unsupported: Dictionary = LevelImport.import_file(TEST_DIR + "note.txt", directory, G.editor.drez)
	_check(not bool(unsupported.get("ok", true)), "Unsupported files are rejected.")


func _test_pixel_ui_flow() -> void:
	GM.directory_create(G.directorio)
	var guard = GM.instance_create(0.0, 0.0, A.obj_guardabot)
	_check(guard != null, "Pixel guardabot spawns.")
	if guard == null:
		return
	_check(bool(guard._can_import()), "Import is allowed while the library is idle.")
	var before: Array = guard.my_list.duplicate()
	var sample: String = ProjectSettings.globalize_path(SAMPLE)
	guard._on_import_file_chosen(sample)
	_check(guard.my_list.size() == before.size() + 1, "Import refreshes the pixel library list.")
	var added: String = ""
	for entry: String in guard.my_list:
		if not before.has(entry):
			added = entry
	_check(not added.is_empty(), "Refreshed list contains the imported level.")
	if not added.is_empty():
		_created.append(GM._fix_path(G.directorio).path_join(added))
	_check(GM.instance_exists(A.obj_toast), "Import shows a toast.")
	_check(int(String(guard.cantidad)) == guard.my_list.size(), "Capacity counter follows the list.")
	guard.instance_destroy()
	await get_tree().process_frame


func _cleanup() -> void:
	for path: String in _created:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var directory: String = GM._fix_path(TEST_DIR)
	if DirAccess.dir_exists_absolute(directory):
		DirAccess.remove_absolute(directory)
