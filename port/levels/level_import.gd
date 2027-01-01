class_name LevelImport
extends RefCounted
## Imports external level files (.swe, .smmne.json, .openwe.json) into the local library.

const SUPPORTED_EXTENSIONS: Array[String] = [".swe", ".smm", ".json"]
const INVALID_TITLE_CHARS: String = "/\\:*?\"<>|"

static var _pending_callback: Callable = Callable()
static var _dialog_token: int = 0


static func _is_content_uri(path: String) -> bool:
	var lower: String = path.to_lower()
	return lower.begins_with("content://") or lower.begins_with("tree:")


static func _display_name(path: String) -> String:
	var name: String = path
	if _is_content_uri(name):
		var cut: int = name.find("?")
		if cut >= 0:
			name = name.left(cut)
		name = name.uri_decode()
	return name.get_file()


static func _source_path(path: String) -> String:
	var trimmed: String = path.strip_edges()
	if _is_content_uri(trimmed):
		return trimmed
	return GM._fix_path(trimmed)


static func is_supported_path(path: String) -> bool:
	var lower: String = _display_name(path).to_lower()
	for extension: String in SUPPORTED_EXTENSIONS:
		if lower.ends_with(extension):
			return true
	# Android SAF URIs may carry no file extension at all; sniff the payload later.
	return _is_content_uri(path) and not lower.contains(".")


static func title_for(path: String) -> String:
	var filename: String = _display_name(path)
	var lower: String = filename.to_lower()
	for suffix: String in [
		LevelCodecV1.EXTENSION, LevelCodecV1.LEGACY_JSON_EXTENSION,
		LegacySweImporter.EXTENSION, ".smm", ".json",
	]:
		if lower.ends_with(suffix):
			filename = filename.left(-suffix.length())
			break
	var cleaned: String = ""
	for index: int in filename.length():
		var ch: String = filename.substr(index, 1)
		cleaned += "_" if INVALID_TITLE_CHARS.contains(ch) else ch
	cleaned = cleaned.strip_edges()
	return cleaned if not cleaned.is_empty() else "Imported"


static func read_document(path: String, legacy_key: String) -> LevelCodecV1.Result:
	if not is_supported_path(path):
		return LevelCodecV1.Result.new({}, "Unsupported level file.")
	var source: String = _source_path(path)
	var file: FileAccess = FileAccess.open(source, FileAccess.READ)
	if file == null:
		return LevelCodecV1.Result.new({}, "Could not open level: %s." % error_string(FileAccess.get_open_error()))
	var raw: PackedByteArray = file.get_buffer(file.get_length())
	file.close()
	var lower: String = _display_name(path).to_lower()
	var result: LevelCodecV1.Result
	if lower.ends_with(LegacySweImporter.EXTENSION):
		result = LegacySweImporter.decode(raw, legacy_key)
	elif lower.ends_with(".json") or _looks_like_json(raw):
		result = LevelCodecV1.decode(raw.get_string_from_utf8())
	else:
		result = LegacySweImporter.decode(raw, legacy_key)
	if not result.succeeded():
		return result
	var title: String = title_for(path)
	var meta: Variant = result.document.get("meta")
	if not (meta is Dictionary):
		meta = {}
		result.document["meta"] = meta
	if String((meta as Dictionary).get("title", "")).strip_edges().is_empty():
		(meta as Dictionary)["title"] = title
	return result


static func _looks_like_json(raw: PackedByteArray) -> bool:
	for byte: int in raw:
		if byte == 0x20 or byte == 0x09 or byte == 0x0A or byte == 0x0D:
			continue
		if byte == 0xEF or byte == 0xBB or byte == 0xBF:
			continue
		return byte == 0x7B
	return false


static func import_file(path: String, directory: String, legacy_key: String) -> Dictionary:
	var source: String = _source_path(path)
	if not _is_content_uri(source) and not FileAccess.file_exists(source):
		return _failure("Could not open level file.")
	var result: LevelCodecV1.Result = read_document(source, legacy_key)
	if not result.succeeded():
		return _failure(result.error)
	var fixed_directory: String = GM._fix_path(directory)
	if fixed_directory.is_empty():
		return _failure("Local level directory is not configured.")
	var status: Error = DirAccess.make_dir_recursive_absolute(fixed_directory)
	if status != OK and not DirAccess.dir_exists_absolute(fixed_directory):
		return _failure(error_string(status))
	var title: String = String((result.document.get("meta", {}) as Dictionary).get("title", "Imported"))
	var filename: String = _unused_filename(fixed_directory, title)
	var write_error: String = LevelCodecV1.write(fixed_directory.path_join(filename), result.document)
	if not write_error.is_empty():
		return _failure(write_error)
	return {"ok": true, "filename": filename, "title": title, "error": ""}


static func can_choose_file() -> bool:
	return (
		DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)
		or DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE_EXTRA)
	)


static func choose_file(on_chosen: Callable) -> bool:
	if not can_choose_file():
		return false
	_dialog_token += 1
	_pending_callback = on_chosen
	var token: int = _dialog_token
	var filters: PackedStringArray = PackedStringArray()
	if not OS.has_feature("android"):
		filters.append("*.swe ; SMM:WE level")
		filters.append("*.smm,*.smmne.json,*.openwe.json,*.json ; SMM:NE level")
	var handler: Callable = func(status: bool, paths: PackedStringArray, _filter: Variant = null) -> void:
		_on_dialog_closed(status, paths, token)
	DisplayServer.file_dialog_show(
		Locale.tr_key(&"level_import.choose"), "", "", false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, filters, handler
	)
	return true


static func cancel_choose_file() -> void:
	_dialog_token += 1
	_pending_callback = Callable()


static func _on_dialog_closed(status: bool, paths: PackedStringArray, token: int) -> void:
	if token != _dialog_token:
		return
	_dialog_token += 1
	var callback: Callable = _pending_callback
	_pending_callback = Callable()
	if not callback.is_valid():
		return
	var target: Object = callback.get_object()
	if target != null and not is_instance_valid(target):
		return
	var path: String = paths[0] if status and not paths.is_empty() else ""
	callback.call(path)


static func _unused_filename(directory: String, title: String) -> String:
	var filename: String = title + LevelCodecV1.EXTENSION
	var counter: int = 2
	while FileAccess.file_exists(directory.path_join(filename)):
		filename = "%s (%d)%s" % [title, counter, LevelCodecV1.EXTENSION]
		counter += 1
	return filename


static func _failure(message: String) -> Dictionary:
	return {"ok": false, "filename": "", "title": "", "error": message}
