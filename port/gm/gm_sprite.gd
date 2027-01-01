class_name GMSprite
extends RefCounted

const COL_AABB: int = 0
const COL_PRECISE: int = 1
const COL_ROTRECT: int = 2
const MAX_PAGE_WIDTH: int = 2048
const MAX_PAGE_HEIGHT: int = 2048
## 常见安卓 GPU 的 2D 纹理上限保守值：超宽条若分页失败又超过该宽度，
## 采样会落进被驱动截断的区域，表现为花屏/乱码（岩浆）或整条消失。
const GPU_SAFE_WIDTH: int = 4096

var index: int = -1
var name: String = ""
var texture_path: String = ""
var frames: int = 1
var width: int = 0
var height: int = 0
var xo: float = 0.0
var yo: float = 0.0
var bl: int = 0
var bt: int = 0
var br: int = 0
var bb: int = 0
var kind: int = 1
var colcheck: int = COL_AABB
var tick_speed: float = 1.0

var masks: Array[PackedByteArray] = []
var mask_stride: int = 0
var _tex: Texture2D = null
var cull_r: float = 0.0
var _tex_tried: bool = false
var _pages: Array[Texture2D] = []
var _page_cols: int = 0
var _page_frames: int = 0
var _pages_tried: bool = false
var _frame_rids: Array[RID] = []
var _frame_rects: Array[Rect2] = []


func texture() -> Texture2D:
	if not _tex_tried:
		_tex_tried = true
		if not texture_path.is_empty() and ResourceLoader.exists(texture_path, "Texture2D"):
			_tex = load(texture_path) as Texture2D
		if _tex != null:
			return _tex
		var path: String = "res://assets/sprites/%s.png" % name
		if ResourceLoader.exists(path):
			_tex = load(path) as Texture2D
		else:
			push_warning("GMSprite: 找不到贴图 %s" % path)
	return _tex


func _ensure_pages() -> void:
	if _pages_tried:
		return
	_pages_tried = true
	if (
		frames <= 1 or width <= 0 or height <= 0
		or width > MAX_PAGE_WIDTH or height > MAX_PAGE_HEIGHT
		or width * frames <= MAX_PAGE_WIDTH
	):
		return
	var img: Image = _source_image()
	if img == null:
		return
	# Android 的 ETC2/ASTC 导入会把贴图补齐到 4 像素块边界（例如岩浆条高度
	# 38→40），也可能带导入边距。只要求源图至少覆盖逻辑画布，多出的像素在
	# blit 时裁掉；绝不能让尺寸不等导致整条超宽贴图放弃分页，否则 GPU 只能
	# 采样超过 8192 的原始宽条，直接出现岩浆花屏/乱码。
	if img.get_width() < width * frames or img.get_height() < height:
		return
	var cols: int = maxi(1, mini(frames, int(floor(float(MAX_PAGE_WIDTH) / float(width)))))
	var rows: int = maxi(1, int(floor(float(MAX_PAGE_HEIGHT) / float(height))))
	var per_page: int = cols * rows
	var page_count: int = int(ceil(float(frames) / float(per_page)))
	for page: int in range(page_count):
		var first: int = page * per_page
		var count: int = mini(per_page, frames - first)
		var page_rows: int = int(ceil(float(count) / float(cols)))
		var page_img: Image = Image.create(cols * width, page_rows * height, false, img.get_format())
		for slot: int in range(count):
			var src_x: int = (first + slot) * width
			var dst: Vector2i = Vector2i((slot % cols) * width, int(floor(float(slot) / float(cols))) * height)
			page_img.blit_rect(img, Rect2i(src_x, 0, width, height), dst)
		_pages.append(ImageTexture.create_from_image(page_img))
	_page_cols = cols
	_page_frames = per_page


func _source_image() -> Image:
	# The CPU-side image is authoritative: a device may clamp or reject the GPU
	# texture when the strip is wider than its texture limit, while the imported
	# pixels are still intact.
	var src: Texture2D = texture()
	if src != null:
		var img: Image = src.get_image()
		if img != null and not img.is_empty():
			if img.is_compressed():
				var unpacked: Image = img.duplicate() as Image
				if unpacked != null and unpacked.decompress() == OK and not unpacked.is_empty():
					return unpacked
			else:
				return img
	# 真机上超宽 CompressedTexture2D 的 get_image() 可能返回空数据；此时退回
	# 直接解码随包分发的原始 PNG（见导出预设 include_filter）。
	var raw: String = texture_path
	if raw.is_empty():
		raw = "res://assets/sprites/%s.png" % name
	if not raw.is_empty() and FileAccess.file_exists(raw):
		var img: Image = Image.load_from_file(raw)
		if img != null and not img.is_empty():
			return img
	return null


## 分页不可用时真实可采样的源宽：安卓上超宽条会被 GPU 上限截断。
func _effective_strip_width() -> int:
	var tex: Texture2D = texture()
	var w: int = tex.get_width() if tex != null else 0
	if w > GPU_SAFE_WIDTH and _pages.is_empty() and OS.get_name() == "Android":
		return GPU_SAFE_WIDTH
	return w


func _wrap_frame(frame: int) -> int:
	if frames <= 0:
		return 0
	var wrapped: int = frame % frames
	return wrapped + frames if wrapped < 0 else wrapped


func frame_texture(frame: int) -> Texture2D:
	if not _pages_tried:
		_ensure_pages()
	if _pages.is_empty():
		return texture()
	var f: int = _wrap_frame(frame)
	return _pages[mini(int(floor(float(f) / float(_page_frames))), _pages.size() - 1)]


func frame_src_rect(frame: int) -> Rect2:
	if not _pages_tried:
		_ensure_pages()
	var f: int = _wrap_frame(frame)
	if _pages.is_empty():
		var max_frames: int = frames
		var tex_w: int = _effective_strip_width()
		if tex_w > 0 and tex_w < width * frames:
			# 设备纹理被截断时只在完整帧之间循环，避免越界环绕撕裂或定格在末帧。
			max_frames = maxi(1, tex_w / width)
		return Rect2(float((f % max_frames) * width), 0.0, width, height)
	var local: int = f % _page_frames
	var col: int = local % _page_cols
	var row: int = int(floor(float(local) / float(_page_cols)))
	return Rect2(col * width, row * height, width, height)


## 每帧绘制都会查询帧纹理 RID 与源矩形；首次使用时一次性缓存，避免每帧
## 重复做纹理 RID 转换、除法与 Rect2 构造（关卡内每帧可达数百次）。
func frame_rid(frame: int) -> RID:
	if _frame_rids.is_empty():
		_build_frame_cache()
	var f: int = _wrap_frame(frame)
	return _frame_rids[mini(f, _frame_rids.size() - 1)]


func frame_rect(frame: int) -> Rect2:
	if _frame_rects.is_empty():
		_build_frame_cache()
	var f: int = _wrap_frame(frame)
	return _frame_rects[mini(f, _frame_rects.size() - 1)]


func _build_frame_cache() -> void:
	if not _pages_tried:
		_ensure_pages()
	var count: int = maxi(1, frames)
	var base_rid: RID = texture().get_rid() if texture() != null else RID()
	var max_frames: int = count
	if _pages.is_empty():
		var tex_w: int = _effective_strip_width()
		if tex_w > 0 and tex_w < width * count:
			max_frames = maxi(1, tex_w / width)
	_frame_rids.resize(count)
	_frame_rects.resize(count)
	for f: int in range(count):
		if _pages.is_empty():
			_frame_rids[f] = base_rid
			_frame_rects[f] = Rect2(float((f % max_frames) * width), 0.0, width, height)
		else:
			var page: int = mini(int(floor(float(f) / float(_page_frames))), _pages.size() - 1)
			_frame_rids[f] = _pages[page].get_rid()
			var local: int = f % _page_frames
			var col: int = local % _page_cols
			var row: int = int(floor(float(local) / float(_page_cols)))
			_frame_rects[f] = Rect2(col * width, row * height, width, height)


func set_texture(t: Texture2D) -> void:
	_tex = t
	_tex_tried = true
	_pages.clear()
	_page_cols = 0
	_page_frames = 0
	_pages_tried = true
	_frame_rids.clear()
	_frame_rects.clear()


func update_cull_radius() -> void:
	var ex: float = maxf(xo, float(width) - xo)
	var ey: float = maxf(yo, float(height) - yo)
	cull_r = sqrt(ex * ex + ey * ey) + 1.0


static func build_precise_masks(
	img: Image, frames: int, width: int, height: int, bl: int, bt: int, br: int, bb: int,
	alpha_tolerance: int = 0,
) -> Array[PackedByteArray]:
	var result: Array[PackedByteArray] = []
	if (
		img == null or img.is_empty() or frames < 1 or width < 1 or height < 1
		or img.get_size() != Vector2i(width * frames, height)
		or bl < 0 or bt < 0 or br < bl or bb < bt or br >= width or bb >= height
	):
		return result
	if img.is_compressed():
		img = img.duplicate() as Image
		if img.decompress() != OK:
			return result
	var stride: int = (br - bl + 8) >> 3
	var threshold: int = clampi(alpha_tolerance, 0, 255)
	for frame: int in frames:
		var mask: PackedByteArray = PackedByteArray()
		mask.resize(stride * (bb - bt + 1))
		var frame_left: int = frame * width
		for y: int in range(bt, bb + 1):
			var row: int = (y - bt) * stride
			for x: int in range(bl, br + 1):
				if roundi(img.get_pixel(frame_left + x, y).a * 255.0) > threshold:
					var bit: int = x - bl
					var byte_index: int = row + (bit >> 3)
					mask[byte_index] |= 1 << (7 - (bit & 7))
		result.append(mask)
	return result


func mask_set(img: int, u: float, v: float, use_floor: bool) -> bool:
	if masks.is_empty():
		return true
	var iu: int
	var iv: int
	if use_floor:
		iu = floori(u)
		iv = floori(v)
	else:
		iu = int(u)
		iv = int(v)
	if iu < bl or iu > br or iv < bt or iv > bb:
		return false
	iu -= bl
	iv -= bt
	var m: PackedByteArray = masks[img]
	return (m[iv * mask_stride + (iu >> 3)] & (1 << (7 - (iu & 7)))) != 0


func wrap_mask_index(img: int) -> int:
	var n: int = masks.size()
	if n <= 1:
		return 0
	img = img % n
	if img < 0:
		img += n
	return img
