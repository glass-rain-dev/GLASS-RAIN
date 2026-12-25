extends Node3D
# Daybreak's arm with the blade out of it: a gloved right fist at the end of its
# forearm (hands.gd, as the guns' are), built in its own frame: the forearm runs
# back toward you down +Z, the fist palm down at the origin, the fingers curled
# under; and in the underside of the wrist the blade, slid out by `slide`. The
# ending drives it into THE RAIN (ending.gd); in ACT II it is your melee, on the
# left arm (player.gd THE SWORD: the same, mirrored). Until 2026-12-24 it was
# ending.gd's own.

const Build = preload("res://scripts/build.gd")
const Hands = preload("res://scripts/hands.gd")

const BLADE_LEN := 0.58
const BLADE_Y := -0.048       # (under the fist, in the arm's space)
const SLIT := 0.06            # the arm-space z it slides out at (the cuff's edge)
const BLADE_COL := Color(0.32, 0.7, 1.0)
const BLADE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float cut = 0.0;
uniform vec4 col : source_color = vec4(0.32, 0.7, 1.0, 1.0);
uniform float power = 1.0;
varying float lz;
varying float edge;
void vertex() {
	lz = VERTEX.z;
	edge = UV.x;
}
void fragment() {
	if (lz > cut) { discard; }
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.5);
	float shimmer = 0.85 + 0.15 * sin(TIME * 23.0 + lz * 40.0);
	float hone = smoothstep(0.75,0.98,edge);
	float spine = 1.0-smoothstep(0.0,0.15,edge);
	float glint = 0.22*pow(max(cos(19.0*lz+TIME*7.0),0.0),12.0);
	vec3 metal = mix(col.rgb*(1.12+glint),vec3(1.52),0.16+0.43*rim+0.50*hone+0.23*spine);
	ALBEDO = metal * power * shimmer;
}
"""
const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
uniform float cut = 0.0;
uniform vec4 col : source_color = vec4(0.32, 0.7, 1.0, 1.0);
uniform float power = 1.0;
varying float lz;
void vertex() { lz = VERTEX.z; }
void fragment() {
	if (lz > cut) { discard; }
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float a = across * across * (0.75 + 0.25 * sin(TIME * 13.0 + UV.y * 24.0));
	ALBEDO = col.rgb * 1.6 * power;
	ALPHA = clamp(a * 0.6 * power, 0.0, 1.0);
}
"""

var blade: Node3D
var mats: Array = []
var light: OmniLight3D
var gates: Array[Node3D] = []

func _init() -> void:
	# the grip's frame: its Y across the knuckles (index to little finger, right
	# to left in the arm's space), the fingers closing round it from the back of
	# the hand (its +X, up) over the front and under
	var gf := Node3D.new()
	gf.transform = Transform3D(Basis(Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0)), Vector3.ZERO)
	add_child(gf)
	var h := Hands.new("ending_fist")
	var hd := Vector2(0.012, 0.014)
	var hk := 0.011
	var mcp: Array = []
	var sk := Vector3.ZERO
	for f in [[0.034, 0.0128, 0.004, [0.05, 0.033, 0.026]], [0.011, 0.0134, 0.004, [0.054, 0.035, 0.028]],
			[-0.012, 0.0128, 0.006, [0.05, 0.033, 0.026]], [-0.033, 0.0112, 0.01, [0.042, 0.028, 0.023]]]:
		mcp.append(h.wrap_finger(gf, f[0], f[1], f[2], f[3], 1.0, Vector2.ZERO, hd, hk))
		sk += mcp[mcp.size() - 1] / 4.0
	var wrist := h.hand_body(gf, mcp, Vector3.RIGHT, Vector3.BACK, Vector3(-0.04, 0.0, 0.0), Vector3(-0.15, 0.0, 1.0))
	h.thumb(gf, [sk.lerp(wrist, 0.55) + Vector3(-0.02, 0.012, 0.0), Vector3(-0.024, 0.05, 0.02), Vector3(-0.034, 0.046, -0.006),
		Vector3(-0.036, 0.03, -0.026), Vector3(-0.031, 0.012, -0.034)], 0.0132, Vector3(-1.0, 0.0, -0.4).normalized())
	var parts := preload("res://scripts/gun_parts.gd").new()
	var finish := {
		"dark": Build.mat({albedo_color=Color("16191c"),metallic=0.55,roughness=0.54}),
		"oxide": Build.mat({albedo_color=Color("34383b"),metallic=0.66,roughness=0.44}),
		"steel": Build.mat({albedo_color=Color("777b80"),metallic=0.83,roughness=0.32}),
		"recess": h.m["seam"],
	}
	var guide := parts.fit(self,parts.guide,finish)
	guide.position = Vector3(0,BLADE_Y,SLIT)
	for side in [-1,1]:
		var gate := parts.fit(guide,parts.shutter,finish)
		gate.rotation.z = PI if side<0 else 0.0
		gates.append(gate)
	# the blade: double-edged, flat to the floor, a diamond in section; and the
	# light round it, both cut off at the slit so it comes out of the arm
	blade = Node3D.new()
	add_child(blade)
	var core := ShaderMaterial.new()
	core.shader = Shader.new()
	core.shader.code = BLADE_SHADER
	var halo := ShaderMaterial.new()
	halo.shader = Shader.new()
	halo.shader.code = HALO_SHADER
	for m in [core, halo]:
		(m as ShaderMaterial).set_shader_parameter("col", BLADE_COL)
		mats.append(m)
	var bm := MeshInstance3D.new()
	Build.props(bm, {mesh = _blade_mesh(), material_override = core, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	blade.add_child(bm)
	var hm := MeshInstance3D.new()
	Build.props(hm, {mesh = _halo_mesh(), material_override = halo, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	blade.add_child(hm)
	light = OmniLight3D.new()
	Build.props(light, {light_color = BLADE_COL.lightened(0.2), omni_range = 3.2, light_energy = 0.0, shadow_enabled = false,
		position = Vector3(0.0, 0.0, -BLADE_LEN * 0.5)})
	blade.add_child(light)
	slide(0.0)

# The blade out by `out` (0 to 1): slid forward from inside the forearm, and
# nothing of it shown behind the slit.
func slide(out: float, power := 1.0) -> void:
	var z := lerpf(SLIT + BLADE_LEN + 0.02, SLIT + 0.03, out)
	blade.position = Vector3(0.0, BLADE_Y, z)
	var spread := 0.004+0.006*smoothstep(0.0,0.075,out)
	gates[0].position.y = -spread
	gates[1].position.y = spread
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter("cut", SLIT - z)
		(m as ShaderMaterial).set_shader_parameter("power", (0.6 + 0.6 * out) * power)
	light.light_energy = 2.2 * out * power
	light.position.z = -BLADE_LEN * (0.15 + 0.5 * out)

static func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# a diamond section (edge, spine top, edge, spine under) from the base (z 0)
	# to the point (z -BLADE_LEN): widest a little way up, a long taper
	var rows := [[0.0, 0.019, 0.006], [-0.06, 0.022, 0.006], [-0.3, 0.017, 0.005], [-0.48, 0.009, 0.0035], [-BLADE_LEN, 0.0, 0.0]]
	var ring: Array = []
	for r: Array in rows:
		var z: float = r[0]
		var w: float = r[1]
		var th: float = r[2]
		ring.append([Vector3(w, 0.0, z), Vector3(0.0, th, z), Vector3(-w, 0.0, z), Vector3(0.0, -th, z)])
	for i in rows.size() - 1:
		for k in 4:
			var a: Vector3 = ring[i][k]
			var b: Vector3 = ring[i][(k + 1) % 4]
			var c: Vector3 = ring[i + 1][k]
			var d: Vector3 = ring[i + 1][(k + 1) % 4]
			var n := (b - a).cross(c - a).normalized()
			var vertices := [a,b,c,b,d,c]
			for j in 6:
				st.set_normal(n)
				var on_edge := (k+int(j in [1,3,4]))%2==0
				st.set_uv(Vector2(1.0 if on_edge else 0.0,0))
				st.add_vertex(vertices[j])
	return st.commit()

static func _halo_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.07
	var z0 := 0.02
	var z1 := -BLADE_LEN - 0.06
	var q := [[Vector3(-w, 0.0, z0), Vector2(0.0, 0.0)], [Vector3(w, 0.0, z0), Vector2(1.0, 0.0)],
		[Vector3(-w, 0.0, z1), Vector2(0.0, 1.0)], [Vector3(w, 0.0, z1), Vector2(1.0, 1.0)]]
	for i in [0, 1, 2, 1, 3, 2]:
		st.set_normal(Vector3.UP)
		st.set_uv(q[i][1])
		st.add_vertex(q[i][0])
	return st.commit()
