extends RefCounted
# What the dead drop, as models (since 2026-11-15: they were a gold cube and a
# white box with a cross laid on its lid). An ammunition can, its lid thrown
# open on a row of brass, an amber band round it that glows; and a medic's hard
# case stood on its edge, a lit red cross on both faces, so it shows whichever
# way it has turned. Each is one mesh of a few surfaces, made the first time
# one drops and shared by every pickup of its kind after (pickup.gd,
# healthkit.gd): a drop costs one node, not twenty.

const Build = preload("res://scripts/build.gd")

static var _meshes := {}
static var _mats := {}

static func _mat(key: String) -> StandardMaterial3D:
	if _mats.is_empty():
		_mats = {
			"olive": Build.mat({albedo_color = Color(0.2, 0.25, 0.13), roughness = 0.62, metallic = 0.35}),
			"olive_dark": Build.mat({albedo_color = Color(0.13, 0.16, 0.09), roughness = 0.7, metallic = 0.3}),
			"band": Build.mat({albedo_color = Color(0.95, 0.72, 0.16), roughness = 0.5, emission_enabled = true,
				emission = Color(1.0, 0.68, 0.14), emission_energy_multiplier = 1.7}),
			"brass": Build.mat({albedo_color = Color(0.88, 0.67, 0.28), roughness = 0.28, metallic = 0.9,
				emission_enabled = true, emission = Color(0.55, 0.36, 0.08), emission_energy_multiplier = 0.6}),
			"copper": Build.mat({albedo_color = Color(0.72, 0.38, 0.22), roughness = 0.3, metallic = 0.9}),
			"steel": Build.mat({albedo_color = Color(0.42, 0.44, 0.46), roughness = 0.38, metallic = 0.85}),
			"shell": Build.mat({albedo_color = Color(0.9, 0.91, 0.9), roughness = 0.45, clearcoat_enabled = true, clearcoat = 0.3}),
			"rubber": Build.mat({albedo_color = Color(0.07, 0.075, 0.08), roughness = 0.85}),
			"cross": Build.mat({albedo_color = Color(0.86, 0.1, 0.1), roughness = 0.5, emission_enabled = true,
				emission = Color(1.0, 0.1, 0.08), emission_energy_multiplier = 1.5}),
		}
	return _mats[key]

static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

static func _cyl(r0: float, r1: float, h: float, seg := 10) -> CylinderMesh:
	var m := CylinderMesh.new()
	Build.props(m, {bottom_radius = r0, top_radius = r1, height = h, radial_segments = seg, rings = 1})
	return m

# Parts ([material, mesh, where]) merged into one mesh, a surface a material.
static func _bake(parts: Array) -> ArrayMesh:
	var by := {}
	var order: Array = []
	for p: Array in parts:
		if not by.has(p[0]):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			by[p[0]] = st
			order.append(p[0])
		(by[p[0]] as SurfaceTool).append_from(p[1], 0, p[2])
	var am := ArrayMesh.new()
	for i in order.size():
		(by[order[i]] as SurfaceTool).commit(am)
		am.surface_set_material(i, _mat(order[i]))
	return am

static func _at(pos: Vector3, basis := Basis.IDENTITY) -> Transform3D:
	return Transform3D(basis, pos)

# The ammunition can: 0.45 m long, standing level, its lid hinged open along the
# back, ten rounds standing in it.
static func ammo() -> ArrayMesh:
	if _meshes.has("ammo"):
		return _meshes["ammo"]
	var p: Array = []
	var k := 1.5                                   # (built at a can's true size, then this much bigger: it must read across a map)
	var W := 0.30
	var H := 0.19
	var D := 0.16
	p.append(["olive", _box(Vector3(W, H, D)), _at(Vector3.ZERO)])
	for sz: float in [1.0, -1.0]:
		p.append(["olive_dark", _box(Vector3(W * 0.74, H * 0.5, 0.008)), _at(Vector3(0.0, 0.035, sz * (D * 0.5 + 0.002)))])   # the pressed panels
	for sx: float in [1.0, -1.0]:
		p.append(["olive_dark", _box(Vector3(0.008, H * 0.5, D * 0.66)), _at(Vector3(sx * (W * 0.5 + 0.002), 0.035, 0.0))])
	p.append(["band", _box(Vector3(W + 0.008, 0.034, D + 0.008)), _at(Vector3(0.0, -0.045, 0.0))])                         # the band
	p.append(["olive_dark", _box(Vector3(W + 0.012, 0.012, D + 0.012)), _at(Vector3(0.0, H * 0.5 - 0.004, 0.0))])           # the rim the lid shuts on
	p.append(["olive_dark", _box(Vector3(W + 0.012, 0.014, D + 0.012)), _at(Vector3(0.0, -H * 0.5 + 0.007, 0.0))])          # the foot
	# the lid, open on its hinge along the back edge, its handle folded on it
	var hinge := Vector3(0.0, H * 0.5 + 0.004, -D * 0.5)
	var lb := Basis(Vector3.RIGHT, -1.95)
	p.append(["olive", _box(Vector3(W + 0.014, 0.022, D + 0.014)), _at(hinge + lb * Vector3(0.0, 0.011, D * 0.5), lb)])
	p.append(["steel", _box(Vector3(0.11, 0.008, 0.02)), _at(hinge + lb * Vector3(0.0, 0.03, D * 0.5), lb)])
	for sx: float in [1.0, -1.0]:
		p.append(["steel", _box(Vector3(0.012, 0.012, 0.03)), _at(hinge + lb * Vector3(sx * 0.055, 0.025, D * 0.5), lb)])
		p.append(["steel", _cyl(0.008, 0.008, 0.03, 8), _at(hinge + Vector3(sx * 0.09, 0.0, 0.0), Basis(Vector3.FORWARD, PI * 0.5))])   # hinge knuckles
	p.append(["steel", _box(Vector3(0.05, 0.05, 0.01)), _at(Vector3(0.0, 0.05, D * 0.5 + 0.008))])                           # the latch
	p.append(["steel", _box(Vector3(0.03, 0.012, 0.016)), _at(Vector3(0.0, 0.082, D * 0.5 + 0.012))])
	# the rounds, two rows of five, standing proud of the rim
	for row: float in [-0.032, 0.032]:
		for i in 5:
			var at := Vector3(-0.1 + 0.05 * float(i), H * 0.5 - 0.012, row)
			p.append(["brass", _cyl(0.0165, 0.0165, 0.06), _at(at + Vector3(0.0, 0.03, 0.0))])
			p.append(["brass", _cyl(0.0165, 0.012, 0.012), _at(at + Vector3(0.0, 0.066, 0.0))])
			p.append(["copper", _cyl(0.0115, 0.003, 0.03), _at(at + Vector3(0.0, 0.087, 0.0))])
	for e: Array in p:
		e[2] = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), Vector3.ZERO) * (e[2] as Transform3D)
	_meshes["ammo"] = _bake(p)
	return _meshes["ammo"]

# The medic's case: a white hard shell in two halves, stood on its long edge,
# rubber at its corners, two latches and a handle on top, the cross on each face.
static func medkit() -> ArrayMesh:
	if _meshes.has("medkit"):
		return _meshes["medkit"]
	var p: Array = []
	var k := 1.4
	var W := 0.34
	var H := 0.25
	var T := 0.066                                 # one half's depth
	for sz: float in [1.0, -1.0]:
		p.append(["shell", _box(Vector3(W, H, T)), _at(Vector3(0.0, 0.0, sz * (T * 0.5 + 0.003)))])
		p.append(["shell", _box(Vector3(W * 0.8, H * 0.74, 0.01)), _at(Vector3(0.0, 0.0, sz * (T + 0.006)))])               # the face, proud of the shell
		p.append(["cross", _box(Vector3(0.15, 0.048, 0.008)), _at(Vector3(0.0, 0.0, sz * (T + 0.013)))])
		p.append(["cross", _box(Vector3(0.048, 0.15, 0.008)), _at(Vector3(0.0, 0.0, sz * (T + 0.013)))])
		for sx: float in [1.0, -1.0]:
			for sy: float in [1.0, -1.0]:
				p.append(["rubber", _box(Vector3(0.05, 0.05, T + 0.008)), _at(Vector3(sx * (W * 0.5 - 0.02), sy * (H * 0.5 - 0.02), sz * (T * 0.5 + 0.003)))])
	p.append(["rubber", _box(Vector3(W + 0.004, H + 0.004, 0.008)), _at(Vector3.ZERO)])                                      # the seal between the halves
	for sx: float in [1.0, -1.0]:
		p.append(["steel", _box(Vector3(0.044, 0.016, 0.06)), _at(Vector3(sx * 0.1, H * 0.5 + 0.006, 0.0))])                 # latches
		p.append(["rubber", _box(Vector3(0.016, 0.034, 0.02)), _at(Vector3(sx * 0.045, H * 0.5 + 0.02, 0.0))])               # the handle's posts
		p.append(["steel", _cyl(0.007, 0.007, 0.05, 8), _at(Vector3(sx * 0.11, -H * 0.5 - 0.003, 0.0), Basis(Vector3.FORWARD, PI * 0.5))])   # hinges
	p.append(["rubber", _box(Vector3(0.12, 0.016, 0.026)), _at(Vector3(0.0, H * 0.5 + 0.04, 0.0))])                          # the handle
	for e: Array in p:
		e[2] = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), Vector3.ZERO) * (e[2] as Transform3D)
	_meshes["medkit"] = _bake(p)
	return _meshes["medkit"]

# The glint that finds it for you across a map: a soft halo of its colour
# behind it, always turned to the eye (the models are small and dark beside
# the lit cubes they replaced; this is what you see first, the thing itself
# as you come up to it).
static var _halo_tex: GradientTexture2D
static func halo(col: Color, size := 1.9) -> MeshInstance3D:
	if _halo_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
		g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		g.add_point(0.35, Color(1.0, 1.0, 1.0, 0.32))
		_halo_tex = GradientTexture2D.new()
		Build.props(_halo_tex, {gradient = g, width = 64, height = 64, fill = GradientTexture2D.FILL_RADIAL,
			fill_from = Vector2(0.5, 0.5), fill_to = Vector2(1.0, 0.5)})
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	qm.material = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,   # (mixed, not added: added light is nothing on snow)
		albedo_color = Color(col, 0.7), albedo_texture = _halo_tex, no_depth_test = false,
		cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	var mi := MeshInstance3D.new()
	Build.props(mi, {mesh = qm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	return mi

# A charge of C4 (c4.gd, the throw in player.gd): a brick of the stuff in its olive film,
# taped round twice, a detonator strapped on top with its two wires into the
# brick and a stub antenna; the light on it is the charge's own (C4_LED).
const C4_LED := Vector3(0.08, 0.164, -0.03)   # where the detonator's light sits (in the scaled model's space)

static func c4() -> ArrayMesh:
	if _meshes.has("c4"):
		return _meshes["c4"]
	if not _mats.has("c4_brick"):
		_mat("olive")                                 # (fills the table first)
		var canvas := preload("res://scripts/tex.gd").cloth(651)
		_mats["c4_brick"] = Build.mat({albedo_color = Color(0.55,0.52,0.42), roughness = 0.76,
			albedo_texture = canvas["albedo"], normal_enabled = true, normal_texture = canvas["normal"],
			normal_scale = 0.34, uv1_triplanar = true, uv1_scale = Vector3.ONE*5.0})
		_mats["c4_tape"] = Build.mat({albedo_color = Color(0.09, 0.09, 0.09), roughness = 0.6})
		_mats["c4_box"] = Build.mat({albedo_color = Color(0.17, 0.18, 0.18), roughness = 0.45, metallic = 0.4})
		_mats["c4_red"] = Build.mat({albedo_color = Color(0.7, 0.08, 0.06), roughness = 0.5})
	var p: Array = []
	var k := 1.5
	const Shape = preload("res://scripts/view_finish.gd")
	# The same wrapped block is in the hand and in the world. A folded seam
	# runs under the tape. Keep the lamp directly under C4_LED.
	p.append(["c4_brick",Shape.block(Vector3(0.28,0.07,0.18),0.013),_at(Vector3(0,0.035,0))])
	p.append(["c4_brick",Shape.block(Vector3(0.282,0.008,0.182)),_at(Vector3(0,0.044,0))])
	var wrap := Basis(Vector3.UP,PI*0.5)
	for sx: float in [-0.08,0.08]:
		p.append(["c4_tape",Shape.block(Vector3(0.187,0.076,0.031),0.011),_at(Vector3(sx,0.035,0),wrap)])
		p.append(["c4_tape",Shape.block(Vector3(0.032,0.003,0.043)),_at(Vector3(sx,0.073,0.042))])
		for end in [-1,1]:
			p.append(["c4_tape",Shape.block(Vector3(0.019,0.027,0.004)),_at(Vector3(sx,0.047,end*0.094))])
	p.append(["c4_box",Shape.block(Vector3(0.1,0.034,0.07),0.006),_at(Vector3(0.03,0.088,-0.02))])
	p.append(["rubber",Shape.block(Vector3(0.102,0.005,0.072)),_at(Vector3(0.03,0.095,-0.02))])
	p.append(["rubber",_cyl(0.011,0.009,0.004),_at(Vector3(0.053,0.105,-0.02))])
	for sx in [-0.009,0.069]:
		for sz in [-0.046,0.006]:
			p.append(["steel",_cyl(0.0038,0.0035,0.002),_at(Vector3(sx,0.105,sz))])
	p.append(["steel",_cyl(0.008,0.006,0.012),_at(Vector3(-0.008,0.11,-0.03))])
	p.append(["c4_tape",_cyl(0.005,0.003,0.06),_at(Vector3(-0.008,0.145,-0.03))])
	for sx in [0.0,0.03]:
		var lead := "c4_red" if sx==0.0 else "c4_tape"
		p.append([lead,_cyl(0.004,0.004,0.041),_at(Vector3(sx,0.09,0.031),Basis(Vector3.RIGHT,1.61))])
		p.append([lead,_cyl(0.004,0.004,0.034),_at(Vector3(sx,0.08,0.061),Basis(Vector3.RIGHT,-0.86))])
	for e: Array in p:
		e[2] = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), Vector3.ZERO) * (e[2] as Transform3D)
	_meshes["c4"] = _bake(p)
	return _meshes["c4"]
