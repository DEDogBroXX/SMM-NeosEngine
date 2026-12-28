class_name GMSprite
extends RefCounted

const COL_AABB: int = 0
const COL_PRECISE: int = 1
const COL_ROTRECT: int = 2
const MAX_PAGE_WIDTH: int = 2048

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
var _page_frames: int = 0
var _pages_tried: bool = false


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
	if frames <= 1 or width <= 0 or height <= 0 or width > MAX_PAGE_WIDTH:
		return
	var src: Texture2D = texture()
	var img: Image = null
	if src != null and src.get_width() > MAX_PAGE_WIDTH and src.get_width() == width * frames:
		img = src.get_image()
	if img != null and not img.is_empty() and img.is_compressed() and img.decompress() != OK:
		img = null
	if (
		img == null or img.is_empty()
		or img.get_width() != width * frames or img.get_height() != height
	):
		return
	var per_page: int = mini(int(floor(float(MAX_PAGE_WIDTH) / float(width))), frames)
	if per_page < 1 or per_page >= frames:
		return
	var page_count: int = int(ceil(float(frames) / float(per_page)))
	for page: int in range(page_count):
		var first: int = page * per_page
		var count: int = mini(per_page, frames - first)
		var page_img: Image = Image.create(width * count, height, false, img.get_format())
		page_img.blit_rect(img, Rect2i(first * width, 0, width * count, height), Vector2i.ZERO)
		_pages.append(ImageTexture.create_from_image(page_img))
	_page_frames = per_page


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
	var page: int = mini(int(floor(float(f) / float(_page_frames))), _pages.size() - 1)
	return _pages[page]


func frame_src_rect(frame: int) -> Rect2:
	if not _pages_tried:
		_ensure_pages()
	if _pages.is_empty():
		return Rect2(frame * width, 0.0, width, height)
	var f: int = _wrap_frame(frame)
	var page: int = mini(int(floor(float(f) / float(_page_frames))), _pages.size() - 1)
	return Rect2((f - page * _page_frames) * width, 0.0, width, height)


func set_texture(t: Texture2D) -> void:
	_tex = t
	_tex_tried = true
	_pages.clear()
	_page_frames = 0
	_pages_tried = true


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
