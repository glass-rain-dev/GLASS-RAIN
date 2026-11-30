extends Node3D
# THE HOST's creep: the parasite's floor, spreading over the ground in wet
# red-black tissue veined with a sick green that pulses. It is laid in 2 m
# cells and drawn as one continuous sheet over them (each cell's corners sit on
# the ground and are shared with its neighbours, so there is no seam and no
# step), its edge torn ragged in the shader. It does three things:
#   - you wade in it: a quarter off your speed (player.gd);
#   - standing in it you are as easy to draw a bead on as a man standing still,
#     however you move (bot.gd _track);
#   - the garrison standing in it knits back together (HEAL a second).
# The Host lays it where it rises, where its spores land and where its dead
# melt, and it travels through it underground (host.gd). Your grenades burn it
# off (grenade.gd -> scorch). When the Host dies it all withers.
#
# One field at a time: `Creep.live` is the field in play, or null.

const CELL := 2.0
const MAX_CELLS := 2600            # about a third of a big map, at most
const SLOW := 0.25
const HEAL := 0.05                 # of a man's max health a second, standing in it
const FADE_IN := 0.8
const FADE_OUT := 1.8
const NEVER := 1.0e9

static var live = null             # (untyped: callers reach its own methods)
static var player_on := false      # the player is in it, this tick (bot.gd reads it)

var _cells := {}                   # Vector2i -> [life (-1 lasting), born, dies, seed]
var _corner := {}                  # Vector2i -> the ground's height there (NAN: none)
var _now := 0.0
var _dirty := false
var _build_t := 0.0
var _life_t := 0.0
var _heal_t := 0.0
var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _player: Node3D
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	live = self
	player_on = false
	_rng.randomize()
	_player = get_tree().get_first_node_in_group("player")
	_mi = MeshInstance3D.new()
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = _shader()
	_mi.material_override = _mat
	add_child(_mi)

func _exit_tree() -> void:
	if live == self:
		live = null
		player_on = false

static func _key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

func _mid(k: Vector2i) -> Vector3:
	var h := 0.0
	for c: Vector2i in [k, k + Vector2i(1, 0), k + Vector2i(0, 1), k + Vector2i(1, 1)]:
		h += float(_corner.get(c, 0.0))
	return Vector3((float(k.x) + 0.5) * CELL, h * 0.25, (float(k.y) + 0.5) * CELL)

func _alive(c: Array, grace := 0.3) -> bool:
	return _now >= float(c[1]) + grace and _now < float(c[2])

# Is this point standing in the creep (on it, not on a roof over it)?
func on(p: Vector3) -> bool:
	var k := _key(p)
	var c: Array = _cells.get(k, [])
	if c.is_empty() or not _alive(c):
		return false
	var dy := p.y - _mid(k).y
	return dy > -0.8 and dy < 2.2

func count() -> int:
	return _cells.size()

# Lay creep in a disc round `center`: each cell `d * spread` seconds on (it
# runs outward from the middle), lasting `life` seconds (-1: until it is burnt
# or withers). Returns how many cells were new.
func add_patch(center: Vector3, radius: float, life := -1.0, spread := 0.12) -> int:
	var n := 0
	var r := ceili(radius / CELL)
	var k0 := _key(center)
	var space := get_world_3d().direct_space_state
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var k := k0 + Vector2i(dx, dz)
			var mid := Vector3((float(k.x) + 0.5) * CELL, center.y, (float(k.y) + 0.5) * CELL)
			var d := Vector2(mid.x - center.x, mid.z - center.z).length()
			if d > radius * (0.82 + 0.3 * _rng.randf()):
				continue                       # a ragged edge, not a circle
			if _cells.has(k):
				var c: Array = _cells[k]
				if float(c[2]) < NEVER:          # dying: it takes again
					c[1] = _now
					c[2] = NEVER
					_dirty = true
				if float(c[0]) >= 0.0:
					c[0] = life if life < 0.0 else maxf(float(c[0]), life)
				continue
			if _cells.size() >= MAX_CELLS:
				return n
			# its four corners on the ground, and not up a rock, a wall, a roof
			var ok := true
			var lo := INF
			var hi := -INF
			for c: Vector2i in [k, k + Vector2i(1, 0), k + Vector2i(0, 1), k + Vector2i(1, 1)]:
				if not _corner.has(c):
					var at := Vector3(float(c.x) * CELL, center.y, float(c.y) * CELL)
					var h := _ground(space, at)
					_corner[c] = NAN if h.is_empty() else float(h["position"].y)
				var y := float(_corner[c])
				if is_nan(y):
					ok = false
					break
				lo = minf(lo, y)
				hi = maxf(hi, y)
			if not ok or hi - lo > 1.2 or absf((lo + hi) * 0.5 - center.y) > 1.0 + d * 0.35:
				continue
			_cells[k] = [life, _now + d * spread, NEVER, _rng.randf()]
			_dirty = true
			n += 1
	return n

# The floor under a point: walkable, not a body, not a ledge's underside.
func _ground(space: PhysicsDirectSpaceState3D, at: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 5.0, 0.0), at + Vector3(0.0, -7.0, 0.0), 1)
	var ex: Array[RID] = []
	for i in 4:
		q.exclude = ex
		var h := space.intersect_ray(q)
		if h.is_empty():
			return {}
		var col: Object = h["collider"]
		if col is CharacterBody3D or (col is Node and ((col as Node).is_in_group("bot_part") or (col as Node).is_in_group("shield"))):
			ex.append((col as CollisionObject3D).get_rid())
			continue
		if (h["normal"] as Vector3).y < 0.7:
			return {}
		return h
	return {}

func _kill(c: Array, after := 0.0) -> void:
	if float(c[2]) >= NEVER:
		c[2] = _now + after
		_dirty = true

# Burnt off where a blast goes up.
func scorch(center: Vector3, radius: float) -> void:
	var r := ceili(radius / CELL)
	var k0 := _key(center)
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var k := k0 + Vector2i(dx, dz)
			if not _cells.has(k):
				continue
			var m := _mid(k)
			if Vector2(m.x - center.x, m.z - center.z).length() <= radius and absf(m.y - center.y) < 3.0:
				_kill(_cells[k])

# All of it dies back (its Host is dead).
func wither() -> void:
	for k: Vector2i in _cells:
		_kill(_cells[k], _rng.randf() * 2.5)

# Creep cells' tops within [rmin, rmax] of `p`, nearest first (at most `n`).
func cells_near(p: Vector3, rmin: float, rmax: float, n := 12) -> Array:
	var out: Array = []
	var r := ceili(rmax / CELL)
	var k0 := _key(p)
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var k := k0 + Vector2i(dx, dz)
			if not _cells.has(k) or not _alive(_cells[k], FADE_IN):
				continue
			var at := _mid(k)
			var d := Vector2(at.x - p.x, at.z - p.z).length()
			if d >= rmin and d <= rmax and absf(at.y - p.y) < 4.0:
				out.append(at)
	out.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(p) < b.distance_squared_to(p))
	return out.slice(0, n)

# The cell nearest `p` anywhere in the field (Vector3.INF if there is none).
func nearest(p: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for k: Vector2i in _cells:
		if not _alive(_cells[k], FADE_IN):
			continue
		var at := _mid(k)
		var d := at.distance_squared_to(p)
		if d < bd:
			bd = d
			best = at
	return best

func _physics_process(delta: float) -> void:
	_now += delta
	_mat.set_shader_parameter("now", _now)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	player_on = _player != null and on(_player.global_position)
	# the timed patches run out; the dead are cleared away
	_life_t -= delta
	if _life_t <= 0.0:
		_life_t = 0.5
		var gone: Array[Vector2i] = []
		for k: Vector2i in _cells:
			var c: Array = _cells[k]
			if float(c[2]) < NEVER:
				if _now > float(c[2]) + FADE_OUT:
					gone.append(k)
				continue
			if float(c[0]) >= 0.0 and _now >= float(c[1]):
				c[0] = float(c[0]) - 0.5
				if float(c[0]) <= 0.0:
					_kill(c)
		for k in gone:
			_cells.erase(k)
		if not gone.is_empty():
			_dirty = true
	_build_t -= delta
	if _dirty and _build_t <= 0.0:
		_build_t = 0.2
		_dirty = false
		_build()
	# the garrison in it heals
	_heal_t -= delta
	if _heal_t <= 0.0:
		_heal_t = 0.5
		for b in get_tree().get_nodes_in_group("bots"):
			if not (b is Node3D) or not b.has_method("ally_down") or bool(b.get("_dead")):
				continue
			if not on((b as Node3D).global_position):
				continue
			var mx := float(b.get("_hp_max"))
			b.set("_hp", minf(mx, float(b.get("_hp")) + mx * HEAL * 0.5))

# The sheet: a quad per cell over its four shared corners. Each vertex carries
# its cell's birth and death (UV2: the shader grows and withers it, so this
# runs only when cells come or go) and how much of the corner's neighbourhood
# is creep (COLOR.r: where that falls off, the shader tears the edge).
func _build() -> void:
	var nv := _cells.size() * 4
	if nv == 0:
		_mi.mesh = null
		return
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	v.resize(nv)
	nm.resize(nv)
	uv2.resize(nv)
	col.resize(nv)
	idx.resize(_cells.size() * 6)
	var cover := {}
	var i := 0
	var j := 0
	for k: Vector2i in _cells:
		var c: Array = _cells[k]
		var t := Vector2(float(c[1]), float(c[2]))
		var corners: Array[Vector2i] = [k, k + Vector2i(1, 0), k + Vector2i(1, 1), k + Vector2i(0, 1)]
		for q in 4:
			var ck: Vector2i = corners[q]
			if not cover.has(ck):
				var a := 0
				for o: Vector2i in [ck, ck - Vector2i(1, 0), ck - Vector2i(0, 1), ck - Vector2i(1, 1)]:
					if _cells.has(o):
						a += 1
				cover[ck] = float(a) * 0.25
			v[i + q] = Vector3(float(ck.x) * CELL, float(_corner[ck]) + 0.1, float(ck.y) * CELL)
			nm[i + q] = Vector3.UP
			uv2[i + q] = t
			col[i + q] = Color(float(cover[ck]), float(c[3]), 0.0, 1.0)
		idx[j] = i
		idx[j + 1] = i + 1
		idx[j + 2] = i + 2
		idx[j + 3] = i
		idx[j + 4] = i + 2
		idx[j + 5] = i + 3
		i += 4
		j += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nm
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mi.mesh = m

static var _sh: Shader
static func _shader() -> Shader:
	if _sh != null:
		return _sh
	_sh = Shader.new()
	_sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform float now = 0.0;
varying vec2 wpos;
varying float shown;
varying float cover;
// (a hash without sin(): sin of a map-sized number loses its precision and goes blocky)
float h21(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	const mat2 m = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float a = 0.0;
	float w = 0.55;
	for (int i = 0; i < 3; i++) { a += w * vn(p); p = m * p * 2.03 + 3.1; w *= 0.5; }
	return a / 0.9625;
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	// grown in from its birth, withered from its death
	shown = smoothstep(UV2.x, UV2.x + 0.8, now) * (1.0 - smoothstep(UV2.y, UV2.y + 1.8, now));
	cover = COLOR.r;
}
void fragment() {
	float edge = fbm(wpos * 0.45) * 0.6 + fbm(wpos * 1.3 + 7.0) * 0.4;
	// the sheet stops a ragged way in from where the creep runs out, and
	// shrinks back to nothing as it grows in or dies
	ALPHA = step(0.4 + (edge - 0.5) * 0.75, cover * shown);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float n = fbm(wpos * 0.55);
	float f1 = fbm(wpos * 0.3 + 5.3);
	float f2 = fbm(wpos * 0.85 + 1.7);
	float w1 = fwidth(f1);
	float w2 = fwidth(f2);
	float v = 1.0 - smoothstep(w1 * 0.6, w1 * 2.2, abs(f1 - 0.5));
	float v2 = 1.0 - smoothstep(w2 * 0.4, w2 * 1.6, abs(f2 - 0.5));
	vec3 flesh = mix(vec3(0.07, 0.012, 0.018), vec3(0.24, 0.045, 0.05), n * n);
	ALBEDO = mix(flesh, vec3(0.05, 0.08, 0.02), max(v, v2 * 0.4) * 0.6);
	ROUGHNESS = 0.22 + 0.3 * n;
	SPECULAR = 0.5;
	// lumped like wet tissue (one world-space normal: no seams)
	vec2 e = vec2(0.06, 0.0);
	vec2 g = vec2(fbm(wpos * 0.8 + e.xy) - fbm(wpos * 0.8 - e.xy), fbm(wpos * 0.8 + e.yx) - fbm(wpos * 0.8 - e.yx));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-g.x * 3.0, 1.0, -g.y * 3.0)), 0.0)).xyz);
	float pulse = 0.55 + 0.45 * sin(now * 2.2 - n * 9.0);
	EMISSION = vec3(0.6, 0.95, 0.25) * (v * 0.7 + v2 * 0.18) * pulse * 0.6;
}
"""
	return _sh
