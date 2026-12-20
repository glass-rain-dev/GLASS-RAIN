extends SceneTree
# LVL=17 or 2, TYPHOON=1 or 0. Check an actual void rescue, then exercise
# the Dam's six collapses, skipping only the quiet time between floods.
const Main = preload("res://scripts/main.gd")
const Dam = preload("res://scripts/dam.gd")
var failed := false
var map: RID
var player: CharacterBody3D
var level: Node

func _init() -> void:
	Main._level = int(OS.get_environment("LVL")) if OS.has_environment("LVL") else 17
	Main._stage = 0
	Main._dbg_boss = "none"
	Main._debug_run = true
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		print("FAILED ",what)

func _run() -> void:
	level = load("res://main.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	player = get_first_node_in_group("player")
	map = root.get_world_3d().navigation_map
	while level._nav_baking or NavigationServer3D.map_get_iteration_id(map) == 0:
		await physics_frame
	for i in 4:
		await physics_frame
	for bot in get_nodes_in_group("bots"):
		bot.set_physics_process(false)
	level.set_process(false)
	var pad: Vector3 = Main.POD_ARRIVE[Main._level][0]
	var hp: float = player.get("_hp")
	player.global_position = Vector3(0,-74,7)
	player.velocity = Vector3(3,-53,4)
	level._cull_out_of_bounds()
	print("Fall L",Main._level," typhoon ",Main._typhoon," loss ",hp-player.get("_hp")," returned ",player.global_position)
	check(is_equal_approx(hp-player.get("_hp"),30.0),"30 HP loss")
	check(player.global_position.distance_to(pad) < 0.6 and player.velocity.is_zero_approx(),"pod return")
	level._on_void_entered(player)
	check(is_equal_approx(hp-player.get("_hp"),30.0),"no double penalty")
	for i in 15:
		await physics_frame
	check(player.is_on_floor() and player.global_position.distance_to(pad) < 1.2,"solid arrival pad")
	var flood := level.get_node_or_null("DamFlood")
	check((flood != null) == (Main._level == 17 and Main._typhoon),"variant")
	if flood:
		flood.set_physics_process(false)
		await _surges(flood)
	print("FLOOD CHECK ", "FAILED" if failed else "OK")
	level.queue_free()
	await create_timer(0.5).timeout
	quit(1 if failed else 0)

func _surges(flood: Node) -> void:
	player.set_physics_process(false)
	var pad: Vector3 = Main.POD_ARRIVE[17][0]
	for n in range(1,7):
		player.global_position = Dam.point(-14.5,93.0,0.05)
		player.velocity = Vector3.ZERO
		flood.elapsed = n*30.0-5.1
		flood.advance(0.2,player)
		check(player.get("_cover_hold") > 0.0 and flood.pressure == 0.0,"advance warning")
		flood.elapsed = n*30.0-0.01
		var previous := NavigationServer3D.map_get_iteration_id(map)
		for i in 131:
			flood.advance(1.0/60.0,player)
		check(flood.damage == n and flood.pressure > 0.9 and Main.wet_at(pad),"surge "+str(n))
		if n == 1:
			check(player.global_position.distance_to(Dam.point(-14.5,93.0,0.05)) > 1.0,"sweep")
			# Stand downstream of the west baffle. At -57 the player
			# is upstream of an inner return and should be pushed into it.
			player.global_position = Dam.point(-50.5,90.85,0.05)
			var before := player.global_position
			flood.advance(0.1,player)
			check(before.distance_to(player.global_position)<0.01,"wall shelters player")
		var deadline := Time.get_ticks_msec()+8000
		while NavigationServer3D.map_get_iteration_id(map) == previous and Time.get_ticks_msec() < deadline:
			await physics_frame
		check(NavigationServer3D.map_get_iteration_id(map) != previous,"updated navigation")
		var path := NavigationServer3D.map_get_path(map,pad,Main.POD_SITES[17][3][0],true)
		check(not path.is_empty() and path[-1].distance_to(Main.POD_SITES[17][3][0]) < 1.0,"crest still connected")
		var space := root.get_world_3d().direct_space_state
		for site: Array in Main.POD_SITES[17]:
			var at: Vector3 = site[0]
			check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP,1)).is_empty(),"pod deck")
		for id: int in flood.FAILURES[n-1]:
			if id >= 10:
				continue
			var p := Dam.point(-74+id*17,Dam.PIER,0)
			check(space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*3,p-Vector3.UP,1)).is_empty(),"lost slab "+str(id))
		if n == 6:
			player.global_position = Dam.point(0,Dam.SHELF+0.6,0.05)
			player.velocity = Vector3.ZERO
			flood._launched.clear()
			flood.advance(0.05,player)
			check(player.velocity.z > 10 and player.velocity.y > 5,"launch over failed lip")
		flood.elapsed = n*30+5.8
		flood.advance(0.016,player)
		check(flood.opening > 0.95,"valve opening")
		flood.elapsed = n*30+9.1
		flood.advance(0.016,player)
		check(not Main.wet_at(pad),"road drains")
		print("Surge ", n, " path vertices ", path.size(), " pieces remaining ", flood.sections.size()-flood.sections.count(null))
	# Put the player on the clear, denuded edge. Run actual physics through
	# a residual breaker, the fall and the subsequent arrival on the pad.
	level._void_cd = 0.0
	# The probe froze the garrison above vanished ground. Move the
	# remaining bodies out of this one lane for the live launch test.
	for b in get_nodes_in_group("bots"):
		if b is CharacterBody3D and not b.is_queued_for_deletion():
			b.global_position.y += 20.0
	player.global_position = Dam.point(-15,Dam.SHELF+6.0,0.03)
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	flood.elapsed = 188.75
	var hp: float = player.get("_hp")
	var fell := false
	for i in 360:
		flood.advance(1.0/60.0,player)
		await physics_frame
		if player.global_position.y < -3:
			fell = true
		if i == 135:
			check(flood.pressure > 0.6 and Main.wet_at(pad),"residual breaker")
		level._cull_out_of_bounds()
		if player.get("_hp") < hp:
			break
	print("Residual breaker at ",flood.elapsed," dropped ",hp-player.get("_hp")," HP, landed ",player.global_position)
	check(fell and is_equal_approx(hp-player.get("_hp"),30.0),"breaker caused one fall")
	check(player.global_position.distance_to(pad)<1.0,"landed on pad after flooding")
	player.set_physics_process(false)
	level._cleared = true
	var pos := player.global_position
	for i in 90:
		flood._physics_process(1.0/60.0)
	check(flood.pressure == 0.0 and player.global_position == pos,"safe extraction")
