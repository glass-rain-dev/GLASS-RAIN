extends CanvasLayer
# The trade, when the story's slots are full: the new pick as a card up top,
# what it could replace as cards under it. Drag the new card onto the one to
# give up and it takes that place. ESC, a right click or KEEP WHAT I HAVE backs
# out, and the pick is not made: the other racks are still open. The tree is
# paused while this is up; the layer runs regardless (main.gd opens and shuts it).

const Hud = preload("res://scripts/hud.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Build = preload("res://scripts/build.gd")

signal chosen(key: String)     # the slot given up, once the new card has landed on it
signal cancelled

const CARD_BG := Color(0.055, 0.06, 0.085, 0.97)
const EDGE := Color(0.62, 0.66, 0.72, 0.3)
const GAP := 14.0
const MID := "▼   DROP IT ON THE ONE IT REPLACES   ▼"
const MID_COL := Color(1.0, 0.66, 0.28, 0.7)
const CARRIED := 0.8           # the new card, picked up: smaller and thinner, so the slot under it shows

var _title := ""
var _hint := ""
var _incoming := {}            # {name, text}
var _slots: Array = []         # [{key, name, text, warn (on the card, over it), verdict (the line above, over it)}]
var _cols := 3
var _card := Vector2(290.0, 104.0)

var _root: Control
var _shade: ColorRect
var _mid: Label
var _new: Panel
var _cards: Array = []         # a Panel per slot, parallel to _slots
var _drag := false
var _grab := Vector2.ZERO
var _home := Vector2.ZERO
var _over := -1
var _done := false

func setup(title: String, hint: String, incoming: Dictionary, slots: Array, cols: int, card: Vector2) -> void:
	_title = title
	_hint = hint
	_incoming = incoming
	_slots = slots
	_cols = cols
	_card = card

func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	Build.props(_root, {
		anchor_right = 1.0, anchor_bottom = 1.0,
		mouse_filter = Control.MOUSE_FILTER_STOP,   # nothing under it hears a click
	})
	add_child(_root)
	_shade = ColorRect.new()
	Build.props(_shade, {
		color = Color(0.01, 0.012, 0.02, 0.0), anchor_right = 1.0, anchor_bottom = 1.0,
		mouse_filter = Control.MOUSE_FILTER_IGNORE,
	})
	_root.add_child(_shade)
	var head := VBoxContainer.new()
	Build.props(head, {
		mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0, anchor_top = 0.08, anchor_bottom = 0.08,
	})
	head.add_theme_constant_override("separation", 0)
	_root.add_child(head)
	var t := Hud.label(_title, 40, Hud.INK, Hud.display(10))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(t)
	var h := Hud.label(_hint, 15, Hud.DIM, Hud.caption(5))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(h)
	# between the new card and the slots: what dropping it does, and, while it
	# is carried over a slot, what that slot's trade costs
	_mid = Hud.label(MID, 13, MID_COL, Hud.caption(6))
	_mid.anchor_right = 1.0
	_mid.anchor_top = 0.27
	_mid.anchor_bottom = 0.27
	_mid.offset_top = _card.y + 17.0
	_mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_mid)
	# the slots, centred under it
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = _cols
	grid.add_theme_constant_override("h_separation", int(GAP))
	grid.add_theme_constant_override("v_separation", int(GAP))
	var cols := mini(_cols, _slots.size())
	var gw := float(cols) * _card.x + float(cols - 1) * GAP
	Build.props(grid, {
		anchor_left = 0.5, anchor_right = 0.5, anchor_top = 0.27, anchor_bottom = 0.27, offset_left = -gw * 0.5,
		offset_right = gw * 0.5, offset_top = _card.y + 50.0,
	})
	_root.add_child(grid)
	for s: Dictionary in _slots:
		var c := _make_card(s, false)
		grid.add_child(c)
		_cards.append(c)
	var back := Button.new()
	Build.props(back, {text = "KEEP WHAT I HAVE   ·   ESC", flat = true, focus_mode = Control.FOCUS_NONE})
	Hud.style(back, 17, Color(0.78, 0.8, 0.84), Hud.display(4))
	back.add_theme_color_override("font_hover_color", Color(1.0, 0.78, 0.42))
	back.add_theme_color_override("font_pressed_color", Color(1.0, 0.62, 0.3))
	for st in ["normal", "hover", "pressed", "focus"]:
		back.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	Build.props(back, {
		anchor_left = 0.5, anchor_right = 0.5, anchor_top = 0.9, anchor_bottom = 0.9, offset_left = -200.0,
		offset_right = 200.0, offset_top = -18.0, offset_bottom = 18.0,
	})
	back.pressed.connect(_cancel)
	_root.add_child(back)
	# the new card last, so it is carried over the slots
	_new = _make_card(_incoming, true)
	_new.anchor_left = 0.5
	_new.anchor_right = 0.5
	_new.anchor_top = 0.27
	_new.anchor_bottom = 0.27
	_new.offset_left = -_card.x * 0.5
	_new.offset_right = _card.x * 0.5
	_new.offset_bottom = _card.y
	_new.pivot_offset = _card * 0.5
	_new.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_new.gui_input.connect(_on_new_input)
	_root.add_child(_new)
	_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.16)
	tw.parallel().tween_property(_shade, "color:a", 0.76, 0.16)
	_blip("marker", -8.0, 0.8)

# A card: the name big, what it does small under it. The new one is edged in
# amber and tagged NEW.
func _make_card(d: Dictionary, fresh: bool) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = _card
	var sb := StyleBoxFlat.new()
	sb.bg_color = CARD_BG
	sb.border_color = Hud.AMBER if fresh else EDGE
	sb.set_border_width_all(2 if fresh else 1)
	sb.set_corner_radius_all(3)
	if fresh:
		sb.shadow_color = Color(1.0, 0.55, 0.15, 0.2)
		sb.shadow_size = 12
	p.add_theme_stylebox_override("panel", sb)
	p.set_meta("box", sb)
	if d.get("locked", false):
		p.modulate.a = 0.4           # (a slot that can't be given up: it says why, and takes nothing)
	var m := MarginContainer.new()
	Build.props(m, {mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0, anchor_bottom = 1.0})
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 16)
	for side in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	p.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 1)
	m.add_child(v)
	if fresh:
		v.add_child(Hud.label("NEW", 11, Hud.AMBER, Hud.caption(6)))
	v.add_child(Hud.label(str(d.get("name", "")), 22, Hud.INK, Hud.display(3)))
	if str(d.get("text", "")) == "":
		return p                   # a bare name (the guns): nothing under it, over a slot or not
	var t := Hud.label(str(d.get("text", "")), 13, Hud.DIM, Hud.caption(3))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	p.set_meta("text", t)
	return p

func _on_new_input(e: InputEvent) -> void:
	if _done or _drag:
		return
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_drag = true
		_home = _new.position
		_grab = mb.global_position - _new.position     # _root sits at the origin: its space is the canvas
		var tw := create_tween()
		tw.tween_property(_new, "scale", Vector2(CARRIED, CARRIED), 0.08)
		tw.parallel().tween_property(_new, "modulate:a", 0.82, 0.08)
		_blip("marker", -12.0, 1.5)

func _input(e: InputEvent) -> void:
	if _done:
		return
	var mb := e as InputEventMouseButton
	if e.is_action_pressed("pause") or (mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT):
		get_viewport().set_input_as_handled()
		_cancel()
		return
	if not _drag or not e is InputEventMouse:
		return
	var at := (e as InputEventMouse).position     # the layer is unscaled: viewport = canvas
	if e is InputEventMouseMotion:
		_new.position = at - _grab
		_hover(_slot_at(at))
	elif mb != null and not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_drag = false
		var i := _slot_at(at)
		if i >= 0:
			_land(i)
		else:
			var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(_new, "position", _home, 0.2)
			tw.parallel().tween_property(_new, "scale", Vector2.ONE, 0.2)
			tw.parallel().tween_property(_new, "modulate:a", 1.0, 0.2)

func _slot_at(at: Vector2) -> int:
	for i in _cards.size():
		if (_cards[i] as Control).get_global_rect().has_point(at):
			return -1 if (_slots[i] as Dictionary).get("locked", false) else i
	return -1

# Carried over a slot: it goes red and says what giving it up costs.
func _hover(i: int) -> void:
	if i == _over:
		return
	if _over >= 0:
		_mark(_over, false)
	_over = i
	if i >= 0:
		_mark(i, true)
		_blip("marker", -16.0, 1.9)
	_mid.text = str((_slots[i] as Dictionary).get("verdict", MID)) if i >= 0 else MID
	_mid.add_theme_color_override("font_color", Hud.BLOOD if i >= 0 else MID_COL)

func _mark(i: int, on: bool) -> void:
	var c: Panel = _cards[i]
	var sb: StyleBoxFlat = c.get_meta("box")
	sb.border_color = Hud.BLOOD if on else EDGE
	sb.set_border_width_all(2 if on else 1)
	if not c.has_meta("text"):
		return
	var t: Label = c.get_meta("text")
	var s: Dictionary = _slots[i]
	t.text = str(s.get("warn", "")) if on else str(s.get("text", ""))
	t.add_theme_color_override("font_color", Hud.BLOOD if on else Hud.DIM)

# Dropped on a slot: it settles into that place, the old card fades under it,
# and then the trade is made.
func _land(i: int) -> void:
	_done = true
	var c: Panel = _cards[i]
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_new, "position", c.global_position, 0.18)
	tw.parallel().tween_property(_new, "scale", Vector2.ONE, 0.18)
	tw.parallel().tween_property(_new, "modulate:a", 1.0, 0.18)
	tw.parallel().tween_property(c, "modulate", Color(1.0, 0.4, 0.35, 0.0), 0.22)
	tw.tween_callback(func() -> void: _blip("pickup", -2.0, 1.05))
	tw.tween_interval(0.35)
	tw.tween_property(_root, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func() -> void: chosen.emit(str((_slots[i] as Dictionary)["key"])))

func _cancel() -> void:
	if _done:
		return
	_done = true
	cancelled.emit()

# The tree is paused, so the sounds are this layer's own, not the scene's.
func _blip(name: String, vol: float, pitch: float) -> void:
	var p := AudioStreamPlayer.new()
	Build.props(p, {stream = Sfx._stream(name), volume_db = vol, pitch_scale = pitch})
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
