extends SceneTree
# Which characters the game's text uses that its font cannot draw (headless):
# every character above plain ASCII in the strings of FILES (default the UI's
# scripts), tested against hud.gd's fonts (the captions and the fallback every
# control without a font of its own gets). A character the font lacks draws as
# nothing, or as another font's guess.

func _init() -> void:
	var Hud: GDScript = load("res://scripts/hud.gd")
	var fonts := {"caption": Hud.call("caption", 3), "display": Hud.call("display", 0), "fallback": Hud.call("font", 400, 100, 0)}
	var files := (OS.get_environment("FILES") if OS.get_environment("FILES") != "" else
		"main.gd,hud.gd,player.gd,swapmenu.gd,changelog.gd,console.gd,voidend.gd,ending.gd").split(",")
	var seen := {}
	for f in files:
		var txt := FileAccess.get_file_as_string("res://scripts/" + f)
		for i in txt.length():
			var c := txt.unicode_at(i)
			if c > 126 and not seen.has(c):
				seen[c] = f
	for c in seen:
		var miss: Array = []
		for k in fonts:
			if not (fonts[k] as Font).has_char(c):
				miss.append(k)
		print("GLYPH U+%04X %s  first in %s  %s" % [c, String.chr(c), seen[c], ("MISSING from " + ", ".join(miss)) if not miss.is_empty() else "ok"])
	quit()
