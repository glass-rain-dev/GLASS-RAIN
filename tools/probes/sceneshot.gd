extends SceneTree
# A story scene photographed at a line (windowed: --resolution 1280x720): boots
# map LVL (default 2) with its garrison held, plays cutscene.gd's SCENE (a
# script function's name, default wynard_intro), steps on to line LINE (from 0)
# and saves it, typed out, to out/sceneshot_<SCENE>_<LINE>.png (AT=s: that long
# after the line comes up, default 1.6; under a second, still typing).
var _t0 := 0
var _c: Node
var _steps := 0
var _wait := 0.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 2)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
func _press() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.pressed = true
	root.push_input(ev)
	var up := InputEventKey.new()
	up.keycode = KEY_SPACE
	up.pressed = false
	root.push_input(up)
func _process(_d: float) -> bool:
	if get_first_node_in_group("player") == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var scene := OS.get_environment("SCENE") if OS.get_environment("SCENE") != "" else "wynard_intro"
	var line := int(OS.get_environment("LINE")) if OS.get_environment("LINE") != "" else 0
	if _c == null and t > 3.0:
		var cs: Script = load("res://scripts/cutscene.gd")
		_c = cs.call("play", self, cs.call(scene))
		_wait = t + 0.6
		return false
	if _c == null or t < _wait:
		return false
	if _steps < line * 2:
		_press()            # (one press finishes the line typing, the next moves on)
		_steps += 1
		_wait = t + 0.25
		return false
	if t < _wait + (float(OS.get_environment("AT")) if OS.get_environment("AT") != "" else 1.6):
		return false
	var out := "res://tools/probes/out/sceneshot_%s_%d.png" % [scene, line]
	get_root().get_texture().get_image().save_png(out)
	print("SCENESHOT %s line %d: %s" % [scene, line, out])
	quit()
	return true
