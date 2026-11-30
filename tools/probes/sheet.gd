extends SceneTree
# Pictures in tools/probes/out tiled into one contact sheet (headless):
# FILES=a,b,c (names in out/, without .png), COLS (default 2), W (each tile's
# width, default 640: height kept in proportion), OUT (default sheet), CROP=x,y,w,h
# (in each picture's own pixels, before it is scaled).
# Writes out/<OUT>.png.

func _init() -> void:
	var files := OS.get_environment("FILES").split(",", false)
	var cols := int(OS.get_environment("COLS")) if OS.get_environment("COLS") != "" else 2
	var w := int(OS.get_environment("W")) if OS.get_environment("W") != "" else 640
	var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "sheet"
	var tiles: Array[Image] = []
	var h := 0
	for f in files:
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://tools/probes/out/%s.png" % f))
		if img == null:
			print("SHEET missing ", f)
			continue
		img.convert(Image.FORMAT_RGB8)
		if OS.get_environment("CROP") != "":
			var c := OS.get_environment("CROP").split(",")
			img = img.get_region(Rect2i(int(c[0]), int(c[1]), int(c[2]), int(c[3])))
		var th := int(round(float(img.get_height()) * float(w) / float(img.get_width())))
		img.resize(w, th, Image.INTERPOLATE_BILINEAR)
		h = maxi(h, th)
		tiles.append(img)
	var rows := int(ceil(float(tiles.size()) / float(cols)))
	var sheet := Image.create(w * cols, h * rows, false, Image.FORMAT_RGB8)
	for i in tiles.size():
		sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, tiles[i].get_size()), Vector2i((i % cols) * w, (i / cols) * h))
	sheet.save_png("res://tools/probes/out/%s.png" % out)
	print("SHEET %d pictures -> out/%s.png" % [tiles.size(), out])
	quit()
