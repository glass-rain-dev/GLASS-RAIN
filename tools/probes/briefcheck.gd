extends SceneTree
# The story's opening (headless): boots the opening pod as a fresh story run
# would, then reports frame by frame whether Magdelaine's briefing is up, over
# black, and the game held under it, and the black it fades in out of (`veil`,
# from 1 to gone by about 1.9 s, the typing held till then); then skips it and
# reports the black lifting and the game coming back.
var _t0 := 0
var _frame := 0
var _skipped := -1.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 3)
	ms.set("_story", true)
	ms.set("_intro_shop", true)
	ms.set("_briefed", false)
	ms.set("_stage", 0)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _scene() -> Node:
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with("cutscene.gd"):
			return n
	return null
func _process(_d: float) -> bool:
	_frame += 1
	if _frame == 1:
		_t0 = Time.get_ticks_msec()       # (from the first frame: the boot itself is long)
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var c := _scene()
	if _frame == 40:
		print("BRIEF HUD at frame 40 (the run's built by now): %s" % _hud())
	if _frame <= 3 or (_frame % 30 == 0 and t < 4.0):
		var dim := -1.0
		var veil := -1.0
		if c != null and c.get("_veil") != null:
			veil = (c.get("_veil") as ColorRect).color.a
		var typed := -2
		if c != null and c.get("_text") != null:
			typed = (c.get("_text") as Label).visible_characters
		if c != null:
			for r in c.find_children("*", "ColorRect", true, false):
				if (r as ColorRect).anchor_right == 1.0 and (r as ColorRect).anchor_bottom == 1.0:
					dim = (r as ColorRect).color.a
					break
		print("BRIEF frame %d t %.2f: scene %s, black %.2f, veil %.2f, typed %d, paused %s, %s" % [_frame, t, str(c != null), dim, veil, typed, str(paused), _hud()])
	if _skipped < 0.0 and t > 2.0 and c != null:
		load("res://scripts/cutscene.gd").skip_all(self)
		_skipped = t
	if _skipped > 0.0 and t > _skipped + 0.03 and t < _skipped + 1.4 and _frame % 8 == 0:
		var lift := -1.0
		for n in get_root().find_children("*", "CanvasLayer", true, false):
			if (n as CanvasLayer).layer == 119:
				for r in n.get_children():
					if r is ColorRect:
						lift = (r as ColorRect).color.a
		print("BRIEF after skip t +%.2f: scene %s, lifting black %.2f, paused %s" % [t - _skipped, str(c != null), lift, str(paused)])
	if _skipped > 0.0 and t > _skipped + 1.5:
		print("BRIEF done: paused %s, cutscene gone %s, %s" % [str(paused), str(c == null), _hud()])
		quit()
		return true
	return false

# The HUD's layers (1 to 100, cutscene.gd HUD_TOP) shown of those there, and
# whether the camera draws what you hold (player.gd VIEW_LAYER): a scene puts
# both away while it is up.
func _hud() -> String:
	var shown := 0
	var all := 0
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		var cl := n as CanvasLayer
		if cl.layer >= 1 and cl.layer <= 100:
			all += 1
			if cl.visible:
				shown += 1
	var cam := get_root().get_camera_3d()
	return "hud %d of %d shown, gun drawn %s" % [shown, all, str(cam != null and (cam.cull_mask & (1 << 17)) != 0)]
