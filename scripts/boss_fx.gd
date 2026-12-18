extends RefCounted
# Contact effects in world space. Leave the middle clear and let a few
# heavier pieces outrun the softer spray. No damage or screen effects.
const Fx = preload("res://scripts/fx.gd")
const Build = preload("res://scripts/build.gd")

static func plume(scene: Node, at: Vector3, direction: Vector3, tint: Color, size: float, speed: float, life: float, count: int) -> void:
	if not scene: return
	var p := Fx._emitter(scene,at,Fx._sprite("boss_mist","smoke",false),count,life)
	Build.props(p,{
		direction = direction.normalized(), spread = 34.0, gravity = Vector3.UP*0.45,
		initial_velocity_min = speed*0.4, initial_velocity_max = speed,
		damping_min = speed*0.75, damping_max = speed, angle_max = 360.0,
		angular_velocity_min = -90.0, angular_velocity_max = 90.0,
		scale_amount_min = size*0.4, scale_amount_max = size,
	})
	p.scale_amount_curve = Fx._curve([Vector2(0,0.18),Vector2(0.36,0.81),Vector2(1,1.38)])
	p.color_ramp = Fx._ramp([[0.0,Color(tint,tint.a*0.48)],[0.12,tint],[1.0,Color(tint,0)]])
	p.restart()

static var _drop: SphereMesh

static func spray(scene: Node, at: Vector3, normal: Vector3, tint: Color, size: float, speed: float, count: int) -> void:
	if not scene: return
	if _drop==null:
		_drop=SphereMesh.new()
		Build.props(_drop,{radius=.18,height=1.0,radial_segments=6,rings=3})
		_drop.material=Build.mat({vertex_color_use_as_albedo=true,roughness=.27,
			transparency=BaseMaterial3D.TRANSPARENCY_ALPHA})
	var p := Fx._emitter(scene,at,_drop,count,0.5)
	Build.props(p,{
		direction = normal.normalized(), spread = 64.0, gravity = Vector3.DOWN*13.0,
		initial_velocity_min = speed*0.44, initial_velocity_max = speed,
		particle_flag_align_y = true, scale_amount_min = size*0.3, scale_amount_max = size,
	})
	p.scale_amount_curve = Fx._curve([Vector2(0,0.38),Vector2(0.13,1),Vector2(1,0.05)])
	p.color_ramp = Fx._ramp([[0.0,tint],[0.58,tint],[1.0,Color(tint,0)]])
	p.restart()

# Keep the outside line at the actual hit radius. Only the clock inside shrinks.
static func zone(scene: Node, at: Vector3, radius: float, rim := Color(1.0, 0.23, 0.08), centre := Color(1.0, 0.67, 0.38)) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/strike_zone.gdshader")
	mat.set_shader_parameter("rim", rim)
	mat.set_shader_parameter("centre", centre)
	mat.set_shader_parameter("left", 1.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (2.0 * radius / 0.972)
	plane.material = mat
	var mark := MeshInstance3D.new()
	mark.mesh = plane
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(mark)
	mark.global_position = at + Vector3.UP * 0.1
	return mark

static func ground(scene: Node, at: Vector3, tint: Color, size := 1.0) -> void:
	if not scene: return
	var p := Fx._emitter(scene,at+Vector3.UP*0.09,Fx._sprite("boss_mist","smoke",false),13,0.61)
	Build.props(p,{
		direction=Vector3.FORWARD, spread=180.0, flatness=1.0, gravity=Vector3.UP*0.64,
		initial_velocity_min=2.1*size,initial_velocity_max=5.4*size,
		damping_min=3.0*size,damping_max=7.0*size,angle_max=360.0,
		scale_amount_min=0.45*size,scale_amount_max=1.32*size,
	})
	p.scale_amount_curve=Fx._curve([Vector2(0,0.14),Vector2(0.2,0.68),Vector2(1,1.22)])
	p.color_ramp=Fx._ramp([[0.0,Color(tint,0.0)],[0.13,tint],[1.0,Color(tint,0.0)]])
	p.restart()

# Sample the two ends of the moving edge. The trail dies on its own in
# a fraction of a second, including on an interrupted swing or teleport.
class Sweep extends MeshInstance3D:
	var _strip := ImmediateMesh.new()
	var _history: Array = []
	var _clock := 0.0
	var _life: float
	func _init(parent: Node3D, life: float) -> void:
		_life=life
		mesh=_strip
		var mat:=StandardMaterial3D.new()
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo=true
		material_override=mat
		cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		top_level=true
		parent.add_child(self)
		global_transform=Transform3D.IDENTITY
		visible=false

	func sample(dt: float, live: bool, root: Vector3, tip: Vector3, ink: Color) -> void:
		if not live and _history.is_empty():return
		_clock+=dt
		while not _history.is_empty() and _clock-_history[0][0]>_life:
			_history.pop_front()
		if live:
			if not _history.is_empty() and tip.distance_to(_history.back()[2])>3.5:
				_history.clear()
			_history.append([_clock,root,tip,ink])
		_strip.clear_surfaces()
		visible=_history.size()>1
		if not visible:return
		_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,material_override)
		for q in _history:
			var a:float=1.0-(_clock-q[0])/_life
			var col:Color=q[3]
			_strip.surface_set_color(Color(col,0.0))
			_strip.surface_add_vertex((q[2] as Vector3).lerp(q[1],0.22+0.78*a))
			_strip.surface_set_color(Color(col,col.a*a*a))
			_strip.surface_add_vertex(q[2])
		_strip.surface_end()
