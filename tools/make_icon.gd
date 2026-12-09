extends SceneTree
# GLASS RAIN's icon: the Bad Man's face (badman.gd: two square eyes, a little
# too wide-set, over the stepped pixel grin of GRIN), white on a black tile
# with a faint glow round it as it has in the dark. Drawn pixel-true at every
# size Windows asks of an icon and packed (PNG entries) into res://glass_rain.ico,
# which the project's windows_native_icon, the Windows export and the GLASS RAIN
# shortcut all use; a 256 px copy goes to extras/ to look at.
# Run: $G --headless --path . --script res://tools/make_icon.gd
const SIZES := [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]
# his face on a grid of his own face-pixels, top row first: the eyes, three
# rows of nothing, then the grin (a pixel ticked up at each corner, seven
# across, five, three)
const FACE := [
	".##...##.",
	".##...##.",
	".........",
	".........",
	".........",
	"#.......#",
	".#######.",
	"..#####..",
	"...###...",
]
const OUT := "res://glass_rain.ico"
# How much of the tile the face spans, at every size: the 256 px icon's (189 of
# 256). It was whole face-pixels of floor(size * 0.75 / 9) at each size, so the
# small ones came out zoomed out (at 32 px the face spanned 56% of the tile, at
# 20 px 45%), and the running game's taskbar icon looked unlike the exe's
# (2026-12-08, asked for: "the jumbo [256 px icon] is what i want for both").
const FILL := 189.0 / 256.0

func _init() -> void:
	var imgs: Array[Image] = []
	for s: int in SIZES:
		var img := face(s)
		imgs.append(img)
		if s == 256:
			var preview := ProjectSettings.globalize_path("res://extras/glass_rain_icon_256.png")
			img.save_png(preview)
	_write_ico(imgs)
	print("ICON wrote %s (%d sizes)" % [ProjectSettings.globalize_path(OUT), SIZES.size()])
	quit()

# The face at `size` px, spanning FILL of it, centred on a black rounded tile
# with a hairline rim, glowing faintly from 32 px up. Where whole face-pixels
# of one size come within 3% of FILL they are used (crisp and even: 24, 48, 96,
# 256); elsewhere each face-pixel's edges are snapped to the nearest pixel,
# mirrored about the middle, so it stays crisp and symmetrical and only some
# face-pixels are a pixel wider than others.
static func face(size: int) -> Image:
	var cell_f := float(size) * FILL / 9.0
	var cell := maxi(1, roundi(cell_f))
	var lift := 1 if size >= 24 else 0
	var xs: Array[int] = []
	var ys: Array[int] = []
	if absf(float(cell * 9) / float(size) - FILL) <= 0.03:
		var x0 := (size - cell * 9) / 2
		for k in 10:
			xs.append(x0 + k * cell)
			ys.append(x0 + k * cell + lift)
	else:
		for k in 10:
			var o := (float(k) - 4.5) * cell_f
			var e := int(signf(o) * floorf(absf(o) + 0.5))
			xs.append(size / 2 + e)
			ys.append(size / 2 + e + lift)
	var lit: Array[Rect2i] = []
	for r in FACE.size():
		var row: String = FACE[r]
		for c in row.length():
			if row[c] == "#":
				lit.append(Rect2i(xs[c], ys[r], xs[c + 1] - xs[c], ys[r + 1] - ys[r]))
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rad := float(size) * 0.2
	var glow_r := cell_f * 0.9
	for y in size:
		for x in size:
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			# the tile: a rounded square, its edge antialiased
			var q := Vector2(absf(p.x - size * 0.5) - (size * 0.5 - rad), absf(p.y - size * 0.5) - (size * 0.5 - rad))
			var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - rad
			var a := clampf(0.5 - d, 0.0, 1.0)
			if a <= 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var v := 0.0
			var on := false
			var near := 1e9
			for rc in lit:
				if rc.has_point(Vector2i(x, y)):
					on = true
					break
				var dx := maxf(maxf(float(rc.position.x) - p.x, p.x - float(rc.end.x)), 0.0)
				var dy := maxf(maxf(float(rc.position.y) - p.y, p.y - float(rc.end.y)), 0.0)
				near = minf(near, sqrt(dx * dx + dy * dy))
			if on:
				v = 1.0
			elif size >= 32:
				v = 0.32 * exp(-near / glow_r)
			var rim := clampf(1.0 - absf(d + 0.75) / 0.75, 0.0, 1.0) * 0.16 if size >= 24 else 0.0
			v = maxf(v, rim)
			img.set_pixel(x, y, Color(v, v, v * 1.02, a))
	return img

# An .ico: the directory, then each image, PNG at 256 px and a classic 32-bit
# bitmap with its AND mask below that (older loaders, .NET's and GDI's among
# them, read only bitmaps at the small sizes).
static func _write_ico(imgs: Array[Image]) -> void:
	var blobs: Array[PackedByteArray] = []
	for img in imgs:
		blobs.append(img.save_png_to_buffer() if img.get_width() >= 256 else _dib(img))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_16(0)
	f.store_16(1)
	f.store_16(imgs.size())
	var at := 6 + 16 * imgs.size()
	for i in imgs.size():
		var s := imgs[i].get_width()
		f.store_8(0 if s >= 256 else s)
		f.store_8(0 if s >= 256 else s)
		f.store_8(0)
		f.store_8(0)
		f.store_16(1)
		f.store_16(32)
		f.store_32(blobs[i].size())
		f.store_32(at)
		at += blobs[i].size()
	for b in blobs:
		f.store_buffer(b)
	f.close()

# A BITMAPINFOHEADER, the BGRA rows bottom up, and the 1-bit mask (set where
# the tile is clear), each mask row padded to 32 bits.
static func _dib(img: Image) -> PackedByteArray:
	var w := img.get_width()
	var h := img.get_height()
	var stride := ((w + 31) / 32) * 4
	var b := PackedByteArray()
	b.resize(40 + w * h * 4 + stride * h)
	b.encode_u32(0, 40)
	b.encode_s32(4, w)
	b.encode_s32(8, h * 2)
	b.encode_u16(12, 1)
	b.encode_u16(14, 32)
	b.encode_u32(16, 0)
	b.encode_u32(20, w * h * 4 + stride * h)
	var at := 40
	for y in range(h - 1, -1, -1):
		for x in w:
			var c := img.get_pixel(x, y)
			b[at] = c.b8
			b[at + 1] = c.g8
			b[at + 2] = c.r8
			b[at + 3] = c.a8
			at += 4
	for y in range(h - 1, -1, -1):
		for x in w:
			if img.get_pixel(x, y).a8 == 0:
				b[at + x / 8] |= 0x80 >> (x % 8)
		at += stride
	return b
