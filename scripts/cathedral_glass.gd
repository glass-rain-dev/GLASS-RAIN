extends RefCounted
# The Cathedral's glass. A glazier's cartoon in thousandths of the opening's
# width, fired into a texture once. The masons read the very same measurements
# (layout) for the bars, the hoods of the lights and the wheels between them.
# The painted lines are lead. Everything broader is carved in cathedral_art.gd.

const LEAD := "#0d0b1d"
# Deep glass, its light side, the mantle, its light side, the lining.
const POTS := [
	["#681033", "#d51e37", "#1453ad", "#54ccff", "#ff6c32"],
	["#101e67", "#195dcd", "#b91435", "#ff6754", "#3ac9e9"],
	["#28115b", "#7841be", "#087685", "#8affd4", "#ef4762"],
	["#0b3851", "#0d938f", "#922445", "#ff9962", "#70c7ff"],
]
static var _kiln := {}

# At the east end five figures under three wheels, three in the chapels
# and a pair in each bay. The two heads nest below a smaller wheel.
static func layout(count: int, height: float) -> Dictionary:
	var rise := 530.0 if count > 2 else 625.0
	var tip := 541.0 if count == 5 else (557.0 if count == 3 else 685.0)
	var wheels := [[0, 313, 203], [-296, 398, 92], [296, 398, 92]] if count == 5 else (
		[[0, 320, 207], [-315, 414, 77], [315, 414, 77]] if count == 3 else [[0, 401, 204]])
	var lights := []
	var w := 944.0 / count
	for i in count:
		var x := (i - 0.5 * (count - 1)) * w
		var y := tip + (36.0 if count == 5 and absf(x) > 300.0 else 0.0)
		lights.append([x, y, w - 13.0, height - 21.0 - y])
	return {"rise": rise, "lights": lights, "wheels": wheels}

# Both sides of the outer arch are quadratic curves with vertical feet.
static func _head(x: float, y: float, r: float, rise: float, base: float) -> String:
	return 'M%.2f %.2f V%.2f Q%.2f %.2f %.2f %.2f Q%.2f %.2f %.2f %.2f V%.2f Z' % [
		x - r, base, y + rise, x - r, y + rise * 0.38, x, y, x + r, y + rise * 0.38, x + r, y + rise, base]

static func _path(d: String, colour: String, stroke := LEAD, weight := 2.5) -> String:
	return '<path d="%s" fill="%s" stroke="%s" stroke-width="%.2f"/>' % [d, colour, stroke, weight]

static func _circle(r: float, colour: String, stroke := LEAD, weight := 2.5) -> String:
	return '<circle r="%.2f" fill="%s" stroke="%s" stroke-width="%.2f"/>' % [r, colour, stroke, weight]

# A wheel of nested drops. Its sun motif repeats in the paving and the
# runner. The white points should survive even from the door.
static func _wheel(x: float, y: float, r: float, pot: int, n: int) -> String:
	var a: Array = POTS[pot]
	var b: Array = POTS[(pot + 1) % 4]
	var g := '<g transform="translate(%f %f) scale(%f)">' % [x, y, r / 200.0]
	g += _circle(199, "#ffca64") + _circle(193, "#243077") + _circle(174, "#d54431") + _circle(166, LEAD)
	for k in n:
		var p: Array = a if k % 2 == 0 else b
		g += '<g transform="rotate(%f) scale(%f 1)">' % [360.0 * k / n, 12.0 / n]
		g += _path("M0 -36 Q-14 -78 -30 -106 Q-50 -149 0 -169 Q50 -149 30 -106 Q14 -78 0 -36Z", p[1], LEAD, 5.0)
		g += _path("M0 -51 Q-9 -86 -21 -109 Q-37 -143 0 -159 Q37 -143 21 -109 Q9 -86 0 -51Z", p[0], "#ffd674", 2.2)
		g += _path("M0 -60 Q-4 -91 -15 -110 L0 -100 L15 -110 Q4 -91 0 -60Z", p[3], LEAD, 1.8)
		g += _path("M0 -152 L6 -135 Q28 -143 14 -123 L19 -112 L0 -118 L-19 -112 L-14 -123 Q-28 -143 -6 -135Z", "#ffe09a")
		g += _path("M0 -138 L10 -129 L0 -119 L-10 -129Z", p[2], LEAD, 1.4)
		g += _path("M-29 -88 L-21 -67 L-9 -84 L-19 -105Z", p[4])
		g += _path("M-43 -184 Q-19 -199 0 -182 Q19 -199 43 -184 Q13 -165 0 -180 Q-13 -165 -43 -184Z", p[3])
		g += _path("M0 -193 L9 -183 L0 -173 L-9 -183Z", "#fff3bc")
		g += '</g>'
	g += _circle(53, "#fcb245") + _circle(47, "#921326") + _circle(40, "#142b70")
	for k in 8:
		g += '<g transform="rotate(%d)">' % (45 * k) + _path("M-7 -11 L0 -44 L7 -11 L0 -4Z", "#fff5be", "#e78520", 1.1) + '</g>'
	return g + _circle(12, "#ffdf75") + '</g>'

static func _light(pos: Array, pot: int, index: int) -> String:
	var p: Array = POTS[pot]
	var g := '<g transform="translate(%f %f) scale(%f %f)">' % [pos[0], pos[1], pos[2] / 200.0, pos[3] / 680.0]
	g += _path(_head(0, 0, 100, 133, 680), p[0], LEAD, 6.0)
	g += _path(_head(0, 10, 94, 125, 673), p[1], "#ffd285", 3.0)
	g += _path(_head(0, 25, 79, 116, 658), p[0], LEAD, 4.0)
	# A quarry of coloured lozenges behind the figure, with a vine
	# inside each border and small pearls between the leaves.
	for s in [-1, 1]:
		g += '<g transform="scale(%d 1)">' % s
		for j in 13:
			var y := 139 + j * 40
			g += '<g transform="translate(0 %d)">' % y
			g += _path("M0 20 L19 0 L38 20 L57 0 L76 20 L57 40 L38 20 L19 40Z", p[1], LEAD, 1.8)
			g += _path("M87 0 Q70 9 88 18 Q102 28 87 40 Q97 25 84 30 Q75 25 87 18 Q98 8 87 0Z", "#ffda76", LEAD, 1.4)
			g += '<circle cx="87" cy="18" r="4.1" fill="#fff5cc" stroke="#201532" stroke-width="1.8"/></g>'
		g += _path("M0 58 Q67 90 74 178 L46 133 L27 164 L25 110 L0 136Z", p[4])
		g += _path("M0 78 L28 127 L34 91 L46 137 L52 110 L69 151 L49 90Z", "#ffdd83")
		g += '</g>'
	g += _wheel(0, 73, 35, (pot + 1) % 4, 8)
	# Feathered wings and the narrow aureole behind the head.
	g += '<g transform="translate(0 232)">' + _circle(69, "#ff9632") + _circle(61, "#fff2b6") + _circle(54, "#efa12a") + '</g>'
	for s in [-1, 1]:
		g += '<g transform="scale(%d 1)">' % s
		for k in 7:
			g += '<g transform="translate(0 %d)">' % (k * 23)
			g += _path("M11 313 Q48 310 75 192 Q86 245 58 292 L17 340Z", "#ffdd7e" if k % 2 == 0 else "#fc8736")
			g += _path("M21 315 Q65 272 73 226 Q59 300 21 326Z", "#fff4ce", LEAD, 1.3)
			g += '</g>'
		g += '</g>'
	# Hood, a sliver of the face and the inner robe. Some turn to the
	# centre, others look down at what they hold.
	g += '<g transform="scale(%d 1)">' % (-1 if pos[0] > 0.0 else 1)
	g += '<g transform="rotate(%d 0 262)">' % (12 if index % 3 == 1 else -4)
	g += _path("M-33 284 Q-58 187 0 188 Q44 191 34 270 L54 292 L0 375Z", p[2])
	g += _path("M-22 221 L-10 208 L15 216 L25 233 L17 233 L15 249 L4 256 L6 282 L-16 270Z", "#ffca8c")
	g += _path("M-11 218 L-5 238 L4 253 L3 263 L-15 254Z", "#d36548", "#923333", 1)
	g += _path("M-1 223 L9 225 L14 222 M5 239 L15 240 M0 253 L8 252", "none", LEAD, 2)
	g += _path("M-27 288 Q-54 193 1 196 L25 211 L2 206 Q-24 217 -17 245 L-5 274Z", p[3])
	if index % 3 == 0:
		g += _path("M-27 205 L-41 185 L-20 192 L-12 173 L-2 191 L16 179 L17 202 L-5 197Z", "#ffe584")
	elif index % 3 == 2:
		g += _path("M-26 227 Q-19 219 -17 199 Q-5 212 27 209 L5 202 L-14 189 L-30 204Z", "#ce7433")
	g += '</g>'
	g += _path("M-20 266 L22 268 L44 341 L61 557 L-64 557 L-38 373Z", "#f6bd59")
	g += _path("M-6 271 L6 278 L12 482 L38 549 L-16 545 L-30 554 L-10 370Z", "#fff3c6")
	for s in [-1, 1]:
		g += '<g transform="scale(%d 1)">' % s
		g += _path("M12 266 Q75 270 63 349 L51 420 L74 544 L40 566 L18 552 L31 470 L12 408 L27 314Z", p[2])
		g += _path("M33 275 Q58 301 45 381 L39 462 L61 529 L37 487 L27 540 L44 547 L66 535 L44 425 L59 334Z", p[3])
		g += _path("M-1 348 L11 317 L24 332 L50 300 L61 343 L37 384 L6 358Z", p[3])
		g += _path("M8 344 L17 332 L51 356 L44 370Z", "#ffc04c")
		g += '</g>'
	if index % 3 == 0:
		g += _path("M-8 280 H8 V302 H27 V316 H8 V379 H-8 V316 H-27 V302 H-8Z", "#fff3bf")
	elif index % 3 == 1:
		g += _path("M-25 301 L0 310 L25 301 V350 L0 360 L-25 350Z", "#ffebaa")
		g += _path("M0 310 V359 M5 322 L20 317 M-5 322 L-20 317 M6 334 L20 329 M-6 334 L-20 329", "none")
	else:
		g += _wheel(0, 318, 29, pot, 8)
	g += '</g>'
	g += _path("M-76 549 L-38 570 H38 L76 549 V656 H-76Z", p[0])
	g += _path("M-72 614 L-52 590 L0 617 L52 590 L72 614 L47 637 L0 617 L-47 637Z", "#ffc85b")
	g += _wheel(0, 613, 43, (pot + 2) % 4, 8)
	return g + '</g>'

static func pane(count: int, aspect: float, pot: int, pixels: int) -> ImageTexture:
	var key := Vector4i(count, roundi(aspect * 1000.0), pot, pixels)
	if _kiln.has(key):
		return _kiln[key]
	var h := 1000.0 * aspect
	var g := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="-500 0 1000 %.3f">' % [pixels, roundi(pixels * aspect), h]
	if count == 0:
		g += _wheel(0, 500, 498, pot, 16)
	else:
		var plan := layout(count, h)
		g += _path(_head(0, 0, 500, plan.rise, h), "#110f22")
		g += _path(_head(0, 14, 487, plan.rise - 12, h - 9), "#0b0d24", "#b7813f", 4)
		var i := 0
		for bar: Array in plan.lights:
			var tone: int = [1, 0, 1, 0, 1][i] if count == 5 else ((pot + 2) % 4 if i == 1 else pot)
			g += _light(bar, tone, i + 1)
			i += 1
		for w: Array in plan.wheels:
			g += _wheel(w[0], w[1], w[2], 1 if pot == 0 else 0, 12 if w[2] > 100 else 8)
	g += '</svg>'
	var img := Image.new()
	var err := img.load_svg_from_string(g)
	if err != OK:
		push_error("Cathedral glass %s: %s" % [key, error_string(err)])
		img = Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color("534675"))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_kiln[key] = tex
	return tex

# Cosmatesque paving and damask. One repeated tile each, in the same
# 1000-unit drawing space as the glass.
static func _sun(radius: float, colours: Array) -> String:
	var g := '<g transform="scale(%f)">' % (radius / 100.0)
	g += _circle(98, colours[0], colours[1], 2) + _circle(91, colours[0], colours[1], 1)
	for i in 8:
		g += '<g transform="rotate(%d)">' % (45 * i)
		g += _path("M0 -89 L16 -36 L29 -29 L10 -24 L0 0 L-10 -24 L-29 -29 L-16 -36Z", colours[1], colours[0], 1)
		g += _path("M0 -89 L16 -36 L0 -6Z", colours[2], "none")
		g += '</g>'
	g += _circle(17, colours[2], colours[0], 2)
	return g + '</g>'

static func _tile(name: String, pixels: int, art: String) -> ImageTexture:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="-500 -500 1000 1000">' % [pixels, pixels]
	var img := Image.new()
	if img.load_svg_from_string(svg + art + '</svg>') != OK:
		push_error("Cathedral " + name + " tile failed")
		return null
	img.generate_mipmaps()
	_kiln[name] = ImageTexture.create_from_image(img)
	return _kiln[name]

static func pavement() -> ImageTexture:
	if _kiln.has("pavement"):
		return _kiln.pavement
	var g := _path("M-500 -500 H500 V500 H-500Z", "#3a3338", "none")
	var slabs := ["#81766c", "#887d73", "#736e68", "#796e67", "#84796f"]
	for y in 4:
		for x in 4:
			g += '<g transform="translate(%d %d)">' % [x * 250 - 375, y * 250 - 375]
			g += _path("M-122 -83 L-83 -122 H83 L122 -83 V83 L83 122 H-83 L-122 83Z", slabs[(x * 11 + y * 3) % 5], "#534846", 2.5)
			g += '</g>'
	for y in 5:
		for x in 5:
			g += '<g transform="translate(%d %d)">' % [x * 250 - 500, y * 250 - 500]
			g += _path("M-41 0 L0 -41 L41 0 L0 41Z", "#342f38", "#8e7559", 3)
			if x % 2 == 0 and y % 2 == 0:
				g += _sun(37, ["#43353c", "#aa865c", "#817058"])
			g += '</g>'
	return _tile("pavement", 768, g)

static func damask() -> ImageTexture:
	if _kiln.has("damask"):
		return _kiln.damask
	var g := _path("M-500 -500 H500 V500 H-500Z", "#771129", "none")
	for y in range(-4, 5):
		for x in range(-2, 3):
			g += '<g transform="translate(%d %d)">' % [125 * x, y * 125]
			g += _path("M0 -53 Q9 -29 33 -32 Q25 -9 53 0 Q25 9 33 32 Q9 29 0 53 Q-9 29 -33 32 Q-25 9 -53 0 Q-25 -9 -33 -32 Q-9 -29 0 -53Z", "#821930", "#641327", 4)
			g += _path("M0 -30 L8 -7 L30 0 L8 7 L0 30 L-8 7 L-30 0 L-8 -7Z", "#a73134", "none")
			g += '</g>'
	for s in [1, -1]:
		g += '<g transform="scale(%d 1)">' % s
		g += _path("M342 -500 H468 V500 H342Z", "#390f24", "none")
		for x in [325, 339, 359, 451, 469, 482]:
			g += _path("M%d -500 V500" % x, "none", "#d8a34f", 7 if x in [339, 469] else 3)
		for k in 8:
			g += '<g transform="translate(405 %f)">' % (k * 125 - 437.5)
			g += _path("M0 -63 Q-69 -26 0 0 Q69 26 0 63 Q-69 26 0 0 Q69 -26 0 -63", "#822035", "#e0a853", 4)
			g += _path("M-2 -29 L-14 -11 L0 0 L14 -11 L2 -29 L0 -14Z M0 7 L11 29 L0 50 L-11 29Z", "#e7ad56", "none")
			g += '</g>'
		g += '</g>'
	g += _path("M0 -334 Q50 -207 184 -185 Q203 -50 303 0 Q203 50 184 185 Q50 207 0 334 Q-50 207 -184 185 Q-203 50 -303 0 Q-203 -50 -184 -185 Q-50 -207 0 -334Z", "#651128", "#b85832", 6)
	g += _sun(194, ["#571028", "#bd7039", "#87312a"])
	return _tile("damask", 768, g)
