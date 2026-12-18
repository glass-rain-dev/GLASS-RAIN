extends RefCounted
# The shoreline's kit.
#
# The beach used to be a slab of sand, a box of dune on it and a box of cliff
# behind, with step ramps up the box. Now the ground is one sculpted height
# field: the wet shelf running out under the sea, the open sand rising gently
# off the tide line, then two terraces, a dune bench and a rock bluff above it,
# each fronted by a scarp and cut by gullies where the sand has blown through
# (the ways up), with a timber stair up the bluff in the middle. The headlands
# carry a cliff path along each flank, climbing seaward to a lookout over the
# beach, and behind everything the walls rise out of reach. h() is the one
# truth about the ground: the mesh, its collider, the spawns and every rock and
# tuft are placed from it.
#
# Also here: the ground's shader (sand, wet sand, wrack, sea rock and dune grass
# blended by height and slope), the sea, sea rock, palms, and the wreck's hull.
const Build = preload("res://scripts/build.gd")

const X0 := -56.0
const X1 := 56.0
# (±72 until 2026-12-15, asked for: the beach made narrower along the shore; the
# headlands and walls came in 16 m a side and the outer stretch of sand went)
const Z0 := -48.0
const Z1 := 80.0
const SEA := -0.25          # the water's surface
const T1 := 6.0             # the dune bench
const T2 := 13.0            # the bluff
# the ways up through each scarp: gullies [x, half-width]
const GULLY1 := [[-38.0, 4.5], [-12.0, 5.5], [14.0, 5.5], [38.0, 4.5]]
const GULLY2 := [[-28.0, 4.5], [0.0, 3.6], [30.0, 4.5]]
# ground levelled for what stands on it [x, z, radius, height]
const FLAT := [[-34.0, 40.0, 8.5, 6.3], [34.0, 40.0, 8.5, 6.3], [16.0, 60.0, 8.5, 13.3], [-36.0, 60.5, 9.0, 13.3], [-22.0, 62.0, 9.0, 13.3]]

static var _n: FastNoiseLite
static var _g: FastNoiseLite

static func _noise() -> FastNoiseLite:
	if _n == null:
		_n = FastNoiseLite.new()
		Build.props(_n, {
			seed = 808, noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, frequency = 0.035, fractal_octaves = 3,
		})
	return _n

# Where the dune grass holds (0..1): patches on the gentle high ground.
static func grass_noise(x: float, z: float) -> float:
	if _g == null:
		_g = FastNoiseLite.new()
		Build.props(_g, {
			seed = 909, noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, frequency = 0.05, fractal_octaves = 3,
		})
	return _g.get_noise_2d(x, z)

# The toe of each scarp, wandering along the beach. The bluff runs straight
# where the stair goes up it.
static func edge1(x: float) -> float:
	return 29.5 + 2.2 * sin(x * 0.071 + 0.8) + 1.2 * sin(x * 0.19 + 2.0)

static func edge2(x: float) -> float:
	var wig := 2.6 * sin(x * 0.055 + 2.3) + 1.0 * sin(x * 0.23 + 0.4)
	return 50.0 + wig * smoothstep(5.0, 12.0, absf(x))

static func gully(x: float, list: Array) -> float:
	var g := 0.0
	for e in list:
		g = maxf(g, smoothstep(float(e[1]), float(e[1]) * 0.35, absf(x - float(e[0]))))
	return g

static func h(x: float, z: float) -> float:
	var n := _noise()
	# the beach: the wet shelf running out under the water, then the dry sand
	# rising gently off the tide line, humped a little
	# (the tide line wanders: shallow bays and low points along the beach)
	var zb := z + 2.6 * sin(x * 0.045 + 0.7) + 1.4 * sin(x * 0.13 + 2.1) + n.get_noise_2d(x * 0.5, 77.0) * 1.5
	var y: float
	if zb < -18.0:
		y = lerpf(-1.0, 0.0, smoothstep(-36.0, -18.0, zb))
		y = lerpf(-4.0, y, smoothstep(-45.0, -37.0, z))
	else:
		y = (zb + 18.0) * 0.028
	y += n.get_noise_2d(x, z) * 0.35 * smoothstep(-16.0, -6.0, z)
	# the dune bench: a sandstone scarp, the gullies easing it to a slope
	var w1 := lerpf(1.9, 8.0, gully(x, GULLY1))
	var t1 := T1 + 0.55 + 0.65 * n.get_noise_2d(x * 1.3 + 211.0, z * 1.3)
	var e1 := edge1(x)
	y = lerpf(y, t1, smoothstep(e1 - w1, e1 + w1, z))
	# the bluff: a rock face, likewise cut
	var w2 := lerpf(1.5, 8.5, gully(x, GULLY2))
	var t2 := T2 + 0.4 + 0.5 * n.get_noise_2d(x * 1.1 - 97.0, z * 1.1)
	var e2 := edge2(x)
	y = lerpf(y, t2, smoothstep(e2 - w2, e2 + w2, z))
	for f in FLAT:
		var d := Vector2(x - float(f[0]), z - float(f[1])).length()
		y = lerpf(y, float(f[3]), smoothstep(float(f[2]), float(f[2]) * 0.6, d))
	# the headlands: a path along each flank, climbing seaward off the bench to
	# a lookout, and the walls beyond it
	var s := absf(x)
	var ledge := T1 + maxf(0.0, 30.0 - z) * 0.16
	var shelf := smoothstep(41.0, 44.5, s + n.get_noise_2d(z * 2.0, s) * 0.8) * smoothstep(-15.0, -10.5, z)
	y = lerpf(y, maxf(y, ledge), shelf)
	var wall_h := lerpf(19.0, 29.0, smoothstep(-36.0, 10.0, z)) + n.get_noise_2d(z * 0.7, 11.0 * x) * 6.0
	wall_h = lerpf(-4.0, wall_h, smoothstep(-47.0, -39.0, z))     # the headland's end, down into the sea
	var wall := smoothstep(48.5, 52.5, s + n.get_noise_2d(z * 1.7, 50.0) * 1.5)
	y = lerpf(y, maxf(y, wall_h), wall)
	# and the back cliff
	var back := smoothstep(68.0, 73.5, z + n.get_noise_2d(x * 1.5, 300.0) * 2.0)
	y = lerpf(y, maxf(y, 32.0 + n.get_noise_2d(x * 0.8, 500.0) * 7.0), back)
	return y

# The ground: a 1 m grid over the whole map, its normals from the heights, the
# grass weight in the vertex colour's red. Returns [mesh, collision shape]: the
# mesh's own triangles. (A HeightMapShape3D on the same grid matches it exactly,
# but measured three times slower here, the bots' long sight lines across the
# map being costly against it.)
static func terrain() -> Array:
	var nx := int(X1 - X0) + 1
	var nz := int(Z1 - Z0) + 1
	var hs := PackedFloat32Array()
	hs.resize(nx * nz)
	for j in nz:
		for i in nx:
			hs[j * nx + i] = h(X0 + float(i), Z0 + float(j))
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(nx * nz)
	norms.resize(nx * nz)
	cols.resize(nx * nz)
	for j in nz:
		for i in nx:
			var k := j * nx + i
			var x := X0 + float(i)
			var z := Z0 + float(j)
			var hl := hs[j * nx + maxi(i - 1, 0)]
			var hr := hs[j * nx + mini(i + 1, nx - 1)]
			var hd := hs[maxi(j - 1, 0) * nx + i]
			var hu := hs[mini(j + 1, nz - 1) * nx + i]
			var nrm := Vector3(hl - hr, 2.0, hd - hu).normalized()
			verts[k] = Vector3(x, hs[k], z)
			norms[k] = nrm
			var y := hs[k]
			var g := smoothstep(0.88, 0.95, nrm.y) * smoothstep(3.5, 5.5, y) * smoothstep(-0.05, 0.3, grass_noise(x, z))
			g = maxf(g, smoothstep(0.92, 0.97, nrm.y) * smoothstep(0.8, 1.3, y) * smoothstep(0.25, 0.45, grass_noise(x, z)) * 0.8)
			g *= 1.0 - smoothstep(20.0, 26.0, y)
			cols[k] = Color(g, 0.0, 0.0)
	var idx := PackedInt32Array()
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			var b := a + 1
			var c := a + nx
			var d := c + 1
			idx.append_array([a, b, c, b, d, c])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(am.get_faces())
	return [am, shape]

const GROUND := """
shader_type spatial;
uniform sampler2D sand_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sea = -0.25;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
varying float gw;
float fbm(vec2 p) { return texture(noise, p * 0.25).r; }
float vnoise(vec2 p) { return texture(noise, p * 0.31 + vec2(0.37, 0.11)).r; }
vec4 tri(sampler2D s, vec3 p, vec3 w) {
	return texture(s, p.zy) * w.x + texture(s, p.xz) * w.y + texture(s, p.xy) * w.z;
}
// each projection's tangent-space normal swung round onto its own axis
vec3 tri_n(sampler2D s, vec3 p, vec3 w) {
	vec3 tx = texture(s, p.zy).xyz * 2.0 - 1.0;
	vec3 ty = texture(s, p.xz).xyz * 2.0 - 1.0;
	vec3 tz = texture(s, p.xy).xyz * 2.0 - 1.0;
	return vec3(0.0, tx.y, tx.x) * w.x + vec3(ty.x, 0.0, ty.y) * w.y + vec3(tz.x, tz.y, 0.0) * w.z;
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	gw = COLOR.r;
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	float big = fbm(wp.xz * 0.06);
	float fine = vnoise(wp.xz * 1.3);
	// rock where it is steep, the line between ragged
	float rock = smoothstep(0.8, 0.6, n.y + (big - 0.5) * 0.22 + (fine - 0.5) * 0.06);
	float grass = clamp(gw * 1.25 + (fine - 0.5) * 0.5 + (big - 0.5) * 0.3, 0.0, 1.0) * smoothstep(0.15, 0.4, gw) * (1.0 - rock);
	float above = wp.y - sea;
	float wet = smoothstep(0.42, 0.05, above + (big - 0.5) * 0.18) * (1.0 - rock);
	// the wrack: weed and drift left along the last high tide
	float wrack = smoothstep(0.035, 0.0, abs(above - 0.62 - (big - 0.5) * 0.25)) * smoothstep(0.52, 0.66, vnoise(wp.xz * vec2(3.2, 4.6)));
	wrack *= 1.0 - rock;
	// Drift and comb the sand in the wind direction. Keep the larger sand
	// texture subtle so its original square repeat disappears at low angles.
	vec2 wind = vec2(wp.x*0.9-wp.z*0.435,wp.z*0.9+wp.x*0.435);
	float swell = fbm(wind*vec2(0.052,0.27));
	float phase = wind.y*18.0 + 13.0*swell + 2.14*big;
	float ridge = (0.69*sin(phase)+0.31*sin(phase*2.0+1.2))*(1.0-smoothstep(1.2,3.0,fwidth(phase)));
	vec3 sp = wp * 0.147 + vec3(big*0.16, 0., swell*0.14);
	vec3 sand = tri(sand_alb, sp, w).rgb;
	sand = mix(sand,vec3(0.235,0.23,0.22),0.62)*(0.714 + big*0.336 + fine*0.127 + ridge*0.071);
	// shingle over the upper beach: grey stones in the sand, lighter and darker
	float peb = texture(noise, wp.xz * 0.93 + vec2(0.13, 0.71)).r;
	float stones = smoothstep(0.6, 2.2, above) * smoothstep(7.0, 4.5, wp.y) * smoothstep(0.42, 0.62, big + fine * 0.35);
	sand = mix(sand, mix(vec3(0.2, 0.205, 0.21), vec3(0.5, 0.5, 0.49), smoothstep(0.35, 0.75, peb)), stones * 0.7);
	vec3 rp = wp * vec3(0.105, 0.142, 0.105);
	rp.y += big*0.23+fine*0.019+0.153*sin(wp.x*0.18+wp.z*0.12);
	vec3 rc = tri(rock_alb, rp, w).rgb * mix(vec3(0.94, 0.97, 1.0), vec3(1.0, 1.0, 1.0), smoothstep(5.0, 16.0, wp.y + (big - 0.5) * 6.0));
	float bed = fbm(vec2((rp.x+rp.z)*0.48,rp.y*1.65));
	rc *= mix(vec3(0.5,0.51,0.53),vec3(0.98,0.99,1.0),bed)*(0.77+big*0.35);
	vec3 gp = wp * 0.32;
	vec3 gc = tri(grass_alb, gp, w).rgb;
	float fringe = smoothstep(0.41,0.73,big+fine*0.213)*smoothstep(4.2,7.6,wp.y);
	grass = max(grass,fringe*(1.-rock)*0.82);
	vec3 col = mix(sand, sand * vec3(0.43, 0.427, 0.406), wet);
	col = mix(col, gc, grass);
	col = mix(col, vec3(0.07, 0.09, 0.06), wrack * 0.85);
	col = mix(col, rc, rock);
	ALBEDO = col;
	ROUGHNESS = mix(mix(mix(0.95, 0.3, wet), 0.92, grass), 0.86, rock);
	SPECULAR = mix(0.3, 0.55, wet);
	vec3 pn = tri_n(sand_nrm, sp, w) * (1.0 - rock) * (1.0 - grass) * (1.0 - wet * 0.6)
		+ tri_n(grass_nrm, gp, w) * grass + tri_n(rock_nrm, rp, w) * rock * 1.4;
	pn += vec3(0.435,0.0,0.9)*ridge*0.26*(1.-rock)*(1.-grass);
	vec3 nn = normalize(n + pn * 0.66);
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
"""

static func ground_material(sand: Dictionary, rock: Dictionary, grass: Dictionary) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = GROUND
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("sand_alb", sand["albedo"])
	m.set_shader_parameter("sand_nrm", sand["normal"])
	m.set_shader_parameter("rock_alb", rock["albedo"])
	m.set_shader_parameter("rock_nrm", rock["normal"])
	m.set_shader_parameter("grass_alb", grass["albedo"])
	m.set_shader_parameter("grass_nrm", grass["normal"])
	m.set_shader_parameter("sea", SEA)
	m.set_shader_parameter("noise", noise_tex(4213, 0.01, false))
	return m

# ------------------------------------------------------------------ sea -----

# The sea: clear and green over the sand, deepening to blue-black off the reef
# (by how much water there is under each point, read back from the depth
# buffer), a swell running in and lapping the shelf, the swash foaming where
# it meets the sand, surf lines rolling in across the shallows, white water
# round every rock.
const SEA_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 shallow : source_color = vec3(0.24, 0.6, 0.55);
uniform vec3 deep : source_color = vec3(0.02, 0.12, 0.2);
uniform vec3 foam_col : source_color = vec3(0.96, 0.95, 0.9);
uniform sampler2D wave_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float gale = 0.0;   // the typhoon's sea (main.gd _beach_terrain): a heavier swell up the beach, whitecaps
varying vec3 wp;
const mat2 ROT = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8));
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float swell = sin(wp.z * 0.21 - TIME * 1.05 + sin(wp.x * 0.045) * 1.6) * 0.08 + sin(wp.x * 0.06 + wp.z * 0.1 - TIME * 0.7) * 0.04;
	swell *= smoothstep(-70.0, -50.0, wp.z) * (1.0 + gale * 2.0);
	VERTEX.y += swell;
	wp.y += swell;
}
void fragment() {
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vv = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	vv.xyz /= vv.w;
	vec3 floor_p = (INV_VIEW_MATRIX * vec4(vv.xyz, 1.0)).xyz;
	float depth = max(wp.y - floor_p.y, 0.0);
	vec2 p = wp.xz;
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float calm = 1.0 - smoothstep(60.0, 260.0, dist);
	// two wave fields drifting in toward the shore, crossing
	vec3 t1 = texture(wave_n, p * vec2(0.03, 0.05) + vec2(0.0, -TIME * 0.022)).xyz * 2.0 - 1.0;
	vec3 t2 = texture(wave_n, ROT * p * 0.11 + vec2(TIME * 0.012, -TIME * 0.04)).xyz * 2.0 - 1.0;
	vec3 t3 = texture(wave_n, p * 0.37 + vec2(-TIME * 0.03, -TIME * 0.09)).xyz * 2.0 - 1.0;
	vec2 slope = (t1.xy * 1.0 + t2.xy * 0.7 + t3.xy * 0.3 * calm) * mix(0.35, 1.0, smoothstep(0.1, 1.2, depth));
	vec3 n = normalize(vec3(slope.x, 2.2, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float dd = 1.0 - exp(-depth * 0.6);
	vec3 col = mix(shallow, deep, dd);
	float br = texture(noise, p * 0.025 + vec2(0.0, -TIME * 0.012)).r;
	// lace: foam broken into a net of holes, drifting
	float lace = texture(noise, ROT * p * 0.09 + vec2(TIME * 0.006, -TIME * 0.02)).r * 0.65 + texture(noise, p * 0.31 + vec2(0.0, -TIME * 0.05)).r * 0.35;
	float swash = smoothstep(0.14, 0.0, depth - br * 0.1) + smoothstep(0.42, 0.05, depth) * smoothstep(0.42, 0.62, lace) * 0.8;
	float roll = fract(wp.z * 0.1 - TIME * 0.15 + br * 0.5);
	float band = smoothstep(0.0, 0.06, roll) * smoothstep(0.24, 0.06, roll) * smoothstep(1.7, 0.5, depth) * smoothstep(0.35, 0.6, br + 0.15) * smoothstep(0.35, 0.6, lace);
	float caps = gale * smoothstep(0.58, 0.72, lace) * smoothstep(0.45, 0.7, br + 0.2) * 0.75;
	// Feather the wash, with lines of microfoam peeling off the breakers.
	float coast = 1.0-smoothstep(0.18,0.71,depth);
	float cell = texture(noise,p*0.81+t1.xy*0.066+vec2(-0.03,-0.178)*TIME).r;
	float lip = 1.-smoothstep(0.003,0.047,abs(depth-0.141-0.21*(lace-0.49)));
	float bubbles = smoothstep(0.468,0.648,cell+lace*0.31-0.154);
	float foam = clamp((swash*0.69 + band * (0.55 + gale * 0.3))*(0.39+0.93*bubbles) + caps + lip*0.56 + 0.39*coast*bubbles, 0.0, 1.0);
	col *= mix(vec3(0.72,1.13,1.06),vec3(0.95,1.0,1.0),dd);
	col += vec3(0.067,0.122,0.114)*(1.-dd)*br;
	ALBEDO = mix(col, foam_col, foam);
	ALPHA = mix(clamp(0.4 + dd * 0.62, 0.0, 1.0), 0.97, foam);
	ROUGHNESS = mix(0.035, 0.7, foam);
	SPECULAR = 0.5;
}
"""

static func sea_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SEA_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("wave_n", noise_tex(4211, 0.012, true))
	m.set_shader_parameter("noise", noise_tex(4212, 0.01, false))
	return m

# Seamless simplex noise (smooth: no lattice to show through at a grazing
# angle the way hashed value noise does), or the normal map of it.
static func noise_tex(sd: int, freq: float, normal: bool) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	Build.props(n, {
		seed = sd, noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, frequency = freq, fractal_octaves = 4,
	})
	var t := NoiseTexture2D.new()
	Build.props(t, {noise = n, width = 512, height = 512, seamless = true, generate_mipmaps = true})
	if normal:
		t.as_normal_map = true
		t.bump_strength = 6.0
	return t

# ----------------------------------------------------------------- rock -----

# Sea rock: a lump with a flat bed, its faces stepped into ledges along its
# bedding, so a cliff of them reads as the same stone as the ground's own rock.
# The size is baked in (a collider made from it then needs no scaling).
static func crag(sd: int, size: Vector3, radial := 16, rings := 12) -> ArrayMesh:
	var sm := SphereMesh.new()
	Build.props(sm, {radius = 0.5, height = 1.0, radial_segments = radial, rings = rings})
	var a := sm.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n := FastNoiseLite.new()
	Build.props(n, {seed = sd, frequency = 1.4, fractal_octaves = 3})
	var nb := FastNoiseLite.new()
	nb.seed = sd + 7
	nb.frequency = 2.2
	# the faces it has split along: planes that shear the lump off flat
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var cuts: Array = []
	for c in 6:
		var yaw := rng.randf() * TAU
		var e := rng.randf_range(-0.35, 0.5) if c > 0 else rng.randf_range(1.1, 1.4)
		cuts.append([Vector3(cos(yaw) * cos(e), sin(e), sin(yaw) * cos(e)), rng.randf_range(0.3, 0.42)])
	for k in v.size():
		var d := v[k].normalized() if v[k].length() > 0.0001 else Vector3.UP
		var bump := 1.0 + n.get_noise_3dv(d * 1.3) * 0.32
		var p := d * 0.5 * bump
		for c in cuts:
			var cn: Vector3 = c[0]
			var over := p.dot(cn) - float(c[1])
			if over > 0.0:
				p -= cn * over
		p.y = maxf(p.y, -0.3)
		var q := p * size
		# ledges: the radius swells and pinches with height, in bands
		var band := nb.get_noise_2d(q.y * 2.4, d.x * 0.6 + d.z * 0.6)
		var pinch := 1.0 + band * 0.12 * smoothstep(-0.25, 0.0, p.y)
		q.x *= pinch
		q.z *= pinch
		v[k] = q
	a[Mesh.ARRAY_VERTEX] = v
	var st := SurfaceTool.new()
	st.create_from_arrays(a)
	st.set_smooth_group(0)
	st.generate_normals()
	return st.commit()

# The same rock (same seed, same faces cut) built coarse, as the points of its
# collision hull: a few dozen points rather than two hundred, so a body moving
# against it tests a handful of faces rather than hundreds (the drawn rock
# stays fine), and it's quick to make.
static func crag_hull(sd: int, size: Vector3) -> ConvexPolygonShape3D:
	var shape := ConvexPolygonShape3D.new()
	shape.points = crag(sd, size, 8, 6).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	return shape

# ----------------------------------------------------------------- palm -----

# A coconut palm, two surfaces (trunk, fronds). The trunk leans out and curves
# back up toward the light, ringed with leaf scars and swelling at the foot;
# the crown is a dozen fronds arching out and drooping, with two or three dead
# ones hanging brown beneath. `h` is the height of the crown.
static func palm(sd: int, h: float, bark: Material, frond: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var tb := SurfaceTool.new()
	tb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tf := SurfaceTool.new()
	tf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := rng.randf_range(0.18, 0.34)
	var rings := 22
	var path: Array = []
	for k in rings + 1:
		var t := float(k) / float(rings)
		# out along +x, the top curving back toward upright
		path.append(Vector3(h * lean * (t * 1.5 - t * t * 0.62), h * t, sin(t * 3.1 + float(sd)) * 0.12 * t))
	const SIDES := 9
	var r0 := h * 0.024
	var prev: Array = []
	for k in path.size():
		var t := float(k) / float(rings)
		var c: Vector3 = path[k]
		var r := r0 * (1.0 - t * 0.32) * (1.0 + 0.7 * exp(-t * 14.0)) * (1.0 + 0.07 * sin(t * h * 5.5))
		var ring: Array = []
		for s in SIDES:
			var an := TAU * float(s) / float(SIDES)
			ring.append(c + Vector3(cos(an) * r, 0.0, sin(an) * r))
		if k > 0:
			var cp: Vector3 = path[k - 1]
			for s in SIDES:
				var a0: Vector3 = prev[s]
				var b0: Vector3 = prev[(s + 1) % SIDES]
				var a1: Vector3 = ring[s]
				var b1: Vector3 = ring[(s + 1) % SIDES]
				_quad(tb, a0, b0, b1, a1, (a0 - cp).normalized(), (b0 - cp).normalized(), (b1 - c).normalized(), (a1 - c).normalized())
		prev = ring
	var top: Vector3 = path[path.size() - 1]
	# the boss of old frond bases under the crown, and the nuts
	for s in SIDES:
		_tri(tb, prev[s], prev[(s + 1) % SIDES], top + Vector3(0.0, r0 * 1.5, 0.0), Vector3.UP)
	var nf := rng.randi_range(11, 14)
	for f in nf:
		var yaw := float(f) * 2.399 + rng.randf_range(-0.2, 0.2)
		var up := rng.randf_range(0.15, 0.75)
		_frond(tf, top, yaw, up, h * rng.randf_range(0.36, 0.46), rng.randf_range(0.5, 0.65), Color(1, 1, 1), rng)
	for f in rng.randi_range(2, 3):
		_frond(tf, top - Vector3(0.0, 0.25, 0.0), rng.randf() * TAU, -1.1, h * 0.3, 0.38, Color(0.95, 0.6, 0.32), rng)
	var am := ArrayMesh.new()
	tb.commit(am)
	am.surface_set_material(0, bark)
	tf.commit(am)
	am.surface_set_material(1, frond)
	return am

# One frond: a ribbon arching out from the crown and drooping, folded down
# along its rib, both faces drawn with the normal up so neither goes black.
static func _frond(t: SurfaceTool, base: Vector3, yaw: float, up: float, len: float, w: float, col: Color, rng: RandomNumberGenerator) -> void:
	var dir := Vector3(cos(yaw) * cos(up), sin(up), sin(yaw) * cos(up)).normalized()
	var side := Vector3(-sin(yaw), 0.0, cos(yaw))
	const SEG := 9
	var pts: Array = []
	var p := base
	for k in SEG + 1:
		pts.append(p)
		p += dir * (len / float(SEG))
		dir = (dir + Vector3(0.0, -0.2 - rng.randf() * 0.05, 0.0)).normalized()
	var twist := rng.randf_range(-0.25, 0.25)
	for k in SEG:
		var v0 := float(k) / float(SEG)
		var v1 := float(k + 1) / float(SEG)
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var w0 := w * sin(PI * clampf(v0 * 0.95 + 0.05, 0.0, 1.0))
		var w1 := w * sin(PI * clampf(v1 * 0.95 + 0.05, 0.0, 1.0))
		var s0 := side.rotated((b - a).normalized(), twist * v0)
		var s1 := side.rotated((b - a).normalized(), twist * v1)
		var fold := Vector3(0.0, -1.0, 0.0)
		var la := a + s0 * w0 + fold * w0 * 0.35
		var lb := b + s1 * w1 + fold * w1 * 0.35
		var ra := a - s0 * w0 + fold * w0 * 0.35
		var rb := b - s1 * w1 + fold * w1 * 0.35
		for half in [[la, lb, 0.0], [ra, rb, 1.0]]:
			var ea: Vector3 = half[0]
			var eb: Vector3 = half[1]
			var u: float = half[2]
			var q := [a, b, eb, ea]
			var uv := [Vector2(0.5, v0), Vector2(0.5, v1), Vector2(u, v1), Vector2(u, v0)]
			for tri in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
				for i in tri:
					t.set_color(col)
					t.set_normal(Vector3(0.0, 1.0, 0.0))
					t.set_uv(uv[i])
					t.add_vertex(q[i])

static func _quad(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void:
	for e in [[a, na], [b, nb], [c, nc], [a, na], [c, nc], [d, nd]]:
		t.set_normal(e[1])
		t.add_vertex(e[0])

static func _tri(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	for e in [a, b, c]:
		t.set_normal(n)
		t.add_vertex(e)

# A flat quad wound to face `n` whichever way round its corners come (Godot's
# fronts are clockwise: the front of a, b, c is -(b - a) x (c - a)).
static func _oquad(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	var order := [a, b, c, a, c, d]
	if (b - a).cross(c - a).dot(n) > 0.0:
		order = [a, c, b, a, d, c]
	for e in order:
		t.set_normal(n)
		t.add_vertex(e)

# ----------------------------------------------------------------- hull -----

# A wooden wreck's hull, open to the sky, along +z (stern at -len/2): planking
# in strakes with dark seams between, the frames showing inside, and on the
# port side forward the planking stove in and gone, leaving the frames standing
# bare and broken off above it. Two surfaces: planking, frames.
static func hull(sd: int, len: float, beam: float, depth: float, wood: Material, frame: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var tp := SurfaceTool.new()
	tp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tr := SurfaceTool.new()
	tr.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STRAKES := 8
	const STEP := 0.55
	var nseg := int(len / STEP)
	# where planks have rotted or been stove in: [side, strake] -> (t from, t to)
	var gone := {}
	for sgn in [-1, 1]:
		for k in range(2, STRAKES):
			if sgn < 0 and k >= 3:
				gone[Vector2i(sgn, k)] = Vector2(rng.randf_range(-0.1, 0.15), rng.randf_range(0.55, 0.8))
			elif rng.randf() < 0.45:
				var c := rng.randf_range(-0.7, 0.6)
				gone[Vector2i(sgn, k)] = Vector2(c, c + rng.randf_range(0.08, 0.3))
	for sgn: int in [-1, 1]:
		for k in STRAKES:
			var g: Vector2 = gone.get(Vector2i(sgn, k), Vector2(9.0, 9.0))
			for sgi in nseg:
				var t0 := float(sgi) / float(nseg) * 2.0 - 1.0
				var t1 := float(sgi + 1) / float(nseg) * 2.0 - 1.0
				var tm := (t0 + t1) * 0.5
				if tm > g.x and tm < g.y:
					continue
				var a0 := _hull_pt(t0, (float(k) + 0.06) / float(STRAKES), sgn, len, beam, depth)
				var a1 := _hull_pt(t0, (float(k) + 0.94) / float(STRAKES), sgn, len, beam, depth)
				var b0 := _hull_pt(t1, (float(k) + 0.06) / float(STRAKES), sgn, len, beam, depth)
				var b1 := _hull_pt(t1, (float(k) + 0.94) / float(STRAKES), sgn, len, beam, depth)
				var out := ((b0 - a0).cross(a1 - a0)).normalized()
				if out.dot(Vector3(float(sgn), -0.5, 0.0)) < 0.0:
					out = -out
				_twoface(tp, a0, b0, b1, a1, out)
	# the frames: inside the planking, one every metre or so, both sides, broken
	# off ragged where the planks are gone
	var nfr := int(len / 1.1)
	for f in range(1, nfr):
		var t := float(f) / float(nfr) * 2.0 - 1.0
		for sgn: int in [-1, 1]:
			var top := 1.0
			var bare := false
			for k in range(2, STRAKES):
				var g: Vector2 = gone.get(Vector2i(sgn, k), Vector2(9.0, 9.0))
				if t > g.x and t < g.y:
					bare = true
			if bare:
				top = rng.randf_range(0.55, 1.15)
			var pts: Array = []
			for j in 7:
				var u := float(j) / 6.0 * top
				var q := _hull_pt(t, minf(u, 1.0), sgn, len, beam, depth)
				if u > 1.0:
					q.y += (u - 1.0) * depth
				pts.append(q - Vector3(float(sgn) * 0.1, 0.0, 0.0))
			_beam(tr, pts, 0.09)
	# the keel and the stem post rising at the bow
	_beam(tr, [_hull_pt(-1.0, 0.0, 1, len, beam, depth), _hull_pt(1.0, 0.0, 1, len, beam, depth)], 0.16)
	var stem: Array = []
	for j in 5:
		var u := float(j) / 4.0
		stem.append(_hull_pt(1.0, u, 1, len, beam, depth) + Vector3(0.0, u * 0.6, u * u * 0.8))
	_beam(tr, stem, 0.14)
	var am := ArrayMesh.new()
	tp.commit(am)
	am.surface_set_material(0, wood)
	tr.commit(am)
	am.surface_set_material(1, frame)
	return am

# A point on the hull: `t` -1 stern .. 1 bow, `u` 0 keel .. 1 gunwale, `sgn` the side.
static func _hull_pt(t: float, u: float, sgn: int, len: float, beam: float, depth: float) -> Vector3:
	var fine := 4.0 if t < 0.0 else 2.2          # a full stern, a fine bow
	var hb := beam * 0.5 * sqrt(maxf(0.0, 1.0 - pow(absf(t), fine))) + 0.05
	var keel := depth * 0.35 * pow(absf(t), 3.0)
	var phi := u * PI * 0.5
	var x := hb * pow(sin(phi), 0.75) * float(sgn)
	var y := keel + (depth * (1.0 + 0.22 * t * t) - keel) * (1.0 - cos(phi))
	return Vector3(x, y, t * len * 0.5)

static func _twoface(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	_oquad(t, a, b, c, d, out)
	_oquad(t, a, b, c, d, -out)

# A squared timber along a polyline.
static func _beam(t: SurfaceTool, pts: Array, r: float) -> void:
	for k in pts.size() - 1:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var ax := (b - a).normalized()
		var s := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized() * r
		var u := ax.cross(s).normalized() * r
		var ca := [a + s + u, a - s + u, a - s - u, a + s - u]
		var cb := [b + s + u, b - s + u, b - s - u, b + s - u]
		for i in 4:
			var j := (i + 1) % 4
			var mid: Vector3 = (ca[i] + ca[j]) * 0.5 - a
			_oquad(t, ca[i], ca[j], cb[j], cb[i], mid.normalized())
