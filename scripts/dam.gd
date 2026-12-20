extends "res://scripts/map_art.gd"
# THE DAM. Looking down the gorge (+Z), the reservoir is behind the arch.
# Stations are in degrees, increasing west to east. The first and last slots
# are 147 m apart as the crow flies, but 242 m apart along the carriageway.
const Hud = preload("res://scripts/hud.gd")
const Sfx = preload("res://scripts/sfx.gd")
const CAST = preload("res://scripts/dam_concrete.gdshader")
const WATER = preload("res://scripts/dam_water.gdshader")
# World metres. Keep guardrails, steps and firing heights at human scale.
const R := 102.0
const EDGE := 75.0
const BACK := 129.0
const SHELF := 83.4   # the break line, clear of the carriageway and all pod hulls
const PIER := 79.35
const CROSSFIRE := 165.0   # covers the long chord within a rifle round's 180 m flight
const WIDTH := BACK - EDGE
const RADII := Vector4(R, EDGE, SHELF, BACK)
const SLOTS := [-65.5, -48.5, -31.5, -14.5, 2.5, 19.5, 36.5, 53.5, 70.5]
# Depth of each spillway pier's return. Long ones break up the inside run.
const RETURNS := [0.0, 13.5, 3.45, 0.0, 14.4, 7.8, 0.0, 4.95, 7.8, 0.0]
# Angle, inboard end radius, height. Breakwaters on the reservoir side
# force a crossing in the open between piers. Leave the pod bays clear.
const BAFFLES := [
	[-62, 111.6, 1.25], [-50.5, 92.85, 2.45], [-37.75, 95.25, 2.15],
	[-13, 106.8, 1.22], [5.1, 91.8, 2.65], [17, 103.8, 1.35],
	[43.35, 96.9, 2.35], [55.5, 93.0, 2.5], [63, 111.0, 1.3],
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

# The flood sheet, deck collision and spawn removal use identical boundaries.
static func sector(angle: float) -> int:
	var mid := floori((angle+84.0)/6.0)*6-81
	return clampi(roundi((mid+74)/17.0),0,9)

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
	for a: float in [-70, -38, -3, 30, 63]:
		var wash := AudioStreamPlayer3D.new()
		Build.props(wash, {
			stream = Sfx._stream("env_loop_surf"), position = point(a,70,-8),
			volume_db = -15.0, pitch_scale = 0.82 if a < 0 else 1.12,
			unit_size = 17.0, max_distance = 69.0,
		})
		game.add_child(wash)
		wash.play()

func _gate_marks(game: Node3D) -> void:
	for i in RETURNS.size():
		var mark := Label3D.new()
		var xf := station(-74 + i*17,PIER+4.52,1.91).translated_local(Vector3(-4.52,0,0))
		Build.props(mark, {
			font = Hud.display(2), text = "%02d" % (i+1), font_size = 94, pixel_size = 0.015,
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
		directional_shadow_max_distance = 210.0, light_angular_distance = 3.0,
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
		fog_enabled = true, fog_density = 0.0026, fog_light_color = Color("8798aa"),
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
		var m := surface(CAST, {grain = Tex.masonry_grain(), stain = Tex.macro(), kind = kind, radii = RADII})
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
	for a in range(-84, 84, 2):
		var edge := EDGE if flood == null else SHELF
		var left := point(a, edge)
		var right := point(a + 2, edge)
		var far_l := point(a, BACK)
		var far_r := point(a + 2, BACK)
		var top := [left, far_l, far_r, right]
		FortKit._poly(road, top, Vector3.UP, Transform3D.IDENTITY)
		faces.append_array(PackedVector3Array([left, far_l, far_r, left, far_r, right]))
		var inward := station(a + 1).basis.z
		if flood != null:
			# The exposed cut is part of the permanent core. The parapet
			# and the strip people stand on fall with their own pier.
			var foot_l := point(a, EDGE, -8.4)
			var foot_r := point(a + 2, EDGE, -8.4)
			FortKit._poly(wall, [left, right, foot_r, foot_l], (inward + Vector3.UP).normalized(), Transform3D.IDENTITY)
			_piece(sector(a + 1))
			flood.slab(kit, [point(a, EDGE), left, right, point(a+2, EDGE)], foot_l, foot_r, inward, deck, cast)
			left = foot_l
			right = foot_r
		FortKit._poly(wall, [left, right, point(a + 2, 59, -186), point(a, 59, -186)], (inward + Vector3.UP / 12.0).normalized(), Transform3D.IDENTITY)
		FortKit._poly(wall, [far_l, far_r, far_r + Vector3.DOWN * 9, far_l + Vector3.DOWN * 9], -inward, Transform3D.IDENTITY)
		# Both parapets are below a rifle muzzle. Handrails are open.
		for r: float in [EDGE + 0.25, BACK - 0.25]:
			if r > R:
				_piece()
			var h := 0.67 if r < R else 0.89
			var w := 2.0 * r * sin(deg_to_rad(1.0))
			kit.box(Vector3(w + 0.025, h + 0.32, 0.54), station(a + 1, r * cos(deg_to_rad(1.0)), (h - 0.32) * 0.5), cast, true, 0.045)
			var p := point(a, r, h)
			rod(p - Vector3.UP * 0.07, p + Vector3.UP * 0.43, 0.047, iron)
			rod(p + Vector3.UP * 0.4, point(a + 2, r, h + 0.4), 0.041, zinc)
			rod(p + Vector3.UP * 0.17, point(a + 2, r, h + 0.17), 0.023, iron)
		for r: float in [118.9, 120.4]:
			beam(point(a, r, -0.024), point(a + 2, r, -0.024), 0.072, 0.078, zinc, 0.006)
		if a % 6 == 0:
			_drain(a)
	var floor_mesh := ConcavePolygonShape3D.new()
	floor_mesh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = floor_mesh
	kit.body.add_child(cs)

func _drain(a: float) -> void:
	kit.frame = station(a, 125.6)
	block(Vector3.ZERO, Vector3(1.32, 0.016, 0.44), black, 0)
	for i in 16:
		block(Vector3(-0.6 + i * 0.08, 0.011, 0), Vector3(0.038, 0.016, 0.45), iron, 0)
	kit.frame = Transform3D.IDENTITY

func _pier(i: int) -> void:
	var a := -74.0 + i * 17.0
	var height := 3.35 + (i % 3) * 0.24
	kit.frame = station(a, PIER)
	# Below the muzzle the foundation is full depth. Set the face back
	# above the parapet so oblique shots can also reach the central bays.
	kit.box(Vector3(13.74, 8.92, 9.0), Transform3D(Basis(), Vector3(0, -3.74, 0)), cast, true, 0.07)
	kit.box(Vector3(12.36, height - 0.68, 5.31), Transform3D(Basis(), Vector3(0, height * 0.5 + 0.34, -1.845)), cast, true, 0.077)
	block(Vector3(0, height + 0.085, -0.48), Vector3(13.35, 0.2, 8.46), cast, 0.047)
	if i == 0:
		# Shield the hatch. The first slot opens once you leave the pod.
		kit.frame = station(-70.5, 87.15)
		_panel(0, 2.4, 2.8, 10.65)
		kit.frame = station(a, PIER)
	# The concrete ribs below the sluices survive a lost pier.
	var rib := Vector3(0, -96, 11.45)
	if flood == null:
		block(rib, Vector3(10.8, 179, 9.1), cast, 0.12, Basis(Vector3.RIGHT, -0.085), false)
	else:
		flood.base.box(Vector3(10.8, 179, 9.1), kit.frame * Transform3D(Basis(Vector3.RIGHT, -0.085),rib), cast, false, 0.12, false)
	for side: float in [-1.0, 1.0]:
		block(Vector3(side * 5.94, 0.98, -4.525), Vector3(0.14, 1.96, 0.09), iron)
		block(Vector3(side * 5.94, 1.51, -4.58), Vector3(0.132, 0.34, 0.03), zinc)
		for y: float in [0.18, 1.84]:
			rod(Vector3(side * 5.94, y, -4.57), Vector3(side * 5.94, y, -4.625), 0.042, zinc, -1, 6)
	var d: float = RETURNS[i]
	if d > 0:
		_panel(-4.48 - d * 0.5, d, height - 0.47, 1.55)
	kit.frame = Transform3D.IDENTITY

func _panel(z: float, depth: float, h: float, w: float) -> void:
	kit.box(Vector3(w, h, depth), Transform3D(Basis(), Vector3(0, h * 0.5, z)), cast, true, 0.065)
	block(Vector3(0, h + 0.035, z), Vector3(w + 0.065, 0.092, depth + 0.035), cast, 0.025)
	for side: float in [-1.0, 1.0]:
		block(Vector3(side * w * 0.5, 0.125, z), Vector3(0.22, 0.25, depth - 0.02), cast, 0.043)

func _baffle(a: float, r: float, h: float) -> void:
	kit.frame = station(a, r)
	var d := BACK - 0.44 - r
	_panel(-d * 0.5, d, h, 1.15)
	# Reinforced nose and a recessed pair of reflectors on the traffic side.
	kit.box(Vector3(1.32, h + 0.22, 1.15), Transform3D(Basis(), Vector3(0, h * 0.5 + 0.11, 0)), cast, true, 0.08)
	block(Vector3(0, h - 0.33, 0.581), Vector3(0.84, 0.19, 0.03), iron)
	for side: float in [-1.0, 1.0]:
		block(Vector3(side * 0.27, h - 0.33, 0.601), Vector3(0.24, 0.09, 0.016), zinc, 0)
	kit.frame = Transform3D.IDENTITY

func _abutment(side: float) -> void:
	kit.frame = station(84.0 * side)
	kit.box(Vector3(3.2, 18, 62), Transform3D(Basis(), Vector3(side * 1.62, -1, 0)), cast)
	kit.box(Vector3(0.28, 5.6, 23), Transform3D(Basis(), Vector3(-side * 0.07, 2.8, 0)), iron)
	for i in range(-37, 38):
		block(Vector3(-side * 0.24, 2.8, i * 0.3), Vector3(0.13, 5.57, 0.14), iron)
	for s: float in [-1.0, 1.0]:
		kit.box(Vector3(1.8, 7.8, 2.1), Transform3D(Basis(), Vector3(-side * 0.57, 3.9, s * 12.15)), cast)
		for y: float in [0.36, 2.8, 5.35]:
			block(Vector3(-side * 0.36, y, 5.6 * s), Vector3(0.14, 0.2, 11.2), iron)
		beam(Vector3(-side * 0.36, 0.36, s * 11.2), Vector3(-side * 0.36, 5.35, s * 0.06), 0.12, 0.19, iron)
		block(Vector3(-side * 1.36, 4, s * 12.15), Vector3(0.18, 0.25, 0.55), lamp)
	kit.frame = Transform3D.IDENTITY

# Hoists alternate with empty piers. The two travelling cranes sit over
# the sluices, clear of both the road and the lines of fire beneath.
func _plant() -> void:
	for i in RETURNS.size():
		var a := -74.0 + i*17
		_piece(i)
		var h := 3.54 + (i % 3)*0.24
		kit.frame = station(a, PIER, h)
		var plinth := kit.frame
		kit.frame = plinth.translated_local(Vector3(0,0,-2.9))
		if i in [0,3,4,5,8,9]:
			_drum()
			kit.collide_box(Vector3(3.46,1.81,1.43),Transform3D(Basis(),Vector3(0,0.89,0)),"steel")
		else:
			block(Vector3(0,0.19,0),Vector3(3.55,0.38,2.45),iron,0.05)
		# A pair of ribbed housings flanks the winding gear.
		for side: float in [-1,1]:
			var centre := Vector3(side*4.6,0.57,0)
			kit.box(Vector3(2.1,1.15,2.3), Transform3D(Basis(), centre), iron, true, 0.08)
			for k in 5:
				block(centre + Vector3(0,0.59,k*0.4-0.8),Vector3(2.18,0.08,0.13),paint)
		# Paired hydraulic lines down the back. A junction box covers the
		# bends where the feed disappears into the pier.
		for x: float in [1.19,1.31]:
			rod(Vector3(x,0.23,-0.75),Vector3(x,0.23,-1.83),0.044,iron)
			rod(Vector3(x,0.23,-1.83),Vector3(x,0.19-h,-1.83),0.044,iron)
		block(Vector3(1.25,1.38-h,-1.78),Vector3(0.64,0.98,0.31),iron,0.035)
		block(Vector3(1.25,1.38-h,-1.95),Vector3(0.56,0.88,0.05),paint)
		for k in 4:
			block(Vector3(1.25,1.6-h+k*0.05,-1.99),Vector3(0.36,0.024,0.048),black,0)
		block(Vector3(1.1,1.26-h,-2.0),Vector3(0.06,0.16,0.065),zinc)
		kit.frame = Transform3D.IDENTITY
	_piece(1)
	_crane(-48.5, 15.8)
	_piece(7)
	_crane(53.5, 17.2)
	_piece()
	var last := Vector3.ZERO
	for a in range(-78,83,8):
		var head := point(a,BACK-0.23,7.5)
		var tip := point(a,BACK-3.2,8.05)
		rod(point(a,BACK-0.23,0.6),head,0.125,iron,0.075,10)
		rod(point(a,BACK-0.23,0.6),point(a,BACK-0.23,1.65),0.19,iron)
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
		kit.frame = station(a,BACK-6)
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
	kit.frame = station(a,PIER)
	for s: float in [-1,1]:
		for z: float in [-1,1]:
			var heel := Vector3(11.72*s,4.12,z*1.73-1.55)
			var top := Vector3(11.72*s,h,z*1.0-1.55)
			beam(heel,top,0.58,0.65,paint)
			kit.collide_box(Vector3(0.58,h-4.12,0.65),Transform3D(Basis(Quaternion(Vector3.UP,(top-heel).normalized())),(top+heel)*0.5),"steel")
			beam(heel.lerp(top,0.69),top-Vector3.RIGHT*s*5.5,0.25,0.28,paint)
			beam(heel.lerp(top,0.07),top-Vector3.BACK*z,0.17,0.17,iron)
			block(heel-Vector3.UP*0.35,Vector3(0.96,1.14,1.1),iron)
		# A fixed ladder, with its feet on the pier and both rails tied into the gantry.
		for z: float in [-2.01,-1.09]:
			block(Vector3(12.15*s,(h+3.5)*0.5,z),Vector3(0.088,h-3.5,0.082),iron)
		for j in int((h-4.38)/0.36):
			block(Vector3(12.15*s,4.45+j*0.36,-1.55),Vector3(0.067,0.044,0.92),zinc,0.005)
		block(Vector3(s*11.72,h,-1.55),Vector3(1.34,0.49,4),iron)
		block(Vector3(s*11.72,5.4,-3.46),Vector3(0.51,0.28,0.24),lamp)
	for y: float in [h,h+2.6]:
		block(Vector3(0,y,-1.55),Vector3(33.6,0.38,3.03),paint,0.035)
	for z: float in [-2.9,-0.2]:
		for k in 24:
			var x := -16.56 + k*1.38
			beam(Vector3(x,h+(k%2)*2.6,z),Vector3(x+1.38,h+((k+1)%2)*2.6,z),0.17,0.17,paint)
			block(Vector3(x,h+3.16,z),Vector3(0.041,1.12,0.041),iron,0)
		for y: float in [h+3.16,h+3.7]:
			rod(Vector3(-16.56,y,z),Vector3(15.18,y,z),0.036,iron)
	block(Vector3(6.55,h+3.51,-1.55),Vector3(4.1,1.8,2.55),iron,0.04)
	block(Vector3(7.28,h+4.59,-1.55),Vector3(0.22,0.36,0.22),red)
	block(Vector3(-1.34,h-0.36,-1.55),Vector3(3.7,0.75,3.12),iron)
	for s: float in [-1,1]:
		rod(Vector3(-1.34+s*0.68,h-0.56,-1.55),Vector3(-1.34+s*0.26,h-5.25,-1.55),0.04,black)
	rod(Vector3(-1.34,h-5.27,-1.75),Vector3(-1.34,h-5.27,-1.35),0.4,iron)
	block(Vector3(-1.34,h-5.79,-1.55),Vector3(0.32,0.49,0.31),paint,0.06)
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
				var p := Vector3(s*x*3, y*2, z*3)
				line.append(p)
				var k := line.size() - 1
				if last.is_empty() or k == 0:
					continue
				var a: Vector3 = last[k-1]
				var b: Vector3 = last[k]
				var c: Vector3 = line[k-1]
				_facet(stone, a, b, p, s)
				_facet(stone, a, p, c, s)
				if k >= 3 and k <= 6 and absf(z) < 190:
					for j in rng.randi_range(27, 50):
						var t := rng.randf()
						var base := a.lerp(p,t).lerp(b if j%2 else c,rng.randf())
						if base.z < R and absf(base.x) < BACK+11:
							continue
						var scale := rng.randf_range(0.73,1.86)
						forest.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(scale*0.63,scale,scale*0.63)),base - Vector3.UP*1.05))
			last = line
		# Broken basalt at the abutments. Leave the roadway itself clear.
		for j in 26:
			var x := rng.randf_range(28, 76)
			var z := rng.randf_range(42, 61)
			var h := rng.randf_range(19, 38) + (x - 28) * 0.42
			var xf := Transform3D(Basis(Vector3.UP, rng.randf()), Vector3(x*s*3, h*0.48 - 10, z*3))
			var mesh := FortKit.rock(1760+j, Vector3(48, h*3.1, 57))
			kit.arrays(mesh.surface_get_arrays(0), xf, rock, false)
		# Outcrops in the gorge rise from the water, including below
		# the rock shelves that close the road at each end.
		for j in 33:
			var z := 40 + j*5.8
			var x := 27.0 + maxf(0,z-57)*0.29 + rng.randf_range(-2,6)
			var h := rng.randf_range(148,220)
			var xf := Transform3D(Basis(Vector3.UP,rng.randf()), Vector3(x*s*3,-176,z*3))
			kit.cyl(42,21,h,xf.translated_local(Vector3.UP*h*0.5),rock,false,8,false)
			var cap := FortKit.rock(1840+j,Vector3(54,36,57))
			kit.arrays(cap.surface_get_arrays(0),xf.translated_local(Vector3.UP*h),rock,false)
		for j in 12:
			var x := (147.0 + rng.randf_range(-24,32)) * s
			var z := -280.0 + 51.0 * j
			var top := rng.randf_range(46, 112)
			var mesh := FortKit.rock(1800+j, Vector3(462, top*4, 438))
			kit.arrays(mesh.surface_get_arrays(0), Transform3D(Basis(),Vector3(x*3,-12,z*3)), rock, false)
	for i in range(-3,4):
		var mesh := FortKit.rock(1890+i, Vector3(534, rng.randf_range(160,310), 408))
		for z: float in [-230, 297]:
			kit.arrays(mesh.surface_get_arrays(0), Transform3D(Basis(),Vector3(i*225,-18,z*3)), rock, false)
	# The river bends out of sight behind the spur at the end of the valley.
	for i in range(-4,5):
		var base := Vector3(i*102,-70,717+sin(i)*93)
		kit.cyl(153,66,300,Transform3D(Basis(),base),rock,false,9,false)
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
		for base: Vector3 in [Vector3(162*s, 8, 54), Vector3(201*s, 2, -186), Vector3(150*s, 0, -447)]:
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
						_wire(end,last[ends.size()],12,0.08)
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
		kit.frame = station(a, 164)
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
	var prev := point(-64,186,-3.04)
	for i in range(-62,57,2):
		var cur := point(i,186+sin(i*0.1)*1.15,-3.04)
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
	var pool := surface(WATER,{noise_tex = Tex.masonry_grain(), radii = RADII, spill = false})
	var t := kit._tool(pool,Vector3.ZERO,false)
	if flood == null:
		for a in range(-90,90,2):
			FortKit._poly(t, [point(a,BACK-0.2,-3.1),point(a+2,BACK-0.2,-3.1),point(a,1050,-3.1),point(a+2,1050,-3.1)], Vector3.UP,Transform3D.IDENTITY)
	FortKit._poly(t,[Vector3(-420,-168,-20),Vector3(420,-168,-20),Vector3(420,-168,1000),Vector3(-420,-168,1000)],Vector3.UP,Transform3D.IDENTITY)
	var torrent := surface(WATER,{noise_tex = Tex.masonry_grain(), radii = RADII, spill = true})
	if flood != null:
		flood.jets = torrent
	var waterfall := kit._tool(torrent,Vector3.ZERO,false)
	for i in SLOTS.size():
		var xf := station(SLOTS[i],EDGE-0.45,-4.45)
		kit.frame = xf
		block(Vector3(0,-1.3,-0.38),Vector3(15.3,3.2,1.2),cast,0.13)
		block(Vector3(0,-1.16,0.32),Vector3(12.0,2.43,0.34),black)
		if flood != null:
			kit = flood.valves
			kit.frame = xf
			block(Vector3(0,-1.17,0.44),Vector3(12.09,2.53,0.1),paint)
		for h in 6:
			block(Vector3(0,-0.18-h*0.38,0.51),Vector3(12.32,0.12,0.16),iron)
		_piece()
		for side: float in [-1,1]:
			block(Vector3(side*6.42,-1.35,0.6),Vector3(0.84,3.25,1.65),cast,0.07)
		block(Vector3(0,-2.72,0.82),Vector3(13.6,0.5,1.8),cast,0.09)
		if flood != null or i in [1,3,4,7]:
			# A free jet, with horizontal speed fixed and fall accelerating.
			for j in 24:
				var a := j / 24.0
				var b := (j+1) / 24.0
				var v := Vector3(0,-2.12-162*a*a,0.74+22*a)
				var w := Vector3(0,-2.12-162*b*b,0.74+22*b)
				var norm := Vector3.RIGHT.cross(v-w).normalized()
				for k in 6:
					var x := k/3.0-1.0
					var l := Vector3(x,0,-x*x*0.15)
					var r := Vector3(x+0.333333,0,-pow(x+0.333333,2)*0.15)
					FortKit._poly(waterfall,[v+l*(5.96+a),v+r*(5.96+a),w+l*(5.96+b),w+r*(5.96+b)],norm,xf)
		kit.frame = Transform3D.IDENTITY

func garrison(game: Node) -> void:
	# Fixed positions look out through the slots. Patrols can either close
	# down the carriageway or step up to another firing position on the lip.
	var rifles := []
	var runners := []
	var field := []
	for a: float in SLOTS:
		rifles.append(point(a, 78, 1))
		rifles.append(point(a, 87.3, 1))
		runners.append(point(a + 4, 96, 1))
		field.append(point(a - 1.5, 79.95, 1))
		field.append(point(a + 1.5, 82.35, 1))
	for a in range(-79, 81, 6):
		for r: float in [88.5, 101.4, 112.5, 123]:
			field.append(point(a, r, 1))
	game._pool("rifle", game._clear_floor(rifles))
	game._pool("runner", game._clear_floor(runners))
	for spec: Array in [
		["brute", 105, [-54, -17, 9, 48, 77]],
		["warden", 117, [-40, 23, 68]],
		["signalman", 120, [-20, 44]],
		["artillery", 114, [-5, 74]],
		["sentry", 78.9, [-48.5, -14.5, 19.5, 36.5, 70.5]],
		["sniper", 79.2, [-31.5, 2.5, 53.5]],
	]:
		var spots := []
		for a: float in spec[2]:
			spots.append(point(a, spec[1], 1))
		game._pool(spec[0], game._clear_floor(spots))
	game._pool("field", field)
	game._pool("gargoyle", [point(-33, 78, 13), point(0, 96, 10), point(30, 84, 11), point(70, 99, 12)])
	game._muster()
