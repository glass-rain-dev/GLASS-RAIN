extends Node3D
# THE EMPLACEMENT's gun: the Redoubt's siege howitzer, the one that throws the
# drop shells (dropshell.gd) the reserves come down in on every other map
# (2026-12-18, asked for). It stands in its pit at the middle of the map,
# pointed north over the fence at the city, thirty metres of it from breech to
# muzzle. What never moves (the carriage, its decks, its flights) is laid in
# the map's own batch and stood on like anything else; the cradle turns about
# the trunnions, the tube slides in the cradle, and both carry a body of their
# own, so you can walk out along the barrel.
#
# It fires. Every EVERY seconds or so a horn sounds and the lamps turn; WARN
# after that it goes off, and anyone above ground within REACH who is not
# behind something is hurt and thrown (you or the garrison: _blast). Down in a
# trench or the pit it passes over you. Then the breech swings open, the shell
# waiting on the rail runs up into it, and the next comes up out of the
# magazine behind. When this map's own reserve is called (main _reserve_pods)
# it stands up to LOB and throws their shells up over itself (lob).
#
# Its frame: x across, -Z the way it points, y up from the ground round the
# pit (the pit's floor is at -deep). The cradle's own: -Z down the bore.
const Build = preload("res://scripts/build.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const MapArt = preload("res://scripts/map_art.gd")
const Tex = preload("res://scripts/tex.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Main = preload("res://scripts/main.gd")
const SKIN = preload("res://scripts/emplacement.gdshader")

const TRUNNION := Vector3(0.0, 6.2, 0.0)
const REST := 0.5585             # 32 degrees: laid on the city
const LOB := 1.082               # 62: throwing shells up over itself
const MUZZLE := 24.0             # from the trunnion to the muzzle, down the bore
const BREECH := 5.5              # ...and back to the breech's face
const R := 1.45                  # a drop shell's
const SHELL := 8.8
const READY := 7.9               # where the shell on the rail waits: its nose this far behind the trunnion
const RECOIL := 1.8

const EVERY := Vector2(70.0, 105.0)
const FIRST := Vector2(28.0, 45.0)
const WARN := 5.0
const REACH := 26.0              # from the trunnion, over the ground
const DMG := 58.0                # to you beside it, falling to DMG_EDGE at REACH
const DMG_EDGE := 8.0
const DMG_MEN := 60.0            # (it wounds them: the killing is yours)
const DMG_MEN_EDGE := 10.0
const THROW := 17.0
const SHELTER := -0.85           # your feet under this: you are below ground, it goes over you
const LOB_GAP := 2.4             # between the reserve's shells
const LOB_FLY := 3.1             # from a shell leaving the muzzle to its coming back down (then dropshell.gd's own fall)
const LAY := 0.16                # how fast it is laid, radians a second

var main: Node = null
var deep := 2.8
var _elev := REST
var _elev_to := REST
var _back := 0.0                 # how far the tube is run back
var _t := 0.0                    # to the next round
var _warn := 0.0
var _load_t := -1.0              # the loading drill's clock (-1: loaded)
var _lobs: Array = []            # the reserve's rounds still to go: seconds to each
var _cradle: Node3D
var _tube: Node3D
var _door: Node3D
var _shell: Node3D
var _rams: Array = []            # [the rod, its foot, the eye on the cradle, the cylinder]
var _lamps: Array = []           # the warning lamps: [light, its lens, its turn]
var _snow: CPUParticles3D
var _smoke: CPUParticles3D
var _horn_at := Vector3(0.0, 11.0, 2.0)
var _clock := 0.0
var _m := {}
var _bodies: Array = []          # what its blast looks past (the tube and the shell themselves)

# ------------------------------------------------------------- materials ----

func mat(key: String) -> Material:
	if _m.is_empty():
		for moving: bool in [false, true]:
			var pre := "m_" if moving else ""
			for e: Array in [["plate", 4, Color(0.17, 0.185, 0.145)], ["dark", 4, Color(0.085, 0.09, 0.08)], ["ochre", 4, Color(0.44, 0.29, 0.08)],
					["iron", 8, Color(0.2, 0.205, 0.215)], ["deck", 4, Color(0.12, 0.125, 0.118)], ["concrete", 3, Color(0.27, 0.275, 0.28)]]:
				var m := MapArt.surface(SKIN, {grain = Tex.masonry_grain(), finish = e[1], tint = e[2], own_space = moving, own_up = Vector3(0.0, cos(REST), sin(REST))})
				m.set_meta(&"surface_kind", "stone" if e[0] == "concrete" else "steel")
				_m[pre + str(e[0])] = m
		_m["black"] = Build.mat({albedo_color = Color(0.012, 0.012, 0.013), roughness = 1.0})
		_m["glow"] = Build.mat({albedo_color = Color(1.0, 0.3, 0.1), emission_enabled = true, emission = Color(1.0, 0.28, 0.08), emission_energy_multiplier = 3.0})
	return _m[key]

# ------------------------------------------------------------ the carriage --

# A block between two corners.
func _block(k: FortKit, a: Vector3, b: Vector3, m: Material, collide := true, bevel := 0.05) -> void:
	k.box((b - a).abs(), Transform3D(Basis.IDENTITY, (a + b) * 0.5), m, collide, bevel)

# A rail along a deck's edge: seen as posts and two bars, stood against as a
# wall to the top bar.
func rail(k: FortKit, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.3:
		return
	var m := mat("iron")
	var bs := Basis.looking_at(d.normalized(), Vector3.UP)
	for y: float in [1.05, 0.56]:
		k.box(Vector3(0.055, 0.055, l), Transform3D(bs, (a + b) * 0.5 + Vector3(0.0, y, 0.0)), m, false, 0.0)
	var n := maxi(1, ceili(l / 1.7))
	for i in n + 1:
		k.box(Vector3(0.06, 1.08, 0.06), Transform3D(Basis.IDENTITY, a + d * (float(i) / float(n)) + Vector3(0.0, 0.54, 0.0)), m, false, 0.0)
	k.collide_box(Vector3(0.1, 1.1, l), Transform3D(bs, (a + b) * 0.5 + Vector3(0.0, 0.55, 0.0)), "steel")

# An iron stair: a sloped plate to walk on, the treads on it, a rail each side.
func flight(k: FortKit, foot: Vector3, top: Vector3, w: float) -> void:
	main.flights.append([foot, top, w, "gun"])
	var d := top - foot
	var l := d.length()
	var run := Vector2(d.x, d.z).length()
	var flat := Basis.looking_at(Vector3(d.x, 0.0, d.z).normalized(), Vector3.UP)
	var bs := flat * Basis(Vector3.RIGHT, atan2(d.y, run))
	var up := bs.y
	k.collide_box(Vector3(w, 0.24, l + 0.5), Transform3D(bs, (foot + top) * 0.5 - d / l * 0.25 - up * 0.12), "steel")
	var n := ceili(absf(d.y) / 0.22)
	for i in n:
		k.box(Vector3(w - 0.16, 0.045, run / float(n) * 0.86), Transform3D(flat, foot + d * ((float(i) + 0.5) / float(n))), mat("deck"), false, 0.0)
	for s: float in [-1.0, 1.0]:
		var mid := (foot + top) * 0.5 + bs.x * s * (w * 0.5 - 0.04)
		k.box(Vector3(0.07, 0.3, l + 0.2), Transform3D(bs, mid - up * 0.06), mat("plate"), false, 0.01)
		k.box(Vector3(0.055, 0.055, l), Transform3D(bs, mid + Vector3(0.0, 1.05, 0.0)), mat("iron"), false, 0.0)
		k.box(Vector3(0.04, 0.04, l), Transform3D(bs, mid + Vector3(0.0, 0.58, 0.0)), mat("iron"), false, 0.0)
		var c := ceili(l / 1.8)
		for i in c + 1:
			k.box(Vector3(0.05, 1.05, 0.05), Transform3D(Basis.IDENTITY, foot + d * (float(i) / float(c)) + bs.x * s * (w * 0.5 - 0.04) + Vector3(0.0, 0.52, 0.0)), mat("iron"), false, 0.0)
		k.collide_box(Vector3(0.08, 1.05, l), Transform3D(bs, mid + Vector3(0.0, 0.55, 0.0)), "steel")

# A solid ramp: a prism `w` wide from a (the middle of its high edge) down to b
# (its low), filled to `under`.
func prism(k: FortKit, art: MapArt, a: Vector3, b: Vector3, w: float, under: float, m: Material, kind := "steel") -> void:
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var run := d.length()
	var z := d / run
	var x := Vector3.UP.cross(z)
	var xf := Transform3D(Basis(z, Vector3.UP, -x), Vector3(a.x, 0.0, a.z))      # (the section's own x runs down the ramp)
	art.wedge(xf, Vector2(0.0, a.y), Vector2(run, b.y), Vector2(run, under), Vector2(0.0, under), w, m)
	var pts := PackedVector3Array()
	for s: float in [-0.5, 0.5]:
		for q: Vector2 in [Vector2(0.0, a.y), Vector2(run, b.y), Vector2(run, under), Vector2(0.0, under)]:
			pts.append(xf * Vector3(q.x, q.y, w * s))
	hull(k, pts, kind)

func hull(k: FortKit, pts: PackedVector3Array, kind := "steel") -> void:
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	cs.set_meta(&"surface_kind", kind)
	k.body.add_child(cs)

# Everything of it that never moves, into the map's batch `k`.
func build_carriage(k: FortKit) -> void:
	var art := MapArt.new(k, 1616)
	var D := -deep
	var plate := mat("plate")
	var deck := mat("deck")
	var dark := mat("dark")
	var iron := mat("iron")
	var ochre := mat("ochre")
	var conc := mat("concrete")
	var across := Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5)
	# the racer it was once meant to turn on: a ring in the pit's floor
	for i in 48:
		var a := TAU * float(i) / 48.0
		var at := Vector3(cos(a), 0.0, sin(a)) * 11.3
		if absf(at.x) > 3.2 or absf(at.z) < 9.0:
			k.box(Vector3(0.34, 0.07, 1.5), Transform3D(Basis(Vector3.UP, -a), at + Vector3(0.0, D + 0.03, 0.0)), iron, false, 0.0)
	for s: float in [-1.0, 1.0]:
		# the cheeks: what it stands on, solid from the pit to the deck
		_block(k, Vector3(3.4 * s, D, -7.0), Vector3(5.6 * s, 2.17, 5.0), plate, true, 0.08)
		_block(k, Vector3(3.2 * s, D, -7.6), Vector3(5.8 * s, D + 0.5, 5.5), conc, true, 0.05)
		for z in 7:
			var zz := -6.3 + 1.85 * float(z)
			_block(k, Vector3(5.6 * s, D + 0.5, zz - 0.09), Vector3(5.78 * s, 1.85, zz + 0.09), plate, false, 0.02)
			_block(k, Vector3(3.4 * s, D + 0.5, zz - 0.09), Vector3(3.26 * s, 1.85, zz + 0.09), plate, false, 0.02)
		for y: float in [-1.4, 0.6]:
			_block(k, Vector3(5.6 * s, y - 0.07, -6.9), Vector3(5.72 * s, y + 0.07, 4.9), plate, false, 0.0)
			for z in 24:
				k.cyl(0.035, 0.035, 0.05, Transform3D(across, Vector3(5.73 * s, y, -6.7 + 0.5 * float(z))), iron, false, 6, false)
		_block(k, Vector3(5.6 * s, -0.95, -6.9), Vector3(5.66 * s, -0.7, 4.9), ochre, false, 0.0)
		# the towers the trunnions lie in, sloped back from the deck to their tops
		var sec := [Vector2(-5.0, 2.2), Vector2(-2.6, 8.0), Vector2(2.6, 8.0), Vector2(4.6, 2.2)]       # (z, y)
		var xf := Transform3D(Basis(Vector3(0.0, 0.0, 1.0), Vector3.UP, Vector3(-1.0, 0.0, 0.0)), Vector3(4.5 * s, 0.0, 0.0))
		art.wedge(xf, sec[0], sec[1], sec[2], sec[3], 2.2, plate)
		var pts := PackedVector3Array()
		for q: Vector2 in sec:
			pts.append(Vector3(3.4 * s, q.y, q.x))
			pts.append(Vector3(5.6 * s, q.y, q.x))
		hull(k, pts)
		# webs up the tower's outside, the trunnion's cap between them
		for e: Array in [[-4.6, 2.3, -2.45, 7.8], [4.2, 2.3, 2.45, 7.8], [-1.6, 2.3, -1.0, 5.0], [1.6, 2.3, 1.0, 5.0]]:
			art.beam(Vector3(5.66 * s, e[1], e[0]), Vector3(5.66 * s, e[3], e[2]), 0.24, 0.2, plate, 0.02)
		k.cyl(1.55, 1.55, 0.3, Transform3D(across, Vector3(5.72 * s, TRUNNION.y, 0.0)), plate, false, 32)
		k.cyl(1.12, 1.12, 0.42, Transform3D(across, Vector3(5.78 * s, TRUNNION.y, 0.0)), iron, false, 28)
		k.cyl(0.3, 0.3, 0.5, Transform3D(across, Vector3(5.8 * s, TRUNNION.y, 0.0)), ochre, false, 14)
		for i in 12:
			var a := TAU * float(i) / 12.0
			k.cyl(0.085, 0.085, 0.4, Transform3D(across, Vector3(5.75 * s, TRUNNION.y + sin(a) * 1.34, cos(a) * 1.34)), iron, false, 6, false)
		_block(k, Vector3(5.6 * s, 2.5, 2.0), Vector3(5.68 * s, 4.2, 3.0), dark, false, 0.02)      # (a hatch in its foot)
		# the galleries either side, on the cheeks and out on brackets over the pit
		_block(k, Vector3(5.5 * s, 1.96, -10.9), Vector3(8.2 * s, 2.2, 12.5), deck, true, 0.02)
		for z: float in [-9.6, -6.6, -3.6, -0.6, 2.4, 5.4, 8.4, 11.4]:
			_block(k, Vector3(5.6 * s, 1.66, z - 0.1), Vector3(8.1 * s, 1.98, z + 0.1), plate, false, 0.02)
			if z > -7.2 and z < 5.2:
				art.beam(Vector3(5.65 * s, 0.1, z), Vector3(7.9 * s, 1.72, z), 0.16, 0.2, plate, 0.02)
		for z: float in [-9.6, 8.4]:                          # (past the cheeks they stand on legs)
			k.box(Vector3(0.34, deep + 1.9, 0.34), Transform3D(Basis.IDENTITY, Vector3(7.7 * s, (1.9 - deep) * 0.5, z)), plate, true, 0.03)
		k.box(Vector3(0.12, 0.3, 23.34), Transform3D(Basis.IDENTITY, Vector3(8.18 * s, 2.02, 0.8)), plate, false, 0.02)
		# the loading wings, over the magazine's doorways
		_block(k, Vector3(3.4 * s, 1.96, 5.0), Vector3(5.6 * s, 2.2, 12.5), deck, true, 0.02)
		_block(k, Vector3(3.4 * s, 1.6, 5.1), Vector3(3.62 * s, 1.98, 9.9), plate, false, 0.02)
		# their corners that run out over the ground: filled, so nobody is wedged in under them (to the floor: the magazine runs under their ends)
		_block(k, Vector3(4.9 * s, D, 11.8), Vector3(8.2 * s, 1.97, 12.5), conc)
		_block(k, Vector3(6.4 * s, D, 10.7), Vector3(8.2 * s, 1.97, 11.9), conc)
		_block(k, Vector3(7.2 * s, D, 9.9), Vector3(8.2 * s, 1.97, 10.8), conc)
		# the front landings, where the flight to the tower's top goes up from
		_block(k, Vector3(8.1 * s, 1.96, -10.9), Vector3(9.8 * s, 2.2, -8.3), deck, true, 0.02)
		_block(k, Vector3(6.9 * s, D, -10.9), Vector3(9.8 * s, 1.97, -9.7), conc)
		_block(k, Vector3(8.6 * s, D, -9.8), Vector3(9.8 * s, 1.97, -8.5), conc)
		_block(k, Vector3(8.1 * s, 1.96, -2.4), Vector3(9.8 * s, 2.2, -0.6), deck, true, 0.02)
		for z: float in [-2.2, -0.8]:
			k.box(Vector3(0.22, deep + 1.9, 0.22), Transform3D(Basis.IDENTITY, Vector3(9.6 * s, (1.9 - deep) * 0.5, z)), plate, true, 0.02)
		# the towers' tops, and the flights: pit to gallery, gallery to tower
		_block(k, Vector3(3.2 * s, 7.96, -2.7), Vector3(7.2 * s, 8.2, 2.7), deck, true, 0.02)
		_block(k, Vector3(7.1 * s, 7.96, -0.1), Vector3(9.8 * s, 8.2, 2.7), deck, true, 0.02)
		art.beam(Vector3(5.7 * s, 5.6, 1.6), Vector3(9.5 * s, 7.9, 1.6), 0.2, 0.24, plate, 0.02)
		art.beam(Vector3(5.7 * s, 6.4, -1.8), Vector3(7.0 * s, 7.9, -1.8), 0.16, 0.2, plate, 0.02)
		flight(k, Vector3(9.0 * s, D, 6.8), Vector3(9.0 * s, 2.2, -0.6), 1.6)
		prism(k, art, Vector3(9.0 * s, D + 2.95, 2.4), Vector3(9.0 * s, D - 0.05, 6.8), 1.44, D - 0.1, plate)      # (solid where a man would wedge under it)
		flight(k, Vector3(9.0 * s, 2.2, -8.4), Vector3(9.0 * s, 8.2, 0.0), 1.6)
		# the rails, left open at every way on
		for e: Array in [[8.15, -8.3, 8.15, -2.5], [8.15, -0.5, 8.15, 12.45], [9.75, -10.85, 9.75, -8.5], [9.75, -2.4, 9.75, -0.7], [9.75, -10.85, 7.1, -10.85],
				[8.15, 12.45, 3.2, 12.45], [3.45, 5.1, 3.45, 9.85], [3.3, -10.85, 0.0, -10.85]]:
			rail(k, Vector3(e[0] * s, 2.2, e[1]), Vector3(e[2] * s, 2.2, e[3]))
		for e: Array in [[9.75, 0.1, 9.75, 2.65], [9.75, 2.65, 3.3, 2.65], [3.3, -2.65, 7.15, -2.65], [7.15, -2.65, 7.15, -0.15]]:
			rail(k, Vector3(e[0] * s, 8.2, e[1]), Vector3(e[2] * s, 8.2, e[3]))
		# the front ramps, down off the bridge onto the ground
		prism(k, art, Vector3(5.2 * s, 2.2, -10.9), Vector3(5.2 * s, -0.04, -16.6), 3.6, D - 0.2, plate)
		for x: float in [3.5, 6.9]:
			rail(k, Vector3(x * s, 2.2, -10.95), Vector3(x * s, 0.45, -15.4))
		_controls(k, art, s)
	# the bridges across: under the barrel ahead, over the rail behind
	_block(k, Vector3(-5.6, 1.96, -10.9), Vector3(5.6, 2.2, -8.4), deck, true, 0.02)
	_block(k, Vector3(-5.6, 1.6, -8.75), Vector3(5.6, 1.98, -8.45), plate, false, 0.02)
	_block(k, Vector3(-5.6, 1.6, -10.85), Vector3(5.6, 1.98, -10.55), plate, false, 0.02)
	_block(k, Vector3(-3.5, 1.96, 9.9), Vector3(3.5, 2.2, 12.5), deck, true, 0.02)
	rail(k, Vector3(-3.4, 2.2, 9.95), Vector3(3.4, 2.2, 9.95))
	rail(k, Vector3(-5.5, 2.2, -8.45), Vector3(5.5, 2.2, -8.45))
	# the loading rail: a trough in line with the bore, solid to the floor where
	# a man would wedge under it
	var bs := Basis(Vector3.RIGHT, REST)
	var lo := Vector3(0.0, TRUNNION.y - 8.0 * sin(REST), 8.0 * cos(REST)) - bs.y * (R + 0.16)
	var hi := Vector3(0.0, TRUNNION.y - 17.2 * sin(REST), 17.2 * cos(REST)) - bs.y * (R + 0.16)
	for s: float in [-1.0, 1.0]:
		var o := Vector3(s * 0.95, 0.0, 0.0)
		art.beam(lo + o, hi + o, 0.26, 0.36, iron, 0.02)
		for i in 9:
			k.cyl(0.17, 0.17, 0.5, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5 - s * 0.6), lo.lerp(hi, (float(i) + 0.5) / 9.0) + Vector3(s * 0.98, 0.26, 0.0)), dark, false, 12)
	prism(k, art, Vector3(0.0, lo.y - 0.1, lo.z - 0.2), Vector3(0.0, D - 0.4, lo.z + (lo.y - D + 0.3) / tan(REST)), 3.3, D - 0.5, plate)
	_block(k, Vector3(-1.65, D, lo.z - 0.5), Vector3(1.65, lo.y - 0.2, lo.z + 0.2), plate)

# A gun layer's place: a column with a dial box and a handwheel.
func _controls(k: FortKit, art: MapArt, s: float) -> void:
	var at := Vector3(6.1 * s, 2.2, -5.9)
	k.box(Vector3(0.5, 1.05, 0.4), Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.52, 0.0)), mat("plate"), true, 0.04)
	k.box(Vector3(0.62, 0.34, 0.5), Transform3D(Basis(Vector3.RIGHT, 0.35), at + Vector3(0.0, 1.16, 0.06)), mat("dark"), false, 0.03)
	for i in 2:
		k.cyl(0.07, 0.07, 0.03, Transform3D(Basis(Vector3.RIGHT, 0.35 + PI * 0.5), at + Vector3(-0.14 + 0.28 * float(i), 1.22, 0.32)), mat("ochre"), false, 12, false)
	var c := at + Vector3(0.42 * s, 0.85, 0.0)
	for i in 12:
		var a0 := TAU * float(i) / 12.0
		var a1 := TAU * float(i + 1) / 12.0
		art.rod(c + Vector3(0.0, sin(a0), cos(a0)) * 0.34, c + Vector3(0.0, sin(a1), cos(a1)) * 0.34, 0.022, mat("iron"), -1.0, 6, false)
	for i in 3:
		var a := TAU * float(i) / 3.0
		art.rod(c, c + Vector3(0.0, sin(a), cos(a)) * 0.34, 0.016, mat("iron"), -1.0, 6, false)

# --------------------------------------------------- the cradle and tube ----

# A turned ring or solid, its section [radius, how far along] about -Z.
func _turned(k: FortKit, sec: Array, seg: int, m: Material, xf := Transform3D.IDENTITY) -> void:
	k.arrays(main._lathe(PackedVector2Array(sec), seg).surface_get_arrays(0), xf * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), m)

func _hoop(k: FortKit, y: float, r0: float, r1: float, half: float, m: Material, xf := Transform3D.IDENTITY, seg := 48) -> void:
	_turned(k, [Vector2(r0, y - half), Vector2(r1, y - half), Vector2(r1, y + half), Vector2(r0, y + half)], seg, m, xf)

# A round of the gun's own: the same casing, bands, nose and fins as a drop
# shell in the air (dropshell.gd), drawn whole into `k`. `xf` is its base, its
# nose toward -Z.
func canister(k: FortKit, xf: Transform3D, moving := false) -> void:
	var pre := "m_" if moving else ""
	var body: Array = [Vector2(0.0, 0.0), Vector2(R * 0.84, 0.0), Vector2(R * 0.93, 0.35), Vector2(R, 0.8), Vector2(R, 6.0)]
	for i in 9:
		var u := float(i + 1) / 9.0
		body.append(Vector2(R * pow(1.0 - u * u, 0.62), 6.0 + 2.8 * u))
	_turned(k, body, 28, mat(pre + "plate"), xf)
	for y: float in [0.5, 1.35, 5.5]:
		_hoop(k, y, R - 0.1, R + 0.025, 0.14, mat(pre + "ochre"), xf, 28)
	k.cyl(0.42, 0.56, 0.24, xf * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.0, 0.1)), mat(pre + "dark"), false, 16)
	for i in 4:
		var f := xf * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), PI * 0.25 + PI * 0.5 * float(i)), Vector3.ZERO)
		k.box(Vector3(0.9, 0.07, 1.1), f * Transform3D(Basis.IDENTITY, Vector3(R * 0.84 + 0.1, 0.0, -0.62)), mat(pre + "plate"), false, 0.02)
		var g := xf * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5 * float(i)), Vector3.ZERO)
		k.box(Vector3(0.05, 0.05, 4.3), g * Transform3D(Basis.IDENTITY, Vector3(R + 0.005, 0.0, -3.45)), mat(pre + "dark"), false, 0.0)      # (the petals' seams)

func _new_body(parent: Node3D) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.set_meta(&"surface_kind", "steel")
	parent.add_child(b)
	_bodies.append(b.get_rid())
	return b

func _drum(b: Node3D, r: float, h: float, at: float) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	cs.shape = c
	cs.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.0, -at))
	b.add_child(cs)

# A moving part's own batch, its pieces drawn under `n`, with nothing solid.
func _part(n: Node3D, parent: Node3D) -> FortKit:
	parent.add_child(n)
	return FortKit.new(n)

func _done(k: FortKit, n: Node3D) -> void:
	k.commit(n)
	k.body.queue_free()

func build_gun() -> void:
	var down := Basis(Vector3.RIGHT, -PI * 0.5)                  # (a cylinder's Y laid down the bore)
	var across := Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5)
	_cradle = Node3D.new()
	_cradle.position = TRUNNION
	var ck := _part(_cradle, self)
	_tube = Node3D.new()
	var k := _part(_tube, _cradle)
	var art := MapArt.new(k, 77)
	# the tube: one turned piece, its section [radius, how far ahead of the trunnion]
	_turned(k, [Vector2(1.6, -BREECH), Vector2(2.9, -BREECH), Vector2(2.9, -3.4), Vector2(2.62, -2.8), Vector2(2.62, 6.2), Vector2(2.46, 6.5), Vector2(2.46, 11.6), Vector2(2.6, 11.75),
		Vector2(2.6, 12.5), Vector2(2.36, 12.75), Vector2(2.12, 20.3), Vector2(2.46, 21.0), Vector2(2.52, 23.6), Vector2(2.38, MUZZLE), Vector2(1.85, MUZZLE), Vector2(1.6, MUZZLE - 0.5)], 56, mat("m_plate"))
	_hoop(k, 13.7, 1.61, 1.595, 9.8, _m["black"], Transform3D.IDENTITY, 40)
	k.cyl(1.6, 1.6, 0.1, Transform3D(down, Vector3(0.0, 0.0, -9.0)), _m["black"], false, 32, false)        # (the bore goes to black past it)
	for e: Array in [[7.6, 2.46, "m_dark", 0.34], [9.6, 2.46, "m_dark", 0.34], [12.12, 2.6, "m_ochre", 0.22], [14.6, 2.31, "m_dark", 0.24], [17.0, 2.23, "m_dark", 0.24], [22.3, 2.5, "m_ochre", 0.3]]:
		_hoop(k, e[0], float(e[1]) - 0.15, float(e[1]) + 0.07, e[3], mat(e[2]))
	# the breech ring: square shoulders, the bolts round its face
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.6, 3.4, 2.0), Transform3D(Basis.IDENTITY, Vector3(2.75 * s, 0.0, 4.5)), mat("m_plate"), false, 0.08)
	k.box(Vector3(3.4, 0.5, 2.0), Transform3D(Basis.IDENTITY, Vector3(0.0, -2.7, 4.5)), mat("m_plate"), false, 0.08)
	for i in 20:
		var a := TAU * float(i) / 20.0
		k.cyl(0.11, 0.11, 0.16, Transform3D(down, Vector3(cos(a) * 2.5, sin(a) * 2.5, BREECH + 0.06)), mat("m_iron"), false, 6, false)
	# cleats up the crown between two bars: the way out along it
	for i in 34:
		var y := 1.8 + 0.62 * float(i)
		k.box(Vector3(0.85, 0.05, 0.1), Transform3D(Basis.IDENTITY, Vector3(0.0, _crown(y) + 0.02, -y)), mat("m_iron"), false, 0.0)
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var y0 := 1.6 + 3.5 * float(i)
			var y1 := minf(y0 + 3.5, 22.9)
			art.beam(Vector3(0.46 * s, _crown(y0) + 0.02, -y0), Vector3(0.46 * s, _crown(y1) + 0.02, -y1), 0.07, 0.07, mat("m_iron"), 0.0)
	_done(k, _tube)
	var tb := _new_body(_tube)
	for e: Array in [[2.9, 2.3, -4.35], [2.62, 9.4, 1.5], [2.48, 6.6, 9.4], [2.28, 8.2, 16.6], [2.5, 3.2, 22.4]]:
		_drum(tb, e[0], e[1], e[2])
	# the breech's door: a stepped plug on a hinge at its left
	_door = Node3D.new()
	_door.position = Vector3(-2.35, 0.0, BREECH + 0.1)
	var dk := _part(_door, _tube)
	var hub := Transform3D(Basis(Vector3.UP, PI), Vector3(2.35, 0.0, 0.0))
	_turned(dk, [Vector2(0.0, -0.5), Vector2(1.5, -0.5), Vector2(1.5, 0.0), Vector2(2.1, 0.0), Vector2(2.1, 0.55), Vector2(1.7, 0.75), Vector2(0.0, 0.8)], 40, mat("m_plate"), hub)
	var da := MapArt.new(dk, 5)
	for i in 8:
		var a := TAU * float(i) / 8.0
		var a1 := TAU * float(i + 1) / 8.0
		var rim := Vector3(2.35 + cos(a) * 1.15, sin(a) * 1.15, 0.85)
		da.rod(Vector3(2.35, 0.0, 0.85), rim, 0.06, mat("m_iron"), -1.0, 8)
		da.rod(rim, Vector3(2.35 + cos(a1) * 1.15, sin(a1) * 1.15, 0.85), 0.07, mat("m_ochre"), -1.0, 8)
	for y: float in [-1.2, 1.2]:
		dk.box(Vector3(1.5, 0.34, 0.3), Transform3D(Basis.IDENTITY, Vector3(0.6, y, 0.45)), mat("m_plate"), false, 0.04)
	dk.cyl(0.2, 0.2, 3.2, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.3)), mat("m_iron"), false, 14)
	_done(dk, _door)
	# the cradle: hoops round the tube between the trunnions, two recoil
	# cylinders slung under it, the toothed arcs it is laid by
	var ca := MapArt.new(ck, 9)
	for y: float in [-1.9, 0.0, 1.9, 4.6]:
		_hoop(ck, y, 2.66, 2.95, 0.4, mat("m_plate"))
	for s: float in [-1.0, 1.0]:
		ck.box(Vector3(0.36, 1.7, 8.2), Transform3D(Basis.IDENTITY, Vector3(2.95 * s, -0.5, -1.4)), mat("m_plate"), false, 0.05)
		ck.cyl(1.15, 1.15, 1.2, Transform3D(across, Vector3(3.2 * s, 0.0, 0.0)), mat("m_iron"), false, 32)
		ck.cyl(0.46, 0.46, 12.6, Transform3D(down, Vector3(1.5 * s, -3.0, -4.2)), mat("m_plate"), false, 22)
		ck.cyl(0.52, 0.52, 0.5, Transform3D(down, Vector3(1.5 * s, -3.0, -10.4)), mat("m_ochre"), false, 22)
		ck.cyl(0.52, 0.52, 0.5, Transform3D(down, Vector3(1.5 * s, -3.0, 1.9)), mat("m_dark"), false, 22)
		ck.cyl(0.2, 0.2, 2.2, Transform3D(down, Vector3(1.5 * s, -3.0, 3.0)), mat("m_iron"), false, 16)
		for y: float in [-1.9, 1.9, 4.6]:
			ck.box(Vector3(0.9, 0.8, 0.5), Transform3D(Basis.IDENTITY, Vector3(1.5 * s, -2.75, -y)), mat("m_plate"), false, 0.04)
		for i in 18:
			var a := 0.2 + 0.095 * float(i)
			var r := Vector3(0.0, -cos(a), sin(a))
			ck.box(Vector3(0.22, 0.42, 0.38), Transform3D(Basis(Vector3.RIGHT, -a), Vector3(3.1 * s, 0.0, 0.0) + r * 3.75), mat("m_plate"), false, 0.02)
			ck.box(Vector3(0.2, 0.16, 0.15), Transform3D(Basis(Vector3.RIGHT, -a), Vector3(3.1 * s, 0.0, 0.0) + r * 4.02), mat("m_iron"), false, 0.02)
		for a: float in [0.25, 1.0, 1.75]:
			var r := Vector3(0.0, -cos(a), sin(a))
			ca.beam(Vector3(3.1 * s, 0.0, 0.0) + r, Vector3(3.1 * s, 0.0, 0.0) + r * 3.6, 0.16, 0.3, mat("m_plate"), 0.02)
	_done(ck, _cradle)
	# the rams that lift it, from the cheeks' feet to eyes under the cradle
	for s: float in [-1.0, 1.0]:
		var parts: Array = []
		for e: Array in [[0.34, "m_plate"], [0.2, "m_iron"]]:
			var n := Node3D.new()
			var rk := _part(n, self)
			rk.cyl(e[0], e[0], 1.0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), mat(e[1]), false, 20)
			_done(rk, n)
			parts.append(n)
		_rams.append([parts[1], Vector3(2.72 * s, -1.7, -6.4), Vector3(2.45 * s, -2.3, -5.6), parts[0]])
	# the shell on the rail
	_shell = Node3D.new()
	var sk := _part(_shell, self)
	canister(sk, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, SHELL)), true)
	_done(sk, _shell)
	_drum(_new_body(_shell), R, SHELL - 1.0, -SHELL * 0.5 - 0.4)
	_pose()

# How high the tube's crown is over the bore, `y` ahead of the trunnion.
func _crown(y: float) -> float:
	if y < 6.3:
		return 2.64
	if y < 11.6:
		return 2.48
	if y < 12.7:
		return 2.62
	if y < 20.3:
		return lerpf(2.36, 2.12, (y - 12.7) / 7.6)
	return lerpf(2.14, 2.52, clampf(y - 20.3, 0.0, 1.0))

# A soft puff its particles colour.
func _puffs(size: float, lit := false) -> QuadMesh:
	var q: QuadMesh = main._puff(Color.WHITE, Vector2.ONE * size)
	Build.props(q.material as StandardMaterial3D, {vertex_color_use_as_albedo = true, billboard_keep_scale = true})
	if lit:
		(q.material as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return q

static func _ramp(stops: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s: Array) -> float: return s[0]))
	g.colors = PackedColorArray(stops.map(func(s: Array) -> Color: return s[1]))
	return g

static func _curve(points: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 2.0
	for p: Vector2 in points:
		c.add_point(p)
	return c

# The warning lamps, the snow it blows off the ground, its breath.
func build_fx() -> void:
	for p: Vector3 in [Vector3(-5.4, 9.4, -2.5), Vector3(5.4, 9.4, -2.5), Vector3(-8.15, 3.5, 12.4), Vector3(8.15, 3.5, 12.4), Vector3(-9.75, 3.5, -10.85), Vector3(9.75, 3.5, -10.85)]:
		var lens := MeshInstance3D.new()
		var sm := SphereMesh.new()
		Build.props(sm, {radius = 0.16, height = 0.32, radial_segments = 14, rings = 7})
		lens.mesh = sm
		var m: StandardMaterial3D = (mat("glow") as StandardMaterial3D).duplicate()
		Build.props(m, {emission_energy_multiplier = 0.0, albedo_color = Color(0.25, 0.05, 0.02)})
		lens.material_override = m
		lens.position = p
		add_child(lens)
		var l := SpotLight3D.new()
		Build.props(l, {position = p, light_color = Color(1.0, 0.24, 0.08), light_energy = 0.0, spot_range = 26.0, spot_angle = 24.0, spot_angle_attenuation = 0.7,
			light_volumetric_fog_energy = 5.0, visible = false})
		add_child(l)
		_lamps.append([l, m, float(_lamps.size()) * 1.1])
	var grow := _curve([Vector2(0.0, 0.3), Vector2(1.0, 1.0)])
	_snow = CPUParticles3D.new()
	add_child(_snow)
	Build.props(_snow, {mesh = _puffs(1.0, true), amount = 260, lifetime = 2.6, one_shot = true, explosiveness = 0.95, emitting = false,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_RING, emission_ring_axis = Vector3.UP, emission_ring_height = 0.3, emission_ring_radius = 15.0, emission_ring_inner_radius = 12.8,
		position = Vector3(0.0, 0.5, 0.0), direction = Vector3.UP, spread = 80.0, initial_velocity_min = 1.0, initial_velocity_max = 5.0, radial_accel_min = 4.0, radial_accel_max = 11.0,
		gravity = Vector3(0.0, 0.4, 0.0), damping_min = 1.0, damping_max = 3.0, scale_amount_min = 2.0, scale_amount_max = 6.0, scale_amount_curve = grow,
		color_ramp = _ramp([[0.0, Color(0.78, 0.84, 0.95, 0.5)], [1.0, Color(0.7, 0.78, 0.9, 0.0)]]),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, local_coords = false})
	_smoke = CPUParticles3D.new()
	_tube.add_child(_smoke)
	Build.props(_smoke, {mesh = _puffs(1.0), amount = 40, lifetime = 5.0, emitting = false, local_coords = false,
		position = Vector3(0.0, 0.0, -MUZZLE), emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 1.3, direction = Vector3(0.0, 0.5, -1.0), spread = 20.0,
		initial_velocity_min = 0.5, initial_velocity_max = 2.2, gravity = Vector3(0.6, 0.7, 0.2), scale_amount_min = 1.6, scale_amount_max = 4.0, scale_amount_curve = grow,
		color_ramp = _ramp([[0.0, Color(0.3, 0.31, 0.34, 0.3)], [1.0, Color(0.26, 0.3, 0.36, 0.0)]]), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})

func _ready() -> void:
	_t = randf_range(FIRST.x, FIRST.y)

# ---------------------------------------------------------------- working ---

func _pose() -> void:
	_cradle.rotation.x = _elev
	_tube.position.z = _back
	for r: Array in _rams:
		var foot: Vector3 = r[1]
		var d := _cradle.transform * (r[2] as Vector3) - foot
		var bs: Basis = Main._basis_along(d)
		(r[3] as Node3D).transform = Transform3D(bs * Basis.from_scale(Vector3(1.0, 3.4, 1.0)), foot)
		(r[0] as Node3D).transform = Transform3D(bs * Basis.from_scale(Vector3(1.0, d.length(), 1.0)), foot)
	# the loading drill: the door swung, the shell run up, the next brought up
	var open := 0.0
	var s := READY
	var there := true
	if _load_t >= 0.0:
		open = smoothstep(2.6, 4.4, _load_t) - smoothstep(10.6, 12.2, _load_t)
		if _load_t < 10.4:
			s = lerpf(READY, -3.6, smoothstep(5.0, 10.2, _load_t))
		else:
			s = lerpf(READY + 11.0, READY, smoothstep(12.5, 18.5, _load_t))
		there = _load_t < 10.4 or _load_t > 12.5
	_door.rotation.y = -open * 1.9
	_shell.transform = Transform3D(Basis(Vector3.RIGHT, REST), TRUNNION - Vector3(0.0, sin(REST), -cos(REST)) * s)
	_shell.visible = there

func _physics_process(delta: float) -> void:
	if main == null or _cradle == null:
		return
	_clock += delta
	var was := _elev
	_elev = move_toward(_elev, _elev_to, LAY * delta)
	if _back > 0.0:
		_back = maxf(0.0, _back - delta * lerpf(0.25, 1.1, clampf(_back / RECOIL, 0.0, 1.0)))
	var loading := _load_t >= 0.0
	if loading:
		var t0 := _load_t
		_load_t += delta
		_cue(t0, 2.6, "em_breech", 2.0, 1.0)
		_cue(t0, 5.0, "em_ram", 2.0, 1.0)
		_cue(t0, 10.6, "em_breech", 2.0, 0.88)
		_cue(t0, 12.5, "em_ram", -2.0, 0.84)
		if _load_t > 18.6:
			_load_t = -1.0
	if was != _elev or _back > 0.0 or loading:
		_pose()
	if not _lobs.is_empty():
		_lob_tick(delta)
	elif _warn > 0.0:
		_warn -= delta
		if _warn <= 0.0:
			_fire(1.0)
			_t = randf_range(EVERY.x, EVERY.y)
	elif _load_t < 0.0 and absf(_elev - REST) < 0.01 and not Main.enemies_held() and not main._cleared and not main._ending:
		_t -= delta
		if _t <= 0.0:
			warn(WARN)
	_lamp_tick()
	if _warn > 0.0 or not _lobs.is_empty():
		# you, above ground and near it, are told so
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		if pl != null and pl.has_method("cover_warn") and _exposed(pl, 0.9) > 0.0:
			pl.call("cover_warn")

func _cue(t0: float, t: float, snd: String, db: float, pitch: float) -> void:
	if t0 < t and _load_t >= t:
		Sfx.play_3d(self, to_global(Vector3(0.0, 2.5, 5.0)), snd, db, pitch, 14.0)

func warn(secs: float) -> void:
	_warn = secs
	Sfx.play_3d(self, to_global(_horn_at), "em_horn", 6.0, 1.0, 60.0)

func _lamp_tick() -> void:
	var hot := _warn > 0.0 or not _lobs.is_empty()
	for l: Array in _lamps:
		var s := l[0] as SpotLight3D
		if not hot and not s.visible:
			continue
		s.visible = hot
		s.light_energy = 14.0
		(l[1] as StandardMaterial3D).emission_energy_multiplier = (3.0 + 2.0 * sin(_clock * 11.0 + float(l[2]))) if hot else 0.0
		s.basis = Basis(Vector3.UP, _clock * 5.2 + float(l[2])) * Basis(Vector3.RIGHT, -0.12)

# How hard it would catch someone standing there (1 beside it, 0 out of reach,
# below ground or behind something).
func _exposed(who: Node3D, chest: float) -> float:
	var at := who.global_position
	if at.y - global_position.y < SHELTER:
		return 0.0
	var d := Vector2(at.x - global_position.x, at.z - global_position.z).length()
	if d >= REACH:
		return 0.0
	var ex: Array[RID] = []
	ex.assign(_bodies)
	for b in get_tree().get_nodes_in_group("bots"):          # (a wall shelters you, a man does not)
		if b is CollisionObject3D:
			ex.append((b as CollisionObject3D).get_rid())
	if who is CollisionObject3D:
		ex.append((who as CollisionObject3D).get_rid())
	var space := get_world_3d().direct_space_state
	for from: Vector3 in [_cradle.global_transform * Vector3(0.0, 0.0, -MUZZLE - 1.0), to_global(Vector3(0.0, 10.5, 0.0))]:
		var q := PhysicsRayQueryParameters3D.create(from, at + Vector3(0.0, chest, 0.0), 1)
		q.exclude = ex
		if space.intersect_ray(q).is_empty():
			return 1.0 - d / REACH
	return 0.0

# It goes off. `k` is how hard (the reserve's lobs are lighter charges).
func _fire(k: float) -> void:
	_back = RECOIL * (1.0 if _elev < 0.8 else 0.28)
	_pose()
	if k >= 1.0:
		_load_t = 0.0
	var m := _cradle.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -MUZZLE - 0.5))
	Sfx.play_3d(self, m.origin, "em_shot", 12.0 if k >= 1.0 else 8.0, 1.0 if k >= 1.0 else 1.12, 90.0)
	_flash(m, k)
	_snow.restart()
	_snow.emitting = true
	_smoke.emitting = true
	get_tree().create_timer(6.0, false).timeout.connect(func() -> void:
		if is_instance_valid(_smoke):
			_smoke.emitting = false)
	_blast(k)
	_streak(m.origin, -m.basis.z, k >= 1.0)

func _blast(k: float) -> void:
	var at := to_global(Vector3(0.0, 3.0, -4.0))
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl != null and pl.has_method("add_shake"):
		var e := _exposed(pl, 0.9)
		var away := pl.global_position - at
		away.y = 0.0
		pl.call("add_shake", clampf(1.2 - away.length() / 60.0, 0.2, 1.0) * 0.34 * k)
		if e > 0.0:
			Main._hurt_by = "THE SIEGE GUN"                       # (RUN HISTORY)
			pl.call("take_damage", lerpf(DMG_EDGE, DMG, e) * k, at, null, true)   # (whole: you had five seconds, and a crossfire must not soak it up)
			Main._hurt_by = ""
			away = away.normalized() if away.length() > 0.2 else Vector3.BACK
			pl.call("blast_push", (away + Vector3(0.0, 0.5, 0.0)).normalized() * THROW * lerpf(0.4, 1.0, e) * k)
	var outer := Main._blast_depth
	var outer_at := Main._blast_at
	var outer_src := Main._src
	Main._blast_at = at
	Main._blast_depth = 0
	Main._src = "storm"                                        # (nobody's: no marker, no perk)
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b == main._boss_node or not b.has_method("take_damage") or bool(b.get("_dead")):
			continue
		var e := _exposed(b, 1.2)
		if e <= 0.0:
			continue
		b.call("take_damage", lerpf(DMG_MEN_EDGE, DMG_MEN, e) * k, (b as Node3D).global_position + Vector3(0.0, 1.1, 0.0))
		if is_instance_valid(b) and not bool(b.get("_dead")) and b.has_method("melee_knock"):
			var off: Vector3 = (b as Node3D).global_position - at
			off.y = 0.0
			b.call("melee_knock", off.normalized())
	Main._src = outer_src
	Main._blast_depth = outer
	Main._blast_at = outer_at

# A glowing card, additive, that always faces you.
func _card(size: Vector2, tex: Texture2D, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	q.material = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, blend_mode = BaseMaterial3D.BLEND_MODE_ADD,
		albedo_texture = tex, albedo_color = col, billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED, billboard_keep_scale = true, cull_mode = BaseMaterial3D.CULL_DISABLED, disable_fog = true})
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# The muzzle's flash: balls of fire thrown on down the bore, the light of it,
# the smoke rolled out ahead.
func _flash(m: Transform3D, k: float) -> void:
	var scene := get_tree().current_scene
	for e: Array in [[17.0, 0.16, Color(1.0, 0.92, 0.76), 1.5], [17.0, 0.18, Color(1.0, 0.86, 0.6), 5.0], [27.0, 0.42, Color(1.0, 0.5, 0.18), 7.0], [20.0, 0.6, Color(1.0, 0.36, 0.1), 14.0], [13.0, 0.75, Color(1.0, 0.3, 0.08), 21.0]]:
		var mi := _card(Vector2.ONE, Tex.billow(77, true), e[2])
		scene.add_child(mi)
		mi.global_position = m.origin - m.basis.z * float(e[3]) * k
		mi.scale = Vector3.ONE * float(e[0]) * 0.4 * k
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "scale", Vector3.ONE * float(e[0]) * k, float(e[1]))
		tw.tween_property((mi.mesh as QuadMesh).material, "albedo_color:a", 0.0, float(e[1]) * 1.6).set_delay(0.05)
		tw.chain().tween_callback(mi.queue_free)
	var l := OmniLight3D.new()
	Build.props(l, {light_color = Color(1.0, 0.66, 0.34), light_energy = 34.0 * k, omni_range = 90.0, omni_attenuation = 0.8})
	scene.add_child(l)
	l.global_position = m.origin - m.basis.z * 2.0
	var lt := l.create_tween()
	lt.tween_property(l, "light_energy", 0.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	lt.tween_callback(l.queue_free)
	var p := CPUParticles3D.new()
	scene.add_child(p)
	var mesh := _puffs(1.0)
	Build.props(p, {mesh = mesh, amount = int(170.0 * k), lifetime = 7.5, one_shot = true, explosiveness = 0.96, local_coords = false, direction = -m.basis.z, spread = 26.0,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 1.6, initial_velocity_min = 3.0, initial_velocity_max = 27.0, damping_min = 8.0, damping_max = 14.0,
		gravity = Vector3(0.5, 0.8, 0.0), scale_amount_min = 5.0, scale_amount_max = 11.0, scale_amount_curve = _curve([Vector2(0.0, 0.35), Vector2(0.2, 0.8), Vector2(1.0, 1.4)]),
		color_ramp = _ramp([[0.0, Color(1.0, 0.56, 0.24, 0.9)], [0.05, Color(0.6, 0.42, 0.32, 0.5)], [0.14, Color(0.4, 0.42, 0.48, 0.4)], [0.5, Color(0.34, 0.39, 0.48, 0.22)], [1.0, Color(0.28, 0.34, 0.45, 0.0)]]), angle_max = 360.0,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	p.global_position = m.origin
	p.emitting = true
	var gone := p.create_tween()
	gone.tween_interval(9.0)
	gone.tween_callback(p.queue_free)

# The shell going: a spark with a tail of fire, up and away over the city (a
# flash on the skyline where it comes down, its sound long after), or up out
# of sight for the reserve's.
func _streak(from: Vector3, dir: Vector3, at_city: bool) -> void:
	var n := Node3D.new()
	get_tree().current_scene.add_child(n)
	n.global_position = from
	var glow := _card(Vector2(5.0, 5.0), Fx.soft_dot(), Color(1.0, 0.62, 0.3))
	n.add_child(glow)
	var tail := CPUParticles3D.new()
	n.add_child(tail)
	Build.props(tail, {mesh = _puffs(2.4), amount = 70, lifetime = 1.8, local_coords = false, spread = 10.0, initial_velocity_min = 0.0, initial_velocity_max = 1.5, gravity = Vector3.ZERO,
		color_ramp = _ramp([[0.0, Color(1.0, 0.6, 0.25, 0.8)], [0.2, Color(0.5, 0.2, 0.1, 0.4)], [1.0, Color(0.2, 0.22, 0.27, 0.0)]]), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	var fly := 7.5 if at_city else 2.6
	var v := dir * (74.0 if at_city else 190.0)
	var fall := Vector3(0.0, -2.0 * (v.y * fly + from.y + 14.0) / (fly * fly), 0.0) if at_city else Vector3.ZERO
	var tw := n.create_tween()
	tw.tween_method(func(t: float) -> void: n.global_position = from + v * t + fall * t * t * 0.5, 0.0, fly, fly)
	tw.tween_callback(func() -> void:
		tail.emitting = false
		glow.visible = false
		if at_city:
			_landed(n.global_position))
	tw.tween_interval(2.0)
	tw.tween_callback(n.queue_free)

# Where it came down: a low glow behind the roofs, and the sound of it after.
func _landed(at: Vector3) -> void:
	var mi := _card(Vector2(130.0, 70.0), Fx.soft_dot(), Color(1.0, 0.5, 0.2, 0.0))
	get_tree().current_scene.add_child(mi)
	mi.global_position = at + Vector3(0.0, 8.0, 0.0)
	var m := (mi.mesh as QuadMesh).material
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.6, 0.08)
	tw.tween_property(m, "albedo_color:a", 0.0, 1.4)
	tw.tween_callback(func() -> void:
		Sfx.play_2d(mi, "em_far", -8.0, randf_range(0.92, 1.05))
		mi.queue_free())

# ------------------------------------------------------------ the reserve ---

# The map's own reserve: it stands up and throws `n` shells over itself. Says
# how many seconds until the first comes down.
func lob(n: int) -> float:
	_warn = 0.0
	var up := (LOB - _elev) / LAY + 0.5
	_elev_to = LOB
	_lobs.clear()
	for i in n:
		_lobs.append(up + LOB_GAP * float(i))
	Sfx.play_3d(self, to_global(_horn_at), "em_horn", 6.0, 1.12, 60.0)
	Sfx.play_3d(self, to_global(Vector3(0.0, 3.0, 0.0)), "em_ram", 4.0, 0.8, 20.0)
	return up + LOB_FLY

func _lob_tick(delta: float) -> void:
	for i in _lobs.size():
		_lobs[i] = float(_lobs[i]) - delta
	if float(_lobs[0]) <= 0.0:
		_lobs.pop_front()
		_fire(0.6)
		if _lobs.is_empty():
			_elev_to = REST
			_t = maxf(_t, randf_range(EVERY.x, EVERY.y) * 0.6)
