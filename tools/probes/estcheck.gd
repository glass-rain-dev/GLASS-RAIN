extends SceneTree
# The Homestead, headless: navmesh paths from where the pod sets you down to
# every part of it: over the road at each gap in the jam and at both its ends,
# each floor's rooms, the top of each fallen slab, the rubble, the pool's deck
# and its bottom, the garden behind, the wood on every side. Each with how far the
# path's end is from where it was asked to go (over 1.5 m: not joined).
# TYPHOON=1 the blizzard's.
const SPOTS := [
	["pod", Vector3(-24, 0.5, 52)], ["gap W", Vector3(-63.5, 0.5, 31.9)], ["gap at the house", Vector3(-35.3, 0.5, 31.3)], ["gap E of it", Vector3(-7.2, 0.5, 31.0)],
	["gap 4", Vector3(20.4, 0.5, 25.4)], ["gap 5", Vector3(48.0, 0.8, 29.4)], ["gap 6", Vector3(66.2, 2.0, 37.6)], ["road W end", Vector3(-88, 1.0, 38.5)], ["before the house", Vector3(-26, 0.5, 24)],
	["L0 kitchen", Vector3(-61, 0.4, -6.5)], ["L0 living", Vector3(-58, 0.4, 7.0)], ["L0 dining", Vector3(-47, 0.4, 6.0)], ["L0 front door", Vector3(-36, 0.4, 9.0)],
	["L0 corridor W", Vector3(-62, 0.4, 0.0)], ["L1 via stair", Vector3(-56, 4.6, -1.5)], ["L1 NW bedroom", Vector3(-61, 4.6, -6.5)],
	["L1 balcony", Vector3(-54, 4.6, 16.5)], ["L1 east (ramp top)", Vector3(-27, 4.6, -6.0)], ["L2 via stair", Vector3(-64.5, 8.8, 1.5)],
	["L2 NW room", Vector3(-58, 8.8, -11.5)], ["L2 east (ramp top)", Vector3(-38, 8.8, 6.0)], ["rubble", Vector3(-15, 0.5, 4.5)],
	["pool deck", Vector3(-21.2, 1.6, -26.0)], ["pool bottom", Vector3(-14, 0.2, -30.0)], ["garden", Vector3(-40, 0.3, -32)],
	["wood east", Vector3(76, 1.0, 8)], ["wood north", Vector3(20, 1.0, -70)], ["wood west", Vector3(-82, 1.0, 0)], ["wood south", Vector3(20, 1.0, 80)], ["wood south-west", Vector3(-80, 1.0, 76)],
]
var _t0 := 0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 4)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var map := get_root().get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0 or Time.get_ticks_msec() - _t0 < 3000:
		return false
	var a := NavigationServer3D.map_get_closest_point(map, SPOTS[0][1])
	for s: Array in SPOTS:
		var want := NavigationServer3D.map_get_closest_point(map, s[1])
		var path := NavigationServer3D.map_get_path(map, a, want, true)
		var end: Vector3 = path[path.size() - 1] if path.size() > 0 else a
		var off: float = (s[1] as Vector3).distance_to(want)
		print("EST %-20s snapped %.1f m off, path end %.1f m short%s" % [s[0], off, end.distance_to(want), "   <- NOT JOINED" if end.distance_to(want) > 1.5 else ""])
	quit()
	return true
