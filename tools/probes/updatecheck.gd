extends SceneTree
# The update check and the updater (updates.gd).
# Headless: our version from the patch notes and this build's commit, the beta
# release read as GitHub sends it (ours or newer, its exe, a page or exe off
# GitHub refused), text that is not one, and then the real ask of GitHub with
# what it answered and what the title would do.
# SWAP=good or SWAP=bad, headless: the swap as the game's closing would run it,
# on dummy files in user://swaptest (old.pck, old.pck.part 7 bytes long, or 6
# for bad, and a stand-in game, start.bat, that writes started.txt); the restart
# flag set; update.bat started and this process quit (HOLD=s: s seconds on). Look a few seconds later:
# good, and old.pck is the .part's text and started.txt is there; bad, and
# old.pck is as it was and the .part is gone (the game started either way).
# SHOT=1, windowed (--resolution 1280x800), with UPDATE_FAKE=1 set by the
# caller: the title with the button up (out/update.png); STATE=ready, failed
# or down to photograph that state's words.
const U = preload("res://scripts/updates.gd")
var _t0 := 0
var _shot := false
var _http: HTTPRequest
var _hold := -1.0     # SWAP: seconds to stay open first (HOLD), to see the swap wait

func _init() -> void:
	_t0 = Time.get_ticks_msec()
	_shot = OS.get_environment("SHOT") == "1"
	if _shot:
		load("res://scripts/main.gd").set("_level", -1)
		if OS.get_environment("STATE") != "":
			U._state = OS.get_environment("STATE")
		var m: Node = load("res://main.tscn").instantiate()
		get_root().add_child(m)
		current_scene = m
		return
	var swap := OS.get_environment("SWAP")
	if swap != "":
		var dir := ProjectSettings.globalize_path("user://swaptest")
		DirAccess.make_dir_recursive_absolute(dir)
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + "/" + f)
		FileAccess.open(dir + "/old.pck", FileAccess.WRITE).store_string("OLD")
		FileAccess.open(dir + "/old.pck.part", FileAccess.WRITE).store_string("NEWDATA" if swap == "good" else "NEWDAT")
		FileAccess.open(dir + "/start.bat", FileAccess.WRITE).store_string("@echo started> \"%s\"\r\nexit\r\n" % (dir + "/started.txt").replace("/", "\\"))
		FileAccess.open(ProjectSettings.globalize_path("user://restart"), FileAccess.WRITE)
		var ok := U.swap_on_exit(dir + "/old.pck.part", dir + "/old.pck", 7, dir + "/start.bat")
		print("UPD swap started: %s (pid %d), files in %s" % [str(ok), OS.get_process_id(), dir])
		_hold = float(OS.get_environment("HOLD")) if OS.get_environment("HOLD") != "" else 0.0
		if _hold <= 0.0:
			quit()
		return
	var mine := U.local_entry()
	print("UPD ours: %s  (%s, %s, %d lines) = %d" % [U.version_text(mine), mine["date"], mine["title"], mine["lines"], mine["version"]])
	print("UPD this build's commit: '%s' (empty: the source)" % U.Stamp.COMMIT)
	var fake := U.parse_release(U.FAKE)
	print("UPD fake: %s  commit %s  out of date=%s  exe='%s'" % [U.version_text(fake), fake["commit"], str(U.out_of_date(fake)), str(fake["url"])])
	var rel := "{\"tag_name\": \"beta\", \"name\": \"%s  ·  DATE  ·  TITLE\", \"html_url\": \"%s\", \"body\": \"- a line\n\n<!-- build: %s -->\n\", \"assets\": [{\"name\": \"x.zip\", \"browser_download_url\": \"https://github.com/a/b/x.zip\", \"size\": 5}, {\"name\": \"GLASS_RAIN.exe\", \"browser_download_url\": \"%s\", \"size\": 98765432}]}"
	var sha := "89abcdef0123456789abcdef0123456789abcdef"
	var same := U.parse_release(rel % [U.version_text(mine), "https://github.com/a/b/releases/tag/beta", sha, "https://github.com/a/b/releases/download/beta/GLASS_RAIN.exe"])
	print("UPD our own version released: out of date=%s  commit %s  exe=%s %d  name=%s" % [str(U.out_of_date(same)), same["commit"], same["url"], same["size"], same["name"]])
	var evil := U.parse_release(rel % ["2099.01.01.1", "https://example.com/x", sha, "https://example.com/GLASS_RAIN.exe"])
	print("UPD off GitHub: page=%s  exe='%s'  out of date=%s" % [evil["page"], evil["url"], str(U.out_of_date(evil))])
	print("UPD garbage: %s  %s  %s  versions: %d %d %d" % [str(U.parse_release("Not Found")), str(U.parse_release("{\"message\": \"Not Found\"}")), str(U.parse_release("{\"name\": \"beta\"}")), U.version_of("2026.12.08.14"), U.version_of("v2027.1.2.3"), U.version_of("1.0")])

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _hold >= 0.0:
		if s > _hold:
			quit()
		return false
	if _shot:
		if current_scene != null and current_scene.get("_menu_loading") != null:
			_t0 = Time.get_ticks_msec()      # (from the LOADING card's going: main.gd `_warm_up`)
			return false
		if s > 6.0:
			get_root().get_texture().get_image().save_png("res://tools/probes/out/update%s.png" % ("" if OS.get_environment("STATE") == "" else "_" + OS.get_environment("STATE")))
			print("UPD shot")
			quit()
		return false
	if _http == null:
		_http = HTTPRequest.new()
		_http.timeout = U.TIMEOUT
		get_root().add_child(_http)
		_http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
			var e := U.parse_release(body.get_string_from_utf8())
			print("UPD GitHub: result %d, HTTP %d, %d bytes, release %s" % [result, code, body.size(), U.version_text(e) if not e.is_empty() else "(none)"])
			var show: bool = result == HTTPRequest.RESULT_SUCCESS and code == 200 and not e.is_empty() and U.out_of_date(e)
			print("UPD the title would show UPDATE AVAILABLE: %s" % str(show))
			quit())
		var err := _http.request(U.API % [U.OWNER, U.REPO, U.CHANNEL], ["Accept: application/vnd.github+json"])
		print("UPD asking %s (err %d)" % [U.API % [U.OWNER, U.REPO, U.CHANNEL], err])
	if s > 15.0:
		print("UPD no answer in 15 s")
		quit()
	return false
