extends RefCounted
# ---------------------------------------------------------------------------
# The Rooftops' three billboards, and its neon. The pictures are painted by
# tools/make_boards.gd and kept in boards/: Incisor Genetics' on the glass
# office (D), square on to where you come in; Jubilee's seventy-fifth year on
# the flatiron, over its prow (L); Select Halls' long one along the honeycomb's
# edge (I). Each stands on steel with lamps on arms along its foot, throws its
# own colour over the roof before it, and lies mirrored in the wet
# (roof_mirror.gdshaderinc). What goes out goes out everywhere at once: `power`.
# ---------------------------------------------------------------------------
const Kit = preload("res://scripts/roof_kit.gd")
const FACE = preload("res://scripts/roof_board.gdshader")
const TUBE = preload("res://scripts/roof_tube.gdshader")
const S = Kit.STEEL
const M = Kit.MASON
# which picture, its foot's middle on the roof, how it is turned (its face +z),
# how wide and high, how far up it starts, its lamps, how bright, the light it
# throws, whether the storm tears it down
const THREE := [
	["incisor", Vector3(-43.0, 18.0, 19.5), 0.384, Vector2(14.0, 7.0), 3.2, 6, 0.46, Color(1.0, 0.90, 0.66), false],
	["jubilee", Vector3(-19.6, 17.0, -13.4), 0.244, Vector2(14.0, 7.0), 5.2, 6, 0.95, Color(0.92, 0.70, 0.52), true],
	["halls", Vector3(38.3, 16.0, -4.2), -1.31, Vector2(16.0, 5.333), 3.2, 7, 2.1, Color(1.0, 0.62, 0.30), false],
]

var a: RefCounted            # roof_art.gd
var k: Kit:
	get:
		return a.kit
var signs: Array = []        # {pos, out, col, light, board, dark, swing, mats, which}: what roof_storm.gd shorts out
var hinge := {}              # Jubilee's, on its hinge: {pivot, axis, body}
var _mats := 200

func _init(art: RefCounted) -> void:
	a = art

func _lamp_glass(c: Color, gain: float) -> int:
	var m := ShaderMaterial.new()
	m.shader = TUBE
	m.set_shader_parameter("glow", c)
	m.set_shader_parameter("gain", gain)
	_mats += 1
	k.mats[_mats] = m
	return _mats

# As much of its current as a sign is getting.
func power(s: Dictionary, k_: float) -> void:
	s["now"] = k_
	for m: ShaderMaterial in s["mats"]:
		m.set_shader_parameter("power", k_)
	if int(s["which"]) >= 0:
		a.board_power[s["which"]] = float(s["full"]) * k_
		a.mirror()
	if is_instance_valid(s["light"]):
		(s["light"] as Light3D).light_energy = float(s["energy"]) * k_

# The harder it blows, the brighter they have to burn to be seen across a street
# (`much` how wet it is, 0 to 1): most of it for whoever stands far off, or one
# you stood under would be a white sheet.
func through(much: float) -> void:
	var murk := much * much
	for s: Dictionary in signs:
		if int(s["which"]) < 0:
			continue
		s["full"] = float(THREE[s["which"]][6]) * (1.0 + 0.6 * murk)      # (what of it lies on wet roofs)
		(s["mats"][0] as ShaderMaterial).set_shader_parameter("murk", murk)
		a.board_power[s["which"]] = float(s["full"]) * float(s.get("now", 1.0))
	a.mirror()

# Jubilee's board has come to rest `deg` over from upright (roof_storm.gd).
func hung(deg: float) -> void:
	var b := Basis(hinge["axis"] as Vector3, deg_to_rad(deg)) * Basis(Vector3.UP, THREE[1][2])
	var sz: Vector2 = THREE[1][3]
	a.board_at[1] = [(hinge["pivot"] as Node3D).position + b * Vector3(0.0, sz.y * 0.5, 0.02), b.x * sz.x * 0.5, b.y * sz.y * 0.5, a.board_at[1][3]]
	a.mirror()

func all(live: bool) -> void:
	for q in THREE.size():
		_board(q, live)
	_neon()

func _board(which: int, live: bool) -> void:
	var e: Array = THREE[which]
	var gain: float = e[6]
	k.place = [17, 49, 37][which]
	var at: Vector3 = e[1]
	var b := Basis(Vector3.UP, e[2])
	var sz: Vector2 = e[3]
	var up: float = e[4]
	var torn: bool = e[8]
	var dark: bool = a.gale and (torn or a.ty_hash(at) < a.DARK)
	var root := Transform3D(b, at)
	var keep := k.frame
	# ---- what it stands on ----
	k.frame = root
	var bays := roundi(sz.x / 2.0)
	k.of(0.0, 0.30)
	k.col = Color(0.17, 0.185, 0.19)
	var feet: Array[float] = []
	for q in 4:
		feet.append((float(q) - 1.5) * sz.x * 0.232)
	for x in feet:
		a.fk.collide_box(Vector3(0.3, up, 0.3), root * Transform3D(Basis.IDENTITY, Vector3(x, up * 0.5, -0.12)), "steel")
		a.stuff.stand(root * Vector3(x, 0.0, -0.12), 0.15, 0.15, e[2])
		for z: float in [-0.24, 0.0]:
			k.box(S, Vector3(0.24, up, 0.03), Transform3D(Basis.IDENTITY, Vector3(x, up * 0.5, z)), 0.0)
		k.box(S, Vector3(0.03, up, 0.22), Transform3D(Basis.IDENTITY, Vector3(x, up * 0.5, -0.12)), 0.0)
		k.box(S, Vector3(0.52, 0.05, 0.52), Transform3D(Basis.IDENTITY, Vector3(x, 0.025, -0.12)), 0.0)
		# its stay, raking back to the roof
		var hi := Vector3(x, up + (0.2 if torn else sz.y * 0.45), -0.35)
		var lo := Vector3(x, 0.05, -2.35)
		k.beam(S, lo, hi, 0.14, 0.14, 0.0)
		var d := hi - lo
		var len := d.length()
		var z_ := d / len
		var x_ := Vector3.RIGHT
		a.fk.collide_box(Vector3(0.16, 0.16, len), root * Transform3D(Basis(x_, z_.cross(x_), z_), (lo + hi) * 0.5), "steel")
		a.stuff.stand(root * lo, 0.2, 0.3, e[2])
		k.box(S, Vector3(0.44, 0.05, 0.60), Transform3D(Basis.IDENTITY, Vector3(x, 0.025, -2.35)), 0.0)
		k.rod(S, Vector3(x, up * 0.98, -0.2), lo.lerp(hi, 0.42), 0.03, -1.0, 6)
	for q in 3:                                            # crossed between the legs
		for s: float in [-1.0, 1.0]:
			k.rod(S, Vector3(feet[q] if s > 0.0 else feet[q + 1], 2.95, -0.24), Vector3(feet[q + 1] if s > 0.0 else feet[q], up - 0.05, -0.24), 0.02, -1.0, 5)
	k.box(S, Vector3(sz.x * 0.75, 0.16, 0.10), Transform3D(Basis.IDENTITY, Vector3(0.0, up - 0.10, -0.12)), 0.0)
	# a generator to run it, off to one side behind, and its line
	var gen := Vector3(feet[3] - 0.9, 0.0, -3.5)
	a.stuff.generator(root * gen, e[2])
	k.of(3.0, 0.5)
	k.col = Color.WHITE
	k.tube(S, PackedVector3Array([gen + Vector3(0.5, 0.35, 0.2), gen + Vector3(0.62, 0.04, 0.5), gen + Vector3(0.5, 0.025, 1.4), gen + Vector3(0.95, 0.025, 2.2), Vector3(feet[3] + 0.16, 0.03, -0.3), Vector3(feet[3] + 0.16, up, -0.28)]), 0.022, -1.0, 6)
	# ---- the board itself, on its hinge if it is the one that goes ----
	var swing := live and torn
	var kit := k
	var pivot: Node3D = null
	var head := Vector3(0.0, up, 0.0)
	var tip := Transform3D.IDENTITY
	if a.gale and torn:
		tip = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(38.0)), Vector3.ZERO)
	var on := root * Transform3D(Basis.IDENTITY, head) * tip       # (where its foot's middle is, and how it lies)
	if swing:
		pivot = Node3D.new()
		pivot.position = root * head
		a.main.add_child(pivot)
		kit = Kit.new()
		kit.mats = k.mats
		on = Transform3D(b, Vector3.ZERO)
	kit.frame = on
	kit.place = k.place
	kit.of(0.0, 0.32)
	kit.col = Color(0.17, 0.185, 0.19)
	for q in bays + 1:                                        # ribs up its back
		var x := (float(q) / float(bays) - 0.5) * (sz.x - 0.2)
		kit.box(S, Vector3(0.09, sz.y + 0.1, 0.18), Transform3D(Basis.IDENTITY, Vector3(x, sz.y * 0.5, -0.14)), 0.0)
	for q in 5:
		kit.box(S, Vector3(sz.x, 0.10, 0.10), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1 + (sz.y - 0.2) * float(q) / 4.0, -0.25)), 0.0)
	for q in bays:
		var x0 := (float(q) / float(bays) - 0.5) * (sz.x - 0.2)
		var x1 := (float(q + 1) / float(bays) - 0.5) * (sz.x - 0.2)
		for r in 2:
			var y0 := sz.y * 0.5 * float(r) + 0.1
			var y1 := y0 + sz.y * 0.5 - 0.2
			kit.rod(S, Vector3(x0 if (q + r) % 2 == 0 else x1, y0, -0.29), Vector3(x1 if (q + r) % 2 == 0 else x0, y1, -0.29), 0.018, -1.0, 5)
	kit.of(7.0, 0.5)                                          # the boarding behind the paper
	kit.col = Color(0.33, 0.28, 0.22)
	kit.box(M, Vector3(sz.x + 0.06, sz.y + 0.06, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y * 0.5, -0.03)), 0.0)
	kit.of(0.0, 0.45)                                         # its frame
	kit.col = Color(0.13, 0.14, 0.15)
	for s: float in [-1.0, 1.0]:
		kit.box(S, Vector3(0.16, sz.y + 0.32, 0.16), Transform3D(Basis.IDENTITY, Vector3(s * (sz.x * 0.5 + 0.06), sz.y * 0.5, 0.02)), 0.02)
		kit.box(S, Vector3(sz.x + 0.28, 0.16, 0.16), Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y * 0.5 + s * (sz.y * 0.5 + 0.06), 0.02)), 0.02)
	# a walk along its foot, grated, a rail to it, the lamps out on arms
	kit.of(1.0, 0.5)
	kit.col = Color(0.52, 0.53, 0.54)
	for z: float in [0.16, 0.86]:
		kit.box(S, Vector3(sz.x, 0.09, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.36, z)), 0.0)
	for q in roundi(sz.x / 0.16):
		kit.box(S, Vector3(0.028, 0.03, 0.70), Transform3D(Basis.IDENTITY, Vector3((float(q) + 0.5) * 0.16 - sz.x * 0.5, -0.32, 0.51)), 0.0)
	for q in bays + 1:
		var x := (float(q) / float(bays) - 0.5) * (sz.x - 0.2)
		kit.rod(S, Vector3(x, -0.36, 0.86), Vector3(x, 0.54, 0.86), 0.018, -1.0, 5)
		kit.rod(S, Vector3(x, -0.40, 0.84), Vector3(x, -0.72, 0.02), 0.022, -1.0, 5)
	for y: float in [0.12, 0.54]:
		kit.rod(S, Vector3(-sz.x * 0.5, y, 0.86), Vector3(sz.x * 0.5, y, 0.86), 0.016, -1.0, 5)
	var glass := _lamp_glass(Color(1.0, 0.95, 0.84), 5.0)
	var n: int = e[5]
	for q in n:
		var x := ((float(q) + 0.5) / float(n) - 0.5) * sz.x
		kit.of(0.0, 0.4)
		kit.col = Color(0.16, 0.17, 0.18)
		kit.tube(S, PackedVector3Array([Vector3(x, -0.38, 0.8), Vector3(x, -0.36, 1.35), Vector3(x, -0.26, 1.72), Vector3(x, -0.10, 1.80)]), 0.024, -1.0, 6)
		var hood := Transform3D(Basis(Vector3.RIGHT, -0.62), Vector3(x, 0.0, 1.76))
		kit.box(S, Vector3(0.46, 0.13, 0.26), hood, 0.03)
		kit.box(S, Vector3(0.50, 0.02, 0.10), hood * Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.0, 0.09, 0.16)), 0.0)
		kit.box(glass, Vector3(0.40, 0.012, 0.20), hood * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.069, 0.0)), 0.0)
	# the picture
	var face := ShaderMaterial.new()
	face.shader = FACE
	a.dress(face)
	var pic: Texture2D = load("res://boards/%s.res" % e[0])
	face.set_shader_parameter("picture", pic)
	face.set_shader_parameter("size", sz)
	face.set_shader_parameter("lamps", float(n))
	face.set_shader_parameter("own", 0.13 + 0.31 * float(which))
	face.set_shader_parameter("gain", gain)
	var qm := QuadMesh.new()
	qm.size = sz
	qm.material = face
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = on * Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y * 0.5, 0.005))
	# (solid: a round stops in it, a drone goes round it)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(sz.x + 0.2, sz.y + 0.2, 0.3)
	cs.shape = bs
	cs.transform = on * Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y * 0.5, -0.12))
	if swing:
		pivot.add_child(mi)
		kit.commit(pivot)
		var body := StaticBody3D.new()
		body.add_child(cs)
		pivot.add_child(body)
		hinge = {"pivot": pivot, "axis": b.x, "body": body}
	else:
		a.main.add_child(mi)
		a.solids.add_child(cs)
	k.frame = keep
	# its light, on the roof before it
	var out := b.z
	var mid := root * Vector3(0.0, up + sz.y * 0.5, 0.0)
	var light: OmniLight3D = null
	var energy := 2.2
	if not dark:
		light = a.lamp(root * Vector3(0.0, up + sz.y * 0.32, 3.4), e[7], 19.0, energy)
	var s := {"pos": mid, "out": out, "col": e[7], "light": light, "energy": energy, "board": true, "swing": swing, "which": which, "mats": [face, k.mats[glass]],
		"dark": torn or a.ty_hash(at) < a.DARK}
	signs.append(s)
	a.board_at[which] = [(on if not swing else root * Transform3D(Basis.IDENTITY, head)) * Vector3(0.0, sz.y * 0.5, 0.02), (on.basis if not swing else b).x * sz.x * 0.5, (on.basis if not swing else b).y * sz.y * 0.5, pic]
	a.board_power[which] = gain
	s["full"] = gain
	if dark:
		power(s, 0.0)

# ---- neon: no words in it, only what the buildings were lit with ----

func _tubes(lines: Array, c: Color, at: Vector3, out: Vector3, reach: float, energy: float, thick := 0.035) -> void:
	var g := _lamp_glass(c, 3.4)
	k.frame = Transform3D.IDENTITY
	k.of(0.0, 0.5)
	k.col = Color.WHITE
	for l: PackedVector3Array in lines:
		k.tube(g, l, thick, -1.0, 6, true)
	var dark: bool = a.gale and a.ty_hash(at) < a.DARK
	var light: OmniLight3D = null
	if not dark:
		light = a.lamp(at + out * 1.2, c, reach, energy)
	var s := {"pos": at, "out": out, "col": c, "light": light, "energy": energy, "board": false, "swing": false, "which": -1, "mats": [k.mats[g]], "dark": a.ty_hash(at) < a.DARK, "full": 1.0}
	signs.append(s)
	if dark:
		power(s, 0.0)

func _neon() -> void:
	# the stepped tower, run round at each of its steps and up its corners
	var x := 0.0
	var z := -58.0
	k.place = 9
	for e: Array in [[8.38, z - 14.0, z + 0.28, 32.2, 20.0], [6.22, z - 12.6, z - 2.44, 42.7, 34.4], [4.06, z - 11.3, z - 4.4, 49.2, 44.6]]:
		var hx: float = e[0]
		var lines: Array = []
		var y: float = e[3]
		lines.append(PackedVector3Array([Vector3(x - hx, y, e[1]), Vector3(x - hx, y, e[2]), Vector3(x + hx, y, e[2]), Vector3(x + hx, y, e[1])]))
		lines.append(PackedVector3Array([Vector3(x - hx, y - 0.28, e[1]), Vector3(x - hx, y - 0.28, e[2]), Vector3(x + hx, y - 0.28, e[2]), Vector3(x + hx, y - 0.28, e[1])]))
		for sx: float in [-1.0, 1.0]:
			lines.append(PackedVector3Array([Vector3(x + sx * hx, y - 0.5, e[2]), Vector3(x + sx * hx, e[4], e[2])]))
		_tubes(lines, Color(1.0, 0.27, 0.12), Vector3(x, y, e[2]), Vector3.BACK, 11.0, 1.1, 0.045)
	# a coffee house's cup hung off the loft, looking across at the glazed block
	# (a chemist's cross until it was seen with its power out: black, edged in
	# white, it read as a soldier's)
	k.place = 6 * 4 + 3
	var c := Vector3(33.0 - 0.95, 8.4, 47.0)
	var cup: Array = []
	for s: float in [-1.0, 1.0]:
		var on := func(pts: Array) -> PackedVector3Array:
			var out := PackedVector3Array()
			for q: Vector2 in pts:
				out.append(c + Vector3(q.x, q.y, s * 0.13))
			return out
		cup.append(on.call([Vector2(-0.50, 0.16), Vector2(-0.45, -0.14), Vector2(-0.33, -0.34), Vector2(-0.16, -0.44), Vector2(0.16, -0.44), Vector2(0.33, -0.34), Vector2(0.45, -0.14), Vector2(0.50, 0.16), Vector2(-0.50, 0.16)]))
		cup.append(on.call([Vector2(0.49, 0.06), Vector2(0.64, 0.05), Vector2(0.72, -0.05), Vector2(0.66, -0.17), Vector2(0.42, -0.21)]))
		cup.append(on.call([Vector2(-0.62, -0.56), Vector2(0.62, -0.56)]))
		for x_: float in [-0.24, 0.0, 0.24]:
			var wisp: Array = []
			for q in 9:
				wisp.append(Vector2(x_ + 0.055 * sin(float(q) * PI * 0.5), 0.27 + 0.052 * float(q)))
			cup.append(on.call(wisp))
		var ring: Array = []
		for q in 33:
			ring.append(Vector2(sin(TAU * float(q) / 32.0), cos(TAU * float(q) / 32.0)) * 0.95)
		cup.append(on.call(ring))
	k.frame = Transform3D.IDENTITY
	k.of(0.0, 0.4)
	k.col = Color(0.215, 0.12, 0.095)
	k.cyl(S, 1.02, 1.02, 0.20, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c), 32)
	for y: float in [-0.45, 0.45]:
		k.rod(S, c + Vector3(0.3, y, 0.0), c + Vector3(1.0, y, 0.0), 0.03, -1.0, 6)
	_tubes(cup, Color(0.14, 0.95, 0.72), c, Vector3.LEFT, 8.0, 1.0, 0.022)
	# an arrow of chevrons down a blade on the tiled block, toward you
	k.place = 11 * 4 + 3
	c = Vector3(-21.6, 9.0, 35.0 + 0.78)
	k.of(0.0, 0.5)
	k.col = Color(0.14, 0.12, 0.11)
	k.box(S, Vector3(0.18, 5.0, 1.10), Transform3D(Basis.IDENTITY, c), 0.02)
	for y: float in [-1.9, 1.9]:
		k.box(S, Vector3(0.10, 0.10, 0.5), Transform3D(Basis.IDENTITY, c + Vector3(0.0, y, -0.6)), 0.0)
	var arrows: Array = []
	for s: float in [-1.0, 1.0]:
		for q in 5:
			var y := c.y + 1.75 - 0.82 * float(q)
			arrows.append(PackedVector3Array([Vector3(c.x + s * 0.12, y, c.z - 0.40), Vector3(c.x + s * 0.12, y - 0.46, c.z), Vector3(c.x + s * 0.12, y, c.z + 0.40)]))
		arrows.append(PackedVector3Array([Vector3(c.x + s * 0.12, c.y + 2.36, c.z - 0.46), Vector3(c.x + s * 0.12, c.y - 2.36, c.z - 0.46), Vector3(c.x + s * 0.12, c.y - 2.36, c.z + 0.46), Vector3(c.x + s * 0.12, c.y + 2.36, c.z + 0.46), Vector3(c.x + s * 0.12, c.y + 2.36, c.z - 0.46)]))
	_tubes(arrows, Color(1.0, 0.74, 0.20), c, Vector3.BACK, 9.0, 1.1, 0.02)
	k.frame = Transform3D.IDENTITY
