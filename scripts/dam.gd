extends "res://scripts/map_art.gd"
# THE DAM. Looking down the gorge (+Z), the reservoir is behind the arch.
# Stations are in degrees, increasing west to east. The first and last slots
# are 49 m apart as the crow flies, but 81 m apart along the carriageway.
const Hud = preload("res://scripts/hud.gd")
const Sfx = preload("res://scripts/sfx.gd")
const CAST = preload("res://scripts/dam_concrete.gdshader")
const WATER = preload("res://scripts/dam_water.gdshader")
const R := 34.0
const EDGE := 25.0
const BACK := 43.0
const SHELF := 27.8   # the break line, clear of the carriageway and all pod hulls
const SLOTS := [-65.5, -48.5, -31.5, -14.5, 2.5, 19.5, 36.5, 53.5, 70.5]
# Depth of each spillway pier's return. Long ones break up the inside run.
const RETURNS := [0.0, 4.5, 1.15, 0.0, 4.8, 2.6, 0.0, 1.65, 2.6, 0.0]
# Angle, inboard end radius, height. Breakwaters on the reservoir side
# force a crossing in the open between piers. Leave the pod bays clear.
const BAFFLES := [
	[-62, 37.2, 1.25], [-50.5, 30.95, 2.45], [-34.75, 31.75, 2.15],
	[-13, 35.6, 1.22], [5.1, 30.6, 2.65], [17, 34.6, 1.35],
	[40.35, 32.3, 2.35], [55.5, 31.0, 2.5], [63, 37.0, 1.3],
]
# Only the typhoon needs separate batches. The ten piers and their deck
# sections use ids 0..9. The nine walls on the lake side use 10..18.
var flood: Node3D
var cast: Material
var deck: Material
var rock: Material
var iron: Material
var paint: Material
var zinc: Material
var black: Material
var lamp: Material
var red: Material

static func point(angle: float, r := R, y := 0.0) -> Vector3:
	var t := deg_to_rad(angle)
	return Vector3(r * sin(t), y, R - r * cos(t))

# At each station local X runs along the deck, local +Z faces the drop.
static func station(angle: float, r := R, y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -deg_to_rad(angle)), point(angle, r, y))

func _piece(id := -1) -> void:
	if flood != null:
		kit = flood.piece(id)

func build(game: Node3D) -> void:
	_light(game)
	_materials()
	_arch()
	for i in RETURNS.size():
		_piece(i)
		_pier(i)
	for i in BAFFLES.size():
		_piece(10 + i)
		var wall: Array = BAFFLES[i]
		_baffle(wall[0], wall[1], wall[2])
	_piece()
	for side: float in [-1.0, 1.0]:
		_abutment(side)
	_plant()
	_valley(game)
	_water()
	_intakes()
	_gate_marks(game)
	# A little of the spill below each shoulder, under the wind on the road.
	for a: float in [-38, 47]:
		var wash := AudioStreamPlayer3D.new()
		Build.props(wash, {
			stream = Sfx._stream("env_loop_surf"), position = point(a,20,-8),
			volume_db = -15.0, pitch_scale = 0.82 if a < 0 else 1.12,
			unit_size = 10.0, max_distance = 43.0,
		})
		game.add_child(wash)
		wash.play()

func _gate_marks(game: Node3D) -> void:
	for i in RETURNS.size():
		var mark := Label3D.new()
		var xf := station(-74 + i*17,27.964,1.68).translated_local(Vector3(-1.23,0,0))
		Build.props(mark, {
			font = Hud.display(2), text = "%02d" % (i+1), font_size = 94, pixel_size = 0.009,
			outline_size = 0, shaded = true, modulate = Color("c8c5b5"),
			transform = xf.rotated_local(Vector3.UP,PI),
		})
		if flood == null:
			game.add_child(mark)
		else:
			flood.sections[i].add_child(mark)

func _light(game: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	Build.props(sun, {
		rotation = Vector3(deg_to_rad(-28), deg_to_rad(-53), 0.0),
		light_color = Color(0.87, 0.92, 1.0), light_energy = 1.09, shadow_enabled = true,
		directional_shadow_max_distance = 115.0, light_angular_distance = 3.0,
	})
	game.add_child(sun)
	var sky_mat := FortKit.sky_material()
	var shades := {
		zenith = Color("37425a"), horizon = Color("8695a0"), glow = Color("d2d7d9"), ground = Color("344654"),
		cloud_lit = Color("939fab"), cloud_dark = Color("333f52"), coverage = 0.37, sun_amt = 0.34,
	}
	for k in shades:
		sky_mat.set_shader_parameter(k, shades[k])
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky, ambient_light_source = Environment.AMBIENT_SOURCE_COLOR,
		ambient_light_color = Color("8698ac"), ambient_light_energy = 0.74,
		reflected_light_source = Environment.REFLECTION_SOURCE_SKY, tonemap_mode = Environment.TONE_MAPPER_ACES,
		tonemap_exposure = 1.16, ssao_enabled = true, ssao_radius = 1.6, ssao_intensity = 2.1,
		glow_enabled = true, glow_intensity = 0.55, glow_bloom = 0.02, glow_hdr_threshold = 1.2,
		fog_enabled = true, fog_density = 0.0057, fog_light_color = Color("8798aa"),
		fog_light_energy = 0.75, fog_sky_affect = 0.0,
	})
	game._add_env(env)

func _metal(sd: int, color: Color, bare: float) -> StandardMaterial3D:
	var tex := Tex.rusted(sd, color, bare)
	var m := StandardMaterial3D.new()
	Build.props(m, {
		albedo_texture = tex.albedo, roughness_texture = tex.rough, metallic = 0.54,
		normal_enabled = true, normal_texture = tex.normal, normal_scale = 0.55,
		uv1_triplanar = true, uv1_world_triplanar = true, uv1_scale = Vector3.ONE * 0.52,
	})
	return m

static func _plain(color: Color, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if energy > 0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
	return m

func _materials() -> void:
	for kind in 3:
		var m := surface(CAST, {grain = Tex.masonry_grain(), stain = Tex.macro(), kind = kind})
		match kind:
			0: cast = m
			1: deck = m
			2: rock = m
	iron = _metal(1701, Color("333d44"), 0.36)
	paint = _metal(1702, Color("68554b"), 0.16)
	zinc = _plain(Color("666e72"))
	black = _plain(Color("171e23"))
	lamp = _plain(Color("ffdeb0"), 3.2)
	red = _plain(Color("ff3920"), 2.4)

func _arch() -> void:
	# One continuous, upward-facing collision mesh. Tangent boxes make tiny
	# steps at every joint and can foul a slide or the navmesh.
	var faces := PackedVector3Array()
	var road := kit._tool(deck, Vector3.ZERO, true)
	var wall := kit._tool(cast, Vector3.ZERO, false)
	for a in range(-84, 84, 6):
		var edge := EDGE if flood == null else SHELF
		var left := point(a, edge)
		var right := point(a + 6, edge)
		var far_l := point(a, BACK)
		var far_r := point(a + 6, BACK)
		var top := [left, far_l, far_r, right]
		FortKit._poly(road, top, Vector3.UP, Transform3D.IDENTITY)
		faces.append_array(PackedVector3Array([left, far_l, far_r, left, far_r, right]))
		var inward := station(a + 3).basis.z
		if flood != null:
			# The exposed cut is part of the permanent core. The parapet
			# and the strip people stand on fall with their own pier.
			var foot_l := point(a, EDGE, -3.8)
			var foot_r := point(a + 6, EDGE, -3.8)
			FortKit._poly(wall, [left, right, foot_r, foot_l], (inward + Vector3.UP * 0.74).normalized(), Transform3D.IDENTITY)
			_piece(clampi(roundi((a + 3 + 74) / 17.0), 0, 9))
			flood.slab(kit, [point(a, EDGE), left, right, point(a+6, EDGE)], foot_l, foot_r, inward, deck, cast)
			left = foot_l
			right = foot_r
		FortKit._poly(wall, [left, right, point(a + 6, 17, -96), point(a, 17, -96)], (inward + Vector3.UP / 12.0).normalized(), Transform3D.IDENTITY)
		FortKit._poly(wall, [far_l, far_r, far_r + Vector3.DOWN * 9, far_l + Vector3.DOWN * 9], -inward, Transform3D.IDENTITY)
		# Both parapets are below a rifle muzzle. Handrails are open.
		for r: float in [EDGE + 0.25, BACK - 0.25]:
			if r > R:
				_piece()
			var h := 0.67 if r < R else 0.89
			var w := 2.0 * r * sin(deg_to_rad(3.0))
			kit.box(Vector3(w + 0.025, h + 0.32, 0.54), station(a + 3, r - 0.047, (h - 0.32) * 0.5), cast, true, 0.045)
			var p := point(a, r, h)
			rod(p - Vector3.UP * 0.07, p + Vector3.UP * 0.43, 0.047, iron)
			rod(p + Vector3.UP * 0.4, point(a + 6, r, h + 0.4), 0.041, zinc)
			rod(p + Vector3.UP * 0.17, point(a + 6, r, h + 0.17), 0.023, iron)
		for r: float in [38.9, 40.4]:
			beam(point(a, r, -0.024), point(a + 6, r, -0.024), 0.072, 0.078, zinc, 0.006)
		if a % 12 == 0:
			_drain(a)
	var floor_mesh := ConcavePolygonShape3D.new()
	floor_mesh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = floor_mesh
	kit.body.add_child(cs)

func _drain(a: float) -> void:
	kit.frame = station(a, 41.6)
	block(Vector3.ZERO, Vector3(1.32, 0.016, 0.44), black, 0)
	for i in 16:
		block(Vector3(-0.6 + i * 0.08, 0.011, 0), Vector3(0.038, 0.016, 0.45), iron, 0)
	kit.frame = Transform3D.IDENTITY

func _pier(i: int) -> void:
	var a := -74.0 + i * 17.0
	var height := 2.65 + (i % 3) * 0.24
	kit.frame = station(a, 26.45)
	# Below the muzzle the foundation is full depth. Set the face back
	# above the parapet so oblique shots can also reach the central bays.
	kit.box(Vector3(4.58, 3.52, 3.0), Transform3D(Basis(), Vector3(0, -1.04, 0)), cast, true, 0.07)
	kit.box(Vector3(4.12, height - 0.68, 1.77), Transform3D(Basis(), Vector3(0, height * 0.5 + 0.34, -0.615)), cast, true, 0.077)
	block(Vector3(0, height + 0.085, -0.16), Vector3(4.45, 0.2, 2.82), cast, 0.047)
	if i == 0:
		# Shield the hatch. The first slot opens once you leave the pod.
		kit.frame = station(-70.5, 29.05)
		_panel(0, 1.16, 2.32, 3.55)
		kit.frame = station(a, 26.45)
	# The concrete ribs below the sluices survive a lost pier.
	var rib := Vector3(0, -49, 5.45)
	if flood == null:
		block(rib, Vector3(3.6, 95, 4.55), cast, 0.12, Basis(Vector3.RIGHT, -0.085), false)
	else:
		flood.base.box(Vector3(3.6, 95, 4.55), kit.frame * Transform3D(Basis(Vector3.RIGHT, -0.085),rib), cast, false, 0.12, false)
	for side: float in [-1.0, 1.0]:
		block(Vector3(side * 1.94, 0.98, -1.525), Vector3(0.14, 1.96, 0.09), iron)
		block(Vector3(side * 1.94, 1.51, -1.58), Vector3(0.132, 0.34, 0.03), zinc)
		for y: float in [0.18, 1.84]:
			rod(Vector3(side * 1.94, y, -1.57), Vector3(side * 1.94, y, -1.625), 0.042, zinc, -1, 6)
	var d: float = RETURNS[i]
	if d > 0:
		_panel(-1.48 - d * 0.5, d, height - 0.47, 1.15)
	kit.frame = Transform3D.IDENTITY

func _panel(z: float, depth: float, h: float, w: float) -> void:
	kit.box(Vector3(w, h, depth), Transform3D(Basis(), Vector3(0, h * 0.5, z)), cast, true, 0.065)
	block(Vector3(0, h + 0.035, z), Vector3(w + 0.065, 0.092, depth + 0.035), cast, 0.025)
	for side: float in [-1.0, 1.0]:
		block(Vector3(side * w * 0.5, 0.125, z), Vector3(0.22, 0.25, depth - 0.02), cast, 0.043)

func _baffle(a: float, r: float, h: float) -> void:
	kit.frame = station(a, r)
	var d := 42.56 - r
	_panel(-d * 0.5, d, h, 0.86)
	# Reinforced nose and a recessed pair of reflectors on the traffic side.
	kit.box(Vector3(1.32, h + 0.22, 1.15), Transform3D(Basis(), Vector3(0, h * 0.5 + 0.11, 0)), cast, true, 0.08)
	block(Vector3(0, h - 0.33, 0.581), Vector3(0.84, 0.19, 0.03), iron)
	for side: float in [-1.0, 1.0]:
		block(Vector3(side * 0.27, h - 0.33, 0.601), Vector3(0.24, 0.09, 0.016), zinc, 0)
	kit.frame = Transform3D.IDENTITY

func _abutment(side: float) -> void:
	kit.frame = station(84.0 * side)
	kit.box(Vector3(2.4, 13, 25), Transform3D(Basis(), Vector3(side * 1.25, -1, 0)), cast)
	kit.box(Vector3(0.28, 4.8, 9), Transform3D(Basis(), Vector3(-side * 0.07, 2.4, 0)), iron)
	for i in range(-14, 15):
		block(Vector3(-side * 0.24, 2.4, i * 0.3), Vector3(0.13, 4.77, 0.14), iron)
	for s: float in [-1.0, 1.0]:
		kit.box(Vector3(1.5, 6.4, 1.45), Transform3D(Basis(), Vector3(-side * 0.57, 3.2, s * 5.15)), cast)
		for y: float in [0.36, 2.45, 4.52]:
			block(Vector3(-side * 0.36, y, 2.25 * s), Vector3(0.14, 0.2, 4.44), iron)
		beam(Vector3(-side * 0.36, 0.36, s * 4.46), Vector3(-side * 0.36, 4.52, s * 0.06), 0.12, 0.19, iron)
		block(Vector3(-side * 1.36, 4, s * 5.15), Vector3(0.18, 0.25, 0.55), lamp)
	kit.frame = Transform3D.IDENTITY

# Hoists alternate with empty piers. The two travelling cranes sit over
# the sluices, clear of both the road and the lines of fire beneath.
func _plant() -> void:
	for i in RETURNS.size():
		var a := -74.0 + i*17
		_piece(i)
		var h := 2.84 + (i % 3)*0.24
		kit.frame = station(a, 26.45, h)
		if i in [0,3,4,5,8,9]:
			_drum()
			kit.collide_box(Vector3(3.46,1.81,1.43),Transform3D(Basis(),Vector3(0,0.89,0)),"steel")
		else:
			block(Vector3(0,0.19,0),Vector3(3.55,0.38,2.45),iron,0.05)
		# Paired hydraulic lines down the back. A junction box covers the
		# bends where the feed disappears into the pier.
		for x: float in [1.19,1.31]:
			rod(Vector3(x,0.23,-0.75),Vector3(x,0.23,-1.73),0.044,iron)
			rod(Vector3(x,0.23,-1.73),Vector3(x,0.19-h,-1.73),0.044,iron)
		block(Vector3(1.25,1.38-h,-1.68),Vector3(0.64,0.98,0.31),iron,0.035)
		block(Vector3(1.25,1.38-h,-1.85),Vector3(0.56,0.88,0.05),paint)
		for k in 4:
			block(Vector3(1.25,1.6-h+k*0.05,-1.89),Vector3(0.36,0.024,0.048),black,0)
		block(Vector3(1.1,1.26-h,-1.9),Vector3(0.06,0.16,0.065),zinc)
		kit.frame = Transform3D.IDENTITY
	_piece(1)
	_crane(-48.5, 10.8)
	_piece(7)
	_crane(53.5, 12.2)
	_piece()
	var last := Vector3.ZERO
	for a in range(-78,82,20):
		var head := point(a,42.78,7.5)
		var tip := point(a,40.38,8.05)
		rod(point(a,42.78,0.6),head,0.125,iron,0.075,10)
		rod(point(a,42.78,0.6),point(a,42.78,1.65),0.19,iron)
		rod(head,tip,0.081,iron)
		rod(head-Vector3.UP*0.83,head.lerp(tip,0.62),0.05,iron)
		block(tip,Vector3(0.48,0.24,1.08),iron,0.07,station(a).basis)
		block(tip-Vector3.UP*0.13,Vector3(0.38,0.081,0.88),lamp,0.032,station(a).basis)
		if last != Vector3.ZERO:
			_wire(last,head,0.91,0.026)
		last = head
	for index in [1,4,6,7]:
		_piece(10 + index)
		var a: float = BAFFLES[index][0]
		# Recessed switchgear tucked against the reservoir-side returns.
		kit.frame = station(a,40)
		kit.box(Vector3(2.1,2.23,1.34),Transform3D(Basis(),Vector3(0,1.12,0)),iron,true,0.045)
		for side: float in [-1,1]:
			block(Vector3(side*1.07,1.18,0),Vector3(0.08,1.92,1.18),paint)
			for j in 10:
				block(Vector3(side*1.13,1.36+j*0.066,0),Vector3(0.07,0.047,0.86),iron)
		block(Vector3(0,2.26,0),Vector3(2.36,0.11,1.43),zinc,0.02)
		kit.frame = Transform3D.IDENTITY

	_piece()

func _drum() -> void:
	block(Vector3(0,0.15,0),Vector3(3.8,0.31,2.52),iron,0.046)
	for s: float in [-1,1]:
		block(Vector3(1.52*s,0.71,0),Vector3(0.26,1.09,1.44),paint,0.05)
		rod(Vector3(1.33*s,1.13,0),Vector3(1.82*s,1.13,0),0.38,iron,-1,16)
		rod(Vector3(1.74*s,1.13,0),Vector3(1.86*s,1.13,0),0.23,zinc,-1,12)
		for x: float in [0.3,1.23]:
			rod(Vector3(x*s,1.13,0),Vector3((x+0.1)*s,1.13,0),0.81,paint,-1,18)
		rod(Vector3(s*0.76,1.13,0.628),Vector3(s*0.76,0.16,1.27),0.06,black)
	rod(Vector3(-1.37,1.13,0),Vector3(1.37,1.13,0),0.6,black,-1,18)
	for j in 19:
		var x := j*0.125-1.13
		rod(Vector3(x,1.13,0),Vector3(x+0.082,1.13,0),0.63,iron,-1,16)

func _crane(a: float, h: float) -> void:
	kit.frame = station(a,26)
	for s: float in [-1,1]:
		for z: float in [-1,1]:
			var heel := Vector3(3.93*s,3.22,z*0.94)
			var top := Vector3(3.93*s,h,z*0.5)
			beam(heel,top,0.36,0.4,paint)
			kit.collide_box(Vector3(0.36,h-3.22,0.4),Transform3D(Basis(Quaternion(Vector3.UP,(top-heel).normalized())),(top+heel)*0.5),"steel")
			beam(heel.lerp(top,0.69),top-Vector3.RIGHT*s*2.08,0.25,0.28,paint)
			beam(heel.lerp(top,0.07),top-Vector3.BACK*z,0.17,0.17,iron)
			block(heel,Vector3(0.66,0.56,0.7),iron)
		for j in 13:
			block(Vector3(4.23*s,3.75+j*0.45,0),Vector3(0.085,0.055,0.92),zinc,0.005)
		block(Vector3(s*3.93,h,0),Vector3(0.84,0.36,2),iron)
		block(Vector3(s*3.93,4.2,-1.13),Vector3(0.51,0.28,0.24),lamp)
	for y: float in [h,h+1.37]:
		block(Vector3(0,y,0),Vector3(12.6,0.24,1.74),paint,0.035)
	for z: float in [-0.73,0.73]:
		for k in 10:
			var x := -6.18 + k*1.236
			beam(Vector3(x,h+(k%2)*1.37,z),Vector3(x+1.236,h+((k+1)%2)*1.37,z),0.17,0.17,paint)
			block(Vector3(x,h+1.92,z),Vector3(0.041,1.12,0.041),iron,0)
		for y: float in [h+2.0,h+2.45]:
			rod(Vector3(-6.18,y,z),Vector3(5.0,y,z),0.036,iron)
	block(Vector3(2.75,h+1.96,0),Vector3(2.5,1.14,1.3),iron,0.04)
	block(Vector3(3.48,h+2.72,0),Vector3(0.22,0.36,0.22),red)
	block(Vector3(-1.34,h-0.36,0),Vector3(2.3,0.55,1.95),iron)
	for s: float in [-1,1]:
		rod(Vector3(-1.34+s*0.68,h-0.56,0),Vector3(-1.34+s*0.26,h-3.25,0),0.04,black)
	rod(Vector3(-1.34,h-3.27,-0.2),Vector3(-1.34,h-3.27,0.2),0.4,iron)
	block(Vector3(-1.34,h-3.79,0),Vector3(0.32,0.49,0.31),paint,0.06)
	kit.frame = Transform3D.IDENTITY

# The shoulders of the gorge pinch in behind the two gates. The high
# lake occupies the upstream half only. No distant mesh enters the bake.
func _valley(game: Node3D) -> void:
	var forest: Array[Transform3D] = []
	var stone := kit._tool(rock, Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		var last := []
		for i in range(-34, 39):
			var z := 34.0 + 13.0 * i
			var throat := 1.0 - smoothstep(0.0, 70.0, absf(z - 34.0))
			var bank := (76 + 16 * sin(0.07*z + s) + 0.28*absf(z)) * (1.0 - throat) + 24 * throat
			if i < 0:
				bank = maxf(bank, 54.0)
			var ridge := 65 + 25 * sin(i * 0.52 + s) + 17 * cos(i * 0.29 - s) + rng.randf_range(-8, 9)
			var line := []
			for q: Vector2 in [Vector2(0.38, -106), Vector2(0.73, -27), Vector2(0.99, 2), Vector2(1.15, 11), Vector2(1.32, 18), Vector2(1.56, 31), Vector2(2.15, ridge), Vector2(3.1, 10)]:
				var x := bank*q.x + rng.randf_range(-2, 3)
				var y := q.y + rng.randf_range(-4, 4)
				if i < 0:
					x = maxf(x, 47.0)
				var p := Vector3(s*x, y, z)
				line.append(p)
				var k := line.size() - 1
				if last.is_empty() or k == 0:
					continue
				var a: Vector3 = last[k-1]
				var b: Vector3 = last[k]
				var c: Vector3 = line[k-1]
				_facet(stone, a, b, p, s)
				_facet(stone, a, p, c, s)
				if k >= 3 and k <= 6 and absf(z) < 260:
					for j in rng.randi_range(9, 22):
						var t := rng.randf()
						var base := a.lerp(p,t).lerp(b if j%2 else c,rng.randf())
						if base.z < 34 and absf(base.x) < 48:
							continue
						var scale := rng.randf_range(0.42,1.15)
						forest.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(scale*0.63,scale,scale*0.63)),base - Vector3.UP*1.05))
			last = line
		# Broken basalt at the abutments. Leave the roadway itself clear.
		for j in 26:
			var x := rng.randf_range(28, 76)
			var z := rng.randf_range(42, 61)
			var h := rng.randf_range(19, 38) + (x - 28) * 0.42
			var xf := Transform3D(Basis(Vector3.UP, rng.randf()), Vector3(x*s, h*0.24 - 5, z))
			var mesh := FortKit.rock(1760+j, Vector3(16, h*1.55, 19))
			kit.arrays(mesh.surface_get_arrays(0), xf, rock, false)
		# Outcrops in the gorge rise from the water, including below
		# the rock shelves that close the road at each end.
		for j in 33:
			var z := 40 + j*5.8
			var x := 27.0 + maxf(0,z-57)*0.29 + rng.randf_range(-2,6)
			var h := rng.randf_range(74,110)
			var xf := Transform3D(Basis(Vector3.UP,rng.randf()), Vector3(x*s,-88,z))
			kit.cyl(14,7,h,xf.translated_local(Vector3.UP*h*0.5),rock,false,8,false)
			var cap := FortKit.rock(1840+j,Vector3(18,18,19))
			kit.arrays(cap.surface_get_arrays(0),xf.translated_local(Vector3.UP*h),rock,false)
		for j in 12:
			var x := (147.0 + rng.randf_range(-24,32)) * s
			var z := -280.0 + 51.0 * j
			var top := rng.randf_range(46, 112)
			var mesh := FortKit.rock(1800+j, Vector3(154, top*2, 146))
			kit.arrays(mesh.surface_get_arrays(0), Transform3D(Basis(),Vector3(x,-6,z)), rock, false)
	for i in range(-3,4):
		var mesh := FortKit.rock(1890+i, Vector3(178, rng.randf_range(80,155), 136))
		for z: float in [-230, 297]:
			kit.arrays(mesh.surface_get_arrays(0), Transform3D(Basis(),Vector3(i*75,-9,z)), rock, false)
	# The river bends out of sight behind the spur at the end of the valley.
	for i in range(-4,5):
		var base := Vector3(i*34,-35,239+sin(i)*31)
		kit.cyl(51,22,150,Transform3D(Basis(),base),rock,false,9,false)
	# A single shared tree mesh with its own distance LODs.
	var trees := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = FortKit.pine(1751,10,black,_plain(Color("1d2828")))
	mm.instance_count = forest.size()
	for i in forest.size():
		mm.set_instance_transform(i,forest[i])
	trees.multimesh = mm
	trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(trees)
	_transmission()

static func _facet(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, side: float) -> void:
	var normal := (b-a).cross(c-a).normalized() * -side
	FortKit._tri(t,a,b,c,normal,normal,normal,normal)

func _transmission() -> void:
	# Lattice masts string the contours on either bank of the reservoir.
	for s: float in [-1,1]:
		var last := []
		for base: Vector3 in [Vector3(54*s, 4, 18), Vector3(67*s, 1, -62), Vector3(50*s, 0, -149)]:
			block(base-Vector3.UP*7.0,Vector3(7.0,12,7.0),cast,0.28,Basis.IDENTITY,false)
			var ends := []
			for side: float in [-1,1]:
				for z: float in [-1,1]:
					var a := base + Vector3(side*3,-8,z*3)
					for i in 8:
						var w := 2.6 - i*0.31
						var b := base + Vector3(side*w,i*4,z*w)
						rod(a,b,0.15,iron,-1,5,false)
						rod(a,b - Vector3(side*w*2,0,0),0.077,iron,-1,4,false)
						rod(a,b - Vector3(0,0,z*w*2),0.077,iron,-1,4,false)
						a = b
				for i in 3:
					var arm := base + Vector3(0,19 + 4*i,0)
					var tip := arm + Vector3(side*(6.3 - i*0.8),0,0)
					rod(arm,tip,0.19,iron)
					rod(arm-Vector3.UP*2.7,tip,0.12,iron)
					var end := tip - Vector3.UP*1.3
					rod(tip,end,0.17,black)
					if not last.is_empty():
						_wire(end,last[ends.size()],5,0.061)
					ends.append(end)
			last = ends

func _wire(a: Vector3, b: Vector3, sag: float, r: float) -> void:
	var prev := a
	for i in range(1,13):
		var t := i / 12.0
		var next := a.lerp(b,t) - Vector3.UP * 4.0 * sag * t * (1.0-t)
		rod(prev,next,r,black,-1,5,false)
		prev = next

# Intake towers and the floating trash boom put the lake level in scale.
# These are well out in the reservoir. There is no path to them.
func _intakes() -> void:
	for a: float in [-31, -14, 3]:
		kit.frame = station(a, 61)
		kit.cyl(3.7,3.0,13,Transform3D(Basis(),Vector3(0,0,0)),cast,false,20)
		kit.cyl(3.59,3.59,0.53,Transform3D(Basis(),Vector3(0,6.6,0)),cast,false,20)
		for j in 20:
			var b := Basis(Vector3.UP,j*TAU/20)
			block(b*Vector3(0,2.0,3.24),Vector3(0.6,8.1,0.47),cast,0.055,b)
			rod(b*Vector3(0,6.85,3.4),b*Vector3(0,7.93,3.4),0.052,iron)
			rod(b*Vector3(0,7.9,3.4),Basis(Vector3.UP,(j+1)*TAU/20)*Vector3(0,7.9,3.4),0.065,iron)
		block(Vector3(0,7.6,0),Vector3(3.6,1.46,2.28),iron,0.12)
		_drum_at_intake()
		kit.frame = Transform3D.IDENTITY
	if flood != null:
		kit = flood.boom
	var prev := point(-64,70,-3.04)
	for i in range(-62,57,2):
		var cur := point(i,70+sin(i*0.1)*1.15,-3.04)
		rod(prev,cur,0.17,paint,-1,7,false)
		if i%8 == 0:
			rod(cur,cur+Vector3.UP*0.63,0.32,iron,0.2,7,false)
		prev = cur

	_piece()

func _drum_at_intake() -> void:
	var before := kit.frame
	kit.frame = before.translated_local(Vector3.UP*8.31)
	_drum()
	rod(Vector3(0,1,0),Vector3(0,4,0),0.08,iron)
	rod(Vector3(0,4,0),Vector3(0,4.34,0),0.14,red)
	kit.frame = before

func _water() -> void:
	var pool := surface(WATER,{noise_tex = Tex.masonry_grain(), spill = false})
	var t := kit._tool(pool,Vector3.ZERO,false)
	if flood == null:
		for a in range(-90,90,6):
			FortKit._poly(t, [point(a,42.8,-3.1),point(a+6,42.8,-3.1),point(a,480,-3.1),point(a+6,480,-3.1)], Vector3.UP,Transform3D.IDENTITY)
	FortKit._poly(t,[Vector3(-180,-84,-20),Vector3(180,-84,-20),Vector3(180,-84,400),Vector3(-180,-84,400)],Vector3.UP,Transform3D.IDENTITY)
	var torrent := surface(WATER,{noise_tex = Tex.masonry_grain(), spill = true})
	if flood != null:
		flood.jets = torrent
	var waterfall := kit._tool(torrent,Vector3.ZERO,false)
	for i in SLOTS.size():
		var xf := station(SLOTS[i],24.55,-4.45)
		kit.frame = xf
		block(Vector3(0,-1.3,-0.38),Vector3(5.1,3.2,1.2),cast,0.13)
		block(Vector3(0,-1.16,0.32),Vector3(4.0,2.43,0.34),black)
		if flood != null:
			kit = flood.valves
			kit.frame = xf
			block(Vector3(0,-1.17,0.44),Vector3(4.09,2.53,0.1),paint)
		for h in 6:
			block(Vector3(0,-0.18-h*0.38,0.51),Vector3(4.32,0.12,0.16),iron)
		_piece()
		for side: float in [-1,1]:
			block(Vector3(side*2.22,-1.35,0.6),Vector3(0.44,3.25,1.65),cast,0.07)
		block(Vector3(0,-2.72,0.82),Vector3(4.6,0.5,1.8),cast,0.09)
		if flood != null or i in [1,3,4,7]:
			# A free jet, with horizontal speed fixed and fall accelerating.
			for j in 24:
				var a := j / 24.0
				var b := (j+1) / 24.0
				var v := Vector3(0,-2.12-78*a*a,0.74+14*a)
				var w := Vector3(0,-2.12-78*b*b,0.74+14*b)
				var norm := Vector3.RIGHT.cross(v-w).normalized()
				for k in 6:
					var x := k/3.0-1.0
					var l := Vector3(x,0,-x*x*0.15)
					var r := Vector3(x+0.333333,0,-pow(x+0.333333,2)*0.15)
					FortKit._poly(waterfall,[v+l*(1.97+a),v+r*(1.97+a),w+l*(1.97+b),w+r*(1.97+b)],norm,xf)
		kit.frame = Transform3D.IDENTITY

func garrison(game: Node) -> void:
	# Fixed positions look out through the slots. Patrols can either close
	# down the carriageway or step up to another firing position on the lip.
	var rifles := []
	var runners := []
	var field := []
	for a: float in SLOTS:
		rifles.append(point(a, 26.5, 1))
		rifles.append(point(a, 29.1, 1))
		runners.append(point(a + 4, 32, 1))
		field.append(point(a - 1.5, 26.65, 1))
		field.append(point(a + 1.5, 27.45, 1))
	for a in range(-79, 81, 6):
		for r: float in [29.5, 33.8, 37.5, 41]:
			field.append(point(a, r, 1))
	game._pool("rifle", game._clear_floor(rifles))
	game._pool("runner", game._clear_floor(runners))
	for spec: Array in [
		["brute", 35, [-54, -17, 9, 48, 77]],
		["warden", 39, [-40, 23, 68]],
		["signalman", 40, [-20, 44]],
		["artillery", 38, [-5, 74]],
		["sentry", 26.3, [-48.5, -14.5, 19.5, 36.5, 70.5]],
		["sniper", 26.4, [-31.5, 2.5, 53.5]],
	]:
		var spots := []
		for a: float in spec[2]:
			spots.append(point(a, spec[1], 1))
		game._pool(spec[0], game._clear_floor(spots))
	game._pool("field", field)
	game._pool("gargoyle", [point(-33, 26, 13), point(0, 32, 10), point(30, 28, 11), point(70, 33, 12)])
	game._muster()
