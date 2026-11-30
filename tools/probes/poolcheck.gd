extends SceneTree
# Which maps the story's boss stages are fought on (main.gd _map_pool), stage
# by stage for the five bosses, printed; no map is built.
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_story", true)
	ms.set("_dbg_boss", "auto")
	var m: Node = ms.new()
	for st in [4, 9, 14, 19, 24]:
		ms.set("_stage", st)
		print("POOL stage %d (%s): %s" % [st + 1, str(m.call("_story_boss")), str(m.call("_map_pool"))])
	m.free()
	quit()
