extends SceneTree
# The update check (updates.gd). Headless: our version from the patch notes,
# changelog.gd's own text read as GitHub's would be (it must come out the same
# version), the made-up newer entry, text that is not a changelog, and then the
# real fetch from GitHub with what it answered and what the title would do.
# SHOT=1, windowed (--resolution 1280x800): the title booted with UPDATE_FAKE=1
# set by the caller, photographed with the button up (out/update.png).
const U = preload("res://scripts/updates.gd")
var _t0 := 0
var _shot := false
var _http: HTTPRequest

func _init() -> void:
	_t0 = Time.get_ticks_msec()
	_shot = OS.get_environment("SHOT") == "1"
	if _shot:
		load("res://scripts/main.gd").set("_level", -1)
		var m: Node = load("res://main.tscn").instantiate()
		get_root().add_child(m)
		current_scene = m
		return
	var mine := U.local_entry()
	print("UPD ours: %s  (%s, %s, %d lines) = %d" % [U.version_text(mine), mine["date"], mine["title"], mine["lines"], mine["version"]])
	var own := U.parse(FileAccess.get_file_as_string("res://scripts/changelog.gd"))
	print("UPD changelog.gd read as GitHub's: %s  same=%s" % [U.version_text(own) if not own.is_empty() else "(none)", str(not own.is_empty() and own["version"] == mine["version"])])
	var fake := U.parse(U.FAKE)
	print("UPD fake: %s  newer=%s" % [U.version_text(fake), str(fake["version"] > mine["version"])])
	print("UPD garbage: %s" % str(U.parse("<html>404: Not Found</html>")))
	print("UPD day_of 01 JAN 2027=%d  31 DEC 2026=%d  bad=%d" % [U.day_of("01 JAN 2027"), U.day_of("31 DEC 2026"), U.day_of("8 DECEMBER")])

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _shot:
		if s > 6.0:
			get_root().get_texture().get_image().save_png("res://tools/probes/out/update.png")
			print("UPD shot")
			quit()
		return false
	if _http == null:
		_http = HTTPRequest.new()
		_http.timeout = U.TIMEOUT
		get_root().add_child(_http)
		_http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
			var e := U.parse(body.get_string_from_utf8())
			print("UPD GitHub: result %d, HTTP %d, %d bytes, entry %s" % [result, code, body.size(), U.version_text(e) if not e.is_empty() else "(none)"])
			var show: bool = result == HTTPRequest.RESULT_SUCCESS and code == 200 and not e.is_empty() and e["version"] > U.local_entry()["version"]
			print("UPD the title would show UPDATE AVAILABLE: %s" % str(show))
			quit())
		var err := _http.request(U.SOURCE % [U.OWNER, U.REPO, U.BRANCH])
		print("UPD fetching %s (err %d)" % [U.SOURCE % [U.OWNER, U.REPO, U.BRANCH], err])
	if s > 15.0:
		print("UPD no answer in 15 s")
		quit()
	return false
