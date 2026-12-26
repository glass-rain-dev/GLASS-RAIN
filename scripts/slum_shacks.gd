extends RefCounted
# ---------------------------------------------------------------------------
# How a shack goes up: walls of whatever there was, roofs of iron held down
# with tyres and bricks, decks of planks, stairs of planks, rails of pipe.
# Nothing here knows where anything is: slum.gd says where, this says how, and
# lays the pieces with the kit (slum_kit.gd). Two shacks side by side never
# match: each has a `Look`, its own materials and its own colours.
# ---------------------------------------------------------------------------
const Kit = preload("res://scripts/slum_kit.gd")
const Surfaces = preload("res://scripts/surfaces.gd")

# The paints, faded: what the iron was before it was a wall.
const PAINTS := {
	"west": [Color("7fa3a0"), Color("5f8f9c"), Color("8fb0a4"), Color("6f9a7e"), Color("a9b9ae"), Color("4f7f8c"), Color("c2b48c")],
	"heap": [Color("a8683c"), Color("b98d4e"), Color("8c4f3a"), Color("9c9484"), Color("74685a"), Color("c0a468"), Color("6e7f7a"), Color("a14f3c")],
	"east": [Color("b05a48"), Color("c9a07a"), Color("d0c3a2"), Color("8f5560"), Color("7a8a86"), Color("bf8a3c")],
	"yard": [Color("b7702f"), Color("3f6f86"), Color("7d8a4e"), Color("8f3f34"), Color("9aa0a0")],
	"roofs": [Color("b8b09a"), Color("9fb4b0"), Color("c69a62"), Color("a8785c"), Color("8aa0a8")],
}
const WOODS := [Color("8a7f70"), Color("7a6a58"), Color("958a78"), Color("6f6456")]
const DOORS := [Color("4f7d86"), Color("8f4f3c"), Color("6f8a5c"), Color("b98f3f"), Color("c9c0a8"), Color("5a5f7a")]
const CLOTHS := [Color("2f6fae"), Color("3a7fb8"), Color("2f7a5a"), Color("c9762f"), Color("b8b4a6"), Color("8a3f3a"), Color("4a5a4a")]
const WASH := [Color("d8d4c8"), Color("b04a48"), Color("4f6f9c"), Color("d9b24f"), Color("6f9a8a"), Color("c98a9a"), Color("3f4a5c"), Color("e4e0d4")]

enum {UPRIGHT, FLAT, PLANKS, PANELS, PATCHED}

class Look:
	var style := UPRIGHT
	var paint := Color.WHITE
	var second := Color.WHITE
	var wood := Color.WHITE
	var worn := 0.5
	var zinc := false

var kit: Kit
var rng := RandomNumberGenerator.new()
var gale := false            # the typhoon's: half of it is hanging off

func _init(k: Kit, sd: int) -> void:
	kit = k
	rng.seed = sd

func f(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func pick(list: Array) -> Variant:
	return list[rng.randi() % list.size()]

func look(district: String) -> Look:
	var l := Look.new()
	var paints: Array = PAINTS[district]
	l.paint = pick(paints)
	l.second = pick(paints)
	l.wood = pick(WOODS)
	l.worn = f(0.35, 0.95)
	l.zinc = rng.randf() < 0.24
	var r := rng.randf()
	l.style = UPRIGHT if r < 0.4 else (FLAT if r < 0.52 else (PLANKS if r < 0.7 else (PANELS if r < 0.8 else PATCHED)))
	return l

# One sheet of iron the look would have.
# Sheets are lapped, and a sheet is 18 mm deep over its waves: each stands LAP clear
# of the ones it overlaps, or they cut through one another. Four steps are enough
# for that both ways, by whether its column and its row are odd or even.
const LAP := 0.0195

func _lap(col: int, row: int) -> float:
	return LAP * float((col % 2) * 2 + row % 2)

func _iron(l: Look, foot: Vector3, along: Vector3, out: Vector3, w: float, odd := 0.12) -> void:
	var zinc := l.zinc != (rng.randf() < odd)
	var col := l.paint if rng.randf() > odd else l.second
	kit.sheet(foot, along, out, w, col.lightened(f(0.0, 0.1)), Kit.ZINC if zinc else Kit.TIN, clampf(l.worn + f(-0.22, 0.22), 0.05, 1.0))

# ------------------------------------------------------------------ walls ----

# A stretch of wall from a to b along its foot, `ha` high at a and `hb` at b,
# its face toward `out`. All of it on the near side of the line from a to b.
func wall(a: Vector3, b: Vector3, ha: float, hb: float, out: Vector3, l: Look, posts := true) -> void:
	var t := b - a
	var len := t.length()
	var tall := maxf(ha, hb)
	if len < 0.08 or tall < 0.08:
		return
	t /= len
	var style := l.style
	if tall < 0.9 and style != PLANKS:
		style = FLAT
	# (its boards never in just the plane of another wall's where the two run on)
	var set := out * 0.011 * fposmod(a.x * 3.7 + a.z * 5.3 + a.y * 1.9, 1.0)
	match style:
		UPRIGHT:
			var rows := 1 if tall < 2.7 else 2
			for r in rows:
				var x := -0.03
				var n := 0
				while x < len - 0.04:
					var w := minf(f(0.74, 1.04), len - x + 0.05)
					if len - x - w < 0.3:
						w = len - x + 0.03
					var top := lerpf(ha, hb, clampf((x + w * 0.5) / len, 0.0, 1.0))
					var y0 := 0.0 if r == 0 else top * 0.5 - f(0.06, 0.16)
					var y1 := top + f(-0.03, 0.07) if r == rows - 1 else top * 0.5 + f(0.0, 0.12)
					if y1 - y0 > 0.1:
						var lean := f(-0.018, 0.018)
						_iron(l, a + t * (x + w * 0.5) + Vector3.UP * (y0 - 0.02) + out * (0.024 + _lap(n, 1 - r)),
							(Vector3.UP + t * lean) * (y1 - y0), out, w * 1.06)
					x += w
					n += 1
		FLAT:
			# laid along, one over the next like clapboard
			var y := 0.0
			var row := 0
			while y < tall - 0.06:
				var h := minf(f(0.7, 0.95), tall - y + 0.04)
				if tall - y - h < 0.25:
					h = tall - y + 0.03
				var x := 0.0
				var n := 0
				while x < len - 0.05:
					var run := minf(f(1.7, 2.7), len - x)
					if len - x - run < 0.6:
						run = len - x
					var mid_top := lerpf(ha, hb, (x + run * 0.5) / len)
					var hh := minf(h, mid_top - y)
					if hh > 0.12:
						_iron(l, a + t * (x - 0.03) + Vector3.UP * (y + hh * 0.5) + out * (0.024 + _lap(n, row)), t * (run + 0.06) + Vector3.UP * f(-0.025, 0.025), out, hh * 1.05)
					x += run
					n += 1
				y += h
				row += 1
		PLANKS:
			var y := 0.0
			while y < tall - 0.03:
				var h := f(0.13, 0.23)
				var x := 0.0
				while x < len - 0.03:
					var run := minf(f(1.4, 3.2), len - x)
					if len - x - run < 0.5:
						run = len - x
					var mid_top := lerpf(ha, hb, (x + run * 0.5) / len)
					var hh := minf(h, mid_top - y + 0.04)
					if hh > 0.04 and rng.randf() > (0.02 if y > 0.3 else 0.0):
						var own := rng.randf() < 0.3
						var p := a + t * (x + run * 0.5) + Vector3.UP * (y + hh * 0.5) + set + out * f(0.022, 0.036)
						kit.box(Vector3(run + f(-0.02, 0.05), hh - f(0.004, 0.018), 0.024), Transform3D(Basis(t, Vector3.UP, t.cross(Vector3.UP)).rotated(out, f(-0.008, 0.008)), p),
							l.paint if own else l.wood, Kit.BOARD, clampf(l.worn + f(-0.2, 0.2), 0.0, 1.0), f(0.35, 0.8) if own else 0.0)
					x += run
				y += h
		PANELS:
			var x := 0.0
			while x < len - 0.05:
				var w := minf(f(0.9, 1.3), len - x)
				if len - x - w < 0.35:
					w = len - x
				var top := lerpf(ha, hb, (x + w * 0.5) / len)
				var y := 0.0
				while y < top - 0.08:
					var h := minf(f(1.4, 2.3), top - y)
					if top - y - h < 0.4:
						h = top - y
					var own := rng.randf() < 0.4
					kit.box(Vector3(w - 0.012, h - 0.012, 0.016), Transform3D(Basis(t, Vector3.UP, t.cross(Vector3.UP)).rotated(out, f(-0.01, 0.01)), a + t * (x + w * 0.5) + Vector3.UP * (y + h * 0.5) + set + out * f(0.018, 0.03)),
						l.paint if own else l.wood.lightened(0.15), Kit.PLY, clampf(l.worn + f(-0.2, 0.2), 0.0, 1.0), f(0.4, 0.9) if own else 0.0)
					y += h
				x += w
			for y: float in [0.12, tall * 0.5, tall - 0.12]:
				if y < minf(ha, hb):
					kit.beam(a + Vector3.UP * y + out * 0.05, b + Vector3.UP * (y + f(-0.03, 0.03)) + out * 0.05, 0.03, 0.07, l.wood, Kit.BOARD, l.worn)
		PATCHED:
			# iron, boards and ply, a piece at a time
			var x := 0.0
			var col := 0
			while x < len - 0.04:
				var w := minf(f(0.6, 1.15), len - x)
				if len - x - w < 0.35:
					w = len - x
				var top := lerpf(ha, hb, clampf((x + w * 0.5) / len, 0.0, 1.0))
				var y := 0.0
				var n := 0
				while y < top - 0.06:
					var h := minf(f(0.7, 1.7), top - y)
					if top - y - h < 0.35:
						h = top - y
					var p := a + t * (x + w * 0.5) + Vector3.UP * y + set + out * (0.024 + _lap(col, n))
					var k := rng.randf()
					if k < 0.62:
						if k < 0.2:
							_iron(l, p - t * (w * 0.5 + 0.03) + Vector3.UP * h * 0.5, t * (w + 0.06), out, h * 1.08, 0.5)
						else:
							_iron(l, p - Vector3.UP * 0.03, Vector3.UP * (h + 0.07) + t * f(-0.03, 0.03), out, w * 1.08, 0.5)
					elif k < 0.82:
						kit.box(Vector3(w + 0.04, h + 0.04, 0.016), Transform3D(Basis(t, Vector3.UP, t.cross(Vector3.UP)).rotated(out, f(-0.03, 0.03)), p + Vector3.UP * h * 0.5), pick(PAINTS["roofs"]) if k < 0.72 else l.wood, Kit.PLY, l.worn, f(0.3, 0.9) if k < 0.72 else 0.0)
					else:
						var yy := 0.0
						while yy < h - 0.03:
							var bh := minf(f(0.13, 0.2), h - yy)
							kit.box(Vector3(w + f(0.0, 0.07), bh - 0.01, 0.022), Transform3D(Basis(t, Vector3.UP, t.cross(Vector3.UP)).rotated(out, f(-0.012, 0.012)), p + Vector3.UP * (yy + bh * 0.5)), l.wood, Kit.BOARD, l.worn)
							yy += bh
					y += h
					n += 1
				col += 1
				x += w
	if posts and tall > 1.2:
		# a pole up each end, never quite plumb
		for e in 2:
			var h := (ha if e == 0 else hb)
			var foot := (a if e == 0 else b) + out * 0.07
			kit.beam(foot, foot + Vector3(f(-0.03, 0.03), h + f(0.02, 0.22), f(-0.03, 0.03)), 0.075, 0.075, l.wood, Kit.BOARD, l.worn, 0.0, out)

# A shut window or a door in the face of a shack nobody can get into, its foot
# at `at` on the wall: what is behind it is dark, or lit.
func blind(at: Vector3, t: Vector3, out: Vector3, l: Look, w: float, h: float, door: bool, lit: float) -> void:
	var up := Vector3.UP
	var face := Basis(t, up, t.cross(up))
	if face.z.dot(out) < 0.0:
		face = Basis(-t, up, (-t).cross(up))
	var o := at + out * 0.075
	var col: Color = pick(DOORS)
	if door:
		kit.box(Vector3(w, h, 0.03), Transform3D(face, o + up * h * 0.5), col, Kit.PLY if rng.randf() < 0.6 else Kit.PLATE, l.worn, 0.8)
		for k in 2:
			kit.box(Vector3(w * 0.96, 0.09, 0.02), Transform3D(face, o + up * h * (0.2 + 0.6 * float(k)) + out * 0.02), l.wood, Kit.BOARD, l.worn)
		kit.box(Vector3(0.05, 0.1, 0.04), Transform3D(face, o + t * w * 0.38 + up * h * 0.48 + out * 0.03), Color("4a4a48"), Kit.PLATE, 0.6)
	else:
		if lit > 0.0:
			kit.box(Vector3(w, h, 0.012), Transform3D(face, o + up * h * 0.5), Color(1.0, 0.66, 0.34), Kit.GLOW, 0.6, lit)
		else:
			kit.box(Vector3(w, h, 0.012), Transform3D(face, o + up * h * 0.5), Color("14161a"), Kit.PLASTIC, 0.2)
		# bars, a shutter swung back, or a rag for a curtain
		var r := rng.randf()
		if r < 0.45:
			for k in 5:
				var x := w * (float(k) / 4.0 - 0.5) * 0.92
				kit.rod(o + t * x + up * 0.0 + out * 0.03, o + t * x + up * h + out * 0.03, 0.011, Color("3a332c"), Kit.PLATE, 0.9)
		elif r < 0.8:
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			kit.box(Vector3(w * 0.52, h, 0.02), Transform3D(face.rotated(up, side * f(0.1, 0.5)), o + t * side * w * 0.76 + up * h * 0.5 + out * 0.08), col, Kit.PLY, l.worn, 0.7)
		else:
			kit.hang(o - t * w * 0.48 + up * h + out * 0.02, o + t * w * 0.48 + up * h + out * 0.02, h * f(0.6, 1.0), pick(WASH), 0.7, 0.3)
	# its frame
	for e: float in [-0.5, 0.5]:
		kit.box(Vector3(0.06, h + 0.1, 0.05), Transform3D(face, o + t * w * e + up * h * 0.5 + out * 0.01), l.wood, Kit.BOARD, l.worn)
	kit.box(Vector3(w + 0.16, 0.07, 0.06), Transform3D(face, o + up * (h + 0.02) + out * 0.012), l.wood, Kit.BOARD, l.worn)
	if not door:
		kit.box(Vector3(w + 0.16, 0.05, 0.1), Transform3D(face, o - up * 0.01 + out * 0.03), l.wood, Kit.BOARD, l.worn)

# A wall one sheet thick between two places, from a to b, `h` high, with a way
# through or a window in it. `kind`: "door", "window" or "wall". Both sides of
# it are looked at, so its frame shows on the side away from `out`.
func screen(a: Vector3, b: Vector3, h: float, out: Vector3, l: Look, kind: String) -> void:
	var t := b - a
	var len := t.length()
	t /= len
	var up := Vector3.UP
	var turn := Basis(t, up, t.cross(up))
	var s0 := 0.0
	var s1 := 0.0
	var y0 := 0.0
	var y1 := 0.0
	if kind == "door":
		var w := minf(len - 0.36, f(1.95, 2.3))
		s0 = clampf(len * 0.5 - w * 0.5 + f(-0.25, 0.25), 0.16, len - 0.16 - w)
		s1 = s0 + w
		y1 = minf(h - 0.12, f(3.05, 3.25))
	elif kind == "window":
		var w := minf(len - 0.7, f(0.9, 1.5))
		s0 = clampf(len * f(0.3, 0.7) - w * 0.5, 0.3, len - 0.3 - w)
		s1 = s0 + w
		y0 = f(1.0, 1.2)
		y1 = y0 + f(0.95, 1.2)
	var parts := []          # [from, to, up from, up to]
	if kind == "wall":
		parts.append([0.0, len, 0.0, h])
	else:
		parts.append([0.0, s0, 0.0, h])
		parts.append([s1, len, 0.0, h])
		parts.append([s0, s1, y1, h])
		if y0 > 0.0:
			parts.append([s0, s1, 0.0, y0])
	for p: Array in parts:
		var w: float = p[1] - p[0]
		var hh: float = p[3] - p[2]
		if w < 0.03 or hh < 0.03:
			continue
		wall(a + t * p[0] + up * p[2] - out * 0.03, a + t * p[1] + up * p[2] - out * 0.03, hh, hh, out, l, false)
		kit.slab(Vector3(w, hh, 0.11), Transform3D(turn, a + t * (p[0] + p[1]) * 0.5 + up * (p[2] + hh * 0.5)), "wood" if l.style in [PLANKS, PANELS] else "steel")
	# its bones, on the inside
	var back := -out * 0.045
	var posts := [0.04, len - 0.04]
	if kind != "wall":
		posts.append_array([s0, s1])
	elif len > 2.0:
		posts.append(len * f(0.4, 0.6))
	for x: float in posts:
		kit.beam(a + t * x + back, a + t * x + back + up * h, 0.07, 0.07, l.wood, Kit.BOARD, l.worn * 0.6, 0.0, out)
	for y: float in [h * 0.5, h - 0.08]:
		if kind == "door" and y < y1:
			continue
		if kind == "window" and y > y0 and y < y1:
			y = y1 + 0.03
		kit.beam(a + up * y + back, b + up * y + back, 0.05, 0.06, l.wood, Kit.BOARD, l.worn * 0.6)
	if kind == "door":
		kit.beam(a + t * (s0 - 0.05) + up * (y1 + 0.04), a + t * (s1 + 0.05) + up * (y1 + 0.04), 0.14, 0.09, l.wood, Kit.BOARD, l.worn)
		var r := rng.randf()
		if r < 0.42 and not gale:
			# a curtain, tied back or not: nothing to stop anyone
			var c: Color = pick(WASH) if rng.randf() < 0.5 else pick(CLOTHS)
			var from := s0 if rng.randf() < 0.5 else s1 - (s1 - s0) * 0.45
			kit.hang(a + t * from + up * (y1 - 0.03), a + t * (from + (s1 - s0) * 0.45) + up * (y1 - 0.03), y1 * f(0.62, 0.9), c, 0.6, 0.6)
		elif r < 0.7:
			# its door, wide open against the wall
			var side := rng.randf() < 0.5
			var hinge := a + t * (s0 if side else s1) + out * 0.06
			var ang := (1.0 if side else -1.0) * f(2.0, 2.7) * (-1.0 if t.cross(up).dot(out) < 0.0 else 1.0)
			var w := (s1 - s0) * 0.5
			var arm := (t if side else -t).rotated(up, -ang)
			kit.box(Vector3(w, 2.3, 0.03), Transform3D(Basis(arm, up, arm.cross(up)), hinge + arm * w * 0.5 + up * 1.17), pick(DOORS), Kit.PLY if rng.randf() < 0.5 else Kit.PLATE, l.worn, 0.8)
	elif kind == "window":
		for x: float in [s0, s1]:
			kit.beam(a + t * x + up * y0 + out * 0.03, a + t * x + up * y1 + out * 0.03, 0.05, 0.12, l.wood, Kit.BOARD, l.worn, 0.0, out)
		kit.beam(a + t * (s0 - 0.08) + up * y0 + out * 0.05, a + t * (s1 + 0.08) + up * y0 + out * 0.05, 0.18, 0.04, l.wood, Kit.BOARD, l.worn)
		kit.beam(a + t * (s0 - 0.08) + up * y1 + out * 0.03, a + t * (s1 + 0.08) + up * y1 + out * 0.03, 0.1, 0.05, l.wood, Kit.BOARD, l.worn)
		if rng.randf() < 0.4:
			# a flap of iron propped open over it
			var o := a + t * (s0 + s1) * 0.5 + up * (y1 + 0.02) + out * 0.08
			_iron(l, o, (out * 0.8 - up * 0.25).normalized() * 0.85, (up + out * 0.3).normalized(), s1 - s0 + 0.2)

# ------------------------------------------------------------------ roofs ----

# Iron laid over four corners (as seen from above, clockwise from the north
# west), running down whichever way they fall, its ends hanging over.
func roof(c: PackedVector3Array, l: Look, over := 0.22, weights := true) -> void:
	var u := (c[1] - c[0] + c[2] - c[3]) * 0.5
	var v := (c[3] - c[0] + c[2] - c[1]) * 0.5
	var turned := absf(u.y) / maxf(u.length(), 0.1) > absf(v.y) / maxf(v.length(), 0.1)
	# p, q: the two ends of the eaves at the high side, r, s: at the low side
	var p := c[0]; var q := c[1]; var r := c[3]; var s := c[2]
	if turned:
		p = c[3]; q = c[0]; r = c[2]; s = c[1]
	if (p.y + q.y) < (r.y + s.y):
		var tp := p; var tq := q
		p = s; q = r; r = tq; s = tp
	var wide := (p.distance_to(q) + r.distance_to(s)) * 0.5
	var n := maxi(1, roundi(wide / 0.84))
	var zinc_was := l.zinc
	l.zinc = l.zinc or rng.randf() < 0.35
	for k in n:
		if gale and rng.randf() < 0.13:
			continue
		var x := (float(k) + 0.5) / float(n)
		var a := p.lerp(q, x)
		var b := r.lerp(s, x)
		var d := b - a
		var len := d.length()
		var dir := d / len
		var side := (q - p).normalized()
		var up := side.cross(dir).normalized()
		if up.y < 0.0:
			up = -up
		var w := wide / float(n) * 1.12
		var from := -over * f(0.4, 1.2)
		var to := len + over * f(0.6, 1.6)
		var lift := up * (0.05 + 0.02 * float(k % 2))
		if len > 3.2:
			# two lengths, the upper lapped over the lower
			var cut := len * f(0.42, 0.58)
			_iron(l, a + dir * (cut - 0.12) + lift, dir * (to - cut + 0.12) + side * f(-0.03, 0.03), up, w)
			_iron(l, a + dir * from + lift + up * 0.04, dir * (cut + 0.1 - from) + side * f(-0.03, 0.03), up, w)
		else:
			_iron(l, a + dir * from + lift, dir * (to - from) + side * f(-0.04, 0.04), up, w)
	l.zinc = zinc_was
	# the poles it lies on, their ends out from under it
	for e in 3:
		var y := 0.06 + 0.44 * float(e)
		var a := p.lerp(r, y)
		var b := q.lerp(s, y)
		var t := (b - a).normalized()
		kit.beam(a - t * f(0.08, 0.3), b + t * f(0.08, 0.3), 0.07, 0.07, l.wood, Kit.BOARD, l.worn)
	if weights:
		for k in rng.randi_range(0, 3):
			var at := p.lerp(q, f(0.12, 0.88)).lerp(r.lerp(s, f(0.12, 0.88)), f(0.15, 0.85))
			var pitch := (r + s - p - q).normalized()
			var up := (q - p).normalized().cross(pitch).normalized()
			if up.y < 0.0:
				up = -up
			var lay := Basis(up.cross(pitch).normalized(), up, pitch)
			if rng.randf() < 0.45:
				var d := f(0.56, 0.7)
				kit.put(Kit.TYRE, Transform3D(lay * Basis.from_scale(Vector3(d, 0.19, d)), at + up * 0.08), Color.BLACK, Kit.RUBBER, f(0.3, 1.0))
			else:
				for b in rng.randi_range(1, 3):
					kit.box(Vector3(0.2, 0.1, 0.4), Transform3D(lay.rotated(up, f(-0.7, 0.7)), at + up * 0.12 + lay.x * 0.3 * float(b)), Color("8f8a80"), Kit.BLOCK, 0.6)

# ------------------------------------------------------------------ decks ----

# Planks over a cell of a way up on the heap (its corners at its floor's
# height), and what they are laid on. `open_under`: someone can see it from below.
# `nth` (0 to 3): the cells of a way do not meet square, so each deck lies a
# hair over or under the ones beside it, or where they lap they flicker.
func deck(c: PackedVector3Array, open_under: bool, nth := 0) -> void:
	var set := Vector3.UP * 0.006 * float(nth)
	var u := (c[1] - c[0] + c[2] - c[3]) * 0.5
	var v := (c[3] - c[0] + c[2] - c[1]) * 0.5
	var turned := rng.randf() < 0.5
	var p := c[0]; var q := c[1]; var r := c[3]; var s := c[2]     # planks run p to q, laid from p-q to r-s
	if turned:
		p = c[3]; q = c[0]; r = c[2]; s = c[1]
	var along := ((q - p) + (s - r)).normalized()
	var deep := (p.distance_to(r) + q.distance_to(s)) * 0.5
	var style := rng.randf()
	var wood: Color = pick(WOODS)
	var worn := f(0.4, 1.0)
	if style < 0.72:
		var y := 0.0
		while y < deep - 0.02:
			var w := minf(f(0.16, 0.29), deep - y + 0.01)
			var k := (y + w * 0.5) / deep
			var a := p.lerp(r, k)
			var b := q.lerp(s, k)
			var d := (b - a).normalized()
			var up := Vector3.UP
			var painted := rng.randf() < 0.12
			kit.box(Vector3(w - 0.014, 0.04, a.distance_to(b) + f(0.0, 0.1)), Transform3D(Basis(up.cross(d), up, d).rotated(up, f(-0.006, 0.006)), (a + b) * 0.5 + set + up * f(-0.03, -0.012)),
				pick(DOORS) if painted else wood, Kit.BOARD, clampf(worn + f(-0.2, 0.2), 0.0, 1.0), f(0.3, 0.7) if painted else 0.0)
			y += w
	else:
		# whatever was flat: ply, an old door, a sheet of steel
		for k in 2:
			for m in 2:
				var a := p.lerp(q, 0.25 + 0.5 * float(k)).lerp(r.lerp(s, 0.25 + 0.5 * float(k)), 0.25 + 0.5 * float(m))
				var kind := Kit.PLY if rng.randf() < 0.6 else Kit.PLATE
				kit.box(Vector3(p.distance_to(q) * 0.53, 0.03, deep * 0.53), Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)).rotated(Vector3.UP, f(-0.03, 0.03)), a + set + Vector3.UP * (-0.03 + 0.007 * float(k * 2 + m))),
					wood if kind == Kit.PLY else Color("6a6660"), kind, worn)
	if open_under:
		for k in 3:
			var x := 0.1 + 0.4 * float(k)
			var a := p.lerp(q, x) - Vector3.UP * 0.12
			var b := r.lerp(s, x) - Vector3.UP * 0.12
			kit.beam(a, b, 0.09, 0.14, wood.darkened(0.2), Kit.BOARD, 0.3)

# A flight: treads from a-b (its foot, left to right going up) to c-d (its
# head). `solid`: earth or a shack under it, and nothing to see there.
func flight(a: Vector3, b: Vector3, c: Vector3, d: Vector3, solid: bool, earth: bool) -> void:
	var rise := (c.y - a.y)
	var n := roundi(rise / 0.22)
	var wood: Color = pick(WOODS)
	var worn := f(0.4, 0.9)
	var fwd := ((c + d) * 0.5 - (a + b) * 0.5)
	fwd.y = 0.0
	var go := fwd.length() / float(n)
	for k in n:
		var x := (float(k) + 0.5) / float(n)
		var l := a.lerp(c, x)
		var r := b.lerp(d, x)
		var y := a.y + rise * (float(k) + 0.6) / float(n)
		l.y = y
		r.y = y
		var t := (r - l).normalized()
		var w := l.distance_to(r)
		var turn := Basis(t, Vector3.UP, t.cross(Vector3.UP))
		if earth:
			# cut in the bank: a slab of old concrete, a sleeper, a kerb on its edge
			var kind := Kit.CONCRETE if rng.randf() < 0.6 else Kit.BOARD
			kit.box(Vector3(w * f(0.94, 1.0), 0.2, go * f(1.1, 1.3)), Transform3D(turn.rotated(Vector3.UP, f(-0.02, 0.02)), (l + r) * 0.5 - Vector3.UP * 0.1), Color("8f8a7e") if kind == Kit.CONCRETE else wood.darkened(0.15), kind, 0.8)
		else:
			kit.box(Vector3(w * 0.985, 0.045, go * 1.18), Transform3D(turn.rotated(turn.x, f(-0.01, 0.01)), (l + r) * 0.5 - Vector3.UP * 0.022), wood, Kit.BOARD if rng.randf() < 0.85 else Kit.PLATE, worn)
			if solid and k % 2 == 0:
				kit.box(Vector3(w * 0.97, 0.26, 0.02), Transform3D(turn, (l + r) * 0.5 - fwd.normalized() * go * 0.5 - Vector3.UP * 0.15), wood.darkened(0.1), Kit.PLY, worn)
	if not earth:
		for e in 2:
			var lo := (a if e == 0 else b)
			var hi := (c if e == 0 else d)
			var inn := ((b - a) if e == 0 else (a - b)).normalized() * 0.05
			kit.beam(lo + inn - Vector3.UP * 0.1, hi + inn - Vector3.UP * 0.1, 0.05, 0.24, wood.darkened(0.15), Kit.BOARD, worn)

# ------------------------------------------------------------------ rails ----

# Along an edge from a to b with a drop past it. `kind` 0 pipe, 1 a low wall of
# iron (cover), 2 boards, 3 whatever was to hand. Nobody falls through one, and
# only the iron and the boards stop a round.
func rail(a: Vector3, b: Vector3, out: Vector3, l: Look, kind := -1) -> void:
	var t := b - a
	var len := t.length()
	if len < 0.3:
		return
	t = t / len
	var up := Vector3.UP
	var flat := Vector3(t.x, 0.0, t.z).normalized()
	if kind < 0:
		var r := rng.randf()
		kind = 0 if r < 0.34 else (1 if r < 0.66 else (2 if r < 0.88 else 3))
	var h := f(1.0, 1.12)
	var inn := -out * 0.07
	var steel := Color("7a6a58") if rng.randf() < 0.6 else Color("8f9496")
	match kind:
		0:
			for k in 3:
				var p := a.lerp(b, 0.03 + 0.47 * float(k)) + inn
				kit.rod(p - up * 0.12, p + up * (h + f(0.0, 0.06)), 0.024, steel, Kit.PLATE, 0.8)
			for y: float in [0.5, 1.0]:
				kit.rod(a + inn + up * h * y, b + inn + up * (h * y + f(-0.03, 0.03)), 0.02, steel, Kit.PLATE, 0.8)
		1:
			wall(a + inn - up * 0.08, b + inn - up * 0.08, h + 0.1, h + 0.1, -out, _low(l), false)
			for k in 3:
				var p := a.lerp(b, 0.02 + 0.48 * float(k)) + inn + out * 0.03
				kit.beam(p - up * 0.15, p + up * (h + 0.03), 0.06, 0.06, l.wood, Kit.BOARD, l.worn, 0.0, out)
			kit.beam(a + inn + up * h, b + inn + up * h, 0.1, 0.045, l.wood, Kit.BOARD, l.worn)
		2:
			for k in 3:
				var p := a.lerp(b, 0.03 + 0.47 * float(k)) + inn
				kit.beam(p - up * 0.15, p + up * h, 0.07, 0.07, l.wood, Kit.BOARD, l.worn, 0.0, out)
			for y: float in [0.24, 0.5, 0.76, 1.0]:
				kit.beam(a + inn - out * 0.04 + up * (h * y + f(-0.03, 0.03)), b + inn - out * 0.04 + up * (h * y + f(-0.03, 0.03)), 0.022, f(0.13, 0.19), l.wood, Kit.BOARD, l.worn)
		_:
			# a bed's end, a gate, a length of mesh: frames of bar
			var x := 0.0
			while x < len - 0.2:
				var w := minf(f(0.9, 1.4), len - x)
				var p := a + t * x + inn
				var q := a + t * (x + w - 0.04) + inn
				kit.rod(p, p + up * h, 0.018, steel, Kit.PLATE, 0.9)
				kit.rod(q, q + up * h * 0.97, 0.018, steel, Kit.PLATE, 0.9)
				kit.rod(p + up * h, q + up * h * 0.97, 0.018, steel, Kit.PLATE, 0.9)
				kit.rod(p + up * 0.12, q + up * 0.12, 0.014, steel, Kit.PLATE, 0.9)
				for k in 6:
					var m := p.lerp(q, float(k + 1) / 7.0)
					kit.rod(m + up * 0.12, m + up * h * 0.98, 0.008, steel, Kit.PLATE, 0.9)
				x += w
	var mid := (a + b) * 0.5 + inn + up * h * 0.5
	var cs := kit.slab(Vector3(len, h, 0.08), Transform3D(Basis(t, flat.cross(up).cross(t), flat.cross(up)), mid), "steel" if kind != 2 else "wood")
	if kind == 0 or kind == 3:
		Surfaces.hide(cs)

func _low(l: Look) -> Look:
	var o := Look.new()
	o.style = UPRIGHT if rng.randf() < 0.6 else FLAT
	o.paint = l.paint
	o.second = l.second
	o.wood = l.wood
	o.worn = l.worn
	o.zinc = l.zinc
	return o
