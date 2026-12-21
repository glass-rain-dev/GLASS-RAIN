extends SceneTree
# Which maps the story's boss stages are fought on (main.gd _map_pool), stage
# by stage for the five bosses, printed; then RUNS (default 500) whole runs of
# 25 waves picked: any map had twice before the gale or twice in it, a boss off
# his ground, and how often each map came at wave 6 (after the Bad Man's
# Penthouse) and wave 16. No map is built.
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_story", true)
	ms.set("_dbg_boss", "auto")
	var m: Node = ms.new()
	for st in [4, 9, 14, 19, 24]:
		ms.set("_stage", st)
		print("POOL stage %d (%s): %s" % [st + 1, str(m.call("_story_boss")), str(m.call("_map_pool"))])
	var runs := int(OS.get_environment("RUNS")) if OS.get_environment("RUNS") != "" else 500
	var bad := 0
	var at := {5: {}, 15: {}}
	for r in runs:
		ms.set("_played", {false: [], true: []})
		var seen := {}
		for st in 25:
			ms.set("_stage", st)
			ms.set("_storm", mini(4, st / 5))
			var pool: Array = m.call("_map_pool")
			var ground: int = m.call("_boss_ground")
			var pick: int = pool[randi() % pool.size()]
			if ground >= 0:
				if pool != [ground]:
					bad += 1
				continue
			var gale: bool = m.call("_gale")
			(ms.get("_played")[gale] as Array).append(pick)     # (as _goto_random_map does)
			var k := "%d %s" % [pick, gale]
			if seen.has(k) or gale != (st >= 15):
				bad += 1
			seen[k] = true
			if at.has(st):
				at[st][pick] = int(at[st].get(pick, 0)) + 1
	print("POOL %d runs: %d wrong; wave 6 %s; wave 16 %s" % [runs, bad, at[5], at[15]])
	m.free()
	quit()
