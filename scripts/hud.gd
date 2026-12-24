extends RefCounted
# The HUD's look, in one place.
#
# The type is Bahnschrift, Windows' own DIN: a hard, condensed, technical face,
# set heavy and narrow for the numbers that matter (health, rounds, the count)
# and light and widely tracked for the small captions over them. The colour is
# cold off-white on the world, a dim grey for what is secondary, amber for what
# wants attention (the ghost of health just lost, a reload, a key to press),
# blood red when it is serious. Everything sits straight on the scene, the type
# with a thin dark edge to it and no shadow, no boxes, no backing; the boss bar
# is cut on a slant.
#
# The pieces: fonts and labels, a slanted bar (the boss's), the ammo readout (which reads
# the strings the weapons already write), and a key-cap prompt.
const Build = preload("res://scripts/build.gd")

const INK := Color(0.92, 0.94, 0.97)
const DIM := Color(0.62, 0.66, 0.72)
const RULE := Color(0.75, 0.79, 0.85, 0.3)
const AMBER := Color(1.0, 0.66, 0.28)
const BLOOD := Color(0.92, 0.2, 0.16)

static var _fonts := {}

# Bahnschrift at a weight (300-700) and width (75 condensed - 100 normal), with
# `track` px of extra space between letters.
static func font(weight := 600, width := 100, track := 0) -> Font:
	var key := "%d|%d|%d" % [weight, width, track]
	if _fonts.has(key):
		return _fonts[key]
	var sf := SystemFont.new()
	Build.props(sf, {
		font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Arial Narrow", "Segoe UI", "sans-serif"]),
		antialiasing = TextServer.FONT_ANTIALIASING_GRAY, hinting = TextServer.HINTING_LIGHT,
	})
	# the face is picked by weight and stretch (Bahnschrift's named instances);
	# an opentype variation keyed by axis name is silently ignored on it
	sf.font_weight = weight
	sf.font_stretch = width
	var fv := FontVariation.new()
	fv.base_font = sf
	fv.spacing_glyph = track
	# tabular figures: every digit the same width, so a count does not shuffle
	# sideways as it ticks down, and columns of numbers line up
	fv.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	_fonts[key] = fv
	return fv

# The numbers: heavy and narrow.
static func display(track := 0) -> Font:
	return font(700, 75, track)

# The captions: light, small, spread out.
static func caption(track := 3) -> Font:
	return font(400, 100, track)

# Every control that sets no font of its own gets Bahnschrift.
static func install() -> void:
	var f := font(400, 100, 0)
	ThemeDB.fallback_font = f
	var t := ThemeDB.get_default_theme()
	if t != null:
		t.default_font = f

static func label(text: String, size: int, col: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style(l, size, col, f)
	return l

# A thin dark edge to the type (no shadow), so it holds on bright sky as on dark stone.
static func style(l: Control, size: int, col: Color, f: Font) -> void:
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.6))
	l.add_theme_constant_override("outline_size", 2)

# A hairline.
static func rule(w: float, col := RULE) -> ColorRect:
	var r := ColorRect.new()
	Build.props(r, {
		color = col, mouse_filter = Control.MOUSE_FILTER_IGNORE, custom_minimum_size = Vector2(w, 1.0),
		size = Vector2(w, 1.0),
	})
	return r

static func ammo(layer: Node, title: String, cap: int) -> Control:
	var a := Ammo.new()
	a.title = title
	a.cap = cap
	layer.add_child(a)
	return a

# A skull, white on clear, to be tinted where it is drawn: a cranium over a jaw,
# two sockets, a nose, the teeth parted. Smoothed by sampling each pixel 4x4.
static var _skull_tex: ImageTexture

static func skull() -> ImageTexture:
	if _skull_tex != null:
		return _skull_tex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for py in n:
		for px in n:
			var cover := 0
			for sy in 4:
				for sx in 4:
					var x := float(px) + (float(sx) + 0.5) / 4.0
					var y := float(py) + (float(sy) + 0.5) / 4.0
					var bone := Vector2(x - 32.0, y - 27.0).length() < 23.0 or (x > 17.0 and x < 47.0 and y > 34.0 and y < 57.0)
					var hole := Vector2(x - 22.5, y - 29.0).length() < 7.5 or Vector2(x - 41.5, y - 29.0).length() < 7.5
					hole = hole or (y > 37.0 and y < 44.0 and absf(x - 32.0) < (y - 37.0) * 0.45 + 0.6)   # the nose
					hole = hole or (y > 49.0 and y < 57.0 and (absf(x - 25.5) < 1.1 or absf(x - 32.0) < 1.1 or absf(x - 38.5) < 1.1))
					hole = hole or (y > 48.0 and y < 49.6 and x > 19.0 and x < 45.0)                    # where the jaw parts
					if bone and not hole:
						cover += 1
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, float(cover) / 16.0))
	_skull_tex = ImageTexture.create_from_image(img)
	return _skull_tex

# ----------------------------------------------------------- the bar -----

# A bar of slanted cells, filling left to right. What was just lost lingers in
# amber a moment, then drains away (the ghost). One cell is a solid bar;
# `notches` cuts quarter marks into it.
class SegBar extends Control:
	var value := 1.0
	var ghost := 1.0
	var cells := 15
	var gap := 3.0
	var slant := 5.0
	var notches := 0
	var fill := Color(0.92, 0.94, 0.97)
	var ghost_col := Color(1.0, 0.66, 0.28, 0.9)
	var empty := Color(0.02, 0.025, 0.035, 0.55)
	var _hold := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_value(v: float) -> void:
		v = clampf(v, 0.0, 1.0)
		if v < value:
			_hold = 0.55
		value = v
		if ghost < value:
			ghost = value
		queue_redraw()

	func _process(delta: float) -> void:
		delta /= Engine.time_scale        # (REMEMBRANCE slows the world, not what you read)
		if ghost > value:
			_hold -= delta
			if _hold <= 0.0:
				ghost = move_toward(ghost, value, delta * 0.55)
			queue_redraw()

	func _cell(x0: float, x1: float, h: float, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + slant, 0.0), Vector2(x1 + slant, 0.0), Vector2(x1, h), Vector2(x0, h)]), col)

	func _draw() -> void:
		var h := size.y
		var cw := (size.x - slant - gap * float(cells - 1)) / float(cells)
		for i in cells:
			var x0 := float(i) * (cw + gap)
			_cell(x0, x0 + cw, h, empty)
			var f0 := float(i) / float(cells)
			var f1 := float(i + 1) / float(cells)
			var fv := clampf((value - f0) / (f1 - f0), 0.0, 1.0)
			var fg := clampf((ghost - f0) / (f1 - f0), 0.0, 1.0)
			if fg > fv:
				_cell(x0 + cw * fv, x0 + cw * fg, h, ghost_col)
			if fv > 0.0:
				_cell(x0, x0 + cw * fv, h, fill)
				# a bright lip along the top edge of the lit part
				draw_line(Vector2(x0 + slant, 0.5), Vector2(x0 + slant + cw * fv, 0.5), Color(1.0, 1.0, 1.0, 0.35 * fill.a), 1.0)
		for k in range(1, notches):
			var x := size.x * float(k) / float(notches)
			draw_line(Vector2(x + slant * 0.5, 0.0), Vector2(x - slant * 0.5 + 1.0, h), Color(0.0, 0.0, 0.0, 0.6), 2.0)

# Wynard's armor. The usual amber trail is lost HP. The white span runs
# left from the new HP level over the part of the red bar he kept.
class ReactiveBar extends SegBar:
	const H := preload("res://scripts/hud.gd")
	const FLASH := 0.62
	var _left := 0.0
	var _saved := 0.0
	var _hit_value := 0.0
	var _charge := 1.0
	var _caption: Label
	var _percent: Label

	func _ready() -> void:
		_caption = H.label("REACTIVE ARMOR", 13, Color.WHITE, H.caption(2))
		_percent = H.label("100%", 15, Color.WHITE, H.display(1))
		_caption.position = Vector2(size.x * 0.5 - 71, 16)
		_percent.position = Vector2(size.x * 0.5 + 62, 15)
		_percent.size.x = 45
		_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(_caption)
		add_child(_percent)

	func absorb(charge: float, saved: float) -> void:
		_charge = charge
		_saved = saved
		_hit_value = value
		_left = FLASH
		# Reserve 0% for a broken plate, even with a fraction of a point left.
		_percent.text = "%d%%" % (clampi(roundi(charge * 100.0), 1, 99) if charge > 0.0 else 0)
		queue_redraw()

	func _process(delta: float) -> void:
		super._process(delta)
		delta /= Engine.time_scale
		if _left > 0.0:
			_left = maxf(0.0, _left - delta)
			queue_redraw()

	func _draw() -> void:
		super._draw()
		var u := 1.0 - _left / FLASH
		var pulse := (0.18 + 0.82 * smoothstep(-0.91, 0.26, cos(TAU * 2.0 * u))) * (1.0 - smoothstep(0.48, 1.0, u))
		# Later light rounds can cut into the impression while it fades.
		var kept := maxf(0.0, _hit_value - _saved)
		if _left > 0.0 and value > kept:
			var end := (size.x - slant) * value
			var start := (size.x - slant) * kept
			_cell(start, end, size.y, Color(1.0, 1.0, 1.0, pulse))
		var gray := Color(0.68, 0.71, 0.74) if _charge > 0.0 else Color(0.44, 0.46, 0.48)
		_caption.modulate = gray.lerp(Color.WHITE, pulse)
		_percent.modulate = gray.lightened(0.17).lerp(Color.WHITE, pulse)
		# A small plate beneath the bar. Slash it once the armor is spent.
		var at := Vector2(size.x * 0.5 - 89, 24)
		var edge := gray.lerp(Color(1.0, 0.23, 0.15), pulse)
		var badge := PackedVector2Array([at + Vector2(-6, -6), at + Vector2(6, -6),
			at + Vector2(5, 3), at + Vector2(0, 7), at + Vector2(-5, 3), at + Vector2(-6, -6)])
		draw_polyline(badge, Color(0.0, 0.0, 0.0, 0.68), 4.0, true)
		draw_polyline(badge, edge, 1.6, true)
		if _charge <= 0.0:
			draw_line(at + Vector2(-7, 6), at + Vector2(7, -7), edge, 2.0, true)

# ---------------------------------------------------------- the rounds -----

# The ammo readout, bottom right: the weapon's name over the rounds in the gun
# (big) and the reserve (small). It takes the very strings the
# weapons have always written ("29+1 / 150", "4 / 12", "100  BELT   620 RPM",
# "RELOAD"), so the weapons need not know how it looks. Running low turns the
# count amber; empty turns it red; a reload pulses the name amber.
class Ammo extends Control:
	const H := preload("res://scripts/hud.gd")
	var title := ""
	var cap := 0
	var _text := ""
	var _name: Label
	var _num: RichTextLabel
	var _rounds := 0
	var _reloading := false
	var _t := 0.0
	var _extra := ""
	var _skulls := -1

	var text: String:
		get:
			return _text
		set(v):
			if v == _text:
				return
			_text = v
			_parse()

	# -1: none. 0..3: three skulls in the reserve's place, this many of them lit
	# (the pistol's HEADHUNTER streak)
	var skulls: int:
		get:
			return _skulls
		set(v):
			if v == _skulls:
				return
			_skulls = v
			_parse()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		anchor_left = 1.0
		anchor_right = 1.0
		anchor_top = 1.0
		anchor_bottom = 1.0
		offset_left = -380.0
		offset_right = -34.0
		offset_top = -126.0
		offset_bottom = -26.0
		_name = H.label("", 14, H.DIM, H.caption(4))
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_name.anchor_right = 1.0
		_name.offset_top = 0.0
		add_child(_name)
		# the count and the reserve on one baseline, whatever their sizes
		_num = H.rich(H.display(1))
		_num.anchor_right = 1.0
		_num.offset_top = 10.0
		_num.offset_bottom = 84.0
		add_child(_num)

	func _ready() -> void:
		_name.text = title

	func _parse() -> void:
		var s := _text.strip_edges()
		# "RELOAD 3 / 40": reloading, with the count kept live under it (a pack
		# picked up mid-reload shows at once); a bare "RELOAD" leaves it as it was
		_reloading = s.begins_with("RELOAD")
		_extra = ""
		if _reloading:
			_name.text = "RELOADING"
			_name.add_theme_color_override("font_color", H.AMBER)
			_num.modulate.a = 0.3
			s = s.trim_prefix("RELOAD").strip_edges()
			if s == "":
				return
		else:
			_num.modulate.a = 1.0
			_name.modulate.a = 1.0
		var mag := 0
		var chambered := false
		var res := ""
		var belt := s.find("BELT") >= 0
		if s.find("PLANTED") >= 0:
			_extra = "PLANTED"           # the LMG's bipod is down (DUG IN)
		if belt:
			mag = int(s.split(" ", false)[0])
			res = "BELT"
		else:
			var halves := s.split("/")
			var left := halves[0].strip_edges()
			chambered = left.ends_with("+1")
			mag = int(left.trim_suffix("+1"))
			if halves.size() > 1:
				res = halves[1].strip_edges().split(" ", false)[0]
		_rounds = mag + (1 if chambered else 0)
		cap = maxi(cap, _rounds)
		var low := cap > 0 and float(_rounds) <= maxf(1.0, float(cap) * 0.25)
		var mc: Color = H.BLOOD if _rounds == 0 else (H.AMBER if low else H.INK)
		if _skulls >= 0:
			_num.clear()
			_num.push_paragraph(HORIZONTAL_ALIGNMENT_RIGHT)
			_num.append_text("[color=#%s][font_size=58]%d[/font_size][/color][color=#%s][font_size=22]%s[/font_size][font_size=26]   /  [/font_size][/color]" % [
				mc.to_html(false), mag, H.DIM.to_html(false), " +1" if chambered else ""])
			for k in 3:
				var lit := k < _skulls
				_num.add_image(H.skull(), 26, 26, H.AMBER if lit else Color(H.DIM.r, H.DIM.g, H.DIM.b, 0.35),
					INLINE_ALIGNMENT_BOTTOM_TO | INLINE_ALIGNMENT_TO_BASELINE)
			_num.pop()
		else:
			_num.text = "[right][color=#%s][font_size=58]%d[/font_size][/color][color=#%s][font_size=22]%s[/font_size][font_size=26]   / %s[/font_size][/color][/right]" % [
				mc.to_html(false), mag, H.DIM.to_html(false), " +1" if chambered else "", res]
		if _reloading:
			return                               # (the name keeps saying RELOADING)
		_name.add_theme_color_override("font_color", H.DIM)
		_name.text = title + ("   ·   " + _extra if _extra != "" else "")

	func _process(delta: float) -> void:
		delta /= Engine.time_scale
		if _reloading:
			_t += delta
			_name.modulate.a = 0.55 + 0.45 * sin(_t * 8.0)

# ------------------------------------------------------------ the keys -----

# A prompt that leads with a key: "E — TAKE THE SHOTGUN" shows the E on a cap.
class Prompt extends HBoxContainer:
	const H := preload("res://scripts/hud.gd")
	var _cap: Label
	var _say: Label
	var _text := ""

	var text: String:
		get:
			return _text
		set(v):
			if v == _text:
				return
			_text = v
			var key := ""
			var say := v
			if v.length() > 4 and v.substr(1, 3) == " — ":
				key = v.substr(0, 1)
				say = v.substr(4)
			_cap.text = key
			_cap.visible = key != ""
			_say.text = say

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		alignment = BoxContainer.ALIGNMENT_CENTER
		add_theme_constant_override("separation", 12)
		_cap = H.label("", 18, Color(0.05, 0.05, 0.06), H.display(0))
		_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_cap.custom_minimum_size = Vector2(30.0, 30.0)
		_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_cap.add_theme_constant_override("outline_size", 0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = H.AMBER
		sb.set_corner_radius_all(3)
		_cap.add_theme_stylebox_override("normal", sb)
		_cap.visible = false
		add_child(_cap)
		_say = H.label("", 22, H.INK, H.display(2))
		add_child(_say)

# ----------------------------------------------------------- the kits -----

# The medkits carried: a cross for each place in the pouch, lit amber for each
# kit in it, and (while there is one to use) the key that uses one.
class Kits extends Control:
	const H := preload("res://scripts/hud.gd")
	var count := 0
	var most := 5

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(150.0, 16.0)

	func set_count(n: int) -> void:
		count = n
		queue_redraw()

	func _plus(x: float, s: float, t: float, col: Color) -> void:
		draw_rect(Rect2(x + (s - t) * 0.5, 0.0, t, s), col)
		draw_rect(Rect2(x, (s - t) * 0.5, s, t), col)

	func _draw() -> void:
		var s := 13.0
		var t := 4.0
		var step := 19.0
		for i in most:
			var x := float(i) * step
			var lit := i < count
			_plus(x, s, t, H.AMBER if lit else Color(0.62, 0.66, 0.72, 0.3))
		if count > 0:
			var kx := float(most) * step + 8.0
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.92, 0.94, 0.97, 0.9)
			sb.set_corner_radius_all(2)
			draw_style_box(sb, Rect2(kx, -1.0, 16.0, 16.0))
			draw_string(H.display(0), Vector2(kx, 12.5), "F", HORIZONTAL_ALIGNMENT_CENTER, 16.0, 14, Color(0.05, 0.05, 0.06))

# The C4 carried (player.gd, c4.gd): a brick for each place, lit for each
# charge carried, G while there is one to throw; under the bricks a strip of
# `per` cells, one lit for each ammo can picked up toward the next charge
# (2026-12-07); and, while any are down, how many and that holding G fires them.
class Charges extends Control:
	const H := preload("res://scripts/hud.gd")
	var count := 0
	var down := 0
	var most := 3
	var fill := 0
	var per := 6

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(150.0, 16.0)

	func set_count(n: int, live: int, cans := 0) -> void:
		count = n
		down = live
		fill = cans
		queue_redraw()

	func _draw() -> void:
		var step := 23.0
		for i in most:
			var x := float(i) * step
			var lit := i < count
			draw_rect(Rect2(x, 3.0, 18.0, 10.0), Color(1.0, 0.42, 0.24) if lit else Color(0.62, 0.66, 0.72, 0.3))
			draw_rect(Rect2(x + 5.0, 0.0, 7.0, 3.0), Color(1.0, 0.42, 0.24) if lit else Color(0.62, 0.66, 0.72, 0.3))
		# the cans toward the next charge, across under the bricks
		var wide := float(most - 1) * step + 18.0
		var cell := (wide - 2.0 * float(per - 1)) / float(per)
		for i in per:
			var on := i < fill
			draw_rect(Rect2(float(i) * (cell + 2.0), 16.0, cell, 4.0), Color(1.0, 0.74, 0.2, 0.95) if on else Color(0.62, 0.66, 0.72, 0.22))
		var kx := float(most) * step + 6.0
		if count > 0 or down > 0:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.92, 0.94, 0.97, 0.9)
			sb.set_corner_radius_all(2)
			draw_style_box(sb, Rect2(kx, -1.0, 16.0, 16.0))
			draw_string(H.display(0), Vector2(kx, 12.5), "G", HORIZONTAL_ALIGNMENT_CENTER, 16.0, 14, Color(0.05, 0.05, 0.06))
		if down > 0:
			draw_string(H.caption(3), Vector2(kx + 24.0, 12.0), "%d DOWN  ·  HOLD G" % down, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color(1.0, 0.42, 0.24))

# REMEMBRANCE (ACT II, remembrance.gd): a drop, filling from the foot of it as the
# drowned go down; whole, it is lit and gives its key; while it lasts it runs out.
class Memory extends Control:
	const H := preload("res://scripts/hud.gd")
	const COL := Color(0.46, 0.8, 1.0)
	const R := 15.0
	var level := 0.0
	var _to := 0.0
	var _run := false             # it is running out
	var _t := 0.0
	var _lit := 0.0               # just filled
	var _no := 0.0                # asked for, and not there

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func fill(k: float) -> void:
		if k >= 1.0 and _to < 1.0:
			_lit = 1.0
		_to = k
		_run = false

	func drain(k: float) -> void:
		_run = true
		_to = clampf(k, 0.0, 1.0)
		level = _to

	func refuse() -> void:
		_no = 1.0

	func _process(delta: float) -> void:
		delta /= Engine.time_scale
		_t += delta
		level = move_toward(level, _to, delta * 0.9)
		_lit = maxf(_lit - delta * 1.1, 0.0)
		_no = maxf(_no - delta * 3.0, 0.0)
		queue_redraw()

	# The drop, `by` bigger all round.
	func _drop(at: Vector2, by := 0.0) -> PackedVector2Array:
		var out := PackedVector2Array()
		out.append(at + Vector2(0.0, -R * 1.95 - by * 1.5))
		for i in 25:
			var a := lerpf(-0.62, PI + 0.62, float(i) / 24.0)
			out.append(at + Vector2(cos(a), sin(a)) * (R + by))
		return out

	func _draw() -> void:
		var at := Vector2(size.x * 0.5 + sin(_no * 24.0) * 5.0 * _no, 40.0)
		var full := level >= 0.999 and not _run
		var glow := (0.5 + 0.5 * sin(_t * 2.4)) if full else 0.0
		for i in 4:
			if full or _run or _lit > 0.0:
				draw_colored_polygon(_drop(at, 2.0 + 3.0 * i + 10.0 * _lit), Color(COL, (0.05 + 0.05 * glow + 0.16 * _lit + (0.05 if _run else 0.0)) * (1.0 - 0.2 * i)))
		var shape := _drop(at)
		draw_colored_polygon(shape, Color(0.02, 0.04, 0.06, 0.5))
		if level > 0.004:
			# as far up as it is, its top never quite still
			var top := at.y + R - (R * 2.95) * level
			var water := PackedVector2Array([at + Vector2(-R * 2.0, R * 2.0)])
			for i in 9:
				var x := lerpf(-R * 1.2, R * 1.2, float(i) / 8.0)
				water.append(Vector2(at.x + x, top + (0.0 if full else 1.1 * sin(_t * 3.1 + x * 0.35))))
			water.append(at + Vector2(R * 2.0, R * 2.0))
			for poly in Geometry2D.intersect_polygons(shape, water):
				if poly.size() > 2:
					draw_colored_polygon(poly, COL.lerp(Color.WHITE, 0.2 * glow + 0.6 * _lit) if full or _run else Color(COL, 0.62))
		var rim := PackedVector2Array(shape)
		rim.append(shape[0])
		draw_polyline(rim, Color(1.0, 0.45, 0.35, 0.9) if _no > 0.0 else Color(0.86, 0.93, 0.98, 0.9 if full or _run else 0.42), 1.6, true)
		if full:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.92, 0.94, 0.97, 0.9)
			sb.set_corner_radius_all(2)
			draw_style_box(sb, Rect2(at.x + R + 8.0, at.y - 8.0, 16.0, 16.0))
			draw_string(H.display(0), Vector2(at.x + R + 8.0, at.y + 5.5), "C", HORIZONTAL_ALIGNMENT_CENTER, 16.0, 14, Color(0.05, 0.05, 0.06))

# Rich text set like the labels (the thin dark edge), sizing itself to its text:
# mixed sizes in it share one baseline, which a row of labels cannot promise.
static func rich(f: Font) -> RichTextLabel:
	var r := RichTextLabel.new()
	Build.props(r, {
		mouse_filter = Control.MOUSE_FILTER_IGNORE, bbcode_enabled = true, fit_content = true,
		scroll_active = false, autowrap_mode = TextServer.AUTOWRAP_OFF, clip_contents = false,
	})
	r.add_theme_font_override("normal_font", f)
	r.add_theme_color_override("default_color", INK)
	r.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.6))
	r.add_theme_constant_override("outline_size", 2)
	return r
