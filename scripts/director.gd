extends RefCounted
# The fight director: who gets to really shoot at you right now.
#
# Every enemy that can see you fires at its own pace. That never changes: a
# horde fills the air. What the director rations is the aimed fire. It holds a
# handful of threat tokens, a few on the first maps and more as the stages
# climb, and hands them to enemies you can see, preferring the nearer ones,
# the ones nearer the middle of your view and the ones that have waited
# longest. A token holder leads you and tightens onto you; everyone else lays
# down pressure fire at where you were a moment ago, which still lands if you
# stand in it (see bot.gd: _shot_dir). Tokens are held for a few seconds and
# then passed on, so the real threat keeps coming from new angles, and nothing
# behind you or off the edge of your screen ever holds one.
#
# Heavy hitters cost more than one token: a brute's shell, a sniper's round and
# a mortar each take two.

const EVERY := 120            # ms between reshuffles
const HOLD := 2.6             # seconds a token is held
const REST := Vector2(0.5, 1.2)   # before the same enemy can hold one again
const ON_SCREEN := 0.5        # cos of the half-angle that counts as in view (60 degrees: the edge of the screen and a little past)

static var _last := -100000

# The number of threat tokens at a stage.
static func budget(stage: int) -> int:
	return mini(3 + int(float(stage) * 0.75), 10)

# Reshuffle (at most every EVERY ms, whoever calls first). Bots without the
# token interface (bosses) are ignored.
static func tick(tree: SceneTree, player: Node3D, stage: int) -> void:
	var now := Time.get_ticks_msec()
	if now - _last < EVERY or player == null:
		return
	_last = now
	var cam: Camera3D = player.get("_cam")
	if cam == null:
		return
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var used := 0
	var cands: Array = []
	for b in tree.get_nodes_in_group("bots"):
		if not b.has_method("token_cost"):
			continue
		var cost: int = b.token_cost()
		var chest: Vector3 = (b as Node3D).global_position + Vector3(0.0, 1.1, 0.0)
		var to := chest - eye
		var dist := to.length()
		var on := dist > 0.01 and fwd.dot(to / dist) > ON_SCREEN
		b.set("_on_screen", on)
		var can: bool = cost > 0 and not bool(b.get("_dead")) and bool(b.get("_can_see")) and dist < float(b.token_range())
		if bool(b.get("_token")):
			if not can or not on or float(b.get("_token_t")) <= 0.0:
				b.set("_token", false)
				b.set("_token_rest", randf_range(REST.x, REST.y))
				b.set("_token_wait", 0.0)
			else:
				used += cost
			continue
		if can and on and float(b.get("_token_rest")) <= 0.0:
			var centre := clampf((fwd.dot(to / dist) - ON_SCREEN) / (1.0 - ON_SCREEN), 0.0, 1.0)
			var score := centre + (1.0 - clampf(dist / 60.0, 0.0, 1.0)) * 0.8 \
				+ clampf(float(b.get("_token_wait")) / 4.0, 0.0, 1.0) * 1.2 + randf() * 0.3
			cands.append([score, b, cost])
	cands.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
	var cap := budget(stage)
	for c in cands:
		if used + int(c[2]) > cap:
			continue
		var b: Node = c[1]
		b.set("_token", true)
		b.set("_token_t", HOLD * randf_range(0.85, 1.15))
		used += int(c[2])
