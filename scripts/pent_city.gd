extends RefCounted
# ---------------------------------------------------------------------------
# What is outside the Penthouse's glass (pent_art.gd): the city, its towers
# standing round this one, some lower and some higher, the streets three hundred
# metres down, the red lamps on their masts, and the rain between. None of it is
# solid or lit: each thing's shader says what it looks like from here.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Tex = preload("res://scripts/tex.gd")
const MarshKit = preload("res://scripts/marsh_kit.gd")
const BLOCK := Vector2(88.0, 72.0)       # from the middle of one street to the next
const WIDE := Vector2(22.0, 15.0)
const GROUND := -310.0

var art: RefCounted
var told: Array[ShaderMaterial] = []     # everything told of the storm and its lightning
var sheets: Array[ShaderMaterial] = []
var _falling: Array[Node3D] = []

func _init(a: RefCounted) -> void:
	art = a

func _mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	m.set_shader_parameter("grain", Tex.masonry_grain())
	m.set_shader_parameter("relief", MarshKit.relief())
	told.append(m)
	return m

func all() -> void:
	_towers()
	var road := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(5200.0, 5200.0)
	Build.props(road, {mesh = pm, material_override = _mat("res://scripts/pent_street.gdshader"), position = Vector3(0.0, GROUND, 0.0), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, gi_mode = GeometryInstance3D.GI_MODE_DISABLED, layers = 2 | 1})
	art.main.add_child(road)
	_rain()

# Each block between the streets has a tower or two on it, or four small ones;
# ours stands on the one in the middle.
func _towers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	var put: Array = []                  # [where its foot is, size, custom]
	var masts: Array = []
	for bx in range(-22, 23):
		for bz in range(-26, 27):
			var c := Vector2((float(bx) + 0.5) * BLOCK.x, (float(bz) + 0.5) * BLOCK.y)
			var far := c.length()
			if far > 1750.0:
				continue
			var room := BLOCK - WIDE - Vector2(4.0, 4.0)
			if maxf(absf(c.x) - 50.0 - room.x * 0.5, absf(c.y) - 35.0 - room.y * 0.5) < 16.0:
				continue                     # (our own)
			var lots: Array[Rect2] = []
			var kind := rng.randf()
			var o := c - room * 0.5
			if kind < 0.38:
				lots = [Rect2(o, room)]
			elif kind < 0.72:
				var cut := rng.randf_range(0.4, 0.6)
				lots = [Rect2(o, Vector2(room.x * cut - 4.0, room.y)), Rect2(o + Vector2(room.x * cut + 4.0, 0.0), Vector2(room.x * (1.0 - cut) - 4.0, room.y))]
			else:
				var u := rng.randf_range(0.42, 0.58)
				var v := rng.randf_range(0.42, 0.58)
				for q in 4:
					var a := Vector2(0.0 if q % 2 == 0 else u, 0.0 if q < 2 else v)
					var b := Vector2(u if q % 2 == 0 else 1.0, v if q < 2 else 1.0)
					lots.append(Rect2(o + a * room + Vector2(1.5, 1.5), (b - a) * room - Vector2(3.0, 3.0)))
			for l in lots:
				# most stand well under us; some reach us, and a few of those near go on past
				var h := 80.0 + 150.0 * pow(rng.randf(), 0.8)
				if rng.randf() < 0.30:
					h = rng.randf_range(230.0, 330.0)
				if rng.randf() < (0.16 if far < 520.0 else 0.09):
					h = rng.randf_range(330.0, 455.0)
				if far < 190.0:
					h = [rng.randf_range(190.0, 290.0), rng.randf_range(300.0, 352.0), rng.randf_range(350.0, 430.0)][rng.randi() % 3]
				if minf(l.size.x, l.size.y) < 22.0:
					h = minf(h, 300.0)
				var custom := Color(rng.randf(), rng.randf(), lerpf(0.10, 0.46, rng.randf()), 0.0)
				var crowned := rng.randf() < 0.30 and h > 200.0
				var at := Vector3(l.get_center().x, GROUND, l.get_center().y)
				var s := Vector2(l.size.x, l.size.y) * rng.randf_range(0.78, 1.0)
				var y := 0.0
				var tiers := 1 if rng.randf() < 0.45 or h < 150.0 else rng.randi_range(2, 4)
				for t in tiers:
					var top := h * (1.0 if t == tiers - 1 else lerpf(0.52, 1.0, float(t + 1) / float(tiers)) * rng.randf_range(0.93, 1.0))
					if top - y < 6.0:
						continue
					custom.a = (0.3 if rng.randf() < 0.6 else (0.6 if rng.randf() < 0.5 else 0.9)) if crowned and t == tiers - 1 else 0.0
					put.append([at + Vector3(0.0, y + (top - y) * 0.5, 0.0), Vector3(s.x, top - y, s.y), custom])
					y = top
					s *= rng.randf_range(0.66, 0.86)
				# what is on its roof
				if far < 900.0:
					for q in rng.randi_range(1, 3):
						var r := Vector3(rng.randf_range(0.18, 0.42) * s.x, rng.randf_range(3.0, 7.0), rng.randf_range(0.18, 0.42) * s.y)
						put.append([at + Vector3(rng.randf_range(-0.28, 0.28) * s.x, y + r.y * 0.5, rng.randf_range(-0.28, 0.28) * s.y), r, Color(rng.randf(), 0.1, 0.0, 0.0)])
				if h > 255.0 and rng.randf() < 0.6:
					var m := rng.randf_range(14.0, 46.0)
					put.append([at + Vector3(0.0, y + m * 0.5, 0.0), Vector3(1.0, m, 1.0), Color(rng.randf(), 0.1, 0.0, 0.0)])
					masts.append(at + Vector3(0.0, y + m + 0.6, 0.0))
				elif h > 200.0 and rng.randf() < 0.4:
					masts.append(at + Vector3(s.x * 0.45, y + 1.0, s.y * 0.45))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	mm.instance_count = put.size()
	for i in put.size():
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(put[i][1]), put[i][0]))
		mm.set_instance_custom_data(i, put[i][2])
	var mi := MultiMeshInstance3D.new()
	Build.props(mi, {multimesh = mm, material_override = _mat("res://scripts/pent_city.gdshader"), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, gi_mode = GeometryInstance3D.GI_MODE_DISABLED, layers = 2 | 1})
	art.main.add_child(mi)
	# the red lamps, blinking each to its own time
	var lm := MultiMesh.new()
	lm.transform_format = MultiMesh.TRANSFORM_3D
	lm.use_custom_data = true
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	lm.mesh = qm
	lm.instance_count = masts.size()
	for i in masts.size():
		lm.set_instance_transform(i, Transform3D(Basis.IDENTITY, masts[i]))
		lm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0.0, 0.0))
	var li := MultiMeshInstance3D.new()
	var red := ShaderMaterial.new()
	told.append(red)
	red.shader = Shader.new()
	red.shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled;
#include "res://scripts/pent_murk.gdshaderinc"
varying flat float on;
void vertex() {
	float t = fract(TIME * (0.32 + 0.1 * INSTANCE_CUSTOM.y) + INSTANCE_CUSTOM.x);
	on = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.30, 0.55, t));
	vec4 c = VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	float s = 5.0 + 0.012 * length(c.xyz);
	POSITION = PROJECTION_MATRIX * (c + vec4(VERTEX.xy * s, 0.0, 0.0));
	on *= exp(-length(c.xyz) / 1100.0) * out_there((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, CAMERA_POSITION_WORLD);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(1.0, 0.05, 0.03) * on * (0.9 * smoothstep(0.22, 0.06, r) + 0.22 * pow(max(1.0 - r, 0.0), 3.0));
}
"""
	Build.props(li, {multimesh = lm, material_override = red, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, extra_cull_margin = 400.0, layers = 2 | 1})
	art.main.add_child(li)

# Sheets of rain past each side of the glass, near, further and far.
func _rain() -> void:
	for q in 3:
		var out: float = [1.3, 5.0, 15.0][q]
		var m := _mat("res://scripts/pent_downpour.gdshader")
		m.set_shader_parameter("size", [0.55, 1.0, 1.9][q])
		sheets.append(m)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for s in 4:
			var b := Basis(Vector3.UP, PI * 0.5 * float(s))
			var half := (50.0 if s % 2 == 0 else 35.0) + out
			var d := (35.0 if s % 2 == 0 else 50.0) + out
			for k in 6:
				var i: int = [0, 1, 2, 0, 2, 3][k]
				var x := half * (-1.0 if i in [0, 3] else 1.0)
				var y := 16.0 if i < 2 else -40.0
				st.set_uv(Vector2(x + float(s) * 31.0, 16.0 - y))
				st.set_color(Color(1, 1, 1, 1.0 if i < 2 else 0.15))
				st.add_vertex(b * Vector3(x, y, d))
		var mi := MeshInstance3D.new()
		Build.props(mi, {mesh = st.commit(), material_override = m, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, layers = 2 | 1, visible = false})
		_falling.append(mi)
		art.main.add_child(mi)

func weather(storm: float, much: float, slant: float, fast: float) -> void:
	for m in told:
		m.set_shader_parameter("storm", storm)
	for m in sheets:
		m.set_shader_parameter("much", much)
		m.set_shader_parameter("slant", slant)
		m.set_shader_parameter("fast", fast)
	for q in _falling.size():
		_falling[q].visible = much > 0.001 and not (q == 0 and art.title)     # (the title looks in from past the nearest)

func shroud(thick: float) -> void:
	for m in told:
		m.set_shader_parameter("murk", thick)

func flash(v: float, way: Vector3) -> void:
	for m in told:
		m.set_shader_parameter("flash", v)
		m.set_shader_parameter("bolt", way)
