extends RefCounted
# Small shared builders for code that makes nodes and resources by hand. Every
# script that uses them preloads this as Build.
#   Build.props(env, {fog_enabled = true, fog_density = 0.002})
#   var glass := Build.mat({albedo_color = Color(1, 1, 1, 0.2), roughness = 0.05})

# Sets every property in `p` on `o`, in order, and returns `o`. A misspelt
# property stops a debug run here rather than silently doing nothing.
static func props(o: Object, p: Dictionary) -> Object:
	for k in p:
		assert(k in o, "%s has no property %s" % [o, k])
		o.set(k, p[k])
	return o

# A StandardMaterial3D with the properties in `p` set.
static func mat(p: Dictionary) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	props(m, p)
	return m
