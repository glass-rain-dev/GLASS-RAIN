extends CanvasLayer
# ESC, in a map or up in the pod: everything stops (the tree is paused) under a
# dimmed screen, and five choices. RESUME (or ESC again) carries on; SOUND
# switches all sound on or off, FRAME CAP cycles the frame cap and GRAPHICS
# switches the high render quality (settings.gd);
# MAIN MENU
# asks once more, then throws the run away. Opened over a cutscene, the scene
# holds where it stands until you are back. main.gd opens and shuts it; the
# layer runs regardless of the pause.

const Hud = preload("res://scripts/hud.gd")
const Build = preload("res://scripts/build.gd")
const Settings = preload("res://scripts/settings.gd")

signal resumed
signal quit_to_menu

const WARN := Color(0.92, 0.2, 0.16)

var item: Callable             # main's menu entry (_menu_item), so the choices read as the title menu's do
var leave := "ABANDON THE RUN?"      # what MAIN MENU asks (main.gd: a rematch has no run to lose)
var _quit: Button
var _hint: Label
var _armed := false            # MAIN MENU pressed once: the next press leaves

func _ready() -> void:
	layer = 130                # (over a cutscene's 120)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pause_menu")
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP     # nothing under it hears a click
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.012, 0.02, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	Build.props(vb, {
		grow_horizontal = Control.GROW_DIRECTION_BOTH, grow_vertical = Control.GROW_DIRECTION_BOTH,
		custom_minimum_size = Vector2(420.0, 0.0),
	})
	vb.add_theme_constant_override("separation", 6)
	root.add_child(vb)
	var t := Hud.label("PAUSED", 40, Hud.INK, Hud.display(10))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var r := Hud.rule(260.0)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(r)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 14.0)
	vb.add_child(gap)
	var res: Button = item.call("RESUME", 30, Hud.display(3))
	res.alignment = HORIZONTAL_ALIGNMENT_CENTER
	res.pressed.connect(_resume)
	vb.add_child(res)
	# all sound on or off (saved)
	var snd: Button = item.call(Settings.sound_text(), 18, Hud.display(3))
	snd.alignment = HORIZONTAL_ALIGNMENT_CENTER
	snd.pressed.connect(func() -> void:
		Settings.toggle_sound()
		snd.text = Settings.sound_text())
	vb.add_child(snd)
	# the frame cap: lower runs cooler (the CPU's work is per frame drawn)
	var cap: Button = item.call(Settings.fps_cap_text(), 18, Hud.display(3))
	cap.alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.pressed.connect(func() -> void:
		Settings.next_fps_cap()
		cap.text = Settings.fps_cap_text())
	vb.add_child(cap)
	# the graphics high or standard (main.gd _render_quality): on or off at once,
	# under the pause, so you can see what it does
	var gfx: Button = item.call(Settings.hifi_text(), 18, Hud.display(3))
	gfx.alignment = HORIZONTAL_ALIGNMENT_CENTER
	gfx.pressed.connect(func() -> void:
		Settings.toggle_hifi()
		gfx.text = Settings.hifi_text()
		get_tree().call_group("game", "apply_graphics"))
	vb.add_child(gfx)
	_quit = item.call("MAIN MENU", 24, Hud.display(3))
	_quit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quit.pressed.connect(_on_quit)
	vb.add_child(_quit)
	_hint = Hud.label("ESC TO RESUME", 12, Hud.DIM, Hud.caption(5))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_hint)

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_resume()

func _resume() -> void:
	resumed.emit()

# The run is lost if you go, so the first press only asks.
func _on_quit() -> void:
	if not _armed:
		_armed = true
		_quit.text = leave
		_quit.add_theme_color_override("font_color", WARN)
		_hint.text = "CLICK AGAIN TO LEAVE  ·  ESC TO RESUME"
		return
	quit_to_menu.emit()
