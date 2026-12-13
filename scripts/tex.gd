extends RefCounted
# ---------------------------------------------------------------------------
# Procedural tiling surface textures, baked while a level builds.
#
# The maps are made of very large flat boxes. A StandardMaterial3D carrying a
# single albedo colour over a slab that size reads as untextured plastic no
# matter how good the lighting is, which is exactly the flat look the rooftops
# had. Each builder here bakes a matched trio - albedo, normal and roughness -
# so a surface carries course lines, panel joints, per-unit colour jitter and
# grime when you walk up to it.
#
# The base noise comes from Noise.get_seamless_image(), which runs in engine
# code and hands back pixels immediately. NoiseTexture2D is the usual route but
# it bakes on a worker thread, so its pixels are not ready when we want to
# composite them, and we need exact wrapping: these tile across 30 m walls.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")

const SIZE := 512          # texture edge in pixels (160 until 2026-11-21: blurred on a wall up close)
const BASE := 160          # the edge the builders were drawn at: their noise and bump are scaled from it
const GRIME := Color(0.085, 0.088, 0.098)

# ---- THE CACHE (2026-11-21). At 512 a trio takes a quarter to half a second
# to bake in GDScript, so each one is kept on disk (CACHE_DIR, three PNGs, made
# once) under a key of its builder, its arguments and SIZE, and the whole cache
# is thrown away whenever this file's text changes (a builder edited). In one
# session a trio still held by a material is handed out again (weakly held: no
# map keeps another's textures alive). Every builder that returns a trio opens
# with `_key` / `_hit` / `_got` and returns through `_keep`. An exported build
# (the beta exe) keeps its own, BUILD_DIR: the source and the exe share user://,
# and each threw the other's away whenever the two were played in turn.
const CACHE_DIR := "user://texcache"
const BUILD_DIR := "user://texcache_build"
const CACHE_VER := "1"     # (bump to throw the whole cache away anywhere)
static var _ready_dir := false
static var _dir := CACHE_DIR
static var _live := {}     # key -> [WeakRef albedo, normal, rough]
static var _last := {}     # the trio _hit just found, for _got

static var _recipes := {}

static func _key(name: String, args: Array) -> String:
	if not _ready_dir:
		_ready_dir = true
		# this file's text; in an export (its scripts compiled) there is none, and
		# the commit the build was made from stands in (build_stamp.gd; the patch
		# notes' top entry if it has none), so a build that updates itself throws
		# away textures an older one baked
		var txt := FileAccess.get_file_as_string("res://scripts/tex.gd")
		if txt == "":
			_dir = BUILD_DIR
			txt = str(load("res://scripts/build_stamp.gd").COMMIT)
			if txt == "":
				var n: Array = load("res://scripts/changelog.gd").NOTES[0]
				txt = "%s|%d" % [n[0], (n[2] as Array).size()]
		var src := txt.md5_text() + CACHE_VER
		DirAccess.make_dir_recursive_absolute(_dir)
		if FileAccess.get_file_as_string(_dir + "/src.txt") != src:
			for f in DirAccess.get_files_at(_dir):
				DirAccess.remove_absolute(_dir + "/" + f)
			var fa := FileAccess.open(_dir + "/src.txt", FileAccess.WRITE)
			if fa != null:
				fa.store_string(src)
	var key := ("%s|%s|%d" % [name, str(args), SIZE]).md5_text()
	_recipes[key] = name
	return key

# Whether the trio for `k` is to hand: still alive this session, or on disk.
static func _hit(k: String) -> bool:
	if _live.has(k):
		var w: Array = _live[k]
		var t := [w[0].get_ref(), w[1].get_ref(), w[2].get_ref()]
		if t[0] != null and t[1] != null and t[2] != null:
			_last = {"albedo": t[0], "normal": t[1], "rough": t[2]}
			return true
	var got := {}
	for part in ["albedo", "normal", "rough"]:
		var p: String = "%s/%s_%s.png" % [_dir, k, part.substr(0, 1)]
		if not FileAccess.file_exists(p):
			return false
		var img := Image.load_from_file(p)
		if img == null or img.is_empty():
			return false
		img.generate_mipmaps()
		got[part] = ImageTexture.create_from_image(img)
	_last = got
	_hold(k, got)
	return true

static func _got(_k: String) -> Dictionary:
	return _last

static func _hold(k: String, d: Dictionary) -> void:
	# Retain the surface family through both cold generation and PNG cache loads.
	d["albedo"].set_meta(&"recipe", _recipes.get(k, ""))
	_live[k] = [weakref(d["albedo"]), weakref(d["normal"]), weakref(d["rough"])]

# A trio just baked: written to disk (the images _pack left in "_img") and held.
static func _keep(k: String, d: Dictionary) -> Dictionary:
	var imgs: Array = d["_img"]
	d.erase("_img")
	var parts := ["a", "n", "r"]
	for i in 3:
		var im := (imgs[i] as Image).duplicate() as Image
		im.clear_mipmaps()
		im.save_png("%s/%s_%s.png" % [_dir, k, parts[i]])
	_hold(k, d)
	return d

# One seamless octave stack, flattened to one byte per pixel so the compositing
# loops below are plain array reads instead of get_pixel() calls. Drawn at BASE
# and made at SIZE: the same features, one octave finer.
static func _layer(sd: int, freq: float, octaves := 3) -> PackedByteArray:
	return _layer_n(sd, freq * float(BASE) / float(SIZE), octaves + 1, SIZE)

# Same, at an explicit resolution. The glass builders run much larger than the
# tiling surfaces: a window is a hero asset you stand and look at, and it is
# never tiled, so it gets the pixels.
static func _layer_n(sd: int, freq: float, octaves: int, size: int) -> PackedByteArray:
	var n := FastNoiseLite.new()
	Build.props(n, {
		seed = sd, noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, frequency = freq, fractal_octaves = octaves,
	})
	var img := n.get_seamless_image(size, size, false, false, 0.2)
	img.convert(Image.FORMAT_L8)
	return img.get_data()

static func _put(buf: PackedByteArray, i: int, c: Color) -> void:
	buf[i] = int(clampf(c.r, 0.0, 1.0) * 255.0)
	buf[i + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
	buf[i + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)

static func _tex(buf: PackedByteArray, size: int) -> ImageTexture:
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGB8, buf)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Cheap deterministic per-cell value, for tinting each brick or panel a little
# differently from its neighbours.
static func _hash(a: int, b: int, sd: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ (sd * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / 16777215.0

# Wrap the three byte buffers into textures. The normal map is derived from the
# same height field the albedo was shaded against, so joints that look recessed
# also light as if they are.
static func _pack(alb: PackedByteArray, hgt: PackedByteArray, rgh: PackedByteArray, bump: float) -> Dictionary:
	var ai := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGB8, alb)
	ai.generate_mipmaps()
	var ni := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGB8, hgt)
	ni.bump_map_to_normal_map(bump * float(SIZE) / float(BASE))   # (a slope per pixel is shallower the more pixels)
	ni.generate_mipmaps()
	var ri := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGB8, rgh)
	ri.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(ai),
		"normal": ImageTexture.create_from_image(ni),
		"rough": ImageTexture.create_from_image(ri),
		"_img": [ai, ni, ri],
	}

# The large-scale variation laid over every map surface (main.gd _surf and
# _tex_surf, as a multiplied detail layer on world triplanar UV2): soft blotches
# up to MACRO_DARK darker, a few metres across, so a 30 m wall of one tiling
# texture does not read as a repeat. Made once.
const MACRO_DARK := 0.22
static var _macro: ImageTexture = null
static func macro() -> ImageTexture:
	if _macro == null:
		var a := _layer_n(9001, 0.012, 3, 256)
		var b := _layer_n(9077, 0.05, 2, 256)
		var buf := PackedByteArray()
		buf.resize(256 * 256 * 3)
		for i in 256 * 256:
			var v := float(a[i]) / 255.0 * 0.75 + float(b[i]) / 255.0 * 0.25
			var g := 1.0 - MACRO_DARK * smoothstep(0.38, 0.78, v)
			_put(buf, i * 3, Color(g, g, g))
		_macro = _tex(buf, 256)
	return _macro

# One seamless data texture for all of the Catacombs. The shader places the
# actual courses in metres. Red is the broken face of the stone, green the
# fine aggregate, blue distance from the nearest fracture in the bedding.
static var _masonry: ImageTexture
static func masonry_grain() -> ImageTexture:
	if _masonry == null:
		var rock := _layer(511, 0.074, 5)
		var sand := _layer(512, 0.79, 3)
		var joints := FastNoiseLite.new()
		joints.seed = 513
		joints.noise_type = FastNoiseLite.TYPE_CELLULAR
		joints.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		joints.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
		joints.fractal_type = FastNoiseLite.FRACTAL_NONE
		joints.frequency = 0.017
		var img := joints.get_seamless_image(SIZE, SIZE, false, false, 0.18)
		img.convert(Image.FORMAT_L8)
		var fault := img.get_data()
		var data := PackedByteArray()
		data.resize(SIZE * SIZE * 3)
		for i in SIZE * SIZE:
			data[3 * i] = rock[i]
			data[3 * i + 1] = sand[i]
			data[3 * i + 2] = fault[i]
		_masonry = _tex(data, SIZE)
	return _masonry

# Courses of rectangular units with recessed joints: brick, stone coping, cinder
# block. `stagger` offsets alternate rows, so 0.5 is a running bond and 0.0 a
# stacked one. `joint` is the mortar width as a fraction of the unit.
static func blocks(sd: int, base: Color, mortar: Color, rows: int, cols: int,
		jitter := 0.14, joint := 0.08, grime := 0.35, stagger := 0.5) -> Dictionary:
	var ck := _key("blocks", [sd, base, mortar, rows, cols, jitter, joint, grime, stagger])
	if _hit(ck):
		return _got(ck)
	var grain := _layer(sd + 11, 0.10, 4)
	var soot := _layer(sd + 57, 0.016, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		var ry := v * float(rows)
		var row := int(ry)
		var fy := ry - float(row)
		var shift: float = stagger if row % 2 == 1 else 0.0
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var rx := u * float(cols) + shift
			var col := int(rx)
			var fx := rx - float(col)
			# smooth ramp out of the joint gives each unit a slight bevel
			var jx: float = clampf(minf(fx, 1.0 - fx) / joint, 0.0, 1.0)
			var jy: float = clampf(minf(fy, 1.0 - fy) / joint, 0.0, 1.0)
			var face: float = minf(jx, jy)
			face = face * face * (3.0 - 2.0 * face)

			var g := float(grain[p]) / 255.0
			var s := float(soot[p]) / 255.0
			var cj := _hash(col, row, sd) - 0.5
			var c := base * (1.0 + cj * 2.0 * jitter + (g - 0.5) * 0.24)
			c = c.lerp(mortar, 1.0 - face)
			# soot settles in blotches and packs hardest into the joints
			var dirt: float = clampf((s - 0.42) * 2.0, 0.0, 1.0) * grime
			c = c.lerp(GRIME, dirt * (0.5 + 0.5 * (1.0 - face)))

			var h := 0.28 + face * 0.60 + (g - 0.5) * 0.20 + cj * 0.12
			var r := 0.70 + (1.0 - face) * 0.18 + (g - 0.5) * 0.24 + dirt * 0.12

			alb[i] = int(clampf(c.r, 0.0, 1.0) * 255.0)
			alb[i + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
			alb[i + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 5.0))

# Precast concrete: big panels on thin recessed seams, uneven pour colour, and
# rain streaks weeping down from each horizontal joint. The streaks are what
# stop a tall facade from reading as one poster-flat rectangle.
static func panels(sd: int, base: Color, rows: int, cols: int, stain := 0.5) -> Dictionary:
	var ck := _key("panels", [sd, base, rows, cols, stain])
	if _hit(ck):
		return _got(ck)
	var grain := _layer(sd + 3, 0.13, 4)
	var blotch := _layer(sd + 29, 0.012, 2)
	var streak := _layer(sd + 91, 0.055, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		var ry := v * float(rows)
		var row := int(ry)
		var fy := ry - float(row)
		# streaks read from one slowly-changing band of the noise, so they
		# stretch down the wall instead of breaking up into blobs
		var srow := int(float(py) * 0.08) * SIZE
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var rx := u * float(cols)
			var col := int(rx)
			var fx := rx - float(col)
			var jx: float = clampf(minf(fx, 1.0 - fx) / 0.035, 0.0, 1.0)
			var jy: float = clampf(minf(fy, 1.0 - fy) / 0.045, 0.0, 1.0)
			var face: float = minf(jx, jy)
			face = face * face * (3.0 - 2.0 * face)

			var g := float(grain[p]) / 255.0
			var b := float(blotch[p]) / 255.0
			var st := float(streak[srow + px]) / 255.0
			var cj := _hash(col, row, sd) - 0.5
			var c := base * (1.0 + cj * 0.16 + (g - 0.5) * 0.22 + (b - 0.5) * 0.30)
			c = c.lerp(base * 0.62, 1.0 - face)
			# weeping: heaviest just under a seam, gone by two thirds down
			var run: float = clampf((st - 0.5) * 3.0, 0.0, 1.0) * clampf(1.0 - fy * 1.5, 0.0, 1.0)
			c = c.lerp(GRIME, run * stain)

			var h := 0.34 + face * 0.50 + (g - 0.5) * 0.22
			var r := 0.90 + (g - 0.5) * 0.12 - run * 0.14

			alb[i] = int(clampf(c.r, 0.0, 1.0) * 255.0)
			alb[i + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
			alb[i + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 3.5))

# Corrugated sheet with rust bleeding out of the valleys and broad oxidised
# patches. Used for vents, ducts, AC housings and masts.
static func ribbed(sd: int, base: Color, ribs: int, rust: Color, amount := 0.34) -> Dictionary:
	var ck := _key("ribbed", [sd, base, ribs, rust, amount])
	if _hit(ck):
		return _got(ck)
	var grain := _layer(sd + 5, 0.19, 3)
	var patch := _layer(sd + 44, 0.022, 3)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var f := u * float(ribs)
			var rib: float = absf(f - float(int(f)) - 0.5) * 2.0   # 0 crown .. 1 valley
			var crease: float = clampf((rib - 0.78) / 0.22, 0.0, 1.0)

			var g := float(grain[p]) / 255.0
			var pa := float(patch[p]) / 255.0
			var c := base * (1.0 + (g - 0.5) * 0.30 - crease * 0.35)
			var ox: float = clampf((pa - 0.46) * 2.4, 0.0, 1.0) * amount
			ox = clampf(ox + crease * amount * 0.5, 0.0, 1.0)
			c = c.lerp(rust, ox * (0.55 + 0.45 * g))

			var h := 0.20 + (1.0 - rib) * 0.62 + (g - 0.5) * 0.14
			var r := 0.30 + ox * 0.55 + (g - 0.5) * 0.22

			alb[i] = int(clampf(c.r, 0.0, 1.0) * 255.0)
			alb[i + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
			alb[i + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 4.0))

# Veined marble for altars, dais steps and rails. The veins come from banding a
# warped noise field: sample it, take the sawtooth of the result, and the places
# where the sawtooth crosses zero form thin continuous lines that wander the way
# real bedding planes do.
static func marble(sd: int, base: Color, vein: Color, dark: Color, scale := 5.0) -> Dictionary:
	var ck := _key("marble", [sd, base, vein, dark, scale])
	if _hit(ck):
		return _got(ck)
	var broad := _layer(sd + 2, 0.014, 2)
	var warp := _layer(sd + 37, 0.028, 2)
	var grain := _layer(sd + 71, 0.22, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var b := float(broad[p]) / 255.0
			var w := float(warp[p]) / 255.0
			var g := float(grain[p]) / 255.0
			var t := b * scale + (w - 0.5) * 0.85
			var saw: float = absf(t - floor(t) - 0.5) * 2.0
			var thin: float = clampf(1.0 - saw * 11.0, 0.0, 1.0)
			var wide: float = clampf(1.0 - saw * 2.6, 0.0, 1.0)
			var c := base * (0.92 + 0.16 * b + (g - 0.5) * 0.10)
			c = c.lerp(dark, wide * 0.30)
			c = c.lerp(vein, thin * 0.85)
			var h := 0.5 + (b - 0.5) * 0.3 + thin * 0.12 + (g - 0.5) * 0.10
			var r := 0.42 + (g - 0.5) * 0.16 + wide * 0.14
			alb[i] = int(clampf(c.r, 0.0, 1.0) * 255.0)
			alb[i + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
			alb[i + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 1.8))

# ==========================  HOMESTEAD SURFACES  ==========================

# Stacked round logs with pale chinking packed between them. Each course is
# shaded as a cylinder seen side-on - bright along its crown, falling off toward
# the seams - which is what makes a flat wall read as logs rather than as a
# brown board with stripes painted on. Grain runs along each log, and every
# course gets one butt joint where two logs meet end to end.
static func logs(sd: int, base: Color, chink: Color, rows: int) -> Dictionary:
	var ck := _key("logs", [sd, base, chink, rows])
	if _hit(ck):
		return _got(ck)
	var grain := _layer(sd + 3, 0.11, 3)
	var blotch := _layer(sd + 41, 0.02, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		var ry := v * float(rows)
		var row := int(ry)
		var fy := ry - float(row)
		var ny := fy * 2.0 - 1.0                     # -1 seam .. 0 crown .. 1 seam
		var depth := sqrt(maxf(0.0, 1.0 - ny * ny))   # cylinder cross-section
		var jitter := _hash(row, 7, sd) - 0.5
		var joint_u := _hash(row, 13, sd)             # where this course's logs butt together
		# grain is read from one slowly-changing band of the noise, so it streaks
		# along the log instead of blotching across it
		var grow := int(float(py) * 0.12) * SIZE
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var g := float(grain[grow + px]) / 255.0
			var b := float(blotch[p]) / 255.0
			var c: Color
			var h: float
			var r: float
			if absf(ny) > 0.84:
				# chinking: the daub packed between courses
				c = chink * (0.86 + 0.24 * g)
				h = 0.08 + 0.06 * g
				r = 0.95
			else:
				var tone := 0.40 + 0.78 * depth + jitter * 0.22 + (g - 0.5) * 0.30 + (b - 0.5) * 0.18
				c = base * tone
				h = 0.25 + depth * 0.66 + (g - 0.5) * 0.10
				r = 0.80 - depth * 0.10
				# the butt joint: a dark end-grain seam cutting across the course
				var du := absf(u - joint_u)
				du = minf(du, 1.0 - du)
				if du < 0.006:
					c = c * 0.35
					h *= 0.4
				# dry checks: thin splits running along the grain near the crown
				if absf(ny) < 0.25 and g > 0.78:
					c = c * 0.62
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 6.0))

# Sawn boards. The block builder uses one joint width for both directions, which
# is right for brick and exactly wrong for planks: long boards with fat end
# joints read as a brick wall. Here the seam between boards and the butt joint
# at a board's end are sized separately, each course is offset by its own random
# amount rather than a tidy half, grain streaks along the board, and there is a
# pair of nail heads beside every butt joint.
static func planks(sd: int, base: Color, gap: Color, rows: int, cols: int) -> Dictionary:
	var ck := _key("planks", [sd, base, gap, rows, cols])
	if _hit(ck):
		return _got(ck)
	var grain := _layer(sd + 12, 0.14, 3)
	var blotch := _layer(sd + 47, 0.02, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	var seam := 0.07                       # between boards, as a fraction of a board's width
	var butt := 0.008 * float(cols)        # at a board's end, kept thin in absolute terms
	for py in SIZE:
		var v := float(py) / float(SIZE)
		var ry := v * float(rows)
		var row := int(ry)
		var fy := ry - float(row)
		var shift := _hash(row, 3, sd)
		var grow := int(float(py) * 0.10) * SIZE
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var rx := u * float(cols) + shift
			var col := int(rx)
			var fx := rx - float(col)
			var g := float(grain[grow + px]) / 255.0
			var b := float(blotch[p]) / 255.0
			var cj := _hash(col, row, sd) - 0.5
			var ey := minf(fy, 1.0 - fy)
			var ex := minf(fx, 1.0 - fx)
			var c := base * (0.90 + cj * 0.40 + (g - 0.5) * 0.36 + (b - 0.5) * 0.14)
			var h := 0.62 + (g - 0.5) * 0.12 + cj * 0.06
			var r := 0.78 + (g - 0.5) * 0.14
			if ey < seam:
				var k := ey / seam
				c = gap.lerp(c, k * k)
				h *= 0.3 + 0.7 * k
			elif ex < butt:
				c = gap
				h *= 0.35
			elif ex < butt * 4.0 and absf(fy - 0.30) < 0.045 or ex < butt * 4.0 and absf(fy - 0.70) < 0.045:
				if ex > butt * 2.5:
					c = c * 0.45                          # nail head
					h = 0.72
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 4.5))

# An aurora curtain: fine vertical rays of light hanging from a bright lower hem,
# fading to nothing at the top and feathering out at both sides, with a slow
# fold running through it. Carries its own alpha, so the quad it sits on has no
# visible edge - the old one was a plain translucent rectangle in the sky.
static func aurora(sd: int, col: Color) -> ImageTexture:
	var ray := _layer(sd + 14, 0.09, 3)
	var fold := _layer(sd + 52, 0.02, 2)
	var buf := PackedByteArray(); buf.resize(SIZE * SIZE * 4)
	var i := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)             # 0 top .. 1 bottom
		# brightest along the lower hem, falling off steeply above it
		var body := pow(clampf(v / 0.82, 0.0, 1.0), 2.2) * smoothstep(1.0, 0.86, v)
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var fo := float(fold[py * SIZE + px]) / 255.0
			# rays: sample the noise in a thin column so it streaks vertically
			var rr := float(ray[int(float(py) * 0.06) * SIZE + px]) / 255.0
			var rays := smoothstep(0.35, 0.85, rr)
			var side := smoothstep(0.0, 0.18, u) * smoothstep(1.0, 0.82, u)
			var a := body * side * (0.35 + 0.65 * rays) * (0.6 + 0.6 * fo)
			var c := col.lerp(Color(0.85, 1.0, 0.92), clampf((v - 0.7) * 2.5, 0.0, 0.5) * rays)
			buf[i] = int(clampf(c.r, 0.0, 1.0) * 255.0)
			buf[i + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
			buf[i + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
			buf[i + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
			i += 4
	var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, buf)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Cedar shakes laid in staggered courses. Each course tucks under the butt of the
# one above, so it is shadowed and thin at its top and thick at its exposed lower
# edge: the height ramps up down every course, which is what gives a roof its
# stepped profile when the light rakes across it.
static func shingles(sd: int, base: Color, rows: int, cols: int) -> Dictionary:
	var ck := _key("shingles", [sd, base, rows, cols])
	if _hit(ck):
		return _got(ck)
	var grain := _layer(sd + 5, 0.16, 3)
	var weather := _layer(sd + 33, 0.018, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		var ry := v * float(rows)
		var row := int(ry)
		var fy := ry - float(row)
		var shift: float = 0.5 if row % 2 == 1 else 0.0
		var grow := int(float(py) * 0.5) * SIZE
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var rx := u * float(cols) + shift
			var col := int(rx)
			var fx := rx - float(col)
			var g := float(grain[grow + px]) / 255.0
			var w := float(weather[p]) / 255.0
			var cj := _hash(col, row, sd) - 0.5
			# each shake a slightly different width and tone
			var gap: float = minf(fx, 1.0 - fx)
			var c := base * (0.86 + cj * 0.34 + (g - 0.5) * 0.26)
			# silvered where the weather has got at it
			c = c.lerp(Color(0.40, 0.40, 0.42), clampf((w - 0.45) * 1.6, 0.0, 0.55))
			# shadow thrown by the butt of the course above
			c = c * (0.55 + 0.45 * smoothstep(0.0, 0.34, fy))
			var h := 0.15 + 0.75 * fy + (g - 0.5) * 0.08
			if gap < 0.035:
				c = c * 0.30
				h *= 0.3
			var r := 0.86 + (g - 0.5) * 0.10
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 7.0))

# Fieldstone: rounded river rock bedded in mortar. Built from a wrapped cellular
# pattern - every pixel belongs to its nearest scattered seed point, and the gap
# between the nearest and second-nearest seed is what draws the joints - so the
# stones are irregular and every one is a different size, like real rubble work.
static func fieldstone(sd: int, base: Color, mortar: Color, cells: int) -> Dictionary:
	var ck := _key("fieldstone", [sd, base, mortar, cells])
	if _hit(ck):
		return _got(ck)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var fx := PackedFloat32Array(); fx.resize(cells * cells)
	var fy := PackedFloat32Array(); fy.resize(cells * cells)
	var tone := PackedFloat32Array(); tone.resize(cells * cells)
	var tint := PackedFloat32Array(); tint.resize(cells * cells)
	for k in cells * cells:
		fx[k] = rng.randf_range(0.18, 0.82)
		fy[k] = rng.randf_range(0.18, 0.82)
		tone[k] = rng.randf_range(0.72, 1.24)
		tint[k] = rng.randf_range(-1.0, 1.0)
	var grain := _layer(sd + 9, 0.24, 3)
	var lichen := _layer(sd + 51, 0.05, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var gy := float(py) / float(SIZE) * float(cells)
		var cy := int(gy)
		for px in SIZE:
			var gx := float(px) / float(SIZE) * float(cells)
			var cx := int(gx)
			var d1 := 99.0
			var d2 := 99.0
			var owner := 0
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var nx := cx + ox
					var ny := cy + oy
					var wx := posmod(nx, cells)
					var wy := posmod(ny, cells)
					var k := wy * cells + wx
					var sx := float(nx) + fx[k] - gx
					var sy := float(ny) + fy[k] - gy
					var d := sx * sx + sy * sy
					if d < d1:
						d2 = d1
						d1 = d
						owner = k
					elif d < d2:
						d2 = d
			var edge := sqrt(d2) - sqrt(d1)             # 0 on a joint, grows inward
			var g := float(grain[p]) / 255.0
			var l := float(lichen[p]) / 255.0
			var face := smoothstep(0.04, 0.22, edge)
			var c := base * (tone[owner] + (g - 0.5) * 0.30)
			c = Color(c.r * (1.0 + tint[owner] * 0.06), c.g, c.b * (1.0 - tint[owner] * 0.06))
			c = c.lerp(mortar * (0.85 + 0.3 * g), 1.0 - face)
			# a crust of frost and lichen in the crevices
			c = c.lerp(Color(0.62, 0.66, 0.70), clampf((l - 0.55) * 2.0, 0.0, 0.40) * (1.0 - face * 0.6))
			var h := face * 0.78 + (g - 0.5) * 0.14 + (tone[owner] - 1.0) * 0.2
			var r := 0.78 + (1.0 - face) * 0.16 + (g - 0.5) * 0.12
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 5.5))

# Windblown snow: broad soft drifts, cold blue settling into the hollows, fine
# ripples raked across it by the wind, and a scatter of glinting crystals. The
# ripples live mostly in the normal map; the albedo stays close to white, since
# snow that is visibly patterned just looks dirty.
static func snowfield(sd: int, base: Color, hollow: Color) -> Dictionary:
	var ck := _key("snowfield", [sd, base, hollow])
	if _hit(ck):
		return _got(ck)
	var drift := _layer(sd + 2, 0.012, 3)
	var warp := _layer(sd + 19, 0.035, 2)
	var fine := _layer(sd + 71, 0.36, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var d := float(drift[p]) / 255.0
			var w := float(warp[p]) / 255.0
			var f := float(fine[p]) / 255.0
			# ripples: a wave raked across the snow and bent by the warp so the
			# lines wander instead of reading as corduroy. Whole cycles in both
			# u and v keep it seamless across the tile edge.
			var phase := (u * 5.0 + v * 6.0) * TAU + (w - 0.5) * 5.0
			var ripple := sin(phase) * 0.5 + 0.5
			var c := base.lerp(hollow, clampf((0.55 - d) * 1.4, 0.0, 0.45))
			c = c * (0.94 + 0.08 * f)
			var sparkle := f > 0.90
			if sparkle:
				c = c * 1.12
			var h := d * 0.62 + ripple * 0.16 + (f - 0.5) * 0.06
			var r := 0.24 if sparkle else 0.82 + (f - 0.5) * 0.10
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 2.4))

# Pine bark: deep vertical furrows that meander, broken into plates, with frost
# caught in the grooves. Furrows run along v so they stand upright on a trunk.
static func bark(sd: int, base: Color, furrows: int) -> Dictionary:
	var ck := _key("bark", [sd, base, furrows])
	if _hit(ck):
		return _got(ck)
	var warp := _layer(sd + 4, 0.05, 2)
	var grain := _layer(sd + 27, 0.20, 3)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var u := float(px) / float(SIZE)
			# warp read from a narrow column of the noise, so it drifts as the furrow
			# climbs the trunk but stays coherent across the width of one furrow
			var w := float(warp[py * SIZE + int(float(px) * 0.08)]) / 255.0
			var g := float(grain[p]) / 255.0
			var ridge := absf(sin((u * float(furrows) + (w - 0.5) * 0.45) * PI))
			var plate := smoothstep(0.14, 0.55, ridge)
			var c := base * (0.38 + 0.82 * plate + (g - 0.5) * 0.24)
			c = c.lerp(Color(0.70, 0.74, 0.80), clampf((0.10 - ridge) * 4.0, 0.0, 0.25))
			var h := plate * 0.82 + (g - 0.5) * 0.16
			var r := 0.92 - plate * 0.08
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 6.5))

# Pine foliage: a dense mat of needles in several greens, with snow sitting in
# clumps on top. Reads as a bough from a few metres and as texture from far off.
static func needles(sd: int, base: Color, snow: float) -> Dictionary:
	var ck := _key("needles", [sd, base, snow])
	if _hit(ck):
		return _got(ck)
	var fine := _layer(sd + 6, 0.55, 2)
	var mid := _layer(sd + 38, 0.12, 3)
	var clump := _layer(sd + 66, 0.035, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var f := float(fine[p]) / 255.0
			var m := float(mid[p]) / 255.0
			var cl := float(clump[p]) / 255.0
			var c := base * (0.55 + 0.70 * f * m + (m - 0.5) * 0.25)
			var cover := clampf((cl - (1.0 - snow)) * 3.2, 0.0, 1.0) * smoothstep(0.35, 0.7, m)
			c = c.lerp(Color(0.86, 0.89, 0.94) * (0.92 + 0.12 * f), cover)
			var h := f * 0.5 + m * 0.3 + cover * 0.2
			var r := 0.90 - cover * 0.05
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 4.0))

# Pond ice: dark clear depths with frost feathering in from patches, and pale
# fracture lines. Glossy where it is clear, matte where it has frosted over.
static func ice(sd: int, clear: Color, frost: Color) -> Dictionary:
	var ck := _key("ice", [sd, clear, frost])
	if _hit(ck):
		return _got(ck)
	var patch := _layer(sd + 8, 0.02, 3)
	var feather := _layer(sd + 44, 0.22, 3)
	var crackw := _layer(sd + 90, 0.05, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var pa := float(patch[p]) / 255.0
			var fe := float(feather[p]) / 255.0
			var cw := float(crackw[p]) / 255.0
			var fr := clampf((pa - 0.42) * 2.4 + (fe - 0.5) * 0.6, 0.0, 1.0)
			var c := clear.lerp(frost, fr)
			var saw := absf(cw * 7.0 - floor(cw * 7.0) - 0.5) * 2.0
			var crack := saw > 0.94
			if crack:
				c = c.lerp(Color(0.92, 0.96, 1.0), 0.7)
			var h := fr * 0.4 + (0.3 if crack else 0.0)
			var r := lerpf(0.06, 0.62, fr)
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 2.0))

# ===========================  CHARACTER SURFACES  ==========================
# Materials for the enemy rig. These are baked NEUTRAL - luminance around 0.9,
# no hue - because the bot tints them through albedo_color, and that tint is
# also how it flashes white on a hit, glows orange while burning, pulses red
# under a drummer's buff and greys out as a corpse. Baking the colour into the
# texture would break every one of those. Roughness maps are baked around 1.0
# for the same reason: the material's roughness value is the base, the map is
# the variation.

# Shared greyscale dyes for the specialists. Flecks cut through the enamel,
# while the reverse diagonal of every other stripe makes a herringbone twill.
static func uniform(sd: int, enamel := false) -> Dictionary:
	var ck := _key("uniform", [sd, enamel])
	if _hit(ck):
		return _got(ck)
	var cloud := _layer(sd, 0.023, 3)
	var scuff := _layer(sd + 11, 0.115, 3)
	var grain := _layer(sd + 76, 0.63, 2)
	var alb := PackedByteArray()
	var hgt := PackedByteArray()
	var rgh := PackedByteArray()
	alb.resize(SIZE * SIZE * 3)
	hgt.resize(alb.size())
	rgh.resize(alb.size())
	var p := 0
	for y in SIZE:
		for x in SIZE:
			var a := float(cloud[p]) / 255.0
			var b := float(scuff[p]) / 255.0
			var g := float(grain[p]) / 255.0 - 0.5
			var h: float
			var r: float
			var c: Color
			if enamel:
				var chip := smoothstep(0.661, 0.729, b + g * 0.24 + (a - 0.5) * 0.35)
				var edge := 4.0 * chip * (1.0 - chip)
				var scratch := smoothstep(0.66, 0.77, float(scuff[((y * 5 + x / 8) % SIZE) * SIZE + x / 8]) / 255.0 + g * 0.16)
				var v := 0.59 + 0.41 * a + 0.13 * b + 0.15 * g - edge * 0.35
				c = Color(v, v, v).lerp(Color(0.99, 0.91, 0.78), chip)
				h = 0.58 - chip * 0.19 + edge * 0.06 + b * 0.035 - scratch * 0.09
				r = 0.47 + a * 0.44 + g * 0.23 - chip * 0.22
			else:
				var warp := 1.0 if (y + absi((x % 32) - 16)) % 8 < 4 else 0.0
				var fold := smoothstep(0.34, 0.72, a + (b - 0.5) * 0.47)
				var dirt := smoothstep(0.5, 0.73, b + g * 0.17)
				var v := 0.59 + fold * 0.32 + 0.086 * warp + g * 0.21
				c = Color(v, v, v).lerp(Color(0.49, 0.421, 0.342), 0.59 * dirt)
				h = 0.34 + 0.21 * fold + 0.047 * warp + g * 0.06 + b * 0.16
				r = 0.95 - dirt * 0.24 - warp * 0.054
			_put(alb, p * 3, c)
			_put(hgt, p * 3, Color(h, h, h))
			_put(rgh, p * 3, Color(r, r, r))
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 1.06))


# Twill: two diagonal thread directions crossing into a fine diamond weave, with
# soft fold shading over it and a scatter of darker stains. Fatigues.
static func cloth(sd: int) -> Dictionary:
	var ck := _key("cloth", [sd])
	if _hit(ck):
		return _got(ck)
	var fold := _layer(sd + 3, 0.028, 3)
	var stain := _layer(sd + 41, 0.012, 2)
	var fuzz := _layer(sd + 77, 0.5, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var f := float(fold[p]) / 255.0
			var s := float(stain[p]) / 255.0
			var z := float(fuzz[p]) / 255.0
			# 40 threads per tile in each diagonal: fine enough to read as weave
			# up close and average out to a matte from a few metres
			var wa := sin((u + v) * 40.0 * TAU) * 0.5 + 0.5
			var wb := sin((u - v) * 40.0 * TAU) * 0.5 + 0.5
			var weave := (wa * wb) * 0.5 + maxf(wa, wb) * 0.5
			var lum := 0.86 + weave * 0.14 + (f - 0.5) * 0.20 + (z - 0.5) * 0.06
			lum -= clampf((s - 0.6) * 1.8, 0.0, 0.16)          # sweat and grime
			var c := Color(lum, lum, lum)
			var h := 0.5 + (weave - 0.5) * 0.30 + (f - 0.5) * 0.6
			var r := 0.94 + (weave - 0.5) * 0.10 - clampf((s - 0.6) * 1.8, 0.0, 0.16) * 0.5
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 2.2))

# Two weights of the garrison's ripstop. A broken three-colour print with
# flecks of faded cloth on the sleeves and trousers, undyed duck on the pack.
# Both take their overall colour from bot.gd, including the body flash.
static func camo(sd: int, printed := true) -> Dictionary:
	var ck := _key("camo", [sd, printed])
	if _hit(ck):
		return _got(ck)
	var fold := _layer(sd + 3, 0.028, 3)
	var stain := _layer(sd + 41, 0.012, 2)
	var fuzz := _layer(sd + 77, 0.53, 2)
	var blot := _layer(sd + 101, 0.022, 4)
	var spot := _layer(sd + 131, 0.047, 4)
	var wear := _layer(sd + 151, 0.14, 3)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var pitch := 16 if printed else 32
	var p := 0
	for y in SIZE:
		for x in SIZE:
			var f := float(fold[p]) / 255.0
			var s := float(stain[p]) / 255.0
			var z := float(fuzz[p]) / 255.0 - 0.5
			var chip := float(wear[p]) / 255.0
			var thread := sin((x + y * 2) * TAU / 6.4) * sin(y * TAU / 4.0)
			var check := 1.0 if x % pitch == 0 or y % pitch == 0 else 0.0
			var crease := 1.0 - smoothstep(0.0, 0.115, absf(f - 0.5))
			var dirt := smoothstep(0.53, 0.88, s + z * 0.18)
			var dry := smoothstep(0.7, 0.89, chip + z * 0.28)
			var c := Color(0.89, 0.87, 0.81)
			if printed:
				var b := smoothstep(0.45, 0.487, blot[p] / 255.0 + (chip - 0.5) * 0.19)
				var d := smoothstep(0.575, 0.61, spot[p] / 255.0 + (chip - 0.5) * 0.23)
				c = Color(0.99, 0.94, 0.79).lerp(Color(0.62, 0.72, 0.62), b)
				c = c.lerp(Color(0.38, 0.39, 0.34), d)
				c = c.lerp(Color(0.84, 0.68, 0.5), dry * 0.85)
			var light := 0.97 + z * 0.19 + thread * 0.045 + check * 0.059 - dirt * 0.24
			light += (f - 0.5) * 0.18 - 0.115 * crease + dry * 0.13
			_put(alb, 3 * p, c * light)
			var h := 0.5 + f * 0.26 - crease * 0.15 + thread * 0.035 + check * 0.054 + z * 0.075
			var r := 0.91 + check * 0.06 - dirt * 0.2 + z * 0.09
			_put(hgt, 3 * p, Color(h, h, h))
			_put(rgh, 3 * p, Color(r, r, r))
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 1.25))

# Plaster, old and burnt (2026-11-26, the Homestead's estate house): a mottled
# lime skin with hairline cracks, patches flaked off to the darker coat under
# it, and soot drifted over it all as `soot` (0 a smoked room, 1 burnt black
# with only the flakes and the cracks showing).
static func plaster(sd: int, base: Color, soot: float) -> Dictionary:
	var ck := _key("plaster", [sd, base, soot])
	if _hit(ck):
		return _got(ck)
	var mottle := _layer(sd + 5, 0.03, 3)
	var flake := _layer(sd + 29, 0.1, 2)
	var crack := _layer(sd + 61, 0.045, 2)
	var smoke := _layer(sd + 83, 0.014, 3)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var black := Color(0.05, 0.045, 0.04)
	var i := 0
	for p in SIZE * SIZE:
		var m := float(mottle[p]) / 255.0
		var fl := smoothstep(0.7, 0.73, float(flake[p]) / 255.0)
		var cr := 1.0 - smoothstep(0.006, 0.02, absf(float(crack[p]) / 255.0 - 0.5))
		var sm := clampf(soot * (0.88 + (float(smoke[p]) / 255.0 - 0.5) * 0.55), 0.0, 1.0)   # (an even darkening: in blotches it read as camouflage)
		var c := base * (0.92 + (m - 0.5) * 0.14)
		c = c.lerp(base * 0.62, fl)                                  # the coat under the flaked skin
		c = c.lerp(black, sm * (1.0 - fl * 0.35))
		c = c.darkened(cr * 0.45)
		_put(alb, i, c)
		var hb := int(clampf(0.55 + (m - 0.5) * 0.18 - fl * 0.2 - cr * 0.35, 0.0, 1.0) * 255.0)
		hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
		var rb := int(clampf(0.93 + fl * 0.04 - sm * 0.05, 0.0, 1.0) * 255.0)
		rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
		i += 3
	return _keep(ck, _pack(alb, hgt, rgh, 1.6))

# Charred timber: the alligator crazing of wood burnt deep, blocks of charcoal
# split by black cracks across and along the grain, each block's face bulging a
# little and catching the light in a dull silver (smoother there).
static func charwood(sd: int) -> Dictionary:
	var ck := _key("charwood", [sd])
	if _hit(ck):
		return _got(ck)
	const COLS := 7
	const ROWS := 16
	var grain := _layer(sd + 7, 0.08, 3)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var cu := u * float(COLS)
			var col := int(cu) % COLS
			var cv := v * float(ROWS) + _hash(col, 0, sd) * 3.0          # (each column's cracks staggered)
			var row := int(floor(cv)) % ROWS
			var fx: float = cu - floor(cu)
			var fy: float = cv - floor(cv)
			var d := minf(minf(fx, 1.0 - fx), minf(fy, 1.0 - fy) * 0.6)
			var split := 1.0 - smoothstep(0.015, 0.07, d)
			var bulge := smoothstep(0.0, 0.3, d)
			var g := float(grain[p]) / 255.0
			var h := _hash(col, row, sd + 1)
			var lum := 0.07 + bulge * 0.055 + (g - 0.5) * 0.04 + h * 0.03
			lum *= 1.0 - split * 0.75
			_put(alb, i, Color(lum, lum * 0.97, lum * 0.94))
			var hb := int(clampf(0.35 + bulge * 0.5 - split * 0.3 + (g - 0.5) * 0.08, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(0.96 - bulge * 0.3 + split * 0.04, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 3.0))

# Hard polymer and painted steel: a near-flat surface with a fine orange-peel
# grain, chipped specks, and long thin scratches that catch the light. Armour
# plates, helmets, pouches' hardware.
static func plate(sd: int) -> Dictionary:
	var ck := _key("plate", [sd])
	if _hit(ck):
		return _got(ck)
	var grain := _layer(sd + 5, 0.30, 2)
	var wear := _layer(sd + 29, 0.018, 3)
	var scr := _layer(sd + 61, 0.09, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		# scratches: a row of the noise sampled along a slowly drifting band so
		# they streak in one direction like the plate was dragged over rock
		var srow := int(float(py) * 0.05) * SIZE
		for px in SIZE:
			var g := float(grain[p]) / 255.0
			var w := float(wear[p]) / 255.0
			var sc := float(scr[srow + px]) / 255.0
			var lum := 0.86 + (g - 0.5) * 0.08 + (w - 0.5) * 0.14
			var h := 0.5 + (g - 0.5) * 0.10
			var r := 0.96 + (g - 0.5) * 0.06
			var scratch := sc > 0.83 and absf(sin(v * 90.0 * TAU + sc * 30.0)) > 0.75
			if scratch:
				lum += 0.18                                       # bare metal showing
				h += 0.10
				r -= 0.28
			elif g > 0.93:
				lum -= 0.22                                       # a chip
				h -= 0.20
			# worn bright along the broad high spots of the wear map
			lum += clampf((w - 0.68) * 1.2, 0.0, 0.10)
			r -= clampf((w - 0.68) * 1.2, 0.0, 0.10) * 0.6
			var c := Color(lum, lum, lum)
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 1.6))

# Steel left out for years (2026-12-09: the Stronghold's leftovers were one flat
# orange): its last paint, faded and chalky, flaking off in patches (`bare`, 0 to
# 1, how much has gone) over rust mottled from near black to orange and pitted,
# a dark lifted rim where the paint breaks, and rust run down through what paint
# is left in thin streaks (a noise along x only, so they run straight down).
static func rusted(sd: int, paint: Color, bare := 0.5) -> Dictionary:
	var ck := _key("rusted", [sd, paint, bare])
	if _hit(ck):
		return _got(ck)
	var grain := _layer(sd + 5, 0.34, 2)
	var blot := _layer(sd + 23, 0.028, 4)
	var mott := _layer(sd + 41, 0.09, 3)
	var fine := _layer(sd + 71, 0.55, 1)
	var run := _layer(sd + 83, 0.04, 2)
	var dark := Color(0.11, 0.065, 0.045)
	var orange := Color(0.32, 0.165, 0.075)
	var brown := Color(0.2, 0.11, 0.06)
	var cut := lerpf(0.66, 0.30, bare)           # the blot level past which the paint has gone
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var g := float(grain[p]) / 255.0
			var m := float(mott[p]) / 255.0
			var bl := float(blot[p]) / 255.0 + (g - 0.5) * 0.07
			var t := clampf((bl - cut) / 0.045, 0.0, 1.0)            # 0 paint .. 1 rust
			t = maxf(t, clampf((g - lerpf(0.97, 0.86, bare)) * 20.0, 0.0, 1.0) * clampf((bl - cut + 0.16) * 8.0, 0.0, 1.0))   # chips, near the patches
			var halo := clampf((bl - cut + 0.07) / 0.07, 0.0, 1.0) * (1.0 - t)   # the paint bubbled brown round a patch
			var rim := 1.0 - absf(t - 0.5) * 2.0
			var rust := dark.lerp(orange, clampf(m * 1.4 - 0.25, 0.0, 1.0)) * (0.82 + (g - 0.5) * 0.4)
			var col := float(fine[px]) / 255.0
			var streak := clampf((col - 0.6) * 4.0, 0.0, 1.0) * clampf((float(run[p]) / 255.0 - 0.42) * 3.0, 0.0, 1.0)
			var pc := paint * (0.9 + (g - 0.5) * 0.14 + (m - 0.5) * 0.16)
			pc = pc.lerp(Color(0.3, 0.15, 0.07), streak * 0.6)
			pc = pc.lerp(brown, halo * 0.45)
			var c := pc.lerp(rust, t) * (1.0 - rim * 0.3)
			var h := lerpf(0.62, 0.42, t) + (g - 0.5) * lerpf(0.04, 0.18, t) + rim * 0.05
			var r := lerpf(0.6, 0.95, t) + (g - 0.5) * 0.08 + streak * 0.1
			if t > 0.5 and g < 0.12:
				c *= 0.6                                              # a pit
				h -= 0.14
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 2.4))

# Skin: soft mottling in two scales, a fine pore stipple, and a slight warm-cool
# tint drift so a face is not one flat colour under the ember eyes.
static func skin(sd: int) -> Dictionary:
	var ck := _key("skin", [sd])
	if _hit(ck):
		return _got(ck)
	var mottle := _layer(sd + 2, 0.06, 2)
	var blotch := _layer(sd + 33, 0.02, 2)
	var pore := _layer(sd + 88, 0.6, 1)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var m := float(mottle[p]) / 255.0
			var b := float(blotch[p]) / 255.0
			var q := float(pore[p]) / 255.0
			var lum := 0.86 + (m - 0.5) * 0.14 + (b - 0.5) * 0.10 + (q - 0.5) * 0.05
			# blotches run a touch redder, hollows a touch greyer
			var c := Color(lum * (1.0 + (b - 0.5) * 0.10), lum, lum * (1.0 - (b - 0.5) * 0.08))
			var h := 0.5 + (m - 0.5) * 0.12 + (q - 0.5) * 0.14
			var r := 0.92 + (q - 0.5) * 0.10 - (b - 0.5) * 0.10
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 1.2))

# Leather and webbing: a pebbled grain with long creases folded through it and
# darkening along the creases. Straps, holsters, gloves, boots.
static func leather(sd: int) -> Dictionary:
	var ck := _key("leather", [sd])
	if _hit(ck):
		return _got(ck)
	var pebble := _layer(sd + 7, 0.35, 2)
	var crease := _layer(sd + 44, 0.04, 3)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var pb := float(pebble[p]) / 255.0
			var cr := float(crease[p]) / 255.0
			var saw: float = absf(cr * 5.0 - floor(cr * 5.0) - 0.5) * 2.0
			var line: float = clampf(1.0 - saw * 9.0, 0.0, 1.0)     # thin creases
			var lum := 0.84 + (pb - 0.5) * 0.14 + (cr - 0.5) * 0.10 - line * 0.28
			var h := 0.5 + (pb - 0.5) * 0.22 - line * 0.30
			var r := 0.90 + (pb - 0.5) * 0.14 + line * 0.06
			var c := Color(lum, lum, lum)
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 2.6))

# Gunmetal: brushed in one direction, with a few bright scratches across the
# grain and dull patches where the finish has worn. The roughness map is what
# does the work here - broken-up speculars are what make metal read as metal.
static func gunmetal(sd: int) -> Dictionary:
	var ck := _key("gunmetal", [sd])
	if _hit(ck):
		return _got(ck)
	var brush := _layer(sd + 9, 0.7, 1)
	var worn := _layer(sd + 37, 0.025, 2)
	var scr := _layer(sd + 71, 0.12, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var brow := int(float(py) * 0.02) * SIZE       # brushing streaks along u
		for px in SIZE:
			var b := float(brush[brow + px]) / 255.0
			var w := float(worn[p]) / 255.0
			var s := float(scr[p]) / 255.0
			var lum := 0.84 + (b - 0.5) * 0.10 + (w - 0.5) * 0.12
			var r := 0.92 + (b - 0.5) * 0.24 + clampf((w - 0.6) * 1.5, 0.0, 0.25)
			var h := 0.5 + (b - 0.5) * 0.06
			if s > 0.90:
				lum += 0.20
				r -= 0.30
			var c := Color(lum, lum, lum)
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 1.0))

# A soft round blob with alpha falling off to nothing at the rim: the contact
# shadow under each enemy. The rigs cast no real shadows (too costly at
# density), and without something dark under the boots they hover.
static func blob(size := 64) -> ImageTexture:
	var buf := PackedByteArray(); buf.resize(size * size * 4)
	var i := 0
	for py in size:
		var dy := (float(py) + 0.5) / float(size) - 0.5
		for px in size:
			var dx := (float(px) + 0.5) / float(size) - 0.5
			var r := sqrt(dx * dx + dy * dy) * 2.0
			var a := 1.0 - smoothstep(0.35, 1.0, r)
			buf[i] = 0; buf[i + 1] = 0; buf[i + 2] = 0
			buf[i + 3] = int(clampf(a * a, 0.0, 1.0) * 255.0)
			i += 4
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, buf)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# A four-point star with a bright core and soft rays, alpha-carrying, for muzzle
# flashes. One texture, rolled to a random angle each shot.
static func flash(size := 64) -> ImageTexture:
	var buf := PackedByteArray(); buf.resize(size * size * 4)
	var i := 0
	for py in size:
		var dy := (float(py) + 0.5) / float(size) - 0.5
		for px in size:
			var dx := (float(px) + 0.5) / float(size) - 0.5
			var r := sqrt(dx * dx + dy * dy) * 2.0
			var ang := atan2(dy, dx)
			var star := pow(absf(cos(ang * 2.0)), 6.0)          # four spikes
			var core := 1.0 - smoothstep(0.0, 0.30, r)
			var rays := (1.0 - smoothstep(0.1, 1.0, r)) * star
			var a := clampf(core + rays * 0.9, 0.0, 1.0)
			var c := Color(1.0, 0.92, 0.70).lerp(Color(1.0, 0.55, 0.15), clampf(r * 1.4, 0.0, 1.0))
			buf[i] = int(c.r * 255.0); buf[i + 1] = int(c.g * 255.0); buf[i + 2] = int(c.b * 255.0)
			buf[i + 3] = int(a * 255.0)
			i += 4
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, buf)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ===========================  STAINED GLASS  ===============================
# Real leaded glass is not a grid of coloured squares. It is a stone frame with
# mullions dividing the opening into lights, cusped tracery filling the arched
# head, and inside each light a stack of panels whose figures sit in medallions
# against a pale grisaille quarry ground. Laying all of that out is what makes a
# window a window instead of a colour swatch.
#
# Everything below works in WIDTH UNITS: x runs 0..1 across the pane and y runs
# 0..(height/width), so a circle in these coordinates is a circle on the wall no
# matter how tall and narrow the pane is. Skipping that step is how you end up
# with medallions shaped like eggs.
#
# Each builder returns one texture, which does double duty as the face of the
# pane and as the projector on the spotlight behind it - so the pattern thrown
# across the floor is the window itself.

const LEAD := Color(0.022, 0.021, 0.020)        # the cames between pieces
const STONEWORK := Color(0.040, 0.038, 0.036)   # mullions and tracery, backlit
const FLESH := Color(0.97, 0.82, 0.64)
const GOLD := Color(1.00, 0.82, 0.30)
const GRISAILLE := Color(0.74, 0.81, 0.72)

# Two-centred pointed arch of unit span, springing line at ay = 0.
static func _in_arch(ax: float, ay: float) -> bool:
	if ay < 0.0:
		return false
	return (ax - 1.0) * (ax - 1.0) + ay * ay <= 1.0 and ax * ax + ay * ay <= 1.0

# Cusped edge: the boundary of an opening waves in `k` times by `depth`. Real
# tracery cusping is shallow - overdo it and the light reads as a cartoon star
# instead of a circle with stone teeth biting into it.
static func _cusp(rl: float, phi: float, k: int, depth := 0.07) -> bool:
	return rl < (1.0 - depth) + depth * cos(float(k) * phi)

# A standing saint in a medallion: halo, head, shoulders, and a robe falling to
# a wide hem, with a lighter fold down the centre. Coordinates 0..1, y downward.
static func _figure(fx: float, fy: float, robe: Color, skin_on: bool, out: Array) -> bool:
	var cx := fx - 0.5
	var hd := sqrt(cx * cx + (fy - 0.30) * (fy - 0.30))
	if hd < 0.165 and hd > 0.120:
		out[0] = GOLD
		return true
	if hd < 0.088:
		out[0] = FLESH if skin_on else robe * 1.4
		return true
	if fy > 0.38 and fy < 0.95:
		var t := (fy - 0.38) / 0.57
		var hw := 0.10 + 0.16 * t * t
		if absf(cx) < hw:
			out[0] = robe * 1.28 if absf(cx) < hw * 0.30 else robe
			return true
	return false

# Grisaille: the pale diamond quarry ground a figure sits against. Returns the
# distance to the nearest came, so the caller can draw the lead lines.
static func _quarry(px: float, py: float, n: float) -> float:
	var a := (px + py) * n
	var b := (px - py) * n
	a -= floor(a)
	b -= floor(b)
	return minf(minf(a, 1.0 - a), minf(b, 1.0 - b))

# Glass is never flat: pull the tone around with streaky noise and let a little
# of the light behind it blow out the thinner pieces.
static func _glassy(c: Color, g: float, st: float) -> Color:
	# The lift matters: glass is backlit, so even the deepest pot-metal blue
	# still glows. Without it the dark half of a palette reads as solid black
	# against the wall and half the window disappears.
	return c * (0.84 + 0.40 * st + 0.10 * g) + Color(0.026, 0.026, 0.034)

# A tall traceried window: pointed head with a foiled wheel over `lights`
# lights, each light a stack of `tiers` figure panels. `aspect` is the pane's
# width divided by its height.
static func stained(sd: int, palette: Array, size := 288, aspect := 0.44,
		lights := 2, tiers := 3) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var grain := _layer_n(sd + 19, 0.30, 2, size)
	var streak := _layer_n(sd + 61, 0.06, 3, size)
	var np := lights * tiers
	var robe := PackedInt32Array(); robe.resize(np)
	var sky := PackedInt32Array(); sky.resize(np)
	var band := PackedInt32Array(); band.resize(np)
	for i in np:
		robe[i] = rng.randi() % palette.size()
		sky[i] = rng.randi() % palette.size()
		band[i] = rng.randi() % palette.size()
	var head_a := rng.randi() % palette.size()
	var head_b := rng.randi() % palette.size()

	var hw := 1.0 / maxf(aspect, 0.05)     # pane height, in width units
	const MX := 0.050
	var ow := 1.0 - 2.0 * MX               # opening width
	var oh := hw - 2.0 * MX                # opening height
	var pwid := ow / float(lights)
	# The head is sized off ONE light, not the whole opening. An equilateral arch
	# over a five-light window is taller than the window; basing it on the span
	# and then clamping gives a squat head that swallows most of the glass.
	var head_h: float = minf(pwid * 0.8660254 * 1.15, oh * 0.34)
	var body_h := oh - head_h
	var spring := MX + head_h
	var phit := body_h / float(tiers)
	var mull := pwid * 0.085               # mullion half width
	var trans := phit * 0.045              # transom half height
	var inner: float = minf(pwid - 2.0 * mull, phit - 2.0 * trans)
	# Border width has to scale with the panel. Fixed in width units it is fine on
	# a two-light lancet and swallows the whole panel on a five-light window.
	var bw := inner * 0.115
	var rmed := inner * 0.42
	# Head coordinates are normalised to an apex of 0.866, so the arch flattens
	# to whatever height it was given. kw converts that space back to width units
	# so circles drawn in the head stay circles on the wall.
	var kw := (head_h / 0.8660254) / ow
	var orx: float = 0.15 * minf(1.0, kw / 0.575)
	var ory: float = orx / maxf(kw, 0.02)

	var alb := PackedByteArray(); alb.resize(size * size * 3)
	var i2 := 0
	var p := 0
	var hold := [Color.BLACK]
	for py in size:
		var yy := float(py) / float(size) * hw
		for px in size:
			var xx := float(px) / float(size)
			var g := float(grain[p]) / 255.0
			var st := float(streak[p]) / 255.0
			p += 1
			var c := STONEWORK
			var lit := false

			if xx < MX or xx > 1.0 - MX or yy < MX or yy > hw - MX:
				c = Color(0.014, 0.013, 0.013)          # the wall around the opening
			elif yy < spring:
				# ------- the head: sub-arches under a foiled oculus -----------
				var ax := (xx - MX) / ow
				var ay := (spring - yy) / head_h * 0.8660254
				if _in_arch(ax, ay):
					var wx := ax - 0.5
					var wy := (ay - 0.60) / ory * orx
					var wr := sqrt(wx * wx + wy * wy) / orx
					var li := clampi(int((xx - MX) / pwid), 0, lights - 1)
					var lx := xx - MX - float(li) * pwid
					var say := ay / 0.4763       # sub-arches fill the lower 55%
					if wr < 1.0:
						var phi := atan2(wy, wx)
						if _cusp(wr, phi, 6, 0.10):
							lit = true
							if wr < 0.34:
								c = GOLD * (0.80 + 0.40 * g)
							elif wr < 0.42:
								c = LEAD
							else:
								var spoke := absf(sin(3.0 * phi))
								c = (palette[head_a] as Color).lerp(palette[head_b], spoke)
								c = c * (0.95 + 0.30 * g)
						elif wr < 1.10:
							c = LEAD
					elif ay < 0.4763 and lx > mull and lx < pwid - mull:
						var sx := (lx - mull) / (pwid - 2.0 * mull)
						if _in_arch(sx, say):
							lit = true
							var se: float = minf(minf(sx, 1.0 - sx), 1.0 - say / 0.8660254)
							if se < 0.055:
								c = (palette[band[li]] as Color) * (0.88 + 0.3 * g)
							else:
								var q := _quarry(sx, 1.0 - say, 5.0)
								c = GRISAILLE * (0.85 + 0.35 * g)
								if q < 0.05:
									c = LEAD
			else:
				# ------- body: mullions, transoms, figure panels --------------
				var li2 := clampi(int((xx - MX) / pwid), 0, lights - 1)
				var lx2 := xx - MX - float(li2) * pwid
				if lx2 > mull and lx2 < pwid - mull:
					var ti := clampi(int((yy - spring) / phit), 0, tiers - 1)
					var ty := yy - spring - float(ti) * phit
					if ty > trans and ty < phit - trans:
						lit = true
						var idx := ti * lights + li2
						var dx := lx2 - pwid * 0.5
						var dy := ty - phit * 0.46
						var ex: float = minf(lx2 - mull, pwid - mull - lx2)
						var ey: float = minf(ty - trans, phit - trans - ty)
						var edge: float = minf(ex, ey)
						var md := sqrt(dx * dx + dy * dy) / rmed
						if edge < bw * 0.10:
							c = LEAD
						elif edge < bw:
							c = (palette[band[idx]] as Color) * (0.85 + 0.3 * g)
						elif edge < bw * 1.16:
							c = LEAD
						elif md < 1.0:
							if md > 0.94:
								c = LEAD
							elif md > 0.80:
								c = (palette[band[idx]] as Color) * 1.08
							else:
								var fx := dx / rmed * 0.5 + 0.5
								var fy := dy / rmed * 0.5 + 0.5
								if _figure(fx, fy, palette[robe[idx]], true, hold):
									c = hold[0]
								else:
									c = (palette[sky[idx]] as Color) * (1.05 + 0.30 * g)
						else:
							var q2 := _quarry(lx2 / pwid, ty / phit, 13.0)
							c = GRISAILLE * (0.82 + 0.36 * g)
							if q2 < 0.04:
								c = LEAD
			if lit:
				c = _glassy(c, g, st)
			_put(alb, i2, c)
			i2 += 3
	return _tex(alb, size)


# A rose: a wheel of petal-shaped lights radiating from a jewelled boss, with a
# ring of smaller foils inside them and little eyes around the rim. Petals
# rather than plain circles, because the taper toward the centre is what makes
# the thing read as a wheel instead of a plate of polka dots.
static func rose(sd: int, palette: Array, size := 384, petals := 12, inner := 8) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var grain := _layer_n(sd + 23, 0.30, 2, size)
	var streak := _layer_n(sd + 77, 0.07, 3, size)
	var probe := PackedInt32Array(); probe.resize(petals)
	var psky := PackedInt32Array(); psky.resize(petals)
	var pband := PackedInt32Array(); pband.resize(petals)
	var icol := PackedInt32Array(); icol.resize(inner)
	var iband := PackedInt32Array(); iband.resize(inner)
	for i in petals:
		probe[i] = rng.randi() % palette.size()
		psky[i] = rng.randi() % palette.size()
		pband[i] = rng.randi() % palette.size()
	for i in inner:
		icol[i] = rng.randi() % palette.size()
		iband[i] = rng.randi() % palette.size()

	const R0 := 0.410        # petals run from here...
	const R1 := 0.872        # ...to here
	const RI := 0.300        # inner ring centres
	const RCI := 0.128
	const REY := 0.928       # rim eyes, set between the petal heads
	const RCE := 0.052
	var step := TAU / float(petals)
	var stepi := TAU / float(inner)

	var alb := PackedByteArray(); alb.resize(size * size * 3)
	var i2 := 0
	var p := 0
	var hold := [Color.BLACK]
	for py in size:
		var dy := float(py) / float(size) - 0.5
		for px in size:
			var dx := float(px) / float(size) - 0.5
			var g := float(grain[p]) / 255.0
			var st := float(streak[p]) / 255.0
			p += 1
			var r := sqrt(dx * dx + dy * dy) * 2.0
			var c := STONEWORK
			var lit := false
			if r > 0.995:
				_put(alb, i2, Color(0.014, 0.013, 0.013)); i2 += 3
				continue
			var th := atan2(dy, dx)

			if r < 0.175:
				# ---- the boss: a jewel on a gold star ----------------------
				var sr := r / 0.175
				var lobe := 0.70 + 0.30 * cos(float(petals) * th)
				if sr < 0.42:
					c = (palette[0] as Color) * (1.35 + 0.3 * g)
					lit = true
				elif sr < 0.50:
					c = LEAD
				elif sr < lobe * 0.94:
					c = GOLD * (0.80 + 0.45 * g)
					lit = true
				elif sr < lobe:
					c = LEAD
			else:
				# ---- inner ring of cusped foils ---------------------------
				var ki := roundf(th / stepi)
				var cix := cos(ki * stepi) * RI * 0.5
				var ciy := sin(ki * stepi) * RI * 0.5
				var di := sqrt((dx - cix) * (dx - cix) + (dy - ciy) * (dy - ciy)) * 2.0 / RCI
				# ---- the petals ------------------------------------------
				var kp := roundf(th / step)
				var da := th - kp * step
				var t := (r - R0) / (R1 - R0)
				# ---- rim eyes, set between the petal heads ----------------
				var ke := roundf((th - step * 0.5) / step)
				var cex := cos(ke * step + step * 0.5) * REY * 0.5
				var cey := sin(ke * step + step * 0.5) * REY * 0.5
				var de := sqrt((dx - cex) * (dx - cex) + (dy - cey) * (dy - cey)) * 2.0 / RCE

				if di < 1.0:
					var phii := atan2(dy - ciy, dx - cix)
					if _cusp(di, phii, 5, 0.09):
						var ii := int(posmod(ki, inner))
						if di > 0.86:
							c = (palette[iband[ii]] as Color) * 1.25
							lit = true
						elif di > 0.80:
							c = LEAD
						else:
							var fx := (dx - cix) / (RCI * 0.5) * 0.5 + 0.5
							var fy := (dy - ciy) / (RCI * 0.5) * 0.5 + 0.5
							var rr := sqrt((fx - 0.5) * (fx - 0.5) + (fy - 0.5) * (fy - 0.5)) * 2.0
							c = (palette[icol[ii]] as Color) * (1.15 + 0.35 * g)
							if rr < 0.34:
								c = GOLD * (0.85 + 0.4 * g)
							elif rr < 0.40:
								c = LEAD
							lit = true
					elif di < 1.14:
						c = LEAD
				elif t > 0.0 and t < 1.0:
					# petal outline: pointed at both ends, cusped down the side
					var wid := step * 0.480 * pow(sin(PI * t), 0.30)
					var cusp := 0.945 + 0.055 * cos(11.0 * PI * t)
					var inner_w := wid * cusp
					var aw := absf(da)
					if aw < inner_w:
						lit = true
						var av := aw / inner_w                  # 0 spine .. 1 edge
						if av > 0.90 or t < 0.055 or t > 0.945:
							c = LEAD
						elif av > 0.74 or t < 0.13 or t > 0.87:
							c = (palette[pband[int(posmod(kp, petals))]] as Color) * (0.90 + 0.3 * g)
						else:
							var pi3 := int(posmod(kp, petals))
							# medallion two thirds of the way out along the petal
							var mt := (t - 0.62) / 0.24
							var mv := da / (step * 0.26)
							var md := sqrt(mt * mt + mv * mv)
							if md < 1.0:
								if md > 0.93:
									c = LEAD
								else:
									var fx2 := mv * 0.5 + 0.5
									var fy2 := -mt * 0.5 + 0.5
									if _figure(fx2, fy2, palette[probe[pi3]], true, hold):
										c = hold[0]
									else:
										c = (palette[psky[pi3]] as Color) * (1.12 + 0.3 * g)
							elif t < 0.32 or t > 0.88:
								var q := _quarry(av, t * 3.4, 5.0)
								c = GRISAILLE * (0.80 + 0.38 * g)
								if q < 0.05:
									c = LEAD
							else:
								c = (palette[psky[pi3]] as Color) * (0.92 + 0.34 * g)
					elif aw < wid * 1.02:
						c = LEAD
				elif de < 1.0:
					var phie := atan2(dy - cey, dx - cex)
					if _cusp(de, phie, 3, 0.10):
						c = (palette[int(posmod(ke, palette.size()))] as Color) * (1.25 + 0.3 * g)
						lit = true
					elif de < 1.12:
						c = LEAD
			if lit:
				c = _glassy(c, g, st)
			_put(alb, i2, c)
			i2 += 3
	return _tex(alb, size)

# Billboard face: bright signage bars on a dark panel. A billboard that is one
# flat glowing rectangle blows out under bloom and still reads as nothing more
# than a colour swatch; putting the light into glyph blocks instead gives it a
# shape, and leaves most of the panel below the bloom threshold. Returns a lone
# albedo texture - the caller drives emission from the same image.
static func signage(sd: int, col: Color, bands := 3) -> ImageTexture:
	var grain := _layer(sd + 13, 0.24, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	# one brightness mask per band, so the pixel loop is a single array read
	# instead of a walk over every glyph
	var masks := []
	for b in bands:
		var m := PackedFloat32Array()
		m.resize(SIZE)
		var x := rng.randf_range(0.06, 0.16)
		while x < 0.88:
			var wid := rng.randf_range(0.026, 0.072)
			if x + wid > 0.93:
				break
			var bright := rng.randf_range(0.42, 0.80)
			for px in range(int(x * SIZE), int((x + wid) * SIZE)):
				m[px] = bright
			x += wid + rng.randf_range(0.014, 0.038)
		masks.append(m)
	var band_h := 0.80 / float(bands)
	var alb := PackedByteArray()
	alb.resize(SIZE * SIZE * 3)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		var band := int((v - 0.10) / band_h)
		var inband := v > 0.10 and v < 0.90 and band >= 0 and band < bands
		var fy := 0.0
		if inband:
			fy = (v - 0.10 - float(band) * band_h) / band_h
			inband = fy > 0.19 and fy < 0.81
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var g := float(grain[p]) / 255.0
			var c := Color(0.035, 0.034, 0.045) * (0.7 + 0.6 * g)
			# a thin lit rule around the edge of the hoarding
			var edge: float = minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
			if edge < 0.035 and edge > 0.014:
				c = col * 0.45
			elif inband:
				var bright: float = masks[band][px]
				if bright > 0.0:
					c = col * bright * (0.85 + 0.3 * g)
			alb[i] = int(clampf(c.r, 0.0, 1.0) * 255.0)
			alb[i + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
			alb[i + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
			i += 3
			p += 1
	var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGB8, alb)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Built-up roofing: pea gravel over tar, with the rolled-felt laps showing
# through as low ridges. This is the surface you spend the whole match standing
# on, so it gets the densest speckle of the set.
static func gravel(sd: int, base: Color, chips: Color, laps: int) -> Dictionary:
	var ck := _key("gravel", [sd, base, chips, laps])
	if _hit(ck):
		return _got(ck)
	var fine := _layer(sd + 7, 0.42, 2)
	var mid := _layer(sd + 23, 0.13, 3)
	var wide := _layer(sd + 61, 0.015, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		var ly := v * float(laps)
		var fl := ly - float(int(ly))
		# the lap edge: a low ridge where one roll overlaps the next
		var lap: float = clampf(1.0 - absf(fl - 0.5) * 11.0, 0.0, 1.0)
		for px in SIZE:
			var f := float(fine[p]) / 255.0
			var m := float(mid[p]) / 255.0
			var w := float(wide[p]) / 255.0
			var c := base.lerp(chips, clampf((f - 0.44) * 2.6, 0.0, 1.0) * (0.35 + 0.65 * m))
			c = c * (0.80 + 0.40 * w)
			c = c.lerp(GRIME, lap * 0.20)

			var h := 0.30 + (f - 0.5) * 0.55 + (m - 0.5) * 0.24 + lap * 0.18
			var r := 0.88 + (f - 0.5) * 0.16 - lap * 0.10

			alb[i] = int(clampf(c.r, 0.0, 1.0) * 255.0)
			alb[i + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
			alb[i + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 6.0))

# ===========================  GUN FURNITURE  ===============================
# Textures for the shotgun viewmodel. It sits a hand's width from the camera
# for the whole fight, so it gets the hero treatment a window gets rather than
# the tiling a wall gets.

# Sample a layer stretched k times along u (k must divide SIZE so it still
# tiles): a fast-varying noise read this way turns into streaks and grain.
static func _stretch(l: PackedByteArray, px: int, py: int, k: int) -> float:
	var a := (px / k) * k
	var b := (a + k) % SIZE
	var t := float(px - a) / float(k)
	var row := py * SIZE
	return lerpf(float(l[row + a]), float(l[row + b]), t) / 255.0

# Oiled walnut: a honey ground under a slow flame figure, dark grain lines
# running along u (stretched noise, banded into rings), and open pores. The
# height map is the grain, so the normal carries it as fine ridges under an
# oil finish that is smooth between them.
static func walnut(sd: int) -> Dictionary:
	var ck := _key("walnut", [sd])
	if _hit(ck):
		return _got(ck)
	var grain := _layer(sd + 3, 0.22, 2)
	var figure := _layer(sd + 21, 0.03, 2)
	var pores := _layer(sd + 58, 0.9, 1)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var honey := Color(0.40, 0.22, 0.09)
	var dark := Color(0.13, 0.065, 0.03)
	var light := Color(0.60, 0.37, 0.16)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var g := _stretch(grain, px, py, 16)
			var f := float(figure[p]) / 255.0
			var po := float(pores[p]) / 255.0
			var ring := 0.5 + 0.5 * sin(g * TAU * 2.2 + f * 5.0)
			var line := pow(ring, 9.0)                                 # thin dark lines
			var c := honey.lerp(light, clampf((f - 0.5) * 1.4 + 0.5, 0.0, 1.0))
			c = c.lerp(dark, clampf(line * 0.75 + (g - 0.5) * 0.25, 0.0, 1.0))
			if po > 0.86:
				c = c.lerp(dark, 0.25)
			var h := 0.5 - line * 0.22 + (g - 0.5) * 0.10
			var r := 0.36 + line * 0.14 + (po - 0.5) * 0.06
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 1.6))

# Checkering: two families of grooves cut at opposing angles, leaving a field
# of little pyramids between them. Lives almost entirely in the normal map; the
# albedo only darkens the grooves where the oil and dirt collect.
static func checkering(sd: int) -> Dictionary:
	var ck := _key("checkering", [sd])
	if _hit(ck):
		return _got(ck)
	var dirt := _layer(sd + 5, 0.08, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var deep := Color(0.16, 0.08, 0.035)
	var point := Color(0.46, 0.27, 0.12)
	var count := 20.0          # diamonds across the tile; 20 * 0.55 = 11 keeps v seamless
	var i := 0
	var p := 0
	for py in SIZE:
		var v := (float(py) + 0.5) / float(SIZE)
		for px in SIZE:
			var u := (float(px) + 0.5) / float(SIZE)
			var a := fposmod(u * count + v * count * 0.55, 1.0)
			var b := fposmod(u * count - v * count * 0.55, 1.0)
			var d1 := minf(a, 1.0 - a) * 2.0
			var d2 := minf(b, 1.0 - b) * 2.0
			var h := minf(d1, d2)                                       # 0 in a groove, 1 at a point
			var groove := 1.0 - smoothstep(0.0, 0.4, h)
			var dt := float(dirt[p]) / 255.0
			var c := deep.lerp(point, h * (0.85 + (dt - 0.5) * 0.3))
			var r := 0.5 + groove * 0.25 + (dt - 0.5) * 0.1
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 3.5))

# A case-hardened receiver: dark steel under the soft blue, bronze and plum
# mottle that bone charcoal leaves on it, a fine grain, worn bright where hands go.
static func casehardened(sd: int) -> Dictionary:
	var ck := _key("casehardened", [sd])
	if _hit(ck):
		return _got(ck)
	# (2026-12-08, asked for: "the metal texture on it is kinda hideous": it was a
	# pale blue-white with contour lines of noise standing in for engraving, a
	# topographic map. Now dark steel under muted, soft-edged case colours, a fine
	# grain and the bright rubbed through where it has been handled.)
	var mottle := _layer(sd + 2, 0.07, 2)
	var swirl := _layer(sd + 31, 0.11, 2)
	var fine := _layer(sd + 55, 0.6, 1)
	var wear := _layer(sd + 90, 0.025, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var steel := Color(0.25, 0.255, 0.27)
	var blue := Color(0.17, 0.19, 0.24)
	var bronze := Color(0.34, 0.28, 0.2)
	var plum := Color(0.24, 0.2, 0.23)
	var rubbed := Color(0.42, 0.42, 0.43)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var m := float(mottle[p]) / 255.0
			var s := float(swirl[p]) / 255.0
			var f := float(fine[p]) / 255.0
			var w := float(wear[p]) / 255.0
			var c := steel.lerp(blue, smoothstep(0.4, 0.75, s) * 0.55)
			c = c.lerp(bronze, smoothstep(0.58, 0.88, m) * 0.4)
			c = c.lerp(plum, smoothstep(0.58, 0.88, 1.0 - s) * smoothstep(0.42, 0.7, m) * 0.35)
			var rub := smoothstep(0.64, 0.9, w)
			c = c.lerp(rubbed, rub * 0.4)
			c = c * (0.95 + (f - 0.5) * 0.1)
			var h := 0.5 + (f - 0.5) * 0.06
			var r := 0.3 + (f - 0.5) * 0.08 - rub * 0.1
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 1.0))

# A shotshell hull: ribbed red plastic (the brass head is its own part).
static func shotshell(sd: int) -> Dictionary:
	var ck := _key("shotshell", [sd])
	if _hit(ck):
		return _got(ck)
	var speck := _layer(sd + 4, 0.5, 1)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var u := (float(px) + 0.5) / float(SIZE)
			var rib := 0.5 + 0.5 * sin(u * TAU * 14.0)
			var sp := float(speck[p]) / 255.0
			var c := Color(0.70, 0.09, 0.07).lerp(Color(0.88, 0.17, 0.12), rib)
			c = c.lerp(Color(0.50, 0.05, 0.04), clampf((sp - 0.7) * 2.0, 0.0, 1.0) * 0.5)
			var h := 0.5 + (rib - 0.5) * 0.5
			var r := 0.35 + (1.0 - rib) * 0.15
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 2.0))

# A smoke sprite: a soft white disc whose alpha is broken up by noise, so a
# handful of them overlapping read as a puff rather than a stack of circles.
# White, so the particle colour ramp does the tinting.
static func puff(size := 64) -> ImageTexture:
	var wisp := _layer_n(17, 0.05, 1, size)
	var buf := PackedByteArray(); buf.resize(size * size * 4)
	var i := 0
	var p := 0
	for py in size:
		var dy := (float(py) + 0.5) / float(size) - 0.5
		for px in size:
			var dx := (float(px) + 0.5) / float(size) - 0.5
			var r := sqrt(dx * dx + dy * dy) * 2.0
			var w := float(wisp[p]) / 255.0
			var a := (1.0 - smoothstep(0.15, 1.0, r)) * (0.4 + 0.6 * w)
			buf[i] = 255; buf[i + 1] = 255; buf[i + 2] = 255
			buf[i + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
			i += 4
			p += 1
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, buf)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# A tongue of muzzle flame, laid out along u: a white-hot base at u = 0
# narrowing and cooling to orange at the tip, ragged at the edge. Two of these
# crossed at right angles down the barrel axis read as a volume from any side.
static func tongue(size := 64) -> ImageTexture:
	var rag := _layer_n(23, 0.12, 2, size)
	var buf := PackedByteArray(); buf.resize(size * size * 4)
	var i := 0
	var p := 0
	for py in size:
		var v := absf((float(py) + 0.5) / float(size) - 0.5) * 2.0       # 0 on the axis, 1 at the edge
		for px in size:
			var u := (float(px) + 0.5) / float(size)
			var half := (0.32 + 0.68 * pow(1.0 - u, 0.8)) * (0.85 + 0.3 * float(rag[p]) / 255.0)
			var body := 1.0 - smoothstep(half * 0.5, half, v)
			var a := body * pow(1.0 - u, 1.3)
			var c := Color(1.0, 0.97, 0.85).lerp(Color(1.0, 0.45, 0.10), clampf(u * 1.3 + v * 0.4, 0.0, 1.0))
			buf[i] = int(c.r * 255.0); buf[i + 1] = int(c.g * 255.0); buf[i + 2] = int(c.b * 255.0)
			buf[i + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
			i += 4
			p += 1
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, buf)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Stippled polymer: a field of tiny raised bumps over a faint mould grain, so a
# grip reads as grippy plastic and not painted metal. `amount` sets how much
# stipple there is: 1 for the grip panels, a little for the smooth frame. The
# bumps live mostly in the normal map, so tint it with albedo_color.
static func stipple(sd: int, amount := 1.0) -> Dictionary:
	var ck := _key("stipple", [sd, amount])
	if _hit(ck):
		return _got(ck)
	var dots := _layer(sd + 3, 0.62, 1)
	var grain := _layer(sd + 29, 0.05, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var d := float(dots[p]) / 255.0
			var g := float(grain[p]) / 255.0
			var bump := smoothstep(0.52, 0.72, d) * amount
			var lum := 0.86 + (g - 0.5) * 0.10 + bump * 0.14
			var h := 0.5 + (g - 0.5) * 0.06 + bump * 0.4
			var r := 0.86 - bump * 0.12 + (g - 0.5) * 0.06
			_put(alb, i, Color(lum, lum, lum))
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 3.0))

# Stretch knit: the fine engineered fabric of a glove. Tight wales running one
# way crossed by fainter courses, and only the gentlest unevenness, so it reads
# as woven cloth up close and a clean matte colour at arm's length rather than
# the blotchy folds of a canvas sleeve.
static func knit(sd: int) -> Dictionary:
	var ck := _key("knit", [sd])
	if _hit(ck):
		return _got(ck)
	var fuzz := _layer(sd + 5, 0.45, 2)
	var drift := _layer(sd + 23, 0.02, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		var course := absf(sin(v * 80.0 * PI))
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var z := float(fuzz[p]) / 255.0
			var d := float(drift[p]) / 255.0
			var wale := pow(absf(sin(u * 40.0 * PI)), 0.6)
			var loop := wale * (0.75 + 0.25 * course)
			var lum := 0.84 + loop * 0.12 + (z - 0.5) * 0.06 + (d - 0.5) * 0.05
			var h := 0.5 + (loop - 0.5) * 0.45 + (z - 0.5) * 0.08
			var r := 0.9 - loop * 0.08 + (z - 0.5) * 0.04
			_put(alb, i, Color(lum, lum, lum))
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 1.8))

# ===============================  OPEN GROUND  ================================
# The fort's fields: short grass worn through to the earth in patches, fine
# blade streaks over it, a scatter of pebbles. `cover` is how much of it is grass
# (the trodden baileys are mostly earth, the field outside mostly turf).
static func turf(sd: int, grass: Color, dirt: Color, cover := 0.65) -> Dictionary:
	var ck := _key("turf", [sd, grass, dirt, cover])
	if _hit(ck):
		return _got(ck)
	var blade := _layer(sd + 3, 0.6, 2)
	var tuft := _layer(sd + 19, 0.16, 3)
	var patch := _layer(sd + 41, 0.022, 3)
	var tone := _layer(sd + 77, 0.05, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var b := float(blade[p]) / 255.0
			var t := float(tuft[p]) / 255.0
			var pa := float(patch[p]) / 255.0
			var to := float(tone[p]) / 255.0
			# where the grass holds: wide patches, broken up at their edges by tufts
			var g := clampf((pa + (t - 0.5) * 0.45 - (1.0 - cover)) * 4.0 + 0.5, 0.0, 1.0)
			var earth := dirt * (0.82 + 0.36 * t)
			var pebble := clampf((b - 0.78) * 7.0, 0.0, 1.0) * (1.0 - g)
			earth = earth.lerp(Color(0.48, 0.46, 0.42), pebble * 0.7)
			var green := grass.lerp(grass.lightened(0.25).lerp(Color(0.55, 0.52, 0.30), 0.35), clampf(b * 1.3 - 0.35, 0.0, 1.0))
			green = green * (0.78 + 0.4 * to)
			var c := earth.lerp(green, g)
			var h := 0.32 + (t - 0.5) * 0.3 + g * (0.18 + (b - 0.5) * 0.35) + pebble * 0.25
			var r := lerpf(0.92, 0.82, g) - pebble * 0.12
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 5.0))

# A clump of grass blades on a transparent card (RGBA): tapering blades fanning
# up from the base, darker at the root, sun-bleached at the tips. For alpha-
# scissored crossed quads.
static func blades(sd: int, base: Color, tip: Color, size := 128) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for k in 26:
		var x0 := rng.randf_range(0.12, 0.88) * float(size)
		var lean := rng.randf_range(-0.35, 0.35)
		var hgt := rng.randf_range(0.45, 0.97) * float(size)
		var w := rng.randf_range(2.2, 4.2)
		var shade := rng.randf_range(0.75, 1.15)
		var steps := int(hgt)
		for s in steps:
			var u := float(s) / float(steps)
			var cx := x0 + lean * u * u * hgt
			var half := w * (1.0 - u) + 0.4
			var y := size - 1 - s
			var col := base.lerp(tip, pow(u, 1.4)) * shade
			col.a = 1.0
			for xx in range(int(cx - half), int(cx + half) + 1):
				if xx >= 0 and xx < size and y >= 0:
					img.set_pixel(xx, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ==============================  THE INTERIOR  ================================
# Hero textures for the penthouse: they are mapped once across one object (a
# rug, a canvas, a tower face), not tiled over a wall.

# A hand-knotted rug: a fringed border band, a guard stripe, a field with a
# lattice of small motifs and a central medallion, the whole thing worn and
# faded a little unevenly. RGB.
static func rug(sd: int, field: Color, border: Color, accent: Color, size := 256) -> ImageTexture:
	var wear := _layer_n(sd + 3, 0.02, 3, size)
	var nap := _layer_n(sd + 17, 0.5, 2, size)
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for py in size:
		for px in size:
			var u := (float(px) + 0.5) / float(size)
			var v := (float(py) + 0.5) / float(size)
			var e := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))       # distance to the edge
			var c := field
			if e < 0.085:
				c = border
				# a running motif along the border
				var along := u if minf(v, 1.0 - v) < minf(u, 1.0 - u) else v
				if absf(sin(along * 48.0) * 0.5 + 0.5 - (e / 0.085)) < 0.14:
					c = accent
			elif e < 0.1:
				c = accent.darkened(0.2)
			else:
				# lattice in the field
				var gu := fposmod(u * 9.0, 1.0) - 0.5
				var gv := fposmod(v * 9.0, 1.0) - 0.5
				if absf(gu) + absf(gv) < 0.18:
					c = field.lerp(accent, 0.55)
				elif absf(absf(gu) - absf(gv)) < 0.03:
					c = field.darkened(0.25)
				# the medallion
				var d := Vector2(u - 0.5, (v - 0.5) * 1.3).length()
				if d < 0.2:
					c = border.lerp(accent, 0.3) if d > 0.16 else (accent if absf(fposmod(atan2(v - 0.5, u - 0.5) * 8.0 / TAU, 1.0) - 0.5) < 0.2 and d > 0.06 else field.lightened(0.15))
			var w := float(wear[py * size + px]) / 255.0
			var n := float(nap[py * size + px]) / 255.0
			c = c.lerp(c.lightened(0.18), clampf((w - 0.55) * 2.0, 0.0, 1.0) * 0.6) * (0.9 + 0.2 * n)
			img.set_pixel(px, py, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# An oil painting: a landscape in broad strokes (a sky gradient, banded hills,
# a horizon), or an abstract field of blocks, in the palette given. RGB.
static func painting(sd: int, palette: Array, abstract := false, size := 192) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var stroke := _layer_n(sd + 9, 0.12, 3, size)
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var bands: Array = []
	for k in 4:
		bands.append(rng.randf_range(0.38, 0.85))
	bands.sort()
	var blocks: Array = []
	for k in 6:
		blocks.append([rng.randf(), rng.randf(), rng.randf_range(0.12, 0.4), rng.randf_range(0.1, 0.35), palette[rng.randi() % palette.size()]])
	for py in size:
		for px in size:
			var u := float(px) / float(size)
			var v := float(py) / float(size)
			var s := float(stroke[py * size + px]) / 255.0
			var c: Color
			if abstract:
				c = (palette[0] as Color).lerp(palette[1], v)
				for b in blocks:
					if absf(u - float(b[0])) < float(b[2]) * 0.5 and absf(v - float(b[1])) < float(b[3]) * 0.5:
						c = b[4]
			else:
				c = (palette[0] as Color).lerp(palette[1], pow(v / maxf(float(bands[0]), 0.01), 0.8))
				for k in bands.size():
					var hill := float(bands[k]) + sin(u * (4.0 + float(k) * 2.3) + float(k) * 1.7) * 0.05
					if v > hill:
						c = (palette[(k + 2) % palette.size()] as Color).darkened(float(k) * 0.08)
			c = c * (0.86 + 0.28 * s)
			img.set_pixel(px, py, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Broad glossy leaves on a transparent card (RGBA), for potted plants.
static func leaves(sd: int, col: Color, size := 128) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for k in 9:
		var cx := rng.randf_range(0.2, 0.8) * float(size)
		var cy := rng.randf_range(0.18, 0.82) * float(size)
		var ang := rng.randf() * TAU
		var ln := rng.randf_range(0.2, 0.32) * float(size)
		var wd := ln * rng.randf_range(0.38, 0.5)
		var shade := rng.randf_range(0.8, 1.2)
		var d := Vector2(cos(ang), sin(ang))
		var nrm := Vector2(-d.y, d.x)
		for py in range(int(cy - ln), int(cy + ln) + 1):
			for px in range(int(cx - ln), int(cx + ln) + 1):
				if px < 0 or py < 0 or px >= size or py >= size:
					continue
				var p := Vector2(px - cx, py - cy)
				var a := p.dot(d) / ln
				var b := p.dot(nrm) / wd
				if a * a + b * b < 1.0:
					var midrib := absf(b) < 0.06
					var c := col * shade * (0.8 + 0.25 * (1.0 - absf(b)))
					if midrib:
						c = c.lightened(0.25)
					c.a = 1.0
					img.set_pixel(px, py, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# A tower's face at night: a dark curtain wall in a grid of window bays, some lit
# warm, some cold, most dark, with the floor slabs between. Returns the albedo
# and the emission (the lit windows). `bays` across x `floors` up per tile. Each
# window is a room: two panes, the sky reflected in the dark ones, and in the
# lit ones the light falling off from the ceiling, blinds, a curtain half drawn,
# a sofa or a figure against the glass, a screen's blue.
static func facade(sd: int, bays: int, floors: int, lit := 0.32, size := 256) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	# every window: [kind (0 dark, 1 warm, 2 cold, 3 screen), its tint, blinds,
	# curtain (how far one side is drawn, signed by side), furniture height]
	var state := []
	for f in floors:
		var row := []
		for b in bays:
			var r := rng.randf()
			var kind := 0
			if r < lit * 0.62:
				kind = 1
			elif r < lit * 0.86:
				kind = 2
			elif r < lit:
				kind = 3
			var tint := Color(1.0, 0.78, 0.45).lerp(Color(1.0, 0.9, 0.68), rng.randf())
			if kind == 2:
				tint = Color(0.82, 0.92, 1.0).lerp(Color(0.62, 0.78, 1.0), rng.randf())
			elif kind == 3:
				tint = Color(0.45, 0.6, 1.0)
			var curtain := 0.0
			if rng.randf() < 0.35:
				curtain = rng.randf_range(0.25, 0.6) * (1.0 if rng.randf() < 0.5 else -1.0)
			row.append([kind, tint, rng.randf() < 0.3, curtain, rng.randf_range(0.55, 0.8) if rng.randf() < 0.4 else 2.0,
				rng.randf_range(0.75, 1.15)])
		state.append(row)
	var alb := PackedByteArray(); alb.resize(size * size * 3)
	var emi := PackedByteArray(); emi.resize(size * size * 3)
	var i := 0
	for py in size:
		var fv := float(py) / float(size) * float(floors)
		var fl := int(fv)
		var in_f := fv - float(fl)
		for px in size:
			var bu := float(px) / float(size) * float(bays)
			var bi := int(bu)
			var in_b := bu - float(bi)
			var a := Color(0.055, 0.06, 0.075)
			var e := Color(0.0, 0.0, 0.0)
			if in_f > 0.82:
				a = Color(0.085, 0.085, 0.095) if in_f < 0.95 else Color(0.11, 0.11, 0.12)   # the spandrel and its slab edge
			elif in_b >= 0.08:
				var w: Array = state[fl][bi]
				var gy := in_f / 0.82                     # 0 at the window head, 1 at the sill
				var gx := (in_b - 0.08) / 0.92
				var pane := absf(gx - 0.5) < 0.018         # the centre mullion between its two panes
				# glass: the sky's reflection, lighter toward the head
				a = Color(0.03, 0.035, 0.05) + Color(0.025, 0.03, 0.045) * (1.0 - gy)
				if pane:
					a = Color(0.06, 0.065, 0.08)
				elif int(w[0]) > 0:
					var k := (0.62 + 0.38 * (1.0 - gy)) * float(w[5])   # the ceiling light falls off down the room
					if int(w[0]) == 3:
						k *= 0.55 + 0.45 * absf(sin(gx * 9.0 + gy * 4.0))   # a screen's shifting light
					if bool(w[2]) and fmod(gy * 14.0, 1.0) < 0.42:
						k *= 0.3                           # blinds
					var c: float = w[3]
					if c > 0.0 and gx < c:
						k *= 0.12 + 0.2 * smoothstep(c - 0.06, c, gx)
					elif c < 0.0 and gx > 1.0 + c:
						k *= 0.12 + 0.2 * (1.0 - smoothstep(1.0 + c, 1.0 + c + 0.06, gx))
					if gy > float(w[4]) and absf(gx - 0.45) < 0.32:
						k *= 0.35                          # a sofa, a desk, someone standing at the glass
					e = (w[1] as Color) * k
			alb[i] = int(clampf(a.r, 0.0, 1.0) * 255.0)
			alb[i + 1] = int(clampf(a.g, 0.0, 1.0) * 255.0)
			alb[i + 2] = int(clampf(a.b, 0.0, 1.0) * 255.0)
			emi[i] = int(clampf(e.r, 0.0, 1.0) * 255.0)
			emi[i + 1] = int(clampf(e.g, 0.0, 1.0) * 255.0)
			emi[i + 2] = int(clampf(e.b, 0.0, 1.0) * 255.0)
			i += 3
	return {"albedo": _tex(alb, size), "emission": _tex(emi, size)}

# Polished marble: veins running on through the slab on a diagonal, bent and
# pinched by turbulence (the classic sine-of-turbulence stone), fading in and
# out along their length, with a few fine hair veins crossing between them and
# a soft cloud in the ground. Seamless: |sin| repeats every unit, and the
# diagonal advances one whole unit across the tile in each direction.
static func veined(sd: int, base: Color, vein: Color, cloud: Color) -> Dictionary:
	var ck := _key("veined", [sd, base, vein, cloud])
	if _hit(ck):
		return _got(ck)
	var a := _layer(sd + 5, 0.012, 4)
	var b := _layer(sd + 19, 0.03, 3)
	var w := _layer(sd + 33, 0.011, 2)
	var g := _layer(sd + 61, 0.3, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var wn := float(w[p]) / 255.0
			var gn := float(g[p]) / 255.0
			var an := float(a[p]) / 255.0
			var bn := float(b[p]) / 255.0 + (wn - 0.5) * 0.25
			var t := u + v + (an - 0.5) * 3.2
			var s := absf(sin(PI * t))
			var strength := clampf((wn - 0.3) * 2.0, 0.15, 1.0)
			var main := clampf(1.0 - s * 10.0, 0.0, 1.0) * strength
			var halo := clampf(1.0 - s * 2.4, 0.0, 1.0) * strength
			var fine := clampf(1.0 - absf(bn - 0.5) * 70.0, 0.0, 1.0) * 0.28
			var c := base * (0.96 + (gn - 0.5) * 0.06)
			c = c.lerp(cloud, clampf((wn - 0.45) * 2.2, 0.0, 1.0) * 0.4)
			c = c.lerp(vein.lerp(base, 0.6), halo * 0.4)
			c = c.lerp(vein, main * 0.85 + fine * (1.0 - main))
			_put(alb, i, c)
			var hb := int(clampf(0.5 - maxf(main, fine) * 0.06 + (gn - 0.5) * 0.04, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(0.3 + maxf(main, fine) * 0.2 + (gn - 0.5) * 0.1, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 1.0))

# Herringbone parquet: blocks `n` times longer than wide, laid in the classic
# staircase so each row of horizontal blocks steps one width over the last.
# Every block gets its own tone and its grain runs along its own length. The
# tile is 2n block-widths square.
static func parquet(sd: int, base: Color, gap: Color, n := 4) -> Dictionary:
	var ck := _key("parquet", [sd, base, gap, n])
	if _hit(ck):
		return _got(ck)
	var grain := _layer(sd + 7, 0.12, 3)
	var fig := _layer(sd + 23, 0.04, 2)
	var sz := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(sz)
	var hgt := PackedByteArray(); hgt.resize(sz)
	var rgh := PackedByteArray(); rgh.resize(sz)
	var cells := 2 * n
	var cw := float(SIZE) / float(cells)
	var i := 0
	var p := 0
	for py in SIZE:
		var fyc := float(py) / cw
		var iy := int(fyc)
		var fy := fyc - float(iy)
		for px in SIZE:
			var fxc := float(px) / cw
			var ix := int(fxc)
			var fx := fxc - float(ix)
			var m := posmod(ix - iy, cells)
			var horiz := m < n
			var along: float
			var across: float
			var id: int
			if horiz:
				along = (float(m) + fx) / float(n)
				across = fy
				id = (ix - m) * 31 + iy * 7
			else:
				var k := cells - 1 - m
				along = (float(k) + fy) / float(n)
				across = fx
				id = (iy - k) * 37 + ix * 11 + 5000
			var seam := minf(minf(across, 1.0 - across) * 22.0, minf(along, 1.0 - along) * 88.0)
			var tone := 0.82 + _hash(id, 3, sd) * 0.32
			# grain streaks along the block: read the noise along its length
			var gu := px if not horiz else py
			var gv := py if not horiz else px
			var gr := float(grain[(gu % SIZE) * SIZE + (int(float(gv) * 0.15) % SIZE)]) / 255.0
			var fg := float(fig[p]) / 255.0
			var c := base * tone * (0.88 + (gr - 0.5) * 0.3 + (fg - 0.5) * 0.12)
			var h := 0.6 + (gr - 0.5) * 0.06
			var r := 0.45 + (gr - 0.5) * 0.15
			if seam < 1.0:
				c = c.lerp(gap, (1.0 - seam) * 0.85)
				h = lerpf(0.2, h, seam)
				r = lerpf(0.8, r, seam)
			_put(alb, i, c)
			var hb := int(clampf(h, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(r, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 2.0))

# ===========================  BLASTS AND GORE  =============================
# Alpha-carrying sprites and decal maps for explosions, impacts and blood. Each
# is built once a session (fx.gd caches them).

static func _rgba(buf: PackedByteArray, size: int) -> ImageTexture:
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, buf)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# A billow of smoke: a lumpy round cloud whose edge is eaten by noise, shaded a
# touch lighter on top (as if lit from above), white so a particle ramp can tint
# it. Fire uses the same shape with a hot core (`hot`).
static func billow(sd: int, hot := false, size := 128) -> ImageTexture:
	var n1 := _layer_n(sd, 0.05, 4, size)
	var n2 := _layer_n(sd + 7, 0.12, 3, size)
	var buf := PackedByteArray(); buf.resize(size * size * 4)
	var i := 0
	var p := 0
	for py in size:
		var dy := (float(py) + 0.5) / float(size) - 0.5
		for px in size:
			var dx := (float(px) + 0.5) / float(size) - 0.5
			var r := sqrt(dx * dx + dy * dy) * 2.0
			var a := float(n1[p]) / 255.0
			var b := float(n2[p]) / 255.0
			var edge := 0.62 + (a - 0.5) * 0.55 + (b - 0.5) * 0.25
			var al := 1.0 - smoothstep(edge - 0.28, edge, r)
			al *= 0.55 + 0.45 * a
			var lum := 0.78 + (b - 0.5) * 0.35 - dy * 0.35
			if hot:
				lum = 0.75 + 0.25 * (1.0 - smoothstep(0.0, 0.7, r)) + (b - 0.5) * 0.3
			lum = clampf(lum, 0.0, 1.0)
			buf[i] = int(lum * 255.0); buf[i + 1] = int(lum * 255.0); buf[i + 2] = int(lum * 255.0)
			buf[i + 3] = int(clampf(al, 0.0, 1.0) * 255.0)
			i += 4
			p += 1
	return _rgba(buf, size)

# A tracer tail: bright at the head (v = 0), fading down its length, soft
# across. Drawn additively along the path of the round.
static func trail(size := 64) -> ImageTexture:
	var buf := PackedByteArray(); buf.resize(size * size * 4)
	var i := 0
	for py in size:
		var v := (float(py) + 0.5) / float(size)
		for px in size:
			var u := (float(px) + 0.5) / float(size) - 0.5
			var across := 1.0 - smoothstep(0.0, 0.5, absf(u) * 2.0)
			var a := pow(across, 1.6) * pow(1.0 - v, 1.8)
			var w := int(lerpf(160.0, 255.0, across))
			buf[i] = 255; buf[i + 1] = w; buf[i + 2] = w
			buf[i + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
			i += 4
	return _rgba(buf, size)

# A blood splat, thrown from one side: a heavy irregular body, a spray of
# satellite drops flung the way it travelled, and streaks running out from it.
# Returns the albedo (dark arterial red, alpha the coverage) and an ORM map that
# keeps the thick middle wet and glossy and the thin spatter duller.
static func splat(sd: int, size := 128) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var n1 := _layer_n(sd + 3, 0.06, 4, size)
	var n2 := _layer_n(sd + 9, 0.2, 2, size)
	var fs := float(size)
	# coverage and thickness, built up in passes: the body over every pixel, then
	# each drop and streak stamped over its own small box only (testing every
	# pixel against every drop was a second of work per splat)
	var cov := PackedFloat32Array()
	cov.resize(size * size)
	var thick := PackedFloat32Array()
	thick.resize(size * size)
	for py in size:
		var v := (float(py) + 0.5) / fs
		for px in size:
			var p := py * size + px
			var u := (float(px) + 0.5) / fs
			var a := float(n1[p]) / 255.0
			var dx := u - 0.42
			var dy := v - 0.5
			var r := sqrt(dx * dx * 0.8 + dy * dy)
			var body := 1.0 - smoothstep(0.13 + (a - 0.5) * 0.12, 0.17 + (a - 0.5) * 0.12, r)
			cov[p] = body
			thick[p] = body * (0.6 + 0.4 * a)
	for k in 26:
		var ang := rng.randf_range(-0.9, 0.9)
		var dist := rng.randf_range(0.18, 0.47)
		var cu := 0.42 + cos(ang) * dist
		var cv := 0.5 + sin(ang) * dist * 0.85
		var rad := rng.randf_range(0.008, 0.032) * (1.2 - dist)
		var x0 := maxi(0, int((cu - rad) * fs) - 1)
		var x1 := mini(size - 1, int((cu + rad) * fs) + 1)
		var y0 := maxi(0, int((cv - rad) * fs) - 1)
		var y1 := mini(size - 1, int((cv + rad) * fs) + 1)
		for py in range(y0, y1 + 1):
			for px in range(x0, x1 + 1):
				var ddx := (float(px) + 0.5) / fs - cu
				var ddy := (float(py) + 0.5) / fs - cv
				var c := 1.0 - smoothstep(rad * 0.7, rad, sqrt(ddx * ddx + ddy * ddy))
				var p := py * size + px
				cov[p] = maxf(cov[p], c)
	for k in 5:
		var ang := rng.randf_range(-0.6, 0.6)
		var reach := rng.randf_range(0.25, 0.44)
		var wid := rng.randf_range(0.01, 0.022)
		var dirv := Vector2(cos(ang), sin(ang))
		var steps := int(reach * fs)
		for s in steps:
			var along := float(s) / fs
			var w := wid * (1.0 - along / reach)
			var cu := 0.42 + dirv.x * along
			var cv := 0.5 + dirv.y * along
			var px0 := int(cu * fs)
			var py0 := int(cv * fs)
			var rr := int(w * fs) + 1
			for py in range(maxi(0, py0 - rr), mini(size, py0 + rr + 1)):
				for px in range(maxi(0, px0 - rr), mini(size, px0 + rr + 1)):
					var q := Vector2((float(px) + 0.5) / fs - 0.42, (float(py) + 0.5) / fs - 0.5)
					var off := absf(q.dot(Vector2(-dirv.y, dirv.x)))
					var p := py * size + px
					cov[p] = maxf(cov[p], 1.0 - smoothstep(w * 0.6, w, off))
	var buf := PackedByteArray(); buf.resize(size * size * 4)
	var orm := PackedByteArray(); orm.resize(size * size * 4)
	var i := 0
	for p in size * size:
		var b := float(n2[p]) / 255.0
		var th := thick[p]
		var c := Color(0.24, 0.012, 0.01).lerp(Color(0.36, 0.03, 0.02), b * 0.6) * (0.75 + 0.35 * (1.0 - th))
		buf[i] = int(clampf(c.r, 0.0, 1.0) * 255.0); buf[i + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
		buf[i + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0); buf[i + 3] = int(clampf(cov[p], 0.0, 1.0) * 240.0)
		orm[i] = 255; orm[i + 1] = int(lerpf(0.55, 0.12, th) * 255.0); orm[i + 2] = 0; orm[i + 3] = 255
		i += 4
	return {"albedo": _rgba(buf, size), "orm": _rgba(orm, size)}

# A scorch: a sooty black burn, densest at the middle, its edge ragged, with a
# faint brown singe ring round it.
static func scorch(sd: int, size := 128) -> ImageTexture:
	var n1 := _layer_n(sd, 0.05, 4, size)
	var n2 := _layer_n(sd + 5, 0.18, 3, size)
	var buf := PackedByteArray(); buf.resize(size * size * 4)
	var i := 0
	var p := 0
	for py in size:
		var dy := (float(py) + 0.5) / float(size) - 0.5
		for px in size:
			var dx := (float(px) + 0.5) / float(size) - 0.5
			var r := sqrt(dx * dx + dy * dy) * 2.0
			var a := float(n1[p]) / 255.0
			var b := float(n2[p]) / 255.0
			var edge := 0.78 + (a - 0.5) * 0.4
			var cov := (1.0 - smoothstep(edge * 0.35, edge, r)) * (0.75 + 0.25 * b)
			var c := Color(0.02, 0.018, 0.016).lerp(Color(0.16, 0.09, 0.04), smoothstep(edge * 0.55, edge, r))
			buf[i] = int(c.r * 255.0); buf[i + 1] = int(c.g * 255.0); buf[i + 2] = int(c.b * 255.0)
			buf[i + 3] = int(clampf(cov, 0.0, 1.0) * 235.0)
			i += 4
			p += 1
	return _rgba(buf, size)

# A bullet hole: a dark punched centre, a crushed grey rim, and hairline cracks
# running out from it. Albedo with alpha.
static func hole(sd: int, size := 64) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var n := _layer_n(sd, 0.2, 2, size)
	var cracks: Array = []
	for k in 6:
		cracks.append(rng.randf() * TAU)
	var buf := PackedByteArray(); buf.resize(size * size * 4)
	var i := 0
	var p := 0
	for py in size:
		var dy := (float(py) + 0.5) / float(size) - 0.5
		for px in size:
			var dx := (float(px) + 0.5) / float(size) - 0.5
			var r := sqrt(dx * dx + dy * dy) * 2.0
			var nz := float(n[p]) / 255.0
			var ang := atan2(dy, dx)
			var c := Color(0.02, 0.02, 0.02)
			var al := 0.0
			if r < 0.2 + nz * 0.05:
				al = 1.0
			elif r < 0.42 + nz * 0.12:
				c = Color(0.42, 0.4, 0.37).lerp(Color(0.12, 0.11, 0.1), smoothstep(0.2, 0.45, r))
				al = 0.85
			else:
				for ca in cracks:
					var da := absf(wrapf(ang - float(ca), -PI, PI))
					if da < 0.05 * (1.0 - r) and r < 0.95:
						al = maxf(al, 0.7 * (1.0 - r))
						c = Color(0.06, 0.06, 0.06)
				al = maxf(al, (1.0 - smoothstep(0.4, 0.9, r)) * 0.35)
			buf[i] = int(c.r * 255.0); buf[i + 1] = int(c.g * 255.0); buf[i + 2] = int(c.b * 255.0)
			buf[i + 3] = int(clampf(al, 0.0, 1.0) * 255.0)
			i += 4
			p += 1
	return _rgba(buf, size)

# A flat ring for the shockwave of a blast: thin and bright at its leading
# edge, smeared soft behind it.
static func ring(size := 128) -> ImageTexture:
	var buf := PackedByteArray(); buf.resize(size * size * 4)
	var i := 0
	for py in size:
		var dy := (float(py) + 0.5) / float(size) - 0.5
		for px in size:
			var dx := (float(px) + 0.5) / float(size) - 0.5
			var r := sqrt(dx * dx + dy * dy) * 2.0
			var a := 0.0
			if r < 1.0:
				a = pow(smoothstep(0.55, 0.96, r), 2.0) * (1.0 - smoothstep(0.96, 1.0, r))
			buf[i] = 255; buf[i + 1] = 255; buf[i + 2] = 255
			buf[i + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
			i += 4
	return _rgba(buf, size)

# Carved and weathered stone, for the gargoyle: a fine sandy grain over broad
# mottling, pits where the weather has eaten in, a network of hairline cracks
# (the ridges of a noise field, where it crosses its middle), and soot settled
# into the low spots. Neutral grey: the stone colour is the material's tint.
static func carved(sd: int) -> Dictionary:
	var ck := _key("carved", [sd])
	if _hit(ck):
		return _got(ck)
	var grain := _layer(sd + 3, 0.45, 2)
	var mottle := _layer(sd + 21, 0.035, 3)
	var pit := _layer(sd + 47, 0.22, 1)
	var crk := _layer(sd + 73, 0.05, 3)
	var crk2 := _layer(sd + 91, 0.11, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	for p in SIZE * SIZE:
		var g := float(grain[p]) / 255.0
		var m := float(mottle[p]) / 255.0
		var q := float(pit[p]) / 255.0
		var c1 := 1.0 - absf(float(crk[p]) / 127.5 - 1.0)
		var c2 := 1.0 - absf(float(crk2[p]) / 127.5 - 1.0)
		var lum := 0.84 + (g - 0.5) * 0.16 + (m - 0.5) * 0.22
		var h := 0.55 + (g - 0.5) * 0.16 + (m - 0.5) * 0.10
		var r := 0.93 + (g - 0.5) * 0.08
		var crack := maxf(smoothstep(0.955, 0.99, c1), smoothstep(0.975, 0.995, c2) * 0.7)
		lum -= crack * 0.42
		h -= crack * 0.34
		if q > 0.8:
			var d := smoothstep(0.8, 0.9, q)
			lum -= d * 0.26                                  # a pit, dark in its bottom
			h -= d * 0.3
		lum -= clampf((0.42 - m) * 0.6, 0.0, 0.14)           # soot in the hollows
		var c := Color(lum, lum * 0.99, lum * 0.97)
		_put(alb, i, c)
		var hb := int(clampf(h, 0.0, 1.0) * 255.0)
		hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
		var rb := int(clampf(r, 0.0, 1.0) * 255.0)
		rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
		i += 3
	return _keep(ck, _pack(alb, hgt, rgh, 2.0))

# Damask wallpaper: an ogee lattice (two families of mirrored S-curves crossing
# into onion-shaped cells) with a four-petalled rosette in every cell, woven
# tone-on-tone: the figure a shade lighter than the ground and glossier, so it
# shows as the light rakes across it rather than as a print. Seamless: every
# curve repeats a whole number of times across the tile.
static func damask(sd: int, ground: Color, figure: Color) -> Dictionary:
	var ck := _key("damask", [sd, ground, figure])
	if _hit(ck):
		return _got(ck)
	var fib := _layer(sd + 9, 0.5, 1)
	var mot := _layer(sd + 27, 0.03, 2)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		var v := float(py) / float(SIZE)
		for px in SIZE:
			var u := float(px) / float(SIZE)
			var s := 0.3 * sin(TAU * u)
			var slope := absf(0.3 * TAU * cos(TAU * u))
			var w := 0.022 * sqrt(1.0 + slope * slope)          # a steady stroke width along the curve
			var d1 := absf(fposmod(v - s, 1.0) - 0.5)
			var d2 := absf(fposmod(v + s - 0.5, 1.0) - 0.5)
			var line := maxf(1.0 - smoothstep(w * 0.5, w, 0.5 - d1), 1.0 - smoothstep(w * 0.5, w, 0.5 - d2))
			var rose := 0.0
			for c: Vector2 in [Vector2(0.25, 0.25), Vector2(0.75, 0.75), Vector2(0.25, 1.25), Vector2(0.75, -0.25)]:
				var dx := u - c.x
				var dy := v - c.y
				var r := sqrt(dx * dx + dy * dy)
				var th := atan2(dy, dx)
				var petal := 0.075 * (0.55 + 0.45 * absf(cos(2.0 * th)))
				rose = maxf(rose, 1.0 - smoothstep(petal - 0.008, petal, r))
				rose = maxf(rose, (1.0 - smoothstep(0.016, 0.022, r)) * 0.6)
			var f := maxf(line, rose)
			var g := float(fib[p]) / 255.0
			var m := float(mot[p]) / 255.0
			var c0 := ground.lerp(figure, f)
			var lum := 1.0 + (g - 0.5) * 0.06 + (m - 0.5) * 0.07
			_put(alb, i, c0 * lum)
			var hb := int(clampf(0.5 + f * 0.12 + (g - 0.5) * 0.05, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(0.88 - f * 0.4 + (g - 0.5) * 0.06, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 1.0))

# Swamp mud: near-black organic silt, olive where it dries, glossy wet hollows
# that hold the sky, and flecks of rotted leaf and twig through it.
static func mud(sd: int) -> Dictionary:
	var ck := _key("mud", [sd])
	if _hit(ck):
		return _got(ck)
	var big := _layer(sd + 3, 0.025, 3)
	var mid := _layer(sd + 19, 0.09, 2)
	var fine := _layer(sd + 41, 0.5, 1)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	for p in SIZE * SIZE:
		var b := float(big[p]) / 255.0
		var m := float(mid[p]) / 255.0
		var f := float(fine[p]) / 255.0
		var wet := smoothstep(0.42, 0.3, b)                 # the hollows hold water
		var c := Color(0.15, 0.13, 0.09).lerp(Color(0.24, 0.23, 0.14), smoothstep(0.45, 0.75, m))
		c = c.lerp(Color(0.06, 0.06, 0.045), wet * 0.8)
		if f > 0.86:
			c = c.lerp(Color(0.32, 0.25, 0.14), 0.6)          # a rotted leaf, a twig
		c *= 0.92 + (f - 0.5) * 0.16
		_put(alb, i, c)
		var hb := int(clampf(0.5 + (b - 0.5) * 0.5 + (m - 0.5) * 0.2 - wet * 0.15, 0.0, 1.0) * 255.0)
		hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
		var rb := int(clampf(0.9 - wet * 0.78 + (f - 0.5) * 0.08, 0.0, 1.0) * 255.0)
		rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
		i += 3
	return _keep(ck, _pack(alb, hgt, rgh, 1.4))

# Weathered timber gone silver-grey: open grain running along the board
# (`along_u`: along the texture's u, else its v), checks split into it, and
# green-black stains where the swamp has climbed it.
static func boards(sd: int, base: Color, along_u: bool) -> Dictionary:
	var ck := _key("boards", [sd, base, along_u])
	if _hit(ck):
		return _got(ck)
	var warp := _layer(sd + 7, 0.04, 2)
	var fleck := _layer(sd + 23, 0.3, 2)
	var stain := _layer(sd + 61, 0.03, 3)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var w := float(warp[p]) / 255.0
			var fl := float(fleck[p]) / 255.0
			var st := float(stain[p]) / 255.0
			var across := float(py if along_u else px) / float(SIZE)
			var g := 0.5 + 0.5 * sin(TAU * (across * 29.0 + w * 3.0))
			var g2 := 0.5 + 0.5 * sin(TAU * (across * 83.0 + w * 7.0))
			var check := smoothstep(0.985, 0.998, 0.5 + 0.5 * sin(TAU * (across * 11.0 + w * 2.0)))
			var lum := 0.86 + (g - 0.5) * 0.16 + (g2 - 0.5) * 0.08 + (fl - 0.5) * 0.1 - check * 0.45
			var c := base * lum
			var algae := smoothstep(0.62, 0.86, st)
			c = c.lerp(Color(0.1, 0.12, 0.08), algae * 0.4)
			_put(alb, i, c)
			var hb := int(clampf(0.55 + (g - 0.5) * 0.12 + (g2 - 0.5) * 0.06 - check * 0.4, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(0.9 - algae * 0.25 + (fl - 0.5) * 0.06, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 1.6))

# Old stone the swamp has taken: weathered grey with pits and cracks, and moss
# spread over it in soft-edged patches, thickest in the hollows.
static func mossy(sd: int, base: Color, moss: Color) -> Dictionary:
	var ck := _key("mossy", [sd, base, moss])
	if _hit(ck):
		return _got(ck)
	var big := _layer(sd + 5, 0.03, 3)
	var grain := _layer(sd + 17, 0.35, 2)
	var crk := _layer(sd + 33, 0.07, 3)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	for p in SIZE * SIZE:
		var b := float(big[p]) / 255.0
		var g := float(grain[p]) / 255.0
		var c1 := 1.0 - absf(float(crk[p]) / 127.5 - 1.0)
		var crack := smoothstep(0.95, 0.99, c1)
		var m := smoothstep(0.5, 0.66, b + (g - 0.5) * 0.25)
		var c := base * (0.88 + (g - 0.5) * 0.2) * (1.0 - crack * 0.45)
		c = c.lerp(moss * (0.85 + (g - 0.5) * 0.4), m)
		_put(alb, i, c)
		var hb := int(clampf(0.5 + (g - 0.5) * 0.18 - crack * 0.3 + m * 0.12, 0.0, 1.0) * 255.0)
		hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
		var rb := int(clampf(0.88 + m * 0.1, 0.0, 1.0) * 255.0)
		rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
		i += 3
	return _keep(ck, _pack(alb, hgt, rgh, 1.5))

# Spanish moss, for hanging cards: a fringe of grey-green threads, wavy, thick
# at the top and thinning and fraying toward the bottom. RGBA.
static func moss_strands(sd: int, size := 128) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var buf := PackedByteArray()
	buf.resize(size * size * 4)
	for k in 70:
		var x0 := rng.randf() * float(size)
		var len := rng.randf_range(0.35, 1.0) * float(size)
		var amp := rng.randf_range(1.0, 4.0)
		var fq := rng.randf_range(0.04, 0.12)
		var ph := rng.randf() * TAU
		var shade := rng.randf_range(0.7, 1.05)
		for y in int(len):
			var x := x0 + sin(float(y) * fq + ph) * amp * (0.4 + float(y) / float(size))
			var w := lerpf(1.6, 0.6, float(y) / len)
			for dx in range(-2, 3):
				var xi := int(x) + dx
				if xi < 0 or xi >= size:
					continue
				var a := clampf(w - absf(float(xi) - x), 0.0, 1.0)
				if a <= 0.0:
					continue
				var idx := (y * size + xi) * 4
				var c := Color(0.5, 0.55, 0.44) * shade * (1.0 - 0.3 * float(y) / float(size))
				buf[idx] = int(clampf(c.r, 0.0, 1.0) * 255.0)
				buf[idx + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
				buf[idx + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
				buf[idx + 3] = maxi(buf[idx + 3], int(a * 255.0))
	return _rgba(buf, size)

# A lily pad: deep green, veins radiating from the stem, the rim curling a
# shade darker, a few yellowed and rotting spots.
static func lily(sd: int, size := 64) -> ImageTexture:
	var spots := _layer_n(sd + 3, 0.12, 2, size)
	var buf := PackedByteArray()
	buf.resize(size * size * 3)
	var i := 0
	for py in size:
		for px in size:
			var dx := (float(px) + 0.5) / float(size) - 0.5
			var dy := (float(py) + 0.5) / float(size) - 0.5
			var r := sqrt(dx * dx + dy * dy) * 2.0
			var a := atan2(dy, dx)
			var vein := smoothstep(0.92, 0.99, absf(cos(a * 9.0))) * smoothstep(0.05, 0.3, r)
			var c := Color(0.13, 0.25, 0.08).lerp(Color(0.2, 0.33, 0.11), r * 0.5)
			c = c.lerp(Color(0.24, 0.36, 0.15), vein * 0.5)
			c = c.lerp(Color(0.07, 0.13, 0.05), smoothstep(0.82, 0.98, r))
			var sp := float(spots[py * size + px]) / 255.0
			c = c.lerp(Color(0.38, 0.33, 0.12), smoothstep(0.7, 0.82, sp) * 0.7)
			_put(buf, i, c)
			i += 3
	return _tex(buf, size)

# Cypress foliage, for flat sprays: feathery fronds of fine needles fanned out
# from a centre, dark olive going yellow-brown at the tips. RGBA.
static func foliage(sd: int, size := 128) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var buf := PackedByteArray()
	buf.resize(size * size * 4)
	var c0 := Vector2(float(size) * 0.5, float(size) * 0.5)
	for f in 26:
		var a := rng.randf() * TAU
		var len := rng.randf_range(0.28, 0.48) * float(size)
		var bend := rng.randf_range(-0.6, 0.6)
		var shade := rng.randf_range(0.75, 1.1)
		var steps := int(len)
		for k in steps:
			var u := float(k) / float(steps)
			var ang := a + bend * u
			var q := c0 + Vector2(cos(a), sin(a)) * float(size) * 0.05 + Vector2(cos(ang), sin(ang)) * len * u
			# needles off both sides, shorter toward the tip
			if k % 2 == 0:
				for side: float in [-1.0, 1.0]:
					var na := ang + side * 1.1
					var nl := lerpf(7.0, 2.5, u)
					for j in int(nl):
						var pp := q + Vector2(cos(na), sin(na)) * float(j)
						var xi := int(pp.x)
						var yi := int(pp.y)
						if xi < 0 or yi < 0 or xi >= size or yi >= size:
							continue
						var idx := (yi * size + xi) * 4
						var col := Color(0.16, 0.24, 0.09).lerp(Color(0.42, 0.36, 0.14), u * 0.7) * shade
						buf[idx] = int(clampf(col.r, 0.0, 1.0) * 255.0)
						buf[idx + 1] = int(clampf(col.g, 0.0, 1.0) * 255.0)
						buf[idx + 2] = int(clampf(col.b, 0.0, 1.0) * 255.0)
						buf[idx + 3] = 255
	return _rgba(buf, size)

# Beach sand: wind ripples running across it (whole cycles over the tile, bent
# by a slow warp so they wander the way real ripples do), the grain, and the
# odd dark mineral speck and white chip of shell.
static func sand(sd: int, base: Color) -> Dictionary:
	var ck := _key("sand", [sd, base])
	if _hit(ck):
		return _got(ck)
	var warp := _layer(sd + 3, 0.012, 2)
	var tone := _layer(sd + 19, 0.03, 3)
	var grain := _layer(sd + 41, 0.9, 1)
	var fleck := _layer(sd + 67, 0.45, 1)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var w := float(warp[p]) / 255.0
			var to := float(tone[p]) / 255.0
			var g := float(grain[p]) / 255.0
			var f := float(fleck[p]) / 255.0
			# a ripple: a long gentle windward back and a short steep lee face
			var ph := fposmod(float(py) / float(SIZE) * 11.0 + (w - 0.5) * 3.0 + float(px) / float(SIZE) * 1.0, 1.0)
			var rip := ph / 0.78 if ph < 0.78 else (1.0 - ph) / 0.22
			var c := base * (0.9 + (to - 0.5) * 0.16 + rip * 0.06 + (g - 0.5) * 0.12)
			if f > 0.83:
				c = c.lerp(Color(0.32, 0.29, 0.25), 0.55)
			elif f < 0.1:
				c = c.lerp(Color(0.96, 0.94, 0.9), 0.65)
			_put(alb, i, c)
			var hb := int(clampf(0.45 + rip * 0.3 + (g - 0.5) * 0.12, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(0.93 + (g - 0.5) * 0.06, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 2.2))

# Bedded sea rock: courses of it laid down in bands (along v, so they run level
# on a triplanar cliff), each band its own shade and hardness, the soft ones
# weathered back into grooves; cracks through the lot, and a fine pitting.
static func strata(sd: int, base: Color, band: Color) -> Dictionary:
	var ck := _key("strata", [sd, base, band])
	if _hit(ck):
		return _got(ck)
	var warp := _layer(sd + 5, 0.018, 2)
	var crk := _layer(sd + 23, 0.05, 3)
	var grain := _layer(sd + 47, 0.4, 2)
	var blot := _layer(sd + 71, 0.04, 3)
	var n := SIZE * SIZE * 3
	var alb := PackedByteArray(); alb.resize(n)
	var hgt := PackedByteArray(); hgt.resize(n)
	var rgh := PackedByteArray(); rgh.resize(n)
	var i := 0
	var p := 0
	for py in SIZE:
		for px in SIZE:
			var w := float(warp[p]) / 255.0
			var g := float(grain[p]) / 255.0
			var b := float(blot[p]) / 255.0
			var c1 := 1.0 - absf(float(crk[p]) / 127.5 - 1.0)
			var crack := smoothstep(0.86, 0.99, c1) * 0.55
			var v := float(py) / float(SIZE) * 9.0 + (w - 0.5) * 0.5
			var course := floorf(v)
			var within := v - course
			var hard := _hash(int(course), 7, sd)
			# soft courses weather back: a groove along the top of each band
			var groove := smoothstep(0.25, 0.0, within) * (1.0 - hard) + smoothstep(0.88, 1.0, within) * 0.4
			# and joints run up through each course, a few to a course, staggered
			var ju := fposmod(float(px) / float(SIZE) * (2.0 + floorf(hard * 3.0)) + _hash(int(course), 13, sd), 1.0)
			groove = maxf(groove, smoothstep(0.035, 0.0, absf(ju - 0.5)) * 0.8)
			var c := base.lerp(band, hard * 0.85) * (0.9 + (g - 0.5) * 0.2 + (b - 0.5) * 0.08)
			c *= 1.0 - groove * 0.3 - crack * 0.5
			_put(alb, i, c)
			var hb := int(clampf(0.55 + hard * 0.12 - groove * 0.3 + (g - 0.5) * 0.14 - crack * 0.35, 0.0, 1.0) * 255.0)
			hgt[i] = hb; hgt[i + 1] = hb; hgt[i + 2] = hb
			var rb := int(clampf(0.88 + (g - 0.5) * 0.08, 0.0, 1.0) * 255.0)
			rgh[i] = rb; rgh[i + 1] = rb; rgh[i + 2] = rb
			i += 3
			p += 1
	return _keep(ck, _pack(alb, hgt, rgh, 2.6))

# A palm frond on a transparent card (RGBA), base at v 0 and tip at v 1, the
# rib down the middle of u: leaflets off both sides of it, raked toward the tip,
# narrowing to nothing at both ends, darker at the rib and yellowing at their
# ragged tips.
static func frond(sd: int, size := 128) -> ImageTexture:
	var buf := PackedByteArray()
	buf.resize(size * size * 4)
	for py in size:
		var v := (float(py) + 0.5) / float(size)
		var taper := pow(sin(PI * clampf(v * 1.04, 0.0, 1.0)), 0.55) * smoothstep(0.0, 0.12, v)
		for px in size:
			var u := (float(px) + 0.5) / float(size)
			var du := absf(u - 0.5) * 2.0
			var idx := (py * size + px) * 4
			var ph := v * 22.0 - du * 2.2
			var leaf := floorf(ph)
			var fr := ph - leaf
			var reach := taper * (0.86 + 0.14 * _hash(int(leaf), int(u > 0.5), sd))
			var on := du < 0.04 or (fr < 0.8 and du < reach)
			if not on:
				buf[idx + 3] = 0
				continue
			var col := Color(0.12, 0.22, 0.07).lerp(Color(0.3, 0.42, 0.13), du)
			col *= 0.82 + 0.3 * sin(fr / 0.8 * PI)
			col = col.lerp(Color(0.62, 0.55, 0.24), smoothstep(0.72, 1.0, du / maxf(reach, 0.01)) * 0.7)
			if du < 0.035:
				col = Color(0.42, 0.42, 0.2)
			buf[idx] = int(clampf(col.r, 0.0, 1.0) * 255.0)
			buf[idx + 1] = int(clampf(col.g, 0.0, 1.0) * 255.0)
			buf[idx + 2] = int(clampf(col.b, 0.0, 1.0) * 255.0)
			buf[idx + 3] = 255
	return _rgba(buf, size)
