class_name Art
## Every pixel in the game is painted here at runtime and cached as a texture.

const OUTLINE := Color("#1a1423")
const SPR := 24   # player sprite canvas size; feet sit at (12, 22)

static var _cache: Dictionary = {}
static var _font: ImageTexture = null
static var _font_cols: Dictionary = {}

const GLYPHS := {
	"A": [0x7E, 0x11, 0x11, 0x11, 0x7E], "B": [0x7F, 0x49, 0x49, 0x49, 0x36],
	"C": [0x3E, 0x41, 0x41, 0x41, 0x22], "D": [0x7F, 0x41, 0x41, 0x41, 0x3E],
	"E": [0x7F, 0x49, 0x49, 0x49, 0x41], "F": [0x7F, 0x09, 0x09, 0x09, 0x01],
	"G": [0x3E, 0x41, 0x49, 0x49, 0x7A], "H": [0x7F, 0x08, 0x08, 0x08, 0x7F],
	"I": [0x00, 0x41, 0x7F, 0x41, 0x00], "J": [0x20, 0x40, 0x41, 0x3F, 0x01],
	"K": [0x7F, 0x08, 0x14, 0x22, 0x41], "L": [0x7F, 0x40, 0x40, 0x40, 0x40],
	"M": [0x7F, 0x02, 0x0C, 0x02, 0x7F], "N": [0x7F, 0x04, 0x08, 0x10, 0x7F],
	"O": [0x3E, 0x41, 0x41, 0x41, 0x3E], "P": [0x7F, 0x09, 0x09, 0x09, 0x06],
	"Q": [0x3E, 0x41, 0x51, 0x21, 0x5E], "R": [0x7F, 0x09, 0x19, 0x29, 0x46],
	"S": [0x46, 0x49, 0x49, 0x49, 0x31], "T": [0x01, 0x01, 0x7F, 0x01, 0x01],
	"U": [0x3F, 0x40, 0x40, 0x40, 0x3F], "V": [0x1F, 0x20, 0x40, 0x20, 0x1F],
	"W": [0x3F, 0x40, 0x38, 0x40, 0x3F], "X": [0x63, 0x14, 0x08, 0x14, 0x63],
	"Y": [0x07, 0x08, 0x70, 0x08, 0x07], "Z": [0x61, 0x51, 0x49, 0x45, 0x43],
	"0": [0x3E, 0x51, 0x49, 0x45, 0x3E], "1": [0x00, 0x42, 0x7F, 0x40, 0x00],
	"2": [0x42, 0x61, 0x51, 0x49, 0x46], "3": [0x21, 0x41, 0x45, 0x4B, 0x31],
	"4": [0x18, 0x14, 0x12, 0x7F, 0x10], "5": [0x27, 0x45, 0x45, 0x45, 0x39],
	"6": [0x3C, 0x4A, 0x49, 0x49, 0x30], "7": [0x01, 0x71, 0x09, 0x05, 0x03],
	"8": [0x36, 0x49, 0x49, 0x49, 0x36], "9": [0x06, 0x49, 0x49, 0x29, 0x1E],
	"!": [0x00, 0x00, 0x5F, 0x00, 0x00], ".": [0x00, 0x60, 0x60, 0x00, 0x00],
	",": [0x00, 0x50, 0x30, 0x00, 0x00], ":": [0x00, 0x36, 0x36, 0x00, 0x00],
	"-": [0x08, 0x08, 0x08, 0x08, 0x08], "'": [0x00, 0x05, 0x03, 0x00, 0x00],
	"/": [0x20, 0x10, 0x08, 0x04, 0x02], "+": [0x08, 0x08, 0x3E, 0x08, 0x08],
	"?": [0x02, 0x01, 0x51, 0x09, 0x06], ">": [0x41, 0x22, 0x14, 0x08, 0x00],
	"<": [0x00, 0x08, 0x14, 0x22, 0x41], "=": [0x14, 0x14, 0x14, 0x14, 0x14],
}


# ---------------------------------------------------------------- text

static func _ensure_font() -> void:
	if _font != null:
		return
	var keys: Array = GLYPHS.keys()
	var img := Image.create_empty(keys.size() * 6, 8, false, Image.FORMAT_RGBA8)
	for i in keys.size():
		var g: Array = GLYPHS[keys[i]]
		_font_cols[keys[i]] = i
		for x in 5:
			var col: int = g[x]
			for y in 8:
				if col & (1 << y):
					img.set_pixel(i * 6 + x, y, Color.WHITE)
	_font = ImageTexture.create_from_image(img)


static func text_width(s: String, scale := 1) -> int:
	return maxi(0, s.length() * 6 - 1) * scale


## A bevelled UI panel: dark fill, outline, a lit top edge and an optional accent stripe.
static func panel(ci: CanvasItem, r: Rect2, accent := Color(0, 0, 0, 0), alpha := 0.9) -> void:
	r = Rect2(r.position.floor(), r.size.floor())
	ci.draw_rect(r.grow(1.0), Color(OUTLINE, alpha))
	ci.draw_rect(r, Color(0.13, 0.11, 0.2, alpha))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1, 1, 1, 0.16 * alpha))
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), Color(0, 0, 0, 0.35 * alpha))
	if accent.a > 0.0:
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), accent)


static func text(ci: CanvasItem, pos: Vector2, s: String, col := Color.WHITE, scale := 1, shadow := true) -> void:
	_ensure_font()
	if shadow:
		_text_raw(ci, pos + Vector2(scale, scale), s, Color(0.05, 0.03, 0.1, col.a * 0.9), scale)
	_text_raw(ci, pos, s, col, scale)


static func text_c(ci: CanvasItem, center_x: float, y: float, s: String, col := Color.WHITE, scale := 1, shadow := true) -> void:
	text(ci, Vector2(floorf(center_x - text_width(s, scale) / 2.0), y), s, col, scale, shadow)


static func _text_raw(ci: CanvasItem, pos: Vector2, s: String, col: Color, scale: int) -> void:
	var x := pos.x
	for c in s:
		if _font_cols.has(c):
			var i: int = _font_cols[c]
			ci.draw_texture_rect_region(_font, Rect2(x, pos.y, 5 * scale, 8 * scale), Rect2(i * 6, 0, 5, 8), col)
		x += 6 * scale


static func _img_text(img: Image, x: int, y: int, s: String, col: Color) -> void:
	var cx := x
	for c in s:
		if GLYPHS.has(c):
			var g: Array = GLYPHS[c]
			for i in 5:
				var bits: int = g[i]
				for j in 8:
					if bits & (1 << j):
						img.set_pixel(cx + i, y + j, col)
		cx += 6


# ---------------------------------------------------------------- players

static func _p(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x + 4, y + 2, w, h), c)


static func _head(img: Image, species: String, f: String) -> void:
	var k := Color("#1a1423")
	var w := Color("#f7f4ea")
	match species:
		"frog":
			var g := Color("#5ec25a")
			var d := Color("#2f7f3f")
			var l := Color("#c9e88c")
			if f == "side":
				_p(img, 3, 3, 10, 6, g)
				_p(img, 4, 2, 7, 1, g)
				_p(img, 8, 0, 4, 3, g)
				_p(img, 9, 0, 3, 2, w)
				_p(img, 10, 1, 2, 1, k)
				_p(img, 7, 7, 6, 1, d)
				_p(img, 8, 8, 5, 1, l)
			else:
				_p(img, 3, 3, 10, 6, g)
				_p(img, 4, 2, 8, 1, g)
				_p(img, 3, 0, 3, 3, g)
				_p(img, 10, 0, 3, 3, g)
				if f == "front":
					_p(img, 3, 0, 3, 2, w)
					_p(img, 10, 0, 3, 2, w)
					_p(img, 4, 1, 1, 1, k)
					_p(img, 11, 1, 1, 1, k)
					_p(img, 5, 7, 6, 1, d)
					_p(img, 4, 8, 8, 1, l)
				else:
					_p(img, 5, 5, 2, 1, d)
					_p(img, 9, 6, 2, 1, d)
		"fox":
			var o := Color("#ec7f2f")
			var dk := Color("#a34f1f")
			if f == "side":
				_p(img, 4, 3, 9, 6, o)
				_p(img, 5, 2, 7, 1, o)
				_p(img, 5, 1, 3, 1, o)
				_p(img, 5, 0, 2, 1, dk)
				_p(img, 11, 6, 4, 2, w)
				_p(img, 14, 6, 1, 1, k)
				_p(img, 10, 4, 1, 2, k)
			else:
				_p(img, 3, 3, 10, 6, o)
				_p(img, 4, 2, 8, 1, o)
				_p(img, 3, 1, 2, 1, o)
				_p(img, 11, 1, 2, 1, o)
				_p(img, 3, 0, 1, 1, dk)
				_p(img, 12, 0, 1, 1, dk)
				if f == "front":
					_p(img, 5, 6, 6, 3, w)
					_p(img, 7, 6, 2, 1, k)
					_p(img, 5, 4, 1, 2, k)
					_p(img, 10, 4, 1, 2, k)
				else:
					_p(img, 6, 5, 4, 2, dk)
		"bot":
			var s := Color("#b7bfcc")
			var sd := Color("#6b7486")
			var v := Color("#59e6f0")
			if f == "side":
				_p(img, 4, 2, 9, 7, s)
				_p(img, 4, 8, 9, 1, sd)
				_p(img, 9, 4, 4, 2, v)
				_p(img, 5, 5, 2, 2, sd)
				_p(img, 7, 0, 1, 2, sd)
				_p(img, 7, 0, 1, 1, Color("#ff4d4d"))
			else:
				_p(img, 3, 2, 10, 7, s)
				_p(img, 3, 8, 10, 1, sd)
				_p(img, 7, 0, 2, 2, sd)
				_p(img, 7, 0, 2, 1, Color("#ff4d4d"))
				_p(img, 2, 4, 1, 3, sd)
				_p(img, 13, 4, 1, 3, sd)
				if f == "front":
					_p(img, 4, 4, 8, 2, v)
					_p(img, 5, 7, 6, 1, sd)
				else:
					_p(img, 5, 4, 6, 3, sd)
		"cheese":
			var y := Color("#f5c542")
			var yl := Color("#ffe27a")
			var hole := Color("#c9932a")
			var rind := Color("#e0a830")
			if f == "side":
				# Wedge seen from the side: tall at the back, sloping to the nose.
				_p(img, 3, 1, 4, 8, y)
				_p(img, 7, 2, 3, 7, y)
				_p(img, 10, 4, 3, 5, y)
				_p(img, 13, 6, 1, 3, y)
				_p(img, 3, 1, 4, 1, yl)
				_p(img, 3, 8, 11, 1, rind)
				_p(img, 4, 3, 2, 2, hole)
				_p(img, 7, 6, 1, 1, hole)
				_p(img, 10, 5, 1, 2, k)
				_p(img, 11, 7, 2, 1, k)
			else:
				# Wedge seen head-on: a block whose top slopes up to one corner.
				_p(img, 3, 3, 10, 6, y)
				_p(img, 6, 2, 7, 1, y)
				_p(img, 9, 1, 4, 1, y)
				_p(img, 11, 0, 2, 1, yl)
				_p(img, 3, 8, 10, 1, rind)
				_p(img, 11, 3, 1, 1, hole)
				_p(img, 4, 7, 1, 1, hole)
				if f == "front":
					_p(img, 5, 4, 2, 2, w)
					_p(img, 9, 4, 2, 2, w)
					_p(img, 6, 5, 1, 1, k)
					_p(img, 10, 5, 1, 1, k)
					_p(img, 7, 7, 2, 1, k)
				else:
					_p(img, 5, 4, 2, 2, hole)
					_p(img, 9, 6, 2, 1, hole)
					_p(img, 7, 3, 1, 1, hole)
		"girl":
			var sk := _skin(species)
			var hr := Color("#6b3a1f")
			var hl := Color("#8a5230")
			var band := Color("#ff5fd2")
			if f == "side":
				_p(img, 4, 2, 9, 7, sk)
				_p(img, 4, 1, 8, 3, hr)
				_p(img, 4, 1, 3, 6, hr)
				_p(img, 1, 3, 3, 2, hr)
				_p(img, 0, 4, 2, 3, hl)
				_p(img, 5, 3, 7, 1, band)
				_p(img, 10, 5, 1, 1, k)
				_p(img, 11, 7, 1, 1, Color("#c0605a"))
			else:
				_p(img, 3, 2, 10, 7, sk)
				_p(img, 3, 1, 10, 2, hr)
				_p(img, 3, 3, 1, 4, hr)
				_p(img, 12, 3, 1, 4, hr)
				_p(img, 4, 3, 8, 1, band)
				if f == "front":
					_p(img, 5, 5, 1, 1, k)
					_p(img, 10, 5, 1, 1, k)
					_p(img, 7, 7, 2, 1, Color("#c0605a"))
					_p(img, 4, 6, 1, 1, Color("#f2a0a0"))
					_p(img, 11, 6, 1, 1, Color("#f2a0a0"))
				else:
					_p(img, 3, 2, 10, 6, hr)
					_p(img, 4, 3, 8, 1, band)
					_p(img, 6, 8, 4, 3, hl)
		"batboy":
			var sk := _skin(species)
			var cap := Color("#2f4fb0")
			var cd := Color("#1f357a")
			var hr := Color("#5a3a20")
			if f == "side":
				_p(img, 4, 3, 9, 6, sk)
				_p(img, 4, 1, 9, 3, cap)
				_p(img, 12, 3, 3, 1, cd)
				_p(img, 4, 4, 2, 2, hr)
				_p(img, 10, 5, 1, 1, k)
				_p(img, 11, 7, 1, 1, Color("#a0503a"))
			else:
				_p(img, 3, 3, 10, 6, sk)
				_p(img, 3, 1, 10, 3, cap)
				if f == "front":
					_p(img, 2, 3, 12, 1, cd)
					_p(img, 7, 1, 2, 2, Color("#f7f4ea"))
					_p(img, 5, 5, 1, 1, k)
					_p(img, 10, 5, 1, 1, k)
					_p(img, 6, 7, 4, 1, Color("#a0503a"))
				else:
					_p(img, 3, 3, 10, 2, hr)
		"goofy":
			var sk := _skin(species)
			var hr := Color("#1b1b24")
			if f == "side":
				_p(img, 4, 3, 9, 6, sk)
				_p(img, 4, 1, 8, 3, hr)
				_p(img, 5, 0, 1, 1, hr)
				_p(img, 8, 0, 1, 1, hr)
				_p(img, 3, 2, 1, 2, hr)
				_p(img, 11, 1, 2, 1, hr)
				_p(img, 10, 5, 1, 1, k)
				_p(img, 10, 7, 3, 1, w)
			else:
				_p(img, 3, 3, 10, 6, sk)
				_p(img, 3, 1, 10, 3, hr)
				_p(img, 4, 0, 1, 1, hr)
				_p(img, 7, 0, 2, 1, hr)
				_p(img, 11, 0, 1, 1, hr)
				_p(img, 2, 2, 1, 1, hr)
				_p(img, 13, 2, 1, 1, hr)
				if f == "front":
					_p(img, 5, 5, 1, 1, k)
					_p(img, 10, 5, 1, 1, k)
					_p(img, 5, 7, 6, 1, w)
					_p(img, 5, 8, 6, 1, Color("#c0605a"))
					_p(img, 9, 8, 1, 1, Color("#ff7a9a"))
				else:
					_p(img, 3, 3, 10, 3, hr)
		"brawler":
			var sk := _skin(species)
			var hr := Color("#141420")
			if f == "side":
				_p(img, 4, 3, 9, 6, sk)
				_p(img, 4, 1, 8, 2, hr)
				_p(img, 4, 0, 1, 1, hr)
				_p(img, 7, 0, 1, 1, hr)
				_p(img, 10, 0, 1, 1, hr)
				_p(img, 4, 3, 2, 3, hr)
				_p(img, 9, 4, 3, 1, hr)
				_p(img, 10, 5, 1, 1, k)
				_p(img, 10, 7, 2, 1, Color("#7a3a2a"))
			else:
				_p(img, 3, 3, 10, 6, sk)
				_p(img, 3, 1, 10, 2, hr)
				for sx: int in [3, 6, 9, 12]:
					_p(img, sx, 0, 1, 1, hr)
				if f == "front":
					_p(img, 4, 4, 2, 1, hr)
					_p(img, 6, 5, 1, 1, hr)
					_p(img, 10, 4, 2, 1, hr)
					_p(img, 9, 5, 1, 1, hr)
					_p(img, 5, 5, 1, 1, k)
					_p(img, 10, 5, 1, 1, k)
					_p(img, 6, 7, 4, 1, Color("#7a3a2a"))
					_p(img, 11, 6, 2, 1, Color("#f0d8a8"))
				else:
					_p(img, 3, 3, 10, 3, hr)
		"baby":
			var sk := _skin(species)
			var tuft := Color("#d8a050")
			var pac := Color("#59b0ff")
			if f == "side":
				_p(img, 3, 1, 10, 8, sk)
				_p(img, 7, 0, 2, 1, tuft)
				_p(img, 10, 4, 1, 1, k)
				_p(img, 12, 6, 2, 2, pac)
				_p(img, 13, 6, 1, 1, w)
				_p(img, 9, 6, 1, 1, Color("#f2a0a0"))
			else:
				_p(img, 2, 1, 12, 8, sk)
				_p(img, 7, 0, 2, 1, tuft)
				if f == "front":
					_p(img, 4, 4, 2, 2, w)
					_p(img, 10, 4, 2, 2, w)
					_p(img, 5, 5, 1, 1, k)
					_p(img, 10, 5, 1, 1, k)
					_p(img, 6, 7, 4, 2, pac)
					_p(img, 7, 7, 2, 1, w)
					_p(img, 3, 6, 1, 1, Color("#f2a0a0"))
					_p(img, 12, 6, 1, 1, Color("#f2a0a0"))
		"mole":
			var b := Color("#7a5236")
			var lt := Color("#c79a73")
			var pk := Color("#ef7f9a")
			var hat := Color("#f6c52d")
			var hd := Color("#b98a14")
			if f == "side":
				_p(img, 4, 3, 9, 6, b)
				_p(img, 10, 6, 5, 2, lt)
				_p(img, 14, 6, 1, 1, pk)
				_p(img, 10, 4, 1, 1, k)
				_p(img, 3, 3, 11, 1, hat)
				_p(img, 4, 1, 9, 2, hat)
				_p(img, 5, 1, 7, 1, hd)
			else:
				_p(img, 3, 3, 10, 6, b)
				_p(img, 2, 3, 12, 1, hat)
				_p(img, 3, 1, 10, 2, hat)
				_p(img, 4, 1, 8, 1, hd)
				if f == "front":
					_p(img, 5, 6, 6, 3, lt)
					_p(img, 7, 6, 2, 1, pk)
					_p(img, 5, 4, 1, 1, k)
					_p(img, 10, 4, 1, 1, k)
					_p(img, 7, 1, 2, 2, Color("#fffbe0"))


static func _skin(species: String) -> Color:
	match species:
		"frog": return Color("#5ec25a")
		"fox": return Color("#ec7f2f")
		"bot": return Color("#b7bfcc")
		"cheese": return Color("#f5c542")
		"girl": return Color("#f2c29b")
		"batboy": return Color("#e8b48a")
		"goofy": return Color("#f0c8a0")
		"brawler": return Color("#c98d64")
		"baby": return Color("#ffd9c0")
	return Color("#7a5236")


static func _body(img: Image, species: String, kit: Array, role: int, f: String, pose: String) -> void:
	var k1: Color = kit[0]
	var k2: Color = kit[1]
	var skin := _skin(species)
	var sock := Color("#f2f0e6")
	var boot := Color("#2a2233")
	if species == "baby":
		sock = skin
		boot = skin.darkened(0.12)
	var a := 0   # front-leg offset
	var b := 0   # back-leg offset
	var lift_a := 0
	var lift_b := 0
	match pose:
		"run0":
			a = 2; b = -2; lift_b = 1
		"run1":
			lift_a = 1
		"run2":
			a = -2; b = 2; lift_a = 1
		"run3":
			lift_b = 1
		"kick":
			a = 4; b = -1; lift_a = 2
	var shorts := k2
	var knee := sock if species == "baby" else skin
	if f == "side":
		if species == "fox":
			_p(img, 1, 10, 3, 2, Color("#ec7f2f"))
			_p(img, 0, 9, 2, 2, Color("#f7f4ea"))
		_leg(img, 6 + b, lift_b, knee.darkened(0.15), sock.darkened(0.15))
		_p(img, 6 + b, 18 - lift_b, 3, 2, boot)
		_leg(img, 7 + a, lift_a, knee, sock)
		_p(img, 7 + a, 18 - lift_a, 3, 2, boot)
	else:
		_leg(img, 5, lift_a, knee, sock)
		_p(img, 5, 18 - lift_a, 3, 2, boot)
		_leg(img, 9, lift_b, knee, sock)
		_p(img, 8, 18 - lift_b, 3, 2, boot)
	# torso
	_p(img, 5, 9, 6, 5, k1)
	_p(img, 5, 13, 6, 2, shorts)
	_p(img, 5, 11, 6, 1, k2)
	if species == "baby":
		# Chunky: a round belly, a big nappy and chubby legs.
		if f == "side":
			_p(img, 4, 9, 8, 5, k1)
			_p(img, 11, 10, 1, 3, k1)
			_p(img, 4, 13, 8, 3, Color("#f7f7f2"))
			_p(img, 4, 13, 8, 1, Color("#d8d8e0"))
			_p(img, 5, 16, 5, 2, skin)
		else:
			_p(img, 3, 9, 10, 5, k1)
			_p(img, 4, 10, 8, 1, k2)
			_p(img, 3, 13, 10, 3, Color("#f7f7f2"))
			_p(img, 3, 13, 10, 1, Color("#d8d8e0"))
			_p(img, 4, 16, 3, 2, skin)
			_p(img, 9, 16, 3, 2, skin)
	# arms
	var glove := Color("#f4f4f4") if role == Player.Role.KEEPER else skin
	var arm_y := 8 if pose == "cheer" else 10
	if pose == "cheer" and f != "side":
		pass   # raised arms go on after the head
	elif f == "side":
		_p(img, 7, arm_y, 2, 3, k2)
		_p(img, 7, arm_y + 3, 2, 1, glove)
	else:
		_p(img, 4, arm_y, 1, 3, k1)
		_p(img, 11, arm_y, 1, 3, k1)
		var gs := 2 if role == Player.Role.KEEPER else 1
		_p(img, 4 - (gs - 1), arm_y + 3, gs, gs, glove)
		_p(img, 11, arm_y + 3, gs, gs, glove)
	# captain's star
	if role == Player.Role.CAPTAIN and f != "side":
		var gold := Color("#ffe14d")
		_p(img, 7, 9, 2, 1, gold)
		_p(img, 6, 10, 4, 1, gold)
		_p(img, 7, 11, 2, 1, gold)
	elif role == Player.Role.CAPTAIN:
		_p(img, 6, 9, 1, 3, Color("#ffe14d"))


## Bare knee above the sock; a lifted foot shortens the sock.
static func _leg(img: Image, x: int, lift: int, knee: Color, sock: Color) -> void:
	_p(img, x, 15, 2, 1, knee)
	_p(img, x, 16, 2, maxi(0, 2 - lift), sock)


## Side-on slide tackle facing right. Frame 0 is dropping down (also used for
## getting back up), frame 1 is flat out with the front boot leading.
static func _slide(img: Image, species: String, kit: Array, role: int, frame: int) -> void:
	var k1: Color = kit[0]
	var k2: Color = kit[1]
	var skin := _skin(species)
	var glove := Color("#f4f4f4") if role == Player.Role.KEEPER else skin
	var sock := Color("#f2f0e6")
	var boot := Color("#2a2233")
	var head := Image.create_empty(SPR, SPR, false, Image.FORMAT_RGBA8)
	_head(head, species, "side")
	if frame == 0:
		# Leaning back, front leg kicking out, back knee bending.
		_p(img, 3, 11, 6, 4, k1)
		_p(img, 3, 13, 6, 1, k2)
		_p(img, 8, 13, 3, 3, k2)
		_p(img, 10, 14, 2, 2, sock)
		_p(img, 12, 15, 2, 2, sock)
		_p(img, 14, 15, 2, 3, boot)
		_p(img, 6, 15, 2, 3, sock)
		_p(img, 5, 18, 3, 2, boot)
		_p(img, 2, 13, 2, 3, k1)
		_p(img, 1, 16, 2, 2, glove)
		_p(img, 8, 10, 2, 2, glove)
		img.blend_rect(head, Rect2i(0, 0, SPR, 13), Vector2i(-2, 3))
	else:
		# Flat out: body low and back, front leg straight along the turf.
		_p(img, 1, 14, 7, 4, k1)
		_p(img, 1, 16, 7, 1, k2)
		_p(img, 8, 15, 3, 3, k2)
		_p(img, 11, 16, 4, 2, sock)
		_p(img, 15, 15, 2, 3, boot)
		_p(img, 7, 18, 4, 1, sock)
		_p(img, 5, 18, 2, 2, boot)
		_p(img, 0, 18, 2, 2, glove)
		_p(img, 6, 12, 2, 2, glove)
		img.blend_rect(head, Rect2i(0, 0, SPR, 13), Vector2i(-4, 7))
	if role == Player.Role.CAPTAIN:
		_p(img, 4, 12 if frame == 0 else 15, 1, 2, Color("#ffe14d"))


## Light from the top-left: lift the top and left edge of each shape and shade its
## bottom and right edge, so flat sprites read as rounded.
static func _shade(src: Image) -> Image:
	var out := src.duplicate() as Image
	var w := src.get_width()
	var h := src.get_height()
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a == 0.0:
				continue
			var open_r := x == w - 1 or src.get_pixel(x + 1, y).a == 0.0
			var open_b := y == h - 1 or src.get_pixel(x, y + 1).a == 0.0
			var open_l := x == 0 or src.get_pixel(x - 1, y).a == 0.0
			var open_t := y == 0 or src.get_pixel(x, y - 1).a == 0.0
			var near_r := x >= w - 2 or src.get_pixel(x + 2, y).a == 0.0
			var near_b := y >= h - 2 or src.get_pixel(x, y + 2).a == 0.0
			if open_r or open_b:
				out.set_pixel(x, y, c.darkened(0.3))
			elif open_l or open_t:
				out.set_pixel(x, y, c.lightened(0.2))
			elif near_r or near_b:
				out.set_pixel(x, y, c.darkened(0.12))
	return out


## Arms thrown up beside the head (drawn after the head so they stay visible).
static func _cheer_arms(img: Image, species: String, kit: Array, role: int) -> void:
	var k1: Color = kit[0]
	var glove := Color("#f4f4f4") if role == Player.Role.KEEPER else _skin(species)
	# Fists pumped out wide, clear of the head.
	_p(img, 3, 9, 2, 2, k1)
	_p(img, 11, 9, 2, 2, k1)
	_p(img, 1, 7, 2, 2, k1)
	_p(img, 13, 7, 2, 2, k1)
	_p(img, 0, 5, 2, 2, glove)
	_p(img, 14, 5, 2, 2, glove)


## A one-pixel line in sprite coordinates.
static func _line(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	var n := maxi(absi(x1 - x0), absi(y1 - y0))
	for i in n + 1:
		var t := float(i) / maxf(1.0, n)
		_p(img, int(roundf(lerpf(x0, x1, t))), int(roundf(lerpf(y0, y1, t))), 1, 1, c)


## Character props and special poses: the bat, the racket, the punch and the goofy run.
static func _extras(img: Image, species: String, kit: Array, f: String, pose: String) -> void:
	var sk := _skin(species)
	var k1: Color = kit[0]
	match species:
		"batboy":
			var wood := Color("#c08040")
			var wd := Color("#7a4a20")
			if pose == "swing":
				_p(img, 8, 10, 3, 2, sk)
				_p(img, 11, 10, 3, 1, wd)
				_p(img, 14, 9, 5, 3, wood)
				_p(img, 14, 9, 5, 1, wood.lightened(0.3))
			elif f == "side":
				_line(img, 8, 11, 5, 3, wood)
				_p(img, 4, 1, 2, 3, wood)
			else:
				_line(img, 11, 12, 14, 4, wood)
				_p(img, 13, 2, 2, 3, wood)
		"goofy":
			if pose == "swat":
				var fr := Color("#c8e04a")
				var st := Color(0.95, 0.95, 0.9)
				var sd := Color(0.7, 0.7, 0.65)
				_p(img, 9, 10, 4, 1, Color("#2a2233"))
				_p(img, 14, 5, 3, 1, fr)
				_p(img, 14, 11, 3, 1, fr)
				_p(img, 13, 6, 1, 5, fr)
				_p(img, 17, 6, 1, 5, fr)
				_p(img, 14, 6, 3, 5, st)
				_p(img, 15, 6, 1, 5, sd)
				_p(img, 14, 8, 3, 1, sd)
			elif pose.begins_with("run"):
				# Arms flung all over the place.
				var fr2 := pose.right(1).to_int()
				if f == "side":
					if fr2 % 2 == 0:
						_line(img, 9, 9, 12, 5, k1)
						_p(img, 12, 3, 2, 2, sk)
						_line(img, 6, 10, 3, 13, k1)
						_p(img, 2, 13, 2, 2, sk)
					else:
						_line(img, 9, 10, 13, 10, k1)
						_p(img, 14, 9, 2, 2, sk)
						_line(img, 6, 9, 2, 6, k1)
						_p(img, 1, 4, 2, 2, sk)
				else:
					var up := 4 if fr2 % 2 == 0 else 7
					_line(img, 4, 9, 1, up + 1, k1)
					_p(img, 0, up, 2, 2, sk)
					_line(img, 11, 9, 14, 11 - up / 2, k1)
					_p(img, 14, 10 - up / 2, 2, 2, sk)
		"brawler":
			if pose == "punch":
				_p(img, 8, 9, 4, 2, k1)
				_p(img, 12, 8, 4, 3, sk)
				_p(img, 12, 8, 1, 3, sk.darkened(0.25))
		"baby":
			# Chubby arms in short onesie sleeves.
			if pose != "cheer" and f != "side":
				_p(img, 1, 9, 2, 3, k1)
				_p(img, 13, 9, 2, 3, k1)
				_p(img, 1, 12, 2, 2, sk)
				_p(img, 13, 12, 2, 2, sk)
			elif f == "side" and not pose.begins_with("dive"):
				_p(img, 6, 10, 3, 3, k1)
				_p(img, 7, 13, 2, 2, sk)


static func _outline(src: Image) -> Image:
	var out := src.duplicate() as Image
	var w := src.get_width()
	var h := src.get_height()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.0:
				continue
			var hit := false
			if x > 0 and src.get_pixel(x - 1, y).a > 0.0: hit = true
			elif x < w - 1 and src.get_pixel(x + 1, y).a > 0.0: hit = true
			elif y > 0 and src.get_pixel(x, y - 1).a > 0.0: hit = true
			elif y < h - 1 and src.get_pixel(x, y + 1).a > 0.0: hit = true
			if hit:
				out.set_pixel(x, y, OUTLINE)
	return out


## facing: "front", "back", "right", "left".
## pose: idle, run0-3, kick, slide, down, cheer.
static func player(species: String, kit: Array, kit_key: String, role: int, facing: String, pose: String) -> ImageTexture:
	var key := "%s|%s|%d|%s|%s" % [species, kit_key, role, facing, pose]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create_empty(SPR, SPR, false, Image.FORMAT_RGBA8)
	var f := "side" if facing == "right" or facing == "left" else facing
	var base_pose := pose
	if pose == "swing" or pose == "swat" or pose == "punch":
		f = "side"
		base_pose = "idle" if pose == "swing" else "kick"
	if pose == "dive":
		f = "side"
		base_pose = "kick"
	elif pose == "down":
		f = "side"
		base_pose = "idle"
	if pose.begins_with("slide"):
		_slide(img, species, kit, role, pose.right(1).to_int())
	else:
		_body(img, species, kit, role, f, base_pose)
		_head(img, species, f)
		if base_pose == "cheer" and f != "side":
			_cheer_arms(img, species, kit, role)
		_extras(img, species, kit, f, pose)
	if pose == "dive" or pose == "down":
		img.rotate_90(COUNTERCLOCKWISE if pose == "dive" else CLOCKWISE)
		var shifted := Image.create_empty(SPR, SPR, false, Image.FORMAT_RGBA8)
		shifted.blit_rect(img, Rect2i(0, 0, SPR, SPR - 7), Vector2i(0, 7))
		img = shifted
	img = _outline(_shade(img))
	if facing == "left":
		img.flip_x()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


# ---------------------------------------------------------------- small sprites

static func _from_rows(key: String, rows: Array, pal: Dictionary, outline := true) -> ImageTexture:
	if _cache.has(key):
		return _cache[key]
	var h := rows.size() + 2
	var w: int = (rows[0] as String).length() + 2
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if pal.has(row[x]):
				img.set_pixel(x + 1, y + 1, pal[row[x]])
	if outline:
		img = _outline(img)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func ball(frame: int) -> ImageTexture:
	var f := posmod(frame, 4)
	var pal := {"h": Color("#ffffff"), "w": Color("#eeeef4"), "s": Color("#b9b9cc"), "k": Color("#2a2233")}
	var frames := [
		[".hhww.", "hhkkww", "hwkkws", "kwwwwk", "swwkss", ".sssk."],
		[".hhwk.", "hhwwkk", "kwwwws", "kkwkks", "wwwkks", ".swss."],
		[".kkww.", "hhwkww", "hwwwkk", "wkkwks", "swkkss", ".ssss."],
		[".hhww.", "kkwwww", "kwkkws", "wwkkws", "kwwwsk", ".ksss."],
	]
	return _from_rows("ball%d" % f, frames[f], pal)


static func shadow(wide := 12) -> ImageTexture:
	var key := "shadow%d" % wide
	if _cache.has(key):
		return _cache[key]
	var h := maxi(3, wide / 3)
	var img := Image.create_empty(wide, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in wide:
			var dx := (x + 0.5 - wide / 2.0) / (wide / 2.0)
			var dy := (y + 0.5 - h / 2.0) / (h / 2.0)
			var d := dx * dx + dy * dy
			if d <= 1.0:
				img.set_pixel(x, y, Color(0.04, 0.04, 0.09, 0.5 if d < 0.4 else 0.3))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Flat ring drawn on the turf under the controlled player.
static func ring(col: Color) -> ImageTexture:
	var key := "ring" + col.to_html()
	if _cache.has(key):
		return _cache[key]
	var w := 20
	var h := 8
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var dx := (x + 0.5 - w / 2.0) / (w / 2.0)
			var dy := (y + 0.5 - h / 2.0) / (h / 2.0)
			var d := dx * dx + dy * dy
			if d <= 1.0 and d >= 0.42:
				img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func crate() -> ImageTexture:
	return _from_rows("crate", [
		".llllllll.",
		"llllllllll",
		"boooooooob",
		"oooqqqqooo",
		"ooqqooqqoo",
		"oooooqqooo",
		"ooooqqoooo",
		"oooooooooo",
		"booooqqoob",
		"dddddddddd",
		"dddddddddd",
	], {"l": Color("#ffe08a"), "o": Color("#f2a93b"), "d": Color("#b9701f"),
		"q": Color("#fff8e0"), "b": Color("#8a4f14")})


static func item_icon(kind: int) -> ImageTexture:
	match kind:
		Data.Item.BOMB:
			return _from_rows("i_bomb", [
				"....fo..",
				"...kf...",
				"..kkkk..",
				".kkkkkk.",
				".kwkkkk.",
				".kkkkkk.",
				".kkkkkk.",
				"..kkkk..",
			], {"k": Color("#3a3550"), "w": Color("#9a95b8"), "f": Color("#c9c9d6"), "o": Color("#ff8a2a")})
		Data.Item.SNOW:
			return _from_rows("i_snow", [
				"..wwww..",
				".wwwwww.",
				"wwwwwwbw",
				"wwwwwwww",
				"wbwwwwww",
				"wwwwbwwb",
				".wbbbbb.",
				"..bbbb..",
			], {"w": Color("#ecfbff"), "b": Color("#9fdcf5")})
		Data.Item.SODA:
			return _from_rows("i_soda", [
				"..ssss..",
				"..rrrr..",
				".rrrrrr.",
				".rwwwrr.",
				".rrwwrr.",
				".rrwwwr.",
				".rrrrrr.",
				"..ssss..",
			], {"s": Color("#c9c9d6"), "r": Color("#e8413c"), "w": Color("#fff4c2")})
		Data.Item.SPRING:
			return _from_rows("i_spring", [
				".gggggg.",
				"..s..s..",
				"...ss...",
				"..s..s..",
				"...ss...",
				"..s..s..",
				".gggggg.",
				".dddddd.",
			], {"g": Color("#ffd23f"), "s": Color("#c9c9d6"), "d": Color("#b98a14")})
	return crate()


static func spring_pad(sprung: bool) -> ImageTexture:
	if sprung:
		return _from_rows("spring_up", [
			".gggggggg.",
			"...s..s...",
			"....ss....",
			"...s..s...",
			"....ss....",
			"...s..s...",
			".dddddddd.",
		], {"g": Color("#ffd23f"), "s": Color("#c9c9d6"), "d": Color("#7a5a14")})
	return _from_rows("spring_dn", [
		".gggggggg.",
		"gggggggggg",
		"....ss....",
		"dddddddddd",
	], {"g": Color("#ffd23f"), "s": Color("#c9c9d6"), "d": Color("#7a5a14")})


const BUMP_LIFT := 6   # how far a bumper's cap stands above the turf


static func bumper(radius: int, col: Color) -> ImageTexture:
	var key := "bump%d%s" % [radius, col.to_html()]
	if _cache.has(key):
		return _cache[key]
	var size := radius * 2
	var img := Image.create_empty(size, size + BUMP_LIFT, false, Image.FORMAT_RGBA8)
	var dark := col.darkened(0.55)
	for y in size + BUMP_LIFT:
		for x in size:
			var px := x + 0.5 - radius
			var cap := Vector2(px, y + 0.5 - radius).length() / radius
			if cap <= 1.0:
				var c := col
				if cap > 0.9:
					c = OUTLINE
				elif cap > 0.72:
					c = col.lightened(0.15) if y < radius else col.darkened(0.2)
				elif cap > 0.6:
					c = dark
				else:
					# Domed centre, lit from the top-left.
					var lit := Vector2(px + radius * 0.22, y + 0.5 - radius * 0.76).length() / radius
					c = col.lightened(clampf(0.75 - lit * 1.1, 0.0, 0.7))
				img.set_pixel(x, y, c)
				continue
			# Side wall: anything within the cap once shifted up by the lift.
			var below := Vector2(px, y + 0.5 - radius - BUMP_LIFT).length() / radius
			var span := sqrt(maxf(0.0, 1.0 - (px / radius) * (px / radius))) * radius
			if below <= 1.0 or (y >= radius and y + 0.5 <= radius + BUMP_LIFT + span):
				var w := dark.lightened(clampf(0.25 - (px / radius + 0.4) * 0.3, 0.0, 0.3))
				if y + 1.5 > radius + BUMP_LIFT + span:
					w = OUTLINE
				img.set_pixel(x, y, w)
	# Studs round the rim and a glint on the dome.
	for i in 8:
		var at := Vector2.from_angle(TAU * i / 8.0) * radius * 0.81 + Vector2(radius, radius)
		img.fill_rect(Rect2i(int(at.x) - 1, int(at.y) - 1, 2, 2), Color("#fff8e0"))
	img.fill_rect(Rect2i(int(radius * 0.68), int(radius * 0.62), 3, 2), Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Goal netting seen from above, darker toward the back. flip: back on the right.
static func net(flip := false) -> ImageTexture:
	var key := "net%d" % int(flip)
	if _cache.has(key):
		return _cache[key]
	var w := int(Data.NET)
	var h := int(Data.MOUTH * 2.0)
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var depth := float(x) / float(w - 1)   # 0 at the back, 1 at the mouth
			var c := Color(0.03, 0.03, 0.07, lerpf(0.92, 0.6, depth))
			if (x + y) % 5 == 0 or (x - y + 600) % 5 == 0:
				c = Color(0.92, 0.92, 0.98, lerpf(0.35, 0.8, depth))
			img.set_pixel(x, y, c)
	if flip:
		img.flip_x()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


# ---------------------------------------------------------------- arena

## Arena flavour painted into the turf, then a soft floodlit pool over the middle.
static func _pitch_details(img: Image, a: Dictionary, mx: int, top: int, W: int, H: int, idx: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404 + idx
	var line: Color = a["line"]
	match a["name"]:
		"MOSSY YARD":
			# Clover clumps and the odd daisy.
			for n in 90:
				var x := mx + rng.randi_range(4, W - 6)
				var y := top + rng.randi_range(4, H - 6)
				var g := (a["grass"][0] as Color).darkened(0.18)
				img.fill_rect(Rect2i(x, y, 2, 1), g)
				img.fill_rect(Rect2i(x + 1, y - 1, 1, 3), g)
				if rng.randf() < 0.35:
					img.set_pixel(x + 3, y - 2, Color("#f7f4ea"))
					img.set_pixel(x + 3, y - 1, Color("#ffd23f") if rng.randf() < 0.5 else Color("#f7f4ea"))
		"NEON DOCK":
			# A faint glowing court grid under the paint. It goes on its own layer and
			# is blended in: fill_rect on the turf itself would punch see-through holes.
			var glow := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
			var grid := Color(line, 0.09)
			for gx in range(19, W, 38):
				glow.fill_rect(Rect2i(gx, 0, 1, H), grid)
			for gy in range(20, H, 40):
				glow.fill_rect(Rect2i(0, gy, W, 1), grid)
			for n in 40:
				var x := 19 + 38 * rng.randi_range(0, W / 38 - 1)
				var y := 20 + 40 * rng.randi_range(0, H / 40 - 1)
				glow.fill_rect(Rect2i(x - 1, y - 1, 3, 3), Color(line, 0.16))
				glow.set_pixel(x, y, Color(line, 0.5))
			img.blend_rect(glow, Rect2i(0, 0, W, H), Vector2i(mx, top))
		"FURNACE FLATS":
			# Baked cracks with embers glowing in a few of them.
			var crack := (a["grass"][0] as Color).darkened(0.35)
			for n in 34:
				var x := float(mx + rng.randi_range(10, W - 10))
				var y := float(top + rng.randi_range(10, H - 10))
				var ang := rng.randf() * TAU
				for step in rng.randi_range(6, 14):
					ang += rng.randf_range(-0.8, 0.8)
					x = clampf(x + cos(ang) * 2.0, mx + 2, mx + W - 3)
					y = clampf(y + sin(ang) * 2.0, top + 2, top + H - 3)
					img.set_pixel(int(x), int(y), crack)
					img.set_pixel(int(x) + 1, int(y), crack.lightened(0.1))
				if rng.randf() < 0.4:
					img.set_pixel(int(x), int(y), Color("#ff7a2f"))
					img.set_pixel(int(x), int(y) - 1, Color("#ffd23f"))
	# Floodlights: built small and stretched so the pool of light is smooth.
	var lw := W / 8
	var lh := H / 8
	var light := Image.create_empty(lw, lh, false, Image.FORMAT_RGBA8)
	for y in lh:
		for x in lw:
			var d := Vector2((x + 0.5) / lw * 2.0 - 1.0, (y + 0.5) / lh * 2.0 - 1.0).length()
			light.set_pixel(x, y, Color(1, 1, 0.92, 0.09 * clampf(1.0 - d, 0.0, 1.0)))
	light.resize(W, H, Image.INTERPOLATE_BILINEAR)
	img.blend_rect(light, Rect2i(0, 0, W, H), Vector2i(mx, top))


## Darkened screen corners, cached per screen size.
static func vignette(w: int, h: int) -> ImageTexture:
	var key := "vig%dx%d" % [w, h]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create_empty(32, 18, false, Image.FORMAT_RGBA8)
	for y in 18:
		for x in 32:
			var d := Vector2((x + 0.5) / 16.0 - 1.0, (y + 0.5) / 9.0 - 1.0).length()
			img.set_pixel(x, y, Color(0.03, 0.02, 0.08, 0.32 * clampf((d - 0.7) / 0.7, 0.0, 1.0)))
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func pitch(idx: int) -> ImageTexture:
	var key := "pitch%d" % idx
	if _cache.has(key):
		return _cache[key]
	var a: Dictionary = Data.ARENAS[idx]
	var mx := Data.MX
	var top := Data.TOP
	var W := int(Data.W)
	var H := int(Data.H)
	var iw := W + mx * 2
	var ih := H + top + Data.BOT
	var img := Image.create_empty(iw, ih, false, Image.FORMAT_RGBA8)
	var wall: Color = a["wall"]
	var wall2: Color = a["wall2"]
	img.fill(wall2)
	# Mown stripes running goal to goal, with a soft one-pixel edge where they meet.
	var grass: Array = a["grass"]
	var sw := 38
	for sx in range(0, W, sw):
		var c: Color = grass[(sx / sw) % 2]
		img.fill_rect(Rect2i(mx + sx, top, mini(sw, W - sx), H), c)
		if sx > 0:
			img.fill_rect(Rect2i(mx + sx, top, 1, H), (grass[0] as Color).lerp(grass[1], 0.5))
	# Grain: tiles of blades and flecks blended over the turf.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + idx
	var speck: Color = a["speck"]
	var tiles: Array[Image] = []
	for t in 3:
		var tile := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
		for n in 300:
			var tx := rng.randi_range(0, 63)
			var ty := rng.randi_range(0, 62)
			var r := rng.randf()
			if r < 0.5:
				tile.set_pixel(tx, ty, Color(speck, 0.85))
				tile.set_pixel(tx, ty + 1, Color(speck, 0.45))
			elif r < 0.82:
				tile.set_pixel(tx, ty, Color(1, 1, 1, 0.08))
				tile.set_pixel(tx, ty + 1, Color(1, 1, 1, 0.05))
			else:
				tile.set_pixel(tx, ty, Color(0, 0, 0, 0.1))
		tiles.append(tile)
	for ty in range(0, H, 64):
		for tx in range(0, W, 64):
			img.blend_rect(tiles[rng.randi() % 3], Rect2i(0, 0, mini(64, W - tx), mini(64, H - ty)), Vector2i(mx + tx, top + ty))
	_pitch_details(img, a, mx, top, W, H, idx)
	# Markings, painted on their own layer and blended in slightly see-through.
	var ln := Color(a["line"], 0.88)
	var lines := Image.create_empty(iw, ih, false, Image.FORMAT_RGBA8)
	var ox := mx
	var oy := top
	var mid := H / 2
	lines.fill_rect(Rect2i(ox + W / 2 - 1, oy, 2, H), ln)
	_arc(lines, ox + W / 2.0, oy + mid, 56.0, 0.0, TAU, ln)
	lines.fill_rect(Rect2i(ox + W / 2 - 2, oy + mid - 2, 4, 4), ln)
	for side in 2:
		var s := 1 if side == 0 else -1
		var gl := ox if side == 0 else ox + W
		var bx := ox if side == 0 else ox + W - 104
		var cx := ox + 104 if side == 0 else ox + W - 106
		lines.fill_rect(Rect2i(bx, oy + mid - 104, 104, 2), ln)
		lines.fill_rect(Rect2i(bx, oy + mid + 102, 104, 2), ln)
		lines.fill_rect(Rect2i(cx, oy + mid - 104, 2, 208), ln)
		var sx := ox if side == 0 else ox + W - 40
		var scx := ox + 40 if side == 0 else ox + W - 42
		lines.fill_rect(Rect2i(sx, oy + mid - 68, 40, 2), ln)
		lines.fill_rect(Rect2i(sx, oy + mid + 66, 40, 2), ln)
		lines.fill_rect(Rect2i(scx, oy + mid - 68, 2, 136), ln)
		# Penalty spot, and the arc where the box ends.
		var px := gl + s * 72
		lines.fill_rect(Rect2i(px - 1, oy + mid - 1, 3, 3), ln)
		var reach := acos(32.0 / 44.0)
		var a0 := -reach if side == 0 else PI - reach
		_arc(lines, px, oy + mid, 44.0, a0, a0 + 2.0 * reach, ln)
		# Corner arcs.
		_arc(lines, gl, oy, 10.0, 0.0 if side == 0 else PI / 2.0, PI / 2.0 if side == 0 else PI, ln)
		_arc(lines, gl, oy + H, 10.0, -PI / 2.0 if side == 0 else PI, 0.0 if side == 0 else PI * 1.5, ln)
	lines.fill_rect(Rect2i(ox, oy, W, 2), ln)
	lines.fill_rect(Rect2i(ox, oy + H - 2, W, 2), ln)
	lines.fill_rect(Rect2i(ox, oy, 2, H), ln)
	lines.fill_rect(Rect2i(ox + W - 2, oy, 2, H), ln)
	img.blend_rect(lines, Rect2i(0, 0, iw, ih), Vector2i.ZERO)
	# The walls throw a little shade onto the turf.
	var shade := Image.create_empty(W, 12, false, Image.FORMAT_RGBA8)
	for y in 12:
		shade.fill_rect(Rect2i(0, y, W, 1), Color(0, 0, 0, 0.3 * (1.0 - y / 12.0)))
	img.blend_rect(shade, Rect2i(0, 0, W, 12), Vector2i(mx, top))
	var side_sh := Image.create_empty(6, H, false, Image.FORMAT_RGBA8)
	for x in 6:
		side_sh.fill_rect(Rect2i(x, 0, 1, H), Color(0, 0, 0, 0.2 * (1.0 - x / 6.0)))
	img.blend_rect(side_sh, Rect2i(0, 0, 6, H), Vector2i(mx, top))
	side_sh.flip_x()
	img.blend_rect(side_sh, Rect2i(0, 0, 6, H), Vector2i(mx + W - 6, top))
	# Back wall with sign panels.
	var stand_h := 46
	img.fill_rect(Rect2i(0, 0, iw, stand_h), a["stand"])
	img.fill_rect(Rect2i(0, stand_h, iw, top - stand_h), wall)
	img.fill_rect(Rect2i(0, stand_h, iw, 1), wall.lightened(0.3))
	img.fill_rect(Rect2i(0, top - 4, iw, 1), wall.darkened(0.25))
	img.fill_rect(Rect2i(0, top - 3, iw, 3), wall2)
	var sign: Color = a["sign"]
	_boards(img, stand_h + 3, iw, ["CLOBBERBALL", "NO WHISTLES", "BONK!", "PLAY DIRTY", "HIT THE WALL", "SPARK UP"], wall, wall2, sign, 8)
	# Side walls, with a gap for the goal mouths.
	img.fill_rect(Rect2i(mx - 8, top, 8, H), wall)
	img.fill_rect(Rect2i(mx + W, top, 8, H), wall)
	img.fill_rect(Rect2i(mx - 8, top, 1, H), wall.lightened(0.2))
	img.fill_rect(Rect2i(mx + W + 7, top, 1, H), wall.darkened(0.3))
	img.fill_rect(Rect2i(mx - int(Data.NET) - 2, top + mid - int(Data.MOUTH), int(Data.NET) + 2, int(Data.MOUTH) * 2), wall2)
	img.fill_rect(Rect2i(mx + W, top + mid - int(Data.MOUTH), int(Data.NET) + 2, int(Data.MOUTH) * 2), wall2)
	# Front boards, then a darker step below.
	var fy := top + H
	img.fill_rect(Rect2i(0, fy, iw, Data.BOT), wall2.darkened(0.25))
	img.fill_rect(Rect2i(0, fy, iw, 18), wall)
	img.fill_rect(Rect2i(0, fy, iw, 1), wall.lightened(0.35))
	img.fill_rect(Rect2i(0, fy + 17, iw, 1), wall.darkened(0.35))
	_boards(img, fy + 3, iw, ["SPARK UP", "CLOBBER CUP", "NO MERCY", "ALL GOALS", "BONK!"], wall, wall2, sign, 40)
	img.fill_rect(Rect2i(0, fy + 18, iw, 1), wall2.lightened(0.1))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## A row of framed sign panels painted along a wall.
static func _boards(img: Image, y: int, iw: int, names: Array, wall: Color, wall2: Color, sign: Color, start: int) -> void:
	var x := start
	var n := 0
	while x < iw - 90:
		var label: String = names[n % names.size()]
		var pw := label.length() * 6 + 8
		img.fill_rect(Rect2i(x - 1, y - 1, pw + 2, 14), wall.darkened(0.4))
		img.fill_rect(Rect2i(x, y, pw, 12), wall2)
		img.fill_rect(Rect2i(x, y, pw, 1), wall2.lightened(0.18))
		_img_text(img, x + 4, y + 2, label, sign)
		x += pw + 22
		n += 1


## Dots a 2px line along a circular arc (angles in radians, y down).
static func _arc(img: Image, cx: float, cy: float, r: float, a0: float, a1: float, col: Color) -> void:
	var steps := int(r * absf(a1 - a0) * 2.0) + 2
	for i in steps + 1:
		var ang := lerpf(a0, a1, float(i) / steps)
		img.fill_rect(Rect2i(int(roundf(cx + cos(ang) * r)) - 1, int(roundf(cy + sin(ang) * r)) - 1, 2, 2), col)


## Two alternating frames of a pixel crowd.
static func crowd(idx: int, frame: int) -> ImageTexture:
	var key := "crowd%d_%d" % [idx, frame % 2]
	if _cache.has(key):
		return _cache[key]
	var iw := int(Data.W) + Data.MX * 2
	var img := Image.create_empty(iw, 46, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + idx
	var shirts := [Color("#e8413c"), Color("#ffd23f"), Color("#4fb3e8"), Color("#7ccf5a"),
		Color("#d9378f"), Color("#f7f4ea"), Color("#ff8a2a"), Color("#8a6be0")]
	var heads := [Color("#ffd6a8"), Color("#c98d5c"), Color("#7a5236"), Color("#5ec25a"), Color("#b7bfcc")]
	var row := 0
	var y := 6
	while y < 44:
		var x := (row % 2) * 3
		while x < iw - 5:
			var bounce := rng.randi_range(0, 1)
			var seat_gap := rng.randf() < 0.1
			if not seat_gap:
				var yy := y - (bounce if frame % 2 == 0 else 1 - bounce)
				var shirt: Color = shirts[rng.randi() % shirts.size()]
				var head: Color = heads[rng.randi() % heads.size()]
				img.fill_rect(Rect2i(x, yy + 3, 4, 3), shirt.darkened(0.15 * (3 - row) * 0.5))
				img.fill_rect(Rect2i(x + 1, yy, 2, 3), head)
			x += 6
		y += 8
		row += 1
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
