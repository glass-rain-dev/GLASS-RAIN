extends Node3D
# A medkit used, seen (2026-12-31, asked for: "add an animation for using a
# healthpack. it should take about half a second, involve you injecting yourself,
# and block you from attacking while doing it"; twice as long since that evening,
# asked for: it was "too fast and convenient"). Daybreak's left forearm comes up
# across you, the inside of it to your eye, where a port is let into the plate;
# the right hand comes over with an auto-injector in its fist and drives it home;
# the dose runs out of its window, the port's ring goes from red to green, and
# both are gone. The gun is let down out of the way by player.gd THE MEDKIT, which
# keeps the clock and gives you the health: this only poses it (`pose`, the
# seconds into it), in the space of what you hold (player.gd `_view`). Timed to
# sfx.gd `heal`: its cap at 0, its jab at JAB.

const Build = preload("res://scripts/build.gd")
const Hands = preload("res://scripts/hands.gd")

const TIME := 1.04         # the whole of it
const JAB := 0.4           # when the needle goes in (and the health comes)
const UP := 0.24           # both arms up by here
const DOSE := 0.3          # the dose running out, after it
const OFF := 0.76          # ...and the arms leaving from here
# the left arm, up and away: where its fist is, and its elbow
const FIST := [Vector3(0.115, -0.115, -0.5), Vector3(-0.24, -0.62, -0.4)]
const ELBOW := [Vector3(-0.34, -0.33, -0.27), Vector3(-0.5, -0.86, -0.2)]
const INSIDE := Vector3(0.12, 0.8, 0.62)      # the way the inside of the forearm is turned: up, and to you
const PORT := Vector3(0.0, -0.0545, 0.262)    # the port, in the arm's own space (its forearm runs down +Z)
# the injector, in the right fist: its long axis is the hand's Y, the needle down
const TIP := 0.142         # from the middle of the fist to the needle's collar
const ABOVE := 0.075       # held this far over the port before it goes in
const FROM := Vector3(0.36, -0.3, 0.16)       # where the right hand comes in from, off its place, and goes back to
const RED := Color(1.0, 0.16, 0.08)
const GREEN := Color(0.25, 1.0, 0.45)

var _left: Node3D
var _right: Node3D
var _button: Node3D
var _dose: Node3D
var _ring: StandardMaterial3D

func _init() -> void:
	var steel := Build.mat({albedo_color = Color(0.5, 0.52, 0.54), metallic = 0.85, roughness = 0.34})
	var dark := Build.mat({albedo_color = Color(0.05, 0.053, 0.058), metallic = 0.3, roughness = 0.6})
	var shell := Build.mat({albedo_color = Color(0.86, 0.87, 0.85), roughness = 0.42})
	var red := Build.mat({albedo_color = Color(0.72, 0.07, 0.05), roughness = 0.5})
	# ---- the left arm: a fist, the port in the inside of the forearm ----
	_left = Node3D.new()
	add_child(_left)
	var arm := Node3D.new()
	arm.scale = Vector3(-1.0, 1.0, 1.0)          # (built as a right one, blade_arm.gd's, and mirrored)
	_left.add_child(arm)
	var gf := Node3D.new()
	gf.transform = Transform3D(Basis(Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0)), Vector3.ZERO)
	arm.add_child(gf)
	_fist(gf, "inject_left", Vector2(0.012, 0.014), 0.011, Vector3(-0.04, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), false)
	_ring = Build.mat({albedo_color = Color(0.02, 0.02, 0.02), emission_enabled = true, emission = RED, emission_energy_multiplier = 2.2})
	_turned(_left, dark, 0.021, 0.024, 0.012, PORT + Vector3(0.0, 0.003, 0.0))
	_turned(_left, _ring, 0.0165, 0.0165, 0.004, PORT + Vector3(0.0, -0.0045, 0.0))
	_turned(_left, steel, 0.0125, 0.0125, 0.005, PORT + Vector3(0.0, -0.0052, 0.0))
	_turned(_left, dark, 0.006, 0.006, 0.005, PORT + Vector3(0.0, -0.0056, 0.0))
	# ---- the right hand, and the injector in it ----
	_right = Node3D.new()
	add_child(_right)
	_fist(_right, "inject_right", Vector2(0.015, 0.015), 0.0145, Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.1, 1.0), true)
	_turned(_right, shell, 0.0145, 0.0145, 0.106, Vector3(0.0, 0.005, 0.0))
	_turned(_right, red, 0.0151, 0.0151, 0.012, Vector3(0.0, -0.052, 0.0))
	_turned(_right, dark, 0.0135, 0.0135, 0.052, Vector3(0.0, -0.083, 0.0))             # the window, and the dose in it
	_dose = _turned(_right, Build.mat({albedo_color = Color(0.9, 0.42, 0.1), emission_enabled = true, emission = Color(1.0, 0.45, 0.1),
		emission_energy_multiplier = 1.3, roughness = 0.2}), 0.0143, 0.0143, 0.046, Vector3(0.0, -0.083, 0.0))
	_turned(_right, shell, 0.009, 0.0148, 0.022, Vector3(0.0, -0.12, 0.0))
	_turned(_right, steel, 0.0016, 0.0016, 0.026, Vector3(0.0, -TIP - 0.008, 0.0), 6)
	_button = _turned(_right, red, 0.0095, 0.0095, 0.02, Vector3(0.0, 0.066, 0.0))
	pose(0.0)

# A turned part standing on Y: its foot's radius, its top's, its height.
func _turned(on: Node3D, mat: Material, r0: float, r1: float, h: float, at: Vector3, seg := 18) -> MeshInstance3D:
	var c := CylinderMesh.new()
	Build.props(c, {bottom_radius = r0, top_radius = r1, height = h, radial_segments = seg, rings = 1, material = mat})
	var m := MeshInstance3D.new()
	Build.props(m, {mesh = c, position = at, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	on.add_child(m)
	return m

# A right fist closed round `half` (its Y the way the knuckles run, index up, the
# back of it +X), its forearm off along `fore`; the thumb down over the front, or
# (`press`) on top of what it holds.
func _fist(gf: Node3D, name_: String, half: Vector2, round_: float, lean: Vector3, fore: Vector3, press: bool) -> void:
	var h := Hands.new(name_)
	var mcp: Array = []
	var sk := Vector3.ZERO
	for f in [[0.034, 0.0128, 0.004, [0.05, 0.033, 0.026]], [0.011, 0.0134, 0.004, [0.054, 0.035, 0.028]],
			[-0.012, 0.0128, 0.006, [0.05, 0.033, 0.026]], [-0.033, 0.0112, 0.01, [0.042, 0.028, 0.023]]]:
		mcp.append(h.wrap_finger(gf, f[0], f[1], f[2], f[3], 1.0, Vector2.ZERO, half, round_))
		sk += mcp[mcp.size() - 1] / 4.0
	var wrist := h.hand_body(gf, mcp, Vector3.RIGHT, Vector3.BACK, lean, fore)
	var root := sk.lerp(wrist, 0.55) + Vector3(-0.02, 0.012, 0.0)
	if press:
		h.thumb(gf, [root, Vector3(-0.024, 0.052, 0.034), Vector3(-0.02, 0.076, 0.022), Vector3(-0.009, 0.089, 0.008), Vector3(0.003, 0.089, -0.004)],
			0.0132, Vector3(-0.6, 0.8, 0.0).normalized())
	else:
		h.thumb(gf, [root, Vector3(-0.024, 0.05, 0.02), Vector3(-0.034, 0.046, -0.006), Vector3(-0.036, 0.03, -0.026), Vector3(-0.031, 0.012, -0.034)],
			0.0132, Vector3(-1.0, 0.0, -0.4).normalized())

# `t` seconds into it.
func pose(t: float) -> void:
	var up := 1.0 - pow(1.0 - clampf(t / UP, 0.0, 1.0), 3.0)
	var off := smoothstep(OFF, TIME, t)
	var here := up * (1.0 - off * off)
	# the blow of it, down through the arm and back
	var give := exp(-maxf(t - JAB, 0.0) * 17.0) * smoothstep(JAB - 0.012, JAB + 0.012, t)
	var fist: Vector3 = (FIST[1] as Vector3).lerp(FIST[0], here) + Vector3(0.0, -0.02, -0.004) * give
	var elbow: Vector3 = (ELBOW[1] as Vector3).lerp(ELBOW[0], here) + Vector3(0.0, -0.012, 0.0) * give
	var z := (elbow - fist).normalized()
	var y := -(INSIDE - z * INSIDE.dot(z)).normalized()
	_left.transform = Transform3D(Basis(y.cross(z), y, z), fist)
	# the needle over the port, then in it
	var port := _left.transform * PORT
	var axis := (-y + Vector3(0.95, 0.1, -0.15)).normalized()
	var over := ABOVE * (1.0 + 0.35 * smoothstep(UP * 0.6, JAB - 0.06, t)) * (1.0 - smoothstep(JAB - 0.055, JAB, t))
	over += 0.09 * smoothstep(OFF - 0.03, OFF + 0.09, t)
	var side := Vector3(0.75, -0.62, 0.62)
	var hz := (side - axis * side.dot(axis)).normalized()
	var away := maxf(1.0 - up, smoothstep(OFF + 0.05, TIME, t))
	_right.transform = Transform3D(Basis(axis.cross(hz), axis, hz), port + axis * (TIP + over) + FROM * away)
	# the button down, the dose run out of the window, the ring turned
	var k := smoothstep(JAB, JAB + DOSE, t)
	_button.position.y = 0.066 - 0.009 * k
	_dose.scale.y = maxf(1.0 - k, 0.02)
	_dose.position.y = -0.083 - 0.023 * k
	_ring.emission = RED.lerp(GREEN, k)
	_ring.emission_energy_multiplier = 2.2 + 3.0 * k * (1.0 - off)
