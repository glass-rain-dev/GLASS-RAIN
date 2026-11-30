extends Node3D
# Flying pieces that land: stone and grit from a blast, or gibs. Thrown out
# under gravity and tumbling, each piece casts a ray along its step so nothing
# falls through a floor; it bounces off what it hits (with a knock, the first
# couple of times), slides to rest, lies there a while, then sinks away. One
# node per burst, freed when its last piece is gone.
#
# `on_land(pos, normal)` is called the first time each piece hits something:
# gibs leave a splash of blood where they fall.

const Sfx = preload("res://scripts/sfx.gd")
const Build = preload("res://scripts/build.gd")

var on_land: Callable
var sound := ""                  # the knock a piece makes landing ("" for none)
var hold := 6.0                  # seconds a piece lies at rest before it sinks
var exclude: Array[RID] = []

var _m: Array[MeshInstance3D] = []
var _v: Array[Vector3] = []
var _w: Array[Vector3] = []
var _rest: Array[float] = []
var _hits: Array[int] = []
var _size: Array[float] = []
var _shape: Array[Vector3] = []

func add(mesh: Mesh, mat: Material, pos: Vector3, vel: Vector3, size: float, stretch := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	Build.props(mi, {
		mesh = mesh, material_override = mat, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	add_child(mi)
	Build.props(mi, {
		global_position = pos, rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU),
		scale = stretch * size,
	})
	_m.append(mi)
	_v.append(vel)
	_w.append(Vector3(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0), randf_range(-14.0, 14.0)))
	_rest.append(0.0)
	_hits.append(0)
	_size.append(size)
	_shape.append(stretch)

func _physics_process(delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = null
	var alive := 0
	for i in _m.size():
		var mi := _m[i]
		if mi == null:
			continue
		alive += 1
		var v := _v[i]
		if v == Vector3.ZERO:
			_rest[i] += delta
			if _rest[i] > hold:
				# sink away into the floor rather than pop out of existence
				var k := clampf((_rest[i] - hold) / 1.5, 0.0, 1.0)
				mi.scale = _shape[i] * _size[i] * (1.0 - k)
				if k >= 1.0:
					mi.queue_free()
					_m[i] = null
			continue
		if space == null:
			space = get_world_3d().direct_space_state
		v.y -= 14.0 * delta
		var from := mi.global_position
		var to := from + v * delta
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			mi.global_position = to
			mi.quaternion = (Quaternion.from_euler(_w[i] * delta) * mi.quaternion).normalized()   # turning it, keeping its size
		else:
			var nrm: Vector3 = hit.normal
			var speed := v.length()
			mi.global_position = (hit.position as Vector3) + nrm * (0.02 + _size[i] * 0.3)
			if _hits[i] == 0 and on_land.is_valid():
				on_land.call(hit.position, nrm)
			if _hits[i] < 2 and speed > 2.0 and sound != "" and i % 2 == 0:
				Sfx.play_3d(self, hit.position, sound, -12.0 - float(_hits[i]) * 5.0, randf_range(0.8, 1.2))
			_hits[i] += 1
			v = v.bounce(nrm) * 0.32
			v += Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4)) * minf(speed, 3.0)
			_w[i] *= 0.5
			if v.length() < 0.5 or _hits[i] >= 4 or nrm.y > 0.7 and v.length() < 1.2:
				v = Vector3.ZERO
		_v[i] = v
	if alive == 0:
		queue_free()
