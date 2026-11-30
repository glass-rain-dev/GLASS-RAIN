extends SceneTree
# Z-fighting, found (headless): boots map LVL (default 1) with FortKit's box log
# on, and among every box it laid finds faces of two boxes in one plane, facing
# the same way and overlapping, drawn in different materials: they flicker
# between each other as you move. Prints each with where the overlap is, how
# big, and the two materials by main.gd's name for them. MIN (default 0.02) is
# the smallest overlap in square metres reported; SAME=1 reports same-material
# pairs too.
const FK = preload("res://scripts/fortkit.gd")
var _t0 := 0
var _m: Node

func _init() -> void:
	FK.log_boxes = true
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 1)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _name_of(m: Material) -> String:
	for p in _m.get_property_list():
		var n: String = p["name"]
		if n.begins_with("_") and _m.get(n) is Material and _m.get(n) == m:
			return n
		if n.begins_with("_") and _m.get(n) is Dictionary:
			var d: Dictionary = _m.get(n)
			for k in d:
				if d[k] is Material and d[k] == m:
					return "%s[%s]" % [n, k]
	return "mat#%d" % (m.get_instance_id() % 100000)

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() - _t0 < 4000 or get_first_node_in_group("player") == null:
		return false
	var min_a := float(OS.get_environment("MIN")) if OS.get_environment("MIN") != "" else 0.02
	var same := OS.get_environment("SAME") == "1"
	# every face: [normal, centre, axis u, half u, axis v, half v, box index]
	var planes := {}
	for bi in FK.boxes.size():
		var e: Array = FK.boxes[bi]
		var s: Vector3 = e[0]
		var xf: Transform3D = e[1]
		for ax in 3:
			var col: Vector3 = xf.basis[ax]
			var u_ax := (ax + 1) % 3
			var v_ax := (ax + 2) % 3
			for sg in [-1.0, 1.0]:
				var n: Vector3 = col.normalized() * sg
				var c: Vector3 = xf.origin + col * s[ax] * 0.5 * sg
				if n.y < -0.9 and absf(c.y) < 0.03:
					continue                     # (a bottom on the floor: never seen)
				var u: Vector3 = xf.basis[u_ax]
				var v: Vector3 = xf.basis[v_ax]
				var f := [n, c, u.normalized(), s[u_ax] * 0.5 * u.length(), v.normalized(), s[v_ax] * 0.5 * v.length(), bi]
				var key := "%d|%d|%d|%d" % [roundi(n.x * 200.0), roundi(n.y * 200.0), roundi(n.z * 200.0), roundi(n.dot(c) * 400.0)]
				if not planes.has(key):
					planes[key] = []
				(planes[key] as Array).append(f)
	var found := 0
	for key in planes:
		var fs: Array = planes[key]
		if fs.size() < 2:
			continue
		for i in fs.size():
			for j in range(i + 1, fs.size()):
				var a: Array = fs[i]
				var b: Array = fs[j]
				var ma: Material = FK.boxes[a[6]][2]
				var mb: Material = FK.boxes[b[6]][2]
				if ma == mb and not same:
					continue
				if absf((a[0] as Vector3).dot(b[1] - a[1])) > 0.003:
					continue
				# b's corners in a's axes (exact while their axes are parallel)
				var bu: Vector3 = b[2]
				var bv: Vector3 = b[4]
				if absf(absf(bu.dot(a[2])) - 1.0) > 0.002 and absf(absf(bu.dot(a[4])) - 1.0) > 0.002:
					continue
				var lo := Vector2(INF, INF)
				var hi := Vector2(-INF, -INF)
				for su in [-1.0, 1.0]:
					for sv in [-1.0, 1.0]:
						var p: Vector3 = b[1] + bu * b[3] * su + bv * b[5] * sv - a[1]
						var q := Vector2(p.dot(a[2]), p.dot(a[4]))
						lo = lo.min(q)
						hi = hi.max(q)
				var ox := minf(hi.x, a[3]) - maxf(lo.x, -a[3])
				var oy := minf(hi.y, a[5]) - maxf(lo.y, -a[5])
				if ox <= 0.0 or oy <= 0.0 or ox * oy < min_a:
					continue
				var mid := Vector2((minf(hi.x, a[3]) + maxf(lo.x, -a[3])) * 0.5, (minf(hi.y, a[5]) + maxf(lo.y, -a[5])) * 0.5)
				var at: Vector3 = a[1] + a[2] * mid.x + a[4] * mid.y
				found += 1
				if found <= 60:
					print("ZFIGHT at (%.2f, %.2f, %.2f) facing (%.0f, %.0f, %.0f): %.2f x %.2f m, %s against %s" % [at.x, at.y, at.z,
						a[0].x, a[0].y, a[0].z, ox, oy, _name_of(ma), _name_of(mb)])
	print("ZFIGHT L%s: %d boxes, %d overlapping faces" % [OS.get_environment("LVL"), FK.boxes.size(), found])
	quit()
	return true
