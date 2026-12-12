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

func frame(t: Transform3D, size: Vector2, count: int, broken := false) -> void:
	var unit := size.x / 1000.0
	var radius := size.x * 0.5
	if count == 0:
		for band: Array in [[1.023, 0.06, slate], [1.10, 0.07, marble], [1.18, 0.028, brass], [1.24, 0.055, ashlar], [0.854, 0.018, slate], [0.176, 0.02, brass]]:
			if broken and band[0] < 1.0:
				continue
			_ring(t, Vector3.BACK * 0.15, radius * band[0], radius * band[1], band[2], 64)
		if broken:
			return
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

# Storm damage uses the intact opening's coordinates. Cut real holes in
# the textured mesh so the surviving pieces still line up with the leading.
func _glass_vertex(st: SurfaceTool, p: Vector2, size: Vector2) -> void:
	st.set_uv(Vector2(0.5 + p.x / size.x, 0.5 - p.y / size.y))
	st.add_vertex(Vector3(p.x, p.y, 0))

func _pane_strip(st: SurfaceTool, rim: PackedVector2Array, cut: PackedVector2Array, size: Vector2) -> void:
	for i in rim.size() - 1:
		for p: Vector2 in [rim[i], cut[i], rim[i + 1], rim[i + 1], cut[i], cut[i + 1]]:
			_glass_vertex(st, p, size)

# Stone spandrels and the inside of the opening behind the glass. The
# structural walls are cut square, so the reveal also has to fill the corners.
func _reveal(t: Transform3D, inner: PackedVector2Array, outer: PackedVector2Array, depth: float) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in inner.size() - 1:
		var a := Vector3(inner[i].x, inner[i].y, -0.16)
		var b := Vector3(inner[i + 1].x, inner[i + 1].y, -0.16)
		var c := Vector3(outer[i].x, outer[i].y, -0.16)
		var d := Vector3(outer[i + 1].x, outer[i + 1].y, -0.16)
		var back := Vector3.FORWARD * depth
		var side := Vector3.BACK.cross(b - a).normalized()
		for p: Vector3 in [a, b, c, c, b, d]:
			v.append(p)
			n.append(Vector3.BACK)
		for p: Vector3 in [a, a + back, b, b, a + back, b + back]:
			v.append(p)
			n.append(side)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array()
	kit.arrays(arrays, t, ashlar, false)

func _broken_rose(t: Transform3D, size: Vector2, st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var radius := size.x * 0.5
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	var rim := PackedVector2Array()
	var cut := PackedVector2Array()
	# Fractions of the radius lost, moving round the sixteen petals.
	var gaps := [0.92, 0.96, 0.85, 0.53, 0.29, 0.18, 0.28, 0.38, 0.77, 0.91, 0.72, 0.46, 0.25, 0.22, 0.60, 0.89]
	for i in 129:
		var j := i % 128
		var a := TAU * j / 128.0
		var d := Vector2(cos(a), sin(a))
		inner.append(d * radius * 0.989)
		outer.append(d * (radius + 0.55) / maxf(absf(d.x), absf(d.y)))
		var petal := floori((j + 4) / 8.0) % 16
		var lost: float = gaps[petal] + rng.randf_range(-0.13, 0.10)
		if j % 8 == 4:
			lost -= rng.randf_range(0.07, 0.24)
			var p := Vector3(d.x, d.y, 0)
			_roll(t, [p * radius * clampf(lost - 0.04, 0.115, 0.79) + Vector3.BACK * 0.09,
				p * radius + Vector3.BACK * 0.09], 0.095, slate)
		rim.append(d * radius)
		cut.append(d * radius * clampf(lost, 0.12, 0.995))
	cut[-1] = cut[0]
	_reveal(t, inner, outer, 2.6)
	_pane_strip(st, rim, cut, size)
	for sector: Vector2i in [Vector2i(12, 68), Vector2i(77, 116)]:
		var arc := PackedVector3Array()
		for i in range(sector.x, sector.y + 1):
			arc.append(Vector3(rim[i].x * 0.854, rim[i].y * 0.854, 0.09))
		_roll(t, arc, 0.126, slate)
	_glass_edge(t, cut, 0.038)

func _glass_edge(t: Transform3D, cut: PackedVector2Array, r: float) -> void:
	var path := PackedVector3Array()
	for p in cut:
		path.append(Vector3(p.x, p.y, 0.01))
	_roll(t, path, r, marble, 5)

func _broken_lights(t: Transform3D, size: Vector2, st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var half := size * 0.5
	var rise: float = Glass.layout(2, size.y * 1000 / size.x).rise * size.x / 1000.0
	for s: float in SIGNS:
		var inside := PackedVector2Array()
		var outside := PackedVector2Array()
		for j in 17:
			var u := (j if s > 0 else 16 - j) / 16.0
			var x := s * half.x * (1.0 - u * u)
			inside.append(Vector2(x, half.y - rise * (1.0 - u) * (1.0 - 0.24 * u)))
			outside.append(Vector2(x, half.y + 0.08))
		_reveal(t, inside, outside, 2.6)
		# The two lancets break at different heights. Some sections of
		# the figure are caught against the outer jamb, some at the sill.
		var rim := PackedVector2Array()
		var cut := PackedVector2Array()
		var cap := half.y - size.x * 0.69
		var bottom := -half.y
		var high := (s > 0) == (t.origin.z > 0)
		var centre := Vector2(half.x * 0.5 * s, -1.7 if high else -0.05)
		var corners := [Vector2(0, bottom), Vector2(s * half.x, bottom), Vector2(s * half.x, cap), Vector2(0, cap)]
		for edge in 4:
			var count := 23 if edge % 2 else 9
			for j in count:
				var u := float(j) / count
				var p := (corners[edge] as Vector2).lerp(corners[(edge + 1) % 4], u)
				var missing := rng.randf_range(0.72, 1.0)
				if edge == 2:
					missing -= 0.40 if high else 0.07
				elif edge == 1:
					missing -= 0.15 + 0.28 * sin(8.0 * u + s)
				elif edge == 0:
					missing -= rng.randf_range(0, 0.34)
				rim.append(p)
				cut.append(centre.lerp(p, clampf(missing, 0.18, 0.997)))
		rim.append(rim[0])
		cut.append(cut[0])
		_pane_strip(st, rim, cut, size)
		_glass_edge(t, cut, 0.022)
	_pane_strip(st, [Vector2(-half.x, half.y), half], [Vector2(-half.x, half.y - size.x * 0.69), Vector2(half.x, half.y - size.x * 0.69)], size)

func broken_window(parent: Node3D, t: Transform3D, size: Vector2, count: int, mat: Material, deck: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4167 + roundi(t.origin.z * 4.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	if count == 0:
		_broken_rose(t, size, st, rng)
	else:
		_broken_lights(t, size, st, rng)
	# Splinters across the stone passage, each with a scrap of the design.
	for k in (104 if count == 0 else 59):
		var x := rng.randf_range(-size.x * 0.65, size.x * 0.65)
		var dist := rng.randf_range(0.6, 3.65)
		var p := Vector3(x, deck - t.origin.y + 0.016 + 0.002 * (k % 5), dist)
		var u := Vector2(rng.randf_range(0.19, 0.81), rng.randf_range(0.35, 0.85))
		var length := rng.randf_range(0.086, 0.41)
		var rot := Basis(Vector3.UP, rng.randf_range(0, TAU))
		for pt: Vector2 in [Vector2(-0.6, -0.16), Vector2(0.36, -0.27), Vector2(0.08, 0.37)]:
			st.set_uv(u + pt * length * 0.22)
			st.add_vertex(p + rot * Vector3(pt.x, 0.0, pt.y) * length)
	_hang(parent, t, st.commit())

# A chipped wedge of masonry. The shoulders of the fracture meet the
# dressed courses, the tapered end is the newly exposed face.
func _chip(t: Transform3D, p: Vector3, size: Vector3, mat: Material, rng: RandomNumberGenerator) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var points := PackedVector3Array()
	var yaw := rng.randf_range(-0.52, 0.52)
	for k in 6:
		var a := yaw + k * TAU / 6
		var w := rng.randf_range(0.39, 0.62)
		points.append(size * Vector3(cos(a) * w, rng.randf_range(-0.26, 0.28), sin(a) * w))
	for s: float in SIGNS:
		var tip := Vector3(rng.randf_range(-0.24, 0.24), s * 0.57, rng.randf_range(-0.3, 0.3)) * size
		for k in 6:
			var a := points[k]
			var b := points[(k + 1) % 6]
			var norm := (b - tip).cross(a - tip).normalized() * s
			v.append_array(PackedVector3Array([tip, a, b] if s > 0 else [tip, b, a]))
			n.append_array(PackedVector3Array([norm, norm, norm]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array()
	kit.arrays(arrays, t.translated_local(p), mat, false)

func _strut(t: Transform3D, a: Vector3, b: Vector3, lower: float, upper: float, mat: Material, sides := 8) -> void:
	var d := b - a
	var align := Basis(Quaternion(Vector3.UP, d.normalized()))
	kit.cyl(lower, upper, d.length(), t * Transform3D(align, (a + b) * 0.5), mat, false, sides, false)

# Broken ribs grow out of the surviving capitals, terminating in exposed
# stones on either side of the roof breach. Keep the centre open.
func broken_vault(rect: Rect2, ridge: float, pitch: float, wood: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11209
	var centre := rect.get_center()
	var origin := Transform3D.IDENTITY
	for s: float in SIGNS:
		var edge := rect.position.x if s < 0 else rect.end.x
		var y := ridge - absf(edge) * tan(pitch)
		var slope := Basis(Vector3.BACK, -s * pitch)
		# _hole_split projects a world-aligned cut onto the pitched slab.
		# Run the torn courses back up to that cut, including the underside.
		var run := (26.0 - absf(edge)) * sin(pitch) * tan(pitch) + 0.62
		for k in 17:
			var at := Transform3D(slope, Vector3(edge, y, rect.position.y + k * rect.size.y / 16))
			_block(at, Vector3(s * run * 0.5, 0, 0), Vector3(run + 0.08, 0.99, 1.02), slate)
			if k % 4 == 1:
				_block(at, Vector3(s * run * 0.5, -0.7, 0), Vector3(run + 0.7, 0.44, 0.36), wood)
			_block(at, Vector3(s * 0.16, -0.44, 0), Vector3(rng.randf_range(1.3, 3.1), rng.randf_range(0.58, 1.36), 0.92), slate)
			_chip(at, Vector3(-s * 0.68, -0.45, 0), Vector3(2.6, 2.5, 1.4), ashlar, rng)
			if k % 5 == 2:
				var tilt := at.rotated_local(Vector3.BACK, s * rng.randf_range(0.93, 1.4))
				_block(tilt, Vector3(-s * 1.72, 0, 0), Vector3(4.3, 0.42, 0.34), wood)
		for k in 20:
			var x := rect.position.x + rect.size.x * k / 19
			var z := rect.position.y if s < 0 else rect.end.y
			var at := Transform3D(Basis(Vector3.BACK, pitch if x < 0 else -pitch), Vector3(x, ridge - absf(x) * tan(pitch), z))
			_chip(at, Vector3(0, -0.43, 0), Vector3(1.45, 2.1, rng.randf_range(1.2, 4.9)), slate if k % 3 else ashlar, rng)
		for z: float in [-39.0, -23.4]:
			var start := Vector3(12.02 * s, 38.22, z)
			var end := Vector3(edge - s * (0.35 if z < centre.y else 1.5), 46.0 + s, z + (3.4 if z < centre.y else -1.9))
			_rib(start, end, 0.68, slate)
			_rib(start - Vector3(s * 0.58, 0, 0), end - Vector3.UP * 0.54, 0.26, marble)
			_rib(start + Vector3.BACK * 0.61, end + Vector3.BACK * 0.61, 0.115, brass)
			_chip(origin, end, Vector3(1.26, 1.62, 1.55), ashlar, rng)
			for j in 3:
				var tip := end + Vector3(-s * rng.randf_range(0.4, 1.42), rng.randf_range(-0.55, 0.28), 0.27 * (j - 1))
				_strut(origin, end, tip, 0.085, 0.055, dark)
	# The remains of a suspension chain caught on a rafter.
	var chain := Transform3D(Basis.IDENTITY, Vector3(centre.x, ridge - 0.6, rect.position.y - 0.45))
	for k in 28:
		var link := chain.translated_local(Vector3(0.33 * sin(k * 0.09), -k * 0.37, 0.085 * k))
		_ring(link.rotated_local(Vector3.UP, 0.44 + k * PI * 0.5), Vector3.ZERO, 0.231, 0.053, dark, 10)

# Fit the dressing to the original solid blocks. Every slab has one end
# on the ground or the stonework, even when seen from the upper passages.
func fall(t: Transform3D, size: Vector3, index: int, wood: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3751 + index
	var height := size.y
	var s := 1.0 if index % 2 == 0 else -1.0
	var tilt := t.translated_local(Vector3(0, height, 0)).rotated_local(Vector3.BACK, 0.13 * s)
	if index % 3 == 0:
		_block(tilt, Vector3(0, 0.062, 0), Vector3(size.x + 0.24, 0.24, size.z + 0.13), ashlar)
	else:
		_chip(tilt, Vector3.ZERO, Vector3(size.x * 1.25, 1.1, size.z * 1.1), slate, rng)
	var pos := Vector3(-0.36 * size.x * s, height + 0.285, 0.32 * size.z)
	var foot := Vector3(-0.72 * size.x * s, 0.14, 0.89 * size.z)
	var slope := Transform3D(Basis.looking_at(pos - foot, Vector3.UP), pos.lerp(foot, 0.5))
	_block(t * slope, Vector3.ZERO, Vector3(0.84, 0.34, pos.distance_to(foot)), slate)
	for side: float in SIGNS:
		var off := slope.basis.x * side * 0.33 + slope.basis.y * 0.18
		_strut(t, foot + off, pos + off, 0.14, 0.14, marble)
	_strut(t, foot + slope.basis.y * 0.19, pos + slope.basis.y * 0.19, 0.053, 0.053, brass)
	for k in 26:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.51, 0.95)
		var r := rng.randf_range(0.52, 1.28) * (1.65 - d)
		var p := Vector3(cos(a) * size.x, 0, sin(a) * size.z) * d
		p.y = maxf(0.22, (0.84 - d) * height * 0.95)
		_chip(t, p, Vector3(r * 1.41, r * 0.99, r), ashlar if k % 3 else slate, rng)
	for k in 4:
		_chip(tilt, Vector3(rng.randf_range(-0.4, 0.4) * size.x, 0.11, rng.randf_range(-0.4, 0.4) * size.z),
			Vector3(0.9, 0.61, 0.76), marble if k == 0 else ashlar, rng)
	if index % 2:
		var plank := t.translated_local(Vector3(size.x * 0.54, height * 0.51, 0.2))
		plank = plank.rotated_local(Vector3.RIGHT, 0.63)
		_block(plank, Vector3.ZERO, Vector3(0.42, 0.11, height * 1.78), wood)
		_block(plank, Vector3(0.16, 0.06, 0), Vector3(0.037, 0.04, height * 1.78), brass)

func wrecked_wheel(p: Vector3, iron: Material, wax: Material) -> void:
	var tilt := Basis(Vector3(1, 0, 0.3).normalized(), 0.46)
	var t := Transform3D(tilt, p + Vector3.UP * 0.78)
	var hoop := t.rotated_local(Vector3.RIGHT, PI * 0.5)
	_ring(hoop, Vector3.ZERO, 1.56, 0.16, iron, 48)
	_ring(hoop, Vector3.FORWARD * 0.13, 1.57, 0.036, brass, 48)
	_turn(t, Vector3.ZERO, 0.24, 0.16, 0.35, brass)
	for k in 12:
		var spoke := t.rotated_local(Vector3.UP, k * TAU / 12.0)
		if k % 2 == 0:
			_block(spoke, Vector3(0, 0, 0.78), Vector3(0.093, 0.088, 1.57), iron)
		_turn(spoke, Vector3(0, 0.17, 1.56), 0.07, 0.14, 0.09, brass)
		if k % 3 != 1:
			var stub := spoke.translated_local(Vector3(0, 0.2, 1.56)).rotated_local(Vector3.BACK, 0.51 * sin(k * 3.9))
			_turn(stub, Vector3.UP * 0.125, 0.052, 0.048, 0.25, wax)
	for k in 24:
		var a := k * 0.29
		var q := p + Vector3(0.76 * sin(a), maxf(0.31, 0.8 - k * 0.075), -k * 0.224)
		_ring(Transform3D(Basis(Vector3.BACK, k * PI * 0.5), q).rotated_local(Vector3.UP, PI * 0.5),
			Vector3.ZERO, 0.167, 0.038, iron, 10)

# Seen only through the breach. Lean the memorials into the wind in
# front of the flooded cloister. All of it is outside the playable boundary.
func churchyard(wall_x: float, breach: Rect2) -> void:
	var t := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(wall_x, 0, breach.get_center().x))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5694
	# The torn wall still carries the end of the aisle rib.
	var w := breach.size.x * 0.5
	_arch(t, Vector3(0, breach.size.y + 0.15, 1.3), w, 2.9, 0.5, ashlar)
	_arch(t, Vector3(0, breach.size.y - 0.37, 1.32), w - 0.42, 2.56, 0.14, marble)
	for s: float in SIGNS:
		for j in 9:
			var p := Vector3(s * w, 0.5 + j * 0.75, 0.9)
			_chip(t, p, Vector3(rng.randf_range(1.0, 2.56), 1.3, 2.15), ashlar if j % 3 else slate, rng)
	for i in 38:
		var x := rng.randf_range(-20, 20)
		var d := rng.randf_range(6, 29)
		var h := rng.randf_range(1.18, 2.65)
		var grave := t.translated_local(Vector3(x, 0, -d)).rotated_local(Vector3.BACK, rng.randf_range(-0.32, 0.16))
		grave = grave.rotated_local(Vector3.UP, rng.randf_range(-0.48, 0.48))
		_block(grave, Vector3.UP * 0.39, Vector3(1.16, 0.78, 0.84), slate)
		if i % 3:
			_block(grave, Vector3.UP * h * 0.5, Vector3(0.21, h, 0.24), ashlar)
			_block(grave, Vector3.UP * (h - 0.36), Vector3(1.05, 0.18, 0.21), ashlar)
			if i % 2:
				_ring(grave, Vector3.UP * (h - 0.36), 0.32, 0.061, slate, 12)
		else:
			_block(grave, Vector3.UP * h * 0.5, Vector3(0.96, h, 0.31), slate)
			_round(grave, Vector3.UP * h, Vector3(0.48, 0.29, 0.148), slate)
			_ring(grave, Vector3(0, h - 0.21, 0.162), 0.218, 0.036, marble, 12)
	for i in range(-6, 7):
		var bay := t.translated_local(Vector3(i * 5.6, 0, -34.0))
		_hood(bay, Vector3(0, 7.17, 0), 2.8, 3.76, 7.2, 0.46, slate)
		_block(bay, Vector3(-2.8, 2.2, 0), Vector3(1.26, 4.52, 1.52), slate)
		_block(bay, Vector3(-2.8, 3.85, 0), Vector3(1.55, 0.34, 1.77), ashlar)
		_block(bay, Vector3(0, 0.68, 0), Vector3(5.64, 1.36, 1.45), slate)
		_block(bay, Vector3(0, 7.46, 0), Vector3(5.64, 0.79, 1.45), slate)
		_spire(bay, Vector3(0, 7.8, 0), 2.52, 0.38)
	for i in [-3, -1, 2, 4]:
		var tower := t.translated_local(Vector3(i * 7.7, 0, -55))
		var h := rng.randf_range(13, 23)
		_turn(tower, Vector3.UP * h * 0.5, 3.84, 3.45, h, slate, 8)
		_turn(tower, Vector3.UP * h, 4.0, 4.1, 0.88, ashlar, 8)
		_turn(tower, Vector3.UP * (h + 6.0), 4.09, 0.12, 12.0, dark, 8)
		_block(tower, Vector3.UP * (h + 12.4), Vector3(0.23, 2.8, 0.23), slate)
		_block(tower, Vector3.UP * (h + 12.95), Vector3(1.62, 0.23, 0.23), slate)
