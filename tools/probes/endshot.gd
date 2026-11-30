extends SceneTree
# The map's end cards, photographed (windowed): boots LVL (default 0) at wave
# STAGE+1, then shows the clear message (out/end_clear.png) and has you die
# (out/end_death.png, the death screen once it has come up).
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _step := 0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 6)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _shot(name: String) -> void:
	get_root().get_texture().get_image().save_png(OUT + name)
	print("ENDSHOT ", name)

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	match _step:
		0:
			if t > 8.0:
				for b in get_nodes_in_group("bots"):
					b.queue_free()
				_m.call("_center_message", "HOSTILES PACIFIED", Color(0.88, 0.82, 0.55), "%s  ·  THE STRONGHOLD" % str(_m.call("wave_text", int(_m.get("_stage")) + 1)))
				_step = 1
		1:
			if t > 9.6:
				_shot("end_clear.png")
				_m.call("on_player_died")
				_step = 2
		2:
			if t > 12.0:
				_shot("end_death.png")
				quit()
				return true
	return false
