extends SceneTree
# The slums' plan on paper (scripts/slum_plan.gd), headless, in a second: what is
# wrong with it, how many cells of each kind, and each layer drawn with what it
# came to: a way '.', a room its letter, a flight its arrow, an uppercase X
# anywhere nobody can get to.
#   $G --headless --path . --script res://tools/probes/slumplan.gd
const Plan = preload("res://scripts/slum_plan.gd")

func _init() -> void:
	var p := Plan.new()
	var bad := p.faults()
	for s in bad:
		print("FAULT ", s)
	var ways := 0
	var flights := 0
	var rooms := 0
	for c in p.cells:
		if c.dir >= 0:
			flights += 1
		elif c.zone == "":
			ways += 1
		else:
			rooms += 1
	print("PLAN %d faults; %d cells: %d ways, %d in %d rooms, %d flights" % [bad.size(), p.cells.size(), ways, rooms, p.rooms.size(), flights])
	# how narrow the bent lattice makes its cells
	var least := 99.0
	var most := 0.0
	for c in p.cells:
		var q := Plan.quad(c.i, c.j)
		var a := ((q[0] + q[3]) * 0.5).distance_to((q[1] + q[2]) * 0.5)
		var b := ((q[0] + q[1]) * 0.5).distance_to((q[3] + q[2]) * 0.5)
		least = minf(least, minf(a, b))
		most = maxf(most, maxf(a, b))
	print("PLAN cells %.2f to %.2f m across" % [least, most])
	for c in p.cells:
		var q := Plan.quad(c.i, c.j)
		var a := ((q[0] + q[3]) * 0.5).distance_to((q[1] + q[2]) * 0.5)
		var b := ((q[0] + q[1]) * 0.5).distance_to((q[3] + q[2]) * 0.5)
		if minf(a, b) < 2.3:
			print("NARROW (%d,%d) L%d %.2f x %.2f" % [c.i, c.j, c.layer, a, b])
	quit()
