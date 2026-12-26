extends RefCounted
## Original modular 64×64 pixel-art preview; never modifies canonical/game sprites.
const SKINS := ["#f0bc91", "#d99866", "#bc794d", "#94522e", "#703d25", "#482719"]
const HAIRS := ["#b8793d", "#743918", "#422a1d", "#222020"]
const SHIRTS := ["#677346", "#636e83", "#a24b3d"]
const PANTS := ["#3c4247", "#5a5146", "#303944"]
const OUTLINE := Color("#25211f")

static func render(body: int, skin_index: int, hairstyle: int, hair_index: int, clothes: int, direction: int) -> Image:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var skin := Color(SKINS[clampi(skin_index, 0, SKINS.size() - 1)])
	var hair := Color(HAIRS[clampi(hair_index, 0, HAIRS.size() - 1)])
	var shirt := Color(SHIRTS[clampi(clothes, 0, SHIRTS.size() - 1)])
	var pants := Color(PANTS[clampi(clothes, 0, PANTS.size() - 1)])
	var style := clampi(hairstyle, 0, 3)
	var feminine := body == 1
	# Front, right profile, rear, left profile. Left is the mirrored right drawing.
	if direction in [1, 3]:
		_side(img, skin, hair, shirt, pants, style, feminine)
		if direction == 3:
			img.flip_x()
	else:
		_front(img, skin, hair, shirt, pants, style, feminine, direction == 2)
	return img

static func _r(i: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	i.fill_rect(Rect2i(x, y, w, h), c)

static func _front(i: Image, s: Color, h: Color, shirt: Color, pants: Color, style: int, feminine: bool, rear: bool) -> void:
	var half := 9 if feminine else 10
	var hl := h.lightened(0.12)
	var hs := h.darkened(0.33)
	var ss := s.darkened(0.23)
	var sl := s.lightened(0.12)
	# Hair silhouette behind the shoulders.
	if style == 2:
		_r(i, 20, 12, 24, 21, OUTLINE)
		_r(i, 22, 12, 20, 19, hs)
	elif style == 3:
		_r(i, 27, 5, 10, 8, OUTLINE)
		_r(i, 29, 6, 6, 6, h)
	# Boots, legs, torso and arms in layered pixel clusters.
	_r(i, 22, 38, 20, 7, OUTLINE)
	_r(i, 23, 44, 9, 13, OUTLINE)
	_r(i, 33, 44, 9, 13, OUTLINE)
	_r(i, 22, 54, 11, 5, OUTLINE)
	_r(i, 32, 54, 11, 5, OUTLINE)
	_r(i, 24, 40, 16, 5, pants)
	_r(i, 25, 45, 5, 10, pants)
	_r(i, 34, 45, 6, 10, pants.darkened(0.14))
	_r(i, 25, 45, 2, 8, pants.lightened(0.12))
	_r(i, 24, 55, 7, 2, Color("#6d4b32"))
	_r(i, 34, 55, 7, 2, Color("#4d3829"))
	_r(i, 32-half-3, 26, 2*half+6, 15, OUTLINE)
	_r(i, 32-half, 25, 2*half, 17, OUTLINE)
	_r(i, 33-half, 27, 2*half-2, 13, shirt)
	_r(i, 33-half, 27, 2*half-2, 3, shirt.lightened(0.10))
	_r(i, 34, 31, half-3, 8, shirt.darkened(0.16))
	_r(i, 17, 29, 7, 13, OUTLINE)
	_r(i, 40, 29, 7, 13, OUTLINE)
	_r(i, 18, 30, 5, 6, shirt.lightened(0.10))
	_r(i, 41, 30, 5, 6, shirt.darkened(0.14))
	_r(i, 18, 36, 5, 5, s)
	_r(i, 41, 36, 5, 5, ss)
	_r(i, 19, 37, 2, 3, sl)
	# Neck and head; rear differs in shading and omits facial features.
	_r(i, 28, 23, 8, 6, OUTLINE)
	_r(i, 29, 23, 6, 5, ss)
	_r(i, 23, 10, 18, 15, OUTLINE)
	_r(i, 24, 8, 16, 18, OUTLINE)
	_r(i, 25, 11, 14, 14, s)
	_r(i, 24, 18, 2, 4, ss)
	_r(i, 38, 18, 2, 4, ss)
	_r(i, 26, 21, 11, 3, ss)
	if not rear:
		_r(i, 27, 15, 9, 2, sl)
		_r(i, 27, 18, 2, 2, OUTLINE)
		_r(i, 35, 18, 2, 2, OUTLINE)
		_r(i, 31, 20, 2, 2, sl)
		_r(i, 31, 23, 3, 1, ss.darkened(0.15))
	else:
		_r(i, 25, 11, 14, 10, h if style != 1 else ss)
	if style != 1:
		_r(i, 23, 9, 18, 5, OUTLINE)
		_r(i, 25, 7, 14, 3, OUTLINE)
		_r(i, 25, 9, 14, 5, h)
		_r(i, 27, 9, 8, 2, hl)
		_r(i, 24, 13, 3, 5, hs)
		_r(i, 37, 12, 3, 6, hs)
		if rear:
			_r(i, 26, 13, 12, 7, h)
		elif style == 0:
			_r(i, 28, 13, 10, 2, h)
		elif style == 2:
			_r(i, 22, 16, 4, 12, hs)
			_r(i, 38, 15, 4, 13, h)
	else:
		_r(i, 25, 9, 14, 2, h.darkened(0.15))

static func _side(i: Image, s: Color, h: Color, shirt: Color, pants: Color, style: int, feminine: bool) -> void:
	var ss := s.darkened(0.28)
	var hs := h.darkened(0.28)
	# Profile has a staggered stance and a face projecting right.
	if style == 2:
		_r(i, 21, 12, 11, 20, OUTLINE)
		_r(i, 22, 12, 9, 18, hs)
	elif style == 3:
		_r(i, 21, 9, 8, 8, OUTLINE)
		_r(i, 22, 10, 6, 6, h)
	_r(i, 23, 39, 18, 7, OUTLINE)
	_r(i, 23, 45, 10, 12, OUTLINE)
	_r(i, 32, 43, 9, 14, OUTLINE)
	_r(i, 23, 54, 13, 5, OUTLINE)
	_r(i, 32, 53, 13, 5, OUTLINE)
	_r(i, 25, 44, 6, 11, pants.darkened(0.22))
	_r(i, 33, 43, 6, 11, pants)
	_r(i, 25, 55, 9, 2, Color("#4d3829"))
	_r(i, 34, 54, 9, 2, Color("#6d4b32"))
	var torso := 15 if feminine else 17
	_r(i, 24, 25, torso, 18, OUTLINE)
	_r(i, 25, 27, torso-2, 13, shirt)
	_r(i, 26, 27, torso-4, 3, shirt.lightened(0.10))
	_r(i, 25, 30, 8, 14, OUTLINE)
	_r(i, 26, 31, 6, 6, shirt.darkened(0.12))
	_r(i, 26, 37, 6, 6, s)
	_r(i, 27, 38, 2, 4, ss)
	_r(i, 29, 23, 8, 5, OUTLINE)
	_r(i, 30, 23, 6, 4, ss)
	_r(i, 24, 10, 17, 15, OUTLINE)
	_r(i, 26, 8, 12, 17, OUTLINE)
	_r(i, 27, 11, 13, 13, s)
	_r(i, 39, 17, 4, 4, OUTLINE)
	_r(i, 39, 18, 3, 2, s)
	_r(i, 35, 17, 2, 2, OUTLINE)
	_r(i, 38, 22, 2, 1, ss)
	_r(i, 28, 21, 9, 3, ss)
	if style != 1:
		_r(i, 24, 9, 16, 6, OUTLINE)
		_r(i, 26, 7, 12, 4, OUTLINE)
		_r(i, 26, 9, 12, 5, h)
		_r(i, 28, 9, 8, 2, h.lightened(0.12))
		_r(i, 24, 13, 6, 8, hs)
		if style == 2:
			_r(i, 23, 15, 6, 14, h)
	else:
		_r(i, 27, 9, 11, 2, hs)
