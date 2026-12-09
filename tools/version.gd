extends SceneTree
# The game's version for the beta build (.github/workflows/beta.yml): prints
# VERSION (the patch notes' top entry as updates.gd reads it) and TITLE (the
# entry's date and name), and writes the release's notes (that entry's lines and
# how to install) to the path given after --.
const U = preload("res://scripts/updates.gd")
const Changelog = preload("res://scripts/changelog.gd")

func _init() -> void:
	var e := U.local_entry()
	print("VERSION " + U.version_text(e))
	print("TITLE %s  ·  %s" % [e["date"], e["title"]])
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		var lines := PackedStringArray()
		lines.append("**To install:** download GLASS_RAIN.exe below, put it in a folder of your own (not Program Files: it updates itself in place) and run it. Windows may say it is from an unknown publisher: More info, then Run anyway. After that, the title screen offers each new build as it comes out.")
		lines.append("")
		lines.append("**Latest patch notes (%s):**" % e["date"])
		var same := 0
		for n: Array in Changelog.NOTES:
			if n[0] == e["date"]:
				same += 1
		for n: Array in Changelog.NOTES:
			if n[0] != e["date"]:
				continue
			if same > 1:
				lines.append("")
				lines.append("*%s*" % n[1])     # (the day's updates each under its name)
			for l: String in n[2]:
				lines.append("- " + l)
		var f := FileAccess.open(args[0], FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(lines) + "\n")
	quit()
