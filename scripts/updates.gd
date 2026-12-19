extends Control
# The update check and the updater, on the title screen (2026-12-08, asked for:
# "if your version isnt the most recent version of the game, it flashes an
# update button"; then a download that needs no git, "as simple as possible for
# beta users": every push builds one self-contained exe, the updater installs
# it, and only the current one is kept; closing or restarting the game to
# finish is fine).
#
# The game's version is the top entry of its own patch notes (changelog.gd
# NOTES): the entry's date and how many lines it has, since every change adds a
# line (2026.12.08.15 is the 8th of December's 15th). A beta build also carries
# the commit it was built from (build_stamp.gd). Both show small in the bottom
# right corner.
#
# Every push to main is built on GitHub (.github/workflows/beta.yml) into
# GLASS_RAIN.exe (the game's data inside it) and put on the one release tagged
# `CHANNEL` (beta), in place of the last: its name starts with the version, its
# notes end with the commit ("build: <sha>"). Once a session (left before the
# answer came, it asks again) the title asks GitHub for that release (`API`).
# A beta build is out of date when the release's commit is not its own; a run
# from the source, when the release's version is past its own. Out of date, and
# a pulsing UPDATE AVAILABLE comes up under the title.
#
# Pressed in a beta build on Windows whose folder it can write to, it downloads
# the new exe beside itself as .part (`Download`, under the root, so it carries
# on through a run and the pause menu) and, once that is down whole, starts
# `update.bat` (in user://, hidden), which waits for the game to close, puts the
# .part in the exe's place and starts the game again if RESTART TO UPDATE was
# pressed (the `restart` flag file). So it is done either way: quit and the new
# build is there next time. Anywhere else (a run from the source, the folder not
# writable, a download that failed every try) it opens the release's page.
#
# The release is replaced in place by every push, often while a game is open, so
# nothing heard about it when the title asked can be held against the file that
# comes down: whole is the length GitHub sends with it. (Until 2026-12-19 it was
# the size the title had heard: a build landing in between, and the new exe was
# thrown away as UPDATE FAILED.) For some seconds of each push the release has
# no exe at all (the old one goes before the new one is up), so a download that
# fails is tried again (`TRIES`, `AGAIN`), and why it failed goes in the log.
#
# Offline, nothing shows. Never headless (the probes); env UPDATES=0 turns it
# off, UPDATE_FAKE=1 feeds it a made-up newer release.

const Hud = preload("res://scripts/hud.gd")
const Build = preload("res://scripts/build.gd")
const Changelog = preload("res://scripts/changelog.gd")
const Stamp = preload("res://scripts/build_stamp.gd")

const OWNER := "glass-rain-dev"
const REPO := "GLASS-RAIN"
const CHANNEL := "beta"
const ASSET := "GLASS_RAIN.exe"
const API := "https://api.github.com/repos/%s/%s/releases/tags/%s"
const PAGE := "https://github.com/%s/%s/releases/tag/%s"
const TIMEOUT := 10.0
const DOWN_TIMEOUT := 1200.0
const TRIES := 4          # downloads tried before it is UPDATE FAILED
const AGAIN := 8.0        # s between them (a push leaves the release without its exe for about ten)
const AMBER := Color(1.0, 0.78, 0.42)
const MONTHS := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
# what UPDATE_FAKE=1 hears from GitHub: a release past any real one
const FAKE := "{\"tag_name\": \"beta\", \"name\": \"2099.12.31.2  ·  31 DEC 2099  ·  A TEST UPDATE\", \"html_url\": \"https://github.com/glass-rain-dev/GLASS-RAIN/releases/tag/beta\", \"body\": \"notes\\n\\n<!-- build: 0123456789abcdef0123456789abcdef01234567 -->\", \"assets\": []}"

static var _checked := false     # GitHub has answered (or failed to) this session
var _ask_wait := false             # asked only once the menu is up: under the title's LOADING card, with every core at work (main.gd `_warm_up`), the handshake failed now and then
static var _latest := {}         # the release when it is newer: version, commit, name, page, url (its exe), size
static var _state := ""          # "" offered, "down" downloading, "ready" downloaded, "failed"
static var _dl: Download         # the download, while there is one

var _btn: Button
var _what: Label
var _shown := ""                 # the state the button was last written for

# The download. The title that started it may be gone by the time it ends (a run
# begun, the game quit from the pause menu), so it sees itself through: tries
# again, and ends in `_download_over`, which needs no title.
class Download extends HTTPRequest:
	var url := ""
	var over: Callable     # told how many bytes came down whole, 0 if it failed (an inner class can't reach this script's own statics)
	var left := TRIES
	func _init() -> void:
		request_completed.connect(_ended)
	func go() -> void:
		left -= 1
		if request(url) != OK:
			_failed("it could not be asked for")
	func _ended(r: int, c: int, headers: PackedStringArray, _b: PackedByteArray) -> void:
		var want := -1
		for h in headers:
			if h.to_lower().begins_with("content-length:"):
				want = h.get_slice(":", 1).strip_edges().to_int()
		var f := FileAccess.open(download_file, FileAccess.READ)
		var got := f.get_length() if f != null else 0
		var exe := got > 2 and f.get_buffer(2).get_string_from_ascii() == "MZ"
		f = null
		if r != RESULT_SUCCESS or c != 200 or got != want or not exe:
			_failed("result %d, HTTP %d, %d bytes of %d" % [r, c, got, want])
		else:
			over.call(got)
	func _failed(why: String) -> void:
		print("UPDATE: the download failed (%s), %d tries left" % [why, left])
		if left > 0:
			get_tree().create_timer(AGAIN).timeout.connect(go)     # (it runs on while the game is paused, as the download does)
		else:
			over.call(0)

func _ready() -> void:
	Build.props(self, {anchor_right = 1.0, anchor_bottom = 1.0, mouse_filter = Control.MOUSE_FILTER_IGNORE})
	var ver := Label.new()
	ver.text = "VERSION " + version_text(local_entry())
	if Stamp.COMMIT != "":
		ver.text += "  ·  " + Stamp.COMMIT.left(7)
	Build.props(ver, {
		anchor_left = 1.0, anchor_top = 1.0, anchor_right = 1.0, anchor_bottom = 1.0,
		offset_left = -400.0, offset_top = -34.0, offset_right = -22.0, offset_bottom = -12.0,
		horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT, mouse_filter = Control.MOUSE_FILTER_IGNORE,
	})
	Hud.style(ver, 12, Color(0.6, 0.63, 0.68, 0.7), Hud.caption(3))
	add_child(ver)
	if _checked:
		if not _latest.is_empty():
			_show()
		return
	if Stamp.COMMIT != "" and _dl == null and FileAccess.file_exists(_part_path()):
		DirAccess.remove_absolute(_part_path())     # (left by a game closed while it was coming down)
	if DisplayServer.get_name() == "headless" or OS.get_environment("UPDATES") == "0":
		return
	if OS.get_environment("UPDATE_FAKE") == "1":
		_heard(FAKE)
		return
	if is_visible_in_tree():
		_ask()
	else:
		_ask_wait = true

func _ask() -> void:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT
	add_child(http)
	http.request_completed.connect(_on_done.bind(http))
	if http.request(API % [OWNER, REPO, CHANNEL], ["Accept: application/vnd.github+json"]) != OK:
		http.queue_free()

func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	_checked = true
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	_heard(body.get_string_from_utf8())

func _heard(text: String) -> void:
	_checked = true
	var e := parse_release(text)
	if e.is_empty() or not out_of_date(e):
		return
	_latest = e
	_show()

# Whether the release is one this game should move to: for a beta build, any
# build but its own; for the source, a version past its own.
static func out_of_date(e: Dictionary) -> bool:
	if Stamp.COMMIT != "":
		return str(e["commit"]) != "" and str(e["commit"]) != Stamp.COMMIT
	return int(e["version"]) > int(local_entry()["version"])

# UPDATE AVAILABLE under the title's hairline (main.gd _build_menu), what it is
# under it, pulsing.
func _show() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -2)
	Build.props(box, {anchor_top = 0.11, offset_left = 66.0, offset_top = 122.0, offset_right = 66.0 + 620.0})
	add_child(box)
	_btn = Button.new()
	Build.props(_btn, {
		flat = true, alignment = HORIZONTAL_ALIGNMENT_LEFT,
		focus_mode = Control.FOCUS_NONE, size_flags_horizontal = Control.SIZE_SHRINK_BEGIN,
	})
	_btn.add_theme_font_override("font", Hud.display(3))
	_btn.add_theme_font_size_override("font_size", 21)
	_btn.add_theme_color_override("font_color", AMBER)
	_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.72))
	_btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.62, 0.3))
	_btn.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	_btn.add_theme_constant_override("outline_size", 4)
	var pad := StyleBoxEmpty.new()
	Build.props(pad, {content_margin_left = 8.0, content_margin_top = 4.0, content_margin_bottom = 2.0})
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		_btn.add_theme_stylebox_override(st, pad)
	_btn.pressed.connect(_pressed)
	box.add_child(_btn)
	_what = Label.new()
	Build.props(_what, {text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS, clip_text = true, mouse_filter = Control.MOUSE_FILTER_IGNORE})
	Hud.style(_what, 13, Color(0.86, 0.8, 0.62, 0.85), Hud.caption(3))
	var indent := MarginContainer.new()
	indent.add_theme_constant_override("margin_left", 9)
	indent.add_child(_what)
	box.add_child(indent)
	var tw := create_tween().set_loops()
	tw.tween_property(_btn, "modulate:a", 0.35, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_btn, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	_refresh()

func _process(_d: float) -> void:
	if _ask_wait and is_visible_in_tree():
		_ask_wait = false
		_ask()
	if _state == "down" or _state != _shown:
		_refresh()

func _refresh() -> void:
	if _btn == null:
		return
	var ver := version_text(_latest)
	_shown = _state
	match _state:
		"down":
			var of := maxi(_dl.get_body_size() if _dl != null and _dl.get_body_size() > 0 else int(_latest["size"]), 1)
			var pct := clampi(int(100.0 * float(_dl.get_downloaded_bytes()) / float(of)), 0, 99) if _dl != null else 0
			_btn.text = "DOWNLOADING  %d%%" % pct
			_what.text = "%s    IT CARRIES ON WHILE YOU PLAY" % ver
		"ready":
			_btn.text = "RESTART TO UPDATE"
			_what.text = "%s    OR IT UPDATES WHEN YOU QUIT" % ver
		"failed":
			_btn.text = "UPDATE FAILED"
			_what.text = "%s    PRESS FOR THE DOWNLOAD PAGE" % ver
		_:
			_btn.text = "UPDATE AVAILABLE"
			_what.text = str(_latest["name"])

func _pressed() -> void:
	match _state:
		"":
			if not _download():
				_open_page()
		"ready":
			FileAccess.open(_flag_path(), FileAccess.WRITE)
			get_tree().quit()
		"failed":
			_open_page()
			_state = ""      # (and offered again)

func _open_page() -> void:
	OS.shell_open(_latest["page"])

# The new exe started down beside this one (`Download` sets the swap waiting for
# the game to close once it is). False if this game can't update itself.
func _download() -> bool:
	if Stamp.COMMIT == "" or OS.get_name() != "Windows" or str(_latest["url"]) == "":
		return false
	var part := _part_path()
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f == null:
		return false     # (the folder can't be written: Program Files, say)
	f.close()
	if FileAccess.file_exists(_flag_path()):
		DirAccess.remove_absolute(_flag_path())
	_dl = Download.new()
	Build.props(_dl, {
		url = str(_latest["url"]), over = _download_over, download_file = part, timeout = DOWN_TIMEOUT, use_threads = true,
		download_chunk_size = 1 << 18, accept_gzip = false, process_mode = Node.PROCESS_MODE_ALWAYS,
	})
	get_tree().root.add_child(_dl)
	_state = "down"
	_dl.go()
	_refresh()
	return true

static func _download_over(bytes: int) -> void:
	var exe := OS.get_executable_path()
	_state = "ready" if bytes > 0 and swap_on_exit(_part_path(), exe, bytes, exe) else "failed"
	print("UPDATE: %d bytes down, %s" % [bytes, _state])
	if _state == "failed":
		DirAccess.remove_absolute(_part_path())
	_dl.queue_free()
	_dl = null

static func _part_path() -> String:
	return OS.get_executable_path() + ".part"

static func _flag_path() -> String:
	return ProjectSettings.globalize_path("user://restart")

# update.bat, started hidden: once the game (this process) has closed, `part`
# goes in `dest`'s place if it is `bytes` long (else it is thrown away), and
# `exe` is started again if the restart flag is there. Then it deletes itself.
# Its paths are quoted; one with a % in it would break it. Windows' own tools
# are named in full: run from Git Bash, `find` was GNU find, never matched, and
# the swap went ahead with the game still open.
static func swap_on_exit(part: String, dest: String, bytes: int, exe: String) -> bool:
	var bat := ProjectSettings.globalize_path("user://update.bat")
	var w := func(p: String) -> String: return p.replace("/", "\\")
	var pid := str(OS.get_process_id())
	var sys := "%SystemRoot%\\System32\\"
	var lines := [
		"@echo off",
		"chcp 65001 >nul",
		"rem GLASS RAIN's updater (scripts/updates.gd): waits for the game to close,",
		"rem puts the downloaded build in place if it came down whole, and starts",
		"rem the game again if RESTART TO UPDATE was pressed.",
		":wait",
		"%stasklist.exe /fi \"PID eq %s\" /nh 2>nul | %sfind.exe \"%s\" >nul" % [sys, pid, sys, pid],
		"if errorlevel 1 goto closed",
		sys + "ping.exe -n 2 127.0.0.1 >nul",
		"goto wait",
		":closed",
		"set \"size=\"",
		"if exist \"%s\" for %%%%A in (\"%s\") do set \"size=%%%%~zA\"" % [w.call(part), w.call(part)],
		"if not \"%%size%%\"==\"%d\" goto tidy" % bytes,
		"set n=0",
		":swap",
		"move /y \"%s\" \"%s\" >nul 2>&1" % [w.call(part), w.call(dest)],
		"if not errorlevel 1 goto again",
		"set /a n+=1",
		"if %n% geq 20 goto tidy",
		sys + "ping.exe -n 2 127.0.0.1 >nul",
		"goto swap",
		":tidy",
		"if exist \"%s\" del \"%s\"" % [w.call(part), w.call(part)],
		":again",
		"if exist \"%s\" (del \"%s\" & start \"\" \"%s\")" % [w.call(_flag_path()), w.call(_flag_path()), w.call(exe)],
		"del \"%~f0\"",
	]
	var f := FileAccess.open(bat, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("\r\n".join(lines) + "\r\n")
	f.close()
	return OS.create_process("cmd.exe", ["/c", w.call(bat)]) > 0

# Our version: the patch notes' top entry.
# (a day can have more than one entry, a big update getting its own: the
# version counts the lines of every entry of the top one's day, so it never
# goes back when one is started)
static func local_entry() -> Dictionary:
	var n: Array = Changelog.NOTES[0]
	var lines := 0
	for e: Array in Changelog.NOTES:
		if e[0] == n[0]:
			lines += (e[2] as Array).size()
	return {date = n[0], title = n[1], lines = lines, version = day_of(n[0]) * 1000 + lines}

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
	var v := int(e["version"])
	var d := v / 1000
	return "%d.%02d.%02d.%d" % [d / 10000, (d / 100) % 100, d % 100, v % 1000]

# A version written out, 2026.12.08.15, to compare (0 if it is not one).
static func version_of(text: String) -> int:
	var p := text.trim_prefix("v").split(".")
	if p.size() != 4:
		return 0
	for s in p:
		if not s.is_valid_int():
			return 0
	return ((int(p[0]) * 10000 + int(p[1]) * 100 + int(p[2])) * 1000) + int(p[3])

# The beta release as GitHub's API sends it, as {version (the first word of its
# name), commit (its notes' "build: <sha>"), name, page, url and size (its
# exe's)}. Only GitHub's own addresses are taken. Empty if it can't be read.
static func parse_release(text: String) -> Dictionary:
	var j := JSON.new()
	if j.parse(text) != OK or not j.data is Dictionary:
		return {}
	var r: Dictionary = j.data
	var name := str(r.get("name", ""))
	var v := version_of(name.get_slice(" ", 0))
	if v <= 0:
		return {}
	var commit := ""
	var m := RegEx.create_from_string("build: ([0-9a-f]{40})").search(str(r.get("body", "")))
	if m != null:
		commit = m.get_string(1)
	var page := str(r.get("html_url", ""))
	if not page.begins_with("https://github.com/"):
		page = PAGE % [OWNER, REPO, CHANNEL]
	var e := {version = v, commit = commit, name = name, page = page, url = "", size = 0}
	var assets: Variant = r.get("assets", [])
	if assets is Array:
		for a: Variant in assets:
			if a is Dictionary and str(a.get("name", "")) == ASSET:
				var u := str(a.get("browser_download_url", ""))
				if u.begins_with("https://github.com/"):
					e["url"] = u
					e["size"] = int(a.get("size", 0))
	return e
