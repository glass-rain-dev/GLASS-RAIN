extends SceneTree
# Run headless. Check the same uniform in open air, behind a wall, under
# a roof, and in a flood, then exercise the springs, tailoring and impacts.
const Bot = preload("res://scripts/bot.gd")
const Main = preload("res://scripts/main.gd")
const Soldier = preload("res://scripts/soldier.gd")

class Storm extends "res://scripts/weather.gd":
	func _ready() -> void:
		add_to_group("storm")
		set_process(false)
		_wind_dir = Vector3.RIGHT
		_gust = 1.0
		state = 4

var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors += 1

func box(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = pos
	current_scene.add_child(body)

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var storm := Storm.new()
	world.add_child(storm)
	box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	box(Vector3(10, 5, 0), Vector3(6, 0.25, 6))
	box(Vector3(-2, 2, 0), Vector3(0.3, 4, 6))
	seed(17)
	var b := Bot.new()
	b.force_kit = 2
	world.add_child(b)
	b.set_physics_process(false)
	var kit = b._kit_fx
	await physics_frame
	await physics_frame
	b.position = Vector3(10, 0, 0)
	kit.weather(1.0, b, b._scale, 14, Main.water_height)
	check(kit.exposure == Vector4.ZERO and kit.wind == Vector3.ZERO, "Dry under cover")
	b.position = Vector3.ZERO
	kit.weather(1.0, b, b._scale, 14, Main.water_height)
	check(kit.exposure.x > 0.0 and kit.wind.x < 0.2, "Wet in wind shadow")
	b.position = Vector3(0, 0, -8)
	kit.weather(5.0, b, b._scale, 14, Main.water_height)
	check(kit.exposure.x == 1.0 and kit.wind.x > 0.9, "Exposed to gale")
	b.velocity = Vector3(0, -1, -4)
	b.move_and_slide()
	kit.weather(6.0, b, b._scale, 14, Main.water_height)
	check(kit.exposure.z > 0.2, "Mud collected while moving")
	var dirt: float = kit.exposure.z
	Main._flood_y = 0.68
	kit.weather(1.0, b, b._scale, 14, Main.water_height)
	check(kit.exposure.w > 0.65 and kit.exposure.z < dirt, "Wading and wash-off")
	Main._flood_y = -INF
	b.velocity = Vector3.ZERO
	b.position = Vector3(10, 0, 0)
	kit.weather(2.0, b, b._scale, 14, Main.water_height)
	check(kit.exposure.x > 0.7 and kit.exposure.x < 1.0 and kit.exposure.w > 0.3, "Retained dampness")
	kit.weather(55.0, b, b._scale, 14, Main.water_height)
	check(kit.exposure.x == 0.0 and kit.exposure.w == 0.0, "Drying indoors")
	storm.snow = true
	b.position = Vector3(0, 0, 10)
	kit.weather(12.0, b, b._scale, 4, Main.water_height)
	check(kit.exposure.y == 1.0 and kit.exposure.x == 0.0, "Snowfall")
	b.velocity = Vector3(0, 0, -8)
	kit.weather(2.0, b, b._scale, 4, Main.water_height)
	check(kit.exposure.y < 0.7, "Snow shakes off")
	storm.yard_indoor = true
	kit.weather(20.0, b, b._scale, 9, Main.water_height)
	check(kit.exposure.y == 0.0 and kit.wind == Vector3.ZERO, "Cathedral stays sheltered")

	var masks := [0, 0, 0, 0]
	var mesh: ArrayMesh = kit.mesh.mesh
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var uv2 = arrays[Mesh.ARRAY_TEX_UV2]
		if uv2 == null:
			continue
		var anchors = arrays[Mesh.ARRAY_CUSTOM0]
		check(anchors != null and anchors.size() == 4 * uv2.size(), "Missing rest coordinates")
		for p: Vector2 in uv2:
			if p.y < -0.85: masks[0] += 1
			if p.y > 0.8 and p.y <= 1.0: masks[1] += 1
			if p.y > 4.7 and p.y < 5.1: masks[2] += 1
			if p.y > 6.8: masks[3] += 1
	check(not masks.has(0), "Missing motion weights %s" % [masks])
	var peak := Vector3.ZERO
	for i in 180:
		var moving := i < 36
		kit.move(1.0 / 60.0, Basis.IDENTITY, Vector3.FORWARD * 6 if moving else Vector3.ZERO,
			3.0 if moving else 0.0, Transform3D.IDENTITY, i / 30.0, float(moving))
		var sample := Vector3(kit.load_offset.length(), kit.loose_offset.length(), kit.sling_offset.length())
		peak = peak.max(sample)
		if i == 179:
			check(sample.length() < 0.001, "Gear settled after stopping")
	check(peak[peak.min_axis_index()] > 0.004 and peak.length() < 0.21, "Bounded gear travel")
	var roll := Transform3D(Basis(Vector3.BACK, 0.8), Vector3.ZERO)
	for i in 14:
		kit.move(0.125, Basis.IDENTITY, Vector3.ZERO, 0.0, roll, 0, 0)
	check(kit.sling_offset.x < -0.027, "Sling falls under rotated rifle at low animation rate")
	kit.release()
	check(kit.sling_offset == Vector3.ZERO and not kit.moving, "Stop secondary motion at distance")
	b._tint(Color.RED)
	check(kit.cloth.get_shader_parameter("dye") == Color.RED, "Hit tint passed to fabric")
	var runner := Bot.new()
	runner.is_runner = true
	runner.force_kit = 1
	world.add_child(runner)
	runner.set_physics_process(false)
	runner._tint(Color(0.19, 0.12, 0.08))
	var gear = runner._kit_fx
	check(gear.plate.get_shader_parameter("dye") == runner._plate_mat.albedo_color, "Runner ID tint")
	var scarf := false
	for i in gear.mesh.mesh.get_surface_count():
		var uv2 = gear.mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV2]
		if uv2 == null:
			continue
		for p: Vector2 in uv2:
			if p.y > 2.8 and p.y < 3.1:
				scarf = true
	check(scarf, "Runner scarf ends have weights")
	check_fit()
	check_hits(b, runner)
	print("GEAR CHECK errors ", errors, " weights ", masks, " peak travel (m) ", peak)
	quit(1 if errors else 0)

func check_fit() -> void:
	var narrow := 1.0
	var broad := 1.0
	for i in 32:
		var suit := Soldier.new(Soldier.RIFLE_REST, Soldier.RIFLE_MAG)
		var sk := suit.skeleton()
		var fit := suit.fit_uniform(sk, i, 1.0)
		var width := fit.get_bind_pose(Soldier.CHEST).basis.x.length()
		narrow = minf(width, narrow)
		broad = maxf(width, broad)
		for j in [Soldier.UARM_L, Soldier.UARM_R, Soldier.THIGH_L, Soldier.THIGH_R]:
			check(sk.get_bone_pose_position(j) == suit.off[j], "Pose differs from IK socket")
		for j in [Soldier.HEAD, Soldier.GUN, Soldier.MAG, Soldier.HAND_R, Soldier.HAND_L]:
			check(fit.get_bind_pose(j).basis == Basis.IDENTITY, "Rigid gear stretched")
		sk.free()
	check(broad - narrow > 0.16, "Builds should visibly vary")

func check_hits(b: Bot, other: Bot) -> void:
	var kit := b._kit_fx
	var skull := b._sk.get_bone_global_pose(Soldier.HEAD) * Vector3(0, 0.11, -0.4)
	Soldier.mark_hit(kit, b._sk, skull, Vector3.BACK, true, false, 32, false)
	check(kit._parts.size() == 1 and kit._parts[0] == Soldier.REGION[Soldier.HEAD], "Helmet hit")
	var radius := kit._marks[0].w
	Soldier.mark_hit(kit, b._sk, skull, Vector3.BACK, true, false, 32, false)
	check(kit._marks.size() == 1 and kit._marks[0].w > radius, "Clustered rounds combine")
	b._blood_cd = 1.0
	b.take_damage(1.0, b._sk.to_global(Vector3(0, 1.28, -0.4)))
	check(kit._marks.size() == 2, "A hit leaves a mark during the effects cooldown")
	var before := kit._marks.duplicate()
	b._animate(1.0 / 60.0)
	kit.release()
	check(kit._marks == before, "Animation and release preserve wear")
	check(other._kit_fx._marks.is_empty(), "Marks stay on the wearer")
	for i in 10:
		kit.strike(Vector3(i * 0.04 - 0.18, 1.37, -0.16), Vector3.FORWARD, 1, 38.0, i == 9)
	check(kit._marks.size() == kit.MAX_MARKS, "Bounded impact count")
	var scorched := false
	for mark in kit._marks:
		scorched = scorched or mark.w < 0
	check(scorched, "Blast leaves scorch marks")
