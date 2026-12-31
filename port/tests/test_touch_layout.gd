extends Node
## SMM:WE 3.6.0 原版虚拟按键位置与尺寸回归：
## 对照 obj_persistent Other_12 / Other_13 的 virtual_key_add 参数（384×216 × s=2）。

var _fails: int = 0


func _ready() -> void:
	GM.auto_tick = false
	G.gw = 384.0
	G.gh = 216.0
	G.sm4j_style = 0.0
	var touch: TouchPlayControls = preload("res://ui/touch_play_controls.tscn").instantiate() as TouchPlayControls
	add_child(touch)
	touch.size = Vector2(768.0, 432.0)
	await get_tree().process_frame

	_check_rects(touch, TouchPlayControls.ORIGINAL_KEYS, "SMM:WE 3.6.0 default layout")
	_check(touch.button_caption(TouchPlayControls.RUN_LOCK) == "BR", "BR latch caption")
	_check(touch.button_caption(5) == "A", "A jump caption")
	_check(touch.button_caption(6) == "AL", "AL spin caption")
	_check(touch.button_caption(TouchPlayControls.GRAB) == "B", "B grab caption")

	G.sm4j_style = 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	_check_rects(touch, TouchPlayControls.SM4J_KEYS, "SMM:WE 3.6.0 sm4j layout")
	G.sm4j_style = 0.0
	await get_tree().process_frame
	await get_tree().process_frame

	var old_right: float = G.config.key_right
	var old_jump: float = G.config.key_jump
	G.config.key_right = 39.0
	G.config.key_jump = 32.0
	var r: Rect2 = TouchPlayControls.ORIGINAL_KEYS[1]
	var j: Rect2 = TouchPlayControls.ORIGINAL_KEYS[5]
	_touch(r.position * 2.0 + r.size, 0, true)
	_touch(j.position * 2.0 + j.size, 1, true)
	GM.tick()
	_check(GM.keyboard_check(int(G.derecha)) and GM.keyboard_check(int(G.saltar)), "Original rects drive multi-touch keys")
	_touch(Vector2.ZERO, 0, false)
	_touch(Vector2.ZERO, 1, false)
	GM.tick()
	_check(not GM.keyboard_check(int(G.derecha)) and not GM.keyboard_check(int(G.saltar)), "Touch release clears keys")
	G.config.key_right = old_right
	G.config.key_jump = old_jump

	touch.queue_free()
	await get_tree().process_frame
	print("Touch layout tests: %d failed" % _fails)
	await GM._quit_for_test(1 if _fails > 0 else 0)


func _check_rects(touch: TouchPlayControls, rects: Array[Rect2], label: String) -> void:
	_check(rects.size() == touch.get_child_count(), "%s button count" % label)
	for i: int in rects.size():
		var expected: Rect2 = Rect2(rects[i].position * 2.0, rects[i].size * 2.0)
		var btn: Control = touch.get_child(i) as Control
		_check(
			btn.position.is_equal_approx(expected.position) and btn.size.is_equal_approx(expected.size),
			"%s button %d rect expected %s got %s / %s" % [label, i, expected, btn.position, btn.size]
		)


func _touch(point: Vector2, index: int, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.position = point
	event.index = index
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_fails += 1
		printerr("FAIL: ", message)
