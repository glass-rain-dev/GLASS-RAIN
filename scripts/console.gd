extends CanvasLayer
# The debug console: ~ (the key under ESC) drops it down from the top of the
# screen in any map, in the pod or on the title, and everything stops under it (the tree
# is paused) while you type; ~ again, or ESC, puts it away. ENTER runs what is
# typed:
#
#   noclip 1/0      you fly where you look, through anything (player.gd _fly)
#   wallhacks 1/0   your rounds go through anything to the enemy (Main.shot_ray)
#   godmode 1/0     nothing takes health off you: blows and falls are felt, and
#                   cost nothing (player.gd take_damage, void_fall)
#   debug 1/0       the title's DEBUG MENU, locked away until this is typed
#                   (main.gd debug_menu)
#   act2 1/0        ACT II, locked away until this is typed: its button on the
#                   title, its BEST RUNS, the debug menu's ACT (main.gd open_act_two)
#   remembrance     fills it (ACT II)
#   bendrowned 1/0  a joke: BEN in the Bad Man's place (ben.gd), there and then
#                   if he is on the field (main.gd be_ben)
#   help            the list, all of them (COMMANDS: a new one gets its line there)
#
# A bare `noclip`, `wallhacks`, `godmode` or `bendrowned` flips it; a bare `debug` or `act2` unlocks. All are statics
# on main.gd, so they hold from map to map; those four go off as a run ends
# (run_over), `debug` and `act2` hold until the game is shut. main.gd adds
# one of these to every level, the title too (2026-12-22, for `debug`). A run that
# has one of the first three on in a fight stays off BEST RUNS (main.gd _cheated);
# BEN is only a look, and counts.

const Main = preload("res://scripts/main.gd")
const Hud = preload("res://scripts/hud.gd")
const Build = preload("res://scripts/build.gd")

const COMMANDS := {
	"noclip": "noclip 1/0     fly, through anything (WASD where you look, JUMP up, CROUCH down, SPRINT faster)",
	"wallhacks": "wallhacks 1/0  your rounds pass through anything to hit the enemy",
	"godmode": "godmode 1/0    hits and falls take no health",
	"act2": "act2 1/0       unlock ACT II on the title screen",
	"remembrance": "remembrance    fill it (ACT II)",
	"bendrowned": "bendrowned 1/0  a joke: BEN takes the Bad Man's place",
	"debug": "debug 1/0      unlock the debug menu and open it (it is on the title screen)",
	"help": "help           every command",
}
const KEEP := 9                     # lines of the log shown

static var _log: Array[String] = []   # (kept across maps, as the switches are)

var _panel: PanelContainer
var _out: Label
var _line: LineEdit
var _open := false
var _was_paused := false
var _was_mouse := Input.MOUSE_MODE_CAPTURED

func _ready() -> void:
	layer = 140                      # over the pause menu's 130
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	Build.props(sb, {
		bg_color = Color(0.02, 0.025, 0.035, 0.9), border_width_bottom = 2,
		border_color = Color(0.56, 0.95, 0.66, 0.6), content_margin_left = 22.0, content_margin_right = 22.0,
		content_margin_top = 14.0, content_margin_bottom = 14.0,
	})
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.anchor_right = 1.0
	_panel.offset_bottom = 300.0
	_panel.visible = false
	add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_panel.add_child(vb)
	_out = Hud.label("", 15, Hud.DIM, Hud.caption(1))
	_out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_out.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_out.clip_text = true
	vb.add_child(_out)
	_line = LineEdit.new()
	Hud.style(_line, 18, Hud.INK, Hud.caption(1))
	_line.placeholder_text = "type a command  ·  help  ·  ~ or ESC to close"
	_line.caret_blink = true
	_line.context_menu_enabled = false
	_line.text_submitted.connect(_run)
	vb.add_child(_line)
	_show_log()

func _input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_QUOTELEFT or k.keycode == KEY_QUOTELEFT or k.unicode == 96 or k.unicode == 126:
		get_viewport().set_input_as_handled()     # (and the ` never lands in the line)
		if _open:
			_close()
		else:
			_show()
	elif _open and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()     # (not the pause menu as well)
		_close()

# The run is over (main.gd _console_off): whichever of the four is on goes off,
# and the log says so.
static func run_over() -> void:
	var off: Array[String] = []
	if Main._noclip:
		off.append("noclip")
	if Main._wallhack:
		off.append("wallhacks")
	if Main._godmode:
		off.append("godmode")
	if Main._ben:
		off.append("bendrowned")
	Main._ben = false
	Main._noclip = false
	Main._wallhack = false
	Main._godmode = false
	if not off.is_empty():
		_log.append("  the run is over: %s OFF" % ", ".join(off))

func _show() -> void:
	var game := get_tree().get_first_node_in_group("game")
	if game != null and (game.get("_ending") or game.get("_menu_loading") != null):
		return                       # (nor while the title is still loading)
	_open = true
	add_to_group("pause_menu")       # a cutscene holds still under it, as under the pause menu
	_was_paused = get_tree().paused
	_was_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_panel.visible = true
	_show_log()
	_line.clear()
	_line.grab_focus()

func _close() -> void:
	_open = false
	remove_from_group("pause_menu")
	_line.release_focus()
	_panel.visible = false
	# the game back a moment on, so the key that shut it is not read as well
	var tree := get_tree()
	var was := _was_paused
	var mouse := _was_mouse
	tree.create_timer(0.06, true).timeout.connect(func() -> void:
		if tree.get_first_node_in_group("pause_menu") == null:
			tree.paused = was
		Input.mouse_mode = mouse)

func _run(text: String) -> void:
	_line.clear()
	var words := text.strip_edges().to_lower().split(" ", false)
	if words.is_empty():
		return
	_say("> " + text.strip_edges())
	var cmd := words[0]
	var arg := words[1] if words.size() > 1 else ""
	match cmd:
		"noclip", "wallhacks", "godmode":
			var cur: bool = {"noclip": Main._noclip, "wallhacks": Main._wallhack, "godmode": Main._godmode}[cmd]
			var on := not cur
			if arg == "1" or arg == "on":
				on = true
			elif arg == "0" or arg == "off":
				on = false
			elif arg != "":
				_say("  %s takes 1 or 0" % cmd)
				return
			match cmd:
				"noclip":
					Main._noclip = on
					var p := get_tree().get_first_node_in_group("player")
					if p != null and not on:
						p.set("velocity", Vector3.ZERO)   # (dropped where you hang: you fall from there)
				"wallhacks":
					Main._wallhack = on
				"godmode":
					Main._godmode = on
			_say("  %s %s" % [cmd, "ON  (any run it is used in stays off BEST RUNS)" if on else "OFF"])
		"bendrowned":
			if not arg in ["", "0", "1", "on", "off"]:
				_say("  bendrowned takes 1 or 0")
				return
			var ben: bool = not Main._ben if arg == "" else arg in ["1", "on"]
			get_tree().call_group("game", "be_ben", ben)
			_say("  bendrowned %s" % ("ON  (the Bad Man is BEN until the run ends)" if ben else "OFF"))
		"debug":
			var game := get_tree().get_first_node_in_group("game")
			if arg == "0" or arg == "off":
				game.call("debug_menu", false)
				_say("  debug menu LOCKED")
			elif arg == "" or arg == "1" or arg == "on":
				_say("  debug menu UNLOCKED")
				if game.call("debug_menu", true):
					_close()             # (on the title: it is open behind this)
				else:
					_say("  it is on the title screen")
			else:
				_say("  debug takes 1 or 0")
		"act2":
			var main := get_tree().get_first_node_in_group("game")
			if arg == "0" or arg == "off":
				main.call("open_act_two", false)
				_say("  ACT II LOCKED")
			elif arg == "" or arg == "1" or arg == "on":
				_say("  ACT II UNLOCKED")
				if not main.call("open_act_two", true):
					_say("  it is on the title screen")
			else:
				_say("  act2 takes 1 or 0")
		"remembrance":
			var rem := get_tree().get_first_node_in_group("remembrance")
			if rem == null:
				_say("  only in a fight of ACT II")
			else:
				rem.call("fill")
				Main._cheated = true
				_say("  filled: C  (this run stays off BEST RUNS)")
		"help":
			for c: String in COMMANDS:
				_say("  " + str(COMMANDS[c]))
		_:
			_say("  unknown command: %s  (help lists them)" % cmd)

func _say(s: String) -> void:
	_log.append(s)
	while _log.size() > 40:
		_log.pop_front()
	_show_log()

func _show_log() -> void:
	_out.text = "\n".join(_log.slice(maxi(0, _log.size() - KEEP)))
