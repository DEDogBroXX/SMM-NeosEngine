extends Node

## Regression tests for hidden runtime bugs found in the repository audit.

var _failures: int = 0


func _ready() -> void:
	GM.auto_tick = false
	GM.game_start(A.rm_logo)
	_test_course_world_button()
	_test_editor_save_without_markers()
	_test_collision_guards()
	_test_release_edge()
	_test_import_callback_token()
	_test_truncated_sprite_wrap()
	_test_touch_press_hold()
	print("Hidden bug regression tests: %d failed" % _failures)
	await GM._quit_for_test(1 if _failures else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)


func _test_course_world_button() -> void:
	_check(not NativeUI.uses_native_ui(), "Pixel UI is the default skin.")
	GM.room_goto(A.rm_title)
	for i: int in 5:
		GM.tick()
	NativeUI.open_course_world_from_intro("multiplayer")
	_check(NativeUI.get("_panel") != null, "Global Course button opens Course World in pixel mode.")
	NativeUI.close_panels()


func _test_editor_save_without_markers() -> void:
	var previous_directory: String = G.editor.levels_directory
	G.editor.levels_directory = "user://hidden_bug_levels/"
	var directory: String = GM._fix_path(G.editor.levels_directory)
	var path: String = directory.path_join("HiddenBugSave.smmne.json")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	EditorLevelFiles.remember({}, {})
	var err: String = EditorLevelFiles.save("HiddenBugSave", true)
	_check(err.is_empty(), "Editor save succeeds without marker instances: %s" % err)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(parsed is Dictionary, "Saved level is valid JSON.")
	if parsed is Dictionary:
		var settings: Dictionary = parsed.get("settings", {})
		_check(
			float(settings.get("time_limit", 0.0)) == 300.0,
			"Missing timer falls back to 300.",
		)
		_check(
			settings.has("start_ground_y") and settings.has("goal_pos")
			and settings.get("water") is Dictionary,
			"Missing markers still serialize defaults.",
		)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	G.editor.levels_directory = previous_directory


func _test_collision_guards() -> void:
	_check(
		CollisionWorld._key(40000, 40000) != CollisionWorld._key(-25536, 40000),
		"Collision grid keys no longer wrap 16-bit cell offsets.",
	)
	GM.room_goto(A.rm_editor)
	for i: int in 5:
		GM.tick()
	var inst: GMObject = GM.instance_find(A.obj_ground2, 0)
	if inst != null:
		var old_xscale: float = inst.image_xscale
		var old_yscale: float = inst.image_yscale
		inst.image_xscale = 0.0
		inst._bb_dirty = true
		var col: CollisionWorld = GM.runtime._collision
		_check(
			not col._precise_rect(inst, inst.x - 8.0, inst.y - 8.0, inst.x + 8.0, inst.y + 8.0),
			"Zero xscale precise rect returns false without dividing by zero.",
		)
		_check(
			not col.pair_test(inst, inst),
			"Zero xscale precise pair returns false without dividing by zero.",
		)
		inst.image_xscale = old_xscale
		inst.image_yscale = old_yscale


func _test_release_edge() -> void:
	var vk: int = GMCompatibility.vk_space
	GM.keyboard_key_press(vk)
	GM._input_router.begin_step()
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.pressed = false
	GM._input_router.observe_release(ev)
	GM._input_router._finish_release(ev.get_instance_id())
	GM._input_router.begin_step()
	_check(GM.keyboard_check_released(vk), "GUI-consumed release still emits a release edge.")
	GM._input_router.clear_held_input()


func _test_import_callback_token() -> void:
	var received: Array[String] = []
	var callback: Callable = func(path: String) -> void: received.append(path)
	LevelImport.cancel_choose_file()
	LevelImport._pending_callback = callback
	LevelImport._dialog_token = 7
	LevelImport.cancel_choose_file()
	LevelImport._on_dialog_closed(true, PackedStringArray(["a.swe"]), 7)
	_check(received.is_empty(), "Stale dialog callback is discarded after cancel.")
	LevelImport._pending_callback = callback
	LevelImport._dialog_token = 8
	LevelImport._on_dialog_closed(true, PackedStringArray(["b.swe"]), 8)
	_check(received.size() == 1 and received[0] == "b.swe", "Active dialog callback delivers the path.")
	LevelImport.cancel_choose_file()


func _test_truncated_sprite_wrap() -> void:
	var sprite: GMSprite = GMSprite.new()
	sprite.name = "truncated_test"
	sprite.width = 197
	sprite.height = 28
	sprite.frames = 10
	var img: Image = Image.create(197 * 3, 28, false, Image.FORMAT_RGBA8)
	sprite.set_texture(ImageTexture.create_from_image(img))
	_check(
		int(sprite.frame_src_rect(3).position.x) == 0
		and int(sprite.frame_src_rect(4).position.x) == 197
		and int(sprite.frame_src_rect(5).position.x) == 394,
		"Truncated sprite cycles complete frames instead of freezing.",
	)


func _test_touch_press_hold() -> void:
	var router: InputRouter = InputRouter.new()
	router.initialize(get_viewport(), func(point: Vector2) -> Vector2: return point)
	var button: int = int(GMCompatibility.mb_left)
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	var release: InputEventMouseButton = InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	router.set_touch_press_hold(true)
	router.handle_event(press)
	router.begin_step()
	_check(
		not router.mouse_check_button(button) and not router.mouse_check_button_pressed(button),
		"Touch press waits in the hold window before reaching the game.",
	)
	router.clear_mouse_buttons()
	router.begin_step()
	router.handle_event(release)
	router.begin_step()
	_check(
		not router.mouse_check_button_pressed(button) and not router.mouse_check_button_released(button),
		"Pan cancel discards both the held press and its release.",
	)
	router.handle_event(press)
	for i: int in InputRouter.TOUCH_PRESS_HOLD_TICKS:
		router.begin_step()
	_check(
		router.mouse_check_button_pressed(button) and router.mouse_check_button(button),
		"A single touch press arrives after the hold window.",
	)
	router.handle_event(release)
	router.begin_step()
	_check(
		router.mouse_check_button_released(button) and not router.mouse_check_button(button),
		"A single touch release arrives one tick after its press.",
	)
	router.handle_event(press)
	router.begin_step()
	_check(not router.mouse_check_button_pressed(button), "A quick tap is still held during the window.")
	router.handle_event(release)
	router.begin_step()
	_check(
		router.mouse_check_button_pressed(button) and router.mouse_check_button(button),
		"A quick tap flushes its press when released early.",
	)
	router.begin_step()
	_check(router.mouse_check_button_released(button), "A quick tap delivers its release on the next tick.")
	router.set_touch_press_hold(false)
