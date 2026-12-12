extends "res://scripts/map_art.gd"

var gold: Material
var velvet: Material
var oak: Material
var iron: Material
var crystal: Material
var alabaster := Build.mat({albedo_color = Color("a58159"), roughness = 0.43})
var enamel := Build.mat({albedo_color = Color("173037"), metallic = 0.32, roughness = 0.42})
var globe := Build.mat({albedo_color = Color("ebc081"), emission_enabled = true, emission = Color("ffae57"), emission_energy_multiplier = 1.3})

func prepare(m: Dictionary) -> Dictionary:
	gold = m.gilt
	velvet = m.velvet
	oak = m.wood
	iron = m.iron
	crystal = m.glass
	var grain := Tex.masonry_grain()
	var swaps := {m.brick: surface(preload("res://scripts/catacomb_masonry.gdshader"), {grain = grain, course = 1})}
	for i in 5:
		swaps[[m.plaster, m.floor, m.stage, velvet, gold][i]] = surface(preload("res://scripts/auditorium.gdshader"), {grain = grain, fabric = i})
	return swaps

# A fan of fluted metal leaves around an enamel sun.
func fan(p: Vector3, r: float, full := false) -> void:
	var count := 32 if full else 17
	for i in count:
		var a := i * PI / 16.0
		var d := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-d.y, d.x, 0)
		var h := r * (1.0 if i % 2 == 0 else 0.81)
		beam(p + d * r * 0.24, p + d * h, r * 0.052, r * 0.044, gold, 0.004)
		if i % 2 == 0:
			for s: float in [-1.0, 1.0]:
				beam(p + d * h, p + d * h * 0.73 + side * r * 0.073 * s, r * 0.032, r * 0.03, gold, 0.002)
	rod(p, p + Vector3.BACK * 0.15, r * 0.36, gold, r * 0.319, 24)
	rod(p + Vector3.BACK * 0.15, p + Vector3.BACK * 0.18, r * 0.274, enamel, -1, 24)
	rod(p + Vector3.BACK * 0.18, p + Vector3.BACK * 0.24, r * 0.14, gold, r * 0.065, 12)

func proscenium() -> void:
	# The tower faces are 3.6 m forward of the header. Carry the reveal
	# all the way back, so the arch has depth from either side ramp.
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * 14.5, 0, -9.4)
		block(p + Vector3(0, 8.8, 0.035), Vector3(3.66, 10.42, 0.13), enamel)
		for dx: float in [-1.91, 1.91]:
			var foot := p + Vector3(dx, 0, 0.17)
			rod(foot, foot + Vector3.UP * 13.5, 0.33, alabaster, 0.265, 14)
			for k in 7:
				var a := PI * k / 6.0
				var edge := Vector3(cos(a), 0, sin(a))
				rod(foot + edge * 0.331 + Vector3.UP, foot + edge * 0.278 + Vector3.UP * 12.91, 0.031, gold)
			for y: float in [0.14, 0.67, 0.96, 12.81, 13.19, 13.61]:
				rod(foot + Vector3.UP * y, foot + Vector3.UP * (y + 0.18), 0.413, gold, 0.46, 12)
		for k in 11:
			var x := (k - 5) * 0.26
			var height := 4.11 - absf(x) * 1.13
			block(p + Vector3(x, 6.64 + height * 0.5, 0.154), Vector3(0.144, height, 0.099), gold)
		fan(p + Vector3(0, 11.37, 0.177), 1.48, true)
		# Bronze diamond grille beneath the organ pipes.
		for i in 7:
			var centre := p + Vector3(0.424 * (i - 3), 4.681, 0.14)
			for u: float in [-1.0, 1.0]:
				for v: float in [-1.0, 1.0]:
					rod(centre + Vector3.RIGHT * u * 0.21, centre + Vector3.UP * v * 0.932, 0.026, gold, -1, 5)
		for y: float in [3.46, 5.86, 6.26, 13.9]:
			block(p + Vector3(0, y, 0.16), Vector3(4.64, 0.115, 0.31), gold)
		for z: float in [-9.65, -11.21, -12.74]:
			block(Vector3(s * 11.94, 5, z), Vector3(0.155, 10, 0.14), gold)
		for i in 4:
			var x := s * (1.96 + i * 2.72)
			for k in 4:
				block(Vector3(x, 11.07 + 0.36 * k, -12.82), Vector3(2.53, 0.078, 0.14), gold, 0.01)
		for i in 5:
			var x := s * (0.79 + i * 1.57)
			block(Vector3(x, 0.705, -12.92), Vector3(1.42, 0.92, 0.071), enamel)
			fan(Vector3(x, 0.52, -12.865), 0.58)
	for i in 3:
		arch(Transform3D(Basis.IDENTITY, Vector3(0, 10.21, -12.61)), 11.71 - i * 0.28, 3.94 - i * 0.18, 0.137, 0.21, 51, gold, 0.006)
	block(Vector3(0, 11.61, -12.36), Vector3(3.25, 2.09, 0.16), enamel, 0.07)
	fan(Vector3(0, 11.68, -12.21), 1.86, true)
	for i in 52:
		if i in [7, 8, 9, 38, 39]: continue
		var x := (i - 25.5) * 0.448
		rod(Vector3(x, 9.99, -12.53), Vector3(x, 10.27, -12.53), 0.074, globe, -1.0, 8)
	for i in 4:
		# Valance underneath the gilt rail, sagging toward the torn end.
		var x := (i - 1.5) * 5.9
		drape(Vector3(x, 10.04 - x * 0.044, -13.065), 5.95, 1.55, 9, false)

# Model both the hanging pleats and the scallops at the hem, with tangent
# normals across each fold. The narrow banners have ragged lower edges.
func drape(p: Vector3, width: float, drop: float, folds: int, torn: bool) -> void:
	var xf := kit.frame
	var st := kit._tool(velvet, xf * p, true)
	var previous: Array[Vector3] = []
	var last_n := Vector3.BACK
	var count := folds * 8
	for i in count + 1:
		var u := float(i) / count
		var phase := u * TAU * folds
		var l := drop + (rng.randf_range(-0.24, 0.25) if torn else 0.69 * sin(u * PI) + (u - 0.5) * width * 0.044)
		var depth := sin(phase) * (0.113 if torn else 0.147)
		var n := xf.basis * (Vector3.BACK - Vector3.RIGHT * cos(phase) * 1.41).normalized()
		var strip: Array[Vector3] = []
		for j in 5:
			var t := j * 0.25
			var v := p + Vector3((u - 0.5) * width + (0.16 * t * t if torn else 0.0), -t * l, depth * (0.68 + t * 0.56) + 0.126 * sin(PI * t))
			strip.append(v)
			if i > 0 and j > 0:
				var a := xf * previous[j - 1]
				var b := xf * previous[j]
				var c := xf * v
				var d := xf * strip[j - 1]
				FortKit._tri(st, a, b, c, last_n, last_n, n, xf.basis.z)
				FortKit._tri(st, a, c, d, last_n, n, n, xf.basis.z)
				FortKit._tri(st, a, b, c, -last_n, -last_n, -n, -xf.basis.z)
				FortKit._tri(st, a, c, d, -last_n, -n, -n, -xf.basis.z)
		if i > 0 and not torn:
			rod(previous[4], strip[4], 0.042, gold, -1, 5, false)
			if i % 4 == 0:
				rod(strip[4], strip[4] + Vector3.DOWN * 0.18, 0.023, gold, 0.048, 5)
		previous = strip
		last_n = n

func seats(at: Vector3, reach: float, b: Basis) -> void:
	var total := maxi(1, roundi(reach / 0.67))
	var pitch := reach / total
	for i in total:
		var p := at + b.x * ((i + 0.5) * pitch - reach * 0.5)
		var worn := rng.randf() < 0.16
		var cloth := oak if worn else velvet
		var lean := b * Basis(Vector3.RIGHT, rng.randf_range(-0.17, -0.08))
		block(p + b * Vector3(0, 0.68, -0.061), Vector3(pitch - 0.059, 0.176, 0.56), cloth, 0.068, b)
		var back := p + b * Vector3(0, 0.954, 0.28)
		block(back, Vector3(pitch - 0.045, 0.648, 0.172), cloth, 0.074, lean)
		block(back + lean.z * 0.092, Vector3(pitch - 0.15, 0.487, 0.031), oak, 0.014, lean)
		block(back + lean.z * 0.118 + lean.y * 0.12, Vector3(0.121, 0.067, 0.017), gold, 0.005, lean)
		for sign_x: float in [-1.0, 1.0]:
			var arm := p + b.x * (pitch * 0.5 - 0.025) * sign_x
			rod(arm - b.z * 0.186 + Vector3.UP * 0.142, arm - b.z * 0.186 + Vector3.UP * 0.89, 0.026, gold)
			block(arm + b * Vector3(0, 0.91, -0.025), Vector3(0.056, 0.073, 0.57), oak, 0.021, b)

func boxes() -> void:
	var old := kit.frame
	for s: float in [-1.0, 1.0]:
		kit.frame = old * Transform3D(Basis(Vector3.UP, -s * PI * 0.5), Vector3(s * 17.0, 0, 0))
		for z: float in [-9.5, -2.0, 5.5, 13.0]:
			for k in 4:
				block(Vector3(s * z + 0.177 * (k - 1.5), 7.31, 0.32), Vector3(0.071, 11.81, 0.121), gold)
		for z: float in [-5.6, 0.9]:
			var mid := Vector3(z * s, 7.74, 2.26)
			block(mid, Vector3(4.81, 0.87, 0.161), enamel)
			for k in 5:
				fan(mid + Vector3((k - 2) * 0.929, -0.16, 0.115), 0.44)
			for j in 2:
				block(mid + Vector3.UP * (j - 0.5) * 1.016, Vector3(4.96, 0.115, 0.24), gold)
			arch(Transform3D(Basis.IDENTITY, mid + Vector3.UP * 3.351), 2.24, 1.2, 0.168, 0.19, 17, gold)
			for dx: float in [-2.16, 2.16]:
				rod(mid + Vector3(dx, 0.59, 0), mid + Vector3(dx, 3.52, 0), 0.129, gold, 0.097, 10)
			drape(mid + Vector3(0, 3.675, -0.219), 4.25, 0.63, 6, false)
		for z: float in [-6.0, 1.8, 9.4]:
			var at := Vector3(s * z, 3.4, 0.35)
			for i in 7:
				var v := Vector3.UP.rotated(Vector3.BACK, (i - 3) * 0.428)
				rod(at - Vector3.BACK * 0.194, at + v * 0.632 - Vector3.BACK * 0.194, 0.042, gold, 0.018, 5)
			rod(at + Vector3.DOWN * 0.32, at + Vector3.DOWN * 0.155, 0.058, gold, 0.214)
	kit.frame = old * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 12.0))
	for seg: Vector2 in [Vector2(-17, -14), Vector2(-6, 17)]:
		var length := seg.y - seg.x
		var mid := Vector3((seg.x + seg.y) * 0.5, 5.42, 0.046)
		block(mid, Vector3(length, 0.953, 0.112), enamel)
		var n := int(length / 1.38)
		for i in n:
			fan(mid + Vector3(length * ((i + 0.5) / n - 0.5), -0.17, 0.092), 0.54)
		for i in int(2 * length):
			if rng.randf() < 0.28: continue
			var p := Vector3(seg.x + 0.25 + i * 0.5, 4.69, 0.051)
			rod(p, p + Vector3.BACK * 0.086, 0.053, globe)
	kit.frame = old
	for x: float in [-12.0, -4.0, 3.5, 15.5]:
		for y: float in [0.14, 0.4, 3.77, 3.95]:
			var p := Vector3(x, y, 12.6)
			rod(p, p + Vector3.UP * 0.14, 0.475, gold, 0.51, 14)
	for s: float in [-1.0, 1.0]:
		for dx: float in [-1.18, 1.18]:
			block(Vector3(s * 11 + dx, 1.411, 19.811), Vector3(0.159, 2.82, 0.21), gold)
		for k in 3:
			block(Vector3(s * 11.0, 1.34 + (k - 1) * 0.6, 19.736), Vector3(2.36, 0.171, 0.121), oak, 0.012, Basis(Vector3.BACK, rng.randf_range(-0.275, 0.275)))

func fallen() -> void:
	var old := kit.frame
	kit.frame = old * Transform3D(Basis.from_euler(Vector3(deg_to_rad(7), 0, deg_to_rad(-4))), Vector3(-3.5, 0.32, -4.5))
	for k in 24:
		var v := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 24.0)
		var w := v.rotated(Vector3.UP, TAU / 24.0)
		for r: float in [1.56, 2.08]:
			var rise := Vector3.UP * (0.67 if r < 2.0 else 0.414)
			rod(v * r + rise, w * r + rise, 0.054, gold)
		var hub := Vector3.UP * 0.912
		var joint := v * 1.54 + Vector3.UP * 0.694
		var bend := v * 2.25 + Vector3.UP * 0.269
		var end := v * rng.randf_range(2.41, 2.696) + Vector3.UP * rng.randf_range(0.18, 0.524)
		rod(hub, joint, 0.038, gold)
		rod(joint, bend, 0.055, gold)
		rod(bend, end, 0.04, gold)
		rod(end, end + v * 0.112, 0.085, gold, 0.171, 10)
		if k % 3 != 0:
			rod(end + v * 0.122, end + v * 0.36, 0.066, crystal, 0.012, 6)
		for j in 4:
			if rng.randf() < 0.32: continue
			var p := joint.lerp(hub, 0.15 + j * 0.19)
			var tip := p + (v * rng.randf_range(-0.17, 0.17)) + Vector3.UP * rng.randf_range(0.086, 0.212)
			rod(p, tip, 0.021, crystal, 0.071, 6)
			rod(tip, tip + (tip - p) * 0.4, 0.071, crystal, 0.007, 6)
	rod(Vector3.UP * 0.629, Vector3.UP * 1.0, 0.45, gold, 0.227, 16)
	rod(Vector3.UP, Vector3.UP * 1.28, 0.161, gold, 0.082, 10)
	kit.frame = old

func ceiling(holes: Array) -> void:
	# Inset lozenges and oak ribs on the panels left between the holes.
	for i in 8:
		for j in 8:
			var p := Vector3((i - 3.5) * 4.0, 14.884, (j - 3.5) * 4.0 + 3.5)
			var panel := Rect2(p.x - 2, p.z - 2, 4, 4)
			if panel.intersects(holes[0]) or panel.intersects(holes[1]): continue
			for k in 4:
				var b := Basis(Vector3.UP, PI * 0.5 * k)
				block(p + b.z * 1.887, Vector3(3.87, 0.263, 0.128), oak, 0.02, b)
				block(p + b.z * 1.658, Vector3(3.37, 0.189, 0.078), gold, 0.011, b)
				beam(p + b.x * 1.319 + Vector3.UP * 0.083, p + b.z * 1.319 + Vector3.UP * 0.083, 0.083, 0.086, alabaster)
			rod(p + Vector3.UP * 0.124, p + Vector3.DOWN * 0.08, 0.343, gold, 0.211, 10)
