extends SceneTree
# The updater (updates.gd) run for real, by a beta build: only an exported exe can
# update itself. Copy GLASS_RAIN.exe (an older build than the release) into an
# empty folder, set APPDATA to another empty one (its user://, so yours is left
# alone), and from the first run
#   ./GLASS_RAIN.exe --audio-driver Dummy --resolution 640x400 --log-file r.log --script <this file, in full>
# with NEWU=<the updates.gd to test, in full>. It presses the button as soon as
# the update is offered, prints each state (to r.log) and quits; a second or two
# later the exe is the release's, or as it was if the download failed.
# CASE: stale (the size the title heard is wrong, as when a build lands after it
# asked), once404 (the first try meets no exe), all404 (every try does), gone
# (the title is freed once the button is pressed).
var U
var up: Control
var last := "?"
var pressed := false
var ended := -1
var c := OS.get_environment("CASE")
func say(s: String) -> void:
	print("DRV %5.1f s: %s" % [Time.get_ticks_msec() / 1000.0, s])
func _initialize() -> void:
	await process_frame
	U = load(OS.get_environment("NEWU"))
	up = U.new()
	var part: bool = FileAccess.file_exists(U._part_path())
	get_root().add_child(up)
	say("commit %s, .part before %s, after the title came up %s" % [U.Stamp.COMMIT.left(7), str(part), str(FileAccess.file_exists(U._part_path()))])
func _process(_d: float) -> bool:
	if U == null: return false
	var now := Time.get_ticks_msec()
	if not pressed and not U._latest.is_empty():
		pressed = true
		var good: String = U._latest["url"]
		U._latest["size"] = 111400272
		if c.ends_with("404"): U._latest["url"] = good.replace("GLASS_RAIN.exe", "NOT_THERE.exe")
		up._pressed()
		if c == "once404": U._dl.url = good
		if c == "gone":
			up.queue_free()
			up = null
	if pressed and U._state != last:
		last = U._state
		say("state '%s'" % last)
	if pressed and last in ["ready", "failed"]:
		if ended < 0: ended = now
		if now - ended > 800:
			if is_instance_valid(up): say("at the end, button '%s' / '%s'" % [up._btn.text, up._what.text])
			return true
	return now > 100000
