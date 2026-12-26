extends CanvasLayer
# The Bad Man's taunt (2026-12-07, asked for: on any rush of his that is not
# blocked, flash "TAG / ME / BEFORE / I / TAG / YOU" in front of your face, "as
# if a taunt from the bad man - in actuality its a game hint that they need to
# melee him", fitting the horror and "not too obviously a tutorial"). badman.gd
# adds one as the first strike of a rush's flurry lands on you. The words come
# one at a time across your eyes in his own white pixels (the stuff of his
# grin): each slammed in and shaking, scrawled off its line, pixels dropping out
# of it, a ghost of it doubled beside it, the screen dimmed round it; the last
# lingers and gutters out. No key is named and nothing says what to do.

const Sfx = preload("res://scripts/sfx.gd")

const WORDS := ["TAG", "ME", "BEFORE", "I", "TAG", "YOU"]
const ON := 0.17            # each word up this long...
const GAP := 0.05           # ...then nothing this long
const LAST := 0.6           # the last lingers, guttering out
const WHITE := Color(0.96, 0.95, 0.9)
const SIZE := 0.034         # a pixel of a word, of the screen's height (narrowed to fit a long word)
const DIM := 0.34           # the screen dimmed round the words
const DROP := 0.07          # the share of a word's pixels out at any moment
const SLAM := 0.18          # a word comes up this much bigger, for its first 0.07 s
const WIDE := 0.62          # no word (slammed) wider than this of the screen

var sound := "bm_tag"       # (BEN's are his own, both of them: badman.gd)
var ink := WHITE

# 5 x 7, one string a row
const GLYPHS := {
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
	"G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".###."],
	"I": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####"],
	"M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
	"T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
}

var _c: Control
var _t := 0.0
var _word := -1             # the word up now (-1: between words)
var _wt := 0.0              # how long it has been up
var _lift: Array = []       # each letter's drift off the line, in pixels of the word
var _tilt := 0.0
var _off := Vector2.ZERO    # the word's place off the middle, of the screen's size
var _ghost := Vector2.ZERO

func _ready() -> void:
	layer = 60                       # (over the HUD and the boss bar, under the cards and menus)
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_c)
	_c.draw.connect(_paint)

func _process(delta: float) -> void:
	_t += delta
	var step := ON + GAP
	var i := int(_t / step)
	var now := -1
	if i < WORDS.size() - 1:
		now = i if fmod(_t, step) < ON else -1
	elif _t < step * float(WORDS.size() - 1) + LAST:
		now = WORDS.size() - 1
	else:
		queue_free()
		return
	if now != _word:
		_word = now
		_wt = 0.0
		if now >= 0:
			_lift.clear()
			for k in (WORDS[now] as String).length():
				_lift.append(randf_range(-0.45, 0.45))
			_tilt = randf_range(-0.07, 0.07)
			_off = Vector2(randf_range(-0.05, 0.05), randf_range(-0.05, 0.04))   # (narrowed to the room a long word leaves, in _paint)
			_ghost = Vector2(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4)).normalized() * randf_range(0.5, 0.9)
			Sfx.play_2d(self, sound, -3.0 if now < WORDS.size() - 1 else 0.0, randf_range(0.85, 1.05) if now < WORDS.size() - 1 else 0.7)
	else:
		_wt += delta
	_c.queue_redraw()

func _paint() -> void:
	var vs := _c.get_viewport_rect().size
	var end := (ON + GAP) * float(WORDS.size() - 1) + LAST
	var dim := clampf(_t / 0.05, 0.0, 1.0) * clampf((end - _t) / 0.3, 0.0, 1.0)
	_c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.0, 0.0, 0.0, DIM * dim))
	if _word < 0:
		return
	var w: String = WORDS[_word]
	var a := randf_range(0.78, 1.0)
	if _word == WORDS.size() - 1:
		# the last one gutters out: flickering more, then gone
		var left := end - _t
		a *= clampf(left / 0.3, 0.0, 1.0)
		if left < 0.35 and randf() < 0.3:
			a *= 0.2
	var cols := w.length() * 6 - 1
	var px := minf(vs.y * SIZE, vs.x * WIDE / (float(cols) * (1.0 + SLAM)))
	var room := maxf(0.0, 0.5 - float(cols) * px * (1.0 + SLAM) / vs.x * 0.5 - 0.02)
	px *= 1.0 + SLAM * maxf(0.0, 1.0 - _wt / 0.07)        # slammed in
	var shake := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * px * 0.1
	var mid := vs * 0.5 + Vector2(clampf(_off.x, -room, room) * vs.x, _off.y * vs.y) + shake
	_c.draw_set_transform(mid, _tilt, Vector2.ONE)
	var o := -Vector2(float(cols), 7.0) * px * 0.5
	var cell := Vector2(px, px) * 0.86                      # (pixels apart, as his face is)
	# now and then a row torn sideways, as a bad signal tears
	var tear: Array = []
	for r in 7:
		tear.append(randf_range(-0.7, 0.7) * px if randf() < 0.12 else 0.0)
	var lit: Array = []
	for li in w.length():
		var g: Array = GLYPHS.get(w[li], [])
		for r in g.size():
			var row: String = g[r]
			for c in row.length():
				if row[c] == "#" and randf() >= DROP:
					lit.append(o + Vector2(float(li * 6 + c) * px + float(tear[r]), (float(r) + float(_lift[li])) * px)
						+ Vector2(randf_range(-0.03, 0.03), randf_range(-0.03, 0.03)) * px)
	# under it a dark halo (it reads on a bright sky), then its ghost, then the word
	var halo := Vector2(px, px) * 0.32
	for p: Vector2 in lit:
		_c.draw_rect(Rect2(p - halo, cell + halo * 2.0), Color(0.0, 0.0, 0.0, 0.4 * a))
	for p: Vector2 in lit:
		_c.draw_rect(Rect2(p + _ghost * px, cell), Color(ink, 0.2 * a))
	for p: Vector2 in lit:
		_c.draw_rect(Rect2(p, cell), Color(ink, a))
	_c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
