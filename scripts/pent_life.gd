extends Node3D
# ---------------------------------------------------------------------------
# What goes on in the Penthouse while you are in it (pent_art.gd makes it): the
# planets go round, flames waver, a failing lamp fails; only the rooms that can
# be seen from where you are are drawn; and what is not lit by the place's own
# shaders (men, what you hold) is given the light there is where you stand.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
var art: RefCounted
var env: Environment                 # main's, once it has one
var _f := 0
var _amb := Vector3(0.05, 0.045, 0.045)
var _t := 0.0
var stand := Vector3.INF             # where it is seen from, if not from the camera (the title's is out past the glass)
var hold := 0                        # frames before anything is let out of sight: the rooms' reflections are being taken
var _eye: SubViewport

func _init(a: RefCounted) -> void:
	art = a

# A probe is taken only once some camera has it before it, one face a frame: a
# small one over the whole place, that can see nothing else, has them all taken
# while you are still on your way down.
func _ready() -> void:
	hold = art.probes * 18 + 30          # (about seventeen frames each: at fourteen the last of them were still to take as you landed)
	_eye = SubViewport.new()
	Build.props(_eye, {size = Vector2i(16, 16), render_target_update_mode = SubViewport.UPDATE_ALWAYS, gui_disable_input = true, handle_input_locally = false, positional_shadow_atlas_size = 0})
	add_child(_eye)
	var c := Camera3D.new()
	Build.props(c, {projection = Camera3D.PROJECTION_ORTHOGONAL, size = 130.0, near = 1.0, far = 120.0, cull_mask = art.PROBE_LAYER})
	var plain := Environment.new()              # (none of the picture's own work: nobody sees it)
	plain.background_mode = Environment.BG_COLOR
	c.environment = plain
	_eye.add_child(c)
	c.position = Vector3(0.0, 60.0, 0.0)
	c.rotation.x = -PI * 0.5
	c.current = true

func _process(delta: float) -> void:
	_f += 1
	if _eye != null and _f > hold:
		_eye.queue_free()
		_eye = null
	_t += delta
	for m: Array in art.moves:
		if (m[0] as Node3D).is_visible_in_tree():
			(m[0] as Node3D).rotate(m[1], float(m[2]) * delta)
	for g: Array in art.glows:
		if int(g[3]) == 0 or not is_instance_valid(g[0]):
			continue
		var l: Light3D = g[0]
		var s: float = g[4]
		match int(g[3]):
			1:
				l.light_energy = art.left * float(g[1]) * (0.88 + 0.10 * sin(_t * 9.0 + s) * sin(_t * 5.3 + s * 2.0) + 0.06 * sin(_t * 17.0 + s))
			2:
				var k := fposmod(sin(floor(_t * 11.0) * 12.9 + s) * 4375.5, 1.0)
				l.light_energy = art.left * float(g[1]) * (0.12 if k < 0.3 else (1.0 if k < 0.9 else 0.5)) * (1.0 if fposmod(_t * 0.17 + s, 1.0) < 0.45 else 0.0)
			3:
				l.light_energy = art.left * float(g[1]) * (0.55 + 0.45 * fposmod(sin(floor(_t * 1.7 + s) * 7.7) * 437.5, 1.0)) * (0.92 + 0.08 * fposmod(sin(floor(_t * 18.0)) * 917.3, 1.0))
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position if stand == Vector3.INF else stand
	if _f > hold:
		art.look_from(p)
	if env != null:
		var got: Vector3 = art.light_at(p)
		_amb = _amb.lerp(got, 1.0 - exp(-4.0 * delta))
		var e := maxf(_amb.x, maxf(_amb.y, _amb.z))
		env.ambient_light_color = Color(_amb.x / e, _amb.y / e, _amb.z / e).linear_to_srgb()
		env.ambient_light_energy = e * art.left
