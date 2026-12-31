extends Node3D
# The Dam in typhoon. The same crest and garrison as the ordinary map,
# but its edge is a row of separate cantilevers over the spillways.
const Dam = preload("res://scripts/dam.gd")
const Kit = preload("res://scripts/fortkit.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Build = preload("res://scripts/build.gd")
const WATER = preload("res://scripts/dam_overflow.gdshader")
const PERIOD := 30.0
const WARN := 5.0
const IMPACT := 1.85
const OPEN := 4.4
const DRAIN := 9.0
const ORIGIN := Vector3(0, 0, Dam.R)
# Lose a few short walls first. Each crane falls with BOTH of its feet.
# The west shield and the last long crossing hold until the sixth surge.
const FAILURES := [[3,10,18], [6,13,15], [1,2,12], [7,8,16], [4,5,11,17], [0,9,14]]

var game: Node
var region: NavigationRegion3D
var base: Kit
var sections: Array[Node3D] = []
var _batches: Array[Kit] = []
var _gates := Node3D.new()
var _float_line := Node3D.new()
var valves: Kit
var boom: Kit
var jets: ShaderMaterial
var _water := ShaderMaterial.new()
var _beacon := StandardMaterial3D.new()
var _lamps: Array[OmniLight3D] = []
var _wash := AudioStreamPlayer.new()
var _chips: Array[Mesh] = []
var elapsed := 0.0
var damage := 0
var pressure := 0.0
var front := 0.0
var opening := 0.0
var _level := 0.0
var _launched := {}
var _grace := 0.0
var _finished := false
var _retreat := 0.0

func setup(world: Node, nav: NavigationRegion3D, permanent: Kit) -> void:
	game = world
	region = nav
	base = permanent
	name = "DamFlood"
	process_physics_priority = 10
	game.add_child(self)
	for i in 19:
		var root := Node3D.new()
		nav.add_child(root)
		sections.append(root)
		_batches.append(Kit.new(root))
	add_child(_float_line)
	add_child(_gates)
	boom = Kit.new(_float_line)
	valves = Kit.new(_gates)

func piece(id: int) -> Kit:
	return base if id < 0 else _batches[id]

func slab(batch: Kit, top: Array, l: Vector3, r: Vector3, inward: Vector3, road: Material, concrete: Material) -> void:
	var t := batch._tool(concrete, Vector3.ZERO, true)
	Kit._poly(batch._tool(road, Vector3.ZERO, true), top.duplicate(), Vector3.UP, Transform3D.IDENTITY)
	Kit._poly(t, [top[0],top[3],r,l], inward, Transform3D.IDENTITY)
	var tangent := Vector3.UP.cross(inward)
	Kit._poly(t, [top[0],top[1],l], -tangent, Transform3D.IDENTITY)
	Kit._poly(t, [top[2],top[3],r], tangent, Transform3D.IDENTITY)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(PackedVector3Array([top[0],top[1],top[2],top[0],top[2],top[3]]))
	var floor_part := CollisionShape3D.new()
	floor_part.shape = shape
	batch.body.add_child(floor_part)

func finish(dam: Dam) -> void:
	for i in sections.size():
		_batches[i].commit(sections[i])
	_batches.clear()
	valves.commit(_gates)
	boom.commit(_float_line)
	# Red hazard lamps down both banks of the road. The changing size of
	# the surge is visible from the deck even with your back to the lake.
	_beacon.albedo_color = Color("8c2015")
	_beacon.emission_enabled = true
	_beacon.emission = Color("ff3518")
	for a in range(-78,83,8):
		var p := Dam.point(a,Dam.BACK-0.23,3.45)
		dam.rod(p,p+Vector3.UP*0.44,0.184,dam.iron)
		dam.rod(p+Vector3.UP*0.05,p+Vector3.UP*0.39,0.19,_beacon)
		var light := OmniLight3D.new()
		Build.props(light, {position = Dam.point(a,Dam.BACK-3.2,4.55), omni_range = 9.5,
			light_color = Color("c6d5dc"), light_energy = 0.68, light_volumetric_fog_energy = 0.15})
		add_child(light)
		_lamps.append(light)
	for i in 5:
		var chunk := Kit.rock(1910+i, Vector3(0.48,0.38,0.71))
		chunk.surface_set_material(0,dam.cast)
		_chips.append(chunk)
	_surface()
	Build.props(_wash, {stream = Sfx._stream("env_loop_surf"), pitch_scale = 1.38, volume_db = -60.0})
	add_child(_wash)
	_wash.play()
	_draw_water(0.0,0.0,0.0,false)
	base = null

# A mesh from the deep reservoir to the breaker on the road and over
# the lip. The last strip of each sector curls over its own live edge.
func _surface() -> void:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in range(-90,90):
		t.set_uv(Vector2.ZERO)
		var radii := [Dam.BACK-0.29,131,134,138,143,152,163,180,200,240,310,430,650,1050]
		for j in radii.size()-1:
			_quad(t, a, radii[j], radii[j+1], 0, 0)
		if a < -84 or a >= 84:
			continue
		var pier := Dam.sector(a)
		var stage := 1
		for ids: Array in FAILURES:
			if pier in ids:
				break
			stage += 1
		t.set_uv(Vector2(1,stage))
		for j in int(Dam.WIDTH*2):
			_quad(t, a, Dam.EDGE+j*0.5, Dam.EDGE+(j+1)*0.5, 0, 0)
		t.set_uv(Vector2(2,stage))
		for j in 18:
			var u := j/18.0
			var v := (j+1)/18.0
			_quad(t, a, Dam.EDGE-v*19, Dam.EDGE-u*19, -161*v*v, -161*u*u)
	_water.shader = WATER
	_water.set_shader_parameter("grain",Dam.Tex.masonry_grain())
	_water.set_shader_parameter("radii",Dam.RADII)
	var surface := MeshInstance3D.new()
	surface.mesh = t.commit()
	surface.material_override = _water
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.extra_cull_margin = Dam.SHELF - Dam.EDGE + 1.5
	add_child(surface)

static func _quad(t: SurfaceTool, a: float, r: float, s: float, y: float, z: float) -> void:
	var l := Dam.point(a,r,y)
	var h := Dam.point(a,s,z)
	var k := Dam.point(a+1,s,z)
	var b := Dam.point(a+1,r,y)
	var n := (k-l).cross(h-l).normalized()
	Kit._tri(t,l,h,k,n,n,n,n)
	Kit._tri(t,l,k,b,n,n,n,n)

func _physics_process(delta: float) -> void:
	if _finished:
		return
	if game._cleared or game._ending:
		# Open all the gates, stop applying force immediately and leave the
		# remaining carriageway clear while the extraction pod lands.
		_retreat += delta
		elapsed += delta
		_draw_water(move_toward(opening,1.0,delta), move_toward(pressure,0.0,delta), front, false)
		if _retreat >= 1.1:
			_finished = true
		return
	if game._nav_baking or game.enemies_held():
		return
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		return
	advance(delta, player)

func advance(delta: float, player: CharacterBody3D) -> void:
	var previous := elapsed
	elapsed += delta
	var cycle := floori(elapsed/PERIOD)
	var t := fposmod(elapsed, PERIOD)
	var remaining := PERIOD - t
	var warning := remaining <= WARN
	if warning:
		var before := remaining + delta
		if before > WARN or (before > 2.0 and remaining <= 2.0):
			Sfx.play_2d(self,"em_horn",-3.5,0.84 if before > WARN else 1.03)
		player.call("cover_warn","OVERFLOW  %d" % ceili(remaining))
	if cycle > 0:
		if previous < cycle * PERIOD:
			Sfx.play_2d(self,"rt_groan",-3.0,0.76)
			_launched.clear()
		if t >= IMPACT and damage < mini(cycle, FAILURES.size()):
			_collapse()
		if previous < cycle*PERIOD + OPEN and t >= OPEN:
			Sfx.play_2d(self,"em_breech",-2.5,0.74)
			Sfx.play_2d(self,"pod_hiss",-6.0,0.64)
	var head := 0.0
	var force := 0.0
	var gate := 0.0
	if cycle > 0:
		gate = smoothstep(OPEN,OPEN+1.15,t)*(1.0-smoothstep(DRAIN,DRAIN+1.8,t))
		head = t*Dam.WIDTH/1.72
		force = 1.0-smoothstep(OPEN+0.75,DRAIN,t)
		# Beyond three minutes the valves can still clear the main surge.
		# The damaged edge keeps taking smaller breakers between releases.
		if damage == FAILURES.size() and t >= DRAIN:
			var since := t-DRAIN
			var beat := fposmod(since, 5.25)
			# Compare the two cycle numbers, including at exactly DRAIN.
			if floori(since/5.25) != floori((previous-cycle*PERIOD-DRAIN)/5.25):
				_launched.clear()
			head = beat*Dam.WIDTH/1.4
			force = 0.75*(1.0-smoothstep(2.25,4.8,beat))
	_draw_water(gate,force,head,warning)
	_grace = maxf(0.0,_grace-delta)
	if player.global_position.y < -3:
		_grace = 4.5
	if pressure > 0.025:
		if _grace <= 0 and not game.get_script().get("_noclip"):
			_sweep(player,delta,true)
		for enemy in get_tree().get_nodes_in_group("bots"):
			if enemy is CharacterBody3D and enemy != game._boss_node and not enemy.is_queued_for_deletion():
				if not enemy.get("is_gargoyle") and not enemy.get("is_drone") and not enemy.get("_dead"):
					_sweep(enemy,delta,false)

func _draw_water(gate: float, power: float, reach: float, warning: bool) -> void:
	front = minf(reach,Dam.WIDTH+32.0)
	pressure = power
	opening = gate
	var rise := smoothstep(PERIOD-WARN,PERIOD,fposmod(elapsed,PERIOD)) if warning else 0.0
	_level = 0.46 + maxf(0.52*rise,pressure*0.84) - gate*0.18
	_float_line.position.y = _level + 3.1
	_gates.position.y = 2.64*opening
	jets.set_shader_parameter("aperture",opening)
	_water.set_shader_parameter("height",_level)
	_water.set_shader_parameter("clock",elapsed)
	_water.set_shader_parameter("head",front)
	_water.set_shader_parameter("strength",pressure)
	_water.set_shader_parameter("lost",float(damage))
	var flash := warning and fposmod(elapsed,0.72) < 0.38
	_beacon.emission_energy_multiplier = 8.0 if flash else 0.24
	for lamp in _lamps:
		lamp.light_energy = 3.7 if flash else 0.68
		lamp.light_color = Color("ff501f") if flash else Color("c6d5dc")
	_wash.volume_db = linear_to_db(0.025 + pressure*0.54 + opening*0.19 + rise*0.12)

func water_height(p: Vector3) -> float:
	var q := p - ORIGIN
	var r := Vector2(q.x,q.z).length()
	if q.z > 0 or r < Dam.EDGE:
		return -INF
	var surface := _level
	if r < Dam.BACK:
		if pressure <= 0.025 or front < Dam.BACK-r:
			return -INF
		surface = 0.84*pressure
	return surface if p.y < surface+0.15 else -INF

# A wall between the lake and a body creates a quiet pocket. Against a
# transverse wall the actual collider stops the sweep. Jumping clears the
# water briefly, but a standing double jump won't outlast the whole flood.
func _sweep(body: CharacterBody3D, delta: float, player: bool) -> void:
	var p := body.global_position
	if p.y > (0.84*pressure + 0.13 if player else 1.6) or p.y < -0.75:
		return
	var to_gorge := ORIGIN-p
	to_gorge.y = 0
	var r := to_gorge.length()
	if r > Dam.BACK or r < Dam.EDGE-2.0 or front < Dam.BACK-r:
		return
	var dir := to_gorge/r
	var outward := minf(5.0, Dam.BACK-0.68-r)
	if outward > 0.0:
		var start := Vector3(p.x,1.09,p.z)
		var ray := PhysicsRayQueryParameters3D.create(start,start-dir*outward,1,[body.get_rid()])
		var obstacle := get_world_3d().direct_space_state.intersect_ray(ray)
		if not obstacle.is_empty() and obstacle.collider is StaticBody3D:
			return
	var lip := Dam.SHELF if _broken(p) else Dam.EDGE
	var speed := (15.0+damage*3.6)*pressure
	if not player:
		speed *= 0.43 if body.get("is_brute") or body.get("is_sentry") else 0.64
	if r <= lip + 1.17 and pressure > 0.26 and not _launched.has(body.get_instance_id()):
		_launched[body.get_instance_id()] = true
		if player:
			body.call("blast_push",dir*(9.0+damage*1.25)+Vector3.UP*7.1)
		else:
			body.velocity = dir*speed + Vector3.UP*7.3
	if r > lip - 0.5:
		body.move_and_collide(dir*speed*delta)

func _broken(p: Vector3) -> bool:
	var angle := rad_to_deg(atan2(p.x, Dam.R-p.z))
	var id := Dam.sector(angle)
	return not is_instance_valid(sections[id])

# Remove the exact same droppable parts from physics, sight and navigation
# in one tick. Their visual meshes can then pitch into the gorge freely.
func _collapse() -> void:
	var ids: Array = FAILURES[damage]
	damage += 1
	Sfx.play_2d(self,"rt_snap",0.0,0.64)
	Sfx.play_2d(self,"rt_groan",-2.0,0.57)
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.call("add_shake",0.11)
	for id: int in ids:
		var part := sections[id]
		sections[id] = null
		for child in part.get_children():
			if child is StaticBody3D:
				child.free()
		part.reparent(self)
		var a: float = -74.0 + 17.0*id if id < 10 else Dam.BAFFLES[id-10][0]
		var xf := Dam.station(a,Dam.PIER if id < 10 else Dam.R)
		var twist := -0.62 if id%2 == 0 else 0.59
		var path := create_tween()
		path.tween_method(_fall.bind(part,xf,twist,id<10),0.0,3.0,3.0)
		path.tween_callback(part.queue_free)
		var rng := RandomNumberGenerator.new()
		rng.seed = 790+id
		for j in 15:
			var chip := MeshInstance3D.new()
			chip.mesh = _chips[j%5]
			chip.scale = Vector3.ONE*rng.randf_range(0.38,1.55)
			chip.position = xf * Vector3(rng.randf_range(-1.7,1.7),rng.randf_range(0.35,2.1),0)
			chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(chip)
			var v := xf.basis * Vector3(rng.randf_range(-3,3),rng.randf_range(2,9),rng.randf_range(7,16))
			var scatter := create_tween()
			scatter.tween_method(_scatter.bind(chip,chip.position,v),0.0,2.1,2.1)
			scatter.tween_callback(chip.queue_free)
	for kind in game._pools:
		if kind != "gargoyle":
			game._pools[kind] = game._pools[kind].filter(_still_standing)
	for shell in get_tree().get_nodes_in_group("drop_shell"):   # (a casing on what went goes with it, and whoever was still in it)
		if not _still_standing(shell.site):
			game._bots_alive -= shell.cargo.size()
			shell.queue_free()
	if not region.is_baking():
		region.bake_navigation_mesh(true)

func _still_standing(p: Vector3) -> bool:
	return Vector2(p.x,p.z-Dam.R).length() > Dam.SHELF+0.6 or not _broken(p)

static func _fall(t: float, part: Node3D, xf: Transform3D, twist: float, pier: bool) -> void:
	var spin := Basis(xf.basis.x,t*1.35)*Basis(xf.basis.z,twist*t)
	var horizontal := 10.0*t if pier else 22.0*t
	var drop := t if pier else maxf(0,t-0.64)
	var shift := xf.basis.z*horizontal + Vector3.UP*(0.5*t-17.0*drop*drop)
	part.transform = Transform3D(spin, xf.origin + shift - spin*xf.origin)

static func _scatter(t: float, chip: MeshInstance3D, p: Vector3, velocity: Vector3) -> void:
	chip.position = p + velocity*t + Vector3.DOWN*12*t*t
	chip.rotation = Vector3(velocity.z,velocity.x,velocity.y)*t
