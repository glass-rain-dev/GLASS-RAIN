extends SceneTree
# The city (level 13), headless: navmesh paths from the boulevard's south end
# (where the pod sets you down) to every part of it: the streets' far ends, the
# square, the tops of the fallen block's heaps, each of the office's floors and
# its roof, each of the car park's decks and its roof, a heap at a street's end.
# Each with how far the path's end is from where it was asked to go (over 1.5 m:
# not joined), and how far the asked point snapped onto the navmesh (over 1.5 m:
# there is no floor there). Then the marksmen's roof posts and the sentry posts
# laid: how many there are, and how many stand within 1.5 m of the navmesh.
const SPOTS := [
	["boulevard S", Vector3(0, 0.5, 54)], ["boulevard N", Vector3(0, 0.5, -60)], ["west street N", Vector3(-56, 0.5, -60)],
	["west street S", Vector3(-56, 0.5, 60)], ["east street N", Vector3(56, 0.5, -60)], ["east street S", Vector3(56, 0.5, 60)],
	["cross N west", Vector3(-72, 0.5, -38)], ["cross N east", Vector3(72, 0.5, -38)], ["cross mid west", Vector3(-72, 0.5, 0)],
	["cross mid east", Vector3(72, 0.5, -2)], ["cross S west", Vector3(-72, 0.5, 38)], ["cross S east", Vector3(72, 0.5, 38)],
	["square", Vector3(-30, 0.5, -26)], ["fountain basin", Vector3(-30, 0.5, -21)], ["heap big top", Vector3(32, 5.3, -19.5)],
	["heap NE top", Vector3(43, 3.9, -11.5)], ["heap SW top", Vector3(18, 3.5, -25.5)], ["fallen ramp top", Vector3(29.5, 3.5, -17)],
	["office ground", Vector3(-18, 0.5, 12)], ["office floor 1", Vector3(-13, 4.0, 12)], ["office floor 2", Vector3(-13, 7.8, 12)],
	["office roof", Vector3(-13, 11.6, 12)], ["park ground", Vector3(24, 0.5, 19)], ["park deck 1", Vector3(24, 3.6, 19)],
	["park deck 2", Vector3(24, 7.0, 19)], ["park roof", Vector3(31, 10.4, 25)], ["end heap N foot", Vector3(0, 0.5, -60.5)],
	["alley by park", Vector3(41.5, 0.5, 20)],
]
var _t0 := 0
var _m: Node
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 13)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var map := get_root().get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0 or Time.get_ticks_msec() - _t0 < 3000:
		return false
	var a := NavigationServer3D.map_get_closest_point(map, SPOTS[0][1])
	var bad := 0
	for s: Array in SPOTS:
		var want := NavigationServer3D.map_get_closest_point(map, s[1])
		var path := NavigationServer3D.map_get_path(map, a, want, true)
		var end: Vector3 = path[path.size() - 1] if path.size() > 0 else a
		var off: float = (s[1] as Vector3).distance_to(want)
		var joined := end.distance_to(want) <= 1.5 and off <= 1.5
		if not joined:
			bad += 1
		print("CITY %-18s snapped %4.1f m off, path end %4.1f m short%s" % [s[0], off, end.distance_to(want), "" if joined else "   <- NOT JOINED"])
	for kind in ["_city_roofs", "_city_sentries"]:
		var posts: Array = _m.get(kind)
		var on := 0
		for p: Vector3 in posts:
			var q := NavigationServer3D.map_get_closest_point(map, p - Vector3(0.0, 1.0, 0.0))
			if q.distance_to(p - Vector3(0.0, 1.0, 0.0)) < 1.5:
				on += 1
		print("CITY %s: %d laid, %d on the navmesh" % [kind, posts.size(), on])
	print("CITY %d of %d not joined" % [bad, SPOTS.size()])
	quit()
	return true
