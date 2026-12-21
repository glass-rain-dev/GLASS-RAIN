extends SceneTree
# Headless, --fixed-fps 60. A real shotgun shell and anti-tank round against
# Wynard, then controlled hits for stance, shell boundaries and depletion.
const Wynard = preload("res://scripts/wynard.gd")
const Shotgun = preload("res://scripts/shotgun.gd")
const Rifle = preload("res://scripts/atrifle.gd")
const Projectile = preload("res://scripts/projectile.gd")
const Stats = preload("res://scripts/runstats.gd")

class Arena extends "res://scripts/main.gd":
	func _ready() -> void:
		add_to_group("game")
		set_process(false)

	func claim_music(_track: int) -> void:
		pass

var errors := 0

func _init() -> void:
	run.call_deferred()

func check(what: String, got: float, want: float) -> void:
	if absf(got - want) > 0.001 or not is_finite(got):
		push_error("%s got %f expected %f" % [what, got, want])
		errors += 1

func run() -> void:
	Stats.begin(true)
	var arena := Arena.new()
	root.add_child(arena)
	current_scene = arena
	var player := CharacterBody3D.new()
	player.position = Vector3(0, 1.24, -4.0)
	player.add_to_group("player")
	arena.add_child(player)
	var cam := Camera3D.new()
	player.add_child(cam)
	cam.rotation.y = PI
	var w := Wynard.new()
	arena.add_child(w)
	w.set_physics_process(false)
	w._set_state("stalk")
	for j in 24:
		w._animate(0.05)
	var bar = arena._boss_fill
	var chest := Vector3(0, 1.3, -0.55)
	var sg := Shotgun.new()
	cam.add_child(sg)
	sg.set_process(false)
	sg.set_physics_process(false)
	sg._aim = 1.0
	await physics_frame
	await physics_frame
	var full := Shotgun.PELLET_DAMAGE * Shotgun.PELLETS
	var cap := full * 0.4
	var reserve := Wynard.ARMOR_CAPACITY
	sg._fire()
	for i in 10:
		await physics_frame
	check("whole shell", Wynard.MAX_HP - w._hp, cap)
	check("shotgun damage credited", Stats.run.dealt.get("shotgun", -1.0), cap)
	check("reserve", w._armor, reserve - full + cap)
	check("white impression", bar._saved * Wynard.MAX_HP, full - cap)
	check("HUD charge", bar._charge, w._armor / reserve)
	check("surge", w._surge_left, Wynard.SURGE_TIME)
	check("displayed HP", bar.value, w._hp / Wynard.MAX_HP)
	var rifle := Rifle.new()
	cam.add_child(rifle)
	rifle.set_process(false)
	rifle.set_physics_process(false)
	rifle._aim = 1.0
	await physics_frame
	rifle._fire()
	check("anti-tank rifle", Wynard.MAX_HP - w._hp, cap * 2.0)
	check("rifle damage credited", Stats.run.dealt.get("atrifle", -1.0), cap)
	check("one charge per round", w._armor, reserve - full - Rifle.DAMAGE + cap * 2.0)
	check("rifle impression", bar._saved * Wynard.MAX_HP, Rifle.DAMAGE - cap)
	w._update_surge(0.5)
	bar._process(1.0)
	check("flash cleared", bar._left, 0.0)
	check("overlays cleared", float(w._plates.any(func(m): return m.material_overlay != null)), 0.0)
	var hp := w._hp
	var remaining := w._armor
	w.take_damage(42.0, chest)
	w.take_damage(cap, chest)
	w._set_state("kneel")
	w.take_damage(Rifle.DAMAGE, chest)
	w._set_state("guard")
	w.take_damage(Rifle.DAMAGE, chest, player)
	check("small, exact cap, intro and parry", hp - w._hp, 42.0 + cap + Rifle.DAMAGE * Wynard.INTRO_GUARD)
	check("no charge spent", w._armor, remaining)
	check("no false surge", w._surge_left, 0.0)
	w._set_state("recover")
	hp = w._hp
	w.take_damage(100.0, w._head.global_position + Vector3.UP * 0.1)
	check("opening headshot", hp - w._hp, cap)
	check("modifiers before armor", remaining - w._armor, 100.0 * Wynard.OPEN_MULT * Wynard.HEADSHOT - cap)
	w._set_state("stalk")
	hp = w._hp
	var first := Projectile.Shell.new()
	var second := Projectile.Shell.new()
	for i in 6:
		w.take_pellet(40.0, chest, first)
		w.take_pellet(40.0, chest, second)
		await physics_frame
	check("two interleaved shells", hp - w._hp, cap * 2.0)
	w._hp = Wynard.MAX_HP * 0.5 + cap + 1.0
	w.take_damage(Rifle.DAMAGE, chest)
	check("blocked damage cannot trigger rally", float(w._rally_due), 0.0)
	w.take_damage(2.0, chest)
	check("rally still works", float(w._rally_due), 1.0)
	w._armor = 10.0
	hp = w._hp
	var last := Projectile.Shell.new()
	for i in Shotgun.PELLETS:
		w.take_pellet(Shotgun.PELLET_DAMAGE, chest, last)
	check("breaking shell", hp - w._hp, cap)
	check("depleted", w._armor, 0.0)
	check("depleted HUD", bar._charge, 0.0)
	check("zero percent shown", float(bar._percent.text == "0%"), 1.0)
	w._update_surge(1.0)
	hp = w._hp
	w.take_damage(Rifle.DAMAGE, chest)
	var after := Projectile.Shell.new()
	for i in Shotgun.PELLETS:
		w.take_pellet(Shotgun.PELLET_DAMAGE, chest, after)
	check("depleted rifle and shell", hp - w._hp, Rifle.DAMAGE + full)
	check("spent armor stays dark", w._surge_left, 0.0)
	arena.boss_bar_init("OTHER BOSS")
	check("ordinary bar", float(arena._boss_fill is Arena.Hud.ReactiveBar), 0.0)
	print("WYNARMOR cap=", cap, " capacity=", reserve, " errors=", errors)
	# Let the dummy audio driver release the last gunshot before exit.
	for child in arena.get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			child.stop()
	arena.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(12)
	quit(1 if errors else 0)
