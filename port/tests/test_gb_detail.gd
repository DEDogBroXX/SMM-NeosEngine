extends Node

var checks: int = 0
var failures: int = 0

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ", message)

func _ready() -> void:
	GM.auto_tick = false
	GM.game_start(A.rm_logo)
	var src: String = ProjectSettings.globalize_path("res://").path_join("../docs/samples/3.5.1level1.swe")
	GM.directory_create(G.directorio)
	var target: String = GM._fix_path(G.directorio + "gb_detail_test.json")
	var imported: LevelCodecV1.Result = LegacySweImporter.read(src, G.drez)
	check(imported.succeeded(), "sample imports")
	check(LevelCodecV1.write(target, imported.document).is_empty(), "sample saves as JSON")
	G.levelguardabot = "gb_detail_test.json"
	var detail = GM.instance_create(0.0, 0.0, A.obj_gb_level)
	check(detail != null and not detail._destroyed, "sample detail opens")
	check(G.apariencia == 2.0, "sample style is read")
	check(detail.entorno == "castle", "sample environment is read")
	check(GM.instance_exists(A.obj_bt_gb_play), "play button exists")
	check(GM.instance_exists(A.obj_bt_gb_edit), "edit button exists")
	check(GM.instance_exists(A.obj_bt_gb_delete), "delete button exists")
	check(detail.has_method(&"_mouse_4") and detail.has_method(&"_alarm_0"), "detail owns the export button handler")
	# 导出：模拟延迟可点后，在导出按钮 (184,128)+(109x21) 内点击，关卡应被复制到"我的关卡"目录。
	var gb = GM.instance_create(0.0, 0.0, A.obj_guardabot)
	gb.active = 1.0
	var export_target: String = SmmDirs.levels_dir().path_join("gb_detail_test.json")
	var export_swe: String = SmmDirs.levels_dir().path_join("gb_detail_test.swe")
	DirAccess.remove_absolute(GM._fix_path(export_target))
	DirAccess.remove_absolute(GM._fix_path(export_swe))
	detail._alarm_0()
	GM.mouse_override = Vector2(189.0, 133.0)
	detail._mouse_4()
	check(GM.file_exists(export_swe), "export click writes the legacy .swe level file")
	check(GM.file_exists(export_target), "export click also writes the .json file")
	check(LevelImport.is_supported_path("gb_detail_test.swe"), "importer accepts the .swe extension")
	var swe_read: LevelCodecV1.Result = LevelImport.read_document(
		GM._fix_path(export_swe), G.drez
	)
	check(swe_read.succeeded(), "exported .swe file authenticates and reads back as a level")
	check(swe_read.document.get("entities") == imported.document.get("entities"),
		"exported .swe preserves entities")
	DirAccess.remove_absolute(GM._fix_path(export_target))
	DirAccess.remove_absolute(GM._fix_path(export_swe))
	GM.mouse_override = null
	gb.instance_destroy()
	if detail != null and not detail._destroyed:
		detail._gm_draw()
		detail.instance_destroy()
	check(not GM.instance_exists(A.obj_bt_gb_play), "closing detail removes buttons")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(target))
	print("guardabot detail tests: %d checks, %d failed" % [checks, failures])
	await GM._quit_for_test(1 if failures else 0)
