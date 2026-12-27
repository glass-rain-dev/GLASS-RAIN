extends RefCounted
# Per soldier. Skinned cloth keeps the same surfaces and LODs in every
# climate. No extra passes, physics bodies or animation tracks.
const SHADER = preload("res://scripts/field_gear.gdshader")
const FABRIC := ["cloth", "suit", "web", "cover", "bala", "sash", "ghillie", "tape"]
const LEATHER := ["boot", "glove", "strap", "apron"]
const HARD := ["helm", "armour", "plate", "metal", "gun", "rubber"]
const SOIL_MAPS := [0, 1, 10, 12, 14, 19] # field, catacombs, causeway, breach, valley, slums
static var _tile: ImageTexture

var mesh: MeshInstance3D
var cloth: ShaderMaterial
var plate: ShaderMaterial
var exposure := Vector4.ZERO
var wind := Vector3.ZERO
var _age := 0.0
var _period := 0.0
var _first := true
var _drowned := false
var _phase := 0.0

# Six impressions per man fit in the remaining instance uniforms. Close
# groups chew up the same spot. Keep the larger scars under sustained fire.
var _marks := PackedVector4Array()
var _parts := PackedInt32Array()
const MAX_MARKS := 6

func strike(at: Vector3, axis: Vector3, region: int, amount: float, blast: bool) -> void:
	var radius := lerpf(0.029, 0.064, smoothstep(6.0, 90.0, amount))
	if blast:
		radius *= 2.0
	var slot := _marks.size()
	var smallest := 0
	for i in _marks.size():
		var m := _marks[i]
		if absf(m.w) < absf(_marks[smallest].w):
			smallest = i
		if _parts[i] == region and (m.w < 0.0) == blast and at.distance_to(Vector3(m.x, m.y, m.z)) < 0.016:
			slot = i
			radius = maxf(radius, minf(absf(m.w) + 0.005, 0.14 if blast else 0.072))
			break
	if slot == MAX_MARKS:
		slot = smallest
	var mark := Vector4(at.x, at.y, at.z, -radius if blast else radius)
	if slot == _marks.size():
		_marks.append(mark)
		_parts.append(region)
	else:
		_marks[slot] = mark
		_parts[slot] = region
	mesh.set_instance_shader_parameter("scar%d" % slot, mark)
	mesh.set_instance_shader_parameter("plane%d" % slot, Vector4(axis.x, axis.y, axis.z, region))

# RG contains the slope of the beads, B their footprint, A a separate
# seamless fractal dirt mask. A local generator leaves the run seed alone.
static func weather_tile() -> ImageTexture:
	if _tile != null:
		return _tile
	const SIZE := 256
	var noise := FastNoiseLite.new()
	noise.seed = 1339
	noise.frequency = 0.058
	noise.fractal_octaves = 4
	var im := noise.get_seamless_image(SIZE, SIZE)
	im.convert(Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			im.set_pixel(x, y, Color(0.5, 0.5, 0, im.get_pixel(x, y).r))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2817
	for i in 690:
		var cx := rng.randi_range(0, SIZE - 1)
		var cy := rng.randi_range(0, SIZE - 1)
		var r := 1.2 + pow(rng.randf(), 3.0) * 3.1
		var h := r * rng.randf_range(0.85, 1.65)
		for j in range(-ceili(h), ceili(h) + 1):
			for k in range(-ceili(r), ceili(r) + 1):
				var p := Vector2(k / r, j / h)
				if p.length_squared() >= 1.0:
					continue
				var x := posmod(cx + k, SIZE)
				var y := posmod(cy + j, SIZE)
				var a := 1.0 - smoothstep(0.59, 1.0, p.length_squared())
				im.set_pixel(x, y, Color(0.5 + 0.48 * p.x, 0.5 + 0.48 * p.y, a, im.get_pixel(x, y).a))
	im.generate_mipmaps()
	_tile = ImageTexture.create_from_image(im)
	return _tile

static func wears(slot: String) -> bool:
	return slot == "gear" or slot in FABRIC or slot in LEATHER or slot in HARD

func _init(mi: MeshInstance3D, phase: float, drowned: bool) -> void:
	mesh = mi
	_phase = phase
	_period = phase * 0.043
	_drowned = drowned

# Keep the original materials for hit flashes, burns and specialist colours.
# Only the two changing tints need to be forwarded after the initial fitting.
func fit(slot: String, source: StandardMaterial3D, body_mat: StandardMaterial3D,
		plate_mat: StandardMaterial3D, soft_pack: bool) -> Material:
	if not wears(slot):
		return source
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("dye", source.albedo_color)
	m.set_shader_parameter("use_color", source.vertex_color_use_as_albedo)
	m.set_shader_parameter("finish", Vector4(source.uv1_scale.x, source.normal_scale if source.normal_enabled else 0.0,
		source.roughness, source.metallic))
	m.set_shader_parameter("weave", source.albedo_texture)
	m.set_shader_parameter("grain", source.normal_texture)
	m.set_shader_parameter("nap", source.roughness_texture)
	m.set_shader_parameter("weather_map", weather_tile())
	var soft := slot in FABRIC or (slot == "gear" and soft_pack)
	m.set_shader_parameter("absorbency", 1.0 if soft else (0.55 if slot in LEATHER else 0.05))
	m.set_shader_parameter("undersuit", slot in ["cloth", "suit", "glove", "bala"])
	var shed := slot in ["gun", "metal", "rubber", "tape", "sash", "strap"]
	m.set_shader_parameter("retention", 0.21 if shed else 1.0)
	if source == body_mat:
		cloth = m
	if source == plate_mat:
		plate = m
	return m

# Called on the physics tick. Sample the same layer as the storm's roof
# test at this soldier, independent of the player's cover and camera.
func weather(delta: float, bot: CharacterBody3D, scale: float, level: int, water: Callable) -> void:
	_age += delta
	if _age < _period:
		return
	var dt := _age
	_age = 0.0
	_period = 0.31 + _phase * 0.029
	var at := bot.global_position
	var storm := bot.get_tree().get_first_node_in_group(&"storm")
	var sky := Vector4.ZERO
	if storm != null:
		sky = storm.call("field_conditions")
	wind = Vector3(sky.x, 0, sky.y)
	if sky != Vector4.ZERO:
		var start := at + Vector3.UP * (1.62 * scale)
		var space := bot.get_world_3d().direct_space_state
		var ray := PhysicsRayQueryParameters3D.create(start, start + Vector3.UP * 40.0, 1, [bot.get_rid()])
		if not space.intersect_ray(ray).is_empty():
			sky = Vector4.ZERO
			wind = Vector3.ZERO
		elif wind.length_squared() > 0.01:
			ray.to = start - wind.normalized() * 5.0
			if not space.intersect_ray(ray).is_empty():
				wind *= 0.14
	var speed := Vector2(bot.velocity.x, bot.velocity.z).length()
	var surface: float = water.call(at)
	var depth := maxf(0.0, (surface - at.y) / scale)
	var in_water := is_finite(surface)
	var rain := maxf(sky.z, 0.85 if _drowned else 0.0)
	var snow := sky.w * (1.0 - 0.42 * smoothstep(1.5, 7.0, speed))
	var soil := 0.0
	if level in SOIL_MAPS and bot.is_on_floor() and speed > 0.4:
		soil = (0.12 + 0.88 * maxf(rain, float(in_water))) * minf(1.0, speed * 0.54)
	var before := exposure
	# Patrols out in the rain have already been there for a while. Once
	# under cover, dry by degrees. Snow shakes off on the run.
	exposure.x = move_toward(exposure.x, rain, dt * (0.22 if rain > exposure.x else 0.041))
	exposure.y = move_toward(exposure.y, snow, dt * (0.11 if snow > exposure.y else 0.09 + speed * 0.019))
	if _first and storm != null:
		exposure.x = rain * 0.67
		exposure.y = snow * 0.56
		_first = false
	var wash := 0.17 if depth > 0.31 else 0.002 + rain * 0.009
	exposure.z = clampf(exposure.z + dt * (soil * 0.093 - wash), 0.0, 1.0)
	var rise := minf(2.0, depth + 0.14 + minf(0.19, speed * 0.032)) if in_water else 0.0
	exposure.w = maxf(rise, exposure.w - 0.037 * dt)
	if exposure != before:
		mesh.set_instance_shader_parameter(&"exposure", exposure)

# Small damped springs in the character's frame. A tight load transfers
# its movement to the loose canvas, while the sling follows the gun.
var load_offset := Vector3.ZERO
var loose_offset := Vector3.ZERO
var sling_offset := Vector3.ZERO
var _load_v := Vector3.ZERO
var _loose_v := Vector3.ZERO
var _sling_v := Vector3.ZERO
var _velocity := Vector3.ZERO
var _gun := Vector3.ZERO
var _time := 0.0
var moving := false

func move(delta: float, basis: Basis, velocity: Vector3, yaw: float, gun: Transform3D, gait: float, stride: float) -> void:
	if delta <= 0.0:
		return
	var point := gun * Vector3(0, 0, -0.38)
	var push := Vector3.ZERO
	var pull := Vector3.ZERO
	if moving and delta < 0.25:
		push = ((_velocity - velocity) / delta).limit_length(32.0)
		pull = ((_gun - point) / delta).limit_length(3.1)
	_velocity = velocity
	_gun = point
	moving = true
	_time += delta
	var gust := basis.inverse() * wind * (0.86 + 0.14 * sin(7.0 * _time + _phase))
	var step := Vector3(sin(gait * TAU), -cos(gait * TAU * 2.0), 0.3 * sin(gait * TAU * 2.0)) * stride
	var turn := clampf(yaw, -5.0, 5.0)
	var load_goal := (push * 0.00066 + step * 0.013 - Vector3.RIGHT * turn * 0.003).limit_length(0.024)
	var air := gust - velocity * 0.105
	var tail_goal := (air * 0.068 + push * 0.0023 + step * 0.03 - Vector3.RIGHT * turn * 0.014).limit_length(0.105)
	tail_goal.z = maxf(-0.012, tail_goal.z)
	tail_goal.y = maxf(tail_goal.y, 0.32 * tail_goal.length() - 0.015)
	# The slack already hangs along gun-local down in the mesh. Let
	# gravity take over as the rifle rolls, keeping both swivels fixed.
	var along := gun.basis.z.normalized()
	var sag := (Vector3.DOWN + gun.basis.y).slide(along) * 0.064
	var tug := air * 0.052 + pull * 0.027 + push * 0.0014 + step * 0.022 + Vector3.RIGHT * turn * 0.012
	var sling_goal := (sag + tug.slide(along)).limit_length(0.078)
	var t := minf(delta, 0.18)
	while t > 0.0:
		var h := minf(t, 1.0 / 120.0)
		_load_v += ((load_goal - load_offset) * 420.0 - _load_v * 26.0) * h
		load_offset += _load_v * h
		_loose_v += ((tail_goal + load_offset - loose_offset) * 149.0 - _loose_v * 10.8) * h
		loose_offset += _loose_v * h
		_sling_v += ((sling_goal - sling_offset) * 220.0 - _sling_v * 13.5) * h
		sling_offset += _sling_v * h
		t -= h
	mesh.set_instance_shader_parameter(&"load_shift", load_offset)
	mesh.set_instance_shader_parameter(&"loose_end", loose_offset)
	mesh.set_instance_shader_parameter(&"sling", sling_offset)

func release() -> void:
	moving = false
	load_offset = Vector3.ZERO
	loose_offset = Vector3.ZERO
	sling_offset = Vector3.ZERO
	_load_v = Vector3.ZERO
	_loose_v = Vector3.ZERO
	_sling_v = Vector3.ZERO
	for param in [&"load_shift", &"loose_end", &"sling"]:
		mesh.set_instance_shader_parameter(param, Vector3.ZERO)
