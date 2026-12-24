extends RefCounted
# THE DROWNED, as ACT II has them (2026-12-24, asked for: "enemies now have a 30%
# chance to be replaced by drowned variants", every kind of them, from the first
# wave). What makes a man one is bot.gd's (`drowned`: DROWNED_HP, DROWNED_ROF,
# his kit gone blue-black, his eyes cold; the Mangler has its own, mangler.gd);
# who is one is main.gd's (THE DROWNED). This is the water on them: a film over
# all of him that runs and is lit along its edge (drowned_skin.gdshader), so
# they read across a map, as they are what fills REMEMBRANCE. On the drones it
# is thicker and it heaves, and it is all that is keeping them up (asked for:
# "they appear to be only functional bc a veneer of water is controlling them,
# and have no lights on of their own"): the fans dead still, the optic, the
# strobe and the jets dark, and the water's edge brightening where their lamps
# would have warned you. Killed, the water lets go of it all at once.
# (Act I's drowned, THE RAIN's own, are as they were.)

const Build = preload("res://scripts/build.gd")
const Tex = preload("res://scripts/tex.gd")
const Wet = preload("res://scripts/rain_fx.gd")

static var _man: ShaderMaterial

# The film on a man: one for all of them.
static func film() -> ShaderMaterial:
	if _man == null:
		_man = _made({"out_by": 0.01, "heave": 0.0, "body": 0.3, "edge": 0.85})
	return _man

# A bigger thing's own: `set_shader_parameter("warn", 0..1)` lights its edge.
static func veneer(out := 0.03, heave := 0.03, size := 1.0) -> ShaderMaterial:
	return _made({"out_by": out, "heave": heave, "body": 0.45, "edge": 1.0, "size": size})

static func _made(p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/drowned_skin.gdshader")
	m.set_shader_parameter("grain", Tex.masonry_grain())
	for k: String in p:
		m.set_shader_parameter(k, p[k])
	return m

# Laid over every mesh under `root` but `skip` (null takes it off).
static func lay(root: Node, mat: Material, skip: Array = []) -> void:
	var todo: Array[Node] = [root]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n in skip:
			continue
		todo.append_array(n.get_children())
		if n is MeshInstance3D:
			(n as MeshInstance3D).material_overlay = mat

# What runs off a drone all the time it is up.
static func drip(on: Node3D, box: Vector3, at: Vector3, n: int) -> CPUParticles3D:
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.16)
	q.material = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.5, 0.68, 0.85, 0.5), billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y, cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	var p := CPUParticles3D.new()
	Build.props(p, {
		mesh = q, amount = n, lifetime = 0.75, local_coords = false, emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX,
		emission_box_extents = box * 0.5, direction = Vector3.DOWN, spread = 8.0, initial_velocity_min = 0.2,
		initial_velocity_max = 1.4, gravity = Vector3(0.0, -13.0, 0.0), scale_amount_min = 0.6, scale_amount_max = 1.5,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, position = at,
	})
	on.add_child(p)
	return p

# The water letting go of what it was in.
static func let_go(scene: Node, at: Vector3, power := 0.5) -> void:
	Wet.burst(scene, at, Vector3.UP, power, 120.0)
