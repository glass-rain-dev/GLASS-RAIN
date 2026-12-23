extends Node3D
# The hospital in THE RAIN's last stage (2026-12-22, asked for).
#
# He screams, and everything the gale brought down goes back up (`rewind`):
# every room the way it came, the last of them to fall the first to rise, the
# hunks off the tiles into the walls they were thrown out of, the dust into the
# cracks. hospital.gd keeps each fall a room has had, and here they are played
# backward; but what comes up out of the rubble is not rooms, it is the shards
# of their fronts (hospital_shards.gd), and they fit. Whole again, it does not
# stand: it parts along every one of those cracks, and hangs there, no piece of
# it quite touching the next, with light between them; and all of it is in his
# hands:
#   - `volley`: every shard of a building thrown at wherever you are, point
#     first, one after another and fast; what misses stands in the tiles; and
#     then they go home, and it is whole
#   - `topple`: the part of a building you are too close to goes over onto you,
#     flat, or if you are in a doorway of it comes straight down on that; and
#     then it stands up again
# The light goes red where it is coming from. Nothing here is for good until he
# is: at his end he lets go of it (`let_go`), and it falls the way things fall.

const Main = preload("res://scripts/main.gd")
const Hos = preload("res://scripts/hospital.gd")
const Kit = preload("res://scripts/hospital_kit.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const Build = preload("res://scripts/build.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Strike = preload("res://scripts/boss_fx.gd")
const Wet = preload("res://scripts/rain_fx.gd")
const Shards = preload("res://scripts/hospital_shards.gd")

# the rewind
const SPREAD := 1.8            # (s) from the first of it leaving the ground to the last
const PACE := 0.58             # how long a fall takes to undo, to how long it took
const MOST := 3.2              # (never more than this for the whole of it, however often some of it fell)
const WHOLE := 0.55            # it stands there, whole, this long
const OPEN := 1.1              # and then comes apart into the light
# the volley. What he throws together: whole buildings, but for the small ones along the south, which go as one
const SETS := [[0], [1], [2], [3], [4], [5], [6], [7, 9, 8]]
const TELL := 0.95             # the light turns, the shards shake loose
const EVERY := 0.085           # from one shot to the next
const LOT := [64.0, 32.0, 32.0, 16.0]     # how much of a front goes at once: the tower's, a wing's, anything smaller's (square metres)
const SPEED := 50.0
const CLEAR_OF := 11.0         # he throws only what you are at least this far from
const HIT_R := 3.3             # a shard striking: how far it hurts, and how much at the middle and the edge
const HIT := Vector2(14.0, 5.0)
const HIT_GAP := 0.2           # (never quicker than this, however many land on you)
const LIE := 0.55              # the last of it down, and then it goes home
# the topple
const NEAR := 7.5              # this close to the foot of a building is too close
const LEAN_TELL := 0.95
const LEAN_FALL := 1.0
const STOREYS := 5             # the most of it that goes over: what is higher stays where it hangs
const FLAT := 56.0             # under it
const STRETCH := 0.09          # (how far its shards open out from one another on the way)
const DOWN := 0.8              # how long it lies there
const UP := 1.25               # ...and takes to stand again
const MEN := 170.0             # what either does to his men

enum {HOME, OUT, IN, FALLING, LYING, BACK}

# A room on its way up again: the falls it has had, last first, and when each is to be undone.
class Undo:
	var c: Hos.Cell
	var with: Array = []          # the shards that go as it goes: [each, how far off its middle it hangs]
	var legs: Array = []          # [when, the fall, how far into it the room was when that ended]
	var i := 0
	var end := 0.0

# A shard he has thrown.
class Piece:
	var s: Shards.Shard
	var rest: Vector3             # where its middle hangs
	var st := HOME
	var t := 0.0
	var dur := 1.0
	var a: Vector3                # where its middle starts from, and is bound for
	var b: Vector3
	var arc := 0.0
	var way := Vector3.BACK       # the way it goes, turning over about that as it does
	var rate := 0.0
	var q0 := Quaternion.IDENTITY # how it is turned from the way it hung, as it starts and as it ends
	var q1 := Quaternion.IDENTITY
	var size0 := 1.0
	var size1 := 1.0
	var at: Vector3               # ...and all of that, now
	var q := Quaternion.IDENTITY
	var size := 1.0
	var vy := 0.0
	var bites := false            # (one off the front: it is these that hurt; the blank sides only come with them)
	var loud := false             # the first of its shot: the one you hear
	var clear := false            # out of its own building, and stopped by things

class Volley:
	var set: Array
	var pieces: Array[Piece] = []
	var shots: Array = []         # the ones that go together
	var t := 0.0
	var st := 0                   # 0 the tell, 1 going, 2 all sent, 3 coming home
	var sent := 0
	var wait := 0.0
	var glare: OmniLight3D

class Lean:
	var b := 0
	var g := 0
	var shards: Array = []        # [the shard, how it lies askew]
	var cells: Array = []         # the rooms they are the fronts of (it is these that stop you, and rounds)
	var base: Transform3D
	var x: Vector2
	var high := 0.0
	var inside := false           # you were in its doorway: it comes straight down
	var way: Hos.Cell             # ...onto this
	var t := 0.0
	var st := 0                   # 0 the tell, 1 going over, 2 down, 3 getting up
	var hit := false
	var glare: OmniLight3D

var hos: Node3D
var st := ""                     # rewind | mend | hung | gone
var _t := 0.0
var _w := 0.0                    # the rewind's own clock: it winds up to speed
var _end := 0.0
var _rate := 1.12
var _undo: Array[Undo] = []
var _mend: Array = []            # what is left to put right behind the scenes, a few a frame
var _k := 0.0                    # how far apart they hang
var _jolt := {}                  # building -> shaken a little further, for a moment
var _volleys: Array[Volley] = []
var _leans: Array[Lean] = []
var _sh: Node3D                  # the shards (hospital_shards.gd)
var _base: Array[Transform3D] = []   # building -> where it stands, that undone, and the way it faces
var _undo_base: Array[Transform3D] = []
var _faces: Array[Quaternion] = []
var _going: Array[Piece] = []    # the ones that were out when he let go
var _hit_t := 0.0
var _p: CharacterBody3D
var _last_set := -1
var _fx_t := 0.0

func _you() -> CharacterBody3D:
	if _p == null or not is_instance_valid(_p):
		_p = get_tree().get_first_node_in_group("player") as CharacterBody3D
	return _p

# ==== everything goes back up ====

# How long it takes, to the last of it hanging in the light. `now`: it is
# simply there (a probe).
func rewind(of: Node3D, now := false) -> float:
	hos = of
	st = "rewind"
	hos._falls.clear()
	hos._fallers.clear()
	_sh = hos.shards
	for b in Hos.BUILDINGS.size():
		var x := Hos._xf(b)
		_base.append(x)
		_undo_base.append(x.affine_inverse())
		_faces.append(x.basis.get_rotation_quaternion())
	_take_over()
	if now:
		for c: Hos.Cell in hos._all:
			_heal(c)
		for h: Array in hos._heaps.values():
			_sink(h, 0.0)
		for w in get_tree().get_nodes_in_group("wreck"):
			w.queue_free()
		_whole()
		_k = 1.0
		_hang()
		return 0.0
	var riders := _riders({})
	var seqs := {}
	for c: Hos.Cell in hos._all:
		for fl: Hos.Faller in c.past:
			seqs[fl.seq] = true
	var order := seqs.keys()
	order.sort()
	order.reverse()
	var when := {}
	for i in order.size():
		when[order[i]] = SPREAD * float(i) / maxf(order.size() - 1.0, 1.0)
	for c: Hos.Cell in hos._all:
		if c.past.is_empty():
			if Shards.covers(c):
				c.shown = false                # (it never came down: its shards are where it is)
				hos._put(c)
			continue
		var u := Undo.new()
		u.c = c
		u.with = riders.get(c, [])
		for r: Array in u.with:
			_sh.look(r[0], 0.0, 0.9, 0.0)
			_sh.bury(r[0])
		var at := 0.0
		for j in range(c.past.size() - 1, -1, -1):
			var fl: Hos.Faller = c.past[j]
			var top := clampf(fl.t, 0.0, fl.dur)
			var s := maxf(float(when[fl.seq]) + (randf() * 0.22 if fl.how == null else 0.0), at)
			if fl.how != null and fl.t >= fl.dur:
				top = maxf(top, fl.how.now)    # (all of a building goes up together, as it came down: each part of it as its turn comes)
			u.legs.append([s, fl, top])
			at = s + (top - minf(fl.t0, 0.0)) * PACE
		u.end = at
		_end = maxf(_end, at)
		_undo.append(u)
	for h: Array in hos._heaps.values():
		_sink(h, 1.5)
	for w: Node in get_tree().get_nodes_in_group("wreck"):
		w.call("go_back", randf_range(1.0, 1.9), randf_range(0.0, 0.7))
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(g: float) -> void:
		for mi: GeometryInstance3D in hos._scrap_mi:
			mi.set_instance_shader_parameter("gather", g), 0.0, 1.0, 2.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(k: float) -> void: hos._mat.set_shader_parameter("beyond", k), 1.0, 0.0, 2.8)
	hos._power_to = 1.0
	Sfx.play_2d(self, "hos_rewind", 5.0, 1.0)
	_dust_in()
	_rate = maxf(1.12, _end / MOST)
	return _end / _rate + 0.45 + WHOLE + OPEN

# A heap goes under, and what held you up on it with it.
func _sink(h: Array, secs: float) -> void:
	var mi: MeshInstance3D = h[0]
	if not mi.visible:
		return
	var body: Node3D = h[2]
	h[2] = null
	var done := func() -> void:
		mi.visible = false
		mi.layers = 1
		if body != null and is_instance_valid(body):
			body.queue_free()
	if secs <= 0.0:
		done.call()
		return
	var tw := mi.create_tween()
	tw.tween_method(func(y: float) -> void:
		mi.position.y = y
		if body != null and is_instance_valid(body):
			body.position.y = y, mi.position.y, -3.4, secs).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(done)

func _rewind_tick(delta: float) -> void:
	# (it winds up to speed, as a reel does)
	_w += delta * _rate * smoothstep(-0.25, 0.9, _t)
	var left: Array[Undo] = []
	for u in _undo:
		if _undone(u):
			_heal(u.c)
			for r: Array in u.with:
				_sh.home(r[0])
		else:
			left.append(u)
	_undo = left
	_shove_out()
	_fx_t -= delta
	if _fx_t <= 0.0 and _w < _end - 0.7:
		_fx_t = 0.32
		_dust_in()
		hos._shake(0.055)
	if _undo.is_empty() and _w > _end:
		_whole()
		st = "mend"
		_t = 0.0

# On with it; true once it is home. The room is gone out of the rubble as its
# time comes: what rises there is its shards.
func _undone(u: Undo) -> bool:
	while u.i < u.legs.size():
		var leg: Array = u.legs[u.i]
		var fl: Hos.Faller = leg[1]
		var into := float(leg[2]) - (_w - float(leg[0])) / PACE
		if into <= minf(fl.t0, 0.0):
			u.i += 1
			continue
		if _w < float(leg[0]) and u.i == 0:
			return false                       # (not yet: it lies where it lay)
		if u.c.ty == Kit.ENTRY:
			# (but for a doorway, which is no part of the fronts that broke: that comes up as it is)
			u.c.shown = true
			u.c.xf = Hos.along(fl, into)
			u.c.broken = clampf(into / 0.5, 0.0, 1.0)
			hos._put(u.c)
			return false
		if u.c.shown:
			u.c.shown = false
			hos._put(u.c)
		if u.with.is_empty():
			return true
		var last := u.i == u.legs.size() - 1
		_ride(u.with, u.c, fl, into, last, 1.0 if u.i > 0 else smoothstep(0.0, 0.22, _w - float(leg[0])))
		# (nearly there: its glass goes back into it a piece at a time)
		var mend := clampf(into / 0.5, 0.0, 1.0) if last else 1.0
		if mend < 1.0:
			for r: Array in u.with:
				_sh.look(r[0], 0.0, 0.9 * mend, 1.0 if mend < 0.2 else 0.0)
		return false
	return true

# Which shards go with which room, when it is the rooms that go anywhere: each
# with the one it is most of. (`but`: the ones that have gone their own way.)
func _riders(but: Dictionary) -> Dictionary:
	var by := {}
	for c: Hos.Cell in hos._all:
		if c.at.w >= 0 and c.ty != Kit.ENTRY:
			by[c.at] = c
	var with := {}
	for s: Shards.Shard in _sh.all:
		if but.has(s):
			continue
		var d: Dictionary = Hos.BUILDINGS[s.b]
		var n: int = d["tall"].size()
		var in_it := s.at if s.front else s.at - s.out * 1.0
		var col := clampi(floori(in_it.x / 4.0 + n * 0.5), 0, n - 1)
		var row := 0 if s.front else clampi(floori(-in_it.z / 4.0), 0, int(d["rows"]) - 1)
		for lv in range(clampi(floori(in_it.y / 4.0), 0, int(d["tall"][col])), int(d["tall"][col]) + 1):
			var c: Hos.Cell = by.get(Vector4i(s.b, col, lv, row))
			if c != null:
				if not with.has(c):
					with[c] = []
				(with[c] as Array).append([s, s.at - _undo_base[s.b] * c.home.origin])
				break
	return with

# The shards that are the front of a room, as it is `t` into a fall of it
# (`first`: the one that took it out of its wall). They end about where it does,
# not standing as far off its middle as they did; and what goes into the heap
# altogether (hospital.gd _let_go) gets small on the way.
func _ride(with: Array, c: Hos.Cell, fl: Hos.Faller, t: float, first: bool, grow := 1.0) -> void:
	var b := c.at.x
	var u := Hos.by_itself(fl, t)
	var xf := _undo_base[b] * Hos.along(fl, t)
	var q := (xf.basis.orthonormalized() * (_undo_base[b].basis * c.home.basis).inverse()).get_rotation_quaternion()
	var off := lerpf(1.0, 0.3, u * u) if first else 0.3
	var small := smoothstep(0.5, 1.0, u) if first else 1.0
	for r: Array in with:
		var s: Shards.Shard = r[0]
		_sh.place(s, xf.origin + q * (r[1] as Vector3) * off, q, grow * lerpf(1.0, clampf(3.4 / s.reach, 0.5, 1.0) if fl.s1.y >= 0.25 else 0.2, small))

# As it was before any of this.
func _heal(c: Hos.Cell) -> void:
	c.past.clear()
	c.xf = c.home
	c.torn = 0
	c.broken = 0.0
	c.lit = c.lit0
	c.on = -1
	c.up = true
	hos._put(c)

# All of it is up: the parts that never fell are mended too, what is not seen
# is put away, and it can be stood against again.
func _whole() -> void:
	hos._down_n = 0
	hos._grid.clear()
	for m: Hos.Mod in hos._mods:
		m.state = 0
		m.hurt = 0
		m.load.clear()
		m.litter.clear()
	for c: Hos.Cell in hos._all:
		if c.torn != 0 or c.broken > 0.0 or not c.up or c.lit != c.lit0 or c.shown != c.shown0:
			c.shown = c.shown0
			_heal(c)
		if c.at.w >= 0 and c.ty != Kit.ENTRY:
			hos._grid[c.at] = c
		if not c.shown0:
			for s in c.solids:                 # (an inner room, bared for a while)
				if is_instance_valid(s):
					(s as Node).queue_free()
			c.solids.clear()
	# (the rooms are what stops you there again, but not what is seen)
	for s: Shards.Shard in _sh.all:
		_sh.home(s)
	for b in Hos.BUILDINGS.size():
		_sh.wide(b, false)
	for key: Vector2i in hos._rooms:
		if key.y != Kit.ENTRY:
			(hos._rooms[key] as Node3D).visible = false
	for n: GeometryInstance3D in hos._scrap_mi:
		n.visible = false
	for m: Hos.Mod in hos._mods:
		_mend.append(m)
	_mend.append("ways")
	for v in hos._scrap.size():
		for i in range(0, Hos.SCRAPS_EACH, 46):
			_mend.append([v, i])
	_mend.append("scraps")
	_mend.append("done")

func _mend_some() -> void:
	if _mend.is_empty():
		return
	var what: Variant = _mend.pop_front()
	if what is Hos.Mod:
		var m: Hos.Mod = what
		if m.body == null:
			m.body = StaticBody3D.new()
			for c in m.cells:
				c.solids.clear()
				if c.shown:
					hos._solid(c)
			hos.add_child(m.body)
		else:
			for c in m.cells:                  # (part of it was knocked out, but it stood)
				if c.solids.is_empty() and c.shown:
					hos._solid(c)
	elif what is Array:
		var mm: MultiMesh = hos._scrap[what[0]]
		for i in range(what[1], mini(int(what[1]) + 46, Hos.SCRAPS_EACH)):
			mm.set_instance_transform(i, Hos.NOWHERE)
	elif str(what) == "ways":
		for b in Hos.BUILDINGS.size():
			for w: int in Hos.BUILDINGS[b].get("ways", []):
				hos._make_way(b, w, Hos.BUILDINGS[b]["tall"].size())
	elif str(what) == "scraps":
		for i in hos._scrap_n.size():
			hos._scrap_n[i] = 0
		for n: GeometryInstance3D in hos._scrap_mi:
			n.set_instance_shader_parameter("gather", 0.0)
			n.visible = true
	else:
		hos.main.call("_rebake")
		hos._reflect()

# Whoever is where the walls are coming back to is put out onto the tiles.
var _shoved := 0.0
func _shove_out() -> void:
	var p := _you()
	_shoved -= get_process_delta_time()
	if p == null or _shoved > 0.0:
		return
	for b in Hos.BUILDINGS.size():
		var base := Hos._xf(b)
		var l := base.affine_inverse() * p.global_position
		var wide: float = Hos.BUILDINGS[b]["tall"].size() * 2.0
		if absf(l.x) < wide + 0.5 and l.z < 1.0 and l.z > -14.0:
			_shoved = 0.45
			if _w > _end - 0.35:
				p.global_position = base * Vector3(clampf(l.x, -wide, wide), 0.1, 1.6)
				p.velocity = Vector3.ZERO
			else:
				p.call("launch", base.basis.z * (11.0 - l.z * 1.4) + Vector3.UP * 5.0)
			return

# The dust of it, going back in.
func _dust_in() -> void:
	for k in 3:
		var b := randi() % Hos.BUILDINGS.size()
		var base := Hos._xf(b)
		var wide: float = Hos.BUILDINGS[b]["tall"].size() * 2.0
		var at := base * Vector3(randf_range(-0.7, 0.7) * wide, randf_range(2.0, 9.0), 3.5)
		var p := Fx._emitter(get_tree().current_scene, at, Hos._dust(), 12, 1.25)
		p.rotation.y = float(Hos.BUILDINGS[b]["yaw"])
		Build.props(p, {
			emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(wide * 0.35, 4.0, 3.0), explosiveness = 0.5,
			direction = Vector3(0.0, 0.45, -1.0), spread = 14.0, initial_velocity_min = 1.0, initial_velocity_max = 3.0, gravity = Vector3(0.0, 4.0, -13.0),
			scale_amount_min = 1.6, scale_amount_max = 4.6, angle_max = 360.0, angular_velocity_min = -40.0, angular_velocity_max = 40.0,
		})
		p.scale_amount_curve = Fx._curve([Vector2(0.0, 1.5), Vector2(1.0, 0.25)])
		p.color_ramp = Fx._ramp([[0.0, Color(0.5, 0.49, 0.48, 0.0)], [0.35, Color(0.5, 0.49, 0.48, 0.34)], [0.85, Color(0.55, 0.53, 0.5, 0.55)], [1.0, Color(0.6, 0.56, 0.5, 0.0)]])

# ==== hanging there ====

# The shards take the place of the rooms' fronts. Whole, they are the same to look at.
func _take_over() -> void:
	_sh.finish()
	for what: String in ["wet", "power"]:
		var k: Variant = hos._mat.get_shader_parameter(what)
		if k != null:
			_sh.mat.set_shader_parameter(what, k)
	_set_loose()
	for b in Hos.BUILDINGS.size():
		_sh.wide(b, true)
	_sh.put_up(true)

func _hang() -> void:
	st = "hung"
	_set_loose()

var _loose_was := {}
func _set_loose() -> void:
	_sh.seam.set_shader_parameter("light", clampf(_k, 0.0, 1.0))
	for b in Hos.BUILDINGS.size():
		var k := _k * (1.0 + float(_jolt.get(b, 0.0)))
		if absf(float(_loose_was.get(b, -1.0)) - k) >= 0.002:
			_loose_was[b] = k
			_sh.apart(b, k)

# Something has gone through a building's bones: its shards start apart and settle.
func jolt(b: int, k: float) -> void:
	_jolt[b] = maxf(float(_jolt.get(b, 0.0)), k)

func _process(delta: float) -> void:
	_t += delta
	_hit_t = maxf(0.0, _hit_t - delta)
	match st:
		"rewind":
			_rewind_tick(delta)
		"mend":
			_mend_some()
			_shove_out()
			if _t > WHOLE:
				if _k == 0.0:
					Sfx.play_2d(self, "hos_open", 3.0, 1.0)
				_k = smoothstep(0.0, OPEN, _t - WHOLE) * (1.0 + 0.35 * sin(PI * clampf((_t - WHOLE) / OPEN, 0.0, 1.0)))
				_set_loose()
				if _t > WHOLE + OPEN:
					_k = 1.0
					_hang()
		"hung":
			_mend_some()
			if not _jolt.is_empty():
				for b: int in _jolt.keys():
					_jolt[b] = float(_jolt[b]) * exp(-2.6 * delta)
					if float(_jolt[b]) < 0.01:
						_jolt.erase(b)
				_set_loose()
	for v in _volleys.duplicate():
		_volley_tick(v, delta)
	for l in _leans.duplicate():
		_lean_tick(l, delta)
	if not _going.is_empty():
		_go_under(delta)
	if not _with.is_empty():
		_carry_down()

# (while they are away, what stops you where they hung stops no round)
func _unseen(c: Hos.Cell, on: bool) -> void:
	for s: Node in c.solids:
		if is_instance_valid(s):
			if on:
				s.set_meta(Surfaces.UNSEEN, true)
			else:
				s.remove_meta(Surfaces.UNSEEN)

# The red of it on the tiles, on the rain, on you: so it is seen coming with your back to it.
func _glare(at: Vector3, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	Build.props(l, {light_color = Color(1.0, 0.2, 0.1), light_energy = 0.0, omni_range = reach, omni_attenuation = 0.7, light_specular = 0.6, position = at})
	add_child(l)
	return l

func busy() -> bool:
	return not _volleys.is_empty() or not _leans.is_empty()

# (one of them is over: the water may have its look at the place again)
func _settled() -> void:
	if hos._look_due and not busy():
		hos._reflect()

func _busy(b: int) -> bool:
	return _volleys.any(func(v: Volley) -> bool: return b in v.set) or _leans.any(func(l: Lean) -> bool: return l.b == b)

# ==== the volley ====

# Which building he would throw (its place in SETS), -1 if there is none: one
# you are clear of, before you for choice, and not the one he threw last.
func pick(from: Vector3, look: Vector3) -> int:
	var best := -1
	var most := -INF
	for i in SETS.size():
		var set: Array = SETS[i]
		if set.any(func(b: int) -> bool: return _busy(b)):
			continue
		var far := INF
		var n := 0
		for b: int in set:
			var l := Hos._xf(b).affine_inverse() * from
			var wide: float = Hos.BUILDINGS[b]["tall"].size() * 2.0
			far = minf(far, Vector2(maxf(absf(l.x) - wide, 0.0), l.z).length())
			n += int(Hos.BUILDINGS[b]["tall"].size()) * int(Hos.BUILDINGS[b]["tall"][0])
		if far < CLEAR_OF:
			continue
		var to: Vector3 = Hos.BUILDINGS[set[0]]["at"] - from
		to.y = 0.0
		var s := randf() * 1.3 + to.normalized().dot(look) * 0.9 + clampf(n / 60.0, 0.0, 1.0) * 0.7 - (2.0 if i == _last_set else 0.0)
		if s > most:
			most = s
			best = i
	return best

# The middle of what he would throw, up its front.
func front(i: int) -> Vector3:
	var b: int = SETS[i][SETS[i].size() / 2]
	return Hos.BUILDINGS[b]["at"] + Vector3(0.0, float(Hos.BUILDINGS[b]["tall"][0]) * 2.0, 0.0)

# Seconds until the first of it goes, and until the last has gone.
func volley(i: int) -> Vector2:
	_last_set = i
	var v := Volley.new()
	v.set = SETS[i]
	var fronts: Array[Piece] = []
	var rest: Array[Piece] = []
	var lots := 0.0
	# raked across it, from one end or the other, high and low
	var turn := 1.0 if randf() < 0.5 else -1.0
	var place := {}
	for b: int in v.set:
		for s: Shards.Shard in _sh.of[b]:
			var p := Piece.new()
			p.s = s
			p.rest = _base[b] * s.at
			p.at = p.rest
			p.bites = s.front
			v.pieces.append(p)
			(fronts if s.front else rest).append(p)
			if s.front:
				lots += s.area / float(LOT[mini(b, 3)])
				place[p] = turn * (v.set.find(b) * 6.0 + s.at.x / (8.0 if b <= 2 else 4.0)) + randf() * 3.2
	fronts.sort_custom(func(a: Piece, b: Piece) -> bool: return place[a] < place[b])
	var n := clampi(roundi(lots), 1, fronts.size())
	for j in n:
		var shot: Array = fronts.slice(j * fronts.size() / n, (j + 1) * fronts.size() / n)
		shot.sort_custom(func(a: Piece, b: Piece) -> bool: return a.s.area > b.s.area)
		(shot[0] as Piece).loud = true            # (the greatest of them is the one meant for you)
		v.shots.append(shot)
	rest.shuffle()
	for j in rest.size():
		v.shots[j * n / rest.size()].append(rest[j])
	for b: int in v.set:
		_sh.wide(b, true)
	v.glare = _glare(front(i) * Vector3(1.0, 0.8, 1.0) + _base[v.set[v.set.size() / 2]].basis.z * 7.0, 58.0)
	_volleys.append(v)
	Sfx.play_3d(self, front(i), "hos_wrath", 7.0, randf_range(0.95, 1.05), 60.0)
	return Vector2(TELL, TELL + EVERY * v.shots.size())

func _volley_tick(v: Volley, delta: float) -> void:
	v.t += delta
	match v.st:
		0:
			var k := smoothstep(0.0, TELL * 0.8, v.t)
			for p in v.pieces:
				_sh.look(p.s, k)
			v.glare.light_energy = 7.0 * k * (0.86 + 0.14 * sin(v.t * 47.0))
			for b: int in v.set:
				jolt(b, 0.7 * k)
			_set_loose()
			if v.t >= TELL:
				v.st = 1
				v.t = 0.0
				_stops(v.set, false)
		1:
			while v.sent < v.shots.size() and v.t >= EVERY * v.sent:
				_shoot(v.shots[v.sent])
				v.sent += 1
				v.glare.light_energy = 7.0 * (1.0 - float(v.sent) / v.shots.size())
			if v.sent >= v.shots.size():
				v.st = 2
				v.wait = LIE
		2:
			if v.pieces.all(func(p: Piece) -> bool: return p.st == LYING):
				v.wait -= delta
				if v.wait <= 0.0:
					_recall(v)
		3:
			if v.pieces.all(func(p: Piece) -> bool: return p.st == HOME):
				for b: int in v.set:
					_sh.wide(b, false)
					jolt(b, 0.5)
				_stops(v.set, true)
				v.glare.queue_free()
				_volleys.erase(v)
				_settled()
				return
	for p in v.pieces:
		if p.st != HOME and p.st != LYING:
			_piece_tick(p, delta)

# (whether what stops you at the fronts of these buildings stops rounds too)
func _stops(set: Array, on: bool) -> void:
	for c: Hos.Cell in hos._all:
		if c.at.x in set and c.ty != Kit.ENTRY:
			_unseen(c, not on)

# Which way its sharpest corner is, in the world, as it hangs.
func _tip(s: Shards.Shard) -> Vector3:
	return _base[s.b].basis * s.tip

# One shot: its shards out of the wall together, their points coming round to you.
func _shoot(pieces: Array) -> void:
	var you := _you()
	var lead := randf_range(0.25, 1.1)
	for i in pieces.size():
		var p: Piece = pieces[i]
		var c := (you.global_position if you != null else Vector3.ZERO) + Vector3(0.0, 0.9, 0.0)
		var secs := p.rest.distance_to(c) / SPEED
		if you != null:
			c += Vector3(you.velocity.x, 0.0, you.velocity.z) * secs * lead
		if not p.loud:
			# (the ones with it land round the one that is meant for you; the sides of the place, anywhere)
			var a := randf() * TAU
			c += Vector3(cos(a), 0.0, sin(a)) * (randf_range(2.2, 5.0) if p.bites else randf_range(5.0, 13.0))
			if not p.bites or you == null or you.global_position.y < 3.0:
				c.y = 0.9
		p.st = OUT
		p.t = 0.0
		p.a = p.rest
		p.b = Vector3(c.x, maxf(c.y, 0.9), c.z)
		p.dur = maxf(p.rest.distance_to(p.b) / SPEED * randf_range(0.94, 1.1), 0.2)
		p.arc = randf_range(0.6, 2.6)
		p.way = (p.b - p.a).normalized()
		p.q0 = Quaternion.IDENTITY
		p.q1 = Quaternion(_tip(p.s).normalized(), p.way)
		p.rate = randf_range(2.0, 6.0) * (1.0 if randf() < 0.5 else -1.0)
		p.size0 = 1.0
		p.size1 = clampf(2.7 / p.s.reach, 0.34, 0.9)
		p.clear = false
		_sh.look(p.s, 1.0, 0.85, 0.0)
		_sh.light(p.s, 0.0)
	var first: Piece = pieces[0]
	var out: Vector3 = _base[first.s.b].basis.z
	Sfx.play_3d(self, first.a, "hos_shot", 5.0, randf_range(0.86, 1.16), 46.0)
	hos._puffs(first.a + out * 1.5, 4.6, 3, out * 6.0, 1.3)
	hos._shake(0.05 * (0.0 if you == null else clampf(1.0 - first.a.distance_to(you.global_position) / 70.0, 0.2, 1.0)))

# (they are laid in their building's own space)
func _place(p: Piece) -> void:
	var b := p.s.b
	_sh.place(p.s, _undo_base[b] * p.at, _faces[b].inverse() * p.q * _faces[b], p.size)

func _piece_tick(p: Piece, delta: float) -> void:
	p.t += delta
	if p.t < 0.0:
		return
	var u := clampf(p.t / p.dur, 0.0, 1.0)
	match p.st:
		OUT:
			var was := p.at
			p.at = p.a.lerp(p.b, u) + Vector3(0.0, p.arc * 4.0 * u * (1.0 - u), 0.0)
			p.q = Quaternion(p.way, p.rate * p.t) * p.q0.slerp(p.q1, smoothstep(0.0, 0.34, u))
			p.size = lerpf(p.size0, p.size1, u)
			_place(p)
			_sh.held(p.s, 1.0 - smoothstep(0.0, 0.16, p.t))
			if p.bites:
				var you := _you()
				if you != null and Geometry3D.get_closest_point_to_segment(you.global_position + Vector3(0.0, 0.9, 0.0), was, p.at).distance_to(you.global_position + Vector3(0.0, 0.9, 0.0)) < 1.9:
					_burst(p, p.at, false)
					return
			if not p.clear:
				p.clear = (_undo_base[p.s.b] * p.at).z > 1.0
			elif p.bites:
				var q := PhysicsRayQueryParameters3D.create(was, p.at + (p.at - was).normalized() * 0.6, 1)
				q.exclude = _walkers()
				var hit := Main.seen_ray(get_world_3d().direct_space_state, q)
				if not hit.is_empty():
					_burst(p, hit.position, hit.position.y < 0.6 and hit.normal.y > 0.7)
					return
			if u >= 1.0:
				_burst(p, p.at, p.at.y < 1.3)
		IN:
			# into the tiles, point first, and there it stands
			var e := 1.0 - pow(1.0 - u, 3.0)
			p.at = p.a.lerp(p.b, e)
			p.q = p.q0.slerp(p.q1, e)
			p.size = lerpf(p.size0, p.size1, e)
			_place(p)
			if u >= 1.0:
				p.st = LYING
				_sh.look(p.s, 0.4, 1.0, 0.0)
		FALLING:
			var y := maxf(p.a.y + p.arc * p.t - 9.0 * p.t * p.t, p.b.y)
			var at := p.a.lerp(p.b, minf(p.t / 0.5, 1.0))
			p.at = Vector3(at.x, y, at.z)
			p.q = Quaternion(p.way, p.rate * p.t) * p.q0
			_place(p)
			if y <= p.b.y and p.t > 0.1:
				p.st = LYING
				_sh.look(p.s, 0.12, 1.0, 0.0)
		BACK:
			var e := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
			p.at = p.a.lerp(p.b, e) + Vector3(0.0, sin(PI * e) * p.arc, 0.0)
			p.q = p.q0.slerp(Quaternion.IDENTITY, e)
			p.size = lerpf(p.size0, 1.0, e)
			_place(p)
			_sh.held(p.s, smoothstep(0.75, 1.0, u))
			_sh.look(p.s, 0.0, 1.0 - smoothstep(0.55, 0.95, u), 0.0)
			if u >= 1.0:
				p.st = HOME
				p.at = p.rest
				_sh.home(p.s)
				if p.loud:
					Sfx.play_3d(self, p.b, "hos_knit", 1.0, randf_range(0.85, 1.2), 30.0)
					jolt(p.s.b, 0.3)

var _walk: Array[RID] = []
var _walk_f := -1
func _walkers() -> Array[RID]:
	if _walk_f != Engine.get_process_frames():
		_walk_f = Engine.get_process_frames()
		_walk = []
		for b in get_tree().get_nodes_in_group("bots") + [_you()]:
			if b is CollisionObject3D:
				_walk.append((b as CollisionObject3D).get_rid())
	return _walk

# It meets something: you, the stone, the tiles (`floored`: it is into those that
# it goes, and stands in them, unless that is where you are).
func _burst(p: Piece, at: Vector3, floored: bool) -> void:
	var you := _you()
	var off := Vector2(99.0, 0.0) if you == null else Vector2(at.x - you.global_position.x, at.z - you.global_position.z)
	p.t = 0.0
	p.a = p.at
	p.q0 = p.q
	p.size0 = p.size
	if floored and off.length() > 3.8:
		p.st = IN
		p.dur = 0.09
		p.size1 = minf(clampf(randf_range(1.3, 2.9) / p.s.reach, 0.16, 0.66), (off.length() - 2.0) / p.s.reach)     # (none of it stands in your eyes)
		var tip := _tip(p.s)
		var way := Vector3(p.way.x, minf(p.way.y, -randf_range(0.7, 1.9)), p.way.z).normalized()
		p.q1 = Quaternion(way, p.rate * p.dur + randf() * TAU) * Quaternion(tip.normalized(), way)
		p.b = Vector3(at.x, 0.0, at.z) - way * tip.length() * p.size1 * randf_range(0.3, 0.6)
		_sh.look(p.s, 0.8, 1.0, 0.0)
	else:
		p.st = FALLING
		var on := Vector3(at.x + randf_range(-1.2, 1.2), 0.0, at.z + randf_range(-1.2, 1.2))
		if you != null:
			# (nor what is left of one that struck you)
			off = Vector2(on.x - you.global_position.x, on.z - you.global_position.z)
			if off.length() < 3.4:
				off = (off.normalized() if off.length() > 0.3 else Vector2.RIGHT.rotated(randf() * TAU)) * randf_range(3.2, 5.6)
				on = Vector3(you.global_position.x + off.x, 0.0, you.global_position.z + off.y)
		p.size = clampf(randf_range(0.7, 1.3) / p.s.reach, 0.12, 0.42)
		p.b = on + Vector3(0.0, p.size * p.s.thin * 0.4, 0.0)
		p.arc = randf_range(1.0, 4.0)
		p.way = Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 0.6), randf_range(-1.0, 1.0)).normalized()
		_sh.look(p.s, 0.5, 1.0, 0.0)
	if not p.bites:
		return
	var low := Vector3(at.x, maxf(at.y, 0.2), at.z)
	if p.loud:
		Sfx.play_3d(self, low, "hos_burst", 3.0, randf_range(0.85, 1.2), 24.0)
		hos._puffs(low, 3.4, 4, Vector3.ZERO, 1.5)
		Wet.burst(get_tree().current_scene, Vector3(at.x, float(hos.level) + 0.1, at.z), Vector3.UP, 0.8)
		hos.ripple(at, 2.2)
	else:
		Strike.spray(get_tree().current_scene, low, Vector3.UP, Color(0.55, 0.53, 0.5, 0.9), 0.2, 9.0, 9)
	if you != null:
		var c := you.global_position + Vector3(0.0, 0.9, 0.0)
		var d := c.distance_to(low)
		hos._shake(0.075 * clampf(1.0 - d / 24.0, 0.0, 1.0))
		if d < HIT_R and _hit_t <= 0.0 and _open(low + Vector3(0.0, 0.3, 0.0), c):
			_hit_t = HIT_GAP
			hos._strike_you(lerpf(HIT.x, HIT.y, clampf((d - 0.8) / (HIT_R - 0.8), 0.0, 1.0)), low)
	if p.loud:
		_strike_men(func(q: Vector3) -> bool: return q.distance_to(low) < 2.6, MEN * 0.5)

func _open(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = _walkers()
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _strike_men(under: Callable, amount: float) -> void:
	for b in get_tree().get_nodes_in_group("drowned"):
		if is_instance_valid(b) and not bool(b.get("_dead")) and under.call((b as Node3D).global_position + Vector3.UP):
			var was: String = Main._src
			Main._src = "storm"
			b.take_damage(amount, (b as Node3D).global_position + Vector3.UP * 1.2)
			Main._src = was

# Home, all of it: the last thrown the first back.
func _recall(v: Volley) -> void:
	v.st = 3
	var n := v.shots.size()
	Sfx.play_3d(self, Hos.BUILDINGS[v.set[0]]["at"] + Vector3(0.0, 9.0, 0.0), "hos_recall", 6.0, randf_range(0.95, 1.05), 60.0)
	for i in n:
		for p: Piece in v.shots[i]:
			p.a = p.at
			p.b = p.rest
			p.q0 = p.q
			p.size0 = p.size
			p.dur = randf_range(0.6, 0.85)
			p.t = -(0.75 * float(n - 1 - i) / maxf(n - 1.0, 1.0) + randf() * 0.12)
			p.arc = randf_range(1.0, 4.0)
			p.st = BACK

# ==== the topple ====

# The part of a building someone at `p` is too close to: [building, group, are
# they in its doorway], or nothing.
func too_close(p: Vector3) -> Array:
	var best: Array = []
	var near := NEAR
	for b in Hos.BUILDINGS.size():
		var l := Hos._xf(b).affine_inverse() * p
		for g in Hos.BUILDINGS[b]["groups"].size() - 1:
			var x: Vector2 = hos._group(b, g)
			if l.x > x.x - 0.4 and l.x <= x.y + 0.4 and l.z > -7.0 and l.z < near:
				near = l.z
				best = [b, g, l.z < -0.4]
	return best if best.is_empty() or not _busy(best[0]) else []

func topple(b: int, g: int, inside: bool) -> float:
	var l := Lean.new()
	l.b = b
	l.g = g
	l.inside = inside
	l.base = Hos._xf(b)
	l.x = hos._group(b, g)
	var d: Dictionary = Hos.BUILDINGS[b]
	for c: Hos.Cell in hos._all:
		if c.at.x != b or not c.shown or c.at.y < int(d["groups"][g]) or c.at.y >= int(d["groups"][g + 1]):
			continue
		if c.ty == Kit.ENTRY:
			l.way = c
		elif c.ty != Kit.CROSS and c.at.z < STOREYS:
			l.cells.append(c)
	var over := 0.0 if l.way == null else (_undo_base[b] * l.way.home).origin.x
	for s: Shards.Shard in _sh.of[b]:
		if not s.front or s.at.x <= l.x.x or s.at.x > l.x.y or s.at.y > STOREYS * 4.0:
			continue
		# (how it lies askew when it is down, and where, if it comes down on the doorway)
		var askew := Vector3(randf_range(-1.0, 1.0), randf_range(-0.8, 0.8), randf_range(-0.5, 0.5)) * minf(0.6, 1.5 / s.reach)
		var on := Vector3(lerpf(s.at.x, over, 0.35) + randf_range(-1.5, 1.5), 0.5 + 0.09 * s.at.y + randf_range(0.0, 0.7), randf_range(-6.4, 0.2))
		if inside:
			askew = Vector3(-randf_range(0.7, 1.5), randf_range(-0.6, 0.6), randf_range(-0.7, 0.7))
		l.shards.append([s, askew, on])
		l.high = maxf(l.high, s.top)
	if l.way == null:
		l.inside = false
	_sh.wide(b, true)
	l.glare = _glare(l.base * Vector3((l.x.x + l.x.y) * 0.5, 5.0, -2.5 if inside else 5.5), 24.0)
	_leans.append(l)
	Sfx.play_3d(self, l.base * Vector3((l.x.x + l.x.y) * 0.5, 7.0, 0.5), "hos_topple", 7.0, randf_range(0.94, 1.05), 34.0)
	hos._trickle(l.base * Vector3(l.x.x + 2.0, 8.0, 0.4), LEAN_TELL)
	hos._trickle(l.base * Vector3(l.x.y - 2.0, 8.0, 0.4), LEAN_TELL)
	return LEAN_TELL + LEAN_FALL

func _lean_tick(l: Lean, delta: float) -> void:
	l.t += delta
	var p := _you()
	var sag := 0.02 if l.inside else 0.07              # (how far it has gone by the end of the tell)
	match l.st:
		0:
			var k := smoothstep(0.0, LEAN_TELL * 0.7, l.t)
			for r: Array in l.shards:
				_sh.look(r[0], k)
			l.glare.light_energy = 5.5 * k * (0.86 + 0.14 * sin(l.t * 47.0))
			jolt(l.b, 0.7 * k)
			_set_loose()
			_lay_lean(l, sag * smoothstep(0.25, 1.0, l.t / LEAN_TELL), 0.0)
			hos._shake(0.02 * k)
			if p != null and _under(l, p.global_position):
				p.call("cover_warn", "GET CLEAR")
			if l.t >= LEAN_TELL:
				l.st = 1
				l.t = 0.0
				for c: Hos.Cell in l.cells:
					_unseen(c, true)
				for r: Array in l.shards:
					_sh.look(r[0], 1.0, 0.35, 0.0)
					_sh.light(r[0], 0.0)
		1:
			var u := minf(l.t / LEAN_FALL, 1.0)
			_lay_lean(l, lerpf(sag, 1.0, pow(u, 2.3)), 0.0)
			l.glare.light_energy = 5.5 * (1.0 - smoothstep(0.7, 1.0, u))
			if p != null and _under(l, p.global_position):
				p.call("cover_warn", "GET CLEAR")
			# (what is in the way of a doorway comes down on it sooner than a wall goes over)
			if not l.hit and u >= (0.62 if l.inside else 1.0):
				l.hit = true
				_lean_hits(l)
			if u >= 1.0:
				l.st = 2
				l.t = 0.0
				for r: Array in l.shards:
					_sh.look(r[0], 0.6, 1.0, 0.0)
		2:
			_lay_lean(l, 1.0, smoothstep(0.0, 0.1, l.t))
			if l.t >= DOWN:
				l.st = 3
				l.t = 0.0
				Sfx.play_3d(self, l.base * Vector3((l.x.x + l.x.y) * 0.5, 4.0, 2.0), "hos_recall", 5.0, 1.15, 40.0)
				for r: Array in l.shards:
					_sh.look(r[0], 0.0, 1.0, 0.0)
		3:
			# the same, the other way: up fast, and slowing as it stands
			var u := 1.0 - minf(l.t / UP, 1.0)
			_lay_lean(l, pow(u, 2.3), smoothstep(0.8, 1.0, u))
			if u < 0.35:
				for r: Array in l.shards:
					_sh.look(r[0], 0.0, u / 0.35, 0.0)
			if u <= 0.0:
				for r: Array in l.shards:
					_sh.home(r[0])
				for c: Hos.Cell in l.cells:
					_unseen(c, false)
				if l.way != null:
					l.way.xf = l.way.home
					l.way.mm.set_instance_transform(l.way.i, l.way.home)
				Sfx.play_3d(self, l.base * Vector3((l.x.x + l.x.y) * 0.5, 7.0, 0.0), "hos_knit", 5.0, 0.7, 40.0)
				jolt(l.b, 0.6)
				_sh.wide(l.b, false)
				l.glare.queue_free()
				_leans.erase(l)
				_settled()

# Where each shard of it is, `k` of the way down; `flat`: how far it has settled there.
func _lay_lean(l: Lean, k: float, flat: float) -> void:
	if l.inside:
		# straight down, one on another, in on the doorway
		var fell := k * (l.high + 2.0)
		for r: Array in l.shards:
			var s: Shards.Shard = r[0]
			var on: Vector3 = r[2]
			var y := maxf(s.at.y - fell, on.y)
			var u := clampf((s.at.y - y) / maxf(s.at.y - on.y, 0.6), 0.0, 1.0)
			_sh.place(s, Vector3(lerpf(s.at.x, on.x, u), y, lerpf(s.at.z, on.z, u * u)), Quaternion.from_euler((r[1] as Vector3) * u), lerpf(1.0, minf(3.4 / s.reach, 1.0), u))
			_sh.held(s, 1.0 - u)
		var low := clampf((4.0 - fell) / 3.0, 0.0, 1.0)
		l.way.xf = l.way.home * Transform3D(Basis.from_scale(Vector3(1.0, lerpf(0.24, 1.0, low), 1.0)), Vector3.ZERO)
		l.way.mm.set_instance_transform(l.way.i, l.way.xf)
		return
	# over, about its own foot, opening out as it goes
	var turn := Quaternion(Vector3.RIGHT, k * PI * 0.5)
	for r: Array in l.shards:
		var s: Shards.Shard = r[0]
		var askew: Vector3 = r[1]
		var at := turn * (s.at * Vector3(1.0, 1.0 + STRETCH * k, 1.0))
		at.y += (absf(askew.x) + absf(askew.y)) * s.thin * 0.45 * flat
		_sh.place(s, at, turn * Quaternion.from_euler(askew * (0.35 * k + 0.65 * flat)), 1.0)
		_sh.held(s, 1.0 - 0.85 * k)

# (over: under one of the shards of it, not only somewhere along the wall)
func _under(l: Lean, at: Vector3) -> bool:
	var q := _undo_base[l.b] * at
	if l.inside:
		return q.x > l.x.x - 0.3 and q.x < l.x.y + 0.3 and q.z < 0.4 and q.z > -7.5 and q.y < 4.5
	if q.z < -0.6 or q.y > 4.4:
		return false
	var on := Vector2(q.x, q.z / (1.0 + STRETCH))
	return l.shards.any(func(r: Array) -> bool:
		for e: Vector3 in (r[0] as Shards.Shard).sides:
			if e.x * on.x + e.y * on.y - e.z > 0.6:
				return false
		return true)

func _lean_hits(l: Lean) -> void:
	var p := _you()
	var out := l.base.basis.z
	var mid := l.base * Vector3((l.x.x + l.x.y) * 0.5, 0.6, 0.0 if l.inside else l.high * 0.5)
	Sfx.play_3d(self, mid, "hos_slam", 9.0, randf_range(0.92, 1.04), 50.0)
	var near := 1.0 if p == null else clampf(1.5 - mid.distance_to(p.global_position) / 45.0, 0.3, 1.2)
	hos._shake(0.42 * near)
	var yaw: float = Hos.BUILDINGS[l.b]["yaw"]
	var wide := (l.x.y - l.x.x) * 0.5
	for i in (1 if l.inside else 3):
		var z := 1.0 if l.inside else l.high * (0.2 + 0.36 * i)
		hos._puffs(l.base * Vector3((l.x.x + l.x.y) * 0.5, 0.9, z), 6.2, 7, out * (5.0 if i == 2 or l.inside else 1.0), 2.0, wide, yaw)
	for i in 4:
		var x := lerpf(l.x.x, l.x.y, (i + 0.5) / 4.0)
		var at := l.base * Vector3(x, 0.0, 1.0 if l.inside else l.high * randf_range(0.3, 1.0))
		Wet.burst(get_tree().current_scene, Vector3(at.x, float(hos.level) + 0.1, at.z), Vector3.UP + out * 0.4, 1.3)
		hos.ripple(at, 3.0)
	_strike_men(func(q: Vector3) -> bool: return _under(l, q), MEN)
	if p == null or not _under(l, p.global_position):
		return
	hos._strike_you(FLAT, p.global_position + Vector3(0.0, 2.5, 0.0))
	hos._dust_over(p, 0.6)
	var q := l.base.affine_inverse() * p.global_position
	var side := signf(q.x - (l.x.x + l.x.y) * 0.5)
	p.call("launch", (out * 12.0 if l.inside else out * 5.0 + l.base.basis.x * side * 10.0) + Vector3.UP * 7.0)

# ==== the end of it ====

# He has no hold on it any more. What was in the air falls where it is, the
# light goes out, and the rest comes down after it, for good.
func let_go(secs := 2.4) -> void:
	if st == "gone":
		return
	if st == "rewind" or st == "mend":
		for u in _undo:
			_heal(u.c)
		_undo.clear()
		if st == "rewind":
			_whole()
		while not _mend.is_empty():
			_mend_some()
	st = "gone"
	for v in _volleys:
		_stops(v.set, true)
		for p in v.pieces:
			if p.st != HOME:
				_drop(p)
		v.glare.queue_free()
	_volleys.clear()
	for l in _leans:
		for c: Hos.Cell in l.cells:
			_unseen(c, false)
		for r: Array in l.shards:
			var p := Piece.new()
			p.s = r[0]
			var is_now: Transform3D = _sh.where(p.s)
			p.at = _base[l.b] * is_now.origin
			p.q = _faces[l.b] * is_now.basis.get_rotation_quaternion() * _faces[l.b].inverse()
			p.size = is_now.basis.get_scale().x
			_drop(p)
		l.glare.queue_free()
	_leans.clear()
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		_k = k
		_set_loose(), _k, 0.0, 0.5)
	_carried()
	Sfx.play_2d(self, "hos_open", 2.0, 0.6)
	hos.last_fall(secs, Vector3.ZERO if _you() == null else _you().global_position, true)

# (one that is out: down where it is, there a moment, and under)
func _drop(p: Piece) -> void:
	p.st = FALLING
	p.t = 0.0
	p.a = p.at
	p.q0 = p.q
	p.arc = 0.0
	p.b = Vector3(p.at.x, minf(p.size * p.s.thin * 0.4, p.at.y), p.at.z)
	p.way = Vector3(randf_range(-1.0, 1.0), 0.2, randf_range(-1.0, 1.0)).normalized()
	p.rate = randf_range(-0.8, 0.8)
	_sh.look(p.s, 0.0, 1.0, 0.0)
	_sh.light(p.s, 0.0)
	_sh.held(p.s, 0.0)
	_going.append(p)

func _go_under(delta: float) -> void:
	for p in _going.duplicate():
		if p.st == FALLING:
			_piece_tick(p, delta)
			if p.st == LYING:
				_sh.look(p.s, 0.0, 1.0, 0.0)
				p.t = -randf_range(0.3, 1.1)
			continue
		p.t += delta
		if p.t > 0.0:
			p.at.y -= p.t * 1.8 * delta
			_place(p)
			if p.at.y < -p.size * p.s.reach:
				_sh.bury(p.s)
				_going.erase(p)

# From here on a shard goes the way of the room it was most of: hospital.gd
# takes the place down as it always does, and what it takes down is drawn as this.
var _with: Array = []            # [the room, its shards, the last of its falls that they have had]
func _carried() -> void:
	var out := {}
	for p in _going:
		out[p.s] = true
	for b in Hos.BUILDINGS.size():
		_sh.wide(b, true)
	var riders := _riders(out)
	for c: Hos.Cell in riders:
		_with.append([c, riders[c], null])
	# (the rooms' own fronts are not seen again; what is in behind them is)
	var none := MultiMesh.new()
	Build.props(none, {transform_format = MultiMesh.TRANSFORM_3D, use_custom_data = true, mesh = QuadMesh.new(), instance_count = 1})
	for c: Hos.Cell in hos._all:
		if Shards.covers(c):
			c.mm.set_instance_transform(c.i, Hos.NOWHERE)
			c.mm = none
			c.i = 0
		elif c.ty == Kit.ROOF_I and c.up:
			c.shown = false                    # (nor its roofs, over a front that is away, until they fall)
			hos._put(c)
	for key: Vector2i in hos._rooms:
		(hos._rooms[key] as Node3D).visible = true

func _carry_down() -> void:
	for w: Array in _with:
		var c: Hos.Cell = w[0]
		if c.up or c.past.is_empty():
			continue
		var fl: Hos.Faller = c.past.back()
		if w[2] == fl or fl.t < 0.0:
			continue
		var first := c.past.size() == 1
		if first and fl.t < 0.2:
			for r: Array in w[1]:
				_sh.look(r[0], 0.0, 0.8, 0.0)
				_sh.light(r[0], 0.0)
		_ride(w[1], c, fl, fl.t, first)
		if fl.t >= fl.dur:
			w[2] = fl
			if fl.s1.y < 0.25:
				for r: Array in w[1]:
					_sh.bury(r[0])
