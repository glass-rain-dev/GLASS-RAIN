extends SceneTree
# Headless regression test for contact audio and art. No map build required.
const Surfaces = preload("res://scripts/surfaces.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Acoustics = preload("res://scripts/acoustics.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const Fx = preload("res://scripts/fx.gd")
var failed := false

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error(what)

func _run() -> void:
	var seen := {}
	for key: String in Sfx.WorldSound.names():
		var wav := Sfx._stream(key)
		var data := wav.data
		var peak := 0
		var delta := 0.0
		var last := 0
		var frames := data.size() >> 1
		for i in frames:
			var sample := data.decode_s16(i * 2)
			peak = maxi(peak, absi(sample))
			delta += absi(sample - last)
			last = sample
		_check(peak > 2500 and peak < 32200, key + " level")
		_check(not seen.has(hash(data)), key + " duplicate")
		seen[hash(data)] = true
		if key.begins_with("env_loop_"):
			_check(wav.loop_end == frames and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD, key + " length")
			_check(absi(data.decode_s16(0) - last) <= 6.0 * delta / frames, key + " seam")

	var count := AudioServer.bus_count
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	var room := Acoustics.new(14, false)
	scene.add_child(room)
	_check(AudioServer.bus_count == count + 1, "Missing room bus")
	_check(Sfx._room_bus(scene, "env_step_wood_0") == room._bus, "Missing room send")
	_check(Sfx._room_bus(scene, "heartbeat") == &"Master", "Unexpected room send")
	var kit := FortKit.new(scene)
	var pane := Transform3D(Basis.IDENTITY, Vector3(0.0, 3.0, 0.15))
	Surfaces.pane(kit.body, pane, Vector2(2, 2), true)
	var glass := Surfaces.contact(kit.body, -1, Vector3.BACK, Vector3(0, 3, 0), -INF)
	_check(glass.kind == "glass" and glass.point.is_equal_approx(pane.origin), "Recessed pane")
	var frame := Surfaces.contact(kit.body, -1, Vector3.BACK, Vector3(0.8, 3.8, 0), -INF)
	_check(frame.kind == "stone", "Masonry beside rose")
	var water := Surfaces.contact(kit.body, -1, Vector3.UP, Vector3.ZERO, 0.6)
	_check(water.kind == "water" and is_equal_approx(water.point.y, 0.6), "Submerged floor")
	var foot := Node3D.new()
	scene.add_child(foot)
	for i in Surfaces.TYPES.size():
		var at := Transform3D(Basis.IDENTITY, Vector3(i, -0.25, 0.0))
		kit.collide_box(Vector3(0.8, 0.5, 0.8), at, Surfaces.TYPES[i])
	await physics_frame
	await physics_frame
	for i in Surfaces.TYPES.size():
		foot.position = Vector3(i, 0.0, 0.0)
		var kind := Surfaces.underfoot(foot)
		_check(kind == Surfaces.TYPES[i], "Wrong shape at %s" % i)
		_check(seen.has(hash(Sfx._stream(Surfaces.impact_sound(kind)).data)), "Uncached impact")
		Fx.impact(scene, foot.position, Vector3.UP, Color.WHITE, 1.0, true, true, kind)
	_check(Fx._decals.size() == Surfaces.TYPES.size() - 1, "Water must leave no mark")
	for i in Fx.DECAL_MAX.hole:
		Fx.impact(scene, Vector3.ZERO, Vector3.UP, Color.WHITE, 0.55, true, false, "glass" if i % 2 else "stone")
	_check(Fx._decals.size() == Fx.DECAL_MAX.hole, "Exceeded shared mark cap")
	scene.queue_free()
	await create_timer(0.5).timeout
	_check(AudioServer.bus_count == count, "Leaked room bus")
	print("ENVIRONMENT ", "FAILED" if failed else "OK", "  sounds ", seen.size(), "  surfaces ", Surfaces.TYPES.size())
	quit(1 if failed else 0)
