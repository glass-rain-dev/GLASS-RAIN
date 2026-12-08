extends Control
# The update check on the title screen (2026-12-08, asked for: "if your version
# isnt the most recent version of the game, it flashes an update button").
#
# The game's version is the top entry of its own patch notes (changelog.gd
# NOTES): the entry's date and how many lines it has, since every change adds a
# line (2026.12.08.13 is the 8th of December's 13th). The latest version is the
# same entry read off changelog.gd on GitHub's main branch. Newer there, and a
# pulsing UPDATE AVAILABLE comes up under the title, naming that entry; it
# opens the repository's page. While the repository is private the fetch is
# refused (404) and nothing shows; offline, the same. It asks once a session
# and keeps the answer for the title's later visits (left before the answer
# came, it asks again next time). Never headless (the probes); env UPDATES=0
# turns it off, UPDATE_FAKE=1 feeds it a made-up newer entry to see the button.
# The version itself is shown small in the bottom right corner.

const Hud = preload("res://scripts/hud.gd")
const Build = preload("res://scripts/build.gd")
const Changelog = preload("res://scripts/changelog.gd")

const OWNER := "glass-rain-dev"
const REPO := "GLASS-RAIN"
const BRANCH := "main"
const SOURCE := "https://raw.githubusercontent.com/%s/%s/%s/scripts/changelog.gd"
const PAGE := "https://github.com/%s/%s"
const TIMEOUT := 8.0
const AMBER := Color(1.0, 0.78, 0.42)
const MONTHS := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
# what UPDATE_FAKE=1 hears from "GitHub": a day past any real entry
const FAKE := "const NOTES := [\n\t[\"31 DEC 2099\", \"A TEST UPDATE\", [\n\t\t\"one\",\n\t\t\"two\",\n\t]],\n]\n"

static var _checked := false     # GitHub has answered (or failed to) this session
static var _latest := {}         # its top entry when it is newer than ours: date, title, lines, version

func _ready() -> void:
	Build.props(self, {anchor_right = 1.0, anchor_bottom = 1.0, mouse_filter = Control.MOUSE_FILTER_IGNORE})
	var ver := Label.new()
	ver.text = "VERSION " + version_text(local_entry())
	Build.props(ver, {
		anchor_left = 1.0, anchor_top = 1.0, anchor_right = 1.0, anchor_bottom = 1.0,
		offset_left = -300.0, offset_top = -34.0, offset_right = -22.0, offset_bottom = -12.0,
		horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT, mouse_filter = Control.MOUSE_FILTER_IGNORE,
	})
	Hud.style(ver, 12, Color(0.6, 0.63, 0.68, 0.7), Hud.caption(3))
	add_child(ver)
	if _checked:
		if not _latest.is_empty():
			_show()
		return
	if DisplayServer.get_name() == "headless" or OS.get_environment("UPDATES") == "0":
		return
	if OS.get_environment("UPDATE_FAKE") == "1":
		_heard(FAKE)
		return
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT
	add_child(http)
	http.request_completed.connect(_on_done.bind(http))
	if http.request(SOURCE % [OWNER, REPO, BRANCH]) != OK:
		http.queue_free()

func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	_checked = true
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	_heard(body.get_string_from_utf8())

func _heard(text: String) -> void:
	_checked = true
	var e := parse(text)
	if e.is_empty() or int(e["version"]) <= int(local_entry()["version"]):
		return
	_latest = e
	_show()

# UPDATE AVAILABLE under the title's hairline (main.gd _build_menu), the newer
# entry's date and name under it, pulsing.
func _show() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -2)
	Build.props(box, {anchor_top = 0.11, offset_left = 66.0, offset_top = 122.0, offset_right = 66.0 + 560.0})
	add_child(box)
	var b := Button.new()
	Build.props(b, {
		text = "UPDATE AVAILABLE", flat = true, alignment = HORIZONTAL_ALIGNMENT_LEFT,
		focus_mode = Control.FOCUS_NONE, size_flags_horizontal = Control.SIZE_SHRINK_BEGIN,
		tooltip_text = PAGE % [OWNER, REPO],
	})
	b.add_theme_font_override("font", Hud.display(3))
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_color_override("font_color", AMBER)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.72))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.62, 0.3))
	b.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	b.add_theme_constant_override("outline_size", 4)
	var pad := StyleBoxEmpty.new()
	Build.props(pad, {content_margin_left = 8.0, content_margin_top = 4.0, content_margin_bottom = 2.0})
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, pad)
	b.pressed.connect(func() -> void: OS.shell_open(PAGE % [OWNER, REPO]))
	box.add_child(b)
	var what := Label.new()
	what.text = "%s    %s  ·  %s" % [version_text(_latest), _latest["date"], _latest["title"]]
	Build.props(what, {text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS, clip_text = true, mouse_filter = Control.MOUSE_FILTER_IGNORE})
	Hud.style(what, 13, Color(0.86, 0.8, 0.62, 0.85), Hud.caption(3))
	var indent := MarginContainer.new()
	indent.add_theme_constant_override("margin_left", 9)
	indent.add_child(what)
	box.add_child(indent)
	var tw := create_tween().set_loops()
	tw.tween_property(b, "modulate:a", 0.35, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(b, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)

# Our version: the patch notes' top entry.
static func local_entry() -> Dictionary:
	var n: Array = Changelog.NOTES[0]
	return entry(n[0], n[1], (n[2] as Array).size())

static func entry(date: String, title: String, lines: int) -> Dictionary:
	return {date = date, title = title, lines = lines, version = day_of(date) * 1000 + lines}

# "08 DEC 2026" as 20261208, or 0 if it is not a date.
static func day_of(date: String) -> int:
	var p := date.split(" ")
	if p.size() != 3 or not p[0].is_valid_int() or not p[2].is_valid_int():
		return 0
	var m := MONTHS.find(p[1])
	if m < 0:
		return 0
	return int(p[2]) * 10000 + (m + 1) * 100 + int(p[0])

static func version_text(e: Dictionary) -> String:
	var d := day_of(e["date"])
	return "%d.%02d.%02d.%d" % [d / 10000, (d / 100) % 100, d % 100, int(e["lines"])]

# The top entry of changelog.gd's NOTES as text: its date, its name and how many
# lines it has (each a string on its own line). Empty if it can't be read.
static func parse(text: String) -> Dictionary:
	var at := text.find("const NOTES")
	if at < 0:
		return {}
	var head := RegEx.create_from_string("\\[\\s*\"(\\d{2} [A-Z]{3} \\d{4})\",\\s*\"((?:[^\"\\\\]|\\\\.)*)\",\\s*\\[")
	var m := head.search(text, at)
	if m == null:
		return {}
	var end := text.find("]],", m.get_end())
	if end < 0:
		return {}
	var body := text.substr(m.get_end(), end - m.get_end())
	var lines := RegEx.create_from_string("(?m)^\\s*\"").search_all(body).size()
	if lines == 0 or day_of(m.get_string(1)) == 0:
		return {}
	return entry(m.get_string(1), m.get_string(2).c_unescape(), lines)
