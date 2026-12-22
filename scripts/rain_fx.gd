extends RefCounted
# What THE RAIN's water throws off when it is moved, in his TYPHOON stage
# (rain.gd, rain_claw.gd, rain_flood.gd, wreck.gd): torn sheets of it, the
# beads they come to, and the mist left hanging.

const Fx = preload("res://scripts/fx.gd")
const Tex = preload("res://scripts/tex.gd")
const Strike = preload("res://scripts/boss_fx.gd")
const FOAM := Color(0.50, 0.58, 0.65)

static var _quad: QuadMesh
static func sheet() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/rain_sheet.gdshader")
		m.set_shader_parameter("grain", Tex.masonry_grain())
		_quad.material = m
	return _quad

# Thrown up at `at`, for the most part `dir`, `power` 1 being about what a hunk
# makes coming down in the wet: sheets of a metre and a half, four metres up.
# `wide`: how far off `dir` it goes (degrees).
static func burst(scene: Node, at: Vector3, dir: Vector3, power := 1.0, wide := 50.0) -> void:
	if scene == null or not scene.is_inside_tree():
		return
	var n := maxi(int(9.0 * sqrt(power)), 3)
	var p := Fx._emitter(scene, at, sheet(), n, 0.62 + 0.1 * power)
	p.direction = dir.normalized()
	p.spread = wide
	p.gravity = Vector3(0.0, -12.0, 0.0)
	p.initial_velocity_min = 3.0 * sqrt(power)
	p.initial_velocity_max = 9.0 * sqrt(power)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.7 * sqrt(power)
	p.scale_amount_max = 1.7 * sqrt(power)
	p.scale_amount_curve = Fx._curve([Vector2(0.0, 0.3), Vector2(0.25, 0.85), Vector2(1.0, 1.35)])
	p.color_ramp = Fx._ramp([[0.0, Color(FOAM, 1.0)], [0.25, Color(FOAM, 0.95)], [1.0, Color(FOAM, 0.0)]])
	p.restart()
	Strike.spray(scene, at, dir, Color(FOAM * 1.15, 0.85), 0.2, 11.0 * sqrt(power), int(22.0 * power) + 4)
	if power >= 0.7:
		Strike.plume(scene, at + dir.normalized() * 0.4, dir, Color(FOAM * 0.9, 0.17), 2.6 * sqrt(power), 5.0, 1.0, int(4.0 * power) + 1)
