extends Node

var _failures: int = 0


func _ready() -> void:
	GM.auto_tick = false
	GM.game_start(A.rm_logo)
	_test_guardabot_head()
	_test_padded_source_image()
	_test_all_wide_sprites()
	print("Sprite paging tests: %d failed" % _failures)
	await GM._quit_for_test(1 if _failures else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)


func _test_guardabot_head() -> void:
	var sprite: GMSprite = GM.sprites[A.spr_guardabot_head_ch]
	_check(sprite.frames == 47 and sprite.width == 197 and sprite.height == 28, "Guardabot head metrics.")
	_check_paged(sprite, "spr_guardabot_head_ch")
	_check(sprite._pages.size() == 1, "Guardabot head fits in a single grid page.")
	if sprite._pages.is_empty():
		return
	var source: Image = sprite.texture().get_image()
	for frame: int in [0, 20, 41, 46]:
		var page_img: Image = sprite._pages[0].get_image()
		var rect: Rect2 = sprite.frame_src_rect(frame)
		var got: Image = page_img.get_region(
			Rect2i(int(rect.position.x), int(rect.position.y), int(rect.size.x), int(rect.size.y))
		)
		var want: Image = source.get_region(Rect2i(frame * sprite.width, 0, sprite.width, sprite.height))
		_check(got.get_data() == want.get_data(), "Frame %d pixels match the source strip." % frame)


func _test_padded_source_image() -> void:
	# Android ETC2/ASTC 会把贴图补齐到 4 像素块边界；分页必须容忍源图比逻辑
	# 画布更大并裁掉多出的边，否则超宽岩浆贴图会退回未分页的原始宽条。
	var width: int = 64
	var height: int = 38
	var frames: int = 136
	var padded: Image = Image.create(width * frames + 3, height + 2, false, Image.FORMAT_RGBA8)
	padded.fill(Color(0.0, 0.0, 0.0, 0.0))
	for frame: int in frames:
		var color: Color = Color8((frame % 7) * 32, (frame % 5) * 48, 64, 255)
		padded.fill_rect(Rect2i(frame * width, 0, width, height), color)
	var sprite: GMSprite = GMSprite.new()
	sprite.name = "padded_lava_test"
	sprite.frames = frames
	sprite.width = width
	sprite.height = height
	sprite.set_texture(ImageTexture.create_from_image(padded))
	sprite._pages_tried = false
	_check_paged(sprite, "padded_lava_test")
	if sprite._pages.is_empty():
		_check(false, "Padded source image still builds pages.")
		return
	var page_img: Image = sprite._pages[0].get_image()
	for frame: int in [0, 1, 63, 135]:
		var rect: Rect2 = sprite.frame_src_rect(frame)
		var got: Image = page_img.get_region(
			Rect2i(int(rect.position.x), int(rect.position.y), width, height)
		)
		var color: Color = Color8((frame % 7) * 32, (frame % 5) * 48, 64, 255)
		_check(got.get_pixel(0, 0) == color and got.get_pixel(width - 1, height - 1) == color,
			"Padded frame %d keeps its logical pixels." % frame)


func _test_all_wide_sprites() -> void:
	for id: int in GM.sprites.size():
		var sprite: GMSprite = GM.sprites[id]
		if sprite == null or sprite.frames <= 1:
			continue
		if sprite.width * sprite.frames <= GMSprite.MAX_PAGE_WIDTH:
			continue
		if sprite.width > GMSprite.MAX_PAGE_WIDTH or sprite.height > GMSprite.MAX_PAGE_HEIGHT:
			continue
		_check_paged(sprite, sprite.name)


func _check_paged(sprite: GMSprite, label: String) -> void:
	var seen: Dictionary = {}
	var rects: Array[Rect2] = []
	for frame: int in sprite.frames:
		var tex: Texture2D = sprite.frame_texture(frame)
		_check(tex != null, "%s frame %d has a texture." % [label, frame])
		if tex == null:
			continue
		_check(
			tex.get_width() <= GMSprite.MAX_PAGE_WIDTH and tex.get_height() <= GMSprite.MAX_PAGE_HEIGHT,
			"%s frame %d stays within the page limit (%dx%d)." % [label, frame, tex.get_width(), tex.get_height()]
		)
		var rect: Rect2 = sprite.frame_src_rect(frame)
		_check(
			rect.position.x >= 0.0 and rect.position.y >= 0.0
			and rect.end.x <= float(tex.get_width()) and rect.end.y <= float(tex.get_height()),
			"%s frame %d rect %s fits inside its page." % [label, frame, rect]
		)
		_check(
			int(rect.size.x) == sprite.width and int(rect.size.y) == sprite.height,
			"%s frame %d keeps the original frame size." % [label, frame]
		)
		var key: String = "%s@%s" % [tex.get_rid(), rect.position]
		_check(not seen.has(key), "%s frame %d has a unique page slot." % [label, frame])
		seen[key] = true
		rects.append(rect)
	_check(
		sprite.frame_texture(sprite.frames) == sprite.frame_texture(0)
		and sprite.frame_src_rect(sprite.frames) == sprite.frame_src_rect(0),
		"%s wraps frames consistently." % label
	)
	_check(
		sprite.frame_src_rect(-1) == rects[sprite.frames - 1],
		"%s handles negative frame indices." % label
	)
