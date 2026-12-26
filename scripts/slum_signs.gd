extends Node3D
# ---------------------------------------------------------------------------
# What is written in the slums. Every sign, poster and card is painted once a
# session on one sheet (`_paint`, by a Control in a viewport of its own, read
# back so that it has mipmaps), and laid about the map as pieces of that sheet
# in one mesh: slum_sign.gdshader fades it, tears it and lights it. The words
# are the shops' names and what a shop puts up; the poster's are Incisor
# Genetics'.
# ---------------------------------------------------------------------------
const FK = preload("res://scripts/fortkit.gd")
const Build = preload("res://scripts/build.gd")
const Tex = preload("res://scripts/tex.gd")
const LOOK = preload("res://scripts/slum_sign.gdshader")
const SHEET := 2048

# where each is on the sheet
const AT := {
	"clinic": Rect2(0, 0, 2048, 192),
	"bail": Rect2(0, 200, 1016, 208),
	"genes": Rect2(1024, 200, 1024, 208),
	"foods": Rect2(0, 416, 1536, 208),
	"neon": Rect2(1544, 416, 504, 208),
	"poster": Rect2(0, 632, 800, 1130),
	"checkin": Rect2(808, 632, 480, 130),
	"newdonors": Rect2(1296, 632, 480, 130),
	"exit": Rect2(1784, 632, 256, 130),
	"open": Rect2(808, 770, 330, 150),
	"closed": Rect2(1146, 770, 380, 150),
	"hours": Rect2(1534, 770, 506, 150),
	"twofor": Rect2(808, 928, 300, 300),
	"sale": Rect2(1116, 928, 380, 220),
	"everything": Rect2(1504, 928, 536, 300),
	"called": Rect2(808, 1236, 690, 110),
	"noentry": Rect2(1506, 1236, 534, 110),
	"donor": Rect2(808, 1354, 540, 410),
	"price": Rect2(1356, 1354, 340, 410),
	"cards": Rect2(1704, 1354, 336, 410),
	"window": Rect2(0, 1770, 1200, 270),
	"paper": Rect2(1208, 1770, 400, 270),
	"torn": Rect2(1616, 1770, 424, 270),
}

static var _sheet: Texture2D = null
static var _kept: Array = []       # the fonts, till the sheet is read back: it is drawn after _paint is done with them

var mat: ShaderMaterial
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()
var _view: SubViewport = null
var _frames := 0

func _init() -> void:
	mat = ShaderMaterial.new()
	mat.shader = LOOK
	mat.set_shader_parameter("grain", Tex.masonry_grain())

# A sign up at `at` (its middle), facing `out`, `wide` metres across. `fade`: how
# far the sun has had it, `worn` how torn, `lit` how bright it shines.
func put(name: String, at: Vector3, out: Vector3, wide: float, fade := 0.5, worn := 0.3, lit := 0.0, tilt := 0.0) -> void:
	var r: Rect2 = AT[name]
	var tall := wide * r.size.y / r.size.x
	var up := Vector3.UP
	if absf(out.y) > 0.9:
		up = Vector3.FORWARD
	var x := up.cross(out).normalized()
	var y := out.cross(x).normalized()
	if tilt != 0.0:
		x = x.rotated(out, tilt)
		y = y.rotated(out, tilt)
	if FK.log_boxes:
		FK.boxes.append([Vector3(wide, tall, 0.0), Transform3D(Basis(x, y, out), at), mat])
	var b := _v.size()
	for k in 4:
		var u := float(k == 1 or k == 2)
		var w := float(k >= 2)
		_v.append(at + x * (u - 0.5) * wide + y * (0.5 - w) * tall)
		_n.append(out)
		_uv.append((r.position + Vector2(1.5, 1.5) + (r.size - Vector2(3.0, 3.0)) * Vector2(u, w)) / float(SHEET))
		_uv2.append(Vector2(u * wide, w * tall))
		_c.append(Color(fade, worn, clampf(lit * 0.1, 0.0, 1.0), fposmod(at.x * 0.37 + at.z * 0.71 + at.y, 1.0)))
	_i.append_array([b, b + 1, b + 2, b, b + 2, b + 3])

func commit(parent: Node3D) -> void:
	parent.add_child(self)
	if _v.is_empty():
		return
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if _sheet != null:
		mat.set_shader_parameter("sheet", _sheet)
		return
	if DisplayServer.get_name() == "headless":
		return
	_view = SubViewport.new()
	Build.props(_view, {size = Vector2i(SHEET, SHEET), transparent_bg = true, render_target_update_mode = SubViewport.UPDATE_ALWAYS, disable_3d = true})
	var ctl := Control.new()
	ctl.size = Vector2(SHEET, SHEET)
	ctl.draw.connect(_paint.bind(ctl))
	_view.add_child(ctl)
	add_child(_view)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mat.set_shader_parameter("sheet", _view.get_texture())

func _process(_delta: float) -> void:
	if _view == null:
		set_process(false)
		return
	_frames += 1
	if _frames < 4:
		return
	var img := _view.get_texture().get_image()
	if img != null and not img.is_empty():
		img.generate_mipmaps()
		_sheet = ImageTexture.create_from_image(img)
		mat.set_shader_parameter("sheet", _sheet)
		if OS.get_environment("SIGNS") == "1":
			img.save_png("res://tools/probes/out/slum_signs.png")
	_view.queue_free()
	_view = null
	_kept.clear()

# ---------------------------------------------------------------- painted ----

static func _font(names: Array, weight := 400, stretch := 100, track := 0) -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(names)
	sf.font_weight = weight
	sf.font_stretch = stretch
	_kept.append(sf)
	if track == 0:
		return sf
	var fv := FontVariation.new()
	fv.base_font = sf
	fv.spacing_glyph = track
	return fv

# A line of type set to fill a width, no taller than `tall`; its middle at `at`.
static func _line(c: Control, text: String, at: Vector2, wide: float, tall: float, font: Font, col: Color) -> void:
	var s := 200
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s)
	s = int(minf(float(s) * wide / w.x, tall / 0.74))
	w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s)
	var up := font.get_ascent(s)
	var down := font.get_descent(s)
	c.draw_string(font, at + Vector2(-w.x * 0.5, (up - down) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)

static func _box(c: Control, name: String, col: Color, edge := Color(0, 0, 0, 0), w := 0.0) -> Rect2:
	var r: Rect2 = AT[name]
	c.draw_rect(r, col)
	if w > 0.0:
		c.draw_rect(r.grow(-w * 0.5), edge, false, w)
	return r

# A drop of blood or plasma, its point up.
static func _drop(c: Control, at: Vector2, s: float, col: Color) -> void:
	var p := PackedVector2Array()
	for k in 25:
		var t := PI * (-0.18 + 1.36 * float(k) / 24.0)
		p.append(at + Vector2(cos(t), sin(t)) * s)
	p.append(at + Vector2(0.0, -s * 2.05))
	c.draw_colored_polygon(p, col)

# Two strands and their rungs.
static func _helix(c: Control, from: Vector2, to: Vector2, wide: float, turns: float, a: Color, b: Color, w: float) -> void:
	var d := (to - from)
	var n := d.normalized().orthogonal()
	var was_a := Vector2.ZERO
	var was_b := Vector2.ZERO
	var steps := int(turns * 22.0)
	for k in steps + 1:
		var u := float(k) / float(steps)
		var s := sin(u * TAU * turns) * wide
		var p := from + d * u + n * s
		var q := from + d * u - n * s
		if k % 4 == 2:
			c.draw_line(p, q, a.lerp(b, 0.5), w * 0.55, true)
		if k > 0:
			c.draw_line(was_a, p, a, w, true)
			c.draw_line(was_b, q, b, w, true)
		was_a = p
		was_b = q

func _paint(c: Control) -> void:
	var din := _font(["Bahnschrift", "DIN Alternate", "Arial"], 700, 100)
	var round_ := _font(["Arial Rounded MT Bold", "Segoe UI", "Arial"], 700)
	var sans := _font(["Segoe UI", "Arial"], 700)
	var thin := _font(["Segoe UI", "Arial"], 400)
	var black := _font(["Impact", "Arial Black", "Arial"], 400)
	var serif := _font(["Georgia", "Times New Roman"], 700)
	var hand := _font(["Segoe Print", "Ink Free", "Comic Sans MS"], 700)

	# PLASMA + GENE DONATION: a clean blue and red on white, twenty years ago
	var r := _box(c, "clinic", Color("e8eef0"))
	c.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 26), Vector2(r.size.x, 26)), Color("1f6f9c"))
	_drop(c, r.position + Vector2(104, 104), 42.0, Color("c23a3a"))
	_helix(c, r.position + Vector2(190, 26), r.position + Vector2(190, 150), 26.0, 1.4, Color("1f6f9c"), Color("c23a3a"), 8.0)
	_line(c, "PLASMA + GENE DONATION", r.position + Vector2(1130, 84), 1740.0, 118.0, round_, Color("1a5f8c"))

	r = _box(c, "bail", Color("e6c23c"), Color("7a1a14"), 14.0)
	_line(c, "BAIL BONDS", r.get_center() + Vector2(0, 2), r.size.x - 90.0, 150.0, black, Color("a81f18"))

	r = _box(c, "genes", Color("2f7f5a"))
	c.draw_rect(Rect2(r.position, Vector2(208, 208)), Color("f0f0e6"))
	_helix(c, r.position + Vector2(40, 168), r.position + Vector2(168, 40), 34.0, 1.5, Color("2f7f5a"), Color("d08a2a"), 10.0)
	_line(c, "GENES MARKET", r.position + Vector2(618, 104), 770.0, 130.0, din, Color("f6f4e6"))

	r = _box(c, "foods", Color("b83a2a"))
	c.draw_rect(Rect2(r.position + Vector2(0, 0), Vector2(r.size.x, 20)), Color("ece4d0"))
	c.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 20), Vector2(r.size.x, 20)), Color("ece4d0"))
	_line(c, "FOODS MARKET", r.get_center() + Vector2(0, 0), r.size.x - 200.0, 132.0, serif, Color("f2ead6"))

	# the bail bonds' neon, in its window (only the glass of it is drawn)
	r = AT["neon"]
	for w: Array in [[9, Color(1.0, 0.16, 0.12, 0.28)], [5, Color(1.0, 0.3, 0.22, 0.7)]]:
		c.draw_rect(r.grow(-22.0), w[1], false, w[0])
	_line(c, "BAIL BONDS", r.get_center(), r.size.x - 90.0, 96.0, round_, Color(1.0, 0.3, 0.22, 1.0))

	_poster(c, AT["poster"], thin, sans, serif)

	r = _box(c, "checkin", Color("1f6f9c"))
	_line(c, "CHECK IN", r.get_center(), r.size.x - 70.0, 84.0, sans, Color("f4f8fa"))
	r = _box(c, "newdonors", Color("f0f2f0"), Color("1f6f9c"), 8.0)
	_line(c, "NEW DONORS", r.get_center(), r.size.x - 60.0, 74.0, sans, Color("1a5f8c"))
	r = _box(c, "exit", Color("b8281f"))
	_line(c, "EXIT", r.get_center(), r.size.x - 60.0, 92.0, din, Color("fff4ee"))
	r = _box(c, "open", Color("1c1c20"), Color("3aa86a"), 8.0)
	_line(c, "OPEN", r.get_center(), r.size.x - 70.0, 96.0, round_, Color("6af0a0"))
	r = _box(c, "closed", Color("f0ece0"), Color("a82a20"), 10.0)
	_line(c, "CLOSED", r.get_center(), r.size.x - 60.0, 100.0, din, Color("a82a20"))
	r = _box(c, "hours", Color("e6c23c"))
	_line(c, "24 HOURS", r.get_center(), r.size.x - 60.0, 104.0, black, Color("7a1a14"))
	r = AT["twofor"]
	var star := PackedVector2Array()
	for k in 36:
		star.append(r.get_center() + Vector2(cos(TAU * k / 36.0), sin(TAU * k / 36.0)) * (148.0 if k % 2 == 0 else 126.0))
	c.draw_colored_polygon(star, Color("e0b62a"))
	_line(c, "2 FOR 1", r.get_center(), 226.0, 96.0, black, Color("b02418"))
	r = _box(c, "sale", Color("c22a20"))
	_line(c, "SALE", r.get_center(), r.size.x - 50.0, 160.0, black, Color("fff2d8"))
	r = _box(c, "everything", Color("f0e4b8"), Color("b02418"), 12.0)
	_line(c, "EVERYTHING", r.get_center() - Vector2(0, 52), r.size.x - 70.0, 92.0, black, Color("b02418"))
	_line(c, "MUST GO", r.get_center() + Vector2(0, 62), r.size.x - 120.0, 104.0, black, Color("b02418"))
	r = _box(c, "called", Color("eef0ee"))
	_line(c, "PLEASE WAIT TO BE CALLED", r.get_center(), r.size.x - 50.0, 56.0, sans, Color("30586e"))
	r = _box(c, "noentry", Color("f0f0ea"), Color("a82a20"), 8.0)
	_line(c, "STAFF ONLY", r.get_center(), r.size.x - 70.0, 70.0, sans, Color("a82a20"))

	# the clinic's own card: a drop, and thanks
	r = _box(c, "donor", Color("dfeaec"))
	c.draw_rect(Rect2(r.position + Vector2(0, 300), Vector2(r.size.x, 110)), Color("1f6f9c"))
	_drop(c, r.position + Vector2(270, 188), 74.0, Color("d9a53a"))
	_drop(c, r.position + Vector2(160, 210), 44.0, Color("c23a3a"))
	_drop(c, r.position + Vector2(380, 210), 44.0, Color("c23a3a"))
	_line(c, "THANK YOU FOR DONATING", r.position + Vector2(270, 355), 480.0, 50.0, sans, Color("f4f8fa"))

	# a list with its prices, too small to read; cards in a rack
	r = _box(c, "price", Color("f2efe2"), Color("8f8a78"), 4.0)
	for k in 13:
		var y := r.position.y + 40.0 + 27.0 * float(k)
		var g := RandomNumberGenerator.new()
		g.seed = k + 40
		c.draw_rect(Rect2(r.position.x + 24, y, g.randf_range(90, 190), 9), Color("4a4a48"))
		c.draw_rect(Rect2(r.position.x + 262, y, g.randf_range(24, 48), 9), Color("a82a20"))
	r = AT["cards"]
	var g2 := RandomNumberGenerator.new()
	g2.seed = 5
	for y in 5:
		for x in 4:
			var q := Rect2(r.position + Vector2(6 + 82 * x, 6 + 81 * y), Vector2(74, 72))
			var col := Color.from_hsv(g2.randf(), g2.randf_range(0.15, 0.6), g2.randf_range(0.6, 0.95))
			c.draw_rect(q, col)
			c.draw_rect(Rect2(q.position + Vector2(8, 10), Vector2(58, 12)), Color(1, 1, 1, 0.85))
			c.draw_rect(Rect2(q.position + Vector2(8, 44), Vector2(40, 5)), Color(0, 0, 0, 0.5))
			c.draw_rect(Rect2(q.position + Vector2(8, 54), Vector2(28, 5)), Color(0, 0, 0, 0.5))

	# lettering for a window: letters alone, no ground to them
	r = AT["window"]
	_line(c, "PAID DONATION", r.position + Vector2(600, 84), 1120.0, 120.0, sans, Color("eef4f6"))
	_line(c, "walk in today", r.position + Vector2(600, 204), 760.0, 90.0, thin, Color("eef4f6"))

	# old paper, printed and not
	r = _box(c, "paper", Color("cfc8b4"))
	for k in 9:
		c.draw_rect(Rect2(r.position + Vector2(20 + 120 * (k % 3), 18 + 84 * (k / 3)), Vector2(106, 70)), Color.from_hsv(0.08 + 0.13 * float(k % 5), 0.25, 0.72 - 0.05 * float(k % 4)))
	r = _box(c, "torn", Color("c9c0a8"))
	_line(c, "LOST DOG", r.position + Vector2(212, 52), 360.0, 64.0, hand, Color("2a2622"))
	c.draw_rect(Rect2(r.position + Vector2(122, 96), Vector2(180, 120)), Color("6a645a"))
	c.draw_circle(r.position + Vector2(206, 158), 34.0, Color("b8ac94"))
	c.draw_circle(r.position + Vector2(176, 126), 14.0, Color("b8ac94"))
	c.draw_circle(r.position + Vector2(236, 126), 14.0, Color("b8ac94"))
	c.draw_circle(r.position + Vector2(194, 150), 5.0, Color("2a2622"))
	c.draw_circle(r.position + Vector2(218, 150), 5.0, Color("2a2622"))
	c.draw_circle(r.position + Vector2(206, 170), 7.0, Color("2a2622"))

# The poster: a girl's face coming up out of a sun, a syringe across it, and
# the line the whole hill can recite.
func _poster(c: Control, r: Rect2, thin: Font, sans: Font, serif: Font) -> void:
	var o := r.position
	var w := r.size.x
	# a warm sky, darker to the top
	for k in 60:
		var u := float(k) / 60.0
		c.draw_rect(Rect2(o + Vector2(0, r.size.y * u), Vector2(w, r.size.y / 60.0 + 1.0)), Color("e8785a").lerp(Color("f6dca0"), u))
	var sun := o + Vector2(w * 0.5, 470.0)
	for k in 24:
		var a := TAU * float(k) / 24.0
		var p := PackedVector2Array([sun, sun + Vector2(cos(a - 0.065), sin(a - 0.065)) * 760.0, sun + Vector2(cos(a + 0.065), sin(a + 0.065)) * 760.0])
		c.draw_colored_polygon(_inside(p, r), Color(1.0, 0.93, 0.7, 0.32))
	c.draw_circle(sun, 262.0, Color("fbeecb"))
	# her head: hair, neck, face, in four flat tones
	var hair := PackedVector2Array()
	for k in 40:
		var a := TAU * float(k) / 40.0
		hair.append(sun + Vector2(cos(a) * (182.0 + 16.0 * sin(a * 3.0)), sin(a) * 206.0 - 14.0))
	c.draw_colored_polygon(hair, Color("4a2a2e"))
	c.draw_colored_polygon(PackedVector2Array([sun + Vector2(-62, 100), sun + Vector2(62, 100), sun + Vector2(84, 262), sun + Vector2(-84, 262)]), Color("cf8f6a"))
	c.draw_colored_polygon(PackedVector2Array([sun + Vector2(-250, 330), sun + Vector2(-90, 236), sun + Vector2(90, 236), sun + Vector2(250, 330), sun + Vector2(262, 372), sun + Vector2(-262, 372)]), Color("f4f0e6"))
	var face := PackedVector2Array()
	for k in 40:
		var a := TAU * float(k) / 40.0
		var y := sin(a)
		face.append(sun + Vector2(cos(a) * (124.0 - 26.0 * maxf(y, 0.0) * y), y * (162.0 if y > 0.0 else 138.0) + 4.0))
	c.draw_colored_polygon(face, Color("eab48c"))
	c.draw_colored_polygon(PackedVector2Array([sun + Vector2(-128, -20), sun + Vector2(-116, -110), sun + Vector2(-30, -152), sun + Vector2(60, -148), sun + Vector2(124, -84), sun + Vector2(128, -10), sun + Vector2(96, -72), sun + Vector2(20, -96), sun + Vector2(-60, -84)]), Color("4a2a2e"))
	for s: float in [-1.0, 1.0]:
		var e := sun + Vector2(s * 50.0, 4.0)
		c.draw_arc(e + Vector2(0, 8), 24.0, PI * 1.15, PI * 1.85, 12, Color("3a2024"), 8.0, true)       # her eyes shut, smiling
		c.draw_arc(e + Vector2(0, -22), 32.0, PI * 1.2, PI * 1.8, 12, Color("4a2a2e"), 6.0, true)
		c.draw_circle(sun + Vector2(s * 74.0, 50.0), 22.0, Color(0.92, 0.5, 0.42, 0.35))
	c.draw_polyline(PackedVector2Array([sun + Vector2(4, 14), sun + Vector2(14, 48), sun + Vector2(-4, 54)]), Color("b8785a"), 5.0, true)
	c.draw_arc(sun + Vector2(0, 66), 44.0, PI * 0.16, PI * 0.84, 18, Color("a83a3a"), 10.0, true)
	# the syringe, low across her
	var a0 := o + Vector2(96.0, 800.0)
	var d := Vector2(1.0, -0.2).normalized()
	var n := d.orthogonal()
	var bar := func(from: float, to: float, half: float, col: Color) -> void:
		c.draw_colored_polygon(PackedVector2Array([a0 + d * from - n * half, a0 + d * to - n * half, a0 + d * to + n * half, a0 + d * from + n * half]), col)
	bar.call(0.0, 16.0, 40.0, Color("e8eef0"))
	bar.call(16.0, 130.0, 9.0, Color("c9d4d8"))
	bar.call(130.0, 146.0, 54.0, Color("e8eef0"))
	bar.call(146.0, 420.0, 32.0, Color("e8f0f2"))
	bar.call(214.0, 420.0, 26.0, Color("e8a83a"))
	for k in 7:
		bar.call(180.0 + 34.0 * float(k), 184.0 + 34.0 * float(k), 32.0 if k % 2 == 0 else 18.0, Color("4a5a64"))
	bar.call(420.0, 446.0, 13.0, Color("e8eef0"))
	bar.call(446.0, 610.0, 2.6, Color("8a969c"))
	# the words
	_line(c, "youth is just", o + Vector2(w * 0.5, 84.0), w - 130.0, 108.0, serif, Color("fff6e2"))
	_line(c, "a shot away", o + Vector2(w * 0.5, 176.0), w - 190.0, 98.0, serif, Color("fff6e2"))
	c.draw_rect(Rect2(o + Vector2(0, 868.0), Vector2(w, r.size.y - 868.0)), Color("7a2430"))
	_line(c, "call Incisor Genetics today", o + Vector2(w * 0.5, 936.0), w - 90.0, 74.0, sans, Color("fbeecb"))
	_line(c, "to work out a payment schedule", o + Vector2(w * 0.5, 1022.0), w - 110.0, 66.0, thin, Color("fbeecb"))
	# their mark: a tooth
	var m := o + Vector2(w * 0.5, 1084.0)
	c.draw_colored_polygon(PackedVector2Array([m + Vector2(-16, -20), m + Vector2(16, -20), m + Vector2(12, 6), m + Vector2(0, 26), m + Vector2(-12, 6)]), Color("fbeecb"))

# A shape cut to the sheet's own piece of paper.
static func _inside(p: PackedVector2Array, r: Rect2) -> PackedVector2Array:
	var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var got := Geometry2D.intersect_polygons(p, box)
	return got[0] if not got.is_empty() else p
