extends Node
# A probe's window, put where nobody has to see it: off the far side of every
# screen, then given the size it was asked for (tools/quiet.sh). It goes on
# drawing there as anywhere else.

func _init() -> void:
	DisplayServer.window_set_position(_away())

func _enter_tree() -> void:
	var s := OS.get_environment("QUIET_SIZE").split("x")
	if s.size() == 2:
		get_window().size = Vector2i(int(s[0]), int(s[1]))
	get_window().position = _away()

func _away() -> Vector2i:
	var at := Vector2i.ZERO
	for i in DisplayServer.get_screen_count():
		var far := DisplayServer.screen_get_position(i) + DisplayServer.screen_get_size(i)
		at = Vector2i(maxi(at.x, far.x), maxi(at.y, far.y))
	return at + Vector2i(400, 400)
