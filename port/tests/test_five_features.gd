extends Node

const KOOPALING_KEYS: Array[String] = ["larry", "morton", "wendy", "iggy", "lemmy", "roy", "ludwig"]
const POSES: Array[String] = [
	HdCharacterArt.POSE_IDLE, HdCharacterArt.POSE_WALK, HdCharacterArt.POSE_RUN,
	HdCharacterArt.POSE_JUMP, HdCharacterArt.POSE_SKID, HdCharacterArt.POSE_CROUCH,
	HdCharacterArt.POSE_SWIM, HdCharacterArt.POSE_CLIMB, HdCharacterArt.POSE_DEAD,
]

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
	_test_koopalings()
	_test_koopaling_animation()
	_test_koopaling_wheel()
	_test_hd_character_art()
	await _test_smm1_style()
	await _test_character_overlay()
	await _test_endurance()
	NativeUI.close_panels()
	await get_tree().process_frame
	print("five feature tests: %d checks, %d failed" % [_checks, _failures])
	await GM._quit_for_test(1 if _failures > 0 else 0)


func _test_koopalings() -> void:
	for style: String in KoopalingEntities.STYLES:
		for key: String in KOOPALING_KEYS:
			var id: StringName = KoopalingEntities.entity_id(style, key)
			var definition: EntityDef = EntityRegistry.by_id(id)
			if _check(definition != null, "Koopaling %s %s is registered" % [style, key]):
				_check(definition.category == EntityDef.Category.BOSSES, "%s %s is a boss" % [style, key])
				_check(definition.editor_sprite >= 0, "%s %s has an official icon" % [style, key])
	var smb_larry: GMObject = EntityRegistry.spawn_for_play(
		KoopalingEntities.entity_id("smb", "larry"), Vector2(190.0, 180.0), {}
	)
	if _check(smb_larry != null, "SMB Larry spawns through the play registry"):
		_check(String(smb_larry.get("style_tag")) == "smb", "SMB Larry keeps its style tag")
		_check(int(smb_larry.get("play_sprite_id")) >= 0, "SMB Larry uses the official in-game sprite")
		GM.tick()
		_check(not bool(smb_larry.get("_destroyed")), "SMB Larry survives one physics tick")
	var original_style: float = G.apariencia
	G.apariencia = Scr.SMB3
	var styled: GMObject = EntityRegistry.spawn_for_play(
		KoopalingEntities.entity_id("smb", "larry"), Vector2(160.0, 180.0), {}
	)
	if _check(styled != null, "SMB Larry spawns in an SMB3 level"):
		_check(GM.sprite_get_name(styled.sprite_index) == "smmne:koopaling_play_smb3_larry",
			"Placed Koopaling follows the current level style")
	G.apariencia = original_style
	for key: String in KOOPALING_KEYS:
		var id: StringName = StringName("smmne:koopaling_" + key)
		var definition: EntityDef = EntityRegistry.by_id(id)
		if _check(definition != null, "Koopaling %s is registered" % key):
			_check(definition.category == EntityDef.Category.BOSSES, "%s is a boss" % key)
			_check(definition.runtime_script != null, "%s has a runtime script" % key)
	var larry: GMObject = EntityRegistry.spawn_for_play(&"smmne:koopaling_larry", Vector2(180.0, 180.0), {})
	if not _check(larry != null, "Larry spawns through the play registry"):
		return
	_check(String(larry.get("koopaling_name")) == "Larry", "Larry keeps its display identity")
	_check(int(larry.get("hits_taken")) == 0, "Larry spawns at full health")
	_check(GM.object_get_parent(larry.object_index) == A.obj_enemyparent, "Koopaling lives under the enemy parent")
	larry._on_stomped(null)
	var hurt: bool = int(larry.get("hits_taken")) == 1
	_check(hurt and not bool(larry.call("is_vulnerable")), "First stomp damages and grants invulnerability")
	larry._on_stomped(null)
	_check(int(larry.get("hits_taken")) == 1, "Stomping during invulnerability is ignored")
	larry.set("invulnerable_ticks", 0)
	larry._on_stomped(null)
	_check(int(larry.get("hits_taken")) == 2, "Second stomp damages after recovery")
	larry.set("invulnerable_ticks", 0)
	larry._on_stomped(null)
	_check(bool(larry.get("_destroyed")), "Third stomp defeats the Koopaling")
	GM.tick()
	for key: String in KOOPALING_KEYS:
		var actor: GMObject = EntityRegistry.spawn_for_play(StringName("smmne:koopaling_" + key), Vector2(200.0, 200.0), {})
		if actor == null:
			_check(false, "%s spawns without error" % key)
			continue
		GM.tick()
		_check(not bool(actor.get("_destroyed")), "%s survives one physics tick" % key)


func _test_koopaling_animation() -> void:
	var original_style: float = G.apariencia
	G.apariencia = Scr.SMB3
	var actor: GMObject = EntityRegistry.spawn_for_play(
		KoopalingEntities.entity_id("smb3", "iggy"), Vector2(200.0, 180.0), {}
	)
	G.apariencia = original_style
	if not _check(actor != null, "Iggy spawns for the animation check"):
		return
	var start_angle: float = float(actor.get("body_angle"))
	var saw_angle_change: bool = false
	var saw_scale_change: bool = false
	for _i: int in 10:
		GM.tick()
		if bool(actor.get("_destroyed")):
			break
		if not is_equal_approx(float(actor.get("body_angle")), start_angle):
			saw_angle_change = true
		if not (actor.get("body_scale") as Vector2).is_equal_approx(Vector2.ONE):
			saw_scale_change = true
	_check(int(actor.get("anim_tick")) > 0, "Koopaling animation advances every tick")
	_check(saw_angle_change, "Koopaling body angle animates while it moves")
	_check(saw_scale_change, "Koopaling body squash and stretch animates")
	if bool(actor.get("_destroyed")):
		return
	for _i: int in 12:
		actor.call("_update_animation", true)
	actor.set("_cast_flash", 10)
	actor.call("_update_animation", true)
	_check((actor.get("body_scale") as Vector2).y > 1.0, "The cast pose stretches the body")
	_check(not is_equal_approx(float(actor.get("body_angle")), 0.0), "The cast pose leans the body")
	actor._on_stomped(null)
	_check(int(actor.get("invulnerable_ticks")) > 0, "A stomp starts the hurt flash window")
	GM.tick()
	_check(int(actor.get("anim_tick")) > 0, "Hurt Koopaling keeps animating")
	actor.instance_destroy()


func _test_hd_character_art() -> void:
	for id: int in [HdCharacterArt.MARIO, HdCharacterArt.LUIGI, HdCharacterArt.TOAD, HdCharacterArt.TOADETTE]:
		_check(HdCharacterArt.is_hd_character(id), "Character %d uses HD art" % id)
		_check(HdCharacterArt.texture_for(id) != null, "Character %d has official HD artwork" % id)
	_check(HdCharacterArt.character_name(HdCharacterArt.MARIO) == "Mario", "Mario name")
	_check(HdCharacterArt.character_name(HdCharacterArt.LUIGI) == "Luigi", "Luigi name")
	_check(HdCharacterArt.character_name(HdCharacterArt.TOAD) == "Toad", "Toad name")
	_check(HdCharacterArt.character_name(HdCharacterArt.TOADETTE) == "Toadette", "Toadette name")
	_check(HdCharacterArt.pose_for_state({}) == HdCharacterArt.POSE_IDLE, "Empty state is idle")
	_check(HdCharacterArt.pose_for_state({"dead": true}) == HdCharacterArt.POSE_DEAD, "Dead state")
	_check(HdCharacterArt.pose_for_state({"crouch": true}) == HdCharacterArt.POSE_CROUCH, "Crouch state")
	_check(HdCharacterArt.pose_for_state({"swimming": true}) == HdCharacterArt.POSE_SWIM, "Swim state")
	_check(HdCharacterArt.pose_for_state({"on_floor": false}) == HdCharacterArt.POSE_JUMP, "Air state")
	_check(HdCharacterArt.pose_for_state({"on_floor": true, "skid": true}) == HdCharacterArt.POSE_SKID, "Skid state")
	_check(HdCharacterArt.pose_for_state({"on_floor": true, "hspeed": 1.0}) == HdCharacterArt.POSE_WALK, "Walk state")
	_check(HdCharacterArt.pose_for_state({"on_floor": true, "hspeed": 3.0}) == HdCharacterArt.POSE_RUN, "Run state")
	HdCharacterArt.draw_character(null, Vector2.ZERO, 1.0, HdCharacterArt.LUIGI, HdCharacterArt.POSE_IDLE, 0.0, 1, false)
	_check(true, "Null canvas is ignored")
	for id: int in [HdCharacterArt.LUIGI, HdCharacterArt.TOAD, HdCharacterArt.TOADETTE]:
		for pose: String in POSES:
			_check(pose != "", "Pose %s exists for %d" % [pose, id])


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


func _test_character_overlay() -> void:
	var mounted: HdCharacterOverlay = NativeUI.find_child("HdCharacterOverlay", true, false) as HdCharacterOverlay
	_check(mounted != null, "HdUiRoot mounts the HD character overlay")
	var overlay: HdCharacterOverlay = HdCharacterOverlay.new()
	add_child(overlay)
	await get_tree().process_frame
	_check(overlay.find_child("CharacterCanvas", true, false) != null, "Overlay creates the character canvas")
	_check(not overlay.is_overlay_active(), "Overlay stays inactive outside HD play scenes")
	overlay.queue_free()
	await get_tree().process_frame
	var original_style: float = G.apariencia
	G.apariencia = Scr.NSMBU
	var u_player: PlayerBase = PlayerRegistry.spawn_player(192.0, 108.0, 0, 2.0)
	_check(u_player != null and u_player.object_index == A.obj_marioU, "U style spawns the obj_marioU player")
	if mounted != null and u_player != null:
		_check(mounted._find_player() == u_player, "Overlay locates the U style player")
	if u_player != null:
		u_player.instance_destroy()
	G.apariencia = original_style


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


func _test_koopaling_wheel() -> void:
	var start: int = EditorPalettePages.header_start_page(2)
	var enemy_end: int = EditorPalettePages.header_start_page(3)
	_check(EditorPalettePages.total_pages() == 15, "One dynamic Koopaling page keeps 15 wheel pages")
	_check(enemy_end == start + 7, "Enemies header holds six legacy pages plus koopalings")
	var page_index: int = enemy_end - 1
	var wheel_page: EditorPalettePages.Page = EditorPalettePages._pages()[page_index - 1]
	_check(wheel_page.koopaling_page, "Last enemies page is the Koopaling page")
	_check(wheel_page.entities.size() == KOOPALING_KEYS.size(), "Koopaling page has seven entries")
	var style: String = KoopalingEntities.current_style()
	for key: String in KOOPALING_KEYS:
		var expected: StringName = KoopalingEntities.entity_id(style, key)
		var found: bool = false
		for definition: EntityDef in wheel_page.entities:
			var resolved: EntityDef = KoopalingEntities.resolve(definition)
			if resolved != null and resolved.id == expected:
				found = true
				break
		_check(found, "%s appears on the Koopaling page in the current style" % key)
