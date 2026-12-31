extends Node
## SMM:WE 3.6.0 原版圆形虚拟按键位置、尺寸与 16:9 画面比例回归。

var _fails: int = 0


func _ready() -> void:
	GM.auto_tick = false
	G.gw = 384.0
	G.gh = 216.0
	var touch: TouchPlayControls = preload("res://ui/touch_play_controls.tscn").instantiate() as TouchPlayControls
	add_child(touch)
	touch.size = Vector2(768.0, 432.0)
	await get_tree().process_frame

	var centers: Array[Vector2] = TouchPlayControls.ORIGINAL_CENTERS
	var diameter: float = TouchPlayControls.BUTTON_DIAMETER
	_check(centers.size() == touch.get_child_count(), "Original button count")
	_check(TouchPlayControls.BUTTON_TEXTURES.size() == centers.size(), "Original button sprites")
	_check(TouchPlayControls.BUTTON_FRAMES.size() == centers.size() * 2, "Original button frames")
	for i: int in centers.size():
		if i == TouchPlayControls.PAUSE:
			continue
		var expected_pos: Vector2 = centers[i] * 2.0 - Vector2(diameter, diameter)
		var expected_size: Vector2 = Vector2(diameter * 2.0, diameter * 2.0)
		var btn: Control = touch.get_child(i) as Control
		_check(
			btn.position.is_equal_approx(expected_pos) and btn.size.is_equal_approx(expected_size),
			"Original round button %d rect expected %s / %s got %s / %s" % [
				i, expected_pos, expected_size, btn.position, btn.size
			]
		)
	_check(touch.button_caption(TouchPlayControls.RUN_LOCK) == "BR", "BR latch caption")
	_check(touch.button_caption(5) == "A", "A jump caption")
	_check(touch.button_caption(6) == "AL", "AL spin caption")
	_check(touch.button_caption(TouchPlayControls.GRAB) == "B", "B grab caption")

	var old_right: float = G.config.key_right
	var old_jump: float = G.config.key_jump
	G.config.key_right = 39.0
	G.config.key_jump = 32.0
	_touch(centers[1] * 2.0, 0, true)
	_touch(centers[5] * 2.0, 1, true)
	GM.tick()
	_check(
		GM.keyboard_check(int(G.derecha)) and GM.keyboard_check(int(G.saltar)),
		"Original round buttons drive multi-touch keys"
	)
	_touch(Vector2.ZERO, 0, false)
	_touch(Vector2.ZERO, 1, false)
	GM.tick()
	_check(not GM.keyboard_check(int(G.derecha)) and not GM.keyboard_check(int(G.saltar)), "Touch release clears keys")
	G.config.key_right = old_right
	G.config.key_jump = old_jump

	# 长屏（20:9）必须保持 16:9 居中，而不是拉伸铺满。
	var tall: Rect2 = GM.presentation.output_rect_for_size(Vector2(1600.0, 720.0), false)
	_check(tall.size.is_equal_approx(Vector2(1280.0, 720.0)), "16:9 output size on tall phone")
	_check(tall.position.is_equal_approx(Vector2(160.0, 0.0)), "16:9 output centered with pillarbox")

	# 触屏控件随 16:9 输出矩形缩放，圆形按钮保持正圆。
	touch.size = tall.size
	await get_tree().process_frame
	var btn_a: Control = touch.get_child(5) as Control
	_check(
		btn_a.size.is_equal_approx(Vector2(diameter * tall.size.x / 384.0, diameter * tall.size.y / 216.0)),
		"Round buttons scale with 16:9 output rect"
	)

	touch.queue_free()
	await get_tree().process_frame
	print("Touch layout tests: %d failed" % _fails)
	await GM._quit_for_test(1 if _fails > 0 else 0)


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
