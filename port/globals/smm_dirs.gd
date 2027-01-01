class_name SmmDirs
extends RefCounted
## SMM:NE 用户文件目录：Android 上在外部存储根目录创建 SMM_NE/{Levels,TAS}，
## 导出的关卡进 Levels、导出的 TAS 进 TAS；外部存储不可用时回退应用私有目录。
##
## Android 11+ 写公共根目录需要 MANAGE_EXTERNAL_STORAGE（"所有文件访问"）权限：
## 首次调用会触发系统授权页；未授权或创建失败时回退 user://SMM_NE。

const EXTERNAL_ROOT: String = "/storage/emulated/0/SMM_NE"
const FALLBACK_ROOT: String = "user://SMM_NE"

static var _levels_dir: String = ""
static var _tas_dir: String = ""
static var _permission_requested: bool = false


## 创建根目录与两个子目录；返回实际使用的根目录（外部存储或回退目录）。
static func ensure_dirs() -> String:
	var root: String = EXTERNAL_ROOT
	if OS.has_feature("android") and not _permission_requested:
		_permission_requested = true
		# 未授权时打开系统的"所有文件访问"授权页；结果异步生效。
		OS.request_permission("MANAGE_EXTERNAL_STORAGE")
	if not _try_make(root):
		root = FALLBACK_ROOT
		_try_make(root)
	_levels_dir = root + "/Levels"
	_tas_dir = root + "/TAS"
	return root


static func _try_make(root: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(root + "/TAS") != OK:
		return false
	if not DirAccess.dir_exists_absolute(root + "/TAS"):
		return false
	DirAccess.make_dir_recursive_absolute(root + "/Levels")
	return true


## 关卡保存/导出目录（带尾部斜杠，与 obj_persistent 桌面分支的约定一致）。
static func levels_dir() -> String:
	if _levels_dir.is_empty():
		ensure_dirs()
	return _levels_dir + "/"


## TAS 录像导入/导出目录（不带尾部斜杠）。
static func tas_dir() -> String:
	if _tas_dir.is_empty():
		ensure_dirs()
	return _tas_dir


## 测试辅助：丢弃已解析的目录，下次访问重新探测。
static func reset() -> void:
	_levels_dir = ""
	_tas_dir = ""
	_permission_requested = false
