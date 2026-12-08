extends SceneTree
# The Bad Man's taunt (tagyou.gd), windowed (--resolution 1280x720 --audio-driver
# Dummy): LVL (default 6, the Penthouse) booted, the garrison cleared, the taunt
# put up, and a picture as each word is up (and the last one guttering), out/
# tag_<n>.png; then one contact sheet, out/tag_sheet.png.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _tag: Node = null
var _at: Array = []
var _n := 0
var _f := 0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 6)
	ms.set("_stage", 0)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
	var T: Script = load("res://scripts/tagyou.gd")
	var step: float = T.get("ON") + T.get("GAP")
	for i in 6:
		_at.append(step * float(i) + 0.12)
	_at.append(step * 5.0 + 0.4)
func _process(_d: float) -> bool:
	if _tag == null:
		if Time.get_ticks_msec() - _t0 < 4000:
			return false
		for b in current_scene.get_tree().get_nodes_in_group("bots"):
			b.queue_free()
		_tag = load("res://scripts/tagyou.gd").new()
		current_scene.add_child(_tag)
		_tag.set_process(false)          # (its clock stepped here: a windowed probe's frames are too slow to catch each word)
		return false
	if _n < _at.size() and is_instance_valid(_tag):
		_f += 1
		if _f == 1:
			_tag.set("_t", float(_at[_n]) - 0.1)
			_tag.call("_process", 0.0)
			_tag.call("_process", 0.1)       # (0.1 s up: slammed in and settled)
		elif _f == 4:
			print("TAG pic %d at %.3f: word %d" % [_n, float(_tag.get("_t")), int(_tag.get("_word"))])
			get_root().get_texture().get_image().save_png(OUT + "tag_%d.png" % _n)
			_n += 1
			_f = 0
		return false
	if _n >= _at.size() or not is_instance_valid(_tag):
		var names := []
		for i in _n:
			names.append("tag_%d" % i)
		print("TAG %d pictures: %s" % [_n, ",".join(names)])
		quit()
		return true
	return false
