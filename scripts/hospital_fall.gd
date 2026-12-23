extends RefCounted
# How a part of the hospital comes down (2026-12-23, asked for: it had gone from
# a building to a cloud of loose rooms in one frame).
#
# It goes as a building does. What gives is the foot of it; everything over that
# is still whole, and comes down on it, storey after storey going flat at the
# bottom as the rest arrives (hospital.gd _let_go: `when` each room's turn is).
# It is cut into slices, a column of rooms each, the front row and what is behind
# it apart, and a slice moves all together: `at` is where it has got to, one
# transform for every room in it. They do not start together, and they lean, so
# it shears along its columns and the roof line breaks as it goes.
#
# What stands on something that is staying up does two things at once: the rooms
# at the back go down onto that, and the front comes away in a sheet, out over
# the edge and down the face of the building to the plaza.
#
# Each kind of building has its own way (`WAYS`). All of it is worked out from
# the time alone, so hospital_risen.gd can run it backward.

const SAG := 0.24              # how far it has settled before it goes
const PRE := 0.5               # (s) ...and how long that is, to `at`: under 0 it is still in the tell
const REACH := 5.4             # how far out over the tiles what comes off the front lands

# g: how fast it sinks. lag: from one column going to the next. lean: how far
# over it goes, sideways (toward whichever side is open) and out, to its height.
# roll: each column by itself. bulge: how far its front is pushed out. mode: which
# column goes first (0 the one it leans to, 1 the middle, and the ends fold in on
# that; 2 the front, and it kneels).
const WAYS := {
	"tower": {"g": 8.8, "lag": 0.13, "lean": Vector2(0.13, 0.035), "roll": 0.05, "bulge": 0.9, "mode": 0},
	"west": {"g": 8.2, "lag": 0.25, "lean": Vector2(0.17, 0.05), "roll": 0.07, "bulge": 1.2, "mode": 0},
	"east": {"g": 8.2, "lag": 0.25, "lean": Vector2(0.17, 0.05), "roll": 0.07, "bulge": 1.2, "mode": 0},
	"link": {"g": 7.4, "lag": 0.30, "lean": Vector2(0.20, 0.08), "roll": 0.15, "bulge": 0.8, "mode": 1},
	"small": {"g": 6.4, "lag": 0.09, "lean": Vector2(0.46, 0.05), "roll": 0.03, "bulge": 0.7, "mode": 0},
	"lobby": {"g": 6.2, "lag": 0.05, "lean": Vector2(0.10, 0.34), "roll": 0.04, "bulge": 1.4, "mode": 2},
}

class Slice:
	var lag := 0.0
	var g := 8.0
	var lean := Vector2.ZERO
	var roll := 0.0
	var pitch := 0.0
	var out := 0.0
	var pivot: Vector3
	var t := INF               # (what `xf` was worked out for)
	var xf: Transform3D

var base: Transform3D
var inv: Transform3D
var slices: Array[Slice] = []  # two to a column: its front, and what is behind it
var first := 0                 # the slice that goes first
var over := 0.0                # when the last of it is down
var now := 0.0                 # how far it has got

# `cols` columns from x.x to x.y, standing at `foot`. `side`: which way is open
# (-1, 1, or 0 neither). `peels`: it stands on what is staying, and loses its front.
func set_up(skin: String, at_base: Transform3D, x: Vector2, cols: int, foot: float, side: float, peels: bool, quick: float) -> void:
	base = at_base
	inv = base.affine_inverse()
	var w: Dictionary = WAYS[skin]
	var mode: int = w["mode"]
	var lead := cols - 1 if side > 0.0 else 0 if side < 0.0 else randi() % cols
	var over_x := side if side != 0.0 else randf_range(-0.25, 0.25)
	var much := randf_range(0.8, 1.2)
	var tips := randf_range(0.16, 0.30) if randf() < 0.65 else randf_range(-0.10, -0.05)     # (over it goes, or its foot kicks out and it slides)
	for c in cols:
		var mid := x.x + (c + 0.5) * (x.y - x.x) / cols
		var from_mid := (c + 0.5) / cols * 2.0 - 1.0
		for k in 2:
			var s := Slice.new()
			s.g = float(w["g"]) * quick * quick * randf_range(0.97, 1.03)
			s.pivot = Vector3(mid, foot, 0.0)
			var n := absf(c - lead)
			s.lean = Vector2(over_x * w["lean"].x, w["lean"].y) * much
			s.roll = -over_x * float(w["roll"]) * randf_range(0.5, 1.5)
			if mode == 1:
				n = absf(from_mid) * 0.5 * cols - 0.5
				s.lean.x = -from_mid * w["lean"].x * much
				s.roll = from_mid * float(w["roll"])
			s.lag = float(w["lag"]) * n + randf_range(0.0, 0.05)
			if mode == 2 and k == 1:
				s.lag += 0.42
			if k == 0:
				s.out = w["bulge"]
				s.pitch = 0.05
				if peels:
					s.out = 4.5
					s.pitch = tips
					s.lean = Vector2(s.lean.x * 0.5, 0.0)
					s.lag *= 0.7
			elif peels:
				s.lean *= 0.5
			s.lag /= quick
			slices.append(s)
	for i in slices.size():
		if slices[i].lag < slices[first].lag:
			first = i

# How far a slice has sunk `c` seconds after it went: each storey holds a
# moment, and gives.
static func _sunk(g: float, c: float) -> float:
	var n := 0.5 * g * c * c
	return n - 0.3 * sin(n * PI * 0.5)

func at(i: int, t: float) -> Transform3D:
	var s := slices[i]
	if s.t == t:
		return s.xf
	s.t = t
	var p := clampf(1.0 + t / PRE, 0.0, 1.0)
	p *= p
	var c := maxf(t - s.lag, 0.0)
	var e := 0.07 * p + 0.93 * c * c / (c * c + 0.9)
	var b := Basis(Vector3.BACK, s.roll * e) * Basis(Vector3.RIGHT, s.pitch * e) * Basis(Vector3.RIGHT, Vector3(s.lean.x * e, 1.0, s.lean.y * e), Vector3.BACK)
	var down := Vector3(0.0, _sunk(s.g, c) + SAG * p, 0.0)
	s.xf = base * Transform3D(b, s.pivot + Vector3(0.0, 0.0, s.out * smoothstep(0.0, 0.95, c)) - b * (s.pivot + down)) * inv
	return s.xf

# When what was `h` over the floor it is coming down on gets to it.
func when(i: int, h: float) -> float:
	return slices[i].lag + sqrt(2.0 * maxf(h, 0.0) / slices[i].g)

func speed(i: int, t: float) -> float:
	return slices[i].g * maxf(t - slices[i].lag, 0.0)
