extends Node

var _checks: int = 0
var _failures: int = 0


func _check(value: bool, message: String) -> bool:
	_checks += 1
	if not value:
		_failures += 1
		printerr("FAIL: ", message)
	return value


func _ready() -> void:
	GM.auto_tick = false
	get_window().size = Vector2i(1152, 648)
	NativeUI.enabled_for_tests = true
	GM.game_start(A.rm_logo)
	GM.tick()
	await _test_smm1_style()
	await _test_nsmbu_animated_characters()
	await _test_endurance()
	NativeUI.close_panels()
	await get_tree().process_frame
	print("five feature tests: %d checks, %d failed" % [_checks, _failures])
	await GM._quit_for_test(1 if _failures > 0 else 0)


func _test_smm1_style() -> void:
	var root: Control = Control.new()
	add_child(root)
	var panel: Panel = Panel.new()
	root.add_child(panel)
	var button: Button = Button.new()
	button.name = "StartButton"
	root.add_child(button)
	var back: Button = Button.new()
	back.name = "BackButton"
	root.add_child(back)
	var edit: LineEdit = LineEdit.new()
	root.add_child(edit)
	HdSmm1Style.attach(root)
	_check(panel.has_meta(HdSmm1Style.STYLE_META), "Panel receives the SMM1 skin")
	if _check(button.has_meta(HdSmm1Style.STYLE_META), "Button receives the SMM1 skin"):
		var normal: StyleBoxFlat = button.get_theme_stylebox("normal") as StyleBoxFlat
		_check(normal != null and normal.bg_color == HdSmm1Style.GREEN, "Start button uses the green palette")
		_check(button.get_theme_color("font_color") == HdSmm1Style.TEXT_DARK, "Button text uses dark ink")
	_check(HdSmm1Style.palette_for("BackButton")[0] == HdSmm1Style.RED, "Back button uses the red palette")
	var late: Button = Button.new()
	late.name = "PlayButton"
	root.add_child(late)
	_check(late.has_meta(HdSmm1Style.STYLE_META), "Buttons added later are skinned")
	var muted: Color = HdSmm1Style.muted(HdSmm1Style.GREEN, 0.5)
	_check(muted.s < HdSmm1Style.GREEN.s, "Muted color lowers saturation")
	root.queue_free()
	await get_tree().process_frame
	_check(NativeUI.show_settings(), "Settings panel still opens with the skin")
	await get_tree().process_frame
	var settings: NativePanel = null
	for node: Node in NativeUI.find_children("*", "PanelContainer", true, false):
		if node is NativePanel and node.is_visible_in_tree():
			settings = node as NativePanel
			break
	if _check(settings != null, "Settings panel is mounted"):
		_check(settings.has_meta(HdSmm1Style.STYLE_META), "Mounted native panel receives the SMM1 skin")
	NativeUI.close_panels()
	await get_tree().process_frame


func _test_nsmbu_animated_characters() -> void:
	await get_tree().process_frame
	_check(
		NativeUI.find_child("HdCharacterOverlay", true, false) == null,
		"HD character artwork overlay is not mounted"
	)
	var original_style: float = G.apariencia
	var original_character: float = G.jugador
	var names: Array[String] = ["Mario", "Luigi", "Toad", "Toadette"]
	G.apariencia = Scr.NSMBU
	for character_id: int in [0, 1, 2, 3]:
		G.jugador = float(character_id)
		var u_player: PlayerBase = PlayerRegistry.spawn_player(192.0, 108.0, 0, 2.0)
		if not _check(
			u_player != null and u_player.object_index == A.obj_marioU,
			"U style spawns the obj_marioU player for %s" % names[character_id]
		):
			continue
		var sprite_id: int = int(u_player.get("sprite_index"))
		_check(GM.sprite_exists(sprite_id), "%s uses a registered sprite" % names[character_id])
		_check(GM.sprite_get_number(sprite_id) > 1.0, "%s uses an animated frame sequence" % names[character_id])
		var pal: Dictionary = NsmbuCharacterVisuals.palette_for_character(character_id)
		_check(String(pal.get("name", "")) == names[character_id], "%s keeps its character palette" % names[character_id])
		u_player.instance_destroy()
	G.apariencia = original_style
	G.jugador = original_character


func _test_endurance() -> void:
	_check(EnduranceRun != null, "EnduranceRun autoload exists")
	_check(EnduranceRun.state == EnduranceRun.State.IDLE, "Endurance starts idle")
	_check(not EnduranceRun.is_playing(), "Endurance is not playing at boot")
	_check(int(EnduranceRun.STAGE_COUNTS.get("normal", 0)) == 5, "Normal has five stages")
	_check(int(EnduranceRun.LIVES_BY_DIFFICULTY.get("normal", 0)) == 15, "Normal grants fifteen lives")
	var docs: Array[Dictionary] = EnduranceRun._build_gauntlet("normal")
	_check(docs.size() == 5, "Normal builds a five-course gauntlet")
	EnduranceRun.abandon()
	_check(EnduranceRun.state == EnduranceRun.State.IDLE, "Abandoning while idle is safe")
	_check(EnduranceRun.best_cleared() >= 0, "Local best cleared is readable")
	var hud: HdEnduranceHud = HdEnduranceHud.new()
	add_child(hud)
	await get_tree().process_frame
	hud.refresh({"stage": 2, "total": 5, "lives": 12, "time_ms": 61500})
	var stage_label: Label = hud.find_child("EnduranceStage", true, false) as Label
	_check(stage_label != null and stage_label.text.contains("2"), "HUD shows the current stage")
	var time_label: Label = hud.find_child("EnduranceTime", true, false) as Label
	_check(time_label != null and time_label.text.contains("1:01"), "HUD formats elapsed time")
	hud.show_result({
		"cleared": false, "cleared_count": 2, "total_count": 5,
		"time_ms": 61500, "lives_lost": 15, "uploaded": false,
	})
	var result: PanelContainer = hud.find_child("EnduranceResult", true, false) as PanelContainer
	_check(result != null and result.visible, "Result panel appears")
	var retry: Button = hud.find_child("EnduranceRetryButton", true, false) as Button
	_check(retry != null and not retry.text.is_empty(), "Retry button is labelled")
	hud.hide_result()
	_check(result != null and not result.visible, "Result panel hides")
	hud.queue_free()
	await get_tree().process_frame
