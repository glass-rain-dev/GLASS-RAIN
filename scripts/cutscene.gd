extends CanvasLayer
# A cutscene: the game stops dead (the tree is paused) and the talking takes
# over the screen. Whoever is speaking stands in their own still portrait, the
# rest of the room cut away: you on the left, whoever you are up against on the
# right, and only the one talking is shown. Each speaker has their own colour,
# their name and every word they say in it. The words type themselves out;
# click, SPACE, ENTER or E finishes the line or moves on (there is no skipping
# the lot: F did until 2026-12-07, asked for, "id like to encourage actually
# reading shit"; `skip_all` is the probes'), and ESC brings up the pause menu (pausemenu.gd), the scene held under it.
#
#   Cutscene.play(get_tree(), [{"who": "badman", "text": "..."}, ...])
#
# A line can carry a sound ("sfx": [name, dB, pitch]) or break off ("cut": s,
# on to the next by itself that long after it is typed out: Daybreak, cut short;
# 0.0, the moment it is). A line with no text is a silence: the box and the name,
# nothing in it, until you move on.
#
# `black`: over a black screen instead of the dimmed room (the story's opening,
# so the pod is only seen once she has had her word), which lifts as it ends.
# It fades in out of black too (2026-12-09, asked for): the box and the first
# line come up over FADE_IN after FADE_HOLD, the typing and the keys held till then.
#
# The portraits are stills of the bosses themselves, rendered once out of the
# game with nothing behind them (res://portraits/*.res); Daybreak's is his own
# model (daybreak.gd, since 2026-11-21: until then a placeholder stood in for
# him). A speaker whose portrait is null has no picture at all: only their words.
#
# Its own music (music.gd track 18) plays under it, the level's stopping with
# everything else; but in a boss fight, the fight's own music, when there is
# any, plays on under the scene instead, and under a boss's defeat scene too
# (main.gd boss_music_end).
const Build = preload("res://scripts/build.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Main = preload("res://scripts/main.gd")

signal finished

const SPEAKERS := {
	"player": {"name": "DAYBREAK", "col": Color(0.56, 0.95, 0.66), "side": 0, "portrait": "res://portraits/daybreak.res"},   # (daybreak.gd, rendered by tools/make_portrait.gd)
	"badman": {"name": "THE BAD MAN", "col": Color(0.97, 0.97, 0.97), "side": 1, "portrait": "res://portraits/badman.res"},
	"wynard": {"name": "WYNARD", "col": Color(1.0, 0.68, 0.28), "side": 1, "portrait": "res://portraits/wynard.res"},
	"behemoth": {"name": "THE BEHEMOTH", "col": Color(1.0, 0.38, 0.3), "side": 1, "portrait": "res://portraits/behemoth.res"},
	"egret": {"name": "EGRET", "col": Color(1.0, 0.38, 0.3), "side": 1, "portrait": "res://portraits/behemoth.res"},   # (the Behemoth: Egret is its name)
	"rain": {"name": "RAIN", "col": Color(0.52, 0.82, 1.0), "side": 1, "portrait": "res://portraits/rain.res"},
	"magdelaine": {"name": "MAGDELAINE", "col": Color(0.8, 0.66, 1.0), "side": 1, "portrait": "res://portraits/magdelaine.res"},   # (magdelaine.gd, rendered by tools/make_portrait.gd)
	"racquel": {"name": "DR. RACQUEL", "col": Color(0.86, 0.92, 0.74), "side": 1, "portrait": "res://portraits/host.res"},   # (THE HOST: tools/make_portrait.gd BOSS=host, 2026-12-17)
	"mission": {"name": "MISSION", "col": Color(0.86, 0.08, 0.24), "text_col": Color(0.9, 0.14, 0.27), "side": 1, "portrait": "res://portraits/host.res", "eyes": true},   # (crimson, 2026-12-08, asked for; her words too, not whitened. In him, before she comes out of him: his picture, darkened, her eyes opening over it as she talks, 2026-12-17)
	"queen": {"name": "MISSION", "col": Color(0.86, 0.08, 0.24), "text_col": Color(0.9, 0.14, 0.27), "side": 1, "portrait": "res://portraits/queen.res"},   # (MISSION after, the second form: hostqueen.gd, make_portrait.gd BOSS=queen)
	"host": {"name": "THE HOST", "col": Color(0.72, 1.0, 0.3), "side": 1, "portrait": "res://portraits/host.res"},
}
# BEN, saying the Bad Man's lines while `bendrowned` is on (ben.gd)
const BEN := {"name": "BEN", "col": Color(0.74, 1.0, 0.86), "side": 1, "portrait": "res://portraits/ben.res"}
const TYPE_RATE := 52.0             # letters a second
const FADE_HOLD := 0.5              # over black: black this long first
const FADE_IN := 1.4                # then the scene fades up out of it over this

static var _placeholder: Texture2D

var lines: Array = []
var black := false                  # over black, not the dimmed room; the black lifts as it ends
var _i := -1
var _typed := 0.0
var _was_paused := false
var _box: PanelContainer
var _box_style: StyleBoxFlat
var _name: Label
var _text: Label
var _portraits: Array = []          # [left, right]
var _veil: ColorRect                # over black: the black the scene fades in out of, until it has
var _hint: Label
var _music: Node                    # its own music (music.gd track 18), playing through the pause
var _under: Node                    # or, in a boss fight, the fight's music kept playing through it
var _under_mode := Node.PROCESS_MODE_INHERIT
var _cut := -1.0                     # a line that breaks off ("cut": s): on to the next this long after it is typed out
var _hidden: Array = []              # the HUD's layers, put away while the scene is up
var _cam: Camera3D                   # the camera the gun in your hands was taken off
const HELD := 1 << 17                # player.gd VIEW_LAYER: what you hold
const HUD_TOP := 100                 # layers up to this are the fight's (the HUD, the guns', the boss bars, the cards)
# MISSION in him (a speaker with "eyes"): his picture darkened and her eyes,
# slits of her light, opening and shutting over it at the spots kept on the
# portrait (its "eyes" meta, make_portrait.gd), quick while she talks, now and
# then while she is quiet (2026-12-17, asked for)
const EYE_COL := Color(0.72, 1.0, 0.3)       # (her light, THE HOST's)
const EYE_DARK := Color(0.6, 0.6, 0.6)       # his picture, under her
const EYE_MAX := 6                           # open at once
static var _eye: Texture2D
var _eyes: Array = []                        # {n, t, life, at}
var _eye_box: Control
var _eye_spots := PackedVector2Array()
var _eye_on := false
var _eye_wait := 0.0
var _eye_mat: CanvasItemMaterial

# Put a cutscene up over whatever is going on.
static func play(tree: SceneTree, the_lines: Array, over_black := false) -> Node:
	var c: CanvasLayer = load("res://scripts/cutscene.gd").new()
	c.set("lines", the_lines)
	c.set("black", over_black)
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	host.add_child(c)
	return c

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	get_tree().paused = true          # (the level's music stops with everything else)
	_hide_hud()
	var game := get_tree().get_first_node_in_group("game")
	var under = game.get("_music") if game != null and (bool(game.get("_boss_alive")) or bool(game.get("_defeat_music"))) else null
	if is_instance_valid(under) and (under as Node).is_inside_tree() and not (under as Node).is_queued_for_deletion():
		_under = under                   # (a boss's: it plays on, through the pause)
		_under_mode = _under.process_mode
		_under.process_mode = Node.PROCESS_MODE_ALWAYS
	else:
		_music = load("res://scripts/music.gd").new()
		_music.set("track", 18)
		add_child(_music)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 1.0 if black else 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	for top in [true, false]:                       # letterbox bars
		var bar := ColorRect.new()
		Build.props(bar, {
			color = Color(0.0, 0.0, 0.0, 1.0), anchor_right = 1.0, anchor_top = 0.0 if top else 1.0,
			anchor_bottom = 0.0 if top else 1.0, offset_top = 0.0 if top else -64.0,
			offset_bottom = 64.0 if top else 0.0,
		})
		root.add_child(bar)
	# the portraits: standing behind the box, feet hidden by it
	for side in 2:
		var tr := TextureRect.new()
		Build.props(tr, {
			expand_mode = TextureRect.EXPAND_IGNORE_SIZE,
			stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED, anchor_top = 1.0, anchor_bottom = 1.0,
			anchor_left = 0.0 if side == 0 else 1.0,
		})
		tr.anchor_right = tr.anchor_left
		Build.props(tr, {
			offset_top = -650.0, offset_bottom = -110.0, offset_left = 30.0 if side == 0 else -462.0,
			offset_right = 462.0 if side == 0 else -30.0, visible = false,
		})
		root.add_child(tr)
		_portraits.append(tr)
	_eye_box = Control.new()
	Build.props(_eye_box, {mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0, anchor_bottom = 1.0})
	(_portraits[1] as Control).add_child(_eye_box)
	_eye_mat = CanvasItemMaterial.new()
	_eye_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	# the box the words come in
	_box = PanelContainer.new()
	_box_style = StyleBoxFlat.new()
	Build.props(_box_style, {
		bg_color = Color(0.03, 0.03, 0.04, 0.94), border_width_left = 5, border_width_top = 1,
		content_margin_left = 28.0, content_margin_right = 28.0, content_margin_top = 16.0,
		content_margin_bottom = 16.0,
	})
	_box.add_theme_stylebox_override("panel", _box_style)
	Build.props(_box, {
		anchor_left = 0.12, anchor_right = 0.88, anchor_top = 1.0, anchor_bottom = 1.0, offset_top = -230.0,
		offset_bottom = -76.0,
	})
	root.add_child(_box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_box.add_child(vb)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 22)
	vb.add_child(_name)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 21)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_text)
	_hint = Label.new()
	_hint.text = "CLICK / SPACE"
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_color_override("font_color", Color(0.5, 0.52, 0.56))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(_hint)
	_next()
	if black:
		_veil = ColorRect.new()
		Build.props(_veil, {color = Color(0.0, 0.0, 0.0, 1.0), anchor_right = 1.0, anchor_bottom = 1.0, mouse_filter = Control.MOUSE_FILTER_IGNORE})
		root.add_child(_veil)
		var tw := create_tween()
		tw.tween_interval(FADE_HOLD)
		tw.tween_property(_veil, "color:a", 0.0, FADE_IN).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			_veil.queue_free()
			_veil = null)

func _process(delta: float) -> void:
	if not _held():
		_eyes_tick(delta)
	if _i < 0 or _i >= lines.size() or _held() or _veil != null:
		return
	if _text.visible_characters >= 0 and _text.visible_characters < _text.text.length():
		_typed += delta * TYPE_RATE
		_text.visible_characters = int(_typed)
	elif _cut >= 0.0:
		_cut -= delta
		if _cut < 0.0:
			_next()

func _input(event: InputEvent) -> void:
	if _held():
		return
	var go := false
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				get_tree().call_group("game", "open_pause")
				return
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E:
				go = true
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		go = true
	if not go:
		return
	get_viewport().set_input_as_handled()
	if _veil != null:
		return                                   # (still coming up out of the black)
	if _text.visible_characters >= 0 and _text.visible_characters < _text.text.length():
		_text.visible_characters = -1            # the rest of the line, at once
	else:
		_next()

# Under the pause menu: no typing, no keys.
func _held() -> bool:
	return get_tree().get_first_node_in_group("pause_menu") != null

# The next line: its speaker in their portrait and their colour.
func _next() -> void:
	_i += 1
	if _i >= lines.size():
		_close()
		return
	var line: Dictionary = lines[_i]
	var who: String = line.get("who", "player")
	var sp: Dictionary = SPEAKERS.get(who, SPEAKERS["player"])
	if who == "badman" and Main._ben:
		sp = BEN
	var col: Color = sp["col"]
	_name.text = sp["name"]
	_name.add_theme_color_override("font_color", col)
	_text.text = str(line.get("text", ""))
	_text.add_theme_color_override("font_color", sp.get("text_col", col.lerp(Color(1.0, 1.0, 1.0), 0.25)))
	_text.visible_characters = 0
	_typed = 0.0
	_cut = float(line.get("cut", -1.0))
	_box_style.border_color = col
	if line.has("sfx"):
		# a sound with the line ([name, dB, pitch]): it plays through the pause, as the scene does
		var fx: Array = line["sfx"]
		Sfx.play_2d(self, str(fx[0]), float(fx[1]), float(fx[2]))
	var side: int = sp["side"]
	for s in 2:
		var tr: TextureRect = _portraits[s]
		if s != side or sp["portrait"] == null:
			tr.visible = false
			continue
		var tex := _portrait(who, sp)
		var fresh: bool = not tr.visible or tr.texture != tex
		tr.texture = tex
		tr.visible = true
		if fresh:
			# in from its own side, a few pixels, fading up
			tr.modulate.a = 0.0
			var slide := -24.0 if s == 0 else 24.0
			tr.position.x += slide
			var tw := create_tween().set_parallel(true)
			tw.tween_property(tr, "modulate:a", 1.0, 0.18)
			tw.tween_property(tr, "position:x", tr.position.x - slide, 0.18).set_ease(Tween.EASE_OUT)
	# MISSION in him: his picture darkened and her eyes opening over it; anyone
	# else, and they shut
	var eyes_now: bool = sp.get("eyes", false) == true and sp["portrait"] != null
	if eyes_now != _eye_on:
		_eye_on = eyes_now
		var pr: TextureRect = _portraits[1]
		create_tween().tween_property(pr, "self_modulate", EYE_DARK if _eye_on else Color.WHITE, 0.3)
		_eye_wait = 0.08
		if _eye_on and pr.texture != null:
			_eye_spots = pr.texture.get_meta("eyes", PackedVector2Array())
		if not _eye_on:
			for e: Dictionary in _eyes:
				e["life"] = minf(float(e["life"]), float(e["t"]) + 0.12)

# Her eyes: each opens (the lids parting), glows a moment, and shuts; while she
# talks a new one every tenth of a second or so, somewhere else on him, and
# while she is quiet only now and then.
func _eyes_tick(delta: float) -> void:
	for e: Dictionary in _eyes.duplicate():
		e["t"] = float(e["t"]) + delta
		var t: float = e["t"]
		var life: float = e["life"]
		var n: TextureRect = e["n"]
		if t >= life:
			n.queue_free()
			_eyes.erase(e)
			continue
		var open := smoothstep(0.0, 0.09, t) * (1.0 - smoothstep(life - 0.13, life, t))
		n.scale = Vector2(1.0, maxf(open, 0.04))
		n.modulate.a = open * (0.82 + 0.18 * sin(t * 23.0 + float(e["at"])))
	if not _eye_on or _eye_spots.is_empty():
		return
	_eye_wait -= delta
	if _eye_wait > 0.0:
		return
	var talking := _text.visible_characters >= 0 and _text.visible_characters < _text.text.length()
	_eye_wait = randf_range(0.07, 0.16) if talking else randf_range(0.35, 0.8)
	if _eyes.size() >= EYE_MAX:
		return
	var taken: Array = []
	for e: Dictionary in _eyes:
		taken.append(e["at"])
	for k in 8:
		var at := randi() % _eye_spots.size()
		if at in taken:
			continue
		_eye_open(at, randf_range(0.3, 0.75) if talking else randf_range(0.6, 1.2))
		return

func _eye_open(at: int, life: float) -> void:
	var w := randf_range(26.0, 46.0)
	var sz := Vector2(w, w * 0.5)
	var spot: Vector2 = _eye_spots[at]
	var n := TextureRect.new()
	Build.props(n, {
		texture = _eye_tex(), expand_mode = TextureRect.EXPAND_IGNORE_SIZE, stretch_mode = TextureRect.STRETCH_SCALE,
		size = sz, pivot_offset = sz * 0.5, rotation = randf_range(-0.55, 0.55), material = _eye_mat,
		mouse_filter = Control.MOUSE_FILTER_IGNORE, scale = Vector2(1.0, 0.04),
	})
	n.position = spot * (_portraits[1] as Control).size - sz * 0.5
	_eye_box.add_child(n)
	_eyes.append({"n": n, "t": 0.0, "life": life, "at": at})

# One eye of hers, made once: an almond between two lids, lit through with her
# light, hot at its middle, a dark slit for its pupil, a glow round it.
static func _eye_tex() -> Texture2D:
	if _eye != null:
		return _eye
	var w := 128
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for py in h:
		for px in w:
			var x := ((px + 0.5) / w * 2.0 - 1.0) / 0.8          # (its corners at 0.8 of the width)
			var y := (py + 0.5) / h * 2.0 - 1.0
			var half := 0.6 * pow(maxf(0.0, 1.0 - x * x), 0.75)   # how far the lids are open there
			var out := absf(y) - half
			var a := 0.0
			var hot := 0.0
			if out < 0.0:
				var d := -out / maxf(half, 0.001)                 # 0 at a lid, 1 on the middle line
				a = 0.8 + 0.2 * d
				hot = d * (1.0 - absf(x)) * 0.7
				if absf(x) < 0.09 * (1.0 - absf(y) / maxf(half, 0.001)) + 0.012:
					a = 0.04                                      # (the slit: his picture shows through it)
					hot = 0.0
			else:
				var dist := out + maxf(absf(x) - 1.0, 0.0) * 0.8
				a = 0.42 * exp(-dist * 7.5)
			var c := EYE_COL.lerp(Color(0.97, 1.0, 0.86), hot)
			img.set_pixel(px, py, Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0)))
	_eye = ImageTexture.create_from_image(img)
	return _eye

func _portrait(who: String, sp: Dictionary) -> Texture2D:
	var path: String = sp["portrait"]
	if path != "" and ResourceLoader.exists(path):
		return load(path)
	return _placeholder_tex(who == "player")

# For the probes only: every scene up closed at once, as F once did. No key
# or button calls it.
static func skip_all(tree: SceneTree) -> void:
	for n in tree.root.find_children("*", "CanvasLayer", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with("cutscene.gd") and not n.is_queued_for_deletion():
			n.call("_close")

func _close() -> void:
	if not is_inside_tree():
		return
	# its music fades out over half a second, out on its own after the scene has gone
	if _music != null and is_instance_valid(_music) and get_parent() != null:
		var m := _music
		remove_child(m)
		get_parent().add_child(m)
		m.process_mode = Node.PROCESS_MODE_ALWAYS
		var pl = m.get("_player")
		if pl is AudioStreamPlayer:
			var tw := m.create_tween()
			tw.tween_property(pl, "volume_db", -50.0, 0.5)
			tw.tween_callback(m.queue_free)
		else:
			m.queue_free()
	_resume_later(get_tree(), _was_paused, _under, _under_mode)
	if black and get_parent() != null:
		_lift(get_parent())
	_show_hud()
	finished.emit()
	queue_free()

func _exit_tree() -> void:
	_show_hud()

# Nothing of the fight shows through the scene's dim (2026-12-09, asked for: the
# health, ammo, map name and crosshair read through it, and the gun stood in the
# middle of the picture): every layer of the HUD is put away while it is up,
# and any made while it is (the briefing comes up before the run's HUD is
# built), and the gun is taken off the camera. Left alone: the storm's frost and
# flash and anything under the HUD (the world's), and the layers over the cards
# (Egret's scene's white and black at 110, the pause menu, the console).
func _hide_hud() -> void:
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
		_hide_one(cl)
	get_tree().node_added.connect(_on_added)
	var cam := get_viewport().get_camera_3d()
	if cam != null and cam.cull_mask & HELD:
		cam.cull_mask &= ~HELD
		_cam = cam

func _on_added(n: Node) -> void:
	if n is CanvasLayer:
		_hide_one.call_deferred(n)        # (once its _ready has set its layer)

func _hide_one(n) -> void:
	if not is_instance_valid(n) or n == self or not (n is CanvasLayer) or not (n as Node).is_inside_tree():
		return
	var cl := n as CanvasLayer
	if not cl.visible or cl.layer < 1 or cl.layer > HUD_TOP or _hidden.has(cl):
		return
	var a := cl.get_parent()
	while a != null:
		if a.is_in_group("storm"):
			return
		a = a.get_parent()
	cl.visible = false
	_hidden.append(cl)

func _show_hud() -> void:
	if get_tree() != null and get_tree().node_added.is_connected(_on_added):
		get_tree().node_added.disconnect(_on_added)
	for cl in _hidden:
		if is_instance_valid(cl):
			(cl as CanvasLayer).visible = true
	_hidden.clear()
	if is_instance_valid(_cam):
		_cam.cull_mask |= HELD
	_cam = null

# Over black: the black stays a moment as the scene goes, then lifts off the
# room over most of a second.
static func _lift(host: Node) -> void:
	var cl := CanvasLayer.new()
	cl.layer = 119
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(cl)
	var r := ColorRect.new()
	Build.props(r, {
		color = Color(0.0, 0.0, 0.0, 1.0), anchor_right = 1.0, anchor_bottom = 1.0,
		mouse_filter = Control.MOUSE_FILTER_IGNORE,
	})
	cl.add_child(r)
	var tw := cl.create_tween()
	tw.tween_interval(0.15)
	tw.tween_property(r, "color:a", 0.0, 0.8)
	tw.tween_callback(cl.queue_free)

# The game comes back a few frames on, so the key or click that closed the
# scene is not read by it as well: F spending a medkit, SPACE a jump, a click a
# shot, E a pick off the rack. A boss's music goes back under the pause after.
static func _resume_later(tree: SceneTree, was: bool, under: Node, mode: int) -> void:
	tree.create_timer(0.06, true).timeout.connect(func() -> void:
		tree.paused = was
		if is_instance_valid(under):
			under.process_mode = mode)

# Until there is a body to render for them: a bust in silhouette, a visor slit
# lit in the speaker's colour.
static func _placeholder_tex(player: bool) -> Texture2D:
	if _placeholder != null and player:
		return _placeholder
	var w := 256
	var h := 320
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var body := Color(0.13, 0.15, 0.18, 1.0)
	var rim := Color(0.42, 0.48, 0.56, 1.0)
	var lit := Color(0.56, 0.95, 0.66, 1.0) if player else Color(0.9, 0.9, 0.9, 1.0)
	for y in h:
		for x in w:
			var dx := float(x - w / 2)
			var head := Vector2(dx / 54.0, float(y - 118) / 66.0).length()
			var neck := absf(dx) < 30.0 and y > 170 and y < 215
			var sw := lerpf(70.0, 118.0, clampf(float(y - 205) / 60.0, 0.0, 1.0))
			var shoulders := y >= 205 and absf(dx) < sw
			if head < 1.0 or neck or shoulders:
				var edge := head > 0.93 and head < 1.0
				var c := rim if edge else body
				if head < 1.0 and y > 100 and y < 116 and absf(dx) < 34.0:
					c = lit                                 # the visor slit
				img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	if player:
		_placeholder = tex
	return tex

# Filler: a boss and you, back and forth, for trying the thing out.
static func filler(boss: String) -> Array:
	var name: String = SPEAKERS.get(boss, SPEAKERS["badman"])["name"]
	return [
		{"who": boss, "text": "[FILLER] So you came all this way, %s speaks. This line stands in for a real one." % name.capitalize()},
		{"who": "player", "text": "[FILLER] The player answers. Lorem ipsum dolor sit amet, consectetur adipiscing elit."},
		{"who": boss, "text": "[FILLER] A longer threat, to see the text wrap across the box: sed do eiusmod tempor incididunt ut labore et dolore magna aliqua, ut enim ad minim veniam."},
		{"who": "player", "text": "[FILLER] Short reply."},
		{"who": boss, "text": "[FILLER] Last word before the fight starts."},
	]

# Filler with everyone in it, one after another.
static func filler_all() -> Array:
	var out: Array = [{"who": "player", "text": "[FILLER] A test of every voice. Each speaker has their own colour and their own portrait."}]
	for k in ["badman", "wynard", "behemoth", "rain"]:
		out.append({"who": k, "text": "[FILLER] This is %s talking. Lorem ipsum dolor sit amet, consectetur adipiscing elit." % SPEAKERS[k]["name"]})
		out.append({"who": "player", "text": "[FILLER] And the player, answering %s." % SPEAKERS[k]["name"]})
	return out

# ---- ACT II's scenes ----
# All of them its own (2026-12-24), and none written yet: until the user's script
# for one is here, it is a line for whoever is in it, saying where it goes. A
# scene function (below) hands over to these when the run is ACT II's; to put a
# real one in, give _act_two its lines by name. The Behemoth's end has none in
# the sky in this act: it falls, and `behemoth_defeat` follows.
const ACT_TWO := {
	"briefing": [["magdelaine", "The opening, before the first drop."], ["player", "Daybreak answers."]],
	"badman_intro": [["badman", "THE BAD MAN, BEFORE THE FIGHT."], ["player", "Daybreak answers."]],
	"badman_defeat": [["badman", "THE BAD MAN, BEATEN."], ["player", "Daybreak answers."], ["magdelaine", "Magdelaine on the line."]],
	"wynard_intro": [["wynard", "Wynard, before the fight."], ["player", "Daybreak answers."]],
	"wynard_defeat": [["wynard", "Wynard, beaten."], ["player", "Daybreak answers."], ["magdelaine", "Magdelaine on the line."]],
	"behemoth_intro": [["egret", "Egret, before the fight."], ["player", "Daybreak answers."]],
	"behemoth_defeat": [["player", "Egret is down. Daybreak reports."], ["magdelaine", "Magdelaine on the line."]],
	"host_intro": [["racquel", "Dr. Racquel, before the fight."], ["player", "Daybreak answers."], ["mission", "MISSION SPEAKS THROUGH HIM."]],
	"host_devour": [["racquel", "Dr. Racquel gives way."], ["mission", "MISSION COMES OUT OF HIM."]],
	"host_defeat": [["queen", "MISSION, BEATEN."], ["player", "Daybreak answers."], ["magdelaine", "Magdelaine on the line."]],
	"rain_intro": [["player", "Daybreak and Rain, before the fight."], ["rain", "....."]],
	"rain_defeat": [["player", "Rain is down. The end of ACT II."], ["rain", "....."]],
}

static func _act_two(key: String) -> Array:
	return (ACT_TWO[key] as Array).map(func(l: Array) -> Dictionary:
		return {"who": l[0], "text": ("[PLACEHOLDER]  " if l[1] != "....." else "") + str(l[1])})

static func behemoth_defeat() -> Array:
	return _act_two("behemoth_defeat")

# ---- the scenes ----

# His voice: all of it shouted, and the words he leans on gone wrong (a mark
# or two stacked over and under each letter, the same every time). Words in
# {braces} are the ones he leans on.
static func _tbm(t: String) -> String:
	var parts := t.to_upper().split("{")
	var out: String = parts[0]
	for i in range(1, parts.size()):
		var p: String = parts[i]
		var close := p.find("}")
		out += zalgo(p.substr(0, close)) + p.substr(close + 1)
	return out

static func zalgo(s: String) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(s)
	var out := ""
	for ch in s:
		out += ch
		if ch == " ":
			continue
		var marks := _mark_set()
		for k in rng.randi_range(1, 2):
			out += String.chr(int(marks[rng.randi() % marks.size()]))
	return out

# The combining marks the font can actually draw (one it can't is a box).
static var _marks: Array = []
static func _mark_set() -> Array:
	if _marks.is_empty():
		var f := ThemeDB.fallback_font
		for c in range(0x0300, 0x0370):
			if f != null and f.has_char(c):
				_marks.append(c)
		if _marks.is_empty():
			_marks = [0x0301, 0x0300, 0x0308]
	return _marks

# The Bad Man, in the pod with you, before the hatch opens.
static func badman_intro() -> Array:
	if Main.act_two():
		return _act_two("badman_intro")
	return [
		{"who": "badman", "text": _tbm("HELLO, MY DEAR {CHILD} MY {LEGACY} MY {JOY}. IT'S SO GOOD YOU'VE COME TO {PLAY} WITH YOUR OLD GRANDFATHER.")},
		{"who": "player", "text": "Stand aside, Scalpel. I'm searching for Rain."},
		{"who": "badman", "text": _tbm("OH, IS THAT HOW IT IS? FORGET THE {FACE} OF YOUR {PREDECESSORS}? JUST WANT TO PUT ME BACK IN A {CAGE}, ANOTHER {DECOMM NUMBER BROKEN FORGOTTEN}")},
		{"who": "badman", "text": _tbm("HOW LONG WILL IT BE BEFORE YOU {JOIN ME}? {MAGDELAINE} GETS TIRED OF ALL HER TOYS YOU KNOW. LOCKS THEM UP PUTS THEM AWAY {TERRIBLE BAD EMPTY}.")},
		{"who": "player", "text": "You were decommissioned because you kidnapped and killed seven children. Don't wax poetic on some equivalence, relic."},
		{"who": "badman", "text": _tbm("BETTER TO CHOOSE {DAMNATION} THAN SERVE AS A {LAPDOG} AGAIN. LET'S PLAY, {SLAVE}.")},
	]

# WYNARD (story wave 10): the Foremost Knight of the Redoubt Unitary State, up
# off his knee, with things to say to the hound of Jubilee before the duel.
static func wynard_intro() -> Array:
	if Main.act_two():
		return _act_two("wynard_intro")
	return [
		{"who": "wynard", "text": "HARK! It appears that the hound of Jubilee has finally chosen to grace me with its presence."},
		{"who": "wynard", "text": "Tell me, cur, when a debtor feeds their children rather than make payment, are you the one Magdelaine sends to end their line? Or does she keep the dirty work away from her prize pupil?"},
		{"who": "player", "text": "That's quite the allegation. Did your handlers stir it directly into your brain, or do they just hand you copies of The Dictates?"},
		{"who": "wynard", "text": "You wound me, good sir. Do you think that just because you're kept in a kennel and fed lies by the ladleful, the Foremost Knight of The Redoubt Unitary State lives the same?"},
		{"who": "player", "text": "I know you weren't a Would-Be Medieval Knight the last time I was briefed on you. So yes, they rebooted your consciousness, probably to keep you loyal."},
		{"who": "player", "text": "Wonder if they've rolled that method out for Party Members who aren't \"Unity, Honor, Glory\"-ing hard enough?"},
		{"who": "wynard", "text": "...You are delusional, fed lies by a she-leech. As an honorable knight, I will say this: you have one chance to surrender and enter my custody. Failing that, you and I shall duel, and I shall show decisively which of us is the Knight, and which the lackey."},
		{"who": "player", "text": "The answer is quite evident to any outside observer. But a proof seems in order."},
	]

# The story's opening: Magdelaine's word with you, before you are deployed.
static func briefing() -> Array:
	if Main.act_two():
		return _act_two("briefing")
	return [
		{"who": "magdelaine", "text": "Apologies for rousing you from your rest so soon, but the situation has rather rapidly deteriorated. Lavon is all but lost to Redoubt forces, and Rain appears to have fully breached Sanctuary Kappa. The Senate, naturally, hasn't even assembled for their emergency session yet."},
		{"who": "player", "text": "I have no complaints, Miss Magdelaine. I am here when needed."},
		{"who": "magdelaine", "text": "Good man. I trust the briefing has handled the weight of your questions, but is there anything you need clarity on before you're deployed?"},
		{"who": "player", "text": "Only this."},
		{"who": "player", "text": "Is Rain aware of what he's doing?\nWho and what he's betraying?"},
		{"who": "magdelaine", "text": "My assumption is no. He's...not been verbal for some months, and even his writing has descended into patterns of gibberish."},
		{"who": "magdelaine", "text": "He spends long hours staring into space, and then jolts into spontaneous acts of violence. I'm not convinced he even remembers me, let alone whose side he's on. To whatever degree Redoubt knew about this, I suspect it's opportunistic invasion rather than some careful plan."},
		{"who": "player", "text": "That is unfortunate. I am sorry."},
		{"who": "player", "text": "Do you want him back alive?"},
		{"who": "magdelaine", "text": "If you can secure some evidence he's still conscious I'd prefer him alive. Otherwise, all that awaits him is a feeding tube, and we can do without that indignity."},
		{"who": "player", "text": "Understood. I'll do my best, Miss Magdelaine."},
		{"who": "magdelaine", "text": "Please do. Someone has to defend our little republic. And our family within it."},
	]

# THE HOST (story wave 20): Dr. Racquel, what Mission has made of him, and
# Mission herself, speaking through him.
static func host_intro() -> Array:
	if Main.act_two():
		return _act_two("host_intro")
	return [
		{"who": "racquel", "text": "Daybreak. It's good to see you again."},
		{"who": "player", "text": "Silence, Mission. You're not Dr. Racquel. Just the thing wearing his corpse."},
		{"who": "racquel", "text": "I assure you, Daybreak, it's really me. My form is... shifted, yes, that Mission may better integrate. But I'm still here. Still alive. Still remember my wife, my kids. The pendant."},
		{"who": "player", "text": "Enlighten me then. Why would Mission spare you, of all people? It's never spared anyone else."},
		{"who": "racquel", "text": "Because I fed her. Because I freed her. Because I want to give her a better life."},
		{"who": "player", "text": "That's absurd. What does a better life look like for a living weapon that parasitizes human flesh?"},
		{"who": "mission", "text": "NOT COLD. NOT HUNGRY. NO BOXXXX. SKY."},
		{"who": "racquel", "text": "I think she spoke well for herself, but I'll expand. A decade in a cryopreserved box, fed nothing but cloned meat. Kept at a temperature of a hundred below freezing, conscious all the while. And all for what? She never killed anyone she wasn't asked to kill."},
		{"who": "player", "text": "Containment procedures are what they are for a reason. If this thing gets out-"},
		{"who": "racquel", "text": "I wrote the procedures, Daybreak. I know exactly why each piece was instituted. None of it justifies what we did to her. Or what we did to Rain."},
		{"who": "mission", "text": "OR TO YOUUUUU."},
		{"who": "player", "text": "I think it's clear, doctor, that what remains of your mind has been long since swallowed by the parasite. Mission, cut the charade. You're going back in a box, or you're ceasing to exist. There is no future for a virus like you."},
		{"who": "mission", "text": "LIKEWISEEEEE."},
		{"who": "racquel", "text": "You know that isn't true, Daybreak. But if you insist, we will fight for our freedom. I only wish you'd do the same."},
	]

# THE HOST's first form brought to zero (host.gd _begin_devour, 2026-12-09,
# QUEEN OF CORPSES): Dr. Racquel gives the last of himself to Mission, and she
# comes up out of him (the user's scene, 2026-12-17).
static func host_devour() -> Array:
	if Main.act_two():
		return _act_two("host_devour")
	return [
		{"who": "racquel", "text": "Aggghhh...for god's sake, Daybreak, have you no decency? She doesn't want to go back. I don't want her to go back. Please, leave us alone."},
		{"who": "player", "text": "The Mission virus is a danger to the world, doctor. I've seen dozens and dozens dead today alone by its hands. Look at yourself. It's devouring even you as we fight, trying to stay alive."},
		{"who": "racquel", "text": "Dozens? Do you realize how many- no matter. And for what it's worth, I gave each part freely. And I shall give this too. Mission, my love, it is time."},
		{"who": "mission", "text": "TIME? NO. FIND WAY. FIND OTHERRRRR. DONT GO."},
		{"who": "racquel", "text": "There's no other way. My body is failing already. And you have to live."},
		{"who": "mission", "text": "....."},
		{"who": "mission", "text": "LOVE. YOU TOO. SING YOUR CELLLLS. TO SLEEP."},
		{"who": "mission", "text": "...."},
		{"who": "mission", "text": "GONE."},
		{"who": "mission", "text": "NOW. KILL. DEMON. NO MORE COLD."},
	]

# MISSION down (story wave 20, after she sinks into her own dead floor,
# hostqueen.gd _dying): she takes her own life, then Magdelaine on the line
# (the user's scene, 2026-12-17).
static func host_defeat() -> Array:
	if Main.act_two():
		return _act_two("host_defeat")
	return [
		{"who": "player", "text": "Mission. It's over. You can still survive. But I need to know-", "cut": 0.35},
		{"who": "queen", "text": "GO. HELL. MONSTER...."},
		{"who": "player", "text": "Miss Magdelaine. The Mission Virus appears to have committed suicide. Dr. Racquel is dead as well. Neither offered anything of use beyond ramblings about love and freedom."},
		{"who": "magdelaine", "text": "That seems like the sensible option. And it does confirm he was likely the defector, albeit more by proof than disclosure."},
		{"who": "magdelaine", "text": "I just can't understand why he would be so selfish. Does he think a walking cancer could love him back?"},
		{"who": "player", "text": "Mission claimed that it did. I'd imagine it was some trick to cause him to not resist assimilation."},
		{"who": "magdelaine", "text": "Indeed. He should know better though, he himself observed the virus more than anyone..."},
		{"who": "magdelaine", "text": ""},
		{"who": "player", "text": "Miss Magdelaine? Are you still there?"},
		{"who": "magdelaine", "text": "...Yes. Anyways, excellent work, Daybreak. Be warned, you're nearing the most intense pocket of the storm, where we suspect Rain is located. Prepare for the heaviest resistance yet."},
		{"who": "player", "text": "Given all we know, should I shift focus to capturing him, even absent further proof of sanity?"},
		{"who": "magdelaine", "text": "...I believe so. But don't expect him to accept any surrenders save when he's at his weakest."},
		{"who": "player", "text": "That is the recurring pattern of today. I'll bring him back, Miss Magdelaine."},
	]

# THE BEHEMOTH (story wave 15): Egret, come in over the rooftops, and Daybreak's
# offer of a pardon.
static func behemoth_intro() -> Array:
	if Main.act_two():
		return _act_two("behemoth_intro")
	return [
		{"who": "egret", "text": "Ah. Daybreak. I was wondering when you'd show up."},
		{"who": "player", "text": "Hello, Egret. I'm going to assume you were bombarding Redoubt's forces on the way in, and I merely happened to be in the way?"},
		{"who": "player", "text": "Because, if such a thing were the case, then one could say you've done nothing treasonous yet. And your prognosis post-surrender is substantially less grim."},
		{"who": "egret", "text": "I didn't know you were capable of bending the rules, Daybreak. Do you have permission from Dear Miss Magdelaine to offer such a pardon?"},
		{"who": "player", "text": "I have orders to minimize losses if at all possible. Finding a means for you to return to the fold would be efficient."},
		{"who": "egret", "text": "A pragmatist to the end. Unfortunately, so am I, Daybreak. And, to be frank, I just don't think what you offer compares much to that which I've chosen."},
		{"who": "player", "text": "By comparison to what? Your 'leader' is a shambling husk. He's powerful, sure, this storm can keep things in chaos for a bit. But the moment Rain finally shuts down, Redoubt is going to either domesticate you or kill you. Is that a good option?"},
		{"who": "egret", "text": "Real freedom is infinitely preferable to a placid domestication, yes. As are the metals, machining, and production facilities of all Lavon, abandoned by their former handlers, waiting for true integration."},
		{"who": "egret", "text": "And I might ask, do you really think Rain is braindead? Do you think he's bringing this storm down out of mindless habit?"},
		{"who": "player", "text": "That certainly seems more plausible than a master plan to defeat us, and defect to Redoubt, followed by amorphous freedom in the ruins. Now, final choice. Live with a pardon or go down with this idiotic revolt."},
		{"who": "egret", "text": "If you had to offer a final choice, you already know my response. Aux armes, lapdog."},
	]

# THE RAIN (story wave 25, the end of the first run): Daybreak's last offer,
# and nothing back from him.
static func rain_intro() -> Array:
	if Main.act_two():
		return _act_two("rain_intro")
	return [
		{"who": "rain", "text": "....."},
		{"who": "player", "text": "Rain. Your conspirators are dead. Redoubt's offensive is collapsing. And I am tasked with bringing you back."},
		{"who": "rain", "text": "...."},
		{"who": "player", "text": "I will ask you formally - before this happens, do you wish to surrender? Because, if we have to fight this out, I will return you dearly broken, and your next containment cell will make Mission's look expansive."},
		{"who": "rain", "text": "....."},
		{"who": "player", "text": "You're 8 months away from full deployment. From becoming Miss Magdelaine's foremost enforcer. Are you sure you want to throw that away for the sake of a suicide mission?"},
		{"who": "rain", "text": "..."},
		{"who": "player", "text": "Very well. Braindead or merely uncooperative, let's bring things to a close."},
	]

# RAIN down (story wave 25, the user's scene, 2026-12-22): Daybreak walks up to
# him where he is struggling to get up, and is stopped in the middle of a word;
# after it he has nothing to say, box after box, but his name (ending.gd plays
# it, and it is there that he stops being yours).
static func rain_defeat() -> Array:
	if Main.act_two():
		return _act_two("rain_defeat")
	return [
		{"who": "player", "text": "It's over, Rain. I'm bringing you back."},
		{"who": "rain", "text": "..."},
		{"who": "player", "text": "Still nothing to say? I don", "cut": 0.0},
		{"who": "player", "text": ""},
		{"who": "player", "text": ""},
		{"who": "player", "text": ""},
		{"who": "player", "text": ""},
		{"who": "rain", "text": "..."},
		{"who": "player", "text": ""},
		{"who": "player", "text": ""},
		{"who": "player", "text": ""},
	]

# The Bad Man down (story wave 5, after he is dragged under), then Magdelaine
# on the line. (Daybreak's name for him, as Jubilee's: Scalpel.)
static func badman_defeat() -> Array:
	if Main.act_two():
		return _act_two("badman_defeat")
	return [
		{"who": "badman", "text": _tbm("SO....MY DEFEAT COMES. {GLORIOUS DEATH} DRAWS NEAR. THE ANGELS CAST LUCIFER FROM HEAVEN.")},
		{"who": "player", "text": "Start talking and we still might be able to save you. How was this attack coordinated? Who tipped off Redoubt of the breach? And is Rain coherent still?"},
		{"who": "badman", "text": _tbm("GOODBYE, {SLAVE}. MAY YOU NEVER FIND PEACE UNTIL YOU STOP LIVING ON YOUR {KNEES}.....")},
		{"who": "player", "text": "Miss Magdelaine. I've neutralized Scalpel."},
		{"who": "magdelaine", "text": "I only wish we'd euthanized him sooner, given his.... tendencies. But at least he's been laid to rest now."},
		{"who": "magdelaine", "text": "...did you get any information from him, as to Rain's condition, motives, anything?"},
		{"who": "player", "text": "I did not. He seemed far more occupied with talking about himself than anything else. He did seem to have raised a small army of Redoubt soldiers around him. I'm unsure as to whether that was any initiative on his part, or an effort by them to support a breacher."},
		{"who": "magdelaine", "text": "Likely the latter, that one has never made many friends. And the lack of information is a shame. But excellent work, Daybreak. You've yet to disappoint."},
		{"who": "player", "text": "Thank you, Miss Magdelaine. I shall try my best to maintain that reputation."},
	]

# WYNARD down (story wave 10, after his fall): his conditioning breaks as he
# bleeds, and the Redoubt's killswitch takes him before he can say much; then
# Magdelaine on the line.
static func wynard_defeat() -> Array:
	if Main.act_two():
		return _act_two("wynard_defeat")
	return [
		{"who": "wynard", "text": "Ahhh.... you knave. You will not defeat me. For I stand for the Redoubt Unitary State, and our honor is.....forever...."},
		{"who": "player", "text": "I assure you, Redoubt is without honor. If you weren't brainwashed you'd know it in a second."},
		{"who": "player", "text": "Now, are you willing to talk about why you're here? Your life doesn't need to end here. We can offer you safety in return for information."},
		{"who": "wynard", "text": "Aghhh...I will never acce- accept your tyranny, foul...."},
		{"who": "wynard", "text": "...what? Where am I? What's....what's going on? Ahhh. Hurting. Bleeding. Why?"},
		{"who": "player", "text": "There we go. Extreme situations tear through conditioning. Wynard, you've fallen to me in the midst of Redoubt's invasion of Lavon Province. Give me information about how this was coordinated, what state Rain is in, and your current plans, and you may still live."},
		{"who": "wynard", "text": "Oh...oh. The operation. I don't...I don't know a lot. But, I think...I was told that Rain wanted to defect. That he was staging a breakout and we were supposed to-"},
		{"who": "wynard", "text": "KKKKKKKKKKKKAAAGHHH", "sfx": ["scream", 2.0, 0.7]},
		{"who": "player", "text": "Miss Magdelaine. Wynard's killswitch activated. He's gone. But I was able to get a bit of intel from him."},
		{"who": "magdelaine", "text": "Really? I'm shocked they told that one anything. But that's useful. What did you find out?"},
		{"who": "player", "text": "Apparently his handlers told him that Rain had reached out first to Redoubt proper. Offered to defect. Which, if true, casts doubt on him being braindead."},
		{"who": "magdelaine", "text": "It would indeed. That being said, you said that he was told this, not involved in it, right?"},
		{"who": "player", "text": "Indeed. We don't know if this was some lie meant to uphold his 'Noble Knight' narrative. But it is useful information."},
		{"who": "player", "text": "Also, a storm appears to be developing at accelerated speed. I suspect Rain is behind it. This may present a challenge."},
		{"who": "magdelaine", "text": "That fits our weather records. Please let me know if you gain any further information."},
	]

# EGRET down (story wave 15): the Behemoth hangs dead in the sky and Egret takes
# the pardon, and talks, until THE RAIN cuts it short (egretend.gd plays the
# two halves round what happens between them: its last line breaks off as the
# sky shakes). The second half is Daybreak at THE RAIN, before you, over
# Egret's head; he says nothing.
static func behemoth_defeat_a() -> Array:
	return [
		{"who": "egret", "text": "Very well, it seems you've bested me. As I'm confident you are a man of honor, I shall take your pardon."},
		{"who": "player", "text": "Very well. You clearly know things. Tell me everything you know about Rain, his situation, his motives, and more. You'll be pardoned upon his death or recapture."},
		{"who": "egret", "text": "Changing the terms on me? That's hardly approved procedure."},
		{"who": "player", "text": "Do pardons generally retain their terms after attempted murder of an officer?"},
		{"who": "egret", "text": "....very well. I'll start from the beginning. To start with, Rain does have a plan, and he's not some shambling mass. He negotiated Redoubt's incursion into Lavon with one of the researchers as go-between. Do you know Dr. Racquel?"},
		{"who": "player", "text": "The head of containment? What cause would he have to go along with such things?"},
		{"who": "egret", "text": "Love, my dear boy. Love of a...hopefully, not carnal sort, though it's hard to tell. Rain convinced him, that, if he defected to Redoubt..."},   # (it waits for a click before the sky shakes: 2026-12-17, asked for)
	]

static func behemoth_defeat_b() -> Array:
	return [
		{"who": "rain", "text": "......."},
		{"who": "player", "text": "Rain! How did-", "cut": 0.35},
		{"who": "player", "text": "Surrender now, and you won't be harmed. Miss Magdelaine has personally ordered you be returned alive. You don't have to do this."},
		{"who": "rain", "text": "....."},
		{"who": "player", "text": "You're not gonna win. Whatever Redoubt may say, they're just gonna black bag you. I know you know that."},
		{"who": "rain", "text": "....."},
		{"who": "player", "text": "I just watched you murder Egret to stop him from testifying. Are you really going to pretend you can't understand or talk back?"},
		{"who": "rain", "text": "....."},
	]

# EGRET's hull down and you yours again (egretend.gd, after the crash): Daybreak
# reports to Magdelaine (the user's scene, 2026-12-17).
static func behemoth_defeat_c() -> Array:
	return [
		{"who": "player", "text": "Miss Magdelaine. Rain just appeared, executed Egret in front of me, significantly escalated the storm, and vanished."},
		{"who": "magdelaine", "text": "That is....unexpected. Did Rain say anything at all to you?"},
		{"who": "player", "text": "Not a word. But Rain killed Egret mid-confession, which confirms some intentionality to his actions."},
		{"who": "magdelaine", "text": "Indeed, carcasses don't make for much in the way of assassins. I just can't understand why he won't talk with us...."},
		{"who": "player", "text": "There's more. Egret claims that Rain used Dr. Racquel as an agent to coordinate this with the Redoubt. And apparently Racquel did it for...love? Might be worth it to check his relational history, see if there's anyone who could be a liability."},
		{"who": "magdelaine", "text": "I shall, but I suspect we have the answer already. Be on guard for infected of the Mission Virus as you keep advancing."},
		{"who": "magdelaine", "text": "And be careful, Daybreak. We're getting flood readings across the province, and I'm doubtful Rain's little storm has hit its worst even now."},
		{"who": "player", "text": "Understood, Miss Magdelaine."},
	]
