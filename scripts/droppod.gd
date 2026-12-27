extends Node3D
# The drop pod: the shop, as a steel room fired down out of orbit.
#
# When a map is cleared one comes down at one of the map's landing sites,
# trailing fire, and slams in; its hatch drops open into a ramp. Walk in and
# the hatch swings shut behind you; the pod shakes as it lifts, its lights cut,
# and in the dark the map is let go and the pod is all there is (the shop scene
# is this same room, in orbit). Pick your one thing, hit the hatch control, and
# it falls again: the lights cut through re-entry while the next map loads
# round it, come back as it touches down, and the hatch opens onto the next
# fight. Step out and it seals and leaves: up into the sky on its thrusters,
# through the hole it broke in the roof if it came down under one.
#
# Local frame: the floor's middle at the origin, the hatch in the -Z face.
# main.gd drives it: build(), then drop() / orbit() / arrive(); it calls back
# main._pod_sealed() and main._pod_dropped() for the scene changes, and holds
# the player's place in the pod across them (carry()).

const FortKit = preload("res://scripts/fortkit.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Tex = preload("res://scripts/tex.gd")
const Hud = preload("res://scripts/hud.gd")
const Build = preload("res://scripts/build.gd")
const Fx = preload("res://scripts/fx.gd")

const A := 3.6           # inside: flat wall to the middle
const T := 0.35          # wall thickness
const DECK := 0.3        # the floor deck's top
const ROOM_H := 3.9      # deck to ceiling
const DOOR_W := 2.2
const DOOR_H := 3.0
const DOOR_OPEN := -95.6 # degrees the hatch swings out, to lie as a ramp on the ground
const FALL_H := 460.0    # how high a drop starts
const FALL_T := 3.4      # ...and how long it takes

enum { IDLE, FALLING, LANDED, SEALING, ORBIT, DESCENDING, ARRIVED, DEPARTING }
var state := IDLE
var main: Node
var site := Transform3D.IDENTITY     # where it comes to rest
var roofed := false                  # a ceiling over the site: it came in through the roof, and leaves through the hole
var _t := 0.0                        # time in the current state
var _door := 0.0                     # 0 shut .. 1 open
var _door_to := 0.0
var _open_deg := DOOR_OPEN          # how far this hatch swings: down to the ground where its tip will rest
var _door_pivot: Node3D
var _door_body: AnimatableBody3D
var _lamp: OmniLight3D               # the cabin light
var _alarm: OmniLight3D              # red, for launch and re-entry
var _ring: StandardMaterial3D        # the ceiling ring's glow (this pod's own)
var _beacon: OmniLight3D
var _beacon_mat: StandardMaterial3D
var _flood: OmniLight3D              # amber over the hatch, on while it is open
var _hot: StandardMaterial3D          # the heat shield's glow, this pod's own
var _screen: Label3D
var _fall_snd: AudioStreamPlayer3D
var _trail: GPUParticles3D
var _flame: GPUParticles3D
var _glow: OmniLight3D
var _veil: ColorRect                 # the dark while the lights are out
var _player: Node3D
var _out_t := 0.0
var _watch_sill := false
var _rise_v := 0.0
var _left := false
var _broke := false                  # the roof over a roofed site has been broken through
var _faced := false                  # on arrival, turned (if it had to be) to open onto clear ground
var _crushed := false
# (A reserve's men came down in a copy of this pod from 2026-11-29 to
# 2026-12-07; they have their own now, dropshell.gd.)

static var _mats := {}

# ------------------------------------------------------------------ build ----

static func _surface(t: Dictionary, tint: Color, metallic: float, uv: float) -> StandardMaterial3D:
	var m := Build.mat({
		albedo_texture = t["albedo"], albedo_color = tint, roughness = 1.0, roughness_texture = t["rough"],
		roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED, metallic = metallic,
		normal_enabled = true, normal_texture = t["normal"],
		uv1_triplanar = true,   # in the pod's own space: the plating
		uv1_world_triplanar = false,   # stays put on the hull as it moves
		uv1_scale = Vector3(uv, uv, uv),
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
	})
	return m

static func _flat(c: Color, rough: float, metallic := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := Build.mat({albedo_color = c, roughness = rough, metallic = metallic})
	if glow > 0.0:
		Build.props(m, {emission_enabled = true, emission = c, emission_energy_multiplier = glow})
	return m

# The pod's materials, made once a session (the shop and every drop share them,
# so changing scene never stalls on a texture).
static func _m(key: String) -> StandardMaterial3D:
	if _mats.is_empty():
		var steel := Tex.gunmetal(305)
		_mats["hull"] = _surface(steel, Color(0.52, 0.53, 0.53), 0.5, 0.9)
		_mats["stencil"] = Build.mat({
			albedo_texture = preload("res://scripts/jubilee.gd").stamp(),
			albedo_color = Color(0.18, 0.19, 0.20, 0.72), roughness = 0.81,
			transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
			texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
		})
		_mats["rack"] = _surface(steel, Color(0.28, 0.29, 0.30), 0.45, 1.2)
		_mats["kit"] = _flat(Color(0.82, 0.83, 0.81), 0.68)
		_mats["medkit"] = _flat(Color(0.86, 0.16, 0.12), 0.55, 0.0, 0.45)
		_mats["upgrade"] = _flat(Color(0.46, 0.78, 0.87), 0.45, 0.0, 0.8)
		_mats["weapon"] = _flat(Color(0.92, 0.85, 0.66), 0.45, 0.0, 0.8)
		_mats["wupgrade"] = _flat(Color(0.42, 0.85, 0.55), 0.45, 0.0, 0.8)
		_mats["scorch"] = _surface(Tex.plate(907), Color(0.11, 0.095, 0.085), 0.4, 0.55)
		_mats["panel"] = _surface(Tex.panels(911, Color(0.46, 0.47, 0.49), 4, 3, 0.35), Color(1, 1, 1), 0.3, 0.6)
		_mats["deck"] = _surface(Tex.ribbed(913, Color(0.2, 0.2, 0.22), 18, Color(0.3, 0.2, 0.1), 0.3), Color(1, 1, 1), 0.6, 0.9)
		_mats["dark"] = _flat(Color(0.05, 0.05, 0.06), 0.6, 0.5)
		_mats["rubber"] = _flat(Color(0.08, 0.08, 0.08), 0.9)
		_mats["hazard"] = _flat(Color(0.86, 0.62, 0.08), 0.5, 0.2)
		_mats["black"] = _flat(Color(0.03, 0.03, 0.03), 0.6)
		_mats["amber"] = _flat(Color(1.0, 0.58, 0.18), 0.4, 0.0, 3.0)
		_mats["screen"] = _flat(Color(0.05, 0.16, 0.22), 0.3, 0.0, 1.2)
		_mats["strap"] = _flat(Color(0.32, 0.12, 0.08), 0.8)
	return _mats[key]

static func _stencil(parent: Node3D, at: Vector3, width: float, outside: bool) -> void:
	var mark := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * width
	quad.material = _m("stencil")
	mark.mesh = quad
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.rotation.y = PI if outside else 0.0
	mark.position = at
	parent.add_child(mark)

# A box in the pod's frame turned to face along `ang` (radians round from -Z),
# at distance `r` out from the middle, `off` along the face, `y` up.
static func _face_xf(ang: float, r: float, off: float, y: float) -> Transform3D:
	var n := Vector3(sin(ang), 0.0, -cos(ang))
	var tg := Vector3(cos(ang), 0.0, sin(ang))
	return Transform3D(Basis(Vector3.UP, PI - ang), n * r + tg * off + Vector3(0.0, y, 0.0))

# Where rack i (0..4, the picks: two walls each side and the front corner
# right of the hatch; and 5, the medkits, in the front corner left of it) stands:
# the wall it hangs on, as the pod-frame transform of its middle (local -Z facing
# into the cabin). (The fifth pick, 2026-12-09, took the corner the hatch
# control and pipes had: they moved to the doorway's side and the corner's edges.)
const RACK_WALLS := [2, 3, 5, 6, 1, 7]
static func rack_xf(i: int) -> Transform3D:
	var k: int = RACK_WALLS[i]
	return _face_xf(PI / 4.0 * float(k), A - 0.05, 0.0, DECK)

# Where you stand to take from rack i, in the pod's frame.
static func rack_stand(i: int) -> Vector3:
	var k: int = RACK_WALLS[i]
	var ang := PI / 4.0 * float(k)
	return Vector3(sin(ang), 0.0, -cos(ang)) * (A - 1.15) + Vector3(0.0, DECK, 0.0)

# Stock is only present in orbit. The rack face and shelf stay in the pod.
func stock_shelf(fk: FortKit, kind: String, kits: int) -> void:
	fk.box(Vector3(0.21, 0.025, 0.008), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.96, -0.533)), _m(kind), false, 0.0)
	if kind == "medkit":
		for j in kits:
			var x := (float(j) - float(kits - 1) * 0.5) * 0.38
			fk.box(Vector3(0.32, 0.24, 0.32), Transform3D(Basis.IDENTITY, Vector3(x, 1.11, -0.3)), _m("kit"), false, 0.018)
			fk.box(Vector3(0.15, 0.05, 0.01), Transform3D(Basis.IDENTITY, Vector3(x, 1.11, -0.463)), _m("medkit"), false, 0.0)
			fk.box(Vector3(0.05, 0.15, 0.012), Transform3D(Basis.IDENTITY, Vector3(x, 1.11, -0.463)), _m("medkit"), false, 0.0)
		return
	# Plain lidded cases, resting on the shelf. Only the pilot light is coloured.
	var w := 0.9 if kind == "weapon" else (0.7 if kind == "wupgrade" else 0.46)
	fk.box(Vector3(w, 0.24, 0.34), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.11, -0.3)), _m("hull"), false, 0.018)
	fk.box(Vector3(w + 0.012, 0.06, 0.35), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.26, -0.3)), _m("hull"), false, 0.01)
	fk.box(Vector3(0.07, 0.08, 0.02), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.22, -0.48)), _m("dark"), false, 0.004)

func build() -> void:
	var fk := FortKit.new(self)
	Surfaces.tag(fk.body, "steel")
	# the heat shield and the scorched band round the foot: this pod's own, so
	# they can glow white-hot coming down and cool off once it is down
	_hot = (_m("scorch") as StandardMaterial3D).duplicate()
	_hot.emission_enabled = true
	_hot.emission = Color(1.0, 0.42, 0.12)
	_hot.emission_energy_multiplier = 0.0
	var circ := (A + T) / cos(PI / 8.0)
	var oct := Basis(Vector3.UP, PI / 8.0)       # an 8-sided cylinder, flats to the faces
	var wall_h := DECK + ROOM_H + 0.3
	var fw := 2.0 * (A + T) * tan(PI / 8.0) + 0.04
	# floor, ceiling, the eight walls (a hatchway in the front one)
	fk.cyl(circ, circ, DECK, Transform3D(oct, Vector3(0.0, DECK * 0.5, 0.0)), _hot, true, 8)
	fk.cyl(A / cos(PI / 8.0), A / cos(PI / 8.0), 0.03, Transform3D(oct, Vector3(0.0, DECK + 0.015, 0.0)), _m("deck"), false, 8)
	fk.cyl(circ, circ, 0.3, Transform3D(oct, Vector3(0.0, DECK + ROOM_H + 0.15, 0.0)), _m("hull"), true, 8)
	for k in 8:
		var ang := PI / 4.0 * float(k)
		if k == 0:
			var side := (fw - DOOR_W) * 0.5
			for sx in [-1.0, 1.0]:
				fk.box(Vector3(side, wall_h, T), _face_xf(ang, A + T * 0.5, sx * (DOOR_W * 0.5 + side * 0.5), wall_h * 0.5), _m("hull"))
			var lt := wall_h - DECK - DOOR_H
			fk.box(Vector3(DOOR_W + 0.02, lt, T), _face_xf(ang, A + T * 0.5, 0.0, DECK + DOOR_H + lt * 0.5), _m("hull"))
		else:
			fk.box(Vector3(fw, wall_h, T), _face_xf(ang, A + T * 0.5, 0.0, wall_h * 0.5), _m("hull"))
			# outside: a scorched band round the foot, a rib up each corner
			fk.box(Vector3(fw - 0.1, 1.1, 0.08), _face_xf(ang, A + T + 0.04, 0.0, 0.55), _hot, false)
			fk.box(Vector3(fw - 0.9, 0.07, 0.05), _face_xf(ang, A + T + 0.03, 0.0, wall_h - 0.3), _m("amber"), false, 0.0)   # a running light round the top
		var ca := ang + PI / 8.0
		fk.box(Vector3(0.28, wall_h + 0.2, 0.3), Transform3D(Basis(Vector3.UP, PI - ca), Vector3(sin(ca), 0.0, -cos(ca)) * (circ - 0.02) + Vector3(0.0, wall_h * 0.5, 0.0)), _m("dark"), false)
		# Inside, the original steel liner on every wall except the hatch.
		if k != 0:
			fk.box(Vector3(fw - 0.5, ROOM_H - 0.5, 0.05), _face_xf(ang, A - 0.02, 0.0, DECK + ROOM_H * 0.5), _m("panel"), false, 0.01)
	# Same empty steel racks at pickup, in orbit and at touchdown. Only the
	# stock and its labels belong to the shop. Keep the walkway clear.
	for i in RACK_WALLS.size():
		var rx := rack_xf(i)
		fk.box(Vector3(1.5, 2.5, 0.08), rx.translated_local(Vector3(0.0, 1.45, -0.04)), _m("rack"), false, 0.012)
		fk.box(Vector3(1.22, 0.06, 0.46), rx.translated_local(Vector3(0.0, 0.96, -0.30)), _m("rack"), false, 0.008)
		for x: float in [-0.49, 0.49]:
			fk.box(Vector3(0.04, 0.39, 0.04), rx * Transform3D(Basis(Vector3.RIGHT, -PI/4.0), Vector3(x, 0.79, -0.21)), _m("rack"), false)
	# the roof: a stepped octagonal crown, a beacon on it, vents round it
	fk.cyl(circ, circ * 0.62, 1.3, Transform3D(oct, Vector3(0.0, wall_h + 0.65, 0.0)), _m("hull"), false, 8)
	fk.cyl(circ * 0.4, circ * 0.32, 0.5, Transform3D(oct, Vector3(0.0, wall_h + 1.55, 0.0)), _m("dark"), false, 8)
	for k in 4:
		var va := PI / 4.0 + PI / 2.0 * float(k)
		var vp := Vector3(sin(va), 0.0, -cos(va)) * circ * 0.72 + Vector3(0.0, wall_h + 0.9, 0.0)
		fk.cyl(0.32, 0.22, 0.5, Transform3D(Basis(Vector3.UP, va), vp), _m("black"), false, 10)
	# four landing legs on the diagonals
	for k in [1, 3, 5, 7]:
		var la := PI / 4.0 * float(k)
		var n := Vector3(sin(la), 0.0, -cos(la))
		var top := n * (A + T) + Vector3(0.0, 2.1, 0.0)
		var foot := n * (A + T + 1.5) + Vector3(0.0, 0.16, 0.0)
		var d := foot - top
		var lb := Basis(Quaternion(Vector3.UP, d.normalized()))
		fk.box(Vector3(0.26, d.length(), 0.26), Transform3D(lb, (top + foot) * 0.5), _m("dark"), false)
		fk.cyl(0.55, 0.62, 0.16, Transform3D(Basis.IDENTITY, foot - Vector3(0.0, 0.08, 0.0)), _m("dark"), false, 12)
	# hazard stripes round the hatchway, outside
	var fz := -(A + T) - 0.03
	for i in 11:
		var x := -1.35 + 0.27 * float(i)
		fk.box(Vector3(0.14, 0.22, 0.04), Transform3D(Basis(Vector3.FORWARD, 0.6), Vector3(x, DECK + DOOR_H + 0.18, fz)), _m("hazard" if i % 2 == 0 else "black"), false, 0.0)
	# inside: jump seats on the back wall, a screen over them
	var bk := PI
	fk.box(Vector3(2.4, 0.12, 0.6), _face_xf(bk, A - 0.35, 0.0, DECK + 0.48), _m("rubber"), true)
	for sx in [-0.8, 0.0, 0.8]:
		fk.box(Vector3(0.62, 1.1, 0.08), _face_xf(bk, A - 0.08, sx, DECK + 1.15), _m("rubber"), false, 0.01)
		fk.box(Vector3(0.08, 1.0, 0.05), _face_xf(bk, A - 0.13, sx - 0.18, DECK + 1.1), _m("strap"), false, 0.0)
		fk.box(Vector3(0.08, 1.0, 0.05), _face_xf(bk, A - 0.13, sx + 0.18, DECK + 1.1), _m("strap"), false, 0.0)
	fk.box(Vector3(2.2, 0.9, 0.06), _face_xf(bk, A - 0.06, 0.0, DECK + 2.75), _m("screen"), false, 0.0)
	# the front corners: pipes, a hatch control beside the door
	for k in [1, 7]:
		var pa := PI / 4.0 * float(k)
		for po in ([-1.2, 1.08, 1.25] if k == 1 else [-1.25, -1.08, 1.2]):   # (out to the edges: a rack hangs between)
			fk.cyl(0.06, 0.06, ROOM_H, Transform3D(Basis.IDENTITY, _face_xf(pa, A - 0.12, po, DECK + ROOM_H * 0.5).origin), _m("dark"), false, 8)
	var dside := (fw - DOOR_W) * 0.5                                                   # (the hatch control, on the doorway's right side)
	fk.box(Vector3(0.36, 0.6, 0.1), _face_xf(0.0, A - 0.06, DOOR_W * 0.5 + dside * 0.5, DECK + 1.35), _m("dark"), false, 0.02)
	fk.box(Vector3(0.22, 0.14, 0.04), _face_xf(0.0, A - 0.12, DOOR_W * 0.5 + dside * 0.5, DECK + 1.5), _m("amber"), false, 0.0)
	fk.commit(self)
	# the ceiling ring, its own glow so this pod can turn it red
	_ring = _flat(Color(0.82, 0.88, 1.0), 0.3, 0.0, 2.2)
	var rk := FortKit.new(self)
	for k in 8:
		var ra := PI / 4.0 * float(k)
		var rlen := 2.0 * 2.3 * tan(PI / 8.0) + 0.02
		rk.box(Vector3(rlen, 0.06, 0.12), _face_xf(ra, 2.3, 0.0, DECK + ROOM_H - 0.04), _ring, false, 0.0)
	rk.commit(self)
	rk.body.queue_free()
	# the hatch: a slab on a hinge along the foot of the doorway, outside face
	_door_pivot = Node3D.new()
	_door_pivot.position = Vector3(0.0, DECK, -(A + T))
	add_child(_door_pivot)
	_door_body = AnimatableBody3D.new()
	Surfaces.tag(_door_body, "steel")
	_door_body.sync_to_physics = false
	_door_pivot.add_child(_door_body)
	var dcs := CollisionShape3D.new()
	var dbs := BoxShape3D.new()
	dbs.size = Vector3(DOOR_W - 0.04, DOOR_H, T - 0.04)
	dcs.shape = dbs
	dcs.position = Vector3(0.0, DOOR_H * 0.5, T * 0.5)
	_door_body.add_child(dcs)
	var dk := FortKit.new(_door_body)
	dk.box(Vector3(DOOR_W - 0.06, DOOR_H - 0.04, T - 0.06), Transform3D(Basis.IDENTITY, Vector3(0.0, DOOR_H * 0.5, T * 0.5)), _m("hull"), false)
	for i in 5:
		dk.box(Vector3(DOOR_W - 0.4, 0.1, 0.06), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.4 + 0.55 * float(i), 0.02)), _m("dark"), false, 0.02)   # treads, for when it is a ramp
	dk.box(Vector3(DOOR_W - 0.3, 0.12, 0.04), Transform3D(Basis.IDENTITY, Vector3(0.0, DOOR_H - 0.25, T - 0.01)), _m("amber"), false, 0.0)
	dk.commit(_door_body)
	dk.body.queue_free()
	# The cabin stencil goes down with the ramp. The outer one stays on the lintel.
	_stencil(_door_body, Vector3(0, 1.93, T - 0.027), 0.43, false)
	_stencil(self, Vector3(0, wall_h - 0.46, -A - T - 0.005), 0.53, true)
	# light: the cabin, the alarm, the beacon, the flood over the hatch
	_lamp = OmniLight3D.new()
	Build.props(_lamp, {
		light_color = Color(0.86, 0.91, 1.0), light_energy = 1.9, omni_range = 8.5,
		position = Vector3(0.0, DECK + ROOM_H - 0.5, 0.0),
	})
	add_child(_lamp)
	_alarm = OmniLight3D.new()
	Build.props(_alarm, {
		light_color = Color(1.0, 0.16, 0.08), light_energy = 0.0, omni_range = 9.0,
		position = Vector3(0.0, DECK + ROOM_H - 0.6, 0.6),
	})
	add_child(_alarm)
	_beacon_mat = _flat(Color(1.0, 0.12, 0.06), 0.4, 0.0, 4.0)
	var bm := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.3, 0.3, 0.3)
	bb.material = _beacon_mat
	bm.mesh = bb
	bm.position = Vector3(0.0, wall_h + 1.95, 0.0)
	add_child(bm)
	_beacon = OmniLight3D.new()
	Build.props(_beacon, {
		light_color = Color(1.0, 0.2, 0.08), omni_range = 14.0, light_energy = 0.0,
		position = bm.position + Vector3(0.0, 0.4, 0.0),
	})
	add_child(_beacon)
	_flood = OmniLight3D.new()
	Build.props(_flood, {
		light_color = Color(1.0, 0.7, 0.36), omni_range = 7.0, light_energy = 0.0,
		position = Vector3(0.0, DECK + DOOR_H + 0.4, -(A + T) - 0.7),
	})
	add_child(_flood)
	# the cabin's own light probe: inside it looks the same in every map
	var probe := ReflectionProbe.new()
	Build.props(probe, {
		size = Vector3(2.0 * A, ROOM_H, 2.0 * A), position = Vector3(0.0, DECK + ROOM_H * 0.5, 0.0),
		interior = true, intensity = 0.4, ambient_mode = ReflectionProbe.AMBIENT_COLOR,
		ambient_color = Color(0.4, 0.42, 0.46), ambient_color_energy = 0.9,
	})
	add_child(probe)
	# the screen over the seats, and the name on the hull
	_screen = Label3D.new()
	Build.props(_screen, {
		font = Hud.display(3), font_size = 46, pixel_size = 0.0055, modulate = Color(0.55, 0.9, 1.0),
		outline_size = 0,
		transform = _face_xf(bk, A - 0.1, 0.0, DECK + 2.75) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO),
	})
	add_child(_screen)
	var name_tag := Label3D.new()
	Build.props(name_tag, {
		font = Hud.display(8), text = "DP-07", font_size = 120, pixel_size = 0.006,
		modulate = Color(0.86, 0.62, 0.08), outline_size = 0,
		transform = _face_xf(PI / 4.0 * 2.0, A + T + 0.02, 0.0, 2.6) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO),
	})
	add_child(name_tag)
	# the rain stops on the hull: nothing falls inside the cabin
	var rc := GPUParticlesCollisionBox3D.new()
	rc.size = Vector3(2.0 * (A + T) + 0.6, wall_h + 2.2, 2.0 * (A + T) + 0.6)
	rc.position = Vector3(0.0, rc.size.y * 0.5, 0.0)
	add_child(rc)
	_set_screen("DP-07  RESUPPLY")
	_set_door(0.0)

func _set_screen(s: String) -> void:
	if _screen != null:
		_screen.text = s

func _set_door(v: float) -> void:
	_door = v
	var e := v * v * (3.0 - 2.0 * v)
	_door_pivot.rotation.x = deg_to_rad(_open_deg) * e
	_flood.light_energy = 2.2 * v

# The player's place in the pod: its transform in the pod's frame, and where
# the camera is pitched. Carried by main across a scene change.
func carry() -> Dictionary:
	var p := _get_player()
	if p == null:
		return {}
	var cam: Camera3D = p.get("_cam")
	return {"xf": global_transform.affine_inverse() * p.global_transform, "pitch": cam.rotation.x if cam != null else 0.0}

# Put the player back where they stood in the pod (or, with no place carried,
# at the back of the cabin facing the hatch).
func place_player(p: Node3D, c: Dictionary) -> void:
	var local := Transform3D(Basis.IDENTITY, Vector3(0.0, DECK + 0.05, 1.4))
	var pitch := 0.0
	if not c.is_empty():
		local = c["xf"]
		pitch = float(c["pitch"])
	var xf := global_transform * local
	p.global_position = xf.origin + Vector3(0.0, 0.02, 0.0)
	p.rotation = Vector3(0.0, xf.basis.get_euler().y, 0.0)
	var cam: Camera3D = p.get("_cam")
	if cam != null:
		cam.rotation.x = pitch

func _get_player() -> Node3D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player

# Where the player is in the pod's frame: inside the cabin (and how far from
# the hatch), or out.
func _player_local() -> Vector3:
	var p := _get_player()
	if p == null:
		return Vector3(1e6, 0.0, 1e6)
	return global_transform.affine_inverse() * p.global_position

func _inside_deep() -> bool:
	var l := _player_local()
	return Vector2(l.x, l.z).length() < A - 0.3 and l.z > -A + 1.5 and l.y > -0.5 and l.y < DECK + ROOM_H

func _outside() -> bool:
	var l := _player_local()
	return Vector2(l.x, l.z).length() > A + T + 1.2

# ------------------------------------------------------------ sequences ----

# Fall out of the sky onto `at` (a transform on the ground), roofed or not.
func drop(at: Transform3D, has_roof: bool) -> void:
	site = at
	roofed = has_roof
	global_transform = Transform3D(site.basis, site.origin + Vector3.UP * FALL_H)
	state = FALLING
	_t = 0.0
	_fall_snd = AudioStreamPlayer3D.new()
	Build.props(_fall_snd, {
		stream = Sfx._stream("pod_fall"), unit_size = 70.0, max_distance = 1200.0, volume_db = 4.0,
	})
	add_child(_fall_snd)
	_fall_snd.play()
	_trail = _fire_trail()
	_glow = OmniLight3D.new()
	Build.props(_glow, {
		light_color = Color(1.0, 0.55, 0.22), omni_range = 40.0, light_energy = 7.0,
		position = Vector3(0.0, -1.0, 0.0),
	})
	add_child(_glow)
	_lamp.light_energy = 0.0
	_set_screen("DP-07  INBOUND")

# In the shop: the pod in orbit, the lights coming back on after the climb.
func orbit() -> void:
	state = ORBIT
	_t = 0.0
	_veil_on(1.0)
	_set_screen("DP-07  IN ORBIT")

# In a new map: it has just touched down round you in the dark.
var quiet_landing := false   # set by main for a run's first touchdown: down without the thud through the hull

func arrive() -> void:
	state = ARRIVED
	_t = 0.0
	_veil_on(1.0)
	_alarm.light_energy = 1.4
	_ring.emission = Color(1.0, 0.3, 0.12)
	_set_screen("DP-07  TOUCHDOWN")
	if main != null:
		main.call("hold_enemies", 20000)    # until the hatch opens (a long failsafe: the open sets the real end)

# Touchdown, in the dark: if the hatch would open onto a wall or a drop (the
# maps change from run to run), the pod, and you in it, is turned an eighth at
# a time to the nearest heading that opens onto clear ground. An eighth turn
# of an octagon covers the same floor, so the hull fits wherever it fit; with
# the cabin black and the hatch shut, nothing gives the turn away.
func _face_clear() -> void:
	var yaw0 := site.basis.get_euler().y
	var clear: Array[float] = []
	var top := 0.0
	for i in 8:
		clear.append(float(main.call("_pod_exit_clear", site.origin, yaw0 + float(i) * TAU / 8.0, 6.0, self)))
		top = maxf(top, clear[i])
	var want := minf(top, 5.0) - 0.01
	if clear[0] >= want:
		return
	var best := 0
	var off := 99
	for i in 8:
		var k := mini(i, 8 - i)
		if clear[i] >= want and k < off:
			off = k
			best = i
	var c := carry()
	site = Transform3D(Basis(Vector3.UP, yaw0 + float(best) * TAU / 8.0), site.origin)
	global_transform = site
	var p := _get_player()
	if p != null and not c.is_empty():
		place_player(p, c)

# Called by main when the player works the hatch control in orbit.
func deploy() -> void:
	if state != ORBIT:
		return
	state = DESCENDING
	_t = 0.0
	_set_screen("DP-07  RE-ENTRY")
	_root_sound("pod_rumble", -4.0)
	Sfx.play_2d(self, "pod_hiss", -10.0, 0.8)

func is_descending() -> bool:
	return state == DESCENDING

func is_open() -> bool:
	return state == LANDED and _door > 0.95

func _process(delta: float) -> void:
	_t += delta
	if absf(_door_to - _door) > 0.001:
		_set_door(move_toward(_door, _door_to, delta / 1.1))
	# the beacon blinks whenever it is down in a map
	if state == LANDED or state == ARRIVED or state == SEALING:
		var on := fposmod(_t, 1.2) < 0.18
		_beacon.light_energy = 3.0 if on else 0.0
		_beacon_mat.emission_energy_multiplier = 5.0 if on else 0.6
	match state:
		FALLING:
			_fall()
		LANDED:
			if _t > 0.6 and _t - delta <= 0.6:
				Sfx.play_3d(self, global_position + Vector3(0.0, 1.0, 0.0), "pod_hiss", 2.0, 1.0)
				_vent()
			if _t > 1.6 and _t - delta <= 1.6:
				_open()
			if _door > 0.95 and _inside_deep():
				_seal()
		SEALING:
			# the hatch shuts; then the shaking, the red, the dark, and the shop
			if _t > 1.15 and _t - delta <= 1.15:
				_alarm.light_energy = 1.4
				_ring.emission = Color(1.0, 0.3, 0.12)
				_lamp.light_energy = 0.7
				_root_sound("pod_rumble", -4.0)
				_set_screen("DP-07  LAUNCH")
			if _t > 1.15:
				_shake(0.25 + 0.5 * minf((_t - 1.15) / 1.2, 1.0))
			if _t > 2.2 and _t - delta <= 2.2:
				_veil_to(1.0, 0.25)
			if _t > 2.5 and _t - delta <= 2.5 and main != null:
				main.call("_pod_sealed", carry())
		ORBIT:
			if _t < 2.0:
				_shake(0.6 * (1.0 - _t / 2.0))
			if _t > 0.35 and _t - delta <= 0.35:
				_flicker_on()
		DESCENDING:
			_alarm.light_energy = 1.2 + 0.4 * sin(_t * 9.0)
			_ring.emission = Color(1.0, 0.3, 0.12)
			_lamp.light_energy = 0.6
			_shake(0.2 + 0.6 * minf(_t / 1.4, 1.0))
			if _t > 1.4 and _t - delta <= 1.4:
				_veil_to(1.0, 0.25)
			if _t > 1.7 and _t - delta <= 1.7 and main != null:
				main.call("_pod_dropped", carry())
		ARRIVED:
			if not _crushed and _t > 0.05 and main != null:
				_crushed = true
				main.call("_pod_crush", self)          # in the dark: whatever stood here is gone
			if not _faced and _t > 0.15 and main != null:
				_faced = true
				_face_clear()                          # ...and, still in the dark, the hatch turned to clear ground
				if roofed:
					main.call("_open_hole", site)     # ...and the roof it came in through is broken open over it
			if _t > 0.25 and _t - delta <= 0.25:
				if not quiet_landing:
					Sfx.play_2d(self, "pod_impact", -9.0, 1.15)     # the touchdown, through the hull
				_shake(0.9)
			if _t > 0.5 and _t - delta <= 0.5:
				_flicker_on()
			if _t > 1.7 and _t - delta <= 1.7:
				Sfx.play_3d(self, global_position + Vector3(0.0, 1.0, 0.0), "pod_hiss", 0.0, 1.0)
				_vent()
			if _t > 2.2 and _t - delta <= 2.2:
				_open()
				if main != null:
					main.call("hold_enemies", 1500, 1250)
					_watch_sill = true
			if _t > 2.2 and _door > 0.95:
				if _outside():
					_out_t += delta
					if _out_t > 0.6:
						_leave()
				else:
					_out_t = 0.0
		DEPARTING:
			_depart(delta)

func _physics_process(_d: float) -> void:
	if _door_body != null:
		_door_body.global_transform = _door_pivot.global_transform
	# Test the inner sill in the pod's final heading, even while the ramp
	# is lowering. _outside() is deliberately farther out for safe takeoff.
	if _watch_sill:
		var p := _player_local()
		if p.z <= -A and absf(p.x) <= DOOR_W * 0.5:
			main.call("release_pod_soldiers")
			_watch_sill = false
		elif not main.call("soldiers_held"):
			_watch_sill = false

func _fall() -> void:
	var u := clampf(_t / FALL_T, 0.0, 1.0)
	global_position = site.origin + Vector3.UP * FALL_H * (1.0 - u)
	if _glow != null:
		_glow.light_energy = 7.0 + 6.0 * u
	_hot.emission_energy_multiplier = 3.0 + 5.0 * u                # the shield white-hot by the end
	# through the roof: the piece over the site goes as the pod's foot reaches it
	if roofed and not _broke and main != null and global_position.y < float(main.call("_hole_top", site.origin)) + 2.5:
		_broke = true
		main.call("_break_hole", site.origin)
	if u >= 1.0:
		global_transform = site
		state = LANDED
		_t = 0.0
		_impact()

# The slam: the boom, the shake (by distance), dust thrown out in a ring, the
# trail and its light gone, a roof broken through if there was one.
func _impact() -> void:
	var cool := create_tween()
	cool.tween_property(_hot, "emission_energy_multiplier", 0.0, 5.0).set_ease(Tween.EASE_OUT)
	if _trail != null:
		_trail.emitting = false
		get_tree().create_timer(2.0, false).timeout.connect(_trail.queue_free)
	if _glow != null:
		var tw := create_tween()
		tw.tween_property(_glow, "light_energy", 0.0, 0.6)
		tw.tween_callback(_glow.queue_free)
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.0, 0.0), "pod_impact", 8.0, randf_range(0.95, 1.05))
	var p := _get_player()
	if p != null and p.has_method("add_shake"):
		var d := p.global_position.distance_to(global_position)
		p.call("add_shake", clampf(1.4 - d / 45.0, 0.15, 1.4))
	_dust_ring()
	if main != null:
		main.call("_pod_crush", self)
	var fl := OmniLight3D.new()
	Build.props(fl, {
		light_color = Color(1.0, 0.7, 0.4), omni_range = 26.0, light_energy = 9.0,
		position = Vector3(0.0, 1.5, 0.0),
	})
	add_child(fl)
	var tf := create_tween()
	tf.tween_property(fl, "light_energy", 0.0, 0.35)
	tf.tween_callback(fl.queue_free)
	_lamp.light_energy = 1.9
	_set_screen("DP-07  RESUPPLY\nSTEP INSIDE")
	if main != null:
		main.call("_pod_landed", self)

func _open() -> void:
	_fit_ramp()
	_door_to = 1.0
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.5, -A), "pod_door", 0.0, 1.0)

func _close() -> void:
	_door_to = 0.0
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.5, -A), "pod_door", 0.0, 0.95)

func _seal() -> void:
	state = SEALING
	_t = 0.0
	_close()
	_set_screen("DP-07  SEALING")

# Out of the pod in a new map: the hatch shuts, and it goes.
func _leave() -> void:
	if _left:
		return
	_left = true
	_close()
	state = DEPARTING
	_t = 0.0
	_set_screen("DP-07  RETURNING")

func _depart(delta: float) -> void:
	if _t < 1.3:
		return
	# up on its motors, slowly, then away into the sky (under a roof, up
	# through the hole it came in by: it warped out until 2026-12-17)
	if _flame == null:
		_flame = _thrust()
		_uncollide(self)      # (it lifts through whatever is over it: a drone over the hull rode it 420 m up)
		Sfx.play_3d(self, global_position, "pod_launch", 8.0, 1.0)
		_glow = OmniLight3D.new()
		Build.props(_glow, {
			light_color = Color(1.0, 0.6, 0.3), omni_range = 30.0, light_energy = 6.0,
			position = Vector3(0.0, -0.8, 0.0),
		})
		add_child(_glow)
	var lt := _t - 1.3
	_rise_v += (2.0 + 40.0 * minf(lt / 2.5, 1.0)) * delta
	global_position += Vector3.UP * _rise_v * delta
	if lt < 0.8:
		_shake_near(0.3)
	if global_position.y - site.origin.y > 420.0 or lt > 8.0:
		_gone()

# Lifting off it is only something to see: every body in it stops colliding.
func _uncollide(n: Node) -> void:
	for c in n.get_children():
		if c is CollisionObject3D:
			(c as CollisionObject3D).collision_layer = 0
			(c as CollisionObject3D).collision_mask = 0
		_uncollide(c)

# ------------------------------------------------------------- touches ----

func _shake(a: float) -> void:
	var p := _get_player()
	if p != null and p.has_method("add_shake"):
		p.call("add_shake", a * 0.05)

func _shake_near(a: float) -> void:
	var p := _get_player()
	if p != null and p.has_method("add_shake") and p.global_position.distance_to(site.origin) < 30.0:
		p.call("add_shake", a * 0.05)

# The rumble outlives the scene it starts in (it hangs off the root), so the
# climb and the fall carry straight through the change of map.
func _root_sound(name: String, vol: float) -> void:
	var a := AudioStreamPlayer.new()
	a.stream = Sfx._stream(name)
	a.volume_db = vol
	get_tree().root.add_child(a)
	a.finished.connect(a.queue_free)
	a.play()

# Nothing to be seen yet: the lights are still out.
func in_the_dark() -> bool:
	return _veil != null and _veil.color.a > 0.95

func _veil_on(alpha: float) -> void:
	if _veil == null:
		var layer := CanvasLayer.new()
		layer.layer = 0                       # under the HUD: the helmet's display stays lit
		add_child(layer)
		_veil = ColorRect.new()
		_veil.color = Color(0.0, 0.0, 0.0, alpha)
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_veil)
	_veil.color.a = alpha

func _veil_to(alpha: float, secs: float) -> void:
	_veil_on(_veil.color.a if _veil != null else 0.0)
	var tw := create_tween()
	tw.tween_property(_veil, "color:a", alpha, secs)

# The lights back on, unsteadily: two false starts, then the cabin white again.
func _flicker_on() -> void:
	_veil_on(1.0)
	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 0.35, 0.06)
	tw.tween_property(_veil, "color:a", 0.9, 0.08)
	tw.tween_property(_veil, "color:a", 0.2, 0.07)
	tw.tween_property(_veil, "color:a", 0.6, 0.1)
	tw.tween_property(_veil, "color:a", 0.0, 0.45)
	tw.parallel().tween_property(_alarm, "light_energy", 0.0, 0.9)
	tw.parallel().tween_property(_lamp, "light_energy", 1.9, 0.6)
	tw.tween_callback(func() -> void: _ring.emission = Color(0.82, 0.88, 1.0))

func _fire_trail() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 3.0,
		direction = Vector3(0.0, 1.0, 0.0), spread = 12.0, initial_velocity_min = 4.0,
		initial_velocity_max = 10.0, gravity = Vector3.ZERO, scale_min = 2.0, scale_max = 4.5,
	})
	var qm := _puff_quad(pm, [[0.0, Color(1.0, 0.85, 0.5, 1.0)], [0.25, Color(1.0, 0.45, 0.12, 0.8)], [1.0, Color(0.15, 0.13, 0.12, 0.0)]], true)
	var p := GPUParticles3D.new()
	Build.props(p, {
		amount = 260, lifetime = 1.6,
		local_coords = false,   # the trail stays in the sky behind it
		process_material = pm, draw_pass_1 = qm,
		visibility_aabb = AABB(Vector3(-40.0, -40.0, -40.0), Vector3(80.0, 600.0, 80.0)),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, position = Vector3(0.0, 1.0, 0.0),
	})
	add_child(p)
	return p

func _thrust() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 1.4,
		direction = Vector3(0.0, -1.0, 0.0), spread = 14.0, initial_velocity_min = 14.0,
		initial_velocity_max = 22.0, gravity = Vector3.ZERO, scale_min = 0.8, scale_max = 2.2,
	})
	var qm := _puff_quad(pm, [[0.0, Color(1.0, 0.95, 0.75, 1.0)], [0.3, Color(1.0, 0.5, 0.15, 0.7)], [1.0, Color(0.3, 0.28, 0.26, 0.0)]], true)
	var p := GPUParticles3D.new()
	Build.props(p, {
		amount = 180, lifetime = 0.6, local_coords = false, process_material = pm, draw_pass_1 = qm,
		visibility_aabb = AABB(Vector3(-30.0, -30.0, -30.0), Vector3(60.0, 500.0, 60.0)),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, position = Vector3(0.0, -0.2, 0.0),
	})
	add_child(p)
	return p

# The colours a puff goes through over its life (`stops`, [offset, Color] from 0
# to 1) laid on `pm`, and the soft quad it is drawn with: lit like dust and
# steam, or `glow`ing like fire.
func _puff_quad(pm: ParticleProcessMaterial, stops: Array, glow: bool) -> QuadMesh:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array(stops.map(func(s: Array) -> float: return s[0]))
	grad.colors = PackedColorArray(stops.map(func(s: Array) -> Color: return s[1]))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	qm.material = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if glow else BaseMaterial3D.SHADING_MODE_PER_VERTEX,
		disable_receive_shadows = true,                  # (as fx.gd _sprite: a shadow at every pixel was most of its cost)
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, vertex_color_use_as_albedo = true,
		billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES, albedo_texture = Fx.soft_dot(),
	})
	return qm

# Dust and grit thrown out round the foot of it when it lands.
func _dust_ring() -> void:
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING, emission_ring_axis = Vector3.UP,
		emission_ring_radius = 4.6, emission_ring_inner_radius = 3.8, emission_ring_height = 0.3,
		direction = Vector3(0.0, 0.25, 0.0), spread = 80.0, flatness = 0.7, radial_velocity_min = 6.0,
		radial_velocity_max = 16.0, gravity = Vector3(0.0, -2.5, 0.0), damping_min = 4.0, damping_max = 7.0,
		scale_min = 1.5, scale_max = 3.5,
	})
	var qm := _puff_quad(pm, [[0.0, Color(0.55, 0.5, 0.45, 0.7)], [1.0, Color(0.45, 0.42, 0.4, 0.0)]], false)
	var p := GPUParticles3D.new()
	Build.props(p, {
		amount = 140, lifetime = 2.6, one_shot = true, explosiveness = 0.95, process_material = pm,
		draw_pass_1 = qm, visibility_aabb = AABB(Vector3(-30.0, -2.0, -30.0), Vector3(60.0, 14.0, 60.0)),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	add_child(p)
	p.emitting = true
	get_tree().create_timer(3.0, false).timeout.connect(p.queue_free)

# Steam out of the seams round the base after it lands.
func _vent() -> void:
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING, emission_ring_axis = Vector3.UP,
		emission_ring_radius = A + T + 0.1, emission_ring_inner_radius = A + T, emission_ring_height = 0.2,
		direction = Vector3(0.0, 1.0, 0.0), spread = 25.0, initial_velocity_min = 1.5,
		initial_velocity_max = 3.5, gravity = Vector3(0.0, 0.4, 0.0), scale_min = 0.8, scale_max = 1.8,
	})
	var qm := _puff_quad(pm, [[0.0, Color(0.9, 0.92, 0.95, 0.45)], [1.0, Color(0.9, 0.92, 0.95, 0.0)]], false)
	var p := GPUParticles3D.new()
	Build.props(p, {
		amount = 60, lifetime = 1.8, one_shot = true, explosiveness = 0.6, process_material = pm,
		draw_pass_1 = qm, visibility_aabb = AABB(Vector3(-10.0, -1.0, -10.0), Vector3(20.0, 10.0, 20.0)),
		position = Vector3(0.0, 0.4, 0.0),
	})
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.5, false).timeout.connect(p.queue_free)

# Gone: the level forgets it, and it is freed.
func _gone() -> void:
	if main != null and is_instance_valid(main) and main.get("_pod_node") == self:
		main.set("_pod_node", null)
	queue_free()

# Find where the hatch's tip will come down and swing it just far enough to
# rest there: flat ground gives the usual shallow ramp, a drop (a dais's edge,
# a falling beach) a steeper one that still reaches the floor.
func _fit_ramp() -> void:
	var hinge := to_global(Vector3(0.0, DECK, -(A + T)))
	var fwd := -global_transform.basis.z
	var tip := hinge + fwd * (DOOR_H * 0.95)
	var q := PhysicsRayQueryParameters3D.create(tip + Vector3(0.0, 2.5, 0.0), tip + Vector3(0.0, -6.0, 0.0))
	var ex: Array[RID] = []
	for n in find_children("*", "CollisionObject3D", true, false):
		ex.append((n as CollisionObject3D).get_rid())
	var pl := _get_player()
	if pl is CollisionObject3D:
		ex.append((pl as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var drop := clampf(hinge.y - float((hit.position as Vector3).y), 0.05, DOOR_H * 0.75)
	_open_deg = -(90.0 + rad_to_deg(asin(drop / DOOR_H)))
