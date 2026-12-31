extends RefCounted
# ---------------------------------------------------------------------------
# The Homestead's typhoon (home_art.gd): a blizzard out of the south-east. The
# house, the camp, the column and the wood are each built as it has left them
# (`gale`): the roof torn back and holed, the canopy down, the chimney in the
# rubble snapped off, the wire dead, trees over in patches. Here is what it has
# brought: snow banked in the lee of everything, in at the windows and under
# the torn roof, half over the lorries, and still coming in.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Kit = preload("res://scripts/home_kit.gd")
const Land = preload("res://scripts/home_land.gd")
const House = preload("res://scripts/home_house.gd")
const Fx = preload("res://scripts/fx.gd")

var art: RefCounted
var k: Kit
var rng := RandomNumberGenerator.new()

func _init(owner: RefCounted) -> void:
	art = owner
	k = art.kit
	rng.seed = 6150

func build() -> void:
	_indoors()
	_banks()
	_column()
	_gusts()

# On its floors: nothing to climb, a man wades it.
func _indoors() -> void:
	var top: Array = House.TOP
	for e: Array in [[-49.0, 2, -10.6, 3.2, 2.2, 0.62], [-45.6, 2, -6.4, 2.2, 1.7, 0.45], [-45.4, 2, 10.6, 2.2, 2.0, 0.55], [-43.6, 2, 1.5, 2.0, 2.0, 0.5], [-60.0, 2, -8.8, 2.9, 2.4, 0.55], [-54.9, 2, 9.2, 2.3, 2.3, 0.5],
			[-63.0, 0, 13.7, 2.4, 1.3, 0.45], [-57.0, 0, 13.6, 2.4, 1.4, 0.5], [-51.0, 0, 13.7, 2.4, 1.3, 0.42], [-45.0, 0, 13.6, 2.4, 1.4, 0.5], [-39.2, 0, 13.2, 1.9, 1.7, 0.40], [-33.0, 0, 13.2, 2.4, 1.5, 0.5],
			[-63.0, 1, 13.7, 2.3, 1.2, 0.42], [-39.0, 1, 13.5, 2.4, 1.4, 0.5], [-33.4, 1, 12.6, 1.8, 1.6, 0.45], [-28.4, 0, -2.0, 2.8, 2.2, 0.6]]:
		if not House.stands(e[1], e[0], e[2], true):
			continue
		k.cell(Vector3(e[0], 0.0, e[2]))
		k.drift(Vector3(e[0], top[e[1]], e[2]), Vector2(e[3], e[4]), e[5], rng.randf_range(-0.3, 0.3), e[0])
	# and in the pool
	k.cell(Vector3(-14.0, 0.0, -30.0))
	k.drift(Vector3(-14.6, Land.height(-14.0, -30.0) + 0.1, -31.0), Vector2(5.0, 3.0), 0.95, 0.2, 9.0)

# Banked in the lee of the walls, deep enough to be ground: you go up over them.
func _banks() -> void:
	for e: Array in [[-60.0, -17.2, 5.2, 2.5, 1.25, 0.0], [-43.4, -17.3, 4.4, 2.4, 1.05, 0.1], [-32.5, -17.2, 4.6, 2.5, 1.15, -0.1], [-69.6, -7.0, 2.6, 5.2, 1.3, 0.0], [-52.5, -42.6, 6.0, 2.3, 0.95, 0.05], [-36.0, -42.6, 4.6, 2.3, 0.9, -0.05],
			[-15.0, 22.6, 3.4, 2.0, 0.8, 0.3], [-25.0, -34.5, 2.4, 3.6, 0.9, 0.2]]:
		var c := Vector3(e[0], 0.0, e[1])
		var half := Vector2(e[2], e[3])
		var yaw: float = e[5]
		k.cell(c)
		k.drift(c, half, e[4], yaw, c.x, Callable(Land, "height"))
		var bs := Basis(Vector3.UP, yaw)
		var pts := PackedVector3Array()
		for r: Array in [[0.94, 0.02], [0.72, 0.42], [0.42, 0.80], [0.14, 0.94]]:
			for i in 12:
				var a := TAU * float(i) / 12.0
				var p := c + bs * Vector3(cos(a) * half.x * float(r[0]), 0.0, sin(a) * half.y * float(r[0]))
				pts.append(p + Vector3(0.0, Land.height(p.x, p.z) + float(e[4]) * float(r[1]) * 0.86 - 0.04, 0.0))
		art.fk.collide_hull(pts, Transform3D.IDENTITY, "snow")

# Up the side of every other thing on the road.
func _column() -> void:
	var way: Vector3 = art.main._gale_dir()
	for e: Array in art.column.places:
		var xf: Transform3D = e[0]
		if float(art.ty_hash(xf.origin)) > 0.62:
			continue
		var side := xf.basis.x * (1.0 if xf.basis.x.dot(way) > 0.0 else -1.0)
		var p := xf.origin + side * 1.75 + xf.basis.z * rng.randf_range(-1.6, 1.6)
		k.cell(p)
		k.drift(Vector3(p.x, 0.0, p.z), Vector2(1.25, rng.randf_range(2.4, 3.8)), rng.randf_range(0.7, 1.15), atan2(xf.basis.z.x, xf.basis.z.z), p.x, Callable(Land, "height"))

# What is still coming in: down through the roof onto the second floor, and in at its front windows.
func _gusts() -> void:
	var flake := QuadMesh.new()
	flake.size = Vector2(0.07, 0.07)
	flake.material = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(0.62, 0.70, 0.84, 0.9), albedo_texture = Fx.soft_dot(),
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES})
	var w: Vector3 = art.main._gale_dir()
	var at: Array = []
	# (each dies before it is down to the second floor: a CPU particle goes through whatever is under it)
	for r: Rect2 in [Rect2(-54.0, -14.0, 6.0, 28.0), Rect2(-63.0, -12.0, 6.0, 6.0), Rect2(-57.0, 6.0, 6.0, 6.0)]:
		at.append([Vector3(r.get_center().x, House.TOP[3], r.get_center().y), Vector3(r.size.x * 0.5, 0.2, r.size.y * 0.5), Vector3(w.x * 0.7, -1.0, w.z * 0.7), 2.5, 4.5, 150, 0.8])
	for x: float in [-63.0, -57.0, -51.0]:
		at.append([Vector3(x, float(House.TOP[2]) + 2.2, 15.6), Vector3(1.8, 0.9, 0.2), Vector3(w.x * 0.4, -0.12, -1.0), 8.0, 12.0, 80, 0.5])
	for g: Array in at:
		var p := CPUParticles3D.new()
		Build.props(p, {
			mesh = flake, amount = int(g[5]), lifetime = float(g[6]), position = g[0], emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX,
			emission_box_extents = g[1], direction = (g[2] as Vector3).normalized(), spread = 18.0, initial_velocity_min = float(g[3]),
			initial_velocity_max = float(g[4]), gravity = Vector3(0.0, -3.0, 0.0), scale_amount_min = 0.6, scale_amount_max = 1.4,
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, visibility_range_end = 60.0,
		})
		(art.main as Node3D).add_child(p)
		p.emitting = true                             # (only once it is in the tree)

func let_go() -> void:
	art = null
	k = null
