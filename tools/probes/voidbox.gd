# The void's text box as the line repeats (headless): every second, how many
# lines it shows and how far up its top has grown (voidend.gd SHOWN, GROW_TOP).
extends SceneTree
var _t0 := 0
var _next := 1.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 11)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if s < _next:
		return false
	_next += 1.0
	for n in get_root().find_children("*", "Node", true, false):
		if n.get_script() != null and str(n.get_script().resource_path).ends_with("voidend.gd"):
			var box: Control = n.get("_box")
			var txt: Label = n.get("_text")
			print("VOID %4.1f s  rep %d  lines %d  box top %.0f" % [s, n.get("_rep"), txt.text.count("\n") + 1 if txt.text != "" else 0, box.offset_top])
	return s > 50.0
