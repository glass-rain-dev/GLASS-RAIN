extends RefCounted
# ---------------------------------------------------------------------------
# Gloved viewmodel hands, shared by every gun that shows them.
#
# Black knit gloves with leather palm pads, individual hard knuckles and
# overlapping cuffs. The two-piece forearm guards move with the wrist.
#
# A gun makes one of these per build, names itself, and calls the pieces in the
# same order every time: the meshes are baked on the first build of a session
# and reused after that, so only the first pistol, shotgun or SMG pays for them.
#
# Fingers close round an outline in the XZ plane of whatever node they are
# built under, so a gun builds each hand under a pivot whose Y axis runs along
# the thing being held (a grip, a wrist, a fore-end).
# ---------------------------------------------------------------------------

const Tex = preload("res://scripts/tex.gd")
const Build = preload("res://scripts/build.gd")

static var _cache := {}     # gun name -> its hand meshes in build order
static var _mats := {}      # the glove's materials, the same on every gun
const Glove = preload("res://scripts/glove.gdshader")

var m: Dictionary           # fabric, tip, rubber, cuff, shell, seam
var forearm: Node3D         # the last jointed hand_body's forearm (cuff and sleeve), pivoted at the wrist
var _meshes: Array
var _i := 0
var _last_joint := {}
var load_by_hand := false   # the two support hands that feed loose rounds

func _init(gun: String) -> void:
	if not _cache.has(gun):
		_cache[gun] = []
	_meshes = _cache[gun]
	m = _materials()

static func _materials() -> Dictionary:
	if _mats.is_empty():
		var knit := Tex.knit(937)
		var rubber := Tex.stipple(936, 0.35)
		var leather := Tex.leather(934)
		_mats = {
			"fabric": _tmat(knit, "292927", 8.0, 0.81, 0.34),
			"finger": _tmat(knit, "292928", 8.0, 0.77, 0.31, 4),
			"tip": _tmat(leather, "20201f", 8.0, 0.62, 0.27, 1),
			"rubber": _tmat(rubber, "1d1d1c", 9.0, 0.60, 0.22),
			"cuff": _tmat(knit, "181817", 6.0, 0.84, 0.32, 3),
			"shell": _tmat(Tex.cloth(935), "242423", 6.0, 0.84, 0.43, 3),
			"armor": _tmat(Tex.gunmetal(305), "222322", 3.4, 0.56, 0.32, 2),
			"seam": Build.mat({albedo_color = Color("101113"), roughness = 0.88}),
		}
		_mats.armor.set_shader_parameter("stencil", preload("res://scripts/jubilee.gd").stamp())
	return _mats

static func _tmat(t: Dictionary, tint: String, scale: float, rough: float, depth: float, kind := 0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Glove
	mat.set_shader_parameter("grain", t["albedo"])
	mat.set_shader_parameter("relief", t["normal"])
	mat.set_shader_parameter("dye", Color(tint))
	mat.set_shader_parameter("scale", scale)
	mat.set_shader_parameter("rough", rough)
	mat.set_shader_parameter("depth", depth)
	mat.set_shader_parameter("surface", kind)
	mat.set_shader_parameter("wear", preload("res://scripts/view_finish.gd").patina())
	return mat

# Each pad and its recessed border form a single surface. Batch all the
# rigid panels on a given palm or sleeve in that joint's own coordinates.
static func _quad(st: SurfaceTool, points: Array, outside: Vector3, shade: Vector2, smooth_normals := PackedVector3Array(), stamp = null) -> void:
	var n: Vector3 = (points[1]-points[0]).cross(points[3]-points[0]).normalized()
	var flip := n.dot(outside) > 0.0
	st.set_normal(n if flip else -n)
	for i in ([0,3,1,1,3,2] if flip else [0,1,3,1,2,3]):
		if not smooth_normals.is_empty():
			st.set_normal(smooth_normals[i])
		if stamp != null:
			var p: Vector3 = stamp * points[i]
			st.set_uv(Vector2(0.5, 0.5) + Vector2(p.x, p.y) / 0.034)
		else:
			st.set_uv(Vector2.ZERO)
		st.set_uv2(Vector2(shade.x if i < 2 else shade.y, -1.0 if stamp != null else 0.0))
		st.add_vertex(points[i])

# A padded patch with clipped corners and a soft roll towards its centre.
static func _patch(st: SurfaceTool, centre: Vector3, lengthwise: Vector3, out: Vector3, width: float, height: float, rise: float) -> void:
	var n := out.normalized()
	var right := lengthwise.cross(n).normalized()
	var along := n.cross(right)
	var previous := PackedVector3Array()
	var shadow := 0.3
	for profile: Vector3 in [Vector3(1.0,-0.60,0.26),Vector3(0.985,0.06,0.44),Vector3(0.87,0.14,0.65),
			Vector3(0.78,0.65,1.38),Vector3(0.62,0.92,1.05),Vector3(0.27,1.0,0.94)]:
		var ring := PackedVector3Array()
		for j in 16:
			var v := Vector2.from_angle(TAU*j/16.0)
			v = v.sign() * Vector2(pow(absf(v.x),0.63),pow(absf(v.y),0.63))
			ring.append(centre + (right*v.x*width + along*v.y*height)*profile.x + n*rise*profile.y)
		if not previous.is_empty():
			for i in 16:
				var j := (i+1)%16
				_quad(st,[previous[i],previous[j],ring[j],ring[i]],n,Vector2(shadow,profile.z))
		previous = ring
		shadow = profile.z
	st.set_normal(n)
	st.set_uv2(Vector2(shadow,0.0))
	for i in 16:
		st.add_vertex(centre+n*rise)
		st.add_vertex(previous[(i+1)%16])
		st.add_vertex(previous[i])

# Flush snap through a reinforced seat. Bake it into the forearm surface.
static func _snap(st: SurfaceTool, p: Vector3, n: Vector3, fd: Vector3) -> void:
	var across := fd.cross(n)
	var prev := PackedVector3Array()
	var value := 0.26
	for shape: Vector3 in [Vector3(5,-1.5,0.25),Vector3(4.8,0.5,0.44),Vector3(4,1,1.75),
			Vector3(3.2,1,0.58),Vector3(3,1.6,2.1),Vector3(1.6,1.6,1.25),Vector3(1,1,0.27),Vector3(0,1,0.28)]:
		var row := PackedVector3Array()
		for k in 12:
			var a := k*TAU/12.0
			row.append(p+0.001*(n*shape.y+(fd*cos(a)+across*sin(a))*shape.x))
		if not prev.is_empty():
			for k in 12:
				var j := (k+1)%12
				_quad(st,[prev[k],prev[j],row[j],row[k]],n,Vector2(value,shape.z))
		prev = row
		value = shape.z

# A curved piece of forearm armour. The short cuff section and the longer
# guard ride over a woven undersleeve. Gaps at the sides expose the flex seam.
static func _plate(st: SurfaceTool, wrist: Vector3, fd: Vector3, face: Vector3, start: float, end: float, arc: float, skew: float, marked := false) -> void:
	var side := fd.cross(face)
	# Map the stamp onto the curved cuff below the thumb, between the snaps.
	var stamp = Transform3D(Basis(side, fd, face).rotated(fd, 0.49), wrist + fd * 0.08).inverse() if marked else null
	var prev := PackedVector3Array()
	var profile := [Vector3(0.,-0.004,0.25),Vector3(0.001,0.001,0.49),Vector3(0.003,0.004,1.53),
		Vector3(0.006,0.005,1.04),Vector3(0.013,0.0055,1.0)]
	for j in 10:
		var shape: Vector3 = profile[j if j<5 else 9-j]
		var row := PackedVector3Array()
		for i in 21:
			var x := (i-10)*0.1
			var a := x*arc
			var edge := absf(x)
			var corner := smoothstep(0.66,1.0,edge)
			var z := start+shape.x+0.009*corner if j<5 else end-shape.x-0.012*corner
			z += skew * x + absf(x)*0.004
			var r := smoothstep(0.04,0.235,z)
			var bevel := minf(shape.y, 0.0055-0.011*pow(edge,15.0))
			var width := lerpf(0.044,0.052,r) + bevel
			var deep := lerpf(0.037,0.046,r) + bevel
			# Two pressed channels run out into the rounded ends.
			var form := smoothstep(0.002,0.012,shape.x)
			var channel := (1.0-smoothstep(0.0,0.16,absf(edge-0.5)))*form
			var crown := 0.0032*(1.0-smoothstep(0.15,0.5,edge))*form
			row.append(wrist + fd*z + side*sin(a)*(width-0.002*channel) + face*(cos(a)*(deep-0.003*channel) + crown))
		if j > 0:
			var last: Vector3 = profile[j-1 if j<=5 else 10-j]
			# Smooth across the radius, leaving a crisp break at each bevel.
			var normals := PackedVector3Array()
			for k in row.size():
				var across := row[mini(k+1,20)]-row[maxi(0,k-1)]
				normals.append(across.cross(row[k]-prev[k]).normalized())
			for i in 20:
				var a := (i-9.5)*0.1*arc
				var edge := 0.43 if i in [0,19] else (1.20 if i in [1,18] else 1.0)
				var smooth_n := PackedVector3Array([normals[i],normals[i+1],normals[i+1],normals[i]])
				_quad(st,[prev[i],prev[i+1],row[i+1],row[i]],side*sin(a)+face*cos(a),Vector2(last.z,shape.z)*edge,smooth_n,stamp)
		prev = row

func _plates(parent: Node3D, wrist: Vector3, fd: Vector3, up: Vector3, stamp_side: float) -> void:
	if _i >= _meshes.size():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for signum: float in [-1.0,1.0]:
			var face := up.rotated(fd,0.26)*signum
			_plate(st,wrist,fd,face,0.056,0.103,1.43,0.003*signum,signum == stamp_side)
			for z in [0.078,0.135,0.224]:
				var r := smoothstep(0.04,0.235,z)
				for s in [-1,1]:
					var n := face.rotated(fd,s*0.98)
					var loc: Vector3 = wrist+fd*z+face*0.557*(0.0425+0.009*r)+fd.cross(face)*s*0.831*(0.0495+0.008*r)
					_snap(st,loc,n,fd)
			_plate(st,wrist,fd,face,0.108,0.249,1.43,0.003*signum)
		st.index()
		_meshes.append(st.commit())
	_attach(parent,m["armor"])

func _knuckles(parent: Node3D, mcp: Array, back: Vector3, dors: Vector3, wrist: Vector3) -> void:
	if _i >= _meshes.size():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in mcp.size():
			var at: Vector3 = mcp[i] + back*0.006 + dors*0.013
			var small := 0.86 if i==3 else 1.0
			_patch(st,at,back,dors,0.0122*small,0.017*small,0.007)
			_patch(st,at+back*0.023-dors*0.0008,back,dors,0.0092*small,0.005,0.0048)
		var ridge := back.cross(dors).normalized()
		for s in [-1,1]:
			_patch(st,wrist-back*0.032+dors*0.019+ridge*s*0.013,back+ridge*s*0.20,dors,0.012,0.020,0.006)
		st.index()
		_meshes.append(st.commit())
	_attach(parent,m["armor"])

# The back of a hand behind its knuckles `mcp` (index first), the moulded guard
# across them, and the wrist, cuff and sleeve running off down `fore`. `dors` is
# the way the back of the hand faces, `aft` roughly where the wrist lies from the
# knuckles, and `lean` tips the wrist off square. Returns the wrist.
# `jointed`, the cuff and sleeve hang from a pivot at the wrist (left in
# `forearm`), so the gun can swing the forearm about it: a hand that leaves
# its grip to work (the LMG's, reloading) needs its arm to come from the elbow.
func hand_body(parent: Node3D, mcp: Array, dors: Vector3, aft: Vector3, lean: Vector3, fore: Vector3, jointed := false, support := false) -> Vector3:
	var top: Vector3 = mcp[0]
	var bot: Vector3 = mcp[mcp.size() - 1]
	var k := Vector3.ZERO
	for p in mcp:
		k += p
	k /= float(mcp.size())
	var back := (top - bot).cross(dors).normalized()      # square to the knuckle line, toward the wrist
	if back.dot(aft) < 0.0:
		back = -back
	back = (back + lean).normalized()
	var span := top.distance_to(bot) * 0.5
	var wrist := k + back * 0.084
	var web := k.lerp(wrist,0.48)
	loft(parent, m["fabric"], [k - back*0.007,k+back*0.009,web+dors*0.002,wrist-back*0.015,wrist],
		[Vector2(span+0.009,0.011),Vector2(span+0.012,0.014),Vector2(span+0.003,0.018),
		Vector2(0.034,0.021),Vector2(0.030,0.022)],dors)
	_knuckles(parent,mcp,back,dors,wrist)
	# Two overlapping leather palm pads fill out the heel and thumb web.
	var across := (top-bot).normalized()
	pad(parent,m["tip"],web-dors*0.015-across*0.015,back-across*0.22,-dors,0.061,0.019,0.006)
	pad(parent,m["tip"],web-dors*0.014+across*0.017,back+across*0.28,-dors,0.056,0.021,0.008)
	# the neoprene cuff, bending from the hand into the forearm
	var fd := fore.normalized()
	var hand := parent                      # (where the hand is built: the wrist is given back in its space)
	var w0 := wrist
	if jointed:
		forearm = Node3D.new()
		forearm.position = wrist
		forearm.set_meta("way", fd)         # (which way it runs: player_body.gd hangs your shadow's arm on its elbow)
		parent.add_child(forearm)
		parent = forearm                    # the cuff, its strap and the sleeve are built round the pivot
		wrist = Vector3.ZERO
		# a ball of cuff in the joint, with the hand: the wrist stays whole however the forearm swings
		loft(hand, m["cuff"], [w0 - back * 0.02, w0 - back * 0.004, w0 + fd * 0.012],
			[Vector2(0.03, 0.023), Vector2(0.0335, 0.0255), Vector2(0.03, 0.024)], dors)
	loft(parent, m["cuff"], [wrist - back * 0.016, wrist, wrist + fd * 0.03, wrist + fd * 0.062],
		[Vector2(0.034, 0.025), Vector2(0.034, 0.026), Vector2(0.035, 0.028), Vector2(0.036, 0.029)], dors)
	# its hook-and-loop strap round the back of the wrist, with a pull tab
	var cu := (dors - fd * dors.dot(fd)).normalized()
	var ca := fd.cross(cu)
	var cc := wrist + fd * 0.03
	var strap: Array = []
	var srad: Array = []
	for a in [-1.15, -0.6, 0.0, 0.6, 1.15]:
		strap.append(cc + ca * sin(a) * 0.0372 + cu * cos(a) * 0.0302)
		srad.append(Vector2(0.0105, 0.0026))
	loft(parent, m["shell"], strap, srad, (strap[0] - cc).normalized())
	var tab: Vector3 = strap[strap.size() - 1]
	pad(parent, m["rubber"], tab + (tab - cc).normalized() * 0.002, (tab - strap[strap.size() - 2]), (tab - cc).normalized(), 0.014, 0.0075, 0.003)
	# Cloth folds start at the binding, flatten under the guards and bunch
	# again at the elbow. Keep room around the moving wrist.
	var sp: Array = []
	var sr: Array = []
	for st in [[0.035,0.036,0.031,0.0],[0.041,0.041,0.035,0.0005],[0.047,0.039,0.033,-0.001],
			[0.054,0.044,0.037,0.001],[0.063,0.042,0.035,0.0],[0.098,0.044,0.037,0.0005],
			[0.159,0.047,0.041,0.0],[0.230,0.050,0.044,0.0],[0.251,0.051,0.045,-0.001],
			[0.265,0.055,0.048,0.002],[0.278,0.052,0.046,-0.002],[0.302,0.057,0.049,0.001],
			[0.328,0.055,0.047,0.0],[0.40,0.057,0.049,0.0]]:
		sp.append(wrist+fd*float(st[0])+ca*float(st[3]))
		sr.append(Vector2(st[1],st[2]))
	loft(parent,m["shell"],sp,sr,cu,false,true)
	# The shotgun's fore-end pivot has its X axis reversed.
	_plates(parent,wrist,fd,cu,signf(dors.x) if support else 0)
	# A webbing keeper around the long plate, with the free end doubled back.
	var band := wrist+fd*0.187
	loft(parent,m["cuff"],[band-fd*0.013,band-fd*0.011,band-fd*0.009,band+fd*0.009,band+fd*0.011,band+fd*0.013],
		[Vector2(0.053,0.048),Vector2(0.057,0.055),Vector2(0.058,0.056),Vector2(0.058,0.056),
		Vector2(0.057,0.055),Vector2(0.053,0.048)],cu.rotated(fd,0.26),false,false)
	var flap := cu.rotated(fd,0.74)
	pad(parent,m["tip"],band+flap*0.056,fd.cross(flap),flap,0.031,0.011,0.0034)
	return w0

# The arm above the elbow, which only shows as you look down at yourself: along
# +Z from the joint toward the shoulder, the guard on +Y, the outside of the bend
# (gun.gd _aim_forearm hangs it from the end of a forearm and points it).
func upper_arm(parent: Node3D) -> Node3D:
	var arm := Node3D.new()
	arm.name = "UpperArm"
	parent.add_child(arm)
	var sp: Array = []
	var sr: Array = []
	for st in [[-0.036,0.045,0.041],[-0.018,0.056,0.050],[0.004,0.059,0.053],[0.026,0.055,0.050],
			[0.040,0.059,0.053],[0.055,0.056,0.051],[0.074,0.060,0.054],[0.135,0.063,0.057],
			[0.21,0.067,0.061],[0.30,0.071,0.066],[0.40,0.074,0.069]]:
		sp.append(Vector3(0.0,0.0,st[0]))
		sr.append(Vector2(st[1],st[2]))
	loft(arm,m["shell"],sp,sr,Vector3.UP)
	# the elbow's guard on its padding, and the strap that keeps it there
	pad(arm,m["cuff"],Vector3(0.0,0.042,0.002),Vector3.BACK,Vector3.UP,0.128,0.052,0.019)
	pad(arm,m["armor"],Vector3(0.0,0.054,0.0),Vector3.BACK,Vector3.UP,0.098,0.041,0.016)
	loft(arm,m["cuff"],[Vector3(0,0,0.081),Vector3(0,0,0.084),Vector3(0,0,0.104),Vector3(0,0,0.107)],
		[Vector2(0.058,0.053),Vector2(0.0635,0.058),Vector2(0.0645,0.059),Vector2(0.059,0.054)],Vector3.UP,false,false)
	return arm

# Keep the sculpted contact points of each trigger finger. Its three pivots
# turn in the gun's axes, including on the almost horizontal shotgun wrist.
func trigger_finger(parent: Node3D, joints: Array, r: float, up: Vector3) -> Array[Node3D]:
	var links: Array[Node3D] = []
	var axes := parent.basis
	var anchor := Node3D.new()
	anchor.transform = Transform3D(axes.inverse(),joints[0])
	parent.add_child(anchor)
	var at := anchor
	var radii := [1.04,1.0,0.95]
	for i in 3:
		var part := Node3D.new()
		at.add_child(part)
		if i>0:
			part.position = axes*(joints[i]-joints[i-1])
		links.append(part)
		var d: Vector3 = axes*(joints[i+1]-joints[i])
		var n := (axes*up).slide(d.normalized()).normalized()
		if i<2:
			loft(part,m["finger"],[Vector3.ZERO,d*0.25,d*0.64,d*0.88,d],
				[sec(r*radii[i]),sec(r*0.96),sec(r*0.93),sec(r*0.97),sec(r*radii[i+1])],n)
			pad(part,m["rubber"],d*0.45+n*r*0.85,d,n,d.length()*0.52,r*0.76,r*0.2)
		else:
			loft(part,m["tip"],[Vector3.ZERO,d*0.26,d*0.58,d],
				[sec(r*0.96),sec(r),sec(r*0.93),sec(r*0.82)],n)
		at = part
	return links

# A finger closed round an outline at height `y`: its joints laid round the loop
# at the phalanx lengths `lens` starting `s0` along it, then pushed out wherever
# a straight phalanx would cut into what it holds. Returns the knuckle.
func wrap_finger(parent: Node3D, y: float, r: float, s0: float, lens: Array,
		side: float, c: Vector2, h: Vector2, k: float) -> Vector3:
	var j := wrap_joints(y, r, s0, lens, side, c, h, k)
	digit(parent, j, r, Vector3(j[0].x - c.x, 0.0, j[0].z - c.y).normalized())
	return j[0]

# The same finger, jointed: each phalanx its own piece on a pivot at its joint
# (knuckle, middle joint, last joint), so it can be opened and closed after it
# is built. Each pivot turns about the parent's Y, the axis of what the finger
# was closed round. Returns {knuckle, piv: its three pivots from the knuckle
# out, bend: how far the two finger joints are bent as built (radians), sign:
# which way round Y closes it}; a pose is then
#   piv[0].rotation.y = sign * (how much more closed at the knuckle)
#   piv[i].rotation.y = sign * (bend wanted - bend[i - 1])
func jointed_finger(parent: Node3D, y: float, r: float, s0: float, lens: Array,
		side: float, c: Vector2, h: Vector2, k: float) -> Dictionary:
	var j := wrap_joints(y, r, s0, lens, side, c, h, k)
	var up := Vector3.UP.cross(j[1]-j[0]).normalized()
	var orient := -1.0 if up.x*side < 0.0 else 1.0
	var jr := [1.04, 1.0, 0.94, 0.86]
	var pivs: Array = []
	var at := parent
	var org := Vector3.ZERO
	for i in 3:
		var p := Node3D.new()
		p.position = j[i] - org
		at.add_child(p)
		pivs.append(p)
		at = p
		org = j[i]
		var a := Vector3.ZERO
		var b: Vector3 = j[i + 1] - j[i]
		var pts: Array
		var rads: Array
		if load_by_hand and i < 2:
			# Full knuckle, padded glove back and a narrow flex crease just
			# before each joint. Overlap at the hinges when bent tightly.
			var w: float = r*jr[i]
			pts = [a,b*0.15,b*0.31,b*0.57,b*0.75,b*0.83,b*0.94,b]
			rads = [sec(w*1.06),sec(w*1.05),sec(w),sec(w*0.98),
				sec(w*0.95),sec(w*0.89),sec(w*0.99),sec(w*0.97)]
		elif i < 2:
			pts = [a, a.lerp(b, 0.2), a.lerp(b, 0.8), b]
			rads = [sec(r * jr[i]), sec(r * lerpf(jr[i], jr[i + 1], 0.2) * 0.97),
				sec(r * lerpf(jr[i], jr[i + 1], 0.8) * 0.97), sec(r * jr[i + 1])]
		else:
			pts = [a, a.lerp(b, 0.45)]
			rads = [sec(r * jr[2]), sec(r * 0.9)]
		up = Vector3.UP.cross(b).normalized() * orient
		loft(p, m["finger"], pts, rads, up)
		if load_by_hand and i == 0:
			pad(p,m["tip"],b*0.43+up*r*0.89,b,up,b.length()*0.53,r*0.78,r*0.24)
		if i == 2:
			loft(p, m["tip"], [a.lerp(b, 0.23), a.lerp(b, 0.63), b],
				[sec(r*1.01),sec(r*0.95),sec(r*0.82)], up, false, true)
	var bend: Array = []
	var turn := 0.0
	for i in [1, 2]:
		var d0 := Vector2(j[i].x - j[i - 1].x, j[i].z - j[i - 1].z)
		var d1 := Vector2(j[i + 1].x - j[i].x, j[i + 1].z - j[i].z)
		bend.append(absf(d0.angle_to(d1)))
		turn += d0.angle_to(d1)
	# (Vector2 (x, z): a positive angle_to there is a negative turn about Y)
	_last_joint = {"knuckle": j[0], "piv": pivs, "bend": bend, "sign": -signf(turn), "side": side}
	return _last_joint

# Roll the fingers in sequence. The tips lag on extension, and curl first
# on the return. Preserve exact authored contact poses at either endpoint.
static func blend(fingers: Array, a: Vector3, b: Vector3, t: float) -> Array:
	var pose: Array = []
	for i in fingers.size():
		var bend: Array = fingers[i]["bend"]
		var pa := Vector3(a.x, bend[0] if a.y < 0.0 else a.y+0.045*i, bend[1] if a.z < 0.0 else a.z)
		var pb := Vector3(b.x, bend[0] if b.y < 0.0 else b.y+0.045*i, bend[1] if b.z < 0.0 else b.z)
		var extending := pb.x < pa.x
		var delay := 0.045 * (i if extending else 3-i)
		var roll := 0.10 if extending else -0.10
		var u := clampf((t-delay)/0.865,0.0,1.0)
		var follow := roll * 4.0*u*(1.0-u)
		pose.append(Vector3(lerpf(pa.x,pb.x,u+follow),lerpf(pa.y,pb.y,u),lerpf(pa.z,pb.z,u-follow)))
	return pose

# Loose ammunition and the cylinder are held differently from a foregrip.
# The first four vectors are extra curl at each finger's three joints, then
# thumb opposition, thumb tip rotation and finger spread. All zero is the
# exact original grip. Start with the index and let the outer fingers follow.
const HOME := [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,0.0]

static func transfer(fingers: Array, a: Array, b: Array, phase: float, weight := 1.0) -> void:
	for i in 4:
		var f: Dictionary = fingers[i]
		var joints: Array = f["piv"]
		var t := smoothstep(0.035*i,0.84+0.035*i,phase)
		var drag := smoothstep(0.10+0.03*i,0.91+0.03*i,phase)
		var start: Vector3 = a[i]
		var end: Vector3 = b[i]
		var curl := start.lerp(end,t)
		curl.z = lerpf(start.z,end.z,drag)
		curl *= float(f["sign"])*weight
		var fan := lerpf(a[6],b[6],t)*(1.5-i)*weight
		(joints[0] as Node3D).rotation = Vector3(fan,curl.x,0.0)
		(joints[1] as Node3D).rotation.y = curl.y
		(joints[2] as Node3D).rotation.y = curl.z
	var last: Dictionary = fingers.back()
	(last["thumb"] as Node3D).rotation = (a[4] as Vector3).lerp(b[4],smoothstep(0.0,0.86,phase))*weight
	(last["thumb_tip"] as Node3D).rotation = (a[5] as Vector3).lerp(b[5],smoothstep(0.14,1.0,phase))*weight

static func pose_fingers(fingers: Array, pose: Array) -> void:
	for i in fingers.size():
		var f: Dictionary = fingers[i]
		var p: Vector3 = pose[i]
		var s: float = f["sign"]
		var bend: Array = f["bend"]
		var piv: Array = f["piv"]
		var spread := smoothstep(0.0,0.60,-p.x)
		(piv[0] as Node3D).rotation = Vector3(0.0,s*p.x,(1.5-i)*0.024*spread*f["side"])
		(piv[1] as Node3D).rotation.y = s*(p.y-float(bend[0]))
		(piv[2] as Node3D).rotation.y = s*(p.z-float(bend[1]))
		if f.has("thumb"):
			(f["thumb"] as Node3D).quaternion = Quaternion(f["axis"],spread*0.26)

# Where a finger's joints lie, closed round an outline (wrap_finger, jointed_finger).
func wrap_joints(y: float, r: float, s0: float, lens: Array,
		side: float, c: Vector2, h: Vector2, k: float) -> Array:
	var g := r + 0.0015
	var hh := h + Vector2(g, g)
	var kk := k + g
	var s := s0
	var j2: Array[Vector2] = [wrap_at(s, side, c, hh, kk)]
	for l in lens:
		s += float(l)
		j2.append(wrap_at(s, side, c, hh, kk))
	for it in 4:
		for i in 3:
			var worst := 0.0
			for q in 9:
				worst = maxf(worst, r * 0.85 - box_sdf(j2[i].lerp(j2[i + 1], float(q) / 8.0), c, h, k))
			if worst > 0.0:
				j2[i] += (j2[i] - c).normalized() * worst * 0.6
				j2[i + 1] += (j2[i + 1] - c).normalized() * worst * 0.6
	var droop := [0.002, 0.0, -0.002, -0.004]   # the fingers spiral down a touch as they close
	var j: Array = []
	for i in 4:
		j.append(Vector3(j2[i].x, y + droop[i], j2[i].y))
	return j

# A point `s` along a rounded rectangle round the held thing's long axis (Y),
# starting at the middle of one flank and running toward -Z round the front:
# `side` 1 starts on the +X flank, -1 on the -X. Centre `c`, half-size `h`,
# corner `k`.
static func wrap_at(s: float, side: float, c: Vector2, h: Vector2, k: float) -> Vector2:
	var l1 := h.y - k
	var arc := k * PI * 0.5
	var fr := 2.0 * (h.x - k)
	var x: float
	var z: float
	if s <= l1:
		x = h.x
		z = -s
	elif s <= l1 + arc:
		var a := (s - l1) / k
		x = h.x - k + k * cos(a)
		z = -(h.y - k) - k * sin(a)
	elif s <= l1 + arc + fr:
		x = h.x - k - (s - l1 - arc)
		z = -h.y
	elif s <= l1 + 2.0 * arc + fr:
		var a := (s - l1 - arc - fr) / k
		x = -(h.x - k) - k * sin(a)
		z = -(h.y - k) - k * cos(a)
	else:
		x = -h.x
		z = -(h.y - k) + (s - l1 - 2.0 * arc - fr)
	return Vector2(c.x + x * side, c.y + z)

# Signed distance from `p` to a rounded rectangle: negative inside.
static func box_sdf(p: Vector2, c: Vector2, h: Vector2, k: float) -> float:
	var q := (p - c).abs() - (h - Vector2(k, k))
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - k

# A gloved finger through joints `j` (knuckle, two more joints, the tip): fabric
# to the last joint and a leather tip sewn over it, with gusset seams down both
# flanks. Knots a fifth of the way in from each joint keep the phalanges
# straight and the bends tight at the joints, so it reads as bone, not hose.
func digit(parent: Node3D, j: Array, r: float, up: Vector3) -> void:
	var jr := [1.04, 1.0, 0.94, 0.86]          # section at each joint, knuckle to tip
	var pts: Array = []
	var rads: Array = []
	for i in 2:
		var a: Vector3 = j[i]
		var b: Vector3 = j[i + 1]
		pts.append_array([a, a.lerp(b, 0.2), a.lerp(b, 0.8)])
		rads.append_array([sec(r * jr[i]), sec(r * lerpf(jr[i], jr[i + 1], 0.2) * 0.97),
			sec(r * lerpf(jr[i], jr[i + 1], 0.8) * 0.97)])
	var d0: Vector3 = j[2]
	var d1: Vector3 = j[3]
	pts.append_array([d0, d0.lerp(d1, 0.45)])
	rads.append_array([sec(r * jr[2]), sec(r * 0.9)])
	loft(parent, m["finger"], pts, rads, up)
	# the reinforced tip, a shade proud of the fabric so its seam shows
	loft(parent, m["tip"], [d0.lerp(d1, 0.3), d0.lerp(d1, 0.6), d1],
		[Vector2(r, r) * 0.99, Vector2(r, r) * 0.95, Vector2(r, r) * 0.9], up, false, true)
	# the gusset seams down both flanks, where the back panel meets the palm
	var u := up.normalized()
	var sides: Array = [[], []]
	for i in pts.size() - 1:
		var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		u = (u - t * u.dot(t)).normalized()
		var off := t.cross(u) * (rads[i] as Vector2).x * 0.985
		sides[0].append(pts[i] + off)
		sides[1].append(pts[i] - off)
	var thread: Array = []
	thread.resize(pts.size() - 1)
	thread.fill(Vector2(0.0008, 0.0008))
	for s in sides:
		loft(parent, m["seam"], s, thread, up)

# A thumb from its root in the palm through the thenar pad, the knuckle and the
# last joint to the tip (`j`, five points): thick and flat at the root, a
# leather tip like the fingers.
func thumb(parent: Node3D, j: Array, r: float, up: Vector3) -> Node3D:
	# The thumb web stays anchored while the thumb lifts away from the palm.
	var base: Vector3 = j[1]
	var mc: Vector3 = j[2]
	var ip: Vector3 = j[3]
	var tip: Vector3 = j[4]
	loft(parent,m["finger"],[j[0],(j[0] as Vector3).lerp(base,0.59),base,base.lerp(mc,0.37)],
		[Vector2(1.56,1.34)*r,Vector2(1.53,1.36)*r,Vector2(1.34,1.16)*r,sec(r*1.08)],up)
	var web := (base-(j[0] as Vector3)).normalized()
	var normal := up.slide(web).normalized()
	pad(parent,m["tip"],(j[0] as Vector3).lerp(base,0.58)+normal*r*1.17,web,normal,
		base.distance_to(j[0])*0.91,r*1.05,r*0.29)
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.position = base
	var end: Node3D
	if not _last_joint.is_empty():
		_last_joint["thumb"] = pivot
		_last_joint["axis"] = (tip-base).cross(up).normalized()
		if load_by_hand:
			end = Node3D.new()
			end.position = ip-base
			pivot.add_child(end)
			_last_joint["thumb_tip"] = end
		_last_joint = {}
	parent = pivot
	mc -= base
	ip -= base
	tip -= base
	base = Vector3.ZERO
	if end:
		# A short overlapping gusset keeps the seam closed when the pad folds
		# over a rim. The pad itself pivots at the last knuckle.
		loft(parent,m["finger"],[base,base.lerp(mc,0.6),mc,mc.lerp(ip,0.2),mc.lerp(ip,0.78),ip],
			[sec(1.26*r),sec(1.14*r),sec(1.10*r),sec(1.01*r),sec(0.96*r),sec(1.01*r)],up)
		var d := tip-ip
		loft(end,m["tip"],[d*0.05,d*0.32,d*0.72,d],
			[sec(1.02*r),sec(1.03*r),sec(0.97*r),sec(0.83*r)],up)
	else:
		loft(parent,m["finger"],[base,base.lerp(mc,0.6),mc,mc.lerp(ip,0.2),mc.lerp(ip,0.78),ip,ip.lerp(tip,0.36)],
			[sec(1.26*r),sec(1.14*r),sec(1.10*r),sec(1.01*r),sec(0.96*r),sec(1.01*r),sec(0.89*r)],up)
		loft(parent,m["tip"],[ip.lerp(tip,0.11),ip.lerp(tip,0.34),ip.lerp(tip,0.74),tip],
			[sec(1.02*r),sec(1.03*r),sec(0.97*r),sec(0.83*r)],up,false,true)
	var t := (ip-mc).normalized()
	var n := (up-t*up.dot(t)).normalized()
	for i in 2:
		var at := mc.lerp(ip,0.22+i*0.43)+n*r*0.89
		pad(parent,m["rubber"],at,t,n,mc.distance_to(ip)*0.35,r*0.79,r*0.23)
	return pivot

static func sec(r: float) -> Vector2:
	return Vector2(r * 1.03, r * 0.94)      # a finger is a little wider than it is deep

# A small domed pad lying on a surface: centre `c`, running along `t`, facing `u`.
func pad(parent: Node3D, mat: Material, c: Vector3, t: Vector3, u: Vector3, length: float, wide: float, thick: float) -> void:
	var d := t.normalized() * length * 0.5
	var r := Vector2(wide, thick)
	loft(parent, mat, [c - d, c - d * 0.5, c, c + d * 0.5, c + d], [r * 0.55, r * 0.9, r, r * 0.9, r * 0.55], u)

# A smooth tube through `pts`: Catmull-Rom between the knots, an elliptical
# section at each (`rads[i].x` across, `.y` along `up`) eased between them and
# carried down the curve on a twist-free frame, with domed ends. Fingers,
# thumbs, the backs of the hands, cuffs and sleeves are all lofts.
func loft(parent: Node3D, mat: Material, pts: Array, rads: Array, up: Vector3, cap0 := true, cap1 := true) -> MeshInstance3D:
	if _i >= _meshes.size():
		_meshes.append(_loft_mesh(pts, rads, up, cap0, cap1, true))
	return _attach(parent,mat)

func _attach(parent: Node3D, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[_i]
	_i += 1
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func _loft_mesh(pts: Array, rads: Array, up: Vector3, cap0: bool, cap1: bool, glove := false) -> ArrayMesh:
	const SIDES := 16
	const SUB := 5
	const CAP := 4
	var n := pts.size()
	var cs := PackedVector3Array()
	var rs := PackedVector2Array()
	for i in n - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var pa: Vector3 = pts[maxi(i - 1, 0)]
		var pb: Vector3 = pts[mini(i + 2, n - 1)]
		var ra: Vector2 = rads[i]
		var rb: Vector2 = rads[i + 1]
		for s in SUB:
			var t := float(s) / float(SUB)
			cs.append(a.cubic_interpolate(b, pa, pb, t))
			rs.append(ra.lerp(rb, smoothstep(0.0, 1.0, t)))
	cs.append(pts[n - 1])
	rs.append(rads[n - 1])
	var m := cs.size()
	# carry `up` down the curve without letting it twist
	var ts := PackedVector3Array()
	var us := PackedVector3Array()
	var u := up.normalized()
	for k in m:
		var t := (cs[mini(k + 1, m - 1)] - cs[maxi(k - 1, 0)]).normalized()
		var v := u - t * u.dot(t)
		if v.length() < 0.001:
			v = t.cross(Vector3.RIGHT if absf(t.x) < 0.9 else Vector3.UP)
		u = v.normalized()
		ts.append(t)
		us.append(u)
	# rings as [centre, k, radii, tilt]: `tilt` leans the normal along the
	# tube, for the dome of a cap or the taper of the tube
	var spec: Array = []
	var d0 := minf(rs[0].x, rs[0].y)
	var d1 := minf(rs[m - 1].x, rs[m - 1].y)
	if cap0:
		for c in range(CAP - 1, 0, -1):
			var a := float(c) / float(CAP) * PI * 0.5
			spec.append([cs[0] - ts[0] * d0 * sin(a), 0, rs[0] * cos(a), -tan(a)])
	for k in m:
		var k0 := maxi(k - 1, 0)
		var k1 := mini(k + 1, m - 1)
		var ds := cs[k0].distance_to(cs[k1])
		var dr := 0.0
		if ds > 0.0:
			dr = ((rs[k1].x + rs[k1].y) - (rs[k0].x + rs[k0].y)) * 0.5 / ds
		spec.append([cs[k], k, rs[k], -dr])
	if cap1:
		for c in range(1, CAP):
			var a := float(c) / float(CAP) * PI * 0.5
			spec.append([cs[m - 1] + ts[m - 1] * d1 * sin(a), m - 1, rs[m - 1] * cos(a), tan(a)])
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var stride := SIDES+1 if glove else SIDES
	var distance := 0.0
	var prev: Vector3 = spec[0][0]
	for sp in spec:
		var k: int = sp[1]
		var t := ts[k]
		var up_k := us[k]
		var ac := t.cross(up_k)
		var c: Vector3 = sp[0]
		var r: Vector2 = sp[2]
		var tilt: float = sp[3]
		distance += c.distance_to(prev)
		prev = c
		for s in stride:
			if glove:
				uv.append(Vector2(float(s)/SIDES, distance))
				uv2.append(Vector2(1.0, float(k)/(m-1)))
			var a := TAU * float(s) / float(SIDES)
			var ca := cos(a)
			var sa := sin(a)
			verts.append(c + ac * (ca * r.x) + up_k * (sa * r.y))
			var rn := (ac * (ca / maxf(r.x, 0.0001)) + up_k * (sa / maxf(r.y, 0.0001))).normalized()
			norms.append((rn + t * tilt).normalized())
	var rings := spec.size()
	var idx := PackedInt32Array()
	for i in rings - 1:
		for s in SIDES:
			var a := i * stride + s
			var b := i * stride + (s+1)%stride
			idx.append_array([a,b,a+stride,b,b+stride,a+stride])
	if cap0:
		var p := verts.size()
		verts.append(cs[0] - ts[0] * d0)
		norms.append(-ts[0])
		for s in SIDES:
			idx.append_array([p, (s + 1) % stride, s])
	if cap1:
		var p := verts.size()
		var base := (rings - 1) * stride
		verts.append(cs[m - 1] + ts[m - 1] * d1)
		norms.append(ts[m - 1])
		for s in SIDES:
			idx.append_array([p, base + s, base + (s + 1) % stride])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	if glove:
		uv.resize(verts.size())
		uv2.resize(verts.size())
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

