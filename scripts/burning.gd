extends RefCounted
# What DRAGON'S BREATH does to be seen (2026-12-31, asked for: "id like it to go
# from a solid color to a sort of light film of fire that hugs the top of the
# model, no smoke"): a film of flame laid over every mesh of a man, a drone or a
# Mangler (fire_film.gdshader), as the drowned's water and SHELLSHOCK's static
# are, and over either of those (`wear`: whatever else lies on him is under it).
# It takes in a fifth of a second, gutters over the last half second of the burn,
# and goes on a moment over one who dies in it. Until then he was tinted orange.
# The damage is theirs (bot.gd, mangler.gd `ignite`); this is only how it looks.

const TAKE := 5.0          # how fast it takes, a second
const GUTTER := 0.5        # the end of the burn it dies down over
const AFTER := 1.8         # ...and over the dead
const SHELLS := [0.0, 0.18, 0.4, 0.68, 1.0]    # the film on him, and the licks over him (each one more drawing of him)

var mats: Array[ShaderMaterial] = []
var _root: Node
var _skip: Array
var _k := 0.0
var _flow := Vector3.ZERO

# On everything under `root` but `skip`; `tall` his height (0: a drone, a thing
# of many parts), `size` the flames' own; `under` what he already wears.
func _init(root: Node, tall: float, size: float, under: Material, skip: Array = []) -> void:
	_root = root
	_skip = skip
	var seed := randf() * 40.0
	for k: float in SHELLS:
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/fire_film.gdshader")
		for e: Array in [["shell", k], ["tall", tall], ["size", size], ["seed", seed], ["heat", 0.0]]:
			m.set_shader_parameter(e[0], e[1])
		if not mats.is_empty():
			mats[-1].next_pass = m
		mats.append(m)
	wear(under)

# Laid on again, over `under`.
func wear(under: Material) -> void:
	mats[-1].next_pass = under
	lay(_root, mats[0], _skip)

# Every tick he burns: `left` of it to go, `vel` how he is moving.
func tick(delta: float, left: float, vel: Vector3) -> void:
	_k = move_toward(_k, clampf(left / GUTTER, 0.0, 1.0), delta * TAKE)
	_flow = _flow.lerp(-Vector3(vel.x, 0.0, vel.z) * 0.11, 1.0 - exp(-6.0 * delta))
	_heat(_k)
	for m in mats:
		m.set_shader_parameter("wind", _flow)

func _heat(k: float) -> void:
	for m in mats:
		m.set_shader_parameter("heat", k)

# He is dead in it: it burns down where he lies, then is taken off.
func out(on: Node) -> void:
	var tw := on.create_tween()
	tw.tween_method(_heat, maxf(_k, 0.7), 0.0, AFTER)
	tw.tween_callback(off.bind(null))

func off(under: Material) -> void:
	if is_instance_valid(_root):
		lay(_root, under, _skip)

static func lay(root: Node, m: Material, skip: Array = []) -> void:
	var todo: Array[Node] = [root]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n in skip:
			continue
		todo.append_array(n.get_children())
		if n is MeshInstance3D:
			(n as MeshInstance3D).material_overlay = m
