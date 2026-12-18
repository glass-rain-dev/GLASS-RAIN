extends Node
# Egret's end (2026-12-07, asked for: the user's scene, "with integrated
# actions"). The Behemoth's last life gone in the story, it does not come down:
# it hangs dead in the sky (behemoth.gd beaten) and main hands it here
# (egret_beaten). You are taken, as the ending takes you (player.gd puppet: the
# gun lowered and put away, your head turned for you), and Egret talks
# (Cutscene.behemoth_defeat_a), until the sky shakes and THE RAIN is there out
# of nothing in front of its head: dozens of icicles, his risen hail's, driven
# into its face (behemoth.gd reel), then his lance through its neck (behead).
# He comes before you and Daybreak talks to him (behemoth_defeat_b; he says
# nothing). He raises his hands, the lightning comes down and the storm is a
# step worse there and then (main storm_up_live), he screams, and in another
# flash he is gone. The hull falls with that (behemoth.gd fall) and goes up
# where it hits; Daybreak reports to Magdelaine (Cutscene.behemoth_defeat_c,
# 2026-12-17); then you are given back to yourself, the gun drawn, and the
# wave ends as it would have (main egret_done: the card, the pod).
#
# By state (_st): take -> talk_a -> shake -> appear (the icicles form) ->
# volley -> lance -> after -> talk_b -> raise -> scream -> fall -> call -> give.

const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Build = preload("res://scripts/build.gd")
const Cutscene = preload("res://scripts/cutscene.gd")
const Rain = preload("res://scripts/rain.gd")
const Main = preload("res://scripts/main.gd")

const TAKE := 2.0             # the gun lowered, your head brought round onto it, before it speaks
const TAKE_MAX := 7.0         # ...or longer, while it comes round to where you can see it (never more than this)
# where it may hold, nearest and lowest first: [how far off you (flat), how far
# under the height it fought at]. Near and low, its head is some 15 m off you
# and the scene is seen; far and high it was a shape in the rain
const HOLDS := [[34.0, 8.0], [40.0, 8.0], [34.0, 4.0], [40.0, 4.0], [46.0, 4.0], [46.0, 0.0], [54.0, 0.0]]
const RINGS := [5.0, 10.0, 15.0]     # how far a blink may move you to where it can be seen
const SHAKE := 1.5            # the sky shaking before he is there
const SHARDS := 36            # the icicles
const FORM := 0.9             # ...forming round him, in jerks
const VOLLEY := 1.0           # ...all of them driven in over this
const FLY := 0.16             # ...each one's flight
const LANCE_TELL := 0.75      # the lance grown at his wrist, beside its neck
const RUSH := 0.18            # ...and through
const AFTER := 1.7            # the head going down, then him before you
const STAND := 8.0            # how far off you he comes to hang
const LANE := 6.5             # how far either side of its neck his lance runs (out past its head, so he is seen both sides)
const RAISE := 1.1            # his hands up before the lightning
const SCREAM := 1.7           # ...the scream, before the flash that takes him
const FALL_MAX := 14.0        # the hull down (or this, whatever happens)
const GIVE := 1.2             # after it hits, you are yours again

var hull: Node3D              # (main sets it, before add_child)

var _p: CharacterBody3D
var _cam: Camera3D
var _rain: Node3D
var _st := ""
var _t := 0.0
var _hidden: Array = []       # the HUD's layers put away for it, to show again
var _layer: CanvasLayer
var _white: ColorRect
var _shards: Array = []       # {node, len, from, at (in the head's space), go, done}
var _f := Vector3.FORWARD     # level, from you toward its head
var _r := Vector3.RIGHT       # level, your right as you face it
var _neck := Vector3.ZERO
var _crossed := false
var _down_t := -1.0           # how long since the hull went up
var _black: ColorRect
var _blink := Vector3.INF     # where you are put, out of the black, to see it from (_frame)
var _blinked := false

func _ready() -> void:
	_p = get_tree().get_first_node_in_group("player") as CharacterBody3D
	_cam = _p.get("_cam")
	_layer = CanvasLayer.new()
	_layer.layer = 110            # (under a cutscene's, over the rest)
	add_child(_layer)
	_white = ColorRect.new()
	Build.props(_white, {
		color = Color(0.92, 0.95, 1.0, 0.0), mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0,
		anchor_bottom = 1.0,
	})
	_layer.add_child(_white)
	_black = ColorRect.new()
	Build.props(_black, {
		color = Color(0.0, 0.0, 0.0, 0.0), mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0,
		anchor_bottom = 1.0,
	})
	_layer.add_child(_black)
	_take()
	_frame()
	_go("take")

func _go(st: String) -> void:
	_st = st
	_t = 0.0

# ---- you are taken ----

func _take() -> void:
	_p.set("puppet", true)
	_p.set("puppet_pause", true)
	_p.set("puppet_go", Vector3.ZERO)
	# nothing of the fight on the screen (the storm's own flash and frost stay)
	for cl in get_tree().current_scene.find_children("*", "CanvasLayer", true, false):
		if cl != _layer and (cl as CanvasLayer).visible and not _in_storm(cl):
			(cl as CanvasLayer).visible = false
			_hidden.append(cl)
	var hand: Node3D = _p.get("_hand")
	var tw := create_tween()
	tw.tween_property(hand, "position", Vector3(0.1, -0.6, 0.22), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(hand, "rotation", Vector3(-1.0, 0.25, 0.35), 0.55)
	tw.tween_callback(func() -> void: _p.call("disarm"))

func _in_storm(n: Node) -> bool:
	var a := n.get_parent()
	while a != null:
		if a.is_in_group("storm"):
			return true
		a = a.get_parent()
	return false

# Somewhere its head can be seen from, from your eye: a bearing off you and a
# distance for it to hold at (behemoth.gd hang_at), its own bearing first and
# the nearest after; and if there is none from where you stand (under a roof,
# hard against a wall), the nearest place on the navmesh round you that has
# one, where a blink puts you. With none anywhere it holds where it stopped.
func _frame() -> void:
	var pp := _p.global_position
	var eye := _cam.global_position - pp
	var cur := Vector3(hull.global_position.x - pp.x, 0.0, hull.global_position.z - pp.z)
	cur = cur.normalized() if cur.length() > 0.5 else Vector3.FORWARD
	var spots: Array[Vector3] = [pp]
	var map := _p.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		for r: float in RINGS:
			for k in 8:
				var a := TAU * float(k) / 8.0 + r * 0.3
				var want := pp + Vector3(cos(a), 0.0, sin(a)) * r
				var q := NavigationServer3D.map_get_closest_point(map, want)
				if Vector2(q.x - want.x, q.z - want.z).length() < 1.5 and absf(q.y - pp.y) < 2.5:
					spots.append(q)
	var y0: float = hull.call("hang_y")
	for spot in spots:
		var e := spot + eye
		for hold: Array in HOLDS:
			for k in 16:
				var dir := cur.rotated(Vector3.UP, float(int((k + 1) / 2.0)) * TAU / 16.0 * (1.0 if k % 2 == 0 else -1.0))
				var at := spot + dir * float(hold[0])
				at.y = maxf(y0 - float(hold[1]), spot.y + 16.0)      # (its head never lower than about your eye)
				var head: Vector3 = hull.call("head_when", at, spot)
				var side := (head - e).cross(Vector3.UP).normalized()
				if _clear(e, head) and _clear(e, head.lerp(e, 0.5) + side * 2.8) and _clear(e, head + Vector3.UP * 3.0) \
						and bool(hull.call("fits", at, spot)):
					hull.call("hang_at", dir, float(hold[0]), at.y)
					if spot != pp:
						_blink = spot
					return

# Out of the black at the place _frame found.
func _blink_tick() -> void:
	if _blink == Vector3.INF:
		return
	if not _blinked:
		_black.color.a = clampf(_t / 0.3, 0.0, 1.0)
		if _t >= 0.35:
			_blinked = true
			_p.global_position = _blink + Vector3.UP * 0.05
			_p.velocity = Vector3.ZERO
			_p.call("force_look", _head())
	else:
		_black.color.a = clampf(1.0 - (_t - 0.6) / 0.4, 0.0, 1.0)

# Nothing in the way from `a` to `b` but men and drones (they move).
func _clear(a: Vector3, b: Vector3) -> bool:
	var ex: Array[RID] = [_p.get_rid()]
	if is_instance_valid(hull):
		ex.append((hull as CollisionObject3D).get_rid())
	var space := _p.get_world_3d().direct_space_state
	for i in 6:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, ex))
		if hit.is_empty():
			return true
		var c: Object = hit.get("collider")
		if c is Node and ((c as Node).is_in_group("bots") or (c as Node).is_in_group("bot_part")) and c is CollisionObject3D:
			ex.append((c as CollisionObject3D).get_rid())
			continue
		return false
	return true

# You are yours again: the gun, the HUD, the fight's end.
func _give() -> void:
	for cl in _hidden:
		if is_instance_valid(cl):
			(cl as CanvasLayer).visible = true
	_p.set("puppet", false)
	_p.set("puppet_pause", false)
	_p.call("rearm")
	if is_instance_valid(_rain):
		_rain.queue_free()
	get_tree().call_group("game", "egret_done")
	queue_free()

func _talk(lines: Array, then: String) -> void:
	var c: Node = Cutscene.play(get_tree(), lines)
	c.connect("finished", func() -> void:
		if is_inside_tree():
			_go(then))

# ---- each frame ----

func _process(delta: float) -> void:
	_t += delta
	if not is_instance_valid(hull) and _st != "fall" and _st != "call" and _st != "give":
		_go("fall")                     # (it went some other way: hand back)
	match _st:
		"take":
			_blink_tick()
			_look(_head(), 3.0, delta)
			if (_t >= TAKE and bool(hull.call("settled"))) or _t >= TAKE_MAX:
				_talk(Cutscene.behemoth_defeat_a(), "shake")
				_go("talk_a")
		"talk_a", "talk_b":
			pass
		"shake":
			_shake_tick(delta)
		"appear":
			_appear_tick(delta)
		"volley":
			_volley_tick(delta)
		"lance":
			_lance_tick(delta)
		"after":
			_after_tick(delta)
		"raise":
			_raise_tick(delta)
		"scream":
			_scream_tick(delta)
		"fall":
			_fall_tick(delta)

func _head() -> Vector3:
	return hull.call("head_point") if is_instance_valid(hull) else _cam.global_position + Vector3.FORWARD

func _look(at: Vector3, rate: float, delta: float) -> void:
	_p.call("look_toward", at, rate, delta)

func _flash(a: float, secs: float) -> void:
	var tw := create_tween()
	tw.tween_property(_white, "color:a", a, 0.04)
	tw.tween_property(_white, "color:a", 0.0, secs)

func _light(at: Vector3, energy: float, secs: float) -> void:
	var l := OmniLight3D.new()
	Build.props(l, {light_color = Color(0.62, 0.82, 1.0), light_energy = energy, omni_range = 30.0, omni_attenuation = 1.2})
	get_tree().current_scene.add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, secs)
	tw.tween_callback(l.queue_free)

func _shake(a: float) -> void:
	_p.call("add_shake", a)

# ---- the sky shakes ----

func _shake_tick(delta: float) -> void:
	if _t <= delta * 1.5:
		Sfx.play_2d(self, "wyn_quake", 2.0, 0.6)
		Sfx.play_2d(self, "thunder", 0.0, 0.55)
	if randf() < delta * 10.0:
		_shake(0.12)
	_look(_head(), 3.0, delta)
	if _t >= SHAKE:
		_appear()

# ---- out of nothing, in front of its head ----

func _appear() -> void:
	var h := _head()
	var e := _cam.global_position
	_f = Vector3(h.x - e.x, 0.0, h.z - e.z)
	_f = _f.normalized() if _f.length() > 0.1 else Vector3.FORWARD
	_r = _f.cross(Vector3.UP).normalized()
	# halfway down your line to its head and a little right of it, his chest on the line
	var at := h.lerp(e, 0.5) + _r * 2.8 + Vector3(0.0, -2.3, 0.0)
	_rain = Rain.new()
	_rain.set("actor", true)
	get_tree().current_scene.add_child(_rain)
	_rain.global_position = at
	_face(h)
	_rain.call("_set_pose", "hail")
	_rain.set("_flicker", 4)
	var chest: Vector3 = _rain.call("_chest_c")
	_flash(0.35, 0.4)
	_light(chest, 9.0, 0.7)
	Sfx.play_3d(self, chest, "rain_solid", 8.0, 0.9)
	Sfx.play_3d(self, chest, "rain_dart", 6.0, 0.8)
	_shake(0.3)
	_form(chest, h)
	Sfx.play_2d(self, "rain_hail_form", 4.0, 1.0)
	(_rain.get("_m_eye") as StandardMaterial3D).albedo_color = Rain.TELL_COL["barrage"]
	_go("appear")

# He turns on `at` (his redraw snaps him round to it).
func _face(at: Vector3) -> void:
	var d := at - _rain.global_position
	_rain.set("_face_lock", true)
	_rain.set("_yaw", atan2(-d.x, -d.z))

# The icicles, all round him in a fan off the line to its head, each laid on
# its own point on the head's face.
func _form(chest: Vector3, h: Vector3) -> void:
	var g := (h - chest).normalized()
	var u := g.cross(Vector3.UP).normalized()
	var v := u.cross(g)
	var mat: Material = _rain.get("_m_ice")
	var cone := CylinderMesh.new()
	Build.props(cone, {top_radius = 0.17, bottom_radius = 0.0, height = 1.0, radial_segments = 5, rings = 1, material = mat})
	var head: Node3D = hull.call("head_node")
	for i in SHARDS:
		var a := TAU * float(i) / float(SHARDS) + randf_range(-0.12, 0.12)
		var rad := randf_range(1.6, 4.2)
		var from := chest + (u * cos(a) + v * sin(a) * 0.8) * rad - g * randf_range(0.3, 2.2)
		var n := Node3D.new()
		get_tree().current_scene.add_child(n)
		var length := randf_range(1.6, 2.9)
		var mi := MeshInstance3D.new()
		Build.props(mi, {
			mesh = cone, scale = Vector3(1.0, length, 1.0), position = Vector3(0.0, length * 0.5, 0.0),
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		})
		n.add_child(mi)              # (its point at the node, the ice behind it)
		var at := head.to_local(hull.call("head_hit_point"))
		var eye := i == 10 or i == 17               # (two of them through its eyes, halfway through)
		if eye:
			at = Vector3(-1.2 if i == 10 else 1.2, 0.8, 2.5)
		n.global_position = from
		_point(n, head.to_global(at) - from, 0.05)
		_shards.append({"node": n, "len": length, "from": from, "at": at,
			"go": FORM * 0.15 + float(i) / float(SHARDS) * VOLLEY * 0.75 + randf_range(0.0, 0.08), "done": false, "eye": eye})

# `n` pointed along `dir` (its point leads), grown to `k` of its length.
func _point(n: Node3D, dir: Vector3, k: float) -> void:
	var y := -dir.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	n.global_basis = Basis(x, y * maxf(k, 0.05), x.cross(y))

func _appear_tick(delta: float) -> void:
	_look((_rain.call("_chest_c") as Vector3).lerp(_head(), 0.45), 3.0, delta)
	var k := floorf(clampf(_t / FORM, 0.0, 1.0) * 6.0) / 6.0      # in jerks, as his hail grows
	var head: Node3D = hull.call("head_node")
	for s: Dictionary in _shards:
		var n: Node3D = s["node"]
		_point(n, head.to_global(s["at"]) - n.global_position, k)
	if _t >= FORM:
		_rain.call("_set_pose", "barrage_cast")
		Sfx.play_2d(self, "rain_hail", 2.0, 1.1)
		_shake(0.25)
		_go("volley")

# ---- driven into its face ----

func _volley_tick(delta: float) -> void:
	_look((_rain.call("_chest_c") as Vector3).lerp(_head(), 0.6), 3.5, delta)
	var head: Node3D = hull.call("head_node")
	var left := 0
	var hits := 0
	for s: Dictionary in _shards:
		if s["done"]:
			continue
		left += 1
		var n: Node3D = s["node"]
		var to := head.to_global(s["at"])
		var u := (_t - float(s["go"])) / FLY
		if u <= 0.0:
			_point(n, to - n.global_position, 1.0)
			continue
		if u < 1.0:
			var from: Vector3 = s["from"]
			n.global_position = from.lerp(to, u * u)
			_point(n, to - from, 1.0)
			continue
		# in: the point buried a third of the ice deep, left standing in it
		var dir := (to - (s["from"] as Vector3)).normalized()
		n.global_position = to + dir * float(s["len"]) * 0.33
		_point(n, dir, 1.0)
		var xf := n.global_transform
		n.get_parent().remove_child(n)
		head.add_child(n)
		n.global_transform = xf
		s["done"] = true
		hits += 1
		Fx.impact(get_tree().current_scene, to, -dir, Rain.ICE_TINT, 0.9, false, false)
		if s["eye"]:
			hull.call("pierce_eye", to)
		if randf() < 0.45:
			Sfx.play_3d(self, to, "rain_shell", 1.0, randf_range(0.85, 1.15))
		# knocked back off its aim, and toward where it came from
		var side := signf(head.global_basis.x.dot(dir))
		hull.call("reel", Vector3(-randf_range(0.25, 0.55), side * randf_range(0.15, 0.4), randf_range(-0.3, 0.3)))
	if hits > 0:
		_shake(0.06 * float(hits))
	if left == 0 and _t >= VOLLEY + 0.35:
		_lance_begin()

# ---- through its neck ----

func _lance_begin() -> void:
	_neck = hull.call("neck_point")
	_rain.global_position = _lane(1.0)
	_face(_neck)
	_rain.set("_flicker", 2)
	_rain.call("_set_pose", "spear_tell")
	var spear: Node3D = _rain.get("_spear")
	spear.visible = true
	spear.scale = Vector3(1.6, 0.05, 1.6)
	(_rain.get("_m_eye") as StandardMaterial3D).albedo_color = Rain.TELL_COL["spear"]
	Sfx.play_3d(self, _rain.call("_chest_c"), "rain_dart", 5.0, 1.0)
	Sfx.play_3d(self, _rain.call("_chest_c"), "rain_tell_spear", 7.0, 0.9)
	_crossed = false
	_go("lance")

func _lance_tick(delta: float) -> void:
	_look(_neck, 4.0, delta)
	var spear: Node3D = _rain.get("_spear")
	if _t < LANCE_TELL:
		# the blade grown at his wrist in jerks, long enough to go through it
		spear.scale = Vector3(1.6, maxf(floorf(_t / LANCE_TELL * 5.0) / 5.0, 0.05) * 2.6, 1.6)
		return
	spear.scale = Vector3(1.6, 2.6, 1.6)
	if _rain.get("_pose") != "spear_rush":
		_rain.call("_set_pose", "spear_rush")
		Sfx.play_3d(self, _neck, "rain_spear", 10.0, 0.85)
	var u := clampf((_t - LANCE_TELL) / RUSH, 0.0, 1.0)
	_rain.global_position = _lane(1.0).lerp(_lane(-1.0), u)
	if u >= 0.5 and not _crossed:
		_crossed = true
		hull.call("behead", -_r)
		_flash(0.25, 0.3)
		_light(_neck, 6.0, 0.5)
		_shake(0.6)
	if u >= 1.0:
		_go("after")

# His lance's run, either side of its neck: at the neck's height, and a
# little toward you of it, over the top of its face (seen from under it the
# neck itself is behind its head).
func _lane(side: float) -> Vector3:
	return _neck + _r * LANE * side - _f * 2.5 + Vector3(0.0, -2.2, 0.0)

# ---- the head goes down; he comes before you ----

func _after_tick(delta: float) -> void:
	if _t < 1.1:
		_look(_head(), 5.0, delta)      # (the head, falling)
		if _t >= 0.4 and (_rain.get("_spear") as Node3D).visible:
			(_rain.get("_spear") as Node3D).visible = false
			_rain.call("_set_pose", "float_c")
			(_rain.get("_m_eye") as StandardMaterial3D).albedo_color = Rain.EYE
		return
	if _rain.get("_face_lock"):
		# a dart: here, a few metres before you, turned on you
		_rain.global_position = _before_you()
		_rain.set("_face_lock", false)
		_rain.set("_flicker", 2)
		_rain.call("_set_pose", "float")
		Sfx.play_3d(self, _rain.call("_chest_c"), "rain_dart", 6.0, 0.9)
	_look(_rain.call("_head_c"), 3.0, delta)
	if _t >= AFTER:
		_talk(Cutscene.behemoth_defeat_b(), "raise")
		_go("talk_b")

# Where he hangs before you: on a floor on your level, STAND off (or nearer)
# toward where its head was, or turned off that line as little as will do, and
# all of him in sight from your eye.
func _before_you() -> Vector3:
	var pp := _p.global_position
	var e := _cam.global_position
	var space := _p.get_world_3d().direct_space_state
	for ang: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.6, -1.6, 2.2, -2.2]:
		for d: float in [STAND, 8.0, 6.0]:
			var at := pp + _f.rotated(Vector3.UP, ang) * d
			if is_instance_valid(hull) and Vector2(at.x - _head().x, at.z - _head().z).length() < 7.0:
				continue               # (not behind its head, down on the roof)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 4.0, 1, [_p.get_rid()]))
			if hit.is_empty() or absf((hit.position as Vector3).y - pp.y) > 2.5:
				continue
			var g: Vector3 = hit.position
			if _clear(e, g + Vector3.UP * 2.6) and _clear(e, g + Vector3.UP * 0.8):
				return g + Vector3.UP * Rain.HOVER
	return pp + _f * STAND

# ---- the storm called up, and he is gone ----

func _raise_tick(delta: float) -> void:
	if _t <= delta * 1.5:
		_rain.call("_set_pose", "barrage_tell")
		(_rain.get("_m_eye") as StandardMaterial3D).albedo_color = Color(1.0, 1.0, 1.0)
		Sfx.play_3d(self, _rain.call("_chest_c"), "rain_tell_barrage", 6.0, 0.8)
	_look(_rain.call("_head_c") + Vector3.UP * 0.6, 3.0, delta)
	if _t >= RAISE:
		_flash(0.85, 1.0)
		_light(_rain.call("_chest_c") + Vector3.UP * 6.0, 14.0, 1.2)
		get_tree().call_group("game", "storm_up_live")
		_ground_drones()
		Sfx.play_2d(self, "thunder", 8.0, 0.8)
		_shake(0.55)
		_rain.set("_ph", 1)             # (his rain goes up, with the rest)
		_rain.call("_set_pose", "scream")
		Sfx.play_2d(self, "rain_scream", 6.0, 1.0)
		_go("scream")

# The storm takes everything still flying (2026-12-09, asked for: "kill all
# remaining drones on the egret fight when rain does his storm"): the Behemoth's
# hunters and minelayers go down sparking where they are (Main._src "storm": no
# kill of yours, bot.gd _die).
func _ground_drones() -> void:
	Main._src = "storm"
	for b in get_tree().get_nodes_in_group("bots"):
		if b.get("is_gargoyle") == true and b.get("_dead") != true and b.has_method("take_damage"):   # (== true: a Mangler or the hull has no is_gargoyle, and bool(null) stopped the loop)
			b.call("take_damage", 1.0e6, (b as Node3D).global_position)
	Main._src = ""

func _scream_tick(delta: float) -> void:
	_look(_rain.call("_head_c"), 3.0, delta)
	if randf() < delta * 8.0:
		_shake(0.1)
	if _t >= SCREAM:
		_flash(0.9, 0.9)
		_light(_rain.call("_chest_c"), 12.0, 0.8)
		Sfx.play_2d(self, "thunder", 6.0, 0.95)
		_rain.queue_free()
		_rain = null
		if is_instance_valid(hull):
			hull.call("fall")
		_go("fall")

# ---- the hull goes down; you are yours again ----

func _fall_tick(delta: float) -> void:
	if is_instance_valid(hull):
		_look(hull.global_position + Vector3.DOWN * 3.0, 1.6, delta)
		if _t < FALL_MAX:
			return
	if _down_t < 0.0:
		_down_t = 0.0
	_down_t += delta
	if _down_t >= GIVE:
		# Magdelaine on the line first (Cutscene.behemoth_defeat_c, 2026-12-17), then yours again
		_go("call")
		var c: Node = Cutscene.play(get_tree(), Cutscene.behemoth_defeat_c())
		c.connect("finished", func() -> void:
			if is_inside_tree():
				_go("give")
				_give())
