extends SceneTree
# Every track composed at once as the title's warm-up does (music.gd warm_all),
# headless: the wall time to the last. MT threads for the group (default all
# a low-priority group may have, about a third of the pool), MP=1 high priority.
var _t0 := -1
var _M
func _process(_d: float) -> bool:
	if _t0 < 0:
		_M = load("res://scripts/music.gd")
		_t0 = Time.get_ticks_msec()
		_M.warm_all()
		return false
	if _M.warmed():
		print("MUSICWARM all %d tracks in %d ms (MT %s, MP %s, %d cores)" % [_M.ALL_TRACKS.size(), Time.get_ticks_msec() - _t0, OS.get_environment("MT"), OS.get_environment("MP"), OS.get_processor_count()])
		quit()
		return true
	return false
