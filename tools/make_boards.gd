extends SceneTree
# Paints the Rooftops' three billboards and saves them under res://boards/, as
# the portraits and the statue are made: once, here, so everyone sees the same
# picture whatever typefaces their machine has. Rerun it if a board changes:
#   $G --audio-driver Dummy --resolution 1600x900 --path . --script res://tools/make_boards.gd
# (windowed: it draws them). BOARD=incisor, jubilee or halls paints one alone;
# PNG=1 also writes each to tools/probes/out/board_<name>.png to look at.
#   incisor  INCISOR GENETICS (the slums' poster is theirs too, slum_signs.gd:
#            the same lettering, cream on its dark red, and the tooth)
#   jubilee  seventy-five years since the revolution, March 23rd
#   halls    SELECT HALLS, hotels: its hall is built and lit here in 3D
const OUT := "res://tools/probes/out/"
const SIZES := {"incisor": Vector2i(2048, 1024), "jubilee": Vector2i(2048, 1024), "halls": Vector2i(2304, 768)}
const OVER := 2                 # painted this many times the size and brought down

var _todo: Array = []
var _name := ""
var _view: SubViewport
var _photo: SubViewport
var _f := 0
var _hold := 8
var _keep: Array = []           # the fonts, till it is drawn

func _init() -> void:
	var one := OS.get_environment("BOARD")
	_todo = [one] if one != "" else SIZES.keys()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://boards"))

func _process(_d: float) -> bool:
	if _view == null:
		if _todo.is_empty():
			quit()
			return true
		_name = _todo.pop_front()
		_begin()
		return false
	_f += 1
	if _f < _hold:
		return false
	var img := _view.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var s: Vector2i = SIZES[_name]
	img.resize(s.x, s.y, Image.INTERPOLATE_LANCZOS)
	if OS.get_environment("PNG") == "1":
		img.save_png(OUT + "board_%s.png" % _name)
	img.generate_mipmaps()
	var t := PortableCompressedTexture2D.new()
	t.keep_compressed_buffer = true
	t.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.93)
	print("BOARD %s: %s" % [_name, error_string(ResourceSaver.save(t, "res://boards/%s.res" % _name, ResourceSaver.FLAG_COMPRESS))])
	_view.queue_free()
	_view = null
	if _photo != null:
		_photo.queue_free()
		_photo = null
	_keep.clear()
	_f = 0
	_hold = 8
	return false

func _begin() -> void:
	var s: Vector2i = SIZES[_name] * OVER
	_view = SubViewport.new()
	_view.size = s
	_view.disable_3d = true
	_view.msaa_2d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_view)
	match _name:
		"incisor":
			_ground(INCISOR, {})
			_layer(_incisor_flight)
			_layer(_incisor_words)
		"jubilee":
			_ground(JUBILEE, {"emblem": _emblem()})
			_layer(_jubilee_crowd)
			_layer(_jubilee_words)
		"halls":
			_hold = 90
			_photo = _hall()
			get_root().add_child(_photo)
			_ground(HALLS, {"photo": _photo.get_texture()})
			_layer(_halls_words)

func _ground(code: String, pars: Dictionary) -> void:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in pars:
		m.set_shader_parameter(k, pars[k])
	var r := ColorRect.new()
	r.size = Vector2(_view.size)
	r.material = m
	_view.add_child(r)

# A layer drawn by hand, in a thousand units from top to bottom.
func _layer(f: Callable) -> void:
	var c := Control.new()
	c.size = Vector2(_view.size)
	c.draw.connect(func() -> void:
		var k := float(_view.size.y) / 1000.0
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		f.call(c))
	_view.add_child(c)

# ------------------------------------------------------------- lettering ----

func _font(names: Array, weight := 400, track := 0, italic := false, stretch := 100) -> Font:
	var sf := SystemFont.new()
	Build.props(sf, {font_names = PackedStringArray(names), font_weight = weight, font_italic = italic, font_stretch = stretch,
		antialiasing = TextServer.FONT_ANTIALIASING_GRAY, hinting = TextServer.HINTING_NONE, subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER})
	_keep.append(sf)
	if track == 0:
		return sf
	var fv := FontVariation.new()
	fv.base_font = sf
	fv.spacing_glyph = int(track * float(_view.size.y) / 1000.0)
	_keep.append(fv)
	return fv

const Build = preload("res://scripts/build.gd")

# A line set `tall` (its em), its baseline's left end at `at`; `wide` over 0 sets
# it to that width instead. How wide it came. (Set at the size it is painted: one
# stretched by the layer's own scale comes out soft.)
var _org := Vector2.ZERO        # where the piece being lettered stands, and how it is turned
var _tilt := 0.0
func _type(c: Control, text: String, at: Vector2, tall: float, font: Font, col: Color, wide := 0.0, centre := false) -> float:
	var k := float(_view.size.y) / 1000.0
	var s := int(tall * k)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	if wide > 0.0:
		s = int(tall * k * wide * k / w)
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	c.draw_set_transform(_org * k, _tilt, Vector2.ONE)
	c.draw_string(font, at * k - (Vector2(w * 0.5, 0.0) if centre else Vector2.ZERO), text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)
	c.draw_set_transform(_org * k, _tilt, Vector2(k, k))
	return w / k

static func _poly(c: Control, pts: Array, col: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array(pts), col)

# ------------------------------------------------------ INCISOR GENETICS ----

const NOISE := """
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { float s = 0.0; float a = 0.5; for (int k = 0; k < 6; k++) { s += a * vn(p); p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 7.1; a *= 0.5; } return s; }
float smin(float a, float b, float k) { float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0); return mix(b, a, h) - k * h * (1.0 - h); }
// a limb: from a to b, ra thick at a and rb at b
float limb(vec2 p, vec2 a, vec2 b, float ra, float rb) {
	vec2 pa = p - a; vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - mix(ra, rb, h);
}
"""

const INCISOR := """shader_type canvas_item;
render_mode unshaded;
""" + NOISE + """
const vec2 SUN = vec2(1430.0, 520.0);

// how far p (feet at 0, a grown woman 1 tall, y up) is from her and the child whose hand she has
float two(vec2 p) {
	// her: weight on one leg, a summer dress blown to the left, her face and one arm thrown up
	float d = length((p - vec2(0.006, 0.928)) * vec2(1.06, 0.93)) - 0.053;
	d = smin(d, limb(p, vec2(0.050, 0.948), vec2(0.066, 0.958), 0.010, 0.004), 0.012);        // nose
	d = smin(d, limb(p, vec2(0.040, 0.905), vec2(0.050, 0.908), 0.012, 0.008), 0.014);        // chin
	float hair = limb(p, vec2(-0.012, 0.958), vec2(-0.070, 0.925), 0.048, 0.040);
	hair = smin(hair, limb(p, vec2(-0.070, 0.925), vec2(-0.140, 0.925), 0.036, 0.022), 0.03);
	hair = smin(hair, limb(p, vec2(-0.140, 0.925), vec2(-0.215, 0.955), 0.020, 0.003), 0.03);
	hair = smin(hair, limb(p, vec2(-0.090, 0.900), vec2(-0.175, 0.885), 0.020, 0.003), 0.025);
	d = smin(d, hair, 0.02);
	d = smin(d, limb(p, vec2(0.0, 0.87), vec2(0.0, 0.80), 0.024, 0.03), 0.03);
	float body = limb(p, vec2(-0.058, 0.785), vec2(0.062, 0.792), 0.032, 0.032);
	body = smin(body, limb(p, vec2(0.0, 0.755), vec2(-0.004, 0.63), 0.074, 0.050), 0.06);
	body = smin(body, limb(p, vec2(-0.004, 0.61), vec2(-0.014, 0.53), 0.052, 0.086), 0.06);
	d = smin(d, body, 0.03);
	// the skirt
	float y = clamp((0.57 - p.y) / 0.27, 0.0, 1.0);
	float mid = -0.014 - 0.085 * y * y;
	float half_w = 0.080 + 0.105 * y + 0.014 * sin(p.x * 46.0 + 1.0) * y;
	float hem = 0.295 + 0.022 * sin(p.x * 23.0 + 0.6) - 0.12 * (p.x + 0.02);
	float skirt = max(max(abs(p.x - mid) - half_w, p.y - 0.575), hem - p.y);
	d = smin(d, skirt, 0.03);
	float l1 = limb(p, vec2(-0.040, 0.40), vec2(-0.052, 0.250), 0.040, 0.0255);
	l1 = smin(l1, limb(p, vec2(-0.054, 0.245), vec2(-0.062, 0.170), 0.0255, 0.0265), 0.03);
	l1 = smin(l1, limb(p, vec2(-0.062, 0.170), vec2(-0.070, 0.035), 0.0265, 0.0125), 0.02);
	l1 = smin(l1, limb(p, vec2(-0.072, 0.022), vec2(-0.040, 0.004), 0.017, 0.010), 0.014);
	d = smin(d, l1, 0.01);
	float l2 = limb(p, vec2(0.030, 0.40), vec2(0.056, 0.250), 0.040, 0.0255);
	l2 = smin(l2, limb(p, vec2(0.057, 0.245), vec2(0.056, 0.170), 0.0255, 0.0265), 0.03);
	l2 = smin(l2, limb(p, vec2(0.056, 0.170), vec2(0.047, 0.035), 0.0265, 0.0125), 0.02);
	l2 = smin(l2, limb(p, vec2(0.046, 0.022), vec2(0.080, 0.004), 0.017, 0.010), 0.014);
	d = smin(d, l2, 0.01);
	float up = limb(p, vec2(0.070, 0.795), vec2(0.196, 0.900), 0.030, 0.0215);                 // up...
	up = smin(up, limb(p, vec2(0.196, 0.900), vec2(0.282, 1.062), 0.0215, 0.0125), 0.03);
	up = smin(up, limb(p, vec2(0.284, 1.066), vec2(0.306, 1.118), 0.0145, 0.007), 0.012);
	d = smin(d, up, 0.035);
	float dn = limb(p, vec2(-0.068, 0.790), vec2(-0.158, 0.672), 0.029, 0.021);                // ...and down to the child
	dn = smin(dn, limb(p, vec2(-0.158, 0.672), vec2(-0.262, 0.588), 0.021, 0.0135), 0.03);
	d = smin(d, dn, 0.035);
	// the child, up on its toes, its other arm flung out
	vec2 q = p - vec2(-0.42, -0.004);
	float c = length((q - vec2(0.002, 0.578)) * vec2(1.02, 0.95)) - 0.053;
	c = smin(c, limb(q, vec2(0.046, 0.592), vec2(0.058, 0.600), 0.009, 0.004), 0.012);
	float mop = limb(q, vec2(-0.004, 0.612), vec2(-0.045, 0.590), 0.040, 0.030);
	mop = smin(mop, limb(q, vec2(-0.045, 0.600), vec2(-0.088, 0.622), 0.020, 0.003), 0.02);
	mop = smin(mop, limb(q, vec2(-0.045, 0.580), vec2(-0.092, 0.585), 0.020, 0.003), 0.02);
	c = smin(c, mop, 0.016);
	c = smin(c, limb(q, vec2(0.0, 0.53), vec2(0.0, 0.49), 0.021, 0.026), 0.02);
	float cb = limb(q, vec2(0.0, 0.462), vec2(-0.004, 0.335), 0.052, 0.056);
	c = smin(c, cb, 0.035);
	float k1 = limb(q, vec2(-0.026, 0.325), vec2(-0.050, 0.180), 0.041, 0.028);
	k1 = smin(k1, limb(q, vec2(-0.052, 0.165), vec2(-0.086, 0.045), 0.0265, 0.013), 0.025);
	k1 = smin(k1, limb(q, vec2(-0.090, 0.036), vec2(-0.066, 0.014), 0.016, 0.010), 0.012);
	c = smin(c, k1, 0.012);
	float k2 = limb(q, vec2(0.024, 0.325), vec2(0.052, 0.180), 0.041, 0.028);
	k2 = smin(k2, limb(q, vec2(0.053, 0.165), vec2(0.040, 0.035), 0.0265, 0.013), 0.025);
	k2 = smin(k2, limb(q, vec2(0.038, 0.028), vec2(0.066, 0.010), 0.016, 0.010), 0.012);
	c = smin(c, k2, 0.012);
	float h1_ = limb(q, vec2(0.042, 0.478), vec2(0.104, 0.524), 0.023, 0.0165);
	h1_ = smin(h1_, limb(q, vec2(0.104, 0.524), vec2(0.158, 0.592), 0.0165, 0.0125), 0.02);
	c = smin(c, h1_, 0.025);
	float h2_ = limb(q, vec2(-0.042, 0.478), vec2(-0.130, 0.545), 0.023, 0.0165);
	h2_ = smin(h2_, limb(q, vec2(-0.130, 0.545), vec2(-0.212, 0.664), 0.0165, 0.0085), 0.02);
	c = smin(c, h2_, 0.025);
	return min(d, c);
}

float ridge(float x, float k) {
	if (k < 0.5) { return 640.0 - 26.0 * sin(x * 0.0031 + 0.4) - 12.0 * sin(x * 0.0083 + 2.0); }
	if (k < 1.5) { return 688.0 - 40.0 * sin(x * 0.0024 + 2.2) - 12.0 * sin(x * 0.0067); }
	return 792.0 - 118.0 * exp(-pow((x - 1430.0) / 520.0, 2.0)) + 16.0 * sin(x * 0.0048 + 1.0);
}

void fragment() {
	vec2 p = UV * vec2(2000.0, 1000.0);
	vec2 v = p - SUN;
	float r = length(v);
	float a = atan(v.y, v.x);
	// the sky: a clear blue morning, gold round the sun
	float h = clamp(p.y / 660.0, 0.0, 1.0);
	vec3 sky = mix(vec3(0.085, 0.47, 0.86), vec3(0.40, 0.78, 0.95), smoothstep(0.0, 0.85, h));
	sky = mix(sky, vec3(0.93, 0.93, 0.80), smoothstep(0.45, 1.05, h) * mix(0.32, 0.78, smoothstep(500.0, 1300.0, p.x)));
	float warm = exp(-r / 430.0);
	sky = mix(sky, vec3(1.0, 0.885, 0.52), clamp(warm * 1.25, 0.0, 1.0));
	// (a deep blue behind the words, all the way to the end of the last: lit, anything
	// paler goes as white as they are)
	sky = mix(sky, vec3(0.035, 0.315, 0.70), smoothstep(1235.0, 1010.0, p.x - 0.16 * (p.y - 420.0)) * mix(0.46, 0.80, smoothstep(120.0, 560.0, p.y)));
	float ray = smoothstep(-0.25, 0.25, cos(a * 15.0 + 0.35));
	float ray2 = smoothstep(-0.3, 0.3, cos(a * 15.0 + 0.35 + 3.14159 * 0.5) * cos(a * 7.0));
	sky += vec3(1.0, 0.93, 0.70) * (ray * 0.105 + ray2 * 0.03) * smoothstep(60.0, 260.0, r) * exp(-r / 1500.0);
	// a few fair-weather clouds, flat underneath and lit from the sun's side
	for (int k = 0; k < 3; k++) {
		vec2 c = k == 0 ? vec2(1128.0, 372.0) : (k == 1 ? vec2(1166.0, 652.0) : vec2(1890.0, 545.0));
		vec2 s = k == 0 ? vec2(118.0, 36.0) : (k == 1 ? vec2(118.0, 30.0) : vec2(250.0, 66.0));
		vec2 q = (p - c) / s;
		float puff = fbm(vec2(p.x * 0.011 + float(k) * 9.0, p.y * 0.017));
		float top = 1.0 - q.x * q.x - max(-q.y, 0.0) * 1.25 + (puff - 0.5) * 1.7;
		float m = smoothstep(0.12, 0.30, top) * (1.0 - smoothstep(-0.05, 0.16, q.y));
		float lit = clamp(0.62 + 0.45 * (fbm(vec2(p.x * 0.011 + float(k) * 9.0 + sign(SUN.x - c.x) * 0.10, p.y * 0.017 - 0.12)) - puff) * -5.0 - q.y * 0.3, 0.0, 1.0);
		sky = mix(sky, mix(vec3(0.80, 0.87, 0.92), vec3(1.0, 0.985, 0.93), lit), m * 0.92);
	}
	// the sun
	sky = mix(sky, vec3(1.0, 0.955, 0.74), smoothstep(214.0, 206.0, r));
	sky = mix(sky, vec3(1.0, 0.99, 0.90), smoothstep(206.0, 60.0, r) * step(r, 210.0) * 0.8);
	sky = mix(sky, vec3(1.0, 0.94, 0.70), (smoothstep(236.0, 234.0, r) - smoothstep(228.0, 226.0, r)) * 0.55);
	vec3 col = sky;
	// the land going back from you, each fold of it paler
	float g0 = ridge(p.x, 0.0);
	float g1 = ridge(p.x, 1.0);
	float g2 = ridge(p.x, 2.0);
	float px = 1.2;
	float near_sun = exp(-abs(p.x - SUN.x) / 520.0);
	vec3 f0 = mix(vec3(0.47, 0.70, 0.62), vec3(0.93, 0.87, 0.55), near_sun * 0.85);
	col = mix(col, f0 - 0.05 * smoothstep(0.0, 60.0, p.y - g0), smoothstep(-px, px, p.y - g0));
	float row1 = vn(vec2(p.x * 0.02, (p.y - g1) * 0.16));
	vec3 f1 = mix(vec3(0.25, 0.56, 0.36), vec3(0.72, 0.76, 0.30), near_sun * 0.8 + 0.18 * row1);
	float tree = 1e5;
	for (int k = -1; k <= 1; k++) {
		float i = floor(p.x / 46.0) + float(k);
		float hh = h1(vec2(i, 4.0));
		if (hh > 0.5) {
			float tx = (i + 0.2 + 0.6 * h1(vec2(i, 7.0))) * 46.0;
			float s = mix(9.0, 21.0, h1(vec2(i, 2.0)));
			vec2 q = p - vec2(tx, ridge(tx, 1.0) - s * 0.62);
			tree = min(tree, length(q * vec2(1.0, 1.12)) - s * (0.82 + 0.30 * vn(p * 0.23 + i)));
		}
	}
	col = mix(col, f1, smoothstep(-px, px, p.y - g1));
	col = mix(col, mix(vec3(0.14, 0.40, 0.28), vec3(0.50, 0.62, 0.24), near_sun * 0.6 + 0.25 * vn(p * 0.2)), smoothstep(1.0, -1.0, tree));
	// the wheat, standing in gold
	float down = p.y - g2;
	float depth = clamp(down / 230.0, 0.0, 1.0);
	float fall = down + 9.0 * (vn(vec2(p.x * 0.55, 1.0)) - 0.5) + 5.0 * (vn(vec2(p.x * 0.13, 5.0)) - 0.5);
	float stalk = vn(vec2(p.x * mix(0.34, 0.16, depth) + (p.y * 0.05), p.y * mix(0.05, 0.022, depth)));
	float stalk2 = vn(vec2(p.x * mix(0.62, 0.30, depth) - (p.y * 0.07) + 40.0, p.y * mix(0.06, 0.03, depth)));
	float swell = fbm(vec2(p.x * 0.0045, down * 0.017));
	vec3 gold = mix(vec3(0.86, 0.55, 0.12), vec3(1.0, 0.86, 0.38), clamp(0.15 + 0.75 * stalk * (0.6 + swell) + 0.30 * stalk2 - 0.10 * depth, 0.0, 1.0));
	gold = mix(gold, vec3(0.62, 0.35, 0.09), smoothstep(0.45, 0.16, stalk2) * 0.5 * (0.4 + depth));
	gold = mix(gold, vec3(1.0, 0.93, 0.62), exp(-max(down, 0.0) / 26.0) * (0.35 + 0.55 * near_sun));
	col = mix(col, gold, smoothstep(-px, px, fall));
	// poppies and daisies in it
	vec2 cell = vec2(mix(26.0, 40.0, depth), mix(15.0, 26.0, depth));
	vec2 id = floor(p / vec2(33.0, 21.0));
	vec2 at = (id + 0.2 + 0.6 * vec2(h1(id), h1(id + 9.7))) * vec2(33.0, 21.0);
	float sz = mix(2.6, 6.4, clamp((at.y - ridge(at.x, 2.0)) / 230.0, 0.0, 1.0)) * (0.7 + 0.6 * h1(id + 3.1));
	float bloom = smoothstep(sz + 0.8, sz - 0.8, length((p - at) * vec2(1.0, 1.25))) * step(0.74, h1(id + 5.3)) * step(12.0, at.y - ridge(at.x, 2.0));
	col = mix(col, h1(id + 1.9) > 0.42 ? vec3(0.90, 0.20, 0.13) : vec3(1.0, 0.98, 0.92), bloom);
	// the two of them on the crest, against the sun
	vec2 feet = vec2(1470.0, ridge(1470.0, 2.0) + 8.0);
	const float TALL = 330.0;
	vec2 q = vec2(p.x - feet.x, feet.y - p.y) / TALL;
	float d = two(q) * TALL;
	vec2 grad = vec2(two(q + vec2(0.006, 0.0)) - two(q - vec2(0.006, 0.0)), two(q + vec2(0.0, 0.006)) - two(q - vec2(0.0, 0.006)));
	float body = smoothstep(0.9, -0.9, d);
	vec3 dark = mix(vec3(0.17, 0.165, 0.235), vec3(0.42, 0.20, 0.13), clamp(0.35 + 0.5 * q.y, 0.0, 1.0));
	vec3 fig = mix(dark, vec3(1.0, 0.80, 0.42), smoothstep(-3.6, -0.4, d) * 0.9);
	fig = mix(fig, gold, smoothstep(0.10, 0.0, q.y) * 0.8);                                      // (their feet in the wheat)
	col = mix(col, fig, body);
	col += vec3(1.0, 0.82, 0.45) * exp(-max(d, 0.0) / 22.0) * 0.20 * (1.0 - body) * step(p.y, g2 + 30.0);
	// sunlight coming over everything
	col += vec3(1.0, 0.80, 0.42) * exp(-r / 260.0) * 0.16;
	col = mix(col, vec3(1.0, 0.95, 0.80), 0.05);
	col += (h1(p * 1.7) - 0.5) * 0.018;
	COLOR = vec4(col, 1.0);
}
"""

const CREAM := Color("fff6e2")
const WINE := Color("7a2430")

# Their mark, a tooth, `s` tall.
func _tooth(c: Control, at: Vector2, s: float, col: Color) -> void:
	var p: Array = []
	for e: Vector2 in [Vector2(-0.33, -0.44), Vector2(-0.18, -0.5), Vector2(0.0, -0.475), Vector2(0.18, -0.5), Vector2(0.33, -0.44), Vector2(0.375, -0.28),
			Vector2(0.35, -0.06), Vector2(0.285, 0.1), Vector2(0.2, 0.3), Vector2(0.09, 0.47), Vector2(0.0, 0.5), Vector2(-0.09, 0.47), Vector2(-0.2, 0.3),
			Vector2(-0.285, 0.1), Vector2(-0.35, -0.06), Vector2(-0.375, -0.28)]:
		p.append(at + e * s)
	var cv := Curve2D.new()
	for k in p.size() + 1:
		var a: Vector2 = p[posmod(k - 1, p.size())]
		var b: Vector2 = p[posmod(k + 1, p.size())]
		cv.add_point(p[k % p.size()], (a - b) / 6.0, (b - a) / 6.0)
	c.draw_colored_polygon(cv.tessellate(5, 1.0), col)

func _incisor_words(c: Control) -> void:
	var serif := _font(["Georgia"], 700)
	var sans := _font(["Segoe UI"], 700)
	var thin := _font(["Segoe UI"], 400)
	for e: Array in [[Vector2(5.0, 6.0), Color(0.02, 0.13, 0.32, 0.5)], [Vector2.ZERO, CREAM]]:
		_type(c, "be more", Vector2(98.0, 202.0) + e[0], 181.0, serif, e[1])
		_type(c, "than you", Vector2(98.0, 400.0) + e[0], 181.0, serif, e[1])
		_type(c, "were born", Vector2(98.0, 598.0) + e[0], 181.0, serif, e[1])
	# the foot of it: their red, their name
	c.draw_rect(Rect2(0.0, 838.0, 2000.0, 162.0), WINE)
	c.draw_rect(Rect2(0.0, 838.0, 2000.0, 7.0), Color("e8a83a"))
	_tooth(c, Vector2(154.0, 921.0), 104.0, Color("fbeecb"))
	_type(c, "Incisor Genetics", Vector2(226.0, 954.0), 112.0, sans, Color("fbeecb"))
	_type(c, "genetic engineering for a freer life", Vector2(1130.0, 943.0), 60.0, thin, Color("fbeecb"), 770.0)

# The helix going up from her hand, and the birds it comes apart into.
func _incisor_flight(c: Control) -> void:
	var a := Vector2(1574.0, 318.0)
	var b := Vector2(1600.0, 150.0)
	var d := Vector2(1800.0, 275.0)
	var e := Vector2(1905.0, 60.0)
	var n := 150
	var mid: Array[Vector2] = []
	var out: Array[Vector2] = []
	for k in n + 1:
		var u := float(k) / float(n)
		mid.append(a.bezier_interpolate(b, d, e, u))
	for k in n + 1:
		out.append((mid[mini(k + 1, n)] - mid[maxi(k - 1, 0)]).normalized().orthogonal())
	var wide := func(u: float) -> float: return lerpf(4.0, 42.0, smoothstep(0.0, 0.4, u))
	var turn := func(u: float) -> float: return TAU * 2.9 * pow(u, 0.86)
	for pass_ in 3:                       # what is behind, the rungs, what is in front
		for k in n:
			var u := float(k) / float(n)
			var fade := 1.0 - smoothstep(0.72, 1.0, u)
			var ph: float = turn.call(u)
			if pass_ == 1:
				if k % 7 == 3:
					var s := sin(ph) * float(wide.call(u))
					if absf(s) > 5.0:
						c.draw_line(mid[k] + out[k] * s, mid[k] - out[k] * s, Color(1.0, 0.93, 0.70, 0.9 * fade), 4.2, true)
				continue
			for st: float in [0.0, PI]:
				var deep := cos(ph + st)
				if (deep < 0.0) != (pass_ == 0):
					continue
				var u1 := float(k + 1) / float(n)
				var p0 := mid[k] + out[k] * sin(ph + st) * float(wide.call(u))
				var p1 := mid[k + 1] + out[k + 1] * sin(float(turn.call(u1)) + st) * float(wide.call(u1))
				var col := (Color("ffffff") if st == 0.0 else Color("ffd873")).lerp(Color("e79a3c") if st > 0.0 else Color("9fd0ea"), clampf(-deep, 0.0, 1.0) * 0.6)
				col.a = fade
				c.draw_line(p0, p1 + (p1 - p0) * 0.25, col, lerpf(6.0, 15.0, 0.5 + 0.5 * deep) * lerpf(0.5, 1.0, smoothstep(0.0, 0.25, u)), true)
	for e2: Array in [[1952, 34, 22, -0.5], [1806, 58, 30, -0.35], [1700, 118, 24, -0.2], [1666, 44, 34, -0.12], [1546, 92, 30, -0.05], [1430, 50, 36, 0.02],
			[1322, 118, 26, 0.08], [1214, 62, 31, 0.05], [1130, 150, 22, 0.12], [1452, 158, 20, 0.05], [1956, 196, 24, -0.45], [1066, 88, 24, 0.1]]:
		_bird(c, Vector2(e2[0], e2[1]), float(e2[2]), float(e2[3]), int(e2[0]))

# A bird, its wings some way through a beat.
func _bird(c: Control, at: Vector2, s: float, lean: float, sd: int) -> void:
	var up := 0.35 + 0.65 * absf(sin(float(sd) * 0.37))
	var xf := Transform2D(lean, at)
	for side: float in [-1.0, 1.0]:
		var tip := Vector2(side * 1.75, -0.95 * up)
		var bend := Vector2(side * 0.85, -0.85 * up - 0.1)
		var cv := Curve2D.new()
		cv.add_point(Vector2(0.0, -0.08), Vector2.ZERO, Vector2(side * 0.3, -0.55 * up))
		cv.add_point(tip, (bend - tip) * 0.55, Vector2(-side * 0.55, 0.12))
		cv.add_point(Vector2(side * 0.06, 0.2), Vector2(side * 0.62, -0.1 * up), Vector2.ZERO)
		var pts := PackedVector2Array()
		for q in cv.tessellate(5, 1.0):
			pts.append(xf * (q * s))
		c.draw_colored_polygon(pts, Color("ffffff") if side > 0.0 else Color("e9f3f8"))
	var bd := PackedVector2Array()
	for k in 18:
		var t := TAU * float(k) / 18.0
		bd.append(xf * (Vector2(cos(t) * 0.42, sin(t) * 0.14 + 0.05) * s))
	c.draw_colored_polygon(bd, Color("ffffff"))

# ------------------------------------------------------------- JUBILEE ----

const JUBILEE := """shader_type canvas_item;
render_mode unshaded;
uniform sampler2D emblem : filter_linear_mipmap;
""" + NOISE + """
const vec2 HEART = vec2(500.0, 452.0);

// a rocket's burst at c, r across, n sparks
vec3 burst(vec2 p, vec2 c, float r, float n, vec3 col, float seed) {
	vec2 v = p - c;
	float l = length(v) / r;
	if (l > 1.25) { return vec3(0.0); }
	float a = atan(v.y, v.x) / 6.28318 + 0.5;
	vec3 sum = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		float m = n * (k == 0 ? 1.0 : 0.62);
		float i = floor(a * m + float(k) * 0.4);
		float f = fract(a * m + float(k) * 0.4) - 0.5;
		float h = h1(vec2(i, seed + float(k)));
		float len = (k == 0 ? 1.0 : 0.62) * mix(0.80, 1.06, h);
		float across = abs(f) * 6.28318 * l * r / m;
		float w = mix(1.1, 3.4, clamp(l / len, 0.0, 1.0));
		float trail = smoothstep(w + 1.0, w - 0.6, across) * smoothstep(0.10, 0.45, l / len) * step(l, len) * mix(0.55, 1.0, l / len);
		float tip = smoothstep(9.0, 3.0, length(vec2(across, (l - len) * r)));
		sum += col * trail * 0.9 + mix(col, vec3(1.0, 0.97, 0.86), 0.7) * tip * 1.1;
	}
	sum += col * exp(-l * 3.2) * 0.35;
	return sum;
}

void fragment() {
	vec2 p = UV * vec2(2000.0, 1000.0);
	vec2 v = p - HEART;
	float r = length(v);
	float a = atan(v.y, v.x);
	// night blue, and light breaking out from behind the ring
	vec3 navy = mix(vec3(0.030, 0.062, 0.165), vec3(0.060, 0.125, 0.300), smoothstep(0.0, 1000.0, p.y));
	float beam = smoothstep(-0.05, 0.05, cos(a * 18.0));
	vec3 col = mix(navy, navy * 1.75 + vec3(0.010, 0.016, 0.030), beam * (0.35 + 0.65 * exp(-r / 900.0)));
	col += vec3(0.95, 0.62, 0.22) * exp(-r / 300.0) * 0.42;
	// rockets over the right of it
	col += burst(p, vec2(1080.0, 170.0), 150.0, 34.0, vec3(0.93, 0.63, 0.20), 3.0);
	col += burst(p, vec2(1893.0, 118.0), 128.0, 30.0, vec3(0.88, 0.26, 0.16), 11.0);
	col += burst(p, vec2(66.0, 96.0), 130.0, 30.0, vec3(0.88, 0.26, 0.16), 23.0);
	col += burst(p, vec2(1938.0, 690.0), 92.0, 24.0, vec3(0.93, 0.63, 0.20), 31.0);
	// the light over the crowd
	col = mix(col, vec3(0.83, 0.40, 0.15), smoothstep(620.0, 960.0, p.y) * 0.42);
	// the emblem, struck in gold
	vec2 e = (p - HEART) / 850.0 + 0.5;
	if (all(greaterThan(e, vec2(0.0))) && all(lessThan(e, vec2(1.0)))) {
		vec2 px = vec2(1.0 / 1024.0);
		float back = texture(emblem, e - vec2(-0.004, -0.008)).a;
		float m = texture(emblem, e).a;
		vec2 g = vec2(textureLod(emblem, e + vec2(px.x * 3.0, 0.0), 1.0).a - textureLod(emblem, e - vec2(px.x * 3.0, 0.0), 1.0).a,
			textureLod(emblem, e + vec2(0.0, px.y * 3.0), 1.0).a - textureLod(emblem, e - vec2(0.0, px.y * 3.0), 1.0).a);
		vec2 dark = e - vec2(0.006, 0.010);
		col = mix(col, vec3(0.012, 0.022, 0.060), texture(emblem, dark).a * 0.75 * step(0.0, dark.x));
		vec3 gold = mix(vec3(0.99, 0.80, 0.40), vec3(0.82, 0.50, 0.16), smoothstep(0.08, 0.95, e.y));
		gold += vec3(0.28, 0.22, 0.10) * smoothstep(0.05, 0.0, abs(fract(e.x * 0.7 + e.y * 0.45) - 0.42)) * 0.8;
		gold *= 1.0 + 0.55 * clamp(dot(g, vec2(0.55, 0.83)), -1.0, 1.0);
		col = mix(col, gold, m);
	}
	col += (h1(p * 1.3) - 0.5) * 0.016;
	COLOR = vec4(col, 1.0);
}
"""

func _emblem() -> Texture2D:
	var ju: Script = load("res://scripts/jubilee.gd")
	var arm: String = ju.get("ARM")
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024"><g fill="#ffffff" fill-rule="evenodd">' + \
		'<circle cx="512" cy="512" r="421" fill="none" stroke="#ffffff" stroke-width="54"/>' + arm + '<g transform="translate(1024 0) scale(-1 1)">' + arm + \
		'</g><path d="M489 403H535L512 475Z M489 663H535L512 593Z"/></g></svg>'
	var im := Image.new()
	im.load_svg_from_string(svg, 2.0)
	im.fix_alpha_edges()
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

# The crowd along the foot of it, arms and flags and hats up.
func _jubilee_crowd(c: Control) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2303
	for row in 3:
		var y0: float = [826.0, 862.0, 900.0][row]
		var s: float = [0.72, 0.92, 1.18][row]
		var col: Color = [Color("43324a"), Color("1f2444"), Color("0b1230")][row]
		var rim: Color = [Color("c9773a"), Color("a45a30"), Color("6a4238")][row]
		var x := -30.0 + 17.0 * float(row)
		while x < 2040.0:
			var h := y0 + rng.randf_range(-13.0, 13.0) * s
			_one_of_them(c, rng, Vector2(x, h), s, col, rim)
			x += rng.randf_range(34.0, 52.0) * s
	c.draw_rect(Rect2(0.0, 918.0, 2000.0, 82.0), Color("0b1230"))
	c.draw_rect(Rect2(0.0, 918.0, 2000.0, 4.0), Color("e2ac4a"))

func _one_of_them(c: Control, rng: RandomNumberGenerator, at: Vector2, s: float, col: Color, rim: Color) -> void:
	var r := 13.0 * s
	var lit := Vector2(0.0, -2.6 * s)
	var limb := func(a: Vector2, b: Vector2, w: float) -> void:
		c.draw_line(a + lit, b + lit, rim, w, true)
		c.draw_circle(b + lit, w * 0.5, rim, true, -1.0, true)
		c.draw_line(a, b, col, w, true)
		c.draw_circle(a, w * 0.5, col, true, -1.0, true)
		c.draw_circle(b, w * 0.5, col, true, -1.0, true)
	var what := rng.randf()
	for side: float in [-1.0, 1.0]:
		var sh := at + Vector2(side * 17.0 * s, 27.0 * s)
		if what < 0.62 and (side > 0.0 or what < 0.28):
			var el := sh + Vector2(side * rng.randf_range(5.0, 13.0), -rng.randf_range(20.0, 27.0)) * s
			var hd := el + Vector2(side * rng.randf_range(-7.0, 8.0), -rng.randf_range(23.0, 30.0)) * s
			limb.call(sh, el, 10.0 * s)
			limb.call(el, hd, 8.0 * s)
			c.draw_circle(hd + lit, 6.6 * s, rim, true, -1.0, true)
			c.draw_circle(hd, 6.6 * s, col, true, -1.0, true)
			if what < 0.09 and side > 0.0:
				var top := hd + Vector2(rng.randf_range(-7.0, 7.0), -72.0) * s        # a flag
				c.draw_line(hd + Vector2(0.0, 9.0) * s, top, col, 3.4 * s, true)
				var d := 1.0 if rng.randf() < 0.7 else -1.0
				var fl := PackedVector2Array()
				for q in 9:
					fl.append(top + Vector2(d * 7.4 * float(q), sin(float(q) * 0.85) * 4.4 + 0.4 * float(q)) * s)
				for q in range(8, -1, -1):
					fl.append(top + Vector2(d * 7.4 * float(q), 34.0 + sin(float(q) * 0.85 + 0.35) * 4.4 + 0.4 * float(q)) * s)
				c.draw_colored_polygon(fl, Color("c23a26") if rng.randf() < 0.5 else Color("e2ac4a"))
	# shoulders and head
	var sh2 := PackedVector2Array()
	for q in 13:
		var t := PI + PI * float(q) / 12.0
		sh2.append(at + Vector2(cos(t) * 25.0, 41.0 + sin(t) * 24.0) * s)
	sh2.append(at + Vector2(25.0 * s, 160.0))
	sh2.append(at + Vector2(-25.0 * s, 160.0))
	var up := PackedVector2Array()
	for q in sh2:
		up.append(q + lit)
	c.draw_colored_polygon(up, rim)
	c.draw_colored_polygon(sh2, col)
	c.draw_circle(at + lit, r, rim, true, -1.0, true)
	c.draw_circle(at, r, col, true, -1.0, true)
	if rng.randf() < 0.3:                                    # hats, on and in the air
		var o := at + Vector2(0.0, -r * 0.55)
		if rng.randf() < 0.35:
			o = at + Vector2(rng.randf_range(-20.0, 20.0), -rng.randf_range(96.0, 150.0)) * s
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(float(_view.size.y), float(_view.size.y)) / 1000.0)
		var tip := rng.randf_range(-0.35, 0.35)
		var hat := PackedVector2Array()
		for q: Vector2 in [Vector2(-21, 0), Vector2(21, 0), Vector2(21, -4), Vector2(12, -4), Vector2(10, -17), Vector2(-10, -17), Vector2(-12, -4), Vector2(-21, -4)]:
			hat.append(o + q.rotated(tip) * s)
		c.draw_colored_polygon(hat, col)

func _jubilee_words(c: Control) -> void:
	var fat := _font(["Impact"], 400)
	var cream := Color("f6ead0")
	var ink := Color(0.012, 0.022, 0.06, 0.7)
	for e: Array in [[Vector2(9.0, 11.0), ink], [Vector2.ZERO, cream]]:
		_type(c, "75", Vector2(1000.0, 508.0) + e[0], 552.0, fat, e[1])
		_type(c, "YEARS SINCE", Vector2(1004.0, 642.0) + e[0], 150.0, fat, e[1], 560.0)
		_type(c, "THE REVOLUTION", Vector2(1004.0, 776.0) + e[0], 150.0, fat, e[1], 890.0)
	# the day, off a calendar
	var k := float(_view.size.y) / 1000.0
	_org = Vector2(1722.0, 338.0)
	_tilt = 0.07
	c.draw_set_transform(_org * k, _tilt, Vector2(k, k))
	c.draw_rect(Rect2(-158.0, -186.0, 330.0, 392.0), Color(0.012, 0.022, 0.06, 0.6))
	c.draw_rect(Rect2(-168.0, -198.0, 330.0, 392.0), Color("d9cbaa"))
	c.draw_rect(Rect2(-168.0, -198.0, 330.0, 384.0), Color("fbf4e2"))
	c.draw_rect(Rect2(-168.0, -198.0, 330.0, 116.0), Color("c4301e"))
	for x: float in [-108.0, 102.0]:
		c.draw_circle(Vector2(x, -198.0), 15.0, Color("0b1230"), true, -1.0, true)
		c.draw_rect(Rect2(x - 6.0, -232.0, 12.0, 38.0), Color("e2ac4a"))
	_type(c, "MARCH", Vector2(-3.0, -104.0), 100.0, fat, cream, 226.0, true)
	_type(c, "23RD", Vector2(-3.0, 112.0), 200.0, fat, Color("10204e"), 290.0, true)
	_org = Vector2.ZERO
	_tilt = 0.0
	var wide := _font(["Bahnschrift"], 700, 9)
	_type(c, "LIBERTY WON  ·  LIBERTY KEPT", Vector2(1000.0, 979.0), 56.0, wide, Color("e2ac4a"), 1080.0, true)

# -------------------------------------------------------- SELECT HALLS ----

# The hall itself: a long room of walnut and black stone, lit warm down both
# sides, its floor polished to a mirror (the whole of it built again upside
# down underneath, seen through the floor), one man crossing it with his case.
const FLOOR := """shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
""" + NOISE + """
void fragment() {
	vec2 q = w.xz + 0.8 * vec2(fbm(w.xz * 0.9), fbm(w.xz * 0.9 + 9.0));
	float vein = pow(1.0 - abs(2.0 * fbm(q * 1.25) - 1.0), 26.0) + 0.5 * pow(1.0 - abs(2.0 * fbm(q * 2.7 + 5.0) - 1.0), 30.0);
	vec2 t = abs(fract(w.xz / 1.5) - 0.5) * 1.5;
	float joint = smoothstep(0.735, 0.746, max(t.x, t.y));
	float inlay = smoothstep(0.012, 0.004, abs(abs(w.x) - 2.35) - 0.028);
	vec3 col = vec3(0.010, 0.009, 0.009) + vec3(0.30, 0.25, 0.19) * clamp(vein, 0.0, 1.0) * 0.55;
	col = mix(col, vec3(0.004), joint * 0.8);
	col = mix(col, vec3(0.75, 0.48, 0.17), inlay);
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = col;
	METALLIC = inlay;
	ROUGHNESS = 0.32;
	ALPHA = mix(mix(0.40, 0.93, smoothstep(0.02, 0.5, facing)), 1.0, inlay * 0.6);
}
"""
const WALNUT := """shader_type spatial;
varying vec3 w; varying vec3 n;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
""" + NOISE + """
void fragment() {
	vec2 p = abs(n.x) > 0.5 ? w.zy : (abs(n.y) > 0.5 ? w.zx : w.xy);
	float y = abs(p.y);
	float g = fbm(vec2(p.x * 9.0 + 0.6 * fbm(vec2(p.x * 2.0, y * 0.7)), y * 0.55));
	float f = vn(vec2(p.x * 90.0, y * 3.0));
	vec3 col = mix(vec3(0.075, 0.030, 0.012), vec3(0.290, 0.130, 0.050), smoothstep(0.25, 0.75, g)) * (0.8 + 0.3 * f);
	ALBEDO = col; ROUGHNESS = 0.36; SPECULAR = 0.5;
}
"""
const WALKER := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float under = 0.0;
""" + NOISE + """
float man(vec2 p) {
	float d = length((p - vec2(0.006, 1.70)) * vec2(1.10, 0.92)) - 0.098;                      // from behind: head, coat, stride, case
	d = smin(d, limb(p, vec2(0.0, 1.60), vec2(0.0, 1.53), 0.052, 0.062), 0.03);
	float c = limb(p, vec2(-0.165, 1.425), vec2(0.165, 1.425), 0.070, 0.070);
	c = smin(c, limb(p, vec2(0.0, 1.36), vec2(0.0, 1.06), 0.185, 0.150), 0.09);
	float y = clamp((1.12 - p.y) / 0.55, 0.0, 1.0);
	float coat = max(max(abs(p.x - 0.016 * y) - (0.150 + 0.055 * y), p.y - 1.12), (0.60 + 0.02 * sin(p.x * 30.0)) - p.y);
	c = smin(c, coat, 0.05);
	d = smin(d, c, 0.03);
	float l = limb(p, vec2(-0.075, 0.70), vec2(-0.085, 0.42), 0.088, 0.066);
	l = smin(l, limb(p, vec2(-0.085, 0.42), vec2(-0.080, 0.09), 0.066, 0.050), 0.03);
	l = min(l, limb(p, vec2(-0.080, 0.045), vec2(-0.092, 0.035), 0.050, 0.044));
	d = min(d, l);
	float r = limb(p, vec2(0.080, 0.70), vec2(0.098, 0.46), 0.088, 0.066);
	r = smin(r, limb(p, vec2(0.098, 0.46), vec2(0.108, 0.20), 0.066, 0.050), 0.03);
	r = min(r, limb(p, vec2(0.108, 0.17), vec2(0.112, 0.13), 0.050, 0.046));
	d = min(d, r);
	d = smin(d, limb(p, vec2(-0.215, 1.40), vec2(-0.262, 1.13), 0.060, 0.048), 0.04);
	d = smin(d, limb(p, vec2(-0.262, 1.13), vec2(-0.240, 0.88), 0.048, 0.036), 0.02);
	d = min(d, length((p - vec2(-0.238, 0.83)) * vec2(1.2, 0.9)) - 0.040);
	d = smin(d, limb(p, vec2(0.215, 1.40), vec2(0.268, 1.13), 0.060, 0.048), 0.04);
	d = smin(d, limb(p, vec2(0.268, 1.13), vec2(0.262, 0.88), 0.048, 0.036), 0.02);
	d = min(d, length((p - vec2(0.262, 0.83)) * vec2(1.2, 0.9)) - 0.040);
	vec2 k = abs(p - vec2(0.275, 0.60)) - vec2(0.205, 0.150);
	d = min(d, length(max(k, 0.0)) + min(max(k.x, k.y), 0.0) - 0.018);
	vec2 h = abs(p - vec2(0.270, 0.785)) - vec2(0.062, 0.022);
	d = min(d, max(length(max(h, 0.0)) - 0.012, -(length(max(h + 0.012, 0.0)) - 0.004)));
	return d;
}
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 1.2, (1.0 - UV.y) * 2.0);
	float d = man(p);
	if (d > 0.0) { discard; }
	vec3 col = vec3(0.0012, 0.0009, 0.0007);
	float side = smoothstep(-0.050, 0.0, d) * smoothstep(0.06, 0.24, abs(p.x)) * smoothstep(0.1, 0.6, p.y);
	col += vec3(0.60, 0.30, 0.11) * side * 0.10;
	ALBEDO = col;
}
"""

func _hall() -> SubViewport:
	var v := SubViewport.new()
	Build.props(v, {size = SIZES["halls"] * OVER, own_world_3d = true, msaa_3d = Viewport.MSAA_4X, render_target_update_mode = SubViewport.UPDATE_ALWAYS,
		positional_shadow_atlas_size = 4096})
	var env := Environment.new()
	Build.props(env, {background_mode = Environment.BG_COLOR, background_color = Color(0.01, 0.008, 0.007), ambient_light_source = Environment.AMBIENT_SOURCE_COLOR,
		ambient_light_color = Color(1.0, 0.62, 0.34), ambient_light_energy = 0.16, tonemap_mode = Environment.TONE_MAPPER_FILMIC, tonemap_exposure = 1.0, tonemap_white = 5.0,
		ssao_enabled = true, ssao_radius = 1.2, ssao_intensity = 2.2, glow_enabled = true, glow_intensity = 0.65, glow_bloom = 0.04, glow_hdr_threshold = 1.0,
		fog_enabled = true, fog_light_color = Color(0.34, 0.19, 0.09), fog_density = 0.009})
	var we := WorldEnvironment.new()
	we.environment = env
	v.add_child(we)
	var cam := Camera3D.new()
	v.add_child(cam)
	var near := 0.1
	var tall := 2.0 * near * tan(deg_to_rad(21.0))
	cam.set_frustum(tall, Vector2(-0.165 * tall * 3.0, 0.12 * tall), near, 200.0)
	cam.position = Vector3(-0.35, 1.32, 0.0)
	for under in 2:
		var room := Node3D.new()
		v.add_child(room)
		room.scale = Vector3(1.0, -1.0 if under == 1 else 1.0, 1.0)
		_hall_side(room, under)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(9.0, 90.0)
	pm.material = _sm(FLOOR)
	fl.mesh = pm
	fl.position = Vector3(0.0, 0.0, -40.0)
	fl.layers = 1
	v.add_child(fl)
	return v

static func _sm(code: String, pars := {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in pars:
		m.set_shader_parameter(k, pars[k])
	return m

func _hall_side(room: Node3D, under: int) -> void:
	var ly := 1 << under
	var wood := _sm(WALNUT)
	var brass := Build.mat({albedo_color = Color(0.86, 0.58, 0.24), metallic = 1.0, roughness = 0.24})
	var stone := Build.mat({albedo_color = Color(0.055, 0.05, 0.048), roughness = 0.22})
	var plaster := Build.mat({albedo_color = Color(0.50, 0.42, 0.33), roughness = 0.85})
	var glow := Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(3.2, 1.95, 0.95)})
	var cove := Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(1.5, 0.86, 0.38)})
	var velvet := Build.mat({albedo_color = Color(0.040, 0.075, 0.062), roughness = 0.95})
	var add := func(mesh: Mesh, at: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.position = at
		mi.rotation = rot
		mi.layers = ly
		room.add_child(mi)
		return mi
	var box := func(size: Vector3, at: Vector3, m: Material) -> void:
		var bm := BoxMesh.new()
		bm.size = size
		add.call(bm, at, m)
	var cyl := func(r0: float, r1: float, h: float, at: Vector3, m: Material) -> void:
		var cm := CylinderMesh.new()
		Build.props(cm, {bottom_radius = r0, top_radius = r1, height = h, radial_segments = 40})
		add.call(cm, at, m)
	const W := 4.5
	const H := 6.4
	const BAY := 4.4
	for side: float in [-1.0, 1.0]:
		box.call(Vector3(0.4, H, 90.0), Vector3(side * (W + 0.2), H * 0.5, -40.0), wood)
		box.call(Vector3(0.10, 0.34, 90.0), Vector3(side * (W - 0.05), 0.17, -40.0), stone)
		box.call(Vector3(0.05, 0.035, 90.0), Vector3(side * (W - 0.03), 0.37, -40.0), brass)
		box.call(Vector3(0.40, 0.42, 90.0), Vector3(side * (W - 0.20), H - 0.62, -40.0), plaster)
		box.call(Vector3(0.44, 0.04, 90.0), Vector3(side * (W - 0.22), H - 0.86, -40.0), brass)
		box.call(Vector3(0.10, 0.07, 90.0), Vector3(side * (W - 0.32), H - 0.36, -40.0), cove)
		for k in 16:
			var z := 1.0 - BAY * float(k)
			# a pier with its brass flutes
			box.call(Vector3(0.46, H - 0.8, 0.95), Vector3(side * (W - 0.20), (H - 0.8) * 0.5, z), stone)
			for f in 5:
				box.call(Vector3(0.03, H - 1.9, 0.045), Vector3(side * (W - 0.44), (H - 1.9) * 0.5 + 0.55, z - 0.32 + 0.16 * float(f)), brass)
			box.call(Vector3(0.56, 0.16, 1.08), Vector3(side * (W - 0.22), H - 1.05, z), brass)
			box.call(Vector3(0.56, 0.22, 1.08), Vector3(side * (W - 0.22), 0.11, z), brass)
			# the panels between, framed
			var zm := z - BAY * 0.5
			for e: Array in [[Vector3(0.05, 0.05, 2.5), Vector3(0.0, 4.55, 0.0)], [Vector3(0.05, 0.05, 2.5), Vector3(0.0, 0.95, 0.0)],
					[Vector3(0.05, 3.65, 0.05), Vector3(0.0, 2.75, 1.25)], [Vector3(0.05, 3.65, 0.05), Vector3(0.0, 2.75, -1.25)]]:
				box.call(e[0], Vector3(side * (W - 0.02), 0.0, zm) + e[1], brass)
			# a lamp on each: a tall glass in a brass cup (none on the near left, where the words are)
			if side < 0.0 and k < 2:
				continue
			cyl.call(0.05, 0.10, 0.30, Vector3(side * (W - 0.20), 2.42, zm), brass)
			cyl.call(0.075, 0.115, 0.62, Vector3(side * (W - 0.20), 2.88, zm), glow)
			var l := OmniLight3D.new()
			Build.props(l, {position = Vector3(side * (W - 0.62), 2.95, zm), light_color = Color(1.0, 0.60, 0.27), light_energy = 1.5, omni_range = 6.2,
				omni_attenuation = 1.3, light_cull_mask = ly, light_specular = 0.6})
			room.add_child(l)
	# overhead: deep beams, light lying along the coffers' edges, and rings of lamps hung down the middle
	box.call(Vector3(9.4, 0.3, 90.0), Vector3(0.0, H + 0.45, -40.0), plaster)
	for k in 32:
		box.call(Vector3(9.0, 0.42, 0.34), Vector3(0.0, H + 0.10, 1.0 - BAY * 0.5 * float(k)), wood)
	for x: float in [-1.7, 1.7]:
		box.call(Vector3(0.34, 0.42, 90.0), Vector3(x, H + 0.10, -40.0), wood)
		box.call(Vector3(0.05, 0.05, 90.0), Vector3(x - 0.2 * signf(x), H + 0.24, -40.0), cove)
	for k in 7:
		var c := Vector3(0.0, 4.75, -5.6 - 8.8 * float(k))
		for e: Array in [[1.15, 0.0], [0.72, 0.42]]:
			var tm := TorusMesh.new()
			Build.props(tm, {inner_radius = float(e[0]) - 0.035, outer_radius = float(e[0]) + 0.035, rings = 64, ring_segments = 10})
			add.call(tm, c + Vector3(0.0, float(e[1]), 0.0), brass)
			for q in 20:
				var a := TAU * float(q) / 20.0
				cyl.call(0.022, 0.034, 0.17, c + Vector3(cos(a) * float(e[0]), float(e[1]) + 0.10, sin(a) * float(e[0])), glow)
		cyl.call(0.018, 0.018, 2.0, c + Vector3(0.0, 1.2, 0.0), brass)
		var l := OmniLight3D.new()
		Build.props(l, {position = c + Vector3(0.0, 0.3, 0.0), light_color = Color(1.0, 0.70, 0.40), light_energy = 1.9, omni_range = 8.5, omni_attenuation = 1.2, light_cull_mask = ly})
		room.add_child(l)
	# a runner down it, the end window with the city's night in it
	box.call(Vector3(2.5, 0.012, 84.0), Vector3(0.0, 0.006, -42.0), velvet)
	for x: float in [-1.13, 1.13]:
		box.call(Vector3(0.05, 0.014, 84.0), Vector3(x, 0.007, -42.0), brass)
	var end := QuadMesh.new()
	end.size = Vector2(9.0, 6.6)
	add.call(end, Vector3(0.0, 3.3, -66.0), _sm("""shader_type spatial;
render_mode unshaded, cull_disabled;
""" + NOISE + """
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 9.0, (1.0 - UV.y) * 6.6);
	vec3 col = mix(vec3(0.30, 0.20, 0.16), vec3(0.030, 0.050, 0.110), smoothstep(0.4, 4.6, p.y));
	for (int k = 0; k < 3; k++) {
		float s = 0.10 + 0.05 * float(k);
		vec2 id = floor(p / vec2(s * 1.7, s * 1.5) + float(k) * 3.7);
		vec2 f = fract(p / vec2(s * 1.7, s * 1.5) + float(k) * 3.7) - 0.5;
		float roof = 1.3 + 2.6 * h1(vec2(floor(id.x / 5.0), float(k)));
		float on = step(0.62, h1(id + float(k) * 7.0)) * step(p.y, roof);
		col += vec3(1.9, 1.15, 0.5) * on * smoothstep(0.40, 0.30, length(f)) * (0.35 + h1(id + 2.0)) * 0.55;
	}
	float bar = step(abs(abs(p.x) - 1.4), 0.05) + step(abs(p.y - 3.9), 0.05) + step(abs(p.x), 0.03) * step(p.y, 3.9);
	col = mix(col, vec3(0.02, 0.012, 0.006), clamp(bar + step(2.9, abs(p.x)) + step(5.3, p.y), 0.0, 1.0));
	ALBEDO = col * 1.4;
}
"""))
	# somebody's evening: a deep chair, a low table, a lamp on it (left, near)
	var hide := Build.mat({albedo_color = Color(0.115, 0.036, 0.016), roughness = 0.40})
	for e: Array in [[Vector3(-2.75, 0.0, -6.2), 0.55], [Vector3(2.95, 0.0, -9.4), -0.6]]:
		var ch := Node3D.new()
		ch.position = e[0]
		ch.rotation.y = e[1]
		room.add_child(ch)
		for q: Array in [[Vector3(0.94, 0.26, 0.86), Vector3(0.0, 0.32, 0.0)], [Vector3(0.62, 0.16, 0.66), Vector3(0.0, 0.52, 0.06)], [Vector3(0.94, 0.62, 0.20), Vector3(0.0, 0.74, -0.38)],
				[Vector3(0.19, 0.40, 0.86), Vector3(-0.40, 0.56, 0.0)], [Vector3(0.19, 0.40, 0.86), Vector3(0.40, 0.56, 0.0)]]:
			var bm := BoxMesh.new()
			bm.size = q[0]
			var mi := MeshInstance3D.new()
			Build.props(mi, {mesh = bm, material_override = hide, position = q[1], layers = ly})
			ch.add_child(mi)
		for q: Vector2 in [Vector2(-0.38, 0.34), Vector2(0.38, 0.34), Vector2(-0.38, -0.34), Vector2(0.38, -0.34)]:
			var leg := CylinderMesh.new()
			Build.props(leg, {top_radius = 0.03, bottom_radius = 0.02, height = 0.2})
			var mi := MeshInstance3D.new()
			Build.props(mi, {mesh = leg, material_override = brass, position = Vector3(q.x, 0.1, q.y), layers = ly})
			ch.add_child(mi)
	# and him
	var q2 := QuadMesh.new()
	q2.size = Vector2(1.2, 2.0)
	add.call(q2, Vector3(0.38, 1.0, -8.6), _sm(WALKER))

const HALLS := """shader_type canvas_item;
render_mode unshaded;
uniform sampler2D photo : filter_linear_mipmap;
""" + NOISE + """
void fragment() {
	vec2 p = UV * vec2(3000.0, 1000.0);
	vec3 col = texture(photo, UV).rgb;
	float g = dot(col, vec3(0.3, 0.6, 0.1));
	col = mix(vec3(g), col, 0.94);
	col = pow(max(col, vec3(0.0)), vec3(1.06)) * 1.12;
	// the left of it going down into the dark, for the words
	float s = smoothstep(1720.0, 560.0, p.x);
	col = mix(col, vec3(0.016, 0.011, 0.009) + col * 0.10, s * 0.93);
	col *= 1.0 - 0.38 * smoothstep(0.55, 1.05, length((UV - vec2(0.62, 0.5)) * vec2(1.15, 1.25)));
	// a gilt line round the whole
	vec2 e = min(p, vec2(3000.0, 1000.0) - p);
	float d = min(e.x, e.y);
	float line_ = smoothstep(2.4, 1.2, abs(d - 40.0)) + smoothstep(1.4, 0.4, abs(d - 52.0)) * 0.7;
	col = mix(col, vec3(0.86, 0.60, 0.27), clamp(line_, 0.0, 1.0) * 0.9);
	col += (h1(p * 1.9) - 0.5) * 0.012;
	COLOR = vec4(col, 1.0);
}
"""

func _halls_words(c: Control) -> void:
	var title := _font(["Perpetua Titling MT", "Felix Titling"], 700, 8)
	var small := _font(["Perpetua Titling MT", "Felix Titling"], 400, 13)
	var slope := _font(["Garamond", "Georgia"], 400, 0, true)
	var gilt := Color("ecc27c")
	var pale := Color("f5e8cf")
	# their mark: two pillars and the arch between them, in a lozenge of fine lines
	var o := Vector2(772.0, 224.0)
	for r: Array in [[100.0, 4.0], [88.0, 1.8]]:
		var z: PackedVector2Array = [o + Vector2(0, -r[0]), o + Vector2(r[0], 0), o + Vector2(0, r[0]), o + Vector2(-r[0], 0), o + Vector2(0, -r[0])]
		c.draw_polyline(z, gilt, r[1], true)
	for x: float in [-27.0, 27.0]:
		c.draw_rect(Rect2(o + Vector2(x - 6.0, -8.0), Vector2(12.0, 42.0)), gilt)
		c.draw_rect(Rect2(o + Vector2(x - 11.0, 34.0), Vector2(22.0, 5.0)), gilt)
		c.draw_rect(Rect2(o + Vector2(x - 11.0, -13.0), Vector2(22.0, 5.0)), gilt)
	c.draw_arc(o + Vector2(0.0, -14.0), 27.0, PI, TAU, 40, gilt, 7.0, true)
	c.draw_arc(o + Vector2(0.0, -14.0), 15.0, PI, TAU, 40, gilt, 2.4, true)
	# their name, struck in gilt
	_type(c, "SELECT HALLS", Vector2(776.0, 512.0), 190.0, title, Color(0.0, 0.0, 0.0, 0.6), 1160.0, true)
	_type(c, "SELECT HALLS", Vector2(772.0, 506.0), 190.0, title, gilt, 1160.0, true)
	for x: float in [-1.0, 1.0]:
		c.draw_line(Vector2(772.0 + x * 26.0, 578.0), Vector2(772.0 + x * 572.0, 578.0), gilt, 2.6, true)
	c.draw_colored_polygon(PackedVector2Array([Vector2(772, 566), Vector2(784, 578), Vector2(772, 590), Vector2(760, 578)]), gilt)
	_type(c, "Close the deal. Then close the door.", Vector2(772.0, 700.0), 104.0, slope, pale, 1110.0, true)
	_type(c, "SUITES  ·  BOARDROOMS  ·  SILENCE", Vector2(772.0, 842.0), 46.0, small, gilt, 850.0, true)
