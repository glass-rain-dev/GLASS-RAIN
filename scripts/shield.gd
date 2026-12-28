extends StaticBody3D
# A warden's ballistic shield: a tall curved plate, its wings swept back round
# the bearer's flanks, a slit viewport near the top. It physically intercepts
# the player's fire: raycasts and pellets strike the plate instead of the
# warden (or any ally sheltering behind him), soaking it into the plate's own
# integrity. Every hit rings off it in sparks and no hitmarker, so you can see
# what you are doing to it: the face scars, then cracks, the viewport goes,
# and spent, it tears off his arm. It sits on its own collision layer, so the
# garrison's own sight and fire pass through it; only yours stops on it.
#
# The plate's pose is the warden's business (bot.gd sets its transform every
# frame); a melee blow on it knocks his guard aside (melee_struck).

const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Build = preload("res://scripts/build.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const Line = preload("res://scripts/line_kit.gd")
const Tex = preload("res://scripts/tex.gd")
const Main = preload("res://scripts/main.gd")

const LAYER := 1 << 10
const WIDTH := 0.6             # the flat face, in rig units (times the bearer's scale)
const WING := 0.17             # each swept wing
const WING_SWEEP := 0.65       # radians the wings fold back
const HEIGHT := 1.5
const THICK := 0.045
# where the bearer's hand closes on the handle, in the plate's own space (rig
# units): [the bar, the index side, the palm side] (see bot.gd _grip_xf)
const GRIP := [Vector3(0.05, 0.16, 0.075), Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0)]

var hp := 650.0
var hp_max := 650.0
var _warden: Node
var _plate: Node3D             # everything you see (it tumbles off on its own when it breaks)
var _face: StandardMaterial3D
var _glass: StandardMaterial3D
var _cracks: Array[MeshInstance3D] = []
var _stage := 0                # 0 sound, 1 scarred, 2 cracked
var _broken := false
var _ping_cd := 0.0

func setup(sc: float, shield_hp: float, warden: Node, glow: Color) -> void:
	hp = shield_hp
	hp_max = shield_hp
	_warden = warden
	collision_layer = LAYER
	collision_mask = 0
	add_to_group("shield")
	_face = Build.mat({albedo_color = Color(0.2, 0.215, 0.24), roughness = 0.5, metallic = 0.45})
	var paint := Build.mat({
		# the painted band across the face
		albedo_color = Color("ad512e"), roughness = 0.75,
	})
	var rim := Build.mat({
		# the rubber edge, the handle, the straps
		albedo_color = Color(0.035, 0.035, 0.04), roughness = 0.95,
	})
	_glass = Build.mat({
		# the viewport: smoked, with his eyes behind it
		albedo_color = Color(0.05, 0.06, 0.07), roughness = 0.06, metallic = 0.8, emission_enabled = true,
		emission = glow, emission_energy_multiplier = 0.15,
	})
	var ember := Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = glow})
	var crack := Build.mat({
		# bright fractures, so the damage reads from range
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(0.85, 0.82, 0.75),
	})
	_plate = Node3D.new()
	add_child(_plate)
	_dress_plate(sc, rim, paint)
	var w := WIDTH * sc
	var h := HEIGHT * sc
	var t := THICK * sc
	var wing := WING * sc
	# the face, and its wings swept back from each edge
	_box(Vector3(w, h, t), Vector3.ZERO, Vector3.ZERO, _face, true)
	for s in [1.0, -1.0]:
		var hinge := Vector3(s * w * 0.5, 0.0, 0.0)
		var yaw: float = -s * WING_SWEEP
		var mid := hinge + Basis(Vector3.UP, yaw) * Vector3(s * wing * 0.5, 0.0, 0.0)
		_box(Vector3(wing, h * 0.985, t), mid, Vector3(0.0, yaw, 0.0), _face, true)
		# the rubber edge down the wing's outer side
		var edge := hinge + Basis(Vector3.UP, yaw) * Vector3(s * wing, 0.0, 0.0)
		_box(Vector3(t * 1.6, h * 0.985, t * 1.6), edge, Vector3(0.0, yaw, 0.0), rim, false)
	# rubber along the top and the foot, reinforcing ribs across the face
	_box(Vector3(w * 1.02, t * 1.6, t * 1.7), Vector3(0.0, h * 0.5, 0.0), Vector3.ZERO, rim, false)
	_box(Vector3(w * 1.02, t * 1.6, t * 1.7), Vector3(0.0, -h * 0.5, 0.0), Vector3.ZERO, rim, false)
	_box(Vector3(w * 0.98, 0.09 * sc, t * 0.3), Vector3(0.0, -h * 0.2, -t * 0.55), Vector3.ZERO, paint, false)
	# the viewport: a slit of smoked glass in a raised frame near the top
	var vy := h * 0.5 - 0.2 * sc
	_box(Vector3(0.3 * sc, 0.09 * sc, t * 0.8), Vector3(0.0, vy, -t * 0.45), Vector3.ZERO, rim, false)
	_box(Vector3(0.26 * sc, 0.058 * sc, t * 0.5), Vector3(0.0, vy, -t * 0.8), Vector3.ZERO, _glass, false)
	for s in [1.0, -1.0]:
		_box(Vector3(0.04, 0.025, 0.02) * sc, Vector3(s * (w * 0.5 - 0.05 * sc), h * 0.5 - 0.05 * sc, -t * 0.7), Vector3.ZERO, ember, false)
	# the handle and the forearm cuff on the back, where his hand and arm go
	var g: Vector3 = GRIP[0]
	_box(Vector3(0.035, 0.15, 0.035) * sc, g * sc, Vector3.ZERO, rim, false)
	for dy in [0.09, -0.09]:
		_box(Vector3(0.035, 0.03, 0.07) * sc, Vector3(g.x, g.y + dy, 0.045) * sc, Vector3.ZERO, rim, false)
	_box(Vector3(0.16, 0.06, 0.05) * sc, Vector3(-0.12, -0.08, 0.05) * sc, Vector3(0.0, 0.0, 0.5), rim, false)
	# the fractures, hidden until it is hurt badly enough to show them
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()
	for i in 9:
		var c := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(rng.randf_range(0.12, 0.34) * sc, 0.008 * sc, 0.004 * sc)
		bm.material = crack
		c.mesh = bm
		c.position = Vector3(rng.randf_range(-0.24, 0.24) * sc, rng.randf_range(-0.6, 0.55) * sc, -t * 0.52)
		c.rotation.z = rng.randf_range(-PI, PI)
		c.visible = false
		_plate.add_child(c)
		_cracks.append(c)

# One piece of the plate (and, for the face and wings, its collision).
# Relief is part of the falling plate. The three original collision
# panels and the independent damage cracks stay in their original spaces.
static var _relief: Array[ArrayMesh] = []

static func _strip(t: SurfaceTool, pos: Vector3, size: Vector3, angle := 0.0) -> void:
	FortKit._chamfer(t, size * 0.5, minf(0.006, size.z * 0.24), Transform3D(Basis(Vector3.BACK, angle), pos))

static func _emboss() -> void:
	if not _relief.is_empty():
		return
	var rim := SurfaceTool.new()
	var orange := SurfaceTool.new()
	var steel := SurfaceTool.new()
	for t: SurfaceTool in [rim, orange, steel]:
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		# Flanged vertical hinge under each swept return. Reuse the collision
		# angle so the rails stay flush when the shield is raised or dropped.
		var hinge := Transform3D(Basis(Vector3.UP, -s * WING_SWEEP), Vector3(s * WIDTH * 0.5, 0, 0))
		for j in 3:
			var y := 0.496 * (j - 1)
			FortKit._chamfer(rim, Vector3(0.053, 0.195, 0.008), 0.005, hinge.translated_local(Vector3(s * 0.076, y, -0.026)))
			for k: float in [-1, 1]:
				var xf := hinge.translated_local(Vector3(s * 0.076, y + k * 0.158, -0.035))
				FortKit._chamfer(steel, Vector3(0.043, 0.012, 0.006), 0.004, xf)
			FortKit._frustum(steel, 0.022, 0.022, 0.21, 14, Transform3D(Basis.IDENTITY, Vector3(s * 0.296, y, -0.028)), true, true)
		_strip(rim, Vector3(s * 0.191, 0.138, -0.026), Vector3(0.027, 0.493, 0.015))
		_strip(steel, Vector3(s * 0.189, 0.366, -0.035), Vector3(0.022, 0.091, 0.012))
		_strip(rim, Vector3(s * 0.141, 0.406, -0.026), Vector3(0.136, 0.022, 0.016), s * 0.51)
		_strip(rim, Vector3(s * 0.14, -0.146, -0.026), Vector3(0.135, 0.024, 0.018), -s * 0.67)
		_strip(rim, Vector3(s * 0.276, 0, -0.029), Vector3(0.043, 1.451, 0.023))
		_strip(steel, Vector3(s * 0.237, -0.015, -0.027), Vector3(0.012, 1.346, 0.014))
		_strip(rim, Vector3(s * 0.17, 0.552, -0.043), Vector3(0.042, 0.168, 0.042))
		_strip(orange, Vector3(s * 0.212, 0.552, -0.033), Vector3(0.025, 0.125, 0.013))
		_strip(steel, Vector3(s * 0.096, 0.475, -0.038), Vector3(0.208, 0.028, 0.027), s * 0.149)
		for i in 7:
			FortKit._frustum(steel, 0.013, 0.01, 0.013, 8, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5),
				Vector3(s * 0.275, -0.644 + 0.21 * i, -0.044)), true, true)
		for i in 4:
			_strip(rim, Vector3(0.127 * s, -0.437 - i * 0.048, -0.032), Vector3(0.176, 0.032, 0.019), -s * 0.125)
			_strip(steel, Vector3(0.127 * s, -0.428 - i * 0.048, -0.042), Vector3(0.168, 0.009, 0.01), -s * 0.125)
		for j: float in [-1.0, 1.0]:
			_strip(steel, Vector3(s * 0.226, j * 0.679, -0.045), Vector3(0.157, 0.04, 0.026), s * j * 0.559)
	_strip(steel, Vector3(0, 0.616, -0.038), Vector3(0.36, 0.024, 0.032))
	var mark := Line.stamp_geometry(Vector3(0, 0.008, -THICK * 0.5 - 0.002), Vector3.FORWARD, 0.185)
	for i in mark.indices:
		orange.set_normal(Vector3.FORWARD)
		orange.add_vertex(mark.vertices[i])
	_strip(rim, Vector3(0, -0.693, -0.028), Vector3(0.517, 0.069, 0.025))
	for i in 7:
		_strip(rim, Vector3((i - 3) * 0.074, -0.3, -0.037), Vector3(0.038, 0.112, 0.012), -0.47)
	for t: SurfaceTool in [rim, orange, steel]:
		_relief.append(t.commit())

func _dress_plate(sc: float, rim: Material, paint: Material) -> void:
	_emboss()
	var enamel := Tex.uniform(509, true)
	var steel := Build.mat({albedo_color = Color("67696b"), metallic = 0.63, roughness = 0.58})
	for mat: StandardMaterial3D in [_face, paint, steel]:
		Build.props(mat, {albedo_texture = enamel["albedo"], normal_enabled = true, normal_texture = enamel["normal"],
			normal_scale = 0.69, roughness_texture = enamel["rough"], roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED,
			uv1_triplanar = true, uv1_scale = Vector3.ONE * 1.38})
	for i in _relief.size():
		var mi := MeshInstance3D.new()
		Build.props(mi, {mesh = _relief[i], scale = Vector3.ONE * sc, material_override = [rim, paint, steel][i]})
		_plate.add_child(mi)

func _box(size: Vector3, pos: Vector3, rot: Vector3, mat: Material, solid: bool) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	Build.props(mi, {
		mesh = bm, position = pos, rotation = rot,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if solid else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	_plate.add_child(mi)
	if solid:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size + Vector3(0.0, 0.0, 0.03)   # a touch thick, so a grazing round can't slip the seam
		Build.props(cs, {shape = box, position = pos, rotation = rot})
		add_child(cs)

func _process(delta: float) -> void:
	_ping_cd = maxf(0.0, _ping_cd - delta)

func take_damage(amount: float, point: Vector3) -> void:
	if _broken:
		return
	amount *= Main.mark_mult(self)   # SUNDER (main.gd)
	hp -= amount
	# it rings: sparks off the face, a clang, and no hitmarker (nothing got through)
	if point != Vector3.ZERO and _ping_cd <= 0.0:
		_ping_cd = 0.05
		var face := -global_transform.basis.z
		Fx.impact(get_tree().current_scene, point, face, Color(1.0, 0.82, 0.5), 0.7, false, false)
		Sfx.play_3d(self, point, "shield_ping", -3.0, randf_range(0.9, 1.12))
	if _warden != null and is_instance_valid(_warden) and _warden.has_method("shield_hit"):
		_warden.shield_hit(amount)
	var k := hp / hp_max
	if _stage < 1 and k < 0.66:
		_stage = 1
		_face.albedo_color = Color(0.105, 0.11, 0.12)
		_face.roughness = 0.7
		for i in 4:
			_cracks[i].visible = true
	if _stage < 2 and k < 0.33:
		_stage = 2
		for c in _cracks:
			c.visible = true
		_glass.albedo_color = Color(0.32, 0.32, 0.3)   # the viewport stars
		_glass.roughness = 0.8
		Sfx.play_3d(self, global_position, "impact", 0.0, 0.6)
	if hp <= 0.0:
		break_shield()

# A melee blow on the plate: his guard is knocked wide open for a moment.
func melee_struck() -> void:
	if _broken:
		return
	if _warden != null and is_instance_valid(_warden) and _warden.has_method("shield_bashed"):
		_warden.shield_bashed()

func break_shield() -> void:
	if _broken:
		return
	_broken = true
	collision_layer = 0                       # stop intercepting shots
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	if _warden != null and is_instance_valid(_warden) and _warden.has_method("shield_down"):
		_warden.shield_down()
	Sfx.play_3d(self, global_position, "wyn_clang", 0.0, 0.62)
	Fx.impact(get_tree().current_scene, global_position, -global_transform.basis.z, Color(1.0, 0.8, 0.5), 1.6, false, true)
	# the plate tears free and falls flat on its face, out in front of him
	var xf := _plate.global_transform
	remove_child(_plate)
	get_tree().current_scene.add_child(_plate)
	_plate.global_transform = xf
	var fwd := -xf.basis.z
	fwd.y = 0.0
	var land := xf.origin + fwd.normalized() * 0.5
	var q := PhysicsRayQueryParameters3D.create(land + Vector3.UP, land + Vector3.DOWN * 4.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	land.y = (hit.position as Vector3).y + THICK if not hit.is_empty() else xf.origin.y - 0.9
	var down := xf.basis.orthonormalized().rotated(xf.basis.x.normalized(), -PI * 0.5).get_rotation_quaternion()
	var tw := _plate.create_tween()
	tw.set_parallel(true)
	tw.tween_property(_plate, "position", land, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_plate, "quaternion", down, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_interval(6.0)
	tw.chain().tween_property(_plate, "scale", Vector3(1.0, 1.0, 0.01), 0.6)
	tw.chain().tween_callback(_plate.queue_free)
	queue_free()
