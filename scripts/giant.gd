extends CharacterBody3D
# The big ones that walk the garrison's navmesh on a capsule smaller than they
# are: the Mangler (mangler.gd) and THE HOST's two forms (hostkin.gd). What they
# share is how they get about: straight at you while the way is clear, along
# the navmesh while it isn't, a kerb or a log stepped over in the stride, and
# somewhere else that does reach you when there is no way from where they
# stand. (Pulled out of the three 2026-12-10: each had its own copy.)
const Hitbox = preload("res://scripts/hitbox.gd")

var _player: Node3D
var _rng := RandomNumberGenerator.new()
var _hitbox: Hitbox                # the whole of it, to shoot at: nothing walks into it (hitbox.gd)
var _los := false                  # it sees you...
var _lane := false                 # ...and the way to you is clear at its knees
var _sight_t := 0.0
var _path := PackedVector3Array()  # its road along the navmesh, while the way isn't clear
var _path_t := 0.0
var _path_i := 0
var _force_nav := 0.0              # (stuck) the navmesh even where the way looks clear
var _stuck_t := 0.0                # getting nowhere
var _side_t := 0.0                 # (stuck longer) a step aside
var _side_dir := Vector3.ZERO
var _nav_check := 6.5              # once the navmesh is baked: can it reach you from here at all?
var _prog_pos := Vector3.ZERO      # where it stood when its progress was last judged
var _prog_t := 2.0
# Its own numbers, set in its _ready:
var _step_up := 0.7                # the highest ledge it steps up onto in its stride
var _repath := 0.5                 # how often its road is asked for again
var _arrive := 0.8                 # how near a point of its road counts as reached
var _relocate_band := Vector2(25.0, 70.0)   # how far from you it is put down when it has no way to you

# The garrison's interface (it answers none of it).
func alert(_pos: Vector3) -> void:
	pass

func melee_swung(_pos: Vector3) -> void:
	pass

# Which way to go: straight at you (`dir`) when the way is clear, otherwise
# along the soldiers' navmesh.
func _route(dir: Vector3, delta: float) -> Vector3:
	if _lane and _force_nav <= 0.0:
		_path = PackedVector3Array()
		return dir
	_path_t -= delta
	if _path_t <= 0.0 or _path.is_empty():
		_path_t = _repath
		var map := get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			return dir                # the navmesh hasn't synced yet (its first frames): straight on
		var from := NavigationServer3D.map_get_closest_point(map, global_position)
		var goal := NavigationServer3D.map_get_closest_point(map, _player.global_position)
		_path = NavigationServer3D.map_get_path(map, from, goal, true)
		_path_i = 1
	while _path_i < _path.size():
		var d := _path[_path_i] - global_position
		d.y = 0.0
		if d.length() > _arrive:
			return d.normalized()
		_path_i += 1
	return dir

# A kerb, a log, a low rock in its stride (`motion`, this tick's): lifted up
# onto it, by the least lift that clears it (under a porch roof there is no room
# for more). True when it was.
func _step_over(motion: Vector3) -> bool:
	if not is_on_floor() or motion.length() < 0.01 or not test_move(global_transform, motion):
		return false
	var lifts := [0.35, 0.7, _step_up] if _step_up > 0.7 else [0.35, _step_up]
	for h: float in lifts:
		var up := Vector3.UP * h
		if test_move(global_transform, up):
			return false
		var raised := global_transform.translated(up)
		# set down far enough on that its round foot lands on the top, not on the
		# edge (a tick's stride is a hand's width: the edge again)
		var fwd := motion.normalized() * maxf(motion.length(), 0.65)
		if test_move(raised, fwd):
			continue                       # not clear yet at this height
		var params := PhysicsTestMotionParameters3D.new()
		params.from = raised.translated(fwd)
		params.motion = Vector3.DOWN * (h + 0.05)
		var res := PhysicsTestMotionResult3D.new()
		if PhysicsServer3D.body_test_motion(get_rid(), params, res) and res.get_collision_normal().y >= 0.7:
			global_position += fwd + Vector3.UP * (h + res.get_travel().y)
			velocity.y = 0.0
			return true
		return false
	return false                           # a wall, not a ledge

# Getting nowhere. Once the navmesh is up it asks whether it can reach you from
# where it stands, and if not goes somewhere it can (asking again until there is
# a navmesh to ask). Every two seconds its progress is judged by how far it
# really got at `speed` (scraping along a wall is not getting anywhere): stuck,
# it keeps to the navmesh even where the way looks clear, then steps aside, then
# is put down elsewhere. Within `reach` of you, or `resting` (not trying to get
# anywhere), it is not stuck.
func _unstick(delta: float, speed: float, reach: float, resting: bool) -> void:
	_force_nav = maxf(0.0, _force_nav - delta)
	if _nav_check > 0.0:
		_nav_check -= delta
		if _nav_check <= 0.0:
			var map := get_world_3d().navigation_map
			var goal := NavigationServer3D.map_get_closest_point(map, _player.global_position)
			var here := NavigationServer3D.map_get_closest_point(map, global_position)
			if NavigationServer3D.map_get_iteration_id(map) == 0 or goal == Vector3.ZERO or here == Vector3.ZERO:
				_nav_check = 1.5                       # not baked yet
			else:
				var path := NavigationServer3D.map_get_path(map, here, goal, true)
				if path.size() < 2 or path[path.size() - 1].distance_to(goal) > 3.0:
					if not _relocate():
						_nav_check = 3.0
	_prog_t -= delta
	if _prog_t > 0.0:
		return
	_prog_t = 2.0
	var moved := Vector2(global_position.x - _prog_pos.x, global_position.z - _prog_pos.z).length()
	_prog_pos = global_position
	var to := _player.global_position - global_position
	to.y = 0.0
	if resting or to.length() < reach or moved > speed * 0.6:
		_stuck_t = maxf(0.0, _stuck_t - 2.0)
		return
	_stuck_t += 2.0
	if _stuck_t >= 2.0 and _force_nav <= 0.0:
		_force_nav = 5.0
		_path = PackedVector3Array()
	if _stuck_t >= 4.0 and _side_t <= 0.0:
		_side_dir = Vector3.UP.cross(to.normalized()) * (1.0 if _rng.randf() < 0.5 else -1.0)
		_side_t = 1.5
	if _stuck_t >= 10.0:
		_stuck_t = 0.0
		_relocate()

# Somewhere on the navmesh `_relocate_band` from you that has a road to you:
# put down there (true), or nowhere found (false).
func _relocate() -> bool:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0 or _player == null:
		return false
	var goal := NavigationServer3D.map_get_closest_point(map, _player.global_position)
	for i in 40:
		var p := NavigationServer3D.map_get_random_point(map, 1, false)
		if p == Vector3.ZERO:
			continue
		var d := p.distance_to(_player.global_position)
		if d < _relocate_band.x or d > _relocate_band.y:
			continue
		var path := NavigationServer3D.map_get_path(map, p, goal, true)
		if path.size() > 1 and path[path.size() - 1].distance_to(goal) < 2.0:
			global_position = p + Vector3(0.0, 0.3, 0.0)
			velocity = Vector3.ZERO
			_path = PackedVector3Array()
			_force_nav = 0.0
			_prog_pos = global_position
			return true
	return false
