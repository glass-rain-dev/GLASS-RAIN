extends RefCounted
# Decorative masonry for the Cathedral. Work in metres, with local +Z facing
# the congregation. All the solid architecture still belongs to main.gd.
const Glass := preload("res://scripts/cathedral_glass.gd")
const Kit := preload("res://scripts/fortkit.gd")
const SIGNS := [-1.0, 1.0]
var kit: Kit
var ashlar: Material
var marble: Material
var slate: Material
var brass: Material
var red: Material
var dark: Material
var _strips := {}

func _init(batch: Kit, mats: Dictionary) -> void:
	kit = batch
	ashlar = mats.stone
	marble = mats.marble
	slate = mats.stone2
	brass = mats.gold
	red = mats.porphyry
	dark = mats.shadow

func _block(t: Transform3D, p: Vector3, size: Vector3, mat: Material) -> void:
	kit.box(size, t.translated_local(p), mat, false, minf(size[size.min_axis_index()] * 0.23, 0.045), false)

func _turn(t: Transform3D, p: Vector3, lo: float, hi: float, h: float, mat: Material, sides := 12) -> void:
	kit.cyl(lo, hi, h, t.translated_local(p), mat, false, sides, false)

# Join successive sections of a moulding (or folds of a robe). The kit
# handles the world-space texture mapping, batching and culling cells.
func _join(t: Transform3D, verts: PackedVector3Array, normals: PackedVector3Array, sides: int, mat: Material) -> void:
	# Ribs with the same section and length in steps share their topology.
	var key := Vector2i(verts.size(), sides)
	if not _strips.has(key):
		var indices := PackedInt32Array()
		for i in verts.size() - sides:
			var j := i + 1 if (i + 1) % sides else i + 1 - sides
			indices.append_array(PackedInt32Array([i, i + sides, j, j, i + sides, j + sides]))
		_strips[key] = indices
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = _strips[key]
	kit.arrays(arrays, t, mat, false)

# A continuous roll on a plane curve. Each section faces along the
# tangent, so there are no gaps or cylinder caps at the bends.
func _roll(t: Transform3D, path: PackedVector3Array, r: float, mat: Material, sides := 7, depth := 1.0) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var closed := path[0].is_equal_approx(path[-1])
	for i in path.size():
		var a := path[i - 1] if i > 0 else (path[-2] if closed else path[0])
		var b := path[i + 1] if i + 1 < path.size() else (path[1] if closed else path[-1])
		var along := (b - a).normalized().cross(Vector3.BACK)
		for k in sides:
			var angle := TAU * k / sides
			var across := along * sin(angle)
			var out := Vector3.BACK * cos(angle)
			v.append(path[i] + r * (across + out * depth))
			n.append((across + out / depth).normalized())
	_join(t, v, n, sides, mat)

func _ring(t: Transform3D, p: Vector3, radius: float, r: float, mat: Material, steps := 32) -> void:
	var path := PackedVector3Array()
	for i in steps + 1:
		var a := TAU * i / steps
		path.append(p + radius * Vector3(cos(a), sin(a), 0))
	_roll(t, path, r, mat)

func _arch(t: Transform3D, tip: Vector3, half: float, rise: float, radius: float, mat: Material, steps := 12, depth := 1.0) -> void:
	for sign_x: float in SIGNS:
		var path := PackedVector3Array()
		var x := half * sign_x
		for i in steps + 1:
			var u := float(i) / steps
			path.append(tip + Vector3(x * (1.0 - u * u), -rise * (1.0 - u) * (1.0 - 0.24 * u), 0))
		_roll(t, path, radius, mat, 8, depth)

func _hood(t: Transform3D, tip: Vector3, half: float, rise: float, height: float, r: float, mat: Material) -> void:
	_arch(t, tip, half, rise, r, mat)
	for s: float in SIGNS:
		_turn(t, tip + Vector3(s * half, -(height + rise) * 0.5, 0), r, r, height - rise, mat, 8)

func frame(t: Transform3D, size: Vector2, count: int) -> void:
	var unit := size.x / 1000.0
	var radius := size.x * 0.5
	if count == 0:
		for band: Array in [[1.023, 0.06, slate], [1.10, 0.07, marble], [1.18, 0.028, brass], [1.24, 0.055, ashlar], [0.854, 0.018, slate], [0.176, 0.02, brass]]:
			_ring(t, Vector3.BACK * 0.15, radius * band[0], radius * band[1], band[2], 64)
		for k in 16:
			var a := (k + 0.5) * TAU / 16.0
			var dir := Vector3(cos(a), sin(a), 0)
			_roll(t, [dir * radius * 0.178 + Vector3.BACK * 0.08, dir * radius * 0.855 + Vector3.BACK * 0.08], radius * 0.011, slate)
		return
	var plan := Glass.layout(count, size.y / unit)
	var top := Vector3.UP * size.y * 0.5
	var rise: float = plan.rise * unit
	var bead := clampf(size.x * 0.022, 0.17, 0.5)
	for band: Array in [[0.45, 0.44, 0.94, slate], [1.9, 0.37, 0.72, marble], [2.71, 0.6, 0.21, brass], [3.24, 0, 0.53, ashlar]]:
		var extra: float = band[0] * bead
		_hood(t, top + Vector3(0, extra, band[1] * bead), radius + extra, rise + extra, size.y + extra, bead * band[2], band[3])
	_block(t, -top + Vector3(0, -bead * 0.68, bead * 0.32), Vector3(size.x + 8.6 * bead, bead * 1.45, bead * 3.6), marble)
	_block(t, -top + Vector3(0, -bead * 1.67, bead * 0.22), Vector3(size.x + 7.4 * bead, bead * 0.6, bead * 2.9), slate)
	for s: float in SIGNS:
		var p := Vector3(s * (radius + bead * 1.48), top.y - rise, bead * 0.3)
		_block(t, p, Vector3(4, 0.65, 3) * bead, marble)
		_block(t, p - Vector3.UP * bead * 0.52, Vector3(3.7, 0.4, 2.8) * bead, brass)
	for l: Array in plan.lights:
		var tip := top + Vector3(l[0], -l[1], 4) * unit
		_hood(t, tip, unit * l[2] * 0.5, unit * l[3] * (133.0 / 680.0), unit * (l[3] + 18), unit * 7.8, slate)
	for w: Array in plan.wheels:
		var p := top + Vector3(w[0], -w[1], 4) * unit
		_ring(t, p, (w[2] + 5) * unit, unit * 8, marble)
		_ring(t, p, (w[2] + 17) * unit, unit * 4.8, slate)
	# Stone cusps in the spandrels.
	for s: float in SIGNS:
		var x := 260.0 if count == 2 else 216.0
		var y := 542.0 if count == 2 else 269.0
		var p := top + Vector3(x * s, -y, 4) * unit
		var scale := 1.6 if count == 2 else 0.88
		for k in 3:
			var a := k * TAU / 3.0
			_ring(t, p + Vector3(sin(a), cos(a), 0) * unit * 26 * scale, unit * 23 * scale, unit * 5.4, slate, 12)

# Compound piers. The narrow shafts continue through the gallery level,
# with a bell of carved stone under each springing.
func pier(base: Vector3, r: float, massive: bool) -> void:
	var t := Transform3D(Basis.IDENTITY, base)
	var flutes := 16 if massive else 10
	var foot := 1.24 if massive else 1.5
	var neck := 35.7
	var outer := r + 0.28
	for band: Array in [[foot + 0.12, outer + 0.28, outer + 0.2, 0.26, slate],
			[foot + 0.34, outer + 0.21, outer, 0.2, marble],
			[foot + 0.47, outer + 0.08, outer + 0.08, 0.1, brass],
			[foot + 0.65, outer + 0.08, outer - 0.04, 0.27, marble],
			[19.6, outer, outer + 0.2, 0.6, marble], [20.0, outer + 0.21, outer + 0.21, 0.2, brass],
			[20.36, outer + 0.24, outer, 0.52, slate],
			[35.0, outer, outer, 0.24, brass], [35.63, outer, outer + 0.52, 1.0, marble],
			[36.25, outer + 0.52, outer + 0.52, 0.24, slate], [36.45, outer + 0.5, outer + 0.5, 0.16, brass],
			[36.94, outer + 0.52, outer + 0.66, 0.84, ashlar]]:
		_turn(t, Vector3.UP * band[0], band[1], band[2], band[3], band[4], 24)
	for k in flutes:
		var a := TAU * k / flutes
		var u := Vector3(sin(a), 0, cos(a))
		var p := u * (r - 0.04)
		var width := 0.325 if k % 2 == 0 else 0.21
		_turn(t, p + Vector3.UP * (neck + foot) * 0.5, width, width, neck - foot, marble if k % 2 == 0 else slate, 9)
		for y: float in [19.0, 34.62]:
			_turn(t, p + Vector3.UP * y, width, width * 1.63, 0.69, ashlar, 8)
			_turn(t, p + Vector3.UP * (y - 0.38), width * 1.12, width * 1.12, 0.11, brass, 8)
		_turn(t, p + Vector3.UP * (foot + 0.85), width * 1.38, width, 0.55, ashlar, 8)

# A sloping rib between the spring and a boss. Quadratic with a vertical
# tangent at the spring, slightly flattened at the crown.
func _rib(start: Vector3, end: Vector3, r: float, mat: Material) -> void:
	var dx := Vector3(end.x - start.x, 0, end.z - start.z)
	var axis := dx.normalized()
	var t := Transform3D(Basis(axis, Vector3.UP, axis.cross(Vector3.UP)), start)
	var path := PackedVector3Array()
	for i in 13:
		var u := i / 12.0
		path.append(Vector3(dx.length() * u * u, (end.y - start.y) * u * (1.61 - 0.61 * u), 0))
	_roll(t, path, r, mat, 7, 0.78)

func _boss(p: Vector3, r: float) -> void:
	var t := Transform3D(Basis.IDENTITY, p)
	_turn(t, Vector3.ZERO, r, r * 0.8, r * 0.72, slate, 8)
	_turn(t, Vector3.DOWN * r * 0.4, r * 0.92, r, r * 0.14, brass, 8)
	_turn(t, Vector3.DOWN * r * 0.68, r * 0.25, r * 0.71, r * 0.43, marble, 8)
	_turn(t, Vector3.DOWN * r, 0.03, r * 0.31, r * 0.42, brass, 8)

func nave(stops: Array, scale: float, breach: Rect2) -> void:
	for i in range(1, stops.size()):
		var z0: float = stops[i - 1] * scale
		var z1: float = stops[i] * scale
		var centre := (z1 + z0) * 0.5
		var wide := z1 - z0 > 20.0
		var half := (z1 - z0) * 0.5
		var rise := 14.5 if wide else 9.3
		for s: float in SIGNS:
			var arch := Transform3D(Basis(Vector3.UP, -s * PI * 0.5), Vector3(s * 13, 20.2 + rise, centre))
			_arch(arch, Vector3.ZERO, half - 0.6, rise, 0.96, ashlar, 14, 1.22)
			for side: float in SIGNS:
				_arch(arch, Vector3(0, -0.42, side * 0.82), half - 1.15, rise - 0.42, 0.31, marble)
				_arch(arch, Vector3(0, 0.12, side * 1.12), half - 0.57, rise + 0.12, 0.11, brass)
			_arch(arch, Vector3.UP, half + 0.36, rise + 1.0, 0.26, slate)
			if not wide:
				_ring(arch, Vector3.UP * 3.98, 2.14, 0.28, marble, 24)
				_turn(arch, Vector3.UP * 1.44, 0.36, 0.23, 0.98, marble)
				for k in 4:
					var angle := TAU * k / 4
					_ring(arch, Vector3(sin(angle), cos(angle) + 3.98, 0), 0.90, 0.135, ashlar, 16)
				for side: float in SIGNS:
					var x := side * 3.44
					_arch(arch, Vector3(x, 5.3, 0), 1.25, 1.62, 0.28, marble)
					_turn(arch, Vector3(side * 2.19, 1.61, 0), 0.28, 0.28, 4.25, marble)
					_turn(arch, Vector3(side * 4.69, 0.74, 0), 0.28, 0.28, 6.02, marble)
					_spire(arch, Vector3(x, 5.26, 0), 1.79, 0.27)
		# Leave the central opening and the broken bay clear.
		if breach.intersects(Rect2(-13, z0, 26, z1 - z0)):
			continue
		var centre_top := Vector3(0, 51.8, centre)
		if wide:
			var crown := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), centre_top)
			_ring(crown, Vector3.ZERO, 9.4, 0.66, marble, 48)
			_ring(crown, Vector3.BACK * 0.54, 9.4, 0.22, brass, 48)
		else:
			_boss(centre_top, 1.15)
			_block(Transform3D(Basis.IDENTITY, centre_top), Vector3.ZERO, Vector3(0.45, 0.58, half * 2), marble)
		for s: float in SIGNS:
			for side: float in SIGNS:
				var start := Vector3(s * 12.1, 38.05, centre + side * (half - 0.46))
				var end := centre_top + (Vector3(s, 0, side) * 6.65 if wide else Vector3.ZERO)
				_rib(start, end, 0.49, marble)
				_rib(start + Vector3.LEFT * s * 0.5, end + Vector3.DOWN * 0.41, 0.145, brass)
				if not wide:
					_rib(start, centre_top + Vector3(0, -0.15, side * half), 0.29, ashlar)
					_rib(start, centre_top + Vector3(6.0 * s, -1.62, 0), 0.275, marble)
					_roll(Transform3D(Basis.IDENTITY, centre_top), [Vector3(0, -0.15, side * half), Vector3(6.0 * s, -1.62, 0)], 0.19, ashlar)
				else:
					_boss(end, 0.93)

# Smaller diagonal vaults in the aisles, carried by the existing arcade.
func aisle(s: float, x: float, z0: float, z1: float, spring: float, rise: float) -> void:
	var z := (z1 + z0) * 0.5
	var t := Transform3D(Basis(Vector3.UP, -s * PI * 0.5), Vector3(x, spring + rise, z))
	var half := (z1 - z0) * 0.5
	_arch(t, Vector3(0, -0.05, 0.49), half, rise, 0.14, ashlar, 8)
	_arch(t, Vector3(0, 0.25, 0.55), half + 0.3, rise + 0.25, 0.068, brass, 8)
	_block(t, Vector3(0, 0.12, 0.53), Vector3(0.36, 0.62, 0.28), marble)
	_turn(t, Vector3(half + 0.4, -rise - 0.66, 0), 0.50, 0.75, 0.57, ashlar, 8)
	_turn(t, Vector3(half + 0.4, -rise - 1.0, 0), 0.58, 0.58, 0.12, brass, 8)
	if z1 > -7.8 and z0 < 23.4:
		return
	var top := Vector3((x + 26 * s) * 0.5, spring + rise, z)
	for side: float in SIGNS:
		for dx: float in [x + 0.23 * s, 25.7 * s]:
			_rib(Vector3(dx, spring - 0.04, z + side * half), top, 0.18, marble)
	_boss(top, 0.51)
	# Spring from a wall bracket above the door and the three statue niches.
	_turn(t, Vector3(half + 0.4, -rise - 0.32, -9.27), 0.24, 0.73, 0.72, marble)
	_turn(t, Vector3(half + 0.4, -rise - 0.04, -9.27), 0.75, 0.75, 0.13, slate)

# A single strip of velvet with a scalloped hem and vertical folds. These
# use real UVs, unlike the world-mapped stone in the kit.
func vestments(parent: Node3D, cloth: StandardMaterial3D, width: float, length: float, centre: Vector3) -> void:
	var mat := cloth.duplicate() as StandardMaterial3D
	mat.albedo_texture = Glass.damask()
	mat.albedo_color = Color.WHITE
	mat.uv1_triplanar = false
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(1, roundf(length / width), 1)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.normal_scale = 0.36
	var runner := QuadMesh.new()
	runner.size = Vector2(width, length)
	runner.material = mat
	_hang(parent, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), centre), runner)
	var silk := mat.duplicate() as StandardMaterial3D
	silk.uv1_scale = Vector3(1, 2, 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(silk)
	for i in 25:
		var u := i / 24.0
		for j in 9:
			var v := j / 8.0
			var hem := (1.0 - absf(2.0 * u - 1.0)) * 1.2 * pow(v, 5.0)
			var z := (0.04 + 0.18 * v) * sin(8.0 * PI * u + v) + 0.06 * sin(14.0 * PI * u)
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3((u - 0.5) * 2.85, -8.6 * v - hem, z))
			if i and j:
				var k := i * 9 + j
				for idx: int in [k - 10, k - 1, k, k - 10, k, k - 9]:
					st.add_index(idx)
	st.generate_normals()
	var pennant := st.commit()
	for s: float in SIGNS:
		for z: float in [-39.0, -7.8, 23.4, 39.0]:
			var x := 9.19 if absf(z) < 25.0 else 10.52
			var t := Transform3D(Basis(Vector3.UP, -s * 0.38), Vector3(s * x, 19.8, z - 1.3))
			_hang(parent, t, pennant)
			var rod := t.rotated_local(Vector3.BACK, PI * 0.5)
			_turn(rod, Vector3.ZERO, 0.092, 0.092, 3.9, brass)
			for side: float in SIGNS:
				_turn(rod, Vector3.UP * side * 1.89, 0.155, 0.155, 0.2, brass)
				_turn(t, Vector3(1.4 * side, -8.7, 0), 0.09, 0.04, 0.42, brass)
			_turn(t, Vector3(0, -9.94, -0.05), 0.14, 0.065, 0.58, brass)

func _hang(parent: Node3D, t: Transform3D, mesh: Mesh) -> void:
	var fabric := MeshInstance3D.new()
	fabric.mesh = mesh
	fabric.transform = t
	fabric.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fabric)

func pew(t: Transform3D, wood: Material) -> void:
	for s: float in SIGNS:
		var x := 3.0 * s
		_turn(t, Vector3(x, 1.35, -0.3), 0.112, 0.085, 0.22, wood, 8)
		_turn(t, Vector3(x, 1.45, -0.3), 0.092, 0.092, 0.048, brass, 8)
		_turn(t, Vector3(x, 1.55, -0.3), 0.108, 0.012, 0.16, wood, 8)
		_block(t, Vector3(x, 1.214, 0.095), Vector3(0.19, 0.088, 0.89), wood)
	_block(t, Vector3(0, 1.06, -0.43), Vector3(6, 0.034, 0.026), brass)
	_block(t, Vector3(0, 0.23, -0.43), Vector3(6, 0.085, 0.058), wood)
	for k in 8:
		var p := Vector3(k * 0.73 - 2.555, 0.97, -0.435)
		_hood(t, p, 0.314, 0.32, 0.72, 0.04, wood)
		_ring(t, p + Vector3.DOWN * 0.314, 0.108, 0.018, brass, 10)

# Sculpture. A pleated mantle narrows above the belt, turns over the
# shoulders and closes behind the hood. Ring rows are height, width,
# depth, forward offset and amplitude of the folds.
var _orb := SphereMesh.new()

func _round(t: Transform3D, centre: Vector3, radii: Vector3, mat: Material) -> void:
	_orb.radial_segments = 10
	_orb.rings = 5
	kit.arrays(_orb.get_mesh_arrays(), t.translated_local(centre).scaled_local(2.0 * radii), mat, false)

func saint(t: Transform3D, variant: int) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var rows := [[0.07, 0.41, 0.275, 0.0, 0.069], [0.18, 0.39, 0.26, 0.0, 0.065],
		[0.66, 0.31, 0.235, 0.0, 0.038], [1.11, 0.243, 0.185, 0.01, 0.02],
		[1.4, 0.34, 0.232, 0.0, 0.029], [1.54, 0.325, 0.204, 0.0, 0.015],
		[1.65, 0.201, 0.173, 0.02, 0.008], [1.85, 0.194, 0.191, 0.04, 0.0],
		[1.99, 0.13, 0.133, 0.06, 0.0], [2.035, 0.001, 0.001, 0.05, 0.0]]
	for row: Array in rows:
		var y: float = row[0]
		for k in 24:
			var a := k * TAU / 24.0
			var wave := 8 * a + y * 2 + variant
			var fold: float = cos(wave) * row[4]
			v.append(Vector3(sin(a) * (row[1] + fold), y, cos(a) * (row[2] + fold) + row[3]))
			var angle: float = a + sin(wave) * row[4] * 12
			n.append(Vector3(sin(angle), 0.6 if y > 1.5 else 0.12, cos(angle)).normalized())
	_join(t, v, n, 24, marble)
	_block(t, Vector3.ZERO, Vector3(0.95, 0.18, 0.68), ashlar)
	_ring(t, Vector3(0, 1.86, 0.0), 0.305, 0.04, brass, 20)
	var face := t.translated_local(Vector3(0, 1.787, 0.191)).rotated_local(Vector3.UP, (variant - 1) * 0.33)
	_round(face, Vector3.ZERO, Vector3(0.15, 0.193, 0.103), slate)
	_round(face, Vector3(0, -0.005, 0.040), Vector3(0.117, 0.155, 0.105), ashlar)
	_round(face, Vector3(0, -0.026, 0.143), Vector3(0.021, 0.045, 0.02), ashlar)
	for s: float in SIGNS:
		_round(t, Vector3(s * 0.31, 1.31, 0.044), Vector3(0.12, 0.25, 0.165), marble)
		var sleeve := t.translated_local(Vector3(s * 0.21, 1.244, 0.216)).rotated_local(Vector3.BACK, s * 1.01)
		_turn(sleeve, Vector3.ZERO, 0.154, 0.092, 0.38, marble)
		_turn(sleeve, Vector3.UP * 0.18, 0.095, 0.09, 0.041, brass)
		_round(t, Vector3(s * 0.046, 1.393, 0.247), Vector3(0.042, 0.133, 0.073), ashlar)
		_roll(t, [Vector3(s * 0.163, 1.57, 0.186), Vector3(s * 0.202, 1.10, 0.16),
			Vector3(s * 0.135, 0.7, 0.21), Vector3(s * 0.246, 0.136, 0.228)], 0.021, brass)

func _spire(t: Transform3D, foot: Vector3, h: float, r: float) -> void:
	_turn(t, foot + Vector3.UP * h * 0.25, r, r * 0.84, h * 0.5, marble, 8)
	_turn(t, foot + Vector3.UP * h * 0.49, r * 1.21, r * 1.21, h * 0.06, brass, 8)
	_turn(t, foot + Vector3.UP * h * 0.75, r, 0.015, h * 0.48, ashlar, 8)
	_round(t, foot + Vector3.UP * h, Vector3(0.31, 0.61, 0.31) * r, brass)

func niche(t: Transform3D, variant: int) -> void:
	saint(t, variant)
	_arch(t, Vector3(0, 2.91, 0.02), 0.86, 0.86, 0.119, marble)
	_arch(t, Vector3(0, 2.75, 0.073), 0.75, 0.78, 0.042, brass)
	for s: float in SIGNS:
		_turn(t, Vector3(s * 0.86, 1.96, 0.03), 0.101, 0.175, 0.27, brass, 8)
		_turn(t, Vector3(s * 0.86, 1.0, 0.03), 0.106, 0.098, 2.0, marble, 8)
	_ring(t, Vector3(0, 2.41, 0.04), 0.139, 0.027, brass, 12)

func sanctuary(t: Transform3D) -> void:
	# The canopy climbs above the five niches to the sill. Stepped wings
	# with blind arches tie its feet to the two outer shafts of the window.
	for i in 5:
		var x := (i - 2.0) * 2.35
		var y := 6.6 - absf(i - 2.0) * 0.58
		_arch(t, Vector3(x, y, 0.3), 1.145, y - 4.45, 0.13, marble)
		_arch(t, Vector3(x, y - 0.22, 0.29), 1.005, y - 4.69, 0.05, brass)
		_ring(t, Vector3(x, 4.99, 0.26), 0.32, 0.075, brass, 16)
		_spire(t, Vector3(x, y, 0.3), 0.98, 0.117)
	for i in 6:
		_spire(t, Vector3((i - 2.5) * 2.35, 4.22, 0.14), 2.54, 0.225)
	for s: float in SIGNS:
		_block(t, Vector3(s * 10.52, 0.87, -0.38), Vector3(8.0, 1.74, 0.84), slate)
		_block(t, Vector3(s * 10.52, 1.72, -0.28), Vector3(8.1, 0.21, 1.01), marble)
		for i in 3:
			var x := s * (8.0 + 2.41 * i)
			_hood(t, Vector3(x, 6.57, -0.02), 1.21, 2.27, 4.81, 0.16, ashlar)
			_hood(t, Vector3(x, 6.31, 0.03), 1.013, 2.05, 4.54, 0.073, marble)
			_ring(t, Vector3(x, 4.39, 0.03), 0.646, 0.089, brass, 20)
			_block(t, Vector3(x, 3.12, -0.31), Vector3(1.82, 2.65, 0.4), red)
		for x: float in [6.61, 14.37]:
			_turn(t, Vector3(x * s, 3.16, 0.0), 0.44, 0.35, 6.32, marble)
			_spire(t, Vector3(x * s, 6.0, 0), 2.35, 0.51)

func chapel(t: Transform3D) -> void:
	# Local origin at the wall, the positive Z axis faces the nave.
	for s: float in SIGNS:
		for x: float in [9.99, 13.52]:
			_turn(t, Vector3(x * s, 17, 0), 0.94, 0.71, 34, marble)
			for y: float in [1.4, 10.0, 31.0]:
				_turn(t, Vector3(x * s, y, 0), 1.01, 1.24, 0.68, slate)
				_turn(t, Vector3(x * s, y + 0.39, 0), 1.21, 1.21, 0.16, brass)
		_arch(t, Vector3(11.75 * s, 37, 0.0), 1.78, 3.12, 0.39, marble)
	for x in range(-2, 3):
		var p := Vector3(x * 3.4, 0, 0.09)
		_hood(t, p + Vector3.UP * 10.92, 1.69, 2.89, 10.86, 0.24, marble)
		_hood(t, p + Vector3.UP * 10.42, 1.43, 2.54, 10.31, 0.10, brass)
		_block(t, p + Vector3(0, 4.49, 0), Vector3(2.48, 6.97, 0.25), red)
		_block(t, p + Vector3(0, 4.49, 0.16), Vector3(1.95, 6.57, 0.12), slate)
		_ring(t, p + Vector3(0, 8.14, 0.21), 0.95, 0.142, marble, 20)
		_spire(t, p + Vector3(0, 3.82, 0.28), 2.94, 0.46)
		_turn(t, p + Vector3(0, 2.11, 0.28), 0.51, 0.51, 3.5, marble)
	# The small mensa on its original step.
	_block(t, Vector3(0, 2.73, 3.9), Vector3(2.68, 0.22, 3.92), marble)
	_block(t, Vector3(0, 2.51, 3.9), Vector3(2.33, 0.20, 3.75), brass)
	_block(t, Vector3(0, 1.56, 5.72), Vector3(2.04, 1.55, 0.17), red)
	_ring(t, Vector3(0, 1.56, 5.87), 0.57, 0.053, brass, 20)
	_block(t, Vector3(0, 4.34, 3.18), Vector3(0.18, 3.04, 0.18), brass)
	_block(t, Vector3(0, 4.94, 3.18), Vector3(1.47, 0.18, 0.18), brass)
	_ring(t, Vector3(0, 4.94, 3.18), 0.57, 0.052, brass, 20)
	# The doorway to the records room ends at x=40.3. Keep the third
	# pilaster and its plinth on the far side of the doorway.
	var bays := [0.25, 9.2, 17.85, 30.85]
	for bay in bays.size():
		var z: float = bays[bay]
		for s: float in SIGNS:
			_turn(t, Vector3(s * 15.48, 13.2, z), 0.67, 0.67, 26.4, ashlar, 8)
			_turn(t, Vector3(s * 15.48, 26.0, z), 0.7, 1.16, 1.15, marble, 8)
			_turn(t, Vector3(s * 15.48, 0.53, z), 0.94, 0.81, 1.06, slate, 8)
			_turn(t, Vector3(s * 15.48, 1.14, z), 0.77, 0.77, 0.16, brass, 8)
			if bay + 1 < bays.size():
				var span: float = (bays[bay + 1] - z) * 0.5
				var wall := t.translated_local(Vector3(s * 15.35, 20.6, z + span)).rotated_local(Vector3.UP, -s * PI * 0.5)
				_arch(wall, Vector3.ZERO, span, 7.25, 0.37, marble)
				_arch(wall, Vector3.DOWN * 11.16, span, 3.6, 0.26, ashlar)
				_ring(wall, Vector3.UP * 2.79, 1.68, 0.24, marble)
				_ring(wall, Vector3.UP * 2.79, 1.28, 0.12, brass)
				for k in 4:
					var a := TAU * k / 4.0
					_ring(wall, Vector3(sin(a) * 0.63, 2.79 + cos(a) * 0.63, 0), 0.56, 0.092, marble, 14)
		_arch(t, Vector3(0, 43.6, z), 15.29, 17.6, 0.65, ashlar)
		_arch(t, Vector3(0, 42.74, z), 14.68, 16.8, 0.29, marble)
		_boss(t * Vector3(0, 42.81, z), 1.05)

func chest(t: Transform3D) -> void:
	_block(t, Vector3(0, 1.52, 0), Vector3(2.62, 0.19, 5.22), marble)
	_block(t, Vector3(0, 1.36, 0), Vector3(2.47, 0.13, 5.07), brass)
	_block(t, Vector3(0, 0.16, 0), Vector3(2.54, 0.32, 5.15), ashlar)
	for s: float in SIGNS:
		var front := t.rotated_local(Vector3.UP, s * PI * 0.5)
		for i in 5:
			_hood(front, Vector3(i * 0.96 - 1.92, 1.23, 1.21), 0.46, 0.44, 0.87, 0.056, marble)
		_ring(t, Vector3(0, 0.81, s * 2.514), 0.39, 0.062, brass, 20)
	_block(t, Vector3(0, 1.62, 0), Vector3(0.16, 0.075, 3.64), slate)
	_block(t, Vector3(0, 1.62, 0.87), Vector3(1.58, 0.078, 0.16), slate)

# A closed west portal under the loft and a shallow organ case fitted
# between the existing corbels above. Nothing projects onto the stairs.
func west(t: Transform3D, wood: Material) -> void:
	var pewter := StandardMaterial3D.new()
	pewter.albedo_color = Color("b6b0a3")
	pewter.metallic = 0.55
	pewter.roughness = 0.28
	_block(t, Vector3(0, 14.55, 0.23), Vector3(0.41, 7.7, 0.25), wood)
	_block(t, Vector3(0, 14.55, 0.38), Vector3(0.11, 7.7, 0.1), brass)
	_hood(t, Vector3(0, 8.99, 0), 3.69, 3.9, 9, 0.46, slate)
	_hood(t, Vector3(0, 8.38, 0.2), 3.25, 3.29, 8.38, 0.22, marble)
	_hood(t, Vector3(0, 8.03, 0.15), 3.04, 2.94, 8.03, 0.099, brass)
	# Following the same arch curve as the stone, cut each plank to fit.
	for i in 24:
		var x := (i - 11.5) * 0.25
		var u := sqrt(1.0 - absf(x) / 3.0)
		var h := 8.05 - 2.94 * (1.0 - u) * (1.0 - 0.24 * u)
		_block(t, Vector3(x, h * 0.5, 0), Vector3(0.244, h, 0.27), wood)
	for s: float in SIGNS:
		for y: float in [0.6, 3.51, 4.96]:
			_block(t, Vector3(1.68 * s, y, 0.16), Vector3(2.62, 0.14, 0.081), dark)
			for k in 6:
				_round(t, Vector3(s * (0.53 + k * 0.45), y, 0.21), Vector3.ONE * 0.044, brass)
		_round(t, Vector3(0.41 * s, 2.22, 0.19), Vector3.ONE * 0.12, brass)
		_ring(t, Vector3(0.41 * s, 2.02, 0.25), 0.191, 0.039, brass, 16)
		# The outer and central towers have long pipes, the fields
		# between them shorter ones. Vary the mouths independently.
		for bay in 4:
			var x := (1.5 + 2.66 * bay) * s
			var h: float = [7.66, 5.95, 6.47, 8.07][bay]
			_block(t, Vector3(x, 10.7 + h * 0.5, 0.02), Vector3(2.66, h, 0.4), wood)
			_block(t, Vector3(x, 11.85, 0.28), Vector3(2.71, 0.21, 0.72), brass)
			_block(t, Vector3(x, 10.7 + h, 0.28), Vector3(2.75, 0.21, 0.67), wood)
			for i in 7:
				var pipe := x + (i - 3.0) * 0.328
				var foot := 12.1 + 0.084 * absf(i - 3)
				var size := 10.54 + h - foot - 0.32 * absf(i - 3)
				var pos := Vector3(pipe, foot, 0.44 - 0.069 * absf(i - 3))
				_turn(t, pos + Vector3.UP * size * 0.5, 0.154, 0.154, size, pewter)
				_turn(t, pos + Vector3.UP * (size - 0.034), 0.16, 0.16, 0.102, brass)
				_turn(t, pos + Vector3.DOWN * 0.21, 0.032, 0.154, 0.46, brass)
				_block(t, pos + Vector3(0, 0.12, 0.139), Vector3(0.17, 0.124, 0.036), dark)
			_block(t, Vector3(x + s * 1.23, 10.7 + h * 0.5, 0.34), Vector3(0.18, h, 0.25), wood)
			_spire(t, Vector3(x, 10.7 + h, 0.31), 1.04, 0.195)

func screen(t: Transform3D) -> void:
	_block(t, Vector3(0, 4.08, 0), Vector3(7.26, 0.22, 0.83), ashlar)
	_block(t, Vector3(0, 0.37, 0), Vector3(7.17, 0.74, 0.78), slate)
	for s: float in SIGNS:
		var f := t.rotated_local(Vector3.UP, PI if s < 0 else 0.0)
		for i in 4:
			var x := (i - 1.5) * 1.67
			_block(f, Vector3(x, 1.88, 0.303), Vector3(1.32, 2.16, 0.045), slate)
			_hood(f, Vector3(x, 3.91, 0.32), 0.824, 1.09, 3.25, 0.092, ashlar)
			_ring(f, Vector3(x, 2.98, 0.357), 0.415, 0.052, brass, 16)
