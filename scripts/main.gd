extends Node3D
# GLASS RAIN — a procedural roguelike FPS. One run = a chain of randomly-picked
# maps (fort / catacombs / rooftops) with enemy density scaling per stage. Kills
# pay out points; between maps a small shop sells weapons, ammo and health.
# Death ends the run and posts the score to a persistent local leaderboard.

const Sfx = preload("res://scripts/sfx.gd")
const Tex = preload("res://scripts/tex.gd")
const FortKit = preload("res://scripts/fortkit.gd")   # the fortress's merged, chamfered stone and its scenery
const Fx = preload("res://scripts/fx.gd")             # blasts, blood, impacts
const Settings = preload("res://scripts/settings.gd")   # the player's settings (sound on or off, the frame cap, the graphics)
const MireKit = preload("res://scripts/mirekit.gd")     # the swamp's trees, water, mist and sky
const Hud = preload("res://scripts/hud.gd")             # the HUD's type, colour and pieces
const ShoreKit = preload("res://scripts/shorekit.gd")   # the shoreline's sculpted ground, sea, rock, palms and wreck
const DropPod = preload("res://scripts/droppod.gd")      # the shop: a steel room fired down from orbit
const SwapMenu = preload("res://scripts/swapmenu.gd")    # the story's trade, when a pick would overfill its slots
const Cutscene = preload("res://scripts/cutscene.gd")
const PauseMenu = preload("res://scripts/pausemenu.gd")  # ESC: everything stops; RESUME or MAIN MENU
const Build = preload("res://scripts/build.gd")
const GATE_HP := 200.0             # gate/door chunk HP (~5 rifle shots vs ~10 for stone)
const HIT_TIME := 0.18             # hitmarker flash duration

# Scene ids: statics survive scene reloads, so we get a clean tree per transition.
# -1 = menu, 0 = the Stronghold, 1 = the Catacombs, 2 = the Rooftops, 3 = shop.
static var _level := -1
static var _input_done := false
const MAPS := [0, 1, 2, 4, 6, 8, 9, 10, 12, 13]  # combat maps in the run rotation (5, the Crucible, and 7, the canyon, were cut)
const FIGHT_MAPS := [0, 1, 2, 4, 5, 6, 8, 9, 10, 12, 13]   # every map a fight is had on: the rotation, and the Auditorium (5: Wynard's ring, only ever by the story's choice)
const LEVEL_TRACK := {5: 12, 12: 21, 13: 22}   # a map whose score is not its id: the Auditorium plays Wynard's; Breachsite's is track 21 (12 is Wynard's); the city's is 22
const MAP_SHOP := 3
const SKY_MAPS := [0, 2, 4, 8, 10]   # open sky over the fight: the fort, rooftops, homestead, beach, mire (the Behemoth's)
const HOST_MAPS := [0, 4, 8, 10]   # open ground for THE HOST to spread over: the fort, homestead, beach, mire
const GROUND_BOSS_AT := {4: Vector3(-22.0, 2.0, 44.0), 5: Vector3(0.0, 2.6, -18.5), 12: Vector3(0.0, 61.0, 30.0)}   # where Wynard and the Bad Man start when the map's centre won't do (the Homestead's: its forecourt; its centre is the wood) (the Auditorium's, mid-stage)
const GROUND_BOSS_YAW := {5: PI}   # ...and which way they face there (the Auditorium's: out over the house)
const BOSS_ADD_RATE := 0.4         # every boss calls its men in this often of the pace it was built with (60% fewer: it was unsurvivable)
var _used_spawns: Array[Vector3] = []   # occupied spawn points, to keep bots from stacking
var _no_spawn: Array = []               # [centre, radius]: where a spawn nudged off a used spot must not land (_free_spawn; a shack's inside)

# ---- roguelike run state (survives scene reloads) ----
static var _stage := 0             # 0-based succession index; drives enemy density
static var _story := false         # STORY MODE: 25 waves, a boss every 5th, two guns and six perks: since 2026-11-14 the only mode (ENDLESS and its stat training were cut). false is the probes' free play only: a map booted straight, no pod, no scenes, a boss every FREE_BOSS_EVERY
static var _run_time := 0.0        # seconds played this run, maps and shop (not loading): the story board's clock
static var _boss_log: Array = []   # the bosses fought this run, in order: the next is one met least
const STORY_WAVES := 25            # the story ends when the boss of the last wave falls
const STORY_BOSS_EVERY := 5
const FREE_BOSS_EVERY := 6         # (the probes' free play: what ENDLESS's was)
const GUN_SLOTS := 2               # STORY: guns carried besides the pistol; a third is taken in trade
const PERK_SLOTS := 6              # STORY: perks held (weapon mods and stat training are not perks)
const STORY_BOSSES := {4: "badman", 9: "wynard", 14: "behemoth", 19: "host", 24: "rain"}   # STORY: by stage (the Bad Man at 5, Wynard at 10, the Behemoth at 15, THE RAIN at 25 to end it); 20 is left to chance
# Egret's shelling (barrage.gd, 2026-11-27): the waves after Wynard's and before the
# Behemoth's (stages 10 to 13, waves 11 to 14), on any fight map, in the story (and the
# debug deploy, which plays by it). Env SHELLING=1 forces it on for the probes (their
# free play is not the story), SHELLING=0 off.
const SHELL_STAGES := [10, 11, 12, 13]
# The end of the story's first run (2026-11-17): where THE RAIN is thrown down
# at the last (the middle of the Shoreline's beach), and where the walk up to
# him starts if you are too far off to walk it from where you stand (ending.gd),
# by map (x, z; the ground found under it). THE RAIN is always met on the
# Shoreline (_map_pool), so the walk is the same one.
const ENDING_AT := {8: Vector2(2.0, 13.0)}
const ENDING_FROM := {8: Vector2(1.5, 1.0)}
const LEVEL_VOID := 11                # the void after it (_build_void_level)
static var _intro_shop := false    # in the opening shop: leaving it deploys stage 1, not 2
static var _first_landing := false # a run (or a debug deploy) has yet to touch down: that touchdown is made without the hull's thud
static var _briefed := false       # the story's opening scene (Magdelaine's briefing) has played this run
static var _shop_picked := false   # one pick per shop: the other three are forfeited
const OOB_Y := -30.0               # below every map's lowest real floor: you have left the world
const OOB_XZ := 400.0              # ...or strayed absurdly far from any arena
var _oob_t := 0.0                  # out-of-bounds watchdog tick
var _void_cd := 0.0                # debounce so overlapping catch volumes cannot double-punish
static var _owned := {"pistol": true, "smg": false, "rifle": false, "shotgun": false, "lmg": false, "launcher": false, "atrifle": false}
const PLAYER_MAX_HP := 150.0       # keep in sync with MAX_HP in player.gd
static var _saved_ammo := {}       # weapon key -> {mag, reserve} carried between maps
static var _saved_hp := PLAYER_MAX_HP
static var _saved_kits := 0        # stored medkits carried between maps
static var _saved_c4 := 3          # C4 carried between maps (c4.gd): a run starts with 3, more only from the rare brick
static var _saved_adren := Vector2.ZERO   # ADRENALINE's stacks (x) and the seconds left on them (y), carried between maps
static var _saved_weapon := "pistol"   # the weapon you had out, carried between maps
static var _pod_carry := {}        # the player's place in the drop pod across a change of scene ({}: none)
static var _pod_arriving := false  # the next map is entered by pod: it comes down round you at the map's arrival site
static var _hold_until := 0         # nobody fights the pod: until this tick (ms) the garrison stands at ease and the boss waits
static var _upgrades := {}         # owned perks this run (missing key = not owned)
static var _last_map := -1         # avoid repeating the same map back-to-back
static var _dbg_boss := "auto"     # debug menu: "auto" = the mode's boss-round rule, "none", "random", or a boss key
static var _debug_run := false     # deployed from the debug menu: never touches the leaderboard
static var _dbg_cutscenes := false # debug: a filler cutscene opens every boss fight
static var _dbg_storm := -1     # debug: the storm forced to this state (-1: by the bosses beaten)
# THE STORM (weather.gd): every boss beaten this run moves every map with sky
# over it a state on. Every one starts CLOUDY; each is lit and fogged relative
# to the state its own look was made in (STORM_MAPS: the Stronghold and the
# catacombs' drowned yard were made in the rain).
static var _storm := 0           # bosses beaten this run, the storm's stage (0..4)
static var _wind_push := Vector3.ZERO    # the wind on the player, out in it (m/s; weather.gd sets it)
static var _wind_drift := Vector3.ZERO   # the wind on slow rounds (m/s^2)
static var _storm_sight := 9999.0        # how far anyone sees through it
const STORM_MAPS := {0: 2, 1: 2, 2: 0, 4: 0, 8: 0, 9: 0, 10: 0, 12: 0, 13: 0}   # map: the state it was built in (9, the Cathedral: only the garth outside its offices' window). Every new fight map goes in here (asked for 2026-11-29, when Breachsite and the City had been left out)
var _storm_rose := false
var _yard_storm := false          # the catacombs: the storm has the drowned yard's weather (its lightning among it)
var _grave_moon_rest := 6.5       # the yard's moonlight between strikes (the storm sets it)

# The storm's state on a map: -1 where there is no sky.
static func storm_state(level: int) -> int:
	if not STORM_MAPS.has(level):
		return -1
	return storm_level()

# The run's storm, wherever you are (the Penthouse's glass shows it: _pent_weather).
static func storm_level() -> int:
	if OS.get_environment("STORM") != "":
		return clampi(int(OS.get_environment("STORM")), 0, 4)
	if _debug_run and _dbg_storm >= 0:
		return _dbg_storm
	return mini(4, _storm)
# the debug menu's last setup, so re-deploying the same test after a death is one click
static var _dbg := {"level": 0, "boss": "auto", "round": 1, "perks": [],
	"weapons": ["smg", "rifle", "shotgun", "lmg", "launcher", "atrifle"]}
var _dbg_ui := {}                  # the debug panel's live controls, read on DEPLOY
const MAP_NAMES := {
	0: "THE STRONGHOLD", 1: "THE CATACOMBS", 2: "THE ROOFTOPS", 4: "THE HOMESTEAD",
	6: "THE PENTHOUSE", 8: "THE SHORELINE", 9: "THE CATHEDRAL", 10: "THE MIRE", 5: "THE AUDITORIUM",
	12: "BREACHSITE", 13: "THE CITY",
}
# Where the drop pod comes down on each map once it is cleared: [ground point,
# roofed (it breaks in through a ceiling to get there)]. It takes the nearest
# that is not right on top of you, and turns its hatch to you.
const POD_SITES := {
	0: [[Vector3(-43.0, -4.5, 163.0), false], [Vector3(-133.0, -4.5, 130.0), false], [Vector3(122.0, -4.5, 163.0), false]],   # (on the field below the castle: FORT_CAMP_Y)
	1: [[Vector3(-17.0, 0.0, -196.0), false], [Vector3(17.0, 0.0, -222.0), false]],        # the drowned yard
	4: [[Vector3(-16.0, 0.0, 40.0), false], [Vector3(40.0, 0.0, -8.0), false], [Vector3(30.0, 0.0, 52.0), false]],   # the forecourt, two clearings in the wood
	8: [[Vector3(-8.0, 0.96, 15.0), false], [Vector3(42.0, 0.51, -8.0), false], [Vector3(-38.0, 13.32, 60.0), false]],
	10: [[Vector3(-3.8, 0.35, 116.2), false], [Vector3(-4.7, 0.35, 130.3), false], [Vector3(-12.8, 0.35, 138.5), false]],   # (0.35 up, clear of the water: the north end of the way, s 318-341)
	2: [[Vector3(3.0, 14.0, -2.0), false], [Vector3(18.0, 14.0, -2.0), false], [Vector3(-45.0, 18.0, 10.0), false], [Vector3(-30.0, 11.0, 44.0), false]],
	6: [[Vector3(-14.5, 0.0, 14.2), true], [Vector3(36.0, 0.0, 18.5), true]],   # the lounge and the media room, in through the roof
	9: [[Vector3(0.0, 0.0, 7.8), true], [Vector3(34.45, 0.0, 7.8), true]],     # the crossing and the south transept, in through the vault
	5: [[Vector3(0.0, 0.0, 6.0), false], [Vector3(0.0, 1.4, -19.0), false]],   # down through the bombs' holes: into the house, onto the stage
	12: [[Vector3(0.0, 60.0, 27.0), false], [Vector3(-24.0, 60.0, -4.0), false], [Vector3(24.0, 60.0, -14.0), false],
		[Vector3(-2.5, 0.0, 1.5), false]],   # out on the stone; and down the shaft to its floor (BR_POD: a column clear to the sky over it)
	13: [[Vector3(-30.0, 0.0, 0.0), false], [Vector3(0.0, 0.0, -54.0), false], [Vector3(56.0, 0.0, 22.0), false], [Vector3(32.0, 0.0, 0.0), false],
		[Vector3(0.0, 0.0, 12.0), false]],   # the cross street either side of the boulevard, the boulevard's north end and its middle, the east street (the narrower streets have heaps in them)
}
# Where it sets you down when you arrive on each map: [ground point, yaw (its
# hatch faces -Z turned through this, as the player's view does), roofed (it
# leaves by warp, not on its motors)].
const POD_ARRIVE := {
	0: [Vector3(-5.0, -4.5, 156.0), 0.0, false],              # (the camp's terrace, FORT_CAMP_Y)
	1: [Vector3(-2.0, 0.0, 106.0), PI * 0.125, true],         # the antechamber, under its vault, hatch to the open passage
	4: [Vector3(-24.0, 0.0, 34.0), 0.0, false],                   # the forecourt, hatch to the house
	8: [Vector3(0.0, 0.2, -14.0), PI, false],
	10: [Vector3(4.7, 0.35, -141.2), -2.66, false],               # (the south end of the way, s 10, facing up it; set down 0.35 up: its deck clears the swamp water, 0.45, which leaked through its floor)
	2: [Vector3(-30.0, 11.0, 50.0), -PI * 0.5, false],        # the spawn roof, hatch square on to the bridge off it (straight at the towers is its edge)
	6: [Vector3(-44.5, 0.0, 30.0), -PI * 0.5, true],          # the foyer's far west corner, in the angle of the glass, hatch down the hall
	9: [Vector3(0.0, 0.0, 7.8), PI, true],                     # the crossing, hatch up the nave to the altar
	5: [Vector3(0.0, 0.0, 6.0), 0.0, false],                  # down through the hole into the house, hatch to the stage (and him on it)
	12: [Vector3(0.0, 60.0, 27.0), 0.0, false],                # in the yard, hatch to the headhouse
	13: [Vector3(0.0, 0.0, 56.0), 0.0, false],                  # the boulevard's south end, hatch up it
}
const BOSS_CHOICES := [["AUTO  (EVERY 5TH)", "auto"], ["NONE", "none"], ["RANDOM", "random"],
	["THE BEHEMOTH", "behemoth"], ["THE BAD MAN", "badman"], ["WYNARD", "wynard"], ["THE RAIN", "rain"], ["THE HOST", "host"]]

# A perk's tier: 0 not held, 1 the perk, 2 and 3 its upgrades (PERK_TIERS).
static func tier(k: String) -> int:
	if not _upgrades.get(k, false):
		return 0
	if _upgrades.get(k + "_3", false):
		return 3
	return 2 if _upgrades.get(k + "_2", false) else 1

# The time between shots, as a multiple: RAPID ACTION is +20% fire rate, +40%
# at II. (ADRENALINE's share is live: see rush().) No floor: stacked high
# enough, a gun just goes faster.
static func fire_rate_mult() -> float:
	var t := tier("firerate")
	var m := 1.0 / (1.4 if t >= 2 else (1.2 if t == 1 else 1.0))
	return m

# RAPID ACTION III: each round has a RAPID_EXTRA chance to fire a second one
# with it, together, for free. Rolled once per trigger pull: every gun calls
# this once per round and fires what it says.
const RAPID_EXTRA := 0.15
static func shots_per_round() -> int:
	return 2 if tier("firerate") >= 3 and randf() < RAPID_EXTRA else 1

# ADRENALINE: its stacks speed the fire rate and the reload, live (they come
# and go), so the guns read it per shot and per reload. The player sets it
# every tick; 1 means nothing. (DEATH WISH II spent its bonus here too until
# 2026-11-17.)
static var _rush := 1.0
static func rush() -> float:
	return _rush

static func reload_mult() -> float:
	var m: float = [1.0, 0.7, 0.5, 0.35][tier("reload")]           # DEFT HANDS
	if tier("extmags") >= 3:
		m *= 1.2                                                    # EXTENDED MAGS III: heavier mags
	return maxf(m / _rush, 0.05)

# A gun's magazine (or belt, or barrels, or cylinder) with EXTENDED MAGS: a
# quarter as many again and never less than one more; at II 40% and at least
# two; at III double. It only holds more: every round still comes out of the
# reserve one for one.
static func mag_cap(base: int) -> int:
	match tier("extmags"):
		1:
			return base + maxi(1, roundi(float(base) * 0.25))
		2:
			return base + maxi(2, roundi(float(base) * 0.4))
		3:
			return base * 2
	return base

static func speed_mult() -> float:
	var t := tier("strider")
	# STRIDER is move speed and nothing else since 2026-11-29: +10%, +20%, +35%
	# (it was +14%, then +25% with a further 20% on the sprint, then III's dodge:
	# soldiers' fire 50% wider and blasts -70% at a sprint)
	return [1.0, 1.1, 1.2, 1.35][t]

# EXECUTIONER on a wounded target: what a blow does to it. Twice the damage
# under 40% health (bosses 25%); II moves the line to 55% (35%); III makes it
# three times, and a headshot under the old line (40%, bosses 25%) kills outright.
static func execute(amount: float, hp: float, hp_max: float, boss: bool, head: bool) -> float:
	var t := tier("executioner")
	if t == 0:
		return amount
	var line := (0.35 if boss else 0.55) if t >= 2 else (0.25 if boss else 0.4)
	if hp > hp_max * line:
		return amount
	amount *= 3.0 if t >= 3 else 2.0
	if t >= 3 and head and hp <= hp_max * (0.25 if boss else 0.4):
		amount = maxf(amount, hp + 1.0)
	return amount

# SUNDER (the anti-tank rifle's second mod): whatever its round hits takes
# AT_MARK times the damage from everything else for AT_MARK_TIME. A second round
# only starts the time over (it does not stack), and the round's own damage is
# never raised by it (`_at_round` is what that round is striking while its blow
# lands: only that one, so a charge it sets off or a brute it kills that erupts
# still hits the other marked men harder). Every take_damage multiplies by
# mark_mult(self) just before EXECUTIONER, and so do the burns.
const AT_MARK := 1.25
const AT_MARK_TIME := 30.0
static var _at_round: Object = null
static var _marks := {}              # who -> seconds left on the mark

static func mark_mult(who: Object) -> float:
	return AT_MARK if who != null and who != _at_round and who.has_meta("at_mark") else 1.0

# Marks `who`, or starts its mark's time over. The time runs down in main's own
# _process (_marks_tick), so it stands still while the game is paused, and
# nothing is hung under the marked thing (some count their children).
#
# It shows (asked for 2026-11-20: "blue crack"): a fracture in blue light where
# the round struck (`at`), riding on him there (held in his own space), turned
# to you and lifted MARK_LIFT off him so it is not lost inside him; it flashes up
# as it goes on, with a crack of sound, and fades over the time it has left. A
# second round moves it to where that one struck. It goes when he dies.
const MARK_SIZE := 0.6
const MARK_LIFT := 0.18
static var _mark_fx := {}            # who -> [the crack, its material, where it struck in who's space, seconds since]

static func at_mark(who: Node, at := Vector3.INF) -> void:
	_marks[who] = AT_MARK_TIME
	who.set_meta("at_mark", true)
	if not (who is Node3D) or not who.is_inside_tree():
		return
	var n3 := who as Node3D
	var hit := at if at != Vector3.INF else n3.global_position + Vector3.UP * 1.2
	var fx: Array = _mark_fx.get(who, [])
	if fx.is_empty() or not is_instance_valid(fx[0]):
		var mat := Build.mat({
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
			blend_mode = BaseMaterial3D.BLEND_MODE_ADD, billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
			billboard_keep_scale = true, albedo_texture = Fx.crack_tex(randi() % 3), cull_mode = BaseMaterial3D.CULL_DISABLED,
		})
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE * MARK_SIZE
		var mi := MeshInstance3D.new()
		Build.props(mi, {mesh = qm, material_override = mat, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		who.get_tree().current_scene.add_child(mi)
		fx = [mi, mat, Vector3.ZERO, 0.0]
		_mark_fx[who] = fx
	fx[2] = n3.global_transform.affine_inverse() * hit
	fx[3] = 0.0
	_place_mark(n3, fx, AT_MARK_TIME)
	Sfx.play_3d(who.get_tree().current_scene, hit, "sunder", 2.0, randf_range(0.95, 1.08))

static func _marks_tick(delta: float) -> void:
	for who in _marks.keys():
		if not is_instance_valid(who):
			_marks.erase(who)
			continue
		var left: float = float(_marks[who]) - delta
		if left > 0.0:
			_marks[who] = left
		else:
			_marks.erase(who)
			(who as Object).remove_meta("at_mark")
	for who in _mark_fx.keys():
		var fx: Array = _mark_fx[who]
		if not is_instance_valid(who) or not _marks.has(who) or who.get("_dead") == true or not is_instance_valid(fx[0]):
			if is_instance_valid(fx[0]):
				(fx[0] as Node).queue_free()
			_mark_fx.erase(who)
			continue
		fx[3] = float(fx[3]) + delta
		_place_mark(who as Node3D, fx, float(_marks[who]))

# The crack where it struck him, turned to you and lifted off him; bright as it
# goes on (a flash, a little larger), then fading with the time `left`, a slow
# flicker in it. Out of sight while he is a shape of rain (THE RAIN, unsolid).
static func _place_mark(who: Node3D, fx: Array, left: float) -> void:
	var mi: MeshInstance3D = fx[0]
	var p: Vector3 = who.global_transform * (fx[2] as Vector3)
	var cam := who.get_viewport().get_camera_3d()
	if cam != null:
		p += (cam.global_position - p).normalized() * MARK_LIFT
	mi.global_position = p
	var since: float = fx[3]
	var flash := 1.0 - smoothstep(0.0, 0.35, since)
	mi.scale = Vector3.ONE * (1.0 + 0.45 * flash)
	var a := (0.15 + 0.85 * clampf(left / AT_MARK_TIME, 0.0, 1.0)) * (0.88 + 0.12 * sin(since * 5.0))
	(fx[1] as StandardMaterial3D).albedo_color = Color(1.0, 1.0, 1.0, clampf(a + flash, 0.0, 1.0))
	mi.visible = who.get("_solid") != false

# DEAD MAN'S FUSE III: an explosion's blow is tagged with how deep in a chain
# it is (-1: not an explosion) while it lands, so whatever it kills knows to erupt.
static var _blast_depth := -1
# ...and where it went off (INF: not an explosion), so the dead are thrown away
# from it rather than away from you.
static var _blast_at := Vector3.INF
# The debug console's switches (console.gd): they hold from map to map until the
# game is shut. NOCLIP: you fly, through anything (player.gd _fly). WALLHACKS:
# your rounds go through anything to the enemy (shot_ray).
static var _noclip := false
static var _wallhack := false

# A ray cast for one of your rounds: as it is, or with WALLHACKS on, cast again
# past whatever it met that is not the enemy (the map is one or two bodies, so
# a few casts see it through).
static func shot_ray(space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D) -> Dictionary:
	var hit := space.intersect_ray(q)
	if not _wallhack:
		return hit
	var ex: Array[RID] = q.exclude
	for i in 24:
		if hit.is_empty():
			return hit
		var col = hit.collider
		if col != null and (col.is_in_group("bots") or col.is_in_group("bot_part")):
			return hit
		ex.append(hit.rid)
		q.exclude = ex
		hit = space.intersect_ray(q)
	return {}

static func player_max_hp() -> float:
	return PLAYER_MAX_HP

# ---- the run's limits (the story's; the probes' free play leaves them open) ----
static func boss_every() -> int:
	return STORY_BOSS_EVERY if _story else FREE_BOSS_EVERY

# guns carried besides the pistol
static func guns_carried() -> int:
	var n := 0
	for k in PRICE_WEAPON:
		if _owned.get(k, false):
			n += 1
	return n

# perks held: the shop's perks proper, not a gun's mods or the stat training
static func perks_held() -> int:
	var n := 0
	for k in PRICE_UPGRADE:
		if _upgrades.get(k, false):
			n += 1
	return n

# "WAVE 07" (the story's said "WAVE 07 OF 25" until 2026-11-14)
static func wave_text(n: int) -> String:
	return "WAVE %02d" % n

static func clock_text(secs: float) -> String:
	var h := int(secs / 3600.0)
	var m := int(secs / 60.0) % 60
	var s := int(secs) % 60
	return ("%d:%02d:%02d" % [h, m, s]) if h > 0 else ("%d:%02d" % [m, s])

# shop catalogue — ROGUELIKE STOCK: every visit offers 3 random picks from the
# unowned weapons + perks, plus one ammo cache that resupplies everything owned.
const PRICE_WEAPON := {
	"smg": 600, "rifle": 800, "shotgun": 1000,
	"lmg": 1100, "launcher": 1500, "atrifle": 1400,
}
const DEFAULT_AMMO := {
	"smg": {"mag": 36, "reserve": 180},
	"rifle": {"mag": 30, "reserve": 150},
	"shotgun": {"mag": 2, "reserve": 30},
	"lmg": {"mag": 100, "reserve": 200},
	"launcher": {"mag": 4, "reserve": 12},
	"atrifle": {"mag": 1, "reserve": 9},
}
# Perks kept in the code but out of the shop for now (2026-11-17: SCRAP
# HARVEST, asked for: "on ice for now"). Take one out of here to offer it again.
# (SCAVENGER sat here from 2026-10-31, a must-have; it was cut for good
# 2026-11-17.)
const SUSPENDED_PERKS := ["scrap"]

const PRICE_UPGRADE := {
	"firerate": 900, "reload": 700, "triplejump": 800, "strider": 850,
	"aegis": 750, "scrap": 550, "extmags": 800,
	"fuse": 650, "berserker": 800,
	"executioner": 700, "adrenaline": 550,
	"skyfall": 650, "lastresort": 550,
}
# weapon-specific upgrades: appear in the shop ONLY once you own the weapon,
# and reshape that weapon's role rather than just buffing a number. Stored in
# _upgrades like any perk, so persistence + apply just work.
const WEAPON_UPGRADE := {
	"pistol": {"key": "wu_pistol_bore", "name": "MATCH BARREL — PISTOL\nDEAD-ON · 70% LESS RECOIL", "cost": 500},
	"smg": {"key": "wu_smg_momentum", "name": "POINT BLANK — SMG\nFASTER HELD · CLOSE HITS SPOIL THEIR AIM", "cost": 700},
	"shotgun": {"key": "wu_shotgun_scatter", "name": "SCATTERSHOT — SHOTGUN\n+40% PELLETS · 40% WIDER SPREAD", "cost": 800},
	"launcher": {"key": "wu_launcher_blast", "name": "HIGH EXPLOSIVE — GRENADE LAUNCHER\n60% LARGER EXPLOSIONS", "cost": 900},
	"lmg": {"key": "wu_lmg_belt", "name": "DUG IN — LMG\nCROUCH STILL TO PLANT: FULL SPIN, NO KICK", "cost": 1000},
	"rifle": {"key": "wu_rifle_pierce", "name": "OVERPENETRATION — RIFLE\nFMJ ROUNDS PUNCH THROUGH ALL", "cost": 800},
	"atrifle": {"key": "wu_at_heavy", "name": "HEAVY CORE — ANTI-TANK RIFLE\nEVERY ROUND DOES 35% MORE DAMAGE", "cost": 900},
}
# second tiers: each joins the shop's pool only once you hold its weapon's first
# tier, and builds on it rather than replacing it
const WEAPON_UPGRADE_2 := {
	"pistol": {"key": "wu_pistol_head", "needs": "wu_pistol_bore", "name": "HEADHUNTER — PISTOL\nNO RECOIL · HEADSHOTS ARE FREE · +40% A SKULL, UP TO 3"},
	"smg": {"key": "wu_smg_dual", "needs": "wu_smg_momentum", "name": "AKIMBO — SMG\nA SECOND SMG: TWICE THE FIRE, TWICE THE MAG · NO AIMING"},
	"launcher": {"key": "wu_launcher_cluster", "needs": "wu_launcher_blast", "name": "CLUSTER — GRENADE LAUNCHER\nEVERY BLAST THROWS THREE BOMBLETS"},
	"rifle": {"key": "wu_rifle_tungsten", "needs": "wu_rifle_pierce", "name": "TUNGSTEN — RIFLE\n+20% FOR EVERY BODY A ROUND GOES THROUGH"},
	"lmg": {"key": "wu_lmg_emplace", "needs": "wu_lmg_belt", "name": "EMPLACEMENT — LMG\nNO RELOAD: THE BELT NEVER ENDS · PLANTED: 40% LESS DAMAGE TAKEN"},
	"atrifle": {"key": "wu_at_sunder", "needs": "wu_at_heavy", "name": "SUNDER — ANTI-TANK RIFLE\nWHAT IT HITS TAKES 25% MORE FROM EVERYTHING ELSE FOR 30 S"},
	"shotgun": {"key": "wu_shotgun_dragon", "needs": "wu_shotgun_scatter", "name": "DRAGON'S BREATH — SHOTGUN\nEVERY PELLET SETS ITS MARK ALIGHT · +20% PELLETS"},
	# (WILDFIRE, "wu_shotgun_wildfire" - the burning dead set their neighbours
	# alight - left the shop 2026-11-03; its code in bot.gd and mangler.gd is kept)
}
const WEAPON_NAMES := {
	"smg": "SMG", "rifle": "ASSAULT RIFLE", "shotgun": "SHOTGUN", "lmg": "LMG",
	"launcher": "GRENADE LAUNCHER", "atrifle": "ANTI-TANK RIFLE",
}
const PERK_NAMES := {
	"firerate": "RAPID ACTION\n+20% FIRE RATE",
	"reload": "DEFT HANDS\n-30% RELOAD TIME",
	"triplejump": "SKYHOOK\nTRIPLE JUMP",
	"strider": "STRIDER\n+10% MOVE SPEED",
	"aegis": "AEGIS\n11% CHANCE TO IGNORE DAMAGE",
	"scrap": "SCRAP HARVEST\nMELEE KILLS YIELD AMMO",
	"extmags": "EXTENDED MAGS\n+25% MAG SIZE (AT LEAST +1)",
	"fuse": "DEAD MAN'S FUSE\nBRUTES ERUPT ON DEATH",
	"berserker": "DEATH WISH\nUNDER HALF HEALTH: UP TO +45% DMG",
	"executioner": "EXECUTIONER\n2X DMG: FOES UNDER 40% HP, BOSSES UNDER 25%",
	"adrenaline": "ADRENALINE\nEACH HIT TAKEN: +5.6% FIRE RATE & RELOAD, -2.1% DMG TAKEN · 30s, TO 10",
	"skyfall": "DEATH FROM ABOVE\n+25% DMG WHILE AIRBORNE",
	"lastresort": "LAST RESORT\nA KILL: +1 HP, UP TO 30 HP",
}
# Each perk's II and III: a tier joins the pod's pool once you hold the one
# under it, and takes no slot of its own. A tier keeps everything below it; a
# number it restates replaces the one below. Held as "<perk>_2" / "<perk>_3".
const PERK_TIERS := {
	"firerate": ["RAPID ACTION II\n+40% FIRE RATE", "RAPID ACTION III\n15% CHANCE: A FREE EXTRA SHOT"],
	"reload": ["DEFT HANDS II\n-50% RELOAD TIME", "DEFT HANDS III\n-65% RELOAD TIME"],
	"extmags": ["EXTENDED MAGS II\n+40% MAG SIZE (AT LEAST +2)", "EXTENDED MAGS III\nDOUBLE MAG SIZE · 20% SLOWER RELOAD"],
	"scrap": ["SCRAP HARVEST II\nMELEE KILLS REFILL YOUR MAG", "SCRAP HARVEST III\nMELEE ON AN EMPTY MAG: +150% DMG"],
	"triplejump": ["SKYHOOK II\nJUMPS 30% HIGHER · MORE AIR CONTROL", "SKYHOOK III\nA KILL IN THE AIR GIVES A JUMP BACK"],
	"skyfall": ["DEATH FROM ABOVE II\n+40% DMG AIRBORNE · FALL 30% SLOWER", "DEATH FROM ABOVE III\n+10% DMG FOR EVERY SECOND IN THE AIR"],
	"strider": ["STRIDER II\n+20% MOVE SPEED", "STRIDER III\n+35% MOVE SPEED"],
	"aegis": ["AEGIS II\n16% CHANCE TO IGNORE DAMAGE", "AEGIS III\n20% CHANCE TO IGNORE DAMAGE"],
	"berserker": ["DEATH WISH II\nUP TO +90% DMG","DEATH WISH III\nTRIPLED WHILE YOU CARRY NO MEDKITS"],
	"adrenaline": ["ADRENALINE II\n+8.4% FIRE RATE & RELOAD, -2.8% DMG TAKEN A STACK · 45s", "ADRENALINE III\n+10% FIRE RATE & RELOAD, -4% DMG TAKEN A STACK · 90s"],
	"executioner": ["EXECUTIONER II\nFOES UNDER 55% HP, BOSSES UNDER 35%", "EXECUTIONER III\n3X DMG · A WOUNDED HEADSHOT KILLS"],
	"fuse": ["DEAD MAN'S FUSE II\nSIGNALLERS TOO · 20% BIGGER BLASTS", "DEAD MAN'S FUSE III\nA MANGLER'S DEATH LEVELS EVERYTHING ROUND IT"],
	"lastresort": ["LAST RESORT II\nUP TO 45 HP", "LAST RESORT III\nA KILL: +2 HP, UP TO 50 HP"],
}

# A held perk's name and line at the tier it is at ("RAPID ACTION II", ...).
static func perk_label(k: String) -> String:
	var t := tier(k)
	return str(PERK_TIERS[k][t - 2]) if t >= 2 else str(PERK_NAMES[k])
const STORY_BOARD_PATH := "user://leaderboard_story.json"

var _navregion: NavigationRegion3D
var _music: Node                  # the score playing on this map
const NO_CLAIM := 999
var _music_claim := NO_CLAIM      # a boss's own theme, when one has claimed the score
var _nav_baking := false
var _bots_alive := 0
var _pools := {}                  # kind -> where this map lets him stand (_pool), for the muster
var _muster_plan := {}            # what this wave rolled (theme, mood, spread, budget, who)
var _reserve: Array = []          # kinds held back to come in later (_reserve_tick)
var _reserve_t := 0.0             # seconds until they come regardless
var _reserve_at: Array = []        # [walkers' spots, fliers' spots] picked when they came (empty: not yet)
var _capped: Array = []            # kinds over this map's ALIVE_CAP, each coming in as one of the field falls (_capped_tick)
var _capped_at: Array = []         # [walkers' spots, fliers' spots] out of your sight, for them
var _capped_t := 0.0               # seconds until those spots are looked for again
var _first_n := 0                 # how many met you
var _start_at := Vector3.ZERO     # where you stood as the wave mustered
var _field_blocked := 0            # field spots this load left no room in
var _enemy_label: Label
var _score_label: Label
var _map_label: Label
var _enemy_caption: Label
var _hitmarker: Control
var _hit_t := 0.0
var _head_t := 0.0                   # a headshot just landed: the hitmarker it raises goes gold
var _ending := false
var _cleared := false              # the map is won (the pod is on its way): no more adds, no second payout; dying still counts
# last-enemies pointer (shows when <= POINTER_COUNT hostiles remain)
const POINTER_COUNT := 5
var _pointer: Polygon2D
var _pointer_dist: Label
# shop state
var _pedestals: Array = []      # {pos, kind, key, cost, label3d}
var _pod_node: Node3D = null      # the drop pod in this scene (down in a map once it is cleared, or the shop itself)
var _shop_prompt                # Hud.Prompt: "E — TAKE ..." shows the E on a key cap
var _shop_notes: Label = null   # under the shop's title: guns and perks against the story's limits, a boss ahead
var _shop_hud: CanvasLayer = null
var _storm_t := 4.0                # penthouse: countdown to the next lightning strike
var _storm_every := Vector2(7.0, 16.0)   # ...and the gap between strikes (the title's; the Penthouse's by the run's storm: none before RAIN)
var _storm_rest := 0.42            # the storm light between strikes
var _thunder_db := -10.0
var _storm_light: DirectionalLight3D
var _pent_skypane: StandardMaterial3D = null   # storm skylight over the crossing, flares with lightning
var _pent_sky: ShaderMaterial = null      # the storm sky shader, flashed with each strike
var _pm := {}                   # the penthouse's own materials (oak, marble, walnut, brass, ...)
var _pent_blocks: Array = []    # what stands against or hangs on the walls (AABBs): the panel mouldings go round them
var _pent_panels: Array = []    # panel mouldings queued by the walls, laid down once the rooms are furnished
var _pent_wash: Array = []      # sconce spots along the papered walls, likewise
# boss stage state (every 5th stage of the story): the boss bar + completion gating
var _boss_alive := false
var _boss_bar_layer: CanvasLayer
var _boss_fill                  # Hud.SegBar
var _boss_name_lbl: Label
var _norm: Texture2D
var _fk = null                  # while the fortress builds: the batch its stone is merged into (fortkit.gd)
var _fm := {}                   # the fortress's own extra materials (slate, cobbles, cloth, ...)
var _mat_stone: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_dirt: StandardMaterial3D
var _mat_metal: StandardMaterial3D
var _mat_sand: StandardMaterial3D
var _mat_keep: StandardMaterial3D
var _mat_snow: StandardMaterial3D
# Layout randomness for map dressing, seeded per build so a map lays out the
# same way every launch. It used to come from the global generator, which Godot
# reseeds on every run: the shoreline's sea stacks landed somewhere new each
# time and now and then two of them overlapped closely enough that Recast
# refused to merge the navmesh, which is a bug you cannot reproduce on demand.
var _rng := RandomNumberGenerator.new()
# Set only by _roof_materials(); _building() lays a gravel deck over each roof
# while it is non-null. _build_materials() clears it so no other map inherits it.
var _roof_deck: StandardMaterial3D
var _roof_trim := {}             # the Rooftops' detail materials (_roof_materials): dark metal, lit glass, lamp
var _cm_stone: StandardMaterial3D    # catacomb: dressed ashlar
var _cm_brick: StandardMaterial3D    # catacomb: old brick / mortar
var _cm_floor: StandardMaterial3D    # catacomb: worn flagstone
var _cm_bone: StandardMaterial3D     # catacomb: bone / skull
var _cm_dark: StandardMaterial3D     # catacomb: niche shadow
var _cm_wet: StandardMaterial3D      # catacomb: the drowned yard's rain-wet stone
var _grave_moon: SpotLight3D = null  # catacomb: the light down the drowned yard's shaft, flared by lightning

func _ready() -> void:
	Hud.install()
	Settings.load_and_apply()   # the frame cap, before anything is drawn
	Sfx.prewarm(get_tree())    # every sound made once on a worker, so none is synthesized mid-fight
	add_to_group("game")
	_wind_push = Vector3.ZERO
	_wind_drift = Vector3.ZERO
	_storm_sight = 9999.0
	flights.clear()
	match _level:
		0:
			_build_fort_level()
		1:
			_build_catacombs_level()
		2:
			_build_roof_level()
		4:
			_build_snow_level()
		5:
			_build_arena_level()
		6:
			_build_penthouse_level()
		8:
			_build_beach_level()
		9:
			_build_cathedral_level()
		10:
			_build_mire_level()
		12:
			_build_breach_level()
		13:
			_build_city_level()
		MAP_SHOP:
			_build_shop_level()
		LEVEL_VOID:
			_build_void_level()
		_:
			_build_menu()
	if _level in FIGHT_MAPS:
		_runlog("wave %d (stage %d) on map %d: story %s, boss setting %s, a boss wave %s" % [_stage + 1, _stage, _level, str(_story), _dbg_boss, str(_is_boss_stage())])
	if _level != -1:
		_add_kill_floor()
		add_child(load("res://scripts/console.gd").new())   # the debug console (~)
	_add_storm()
	apply_graphics()           # the graphics high or standard (settings.gd hifi)
	if _shelling():
		add_child(load("res://scripts/barrage.gd").new())   # Egret's guns

func _shelling() -> bool:
	var e := OS.get_environment("SHELLING")
	if e != "":
		return e == "1" and _level in FIGHT_MAPS
	return _story and _level in FIGHT_MAPS and _stage in SHELL_STAGES and not _is_boss_stage()

# The storm over this map (weather.gd), at whatever state the run has it.
func _add_storm() -> void:
	var st := storm_state(_level)
	if st < 0:
		return
	var w := Node3D.new()
	w.set_script(load("res://scripts/weather.gd"))
	w.set("state", st)
	w.set("base", int(STORM_MAPS[_level]))
	w.set("snow", _level == 4)
	w.set("yard", _level == 1 or _level == 9)
	if _level == 9:
		# the Cathedral: the storm is the garth's, outside the offices' window, and no more than a sound through the wall anywhere else
		w.set("yard_at", CATH_GARTH)
		w.set("yard_ext", CATH_GARTH_EXT)
		w.set("yard_bolt", "_cathedral_lightning")
		w.set("yard_indoor", true)
	_yard_storm = _level == 1
	add_child(w)

# ---- RENDER QUALITY (2026-11-21, asked for as a test: "up the fidelity of the
# lighting/shaders for one of the maps"; the machine has an RTX 4060; then made
# lean, asked for: each part measured on the GPU, gpucost.gd; then a setting,
# asked for: "toggleable instead of per map"). With the graphics HIGH
# (settings.gd `hifi`, the title menu's GRAPHICS and the pause menu's; env HIFI=1
# or 0 forces it, for the probes), on every map but the title: global
# illumination (SDFGI: the sky, the moon through a hole and the fires bounce
# round), the SSAO at its best and full size, a finer volumetric fog, 8k soft
# shadows and shadows from the map's own lamps (dual paraboloid; what glows,
# and the fittings a lamp sits in, throw none: _hifi_unshadow), 4x MSAA and
# debanding; screen-space reflections where
# the map has them anyway or HIFI_SSR asks, and no SSIL (it cost 2.1 ms at
# 1080p, beside the GI it repeats). Most of it is the RenderingServer's and the
# root viewport's, global and kept from scene to scene, so a map with it off
# puts the project's own settings back (_render_quality(false)); switched in
# play it goes on or comes off at once (apply_graphics).
const HIFI_SSR := []          # (maps with floors or water worth reflecting that do not reflect already)
const HIFI_NO_SDFGI := [4]     # (sky-lit, but half indoors since 2026-11-26: the Homestead's house would go black round you as you ran through it, as the Catacombs did)
# SDFGI's reach: its cascades, and the nearest one's cell in m. It reaches cell
# x 64 x 2^cascades from the eye (46 m) and the plain ambient takes over past
# that, which on the open maps is the sky's light anyway (HF_CASC, HF_CELL to try more)
const HIFI_CASC := 2
const HIFI_CELL := 0.18
var _world_env: WorldEnvironment = null
var _hifi_set := false        # _hifi_scene's part is on this map now
var _hifi_was := {}           # the environment as it was before it, to put back
var _hifi_lights := []        # [lamp, its shadow, its omni shadow mode] for each lamp it gave a shadow
var _hifi_casters := []       # [mesh, its cast_shadow] for each it stopped throwing a shadow

static func hifi_on() -> bool:
	var e := OS.get_environment("HIFI")
	if e != "":
		return e == "1"
	return Settings.hifi

# The graphics as the setting has them, on this map, now: at load, and from the
# menus as they switch it (through the "game" group).
func apply_graphics() -> void:
	var on := hifi_on() and _level != -1
	_render_quality(on)
	_hifi_scene(on)

func _render_quality(hi: bool) -> void:
	var ps := func(k: String, d: Variant) -> Variant: return ProjectSettings.get_setting(k, d)
	var vp := get_viewport()
	var RS := RenderingServer
	if hi:
		RS.environment_set_ssao_quality(RS.ENV_SSAO_QUALITY_ULTRA, false, 0.5, 3, 50.0, 300.0)
		RS.environment_set_ssil_quality(RS.ENV_SSIL_QUALITY_HIGH, false, 0.5, 4, 50.0, 300.0)
		RS.environment_set_ssr_roughness_quality(RS.ENV_SSR_ROUGHNESS_QUALITY_HIGH)
		RS.environment_set_volumetric_fog_volume_size(128, 96)
		RS.environment_set_volumetric_fog_filter_active(true)
		RS.environment_set_sdfgi_ray_count(RS.ENV_SDFGI_RAY_COUNT_64)
		RS.environment_set_sdfgi_frames_to_converge(RS.ENV_SDFGI_CONVERGE_IN_15_FRAMES)
		RS.directional_shadow_atlas_set_size(8192, true)
		RS.directional_soft_shadow_filter_set_quality(RS.SHADOW_QUALITY_SOFT_HIGH)
		RS.positional_soft_shadow_filter_set_quality(RS.SHADOW_QUALITY_SOFT_HIGH)
		Build.props(vp, {msaa_3d = Viewport.MSAA_4X, positional_shadow_atlas_size = 8192, use_debanding = true, screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA})
		if _hf("HF_FSR", "0") == "1":
			# (FSR 2.2: the 3D at 77% and upscaled over time, its own antialiasing: only about 0.4 ms
			# less at 1080p on the lean set, softer, ghosting on what moves fast; off unless asked for)
			Build.props(vp, {msaa_3d = Viewport.MSAA_DISABLED, scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2, scaling_3d_scale = 0.77, screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED})
		return
	RS.environment_set_ssao_quality(ps.call("rendering/environment/ssao/quality", 2), ps.call("rendering/environment/ssao/half_size", true),
		ps.call("rendering/environment/ssao/adaptive_target", 0.5), ps.call("rendering/environment/ssao/blur_passes", 2),
		ps.call("rendering/environment/ssao/fadeout_from", 50.0), ps.call("rendering/environment/ssao/fadeout_to", 300.0))
	RS.environment_set_ssil_quality(ps.call("rendering/environment/ssil/quality", 2), ps.call("rendering/environment/ssil/half_size", true),
		ps.call("rendering/environment/ssil/adaptive_target", 0.5), ps.call("rendering/environment/ssil/blur_passes", 4),
		ps.call("rendering/environment/ssil/fadeout_from", 50.0), ps.call("rendering/environment/ssil/fadeout_to", 300.0))
	RS.environment_set_ssr_roughness_quality(ps.call("rendering/environment/screen_space_reflection/roughness_quality", 1))
	RS.environment_set_volumetric_fog_volume_size(ps.call("rendering/environment/volumetric_fog/volume_size", 64),
		ps.call("rendering/environment/volumetric_fog/volume_depth", 64))
	RS.environment_set_volumetric_fog_filter_active(bool(ps.call("rendering/environment/volumetric_fog/use_filter", 1)))
	RS.environment_set_sdfgi_ray_count(ps.call("rendering/global_illumination/sdfgi/probe_ray_count", 1))
	RS.environment_set_sdfgi_frames_to_converge(ps.call("rendering/global_illumination/sdfgi/frames_to_converge", 5))
	RS.directional_shadow_atlas_set_size(ps.call("rendering/lights_and_shadows/directional_shadow/size", 4096),
		ps.call("rendering/lights_and_shadows/directional_shadow/16_bits", true))
	RS.directional_soft_shadow_filter_set_quality(ps.call("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", 2))
	RS.positional_soft_shadow_filter_set_quality(ps.call("rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality", 2))
	# FXAA on both (2026-11-21): STANDARD had no antialiasing at all, every edge,
	# wire and streak of rain stair-stepped; on HIGH it smooths what MSAA misses
	# (the shading inside a surface: a glint, the noise in a texture)
	Build.props(vp, {msaa_3d = Viewport.MSAA_DISABLED, use_debanding = false, screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA, scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR, scaling_3d_scale = 1.0,
		positional_shadow_atlas_size = ps.call("rendering/lights_and_shadows/positional_shadow/atlas_size", 4096)})

# (HF_GI, HF_BOUNCE, HF_AMB, HF_SDFGI=0, HF_CASC, HF_CELL, HF_SSIL=1, HF_SSR=1, HF_LAMPS=0, HF_FSR=1:
# env overrides to tune it by and to measure what each part costs, for the probes)
static func _hf(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

# The map's own part of it, once it is built: the environment's GI on (SSR
# where HIFI_SSR asks and the map has none of its own; SSIL only for the probes;
# whatever the map already had is left as it was), and shadows on its lamps
# (those bright enough and reaching far enough to throw one), dual paraboloid:
# a cube map's six faces cost 0.9 ms more and looked no different. Off, all of
# it is put back as it was.
func _hifi_scene(on: bool) -> void:
	if on == _hifi_set:
		return
	_hifi_set = on
	var env: Environment = _world_env.environment if _world_env != null else null
	if not on:
		if env != null:
			Build.props(env, _hifi_was)
		for r in _hifi_lights:
			if is_instance_valid(r[0]):
				(r[0] as Light3D).shadow_enabled = r[1]
				if r[0] is OmniLight3D:
					(r[0] as OmniLight3D).omni_shadow_mode = r[2]
		for r in _hifi_casters:
			if is_instance_valid(r[0]):
				(r[0] as GeometryInstance3D).cast_shadow = r[1]
		_hifi_was = {}
		_hifi_lights = []
		_hifi_casters = []
		return
	if env != null:
		# SDFGI only where the map's fill light is the sky's (2026-11-21: on a map lit
		# by a flat ambient colour, the Catacombs, it took that fill away, stone no
		# torch reached went black and the rest orange, and running down a tunnel
		# the box round you stayed black until it caught up: gimove.gd)
		var sky_lit := env.ambient_light_source == Environment.AMBIENT_SOURCE_SKY \
				or (env.ambient_light_source == Environment.AMBIENT_SOURCE_BG and env.background_mode == Environment.BG_SKY)
		sky_lit = sky_lit and not (_level in HIFI_NO_SDFGI)
		var want := {
			sdfgi_enabled = _hf("HF_SDFGI", "1" if sky_lit else "0") == "1", sdfgi_use_occlusion = true, sdfgi_read_sky_light = true,
			sdfgi_bounce_feedback = float(_hf("HF_BOUNCE", "0.7")), sdfgi_cascades = int(_hf("HF_CASC", str(HIFI_CASC))),
			sdfgi_min_cell_size = float(_hf("HF_CELL", str(HIFI_CELL))), sdfgi_y_scale = Environment.SDFGI_Y_SCALE_100_PERCENT,
			sdfgi_energy = float(_hf("HF_GI", "1.6")),
			ambient_light_energy = env.ambient_light_energy * float(_hf("HF_AMB", "1.0")),
		}
		if not env.ssil_enabled and _hf("HF_SSIL", "0") == "1":
			want.merge({ssil_enabled = true, ssil_radius = 4.0, ssil_intensity = 0.9})
		if not env.ssr_enabled and (_level in HIFI_SSR or _hf("HF_SSR", "0") == "1"):
			want.merge({ssr_enabled = true, ssr_max_steps = 96, ssr_fade_in = 0.15, ssr_fade_out = 2.0, ssr_depth_tolerance = 0.25})
		for k in want:
			_hifi_was[k] = env.get(k)
		Build.props(env, want)
	if _hf("HF_LAMPS", "1") != "1":
		return
	for l in find_children("*", "Light3D", true, false):
		if (l is OmniLight3D and (l as OmniLight3D).omni_range >= 8.0 and (l as Light3D).light_energy >= 0.7) \
				or (l is SpotLight3D and (l as Light3D).light_energy >= 1.0):
			_hifi_lights.append([l, (l as Light3D).shadow_enabled, (l as OmniLight3D).omni_shadow_mode if l is OmniLight3D else 0])
			(l as Light3D).shadow_enabled = true
			if l is OmniLight3D:
				(l as OmniLight3D).omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID   # (two renders, not six: 0.9 ms at 1080p)
	_hifi_unshadow()

# A lamp given a shadow is shut in by whatever it sits in: a torch's light is
# inside its own flame sphere, the bonfire's just over its flame, a lantern's
# in its housing, and with shadows on every torch in the Catacombs went out. So
# nothing that glows (unshaded) throws a shadow, nor anything small (under
# 3 m) round a lamp's light; both are put back when it is switched off.
func _hifi_unshadow() -> void:
	var near := {}            # the shadowed lamps by 4 m cell
	for r in _hifi_lights:
		var p: Vector3 = (r[0] as Node3D).global_position
		var c := Vector3i((p / 4.0).floor())
		if not near.has(c):
			near[c] = []
		near[c].append(p)
	var shaders := {}         # (a shader's code read once: is it unshaded)
	for g in find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not gi.is_visible_in_tree():
			continue
		var off := _glows(gi, shaders)
		if not off and not near.is_empty():
			var box := gi.global_transform * gi.get_aabb()
			if box.size != Vector3.ZERO and box.get_longest_axis_size() < 3.0:
				var grown := box.grow(0.15)
				var c := Vector3i((box.get_center() / 4.0).floor())
				for dx in 3:
					for dy in 3:
						for dz in 3:
							for p in near.get(c + Vector3i(dx - 1, dy - 1, dz - 1), []):
								off = off or grown.has_point(p)
		if off:
			_hifi_casters.append([gi, gi.cast_shadow])
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Whether a mesh glows: drawn unshaded, by its override or its own material.
func _glows(gi: GeometryInstance3D, shaders: Dictionary) -> bool:
	var mats: Array = [gi.material_override]
	var mesh: Mesh = null
	if gi is MeshInstance3D:
		mesh = (gi as MeshInstance3D).mesh
		if mesh != null and mesh.get_surface_count() > 0:
			mats.append((gi as MeshInstance3D).get_surface_override_material(0))
	elif gi is CPUParticles3D:
		mesh = (gi as CPUParticles3D).mesh
	elif gi is GPUParticles3D:
		mesh = (gi as GPUParticles3D).draw_pass_1
	if mesh != null and mesh.get_surface_count() > 0:
		mats.append(mesh.surface_get_material(0))
	for m in mats:
		if m is BaseMaterial3D:
			return (m as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			var sh := (m as ShaderMaterial).shader
			if not shaders.has(sh):
				shaders[sh] = sh.code.contains("unshaded")
			return shaders[sh]
	return false

# ============================== SHARED ARENA KIT ===============================
# Fire braziers, glowing crystals, and neon signage — reused across every map
# to give the arenas warm readable light and clear landmarks for fast-paced play.

# A fire brazier: iron bowl on legs with a warm emissive flame, point light and
# rising embers. Pure atmosphere — no collision.
func _brazier(pos: Vector3, sc := 1.0) -> void:
	var bowl := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	Build.props(bm, {top_radius = 0.55 * sc, bottom_radius = 0.28 * sc, height = 0.42 * sc, material = _mat_metal})
	bowl.mesh = bm
	bowl.position = pos + Vector3(0.0, 1.05 * sc, 0.0)
	add_child(bowl)
	for a in 3:
		var ang := TAU * float(a) / 3.0
		var leg := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		Build.props(lm, {top_radius = 0.05 * sc, bottom_radius = 0.05 * sc, height = 1.0 * sc, material = _mat_metal})
		Build.props(leg, {
			mesh = lm, position = pos + Vector3(cos(ang) * 0.24 * sc, 0.5 * sc, sin(ang) * 0.24 * sc),
			rotation = Vector3(deg_to_rad(sin(ang) * 12.0), 0.0, deg_to_rad(-cos(ang) * 12.0)),
		})
		add_child(leg)
	var fmat := StandardMaterial3D.new()
	Build.props(fmat, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true,
		emission = Color(1.0, 0.55, 0.2), emission_energy_multiplier = 5.0,
		albedo_color = Color(1.0, 0.6, 0.25),
	})
	var flame := MeshInstance3D.new()
	var fm := SphereMesh.new()
	Build.props(fm, {radius = 0.42 * sc, height = 1.0 * sc, material = fmat})
	flame.mesh = fm
	flame.position = pos + Vector3(0.0, 1.45 * sc, 0.0)
	add_child(flame)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.3, 0.3)
	qm.material = fmat
	var em := CPUParticles3D.new()
	Build.props(em, {
		mesh = qm, amount = 14, lifetime = 1.4, local_coords = false,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 0.35 * sc,
		direction = Vector3(0, 1, 0), spread = 12.0, gravity = Vector3(0, 1.2, 0), initial_velocity_min = 0.6,
		initial_velocity_max = 1.4, scale_amount_min = 0.04, scale_amount_max = 0.1,
		position = pos + Vector3(0.0, 1.6 * sc, 0.0),
	})
	add_child(em)
	_omni(pos + Vector3(0.0, 1.6 * sc, 0.0), Color(1.0, 0.62, 0.32), 17.0 * sc, 4.2)

# A flat emissive neon panel with a matching glow light — rooftop signage.
func _neon_sign(pos: Vector3, size: Vector3, col: Color, rot_y := 0.0) -> void:
	var mat := StandardMaterial3D.new()
	Build.props(mat, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true, emission = col,
		emission_energy_multiplier = 2.6, albedo_color = col,
	})
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	m.mesh = bm
	m.position = pos
	m.rotation.y = rot_y
	add_child(m)
	_omni(pos + Vector3(sin(rot_y) * 1.5, 0.0, cos(rot_y) * 1.5), col, 11.0, 1.7)

# =============================== SHARED BUILD KIT ===============================
# What every map's builder uses: input (_setup_input), the material set
# (_build_materials, _tex_surf, _surf), the lit outdoor environment
# (_build_environment: the Stronghold and the Rooftops), boxes, cylinders and
# barriers that know about the navmesh and the drop pod's roof holes (_add_box,
# _add_box3, _add_cyl, _add_cone, _add_barrier), and the navmesh bake
# (_new_navregion, _bake_nav, _on_nav_baked). Small builders used everywhere:
# _omni (a point light); Build.props in build.gd sets many properties at once.

# The map's WorldEnvironment, holding `env`.
# ---- THE GRADE (2026-11-21). Every map is tonemapped with AgX (it was ACES,
# which pushed fires, the visor's light and lightning to saturated orange and
# flat white; AgX runs them off to white as film does), at AGX_EXPOSURE times
# the map's own exposure (AgX sits darker), then graded by GRADE: contrast,
# saturation and a lookup table (made here, `_grade_lut`) that tints the
# shadows one way and the highlights another. A map with a linear tonemap (the
# void) is left alone. Env GRADE=0 shows a map as it was, AGX_EXP tries an exposure.
const AGX_EXPOSURE := 1.0
const AGX_SATURATION := 1.15   # (AgX is greyer than ACES: this brings its colour back; more contrast on top crushed the dark maps)
const GRADE := {
	# level: [the shadows' tint, the highlights' tint, contrast, saturation, and an exposure where AgX loses a bright map]
	0: [Color(0.96, 0.99, 1.04), Color(1.03, 1.0, 0.96), 1.06, 1.0],     # the Stronghold: overcast stone
	1: [Color(0.95, 1.0, 1.05), Color(1.04, 1.0, 0.94), 1.08, 1.0],      # the Catacombs: torchlight on cold stone
	2: [Color(0.96, 0.98, 1.06), Color(1.0, 1.0, 1.0), 1.05, 1.0],       # the Rooftops: the city's night
	3: [Color(0.98, 1.0, 1.03), Color(1.0, 1.0, 1.0), 1.04, 1.0],        # the shop
	4: [Color(0.95, 0.99, 1.06), Color(1.02, 1.0, 0.97), 1.04, 0.98],    # the Homestead: blue snow, the burnt house
	5: [Color(0.95, 0.98, 1.06), Color(1.04, 1.0, 0.95), 1.06, 1.0],     # the Auditorium: moon and fires
	6: [Color(0.97, 1.0, 1.0), Color(1.03, 1.0, 0.95), 1.05, 1.0],       # the Penthouse: lamplight
	8: [Color(0.96, 1.0, 1.03), Color(1.03, 1.0, 0.95), 1.05, 1.04, 1.2],     # the Shoreline: sun and sea
	9: [Color(0.99, 0.97, 1.03), Color(1.03, 1.0, 0.97), 1.05, 1.0],     # the Cathedral: rose light, violet shade
	10: [Color(0.96, 1.02, 0.98), Color(1.03, 1.02, 0.94), 1.06, 0.98],  # the Mire: green murk, sallow light
	12: [Color(0.95, 0.98, 1.06), Color(1.0, 1.0, 1.0), 1.06, 0.98],     # Breachsite: cold, the lamps red
	13: [Color(0.97, 0.99, 1.03), Color(1.04, 1.0, 0.93), 1.05, 0.8],   # the city: dust-grey, the haze warm, the colour gone out of it
}
const GRADE_NONE := [Color(1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0), 1.04, 1.0]

func _grade(env: Environment) -> void:
	if env.tonemap_mode == Environment.TONE_MAPPER_LINEAR or _hf("GRADE", "1") != "1":
		return
	var g: Array = GRADE.get(_level, GRADE_NONE)
	Build.props(env, {
		tonemap_mode = Environment.TONE_MAPPER_AGX,
		tonemap_exposure = env.tonemap_exposure * float(_hf("AGX_EXP", str(AGX_EXPOSURE))) * (g[4] if g.size() > 4 else 1.0),
		adjustment_enabled = true, adjustment_contrast = g[2], adjustment_saturation = g[3] * AGX_SATURATION,
		adjustment_color_correction = _grade_lut(g[0], g[1]),
	})

# A 32-cell colour cube for the grade: each colour multiplied by the shadows'
# tint at black, running to the highlights' tint at white by its brightness.
func _grade_lut(shade: Color, light: Color) -> ImageTexture3D:
	const N := 32
	var layers: Array[Image] = []
	for b in N:
		var buf := PackedByteArray()
		buf.resize(N * N * 3)
		for gy in N:
			for r in N:
				var c := Color(float(r) / (N - 1), float(gy) / (N - 1), float(b) / (N - 1))
				var k := smoothstep(0.0, 1.0, c.get_luminance())
				var t := shade.lerp(light, k)
				var i := (gy * N + r) * 3
				buf[i] = int(clampf(c.r * t.r, 0.0, 1.0) * 255.0 + 0.5)
				buf[i + 1] = int(clampf(c.g * t.g, 0.0, 1.0) * 255.0 + 0.5)
				buf[i + 2] = int(clampf(c.b * t.b, 0.0, 1.0) * 255.0 + 0.5)
		layers.append(Image.create_from_data(N, N, false, Image.FORMAT_RGB8, buf))
	var lut := ImageTexture3D.new()
	lut.create(Image.FORMAT_RGB8, N, N, N, false, layers)
	return lut

func _add_env(env: Environment) -> void:
	_grade(env)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_world_env = we

# A point light at `pos` (under `parent`, main itself by default).
func _omni(pos: Vector3, col: Color, reach: float, energy: float, parent: Node = null) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = reach
	l.light_energy = energy
	l.position = pos
	(parent if parent else self).add_child(l)
	return l

# The map's navigation region, baked from the static colliders under it, only
# inside `area`. `radius` and `climb` are the walker's: a wider radius keeps
# paths out of tight gaps, a lower climb makes low steps into obstacles.
func _new_navregion(area: AABB, radius := 0.5, climb := 0.5) -> void:
	_navregion = NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = radius
	nm.agent_height = 1.75
	nm.agent_max_climb = climb
	nm.agent_max_slope = 45.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nm.filter_baking_aabb = area
	_navregion.navigation_mesh = nm
	_navregion.bake_finished.connect(_on_nav_baked)
	add_child(_navregion)

func _setup_input() -> void:
	if _input_done:
		return
	_input_done = true
	var binds := {
		"move_fwd": [KEY_W],
		"move_back": [KEY_S],
		"move_left": [KEY_A],
		"move_right": [KEY_D],
		"jump": [KEY_SPACE],
		"sprint": [KEY_SHIFT],
		"crouch": [KEY_C],
		"melee": [KEY_V],
		"weapon_pistol": [KEY_1],
		"weapon_smg": [KEY_2],
		"weapon_rifle": [KEY_3],
		"weapon_shotgun": [KEY_4],
		"weapon_grenade": [KEY_5],
		"weapon_lmg": [KEY_6],
		"weapon_atrifle": [KEY_7],
		"weapon_swap": [KEY_Q],
		"interact": [KEY_E],
		"heal": [KEY_F],
		"c4": [KEY_G],
		"reload": [KEY_R],
		"pause": [KEY_ESCAPE],
	}
	for action in binds:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in binds[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
	var fire_mb := InputEventMouseButton.new()
	fire_mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("fire", fire_mb)
	if not InputMap.has_action("aim"):
		InputMap.add_action("aim")
	var aim_mb := InputEventMouseButton.new()
	aim_mb.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("aim", aim_mb)
	# middle mouse: weapon special / alt-fire
	if not InputMap.has_action("altfire"):
		InputMap.add_action("altfire")
	var alt_mb := InputEventMouseButton.new()
	alt_mb.button_index = MOUSE_BUTTON_MIDDLE
	InputMap.action_add_event("altfire", alt_mb)

func _build_materials() -> void:
	# Every level build starts here, so this is where the layout generator gets
	# its fixed seed. Call order inside a build is deterministic, so each map
	# draws the same sequence every time.
	_rng.seed = 7231907
	Fx.warm()                     # the blasts' and wounds' textures, made now rather than mid-fight
	var noise := FastNoiseLite.new()
	Build.props(noise, {noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, frequency = 0.09, fractal_octaves = 4})
	var ntex := NoiseTexture2D.new()
	Build.props(ntex, {
		noise = noise, width = 256, height = 256, seamless = true, as_normal_map = true, bump_strength = 2.2,
	})
	_norm = ntex
	_mat_stone = _surf(Color(0.52, 0.49, 0.43), 0.92, 0.0, 0.22)
	_mat_wood = _surf(Color(0.40, 0.27, 0.16), 0.82, 0.0, 0.30)
	_mat_dirt = _surf(Color(0.30, 0.31, 0.24), 1.0, 0.0, 0.10)
	_mat_metal = _surf(Color(0.24, 0.22, 0.20), 0.45, 0.75, 0.4)
	_mat_sand = _surf(Color(0.62, 0.56, 0.38), 0.98, 0.0, 0.5)
	_mat_keep = _surf(Color(0.46, 0.43, 0.48), 0.85, 0.05, 0.22)
	_mat_snow = _surf(Color(0.86, 0.88, 0.93), 0.95, 0.0, 0.18)
	_roof_deck = null

# Same triplanar setup as _surf(), but driven by a baked texture trio instead of
# one flat colour. `uv` is tiles per world metre, so 0.30 repeats every 3.3 m.
func _tex_surf(t: Dictionary, uv: float, metallic := 0.0, nscale := 1.3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	Build.props(m, {
		albedo_texture = t["albedo"],
		roughness = 1.0,   # the map carries the real value
		roughness_texture = t["rough"], roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED,
		metallic = metallic, normal_enabled = true, normal_texture = t["normal"], normal_scale = nscale,
		uv1_triplanar = true, uv1_world_triplanar = true, uv1_scale = Vector3(uv, uv, uv),
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
	})
	_macro(m)
	return m

# The large-scale variation over a map surface (2026-11-21): Tex.macro's soft
# blotches multiplied in as the detail layer, on world triplanar UV2 a tile
# every MACRO_TILE m, so one texture tiled across a 30 m wall, or one flat
# colour across a slab, stops reading as a repeat or as plastic.
const MACRO_TILE := 13.0
func _macro(m: StandardMaterial3D) -> void:
	Build.props(m, {
		detail_enabled = true, detail_uv_layer = BaseMaterial3D.DETAIL_UV_2, detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL,
		detail_albedo = Tex.macro(), uv2_triplanar = true, uv2_world_triplanar = true,
		uv2_scale = Vector3.ONE / MACRO_TILE,
	})

# The rooftops run their own material set. Everything up here is a big flat
# slab seen from a couple of metres away, which is the worst case for the shared
# flat-colour surfaces, so brick, concrete, coping, sheet metal and the roof
# deck all get baked textures instead. _build_materials() re-runs at the start
# of every level build, so clobbering the shared handles here is local to this
# map. Returns the brick material, which the caller passes around by hand.
func _roof_materials() -> StandardMaterial3D:
	_mat_keep = _tex_surf(Tex.panels(17, Color(0.36, 0.35, 0.39), 6, 5, 0.60), 0.145, 0.02, 0.95)
	_mat_stone = _tex_surf(Tex.blocks(88, Color(0.52, 0.50, 0.45), Color(0.34, 0.33, 0.31),
		3, 2, 0.10, 0.11, 0.30, 0.0), 0.55)
	_mat_metal = _tex_surf(Tex.ribbed(63, Color(0.30, 0.29, 0.27), 9, Color(0.38, 0.19, 0.09)), 0.62, 0.62, 1.0)
	_mat_wood = _tex_surf(Tex.blocks(120, Color(0.42, 0.29, 0.18), Color(0.16, 0.12, 0.09),
		5, 1, 0.18, 0.06, 0.28, 0.0), 0.42)
	_roof_deck = _tex_surf(Tex.gravel(9, Color(0.22, 0.22, 0.24), Color(0.50, 0.47, 0.44), 5), 0.40, 0.0, 1.1)
	_roof_trim = {
		"dark": _surf(Color(0.07, 0.07, 0.08), 0.55, 0.6, 1.0),
		"glass": Build.mat({albedo_color = Color(0.03, 0.045, 0.06), metallic = 0.2, roughness = 0.12,
			emission_enabled = true, emission = Color(0.55, 0.66, 0.8), emission_energy_multiplier = 0.12}),
		"lamp": Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(1.0, 0.8, 0.5)}),
	}
	return _tex_surf(Tex.blocks(41, Color(0.42, 0.27, 0.22), Color(0.33, 0.31, 0.29), 14, 7), 0.30)

func _surf(col: Color, rough: float, metallic: float, uv: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	Build.props(m, {
		albedo_color = col, roughness = rough, metallic = metallic, normal_enabled = true,
		normal_texture = _norm, normal_scale = 0.85, uv1_triplanar = true, uv1_world_triplanar = true,
		uv1_scale = Vector3(uv, uv, uv),
	})
	_macro(m)
	return m

func _build_environment(with_ground := true, nav_aabb := AABB(Vector3(-165.0, -5.0, -165.0), Vector3(330.0, 64.0, 330.0))) -> void:
	var sun := DirectionalLight3D.new()
	Build.props(sun, {
		rotation = Vector3(deg_to_rad(-7.0), deg_to_rad(95.0), 0.0), light_color = Color(1.0, 0.72, 0.52),
		light_energy = 0.9, light_angular_distance = 1.2, shadow_enabled = true,
		directional_shadow_max_distance = 260.0,
	})
	add_child(sun)

	# Cool, shadowless sky-fill from the opposite side so the sun's long shadows
	# don't read as pure black (simulates pre-dawn sky/bounce light).
	var fill := DirectionalLight3D.new()
	Build.props(fill, {
		rotation = Vector3(deg_to_rad(-55.0), deg_to_rad(-130.0), 0.0), light_color = Color(0.55, 0.63, 0.85),
		light_energy = 0.7, shadow_enabled = false,
	})
	add_child(fill)

	# A little overhead skylight fill as well, to lift downward-facing surfaces.
	var fill_top := DirectionalLight3D.new()
	Build.props(fill_top, {
		rotation = Vector3(deg_to_rad(-88.0), 0.0, 0.0), light_color = Color(0.50, 0.58, 0.78),
		light_energy = 0.45, shadow_enabled = false,
	})
	add_child(fill_top)

	var sky_mat := ProceduralSkyMaterial.new()
	Build.props(sky_mat, {
		sky_top_color = Color(0.12, 0.15, 0.27), sky_horizon_color = Color(0.58, 0.45, 0.42),
		ground_bottom_color = Color(0.08, 0.08, 0.10), ground_horizon_color = Color(0.24, 0.22, 0.24),
		sun_angle_max = 12.0, sky_energy_multiplier = 0.8,
	})
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky, ambient_light_source = Environment.AMBIENT_SOURCE_SKY,
		ambient_light_energy = 0.85, reflected_light_source = Environment.REFLECTION_SOURCE_SKY,
		tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.4, tonemap_white = 6.0,
		ssao_enabled = true, ssao_radius = 1.2, ssao_intensity = 0.9, ssao_power = 1.2, glow_enabled = true,
		glow_intensity = 0.5, glow_strength = 1.0, glow_bloom = 0.18,
		glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT, fog_enabled = true,
		fog_light_color = Color(0.32, 0.35, 0.46), fog_density = 0.0017, fog_sky_affect = 0.35,
		fog_aerial_perspective = 0.6,
		# volumetric haze for that vast, hazy, looming atmosphere + soft light shafts
		volumetric_fog_enabled = true, volumetric_fog_density = 0.018,
		volumetric_fog_albedo = Color(0.58, 0.60, 0.70), volumetric_fog_length = 140.0,
		volumetric_fog_ambient_inject = 0.4, adjustment_enabled = true, adjustment_brightness = 1.04,
		adjustment_contrast = 1.06, adjustment_saturation = 1.0,
	})
	_add_env(env)

	# only bake nav over the playable area, not the whole (much larger) ground
	_new_navregion(nav_aabb)

	if with_ground:
		_add_box(Vector3(600.0, 1.0, 600.0), Vector3(0.0, -0.5, 0.0), _mat_dirt, 0.0)
	# invisible boundary walls at the forest edge so you can't walk off the map
	var be := 296.0
	var bh := 50.0
	_add_barrier(Vector3(2.0 * be, bh, 2.0), Vector3(0.0, bh * 0.5, be))
	_add_barrier(Vector3(2.0 * be, bh, 2.0), Vector3(0.0, bh * 0.5, -be))
	_add_barrier(Vector3(2.0, bh, 2.0 * be), Vector3(be, bh * 0.5, 0.0))
	_add_barrier(Vector3(2.0, bh, 2.0 * be), Vector3(-be, bh * 0.5, 0.0))

# Invisible collision-only wall (level boundary).
func _add_barrier(size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	add_child(body)

# Every box and cylinder a map puts down goes through these two. In order: a
# box inside an open drop-pod roof hole is cut round it (_hole_box); while a
# FortKit batch is building (_fk) the piece is merged into it; anything else is
# its own node: a static body under the navmesh when it collides, a bare mesh when not.
# The wrappers below (_add_box, _add_box3, _solid_box, _deco, _add_cyl,
# _static_cyl, _add_cone, _deco_cyl) are the shapes the builders call.
func _box_at(size: Vector3, xf: Transform3D, mat: Material, collide := true, shadow := true) -> void:
	if _hole_box(size, xf, mat, collide, -1.0, shadow):
		return
	if _fk != null:
		_fk.box(size, xf, mat, collide, -1.0, shadow)
	else:
		_box_node(size, xf, mat, collide, _navregion if collide else self, shadow)

# r0 is the bottom radius, r1 the top.
func _cyl_at(r0: float, r1: float, h: float, xf: Transform3D, mat: Material, collide := true, seg := 16, shadow := true) -> void:
	if _fk != null:
		_fk.cyl(r0, r1, h, xf, mat, collide, seg, shadow)
		return
	var cm := CylinderMesh.new()
	Build.props(cm, {bottom_radius = r0, top_radius = r1, height = h, material = mat})
	var mesh := MeshInstance3D.new()
	mesh.mesh = cm
	if not shadow:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not collide:
		mesh.transform = xf
		add_child(mesh)
		return
	var body := StaticBody3D.new()
	body.transform = xf
	body.add_child(mesh)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = maxf(r0, r1)
	sh.height = h
	cs.shape = sh
	body.add_child(cs)
	_navregion.add_child(body)

# A transform from euler angles in degrees (the builders' rot_deg) and a position.
static func _euler_xf(rot_deg: Vector3, pos: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos)

func _add_box(box_size: Vector3, pos: Vector3, mat: StandardMaterial3D, rot_y := 0.0) -> void:
	_box_at(box_size, Transform3D(Basis(Vector3.UP, rot_y), pos), mat, true, true)

func _add_cyl(radius: float, height: float, pos: Vector3, mat: StandardMaterial3D) -> void:
	_cyl_at(radius, radius, height, Transform3D(Basis.IDENTITY, pos), mat, true, 16, true)

func _add_cone(br: float, tr: float, h: float, pos: Vector3, mat: StandardMaterial3D) -> void:
	_cyl_at(br, tr, h, Transform3D(Basis.IDENTITY, pos), mat, false)

func _bake_nav() -> void:
	_nav_baking = true
	_navregion.bake_navigation_mesh(true)   # on a worker thread: the load never blocks on the bake

func _on_nav_baked() -> void:
	_nav_baking = false
	_settle_spawns()

# Men nudged off a crowded spot at the muster were set down before the navmesh
# was baked, with nothing to say whether the floor there could be walked: once
# it is up (the map takes it a physics frame or two after the bake), a man on
# foot standing more than a metre off it is set on the nearest point of it, if
# that is near (2026-11-17: the muster had put men in the Cathedral's stair
# bases and the Shoreline's cliff toe, where they stood all wave). Sentries and
# marksmen hold posts that may be off it; gargoyles and drones fly.
func _settle_spawns() -> void:
	if not is_inside_tree():
		return
	var map := get_world_3d().navigation_map
	var it := NavigationServer3D.map_get_iteration_id(map)
	for i in 30:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		var now := NavigationServer3D.map_get_iteration_id(map)
		if now != it and now > 0:
			break
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is CharacterBody3D) or b.get("is_boss") == true or not str(b.get_script().resource_path).ends_with("bot.gd"):
			continue
		if b.get("is_sentry") == true or b.get("is_sniper") == true or b.get("is_gargoyle") == true or b.get("is_drone") == true:
			continue
		var p: Vector3 = (b as Node3D).global_position
		var q := NavigationServer3D.map_get_closest_point(map, p)
		var off := Vector2(q.x - p.x, q.z - p.z).length()
		if (off > 1.0 or absf(q.y - p.y) > 1.5) and q.distance_to(p) < 6.0:
			if OS.has_environment("SETTLE_LOG"):
				print("SETTLE %s from %s to %s" % [str(b.get("_kind")), str(p.snapped(Vector3.ONE * 0.1)), str(q.snapped(Vector3.ONE * 0.1))])
			(b as Node3D).global_position = q + Vector3(0.0, 0.1, 0.0)

# =========================== LEVEL 0: THE STRONGHOLD ============================
# A castle long past its time on a plain under mountains: concentric curtain
# walls, bastions and towers round a keep, a camp, a ruin's dressing over all of
# it (_fort_ruin, _fort_modern), hills (_fort_hills). The level is built by
# _build_fort_level; the castle itself by _build_fort (below, "the castle").

func _build_fort_level() -> void:
	_setup_input()
	_build_materials()
	_fort_materials()
	# nav only covers the playable southern strip + approach (the rest is sheared);
	# the ground is its own, sculpted (_fort_ground: the field lies below the castle)
	_build_environment(false, AABB(Vector3(-165.0, -9.0, 25.0), Vector3(330.0, 68.0, 150.0)))
	_fort_ground()
	_fort_atmosphere()
	# every block of the fortress is merged by material into a few meshes
	_fk = FortKit.new(_navregion)
	_build_fort()
	_fort_grounds()
	_fort_relief()
	_fort_camp()
	_fort_ruin()
	_fk.commit(self)
	_fk = null
	_fort_forest()
	_fort_rocks()
	_fort_hills()
	_fort_grass()
	# (its sculpted ground cut the field into enough small pieces that two baked edges can land in one merge slot, as on Breachsite)
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(get_world_3d().navigation_map, 0.001)
	_bake_nav()
	# You come at it from outside now: the besiegers' camp at the edge of the
	# wood, behind a mantlet, the road running up to the gatehouse and the whole
	# fortress standing over it. (It used to drop you at the bonfire in the
	# middle of the outer bailey, with half the garrison in arm's reach.)
	_spawn_player(Vector3(-6.0, FORT_CAMP_Y + 1.5, 147.0), 0.0)
	_spawn_bots()
	_build_hud()
	_start_music()

# ---- the lie of the land (2026-11-29, asked for: "make castle much less flat,
# it still looks like an early map") ----
# The castle keeps its ground: everything inside FORT_BERM (its walls and their
# scarps, a berm round them) stands at 0 as it was built. Round it a dry ditch
# (its sides walkable), a lip past it, and from there the glacis falls away to
# the field, FORT_FIELD under the castle's feet, rolling, with knolls
# (FORT_KNOLLS) and the besiegers' camp on a terrace of its own (FORT_CAMP);
# far out it climbs to meet the hills. The ravelin stands up out of the ditch on
# its own foundation (_ravelin). Everything on the field is set on it
# (_fort_h): the camp (its batch laid in a frame FORT_CAMP_Y down), the rocks,
# the wood, the grass, the road, the wrecks and signs, the garrison's spots
# (_pool), the pod's landing grounds (POD_SITES, POD_ARRIVE).
const FORT_BERM := 103.5
const FORT_FIELD := -5.0
const FORT_CAMP := Rect2(-56.0, 130.0, 100.0, 36.0)     # x -56..44, z 130..166
const FORT_CAMP_Y := -4.5
const FORT_FLATS := [[Vector2(-133.0, 130.0), 9.0], [Vector2(122.0, 163.0), 9.0]]   # the pod's landing grounds, at FORT_CAMP_Y
const FORT_KNOLLS := [[Vector2(-78.0, 142.0), 15.0, 4.2], [Vector2(66.0, 130.0), 12.0, 3.4], [Vector2(-132.0, 62.0), 17.0, 4.0],
	[Vector2(134.0, 44.0), 15.0, 4.4], [Vector2(118.0, 118.0), 12.0, 3.0], [Vector2(-112.0, -40.0), 18.0, 5.0], [Vector2(96.0, -130.0), 20.0, 5.5]]
var _fort_nz: FastNoiseLite

func _fort_h(x: float, z: float) -> float:
	var dx := maxf(absf(x) - FORT_BERM, 0.0)
	var dz := maxf(absf(z) - FORT_BERM, 0.0)
	var d := sqrt(dx * dx + dz * dz)
	# (and round the corner bastions, diamonds 17 m from the middle to the point,
	# which stand out past the berm: the ditch follows them, never under them)
	d = minf(d, maxf(absf(absf(x) - 97.0) + absf(absf(z) - 97.0) - 19.0, 0.0) * 0.7071)
	if d <= 0.0:
		return 0.0
	if _fort_nz == null:
		_fort_nz = FastNoiseLite.new()
		Build.props(_fort_nz, {seed = 1709, frequency = 0.022, fractal_octaves = 3})
	# the ditch (2.2 m deep, its sides under 30 degrees), the lip past it, the glacis down to the field
	var h := -2.2 * smoothstep(1.0, 5.5, d) * (1.0 - smoothstep(8.5, 13.0, d))
	h += 0.8 * smoothstep(11.0, 14.0, d) * (1.0 - smoothstep(14.0, 19.0, d))
	h += FORT_FIELD * smoothstep(15.0, 46.0, d)
	h += (_fort_nz.get_noise_2d(x, z) * 1.7 + _fort_nz.get_noise_2d(x * 3.3 + 41.0, z * 3.3) * 0.45) * smoothstep(22.0, 52.0, d)
	var q := Vector2(x, z)
	for k: Array in FORT_KNOLLS:
		var u := clampf(q.distance_to(k[0]) / float(k[1]), 0.0, 1.0)
		h += float(k[2]) * (1.0 - u * u) * (1.0 - u * u)
	# far out, up to the hills' feet (their ground is -2 at 290)
	h = lerpf(h, -2.0, smoothstep(200.0, 290.0, q.length()))
	# the camp's terrace and the pod's grounds, level
	var cdx := maxf(maxf(FORT_CAMP.position.x - x, x - FORT_CAMP.end.x), 0.0)
	var cdz := maxf(maxf(FORT_CAMP.position.y - z, z - FORT_CAMP.end.y), 0.0)
	h = lerpf(FORT_CAMP_Y, h, smoothstep(0.0, 9.0, sqrt(cdx * cdx + cdz * cdz)))
	for f: Array in FORT_FLATS:
		h = lerpf(FORT_CAMP_Y, h, smoothstep(float(f[1]), float(f[1]) + 7.0, q.distance_to(f[0])))
	return h

# Inside the walls (the same day): the yards were flat. The middle wall's
# battlements have come down in two places into the outer bailey, heaps a man
# climbs (_fort_heap); the inner ward has two gun platforms raised in it, earth
# behind stone, ramps up to them, a breastwork along the top (_fort_platform).
func _fort_relief() -> void:
	_fort_heap(Vector3(-45.0, 0.0, 75.5), Vector2(5.5, 3.2), 2.6, 811)
	_fort_heap(Vector3(46.0, 0.0, 76.0), Vector2(5.0, 3.0), 2.2, 812)
	_fort_platform(Rect2(-35.0, 49.0, 10.0, 8.0), 2.2)
	_fort_platform(Rect2(25.0, 49.0, 10.0, 8.0), 1.8)

# Fallen masonry heaped `h` high round `c`: walked on as terraces of no more
# than 0.42 m (unseen), seen as a heap of rock and the wall's dressed stones
# and merlons tumbled over it.
func _fort_heap(c: Vector3, half: Vector2, h: float, sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var steps := maxi(1, int(ceil(h / 0.42)))
	for k in steps:
		var t := float(k) / float(steps)
		var y := h * float(k + 1) / float(steps)
		var sx := lerpf(half.x, half.x * 0.22, pow(t, 0.85))
		var sz := lerpf(half.y, half.y * 0.22, pow(t, 0.85))
		_fk.collide_box(Vector3(sx * 2.0, y, sz * 2.0), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)), c + Vector3(0.0, y * 0.5, 0.0)))
	var big := FortKit.rock(sd, Vector3.ONE).surface_get_arrays(0)
	_fk.arrays(big, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(half.x * 2.05, h * 1.85, half.y * 2.05)), c), _fm["rock"])
	for k in int(clampf(half.x * half.y * 0.7, 8.0, 30.0)):
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * 0.95
		var p := c + Vector3(cos(a) * half.x * rr, h * (1.0 - rr * rr) * 0.9, sin(a) * half.y * rr)
		var s := rng.randf_range(0.5, 1.2)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.8, 0.8), rng.randf() * TAU, rng.randf_range(-0.8, 0.8)))
		_fk.box(Vector3(s * 1.4, s * 0.55, s * 0.8), Transform3D(b, p), _mat_stone if rng.randf() < 0.75 else _fm["moss"], false, 0.06)

# A gun platform over `r`, `h` high: earth behind a battered stone face, a
# coping, a ramp up from the north and the south, a breastwork of stone along
# its east and west edges to fire over.
func _fort_platform(r: Rect2, h: float) -> void:
	var c := r.get_center()
	_box_at(Vector3(r.size.x, h, r.size.y), Transform3D(Basis.IDENTITY, Vector3(c.x, h * 0.5, c.y)), _mat_stone)
	_fk.box(Vector3(r.size.x + 0.3, 0.22, r.size.y + 0.3), Transform3D(Basis.IDENTITY, Vector3(c.x, h - 0.08, c.y)), _fm["trim"], false, 0.05)
	_fk.box(Vector3(r.size.x - 0.4, 0.06, r.size.y - 0.4), Transform3D(Basis.IDENTITY, Vector3(c.x, h + 0.03, c.y)), _fm["court"], false, 0.0, false)
	for sx in [-1.0, 1.0]:
		_fk.box(Vector3(0.6, 0.85, r.size.y - 1.0), Transform3D(Basis.IDENTITY, Vector3(c.x + sx * (r.size.x * 0.5 - 0.3), h + 0.42, c.y)), _mat_stone, true, 0.06)
	var run := h / tan(deg_to_rad(22.0))
	for sz in [-1.0, 1.0]:
		var top := Vector3(c.x, h, c.y + sz * r.size.y * 0.5)
		var foot := top + Vector3(0.0, -h, sz * run)
		var d := top - foot
		var rot := Vector3(rad_to_deg(-atan2(d.y, Vector2(d.x, d.z).length())), rad_to_deg(atan2(d.x, d.z)), 0.0)
		_add_box3(Vector3(4.0, 0.3, d.length() + 0.4), foot + d * 0.5 - Vector3(0.0, 0.15, 0.0), rot, _mat_stone)
		_stair_base(foot, top, 3.8, _mat_stone)

# The ground: one sheet 600 m across on _fort_h (the castle's part of it level at
# 0), its collision over the playable part and a margin.
func _fort_ground() -> void:
	const STEP := 2.0
	const HALF := 300.0
	var n := int(2.0 * HALF / STEP) + 1
	var v := PackedVector3Array()
	v.resize(n * n)
	for j in n:
		for i in n:
			var x := -HALF + float(i) * STEP
			var z := -HALF + float(j) * STEP
			v[j * n + i] = Vector3(x, _fort_h(x, z), z)
	var nm := PackedVector3Array()
	nm.resize(v.size())
	for j in n:
		for i in n:
			var hl := v[j * n + maxi(i - 1, 0)].y
			var hr := v[j * n + mini(i + 1, n - 1)].y
			var hd := v[maxi(j - 1, 0) * n + i].y
			var hu := v[mini(j + 1, n - 1) * n + i].y
			nm[j * n + i] = Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized()
	var idx := PackedInt32Array()
	var faces := PackedVector3Array()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			var b := a + 1
			var c := a + n
			var d := c + 1
			idx.append_array([a, b, c, b, d, c])
			var mid := (v[a] + v[d]) * 0.5
			if absf(mid.x) < 175.0 and mid.z > -110.0 and mid.z < 180.0:
				faces.append_array([v[a], v[b], v[c], v[b], v[d], v[c]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nm
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	am.surface_set_material(0, _mat_dirt)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	cs.shape = shape
	body.add_child(cs)
	_navregion.add_child(body)

# ---- the ruin (2026-11-03) ----
# The Stronghold is very old now, and nobody holds it. Same walls, same ways
# through: what has changed is time. Moss and the wet run down every face,
# fallen stones lie at the feet of the walls, saplings have rooted on the walk,
# water stands in the yards. And the world it outlived has left its marks:
# warning signs on the road, a car left to rust, dead floodlights on the
# bastions, scaffolding on the keep somebody once meant to save, a mast and a
# line of pylons on the mountains. And it rains.

const FORT_WALL_FACES := [
	# [along_x, fixed (the face's plane), lo, hi, top, out (+1/-1: the face's normal along its axis), skip ranges,
	#  how far out its foot is (past a battered scarp)]
	[true, 94.1, -90.0, 90.0, 20.0, 1.0, [[-5.0, 5.0], [-36.5, -27.5], [27.5, 36.5]], 7.4],    # outer south wall, its field face
	[true, 89.9, -88.0, 88.0, 20.0, -1.0, [[-5.0, 5.0], [-36.5, -27.5], [27.5, 36.5]], 0.3],   # ...its bailey face
	[true, 69.6, -66.0, 66.0, 15.0, 1.0, [[-4.5, 4.5], [-32.0, -24.0], [24.0, 32.0]], 5.4],    # middle south wall, outer bailey face
	[true, 66.4, -64.0, 64.0, 15.0, -1.0, [[-4.5, 4.5], [-32.0, -24.0], [24.0, 32.0]], 0.3],   # ...its inner face
	[true, 41.6, -95.0, 95.0, 24.0, 1.0, [], 0.3],                                             # the shear wall
	[false, 89.9, 44.0, 88.0, 20.0, -1.0, [], 0.3],                                            # outer east wall, inside
	[false, -89.9, 44.0, 88.0, 20.0, 1.0, [], 0.3],                                            # outer west wall, inside
	[false, 66.4, 43.0, 64.0, 15.0, -1.0, [], 0.3],                                            # middle east wall, inside
	[false, -66.4, 43.0, 64.0, 15.0, 1.0, [], 0.3],                                            # middle west wall, inside
]

func _fort_ruin() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 51177
	var moss: Material = _fm["moss"]
	var stain: Material = _fm["stain"]
	# moss and the wet down the faces: from the wall top, long and narrow
	for f in FORT_WALL_FACES:
		var along_x: bool = f[0]
		var fixed: float = f[1]
		var lo: float = f[2]
		var hi: float = f[3]
		var top: float = f[4]
		var out: float = f[5]
		var a := lo
		while a < hi:
			a += rng.randf_range(2.2, 6.5)
			var skip := false
			for s: Array in f[6]:
				if a > float(s[0]) - 1.0 and a < float(s[1]) + 1.0:
					skip = true
			if skip or a > hi:
				continue
			var w := rng.randf_range(0.7, 2.4)
			var h := rng.randf_range(2.5, top * 0.65)
			var mat: Material = moss if rng.randf() < 0.55 else stain
			var c := Vector3(a, top - h * 0.5 - rng.randf_range(0.0, 0.6), fixed + out * 0.02) if along_x else Vector3(fixed + out * 0.02, top - h * 0.5 - rng.randf_range(0.0, 0.6), a)
			var sz := Vector3(w, h, 0.03) if along_x else Vector3(0.03, h, w)
			_fk.box(sz, Transform3D(Basis.IDENTITY, c), mat, false, 0.0, false)
			if rng.randf() < 0.35:                       # a second, shorter run beside it
				var c2 := c + (Vector3(w * 0.6, h * 0.25, 0.0) if along_x else Vector3(0.0, h * 0.25, w * 0.6))
				_fk.box(Vector3(w * 0.6, h * 0.5, 0.032) if along_x else Vector3(0.032, h * 0.5, w * 0.6), Transform3D(Basis.IDENTITY, c2), mat, false, 0.0, false)
	# fallen stone along the feet of the walls, where nobody walks
	var shards := [FortKit.rock(61, Vector3(1.0, 0.6, 0.8)), FortKit.rock(73, Vector3(0.9, 0.5, 1.1))]
	var xfs := [[], []]
	for f in FORT_WALL_FACES:
		var along_x: bool = f[0]
		var fixed: float = f[1]
		var out: float = f[5]
		var a: float = f[2]
		while a < float(f[3]):
			a += rng.randf_range(0.6, 2.4)
			var skip := false
			for s: Array in f[6]:
				if a > float(s[0]) - 0.5 and a < float(s[1]) + 0.5:
					skip = true
			if skip:
				continue
			var d := out * (float(f[7]) + rng.randf_range(0.0, 1.4))
			var p := Vector3(a, 0.0, fixed + d) if along_x else Vector3(fixed + d, 0.0, a)
			var s := rng.randf_range(0.18, 0.55)
			xfs[rng.randi() % 2].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.4, 0.4)).scaled(Vector3(s, s, s)), p + Vector3(0.0, s * 0.15, 0.0)))
	for k in 2:
		(shards[k] as ArrayMesh).surface_set_material(0, _mat_stone)
		var mm := MultiMesh.new()
		Build.props(mm, {
			transform_format = MultiMesh.TRANSFORM_3D, mesh = shards[k],
			instance_count = (xfs[k] as Array).size(),
		})
		for i in mm.instance_count:
			mm.set_instance_transform(i, xfs[k][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)
	# saplings rooted in the wall walks and on the bastions
	var sap := FortKit.pine(91, 3.0, _fm["bark"], _fm["needles"])
	var sx := []
	for p in [Vector3(-71.0, 20.0, 92.0), Vector3(12.0, 20.0, 92.3), Vector3(58.0, 20.0, 91.8), Vector3(-20.0, 15.0, 68.2),
			Vector3(47.0, 15.0, 68.0), Vector3(92.0, 20.0, 60.0), Vector3(-92.0, 20.0, 74.0), Vector3(102.0, 28.6, 92.0),
			Vector3(-92.0, 28.6, 102.0), Vector3(-38.0, 24.0, 40.2), Vector3(31.0, 24.0, 40.6), Vector3(73.0, 24.0, 40.4)]:
		var s := rng.randf_range(0.55, 1.1)
		sx.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.FORWARD, rng.randf_range(-0.25, 0.25)).scaled(Vector3(s, s, s)), p))
	var smm := MultiMesh.new()
	Build.props(smm, {transform_format = MultiMesh.TRANSFORM_3D, mesh = sap, instance_count = sx.size()})
	for i in sx.size():
		smm.set_instance_transform(i, sx[i])
	var smi := MultiMeshInstance3D.new()
	smi.multimesh = smm
	add_child(smi)
	# water standing in the yards and on the road
	var pud: Material = _fm["puddle"]
	for i in 46:
		var p := Vector3(rng.randf_range(-86.0, 86.0), 0.035, rng.randf_range(44.0, 88.0)) if i < 30 else Vector3(rng.randf_range(-5.0, 5.0), 0.06, rng.randf_range(96.0, 134.0))
		if i < 30 and absf(p.z - 68.0) < 3.5:
			continue
		var r := rng.randf_range(0.7, 2.4)
		_fk.cyl(r, r, 0.012, Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 1.0, rng.randf_range(0.5, 0.9))).rotated(Vector3.UP, rng.randf() * TAU), p), pud, false, 18, false)
	_fort_modern(rng)

# What the modern world left: signs, a car, dead floodlights, scaffolding on
# the keep, and out on the mountains a mast and a line of pylons.
func _fort_modern(rng: RandomNumberGenerator) -> void:
	var rust: Material = _fm["rust"]
	var conc: Material = _fm["concrete"]
	# warning signs where the road comes up to the walls
	for s in [[Vector3(-8.5, 0.0, 131.0), 0.25], [Vector3(8.5, 0.0, 129.5), -0.2], [Vector3(-6.4, 0.0, 97.5), 0.1]]:
		var at: Vector3 = s[0]
		at.y = _fort_h(at.x, at.z)
		var b := Basis(Vector3.UP, float(s[1]))
		_fk.box(Vector3(0.1, 2.2, 0.1), Transform3D(b.rotated(Vector3.FORWARD, rng.randf_range(-0.08, 0.08)), at + Vector3(0.0, 1.1, 0.0)), rust, false, 0.0)
		_fk.box(Vector3(1.6, 1.0, 0.04), Transform3D(b, at + Vector3(0.0, 2.0, 0.06)), _fm["sign"], false, 0.0)
		var l := Label3D.new()
		Build.props(l, {
			text = "DANGER\nUNSAFE STRUCTURE\nNO ENTRY", font = Hud.display(2), font_size = 42,
			pixel_size = 0.0042, modulate = Color(0.62, 0.1, 0.07), outline_size = 0,
			transform = Transform3D(b, at + Vector3(0.0, 2.0, 0.09)),
		})
		add_child(l)
	# a car left at the roadside long ago, on its rims, the paint gone to rust
	for c in [[Vector3(-19.0, 0.0, 124.0), 0.5], [Vector3(64.0, 0.0, 128.0), -1.2]]:
		var at: Vector3 = c[0]
		at.y = _fort_h(at.x, at.z)
		var b := Basis(Vector3.UP, float(c[1])).rotated(Vector3.BACK, 0.05)
		_fk.box(Vector3(1.8, 0.75, 4.4), Transform3D(b, at + Vector3(0.0, 0.62, 0.0)), rust, true, 0.12)
		_fk.box(Vector3(1.55, 0.6, 2.2), Transform3D(b, at + b * Vector3(0.0, 1.27, -0.2)), rust, false, 0.15)
		_fk.box(Vector3(1.45, 0.42, 2.0), Transform3D(b, at + b * Vector3(0.0, 1.3, -0.2)), _fm["dark"], false, 0.0)   # no glass left
		for wx in [-0.92, 0.92]:
			for wz in [-1.35, 1.35]:
				_fk.cyl(0.33, 0.33, 0.22, Transform3D(b * Basis(Vector3.BACK, PI * 0.5), at + b * Vector3(wx, 0.3, wz)), _fm["dark"], false, 10)
	# dead floodlights on the south bastions, a cable hanging off each
	for bx in [-97.0, 97.0]:
		var base := Vector3(bx, 28.6, 97.0)
		_fk.box(Vector3(0.35, 9.0, 0.35), Transform3D(Basis.IDENTITY, base + Vector3(0.0, 4.5, 0.0)), rust, false, 0.0)
		for y in [2.0, 4.5, 7.0]:
			_fk.box(Vector3(1.1, 0.08, 0.08), Transform3D(Basis(Vector3.UP, 0.6), base + Vector3(0.0, y, 0.0)), rust, false, 0.0)
		_fk.box(Vector3(2.6, 0.12, 0.3), Transform3D(Basis.IDENTITY, base + Vector3(0.0, 9.0, 0.0)), rust, false, 0.0)
		for lx in [-1.0, 0.0, 1.0]:
			var lamp := Transform3D(Basis(Vector3.RIGHT, -0.45), base + Vector3(lx, 9.35, 0.25))
			_fk.box(Vector3(0.7, 0.5, 0.25), lamp, rust, false, 0.04)
			_fk.box(Vector3(0.6, 0.4, 0.02), lamp.translated_local(Vector3(0.0, 0.0, 0.13)), _fm["dark"], false, 0.0)
		_fk.cyl(0.03, 0.03, 8.0, Transform3D(Basis(Vector3.BACK, 0.12), base + Vector3(0.3, 4.6, -0.2)), _fm["dark"], false, 4)
	# scaffolding on the keep's south face, over the shear wall: rusted tubes,
	# planks gone grey, a tarp torn off one bay
	for xi in 6:
		var x := -8.75 + float(xi) * 3.5
		_fk.box(Vector3(0.1, 26.0, 0.1), Transform3D(Basis.IDENTITY, Vector3(x, 32.0, 12.9)), rust, false, 0.0)
		_fk.box(Vector3(0.1, 26.0, 0.1), Transform3D(Basis.IDENTITY, Vector3(x, 32.0, 14.3)), rust, false, 0.0)
	for yi in 7:
		var y := 21.0 + float(yi) * 3.8
		for z in [12.9, 14.3]:
			_fk.box(Vector3(17.6, 0.08, 0.08), Transform3D(Basis.IDENTITY, Vector3(0.0, y, z)), rust, false, 0.0)
		if yi % 2 == 1:
			_fk.box(Vector3(16.5, 0.06, 1.3), Transform3D(Basis.IDENTITY, Vector3(0.0, y + 0.05, 13.6)), _mat_wood, false, 0.0)
	_fk.box(Vector3(3.4, 7.0, 0.04), Transform3D(Basis(Vector3.FORWARD, 0.06), Vector3(-3.5, 35.5, 14.45)), _fm["tarp"], false, 0.0, false)
	# a line of pylons over the mountains north and east, and a mast on a peak
	# with its red light still blinking
	var pyl: Array = [Vector2(-560.0, -300.0), Vector2(-330.0, -360.0), Vector2(-110.0, -400.0), Vector2(120.0, -390.0),
		Vector2(340.0, -330.0), Vector2(520.0, -200.0)]
	var tops: Array = []
	for q: Vector2 in pyl:
		var g := _fort_hill_h(q)
		var at := Vector3(q.x, g - 2.0, q.y)
		var face := Basis(Vector3.UP, atan2(q.x, q.y))
		for k in 4:
			var lean := Basis(Vector3.UP, PI * 0.5 * float(k) + PI * 0.25).rotated(Vector3.UP, 0.0)
			_fk.box(Vector3(0.8, 46.0, 0.8), Transform3D(face * lean * Basis(Vector3.RIGHT, 0.09), at + face * lean * Vector3(0.0, 23.0, 3.4)), rust, false, 0.0, false)
		for y in [14.0, 26.0, 36.0]:
			_fk.box(Vector3(9.0 - y * 0.12, 0.5, 9.0 - y * 0.12), Transform3D(face, at + Vector3(0.0, y, 0.0)), rust, false, 0.0, false)
		_fk.box(Vector3(22.0, 0.8, 1.0), Transform3D(face, at + Vector3(0.0, 40.0, 0.0)), rust, false, 0.0, false)
		tops.append(at + face * Vector3(-10.5, 39.0, 0.0))
		tops.append(at + face * Vector3(10.5, 39.0, 0.0))
	for i in range(0, tops.size() - 2, 2):
		for side in 2:
			_fort_cable(tops[i + side], tops[i + 2 + side], 14.0)
	var mq := Vector2(-260.0, 330.0)
	var mg := _fort_hill_h(mq)
	_fk.box(Vector3(1.2, 60.0, 1.2), Transform3D(Basis.IDENTITY, Vector3(mq.x, mg + 28.0, mq.y)), rust, false, 0.0, false)
	for y in [20.0, 38.0, 52.0]:
		_fk.box(Vector3(5.0, 0.4, 0.4), Transform3D(Basis(Vector3.UP, 0.4), Vector3(mq.x, mg + y, mq.y)), rust, false, 0.0, false)
	var beacon := MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 1.4
	bs.height = 2.8
	var bm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(1.0, 0.12, 0.08),
	})
	bs.material = bm
	beacon.mesh = bs
	beacon.position = Vector3(mq.x, mg + 59.0, mq.y)
	add_child(beacon)
	var tw := beacon.create_tween().set_loops()
	tw.tween_property(beacon, "visible", false, 0.0).set_delay(0.35)
	tw.tween_property(beacon, "visible", true, 0.0).set_delay(1.6)
	# a lamp post by the road at the edge of the camp, leaning, its head long dark
	var post := Transform3D(Basis(Vector3.BACK, 0.12), Vector3(-7.2, 3.0, 137.5))
	_fk.box(Vector3(0.6, 0.5, 0.6), Transform3D(Basis.IDENTITY, Vector3(-7.0, 0.25, 137.5)), conc, false, 0.05)
	_fk.cyl(0.09, 0.12, 6.0, post, rust, false, 8)
	_fk.box(Vector3(1.4, 0.12, 0.3), post.translated_local(Vector3(0.6, 3.0, 0.0)), rust, false, 0.0)
	_fk.box(Vector3(0.5, 0.18, 0.32), post.translated_local(Vector3(1.25, 2.9, 0.0)), _fm["dark"], false, 0.03)

# A cable hung between two points, sagging `sag` at its middle, in short straight runs.
func _fort_cable(a: Vector3, b: Vector3, sag: float) -> void:
	var n := 10
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		var p := a.lerp(b, t) - Vector3(0.0, sag * 4.0 * t * (1.0 - t), 0.0)
		var mid := (prev + p) * 0.5
		var d := p - prev
		_fk.box(Vector3(0.12, 0.12, d.length()), Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), mid), _fm["dark"], false, 0.0, false)
		prev = p

# The fortress's stone, wood and earth: baked textures in place of the flat
# colours every surface here used to be. (_build_materials re-runs at the start
# of every level, so swapping the shared handles is local to this map.)
func _fort_materials() -> void:
	# (centuries on: the stone gone grey-green with lichen and dark with the wet,
	# the timber silvered and rotting, the iron all rust)
	_mat_stone = _tex_surf(Tex.blocks(301, Color(0.45, 0.46, 0.41), Color(0.27, 0.29, 0.25), 6, 3, 0.24, 0.03, 0.55, 0.5), 0.16)
	_mat_stone.roughness = 0.62
	_mat_keep = _tex_surf(Tex.blocks(302, Color(0.39, 0.4, 0.39), Color(0.25, 0.27, 0.26), 6, 3, 0.2, 0.03, 0.6, 0.5), 0.17)
	_mat_keep.roughness = 0.62
	_mat_wood = _tex_surf(Tex.planks(303, Color(0.2, 0.19, 0.17), Color(0.05, 0.05, 0.045), 7, 1), 0.42)
	_mat_dirt = _tex_surf(Tex.turf(304, Color(0.2, 0.27, 0.13), Color(0.21, 0.18, 0.14), 0.8), 0.14, 0.0, 1.0)
	_mat_metal = _tex_surf(Tex.gunmetal(305), 0.9, 0.7, 0.6)
	_mat_metal.albedo_color = Color(0.4, 0.26, 0.17)
	_mat_sand = _tex_surf(Tex.cloth(306), 1.6, 0.0, 0.9)      # burlap sacks
	_mat_sand.albedo_color = Color(0.66, 0.56, 0.4)
	var dark := Build.mat({
		# slits, windows, the dark under eaves
		albedo_color = Color(0.03, 0.03, 0.035), roughness = 1.0,
	})
	var glow := StandardMaterial3D.new()                       # a fire (the wall torches, the braziers' kin)
	Build.props(glow, {
		albedo_color = Color(1.0, 0.62, 0.3), emission_enabled = true, emission = Color(1.0, 0.55, 0.25),
		emission_energy_multiplier = 2.4,
	})
	var lamp := StandardMaterial3D.new()                       # the one light in the keep: electric, cold
	Build.props(lamp, {
		albedo_color = Color(0.82, 0.9, 1.0), emission_enabled = true, emission = Color(0.75, 0.86, 1.0),
		emission_energy_multiplier = 2.0,
	})
	var gold := Build.mat({
		albedo_color = Color(0.34, 0.42, 0.35),   # bronze gone to verdigris
		metallic = 0.3, roughness = 0.78,
	})
	var canvas := _tex_surf(Tex.cloth(312), 1.4, 0.0, 0.9)
	canvas.albedo_color = Color(0.29, 0.32, 0.22)               # (the camp's tents: olive nylon)
	var rock := _tex_surf(Tex.gravel(315, Color(0.38, 0.38, 0.35), Color(0.52, 0.52, 0.48), 1), 0.35, 0.0, 1.4)
	var moss := _surf(Color(0.15, 0.25, 0.09), 1.0, 0.0, 1.0)
	var stain := _surf(Color(0.1, 0.11, 0.1), 0.3, 0.0, 1.0)   # where the wet runs down
	var rust := _tex_surf(Tex.plate(316), 0.8, 0.35, 0.8)
	rust.albedo_color = Color(0.62, 0.33, 0.17)
	rust.roughness = 0.9
	var conc := _surf(Color(0.47, 0.47, 0.45), 0.95, 0.0, 0.4)
	var sign_m := _surf(Color(0.82, 0.8, 0.72), 0.7, 0.0, 1.0)
	var tarp := _surf(Color(0.12, 0.24, 0.44), 0.6, 0.0, 1.0)
	tarp.cull_mode = BaseMaterial3D.CULL_DISABLED
	var puddle := Build.mat({albedo_color = Color(0.05, 0.055, 0.06), roughness = 0.04, metallic = 0.2})
	var olive := _tex_surf(Tex.planks(317, Color(0.2, 0.23, 0.15), Color(0.08, 0.09, 0.06), 5, 1), 0.6)
	var blue := _surf(Color(0.1, 0.24, 0.5), 0.45, 0.0, 1.0)
	_fm = {
		"trim": _tex_surf(Tex.blocks(307, Color(0.5, 0.51, 0.46), Color(0.31, 0.32, 0.29), 2, 1, 0.08, 0.05, 0.3, 0.5), 0.45),
		"slate": _tex_surf(Tex.shingles(308, Color(0.14, 0.16, 0.15), 12, 9), 0.45),
		"cobble": _tex_surf(Tex.fieldstone(309, Color(0.37, 0.37, 0.35), Color(0.17, 0.18, 0.15), 6), 0.42),
		"court": _tex_surf(Tex.turf(310, Color(0.21, 0.28, 0.13), Color(0.27, 0.24, 0.19), 0.5), 0.16, 0.0, 1.0),
		"bark": _tex_surf(Tex.bark(313, Color(0.22, 0.17, 0.13), 7), 1.1),
		"needles": _tex_surf(Tex.needles(314, Color(0.1, 0.17, 0.11), 0.0), 0.55),
		"dark": dark, "glow": glow, "gold": gold, "canvas": canvas, "rock": rock,
		"lamp": lamp, "moss": moss, "stain": stain, "rust": rust, "concrete": conc, "sign": sign_m,
		"tarp": tarp, "puddle": puddle, "olive": olive, "blue": blue,
	}
	(_fm["cobble"] as StandardMaterial3D).roughness = 0.45      # (the road, wet)

# Dawn over the siege: a low sun out of the east-south-east raking the south
# faces of the walls, a cooler sky in the shadows, high broken cloud lit gold on
# the sun's side, and a clean haze that lets the keep loom at distance instead
# of the old purple murk.
func _fort_atmosphere() -> void:
	var fills := 0
	for c in get_children():
		if c is DirectionalLight3D:
			var l := c as DirectionalLight3D
			if l.shadow_enabled:
				# (the sun is somewhere behind the overcast: high, weak, grey)
				l.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(40.0), 0.0)
				l.light_color = Color(0.78, 0.82, 0.88)
				l.light_energy = 0.62
				l.shadow_blur = 3.0
				l.directional_shadow_max_distance = 220.0
			else:
				l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
				l.light_color = Color(0.6, 0.66, 0.74)
				l.light_energy = 0.5 if fills == 0 else 0.34
				fills += 1
		elif c is WorldEnvironment:
			var env := (c as WorldEnvironment).environment
			var sky := Sky.new()
			var sm := FortKit.sky_material()
			# overcast, low and heavy, the rain coming out of it
			sm.set_shader_parameter("zenith", Color(0.26, 0.29, 0.32))
			sm.set_shader_parameter("horizon", Color(0.47, 0.5, 0.52))
			sm.set_shader_parameter("glow", Color(0.55, 0.57, 0.6))
			sm.set_shader_parameter("cloud_lit", Color(0.5, 0.52, 0.55))
			sm.set_shader_parameter("cloud_dark", Color(0.2, 0.21, 0.24))
			sm.set_shader_parameter("coverage", 0.93)
			sky.sky_material = sm
			env.sky = sky
			env.ambient_light_energy = 0.95
			env.tonemap_exposure = 1.0
			env.fog_light_color = Color(0.5, 0.53, 0.56)
			env.fog_density = 0.0024             # (thin enough that the mountains loom through it)
			env.fog_sky_affect = 0.3
			env.fog_aerial_perspective = 0.6
			env.volumetric_fog_density = 0.008
			env.volumetric_fog_albedo = Color(0.72, 0.75, 0.78)
			env.volumetric_fog_ambient_inject = 0.4
			env.adjustment_saturation = 0.8

# The ground inside and in front of the walls: a cobbled road from the camp up
# through both gates, and the baileys trodden down to bare earth.
func _fort_grounds() -> void:
	var cob: Material = _fm["cobble"]
	var court: Material = _fm["court"]
	_fk.box(Vector3(179.0, 0.024, 19.0), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.012, 80.0)), court, false, 0.0, false)
	_fk.box(Vector3(132.0, 0.024, 25.0), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.012, 54.0)), court, false, 0.0, false)
	for seg in [[95.0, 12.0, 6.5], [80.0, 24.0, 6.0], [54.0, 28.0, 6.0]]:
		_fk.box(Vector3(float(seg[2]), 0.05, float(seg[1])), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.025, float(seg[0]))), cob, false, 0.02, false)
		for sx in [-1.0, 1.0]:      # kerb stones
			_fk.box(Vector3(0.35, 0.09, float(seg[1])), Transform3D(Basis.IDENTITY, Vector3(sx * (float(seg[2]) * 0.5 + 0.12), 0.045, float(seg[0]))), _fm["trim"], false, 0.03, false)
	# out past the walls the road goes over the ground (_fort_h): down through
	# the ditch, over the lip, down the glacis to the camp, in pieces along it
	var z := 101.0
	while z < 153.0:
		var z1 := minf(z + 2.0, 153.0)
		var h0 := _fort_h(0.0, z) + 0.025
		var h1 := _fort_h(0.0, z1) + 0.025
		var tilt := Basis(Vector3.RIGHT, -atan2(h1 - h0, z1 - z))
		var mid := Vector3(0.0, (h0 + h1) * 0.5, (z + z1) * 0.5)
		var ln := Vector2(z1 - z, h1 - h0).length() + 0.06
		_fk.box(Vector3(6.5, 0.05, ln), Transform3D(tilt, mid), cob, false, 0.0, false)
		for sx in [-1.0, 1.0]:
			_fk.box(Vector3(0.35, 0.09, ln), Transform3D(tilt, mid + Vector3(sx * 3.37, 0.02, 0.0)), _fm["trim"], false, 0.0, false)
		z = z1

# The besiegers' camp at the edge of the wood, where you start: wheeled timber
# mantlets facing the walls, a line of sharpened stakes, tents, stores, a fire,
# and a trebuchet standing idle against the dawn.
func _fort_camp() -> void:
	var wood := _mat_wood
	_fk.frame = Transform3D(Basis.IDENTITY, Vector3(0.0, FORT_CAMP_Y, 0.0))   # (all of it on the camp's terrace)
	# mantlets: a planked shield on two wheels, propped from behind
	for m in [[Vector3(-10.5, 0.0, 143.2), 22.0], [Vector3(15.0, 0.0, 140.0), -10.0], [Vector3(-27.0, 0.0, 141.0), 12.0],
			[Vector3(33.0, 0.0, 145.0), -20.0], [Vector3(-45.0, 0.0, 146.0), 25.0]]:
		var b := Basis(Vector3.UP, deg_to_rad(float(m[1])))
		var o: Vector3 = m[0]
		# (a sheet of corrugated iron bolted over the old planking now, and tyres)
		_fk.box(Vector3(4.2, 2.5, 0.22), Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(-10.0)), o + b * Vector3(0.0, 1.35, 0.0)), _fm["rust"])
		for sx in [-1.6, 0.0, 1.6]:
			_fk.box(Vector3(0.16, 2.6, 0.16), Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(-10.0)), o + b * Vector3(sx, 1.35, -0.16)), wood, false)
		for sx in [-1.8, 1.8]:
			_fk.cyl(0.5, 0.5, 0.24, Transform3D(b * Basis(Vector3.FORWARD, PI * 0.5), o + b * Vector3(sx, 0.5, 0.25)), _fm["dark"], false, 12)
			_fk.box(Vector3(0.14, 0.14, 2.1), Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(40.0)), o + b * Vector3(sx * 0.7, 0.75, 0.95)), wood, false)
	# the stake line, in clumps with the road and gaps left open
	for cx in [-38.0, -24.0, -14.0, 14.0, 24.0, 40.0]:
		for k in 4:
			var p := Vector3(cx + float(k) * 1.1 + randf_range(-0.2, 0.2), 0.0, 135.5 + randf_range(-0.4, 0.4))
			var tilt := Basis(Vector3.RIGHT, deg_to_rad(-38.0))
			_fk.cyl(0.13, 0.11, 2.2, Transform3D(tilt, p + tilt * Vector3(0.0, 1.1, 0.0)), wood, true, 7)
			_fk.cyl(0.11, 0.0, 0.45, Transform3D(tilt, p + tilt * Vector3(0.0, 2.42, 0.0)), wood, false, 7)
	# tents: canvas A-frames on a ridge pole
	var canvas: Material = _fm["canvas"]
	for t in [[Vector3(-22.0, 0.0, 153.0), 10.0], [Vector3(-35.0, 0.0, 150.0), -15.0], [Vector3(21.0, 0.0, 155.0), 5.0]]:
		var b := Basis(Vector3.UP, deg_to_rad(float(t[1])))
		var o: Vector3 = t[0]
		for sx in [-1.0, 1.0]:
			_fk.box(Vector3(0.06, 3.0, 4.6), Transform3D(b * Basis(Vector3.BACK, sx * deg_to_rad(36.0)), o + b * Vector3(sx * 0.9, 1.22, 0.0)), canvas, false, 0.0)
		_fk.cyl(0.07, 0.07, 5.0, Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), o + b * Vector3(0.0, 2.42, 0.0)), wood, false, 6)
		for sz in [-2.3, 2.3]:
			_fk.cyl(0.06, 0.06, 2.45, Transform3D(b, o + b * Vector3(0.0, 1.22, sz)), wood, false, 6)
		_fk.collide_box(Vector3(3.4, 2.4, 4.6), Transform3D(b, o + Vector3(0.0, 1.2, 0.0)))
	# stores: crates (olive, stencilled once) and plastic drums by the tents
	for c in [Vector3(-27.0, 0.0, 149.0), Vector3(-28.4, 0.0, 149.4), Vector3(-27.6, 1.2, 149.2), Vector3(16.0, 0.0, 150.0)]:
		_fk.box(Vector3(1.2, 1.2, 1.2), Transform3D(Basis(Vector3.UP, randf() * 0.6), c + Vector3(0.0, 0.6, 0.0)), _fm["olive"])
	for c in [Vector3(-16.0, 0.0, 154.5), Vector3(-15.0, 0.0, 155.4), Vector3(18.5, 0.0, 151.0)]:
		_fk.cyl(0.5, 0.5, 1.3, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.65, 0.0)), _fm["blue"], true, 12)
		for y in [0.25, 1.05]:
			_fk.cyl(0.52, 0.52, 0.06, Transform3D(Basis.IDENTITY, c + Vector3(0.0, y, 0.0)), _fm["blue"], false, 12)
	_brazier(Vector3(-12.0, FORT_CAMP_Y, 151.0), 0.9)
	# where the trebuchet stood: two shipping containers, one dumped on the
	# other, the paint long gone to rust, a door hanging open (the same room
	# the trebuchet's frame took)
	var tb := Basis(Vector3.UP, deg_to_rad(-8.0))
	var to := Vector3(36.0, 0.0, 157.0)
	var rust: Material = _fm["rust"]
	_fk.box(Vector3(2.44, 2.6, 6.06), Transform3D(tb, to + Vector3(0.0, 1.3, 0.0)), rust, false, 0.04)
	var top := tb * Basis(Vector3.UP, deg_to_rad(9.0))
	_fk.box(Vector3(2.44, 2.6, 5.4), Transform3D(top, to + Vector3(0.25, 3.92, 0.3)), rust, false, 0.04)
	for k in 9:                                  # the corrugations down its side
		for sx in [-1.24, 1.24]:
			_fk.box(Vector3(0.05, 2.4, 0.18), Transform3D(tb, to + tb * Vector3(sx, 1.3, -2.6 + float(k) * 0.65)), rust, false, 0.0)
	_fk.box(Vector3(2.3, 2.45, 0.04), Transform3D(tb, to + tb * Vector3(0.0, 1.3, 3.04)), _fm["dark"], false, 0.0)
	_fk.box(Vector3(1.15, 2.45, 0.06), Transform3D(tb * Basis(Vector3.UP, deg_to_rad(-70.0)), to + tb * Vector3(1.6, 1.3, 3.5)), rust, false, 0.0)
	_fk.collide_box(Vector3(3.6, 7.0, 7.0), Transform3D(tb, to + Vector3(0.0, 3.5, 0.0)))
	_fk.frame = Transform3D.IDENTITY

# The forest: layered pines in three shapes, textured bark and needles, drawn
# by one MultiMesh per shape. Trunks collide; the trees live outside the nav
# region so they don't touch pathfinding.
func _fort_forest() -> void:
	var shapes := [FortKit.pine(11, 15.0, _fm["bark"], _fm["needles"]), FortKit.pine(23, 19.0, _fm["bark"], _fm["needles"]),
		FortKit.pine(37, 24.0, _fm["bark"], _fm["needles"])]
	var xforms := [[], [], []]
	var body := StaticBody3D.new()
	add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401
	for i in 470:
		var ang := rng.randf() * TAU
		var rad := 150.0 + 140.0 * pow(rng.randf(), 1.5)
		var p := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		if absf(p.x + 6.0) < 52.0 and p.z > 128.0 and p.z < 172.0:
			continue                                  # the besiegers have cleared their camp
		p.y = _fort_h(p.x, p.z)
		var k := rng.randi() % 3
		var s := rng.randf_range(0.8, 1.25)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p)
		if _pod_ground(Vector2(p.x, p.z), 9.5):
			continue                                  # (over where a pod comes down)
		xforms[k].append(xf)
		_tree_at(p, 3.5 * s)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.5 * s
		sh.height = 6.0
		cs.shape = sh
		cs.position = p + Vector3(0.0, 3.0, 0.0)
		body.add_child(cs)
	for k in 3:
		var mm := MultiMesh.new()
		Build.props(mm, {
			transform_format = MultiMesh.TRANSFORM_3D, mesh = shapes[k],
			instance_count = (xforms[k] as Array).size(),
		})
		for i in mm.instance_count:
			mm.set_instance_transform(i, xforms[k][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)

# Boulders: strewn across the field before the walls and gathered at the
# treeline. The big ones are cover and collide.
func _fort_rocks() -> void:
	var meshes := [FortKit.rock(5, Vector3(1.0, 0.7, 1.1)), FortKit.rock(17, Vector3(1.2, 0.8, 0.9)), FortKit.rock(29, Vector3(0.9, 0.9, 1.0))]
	var xforms := [[], [], []]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7702
	var body := StaticBody3D.new()
	_navregion.add_child(body)
	var n := 0
	while n < 90:
		var p := Vector3(rng.randf_range(-150.0, 150.0), 0.0, rng.randf_range(-40.0, 158.0))
		var r := Vector2(p.x, p.z).length()
		var inside := absf(p.x) < 100.0 and p.z < 100.0                 # the fort's own footprint
		var road := absf(p.x) < 7.0 and p.z > 92.0
		var camp := absf(p.x + 6.0) < 46.0 and p.z > 134.0 and p.z < 162.0
		var ravelin := absf(p.x) < 18.0 and p.z > 98.0 and p.z < 128.0
		if inside or road or camp or ravelin or r > 165.0:
			continue
		p.y = _fort_h(p.x, p.z)
		var big := rng.randf() < 0.3
		var s := rng.randf_range(1.6, 3.0) if big else rng.randf_range(0.4, 1.1)
		var k := rng.randi() % 3
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.0), s))
		xforms[k].append(Transform3D(b, p))
		if big:
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(0.8, 0.6, 0.8) * s
			cs.shape = sh
			cs.position = p + Vector3(0.0, 0.25 * s, 0.0)
			body.add_child(cs)
		n += 1
	for k in 3:
		(meshes[k] as ArrayMesh).surface_set_material(0, _fm["rock"])
		var mm := MultiMesh.new()
		Build.props(mm, {
			transform_format = MultiMesh.TRANSFORM_3D, mesh = meshes[k],
			instance_count = (xforms[k] as Array).size(),
		})
		for i in mm.instance_count:
			mm.set_instance_transform(i, xforms[k][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)

# Mountains on every horizon: past the wood the ground climbs into ridged
# peaks, forest dark at their feet, bare rock up their flanks, pale where the
# cloud sits on them, so the old stronghold stands in a valley it has long
# outlived. (_fort_hill_h: the same ground, for what stands on it.)
var _fh_noise: FastNoiseLite

func _fort_hill_h(q: Vector2) -> float:
	if _fh_noise == null:
		_fh_noise = FastNoiseLite.new()
		Build.props(_fh_noise, {seed = 902, frequency = 0.9, fractal_octaves = 4})
	var r := q.length()
	var d := q / maxf(r, 0.001)
	var rise := smoothstep(290.0, 560.0, r) * (1.0 - smoothstep(900.0, 1100.0, r) * 0.45)
	var soft := 0.5 + 0.5 * _fh_noise.get_noise_2d(d.x * 2.0 + r * 0.0015, d.y * 2.0)
	var ridge := 1.0 - absf(_fh_noise.get_noise_2d(d.x * 5.0 + 31.0, d.y * 5.0 + r * 0.003))
	return (soft * 0.45 + ridge * ridge * 0.55) * 330.0 * rise - 2.0

func _fort_hills() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 160
	const RINGS := 7
	var radii := [290.0, 360.0, 440.0, 520.0, 620.0, 760.0, 900.0, 1100.0]
	var rows: Array = []
	for ri in RINGS + 1:
		var row: Array = []
		for s in SEG + 1:
			var a := TAU * float(s % SEG) / float(SEG)
			var d := Vector2(cos(a), sin(a))
			var r: float = radii[ri]
			row.append(Vector3(d.x * r, _fort_hill_h(d * r), d.y * r))
		rows.append(row)
	for ri in RINGS:
		for s in SEG:
			var a: Vector3 = rows[ri][s]
			var b: Vector3 = rows[ri][s + 1]
			var c: Vector3 = rows[ri + 1][s]
			var d: Vector3 = rows[ri + 1][s + 1]
			for tri in [[a, c, b], [b, c, d]]:
				var nrm := ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3)).normalized()
				if nrm.y < 0.0:
					nrm = -nrm
				for p in tri:
					# forest at the feet, rock up the flanks (and wherever it is
					# too steep to hold trees), pale up where the cloud sits
					var hp: float = (p as Vector3).y
					var col := Color(0.09, 0.12, 0.09)
					col = col.lerp(Color(0.25, 0.26, 0.25), clampf((hp - 40.0) / 90.0 + (1.0 - nrm.y) * 1.6, 0.0, 1.0))
					col = col.lerp(Color(0.58, 0.6, 0.62), clampf((hp - 190.0) / 70.0, 0.0, 1.0))
					st.set_color(col)
					st.set_normal(nrm)
					st.add_vertex(p)
	# (drawn double-sided: winding does not matter, the normals face the sky)
	var am := st.commit()
	var m := Build.mat({
		vertex_color_use_as_albedo = true, roughness = 1.0, cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	am.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# Grass: tufts across the field and the camp, a fringe along the foot of every
# bailey wall where nobody walks, sparse over the trodden earth. Fades out with
# distance; casts no shadows.
func _fort_grass() -> void:
	var mat := StandardMaterial3D.new()
	Build.props(mat, {
		albedo_texture = Tex.blades(41, Color(0.24, 0.34, 0.13), Color(0.56, 0.6, 0.36)),
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, alpha_scissor_threshold = 0.45,
		roughness = 0.95, vertex_color_use_as_albedo = true,
		distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER, distance_fade_min_distance = 75.0,
		distance_fade_max_distance = 55.0,
	})
	var tuft := FortKit.tuft_mesh(0.9, 0.55, mat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3381
	var spots: Array = []
	var tries := 0
	while spots.size() < 9500 and tries < 50000:
		tries += 1
		var p := Vector3(rng.randf_range(-150.0, 150.0), 0.0, rng.randf_range(-20.0, 165.0))
		if absf(p.x) < 4.5 and p.z > 40.0:
			continue                                  # the road
		if absf(p.x) < 96.0 and p.z < 97.0:
			# inside the walls: only along the wall feet, and a sparse scatter
			var by_wall := absf(absf(p.x) - 89.0) < 1.5 or absf(p.z - 89.0) < 1.2 or absf(p.z - 70.5) < 1.2 \
				or (absf(absf(p.x) - 65.0) < 1.5 and p.z < 66.0) or absf(p.z - 42.0) < 1.2
			if not by_wall and rng.randf() > 0.2:      # (the ruin's yards are going back to grass)
				continue
			if p.z < 40.0:
				continue
		p.y = _fort_h(p.x, p.z)
		spots.append(p)
	var mm := MultiMesh.new()
	Build.props(mm, {
		transform_format = MultiMesh.TRANSFORM_3D, use_colors = true, mesh = tuft,
		instance_count = spots.size(),
	})
	for i in spots.size():
		var s := rng.randf_range(0.7, 1.4)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s)), spots[i]))
		var g := rng.randf_range(0.75, 1.1)
		mm.set_instance_color(i, Color(g * rng.randf_range(0.9, 1.08), g, g * rng.randf_range(0.85, 1.0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

# ---- the castle: curtain walls, bastions, towers, the keep, the gate ----
func _build_fort() -> void:
	# Curtain walls (thick + tall enough to walk the ramparts). Each ring is closed
	# by a narrow gate gap filled with a weak wooden gate, so the fort stays sealed
	# but the gates are the soft breach point (~5 shots vs ~10 for the stone walls).
	# Battlements run continuous across the top.
	# The playable fort is the SOUTHERN STRIP: a colossal unbreakable shear wall
	# at z=40 blocks off the keep and the northern two-thirds (still standing,
	# looming behind it) so the hunt stays tight. Each south wall keeps a wooden
	# gate at centre plus an open walk-in archway offset to one side.
	_build_wall_ring(92.0, 8.0, 20.0, 4.0, "S", 4.0, _mat_stone, ["S"], 8.0, [-32.0, 32.0])
	_build_wall_ring(68.0, 8.0, 15.0, 3.0, "S", 4.0, _mat_stone, ["S"], 7.0, [-28.0, 28.0])
	_build_wall_ring(36.0, 8.0, 11.0, 2.4, "N", 4.0, _mat_stone)
	# ---- the shear wall ----
	_add_box(Vector3(200.0, 24.0, 3.0), Vector3(0.0, 12.0, 40.0), _mat_stone, 0.0)
	var srng := RandomNumberGenerator.new()
	srng.seed = 24041
	for mi in range(-33, 34):
		var roll := srng.randf()
		if roll < 0.14:
			continue                                   # (gone: weathered away)
		var mh := 1.5 if roll > 0.38 else srng.randf_range(0.6, 1.1)
		_add_box(Vector3(1.55, mh, 0.7), Vector3(float(mi) * 3.0, 24.0 + mh * 0.5, 41.05), _mat_stone, 0.0)
		if _fk != null and mh == 1.5 and srng.randf() > 0.5:
			_fk.box(Vector3(1.71, 0.16, 0.86), Transform3D(Basis.IDENTITY, Vector3(float(mi) * 3.0, 25.56, 41.05)), _fm["trim"], false, 0.05)
	_add_box(Vector3(5.0, 27.0, 5.0), Vector3(-96.0, 13.5, 40.0), _mat_stone, 0.0)
	_add_box(Vector3(5.0, 27.0, 5.0), Vector3(96.0, 13.5, 40.0), _mat_stone, 0.0)
	_build_crenellations(92.0, 20.0, "NONE", 0.0, 1.4, _mat_stone)
	_build_crenellations(68.0, 15.0, "NONE", 0.0, 1.0, _mat_stone)
	_build_crenellations(36.0, 11.0, "NONE", 0.0, 0.6, _mat_stone)
	_buttresses(92.0, 20.0, 4.0, "NONE", 0.0, _mat_stone, [0.0, -32.0, 32.0, -10.0, 10.0])
	_buttresses(68.0, 15.0, 3.0, "NONE", 0.0, _mat_stone, [0.0, -28.0, 28.0])
	_gate(0.0, 92.0, 8.0, 20.0, 3.4, true)    # outer south gate
	_gate(0.0, 68.0, 8.0, 15.0, 2.8, true)    # middle south gate
	_gate(0.0, -36.0, 8.0, 11.0, 2.4, true)   # inner north gate
	# Angular corner bastions (trace-italienne / star-fort) replace round towers:
	# 45-degree diamond prows whose sloped faces deflect fire.
	for c in [Vector2(92, 92), Vector2(-92, 92), Vector2(92, -92), Vector2(-92, -92)]:
		_bastion(c.x, c.y, signf(c.x), signf(c.y), 24.0, 26.0)
	for c in [Vector2(68, 68), Vector2(-68, 68), Vector2(68, -68), Vector2(-68, -68)]:
		_bastion(c.x, c.y, signf(c.x), signf(c.y), 18.0, 20.0)
	for c in [Vector2(36, 36), Vector2(-36, 36), Vector2(36, -36), Vector2(-36, -36)]:
		_bastion(c.x, c.y, signf(c.x), signf(c.y), 14.0, 15.0)
	# battered scarp at the wall feet + a cordon string-course belt near the top
	_talus(92.0, 4.0, _mat_stone, 7.0, [-32.0, 32.0])     # both archways open (each ring used to have one walled up by its own apron)
	_talus(68.0, 3.0, _mat_stone, 7.0, [-28.0, 28.0])
	_cordon(92.0, 17.0, 4.0, _mat_stone)
	_cordon(68.0, 12.5, 3.0, _mat_stone)
	_cordon(36.0, 9.0, 2.4, _mat_stone)
	# ravelin: a detached angular outwork covering the main gate
	_ravelin(0.0, 113.0)
	_gatehouse()
	if _fk != null:
		_wall_dress(92.0, 20.0, 4.0, [0.0, -32.0, 32.0, -10.0, 10.0])
		_wall_dress(68.0, 15.0, 3.0, [0.0, -28.0, 28.0])
		_shear_dress()
	_stairs(28.0, 76.0, 18, _mat_stone)
	# rampart access: stair flights inside the playable southern strip
	_wall_stairs("S", 92.0, 4.0, 20.0, 44.0, 1.0)     # outer ring, south wall east half
	_wall_stairs("S", 92.0, 4.0, 20.0, -44.0, -1.0)   # outer ring, south wall west half
	_wall_stairs("E", 92.0, 4.0, 20.0, 44.0, 1.0)     # outer ring, east wall
	_wall_stairs("W", 92.0, 4.0, 20.0, 44.0, 1.0)     # outer ring, west wall
	_wall_stairs("S", 68.0, 3.0, 15.0, 36.1, 1.0)     # middle ring, south wall (x 36..62.5: clear of the arch at 20..36)
	_wall_stairs("E", 68.0, 3.0, 15.0, 42.0, 1.0, 24.2)   # middle ring, east wall (to z 66.2: up before the south wall's face)
	_wall_stairs("W", 68.0, 3.0, 15.0, 42.0, 1.0, 24.2)   # middle ring, west wall
	_keep()
	_add_blockhouse(-54.0, 0.0, 11.0, 11.0, 5.0, "E", _mat_wood)
	_add_blockhouse(54.0, 0.0, 11.0, 11.0, 5.0, "W", _mat_wood)
	_add_blockhouse(0.0, -54.0, 11.0, 11.0, 5.0, "N", _mat_wood)
	_barricades()
	_scatter_props()
	_fort_arena()

# Arena dressing for the southern strip: firelight + a bonfire landmark, cover
# cadence in both baileys.
func _fort_arena() -> void:
	# a great bonfire as the outer bailey's rally-point landmark
	_brazier(Vector3(0.0, 0.0, 80.0), 2.3)
	# firelight ringing both baileys
	for p in [Vector2(-46, 84), Vector2(46, 84), Vector2(-30, 62), Vector2(30, 62),
			Vector2(-50, 50), Vector2(50, 50), Vector2(-14, 46), Vector2(14, 46)]:
		_brazier(Vector3(p.x, 0.0, p.y), 1.15)
	# cover cadence — sandbag nests + a chest-high broken wall + a crate each.
	# Spots keep >3.2 m from every bot spawn (nest pieces reach ~2.75 m from
	# centre) and stay clear of the keep stairs + middle-wall talus apron.
	for c in [Vector3(-24, 0, 84), Vector3(36, 0, 86), Vector3(-42, 0, 84), Vector3(54, 0, 76),
			Vector3(-14, 0, 81), Vector3(16, 0, 81.5), Vector3(-38, 0, 58), Vector3(40, 0, 56),
			Vector3(-22, 0, 46), Vector3(24, 0, 44)]:
		_fort_cover(c, randf_range(0.0, 90.0))

# A defensive nest: chest-high broken wall + stacked sandbags + a
# crate, oriented by `rot` degrees so cover faces vary around the bailey.
func _fort_cover(pos: Vector3, rot: float) -> void:
	var r := deg_to_rad(rot)
	var fwd := Vector3(sin(r), 0.0, cos(r))
	var side := Vector3(cos(r), 0.0, -sin(r))
	_add_box(Vector3(3.6, 1.2, 0.7), pos + Vector3(0.0, 0.6, 0.0), _mat_stone, r)
	_add_box(Vector3(0.95, 0.5, 0.55), pos + side * 2.2 + Vector3(0.0, 0.25, 0.0), _mat_sand, r)
	_add_box(Vector3(0.95, 0.5, 0.55), pos + side * 2.2 + Vector3(0.0, 0.68, 0.0), _mat_sand, r)
	_add_box(Vector3(1.1, 1.1, 1.1), pos - side * 2.1 + fwd * 0.3 + Vector3(0.0, 0.55, 0.0), _mat_wood, r)

func _add_box3(box_size: Vector3, pos: Vector3, rot_deg: Vector3, mat: StandardMaterial3D) -> void:
	_box_at(box_size, _euler_xf(rot_deg, pos), mat, true, true)

# Angular bastion: a 45-degree diamond prow (sloped faces) with a cordon band and
# a stepped gun platform. (sx, sz) is the outward projection direction.
func _bastion(cx: float, cz: float, sx: float, sz: float, w: float, h: float) -> void:
	var ox := cx + sx * 5.0
	var oz := cz + sz * 5.0
	_add_box3(Vector3(w, h, w), Vector3(ox, h * 0.5, oz), Vector3(0.0, 45.0, 0.0), _mat_stone)
	_add_box3(Vector3(w + 1.0, 0.7, w + 1.0), Vector3(ox, h * 0.7, oz), Vector3(0.0, 45.0, 0.0), _mat_stone)
	_add_box3(Vector3(w + 0.5, 1.0, w + 0.5), Vector3(ox, h + 0.5, oz), Vector3(0.0, 45.0, 0.0), _mat_stone)
	_add_box3(Vector3(w - 1.2, 1.8, w - 1.2), Vector3(ox, h + 1.7, oz), Vector3(0.0, 45.0, 0.0), _mat_stone)
	if _fk != null:
		_diamond_dress(ox, oz, w + 0.5, h + 1.0, h * 0.45)
		# watch turrets out on the prow tips
		var tip := w / sqrt(2.0) - 0.9
		_bartizan(Vector3(ox + sx * tip, h + 0.4, oz), Vector3(sx, 0.0, 0.0))
		_bartizan(Vector3(ox, h + 0.4, oz + sz * tip), Vector3(0.0, 0.0, sz))

# Cordon: a protruding string-course belt around a ring near the parapet. Seen,
# never stood on (2026-11-17: solid, its 0.55 m lip was a ledge men dropped onto
# off the wall top and stood on all wave, and it hung over the outer edge of the
# flights beside the walls, 2.2 m over their treads, where the tall men wedged).
func _cordon(half: float, y: float, wall_thick: float, mat: StandardMaterial3D) -> void:
	var d := wall_thick + 1.1
	var l := 2.0 * half + d
	for s: Array in [[Vector3(l, 0.7, d), Vector3(0.0, y, half)], [Vector3(l, 0.7, d), Vector3(0.0, y, -half)],
			[Vector3(d, 0.7, l), Vector3(half, y, 0.0)], [Vector3(d, 0.7, l), Vector3(-half, y, 0.0)]]:
		_box_at(s[0], Transform3D(Basis.IDENTITY, s[1]), mat, false, true)

# Battered scarp: a stepped apron at the wall foot that widens downward, with
# gaps left on the south side at the gate and (if set) the walk-in archway.
func _talus(half: float, wall_thick: float, mat: StandardMaterial3D, gate_half := 0.0, arch_ats := []) -> void:
	var steps := 4
	for i in steps:
		var flare := float(steps - i) * 1.0
		var yy := 0.8 + float(i) * 1.6
		var hh := half + wall_thick * 0.5 + flare
		var sl := 2.0 * hh
		var dd := 1.9
		# each step runs SOLID from the ground to its top (no hollow undersides,
		# and no pockets behind them for anyone to hide or get stuck in)
		var bh := yy + 0.85
		var by := bh * 0.5
		if gate_half > 0.0:
			# south side: segments between the gate hole and the archway hole
			var holes := [Vector2(-gate_half, gate_half)]
			for arch_at in arch_ats:
				holes.append(Vector2(float(arch_at) - gate_half - 1.0, float(arch_at) + gate_half + 1.0))
			holes.sort_custom(func(a, b): return a.x < b.x)
			holes.append(Vector2(hh, hh))
			var xcur := -hh
			for hgap in holes:
				var g: Vector2 = hgap
				if g.x - xcur > 0.6:
					_add_box(Vector3(g.x - xcur, bh, dd), Vector3((xcur + g.x) * 0.5, by, hh), mat)
				xcur = maxf(xcur, g.y)
			# east/west keep a centre gap
			var seg := (sl - 2.0 * gate_half) * 0.5
			var off := gate_half + seg * 0.5
			_add_box(Vector3(dd, bh, seg), Vector3(hh, by, -off), mat)
			_add_box(Vector3(dd, bh, seg), Vector3(hh, by, off), mat)
			_add_box(Vector3(dd, bh, seg), Vector3(-hh, by, -off), mat)
			_add_box(Vector3(dd, bh, seg), Vector3(-hh, by, off), mat)
		else:
			_add_box(Vector3(sl, bh, dd), Vector3(0.0, by, hh), mat)
			_add_box(Vector3(dd, bh, sl), Vector3(hh, by, 0.0), mat)
			_add_box(Vector3(dd, bh, sl), Vector3(-hh, by, 0.0), mat)
		_add_box(Vector3(sl, bh, dd), Vector3(0.0, by, -hh), mat)          # north stays solid

# Ravelin: a low detached diamond outwork in front of the main gate.
func _ravelin(cx: float, cz: float) -> void:
	# Low enough (8 m) that the gatehouse stands clear over it from the road; a
	# battered foot, a string course, merlons round its four faces, slits, and a
	# watch turret on its point toward the camp.
	_add_box3(Vector3(22.0, 7.0, 22.0), Vector3(cx, -3.5, cz), Vector3(0.0, 45.0, 0.0), _mat_stone)   # its foundation, down into the ditch it stands up out of (2026-11-29)
	_add_box3(Vector3(22.0, 2.4, 22.0), Vector3(cx, 1.2, cz), Vector3(0.0, 45.0, 0.0), _mat_stone)
	_add_box3(Vector3(20.0, 8.0, 20.0), Vector3(cx, 4.0, cz), Vector3(0.0, 45.0, 0.0), _mat_stone)
	_add_box3(Vector3(15.0, 1.6, 15.0), Vector3(cx, 8.8, cz), Vector3(0.0, 45.0, 0.0), _mat_stone)
	if _fk == null:
		return
	var rot := Basis(Vector3.UP, PI * 0.25)
	_fk.box(Vector3(20.9, 0.5, 20.9), Transform3D(rot, Vector3(cx, 5.6, cz)), _fm["trim"], false, 0.08)
	_diamond_dress(cx, cz, 20.0, 8.0, 4.2)
	_bartizan(Vector3(cx, 8.2, cz + 20.0 / sqrt(2.0) - 0.9), Vector3.BACK)


# Merlons round the rim of a diamond outwork (a square of side `w` turned 45
# degrees, its rim at `top`), and a slit in each face at `slit_y`.
func _diamond_dress(cx: float, cz: float, w: float, top: float, slit_y: float) -> void:
	var d := w / sqrt(2.0)
	var corners := [Vector3(cx + d, 0.0, cz), Vector3(cx, 0.0, cz + d), Vector3(cx - d, 0.0, cz), Vector3(cx, 0.0, cz - d)]
	for e in 4:
		var a: Vector3 = corners[e]
		var b: Vector3 = corners[(e + 1) % 4]
		var along := (b - a).normalized()
		var out := along.cross(Vector3.UP)
		if out.dot((a + b) * 0.5 - Vector3(cx, 0.0, cz)) < 0.0:
			out = -out
		var basis := Basis(along, Vector3.UP, along.cross(Vector3.UP))   # right-handed: the merlons collide, and a mirrored body breaks Jolt
		var len := a.distance_to(b)
		var t := 1.5
		while t < len - 1.0:
			var p := a + along * t - out * 0.4 + Vector3(0.0, top + 0.75, 0.0)
			_fk.box(Vector3(1.4, 1.5, 0.6), Transform3D(basis, p), _mat_stone, true, 0.08)
			_fk.box(Vector3(1.56, 0.16, 0.76), Transform3D(basis, p + Vector3(0.0, 0.83, 0.0)), _fm["trim"], false, 0.05)
			t += 2.8
		_slit(basis, (a + b) * 0.5 + Vector3(0.0, slit_y, 0.0), out)
func _build_wall_ring(
		half: float, segw: float, wall_h: float, thick: float,
		gate_dir: String, gate_half: float, mat: StandardMaterial3D,
		arch_dirs: Array = [], arch_h := 7.0, arch_ats: Array = []) -> void:
	# arch_dirs: sides that get permanently open archways (lintel above, no gate)
	# so every ring can be passed on foot — blasting through remains optional.
	# arch_ats: coordinates of the archways along the wall (more = more ways in).
	var n := roundi(2.0 * half / segw)
	for i in range(n):
		var c := -half + segw * 0.5 + float(i) * segw
		var in_gate := absf(c) < gate_half
		var in_arch := false
		for a in arch_ats:
			if absf(c - float(a)) < segw * 0.5 + 0.1:   # a segment holding an arch
				in_arch = true
				break
		var lh := wall_h - arch_h                    # lintel height above the arch
		var ly := arch_h + lh * 0.5
		if gate_dir == "S" and in_gate:
			pass
		elif arch_dirs.has("S") and in_arch:
			_add_box(Vector3(segw, lh, thick), Vector3(c, ly, half), mat)
		else:
			_add_box(Vector3(segw, wall_h, thick), Vector3(c, wall_h * 0.5, half), mat)
		if gate_dir == "N" and in_gate:
			pass
		elif arch_dirs.has("N") and in_arch:
			_add_box(Vector3(segw, lh, thick), Vector3(c, ly, -half), mat)
		else:
			_add_box(Vector3(segw, wall_h, thick), Vector3(c, wall_h * 0.5, -half), mat)
		if gate_dir == "E" and in_gate:
			pass
		elif arch_dirs.has("E") and in_arch:
			_add_box(Vector3(thick, lh, segw), Vector3(half, ly, c), mat)
		else:
			_add_box(Vector3(thick, wall_h, segw), Vector3(half, wall_h * 0.5, c), mat)
		if gate_dir == "W" and in_gate:
			pass
		elif arch_dirs.has("W") and in_arch:
			_add_box(Vector3(thick, lh, segw), Vector3(-half, ly, c), mat)
		else:
			_add_box(Vector3(thick, wall_h, segw), Vector3(-half, wall_h * 0.5, c), mat)

func _build_crenellations(
		half: float, top_y: float, gate_dir: String,
		gate_half: float, out_off: float, mat: StandardMaterial3D) -> void:
	# merlons a man can stand behind (1.5 m), each with a dressed coping stone
	var step := 3.0
	var mh := 1.5
	var mw := 1.55
	var md := 0.7
	var y := top_y + mh * 0.5
	var edge := half + out_off
	var n := int(2.0 * half / step)
	# centuries of weather: some merlons are gone (fallen, at the wall's foot
	# outside), some snapped off short, most have lost their coping stones
	var rng := RandomNumberGenerator.new()
	rng.seed = int(half * 7.0 + top_y * 13.0)
	for i in range(n + 1):
		var c := -half + float(i) * step
		if absf(c) > half - 0.5:
			continue
		var in_gate := absf(c) < gate_half
		for side in ["S", "N", "E", "W"]:
			if gate_dir == side and in_gate:
				continue
			var ew: bool = side == "E" or side == "W"
			var sz := Vector3(md, mh, mw) if ew else Vector3(mw, mh, md)
			var p := Vector3(c, y, edge)
			var out := Vector3(0.0, 0.0, 1.0)
			match side:
				"N":
					p = Vector3(c, y, -edge)
					out = Vector3(0.0, 0.0, -1.0)
				"E":
					p = Vector3(edge, y, c)
					out = Vector3(1.0, 0.0, 0.0)
				"W":
					p = Vector3(-edge, y, c)
					out = Vector3(-1.0, 0.0, 0.0)
			var roll := rng.randf()
			if roll < 0.15:
				if _fk != null:
					var lie := Basis(Vector3.UP, rng.randf() * TAU).rotated(out.cross(Vector3.UP), rng.randf_range(1.1, 1.6))
					var foot := p + out * (rng.randf_range(7.6, 9.6) if half > 50.0 else rng.randf_range(1.6, 3.4))
					_fk.box(sz * Vector3(1.0, 0.8, 1.0), Transform3D(lie, Vector3(foot.x, 0.45, foot.z)), mat, false, 0.12)
					_fk.box(Vector3(0.5, 0.3, 0.42), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, top_y + 0.15, p.z) - out * 0.9), mat, false, 0.08)
				continue
			var h := mh if roll > 0.4 else mh * rng.randf_range(0.4, 0.75)
			_add_box(Vector3(sz.x, h, sz.z), Vector3(p.x, top_y + h * 0.5, p.z), mat)
			if _fk != null and h == mh and rng.randf() > 0.55:
				_fk.box(sz + Vector3(0.16, -mh + 0.16, 0.16), Transform3D(Basis.IDENTITY, p + Vector3(0.0, mh * 0.5 + 0.06, 0.0)), _fm["trim"], false, 0.05)

# Buttresses down the outer faces: a deep lower stage, a lighter upper one, each
# with a weathered top, clear of the openings in `skip` (south face only).
func _buttresses(
		half: float, h: float, thick: float,
		gate_dir: String, gate_half: float, mat: StandardMaterial3D, skip := []) -> void:
	var step := 12.0
	var face := half + thick * 0.5
	var n := int(2.0 * half / step)
	for i in range(n + 1):
		var c := -half + float(i) * step
		if absf(c) > half - 2.0:
			continue
		for side in ["S", "E", "W"]:
			if side == "S":
				var blocked := false
				for s in skip:
					if absf(c - float(s)) < 7.0:
						blocked = true
				if blocked:
					continue
			var out := Vector3(0, 0, 1) if side == "S" else (Vector3(1, 0, 0) if side == "E" else Vector3(-1, 0, 0))
			var along := Vector3(1, 0, 0) if side == "S" else Vector3(0, 0, 1)
			var base := out * face + along * (c if side == "S" else -c)
			if side != "S" and base.z < 30.0:
				continue                 # north of the shear wall: never seen
			var b := Basis(along, Vector3.UP, along.cross(Vector3.UP))
			if b.z.dot(out) < 0.0:
				b = Basis(-along, Vector3.UP, (-along).cross(Vector3.UP))
			if _fk == null:
				continue
			_fk.box(Vector3(2.0, h * 0.62, 1.8), Transform3D(b, base + out * 0.75 + Vector3(0.0, h * 0.31, 0.0)), mat)
			_fk.box(Vector3(1.5, h * 0.3, 1.1), Transform3D(b, base + out * 0.45 + Vector3(0.0, h * 0.77, 0.0)), mat, false)
			_fk.box(Vector3(2.0, 0.5, 2.2), Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(35.0)), base + out * 0.85 + Vector3(0.0, h * 0.63, 0.0)), _fm["trim"], false, 0.06)
			_fk.box(Vector3(1.5, 0.45, 1.4), Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(35.0)), base + out * 0.5 + Vector3(0.0, h * 0.93, 0.0)), _fm["trim"], false, 0.06)


# ------------------------------------------------------- wall dressing ------
# What turns a ring of boxes into a curtain wall: a corbelled machicolation
# gallery jutting from the top of every outer face, arrow slits in dressed-
# stone surrounds on the faces you can see, and iron torch brackets on the
# faces toward the baileys. Only the faces south of the shear wall are dressed:
# nothing north of it is ever seen up close.

# A face of a ring: [the outward normal, the axis it runs along, its distance
# out from the centre].
static func _faces(half: float, thick: float) -> Array:
	var d := half + thick * 0.5
	return [["S", Vector3(0, 0, 1), Vector3(1, 0, 0), d], ["E", Vector3(1, 0, 0), Vector3(0, 0, -1), d],
		["W", Vector3(-1, 0, 0), Vector3(0, 0, 1), d], ["N", Vector3(0, 0, -1), Vector3(-1, 0, 0), d]]

# Where a point `a` along face `f` (and `out` beyond it, `y` up) is in the world.
static func _on_face(f: Array, a: float, out: float, y: float) -> Vector3:
	return (f[1] as Vector3) * (float(f[3]) + out) + (f[2] as Vector3) * a + Vector3(0.0, y, 0.0)

static func _face_basis(f: Array) -> Basis:
	var along: Vector3 = f[2]
	return Basis(along, Vector3.UP, along.cross(Vector3.UP))

# Is the point `a` along face `f` somewhere the dressing may go (south of the
# shear wall, clear of the openings in `skip`)?
static func _dress_ok(f: Array, a: float, half: float, skip: Array, clear: float) -> bool:
	var p := _on_face(f, a, 0.0, 0.0)
	if p.z < 30.0:
		return false
	if f[0] == "S":
		for s in skip:
			if absf(a - float(s)) < clear:
				return false
	return absf(a) < half - 2.5

func _wall_dress(half: float, wall_h: float, thick: float, skip: Array) -> void:
	var trim: Material = _fm["trim"]
	var dark: Material = _fm["dark"]
	for f in _faces(half, thick):
		if f[0] == "N":
			continue
		var b := _face_basis(f)
		var out: Vector3 = f[1]
		# the gallery: corbels under a parapet that oversails the face
		var a := -half - thick * 0.5
		while a <= half + thick * 0.5:
			if _on_face(f, a, 0.0, 0.0).z > 30.0:
				_fk.box(Vector3(0.45, 1.0, 0.75), Transform3D(b, _on_face(f, a, 0.36, wall_h - 1.35)), trim, false, 0.08)
			a += 1.5
		# the parapet: the east and west faces run along z (east toward -z, west
		# toward +z), and only their stretch south of the shear wall is dressed
		var lo := -half - thick * 0.5
		var hi := half + thick * 0.5
		if f[0] == "E":
			hi = minf(hi, -30.0)
		elif f[0] == "W":
			lo = maxf(lo, 30.0)
		var mid := (lo + hi) * 0.5
		_fk.box(Vector3(hi - lo, 0.8, 0.9), Transform3D(b, _on_face(f, mid, 0.34, wall_h - 0.45)), trim, false, 0.1)
		# slits: outward between the buttresses, inward lower down toward the baileys
		var s := -half + 6.0
		while s < half:
			if _dress_ok(f, s, half, skip, 7.0):
				_slit(b, _on_face(f, s, 0.0, wall_h * 0.52), out)
			var inner := _on_face(f, s, -thick, wall_h * 0.42)
			if _dress_ok(f, s, half, skip, 7.0) and inner.z > 30.0:
				_slit(b, inner, -out)
			s += 12.0
		# torch brackets toward the baileys, every 24 m
		var t := -half + 12.0
		while t < half:
			var p := _on_face(f, t, -thick - 0.05, 3.6)
			if _dress_ok(f, t, half, skip, 9.0) and p.z > 30.0:
				_wall_torch(p, -out)
			t += 24.0

# An arrow slit: the dark slot, its jambs, lintel and sill in dressed stone.
func _slit(b: Basis, at: Vector3, out: Vector3) -> void:
	var trim: Material = _fm["trim"]
	_fk.box(Vector3(0.2, 1.9, 0.06), Transform3D(b, at + out * 0.025), _fm["dark"], false, 0.0, false)
	for sx in [-1.0, 1.0]:
		_fk.box(Vector3(0.2, 2.25, 0.14), Transform3D(b, at + b.x * (sx * 0.22) + out * 0.05), trim, false, 0.03, false)
	_fk.box(Vector3(0.75, 0.22, 0.16), Transform3D(b, at + Vector3(0.0, 1.2, 0.0) + out * 0.06), trim, false, 0.04, false)
	_fk.box(Vector3(0.7, 0.16, 0.2), Transform3D(b, at - Vector3(0.0, 1.1, 0.0) + out * 0.07), trim, false, 0.04, false)

# An iron bracket with a burning torch in it (no light of its own: just a warm
# point in the stone).
func _wall_torch(at: Vector3, out: Vector3) -> void:
	var b := Basis(out.cross(Vector3.UP).normalized(), Vector3.UP, out)
	_fk.box(Vector3(0.1, 0.1, 0.5), Transform3D(b, at + out * 0.25), _mat_metal, false, 0.0, false)
	_fk.cyl(0.07, 0.11, 0.55, Transform3D(Basis.IDENTITY, at + out * 0.5 + Vector3(0.0, 0.25, 0.0)), _mat_wood, false, 6, false)
	_fk.box(Vector3(0.22, 0.34, 0.22), Transform3D(Basis(Vector3.UP, 0.6), at + out * 0.5 + Vector3(0.0, 0.66, 0.0)), _fm["glow"], false, 0.06, false)

# A round tower: a battered foot, its shaft, a string course, a corbelled
# fighting top with merlons, a slate cone with a finial, slits up its face.
# `face` turns the slits toward where they are seen from.
func _round_tower2(at: Vector3, r: float, h: float, face: Vector3, collide := true) -> void:
	var stone := _mat_stone
	var trim: Material = _fm["trim"]
	_fk.cyl(r + 0.7, r, 3.6, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 1.8, 0.0)), stone, collide, 28)
	_fk.cyl(r, r, h, Transform3D(Basis.IDENTITY, at + Vector3(0.0, h * 0.5, 0.0)), stone, collide, 28)
	_fk.cyl(r + 0.18, r + 0.18, 0.5, Transform3D(Basis.IDENTITY, at + Vector3(0.0, h * 0.62, 0.0)), trim, false, 28)
	# the fighting top: corbels round, then a drum that oversails them
	var n := int(TAU * r / 1.4)
	for i in n:
		var a := TAU * float(i) / float(n)
		var d := Vector3(cos(a), 0.0, sin(a))
		_fk.box(Vector3(0.45, 1.0, 0.75), Transform3D(Basis(Vector3.UP, -a + PI * 0.5), at + d * (r + 0.32) + Vector3(0.0, h - 1.1, 0.0)), trim, false, 0.08)
	_fk.cyl(r + 0.65, r + 0.65, 1.6, Transform3D(Basis.IDENTITY, at + Vector3(0.0, h + 0.2, 0.0)), stone, false, 28)
	var m := int(TAU * (r + 0.4) / 2.6)
	for i in m:
		var a := TAU * (float(i) + 0.5) / float(m)
		var d := Vector3(cos(a), 0.0, sin(a))
		_fk.box(Vector3(1.3, 1.4, 0.6), Transform3D(Basis(Vector3.UP, -a + PI * 0.5), at + d * (r + 0.4) + Vector3(0.0, h + 1.7, 0.0)), stone, false, 0.08)
	# (on the ruin, the gatehouse's west tower and two along the shear wall have
	# lost their roofs: a ring of slate left at the eaves, and the bare rafters,
	# some snapped short, standing up out of it against the sky)
	var roofless := _level == 0 and ((at.z > 90.0 and at.x < 0.0) or (at.z < 40.0 and (is_equal_approx(at.x, -76.0) or is_equal_approx(at.x, 24.0))))
	if roofless:
		var rh := r * 2.0 + 2.0
		_fk.cyl(r + 1.0, (r + 1.0) * 0.6, rh * 0.36, Transform3D(Basis.IDENTITY, at + Vector3(0.0, h + 1.0 + rh * 0.18, 0.0)), _fm["slate"], false, 28)
		var apex := at + Vector3(0.0, h + 1.0 + rh, 0.0)
		for k in 8:
			var a := TAU * float(k) / 8.0 + 0.2
			var foot := at + Vector3(cos(a) * r * 0.85, h + 1.0 + rh * 0.3, sin(a) * r * 0.85)
			var dir := (apex - foot).normalized()
			var len: float = foot.distance_to(apex) * float([0.95, 0.5, 0.7, 0.35, 0.85, 0.45, 0.6, 0.3][k])
			_fk.box(Vector3(0.22, 0.22, len), Transform3D(Basis.looking_at(dir, Vector3.UP), foot + dir * len * 0.5), _mat_wood, false, 0.0)
	else:
		_fk.cyl(r + 1.0, 0.0, r * 2.0 + 2.0, Transform3D(Basis.IDENTITY, at + Vector3(0.0, h + 1.0 + r + 1.0, 0.0)), _fm["slate"], false, 28)
		_fk.cyl(0.06, 0.06, 2.0, Transform3D(Basis.IDENTITY, at + Vector3(0.0, h + 2.0 * r + 4.0, 0.0)), _mat_metal, false, 6)
		_fk.cyl(0.22, 0.22, 0.3, Transform3D(Basis.IDENTITY, at + Vector3(0.0, h + 2.0 * r + 3.2, 0.0)), _fm["gold"], false, 8)
	# slits in rings up the shaft, turned toward `face`
	var base := atan2(face.z, face.x)
	for row in [0.3, 0.55, 0.8]:
		for k in [-1.0, 0.0, 1.0]:
			var a: float = base + k * 0.7
			var d := Vector3(cos(a), 0.0, sin(a))
			_slit(Basis(Vector3.UP, -a + PI * 0.5), at + d * r + Vector3(0.0, h * float(row), 0.0), d)

# The shear wall that closes the playable strip to the north: buttressed, slit,
# machicolated and crenellated along its south face, with four tall roofed
# towers rising behind it.
func _shear_dress() -> void:
	var trim: Material = _fm["trim"]
	var f := ["S", Vector3(0, 0, 1), Vector3(1, 0, 0), 41.5]
	var b := _face_basis(f)
	var x := -90.0
	while x <= 90.0:
		if absf(x) < 62.0 or (absf(x) > 72.0 and absf(x) < 88.0):
			_fk.box(Vector3(2.0, 13.0, 1.8), Transform3D(b, Vector3(x, 6.5, 42.3)), _mat_stone)
			_fk.box(Vector3(1.5, 7.0, 1.1), Transform3D(b, Vector3(x, 16.5, 42.0)), _mat_stone, false)
			_fk.box(Vector3(2.0, 0.5, 2.2), Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(35.0)), Vector3(x, 13.2, 42.4)), trim, false, 0.06)
		x += 12.0
	x = -84.0
	while x <= 84.0:
		if absf(x) > 4.0 and absf(absf(x) - 68.0) > 4.0:
			_slit(b, Vector3(x, 11.5, 41.5), Vector3.BACK)
		x += 12.0
	_fk.box(Vector3(200.0, 0.5, 0.5), Transform3D(Basis.IDENTITY, Vector3(0.0, 15.6, 41.7)), trim, false, 0.08)
	x = -99.0
	while x <= 99.0:
		_fk.box(Vector3(0.45, 1.0, 0.75), Transform3D(b, Vector3(x, 22.6, 41.85)), trim, false, 0.08)
		x += 1.5
	_fk.box(Vector3(200.0, 0.8, 0.9), Transform3D(Basis.IDENTITY, Vector3(0.0, 23.55, 41.85)), trim, false, 0.1)
	for tx in [-76.0, -24.0, 24.0, 76.0]:
		_round_tower2(Vector3(tx, 0.0, 35.5), 4.6, 33.0, Vector3.BACK)

# The gatehouse: two great round towers flanking the outer gate, a machicolated
# block over the passage between them.
func _gatehouse() -> void:
	for sx in [-1.0, 1.0]:
		_round_tower2(Vector3(sx * 10.0, 0.0, 93.0), 5.2, 27.0, Vector3(sx * 0.4, 0.0, 1.0).normalized())
	_fk.box(Vector3(10.4, 8.0, 5.4), Transform3D(Basis.IDENTITY, Vector3(0.0, 24.0, 93.0)), _mat_stone)
	var x := -4.5
	while x <= 4.6:
		_fk.box(Vector3(0.45, 1.0, 0.75), Transform3D(Basis.IDENTITY, Vector3(x, 26.9, 96.05)), _fm["trim"], false, 0.08)
		x += 1.5
	_fk.box(Vector3(10.6, 0.8, 0.9), Transform3D(Basis.IDENTITY, Vector3(0.0, 27.85, 96.05)), _fm["trim"], false, 0.1)
	for mx in [-3.6, -1.2, 1.2, 3.6]:
		_fk.box(Vector3(1.3, 1.4, 0.6), Transform3D(Basis.IDENTITY, Vector3(mx, 28.95, 96.1)), _mat_stone, false, 0.08)
	# the gate's own arch face: a dressed-stone frame round the passage
	for gx in [-4.3, 4.3]:
		_fk.box(Vector3(0.6, 4.6, 0.5), Transform3D(Basis.IDENTITY, Vector3(gx, 2.3, 94.2)), _fm["trim"], false, 0.06)
	_fk.box(Vector3(9.2, 0.7, 0.55), Transform3D(Basis.IDENTITY, Vector3(0.0, 4.55, 94.2)), _fm["trim"], false, 0.08)

# A watch turret cantilevered off a bastion's prow on corbelling, roofed in slate.
func _bartizan(at: Vector3, out: Vector3) -> void:
	_fk.cyl(0.35, 1.45, 2.2, Transform3D(Basis.IDENTITY, at + Vector3(0.0, -1.1, 0.0)), _fm["trim"], false, 16)
	_fk.cyl(1.45, 1.45, 4.2, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 2.1, 0.0)), _mat_stone, true, 16)
	_fk.cyl(1.75, 0.0, 3.8, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 6.1, 0.0)), _fm["slate"], false, 16)
	_fk.cyl(0.18, 0.18, 0.25, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 8.1, 0.0)), _fm["gold"], false, 8)
	_slit(Basis(Vector3.UP, -atan2(out.z, out.x) + PI * 0.5), at + out * 1.45 + Vector3(0.0, 2.3, 0.0), out)

# A stair flight hugging a ring wall's inner face, climbing to the rampart top.
# side: which wall ("N"/"S"/"E"/"W"); along0: start coordinate along the wall;
# dir: +1/-1 ascent direction; span: squeeze the flight into this run (0: its
# own pace) where a cross wall stands at its head. The treads are trim over one
# solid ramp (what you walk on); the stone under them is solid too, so you can
# never walk into the stair's mass, and sits wholly under the ramp, out of the
# navmesh's way. Slightly embedded in the wall face so its head joins the rampart.
const UNDERSTAIR := 3.0    # headroom left under a rampart flight where it is high enough (2.6 until 2026-11-17: the tall men walked in under it and wedged)

func _wall_stairs(side: String, half: float, thick: float, wall_h: float, along0: float, dir: float, span := 0.0) -> void:
	var rise := 0.46
	var run := 0.8
	if span > 0.0:
		run = span / float(ceili(wall_h / rise))
	var width := 4.0
	var steps := int(ceil(wall_h / rise))
	var bh := rise * 2.6
	var lat := half - thick * 0.5 - width * 0.5 + 0.2   # stair strip centre against the face
	for i in range(steps):
		var top_y := minf(rise * float(i + 1), wall_h + 0.04)
		var along := along0 + dir * (run * float(i) + run * 0.5)
		var fill_h := top_y - bh                         # solid column under the tread...
		var fill_lo := 0.0
		if fill_h > UNDERSTAIR + 0.3:                    # ...but where the flight is high, carried
			fill_lo = UNDERSTAIR                         # over an open way beneath (the outer bailey's
			fill_h -= UNDERSTAIR                         # east and west ends are reached under its flights)
		match side:
			"S":
				_deco(Vector3(run, bh, width), Vector3(along, top_y - bh * 0.5, lat), _mat_stone)
				if fill_h > 0.3:
					_add_box(Vector3(run, fill_h, width), Vector3(along, fill_lo + fill_h * 0.5, lat), _mat_stone, 0.0)
			"N":
				_deco(Vector3(run, bh, width), Vector3(along, top_y - bh * 0.5, -lat), _mat_stone)
				if fill_h > 0.3:
					_add_box(Vector3(run, fill_h, width), Vector3(along, fill_lo + fill_h * 0.5, -lat), _mat_stone, 0.0)
			"E":
				_deco(Vector3(width, bh, run), Vector3(lat, top_y - bh * 0.5, along), _mat_stone)
				if fill_h > 0.3:
					_add_box(Vector3(width, fill_h, run), Vector3(lat, fill_lo + fill_h * 0.5, along), _mat_stone, 0.0)
			"W":
				_deco(Vector3(width, bh, run), Vector3(-lat, top_y - bh * 0.5, along), _mat_stone)
				if fill_h > 0.3:
					_add_box(Vector3(width, fill_h, run), Vector3(-lat, fill_lo + fill_h * 0.5, along), _mat_stone, 0.0)

	# A continuous ramp surface laid into the flight. The stepped boxes on their own
	# are too shallow-treaded for the navmesh to link (0.8 m treads against a 1.0 m
	# agent), so the ramparts always baked as an isolated island and nothing could
	# path up to the wall-top sentries. This slab gives Recast one clean sub-45°
	# slope up the same line; the flight still reads as a stair.
	var total_run := run * float(steps)
	var ang := rad_to_deg(atan(wall_h / total_run))
	var ramp_len: float = sqrt(total_run * total_run + wall_h * wall_h)
	# (run on 0.6 m into the floor at the foot: the slab's end face left an
	# undercut lip there that stopped you walking straight onto it)
	var back := deg_to_rad(ang)
	var amid := along0 + dir * total_run * 0.5 - dir * cos(back) * 0.3
	var ay := wall_h * 0.5 - sin(back) * 0.3
	ramp_len += 0.6
	match side:
		"S":
			_solid_box(Vector3(ramp_len, 0.3, width), Vector3(amid, ay, lat), Vector3(0.0, 0.0, ang * dir), _mat_stone)
		"N":
			_solid_box(Vector3(ramp_len, 0.3, width), Vector3(amid, ay, -lat), Vector3(0.0, 0.0, ang * dir), _mat_stone)
		"E":
			_solid_box(Vector3(width, 0.3, ramp_len), Vector3(lat, ay, amid), Vector3(-ang * dir, 0.0, 0.0), _mat_stone)
		"W":
			_solid_box(Vector3(width, 0.3, ramp_len), Vector3(-lat, ay, amid), Vector3(-ang * dir, 0.0, 0.0), _mat_stone)
func _stairs(x: float, z0: float, steps: int, mat: StandardMaterial3D) -> void:
	var rise := 0.46
	var run := 0.8
	var width := 4.0
	# Each step is a SHORT block (overlapping the one below for support) rather than
	# a full-height slab, so a grenade blast fully engulfs and destroys any step.
	var bh := rise * 2.6
	for i in range(steps):
		var top_y := rise * float(i + 1)
		var z := z0 + run * float(i) + run * 0.5
		_add_box(Vector3(width, bh, run), Vector3(x, top_y - bh * 0.5, z), mat)
		var fill_h := top_y - bh                     # solid beneath the tread
		if fill_h > 0.3:
			_add_box(Vector3(width, fill_h, run), Vector3(x, fill_h * 0.5, z), mat)

func _keep() -> void:
	# The donjon: the thing you see over every wall. A battered foot, a massive
	# body with clasping buttresses, a string course, crenellations; four slender
	# corner turrets and a great tower rising out of it, all capped in steep slate
	# with gold finials; tall windows, a few of them lit.
	# It stands beyond the shear wall and is never reached, so it is built for its
	# silhouette.
	var mk := _mat_keep
	_add_box(Vector3(34.0, 1.4, 34.0), Vector3(0.0, 0.7, 0.0), mk)                    # plinth
	_add_box(Vector3(25.0, 5.0, 25.0), Vector3(0.0, 2.5, 0.0), mk)                    # battered foot
	_add_box(Vector3(22.0, 30.0, 22.0), Vector3(0.0, 15.0, 0.0), mk)                  # the body
	_build_crenellations(11.0, 30.0, "X", 0.0, 0.0, mk)
	_cordon(11.0, 22.0, 1.0, mk)
	_cordon(11.0, 11.0, 1.0, mk)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_box(Vector3(3.2, 31.0, 3.2), Vector3(sx * 10.4, 15.5, sz * 10.4), mk)        # clasping buttresses
			_add_box(Vector3(4.0, 13.0, 4.0), Vector3(sx * 9.6, 36.5, sz * 9.6), mk)         # corner turrets
			if _fk != null:
				_fk.cyl(3.4, 0.0, 9.0, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(sx * 9.6, 47.5, sz * 9.6)), _fm["slate"], false, 4)
				_fk.cyl(0.16, 0.16, 0.3, Transform3D(Basis.IDENTITY, Vector3(sx * 9.6, 52.2, sz * 9.6)), _fm["gold"], false, 8)
	# the great tower
	_add_box(Vector3(10.0, 25.0, 10.0), Vector3(0.0, 42.5, 0.0), mk)
	_build_crenellations(5.0, 55.0, "X", 0.0, 0.0, mk)
	_cordon(5.0, 48.0, 0.8, mk)
	if _fk == null:
		return
	_fk.cyl(8.2, 0.0, 19.0, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0.0, 66.0, 0.0)), _fm["slate"], false, 4)
	_fk.cyl(0.1, 0.1, 3.0, Transform3D(Basis.IDENTITY, Vector3(0.0, 76.5, 0.0)), _mat_metal, false, 6)
	_fk.cyl(0.3, 0.3, 0.4, Transform3D(Basis.IDENTITY, Vector3(0.0, 75.6, 0.0)), _fm["gold"], false, 8)
	# windows: tall dark lancets in dressed surrounds, a few lit from inside
	var lit := [Vector2i(0, 1), Vector2i(2, 2), Vector2i(1, 0)]
	for fi in 4:
		var out := [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD][fi] as Vector3
		var b := Basis(out.cross(Vector3.UP).normalized(), Vector3.UP, out)
		for row in 2:
			for col in 3:
				var at := out * 11.02 + b.x * (float(col) - 1.0) * 5.5 + Vector3(0.0, 8.0 + float(row) * 9.0, 0.0)
				var glow := lit.has(Vector2i(col, row)) and fi < 2
				# (dark now, all but one: someone has strung an electric light in there)
				_fk.box(Vector3(1.0, 2.6, 0.08), Transform3D(b, at), _fm["lamp"] if glow and fi == 0 and row == 0 else _fm["dark"], false, 0.0, false)
				for sxx in [-1.0, 1.0]:
					_fk.box(Vector3(0.28, 3.0, 0.22), Transform3D(b, at + b.x * (sxx * 0.62) + out * 0.08), _fm["trim"], false, 0.04, false)
				_fk.box(Vector3(1.6, 0.34, 0.26), Transform3D(b, at + Vector3(0.0, 1.62, 0.0) + out * 0.1), _fm["trim"], false, 0.05, false)
				_fk.box(Vector3(1.5, 0.22, 0.32), Transform3D(b, at - Vector3(0.0, 1.45, 0.0) + out * 0.12), _fm["trim"], false, 0.05, false)
		var tat := out * 5.02 + Vector3(0.0, 43.0, 0.0)
		_fk.box(Vector3(1.0, 3.2, 0.08), Transform3D(b, tat), _fm["dark"], false, 0.0, false)

func _barricades() -> void:
	# staggered timber lines before the outer gate
	_add_box(Vector3(11.0, 1.4, 0.8), Vector3(-7.0, 0.7, 100.6), _mat_wood)
	_add_box(Vector3(11.0, 1.4, 0.8), Vector3(8.0, 0.7, 104.0), _mat_wood)
	_add_box(Vector3(9.0, 1.3, 0.8), Vector3(-6.0, 0.65, 109.0), _mat_wood)
	# sandbag firing lines dug in behind each gate
	# the firing line behind the outer gate, split down the middle so the gate
	# stays a way through (it was a closed line, and with the cover beside it
	# the whole passage was shut to anyone who could not jump it)
	_sandbag_line(Vector3(-5.0, 0.0, 86.0), 4.6, true)
	_sandbag_line(Vector3(5.0, 0.0, 86.0), 4.6, true)
	_sandbag_line(Vector3(0.0, 0.0, 63.0), 14.0, true)
	_sandbag_line(Vector3(0.0, 0.0, -30.0), 14.0, true)
	_add_box(Vector3(7.0, 1.3, 0.8), Vector3(-6.0, 0.65, 58.0), _mat_wood)
	_add_box(Vector3(7.0, 1.3, 0.8), Vector3(6.0, 0.65, -26.0), _mat_wood)

func _add_blockhouse(
		cx: float, cz: float, w: float, d: float, h: float,
		door_dir: String, mat: StandardMaterial3D) -> void:
	var t := 0.6
	var door := 3.5
	var hw := w * 0.5
	var hd := d * 0.5
	var flank_w := (w - door) * 0.5
	var off_w := door * 0.5 + flank_w * 0.5
	var flank_d := (d - door) * 0.5
	var off_d := door * 0.5 + flank_d * 0.5
	if door_dir == "S":
		_add_box(Vector3(flank_w, h, t), Vector3(cx - off_w, h * 0.5, cz + hd), mat)
		_add_box(Vector3(flank_w, h, t), Vector3(cx + off_w, h * 0.5, cz + hd), mat)
	else:
		_add_box(Vector3(w, h, t), Vector3(cx, h * 0.5, cz + hd), mat)
	if door_dir == "N":
		_add_box(Vector3(flank_w, h, t), Vector3(cx - off_w, h * 0.5, cz - hd), mat)
		_add_box(Vector3(flank_w, h, t), Vector3(cx + off_w, h * 0.5, cz - hd), mat)
	else:
		_add_box(Vector3(w, h, t), Vector3(cx, h * 0.5, cz - hd), mat)
	if door_dir == "E":
		_add_box(Vector3(t, h, flank_d), Vector3(cx + hw, h * 0.5, cz - off_d), mat)
		_add_box(Vector3(t, h, flank_d), Vector3(cx + hw, h * 0.5, cz + off_d), mat)
	else:
		_add_box(Vector3(t, h, d), Vector3(cx + hw, h * 0.5, cz), mat)
	if door_dir == "W":
		_add_box(Vector3(t, h, flank_d), Vector3(cx - hw, h * 0.5, cz - off_d), mat)
		_add_box(Vector3(t, h, flank_d), Vector3(cx - hw, h * 0.5, cz + off_d), mat)
	else:
		_add_box(Vector3(t, h, d), Vector3(cx - hw, h * 0.5, cz), mat)
	# weak wooden door filling the doorway (~5 shots to break)
	if door_dir == "S":
		_add_box(Vector3(door, h, t), Vector3(cx, h * 0.5, cz + hd), _mat_wood, 0.0)
	elif door_dir == "N":
		_add_box(Vector3(door, h, t), Vector3(cx, h * 0.5, cz - hd), _mat_wood, 0.0)
	elif door_dir == "E":
		_add_box(Vector3(t, h, door), Vector3(cx + hw, h * 0.5, cz), _mat_wood, 0.0)
	elif door_dir == "W":
		_add_box(Vector3(t, h, door), Vector3(cx - hw, h * 0.5, cz), _mat_wood, 0.0)
	_add_box(Vector3(w + 0.4, 0.5, d + 0.4), Vector3(cx, h + 0.2, cz), mat)

# A gateway. The gate leaf used to be the breach point — you shot it open to get
# through. With map destruction retired the passage simply stands open: the
# portcullis is winched up into the head of the arch and its teeth hang above
# head height, so the route reads as a gate you walk through rather than a wall
# you have to break. (Restore GATE_HP infill here if destruction ever returns.)
func _gate(cx: float, cz: float, width: float, height: float, thick: float, along_x: bool) -> void:
	var clear := 4.2                        # walk-through headroom
	if height <= clear + 1.0:
		return                               # too short to fill: leave it a bare opening
	var head := height - clear
	var hsize := Vector3(width, head, thick) if along_x else Vector3(thick, head, width)
	_add_box(hsize, Vector3(cx, clear + head * 0.5, cz), _mat_wood, 0.0)
	# raised portcullis teeth, hanging clear of the walkway (collisionless)
	var bars := maxi(2, int(width / 1.3))
	for i in range(bars + 1):
		var t := -width * 0.5 + float(i) * (width / float(bars))
		var bpos: Vector3 = Vector3(cx + t, clear - 0.4, cz) if along_x else Vector3(cx, clear - 0.4, cz + t)
		_deco(Vector3(0.16, 1.0, 0.16) if along_x else Vector3(0.16, 1.0, 0.16), bpos, _mat_metal)

func _scatter_props() -> void:
	var crates := [
		Vector3(-8.0, 0.0, 50.0), Vector3(-6.0, 0.0, 48.5), Vector3(-7.0, 1.0, 49.0),
		Vector3(20.0, 0.0, 30.0), Vector3(21.6, 0.0, 30.0),
		Vector3(-30.0, 0.0, -22.0), Vector3(30.0, 0.0, 24.0),
	]
	for c in crates:
		_add_box(Vector3(1.4, 1.4, 1.4), c + Vector3(0.0, 0.7, 0.0), _mat_wood)
	var barrels := [
		Vector3(12.0, 0.0, 54.0), Vector3(13.6, 0.0, 53.0),
		Vector3(-24.0, 0.0, 32.0), Vector3(44.0, 0.0, -8.0),
	]
	for b in barrels:
		_add_cyl(0.55, 1.5, b + Vector3(0.0, 0.75, 0.0), _mat_metal)
	_sandbag_line(Vector3(0.0, 0.0, 46.0), 10.0, true)
	_sandbag_line(Vector3(-44.0, 0.0, 10.0), 8.0, false)
	_sandbag_line(Vector3(44.0, 0.0, 10.0), 8.0, false)

func _sandbag_line(origin: Vector3, length: float, along_x: bool) -> void:
	var step := 0.95
	var n := int(length / step)
	for i in range(n):
		var off := -length * 0.5 + float(i) * step + step * 0.5
		var p := origin + (Vector3(off, 0.45, 0.0) if along_x else Vector3(0.0, 0.45, off))
		_add_box(Vector3(0.9, 0.45, 0.5), p, _mat_sand)
		_add_box(Vector3(0.9, 0.45, 0.5), p + Vector3(0.0, 0.42, 0.0), _mat_sand)

# ================================== THE RUN ====================================
# The run around the maps: its flow (_begin_run, _level_complete), boss stages
# (_boss_stage_setup, spawn_add, the boss bar), the drop pod and the shop in
# orbit, the leaderboards, display and sound settings, the debug menu.

# ---- roguelike run flow ----
func _begin_run() -> void:
	# env hook: BOSS_FORCE=badman|behemoth|wynard|rain drops straight into that fight
	if OS.get_environment("BOSS_FORCE") != "":
		_begin_boss_run(OS.get_environment("BOSS_FORCE"))
		return
	_dbg_boss = "auto"
	_debug_run = false
	_story = true
	_run_time = 0.0
	_boss_log = []
	_stage = 0
	_last_theme = ""
	_last_surge = false
	_intro_shop = true
	_first_landing = true
	_storm = 0
	_briefed = false
	_owned = {"pistol": true, "smg": false, "rifle": false, "shotgun": false, "lmg": false, "launcher": false, "atrifle": false}
	_saved_ammo = {}
	_saved_hp = PLAYER_MAX_HP
	_saved_kits = 0
	_saved_c4 = 3
	_saved_adren = Vector2.ZERO
	_saved_weapon = "pistol"
	_upgrades = {}
	_last_map = -1
	_enter_shop()    # start in the shop, then out to a random map through the portal

# Debug entry (BOSS_FORCE env, and the probes that use it): drop straight into a
# boss arena with every weapon and a full medkit pouch.
func _begin_boss_run(which: String) -> void:
	_dbg_boss = which
	_debug_run = true
	_story = false
	_boss_log = []
	_stage = 5                     # a boss stage in free play: (stage + 1) % FREE_BOSS_EVERY == 0
	_owned = {"pistol": true, "smg": true, "rifle": true, "shotgun": true, "lmg": true, "launcher": true, "atrifle": true}
	_saved_ammo = {}
	_saved_hp = PLAYER_MAX_HP
	_saved_kits = 3
	_saved_c4 = 3
	_saved_adren = Vector2.ZERO
	_saved_weapon = "pistol"
	_upgrades = {}
	_last_map = -1
	_goto_random_map()

func _goto_random_map() -> void:
	var pool := _map_pool()
	var pick: int = pool[randi() % pool.size()]
	if OS.get_environment("MAP_FORCE") != "":
		pick = int(OS.get_environment("MAP_FORCE"))   # debug: the next map is this one (like BOSS_FORCE)
	_last_map = pick
	_level = pick
	# deferred: entering via the shop portal is a physics callback — a synchronous
	# reload would tear down every collision body mid-flush
	get_tree().reload_current_scene.call_deferred()

# The maps the next stage may be fought on: any but the last one. The story
# fixes three: the Bad Man is always met in the Penthouse, Wynard in the
# Auditorium (it is his and nobody else's), the Behemoth over the Rooftops
# (even straight after a stage there). And THE RAIN on the Shoreline (2026-11-17:
# the ending is walked out there, ENDING_AT).
func _map_pool() -> Array:
	var from: Array = MAPS
	if _story_boss() == "badman":
		return [6]
	elif _story_boss() == "wynard":
		return [5]                   # (his ring: the Auditorium)
	elif _story_boss() == "behemoth":
		return [2]
	elif _story_boss() == "rain" or _dbg_boss == "rain":
		return [8]                   # (the Shoreline, so the ending's walk is always the same one)
	elif _story_boss() == "host":
		from = HOST_MAPS
	var pool := []
	for m in from:
		if m != _last_map:
			pool.append(m)
	return pool

# The boss the story fixes for this stage ("" when it leaves it to chance).
func _story_boss() -> String:
	if not _story or _dbg_boss != "auto":
		return ""
	return str(STORY_BOSSES.get(_stage, ""))

func _return_to_menu() -> void:
	_level = -1
	get_tree().reload_current_scene.call_deferred()

# Enemy density for this stage: starts at ~0.2x a map's full garrison and climbs
# past 1x on deep runs.
func _density() -> float:
	return minf(0.2 + 0.13 * float(_stage), 1.8)

# ---- boss stages: every 5th stage of the story the map
# belongs to a boss (unless the debug menu said otherwise for the stage it
# deployed into) ----
func _is_boss_stage() -> bool:
	match _dbg_boss:
		"auto":
			return (_stage + 1) % boss_every() == 0
		"none":
			return false
		_:
			return true

# Called first by every map's spawner. On a boss stage the normal garrison is
# skipped: one of the bosses takes the field instead (each brings its own adds).
# `sky` is the map's boss anchor (the Behemoth's orbit centre + altitude).
func _boss_stage_setup(sky: Vector3) -> bool:
	if not _is_boss_stage():
		return false
	_boss_alive = true
	_bots_alive = 0
	var boss := CharacterBody3D.new()
	var forced := OS.get_environment("BOSS_FORCE")
	if _dbg_boss != "auto" and _dbg_boss != "none" and _dbg_boss != "random":
		forced = _dbg_boss
	var choice := forced
	if choice == "":
		choice = _story_boss()
		if choice == "behemoth" and not (_level in SKY_MAPS):
			choice = ""        # (a debug deploy onto a roofed map: let chance pick one that fits)
	if choice == "":
		# the Behemoth is a flying fortress and needs open sky: never the
		# catacombs, the penthouse or the cathedral's nave.
		# Wynard and the Bad Man are ground duellists, and THE RAIN rains
		# anywhere, so they fit anywhere. (In the story THE RAIN is its end, met
		# at wave 25 and nowhere else.)
		var pool := ["behemoth", "badman", "wynard", "rain"] if _level in SKY_MAPS else ["badman", "wynard", "rain"]
		if _level in HOST_MAPS:
			pool.append("host")
		if _story:
			pool.erase("rain")
			pool.erase("host")
		# never the one you just beat, if there is another; then one met least this run
		var last: String = str(_boss_log.back()) if not _boss_log.is_empty() else ""
		var fresh := pool.filter(func(k: String) -> bool: return k != last)
		if fresh.is_empty():
			fresh = pool
		var least := 99
		for k: String in fresh:
			least = mini(least, _boss_log.count(k))
		fresh = fresh.filter(func(k: String) -> bool: return _boss_log.count(k) == least)
		choice = fresh[randi() % fresh.size()]
	_boss_log.append(choice)
	match choice:
		"behemoth":
			boss.set_script(load("res://scripts/behemoth.gd"))
			boss.position = sky
		"wynard":
			boss.set_script(load("res://scripts/wynard.gd"))
			boss.position = GROUND_BOSS_AT.get(_level, Vector3(sky.x, 2.0, sky.z))
		"rain":
			boss.set_script(load("res://scripts/rain.gd"))
			boss.position = GROUND_BOSS_AT.get(_level, Vector3(sky.x, 2.0, sky.z))   # (he finds his own place once the navmesh is up)
		"host":
			boss.set_script(load("res://scripts/host.gd"))
			boss.position = GROUND_BOSS_AT.get(_level, Vector3(sky.x, 2.0, sky.z))
		_:
			boss.set_script(load("res://scripts/badman.gd"))
			boss.position = GROUND_BOSS_AT.get(_level, Vector3(sky.x, 2.0, sky.z))
	if choice != "behemoth" and GROUND_BOSS_YAW.has(_level):
		boss.rotation.y = float(GROUND_BOSS_YAW[_level])
	add_child(boss)
	_boss_node = boss
	_boss_home = boss.global_position
	_boss_sky = sky
	_boss_gone = 0
	_runlog("stage %d (wave %d) on map %d: %s set down at %s" % [_stage, _stage + 1, _level, choice, str(_boss_home.snapped(Vector3(0.1, 0.1, 0.1)))])
	_update_enemy_label()
	if _debug_run and _dbg_cutscenes and not (_story and (choice == "badman" or choice == "wynard" or choice == "host" or choice == "behemoth" or choice == "rain")):   # (the story's Bad Man, Wynard, the Behemoth, the Host and THE RAIN have real scenes)
		# (debug) the fight opens on a filler cutscene, once the level is up round you
		get_tree().create_timer(0.8, false).timeout.connect(func() -> void:
			if is_inside_tree():
				Cutscene.play(get_tree(), Cutscene.filler(choice)))
	return true

# Mid-fight reinforcements called in by a boss. `drowned`: one of THE RAIN's
# own, up out of a puddle (bot.gd: tougher and quicker on the trigger).
func spawn_add(pos: Vector3, kind: String, drowned := false) -> void:
	if _ending or _cleared:
		return
	match kind:
		"gargoyle":
			_spawn_bot(pos, false, false, false, true, false, false, false, false, drowned)
		"runner":
			_spawn_bot(pos, false, false, true, false, false, false, false, false, drowned)
		"brute":
			_spawn_bot(pos, true, false, false, false, false, false, false, false, drowned)
		"subop":
			_spawn_bot(pos, false, false, false, false, false, false, false, false, drowned, false, false, true)
		_:
			_spawn_bot(pos, false, false, false, false, false, false, false, false, drowned, false, drowned or _elite_roll())   # (THE RAIN's riflemen are always the first rank, asked for 2026-11-16)
	_bots_alive += 1
	_update_enemy_label()

# A boss's defeat, in the story (asked for 2026-11-29: the Bad Man's and
# Wynard's, "once they reach 0 hp, after their ending animation"): the boss
# hands it here as he goes, and main puts it up `delay` s on, unless you have
# died. (The Bad Man is freed a second after he goes: the scene is main's.)
var _defeat_pending := false     # a boss's defeat scene is coming: the cleared card and the pod wait for it

func boss_defeat_scene(which: String, delay: float) -> void:
	if not _story or _ending:
		return
	_defeat_pending = true
	get_tree().create_timer(delay, false).timeout.connect(func() -> void:
		if not is_inside_tree() or _ending:
			return
		var lines: Array = Cutscene.badman_defeat() if which == "badman" else Cutscene.wynard_defeat()
		var c: Node = Cutscene.play(get_tree(), lines)
		c.connect("finished", _after_defeat))

func _after_defeat() -> void:
	_defeat_pending = false
	if _cleared and not _ending:
		_cleared_card()

# THE HOST took one of the garrison alive (host.gd _raise; asked for
# 2026-11-29): he goes, and where he stood stands its own, what he was. One
# man still: the count is unchanged, and nothing is paid for him.
func infest_living(b: Node) -> void:
	if not is_instance_valid(b):
		return
	raise_infested((b as Node3D).global_position + Vector3(0.0, 0.3, 0.0), b)
	b.set_physics_process(false)          # (not marked dead: there is no body to go limp)
	b.remove_from_group("bots")
	b.queue_free()
	_bots_alive = maxi(0, _bots_alive - 1)
	_update_enemy_label()

# THE HOST's dead, up again: what the corpse was, infested (host.gd _raise).
func raise_infested(pos: Vector3, was: Node) -> void:
	if _ending or _cleared:
		return
	_spawn_bot(pos, bool(was.get("is_brute")), false, bool(was.get("is_runner")), false, bool(was.get("is_warden")),
		bool(was.get("is_sniper")), bool(was.get("is_signaller")), bool(was.get("is_artillery")), false, true, bool(was.get("is_elite")))
	var risen: Node = get_child(get_child_count() - 1)
	if risen != null and risen.get("infested") == true:
		risen.set("rising", float(risen.get("RISE_TIME")))
		if was is Node3D and risen is Node3D:
			(risen as Node3D).rotation.y = (was as Node3D).rotation.y
	_bots_alive += 1
	_update_enemy_label()

# ---- THE BOSS WATCH (2026-11-21, asked for: "the bad man just didnt spawn on
# wave 5 of my latest run ... make sure it doesnt happen again"). What happened
# was never caught (bmstory.gd runs his wave as a run reaches it, and he came
# every time), but one way to lose a boss was found: one fallen into the void
# whom the kill floor could not place (the Bad Man's `_vanish`, finding no spot,
# left him where he was, falling; the others it never moved at all) was gone
# for the rest of the wave. So, once a second on a boss stage: a boss under the
# map (OOB_Y) is set back where he was put down (and the Bad Man sent to hide);
# one gone from the tree without being killed is made again. Each is written to
# the run log (`_runlog`, user://runlog.txt), with every boss set down, so the
# next time anything goes wrong it can be read.
var _boss_node: Node3D = null     # this stage's boss
var _boss_home := Vector3.ZERO    # ...where he was put down
var _boss_sky := Vector3.ZERO     # ...the map's boss anchor (_boss_stage_setup's `sky`)
var _boss_gone := 0               # seconds he has been missing from the tree, unkilled
var _boss_watch_t := 1.0
const RUNLOG := "user://runlog.txt"

func _boss_watch(delta: float) -> void:
	if not _boss_alive or _ending or _boss_node == null:
		return
	_boss_watch_t -= delta
	if _boss_watch_t > 0.0:
		return
	_boss_watch_t = 1.0
	if not is_instance_valid(_boss_node) or not _boss_node.is_inside_tree():
		# (three seconds, so a boss freed a beat before his on_boss_killed is not made twice)
		_boss_gone += 1
		if _boss_gone >= 3 and _boss_alive:
			_runlog("stage %d: the boss left the tree without being killed: made again" % _stage)
			_boss_log.pop_back()
			_boss_node = null
			_boss_stage_setup(_boss_sky)
		return
	if _boss_node.global_position.y < OOB_Y:
		_runlog("stage %d: the boss was under the map at %s: set back at %s" % [_stage,
			str(_boss_node.global_position.snapped(Vector3(0.1, 0.1, 0.1))), str(_boss_home.snapped(Vector3(0.1, 0.1, 0.1)))])
		_boss_node.global_position = _boss_home
		if _boss_node is CharacterBody3D:
			(_boss_node as CharacterBody3D).velocity = Vector3.ZERO
		if _boss_node.has_method("_vanish"):
			_boss_node.call_deferred("_vanish")

# A line in the run log, with the date and time (started over past 256 KB).
func _runlog(line: String) -> void:
	var f: FileAccess = null
	if FileAccess.file_exists(RUNLOG) and FileAccess.open(RUNLOG, FileAccess.READ).get_length() < 262144:
		f = FileAccess.open(RUNLOG, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
	if f == null:
		f = FileAccess.open(RUNLOG, FileAccess.WRITE)
	if f != null:
		f.store_line("%s  %s" % [Time.get_datetime_string_from_system(false, true), line])
		print("RUNLOG ", line)

func on_boss_killed() -> void:
	if not _boss_alive:
		return
	_boss_alive = false
	if _storm < 4:
		_storm += 1
		_storm_rose = true               # (said under HOSTILES PACIFIED)
	if _boss_bar_layer != null:
		_boss_bar_layer.visible = false
	_level_complete()   # the round payout (below) covers the boss too

# The full-width boss healthbar across the top of the screen.
func boss_bar_init(bname: String) -> void:
	if _boss_bar_layer != null:
		_boss_bar_layer.queue_free()
	_boss_bar_layer = CanvasLayer.new()
	_boss_bar_layer.layer = 55
	add_child(_boss_bar_layer)
	# under the count: the name, tracked wide, over a long slanted bar with its
	# quarters notched; what a blow takes lingers on it in amber
	var box := Control.new()
	Build.props(box, {
		mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_left = 0.5, anchor_right = 0.5, offset_left = -330.0,
		offset_right = 330.0, offset_top = 92.0, offset_bottom = 140.0,
	})
	_boss_bar_layer.add_child(box)
	_boss_name_lbl = Hud.label(bname, 20, Color(0.96, 0.9, 0.86), Hud.display(5))
	_boss_name_lbl.anchor_right = 1.0
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_boss_name_lbl)
	var bar := Hud.SegBar.new()
	bar.cells = 1
	bar.notches = 4
	bar.slant = 8.0
	bar.fill = Color(0.84, 0.14, 0.1)
	bar.position = Vector2(0.0, 32.0)
	bar.size = Vector2(660.0, 9.0)
	box.add_child(bar)
	for ex: float in [-12.0, 670.0]:
		var t := ColorRect.new()
		Build.props(t, {
			color = Color(0.92, 0.94, 0.97, 0.55), mouse_filter = Control.MOUSE_FILTER_IGNORE,
			position = Vector2(ex, 28.0), size = Vector2(2.0, 17.0),
		})
		box.add_child(t)
	_boss_fill = bar

func boss_hp(frac: float) -> void:
	if _boss_fill != null:
		_boss_fill.set_value(frac)

# THE HOST's fight: under its bar, how many of those standing are its own risen
# (in their yellow) against the garrison still living. host.gd sends it a few
# times a second; the line is built the first time it does.
var _tally_inf: Label = null
var _tally_live: Label = null

func boss_tally(infested: int, living: int) -> void:
	if _boss_fill == null or not is_instance_valid(_boss_fill):
		return
	if _tally_inf == null or not is_instance_valid(_tally_inf):
		var row := HBoxContainer.new()
		Build.props(row, {
			mouse_filter = Control.MOUSE_FILTER_IGNORE, alignment = BoxContainer.ALIGNMENT_CENTER,
			position = Vector2(0.0, 50.0), size = Vector2(660.0, 22.0),
		})
		row.add_theme_constant_override("separation", 22)
		(_boss_fill.get_parent() as Control).add_child(row)
		_tally_inf = Hud.label("", 15, Color(1.0, 0.8, 0.12), Hud.caption(4))
		_tally_live = Hud.label("", 15, Hud.INK, Hud.caption(4))
		row.add_child(_tally_inf)
		row.add_child(Hud.label("·", 15, Hud.DIM, Hud.caption(4)))
		row.add_child(_tally_live)
	_tally_inf.text = "INFESTED %d" % infested
	_tally_live.text = "GARRISON %d" % living

# One artillery shell landing (the Behemoth's rain): AoE on the player and a
# fireball. Lives on main so shells outlive their boss.
func artillery_impact(pos: Vector3, scale := 1.0, reach := 5.2, tint := Color(1.0, 0.55, 0.18)) -> void:
	var pl := get_tree().get_first_node_in_group("player")
	if pl is Node3D:
		var d: float = pos.distance_to((pl as Node3D).global_position)
		if d < reach and pl.has_method("take_damage"):
			pl.take_damage(lerpf(49.5, 7.2, d / reach) * scale, pos)
		if pl.has_method("add_shake"):
			pl.add_shake(clampf(1.0 - d / 30.0, 0.0, 1.0) * 0.16)
	Sfx.play_3d(self, pos, "explosion", 2.0, randf_range(0.9, 1.1))
	Fx.explosion(get_tree().current_scene, pos, 1.15 * scale * reach / 5.2, tint, Vector3.ZERO, reach, 7.2 / 49.5)   # (THE RAIN's ice bursts cold)

func on_player_died() -> void:
	if _ending:
		return
	_ending = true
	_record_score()
	_death_screen()

# The death fade: a red wash lingers ~1s, then deepens to fully opaque as the
# final score surfaces, holds, and drops back to the menu.
func _death_screen() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var veil := ColorRect.new()
	Build.props(veil, {
		color = Color(0.5, 0.0, 0.0, 0.0), mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0,
		anchor_bottom = 1.0,
	})
	layer.add_child(veil)
	var box := _title_card("SITUATION UNSALVAGEABLE", Hud.BLOOD, "DAYBREAK FELL ON " + wave_text(_stage + 1), 56, 8)   # (asked for 2026-11-16: it was RUN OVER, REACHED WAVE 07)
	box.modulate.a = 0.0
	layer.add_child(box)
	var tw := create_tween()
	tw.tween_property(veil, "color", Color(0.55, 0.02, 0.02, 0.5), 0.12)   # snap to a blood-red wash
	tw.tween_interval(1.0)                                                  # the red lingers
	tw.tween_property(veil, "color", Color(0.04, 0.0, 0.0, 1.0), 0.75)      # deepen to fully opaque
	tw.parallel().tween_property(box, "modulate:a", 1.0, 0.75)             # the score surfaces as it goes dark
	tw.tween_interval(1.5)                                                  # hold on the score
	tw.tween_callback(_return_to_menu)

func _level_complete() -> void:
	if _ending or _cleared:
		return
	_cleared = true
	_update_run_labels()
	# bank the player's hp/ammo, then call the pod down
	get_tree().call_group("player", "save_run_state")
	if _story and _stage + 1 >= STORY_WAVES:
		_story_complete()
		return
	if _defeat_pending:
		return                 # (a boss's defeat scene first: when it closes, _after_defeat puts the card up and calls the pod)
	_cleared_card()

# The map is clear: the card, then the pod down (or, with no pod, the shop).
func _cleared_card() -> void:
	_center_message("HOSTILES PACIFIED", Color(0.88, 0.82, 0.55), "THE STORM WORSENS" if _storm_rose else "%s  ·  %s" % [wave_text(_stage + 1), str(MAP_NAMES.get(_level, ""))])
	if POD_SITES.has(_level):
		get_tree().create_timer(1.6, false).timeout.connect(_drop_pod)
	else:
		get_tree().create_timer(2.4, false).timeout.connect(_enter_shop)

# The last boss of the story is down: the run is won. Whoever is left stands
# down, the run goes on the board, and the card holds a while before the menu.
func _story_complete() -> void:
	_ending = true            # nothing can end it now, and no pod is coming
	hold_enemies(600000)
	_record_score(true)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var veil := ColorRect.new()
	Build.props(veil, {
		color = Color(0.02, 0.02, 0.03, 0.0), mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0,
		anchor_bottom = 1.0,
	})
	layer.add_child(veil)
	var box := _title_card("STORY COMPLETE", Color(0.95, 0.8, 0.45),
		"ALL %d WAVES  ·  %d BOSSES  ·  %s" % [STORY_WAVES, int(float(STORY_WAVES) / float(STORY_BOSS_EVERY)), clock_text(_run_time)], 76, 16)
	box.modulate.a = 0.0
	layer.add_child(box)
	var tw := create_tween()
	tw.tween_interval(1.6)                                                  # the boss's end plays out first
	tw.tween_property(veil, "color:a", 0.6, 1.4)
	tw.parallel().tween_property(box, "modulate:a", 1.0, 1.0)
	tw.tween_interval(5.0)
	tw.tween_property(veil, "color:a", 1.0, 1.2)
	tw.parallel().tween_property(box, "modulate:a", 0.0, 1.2)
	tw.tween_callback(_return_to_menu)

# ---- the end of the story's first run (2026-11-17, asked for) ----
# THE RAIN's second bar gone, he comes apart and is thrown down at ENDING_AT
# (rain.gd _dying), and lies there trying to get up; once he is down,
# rain_felled hands the rest to ending.gd: it takes Daybreak off you, walks you
# to him, and puts a blade into him, and at white it comes back here to go to
# the void (LEVEL_VOID, voidend.gd), and from there to the title, with ACT II
# on it. It replaces STORY COMPLETE (_story_complete is left for a story that
# ends any other way: none does now).
var _ending_node: Node = null

# Where he is thrown down: this map's ENDING_AT, on the ground; on any other
# map (a debug deploy), the floor under where he was.
func ending_spot(from: Vector3) -> Vector3:
	if ENDING_AT.has(_level):
		var xz: Vector2 = ENDING_AT[_level]
		return _ground_under(Vector3(xz.x, 60.0, xz.y))
	return _ground_under(from + Vector3.UP * 1.0)

# Where the walk to him starts, if you are too far off to walk it from where
# you are (ending.gd): this map's ENDING_FROM, or 12 m from him toward you.
func ending_from(at: Vector3, you: Vector3) -> Vector3:
	if ENDING_FROM.has(_level):
		var xz: Vector2 = ENDING_FROM[_level]
		return _ground_under(Vector3(xz.x, 60.0, xz.y))
	var to := you - at
	to.y = 0.0
	to = to.normalized() if to.length() > 0.1 else Vector3.BACK
	return _ground_under(at + to * 12.0 + Vector3.UP * 2.0)

func _ground_under(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p, p - Vector3.UP * 120.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3(p.x, 0.0, p.z)

func boss_bar_hide() -> void:
	if _boss_bar_layer != null:
		_boss_bar_layer.visible = false

# He is down at the place it ends: the run is won, and nothing else can end it.
func rain_felled(rain: Node3D) -> void:
	if _ending_node != null or _ending:
		return                         # (you went down with him: that is the end it gets)
	_ending = true
	_cleared = true
	_boss_alive = false
	hold_enemies(600000)
	_record_score(true)
	_ending_node = load("res://scripts/ending.gd").new()
	_ending_node.set("main", self)
	_ending_node.set("rain", rain)
	add_child(_ending_node)

func _goto_void() -> void:
	_level = LEVEL_VOID
	get_tree().reload_current_scene.call_deferred()

# ================================= THE VOID ====================================
# Where the story's first run ends (2026-11-17, asked for): after the light,
# utter whiteness, and a black rain. Daybreak is yours again, for a moment, in
# nothing: a white sky, a floor that is not there, nothing in your hands.
# voidend.gd has the rest (the rain, the line in the box, the way back out).
func _build_void_level() -> void:
	_setup_input()
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_COLOR, background_color = Color(0.965, 0.965, 0.955),
		ambient_light_source = Environment.AMBIENT_SOURCE_COLOR, ambient_light_color = Color(1.0, 1.0, 1.0),
		ambient_light_energy = 1.0, tonemap_mode = Environment.TONE_MAPPER_LINEAR,
	})
	_add_env(env)
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3000.0, 2.0, 3000.0)
	cs.shape = bs
	cs.position = Vector3(0.0, -1.0, 0.0)
	floor_body.add_child(cs)
	add_child(floor_body)
	_spawn_player(Vector3(0.0, 0.05, 0.0), 0.0)
	var p := get_tree().get_first_node_in_group("player")
	if p != null:
		p.call("disarm")
		p.set("mute_steps", true)
	var v: Node = load("res://scripts/voidend.gd").new()
	v.set("main", self)
	add_child(v)

func _enter_shop() -> void:
	_level = MAP_SHOP
	get_tree().reload_current_scene.call_deferred()

# ---- the drop pod: down out of orbit onto a cleared map, the shop in orbit,
# and back down into the next map round you ----

# Call it down at this map's nearest landing site that isn't right on top of
# the player, its hatch turned to them.
func _drop_pod() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var from := p.global_position if p != null else Vector3.ZERO
	var sites: Array = POD_SITES[_level]
	var best: Array = sites[0]
	var bd := 1e12
	for s in sites:
		var d := Vector2(float((s[0] as Vector3).x) - from.x, float((s[0] as Vector3).z) - from.z).length()
		var score := d if d > 14.0 else d + 1000.0          # never on your head
		if score < bd:
			bd = score
			best = s
	var at: Vector3 = best[0]
	var to := Vector2(from.x - at.x, from.z - at.z)
	var face := atan2(-to.x, -to.y) if to.length() > 0.5 else 0.0
	# the hatch faces you, unless that side opens onto a wall or a drop: then
	# it comes down turned to the nearest heading that opens onto clear ground
	var clear: Array[float] = []
	var top := 0.0
	for i in 16:
		clear.append(_pod_exit_clear(at, face + float(i) * TAU / 16.0))
		top = maxf(top, clear[i])
	var want := minf(top, 5.0) - 0.01
	var yaw := face
	var off := 99
	for i in 16:
		var k := mini(i, 16 - i)            # steps of 22.5 degrees away from facing you
		if clear[i] >= want and k < off:
			off = k
			yaw = face + float(i) * TAU / 16.0
	_pod_node = DropPod.new()
	_pod_node.main = self
	add_child(_pod_node)
	_pod_node.build()
	_pod_node.drop(Transform3D(Basis(Vector3.UP, yaw), at), bool(best[1]))
	_used_spawns.append(at)

# How far you can walk out of a pod standing at `at` with its hatch facing
# `yaw`: three lanes across the ramp, each walked out from the ramp's tip until
# a wall, a step too tall to climb or a drop, and the worst lane counts. 0 if
# the ramp itself would come down on a drop, a rise or something in the way.
func _pod_exit_clear(at: Vector3, yaw: float, reach := 6.0, pod: Node = null) -> float:
	var ex: Array[RID] = []
	var skip: Array = get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("player")
	if pod != null:
		skip += pod.find_children("*", "CollisionObject3D", true, false)   # the pod's own hull and hatch
	for n in skip:
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	var space := get_world_3d().direct_space_state
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var worst := reach
	for lat in [-1.0, 0.0, 1.0]:
		worst = minf(worst, _exit_lane(space, ex, at, fwd, right * lat, reach))
	return worst

func _exit_lane(space: PhysicsDirectSpaceState3D, ex: Array[RID], at: Vector3, fwd: Vector3, side: Vector3, reach: float) -> float:
	var deck := at.y + DropPod.DECK
	var tip_d := DropPod.A + DropPod.DOOR_H
	var lip := at + fwd * (DropPod.A + 0.2) + side
	var tip := at + fwd * tip_d + side
	var g := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(tip.x, deck + 2.0, tip.z), Vector3(tip.x, deck - 6.0, tip.z), 0xFFFFFFFF, ex))
	if g.is_empty():
		return 0.0
	var prev: Vector3 = g.position
	if deck - prev.y > 3.2 or prev.y - deck > 0.6:
		return 0.0                          # the ramp can't reach down that far, or noses into a rise
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(lip.x, deck + 1.1, lip.z), prev + Vector3(0.0, 1.1, 0.0), 0xFFFFFFFF, ex)).is_empty():
		return 0.0
	var d := 0.0
	while d < reach:
		d += 0.5
		var pt := tip + fwd * d
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(prev + Vector3(0.0, 1.0, 0.0), Vector3(pt.x, prev.y + 1.0, pt.z), 0xFFFFFFFF, ex)).is_empty():
			return d - 0.5                  # a wall
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(pt.x, prev.y + 1.6, pt.z), Vector3(pt.x, prev.y - 4.0, pt.z), 0xFFFFFFFF, ex))
		if h.is_empty() or prev.y - (h.position as Vector3).y > 1.2 or (h.position as Vector3).y - prev.y > 0.5:
			return d - 0.5                  # a drop, or a step up you can't take
		prev = Vector3(pt.x, (h.position as Vector3).y, pt.z)
	return reach

# ---- roofs the pod breaks in through ----
# On a map whose pod sites are under a roof, the roof over each site is built
# as a piece of its own: while the map builds, every box that reaches up into
# the column over a site (its rect in x/z, from its y up) is cut, the part
# inside going into that hole's own node and the rest built as usual. The roof
# looks whole until the pod comes through it and that node is blown away.
var _holes: Array = []               # {"rect": Rect2, "y": float, "node": Node3D, "kit": FortKit}

func _hole_begin(rect: Rect2, y: float) -> void:
	var node := Node3D.new()
	node.name = "PodHole"
	_navregion.add_child(node)
	_holes.append({"rect": rect, "y": y, "node": node, "kit": FortKit.new(node), "open": true})

# The map is built: the holes' merged pieces are made, and no more cutting.
func _hole_end() -> void:
	for h in _holes:
		if h["open"]:
			h["kit"].commit(h["node"])
			h["open"] = false

# Cut a box (size, its transform) against one hole's column: {"in": [size, xf]
# or null, "out": [[size, xf], ...]}. The column is carried into the box's own
# frame and boxed there, so a pitched roof slab is cut as cleanly as a flat one.
func _hole_split(size: Vector3, xf: Transform3D, hole: Dictionary) -> Dictionary:
	var whole := {"in": null, "out": [[size, xf]]}
	var rect: Rect2 = hole["rect"]
	var h := size * 0.5
	var wb := AABB(xf.origin, Vector3.ZERO)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				wb = wb.expand(xf * Vector3(sx * h.x, sy * h.y, sz * h.z))
	var col := AABB(Vector3(rect.position.x, float(hole["y"]), rect.position.y), Vector3(rect.size.x, 1e4, rect.size.y))
	if not wb.intersects(col):
		return whole
	col = col.intersection(wb.grow(0.01))
	var inv := xf.affine_inverse()
	var lb := AABB(inv * col.position, Vector3.ZERO)
	for sx in [0.0, 1.0]:
		for sy in [0.0, 1.0]:
			for sz in [0.0, 1.0]:
				lb = lb.expand(inv * (col.position + col.size * Vector3(sx, sy, sz)))
	var ext := AABB(-h, size)
	if not lb.intersects(ext):
		return whole
	var ib := lb.intersection(ext)
	var lo := ib.position
	var hi := ib.end
	var parts := []
	# what is left: two slabs either side in x, two above and below in y within
	# the cut's x, two before and behind in z within its x and y
	for p: Array in [[Vector3(-h.x, -h.y, -h.z), Vector3(lo.x, h.y, h.z)], [Vector3(hi.x, -h.y, -h.z), Vector3(h.x, h.y, h.z)],
			[Vector3(lo.x, -h.y, -h.z), Vector3(hi.x, lo.y, h.z)], [Vector3(lo.x, hi.y, -h.z), Vector3(hi.x, h.y, h.z)],
			[Vector3(lo.x, lo.y, -h.z), Vector3(hi.x, hi.y, lo.z)], [Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, hi.y, h.z)]]:
		var a: Vector3 = p[0]
		var b: Vector3 = p[1]
		var s := b - a
		if s.x > 0.002 and s.y > 0.002 and s.z > 0.002:
			parts.append([s, xf * Transform3D(Basis.IDENTITY, (a + b) * 0.5)])
	return {"in": [ib.size, xf * Transform3D(Basis.IDENTITY, ib.get_center())], "out": parts}

# A plain box as nodes, for maps that do not merge their geometry.
func _box_node(size: Vector3, xf: Transform3D, mat: Material, collide: bool, parent: Node, shadow := true) -> void:
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mesh.mesh = bm
	if not shadow:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if collide:
		var body := StaticBody3D.new()
		body.transform = xf
		body.add_child(mesh)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		parent.add_child(body)
	else:
		mesh.transform = xf
		parent.add_child(mesh)

# Build a box through the holes' cuts: what lies inside each hole into it, the
# rest where it would have gone. Returns false if it touches no hole (the
# caller builds it whole, as before).
func _hole_box(size: Vector3, xf: Transform3D, mat: Material, collide: bool, bevel: float, shadow: bool) -> bool:
	if _holes.is_empty() or not _holes[_holes.size() - 1]["open"]:
		return false
	var pieces := [[size, xf]]
	var cut := false
	for hole in _holes:
		var left := []
		for pc in pieces:
			var sp := _hole_split(pc[0], pc[1], hole)
			if sp["in"] == null:
				left.append(pc)
				continue
			cut = true
			left.append_array(sp["out"])
			var ins: Array = sp["in"]
			if _fk != null:
				hole["kit"].box(ins[0], ins[1], mat, collide, 0.0, shadow)
			else:
				_box_node(ins[0], ins[1], mat, collide, hole["node"], shadow)
		pieces = left
	if not cut:
		return false
	for o in pieces:
		if _fk != null:
			_fk.box(o[0], o[1], mat, collide, 0.0, shadow)
		else:
			_box_node(o[0], o[1], mat, collide, _navregion if collide else self, shadow)
	return true

# How high the roof over a site starts (the pod breaks it as its foot gets
# there), or -1 if the site has no hole over it.
func _hole_top(at: Vector3) -> float:
	for h in _holes:
		if (h["rect"] as Rect2).has_point(Vector2(at.x, at.z)):
			return float(h["y"])
	return -1.0

# The pod has come through the roof over `at`: that piece goes, in a rain of
# broken stone and dust.
func _break_hole(at: Vector3) -> void:
	for h in _holes:
		var rect: Rect2 = h["rect"]
		if not rect.has_point(Vector2(at.x, at.z)) or not is_instance_valid(h["node"]):
			continue
		var c := Vector3(rect.get_center().x, float(h["y"]), rect.get_center().y)
		(h["node"] as Node).queue_free()
		for k in 7:
			var p := c + Vector3(randf_range(-0.4, 0.4) * rect.size.x, randf_range(0.0, 1.5), randf_range(-0.4, 0.4) * rect.size.y)
			Fx.rubble(self, p, randf_range(1.2, 2.0), Color(0.55, 0.53, 0.5))
		Sfx.play_3d(self, c, "explosion", 4.0, 0.55)

# Whatever small stands where the pod comes to rest is crushed under it: loose
# things (a crate, a vent, a chair) are freed. Never a roof, a wall, or anything
# merged into the map's geometry (those bodies hold many shapes).
func _pod_crush(pod: Node3D) -> void:
	var space := get_world_3d().direct_space_state
	var cyl := CylinderShape3D.new()
	cyl.radius = 4.6
	cyl.height = 4.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cyl
	q.transform = Transform3D(Basis.IDENTITY, pod.global_position + Vector3(0.0, 0.5 + 2.1, 0.0))
	for h in space.intersect_shape(q, 32):
		var co := h["collider"] as CollisionObject3D
		if co == null or pod.is_ancestor_of(co) or co.is_in_group("player") or co.is_in_group("bots"):
			continue
		var owners := co.get_shape_owners()
		if owners.size() != 1 or co.shape_owner_get_shape_count(owners[0]) != 1:
			continue
		var bs := co.shape_owner_get_shape(owners[0], 0) as BoxShape3D
		if bs != null and bs.size.x <= 5.05 and bs.size.y <= 5.05 and bs.size.z <= 5.05:
			co.queue_free()
	# and the props with no collision at all (a brazier, its flame and light),
	# which would otherwise stand inside the cabin: anything small, loose in the
	# level, whose middle is under the pod
	var inv := pod.global_transform.affine_inverse()
	for n in get_children():
		if not (n is VisualInstance3D or n is GPUParticles3D or n is CPUParticles3D) or n == pod or n is DirectionalLight3D or n is ReflectionProbe:
			continue
		var l := inv * (n as Node3D).global_position
		if Vector2(l.x, l.z).length() > 4.4 or l.y < -0.5 or l.y > 5.5:
			continue
		if n is VisualInstance3D and not (n is Light3D):
			var ab := (n as VisualInstance3D).get_aabb()
			if ab.size.length() > 6.0:
				continue
		n.queue_free()

# It is down: say so, and point the way to it.
func _pod_landed(_pod: Node3D) -> void:
	_center_message("DEPARTURE POD LANDED", Color(0.86, 0.62, 0.08))

# The hatch has shut behind the player and the lights are out: into the shop,
# keeping their place in the pod (and banking their state as it now stands).
func _pod_sealed(c: Dictionary) -> void:
	get_tree().call_group("player", "save_run_state")
	_pod_carry = c
	_enter_shop()

# Out of the shop: the pod is falling and dark; the next map loads round it.
func _pod_dropped(c: Dictionary) -> void:
	_pod_carry = c
	_pod_arriving = true
	_next_stage()

func _next_stage() -> void:
	if _ending:
		return
	_ending = true
	get_tree().call_group("player", "save_run_state")
	if _intro_shop:
		_intro_shop = false   # the opening shop deploys into stage 1
	else:
		_stage += 1
	_dbg_boss = "auto"        # a debug-menu boss is for the stage it deployed into, not the whole run
	_goto_random_map()

# ---- persistent leaderboard ----
# The story's board. (ENDLESS's old user://leaderboard.json is left where it is, unread.)
static func _load_leaderboard(path := STORY_BOARD_PATH) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Array else []

# Best first: a won story before any lost one and the quicker win first, else
# the deeper wave.
static func _board_before(a: Dictionary, b: Dictionary) -> bool:
	var aw := bool(a.get("won", false))
	if aw != bool(b.get("won", false)):
		return aw
	if aw:
		return int(a.get("time", 0)) < int(b.get("time", 0))
	return int(a.get("stage", 0)) > int(b.get("stage", 0))

func _record_score(won := false) -> void:
	if _debug_run or not _story:
		return   # a run with a hand-picked loadout is not a best run (nor a probe's free play)
	var path := STORY_BOARD_PATH
	var entries := _load_leaderboard(path)
	var entry := {"stage": _stage + 1, "date": Time.get_date_string_from_system(), "won": won, "time": int(_run_time)}
	entries.append(entry)
	entries.sort_custom(_board_before)
	if entries.size() > 10:
		entries = entries.slice(0, 10)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(entries))

# A card that holds a few seconds and fades; a new one takes the old one's place.
var _center_layer: CanvasLayer = null

func _center_message(text: String, col: Color, sub := "") -> void:
	if _center_layer != null and is_instance_valid(_center_layer):
		_center_layer.queue_free()
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_center_layer = layer
	var box := _title_card(text, col, sub, 62, 6)
	box.modulate.a = 0.0
	layer.add_child(box)
	var tw := layer.create_tween()         # bound to its card: freed with it if a newer one replaces it
	tw.tween_property(box, "modulate:a", 1.0, 0.35)
	tw.parallel().tween_property(box.get_meta("font"), "spacing_glyph", 16, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_interval(1.8)
	tw.tween_property(box, "modulate:a", 0.0, 0.6)
	tw.tween_callback(layer.queue_free)

# A title card across the middle of the screen: big tracked caps between two
# hairlines, a small line under them, on a band of shade that fades out above
# and below (so it reads on sunlit sand as on night stone). Its font is its own
# (meta "font"), so the tracking can be animated without touching anyone else's.
func _title_card(text: String, col: Color, sub: String, size: int, track: int) -> Control:
	var card := Control.new()
	Build.props(card, {mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0, anchor_bottom = 1.0})
	var g := Gradient.new()
	g.set_color(0, Color(0.0, 0.0, 0.0, 0.0))
	g.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	g.add_point(0.5, Color(0.0, 0.0, 0.0, 0.5))
	var gt := GradientTexture2D.new()
	Build.props(gt, {gradient = g, width = 4, height = 64, fill_from = Vector2(0.0, 0.0), fill_to = Vector2(0.0, 1.0)})
	var band := TextureRect.new()
	Build.props(band, {
		texture = gt, stretch_mode = TextureRect.STRETCH_SCALE, mouse_filter = Control.MOUSE_FILTER_IGNORE,
		anchor_right = 1.0, anchor_top = 0.5, anchor_bottom = 0.5, offset_top = -130.0, offset_bottom = 130.0,
	})
	card.add_child(band)
	var box := VBoxContainer.new()
	Build.props(box, {
		mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0, anchor_top = 0.5, anchor_bottom = 0.5,
		offset_top = -80.0, offset_bottom = 80.0, alignment = BoxContainer.ALIGNMENT_CENTER,
	})
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	var f: FontVariation = (Hud.display(track) as FontVariation).duplicate()
	card.set_meta("font", f)
	var lines: Array = []
	for k in 2:
		var r := Hud.rule(460.0, Color(col.r, col.g, col.b, 0.45))
		r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lines.append(r)
	box.add_child(lines[0])
	var lbl := Hud.label(text, size, col, f)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(lbl)
	if sub != "":
		var s := Hud.label(sub, 15, Color(0.82, 0.84, 0.88), Hud.caption(7))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(s)
	box.add_child(lines[1])
	return card

# ---- 16:10 fullscreen --------------------------------------------------------
# Locks presentation to the 1280x800 (16:10) design frame and letterboxes it, so
# going fullscreen on a 16:9 / 21:9 display never stretches or crops the view.
func _is_fullscreen() -> bool:
	var m := DisplayServer.window_get_mode()
	return m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

func _fullscreen_label() -> String:
	return "FULLSCREEN 16:10   ·   %s" % ("ON" if _is_fullscreen() else "OFF")

func _toggle_fullscreen_1610() -> void:
	var win := get_window()
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	win.content_scale_size = Vector2i(1280, 800)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if _is_fullscreen() else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _on_fullscreen_pressed(btn: Button) -> void:
	_toggle_fullscreen_1610()
	btn.text = _fullscreen_label()

# ---- master sound toggle -----------------------------------------------------
# Mutes the Master bus, which every SFX player and the music player route to, so
# one switch silences the whole game. It is a setting (settings.gd: saved, and
# the pause menu has the same switch).
func _is_muted() -> bool:
	return not Settings.sound

func _sound_label() -> String:
	return "SOUND   ·   %s" % ("OFF" if _is_muted() else "ON")

func _on_sound_pressed(btn: Button) -> void:
	Settings.toggle_sound()
	btn.text = _sound_label()

func _graphics_label() -> String:
	return "GRAPHICS   ·   %s" % ("HIGH" if Settings.hifi else "STANDARD")

func _build_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# the menu is up at once over black; the scene behind it takes a couple of
	# seconds to build, and fades up when it has
	var curtain_layer := CanvasLayer.new()
	curtain_layer.layer = 0
	add_child(curtain_layer)
	var curtain := ColorRect.new()
	Build.props(curtain, {
		color = Color(0.0, 0.0, 0.0, 1.0), anchor_right = 1.0, anchor_bottom = 1.0,
		mouse_filter = Control.MOUSE_FILTER_IGNORE,
	})
	curtain_layer.add_child(curtain)
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	# the menu sits down the left over a shade, so the scene carries the rest
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.01, 0.012, 0.02, 0.88))
	grad.set_color(1, Color(0.01, 0.012, 0.02, 0.0))
	grad.add_point(0.55, Color(0.01, 0.012, 0.02, 0.55))
	var gt := GradientTexture2D.new()
	Build.props(gt, {gradient = grad, width = 256, height = 4})
	Build.props(shade, {
		texture = gt, stretch_mode = TextureRect.STRETCH_SCALE, anchor_right = 0.62, anchor_bottom = 1.0,
		mouse_filter = Control.MOUSE_FILTER_IGNORE,
	})
	layer.add_child(shade)
	# the title in the HUD's own face (hud.gd), heavy and narrow, tracked
	# out wide, a hairline under it
	var title_font := Hud.display(3)
	var title := Hud.label("GLASS RAIN", 88, Color(0.88, 0.9, 0.94), Hud.display(20))
	title.anchor_top = 0.11
	title.offset_left = 70.0
	layer.add_child(title)
	var tr := Hud.rule(430.0, Color(0.88, 0.9, 0.94, 0.35))
	tr.anchor_top = 0.11
	tr.offset_left = 74.0
	tr.offset_top = 112.0
	tr.offset_right = 74.0 + 430.0
	tr.offset_bottom = 113.0
	layer.add_child(tr)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	Build.props(vb, {anchor_top = 0.34, offset_left = 66.0, offset_right = 66.0 + 380.0})
	layer.add_child(vb)
	if Settings.act_two:
		# the first run has been seen to its end (ending.gd): ACT II on top, the
		# first act under it, smaller
		var b2 := _menu_item("STORY MODE - ACT II", 34, title_font)
		b2.pressed.connect(_begin_act_two.bind(b2))
		vb.add_child(b2)
		var b1 := _menu_item("STORY MODE - ACT I", 21, title_font)
		b1.pressed.connect(_begin_run)
		vb.add_child(b1)
	else:
		var b := _menu_item("STORY MODE", 34, title_font)
		b.pressed.connect(_begin_run)
		vb.add_child(b)
	# dedicated 16:9 fullscreen toggle (letterboxes on non-16:9 displays)
	var fsb := _menu_item(_fullscreen_label(), 21, title_font)
	fsb.pressed.connect(_on_fullscreen_pressed.bind(fsb))
	vb.add_child(fsb)
	# master sound toggle (silences SFX and music together)
	var sndb := _menu_item(_sound_label(), 21, title_font)
	sndb.pressed.connect(_on_sound_pressed.bind(sndb))
	vb.add_child(sndb)
	# the graphics high or standard (settings.gd: saved, and the pause menu has it
	# too, where it is seen at once); the title itself is drawn the same either way
	var gfxb := _menu_item(_graphics_label(), 21, title_font)
	gfxb.pressed.connect(func() -> void:
		Settings.toggle_hifi()
		gfxb.text = _graphics_label())
	vb.add_child(gfxb)
	# the patch notes (changelog.gd), over the right of the screen
	var notes: Control = load("res://scripts/changelog.gd").panel()
	layer.add_child(notes)
	var nb := _menu_item("PATCH NOTES", 21, title_font)
	nb.pressed.connect(func() -> void: notes.visible = not notes.visible)
	vb.add_child(nb)
	# and out of the game
	var qb := _menu_item("QUIT", 21, title_font)
	qb.pressed.connect(func() -> void: get_tree().quit())
	vb.add_child(qb)
	# the leaderboard: the best runs so far
	for col in 1:
		var lb_title := Label.new()
		Build.props(lb_title, {
			text = "BEST RUNS",
			anchor_top = 0.7,     # (clear of QUIT, with ACT II and GRAPHICS over it)
			offset_left = 74.0 + 320.0 * float(col),
		})
		lb_title.add_theme_font_override("font", Hud.caption(6))
		lb_title.add_theme_font_size_override("font_size", 14)
		lb_title.add_theme_color_override("font_color", Color(0.86, 0.8, 0.62))
		layer.add_child(lb_title)
		var entries := _load_leaderboard(STORY_BOARD_PATH)
		var lb := Label.new()
		if entries.is_empty():
			lb.text = "no runs yet"
		else:
			var lines := []
			for i in mini(entries.size(), 5):
				var e: Dictionary = entries[i]
				var how := "WAVE %02d" % int(e.get("stage", 1))
				if bool(e.get("won", false)):
					how = "CLEARED  %s" % clock_text(float(e.get("time", 0)))
				lines.append("%02d    %s    %s" % [i + 1, how, str(e.get("date", ""))])
			lb.text = "\n".join(lines)
		lb.anchor_top = 0.74
		lb.offset_left = 74.0 + 320.0 * float(col)
		Hud.style(lb, 15, Color(0.74, 0.77, 0.82), Hud.caption(2))
		lb.add_theme_constant_override("line_spacing", 4)
		layer.add_child(lb)
	# debug: a panel that deploys into any map with any loadout, boss and round
	var panel := _build_debug_panel(layer)
	var db := _menu_item("DEBUG MENU", 15, title_font)
	db.anchor_top = 0.92
	db.offset_left = 66.0
	db.offset_right = 66.0 + 220.0
	db.add_theme_color_override("font_color", Color(0.78, 0.5, 0.46))
	db.pressed.connect(func() -> void: panel.visible = true)
	panel.visibility_changed.connect(func() -> void: db.visible = not panel.visible)   # the panel has its own CLOSE
	layer.add_child(db)
	_start_music()
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_menu_backdrop()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	create_tween().tween_property(curtain, "color:a", 0.0, 1.8).set_trans(Tween.TRANS_SINE)

# ACT II: there is nothing to start yet (2026-11-17: the button is there, the
# act is not). It says so for a moment.
func _begin_act_two(b: Button) -> void:
	if b.text.ends_with("SOON"):
		return
	b.text = "STORY MODE - ACT II  ·  COMING SOON"
	get_tree().create_timer(1.8).timeout.connect(func() -> void:
		if is_instance_valid(b):
			b.text = "STORY MODE - ACT II")

# A menu entry: bare text, left-set, that warms to amber under the pointer.
func _menu_item(text: String, size: int, font: Font) -> Button:
	var b := Button.new()
	Build.props(b, {text = text, flat = true, alignment = HORIZONTAL_ALIGNMENT_LEFT, focus_mode = Control.FOCUS_NONE})
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(0.78, 0.8, 0.84))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.78, 0.42))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.62, 0.3))
	b.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	b.add_theme_constant_override("outline_size", 4)
	var pad := StyleBoxEmpty.new()
	Build.props(pad, {content_margin_left = 8.0, content_margin_top = 4.0, content_margin_bottom = 4.0})
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, pad)
	return b

# Behind the menu, live: the penthouse in the storm, seen from out in the rain
# through the library's glass, and the garrison inside at ease, waiting. The
# camera hangs off the building on a slow drift; lightning flares now and then.
var _menu_eye := Vector3(-53.0, 2.2, 17.5)
var _menu_look := Vector3(-36.0, 1.4, 15.0)

var _menu_cam: Camera3D
var _menu_t := 0.0

func _menu_backdrop() -> void:
	_build_materials()
	_pent_materials()
	_build_penthouse_env()
	_new_navregion(AABB(Vector3(-55.0, -6.0, -45.0), Vector3(110.0, 11.0, 90.0)))
	_fk = FortKit.new(_navregion)
	_penthouse_shell()
	_penthouse_walls()
	_penthouse_interior()
	_pent_panels_build()
	_pent_ceilings()
	# the slab edges, which nobody inside ever sees, faced in dark stone
	var m: Dictionary = _pm
	for zs in [-1.0, 1.0]:
		_fk.box(Vector3(100.8, 1.4, 0.3), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.5, zs * 35.35)), m["nero"], false, 0.04)
		_fk.box(Vector3(100.8, 0.9, 0.3), Transform3D(Basis.IDENTITY, Vector3(0.0, 5.3, zs * 35.35)), m["nero"], false, 0.04)
	for xs in [-1.0, 1.0]:
		_fk.box(Vector3(0.3, 1.4, 70.8), Transform3D(Basis.IDENTITY, Vector3(xs * 50.35, -0.5, 0.0)), m["nero"], false, 0.04)
		_fk.box(Vector3(0.3, 0.9, 70.8), Transform3D(Basis.IDENTITY, Vector3(xs * 50.35, 5.3, 0.0)), m["nero"], false, 0.04)
	_fk.commit(self)
	_fk = null
	_city_below()
	for rp in [[Vector3(0.0, 8.0, -37.5), Vector3(52.0, 3.0, 1.5)],
			[Vector3(0.0, 8.0, 37.5), Vector3(52.0, 3.0, 1.5)],
			[Vector3(52.5, 8.0, 0.0), Vector3(1.5, 3.0, 37.0)]]:
		_rain_sheet(rp[0], rp[1])
	# the rain on this side comes down right across the lens (finer than the
	# sheets: a sheet's streaks would pass through the camera as bars)
	_menu_rain()
	# a low warm fill off the lamps, so the men read against their room
	_omni(Vector3(-46.0, 3.0, 16.0), Color(1.0, 0.8, 0.6), 15.0, 1.1)
	_pent_probes()
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(get_world_3d().navigation_map, 0.001)
	_bake_nav()
	# the library's watch: at their ease, nobody to fight
	# (one at the window, looking out at the rain; the rest about the room)
	for g: Array in [[Vector3(-41.5, 1.0, 16.8), PI * 0.5, 0], [Vector3(-35.0, 1.0, 16.5), PI * 0.62, 1],
			[Vector3(-47.2, 1.0, 20.5), PI * 0.5, 2], [Vector3(-31.5, 1.0, 13.5), PI * 0.5, 3],
			[Vector3(-40.5, 1.0, 10.5), PI * 0.3, 0], [Vector3(-33.5, 1.0, 20.0), -PI * 0.45, 0]]:
		var bot := CharacterBody3D.new()
		bot.set_script(load("res://scripts/bot.gd"))
		bot.set("ambient", true)
		match int(g[2]):
			1:
				bot.set("is_brute", true)
			2:
				bot.set("is_sniper", true)
			3:
				bot.set("is_warden", true)
		bot.position = g[0]
		bot.rotation.y = float(g[1])
		add_child(bot)
	_menu_cam = Camera3D.new()
	_menu_cam.fov = 62.0
	_menu_cam.far = 900.0
	add_child(_menu_cam)
	_menu_cam.current = true
	_menu_drift(0.0)
	var amb := AudioStreamPlayer.new()          # the rain itself
	amb.stream = Sfx._stream("rain")
	amb.volume_db = -14.0
	add_child(amb)
	amb.play()

# The camera's drift: a slow, uneven sway, as if hung off the building on a line.
func _menu_drift(delta: float) -> void:
	_menu_t += delta
	var t := _menu_t
	var off := Vector3(sin(t * 0.11) * 0.35 + sin(t * 0.31 + 1.0) * 0.06, sin(t * 0.17 + 2.0) * 0.12, sin(t * 0.07 + 0.5) * 0.6)
	var look := _menu_look + Vector3(0.0, sin(t * 0.13) * 0.15, sin(t * 0.09 + 1.3) * 0.8)
	_menu_cam.global_position = _menu_eye + off
	_menu_cam.look_at(look, Vector3.UP)

# A heavier fall of rain just outside the glass, between it and the camera,
# with the streaks drawn longer the nearer they pass.
func _menu_rain() -> void:
	var mat := StandardMaterial3D.new()
	Build.props(mat, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.62, 0.7, 0.84, 0.26), billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y,
	})
	for e: Array in [[Vector3(-51.2, 3.4, 16.0), Vector3(0.9, 4.0, 12.0), 1100, 0.008, 0.42], [Vector3(-56.0, 3.4, 16.0), Vector3(1.6, 5.0, 14.0), 700, 0.014, 0.6]]:
		var qm := QuadMesh.new()
		qm.size = Vector2(float(e[3]), float(e[4]))
		qm.material = mat
		var p := CPUParticles3D.new()
		Build.props(p, {
			mesh = qm, amount = int(e[2]), lifetime = 0.42, preprocess = 1.0, local_coords = true,
			emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = e[1],
			direction = Vector3(0.12, -1.0, 0.05).normalized(), spread = 2.0, gravity = Vector3.ZERO,
			initial_velocity_min = 22.0, initial_velocity_max = 28.0, position = e[0],
		})
		add_child(p)
	# and the rain splashing off the sill outside the glass
	var sm := StandardMaterial3D.new()
	Build.props(sm, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.75, 0.8, 0.9, 0.22), billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
	})
	var dq := QuadMesh.new()
	dq.size = Vector2(0.025, 0.025)
	dq.material = sm
	var sp := CPUParticles3D.new()
	Build.props(sp, {
		mesh = dq, amount = 90, lifetime = 0.3, local_coords = true,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(0.12, 0.02, 10.0),
		direction = Vector3(-0.4, 1.0, 0.0), spread = 50.0, gravity = Vector3(0.0, -9.0, 0.0),
		initial_velocity_min = 0.5, initial_velocity_max = 1.1, position = Vector3(-50.35, 0.22, 17.0),
	})
	add_child(sp)

# The debug deploy panel: one screen to set up a test run and drop into it.
#   RUN       the map, the boss, the storm, the wave, the cutscenes
#   ARSENAL   a row per gun: carry it or not, and its mod (none, the first, the second)
#   PERKS     a row per perk: OFF / I / II / III, the chosen tier's effect beside it
# The story's limits hold here too: GUN_SLOTS guns besides the pistol and
# PERK_SLOTS perks (mods are not perks). At a limit, whatever isn't taken
# greys out; a remembered loadout over them is trimmed.
# DEPLOY and CLOSE sit outside the scroll, always in reach. The setup is
# remembered for the session (_dbg), so a re-test after dying is one click;
# debug deploys never touch the leaderboard.
const DBG_INK := Color(0.86, 0.88, 0.93)
const DBG_DIM := Color(0.6, 0.63, 0.7)
const DBG_HEAD := Color(1.0, 0.72, 0.68)
const DBG_FULL := Color(1.0, 0.62, 0.3)

func _build_debug_panel(layer: CanvasLayer) -> Control:
	var panel := PanelContainer.new()
	panel.visible = false
	# 960 wide and as tall as the window allows
	Build.props(panel, {
		anchor_left = 0.5, anchor_right = 0.5, anchor_top = 0.03, anchor_bottom = 0.97, offset_left = -480.0,
		offset_right = 480.0,
	})
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.08, 1.0)
	sb.border_color = Color(0.6, 0.42, 0.42)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	outer.add_child(_dbg_label("DEBUG DEPLOY", 24, DBG_HEAD, HORIZONTAL_ALIGNMENT_CENTER))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	scroll.add_child(vb)
	_dbg_ui = {"guns": {}, "mods": {}, "perks": {}, "desc": {}}

	# ---- RUN ----
	vb.add_child(_dbg_section("RUN", "", Callable()))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)
	var lvl := _dbg_option(FIGHT_MAPS.map(func(m: int) -> String: return str(MAP_NAMES[m])), maxi(FIGHT_MAPS.find(int(_dbg["level"])), 0))
	var bsel := 0
	for i in BOSS_CHOICES.size():
		if BOSS_CHOICES[i][1] == str(_dbg["boss"]):
			bsel = i
	var boss := _dbg_option(BOSS_CHOICES.map(func(c: Array) -> String: return str(c[0])), bsel)
	var storm := _dbg_option(["BY BOSSES BEATEN", "CLOUDY", "DRIZZLE", "RAIN", "DOWNPOUR", "TYPHOON"], int(_dbg.get("storm", -1)) + 1)
	for pair in [["MAP", lvl], ["BOSS", boss], ["STORM", storm]]:
		grid.add_child(_dbg_label(pair[0], 15, DBG_DIM))
		grid.add_child(pair[1])
	_dbg_ui["level"] = lvl
	_dbg_ui["boss"] = boss
	_dbg_ui["storm"] = storm
	# the wave: drives the garrison size (and, on AUTO, whether it is a boss round)
	var slider := HSlider.new()
	Build.props(slider, {min_value = 1, max_value = 30, step = 1, value = int(_dbg["round"]), custom_minimum_size = Vector2(300, 30)})
	var rlabel := _dbg_label("", 15, Color(0.86, 0.8, 0.62))
	slider.value_changed.connect(_dbg_round_changed.bind(rlabel))
	_dbg_ui["round"] = slider
	# the cutscenes: a filler one as every boss fight opens, or a look at one now
	var cck := CheckBox.new()
	Build.props(cck, {text = "FILLER AT EACH BOSS", button_pressed = bool(_dbg.get("cutscenes", false))})
	_dbg_ui["cutscenes"] = cck
	var cplay := Button.new()
	Build.props(cplay, {text = "PLAY TEST", custom_minimum_size = Vector2(120, 30)})
	cplay.pressed.connect(func() -> void: Cutscene.play(get_tree(), Cutscene.filler_all()))
	grid.add_child(_dbg_label("WAVE", 15, DBG_DIM))
	grid.add_child(slider)
	grid.add_child(_dbg_label("CUTSCENES", 15, DBG_DIM))
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 10)
	crow.add_child(cck)
	crow.add_child(cplay)
	grid.add_child(crow)
	grid.add_child(Control.new())
	grid.add_child(rlabel)
	# what the loadout below would have cost in picks, against what a run has
	# had by this wave (a guide, never a limit)
	var budget := _dbg_label("", 15, DBG_INK)
	_dbg_ui["budget"] = budget
	grid.add_child(_dbg_label("PICKS", 15, DBG_DIM))
	grid.add_child(budget)
	_dbg_round_changed(slider.value, rlabel)

	# ---- ARSENAL: a row per gun, its mod beside it ----
	vb.add_child(_dbg_section("ARSENAL", "gun_count", _dbg_clear.bind("guns")))
	var held: Array = _dbg["perks"]
	for w in ["pistol"] + PRICE_WEAPON.keys():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var cb := CheckBox.new()
		Build.props(cb, {
			text = "PISTOL  (always)" if w == "pistol" else str(WEAPON_NAMES[w]), custom_minimum_size = Vector2(250, 0),
			button_pressed = w == "pistol" or w in _dbg["weapons"], disabled = w == "pistol",
		})
		cb.toggled.connect(func(_on: bool) -> void: _dbg_limits())
		row.add_child(cb)
		if w != "pistol":
			_dbg_ui["guns"][w] = cb
		var m1: Dictionary = WEAPON_UPGRADE[w]
		var m2: Dictionary = WEAPON_UPGRADE_2[w]
		var n1 := str(m1["name"]).split("\n")
		var n2 := str(m2["name"]).split("\n")
		var msel := 2 if m2["key"] in held else (1 if m1["key"] in held else 0)
		var seg := _dbg_seg(["NO MOD", n1[0].split(" — ")[0], n2[0].split(" — ")[0]], msel,
			["", n1[1] if n1.size() > 1 else "", n2[1] if n2.size() > 1 else ""], Callable())
		_dbg_ui["mods"][w] = seg
		row.add_child(seg)
		vb.add_child(row)

	# ---- PERKS: a row per perk, OFF / I / II / III ----
	vb.add_child(_dbg_section("PERKS", "perk_count", _dbg_clear.bind("perks")))
	for k in PRICE_UPGRADE:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var pname := str(PERK_NAMES[k]).split("\n")[0] + ("  (out of the shop)" if k in SUSPENDED_PERKS else "")
		row.add_child(_dbg_label(pname, 14, DBG_INK, HORIZONTAL_ALIGNMENT_LEFT, 250))
		var t := 0
		if k in held:
			t = 3 if (k + "_3") in held else (2 if (k + "_2") in held else 1)
		var desc := _dbg_label("", 13, DBG_DIM)
		var seg := _dbg_seg(["OFF", "I", "II", "III"], t, ["", _dbg_tier_line(k, 1), _dbg_tier_line(k, 2), _dbg_tier_line(k, 3)],
			_dbg_perk_changed.bind(k))
		_dbg_ui["perks"][k] = seg
		_dbg_ui["desc"][k] = desc
		row.add_child(seg)
		row.add_child(desc)
		vb.add_child(row)

	_dbg_trim()
	_dbg_limits()

	# ---- deploy / close ----
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 18)
	var go := Button.new()
	Build.props(go, {text = "DEPLOY", custom_minimum_size = Vector2(260, 50), modulate = DBG_HEAD})
	go.add_theme_font_size_override("font_size", 22)
	go.pressed.connect(_debug_deploy)
	brow.add_child(go)
	var close := Button.new()
	Build.props(close, {text = "CLOSE", custom_minimum_size = Vector2(140, 50)})
	close.add_theme_font_size_override("font_size", 18)
	close.pressed.connect(func() -> void: panel.visible = false)
	brow.add_child(close)
	outer.add_child(brow)
	return panel

func _dbg_label(text: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := 0) -> Label:
	var l := Label.new()
	Build.props(l, {text = text, horizontal_alignment = align, custom_minimum_size = Vector2(width, 0)})
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _dbg_option(items: Array, sel: int) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	Build.props(o, {selected = sel, custom_minimum_size = Vector2(280, 32)})
	return o

# A section's heading: its name on a rule, a counter (kept in _dbg_ui[count]),
# and a CLEAR button when `clear` is given.
func _dbg_section(title: String, count: String, clear: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := _dbg_label(title, 16, DBG_HEAD)
	row.add_child(l)
	var rule := ColorRect.new()
	Build.props(rule, {color = Color(0.6, 0.42, 0.42, 0.5), custom_minimum_size = Vector2(0, 1),
		size_flags_horizontal = Control.SIZE_EXPAND_FILL, size_flags_vertical = Control.SIZE_SHRINK_CENTER})
	row.add_child(rule)
	if count != "":
		var c := _dbg_label("", 14, DBG_DIM)
		_dbg_ui[count] = c
		row.add_child(c)
	if clear.is_valid():
		var b := Button.new()
		Build.props(b, {text = "CLEAR", custom_minimum_size = Vector2(70, 26)})
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(clear)
		row.add_child(b)
	return row

# A row of toggle buttons with exactly one pressed (OFF / I / II / III, or a
# gun's mods); `changed` is called when the choice moves.
func _dbg_seg(labels: Array, sel: int, tips: Array, changed: Callable) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var grp := ButtonGroup.new()
	var on_sb := StyleBoxFlat.new()          # the chosen one in the panel's red, so a choice reads at a glance
	on_sb.bg_color = Color(0.5, 0.27, 0.24)
	on_sb.set_corner_radius_all(3)
	for i in labels.size():
		var b := Button.new()
		Build.props(b, {
			text = labels[i], toggle_mode = true, button_group = grp, button_pressed = i == sel,
			tooltip_text = tips[i] if i < tips.size() else "", focus_mode = Control.FOCUS_NONE,
			custom_minimum_size = Vector2(48 if labels.size() == 4 else 150, 28),
		})
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_stylebox_override("pressed", on_sb)
		b.add_theme_stylebox_override("hover_pressed", on_sb)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.toggled.connect(func(on: bool) -> void:
			if on and changed.is_valid():
				changed.call())
		box.add_child(b)
	return box

func _dbg_seg_get(box: HBoxContainer) -> int:
	for i in box.get_child_count():
		if (box.get_child(i) as Button).button_pressed:
			return i
	return 0

func _dbg_seg_set(box: HBoxContainer, i: int) -> void:
	(box.get_child(i) as Button).button_pressed = true

# A perk's line at tier t ("+20% FIRE RATE"), from PERK_NAMES / PERK_TIERS.
func _dbg_tier_line(k: String, t: int) -> String:
	var s := str(PERK_NAMES[k]) if t <= 1 else str(PERK_TIERS[k][t - 2])
	var parts := s.split("\n")
	return parts[1] if parts.size() > 1 else parts[0]

func _dbg_perk_changed(k: String) -> void:
	var t := _dbg_seg_get(_dbg_ui["perks"][k])
	(_dbg_ui["desc"][k] as Label).text = _dbg_tier_line(k, t) if t > 0 else ""
	_dbg_limits()

func _dbg_clear(group: String) -> void:
	if group == "guns":
		for w in _dbg_ui["guns"]:
			(_dbg_ui["guns"][w] as CheckBox).button_pressed = false
		for w in _dbg_ui["mods"]:
			_dbg_seg_set(_dbg_ui["mods"][w], 0)
	else:
		for k in _dbg_ui["perks"]:
			_dbg_seg_set(_dbg_ui["perks"][k], 0)
	_dbg_limits()

func _dbg_story() -> bool:
	return true                   # (a debug deploy plays by the story's rules: ENDLESS was cut 2026-11-14)

# Switched to STORY with more than it allows: the guns and perks past the
# limits (the last ones in the lists) are put down.
func _dbg_trim() -> void:
	if not _dbg_story():
		return
	var n := 0
	for w in _dbg_ui["guns"]:
		var cb: CheckBox = _dbg_ui["guns"][w]
		if cb.button_pressed:
			n += 1
			if n > GUN_SLOTS:
				cb.button_pressed = false
	n = 0
	for k in _dbg_ui["perks"]:
		if _dbg_seg_get(_dbg_ui["perks"][k]) > 0:
			n += 1
			if n > PERK_SLOTS:
				_dbg_seg_set(_dbg_ui["perks"][k], 0)

# Counts what is taken, and in STORY greys out what can't be added; a gun's
# mods are only there while you carry the gun (the pistol always).
func _dbg_limits() -> void:
	var story := _dbg_story()
	var guns := 0
	for w in _dbg_ui["guns"]:
		if (_dbg_ui["guns"][w] as CheckBox).button_pressed:
			guns += 1
	var perks := 0
	for k in _dbg_ui["perks"]:
		if _dbg_seg_get(_dbg_ui["perks"][k]) > 0:
			perks += 1
	var guns_full := story and guns >= GUN_SLOTS
	var perks_full := story and perks >= PERK_SLOTS
	for w in _dbg_ui["guns"]:
		var cb: CheckBox = _dbg_ui["guns"][w]
		cb.disabled = guns_full and not cb.button_pressed
	for w in _dbg_ui["mods"]:
		var box: HBoxContainer = _dbg_ui["mods"][w]
		var carried: bool = w == "pistol" or (_dbg_ui["guns"][w] as CheckBox).button_pressed
		if not carried and _dbg_seg_get(box) > 0:
			_dbg_seg_set(box, 0)
		for i in range(1, box.get_child_count()):
			(box.get_child(i) as Button).disabled = not carried
	for k in _dbg_ui["perks"]:
		var box: HBoxContainer = _dbg_ui["perks"][k]
		var off := _dbg_seg_get(box) == 0
		for i in range(1, box.get_child_count()):
			(box.get_child(i) as Button).disabled = perks_full and off
		var t := _dbg_seg_get(box)
		(_dbg_ui["desc"][k] as Label).text = _dbg_tier_line(k, t) if t > 0 else ""
	var gc: Label = _dbg_ui["gun_count"]
	gc.text = ("GUNS %d / %d  + PISTOL" % [guns, GUN_SLOTS]) if story else ("GUNS %d  + PISTOL" % guns)
	gc.add_theme_color_override("font_color", DBG_FULL if guns_full else DBG_DIM)
	var pc: Label = _dbg_ui["perk_count"]
	pc.text = ("PERKS %d / %d" % [perks, PERK_SLOTS]) if story else ("PERKS %d" % perks)
	pc.add_theme_color_override("font_color", DBG_FULL if perks_full else DBG_DIM)
	_dbg_budget()

func _dbg_round_changed(v: float, label: Label) -> void:
	var r := int(v)
	var d := minf(0.2 + 0.13 * float(r - 1), 1.8)
	var every := STORY_BOSS_EVERY
	label.text = "%d   ·   %.2fx garrison%s" % [r, d, "   ·   boss round on AUTO" if r % every == 0 else ""]
	_dbg_budget()

# The picks budget: every gun but the pistol, every perk tier and every gun mod
# is a pick taken in the pod, and a run has had one before wave 1 and one after
# each wave cleared, so by wave N it has had N. Red when the loadout is past
# that; it never stops you deploying it.
const DBG_OVER := Color(1.0, 0.36, 0.32)
func _dbg_budget() -> void:
	for k in ["budget", "round", "guns", "perks", "mods"]:
		if not _dbg_ui.has(k):
			return                                   # (still being built)
	var used := 0
	for w in _dbg_ui["guns"]:
		if (_dbg_ui["guns"][w] as CheckBox).button_pressed:
			used += 1
	for k in _dbg_ui["perks"]:
		used += _dbg_seg_get(_dbg_ui["perks"][k])
	for w in _dbg_ui["mods"]:
		used += _dbg_seg_get(_dbg_ui["mods"][w])
	var have := int((_dbg_ui["round"] as HSlider).value)
	var l: Label = _dbg_ui["budget"]
	var note := "%d OVER" % (used - have) if used > have else ("ON BUDGET" if used == have else "%d SPARE" % (have - used))
	l.text = "%d / %d   ·   %s   ·   a run has had %d by wave %d" % [used, have, note, have, have]
	l.add_theme_color_override("font_color", DBG_OVER if used > have else (DBG_INK if used == have else DBG_DIM))

func _debug_deploy() -> void:
	var level: int = FIGHT_MAPS[(_dbg_ui["level"] as OptionButton).selected]
	var boss: String = BOSS_CHOICES[(_dbg_ui["boss"] as OptionButton).selected][1]
	var round_n := int((_dbg_ui["round"] as HSlider).value)
	var weapons := []
	_owned = {"pistol": true}
	for k in PRICE_WEAPON:
		var on: bool = (_dbg_ui["guns"][k] as CheckBox).button_pressed
		_owned[k] = on
		if on:
			weapons.append(k)
	# a perk's tier holds the ones under it; a gun's second mod holds its first
	_upgrades = {}
	for k in _dbg_ui["perks"]:
		var t := _dbg_seg_get(_dbg_ui["perks"][k])
		for i in t:
			_upgrades[k if i == 0 else "%s_%d" % [k, i + 1]] = true
	for w in _dbg_ui["mods"]:
		var m := _dbg_seg_get(_dbg_ui["mods"][w])
		if m >= 1:
			_upgrades[WEAPON_UPGRADE[w]["key"]] = true
		if m >= 2:
			_upgrades[WEAPON_UPGRADE_2[w]["key"]] = true
	var perks: Array = _upgrades.keys()
	_story = true
	_dbg_cutscenes = (_dbg_ui["cutscenes"] as CheckBox).button_pressed
	_dbg_storm = (_dbg_ui["storm"] as OptionButton).selected - 1
	_dbg = {"level": level, "boss": boss, "round": round_n, "perks": perks, "weapons": weapons, "cutscenes": _dbg_cutscenes, "storm": _dbg_storm}
	_debug_run = true
	_run_time = 0.0
	_boss_log = []
	_dbg_boss = boss
	_stage = round_n - 1
	_intro_shop = false
	_shop_picked = false
	# a test run starts deep in ammo: 1000 rounds in reserve for every gun carried
	# (the pistol's is bottomless anyway); after the first map it carries over as usual
	_saved_ammo = {}
	for k in weapons:
		_saved_ammo[k] = {"reserve": 1000}
	_saved_hp = player_max_hp()
	_saved_kits = 3
	_saved_c4 = 3
	_saved_adren = Vector2.ZERO
	_saved_weapon = "pistol"
	_last_map = level
	_level = level
	# a story deploy comes down by drop pod, as a run does (where the map has
	# an arrival site), dark and sealed until the hatch opens
	_pod_arriving = _story and POD_ARRIVE.has(level)
	_first_landing = true
	_pod_carry = {}
	get_tree().reload_current_scene.call_deferred()

# ================================ THE SHOP =====================================
# The drop pod, in orbit between maps: the same steel room that came down to
# fetch you (droppod.gd), its four racks holding the offers. Walk to a rack and
# press E to take it; work the hatch control to drop into the next map.
func _build_shop_level() -> void:
	_setup_input()
	_build_materials()
	_build_orbit_env()
	_navregion = NavigationRegion3D.new()   # _add_box needs a region; never baked here
	add_child(_navregion)
	_pod_node = DropPod.new()
	_pod_node.main = self
	add_child(_pod_node)
	_pod_node.build()
	# Roguelike stock: four offers, and you take exactly ONE. There is no currency
	# — the price of a pick is the three you walk away from. The very first shop
	# always contains exactly one weapon so a run never starts unarmed; every shop
	# after that is a straight random roll.
	_pedestals = []
	_shop_picked = false
	var weapons := []
	var others := []
	for k in PRICE_WEAPON:
		if not _owned.get(k, false):
			weapons.append(["weapon", k])
	# (in the story a perk or gun taken with its slots full is a trade: swapmenu.gd)
	for k in PRICE_UPGRADE:
		if not _upgrades.get(k, false) and not k in SUSPENDED_PERKS:
			others.append(["upgrade", k])
	# a held perk's next tier (no slot of its own)
	for k in PERK_TIERS:
		if (tier(k) == 1 or tier(k) == 2) and not k in SUSPENDED_PERKS:
			others.append(["ptier", k])
	# weapon-specific upgrades unlock into the pool once you own the weapon
	for wk in WEAPON_UPGRADE:
		var wu: Dictionary = WEAPON_UPGRADE[wk]
		if _owned.get(wk, false) and not _upgrades.get(wu["key"], false):
			others.append(["wupgrade", wk])
	for wk in WEAPON_UPGRADE_2:
		var w2: Dictionary = WEAPON_UPGRADE_2[wk]
		if _owned.get(wk, false) and _upgrades.get(w2["needs"], false) and not _upgrades.get(w2["key"], false):
			others.append(["wupgrade2", wk])
	weapons.shuffle()
	others.shuffle()
	var offers := []
	if _intro_shop and not weapons.is_empty():
		offers.append(weapons.pop_front())      # opening shop: exactly one gun on the table
	else:
		others.append_array(weapons)            # afterwards a weapon is just another roll
		others.shuffle()
	for o in others:
		if offers.size() >= 4:
			break
		offers.append(o)
	for i in mini(4, offers.size()):
		var offer: Array = offers[i]
		match str(offer[0]):
			"weapon":
				_pod_rack(i, "weapon", offer[1], WEAPON_NAMES[offer[1]])
			"wupgrade":
				var wu2: Dictionary = WEAPON_UPGRADE[offer[1]]
				_pod_rack(i, "wupgrade", str(wu2["key"]), str(wu2["name"]))
			"wupgrade2":
				var wt2: Dictionary = WEAPON_UPGRADE_2[offer[1]]
				_pod_rack(i, "wupgrade", str(wt2["key"]), str(wt2["name"]))
			"upgrade":
				_pod_rack(i, "upgrade", offer[1], PERK_NAMES[offer[1]])
			"ptier":
				var nt := tier(offer[1]) + 1
				_pod_rack(i, "upgrade", "%s_%d" % [offer[1], nt], str(PERK_TIERS[offer[1]][nt - 2]))
	# and always, a fifth rack beside the four: one to three medkits (a roll), to
	# take in place of any of them
	var kits := randi_range(1, 3)
	_pod_rack(4, "medkit", str(kits), "FIELD MEDKIT" if kits == 1 else "FIELD MEDKITS ×%d" % kits)
	_spawn_player(Vector3(0.0, DropPod.DECK + 0.05, 1.4))   # where you stood in the pod as it sealed
	_pod_node.orbit()
	_build_shop_hud()
	_start_music()
	# the story opens on Magdelaine's word with you, up in the pod before the
	# first pick: at once, over black, everything held, so the pod is first
	# seen when she is done (deferred only to the end of this frame, before it
	# is drawn, so the scene is in the tree to hang it on)
	if _story and _intro_shop and not _briefed:
		_briefed = true
		(func() -> void:
			if is_inside_tree():
				Cutscene.play(get_tree(), Cutscene.briefing(), true)).call_deferred()

# Out here there is nothing to see: the cabin is lit by its own lamps and its
# own probe. The rest only has to match the maps well enough that the change,
# made in the dark, does not jump.
func _build_orbit_env() -> void:
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_COLOR, background_color = Color(0.0, 0.0, 0.0),
		ambient_light_source = Environment.AMBIENT_SOURCE_COLOR, ambient_light_color = Color(0.4, 0.42, 0.46),
		ambient_light_energy = 0.9, reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED,
		tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.2, tonemap_white = 6.0,
		ssao_enabled = true, ssao_radius = 1.0, ssao_intensity = 0.7, glow_enabled = true, glow_intensity = 0.5,
		glow_bloom = 0.1,
	})
	_add_env(env)

# One of the pod's four racks holding an offer: a frame on the wall, a lit
# cradle, the thing itself floating over it, its name above. Where you stand to
# take it is what _shop_process measures to.
func _pod_rack(i: int, kind: String, key: String, disp_name: String) -> void:
	var rx: Transform3D = DropPod.rack_xf(i)
	var col := Color(0.4, 0.9, 1.0)
	match kind:
		"weapon":
			col = Color(0.95, 0.9, 0.75)
		"wupgrade":
			col = Color(0.25, 1.0, 0.5)
		"medkit":
			col = Color(1.0, 0.3, 0.25)
	var frame := Build.mat({albedo_color = Color(0.09, 0.09, 0.1), metallic = 0.6, roughness = 0.45})
	var lit := StandardMaterial3D.new()
	Build.props(lit, {albedo_color = col, emission_enabled = true, emission = col, emission_energy_multiplier = 2.2})
	for part: Array in [[Vector3(1.5, 2.5, 0.1), Vector3(0.0, 1.45, -0.05), frame], [Vector3(1.2, 0.08, 0.5), Vector3(0.0, 0.95, -0.28), frame],
			[Vector3(1.0, 0.03, 0.04), Vector3(0.0, 1.0, -0.52), lit], [Vector3(1.32, 0.05, 0.05), Vector3(0.0, 2.62, -0.12), lit]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[0]
		bm.material = part[2]
		mi.mesh = bm
		mi.transform = rx * Transform3D(Basis.IDENTITY, part[1])
		_pod_node.add_child(mi)
	if kind == "medkit":
		_pod_kits(rx, int(key))
	else:
		var item := MeshInstance3D.new()
		var im := BoxMesh.new()
		var imat := StandardMaterial3D.new()
		match kind:
			"weapon":
				im.size = Vector3(0.9, 0.28, 0.34)
				Build.props(imat, {albedo_color = Color(0.10, 0.10, 0.12), metallic = 0.6, roughness = 0.35})
			"upgrade":
				im.size = Vector3(0.42, 0.42, 0.42)
				Build.props(imat, {
					albedo_color = Color(0.4, 0.9, 1.0), emission_enabled = true,
					emission = Color(0.3, 0.85, 1.0), emission_energy_multiplier = 1.4,
				})
			"wupgrade":
				im.size = Vector3(0.7, 0.34, 0.34)
				Build.props(imat, {
					albedo_color = Color(0.35, 1.0, 0.55), emission_enabled = true,
					emission = Color(0.25, 1.0, 0.5), emission_energy_multiplier = 1.7,
				})
			_:
				im.size = Vector3(0.55, 0.4, 0.55)
				Build.props(imat, {
					albedo_color = Color(0.9, 0.92, 0.92), emission_enabled = true,
					emission = Color(0.9, 0.15, 0.15), emission_energy_multiplier = 0.8,
				})
		im.material = imat
		item.mesh = im
		item.transform = rx * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.38, -0.32))
		_pod_node.add_child(item)
	var l := OmniLight3D.new()
	Build.props(l, {
		light_color = col, omni_range = 2.6, light_energy = 1.1,
		transform = rx * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, -0.6)),
	})
	_pod_node.add_child(l)
	var tag := Label3D.new()
	Build.props(tag, {
		text = disp_name, billboard = BaseMaterial3D.BILLBOARD_ENABLED, font_size = 36, pixel_size = 0.0055,
		modulate = Color(0.95, 0.9, 0.7), outline_size = 10, font = Hud.display(3),
		outline_modulate = Color(0.0, 0.0, 0.0, 0.75),
		transform = rx * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.15, -0.55)),
	})
	_pod_node.add_child(tag)
	if kind == "weapon" and _owned.get(key, false):
		tag.text = "%s\nOWNED" % disp_name
	elif (kind == "upgrade" or kind == "wupgrade") and _upgrades.get(key, false):
		tag.text = "%s\nOWNED" % disp_name
	_pedestals.append({"pos": _pod_node.to_global(DropPod.rack_stand(i)), "kind": kind, "key": key, "name": disp_name, "tag": tag})

# The medkit rack's shelf: the kits on offer, one to three side by side, each
# a white case with a red cross, like the ones the dead drop.
func _pod_kits(rx: Transform3D, n: int) -> void:
	var white := Build.mat({albedo_color = Color(0.9, 0.92, 0.92), roughness = 0.6})
	var red := StandardMaterial3D.new()
	Build.props(red, {
		albedo_color = Color(0.85, 0.12, 0.12), emission_enabled = true, emission = Color(0.9, 0.1, 0.1),
		emission_energy_multiplier = 1.2,
	})
	for j in n:
		var x := (float(j) - float(n - 1) * 0.5) * 0.38
		for part: Array in [[Vector3(0.32, 0.24, 0.32), Vector3(x, 1.11, -0.3), white],
				[Vector3(0.22, 0.04, 0.08), Vector3(x, 1.25, -0.3), red], [Vector3(0.08, 0.04, 0.22), Vector3(x, 1.25, -0.3), red]]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = part[0]
			bm.material = part[2]
			mi.mesh = bm
			mi.transform = rx * Transform3D(Basis.IDENTITY, part[1])
			_pod_node.add_child(mi)

func _build_shop_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_shop_hud = layer
	var head := VBoxContainer.new()
	Build.props(head, {mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0, offset_top = 22.0})
	head.add_theme_constant_override("separation", -2)
	layer.add_child(head)
	var title := Hud.label("%s INTERIM  —  TAKE ONE" % wave_text(_stage + 1), 30, Hud.INK, Hud.display(8))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(title)
	# under it: what you carry against what the story allows, and whether a boss is next
	_shop_notes = Hud.label("", 15, Color(0.82, 0.84, 0.88), Hud.caption(5))
	_shop_notes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_shop_notes)
	_shop_prompt = Hud.Prompt.new()
	_shop_prompt.anchor_right = 1.0
	_shop_prompt.anchor_top = 0.72
	_shop_prompt.anchor_bottom = 0.72
	_shop_prompt.offset_bottom = 34.0
	layer.add_child(_shop_prompt)
	_update_run_labels()

var _prompt_flash_t := 0.0
var _prompt_flash_msg := ""

func _flash_prompt(msg: String) -> void:
	_prompt_flash_msg = msg
	_prompt_flash_t = 1.2
	Sfx.play_2d(self, "marker", -8.0, 0.6)

const HATCH_HOLD := 1.5         # seconds E is held at the hatch to drop without having chosen
var _hatch_hold := -1.0         # how long it has been (-1: not pressed there)

# Per-frame shop logic: nearest-pedestal prompt + interact-to-buy.
func _shop_process(delta: float) -> void:
	if _shop_prompt == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	if _prompt_flash_t > 0.0:
		_prompt_flash_t -= delta
		_shop_prompt.text = _prompt_flash_msg
		return
	# the hatch control: drop into the next map
	if _pod_node != null:
		if _pod_node.is_descending():
			_shop_prompt.text = ""
			return
		var lp: Vector3 = _pod_node.to_local(player.global_position)
		if lp.z < -DropPod.A + 1.7 and absf(lp.x) < 1.8:
			if _shop_picked:
				_shop_prompt.text = "E — DROP INTO THE NEXT ZONE"
				if Input.is_action_just_pressed("interact"):
					_pod_node.deploy()
				return
			# nothing chosen yet: dropping empty-handed takes E pressed here and
			# held, so a tap meant for a plinth never throws the pick away
			if Input.is_action_just_pressed("interact"):
				_hatch_hold = 0.0
			elif not Input.is_action_pressed("interact"):
				_hatch_hold = -1.0
			elif _hatch_hold >= 0.0:
				_hatch_hold += delta
			if _hatch_hold >= HATCH_HOLD:
				_hatch_hold = -1.0
				_pod_node.deploy()
				return
			_shop_prompt.text = ("HOLD E — DROP WITHOUT CHOOSING  ·  %d%%" % int(100.0 * _hatch_hold / HATCH_HOLD)) if _hatch_hold >= 0.0 else "HOLD E — DROP WITHOUT CHOOSING ANYTHING"
			return
		_hatch_hold = -1.0
	var nearest: Dictionary = {}
	var best := 2.8
	for ped in _pedestals:
		var d: float = Vector3(ped["pos"]).distance_to(player.global_position)
		if d < best:
			best = d
			nearest = ped
	if nearest.is_empty():
		_shop_prompt.text = ""
		return
	var kind: String = nearest["kind"]
	var key: String = nearest["key"]
	var disp: String = str(nearest["name"]).replace("\n", " — ")
	if kind == "weapon" and _owned.get(key, false):
		_shop_prompt.text = "%s — OWNED" % disp
	elif kind == "upgrade" and _upgrades.get(key, false):
		_shop_prompt.text = "%s — OWNED" % disp
	elif kind == "medkit" and _player_kits() >= 5:
		_shop_prompt.text = "MEDKIT POUCH FULL (5)"
	elif kind == "medkit" and _player_kits() + int(key) > 5:
		_shop_prompt.text = "E — TAKE %s  ·  THE POUCH HAS ROOM FOR %d" % [disp, 5 - _player_kits()]
	elif kind == "weapon" and _story and guns_carried() >= GUN_SLOTS:
		_shop_prompt.text = "E — TAKE %s  ·  CHOOSE A GUN TO LEAVE" % disp
	elif kind == "upgrade" and PRICE_UPGRADE.has(key) and _story and perks_held() >= PERK_SLOTS:
		_shop_prompt.text = "E — TAKE %s  ·  CHOOSE A PERK TO DROP" % disp
	else:
		_shop_prompt.text = "E — TAKE %s" % disp
	if Input.is_action_just_pressed("interact"):
		_try_buy(nearest)

func _player_kits() -> int:
	var player := get_tree().get_first_node_in_group("player")
	return int(player.get("_medkits")) if player != null else 0

# The names of the mods fitted to a gun ("POINT BLANK", "AKIMBO").
func _gun_mod_names(k: String) -> PackedStringArray:
	var out := PackedStringArray()
	for tier: Dictionary in [WEAPON_UPGRADE, WEAPON_UPGRADE_2]:
		if tier.has(k) and _upgrades.get(tier[k]["key"], false):
			out.append(str(tier[k]["name"]).get_slice("\n", 0).get_slice(" — ", 0))
	return out

# STORY: a gun left behind in trade for another goes for good, and the mods
# fitted to it go with it (taken up again later, it comes bare).
func _leave_gun(k: String) -> void:
	_owned[k] = false
	_saved_ammo.erase(k)
	for tier: Dictionary in [WEAPON_UPGRADE, WEAPON_UPGRADE_2]:
		if tier.has(k):
			_upgrades.erase(tier[k]["key"])

# Take the one thing you picked. Nothing is charged — the shop is a choice, not a
# transaction — but the choice is final: the other three plinths go dark.
func _try_buy(ped: Dictionary) -> void:
	if _shop_picked:
		_flash_prompt("YOU HAVE ALREADY CHOSEN")
		return
	var kind: String = ped["kind"]
	var key: String = ped["key"]
	if kind == "weapon":
		if _owned.get(key, false):
			return
		if _story and guns_carried() >= GUN_SLOTS:
			_open_swap(ped)            # slings full: choose the gun it replaces
			return
		_take_gun(key, "")
	elif kind == "upgrade" or kind == "wupgrade":
		if _upgrades.get(key, false):
			return
		if kind == "upgrade" and PRICE_UPGRADE.has(key) and _story and perks_held() >= PERK_SLOTS:
			_open_swap(ped)            # six perks held: choose the one it replaces
			return
		_take_perk(key, "")
	elif kind == "medkit":
		if _player_kits() >= 5:
			_flash_prompt("MEDKIT POUCH FULL")
			return
		for _i in int(key):
			get_tree().call_group("player", "add_medkit")   # one to three, clamped by the pouch cap
		_saved_kits = _player_kits()   # sync the run state to the new pouch count
	else:
		return
	_mark_taken(ped)

# A gun into the rack (`leave`: the one it was traded for, gone with its mods);
# one taken in trade comes up in hand.
func _take_gun(key: String, leave: String) -> void:
	if leave != "":
		_leave_gun(leave)
	_owned[key] = true
	_saved_ammo[key] = (DEFAULT_AMMO[key] as Dictionary).duplicate()
	get_tree().call_group("player", "refresh_weapons", key if leave != "" else "")

# A perk or a gun's mod (`drop`: the perk it was traded for).
func _take_perk(key: String, drop: String) -> void:
	if drop != "":
		for k in [drop, drop + "_2", drop + "_3"]:      # a perk goes with its tiers
			_upgrades.erase(k)
	_upgrades[key] = true
	get_tree().call_group("player", "apply_upgrades")     # movement perks live now
	get_tree().call_group("player", "refresh_weapons")    # fire/reload picked up on rebuild

# ---- the trade (STORY): the slots are full, so the pick replaces one of them ----
var _swap_menu: Node = null

func _open_swap(ped: Dictionary) -> void:
	if _swap_menu != null:
		return
	var gun: bool = ped["kind"] == "weapon"
	var key: String = ped["key"]
	var slots := []
	var incoming := {}
	if gun:
		for k in PRICE_WEAPON:
			if _owned.get(k, false):
				var mods := _gun_mod_names(k)
				var gone := "THE %s STAYS BEHIND" % WEAPON_NAMES[k]
				# the name, and under it only the mods fitted (red over it: they go too)
				var fitted := "  ·  ".join(mods)
				slots.append({"key": k, "name": WEAPON_NAMES[k], "text": fitted, "warn": fitted,
					"verdict": (gone + ", AND " + " AND ".join(mods) + " WITH IT") if not mods.is_empty() else gone})
		incoming = {"name": WEAPON_NAMES[key]}
	else:
		for k in PRICE_UPGRADE:
			if _upgrades.get(k, false):
				var pk := perk_label(k)
				slots.append({"key": k, "name": pk.get_slice("\n", 0), "text": pk.get_slice("\n", 1), "warn": "DROPPED",
					"verdict": "%s GOES%s  ·  THE POD MAY OFFER IT AGAIN" % [str(PERK_NAMES[k]).get_slice("\n", 0), ", WITH ITS TIERS" if tier(k) >= 2 else ""]})
		var pn := str(PERK_NAMES[key])
		incoming = {"name": pn.get_slice("\n", 0), "text": pn.get_slice("\n", 1)}
	var menu := SwapMenu.new()
	if gun:
		menu.setup("GUNS FULL", "TWO GUNS AND THE PISTOL  ·  DRAG THE %s ONTO THE GUN IT REPLACES" % WEAPON_NAMES[key], incoming, slots, 2, Vector2(320.0, 110.0))
	else:
		menu.setup("PERKS FULL", "SIX PERKS HELD  ·  DRAG THE NEW ONE ONTO THE PERK IT REPLACES", incoming, slots, 3, Vector2(290.0, 104.0))
	menu.chosen.connect(_swap_chosen.bind(ped))
	menu.cancelled.connect(_close_swap)
	add_child(menu)
	_swap_menu = menu
	if _shop_hud != null:
		_shop_hud.visible = false       # the pod's title and prompt would show through
	# everything stops but the menu (and the music, which would otherwise stop with it)
	if _music != null and is_instance_valid(_music):
		_music.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_swap() -> void:
	if _swap_menu != null:
		_swap_menu.queue_free()
	_swap_menu = null
	if _shop_hud != null:
		_shop_hud.visible = true
	get_tree().paused = false
	if _music != null and is_instance_valid(_music):
		_music.process_mode = Node.PROCESS_MODE_INHERIT
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---- the pause menu (ESC, in a map or the pod, or over a cutscene) ----
var _pause_menu: Node = null
var _pause_was := false            # paused already when it opened (a cutscene up): it stays so after
var _pause_mouse := Input.MOUSE_MODE_CAPTURED
var _pause_music := Node.PROCESS_MODE_INHERIT

func open_pause() -> void:
	if _pause_menu != null or _swap_menu != null or _ending or _level == -1:
		return
	var p := get_tree().get_first_node_in_group("player")
	if p == null or bool(p.get("_dying")):
		return
	_pause_was = get_tree().paused
	_pause_mouse = Input.mouse_mode
	var menu := PauseMenu.new()
	menu.item = _menu_item
	menu.resumed.connect(_close_pause)
	menu.quit_to_menu.connect(_quit_run)
	add_child(menu)
	_pause_menu = menu
	# the music plays on, as it does under the swap menu (but not the map's
	# under a cutscene: that one has its own, or a boss's already playing)
	if not _pause_was and _music != null and is_instance_valid(_music):
		_pause_music = _music.process_mode
		_music.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_pause() -> void:
	if _pause_menu == null:
		return
	_pause_menu.queue_free()
	_pause_menu = null
	get_tree().paused = _pause_was
	if not _pause_was and _music != null and is_instance_valid(_music):
		_music.process_mode = _pause_music
	Input.mouse_mode = _pause_mouse

# MAIN MENU: the run is dropped where it stands (nothing goes on the board).
func _quit_run() -> void:
	get_tree().paused = false
	_return_to_menu()

func _swap_chosen(old: String, ped: Dictionary) -> void:
	_close_swap()
	if ped["kind"] == "weapon":
		_take_gun(ped["key"], old)
	else:
		_take_perk(ped["key"], old)
	_mark_taken(ped)

# Locked in: light up what you took, darken what you gave up.
func _mark_taken(ped: Dictionary) -> void:
	_shop_picked = true
	for p in _pedestals:
		var t := p["tag"] as Label3D
		if p == ped:
			t.text = "%s\nTAKEN" % p["name"]
			t.modulate = Color(0.6, 1.0, 0.65)
		else:
			t.text = "%s\nFORFEIT" % p["name"]
			t.modulate = Color(0.42, 0.40, 0.38)
	Sfx.play_2d(self, "pickup", 0.0, 1.05)
	_update_run_labels()

# ============================ LEVEL 2: THE ROOFTOPS ============================
# A predawn city block: seven flat-roofed towers in three height tiers, joined
# by plank bridges and scaffold stairs. Cores are solid; parapets, furniture and
# A distant skyline rings the playfield.
func _build_roof_level() -> void:
	_setup_input()
	_build_materials()
	_build_environment(false)   # no street: below the roofline is void
	# Night city: push the bloom past the shared default. This map is lit almost
	# entirely by neon, billboards and window light, and on the softlight blend
	# every one of those sits there as a flat rectangle instead of spilling into
	# the air around it.
	for n in find_children("*", "WorldEnvironment", false, false):
		var e: Environment = n.environment
		e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
		e.glow_intensity = 0.55
		e.glow_bloom = 0.10
		e.glow_hdr_threshold = 1.05
	var brick := _roof_materials()
	# the abyss: a distant near-black floor for depth, plus a catch volume that
	# hauls a fallen player back to the spawn roof at half HP (and deletes bots)
	var abyss := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(700.0, 1.0, 700.0)
	var amat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(0.012, 0.014, 0.022),
	})
	am.material = amat
	abyss.mesh = am
	abyss.position.y = -50.0
	add_child(abyss)
	var void_area := Area3D.new()
	var vcs := CollisionShape3D.new()
	var vbs := BoxShape3D.new()
	vbs.size = Vector3(640.0, 70.0, 640.0)   # deep catch volume: nothing slips past
	vcs.shape = vbs
	void_area.position.y = -41.0
	void_area.add_child(vcs)
	void_area.body_entered.connect(_on_void_entered)
	add_child(void_area)
	# every block of the roofs is merged by material into a few meshes, its
	# edges chamfered (2026-11-17: they were all separate boxes, square-edged)
	_fk = FortKit.new(_navregion)
	# towers: (cx, cz, w, d, h) — tiers 14 / 18 / 11
	_building(-45.0, -45.0, 30.0, 30.0, 14.0, brick)     # A
	_building(0.0, -45.0, 26.0, 26.0, 14.0, brick)       # B
	_building(45.0, -45.0, 24.0, 24.0, 14.0, brick)      # C
	_building(-45.0, 10.0, 28.0, 28.0, 18.0, brick)      # D
	_building(10.0, 5.0, 30.0, 30.0, 14.0, brick, false) # E base (guard rails below instead)
	_building(10.0, 13.0, 22.0, 8.0, 18.0, brick, false) # E upper cabin, shrunk: real walkways all round
	_building(45.0, 45.0, 24.0, 24.0, 11.0, brick)       # F
	_building(-30.0, 52.0, 26.0, 26.0, 11.0, brick)      # G
	_building(5.0, 48.0, 20.0, 20.0, 11.0, brick)        # H
	# E base guard rails: 1.1 m walls on the roof rim (gaps only at the two stair
	# and bridge mouths at x 8.5..11.5) so the central walkways stop being ledges
	_add_box(Vector3(13.5, 1.1, 0.3), Vector3(1.75, 14.55, 19.85), brick)    # N rail, west of gap
	_add_box(Vector3(13.5, 1.1, 0.3), Vector3(18.25, 14.55, 19.85), brick)   # N rail, east of gap
	_add_box(Vector3(13.5, 1.1, 0.3), Vector3(1.75, 14.55, -9.85), brick)    # S rail, west of gap
	_add_box(Vector3(13.5, 1.1, 0.3), Vector3(18.25, 14.55, -9.85), brick)   # S rail, east of gap
	_add_box(Vector3(0.3, 1.1, 13.5), Vector3(24.85, 14.55, -3.25), brick)    # E rail, south of the ramp to I
	_add_box(Vector3(0.3, 1.1, 13.5), Vector3(24.85, 14.55, 13.25), brick)    # E rail, north of it
	_add_box(Vector3(0.3, 1.1, 30.0), Vector3(-4.85, 14.55, 5.0), brick)     # W rail
	# plank bridges within each tier
	_roof_bridge(Vector3(-21.5, 14.0, -45.0), 19.0, true)   # A-B
	_roof_bridge(Vector3(23.0, 14.0, -45.0), 22.0, true)    # B-C
	_roof_bridge(Vector3(-15.0, 18.0, 14.0), 32.0, true)    # D-E upper (lands on the cabin roof)
	_roof_bridge(Vector3(10.0, 14.0, -21.0), 24.0, false)   # B-E base
	_roof_bridge(Vector3(-11.0, 11.0, 50.0), 14.0, true)    # G-H
	_roof_bridge(Vector3(24.0, 11.0, 48.0), 20.0, true)     # H-F
	# F's west edge either side of the bridge's mouth: rails, as K's (2026-11-17)
	_add_box(Vector3(0.3, 1.1, 4.0), Vector3(33.15, 11.55, 44.6), brick)
	_add_box(Vector3(0.3, 1.1, 4.0), Vector3(33.15, 11.55, 51.4), brick)
	_roof_bridge(Vector3(10.0, 11.0, 32.5), 13.0, false)    # H -> E approach
	# scaffold stairs linking the tiers (short blocks, nav-climbable)
	_roof_steps(Vector3(10.0, 14.0, 1.8), 1.0, 9, 18.0)     # E base 14 -> E upper 18
	_roof_steps(Vector3(10.0, 11.0, 25.5), -1.0, 7, 14.0)   # H approach 11 -> E base 14
	# three more blocks, filling the gaps, each joined on by plank ramps so the
	# tiers flow into each other instead of only meeting at bridges:
	# I (east, 16): from E base, up from C, down onto F
	_building(47.0, 0.0, 22.0, 24.0, 16.0, brick)        # I
	_roof_ramp(Vector3(24.6, 14.0, 5.0), Vector3(36.4, 16.0, 5.0))      # E base -> I
	_roof_ramp(Vector3(54.0, 14.0, -33.4), Vector3(54.0, 16.0, -11.6))  # C -> I (clear of C's billboard)
	_roof_ramp(Vector3(42.0, 16.0, 11.6), Vector3(42.0, 11.0, 33.4))    # I -> F, down
	# J (west, 16): a stair of roofs from A up to D
	_building(-45.0, -17.0, 20.0, 12.0, 16.0, brick)     # J
	_roof_ramp(Vector3(-45.0, 14.0, -30.4), Vector3(-45.0, 16.0, -22.6))   # A -> J
	_roof_ramp(Vector3(-49.0, 16.0, -11.4), Vector3(-49.0, 18.0, -3.6))    # J -> D
	# K (by the spawn, 12.5): off G, across to H, and a long climb up to D
	_building(-17.0, 30.0, 12.0, 10.0, 12.5, brick)      # K
	_roof_ramp(Vector3(-20.0, 11.0, 39.4), Vector3(-20.0, 12.5, 34.6))    # G -> K
	_roof_ramp(Vector3(-11.4, 12.5, 32.0), Vector3(-4.6, 11.0, 40.5))     # K -> H
	_roof_ramp(Vector3(-22.6, 12.5, 27.0), Vector3(-31.4, 18.0, 20.0))    # K -> D
	# K's north edge either side of the ramp down to G: a rail, as E's (2026-11-17:
	# men crowding the ramp's head were pushed off the roof beside it, into the gap)
	_add_box(Vector3(1.6, 1.1, 0.3), Vector3(-22.2, 13.05, 34.85), brick)
	_add_box(Vector3(7.6, 1.1, 0.3), Vector3(-14.8, 13.05, 34.85), brick)
	# ...round its north-west corner, and on D's east edge either side of the ramp's head
	_add_box(Vector3(0.3, 1.1, 5.0), Vector3(-22.85, 13.05, 32.2), brick)
	_add_box(Vector3(0.3, 1.1, 2.6), Vector3(-31.15, 18.55, 16.4), brick)
	_add_box(Vector3(0.3, 1.1, 2.6), Vector3(-31.15, 18.55, 23.4), brick)
	# spawn shelter on G: a three-walled stair-house, opening toward the roof edge
	# (3 m inside: at 2.7 the tallest of the garrison could not stand in it)
	_add_box(Vector3(4.4, 3.0, 0.3), Vector3(-30.0, 12.5, 54.5), brick)     # back wall (toward the map)
	_add_box(Vector3(0.3, 3.0, 5.4), Vector3(-27.8, 12.5, 57.2), brick)     # east wall
	_add_box(Vector3(0.3, 3.0, 5.4), Vector3(-32.2, 12.5, 57.2), brick)     # west wall
	_add_box(Vector3(4.8, 0.25, 5.8), Vector3(-30.0, 14.125, 57.2), brick)  # shelter roof
	_roof_arena(brick)
	_fk.commit(self)
	_fk = null
	_city_backdrop()
	_bake_nav()
	_spawn_player(Vector3(-30.0, 12.4, 57.5), PI)   # inside the shelter, facing the opening
	_spawn_roof_bots()
	_build_hud()
	_start_music()

# Arena dressing for the rooftops: water towers, huts, billboards, antennas and
# neon give each roof cover + a landmark.
func _roof_arena(brick: StandardMaterial3D) -> void:
	# iconic water towers (hard cover + skyline landmarks)
	# (on legs tall enough for a signaller to walk under: on 2.4 m legs the men
	# the navmesh sent under them stood wedged, 2026-11-14)
	_water_tower(Vector3(48.0, 14.0, -50.0), 3.0, 3.2)
	_water_tower(Vector3(-48.0, 18.0, 4.0), 3.0, 3.0)
	_water_tower(Vector3(48.0, 11.0, 50.0), 3.0, 2.8)
	# rooftop huts (CQC cover with a doorway)
	_rooftop_hut(Vector3(-50.0, 14.0, -50.0), 5.5, 5.5, 3.0, brick)
	_rooftop_hut(Vector3(-2.0, 11.0, 52.0), 5.5, 5.0, 3.0, brick)
	_rooftop_hut(Vector3(3.0, 14.0, -39.0), 5.0, 4.5, 3.0, brick)
	# billboards facing inward — light, cover and navigation landmarks
	_billboard(Vector3(45.0, 14.0, -33.0), 11.0, 5.0, 0.0, Color(1.0, 0.28, 0.5))
	_billboard(Vector3(-45.0, 18.0, 24.0), 9.0, 4.5, PI * 0.5, Color(0.3, 0.7, 1.0))
	_billboard(Vector3(5.0, 11.0, 40.0), 8.0, 4.0, 0.0, Color(0.5, 1.0, 0.4))
	# antenna masts with red aircraft-warning lights on the tall roofs
	_antenna(Vector3(-42.0, 18.0, 16.0), 8.0)
	_antenna(Vector3(16.0, 18.0, 14.0), 7.0)
	_antenna(Vector3(50.0, 14.0, -42.0), 6.5)
	# neon signage on the building faces
	_neon_sign(Vector3(0.0, 8.0, -58.4), Vector3(12.0, 2.4, 0.3), Color(1.0, 0.4, 0.2))
	_neon_sign(Vector3(-58.4, 9.0, -45.0), Vector3(0.3, 2.4, 11.0), Color(0.3, 0.95, 0.75))
	_neon_sign(Vector3(58.4, 7.0, 45.0), Vector3(0.3, 2.4, 10.0), Color(0.95, 0.35, 0.95))
	_neon_sign(Vector3(20.0, 6.5, 58.4), Vector3(10.0, 2.2, 0.3), Color(0.4, 0.6, 1.0))
	# extra vent-block cover for cadence
	for cl in [Vector3(-40, 14, -52), Vector3(8, 14, 2), Vector3(-40, 19, 2), Vector3(52, 11, 42), Vector3(-24, 12, 56)]:
		_roof_unit(Vector3(1.6, 1.1, 1.6), cl)
	_water_tower(Vector3(53.0, 16.0, 6.0), 3.0, 3.0)                    # I's landmark
	# the new blocks: cover on their roofs, and signs on their faces so each
	# reads from across the gaps
	_roof_unit(Vector3(1.8, 1.1, 1.8), Vector3(-13.5, 13.05, 33.0))                   # K: a vent block to duck behind
	for cl in [Vector3(41.0, 16.55, -6.0), Vector3(52.0, 16.55, -9.0), Vector3(-52.0, 16.55, -14.0), Vector3(-38.0, 16.55, -20.0)]:
		_roof_unit(Vector3(1.6, 1.1, 1.6), cl)                                          # I and J: vent blocks
	_billboard(Vector3(51.5, 16.0, 11.5), 8.0, 4.0, PI, Color(1.0, 0.7, 0.2))          # I, facing F across the gap (clear of the ramp down)
	_neon_sign(Vector3(58.4, 10.0, 0.0), Vector3(0.3, 2.4, 12.0), Color(0.2, 1.0, 0.6))
	_neon_sign(Vector3(-45.0, 12.0, -23.4), Vector3(10.0, 2.0, 0.3), Color(1.0, 0.3, 0.3))
	_neon_sign(Vector3(-17.0, 8.0, 35.4), Vector3(7.0, 1.8, 0.3), Color(0.95, 0.85, 0.3))
	_roof_shelters()

# Cover from the drones (2026-11-14). Out on the open roofs they had you from
# every side with nothing over you, so each roof now has somewhere to get
# under: a carport of solar panels on four posts, or a plant room's tin
# awning with the unit under it a chest-high wall at your back. On E the
# upper cabin throws a tin awning out over its east and north walkways. Each
# stands well clear of the pod's landing sites, the bridges and the ramp
# heads. The posts are on the navmesh (the garrison walks round them); the
# roofs are not (no island of it up there), and the drones read them as
# ceilings, so a drone over one has to come round and down to find you.
const ROOF_SHELTERS := [
	# centre on the roof, width, depth, yaw, kind (0 solar, 1 plant)
	[Vector3(-40.0, 14.0, -38.0), 7.5, 5.5, 0.0, 0],         # A
	[Vector3(-6.0, 14.0, -50.0), 7.0, 5.0, 0.0, 1],          # B
	[Vector3(40.0, 14.0, -39.0), 6.5, 5.0, PI * 0.5, 0],     # C
	[Vector3(-54.0, 18.0, 19.0), 6.5, 5.0, 0.0, 1],          # D
	[Vector3(46.0, 16.0, -4.0), 7.0, 5.0, 0.0, 0],           # I
	[Vector3(52.0, 11.0, 38.0), 6.5, 5.0, PI, 1],            # F
	[Vector3(8.0, 11.0, 54.0), 6.0, 4.5, 0.0, 0],            # H
	[Vector3(-38.0, 11.0, 60.0), 6.5, 5.0, PI, 1],           # G, by the spawn
]

func _roof_shelters() -> void:
	var solar := _tex_surf(Tex.panels(77, Color(0.07, 0.10, 0.19), 6, 10, 0.15), 0.42, 0.45, 0.5)
	var frame := _surf(Color(0.62, 0.64, 0.66), 0.35, 0.8, 1.0)
	for s: Array in ROOF_SHELTERS:
		_roof_shelter(s[0], s[1], s[2], s[3], s[4], solar if int(s[4]) == 0 else _mat_metal, frame)
	# E's upper cabin (x -1..21, z 9..17, its roof at 18): tin awnings on brackets
	# out over the east walkway and the north one
	# (high enough for a signaller to walk under, as the shelters are)
	for a in [[Vector3(22.75, 17.15, 13.0), Vector3(3.4, 0.07, 7.6), Vector3(0.0, 0.0, -5.0)],
			[Vector3(10.0, 17.15, 18.35), Vector3(20.0, 0.07, 2.7), Vector3(5.0, 0.0, 0.0)]]:
		_box_node(a[1], _euler_xf(a[2], a[0]), _mat_metal, true, self)
		var along_z: bool = a[1].z > a[1].x
		var reach: float = a[1].x if along_z else a[1].z
		var span: float = a[1].z if along_z else a[1].x
		for k in 4:
			var t := (float(k) / 3.0 - 0.5) * (span - 1.0)
			var root := Vector3(21.0, 16.3, 13.0 + t) if along_z else Vector3(10.0 + t, 16.3, 17.0)
			var out := Vector3(1.0, 0.0, 0.0) if along_z else Vector3(0.0, 0.0, 1.0)
			# a strut from low on the wall up to the awning's edge
			var tip := root + out * (reach - 0.3) + Vector3(0.0, 0.62, 0.0)
			var mid := (root + tip) * 0.5
			var d := tip - root
			var rot := Vector3(0.0, 0.0, rad_to_deg(atan2(d.y, d.x))) if along_z else Vector3(-rad_to_deg(atan2(d.y, d.z)), 0.0, 0.0)
			_deco(Vector3(d.length(), 0.08, 0.08) if along_z else Vector3(0.08, 0.08, d.length()), mid, frame, rot)

# One shelter: kind 0 a carport of solar panels (a dark glass deck in a bright
# frame, tilted to the sky, a cabinet at its back for low cover); kind 1 a
# plant room's awning of corrugated tin over the unit (louvred, chest high).
func _roof_shelter(at: Vector3, w: float, d: float, yaw: float, kind: int, roof: StandardMaterial3D, frame: StandardMaterial3D) -> void:
	var tilt := 5.0 if kind == 0 else 3.0          # (+z end down: _euler_xf)
	var high := 3.2                                  # the deck's middle over the roof: its low edge clears
	                                                 # the tallest of the garrison (a signaller, 2.76 m)
	var yb := Basis(Vector3.UP, yaw)
	var deck_xf := _euler_xf(Vector3(tilt, rad_to_deg(yaw), 0.0), at + Vector3(0.0, high, 0.0))
	_box_node(Vector3(w, 0.08 if kind == 0 else 0.06, d), deck_xf, roof, true, self)
	var lean := tan(deg_to_rad(tilt))
	# the posts: square steel, each up to the underside of the deck over it
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var lz: float = sz * (d * 0.5 - 0.35)
			var ph := high - lz * lean - 0.05
			var p := at + yb * Vector3(sx * (w * 0.5 - 0.35), ph * 0.5, lz)
			_box_at(Vector3(0.14, ph, 0.14), Transform3D(yb, p), frame, true, true)
	if kind == 0:
		# the panels' frame: an edge strip all round and the joins between panels
		for lz in [-d * 0.5, d * 0.5]:
			_box_at(Vector3(w + 0.06, 0.06, 0.07), Transform3D(deck_xf.basis, deck_xf * Vector3(0.0, 0.05, lz)), frame, false, false)
		var n := maxi(2, int(w / 1.7))
		for i in n + 1:
			var lx := -w * 0.5 + w * float(i) / float(n)
			_box_at(Vector3(0.05, 0.05, d), Transform3D(deck_xf.basis, deck_xf * Vector3(lx, 0.05, 0.0)), frame, false, false)
		# the inverter cabinet at its back: something to crouch behind
		_add_box(Vector3(2.2, 1.1, 0.6), at + yb * Vector3(0.0, 0.55, -d * 0.5 + 0.7), _mat_metal, yaw)
	else:
		# the plant: a louvred unit across the back half, a duct off it up through the tin
		var unit := Vector3(w * 0.55, 1.45, 1.3)
		var uc := at + yb * Vector3(-w * 0.18, unit.y * 0.5, -d * 0.5 + 0.85)
		_add_box(unit, uc, _mat_keep, yaw)
		for i in 5:
			_box_at(Vector3(unit.x * 0.8, 0.05, 0.04), Transform3D(yb, uc + yb * Vector3(0.0, -0.45 + 0.2 * float(i), unit.z * 0.5 + 0.02)), frame, false, false)
		var hd := high + 0.5 - unit.y
		_box_at(Vector3(0.5, hd, 0.5), Transform3D(yb, uc + yb * Vector3(unit.x * 0.32, 0.0, 0.0) + Vector3(0.0, unit.y * 0.5 + hd * 0.5, 0.0)), _mat_metal, true, true)

# Rooftop water tower: a cylindrical tank on four legs with a conical cap.
func _water_tower(pos: Vector3, legh: float, tankh: float) -> void:
	for c in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		_add_box(Vector3(0.3, legh, 0.3), pos + Vector3(c.x * 1.3, legh * 0.5, c.y * 1.3), _mat_metal, 0.0)
	_static_cyl(1.9, tankh, pos + Vector3(0.0, legh + tankh * 0.5, 0.0), _mat_metal)
	_add_cone(1.95, 0.1, 1.4, pos + Vector3(0.0, legh + tankh + 0.6, 0.0), _mat_metal)
	# its hoops, the deck it stands on, the bracing between its legs, a ladder up
	# its side, a finial
	var dark: StandardMaterial3D = _roof_trim["dark"]
	for f in [0.12, 0.45, 0.8]:
		_deco_cyl(1.95, 0.08, pos + Vector3(0.0, legh + tankh * f, 0.0), dark)
	_deco_cyl(1.98, 0.14, pos + Vector3(0.0, legh + 0.07, 0.0), _mat_metal)
	var span := Vector2(2.6, legh - 0.2).length()
	var lean := rad_to_deg(atan2(legh - 0.2, 2.6))
	for face in 4:
		var yaw := float(face) * 90.0
		var out := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0.0, 0.0, 1.3)
		for sgn in [1.0, -1.0]:
			_deco(Vector3(span, 0.07, 0.07), pos + out + Vector3(0.0, legh * 0.5, 0.0), dark, Vector3(0.0, yaw, sgn * lean))
	var top := legh + tankh + 0.15
	for sx in [-0.22, 0.22]:
		_deco(Vector3(0.05, top, 0.05), pos + Vector3(sx, top * 0.5, 2.02), dark)
	for k in int(top / 0.32):
		_deco(Vector3(0.44, 0.035, 0.035), pos + Vector3(0.0, 0.25 + float(k) * 0.32, 2.02), dark)
	_deco_cyl(0.05, 0.5, pos + Vector3(0.0, legh + tankh + 1.45, 0.0), dark)

# A small rooftop hut/stairwell — four walls (doorway on +z) and a roof, CQC cover.
func _rooftop_hut(pos: Vector3, w: float, d: float, h: float, mat: StandardMaterial3D) -> void:
	_add_box(Vector3(w, h, 0.3), pos + Vector3(0.0, h * 0.5, -d * 0.5), mat)
	_add_box(Vector3(0.3, h, d), pos + Vector3(-w * 0.5, h * 0.5, 0.0), mat)
	_add_box(Vector3(0.3, h, d), pos + Vector3(w * 0.5, h * 0.5, 0.0), mat)
	_add_box(Vector3(w * 0.33, h, 0.3), pos + Vector3(-w * 0.335, h * 0.5, d * 0.5), mat)
	_add_box(Vector3(w * 0.33, h, 0.3), pos + Vector3(w * 0.335, h * 0.5, d * 0.5), mat)
	_add_box(Vector3(w + 0.4, 0.3, d + 0.4), pos + Vector3(0.0, h + 0.15, 0.0), _mat_wood)
	# its door frame, a caged lamp over the door with its light, a gutter, a vent
	# stack, and a dish on its flank
	var dark: StandardMaterial3D = _roof_trim["dark"]
	var door := pos + Vector3(0.0, 0.0, d * 0.5 + 0.02)
	for sx in [-1.0, 1.0]:
		_deco(Vector3(0.12, h - 0.4, 0.36), door + Vector3(sx * (w * 0.17 + 0.06), (h - 0.4) * 0.5, 0.0), _mat_keep)
	_deco(Vector3(w * 0.34 + 0.24, 0.16, 0.36), door + Vector3(0.0, h - 0.48, 0.0), _mat_keep)
	_deco(Vector3(0.26, 0.2, 0.22), door + Vector3(0.0, h - 0.18, 0.2), dark)
	_deco(Vector3(0.18, 0.12, 0.04), door + Vector3(0.0, h - 0.22, 0.32), _roof_trim["lamp"])
	_omni(door + Vector3(0.0, h - 0.3, 0.8), Color(1.0, 0.72, 0.42), 7.0, 1.3)
	_deco(Vector3(w + 0.5, 0.1, 0.14), pos + Vector3(0.0, h + 0.05, d * 0.5 + 0.27), dark)
	_deco_cyl(0.13, 0.9, pos + Vector3(w * 0.3, h + 0.75, -d * 0.25), _mat_metal)
	_deco_cyl(0.18, 0.08, pos + Vector3(w * 0.3, h + 1.22, -d * 0.25), dark)
	var dish := pos + Vector3(-w * 0.5 - 0.35, h * 0.72, -d * 0.15)
	_deco(Vector3(0.5, 0.06, 0.06), dish + Vector3(0.25, 0.0, 0.0), dark)
	_deco_cyl(0.45, 0.07, dish + Vector3(-0.02, 0.1, 0.0), _mat_metal, Vector3(0.0, 0.0, 55.0))
	_deco(Vector3(0.04, 0.04, 0.4), dish + Vector3(-0.2, 0.35, 0.0), dark, Vector3(0.0, 0.0, 55.0))

# A lit billboard standing on a roof: two legs + a glowing panel.
func _billboard(base: Vector3, w: float, h: float, rot_y: float, col: Color) -> void:
	var wa := Vector3(cos(rot_y), 0.0, -sin(rot_y))   # panel width axis
	_add_box(Vector3(0.35, 3.0, 0.35), base + wa * (w * 0.4) + Vector3(0.0, 1.5, 0.0), _mat_metal, rot_y)
	_add_box(Vector3(0.35, 3.0, 0.35), base - wa * (w * 0.4) + Vector3(0.0, 1.5, 0.0), _mat_metal, rot_y)
	# The face carries printed signage rather than one flat colour: the glyph
	# blocks are what glow, the hoarding around them stays dark.
	var face := Tex.signage(int(absf(base.x) * 31.0 + absf(base.z) * 7.0 + w), col, 4)
	var mat := StandardMaterial3D.new()
	Build.props(mat, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_texture = face, emission_enabled = true,
		emission = Color.WHITE, emission_texture = face, emission_energy_multiplier = 1.05,
	})
	# A quad, for the same reason the cathedral glass is: a BoxMesh face only
	# gets a sixth of the UV square, so the sign would show one corner of itself.
	_deco(Vector3(w + 0.3, h + 0.3, 0.22), base + Vector3(0.0, 3.0 + h * 0.5, 0.0),
		_mat_metal, Vector3(0.0, rad_to_deg(rot_y), 0.0))   # hoarding behind the face
	var m := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	qm.material = mat
	m.mesh = qm
	m.position = base + Vector3(sin(rot_y) * 0.16, 3.0 + h * 0.5, cos(rot_y) * 0.16)
	m.rotation.y = rot_y
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	_omni(base + Vector3(sin(rot_y) * 1.5, 3.0 + h * 0.5, cos(rot_y) * 1.5), col, 14.0, 1.6)

# A slim antenna mast topped by a blinking-red aircraft-warning light.
func _antenna(base: Vector3, h: float) -> void:
	_add_box(Vector3(0.18, h, 0.18), base + Vector3(0.0, h * 0.5, 0.0), _mat_metal, 0.0)
	for yy in [0.35, 0.65]:
		_add_box(Vector3(0.9, 0.06, 0.06), base + Vector3(0.0, h * yy, 0.0), _mat_metal, 0.0)
	var red := StandardMaterial3D.new()
	Build.props(red, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true,
		emission = Color(1.0, 0.12, 0.1), emission_energy_multiplier = 3.0,
		albedo_color = Color(1.0, 0.2, 0.15),
	})
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	Build.props(sm, {radius = 0.22, height = 0.44, material = red})
	bulb.mesh = sm
	bulb.position = base + Vector3(0.0, h + 0.1, 0.0)
	add_child(bulb)
	# three guy wires down to the roof
	for k in 3:
		var a := TAU * float(k) / 3.0 + 0.4
		var hi := base + Vector3(0.0, h * 0.82, 0.0)
		var lo := base + Vector3(cos(a) * h * 0.42, 0.05, sin(a) * h * 0.42)
		_box_at(Vector3(0.025, 0.025, hi.distance_to(lo)), Transform3D(Basis.looking_at(hi - lo, Vector3.UP), (hi + lo) * 0.5), _roof_trim["dark"], false, false)
		_deco(Vector3(0.2, 0.1, 0.2), lo, _roof_trim["dark"])
	_omni(base + Vector3(0.0, h + 0.1, 0.0), Color(1.0, 0.2, 0.15), 6.0, 1.4)

# A rooftop plant unit (2026-11-17: they were bare boxes): the solid casing on a
# plinth, louvres down two faces, a fan's grille on top, a conduit into the roof.
func _roof_unit(size: Vector3, pos: Vector3) -> void:
	var dark: StandardMaterial3D = _roof_trim["dark"]
	_add_box(size, pos, _mat_metal)
	var top := pos.y + size.y * 0.5
	var foot := pos.y - size.y * 0.5
	_deco(Vector3(size.x + 0.14, 0.12, size.z + 0.14), Vector3(pos.x, foot + 0.06, pos.z), _mat_keep)
	for i in 4:
		var y := foot + size.y * (0.3 + 0.14 * float(i))
		for sz in [-1.0, 1.0]:
			_deco(Vector3(size.x * 0.76, 0.04, 0.06), Vector3(pos.x, y, pos.z + sz * (size.z * 0.5 + 0.02)), dark, Vector3(sz * 35.0, 0.0, 0.0))
	var r := minf(size.x, size.z) * 0.36
	_deco_cyl(r, 0.04, Vector3(pos.x, top + 0.02, pos.z), dark)
	for k in 3:
		_deco(Vector3(r * 2.0, 0.03, 0.05), Vector3(pos.x, top + 0.055, pos.z), _mat_metal, Vector3(0.0, 60.0 * float(k) + 15.0, 0.0))
	_deco_cyl(r * 0.25, 0.08, Vector3(pos.x, top + 0.06, pos.z), _mat_metal)
	_deco(Vector3(0.08, size.y * 0.7, 0.08), Vector3(pos.x + size.x * 0.5 + 0.06, foot + size.y * 0.35, pos.z - size.z * 0.3), dark)
	_deco(Vector3(0.6, 0.08, 0.08), Vector3(pos.x + size.x * 0.5 + 0.34, foot + 0.04, pos.z - size.z * 0.3), dark)

# Is `p` within `r` of one of this map's pod sites (landing or arrival)?
func _near_pod(p: Vector3, r: float) -> bool:
	var spots: Array = []
	for s: Array in POD_SITES.get(_level, []):
		spots.append(s[0])
	if POD_ARRIVE.has(_level):
		spots.append(POD_ARRIVE[_level][0])
	for q: Vector3 in spots:
		if Vector2(q.x - p.x, q.z - p.z).length() < r:
			return true
	return false

# A skylight (2026-11-17: it was a wooden box): the solid curb, a glass ridge on
# it lit warm from the floor below, its frame.
func _skylight(at: Vector3) -> void:
	var dark: StandardMaterial3D = _roof_trim["dark"]
	_add_box(Vector3(2.2, 0.9, 2.2), at + Vector3(0.0, 0.45, 0.0), _mat_keep)
	var lean := rad_to_deg(atan2(0.5, 1.05))
	var pane := Vector2(1.05, 0.5).length()
	for sx in [-1.0, 1.0]:
		_deco(Vector3(pane, 0.04, 2.1), at + Vector3(sx * 0.525, 0.9 + 0.25, 0.0), _roof_trim["glass"], Vector3(0.0, 0.0, -sx * lean))
		for k in 3:
			_deco(Vector3(pane, 0.06, 0.05), at + Vector3(sx * 0.525, 0.9 + 0.27, -0.9 + 0.9 * float(k)), dark, Vector3(0.0, 0.0, -sx * lean))
	_deco(Vector3(0.08, 0.08, 2.2), at + Vector3(0.0, 1.41, 0.0), dark)

func _static_cyl(radius: float, height: float, pos: Vector3, mat: StandardMaterial3D) -> void:
	_cyl_at(radius, radius, height, Transform3D(Basis.IDENTITY, pos), mat)

# A universal catch volume far beneath every map. Anything that leaves the world
# — a bot shoved off a ledge, a player who clips through a bad spawn — lands here
# instead of falling forever: the player is hauled back to their spawn point at
# half hp, regular bots despawn, bosses relocate. It sits well below every
# map-specific void volume, so the two can never both fire on the same body.
# Position-based safety net. The catch volume only fires if a body actually
# collides with it; this sweep culls anything that has left the world by
# COORDINATE — fallen below the floor, or stranded far outside the arena where it
# can no longer path back. Without it a single stray bot stalls the wave forever.
func _cull_out_of_bounds() -> void:
	if _level == -1:
		return
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.is_queued_for_deletion():
			continue
		var p: Vector3 = (b as Node3D).global_position
		if p.y < OOB_Y or absf(p.x) > OOB_XZ or absf(p.z) > OOB_XZ:
			_on_void_entered(b)
	var pl := get_tree().get_first_node_in_group("player")
	if pl is Node3D and (pl as Node3D).global_position.y < OOB_Y:
		_on_void_entered(pl)

func _add_kill_floor() -> void:
	var catch := Area3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4000.0, 60.0, 4000.0)
	cs.shape = bs
	catch.position = Vector3(0.0, -110.0, 0.0)
	catch.add_child(cs)
	catch.body_entered.connect(_on_void_entered)
	add_child(catch)

func _on_void_entered(body: Node) -> void:
	if body.is_in_group("player"):
		if _void_cd > 0.0:
			return
		_void_cd = 0.6
		if body.has_method("void_fall"):
			body.void_fall()
	elif body.is_in_group("bots"):
		if body.is_queued_for_deletion():
			return   # already caught by another volume this frame
		# bosses don't die to the pit — the Bad Man just vanishes to a new spot
		# (null-safe: regular bots have no is_boss property, so get() returns null)
		if body.get("is_boss") == true:
			if body.has_method("_vanish"):
				body.call_deferred("_vanish")
			return
		# deferred: killing the bot here would disable its collider mid-physics-flush
		if body.has_method("take_damage"):
			body.call_deferred("take_damage", 100000.0, (body as Node3D).global_position)
		body.call_deferred("queue_free")

# One tower: solid core, brick band, roofline trim, knee-wall parapet (0.45 so
# bots can step it), and rooftop furniture.
func _building(cx: float, cz: float, w: float, d: float, h: float, brick: StandardMaterial3D, parapet := true) -> void:
	_add_box(Vector3(w, h, d), Vector3(cx, h * 0.5, cz), _mat_keep, 0.0)
	# and on down, out of sight, to a street far below in the dark (only to be
	# seen: nothing down there to stand on, and the fall still catches you)
	_deco(Vector3(w, 50.0, d), Vector3(cx, -25.0, cz), _mat_keep)
	if _roof_deck != null:
		# Gravel-over-tar decking, 2 cm proud of the core so the walking surface
		# reads as roofing rather than as the side of the building continued.
		# Purely visual: the core underneath still carries the collision.
		_deco(Vector3(w - 0.05, 0.3, d - 0.05), Vector3(cx, h - 0.13, cz), _roof_deck)
	_deco(Vector3(w + 0.4, 2.2, d + 0.4), Vector3(cx, 1.1, cz), brick)          # street-level band (only to be seen: solid, it was a lip down there that caught you falling, short of the void)
	_add_box(Vector3(w + 0.5, 0.5, d + 0.5), Vector3(cx, h - 0.25, cz), brick, 0.0)     # cornice
	_facade_windows(cx, cz, w, d, h, -23.2)   # (lit floors running on down the tower)
	if not parapet:
		return
	# the coping round the roof edge: a low stone lip you see, never one you
	# catch on (the old knee-wall snagged every jump and every bridge landing)
	var t := 0.35
	var ph := 0.1
	_deco(Vector3(w, ph, t), Vector3(cx, h + ph * 0.5, cz + d * 0.5 - t * 0.5), _mat_stone)
	_deco(Vector3(w, ph, t), Vector3(cx, h + ph * 0.5, cz - d * 0.5 + t * 0.5), _mat_stone)
	_deco(Vector3(t, ph, d), Vector3(cx + w * 0.5 - t * 0.5, h + ph * 0.5, cz), _mat_stone)
	_deco(Vector3(t, ph, d), Vector3(cx - w * 0.5 + t * 0.5, h + ph * 0.5, cz), _mat_stone)
	# a plant unit, a hooded vent, and a pipe run
	_roof_unit(Vector3(1.6, 1.2, 1.6), Vector3(cx - w * 0.25, h + 0.6, cz - d * 0.25))
	_add_box(Vector3(0.8, 1.0, 0.8), Vector3(cx + w * 0.28, h + 0.5, cz + d * 0.22), _mat_metal)
	_deco(Vector3(0.84, 0.14, 0.84), Vector3(cx + w * 0.28, h + 1.07, cz + d * 0.22), _roof_trim["dark"])      # (the louvred throat)
	_deco(Vector3(1.1, 0.1, 1.1), Vector3(cx + w * 0.28, h + 1.19, cz + d * 0.22), _mat_metal)               # (its hood)
	# (stepped through, not over: a man walking into its end stood there, 2026-11-14)
	_deco_cyl(0.14, d * 0.6, Vector3(cx + w * 0.36, h + 0.2, cz), _mat_metal, Vector3(90.0, 0.0, 0.0))
	for k in 4:
		_deco(Vector3(0.36, 0.08, 0.12), Vector3(cx + w * 0.36, h + 0.04, cz + d * 0.6 * (float(k) / 3.0 - 0.5)), _roof_trim["dark"])
	var sky := Vector3(cx + w * 0.1, h, cz - d * 0.3)
	var under_tower := false                 # (C's stood under its water tower, a leg through it)
	for wt: Vector2 in [Vector2(48.0, -50.0), Vector2(-48.0, 4.0), Vector2(48.0, 50.0), Vector2(53.0, 6.0)]:
		under_tower = under_tower or Vector2(sky.x - wt.x, sky.z - wt.y).length() < 3.6
	if not _near_pod(sky, 5.5) and not under_tower:   # (G's stood under the pod's landing site)
		_skylight(sky)

# One axis-aligned quad into an open SurfaceTool, tinted by vertex colour.
func _pane(st: SurfaceTool, ctr: Vector3, right: Vector3, pw: float, ph: float, col: Color) -> void:
	var dx := right * (pw * 0.5)
	var dy := Vector3(0.0, ph * 0.5, 0.0)
	for v in [ctr - dx - dy, ctr + dx - dy, ctr + dx + dy,
			ctr - dx - dy, ctr + dx + dy, ctr - dx + dy]:
		st.set_color(col)
		st.add_vertex(v)

# Window grid on all four faces of a building. Texture alone cannot save a bare
# facade at night - what sells it is the scatter of lit and dark panes - so
# these are real quads, baked into one mesh per building so a couple of hundred
# panes stay a single draw call. Unshaded with vertex colours: the colour you
# set is the colour that ships, no lighting pass involved.
func _facade_windows(cx: float, cz: float, w: float, d: float, h: float, bottom := 2.6) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cx * 131.0 + cz * 17.0 + w * 7.0)
	var ww := 0.78
	var wh := 1.00
	var storey := 2.15
	var pitch := 1.30
	var y0 := bottom
	var rows := int((h - 1.9 - y0) / storey) + 1
	if rows < 1:
		return
	var lit := [Color(1.00, 0.80, 0.44), Color(1.00, 0.62, 0.30),
		Color(0.66, 0.83, 1.00), Color(0.95, 0.90, 0.74)]
	var dark := Color(0.055, 0.062, 0.090)     # unlit glass
	var reveal := Color(0.028, 0.030, 0.040)   # the recess the pane sits in
	# each face: offset from the building centre, the direction windows run in,
	# and how much wall there is to fill
	var faces := [
		[Vector3(0.0, 0.0, d * 0.5), Vector3(1.0, 0.0, 0.0), w],
		[Vector3(0.0, 0.0, -d * 0.5), Vector3(1.0, 0.0, 0.0), w],
		[Vector3(w * 0.5, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), d],
		[Vector3(-w * 0.5, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), d],
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		var right: Vector3 = f[1]
		# the face normal is whichever axis `right` is not, pointing outward
		var out := (Vector3(f[0]) * 2.0).normalized()
		var cols := int((float(f[2]) - 1.6) / pitch)
		for r in rows:
			# lights cluster by floor rather than sprinkling evenly: a couple of
			# storeys run mostly dark, one or two are nearly full
			var floor_lit := rng.randf_range(0.22, 0.80)
			for c in cols:
				var off := (float(c) - float(cols - 1) * 0.5) * pitch
				var ctr := Vector3(cx, y0 + float(r) * storey, cz) + Vector3(f[0]) + right * off
				var col := dark
				if rng.randf() < floor_lit:
					col = lit[rng.randi() % lit.size()] * rng.randf_range(0.18, 0.85)
				_pane(st, ctr + out * 0.025, right, ww + 0.30, wh + 0.26, reveal)
				_pane(st, ctr + out * 0.055, right, ww, wh, col)
	var pane := StandardMaterial3D.new()
	Build.props(pane, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, vertex_color_is_srgb = true,
		vertex_color_use_as_albedo = true,
		cull_mode = BaseMaterial3D.CULL_DISABLED,   # saves getting winding right per face
	})
	var mi := MeshInstance3D.new()
	Build.props(mi, {
		mesh = st.commit(), material_override = pane,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	add_child(mi)

# A plank bridge across the gap between two roofs. Its deck lies flush with the
# roofs it joins (its ends sunk into them): laid on top, each end was a 0.3 m
# plank step that stopped anything without a step-up, the Bad Man among them.
func _roof_bridge(center: Vector3, length: float, along_x: bool) -> void:
	var deck := Vector3(length, 0.3, 2.6) if along_x else Vector3(2.6, 0.3, length)
	_add_box(deck, center + Vector3(0.0, -0.13, 0.0), _mat_wood)
	var rail := Vector3(length, 1.0, 0.15) if along_x else Vector3(0.15, 1.0, length)   # (waist high: nothing steps up onto it and off the side)
	var off := Vector3(0.0, 0.52, 1.22) if along_x else Vector3(1.22, 0.52, 0.0)
	_add_box(rail, center + off, _mat_wood)
	_add_box(rail, center - off + Vector3(0.0, 1.04, 0.0), _mat_wood)

# A plank ramp from roof edge a up (or down) to roof edge b: a sloped deck on
# its own stringers, a rail down each side, gentle enough that the garrison
# walks it and nobody has to jump the gap.
func _roof_ramp(a: Vector3, b: Vector3, width := 2.6) -> void:
	# the high end tops out 0.7 m short of the roof's edge point, out past the
	# cornice, and a flat landing level with that roof carries you on: a deck
	# still climbing under the cornice is a lip you stop dead against
	var flip := a.y > b.y
	var lo := b if flip else a
	var hi := a if flip else b
	var back := Vector3(lo.x - hi.x, 0.0, lo.z - hi.z).normalized()
	var top := hi + back * 0.7
	var land_yaw := atan2(-back.x, -back.z)
	_add_box3(Vector3(width, 0.3, 1.0), (top + hi) * 0.5 - back * 0.15 - Vector3(0.0, 0.15, 0.0), Vector3(0.0, rad_to_deg(land_yaw), 0.0), _mat_wood)
	a = top if flip else a
	b = b if flip else top
	var d := b - a
	var run := Vector2(d.x, d.z).length()
	var slope := atan2(d.y, run)
	var yaw := atan2(d.x, d.z)
	var rot := Vector3(-rad_to_deg(slope), rad_to_deg(yaw), 0.0)
	var length := d.length()
	var lo_dir := (lo - (a if flip else b)).normalized() if false else (a - b).normalized() if not flip else (b - a).normalized()
	var mid := (a + b) * 0.5 - Vector3(0.0, 0.15 / cos(slope), 0.0) + lo_dir * 0.15
	_add_box3(Vector3(width, 0.3, length + 0.3), mid, rot, _mat_wood)   # (it runs 0.3 on under the low roof's edge)
	var side := Vector3(d.z, 0.0, -d.x).normalized() * (width * 0.5 - 0.08)
	for s in [1.0, -1.0]:
		_add_box3(Vector3(0.12, 0.12, length), mid + side * s + Vector3(0.0, 0.95, 0.0), rot, _mat_wood)       # handrail
		_add_box3(Vector3(0.1, 0.9, 0.1), a + side * s + Vector3(0.0, 0.45, 0.0), Vector3.ZERO, _mat_wood)   # posts
		_add_box3(Vector3(0.1, 0.9, 0.1), b + side * s + Vector3(0.0, 0.45, 0.0), Vector3.ZERO, _mat_wood)

# Scaffold staircase running along z (dir_z = +1 north-to-south ascending, -1 the
# other way): short overlapping blocks the garrison climbs, each rising an even
# share of the way up to `top`, so the last is flush with the roof it reaches
# (2026-11-17: at a fixed 0.45 the H stair stood 0.15 proud of E, a lip a brute
# coming off E stood against for good).
func _roof_steps(base: Vector3, dir_z: float, count: int, top: float) -> void:
	var rise := (top - base.y) / float(count)
	var run := 0.85
	for i in count:
		# each step solid down to the roof it climbs from: floating, the gap under
		# the top steps was a pocket the navmesh (for a 1.75 m man) sent the tall
		# men into, where they stood wedged for good (2026-11-14)
		var bh := rise * float(i + 1) + 0.1
		var p := base + Vector3(0.0, rise * float(i + 1) - bh * 0.5, dir_z * run * float(i))
		_add_box(Vector3(3.0, bh, run * 1.35), p, _mat_wood)
		# and a rail either side, a metre over the tread: on at the foot only (a man
		# shown a way up the side would stand there trying the 0.45 m riser)
		for sx in [-1.0, 1.0]:
			_add_box(Vector3(0.12, bh + 1.0, run * 1.35), p + Vector3(sx * 1.56, 0.5, 0.0), _mat_wood)

# Distant skyline: a ring of dark silhouette towers well outside the playfield.
func _city_backdrop() -> void:
	var sil := Build.mat({albedo_color = Color(0.07, 0.08, 0.12), roughness = 1.0})
	var rng := RandomNumberGenerator.new()
	rng.seed = 7231
	for i in 34:
		var a := TAU * float(i) / 34.0 + rng.randf_range(-0.06, 0.06)
		var r := rng.randf_range(175.0, 265.0)
		var bw := rng.randf_range(14.0, 30.0)
		var bh := rng.randf_range(22.0, 64.0)
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(bw, bh + 60.0, bw)   # extend below the roofline into the void
		bm.material = sil
		m.mesh = bm
		m.position = Vector3(cos(a) * r, (bh - 60.0) * 0.5, sin(a) * r)
		m.rotation.y = rng.randf_range(0.0, TAU)
		add_child(m)

func _spawn_roof_bots() -> void:
	if _boss_stage_setup(Vector3(0.0, 32.0, 0.0)):
		return
	# roofs: A/B/C tier 14, D/E-upper tier 18, E base 14, F/G/H tier 11.
	# NOTE: roof G is the player's spawn roof — no hostiles start on or over it.
	_pool("rifle", [
		Vector3(-50.0, 15.0, -50.0), Vector3(-38.0, 15.0, -40.0),   # A
		Vector3(-4.0, 15.0, -48.0), Vector3(5.0, 15.0, -40.0),      # B
		Vector3(42.0, 15.0, -48.0), Vector3(50.0, 15.0, -40.0),     # C
		Vector3(-50.0, 19.0, 6.0), Vector3(-40.0, 19.0, 16.0),      # D
		Vector3(4.0, 15.0, 0.0), Vector3(18.0, 15.0, 4.0), Vector3(10.0, 19.0, 15.0),  # E
		Vector3(50.0, 12.0, 50.0), Vector3(40.0, 12.0, 38.0),        # F
		Vector3(5.0, 12.0, 44.0),                                    # H
		Vector3(44.0, 17.0, -6.0), Vector3(52.0, 17.0, 4.0),        # I
		Vector3(-50.0, 17.0, -17.0),                                # J
	])
	# sentries hold the parapet corners overlooking the gaps
	_pool("sentry", [
		Vector3(-58.0, 15.0, -58.0), Vector3(12.0, 15.0, -57.0),
		Vector3(56.0, 15.0, -44.0), Vector3(-58.0, 19.0, 22.0),
		Vector3(24.0, 19.0, 28.0), Vector3(56.0, 12.0, 56.0),
		Vector3(-58.0, 19.0, 2.0), Vector3(24.0, 15.0, -8.0),
	])
	# runners rush the bridges
	_pool("runner", [
		Vector3(-21.0, 15.0, -45.0), Vector3(23.0, 15.0, -45.0),
		Vector3(10.0, 15.0, -18.0), Vector3(24.0, 12.0, 48.0),
		Vector3(-15.0, 19.0, 14.0), Vector3(5.0, 12.0, 52.0), Vector3(10.0, 15.0, 2.0),
	])
	# brutes anchor the big roofs
	_pool("brute", [
		Vector3(-45.0, 15.0, -45.0), Vector3(2.0, 15.0, 5.0), Vector3(45.0, 12.0, 45.0),
	])
	# gargoyles rule the skyline between the towers
	_pool("gargoyle", [
		Vector3(-45.0, 24.0, 10.0), Vector3(10.0, 24.0, 14.0), Vector3(0.0, 22.0, -45.0),
		Vector3(45.0, 18.0, 45.0), Vector3(30.0, 20.0, 32.0), Vector3(45.0, 20.0, -45.0),
	])
	_pool("warden", [Vector3(6.0, 15.0, -6.0), Vector3(-45.0, 15.0, -42.0)])
	# signallers hold the big central and far roofs, calling the skyline garrison on
	# (none on E's stair, x 8.5..11.5, z 1..9: a brute, a warden and a signaller
	# were set down in it until 2026-11-14, and stood wedged)
	_pool("signaller", [Vector3(18.0, 15.0, 6.0), Vector3(45.0, 12.0, 45.0)])
	# the field: open floor across the whole map, from its navmesh (scratchpad spawnfield.gd),
	# for the infantry to spread over and any kind to spill onto
	_pool("field", [
		Vector3(-13.9, 14.0, 34.5), Vector3(-32.4, 19.5, -2.1), Vector3(41.9, 15.6, 19.6),
		Vector3(-31.7, 15.5, -58.0), Vector3(-9.7, 15.5, -32.4), Vector3(35.4, 15.5, -33.4),
		Vector3(-57.4, 15.5, -30.9), Vector3(-35.5, 17.5, -21.6), Vector3(-25.6, 16.0, 24.8),
		Vector3(9.5, 12.8, 28.1), Vector3(54.3, 12.5, 34.2), Vector3(35.0, 17.3, 4.8),
	])
	_muster()

# ============================ LEVEL 4: THE HOMESTEAD ============================
# The estate (redone 2026-11-26, asked for: "instead of being a single tiny
# cabin, make it a map thats half indoors, half outdoors": the burnt ruin of a
# "2-3 story midcentury building, now abandoned", an estate house, with
# "multiple floors, increasingly charred to a crisp as you near the half thats
# outright collapsed", that half opening "onto the same homestead forest, but
# thicker, and more intensely forested"; "choosing between the forest and the
# ruins, each with its own advantages"; "this should all look old, like the fire
# happened a decade or two ago"). The house stands west of the middle, long
# east to west, three storeys under a flat roof with deep eaves. The fire took it
# from the east: its west end is whole and only smoked, the rooms go black
# toward the middle, floors and roof give way, and its east third is down,
# rubble round a chimney still standing, saplings up through it, open to the
# wood. The pines stand close all round it and closest east of it. The ruin is
# cover, height and shelter (under its roof no snow, no frost, no wind); the
# wood is room to move, to flank and to be lost in. Until 2026-11-26 the map was
# a log cabin in a clearing, with two wooden outposts, a frozen pond and log
# barricades.

func _build_snow_level() -> void:
	_setup_input()
	_build_materials()
	_snow_materials()   # before the env: the ground slab is built in there
	_build_snow_env()
	_fk = FortKit.new(_navregion)
	_estate()
	_build_snow_forest()
	_snow_floor()
	_snowfall()
	_aurora()
	_snow_hills()
	_fk.commit(self)
	_fk = null
	_bake_nav()
	_spawn_player(Vector3(-24.0, 1.4, 34.0), 0.0)   # the forecourt, facing the house
	_spawn_snow_bots()
	_build_hud()
	_start_music()

func _build_snow_env() -> void:
	# cold winter pre-dawn: pale low sun, blue shadow fill, milky fog
	var sun := DirectionalLight3D.new()
	Build.props(sun, {
		rotation = Vector3(deg_to_rad(-10.0), deg_to_rad(110.0), 0.0), light_color = Color(0.95, 0.88, 0.78),
		light_energy = 0.6, light_angular_distance = 1.5, shadow_enabled = true,
		directional_shadow_max_distance = 220.0,
	})
	add_child(sun)
	var fill := DirectionalLight3D.new()
	Build.props(fill, {
		rotation = Vector3(deg_to_rad(-55.0), deg_to_rad(-115.0), 0.0), light_color = Color(0.62, 0.70, 0.88),
		light_energy = 0.75, shadow_enabled = false,
	})
	add_child(fill)
	var sky_mat := ProceduralSkyMaterial.new()
	Build.props(sky_mat, {
		sky_top_color = Color(0.32, 0.38, 0.50), sky_horizon_color = Color(0.66, 0.62, 0.62),
		ground_bottom_color = Color(0.55, 0.58, 0.64), ground_horizon_color = Color(0.62, 0.60, 0.62),
		sky_energy_multiplier = 0.9,
	})
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky, ambient_light_source = Environment.AMBIENT_SOURCE_SKY,
		ambient_light_energy = 1.1, reflected_light_source = Environment.REFLECTION_SOURCE_SKY,
		tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.35, tonemap_white = 6.0,
		ssao_enabled = true, ssao_radius = 1.2, ssao_intensity = 0.8, glow_enabled = true, glow_intensity = 0.4,
		glow_strength = 1.0, glow_bloom = 0.12, glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT,
		fog_enabled = true, fog_light_color = Color(0.62, 0.66, 0.74), fog_density = 0.0015,
		fog_sky_affect = 0.5, fog_aerial_perspective = 0.7, volumetric_fog_enabled = true,
		volumetric_fog_density = 0.014, volumetric_fog_albedo = Color(0.72, 0.75, 0.82),
		volumetric_fog_length = 120.0, volumetric_fog_ambient_inject = 0.55,
	})
	_add_env(env)
	_new_navregion(AABB(Vector3(-96.0, -5.0, -96.0), Vector3(192.0, 40.0, 192.0)))   # (out to the walls: up the hills at the edge)
	_snow_ground()
	var be := SNOW_EDGE - 1.0
	var bh := 40.0
	_add_barrier(Vector3(2.0 * be, bh, 2.0), Vector3(0.0, bh * 0.5, be))
	_add_barrier(Vector3(2.0 * be, bh, 2.0), Vector3(0.0, bh * 0.5, -be))
	_add_barrier(Vector3(2.0, bh, 2.0 * be), Vector3(be, bh * 0.5, 0.0))
	_add_barrier(Vector3(2.0, bh, 2.0 * be), Vector3(-be, bh * 0.5, 0.0))

# The Homestead's materials: the estate's and the wood's. Built once a level
# build; the shared handles are overwritten too, as every map's are.
var _cab := {}

func _snow_materials() -> void:
	_mat_snow = _tex_surf(Tex.snowfield(55, Color(0.90, 0.92, 0.96), Color(0.70, 0.78, 0.90)), 0.11, 0.0, 0.9)
	_mat_stone = _tex_surf(Tex.fieldstone(44, Color(0.46, 0.45, 0.44), Color(0.30, 0.29, 0.28), 5), 0.42)
	_mat_wood = _tex_surf(Tex.planks(212, Color(0.34, 0.25, 0.17), Color(0.09, 0.07, 0.05), 13, 2), 0.40)   # weathered boards
	_mat_keep = _mat_wood
	_mat_metal = _tex_surf(Tex.ribbed(318, Color(0.13, 0.13, 0.14), 12, Color(0.30, 0.16, 0.08), 0.22), 0.7, 0.55, 0.8)
	_cab = {
		"bark": _tex_surf(Tex.bark(66, Color(0.24, 0.17, 0.12), 7), 1.1),
		# the house's plaster: smoked, burnt, burnt black (by how near the fire's worst)
		"wall0": _tex_surf(Tex.plaster(71, Color(0.66, 0.63, 0.57), 0.28), 0.55, 0.0, 1.0),
		"wall1": _tex_surf(Tex.plaster(72, Color(0.6, 0.57, 0.52), 0.6), 0.55, 0.0, 1.0),
		"wall2": _tex_surf(Tex.plaster(73, Color(0.5, 0.47, 0.43), 0.9), 0.55, 0.0, 1.1),
		"char": _tex_surf(Tex.charwood(74), 0.8, 0.0, 1.5),
		# its terrazzo, dusty, then sooted, then burnt
		"floor0": _tex_surf(Tex.blocks(75, Color(0.56, 0.54, 0.5), Color(0.46, 0.44, 0.41), 3, 3, 0.06, 0.02, 0.35, 0.0), 0.4),
		"floor1": _tex_surf(Tex.blocks(76, Color(0.32, 0.3, 0.28), Color(0.2, 0.19, 0.18), 3, 3, 0.08, 0.02, 0.7, 0.0), 0.4),
		"floor2": _tex_surf(Tex.plaster(77, Color(0.34, 0.32, 0.3), 0.92), 0.3),
		"stone": _mat_stone,
		"soot_stone": _tex_surf(Tex.fieldstone(45, Color(0.3, 0.29, 0.28), Color(0.15, 0.14, 0.13), 5), 0.42),
		"concrete": _tex_surf(Tex.panels(78, Color(0.52, 0.51, 0.49), 3, 2, 0.7), 0.18),
		"steel": _surf(Color(0.22, 0.12, 0.07), 0.78, 0.45, 1.0),     # rust
		"dark": _surf(Color(0.02, 0.02, 0.02), 1.0, 0.0, 1.0),
		# what lies open to the sky: snow settled on whatever faces up
		"open_floor": _snowy("est_floor", Color(0.07, 0.065, 0.06), Color(0.16, 0.15, 0.14), 1.04, 0.95),
		"open_char": _snowy("est_char", Color(0.05, 0.045, 0.04), Color(0.1, 0.09, 0.08), 0.6, 0.95),
		"rubble": _snowy("est_rubble", Color(0.16, 0.15, 0.14), Color(0.34, 0.32, 0.29), 0.5, 0.95),
		"roof": _snowy("est_roof", Color(0.14, 0.13, 0.12), Color(0.24, 0.23, 0.22), 0.55, 0.9),
		"open_rust": _snowy("est_rust", Color(0.18, 0.09, 0.05), Color(0.3, 0.16, 0.08), 0.6, 0.85),
	}

# ---- the estate ----
# Its plan: x east, z south. Walls at x EST_W (the west end) and z EST_N / EST_S;
# it ran to x -6, the last 18 m of it now rubble. Every floor is laid in 3 m
# cells (EST_CELL) and is solid where it still stands: as far east as its row
# reaches (EST_REACH, broken ragged except on EST_FIRM's rows, which the fallen
# slabs rest on) and wherever it is not holed (EST_HOLES: the stairs' wells, and
# where the fire burnt through). A storey is 4.2 m, 3.9 m clear under the slab
# over it; every door is 3.2 m high or more (the garrison's tallest stand 2.76).
const EST_W := -66.0
const EST_N := -15.0
const EST_S := 15.0
const EST_CELL := 3.0
const EST_TOP := [0.3, 4.5, 8.7, 12.9]           # the ground floor's top, the first's, the second's, the roof's
const EST_REACH := [-6.0, -24.0, -36.0, -45.0]   # how far east each still stands (the ground floor's past -24 under rubble)
const EST_HOLES := [
	[],
	[[-51.0, -39.0, -3.0, 0.0], [-36.0, -33.0, -12.0, -6.0], [-30.0, -27.0, 9.0, 15.0]],
	[[-63.0, -51.0, 0.0, 3.0], [-42.0, -39.0, -9.0, -3.0]],
	[[-51.0, -45.0, 3.0, 9.0]],
]
const EST_WELLS := 1                             # (each floor's first hole is a stairwell: railed, not burnt)
const EST_FIRM := [[], [2, 3, 6, 7], [6, 7], []]
var _est_rng := RandomNumberGenerator.new()
var _est_rows: Array = []                        # [level][row]: how far east that row still runs
var _est_sapling: Mesh = null

func _estate() -> void:
	_est_rng.seed = 2611
	_est_rows = []
	for lv in 4:
		var row: Array = []
		for j in 10:
			var r: float = EST_REACH[lv]
			if lv > 0 and not (j in EST_FIRM[lv]):
				r += float(_est_rng.randi_range(-1, 1)) * EST_CELL
			row.append(r)
		_est_rows.append(row)
	for lv in 4:
		_est_slab(lv)
	_est_shell()
	_est_stairs()
	_est_rooms()
	_est_rubble()
	_est_grounds()

# How far the fire had the house at x: 0 smoked (the west rooms), 1 burnt out (by x -16).
func _est_burn(x: float) -> float:
	return clampf((x + 60.0) / 44.0, 0.0, 1.0)

func _est_wallmat(x: float) -> Material:
	var b := _est_burn(x)
	return _cab["wall0"] if b < 0.3 else (_cab["wall1"] if b < 0.62 else _cab["wall2"])

func _est_hole(lv: int, x: float, z: float) -> bool:
	for h: Array in EST_HOLES[lv]:
		if x > float(h[0]) and x < float(h[1]) and z > float(h[2]) and z < float(h[3]):
			return true
	return false

func _est_reach(lv: int, z: float) -> float:
	return _est_rows[lv][clampi(int(floor((z - EST_N) / EST_CELL)), 0, 9)]

# Whether a floor at (x, z) has a floor or the roof over it, or lies open to the sky.
func _est_covered(lv: int, x: float, z: float) -> bool:
	if lv >= 3:
		return false
	return x < _est_reach(lv + 1, z) and not _est_hole(lv + 1, x, z)

func _est_floormat(lv: int, x: float, z: float) -> Material:
	if lv == 3:
		return _cab["roof"]
	if not _est_covered(lv, x, z):
		return _cab["open_floor"]
	var b := _est_burn(x)
	return _cab["floor0"] if b < 0.35 else (_cab["floor1"] if b < 0.65 else _cab["floor2"])

func _est_box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO, collide := true) -> void:
	_box_at(size, _euler_xf(rot, pos), mat, collide)

# A floor (or the roof) in its cells, laid in runs along each row and broken
# where the fire broke it: its holes (charred joists still across the burnt
# ones) and its east edge, a slab's end hanging off it and joists out past it.
func _est_slab(lv: int) -> void:
	var top: float = EST_TOP[lv]
	var th := 0.6 if lv == 0 else (0.36 if lv == 3 else 0.3)
	for j in 10:
		var zc := EST_N + (float(j) + 0.5) * EST_CELL
		var reach: float = _est_rows[lv][j]
		var nx := int(round((reach - EST_W) / EST_CELL))
		var run0 := -1
		var run_mat: Material = null
		for i in nx + 1:
			var xc := EST_W + (float(i) + 0.5) * EST_CELL
			var solid := i < nx and not _est_hole(lv, xc, zc)
			var m: Material = _est_floormat(lv, xc, zc) if solid else null
			if run0 >= 0 and (not solid or m != run_mat):
				var xa := EST_W + float(run0) * EST_CELL
				var xb := EST_W + float(i) * EST_CELL
				_est_box(Vector3(xb - xa, th, EST_CELL), Vector3((xa + xb) * 0.5, top - th * 0.5, zc), run_mat)
				run0 = -1
			if solid and run0 < 0:
				run0 = i
				run_mat = m
		if lv == 0:
			continue
		if _est_rng.randf() < 0.55:
			var droop := _est_rng.randf_range(14.0, 34.0)
			_est_box(Vector3(_est_rng.randf_range(1.2, 2.2), th, EST_CELL * _est_rng.randf_range(0.5, 0.9)),
				Vector3(reach + 0.5, top - th * 0.5 - 0.3, zc + _est_rng.randf_range(-0.4, 0.4)), _cab["open_char"], Vector3(0, 0, -droop), false)
		for k in 2:
			_est_box(Vector3(_est_rng.randf_range(0.7, 2.4), 0.26, 0.14), Vector3(reach + 0.6, top - th - 0.13, zc - 0.7 + float(k) * 1.4),
				_cab["char"], Vector3(0, 0, -_est_rng.randf_range(0.0, 16.0)), false)
	var hs: Array = EST_HOLES[lv]
	for hi in range(EST_WELLS if lv < 3 else 0, hs.size()):
		var h: Array = hs[hi]
		for k in 2:
			var zj := lerpf(float(h[2]), float(h[3]), 0.3 + 0.4 * float(k))
			_est_box(Vector3(float(h[1]) - float(h[0]) + 0.4, 0.24, 0.14), Vector3((float(h[0]) + float(h[1])) * 0.5, top - th - 0.12, zj),
				_cab["char"], Vector3(0, 0, _est_rng.randf_range(-7.0, 7.0)), false)

# One storey of wall from a to b along x at z (along_z false) or along z at x,
# on the floor at y, h tall, opened for its windows and doors (gaps: [from, to,
# sill, head], in order along it). Where the fire was worst it stands in short
# lengths, each snapped off at its own height, some gone (_est_piece).
func _est_wall(along_z: bool, at: float, a: float, b: float, y: float, h: float, gaps: Array, thick := 0.3, mat: Material = null) -> void:
	var cur := a
	for g: Array in gaps:
		if float(g[0]) < cur or float(g[1]) > b:
			continue
		_est_piece(along_z, at, cur, g[0], y, 0.0, h, thick, mat)
		if float(g[2]) > 0.0:
			_est_piece(along_z, at, g[0], g[1], y, 0.0, g[2], thick, mat)
			if not along_z and absf(at) > 14.0:                    # (an outside sill: snow lies on it)
				_est_box(Vector3(float(g[1]) - float(g[0]), 0.05, thick + 0.06), Vector3((float(g[0]) + float(g[1])) * 0.5, y + float(g[2]) + 0.025, at), _mat_snow, Vector3.ZERO, false)
		if float(g[3]) < h:
			_est_piece(along_z, at, g[0], g[1], y, g[3], h, thick, mat)
		cur = g[1]
	_est_piece(along_z, at, cur, b, y, 0.0, h, thick, mat)

func _est_piece(along_z: bool, at: float, a: float, b: float, y: float, lo: float, hi: float, thick: float, mat: Material) -> void:
	if b - a < 0.05 or hi - lo < 0.05:
		return
	var n := 1
	if (at if along_z else (a + b) * 0.5) > -36.0 and b - a > 2.6:
		n = int(ceil((b - a) / 2.0))
	var cuts: Array[float] = [a]
	for k in range(1, n):
		cuts.append(lerpf(a, b, (float(k) + _est_rng.randf_range(-0.35, 0.35)) / float(n)))   # (uneven lengths: even, they read as battlements)
	cuts.append(b)
	for k in n:
		var s0: float = cuts[k]
		var s1: float = cuts[k + 1]
		var xk := at if along_z else (s0 + s1) * 0.5
		var bk := _est_burn(xk)
		var top := hi
		if bk > 0.62 and hi - lo > 0.9 and _est_rng.randf() < (bk - 0.5) * 1.5:
			if bk > 0.85 and _est_rng.randf() < 0.3:
				continue
			top = lo + (hi - lo) * _est_rng.randf_range(0.2, 0.85)
		var m: Material = mat if mat != null else _est_wallmat(xk)
		var c := (s0 + s1) * 0.5
		var cy := y + (lo + top) * 0.5
		if along_z:
			_est_box(Vector3(thick, top - lo, s1 - s0), Vector3(at, cy, c), m)
		else:
			_est_box(Vector3(s1 - s0, top - lo, thick), Vector3(c, cy, at), m)
		if top < hi - 0.05 and s1 - s0 > 0.5:
			# the break: a slanted shard on the stump, so its top is torn, not square
			var tilt := _est_rng.randf_range(22.0, 48.0) * (1.0 if _est_rng.randf() < 0.5 else -1.0)
			var sw := (s1 - s0) * _est_rng.randf_range(0.5, 0.9)
			if along_z:
				_est_box(Vector3(thick * 0.96, 0.7, sw), Vector3(at, y + top, c), m, Vector3(tilt, 0, 0), false)
			else:
				_est_box(Vector3(sw, 0.7, thick * 0.96), Vector3(c, y + top, at), m, Vector3(0, 0, tilt), false)

# The steel of a window: two mullions and a transom, rusted; gone where it burnt worst.
func _est_mullions(along_z: bool, at: float, a: float, b: float, y0: float, y1: float, n: int) -> void:
	if _est_burn(at if along_z else (a + b) * 0.5) > 0.6:
		return
	var steel: Material = _cab["steel"]
	for k in range(1, n + 1):
		var s := lerpf(a, b, float(k) / float(n + 1))
		var tilt := _est_rng.randf_range(-4.0, 4.0) if _est_rng.randf() < 0.25 else 0.0
		if along_z:
			_est_box(Vector3(0.07, y1 - y0, 0.07), Vector3(at, (y0 + y1) * 0.5, s), steel, Vector3(tilt, 0, 0), false)
		else:
			_est_box(Vector3(0.07, y1 - y0, 0.07), Vector3(s, (y0 + y1) * 0.5, at), steel, Vector3(0, 0, tilt), false)
	var ym := y0 + (y1 - y0) * 0.72
	if along_z:
		_est_box(Vector3(0.06, 0.06, b - a), Vector3(at, ym, (a + b) * 0.5), steel, Vector3.ZERO, false)
	else:
		_est_box(Vector3(b - a, 0.06, 0.06), Vector3((a + b) * 0.5, ym, at), steel, Vector3.ZERO, false)

# The shell: each storey's outer walls where its floor stands (the ground
# floor's on over the rubble, mostly down), mid-century fronts (ribbon windows
# to the south, a door under a canopy, glass doors onto the first floor's
# balcony, small windows north, a fieldstone end wall), the walls inside (a
# corridor down the middle, rooms either side), the roof's eaves, the chimneys.
func _est_shell() -> void:
	for f in 3:
		var y: float = EST_TOP[f]
		var rs: float = _est_rows[f][9] if f > 0 else EST_REACH[0]
		var rn: float = _est_rows[f][0] if f > 0 else EST_REACH[0]
		# south front
		var gs: Array = []
		var x0 := EST_W
		while x0 + 5.0 <= rs:
			var bay := int(round((x0 - EST_W) / 6.0))
			if f == 0 and bay == 4:
				gs.append([x0 + 1.5, x0 + 4.5, 0.0, 3.4])                  # the front door
			elif f == 1 and bay >= 1 and bay <= 3:
				gs.append([x0 + 1.4, x0 + 4.6, 0.0, 3.3])                  # glass doors onto the balcony
			else:
				gs.append([x0 + 1.0, x0 + 5.0, 1.0, 3.3])                  # a ribbon window
				_est_mullions(false, EST_S - 0.15, x0 + 1.0, x0 + 5.0, y + 1.0, y + 3.3, 2)
			x0 += 6.0
		_est_wall(false, EST_S - 0.15, EST_W, rs, y, 4.2, gs)
		# north front
		var gn: Array = []
		x0 = EST_W
		while x0 + 4.4 <= rn:
			var bay := int(round((x0 - EST_W) / 6.0))
			if f == 0 and bay == 2:
				gn.append([x0 + 2.0, x0 + 4.4, 0.0, 3.4])                  # the back door
			else:
				gn.append([x0 + 2.0, x0 + 4.0, 1.2, 3.0])
				_est_mullions(false, EST_N + 0.15, x0 + 2.0, x0 + 4.0, y + 1.2, y + 3.0, 1)
			x0 += 6.0
		_est_wall(false, EST_N + 0.15, EST_W, rn, y, 4.2, gn)
		# the west end: fieldstone, a slit window either side of the chimney
		_est_wall(true, EST_W + 0.2, EST_N, EST_S, y, 4.2, [[-12.0, -10.6, 1.2, 3.0], [10.6, 12.0, 1.2, 3.0]], 0.4, _cab["stone"])
		# inside: the corridor's walls, doors into the rooms either side
		var ri: float = -24.0 if f == 0 else float(EST_REACH[f]) - 3.0
		for side in [-1.0, 1.0]:
			var gaps: Array = []
			for c: float in [-60.0, -48.0, -36.0, -27.0]:
				if f == 0 and side > 0.0 and c == -36.0:
					gaps.append([-41.0, -31.0, 0.0, 3.4])                  # the living room: open to the hall
				elif c + 1.2 < ri:
					gaps.append([c - 1.2, c + 1.2, 0.0, 3.2])
			_est_wall(false, side * 4.0, EST_W + 0.4, ri, y, 4.2, gaps, 0.2)
		# and the cross walls between the rooms, a door through each
		for cx: float in [-54.0, -42.0, -30.0]:
			if cx >= ri:
				continue
			_est_wall(true, cx, EST_N + 0.3, -4.0, y, 4.2, [[-10.6, -8.4, 0.0, 3.2]], 0.2)
			var gsouth: Array = [[6.0, 12.0, 0.0, 3.4]] if (f == 0 and cx == -42.0) else [[8.4, 10.6, 0.0, 3.2]]
			var s0 := 4.0
			if f == 1 and cx == -30.0:
				# the second floor's slab came down through this one (_est_ramp, z 3.3
				# to 8.7): it stood across the slab, and stopped you halfway up it
				s0 = 9.0
				gsouth = []
			_est_wall(true, cx, s0, EST_S - 0.3, y, 4.2, gsouth, 0.2)
	# the ground floor's east end, where the wall stood (stubs, the burn has it)
	_est_wall(true, EST_REACH[0] - 0.2, EST_N, EST_S, EST_TOP[0], 4.2, [], 0.3)
	# the roof's deep eaves over the west end, a charred fascia round them
	var rr := float(EST_REACH[3])
	var ew := rr - EST_W + 1.8
	var ex := (EST_W - 1.8 + rr) * 0.5
	_est_box(Vector3(ew, 0.24, 1.8), Vector3(ex, 12.78, EST_S + 0.9), _cab["roof"], Vector3.ZERO, false)
	_est_box(Vector3(ew, 0.24, 1.6), Vector3(ex, 12.78, EST_N - 0.8), _cab["roof"], Vector3.ZERO, false)
	_est_box(Vector3(1.8, 0.24, EST_S - EST_N), Vector3(EST_W - 0.9, 12.78, 0.0), _cab["roof"], Vector3.ZERO, false)
	_est_box(Vector3(ew, 0.3, 0.1), Vector3(ex, 12.72, EST_S + 1.8), _cab["char"], Vector3.ZERO, false)
	_est_box(Vector3(ew, 0.3, 0.1), Vector3(ex, 12.72, EST_N - 1.6), _cab["char"], Vector3.ZERO, false)
	_est_box(Vector3(0.1, 0.3, EST_S - EST_N + 3.4), Vector3(EST_W - 1.8, 12.72, 0.1), _cab["char"], Vector3.ZERO, false)
	# the west chimney up the outside of the end wall, the hearth in it on the two lower floors
	_est_box(Vector3(1.8, 14.6, 3.4), Vector3(EST_W - 0.9, 7.3, 4.0), _cab["stone"])
	_est_box(Vector3(2.0, 0.35, 3.6), Vector3(EST_W - 0.9, 14.75, 4.0), _cab["roof"], Vector3.ZERO, false)
	for f in 2:
		var y: float = EST_TOP[f]
		_est_box(Vector3(0.9, 3.1, 3.4), Vector3(EST_W + 0.85, y + 1.55, 4.0), _cab["soot_stone"])
		_est_box(Vector3(0.3, 1.1, 1.6), Vector3(EST_W + 1.16, y + 0.55, 4.0), _cab["dark"], Vector3.ZERO, false)
		_est_box(Vector3(1.4, 0.16, 3.8), Vector3(EST_W + 1.0, y + 1.5, 4.0), _cab["char"], Vector3.ZERO, false)
	# the balcony along the first floor's south front, its rail rusted through in a place
	_est_box(Vector3(18.0, 0.3, 2.6), Vector3(-51.0, 4.35, EST_S + 1.3), _cab["open_floor"])
	_est_rail(Vector3(-60.0, 4.5, EST_S + 2.5), Vector3(-50.5, 4.5, EST_S + 2.5))
	_est_rail(Vector3(-48.5, 4.5, EST_S + 2.5), Vector3(-42.0, 4.5, EST_S + 2.5))
	_est_rail(Vector3(-60.0, 4.5, EST_S), Vector3(-60.0, 4.5, EST_S + 2.5))
	_est_rail(Vector3(-42.0, 4.5, EST_S), Vector3(-42.0, 4.5, EST_S + 2.5))
	_est_box(Vector3(2.0, 0.06, 0.06), Vector3(-49.5, 4.9, EST_S + 2.9), _cab["steel"], Vector3(0, 30, 40), false)   # the rail that went
	# the canopy over the front door, on two steel posts
	_est_box(Vector3(7.0, 0.22, 6.2), Vector3(-39.0, 3.95, EST_S + 3.1), _cab["roof"], Vector3.ZERO, false)
	_est_box(Vector3(7.0, 0.3, 0.1), Vector3(-39.0, 3.9, EST_S + 6.2), _cab["char"], Vector3.ZERO, false)
	for px: float in [-42.0, -36.0]:
		_cyl_at(0.08, 0.08, 3.85, Transform3D(Basis.IDENTITY, Vector3(px, 1.92, EST_S + 5.8)), _cab["steel"], true, 8)
	# the chimney that stands in the rubble: the room it warmed is gone round it
	_est_box(Vector3(2.4, 11.0, 2.4), Vector3(-17.0, 5.8, -12.0), _cab["soot_stone"])
	_est_box(Vector3(2.6, 0.3, 2.6), Vector3(-17.0, 11.45, -12.0), _cab["rubble"], Vector3(0, 0, 4), false)
	_est_box(Vector3(0.3, 1.0, 1.3), Vector3(-15.78, 0.85, -12.0), _cab["dark"], Vector3.ZERO, false)

# A rail on a floor from a to b: posts and a top bar, rusted, and solid to the hip.
func _est_rail(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var len := d.length()
	var yaw := atan2(d.x, d.z)
	var mid := (a + b) * 0.5
	_box_at(Vector3(0.06, 0.06, len), Transform3D(Basis(Vector3.UP, yaw), mid + Vector3(0.0, 1.0, 0.0)), _cab["steel"], false)
	_fk.collide_box(Vector3(0.1, 1.05, len), Transform3D(Basis(Vector3.UP, yaw), mid + Vector3(0.0, 0.52, 0.0)))
	var n := maxi(1, int(ceil(len / 1.2)))
	for k in n + 1:
		_box_at(Vector3(0.05, 1.0, 0.05), Transform3D(Basis.IDENTITY, a.lerp(b, float(k) / float(n)) + Vector3(0.0, 0.5, 0.0)), _cab["steel"], false)

# A floor's slab fallen in, its far end resting on the floor below, the near
# still up at the edge it broke from: the way up from the rubble. The floor it
# was is heaped under it (nothing walks in under the low end of it).
func _est_ramp(foot: Vector3, top: Vector3, width: float) -> void:
	flights.append([foot, top, width, "est_ramp"])
	var d := top - foot
	var horiz := Vector2(d.x, d.z).length()
	var rot := Vector3(rad_to_deg(-atan2(d.y, horiz)), rad_to_deg(atan2(d.x, d.z)), 0.0)
	_est_box(Vector3(width, 0.32, d.length() + 0.4), foot + d * 0.5 - Vector3(0.0, 0.16, 0.0), _cab["open_floor"], rot)
	_stair_base(foot, top, width - 0.3, _cab["wall2"])
	var b := Basis.from_euler(rot * (PI / 180.0))
	for k in 3:
		var s := (float(k) - 1.0) * width * 0.3
		_est_box(Vector3(0.08, 0.08, _est_rng.randf_range(0.6, 1.4)), top + b * Vector3(s, -0.1, 0.5), _cab["steel"],
			rot + Vector3(_est_rng.randf_range(10.0, 40.0), _est_rng.randf_range(-20.0, 20.0), 0.0), false)   # rebar

# The stairs up the corridor, each on solid fill, and rails round their wells.
func _est_stairs() -> void:
	_stair(Vector3(-39.6, 0.3, -1.5), Vector3(-51.0, 4.5, -1.5), 2.8, _cab["floor1"], _cab["steel"])
	_stair_base(Vector3(-39.6, 0.3, -1.5), Vector3(-51.0, 4.5, -1.5), 2.8, _cab["wall1"])
	_stair(Vector3(-50.6, 4.5, 1.5), Vector3(-63.0, 8.7, 1.5), 2.8, _cab["floor0"], _cab["steel"])
	_stair_base(Vector3(-50.6, 4.5, 1.5), Vector3(-63.0, 8.7, 1.5), 2.8, _cab["wall0"])
	_est_rail(Vector3(-51.0, 4.5, 0.06), Vector3(-39.0, 4.5, 0.06))
	_est_rail(Vector3(-51.0, 4.5, -3.06), Vector3(-39.0, 4.5, -3.06))
	_est_rail(Vector3(-38.94, 4.5, -3.0), Vector3(-38.94, 4.5, 0.0))
	_est_rail(Vector3(-63.0, 8.7, -0.06), Vector3(-51.0, 8.7, -0.06))
	_est_rail(Vector3(-63.0, 8.7, 3.06), Vector3(-51.0, 8.7, 3.06))
	_est_rail(Vector3(-50.94, 8.7, 0.0), Vector3(-50.94, 8.7, 3.0))
	# the slabs fallen in at the east end: the first floor's onto the ground, the second's onto the first
	_est_ramp(Vector3(-10.5, 0.3, -6.0), Vector3(-24.0, 4.5, -6.0), 5.6)
	_est_ramp(Vector3(-26.0, 4.5, 6.0), Vector3(-36.0, 8.7, 6.0), 5.4)


# What is left in the rooms, ten and twenty years on: iron bed frames, a tub,
# the kitchen's counters, the dining table, a burnt piano, sofas down to their
# frames, shelves fallen with their books, a desk, trunks in the store; the
# garrison's fires where they camp in it; plaster and charred boards over every
# floor, more of them the worse it burnt; snow come in wherever the sky has.
func _est_rooms() -> void:
	var g0: float = EST_TOP[0]
	var g1: float = EST_TOP[1]
	var g2: float = EST_TOP[2]
	# ground floor
	_est_block(Vector3(10.0, 0.92, 0.7), Vector3(-60.0, g0, -14.1), "wall1", "char")          # the kitchen's counters
	_est_block(Vector3(4.0, 0.92, 1.2), Vector3(-60.0, g0, -8.5), "wall1", "char")            # ...its island
	_est_box(Vector3(0.8, 1.75, 0.75), Vector3(-55.2, g0 + 0.87, -13.9), _cab["steel"], Vector3(0, 0, 3))   # the icebox, rusted
	_est_table(Vector3(-48.0, g0, -9.5), 0.1)
	_est_sputnik(Vector3(-46.6, g0, -7.6))
	_est_shelves(Vector3(-41.7, g0, -10.0), PI * 0.5, false)
	_est_shelves(Vector3(-34.0, g0, -13.8), 0.0, true)
	_est_sofa(Vector3(-60.0, g0, 8.0), PI * 0.5)
	_est_sofa(Vector3(-56.0, g0, 12.0), PI)
	_est_piano(Vector3(-48.0, g0, 10.0), 0.4)
	_est_block(Vector3(8.0, 0.7, 0.9), Vector3(-37.0, g0, 12.6), "char", "char")              # the living room's long built-in seat
	_brazier(Vector3(-35.5, g0, 8.5), 1.1)                                                     # the garrison's fire, in the hearth's place
	_est_sputnik(Vector3(-37.0, g0, 6.0))
	# first floor
	_est_bed(Vector3(-60.0, g1, -10.5), 0.0)
	_est_tub(Vector3(-48.0, g1, -12.6), PI * 0.5)
	_est_bed(Vector3(-38.0, g1, -12.0), 0.3)
	_est_bed(Vector3(-60.0, g1, 10.5), PI)
	_est_sofa(Vector3(-48.5, g1, 8.0), 0.0)
	_est_sofa(Vector3(-46.0, g1, 11.5), -0.6)
	_brazier(Vector3(-58.0, g1, -1.8), 0.9)
	# second floor, under what is left of the roof
	_est_shelves(Vector3(-65.4, g2, -9.0), PI * 0.5, false)
	_est_shelves(Vector3(-54.6, g2, -9.5), -PI * 0.5, false)
	_est_block(Vector3(1.8, 0.78, 0.9), Vector3(-60.0, g2, -7.0), "char", "char")             # a desk
	for k in 4:
		_est_block(Vector3(1.0, 0.7, 0.6), Vector3(-50.5 + float(k) * 1.3, g2, -13.8 + float(k % 2) * 0.9), "char", "steel")   # trunks in the store
	_est_bed(Vector3(-48.0, g2, 10.5), PI)
	_est_block(Vector3(1.6, 0.9, 0.9), Vector3(-60.0, g2, 11.5), "char", "char")              # a drafting table
	# the litter on every floor, by how hard it burnt (more and blacker to the east)
	for f in 3:
		var y: float = EST_TOP[f]
		var to: float = -24.0 if f == 0 else float(EST_REACH[f])
		var x := EST_W + 1.0
		while x < to:
			var n := 2 + int(_est_burn(x) * 7.0)
			for k in n:
				var p := Vector3(x + _est_rng.randf_range(0.0, 3.0), y, _est_rng.randf_range(EST_N + 0.6, EST_S - 0.6))
				if _est_hole(f, p.x, p.z) or p.x > _est_reach(f, p.z) - 0.4:
					continue
				var mat: Material = _cab["char"] if _est_rng.randf() < 0.35 + _est_burn(x) * 0.5 else _est_wallmat(p.x)
				var s := Vector3(_est_rng.randf_range(0.15, 0.9), _est_rng.randf_range(0.04, 0.14), _est_rng.randf_range(0.1, 0.6))
				_est_box(s, p + Vector3(0.0, s.y * 0.5, 0.0), mat, Vector3(_est_rng.randf_range(-8, 8), _est_rng.randf() * 360.0, 0), false)
			x += 3.0
	# snow come in under the holes and over the open floors
	for q: Vector3 in [Vector3(-34.5, g0, -9.0), Vector3(-28.5, g0, 12.0), Vector3(-40.5, g1, -6.0), Vector3(-30.0, g1, 0.0),
			Vector3(-27.0, g1, -12.0), Vector3(-40.0, g2, 12.0), Vector3(-48.0, g2, 6.0)]:
		_est_snow(q, Vector3(_est_rng.randf_range(2.0, 3.4), _est_rng.randf_range(0.3, 0.55), _est_rng.randf_range(1.6, 2.6)))

# A low solid block standing on the floor at p (a counter, a seat, a desk), its
# top in another material.
func _est_block(size: Vector3, p: Vector3, body: String, top: String) -> void:
	_est_box(Vector3(size.x, size.y - 0.06, size.z), p + Vector3(0.0, (size.y - 0.06) * 0.5, 0.0), _cab[body])
	_est_box(Vector3(size.x + 0.06, 0.06, size.z + 0.06), p + Vector3(0.0, size.y - 0.03, 0.0), _cab[top], Vector3.ZERO, false)

# Snow drifted in over a floor: a flat soft heap, nothing to climb.
func _est_snow(p: Vector3, size: Vector3) -> void:
	var mound := FortKit.rock(int(p.x * 13.0 + p.z * 7.0) & 1023, Vector3.ONE).surface_get_arrays(0)
	_fk.arrays(mound, Transform3D(Basis(Vector3.UP, _est_rng.randf() * TAU).scaled(size), p + Vector3(0.0, size.y * 0.12, 0.0)), _mat_snow, false)

func _est_bed(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var steel: Material = _cab["steel"]
	for e: float in [-1.0, 1.0]:
		var hh := 1.0 if e < 0.0 else 0.65
		for s: float in [-1.0, 1.0]:
			_box_at(Vector3(0.05, hh, 0.05), Transform3D(b, p + b * Vector3(s * 0.72, hh * 0.5, e * 1.02)), steel, false)
		_box_at(Vector3(1.44, 0.05, 0.05), Transform3D(b, p + b * Vector3(0.0, hh - 0.03, e * 1.02)), steel, false)
		_box_at(Vector3(1.44, 0.04, 0.04), Transform3D(b, p + b * Vector3(0.0, hh * 0.55, e * 1.02)), steel, false)
	for s: float in [-1.0, 1.0]:
		_box_at(Vector3(0.05, 0.08, 2.04), Transform3D(b, p + b * Vector3(s * 0.72, 0.4, 0.0)), steel, false)
	_box_at(Vector3(1.38, 0.03, 1.96), Transform3D(b * Basis(Vector3.RIGHT, 0.05), p + b * Vector3(0.0, 0.3, 0.0)), _cab["dark"], false)   # the springs, sagging
	_fk.collide_box(Vector3(1.5, 0.7, 2.1), Transform3D(b, p + Vector3(0.0, 0.35, 0.0)))

func _est_tub(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_box_at(Vector3(0.82, 0.56, 1.72), Transform3D(b, p + Vector3(0.0, 0.36, 0.0)), _cab["concrete"], true)
	_box_at(Vector3(0.62, 0.05, 1.5), Transform3D(b, p + Vector3(0.0, 0.62, 0.0)), _cab["dark"], false)
	for s: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			_box_at(Vector3(0.1, 0.1, 0.1), Transform3D(b, p + b * Vector3(s * 0.32, 0.05, e * 0.7)), _cab["steel"], false)

func _est_table(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_box_at(Vector3(1.1, 0.07, 2.6), Transform3D(b * Basis(Vector3.FORWARD, 0.06), p + Vector3(0.0, 0.74, 0.0)), _cab["char"], true)
	for s: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			_box_at(Vector3(0.07, 0.72, 0.07), Transform3D(b, p + b * Vector3(s * 0.45, 0.36, e * 1.1)), _cab["char"], false)
	for k in 5:
		var q := p + b * Vector3(_est_rng.randf_range(-1.4, 1.4), 0.0, _est_rng.randf_range(-1.8, 1.8))
		var lay := _est_rng.randf() < 0.5
		_box_at(Vector3(0.5, 0.06, 0.5), Transform3D(Basis(Vector3.UP, _est_rng.randf() * TAU) * Basis(Vector3.RIGHT, 1.3 if lay else 0.0),
			q + Vector3(0.0, 0.25 if lay else 0.45, 0.0)), _cab["char"], false)          # a chair's seat, or what is left of it

# A sputnik light fallen from its ceiling: a ball, its rods bent.
func _est_sputnik(p: Vector3) -> void:
	_cyl_at(0.16, 0.16, 0.3, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.16, 0.0)), _cab["steel"], false, 10)
	for k in 9:
		var d := Vector3(_est_rng.randf_range(-1, 1), _est_rng.randf_range(-0.2, 0.9), _est_rng.randf_range(-1, 1)).normalized()
		_box_at(Vector3(0.03, 0.7, 0.03), Transform3D(_basis_along(d), p + Vector3(0.0, 0.18, 0.0) + d * 0.38), _cab["steel"], false)

func _est_shelves(p: Vector3, yaw: float, fallen: bool) -> void:
	var b := Basis(Vector3.UP, yaw)
	if fallen:
		b = b * Basis(Vector3.RIGHT, -1.25)
		_box_at(Vector3(2.4, 2.2, 0.42), Transform3D(b, p + Vector3(0.0, 0.55, 0.0)), _cab["char"], true)
	else:
		_box_at(Vector3(2.4, 2.4, 0.42), Transform3D(b, p + Vector3(0.0, 1.2, 0.0)), _cab["char"], true)
	for k in 10:
		var q := p + Basis(Vector3.UP, yaw) * Vector3(_est_rng.randf_range(-1.6, 1.6), 0.0, _est_rng.randf_range(0.4, 1.8))
		_box_at(Vector3(0.22, 0.05, 0.3), Transform3D(Basis(Vector3.UP, _est_rng.randf() * TAU), q + Vector3(0.0, 0.03, 0.0)), _cab["dark"], false)   # the books

func _est_sofa(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_box_at(Vector3(2.3, 0.42, 0.9), Transform3D(b, p + Vector3(0.0, 0.3, 0.0)), _cab["char"], true)
	_box_at(Vector3(2.3, 0.5, 0.16), Transform3D(b, p + b * Vector3(0.0, 0.6, 0.38)), _cab["char"], false)
	for s: float in [-1.0, 1.0]:
		_box_at(Vector3(0.14, 0.32, 0.86), Transform3D(b, p + b * Vector3(s * 1.08, 0.58, 0.0)), _cab["char"], false)
	for k in 4:
		_box_at(Vector3(0.04, 0.12, 0.04), Transform3D(b, p + b * Vector3(-0.9 + float(k) * 0.6, 0.04, 0.0)), _cab["steel"], false)   # its springs

# A grand piano, burnt: the case on its legs, the lid gone, the harp's iron
# frame showing black inside; you can crouch behind it.
func _est_piano(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_box_at(Vector3(1.5, 0.34, 1.9), Transform3D(b, p + Vector3(0.0, 0.85, 0.0)), _cab["char"], false)
	_box_at(Vector3(1.0, 0.34, 0.6), Transform3D(b * Basis(Vector3.UP, 0.5), p + b * Vector3(0.25, 0.85, -1.05)), _cab["char"], false)
	_box_at(Vector3(1.3, 0.05, 1.7), Transform3D(b, p + Vector3(0.0, 1.0, 0.0)), _cab["dark"], false)
	for q: Vector3 in [Vector3(-0.6, 0.0, 0.8), Vector3(0.6, 0.0, 0.8), Vector3(0.2, 0.0, -1.1)]:
		_box_at(Vector3(0.12, 0.7, 0.12), Transform3D(b, p + b * q + Vector3(0.0, 0.35, 0.0)), _cab["char"], false)
	_fk.collide_box(Vector3(1.5, 1.05, 2.2), Transform3D(b, p + Vector3(0.0, 0.52, 0.0)))

# The rubble where the east third of the house came down: heaps of it on the
# ground floor's slab, charred beams across them, a steel beam twisted by the
# heat, wall stubs (the shell's), snow in drifts and saplings come up through it
# all since. Kept clear: the fallen slab's lane up to the first floor
# (_est_stairs) and the corridor's mouth into the house.
func _est_rubble() -> void:
	var y: float = EST_TOP[0]
	var heaps := [[Vector2(-20.5, 4.5), 5.0, 1.6], [Vector2(-12.0, 9.5), 6.0, 1.9], [Vector2(-9.0, -12.0), 4.6, 1.4],
		[Vector2(-22.5, 11.5), 4.0, 1.2], [Vector2(-14.5, 1.2), 3.4, 1.0], [Vector2(-7.5, 3.0), 3.0, 0.9],
		[Vector2(-27.0, -12.6), 3.0, 1.1], [Vector2(-20.0, -12.6), 2.6, 0.8]]
	for k in heaps.size():
		var hp: Array = heaps[k]
		var c: Vector2 = hp[0]
		var w: float = hp[1]
		var h: float = hp[2]
		var yaw := _est_rng.randf() * TAU
		_fk.arrays(FortKit.rock(930 + k, Vector3.ONE).surface_get_arrays(0),
			Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(w, h, w * 0.8)), Vector3(c.x, y + h * 0.3, c.y)), _cab["rubble"])
		_fk.collide_box(Vector3(w * 0.66, h * 0.72, w * 0.5), Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, y + h * 0.36, c.y)))
		for b in 2:                                                    # charred beams across it
			var a := Vector3(c.x + _est_rng.randf_range(-w, w) * 0.4, y + h * 0.7, c.y + _est_rng.randf_range(-w, w) * 0.3)
			var d := Vector3(_est_rng.randf_range(-1, 1), -_est_rng.randf_range(0.15, 0.5), _est_rng.randf_range(-1, 1)).normalized()
			var ln := _est_rng.randf_range(3.0, 6.0)
			_box_at(Vector3(0.24, ln, 0.3), Transform3D(_basis_along(d), a + d * ln * 0.3), _cab["char"], false)
	# a steel beam the heat bent, in two lengths
	var s0 := Vector3(-15.5, y + 0.4, 6.5)
	_box_at(Vector3(0.3, 5.0, 0.18), Transform3D(_basis_along(Vector3(1.0, 0.25, 0.3).normalized()), s0), _cab["open_rust"], false)
	_box_at(Vector3(0.3, 4.0, 0.18), Transform3D(_basis_along(Vector3(0.4, 0.9, -0.2).normalized()), s0 + Vector3(2.0, 1.6, 0.6)), _cab["open_rust"], false)
	# drifts
	for q: Vector2 in [Vector2(-17.5, 13.0), Vector2(-9.5, -5.5), Vector2(-25.0, -1.0), Vector2(-11.5, 13.5)]:
		_snow_drift(Vector3(q.x, y, q.y), Vector3(_est_rng.randf_range(2.6, 4.0), _est_rng.randf_range(0.5, 0.8), _est_rng.randf_range(1.8, 2.8)), _est_rng.randf() * TAU, 900 + int(q.x * 3.0))
	# the saplings, come up through the rubble and the burnt rooms in the years since
	var trees: Array = []
	for q: Vector2 in [Vector2(-18.0, 8.0), Vector2(-10.0, -1.5), Vector2(-23.0, -9.0), Vector2(-7.5, 11.0), Vector2(-13.0, -13.5),
			Vector2(-21.0, 13.5), Vector2(-27.5, 5.0), Vector2(-29.0, -10.5), Vector2(-5.5, -8.5), Vector2(-16.0, 14.0)]:
		trees.append([Vector3(q.x, y - 0.2, q.y), _est_rng.randf_range(0.55, 1.15)])
	for q: Vector2 in [Vector2(-31.0, 1.0), Vector2(-33.5, -9.0)]:                    # (up through the first floor's open boards)
		trees.append([Vector3(q.x, EST_TOP[1] - 0.2, q.y), _est_rng.randf_range(0.4, 0.7)])
	_est_saplings(trees)

# Young pines, each [where it stands, its size]: one MultiMesh.
func _est_saplings(trees: Array) -> void:
	if _est_sapling == null:
		_est_sapling = FortKit.pine(870, 5.0, _cab["bark"], _snowy("pine", Color(0.05, 0.12, 0.09), Color(0.11, 0.19, 0.14), 0.62, 0.9))
	var mm := MultiMesh.new()
	Build.props(mm, {transform_format = MultiMesh.TRANSFORM_3D, mesh = _est_sapling, instance_count = trees.size()})
	for i in trees.size():
		var s: float = trees[i][1]
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _est_rng.randf() * TAU).scaled(Vector3(s, s, s)), trees[i][0]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)

# The grounds: the forecourt before the front, its low terrace wall and a car
# burnt out where it stood; the pool terrace, the pool sunk in it empty and
# drifted; behind the house the garden gone to the wood, a pergola's posts and
# its beams down, the garden wall in lengths; saplings and dead trees in it all.
func _est_grounds() -> void:
	for seg: Array in [[-66.0, -58.0], [-56.0, -43.0], [-35.0, -27.0]]:
		_est_box(Vector3(float(seg[1]) - float(seg[0]), 0.9, 0.45), Vector3((float(seg[0]) + float(seg[1])) * 0.5, 0.45, 19.2), _cab["soot_stone"])
	_est_car(Vector3(-30.0, 0.0, 27.5), 0.42)
	_brazier(Vector3(-17.0, 0.0, 25.0), 1.1)
	# the pool terrace: a deck 1.5 m up round a pool sunk to the ground
	var pd := 1.5
	_est_box(Vector3(20.0, pd, 4.0), Vector3(-54.0, pd * 0.5, 27.0), _cab["concrete"])
	_est_box(Vector3(20.0, pd, 4.0), Vector3(-54.0, pd * 0.5, 43.0), _cab["concrete"])
	_est_box(Vector3(4.0, pd, 12.0), Vector3(-62.0, pd * 0.5, 35.0), _cab["concrete"])
	_est_box(Vector3(4.0, pd, 12.0), Vector3(-46.0, pd * 0.5, 35.0), _cab["concrete"])
	_est_box(Vector3(12.0, 0.1, 12.0), Vector3(-54.0, 0.05, 35.0), _cab["open_floor"])
	for e: Array in [[Vector3(12.4, 0.12, 0.4), Vector3(-54.0, pd + 0.06, 29.0)], [Vector3(12.4, 0.12, 0.4), Vector3(-54.0, pd + 0.06, 41.0)],
			[Vector3(0.4, 0.12, 12.0), Vector3(-60.0, pd + 0.06, 35.0)], [Vector3(0.4, 0.12, 12.0), Vector3(-48.0, pd + 0.06, 35.0)]]:
		_est_box(e[0], e[1], _cab["roof"], Vector3.ZERO, false)       # its coping, snow on it
	_stair(Vector3(-39.4, 0.0, 35.0), Vector3(-44.0, pd, 35.0), 3.0, _cab["concrete"], _cab["steel"])
	_stair(Vector3(-51.6, 0.1, 35.0), Vector3(-48.0, pd, 35.0), 2.6, _cab["concrete"], _cab["steel"])
	_est_box(Vector3(0.6, 0.12, 2.4), Vector3(-58.8, pd + 0.3, 38.5), _cab["open_char"], Vector3(0, 0, -4), false)   # the board, burnt to a stub
	_snow_drift(Vector3(-57.5, 0.1, 31.5), Vector3(3.2, 0.8, 2.4), 0.4, 880)
	_snow_drift(Vector3(-52.0, 0.1, 39.0), Vector3(2.4, 0.6, 2.0), 1.7, 881)
	# behind the house: the pergola, the garden wall, gone to the wood
	for k in 4:
		for zz: float in [-22.0, -27.0]:
			var x := -52.0 + float(k) * 6.0
			_est_box(Vector3(0.22, 3.3, 0.22), Vector3(x, 1.65, zz), _cab["char"])
	_est_box(Vector3(18.6, 0.2, 0.26), Vector3(-43.0, 3.4, -22.0), _cab["open_char"], Vector3.ZERO, false)
	_est_box(Vector3(0.24, 0.2, 5.6), Vector3(-52.0, 3.4, -24.5), _cab["open_char"], Vector3.ZERO, false)
	_est_box(Vector3(0.24, 0.2, 5.6), Vector3(-46.0, 1.8, -24.5), _cab["open_char"], Vector3(36, 0, 0), false)
	_est_box(Vector3(9.0, 0.2, 0.26), Vector3(-37.5, 1.6, -27.0), _cab["open_char"], Vector3(0, 0, 21), false)
	for seg: Array in [[-66.0, -59.0], [-55.0, -44.0], [-40.0, -31.0], [-27.0, -20.0]]:
		var h := _est_rng.randf_range(0.8, 1.6)
		_est_box(Vector3(float(seg[1]) - float(seg[0]), h, 0.5), Vector3((float(seg[0]) + float(seg[1])) * 0.5, h * 0.5, -40.0), _cab["soot_stone"])
	var trees: Array = []
	for k in 26:
		var q := Vector2(_est_rng.randf_range(-72.0, -6.0), _est_rng.randf_range(-44.0, 48.0))
		if q.x > -68.5 and q.x < -3.5 and q.y > -17.5 and q.y < 21.0:
			continue                                                     # (not in the house, nor under its walls)
		if q.x > -65.0 and q.x < -37.0 and q.y > 23.0 and q.y < 46.0:
			continue                                                     # (nor on the pool terrace)
		if q.distance_to(Vector2(-30.0, 27.5)) < 4.5 or q.distance_to(Vector2(-24.0, 34.0)) < 7.0 or q.distance_to(Vector2(-16.0, 40.0)) < 7.0:
			continue                                                     # (nor on the car, the pod's ground)
		trees.append([Vector3(q.x, _snow_h(q.x, q.y) - 0.2, q.y), _est_rng.randf_range(0.5, 1.2)])
	_est_saplings(trees)
	var bark: Material = _cab["bark"]
	for q: Vector2 in [Vector2(-70.0, -26.0), Vector2(-8.0, -30.0), Vector2(-70.0, 30.0), Vector2(-2.0, 30.0)]:
		var at := Vector3(q.x, _snow_h(q.x, q.y) - 0.1, q.y)
		var sn := MeshInstance3D.new()
		sn.mesh = MireKit.snag(960 + int(q.x), _est_rng.randf_range(6.0, 8.5), bark)
		sn.transform = Transform3D(Basis(Vector3.UP, _est_rng.randf() * TAU), at)
		add_child(sn)
		_fk.collide_cyl(0.3, 5.0, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 2.5, 0.0)))

# A car burnt out in the drive where it stood the night of the fire: a long low
# sixties saloon, rust through the paint, the glass gone, down on its rims.
func _est_car(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_box_at(Vector3(1.95, 0.6, 5.3), Transform3D(b, p + Vector3(0.0, 0.56, 0.0)), _cab["open_rust"], true)
	_box_at(Vector3(1.75, 0.08, 2.4), Transform3D(b, p + b * Vector3(0.0, 1.3, 0.25)), _cab["open_rust"], false)            # the roof
	for s: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			_box_at(Vector3(0.07, 0.46, 0.07), Transform3D(b * Basis(Vector3.RIGHT, e * 0.35), p + b * Vector3(s * 0.84, 1.06, 0.25 + e * 1.12)), _cab["open_rust"], false)   # the pillars
	_box_at(Vector3(1.72, 0.16, 2.3), Transform3D(b, p + b * Vector3(0.0, 0.93, 0.25)), _cab["dark"], false)                # inside, burnt out
	for s: float in [-1.0, 1.0]:
		_box_at(Vector3(0.3, 0.16, 0.9), Transform3D(b, p + b * Vector3(s * 0.82, 0.92, 2.3)), _cab["open_rust"], false)    # the fins
		for e: float in [-1.0, 1.0]:
			_cyl_at(0.3, 0.3, 0.16, Transform3D(b * Basis(Vector3.BACK, PI * 0.5), p + b * Vector3(s * 0.9, 0.26, e * 1.7)), _cab["dark"], false, 10)
	for e: float in [-1.0, 1.0]:
		_box_at(Vector3(2.0, 0.12, 0.1), Transform3D(b, p + b * Vector3(0.0, 0.42, e * 2.68)), _cab["steel"], false)          # the bumpers

# Faint aurora curtains high over the treeline (soft emissive quads).
func _aurora() -> void:
	var cols := [Color(0.2, 0.95, 0.55), Color(0.55, 0.3, 0.95), Color(0.3, 0.85, 0.75)]
	var curtains := []
	for k in 3:
		curtains.append(Tex.aurora(700 + k * 37, cols[k]))
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.4
		var mat := StandardMaterial3D.new()
		Build.props(mat, {
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED,
			transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, albedo_texture = curtains[i % 3],
			albedo_color = Color(1.0, 1.0, 1.0, 0.75),
			blend_mode = BaseMaterial3D.BLEND_MODE_ADD,   # light added to the sky, not a pane over it
			cull_mode = BaseMaterial3D.CULL_DISABLED,
		})
		var m := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(90.0, 50.0)
		qm.material = mat
		Build.props(m, {
			mesh = qm, position = Vector3(cos(a) * 150.0, 64.0, sin(a) * 150.0),
			rotation = Vector3(deg_to_rad(-12.0), a + PI * 0.5, deg_to_rad(_rng.randf_range(-8.0, 8.0))),
		})
		m.add_to_group("aurora")           # (the storm dims it, and at SNOWSTORM puts it out: weather.gd)
		add_child(m)

# ---- the lie of the land (since 2026-11-03) ----
# The ground is never quite flat and does not end at a wall: the snow rolls a
# little underfoot, rises into wooded hills at the walls, and beyond them the
# country climbs into snow mountains. It is kept dead flat under the estate
# (the house, the forecourt and the pool terrace, the garden behind) and the
# pod's two landing grounds in the wood (SNOW_FLAT: [centre, radius]).
const SNOW_FLAT := [[Vector2(-36, 0), 34.0], [Vector2(-40, 34), 24.0], [Vector2(-34, -32), 16.0],
	[Vector2(40, -8), 7.0], [Vector2(30, 52), 7.0], [Vector2(-16, 40), 6.0]]
const SNOW_EDGE := 95.0           # (the unseen walls stand at 94: brought in from 120, 2026-11-15, with the hills
                                  # and the mountains, so there is less country to run off into)
var _snow_nz: FastNoiseLite

func _snow_h(x: float, z: float) -> float:
	if _snow_nz == null:
		_snow_nz = FastNoiseLite.new()
		Build.props(_snow_nz, {seed = 404, frequency = 0.03, fractal_octaves = 3})
	var q := Vector2(x, z)
	var r := q.length()
	var e := maxf(absf(x), absf(z))
	var flat := 1.0
	if r < 90.0:
		for f in SNOW_FLAT:
			flat = minf(flat, smoothstep(float(f[1]), float(f[1]) + 7.0, q.distance_to(f[0])))
	var roll := _snow_nz.get_noise_2d(x, z) * 0.5 * flat * smoothstep(0.0, 1.0, r / 30.0)
	var rise := smoothstep(66.0, 97.0, e) * (4.0 + 5.0 * (0.5 + 0.5 * _snow_nz.get_noise_2d(x * 0.6 + 70.0, z * 0.6)))
	var far := smoothstep(97.0, 270.0, r) * (26.0 + 38.0 * (0.5 + 0.5 * _snow_nz.get_noise_2d(x * 0.15, z * 0.15)))
	var ridge := 1.0 - absf(_snow_nz.get_noise_2d(x * 0.05 + 11.0, z * 0.05))
	var peaks := smoothstep(220.0, 580.0, r) * (90.0 + 180.0 * ridge * ridge)
	return roll + rise + far + peaks

# The ground: one sheet to 165 m out (the snowfield's own texture), with the
# walkable part inside the walls as its collision.
func _snow_ground() -> void:
	const STEP := 2.5
	const HALF := 165.0
	var n := int(2.0 * HALF / STEP) + 1
	var v := PackedVector3Array()
	v.resize(n * n)
	for j in n:
		for i in n:
			var x := -HALF + float(i) * STEP
			var z := -HALF + float(j) * STEP
			v[j * n + i] = Vector3(x, _snow_h(x, z), z)
	var nm := PackedVector3Array()
	nm.resize(v.size())
	for j in n:
		for i in n:
			var hl := v[j * n + maxi(i - 1, 0)].y
			var hr := v[j * n + mini(i + 1, n - 1)].y
			var hd := v[maxi(j - 1, 0) * n + i].y
			var hu := v[mini(j + 1, n - 1) * n + i].y
			nm[j * n + i] = Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized()
	var idx := PackedInt32Array()
	var faces := PackedVector3Array()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			var b := a + 1
			var c := a + n
			var d := c + 1
			var mid := (v[a] + v[d]) * 0.5
			if Vector2(mid.x, mid.z).length() > HALF:
				continue
			idx.append_array([a, b, c, b, d, c])
			if maxf(absf(mid.x), absf(mid.z)) < SNOW_EDGE + 6.0:
				faces.append_array([v[a], v[b], v[c], v[b], v[d], v[c]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nm
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	am.surface_set_material(0, _mat_snow)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	cs.shape = shape
	body.add_child(cs)
	_navregion.add_child(body)

# The country beyond: rings out from the ground's edge to the far mountains,
# snow over all of it, the hills' lower slopes dark with forest and rock
# showing wherever it is too steep to hold the snow.
func _snow_hills() -> void:
	const SEG := 144
	var radii := [158.0, 195.0, 245.0, 310.0, 390.0, 490.0, 620.0, 780.0, 950.0, 1150.0]
	var rows: Array = []
	for ri in radii.size():
		var row: Array = []
		for s in SEG + 1:
			var a := TAU * float(s % SEG) / float(SEG)
			var r: float = radii[ri]
			var x := cos(a) * r
			var z := sin(a) * r
			row.append(Vector3(x, _snow_h(x, z) - (0.5 if ri == 0 else 0.0), z))
		rows.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in radii.size() - 1:
		for s in SEG:
			var a: Vector3 = rows[ri][s]
			var b: Vector3 = rows[ri][s + 1]
			var c: Vector3 = rows[ri + 1][s]
			var d: Vector3 = rows[ri + 1][s + 1]
			for tri in [[a, c, b], [b, c, d]]:
				var nrm := ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3)).normalized()
				if nrm.y < 0.0:
					nrm = -nrm
				for p: Vector3 in tri:
					var col := Color(0.86, 0.89, 0.95)                                        # snow
					var wood := clampf(1.0 - absf(p.y - 40.0) / 45.0, 0.0, 1.0) * (0.55 + 0.45 * _snow_nz.get_noise_2d(p.x * 0.4, p.z * 0.4))
					col = col.lerp(Color(0.13, 0.17, 0.16), clampf(wood * 1.4, 0.0, 0.85))     # the forest on the lower slopes
					col = col.lerp(Color(0.36, 0.38, 0.42), clampf((1.0 - nrm.y) * 2.2 - 0.5, 0.0, 1.0))   # rock where it is steep
					st.set_color(col)
					st.set_normal(nrm)
					st.add_vertex(p)
	var am := st.commit()
	var m := Build.mat({
		vertex_color_use_as_albedo = true, roughness = 0.95, cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	am.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# A surface the snow has settled on: its own colours `a` and `b` mottled by
# noise, white wherever it faces up enough to hold the snow (`hold`).
static var _snowy_sh: Shader
var _snowy_mats := {}
func _snowy(key: String, a: Color, b: Color, hold := 0.55, rough := 0.88) -> ShaderMaterial:
	if _snowy_mats.has(key):
		return _snowy_mats[key]
	if _snowy_sh == null:
		_snowy_sh = Shader.new()
		_snowy_sh.code = """
shader_type spatial;
uniform vec3 col_a : source_color = vec3(0.3);
uniform vec3 col_b : source_color = vec3(0.4);
uniform float hold = 0.55;
uniform float rough = 0.88;
varying vec3 wn;
varying vec3 wp;
float h21(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float n = vn(wp.xz * 1.7 + wp.y * 0.9) * 0.6 + vn(wp.xy * 4.1 + wp.z * 1.3) * 0.4;
	float snow = smoothstep(hold - 0.12, hold + 0.12, wn.y + (n - 0.5) * 0.35);
	ALBEDO = mix(mix(col_a, col_b, n), vec3(0.88, 0.9, 0.96), snow);
	ROUGHNESS = mix(rough, 0.7, snow);
}
"""
	var m := ShaderMaterial.new()
	m.shader = _snowy_sh
	m.set_shader_parameter("col_a", a)
	m.set_shader_parameter("col_b", b)
	m.set_shader_parameter("hold", hold)
	m.set_shader_parameter("rough", rough)
	_snowy_mats[key] = m
	return m

func _snow_rock_mat() -> ShaderMaterial:
	return _snowy("rock", Color(0.25, 0.25, 0.27), Color(0.42, 0.41, 0.4), 0.5)

# A boulder (`size` across) half sunk in the snow at `p`, snow on its top;
# solid unless `solid` is false.
func _snow_boulder(p: Vector3, size: Vector3, yaw: float, sd: int, solid := true) -> void:
	var rock := FortKit.rock(sd, Vector3.ONE).surface_get_arrays(0)
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(size), p + Vector3(0.0, size.y * 0.32, 0.0))
	_fk.arrays(rock, xf, _snow_rock_mat())
	if solid:
		_fk.collide_box(size * Vector3(0.78, 0.8, 0.78), Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0.0, size.y * 0.36, 0.0)))

# A drift: snow heaped (on whatever it has buried) in a long soft mound.
func _snow_drift(p: Vector3, size: Vector3, yaw: float, sd: int) -> void:
	var mound := FortKit.rock(sd, Vector3.ONE).surface_get_arrays(0)
	_fk.arrays(mound, Transform3D(Basis(Vector3.UP, yaw).scaled(size * Vector3(1.15, 1.0, 1.15)), p + Vector3(0.0, size.y * 0.18, 0.0)), _mat_snow)
	_fk.collide_box(size * Vector3(0.8, 0.85, 0.8), Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0.0, size.y * 0.42, 0.0)))

# The forest: pines (FortKit's, tiered) from the clearing's edge up into the
# hills, snow settled on their boughs, more of them the further out you go.
func _build_snow_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7711
	var bark: Material = _cab["bark"]
	var needles := _snowy("pine", Color(0.05, 0.12, 0.09), Color(0.11, 0.19, 0.14), 0.62, 0.9)
	var kinds: Array = []
	for k in 4:
		kinds.append(FortKit.pine(810 + k, [11.0, 13.0, 15.5, 18.0][k], bark, needles))
	var per: Array = [[], [], [], []]
	var trees_body := StaticBody3D.new()
	_navregion.add_child(trees_body)
	for i in 440:
		var ang := rng.randf() * TAU
		var rad := 66.0 + (215.0 - 66.0) * pow(rng.randf(), 1.6)
		var p := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		p.y = _snow_h(p.x, p.z) - 0.25
		if EST_GROUNDS.has_point(Vector2(p.x, p.z)):
			continue                                  # (the estate's grounds: only its saplings)
		var s := rng.randf_range(0.8, 1.45)
		(per[rng.randi() % 4] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
		if maxf(absf(p.x), absf(p.z)) < SNOW_EDGE:
			var cs := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = 0.4 * s
			shape.height = 5.0 * s
			cs.shape = shape
			cs.position = p + Vector3(0.0, 2.5 * s, 0.0)
			trees_body.add_child(cs)
	# the wood inside the walls is walked through: its pines bare to 0.36 of their height (with the
	# boughs from 0.2 up, the smaller ones' were at eye height all through the close stand)
	var near: Array = []
	for k in 4:
		near.append(FortKit.pine(810 + k, [11.0, 13.0, 15.5, 18.0][k], bark, needles, 0.36))
	_snow_wood(rng, near, trees_body)
	for k in 4:
		var mm := MultiMesh.new()
		Build.props(mm, {
			transform_format = MultiMesh.TRANSFORM_3D, mesh = kinds[k],
			instance_count = (per[k] as Array).size(),
		})
		for i in mm.instance_count:
			mm.set_instance_transform(i, per[k][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)


# The wood (thickened 2026-11-26, with the estate: "thicker, and more intensely
# forested", thickest east of the house where its fallen half opens onto it).
# Out to the walls the pines stand SNOW_WOOD_GAP apart, SNOW_WOOD_GAP_EAST east
# of x 0; none in the estate's grounds (EST_GROUNDS: only the saplings come up
# through the ruin and the garden), their edge ragged; past the walls, thinner,
# to SNOW_WOOD_FAR (seen, never walked among). They keep off the pod's sites, the
# drive and the garrison's posts outside (SNOW_POSTS). Laid in chunks so a chunk
# off screen is not drawn (one MultiMesh across the map draws every tree every
# frame); every trunk inside the walls is kept by its cell (_snow_trunk_at), so
# the field's spawn points can keep off them.
const EST_GROUNDS := Rect2(-74.0, -46.0, 72.0, 96.0)      # x -74..-2, z -46..50
const SNOW_WOOD_GAP := 4.4
const SNOW_WOOD_GAP_EAST := 3.2
const SNOW_WOOD_GAP_FAR := 6.5
const SNOW_WOOD_FAR := 125.0
const SNOW_WOOD_CHUNK := 48.0
const SNOW_WOOD_CELL := 3.2
var _snow_trunks := {}                                     # cell -> the trunks in it (Vector2s)

func _snow_trunk_near(p: Vector2, r: float) -> bool:
	var gc := Vector2i(floori(p.x / SNOW_WOOD_CELL), floori(p.y / SNOW_WOOD_CELL))
	var span := int(ceil(r / SNOW_WOOD_CELL))
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			for o: Vector2 in _snow_trunks.get(gc + Vector2i(dx, dz), []):
				if o.distance_to(p) < r:
					return true
	return false

func _snow_wood(rng: RandomNumberGenerator, kinds: Array, body: StaticBody3D) -> void:
	var keep: Array = []
	for s: Array in POD_SITES[4]:
		keep.append([Vector2((s[0] as Vector3).x, (s[0] as Vector3).z), 7.5])
	var arrive: Vector3 = POD_ARRIVE[4][0]
	keep.append([Vector2(arrive.x, arrive.z), 7.5])
	for kind in SNOW_POSTS:
		for p: Vector3 in SNOW_POSTS[kind]:
			keep.append([Vector2(p.x, p.z), 2.8])
	var drive := [Vector2(-24.0, 100.0), Vector2(-26.0, 72.0), Vector2(-25.0, 50.0)]
	_snow_trunks = {}
	var chunks := {}                                                  # [kind, cx, cz] -> transforms
	var placed := 0
	var tries := 70000
	while tries > 0:
		tries -= 1
		var p2 := Vector2(rng.randf_range(-SNOW_WOOD_FAR, SNOW_WOOD_FAR), rng.randf_range(-SNOW_WOOD_FAR, SNOW_WOOD_FAR))
		if p2.length() > SNOW_WOOD_FAR or EST_GROUNDS.has_point(p2):
			continue
		# the edge round the grounds: ragged, thickening over 8 m
		var dg := EST_GROUNDS.grow(8.0)
		if dg.has_point(p2):
			var dx := maxf(EST_GROUNDS.position.x - p2.x, p2.x - EST_GROUNDS.end.x)
			var dz := maxf(EST_GROUNDS.position.y - p2.y, p2.y - EST_GROUNDS.end.y)
			if rng.randf() > lerpf(0.2, 1.0, clampf(maxf(dx, dz) / 8.0, 0.0, 1.0)):
				continue
		var bad := false
		for e: Array in keep:
			if p2.distance_to(e[0]) < float(e[1]):
				bad = true
				break
		if bad:
			continue
		for i in range(1, drive.size()):
			if Geometry2D.get_closest_point_to_segment(p2, drive[i - 1], drive[i]).distance_to(p2) < 4.5:
				bad = true
				break
		if bad:
			continue
		var inside := maxf(absf(p2.x), absf(p2.y)) < SNOW_EDGE - 1.5
		var gap := SNOW_WOOD_GAP_FAR
		if inside:
			gap = SNOW_WOOD_GAP_EAST if p2.x > 0.0 else SNOW_WOOD_GAP
		if _snow_trunk_near(p2, gap):
			continue
		var gc := Vector2i(floori(p2.x / SNOW_WOOD_CELL), floori(p2.y / SNOW_WOOD_CELL))
		if not _snow_trunks.has(gc):
			_snow_trunks[gc] = []
		(_snow_trunks[gc] as Array).append(p2)
		var s := rng.randf_range(0.9, 1.4) if inside else rng.randf_range(0.75, 1.4)
		var p := Vector3(p2.x, _snow_h(p2.x, p2.y) - 0.25, p2.y)
		var key := [rng.randi() % 4, floori(p2.x / SNOW_WOOD_CHUNK), floori(p2.y / SNOW_WOOD_CHUNK)]
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p)
		if _pod_ground(p2, 9.0):
			continue                                  # (its boughs over where a pod comes down: drawn and spaced for, never planted, so the rest of the wood stands where it did)
		_tree_at(Vector3(p2.x, 0.0, p2.y), 3.0 * s)
		if not chunks.has(key):
			chunks[key] = []
		(chunks[key] as Array).append(xf)
		placed += 1
		if inside:
			var cs := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = 0.4 * s
			shape.height = 5.0 * s
			cs.shape = shape
			cs.position = p + Vector3(0.0, 2.5 * s, 0.0)
			body.add_child(cs)
	for key: Array in chunks:
		var xs: Array = chunks[key]
		var mm := MultiMesh.new()
		Build.props(mm, {transform_format = MultiMesh.TRANSFORM_3D, mesh = kinds[int(key[0])], instance_count = xs.size()})
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)
	print_verbose("snow wood: %d pines" % placed)

# The wood's floor: dry grass standing up through the snow (thin in the
# grounds), stones, fallen trunks to get down behind (kept off the standing
# ones), and young pines under the old (east of the house most).
func _snow_floor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9124
	var bark: Material = _cab["bark"]
	var gm := StandardMaterial3D.new()
	Build.props(gm, {
		albedo_texture = Tex.blades(52, Color(0.36, 0.31, 0.2), Color(0.66, 0.58, 0.4)),
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, alpha_scissor_threshold = 0.45,
		roughness = 0.95, vertex_color_use_as_albedo = true,
		distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER, distance_fade_min_distance = 70.0,
		distance_fade_max_distance = 50.0,
	})
	var tuft := FortKit.tuft_mesh(0.7, 0.5, gm)
	var spots: Array = []
	var tries := 0
	while spots.size() < 2200 and tries < 12000:
		tries += 1
		var q := Vector2(rng.randf_range(-93.0, 93.0), rng.randf_range(-93.0, 93.0))
		if q.x > -68.5 and q.x < -3.5 and q.y > -17.5 and q.y < 17.5:
			continue                                  # (not on the house's floors)
		if q.x > -64.5 and q.x < -43.5 and q.y > 24.5 and q.y < 45.5:
			continue                                  # (nor the pool terrace)
		if EST_GROUNDS.has_point(q) and rng.randf() < 0.6:
			continue                                  # (thin in the grounds)
		spots.append(Vector3(q.x, _snow_h(q.x, q.y) - 0.12, q.y))
	var mm := MultiMesh.new()
	Build.props(mm, {transform_format = MultiMesh.TRANSFORM_3D, use_colors = true, mesh = tuft, instance_count = spots.size()})
	for i in spots.size():
		var s := rng.randf_range(0.6, 1.25)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.4), s)), spots[i]))
		var g := rng.randf_range(0.75, 1.1)
		mm.set_instance_color(i, Color(g, g * rng.randf_range(0.92, 1.0), g * rng.randf_range(0.8, 0.95)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	# stones poking up out of the snow
	for k in 60:
		var q := Vector2(rng.randf_range(-90.0, 90.0), rng.randf_range(-90.0, 90.0))
		if EST_GROUNDS.has_point(q) or _snow_trunk_near(q, 1.2):
			continue
		var bs := rng.randf_range(0.35, 0.9)
		var byaw := rng.randf() * TAU
		if not _pod_ground(q, 7.5):
			_snow_boulder(Vector3(q.x, _snow_h(q.x, q.y) - 0.1, q.y), Vector3.ONE * bs, byaw, 800 + k, false)
	# fallen trunks: cover in the wood, kept off the standing ones
	var logs := 0
	for k in 400:
		if logs >= 22:
			break
		var q := Vector2(rng.randf_range(-88.0, 88.0), rng.randf_range(-88.0, 88.0))
		if EST_GROUNDS.grow(4.0).has_point(q):
			continue
		var yaw := rng.randf() * TAU
		var ln := rng.randf_range(5.0, 9.0)
		var along := Vector2(cos(yaw), -sin(yaw))
		var clear := true
		for t: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
			if _snow_trunk_near(q + along * ln * t, 1.3) or _pod_ground(q + along * ln * t, 7.5):
				clear = false
				break
		if not clear:
			continue
		var p := Vector3(q.x, _snow_h(q.x, q.y) + 0.32, q.y)
		var lb := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI * 0.5)
		_fk.cyl(0.38, 0.24, ln, Transform3D(lb, p), bark, true, 10)
		_snow_drift(p + Basis(Vector3.UP, yaw) * Vector3(ln * 0.3, -0.25, 0.4), Vector3(1.6, 0.55, 1.8), yaw, 860 + logs)
		logs += 1
	# young pines in the understorey (no trunk to stop a round: only a screen)
	var young: Array = []
	for k in 900:
		if young.size() >= 380:
			break
		var q := Vector2(rng.randf_range(-92.0, 92.0), rng.randf_range(-92.0, 92.0))
		if EST_GROUNDS.has_point(q) or _snow_trunk_near(q, 1.6):
			continue
		if q.x < 0.0 and rng.randf() < 0.55:
			continue                                  # (fewer west of the house)
		young.append([Vector3(q.x, _snow_h(q.x, q.y) - 0.2, q.y), rng.randf_range(0.35, 0.75)])
	# (kept off where a pod comes down, and kept for a reserve's pod to miss)
	young = young.filter(func(e: Array) -> bool: return not _pod_ground(Vector2((e[0] as Vector3).x, (e[0] as Vector3).z), 7.5))
	for e: Array in young:
		_tree_at(e[0], 1.6)
	_est_saplings(young)

# Gentle persistent snowfall over the whole clearing.
func _snowfall() -> void:
	var mat := StandardMaterial3D.new()
	Build.props(mat, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.95, 0.96, 1.0, 0.8), billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES,
		billboard_keep_scale = true,   # else billboarding discards scale_amount and draws the full quad
	})
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.0, 1.0)
	mesh.material = mat
	var p := CPUParticles3D.new()
	p.mesh = mesh
	# Emitted from 15 m over a tighter footprint than the whole map. At the old
	# 26 m ceiling the flakes only fell about 15 m in their lifetime, so once
	# billboard_keep_scale started honouring scale_amount they were correctly
	# sized, correctly placed, and permanently out of sight above the player.
	Build.props(p, {
		amount = 2200, lifetime = 13.0, preprocess = 13.0, local_coords = false,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(72.0, 5.0, 72.0),
	})
	p.position.y = 15.0
	Build.props(p, {
		direction = Vector3(0.15, -1.0, 0.05), spread = 12.0, gravity = Vector3(0.0, -2.6, 0.0),
		initial_velocity_min = 1.4, initial_velocity_max = 3.0, scale_amount_min = 0.09,
		scale_amount_max = 0.20,
	})
	p.add_to_group("weather")   # (THE RAIN's downpour pauses the map's own weather)
	add_child(p)


# Where the garrison stands on the estate. Inside the house, by floor (EST_IN:
# the rooms, the corridors, the windows the sentries hold, the top floor's ends
# for the marksmen); outside (SNOW_POSTS: in the wood, most of it east, and the
# grounds; the wood keeps its trees off them). The field is a grid over the map
# off the house and the trees, and the house's rooms.
const EST_IN := {
	"rifle": [Vector3(-60.0, 1.3, -9.5), Vector3(-48.0, 1.3, -11.0), Vector3(-36.0, 1.3, -9.5), Vector3(-60.0, 1.3, 11.5),
		Vector3(-52.0, 1.3, 7.5), Vector3(-60.0, 5.5, -8.0), Vector3(-48.0, 5.5, -9.0), Vector3(-56.0, 5.5, 9.5),
		Vector3(-48.0, 5.5, 13.0), Vector3(-36.0, 5.5, 10.5), Vector3(-58.0, 9.7, -11.5), Vector3(-48.0, 9.7, -6.0),
		Vector3(-56.0, 9.7, 9.5), Vector3(-44.0, 9.7, 10.5)],
	"sentry": [Vector3(-57.0, 9.7, 13.6), Vector3(-45.0, 9.7, 13.6), Vector3(-54.0, 5.5, 16.6), Vector3(-51.0, 9.7, -13.6),
		Vector3(-30.0, 5.5, -13.4)],
	"sniper": [Vector3(-63.6, 9.7, 12.5), Vector3(-63.6, 9.7, -12.5), Vector3(-45.0, 9.7, -13.0)],
	"warden": [Vector3(-56.0, 1.3, 0.5), Vector3(-60.0, 5.5, -2.0)],
	"signaller": [Vector3(-38.0, 1.3, 9.0)],
	"runner": [Vector3(-27.0, 1.3, 0.0), Vector3(-44.0, 5.5, 2.0)],
}
const SNOW_POSTS := {
	"rifle": [Vector3(14.0, 1.0, -38.0), Vector3(28.0, 1.0, 18.0), Vector3(46.0, 1.0, -14.0), Vector3(60.0, 1.0, 40.0),
		Vector3(72.0, 1.0, -30.0), Vector3(16.0, 1.0, 62.0), Vector3(36.0, 1.0, -70.0), Vector3(-12.0, 1.0, 46.0),
		Vector3(-50.0, 1.0, -30.0), Vector3(-80.0, 1.0, 6.0), Vector3(-30.0, 1.0, -60.0), Vector3(-60.0, 1.0, 64.0)],
	"runner": [Vector3(8.0, 1.0, -14.0), Vector3(22.0, 1.0, 34.0), Vector3(40.0, 1.0, -46.0), Vector3(54.0, 1.0, 6.0),
		Vector3(-40.0, 1.0, -34.0), Vector3(-4.0, 1.0, 12.0), Vector3(6.0, 1.0, 48.0), Vector3(26.0, 1.0, -62.0)],
	"brute": [Vector3(-34.0, 1.0, 50.0), Vector3(-15.0, 1.0, 4.5), Vector3(50.0, 1.0, 52.0), Vector3(62.0, 1.0, -52.0)],
	"signaller": [Vector3(46.0, 1.0, 26.0)],
	"sniper": [Vector3(84.0, 1.0, -62.0), Vector3(84.0, 1.0, 62.0), Vector3(-84.0, 1.0, -70.0)],
	"gargoyle": [Vector3(30.0, 17.0, -30.0), Vector3(50.0, 20.0, 20.0), Vector3(20.0, 16.0, 50.0), Vector3(70.0, 19.0, -10.0),
		Vector3(-20.0, 17.0, 0.0)],
}

func _spawn_snow_bots() -> void:
	if _boss_stage_setup(Vector3(0.0, 26.0, 0.0)):
		return
	for kind in EST_IN:
		_pool(kind, EST_IN[kind])
	for kind in SNOW_POSTS:
		_pool(kind, SNOW_POSTS[kind])
	var field: Array = []
	for gz in range(-88, 89, 11):
		for gx in range(-88, 89, 11):
			var q := Vector2(float(gx) + (5.5 if (gz / 11) % 2 != 0 else 0.0), float(gz))
			if q.x > -69.0 and q.x < -3.0 and q.y > -18.0 and q.y < 22.0:
				continue                              # (the house: its rooms go in by hand, below)
			if q.x > -65.0 and q.x < -37.0 and q.y > 23.0 and q.y < 46.0:
				continue                              # (the pool terrace)
			if maxf(absf(q.x), absf(q.y)) > 88.0 or _snow_trunk_near(q, 1.8):
				continue
			field.append(Vector3(q.x, 1.5, q.y))
	field.append_array(EST_IN["rifle"])
	_pool("field", field)
	_muster()

# ============================ LEVEL 1: THE CATACOMBS ===========================
# An ossuary beneath an ancient city: a network of vaulted stone chambers — an
# entry crypt, a domed rotunda hub, a bone-lined ossuary, a pillared hall, a long
# processional gallery, and a great crypt at the deep end — linked by multiple
# tunnels (some straight, some winding) that loop back on each other. All masonry,
# no diggable rock; torch-lit, fogged, and dense with tombs and bones.
func _build_catacombs_level() -> void:
	_setup_input()
	_build_materials()
	# shared catacomb palette
	# (coursed and jointed since 2026-11-17: they were flat colours, and every
	# chamber read as plaster)
	_cm_stone = _tex_surf(Tex.blocks(511, Color(0.5, 0.47, 0.42), Color(0.32, 0.3, 0.27), 3, 2, 0.12, 0.07, 0.4, 0.5), 0.5, 0.0, 1.1)       # dressed ashlar
	_cm_brick = _tex_surf(Tex.blocks(512, Color(0.45, 0.31, 0.25), Color(0.3, 0.27, 0.24), 12, 6, 0.16, 0.09, 0.45, 0.5), 0.3, 0.0, 1.1)   # old red brick / mortar
	_cm_floor = _tex_surf(Tex.blocks(513, Color(0.37, 0.35, 0.32), Color(0.24, 0.23, 0.21), 4, 3, 0.2, 0.06, 0.5, 0.35), 0.32, 0.0, 1.0)   # worn flagstone
	_cm_bone = _surf(Color(0.82, 0.78, 0.66), 0.85, 0.0, 0.4)       # bone / skull
	_cm_dark = _surf(Color(0.09, 0.08, 0.08), 0.98, 0.0, 0.4)       # niche shadow / void
	_build_catacomb_env()
	# every block of the warren is merged by material into a few meshes, as the fort's are
	_fk = FortKit.new(_navregion)
	# one continuous flagstone floor under the whole warren
	_add_box(Vector3(200.0, 1.0, 470.0), Vector3(0.0, -0.5, -106.0), _cm_floor, 0.0)
	# outer boundary wall + roof around the whole footprint — a hard backstop so a
	# stray gap between a chamber and its tunnel can never dump you into the void.
	# The roof has one hole in it: over the drowned yard, the only open sky down here.
	_solid_box(Vector3(195.0, 22.0, 3.0), Vector3(0.0, 11.0, 122.0), Vector3.ZERO, _cm_stone)      # back (z+)
	_solid_box(Vector3(195.0, 22.0, 3.0), Vector3(0.0, 11.0, -334.0), Vector3.ZERO, _cm_stone)     # front (z-)
	_solid_box(Vector3(3.0, 22.0, 459.0), Vector3(96.0, 11.0, -106.0), Vector3.ZERO, _cm_stone)    # east
	_solid_box(Vector3(3.0, 22.0, 459.0), Vector3(-96.0, 11.0, -106.0), Vector3.ZERO, _cm_stone)   # west
	_solid_box(Vector3(195.0, 1.0, 309.5), Vector3(0.0, 22.0, -31.25), Vector3.ZERO, _cm_stone, false)   # roof cap, this side of the yard
	_solid_box(Vector3(195.0, 1.0, 99.5), Vector3(0.0, 22.0, -285.75), Vector3.ZERO, _cm_stone, false)   # ...beyond it
	for sx in [-1.0, 1.0]:
		_solid_box(Vector3(65.5, 1.0, 50.0), Vector3(sx * 64.75, 22.0, -211.0), Vector3.ZERO, _cm_stone, false)   # ...and either side
	_cata_antechamber()
	_cata_rotunda()
	_cata_ossuary()
	_cata_hypostyle()
	_cata_gallery()
	_cata_crypt()
	_cata_tunnels()
	_cata_deep()
	_fk.commit(self)
	_fk = null
	_place_ornaments.call_deferred()
	_bake_nav()
	_spawn_player(Vector3(0.0, 2.0, 112.0))
	_spawn_catacomb_bots()
	_build_hud()
	_start_music()

# ── Masonry primitives ───────────────────────────────
func _solid_box(size: Vector3, pos: Vector3, rot_deg: Vector3, mat: StandardMaterial3D, shadow := true) -> void:
	_box_at(size, _euler_xf(rot_deg, pos), mat, true, shadow)

# A straight wall between 2D points a→b, of height h, standing on y0.
func _wall2(a: Vector2, b: Vector2, y0: float, h: float, thick: float, mat: StandardMaterial3D) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.05:
		return
	var mid := (a + b) * 0.5
	var ang := rad_to_deg(atan2(-d.y, d.x))
	_solid_box(Vector3(length, h, thick), Vector3(mid.x, y0 + h * 0.5, mid.y), Vector3(0.0, ang, 0.0), mat)

# A wall a→b with a centred doorway gap of width gap_w (solid lintel above it).
func _wall_gap2(a: Vector2, b: Vector2, y0: float, h: float, thick: float, mat: StandardMaterial3D, gap_w: float, door_h := 4.6) -> void:
	if gap_w <= 0.0:
		_wall2(a, b, y0, h, thick, mat)
		return
	var d := b - a
	var length := d.length()
	var u := d / length
	var mid := (a + b) * 0.5
	var g0 := mid - u * (gap_w * 0.5)
	var g1 := mid + u * (gap_w * 0.5)
	_wall2(a, g0, y0, h, thick, mat)
	_wall2(g1, b, y0, h, thick, mat)
	if door_h < h:
		_wall2(g0, g1, y0 + door_h, h - door_h, thick, mat)

# An axis-aligned wall run with any number of doorway gaps (each [centre, width]).
func _arch_run(along_x: bool, fixed: float, a: float, b: float, y0: float, h: float, thick: float, mat: StandardMaterial3D, gaps: Array, door_h := 4.6) -> void:
	var lo := minf(a, b)
	var hi := maxf(a, b)
	var gs := gaps.duplicate()
	gs.sort_custom(func(p, q): return p[0] < q[0])
	var cur := lo
	# (each doorway 2 cm wider a side and 2 cm higher than asked: a tunnel or a
	# corridor as wide as it runs its walls and roof on through it, and in the
	# same planes the two flickered between each other as you looked; set back,
	# the tunnel's own stone lines the doorway)
	for g in gs:
		var g0: float = g[0] - g[1] * 0.5 - 0.02
		var g1: float = g[0] + g[1] * 0.5 + 0.02
		if g0 > cur + 0.1:
			_seg_solid(along_x, fixed, cur, g0, y0, h, thick, mat)
		if door_h < h:
			_seg_solid(along_x, fixed, g0, g1, y0 + door_h + 0.02, h - door_h - 0.02, thick, mat)
		cur = g1
	if hi > cur + 0.1:
		_seg_solid(along_x, fixed, cur, hi, y0, h, thick, mat)

func _seg_solid(along_x: bool, fixed: float, a: float, b: float, y0: float, h: float, thick: float, mat: StandardMaterial3D) -> void:
	var ln := b - a
	if ln <= 0.1:
		return
	var c := (a + b) * 0.5
	if along_x:
		_solid_box(Vector3(ln, h, thick), Vector3(c, y0 + h * 0.5, fixed), Vector3.ZERO, mat)
	else:
		_solid_box(Vector3(thick, h, ln), Vector3(fixed, y0 + h * 0.5, c), Vector3.ZERO, mat)

# An axis-aligned rectangular chamber: four walls (each with optional doorways)
# plus a flat ceiling slab. `doors` maps "N"/"S"/"E"/"W" → Array of [centre,width].
func _room_box(x0: float, x1: float, z0: float, z1: float, y0: float, h: float, doors: Dictionary, mat: StandardMaterial3D, ceil_mat: StandardMaterial3D) -> void:
	var t := 1.5
	_arch_run(true, z0, x0, x1, y0, h, t, mat, doors.get("S", []))
	_arch_run(true, z1, x0, x1, y0, h, t, mat, doors.get("N", []))
	_arch_run(false, x0, z0, z1, y0, h, t, mat, doors.get("W", []))
	_arch_run(false, x1, z0, z1, y0, h, t, mat, doors.get("E", []))
	_solid_box(Vector3(x1 - x0 + t * 2.0, 1.0, z1 - z0 + t * 2.0), Vector3((x0 + x1) * 0.5, y0 + h + 0.5, (z0 + z1) * 0.5), Vector3.ZERO, ceil_mat, false)

# A regular octagon chamber (flats facing the cardinals). `opens` maps side index
# (0=NE,1=S,2=SW,3=W,4=NW,5=N,6=SE... see build order) → doorway width. A pilaster
# column stands at every vertex, sealing the corners. Flat ceiling slab on top.
func _octagon(center: Vector2, radius: float, y0: float, h: float, mat: StandardMaterial3D, ceil_mat: StandardMaterial3D, opens: Dictionary) -> void:
	var verts := []
	for k in 8:
		var ang := deg_to_rad(22.5 + 45.0 * k)
		verts.append(center + Vector2(cos(ang), sin(ang)) * radius)
	for k in 8:
		var a: Vector2 = verts[k]
		var b: Vector2 = verts[(k + 1) % 8]
		if opens.has(k):
			_wall_gap2(a, b, y0, h, 1.6, mat, opens[k])
		else:
			_wall2(a, b, y0, h, 1.6, mat)
	for v in verts:
		_cata_column(Vector3(v.x, y0, v.y), h, 1.1)
	_solid_box(Vector3(radius * 2.1, 1.0, radius * 2.1), Vector3(center.x, y0 + h + 0.5, center.y), Vector3.ZERO, ceil_mat, false)

# A corridor segment a→b of the given clear width and height: two side walls plus
# a ceiling. Ends overrun by the wall thickness so turns and junctions seal.
func _corridor(a: Vector2, b: Vector2, width: float, h: float, mat: StandardMaterial3D) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.05:
		return
	var u := d / length
	var perp := Vector2(-u.y, u.x)
	var t := 1.5
	var off := width * 0.5 + t * 0.5
	var ext := t
	var a2 := a - u * ext
	var b2 := b + u * ext
	_wall2(a2 + perp * off, b2 + perp * off, 0.0, h, t, mat)
	_wall2(a2 - perp * off, b2 - perp * off, 0.0, h, t, mat)
	var mid := (a + b) * 0.5
	var ang := rad_to_deg(atan2(-u.y, u.x))
	_solid_box(Vector3(length + ext * 2.0, 1.0, width + t * 2.0), Vector3(mid.x, h + 0.5, mid.y), Vector3(0.0, ang, 0.0), mat, false)

# A winding corridor through a polyline of points (each leg a `_corridor`).
func _corridor_path(pts: Array, width: float, h: float, mat: StandardMaterial3D) -> void:
	for i in range(pts.size() - 1):
		_corridor(pts[i], pts[i + 1], width, h, mat)

# A classical column: stepped base, tapered shaft, flared capital.
func _cata_column(base: Vector3, height: float, radius: float) -> void:
	_solid_box(Vector3(radius * 2.4, 0.5, radius * 2.4), base + Vector3(0.0, 0.25, 0.0), Vector3.ZERO, _cm_stone)
	_static_cyl(radius, height - 1.2, base + Vector3(0.0, height * 0.5 - 0.1, 0.0), _cm_stone)
	_deco(Vector3(radius * 2.5, 0.55, radius * 2.5), base + Vector3(0.0, height - 0.9, 0.0), _cm_stone)   # capital
	_deco(Vector3(radius * 2.2, 0.35, radius * 2.2), base + Vector3(0.0, height - 0.45, 0.0), _cm_stone)

# A stone sarcophagus: a coffer base with a slightly-oversized tapered lid + a
# carved cross-band lid detail. rot_y in degrees.
func _sarcophagus(pos: Vector3, rot_y: float, scale := 1.0) -> void:
	var w := 1.2 * scale
	var l := 2.6 * scale
	_solid_box(Vector3(w, 1.0, l), pos + Vector3(0.0, 0.5, 0.0), Vector3(0.0, rot_y, 0.0), _cm_stone)
	_deco(Vector3(w + 0.25, 0.35, l + 0.25), _rot_off(pos + Vector3(0.0, 1.15, 0.0), pos, rot_y), _cm_stone, Vector3(0.0, rot_y, 0.0))
	_deco(Vector3(0.22, 0.12, l * 0.7), _rot_off(pos + Vector3(0.0, 1.36, 0.0), pos, rot_y), _cm_bone, Vector3(0.0, rot_y, 0.0))
	_deco(Vector3(w * 0.6, 0.12, 0.22), _rot_off(pos + Vector3(0.0, 1.36, 0.0), pos, rot_y), _cm_bone, Vector3(0.0, rot_y, 0.0))

func _rot_off(world: Vector3, _pivot: Vector3, _rot_y: float) -> Vector3:
	return world

# A wall of stacked burial niches (loculi): a grid of recessed dark cells, each
# with a pale bone stack, run along an axis-aligned wall face just inside it.
# `face` (+1/-1) is the inward normal direction; along_x = the wall runs along x.
func _loculi(along_x: bool, fixed: float, a: float, b: float, y0: float, rows: int, face: float) -> void:
	var cw := 2.0     # cell width along the wall
	var ch := 1.5     # cell height
	var depth := 0.12
	var lo := minf(a, b) + 0.4
	var hi := maxf(a, b) - 0.4
	var n := int((hi - lo) / cw)
	var front := fixed + face * 0.8   # just proud of the wall's inner face (the walls are 1.5 thick)
	for r in range(rows):
		var cy := y0 + 0.4 + r * (ch + 0.35) + ch * 0.5
		for i in range(n):
			var along := lo + (i + 0.5) * cw
			var pos: Vector3
			var fo: Vector3
			if along_x:
				pos = Vector3(along, cy, front)
				fo = Vector3(0.0, 0.0, face)
			else:
				pos = Vector3(front, cy, along)
				fo = Vector3(face, 0.0, 0.0)
			# dark recess, a pale bone bundle sitting in the niche, now and then a skull
			var rsz: Vector3 = Vector3(cw - 0.35, ch - 0.2, depth) if along_x else Vector3(depth, ch - 0.2, cw - 0.35)
			var bsz: Vector3 = Vector3(cw - 0.7, 0.35, 0.4) if along_x else Vector3(0.4, 0.35, cw - 0.7)
			var parts := [[rsz, pos, _cm_dark], [bsz, pos + Vector3(0.0, -ch * 0.25, 0.0) + fo * 0.25, _cm_bone]]
			if (i + r) % 3 == 0:
				parts.append([Vector3(0.35, 0.35, 0.35), pos + Vector3(0.0, 0.1, 0.0) + fo * 0.24, _cm_bone])   # a skull
			_orn(pos, -fo, (Vector3(1.0, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, 1.0)) * (cw * 0.4), parts)

# Wall ornaments (the loculi, the tunnels' torches) are queued, not built: once
# the warren's walls are in the physics world each is checked for wall behind
# it (at its middle and either end), and only those against stone go up. Laid
# blind along a run, a niche or a torch hung in the air of any doorway it met.
var _orn_q: Array = []

func _orn(at: Vector3, into: Vector3, span: Vector3, parts: Array, extra := Callable()) -> void:
	_orn_q.append([at, into.normalized(), span, parts, extra])

func _place_ornaments() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	_fk = FortKit.new(_navregion)
	var kept := 0
	for o in _orn_q:
		var at: Vector3 = o[0]
		var into: Vector3 = o[1]
		var span: Vector3 = o[2]
		var backed := true
		for p in ([at] if span == Vector3.ZERO else [at, at + span, at - span]):
			var q := PhysicsRayQueryParameters3D.create(p - into * 0.3, p + into * 1.4)
			if space.intersect_ray(q).is_empty():
				backed = false
				break
		if not backed:
			continue
		kept += 1
		for pt: Array in o[3]:
			_deco(pt[0], pt[1], pt[2], pt[3] if pt.size() > 3 else Vector3.ZERO)
		var extra: Callable = o[4]
		if extra.is_valid():
			extra.call()
	_fk.commit(self)
	_fk = null
	if OS.is_debug_build() and OS.get_environment("ORN_LOG") == "1":
		print("ORN %d of %d wall ornaments against a wall" % [kept, _orn_q.size()])
	_orn_q = []

# A loose pile of bones/skulls on the floor.
func _bone_pile(pos: Vector3, s := 1.0) -> void:
	for i in 5:
		var a := TAU * randf()
		var rr := randf_range(0.2, 0.9) * s
		_deco(Vector3(randf_range(0.5, 1.1) * s, 0.18, 0.16), pos + Vector3(cos(a) * rr, 0.1 + randf() * 0.15, sin(a) * rr), _cm_bone, Vector3(0.0, randf_range(0, 180), 0.0))
	_deco(Vector3(0.4, 0.4, 0.4) * s, pos + Vector3(0.0, 0.22 * s, 0.0), _cm_bone)   # a skull on top

# A raised altar / tomb table: a stepped plinth + a slab top + candles.
func _altar(pos: Vector3) -> void:
	_solid_box(Vector3(7.0, 0.4, 4.0), pos + Vector3(0.0, 0.2, 0.0), Vector3.ZERO, _cm_stone)
	_solid_box(Vector3(5.4, 0.4, 2.8), pos + Vector3(0.0, 0.6, 0.0), Vector3.ZERO, _cm_stone)
	_solid_box(Vector3(4.0, 1.0, 2.0), pos + Vector3(0.0, 1.3, 0.0), Vector3.ZERO, _cm_stone)
	for sx in [-1.4, 1.4]:
		_deco_cyl(0.08, 0.6, pos + Vector3(sx, 2.1, 0.0), _cm_bone)
		_torch(pos + Vector3(sx, 2.5, 0.0))

# A semicircular vault rib arching across a span, built from short chords. Purely
# decorative (collisionless), hung under the flat ceiling for a vaulted read.
# `along_x` = the arch spans along x (ribs face ±z); centre at (cx,cz), spring_y.
func _rib_arch(cx: float, cz: float, span: float, spring_y: float, rise: float, along_x: bool, mat: StandardMaterial3D) -> void:
	var segs := 7
	var r := span * 0.5
	for i in range(segs):
		var t0 := PI * float(i) / float(segs)
		var t1 := PI * float(i + 1) / float(segs)
		var p0 := Vector2(cos(t0) * r, sin(t0) * rise)
		var p1 := Vector2(cos(t1) * r, sin(t1) * rise)
		var pm := (p0 + p1) * 0.5
		var seg := (p1 - p0)
		var slen := seg.length()
		var ang := rad_to_deg(atan2(seg.y, seg.x))
		if along_x:
			_deco(Vector3(slen, 0.5, 0.6), Vector3(cx + pm.x, spring_y + pm.y, cz), mat, Vector3(0.0, 0.0, ang))
		else:
			_deco(Vector3(0.6, 0.5, slen), Vector3(cx, spring_y + pm.y, cz + pm.x), mat, Vector3(ang, 0.0, 0.0))

# ── The chambers ────────────────────────────────────────────────────────────
# A: the entrance crypt — a small barrel-vaulted antechamber you descend into,
# with a collapsed stair behind you and two archways ahead into the rotunda.
func _cata_antechamber() -> void:
	# doorways on the z96 wall — the side the entry tunnels connect to (toward the
	# rotunda). The far z118 wall stays sealed: the collapsed way you came in.
	_room_box(-13.0, 13.0, 96.0, 118.0, 0.0, 8.0, {"S": [[-6.0, 4.5], [6.0, 4.5]]}, _cm_brick, _cm_stone)
	# collapsed stair / rubble against the sealed back wall (the way you came in)
	for i in 4:
		_solid_box(Vector3(6.0 - i, 1.0 + i * 0.9, 2.2), Vector3(randf_range(-3.0, 3.0), 0.5 + i * 0.45, 116.0 - i * 1.2), Vector3(0.0, randf_range(-6, 6), 0.0), _cm_stone)
	_bone_pile(Vector3(-9.0, 0.0, 112.0), 1.1)
	_bone_pile(Vector3(9.5, 0.0, 108.0))
	# barrel-vault ribs + wall niches + braziers
	for z in [100.0, 106.0, 112.0]:
		_rib_arch(0.0, z, 24.0, 5.0, 2.6, true, _cm_stone)
	_loculi(false, -13.0, 98.0, 116.0, 0.5, 2, 1.0)
	_loculi(false, 13.0, 98.0, 116.0, 0.5, 2, -1.0)
	_brazier(Vector3(-10.0, 0.0, 99.0), 1.1)
	_brazier(Vector3(10.0, 0.0, 99.0), 1.1)
	_sarcophagus(Vector3(-8.5, 0.0, 104.0), 0.0)
	_sarcophagus(Vector3(8.5, 0.0, 104.0), 0.0)

# B: the rotunda — a tall domed octagon, the hub. Four openings (to the entry
# tunnels, the ossuary, the hall, and the gallery), an inner ring of columns,
# and a great tomb on a stepped dais at the centre under a hanging censer.
func _cata_rotunda() -> void:
	var c := Vector2(0.0, 58.0)
	_octagon(c, 25.0, 0.0, 14.0, _cm_stone, _cm_stone, {1: 16.0, 3: 7.0, 5: 8.0, 7: 7.0})
	# inner colonnade ring (8 columns) + braziers between them
	for k in 8:
		var ang := deg_to_rad(22.5 + 45.0 * k)
		var p := c + Vector2(cos(ang), sin(ang)) * 17.0
		_cata_column(Vector3(p.x, 0.0, p.y), 14.0, 0.9)
		var amid := deg_to_rad(45.0 + 45.0 * k)
		var bp := c + Vector2(cos(amid), sin(amid)) * 15.0
		_brazier(Vector3(bp.x, 0.0, bp.y), 1.1)
	# loculi on the four closed diagonal walls
	for kk in [0, 2, 4, 6]:
		var a0 := deg_to_rad(22.5 + 45.0 * kk)
		var a1 := deg_to_rad(22.5 + 45.0 * (kk + 1))
		var va := c + Vector2(cos(a0), sin(a0)) * 24.0
		var vb := c + Vector2(cos(a1), sin(a1)) * 24.0
		_loculi_diag(va, vb, 0.5, 3)
	# central stepped dais + grand tomb
	_static_cyl(9.0, 0.5, Vector3(0.0, 0.25, 58.0), _cm_stone)
	_static_cyl(6.5, 0.5, Vector3(0.0, 0.7, 58.0), _cm_stone)
	_sarcophagus(Vector3(0.0, 0.95, 58.0), 90.0, 1.6)
	# dome ribs crossing overhead + a hanging censer glow
	_rib_arch(0.0, 58.0, 44.0, 11.5, 4.0, true, _cm_stone)
	_rib_arch(0.0, 58.0, 44.0, 11.5, 4.0, false, _cm_stone)
	_deco_cyl(0.05, 4.0, Vector3(0.0, 12.0, 58.0), _cm_dark)
	_deco(Vector3(1.0, 1.2, 1.0), Vector3(0.0, 9.6, 58.0), _pent_glow(Color(1.0, 0.55, 0.2), 1.4))
	_omni(Vector3(0.0, 9.0, 58.0), Color(1.0, 0.6, 0.3), 26.0, 3.0)

# C: the ossuary — an L-shaped bone-vault, walls stacked floor-to-ceiling with
# skulls and long-bones. One archway in from the rotunda, one out toward the crypt.
func _cata_ossuary() -> void:
	var m := _cm_stone
	# L perimeter (Body1 east hall x[-56,-34] z[42,72]; Body2 west foot x[-70,-56] z[42,62])
	_arch_run(true, 42.0, -70.0, -34.0, 0.0, 9.0, 1.5, m, [[-50.0, 6.0]])    # south (T6 door)
	_arch_run(false, -34.0, 42.0, 72.0, 0.0, 9.0, 1.5, m, [[58.0, 6.0]])     # east (T3 door)
	_arch_run(true, 72.0, -56.0, -34.0, 0.0, 9.0, 1.5, m, [])                # north of Body1
	_arch_run(false, -56.0, 62.0, 72.0, 0.0, 9.0, 1.5, m, [])               # Body1 west, above the foot
	_arch_run(true, 62.0, -70.0, -56.0, 0.0, 9.0, 1.5, m, [])                # Body2 north
	_arch_run(false, -70.0, 42.0, 62.0, 0.0, 9.0, 1.5, m, [[52.0, 5.0]])    # Body2 west (the long west passage)
	_solid_box(Vector3(25.0, 1.0, 33.0), Vector3(-45.0, 9.5, 57.0), Vector3.ZERO, m, false)   # Body1 ceiling
	_solid_box(Vector3(17.0, 1.0, 23.0), Vector3(-63.0, 9.5, 52.0), Vector3.ZERO, m, false)   # Body2 ceiling
	# bone walls everywhere
	_loculi(false, -34.0, 44.0, 70.0, 0.5, 4, -1.0)     # east wall
	_loculi(true, 72.0, -56.0, -35.0, 0.5, 4, -1.0)     # north wall
	_loculi(false, -70.0, 43.0, 49.3, 0.5, 4, 1.0)      # far west wall, either side of its door
	_loculi(false, -70.0, 54.7, 61.0, 0.5, 4, 1.0)
	_loculi(true, 42.0, -69.0, -35.0, 0.5, 3, 1.0)      # south wall
	# tombs, bone piles, braziers, ribs
	_sarcophagus(Vector3(-45.0, 0.0, 56.0), 0.0, 1.2)
	_sarcophagus(Vector3(-62.0, 0.0, 52.0), 90.0)
	for bp in [Vector3(-50.0, 0.0, 66.0), Vector3(-40.0, 0.0, 48.0), Vector3(-64.0, 0.0, 58.0), Vector3(-58.0, 0.0, 46.0)]:
		_bone_pile(bp, randf_range(0.9, 1.3))
	_brazier(Vector3(-38.0, 0.0, 68.0), 1.0)
	_brazier(Vector3(-52.0, 0.0, 45.0), 1.0)
	_brazier(Vector3(-66.0, 0.0, 60.0), 1.0)
	_rib_arch(-45.0, 50.0, 22.0, 6.0, 2.6, true, m)
	_rib_arch(-45.0, 64.0, 22.0, 6.0, 2.6, true, m)

# D: the hypostyle hall — a forest of pillars holding a low ceiling, with a small
# apsed reliquary alcove off the back. In from the rotunda, out toward the crypt.
func _cata_hypostyle() -> void:
	_room_box(34.0, 66.0, 24.0, 60.0, 0.0, 11.0, {"W": [[58.0, 6.0]], "S": [[50.0, 6.0]], "N": [[50.0, 7.0]], "E": [[42.0, 5.0]]}, _cm_stone, _cm_stone)
	# reliquary apse behind the north opening
	_arch_run(false, 45.0, 60.0, 69.0, 0.0, 9.0, 1.5, _cm_stone, [])
	_arch_run(false, 55.0, 60.0, 69.0, 0.0, 9.0, 1.5, _cm_stone, [])
	_wall2(Vector2(45.0, 69.0), Vector2(50.0, 72.0), 0.0, 9.0, 1.5, _cm_stone)
	_wall2(Vector2(50.0, 72.0), Vector2(55.0, 69.0), 0.0, 9.0, 1.5, _cm_stone)
	_solid_box(Vector3(12.0, 1.0, 13.0), Vector3(50.0, 9.5, 66.0), Vector3.ZERO, _cm_stone, false)
	_altar(Vector3(50.0, 0.0, 67.0))
	# pillar forest (12), staggered so no clean square grid reads
	for gx in [40.0, 48.0, 56.0, 63.0]:
		for gz in [30.0, 41.0, 52.0]:
			_cata_column(Vector3(gx + (1.5 if int(gz) % 2 == 0 else -1.5), 0.0, gz), 11.0, 0.85)
	_loculi(false, 66.0, 26.0, 39.3, 0.5, 4, -1.0)      # east wall bones, either side of the long east passage
	_loculi(false, 66.0, 44.7, 58.0, 0.5, 4, -1.0)
	_sarcophagus(Vector3(40.0, 0.0, 36.0), 0.0)
	_sarcophagus(Vector3(60.0, 0.0, 47.0), 0.0)
	_bone_pile(Vector3(52.0, 0.0, 33.0))
	_brazier(Vector3(37.0, 0.0, 27.0), 1.0)
	_brazier(Vector3(63.0, 0.0, 57.0), 1.0)
	_brazier(Vector3(37.0, 0.0, 57.0), 1.0)

# E: the processional gallery — a long straight vaulted hall linking the rotunda
# to the great crypt, lined with columns, ribs, and bone niches. The central spine.
func _cata_gallery() -> void:
	var m := _cm_stone
	_wall2(Vector2(-6.0, 35.0), Vector2(-6.0, -50.0), 0.0, 8.0, 1.5, m)
	_wall2(Vector2(6.0, 35.0), Vector2(6.0, -50.0), 0.0, 8.0, 1.5, m)
	_solid_box(Vector3(15.0, 1.0, 87.0), Vector3(0.0, 8.5, -7.5), Vector3.ZERO, m, false)
	var zi := 0
	for z in range(28, -49, -8):
		_cata_column(Vector3(-4.6, 0.0, float(z)), 8.0, 0.55)
		_cata_column(Vector3(4.6, 0.0, float(z)), 8.0, 0.55)
		_rib_arch(0.0, float(z), 12.0, 5.4, 2.4, true, m)
		if zi % 2 == 0:
			_brazier(Vector3(-4.4, 0.0, float(z) + 4.0), 0.8)
			_brazier(Vector3(4.4, 0.0, float(z) + 4.0), 0.8)
		zi += 1
	_loculi(false, -6.0, 32.0, -48.0, 0.5, 3, 1.0)
	_loculi(false, 6.0, 32.0, -48.0, 0.5, 3, -1.0)

# F: the great crypt — the deepest, grandest chamber. A vast domed octagon with an
# inner colonnade, a tiered central tomb, a raised altar at the far end, and three
# ways in (the gallery, and the two flank tunnels from the ossuary and the hall).
func _cata_crypt() -> void:
	var c := Vector2(0.0, -80.0)
	_octagon(c, 32.0, 0.0, 16.0, _cm_stone, _cm_stone, {1: 8.0, 3: 7.0, 4: 6.0, 6: 6.0, 7: 7.0})   # 4, 6: on into the deep warren
	for k in 8:
		var ang := deg_to_rad(22.5 + 45.0 * k)
		var p := c + Vector2(cos(ang), sin(ang)) * 23.0
		_cata_column(Vector3(p.x, 0.0, p.y), 16.0, 1.1)
		var amid := deg_to_rad(45.0 + 45.0 * k)
		var bp := c + Vector2(cos(amid), sin(amid)) * 20.0
		_brazier(Vector3(bp.x, 0.0, bp.y), 1.3)
	# tiered central tomb
	_static_cyl(11.0, 0.5, Vector3(0.0, 0.25, -80.0), _cm_stone)
	_static_cyl(8.0, 0.5, Vector3(0.0, 0.7, -80.0), _cm_stone)
	_static_cyl(5.0, 0.6, Vector3(0.0, 1.2, -80.0), _cm_stone)
	_sarcophagus(Vector3(0.0, 1.5, -80.0), 0.0, 2.0)
	# grand altar against the north wall
	_altar(Vector3(0.0, 0.0, -106.0))
	# bone walls on the closed sides, hanging chains, rubble
	for kk in [0, 2, 4, 5, 6]:
		var a0 := deg_to_rad(22.5 + 45.0 * kk)
		var a1 := deg_to_rad(22.5 + 45.0 * (kk + 1))
		var va := c + Vector2(cos(a0), sin(a0)) * 31.0
		var vb := c + Vector2(cos(a1), sin(a1)) * 31.0
		if kk == 4 or kk == 6:
			# the two north flanks have doors now: bones either side of them
			var mid := (va + vb) * 0.5
			var u := (vb - va).normalized()
			_loculi_diag(va, mid - u * 3.6, 0.5, 4)
			_loculi_diag(mid + u * 3.6, vb, 0.5, 4)
		else:
			_loculi_diag(va, vb, 0.5, 4)
	for ch in [Vector3(-14.0, 0.0, -66.0), Vector3(14.0, 0.0, -66.0), Vector3(-14.0, 0.0, -94.0), Vector3(14.0, 0.0, -94.0)]:
		_deco_cyl(0.06, 9.0, ch + Vector3(0.0, 11.0, 0.0), _cm_dark)
	for bp in [Vector3(-18.0, 0.0, -72.0), Vector3(20.0, 0.0, -88.0), Vector3(-8.0, 0.0, -98.0), Vector3(10.0, 0.0, -62.0)]:
		_bone_pile(bp, randf_range(1.0, 1.5))
	_rib_arch(0.0, -80.0, 56.0, 13.0, 5.0, true, _cm_stone)
	_rib_arch(0.0, -80.0, 56.0, 13.0, 5.0, false, _cm_stone)

# The tunnels: two straight entry passages, two short straight links to the flank
# chambers, and two long winding passages down to the crypt — a looping network.
func _cata_tunnels() -> void:
	var m := _cm_stone
	_corridor(Vector2(-6.0, 96.0), Vector2(-6.0, 81.0), 5.0, 6.0, m)      # T1 entry
	_corridor(Vector2(6.0, 96.0), Vector2(6.0, 81.0), 5.0, 6.0, m)        # T2 entry
	# a pier up to the lintel between the two tunnel mouths, so the rotunda's wide
	# south door opens into the tunnels only, not the unroofed gap between them
	_solid_box(Vector3(5.2, 4.6, 1.6), Vector3(0.0, 2.3, 81.1), Vector3.ZERO, m)
	_corridor(Vector2(-23.1, 58.0), Vector2(-34.0, 58.0), 6.0, 6.0, m)    # T3 rotunda→ossuary
	_corridor(Vector2(23.1, 58.0), Vector2(34.0, 58.0), 6.0, 6.0, m)      # T4 rotunda→hall
	_corridor_path([Vector2(-50.0, 42.0), Vector2(-52.0, 6.0), Vector2(-54.0, -36.0), Vector2(-42.0, -66.0), Vector2(-32.0, -80.0)], 6.0, 6.0, m)   # T6 winding west
	_corridor_path([Vector2(50.0, 24.0), Vector2(52.0, 6.0), Vector2(54.0, -36.0), Vector2(42.0, -66.0), Vector2(32.0, -80.0)], 6.0, 6.0, m)        # T7 winding east
	# the winding passages come into the crypt slantwise, and each one's outer wall
	# stopped 4.6 m short of the crypt's flank: a return wall closes the gap, or you
	# could step round the jamb and out into the dark between the chambers
	for sx in [-1.0, 1.0]:
		_wall2(Vector2(sx * 35.0, -84.1), Vector2(sx * 29.0, -84.1), 0.0, 6.0, 1.4, m)
	# torches lining the tunnels
	for p in [Vector3(-6.0, 4.0, 88.0), Vector3(6.0, 4.0, 88.0), Vector3(-28.0, 4.0, 58.0), Vector3(28.0, 4.0, 58.0),
			Vector3(-52.0, 4.0, 20.0), Vector3(-53.0, 4.0, -20.0), Vector3(-48.0, 4.0, -52.0),
			Vector3(52.0, 4.0, 20.0), Vector3(53.0, 4.0, -20.0), Vector3(48.0, 4.0, -52.0)]:
		_torch(p)

# ── The deep warren ─────────────────────────────────────────────────────────
# Past the crypt the catacombs go on, older and narrower: a long passage down
# each flank (out of the ossuary and the hypostyle), two more out of the
# crypt's north faces, and between them a dry cistern, a bone chapel, a
# charnel crossroads, the drowned yard (a sunken graveyard open to the storm,
# the one place down here with sky over it), a gravediggers' lodge, a maze of
# narrow ways, a collapsed gallery and, at the far end, the founders'
# sepulchre. Seventeen tunnels knot them together, so every room has two or
# more ways in and a hunt runs in loops rather than down a corridor.
const CATA_TW := 4.4      # a deep-warren tunnel's clear width (the doors are 5)
const CATA_TH := 5.0      # ...and its height (the doors' lintels sit at 4.6)

func _cata_deep() -> void:
	_cm_wet = _tex_surf(Tex.blocks(514, Color(0.42, 0.42, 0.43), Color(0.27, 0.27, 0.28), 3, 2, 0.12, 0.07, 0.35, 0.5), 0.5, 0.0, 1.0)
	_cm_wet.roughness = 0.45                # (rain-wet: the map's roughness scaled down)
	_cata_cistern()
	_cata_chapel()
	_cata_cross()
	_cata_graveyard()
	_cata_lodge()
	_cata_maze()
	_cata_collapse()
	_cata_sepulchre()
	var s := _cm_stone
	var b := _cm_brick
	# the two long flank passages, out of the ossuary and the hypostyle
	_tunnel([Vector2(-70.75, 52.0), Vector2(-78.0, 52.0), Vector2(-86.0, 44.0), Vector2(-87.0, 20.0), Vector2(-84.0, -4.0),
		Vector2(-88.0, -30.0), Vector2(-85.0, -56.0), Vector2(-80.0, -76.0), Vector2(-70.0, -88.0), Vector2(-66.0, -95.0), Vector2(-66.0, -103.25)], b)
	_tunnel([Vector2(66.75, 42.0), Vector2(74.0, 42.0), Vector2(82.0, 34.0), Vector2(86.0, 10.0), Vector2(84.0, -16.0),
		Vector2(87.0, -44.0), Vector2(84.0, -70.0), Vector2(74.0, -86.0), Vector2(66.0, -95.0), Vector2(66.0, -103.25)], b)
	# out of the crypt's north faces (square to them) to the cistern and the chapel
	_tunnel([Vector2(-21.47, -101.47), Vector2(-25.7, -105.7), Vector2(-36.0, -112.0), Vector2(-45.25, -112.0)], s, 5.0)
	_tunnel([Vector2(21.47, -101.47), Vector2(25.7, -105.7), Vector2(36.0, -112.0), Vector2(45.25, -112.0)], s, 5.0)
	# the charnel cross out to both of them, and down to the yard
	_tunnel([Vector2(-8.75, -143.0), Vector2(-16.0, -143.0), Vector2(-26.0, -145.0), Vector2(-36.0, -140.0), Vector2(-45.25, -140.0)], s)
	_tunnel([Vector2(8.75, -143.0), Vector2(16.0, -143.0), Vector2(26.0, -145.0), Vector2(36.0, -140.0), Vector2(45.25, -140.0)], s)
	_tunnel([Vector2(0.0, -150.75), Vector2(0.0, -156.0), Vector2(-4.0, -163.0), Vector2(3.0, -172.0), Vector2(0.0, -179.0), Vector2(0.0, -185.25)], b)
	# the cistern and the chapel down to the yard's side gates
	_tunnel([Vector2(-61.0, -152.75), Vector2(-61.0, -160.0), Vector2(-57.0, -176.0), Vector2(-50.0, -192.0), Vector2(-44.0, -206.0), Vector2(-32.75, -206.0)], s)
	_tunnel([Vector2(60.0, -152.75), Vector2(60.0, -160.0), Vector2(57.0, -176.0), Vector2(50.0, -192.0), Vector2(44.0, -206.0), Vector2(32.75, -206.0)], s)
	# the chapel to the collapsed gallery
	_tunnel([Vector2(70.0, -152.75), Vector2(70.0, -164.0), Vector2(74.0, -180.0), Vector2(74.0, -199.25)], b)
	# the cistern's long way round the west to the maze: narrower, the oldest dig
	_tunnel([Vector2(-76.75, -140.0), Vector2(-84.0, -140.0), Vector2(-88.0, -152.0), Vector2(-86.0, -176.0), Vector2(-89.0, -200.0),
		Vector2(-84.0, -218.0), Vector2(-81.75, -226.0), Vector2(-81.75, -235.25)], b, 3.8)
	# the yard to the lodge, the lodge to the sepulchre
	_tunnel([Vector2(0.0, -236.75), Vector2(0.0, -251.25)], s)
	_tunnel([Vector2(0.0, -266.75), Vector2(0.0, -281.25)], s)
	# the lodge out to the maze and to the gallery
	_tunnel([Vector2(-7.75, -259.0), Vector2(-16.0, -259.0), Vector2(-27.0, -264.0), Vector2(-37.0, -260.75), Vector2(-45.25, -260.75)], b)
	_tunnel([Vector2(7.75, -259.0), Vector2(16.0, -259.0), Vector2(28.0, -254.0), Vector2(40.0, -262.0), Vector2(52.0, -258.0), Vector2(61.25, -258.0)], b)
	# the maze and the gallery round to the sepulchre's flanks
	_tunnel([Vector2(-45.25, -288.25), Vector2(-39.0, -288.25), Vector2(-33.0, -296.0), Vector2(-26.75, -296.0)], s)
	_tunnel([Vector2(61.25, -292.0), Vector2(52.0, -292.0), Vector2(40.0, -298.0), Vector2(34.0, -296.0), Vector2(26.75, -296.0)], s)

# A deep-warren tunnel along a polyline of (x, z) points, its ends at the outer
# faces of the walls it joins and square to them. Every corner is rounded into
# an arc of short legs; the walls are offset from the line and mitred, so they
# meet at each bend (no gap on the outside of a turn, no stub on the inside),
# and a slab roofs each leg. Then piers and lintels, torches and bones along it.
func _tunnel(pts: Array, mat: StandardMaterial3D, width := CATA_TW, h := CATA_TH) -> void:
	var path := _fillet(pts, 6.0)
	var t := 1.4
	var off := width * 0.5 + t * 0.5
	var n := path.size()
	for side in [-1.0, 1.0]:
		var wp: Array[Vector2] = []
		for i in n:
			wp.append(_miter(path, i, off * side))
		for i in n - 1:
			var u := (wp[i + 1] - wp[i]).normalized()
			_wall2(wp[i] - u * (1.2 if i == 0 else 0.3), wp[i + 1] + u * (1.2 if i == n - 2 else 0.3), 0.0, h, t, mat)
	for i in n - 1:
		var a: Vector2 = path[i]
		var bb: Vector2 = path[i + 1]
		var u := (bb - a).normalized()
		var a2 := a - u * (1.2 if i == 0 else 1.0)
		var b2 := bb + u * (1.2 if i == n - 2 else 1.0)
		var mid := (a2 + b2) * 0.5
		_solid_box(Vector3(a2.distance_to(b2), 1.0, width + t * 2.0 + 0.6), Vector3(mid.x, h + 0.5, mid.y), Vector3(0.0, rad_to_deg(atan2(-u.y, u.x)), 0.0), mat, false)
	_tunnel_dress(path, width, h)

# Where a tunnel wall runs past point i of the path: offset `off` to one side,
# along the bisector at a bend (lengthened so the wall keeps its distance).
static func _miter(path: Array, i: int, off: float) -> Vector2:
	var p: Vector2 = path[i]
	var din: Vector2 = (p - (path[i - 1] as Vector2)).normalized() if i > 0 else ((path[1] as Vector2) - p).normalized()
	var dout: Vector2 = ((path[i + 1] as Vector2) - p).normalized() if i < path.size() - 1 else din
	var nin := Vector2(-din.y, din.x)
	var mv := (nin + Vector2(-dout.y, dout.x)).normalized()
	return p + mv * (off / maxf(mv.dot(nin), 0.5))

# Round each corner of a polyline into an arc of radius up to `r` (shrunk to
# fit the legs either side of it), cut into steps of no more than 15 degrees.
static func _fillet(pts: Array, r: float) -> Array:
	var out := [pts[0]]
	for i in range(1, pts.size() - 1):
		var a: Vector2 = pts[i - 1]
		var p: Vector2 = pts[i]
		var bb: Vector2 = pts[i + 1]
		var d1 := (p - a).normalized()
		var d2 := (bb - p).normalized()
		var ang := absf(d1.angle_to(d2))
		if ang < deg_to_rad(10.0):
			out.append(p)
			continue
		var tl := minf(r * tan(ang * 0.5), minf(a.distance_to(p), p.distance_to(bb)) * 0.45)
		var rr := tl / tan(ang * 0.5)
		var p0 := p - d1 * tl
		var p1 := p + d2 * tl
		var c := p0 + Vector2(-d1.y, d1.x) * (rr * signf(d1.cross(d2)))
		var steps := int(ceil(ang / deg_to_rad(15.0)))
		var a0 := (p0 - c).angle()
		var da := wrapf((p1 - c).angle() - a0, -PI, PI)
		for k in steps + 1:
			out.append(c + Vector2.from_angle(a0 + da * float(k) / float(steps)) * rr)
	out.append(pts[pts.size() - 1])
	return out

# Along a tunnel: a stone frame every few metres (a pier against each wall, a
# lintel across under the roof), a torch every twenty-odd metres from one wall
# then the other, and now and then a heap of bones against the far wall.
func _tunnel_dress(path: Array, width: float, h: float) -> void:
	var along := 0.0
	var rib := 2.5
	var torch := randf_range(6.0, 11.0)
	var bones := randf_range(12.0, 22.0)
	var side := 1.0 if randf() < 0.5 else -1.0
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var bb: Vector2 = path[i + 1]
		var len := a.distance_to(bb)
		var u := (bb - a) / len
		var nrm := Vector2(-u.y, u.x)
		var rot := Vector3(0.0, rad_to_deg(atan2(-u.y, u.x)), 0.0)
		while rib < along + len:
			var p := a + u * (rib - along)
			for sd in [-1.0, 1.0]:
				var q: Vector2 = p + nrm * (sd * (width * 0.5 - 0.18))
				_deco(Vector3(0.55, h, 0.4), Vector3(q.x, h * 0.5, q.y), _cm_stone, rot)
			_deco(Vector3(0.55, 0.42, width), Vector3(p.x, h - 0.21, p.y), _cm_stone, rot)
			rib += 7.5
		while torch < along + len:
			var q2 := a + u * (torch - along) + nrm * (side * (width * 0.5 - 0.3))
			var tp := Vector3(q2.x, 3.1, q2.y)
			_orn(tp, Vector3(nrm.x, 0.0, nrm.y) * side, Vector3.ZERO, [], _torch.bind(tp, 13.0))
			side = -side
			torch += 21.0
		while bones < along + len:
			var q3 := a + u * (bones - along) + nrm * (-side * (width * 0.5 - 0.7))
			_bone_pile(Vector3(q3.x, 0.0, q3.y), randf_range(0.6, 0.9))
			bones += randf_range(18.0, 34.0)
		along += len

# The well of bones: a brick-vaulted cistern long dry, a broad well-head in the
# middle choked to the brim with bones under a winch, four great piers holding
# the vault and the dry channels that once ran to it across the floor.
func _cata_cistern() -> void:
	_room_box(-76.0, -46.0, -152.0, -104.0, 0.0, 10.0, {"E": [[-112.0, 5.0], [-140.0, 5.0]], "N": [[-66.0, 5.0]], "S": [[-61.0, 5.0]], "W": [[-140.0, 5.0]]}, _cm_brick, _cm_stone)
	var c := Vector3(-61.0, 0.0, -128.0)
	_deco(Vector3(0.7, 0.02, 46.0), c + Vector3(0.0, 0.012, 0.0), _cm_dark)     # the channels, under everything
	_deco(Vector3(28.0, 0.02, 0.7), c + Vector3(0.0, 0.012, 0.0), _cm_dark)
	_static_cyl(3.6, 1.1, c + Vector3(0.0, 0.55, 0.0), _cm_stone)
	_deco_cyl(3.0, 0.06, c + Vector3(0.0, 1.12, 0.0), _cm_dark)
	for i in 16:
		var a := TAU * float(i) / 16.0 + randf() * 0.3
		var r := randf_range(0.3, 2.5)
		_deco(Vector3(randf_range(0.6, 1.2), 0.15, 0.15), c + Vector3(cos(a) * r, 1.2 + randf() * 0.18, sin(a) * r), _cm_bone, Vector3(randf_range(-15.0, 15.0), randf_range(0.0, 180.0), 0.0))
	for k in 6:
		_deco(Vector3(0.36, 0.36, 0.36), c + Vector3(randf_range(-1.8, 1.8), 1.36, randf_range(-1.8, 1.8)), _cm_bone)
	for sx in [-1.0, 1.0]:
		_solid_box(Vector3(0.4, 3.8, 0.4), c + Vector3(sx * 3.9, 1.9, 0.0), Vector3.ZERO, _mat_wood)
	_deco(Vector3(8.4, 0.35, 0.35), c + Vector3(0.0, 3.8, 0.0), _mat_wood)
	_deco_cyl(0.03, 2.5, c + Vector3(0.0, 2.5, 0.0), _cm_dark)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_cata_column(c + Vector3(sx * 8.0, 0.0, sz * 12.0), 10.0, 1.1)
	for z in [-112.0, -122.0, -134.0, -144.0]:
		_rib_arch(c.x, z, 30.0, 6.2, 3.4, true, _cm_brick)
	_loculi(false, -76.0, -151.0, -142.8, 0.5, 3, 1.0)
	_loculi(false, -76.0, -137.2, -105.0, 0.5, 3, 1.0)
	_loculi(false, -46.0, -137.2, -114.8, 0.5, 3, -1.0)
	_bone_pile(Vector3(-73.0, 0.0, -107.0), 1.2)
	_bone_pile(Vector3(-49.0, 0.0, -149.0), 1.1)
	_brazier(Vector3(-71.0, 0.0, -116.0), 1.0)
	_brazier(Vector3(-51.0, 0.0, -128.0), 1.0)
	_torch(Vector3(-61.0, 4.0, -150.9), 16.0)

# The bone chapel: a long brick nave built inside of skulls and long-bones,
# benches facing a bone altar at its east end, two chandeliers of bone hung
# down its length.
func _cata_chapel() -> void:
	_room_box(46.0, 76.0, -152.0, -104.0, 0.0, 10.0, {"W": [[-112.0, 5.0], [-140.0, 5.0]], "N": [[66.0, 5.0]], "S": [[60.0, 5.0], [70.0, 5.0]]}, _cm_brick, _cm_stone)
	_altar(Vector3(71.5, 0.0, -128.0))
	for row in 7:
		for k in 11:
			_deco(Vector3(0.34, 0.34, 0.34), Vector3(75.08, 2.3 + float(row) * 0.5, -133.0 + float(k) + (0.5 if row % 2 == 1 else 0.0)), _cm_bone)
	_deco(Vector3(0.3, 4.4, 0.5), Vector3(75.0, 4.6, -128.0), _cm_bone)     # a cross of long-bones over it all
	_deco(Vector3(0.3, 0.5, 2.6), Vector3(75.0, 5.6, -128.0), _cm_bone)
	for bx in [52.0, 55.2, 58.4, 61.6]:
		for bz in [-119.5, -136.5]:
			# one block of collision, seat and back together: a bare seat-top was a
			# sliver of walkable navmesh that broke the map's edge merging
			_fk.collide_box(Vector3(0.74, 1.12, 9.0), Transform3D(Basis.IDENTITY, Vector3(bx - 0.07, 0.56, bz)))
			_deco(Vector3(0.6, 0.5, 9.0), Vector3(bx, 0.25, bz), _mat_wood)
			_deco(Vector3(0.14, 0.62, 9.0), Vector3(bx - 0.32, 0.81, bz), _mat_wood)
	for cz in [-118.0, -138.0]:
		var cc := Vector3(60.0, 7.0, cz)
		_deco_cyl(0.04, 3.0, cc + Vector3(0.0, 1.5, 0.0), _cm_dark)
		for i in 10:
			var a := TAU * float(i) / 10.0
			_deco(Vector3(0.9, 0.12, 0.12), cc + Vector3(cos(a), 0.0, sin(a)) * 1.3, _cm_bone, Vector3(0.0, 90.0 - rad_to_deg(a), 0.0))
			_deco(Vector3(0.28, 0.28, 0.28), cc + Vector3(cos(a) * 1.3, -0.35, sin(a) * 1.3), _cm_bone)
		_omni(cc + Vector3(0.0, -0.6, 0.0), Color(1.0, 0.64, 0.32), 15.0, 2.6)
		_deco(Vector3(0.5, 0.3, 0.5), cc + Vector3(0.0, -0.2, 0.0), _pent_glow(Color(1.0, 0.6, 0.25), 2.0))
	for z in [-110.0, -122.0, -134.0, -146.0]:
		_rib_arch(61.0, z, 30.0, 6.2, 3.4, true, _cm_brick)
	_loculi(false, 46.0, -151.0, -142.8, 0.5, 4, 1.0)
	_loculi(false, 46.0, -137.2, -114.8, 0.5, 4, 1.0)
	_loculi(true, -104.0, 47.0, 63.2, 0.5, 4, -1.0)
	_loculi(true, -104.0, 68.8, 75.0, 0.5, 4, -1.0)
	_loculi(true, -152.0, 47.0, 57.2, 0.5, 4, 1.0)
	_loculi(true, -152.0, 72.8, 75.0, 0.5, 4, 1.0)
	_bone_pile(Vector3(48.5, 0.0, -149.5), 1.3)
	_bone_pile(Vector3(73.5, 0.0, -106.5), 1.3)
	_brazier(Vector3(50.0, 0.0, -125.0), 1.0)
	_brazier(Vector3(50.0, 0.0, -131.0), 1.0)

# The charnel cross: a low square vault where three ways meet, a bone altar
# against its blind back wall and skulls stacked in the wall above it.
func _cata_cross() -> void:
	_room_box(-8.0, 8.0, -150.0, -136.0, 0.0, 7.0, {"W": [[-143.0, 5.0]], "E": [[-143.0, 5.0]], "S": [[0.0, 5.0]]}, _cm_stone, _cm_stone)
	_altar(Vector3(0.0, 0.0, -138.6))
	_loculi(true, -136.0, -7.6, 7.6, 2.4, 2, -1.0)
	_bone_pile(Vector3(-6.0, 0.0, -138.0), 1.1)
	_bone_pile(Vector3(6.0, 0.0, -138.0), 1.1)
	_torch(Vector3(-7.0, 3.4, -148.8), 14.0)
	_torch(Vector3(7.0, 3.4, -148.8), 14.0)

# The gravediggers' lodge: a cramped brick room where four ways cross between
# the yard and the sepulchre, coffins stacked ready in its corners, their
# shovels against the walls, a lantern burning.
func _cata_lodge() -> void:
	_room_box(-7.0, 7.0, -266.0, -252.0, 0.0, 7.0, {"N": [[0.0, 5.0]], "S": [[0.0, 5.0]], "W": [[-259.0, 5.0]], "E": [[-259.0, 5.0]]}, _cm_brick, _cm_stone)
	for corner: Vector2 in [Vector2(-4.6, -254.0), Vector2(4.6, -254.0), Vector2(-4.6, -264.0), Vector2(4.6, -264.0)]:
		for k in 2 + randi() % 2:
			_solid_box(Vector3(2.0, 0.55, 0.75), Vector3(corner.x, 0.28 + float(k) * 0.56, corner.y), Vector3(0.0, randf_range(-6.0, 6.0), 0.0), _mat_wood)
	for sp: Vector3 in [Vector3(-6.05, 1.0, -256.0), Vector3(6.05, 1.0, -262.5), Vector3(2.8, 1.0, -252.95)]:
		_deco(Vector3(0.06, 1.8, 0.06), sp + Vector3(0.0, 0.1, 0.0), _mat_wood, Vector3(0.0, 0.0, 8.0))
		_deco(Vector3(0.3, 0.4, 0.04), sp + Vector3(0.12, -0.9, 0.0), _mat_metal, Vector3(0.0, 0.0, 8.0))
	_torch(Vector3(0.0, 5.4, -259.0), 12.0)

# The maze: the oldest dig, a block of narrow brick ways under one low vault.
# A fixed warren (its own seed, so it is the same maze every visit): a spanning
# tree carved through a grid of cells, then a quarter of the walls left over
# knocked through, so it loops back on itself instead of dead-ending you.
func _cata_maze() -> void:
	var x0 := -90.0
	var z0 := -296.5
	var cs := 5.5
	var nx := 8
	var nz := 11
	_room_box(x0, x0 + cs * nx, z0, z0 + cs * nz, 0.0, 6.0, {"N": [[x0 + cs * 1.5, 5.0]], "E": [[z0 + cs * 6.5, 5.0], [z0 + cs * 1.5, 5.0]]}, _cm_brick, _cm_stone)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1717
	var open := {}
	var seen := {Vector2i(1, nz - 1): true}
	var stack: Array[Vector2i] = [Vector2i(1, nz - 1)]
	while not stack.is_empty():
		var cur: Vector2i = stack[stack.size() - 1]
		var nbrs: Array[Vector2i] = []
		for dv: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb := cur + dv
			if nb.x >= 0 and nb.x < nx and nb.y >= 0 and nb.y < nz and not seen.has(nb):
				nbrs.append(nb)
		if nbrs.is_empty():
			stack.pop_back()
			continue
		var nxt: Vector2i = nbrs[rng.randi() % nbrs.size()]
		seen[nxt] = true
		open[[mini(cur.x, nxt.x), mini(cur.y, nxt.y), cur.y == nxt.y]] = true
		stack.append(nxt)
	for j in nz:
		for i in nx:
			if i < nx - 1 and not open.has([i, j, true]) and rng.randf() > 0.25:
				_seg_solid(false, x0 + cs * float(i + 1), z0 + cs * float(j), z0 + cs * float(j + 1), 0.0, 6.0, 1.0, _cm_brick)
			if j < nz - 1 and not open.has([i, j, false]) and rng.randf() > 0.25:
				_seg_solid(true, z0 + cs * float(j + 1), x0 + cs * float(i), x0 + cs * float(i + 1), 0.0, 6.0, 1.0, _cm_brick)
	for j in range(1, nz):
		for i in range(1, nx):
			_solid_box(Vector3(1.0, 6.0, 1.0), Vector3(x0 + cs * float(i), 3.0, z0 + cs * float(j)), Vector3.ZERO, _cm_brick)
	for cell: Vector2i in [Vector2i(1, 9), Vector2i(4, 9), Vector2i(6, 7), Vector2i(2, 6), Vector2i(5, 5), Vector2i(0, 3), Vector2i(3, 3), Vector2i(6, 1), Vector2i(1, 0), Vector2i(4, 1)]:
		_torch(Vector3(x0 + cs * (float(cell.x) + 0.5), 4.8, z0 + cs * (float(cell.y) + 0.5)), 9.0)
	for cell: Vector2i in [Vector2i(0, 8), Vector2i(7, 9), Vector2i(3, 5), Vector2i(7, 3), Vector2i(2, 1)]:
		_bone_pile(Vector3(x0 + cs * (float(cell.x) + 0.5), 0.0, z0 + cs * (float(cell.y) + 0.5)), 1.0)

# The collapsed gallery: a long pillared hall whose vault came down in the
# middle. Its columns there lie where they fell across mounds of rubble, with
# broken slabs still hanging from what held overhead; the way through is down
# either side of the fall.
func _cata_collapse() -> void:
	_room_box(62.0, 86.0, -300.0, -200.0, 0.0, 9.0, {"N": [[74.0, 5.0]], "W": [[-258.0, 5.0], [-292.0, 5.0]]}, _cm_stone, _cm_stone)
	for zi in range(9):
		var z := -210.0 - 10.0 * float(zi)
		for sx in [67.0, 81.0]:
			if z <= -240.0 and z >= -260.0:
				# down, across the rubble, and broken in two
				var ang := randf_range(-0.5, 0.5) + (PI * 0.5 if sx > 74.0 else -PI * 0.5)
				var fb := Basis(Vector3.UP, ang) * Basis(Vector3.FORWARD, PI * 0.5)
				_fk.cyl(0.8, 0.8, 4.0, Transform3D(fb, Vector3(sx + cos(ang) * 2.2 * signf(74.0 - sx), 0.8, z - sin(ang) * 2.2)), _cm_stone, true, 12)
				_static_cyl(0.8, 1.6, Vector3(sx, 0.8, z), _cm_stone)
			else:
				_cata_column(Vector3(sx, 0.0, z), 9.0, 0.8)
	# the fall: rubble heaped down the middle of the hall, highest at its heart
	for k in 26:
		var p := Vector3(74.0 + randf_range(-5.0, 5.0), 0.0, -250.0 + randf_range(-11.0, 11.0))
		var hgt := lerpf(2.6, 0.5, clampf(Vector2(p.x - 74.0, (p.z + 250.0) * 0.5).length() / 6.0, 0.0, 1.0))
		_solid_box(Vector3(randf_range(1.4, 3.2), hgt, randf_range(1.4, 3.2)), p + Vector3(0.0, hgt * 0.5, 0.0), Vector3(randf_range(-8.0, 8.0), randf_range(0.0, 90.0), randf_range(-8.0, 8.0)), _cm_stone)
	for k in 7:
		_deco(Vector3(randf_range(2.0, 4.0), 0.5, randf_range(1.5, 3.0)), Vector3(74.0 + randf_range(-5.0, 5.0), randf_range(6.8, 8.2), -250.0 + randf_range(-9.0, 9.0)), _cm_stone, Vector3(randf_range(-35.0, 35.0), randf_range(0.0, 90.0), randf_range(-35.0, 35.0)))
	_loculi(false, 86.0, -299.0, -201.0, 0.5, 3, -1.0)
	_loculi(false, 62.0, -289.2, -260.8, 0.5, 3, 1.0)
	_loculi(false, 62.0, -255.2, -201.0, 0.5, 3, 1.0)
	for z in [-215.0, -235.0, -265.0, -285.0]:
		_torch(Vector3(84.9, 3.6, z), 15.0)
	_torch(Vector3(63.1, 3.6, -225.0), 15.0)
	_torch(Vector3(63.1, 3.6, -275.0), 15.0)

# The founders' sepulchre at the very end of the warren: a tall hall of two
# colonnades, the founders laid in rows of stone coffins down either side and
# the first of them raised on a stepped dais at the far end.
func _cata_sepulchre() -> void:
	_room_box(-26.0, 26.0, -326.0, -282.0, 0.0, 12.0, {"N": [[0.0, 5.0]], "W": [[-296.0, 5.0]], "E": [[-296.0, 5.0]]}, _cm_stone, _cm_stone)
	for z in [-290.0, -300.0, -310.0]:
		for sx in [-9.0, 9.0]:
			_cata_column(Vector3(sx, 0.0, z), 12.0, 1.0)
	for z in [-291.5, -301.0, -307.5, -314.0, -320.5]:
		for sx in [-17.5, 17.5]:
			_sarcophagus(Vector3(sx, 0.0, z), 0.0, 1.0)
	_static_cyl(6.5, 0.5, Vector3(0.0, 0.25, -318.0), _cm_stone)
	_static_cyl(4.8, 0.5, Vector3(0.0, 0.75, -318.0), _cm_stone)
	_sarcophagus(Vector3(0.0, 1.0, -318.0), 0.0, 1.8)
	for sx in [-3.6, 3.6]:
		for sz in [-3.6, 3.6]:
			_deco_cyl(0.22, 6.0, Vector3(sx, 4.0, -318.0 + sz), _cm_stone)
	_deco(Vector3(8.4, 0.5, 8.4), Vector3(0.0, 7.2, -318.0), _cm_stone)
	_deco(Vector3(7.6, 0.4, 7.6), Vector3(0.0, 7.6, -318.0), _cm_bone)
	_brazier(Vector3(-6.0, 0.0, -310.0), 1.2)
	_brazier(Vector3(6.0, 0.0, -310.0), 1.2)
	for z in [-288.0, -298.0, -308.0, -318.0]:
		_rib_arch(0.0, z, 52.0, 8.0, 4.0, true, _cm_stone)
	_loculi(true, -326.0, -25.0, 25.0, 0.5, 4, 1.0)
	_loculi(false, -26.0, -325.0, -298.8, 0.5, 4, 1.0)
	_loculi(false, -26.0, -293.2, -283.0, 0.5, 4, 1.0)
	_loculi(false, 26.0, -325.0, -298.8, 0.5, 4, -1.0)
	_loculi(false, 26.0, -293.2, -283.0, 0.5, 4, -1.0)
	_loculi(true, -282.0, -25.0, -2.8, 0.5, 4, -1.0)
	_loculi(true, -282.0, 2.8, 25.0, 0.5, 4, -1.0)
	for p: Vector3 in [Vector3(-13.0, 4.0, -324.9), Vector3(13.0, 4.0, -324.9), Vector3(-24.9, 4.0, -310.0), Vector3(24.9, 4.0, -310.0), Vector3(-12.0, 4.0, -283.1), Vector3(12.0, 4.0, -283.1)]:
		_torch(p, 18.0)

# The drowned yard: a sunken churchyard at the bottom of a shaft of masonry
# twenty-two metres deep, the one place in the warren open to the sky. Rain
# falls the whole height of it into the mud between the graves and lightning
# whitens it now and then. A gate in each wall; a stepped cross where its two
# paths meet; two family tombs, dead trees, iron lamps along the paths.
func _cata_graveyard() -> void:
	var cz := -211.0
	var wet := _cm_wet
	var mud := _surf(Color(0.2, 0.16, 0.125), 0.55, 0.0, 0.25)
	var grass := _surf(Color(0.15, 0.18, 0.1), 0.8, 0.0, 0.3)
	var flags := _tex_surf(Tex.blocks(515, Color(0.3, 0.29, 0.28), Color(0.19, 0.18, 0.17), 4, 3, 0.2, 0.07, 0.5, 0.35), 0.4, 0.0, 1.0)
	flags.roughness = 0.3
	var bark := _surf(Color(0.1, 0.085, 0.075), 0.9, 0.0, 0.5)
	var iron := _surf(Color(0.07, 0.07, 0.08), 0.45, 0.8, 0.4)
	var puddle := Build.mat({albedo_color = Color(0.04, 0.045, 0.055), roughness = 0.02, metallic_specular = 0.8})
	# the shaft: four walls the whole height of the warren, a gate in each
	var h := 22.0
	_arch_run(true, -186.0, -32.75, 32.75, 0.0, h, 1.5, wet, [[0.0, 5.0]], 5.0)
	_arch_run(true, -236.0, -32.75, 32.75, 0.0, h, 1.5, wet, [[0.0, 5.0]], 5.0)
	_arch_run(false, -32.0, -236.0, -186.0, 0.0, h, 1.5, wet, [[-206.0, 5.0]], 5.0)
	_arch_run(false, 32.0, -236.0, -186.0, 0.0, h, 1.5, wet, [[-206.0, 5.0]], 5.0)
	# pilasters up the inside of it, two string courses and a cornice
	for a in [-28.0, -20.0, -12.0, 12.0, 20.0, 28.0]:
		for zf in [-187.1, -234.9]:
			_solid_box(Vector3(1.2, h, 0.7), Vector3(a, h * 0.5, zf), Vector3.ZERO, wet)
	for a in [-230.0, -222.0, -214.0, -198.0, -190.0]:
		for xf in [-30.9, 30.9]:
			_solid_box(Vector3(0.7, h, 1.2), Vector3(xf, h * 0.5, a), Vector3.ZERO, wet)
	for y in [7.0, 15.0, 21.4]:
		var sz := 0.6 if y > 20.0 else 0.4
		_deco(Vector3(62.6, sz, sz), Vector3(0.0, y, -186.95), wet)
		_deco(Vector3(62.6, sz, sz), Vector3(0.0, y, -235.05), wet)
		_deco(Vector3(sz, sz, 48.6), Vector3(-31.05, y, cz), wet)
		_deco(Vector3(sz, sz, 48.6), Vector3(31.05, y, cz), wet)
	# the ground: mud, patches of rank grass, two flagged paths crossing, puddles
	_deco(Vector3(62.6, 0.04, 48.6), Vector3(0.0, 0.02, cz), mud)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4141
	for k in 18:
		_deco(Vector3(rng.randf_range(2.0, 5.5), 0.05, rng.randf_range(1.5, 4.0)), Vector3(rng.randf_range(-28.0, 28.0), 0.03, cz + rng.randf_range(-22.0, 22.0)), grass, Vector3(0.0, rng.randf_range(0.0, 180.0), 0.0))
	_deco(Vector3(3.2, 0.06, 48.6), Vector3(0.0, 0.05, cz), flags)
	_deco(Vector3(62.6, 0.06, 3.2), Vector3(0.0, 0.05, -206.0), flags)
	for k in 14:
		_deco(Vector3(rng.randf_range(1.2, 3.6), 0.01, rng.randf_range(0.8, 2.6)), Vector3(rng.randf_range(-27.0, 27.0), 0.085, cz + rng.randf_range(-21.0, 21.0)), puddle, Vector3(0.0, rng.randf_range(0.0, 180.0), 0.0))
	# the stepped cross where the paths meet, candles guttering at its foot
	var mc := Vector3(0.0, 0.0, -206.0)
	_solid_box(Vector3(5.0, 0.5, 5.0), mc + Vector3(0.0, 0.25, 0.0), Vector3.ZERO, wet)
	_solid_box(Vector3(3.6, 0.5, 3.6), mc + Vector3(0.0, 0.75, 0.0), Vector3.ZERO, wet)
	_solid_box(Vector3(1.9, 2.4, 1.9), mc + Vector3(0.0, 2.2, 0.0), Vector3.ZERO, wet)
	_deco(Vector3(0.6, 5.2, 0.6), mc + Vector3(0.0, 6.0, 0.0), wet)
	_deco(Vector3(2.9, 0.6, 0.6), mc + Vector3(0.0, 7.4, 0.0), wet)
	for k in 7:
		var a := TAU * float(k) / 7.0
		_deco_cyl(0.05, rng.randf_range(0.15, 0.35), mc + Vector3(cos(a) * 1.3, 1.1, sin(a) * 1.3), _cm_bone)
	_omni(mc + Vector3(0.0, 1.6, 0.0), Color(1.0, 0.7, 0.38), 7.0, 1.6)
	# the graves, the family tombs, the trees and the lamps
	var keep_out := [Rect2(-26.0, -230.0, 12.0, 12.0), Rect2(14.0, -202.0, 12.0, 12.0),
		Rect2(-14.5, -233.5, 5.0, 5.0), Rect2(11.5, -193.5, 5.0, 5.0), Rect2(23.5, -233.5, 5.0, 5.0),
		Rect2(-24.5, -203.5, 15.0, 15.0), Rect2(9.5, -229.5, 15.0, 15.0)]     # where the drop pod comes down (POD_SITES)
	_grave_rows(wet, mud, keep_out, rng)
	_grave_tomb(Vector3(-20.0, 0.0, -224.0), 1.0, wet, iron)
	_grave_tomb(Vector3(20.0, 0.0, -196.0), -1.0, wet, iron)
	for tp: Vector3 in [Vector3(-12.0, 0.0, -231.0), Vector3(14.0, 0.0, -191.0), Vector3(26.0, 0.0, -231.0)]:
		_dead_tree(tp, bark, rng)
	for lp: Vector3 in [Vector3(2.4, 0.0, -194.0), Vector3(-2.4, 0.0, -219.0), Vector3(14.0, 0.0, -203.6), Vector3(-15.0, 0.0, -208.4)]:
		_fk.cyl(0.07, 0.05, 3.4, Transform3D(Basis.IDENTITY, lp + Vector3(0.0, 1.7, 0.0)), iron, true, 8)
		_deco(Vector3(0.34, 0.5, 0.34), lp + Vector3(0.0, 3.55, 0.0), _pent_glow(Color(1.0, 0.68, 0.36), 2.2))
		_deco(Vector3(0.44, 0.08, 0.44), lp + Vector3(0.0, 3.85, 0.0), iron)
		_omni(lp + Vector3(0.0, 3.4, 0.0), Color(1.0, 0.7, 0.4), 10.0, 1.9)
	# up on the rim, against the sky: an iron railing round the shaft's mouth
	for k in 41:
		var t := -32.0 + 1.6 * float(k)
		for p: Vector3 in [Vector3(t, 22.0, -186.0), Vector3(t, 22.0, -236.0)]:
			_deco_cyl(0.035, 1.3, p + Vector3(0.0, 0.65, 0.0), iron)
	for k in 32:
		var t2 := -236.0 + 1.6 * float(k)
		for p: Vector3 in [Vector3(-32.0, 22.0, t2), Vector3(32.0, 22.0, t2)]:
			_deco_cyl(0.035, 1.3, p + Vector3(0.0, 0.65, 0.0), iron)
	_deco(Vector3(64.0, 0.06, 0.06), Vector3(0.0, 23.25, -186.0), iron)
	_deco(Vector3(64.0, 0.06, 0.06), Vector3(0.0, 23.25, -236.0), iron)
	_deco(Vector3(0.06, 0.06, 50.0), Vector3(-32.0, 23.25, cz), iron)
	_deco(Vector3(0.06, 0.06, 50.0), Vector3(32.0, 23.25, cz), iron)
	for tp2: Vector3 in [Vector3(-38.0, 22.5, -190.0), Vector3(36.0, 22.5, -232.0), Vector3(10.0, 22.5, -240.0)]:
		_dead_tree(tp2, bark, rng)
	# the light down the shaft (the storm's: cold, from high over the mouth),
	# shadowed so it falls only where the roof is open, and the rain with it
	_grave_moon = SpotLight3D.new()
	var mp := Vector3(9.0, 54.0, cz + 7.0)
	Build.props(_grave_moon, {
		transform = Transform3D(Basis.looking_at(Vector3(0.0, 0.0, cz) - mp, Vector3(0.0, 0.0, -1.0)), mp),
		light_color = Color(0.58, 0.66, 0.9), light_energy = 6.5, spot_range = 80.0, spot_angle = 44.0,
		spot_attenuation = 0.5, shadow_enabled = true, light_volumetric_fog_energy = 0.5,
	})
	add_child(_grave_moon)
	_grave_rain(Vector3(0.0, 0.0, cz), Vector2(31.0, 24.5))
	# the sky's own light in the yard: cold and even, and only inside the shaft
	# (the probe's box is the yard), where the puddles also take their reflections
	var probe := ReflectionProbe.new()
	Build.props(probe, {
		size = Vector3(63.0, 24.0, 49.0), position = Vector3(0.0, 11.0, cz), box_projection = true,
		ambient_mode = ReflectionProbe.AMBIENT_COLOR, ambient_color = Color(0.42, 0.48, 0.62),
		ambient_color_energy = 1.3,
	})
	add_child(probe)
	var amb := AudioStreamPlayer3D.new()
	Build.props(amb, {
		stream = Sfx._stream("rain"), volume_db = 2.0, unit_size = 24.0, max_distance = 130.0,
		position = Vector3(0.0, 4.0, cz),
	})
	add_child(amb)
	amb.play()

# The yard's graves, row on row either side of its two paths: rounded slabs,
# crosses, the odd obelisk, low kerbed plots, most leaning a little and a few
# far over. A fixed layout (the yard's own seed): the same yard every visit.
func _grave_rows(stone: StandardMaterial3D, mud: StandardMaterial3D, keep_out: Array, rng: RandomNumberGenerator) -> void:
	var z := -233.0
	while z <= -189.0:
		var x := -29.0
		while x <= 29.0:
			var p := Vector2(x + rng.randf_range(-0.3, 0.3), z + rng.randf_range(-0.25, 0.25))
			x += 2.8   # room between the stones for a brute
			var skip := rng.randf() < 0.2 or absf(p.x) < 2.9 or absf(p.y + 206.0) < 2.9
			for r: Rect2 in keep_out:
				if r.has_point(p):
					skip = true
			if not skip:
				_grave(Vector3(p.x, 0.0, p.y), rng, stone, mud)
		z += 3.4

func _grave(p: Vector3, rng: RandomNumberGenerator, stone: StandardMaterial3D, mud: StandardMaterial3D) -> void:
	var lean := Vector3(rng.randf_range(-5.0, 5.0), rng.randf_range(-8.0, 8.0), rng.randf_range(-4.0, 4.0))
	if rng.randf() < 0.12:
		lean.x += 14.0 * (1.0 if rng.randf() < 0.5 else -1.0)
	var b := Basis.from_euler(lean * (PI / 180.0))
	var kind := rng.randf()
	if kind < 0.45:
		var w := rng.randf_range(0.6, 0.85)
		var hh := rng.randf_range(0.8, 1.15)
		_fk.box(Vector3(w, hh, 0.16), Transform3D(b, p + b * Vector3(0.0, hh * 0.5, 0.0)), stone, true, 0.03)
		_fk.cyl(w * 0.5, w * 0.5, 0.16, Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), p + b * Vector3(0.0, hh, 0.0)), stone, false, 14)
	elif kind < 0.7:
		var hh := rng.randf_range(1.1, 1.6)
		_fk.box(Vector3(0.5, 0.2, 0.4), Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.1, 0.0)), stone, false, 0.03)
		_fk.box(Vector3(0.16, hh, 0.16), Transform3D(b, p + b * Vector3(0.0, hh * 0.5, 0.0)), stone, true, 0.02)
		_fk.box(Vector3(0.72, 0.15, 0.15), Transform3D(b, p + b * Vector3(0.0, hh * 0.72, 0.0)), stone, false, 0.02)
	elif kind < 0.8:
		var hh := rng.randf_range(1.6, 2.4)
		_fk.box(Vector3(0.8, 0.4, 0.8), Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.2, 0.0)), stone, true, 0.04)
		_fk.cyl(0.36, 0.22, hh, Transform3D(b, p + Vector3(0.0, 0.4, 0.0) + b * Vector3(0.0, hh * 0.5, 0.0)), stone, true, 4)
	else:
		_fk.box(Vector3(0.7, 0.55, 0.14), Transform3D(b, p + b * Vector3(0.0, 0.275, 0.0)), stone, true, 0.03)
		for sx in [-0.45, 0.45]:
			_fk.box(Vector3(0.12, 0.18, 2.0), Transform3D(Basis.IDENTITY, p + Vector3(sx, 0.09, 1.05)), stone, false, 0.02)
		_fk.box(Vector3(1.02, 0.18, 0.12), Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.09, 2.05)), stone, false, 0.02)
	if rng.randf() < 0.6:
		_fk.box(Vector3(0.8, 0.12, 1.8), Transform3D(Basis(Vector3.UP, deg_to_rad(lean.y)), p + Vector3(0.0, 0.06, 1.1)), mud, false, 0.05, false)

# A family tomb: a little stone house with a pitched roof, two columns and a
# black iron door in its front (`face` +1/-1: which way along z it looks), a
# step up to it and a lamp beside it.
func _grave_tomb(c: Vector3, face: float, stone: StandardMaterial3D, iron: StandardMaterial3D) -> void:
	_solid_box(Vector3(5.0, 4.0, 6.0), c + Vector3(0.0, 2.0, 0.0), Vector3.ZERO, stone)
	for sx in [-1.0, 1.0]:
		_deco(Vector3(3.1, 0.3, 6.7), c + Vector3(sx * 1.3, 4.72, 0.0), stone, Vector3(0.0, 0.0, -sx * 28.0))
	for sz in [-1.0, 1.0]:
		_deco(Vector3(2.65, 2.65, 0.3), c + Vector3(0.0, 4.0, sz * 2.9), stone, Vector3(0.0, 0.0, 45.0))
	var f := c + Vector3(0.0, 0.0, face * 3.0)
	_deco(Vector3(1.6, 2.7, 0.1), f + Vector3(0.0, 1.6, face * 0.03), iron)
	for sx in [-1.7, 1.7]:
		_deco_cyl(0.22, 3.7, f + Vector3(sx, 1.85, face * 0.35), stone)
	_deco(Vector3(4.4, 0.4, 0.8), f + Vector3(0.0, 3.85, face * 0.3), stone)
	_solid_box(Vector3(3.4, 0.16, 1.0), f + Vector3(0.0, 0.08, face * 0.5), Vector3.ZERO, stone)
	_deco(Vector3(0.24, 0.34, 0.24), f + Vector3(1.15, 2.9, face * 0.18), _pent_glow(Color(1.0, 0.66, 0.34), 2.0))
	_omni(f + Vector3(1.15, 2.9, face * 0.6), Color(1.0, 0.68, 0.38), 7.5, 1.5)

# A dead tree: a black trunk, a few limbs reaching up and out from it, twigs
# off the ends of those.
func _dead_tree(p: Vector3, bark: StandardMaterial3D, rng: RandomNumberGenerator) -> void:
	var hh := rng.randf_range(4.5, 6.5)
	_fk.cyl(0.42, 0.22, hh, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p + Vector3(0.0, hh * 0.5, 0.0)), bark, p.y < 1.0, 9)
	for k in 6:
		var a := rng.randf() * TAU
		var tilt := rng.randf_range(0.5, 1.05)
		var ln := rng.randf_range(1.6, 3.0)
		var base := p + Vector3(0.0, hh * rng.randf_range(0.5, 0.95), 0.0)
		var bb := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, tilt)
		_fk.cyl(0.13, 0.05, ln, Transform3D(bb, base + bb * Vector3(0.0, ln * 0.5, 0.0)), bark, false, 6, false)
		var tip := base + bb * Vector3(0.0, ln, 0.0)
		var tb := bb * Basis(Vector3.RIGHT, rng.randf_range(-0.7, 0.7))
		_fk.cyl(0.05, 0.015, ln * 0.55, Transform3D(tb, tip + tb * Vector3(0.0, ln * 0.27, 0.0)), bark, false, 5, false)

# Rain the whole height of the yard's shaft: long streaks falling from just
# under its mouth to the mud, and splashes jumping off the ground under them.
func _grave_rain(c: Vector3, ext: Vector2) -> void:
	var mat := StandardMaterial3D.new()
	Build.props(mat, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.62, 0.7, 0.84, 0.3), billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y,
		distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA,   # a streak past the eye is a white bar, not rain
		distance_fade_min_distance = 0.6, distance_fade_max_distance = 2.4,
	})
	var qm := QuadMesh.new()
	qm.size = Vector2(0.03, 0.8)
	qm.material = mat
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX,
		emission_box_extents = Vector3(ext.x, 0.5, ext.y), direction = Vector3(0.1, -1.0, 0.04), spread = 2.0,
		initial_velocity_min = 24.0, initial_velocity_max = 30.0,
		collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT,   # stopped by the drop pod's hull when it is down here
		gravity = Vector3.ZERO,
	})
	var p := GPUParticles3D.new()
	Build.props(p, {
		amount = 7000, lifetime = 0.85, preprocess = 1.0, process_material = pm, draw_pass_1 = qm,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, position = c + Vector3(0.0, 21.0, 0.0),
		visibility_aabb = AABB(Vector3(-ext.x - 4.0, -24.0, -ext.y - 4.0), Vector3(ext.x * 2.0 + 8.0, 26.0, ext.y * 2.0 + 8.0)),
	})
	p.add_to_group("weather")   # (THE RAIN's downpour pauses the map's own weather)
	add_child(p)
	var sm := StandardMaterial3D.new()
	Build.props(sm, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.72, 0.78, 0.88, 0.32), billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
	})
	var dq := QuadMesh.new()
	dq.size = Vector2(0.05, 0.05)
	dq.material = sm
	var spm := ParticleProcessMaterial.new()
	Build.props(spm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX,
		emission_box_extents = Vector3(ext.x, 0.02, ext.y), direction = Vector3(0.0, 1.0, 0.0), spread = 40.0,
		initial_velocity_min = 0.7, initial_velocity_max = 1.8, gravity = Vector3(0.0, -9.0, 0.0),
		scale_min = 0.6, scale_max = 1.4,
	})
	var sp := GPUParticles3D.new()
	Build.props(sp, {
		amount = 1400, lifetime = 0.3, process_material = spm, draw_pass_1 = dq,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, position = c + Vector3(0.0, 0.12, 0.0),
		visibility_aabb = AABB(Vector3(-ext.x - 1.0, -1.0, -ext.y - 1.0), Vector3(ext.x * 2.0 + 2.0, 3.0, ext.y * 2.0 + 2.0)),
	})
	sp.add_to_group("weather")   # (THE RAIN's downpour pauses the map's own weather)
	add_child(sp)

# Lightning over the drowned yard: the light down its shaft spikes in a double
# flicker and the sky over its mouth flashes with it; the thunder follows,
# loud in the yard and fainter the deeper in the warren you are.
func _grave_lightning() -> void:
	var tw := create_tween()
	tw.tween_property(_grave_moon, "light_energy", 26.0, 0.04)
	tw.tween_property(_grave_moon, "light_energy", 9.0, 0.09)
	tw.tween_property(_grave_moon, "light_energy", 20.0, 0.05)
	tw.tween_property(_grave_moon, "light_energy", _grave_moon_rest, 0.4)
	var tf := create_tween()
	tf.tween_method(_pent_flash, 0.0, 1.0, 0.04)
	tf.tween_method(_pent_flash, 1.0, 0.25, 0.09)
	tf.tween_method(_pent_flash, 0.25, 0.8, 0.05)
	tf.tween_method(_pent_flash, 0.8, 0.0, 0.45)
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var d := p.global_position.distance_to(Vector3(0.0, 0.0, -211.0))
	if d > 160.0:
		return
	var vol := lerpf(-6.0, -26.0, d / 160.0)
	get_tree().create_timer(randf_range(0.3, 1.0) + d / 340.0, false).timeout.connect(func() -> void:
		Sfx.play_2d(self, "explosion", vol, randf_range(0.3, 0.42)))

# Loculi along an arbitrary (possibly diagonal) wall segment va→vb: a couple of
# rows of recessed bone niches, faced inward toward the chamber centre.
func _loculi_diag(va: Vector2, vb: Vector2, y0: float, rows: int) -> void:
	var d := vb - va
	var length := d.length()
	if length < 2.0:
		return
	var u := d / length
	var perp := Vector2(-u.y, u.x)   # points toward one side; flip to face the room
	var ang := rad_to_deg(atan2(-u.y, u.x))
	var cw := 2.0
	var n := int((length - 0.8) / cw)
	for r in range(rows):
		var cy := y0 + 0.4 + r * 1.85 + 0.75
		for i in range(n):
			var t := 0.4 + (i + 0.5) * cw
			var base := va + u * t + perp * 0.6
			var parts := [[Vector3(cw - 0.35, 1.3, 1.0), Vector3(base.x, cy, base.y), _cm_dark, Vector3(0.0, ang, 0.0)],
				[Vector3(cw - 0.7, 0.32, 0.42), Vector3(base.x, cy - 0.35, base.y) + Vector3(perp.x, 0.0, perp.y) * 0.25, _cm_bone, Vector3(0.0, ang, 0.0)]]
			if (i + r) % 3 == 0:
				parts.append([Vector3(0.32, 0.32, 0.32), Vector3(base.x, cy + 0.05, base.y) + Vector3(perp.x, 0.0, perp.y) * 0.32, _cm_bone])
			_orn(Vector3(base.x, cy, base.y), -Vector3(perp.x, 0.0, perp.y), Vector3(u.x, 0.0, u.y) * (cw * 0.4), parts)

func _torch(pos: Vector3, reach := 22.0) -> void:
	_omni(pos, Color(1.0, 0.66, 0.34), reach, 4.0)
	var fmat := StandardMaterial3D.new()
	Build.props(fmat, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true,
		emission = Color(1.0, 0.6, 0.25), emission_energy_multiplier = 4.0,
		albedo_color = Color(1.0, 0.72, 0.4),
	})
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	Build.props(sm, {radius = 0.13, height = 0.26, material = fmat})
	m.mesh = sm
	m.position = pos
	add_child(m)

func _build_catacomb_env() -> void:
	var env := Environment.new()
	# the storm overhead is only ever seen through the drowned yard's open roof;
	# it lights nothing (the ambient is a flat colour, reflections are off), so
	# the tunnels stay exactly as dark as they were
	_pent_sky = FortKit.grave_sky()
	var sky := Sky.new()
	sky.sky_material = _pent_sky
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky,
		reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED, fog_sky_affect = 0.3,
		ssr_enabled = true,   # the yard's puddles and wet flags
		ssr_max_steps = 40, ssr_fade_out = 2.0, ambient_light_source = Environment.AMBIENT_SOURCE_COLOR,
		ambient_light_color = Color(0.6, 0.58, 0.6), ambient_light_energy = 1.15,
		tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.35, tonemap_white = 6.0,
		ssao_enabled = true, ssao_radius = 1.2, ssao_intensity = 0.6, ssao_power = 1.2, glow_enabled = true,
		glow_intensity = 0.5, glow_bloom = 0.15, fog_enabled = true, fog_light_color = Color(0.24, 0.25, 0.32),
		fog_density = 0.0028, volumetric_fog_enabled = true, volumetric_fog_density = 0.006,
		volumetric_fog_albedo = Color(0.65, 0.66, 0.72), volumetric_fog_length = 120.0,
	})
	_add_env(env)
	# under the roof cap: nothing walks on it. Radius 1: a brute's shoulders, so paths never
	# squeeze him between two headstones; climb 0.25: the daises, tomb tiers and
	# benches are obstacles here.
	_new_navregion(AABB(Vector3(-98.0, -3.0, -336.0), Vector3(196.0, 21.0, 460.0)), 1.0, 0.25)

func _spawn_catacomb_bots() -> void:
	if _boss_stage_setup(Vector3(0.0, 3.0, -80.0)):   # the boss holds the great crypt
		return
	# riflemen garrison every chamber; the great crypt is the deepest, heaviest fight
	_pool("rifle", [
		Vector3(-9.0, 1.0, 101.0), Vector3(9.0, 1.0, 101.0),                                 # antechamber
		Vector3(-14.0, 1.0, 58.0), Vector3(14.0, 1.0, 58.0), Vector3(0.0, 1.0, 72.0), Vector3(-12.0, 1.0, 46.0),   # rotunda
		Vector3(-48.0, 1.0, 64.0), Vector3(-40.0, 1.0, 50.0), Vector3(-60.0, 1.0, 47.0),     # ossuary
		Vector3(44.0, 1.0, 34.0), Vector3(58.0, 1.0, 48.0), Vector3(40.0, 1.0, 54.0),        # hypostyle
		Vector3(-4.0, 1.0, 16.0), Vector3(4.0, 1.0, -16.0),                                  # gallery
		Vector3(-18.0, 1.0, -80.0), Vector3(18.0, 1.0, -80.0), Vector3(0.0, 1.0, -98.0), Vector3(-16.0, 1.0, -66.0), Vector3(16.0, 1.0, -94.0),   # great crypt
		Vector3(-66.0, 1.0, -120.0), Vector3(-56.0, 1.0, -146.0),                             # cistern
		Vector3(66.0, 1.0, -112.0), Vector3(66.0, 1.0, -146.0),                               # bone chapel
		Vector3(0.0, 1.0, -144.0),                                                            # charnel cross
		Vector3(-18.0, 1.0, -206.0), Vector3(18.0, 1.0, -206.0), Vector3(0.0, 1.0, -226.0), Vector3(0.0, 1.0, -192.0),   # drowned yard
		Vector3(-70.75, 1.0, -260.75), Vector3(-54.25, 1.0, -277.25),                         # maze
		Vector3(74.0, 1.0, -222.0), Vector3(70.0, 1.0, -282.0),                               # collapsed gallery
		Vector3(0.0, 1.0, -259.0),                                                            # lodge
		Vector3(-13.0, 1.0, -296.0), Vector3(13.0, 1.0, -304.0), Vector3(0.0, 1.0, -309.0),   # sepulchre
	])
	_pool("runner", [
		Vector3(0.0, 1.0, 68.0), Vector3(-50.0, 1.0, 68.0), Vector3(48.0, 1.0, 45.0),        # rotunda / flanks
		Vector3(0.0, 1.0, 8.0), Vector3(0.0, 1.0, -24.0), Vector3(-4.0, 1.0, -40.0),         # gallery
		Vector3(-52.0, 1.0, -30.0), Vector3(52.0, 1.0, -30.0),                               # winding flank tunnels
		Vector3(-12.0, 1.0, -72.0), Vector3(12.0, 1.0, -88.0),                               # great crypt
		Vector3(-87.0, 1.0, 20.0), Vector3(86.0, 1.0, -30.0),                                # the long flank passages
		Vector3(-86.0, 1.0, -176.0), Vector3(0.0, 1.0, -168.0), Vector3(28.0, 1.0, -254.0),   # deep tunnels
		Vector3(-81.75, 1.0, -282.75), Vector3(78.0, 1.0, -268.0),                           # maze, gallery
	])
	_pool("brute", [Vector3(0.0, 1.0, 44.0), Vector3(-58.0, 1.0, 58.0), Vector3(0.0, 1.0, -62.0), Vector3(-14.0, 1.0, -92.0),
		Vector3(56.0, 1.0, -128.0), Vector3(-10.0, 1.0, -206.0), Vector3(0.0, 1.0, -300.0)])
	# gargoyles: roost high under the two great domes (rotunda + crypt)
	_pool("gargoyle", [
		Vector3(-12.0, 9.0, 66.0), Vector3(12.0, 9.0, 50.0),                     # rotunda dome
		Vector3(-14.0, 11.0, -72.0), Vector3(14.0, 11.0, -88.0), Vector3(0.0, 12.0, -96.0),   # crypt dome
		Vector3(-12.0, 11.0, -200.0), Vector3(14.0, 13.0, -222.0),                           # over the drowned yard, in the rain
		Vector3(61.0, 7.0, -128.0), Vector3(0.0, 9.0, -304.0),                                # chapel vault, sepulchre
	])
	# sentries watch the long lanes (hypostyle + crypt corners)
	_pool("sentry", [Vector3(63.0, 1.0, 30.0), Vector3(-24.0, 1.0, -96.0), Vector3(24.0, 1.0, -64.0)])
	_pool("warden", [Vector3(-14.0, 1.0, 68.0), Vector3(14.0, 1.0, -68.0)])
	# a signaller holds the rotunda and the great crypt
	_pool("signaller", [Vector3(14.0, 1.0, 48.0), Vector3(-14.0, 1.0, -68.0)])
	# the field: open floor across the whole map, from its navmesh (scratchpad spawnfield.gd),
	# for the infantry to spread over and any kind to spill onto
	_pool("field", [
		Vector3(-82.0, 1.5, -69.7), Vector3(-83.4, 1.5, -218.3), Vector3(82.3, 1.5, -73.7),
		Vector3(52.4, 1.5, -185.9), Vector3(-50.9, 1.5, -188.2), Vector3(-88.5, 1.5, -29.6),
		Vector3(-53.4, 1.5, 7.3), Vector3(84.8, 1.5, 5.1), Vector3(43.0, 1.5, -296.9), Vector3(53.0, 1.5, 0.4),
		Vector3(-86.8, 1.5, -146.3), Vector3(-44.8, 1.5, -58.2), Vector3(-50.9, 1.5, -239.5),
		Vector3(28.9, 1.5, -142.6), Vector3(-28.7, 1.5, -263.8), Vector3(-66.8, 1.5, -93.2),
		Vector3(-29.7, 1.5, -143.2), Vector3(35.0, 1.5, -112.6), Vector3(-21.9, 1.5, -322.3),
		Vector3(-27.1, 1.5, -230.3), Vector3(29.6, 1.5, -228.3), Vector3(-85.8, 1.5, 45.0),
		Vector3(56.0, 1.5, -257.3), Vector3(83.7, 1.5, -244.3), Vector3(-85.0, 1.5, -5.7),
		Vector3(72.2, 1.5, -169.3), Vector3(45.6, 1.5, -53.0), Vector3(74.2, 1.5, -195.6),
		Vector3(-44.2, 1.5, -112.2), Vector3(-86.5, 1.5, -244.1), Vector3(-35.6, 1.5, -293.5),
		Vector3(40.4, 1.5, -205.1), Vector3(24.2, 1.5, -284.8), Vector3(22.5, 1.5, -323.6),
		Vector3(-59.9, 1.5, -167.3), Vector3(86.9, 1.5, -52.8), Vector3(-39.3, 1.5, -205.5),
		Vector3(83.6, 1.5, 29.2), Vector3(84.0, 1.5, -297.1), Vector3(-49.7, 1.5, 27.4), Vector3(29.4, 1.5, -188.0),
		Vector3(-64.9, 1.5, -294.4), Vector3(69.3, 1.5, -92.6), Vector3(-47.9, 1.5, -258.9),
		Vector3(-37.0, 1.5, -75.8), Vector3(64.5, 1.5, -238.5), Vector3(-24.8, 1.5, -188.2),
		Vector3(0.8, 1.5, -277.9), Vector3(-88.6, 1.5, -200.3), Vector3(-84.7, 1.5, -51.3),
		Vector3(40.0, 1.5, -72.0), Vector3(-48.1, 1.5, -129.3), Vector3(48.7, 1.5, -148.0),
		Vector3(-53.4, 1.5, -10.0), Vector3(50.9, 1.5, 17.7), Vector3(83.5, 1.5, -13.1),
		Vector3(-87.5, 1.5, -263.8), Vector3(-72.6, 1.5, -137.5), Vector3(-67.4, 1.5, -238.3),
		Vector3(73.7, 1.5, 42.5), Vector3(65.2, 1.5, -297.6), Vector3(84.1, 1.5, -210.0),
		Vector3(72.0, 1.5, -131.5), Vector3(64.8, 1.5, -209.4), Vector3(5.4, 1.5, -323.5),
		Vector3(-0.6, 1.5, -243.6), Vector3(51.0, 1.5, -108.7), Vector3(-22.9, 1.5, -284.3),
		Vector3(70.9, 1.5, -252.5), Vector3(40.5, 1.5, -262.2), Vector3(12.2, 1.5, -53.2), Vector3(14.8, 1.5, 73.3),
		Vector3(52.7, 1.5, 61.8), Vector3(4.1, 1.5, -210.7), Vector3(14.8, 1.5, -189.4), Vector3(59.9, 1.5, -161.6),
		Vector3(-50.2, 1.5, -292.3), Vector3(-16.2, 1.5, -220.4), Vector3(14.3, 1.5, -224.2),
		Vector3(-51.3, 1.5, -45.5), Vector3(-21.2, 1.5, -308.2), Vector3(-87.6, 1.5, -160.4),
	])
	_muster()

# ============================ LEVEL 5: THE AUDITORIUM ==========================
# Wynard's ring: the story's tenth wave is always fought here (_map_pool). A
# theatre the war has been through. A stage under a gilt proscenium at the
# north end, its curtain half torn down and half burning on the boards; the
# house in front of it blasted bare of its seats down to the concrete, what is
# left of the rows broken off along the walls, the great chandelier down in
# the middle; a balcony across the back, one bay of it fallen in to a ramp;
# boxes high on the side walls, out of reach; and two bombs' holes in the roof,
# one over the house and one over the stage, the moon coming in through them
# and the pod after it. Small on purpose: Wynard is a duellist, and on the big
# maps he spent the fight walking. Here nothing is much more than his lunge
# (wynard.gd ENGAGE) away, and there is stone and iron enough to drive him
# into when he overshoots.
#
# Inside, the hall is x -17..17 and z -24..20 (north is -z); the stage is
# x -12..12 and z -24..-13, its deck AUD_STAGE up; the balcony z 12..20, its
# deck AUD_BAL up; the roof's underside AUD_H up.
const AUD_W := 17.0            # half the hall's width (inside)
const AUD_N := -24.0           # the stage's back wall
const AUD_S := 20.0            # the house's back wall
const AUD_H := 15.0            # the roof's underside
const AUD_T := 1.5             # the walls' thickness
const AUD_STAGE := 1.4         # the stage deck's top
const AUD_SW := 12.0           # half the stage's width (the proscenium opening)
const AUD_FRONT := -13.0       # the proscenium line: the stage's front edge
const AUD_BAL := 5.0           # the balcony deck's top
const AUD_BAL_Z := 12.0        # the balcony's front edge
const AUD_FALL := Vector2(6.0, 14.0)    # the balcony bay that came down (x)
# the bombs' holes in the roof (x, z): the house's (the pod's way in) and the stage's
const AUD_HOLES := [Rect2(-6.5, -0.5, 13.0, 13.0), Rect2(-5.0, -23.5, 10.0, 9.0)]

func _build_arena_level() -> void:
	_setup_input()
	_build_materials()
	var m := _aud_materials()
	_aud_env()
	_new_navregion(AABB(Vector3(-AUD_W - 1.0, -1.0, AUD_N - 1.0), Vector3(AUD_W * 2.0 + 2.0, 7.4, AUD_S - AUD_N + 2.0)))
	_fk = FortKit.new(_navregion)
	_aud_shell(m)
	_aud_roof(m)
	_aud_stage(m)
	_aud_house(m)
	_aud_balcony(m)
	_fk.commit(self)
	_fk = null
	_aud_lights(m)
	_bake_nav()
	_spawn_player(Vector3(0.0, 1.0, 8.0))      # under the hole, facing the stage
	_spawn_arena_bots()
	_build_hud()
	_start_music()

func _aud_materials() -> Dictionary:
	var glass := StandardMaterial3D.new()
	Build.props(glass, {
		albedo_color = Color(0.78, 0.86, 0.95), roughness = 0.05, metallic = 0.3, emission_enabled = true,
		emission = Color(0.55, 0.62, 0.8), emission_energy_multiplier = 0.25,
	})
	var lamp := StandardMaterial3D.new()
	Build.props(lamp, {
		albedo_color = Color(1.0, 0.82, 0.55), emission_enabled = true, emission = Color(1.0, 0.7, 0.38),
		emission_energy_multiplier = 3.2,
	})
	var exit := StandardMaterial3D.new()
	Build.props(exit, {
		albedo_color = Color(0.9, 0.12, 0.08), emission_enabled = true, emission = Color(1.0, 0.1, 0.06),
		emission_energy_multiplier = 3.0,
	})
	return {
		"brick": _tex_surf(Tex.blocks(523, Color(0.40, 0.25, 0.20), Color(0.29, 0.27, 0.25), 14, 7), 0.32),
		"plaster": _tex_surf(Tex.panels(511, Color(0.50, 0.45, 0.39), 3, 2, 0.8), 0.14, 0.0, 0.7),
		"floor": _tex_surf(Tex.blocks(531, Color(0.29, 0.28, 0.27), Color(0.19, 0.18, 0.18),
			2, 2, 0.12, 0.04, 0.6, 0.0), 0.22),        # the concrete the seats were bolted to, scorched
		"stage": _tex_surf(Tex.planks(537, Color(0.31, 0.21, 0.13), Color(0.07, 0.05, 0.04), 12, 3), 0.25),
		"wood": _surf(Color(0.17, 0.10, 0.07), 0.7, 0.0, 0.5),
		"velvet": _surf(Color(0.32, 0.04, 0.05), 0.97, 0.0, 0.6),
		"gilt": _surf(Color(0.60, 0.46, 0.20), 0.36, 0.85, 0.5),
		"iron": _surf(Color(0.10, 0.10, 0.11), 0.6, 0.7, 0.5),
		"char": _surf(Color(0.06, 0.055, 0.05), 1.0, 0.0, 0.4),
		"rubble": _surf(Color(0.40, 0.38, 0.35), 0.98, 0.0, 0.35),
		"glass": glass, "lamp": lamp, "exit": exit,
	}

# Night through the holes and nothing else from outside: the moon is the one
# shadowed light, so each hole lays its shape on the floor and a shaft through
# the haze; the rest is the fires, the footlights, the one spot still on its
# bar, and the exit signs.
func _aud_env() -> void:
	var moon := DirectionalLight3D.new()
	Build.props(moon, {
		rotation = Vector3(deg_to_rad(-70.0), deg_to_rad(24.0), 0.0), light_color = Color(0.62, 0.70, 0.96),
		light_energy = 1.7, shadow_enabled = true, directional_shadow_max_distance = 70.0, light_angular_distance = 0.8,
		light_volumetric_fog_energy = 2.2,
	})
	add_child(moon)
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_COLOR, background_color = Color(0.02, 0.025, 0.045),
		ambient_light_source = Environment.AMBIENT_SOURCE_COLOR, ambient_light_color = Color(0.32, 0.33, 0.42),
		ambient_light_energy = 0.85, tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.15,
		ssao_enabled = true, ssao_radius = 1.2, ssao_intensity = 1.2, glow_enabled = true,
		glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE, glow_intensity = 0.55, glow_bloom = 0.08,
		glow_hdr_threshold = 1.0, volumetric_fog_enabled = true, volumetric_fog_density = 0.02,
		volumetric_fog_albedo = Color(0.82, 0.84, 0.92), volumetric_fog_length = 40.0,
		volumetric_fog_ambient_inject = 0.04,
	})
	_add_env(env)

# A box between two corners (x, z) from y0 to y1.
func _aud_slab(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, mat: Material, collide := true) -> void:
	_box_at(Vector3(x1 - x0, y1 - y0, z1 - z0), Transform3D(Basis.IDENTITY,
		Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)), mat, collide, collide)

# The floor, the walls, and what is on them: the plaster come away in patches
# to the brick, dark panelling to the height of a hand, gilt pilasters.
func _aud_shell(m: Dictionary) -> void:
	var w := AUD_W
	var t := AUD_T
	_aud_slab(-w - t, w + t, AUD_N - t, AUD_S + t, -1.0, 0.0, m["floor"])
	for sx in [-1.0, 1.0]:
		_aud_slab(w if sx > 0.0 else -w - t, w + t if sx > 0.0 else -w, AUD_N - t, AUD_S + t, 0.0, AUD_H + 0.2, m["brick"])
	_aud_slab(-w - t, w + t, AUD_N - t, AUD_N, 0.0, AUD_H + 0.2, m["brick"])
	_aud_slab(-w - t, w + t, AUD_S, AUD_S + t, 0.0, AUD_H + 0.2, m["brick"])
	# the plaster: a grid of patches on the house's walls, a third of them gone
	for sx in [-1.0, 1.0]:
		var z := AUD_FRONT
		while z < AUD_S - 0.1:
			var y := 1.25
			while y < AUD_H - 0.1:
				if _rng.randf() > 0.32:
					var pw := minf(3.3, AUD_S - z)
					var ph := minf(2.9, AUD_H - y)
					_deco(Vector3(0.08, ph, pw), Vector3(sx * (w - 0.04), y + ph * 0.5, z + pw * 0.5), m["plaster"])
				y += 2.9
			z += 3.3
	var x := -w
	while x < w - 0.1:
		var y2 := 1.25
		while y2 < AUD_H - 0.1:
			if _rng.randf() > 0.32 and not (y2 > AUD_BAL - 1.0 and y2 < AUD_BAL + 0.5):
				var pw2 := minf(3.4, w - x)
				_deco(Vector3(pw2, minf(2.9, AUD_H - y2), 0.08), Vector3(x + pw2 * 0.5, y2 + minf(2.9, AUD_H - y2) * 0.5, AUD_S - 0.04), m["plaster"])
			y2 += 2.9
		x += 3.4
	# panelling to 1.2 m, a gilt rail on it; pilasters up the side walls
	for sx in [-1.0, 1.0]:
		_deco(Vector3(0.1, 1.2, AUD_S - AUD_FRONT), Vector3(sx * (w - 0.05), 0.6, (AUD_S + AUD_FRONT) * 0.5), m["wood"])
		_deco(Vector3(0.14, 0.08, AUD_S - AUD_FRONT), Vector3(sx * (w - 0.07), 1.22, (AUD_S + AUD_FRONT) * 0.5), m["gilt"])
		for pz in [-9.5, -2.0, 5.5, 13.0]:
			_deco(Vector3(0.3, AUD_H, 0.8), Vector3(sx * (w - 0.15), AUD_H * 0.5, pz), m["plaster"])
			_deco(Vector3(0.36, 0.5, 1.0), Vector3(sx * (w - 0.18), AUD_H - 1.6, pz), m["gilt"])   # the capital
	_deco(Vector3(w * 2.0, 1.2, 0.1), Vector3(0.0, 0.6, AUD_S - 0.05), m["wood"])
	# two doorways in the back wall, choked with rubble behind, an exit sign over each
	for sx in [-1.0, 1.0]:
		_deco(Vector3(2.2, 2.8, 0.12), Vector3(sx * 11.0, 1.4, AUD_S - 0.06), m["char"])
		_deco(Vector3(2.6, 0.25, 0.2), Vector3(sx * 11.0, 2.95, AUD_S - 0.1), m["gilt"])
		_deco(Vector3(1.0, 0.36, 0.1), Vector3(sx * 11.0, 3.45, AUD_S - 0.1), m["exit"])
		for k in 4:
			_add_box3(Vector3(_rng.randf_range(0.6, 1.1), _rng.randf_range(0.4, 0.8), _rng.randf_range(0.5, 0.9)),
				Vector3(sx * 11.0 + _rng.randf_range(-0.9, 0.9), 0.3, AUD_S - 0.5 - _rng.randf() * 0.4),
				Vector3(_rng.randf_range(-20.0, 20.0), _rng.randf() * 90.0, _rng.randf_range(-20.0, 20.0)), m["rubble"])

# The roof over it all, and the two holes the bombs left: their edges broken
# ragged, a beam bent down through each, a slab of ceiling hanging by its
# reinforcing. Coffers across the ceiling where it is still whole.
func _aud_roof(m: Dictionary) -> void:
	var w := AUD_W + AUD_T
	var y0 := AUD_H
	var y1 := AUD_H + 1.2
	var house: Rect2 = AUD_HOLES[0]
	var stage: Rect2 = AUD_HOLES[1]
	_aud_slab(-w, w, AUD_N - AUD_T, stage.position.y, y0, y1, m["plaster"])
	_aud_slab(-w, stage.position.x, stage.position.y, stage.end.y, y0, y1, m["plaster"])
	_aud_slab(stage.end.x, w, stage.position.y, stage.end.y, y0, y1, m["plaster"])
	_aud_slab(-w, w, stage.end.y, house.position.y, y0, y1, m["plaster"])
	_aud_slab(-w, house.position.x, house.position.y, house.end.y, y0, y1, m["plaster"])
	_aud_slab(house.end.x, w, house.position.y, house.end.y, y0, y1, m["plaster"])
	_aud_slab(-w, w, house.end.y, AUD_S + AUD_T, y0, y1, m["plaster"])
	# coffers: beams across, broken off at the holes
	var z := AUD_N + 1.5
	while z < AUD_S:
		var segs := [[-AUD_W, AUD_W]]
		for h: Rect2 in AUD_HOLES:
			if z > h.position.y - 0.3 and z < h.end.y + 0.3:
				segs = [[-AUD_W, h.position.x], [h.end.x, AUD_W]]
		for s: Array in segs:
			_deco(Vector3(float(s[1]) - float(s[0]), 0.7, 0.45), Vector3((float(s[0]) + float(s[1])) * 0.5, y0 - 0.35, z), m["plaster"])
		z += 3.0
	# the holes' edges: chunks broken out of the rim, a bent beam, a hanging slab
	for h: Rect2 in AUD_HOLES:
		var c := Vector3(h.get_center().x, y0, h.get_center().y)
		for k in 22:
			var side := k % 4
			var u := _rng.randf_range(0.05, 0.95)
			var p: Vector3
			match side:
				0: p = Vector3(lerpf(h.position.x, h.end.x, u), y0 + 0.4, h.position.y + _rng.randf_range(-0.2, 0.6))
				1: p = Vector3(lerpf(h.position.x, h.end.x, u), y0 + 0.4, h.end.y - _rng.randf_range(-0.2, 0.6))
				2: p = Vector3(h.position.x + _rng.randf_range(-0.2, 0.6), y0 + 0.4, lerpf(h.position.y, h.end.y, u))
				_: p = Vector3(h.end.x - _rng.randf_range(-0.2, 0.6), y0 + 0.4, lerpf(h.position.y, h.end.y, u))
			_deco(Vector3(_rng.randf_range(0.5, 1.5), _rng.randf_range(0.6, 1.3), _rng.randf_range(0.5, 1.5)), p, m["plaster"],
				Vector3(_rng.randf_range(-25.0, 25.0), _rng.randf() * 90.0, _rng.randf_range(-25.0, 25.0)))
		# a beam bent down into the hole, and a slab of ceiling hanging off the rim
		_deco(Vector3(0.28, 0.34, 5.2), Vector3(h.position.x + 1.4, y0 - 1.4, c.z + 1.0), m["iron"], Vector3(34.0, 12.0, 0.0))
		_deco(Vector3(2.4, 0.3, 1.8), Vector3(h.end.x - 1.0, y0 - 1.0, h.position.y + 0.9), m["plaster"], Vector3(-58.0, 8.0, 14.0))
		for r in 3:
			_deco_cyl(0.025, 1.6, Vector3(h.end.x - 1.5 + float(r) * 0.4, y0 - 0.3, h.position.y + 0.3), m["iron"], Vector3(30.0, 0.0, 0.0))

# The stage: the deck, the proscenium round it with its gilt frame, the
# valance and the curtain (one half hanging in strips, the other down on the
# boards and smouldering), the footlights along its lip, ramps either side of
# the apron down to the house, and the fly gallery's battens over it, one down.
func _aud_stage(m: Dictionary) -> void:
	var sw := AUD_SW
	_aud_slab(-sw, sw, AUD_N, AUD_FRONT, 0.0, AUD_STAGE, m["stage"])
	_deco(Vector3(sw * 2.0, AUD_STAGE - 0.1, 0.06), Vector3(0.0, (AUD_STAGE - 0.1) * 0.5, AUD_FRONT + 0.03), m["wood"])
	_deco(Vector3(sw * 2.0, 0.08, 0.16), Vector3(0.0, AUD_STAGE - 0.02, AUD_FRONT + 0.05), m["gilt"])
	# the proscenium: solid either side of the opening back to the stage wall
	# (no wings to hide in), the header over it, the gilt frame round it
	for sx in [-1.0, 1.0]:
		_aud_slab(sw if sx > 0.0 else -AUD_W, AUD_W if sx > 0.0 else -sw, AUD_N, AUD_FRONT, 0.0, AUD_H, m["plaster"])
		_deco(Vector3(0.7, 10.0, 0.5), Vector3(sx * (sw + 0.35), 5.0, AUD_FRONT + 0.2), m["gilt"])
		_deco(Vector3(1.4, 0.6, 0.6), Vector3(sx * (sw + 0.35), 0.3, AUD_FRONT + 0.25), m["gilt"])
	# ...and the proscenium's towers stood forward of it either side, as deep as
	# the ramps run (no pocket between ramp and wall for anyone to be cornered in)
	for sx in [-1.0, 1.0]:
		_aud_slab(sw if sx > 0.0 else -AUD_W, AUD_W if sx > 0.0 else -sw, AUD_FRONT, AUD_FRONT + 3.6, 0.0, AUD_H, m["plaster"])
		_deco(Vector3(AUD_W - sw, 0.5, 0.2), Vector3(sx * (sw + AUD_W) * 0.5, 6.0, AUD_FRONT + 3.65), m["gilt"])
	_aud_slab(-sw, sw, AUD_FRONT - 1.2, AUD_FRONT, 10.0, AUD_H, m["plaster"])
	_deco(Vector3(sw * 2.0 + 1.4, 0.7, 0.5), Vector3(0.0, 10.15, AUD_FRONT + 0.2), m["gilt"])
	_deco(Vector3(3.0, 1.6, 0.3), Vector3(0.0, 11.4, AUD_FRONT + 0.25), m["gilt"])   # the cartouche over the arch
	# the valance, sagging where its rail tore at one end
	_deco(Vector3(sw * 2.0 - 0.4, 1.5, 0.3), Vector3(0.0, 9.15, AUD_FRONT - 0.5), m["velvet"], Vector3(0.0, 0.0, -2.5))
	_deco(Vector3(sw * 2.0 - 0.4, 0.12, 0.34), Vector3(0.0, 8.42, AUD_FRONT - 0.5), m["gilt"], Vector3(0.0, 0.0, -2.5))
	# stage left: the curtain, hanging in torn strips
	for i in 6:
		var drop := _rng.randf_range(4.0, 8.2)
		_deco(Vector3(1.0, drop, 0.14), Vector3(-sw + 0.6 + float(i) * 0.95, 8.4 - drop * 0.5, AUD_FRONT - 0.9 - float(i % 2) * 0.12),
			m["velvet"], Vector3(0.0, _rng.randf_range(-8.0, 8.0), _rng.randf_range(-3.0, 3.0)))
	# stage right: the rest of it down in a heap, burning
	_add_box3(Vector3(4.2, 0.55, 2.4), Vector3(8.4, AUD_STAGE + 0.25, AUD_FRONT - 2.2), Vector3(0.0, 12.0, 0.0), m["velvet"])
	for k in 5:
		_deco(Vector3(_rng.randf_range(1.2, 2.4), 0.3, _rng.randf_range(0.8, 1.6)),
			Vector3(_rng.randf_range(6.5, 10.5), AUD_STAGE + 0.5, AUD_FRONT - _rng.randf_range(1.2, 3.4)), m["velvet"],
			Vector3(_rng.randf_range(-20.0, 20.0), _rng.randf() * 180.0, _rng.randf_range(-25.0, 25.0)))
	_deco(Vector3(5.2, 0.04, 3.4), Vector3(8.4, AUD_STAGE + 0.02, AUD_FRONT - 2.2), m["char"], Vector3(0.0, 12.0, 0.0))
	# footlights along the lip, a few of them out
	var fx := -sw + 0.8
	while fx < sw - 0.5:
		_deco(Vector3(0.5, 0.12, 0.18), Vector3(fx, AUD_STAGE + 0.07, AUD_FRONT - 0.18), m["lamp"] if _rng.randf() > 0.3 else m["char"])
		fx += 1.6
	# ramps off the apron's ends down to the house
	var run := 4.6
	var ang := atan2(AUD_STAGE, run)
	var ln := sqrt(run * run + AUD_STAGE * AUD_STAGE) + 0.6
	for sx in [-1.0, 1.0]:
		var rx: float = sx * (sw - 2.0)
		_box_at(Vector3(4.0, 0.4, ln), _euler_xf(Vector3(rad_to_deg(ang), 0.0, 0.0),
			Vector3(rx, AUD_STAGE * 0.5 - 0.2 / cos(ang), AUD_FRONT + run * 0.5)), m["stage"])
		_deco(Vector3(0.1, 0.1, ln - 0.6), Vector3(rx + sx * 2.0, AUD_STAGE * 0.5 + 0.95, AUD_FRONT + run * 0.5), m["gilt"],
			Vector3(rad_to_deg(ang), 0.0, 0.0))
	# the fly gallery: battens across the stage, one fallen corner-down onto the boards
	for bz in [-15.0, -18.5, -21.5]:
		_deco_cyl(0.07, sw * 2.0 - 1.0, Vector3(0.0, 11.5 + (bz + 15.0) * -0.1, bz), m["iron"], Vector3(0.0, 0.0, 90.0))
	_deco_cyl(0.07, 9.0, Vector3(-4.5, 4.4, -20.0), m["iron"], Vector3(0.0, 20.0, 64.0))
	for rx2 in [-10.5, 10.5]:
		_deco_cyl(0.03, 13.0, Vector3(rx2, 8.0, -22.8), m["wood"])

# One row of seats, `reach` long, its middle at `at`: iron standards and
# cushions in velvet, backs to the stage. Its body is solid and too high to step
# onto (over the navmesh's climb): cover, never a ledge.
func _aud_seats(at: Vector3, reach: float, m: Dictionary, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	_box_at(Vector3(reach, 0.62, 0.7), Transform3D(b, at + Vector3(0.0, 0.31, 0.0)), m["iron"])
	_box_at(Vector3(reach, 0.12, 0.5), Transform3D(b, at + b * Vector3(0.0, 0.66, -0.05)), m["velvet"], false, false)
	_box_at(Vector3(reach, 0.55, 0.12), Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(-8.0)), at + b * Vector3(0.0, 0.95, 0.3)), m["velvet"], false, false)

# The house: the seats blasted out of the middle of it, what is left of the
# rows along the walls, the chandelier down in the middle, the roof that came
# in with the bomb lying round where it fell.
func _aud_house(m: Dictionary) -> void:
	for sx in [-1.0, 1.0]:
		for i in 7:
			var z := -6.5 + float(i) * 2.6
			if z > AUD_BAL_Z - 1.5 or _rng.randf() < 0.18:
				continue                                    # (a row gone altogether)
			var reach := _rng.randf_range(2.6, 5.2)       # how far in from the wall the row still runs
			_aud_seats(Vector3(sx * (AUD_W - reach * 0.5 - 0.15), 0.0, z), reach, m)
	# two rows torn up whole and thrown, lying askew
	_aud_seats(Vector3(-8.5, 0.0, 3.0), 3.2, m, 0.6)
	_aud_seats(Vector3(6.0, 0.0, -6.0), 2.6, m, -0.9)
	# the chandelier: its brass ring crushed flat, crystal everywhere round it
	var ch := Vector3(-3.5, 0.0, -4.5)
	_cyl_at(2.4, 2.1, 0.75, _euler_xf(Vector3(7.0, 0.0, -4.0), ch + Vector3(0.0, 0.32, 0.0)), m["gilt"], true, 20)
	_cyl_at(1.6, 1.6, 0.9, _euler_xf(Vector3(7.0, 0.0, -4.0), ch + Vector3(0.0, 0.5, 0.0)), m["iron"], false, 16, false)
	for k in 26:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(1.2, 4.5)
		_deco(Vector3(0.12, _rng.randf_range(0.15, 0.4), 0.12), ch + Vector3(cos(a) * r, 0.08, sin(a) * r), m["glass"],
			Vector3(_rng.randf_range(-60.0, 60.0), _rng.randf() * 180.0, _rng.randf_range(-60.0, 60.0)))
	for k in 3:                                            # the scorch it left, ragged
		_deco(Vector3(_rng.randf_range(3.0, 4.6), 0.03, _rng.randf_range(2.6, 4.0)),
			ch + Vector3(_rng.randf_range(-1.2, 1.2), 0.015 + 0.002 * float(k), _rng.randf_range(-1.2, 1.2)), m["char"],
			Vector3(0.0, _rng.randf() * 180.0, 0.0))
	for k in 6:                                            # its chain, still hanging from the ceiling
		_deco_cyl(0.06, 0.5, Vector3(-3.5, AUD_H - 0.4 - float(k) * 0.55, -4.5), m["gilt"], Vector3(0.0, 0.0, 90.0 * float(k % 2)))
	# the roof that came in: slabs round where the hole drops them, clear of the
	# pod's ground (POD_SITES) and the ramp off its hatch
	for p: Vector3 in [Vector3(-7.4, 0.0, 2.0), Vector3(7.2, 0.0, 1.0), Vector3(-7.0, 0.0, 10.2), Vector3(8.6, 0.0, 5.0), Vector3(1.8, 0.0, 12.8)]:
		_add_box3(Vector3(_rng.randf_range(2.2, 3.0), 0.45, _rng.randf_range(1.6, 2.2)), p + Vector3(0.0, 0.55, 0.0),
			Vector3(_rng.randf_range(18.0, 32.0), _rng.randf() * 180.0, _rng.randf_range(-12.0, 12.0)), m["rubble"])
		for k in 3:
			_add_box3(Vector3(_rng.randf_range(0.4, 0.9), _rng.randf_range(0.3, 0.6), _rng.randf_range(0.4, 0.9)),
				p + Vector3(_rng.randf_range(-1.6, 1.6), 0.2, _rng.randf_range(-1.6, 1.6)),
				Vector3(_rng.randf_range(-30.0, 30.0), _rng.randf() * 180.0, _rng.randf_range(-30.0, 30.0)), m["rubble"])
		_deco_cyl(0.025, 1.8, p + Vector3(0.4, 1.0, 0.0), m["iron"], Vector3(_rng.randf_range(20.0, 50.0), _rng.randf() * 180.0, 0.0))
	# the boxes high on the side walls: gilt fronts, the drapes, out of reach
	for sx in [-1.0, 1.0]:
		for bz in [-5.6, 0.9]:
			var bx: float = sx * (AUD_W - 1.1)
			_aud_slab(bx - 1.1, bx + 1.1, bz - 2.4, bz + 2.4, 6.9, 7.3, m["plaster"])
			_aud_slab(bx - 1.1 if sx > 0.0 else bx + 0.95, bx - 0.95 if sx > 0.0 else bx + 1.1, bz - 2.4, bz + 2.4, 7.3, 8.3, m["gilt"])
			_deco(Vector3(0.3, 4.0, 0.9), Vector3(bx - sx * 0.9, 9.3, bz - 2.1), m["velvet"])
			_deco(Vector3(0.3, 4.0, 0.9), Vector3(bx - sx * 0.9, 9.3, bz + 2.1), m["velvet"])

# The balcony across the back of the house: its deck on columns, a gilt
# parapet along its front, rows of seats up there too, and one bay of it (x
# AUD_FALL) come down, hinged at the back wall, its front on the house floor: a
# way up.
func _aud_balcony(m: Dictionary) -> void:
	var y := AUD_BAL
	var z0 := AUD_BAL_Z
	_aud_slab(-AUD_W, AUD_FALL.x, z0, AUD_S, y - 0.6, y, m["floor"])
	_aud_slab(AUD_FALL.y, AUD_W, z0, AUD_S, y - 0.6, y, m["floor"])
	# the fallen bay: from the back wall down to the house floor a metre out
	var foot := z0 - 1.5
	var run := AUD_S - foot
	var ang := atan2(y, run)
	var ln := sqrt(run * run + y * y) + 0.4
	var bw := AUD_FALL.y - AUD_FALL.x - 0.3
	_box_at(Vector3(bw, 0.5, ln), _euler_xf(Vector3(-rad_to_deg(ang), 0.0, 0.0),
		Vector3((AUD_FALL.x + AUD_FALL.y) * 0.5, y * 0.5 - 0.25 / cos(ang), (foot + AUD_S) * 0.5)), m["floor"])
	# rubble under its low end, stepped up under the slab, so nothing walks in
	# under it where it is too low to stand (2026-11-17: the navmesh, for a 1.75 m
	# man, went in under its foot, where the garrison's tall men would wedge)
	var under := 3.4 / tan(ang)
	for i in range(1, 5):
		var za := foot + under * float(i) / 4.0
		var hh := (za - foot) * tan(ang) - 0.5 / cos(ang) - 0.05
		if hh > 0.2:
			_box_at(Vector3(bw, hh, under / 4.0 + 0.02), Transform3D(Basis.IDENTITY, Vector3((AUD_FALL.x + AUD_FALL.y) * 0.5, hh * 0.5, za + under / 8.0)), m["rubble"])
	for k in 5:                                            # the broken edges where it tore away
		_deco(Vector3(0.5, 0.7, _rng.randf_range(0.8, 1.6)), Vector3(AUD_FALL.x + 0.2, y - 0.3, z0 + 0.6 + float(k) * 1.6), m["rubble"],
			Vector3(_rng.randf_range(-20.0, 20.0), 0.0, _rng.randf_range(-30.0, 30.0)))
	# columns under its front, the parapet along it (broken off at the fallen bay)
	for cx in [-12.0, -4.0, 3.5, 15.5]:
		_cyl_at(0.42, 0.38, y - 0.6, Transform3D(Basis.IDENTITY, Vector3(cx, (y - 0.6) * 0.5, z0 + 0.6)), m["plaster"])
		_deco_cyl(0.6, 0.35, Vector3(cx, y - 0.78, z0 + 0.6), m["gilt"])
	for seg: Vector2 in [Vector2(-AUD_W, AUD_FALL.x), Vector2(AUD_FALL.y, AUD_W)]:
		_aud_slab(seg.x, seg.y, z0, z0 + 0.3, y, y + 1.0, m["plaster"])
		_deco(Vector3(seg.y - seg.x, 0.12, 0.42), Vector3((seg.x + seg.y) * 0.5, y + 1.05, z0 + 0.15), m["gilt"])
		_deco(Vector3(seg.y - seg.x, 0.6, 0.06), Vector3((seg.x + seg.y) * 0.5, y - 0.3, z0 - 0.02), m["gilt"])
	# the seats up there, a row gone here and there
	for rz in [14.4, 16.8]:
		var x := -AUD_W + 1.0
		while x < AUD_FALL.x - 1.0:
			var reach := minf(_rng.randf_range(2.5, 4.5), AUD_FALL.x - 1.0 - x)
			if _rng.randf() > 0.25 and reach > 1.0:
				_aud_seats(Vector3(x + reach * 0.5, y, rz), reach, m)
			x += reach + 1.4

# The light: the spot still on its bar over the house, trained on the middle of
# the stage where he kneels; the footlights' glow; the fires (the curtain on the
# stage, a row of seats, the balcony); the exit signs' red.
func _aud_lights(m: Dictionary) -> void:
	var spot := SpotLight3D.new()
	Build.props(spot, {
		light_color = Color(1.0, 0.86, 0.66), light_energy = 9.0, spot_range = 32.0, spot_angle = 13.0,
		spot_attenuation = 0.6, shadow_enabled = true,
	})
	add_child(spot)
	spot.look_at_from_position(Vector3(0.0, 13.0, -3.0), Vector3(0.0, AUD_STAGE, -18.5))
	_deco_cyl(0.22, 0.6, Vector3(0.0, 13.2, -3.0), m["iron"], Vector3(60.0, 0.0, 0.0))
	_deco_cyl(0.05, AUD_W * 2.0, Vector3(0.0, 13.6, -3.0), m["iron"], Vector3(0.0, 0.0, 90.0))
	_omni(Vector3(0.0, AUD_STAGE + 0.6, AUD_FRONT + 0.8), Color(1.0, 0.72, 0.42), 12.0, 1.1)     # the footlights
	_aud_fire(Vector3(8.4, AUD_STAGE + 0.5, AUD_FRONT - 2.2), 1.6, 2.6)      # the curtain
	_aud_fire(Vector3(-15.2, 0.65, -1.3), 1.0, 1.8)                          # a row of seats
	_aud_fire(Vector3(-9.0, AUD_BAL + 0.65, 16.8), 1.1, 2.0)                 # up on the balcony
	for sx in [-1.0, 1.0]:
		_omni(Vector3(sx * 11.0, 3.4, AUD_S - 0.8), Color(1.0, 0.12, 0.08), 6.0, 0.7)
	# the wall lamps: brass brackets down the side walls, most of them still lit
	for sx in [-1.0, 1.0]:
		for lz in [-6.0, 1.8, 9.4]:
			var at := Vector3(sx * (AUD_W - 0.35), 3.4, lz)
			_deco(Vector3(0.5, 0.1, 0.1), at + Vector3(sx * 0.12, -0.24, 0.0), m["gilt"])
			if (sx < 0.0 and lz > 9.0) or (sx > 0.0 and lz < -5.0):
				_deco_cyl(0.13, 0.3, at, m["char"])          # (shot out)
				continue
			_deco_cyl(0.13, 0.3, at, m["lamp"])
			_omni(at + Vector3(-sx * 0.4, 0.0, 0.0), Color(1.0, 0.74, 0.46), 8.0, 0.8)

var _aud_fires: Array = []          # the Auditorium's fires: [their light, its energy], flickered by _aud_flicker

# A fire on whatever it caught (`w` its width): flames licking up, smoke rolling
# off them into the dark, and a light that will not hold still.
func _aud_fire(at: Vector3, w: float, energy: float) -> void:
	var flames := CPUParticles3D.new()
	Build.props(flames, {
		mesh = Fx._sprite("aud_flame", "fire", true), amount = int(30.0 * w), lifetime = 0.75, emitting = false,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(w * 0.5, 0.05, w * 0.3),
		direction = Vector3.UP, spread = 10.0, gravity = Vector3(0.0, 2.2, 0.0), initial_velocity_min = 0.4,
		initial_velocity_max = 1.2, scale_amount_min = 0.4 * w, scale_amount_max = 0.75 * w, position = at,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.6))
	shrink.add_point(Vector2(0.3, 1.0))
	shrink.add_point(Vector2(1.0, 0.1))
	flames.scale_amount_curve = shrink
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.7, 0.3, 0.9))
	ramp.set_color(1, Color(0.4, 0.04, 0.0, 0.0))
	ramp.add_point(0.35, Color(1.0, 0.36, 0.06, 0.7))
	flames.color_ramp = ramp
	add_child(flames)
	flames.emitting = true
	var smoke := CPUParticles3D.new()
	Build.props(smoke, {
		mesh = Fx._sprite("aud_smoke", "smoke", false), amount = 10, lifetime = 4.0, emitting = false,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(w * 0.4, 0.1, w * 0.3),
		direction = Vector3.UP, spread = 14.0, gravity = Vector3(0.0, 0.5, 0.0), initial_velocity_min = 0.4,
		initial_velocity_max = 0.9, scale_amount_min = 1.0 * w, scale_amount_max = 2.0 * w, position = at + Vector3(0.0, 0.9, 0.0),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	var haze := Gradient.new()
	haze.set_color(0, Color(0.16, 0.14, 0.13, 0.4))
	haze.set_color(1, Color(0.1, 0.1, 0.1, 0.0))
	smoke.color_ramp = haze
	add_child(smoke)
	smoke.emitting = true
	_aud_fires.append([_omni(at + Vector3(0.0, 0.7, 0.0), Color(1.0, 0.52, 0.2), 9.0, energy), energy])

func _aud_flicker() -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	for i in _aud_fires.size():
		var f: Array = _aud_fires[i]
		var l: OmniLight3D = f[0]
		if is_instance_valid(l):
			l.light_energy = float(f[1]) * (0.84 + 0.1 * sin(t * 11.0 + float(i) * 2.1) + 0.07 * sin(t * 29.0 + float(i) * 5.3))

func _spawn_arena_bots() -> void:
	if _boss_stage_setup(Vector3(0.0, 12.0, -4.0)):
		return
	# (only Wynard is ever met here in the story; a deploy with no boss still
	# gets a garrison: on the stage, up on the balcony, along the walls)
	_pool("rifle", [Vector3(-8.0, 2.4, -19.0), Vector3(8.0, 2.4, -19.0), Vector3(0.0, 2.4, -21.5),
		Vector3(-12.0, 6.0, 17.5), Vector3(-2.0, 6.0, 18.0)])
	_pool("runner", [Vector3(-4.0, 2.4, -16.0), Vector3(4.0, 2.4, -16.0)])
	_pool("brute", [Vector3(0.0, 2.4, -17.0)])
	_pool("field", [Vector3(-10.0, 1.0, -9.0), Vector3(10.0, 1.0, -9.0), Vector3(-9.0, 1.0, 9.0), Vector3(9.0, 1.0, 5.0)])
	_muster()

# ============================ LEVEL 6: PENTHOUSE ===============================
# A sealed luxury penthouse floating above the night skyline — wide, low, and
# entirely indoors. Floor-to-ceiling glass on every side, all of it closed, all
# of it unbreakable: a snow globe of circumstance. Outside is the run's storm
# (_pent_weather, since 2026-11-16): a dry night under cloud at first, then rain
# on the glass, then a downpour with lightning tearing the sky, and the lit towers of the city glitter far
# below. Inside: oak and marble floors, panelled walls, coffered ceilings,
# leather, brass and books — and a garrison. Its score is the game's title
# track: GLASS RAIN.
func _build_penthouse_level() -> void:
	_setup_input()
	_build_materials()
	_pent_materials()
	_build_penthouse_env()
	_new_navregion(AABB(Vector3(-55.0, -6.0, -45.0), Vector3(110.0, 11.0, 90.0)))
	# everything built here is merged by material (fortkit.gd)
	_fk = FortKit.new(_navregion)
	_hole_begin(Rect2(-20.1, 8.6, 11.2, 11.2), 4.4)   # the roofs the drop pod comes in through (POD_SITES): the lounge,
	_hole_begin(Rect2(30.4, 12.9, 11.2, 11.2), 4.4)   # ...and the media room
	_penthouse_shell()
	_penthouse_walls()
	_penthouse_interior()
	_pent_panels_build()
	_pent_ceilings()
	_hole_end()
	_fk.commit(self)
	_fk = null
	_city_below()
	_pent_weather()
	_pent_probes()
	# The furnished rooms cut the floor into enough small polygons that, at the
	# default precision, two baked edges can land in one merge slot and one of
	# them is dropped (a seam in the navmesh, and an error at every load).
	# Merge this map's edges at a finer scale.
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(get_world_3d().navigation_map, 0.001)
	_bake_nav()
	_spawn_player(Vector3(0.0, 1.0, 29.0))   # stepping out of the elevator lobby
	_spawn_penthouse_bots()
	_build_hud()
	_start_music()

# The penthouse's materials: baked oak and marble, walnut panelling, leather,
# velvet, linen, brass. (Flat colours were most of why it read as a model.)
func _pent_materials() -> void:
	var oak := _tex_surf(Tex.parquet(601, Color(0.6, 0.42, 0.25), Color(0.12, 0.08, 0.05), 4), 1.39, 0.0, 0.5)
	oak.roughness = 0.5
	var marble := _tex_surf(Tex.veined(602, Color(0.88, 0.86, 0.82), Color(0.4, 0.38, 0.38), Color(0.72, 0.71, 0.69)), 0.22, 0.0, 0.35)
	marble.roughness = 0.2
	var nero := _tex_surf(Tex.veined(603, Color(0.05, 0.055, 0.058), Color(0.42, 0.42, 0.4), Color(0.1, 0.1, 0.11)), 0.3, 0.0, 0.4)
	nero.roughness = 0.16
	var plaster := _surf(Color(0.86, 0.83, 0.78), 0.85, 0.0, 0.2)
	plaster.normal_scale = 0.12
	var ceiling := _surf(Color(0.8, 0.78, 0.74), 0.9, 0.0, 0.2)
	ceiling.normal_scale = 0.06
	var wainscot := _tex_surf(Tex.panels(604, Color(0.27, 0.18, 0.11), 2, 4, 0.35), 0.42, 0.0, 1.0)
	wainscot.roughness = 0.55
	var walnut := _tex_surf(Tex.walnut(605), 0.6, 0.0, 0.7)
	walnut.roughness = 0.5
	var cream := _surf(Color(0.9, 0.87, 0.8), 0.5, 0.0, 0.2)
	cream.normal_scale = 0.04
	var leather := _tex_surf(Tex.leather(606), 1.2, 0.0, 0.9)
	leather.albedo_color = Color(0.52, 0.3, 0.17)
	var velvet := _tex_surf(Tex.cloth(607), 1.4, 0.0, 0.8)
	velvet.albedo_color = Color(0.2, 0.27, 0.31)
	var linen := _tex_surf(Tex.cloth(608), 1.4, 0.0, 0.6)
	linen.albedo_color = Color(0.88, 0.86, 0.8)
	var drape := _tex_surf(Tex.cloth(609), 0.9, 0.0, 0.7)
	drape.albedo_color = Color(0.36, 0.11, 0.1)
	var brass := _tex_surf(Tex.gunmetal(610), 1.0, 0.9, 0.4)
	brass.albedo_color = Color(0.86, 0.66, 0.32)
	brass.roughness = 0.35
	var steel := _tex_surf(Tex.gunmetal(611), 1.0, 0.85, 0.4)
	steel.albedo_color = Color(0.72, 0.74, 0.77)
	steel.roughness = 0.3
	var black := _surf(Color(0.05, 0.05, 0.055), 0.4, 0.6, 0.3)
	black.normal_scale = 0.05
	var ceramic := _surf(Color(0.92, 0.92, 0.9), 0.2, 0.0, 0.3)
	ceramic.normal_scale = 0.03
	var iglass := StandardMaterial3D.new()
	Build.props(iglass, {
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, albedo_color = Color(0.7, 0.85, 0.85, 0.16),
		roughness = 0.03, cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	var books: Array = []
	for c in [Color(0.45, 0.12, 0.1), Color(0.12, 0.18, 0.36), Color(0.36, 0.28, 0.1), Color(0.14, 0.3, 0.18),
			Color(0.6, 0.55, 0.45), Color(0.18, 0.12, 0.1), Color(0.3, 0.1, 0.16), Color(0.08, 0.08, 0.09)]:
		var b := _surf(c, 0.7, 0.0, 0.2)
		b.normal_scale = 0.08
		books.append(b)
	var dkwood := _tex_surf(Tex.walnut(612), 0.6, 0.0, 0.7)
	dkwood.albedo_color = Color(0.55, 0.5, 0.48)
	dkwood.roughness = 0.45
	var brushed := _tex_surf(Tex.gunmetal(613), 2.0, 0.95, 0.5)
	brushed.albedo_color = Color(0.8, 0.62, 0.34)
	brushed.roughness = 0.55
	var gilt := _tex_surf(Tex.gunmetal(614), 1.4, 0.9, 0.6)
	gilt.albedo_color = Color(0.74, 0.55, 0.26)
	gilt.roughness = 0.45
	var duvet := _tex_surf(Tex.cloth(615), 1.6, 0.0, 0.6)
	duvet.albedo_color = Color(0.82, 0.8, 0.76)
	var globe := _tex_surf(Tex.marble(616, Color(0.52, 0.44, 0.28), Color(0.3, 0.36, 0.3), Color(0.22, 0.17, 0.1), 3.0), 1.4, 0.0, 0.3)
	globe.roughness = 0.4
	var mirror := Build.mat({albedo_color = Color(0.86, 0.88, 0.9), metallic = 1.0, roughness = 0.04})
	var water := Build.mat({albedo_color = Color(0.1, 0.2, 0.22), metallic = 0.2, roughness = 0.02})
	var crystal := StandardMaterial3D.new()
	Build.props(crystal, {
		albedo_color = Color(0.92, 0.95, 1.0), roughness = 0.02, metallic = 0.3, emission_enabled = true,
		emission = Color(0.8, 0.85, 1.0), emission_energy_multiplier = 0.5,
	})
	var shade := _tex_surf(Tex.cloth(617), 2.0, 0.0, 0.4)
	shade.albedo_color = Color(0.95, 0.9, 0.8)
	shade.emission_enabled = true
	shade.emission = Color(1.0, 0.78, 0.5)
	shade.emission_energy_multiplier = 1.4
	var green := _pent_glow(Color(0.16, 0.42, 0.24), 0.9)
	green.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	green.roughness = 0.1
	var leaf := StandardMaterial3D.new()
	Build.props(leaf, {
		albedo_texture = Tex.leaves(618, Color(0.2, 0.36, 0.17)),
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, alpha_scissor_threshold = 0.5,
		roughness = 0.45, texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
	})
	var skyglass := StandardMaterial3D.new()
	Build.props(skyglass, {
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, albedo_color = Color(0.35, 0.42, 0.52, 0.22),
		roughness = 0.04, cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	var pile := _tex_surf(Tex.cloth(619), 2.0, 0.0, 0.6)
	pile.albedo_color = Color(0.22, 0.16, 0.13)
	# the hero textures, mapped once across one object
	var rugs: Array = [
		Tex.rug(631, Color(0.36, 0.08, 0.07), Color(0.1, 0.1, 0.18), Color(0.72, 0.56, 0.3), 192),
		Tex.rug(632, Color(0.08, 0.12, 0.22), Color(0.32, 0.08, 0.07), Color(0.75, 0.6, 0.32), 192),
		Tex.rug(633, Color(0.62, 0.56, 0.46), Color(0.2, 0.26, 0.27), Color(0.4, 0.22, 0.15), 192),
		Tex.rug(634, Color(0.14, 0.14, 0.15), Color(0.28, 0.25, 0.22), Color(0.55, 0.5, 0.42), 192)]
	var art: Array = []
	for p in [[[Color(0.85, 0.55, 0.35), Color(0.35, 0.3, 0.45), Color(0.2, 0.25, 0.2), Color(0.15, 0.18, 0.14), Color(0.1, 0.1, 0.08)], false],
			[[Color(0.12, 0.2, 0.34), Color(0.6, 0.62, 0.6), Color(0.7, 0.25, 0.15), Color(0.85, 0.8, 0.65), Color(0.1, 0.1, 0.12)], true],
			[[Color(0.75, 0.75, 0.7), Color(0.55, 0.6, 0.7), Color(0.55, 0.35, 0.15), Color(0.4, 0.22, 0.1), Color(0.2, 0.14, 0.08)], false],
			[[Color(0.8, 0.7, 0.55), Color(0.55, 0.2, 0.12), Color(0.15, 0.15, 0.18), Color(0.85, 0.6, 0.2), Color(0.3, 0.35, 0.4)], true],
			[[Color(0.1, 0.12, 0.22), Color(0.35, 0.4, 0.55), Color(0.12, 0.16, 0.18), Color(0.08, 0.1, 0.1), Color(0.05, 0.05, 0.06)], false],
			[[Color(0.8, 0.82, 0.75), Color(0.6, 0.7, 0.65), Color(0.3, 0.42, 0.25), Color(0.2, 0.3, 0.18), Color(0.12, 0.18, 0.1)], false]]:
		var am := Build.mat({albedo_texture = Tex.painting(640 + art.size(), p[0], p[1], 128), roughness = 0.55})
		art.append(am)
	var film := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED,
		albedo_texture = (art[4] as StandardMaterial3D).albedo_texture, albedo_color = Color(0.75, 0.8, 0.95),
	})
	# the rooms' own walls (see _pent_finish): one damask, tinted three ways
	var dam := Tex.damask(650, Color(0.74, 0.74, 0.74), Color(1.0, 1.0, 1.0))
	var fin := {}
	for e in [["library", Color(0.23, 0.39, 0.28)], ["dining", Color(0.52, 0.13, 0.11)], ["bedroom", Color(0.5, 0.57, 0.66)]]:
		var dm := _tex_surf(dam, 1.1, 0.0, 0.45)
		dm.albedo_color = e[1]
		fin[e[0]] = dm
	for e in [["lounge", Color(0.62, 0.51, 0.37)], ["study", Color(0.2, 0.26, 0.4)], ["kitchen", Color(0.66, 0.7, 0.64)]]:
		var paint := _surf(e[1], 0.8, 0.0, 0.2)
		paint.normal_scale = 0.12
		fin[e[0]] = paint
	var acoustic := _tex_surf(Tex.cloth(653), 2.2, 0.0, 0.5)
	acoustic.albedo_color = Color(0.26, 0.26, 0.3)
	fin["media"] = acoustic
	fin["ensuite"] = marble
	fin["pantry"] = fin["kitchen"]
	fin["dressing"] = fin["bedroom"]
	fin["bar"] = fin["library"]          # (green damask)
	var ceils := {}
	for e in [["ceilwarm", Color(0.78, 0.72, 0.62)], ["ceilgold", Color(0.8, 0.7, 0.5)], ["ceilblue", Color(0.7, 0.74, 0.78)], ["ceildark", Color(0.05, 0.05, 0.06)]]:
		var cm := _surf(e[1], 0.9, 0.0, 0.2)
		cm.normal_scale = 0.06
		ceils[e[0]] = cm
	_pm = {"finish": fin, "oak": oak, "marble": marble, "nero": nero, "plaster": plaster, "ceiling": ceiling,
		"wainscot": wainscot, "walnut": walnut, "dkwood": dkwood, "cream": cream, "leather": leather, "velvet": velvet,
		"linen": linen, "drape": drape, "duvet": duvet, "brass": brass, "brushed": brushed, "gilt": gilt,
		"steel": steel, "black": black, "ceramic": ceramic, "pot": _surf(Color(0.08, 0.085, 0.09), 0.15, 0.0, 0.2),
		"soil": _surf(Color(0.09, 0.07, 0.05), 0.95, 0.0, 0.5), "iglass": iglass, "skyglass": skyglass,
		"mirror": mirror, "water": water, "crystal": crystal, "shade": shade, "green": green, "leaf": leaf,
		"globe": globe, "pile": pile, "books": books, "rugs": rugs, "art": art, "film": film,
		"bulb": _pent_glow(Color(1.0, 0.88, 0.66), 2.6), "candle": _surf(Color(0.93, 0.9, 0.82), 0.5, 0.0, 0.2),
		"flame": _pent_glow(Color(1.0, 0.72, 0.35), 4.0), "fire": _pent_glow(Color(1.0, 0.46, 0.12), 3.2),
		"ember": _pent_glow(Color(0.9, 0.22, 0.05), 2.0), "soot": _surf(Color(0.03, 0.028, 0.026), 0.95, 0.0, 0.3),
		"log": _tex_surf(Tex.bark(620, Color(0.18, 0.13, 0.1), 7), 1.6), "fruit": _surf(Color(0.85, 0.42, 0.08), 0.35, 0.0, 0.2),
		"screen": _pent_glow(Color(0.3, 0.45, 0.7), 0.9), "amber": _pent_glow(Color(1.0, 0.6, 0.2), 2.5),
		"glass": FortKit.rain_glass()}
	_pm.merge(ceils)

# The night: a storm sky lit from below by the city, cool storm light through the
# glass, a dim warm ambient, and the rooms lit by their own lamps; screen-space
# bounce light and reflections so the marble and the polish read as such.
func _build_penthouse_env() -> void:
	_storm_light = DirectionalLight3D.new()
	Build.props(_storm_light, {
		rotation = Vector3(deg_to_rad(-34.0), deg_to_rad(30.0), 0.0),   # low: the mullions fall across the floor
		light_color = Color(0.6, 0.68, 0.88), light_energy = 0.42, shadow_enabled = true, light_angular_distance = 0.8,
		directional_shadow_max_distance = 80.0,
		directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
	})
	add_child(_storm_light)
	_storm_t = randf_range(3.0, 7.0)
	_pent_sky = FortKit.storm_sky()
	var sky := Sky.new()
	sky.sky_material = _pent_sky
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky,
		ambient_light_source = Environment.AMBIENT_SOURCE_COLOR, ambient_light_color = Color(0.62, 0.56, 0.5),
		ambient_light_energy = 0.42, reflected_light_source = Environment.REFLECTION_SOURCE_SKY,
		tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.05, tonemap_white = 5.0,
		ssao_enabled = true, ssao_radius = 1.0, ssao_intensity = 1.4, ssil_enabled = true, ssil_radius = 4.0,
		ssil_intensity = 1.0, ssr_enabled = true, ssr_max_steps = 48, ssr_fade_in = 0.15, ssr_fade_out = 2.0,
		ssr_depth_tolerance = 0.3, glow_enabled = true, glow_intensity = 0.6, glow_bloom = 0.06,
		glow_hdr_threshold = 1.2, fog_enabled = true, fog_density = 0.0014,
		fog_light_color = Color(0.05, 0.05, 0.07), fog_sky_affect = 0.25, adjustment_enabled = true,
		adjustment_contrast = 1.06, adjustment_saturation = 1.05,
	})
	_add_env(env)

# Lightning: the storm light spikes in a double flicker, the sky and the wet
# glass flash white with it, and the thunder rolls in late.
func _lightning() -> void:
	if _storm_light == null or not is_instance_valid(_storm_light):
		return
	var tw := create_tween()
	tw.tween_property(_storm_light, "light_energy", 3.2, 0.04)
	tw.tween_property(_storm_light, "light_energy", 0.7, 0.09)
	tw.tween_property(_storm_light, "light_energy", 2.4, 0.05)
	tw.tween_property(_storm_light, "light_energy", _storm_rest, 0.35)
	var tf := create_tween()
	tf.tween_method(_pent_flash, 0.0, 1.0, 0.04)
	tf.tween_method(_pent_flash, 1.0, 0.25, 0.09)
	tf.tween_method(_pent_flash, 0.25, 0.8, 0.05)
	tf.tween_method(_pent_flash, 0.8, 0.0, 0.45)
	if _pent_skypane != null:
		var tp := create_tween()
		tp.tween_property(_pent_skypane, "emission_energy_multiplier", 5.0, 0.04)
		tp.tween_property(_pent_skypane, "emission_energy_multiplier", 1.2, 0.09)
		tp.tween_property(_pent_skypane, "emission_energy_multiplier", 3.6, 0.05)
		tp.tween_property(_pent_skypane, "emission_energy_multiplier", 0.6, 0.4)
	get_tree().create_timer(randf_range(0.4, 1.2), false).timeout.connect(func() -> void:
		Sfx.play_2d(self, "explosion", _thunder_db, randf_range(0.3, 0.42)))

# The Penthouse's weather is the run's storm (Main.storm_level), seen through
# the glass: CLOUDY a dry night, DRIZZLE a fine rain and beads on the panes,
# RAIN rain running down them and lightning now and then, DOWNPOUR (the storm
# this map was first built in) sheets of it and lightning often, TYPHOON rain
# driven near flat and the sky lit every few seconds. Its sound comes through
# the glass, muffled. (It was the same downpour on every visit until
# 2026-11-16, asked for.) The title screen keeps its own.
const PENT_STORM := [
	# sheets of rain outside: how many, how slanted, how fast, how thick; the glass: streaks, beads; lightning every [min, max] s (none: x 0); the storm light; thunder; the rain's sound
	{"rain": 0, "slant": 0.0, "speed": Vector2(0.0, 0.0), "alpha": 0.0, "streaks": 0.0, "beads": 0.0, "bolt": Vector2(0.0, 0.0), "light": 0.5, "thunder": -14.0, "hiss": -80.0},
	{"rain": 140, "slant": 0.08, "speed": Vector2(16.0, 22.0), "alpha": 0.18, "streaks": 0.2, "beads": 0.6, "bolt": Vector2(0.0, 0.0), "light": 0.46, "thunder": -14.0, "hiss": -30.0},
	{"rain": 300, "slant": 0.14, "speed": Vector2(20.0, 28.0), "alpha": 0.26, "streaks": 0.7, "beads": 1.0, "bolt": Vector2(14.0, 28.0), "light": 0.44, "thunder": -13.0, "hiss": -25.0},
	{"rain": 420, "slant": 0.18, "speed": Vector2(22.0, 30.0), "alpha": 0.3, "streaks": 1.0, "beads": 1.0, "bolt": Vector2(7.0, 16.0), "light": 0.42, "thunder": -10.0, "hiss": -21.0},
	{"rain": 600, "slant": 0.6, "speed": Vector2(28.0, 38.0), "alpha": 0.36, "streaks": 1.0, "beads": 1.0, "bolt": Vector2(3.0, 8.0), "light": 0.36, "thunder": -6.0, "hiss": -17.0},
]

func _pent_weather() -> void:
	var w: Dictionary = PENT_STORM[clampi(storm_level(), 0, 4)]
	if int(w["rain"]) > 0:
		for rp in [[Vector3(0.0, 8.0, -37.5), Vector3(52.0, 3.0, 1.5)],
				[Vector3(0.0, 8.0, 37.5), Vector3(52.0, 3.0, 1.5)],
				[Vector3(52.5, 8.0, 0.0), Vector3(1.5, 3.0, 37.0)],
				[Vector3(-52.5, 8.0, 0.0), Vector3(1.5, 3.0, 37.0)]]:
			_rain_sheet(rp[0], rp[1], int(w["rain"]), float(w["slant"]), w["speed"], float(w["alpha"]))
		var hiss := AudioStreamPlayer.new()
		Build.props(hiss, {stream = Sfx._stream("rain"), volume_db = float(w["hiss"])})
		hiss.add_to_group("weather")
		add_child(hiss)
		hiss.play()
	var g = _pm.get("glass")
	if g != null:
		(g as ShaderMaterial).set_shader_parameter("streaks", float(w["streaks"]))
		(g as ShaderMaterial).set_shader_parameter("beads", float(w["beads"]))
	_storm_every = w["bolt"]
	_storm_rest = float(w["light"])
	_thunder_db = float(w["thunder"])
	if _storm_light != null:
		_storm_light.light_energy = _storm_rest
	_storm_t = randf_range(_storm_every.x * 0.4, _storm_every.y * 0.6) if _storm_every.x > 0.0 else INF

func _pent_flash(v: float) -> void:
	if _pent_sky != null:
		_pent_sky.set_shader_parameter("flash", v)
	var g = _pm.get("glass")
	if g != null:
		(g as ShaderMaterial).set_shader_parameter("flash", v)

# Reflection probes, one per room and hall, captured once: the marble, the
# polish and the mirror reflect the room they're in, not the night sky. All
# that's been built is put on render layer 2 as well and the probes see only
# that layer, so the garrison (spawned after this) is never baked in.
func _pent_probes() -> void:
	for g in find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).layers |= 2
	for r in [[Vector3(-37.5, 2.5, 14.25), Vector3(23.0, 5.0, 21.5)], [Vector3(-14.75, 2.5, 14.25), Vector3(22.5, 5.0, 21.5)],
			[Vector3(-14.75, 2.5, -15.25), Vector3(22.5, 5.0, 23.5)], [Vector3(-37.5, 2.5, -15.25), Vector3(23.0, 5.0, 23.5)],
			[Vector3(14.75, 2.5, 14.25), Vector3(22.5, 5.0, 21.5)], [Vector3(37.5, 2.5, 14.25), Vector3(23.0, 5.0, 21.5)],
			[Vector3(14.75, 2.5, -15.25), Vector3(22.5, 5.0, 23.5)], [Vector3(37.5, 2.5, -15.25), Vector3(23.0, 5.0, 23.5)],
			[Vector3(0.0, 2.5, 30.0), Vector3(100.0, 5.0, 10.0)], [Vector3(0.0, 2.5, -31.0), Vector3(100.0, 5.0, 8.0)],
			[Vector3(0.0, 2.5, -1.0), Vector3(7.0, 5.0, 52.0)], [Vector3(0.0, 2.5, 0.0), Vector3(98.0, 5.0, 7.0)]]:
		var p := ReflectionProbe.new()
		Build.props(p, {
			position = r[0], size = r[1], origin_offset = Vector3(0.0, -0.9, 0.0), box_projection = true,
			interior = true, ambient_mode = ReflectionProbe.AMBIENT_DISABLED,
			update_mode = ReflectionProbe.UPDATE_ONCE, cull_mask = 2, blend_distance = 0.6,
		})
		add_child(p)

func _pent_glow(col: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	Build.props(m, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true, emission = col,
		emission_energy_multiplier = e, albedo_color = col,
	})
	return m

# Small builders for the merged geometry: a (chamfered) block, a cylinder.
func _pb(size: Vector3, pos: Vector3, mat: Material, collide := false, bevel := -1.0, rot := Vector3.ZERO) -> void:
	if _hole_box(size, Transform3D(Basis.from_euler(rot), pos), mat, collide, bevel, true):
		return
	_fk.box(size, Transform3D(Basis.from_euler(rot), pos), mat, collide, bevel)

func _pc(r0: float, r1: float, h: float, pos: Vector3, mat: Material, collide := false, seg := 16, rot := Vector3.ZERO) -> void:
	_fk.cyl(r0, r1, h, Transform3D(Basis.from_euler(rot), pos), mat, collide, seg)

# The shell: oak floors in the rooms, marble in the foyer, halls and gallery
# with a black inlay band; rain-streaked floor-to-ceiling glass in slim black
# frames, a marble sill along it, heavy drapes gathered at the bays; the ceiling
# stepping down over the halls and opening into a storm skylight at the crossing.
func _penthouse_shell() -> void:
	var m: Dictionary = _pm
	_add_box(Vector3(100.0, 1.0, 70.0), Vector3(0.0, -0.5, 0.0), m["oak"], 0.0)
	# marble runs (no collision: they lie on the oak)
	_pb(Vector3(100.0, 0.02, 10.0), Vector3(0.0, 0.01, 30.0), m["marble"], false, 0.0)
	_pb(Vector3(100.0, 0.02, 8.0), Vector3(0.0, 0.01, -31.0), m["marble"], false, 0.0)
	_pb(Vector3(98.0, 0.024, 7.0), Vector3(0.0, 0.012, 0.0), m["marble"], false, 0.0)
	_pb(Vector3(7.0, 0.028, 52.0), Vector3(0.0, 0.014, -1.0), m["marble"], false, 0.0)
	for s in [-1.0, 1.0]:
		_pb(Vector3(98.0, 0.032, 0.22), Vector3(0.0, 0.016, s * 3.3), m["nero"], false, 0.0)
		_pb(Vector3(0.22, 0.034, 52.0), Vector3(s * 3.3, 0.017, -1.0), m["nero"], false, 0.0)
	_pb(Vector3(100.0, 0.03, 0.25), Vector3(0.0, 0.015, 25.4), m["nero"], false, 0.0)
	_pb(Vector3(100.0, 0.03, 0.25), Vector3(0.0, 0.015, -27.4), m["nero"], false, 0.0)
	# the lid, round the skylight shaft over the crossing
	_add_box(Vector3(100.0, 0.5, 31.8), Vector3(0.0, 5.25, 19.1), m["ceiling"], 0.0)
	_add_box(Vector3(100.0, 0.5, 31.8), Vector3(0.0, 5.25, -19.1), m["ceiling"], 0.0)
	_add_box(Vector3(46.8, 0.5, 6.4), Vector3(-26.6, 5.25, 0.0), m["ceiling"], 0.0)
	_add_box(Vector3(46.8, 0.5, 6.4), Vector3(26.6, 5.25, 0.0), m["ceiling"], 0.0)
	# the curtain glass — closed, and it stays closed
	var glass: Material = m["glass"]
	_fk.box(Vector3(100.0, 5.0, 0.3), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.5, -35.0)), glass, true, 0.0, false)
	_fk.box(Vector3(100.0, 5.0, 0.3), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.5, 35.0)), glass, true, 0.0, false)
	_fk.box(Vector3(0.3, 5.0, 70.0), Transform3D(Basis.IDENTITY, Vector3(50.0, 2.5, 0.0)), glass, true, 0.0, false)
	_fk.box(Vector3(0.3, 5.0, 70.0), Transform3D(Basis.IDENTITY, Vector3(-50.0, 2.5, 0.0)), glass, true, 0.0, false)
	# frames: mullions every 5 m with a cover cap, a transom near the head, the sill
	for mx in range(-50, 51, 5):
		for zs in [-35.0, 35.0]:
			_pb(Vector3(0.16, 5.0, 0.32), Vector3(float(mx), 2.5, zs), m["black"], true, 0.02)
			_pb(Vector3(0.24, 5.0, 0.06), Vector3(float(mx), 2.5, zs - signf(zs) * 0.19), m["black"], false, 0.01)
	for mz in range(-35, 36, 5):
		for xs in [-50.0, 50.0]:
			_pb(Vector3(0.32, 5.0, 0.16), Vector3(xs, 2.5, float(mz)), m["black"], true, 0.02)
			_pb(Vector3(0.06, 5.0, 0.24), Vector3(xs - signf(xs) * 0.19, 2.5, float(mz)), m["black"], false, 0.01)
	for zs in [-35.0, 35.0]:
		_pb(Vector3(100.0, 0.12, 0.3), Vector3(0.0, 4.55, zs), m["black"], false, 0.01)
		_pb(Vector3(100.0, 0.3, 0.42), Vector3(0.0, 0.15, zs - signf(zs) * 0.33), m["marble"], true, 0.04)
	for xs in [-50.0, 50.0]:
		_pb(Vector3(0.3, 0.12, 70.0), Vector3(xs, 4.55, 0.0), m["black"], false, 0.01)
		_pb(Vector3(0.42, 0.3, 70.0), Vector3(xs - signf(xs) * 0.33, 0.15, 0.0), m["marble"], true, 0.04)
	# drapes gathered at the bays of the rooms that look out, on a brass rod
	for d in [[Vector3(0.0, 0.0, -34.3), true, 98.0], [Vector3(-49.3, 0.0, 14.0), false, 21.0],
			[Vector3(49.3, 0.0, 14.0), false, 21.0], [Vector3(49.3, 0.0, -15.0), false, 23.0]]:
		_pent_drapes(d[0], d[1], d[2])
	# the corridor ceilings drop between the walls, a cream moulding along each
	# edge and a line of recessed downlights down the middle
	var down := _pent_glow(Color(1.0, 0.9, 0.72), 3.0)
	for so in [[Vector3(6.7, 0.55, 23.2), Vector3(0.0, 4.725, -15.25)], [Vector3(6.7, 0.55, 21.2), Vector3(0.0, 4.725, 14.25)],
			[Vector3(45.35, 0.55, 6.7), Vector3(-26.325, 4.725, 0.0)], [Vector3(45.35, 0.55, 6.7), Vector3(26.325, 4.725, 0.0)]]:
		var sz: Vector3 = so[0]
		var sp: Vector3 = so[1]
		_pb(sz, sp, m["ceiling"], false, 0.0)
		if sz.x < sz.z:
			for s in [-1.0, 1.0]:
				_pb(Vector3(0.12, 0.1, sz.z), sp + Vector3(s * (sz.x * 0.5 - 0.06), -0.32, 0.0), m["cream"], false, 0.03)
			var z := sp.z - sz.z * 0.5 + 2.0
			while z < sp.z + sz.z * 0.5 - 1.0:
				_pc(0.09, 0.09, 0.02, Vector3(0.0, 4.445, z), down, false, 12)
				z += 4.0
		else:
			for s in [-1.0, 1.0]:
				_pb(Vector3(sz.x, 0.1, 0.12), sp + Vector3(0.0, -0.32, s * (sz.z * 0.5 - 0.06)), m["cream"], false, 0.03)
			var x := sp.x - sz.x * 0.5 + 2.0
			while x < sp.x + sz.x * 0.5 - 1.0:
				_pc(0.09, 0.09, 0.02, Vector3(x, 4.445, 0.0), down, false, 12)
				x += 4.0
	_pent_skylight()
	# a fill in every room and hall, each in its room's mood (amber in the
	# library, a clean white in the kitchen and bath, the media room's blue),
	# cooler ones down the corridors
	for r in [[Vector3(-37.0, 0, 14.0), Color(1.0, 0.78, 0.5), 1.6], [Vector3(-15.0, 0, 14.0), Color(1.0, 0.8, 0.56), 1.6],
			[Vector3(-37.0, 0, -15.0), Color(0.96, 0.95, 0.9), 2.0], [Vector3(-15.0, 0, -15.0), Color(1.0, 0.8, 0.58), 1.5],
			[Vector3(15.0, 0, 14.0), Color(1.0, 0.82, 0.6), 1.8], [Vector3(37.0, 0, 14.0), Color(0.62, 0.68, 0.95), 1.5],
			[Vector3(15.0, 0, -15.0), Color(1.0, 0.8, 0.62), 1.5], [Vector3(37.0, 0, -15.0), Color(0.9, 0.95, 1.0), 1.9],
			[Vector3(0.0, 0, 30.0), Color(1.0, 0.84, 0.62), 1.9], [Vector3(0.0, 0, -31.0), Color(1.0, 0.84, 0.62), 1.9]]:
		var l := OmniLight3D.new()
		Build.props(l, {light_color = r[1], omni_range = 16.0, light_energy = r[2]})
		var rp: Vector3 = r[0]
		l.position = Vector3(rp.x, 2.7, rp.z)
		add_child(l)
	for cp in [Vector3(0.0, 3.9, -12.0), Vector3(0.0, 3.9, 12.0), Vector3(-22.0, 3.9, 0.0), Vector3(22.0, 3.9, 0.0),
			Vector3(-40.0, 3.9, 0.0), Vector3(40.0, 3.9, 0.0)]:
		_omni(cp, Color(0.95, 0.88, 0.8), 12.0, 1.0)

# Drapes at a run of glass: pairs of heavy curtains gathered at every other bay,
# their folds as alternating pleats, hung from a brass rod.
func _pent_drapes(c: Vector3, along_x: bool, length: float) -> void:
	var m: Dictionary = _pm
	var rod := Vector3(length, 0.07, 0.07) if along_x else Vector3(0.07, 0.07, length)
	_pb(rod, c + Vector3(0.0, 4.7, 0.0), m["brass"], false, 0.0)
	var n := int(length / 10.0)
	for i in n + 1:
		var a := -length * 0.5 + float(i) * 10.0
		for side in [-0.75, 0.75]:
			for k in 5:
				var along: float = a + side + (float(k) - 2.0) * 0.21
				if absf(along) > length * 0.5:
					continue
				var depth := 0.05 * (1.0 if k % 2 == 0 else -1.0)
				var sz := Vector3(0.24, 4.6, 0.14) if along_x else Vector3(0.14, 4.6, 0.24)
				var p := c + (Vector3(along, 2.38, depth) if along_x else Vector3(depth, 2.38, along))
				_pb(sz, p, m["drape"], false, 0.05)

# The skylight over the central crossing: a shaft up through the lid to a pane
# of glass with the storm right above it, so every strike lights the crossing.
# A cool cove round the top of the shaft flares with it.
func _pent_skylight() -> void:
	var m: Dictionary = _pm
	for w in [[Vector3(6.8, 1.6, 0.3), Vector3(0.0, 5.75, -3.35)], [Vector3(6.8, 1.6, 0.3), Vector3(0.0, 5.75, 3.35)],
			[Vector3(0.3, 1.6, 6.4), Vector3(-3.35, 5.75, 0.0)], [Vector3(0.3, 1.6, 6.4), Vector3(3.35, 5.75, 0.0)]]:
		_pb(w[0], w[1], m["ceiling"], false, 0.0)
	for s in [-1.0, 1.0]:
		_pb(Vector3(6.8, 0.14, 0.24), Vector3(0.0, 4.93, s * 3.12), m["cream"], false, 0.03)
		_pb(Vector3(0.24, 0.14, 6.4), Vector3(s * 3.12, 4.93, 0.0), m["cream"], false, 0.03)
	_fk.box(Vector3(6.4, 0.04, 6.4), Transform3D(Basis.IDENTITY, Vector3(0.0, 6.5, 0.0)), m["skyglass"], false, 0.0, false)
	for g in [-1.6, 0.0, 1.6]:
		_pb(Vector3(0.1, 0.1, 6.4), Vector3(g, 6.45, 0.0), m["black"], false, 0.01)
		_pb(Vector3(6.4, 0.1, 0.1), Vector3(0.0, 6.45, g), m["black"], false, 0.01)
	_pent_skypane = _pent_glow(Color(0.42, 0.52, 0.75), 0.6)
	for s in [-1.0, 1.0]:
		_fk.box(Vector3(6.3, 0.03, 0.06), Transform3D(Basis.IDENTITY, Vector3(0.0, 6.36, s * 3.17)), _pent_skypane, false, 0.0, false)
		_fk.box(Vector3(0.06, 0.03, 6.3), Transform3D(Basis.IDENTITY, Vector3(s * 3.17, 6.36, 0.0)), _pent_skypane, false, 0.0, false)

# The floor plan: full-height walls carve the plate into eight rooms off a
# cross-shaped corridor spine. Sightlines die at every wall; you move room to
# room through cased doorways. Nothing here is chest-high.
# The E–W walls run on to the glass (they stopped at x +-49, 0.85 m short of
# it: a gap at every window end you could see the storm through).
const PENT_GLASS_IN := 49.85

func _penthouse_walls() -> void:
	var runs := [
		# N–S corridor walls (x = ±3.5), open at the crossing and one door per room
		[Vector2(-3.5, -27.0), Vector2(-3.5, 25.0), [[-15.0, 2.4], [0.0, 7.0], [15.0, 2.4]]],
		[Vector2(3.5, -27.0), Vector2(3.5, 25.0), [[-15.0, 2.4], [0.0, 7.0], [15.0, 2.4]]],
		# E–W corridor walls (z = ±3.5)
		[Vector2(-PENT_GLASS_IN, 3.5), Vector2(PENT_GLASS_IN, 3.5), [[-37.0, 2.4], [0.0, 7.0], [37.0, 2.4]]],
		[Vector2(-PENT_GLASS_IN, -3.5), Vector2(PENT_GLASS_IN, -3.5), [[-37.0, 2.4], [-28.75, 2.4], [0.0, 7.0], [37.0, 2.4]]],   # (-28.75: the pantry's)
		# foyer divider (z = 25) and gallery divider (z = -27)
		[Vector2(-PENT_GLASS_IN, 25.0), Vector2(PENT_GLASS_IN, 25.0), [[-14.0, 2.6], [0.0, 7.0], [14.0, 2.6], [47.0, 2.4]]],     # (47: the bar's)
		[Vector2(-PENT_GLASS_IN, -27.0), Vector2(PENT_GLASS_IN, -27.0), [[-14.0, 2.6], [0.0, 7.0], [5.4, 2.4], [14.0, 2.6]]],   # (5.4: the dressing room's)
		# sub-dividers splitting each quadrant into two rooms (x = ±26)
		[Vector2(-26.0, 3.5), Vector2(-26.0, 25.0), [[14.0, 2.4]]],
		[Vector2(-26.0, -27.0), Vector2(-26.0, -3.5), [[-14.0, 2.4]]],
		[Vector2(26.0, 3.5), Vector2(26.0, 25.0), [[14.0, 2.4]]],
		[Vector2(26.0, -27.0), Vector2(26.0, -3.5), [[-14.0, 2.4]]],
		# the small rooms (2026-11-16, asked for: a few more rooms, a little more
		# complex, no bigger): each a corner of a big room, each with a second door
		# out, so they are ways round and not dead ends (PENT_SUBROOMS)
		[Vector2(-31.5, -10.0), Vector2(-31.5, -3.5), [[-6.75, 2.4]]],     # the butler's pantry: from the kitchen...
		[Vector2(-31.5, -10.0), Vector2(-26.0, -10.0), []],               # ...(out to the corridor at x -28.75)
		[Vector2(11.0, -27.0), Vector2(11.0, -20.5), [[-23.75, 2.4]]],     # the dressing room: from the bedroom...
		[Vector2(3.5, -20.5), Vector2(11.0, -20.5), []],                  # ...(out to the gallery at x 5.4)
		[Vector2(44.0, 15.0), Vector2(44.0, 25.0), [[19.0, 2.4]]],         # the bar: from the media room...
		[Vector2(44.0, 15.0), Vector2(PENT_GLASS_IN, 15.0), []],          # ...(out to the foyer at x 47)
	]
	for r in runs:
		_pent_partition(r[0], r[1], r[2])

# One interior wall run a→b, broken by door gaps.
func _pent_partition(a: Vector2, b: Vector2, doors: Array) -> void:
	var along_x := absf(b.x - a.x) > absf(b.y - a.y)
	var lo: float
	var hi: float
	var fixed: float
	if along_x:
		lo = minf(a.x, b.x); hi = maxf(a.x, b.x); fixed = a.y
	else:
		lo = minf(a.y, b.y); hi = maxf(a.y, b.y); fixed = a.x
	var gaps := doors.duplicate()
	gaps.sort_custom(func(p, q): return p[0] < q[0])
	var cur := lo
	for g in gaps:
		var g0: float = g[0] - g[1] * 0.5
		var g1: float = g[0] + g[1] * 0.5
		if g0 > cur + 0.05:
			_pent_wall_seg(cur, g0, fixed, along_x)
		_pent_header(g[0], g[1], fixed, along_x)
		cur = g1
	if hi > cur + 0.05:
		_pent_wall_seg(cur, hi, fixed, along_x)

# Where a point `a` along a wall run, `out` off its face and `y` up, is.
static func _wall_at(a: float, fixed: float, along_x: bool, out: float, y: float) -> Vector3:
	return Vector3(a, y, fixed + out) if along_x else Vector3(fixed + out, y, a)

static func _wall_size(len: float, h: float, d: float, along_x: bool) -> Vector3:
	return Vector3(len, h, d) if along_x else Vector3(d, h, len)

# A wall segment: plaster above, walnut-panelled wainscot below with a chair
# rail, a walnut skirting, and a two-step cream crown, on both faces.
func _pent_wall_seg(lo: float, hi: float, fixed: float, along_x: bool) -> void:
	var m: Dictionary = _pm
	var h := 5.0
	var t := 0.3
	var len := hi - lo
	var mid := (lo + hi) * 0.5
	_add_box(_wall_size(len, h, t, along_x), _wall_at(mid, fixed, along_x, 0.0, h * 0.5), m["plaster"], 0.0)
	for s in [-1.0, 1.0]:
		_pb(_wall_size(len, 1.15, 0.04, along_x), _wall_at(mid, fixed, along_x, s * (t * 0.5 + 0.02), 0.575), m["wainscot"], false, 0.0)
		_pb(_wall_size(len, 0.07, 0.08, along_x), _wall_at(mid, fixed, along_x, s * (t * 0.5 + 0.04), 1.17), m["walnut"], false, 0.02)
		_pb(_wall_size(len, 0.2, 0.06, along_x), _wall_at(mid, fixed, along_x, s * (t * 0.5 + 0.05), 0.1), m["walnut"], false, 0.015)
		_pb(_wall_size(len, 0.16, 0.12, along_x), _wall_at(mid, fixed, along_x, s * (t * 0.5 + 0.06), 4.86), m["cream"], false, 0.03)
		_pb(_wall_size(len, 0.08, 0.22, along_x), _wall_at(mid, fixed, along_x, s * (t * 0.5 + 0.11), 4.96), m["cream"], false, 0.02)
		_pent_finish(lo, hi, fixed, along_x, s)

# A doorway: the lintel over it (blocks over-door sightlines) and a cream
# architrave cased round it on both faces.
func _pent_header(centre: float, width: float, fixed: float, along_x: bool) -> void:
	var m: Dictionary = _pm
	var door_h := 3.1
	var lintel_h := 5.0 - door_h
	var t := 0.3
	_add_box(_wall_size(width, lintel_h, t, along_x), _wall_at(centre, fixed, along_x, 0.0, door_h + lintel_h * 0.5), m["plaster"], 0.0)
	if width > 4.0:
		return                         # the wide openings at the crossing are left plain
	for s in [-1.0, 1.0]:
		var o: float = s * (t * 0.5 + 0.03)
		for j in [-1.0, 1.0]:
			_pb(_wall_size(0.16, door_h + 0.08, 0.06, along_x), _wall_at(centre + j * (width * 0.5 + 0.08), fixed, along_x, o, (door_h + 0.08) * 0.5), m["cream"], false, 0.02)
		_pb(_wall_size(width + 0.48, 0.18, 0.07, along_x), _wall_at(centre, fixed, along_x, o, door_h + 0.17), m["cream"], false, 0.02)
		_pb(_wall_size(width + 0.62, 0.07, 0.12, along_x), _wall_at(centre, fixed, along_x, s * (t * 0.5 + 0.06), door_h + 0.3), m["cream"], false, 0.02)
	for j in [-1.0, 1.0]:                # the reveal: the opening's own sides, lined in walnut
		_pb(_wall_size(0.04, door_h, t + 0.02, along_x), _wall_at(centre + j * (width * 0.5 - 0.02), fixed, along_x, 0.0, door_h * 0.5), m["walnut"], false, 0.0)


# ── Room finishes ───────────────────────────────────────────────────────────
# Each room has its own walls above the chair rail: the library in green
# damask, the dining room in oxblood, the bedroom in slate; the lounge a warm
# ochre and the study navy, both in picture-frame panels; the kitchen a pale
# sage, the media room in charcoal acoustic cloth, the ensuite in marble. The
# halls keep their cream plaster, panelled, with sconces and small pictures.
const PENT_ROOMS := {
	"library": [-50.0, -26.0, 3.5, 25.0], "lounge": [-26.0, -3.5, 3.5, 25.0],
	"dining": [-26.0, -3.5, -27.0, -3.5], "kitchen": [-50.0, -26.0, -27.0, -3.5],
	"study": [3.5, 26.0, 3.5, 25.0], "media": [26.0, 50.0, 3.5, 25.0],
	"bedroom": [3.5, 26.0, -27.0, -3.5], "ensuite": [26.0, 50.0, -27.0, -3.5]}

# The small rooms cut out of three of them (their own walls and finish; under
# the big room's ceiling, in its reflection probe).
const PENT_SUBROOMS := {
	"pantry": [-31.5, -26.0, -10.0, -3.5], "dressing": [3.5, 11.0, -27.0, -20.5], "bar": [44.0, 50.0, 15.0, 25.0]}

static func _pent_room(p: Vector3) -> String:
	for k in PENT_SUBROOMS:
		var r: Array = PENT_SUBROOMS[k]
		if p.x > float(r[0]) and p.x < float(r[1]) and p.z > float(r[2]) and p.z < float(r[3]):
			return k
	for k in PENT_ROOMS:
		var r: Array = PENT_ROOMS[k]
		if p.x > float(r[0]) and p.x < float(r[1]) and p.z > float(r[2]) and p.z < float(r[3]):
			return k
	return "hall"

# One face of a wall segment, finished by whichever room it looks into (a run
# that passes two rooms is cut where they meet). Panels are only queued here:
# they go up last (_pent_panels_build), round whatever was hung or stood there.
func _pent_finish(lo: float, hi: float, fixed: float, along_x: bool, s: float) -> void:
	var cuts: Array = [-31.5, -26.0, -3.5, 3.5, 11.0, 26.0, 44.0] if along_x else [-27.0, -20.5, -10.0, -3.5, 3.5, 15.0, 25.0]   # (the rooms' edges, the small rooms' too)
	var pts: Array = [lo]
	for c in cuts:
		if float(c) > lo + 0.05 and float(c) < hi - 0.05:
			pts.append(c)
	pts.append(hi)
	var fins: Dictionary = _pm["finish"]
	for j in pts.size() - 1:
		var a: float = pts[j]
		var b: float = pts[j + 1]
		var mid := (a + b) * 0.5
		var room := _pent_room(_wall_at(mid, fixed, along_x, s * 1.0, 2.0))
		if fins.has(room):
			_pb(_wall_size(b - a, 3.575, 0.022, along_x), _wall_at(mid, fixed, along_x, s * 0.161, 2.9925), fins[room], false, 0.0)
		if room == "media":
			# the acoustic cloth is stretched in panels: a dark joint every 1.2 m
			var x := a + 0.6
			while x < b - 0.3:
				_pb(_wall_size(0.025, 3.575, 0.03, along_x), _wall_at(x, fixed, along_x, s * 0.17, 2.9925), _pm["black"], false, 0.0)
				x += 1.2
		if room in ["lounge", "study", "hall"] and b - a > 1.4:
			var n := maxi(1, roundi((b - a - 0.7) / 2.3))
			var pw := (b - a - 0.7 - float(n - 1) * 0.35) / float(n)
			var corridor := room == "hall" and (absf(mid if along_x else fixed) < 3.6 or absf(fixed if along_x else mid) < 3.6)
			for k in n:
				var cx := a + 0.35 + pw * 0.5 + float(k) * (pw + 0.35)
				_pent_panels.append([cx, fixed, along_x, s, pw, room, k < n - 1, corridor])
		elif room in ["library", "dining", "media", "bedroom"] and b - a > 4.0:
			var x := a + 2.75
			while x < b - 2.0:
				_pent_wash.append([x, fixed, along_x, s])
				x += 5.5

# The panels, now that everything that hangs on or stands against a wall is
# known: a frame of moulding round each, skipped where it would run behind a
# painting, a bookcase or a hearth. Down the corridors every third gap carries
# a sconce (every other one lit), and every third panel a small picture.
func _pent_panels_build() -> void:
	var k := 0
	var g := 0
	var q := 0
	for pn in _pent_panels:
		var cx: float = pn[0]
		var fixed: float = pn[1]
		var along_x: bool = pn[2]
		var s: float = pn[3]
		var pw: float = pn[4]
		var room: String = pn[5]
		var y0 := 1.5
		var y1 := 4.45
		var sz := _wall_size(pw, y1 - y0, 0.6, along_x)
		var box := AABB(_wall_at(cx, fixed, along_x, s * 0.45, (y0 + y1) * 0.5) - sz * 0.5, sz)
		var blocked := false
		for b in _pent_blocks:
			if (b as AABB).grow(0.08).intersects(box):
				blocked = true
				break
		if blocked:
			continue
		var mat: Material = _pm["gilt"] if room == "study" else _pm["cream"]
		var o := s * 0.186
		for y in [y0, y1]:
			_pb(_wall_size(pw, 0.045, 0.025, along_x), _wall_at(cx, fixed, along_x, o, y), mat, false, 0.008)
		for e in [-1.0, 1.0]:
			_pb(_wall_size(0.045, y1 - y0 + 0.045, 0.025, along_x), _wall_at(cx + e * pw * 0.5, fixed, along_x, o, (y0 + y1) * 0.5), mat, false, 0.008)
		var n := Vector3(0.0, 0.0, s) if along_x else Vector3(s, 0.0, 0.0)
		var gap := _wall_at(cx + pw * 0.5 + 0.175, fixed, along_x, s * 0.172, 2.95)
		if room == "hall":
			k += 1
			if k % 3 == 0 and pw > 1.6:
				_pent_art(_wall_at(cx, fixed, along_x, s * 0.172, 2.95), along_x, minf(pw * 0.6, 1.5), 1.0, k, s)
			if bool(pn[6]) and bool(pn[7]):
				g += 1
				if g % 3 == 0:
					_pent_sconce(gap, n, g % 6 == 0)
		elif bool(pn[6]) and not _pent_blocked(gap, 0.3):
			q += 1
			if q % 2 == 0:
				_pent_sconce(gap, n, q % 4 == 0)
	# the papered and upholstered rooms get sconces at even spacing to wash them
	var j := 0
	for wp in _pent_wash:
		var s2: float = wp[3]
		var p := _wall_at(wp[0], wp[1], wp[2], s2 * 0.172, 2.85)
		if _pent_blocked(p, 0.35):
			continue
		j += 1
		_pent_sconce(p, Vector3(0.0, 0.0, s2) if bool(wp[2]) else Vector3(s2, 0.0, 0.0), j % 2 == 0)

func _pent_blocked(p: Vector3, r: float) -> bool:
	var box := AABB(p - Vector3(r, r * 1.4, r), Vector3(r, r * 1.4, r) * 2.0)
	for b in _pent_blocks:
		if (b as AABB).intersects(box):
			return true
	return false

# What a piece of furniture takes up, as a box in the world.
static func _xf_aabb(xf: Transform3D, size: Vector3, p: Vector3) -> AABB:
	var t := xf * Transform3D(Basis.IDENTITY, p)
	var h := size * 0.5
	var ab := AABB(t.origin, Vector3.ZERO)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				ab = ab.expand(t * Vector3(sx * h.x, sy * h.y, sz * h.z))
	return ab
# The ceilings, a different one in each room: cream coffers over the lounge;
# heavy walnut beams over the library and the study; a tray over the dining
# room and the bedroom (a deep soffit round the edge, a warm cove glowing up
# off its lip onto the raised field, a moulded medallion in the middle); flat
# and white over the kitchen and the ensuite, set with downlights; over the
# media room a dark ceiling pricked with fibre-optic stars. The long foyer and
# gallery keep their beams across.
func _pent_ceilings() -> void:
	var m: Dictionary = _pm
	var down := _pent_glow(Color(1.0, 0.9, 0.72), 3.0)
	var cove := _pent_glow(Color(1.0, 0.74, 0.42), 2.2)
	var star := _pent_glow(Color(0.85, 0.9, 1.0), 3.5)
	for room in PENT_ROOMS:
		var r: Array = PENT_ROOMS[room]
		var x0: float = float(r[0]) + 0.4
		var x1: float = float(r[1]) - 0.4
		var z0: float = float(r[2]) + 0.4
		var z1: float = float(r[3]) - 0.4
		var cx := (x0 + x1) * 0.5
		var cz := (z0 + z1) * 0.5
		var w := x1 - x0
		var d := z1 - z0
		match room:
			"library", "study":
				_pb(Vector3(w + 0.8, 0.01, d + 0.8), Vector3(cx, 4.994, cz), m["ceilwarm"], false, 0.0)
				var nx := maxi(1, int(w / 3.6))
				for i in range(1, nx):
					var x := lerpf(x0, x1, float(i) / float(nx))
					_pb(Vector3(0.34, 0.38, d), Vector3(x, 4.81, cz), m["walnut"], false, 0.03)
				for zz in [z0 + 0.1, z1 - 0.1]:
					_pb(Vector3(w, 0.3, 0.26), Vector3(cx, 4.85, zz), m["walnut"], false, 0.03)
			"dining", "bedroom":
				_pb(Vector3(w + 0.8, 0.01, d + 0.8), Vector3(cx, 4.994, cz), m["ceilgold"] if room == "dining" else m["ceilblue"], false, 0.0)
				var band := 1.9
				var drop := 0.42
				for e in [[Vector3(w, drop, band), Vector3(cx, 5.0 - drop * 0.5, z0 + band * 0.5)],
						[Vector3(w, drop, band), Vector3(cx, 5.0 - drop * 0.5, z1 - band * 0.5)],
						[Vector3(band, drop, d - band * 2.0), Vector3(x0 + band * 0.5, 5.0 - drop * 0.5, cz)],
						[Vector3(band, drop, d - band * 2.0), Vector3(x1 - band * 0.5, 5.0 - drop * 0.5, cz)]]:
					_pb(e[0], e[1], m["ceiling"], false, 0.0)
				# the lip round the inner edge, and the cove light along its top
				var iw := w - band * 2.0
				var idp := d - band * 2.0
				for s in [-1.0, 1.0]:
					_pb(Vector3(iw + 0.16, 0.16, 0.08), Vector3(cx, 5.0 - drop + 0.02, cz + s * (idp * 0.5 + 0.04)), m["cream"], false, 0.02)
					_pb(Vector3(0.08, 0.16, idp + 0.16), Vector3(cx + s * (iw * 0.5 + 0.04), 5.0 - drop + 0.02, cz), m["cream"], false, 0.02)
					_pb(Vector3(iw, 0.03, 0.05), Vector3(cx, 5.0 - drop + 0.12, cz + s * (idp * 0.5 + 0.14)), cove, false, 0.0)
					_pb(Vector3(0.05, 0.03, idp), Vector3(cx + s * (iw * 0.5 + 0.14), 5.0 - drop + 0.12, cz), cove, false, 0.0)
					_pb(Vector3(iw + 0.3, 0.08, 0.1), Vector3(cx, 5.0 - drop - 0.02, cz + s * (idp * 0.5 + 0.06)), m["cream"], false, 0.02)
					_pb(Vector3(0.1, 0.08, idp + 0.3), Vector3(cx + s * (iw * 0.5 + 0.06), 5.0 - drop - 0.02, cz), m["cream"], false, 0.02)
				# the medallion, under the chandelier's rose
				var mc := Vector3(-14.5, 4.97, -15.0) if room == "dining" else Vector3(cx, 4.97, cz)
				for k in 3:
					_pc(0.9 - float(k) * 0.25, 0.9 - float(k) * 0.25, 0.04 + float(k) * 0.025, mc - Vector3(0.0, float(k) * 0.02, 0.0), m["cream"], false, 28)
			"kitchen", "ensuite":
				_pb(Vector3(w + 0.8, 0.01, d + 0.8), Vector3(cx, 4.994, cz), m["ceiling"], false, 0.0)
				var nx := maxi(2, int(w / 3.2))
				var nz := maxi(2, int(d / 3.2))
				for i in nx:
					for k in nz:
						var p := Vector3(lerpf(x0 + 1.2, x1 - 1.2, (float(i) + 0.5) / float(nx)), 4.982, lerpf(z0 + 1.2, z1 - 1.2, (float(k) + 0.5) / float(nz)))
						_pc(0.1, 0.1, 0.018, p, m["black"], false, 14)
						_pc(0.075, 0.075, 0.02, p - Vector3(0.0, 0.002, 0.0), down, false, 12)
			"media":
				_pb(Vector3(w + 0.8, 0.01, d + 0.8), Vector3(cx, 4.994, cz), m["ceildark"], false, 0.0)
				var rng := RandomNumberGenerator.new()
				rng.seed = 707
				for k in 170:
					var s := rng.randf_range(0.012, 0.028)
					_pb(Vector3(s, 0.008, s), Vector3(rng.randf_range(x0, x1), 4.987, rng.randf_range(z0, z1)), star, false, 0.0)
			_:
				var nx := maxi(1, int(w / 2.9))
				var nz := maxi(1, int(d / 2.9))
				for i in range(1, nx):
					var x := lerpf(x0, x1, float(i) / float(nx))
					_pb(Vector3(0.22, 0.26, d), Vector3(x, 4.87, cz), m["cream"], false, 0.04)
				for k in range(1, nz):
					var z := lerpf(z0, z1, float(k) / float(nz))
					_pb(Vector3(w, 0.26, 0.22), Vector3(cx, 4.87, z), m["cream"], false, 0.04)
	for zr in [[25.4, 34.6], [-34.6, -27.4]]:
		var x := -48.0
		while x <= 48.0:
			_pb(Vector3(0.24, 0.3, float(zr[1]) - float(zr[0])), Vector3(x, 4.85, (float(zr[0]) + float(zr[1])) * 0.5), m["cream"], false, 0.04)
			x += 4.0

# The interior: eight furnished rooms off the corridor cross — library, lounge
# with a fireplace, dining, kitchen, study, media room, bedroom, ensuite — plus
# the foyer and the north view gallery. The furniture stands where the old
# blocks stood and keeps their collision, so the cover is where it was.
func _penthouse_interior() -> void:
	var m: Dictionary = _pm
	# ── FOYER (south) : elevator core, rug, chandeliers, planters, paintings ──
	_pent_elevators()
	_pent_rug(Vector3(0.0, 0, 29.5), 13.0, 6.0, 0)
	for sx in [-30.0, 30.0]:
		# console tables against the foyer wall of the library and media room
		_pent_console(Vector3(sx, 0.0, 24.48), true, -1.0)
		_pent_art(Vector3(sx, 2.55, 24.84), true, 2.4, 1.5, 0 if sx < 0.0 else 3, -1.0)
		_pent_planter(Vector3(sx + (6.0 if sx < 0.0 else -6.0), 0, 32.0))
	for ax in [-34.0, -8.5, 8.5, 34.0]:
		_pent_art(Vector3(ax, 2.45, 25.16), true, 2.2, 1.4, int(absf(ax)) % 6, 1.0)
	_pent_chandelier(Vector3(-18.0, 4.3, 29.5))
	_pent_chandelier(Vector3(18.0, 4.3, 29.5))

	# ── LIBRARY (SW, west glass) : shelves, a reading chair, the globe ───────
	_pent_rug(Vector3(-38.0, 0, 13.0), 12.0, 14.0, 1)
	_pent_shelf(Vector3(-39.5, 0, 24.6), true, 15.0, -1.0)          # tall case on the solid south wall
	_pent_shelf(Vector3(-26.4, 0, 20.0), false, 7.0, -1.0)          # case beside the door
	_pent_sofa(Vector3(-45.5, 0, 13.0), false, 3.0, 1.0, m["leather"])
	_pent_side_table(Vector3(-42.5, 0, 13.0))
	_pent_lamp(Vector3(-45.5, 0, 8.0))
	_pent_globe(Vector3(-33.0, 0, 8.0))
	_pent_shelf(Vector3(-26.4, 0, 8.0), false, 7.0, -1.0)            # a second case on the east wall
	_pent_reading_table(Vector3(-38.0, 0, 21.0))                     # by the tall case, two lamps lit
	_pent_ladder(Vector3(-42.0, 0, 24.35), true, -1.0)
	_pent_sconce(Vector3(-49.76, 3.0, 5.0), Vector3.RIGHT)
	_pent_sconce(Vector3(-49.76, 3.0, 20.0), Vector3.RIGHT)

	# ── LOUNGE (SW-inner) : fireplace wall, sofa set around a low table ──────
	_pent_rug(Vector3(-14.5, 0, 14.0), 15.0, 15.0, 0)
	_pent_fireplace(Vector3(-3.85, 0, 9.0), -1.0)                   # hearth on the east wall, faces -x
	_pent_sofa(Vector3(-23.0, 0, 14.0), false, 5.0, 1.0, m["leather"])   # long sofa, faces the fire
	_pent_sofa(Vector3(-14.5, 0, 21.5), true, 4.0, -1.0, m["velvet"])    # loveseat, faces -z
	# (no low table on the rug: the drop pod comes down there)
	_pent_lamp(Vector3(-22.5, 0, 6.5))
	_pent_sofa(Vector3(-6.2, 0, 6.0), true, 1.15, 1.0, m["leather"])     # armchairs either side of the hearth
	_pent_sofa(Vector3(-6.2, 0, 12.0), true, 1.15, -1.0, m["leather"])
	for tz in [10.6, 17.4]:
		_pent_side_table(Vector3(-23.0, 0, tz))
		_pent_lamp(Vector3(-23.2, 0.5, tz - 0.15), true)
	_pent_bar_cart(Vector3(-19.0, 0, 24.3))
	for az in [8.0, 20.0]:                                            # a pair either side of the library door
		_pent_art(Vector3(-25.84, 2.5, az), false, 2.4, 1.5, 4 if az < 14.0 else 1, 1.0)

	# ── DINING (NW-inner) : long table + chairs, sideboard, chandelier ──────
	_pent_rug(Vector3(-14.5, 0, -15.0), 13.0, 11.0, 2)
	_pent_dining_table(Vector3(-14.5, 0, -15.0))
	for cz in [-17.6, -12.4]:
		for cx in [-19.0, -16.0, -13.0, -10.0]:
			_pent_chair(Vector3(cx, 0, cz), true, 1.0 if cz < -15.0 else -1.0)
	_pent_sideboard(Vector3(-25.48, 0, -21.0), false, 3.6, 1.0)        # on the solid wall, clear of the kitchen door
	_pent_art(Vector3(-25.84, 2.6, -21.0), false, 3.0, 1.6, 2, 1.0)
	_pent_chandelier(Vector3(-14.5, 4.3, -15.0))
	_pent_cabinet(Vector3(-21.0, 0, -26.575), true, 1.0)                 # china cabinets on the gallery wall
	_pent_cabinet(Vector3(-8.0, 0, -26.575), true, 1.0)

	# ── KITCHEN (NW, west glass) : island, counters, range, stools ──────────
	_pent_island(Vector3(-38.0, 0, -15.0))
	_pent_counter(Vector3(-38.0, 0, -26.45), true, 20.0, 1.0, true)      # along the gallery wall, range at its middle
	_pent_counter(Vector3(-49.05, 0, -15.0), false, 20.0, 1.0, false)    # along the west glass, sink at its middle
	_pent_lamp_pendant(Vector3(-38.0, 0, -15.0))
	_pent_fridge(Vector3(-27.05, 0, -26.47), true, 1.0)

	# ── STUDY (SE-inner) : desk facing the door, shelves, rug ───────────────
	_pent_rug(Vector3(15.0, 0, 13.0), 12.0, 13.0, 1)
	_pent_desk(Vector3(15.0, 0, 11.0))
	_pent_office_chair(Vector3(15.0, 0, 13.0))
	_pent_shelf(Vector3(8.0, 0, 24.6), true, 8.0, -1.0)
	_pent_shelf(Vector3(21.0, 0, 24.6), true, 8.0, -1.0)
	_pent_lamp(Vector3(23.0, 0, 8.0))
	_pent_sconce(Vector3(3.66, 3.0, 20.0), Vector3.RIGHT)
	_pent_art(Vector3(15.0, 2.5, 3.66), true, 2.8, 1.6, 5, 1.0)
	_pent_sofa(Vector3(13.6, 0, 8.6), true, 1.15, 1.0, m["leather"])     # two chairs across the desk
	_pent_sofa(Vector3(16.4, 0, 8.6), true, 1.15, 1.0, m["leather"])

	# ── MEDIA ROOM (SE, east glass) : screen wall, sofa, low light ──────────
	_pent_rug(Vector3(37.8, 0, 12.0), 12.0, 14.0, 3)                   # (clear of the bar's wall)
	_pent_screen(Vector3(26.15, 0, 8.0))
	_pent_sofa(Vector3(42.0, 0, 8.0), false, 5.0, -1.0, m["velvet"])   # faces the screen (-x)
	_pent_coffee_table(Vector3(35.0, 0, 8.0), false, 3.0, 1.5)
	_pent_speaker(Vector3(26.6, 0, 4.4), false, 1.0)
	_pent_speaker(Vector3(26.6, 0, 11.6), false, 1.0)
	_pent_media_console(Vector3(26.5, 0, 8.0), false, 5.0, 1.0)
	_pent_sofa(Vector3(46.4, 0, 8.0), false, 5.0, -1.0, m["velvet"])     # the back row
	_pent_sconce(Vector3(49.76, 3.0, 5.0), Vector3.LEFT)
	_pent_sconce(Vector3(49.76, 3.0, 20.0), Vector3.LEFT)

	# ── BEDROOM SUITE (NE-inner) : bed, nightstands, bench, wardrobe ────────
	_pent_rug(Vector3(17.0, 0, -15.0), 12.0, 11.0, 2)                  # (clear of the dressing room's walls)
	_pent_bed(Vector3(20.5, 0, -18.0))
	_pent_wardrobe(Vector3(4.2, 0, -18.0))
	for sx in [-2.3, 2.3]:
		_pent_lamp(Vector3(20.5 + sx, 0.59, -20.0), true)               # a lamp on each nightstand
	_pent_bench(Vector3(20.5, 0, -15.1), true, 2.4)
	_pent_dresser(Vector3(25.55, 0, -8.0), false, -1.0)
	_pent_art(Vector3(15.0, 2.4, -3.66), true, 2.6, 1.6, 0, -1.0)

	# ── ENSUITE (NE, east glass) : tub by the view, vanity, glass shower ────
	_pb(Vector3(22.7, 0.02, 23.2), Vector3(37.5, 0.01, -15.25), m["marble"], false, 0.0)
	_pent_rug(Vector3(41.0, 0, -15.0), 2.4, 1.4, 3)
	_pent_tub(Vector3(46.0, 0, -15.0))
	_pent_vanity(Vector3(37.0, 0, -26.48))
	_pent_shower()

	# ── BUTLER'S PANTRY (off the kitchen, out to the corridor) : china, a counter ─
	_pent_counter(Vector3(-26.55, 0, -6.75), false, 6.0, -1.0, true)
	_pent_cabinet(Vector3(-30.4, 0, -9.575), true, 1.0)
	_pent_cabinet(Vector3(-28.6, 0, -9.575), true, 1.0)
	_pent_omni(Vector3(-28.75, 4.2, -6.75), Color(1.0, 0.86, 0.66), 7.0, 0.9)
	# ── DRESSING ROOM (off the bedroom, out to the gallery) : wardrobe, dresser, a chair ─
	_pent_wardrobe(Vector3(4.2, 0, -23.75))
	_pent_dresser(Vector3(7.3, 0, -20.95), true, -1.0)
	_pent_sofa(Vector3(8.6, 0, -25.9), true, 1.15, 1.0, m["velvet"])
	_pent_lamp(Vector3(10.3, 0, -26.3))
	_pent_rug(Vector3(7.6, 0, -23.75), 4.4, 3.6, 1)
	# ── THE BAR (off the media room, out to the foyer) : the bar, stools, a sofa by the glass ─
	_pent_counter(Vector3(46.9, 0, 15.55), true, 5.0, 1.0, true)
	for bx in [45.6, 47.2, 48.8]:
		_pent_chair(Vector3(bx, 0, 16.7), true, -1.0)
	_pent_bar_cart(Vector3(45.0, 0, 24.55))
	_pent_sofa(Vector3(48.9, 0, 20.5), false, 2.4, -1.0, m["velvet"])
	_pent_lamp(Vector3(49.0, 0, 23.2))
	_pent_art(Vector3(44.16, 2.5, 22.5), false, 1.6, 1.1, 2, 1.0)
	# ── GALLERY (north, north glass) : chaises + sculptures facing the storm ─
	_pent_rug(Vector3(0.0, 0, -30.5), 30.0, 5.0, 3)
	for gx in [-34.0, -12.0, 12.0, 34.0]:
		_pent_sofa(Vector3(gx, 0, -30.5), true, 4.0, -1.0, m["velvet"])   # chaises face the glass
	var k := 0
	for px in [-42.0, -20.0, 20.0, 42.0]:
		_pent_plinth(Vector3(px, 0, -28.5), k)
		k += 1
	for ax in [-31.0, -8.0, 9.4, 31.0]:                               # (9.4: clear of the dressing room's door)
		_pent_art(Vector3(ax, 2.5, -27.16), true, 3.0, 1.8, k, -1.0)
		k += 1
	_pent_planter(Vector3(-47.0, 0, -31.0))
	_pent_planter(Vector3(47.0, 0, -31.0))

	# ── THE CROSSING : four fluted columns round a sculpture under the skylight ─
	for cp in [Vector3(-8.5, 0, -8.5), Vector3(8.5, 0, -8.5), Vector3(-8.5, 0, 8.5), Vector3(8.5, 0, 8.5)]:
		_pent_column(cp)
	_pent_centrepiece()

	# ── THE HALLS : runners down the corridors to the crossing ──────────────
	_pent_rug(Vector3(0.0, 0, 14.5), 2.4, 19.0, 2)
	_pent_rug(Vector3(0.0, 0, -15.5), 2.4, 21.0, 2)
	_pent_rug(Vector3(-26.5, 0, 0.0), 43.0, 2.4, 2)
	_pent_rug(Vector3(26.5, 0, 0.0), 43.0, 2.4, 2)

# ── Penthouse furniture ─────────────────────────────────────────────────────
# Every piece is built in its own frame (`_pent_xf`): local x runs along it,
# local +z is the way it faces, y is up from the floor. Its geometry goes into
# the merged batch; its collision is the plain boxes the old blocks had.
static func _pent_xf(c: Vector3, along_x: bool, face: float) -> Transform3D:
	var yaw: float
	if along_x:
		yaw = 0.0 if face > 0.0 else PI
	else:
		yaw = PI * 0.5 if face > 0.0 else -PI * 0.5
	return Transform3D(Basis(Vector3.UP, yaw), c)

func _lb(xf: Transform3D, size: Vector3, p: Vector3, mat: Material, bevel := -1.0, rot := Vector3.ZERO) -> void:
	_fk.box(size, xf * Transform3D(Basis.from_euler(rot), p), mat, false, bevel, false)

func _lc(xf: Transform3D, r0: float, r1: float, h: float, p: Vector3, mat: Material, seg := 12, rot := Vector3.ZERO) -> void:
	_fk.cyl(r0, r1, h, xf * Transform3D(Basis.from_euler(rot), p), mat, false, seg, false)

func _lcol(xf: Transform3D, size: Vector3, p: Vector3) -> void:
	_fk.collide_box(size, xf * Transform3D(Basis.IDENTITY, p))
	_pent_blocks.append(_xf_aabb(xf, size, p))

# A rod from a to b (local).
func _lrod(xf: Transform3D, a: Vector3, b: Vector3, r: float, mat: Material, seg := 6) -> void:
	var d := b - a
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	_fk.cyl(r, r, d.length(), xf * Transform3D(Basis(x, y, z), (a + b) * 0.5), mat, false, seg, false)

# An ellipsoid with radii `r`.
func _lsph(xf: Transform3D, r: Vector3, p: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	if not _pm.has("sphere"):
		var sm := SphereMesh.new()
		Build.props(sm, {radius = 1.0, height = 2.0, radial_segments = 14, rings = 7})
		_pm["sphere"] = sm.get_mesh_arrays()
	_fk.arrays(_pm["sphere"], xf * Transform3D(Basis.from_euler(rot) * Basis.from_scale(r), p), mat, false)

# A ring of radius `r` and tube radius `tube`, lying flat (rotate to stand it).
func _lring(xf: Transform3D, r: float, tube: float, p: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	var tm := TorusMesh.new()
	Build.props(tm, {inner_radius = r - tube, outer_radius = r + tube, rings = 28, ring_segments = 8})
	_fk.arrays(tm.get_mesh_arrays(), xf * Transform3D(Basis.from_euler(rot), p), mat, false)

func _pent_omni(p: Vector3, col: Color, rng: float, e: float) -> OmniLight3D:
	var l := _omni(p, col, rng, e)
	return l

# A hand-knotted rug: the baked rug texture on a plane over a thin pile edge,
# repeated along a runner so the pattern isn't stretched.
func _pent_rug(c: Vector3, w: float, d: float, idx: int) -> void:
	var rugs: Array = _pm["rugs"]
	var mat := StandardMaterial3D.new()
	Build.props(mat, {
		albedo_texture = rugs[idx % rugs.size()], roughness = 0.95,
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
		uv1_scale = Vector3(maxf(1.0, roundf(w / d)), maxf(1.0, roundf(d / w)), 1.0),
	})
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, d)
	pm.material = mat
	var mi := MeshInstance3D.new()
	Build.props(mi, {
		mesh = pm, position = Vector3(c.x, 0.05, c.z),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	add_child(mi)
	_pb(Vector3(w + 0.02, 0.045, d + 0.02), Vector3(c.x, 0.0225, c.z), _pm["pile"], false, 0.012)

# A framed painting on a wall: `c` is on the wall face, `on_x_wall` the wall
# runs along x, `face` (±1) the way the picture looks. A brass picture light.
func _pent_art(c: Vector3, on_x_wall: bool, w: float, h: float, idx: int, face: float) -> void:
	var xf := _pent_xf(c, on_x_wall, face)
	_pent_blocks.append(_xf_aabb(xf, Vector3(w + 0.3, h + 0.3, 0.3), Vector3.ZERO))
	var fr: Material = _pm["gilt"]
	_lb(xf, Vector3(w + 0.24, 0.12, 0.07), Vector3(0.0, h * 0.5 + 0.06, 0.035), fr, 0.025)
	_lb(xf, Vector3(w + 0.24, 0.12, 0.07), Vector3(0.0, -h * 0.5 - 0.06, 0.035), fr, 0.025)
	_lb(xf, Vector3(0.12, h, 0.07), Vector3(-w * 0.5 - 0.06, 0.0, 0.035), fr, 0.025)
	_lb(xf, Vector3(0.12, h, 0.07), Vector3(w * 0.5 + 0.06, 0.0, 0.035), fr, 0.025)
	_lb(xf, Vector3(w, h, 0.02), Vector3(0.0, 0.0, 0.01), _pm["black"], 0.0)
	var arts: Array = _pm["art"]
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	qm.material = arts[idx % arts.size()]
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.025))
	add_child(mi)
	var lw := minf(w * 0.55, 1.3)
	_lrod(xf, Vector3(0.0, h * 0.5 + 0.1, 0.02), Vector3(0.0, h * 0.5 + 0.2, 0.15), 0.012, _pm["brass"])
	_lc(xf, 0.03, 0.03, lw, Vector3(0.0, h * 0.5 + 0.2, 0.16), _pm["brass"], 10, Vector3(0.0, 0.0, PI * 0.5))
	_lb(xf, Vector3(lw - 0.04, 0.012, 0.03), Vector3(0.0, h * 0.5 + 0.172, 0.165), _pm["bulb"], 0.0)

# A brass chandelier: canopy and rod, a turned stem, eight swept arms with
# candle cups and flames, crystal drops catching the light.
func _pent_chandelier(c: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	var br: Material = _pm["brass"]
	var top := 5.0 - c.y
	_lc(xf, 0.14, 0.1, 0.06, Vector3(0.0, top - 0.03, 0.0), br, 14)
	_lrod(xf, Vector3(0.0, top - 0.05, 0.0), Vector3(0.0, 0.3, 0.0), 0.014, br)
	_lc(xf, 0.04, 0.08, 0.16, Vector3(0.0, 0.24, 0.0), br, 12)
	_lsph(xf, Vector3(0.11, 0.08, 0.11), Vector3(0.0, 0.1, 0.0), br)
	_lc(xf, 0.03, 0.03, 0.3, Vector3(0.0, -0.08, 0.0), br, 10)
	_lsph(xf, Vector3(0.17, 0.12, 0.17), Vector3(0.0, -0.27, 0.0), br)
	_lc(xf, 0.025, 0.0, 0.16, Vector3(0.0, -0.45, 0.0), br, 8)
	for a in 8:
		var ang := TAU * float(a) / 8.0
		var d := Vector3(cos(ang), 0.0, sin(ang))
		var p0 := d * 0.1 + Vector3(0.0, -0.22, 0.0)
		var p1 := d * 0.4 + Vector3(0.0, -0.3, 0.0)
		var p2 := d * 0.62 + Vector3(0.0, -0.14, 0.0)
		var p3 := d * 0.66 + Vector3(0.0, 0.0, 0.0)
		_lrod(xf, p0, p1, 0.016, br)
		_lrod(xf, p1, p2, 0.016, br)
		_lrod(xf, p2, p3, 0.016, br)
		_lc(xf, 0.035, 0.065, 0.04, p3 + Vector3(0.0, 0.02, 0.0), br, 10)
		_lc(xf, 0.02, 0.02, 0.15, p3 + Vector3(0.0, 0.115, 0.0), _pm["candle"], 8)
		_lsph(xf, Vector3(0.017, 0.04, 0.017), p3 + Vector3(0.0, 0.23, 0.0), _pm["flame"])
		_lsph(xf, Vector3(0.022, 0.045, 0.022), p1 + Vector3(0.0, -0.08, 0.0), _pm["crystal"])
	for a in 12:
		var ang := TAU * (float(a) + 0.5) / 12.0
		_lsph(xf, Vector3(0.02, 0.05, 0.02), Vector3(cos(ang) * 0.22, -0.4, sin(ang) * 0.22), _pm["crystal"])
	_pent_omni(c + Vector3(0.0, 0.1, 0.0), Color(1.0, 0.8, 0.52), 12.0, 1.7)

# A glossy ceramic pot (the cover) holding a spray of broad leaves.
func _pent_planter(c: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, Vector3(c.x, 0.0, c.z))
	_lc(xf, 0.38, 0.52, 0.78, Vector3(0.0, 0.39, 0.0), _pm["pot"], 20)
	_lring(xf, 0.52, 0.03, Vector3(0.0, 0.78, 0.0), _pm["pot"])
	_lc(xf, 0.49, 0.49, 0.02, Vector3(0.0, 0.73, 0.0), _pm["soil"], 16)
	_lcol(xf, Vector3(1.2, 0.8, 1.2), Vector3(0.0, 0.4, 0.0))
	var mi := MeshInstance3D.new()
	mi.mesh = _pent_plant_mesh()
	mi.position = Vector3(c.x, 0.72, c.z)
	mi.rotation.y = fposmod(c.x * 1.3 + c.z * 0.7, TAU)
	add_child(mi)

# The foliage: leaf cards spiralling up and out from the pot, both faces lit
# as if turned up to the light.
func _pent_plant_mesh() -> ArrayMesh:
	if _pm.has("plant"):
		return _pm["plant"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9133
	var n := 18
	for k in n:
		var f := float(k) / float(n)
		var ang := TAU * f * 2.6 + rng.randf_range(-0.3, 0.3)
		var hgt := 0.25 + f * 1.7
		var rad := rng.randf_range(0.12, 0.42) * (1.0 - f * 0.4)
		var s := rng.randf_range(0.75, 1.1) * (1.0 - f * 0.25)
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-out.z, 0.0, out.x)
		var tilt := rng.randf_range(0.3, 0.85)
		var up := (Vector3.UP * cos(tilt) + out * sin(tilt)).normalized()
		var ctr := out * rad + Vector3(0.0, hgt, 0.0)
		var nrm := (out * 0.5 + Vector3.UP * 0.85).normalized()
		var q := [ctr - side * s * 0.5 - up * s * 0.5, ctr + side * s * 0.5 - up * s * 0.5,
			ctr + side * s * 0.5 + up * s * 0.5, ctr - side * s * 0.5 + up * s * 0.5]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for o in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
			st.set_normal(nrm)
			st.set_uv(uv[o])
			st.add_vertex(q[o])
	var am := st.commit()
	am.surface_set_material(0, _pm["leaf"])
	_pm["plant"] = am
	return am

# A wall sconce: brass backplate and arm holding a lit linen shade. `n` is the
# wall's outward normal.
func _pent_sconce(c: Vector3, n: Vector3, lit := true) -> void:
	var xf := Transform3D(Basis(Vector3.UP, atan2(n.x, n.z)), c)
	_pent_blocks.append(AABB(c - Vector3(0.25, 0.35, 0.25), Vector3(0.5, 0.7, 0.5)))
	_lb(xf, Vector3(0.11, 0.26, 0.025), Vector3(0.0, -0.06, 0.012), _pm["brass"], 0.008)
	_lrod(xf, Vector3(0.0, -0.1, 0.02), Vector3(0.0, -0.03, 0.2), 0.013, _pm["brass"])
	_lc(xf, 0.1, 0.075, 0.17, Vector3(0.0, 0.05, 0.2), _pm["shade"], 14)
	if lit:
		_pent_omni(c + n * 0.3, Color(1.0, 0.8, 0.52), 6.5, 0.9)

# A lamp: a floor lamp (brass pole, drum shade), or a table lamp (a glazed
# ceramic body) standing at c.y.
func _pent_lamp(c: Vector3, table := false) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	var br: Material = _pm["brass"]
	if table:
		_lc(xf, 0.07, 0.08, 0.03, Vector3(0.0, 0.015, 0.0), br, 12)
		_lsph(xf, Vector3(0.11, 0.14, 0.11), Vector3(0.0, 0.17, 0.0), _pm["pot"])
		_lc(xf, 0.012, 0.012, 0.18, Vector3(0.0, 0.38, 0.0), br, 6)
		_lc(xf, 0.17, 0.12, 0.2, Vector3(0.0, 0.52, 0.0), _pm["shade"], 16)
		_pent_omni(c + Vector3(0.0, 0.5, 0.0), Color(1.0, 0.82, 0.58), 5.0, 0.8)
	else:
		_lc(xf, 0.17, 0.15, 0.03, Vector3(0.0, 0.015, 0.0), br, 16)
		_lc(xf, 0.016, 0.016, 1.45, Vector3(0.0, 0.75, 0.0), br, 6)
		_lc(xf, 0.24, 0.19, 0.32, Vector3(0.0, 1.6, 0.0), _pm["shade"], 18)
		_pent_omni(c + Vector3(0.0, 1.55, 0.0), Color(1.0, 0.82, 0.58), 7.0, 1.0)

# Three dome pendants on cords over the kitchen island.
func _pent_lamp_pendant(c: Vector3) -> void:
	for dx in [-1.6, 0.0, 1.6]:
		var xf := Transform3D(Basis.IDENTITY, Vector3(c.x + dx, 0.0, c.z))
		_lc(xf, 0.06, 0.06, 0.03, Vector3(0.0, 4.985, 0.0), _pm["black"], 10)
		_lc(xf, 0.006, 0.006, 2.2, Vector3(0.0, 3.87, 0.0), _pm["black"], 4)
		_lc(xf, 0.3, 0.07, 0.3, Vector3(0.0, 2.62, 0.0), _pm["brass"], 18)
		_lc(xf, 0.27, 0.27, 0.012, Vector3(0.0, 2.464, 0.0), _pm["bulb"], 16)
	_pent_omni(Vector3(c.x, 2.3, c.z), Color(1.0, 0.85, 0.6), 8.0, 1.3)

# A tall bookcase against a wall: walnut carcass, bays, shelves, and the books —
# runs of volumes of every height and binding, gaps, flat stacks, the odd vase.
func _pent_shelf(c: Vector3, along_x: bool, length: float, face: float) -> void:
	var xf := _pent_xf(c, along_x, face)
	var wd: Material = _pm["walnut"]
	_lcol(xf, Vector3(length, 3.2, 0.5), Vector3(0.0, 1.6, 0.0))
	_lb(xf, Vector3(length, 3.1, 0.03), Vector3(0.0, 1.6, -0.235), _pm["black"], 0.0)
	_lb(xf, Vector3(length, 0.12, 0.48), Vector3(0.0, 0.06, 0.0), wd, 0.01)
	_lb(xf, Vector3(length + 0.06, 0.1, 0.54), Vector3(0.0, 3.15, 0.02), wd, 0.02)
	_lb(xf, Vector3(length + 0.12, 0.04, 0.58), Vector3(0.0, 3.22, 0.03), wd, 0.01)
	var nb := maxi(1, roundi(length / 1.1))
	var bay := length / float(nb)
	for i in nb + 1:
		var x := clampf(-length * 0.5 + float(i) * bay, -length * 0.5 + 0.03, length * 0.5 - 0.03)
		_lb(xf, Vector3(0.06 if i % nb == 0 else 0.04, 3.1, 0.48), Vector3(x, 1.6, 0.0), wd, 0.008)
	var rows := [0.12, 0.74, 1.36, 1.98, 2.6]
	for y in rows:
		_lb(xf, Vector3(length - 0.04, 0.035, 0.46), Vector3(0.0, float(y) + 0.0175, 0.0), wd, 0.006)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(c.x) * 131.0 + absf(c.z) * 977.0) + 7
	var books: Array = _pm["books"]
	for i in nb:
		var x0 := -length * 0.5 + float(i) * bay + 0.05
		var x1 := x0 + bay - 0.1
		for y in rows:
			var yb := float(y) + 0.035
			var r := rng.randf()
			if r < 0.08:
				_lc(xf, 0.06, 0.09, 0.3, Vector3((x0 + x1) * 0.5, yb + 0.15, 0.0), _pm["pot"], 12)
				continue
			var x := x0
			while x < x1 - 0.05:
				var w := minf(rng.randf_range(0.07, 0.26), x1 - x)
				var q := rng.randf()
				if q < 0.07:
					x += rng.randf_range(0.06, 0.16)
					continue
				var mat: Material = books[rng.randi() % books.size()]
				if q < 0.13 and x1 - x > 0.32:
					# a flat stack
					var sw := rng.randf_range(0.24, 0.3)
					for s in rng.randi_range(2, 4):
						_lb(xf, Vector3(sw - float(s) * 0.015, 0.05, 0.22), Vector3(x + sw * 0.5, yb + 0.025 + float(s) * 0.05, 0.1), books[rng.randi() % books.size()], 0.0)
					x += sw + 0.02
					continue
				var bh := rng.randf_range(0.3, 0.46)
				var bd := rng.randf_range(0.22, 0.3)
				_lb(xf, Vector3(w, bh, bd), Vector3(x + w * 0.5, yb + bh * 0.5, 0.22 - bd * 0.5), mat, 0.0)
				x += w + 0.004

# A sofa: walnut feet, a base, rolled arms, seat and back cushions, pillows.
# along_x = the seat runs along x; `face` (±1) the way it faces.
func _pent_sofa(c: Vector3, along_x: bool, length: float, face: float, mat: Material) -> void:
	var xf := _pent_xf(c, along_x, face)
	_lcol(xf, Vector3(length, 0.68, 1.0), Vector3(0.0, 0.34, 0.0))
	_lcol(xf, Vector3(length, 0.92, 0.28), Vector3(0.0, 0.46, -0.36))
	var hl := length * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_lc(xf, 0.028, 0.04, 0.1, Vector3(sx * (hl - 0.1), 0.05, sz * 0.4), _pm["walnut"], 8)
	_lb(xf, Vector3(length, 0.24, 0.98), Vector3(0.0, 0.22, 0.0), mat, 0.05)
	_lb(xf, Vector3(length, 0.62, 0.18), Vector3(0.0, 0.6, -0.4), mat, 0.07)
	for sx in [-1.0, 1.0]:
		_lb(xf, Vector3(0.24, 0.36, 0.98), Vector3(sx * (hl - 0.12), 0.48, 0.0), mat, 0.08)
		_lc(xf, 0.13, 0.13, 0.98, Vector3(sx * (hl - 0.12), 0.64, 0.0), mat, 12, Vector3(PI * 0.5, 0.0, 0.0))
	var inner := length - 0.48
	var n := maxi(1, roundi(inner / 0.9))
	var cw := inner / float(n)
	for i in n:
		var x := -inner * 0.5 + cw * (float(i) + 0.5)
		_lb(xf, Vector3(cw - 0.02, 0.2, 0.78), Vector3(x, 0.44, 0.08), mat, 0.08)
		_lb(xf, Vector3(cw - 0.03, 0.46, 0.2), Vector3(x, 0.72, -0.27), mat, 0.09, Vector3(-0.16, 0.0, 0.0))
	if length > 2.5:
		var pil: Material = _pm["linen"] if mat == _pm["velvet"] else _pm["velvet"]
		for sx in [-1.0, 1.0]:
			_lb(xf, Vector3(0.44, 0.42, 0.13), Vector3(sx * (inner * 0.5 - 0.3), 0.72, -0.1), pil, 0.06, Vector3(-0.3, 0.0, sx * 0.2))

# A dining chair facing +z of its frame: turned legs, an upholstered seat and back.
func _pent_chair(c: Vector3, along_x: bool, face: float) -> void:
	var xf := _pent_xf(c, along_x, face)
	var wd: Material = _pm["walnut"]
	_lcol(xf, Vector3(0.55, 0.95, 0.55), Vector3(0.0, 0.475, 0.0))
	for sx in [-1.0, 1.0]:
		_lb(xf, Vector3(0.045, 0.46, 0.045), Vector3(sx * 0.21, 0.23, 0.2), wd, 0.008)
		_lb(xf, Vector3(0.045, 1.0, 0.045), Vector3(sx * 0.2, 0.5, -0.2), wd, 0.008, Vector3(-0.08, 0.0, 0.0))
	_lb(xf, Vector3(0.48, 0.06, 0.48), Vector3(0.0, 0.47, 0.0), wd, 0.01)
	_lb(xf, Vector3(0.46, 0.06, 0.44), Vector3(0.0, 0.525, 0.01), _pm["velvet"], 0.025)
	_lb(xf, Vector3(0.38, 0.4, 0.05), Vector3(0.0, 0.76, -0.235), _pm["velvet"], 0.02, Vector3(-0.08, 0.0, 0.0))
	_lb(xf, Vector3(0.46, 0.05, 0.05), Vector3(0.0, 0.98, -0.24), wd, 0.01, Vector3(-0.08, 0.0, 0.0))

# The long dining table: a walnut top on an apron and six turned legs, a linen
# runner and brass candlesticks.
func _pent_dining_table(c: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	var wd: Material = _pm["walnut"]
	_lcol(xf, Vector3(6.5, 0.78, 1.7), Vector3(0.0, 0.39, 0.0))
	_lb(xf, Vector3(6.5, 0.06, 1.7), Vector3(0.0, 0.75, 0.0), wd, 0.02)
	_lb(xf, Vector3(6.1, 0.1, 1.4), Vector3(0.0, 0.67, 0.0), wd, 0.01)
	for lx in [-2.95, 0.0, 2.95]:
		for lz in [-0.6, 0.6]:
			_lc(xf, 0.035, 0.055, 0.62, Vector3(lx, 0.31, lz), wd, 10)
	_lb(xf, Vector3(5.6, 0.006, 0.45), Vector3(0.0, 0.783, 0.0), _pm["linen"], 0.0)
	for cx in [-1.6, 0.0, 1.6]:
		_lc(xf, 0.06, 0.06, 0.02, Vector3(cx, 0.79, 0.0), _pm["brass"], 12)
		_lc(xf, 0.018, 0.03, 0.26, Vector3(cx, 0.92, 0.0), _pm["brass"], 10)
		_lc(xf, 0.017, 0.017, 0.2, Vector3(cx, 1.15, 0.0), _pm["candle"], 8)
		_lsph(xf, Vector3(0.015, 0.035, 0.015), Vector3(cx, 1.28, 0.0), _pm["flame"])
	_lsph(xf, Vector3(0.24, 0.08, 0.24), Vector3(-0.8, 0.82, 0.0), _pm["pot"])
	_lsph(xf, Vector3(0.24, 0.08, 0.24), Vector3(0.8, 0.82, 0.0), _pm["pot"])

# A sideboard: walnut cabinet on short legs, four panelled doors, brass pulls,
# a bowl and a pair of candlesticks on top.
func _pent_sideboard(c: Vector3, along_x: bool, length: float, face: float) -> void:
	var xf := _pent_xf(c, along_x, face)
	var wd: Material = _pm["walnut"]
	_lcol(xf, Vector3(length, 1.0, 0.7), Vector3(0.0, 0.5, 0.0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_lb(xf, Vector3(0.05, 0.18, 0.05), Vector3(sx * (length * 0.5 - 0.1), 0.09, sz * 0.27), wd, 0.008)
	_lb(xf, Vector3(length, 0.78, 0.64), Vector3(0.0, 0.57, -0.01), wd, 0.015)
	_lb(xf, Vector3(length + 0.04, 0.04, 0.7), Vector3(0.0, 0.98, 0.0), wd, 0.012)
	var n := 4
	var dw := length / float(n)
	for i in n:
		var x := -length * 0.5 + dw * (float(i) + 0.5)
		_lb(xf, Vector3(dw - 0.03, 0.66, 0.02), Vector3(x, 0.57, 0.32), wd, 0.006)
		_lb(xf, Vector3(dw - 0.2, 0.5, 0.02), Vector3(x, 0.57, 0.335), _pm["dkwood"], 0.012)
		_lsph(xf, Vector3(0.022, 0.022, 0.022), Vector3(x + (0.12 if i % 2 == 0 else -0.12), 0.6, 0.36), _pm["brass"])
	_lc(xf, 0.22, 0.12, 0.1, Vector3(0.0, 1.05, 0.0), _pm["brass"], 16)
	for sx in [-1.0, 1.0]:
		_lc(xf, 0.018, 0.03, 0.34, Vector3(sx * 1.2, 1.17, 0.0), _pm["brass"], 10)
		_lc(xf, 0.016, 0.016, 0.18, Vector3(sx * 1.2, 1.43, 0.0), _pm["candle"], 8)

# A console table against a wall: a walnut top on slim brass legs with an
# undershelf, a lamp and a stack of books on it.
func _pent_console(c: Vector3, along_x: bool, face: float) -> void:
	var xf := _pent_xf(c, along_x, face)
	_lcol(xf, Vector3(3.2, 0.9, 0.7), Vector3(0.0, 0.45, 0.0))
	_lb(xf, Vector3(3.2, 0.05, 0.6), Vector3(0.0, 0.875, 0.0), _pm["walnut"], 0.015)
	_lb(xf, Vector3(3.0, 0.03, 0.5), Vector3(0.0, 0.2, 0.0), _pm["walnut"], 0.01)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_lb(xf, Vector3(0.035, 0.85, 0.035), Vector3(sx * 1.52, 0.425, sz * 0.25), _pm["brass"], 0.006)
	_pent_lamp(xf * Vector3(-1.1, 0.9, 0.0), true)
	for s in 3:
		_lb(xf, Vector3(0.34 - float(s) * 0.03, 0.05, 0.25), Vector3(0.9, 0.925 + float(s) * 0.05, 0.0), _pm["books"][s], 0.0)
	_lsph(xf, Vector3(0.12, 0.17, 0.12), Vector3(0.2, 1.07, 0.0), _pm["pot"])

# A low coffee table: a walnut frame holding a marble top, books and a bowl.
func _pent_coffee_table(c: Vector3, along_x: bool, length: float, depth: float) -> void:
	var xf := _pent_xf(c, along_x, 1.0)
	_lcol(xf, Vector3(length, 0.5, depth), Vector3(0.0, 0.25, 0.0))
	_lb(xf, Vector3(length, 0.06, depth), Vector3(0.0, 0.47, 0.0), _pm["marble"], 0.015)
	_lb(xf, Vector3(length - 0.08, 0.08, depth - 0.08), Vector3(0.0, 0.4, 0.0), _pm["walnut"], 0.01)
	_lb(xf, Vector3(length - 0.3, 0.025, depth - 0.3), Vector3(0.0, 0.1, 0.0), _pm["walnut"], 0.006)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_lb(xf, Vector3(0.06, 0.38, 0.06), Vector3(sx * (length * 0.5 - 0.1), 0.19, sz * (depth * 0.5 - 0.1)), _pm["walnut"], 0.008)
	for s in 2:
		_lb(xf, Vector3(0.36, 0.05, 0.28), Vector3(-length * 0.25, 0.525 + float(s) * 0.05, 0.0), _pm["books"][s + 2], 0.0, Vector3(0.0, 0.2 * float(s), 0.0))
	_lsph(xf, Vector3(0.2, 0.06, 0.2), Vector3(length * 0.22, 0.53, 0.0), _pm["brass"])

# A round side table on a pedestal.
func _pent_side_table(c: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	_lcol(xf, Vector3(1.0, 0.5, 1.0), Vector3(0.0, 0.25, 0.0))
	_lc(xf, 0.42, 0.42, 0.04, Vector3(0.0, 0.48, 0.0), _pm["walnut"], 24)
	_lc(xf, 0.04, 0.06, 0.42, Vector3(0.0, 0.25, 0.0), _pm["walnut"], 10)
	_lc(xf, 0.24, 0.2, 0.04, Vector3(0.0, 0.02, 0.0), _pm["walnut"], 18)
	for s in 2:
		_lb(xf, Vector3(0.3, 0.05, 0.22), Vector3(0.05, 0.525 + float(s) * 0.05, 0.05), _pm["books"][s], 0.0, Vector3(0.0, 0.4 * float(s), 0.0))

# A library globe on a turned walnut stand, held in a brass meridian.
func _pent_globe(c: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	_fk.collide_cyl(0.5, 1.2, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0)))
	_lc(xf, 0.34, 0.3, 0.06, Vector3(0.0, 0.03, 0.0), _pm["walnut"], 18)
	_lc(xf, 0.05, 0.08, 0.6, Vector3(0.0, 0.36, 0.0), _pm["walnut"], 12)
	_lc(xf, 0.38, 0.38, 0.05, Vector3(0.0, 0.69, 0.0), _pm["walnut"], 24)
	_lsph(xf, Vector3(0.34, 0.34, 0.34), Vector3(0.0, 1.06, 0.0), _pm["globe"], Vector3(0.0, 0.0, 0.41))
	_lring(xf, 0.37, 0.012, Vector3(0.0, 1.06, 0.0), _pm["brass"], Vector3(PI * 0.5, 0.0, 0.41))

# The fireplace, built into a chimney breast on the lounge's east wall: a nero
# marble surround and mantel, a real firebox with logs on a grate and flames,
# a marble hearth, a painting above. `face` (±1) is the direction into the room.
func _pent_fireplace(c: Vector3, face: float) -> void:
	var xf := _pent_xf(Vector3(c.x + face * -0.2, 0.0, c.z), false, face)
	var pl: Material = _pm["plaster"]
	var nero: Material = _pm["nero"]
	_lcol(xf, Vector3(3.4, 5.0, 0.55), Vector3(0.0, 2.5, 0.275))
	# the breast, round an opening 1.6 wide and 1.1 high
	_lb(xf, Vector3(0.9, 5.0, 0.55), Vector3(-1.25, 2.5, 0.275), pl, 0.0)
	_lb(xf, Vector3(0.9, 5.0, 0.55), Vector3(1.25, 2.5, 0.275), pl, 0.0)
	_lb(xf, Vector3(1.6, 3.9, 0.55), Vector3(0.0, 3.05, 0.275), pl, 0.0)
	_lb(xf, Vector3(1.6, 1.1, 0.04), Vector3(0.0, 0.55, 0.06), _pm["soot"], 0.0)
	for sx in [-1.0, 1.0]:
		_lb(xf, Vector3(0.04, 1.1, 0.5), Vector3(sx * 0.78, 0.55, 0.3), _pm["soot"], 0.0)
	_lb(xf, Vector3(1.6, 0.04, 0.5), Vector3(0.0, 1.08, 0.3), _pm["soot"], 0.0)
	# the surround and mantel
	for sx in [-1.0, 1.0]:
		_lb(xf, Vector3(0.36, 1.3, 0.1), Vector3(sx * 0.98, 0.65, 0.6), nero, 0.02)
		_lb(xf, Vector3(0.44, 0.1, 0.14), Vector3(sx * 0.98, 0.05, 0.61), nero, 0.02)
	_lb(xf, Vector3(2.32, 0.3, 0.1), Vector3(0.0, 1.27, 0.6), nero, 0.02)
	_lb(xf, Vector3(2.7, 0.08, 0.3), Vector3(0.0, 1.46, 0.66), nero, 0.02)
	_lb(xf, Vector3(2.6, 0.05, 0.24), Vector3(0.0, 1.395, 0.64), nero, 0.015)
	_lb(xf, Vector3(3.0, 0.05, 0.75), Vector3(0.0, 0.025, 0.85), nero, 0.012)
	# grate, logs, embers, flames
	for gx in [-0.45, 0.45]:
		_lb(xf, Vector3(0.04, 0.16, 0.36), Vector3(gx, 0.08, 0.3), _pm["black"], 0.005)
	_lb(xf, Vector3(1.1, 0.03, 0.34), Vector3(0.0, 0.16, 0.3), _pm["black"], 0.0)
	_lb(xf, Vector3(1.0, 0.02, 0.3), Vector3(0.0, 0.18, 0.3), _pm["ember"], 0.0)
	_lc(xf, 0.07, 0.07, 1.0, Vector3(0.0, 0.25, 0.22), _pm["log"], 8, Vector3(0.0, 0.0, PI * 0.5))
	_lc(xf, 0.065, 0.065, 0.95, Vector3(0.0, 0.25, 0.38), _pm["log"], 8, Vector3(0.0, 0.2, PI * 0.5))
	_lc(xf, 0.06, 0.06, 0.85, Vector3(0.05, 0.37, 0.3), _pm["log"], 8, Vector3(0.0, -0.25, PI * 0.5))
	for k in 7:
		var fx := -0.42 + float(k) * 0.14
		var fh := 0.16 + 0.12 * absf(sin(float(k) * 2.3))
		_lsph(xf, Vector3(0.06, fh, 0.03), Vector3(fx, 0.36 + fh * 0.6, 0.3), _pm["fire"], Vector3(0.0, 0.0, sin(float(k) * 1.7) * 0.2))
	_pent_art(xf * Vector3(0.0, 2.95, 0.55), false, 1.9, 1.2, 1, face)
	var l := _pent_omni(xf * Vector3(0.0, 0.6, 1.1), Color(1.0, 0.5, 0.2), 9.0, 1.6)
	var tw := create_tween().set_loops()
	tw.tween_property(l, "light_energy", 2.0, 0.13)
	tw.tween_property(l, "light_energy", 1.3, 0.21)
	tw.tween_property(l, "light_energy", 1.8, 0.09)
	tw.tween_property(l, "light_energy", 1.45, 0.17)

# A run of kitchen counter against a wall: walnut doors and drawers on a black
# carcass, brass pulls, a marble top. The run along the wall carries a marble
# splashback, wall cabinets and the range and its hood; the run under the glass
# carries the sink.
func _pent_counter(c: Vector3, along_x: bool, length: float, face: float, wall := true) -> void:
	var xf := _pent_xf(c, along_x, face)
	var wd: Material = _pm["walnut"]
	var br: Material = _pm["brass"]
	_lcol(xf, Vector3(length, 0.97, 0.8), Vector3(0.0, 0.485, 0.0))
	_lb(xf, Vector3(length, 0.1, 0.66), Vector3(0.0, 0.05, -0.06), _pm["black"], 0.0)
	_lb(xf, Vector3(length, 0.8, 0.74), Vector3(0.0, 0.5, -0.03), _pm["black"], 0.0)
	var n := maxi(1, roundi(length / 0.6))
	var dw := length / float(n)
	for i in n:
		var x := -length * 0.5 + dw * (float(i) + 0.5)
		if wall and absf(x) < 0.45:
			# the oven
			_lb(xf, Vector3(dw - 0.012, 0.78, 0.025), Vector3(x, 0.5, 0.35), _pm["steel"], 0.006)
			_lb(xf, Vector3(dw - 0.12, 0.32, 0.01), Vector3(x, 0.45, 0.365), _pm["black"], 0.0)
			_lc(xf, 0.012, 0.012, dw - 0.14, Vector3(x, 0.75, 0.39), _pm["steel"], 6, Vector3(0.0, 0.0, PI * 0.5))
			continue
		_lb(xf, Vector3(dw - 0.012, 0.17, 0.025), Vector3(x, 0.8, 0.35), wd, 0.006)
		_lb(xf, Vector3(dw - 0.012, 0.6, 0.025), Vector3(x, 0.4, 0.35), wd, 0.006)
		_lb(xf, Vector3(0.18, 0.014, 0.02), Vector3(x, 0.84, 0.375), br, 0.004)
		_lb(xf, Vector3(0.014, 0.16, 0.02), Vector3(x + (dw * 0.5 - 0.07) * (1.0 if i % 2 == 0 else -1.0), 0.6, 0.375), br, 0.004)
	_lb(xf, Vector3(length + 0.02, 0.05, 0.82), Vector3(0.0, 0.945, 0.01), _pm["marble"], 0.01)
	if wall:
		_lb(xf, Vector3(length, 0.86, 0.02), Vector3(0.0, 1.4, -0.39), _pm["marble"], 0.0)
		# the range: a black glass hob, four burners, a steel hood and flue
		_lb(xf, Vector3(0.86, 0.012, 0.56), Vector3(0.0, 0.976, 0.04), _pm["black"], 0.0)
		for bx in [-0.22, 0.22]:
			for bz in [-0.1, 0.16]:
				_lring(xf, 0.08, 0.008, Vector3(bx, 0.984, bz), _pm["steel"])
		_lc(xf, 0.78, 0.2, 0.45, Vector3(0.0, 2.1, -0.08), _pm["steel"], 4, Vector3(0.0, PI * 0.25, 0.0))
		_lb(xf, Vector3(0.4, 2.65, 0.32), Vector3(0.0, 3.65, -0.24), _pm["steel"], 0.01)
		_lb(xf, Vector3(0.8, 0.01, 0.5), Vector3(0.0, 1.87, -0.08), _pm["bulb"], 0.0)
		# wall cabinets either side of the hood
		for side in [-1.0, 1.0]:
			var a := 0.75
			var b := length * 0.5 - 0.1
			var mid: float = side * (a + b) * 0.5
			var ln := b - a
			_lb(xf, Vector3(ln, 0.9, 0.36), Vector3(mid, 2.3, -0.22), _pm["black"], 0.0)
			var m2 := maxi(1, roundi(ln / 0.6))
			var w2 := ln / float(m2)
			for j in m2:
				var x2: float = mid - ln * 0.5 + w2 * (float(j) + 0.5)
				_lb(xf, Vector3(w2 - 0.012, 0.88, 0.025), Vector3(x2, 2.3, -0.03), wd, 0.006)
				_lb(xf, Vector3(0.014, 0.16, 0.02), Vector3(x2 + (w2 * 0.5 - 0.07) * (1.0 if j % 2 == 0 else -1.0), 1.95, -0.005), br, 0.004)
			_lb(xf, Vector3(ln, 0.02, 0.3), Vector3(mid, 1.84, -0.22), _pm["bulb"], 0.0)
	else:
		# the sink and its tap
		_lb(xf, Vector3(0.84, 0.006, 0.46), Vector3(0.0, 0.972, 0.04), _pm["steel"], 0.0)
		_lb(xf, Vector3(0.76, 0.004, 0.38), Vector3(0.0, 0.976, 0.04), _pm["black"], 0.0)
		_lc(xf, 0.025, 0.025, 0.36, Vector3(0.0, 1.15, -0.26), br, 10)
		_lrod(xf, Vector3(0.0, 1.32, -0.26), Vector3(0.0, 1.34, -0.04), 0.018, br)
		_lrod(xf, Vector3(0.0, 1.34, -0.04), Vector3(0.0, 1.24, 0.02), 0.016, br)

# The island: a walnut base under a black marble waterfall top, with an
# overhang for the stools, a fruit bowl, and a brass pot rack above.
func _pent_island(c: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	var nero: Material = _pm["nero"]
	_lcol(xf, Vector3(4.4, 1.0, 2.0), Vector3(0.0, 0.5, 0.0))
	_lb(xf, Vector3(4.0, 0.12, 1.3), Vector3(0.0, 0.06, -0.2), _pm["black"], 0.0)
	_lb(xf, Vector3(4.2, 0.82, 1.5), Vector3(0.0, 0.53, -0.2), _pm["walnut"], 0.01)
	for gx in range(-3, 4):
		_lb(xf, Vector3(0.012, 0.78, 0.01), Vector3(float(gx) * 0.6, 0.53, 0.553), _pm["black"], 0.0)
	_lb(xf, Vector3(4.4, 0.06, 2.0), Vector3(0.0, 0.97, 0.0), nero, 0.01)
	for sx in [-1.0, 1.0]:
		_lb(xf, Vector3(0.06, 0.94, 2.0), Vector3(sx * 2.17, 0.47, 0.0), nero, 0.01)
	_lc(xf, 0.12, 0.22, 0.1, Vector3(0.9, 1.05, -0.2), _pm["brass"], 16)
	for k in 4:
		_lsph(xf, Vector3(0.05, 0.05, 0.05), Vector3(0.84 + float(k % 2) * 0.12, 1.1 + float(k / 2) * 0.05, -0.24 + float(k % 3) * 0.06), _pm["fruit"])
	for st in [-2.0, 0.0, 2.0]:
		var sx := Transform3D(Basis.IDENTITY, c + Vector3(st, 0.0, 2.4))
		_fk.collide_cyl(0.2, 0.7, sx * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.35, 0.0)))
		_lc(sx, 0.2, 0.2, 0.02, Vector3(0.0, 0.01, 0.0), _pm["steel"], 16)
		_lc(sx, 0.022, 0.022, 0.66, Vector3(0.0, 0.35, 0.0), _pm["steel"], 8)
		_lring(sx, 0.16, 0.01, Vector3(0.0, 0.3, 0.0), _pm["brass"])
		for a in 3:
			var ang := TAU * float(a) / 3.0
			_lrod(sx, Vector3(0.0, 0.3, 0.0), Vector3(cos(ang) * 0.16, 0.3, sin(ang) * 0.16), 0.008, _pm["brass"])
		_lc(sx, 0.2, 0.21, 0.07, Vector3(0.0, 0.715, 0.0), _pm["leather"], 16)
	# pot rack
	for rz in [-0.25, 0.25]:
		_lc(xf, 0.016, 0.016, 3.0, Vector3(0.0, 3.4, rz), _pm["brass"], 8, Vector3(0.0, 0.0, PI * 0.5))
	for rx in [-1.4, 1.4]:
		_lrod(xf, Vector3(rx, 3.4, 0.0), Vector3(rx, 5.0, 0.0), 0.008, _pm["brass"])
		_lb(xf, Vector3(0.03, 0.03, 0.5), Vector3(rx, 3.4, 0.0), _pm["brass"], 0.0)
	for k in 5:
		var px := -1.0 + float(k) * 0.5
		var rz := -0.25 if k % 2 == 0 else 0.25
		_lrod(xf, Vector3(px, 3.4, rz), Vector3(px, 3.1, rz), 0.012, _pm["steel"])
		_lc(xf, 0.12 + 0.02 * float(k % 3), 0.12 + 0.02 * float(k % 3), 0.04, Vector3(px, 2.97 - 0.02 * float(k % 3), rz), _pm["steel"], 16, Vector3(PI * 0.5, 0.0, 0.0))

# The study desk: a walnut pedestal desk with a leather inlay, a monitor, a
# keyboard, a banker's lamp, papers.
func _pent_desk(c: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	var wd: Material = _pm["walnut"]
	_lcol(xf, Vector3(3.0, 0.78, 1.5), Vector3(0.0, 0.39, 0.0))
	_lb(xf, Vector3(3.0, 0.05, 1.5), Vector3(0.0, 0.755, 0.0), wd, 0.015)
	_lb(xf, Vector3(2.0, 0.004, 0.8), Vector3(0.0, 0.782, 0.15), _pm["leather"], 0.0)
	for sx in [-1.0, 1.0]:
		_lb(xf, Vector3(0.7, 0.7, 1.4), Vector3(sx * 1.1, 0.38, 0.0), wd, 0.012)
		for k in 3:
			var y := 0.17 + float(k) * 0.22
			_lb(xf, Vector3(0.64, 0.2, 0.02), Vector3(sx * 1.1, y, 0.705), _pm["dkwood"], 0.008)
			_lb(xf, Vector3(0.12, 0.016, 0.02), Vector3(sx * 1.1, y, 0.725), _pm["brass"], 0.004)
	_lb(xf, Vector3(1.5, 0.5, 0.03), Vector3(0.0, 0.48, -0.6), wd, 0.008)
	_lb(xf, Vector3(0.26, 0.012, 0.18), Vector3(0.0, 0.786, -0.42), _pm["black"], 0.004)
	_lb(xf, Vector3(0.04, 0.3, 0.03), Vector3(0.0, 0.94, -0.46), _pm["black"], 0.005)
	_lb(xf, Vector3(0.72, 0.43, 0.03), Vector3(0.0, 1.12, -0.43), _pm["black"], 0.008)
	_lb(xf, Vector3(0.68, 0.39, 0.004), Vector3(0.0, 1.12, -0.413), _pm["screen"], 0.0)
	_lb(xf, Vector3(0.44, 0.016, 0.14), Vector3(0.0, 0.79, 0.1), _pm["black"], 0.004)
	_lb(xf, Vector3(0.3, 0.008, 0.4), Vector3(-0.7, 0.788, 0.05), _pm["linen"], 0.0, Vector3(0.0, 0.2, 0.0))
	# the banker's lamp
	_lc(xf, 0.08, 0.08, 0.02, Vector3(0.95, 0.79, -0.35), _pm["brass"], 12)
	_lc(xf, 0.012, 0.012, 0.3, Vector3(0.95, 0.94, -0.35), _pm["brass"], 6)
	_lsph(xf, Vector3(0.2, 0.05, 0.08), Vector3(0.95, 1.1, -0.3), _pm["green"])
	_pent_omni(xf * Vector3(0.95, 1.0, -0.2), Color(0.9, 1.0, 0.75), 3.5, 0.6)

# A desk chair: a five-star base on casters, a gas lift, a leather seat and back.
func _pent_office_chair(c: Vector3) -> void:
	var xf := _pent_xf(c, true, -1.0)
	_lcol(xf, Vector3(0.6, 0.95, 0.6), Vector3(0.0, 0.475, 0.0))
	for k in 5:
		var ang := TAU * float(k) / 5.0
		var e := Vector3(cos(ang) * 0.3, 0.06, sin(ang) * 0.3)
		_lrod(xf, Vector3(0.0, 0.1, 0.0), e, 0.018, _pm["black"])
		_lsph(xf, Vector3(0.03, 0.03, 0.03), e + Vector3(0.0, -0.03, 0.0), _pm["black"])
	_lc(xf, 0.028, 0.028, 0.36, Vector3(0.0, 0.28, 0.0), _pm["steel"], 8)
	_lb(xf, Vector3(0.52, 0.1, 0.5), Vector3(0.0, 0.5, 0.0), _pm["leather"], 0.04)
	_lb(xf, Vector3(0.48, 0.66, 0.08), Vector3(0.0, 0.92, -0.25), _pm["leather"], 0.04, Vector3(-0.12, 0.0, 0.0))
	for sx in [-1.0, 1.0]:
		_lrod(xf, Vector3(sx * 0.25, 0.5, -0.1), Vector3(sx * 0.27, 0.68, -0.05), 0.015, _pm["black"])
		_lb(xf, Vector3(0.06, 0.03, 0.26), Vector3(sx * 0.27, 0.69, 0.0), _pm["black"], 0.01)

# The media wall: a black surround with the screen (showing a frame of a film)
# and a pair of tower speakers.
func _pent_screen(c: Vector3) -> void:
	var xf := _pent_xf(Vector3(c.x, 0.0, c.z), false, 1.0)
	_pent_blocks.append(_xf_aabb(xf, Vector3(6.0, 3.4, 0.3), Vector3(0.0, 1.9, 0.05)))
	_lb(xf, Vector3(5.8, 3.2, 0.1), Vector3(0.0, 1.9, 0.05), _pm["black"], 0.01)
	var qm := QuadMesh.new()
	qm.size = Vector2(5.4, 2.85)
	qm.material = _pm["film"]
	var mi := MeshInstance3D.new()
	Build.props(mi, {
		mesh = qm, transform = xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.9, 0.105)),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	add_child(mi)
	_lb(xf, Vector3(5.0, 0.4, 0.5), Vector3(0.0, 0.2, 0.25), _pm["walnut"], 0.012)
	_lcol(xf, Vector3(5.0, 0.4, 0.5), Vector3(0.0, 0.2, 0.25))
	for sx in [-1.0, 1.0]:
		_lb(xf, Vector3(0.3, 1.15, 0.32), Vector3(sx * 3.4, 0.575, 0.2), _pm["black"], 0.02)
		_lcol(xf, Vector3(0.3, 1.15, 0.32), Vector3(sx * 3.4, 0.575, 0.2))
		for k in 3:
			_lc(xf, 0.08 - float(k) * 0.015, 0.08 - float(k) * 0.015, 0.01, Vector3(sx * 3.4, 0.35 + float(k) * 0.3, 0.362), _pm["steel"], 14, Vector3(PI * 0.5, 0.0, 0.0))

# The bed: a walnut plinth, a mattress under a duvet and a folded throw,
# pillows, a tall channel-tufted headboard, nightstands with lamps, a bench.
func _pent_bed(c: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	_lcol(xf, Vector3(3.4, 0.55, 4.2), Vector3(0.0, 0.275, 0.0))
	_lcol(xf, Vector3(3.8, 1.5, 0.3), Vector3(0.0, 0.75, -2.3))
	_lb(xf, Vector3(3.2, 0.06, 4.0), Vector3(0.0, 0.03, 0.0), _pm["black"], 0.0)
	_lb(xf, Vector3(3.4, 0.22, 4.2), Vector3(0.0, 0.17, 0.0), _pm["walnut"], 0.02)
	_lb(xf, Vector3(3.2, 0.24, 4.0), Vector3(0.0, 0.39, 0.05), _pm["linen"], 0.06)
	_lb(xf, Vector3(3.3, 0.1, 2.9), Vector3(0.0, 0.53, 0.62), _pm["duvet"], 0.05)
	for sx in [-1.0, 1.0]:
		_lb(xf, Vector3(0.05, 0.3, 2.9), Vector3(sx * 1.64, 0.4, 0.62), _pm["duvet"], 0.02)
	_lb(xf, Vector3(3.3, 0.3, 0.05), Vector3(0.0, 0.4, 2.06), _pm["duvet"], 0.02)
	_lb(xf, Vector3(3.36, 0.07, 0.6), Vector3(0.0, 0.6, 1.55), _pm["drape"], 0.03)
	_lb(xf, Vector3(3.3, 0.12, 0.3), Vector3(0.0, 0.56, -0.7), _pm["duvet"], 0.05)
	for sx in [-1.0, 1.0]:
		_lb(xf, Vector3(1.2, 0.24, 0.5), Vector3(sx * 0.78, 0.66, -1.6), _pm["linen"], 0.1, Vector3(0.45, 0.0, 0.0))
		_lb(xf, Vector3(0.62, 0.38, 0.14), Vector3(sx * 0.5, 0.74, -1.3), _pm["velvet"], 0.06, Vector3(-0.25, 0.0, 0.0))
	_lb(xf, Vector3(3.8, 1.5, 0.22), Vector3(0.0, 0.75, -2.32), _pm["velvet"], 0.03)
	for k in 9:
		_lb(xf, Vector3(0.38, 1.28, 0.08), Vector3(-1.68 + float(k) * 0.42, 0.84, -2.18), _pm["velvet"], 0.035)
	_lb(xf, Vector3(3.86, 0.05, 0.26), Vector3(0.0, 1.52, -2.32), _pm["walnut"], 0.01)
	for sx in [-2.3, 2.3]:
		var nx := Transform3D(Basis.IDENTITY, c + Vector3(sx, 0.0, -2.0))
		_lcol(nx, Vector3(0.9, 0.55, 0.8), Vector3(0.0, 0.275, 0.0))
		_lb(nx, Vector3(0.9, 0.5, 0.8), Vector3(0.0, 0.3, 0.0), _pm["walnut"], 0.015)
		_lb(nx, Vector3(0.94, 0.04, 0.84), Vector3(0.0, 0.57, 0.0), _pm["walnut"], 0.01)
		for k in 2:
			_lb(nx, Vector3(0.82, 0.2, 0.02), Vector3(0.0, 0.18 + float(k) * 0.22, 0.4), _pm["dkwood"], 0.008)
			_lb(nx, Vector3(0.14, 0.016, 0.02), Vector3(0.0, 0.18 + float(k) * 0.22, 0.42), _pm["brass"], 0.004)
		_pent_lamp(nx * Vector3(0.0, 0.59, -0.05), true)
	var bx := Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.0, 2.6))
	_lcol(bx, Vector3(3.0, 0.5, 0.7), Vector3(0.0, 0.25, 0.0))
	_lb(bx, Vector3(3.0, 0.12, 0.6), Vector3(0.0, 0.44, 0.0), _pm["leather"], 0.04)
	_lb(bx, Vector3(2.9, 0.05, 0.54), Vector3(0.0, 0.355, 0.0), _pm["walnut"], 0.01)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_lb(bx, Vector3(0.05, 0.34, 0.05), Vector3(sx * 1.38, 0.17, sz * 0.24), _pm["walnut"], 0.008)

# A tall walnut wardrobe on the bedroom's west wall: four doors, long brass
# pulls, a cornice and a plinth.
func _pent_wardrobe(c: Vector3) -> void:
	var xf := _pent_xf(c, false, 1.0)
	_lcol(xf, Vector3(4.0, 3.2, 1.0), Vector3(0.0, 1.6, 0.0))
	_lb(xf, Vector3(4.0, 3.0, 0.96), Vector3(0.0, 1.6, -0.02), _pm["walnut"], 0.01)
	_lb(xf, Vector3(3.96, 0.1, 0.92), Vector3(0.0, 0.05, -0.04), _pm["black"], 0.0)
	_lb(xf, Vector3(4.08, 0.12, 1.04), Vector3(0.0, 3.14, 0.0), _pm["walnut"], 0.02)
	for k in 4:
		var x := -1.5 + float(k)
		_lb(xf, Vector3(0.97, 2.86, 0.03), Vector3(x, 1.6, 0.47), _pm["walnut"], 0.008)
		_lb(xf, Vector3(0.75, 1.2, 0.012), Vector3(x, 2.25, 0.488), _pm["dkwood"], 0.01)
		_lb(xf, Vector3(0.75, 1.2, 0.012), Vector3(x, 0.95, 0.488), _pm["dkwood"], 0.01)
		_lb(xf, Vector3(0.018, 0.5, 0.024), Vector3(x + (0.4 if k % 2 == 0 else -0.4), 1.6, 0.5), _pm["brass"], 0.005)

# The freestanding tub by the east glass: an oval glazed shell, still water, a
# floor-mounted brass filler.
func _pent_tub(c: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	_lcol(xf, Vector3(2.4, 0.65, 1.3), Vector3(0.0, 0.4, 0.0))
	var sh := Basis.from_scale(Vector3(1.18, 1.0, 0.64))
	_fk.cyl(0.92, 1.0, 0.62, xf * Transform3D(sh, Vector3(0.0, 0.31, 0.0)), _pm["ceramic"], false, 32)
	_fk.cyl(0.92, 0.92, 0.01, xf * Transform3D(sh, Vector3(0.0, 0.625, 0.0)), _pm["ceramic"], false, 32)
	_fk.cyl(0.86, 0.86, 0.012, xf * Transform3D(sh, Vector3(0.0, 0.628, 0.0)), _pm["water"], false, 32)
	_lc(xf, 0.025, 0.025, 1.0, Vector3(-1.4, 0.5, 0.0), _pm["brass"], 10)
	_lrod(xf, Vector3(-1.4, 1.0, 0.0), Vector3(-1.2, 1.02, 0.0), 0.02, _pm["brass"])
	_lc(xf, 0.08, 0.08, 0.02, Vector3(-1.4, 0.01, 0.0), _pm["brass"], 12)

# The vanity on the ensuite's north wall: a floating walnut cabinet with a
# marble top and two basins, brass taps, a long backlit mirror.
func _pent_vanity(c: Vector3) -> void:
	var xf := _pent_xf(c, true, 1.0)
	_lcol(xf, Vector3(4.0, 1.0, 0.7), Vector3(0.0, 0.5, 0.0))
	_lb(xf, Vector3(3.9, 0.55, 0.62), Vector3(0.0, 0.62, -0.03), _pm["walnut"], 0.012)
	for k in 4:
		_lb(xf, Vector3(0.95, 0.5, 0.02), Vector3(-1.46 + float(k) * 0.975, 0.62, 0.29), _pm["dkwood"], 0.008)
		_lb(xf, Vector3(0.2, 0.014, 0.02), Vector3(-1.46 + float(k) * 0.975, 0.84, 0.31), _pm["brass"], 0.004)
	_lb(xf, Vector3(4.0, 0.06, 0.7), Vector3(0.0, 0.93, 0.0), _pm["marble"], 0.012)
	for sx in [-1.0, 1.0]:
		_lc(xf, 0.24, 0.2, 0.12, Vector3(sx * 1.0, 1.0, 0.03), _pm["ceramic"], 20)
		_lc(xf, 0.19, 0.19, 0.005, Vector3(sx * 1.0, 1.058, 0.03), _pm["black"], 16)
		_lc(xf, 0.02, 0.02, 0.3, Vector3(sx * 1.0, 1.11, -0.27), _pm["brass"], 8)
		_lrod(xf, Vector3(sx * 1.0, 1.25, -0.27), Vector3(sx * 1.0, 1.25, -0.08), 0.014, _pm["brass"])
	_lb(xf, Vector3(3.5, 1.4, 0.03), Vector3(0.0, 2.1, -0.33), _pm["mirror"], 0.0)
	_lb(xf, Vector3(3.6, 1.5, 0.02), Vector3(0.0, 2.1, -0.345), _pm["bulb"], 0.0)

# The walk-in shower in the ensuite's south-west corner: glass panels in thin
# black frames (they stop bullets, as they always did), marble walls, a rain head.
func _pent_shower() -> void:
	var g: Material = _pm["iglass"]
	_fk.box(Vector3(0.06, 3.0, 3.0), Transform3D(Basis.IDENTITY, Vector3(30.5, 1.5, -6.0)), g, true, 0.0, false)
	_fk.box(Vector3(3.0, 3.0, 0.06), Transform3D(Basis.IDENTITY, Vector3(29.0, 1.5, -7.5)), g, true, 0.0, false)
	for f in [[Vector3(0.05, 3.0, 0.05), Vector3(30.5, 1.5, -7.5)], [Vector3(0.05, 3.0, 0.05), Vector3(27.5, 1.5, -7.5)],
			[Vector3(0.05, 0.05, 3.0), Vector3(30.5, 3.0, -6.0)], [Vector3(3.0, 0.05, 0.05), Vector3(29.0, 3.0, -7.5)],
			[Vector3(0.05, 0.05, 3.0), Vector3(30.5, 0.02, -6.0)], [Vector3(3.0, 0.05, 0.05), Vector3(29.0, 0.02, -7.5)]]:
		_pb(f[0], f[1], _pm["black"], false, 0.0)
	_pb(Vector3(4.3, 0.04, 3.9), Vector3(28.32, 0.02, -5.6), _pm["nero"], false, 0.01)
	_pb(Vector3(0.03, 3.0, 4.0), Vector3(26.165, 1.5, -5.6), _pm["marble"], false, 0.0)
	_pb(Vector3(4.4, 3.0, 0.03), Vector3(28.3, 1.5, -3.665), _pm["marble"], false, 0.0)
	_pb(Vector3(0.6, 0.02, 0.6), Vector3(28.3, 0.045, -5.5), _pm["steel"], false, 0.0)
	_pc(0.012, 0.012, 1.3, Vector3(28.3, 4.35, -5.5), _pm["steel"], false, 6)
	_pc(0.2, 0.2, 0.03, Vector3(28.3, 3.69, -5.5), _pm["steel"], false, 20)


# A banker's lamp in a frame's local space: a brass foot and stem, the green
# glass shade, and its own small pool of light.
func _pent_banker(xf: Transform3D, p: Vector3) -> void:
	_lc(xf, 0.08, 0.08, 0.02, p + Vector3(0.0, 0.01, 0.0), _pm["brass"], 12)
	_lc(xf, 0.012, 0.012, 0.3, p + Vector3(0.0, 0.16, 0.0), _pm["brass"], 6)
	_lsph(xf, Vector3(0.2, 0.05, 0.08), p + Vector3(0.0, 0.32, 0.05), _pm["green"])
	_pent_omni(xf * (p + Vector3(0.0, 0.22, 0.15)), Color(0.92, 1.0, 0.78), 4.0, 0.7)

# A library reading table: walnut on four square legs, a banker's lamp at each
# end, books open and stacked; two chairs to each long side.
func _pent_reading_table(c: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	var wd: Material = _pm["walnut"]
	_lcol(xf, Vector3(2.6, 0.78, 1.1), Vector3(0.0, 0.39, 0.0))
	_lb(xf, Vector3(2.6, 0.05, 1.1), Vector3(0.0, 0.755, 0.0), wd, 0.015)
	_lb(xf, Vector3(2.4, 0.12, 0.9), Vector3(0.0, 0.67, 0.0), wd, 0.01)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_lb(xf, Vector3(0.08, 0.7, 0.08), Vector3(sx * 1.18, 0.35, sz * 0.43), wd, 0.01)
		_pent_banker(xf, Vector3(sx * 1.05, 0.78, 0.0))
	var books: Array = _pm["books"]
	for k in 4:
		_lb(xf, Vector3(0.24, 0.035, 0.17), Vector3(-0.4 + float(k % 2) * 0.03, 0.8 + float(k) * 0.035, -0.15), books[k], 0.0, Vector3(0.0, float(k) * 0.3, 0.0))
	_lb(xf, Vector3(0.36, 0.01, 0.25), Vector3(0.35, 0.785, 0.1), _pm["linen"], 0.0, Vector3(0.0, 0.0, -0.05))
	for cx in [-0.6, 0.6]:
		_pent_chair(c + Vector3(cx, 0.0, -0.95), true, 1.0)
		_pent_chair(c + Vector3(cx, 0.0, 0.95), true, -1.0)

# The rolling ladder on a library case: two walnut rails leaning on a brass
# rod, rungs between.
func _pent_ladder(c: Vector3, along_x: bool, face: float) -> void:
	var xf := _pent_xf(c, along_x, face)
	for sx in [-0.25, 0.25]:
		_lrod(xf, Vector3(sx, 0.0, 0.85), Vector3(sx, 3.05, 0.05), 0.025, _pm["walnut"], 6)
	for k in 9:
		var t := (float(k) + 0.6) / 10.0
		_lrod(xf, Vector3(-0.25, t * 3.05, 0.85 - t * 0.8), Vector3(0.25, t * 3.05, 0.85 - t * 0.8), 0.016, _pm["walnut"], 6)
	_lrod(xf, Vector3(-3.0, 3.0, 0.03), Vector3(3.0, 3.0, 0.03), 0.014, _pm["brass"], 6)

# A glass-fronted display cabinet: walnut frame, glazed doors, three shelves
# of crystal, porcelain and gilt, lit from inside.
func _pent_cabinet(c: Vector3, along_x: bool, face: float) -> void:
	var xf := _pent_xf(c, along_x, face)
	var wd: Material = _pm["walnut"]
	_lcol(xf, Vector3(1.7, 2.5, 0.55), Vector3(0.0, 1.25, 0.0))
	_lb(xf, Vector3(1.7, 0.15, 0.55), Vector3(0.0, 0.075, 0.0), wd, 0.01)
	_lb(xf, Vector3(1.78, 0.1, 0.6), Vector3(0.0, 2.45, 0.02), wd, 0.02)
	_lb(xf, Vector3(1.66, 2.3, 0.03), Vector3(0.0, 1.3, -0.25), _pm["drape"], 0.0)
	for sx in [-1.0, 1.0]:
		_lb(xf, Vector3(0.06, 2.3, 0.55), Vector3(sx * 0.82, 1.3, 0.0), wd, 0.008)
	_lb(xf, Vector3(0.04, 2.25, 0.04), Vector3(0.0, 1.3, 0.25), wd, 0.006)
	_lb(xf, Vector3(1.6, 2.2, 0.01), Vector3(0.0, 1.3, 0.26), _pm["iglass"], 0.0)
	_lb(xf, Vector3(1.5, 0.02, 0.03), Vector3(0.0, 2.36, 0.1), _pm["bulb"], 0.0)
	var things: Array = [_pm["crystal"], _pm["ceramic"], _pm["gilt"]]
	for sh in 3:
		var y := 0.55 + float(sh) * 0.62
		_lb(xf, Vector3(1.58, 0.025, 0.45), Vector3(0.0, y, 0.0), _pm["iglass"], 0.0)
		for k in 4:
			var x := -0.55 + float(k) * 0.37
			var mt: Material = things[(sh + k) % 3]
			if (sh + k) % 2 == 0:
				_lc(xf, 0.05, 0.07, 0.22, Vector3(x, y + 0.12, 0.02), mt, 10)
			else:
				_lsph(xf, Vector3(0.08, 0.1, 0.08), Vector3(x, y + 0.1, 0.02), mt)

# A tall floor speaker: a black cabinet, its drivers, a dark grille edge.
func _pent_speaker(c: Vector3, along_x: bool, face: float) -> void:
	var xf := _pent_xf(c, along_x, face)
	_lcol(xf, Vector3(0.42, 1.45, 0.45), Vector3(0.0, 0.725, 0.0))
	_lb(xf, Vector3(0.42, 1.4, 0.45), Vector3(0.0, 0.75, 0.0), _pm["black"], 0.02)
	_lb(xf, Vector3(0.5, 0.05, 0.5), Vector3(0.0, 0.025, 0.0), _pm["dkwood"], 0.01)
	for e in [[0.06, 1.25], [0.13, 0.95], [0.13, 0.6], [0.13, 0.27]]:
		_lc(xf, float(e[0]), float(e[0]) * 0.8, 0.02, Vector3(0.0, float(e[1]), 0.226), _pm["pot"], 18, Vector3(PI * 0.5, 0.0, 0.0))
		_lc(xf, float(e[0]) * 0.3, float(e[0]) * 0.3, 0.025, Vector3(0.0, float(e[1]), 0.23), _pm["steel"], 10, Vector3(PI * 0.5, 0.0, 0.0))

# A long low media console: black lacquer, a strip of warm light under it.
func _pent_media_console(c: Vector3, along_x: bool, length: float, face: float) -> void:
	var xf := _pent_xf(c, along_x, face)
	_lcol(xf, Vector3(length, 0.45, 0.45), Vector3(0.0, 0.225, 0.0))
	_lb(xf, Vector3(length, 0.38, 0.45), Vector3(0.0, 0.25, 0.0), _pm["black"], 0.012)
	_lb(xf, Vector3(length - 0.1, 0.012, 0.02), Vector3(0.0, 0.05, 0.2), _pm["amber"], 0.0)
	var n := maxi(2, roundi(length / 0.9))
	for k in n:
		var x := -length * 0.5 + (float(k) + 0.5) * length / float(n)
		_lb(xf, Vector3(length / float(n) - 0.03, 0.32, 0.01), Vector3(x, 0.25, 0.228), _pm["dkwood"], 0.004)

# A bedroom dresser of six drawers, and a gilt-framed mirror over it.
func _pent_dresser(c: Vector3, along_x: bool, face: float) -> void:
	var xf := _pent_xf(c, along_x, face)
	var wd: Material = _pm["walnut"]
	_lcol(xf, Vector3(2.2, 0.95, 0.6), Vector3(0.0, 0.475, 0.0))
	_lb(xf, Vector3(2.2, 0.85, 0.58), Vector3(0.0, 0.5, 0.0), wd, 0.012)
	_lb(xf, Vector3(2.26, 0.05, 0.64), Vector3(0.0, 0.95, 0.0), _pm["marble"], 0.01)
	for col in 2:
		for row in 3:
			var x := -0.54 + float(col) * 1.08
			var y := 0.24 + float(row) * 0.25
			_lb(xf, Vector3(1.02, 0.22, 0.02), Vector3(x, y, 0.295), _pm["dkwood"], 0.006)
			_lb(xf, Vector3(0.16, 0.014, 0.02), Vector3(x, y, 0.315), _pm["brass"], 0.004)
	_pent_lamp(xf * Vector3(-0.75, 0.975, 0.0), true)
	_lsph(xf, Vector3(0.12, 0.05, 0.12), Vector3(0.45, 1.0, 0.05), _pm["gilt"])
	# the mirror on the wall behind
	_lb(xf, Vector3(1.5, 1.1, 0.03), Vector3(0.0, 1.85, -0.27), _pm["mirror"], 0.0)
	for e in [[Vector3(1.66, 0.08, 0.06), Vector3(0.0, 2.44, -0.27)], [Vector3(1.66, 0.08, 0.06), Vector3(0.0, 1.26, -0.27)],
			[Vector3(0.08, 1.26, 0.06), Vector3(-0.79, 1.85, -0.27)], [Vector3(0.08, 1.26, 0.06), Vector3(0.79, 1.85, -0.27)]]:
		_lb(xf, e[0], e[1], _pm["gilt"], 0.015)

# An upholstered bench, buttoned, on four turned legs.
func _pent_bench(c: Vector3, along_x: bool, length: float) -> void:
	var xf := _pent_xf(c, along_x, 1.0)
	_lcol(xf, Vector3(length, 0.5, 0.5), Vector3(0.0, 0.25, 0.0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_lc(xf, 0.025, 0.035, 0.32, Vector3(sx * (length * 0.5 - 0.08), 0.16, sz * 0.17), _pm["walnut"], 8)
	_lb(xf, Vector3(length, 0.18, 0.48), Vector3(0.0, 0.41, 0.0), _pm["velvet"], 0.06)

# A brass bar cart: two glass shelves, decanters and glasses.
func _pent_bar_cart(c: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	_lcol(xf, Vector3(1.0, 0.9, 0.5), Vector3(0.0, 0.45, 0.0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_lc(xf, 0.014, 0.014, 0.85, Vector3(sx * 0.46, 0.45, sz * 0.21), _pm["brass"], 6)
		_lring(xf, 0.06, 0.012, Vector3(sx * 0.46, 0.07, 0.0), _pm["black"], Vector3(0.0, 0.0, PI * 0.5))
	for y in [0.25, 0.75]:
		_lb(xf, Vector3(0.96, 0.02, 0.46), Vector3(0.0, y, 0.0), _pm["iglass"], 0.0)
	var tint := [Color(0.55, 0.3, 0.08, 0.6), Color(0.85, 0.82, 0.7, 0.4), Color(0.4, 0.12, 0.06, 0.6)]
	for k in 3:
		var dm := Build.mat({
			albedo_color = tint[k], transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, roughness = 0.05,
		})
		_lc(xf, 0.07, 0.07, 0.22, Vector3(-0.28 + float(k) * 0.28, 0.87, 0.0), dm, 12)
		_lsph(xf, Vector3(0.035, 0.035, 0.035), Vector3(-0.28 + float(k) * 0.28, 1.01, 0.0), _pm["crystal"])
	for k in 4:
		_lc(xf, 0.035, 0.03, 0.09, Vector3(-0.3 + float(k) * 0.2, 0.305, 0.08), _pm["crystal"], 10)

# The kitchen's refrigerator: a tall brushed steel column, two long handles.
func _pent_fridge(c: Vector3, along_x: bool, face: float) -> void:
	var xf := _pent_xf(c, along_x, face)
	_lcol(xf, Vector3(1.0, 2.3, 0.75), Vector3(0.0, 1.15, 0.0))
	_lb(xf, Vector3(1.0, 2.3, 0.72), Vector3(0.0, 1.15, -0.01), _pm["steel"], 0.015)
	_lb(xf, Vector3(0.004, 2.2, 0.02), Vector3(0.0, 1.15, 0.355), _pm["black"], 0.0)
	for sx in [-1.0, 1.0]:
		_lb(xf, Vector3(0.025, 1.1, 0.04), Vector3(sx * 0.08, 1.25, 0.39), _pm["steel"], 0.008)

# A gallery plinth: a nero-capped marble block, a sculpture on it, a spotlight.
func _pent_plinth(c: Vector3, kind: int) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	_lcol(xf, Vector3(0.8, 1.3, 0.8), Vector3(0.0, 0.65, 0.0))
	_lb(xf, Vector3(0.9, 0.1, 0.9), Vector3(0.0, 0.05, 0.0), _pm["nero"], 0.015)
	_lb(xf, Vector3(0.76, 1.12, 0.76), Vector3(0.0, 0.66, 0.0), _pm["marble"], 0.01)
	_lb(xf, Vector3(0.86, 0.08, 0.86), Vector3(0.0, 1.26, 0.0), _pm["nero"], 0.015)
	var y := 1.3
	match kind % 4:
		0:
			_lb(xf, Vector3(0.3, 0.04, 0.3), Vector3(0.0, y + 0.02, 0.0), _pm["nero"], 0.01)
			_lring(xf, 0.34, 0.07, Vector3(0.0, y + 0.42, 0.0), _pm["brass"], Vector3(PI * 0.5, 0.4, 0.0))
		1:
			for k in 4:
				_lb(xf, Vector3(0.34 - float(k) * 0.05, 0.22, 0.34 - float(k) * 0.05), Vector3(0.0, y + 0.11 + float(k) * 0.22, 0.0), _pm["nero"], 0.02, Vector3(0.0, float(k) * 0.42, 0.0))
		2:
			_lc(xf, 0.16, 0.06, 0.8, Vector3(0.0, y + 0.4, 0.0), _pm["marble"], 16)
			_lsph(xf, Vector3(0.12, 0.15, 0.12), Vector3(0.0, y + 0.92, 0.0), _pm["marble"])
		_:
			_lsph(xf, Vector3(0.3, 0.3, 0.3), Vector3(0.0, y + 0.32, 0.0), _pm["brass"])
			_lring(xf, 0.42, 0.018, Vector3(0.0, y + 0.32, 0.0), _pm["brass"], Vector3(0.5, 0.0, 0.3))
	var sp := SpotLight3D.new()
	Build.props(sp, {
		light_color = Color(1.0, 0.9, 0.75), light_energy = 4.0, spot_range = 6.0, spot_angle = 16.0,
		position = c + Vector3(0.0, 4.7, 0.6), rotation = Vector3(-PI * 0.5 + 0.13, 0.0, 0.0),
	})
	add_child(sp)
	_lc(xf, 0.06, 0.08, 0.16, Vector3(0.0, 4.86, 0.6), _pm["black"], 12)

# A fluted column at a corner of the crossing: a nero plinth and torus base, a
# shaft of twenty flutes, a flared capital under a square abacus.
func _pent_column(c: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, c)
	_fk.collide_cyl(0.4, 5.0, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.5, 0.0)))
	_lb(xf, Vector3(1.0, 0.24, 1.0), Vector3(0.0, 0.12, 0.0), _pm["nero"], 0.02)
	_lring(xf, 0.4, 0.06, Vector3(0.0, 0.3, 0.0), _pm["marble"])
	_lc(xf, 0.44, 0.4, 0.1, Vector3(0.0, 0.29, 0.0), _pm["marble"], 24)
	_lc(xf, 0.37, 0.34, 4.0, Vector3(0.0, 2.34, 0.0), _pm["marble"], 20)
	for k in 20:
		var ang := TAU * (float(k) + 0.5) / 20.0
		_lc(xf, 0.035, 0.035, 3.8, Vector3(cos(ang) * 0.355, 2.34, sin(ang) * 0.355), _pm["marble"], 6)
	_lring(xf, 0.36, 0.035, Vector3(0.0, 4.36, 0.0), _pm["marble"])
	_lc(xf, 0.36, 0.5, 0.36, Vector3(0.0, 4.56, 0.0), _pm["marble"], 24)
	_lb(xf, Vector3(1.06, 0.12, 1.06), Vector3(0.0, 4.8, 0.0), _pm["marble"], 0.02)
	_lb(xf, Vector3(1.12, 0.08, 1.12), Vector3(0.0, 4.9, 0.0), _pm["cream"], 0.015)

# The centrepiece under the skylight: a low black marble table bearing a tall
# brass armillary — rings within rings round a sphere.
func _pent_centrepiece() -> void:
	var xf := Transform3D(Basis.IDENTITY, Vector3.ZERO)
	_lcol(xf, Vector3(2.4, 0.5, 2.4), Vector3(0.0, 0.25, 0.0))
	_lb(xf, Vector3(2.4, 0.08, 2.4), Vector3(0.0, 0.46, 0.0), _pm["nero"], 0.02)
	_lb(xf, Vector3(2.0, 0.42, 2.0), Vector3(0.0, 0.21, 0.0), _pm["nero"], 0.015)
	_lc(xf, 0.24, 0.18, 0.12, Vector3(0.0, 0.56, 0.0), _pm["brass"], 18)
	_lc(xf, 0.04, 0.04, 0.5, Vector3(0.0, 0.85, 0.0), _pm["brass"], 10)
	var y := 1.55
	_lring(xf, 0.62, 0.025, Vector3(0.0, y, 0.0), _pm["brass"], Vector3(PI * 0.5, 0.0, 0.0))
	_lring(xf, 0.6, 0.02, Vector3(0.0, y, 0.0), _pm["brass"], Vector3(PI * 0.5, PI * 0.5, 0.0))
	_lring(xf, 0.58, 0.02, Vector3(0.0, y, 0.0), _pm["brass"], Vector3(0.41, 0.0, 0.0))
	_lring(xf, 0.5, 0.015, Vector3(0.0, y, 0.0), _pm["brass"], Vector3(PI * 0.5, PI * 0.25, 0.41))
	_lsph(xf, Vector3(0.16, 0.16, 0.16), Vector3(0.0, y, 0.0), _pm["nero"])
	_lrod(xf, Vector3(0.0, y - 0.7, 0.0), Vector3(0.0, y + 0.72, 0.0), 0.012, _pm["brass"])

# The elevator core in the foyer: nero marble cladding, two lifts in brass
# frames with brushed brass doors and lit floor indicators, a call panel.
func _pent_elevators() -> void:
	var xf := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 32.6))
	_add_box(Vector3(9.0, 5.0, 2.2), Vector3(0.0, 2.5, 33.7), _pm["nero"], 0.0)
	for ex in [-2.2, 2.2]:
		_lb(xf, Vector3(1.9, 0.14, 0.08), Vector3(ex, 2.85, -0.04), _pm["brass"], 0.015)
		for sx in [-1.0, 1.0]:
			_lb(xf, Vector3(0.14, 2.85, 0.08), Vector3(ex + sx * 0.88, 1.425, -0.04), _pm["brass"], 0.015)
			_lb(xf, Vector3(0.79, 2.76, 0.03), Vector3(ex + sx * 0.4, 1.39, -0.02), _pm["brushed"], 0.004)
		_lb(xf, Vector3(0.7, 0.18, 0.03), Vector3(ex, 3.15, -0.02), _pm["black"], 0.005)
		_lb(xf, Vector3(0.5, 0.06, 0.01), Vector3(ex, 3.15, -0.04), _pm["amber"], 0.0)
	_lb(xf, Vector3(0.16, 0.34, 0.025), Vector3(0.0, 1.2, -0.015), _pm["brass"], 0.006)
	for by in [1.12, 1.28]:
		_lc(xf, 0.025, 0.025, 0.02, Vector3(0.0, by, -0.03), _pm["amber"], 10, Vector3(PI * 0.5, 0.0, 0.0))
	for px in [-4.35, 4.35]:
		_lb(xf, Vector3(0.36, 5.0, 0.12), Vector3(px, 2.5, -0.06), _pm["marble"], 0.02)

# The city, far below and all around: a grid of towers in their own haze,
# windows lit and dark, a few on the horizon standing taller than this one, and
# the streets burning sodium-orange at the bottom of it all. Meshes only.
func _city_below() -> void:
	var ck = FortKit.new(self)
	ck.cell = 4000.0
	var facades: Array = []
	for k in 3:
		var t: Dictionary = Tex.facade(620 + k, 8, 8, [0.22, 0.3, 0.38][k], 256)
		var fm := StandardMaterial3D.new()
		Build.props(fm, {
			albedo_texture = t["albedo"], roughness = 0.25, metallic = 0.5, emission_enabled = true,
			emission_texture = t["emission"],
			emission = Color(0.0, 0.0, 0.0),   # added to the texture (the default operator), so black: only the lit windows glow
			emission_energy_multiplier = 2.4, uv1_triplanar = true, uv1_world_triplanar = true,
			uv1_scale = Vector3.ONE / float([26.0, 30.0, 22.0][k]),
			texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
		})
		facades.append(fm)
	var roof := _surf(Color(0.05, 0.05, 0.06), 0.8, 0.2, 0.1)
	var red := _pent_glow(Color(1.0, 0.08, 0.04), 4.0)
	var ground := -150.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 6606
	# this tower, under the floor plate
	ck.box(Vector3(98.0, 148.0, 68.0), Transform3D(Basis.IDENTITY, Vector3(0.0, -75.2, 0.0)), facades[0], false, 0.0, false)
	for gx in range(-8, 9):
		for gz in range(-8, 9):
			var cx := float(gx) * 60.0 + rng.randf_range(-8.0, 8.0)
			var cz := float(gz) * 60.0 + rng.randf_range(-8.0, 8.0)
			var dist := Vector2(cx, cz).length()
			if dist > 480.0 or (absf(cx) < 100.0 and absf(cz) < 85.0) or rng.randf() < 0.2:
				continue
			var w := rng.randf_range(16.0, 36.0)
			var d := rng.randf_range(16.0, 36.0)
			var top: float
			if dist < 220.0:
				top = rng.randf_range(-95.0, -12.0)
			else:
				top = rng.randf_range(-70.0, 10.0) + (rng.randf_range(20.0, 90.0) if rng.randf() < 0.25 else 0.0)
			var h := top - ground
			var fm: Material = facades[rng.randi() % 3]
			ck.box(Vector3(w, h, d), Transform3D(Basis.IDENTITY, Vector3(cx, ground + h * 0.5, cz)), fm, false, 0.0, false)
			ck.box(Vector3(w + 0.8, 1.2, d + 0.8), Transform3D(Basis.IDENTITY, Vector3(cx, top + 0.5, cz)), roof, false, 0.3, false)
			var crown := top
			if rng.randf() < 0.45:
				# a setback storey and plant room on the roof
				var sw := w * rng.randf_range(0.45, 0.7)
				var sd := d * rng.randf_range(0.45, 0.7)
				var sh := rng.randf_range(6.0, 16.0)
				ck.box(Vector3(sw, sh, sd), Transform3D(Basis.IDENTITY, Vector3(cx, top + sh * 0.5, cz)), fm, false, 0.0, false)
				ck.box(Vector3(sw + 0.6, 1.0, sd + 0.6), Transform3D(Basis.IDENTITY, Vector3(cx, top + sh + 0.4, cz)), roof, false, 0.3, false)
				crown = top + sh
			if top > -30.0 and rng.randf() < 0.6:
				var mh := rng.randf_range(8.0, 22.0)
				ck.cyl(0.6, 0.15, mh, Transform3D(Basis.IDENTITY, Vector3(cx, crown + mh * 0.5, cz)), roof, false, 6, false)
				ck.box(Vector3(1.2, 1.2, 1.2), Transform3D(Basis.IDENTITY, Vector3(cx, crown + mh + 0.4, cz)), red, false, 0.0, false)
			elif rng.randf() < 0.5:
				ck.box(Vector3(1.0, 1.0, 1.0), Transform3D(Basis.IDENTITY, Vector3(cx + w * 0.4, crown + 1.4, cz + d * 0.4)), red, false, 0.0, false)
	ck.commit(self)
	# the ground: wet black streets, and the street lights strung along them
	var gm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1100.0, 1100.0)
	pm.material = _surf(Color(0.02, 0.02, 0.025), 0.2, 0.3, 0.05)
	Build.props(gm, {
		mesh = pm, position = Vector3(0.0, ground, 0.0),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	add_child(gm)
	var dot := BoxMesh.new()
	dot.size = Vector3(1.6, 0.6, 1.6)
	dot.material = _pent_glow(Color(1.0, 0.58, 0.22), 3.5)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dot
	var pts: Array = []
	for line in range(-8, 8):
		var s := float(line) * 60.0 + 30.0
		var t := -480.0
		while t < 480.0:
			for p in [Vector3(s - 4.0, ground + 0.5, t), Vector3(s + 4.0, ground + 0.5, t + 9.0),
					Vector3(t, ground + 0.5, s - 4.0), Vector3(t + 9.0, ground + 0.5, s + 4.0)]:
				if Vector2(p.x, p.z).length() < 480.0:
					pts.append(p)
			t += 18.0
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pts[i]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

# A sheet of heavy rain just outside one glass wall.
func _rain_sheet(pos: Vector3, extents: Vector3, amount := 420, slant := 0.18, speed := Vector2(22.0, 30.0), alpha := 0.3) -> void:
	var mat := StandardMaterial3D.new()
	Build.props(mat, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.6, 0.7, 0.85, alpha), billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y,
	})
	var qm := QuadMesh.new()
	qm.size = Vector2(0.035, 0.55)
	qm.material = mat
	var p := CPUParticles3D.new()
	Build.props(p, {
		mesh = qm, amount = amount, lifetime = 0.5, local_coords = true,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = extents,
		direction = Vector3(slant, -1.0, slant * 0.33).normalized(), spread = 2.0, gravity = Vector3.ZERO,
		initial_velocity_min = speed.x, initial_velocity_max = speed.y, position = pos,
	})
	p.add_to_group("weather")   # (THE RAIN's downpour pauses the map's own weather)
	add_child(p)

func _spawn_penthouse_bots() -> void:
	if _boss_stage_setup(Vector3(0.0, 3.0, 0.0)):
		return
	# indoor garrison: no fliers under a 5 m ceiling. Riflemen hold each room,
	# runners flank through the corridor spine, sentries watch from the view rooms.
	_pool("rifle", [
		Vector3(-40, 1, 18), Vector3(-33, 1, 10),   # library
		Vector3(-10, 1, 18),                        # lounge
		Vector3(-9, 1, -9), Vector3(-20, 1, -10),   # dining
		Vector3(-33, 1, -9), Vector3(-43, 1, -20),  # kitchen
		Vector3(20, 1, 16), Vector3(10, 1, 15),     # study
		Vector3(33, 1, 16), Vector3(43, 1, 18),     # media
		Vector3(10, 1, -14), Vector3(13, 1, -8),    # bedroom
		Vector3(33, 1, -9), Vector3(43, 1, -20),    # ensuite
		Vector3(-23, 1, -29), Vector3(23, 1, -29),  # gallery
		Vector3(-29.0, 1, -7.0), Vector3(7.6, 1, -23.6), Vector3(46.5, 1, 22.6),   # the pantry, the dressing room, the bar
	])
	_pool("runner", [
		Vector3(0, 1, -10), Vector3(0, 1, 20),      # N–S corridor
		Vector3(-15, 1, 0), Vector3(15, 1, 0), Vector3(35, 1, 0), Vector3(-35, 1, 0),   # E–W corridor
		Vector3(0, 1, -30),                          # gallery
	])
	_pool("brute", [
		Vector3(-18, 1, 10), Vector3(-14, 1, -20), Vector3(38, 1, 20), Vector3(16, 1, -24),
	])
	# sentries hold the four glass-corner view rooms, watching down the long lanes
	_pool("sentry", [
		Vector3(-46, 1, 20), Vector3(46, 1, 20), Vector3(-46, 1, -24), Vector3(46, 1, -24),
	])
	_pool("warden", [Vector3(-14.0, 1.0, 6.0), Vector3(15.0, 1.0, 20.0)])
	# signallers hold the deep interior rooms (no fliers under the low ceiling)
	_pool("artillery", [Vector3(-44, 1, 14), Vector3(44, 1, -16)])
	_pool("signaller", [Vector3(12, 1, -24), Vector3(40, 1, 14)])
	# the field: open floor across the whole map, from its navmesh (scratchpad spawnfield.gd),
	# for the infantry to spread over and any kind to spill onto
	_pool("field", [
		Vector3(-22.5, 1.5, 30.1), Vector3(27.2, 1.6, 33.4), Vector3(42.4, 1.7, 34.2), Vector3(-0.1, 1.5, 4.7),
	])
	_muster()

# ============================== MAP DETAIL KIT ================================
# Collisionless dressing that breaks up the raw box geometry — bevelled copings,
# talus scree, organic rock, greebles, trim. Meshes only, so the nav baker
# (which parses colliders) and every spawn/sightline are completely untouched.
func _deco(size: Vector3, pos: Vector3, mat: StandardMaterial3D, rot_deg := Vector3.ZERO) -> void:
	_box_at(size, _euler_xf(rot_deg, pos), mat, false, false)   # detail trim casts no shadow (base cost cut)

func _deco_cyl(r: float, h: float, pos: Vector3, mat: StandardMaterial3D, rot_deg := Vector3.ZERO) -> void:
	_cyl_at(r, r, h, _euler_xf(rot_deg, pos), mat, false, 12, false)

# An organic boulder from several overlapping, rotated, jittered chunks. Purely
# decorative — sits on/against solid cover or fills backdrop, softening the boxes.
func _rock_cluster(pos: Vector3, s: float, mat: StandardMaterial3D) -> void:
	var chunks := 4 + int(absf(pos.x) + absf(pos.z)) % 3
	for i in chunks:
		var a := TAU * float(i) / float(chunks) + pos.x * 0.13
		var cs := s * _rng.randf_range(0.5, 1.0)
		var off := Vector3(cos(a), 0.0, sin(a)) * s * _rng.randf_range(0.1, 0.5)
		_deco(Vector3(cs, cs * _rng.randf_range(0.7, 1.15), cs * _rng.randf_range(0.8, 1.1)),
			pos + off + Vector3(0.0, cs * 0.35, 0.0), mat,
			Vector3(_rng.randf_range(-14, 14), _rng.randf_range(0, 360), _rng.randf_range(-14, 14)))

# ============================ LEVEL 8: THE SHORELINE ==========================
# A golden-hour beach assault. You wade in at the surf line and have to push UP:
# across the open sand, up the gullies onto the dune bench where the gun pits
# are, then up again, by the gullies or the timber stair, onto the bluff where
# the battery and the lighthouse stand and the garrison's back line holds.
# Marksmen work the cliff paths along both headlands. The cover is what the sea
# has left: a wreck, a jetty, sea stacks, rock, driftwood. Behind you the reef;
# there's nowhere to go but up. The ground is one sculpted height field
# (shorekit.gd), and everything here is placed on it.
var _sm := {}                   # the shoreline's materials

func _build_beach_level() -> void:
	_setup_input()
	_build_materials()
	_beach_materials()
	_build_beach_env()
	_new_navregion(AABB(Vector3(-72.0, -4.0, -36.0), Vector3(144.0, 22.0, 110.0)))
	_fk = FortKit.new(_navregion)
	_beach_terrain()
	_beach_rocks()
	_beach_structures()
	_fk.commit(self)
	_fk = null
	_beach_dressing()
	# the rocks and the sculpted ground cut the walkable area into a great many
	# small polygons; merge their edges at a finer scale (see the penthouse)
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(get_world_3d().navigation_map, 0.001)
	_bake_nav()
	_spawn_player(_on_shore(0.0, -12.0, 1.0), PI)   # wading in at the surf, facing up the beach
	_spawn_beach_bots()
	_build_hud()
	_start_music()
	var amb := AudioStreamPlayer.new()              # the surf, and the gulls
	amb.stream = Sfx._stream("surf")
	amb.volume_db = -12.0
	add_child(amb)
	amb.play()

# A point on the ground (plus `lift`).
func _on_shore(x: float, z: float, lift := 0.0) -> Vector3:
	return Vector3(x, ShoreKit.h(x, z) + lift, z)

func _beach_materials() -> void:
	var sand_t := Tex.sand(801, Color(0.86, 0.75, 0.56))
	var rock_t := Tex.strata(802, Color(0.5, 0.46, 0.4), Color(0.64, 0.58, 0.5))
	var grass_t := Tex.turf(803, Color(0.44, 0.47, 0.23), Color(0.74, 0.65, 0.47), 0.72)
	var rock_lo := _tex_surf(rock_t, 1.0, 0.0, 1.4)
	rock_lo.uv1_scale = Vector3(0.26, 0.3, 0.26)
	rock_lo.albedo_color = Color(1.06, 0.98, 0.9)
	var rock_hi := _tex_surf(rock_t, 1.0, 0.0, 1.4)
	rock_hi.uv1_scale = Vector3(0.26, 0.3, 0.26)
	rock_hi.albedo_color = Color(0.95, 0.94, 0.93)
	var sand := _tex_surf(sand_t, 0.24, 0.0, 0.9)
	var bx := Tex.boards(804, Color(0.56, 0.51, 0.44), true)
	var bz := Tex.boards(805, Color(0.56, 0.51, 0.44), false)
	var deck_x := _tex_surf(bx, 0.7, 0.0, 0.9)
	var deck_z := _tex_surf(bz, 0.7, 0.0, 0.9)
	var wreck := _tex_surf(bz, 0.8, 0.0, 1.0)
	wreck.albedo_color = Color(0.62, 0.52, 0.42)
	wreck.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wreck2 := _tex_surf(bx, 0.8, 0.0, 1.0)
	wreck2.albedo_color = Color(0.5, 0.42, 0.34)
	var pile := _tex_surf(Tex.bark(806, Color(0.25, 0.21, 0.17), 7), 0.7, 0.0, 1.1)
	var concrete := _tex_surf(Tex.mossy(807, Color(0.6, 0.59, 0.55), Color(0.52, 0.5, 0.44)), 0.3, 0.0, 1.0)
	var plaster := _tex_surf(Tex.stipple(808, 0.8), 0.45, 0.0, 0.8)
	plaster.albedo_color = Color(0.97, 0.95, 0.9)
	var red := _tex_surf(Tex.stipple(809, 0.8), 0.45, 0.0, 0.8)
	red.albedo_color = Color(0.68, 0.17, 0.12)
	var trunk := _tex_surf(Tex.bark(810, Color(0.46, 0.4, 0.32), 16), 0.9, 0.0, 1.2)
	var frond := StandardMaterial3D.new()
	frond.albedo_texture = Tex.frond(811)
	Build.props(frond, {
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, alpha_scissor_threshold = 0.4,
		roughness = 0.8, vertex_color_use_as_albedo = true,
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, backlight_enabled = true,
		backlight = Color(0.3, 0.34, 0.12),
	})
	var marram := StandardMaterial3D.new()
	Build.props(marram, {
		albedo_texture = Tex.blades(812, Color(0.38, 0.43, 0.21), Color(0.84, 0.78, 0.52)),
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, alpha_scissor_threshold = 0.45,
		roughness = 0.95, texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
		backlight_enabled = true, backlight = Color(0.32, 0.3, 0.16),
	})
	var sandbag := _tex_surf(Tex.cloth(813), 1.1, 0.0, 0.8)
	sandbag.albedo_color = Color(0.66, 0.58, 0.42)
	_sm = {"ground": ShoreKit.ground_material(sand_t, rock_t, grass_t), "rock_lo": rock_lo, "rock_hi": rock_hi,
		"sand": sand, "deck_x": deck_x, "deck_z": deck_z, "wreck": wreck, "wreck2": wreck2, "pile": pile,
		"concrete": concrete, "plaster": plaster, "red": red, "trunk": trunk, "frond": frond, "marram": marram,
		"sandbag": sandbag, "iron": _surf(Color(0.1, 0.1, 0.1), 0.5, 0.7, 0.3),
		"rust": _surf(Color(0.33, 0.2, 0.13), 0.85, 0.4, 0.4), "rope": _surf(Color(0.5, 0.43, 0.3), 0.95, 0.0, 0.3),
		"lamp": _pent_glow(Color(1.0, 0.82, 0.52), 4.0), "dark": _surf(Color(0.06, 0.05, 0.05), 0.8, 0.0, 0.3)}

# Golden hour over the sea: the sun low off the water on the left, a warm sky
# with cloud lit from beneath, a sea haze, and soft contact shadow in the rock.
func _build_beach_env() -> void:
	var sun := DirectionalLight3D.new()
	Build.props(sun, {
		rotation = Vector3(deg_to_rad(-18.0), deg_to_rad(-125.0), 0.0), light_color = Color(1.0, 0.8, 0.54),
		light_energy = 1.35, shadow_enabled = true, directional_shadow_max_distance = 200.0, light_angular_distance = 1.0,
	})
	add_child(sun)
	var sky_mat := FortKit.sky_material()
	sky_mat.set_shader_parameter("zenith", Color(0.25, 0.39, 0.63))
	sky_mat.set_shader_parameter("horizon", Color(0.98, 0.74, 0.5))
	sky_mat.set_shader_parameter("glow", Color(1.0, 0.64, 0.32))
	sky_mat.set_shader_parameter("ground", Color(0.24, 0.32, 0.38))
	sky_mat.set_shader_parameter("cloud_lit", Color(1.0, 0.8, 0.6))
	sky_mat.set_shader_parameter("cloud_dark", Color(0.52, 0.47, 0.55))
	sky_mat.set_shader_parameter("coverage", 0.56)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky, ambient_light_source = Environment.AMBIENT_SOURCE_SKY,
		ambient_light_energy = 0.8, reflected_light_source = Environment.REFLECTION_SOURCE_SKY,
		tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.02, ssao_enabled = true,
		ssao_radius = 1.2, ssao_intensity = 1.3, glow_enabled = true, glow_intensity = 0.6, glow_bloom = 0.06,
		glow_hdr_threshold = 1.2, fog_enabled = true, fog_density = 0.0018,
		fog_light_color = Color(0.96, 0.76, 0.56),   # warm sea haze
		fog_sun_scatter = 0.35, fog_aerial_perspective = 0.35, adjustment_enabled = true,
		adjustment_saturation = 1.06, adjustment_contrast = 1.04,
	})
	_add_env(env)

# The ground (one mesh, one collider), the sea over it and the reef line at your
# back.
func _beach_terrain() -> void:
	var t: Array = ShoreKit.terrain()
	var mi := MeshInstance3D.new()
	mi.mesh = t[0]
	mi.material_override = _sm["ground"]
	add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = t[1]
	_fk.body.add_child(cs)
	# the sea: a finely cut sheet over the shallows (it swells and laps the
	# shelf), a plain one out to the haze
	var sea := ShoreKit.sea_material()
	var near := PlaneMesh.new()
	Build.props(near, {size = Vector2(240.0, 60.0), subdivide_width = 96, subdivide_depth = 60, material = sea})
	var nm := MeshInstance3D.new()
	Build.props(nm, {
		mesh = near, position = Vector3(0.0, ShoreKit.SEA, -46.0),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	add_child(nm)
	var far := PlaneMesh.new()
	far.size = Vector2(1000.0, 440.0)
	far.material = sea
	var fm := MeshInstance3D.new()
	Build.props(fm, {
		mesh = far, position = Vector3(0.0, ShoreKit.SEA, -296.0),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	add_child(fm)
	# the reef: you can wade out as far as it and no further
	_fk.collide_box(Vector3(150.0, 16.0, 2.0), Transform3D(Basis.IDENTITY, Vector3(0.0, 6.0, -36.0)))

# One sea rock, merged into the batch; solid if `collide`.
func _beach_crag(pos: Vector3, size: Vector3, rng: RandomNumberGenerator, collide: bool) -> void:
	var sd := rng.randi()
	var mesh := ShoreKit.crag(sd, size)
	var b := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.1, 0.1))
	var xf := Transform3D(b, pos)
	_fk.arrays(mesh.surface_get_arrays(0), xf, _sm["rock_hi"] if pos.y > 9.0 else _sm["rock_lo"], true)
	if collide:
		var cs := CollisionShape3D.new()
		# a coarse copy of the rock for its hull (the drawn rock's own two hundred
		# points made every body moving against one test hundreds of faces, and
		# simplifying them instead cost ~50 ms a rock to load)
		cs.shape = ShoreKit.crag_hull(sd, size)
		cs.transform = xf
		_fk.body.add_child(cs)

# The rock: outcrops along both scarps (their tops the lip you fight from),
# the headland cliffs and the walls, the sea stacks, the boulders on the sand
# and the reef breaking the surface offshore.
func _beach_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	var x := -62.0
	while x < 62.0:
		var xx := x + rng.randf_range(-0.8, 0.8)
		if ShoreKit.gully(xx, ShoreKit.GULLY1) < 0.15:
			var z := ShoreKit.edge1(xx) + rng.randf_range(-1.0, 0.5)
			var sz := Vector3(rng.randf_range(2.4, 4.2), rng.randf_range(1.8, 3.2), rng.randf_range(2.0, 3.2))
			_beach_crag(_on_shore(xx, z, -sz.y * 0.3), sz, rng, true)
		x += rng.randf_range(2.6, 4.2)
	x = -64.0
	while x < 64.0:
		var xx := x + rng.randf_range(-0.8, 0.8)
		if ShoreKit.gully(xx, ShoreKit.GULLY2) < 0.15:
			var z := ShoreKit.edge2(xx) + rng.randf_range(-1.2, 0.6)
			var sz := Vector3(rng.randf_range(3.0, 5.2), rng.randf_range(3.0, 5.5), rng.randf_range(2.6, 4.0))
			_beach_crag(_on_shore(xx, z, -sz.y * 0.3), sz, rng, true)
		x += rng.randf_range(2.4, 3.8)
	for sx: float in [-1.0, 1.0]:
		# the headland path's inner cliff, rock piled at its foot
		var z := -12.0
		while z < 28.0:
			var sz := Vector3(rng.randf_range(3.0, 4.4), rng.randf_range(3.0, 5.5), rng.randf_range(3.0, 4.6))
			_beach_crag(_on_shore(sx * 57.0, z, -0.6), sz, rng, true)
			var ledge := ShoreKit.T1 + maxf(0.0, 30.0 - z) * 0.16
			_beach_crag(Vector3(sx * 59.0, ledge * 0.55, z + 1.8), sz * Vector3(0.8, 0.8, 0.9), rng, true)
			z += rng.randf_range(3.0, 4.5)
		# the walls: great masses of it standing out of them, buttress over
		# buttress, broken off at the top
		z = -42.0
		while z < 68.0:
			var top := ShoreKit.h(sx * 70.0, z)
			var sz := Vector3(rng.randf_range(5.0, 8.0), rng.randf_range(7.0, 12.0), rng.randf_range(6.0, 10.0))
			_beach_crag(Vector3(sx * rng.randf_range(67.5, 69.0), top * 0.3, z), sz, rng, true)
			_beach_crag(Vector3(sx * rng.randf_range(68.5, 70.0), top * 0.68, z + rng.randf_range(1.0, 3.0)), sz * Vector3(0.85, 0.8, 0.9), rng, true)
			if rng.randf() < 0.5:
				_beach_crag(Vector3(sx * 71.0, top - 1.0, z + 2.0), Vector3(sz.x, sz.y * 0.45, sz.z), rng, false)
			z += rng.randf_range(4.0, 6.0)
	x = -66.0
	while x < 66.0:
		var top := ShoreKit.h(x, 76.0)
		var sz := Vector3(rng.randf_range(7.0, 11.0), rng.randf_range(9.0, 14.0), rng.randf_range(5.0, 8.0))
		_beach_crag(Vector3(x, 13.0, rng.randf_range(70.5, 72.0)), sz, rng, true)
		_beach_crag(Vector3(x + rng.randf_range(1.0, 3.0), lerpf(13.0, top, 0.6), rng.randf_range(72.5, 74.0)), sz * Vector3(0.9, 0.8, 0.9), rng, false)
		if rng.randf() < 0.5:
			_beach_crag(Vector3(x + 3.0, top - 1.0, 77.0), Vector3(sz.x, sz.y * 0.4, sz.z), rng, false)
		x += rng.randf_range(4.5, 6.5)
	# a lip of rock round each lookout's seaward end: the marksmen's cover
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			var p := Vector2(sx * (60.6 + float(k) * 1.8), -10.4 + float(k % 2) * 0.3)
			_beach_crag(_on_shore(p.x, p.y, 0.5), Vector3(2.5, 2.8, 2.0), rng, true)
			_beach_crag(_on_shore(p.x + sx * 0.9, -11.6, 0.3), Vector3(2.4, 2.6, 2.0), rng, true)
	# sea stacks, standing in the surf and the sand
	for st: Vector2 in [Vector2(-48, -8), Vector2(12, -10), Vector2(48, -22), Vector2(-8, 2)]:
		# a broken column: blocks stacked off-true, narrowing, a fallen one at the foot
		var w := rng.randf_range(3.4, 4.6)
		var y := ShoreKit.h(st.x, st.y) - 0.8
		var off := Vector2.ZERO
		for k in rng.randi_range(2, 3):
			var bh := rng.randf_range(3.2, 4.6)
			var sz := Vector3(w, bh, w * rng.randf_range(0.8, 1.0))
			_beach_crag(Vector3(st.x + off.x, y + bh * 0.3, st.y + off.y), sz, rng, true)
			y += bh * 0.72
			w *= rng.randf_range(0.7, 0.85)
			off += Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
		_beach_crag(_on_shore(st.x + 2.2, st.y - 1.4, 0.2), Vector3(2.2, 1.6, 1.8), rng, true)
	# boulders on the sand, waist-high cover
	for c: Vector2 in [Vector2(-14, 24), Vector2(16, 20), Vector2(-40, 16), Vector2(44, 26), Vector2(6, 30), Vector2(-28, 26), Vector2(26, -4)]:
		var sz := Vector3(rng.randf_range(2.6, 3.4), rng.randf_range(2.0, 2.6), rng.randf_range(2.2, 3.0))
		_beach_crag(_on_shore(c.x, c.y, 0.4), sz, rng, true)       # (a crag's top is cut at ~0.38 of its height)
	# the reef, breaking the surface beyond the shallows, and the headland ends
	x = -76.0
	while x < 76.0:
		var n := rng.randi_range(1, 3)
		var rz := rng.randf_range(-46.0, -37.0)
		for k in n:
			var sz := Vector3(rng.randf_range(2.5, 7.0), rng.randf_range(1.8, 3.8), rng.randf_range(2.5, 5.0))
			_beach_crag(Vector3(x + rng.randf_range(-2.5, 2.5), ShoreKit.SEA - sz.y * 0.5 + rng.randf_range(0.2, 1.1), rz + rng.randf_range(-2.5, 2.5)), sz, rng, false)
		x += rng.randf_range(4.0, 12.0)
	for e: Vector3 in [Vector3(-64, -2, -49), Vector3(-70, -2, -55), Vector3(66, -2, -50), Vector3(60, -2, -57)]:
		_beach_crag(e, Vector3(rng.randf_range(6.0, 9.0), rng.randf_range(9.0, 16.0), rng.randf_range(6.0, 9.0)), rng, false)

# The set pieces: the stair up the bluff, the gun pits on the bench, the
# battery and the lighthouse on the bluff, the jetty, the wreck, the palms.
func _beach_structures() -> void:
	_beach_stair()
	for px: float in [-34.0, 34.0]:
		_beach_pillbox(px)
	_beach_battery(Vector3(16.0, 13.3, 60.0))
	_beach_lighthouse(Vector3(-48.0, 13.3, 62.0))
	_beach_jetty()
	_beach_wreck()
	var palms: Array = []
	for k in 4:
		palms.append(ShoreKit.palm(8300 + k, 8.0 + float(k) * 0.9, _sm["trunk"], _sm["frond"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8390
	for p: Vector2 in [Vector2(-52, 39), Vector2(-20, 42), Vector2(24, 43), Vector2(55, 40), Vector2(-60, 22), Vector2(60, 24),
			Vector2(-6, 36), Vector2(40, 62), Vector2(-30, 65), Vector2(-4, 66), Vector2(-62, 50), Vector2(58, 58),
			Vector2(-44, 30), Vector2(30, 30)]:
		var at := _on_shore(p.x, p.y, -0.3)
		var m := MeshInstance3D.new()
		m.mesh = palms[rng.randi() % palms.size()]
		m.transform = Transform3D(Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.8, 0.8)), at)
		add_child(m)
		_fk.collide_cyl(0.35, 3.0, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 1.5, 0.0)))

# Timber treads bedded up the stair gully in the bluff, each one riser above
# the sand where it starts, a post every few with a rope run between.
func _beach_stair() -> void:
	var z := ShoreKit.edge2(0.0) - 8.5
	var zend := ShoreKit.edge2(0.0) + 8.5
	var y := ShoreKit.h(0.0, z)
	var top_y := ShoreKit.h(0.0, zend)
	var posts: Array = []
	var k := 0
	while y < top_y - 0.1 and z < zend:
		var rise := minf(0.42, top_y - y)
		var z2 := z
		while z2 < zend + 2.0 and ShoreKit.h(0.0, z2) < y + rise:
			z2 += 0.05
		if z2 - z < 2.2:
			var c := Vector3(0.0, y + rise - 0.36, (z + z2) * 0.5)
			_fk.box(Vector3(2.6, 0.72, z2 - z + 0.03), Transform3D(Basis.IDENTITY, c), _sm["deck_x"], true, 0.04)
			if k % 3 == 0:
				posts.append(Vector3(0.0, y + rise, z2 - 0.15))
			k += 1
		z = z2
		y += rise
	for side: float in [-1.45, 1.45]:
		var prev := Vector3.ZERO
		for i in posts.size():
			var p: Vector3 = posts[i] + Vector3(side, 0.0, 0.0)
			_fk.cyl(0.08, 0.07, 1.2, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.4, 0.0)), _sm["pile"], false, 8)
			if i > 0:
				var a := prev + Vector3(0.0, 0.92, 0.0)
				var b := p + Vector3(0.0, 0.92, 0.0)
				_fk.box(Vector3(0.05, 0.05, a.distance_to(b)), Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5), _sm["rope"], false, 0.0, false)
			prev = p

# A three-sided concrete gun pit on the bench, its slit to the beach, sandbags
# banked at its front corners, its back corners open (2026-11-17: closed, the
# riflemen in it never left it, and stood there all wave unless you came into
# their sight; a doorway in the middle of its back let them out onto the narrow
# strip under the bluff, where the tall men pinned themselves on the corner).
func _beach_pillbox(px: float) -> void:
	var gy := 6.3
	var cm: Material = _sm["concrete"]
	_fk.box(Vector3(6.4, 3.2, 0.8), Transform3D(Basis.IDENTITY, Vector3(px, gy + 1.5, 43.2)), cm)
	_fk.box(Vector3(0.8, 3.2, 3.6), Transform3D(Basis.IDENTITY, Vector3(px - 3.6, gy + 1.5, 38.8)), cm)   # (2.2 m short of the back: the way out)
	_fk.box(Vector3(0.8, 3.2, 3.6), Transform3D(Basis.IDENTITY, Vector3(px + 3.6, gy + 1.5, 38.8)), cm)
	_fk.box(Vector3(8.8, 0.6, 7.0), Transform3D(Basis.IDENTITY, Vector3(px, gy + 3.3, 40.3)), cm)
	_fk.box(Vector3(8.0, 1.0, 0.7), Transform3D(Basis.IDENTITY, Vector3(px, gy + 0.5, 37.2)), cm)
	for sx: float in [-1.0, 1.0]:
		var base := Vector3(px + sx * 5.0, gy - 0.1, 37.6)
		for row in 3:
			for i in 4 - row:
				var p := base + Vector3(0.0, 0.16 + float(row) * 0.3, float(i) * 0.72 + float(row) * 0.36)
				_fk.box(Vector3(0.72, 0.32, 0.5), Transform3D(Basis(Vector3.UP, PI * 0.5 + (float(i % 2) - 0.5) * 0.15), p), _sm["sandbag"], false, 0.13)
		_fk.collide_box(Vector3(0.8, 0.9, 2.9), Transform3D(Basis.IDENTITY, base + Vector3(0.0, 0.45, 1.1)))

# The coastal battery: a ring of concrete round a gun pit, open at the back,
# the gun on its turntable behind a shield, trained out to sea.
func _beach_battery(c: Vector3) -> void:
	var cm: Material = _sm["concrete"]
	for k in 15:
		var a := PI * 0.5 + TAU * (float(k) + 1.0) / 16.0
		var p := c + Vector3(cos(a), 0.0, sin(a)) * 5.4 + Vector3(0.0, 0.55, 0.0)
		_fk.box(Vector3(2.3, 1.3, 0.9), Transform3D(Basis(Vector3.UP, -a - PI * 0.5), p), cm)
	var iron: Material = _sm["iron"]
	_fk.cyl(1.9, 1.7, 0.5, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.25, 0.0)), cm, true, 20)
	var gb := Basis(Vector3.UP, 0.25)
	_fk.box(Vector3(3.0, 1.8, 0.25), Transform3D(gb, c + gb * Vector3(0.0, 1.4, -0.9)), iron)
	_fk.box(Vector3(1.2, 1.0, 2.4), Transform3D(gb, c + gb * Vector3(0.0, 1.0, 0.3)), iron)
	var bdir := Vector3(0.0, 0.12, -0.99).normalized()
	_fk.cyl(0.26, 0.18, 7.5, Transform3D(gb * Basis(Vector3.RIGHT, -PI * 0.5 + 0.12), c + gb * (Vector3(0.0, 1.45, 0.2) + bdir * 3.75)), iron, false, 14)
	# shell crates stacked in the gap at the back
	for i in 3:
		_fk.box(Vector3(1.0, 0.6, 0.7), Transform3D(Basis(Vector3.UP, float(i) * 0.3), c + Vector3(-1.2 + float(i) * 1.2, 0.3, 4.2)), _sm["deck_z"])

# The lighthouse on the bluff: white, banded red, its lamp lit.
func _beach_lighthouse(b: Vector3) -> void:
	_fk.cyl(3.7, 3.5, 1.2, Transform3D(Basis.IDENTITY, b + Vector3(0.0, 0.4, 0.0)), _sm["concrete"], true, 10)
	var y := 1.0
	for band: Array in [[6.5, 2.8, 2.45, "plaster"], [3.0, 2.45, 2.3, "red"], [6.5, 2.3, 2.0, "plaster"]]:
		var hh: float = band[0]
		_fk.cyl(float(band[1]), float(band[2]), hh, Transform3D(Basis.IDENTITY, b + Vector3(0.0, y + hh * 0.5, 0.0)), _sm[band[3]], true, 24)
		y += hh
	_fk.cyl(2.9, 2.9, 0.3, Transform3D(Basis.IDENTITY, b + Vector3(0.0, y + 0.15, 0.0)), _sm["iron"], false, 24)
	for k in 16:
		var a := TAU * float(k) / 16.0
		_fk.cyl(0.04, 0.04, 1.0, Transform3D(Basis.IDENTITY, b + Vector3(cos(a) * 2.75, y + 0.8, sin(a) * 2.75)), _sm["iron"], false, 6, false)
		_fk.box(Vector3(1.1, 0.06, 0.06), Transform3D(Basis(Vector3.UP, -a - PI * 0.5), b + Vector3(cos(a + PI / 16.0) * 2.72, y + 1.28, sin(a + PI / 16.0) * 2.72)), _sm["iron"], false, 0.0, false)
	_fk.cyl(1.5, 1.5, 2.0, Transform3D(Basis.IDENTITY, b + Vector3(0.0, y + 1.3, 0.0)), _sm["lamp"], false, 16, false)
	for k in 8:
		var a := TAU * float(k) / 8.0
		_fk.box(Vector3(0.08, 2.0, 0.08), Transform3D(Basis.IDENTITY, b + Vector3(cos(a) * 1.52, y + 1.3, sin(a) * 1.52)), _sm["iron"], false, 0.0, false)
	_fk.cyl(1.75, 0.15, 1.3, Transform3D(Basis.IDENTITY, b + Vector3(0.0, y + 2.95, 0.0)), _sm["iron"], false, 16)
	_fk.box(Vector3(1.2, 2.2, 0.3), Transform3D(Basis.IDENTITY, b + Vector3(0.0, 2.1, -2.72)), _sm["dark"], false)
	for wy: float in [5.0, 9.6, 13.4]:
		_fk.box(Vector3(0.5, 0.8, 0.3), Transform3D(Basis.IDENTITY, b + Vector3(0.0, wy, -2.6 + (wy - 5.0) * 0.06)), _sm["dark"], false, 0.0, false)
	_omni(b + Vector3(0.0, y + 1.3, 0.0), Color(1.0, 0.8, 0.5), 22.0, 2.2)

# The jetty, out over the surf from the sand: a plank deck on bents of piles,
# braced, with a rail down the seaward side, gap-toothed.
func _beach_jetty() -> void:
	var zend := -31.0
	while zend < 30.0 and ShoreKit.h(34.0, zend + 1.0) < 1.15:
		zend += 1.0
	var len := zend + 31.0
	var cz := (zend - 31.0) * 0.5
	# the deck: one walking surface, laid as planks with daylight between them
	# on two stringers
	_fk.collide_box(Vector3(6.0, 0.3, len), Transform3D(Basis.IDENTITY, Vector3(34.0, 1.4, cz)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3434
	var pz := -31.0 + 0.16
	while pz < zend - 0.1:
		if rng.randf() > 0.03:
			var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.025, 0.025)), Vector3(34.0 + rng.randf_range(-0.12, 0.12), 1.5 + rng.randf_range(-0.012, 0.012), pz))
			_fk.box(Vector3(6.0 + rng.randf_range(-0.25, 0.15), 0.09, 0.27), xf, _sm["deck_x"], false, 0.02)
		pz += 0.32
	for sx: float in [32.2, 35.8]:
		_fk.box(Vector3(0.24, 0.3, len), Transform3D(Basis.IDENTITY, Vector3(sx, 1.3, cz)), _sm["deck_z"], false, 0.04, false)
	var z := -30.0
	while z < zend - 1.0:
		for px: float in [31.2, 36.8]:
			_fk.cyl(0.26, 0.24, 3.6, Transform3D(Basis.IDENTITY, Vector3(px, -0.4, z)), _sm["pile"], true, 10)
		_fk.box(Vector3(6.6, 0.28, 0.3), Transform3D(Basis.IDENTITY, Vector3(34.0, 1.1, z)), _sm["deck_z"], false, 0.04, false)
		_fk.box(Vector3(6.4, 0.12, 0.12), Transform3D(Basis(Vector3(0.0, 0.0, 1.0), 0.38 if posmod(int(z), 8) == 2 else -0.38), Vector3(34.0, 0.0, z)), _sm["deck_z"], false, 0.0, false)
		if posmod(int(z), 12) != 6:
			_fk.cyl(0.09, 0.09, 1.1, Transform3D(Basis.IDENTITY, Vector3(36.8, 2.1, z)), _sm["pile"], false, 8)
			_fk.box(Vector3(0.14, 0.14, 4.2), Transform3D(Basis.IDENTITY, Vector3(36.8, 2.6, z + 2.0)), _sm["deck_z"], true, 0.03)
		z += 4.0

# The wreck: a wooden hull driven up the beach and half sanded in, listing to
# port, stove in forward on that side, the mast snapped and leaning; the sand
# fills it to the beams, and the stern deck still stands.
func _beach_wreck() -> void:
	var wb := Basis(Vector3.UP, 0.32) * Basis(Vector3(0.0, 0.0, 1.0), -0.2)
	var wc := _on_shore(-26.0, 8.0, -1.1)
	var hull := MeshInstance3D.new()
	var hm := ShoreKit.hull(4141, 22.0, 7.6, 3.8, _sm["wreck"], _sm["wreck2"])
	hull.mesh = hm
	hull.transform = Transform3D(wb, wc)
	add_child(hull)
	# What stops you is what you can see. (A box standing out past the narrowing
	# stern, tilted with the list, made an invisible ramp up off the sand beside
	# the stern.) In six lengths: the sand that fills the hull to the beams,
	# solid, exactly as wide as the hull where it comes out of the beach and
	# straight-sided, so nothing slopes up off the sand; and over it, along each
	# side at the gunwale's width, a wall to the gunwale's height (none where the
	# port side is stove in, so the breach stays open). Boxes, not the planking
	# itself: as a mesh, the hull's thousands of thin planks and frames cost every
	# bot that brushed the wreck up to 20 ms a step.
	for k in 6:
		var z0 := -9.6 + float(k) * 3.2
		var ta := z0 / 11.0
		var tb := (z0 + 3.2) / 11.0
		var w := 2.0 * minf(ShoreKit._hull_pt(ta, 0.5, 1, 22.0, 7.6, 3.8).x, ShoreKit._hull_pt(tb, 0.5, 1, 22.0, 7.6, 3.8).x)
		_fk.collide_box(Vector3(w, 2.9, 3.2), Transform3D(wb, wc + wb * Vector3(0.0, 1.55, z0 + 1.6)))
		var gw := minf(ShoreKit._hull_pt(ta, 1.0, 1, 22.0, 7.6, 3.8).x, ShoreKit._hull_pt(tb, 1.0, 1, 22.0, 7.6, 3.8).x)
		var gh := minf(ShoreKit._hull_pt(ta, 1.0, 1, 22.0, 7.6, 3.8).y, ShoreKit._hull_pt(tb, 1.0, 1, 22.0, 7.6, 3.8).y)
		for sx: float in [1.0, -1.0]:
			if sx < 0.0 and k >= 3:
				continue
			_fk.collide_box(Vector3(0.25, gh - 1.5, 3.2), Transform3D(wb, wc + wb * Vector3(sx * (gw - 0.14), (gh + 1.5) * 0.5, z0 + 1.6)))

	_fk.box(Vector3(5.4, 0.3, 15.0), Transform3D(wb, wc + wb * Vector3(0.0, 2.88, 1.0)), _sm["sand"], false, 0.0, false)
	# a gangplank down off the breach to the sand (2026-11-17: the deck was an
	# island of the navmesh, 3.7 m over the beach on that side; men crowded onto
	# it with the rifleman posted there stood on it all wave): a hatch cover on
	# two stringers, its foot bedded in the sand
	var bz := 4.8
	var gwb: float = ShoreKit._hull_pt(bz / 11.0, 1.0, 1, 22.0, 7.6, 3.8).x
	var ptop := wc + wb * Vector3(-gwb + 0.6, 3.03, bz)
	var pout := wb * Vector3(-1.0, 0.0, 0.0)
	pout.y = 0.0
	pout = pout.normalized()
	var pf := ptop + pout * 7.0
	var pfoot := _on_shore(pf.x, pf.z, -0.2)
	var plen := ptop.distance_to(pfoot)
	var pb := Basis.looking_at(pfoot - ptop, Vector3.UP)
	var pmid := (ptop + pfoot) * 0.5 - pb.y * 0.13
	_fk.box(Vector3(2.2, 0.26, plen + 0.6), Transform3D(pb, pmid), _sm["wreck2"], true, 0.04)
	for sx: float in [-0.95, 0.95]:
		_fk.box(Vector3(0.16, 0.22, plen + 0.4), Transform3D(pb, pmid + pb.x * sx - pb.y * 0.22), _sm["wreck"], false, 0.03)
	# the stern deck, in two lengths narrowing with the hull
	_fk.box(Vector3(6.2, 0.25, 3.6), Transform3D(wb, wc + wb * Vector3(0.0, 3.55, -4.9)), _sm["wreck2"], true, 0.04)
	_fk.box(Vector3(4.6, 0.25, 2.6), Transform3D(wb, wc + wb * Vector3(0.0, 3.55, -8.0)), _sm["wreck2"], true, 0.04)
	# and a step down off its front onto the hold (0.65 m: two risers the garrison takes)
	_fk.box(Vector3(2.4, 0.33, 1.0), Transform3D(wb, wc + wb * Vector3(0.0, 3.195, -2.6)), _sm["wreck2"], true, 0.04)   # (narrow: 4.4 wide it hung out over the beach beside the hold, 2 m up)
	_fk.cyl(0.3, 0.22, 13.0, Transform3D(wb * Basis(Vector3(0.0, 0.0, 1.0), 0.55), wc + wb * Vector3(-3.4, 8.0, 1.5)), _sm["wreck2"], false, 10)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4142
	for i in 9:
		var p := _on_shore(-26.0 + rng.randf_range(-9.0, 9.0), 8.0 + rng.randf_range(-12.0, 12.0), 0.04)
		_fk.box(Vector3(0.3, 0.08, rng.randf_range(1.2, 2.6)), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.08, 0.08)), p), _sm["wreck2"], false, 0.02, false)

# The things that grow and wash up: marram grass over the dunes and the bluff,
# driftwood along the sand, a sand fence along the bench, and the bonfire.
func _beach_dressing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8500
	var short: Array = []
	var tall: Array = []
	var x := -66.0
	while x < 66.0:
		var z := -14.0
		while z < 70.0:
			var px := x + rng.randf_range(-0.5, 0.5)
			var pz := z + rng.randf_range(-0.5, 0.5)
			var gn := ShoreKit.grass_noise(px, pz)
			if gn < 0.0:
				z += 1.0
				continue
			var y := ShoreKit.h(px, pz)
			var nrm := Vector3(y - ShoreKit.h(px + 1.0, pz), 1.0, y - ShoreKit.h(px, pz + 1.0)).normalized()
			var g := smoothstep(0.86, 0.95, nrm.y) * smoothstep(3.5, 5.5, y) * smoothstep(0.0, 0.35, gn)
			g = maxf(g, smoothstep(0.92, 0.97, nrm.y) * smoothstep(0.8, 1.3, y) * smoothstep(0.3, 0.5, gn) * 0.7)
			g *= 1.0 - smoothstep(20.0, 26.0, y)
			var clear := _beach_clear(px, pz)
			if clear and rng.randf() < g * 0.85:
				var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.25)), Vector3(px, y - 0.05, pz))
				if rng.randf() < 0.4:
					tall.append(xf)
				else:
					short.append(xf)
			z += 1.0
		x += 1.0
	_mire_instances(FortKit.tuft_mesh(1.1, 0.7, _sm["marram"]), short, false)
	_mire_instances(FortKit.tuft_mesh(1.3, 1.15, _sm["marram"]), tall, false)
	# driftwood, bleached, a root ball at one end
	var wood: Material = _sm["wreck2"]
	for d: Vector2 in [Vector2(-16, -6), Vector2(20, 4), Vector2(-38, 6), Vector2(8, 14), Vector2(-52, 0), Vector2(24, -9), Vector2(-4, 18), Vector2(44, 8)]:
		var yaw := rng.randf() * TAU
		var len := rng.randf_range(3.0, 5.2)
		var at := _on_shore(d.x, d.y, 0.16)
		var lb := Basis(Vector3.UP, yaw) * Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5 + rng.randf_range(-0.06, 0.06))
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		Build.props(cm, {top_radius = 0.17, bottom_radius = 0.28, height = len, radial_segments = 9, material = wood})
		mi.mesh = cm
		mi.transform = Transform3D(lb, at)
		add_child(mi)
		var root := at + lb * Vector3(0.0, -len * 0.5, 0.0)
		for r in 4:
			var rm := MeshInstance3D.new()
			var rc := CylinderMesh.new()
			Build.props(rc, {
				top_radius = 0.03, bottom_radius = 0.1, height = rng.randf_range(0.6, 1.1), radial_segments = 6,
				material = wood,
			})
			rm.mesh = rc
			var ra := rng.randf() * TAU
			rm.transform = Transform3D(Basis(Vector3.UP, ra) * Basis(Vector3.RIGHT, rng.randf_range(0.9, 1.5)), root + Vector3(0.0, rng.randf_range(0.0, 0.25), 0.0))
			add_child(rm)
	# a sand fence along the bench, leaning and gap-toothed, half drifted over
	for run: Vector2 in [Vector2(-31, -19), Vector2(-5, 5), Vector2(21, 31), Vector2(51, 59)]:
		var px := run.x
		var prev := Vector3.ZERO
		while px <= run.y:
			var pz := ShoreKit.edge1(px) + 3.2
			var at := _on_shore(px, pz, 0.0)
			var tilt := Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.1)) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.08, 0.08))
			var mi := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			Build.props(pm, {
				top_radius = 0.045, bottom_radius = 0.055, height = 1.3, radial_segments = 6,
				material = _sm["pile"],
			})
			mi.mesh = pm
			mi.transform = Transform3D(tilt, at + Vector3(0.0, 0.45, 0.0))
			add_child(mi)
			if px > run.x and rng.randf() < 0.8:
				for hy: float in [0.35, 0.85]:
					var a := prev + Vector3(0.0, hy, 0.0)
					var b := at + Vector3(0.0, hy, 0.0)
					var sm := MeshInstance3D.new()
					var bm := BoxMesh.new()
					bm.size = Vector3(0.03, 0.12, a.distance_to(b))
					bm.material = _sm["deck_z"]
					sm.mesh = bm
					sm.transform = Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5)
					add_child(sm)
			prev = at
			px += 1.4
	_beach_fire(_on_shore(-4.0, 4.0, 0.0))

# Grass and dressing keep off the stair, the buildings and the jetty.
func _beach_clear(x: float, z: float) -> bool:
	if absf(x) < 2.2 and z > 38.0 and z < 62.0:
		return false
	for f in ShoreKit.FLAT:
		if Vector2(x - float(f[0]), z - float(f[1])).length() < float(f[2]) * 0.8:
			return false
	if x > 30.0 and x < 38.0 and z < 30.0:
		return false
	return true

# The bonfire: a ring of stones, driftwood stacked in a cone, burning.
func _beach_fire(pos: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8600
	var stone := ShoreKit.crag(8601, Vector3(0.55, 0.4, 0.5))
	for k in 9:
		var a := TAU * float(k) / 9.0
		var m := MeshInstance3D.new()
		Build.props(m, {
			mesh = stone, material_override = _sm["rock_lo"],
			transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), pos + Vector3(cos(a) * 1.15, -0.05, sin(a) * 1.15)),
		})
		add_child(m)
	for k in 6:
		var a := TAU * float(k) / 6.0 + 0.3
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		Build.props(cm, {
			top_radius = 0.06, bottom_radius = 0.1, height = 1.5, radial_segments = 6,
			material = _sm["dark"] if k % 2 == 0 else _sm["wreck2"],
		})
		m.mesh = cm
		m.transform = Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3(0, 0, 1), 0.42), pos + Vector3(cos(a) * 0.32, 0.6, sin(a) * 0.32))
		add_child(m)
	var fmat := StandardMaterial3D.new()
	Build.props(fmat, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true,
		emission = Color(1.0, 0.55, 0.2), emission_energy_multiplier = 5.0,
		albedo_color = Color(1.0, 0.6, 0.25),
	})
	var flame := MeshInstance3D.new()
	var fm := SphereMesh.new()
	Build.props(fm, {radius = 0.4, height = 1.1, material = fmat})
	flame.mesh = fm
	flame.position = pos + Vector3(0.0, 0.55, 0.0)
	add_child(flame)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.3, 0.3)
	qm.material = fmat
	var em := CPUParticles3D.new()
	Build.props(em, {
		mesh = qm, amount = 16, lifetime = 1.4, local_coords = false,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 0.4,
		direction = Vector3(0, 1, 0), spread = 12.0, gravity = Vector3(0, 1.2, 0), initial_velocity_min = 0.6,
		initial_velocity_max = 1.4, scale_amount_min = 0.04, scale_amount_max = 0.1,
		position = pos + Vector3(0.0, 0.8, 0.0),
	})
	add_child(em)
	_omni(pos + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.62, 0.32), 18.0, 3.6)

func _spawn_beach_bots() -> void:
	if _boss_stage_setup(Vector3(0.0, 26.0, 0.0)):
		return
	# the garrison holds the high ground in depth: riflemen in the gun pits and
	# along the bench, a back line on the bluff, more spread across the sand;
	# runners charging the surf, brutes and wardens anchoring the beach,
	# sentries on the gun-pit roofs and the headland paths, marksmen on the
	# headland lookouts, gargoyles over the sea, the signallers on the bluff
	var wreck_deck := _on_shore(-26.0, 8.0, -1.1) + Basis(Vector3.UP, 0.32) * Basis(Vector3(0.0, 0.0, 1.0), -0.2) * Vector3(0.0, 4.6, -6.6)
	_pool("rifle", [
		_on_shore(-34, 40, 1), _on_shore(34, 40, 1), _on_shore(-22, 38, 1), _on_shore(22, 38, 1),
		_on_shore(-52, 37, 1), _on_shore(52, 37, 1), _on_shore(-14, 58, 1), _on_shore(26, 56, 1),
		_on_shore(-22, 22, 1), _on_shore(22, 22, 1), _on_shore(-40, 18, 1), _on_shore(40, 18, 1),
		wreck_deck,
	])
	_pool("runner", [
		_on_shore(-16, 10, 1), _on_shore(16, 10, 1), _on_shore(0, 4, 1), _on_shore(-40, 0, 1), _on_shore(26, 2, 1),
		_on_shore(-8, 16, 1), _on_shore(10, 18, 1),
	])
	_pool("brute", [
		_on_shore(-18, 6, 1), _on_shore(18, 6, 1), _on_shore(4, 38, 1), _on_shore(-46, 12, 1),
	])
	_pool("sentry", [
		_on_shore(-62, 8, 1), _on_shore(62, 8, 1), Vector3(-34, 10.6, 40.3), Vector3(34, 10.6, 40.3),
	])
	_pool("gargoyle", [
		Vector3(-24, 14, -14), Vector3(24, 14, -14), Vector3(0, 16, -20), Vector3(-44, 15, 0),
	])
	_pool("warden", [_on_shore(-12, 20, 1), _on_shore(14, 20, 1)])
	# marksmen on the headland lookouts, raking the whole beach
	_pool("sniper", [_on_shore(-62, -8, 1), _on_shore(62, -8, 1)])
	# the signallers on the bluff, behind the stair head
	_pool("signaller", [_on_shore(4, 60, 1), _on_shore(-20, 60, 1)])
	# the field: open floor across the whole map, from its navmesh (scratchpad spawnfield.gd),
	# for the infantry to spread over and any kind to spill onto
	_pool("field", [
		Vector3(-64.3, 15.3, 66.4), Vector3(61.2, 14.8, 67.4), Vector3(-43.1, 14.8, 60.3),
		Vector3(45.7, 14.8, 54.8), Vector3(-62.3, 14.8, 49.0), Vector3(-63.2, 8.2, 25.1), Vector3(47.1, 2.1, 3.3),
		Vector3(61.7, 8.4, 23.9), Vector3(36.7, 14.8, 67.3), Vector3(64.2, 8.1, 45.9),
	])
	_muster()

func _process(delta: float) -> void:
	if not _marks.is_empty():
		_marks_tick(delta)                 # SUNDER's marks
	if not _so_rows.is_empty():
		_subop_bars_tick()                 # the SubOperatives' bars
	_boss_watch(delta)
	if _level != -1 and not _ending:
		_run_time += minf(delta, 0.1)      # capped: a frame held up by a build is not play
	_void_cd = maxf(0.0, _void_cd - delta)
	_oob_t -= delta
	if _oob_t <= 0.0:
		_oob_t = 0.75
		_cull_out_of_bounds()
	if not _reserve.is_empty():
		_reserve_tick(delta)
	if not _capped.is_empty():
		_capped_tick(delta)
	if _level == MAP_SHOP:
		_shop_process(delta)
	if _level == 10:
		_mire_tick(delta)
	if _level == 5:
		_aud_flicker()
	if _level == 12:
		_br_tick(delta)
	if _level == 13:
		_city_tick(delta)
	if _menu_cam != null:
		_menu_drift(delta)
	if (_level == 6 or _level == -1) and _storm_light != null:
		_storm_t -= delta
		if _storm_t <= 0.0:
			_storm_t = randf_range(_storm_every.x, _storm_every.y)
			_lightning()
	if _level == 1 and _grave_moon != null and not _yard_storm:   # (the storm has the yard's lightning)
		_storm_t -= delta
		if _storm_t <= 0.0:
			_storm_t = randf_range(9.0, 20.0)
			_grave_lightning()
	_update_pointer()
	_head_t = maxf(0.0, _head_t - delta)
	if _hit_t > 0.0 and _hitmarker != null:
		_hit_t -= delta
		_hitmarker.modulate.a = clampf(_hit_t / HIT_TIME, 0.0, 1.0)

# Hunt pointer: once few enemies remain, an amber chevron orbits the crosshair
# pointing (in view space) toward the nearest survivor, with its distance.
func _update_pointer() -> void:
	if _pointer == null:
		return
	var show := _level in FIGHT_MAPS and _bots_alive > 0 and _bots_alive <= POINTER_COUNT
	var target: Node3D = _nearest_living_bot() if show else null
	if target == null and _level in FIGHT_MAPS and _pod_node != null and is_instance_valid(_pod_node) and _pod_node.is_open():
		target = _pod_node                   # the map is clear: the way to the pod
	var cam := get_viewport().get_camera_3d()
	if target == null or cam == null:
		_pointer.visible = false
		_pointer_dist.visible = false
		return
	var local := cam.global_transform.affine_inverse() * (target.global_position + Vector3(0.0, 1.2, 0.0))
	var ang := atan2(local.x, -local.z)
	var center := get_viewport().get_visible_rect().size * 0.5
	var dirv := Vector2(sin(ang), -cos(ang))
	_pointer.position = center + dirv * 120.0
	_pointer.rotation = ang
	var pulse := 0.65 + 0.35 * (0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.008))
	_pointer.modulate.a = pulse
	_pointer.visible = true
	_pointer_dist.text = "%d m" % int(cam.global_position.distance_to(target.global_position))
	_pointer_dist.position = center + dirv * 88.0 - Vector2(24.0, 10.0)
	_pointer_dist.visible = true

func _nearest_living_bot() -> Node3D:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return null
	var best: Node3D = null
	var bd := 1e12
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D):
			continue
		if bool(b.get("_dead")):
			continue
		var d: float = (b as Node3D).global_position.distance_squared_to(player.global_position)
		if d < bd:
			bd = d
			best = b
	return best

func _spawn_bots() -> void:
	if _boss_stage_setup(Vector3(0.0, 30.0, 66.0)):
		return
	# the whole garrison holds the southern strip (z 44..90) in front of the shear
	# wall. Placements stay clear of the solid talus aprons (z ~69.5-74.5 at the
	# middle wall), the keep stairs (x 26-30), and the rampart stair masses.
	_pool("rifle", [
		# outer bailey (between outer + middle south walls)
		Vector3(-10.0, 1.0, 80.0), Vector3(12.0, 1.0, 80.0), Vector3(0.0, 1.0, 78.0),
		Vector3(-30.0, 1.0, 79.0), Vector3(36.0, 1.0, 79.0),
		Vector3(-52.0, 1.0, 80.0), Vector3(52.0, 1.0, 80.0),
		Vector3(-40.0, 1.0, 84.0), Vector3(40.0, 1.0, 84.0),
		# middle bailey strip (between middle south wall + shear wall)
		Vector3(-60.0, 1.0, 56.0), Vector3(60.0, 1.0, 56.0),
		Vector3(-40.0, 1.0, 50.0), Vector3(40.0, 1.0, 50.0),
		Vector3(-20.0, 1.0, 58.0), Vector3(20.0, 1.0, 58.0),
		Vector3(0.0, 1.0, 48.0), Vector3(-56.0, 1.0, 50.0), Vector3(56.0, 1.0, 50.0),
	])
	# brutes anchor the gates and the strip
	_pool("brute", [
		Vector3(0.0, 1.0, 76.0), Vector3(-46.0, 1.0, 60.0),
		Vector3(46.0, 1.0, 60.0), Vector3(0.0, 1.0, 52.0),
	])
	# runners rush from the bailey mouths
	_pool("runner", [
		Vector3(20.0, 1.0, 84.0), Vector3(-20.0, 1.0, 84.0),
		Vector3(50.0, 1.0, 60.0), Vector3(-50.0, 1.0, 64.0),
		Vector3(0.0, 1.0, 44.0), Vector3(60.0, 1.0, 44.0), Vector3(-60.0, 1.0, 44.0),
	])
	# battlement snipers stand on the wall CENTRELINE (outer walls span 90..94,
	# middle wall 66.5..69.5) so nobody teeters on a rampart lip
	_pool("sentry", [
		Vector3(-55.0, 21.0, 92.0), Vector3(-25.0, 21.0, 92.0), Vector3(25.0, 21.0, 92.0), Vector3(55.0, 21.0, 92.0),
		Vector3(92.0, 21.0, 60.0), Vector3(-92.0, 21.0, 60.0),
		Vector3(92.0, 21.0, 78.0), Vector3(-92.0, 21.0, 78.0),
		Vector3(-45.0, 16.0, 68.0), Vector3(45.0, 16.0, 68.0),
	])
	# gargoyles wheel over the strip
	_pool("gargoyle", [
		Vector3(0.0, 24.0, 58.0), Vector3(42.0, 20.0, 70.0), Vector3(-42.0, 20.0, 70.0),
		Vector3(58.0, 22.0, 50.0), Vector3(-58.0, 22.0, 50.0),
	])
	# wardens advance behind their shields, screening the garrison (clear of the
	# middle-wall talus apron, which fills z ~69.5-74.5)
	_pool("warden", [Vector3(-18.0, 1.0, 77.0), Vector3(20.0, 1.0, 76.0)])
	# marksmen posted across the outer bailey with clear lanes on the spawn
	_pool("sniper", [Vector3(-52.0, 1.0, 80.0), Vector3(52.0, 1.0, 80.0)])
	# signallers hold the deep middle bailey, calling the garrison on
	_pool("signaller", [Vector3(0.0, 1.0, 48.0), Vector3(-40.0, 1.0, 50.0)])
	# the field: open floor across the whole map, from its navmesh (scratchpad spawnfield.gd),
	# for the infantry to spread over and any kind to spill onto
	_pool("field", [
		Vector3(-88.9, 1.5, 42.4), Vector3(77.1, 1.5, 87.6), Vector3(87.3, 1.5, 43.3), Vector3(-78.6, 1.5, 88.2),
		Vector3(81.7, 1.5, 65.1), Vector3(-79.8, 1.5, 66.1), Vector3(-67.6, 16.5, 64.7),
		Vector3(66.4, 16.2, 65.4), Vector3(-75.2, 19.4, 88.4),
		Vector3(75.5, 19.6, 87.4), Vector3(-68.0, 16.5, 45.3), Vector3(-25.4, 1.5, 42.4),
		Vector3(19.7, 1.5, 42.9), Vector3(-88.9, 1.5, 77.8), Vector3(-76.8, 1.5, 50.4),
		# (none on the inner north wall's top since 2026-11-17: men set down there
		# dropped off its sides onto the ledges outside its parapets and stood there)
		Vector3(-63.8, 1.5, 88.3), Vector3(62.8, 1.5, 88.9),
	])
	_muster()

# Two bots created at the exact same coordinate start life interpenetrating, and
# the physics solver resolves that overlap by flinging them hundreds of metres
# into the sky — after which they fall out of the world forever and the wave can
# never be cleared. Several maps reuse a position across two spawn lists (the
# mire alone stacks three bots on 0,2.9,0), so nudge each repeat onto a free spot
# instead of trusting every list to stay disjoint by hand.
func _free_spawn(pos: Vector3) -> Vector3:
	# Once the level is up (a boss calling in men mid-fight), a nudge off a used
	# spot has to land on walkable floor: two metres sideways in a catacomb
	# tunnel is inside the wall, and a man spawned in stone can never be killed
	# and holds the level open forever. No walkable spot near: back to the one
	# asked for (already on the floor), sharing it with a ghost of a spawn.
	var map := get_world_3d().navigation_map if is_inside_tree() else RID()
	var nav_up := map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0
	var p := pos
	var tries := 0
	var found := false
	while tries < 24:
		var clash := false
		for u in _used_spawns:
			if u.distance_to(p) < 1.6:
				clash = true
				break
		if not clash and not _no_spawn_at(p) and (tries == 0 or not nav_up or _on_floor(map, p)):
			found = true
			break
		var a := TAU * float(tries % 6) / 6.0
		var r: float = 1.9 + 0.9 * floor(float(tries) / 6.0)
		p = pos + Vector3(cos(a) * r, 0.0, sin(a) * r)
		tries += 1
	if not found and nav_up:
		p = pos
	_used_spawns.append(p)
	return p

# Is `p` in one of the map's no-spawn places (_no_spawn)? A nudge at the muster
# is made before the navmesh is baked, so nothing else keeps it out of a room
# too small for the garrison to stand in (2026-11-17: the Mire's shacks, whose
# 1 m door the navmesh does not pass, took men nudged off their platform's
# spawn point, and they stood in there all wave).
func _no_spawn_at(p: Vector3) -> bool:
	for e: Array in _no_spawn:
		var c: Vector3 = e[0]
		if Vector2(p.x - c.x, p.z - c.z).length() < float(e[1]) and absf(p.y - c.y) < 3.0:
			return true
	return false

# Is there walkable floor right here (the navmesh within half a metre across,
# and on this level)?
func _on_floor(map: RID, p: Vector3) -> bool:
	var q := NavigationServer3D.map_get_closest_point(map, p)
	return Vector2(q.x - p.x, q.z - p.z).length() < 0.5 and absf(q.y - p.y) < 1.5

func _spawn_bot(pos: Vector3, brute: bool, sentry := false, runner := false, gargoyle := false, warden := false, sniper := false, signaller := false, artillery := false, drowned := false, infested := false, elite := false, subop := false) -> void:
	pos = _free_spawn(pos)
	var bot := CharacterBody3D.new()
	bot.set_script(load("res://scripts/bot.gd"))
	if drowned:
		bot.set("drowned", true)
	if infested:
		bot.set("infested", true)
	if brute:
		bot.set("is_brute", true)
	if elite:
		bot.set("is_elite", true)
	if subop:
		bot.set("is_subop", true)
	if runner:
		bot.set("is_runner", true)
	if gargoyle:
		bot.set("is_gargoyle", true)
	if warden:
		bot.set("is_warden", true)
	if sniper:
		bot.set("is_sniper", true)
	if signaller:
		bot.set("is_signaller", true)
	if artillery:
		bot.set("is_artillery", true)
	if sentry:
		bot.set("is_sentry", true)
		var out := Vector3(pos.x, 0.0, pos.z)
		if out.length() > 0.1:
			out = out.normalized()
			bot.rotation.y = atan2(-out.x, -out.z)   # face outward from the fort centre
	bot.position = pos
	add_child(bot)
	if subop:
		_subop_bar(bot)

# ================================ THE WAVES =====================================
# Who a wave brings and where they stand (_muster, _pool, MUSTER_*), and the
# Manglers that join the later waves (manglers_for, _spawn_manglers).

# ---- THE MUSTER: who a wave brings, and where they stand ----
# Every map hands over where its men may stand, kind by kind (_pool), and the
# muster decides who comes. A wave has a budget: the map's whole garrison (every
# spot it offers, each man priced by how much of a fight he is) times the
# stage's density, swung by the wave's mood (most waves within 12%, now and
# then a lull or a surge). It rolls a theme that skews what the budget buys
# (never the same twice running, nor one the map has no spots for), and kinds
# join the run one by one. The budget is spent a man at a time, each kind as
# likely as the map has spots for it (times the theme), so no two waves come
# out alike. Each man stands at one of his own kind's spots if one is free,
# then at any open-floor spot the map offers (a brute where a rifleman stood),
# then crowded in beside the others. Beside the spots made for each kind, every
# map has a field: open floor across all of it, taken from its navmesh, that
# the riflemen and runners hold as their own and any kind may spill onto, so a
# garrison can stand anywhere on the map; and nobody starts within MUSTER_CLEAR
# of where you do. The whole garrison leans toward one
# part of the map, or spreads across it, rolled per wave. On some waves part of
# the budget is held back and comes in later, out of your sight (_reserve_tick).
const MUSTER_COST := {"rifle": 1.0, "runner": 0.7, "brute": 3.0, "sentry": 1.2, "gargoyle": 1.0,
	"warden": 2.2, "sniper": 1.6, "signaller": 2.0, "artillery": 2.4}
const MUSTER_UNLOCK := {"rifle": 1, "runner": 1, "sentry": 1, "brute": 2, "warden": 3, "gargoyle": 3,
	"sniper": 4, "signaller": 5, "artillery": 5}   # the wave each first comes in
const MUSTER_CAP := {"signaller": 2, "artillery": 2}   # at most, whatever the theme (three radios and the whole garrison regenerates)
const MUSTER_GROUND := ["rifle", "runner", "brute", "warden", "sniper", "signaller", "artillery"]   # open floor: any of these may stand at another's spot
const MUSTER_MOBILE := ["rifle", "runner", "brute", "warden", "gargoyle"]   # who can come in later (not the posts: sentries, marksmen, signallers, guns)
const MUSTER_CLEAR := 25.0   # nobody starts nearer you than this
# [name, the wave it opens, how often it is rolled, what it does to each kind's odds]
const MUSTER_THEMES := [
	["classic", 1, 3.0, {}],
	["rush", 3, 1.0, {"runner": 3.0, "gargoyle": 1.6, "brute": 0.5, "sentry": 0.5, "sniper": 0.3, "artillery": 0.3}],
	["horde", 3, 1.0, {"rifle": 1.5, "runner": 1.8, "brute": 0.4, "warden": 0.4, "sentry": 0.6, "sniper": 0.4, "signaller": 0.5, "artillery": 0.4}],
	["ironclad", 4, 1.0, {"brute": 2.6, "warden": 2.6, "runner": 0.4, "gargoyle": 0.5}],
	["skyborne", 4, 0.8, {"gargoyle": 3.5, "sentry": 0.6, "sniper": 0.6}],
	["marksmen", 5, 1.0, {"sniper": 3.0, "sentry": 2.2, "runner": 0.5, "brute": 0.6}],
	["siege", 6, 1.0, {"artillery": 4.0, "signaller": 3.0, "sentry": 1.5, "sniper": 1.5, "runner": 0.6}],
]
const RESERVE_FROM := 6          # the first wave that may hold men back (4 until 2026-11-29)
const RESERVE_CHANCE := 0.8      # ...and how often one does: most (0.35 until 2026-11-29)
const RESERVE_POD_MEN := 6       # the men a reserve's drop pod brings down
const RESERVE_PODS := 4          # ...and the most pods one reserve comes in
const RESERVE_POD_DIST := Vector2(22.0, 70.0)   # how far from you they come down
const RESERVE_SHARE := Vector2(0.2, 0.35)   # how much of its budget
const RESERVE_AT := 0.4          # they come when the first of the garrison is down to this share,
const RESERVE_WAIT := Vector2(60.0, 95.0)   # ...or after this long regardless
const RESERVE_DIST := 45.0       # from about this far off, out of your sight
# The most a map has on the field at once (level -> men; a map not here has no
# cap). Asked for 2026-11-20: the Mire's wave 14 stood 110 to 145 men at once,
# and its frame swung with the number (about 9 ms to over 17); the soldiers' own
# LOD only trimmed a tenth off them. The wave is the same size: those over the
# cap wait (_capped) and come in out of your sight as the field thins.
const ALIVE_CAP := {10: 100, 12: 90}   # (and Breachsite, 2026-11-21: down the shaft most of the field is in view at once; wave 14 stood 140 to 180 men there, at 15 to 25 ms a frame)

static var _last_theme := ""     # (so a theme never comes twice running)
static var _last_surge := false  # (nor a surge)

# Where this map lets a kind stand.
func _pool(kind: String, spots: Array) -> void:
	if _level == 4:
		# (the homestead: every spot stood on its rolling ground)
		spots = spots.map(func(p: Vector3) -> Vector3: return Vector3(p.x, p.y + _snow_h(p.x, p.z), p.z))
	elif _level == 0:
		spots = spots.map(func(p: Vector3) -> Vector3: return Vector3(p.x, p.y + _fort_h(p.x, p.z), p.z))   # (the Stronghold's field, below the castle)
	var have: Array = _pools.get(kind, [])
	have.append_array(spots)
	_pools[kind] = have

func _spawn_kind(kind: String, pos: Vector3) -> void:
	match kind:
		"brute":
			_spawn_bot(pos, true)
		"sentry":
			_spawn_bot(pos, false, true, false, false, false, false, false, false, false, false, _elite_roll())
		"runner":
			_spawn_bot(pos, false, false, true)
		"gargoyle":
			_spawn_bot(pos, false, false, false, true)
		"warden":
			_spawn_bot(pos, false, false, false, false, true)
		"sniper":
			_spawn_bot(pos, false, false, false, false, false, true)
		"signaller":
			_spawn_bot(pos, false, false, false, false, false, false, true)
		"artillery":
			_spawn_bot(pos, false, false, false, false, false, false, false, true)
		_:
			_spawn_bot(pos, false, false, false, false, false, false, false, false, false, false, _elite_roll())

# ---- THE ELITES: the first rank, coming into the line ----
# From wave ELITE_FROM some of each wave's riflemen and sentries are elites
# (bot.gd is_elite: armoured, twice the health, three-round bursts): one man in
# ten at first, four in five by wave ELITE_BY and after. They take a rifleman's
# place man for man (the muster's bill is not changed), so a late wave is the
# same size and harder. The first rifleman of a map from ELITE_FROM on is always
# one: they are met the wave they come in.
const ELITE_FROM := 13
const ELITE_BY := 24
const ELITE_SHARE := Vector2(0.1, 0.8)
var _elites := 0                   # made so far on this map

static func elite_share(wave: int) -> float:
	if wave < ELITE_FROM:
		return 0.0
	return lerpf(ELITE_SHARE.x, ELITE_SHARE.y, clampf(float(wave - ELITE_FROM) / float(ELITE_BY - ELITE_FROM), 0.0, 1.0))

func _elite_roll() -> bool:
	var share := elite_share(_stage + 1)
	if share <= 0.0 or not (_elites == 0 or randf() < share):
		return false
	_elites += 1
	return true

# Called last by every map's spawner, once it has given its pools: roll the
# wave, put it on the map, and hold back what comes later.
func _muster() -> void:
	var wave := _stage + 1
	if _pools.has("field"):
		_pools["field"] = _clear_floor(_pools["field"])
	var d := _density()
	var full := 0.0
	for k: String in _pools:
		if k == "field":
			continue
		full += float((_pools[k] as Array).size()) * float(MUSTER_COST[k])
	# the mood: most waves near the curve, now and then a lull, or a surge (never two running)
	var mood := "even"
	var swing := randf_range(0.88, 1.12)
	var roll := randf()
	if wave >= 3 and roll < 0.12:
		mood = "lull"
		swing = randf_range(0.7, 0.8)
	elif wave >= 4 and not _last_surge and roll > 0.88:
		mood = "surge"
		swing = randf_range(1.25, 1.35)
	_last_surge = mood == "surge"
	var theme := _pick_theme(wave)
	var odds: Dictionary = theme[3]
	# the bill, a man at a time. A kind grows less likely the further it runs past
	# its share (half again what its odds would buy), so a wave leans the way its
	# theme says without one kind swallowing it; only when every kind is past its
	# share does the rest go to whoever still has room.
	var budget := full * d * swing
	var weight := {}
	var cap := {}
	var count := {}
	var priced := 0.0
	for k: String in _pools:
		var n := (_pools[k] as Array).size()
		if n == 0 or k == "field" or wave < int(MUSTER_UNLOCK[k]):
			continue
		weight[k] = float(n) * float(odds.get(k, 1.0))
		cap[k] = int(MUSTER_CAP.get(k, ceili(float(n) * maxf(d, 1.0) * 1.6)))
		count[k] = 0
		priced += float(weight[k]) * float(MUSTER_COST[k])
	if cap.has("sentry"):      # a post is a post: never crowded onto a battlement, only spilled onto the marksmen's lookouts
		cap["sentry"] = mini(cap["sentry"], (_pools["sentry"] as Array).size() + (_pools.get("sniper", []) as Array).size())
	var share := {}
	for k: String in weight:
		share[k] = maxf(1.0, ceilf(budget * float(weight[k]) / priced * 1.5)) if priced > 0.0 else 1.0
	var left := budget
	var past := false
	while true:
		var w := []
		var ks := []
		for k: String in weight:
			if count[k] >= cap[k] or float(MUSTER_COST[k]) > left:
				continue
			var room := 1.0 if past else 1.0 - float(count[k]) / float(share[k])
			if room > 0.0:
				ks.append(k)
				w.append(float(weight[k]) * room)
		if ks.is_empty():
			if past:
				break
			past = true
			continue
		var pick: String = ks[_weighted(w)]
		count[pick] += 1
		left -= float(MUSTER_COST[pick])
	if _sum(count) == 0 and _pools.has("rifle"):
		count["rifle"] = 1             # (never an empty map)
	# held back, on some waves: walkers and fliers, a share of the bill
	_reserve_at = []
	_reserve = []
	if wave >= RESERVE_FROM and randf() < RESERVE_CHANCE:
		var mobile := []
		for k: String in count:
			if k in MUSTER_MOBILE:
				for i in count[k]:
					mobile.append(k)
		mobile.shuffle()
		var want := budget * randf_range(RESERVE_SHARE.x, RESERVE_SHARE.y)
		while mobile.size() > 1 and want > 0.0:
			var k: String = mobile.pop_back()
			_reserve.append(k)
			count[k] -= 1
			want -= float(MUSTER_COST[k])
	_reserve_t = randf_range(RESERVE_WAIT.x, RESERVE_WAIT.y)
	# no more on the field at once than the map's ALIVE_CAP: the rest (walkers
	# and fliers only: the posts keep their posts) wait, and one comes in as each
	# of the field falls
	_capped = []
	_capped_at = []
	var cap_n: int = ALIVE_CAP.get(_level, 0)
	if cap_n > 0 and _sum(count) > cap_n:
		var mobile := []
		for k: String in count:
			if k in MUSTER_MOBILE:
				for i in count[k]:
					mobile.append(k)
		mobile.shuffle()
		var over := _sum(count) - cap_n
		while over > 0 and not mobile.is_empty():
			var k: String = mobile.pop_back()
			_capped.append(k)
			count[k] -= 1
			over -= 1
	# where the garrison leans: toward one part of the map, or spread over it
	var ground := []
	for k: String in MUSTER_GROUND:
		for p: Vector3 in _pools.get(k, []):
			if not ground.has(p):
				ground.append(p)
	var field: Array = _pools.get("field", [])
	ground.append_array(field)
	var all := ground.duplicate()
	for k: String in ["sentry", "gargoyle"]:
		all.append_array(_pools.get(k, []))
	var anchor: Vector3 = all[randi() % all.size()] if not all.is_empty() else Vector3.ZERO
	var spread: String = ["tight", "loose", "even"][_weighted([0.25, 0.4, 0.35])]
	var reach: float = _span(all) * float({"tight": 0.25, "loose": 0.5, "even": 1000.0}[spread])
	var me := get_tree().get_first_node_in_group("player") as Node3D
	_start_at = me.global_position if me != null else Vector3(0.0, -1000.0, 0.0)
	# the scarce kinds first, so each gets the spots the map made for it
	var taken := {}
	var made := 0
	for k: String in ["signaller", "artillery", "sniper", "warden", "brute", "sentry", "gargoyle", "runner", "rifle"]:
		var n: int = count.get(k, 0)
		if n <= 0:
			continue
		var own: Array = _pools.get(k, [])
		if k == "rifle" or k == "runner":
			own = own + field
		var at := _take(own, n, anchor, reach, taken)
		if at.size() < n:         # then open floor (a sentry first the marksmen's lookouts; the air is the gargoyles' own)
			var spill: Array = ground
			if k == "sentry":
				spill = _pools.get("sniper", []) + ground
			elif k == "sniper":
				spill = _pools.get("sentry", []) + ground   # (a marksman wants height too: the battlements before the floor)
			elif not (k in MUSTER_GROUND):
				spill = []
			at.append_array(_take(spill, n - at.size(), anchor, reach, taken))
		while at.size() < n:          # then crowded in beside the others (on the floor, never on a battlement)
			var base: Array = ground if k == "sentry" or own.is_empty() else own
			var one := _take(base, 1, anchor, reach, {})
			if one.is_empty():
				one = _take(base, 1, anchor, reach, {}, false)   # (every spot near you: then anywhere)
			var p: Vector3 = one[0]
			at.append(p + Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5)))
		for p: Vector3 in at:
			_spawn_kind(k, p)
		made += n
	_bots_alive = made + _reserve.size() + _capped.size()
	_bots_alive += _spawn_manglers()      # THE MANGLER, from the seventh wave
	_bots_alive += _spawn_subops()        # the SubOperatives, from wave SUBOP_FROM
	_first_n = _on_field()
	_muster_plan = {"wave": wave, "theme": theme[0], "mood": mood, "swing": swing, "spread": spread,
		"budget": budget, "count": count, "reserve": _reserve.duplicate(), "capped": _capped.duplicate()}
	_update_enemy_label()

# The field spots with room to stand in on this load (a map's loose pieces land
# where they land): a man-sized capsule clear of everything there.
func _clear_floor(spots: Array) -> Array:
	var space := get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	var me := get_tree().get_first_node_in_group("player")
	if me is CollisionObject3D:
		q.exclude = [(me as CollisionObject3D).get_rid()]
	var out := []
	for p: Vector3 in spots:
		q.transform = Transform3D(Basis(), p + Vector3(0.0, 0.1, 0.0))
		if space.intersect_shape(q, 1).is_empty():
			out.append(p)
	_field_blocked = spots.size() - out.size()
	return out

# This wave's theme: none but the classic mix in the first two, never the last
# wave's, and only one this map can field (a kind it leans on hard must have
# spots here and have joined the run).
func _pick_theme(wave: int) -> Array:
	if wave <= 2:
		_last_theme = "classic"
		return MUSTER_THEMES[0]
	var opts := []
	var w := []
	for t: Array in MUSTER_THEMES:
		if wave < int(t[1]) or t[0] == _last_theme:
			continue
		var fits := true
		var leans := false
		for k: String in t[3]:
			if float(t[3][k]) >= 2.5:
				leans = true
				fits = false
		for k: String in t[3]:
			if float(t[3][k]) >= 2.5 and not (_pools.get(k, []) as Array).is_empty() and wave >= int(MUSTER_UNLOCK[k]):
				fits = true
		if leans and not fits:
			continue
		opts.append(t)
		w.append(float(t[2]))
	var t: Array = opts[_weighted(w)] if not opts.is_empty() else MUSTER_THEMES[0]
	_last_theme = t[0]
	return t

# n spots out of `from` that nobody holds yet and that are MUSTER_CLEAR from
# where you start (`clear`), leaning toward `anchor`: a spot `reach` off is
# about a third as likely as one on it, and nowhere else is ruled out.
func _take(from: Array, n: int, anchor: Vector3, reach: float, taken: Dictionary, clear := true) -> Array:
	var free := []
	var w := []
	for p: Vector3 in from:
		if taken.has(p) or free.has(p) or (clear and p.distance_to(_start_at) < MUSTER_CLEAR):
			continue
		free.append(p)
		w.append(0.12 + exp(-p.distance_to(anchor) / maxf(reach, 1.0)))
	var out := []
	while out.size() < n and not free.is_empty():
		var i := _weighted(w)
		out.append(free[i])
		taken[free[i]] = true
		free.remove_at(i)
		w.remove_at(i)
	return out

# An index, drawn in proportion to the weights.
func _weighted(w: Array) -> int:
	var tot := 0.0
	for x in w:
		tot += float(x)
	var r := randf() * tot
	for i in w.size():
		r -= float(w[i])
		if r <= 0.0:
			return i
	return w.size() - 1

# How far across a set of spots is (the diagonal of the ground they cover).
func _span(spots: Array) -> float:
	if spots.is_empty():
		return 1.0
	var lo: Vector3 = spots[0]
	var hi: Vector3 = spots[0]
	for p: Vector3 in spots:
		lo = lo.min(p)
		hi = hi.max(p)
	return maxf(Vector2(hi.x - lo.x, hi.z - lo.z).length(), 1.0)

func _sum(d: Dictionary) -> int:
	var n := 0
	for k in d:
		n += int(d[k])
	return n

# The held-back men come when the garrison that met you is down to RESERVE_AT
# of itself, or after RESERVE_WAIT regardless: from the spots about
# RESERVE_DIST off that you can't see from where you stand, a few a frame (so
# their coming is no hitch), with a far horn from the way they come. (They
# know where you are, as every man here does.)
func _reserve_tick(delta: float) -> void:
	if enemies_held() or _cleared or _ending:
		return
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	if _reserve_at.is_empty():
		_reserve_t -= delta
		if _reserve_t > 0.0 and _on_field() > ceili(float(_first_n) * RESERVE_AT):
			return
		var ground := []
		for k: String in MUSTER_GROUND:
			ground.append_array(_pools.get(k, []))
		ground.append_array(_pools.get("field", []))
		var air: Array = _pools.get("gargoyle", [])
		_reserve_at = [_out_of_sight(ground, pl), _out_of_sight(air if not air.is_empty() else ground, pl)]
		# (since 2026-11-29) the walkers come down in drop pods wherever the sky
		# is open; under a roof, or where no pod will fit, on foot as they did
		if not _reserve_pods(pl, ground):
			var near := Vector3.ZERO
			var first: Array = _reserve_at[0]
			for i in mini(6, first.size()):
				near += first[i] / float(mini(6, first.size()))
			if not first.is_empty():
				Sfx.play_3d(self, near, "fortress_horn", 6.0, 1.7)   # a far, higher horn: the way they come
	for i in mini(3, _reserve.size()):
		var k: String = _reserve.pop_back()
		if _at_cap():
			_capped.append(k)         # (the field is full: he waits his turn behind the cap)
			continue
		var spots: Array = _reserve_at[1] if k == "gargoyle" else _reserve_at[0]
		if not spots.is_empty():
			_spawn_kind(k, spots[randi() % mini(6, spots.size())])
		else:
			_bots_alive -= 1          # (nowhere to stand: he never comes)
	_update_enemy_label()
	if _bots_alive <= 0 and not _boss_alive:
		_level_complete()

# The reserve by drop pod (2026-11-29, asked for: "they should arrive in pods
# proper, with similar noise and impact to my own pod"): the walkers in it
# (every kind but the drones, which still fly in) are split into pods of
# RESERVE_POD_MEN, up to RESERVE_PODS, each fired down a beat after the last
# onto open ground RESERVE_POD_DIST from you, its hatch turned toward you; they
# fall and slam in as yours does (droppod.gd, `enemy`) and let the men out at
# the ramp (_pod_unload). False if no pod would fit anywhere (a roof over the
# whole map, or no clear ground): then they come on foot.
func _reserve_pods(pl: Node3D, ground: Array) -> bool:
	var walkers: Array = []
	var keep: Array = []
	for k: String in _reserve:
		if k == "gargoyle":
			keep.append(k)
		else:
			walkers.append(k)
	if walkers.is_empty():
		return false
	var n := clampi(ceili(float(walkers.size()) / float(RESERVE_POD_MEN)), 1, RESERVE_PODS)
	var sites := _open_pod_sites(pl, ground, n)
	if sites.is_empty():
		return false
	_reserve = keep
	walkers.shuffle()
	var loads: Array = []
	for i in sites.size():
		loads.append([])
	for i in walkers.size():
		(loads[i % sites.size()] as Array).append(walkers[i])
	for i in sites.size():
		var at: Vector3 = sites[i]
		var cargo: Array = loads[i]
		var fire := func() -> void:
			if not is_inside_tree() or _cleared or _ending:
				_bots_alive -= cargo.size()
				_update_enemy_label()
				return
			var pod := DropPod.new()
			pod.main = self
			pod.enemy = true
			pod.cargo = cargo
			add_child(pod)
			pod.build()
			var me := get_tree().get_first_node_in_group("player") as Node3D
			var d := (me.global_position - at) if me != null else Vector3.FORWARD
			pod.drop(Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), at), false)
		if i == 0:
			fire.call()
		else:
			get_tree().create_timer(randf_range(0.8, 2.2) * float(i), false).timeout.connect(fire)
	return true

# Where a reserve's pods can come down: open ground (the map's own landing sites
# first, then its spawn spots) RESERVE_POD_DIST from you, the sky clear over it,
# room for the hull (4.6 m round, 5 high), and 14 m between them; up to `n`.
func _open_pod_sites(pl: Node3D, ground: Array, n: int) -> Array:
	var space := get_world_3d().direct_space_state
	var cands: Array = []
	for s: Array in POD_SITES.get(_level, []):
		if not bool(s[1]):
			cands.append(s[0])
	var rest := ground.duplicate()
	rest.shuffle()
	cands.append_array(rest.slice(0, 60))
	var cyl := CylinderShape3D.new()
	Build.props(cyl, {radius = 4.6, height = 5.0})
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cyl
	q.collision_mask = 1
	var ex: Array[RID] = []
	for b in get_tree().get_nodes_in_group("bots"):
		if b is CollisionObject3D:
			ex.append((b as CollisionObject3D).get_rid())
	if pl is CollisionObject3D:
		ex.append((pl as CollisionObject3D).get_rid())
	q.exclude = ex
	var out: Array = []
	for c: Vector3 in cands:
		if out.size() >= n:
			break
		var d := Vector2(c.x - pl.global_position.x, c.z - pl.global_position.z).length()
		if d < RESERVE_POD_DIST.x or d > RESERVE_POD_DIST.y:
			continue
		var near := false
		for o: Vector3 in out:
			if o.distance_to(c) < 14.0:
				near = true
				break
		if near:
			continue
		# the ground under it
		var down := PhysicsRayQueryParameters3D.create(c + Vector3(0.0, 1.5, 0.0), c + Vector3(0.0, -4.0, 0.0))
		down.collision_mask = 1
		down.exclude = ex
		var g := space.intersect_ray(down)
		if g.is_empty() or (g.normal as Vector3).y < 0.85:
			continue
		var at: Vector3 = g.position
		# the sky over it, open
		var up := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 0.5, 0.0), at + Vector3(0.0, 150.0, 0.0))
		up.collision_mask = 1
		up.exclude = ex
		if not space.intersect_ray(up).is_empty():
			continue
		# room for the hull, and no tree in it
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0.0, 2.85, 0.0))
		if not space.intersect_shape(q, 1).is_empty() or _tree_near(at, POD_HULL):
			continue
		out.append(at)
	return out

# The trees a pod must not come down on: where each stands and how far its
# boughs reach, in POD_TREE_CELL cells. Their trunks may collide; their boughs,
# and the young pines, never do, so the shape test above never saw them and a
# reserve's pod came down with a pine standing in it (2026-11-29).
const POD_TREE_CELL := 8.0
const POD_HULL := 4.2             # the pod's hull, round its middle, and a little over
var _pod_trees := {}

func _tree_at(p: Vector3, reach: float) -> void:
	var c := Vector2i(floori(p.x / POD_TREE_CELL), floori(p.z / POD_TREE_CELL))
	if not _pod_trees.has(c):
		_pod_trees[c] = []
	(_pod_trees[c] as Array).append(Vector3(p.x, p.z, reach))

func _tree_near(p: Vector3, r: float) -> bool:
	var c := Vector2i(floori(p.x / POD_TREE_CELL), floori(p.z / POD_TREE_CELL))
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			for t: Vector3 in _pod_trees.get(c + Vector2i(dx, dz), []):
				if Vector2(t.x - p.x, t.y - p.z).length() < r + t.z:
					return true
	return false

# Within `r` of where this map's pods come down (its POD_SITES and where yours arrives)?
func _pod_ground(q: Vector2, r: float) -> bool:
	var at: Array = []
	for s: Array in POD_SITES.get(_level, []):
		at.append(s[0])
	if POD_ARRIVE.has(_level):
		at.append(POD_ARRIVE[_level][0])
	for p: Vector3 in at:
		if Vector2(p.x - q.x, p.z - q.y).length() < r:
			return true
	return false

# One man out of a reserve's pod, at the foot of its ramp (droppod.gd). At the
# field's cap he waits his turn behind it instead (and comes in on foot).
func _pod_unload(kind: String, at: Vector3) -> void:
	if _cleared or _ending:
		_bots_alive = maxi(0, _bots_alive - 1)
		return
	if _at_cap():
		_capped.append(kind)
		_update_enemy_label()
		return
	_spawn_kind(kind, at)

# The men on the field now: alive, not waiting in the reserve or behind the cap.
func _on_field() -> int:
	return _bots_alive - _reserve.size() - _capped.size()

func _at_cap() -> bool:
	var cap_n: int = ALIVE_CAP.get(_level, 0)
	return cap_n > 0 and _on_field() >= cap_n

# One of those waiting behind the cap comes in whenever the field is under it,
# a man a frame, at a spot out of your sight about RESERVE_DIST off (looked for
# again at most every 3 s, as they are needed).
func _capped_tick(delta: float) -> void:
	_capped_t -= delta
	if enemies_held() or _cleared or _ending or _at_cap():
		return
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	if _capped_at.is_empty() or _capped_t <= 0.0:
		_capped_t = 3.0
		var ground := []
		for k: String in MUSTER_GROUND:
			ground.append_array(_pools.get(k, []))
		ground.append_array(_pools.get("field", []))
		var air: Array = _pools.get("gargoyle", [])
		_capped_at = [_out_of_sight(ground, pl), _out_of_sight(air if not air.is_empty() else ground, pl)]
	var k: String = _capped.pop_back()
	var spots: Array = _capped_at[1] if k == "gargoyle" else _capped_at[0]
	if not spots.is_empty():
		_spawn_kind(k, spots[randi() % mini(8, spots.size())])
	else:
		_bots_alive -= 1              # (nowhere to stand: he never comes)
	_update_enemy_label()
	if _bots_alive <= 0 and not _boss_alive:
		_level_complete()

# Spots out of the player's sight and at least 25 m off, nearest RESERVE_DIST
# first (all of them, nearest first, when none is hidden).
func _out_of_sight(from: Array, pl: Node3D) -> Array:
	var eye := pl.global_position + Vector3(0.0, 1.6, 0.0)
	var space := get_world_3d().direct_space_state
	var hidden := []
	for p: Vector3 in from:
		if p.distance_to(pl.global_position) < 25.0 or hidden.has(p):
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, p + Vector3(0.0, 1.2, 0.0))
		q.exclude = [(pl as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and not (hit.collider as Node).is_in_group("bots"):
			hidden.append(p)
	if hidden.is_empty():
		hidden = from.duplicate()
	var at := pl.global_position
	hidden.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return absf(a.distance_to(at) - RESERVE_DIST) < absf(b.distance_to(at) - RESERVE_DIST))
	return hidden

# ---- THE MANGLER (mangler.gd) ----
# Never a certainty: a complication that gets more likely, not a routine. Each
# wave rolls for one, and later waves roll again (each roll on its own) for a
# second, a third, a fourth. A roll opens at its wave with a small chance that
# climbs a little every wave after, up to its ceiling, so even deep in a run
# there are waves without one. Never in the penthouse, where it could not stand
# up, nor on the rooftops, whose roofs are islands to the navmesh (joined only
# by plank bridges it would never find): it could only stand on one and wait.
const NO_MANGLER := [6, 2, 5]
const MANGLER_ROLLS := [   # [the wave it opens, its chance there, gained each wave, its ceiling]
	[7, 0.15, 0.05, 0.8],
	[13, 0.05, 0.04, 0.5],
	[20, 0.05, 0.03, 0.3],
	[28, 0.05, 0.025, 0.25],
]

static func mangler_chances(wave: int) -> Array[float]:
	var out: Array[float] = []
	for r: Array in MANGLER_ROLLS:
		if wave >= int(r[0]):
			out.append(minf(float(r[1]) + float(r[2]) * float(wave - int(r[0])), float(r[3])))
	return out

static func manglers_for(wave: int) -> int:
	var n := 0
	for p in mangler_chances(wave):
		if randf() < p:
			n += 1
	return n

# This wave's manglers, among the garrison's spawn points about 55 m from where
# the fight is joined (the pod's arrival, or where you start). Returns how many.
func _spawn_manglers() -> int:
	if _level in NO_MANGLER or _used_spawns.is_empty():
		return 0
	var n := manglers_for(_stage + 1)
	if n <= 0:
		return 0
	var start := Vector3.ZERO
	if POD_ARRIVE.has(_level):
		start = POD_ARRIVE[_level][0]
	var pl := get_tree().get_first_node_in_group("player")
	if pl is Node3D and not _pod_arriving:
		start = (pl as Node3D).global_position
	var spots := []
	for u: Vector3 in _used_spawns:
		if u.y < 4.0:                         # not up on an outcrop or a battlement
			spots.append(u)
	if spots.is_empty():
		spots = _used_spawns.duplicate()
	# far enough not to be on you as you arrive, near enough (it walks slowly) to
	# reach the fight while it is on: the spawn points nearest 55 m off
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return absf(a.distance_to(start) - 55.0) < absf(b.distance_to(start) - 55.0))
	var far := spots.slice(0, maxi(n * 2, 4))
	far.shuffle()
	var made := mini(n, far.size())
	for i in made:
		var at := _free_spawn((far[i] as Vector3) + Vector3(2.5, 0.0, 0.0))
		var m := CharacterBody3D.new()
		m.set_script(load("res://scripts/mangler.gd"))
		m.position = at + Vector3(0.0, 0.3, 0.0)
		var to := start - at
		m.rotation.y = atan2(to.x, to.z)
		add_child(m)
	return made

# ---- THE SUBOPERATIVES' BARS ----
# Each one a boss's bar (asked for 2026-11-29: "actual top of screen
# healthbars", named "Suboperative" and a NATO word, "these are supposed to feel
# like proper miniboss fights"), stacked under the count: the nearest SUBOP_BARS
# shown, the rest counted under them; a drowned one's bar in his visor's blue.
# Boss waves have none, so the stack never meets a boss's bar.
const NATO := ["ALFA", "BRAVO", "CHARLIE", "DELTA", "ECHO", "FOXTROT", "GOLF", "HOTEL", "INDIA", "JULIETT", "KILO", "LIMA",
	"MIKE", "NOVEMBER", "OSCAR", "PAPA", "QUEBEC", "ROMEO", "SIERRA", "TANGO", "UNIFORM", "VICTOR", "WHISKEY", "X-RAY", "YANKEE", "ZULU"]
const SUBOP_BARS := 3
const SUBOP_BAR_W := 460.0
var _so_layer: CanvasLayer
var _so_rows: Array = []          # [the man, his row, its bar]
var _so_more: Label

func _subop_bar(bot: Node) -> void:
	if _so_layer == null:
		_so_layer = CanvasLayer.new()
		_so_layer.layer = 55
		add_child(_so_layer)
		_so_more = Hud.label("", 13, Hud.DIM, Hud.caption(4))
		Build.props(_so_more, {anchor_left = 0.5, anchor_right = 0.5, offset_left = -200.0, offset_right = 200.0,
			horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER, visible = false})
		_so_layer.add_child(_so_more)
	var used := {}
	for r: Array in _so_rows:
		if is_instance_valid(r[0]):
			used[str((r[0] as Node).get_meta("so_name", ""))] = true
	var free: Array = NATO.filter(func(w: String) -> bool: return not used.has(w))
	var word: String = free[randi() % free.size()] if not free.is_empty() else NATO[randi() % NATO.size()]
	bot.set_meta("so_name", word)
	var row := Control.new()
	Build.props(row, {
		mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_left = 0.5, anchor_right = 0.5,
		offset_left = -SUBOP_BAR_W * 0.5, offset_right = SUBOP_BAR_W * 0.5, offset_top = 92.0, offset_bottom = 130.0,
	})
	_so_layer.add_child(row)
	var lbl := Hud.label("SUBOPERATIVE " + word, 16, Color(0.96, 0.9, 0.86), Hud.display(5))
	lbl.anchor_right = 1.0
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(lbl)
	var bar := Hud.SegBar.new()
	bar.cells = 1
	bar.notches = 4
	bar.slant = 6.0
	bar.fill = Color(0.22, 0.52, 0.95) if bool(bot.get("drowned")) else Color(0.84, 0.14, 0.1)
	bar.position = Vector2(0.0, 25.0)
	bar.size = Vector2(SUBOP_BAR_W, 7.0)
	row.add_child(bar)
	_so_rows.append([bot, row, bar])

func _subop_bars_tick() -> void:
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var live: Array = []
	for r: Array in _so_rows:
		if not is_instance_valid(r[0]) or bool((r[0] as Node).get("_dead")) or _cleared or _ending:
			(r[1] as Node).queue_free()
			continue
		live.append(r)
	_so_rows = live
	if pl != null:
		live.sort_custom(func(a: Array, b: Array) -> bool:
			return (a[0] as Node3D).global_position.distance_squared_to(pl.global_position) < (b[0] as Node3D).global_position.distance_squared_to(pl.global_position))
	for i in live.size():
		var r: Array = live[i]
		var row := r[1] as Control
		row.visible = i < SUBOP_BARS
		if row.visible:
			row.offset_top = 92.0 + 42.0 * float(i)
			row.offset_bottom = row.offset_top + 38.0
			var b := r[0] as Node
			(r[2] as Hud.SegBar).set_value(clampf(float(b.get("_hp")) / maxf(float(b.get("_hp_max")), 1.0), 0.0, 1.0))
	if _so_more != null:
		_so_more.visible = live.size() > SUBOP_BARS
		if _so_more.visible:
			_so_more.text = "+%d MORE" % (live.size() - SUBOP_BARS)
			_so_more.offset_top = 92.0 + 42.0 * float(SUBOP_BARS)

# ---- THE SUBOPERATIVES (bot.gd is_subop) ----
# Jubilee's old models, lesser Daybreaks, escaped as the bosses were (asked for
# 2026-11-27: "starting around wave 18 or so"). They come on top of the
# muster's bill, SUBOP_COUNT a wave, set down apart from each other on the open
# floor SUBOP_FAR off where the fight is joined; a share of them drowned (the
# tankier kind), SUBOP_DROWNED from the first wave to the last, at least one
# of each where there are two.
const SUBOP_FROM := 18
const SUBOP_COUNT := [2, 3, 3, 4, 4, 5, 5]          # waves 18 to 24 (20 is THE HOST's), and on past them
const SUBOP_DROWNED := Vector2(0.34, 0.5)
const SUBOP_FAR := Vector2(32.0, 75.0)
const SUBOP_APART := 14.0

static func subops_for(wave: int) -> int:
	if wave < SUBOP_FROM:
		return 0
	return int(SUBOP_COUNT[mini(wave - SUBOP_FROM, SUBOP_COUNT.size() - 1)])

func _spawn_subops() -> int:
	var n := subops_for(_stage + 1)
	var e := OS.get_environment("SUBOPS")              # (the probes: SUBOPS=n forces n on any wave)
	if e != "":
		n = int(e)
	if n <= 0:
		return 0
	var start := _start_at                              # (where the fight is joined: as the Manglers')
	if POD_ARRIVE.has(_level):
		start = POD_ARRIVE[_level][0]
	var pl := get_tree().get_first_node_in_group("player")
	if pl is Node3D and not _pod_arriving:
		start = (pl as Node3D).global_position
	var spots: Array = []
	for k: String in MUSTER_GROUND:
		spots.append_array(_pools.get(k, []))
	spots.append_array(_pools.get("field", []))
	var near: Array = spots.filter(func(p: Vector3) -> bool:
		var d := p.distance_to(start)
		return d >= SUBOP_FAR.x and d <= SUBOP_FAR.y)
	if near.size() < n:
		near = spots.filter(func(p: Vector3) -> bool: return p.distance_to(start) >= MUSTER_CLEAR)
	if near.is_empty():
		near = spots
	if near.is_empty():
		return 0
	near.shuffle()
	var at: Array = []
	for p: Vector3 in near:
		var ok := true
		for q: Vector3 in at:
			if p.distance_to(q) < SUBOP_APART:
				ok = false
				break
		if ok:
			at.append(p)
			if at.size() >= n:
				break
	while at.size() < n:
		at.append(near[randi() % near.size()])
	var share := lerpf(SUBOP_DROWNED.x, SUBOP_DROWNED.y, clampf(float(_stage + 1 - SUBOP_FROM) / 6.0, 0.0, 1.0))
	var wet := clampi(roundi(float(n) * share), 1 if n >= 2 else 0, n - 1 if n >= 2 else n)
	var e2 := OS.get_environment("SUBOPS_DROWNED")     # (and SUBOPS_DROWNED=n how many of them drowned)
	if e2 != "":
		wet = clampi(int(e2), 0, n)
	for i in n:
		_spawn_bot(at[i], false, false, false, false, false, false, false, false, i < wet, false, false, true)
	return n

func on_bot_killed() -> void:
	# (clearing the whole level pays a fixed sum: there is no bounty per enemy)
	_bots_alive = maxi(0, _bots_alive - 1)
	_update_enemy_label()
	if _bots_alive <= 0 and not _boss_alive:
		_level_complete()

# Called when the player lands a hit (white) or a kill (red, bigger, louder).
# A bot took a round above the neck (called before the weapon raises its
# hitmarker, so that marker comes up gold), with a bright tink over the hit.
func note_headshot() -> void:
	_head_t = 0.1
	Sfx.play_2d(self, "marker", -5.0, 1.7)

func flash_hitmarker(killed := false) -> void:
	if _hitmarker == null:
		return
	var was_active := _hit_t > 0.0
	_hit_t = HIT_TIME
	var head := _head_t > 0.0
	_hitmarker.modulate = Color(1.0, 0.4, 0.3, 1.0) if killed else (Color(1.0, 0.82, 0.25, 1.0) if head else Color(1.0, 1.0, 1.0, 1.0))
	_hitmarker.scale = Vector2(1.4, 1.4) if killed else (Vector2(1.2, 1.2) if head else Vector2(1.0, 1.0))
	if killed:
		Sfx.play_2d(self, "kill", -2.0, randf_range(0.95, 1.05))
	elif not was_active:
		Sfx.play_2d(self, "marker", -7.0, 1.0)

func _update_enemy_label() -> void:
	if _enemy_label == null:
		return
	var left := _bots_alive > 0 or _boss_alive
	_enemy_caption.text = "HOSTILES" if left else "HOSTILES PACIFIED"
	_enemy_caption.add_theme_color_override("font_color", Hud.DIM if left else Hud.AMBER)
	var waiting := _reserve.size() + _capped.size()
	_enemy_label.text = str(_on_field()) + ("  +%d" % waiting if waiting > 0 else "")   # (and the men still to come)
	(_enemy_label.get_parent() as Control).visible = left

# ============================ LEVEL 9: THE CATHEDRAL ===========================
# A towering gothic nave drowned in coloured light. Two rows of colossal columns
# march to a raised altar in the apse; elevated side galleries run the length of
# the hall as the marksmen's high ground; a choir loft overhangs the west doors;
# over them both, a third story, the triforium, runs along both walls and across
# the west wall under the rose; and tall stained-glass windows above it throw
# reds, blues and golds across the stone. All of it stands on something
# (2026-11-16: _cathedral_arcades): the galleries and the loft on arcades of
# pointed arches, the flights on arches, the triforium on its own arcade, the
# vault's arches from column to column. Off the south aisle are the church
# offices (_cathedral_offices), whose window looks onto a churchyard where the
# run's storm falls.
#
# It was built to a smaller plan (a 44 x 108 m nave under a 24 m wall), and the
# numbers through all of it are still that plan's: the hall now stands CATH_W
# wider and longer (1.7x the floor) and CATH_H taller. _cw scales architecture
# whole; _cf moves what stands on the floor out with the plan at its own size
# (pews, the altar, cover: people did not get bigger); things on the galleries
# ride up with their decks (CATH_GAL); things on the side walls keep their
# place on the wall face (CATH_WALL).
const CATH_W := 1.3            # plan (sqrt 1.7: 1.7x the floor)
const CATH_H := 1.7            # height
const CATH_GAL := 10.7         # the galleries' and the loft's deck top (6.5 in the old plan)
const CATH_WALL := 6.0         # the side walls' inner face moved out this far (20 -> 26)
const CATH_TRI := 21.4         # the triforium's deck top: the third story, over the galleries (since 2026-11-15)

func _cw(v: Vector3) -> Vector3:
	return Vector3(v.x * CATH_W, v.y * CATH_H, v.z * CATH_W)

func _cf(v: Vector3) -> Vector3:
	return Vector3(v.x * CATH_W, v.y, v.z * CATH_W)

func _build_cathedral_level() -> void:
	_setup_input()
	_build_materials()
	_cathedral_env()
	_new_navregion(AABB(Vector3(-68.0, -2.0, -75.0), Vector3(136.0, 26.0, 150.0)))   # (up to the triforium)
	_hole_begin(Rect2(-5.6, 2.2, 11.2, 11.2), 34.0)   # the vault the drop pod breaks (POD_SITES): over the crossing,
	_hole_begin(Rect2(29.85, 2.2, 9.2, 11.2), 34.0)   # ...and over the south transept
	# every block of it merged by material into a few meshes, its edges chamfered
	# (fortkit.gd, as the Stronghold is): square boxes were most of why it read as
	# a box map
	_fk = FortKit.new(_navregion)
	_cathedral_structure()
	_cathedral_dressing()
	_fk.commit(self)
	_fk = null
	_hole_end()
	_bake_nav()
	_spawn_player(Vector3(0.0, 1.0, -46.0 * CATH_W), PI)   # at the west doors, facing up the nave to the altar
	_spawn_cathedral_bots()
	_build_hud()
	_start_music()

func _cathedral_env() -> void:
	# Warm low sun from the south aisle side, with shadows off on purpose: the
	# hall is a sealed box, so a shadowing directional would contribute nothing
	# indoors at all. Unshadowed it acts as a directional fill that gives the
	# stonework a light side and a dark side, which is what makes the new normal
	# maps read. The actual drama comes from the window shafts.
	var sun := DirectionalLight3D.new()
	Build.props(sun, {
		rotation = Vector3(deg_to_rad(-24.0), deg_to_rad(64.0), 0.0), light_color = Color(1.0, 0.85, 0.64),
		light_energy = 0.62, shadow_enabled = false,
	})
	add_child(sun)
	# cool counter-fill from the opposite side so shadowed stone goes blue, not black
	var fill := DirectionalLight3D.new()
	Build.props(fill, {
		rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(-120.0), 0.0), light_color = Color(0.56, 0.64, 0.88),
		light_energy = 0.40, shadow_enabled = false,
	})
	add_child(fill)
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_COLOR, background_color = Color(0.03, 0.03, 0.05),
		ambient_light_source = Environment.AMBIENT_SOURCE_COLOR, ambient_light_color = Color(0.40, 0.40, 0.48),
		ambient_light_energy = 1.05, tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.12,
		ssao_enabled = true, ssao_radius = 1.4, ssao_intensity = 1.1, glow_enabled = true,
		glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE, glow_intensity = 0.5, glow_bloom = 0.08,
		glow_hdr_threshold = 1.05,
	})
	# The haze is the whole point: without something in the air for the window
	# spots to scatter off, there are coloured pools on the floor but no beams
	# between the glass and the floor.
	Build.props(env, {
		volumetric_fog_enabled = true, volumetric_fog_density = 0.013,
		volumetric_fog_albedo = Color(0.86, 0.87, 0.94),
		volumetric_fog_length = 46.0,   # near-field only: past this the nave has to stay a clear firing lane
		volumetric_fog_ambient_inject = 0.0, fog_enabled = true, fog_density = 0.0015,
		fog_light_color = Color(0.26, 0.27, 0.38),
	})
	_add_env(env)

# The cathedral runs its own material set, same reasoning as the rooftops: 24 m
# walls and a 100 m floor are the worst case for a flat colour, and this is the
# one map where the fight keeps making you look up at them.
func _cathedral_materials() -> Dictionary:
	return {
		"stone": _tex_surf(Tex.blocks(305, Color(0.38, 0.37, 0.40), Color(0.25, 0.25, 0.27),
			5, 3, 0.11, 0.07, 0.26), 0.24),
		"stone2": _tex_surf(Tex.blocks(412, Color(0.28, 0.28, 0.32), Color(0.18, 0.18, 0.21),
			4, 3, 0.12, 0.08, 0.32), 0.20),
		"floor": _tex_surf(Tex.blocks(77, Color(0.33, 0.32, 0.35), Color(0.20, 0.20, 0.22),
			3, 3, 0.15, 0.05, 0.30, 0.0), 0.30, 0.04),
		"marble": _tex_surf(Tex.marble(514, Color(0.54, 0.52, 0.56), Color(0.84, 0.82, 0.86),
			Color(0.31, 0.30, 0.35)), 0.22, 0.10, 0.7),
		# porphyry for the altar itself, so the one thing everyone is fighting
		# over is not the same grey as the floor it stands on
		"porphyry": _tex_surf(Tex.marble(661, Color(0.34, 0.11, 0.15), Color(0.62, 0.30, 0.32),
			Color(0.16, 0.05, 0.08), 6.0), 0.42, 0.12, 0.8),
		"gold": _tex_surf(Tex.marble(880, Color(0.80, 0.60, 0.20), Color(1.00, 0.88, 0.48),
			Color(0.44, 0.30, 0.08), 3.5), 0.55, 0.85, 0.5),
		"shadow": _surf(Color(0.045, 0.042, 0.048), 1.0, 0.0, 0.4),
	}

# Glass panes are quads, not boxes. Godot's BoxMesh packs its six faces into a
# 3x2 UV atlas, so a texture on a box face shows only the top-left sixth of
# itself at 3x2 magnification - which is exactly what every window in here was
# doing. A QuadMesh maps 0..1 across the face, which is what the design assumes.
#
# A pane of glass: lit from within so it glows against the dark stone, and never
# shaded, because a window is supposed to be brighter than the wall around it.
func _pane_quad(size: Vector2, pos: Vector3, mat: StandardMaterial3D, rot_y := 0.0) -> void:
	var qm := QuadMesh.new()
	qm.size = size
	qm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.position = pos
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _glass_mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	Build.props(m, {
		albedo_texture = tex, shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true,
		emission = Color.WHITE, emission_texture = tex, emission_energy_multiplier = 0.86,
		cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	return m

# A shaft of window light. The spot sits just inside the glass and carries the
# window's own texture as its projector, so what lands on the floor is the
# leading and the panel colours rather than a plain coloured puddle. The
# volumetric fog turns the cone itself into a visible beam, and the shadows are
# what let the columns slice it.
func _glass_shaft(from: Vector3, toward: Vector3, tint: Color, tex: Texture2D,
		angle: float, reach: float, energy: float, shadows := true, haze := 0.075) -> void:
	var s := SpotLight3D.new()
	add_child(s)
	s.global_position = from
	s.look_at(toward, Vector3.UP)
	Build.props(s, {
		light_color = tint, light_energy = energy, light_volumetric_fog_energy = 9.0, spot_range = reach,
		spot_angle = angle, spot_attenuation = 1.0, light_projector = tex, shadow_enabled = shadows,
		shadow_bias = 0.05, shadow_normal_bias = 1.5,
	})
	# Haze local to the shaft rather than global. Turning the world fog up far
	# enough to make a beam visible also turns the 100 m nave into soup and
	# deletes the sightlines the whole map is built around, because the same
	# density applies everywhere the camera looks. A box of fog wrapped around
	# this one cone gets a bright beam and leaves the rest of the hall clear.
	var beam := toward - from
	var span := beam.length()
	var fv := FogVolume.new()
	add_child(fv)
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fv.size = Vector3(span * 0.32, span * 0.32, span * 1.05)
	var fm := FogMaterial.new()
	Build.props(fm, {density = haze, albedo = Color(1.0, 1.0, 1.0), edge_fade = 0.55})
	fv.material = fm
	fv.global_position = from + beam * 0.5
	fv.look_at(toward, Vector3.UP)

func _cathedral_structure() -> void:
	var mats := _cathedral_materials()
	var stone: StandardMaterial3D = mats["stone"]
	var stone2: StandardMaterial3D = mats["stone2"]
	var floor_mat: StandardMaterial3D = mats["floor"]
	var marble: StandardMaterial3D = mats["marble"]
	# shell: floor, side + end walls. The roof is a proper pointed vault, built in
	# _cathedral_vault() below.
	_add_box(Vector3(44.0 * CATH_W, 1.0, 108.0 * CATH_W), Vector3(0.0, -0.5, 0.0), floor_mat, 0.0)
	for sx in [1.0, -1.0]:
		if sx > 0.0:
			# (the south aisle's wall has the door to the church offices in it: _cathedral_offices)
			var wt := 2.0 * CATH_W
			var wh := 24.0 * CATH_H
			var d0 := CATH_DOOR_Z - CATH_DOOR_W * 0.5
			var d1 := CATH_DOOR_Z + CATH_DOOR_W * 0.5
			_add_box(Vector3(wt, wh, d0 + 54.0 * CATH_W), Vector3(21.0 * CATH_W, wh * 0.5, (d0 - 54.0 * CATH_W) * 0.5), stone, 0.0)
			_add_box(Vector3(wt, wh, -6.0 * CATH_W - d1), Vector3(21.0 * CATH_W, wh * 0.5, (d1 - 6.0 * CATH_W) * 0.5), stone, 0.0)
			_add_box(Vector3(wt, wh - CATH_DOOR_H, CATH_DOOR_W), Vector3(21.0 * CATH_W, (wh + CATH_DOOR_H) * 0.5, CATH_DOOR_Z), stone, 0.0)
		else:
			_add_box(_cw(Vector3(2.0, 24.0, 48.0)), _cw(Vector3(sx * 21.0, 12.0, -30.0)), stone, 0.0)   # nave wall, west of the crossing
		_add_box(_cw(Vector3(2.0, 24.0, 36.0)), _cw(Vector3(sx * 21.0, 12.0, 36.0)), stone, 0.0)    # nave wall, east of the crossing
		_add_box(_cw(Vector3(2.0, 10.0, 24.0)), _cw(Vector3(sx * 21.0, 19.0, 6.0)), stone, 0.0)     # lintel over the transept arch
	_add_box(_cw(Vector3(44.0, 24.0, 2.0)), _cw(Vector3(0.0, 12.0, 54.0)), stone, 0.0)     # apse (behind the altar)
	_add_box(_cw(Vector3(44.0, 24.0, 2.0)), _cw(Vector3(0.0, 12.0, -54.0)), stone, 0.0)    # west doors
	_cathedral_vault(stone, stone2, marble)
	# two rows of colossal columns down the nave: fluted shafts on moulded bases
	# under flared capitals, instead of plain cylinders between two cubes
	for cz in range(-42, 43, 12):
		if cz == 6 or cz == -6 or cz == 18:
			continue   # the crossing bays: open, or carried by the four massive piers
		for sx in [1.0, -1.0]:
			var cp := _cf(Vector3(sx * 10.0, 0.0, float(cz)))
			_static_cyl(1.1 * CATH_W, 22.0 * CATH_H, cp + Vector3(0.0, 11.0 * CATH_H, 0.0), stone)
			for k in 8:
				var a := TAU * float(k) / 8.0
				_deco_cyl(0.17 * CATH_W, 19.6 * CATH_H, cp + Vector3(cos(a) * 1.08 * CATH_W, 11.4 * CATH_H, sin(a) * 1.08 * CATH_W), stone)   # flutes
			_add_box(Vector3(2.8 * CATH_W, 1.0, 2.8 * CATH_W), cp + Vector3(0.0, 0.5, 0.0), marble)                # plinth
			_deco_cyl(1.45 * CATH_W, 0.5, cp + Vector3(0.0, 1.25, 0.0), marble)                                     # torus base
			_deco_cyl(1.5 * CATH_W, 1.0 * CATH_H, cp + Vector3(0.0, 21.6 * CATH_H, 0.0), stone2)                    # bell of the capital
			_deco(Vector3(3.2 * CATH_W, 0.5 * CATH_H, 3.2 * CATH_W), cp + Vector3(0.0, 22.35 * CATH_H, 0.0), stone2)   # abacus
	# side galleries: the high ground. They run from the west wall to the east
	# stair's head and stop there so it can come down off the end onto the floor.
	# Their front is a solid parapet with blind roundels rather than a rail.
	var edge := 12.5 * CATH_W                    # their inner edge, over the nave
	for sx in [1.0, -1.0]:
		_add_box(Vector3(7.0 * CATH_W, 1.0, 88.0 * CATH_W), Vector3(sx * 16.0 * CATH_W, CATH_GAL - 0.5, -6.0 * CATH_W), stone2, 0.0)
		_add_box(Vector3(0.5, 1.0, 88.0 * CATH_W), Vector3(sx * (edge + 0.25), CATH_GAL + 0.5, -6.0 * CATH_W), stone2, 0.0)   # parapet (its blind arcading: _cathedral_arcades)
		_deco(Vector3(0.7, 0.18, 88.0 * CATH_W), Vector3(sx * (edge + 0.25), CATH_GAL + 1.08, -6.0 * CATH_W), marble)               # moulded cap
		# stairs: down off the east end onto the nave floor, and up to the loft by
		# a flight through the west bays that lands on its front edge. (A stair
		# along the west wall has no run-off at its foot: it starts against the
		# side wall, so the navmesh never joins it to the floor.)
		_stair(_cf(Vector3(sx * 16.0, 0.0, 50.0)), Vector3(sx * 16.0 * CATH_W, CATH_GAL - 0.5 + STAIR_SINK, 38.0 * CATH_W), 6.0 * CATH_W, stone, marble)
		_stair(_cf(Vector3(sx * 6.5, 0.0, -29.0)), Vector3(sx * 6.5 * CATH_W, CATH_GAL - 0.5 + STAIR_SINK, -41.0 * CATH_W), 3.0 * CATH_W, stone, marble)
		# ...each on a solid foot and two arches a side
		_cath_flight(_cf(Vector3(sx * 16.0, 0.0, 50.0)), Vector3(sx * 16.0 * CATH_W, CATH_GAL - 0.5, 38.0 * CATH_W), 6.0 * CATH_W, stone, stone2, marble)
		_cath_flight(_cf(Vector3(sx * 6.5, 0.0, -29.0)), Vector3(sx * 6.5 * CATH_W, CATH_GAL - 0.5, -41.0 * CATH_W), 3.0 * CATH_W, stone, stone2, marble)
	# raised altar dais in the apse, and four shallow steps up to its front edge
	# (a 1 m riser is a jump; bots path up these)
	var front := 39.0 * CATH_W                   # the dais's front edge
	for k in 4:
		var h := 0.375 * float(k + 1)
		_add_box(Vector3((30.0 - float(k) * 0.8) * CATH_W, h, 1.5), Vector3(0.0, h * 0.5, front - 5.25 + float(k) * 1.5), marble, 0.0)
	_add_box(_cf(Vector3(26.0, 1.0, 14.0)), _cf(Vector3(0.0, 1.0, 46.0)), marble, 0.0)     # dais (top y1.5)
	_cathedral_altar(mats)
	# choir loft over the west doors, at gallery height so the three read as one
	# balcony level; it abuts the galleries at their inner edge and the west
	# stairs land on its outer corners
	var lip := -41.0 * CATH_W                    # its front edge
	_add_box(Vector3(25.0 * CATH_W, 1.0, 12.0 * CATH_W), Vector3(0.0, CATH_GAL - 0.5, -47.0 * CATH_W), stone2, 0.0)
	# loft parapet, in three runs with gaps where the stairs arrive
	for seg in [[0.0, 10.0], [10.25, 4.5], [-10.25, 4.5]]:
		_add_box(Vector3(float(seg[1]) * CATH_W, 1.0, 0.5), Vector3(float(seg[0]) * CATH_W, CATH_GAL + 0.5, lip - 0.25), stone2, 0.0)
		_cath_panels(Vector3((float(seg[0]) - float(seg[1]) * 0.5) * CATH_W + 0.1, CATH_GAL, lip), Vector3((float(seg[0]) + float(seg[1]) * 0.5) * CATH_W - 0.1, CATH_GAL, lip),
			Vector3(0.0, 0.0, 1.0), marble)
		_deco(Vector3(float(seg[1]) * CATH_W + 0.4, 0.18, 0.7), Vector3(float(seg[0]) * CATH_W, CATH_GAL + 1.08, lip - 0.25), marble)
	# ---- the triforium: the third story (asked for 2026-11-15). A stone
	# passage along each side wall over the galleries, set back to the wall so
	# the galleries still open to the vault, and across the west wall under the
	# rose; a shaft of its arcade stands on the gallery under its front edge at
	# every bay. Two flights a side climb to it off the galleries, at the west
	# end onto the passage under the rose, at the east onto a landing at its
	# end; the windows stand over it (_cathedral_windows).
	var tri_in := 20.5                           # its front edge (x), over the galleries
	var wall_in := 20.0 * CATH_W                 # the side walls' inner face
	var west_in := -53.0 * CATH_W                # the west wall's inner face
	var tri_end := 48.4                          # its east end
	var tri_lip := west_in + 4.0                 # the front edge of the passage under the rose
	var land := 44.0                             # where the east flight arrives
	var tri_len := tri_end - west_in
	var tri_mid := (west_in + tri_end) * 0.5
	for sx in [1.0, -1.0]:
		_add_box(Vector3(wall_in - tri_in, 1.0, tri_len), Vector3(sx * (wall_in + tri_in) * 0.5, CATH_TRI - 0.5, tri_mid), stone2, 0.0)
		_add_box(Vector3(tri_in - 16.75, 1.0, tri_end - land), Vector3(sx * (tri_in + 16.75) * 0.5, CATH_TRI - 0.5, (land + tri_end) * 0.5), stone2, 0.0)   # the east landing
		_deco(Vector3(0.4, 0.8, tri_len), Vector3(sx * (tri_in - 0.1), CATH_TRI - 1.2, tri_mid), marble)   # moulded front
		# parapets: its front from the rose to the landing, round the landing
		var plen := land - tri_lip
		_add_box(Vector3(0.5, 1.0, plen), Vector3(sx * (tri_in + 0.25), CATH_TRI + 0.5, (tri_lip + land) * 0.5), stone2, 0.0)
		_deco(Vector3(0.7, 0.18, plen), Vector3(sx * (tri_in + 0.25), CATH_TRI + 1.08, (tri_lip + land) * 0.5), marble)
		_add_box(Vector3(0.5, 1.0, tri_end - land - 0.6), Vector3(sx * 17.0, CATH_TRI + 0.5, (land + 0.6 + tri_end) * 0.5), marble, 0.0)
		_add_box(Vector3(wall_in - 16.75, 1.0, 0.5), Vector3(sx * (wall_in + 16.75) * 0.5, CATH_TRI + 0.5, tri_end - 0.25), marble, 0.0)
		_deco(Vector3(wall_in - 16.55, 0.18, 0.7), Vector3(sx * (wall_in + 16.75) * 0.5, CATH_TRI + 1.08, tri_end - 0.25), marble)
		# (its arcade, standing on the gallery: _cathedral_arcades)
		# the flights, on the galleries' inner lane, on solid masonry
		for fl in [[-48.0, tri_lip], [27.5, land]]:
			var foot := Vector3(sx * 18.6, CATH_GAL, float(fl[0]))
			var head := Vector3(sx * 18.6, CATH_TRI - 0.5, float(fl[1]))
			_stair(foot, head + Vector3(0.0, STAIR_SINK, 0.0), 3.4, stone, marble)
			_stair_base(foot, head, 3.4, stone2)
	# the passage under the rose, joining the two, its parapet open where the
	# west flights arrive
	_add_box(Vector3(2.0 * wall_in, 1.0, tri_lip - west_in), Vector3(0.0, CATH_TRI - 0.5, (west_in + tri_lip) * 0.5), stone2, 0.0)
	_add_box(Vector3(2.0 * 16.9, 1.0, 0.5), Vector3(0.0, CATH_TRI + 0.5, tri_lip + 0.25), stone2, 0.0)
	_deco(Vector3(2.0 * 16.9 + 0.4, 0.18, 0.7), Vector3(0.0, CATH_TRI + 1.08, tri_lip + 0.25), marble)
	_deco(Vector3(2.0 * wall_in, 0.8, 0.4), Vector3(0.0, CATH_TRI - 1.2, tri_lip + 0.1), marble)
	_cathedral_transept(stone, stone2, floor_mat, marble)
	_cathedral_windows(stone)
	_cathedral_arcades(stone, stone2, marble)
	_cathedral_offices(stone, stone2, marble)

# The vault: a steep pointed roof over the nave, ridge at 64 m, ribbed at every
# bay, with stained glass set into the slopes so the light comes down from
# above as well as in from the sides. The arms get a lower vault of the same
# pitch. Slabs are solid so nothing leaks out through the roof; ribs, ridge and
# frames are trim. (42 degrees: steeper than the old plan's 35, so the ridge
# rose with the walls instead of only by the wider span.)
func _cathedral_vault(stone: StandardMaterial3D, stone2: StandardMaterial3D, marble: StandardMaterial3D) -> void:
	var pitch := 42.0
	var half := 20.0 * CATH_W                          # eave at the wall face
	var eave := 24.0 * CATH_H
	var rise := half * tan(deg_to_rad(pitch))          # 23.4
	var ridge := eave + rise
	var slope := half / cos(deg_to_rad(pitch))         # 35.0
	var long := 108.0 * CATH_W
	for sx in [1.0, -1.0]:
		_add_box3(Vector3(slope, 1.0, long), Vector3(sx * half * 0.5, eave + rise * 0.5, 0.0),
			Vector3(0.0, 0.0, -sx * pitch), stone2)
		# the inward-facing normal of this slope, for hanging things under it
		var n := Vector3(-sx * sin(deg_to_rad(pitch)), -cos(deg_to_rad(pitch)), 0.0)
		var c := Vector3(sx * half * 0.5, eave + rise * 0.5, 0.0)
		for cz in range(-42, 43, 12):
			_deco(Vector3(slope, 0.6, 0.9), c + n * 0.8 + Vector3(0.0, 0.0, float(cz) * CATH_W), marble,
				Vector3(0.0, 0.0, -sx * pitch))                                                       # rib
		# glazed lights let into the slope, one per bay between the ribs
		var ci := 0
		for lz in [-36.0, -12.0, 12.0, 36.0]:
			var t := 0.46
			var z: float = lz * CATH_W
			var p := Vector3(sx * (half - half * t), eave + rise * t, z) + n * 0.56
			_roof_light(p, n, ci % 4, stone, CATH_W)
			_glass_shaft(p + n * 0.5, Vector3(sx * 2.5 * CATH_W, 0.0, z + 1.5 * CATH_W), GLASS_TINTS[ci % 4],
				_roof_tex[ci % 4], 13.0, 64.0, 7.0, false, 0.026)
			ci += 1
	_deco(Vector3(0.9, 1.2, long), Vector3(0.0, ridge - 0.45, 0.0), marble)                 # ridge beam
	_deco(Vector3(0.6, 1.0, long), Vector3(19.7 + CATH_WALL, eave - 0.5, 0.0), stone)        # cornice R
	_deco(Vector3(0.6, 1.0, long), Vector3(-19.7 - CATH_WALL, eave - 0.5, 0.0), stone)       # cornice L
	# gable ends close the triangle above each end wall
	_add_box(Vector3(44.0 * CATH_W, rise + 1.5, 2.0 * CATH_W), Vector3(0.0, eave + (rise + 1.5) * 0.5, 54.0 * CATH_W), stone, 0.0)
	_add_box(Vector3(44.0 * CATH_W, rise + 1.5, 2.0 * CATH_W), Vector3(0.0, eave + (rise + 1.5) * 0.5, -54.0 * CATH_W), stone, 0.0)
	# chandeliers: iron wheels on chains from the ridge, kept off the crossing so
	# the bosses that hover there do not fly through them
	for cz in [-36.0, -12.0, 12.0, 36.0]:
		_chandelier(Vector3(0.0, 16.0, cz * CATH_W), ridge - 0.8, 26.0)

# The stained-glass lights in the vault. Each is a quad lying in the plane of
# the slope, in a stone frame, oriented by the slope normal `n`.
var _roof_tex: Array = []
func _roof_light(pos: Vector3, n: Vector3, idx: int, stone: StandardMaterial3D, sc := 1.0) -> void:
	if _roof_tex.size() < 4:
		for k in 4:
			_roof_tex.append(Tex.stained(4400 + k * 19, GLASS_PALETTES[k], 224, 0.46, 1, 3))
	var tex: ImageTexture = _roof_tex[idx]
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = pos
	holder.look_at(pos + n, Vector3.UP)      # local -Z along the normal: the quad lies in the slope
	var pane := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(3.0, 6.5) * sc
	qm.material = _glass_mat(tex)
	pane.mesh = qm
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(pane)
	for f in [[Vector3(3.8, 0.4, 0.5), Vector3(0.0, 3.45, 0.1)], [Vector3(3.8, 0.4, 0.5), Vector3(0.0, -3.45, 0.1)],
			[Vector3(0.4, 7.3, 0.5), Vector3(1.7, 0.0, 0.1)], [Vector3(0.4, 7.3, 0.5), Vector3(-1.7, 0.0, 0.1)],
			[Vector3(0.22, 7.3, 0.4), Vector3(0.0, 0.0, 0.1)]]:
		var fm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = f[0] * sc
		bm.material = stone
		Build.props(fm, {
			mesh = bm, position = f[1] * sc, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		})
		holder.add_child(fm)

# Every flight and ramp the builders lay, [foot, top, width, builder], for
# stairtop.gd (a run onto each from its top and from its foot).
static var flights: Array = []

# A straight stair: one solid inclined slab carries the collision and the
# navmesh, flat stone treads sit on it as trim, and a balustrade runs up each
# side. `foot` is on the floor, `top` is the landing edge. Stacked treads on
# their own bake as islands the agents cannot link - this is the shape that
# works for both the player and the garrison.
# The slab and its treads are sunk STAIR_SINK, so its walking face meets
# `top` flush (2026-11-29: it stood that much proud of every landing, an edge
# too steep to step onto, and running off the top of a flight stopped you
# dead: the Homestead's and Breachsite's. The Cathedral's flights had been
# laid 0.5 under their decks, which hid it; they are given the sink back.)
const STAIR_SINK := 0.15
func _stair(foot: Vector3, top: Vector3, width: float, mat: StandardMaterial3D, rail_mat: StandardMaterial3D) -> void:
	flights.append([foot, top, width, "stair"])
	var d := top - foot
	var horiz := Vector2(d.x, d.z).length()
	var length := d.length()
	var yaw := atan2(d.x, d.z)
	var pitch := -atan2(d.y, horiz)
	var rot := Vector3(rad_to_deg(pitch), rad_to_deg(yaw), 0.0)
	var sink := Vector3(0.0, STAIR_SINK, 0.0)
	_solid_box(Vector3(width, 0.3, length + 0.6), foot + d * 0.5 - d.normalized() * 0.3 - sink, rot, mat)   # run 0.6 m on into the floor: no lip at the foot
	var n := int(ceil(horiz / 0.34))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	for k in n:
		var t := (float(k) + 0.5) / float(n)
		_deco(Vector3(width, 0.12, horiz / float(n) * 0.98), foot + d * t + Vector3(0.0, 0.09, 0.0) - sink, mat,
			Vector3(0.0, rad_to_deg(yaw), 0.0))
	for s in [1.0, -1.0]:
		var off: Vector3 = side * float(s) * (width * 0.5 - 0.12)
		_deco(Vector3(0.16, 0.14, length + 0.4), foot + d * 0.5 + off + Vector3(0.0, 1.05, 0.0), rail_mat, rot)
		var posts := int(ceil(length / 1.6))
		for k in posts + 1:
			var t := float(k) / float(posts)
			_deco_cyl(0.06, 1.0, foot + d * t + off + Vector3(0.0, 0.55, 0.0), rail_mat)
		_deco(Vector3(0.36, 1.3, 0.36), foot + d * 1.0 + off + Vector3(0.0, 0.65, 0.0), rail_mat)   # newel

# Solid masonry under a flight, stepped up under its slab, so nothing walks in
# under the low end of it (a soldier stands 2.4 m and more: under a slab lower
# than that he wedges for good).
func _stair_base(foot: Vector3, top: Vector3, width: float, mat: StandardMaterial3D) -> void:
	var d := top - foot
	var n := 8
	for i in range(1, n):
		var t0 := float(i) / float(n)
		var h := d.y * t0 - 0.25
		if h <= 0.05:
			continue                                  # (under a short flight's low end: nothing to fill)
		var c := foot + Vector3(d.x, 0.0, d.z) * ((float(i) + 0.5) / float(n))
		_add_box(Vector3(width - 0.1, h, Vector2(d.x, d.z).length() / float(n) + 0.02), Vector3(c.x, foot.y + h * 0.5, c.z), mat, atan2(d.x, d.z))

# An iron wheel of candles on a chain, with a warm light in it reaching `reach`.
# You can land on one (2026-11-16, asked for: a sprinting double jump off the
# triforium carries you onto the nave's): its wheel is solid, on a body of its
# own outside the navmesh, so the garrison never takes it for a floor.
func _chandelier(pos: Vector3, chain_top: float, reach := 19.0) -> void:
	var wheel := StaticBody3D.new()
	var ws := CollisionShape3D.new()
	var wc := CylinderShape3D.new()
	Build.props(wc, {radius = 1.72, height = 1.2})      # (deep, though its top is the wheel: thin, a fall from the triforium went straight through it)
	ws.shape = wc
	wheel.add_child(ws)
	wheel.position = pos + Vector3(0.0, -0.35, 0.0)
	add_child(wheel)
	var iron := _surf(Color(0.07, 0.07, 0.08), 0.55, 0.65, 0.5)
	# a hoop, not a disc: from below (which is how it is mostly seen) a disc is
	# a black plate, a hoop with spokes and three chains up to a collar is a wheel
	var collar := pos + Vector3(0.0, 2.2, 0.0)
	_deco_cyl(0.045, chain_top - collar.y, Vector3(pos.x, (chain_top + collar.y) * 0.5, pos.z), iron)
	_deco_cyl(0.16, 0.3, collar, iron)
	var hoop := MeshInstance3D.new()
	var tm := TorusMesh.new()
	Build.props(tm, {inner_radius = 1.40, outer_radius = 1.72, material = iron})
	hoop.mesh = tm
	hoop.position = pos
	add_child(hoop)
	for k in 3:
		_deco(Vector3(0.08, 0.07, 3.1), pos, iron, Vector3(0.0, 60.0 * float(k), 0.0))      # spokes
		var a := TAU * float(k) / 3.0 + PI * 0.5
		var foot := pos + Vector3(cos(a) * 1.56, 0.0, sin(a) * 1.56)
		var tilt := atan2(1.56, 2.2)
		_deco_cyl(0.025, 2.7, (foot + collar) * 0.5, iron,
			Vector3(rad_to_deg(tilt), rad_to_deg(atan2(-cos(a), -sin(a))), 0.0))            # chains
	_deco_cyl(0.22, 0.5, pos + Vector3(0.0, 0.2, 0.0), iron)                                 # hub
	for k in 10:
		var a := TAU * float(k) / 10.0
		var c := pos + Vector3(cos(a) * 1.55, 0.0, sin(a) * 1.55)
		_deco_cyl(0.06, 0.34, c + Vector3(0.0, 0.24, 0.0), _cathedral_wax())
		_flame(c + Vector3(0.0, 0.48, 0.0), 0.06)
	_omni(pos + Vector3(0.0, 0.7, 0.0), Color(1.0, 0.70, 0.36), reach, 1.7 * reach / 19.0)

func _cathedral_wax() -> StandardMaterial3D:
	if not _cath_mats.has("wax"):          # (one material: the batch merges every candle into one mesh)
		_cath_mats["wax"] = Build.mat({albedo_color = Color(0.86, 0.80, 0.62), roughness = 0.6})
	return _cath_mats["wax"]


# The transept: the cross-arms that make the plan cruciform instead of a corridor.
# Gameplay-wise this is the point — the nave was one ~100 m firing lane with no
# way out sideways, so you ate the whole length of it. Now the hall opens east and
# west at the crossing into two covered arms, and the crossing corners become
# massive tower piers that finally break the end-to-end sightline.
func _cathedral_transept(stone: StandardMaterial3D, stone2: StandardMaterial3D, floor_mat: StandardMaterial3D, marble: StandardMaterial3D) -> void:
	var arm_col := [Color(0.85, 0.16, 0.2), Color(0.16, 0.36, 0.88)]
	# the arms' vault: the nave's pitch over the arm's narrower span, ridge along x
	var pitch := 42.0
	var half := 12.0 * CATH_W                       # half the arm's width
	var eave := 24.0 * CATH_H
	var rise := half * tan(deg_to_rad(pitch))       # 14.0
	var ridge := eave + rise
	var slope := half / cos(deg_to_rad(pitch))
	var mid := 6.0 * CATH_W                         # the arm's centre line
	for i in 2:
		var sx: float = 1.0 if i == 0 else -1.0
		# shell of the arm: interior x 28.6..59.8, z -7.8..23.4, the nave's walls
		_add_box(_cf(Vector3(24.0, 1.0, 24.0)), _cf(Vector3(sx * 34.0, -0.5, 6.0)), floor_mat, 0.0)
		for side in [-1.0, 1.0]:
			var c := Vector3(sx * 34.5 * CATH_W, eave + rise * 0.5, mid + side * half * 0.5)
			_add_box3(Vector3(25.0 * CATH_W, 1.0, slope), c, Vector3(side * pitch, 0.0, 0.0), stone2)
			var under := Vector3(0.0, -cos(deg_to_rad(side * pitch)), -sin(deg_to_rad(side * pitch)))
			for rx in [28.0, 41.0]:
				_deco(Vector3(0.9, 0.6, slope), Vector3(sx * rx * CATH_W, c.y, c.z) + under * 0.8, marble, Vector3(side * pitch, 0.0, 0.0))   # ribs
		_add_box(Vector3(2.0 * CATH_W, rise + 1.5, 26.0 * CATH_W), Vector3(sx * 47.0 * CATH_W, eave + (rise + 1.5) * 0.5, mid), stone, 0.0)   # gable, end wall
		_add_box(Vector3(2.0 * CATH_W, rise + 1.5, 26.0 * CATH_W), Vector3(sx * 21.0 * CATH_W, eave + (rise + 1.5) * 0.5, mid), stone, 0.0)   # gable, nave side
		_deco(Vector3(25.0 * CATH_W, 1.2, 0.9), Vector3(sx * 34.5 * CATH_W, ridge - 0.45, mid), marble)                                          # ridge beam
		_add_box(_cw(Vector3(2.0, 24.0, 26.0)), _cw(Vector3(sx * 47.0, 12.0, 6.0)), stone, 0.0)    # end wall
		if sx > 0.0:
			# (the offices' other door: _cathedral_offices)
			var wt := 2.0 * CATH_W
			var wh := 24.0 * CATH_H
			var d0 := CATH_DOOR_X - CATH_DOOR_W * 0.5
			var d1 := CATH_DOOR_X + CATH_DOOR_W * 0.5
			_add_box(Vector3(d0 - 22.0 * CATH_W, wh, wt), Vector3((d0 + 22.0 * CATH_W) * 0.5, wh * 0.5, -7.0 * CATH_W), stone, 0.0)
			_add_box(Vector3(47.0 * CATH_W - d1, wh, wt), Vector3((d1 + 47.0 * CATH_W) * 0.5, wh * 0.5, -7.0 * CATH_W), stone, 0.0)
			_add_box(Vector3(CATH_DOOR_W, wh - CATH_DOOR_H, wt), Vector3(CATH_DOOR_X, (wh + CATH_DOOR_H) * 0.5, -7.0 * CATH_W), stone, 0.0)
		else:
			_add_box(_cw(Vector3(25.0, 24.0, 2.0)), _cw(Vector3(sx * 34.5, 12.0, -7.0)), stone, 0.0)   # south wall
		_add_box(_cw(Vector3(25.0, 24.0, 2.0)), _cw(Vector3(sx * 34.5, 12.0, 19.0)), stone, 0.0)   # north wall
		# the arm's great window: its light source, its landmark, and the thing you
		# navigate toward when you break out of the nave
		var col: Color = arm_col[i]
		var pal: Array = GLASS_PALETTES[0] if i == 0 else GLASS_PALETTES[1]
		var gtex := Tex.stained(2200 + i * 91, pal, 320, 1.18, 3, 3)
		_pane_quad(Vector2(13.0 * CATH_W, 11.0 * CATH_H), _cw(Vector3(sx * 45.85, 13.5, 6.0)), _glass_mat(gtex), -sx * PI * 0.5)
		_cath_window_head(Vector3(sx * (45.85 * CATH_W - 0.3), 25.3, -0.5 * CATH_W), Vector3(sx * (45.85 * CATH_W - 0.3), 25.3, 12.5 * CATH_W), 7.2, 0.7, stone, 0.5)
		# the arm's great window fires straight back down the arm toward the
		# crossing, so the beam is the thing you see from the nave and walk into
		_glass_shaft(_cw(Vector3(sx * 45.0, 16.0, 6.0)), _cf(Vector3(sx * 31.0, 0.0, 6.0)),
			GLASS_TINTS[0] if i == 0 else GLASS_TINTS[1], gtex, 14.0, 46.0, 12.0)
		# light the arm down its whole length, or it reads as a black pocket you
		# never want to enter — the point is that it's an inviting second street
		for lx in [24.0, 32.0, 40.0]:
			_omni(Vector3(sx * lx * CATH_W, 14.0, mid), col.lerp(Color(1.0, 0.9, 0.75), 0.55), 34.0, 3.1)
		# chapel at the arm end: a small altar on a step, flanked by braziers
		_add_box(Vector3(10.0 * CATH_W, 0.5, 9.0 * CATH_W), _cf(Vector3(sx * 40.5, 0.25, 6.0)), marble, 0.0)
		_add_box(Vector3(3.6, 2.2, 2.2), _cf(Vector3(sx * 43.0, 1.6, 6.0)), stone)
		for bz in [0.0, 12.0]:
			_brazier(_cf(Vector3(sx * 37.5, 0.6, bz)), 1.0)
		# tomb chests + a pierced screen: hard cover so the arm is a fight, not a pocket
		_add_box(Vector3(2.4, 1.5, 5.0), _cf(Vector3(sx * 28.0, 0.75, -1.0)), stone2)
		_add_box(Vector3(2.4, 1.5, 5.0), _cf(Vector3(sx * 30.0, 0.75, 13.0)), stone2)
		_add_box(Vector3(5.0, 1.5, 2.4), _cf(Vector3(sx * 32.5, 0.75, 9.0)), stone2)
		_add_box(Vector3(0.6, 4.0, 7.0), _cf(Vector3(sx * 24.5, 2.0, 14.0)), marble, 0.0)
		# the nave gallery carries straight on into the arm, so the high ground
		# flows sideways too instead of dead-ending at the wall
		_add_box(Vector3(26.0 * CATH_W, 1.0, 4.0 * CATH_W), Vector3(sx * 32.5 * CATH_W, CATH_GAL - 0.5, 15.5 * CATH_W), stone2, 0.0)
		_add_box(Vector3(26.0 * CATH_W, 1.3, 0.5), Vector3(sx * 32.5 * CATH_W, CATH_GAL + 0.35, 13.5 * CATH_W - 0.2), marble, 0.0)
	# crossing piers: four massive tower piers at the corners of the crossing
	for sx in [1.0, -1.0]:
		for pz in [-6.0, 18.0]:
			var at := _cf(Vector3(sx * 10.0, 0.0, pz))
			_static_cyl(2.2 * CATH_W, 22.0 * CATH_H, at + Vector3(0.0, 11.0 * CATH_H, 0.0), stone)
			_add_box(Vector3(5.4 * CATH_W, 1.2, 5.4 * CATH_W), at + Vector3(0.0, 0.6, 0.0), marble)
			_add_box(Vector3(5.4 * CATH_W, 1.2 * CATH_H, 5.4 * CATH_W), at + Vector3(0.0, 21.4 * CATH_H, 0.0), stone2)

# The high altar. This is the thing the whole hall points at, so it gets built
# like a piece of furniture rather than a block: a moulded plinth, a porphyry
# frontal between colonnettes, an overhanging mensa under a cloth with a gold
# orphrey, a gradine of candles, a standing cross, and behind it a carved
# reredos of five canopied niches with a saint in each.
#
# Only the plinth, frontal, mensa and reredos wall are solid. Everything else is
# collisionless trim, which keeps the navmesh on the dais one clean surface
# instead of a maze of half-metre obstacles.
func _cathedral_altar(mats: Dictionary) -> void:
	var stone: StandardMaterial3D = mats["stone"]
	var stone2: StandardMaterial3D = mats["stone2"]
	var marble: StandardMaterial3D = mats["marble"]
	var porphyry: StandardMaterial3D = mats["porphyry"]
	var gold: StandardMaterial3D = mats["gold"]
	var shadow: StandardMaterial3D = mats["shadow"]
	var az := 48.5 * CATH_W  # altar centre; the dais deck is y 1.5

	# ---- the altar ------------------------------------------------------
	_add_box(Vector3(4.4, 0.25, 2.60), Vector3(0.0, 1.625, az), marble, 0.0)   # plinth
	_add_box(Vector3(3.6, 1.15, 1.90), Vector3(0.0, 2.325, az), porphyry, 0.0) # frontal
	_add_box(Vector3(4.6, 0.22, 2.80), Vector3(0.0, 3.010, az), marble, 0.0)   # mensa
	_deco(Vector3(4.5, 0.06, 2.70), Vector3(0.0, 1.780, az), gold)                    # plinth fillet
	for sx in [1.0, -1.0]:
		for sz in [1.0, -1.0]:
			_deco_cyl(0.115, 1.15, Vector3(sx * 1.72, 2.325, az + sz * 0.90), marble)
	# carved frontal panel, proud of the porphyry
	_deco(Vector3(2.30, 0.78, 0.07), Vector3(0.0, 2.36, az - 0.98), gold)
	_deco(Vector3(2.06, 0.58, 0.05), Vector3(0.0, 2.36, az - 1.01), porphyry)
	# altar cloth falling over the front and sides, with its orphrey band
	_deco(Vector3(4.74, 0.62, 2.92), Vector3(0.0, 2.83, az), _cathedral_cloth())
	_deco(Vector3(4.78, 0.13, 2.96), Vector3(0.0, 2.66, az), gold)
	# gradine: the shelf the candles stand on
	_deco(Vector3(3.20, 0.20, 0.50), Vector3(0.0, 3.22, az + 0.95), marble)
	for i in 6:
		var cx := (float(i) - 2.5) * 0.58
		_deco_cyl(0.055, 0.46, Vector3(cx, 3.55, az + 0.95), gold)
		_deco_cyl(0.11, 0.05, Vector3(cx, 3.34, az + 0.95), gold)
		_flame(Vector3(cx, 3.82, az + 0.95), 0.075)
	# standing cross
	_deco(Vector3(0.14, 1.55, 0.14), Vector3(0.0, 4.10, az + 1.25), gold)
	_deco(Vector3(0.88, 0.14, 0.14), Vector3(0.0, 4.52, az + 1.25), gold)
	_deco(Vector3(0.30, 0.30, 0.18), Vector3(0.0, 4.52, az + 1.25), gold)
	# two standing candle stands flanking it
	for sx in [1.0, -1.0]:
		_deco_cyl(0.42, 0.10, Vector3(sx * 3.6, 1.55, az), marble)
		_deco_cyl(0.09, 2.10, Vector3(sx * 3.6, 2.65, az), gold)
		_deco_cyl(0.22, 0.10, Vector3(sx * 3.6, 3.75, az), gold)
		_flame(Vector3(sx * 3.6, 3.95, az), 0.10)
	_omni(Vector3(0.0, 3.9, az), Color(1.0, 0.76, 0.42), 13.0, 2.6)

	# ---- the reredos ----------------------------------------------------
	var rz := 53.0 * CATH_W - 0.6   # against the apse wall
	_add_box(Vector3(13.0, 1.20, 0.60), Vector3(0.0, 2.10, rz), stone2, 0.0)
	_add_box(Vector3(13.0, 3.00, 0.60), Vector3(0.0, 4.20, rz), stone, 0.0)
	for i in 5:
		var nx := (float(i) - 2.0) * 2.35
		_deco(Vector3(1.42, 2.45, 0.30), Vector3(nx, 4.05, rz - 0.20), shadow)   # the recess
		_deco(Vector3(1.06, 0.40, 0.26), Vector3(nx, 5.32, rz - 0.22), shadow)   # its pointed head
		_statue(Vector3(nx, 2.82, rz - 0.26), marble, gold)
		for sx in [1.0, -1.0]:
			_deco_cyl(0.085, 2.60, Vector3(nx + sx * 0.86, 4.10, rz - 0.32), marble)
	# cornice over the arcade, with crockets along the top
	_deco(Vector3(13.4, 0.34, 0.90), Vector3(0.0, 5.86, rz - 0.10), marble)
	_deco(Vector3(12.8, 0.16, 0.74), Vector3(0.0, 5.64, rz - 0.08), gold)
	for i in 13:
		_deco(Vector3(0.22, 0.30, 0.22), Vector3((float(i) - 6.0) * 1.0, 6.18, rz - 0.10),
			gold, Vector3(0.0, 45.0, 0.0))
	# sanctuary lamp hanging over the altar
	_deco_cyl(0.035, 4.20, Vector3(0.0, 8.40, az), gold)
	_deco_cyl(0.30, 0.42, Vector3(0.0, 6.10, az), gold)
	_flame(Vector3(0.0, 6.05, az), 0.13)
	_omni(Vector3(0.0, 6.0, az), Color(1.0, 0.62, 0.30), 11.0, 2.0)

	# ---- the altar rail, with a gap on the centre line -------------------
	var railz := 40.0 * CATH_W
	for sx in [1.0, -1.0]:
		_deco(Vector3(8.0 * CATH_W, 0.16, 0.26), Vector3(sx * 5.6 * CATH_W, 2.36, railz), marble)
		_deco(Vector3(8.0 * CATH_W, 0.10, 0.34), Vector3(sx * 5.6 * CATH_W, 1.60, railz), marble)
		for i in 10:
			_deco_cyl(0.075, 0.68, Vector3(sx * (1.9 * CATH_W + float(i) * 0.98), 1.94, railz), marble)
		_deco_cyl(0.16, 0.92, Vector3(sx * 9.5 * CATH_W, 2.01, railz), marble)

# A small tongue of flame: unshaded so it reads as a light source rather than a
# lit object. Cheap enough to scatter a dozen of them around the sanctuary.
func _flame(pos: Vector3, r: float) -> void:
	var m := StandardMaterial3D.new()
	Build.props(m, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(1.0, 0.86, 0.52),
		emission_enabled = true, emission = Color(1.0, 0.72, 0.34), emission_energy_multiplier = 3.0,
	})
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	Build.props(sm, {radius = r, height = r * 3.0, radial_segments = 8, rings = 5, material = m})
	Build.props(mi, {mesh = sm, position = pos, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	add_child(mi)

# A carved saint for a reredos niche: plinth, robe falling to a wide hem,
# shoulders, head and a gilt halo. Small and always in shadow, so it is built
# from silhouette rather than detail.
func _statue(base: Vector3, stone_mat: StandardMaterial3D, gold: StandardMaterial3D, yaw_deg := 0.0) -> void:
	var yaw := Vector3(0.0, yaw_deg, 0.0)
	var back := Vector3(-0.13 * sin(deg_to_rad(yaw_deg)), 0.0, -0.13 * cos(deg_to_rad(yaw_deg)))   # the halo sits behind the head
	_deco(Vector3(0.62, 0.16, 0.34), base, stone_mat, yaw)
	_deco_cyl(0.30, 0.78, base + Vector3(0.0, 0.47, 0.0), stone_mat)     # hem
	_deco_cyl(0.23, 0.52, base + Vector3(0.0, 1.10, 0.0), stone_mat)     # waist
	_deco(Vector3(0.46, 0.30, 0.28), base + Vector3(0.0, 1.48, 0.0), stone_mat, yaw)   # shoulders
	_deco_cyl(0.105, 0.24, base + Vector3(0.0, 1.74, 0.0), stone_mat)    # head
	_deco_cyl(0.185, 0.04, base + Vector3(0.0, 1.80, 0.0) + back, gold, Vector3(90.0, yaw_deg, 0.0))

# Tall stained-glass windows set into the side walls above the galleries, plus a
# rose window over the doors — each an emissive translucent pane spilling coloured
# light into the nave.
# Jewel tones rather than primaries. Pot-metal glass is deep and slightly
# impure; saturated pure hues are what made the old panes read as plastic.
const GLASS_PALETTES := [
	[Color(0.88, 0.13, 0.17), Color(0.98, 0.40, 0.12), Color(0.95, 0.70, 0.18),
		Color(0.62, 0.10, 0.24), Color(1.00, 0.86, 0.48)],
	[Color(0.14, 0.30, 0.92), Color(0.16, 0.55, 0.95), Color(0.24, 0.74, 0.88),
		Color(0.42, 0.22, 0.82), Color(0.80, 0.90, 1.00)],
	[Color(0.98, 0.72, 0.14), Color(0.92, 0.48, 0.10), Color(0.74, 0.80, 0.18),
		Color(1.00, 0.90, 0.52), Color(0.72, 0.34, 0.09)],
	[Color(0.12, 0.62, 0.36), Color(0.20, 0.78, 0.46), Color(0.54, 0.18, 0.72),
		Color(0.74, 0.92, 0.30), Color(0.16, 0.48, 0.62)],
]
# The full range, for the two windows that carry the whole east end.
const GLASS_FULL := [
	Color(0.88, 0.13, 0.17), Color(0.14, 0.30, 0.92), Color(0.98, 0.72, 0.14),
	Color(0.12, 0.62, 0.36), Color(0.54, 0.18, 0.72), Color(0.18, 0.70, 0.90),
	Color(0.98, 0.40, 0.12), Color(1.00, 0.88, 0.52),
]

func _cathedral_cloth() -> StandardMaterial3D:
	return _tex_surf(Tex.blocks(909, Color(0.50, 0.09, 0.11), Color(0.36, 0.06, 0.08),
		3, 2, 0.10, 0.04, 0.20, 0.0), 1.6, 0.0, 0.5)
# The colour each window throws, distinct from the glass itself: a shaft carries
# the average of its panels, warmer and less saturated than any single pane.
const GLASS_TINTS := [
	Color(1.00, 0.46, 0.34), Color(0.48, 0.64, 1.00),
	Color(1.00, 0.84, 0.44), Color(0.52, 1.00, 0.62),
]

func _cathedral_windows(stone: StandardMaterial3D) -> void:
	# Four designs, each used on both sides of the nave. Baking eight unique
	# windows costs twice as long at load for a difference nobody can see from
	# the floor, since you never have two opposite lights in the same glance.
	var lancets := []
	for ci in 4:
		lancets.append(Tex.stained(977 + ci * 131, GLASS_PALETTES[ci], 256, 0.44, 2, 3))
	for sx in [1.0, -1.0]:
		var ci := 0
		for wz in [-36, -24, 24, 36]:        # (the middle of a bay each: they stood behind the pilasters)
			var tex: ImageTexture = lancets[ci]
			var hx: float = sx * (19.85 + CATH_WALL - 0.3)
			var hz: float = float(wz) * CATH_W
			_cath_window_head(Vector3(hx, 35.0, hz - 2.2 * CATH_W), Vector3(hx, 35.0, hz + 2.2 * CATH_W), 3.4, 0.5, stone)
			for js: float in [-1.0, 1.0]:
				_deco(Vector3(0.5, 12.1, 0.45), Vector3(hx, 28.95, hz + js * (2.2 * CATH_W + 0.2)), stone)   # jambs
			_deco(Vector3(0.75, 0.4, 4.4 * CATH_W + 1.0), Vector3(hx, 22.75, hz), stone)                 # sill
			_pane_quad(Vector2(4.4 * CATH_W, 9.0 * CATH_H), Vector3(sx * (19.85 + CATH_WALL), 18.0 * CATH_H, float(wz) * CATH_W), _glass_mat(tex), sx * PI * 0.5)   # (over the triforium's parapet)
			# The aim has to clear the gallery. These windows sit above a 9 m deep
			# balcony, so anything too steep lands on the balcony deck and the nave
			# never sees the shaft at all. Aimed in at the pew line, the beam passes
			# the gallery's edge 4 m above its parapet.
			_glass_shaft(Vector3(sx * (19.0 + CATH_WALL), 19.5 * CATH_H, float(wz) * CATH_W),
				_cf(Vector3(sx * 5.5, 0.0, float(wz) + 5.0)),
				GLASS_TINTS[ci % 4], tex, 11.5, 46.0, 12.0)
			ci += 1
	# ---- the great east window, over the altar ---------------------------
	# The hall already points at the altar; this is what the altar points at.
	# It is the biggest thing on the map and the first thing you see from the
	# west doors, so it gets the widest palette and the most pixels.
	var gtex := Tex.stained(4401, GLASS_FULL, 512, 1.375, 7, 4)
	var ez := 53.0 * CATH_W                    # the apse wall's face
	_pane_quad(Vector2(22.0 * CATH_W, 16.0 * CATH_H), Vector3(0.0, 14.0 * CATH_H, ez - 0.15), _glass_mat(gtex), PI)
	# Only a reveal around the opening. The texture already draws the mullions
	# and transoms, and repeating them as geometry in front of the glass just
	# doubles every bar and hides most of the window behind its own frame.
	_deco(Vector3(23.4 * CATH_W, 0.8 * CATH_H, 0.55), Vector3(0.0, 22.4 * CATH_H, ez - 0.26), stone)
	_deco(Vector3(23.4 * CATH_W, 0.8 * CATH_H, 0.55), Vector3(0.0, 5.6 * CATH_H, ez - 0.26), stone)
	for sx in [1.0, -1.0]:
		_deco(Vector3(0.8 * CATH_W, 17.6 * CATH_H, 0.55), Vector3(sx * 11.4 * CATH_W, 14.0 * CATH_H, ez - 0.26), stone)
	_cath_window_head(Vector3(-11.0 * CATH_W, 27.5, ez - 0.6), Vector3(11.0 * CATH_W, 27.5, ez - 0.6), 10.2, 0.7, stone, 0.6)   # its pointed head
	# Poured onto the sanctuary rather than straight down the nave: aimed at the
	# player you are looking into the lamp, and the window behind it washes out.
	_glass_shaft(Vector3(0.0, 18.0 * CATH_H, ez - 0.8), _cf(Vector3(0.0, 0.0, 40.0)),
		Color(1.00, 0.86, 0.60), gtex, 22.0, 46.0, 9.5, true, 0.016)

	# ---- rose window over the west doors ---------------------------------
	var rtex := Tex.rose(3301, GLASS_FULL, 352, 12, 8)
	var wz := -53.0 * CATH_W                   # the west wall's face
	var ry := 18.5 * CATH_H                   # (its foot clear over the triforium's parapet)
	var rr := 5.5 * CATH_W                     # (round: it grows with the plan)
	_pane_quad(Vector2(rr * 2.0, rr * 2.0), Vector3(0.0, ry, wz + 0.15), _glass_mat(rtex))   # in front of the wall face, not inside it
	for sx in [1.0, -1.0]:
		_deco(Vector3(0.7 * CATH_W, 12.0 * CATH_W, 0.6), Vector3(sx * (rr + 0.3 * CATH_W), ry, wz + 0.3), stone)
	_deco(Vector3(12.4 * CATH_W, 0.7 * CATH_W, 0.6), Vector3(0.0, ry + rr + 0.3 * CATH_W, wz + 0.3), stone)
	# aimed well down the nave so it passes over the choir loft lip
	_glass_shaft(Vector3(0.0, 18.1 * CATH_H, wz + 0.4), _cf(Vector3(0.0, 0.0, -28.0)),
		Color(0.92, 0.62, 0.92), rtex, 12.0, 46.0, 5.5, false, 0.022)

func _cathedral_dressing() -> void:
	var mats := _cathedral_materials()
	var stone: StandardMaterial3D = mats["stone"]
	var stone2: StandardMaterial3D = mats["stone2"]
	var marble: StandardMaterial3D = mats["marble"]
	var shadow: StandardMaterial3D = mats["shadow"]
	var gold: StandardMaterial3D = mats["gold"]
	var wood := _tex_surf(Tex.planks(640, Color(0.26, 0.16, 0.09), Color(0.08, 0.05, 0.03), 5, 1), 0.55)
	var rubble := _tex_surf(Tex.blocks(311, Color(0.31, 0.30, 0.33), Color(0.20, 0.20, 0.22),
		6, 4, 0.16, 0.10, 0.34), 0.42)
	var cloth := _cathedral_cloth()
	var iron := _surf(Color(0.07, 0.07, 0.08), 0.55, 0.65, 0.5)
	var recess: StandardMaterial3D = stone2.duplicate()
	recess.albedo_color = Color(0.40, 0.40, 0.45)
	# ---- pews: a seat on a solid base under a backrest, with carved ends and a
	# kneeler, in two blocks either side of a cloth runner down the aisle. The
	# two west rows are gone: the loft stairs come down through those bays ----
	for pz in [-22, -14, -6, 18, 26]:          # the two rows at the crossing are gone: the drop pod lands there
		for sx in [1.0, -1.0]:
			var p := _cf(Vector3(sx * 5.5, 0.0, float(pz)))
			_add_box(Vector3(6.0, 0.9, 0.6), p + Vector3(0.0, 0.45, 0.30), wood, 0.0)     # seat block
			_add_box(Vector3(6.0, 1.15, 0.12), p + Vector3(0.0, 0.575, -0.36), wood, 0.0)  # backrest
			_deco(Vector3(6.0, 0.06, 0.66), p + Vector3(0.0, 0.93, 0.30), wood)                  # seat board
			_deco(Vector3(6.0, 0.08, 0.14), p + Vector3(0.0, 1.16, -0.36), wood)                 # back rail
			for ex in [1.0, -1.0]:
				_deco(Vector3(0.12, 1.2, 1.0), p + Vector3(ex * 3.0, 0.6, 0.0), wood)            # carved end
				_deco(Vector3(0.14, 0.14, 0.14), p + Vector3(ex * 3.0, 1.27, -0.3), wood)         # finial
			_deco(Vector3(5.6, 0.10, 0.34), p + Vector3(0.0, 0.16, 0.86), wood)                  # kneeler
	_deco(Vector3(2.6 * CATH_W, 0.03, 88.0 * CATH_W), _cf(Vector3(0.0, 0.02, -6.0)), cloth)                          # aisle runner
	for sx in [1.0, -1.0]:
		_deco(Vector3(0.08, 0.035, 88.0 * CATH_W), _cf(Vector3(sx * 1.32, 0.03, -6.0)), gold)                  # its braid
	# ---- wall articulation: pilasters at every bay, a string course at the
	# gallery, a moulded cornice under the vault, blind arcading in the aisles.
	# All of it hangs on the wall face, so it moves out with the wall (CATH_WALL)
	# rather than scaling away from it ----
	for sx in [1.0, -1.0]:
		var wx: float = sx * CATH_WALL
		for oz in [-42.0, -30.0, -18.0, 30.0, 42.0]:
			var cz: float = oz * CATH_W
			_deco(Vector3(0.8, 24.0 * CATH_H, 1.6 * CATH_W), Vector3(sx * 19.6 + wx, 12.0 * CATH_H, cz), stone)   # pilaster
			_deco(Vector3(1.1, 0.55 * CATH_H, 2.0 * CATH_W), Vector3(sx * 19.5 + wx, 21.9 * CATH_H, cz), stone2)  # its capital
			_deco(Vector3(1.0, 0.3, 1.9 * CATH_W), Vector3(sx * 19.55 + wx, 0.15, cz), marble)                    # its base
			# sconce: an iron bracket and a flame on every pilaster
			_deco(Vector3(0.14, 0.5, 0.5), Vector3(sx * 19.05 + wx, 4.2, cz), iron)
			_deco_cyl(0.06, 0.3, Vector3(sx * 18.85 + wx, 4.55, cz), _cathedral_wax())
			_flame(Vector3(sx * 18.85 + wx, 4.78, cz), 0.07)
		# blind arcading between the pilasters under the galleries: three niches
		# a bay, each with a saint on a corbel, between colonnettes under a hood
		for oz in [-36.0, -24.0, 36.0]:
			if sx > 0.0 and oz == -24.0:
				continue                       # (the door to the church offices is in this bay)
			var cz: float = oz * CATH_W
			for k in 3:
				var nz: float = cz + (float(k) - 1.0) * 2.0
				_deco(Vector3(0.22, 3.6, 1.7), Vector3(sx * 19.86 + wx, 3.0, nz), recess)              # niche back
				_deco(Vector3(0.5, 0.22, 0.9), Vector3(sx * 19.62 + wx, 1.2, nz), stone2)              # corbel
				_statue(Vector3(sx * 19.6 + wx, 1.31, nz), stone2, gold, 90.0 * sx)
			for k in 4:
				_deco_cyl(0.20, 3.6, Vector3(sx * 19.7 + wx, 3.0, cz + (float(k) - 1.5) * 2.0), marble)   # colonnettes
			_deco(Vector3(0.3, 0.45, 6.6), Vector3(sx * 19.72 + wx, 4.95, cz), stone2)               # hood
		_deco(Vector3(0.5, 0.5, 108.0 * CATH_W), Vector3(sx * 19.75 + wx, CATH_GAL + 1.5, 0.0), stone2)   # string course
		_deco(Vector3(0.5, 0.5, 108.0 * CATH_W), Vector3(sx * 19.75 + wx, CATH_TRI + 1.5, 0.0), stone2)   # ...and one at the triforium
	# ---- pulpit: a stone drum with a parapet and its own little stair, tucked
	# under the north gallery by the crossing ----
	var pp := _cf(Vector3(13.2, 0.0, -20.0))
	_static_cyl(1.05, 2.2, pp + Vector3(0.0, 1.1, 0.0), stone)
	_deco_cyl(1.25, 0.9, pp + Vector3(0.0, 2.55, 0.0), marble)
	_deco_cyl(1.05, 0.95, pp + Vector3(0.0, 2.55, 0.0), shadow)
	_deco(Vector3(1.4, 0.1, 0.9), pp + Vector3(0.0, 3.0, -1.1), wood)                          # book rest
	_deco_cyl(0.06, 4.5, pp + Vector3(0.0, 4.0, 0.0), iron)
	_deco_cyl(1.5, 0.2, pp + Vector3(0.0, 5.2, 0.0), wood)                                      # sounding board
	_stair(pp + Vector3(3.6, 0.0, 0.0), pp + Vector3(1.2, 2.2, 0.0), 1.0, stone, marble)   # (up from the aisle: it stands in an arch of the gallery's arcade now)
	# ---- candle stands on the crossing piers and lecterns at the chancel ----
	for oc in [Vector3(-8.0, 0.0, -9.0), Vector3(8.0, 0.0, -9.0), Vector3(-8.0, 0.0, 21.0), Vector3(8.0, 0.0, 21.0)]:
		var c := _cf(oc)
		_deco_cyl(0.32, 0.12, c + Vector3(0.0, 0.06, 0.0), iron)
		_deco_cyl(0.05, 1.7, c + Vector3(0.0, 0.95, 0.0), iron)
		_deco_cyl(0.22, 0.08, c + Vector3(0.0, 1.8, 0.0), iron)
		for k in 5:
			var a := TAU * float(k) / 5.0
			_deco_cyl(0.035, 0.22, c + Vector3(cos(a) * 0.16, 1.95, sin(a) * 0.16), _cathedral_wax())
			_flame(c + Vector3(cos(a) * 0.16, 2.1, sin(a) * 0.16), 0.045)
	# candle clusters casting warm light up the aisle
	for cz in [-30.0, -8.0, 14.0, 34.0]:
		_brazier(_cf(Vector3(0.0, 0.0, cz)), 0.65)
	# fallen masonry (cover) where the vault has cracked
	for r in [Vector3(-7, 0, -22), Vector3(8, 0, 8), Vector3(-6, 0, 28), Vector3(7, 0, -6)]:
		_rock_cluster(_cf(r), 1.6, rubble)
	# hanging banners down the inner column line, on gilt rods with tassels
	for obz in [-30.0, -6.0, 18.0]:
		var bz: float = obz * CATH_W
		for sx in [1.0, -1.0]:
			var bx: float = sx * 8.6 * CATH_W
			_deco(Vector3(0.1, 6.0 * CATH_H, 1.6 * CATH_W), Vector3(bx, 12.0 * CATH_H, bz), cloth)
			_deco_cyl(0.05, 2.0 * CATH_W, Vector3(bx, 15.05 * CATH_H, bz), gold, Vector3(90, 0, 0))
			_deco(Vector3(0.12, 0.5 * CATH_H, 1.7 * CATH_W), Vector3(bx, 9.0 * CATH_H - 0.2, bz), gold)
			for tz in [-0.6, 0.0, 0.6]:
				_deco_cyl(0.04, 0.5, Vector3(bx, 9.0 * CATH_H - 0.85, bz + tz * CATH_W), gold)

# ---- the cathedral's curves, and what stands on them ----
# What took the map from boxes to a building (2026-11-16, asked for: it read as
# "blocky and quake mappy", the raised platforms most of all). Pointed arches
# are real curved meshes (_arch_rib a moulded band round an opening, _arch_wall
# a wall with the opening cut in it, so it can carry a deck), merged with the
# rest of the stone (the whole map is one FortKit batch now, so every block is
# chamfered); and everything that used to float is carried on them: the
# galleries and the loft on arcades of piers, the long flights on arches, the
# triforium on an arcade standing on the galleries, the passages on brackets,
# the vault on arches from column to column.

static var _arch_meshes := {}

# A pointed arch's inner line: from its springing at (s, 0) over the crown at
# (0, rise) to (-s, 0) (or, `half`, only as far as the crown), `n` steps a
# side; and at each point the way out of the opening. It stands upright off its
# springing and comes to a point, whatever its proportions.
static func _arch_line(s: float, rise: float, n: int, half := false) -> Array:
	var pts := PackedVector2Array()
	var c := Vector2(s, rise * 0.62)
	for i in n + 1:
		var t := float(i) / float(n)
		pts.append(Vector2(s, 0.0).lerp(c, t).lerp(c.lerp(Vector2(0.0, rise), t), t))
	if not half:
		for i in range(n - 1, -1, -1):
			pts.append(Vector2(-pts[i].x, pts[i].y))
	var out := PackedVector2Array()
	for i in pts.size():
		var d := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		out.append(Vector2(d.y, -d.x).normalized())
	return [pts, out]

# A four-cornered face with a normal at each corner, wound so it is drawn from
# the side its normals stand on.
static func _face(st: SurfaceTool, p: Array, n: Array) -> void:
	var avg: Vector3 = (n[0] as Vector3) + (n[1] as Vector3) + (n[2] as Vector3) + (n[3] as Vector3)
	var order := [0, 1, 2, 0, 2, 3]
	if ((p[1] as Vector3) - (p[0] as Vector3)).cross((p[2] as Vector3) - (p[0] as Vector3)).dot(avg) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for i: int in order:
		st.set_normal((n[i] as Vector3).normalized())
		st.add_vertex(p[i])

static func _face_flat(st: SurfaceTool, p: Array, n: Vector3) -> void:
	_face(st, p, [n, n, n, n])

# The arch as a rib: a band `ring` thick and `depth` deep round the opening
# (x along the span, y up, z through it).
static func _arch_rib(s: float, rise: float, ring: float, depth: float, n := 9, half := false) -> ArrayMesh:
	var key := "r|%.2f|%.2f|%.2f|%.2f|%d|%s" % [s, rise, ring, depth, n, half]
	if _arch_meshes.has(key):
		return _arch_meshes[key]
	var line := _arch_line(s, rise, n, half)
	var pts: PackedVector2Array = line[0]
	var nor: PackedVector2Array = line[1]
	var f := Vector3(0.0, 0.0, depth * 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var n0 := Vector3(nor[i].x, nor[i].y, 0.0)
		var n1 := Vector3(nor[i + 1].x, nor[i + 1].y, 0.0)
		var p0 := Vector3(pts[i].x, pts[i].y, 0.0)
		var p1 := Vector3(pts[i + 1].x, pts[i + 1].y, 0.0)
		var q0 := p0 + n0 * ring
		var q1 := p1 + n1 * ring
		_face(st, [p0 - f, p1 - f, p1 + f, p0 + f], [-n0, -n1, -n1, -n0])
		_face(st, [q0 - f, q1 - f, q1 + f, q0 + f], [n0, n1, n1, n0])
		_face_flat(st, [p0 + f, p1 + f, q1 + f, q0 + f], Vector3.BACK)
		_face_flat(st, [p0 - f, p1 - f, q1 - f, q0 - f], Vector3.FORWARD)
	if half:
		var pl := Vector3(pts[pts.size() - 1].x, pts[pts.size() - 1].y, 0.0)
		var ql := pl + Vector3(nor[nor.size() - 1].x, nor[nor.size() - 1].y, 0.0) * ring
		_face_flat(st, [pl - f, pl + f, ql + f, ql - f], Vector3.LEFT)
	st.index()
	var am := st.commit()
	_arch_meshes[key] = am
	return am

# The arch as a wall with the opening cut in it: from the inner line up to a
# top `ta` over the springing at its -x end and `tb` at its +x end (a level top
# under a deck, a raking one under a flight of stairs).
static func _arch_wall(s: float, rise: float, ta: float, tb: float, depth: float, n := 9) -> ArrayMesh:
	var key := "w|%.2f|%.2f|%.2f|%.2f|%.2f|%d" % [s, rise, ta, tb, depth, n]
	if _arch_meshes.has(key):
		return _arch_meshes[key]
	var line := _arch_line(s, rise, n)
	var pts: PackedVector2Array = line[0]
	var nor: PackedVector2Array = line[1]
	var hz := depth * 0.5
	var f := Vector3(0.0, 0.0, hz)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var n0 := Vector3(nor[i].x, nor[i].y, 0.0)
		var n1 := Vector3(nor[i + 1].x, nor[i + 1].y, 0.0)
		var p0 := Vector3(pts[i].x, pts[i].y, 0.0)
		var p1 := Vector3(pts[i + 1].x, pts[i + 1].y, 0.0)
		var t0 := Vector3(p0.x, lerpf(ta, tb, (p0.x + s) / (2.0 * s)), 0.0)
		var t1 := Vector3(p1.x, lerpf(ta, tb, (p1.x + s) / (2.0 * s)), 0.0)
		_face(st, [p0 - f, p1 - f, p1 + f, p0 + f], [-n0, -n1, -n1, -n0])
		_face_flat(st, [p0 + f, p1 + f, t1 + f, t0 + f], Vector3.BACK)
		_face_flat(st, [p0 - f, p1 - f, t1 - f, t0 - f], Vector3.FORWARD)
		_face_flat(st, [t0 - f, t1 - f, t1 + f, t0 + f], Vector3.UP)
	_face_flat(st, [Vector3(s, 0.0, -hz), Vector3(s, 0.0, hz), Vector3(s, tb, hz), Vector3(s, tb, -hz)], Vector3.RIGHT)
	_face_flat(st, [Vector3(-s, 0.0, -hz), Vector3(-s, 0.0, hz), Vector3(-s, ta, hz), Vector3(-s, ta, -hz)], Vector3.LEFT)
	st.index()
	var am := st.commit()
	_arch_meshes[key] = am
	return am

# A finished mesh as trim: into the batch while one is building, its own node if not.
func _cath_mesh(mesh: ArrayMesh, xf: Transform3D, mat: Material) -> void:
	if _fk != null:
		_fk.arrays(mesh.surface_get_arrays(0), xf, mat, false)
		return
	var mi := MeshInstance3D.new()
	Build.props(mi, {mesh = mesh, transform = xf, material_override = mat, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	add_child(mi)

# An arch from `a` to `b`: its springing points, level, in the middle of its
# `depth`. Given `ta` and `tb` it is a wall up to those heights over the
# springing at each end; given `ring`, a moulded band of `ring_mat` round the
# opening (alone it is a rib; on a wall it stands a little proud of it).
func _cath_arch(a: Vector3, b: Vector3, rise: float, depth: float, mat: Material, ta := -1.0, tb := -1.0,
		ring := 0.0, ring_mat: Material = null, n := 9) -> void:
	var u := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var s := u.length() * 0.5
	u = u.normalized()
	var xf := Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)), Vector3((a.x + b.x) * 0.5, a.y, (a.z + b.z) * 0.5))
	if ta >= 0.0:
		_cath_mesh(_arch_wall(s, rise, ta, tb, depth, n), xf, mat)
	if ring > 0.0:
		var proud := 0.24 if ta >= 0.0 else 0.0
		_cath_mesh(_arch_rib(s - 0.04, rise - 0.04, ring, depth + proud, n), xf, ring_mat if ring_mat != null else mat)

# A bracket: half an arch, from its foot on a wall at `foot` up and out to `tip`.
func _cath_bracket(foot: Vector3, tip: Vector3, ring: float, depth: float, mat: Material) -> void:
	var u := Vector3(foot.x - tip.x, 0.0, foot.z - tip.z)
	var s := u.length()
	u = u.normalized()
	_cath_mesh(_arch_rib(s, tip.y - foot.y, ring, depth, 8, true),
		Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)), Vector3(tip.x, foot.y, tip.z)), mat)

# A pier: a square shaft with a colonnette on each face, a moulded base, and an
# impost for arches to spring from at `h` over its foot.
func _cath_pier(at: Vector3, h: float, half: float, stone: StandardMaterial3D, trim: StandardMaterial3D) -> void:
	_add_box(Vector3(half * 2.0, h, half * 2.0), at + Vector3(0.0, h * 0.5, 0.0), stone)
	for k in 4:
		var a := PI * 0.5 * float(k)
		_deco_cyl(0.11, h - 0.8, at + Vector3(cos(a) * half, 0.45 + (h - 0.8) * 0.5, sin(a) * half), trim)
	_deco(Vector3(half * 2.0 + 0.5, 0.3, half * 2.0 + 0.5), at + Vector3(0.0, 0.15, 0.0), trim)
	_deco(Vector3(half * 2.0 + 0.3, 0.15, half * 2.0 + 0.3), at + Vector3(0.0, 0.375, 0.0), trim)
	_deco(Vector3(half * 2.0 + 0.3, 0.2, half * 2.0 + 0.3), at + Vector3(0.0, h - 0.42, 0.0), trim)
	_deco(Vector3(half * 2.0 + 0.56, 0.24, half * 2.0 + 0.56), at + Vector3(0.0, h - 0.12, 0.0), trim)

# Blind arcading on a parapet: a row of little pointed arches in relief from
# `a` to `b` (along the foot of its face, a metre high), standing proud of it
# toward `out`. (It was a row of roundels: dots on a slab.)
func _cath_panels(a: Vector3, b: Vector3, out: Vector3, mat: Material) -> void:
	var run := b - a
	var count := maxi(1, int(run.length() / 1.3))
	var step := run / float(count)
	var u := run.normalized()
	var w := step.length()
	var up := Vector3(0.0, 0.5, 0.0)
	var bs := Basis(u, Vector3.UP, u.cross(Vector3.UP))
	for i in count + 1:
		_box_at(Vector3(0.18, 0.42, 0.1), Transform3D(bs, a + step * float(i) + out * 0.04 + Vector3(0.0, 0.3, 0.0)), mat, false, false)
		if i < count:
			var c := a + step * (float(i) + 0.5) + out * 0.04
			_cath_arch(c - u * (w * 0.5 - 0.09) + up, c + u * (w * 0.5 - 0.09) + up, 0.3, 0.1, mat, 0.42, 0.42, 0.0, null, 4)

# What a long flight stands on: solid masonry under its low end (nothing walks
# in under a slab lower than a soldier), then two arches a side, on piers, their
# tops raking with the flight.
func _cath_flight(foot: Vector3, top: Vector3, width: float, stone: StandardMaterial3D, stone2: StandardMaterial3D, trim: StandardMaterial3D) -> void:
	var d := top - foot
	var run := Vector3(d.x, 0.0, d.z)
	var length := run.length()
	var u := run / length
	var side := Vector3(u.z, 0.0, -u.x)
	var t0 := 3.6 / d.y                            # where its underside clears 3.3 m
	var n := 5
	for i in range(1, n):
		var h := d.y * t0 * float(i) / float(n) - 0.25
		var c := foot + run * (t0 * (float(i) + 0.5) / float(n))
		_add_box(Vector3(width - 0.1, h, length * t0 / float(n) + 0.02), Vector3(c.x, foot.y + h * 0.5, c.z), stone2, atan2(d.x, d.z))
	var cuts := [t0, (t0 + 1.0) * 0.5, 1.0]
	for s2: float in [1.0, -1.0]:
		var off := side * s2 * (width * 0.5 - 0.35)
		for k in 2:
			var ta: float = cuts[k]
			var tb: float = cuts[k + 1]
			var spring := d.y * ta - 1.5               # 1.2 under the slab at the pier
			var pa := foot + run * ta + off
			var pb := foot + run * tb + off
			_cath_pier(Vector3(pa.x, foot.y, pa.z), spring, 0.35, stone, trim)
			var lean := d.y * 0.35 / length
			_cath_arch(Vector3(pa.x, foot.y + spring, pa.z) + u * 0.35, Vector3(pb.x, foot.y + spring, pb.z) - u * 0.35,
				minf(2.2, 1.0 + d.y * (tb - ta) * 0.5), 0.6, stone, 1.2 + lean, 1.2 + d.y * (tb - ta) - lean, 0.25, trim)
		var pe := foot + run + off
		_cath_pier(Vector3(pe.x, foot.y, pe.z), d.y * float(cuts[1]) - 1.5, 0.35, stone, trim)

# The arcades, ribs and brackets (see above).
func _cathedral_arcades(stone: StandardMaterial3D, stone2: StandardMaterial3D, marble: StandardMaterial3D) -> void:
	var under := CATH_GAL - 1.0                    # the decks' underside
	var sp := 5.6                                  # where the arches under them spring
	var rise := 3.7
	var top := under - sp
	var edge := 12.5 * CATH_W
	var ax := edge + 0.4                           # the galleries' arcade, under their front edge
	var wall := 20.0 * CATH_W
	var west := -53.0 * CATH_W
	# ---- the galleries: a pier every half bay, three arches across the
	# transept's mouth, a rib from each pier across the aisle to the wall ----
	var pz := [-62.4, -54.6, -46.8, -39.0, -31.2, -23.4, -15.6, -7.8, 2.6, 13.0, 23.4, 31.2, 39.0, 48.6]
	for sx: float in [1.0, -1.0]:
		var x := sx * ax
		for i in pz.size():
			var z: float = pz[i]
			_cath_pier(Vector3(x, 0.0, z), sp, 0.4, stone, marble)
			var z0: float = (float(pz[i - 1]) + 0.4) if i > 0 else west
			_cath_arch(Vector3(x, sp, z0), Vector3(x, sp, z - 0.4), rise, 0.8, stone, top, top, 0.3, marble)
			if z < -7.0 or z > 23.0:
				_cath_arch(Vector3(sx * (ax + 0.4), sp, z), Vector3(sx * wall, sp, z), rise, 0.55, stone2, -1.0, -1.0, 0.45)
		_deco(Vector3(0.3, 0.3, 49.4 - west), Vector3(sx * (edge - 0.05), under - 0.15, (west + 49.4) * 0.5), marble)   # the course the deck sits on
		_cath_panels(Vector3(sx * edge, CATH_GAL, -53.0), Vector3(sx * edge, CATH_GAL, 49.2), Vector3(-sx, 0.0, 0.0), marble)
	# ---- the loft: an arcade a little back from its lip, which stands out
	# past it on corbels; a rib from each pier back to the west wall ----
	var lz := -42.0 * CATH_W
	var lx := [-ax, -11.2, -5.7, 5.7, 11.2, ax]
	for i in range(1, lx.size()):
		if i < lx.size() - 1:
			_cath_pier(Vector3(float(lx[i]), 0.0, lz), sp, 0.4, stone, marble)
			_cath_arch(Vector3(float(lx[i]), sp, lz - 0.4), Vector3(float(lx[i]), sp, west), rise, 0.55, stone2, -1.0, -1.0, 0.45)
		_cath_arch(Vector3(float(lx[i - 1]) + 0.4, sp, lz), Vector3(float(lx[i]) - 0.4, sp, lz), rise, 0.8, stone, top, top, 0.3, marble)
	for cx in range(-15, 16, 2):
		_deco(Vector3(0.4, 0.5, 0.9), Vector3(float(cx), under - 0.25, lz + 0.85), marble)
	# ---- the triforium: an arcade standing on the galleries under its front
	# edge, a shaft every half bay (the bays' own the stouter), a rib from each
	# of those to the wall ----
	var tx := 20.85
	var tsp := CATH_GAL + 5.7
	var ttop := CATH_TRI - 1.0 - tsp
	var tz := [-62.4, -54.6, -46.8, -39.0, -31.2, -23.4, -15.6, -7.8, 0.0, 7.8, 15.6, 23.4, 31.2, 39.0, 46.8]
	for sx: float in [1.0, -1.0]:
		for i in tz.size():
			var z: float = tz[i]
			var main := i % 2 == 1
			var r := 0.35 if main else 0.26
			var at := Vector3(sx * tx, CATH_GAL, z)
			_static_cyl(r, 5.7, at + Vector3(0.0, 2.85, 0.0), stone)
			_deco_cyl(r + 0.2, 0.35, at + Vector3(0.0, 0.17, 0.0), marble)
			_deco_cyl(r + 0.26, 0.5, at + Vector3(0.0, 5.45, 0.0), stone2)
			var z0: float = (float(tz[i - 1]) + 0.3) if i > 0 else west
			_cath_arch(Vector3(sx * tx, tsp, z0), Vector3(sx * tx, tsp, z - 0.3), 3.5, 0.6, stone, ttop, ttop, 0.25, marble)
			if main:
				_cath_arch(Vector3(sx * (tx + 0.3), tsp, z), Vector3(sx * wall, tsp, z), 3.2, 0.45, stone2, -1.0, -1.0, 0.4)
		_cath_panels(Vector3(sx * 20.5, CATH_TRI, west + 4.8), Vector3(sx * 20.5, CATH_TRI, 43.8), Vector3(-sx, 0.0, 0.0), marble)
	# the passage under the rose: on brackets off the west wall
	for bx: float in [-17.0, -11.3, -5.7, 0.0, 5.7, 11.3, 17.0]:
		_cath_bracket(Vector3(bx, CATH_TRI - 4.9, west), Vector3(bx, CATH_TRI - 1.5, west + 3.9), 0.5, 0.5, stone2)
	_cath_panels(Vector3(-16.7, CATH_TRI, west + 4.5), Vector3(16.7, CATH_TRI, west + 4.5), Vector3(0.0, 0.0, 1.0), marble)
	# the arms' galleries: on brackets off their north walls
	for sx: float in [1.0, -1.0]:
		for bx: float in [30.0, 35.7, 41.4, 47.1, 52.8, 58.5]:
			_cath_bracket(Vector3(sx * bx, under - 3.9, 18.0 * CATH_W), Vector3(sx * bx, under - 0.5, 13.5 * CATH_W + 0.15), 0.5, 0.5, stone2)
		_cath_panels(Vector3(sx * 26.2, CATH_GAL, 13.5 * CATH_W - 0.45), Vector3(sx * 59.0, CATH_GAL, 13.5 * CATH_W - 0.45), Vector3(0.0, 0.0, -1.0), marble)
	# ---- the high arches: across the nave at every pair of columns, and down
	# each row from column to column (the crossing's are the great ones). An
	# impost on each crossing pier brings it up to the columns' capitals. ----
	var cap := 22.6 * CATH_H
	var cx0 := 10.0 * CATH_W
	var stops := [-53.0, -42.0, -30.0, -18.0, -6.0, 18.0, 30.0, 42.0, 53.0]   # (the old plan's numbers: walls, columns, the crossing's piers)
	var girth := func(o: float) -> float:
		return 0.0 if absf(o) > 50.0 else ((2.2 if o == -6.0 or o == 18.0 else 1.1) * CATH_W + 0.2)
	for i in range(1, stops.size() - 1):
		var o: float = stops[i]
		var g: float = girth.call(o)
		_cath_arch(Vector3(-cx0 + g, cap, o * CATH_W), Vector3(cx0 - g, cap, o * CATH_W), 13.0, 1.3, stone2, -1.0, -1.0, 1.0)
		if o == -6.0 or o == 18.0:
			for sx: float in [1.0, -1.0]:
				_deco(Vector3(4.6 * CATH_W, 1.0, 4.6 * CATH_W), Vector3(sx * cx0, cap - 0.5, o * CATH_W), marble)
	for sx: float in [1.0, -1.0]:
		for i in range(1, stops.size()):
			var o0: float = stops[i - 1]
			var o1: float = stops[i]
			_cath_arch(Vector3(sx * cx0, cap, o0 * CATH_W + float(girth.call(o0))), Vector3(sx * cx0, cap, o1 * CATH_W - float(girth.call(o1))),
				12.0 if o1 - o0 > 20.0 else 8.0, 1.2, stone2, -1.0, -1.0, 0.8)

# A window's pointed head: a wall with the arch cut in it, stood in front of
# the glass's square top, with its moulded hood. `a` and `b` are the springing
# at the window's two jambs.
func _cath_window_head(a: Vector3, b: Vector3, rise: float, over: float, stone: StandardMaterial3D, ring := 0.35) -> void:
	_cath_arch(a, b, rise, 0.5, stone, rise + over, rise + over, ring, stone)

# ---- THE CHURCH OFFICES ----
# A low wing off the south aisle (2026-11-16, asked for: "a church offices area,
# with a window which distantly shows the weather outside"), in the corner
# between the nave and the south transept, so it is a way round as well as a
# room: a door from the aisle (CATH_DOOR_Z) into the chapter office, an opening
# from that into the records room, a door from there into the transept
# (CATH_DOOR_X). Plaster and dark wood under a beamed ceiling 5 m up, lamps,
# desks, shelves: the one warm, low, human place on the map. The chapter
# office's east wall is one long mullioned window onto the garth, a walled
# churchyard open to the sky, where the run's storm really falls (weather.gd in
# its yard mode over CATH_GARTH; main._add_storm) under a sky that darkens with
# it and flashes with its lightning (_cathedral_lightning). Nobody gets out
# there: the glass stops rounds and men, and the garth is trim, not floor.
const CATH_DOOR_Z := -31.2         # the aisle door's middle (in the south aisle's wall)
const CATH_DOOR_X := 38.6          # the transept door's (in the south transept's south wall)
const CATH_DOOR_W := 3.4
const CATH_DOOR_H := 4.4
const CATH_GARTH := Vector3(67.0, 0.0, -30.0)   # the garth's middle
const CATH_GARTH_EXT := Vector2(17.5, 18.5)     # the half-size of what the rain falls on
var _cath_sky: StandardMaterial3D               # the garth's sky (lightning lights it)
var _cath_sky_col := Color(0.5, 0.5, 0.5)
var _cath_day: OmniLight3D                      # the garth's daylight
var _cath_day_e := 1.0

func _cathedral_offices(stone: StandardMaterial3D, stone2: StandardMaterial3D, marble: StandardMaterial3D) -> void:
	var plaster := _surf(Color(0.6, 0.56, 0.48), 0.92, 0.0, 0.25)
	var wood := _tex_surf(Tex.planks(640, Color(0.26, 0.16, 0.09), Color(0.08, 0.05, 0.03), 5, 1), 0.55)
	var dark := _surf(Color(0.11, 0.07, 0.045), 0.55, 0.0, 0.4)
	var steel := _surf(Color(0.2, 0.23, 0.22), 0.5, 0.6, 0.5)
	var paper := _surf(Color(0.78, 0.75, 0.66), 0.9, 0.0, 0.5)
	var x0 := 22.0 * CATH_W        # the nave wall's outer face
	var x1 := 46.6
	var z0 := -46.0
	var z1 := -8.0 * CATH_W        # the transept wall's outer face
	var zp := -24.0                # the partition between the two rooms
	var ch := 5.0
	var xm := (x0 + x1) * 0.5
	# ---- the shell ----
	_add_box(Vector3(x1 - x0 + 0.8, 1.0, -6.0 * CATH_W - z0 + 0.8), Vector3(xm + 0.4, -0.5, (z0 - 0.8 - 6.0 * CATH_W) * 0.5), wood)   # the floor (through the transept door too)
	_add_box(Vector3(x1 - x0 + 0.8, 0.6, z1 - z0 + 0.8), Vector3(xm + 0.4, ch + 0.3, (z0 - 0.8 + z1) * 0.5), stone2)                     # the roof
	_deco(Vector3(x1 - x0, 0.06, z1 - z0), Vector3(xm, ch - 0.03, (z0 + z1) * 0.5), plaster)                                                # its ceiling
	_add_box(Vector3(x1 - x0 + 0.8, ch, 0.8), Vector3(xm + 0.4, ch * 0.5, z0 - 0.4), stone)                                                 # south wall
	var w0 := -41.0                # the window: along the east wall from here...
	var w1 := -29.0                # ...to here, its sill and its head:
	var sill := 1.0
	var head := 4.0
	_add_box(Vector3(0.8, ch, w0 - z0 + 0.8), Vector3(x1 + 0.4, ch * 0.5, (z0 - 0.8 + w0) * 0.5), stone)
	_add_box(Vector3(0.8, ch, z1 - w1), Vector3(x1 + 0.4, ch * 0.5, (w1 + z1) * 0.5), stone)
	_add_box(Vector3(0.8, sill, w1 - w0), Vector3(x1 + 0.4, sill * 0.5, (w0 + w1) * 0.5), stone)
	_add_box(Vector3(0.8, ch - head, w1 - w0), Vector3(x1 + 0.4, (ch + head) * 0.5, (w0 + w1) * 0.5), stone)
	# the partition, with its opening in line with the transept door
	var o0 := CATH_DOOR_X - CATH_DOOR_W * 0.5
	var o1 := CATH_DOOR_X + CATH_DOOR_W * 0.5
	_add_box(Vector3(o0 - x0, ch, 0.5), Vector3((x0 + o0) * 0.5, ch * 0.5, zp), plaster)
	_add_box(Vector3(x1 - o1, ch, 0.5), Vector3((o1 + x1) * 0.5, ch * 0.5, zp), plaster)
	_add_box(Vector3(o1 - o0, ch - 3.6, 0.5), Vector3(CATH_DOOR_X, (ch + 3.6) * 0.5, zp), plaster)
	_deco(Vector3(o1 - o0 + 0.5, 0.3, 0.7), Vector3(CATH_DOOR_X, 3.75, zp), dark)
	# plaster inside on the stone, and a dado of dark panelling round both rooms
	for seg in [[Vector3(xm, 0.0, z0 + 0.04), Vector3(x1 - x0, 0.0, 0.08)], [Vector3(x1 - 0.04, 0.0, (z0 + w0) * 0.5), Vector3(0.08, 0.0, w0 - z0)],
			[Vector3(x1 - 0.04, 0.0, (w1 + z1) * 0.5), Vector3(0.08, 0.0, z1 - w1)],
			[Vector3(x0 + 0.04, 0.0, (z0 + CATH_DOOR_Z - 1.7) * 0.5), Vector3(0.08, 0.0, CATH_DOOR_Z - 1.7 - z0)],
			[Vector3(x0 + 0.04, 0.0, (CATH_DOOR_Z + 1.7 + z1) * 0.5), Vector3(0.08, 0.0, z1 - CATH_DOOR_Z - 1.7)],
			[Vector3((x0 + o0) * 0.5, 0.0, z1 - 0.04), Vector3(o0 - x0, 0.0, 0.08)], [Vector3((o1 + x1) * 0.5, 0.0, z1 - 0.04), Vector3(x1 - o1, 0.0, 0.08)]]:
		var c: Vector3 = seg[0]
		var sz: Vector3 = seg[1]
		_deco(Vector3(sz.x, ch, sz.z), Vector3(c.x, ch * 0.5, c.z), plaster)
		_deco(Vector3(sz.x + (0.06 if sz.x < 1.0 else 0.0), 1.3, sz.z + (0.06 if sz.z < 1.0 else 0.0)), Vector3(c.x, 0.65, c.z), dark)
		_deco(Vector3(sz.x + (0.12 if sz.x < 1.0 else 0.0), 0.08, sz.z + (0.12 if sz.z < 1.0 else 0.0)), Vector3(c.x, 1.34, c.z), dark)
	for bz in range(-44, -10, 3):
		_deco(Vector3(x1 - x0, 0.32, 0.26), Vector3(xm, ch - 0.19, float(bz)), dark)                 # the beams
	# ---- the doors: a pointed head and its hood on each face of each ----
	var dj := CATH_DOOR_W * 0.5
	for fx: float in [20.0 * CATH_W - 0.2, x0 + 0.2]:
		_cath_arch(Vector3(fx, 2.9, CATH_DOOR_Z - dj), Vector3(fx, 2.9, CATH_DOOR_Z + dj), 1.5, 0.4, stone, 2.1, 2.1, 0.3, marble)
	for fz: float in [-6.0 * CATH_W + 0.2, z1 - 0.2]:
		_cath_arch(Vector3(CATH_DOOR_X - dj, 2.9, fz), Vector3(CATH_DOOR_X + dj, 2.9, fz), 1.5, 0.4, stone, 2.1, 2.1, 0.3, marble)
	# ---- the window: six lights between stone mullions, each with its own
	# pointed head, a transom, leaded glass that stops a round ----
	var wx := x1 + 0.4
	for k in 7:
		var mz := w0 + 2.0 * float(k)
		_deco(Vector3(0.9, head - sill, 0.22), Vector3(wx, (sill + head) * 0.5, mz), marble)
		if k < 6:
			_cath_arch(Vector3(wx, head - 0.75, mz + 0.11), Vector3(wx, head - 0.75, mz + 1.89), 0.6, 0.7, stone, 0.75, 0.75, 0.1, marble, 5)
	_deco(Vector3(0.6, 0.12, w1 - w0), Vector3(wx, 2.55, (w0 + w1) * 0.5), marble)
	_deco(Vector3(1.1, 0.16, w1 - w0 + 0.4), Vector3(wx, sill + 0.02, (w0 + w1) * 0.5), marble)
	var glass := Build.mat({
		albedo_color = Color(0.62, 0.72, 0.78, 0.13), transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, roughness = 0.05,
		metallic = 0.3, cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	_pane_quad(Vector2(w1 - w0, head - sill), Vector3(wx, (sill + head) * 0.5, (w0 + w1) * 0.5), glass, PI * 0.5)
	var pane := StaticBody3D.new()
	var ps := CollisionShape3D.new()
	var pb := BoxShape3D.new()
	pb.size = Vector3(0.3, head - sill, w1 - w0)
	ps.shape = pb
	pane.add_child(ps)
	pane.position = Vector3(wx, (sill + head) * 0.5, (w0 + w1) * 0.5)
	add_child(pane)
	# ---- the chapter office: three desks to the window, shelves down two
	# walls, cabinets, a rug ----
	for dz: float in [-39.0, -35.0, -31.0]:
		_add_box(Vector3(0.95, 0.78, 1.9), Vector3(43.6, 0.39, dz), wood)
		_deco(Vector3(1.05, 0.05, 2.0), Vector3(43.6, 0.8, dz), dark)
		_deco(Vector3(0.32, 0.015, 0.44), Vector3(43.7, 0.835, dz + 0.3), paper)
		_deco(Vector3(0.3, 0.05, 0.22), Vector3(43.5, 0.85, dz - 0.45), dark)                       # a ledger
		_deco_cyl(0.07, 0.03, Vector3(43.85, 0.84, dz - 0.7), steel)                                # the lamp: its foot,
		_deco_cyl(0.012, 0.4, Vector3(43.85, 1.04, dz - 0.7), steel)                                # its stem,
		_add_cone(0.15, 0.07, 0.14, Vector3(43.85, 1.27, dz - 0.7), _cath_shade())                  # its shade
		_deco(Vector3(0.5, 0.06, 0.5), Vector3(42.55, 0.48, dz), dark)                              # the chair
		_deco(Vector3(0.06, 0.6, 0.5), Vector3(42.3, 0.8, dz), dark)
		for lx: float in [42.35, 42.75]:
			for lz: float in [-0.2, 0.2]:
				_deco(Vector3(0.05, 0.46, 0.05), Vector3(lx, 0.23, dz + lz), dark)
	_omni(Vector3(43.6, 1.6, -35.0), Color(1.0, 0.74, 0.42), 9.0, 1.5)
	_cath_shelves(Vector3(37.0, 0.0, z0 + 0.3), 14.0, 0.0, dark)
	_cath_shelves(Vector3(x0 + 0.3, 0.0, -40.0), 9.0, PI * 0.5, dark)
	for cz: float in [-24.75]:
		for cx: float in [42.4, 43.1, 43.8, 44.5, 45.2]:
			_add_box(Vector3(0.62, 1.35, 0.6), Vector3(cx, 0.675, cz - 0.1), steel)
			for dr in 3:
				_deco(Vector3(0.5, 0.36, 0.03), Vector3(cx, 0.24 + 0.42 * float(dr), cz - 0.41), _cath_drawer())
	_deco(Vector3(6.0, 0.025, 4.2), Vector3(36.5, 0.012, -36.5), _cathedral_cloth())
	# the counter you meet coming in from the aisle, and two clerks' desks pushed together in the middle of the room
	_add_box(Vector3(0.7, 1.1, 5.2), Vector3(32.8, 0.55, CATH_DOOR_Z), wood)
	_deco(Vector3(0.9, 0.06, 5.4), Vector3(32.8, 1.13, CATH_DOOR_Z), dark)
	_deco(Vector3(0.34, 0.05, 0.46), Vector3(32.8, 1.18, CATH_DOOR_Z - 1.2), dark)                 # the visitors' book
	_deco_cyl(0.06, 0.1, Vector3(32.8, 1.21, CATH_DOOR_Z + 1.5), steel)                             # the bell
	for dx: float in [-0.5, 0.5]:
		_add_box(Vector3(0.95, 0.78, 1.9), Vector3(37.0 + dx, 0.39, -41.0), wood)
		_deco(Vector3(1.05, 0.05, 2.0), Vector3(37.0 + dx, 0.8, -41.0), dark)
		_deco(Vector3(0.32, 0.015, 0.44), Vector3(37.0 + dx, 0.835, -41.0 + dx), paper)
		_deco(Vector3(0.5, 0.06, 0.5), Vector3(37.0 + dx * 3.1, 0.48, -41.0), dark)
		_deco(Vector3(0.06, 0.6, 0.5), Vector3(37.0 + dx * 3.6, 0.8, -41.0), dark)
	for lamp in [Vector3(36.5, 0.0, -36.5), Vector3(37.5, 0.0, -17.0)]:
		# a lamp hung from a beam over each room: its rod, its bowl
		_deco_cyl(0.02, 0.9, lamp + Vector3(0.0, ch - 0.45, 0.0), steel)
		_add_cone(0.5, 0.14, 0.26, lamp + Vector3(0.0, ch - 1.0, 0.0), _cath_shade())
	_omni(Vector3(36.5, 3.7, -36.5), Color(1.0, 0.8, 0.55), 15.0, 1.3)
	# ---- the records room: a long table and its benches, shelves down both walls ----
	_add_box(Vector3(4.4, 0.76, 1.3), Vector3(33.4, 0.38, -17.0), wood)
	_deco(Vector3(4.6, 0.05, 1.5), Vector3(33.4, 0.78, -17.0), dark)
	for bs: float in [-1.0, 1.0]:
		_deco(Vector3(4.0, 0.06, 0.34), Vector3(33.4, 0.46, -17.0 + bs * 1.15), dark)
		for bl: float in [-1.7, 1.7]:
			_deco(Vector3(0.08, 0.44, 0.3), Vector3(33.4 + bl, 0.22, -17.0 + bs * 1.15), dark)
	for k in 4:
		_deco(Vector3(0.3, 0.05, 0.4), Vector3(31.8 + 1.05 * float(k), 0.83, -17.0 + (0.2 if k % 2 == 0 else -0.25)), paper if k % 2 == 0 else dark)
	_cath_shelves(Vector3(x0 + 0.3, 0.0, -17.5), 10.0, PI * 0.5, dark)
	_cath_shelves(Vector3(x1 - 0.3, 0.0, -17.0), 9.0, -PI * 0.5, dark)
	_omni(Vector3(37.5, 3.7, -17.0), Color(1.0, 0.8, 0.55), 15.0, 1.3)
	_cathedral_garth(stone, stone2, marble)

var _cath_mats := {}
func _cath_shade() -> StandardMaterial3D:
	if not _cath_mats.has("shade"):
		_cath_mats["shade"] = Build.mat({albedo_color = Color(0.2, 0.4, 0.26), roughness = 0.4, emission_enabled = true,
			emission = Color(1.0, 0.72, 0.36), emission_energy_multiplier = 1.4})
	return _cath_mats["shade"]

func _cath_drawer() -> StandardMaterial3D:
	if not _cath_mats.has("drawer"):
		_cath_mats["drawer"] = _surf(Color(0.27, 0.3, 0.29), 0.45, 0.65, 0.5)
	return _cath_mats["drawer"]

# A run of bookshelves `length` long against a wall, its back at `at`, facing
# out along the yaw: a solid carcase, and on each of its four shelves ledgers
# in three dull bindings.
func _cath_shelves(at: Vector3, length: float, yaw: float, wood: StandardMaterial3D) -> void:
	if not _cath_mats.has("book0"):
		for k in 3:
			_cath_mats["book%d" % k] = _surf([Color(0.32, 0.09, 0.08), Color(0.1, 0.2, 0.13), Color(0.36, 0.28, 0.16)][k], 0.8, 0.0, 0.6)
	var b := Basis(Vector3.UP, yaw)
	_add_box(Vector3(length, 2.7, 0.5), at + Vector3(0.0, 1.35, 0.0) + b * Vector3(0.0, 0.0, 0.0), wood, yaw)
	for row in 4:
		var y := 0.42 + 0.62 * float(row)
		_box_at(Vector3(length - 0.1, 0.05, 0.56), Transform3D(b, at + Vector3(0.0, y - 0.24, 0.0) + b * Vector3(0.0, 0.0, 0.04)), wood, false, false)
		var n := int(length / 1.1)
		for k in n:
			var bx := -length * 0.5 + (float(k) + 0.5) * length / float(n)
			var tall := 0.34 + 0.1 * float((k * 7 + row * 3) % 3)
			_box_at(Vector3(length / float(n) - 0.14, tall, 0.2), Transform3D(b, at + Vector3(0.0, y - 0.21 + tall * 0.5, 0.0) + b * Vector3(bx, 0.0, 0.2)),
				_cath_mats["book%d" % ((k + row) % 3)], false, false)

# The garth: the churchyard outside the offices' window. Trim only (no floor to
# stand on, nothing to walk into), open to the sky, walled so nothing shows but
# it and the sky over its far wall.
func _cathedral_garth(stone: StandardMaterial3D, stone2: StandardMaterial3D, marble: StandardMaterial3D) -> void:
	var st := maxi(storm_state(9), 0)
	var lum: float = [0.95, 0.8, 0.64, 0.5, 0.38][st]
	var grass := _surf(Color(0.11, 0.17, 0.09), 0.85, 0.0, 0.35)
	var yew := _surf(Color(0.05, 0.1, 0.06), 1.0, 0.0, 0.5)
	var bark := _surf(Color(0.13, 0.1, 0.08), 1.0, 0.0, 0.5)
	var slate := _surf(Color(0.12, 0.13, 0.15), 0.5, 0.2, 0.4)
	var gx0 := 47.4
	var gx1 := 86.0
	var gz0 := -50.0
	var gz1 := -8.0 * CATH_W
	var mid := Vector3((gx0 + gx1) * 0.5, 0.0, (gz0 + gz1) * 0.5)
	_deco(Vector3(gx1 - gx0, 0.4, gz1 - gz0), mid + Vector3(0.0, -0.2, 0.0), grass)
	_deco(Vector3(gx1 - gx0, 0.08, 2.4), Vector3(mid.x, 0.02, CATH_GARTH.z), stone2)              # the paths: a cross of flags
	_deco(Vector3(2.4, 0.08, gz1 - gz0), Vector3(CATH_GARTH.x, 0.02, mid.z), stone2)
	for k in 3:                                                                                   # the churchyard cross, on its steps
		_deco(Vector3(3.6 - 0.9 * float(k), 0.3, 3.6 - 0.9 * float(k)), CATH_GARTH + Vector3(0.0, 0.15 + 0.3 * float(k), 0.0), marble)
	_deco(Vector3(0.34, 3.6, 0.34), CATH_GARTH + Vector3(0.0, 2.7, 0.0), marble)
	_deco(Vector3(0.3, 0.3, 1.5), CATH_GARTH + Vector3(0.0, 3.7, 0.0), marble)
	# its walls: the south, the north beyond the transept, and across the far
	# side a cloister walk, an arcade under a lean-to roof
	_deco(Vector3(gx1 - gx0 + 2.0, 7.0, 1.0), Vector3(mid.x, 3.5, gz0 - 0.5), stone)
	_deco(Vector3(gx1 - 61.0 + 1.0, 7.0, 1.0), Vector3((61.0 + gx1) * 0.5 + 0.5, 3.5, gz1 + 0.5), stone)
	_deco(Vector3(1.0, 7.0, gz1 - gz0 + 2.0), Vector3(gx1 + 3.2, 3.5, mid.z), stone)
	var bays := 6
	var bay := (gz1 - gz0) / float(bays)
	for k in bays + 1:
		_deco(Vector3(0.7, 3.0, 0.7), Vector3(gx1 - 0.35, 1.5, gz0 + bay * float(k)), stone)
		if k < bays:
			_cath_arch(Vector3(gx1 - 0.35, 3.0, gz0 + bay * float(k) + 0.35), Vector3(gx1 - 0.35, 3.0, gz0 + bay * (float(k) + 1.0) - 0.35),
				2.4, 0.6, stone, 2.9, 2.9, 0.25, marble)
	_deco(Vector3(4.4, 0.25, gz1 - gz0 + 1.0), Vector3(gx1 + 1.3, 6.5, mid.z), slate, Vector3(0.0, 0.0, 17.0))
	# graves in the grass, three yews, standing water on the flags
	for g in [[52.0, -44.0, 0.2], [55.5, -41.0, -0.1], [53.0, -37.5, 0.05], [58.0, -45.5, -0.2], [60.5, -38.0, 0.15], [73.0, -44.0, 0.1],
			[77.0, -40.0, -0.15], [80.5, -45.0, 0.2], [74.5, -19.0, -0.1], [79.0, -22.5, 0.12], [55.0, -19.5, 0.1], [59.5, -23.0, -0.2]]:
		_deco(Vector3(0.75, 1.15, 0.16), Vector3(float(g[0]), 0.5, float(g[1])), stone2, Vector3(4.0, 90.0 + 60.0 * float(g[2]), 20.0 * float(g[2])))
	for t in [[56.0, -15.5, 11, 9.0], [78.0, -16.0, 23, 11.0], [80.0, -36.5, 37, 8.0]]:
		var tree := MeshInstance3D.new()
		Build.props(tree, {mesh = FortKit.pine(int(t[2]), float(t[3]), bark, yew), position = Vector3(float(t[0]), 0.0, float(t[1])),
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		add_child(tree)
	var water := Build.mat({albedo_color = Color(0.03, 0.04, 0.05), roughness = 0.03, metallic = 0.7})
	for p in [[62.0, -30.2, 1.5], [70.5, -29.6, 1.1], [66.8, -22.0, 1.3], [67.3, -40.0, 1.6]]:
		_cyl_at(float(p[2]), float(p[2]), 0.02, Transform3D(Basis.IDENTITY, Vector3(float(p[0]), 0.07, float(p[1]))), water, false, 20, false)
	# ---- the sky over it: flat cloud, the colour of the storm (it has no sun
	# to hide), on a wall of it beyond the cloister, to either side, and over ----
	_cath_sky_col = Color(0.6, 0.64, 0.7) * lum
	_cath_sky_col.a = 1.0
	var grad := Gradient.new()
	grad.set_color(0, Color(0.7, 0.7, 0.72))
	grad.set_color(1, Color(1.0, 1.0, 1.0))
	grad.add_point(0.45, Color(0.84, 0.85, 0.88))
	var gt := GradientTexture2D.new()
	Build.props(gt, {gradient = grad, width = 8, height = 128, fill_from = Vector2(0.0, 0.0), fill_to = Vector2(0.0, 1.0)})
	_cath_sky = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = _cath_sky_col, albedo_texture = gt,
		cull_mode = BaseMaterial3D.CULL_DISABLED, disable_fog = true})
	for q in [[Vector3(130.0, 50.0, mid.z), Vector2(260.0, 120.0), Vector3(0.0, -PI * 0.5, 0.0)],
			[Vector3(110.0, 50.0, gz0 - 60.0), Vector2(160.0, 120.0), Vector3.ZERO],
			[Vector3(132.5, 50.0, gz1 + 1.8), Vector2(140.0, 120.0), Vector3(0.0, PI, 0.0)],   # (east of the transept's end only: nothing of it inside the building)
			[Vector3(88.0, 108.0, mid.z), Vector2(200.0, 260.0), Vector3(PI * 0.5, 0.0, 0.0)]]:
		var qm := QuadMesh.new()
		qm.size = q[1]
		var sky := MeshInstance3D.new()
		Build.props(sky, {mesh = qm, material_override = _cath_sky, position = q[0], rotation = q[2],
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		add_child(sky)
	# far off over the cloister roof, a line of hills going into the weather
	_deco(Vector3(1.0, 16.0, 150.0), Vector3(118.0, 7.0, mid.z), _surf(Color(0.16, 0.19, 0.2) * lum, 1.0, 0.0, 0.2))
	_deco(Vector3(1.0, 26.0, 60.0), Vector3(124.0, 12.0, mid.z - 30.0), _surf(Color(0.22, 0.25, 0.27) * lum, 1.0, 0.0, 0.2))
	# its daylight: on the garth, and in through the window onto the desks
	_cath_day_e = 2.6 * lum
	_cath_day = _omni(CATH_GARTH + Vector3(0.0, 13.0, 0.0), Color(0.72, 0.8, 0.9), 44.0, _cath_day_e)
	var day := SpotLight3D.new()
	add_child(day)
	day.global_position = Vector3(54.0, 7.5, -35.0)
	day.look_at(Vector3(40.0, 0.5, -35.0), Vector3.UP)
	Build.props(day, {light_color = Color(0.7, 0.79, 0.9), light_energy = 3.2 * lum, spot_range = 24.0, spot_angle = 38.0,
		spot_attenuation = 0.8, shadow_enabled = true})

# The storm's lightning over the garth (weather.gd, in its yard mode, calls
# this): the sky flares and the churchyard with it, twice, and the thunder
# comes through the wall, nearer the nearer you are to the offices.
func _cathedral_lightning() -> void:
	if _cath_sky == null:
		return
	var hot := Color(1.0, 1.0, 1.0)
	var ts := create_tween()
	ts.tween_property(_cath_sky, "albedo_color", hot, 0.04)
	ts.tween_property(_cath_sky, "albedo_color", _cath_sky_col.lerp(hot, 0.3), 0.08)
	ts.tween_property(_cath_sky, "albedo_color", hot, 0.05)
	ts.tween_property(_cath_sky, "albedo_color", _cath_sky_col, 0.45)
	if _cath_day != null:
		var tl := create_tween()
		tl.tween_property(_cath_day, "light_energy", _cath_day_e + 9.0, 0.04)
		tl.tween_property(_cath_day, "light_energy", _cath_day_e + 2.0, 0.08)
		tl.tween_property(_cath_day, "light_energy", _cath_day_e + 7.0, 0.05)
		tl.tween_property(_cath_day, "light_energy", _cath_day_e, 0.45)
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var d := p.global_position.distance_to(CATH_GARTH)
	var vol := lerpf(-4.0, -24.0, clampf((d - 20.0) / 110.0, 0.0, 1.0))
	get_tree().create_timer(randf_range(0.4, 1.6), false).timeout.connect(func() -> void:
		Sfx.play_2d(self, "thunder", vol, randf_range(0.7, 0.9)))

func _spawn_cathedral_bots() -> void:
	if _boss_stage_setup(Vector3(0.0, 17.0 * CATH_H, 0.0)):
		return
	# the galleries and loft hold the marksmen; the nave floor the line troops; the
	# altar is the anchored strongpoint. (In the old plan's numbers: _cath_at puts
	# them where those places are now.)
	_pool("rifle", _cath_at([
		Vector3(-16, 6.6, -28), Vector3(16, 6.6, -28), Vector3(-16, 6.6, -2), Vector3(16, 6.6, -2),
		Vector3(-16, 6.6, 16), Vector3(16, 6.6, 16),   # (z 22 was a metre off the triforium flights' foot: a man nudged off it at the muster stood in their base, 2026-11-17)
		Vector3(-5, 1, -22), Vector3(5, 1, -14), Vector3(0, 1, 2), Vector3(-6, 1, 16), Vector3(6, 1, 28),
		Vector3(0, 1.5, 44),
		Vector3(32, 1, 2), Vector3(-32, 1, 10), Vector3(40, 1, 12), Vector3(-40, 1, 0),   # transept arms
	]))
	_pool("runner", _cath_at([
		Vector3(-2, 1, -34), Vector3(2, 1, -30), Vector3(0, 1, -18), Vector3(-4, 1, -6), Vector3(4, 1, 6), Vector3(0, 1, 20),
		Vector3(27, 1, 6), Vector3(-27, 1, 6),                                            # transept arms
	]))
	_pool("brute", _cath_at([Vector3(0, 1, -24), Vector3(-7, 1, 10), Vector3(7, 1, 34)]))
	# battlement snipers hold the gallery flanks with long nave sightlines
	_pool("sentry", _cath_at([
		Vector3(-16, 6.6, 36), Vector3(16, 6.6, 36), Vector3(-16, 6.6, -40), Vector3(16, 6.6, -40),
		Vector3(-11, 6.6, -47), Vector3(11, 6.6, -47),
		Vector3(36, 6.6, 16), Vector3(-36, 6.6, 16),                                      # arm galleries
	]))
	# gargoyles wheel through the high vault
	_pool("gargoyle", [
		_cw(Vector3(-8, 16, -20)), _cw(Vector3(8, 16, 0)), _cw(Vector3(0, 17, 24)), _cw(Vector3(-6, 16, 34)),
	])
	_pool("warden", _cath_at([Vector3(-6, 1, -12), Vector3(6, 1, 12)]))
	# marksmen on the choir loft + the far gallery, raking the whole nave
	_pool("sniper", _cath_at([Vector3(-9, 7.6, -47), Vector3(9, 7.6, -47), Vector3(16, 6.6, 30)]))
	_pool("artillery", _cath_at([Vector3(-14, 1, 40), Vector3(14, 1, 40)]))
	# and the triforium, the highest ground: marksmen down its length and under
	# the rose, riflemen at its stairheads
	var up := CATH_TRI + 0.5
	_pool("sentry", [Vector3(-23.2, up, -30.0), Vector3(23.2, up, 30.0)])
	_pool("sniper", [Vector3(0.0, up, -66.9), Vector3(-23.2, up, 8.0), Vector3(23.2, up, -12.0)])
	_pool("rifle", [Vector3(-23.2, up, -56.0), Vector3(23.2, up, -56.0), Vector3(-19.0, up, 46.2), Vector3(19.0, up, 46.2)])
	_pool("signaller", _cath_at([Vector3(0, 1.5, 44), Vector3(-16, 6.6, 8)]))
	# the church offices: clerks with rifles
	_pool("rifle", [Vector3(38.0, 1.0, -37.0), Vector3(40.0, 1.0, -28.0), Vector3(38.6, 1.0, -14.0)])
	_pool("runner", [Vector3(33.0, 1.0, -30.0), Vector3(42.0, 1.0, -19.5)])
	_pool("warden", [Vector3(38.6, 1.0, -21.0)])
	# the field: open floor across the whole map, from its navmesh (scratchpad spawnfield.gd),
	# for the infantry to spread over and any kind to spill onto
	_pool("field", [
		Vector3(59.2, 1.5, -6.1), Vector3(24.2, 1.5, -19.8), Vector3(-24.4, 12.0, -19.5), Vector3(11.5, 3.0, 68.2),
		Vector3(-59.0, 1.5, 17.8), Vector3(-8.8, 1.5, 39.5), Vector3(-18.4, 1.5, 67.5), Vector3(-25.2, 1.5, -66.9),
		Vector3(25.1, 1.5, -66.1), Vector3(18.3, 12.0, 13.9), Vector3(31.5, 1.5, 22.3), Vector3(-33.4, 1.5, -6.9),
		Vector3(25.3, 1.5, 66.2),
	])
	_muster()

# Spots given in the old plan's numbers, where those places stand now: out with
# the plan, and up with the galleries for anything on them.
func _cath_at(spots: Array) -> Array:
	var out := []
	for s: Vector3 in spots:
		out.append(_cf(s) + (Vector3(0.0, CATH_GAL - 6.5, 0.0) if s.y > 5.0 else Vector3.ZERO))
	return out

# ============================== LEVEL 10: THE MIRE =============================
# A drowned cypress swamp under a dead sky, the air so thick with mist the far
# trees are only shapes - and since 2026-11-03 a long one: a single way north,
# a third of a kilometre of it, snaking through the swamp between two mountains
# whose wooded feet come down to the water on either hand. You come in at its
# south end and the pod that takes you out comes down at its north; the
# garrison is strung all along it. The black water is walkable but low and
# exposed; the high ground is one road of planks on trestles five metres up,
# running nearly the whole way with stilt platforms on it; a ruined stone
# shrine, half-sunken walls and a drowned colonnade, fishermen's shacks on the
# platforms, lanterns hung along the walks.
# Three clearings open out on the way where the fights get wide.
#
# The way is a centreline (MIRE_PATH, smoothed and walked a metre at a time:
# mire_path) and a width either side of it (mire_half). Everything on it is
# placed by `s`, the metres along it from the south end, and `across`, how far
# to its side (+ to the right going north); a structure is laid in a frame
# turned to the way there (_mire_put, FortKit.frame), so the old builders
# (_mire_platform, _mire_walk, ...) lay it unchanged, turned to fit.
const MIRE_WATER := 0.45
const MIRE_DECK := 5.0            # the timber's deck over the mud: the road, the platforms (2.4 until 2026-11-15)
const MIRE_PATH := [Vector2(0, -150), Vector2(14, -122), Vector2(24, -92), Vector2(10, -62), Vector2(-16, -38),
	Vector2(-26, -8), Vector2(-10, 22), Vector2(16, 46), Vector2(26, 76), Vector2(12, 104), Vector2(-8, 128), Vector2(-14, 150)]
const MIRE_HALF := 12.0           # the way's half-width, give or take (mire_half)
const MIRE_OPEN := [[72.0, 7.0], [160.0, 8.0], [252.0, 7.0]]   # the clearings: [s, how much wider each side]
# [s, across, length, height, thickness, turn]: the half-sunken walls
const MIRE_RUINS := [[48.0, -6.0, 4.2, 2.8, 1.3, 0.6], [88.0, 9.0, 3.6, 3.2, 1.2, 2.2], [134.0, -6.5, 4.8, 2.4, 1.5, 1.1],
	[142.0, 6.0, 4.0, 3.0, 1.1, 2.7], [205.0, -6.0, 3.4, 2.2, 1.4, 0.2], [270.0, 8.0, 4.4, 3.3, 1.2, 1.6]]
const MIRE_MOUNDS := [[60.0, 6.5, 0.4], [150.0, -6.0, 1.9], [192.0, -7.0, 2.6], [238.0, -8.0, 1.2]]   # [s, across, turn]
const MIRE_COLS := [[100.0, 9.0, 3.0], [122.0, -9.0, 3.2], [128.0, 9.0, 4.0], [134.0, -10.0, 4.4], [140.0, 9.5, 2.8],
	[146.0, -9.5, 2.6], [152.0, 9.5, 4.5]]                                                              # [s, across, height]
const MIRE_LOGS := [[40.0, -5.0, 0.4], [95.0, 3.0, 1.9], [112.0, 3.0, 2.7], [178.0, -6.0, 0.9], [198.0, -2.0, 1.4],
	[226.0, -4.0, 2.2], [264.0, -4.0, 0.2], [292.0, 3.0, 1.1]]                                           # [s, across, turn]
const MIRE_WISPS := [[34.0, -5.0, 1.3], [92.0, 6.0, 1.5], [138.0, 0.0, 1.4], [186.0, -6.0, 1.3], [232.0, 5.0, 1.5], [284.0, -4.0, 1.4]]

static var _mp_pts := PackedVector2Array()

# The centreline, a point a metre along it from the south end.
static func mire_path() -> PackedVector2Array:
	if not _mp_pts.is_empty():
		return _mp_pts
	var n := MIRE_PATH.size()
	var dense := PackedVector2Array()
	for i in n - 1:
		var p0: Vector2 = MIRE_PATH[maxi(i - 1, 0)]
		var p1: Vector2 = MIRE_PATH[i]
		var p2: Vector2 = MIRE_PATH[i + 1]
		var p3: Vector2 = MIRE_PATH[mini(i + 2, n - 1)]
		for k in 40:
			dense.append(p1.cubic_interpolate(p2, p0, p3, float(k) / 40.0))
	dense.append(MIRE_PATH[n - 1])
	var out := PackedVector2Array([dense[0]])
	var acc := 0.0
	for i in range(1, dense.size()):
		var a := dense[i - 1]
		var b := dense[i]
		var seg := a.distance_to(b)
		var pos := 0.0
		while acc + (seg - pos) >= 1.0:
			pos += 1.0 - acc
			acc = 0.0
			out.append(a.lerp(b, pos / seg))
		acc += seg - pos
	_mp_pts = out
	return _mp_pts

static func mire_len() -> float:
	return float(mire_path().size() - 1)

# Half the way's width at `s`: it breathes, and opens out at the clearings.
static func mire_half(s: float) -> float:
	var w := MIRE_HALF + 1.5 * sin(s / 21.0)
	for o in MIRE_OPEN:
		w += float(o[1]) * exp(-pow((s - float(o[0])) / 16.0, 2.0))
	return w

# The way's heading at `s` (on the ground, x/z), smoothed over a few metres.
static func mire_dir(s: float) -> Vector2:
	var p := mire_path()
	var a := p[clampi(int(s) - 3, 0, p.size() - 1)]
	var b := p[clampi(int(s) + 3, 0, p.size() - 1)]
	return (b - a).normalized() if a.distance_to(b) > 0.01 else Vector2(0.0, 1.0)

# The yaw that turns a builder's +Z along the way at `s` (and its +X to across).
static func mire_yaw(s: float) -> float:
	var t := mire_dir(s)
	return atan2(t.x, t.y)

# The point `across` metres to the way's side at `s`, at height `y`.
static func mire_pt(s: float, across := 0.0, y := 0.0) -> Vector3:
	var p := mire_path()
	var i := clampi(int(s), 0, p.size() - 2)
	var c := p[i].lerp(p[i + 1], clampf(s - float(i), 0.0, 1.0))
	var t := mire_dir(s)
	var q := c + Vector2(t.y, -t.x) * across
	return Vector3(q.x, y, q.y)

# Where a point is on the way: (s, across), and how far it is from the
# centreline (z) - past either end that is its distance from the end.
static func mire_near(p: Vector3) -> Vector3:
	var pts := mire_path()
	var q := Vector2(p.x, p.z)
	var best := 0
	var bd := INF
	for i in range(0, pts.size(), 6):
		var d := q.distance_squared_to(pts[i])
		if d < bd:
			bd = d
			best = i
	for i in range(maxi(best - 6, 0), mini(best + 7, pts.size())):
		var d := q.distance_squared_to(pts[i])
		if d < bd:
			bd = d
			best = i
	var t := mire_dir(float(best))
	var off := q - pts[best]
	return Vector3(float(best), off.dot(Vector2(t.y, -t.x)), sqrt(bd))

var _mire_keep: Array = []        # [frame, local centre, half x, half z] of every piece of timber and stone (kept clear of trees and reeds)

# Lay the next piece at `s`/`across`, turned `turn` from the way: sets the
# kit's frame and gives back the local centre to build round (`key` moves it
# so each piece's own seeded jitter differs).
func _mire_put(s: float, across: float, turn := 0.0, key := 0, y := 0.0) -> Vector3:
	var k := Vector3(float(key) * 40.0, 0.0, 0.0)
	_fk.frame = Transform3D(Basis(Vector3.UP, mire_yaw(s) + turn), mire_pt(s, across, y)) * Transform3D(Basis.IDENTITY, -k)
	return k

# Mark the ground round the piece just put down (half extents in its frame).
func _mire_keep_here(c: Vector3, hx: float, hz: float) -> void:
	_mire_keep.append([_fk.frame, c, hx, hz])

var _mm := {}                   # the mire's materials
var _mire_wisps: Array = []     # [node, light, home, phase]
var _mire_t := 0.0

func _build_mire_level() -> void:
	_setup_input()
	_build_materials()
	_mire_materials()
	_mire_env()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in mire_path():
		lo = lo.min(p)
		hi = hi.max(p)
	_new_navregion(AABB(Vector3(lo.x - 30.0, -3.0, lo.y - 30.0), Vector3(hi.x - lo.x + 60.0, 30.0, hi.y - lo.y + 60.0)))   # (the way and its banks)
	_mire_keep.clear()
	_fk = FortKit.new(_navregion)
	_mire_terrain()
	_mire_structures()
	_mire_trees()
	_fk.commit(self)
	_fk = null
	_mire_mountains()
	_mire_vegetation()
	_mire_life()
	_bake_nav()
	var t0 := mire_dir(24.0)
	_spawn_player(mire_pt(24.0, 6.0, MIRE_DECK + 0.5), atan2(-t0.x, -t0.y))   # on the stilt platform at the south end, facing up the way
	_spawn_mire_bots()
	_build_hud()
	_start_music()
	var amb := AudioStreamPlayer.new()              # the swamp itself: insects, frogs, the water
	amb.stream = Sfx._stream("swamp")
	amb.volume_db = -13.0
	add_child(amb)
	amb.play()

func _mire_materials() -> void:
	var mud := _tex_surf(Tex.mud(701), 0.22, 0.0, 0.9)
	var bx := Tex.boards(702, Color(0.47, 0.43, 0.37), true)
	var bz := Tex.boards(703, Color(0.47, 0.43, 0.37), false)
	var board_x := _tex_surf(bx, 0.75, 0.0, 0.9)
	var board_z := _tex_surf(bz, 0.75, 0.0, 0.9)
	var board_x2 := _tex_surf(bx, 0.75, 0.0, 0.9)
	board_x2.albedo_color = Color(0.78, 0.74, 0.68)
	var board_z2 := _tex_surf(bz, 0.75, 0.0, 0.9)
	board_z2.albedo_color = Color(0.78, 0.74, 0.68)
	var beam := _tex_surf(bz, 0.75, 0.0, 0.9)
	beam.albedo_color = Color(0.5, 0.47, 0.42)
	var pile := _tex_surf(Tex.bark(704, Color(0.2, 0.17, 0.13), 7), 0.7, 0.0, 1.1)
	var stone := _tex_surf(Tex.mossy(705, Color(0.46, 0.46, 0.42), Color(0.21, 0.27, 0.1)), 0.32, 0.0, 1.0)
	var masonry := _tex_surf(Tex.blocks(706, Color(0.33, 0.33, 0.3), Color(0.11, 0.12, 0.09), 6, 3, 0.18, 0.07, 0.6), 0.3, 0.0, 1.2)
	masonry.albedo_color = Color(0.86, 0.88, 0.82)
	var bark := _tex_surf(Tex.bark(707, Color(0.27, 0.23, 0.19), 9), 0.55, 0.0, 1.3)
	var moss := StandardMaterial3D.new()
	Build.props(moss, {
		albedo_texture = Tex.moss_strands(708), transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,
		alpha_scissor_threshold = 0.3, roughness = 1.0,
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, backlight_enabled = true,
		backlight = Color(0.25, 0.28, 0.18), albedo_color = Color(1.0, 1.02, 0.94),
	})
	var leaf := StandardMaterial3D.new()
	Build.props(leaf, {
		albedo_texture = Tex.foliage(713), transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,
		alpha_scissor_threshold = 0.4, roughness = 0.9,
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, backlight_enabled = true,
		backlight = Color(0.22, 0.28, 0.1),
	})
	var tin := _tex_surf(Tex.ribbed(709, Color(0.38, 0.39, 0.38), 14, Color(0.42, 0.22, 0.09), 0.6), 0.45, 0.55, 1.0)
	var reed := StandardMaterial3D.new()
	Build.props(reed, {
		albedo_texture = Tex.blades(710, Color(0.25, 0.3, 0.13), Color(0.56, 0.52, 0.3)),
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, alpha_scissor_threshold = 0.45,
		roughness = 0.95, vertex_color_use_as_albedo = true,
	})
	var lily := StandardMaterial3D.new()
	lily.albedo_texture = Tex.lily(711)
	Build.props(lily, {
		roughness = 0.35, vertex_color_use_as_albedo = true,
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
	})
	var iron := _surf(Color(0.06, 0.06, 0.06), 0.55, 0.7, 0.3)
	var rope := _surf(Color(0.38, 0.33, 0.22), 0.95, 0.0, 0.3)
	var lamp := _pent_glow(Color(1.0, 0.64, 0.3), 5.0)
	var window := _pent_glow(Color(1.0, 0.6, 0.28), 1.6)
	var flame := _pent_glow(Color(1.0, 0.7, 0.32), 4.0)
	var candle := _surf(Color(0.82, 0.78, 0.66), 0.6, 0.0, 0.2)
	var cattail := _surf(Color(0.24, 0.14, 0.07), 0.9, 0.0, 0.5)
	var canvas := _tex_surf(Tex.cloth(712), 1.2, 0.0, 0.7)
	canvas.albedo_color = Color(0.36, 0.34, 0.26)
	canvas.cull_mode = BaseMaterial3D.CULL_DISABLED
	var barrel := _tex_surf(bz, 0.9, 0.0, 0.9)
	barrel.albedo_color = Color(0.55, 0.42, 0.3)
	_mm = {"mud": mud, "board_x": board_x, "board_z": board_z, "board_x2": board_x2, "board_z2": board_z2,
		"beam": beam, "pile": pile, "stone": stone, "masonry": masonry, "bark": bark, "moss": moss, "leaf": leaf, "tin": tin,
		"reed": reed, "lily": lily, "iron": iron, "rope": rope, "lamp": lamp, "window": window, "flame": flame,
		"candle": candle, "cattail": cattail, "canvas": canvas, "barrel": barrel}

# The air: a dead overcast sky, a pale sun somewhere behind it throwing shafts
# through the trees, and mist everywhere: a volumetric haze through the whole
# swamp, a thick, slow-moving bank lying on the water, and walls of it at the
# edges where the swamp goes on into nothing.
func _mire_env() -> void:
	var sun := DirectionalLight3D.new()
	Build.props(sun, {
		rotation = Vector3(deg_to_rad(-30.0), deg_to_rad(52.0), 0.0), light_color = Color(0.86, 0.85, 0.64),
		light_energy = 0.8, shadow_enabled = true, directional_shadow_max_distance = 110.0, light_angular_distance = 1.2,
		light_volumetric_fog_energy = 1.6,
	})
	add_child(sun)
	var sky := Sky.new()
	sky.sky_material = MireKit.sky_material()
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky, ambient_light_source = Environment.AMBIENT_SOURCE_SKY,
		ambient_light_energy = 0.75, reflected_light_source = Environment.REFLECTION_SOURCE_SKY,
		tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.05, ssao_enabled = true,
		ssao_radius = 1.4, ssao_intensity = 1.6, ssr_enabled = true, ssr_max_steps = 40, ssr_fade_in = 0.1,
		ssr_fade_out = 2.0, glow_enabled = true, glow_intensity = 0.7, glow_bloom = 0.08,
		glow_hdr_threshold = 1.1, fog_enabled = true, fog_light_color = Color(0.34, 0.38, 0.31),
		fog_density = 0.011, fog_sky_affect = 0.8, fog_height = 2.5, fog_height_density = 0.05,
		volumetric_fog_enabled = true, volumetric_fog_density = 0.022,
		volumetric_fog_albedo = Color(0.66, 0.7, 0.6), volumetric_fog_length = 70.0,
		volumetric_fog_detail_spread = 1.6, volumetric_fog_anisotropy = 0.45,
		volumetric_fog_ambient_inject = 0.35, volumetric_fog_sky_affect = 0.6, adjustment_enabled = true,
		adjustment_saturation = 0.88, adjustment_contrast = 1.06,
	})
	_add_env(env)
	# the bank of mist lying on the water along the way, drifting, in lengths
	# turned to follow it (thick on the water and thinning to nothing at the
	# road: from the road you look down into it)
	var L := mire_len()
	var ms := 0.0
	while ms < L:
		var mist := FogVolume.new()
		Build.props(mist, {
			size = Vector3(2.0 * mire_half(ms + 15.0) + 14.0, 7.0, 34.0),
			transform = Transform3D(Basis(Vector3.UP, mire_yaw(ms + 15.0)), mire_pt(ms + 15.0, 0.0, 3.2)),
			shape = RenderingServer.FOG_VOLUME_SHAPE_BOX, material = MireKit.mist_material(0.13, 4.8),
		})
		add_child(mist)
		ms += 30.0
	# and walls of it across both ends, where the way runs out between the mountains
	for e in [[-6.0, 0.0], [L + 6.0, L]]:
		var sc: float = e[1]
		var t := mire_dir(sc)
		var wall := FogVolume.new()
		Build.props(wall, {
			size = Vector3(2.0 * mire_half(sc) + 30.0, 14.0, 14.0),
			transform = Transform3D(Basis(Vector3.UP, mire_yaw(sc)), mire_pt(sc, 0.0, 6.0) + Vector3(t.x, 0.0, t.y) * (float(e[0]) - sc)),
			shape = RenderingServer.FOG_VOLUME_SHAPE_BOX,
		})
		var fm := FogMaterial.new()
		Build.props(fm, {density = 0.12, albedo = Color(0.6, 0.64, 0.55), edge_fade = 0.6})
		wall.material = fm
		add_child(wall)

# The ground, the water, the timber, the bounds.
func _mire_terrain() -> void:
	var m: Dictionary = _mm
	var L := mire_len()
	# the mud bed (walkable, under the water), laid along the way in slabs that
	# overlap (a hair apart in height, so their tops never fight) and run on
	# past both ends under the mountains' feet
	var s := -16.0
	var k := 0
	while s <= L + 16.0:
		var sc := clampf(s, 0.0, L)
		var t := mire_dir(sc)
		var at := mire_pt(sc) + Vector3(t.x, 0.0, t.y) * (s - sc)
		_fk.box(Vector3(2.0 * (mire_half(sc) + 7.0), 1.0, 6.5), Transform3D(Basis(Vector3.UP, mire_yaw(sc)),
			at + Vector3(0.0, -0.5 - 0.004 * float(k % 2), 0.0)), m["mud"], true, 0.0, false)
		s += 4.0
		k += 1
	# the water over it, all the way to the mountains
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in mire_path():
		lo = lo.min(p)
		hi = hi.max(p)
	var wm := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = hi - lo + Vector2(90.0, 90.0)
	plane.material = MireKit.water_material()
	Build.props(wm, {
		mesh = plane, position = Vector3((lo.x + hi.x) * 0.5, MIRE_WATER, (lo.y + hi.y) * 0.5),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	add_child(wm)
	# the bounds: unseen walls along both edges and across both ends (the
	# mountains' feet, the trees and the mist close the way off), with low mud
	# banks heaped along them
	s = 0.0
	while s <= L:
		for side: float in [1.0, -1.0]:
			_fk.collide_box(Vector3(2.0, 12.0, 6.5), Transform3D(Basis(Vector3.UP, mire_yaw(s)), mire_pt(s, side * (mire_half(s) + 1.5), 5.0)))
		s += 4.0
	for e in [[-1.5, 0.0], [L + 1.5, L]]:
		var sc: float = e[1]
		var t := mire_dir(sc)
		_fk.collide_box(Vector3(2.0 * mire_half(sc) + 10.0, 12.0, 2.0), Transform3D(Basis(Vector3.UP, mire_yaw(sc)),
			mire_pt(sc, 0.0, 5.0) + Vector3(t.x, 0.0, t.y) * (float(e[0]) - sc)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1010
	var bank_arr := FortKit.rock(1011, Vector3.ONE).surface_get_arrays(0)
	s = 0.0
	while s <= L:
		for side: float in [1.0, -1.0]:
			var p := mire_pt(s + rng.randf_range(-1.5, 1.5), side * (mire_half(s) + rng.randf_range(2.5, 4.5)), -0.4)
			_fk.arrays(bank_arr, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(4.0, 7.0), rng.randf_range(1.4, 2.4), rng.randf_range(3.0, 5.5))), p), m["mud"], false)
		s += 5.0
	_mire_timber()
	_fk.frame = Transform3D.IDENTITY

# The timber along the way, south to north: one road on its trestles from where
# you come in nearly to the north end, MIRE_DECK over the mud (since 2026-11-15:
# it was 2.4, and broken into pieces you waded between). From it you look down
# into the swamp; flights of steps go down into the water at every platform.
# Where you come in, the shrine in the first clearing, a platform and the
# colonnade, the second clearing with the road bridging the way between two
# platforms, a lookout, the third clearing's platforms, and a last platform
# over the north end, where the pod comes down.
func _mire_timber() -> void:
	# (the pods' ground, arriving and leaving: nothing grows or stands there)
	for site in POD_SITES[10]:
		_mire_keep.append([Transform3D(Basis.IDENTITY, site[0]), Vector3.ZERO, 7.5, 7.5])
	_mire_keep.append([Transform3D(Basis.IDENTITY, POD_ARRIVE[10][0]), Vector3.ZERO, 7.5, 7.5])
	# ---- the south end: a stilt platform and its shack, steps up to it out of
	# the water by the pod, the road on north along the right ----
	var c := _mire_put(24.0, 6.0, 0.0, 1)
	_mire_platform(c, 5.0, 5.0)
	_mire_shack(c + Vector3(1.8, 0.0, 1.5), Vector3(1.0, 0.0, 0.0))
	_mire_keep_here(c, 5.0, 5.0)
	_mire_steps(9.0, 8.0, false, 2)
	_mire_walkway(29.0, 63.0, 6.0, 4.0, 10)
	# ---- the first clearing: the shrine on its platform, steps off it both ways ----
	c = _mire_put(72.0, -3.0, 0.0, 0)
	_mire_platform(c, 9.0, 9.0)
	_mire_keep_here(c, 9.0, 9.0)
	_mire_shrine()
	_mire_steps(53.0, -8.0, false, 3)
	_mire_steps(91.0, 2.0, true, 4)
	_mire_walkway(81.0, 113.0, -8.0, -6.0, 20)
	# ---- a platform with a shack; the road runs on north over the colonnade
	# (clear of its columns and the broken wall) and swings left onto the
	# second clearing's west platform ----
	c = _mire_put(118.0, -6.0, 0.0, 5)
	_mire_platform(c, 4.5, 5.0)
	_mire_shack(c + Vector3(-1.4, 0.0, 1.6), Vector3(-1.0, 0.0, 0.0))
	_mire_keep_here(c, 4.5, 5.0)
	_mire_walkway(123.0, 144.0, -2.5, -2.5, 60)
	_mire_run(Vector2(144.0, -2.5), Vector2(157.0, -11.5), 64)
	# ---- the second clearing: two platforms either side of the way and the
	# road bridging it between them, a lookout on the left one, a shack on the
	# right; steps down off the left going north, off the right going south ----
	c = _mire_put(160.0, -13.0, 0.0, 7)
	_mire_platform(c, 4.5, 5.0)
	_mire_lookout(c)
	_mire_keep_here(c, 4.5, 5.0)
	_mire_steps(175.0, -13.0, true, 8)
	c = _mire_put(160.0, 13.0, 0.0, 9)
	_mire_platform(c, 4.5, 5.0)
	_mire_shack(c + Vector3(1.4, 0.0, -1.6), Vector3(1.0, 0.0, 0.0))
	_mire_keep_here(c, 4.5, 5.0)
	_mire_steps(145.0, 13.0, false, 11)
	_mire_run(Vector2(160.0, -10.0), Vector2(160.0, 10.0), 90)
	# ---- on north along the right to a lookout ----
	_mire_walkway(165.0, 215.5, 12.0, 6.0, 30)
	c = _mire_put(220.0, 5.5, 0.0, 40)
	_mire_platform(c, 4.0, 4.5)
	_mire_lookout(c)
	_mire_keep_here(c, 4.0, 4.5)
	_mire_steps(234.5, 7.5, true, 41)
	_mire_walkway(224.5, 246.0, 3.2, 3.2, 70)
	# ---- the third clearing: a broad platform with a shack, steps at either
	# end, and a lookout off to its right, a short run across to it ----
	c = _mire_put(252.0, -2.0, 0.0, 42)
	_mire_platform(c, 7.0, 6.0)
	_mire_shack(c + Vector3(-3.6, 0.0, 2.2), Vector3(-1.0, 0.0, 0.0))
	_mire_keep_here(c, 7.0, 6.0)
	_mire_steps(236.0, -2.5, false, 43)
	_mire_steps(268.0, 1.0, true, 44)
	c = _mire_put(262.0, 11.0, 0.0, 45)
	_mire_platform(c, 4.0, 4.0)
	_mire_lookout(c)
	_mire_keep_here(c, 4.0, 4.0)
	_mire_steps(248.0, 11.0, false, 46)
	_mire_run(Vector2(254.0, 3.0), Vector2(261.0, 9.5), 74)
	# ---- the road's last stretch, to a platform and a shack over the north
	# end, and the steps down to where the pod comes for you ----
	_mire_walkway(258.0, 291.0, -5.5, -5.0, 80)
	c = _mire_put(296.0, -5.0, 0.0, 50)
	_mire_platform(c, 4.5, 5.0)
	_mire_shack(c + Vector3(1.4, 0.0, 1.6), Vector3(1.0, 0.0, 0.0))
	_mire_keep_here(c, 4.5, 5.0)
	_mire_steps(311.0, -5.0, true, 51)
	_fk.frame = Transform3D.IDENTITY

# A flight of steps at `s`/`across`, its foot there, climbing to the deck on
# north (`back`: climbing south, onto a deck behind it).
func _mire_steps(s: float, across: float, back: bool, key: int) -> void:
	var c := _mire_put(s, across, PI if back else 0.0, key)
	_mire_stairs(c.x, c.z)
	var run := float(_mire_treads())
	_mire_keep_here(c + Vector3(0.0, 0.0, run * 0.5), 2.2, run * 0.5 + 0.2)

# A boardwalk on its trestle from `s0` to `s1`, `a0` to `a1` across, in short
# straight runs that follow the way round.
func _mire_walkway(s0: float, s1: float, a0: float, a1: float, key: int) -> void:
	var n := maxi(1, ceili((s1 - s0) / 9.0))
	for i in n:
		var u0 := float(i) / float(n)
		var u1 := float(i + 1) / float(n)
		_mire_run(Vector2(lerpf(s0, s1, u0), lerpf(a0, a1, u0)), Vector2(lerpf(s0, s1, u1), lerpf(a0, a1, u1)), key + i)

# One straight run of boardwalk from `a` to `b` (each [s, across] on the way),
# a little long at both ends so that runs meeting at an angle close over the
# joint.
func _mire_run(a: Vector2, b: Vector2, key: int) -> void:
	var p0 := mire_pt(a.x, a.y)
	var p1 := mire_pt(b.x, b.y)
	var d := p1 - p0
	var k := Vector3(float(key) * 40.0, 0.0, 0.0)
	_fk.frame = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), (p0 + p1) * 0.5) * Transform3D(Basis.IDENTITY, -k)
	_mire_walk(k + Vector3(0.0, MIRE_DECK - 0.2, 0.0), Vector3(3.4, 0.35, d.length() + 1.2))
	_mire_keep_here(k, 1.9, d.length() * 0.5 + 0.6)

# A timber brace from `a` to `b` (under the decks: it makes them trestles).
func _mire_brace(a: Vector3, b: Vector3) -> void:
	_fk.box(Vector3(0.1, a.distance_to(b), 0.07), Transform3D(_basis_along(b - a), (a + b) * 0.5), _mm["beam"], false, 0.01, false)

# How many treads a flight takes to reach the deck (half a metre each).
static func _mire_treads() -> int:
	return roundi(MIRE_DECK / 0.5)

# How high the mountains stand `d` metres out past the way's edge.
var _mire_nz: FastNoiseLite
func _mire_mount_h(d: float, x: float, z: float) -> float:
	if d < -1.5:
		return -2.0
	if _mire_nz == null:
		_mire_nz = FastNoiseLite.new()
		Build.props(_mire_nz, {
			seed = 1061, frequency = 0.012, fractal_type = FastNoiseLite.FRACTAL_RIDGED, fractal_octaves = 4,
		})
	var r := 0.5 + 0.5 * _mire_nz.get_noise_2d(x, z)
	var foot := smoothstep(-1.5, 12.0, d) * (9.0 + 4.0 * r)     # the wooded feet, coming steep out of the water
	var flank := smoothstep(6.0, 70.0, d) * (30.0 + 26.0 * r)   # and the mountain behind, ridged
	return -1.0 + foot + flank

# The two mountains: one sheet over the whole map, each point raised by how far
# it lies past the way's edge (so it closes round both ends too) - dark wood at
# their feet, mossy rock up the flanks and wherever it is steep, paler stone up
# where the mist takes it.
func _mire_mountains() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in mire_path():
		lo = lo.min(p)
		hi = hi.max(p)
	lo -= Vector2(110.0, 80.0)
	hi += Vector2(110.0, 80.0)
	const STEP := 4.0
	var nx := int((hi.x - lo.x) / STEP) + 1
	var nz := int((hi.y - lo.y) / STEP) + 1
	var L := mire_len()
	var v := PackedVector3Array()
	v.resize(nx * nz)
	for j in nz:
		for i in nx:
			var x := lo.x + float(i) * STEP
			var z := lo.y + float(j) * STEP
			var n := mire_near(Vector3(x, 0.0, z))
			v[j * nx + i] = Vector3(x, _mire_mount_h(n.z - mire_half(clampf(n.x, 0.0, L)), x, z), z)
	var nm := PackedVector3Array()
	var col := PackedColorArray()
	nm.resize(v.size())
	col.resize(v.size())
	for j in nz:
		for i in nx:
			var hl := v[j * nx + maxi(i - 1, 0)].y
			var hr := v[j * nx + mini(i + 1, nx - 1)].y
			var hd := v[maxi(j - 1, 0) * nx + i].y
			var hu := v[mini(j + 1, nz - 1) * nx + i].y
			var n := Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized()
			var h := v[j * nx + i].y
			var c := Color(0.06, 0.09, 0.06)
			c = c.lerp(Color(0.19, 0.21, 0.18), clampf((h - 14.0) / 22.0 + (1.0 - n.y) * 1.4, 0.0, 1.0))
			c = c.lerp(Color(0.42, 0.44, 0.43), clampf((h - 46.0) / 24.0, 0.0, 1.0))
			nm[j * nx + i] = n
			col[j * nx + i] = c
	var idx := PackedInt32Array()
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			var b := a + 1
			var c := a + nx
			var d := c + 1
			if v[a].y < -1.5 and v[b].y < -1.5 and v[c].y < -1.5 and v[d].y < -1.5:
				continue                      # (under the way: nothing to draw)
			idx.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nm
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := Build.mat({
		vertex_color_use_as_albedo = true, roughness = 1.0, cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	am.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _walk_at(c: Vector3, along_x: bool, a: float, off: float, y: float) -> Vector3:
	return Vector3(c.x + a, y, c.z + off) if along_x else Vector3(c.x + off, y, c.z + a)

# A boardwalk over the collider the old swamp had (`c`, `size`): boards laid
# across it on two stringers, some warped and a few gone; a bent of two piles
# and a cap beam every three metres, the odd pile standing proud as a post with
# a sagging rope run between them; a lantern on a hooked pole every twelve.
func _mire_walk(c: Vector3, size: Vector3) -> void:
	var m: Dictionary = _mm
	_fk.collide_box(size, Transform3D(Basis.IDENTITY, c))
	var along_x := size.x > size.z
	var length := size.x if along_x else size.z
	var width := size.z if along_x else size.x
	var top := c.y + size.y * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.x * 73.0 + c.z * 31.0) + 977
	var count := int(length / 0.27)
	for k in count:
		var a := -length * 0.5 + (float(k) + 0.5) * length / float(count)
		if rng.randf() < 0.045:
			continue                                   # a board gone
		var w := width + rng.randf_range(0.0, 0.3)
		var mat: Material = (m["board_z"] if rng.randf() < 0.6 else m["board_z2"]) if along_x else (m["board_x"] if rng.randf() < 0.6 else m["board_x2"])
		var p := _walk_at(c, along_x, a, rng.randf_range(-0.1, 0.1), top - 0.035 - rng.randf_range(0.0, 0.025))
		var sz := Vector3(0.24, 0.07, w) if along_x else Vector3(w, 0.07, 0.24)
		_fk.box(sz, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.02, 0.02), rng.randf_range(-0.035, 0.035), rng.randf_range(-0.02, 0.02))), p), mat, false, 0.012)
	for s in [-1.0, 1.0]:
		var sp := _walk_at(c, along_x, 0.0, s * (width * 0.5 - 0.35), top - 0.19)
		_fk.box(Vector3(length, 0.24, 0.14) if along_x else Vector3(0.14, 0.24, length), Transform3D(Basis.IDENTITY, sp), m["beam"], false, 0.02, false)
	var nb := maxi(2, int(length / 3.0) + 1)
	var posts: Array = []
	for k in nb:
		var a := lerpf(-length * 0.5 + 0.4, length * 0.5 - 0.4, float(k) / float(nb - 1))
		_fk.box(Vector3(0.16, 0.18, width + 0.3) if along_x else Vector3(width + 0.3, 0.18, 0.16), Transform3D(Basis.IDENTITY, _walk_at(c, along_x, a, 0.0, top - 0.4)), m["beam"], false, 0.02, false)
		for s in [-1.0, 1.0]:
			var pp := _walk_at(c, along_x, a, s * (width * 0.5 + 0.08), 0.0)
			var above := 0.0
			if s > 0.0 and k % 2 == 0:
				above = rng.randf_range(0.7, 1.0)     # stands proud: a post for the rope
			var h := top - 0.12 + above + 0.6
			var lean := Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), 0.0, rng.randf_range(-0.04, 0.04)))
			_fk.cyl(0.13, 0.11, h, Transform3D(lean, Vector3(pp.x, -0.6 + h * 0.5, pp.z)), m["pile"], false, 8)
			_fk.collide_cyl(0.15, top + 0.45, Transform3D(Basis.IDENTITY, Vector3(pp.x, (top - 0.75) * 0.5, pp.z)))
			if above > 0.0:
				posts.append(Vector3(pp.x, top - 0.12 + above - 0.1, pp.z))
		# braced across at every bent, and along every other bay, so the road
		# stands on trestles
		var lo := MIRE_WATER + 0.3
		var hi := top - 0.55
		var o := width * 0.5 + 0.08
		var flip := 1.0 if k % 2 == 0 else -1.0
		_mire_brace(_walk_at(c, along_x, a, -o * flip, lo), _walk_at(c, along_x, a, o * flip, hi))
		if k % 2 == 0 and k < nb - 1:
			var a2 := lerpf(-length * 0.5 + 0.4, length * 0.5 - 0.4, float(k + 1) / float(nb - 1))
			for s in [-1.0, 1.0]:
				_mire_brace(_walk_at(c, along_x, a, s * o, lo), _walk_at(c, along_x, a2, s * o, hi))
		if k % 4 == 2:
			_mire_lantern(_walk_at(c, along_x, a, -(width * 0.5 + 0.12), top), Vector3(0.0, 0.0, 1.0) if along_x else Vector3(1.0, 0.0, 0.0))
	for k in posts.size() - 1:
		_mire_rope(posts[k], posts[k + 1])

# A rope slung between two posts, sagging.
func _mire_rope(a: Vector3, b: Vector3) -> void:
	var prev := a
	for k in range(1, 6):
		var t := float(k) / 5.0
		var p := a.lerp(b, t) + Vector3(0.0, -0.22 * sin(t * PI), 0.0)
		var d := p - prev
		_fk.cyl(0.018, 0.018, d.length(), Transform3D(_basis_along(d), (p + prev) * 0.5), _mm["rope"], false, 5, false)
		prev = p

# A basis whose Y runs along `d` (for posts, ropes and limbs).
static func _basis_along(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := (Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).cross(y).normalized()
	return Basis(x, y, x.cross(y).normalized())

# A lantern on a hooked pole at the edge of the timber (`at` on the deck edge,
# `out` the way it leans): the pole, the arm, a short chain, the lantern with
# its flame, and its light, which the mist takes up into a glowing ball.
func _mire_lantern(at: Vector3, out: Vector3) -> void:
	var m: Dictionary = _mm
	_fk.cyl(0.06, 0.05, 2.3, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 1.15, 0.0)), m["pile"], false, 6)
	_fk.box(Vector3(0.05, 0.05, 0.7) if absf(out.z) > 0.5 else Vector3(0.7, 0.05, 0.05), Transform3D(Basis.IDENTITY, at + Vector3(0.0, 2.25, 0.0) + out * 0.3), m["iron"], false, 0.0, false)
	var hang := at + out * 0.6 + Vector3(0.0, 1.85, 0.0)
	_fk.cyl(0.008, 0.008, 0.35, Transform3D(Basis.IDENTITY, hang + Vector3(0.0, 0.22, 0.0)), m["iron"], false, 4, false)
	_fk.box(Vector3(0.2, 0.03, 0.2), Transform3D(Basis.IDENTITY, hang + Vector3(0.0, 0.03, 0.0)), m["iron"], false, 0.0, false)
	_fk.box(Vector3(0.22, 0.04, 0.22), Transform3D(Basis.IDENTITY, hang - Vector3(0.0, 0.24, 0.0)), m["iron"], false, 0.0, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_fk.box(Vector3(0.02, 0.26, 0.02), Transform3D(Basis.IDENTITY, hang + Vector3(sx * 0.09, -0.1, sz * 0.09)), m["iron"], false, 0.0, false)
	_fk.box(Vector3(0.15, 0.22, 0.15), Transform3D(Basis.IDENTITY, hang - Vector3(0.0, 0.1, 0.0)), m["lamp"], false, 0.0, false)
	var l := _omni(_fk.frame * (hang - Vector3(0.0, 0.1, 0.0)), Color(1.0, 0.66, 0.34), 10.0, 1.6)
	l.light_volumetric_fog_energy = 5.0

# Stairs down off the deck to the mud: treads on two stringers, the last step
# standing in the water.
func _mire_stairs(cx: float, z_foot: float) -> void:
	var m: Dictionary = _mm
	var n := _mire_treads()
	# what you and the garrison walk on: a slab laid along the treads' nosings,
	# from a metre out in front of the first to the front of the last (2026-11-16,
	# asked for: a 0.5 m riser is all a soldier's stride takes, and they stuck
	# and stumbled on every one). The treads under it stay as they look, and
	# their solid stands just under it (a tread's own collider a few centimetres
	# proud of the slab stopped a man dead), all but the last, the landing.
	var run := float(n) + 0.1                 # (the nosings rise a riser a tread: from just under the floor a metre out to the deck at the last tread's front)
	var rise := run * MIRE_DECK / float(n)
	var slope := atan2(rise, run)
	var mid := Vector3(cx, MIRE_DECK - rise * 0.5, z_foot + float(n) - 1.0 - run * 0.5)
	_fk.collide_box(Vector3(4.0, 0.3, sqrt(rise * rise + run * run)),
		Transform3D(Basis(Vector3.RIGHT, -slope), mid + Vector3(0.0, -0.15 * cos(slope), 0.15 * sin(slope))))
	for i in n:
		var sh := MIRE_DECK * float(i + 1) / float(n)
		var z := z_foot + (float(i) + 0.5)
		if i < n - 1:
			_fk.collide_box(Vector3(4.0, sh - 0.25, 1.35), Transform3D(Basis.IDENTITY, Vector3(cx, (sh - 0.25) * 0.5, z)))
		else:
			_fk.collide_box(Vector3(4.0, sh, 1.175), Transform3D(Basis.IDENTITY, Vector3(cx, sh * 0.5, z + 0.0875)))   # (the landing: from the slab's head on)
		for k in 4:
			_fk.box(Vector3(0.95, 0.07, 1.3), Transform3D(Basis(Vector3.UP, randf_range(-0.02, 0.02)), Vector3(cx - 1.5 + float(k), sh - 0.035, z)), m["board_z"], false, 0.012)
		_fk.box(Vector3(4.0, sh - 0.07, 0.12), Transform3D(Basis.IDENTITY, Vector3(cx, (sh - 0.07) * 0.5, z - 0.6)), m["beam"], false, 0.01, false)
	for s in [-2.0, 2.0]:
		var a := Vector3(cx + s, 0.0, z_foot)
		var b := Vector3(cx + s, MIRE_DECK, z_foot + float(n))
		var d := b - a
		_fk.box(Vector3(0.12, d.length(), 0.3), Transform3D(_basis_along(d), (a + b) * 0.5), m["beam"], false, 0.02)

# A stilt platform over the old collider: decking in rows of boards with their
# butt joints staggered, a fascia round the edge, joists under, and piles at
# the corners (the old colliders) and every three metres round the rim, the
# corner ones standing proud as posts.
func _mire_platform(c: Vector3, hw: float, hd: float) -> void:
	var m: Dictionary = _mm
	var top := MIRE_DECK
	_fk.collide_box(Vector3(hw * 2.0, 0.4, hd * 2.0), Transform3D(Basis.IDENTITY, c + Vector3(0.0, top - 0.2, 0.0)))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.x * 17.0 + c.z * 5.0) + 313
	var rows := int(hd * 2.0 / 0.27)
	for r in rows:
		var z := c.z - hd + (float(r) + 0.5) * hd * 2.0 / float(rows)
		var x := c.x - hw
		var piece := rng.randf_range(1.2, 4.0)
		while x < c.x + hw - 0.05:
			var len := minf(piece, c.x + hw - x)
			var mat: Material = m["board_x"] if rng.randf() < 0.6 else m["board_x2"]
			_fk.box(Vector3(len - 0.015, 0.07, 0.25), Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.015, 0.015), rng.randf_range(-0.01, 0.01), 0.0)),
				Vector3(x + len * 0.5, top - 0.035 - rng.randf_range(0.0, 0.02), z)), mat, false, 0.012)
			x += len
			piece = rng.randf_range(3.0, 4.5)
	for s in [-1.0, 1.0]:
		_fk.box(Vector3(hw * 2.0 + 0.24, 0.32, 0.12), Transform3D(Basis.IDENTITY, Vector3(c.x, top - 0.2, c.z + s * (hd + 0.06))), m["beam"], false, 0.02)
		_fk.box(Vector3(0.12, 0.32, hd * 2.0 + 0.24), Transform3D(Basis.IDENTITY, Vector3(c.x + s * (hw + 0.06), top - 0.2, c.z)), m["beam"], false, 0.02)
	var nj := maxi(2, int(hw * 2.0 / 1.5))
	for k in nj + 1:
		var jx := c.x - hw + 0.2 + (hw * 2.0 - 0.4) * float(k) / float(nj)
		_fk.box(Vector3(0.12, 0.22, hd * 2.0), Transform3D(Basis.IDENTITY, Vector3(jx, top - 0.18, c.z)), m["beam"], false, 0.01, false)
	var piles: Array = []
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			piles.append([Vector3(c.x + cx * (hw - 0.5), 0.0, c.z + cz * (hd - 0.5)), 1.0])
	var x2 := -hw + 3.0
	while x2 < hw - 1.5:
		for s in [-1.0, 1.0]:
			piles.append([Vector3(c.x + x2, 0.0, c.z + s * (hd - 0.3)), 0.0])
		x2 += 3.0
	var z2 := -hd + 3.0
	while z2 < hd - 1.5:
		for s in [-1.0, 1.0]:
			piles.append([Vector3(c.x + s * (hw - 0.3), 0.0, c.z + z2), 0.0])
		z2 += 3.0
	for pl in piles:
		var pp: Vector3 = pl[0]
		var proud: float = float(pl[1]) * rng.randf_range(0.7, 1.1)
		var h := top - 0.1 + 0.6 + proud
		_fk.cyl(0.2, 0.17, h, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.03, 0.03), 0.0, rng.randf_range(-0.03, 0.03))), Vector3(pp.x, -0.6 + h * 0.5, pp.z)), m["pile"], false, 9)
		_fk.collide_cyl(0.22, top + 0.45, Transform3D(Basis.IDENTITY, Vector3(pp.x, (top - 0.75) * 0.5, pp.z)))
	# braced round the rim, so it stands as a trestle
	var lo := MIRE_WATER + 0.3
	var hi := top - 0.55
	for side: float in [-1.0, 1.0]:
		for along_x: bool in [true, false]:
			var half := hw if along_x else hd
			var out := (hd if along_x else hw) - 0.4
			var us: Array = [-half + 0.5]
			var u := -half + 3.0
			while u < half - 1.5:
				us.append(u)
				u += 3.0
			us.append(half - 0.5)
			for i in us.size() - 1:
				var y0 := lo if i % 2 == 0 else hi
				var p0 := Vector3(c.x + float(us[i]), y0, c.z + side * out) if along_x else Vector3(c.x + side * out, y0, c.z + float(us[i]))
				var p1 := Vector3(c.x + float(us[i + 1]), lo + hi - y0, c.z + side * out) if along_x else Vector3(c.x + side * out, lo + hi - y0, c.z + float(us[i + 1]))
				_mire_brace(p0, p1)

# A fisherman's shack on a platform, its back to the swamp and its door to the
# middle of the deck: plank walls (cover), a window lit warm from inside and
# the light spilling out of the door into the mist, a rusted tin roof, a lamp
# by the door, barrels and a crate against it.
func _mire_shack(c: Vector3, out: Vector3) -> void:
	var m: Dictionary = _mm
	var top := MIRE_DECK
	var xf := Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), Vector3(c.x, top, c.z))
	var W := 3.0
	var D := 3.2
	var H := 2.4
	var wall: Material = m["board_z"]
	_no_spawn.append([_fk.frame * Vector3(c.x, top, c.z), 2.4])     # (2.4 m inside: no man of the garrison stands in it; c is in the frame _mire_put set)
	var put := func(size: Vector3, p: Vector3, mat: Material, collide: bool) -> void:
		_fk.box(size, xf * Transform3D(Basis.IDENTITY, p), mat, collide, 0.015)
	put.call(Vector3(W, H, 0.1), Vector3(0.0, H * 0.5, D * 0.5), wall, true)                     # back
	put.call(Vector3(0.1, H, D), Vector3(W * 0.5, H * 0.5, 0.0), wall, true)                    # plain side
	# the window side: round a window 0.9 wide, from 1.1 to 1.8 up
	put.call(Vector3(0.1, 1.1, D), Vector3(-W * 0.5, 0.55, 0.0), wall, true)
	put.call(Vector3(0.1, H - 1.8, D), Vector3(-W * 0.5, 1.8 + (H - 1.8) * 0.5, 0.0), wall, true)
	put.call(Vector3(0.1, 0.7, D * 0.5 - 0.45 + 0.2), Vector3(-W * 0.5, 1.45, -(D * 0.25 + 0.225) + 0.1), wall, true)
	put.call(Vector3(0.1, 0.7, D * 0.5 - 0.45 - 0.2), Vector3(-W * 0.5, 1.45, D * 0.25 + 0.225 + 0.1), wall, true)
	put.call(Vector3(0.02, 0.62, 0.82), Vector3(-W * 0.5 + 0.03, 1.45, 0.2), m["window"], false)
	for k in 2:
		put.call(Vector3(0.06, 0.04, 0.9), Vector3(-W * 0.5 - 0.02, 1.1 + float(k) * 0.7, 0.2), m["beam"], false)
	# the front, round a door 1.0 wide at x = 0.4
	put.call(Vector3(W * 0.5 - 0.1, H, 0.1), Vector3(-W * 0.25 - 0.05 + 0.0, H * 0.5, -D * 0.5), wall, true)
	put.call(Vector3(W * 0.5 - 0.9, H, 0.1), Vector3(W * 0.25 + 0.45 + 0.0, H * 0.5, -D * 0.5), wall, true)
	put.call(Vector3(1.0, H - 2.0, 0.1), Vector3(0.4, 2.0 + (H - 2.0) * 0.5, -D * 0.5), wall, true)
	put.call(Vector3(1.0, 2.0, 0.02), Vector3(0.4, 1.0, D * 0.5 - 0.12), m["iron"], false)        # the dark inside, seen through the door
	# battens down the board joints, outside
	var bx := -W * 0.5 + 0.15
	while bx < W * 0.5 - 0.1:
		put.call(Vector3(0.05, H, 0.03), Vector3(bx, H * 0.5, D * 0.5 + 0.065), m["beam"], false)
		if absf(bx - 0.4) > 0.6:
			put.call(Vector3(0.05, H, 0.03), Vector3(bx, H * 0.5, -D * 0.5 - 0.065), m["beam"], false)
		bx += 0.3
	var bz := -D * 0.5 + 0.15
	while bz < D * 0.5 - 0.1:
		put.call(Vector3(0.03, H, 0.05), Vector3(W * 0.5 + 0.065, H * 0.5, bz), m["beam"], false)
		if absf(bz - 0.2) > 0.5:
			put.call(Vector3(0.03, H, 0.05), Vector3(-W * 0.5 - 0.065, H * 0.5, bz), m["beam"], false)
		else:
			put.call(Vector3(0.03, 1.1, 0.05), Vector3(-W * 0.5 - 0.065, 0.55, bz), m["beam"], false)
			put.call(Vector3(0.03, H - 1.8, 0.05), Vector3(-W * 0.5 - 0.065, 1.8 + (H - 1.8) * 0.5, bz), m["beam"], false)
		bz += 0.3
	# corner posts, and a roof of tin on a ridge running front to back
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			put.call(Vector3(0.14, H, 0.14), Vector3(sx * (W * 0.5 + 0.02), H * 0.5, sz * (D * 0.5 + 0.02)), m["beam"], false)
	for sx in [-1.0, 1.0]:
		_fk.box(Vector3(W * 0.5 + 0.55, 0.04, D + 0.7), xf * Transform3D(Basis(Vector3.BACK, sx * 0.36), Vector3(sx * (W * 0.25 + 0.2), H + 0.38, 0.0)), m["tin"], false, 0.0)
	put.call(Vector3(0.16, 0.12, D + 0.8), Vector3(0.0, H + 0.62, 0.0), m["tin"], false)
	for k in 3:                                                                                  # the gables, in stepped boards
		var gw := W - float(k) * 0.85
		for sz in [-1.0, 1.0]:
			put.call(Vector3(gw, 0.2, 0.08), Vector3(0.0, H + 0.1 + float(k) * 0.19, sz * D * 0.5), wall, false)
	var inside := _omni(_fk.frame * (xf * Vector3(0.0, 1.7, 0.3)), Color(1.0, 0.6, 0.3), 5.0, 0.9)
	inside.light_volumetric_fog_energy = 2.0
	# the lamp by the door, on a bracket
	var lp := xf * Vector3(-0.35, 2.05, -D * 0.5 - 0.3)
	put.call(Vector3(0.04, 0.04, 0.32), Vector3(-0.35, 2.2, -D * 0.5 - 0.16), m["iron"], false)
	_fk.box(Vector3(0.13, 0.2, 0.13), Transform3D(Basis.IDENTITY, lp), m["lamp"], false, 0.0, false)
	_fk.box(Vector3(0.18, 0.03, 0.18), Transform3D(Basis.IDENTITY, lp + Vector3(0.0, 0.12, 0.0)), m["iron"], false, 0.0, false)
	var l := _omni(_fk.frame * lp, Color(1.0, 0.66, 0.34), 7.0, 1.1)
	l.light_volumetric_fog_energy = 2.4
	# barrels and a crate, against the walls
	for e in [[Vector3(W * 0.5 + 0.45, 0.0, -D * 0.5 + 0.3), 0.32], [Vector3(W * 0.5 + 0.45, 0.0, -D * 0.5 + 1.0), 0.3]]:
		var bp: Vector3 = xf * (e[0] as Vector3)
		_fk.cyl(float(e[1]), float(e[1]) * 0.92, 0.9, Transform3D(Basis.IDENTITY, Vector3(bp.x, top + 0.45, bp.z)), m["barrel"], true, 12)
		for y in [0.18, 0.72]:
			_fk.cyl(float(e[1]) + 0.012, float(e[1]) + 0.012, 0.05, Transform3D(Basis.IDENTITY, Vector3(bp.x, top + y, bp.z)), m["iron"], false, 12, false)
	put.call(Vector3(0.8, 0.7, 0.8), Vector3(-W * 0.5 - 0.5, 0.35, D * 0.5 - 0.6), m["board_x"], true)

# A corner lookout: four poles off the deck holding a sagging canvas, a lamp
# hung under it, crates for a seat.
func _mire_lookout(c: Vector3) -> void:
	var m: Dictionary = _mm
	var top := MIRE_DECK
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_fk.cyl(0.07, 0.06, 2.7, Transform3D(Basis.IDENTITY, c + Vector3(sx * 3.5, top + 1.35, sz * 3.5)), m["pile"], false, 6)
	for k in 4:
		var u := (float(k) + 0.5) / 4.0
		var y := top + 2.6 - 0.35 * sin(u * PI)
		_fk.box(Vector3(7.2, 0.025, 1.8), Transform3D(Basis(Vector3.RIGHT, (0.5 - u) * 0.35), c + Vector3(0.0, y, -3.5 + u * 7.0)), m["canvas"], false, 0.0, false)
	var hang := c + Vector3(0.0, top + 2.0, 0.0)
	_fk.box(Vector3(0.15, 0.22, 0.15), Transform3D(Basis.IDENTITY, hang), m["lamp"], false, 0.0, false)
	_fk.box(Vector3(0.2, 0.03, 0.2), Transform3D(Basis.IDENTITY, hang + Vector3(0.0, 0.12, 0.0)), m["iron"], false, 0.0, false)
	var l := _omni(_fk.frame * hang, Color(1.0, 0.66, 0.34), 9.0, 1.3)
	l.light_volumetric_fog_energy = 2.4
	_fk.box(Vector3(0.7, 0.6, 0.7), Transform3D(Basis(Vector3.UP, 0.3), c + Vector3(2.8, top + 0.3, -2.6)), m["board_x2"], true, 0.015)

# The stonework: the shrine at the heart of it, the half-sunken walls, the
# drowned colonnade, the mud mounds; and the logs lying in the water.
# The shrine, on the platform at the frame's origin (the first clearing's).
func _mire_shrine() -> void:
	var m: Dictionary = _mm
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var top := MIRE_DECK
	# ---- the shrine: flagged floor, two broken walls, four broken pillars,
	# the idol on its plinth among candles, lamps at the deck's corners ----
	_fk.box(Vector3(9.0, 0.03, 9.6), Transform3D(Basis.IDENTITY, Vector3(0.0, top + 0.012, 0.0)), m["masonry"], false, 0.01, false)
	var heights := [1.9, 2.6, 2.9, 2.4, 1.5]
	for wz in [4.2, -4.2]:
		for k in 5:
			var x := -2.0 + float(k)
			var hk: float = heights[(k + (2 if wz < 0.0 else 0)) % 5]
			_fk.collide_box(Vector3(1.0, hk, 0.6), Transform3D(Basis.IDENTITY, Vector3(x, top + hk * 0.5, wz)))
			var rows := int(hk / 0.48)
			for r in rows:
				var bh := 0.47 if r < rows - 1 else hk - 0.48 * float(rows - 1) - 0.01
				_fk.box(Vector3(0.97 - rng.randf_range(0.0, 0.06), bh, 0.6 - rng.randf_range(0.0, 0.05)),
					Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(-0.03, 0.03), rng.randf_range(-0.02, 0.02))),
					Vector3(x + rng.randf_range(-0.03, 0.03), top + 0.24 + float(r) * 0.48 + (bh - 0.47) * 0.5, wz + rng.randf_range(-0.03, 0.03))), m["masonry"], false, 0.05)
		_fk.box(Vector3(5.2, 0.2, 0.75), Transform3D(Basis.IDENTITY, Vector3(0.0, top + 0.1, wz)), m["stone"], false, 0.04)
	var pil := [[Vector3(3.1, 0, 4.2), 2.8], [Vector3(-3.1, 0, 4.2), 1.6], [Vector3(3.1, 0, -4.2), 3.4], [Vector3(-3.1, 0, -4.2), 2.1]]
	for pe in pil:
		var pp: Vector3 = pe[0]
		var ph: float = pe[1]
		_fk.box(Vector3(1.0, 0.3, 1.0), Transform3D(Basis.IDENTITY, Vector3(pp.x, top + 0.15, pp.z)), m["masonry"], false, 0.04)
		_fk.cyl(0.42, 0.4, ph, Transform3D(Basis.IDENTITY, Vector3(pp.x, top + 0.3 + ph * 0.5, pp.z)), m["stone"], true, 14)
		if ph > 2.5:
			_fk.box(Vector3(1.0, 0.26, 1.0), Transform3D(Basis.IDENTITY, Vector3(pp.x, top + 0.3 + ph + 0.13, pp.z)), m["masonry"], false, 0.05)
		else:
			_fk.cyl(0.4, 0.36, 0.3, Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(pp.x + 0.1, top + 0.3 + ph + 0.1, pp.z)), m["stone"], false, 14)
	# the idol: a hunched, hooded thing of moss-eaten stone
	_fk.collide_box(Vector3(1.5, 2.7, 1.5), Transform3D(Basis.IDENTITY, Vector3(0.0, top + 1.35, 0.0)))
	_fk.box(Vector3(1.5, 0.7, 1.5), Transform3D(Basis.IDENTITY, Vector3(0.0, top + 0.35, 0.0)), m["masonry"], false, 0.06)
	for e in [[Vector3(0.95, 0.55, 0.8), 0.98], [Vector3(0.82, 0.5, 0.7), 1.5], [Vector3(1.0, 0.28, 0.6), 1.86]]:
		_fk.box(e[0], Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0.0, top + float(e[1]), 0.02)), m["stone"], false, 0.12)
	var head := FortKit.rock(4243, Vector3(0.6, 0.62, 0.62))
	_fk.arrays(head.surface_get_arrays(0), Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0.0, top + 2.22, -0.06)), m["stone"])
	for sx in [-1.0, 1.0]:
		_fk.box(Vector3(0.1, 0.07, 0.06), Transform3D(Basis.IDENTITY, Vector3(sx * 0.12, top + 2.27, -0.33)), m["iron"], false, 0.0, false)
		_fk.cyl(0.07, 0.015, 0.4, Transform3D(Basis(Vector3.BACK, sx * 0.7), Vector3(sx * 0.27, top + 2.55, 0.0)), m["stone"], false, 8)
	# candles about its feet, and offerings
	var flames: Array = []
	for k in 11:
		var a := TAU * float(k) / 11.0 + rng.randf_range(-0.2, 0.2)
		var r := 0.62 if k % 2 == 0 else rng.randf_range(1.1, 1.5)
		var base := Vector3(cos(a) * r, top + (0.7 if r < 0.7 else 0.03), sin(a) * r)
		var ch := rng.randf_range(0.08, 0.26)
		_fk.cyl(0.03, 0.028, ch, Transform3D(Basis.IDENTITY, base + Vector3(0.0, ch * 0.5, 0.0)), m["candle"], false, 6, false)
		_fk.box(Vector3(0.02, 0.05, 0.02), Transform3D(Basis.IDENTITY, base + Vector3(0.0, ch + 0.03, 0.0)), m["flame"], false, 0.0, false)
		flames.append(base)
	var cl := _omni(_fk.frame * Vector3(0.0, top + 1.1, 0.0), Color(1.0, 0.62, 0.3), 6.0, 1.4)
	cl.light_volumetric_fog_energy = 2.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_mire_lantern(Vector3(sx * 8.85, top, sz * 8.85), Vector3(sx, 0.0, 0.0))

# The stone and the wood in the water along the way: the half-sunken walls,
# the drowned colonnade, the mud mounds, the logs.
func _mire_structures() -> void:
	var m: Dictionary = _mm
	var rng := RandomNumberGenerator.new()
	rng.seed = 4243
	# ---- the half-sunken walls, each a run of broken courses with a column
	# stump beside it and fallen blocks in the water ----
	for e in MIRE_RUINS:
		var rp := mire_pt(float(e[0]), float(e[1]))
		var w: float = e[2]
		var h: float = e[3]
		var t: float = e[4]
		var xf := Transform3D(Basis(Vector3.UP, mire_yaw(float(e[0])) + float(e[5])), rp)
		var cols := maxi(3, int(w / 0.8))
		var cw := w / float(cols)
		for k in cols:
			var x := -w * 0.5 + (float(k) + 0.5) * cw
			var edge := minf(float(k), float(cols - 1 - k))
			var hk := h * clampf(0.45 + 0.25 * edge + rng.randf_range(-0.1, 0.15), 0.35, 1.0)
			_fk.collide_box(Vector3(cw, hk, t), xf * Transform3D(Basis.IDENTITY, Vector3(x, hk * 0.5, 0.0)))
			var rows := maxi(1, int(hk / 0.45))
			for r in rows:
				var bh := 0.44 if r < rows - 1 else maxf(0.2, hk - 0.45 * float(rows - 1) - 0.01)
				_fk.box(Vector3(cw - rng.randf_range(0.02, 0.08), bh, t - rng.randf_range(0.0, 0.08)),
					xf * Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(-0.04, 0.04), rng.randf_range(-0.02, 0.02))),
					Vector3(x + rng.randf_range(-0.04, 0.04), 0.22 + float(r) * 0.45 + (bh - 0.44) * 0.5, rng.randf_range(-0.04, 0.04))), m["masonry"], false, 0.06)
		var sp: Vector3 = xf * Vector3(w * 0.5 + 1.3, 0.0, 0.9)
		_fk.cyl(0.58, 0.55, 1.4, Transform3D(Basis.IDENTITY, Vector3(sp.x, 0.7, sp.z)), m["stone"], true, 14)
		for k in 3:
			var fb: Vector3 = xf * Vector3(rng.randf_range(-w * 0.5, w * 0.5), 0.0, rng.randf_range(0.9, 2.2) * (1.0 if k % 2 == 0 else -1.0))
			_fk.box(Vector3(0.9, 0.45, 0.6), Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf(), rng.randf_range(-0.3, 0.3))), Vector3(fb.x, 0.3, fb.z)), m["masonry"], false, 0.06)
	# ---- the drowned colonnade ----
	for k in MIRE_COLS.size():
		var ch: float = MIRE_COLS[k][2]
		var cp := mire_pt(float(MIRE_COLS[k][0]), float(MIRE_COLS[k][1]))
		_fk.collide_cyl(0.7, ch, Transform3D(Basis.IDENTITY, cp + Vector3(0.0, 1.0, 0.0)))
		var top_y := 1.0 + ch * 0.5
		_fk.box(Vector3(1.7, 0.55, 1.7), Transform3D(Basis.IDENTITY, cp + Vector3(0.0, 0.27, 0.0)), m["masonry"], false, 0.06)
		_fk.cyl(0.66, 0.6, top_y - 0.55, Transform3D(Basis.IDENTITY, cp + Vector3(0.0, 0.55 + (top_y - 0.55) * 0.5, 0.0)), m["stone"], false, 16)
		for f in 8:                                                    # the fluting
			var a := TAU * float(f) / 8.0
			_fk.box(Vector3(0.1, top_y - 0.75, 0.1), Transform3D(Basis(Vector3.UP, a), cp + Vector3(cos(a) * 0.62, 0.55 + (top_y - 0.75) * 0.5, sin(a) * 0.62)), m["stone"], false, 0.03, false)
		if ch > 4.0:
			_fk.box(Vector3(1.6, 0.4, 1.6), Transform3D(Basis.IDENTITY, cp + Vector3(0.0, top_y + 0.2, 0.0)), m["masonry"], false, 0.07)
		else:
			_fk.cyl(0.6, 0.55, 0.35, Transform3D(Basis.from_euler(Vector3(0.35, rng.randf(), 0.2)), cp + Vector3(0.1, top_y + 0.08, 0.0)), m["stone"], false, 14)
		if k % 2 == 0:
			var dp := cp + Vector3(rng.randf_range(-2.5, 2.5), 0.25, rng.randf_range(1.5, 2.5))
			_fk.cyl(0.6, 0.6, 1.3, Transform3D(Basis.from_euler(Vector3(PI * 0.5, rng.randf() * TAU, 0.0)), dp), m["stone"], false, 14)
	# ---- the mud mounds: low islands of rooty mud ----
	var mound := FortKit.rock(4250, Vector3.ONE).surface_get_arrays(0)
	for e in MIRE_MOUNDS:
		var mp := mire_pt(float(e[0]), float(e[1]))
		_fk.collide_box(Vector3(4.0, 1.0, 4.0), Transform3D(Basis(Vector3.UP, float(e[2])), mp + Vector3(0.0, 0.4, 0.0)))
		_fk.arrays(mound, Transform3D(Basis(Vector3.UP, float(e[2])).scaled(Vector3(5.6, 1.5, 5.6)), mp + Vector3(0.0, 0.18, 0.0)), m["mud"])
	# ---- logs lying in the water ----
	for e0 in MIRE_LOGS:
		var e := [mire_pt(float(e0[0]), float(e0[1]), 0.31), mire_yaw(float(e0[0])) + float(e0[2])]
		var lp: Vector3 = e[0]
		var lb := Basis(Vector3.UP, float(e[1])) * Basis(Vector3.BACK, PI * 0.5 + rng.randf_range(-0.1, 0.1))
		var ll := rng.randf_range(4.0, 7.0)
		_fk.cyl(0.32, 0.24, ll, Transform3D(lb, lp), m["bark"], false, 10)
		_fk.cyl(0.07, 0.03, 1.4, Transform3D(Basis(Vector3.UP, float(e[1])) * Basis(Vector3.RIGHT, 0.9), lp + Basis(Vector3.UP, float(e[1])) * Vector3(0.0, 0.5, ll * 0.2)), m["bark"], false, 6)

# Is this spot clear of the timber, the ruins, the columns and the mounds, and
# on the way (or up its banks, `bank` metres past its edge)?
func _mire_clear(p: Vector3, margin: float, bank := 0.0) -> bool:
	for e in _mire_keep:
		var l: Vector3 = (e[0] as Transform3D).affine_inverse() * p - (e[1] as Vector3)
		if absf(l.x) < float(e[2]) + margin and absf(l.z) < float(e[3]) + margin:
			return false
	for e in MIRE_RUINS:
		var c := mire_pt(float(e[0]), float(e[1]))
		if Vector2(p.x - c.x, p.z - c.z).length() < 3.5 + margin:
			return false
	for e in MIRE_MOUNDS:
		var c := mire_pt(float(e[0]), float(e[1]))
		if Vector2(p.x - c.x, p.z - c.z).length() < 2.8 + margin:
			return false
	for e in MIRE_COLS:
		var c := mire_pt(float(e[0]), float(e[1]))
		if Vector2(p.x - c.x, p.z - c.z).length() < 1.5 + margin:
			return false
	var n := mire_near(p)
	if n.x <= 1.0 or n.x >= mire_len() - 1.0:
		return bank > 0.0 and n.z < mire_half(clampf(n.x, 0.0, mire_len())) + bank
	return absf(n.y) < mire_half(n.x) - 0.5 - margin + bank

# A spot somewhere on the way (the caller checks it is clear).
func _mire_rand(rng: RandomNumberGenerator) -> Vector3:
	var s := rng.randf_range(3.0, mire_len() - 3.0)
	var w := mire_half(s) - 1.0
	return mire_pt(s, rng.randf_range(-w, w))

# A spot along the way's edges - from just inside it to `out` metres up its
# banks, round its ends too - set on the ground there.
func _mire_edge_rand(rng: RandomNumberGenerator, out := 6.0) -> Vector3:
	var L := mire_len()
	var s := rng.randf_range(-8.0, L + 8.0)
	var sc := clampf(s, 0.0, L)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var w := mire_half(sc)
	var a := side * (w + rng.randf_range(-2.5, out))
	if s != sc:
		a *= rng.randf()                      # (the ends: anywhere across them)
	var t := mire_dir(sc)
	var p := mire_pt(sc, a) + Vector3(t.x, 0.0, t.y) * (s - sc)
	var n := mire_near(p)
	p.y = maxf(0.0, _mire_mount_h(n.z - mire_half(clampf(n.x, 0.0, L)), p.x, p.z) - 0.6)
	return p

# The trees: big mossy cypress through the swamp and a crowd of them round
# its edge where the mist takes them, dead snags among them, knees standing
# out of the water round every big trunk. Six cypress and three snag shapes,
# instanced.
var _mire_trunks: Array = []      # [position, radius] of every trunk (for the reeds)
func _mire_trees() -> void:
	var m: Dictionary = _mm
	var rng := RandomNumberGenerator.new()
	rng.seed = 7070
	var cyps: Array = []
	for k in 6:
		cyps.append(MireKit.cypress(900 + k, [17.0, 20.0, 23.0, 15.0, 25.0, 19.0][k], m["bark"], m["moss"], m["leaf"], k != 3))
	var snags: Array = []
	for k in 3:
		snags.append(MireKit.snag(950 + k, [6.0, 8.5, 11.0][k], m["bark"]))
	var spots: Array = []
	# big trunks standing in the way itself, well apart...
	var tries := 0
	while spots.size() < 24 and tries < 2000:
		tries += 1
		var p := _mire_rand(rng)
		if not _mire_clear(p, 1.8):
			continue
		var near := false
		for s in spots:
			if ((s[0] as Vector3) - p).length() < 9.0:
				near = true
				break
		if not near:
			spots.append([p, true])
	# ...and a crowd of them along both edges and up the mountains' feet
	tries = 0
	while spots.size() < 154 and tries < 6000:
		tries += 1
		var p := _mire_edge_rand(rng)
		if not _mire_clear(p, 1.8, 7.0):
			continue
		var crowd := false
		for s in spots:
			if ((s[0] as Vector3) - p).length() < 5.5:
				crowd = true
				break
		if not crowd:
			spots.append([p, false])
	var per_tree: Array = []
	for k in 6:
		per_tree.append([])
	for s in spots:
		var p: Vector3 = s[0]
		var k := rng.randi() % 6
		var sc := rng.randf_range(0.85, 1.15)
		(per_tree[k] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), p))
		var h: float = [17.0, 20.0, 23.0, 15.0, 25.0, 19.0][k] * sc
		var r := h * 0.028 * 1.35
		_fk.collide_cyl(r, 6.0, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 3.0, 0.0)))
		_mire_trunks.append([p, r * 2.2])
		for j in rng.randi_range(4, 8):                                    # its knees
			var a := rng.randf() * TAU
			var kd := rng.randf_range(r * 2.4, r * 2.4 + 2.5)
			var kp := p + Vector3(cos(a) * kd, 0.0, sin(a) * kd)
			if not _mire_clear(kp, 0.3):
				continue
			var kh := rng.randf_range(0.5, 1.0)
			_fk.cyl(rng.randf_range(0.1, 0.17), 0.025, kh, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.15, 0.15), 0.0, rng.randf_range(-0.15, 0.15))), kp + Vector3(0.0, 0.1 + kh * 0.5, 0.0)), m["bark"], false, 7)
	for k in 6:
		_mire_instances(cyps[k], per_tree[k], true)
	var snag_at: Array = [[], [], []]
	var snag_spots: Array = []
	for e in MIRE_MOUNDS.slice(0, 2):
		snag_spots.append(mire_pt(float(e[0]), float(e[1]), 0.6))     # (one up on a mound)
	var st := 0
	while snag_spots.size() < 16 and st < 800:
		st += 1
		var sp := _mire_rand(rng)
		if _mire_clear(sp, 1.2):
			snag_spots.append(sp)
	for p: Vector3 in snag_spots:
		if p.y > 0.0 or _mire_clear(p, 1.2):
			(snag_at[snag_at.size() - 1 if p.y > 0.0 else rng.randi() % 3] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, 0.0, p.z)))
			_fk.collide_cyl(0.32, 4.0, Transform3D(Basis.IDENTITY, Vector3(p.x, 2.0, p.z)))
			_mire_trunks.append([Vector3(p.x, 0.0, p.z), 0.8])
	for k in 3:
		_mire_instances(snags[k], snag_at[k], true)

func _mire_instances(mesh: Mesh, xfs: Array, shadow: bool) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	Build.props(mm, {transform_format = MultiMesh.TRANSFORM_3D, mesh = mesh, instance_count = xfs.size()})
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

# The growing things: reeds and cattails in clumps round the trunks, the ruins
# and the mounds and thick along the edge; grass on the mounds; lily pads
# spread in rafts across the open water.
func _mire_vegetation() -> void:
	var m: Dictionary = _mm
	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	var centres: Array = []
	for t in _mire_trunks:
		for k in 2:
			var a := rng.randf() * TAU
			centres.append((t[0] as Vector3) + Vector3(cos(a), 0.0, sin(a)) * (float(t[1]) + rng.randf_range(0.5, 2.0)))
	for e in MIRE_RUINS:
		for k in 2:
			centres.append(mire_pt(float(e[0]), float(e[1])) + Vector3(rng.randf_range(-3.0, 3.0), 0.0, rng.randf_range(-3.0, 3.0)))
	for e in MIRE_MOUNDS:
		for k in 3:
			centres.append(mire_pt(float(e[0]), float(e[1])) + Vector3(rng.randf_range(-3.5, 3.5), 0.0, rng.randf_range(-3.5, 3.5)))
	for k in 95:
		centres.append(_mire_rand(rng))
	var tufts: Array = []
	var heads: Array = []
	for c in centres:
		for k in rng.randi_range(6, 13):
			var p := (c as Vector3) + Vector3(rng.randf_range(-1.4, 1.4), 0.0, rng.randf_range(-1.4, 1.4))
			if not _mire_clear(p, 0.4):
				continue
			var s := rng.randf_range(0.75, 1.25)
			tufts.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.85, 1.25), s)), Vector3(p.x, MIRE_WATER - 0.25, p.z)),
				Color(rng.randf_range(0.8, 1.1), rng.randf_range(0.85, 1.05), rng.randf_range(0.7, 0.95))])
			if rng.randf() < 0.3:
				heads.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), 0.0, rng.randf_range(-0.1, 0.1))), Vector3(p.x, MIRE_WATER + rng.randf_range(1.0, 1.6), p.z)))
	var reed_mesh := FortKit.tuft_mesh(0.75, 1.7, m["reed"])
	var mm := MultiMesh.new()
	Build.props(mm, {
		transform_format = MultiMesh.TRANSFORM_3D, use_colors = true, mesh = reed_mesh,
		instance_count = tufts.size(),
	})
	for i in tufts.size():
		mm.set_instance_transform(i, tufts[i][0])
		mm.set_instance_color(i, tufts[i][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_mire_instances(MireKit.cattail_mesh(m["cattail"]), heads, false)
	# grass on the mounds
	var grass: Array = []
	for e in MIRE_MOUNDS:
		var mp := mire_pt(float(e[0]), float(e[1]))
		for k in 40:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 2.6
			var y := 0.18 + 0.75 * (1.0 - r * r / 7.0)
			grass.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 0.9)), mp + Vector3(cos(a) * r, y, sin(a) * r)), Color(0.9, 0.95, 0.8)])
	var gmesh := FortKit.tuft_mesh(0.8, 0.7, m["reed"])
	var gm := MultiMesh.new()
	Build.props(gm, {
		transform_format = MultiMesh.TRANSFORM_3D, use_colors = true, mesh = gmesh,
		instance_count = grass.size(),
	})
	for i in grass.size():
		gm.set_instance_transform(i, grass[i][0])
		gm.set_instance_color(i, grass[i][1])
	var gmi := MultiMeshInstance3D.new()
	gmi.multimesh = gm
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gmi)
	# lily pads, in rafts on the open water
	var pads: Array = []
	for k in 64:
		var c := _mire_rand(rng)
		var spread := rng.randf_range(1.5, 4.0)
		for j in rng.randi_range(10, 26):
			var p := c + Vector3(rng.randf_range(-spread, spread), 0.0, rng.randf_range(-spread, spread))
			if not _mire_clear(p, 0.2):
				continue
			var s := rng.randf_range(0.35, 0.8)
			pads.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, 1.0, s)), Vector3(p.x, MIRE_WATER + 0.008, p.z)),
				Color(rng.randf_range(0.8, 1.15), rng.randf_range(0.85, 1.1), rng.randf_range(0.7, 1.0))])
	var lm := MultiMesh.new()
	Build.props(lm, {
		transform_format = MultiMesh.TRANSFORM_3D, use_colors = true, mesh = MireKit.lily_mesh(m["lily"]),
		instance_count = pads.size(),
	})
	for i in pads.size():
		lm.set_instance_transform(i, pads[i][0])
		lm.set_instance_color(i, pads[i][1])
	var lmi := MultiMeshInstance3D.new()
	lmi.multimesh = lm
	lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lmi)

# What moves in the air: will-o'-wisps wandering low over the water with their
# cold light in the mist, spores and motes hanging everywhere, and midges in
# clouds over the reeds.
func _mire_life() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9090
	var glow := StandardMaterial3D.new()
	Build.props(glow, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
		albedo_texture = Fx._glow_tex(), albedo_color = Color(0.5, 1.0, 0.65, 0.9),
	})
	var core := _pent_glow(Color(0.7, 1.0, 0.8), 4.0)
	for we in MIRE_WISPS:
		var w := mire_pt(float(we[0]), float(we[1]), float(we[2]))
		var n := Node3D.new()
		n.position = w
		add_child(n)
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		Build.props(sm, {radius = 0.07, height = 0.14, material = core})
		s.mesh = sm
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(s)
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.9, 0.9)
		qm.material = glow
		q.mesh = qm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(q)
		var l := OmniLight3D.new()
		Build.props(l, {
			light_color = Color(0.5, 1.0, 0.65), omni_range = 6.0, light_energy = 1.0,
			light_volumetric_fog_energy = 3.0,
		})
		n.add_child(l)
		_mire_wisps.append([n, l, w, rng.randf() * TAU])
	# the motes: pale specks hanging and drifting everywhere in the air
	var mote := StandardMaterial3D.new()
	Build.props(mote, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES,
		billboard_keep_scale = true, albedo_texture = Fx._glow_tex(), vertex_color_use_as_albedo = true,
	})
	var mq := QuadMesh.new()
	mq.size = Vector2(1.0, 1.0)
	mq.material = mote
	var motes := CPUParticles3D.new()
	Build.props(motes, {
		mesh = mq, amount = 900, lifetime = 16.0, preprocess = 16.0,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(55.0, 3.5, 55.0),
		position = Vector3(0.0, 3.5, 0.0), direction = Vector3(1.0, 0.1, 0.4), spread = 180.0,
		gravity = Vector3(0.0, -0.01, 0.0), initial_velocity_min = 0.04, initial_velocity_max = 0.22,
		scale_amount_min = 0.03, scale_amount_max = 0.07,
		color_ramp = Fx._ramp([[0.0, Color(0.85, 0.9, 0.75, 0.0)], [0.15, Color(0.85, 0.9, 0.75, 0.45)], [0.85, Color(0.85, 0.9, 0.75, 0.45)], [1.0, Color(0.85, 0.9, 0.75, 0.0)]]),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	add_child(motes)
	# midges, a buzzing cloud over a few of the reed beds
	var midge := StandardMaterial3D.new()
	Build.props(midge, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED,
		billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES, billboard_keep_scale = true,
		albedo_color = Color(0.05, 0.05, 0.04),
	})
	var dq := QuadMesh.new()
	dq.size = Vector2(0.025, 0.025)
	dq.material = midge
	for k in 9:
		var t: Array = _mire_trunks[rng.randi() % _mire_trunks.size()]
		var sw := CPUParticles3D.new()
		Build.props(sw, {
			mesh = dq, amount = 45, lifetime = 1.4, preprocess = 2.0,
			emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 0.7,
			direction = Vector3.UP, spread = 180.0, gravity = Vector3.ZERO, initial_velocity_min = 0.4,
			initial_velocity_max = 1.2, damping_min = 1.5, damping_max = 3.0,
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		})
		var a := rng.randf() * TAU
		sw.position = (t[0] as Vector3) + Vector3(cos(a), 0.0, sin(a)) * (float(t[1]) + 1.5) + Vector3(0.0, 1.5, 0.0)
		add_child(sw)

# The wisps wander: each drifts in slow loops round where it was put, bobbing,
# its light breathing.
func _mire_tick(delta: float) -> void:
	_mire_t += delta
	for w in _mire_wisps:
		var n: Node3D = w[0]
		var home: Vector3 = w[2]
		var ph: float = w[3]
		var t := _mire_t
		n.position = home + Vector3(sin(t * 0.21 + ph) * 3.0 + sin(t * 0.53 + ph * 2.0) * 0.8, sin(t * 0.9 + ph) * 0.35, cos(t * 0.17 + ph) * 3.0)
		(w[1] as OmniLight3D).light_energy = 0.85 + 0.3 * sin(t * 2.3 + ph) + 0.1 * sin(t * 7.1 + ph)

func _spawn_mire_bots() -> void:
	# a boss comes for you in the second clearing, halfway up the way
	if _boss_stage_setup(mire_pt(160.0, 0.0, 22.0)):
		return
	var up := MIRE_DECK + 0.5          # (on the deck)
	var P := func(list: Array) -> Array:
		var out: Array = []
		for e in list:
			out.append(mire_pt(float(e[0]), float(e[1]), float(e[2])))
		return out
	# the garrison is strung all along the way and owns the road: riflemen on
	# the platforms and the road and wading below, runners in the mud,
	# brutes holding the clearings, marksmen up the lookouts
	_pool("rifle", P.call([
		[24, 6, up], [40, 5.5, up], [52, 4.5, up], [70, -6, up], [74, 2, up], [96, -7.5, up],
		[118, -6, up], [160, -13, up], [160, 13, up], [160, 0, up], [185, 10, up], [205, 7.5, up],
		[220, 5.5, up], [250, -4, up], [254, 2, up], [262, 11, up],
		[136, -2.5, up], [235, 3.2, up], [275, -5.5, up], [296, -5, up],
		[48, -4, 1], [104, 3, 1], [140, 2, 1], [196, -4, 1], [232, -3, 1], [276, 4, 1], [296, -3, 1],
	]))
	_pool("runner", P.call([
		[45, -5, 1], [82, 8, 1], [110, 4, 1], [148, -7, 1], [172, -6, 1], [208, 4, 1], [240, 6, 1],
		[270, -6, 1], [300, 0, 1], [130, -3, 1],
	]))
	_pool("brute", P.call([[72, -1, up], [160, 0, 1], [252, -2, up], [286, 2, 1]]))
	_pool("sentry", P.call([[160, -13, up], [220, 5.5, up], [262, 11, up]]))
	_pool("gargoyle", P.call([[60, 0, 12], [130, 0, 12], [200, 0, 13], [270, 0, 12]]))
	_pool("warden", P.call([[96, -7.5, up], [190, 10, up], [160, 0, up]]))
	_pool("sniper", P.call([[220, 5.5, up], [262, 11, up]]))
	_pool("artillery", P.call([[252, -2, up], [160, 13, up]]))
	_pool("signaller", P.call([[74, -3, up], [118, -6, up]]))
	# the field: the open water the whole way up, both sides, for the infantry
	# to spread over and any kind to spill onto
	var field: Array = []
	var fs := 30.0
	var k := 0
	while fs < mire_len() - 8.0:
		field.append(mire_pt(fs, (0.45 if k % 2 == 0 else -0.45) * mire_half(fs), 1.5))
		fs += 13.0
		k += 1
	_pool("field", field)
	_muster()

# ============================== LEVEL 13: THE CITY ==============================
# Bombed-out city streets (2026-11-29, asked for: "bombed out city streets, with
# everything having that war type grey dust spattered into it"; "a pretty
# sizable city, but the damage should be substantial enough to have degraded it
# significantly (and should also serve as a way to block much of the city
# off)"; "medium-large ... nowhere near as big as catacombs but still fairly
# sizable"; "snipers specifically should be deployable on rooftops").
#
# A grid of streets inside CITY_X by CITY_Z: the boulevard down the middle
# (x -CITY_BLVD..CITY_BLVD, a tram line on it), a street either side
# (CITY_SIDE), three cross streets (CITY_CROSS). The four blocks between them:
# the square (north-west: paving, a dry fountain, a plinth with nothing on it,
# sandbagged gun pits), the fallen block (north-east: it came down whole, a field
# of rubble mounds and wall stubs), the office (south-west: its corner building
# gutted to its concrete frame, three floors and a roof you can climb), the car
# park (south-east: three decks and a roof on ramps). Round the edge, terraces
# of buildings to the boundary, some torn open, some down in the street. Every
# street ends in a building fallen across it, rubble heaped higher than a man can
# climb: the city goes on past them, seen, never reached (_city_far: towers to
# the haze, smoke going up). Every surface is dusted grey (_city_mat,
# CITY_SHADER) where it faces up and at its foot, and flecked with it everywhere.
# The marksmen hold the roofs (_city_roofs).
#
# The terraces are solid: a building is one box to collide with (its front
# pieces, recessed windows and all, are drawn only), so a whole street of them
# costs the physics little. Only the office and the car park are open inside.
const CITY_X := 84.0                          # the play area's half width (x)...
const CITY_Z := 72.0                          # ...and half depth (z)
const CITY_STOREY := 3.6
const CITY_BLVD := 10.0                       # the boulevard: x -10..10
const CITY_SIDE := [-56.0, 56.0]              # the side streets' middles (x)
const CITY_CROSS := [-38.0, 0.0, 38.0]        # the cross streets' middles (z)
const CITY_ST := 6.0                          # a side or cross street's half width
const CITY_SQUARE := Rect2(-50.0, -32.0, 40.0, 26.0)    # x -50..-10, z -32..-6
const CITY_FALLEN := Rect2(10.0, -32.0, 40.0, 26.0)     # x 10..50, z -32..-6
const CITY_OFFICE := Rect2(-26.0, 6.0, 16.0, 14.0)      # x -26..-10, z 6..20
const CITY_PARK := Rect2(12.0, 8.0, 28.0, 22.0)         # x 12..40, z 8..30
const CITY_PARK_LV := 3.4                     # a deck to the next (3.1 m clear under each: the garrison stands 2.4)
const CITY_OFFICE_LV := 3.8                   # the office's floor to floor

const CITY_SHADER := """
shader_type spatial;
uniform sampler2D alb : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rgh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mac : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 scl = vec2(0.3);
uniform float nstr = 1.0;
uniform float rough = 1.0;
uniform float metal = 0.0;
uniform float dust = 1.0;
varying vec3 wp;
varying vec3 wn;
float h21(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 bl = pow(abs(n), vec3(4.0));
	bl /= (bl.x + bl.y + bl.z);
	vec2 ux = vec2(wp.z * scl.x, wp.y * scl.y);
	vec2 uy = wp.xz * scl.x;
	vec2 uz = vec2(wp.x * scl.x, wp.y * scl.y);
	vec3 a = texture(alb, ux).rgb * bl.x + texture(alb, uy).rgb * bl.y + texture(alb, uz).rgb * bl.z;
	float r = texture(rgh, ux).r * bl.x + texture(rgh, uy).r * bl.y + texture(rgh, uz).r * bl.z;
	vec3 tx = texture(nrm, ux).xyz * 2.0 - 1.0;
	vec3 ty = texture(nrm, uy).xyz * 2.0 - 1.0;
	vec3 tz = texture(nrm, uz).xyz * 2.0 - 1.0;
	vec3 sg = sign(n);
	tx = vec3(tx.xy * nstr * vec2(sg.x, 1.0) + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy * nstr * vec2(sg.y, 1.0) + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy * nstr * vec2(-sg.z, 1.0) + n.xy, abs(tz.z) * n.z);
	vec3 nw = normalize(tx.zyx * bl.x + ty.xzy * bl.y + tz.xyz * bl.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float m = texture(mac, wp.xz / 13.0 + vec2(wp.y * 0.031, 0.0)).r;
	float nz = vn(wp.xz * 0.55 + wp.y * 0.37) * 0.6 + vn(wp.xz * 2.3 + wp.zy * 1.7) * 0.4;
	// the dust: lying on whatever faces up, banked at the foot of a wall,
	// and flecked over everything else (the spatter of the blasts)
	float up = smoothstep(0.2, 0.85, nw.y);
	float low = 1.0 - smoothstep(0.0, 2.4, wp.y);
	float fleck = smoothstep(0.6, 0.8, vn(wp.xz * 6.0 + wp.yx * 4.7 + 13.0)) * 0.7 + smoothstep(0.72, 0.9, vn(wp.zy * 13.0 + wp.xy * 9.0)) * 0.5;
	float cover = up * (0.5 + nz * 0.65) + low * (1.0 - up) * 0.5 * (0.45 + nz) + fleck * (1.0 - up) * 0.55;
	cover = clamp(cover, 0.0, 1.0) * dust;
	vec3 dc = vec3(0.6, 0.585, 0.56) * (0.82 + 0.36 * nz);
	vec3 base = a * tint * m;
	ALBEDO = mix(base, dc, cover);
	ROUGHNESS = mix(clamp(r * rough, 0.0, 1.0), 0.97, cover);
	METALLIC = metal * (1.0 - cover);
}
"""

var _city := {}                       # the city's materials (_city_materials)
var _city_rng := RandomNumberGenerator.new()
var _city_roofs: Array = []           # the marksmen's posts on the roofs
var _city_heaps: Array = []           # every heap's terraces, [transform, size], for _city_heap_h
var _city_sentries: Array = []        # ...and the lower posts (office windows, car park edges, mound tops)
var _city_fires: Array = []           # [light, energy, phase]: the fires that flicker (_city_tick)
var _city_t := 0.0
static var _city_sh: Shader

# A city surface: `tex` a Tex trio (or null for a flat colour), tinted, its
# texture `scl` tiles a metre (across, up), dusted by `dust` (0: none).
func _city_mat(tex, tint: Color, scl: Vector2, dust := 1.0, rough := 1.0, metal := 0.0, nstr := 1.0) -> ShaderMaterial:
	if _city_sh == null:
		_city_sh = Shader.new()
		_city_sh.code = CITY_SHADER
	var m := ShaderMaterial.new()
	m.shader = _city_sh
	if tex is Dictionary:
		var t: Dictionary = tex
		m.set_shader_parameter("alb", t["albedo"])
		if t.has("normal"):
			m.set_shader_parameter("nrm", t["normal"])
		if t.has("rough"):
			m.set_shader_parameter("rgh", t["rough"])
	m.set_shader_parameter("mac", Tex.macro())
	m.set_shader_parameter("tint", Color(tint.r, tint.g, tint.b))
	m.set_shader_parameter("scl", scl)
	m.set_shader_parameter("dust", dust)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("nstr", nstr)
	return m

func _city_materials() -> void:
	_city_rng.seed = 13013
	var w := Color.WHITE
	_city = {
		"brick": _city_mat(Tex.blocks(1301, Color(0.44, 0.31, 0.25), Color(0.42, 0.4, 0.37), 14, 7), w, Vector2(0.5, 0.5)),
		"brick2": _city_mat(Tex.blocks(1302, Color(0.36, 0.29, 0.26), Color(0.37, 0.35, 0.32), 14, 7), w, Vector2(0.5, 0.5)),
		"plaster": _city_mat(Tex.plaster(1303, Color(0.63, 0.58, 0.49), 0.35), w, Vector2(0.2, 0.2)),
		"plaster2": _city_mat(Tex.plaster(1304, Color(0.55, 0.57, 0.55), 0.5), w, Vector2(0.2, 0.2)),
		"stone": _city_mat(Tex.blocks(1305, Color(0.6, 0.57, 0.5), Color(0.47, 0.45, 0.41), 5, 3, 0.08, 0.05, 0.4), w, Vector2(0.28, 0.28)),
		"concrete": _city_mat(Tex.panels(1306, Color(0.5, 0.5, 0.48), 3, 2, 0.6), w, Vector2(0.12, 0.12)),
		"trim": _city_mat(null, Color(0.56, 0.54, 0.5), Vector2.ONE, 1.0, 0.9),
		"dark": _city_mat(null, Color(0.018, 0.018, 0.02), Vector2.ONE, 0.0, 1.0),
		"soot": _city_mat(null, Color(0.045, 0.043, 0.042), Vector2.ONE, 0.3, 1.0),
		"asphalt": _city_mat(Tex.gravel(1307, Color(0.15, 0.15, 0.16), Color(0.29, 0.28, 0.27), 5), w, Vector2(0.32, 0.32), 0.75),
		"paving": _city_mat(Tex.blocks(1308, Color(0.42, 0.41, 0.39), Color(0.28, 0.27, 0.26), 8, 8, 0.1, 0.06, 0.4, 0.0), w, Vector2(0.4, 0.4)),
		"setts": _city_mat(Tex.blocks(1311, Color(0.36, 0.35, 0.34), Color(0.22, 0.21, 0.2), 10, 14, 0.18, 0.08, 0.5), w, Vector2(0.35, 0.35)),
		"curb": _city_mat(null, Color(0.5, 0.49, 0.47), Vector2.ONE, 1.0, 0.9),
		"rubble": _city_mat(Tex.gravel(1309, Color(0.36, 0.35, 0.33), Color(0.5, 0.48, 0.45), 3), w, Vector2(0.55, 0.55), 0.45, 1.0, 0.0, 1.4),
		"rubble_b": _city_mat(Tex.gravel(1310, Color(0.38, 0.29, 0.24), Color(0.48, 0.44, 0.4), 3), w, Vector2(0.55, 0.55), 0.45, 1.0, 0.0, 1.4),
		"metal": _city_mat(null, Color(0.2, 0.13, 0.09), Vector2.ONE, 0.7, 0.8, 0.35),
		"steel": _city_mat(null, Color(0.12, 0.12, 0.13), Vector2.ONE, 0.5, 0.55, 0.6),
		"tram": _city_mat(null, Color(0.24, 0.29, 0.24), Vector2.ONE, 0.75, 0.75, 0.2),
		"bus": _city_mat(null, Color(0.36, 0.23, 0.14), Vector2.ONE, 0.75, 0.8, 0.25),
		"char": _city_mat(Tex.charwood(1312), w, Vector2(0.6, 0.6), 0.45),
		"sand": _city_mat(null, Color(0.44, 0.4, 0.32), Vector2.ONE, 0.9, 1.0),
		"far": _city_mat(Tex.facade(1313, 6, 8, 0.03), Color(0.62, 0.6, 0.58), Vector2(1.0 / 21.0, 1.0 / 28.8), 0.35, 1.0),
		"far2": _city_mat(Tex.facade(1314, 5, 10, 0.02), Color(0.5, 0.5, 0.52), Vector2(1.0 / 17.5, 1.0 / 36.0), 0.35, 1.0),
	}

func _city_env() -> void:
	var sun := DirectionalLight3D.new()
	Build.props(sun, {
		rotation = Vector3(deg_to_rad(-36.0), deg_to_rad(148.0), 0.0), light_color = Color(1.0, 0.9, 0.78),
		light_energy = 1.9, shadow_enabled = true, directional_shadow_max_distance = 150.0, light_angular_distance = 2.6,
		light_volumetric_fog_energy = 1.3,
	})
	add_child(sun)
	var sky_mat := ProceduralSkyMaterial.new()
	Build.props(sky_mat, {
		sky_top_color = Color(0.44, 0.44, 0.46), sky_horizon_color = Color(0.68, 0.64, 0.57),
		ground_bottom_color = Color(0.24, 0.23, 0.22), ground_horizon_color = Color(0.5, 0.47, 0.43),
		sun_angle_max = 40.0, sky_curve = 0.12, sky_energy_multiplier = 0.95,
	})
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky, ambient_light_source = Environment.AMBIENT_SOURCE_SKY,
		ambient_light_energy = 1.05, reflected_light_source = Environment.REFLECTION_SOURCE_SKY,
		tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.0, ssao_enabled = true, ssao_radius = 1.6,
		ssao_intensity = 1.4, glow_enabled = true, glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT,
		glow_intensity = 0.4, glow_bloom = 0.04, fog_enabled = true, fog_light_color = Color(0.56, 0.53, 0.49),
		fog_density = 0.0038, fog_sky_affect = 0.5, volumetric_fog_enabled = true, volumetric_fog_density = 0.0055,
		volumetric_fog_albedo = Color(0.66, 0.63, 0.58), volumetric_fog_length = 80.0, volumetric_fog_ambient_inject = 0.25,
	})
	_add_env(env)

func _build_city_level() -> void:
	_setup_input()
	_build_materials()
	_city_materials()
	_city_env()
	_new_navregion(AABB(Vector3(-CITY_X - 2.0, -1.5, -CITY_Z - 2.0), Vector3(CITY_X * 2.0 + 4.0, 36.0, CITY_Z * 2.0 + 4.0)))
	_fk = FortKit.new(_navregion)
	_city_ground()
	_city_terraces()
	_city_square()
	_city_fallen()
	_city_office()
	_city_park()
	_city_street_ends()
	_city_streets()
	_fk.commit(self)
	_fk = null
	var far := FortKit.new(self)                       # (the city past the rubble: seen, never stood on, its own batch)
	far.cell = 400.0
	_city_far(far)
	far.commit(self)
	_city_bounds()
	_city_smoke()
	_bake_nav()
	_spawn_player(Vector3(0.0, 1.0, 60.0), 0.0)       # the boulevard's south end, looking up it
	_city_ash()
	_spawn_city_bots()
	_build_hud()
	_start_music()

# The ground: one slab under all of it (asphalt where it shows), and every
# block on a kerbed pavement 2.5 m out round it (drawn only: a 10 cm kerb
# would stop you dead).
const CITY_XS := [[-CITY_X, -62.0], [-50.0, -10.0], [10.0, 50.0], [62.0, CITY_X]]
const CITY_ZS := [[-CITY_Z, -44.0], [-32.0, -6.0], [6.0, 32.0], [44.0, CITY_Z]]

func _city_block(i: int, j: int) -> Rect2:
	return Rect2(float(CITY_XS[i][0]), float(CITY_ZS[j][0]), float(CITY_XS[i][1]) - float(CITY_XS[i][0]), float(CITY_ZS[j][1]) - float(CITY_ZS[j][0]))

func _city_ground() -> void:
	_box_at(Vector3(CITY_X * 2.0 + 60.0, 1.0, CITY_Z * 2.0 + 60.0), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.5, 0.0)), _city["asphalt"], true, false)
	for i in 4:
		for j in 4:
			var r := _city_block(i, j).grow(2.5)
			if i == 1 and j == 1:
				continue                                  # (the square is paved over: _city_square)
			var mat: Material = _city["paving"]
			if i == 2 and j == 1:
				mat = _city["rubble"]                      # (the fallen block's ground is its rubble)
			_box_at(Vector3(r.size.x, 0.1, r.size.y), Transform3D(Basis.IDENTITY, Vector3(r.get_center().x, 0.05, r.get_center().y)), mat, false, false)
			for e in 4:                                    # the kerb's face, a lighter stone
				var a := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)][e] as Vector2
				var bpt := [Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position][e] as Vector2
				var mid := (a + bpt) * 0.5
				var horiz := absf(a.y - bpt.y) < 0.01
				var sz := Vector3(absf(bpt.x - a.x) + 0.24, 0.13, 0.24) if horiz else Vector3(0.24, 0.13, absf(bpt.y - a.y) + 0.24)
				_box_at(sz, Transform3D(Basis.IDENTITY, Vector3(mid.x, 0.055, mid.y)), _city["curb"], false, false)

# The terraces: every block but the four in the middle is a row of buildings
# to the boundary, split across its length into fronts eight to fourteen
# metres wide; the office's and the car park's blocks have rows of their own
# round them. Faces: 1 north (-z), 2 south (+z), 4 west (-x), 8 east (+x).
func _city_terraces() -> void:
	for i in 4:
		for j in 4:
			if (i == 1 or i == 2) and (j == 1 or j == 2):
				continue
			var r := _city_block(i, j)
			var faces := (4 if i > 0 else 0) | (8 if i < 3 else 0) | (1 if j > 0 else 0) | (2 if j < 3 else 0)
			var tall := Vector2i(4, 7) if (i == 0 or i == 3 or j == 0 or j == 3) else Vector2i(3, 5)
			_city_row(r, i == 0 or i == 3, faces, tall, 1000 + i * 37 + j * 11)
	# the office's block: a row along the cross street west of the office, and
	# one along the south cross street; the car park's: a row along the east street
	_city_row(Rect2(-50.0, 6.0, 24.0, 14.0), false, 1 | 4, Vector2i(3, 5), 1201)
	_city_row(Rect2(-50.0, 20.0, 40.0, 12.0), false, 2 | 4 | 8, Vector2i(3, 5), 1202)
	_city_row(Rect2(43.0, 6.0, 7.0, 26.0), true, 1 | 2 | 8, Vector2i(3, 4), 1203)

# A row of buildings filling `r`, split along z (`along_z`) or along x; the
# row's street faces go to every building on them, its end faces only to the
# building at that end.
func _city_row(r: Rect2, along_z: bool, faces: int, tall: Vector2i, sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var lo := r.position.y if along_z else r.position.x
	var hi := r.end.y if along_z else r.end.x
	var cur := lo
	var k := 0
	while cur < hi - 0.5:
		var w := rng.randf_range(8.0, 14.0)
		if hi - (cur + w) < 6.0:
			w = hi - cur
		var f := faces
		if along_z:
			f &= 4 | 8
			if k == 0:
				f |= faces & 1
			if cur + w >= hi - 0.01:
				f |= faces & 2
			_city_building(Rect2(r.position.x, cur, r.size.x, w), rng.randi_range(tall.x, tall.y), f, sd * 31 + k)
		else:
			f &= 1 | 2
			if k == 0:
				f |= faces & 4
			if cur + w >= hi - 0.01:
				f |= faces & 8
			_city_building(Rect2(cur, r.position.y, w, r.size.y), rng.randi_range(tall.x, tall.y), f, sd * 31 + k)
		cur += w
		k += 1

# One building: standing (its fronts' windows blown, scorched), holed (a shell
# through a front, the rooms dark behind), torn (the top of one end gone, the
# floors' ends and their rods out of the break), or down (a heap in the street
# with a corner of it still up).
func _city_building(r: Rect2, floors: int, faces: int, sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var mat: Material = _city[["brick", "brick2", "plaster", "plaster2", "stone", "brick"][rng.randi() % 6]]
	var roll := rng.randf()
	if roll < 0.13 and faces != 0:
		_city_down(r, floors, faces, mat, rng)
		return
	if roll < 0.37 and floors >= 3:
		# torn: split across its long side, the far part broken off lower
		var long_x := r.size.x >= r.size.y
		var cut := rng.randf_range(0.35, 0.65)
		var a := Rect2(r.position, Vector2(r.size.x * cut, r.size.y)) if long_x else Rect2(r.position, Vector2(r.size.x, r.size.y * cut))
		var b := Rect2(Vector2(a.end.x, r.position.y), Vector2(r.size.x - a.size.x, r.size.y)) if long_x \
			else Rect2(Vector2(r.position.x, a.end.y), Vector2(r.size.x, r.size.y - a.size.y))
		var low := maxi(1, floors - 1 - rng.randi() % 3)
		var fa := faces & ~(8 if long_x else 2)
		var fb := faces & ~(4 if long_x else 1)
		if rng.randf() < 0.5:
			_city_mass(a, floors, fa, mat, rng, false, false)
			_city_mass(b, low, fb, mat, rng, true, false)
		else:
			_city_mass(a, low, fa, mat, rng, true, false)
			_city_mass(b, floors, fb, mat, rng, false, false)
		return
	_city_mass(r, floors, faces, mat, rng, false, roll < 0.6)

# A building's mass: one box to collide with, a front on each street face, a
# plain wall on the rest, and a roof (a parapet round it, a tank, stacks, the
# marksmen's post) unless its top is broken off (`jag`). `hole`: a shell through
# one front.
func _city_mass(r: Rect2, floors: int, faces: int, mat: Material, rng: RandomNumberGenerator, jag: bool, hole: bool) -> void:
	var h := float(floors) * CITY_STOREY
	var c := r.get_center()
	_fk.collide_box(Vector3(r.size.x, h, r.size.y), Transform3D(Basis.IDENTITY, Vector3(c.x, h * 0.5, c.y)))
	var holed := -1
	if hole:
		var fs: Array = []
		for bit in [1, 2, 4, 8]:
			if faces & bit:
				fs.append(bit)
		if not fs.is_empty():
			holed = fs[rng.randi() % fs.size()]
	for bit in [1, 2, 4, 8]:
		var n := [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT][[1, 2, 4, 8].find(bit)] as Vector3
		var w := r.size.x if (bit == 1 or bit == 2) else r.size.y
		var at := Vector3(c.x + n.x * r.size.x * 0.5, 0.0, c.y + n.z * r.size.y * 0.5)
		if faces & bit:
			var hr := Rect2i()
			if holed == bit:
				var bays := maxi(1, int(round(w / 3.3)))
				var hb := mini(bays, 1 + rng.randi() % 2)
				var hf := mini(floors - 1, 1 + rng.randi() % 2)
				hr = Rect2i(rng.randi() % (bays - hb + 1), 1 + rng.randi() % maxi(1, floors - hf), hb, hf)
			_city_front(at, n, w, floors, mat, rng.randi(), true, hr, not jag)
			if jag:
				_city_jag(at, n, w, h, mat, rng)
		else:
			# a plain wall (a party wall, a back): only what shows
			var u := Vector3.UP.cross(n)
			_fk.box(Vector3(w, h, 0.3), Transform3D(Basis(u, Vector3.UP, n), at + Vector3(0.0, h * 0.5, 0.0) - n * 0.15), mat, false, 0.0)
	if jag:
		# the floor it broke off at, left open to the sky, and the stumps round it
		_fk.box(Vector3(r.size.x - 0.6, 0.3, r.size.y - 0.6), Transform3D(Basis.IDENTITY, Vector3(c.x, h - 0.15, c.y)), _city["concrete"], false, 0.0)
		return
	_city_roof(r, h, faces, rng)

# A street front, its middle at the foot at `at`, facing `n`, `w` wide,
# `floors` high: the ground floor's shopfronts (wide openings, a fascia over
# them), then storeys of windows (a band under them, piers between, a band
# over, the rooms dark behind, a sill under each, scorch over some); a cornice
# if its top is whole. `hole` (bays, floors) is shelled through: no wall there,
# its edge torn, the floors' broken ends across it.
func _city_front(at: Vector3, n: Vector3, w: float, floors: int, mat: Material, sd: int, shop: bool, hole: Rect2i, cornice: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var u := Vector3.UP.cross(n)
	var b := Basis(u, Vector3.UP, n)
	var bays := maxi(1, int(round(w / 3.3)))
	var bay := w / float(bays)
	var ww := minf(bay * 0.5, 1.7)
	var t := 0.45
	var left := -w * 0.5
	var dark: Material = _city["dark"]
	var trim: Material = _city["trim"]
	var hs0 := left + float(hole.position.x) * bay
	var hs1 := hs0 + float(hole.size.x) * bay
	var hy0 := float(hole.position.y) * CITY_STOREY + 0.9
	var hy1 := float(hole.position.y + hole.size.y) * CITY_STOREY + 0.6
	var holed := hole.size.x > 0
	for k in floors:
		var y0 := float(k) * CITY_STOREY
		var y1 := y0 + CITY_STOREY
		var in_hole := holed and y1 > hy0 and y0 < hy1
		var sill := 0.15 if (k == 0 and shop) else 0.95
		var head := 2.9 if (k == 0 and shop) else 2.7
		var ow := bay * 0.72 if (k == 0 and shop) else ww
		# the bands under and over the openings (not across the hole)
		for band: Vector2 in [Vector2(y0, y0 + sill), Vector2(y0 + head, y1)]:
			if in_hole and band.y > hy0 and band.x < hy1:
				_city_cf(at, b, left, hs0, band.x, band.y, -t, 0.0, mat)
				_city_cf(at, b, hs1, -left, band.x, band.y, -t, 0.0, mat)
			else:
				_city_cf(at, b, left, -left, band.x, band.y, -t, 0.0, mat)
		# the piers between them
		for i in bays + 1:
			var sx := left + float(i) * bay
			var hw := (bay - ow) * 0.5
			var s0 := maxf(sx - hw, left)
			var s1 := minf(sx + hw, -left)
			if in_hole and s1 > hs0 + 0.01 and s0 < hs1 - 0.01:
				continue
			_city_cf(at, b, s0, s1, y0 + sill, y0 + head, -t, 0.0, mat)
		# the rooms behind, dark
		_city_cf(at, b, left, -left, y0 + sill, y0 + head, -t - 0.3, -t, dark, false)
		if k > 0:
			if mat == _city["brick"] or mat == _city["brick2"] or mat == _city["stone"]:
				_city_cf(at, b, left, -left, y0 - 0.09, y0 + 0.09, 0.0, 0.07, trim, false)      # a string course at each floor
			for i in bays:
				var cx := left + (float(i) + 0.5) * bay
				if in_hole and cx > hs0 and cx < hs1:
					continue
				_city_cf(at, b, cx - ww * 0.5 - 0.08, cx + ww * 0.5 + 0.08, y0 + sill - 0.09, y0 + sill, -0.05, 0.1, trim, false)   # the sill
				if rng.randf() < 0.22:
					_city_cf(at, b, cx - ww * 0.5, cx + ww * 0.5, y0 + head, minf(y0 + head + rng.randf_range(0.6, 1.6), y1 + 0.8), 0.0, 0.012, _city["soot"], false)   # scorch up from it
		elif shop:
			_city_cf(at, b, left, -left, y0 + head - 0.05, y0 + head + 0.55, 0.0, 0.12, trim, false)                      # the fascia board
			if rng.randf() < 0.4:
				_city_cf(at, b, left, -left, y0 + head + 0.55, y0 + head + 1.6, 0.0, 0.012, _city["soot"], false)
	if holed:
		# into the hole: a deeper dark, the floors' broken ends across it, the edge torn
		_city_cf(at, b, hs0, hs1, hy0, hy1, -t - 2.5, -t - 0.3, dark, false)
		for k in range(hole.position.y, hole.position.y + hole.size.y + 1):
			var fy := float(k) * CITY_STOREY
			if fy > hy0 - 0.1 and fy < hy1 + 0.1:
				_city_cf(at, b, hs0 + rng.randf_range(0.2, 0.8), hs1 - rng.randf_range(0.2, 0.8), fy - 0.25, fy, -t - 2.0, rng.randf_range(-0.2, 0.3), _city["concrete"], false)
		for e in 10:
			var s := lerpf(hs0, hs1, rng.randf()) if e < 6 else (hs0 if e % 2 == 0 else hs1)
			var y := (hy0 if e % 2 == 0 else hy1) if e < 6 else lerpf(hy0, hy1, rng.randf())
			var xf := Transform3D(b * Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.8, 0.8))),
				at + b * Vector3(s, y, -t * 0.5))
			_fk.box(Vector3(rng.randf_range(0.5, 1.2), rng.randf_range(0.4, 0.9), t * 0.9), xf, mat, false, 0.0, false)
		_city_mound(at + n * 2.2 + u * ((hs0 + hs1) * 0.5), Vector2(maxf(1.6, (hs1 - hs0) * 0.6), 2.0), 1.2, sd + 3, _city["rubble"], b)
	if cornice:
		var h := float(floors) * CITY_STOREY
		_city_cf(at, b, left - 0.15, -left + 0.15, h - 0.15, h + 0.3, -0.1, 0.32, trim)
		_city_cf(at, b, left, -left, h + 0.3, h + 1.0, -0.3, 0.0, mat)      # the parapet's face

# One piece of a front: along it s0..s1 (from its middle), y0..y1 up, d0..d1 out from its face.
func _city_cf(at: Vector3, b: Basis, s0: float, s1: float, y0: float, y1: float, d0: float, d1: float, m: Material, shadow := true) -> void:
	if s1 - s0 < 0.02 or y1 - y0 < 0.02:
		return
	_fk.box(Vector3(s1 - s0, y1 - y0, d1 - d0), Transform3D(b, at + b * Vector3((s0 + s1) * 0.5, (y0 + y1) * 0.5, (d0 + d1) * 0.5)), m, false, 0.0, shadow)

# The broken top of a front: stumps of wall at uneven heights over the line it
# broke at (some snapped off slanting), the floor's end out over the street,
# its rods bent out of it.
func _city_jag(at: Vector3, n: Vector3, w: float, h: float, mat: Material, rng: RandomNumberGenerator) -> void:
	var u := Vector3.UP.cross(n)
	var b := Basis(u, Vector3.UP, n)
	var s := -w * 0.5
	while s < w * 0.5 - 0.3:
		var cw := minf(rng.randf_range(0.6, 1.9), w * 0.5 - s)
		var ch := rng.randf_range(0.2, 2.6)
		_city_cf(at, b, s, s + cw, h, h + ch, -0.45, 0.0, mat)
		if rng.randf() < 0.45:
			var tilt := rng.randf_range(0.3, 0.8) * (1.0 if rng.randf() < 0.5 else -1.0)
			_fk.box(Vector3(cw * 0.8, 0.7, 0.42), Transform3D(b * Basis(Vector3.BACK, tilt), at + b * Vector3(s + cw * 0.5, h + ch, -0.22)), mat, false, 0.0)
		s += cw
	_city_cf(at, b, -w * 0.5 + rng.randf_range(0.0, 1.5), w * 0.5 - rng.randf_range(0.0, 1.5), h - 0.3, h, -1.5, rng.randf_range(0.2, 0.7), _city["concrete"])
	for k in 6:
		var p := at + b * Vector3(rng.randf_range(-w * 0.45, w * 0.45), h - 0.15, rng.randf_range(0.2, 0.5))
		_fk.box(Vector3(0.03, 0.03, rng.randf_range(0.5, 1.4)), Transform3D(b * Basis.from_euler(Vector3(rng.randf_range(-0.9, 0.2), rng.randf_range(-0.5, 0.5), 0.0)), p), _city["steel"], false, 0.0, false)

# A roof: its slab, a parapet round it (solid: the marksmen up there stay up
# there), a water tank on legs, chimney stacks, a stair hut; and on some, over a
# street front, a marksman's post behind a ring of sandbags.
const ROOF_POST := 1.0           # a marksman's post: how far back from the roof's edge (the parapet 0.3 thick, 1 m high)
const ROOF_SIGHT := 0.2          # ...and how much of the field it must see to be manned (_spawn_city_bots)

# What share of `ground` a marksman at the post `p` (its spawn point, 1 m over
# the roof) can see, his eyes 1.6 over it to a man's at 1.5. Laid as the city
# is built: its walls are in the physics already, nobody else is.
func _post_sight(p: Vector3, ground: Array) -> float:
	var space := get_world_3d().direct_space_state
	var seen := 0
	for g: Vector3 in ground:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.6, g + Vector3.UP * 1.5, 1)
		if space.intersect_ray(q).is_empty():
			seen += 1
	return float(seen) / float(maxi(ground.size(), 1))

func _city_roof(r: Rect2, h: float, faces: int, rng: RandomNumberGenerator) -> void:
	var c := r.get_center()
	var conc: Material = _city["concrete"]
	_fk.box(Vector3(r.size.x - 0.2, 0.3, r.size.y - 0.2), Transform3D(Basis.IDENTITY, Vector3(c.x, h - 0.15, c.y)), _city["rubble"], false, 0.0)
	for bit in [1, 2, 4, 8]:
		var n := [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT][[1, 2, 4, 8].find(bit)] as Vector3
		var w := r.size.x if (bit == 1 or bit == 2) else r.size.y
		var at := Vector3(c.x + n.x * (r.size.x * 0.5 - 0.15), h + 0.5, c.y + n.z * (r.size.y * 0.5 - 0.15))
		var sz := Vector3(w, 1.0, 0.3) if (bit == 1 or bit == 2) else Vector3(0.3, 1.0, w)
		_fk.collide_box(sz, Transform3D(Basis.IDENTITY, at))
		if not (faces & bit):
			_fk.box(sz, Transform3D(Basis.IDENTITY, at), conc, false, 0.0)
	if rng.randf() < 0.4:
		var tp := Vector3(c.x + rng.randf_range(-0.25, 0.25) * r.size.x, h, c.y + rng.randf_range(-0.25, 0.25) * r.size.y)
		for lx in [-0.9, 0.9]:
			for lz in [-0.9, 0.9]:
				_fk.box(Vector3(0.15, 1.6, 0.15), Transform3D(Basis.IDENTITY, tp + Vector3(lx, 0.8, lz)), _city["steel"], false, 0.0)
		_fk.cyl(1.3, 1.3, 2.2, Transform3D(Basis.IDENTITY, tp + Vector3(0.0, 2.7, 0.0)), _city["metal"], false, 14)
	for k in rng.randi_range(1, 3):
		var sp := Vector3(c.x + rng.randf_range(-0.4, 0.4) * r.size.x, h + 0.8, c.y + rng.randf_range(-0.4, 0.4) * r.size.y)
		_fk.box(Vector3(0.7, 1.6, 0.9), Transform3D(Basis.IDENTITY, sp), _city["brick2"], false, 0.0)
	if rng.randf() < 0.45:
		var hp := Vector3(c.x + rng.randf_range(-0.2, 0.2) * r.size.x, h + 1.3, c.y + rng.randf_range(-0.2, 0.2) * r.size.y)
		_fk.box(Vector3(2.4, 2.6, 2.6), Transform3D(Basis.IDENTITY, hp), conc, true, 0.0)
	# the marksman's post, if it is under the haze's worst (24 m): over the street
	# front that looks most into the city, ROOF_POST back from its edge.
	# (2026-11-29, asked for: over the widest front, 1.8 m back behind the
	# parapet, a third of them looked out over the city's edge or saw only
	# rooftops, and from the street you could neither hit them nor be hit.)
	if h <= 24.0 and rng.randf() < 0.7:
		var best := 0
		var bs := -INF
		var inward := Vector3(-c.x, 0.0, -c.y).normalized()
		for bit in [1, 2, 4, 8]:
			var w := r.size.x if (bit == 1 or bit == 2) else r.size.y
			var nb := [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT][[1, 2, 4, 8].find(bit)] as Vector3
			var score := nb.dot(inward) + w * 0.01
			if (faces & bit) and score > bs:
				best = bit
				bs = score
		if best != 0:
			var n := [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT][[1, 2, 4, 8].find(best)] as Vector3
			var edge := Vector3(c.x + n.x * r.size.x * 0.5, h, c.y + n.z * r.size.y * 0.5)
			var post := edge - n * ROOF_POST
			_city_roofs.append(post + Vector3(0.0, 1.0, 0.0))
			var u := Vector3.UP.cross(n)
			for e in [-1.0, 1.0]:
				_fk.box(Vector3(1.4, 0.45, 0.5), Transform3D(Basis(u, Vector3.UP, n) * Basis(Vector3.UP, e * 0.5), post + u * e * 1.1 + n * 0.3 + Vector3(0.0, 0.22, 0.0)), _city["sand"], false, 0.0)

# A building come down: its heap over where it stood and out into the street
# on its fronts, a corner of it still up two storeys or so, broken off.
func _city_down(r: Rect2, floors: int, faces: int, mat: Material, rng: RandomNumberGenerator) -> void:
	var c := r.get_center()
	var spill := Vector2.ZERO
	var grow := Rect2(r)
	for bit in [1, 2, 4, 8]:
		if faces & bit:
			var d := rng.randf_range(3.0, 5.5)
			match bit:
				1: grow = grow.grow_individual(0.0, d, 0.0, 0.0)
				2: grow = grow.grow_individual(0.0, 0.0, 0.0, d)
				4: grow = grow.grow_individual(d, 0.0, 0.0, 0.0)
				8: grow = grow.grow_individual(0.0, 0.0, d, 0.0)
	var hgt := clampf(float(floors) * 0.9, 2.6, 5.4)
	_city_mound(Vector3(grow.get_center().x, 0.0, grow.get_center().y), grow.size * 0.5, hgt, rng.randi(), _city["rubble_b"] if mat == _city["brick"] or mat == _city["brick2"] else _city["rubble"])
	# the corner still up, away from the street
	var cx := r.position.x + 1.6 if not (faces & 4) else r.end.x - 1.6
	var cz := r.position.y + 1.6 if not (faces & 1) else r.end.y - 1.6
	var stub := Rect2(cx - 1.6, cz - 1.6, 3.2, 3.2)
	_city_mass(stub, mini(floors, rng.randi_range(2, 3)), faces, mat, rng, true, false)

const HEAP_TREAD := 0.5     # a heap's terraces: the least tread (m; a step up needs about 0.46 of it)
const HEAP_TOP := 0.6       # ...and the half size of the top one, at the least

# Rubble heaped `h` high round `c`, `half` its half size at the foot. Walked on
# as terraces (unseen: slabs tumbled one on another, each a little smaller and
# higher, no step over 0.45 m); seen as one great lump the size of it, lesser
# lumps over its slopes, and broken floor slabs, beams and rods sticking out of
# it (drawn as the terraces, it read as a stepped pyramid).
func _city_mound(c: Vector3, half: Vector2, h: float, sd: int, mat: Material, turn := Basis.IDENTITY) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	# The terraces, one inside the next on the same turn: every riser at most
	# 0.42 and every tread at least HEAP_TREAD, so you walk up any side of it
	# (2026-11-29: each was sized, turned and set off at random, so two risers
	# lined up into one 0.8 m step here and a tread too narrow to step onto
	# there, and climbing a heap, or a slab leant on one, took jumps). A heap
	# too steep for that is walked a little lower than it is drawn.
	var yaw := 0.0
	for k in maxi(1, int(ceil(h / 0.42))):            # (the draws the terraces made before: what is drawn of the heap comes out as it did)
		rng.randf_range(0.9, 1.05)
		rng.randf_range(0.9, 1.05)
		var y0 := rng.randf_range(-0.25, 0.25)
		yaw = y0 if k == 0 else yaw
		rng.randf_range(-0.6, 0.6)
		rng.randf_range(-0.6, 0.6)
	var room := minf(half.x, half.y) - HEAP_TOP
	var steps := mini(maxi(1, int(ceil(h / 0.42))), maxi(1, int(floor(room / HEAP_TREAD))))
	var walk_h := minf(h, float(steps) * 0.42)
	for k in steps:
		var y := walk_h * float(k + 1) / float(steps)
		var sx := half.x - (half.x - HEAP_TOP) * float(k) / float(steps)
		var sz := half.y - (half.y - HEAP_TOP) * float(k) / float(steps)
		var txf := Transform3D(turn * Basis(Vector3.UP, yaw), c + Vector3(0.0, y * 0.5, 0.0))
		_fk.collide_box(Vector3(sx * 2.0, y, sz * 2.0), txf)
		_city_heaps.append([txf, Vector3(sx * 2.0, y, sz * 2.0)])
	var big := FortKit.rock(sd, Vector3.ONE).surface_get_arrays(0)
	_fk.arrays(big, Transform3D(turn * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(half.x * 2.05, h * 1.85, half.y * 2.05)), c), mat)
	for k in 3:
		var a := rng.randf() * TAU
		var p := c + turn * Vector3(cos(a) * half.x * 0.45, 0.0, sin(a) * half.y * 0.45)
		var s := rng.randf_range(0.45, 0.7)
		var lump := FortKit.rock(sd * 3 + k, Vector3.ONE).surface_get_arrays(0)
		_fk.arrays(lump, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(half.x * 2.0 * s, h * 1.6 * s, half.y * 2.0 * s)), p), mat)
	# broken blocks over its slopes: masonry, concrete, brick, every angle
	_city_chunks(c, half, h, int(clampf(half.x * half.y * 0.55, 8.0, 46.0)), rng, turn)
	# floor slabs, timbers and girders sticking out of it at angles, rods out of the slabs
	for k in int(clampf(half.x * half.y * 0.18, 3.0, 14.0)):
		var a := rng.randf() * TAU
		var rr := rng.randf_range(0.25, 0.85)
		var p := c + turn * Vector3(cos(a) * half.x * rr, 0.0, sin(a) * half.y * rr)
		p.y = h * (1.0 - rr * rr) * 0.85
		var pick := rng.randf()
		var xf := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))), p)
		if pick < 0.5:
			_fk.box(Vector3(rng.randf_range(1.4, 3.4), 0.22, rng.randf_range(0.8, 1.8)), xf, _city["concrete"], false, 0.0)
			for j in 3:
				_fk.box(Vector3(0.03, 0.03, rng.randf_range(0.4, 1.0)), xf * Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6), 0.0)),
					Vector3(rng.randf_range(-0.6, 0.6), 0.0, 0.7)), _city["steel"], false, 0.0, false)
		elif pick < 0.75:
			_fk.box(Vector3(0.25, 0.25, rng.randf_range(2.0, 4.0)), xf, _city["char"], false, 0.0)
		else:
			_fk.box(Vector3(0.22, 0.32, rng.randf_range(2.5, 5.0)), xf, _city["steel"], false, 0.0)

# Broken blocks strewn over a heap's slopes (`n` of them, on the dome `h` high
# over `half` round `c`): pieces of the walls and floors it was, every angle.
func _city_chunks(c: Vector3, half: Vector2, h: float, n: int, rng: RandomNumberGenerator, turn := Basis.IDENTITY) -> void:
	var kinds: Array = [_city["concrete"], _city["brick"], _city["stone"], _city["plaster"], _city["brick2"]]
	for k in n:
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * 0.95
		var p := c + turn * Vector3(cos(a) * half.x * rr, 0.0, sin(a) * half.y * rr)
		p.y = h * (1.0 - rr * rr) * 0.9
		var s := rng.randf_range(0.35, 1.3)
		var size := Vector3(s * rng.randf_range(0.8, 2.2), s * rng.randf_range(0.35, 0.8), s * rng.randf_range(0.7, 1.6))
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.9, 0.9), rng.randf() * TAU, rng.randf_range(-0.9, 0.9)))
		_fk.box(size, Transform3D(b, p), kinds[rng.randi() % kinds.size()], false, 0.04, s > 0.7)

# The square: setts over it, a dry fountain in the middle (its basin wall to
# get down behind, its column snapped), a plinth with only the feet left on it,
# dead trees in their planters, two sandbagged gun pits, a burnt-out bus, a
# kiosk, craters.
func _city_square() -> void:
	var r := CITY_SQUARE.grow(2.5)
	_box_at(Vector3(r.size.x, 0.1, r.size.y), Transform3D(Basis.IDENTITY, Vector3(r.get_center().x, 0.05, r.get_center().y)), _city["setts"], false, false)
	var stone: Material = _city["stone"]
	var trim: Material = _city["trim"]
	# the fountain: a ring of basin wall (cover a man crouches behind), the dry
	# basin, the column broken off in it
	var fc := Vector3(-30.0, 0.0, -19.0)
	for k in 16:
		var a := TAU * (float(k) + 0.5) / 16.0
		var p := fc + Vector3(cos(a), 0.0, sin(a)) * 5.4
		if k == 5 or k == 6:
			continue                                     # (a shell took two lengths of it)
		_box_at(Vector3(0.55, 0.8, 2.2), Transform3D(Basis(Vector3.UP, -a), p + Vector3(0.0, 0.4, 0.0)), stone, true)
		_box_at(Vector3(0.75, 0.12, 2.25), Transform3D(Basis(Vector3.UP, -a), p + Vector3(0.0, 0.86, 0.0)), trim, false, false)
	_cyl_at(5.2, 5.2, 0.12, Transform3D(Basis.IDENTITY, fc + Vector3(0.0, 0.07, 0.0)), _city["rubble"], false, 24, false)
	_cyl_at(1.1, 0.9, 1.6, Transform3D(Basis.IDENTITY, fc + Vector3(0.0, 0.8, 0.0)), stone, true, 12)
	_cyl_at(0.45, 0.4, 1.4, Transform3D(Basis(Vector3.BACK, 0.25), fc + Vector3(0.2, 2.2, 0.0)), stone, false, 10)
	_box_at(Vector3(0.6, 0.5, 2.4), Transform3D(Basis.from_euler(Vector3(0.3, 0.8, 1.4)), fc + Vector3(2.0, 0.5, 1.5)), stone, true)   # its top, fallen
	# the plinth, stepped, the statue's feet on it and nothing above them
	var pc := Vector3(-43.0, 0.0, -11.5)
	_box_at(Vector3(6.0, 0.6, 6.0), Transform3D(Basis.IDENTITY, pc + Vector3(0.0, 0.3, 0.0)), stone, true)
	_box_at(Vector3(4.4, 0.8, 4.4), Transform3D(Basis.IDENTITY, pc + Vector3(0.0, 1.0, 0.0)), stone, true)
	_box_at(Vector3(2.8, 3.2, 2.8), Transform3D(Basis.IDENTITY, pc + Vector3(0.0, 3.0, 0.0)), stone, true)
	_box_at(Vector3(3.1, 0.3, 3.1), Transform3D(Basis.IDENTITY, pc + Vector3(0.0, 4.75, 0.0)), trim, true)
	for s in [-1.0, 1.0]:
		_box_at(Vector3(0.45, 0.9, 0.9), Transform3D(Basis(Vector3.UP, 0.2), pc + Vector3(s * 0.4, 5.35, 0.1)), _city["metal"], false)   # bronze feet, the rest gone
	_city_sentries.append(pc + Vector3(0.0, 5.9, 0.0))
	# dead trees in their planters round it
	for p: Vector3 in [Vector3(-46.0, 0.0, -29.0), Vector3(-36.0, 0.0, -29.5), Vector3(-24.0, 0.0, -29.5), Vector3(-14.0, 0.0, -29.0),
			Vector3(-14.0, 0.0, -9.0), Vector3(-24.0, 0.0, -8.5), Vector3(-48.0, 0.0, -20.0)]:
		_box_at(Vector3(1.6, 0.6, 1.6), Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.3, 0.0)), stone, true)
		_city_tree(p + Vector3(0.0, 0.6, 0.0), int(p.x * 7.0 + p.z))
	_city_sandbags(Vector3(-19.0, 0.0, -14.0), 2.6, PI * 0.25, true)
	_city_sandbags(Vector3(-40.0, 0.0, -25.0), 2.4, -PI * 0.7, true)
	_city_bus(Vector3(-23.0, 0.0, -25.5), 0.35)
	# the kiosk, burnt to its frame
	var kp := Vector3(-35.5, 0.0, -9.0)
	_box_at(Vector3(3.0, 2.6, 2.6), Transform3D(Basis.IDENTITY, kp + Vector3(0.0, 1.3, 0.0)), _city["char"], true)
	_box_at(Vector3(3.6, 0.15, 3.2), Transform3D(Basis(Vector3.BACK, 0.12), kp + Vector3(0.0, 2.8, 0.0)), _city["metal"], false)
	_city_crater(Vector3(-17.0, 0.0, -24.0), 3.2, 41)
	_city_crater(Vector3(-37.0, 0.0, -14.5), 2.6, 42)
	_city_crater(Vector3(-27.0, 0.0, -9.0), 2.2, 43)

# The fallen block: a whole block come down, heaps of it a man climbs, three
# lengths of its fronts still standing (windows and all, solid), slabs leant up
# against the heaps as ramps, beams.
func _city_fallen() -> void:
	var rb: Material = _city["rubble"]
	var rbb: Material = _city["rubble_b"]
	_city_mound(Vector3(18.0, 0.0, -25.5), Vector2(7.0, 5.0), 3.4, 51, rbb)
	_city_mound(Vector3(32.0, 0.0, -19.5), Vector2(9.0, 7.0), 5.2, 52, rb)
	_city_mound(Vector3(43.5, 0.0, -27.0), Vector2(4.0, 3.5), 2.8, 53, rb)   # (clear of the standing front at x 49: a heap under its window had men 2.1 m under the lintel)
	_city_mound(Vector3(21.0, 0.0, -12.6), Vector2(7.5, 4.0), 2.9, 54, rbb)   # (and of the one along z -6.9)
	_city_mound(Vector3(43.0, 0.0, -11.5), Vector2(5.5, 4.8), 3.8, 55, rb)
	_city_stub(Vector3(13.5, 0.0, -6.9), Vector3(27.0, 0.0, -6.9), 2, _city["brick"], 61)
	_city_stub(Vector3(49.1, 0.0, -31.0), Vector3(49.1, 0.0, -17.0), 3, _city["plaster"], 62)
	_city_stub(Vector3(28.0, 0.0, -31.2), Vector3(36.0, 0.0, -31.2), 1, _city["stone"], 63)
	# floor slabs come down whole, leaning up onto the big heap: ways up it
	_city_heap_slab(Vector3(24.5, 0.0, -14.5), Vector3(29.5, 0.0, -17.0), 3.0, _city["concrete"])
	_city_heap_slab(Vector3(39.0, 0.0, -24.5), Vector3(35.0, 0.0, -21.5), 2.8, _city["concrete"])
	for k in 5:
		var a := Vector3(_city_rng.randf_range(14.0, 46.0), 0.0, _city_rng.randf_range(-30.0, -9.0))
		_box_at(Vector3(0.3, 0.45, _city_rng.randf_range(4.0, 7.0)), Transform3D(Basis.from_euler(Vector3(_city_rng.randf_range(-0.4, 0.4),
			_city_rng.randf() * TAU, _city_rng.randf_range(-0.3, 0.3))), a + Vector3(0.0, _city_rng.randf_range(0.5, 2.5), 0.0)), _city["steel"], false)
	_city_sentries.append(Vector3(32.0, 6.2, -19.5))
	_city_sentries.append(Vector3(43.0, 4.8, -11.5))

# A length of front still standing alone, from a to b (on the ground), `floors`
# high with its windows open through it (solid round them: cover, and something
# to shoot through), its top broken off.
func _city_stub(a: Vector3, b: Vector3, floors: int, mat: Material, sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var on_x := absf(a.x - b.x) < 0.01
	var lo := minf(a.z, b.z) if on_x else minf(a.x, b.x)
	var hi := maxf(a.z, b.z) if on_x else maxf(a.x, b.x)
	var face := a.x if on_x else a.z
	var h := float(floors) * CITY_STOREY
	var holes: Array = []
	var bays := maxi(1, int(round((hi - lo) / 3.3)))
	var bay := (hi - lo) / float(bays)
	for k in floors:
		for i in bays:
			var cx := lo + (float(i) + 0.5) * bay
			var y0 := float(k) * CITY_STOREY + (0.15 if k == 0 else 0.95)
			var y1 := float(k) * CITY_STOREY + (3.05 if k == 0 else 2.7)   # (the ground floor's over the tallest man, the signaller, 2.76)
			var hw := bay * (0.36 if k == 0 else 0.25)
			holes.append(Rect2(cx - hw, y0, hw * 2.0, y1 - y0))
	_br_wall(on_x, face - 0.25, 1.0, 0.5, lo, hi, 0.0, h, holes, mat)
	var n := Vector3(1.0, 0.0, 0.0) if on_x else Vector3(0.0, 0.0, 1.0)
	var at := Vector3(face, 0.0, (lo + hi) * 0.5) if on_x else Vector3((lo + hi) * 0.5, 0.0, face)
	_city_jag(at + n * 0.25, n, hi - lo, h, mat, rng)

# A slab leant from `foot` up to `top`, `width` wide: a ramp, solid under it.
func _city_ramp(foot: Vector3, top: Vector3, width: float, mat: Material) -> void:
	flights.append([foot, top, width, "city_ramp"])
	var d := top - foot
	var horiz := Vector2(d.x, d.z).length()
	var rot := Vector3(-atan2(d.y, horiz), atan2(d.x, d.z), 0.0)
	# (0.25 on past its foot, into the ground; none past its top: run on past it, it stood a lip over the landing)
	_box_at(Vector3(width, 0.3, d.length() + 0.25), Transform3D(Basis.from_euler(rot), foot + d * 0.5 - d.normalized() * 0.125 - Vector3(0.0, 0.15, 0.0)), mat, true)
	_city_fill(foot, top, width - 0.3, _city["rubble"])

# How high the heaps' unseen terraces stand at `p` (0 off every heap).
func _city_heap_h(p: Vector3) -> float:
	var h := 0.0
	for e: Array in _city_heaps:
		var xf: Transform3D = e[0]
		var s: Vector3 = e[1]
		var l := xf.affine_inverse() * Vector3(p.x, xf.origin.y, p.z)
		if absf(l.x) <= s.x * 0.5 and absf(l.z) <= s.z * 0.5:
			h = maxf(h, s.y)
	return h

# A floor slab come down whole and leant up a heap, from `foot` (on the
# street, or on whatever terrace is under it there) toward `toward`: as long
# and as high up the heap as it can reach, no steeper than 42 degrees, with
# every terrace under its face along the run and its top flush with the one
# it lands on. (Laid by eye onto the big heap, both slabs were buried in its
# terraces: you climbed unseen steps over them and met a riser you had to jump.)
func _city_heap_slab(foot: Vector3, toward: Vector3, width: float, mat: Material) -> void:
	var u := Vector3(toward.x - foot.x, 0.0, toward.z - foot.z).normalized()
	var side := Vector3(u.z, 0.0, -u.x)
	var best := Vector3.INF
	var best_f := Vector3.INF
	var back := 0.0
	while back <= 6.0:
		var fp := foot - u * back
		var f := Vector3(fp.x, _city_heap_h(fp), fp.z)
		var l := 2.0
		while l <= 14.0:
			var tp := f + u * l
			var th := _city_heap_h(tp)
			var rise := th - f.y
			if rise > 0.8 and rise / l <= 0.9 and (best == Vector3.INF or th > best.y + 0.01):
				var ok := true
				var s := 0.1
				while s < l and ok:
					for w: float in [-0.4, 0.0, 0.4]:
						# (down its middle nothing over its face; at its sides no more than a step: a terrace met side on)
						if _city_heap_h(f + u * s + side * (w * width)) > f.y + rise * s / l + (0.03 if w == 0.0 else 0.4):
							ok = false
							break
					s += 0.1
				# its top end on that terrace, not over the edge of it
				if absf(_city_heap_h(tp - u * 0.05) - th) > 0.03:
					ok = false
				if ok:
					best = Vector3(tp.x, th, tp.z)
					best_f = f
			l += 0.1
		back += 0.25
	if best == Vector3.INF:
		push_warning("the city: no way to lay a slab up the heap from %s" % foot)
		return
	_city_ramp(best_f, best, width, mat)

# Solid under a flight or a ramp from `foot` to `top` (in eight steps, each a
# block from the ground to under it): nothing to walk in under its low end.
func _city_fill(foot: Vector3, top: Vector3, width: float, mat: Material) -> void:
	var d := top - foot
	var n := 8
	for i in range(1, n):
		var h := d.y * float(i) / float(n) - 0.25
		if h <= 0.05:
			continue
		var c := foot + Vector3(d.x, 0.0, d.z) * ((float(i) + 0.5) / float(n))
		_box_at(Vector3(width, h, Vector2(d.x, d.z).length() / float(n) + 0.02), Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), Vector3(c.x, foot.y + h * 0.5, c.z)), mat, true, false)

# A flight of stairs from `foot` to `top`, `width` wide: a solid slope to walk
# (treads drawn on it), solid under it unless `open` (a flight over another).
func _city_flight(foot: Vector3, top: Vector3, width: float, mat: Material, fill := true) -> void:
	flights.append([foot, top, width, "city_flight"])
	var d := top - foot
	var horiz := Vector2(d.x, d.z).length()
	var yaw := atan2(d.x, d.z)
	var rot := Vector3(-atan2(d.y, horiz), yaw, 0.0)
	_box_at(Vector3(width, 0.3, d.length() + 0.6), Transform3D(Basis.from_euler(rot), foot + d * 0.5 - d.normalized() * 0.3 - Vector3(0.0, 0.15, 0.0)), mat, true)
	var steps := int(ceil(horiz / 0.32))
	for k in steps:
		var t := (float(k) + 0.5) / float(steps)
		_box_at(Vector3(width, 0.12, horiz / float(steps) * 0.98), Transform3D(Basis(Vector3.UP, yaw), foot + d * t + Vector3(0.0, 0.06, 0.0)), mat, false, false)
	if fill:
		_city_fill(foot, top, width - 0.2, mat)

# A floor slab over `r` at `y` (its top), `holes` (Rect2s) left out of it.
func _city_slab(r: Rect2, y: float, holes: Array, mat: Material, th := 0.3) -> void:
	var xs: Array[float] = [r.position.x, r.end.x]
	for h: Rect2 in holes:
		xs.append(clampf(h.position.x, r.position.x, r.end.x))
		xs.append(clampf(h.end.x, r.position.x, r.end.x))
	xs.sort()
	for i in xs.size() - 1:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x1 - x0 < 0.05:
			continue
		var zs: Array = [Vector2(r.position.y, r.end.y)]
		for h: Rect2 in holes:
			if h.position.x < x1 - 0.01 and h.end.x > x0 + 0.01:
				var next: Array = []
				for seg: Vector2 in zs:
					if h.end.y <= seg.x or h.position.y >= seg.y:
						next.append(seg)
						continue
					if h.position.y > seg.x:
						next.append(Vector2(seg.x, h.position.y))
					if h.end.y < seg.y:
						next.append(Vector2(h.end.y, seg.y))
				zs = next
		for seg: Vector2 in zs:
			if seg.y - seg.x > 0.05:
				_aud_slab(x0, x1, seg.x, seg.y, y - th, y, mat)

# A low wall (a parapet, a rail round a well) from a to b, `h` high: solid.
func _city_low(a: Vector3, b: Vector3, h: float, mat: Material, th := 0.25) -> void:
	var d := b - a
	var l := Vector2(d.x, d.z).length()
	if l < 0.05:
		return
	_box_at(Vector3(th, h, l), Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), (a + b) * 0.5 + Vector3(0.0, h * 0.5, 0.0)), mat, true)

# The office: the corner building gutted to its concrete frame. Columns, three
# floors and a roof, each broken through somewhere; on its two street sides
# only a breast-high wall at each floor between the columns (the glass and
# its frames long gone: you fight across it), and the ground floor open to the
# streets; its back walls solid (party walls). Stairs switch back up its south
# side; a shell has holed the first floor. A post at the windows on each floor,
# marksmen on the roof.
func _city_office() -> void:
	var r := CITY_OFFICE
	var lv := CITY_OFFICE_LV
	var conc: Material = _city["concrete"]
	var top := lv * 3.0
	# the frame
	for x: float in [-25.7, -20.3, -15.1, -10.3]:
		for z: float in [6.3, 13.0, 19.7]:
			_box_at(Vector3(0.55, top, 0.55), Transform3D(Basis.IDENTITY, Vector3(x, top * 0.5, z)), conc, true)
	# the floors and the roof: the stairs' wells, the shell's hole
	var well0 := Rect2(-23.5, 17.2, 7.0, 2.4)          # over the flight from the ground (rising east)
	var well1 := Rect2(-23.0, 14.8, 7.5, 2.4)          # over the flight from the first floor (rising west)
	_city_slab(r, lv, [well0, Rect2(-15.8, 8.2, 3.2, 3.0)], conc)
	_city_slab(r, lv * 2.0, [well1], conc)
	_city_slab(r, top, [well0], conc, 0.36)
	_city_flight(Vector3(-23.5, 0.0, 18.4), Vector3(-16.5, lv, 18.4), 2.2, conc)
	_city_flight(Vector3(-16.0, lv, 16.0), Vector3(-23.0, lv * 2.0, 16.0), 2.2, conc)
	_city_flight(Vector3(-23.5, lv * 2.0, 18.4), Vector3(-16.5, top, 18.4), 2.2, conc)
	# rails round the wells (open on the side a flight comes up)
	for y: float in [lv, lv * 2.0, top]:
		var w: Rect2 = well1 if y == lv * 2.0 else well0
		_city_low(Vector3(w.position.x, y, w.position.y), Vector3(w.end.x, y, w.position.y), 1.0, _city["steel"], 0.12)
		if y == lv * 2.0:
			_city_low(Vector3(w.end.x, y, w.position.y), Vector3(w.end.x, y, w.end.y), 1.0, _city["steel"], 0.12)
		else:
			_city_low(Vector3(w.position.x, y, w.position.y), Vector3(w.position.x, y, w.end.y), 1.0, _city["steel"], 0.12)
	# the street sides: a breast-high wall at each floor over the ground, the
	# slab's edge; the ground floor open
	for k in range(1, 4):
		var y := lv * float(k)
		_city_low(Vector3(-10.25, y, 6.3), Vector3(-10.25, y, 19.7), 1.05, conc, 0.3)
		_city_low(Vector3(-25.7, y, 6.25), Vector3(-10.3, y, 6.25), 1.05, conc, 0.3)
	# the back: party walls, solid to the roof
	_aud_slab(-26.0, -25.6, 6.0, 20.0, 0.0, top + 1.05, _city["brick2"])
	_aud_slab(-26.0, -10.0, 19.6, 20.0, 0.0, top + 1.05, _city["brick2"])
	# what is left on the floors: desks overturned, cabinets, a heap under the shell's hole
	for p: Vector3 in [Vector3(-13.0, lv, 15.0), Vector3(-21.0, lv, 9.0), Vector3(-18.0, lv * 2.0, 10.0), Vector3(-13.5, lv * 2.0, 17.0),
			Vector3(-21.5, 0.0, 10.5), Vector3(-14.0, 0.0, 14.5)]:
		_box_at(Vector3(1.6, 0.78, 0.8), Transform3D(Basis(Vector3.UP, _city_rng.randf() * TAU), p + Vector3(0.0, 0.39, 0.0)), _city["metal"], true)
	_city_mound(Vector3(-14.2, 0.0, 9.7), Vector2(2.4, 2.2), 0.9, 71, _city["rubble"])
	for k in range(1, 3):
		var y := lv * float(k) + 1.0
		_city_sentries.append_array([Vector3(-11.3, y, 9.0), Vector3(-11.3, y, 16.0), Vector3(-18.0, y, 7.3)])
	_city_roofs.append_array([Vector3(-11.4, top + 1.0, 12.0), Vector3(-19.0, top + 1.0, 7.4), Vector3(-24.5, top + 1.0, 8.0)])

# The car park: three decks and a roof on columns, CITY_PARK_LV apart. The
# ramps run up its north side, each over the last (rising east, the next one
# starting back at the west end); at each deck you come off one at the east end
# and cross the deck to the next at the west. A breast-high wall round every
# deck over the ground, and between the decks and the ramps' run. Burnt cars
# on the decks; posts at its edges, marksmen on its roof.
func _city_park() -> void:
	var r := CITY_PARK
	var lv := CITY_PARK_LV
	var conc: Material = _city["concrete"]
	var strip := Vector2(8.6, 13.9)                    # the ramps' strip (z)
	var run := Vector2(14.0, 34.0)                     # their run (x)
	for x: float in [12.3, 19.3, 26.6, 33.8, 39.7]:
		for z: float in [8.3, 14.2, 22.0, 29.7]:
			_box_at(Vector3(0.6, lv * 3.0, 0.6), Transform3D(Basis.IDENTITY, Vector3(x, lv * 1.5, z)), conc, true)
	for k in range(1, 4):
		var y := lv * float(k)
		_city_slab(Rect2(r.position.x, 14.0, r.size.x, r.end.y - 14.0), y, [], conc)
		_aud_slab(r.position.x, run.x, r.position.y, 14.0, y - 0.3, y, conc)       # the north strip's west landing
		_aud_slab(run.y, r.end.x, r.position.y, 14.0, y - 0.3, y, conc)            # ...and its east one
		# the breast-high walls: round the deck, and along the ramps' run
		_city_low(Vector3(r.position.x, y, r.position.y + 0.15), Vector3(r.end.x, y, r.position.y + 0.15), 1.05, conc)
		_city_low(Vector3(r.position.x, y, r.end.y - 0.15), Vector3(r.end.x, y, r.end.y - 0.15), 1.05, conc)
		_city_low(Vector3(r.position.x + 0.15, y, r.position.y), Vector3(r.position.x + 0.15, y, r.end.y), 1.05, conc)
		_city_low(Vector3(r.end.x - 0.15, y, r.position.y), Vector3(r.end.x - 0.15, y, r.end.y), 1.05, conc)
		_city_low(Vector3(run.x + 0.6, y, 14.15), Vector3(run.y - 0.6, y, 14.15), 1.05, conc)
	# the ramps, each over the last
	for k in 3:
		var y := lv * float(k)
		var foot := Vector3(run.x, y, (strip.x + strip.y) * 0.5)
		var top := Vector3(run.y, y + lv, foot.z)
		if k == 0:
			_city_ramp(foot, top, strip.y - strip.x, conc)
		else:
			var d := top - foot
			flights.append([foot, top, strip.y - strip.x, "park_ramp"])
			_box_at(Vector3(strip.y - strip.x, 0.3, d.length() + 0.4), Transform3D(Basis.from_euler(Vector3(-atan2(d.y, Vector2(d.x, d.z).length()), atan2(d.x, d.z), 0.0)),
				foot + d * 0.5 - Vector3(0.0, 0.15, 0.0)), conc, true)
	# the cars left on it, burnt
	for c: Array in [[Vector3(17.0, 0.0, 18.5), 0.1], [Vector3(30.0, 0.0, 26.0), 1.5], [Vector3(22.0, lv, 25.5), 1.6], [Vector3(35.5, lv, 18.0), 0.05],
			[Vector3(16.5, lv * 2.0, 20.0), -0.1], [Vector3(29.0, lv * 2.0, 27.0), 1.45], [Vector3(24.0, lv * 3.0, 19.0), 0.7]]:
		_city_car(c[0], c[1])
	for k in range(1, 3):
		var y := lv * float(k) + 1.0
		_city_sentries.append_array([Vector3(13.2, y, 20.0), Vector3(26.0, y, 29.0), Vector3(39.0, y, 22.0)])
	_city_roofs.append_array([Vector3(13.3, lv * 3.0 + 1.0, 18.0), Vector3(20.0, lv * 3.0 + 1.0, 29.0), Vector3(38.8, lv * 3.0 + 1.0, 27.0)])

# The streets: the tram line down the boulevard on its poles and wires (some
# down), dead trees along it, lamps along the rest (some bent over), the wrecks
# (cars, the tram off its rails across the boulevard), barricades at the
# crossings (sandbags, steel hedgehogs, concrete blocks), craters, fires.
func _city_streets() -> void:
	var steel: Material = _city["steel"]
	var rng := _city_rng
	for x: float in [-0.72, 0.72]:
		_box_at(Vector3(0.09, 0.07, CITY_Z * 2.0), Transform3D(Basis.IDENTITY, Vector3(x, 0.035, 0.0)), steel, false, false)
	var z := -CITY_Z + 8.0
	while z < CITY_Z - 8.0:
		for s: float in [-1.0, 1.0]:
			var p := Vector3(s * 8.6, 0.0, z)
			var lean := rng.randf_range(0.0, 0.5) if rng.randf() < 0.2 else 0.0
			var b := Basis(Vector3.BACK, -s * lean)
			_box_at(Vector3(0.24, 7.6, 0.24), Transform3D(b, p + b * Vector3(0.0, 3.8, 0.0)), steel, true, true)
			if lean < 0.05:
				_box_at(Vector3(4.6, 0.07, 0.07), Transform3D(Basis.IDENTITY, Vector3(s * 6.4, 7.1, z)), steel, false, false)
		if rng.randf() < 0.7:
			var sag := 0.25 if rng.randf() < 0.7 else 2.4
			_box_at(Vector3(0.04, 0.04, 18.0), Transform3D(Basis(Vector3.RIGHT, (6.75 - sag - 6.75) / 9.0), Vector3(0.0, 6.75 - sag * 0.5, z + 9.0)), steel, false, false)
		if absf(z) > 14.0 and rng.randf() < 0.85:
			for s: float in [-1.0, 1.0]:
				_city_tree(Vector3(s * 8.2, 0.1, z + 6.0), int(z * 13.0 + s * 5.0))
		z += 18.0
	# lamps along the side and cross streets
	for xs: float in CITY_SIDE:
		var lz := -CITY_Z + 12.0
		var side := 1.0
		while lz < CITY_Z - 10.0:
			if absf(lz - roundf(lz / 38.0) * 38.0) > 8.0:
				_city_lamp(Vector3(xs + side * 5.0, 0.1, lz), -side, rng)
			side = -side
			lz += 17.0
	for zs: float in CITY_CROSS:
		var lx := -CITY_X + 10.0
		var side := 1.0
		while lx < CITY_X - 8.0:
			if absf(lx) > 14.0 and absf(absf(lx) - 56.0) > 8.0:
				_city_lamp(Vector3(lx, 0.1, zs + side * 5.0), -side, rng, true)
			side = -side
			lx += 19.0
	# the wrecks
	for c: Array in [[Vector3(-4.5, 0.0, 47.0), 0.25], [Vector3(5.5, 0.0, -50.0), -0.3], [Vector3(-6.5, 0.0, -20.0), 0.05], [Vector3(6.0, 0.0, 9.0), 2.9],
			[Vector3(-58.5, 0.0, -58.0), 0.0], [Vector3(-53.0, 0.0, 20.0), 3.0], [Vector3(54.0, 0.0, 47.0), 0.4], [Vector3(58.5, 0.0, -17.0), 3.1],
			[Vector3(-30.0, 0.0, 40.0), 1.62], [Vector3(-70.0, 0.0, -36.0), 1.5], [Vector3(30.0, 0.0, -40.5), 1.3], [Vector3(72.0, 0.0, 2.5), 1.57],
			[Vector3(20.0, 0.0, 2.0), 1.9], [Vector3(-40.0, 0.0, -2.0), 1.5], [Vector3(44.0, 0.0, 39.5), 1.6], [Vector3(-6.5, 0.0, 52.0), 0.1]]:
		_city_car(c[0], c[1], rng.randf() < 0.12)
	_city_tram(Vector3(1.0, 0.0, 24.0), 0.55)
	# the barricades at the crossings
	_city_sandbags(Vector3(-3.0, 0.0, -31.5), 3.0, PI, false)
	_city_sandbags(Vector3(4.5, 0.0, -44.5), 2.6, 0.0, false)
	for p: Vector3 in [Vector3(-7.0, 0.0, -36.0), Vector3(-2.0, 0.0, -39.5), Vector3(7.5, 0.0, -35.0), Vector3(53.0, 0.0, -41.0),
			Vector3(59.0, 0.0, -35.5), Vector3(-59.0, 0.0, 3.0), Vector3(-52.5, 0.0, -2.5), Vector3(2.5, 0.0, 33.5), Vector3(-6.0, 0.0, 42.0)]:
		_city_hedgehog(p, rng.randf() * TAU)
	for k in 5:
		var p := Vector3(-7.5 + float(k) * 3.6, 0.0, 36.0 + (1.6 if k % 2 == 0 else -1.6))
		_box_at(Vector3(2.0, 0.85, 0.6), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.15, 0.15)), p + Vector3(0.0, 0.42, 0.0)), _city["concrete"], true)
	_city_sandbags(Vector3(-56.0, 0.0, 5.0), 2.8, PI * 0.5, false)
	_city_sandbags(Vector3(56.0, 0.0, -30.5), 2.4, PI, false)
	for c: Array in [[Vector3(-3.0, 0.0, -2.0), 3.4], [Vector3(4.0, 0.0, -60.0), 2.8], [Vector3(-56.0, 0.0, -24.0), 2.5], [Vector3(57.0, 0.0, 16.0), 3.0],
			[Vector3(-70.0, 0.0, 38.0), 2.6], [Vector3(36.0, 0.0, 38.5), 2.4], [Vector3(-2.0, 0.0, 30.0), 2.0], [Vector3(66.0, 0.0, -38.0), 2.8]]:
		_city_crater(c[0], c[1], int(c[0].x * 3.0 + c[0].z))
	for p: Vector3 in [Vector3(-58.5, 0.9, -58.0), Vector3(58.5, 0.9, -17.0), Vector3(-4.5, 0.9, 47.0), Vector3(32.0, 5.6, -19.5)]:
		_city_fire(p, 1.0)

# A car, burnt out to the metal on its rims (`over`: on its roof).
func _city_car(p: Vector3, yaw: float, over := false) -> void:
	var b := Basis(Vector3.UP, yaw)
	if over:
		b = b * Basis(Vector3.BACK, PI)
	var m: Material = _city["metal"]
	var lift := Vector3(0.0, 1.45, 0.0) if over else Vector3.ZERO
	var at := p + lift
	# (solid to 1.15 m; under a deck, to 1.6, so its roof bakes no island of navmesh with 1.9 m over it)
	var ch := 1.6 if CITY_PARK.has_point(Vector2(p.x, p.z)) else 1.15
	_fk.collide_box(Vector3(1.9, ch, 4.5), Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0.0, ch * 0.5, 0.0)))
	# the body (the bonnet and boot sloped down off it), the cabin burnt out to
	# its pillars, dark inside, the roof sagging on them; on its rims
	_box_at(Vector3(1.85, 0.5, 4.4), Transform3D(b, at + b * Vector3(0.0, 0.55, 0.0)), m, false)
	_box_at(Vector3(1.8, 0.14, 1.25), Transform3D(b * Basis(Vector3.RIGHT, 0.12), at + b * Vector3(0.0, 0.84, -1.55)), m, false)
	_box_at(Vector3(1.8, 0.14, 0.9), Transform3D(b * Basis(Vector3.RIGHT, -0.16), at + b * Vector3(0.0, 0.86, 1.75)), m, false)
	_box_at(Vector3(1.62, 0.5, 2.0), Transform3D(b, at + b * Vector3(0.0, 1.05, 0.2)), _city["dark"], false, false)
	for s: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			_box_at(Vector3(0.08, 0.56, 0.08), Transform3D(b * Basis(Vector3.RIGHT, e * 0.42), at + b * Vector3(s * 0.8, 1.06, 0.2 + e * 1.0)), m, false, false)
			_cyl_at(0.31, 0.31, 0.16, Transform3D(b * Basis(Vector3.BACK, PI * 0.5), at + b * Vector3(s * 0.86, 0.3, e * 1.42)), _city["steel"], false, 10, false)
	_box_at(Vector3(1.66, 0.07, 1.95), Transform3D(b * Basis(Vector3.BACK, 0.04), at + b * Vector3(0.0, 1.34, 0.2)), m, false)

# The bus, burnt out, its windows a dark band.
func _city_bus(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_box_at(Vector3(2.5, 2.0, 10.8), Transform3D(b, p + Vector3(0.0, 1.35, 0.0)), _city["bus"], true)
	_box_at(Vector3(2.52, 0.9, 10.2), Transform3D(b, p + b * Vector3(0.0, 2.75, -0.1)), _city["dark"], false)
	_box_at(Vector3(2.45, 0.12, 10.6), Transform3D(b * Basis(Vector3.BACK, 0.05), p + b * Vector3(0.0, 3.26, 0.0)), _city["bus"], false)
	for s: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			_cyl_at(0.48, 0.48, 0.25, Transform3D(b * Basis(Vector3.BACK, PI * 0.5), p + b * Vector3(s * 1.1, 0.48, e * 3.6)), _city["steel"], false, 12, false)

# The tram, thrown off its rails across the boulevard and settled leaning.
func _city_tram(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, 0.12)
	var tram: Material = _city["tram"]
	_box_at(Vector3(2.4, 1.5, 13.5), Transform3D(b, p + b * Vector3(0.0, 1.25, 0.0)), tram, true)
	_box_at(Vector3(2.42, 1.0, 12.8), Transform3D(b, p + b * Vector3(0.0, 2.5, 0.0)), _city["dark"], true)
	_box_at(Vector3(2.3, 0.3, 13.2), Transform3D(b, p + b * Vector3(0.0, 3.15, 0.0)), tram, true)
	_box_at(Vector3(0.6, 0.7, 2.0), Transform3D(b * Basis(Vector3.RIGHT, 0.3), p + b * Vector3(0.0, 3.6, -2.0)), _city["steel"], false)   # its pantograph, folded
	for e: float in [-1.0, 1.0]:
		_box_at(Vector3(1.8, 0.5, 2.6), Transform3D(b, p + b * Vector3(0.0, 0.25, e * 4.5)), _city["steel"], false)

# A tree in the street, burnt to a trunk and a few limbs.
func _city_tree(p: Vector3, sd: int) -> void:
	_tree_at(p, 2.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var h := rng.randf_range(3.6, 6.0)
	var char: Material = _city["char"]
	_cyl_at(0.24, 0.12, h, Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.08, 0.08)), p + Vector3(0.0, h * 0.5, 0.0)), char, true, 8)
	for k in rng.randi_range(2, 5):
		var a := rng.randf() * TAU
		var l := rng.randf_range(0.9, 2.2)
		var at := p + Vector3(0.0, h * rng.randf_range(0.55, 0.95), 0.0)
		var tilt := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, rng.randf_range(0.5, 1.1))
		_cyl_at(0.08, 0.03, l, Transform3D(tilt, at + tilt * Vector3(0.0, l * 0.5, 0.0)), char, false, 6, true)

# A street lamp, its arm over the road (`face`: which way across, on x or z);
# one in five bent over by a blast.
func _city_lamp(p: Vector3, face: float, rng: RandomNumberGenerator, along_x := false) -> void:
	var steel: Material = _city["steel"]
	var bend := Basis.IDENTITY
	if rng.randf() < 0.2:
		bend = Basis(Vector3.RIGHT if along_x else Vector3.BACK, rng.randf_range(0.4, 1.1) * (1.0 if rng.randf() < 0.5 else -1.0))
	_cyl_at(0.09, 0.07, 6.2, Transform3D(bend, p + bend * Vector3(0.0, 3.1, 0.0)), steel, false, 8, true)
	var arm := Vector3(0.0, 0.0, face) if along_x else Vector3(face, 0.0, 0.0)
	_box_at(Vector3(0.08, 0.08, 1.5) if along_x else Vector3(1.5, 0.08, 0.08), Transform3D(bend, p + bend * (Vector3(0.0, 6.1, 0.0) + arm * 0.7)), steel, false, false)
	_box_at(Vector3(0.35, 0.18, 0.55), Transform3D(bend, p + bend * (Vector3(0.0, 6.0, 0.0) + arm * 1.4)), steel, false, false)

# A ring (or a straight run) of sandbags breast high: a gun pit, a wall across a street.
func _city_sandbags(c: Vector3, r: float, yaw: float, ring: bool) -> void:
	var sand: Material = _city["sand"]
	var n := 5 if ring else 3
	for k in n:
		var a := yaw + (float(k) - float(n - 1) * 0.5) * (0.72 if ring else 0.0)
		var p: Vector3
		var b: Basis
		if ring:
			p = c + Vector3(sin(a), 0.0, cos(a)) * r
			b = Basis(Vector3.UP, a)
		else:
			b = Basis(Vector3.UP, yaw)
			p = c + b * Vector3((float(k) - 1.0) * 1.9, 0.0, 0.0)
		_box_at(Vector3(1.95, 1.1, 0.7), Transform3D(b, p + Vector3(0.0, 0.55, 0.0)), sand, true, true)
		for row in 3:
			_box_at(Vector3(0.62, 0.3, 0.55), Transform3D(b, p + b * Vector3(-0.65 + float(row % 2) * 0.3, 1.18 + float(row) * 0.0, 0.0)), sand, false, false)

# Steel hedgehog: three girders crossed, to stop a vehicle and shelter a man.
func _city_hedgehog(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	for k in 3:
		var axis := [Vector3(1.0, 1.0, 0.0), Vector3(-1.0, 1.0, 0.0), Vector3(0.0, 1.0, 1.0)][k] as Vector3
		var d := (b * axis).normalized()
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		_box_at(Vector3(0.16, 0.16, 2.3), Transform3D(Basis(x, d.cross(x), d), p + Vector3(0.0, 0.75, 0.0)), _city["steel"], false)
	_fk.collide_box(Vector3(1.2, 1.3, 1.2), Transform3D(b, p + Vector3(0.0, 0.65, 0.0)))

# A crater: the scorch, the road thrown up round its lip in lumps.
func _city_crater(p: Vector3, r: float, sd: int) -> void:
	var d := Decal.new()
	Build.props(d, {texture_albedo = Tex.scorch(sd), size = Vector3(r * 2.6, 2.0, r * 2.6), position = p, modulate = Color(0.75, 0.73, 0.7, 0.95)})
	add_child(d)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for k in 9:
		var a := TAU * (float(k) + rng.randf_range(-0.3, 0.3)) / 9.0
		var rock := FortKit.rock(sd * 3 + k, Vector3.ONE).surface_get_arrays(0)
		var s := rng.randf_range(0.35, 0.75)
		_fk.arrays(rock, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.5, s)), p + Vector3(cos(a), 0.0, sin(a)) * r * rng.randf_range(0.8, 1.0)), _city["asphalt"])

# A fire: flames licking up, a light that flickers with them (_city_tick).
func _city_fire(p: Vector3, sc: float) -> void:
	var mat := StandardMaterial3D.new()
	Build.props(mat, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES, billboard_keep_scale = true,
		albedo_texture = Tex.billow(77, true), vertex_color_use_as_albedo = true,
	})
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = mat
	var f := CPUParticles3D.new()
	add_child(f)
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.75, 0.35, 0.9))
	grad.set_color(1, Color(0.6, 0.15, 0.03, 0.0))
	Build.props(f, {
		mesh = q, amount = 26, lifetime = 0.9, local_coords = false, position = p, emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE,
		emission_sphere_radius = 0.5 * sc, direction = Vector3.UP, spread = 18.0, gravity = Vector3(0.0, 2.5, 0.0),
		initial_velocity_min = 0.6, initial_velocity_max = 1.6, scale_amount_min = 0.7 * sc, scale_amount_max = 1.5 * sc, color_ramp = grad,
	})
	var l := _omni(p + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.55, 0.22), 7.0 * sc, 1.8)
	_city_fires.append([l, 1.8, randf() * 10.0])

func _city_tick(delta: float) -> void:
	_city_t += delta
	for e: Array in _city_fires:
		var l := e[0] as OmniLight3D
		if is_instance_valid(l):
			var t := _city_t * 9.0 + float(e[2])
			l.light_energy = float(e[1]) * (0.7 + 0.18 * sin(t) + 0.12 * sin(t * 2.7 + 1.3))

# Every street's end: a building come down across it, heaped higher than a man
# climbs (a heap he can get onto at its foot, then a face sheer to nine metres),
# slabs leant on it. Past it the city goes on (_city_far).
func _city_street_ends() -> void:
	var ends: Array = []           # [centre, along (x or z), width]
	for x: float in [0.0] + CITY_SIDE:
		var w := CITY_BLVD * 2.0 + 5.0 if x == 0.0 else CITY_ST * 2.0 + 5.0
		ends.append([Vector3(x, 0.0, -CITY_Z + 3.0), true, w])
		ends.append([Vector3(x, 0.0, CITY_Z - 3.0), true, w])
	for z: float in CITY_CROSS:
		ends.append([Vector3(-CITY_X + 3.0, 0.0, z), false, CITY_ST * 2.0 + 5.0])
		ends.append([Vector3(CITY_X - 3.0, 0.0, z), false, CITY_ST * 2.0 + 5.0])
	var k := 0
	for e: Array in ends:
		var c: Vector3 = e[0]
		var along_x: bool = e[1]
		var w: float = e[2]
		var inward := Vector3(0.0, 0.0, -signf(c.z)) if along_x else Vector3(-signf(c.x), 0.0, 0.0)
		var size := Vector3(w, 9.0, 6.0) if along_x else Vector3(6.0, 9.0, w)
		var turn := Basis(Vector3.UP, atan2(inward.x, inward.z))
		# what stops you: sheer, nine metres (with a heap at its foot you can get onto)
		_fk.collide_box(size, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 4.5, 0.0)))
		_city_mound(c + inward * 4.5, Vector2(w * 0.5, 2.6) if along_x else Vector2(2.6, w * 0.5), 2.0, 900 + k, _city["rubble_b"] if k % 2 == 0 else _city["rubble"])
		# what you see: the building that came down across the street, a heap to
		# the height of its second floor, its pieces all over it, slabs of its
		# fronts leant up on it
		var rng := RandomNumberGenerator.new()
		rng.seed = 950 + k
		var big := FortKit.rock(960 + k, Vector3.ONE).surface_get_arrays(0)
		var span := Vector2(w * 0.55, 7.5) if along_x else Vector2(7.5, w * 0.55)
		_fk.arrays(big, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)).scaled(Vector3(span.x * 2.0, 19.0, span.y * 2.0)), c - inward * 1.5), _city["rubble"])
		_city_chunks(c - inward * 1.5, span, 9.2, 60, rng)
		for j in 6:
			var s := (float(j) / 5.0 - 0.5) * w * 0.85
			var at := c + turn * Vector3(s, 0.0, 0.0) + inward * rng.randf_range(3.2, 4.4) + Vector3(0.0, rng.randf_range(3.0, 5.5), 0.0)
			var lean := turn * Basis(Vector3.RIGHT, -rng.randf_range(0.35, 0.8)) * Basis(Vector3.BACK, rng.randf_range(-0.3, 0.3))
			var slab: Material = [_city["concrete"], _city["brick"], _city["plaster"]][j % 3]
			_fk.box(Vector3(rng.randf_range(2.5, 5.0), rng.randf_range(4.5, 7.5), 0.4), Transform3D(lean, at), slab, false, 0.0)
			if j % 2 == 0:
				_fk.box(Vector3(0.22, 0.3, rng.randf_range(4.0, 7.0)), Transform3D(turn * Basis.from_euler(Vector3(rng.randf_range(-0.9, -0.3), rng.randf_range(-0.6, 0.6), 0.0)),
					at + Vector3(rng.randf_range(-1.5, 1.5), 1.5, 0.0)), _city["steel"], false, 0.0)
		k += 1

# The edge: walls nobody sees, higher than any roof, round the play area.
func _city_bounds() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	for e: Array in [[Vector3(CITY_X + 0.5, 30.0, 0.0), Vector3(1.0, 60.0, CITY_Z * 2.0 + 4.0)], [Vector3(-CITY_X - 0.5, 30.0, 0.0), Vector3(1.0, 60.0, CITY_Z * 2.0 + 4.0)],
			[Vector3(0.0, 30.0, CITY_Z + 0.5), Vector3(CITY_X * 2.0 + 4.0, 60.0, 1.0)], [Vector3(0.0, 30.0, -CITY_Z - 0.5), Vector3(CITY_X * 2.0 + 4.0, 60.0, 1.0)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = e[1]
		cs.shape = bs
		cs.position = e[0]
		body.add_child(cs)

# The city past the boundary, to the haze: blocks of towers and terraces, many
# broken off, seen and never reached (no collision, no shadow: `far` is its own batch).
func _city_far(far: FortKit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1399
	var mats := [_city["far"], _city["far2"]]
	for k in 170:
		var side := k % 4
		var along := rng.randf_range(-230.0, 230.0)
		var out := rng.randf_range(4.0, 150.0)
		var p: Vector3
		match side:
			0: p = Vector3(along, 0.0, -CITY_Z - 8.0 - out)
			1: p = Vector3(along, 0.0, CITY_Z + 8.0 + out)
			2: p = Vector3(-CITY_X - 8.0 - out, 0.0, along * 0.8)
			_: p = Vector3(CITY_X + 8.0 + out, 0.0, along * 0.8)
		var w := rng.randf_range(12.0, 28.0)
		var d := rng.randf_range(12.0, 24.0)
		var h := rng.randf_range(14.0, 30.0) + out * rng.randf_range(0.0, 0.25)
		var m: Material = mats[rng.randi() % 2]
		far.box(Vector3(w, h, d), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)), p + Vector3(0.0, h * 0.5, 0.0)), m, false, 0.0, false)
		if rng.randf() < 0.45:
			# broken off: a stump of its top floors at a slant
			var bw := w * rng.randf_range(0.3, 0.6)
			far.box(Vector3(bw, rng.randf_range(4.0, 10.0), d * 0.9), Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.5, 0.5)),
				p + Vector3(rng.randf_range(-0.3, 0.3) * w, h + 1.5, 0.0)), m, false, 0.0, false)

# Smoke going up from the city round, and from a fire in the fallen block.
func _city_smoke() -> void:
	var mat := StandardMaterial3D.new()
	Build.props(mat, {
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES, billboard_keep_scale = true,
		albedo_texture = Tex.billow(91, false), vertex_color_use_as_albedo = true, roughness = 1.0,
	})
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = mat
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	grad.colors = PackedColorArray([Color(0.16, 0.15, 0.14, 0.0), Color(0.2, 0.19, 0.18, 0.85), Color(0.42, 0.41, 0.4, 0.0)])
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.25))
	curve.add_point(Vector2(1.0, 1.0))
	for e: Array in [[Vector3(-130.0, 0.0, -150.0), 1.0], [Vector3(150.0, 0.0, -60.0), 1.3], [Vector3(90.0, 0.0, 170.0), 1.1],
			[Vector3(-160.0, 0.0, 90.0), 0.9], [Vector3(40.0, 0.0, -190.0), 1.4], [Vector3(32.0, 5.0, -19.5), 0.45]]:
		var s: float = e[1]
		var pp := CPUParticles3D.new()
		add_child(pp)
		Build.props(pp, {
			mesh = q, amount = 34, lifetime = 28.0, preprocess = 28.0, local_coords = false, position = e[0],
			emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 4.0 * s, direction = Vector3.UP, spread = 10.0,
			gravity = Vector3(0.35, 0.12, 0.08), initial_velocity_min = 2.5 * s, initial_velocity_max = 4.0 * s,
			scale_amount_min = 9.0 * s, scale_amount_max = 16.0 * s, scale_amount_curve = curve, color_ramp = grad,
		})

# Dust and ash coming down, always round you (carried with you, left where it falls).
func _city_ash() -> void:
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	var mat := StandardMaterial3D.new()
	Build.props(mat, {
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.74, 0.72, 0.69, 0.6), billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES, billboard_keep_scale = true,
	})
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = mat
	var p := CPUParticles3D.new()
	pl.add_child(p)
	Build.props(p, {
		mesh = q, amount = 600, lifetime = 10.0, preprocess = 10.0, local_coords = false, position = Vector3(0.0, 12.0, 0.0),
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(28.0, 5.0, 28.0), direction = Vector3(0.2, -1.0, 0.1),
		spread = 35.0, gravity = Vector3(0.15, -0.5, 0.05), initial_velocity_min = 0.3, initial_velocity_max = 1.1,
		scale_amount_min = 0.02, scale_amount_max = 0.05,
	})
	p.add_to_group("weather")

# Where the garrison stands in the city: the crossings and the barricades,
# round the square, the fallen block's ground, the office's floors and the car
# park's decks; its sentries at the office's windows, the car park's edges, on
# the plinth and the heaps (_city_sentries); its marksmen on the roofs
# (_city_roofs, laid as the roofs were); drones over the streets. The field
# is every street, the square, the fallen block and the two buildings' floors.
func _spawn_city_bots() -> void:
	if _boss_stage_setup(Vector3(0.0, 30.0, 0.0)):
		return
	# (every spot a kind is given grows the wave, as on every map: given a spot
	# for every crossing, window and roof, wave 9 came out 150 strong, a third of
	# it marksmen. These weigh about what the Stronghold's do; the field spreads
	# the riflemen and runners over every street.)
	_pool("rifle", _clear_floor([Vector3(6.0, 1.0, -40.0), Vector3(-5.0, 1.0, -28.0), Vector3(-7.0, 1.0, 14.0), Vector3(6.0, 1.0, 31.0),
		Vector3(-56.0, 1.0, -50.0), Vector3(-57.0, 1.0, 26.0), Vector3(56.0, 1.0, -46.0), Vector3(55.0, 1.0, 28.0), Vector3(-30.0, 1.0, -38.0),
		Vector3(30.0, 1.0, 0.0), Vector3(-28.0, 1.0, -22.0), Vector3(14.0, 1.0, -18.0), Vector3(-14.0, 4.8, 12.0), Vector3(-20.0, 8.6, 12.5),
		Vector3(20.0, 4.4, 20.0), Vector3(33.0, 7.8, 17.0)]))
	_pool("runner", _clear_floor([Vector3(14.0, 1.0, -3.0), Vector3(-20.0, 1.0, -31.0), Vector3(60.0, 1.0, 20.0), Vector3(-60.0, 1.0, -20.0),
		Vector3(10.0, 1.0, 50.0), Vector3(46.0, 1.0, -4.0)]))
	_pool("brute", _clear_floor([Vector3(0.0, 1.0, -36.0), Vector3(-30.0, 1.0, 0.0), Vector3(56.0, 1.0, 10.0)]))
	_pool("warden", _clear_floor([Vector3(-4.0, 1.0, 18.0), Vector3(4.0, 1.0, -26.0), Vector3(-56.0, 1.0, 40.0)]))
	_pool("signaller", _clear_floor([Vector3(-33.0, 1.0, -24.0), Vector3(26.0, 4.4, 24.0)]))
	_pool("artillery", _clear_floor([Vector3(-46.0, 1.0, -27.0), Vector3(40.0, 1.0, 40.0)]))
	# six sentry posts (the marksmen's roofs are picked below, against the field)
	var posts: Array = _city_sentries.duplicate()
	posts.shuffle()
	_pool("sentry", posts.slice(0, 6))
	_pool("gargoyle", [Vector3(0.0, 18.0, -50.0), Vector3(0.0, 20.0, 0.0), Vector3(-56.0, 16.0, 30.0), Vector3(56.0, 17.0, -30.0),
		Vector3(30.0, 20.0, 20.0)])
	# the field: every street, the square, the fallen block, the two buildings' floors
	var field := []
	var rects := [Rect2(-8.5, -64.0, 17.0, 128.0), Rect2(-60.5, -64.0, 9.0, 128.0), Rect2(51.5, -64.0, 9.0, 128.0),
		Rect2(-78.0, -42.5, 156.0, 9.0), Rect2(-78.0, -4.5, 156.0, 9.0), Rect2(-78.0, 33.5, 156.0, 9.0),
		CITY_SQUARE.grow(-1.5), CITY_FALLEN.grow(-1.5)]
	for r: Rect2 in rects:
		var x := r.position.x
		while x <= r.end.x:
			var z := r.position.y
			while z <= r.end.y:
				field.append(Vector3(x, 1.0, z))
				z += 9.0
			x += 9.0
	for y: float in [CITY_OFFICE_LV + 1.0, CITY_OFFICE_LV * 2.0 + 1.0]:
		field.append_array([Vector3(-13.0, y, 9.0), Vector3(-13.0, y, 14.0), Vector3(-19.0, y, 11.0)])
	for k in range(0, 4):
		var y := CITY_PARK_LV * float(k) + 1.0
		field.append_array([Vector3(16.0, y, 18.0), Vector3(24.0, y, 25.0), Vector3(34.0, y, 19.0)])
	_pool("field", field)
	# the marksmen: eight roofs a wave, two of the office's, two of the car park's,
	# and four of the terraces' from those that see ROOF_SIGHT of the field at the
	# least (2026-11-29: some looked over the city's edge or at a wall across a
	# narrow street, where nobody could hit them and they hit nobody)
	var n := _city_roofs.size()
	var roofs: Array = [_city_roofs[n - 6], _city_roofs[n - 5], _city_roofs[n - 3], _city_roofs[n - 2]]
	var rest: Array = _city_roofs.slice(0, n - 6).filter(func(p: Vector3) -> bool: return _post_sight(p, field) >= ROOF_SIGHT)
	rest.shuffle()
	roofs.append_array(rest.slice(0, 4))
	_pool("sniper", roofs)
	_muster()

# ============================ LEVEL 12: BREACHSITE =============================
# A way down to one of the containment sites, broken open from below. On the
# surface a squat concrete headhouse on a plain of black stone, its roof torn
# open from inside. Under it the freight shaft, 24 m square and 60 m deep: a
# service stair switching back down its north wall, and a deck of catwalks
# every six metres, east and south round the shaft at the levels (B1 to B4),
# west at the half levels between them, each over the next, so a level's
# south-west corner drops you onto the half level and the half level's onto
# the next. Two maintenance gantries have come down off their far ends and lie
# as ramps from a level to the next. At the bottom the containment door, burst
# outward, and the hall behind it; behind the west wall the egress stair, from
# the floor to the top half level, with a hatch through the wall at every
# landing that opens only from the stair's side: the way back up once you have
# been down, never a way round the shaft. Nothing here is contained any more.
#
# The shaft is x and z -BR_W..BR_W, its floor at 0 and the surface at BR_TOP
# (built upward: no floor of a map goes under OOB_Y). The service stair fills
# the north side to BR_TOWER, and a column BR_POD_R round BR_POD is kept clear
# from the floor to the sky for the pod.
const BR_W := 12.0            # half the shaft's inside width
const BR_T := 1.6             # its walls' thickness
const BR_TOP := 60.0          # the surface: the headhouse's floor
const BR_STEP := 12.0         # a level to the next: B1 48, B2 36, B3 24, B4 12, the floor 0
const BR_BAND := 3.0          # a catwalk's width
const BR_TOWER := -6.9        # the service stair's outer edge (z): it fills the north side
const BR_LANES := Vector2(-10.7, -8.1)   # its lanes (z): a level down to its half level; the half level on down to the next
const BR_RUN := 6.0           # its flights run x -BR_RUN..BR_RUN
const BR_POD := Vector3(-2.5, 0.0, 1.5)  # where the pod sets down on the shaft's floor
const BR_POD_R := 4.6         # the column kept clear over it (half its width)
const BR_HH := 17.0           # the headhouse's half width, outside
const BR_HH_H := 9.0          # its walls over its floor
const BR_HOLE := Rect2(-9.0, -6.0, 16.0, 15.0)   # the breach in its roof (x, z)
const BR_SX := Vector2(-19.8, -13.6)   # the egress stair's inside (x), behind the west wall
const BR_SN := Vector2(-8.5, -5.5)     # its north landings (z): at the half levels, 6 to 54
const BR_SS := Vector2(8.5, 11.5)      # its south landings: the floor and the levels, 0 to 48
const BR_EDGE := 55.0         # the plateau, walled off unseen
const BR_YARD := Rect2(-30.0, -30.0, 60.0, 64.0)   # the yard round the headhouse (x, z), hemmed in by crags; more of it south, where you come down
const BR_FALLEN := [1, 3]     # the levels a gantry came down from, onto the next
# where each level's rail is gone (x spans along its south edge, z along its east)
const BR_SOUTH_GAPS := {1: [Vector2(-4.0, -1.6)], 2: [Vector2(1.0, 3.2)], 3: [Vector2(-6.5, -4.4)], 4: [Vector2(3.5, 9.0)]}
const BR_EAST_GAPS := {1: [Vector2(2.0, 3.8)], 2: [], 3: [Vector2(-3.4, -1.6)], 4: []}
# what was left standing on the catwalks: [kind, (x, z), yaw]. Each stands
# against the wall and no deeper than a metre: a catwalk is three, and the
# garrison's navmesh needs the rest to get by.
const BR_LEVEL_PROPS := {
	1: [["crates", Vector2(11.45, -4.0), 0.0], ["barrier", Vector2(9.75, 7.0), 0.0], ["crate", Vector2(5.0, 11.45), PI * 0.5],
		["console", Vector2(-3.0, 11.5), PI], ["drum", Vector2(-7.4, 11.5), PI * 0.5]],
	2: [["crate", Vector2(11.45, -3.0), 0.04], ["drum", Vector2(11.5, 3.5), 0.0], ["barrier", Vector2(3.0, 9.75), PI * 0.5],
		["console", Vector2(-8.2, 11.5), PI]],
	3: [["console", Vector2(11.5, -3.5), -PI * 0.5], ["crates", Vector2(11.45, 8.2), 0.0], ["drum", Vector2(4.0, 11.5), PI * 0.5],
		["crate", Vector2(-1.5, 11.45), PI * 0.5 + 0.04], ["barrier", Vector2(-7.0, 9.75), PI * 0.5]],
	4: [["crates", Vector2(11.45, -4.5), 0.0], ["crate", Vector2(11.45, 2.5), 0.0], ["drum", Vector2(-2.0, 11.5), PI * 0.5],
		["console", Vector2(-7.5, 11.5), PI]],
}
# ...and on the half levels (k 0..4: 54 down to 6). A climb is a stair of three
# crates under the level's corner over it: a jump at a time, up six metres.
const BR_HALF_PROPS := {
	0: [["crates", Vector2(-11.45, -2.0), 0.0], ["drum", Vector2(-11.5, 5.5), 0.0]],
	1: [["console", Vector2(-11.5, 1.0), PI * 0.5], ["crate", Vector2(-11.45, 7.5), 0.04]],
	2: [["crate", Vector2(-11.45, -2.5), 0.0], ["climb", Vector2(-11.45, 6.6), 0.0]],
	3: [["barrier", Vector2(-9.75, 0.0), 0.0], ["crates", Vector2(-11.45, 6.0), 0.0]],
	4: [["drum", Vector2(-11.5, -2.0), 0.0], ["climb", Vector2(-11.45, 6.6), 0.0]],
}

var _br := {}                    # Breachsite's materials (_br_materials)
var _br_lamps: Array = []        # its lights that fail or pulse: [light, energy, phase, how]
var _br_beacon: Node3D = null    # the beacon over the containment door, still turning
var _br_t := 0.0

func _build_breach_level() -> void:
	_setup_input()
	_build_materials()
	_br_materials()
	_br_env()
	_new_navregion(AABB(Vector3(-BR_EDGE, -1.5, -BR_EDGE), Vector3(BR_EDGE * 2.0, BR_TOP + 13.5, BR_EDGE * 2.0)))
	_fk = FortKit.new(_navregion)
	_br_shaft()
	_br_tower()
	for k in range(1, 5):
		_br_level(k)
		_br_room(k)
	for k in 5:
		_br_half(k)
	_br_gantries()
	_br_bottom()
	_br_hall()
	_br_egress()
	_br_headhouse()
	_br_surface()
	_br_lights()
	_fk.commit(self)
	_fk = null
	_br_hatches()
	_br_signs()
	# (its stacked decks cut the floor into enough small pieces that two baked edges can land in one merge slot)
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(get_world_3d().navigation_map, 0.001)
	_bake_nav()
	_spawn_player(Vector3(0.0, BR_TOP + 1.0, 27.0))     # in the yard, the headhouse ahead
	_spawn_breach_bots()
	_build_hud()
	_start_music()

func _br_materials() -> void:
	var lamp := func(col: Color, e: float) -> StandardMaterial3D:
		return Build.mat({albedo_color = col, emission_enabled = true, emission = col, emission_energy_multiplier = e})
	var wet := _tex_surf(Tex.panels(1202, Color(0.2, 0.2, 0.2), 3, 3, 1.0), 0.16)
	wet.roughness = 0.5      # (the shaft's floor: wet)
	_br = {
		"concrete": _tex_surf(Tex.panels(1201, Color(0.34, 0.34, 0.33), 4, 3, 0.8), 0.11),
		"floor": wet,
		"stone": _tex_surf(Tex.gravel(1203, Color(0.055, 0.055, 0.06), Color(0.13, 0.13, 0.14), 5), 0.16, 0.0, 1.2),
		"rock": _surf(Color(0.065, 0.065, 0.07), 0.7, 0.0, 0.25),
		"grate": _tex_surf(Tex.ribbed(1204, Color(0.2, 0.2, 0.19), 28, Color(0.3, 0.16, 0.08), 0.3), 0.55, 0.6, 1.0),
		"steel": _surf(Color(0.17, 0.18, 0.19), 0.5, 0.75, 0.5),
		"rust": _surf(Color(0.27, 0.14, 0.07), 0.85, 0.35, 0.45),
		"crate": _tex_surf(Tex.ribbed(1205, Color(0.24, 0.26, 0.2), 6, Color(0.3, 0.17, 0.08), 0.25), 0.8, 0.3, 0.8),
		"dark": _surf(Color(0.025, 0.025, 0.03), 0.9, 0.0, 0.4),
		"grime": _surf(Color(0.07, 0.075, 0.07), 0.45, 0.0, 0.3),
		"hazard": _br_hazard(),
		"red": lamp.call(Color(1.0, 0.1, 0.05), 3.5),
		"white": lamp.call(Color(0.85, 0.92, 1.0), 2.6),
		"amber": lamp.call(Color(1.0, 0.62, 0.22), 2.8),
		"screen": Build.mat({albedo_color = Color(0.02, 0.03, 0.035), roughness = 0.15, metallic = 0.3,
			emission_enabled = true, emission = Color(0.1, 0.25, 0.22), emission_energy_multiplier = 0.2}),
	}

# Yellow and black, worn: the stripes on every edge you could go over.
func _br_hazard() -> StandardMaterial3D:
	var buf := PackedByteArray()
	buf.resize(64 * 64 * 3)
	for y in 64:
		for x in 64:
			var c := Color(0.6, 0.45, 0.06) if ((x + y) / 16) % 2 == 0 else Color(0.045, 0.045, 0.045)
			if _rng.randf() < 0.14:
				c = c.lerp(Color(0.26, 0.25, 0.23), 0.65)
			Tex._put(buf, (y * 64 + x) * 3, c)
	return Build.mat({
		albedo_texture = Tex._tex(buf, 64), roughness = 0.8, uv1_triplanar = true, uv1_world_triplanar = true,
		uv1_scale = Vector3(0.7, 0.7, 0.7), texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
	})

# A starless night over the stone, and the shaft's own dark under it: the moon
# is the one shadowed light, in at the breach and down the shaft as far as it
# goes; below that the emergency lamps. Haze through all of it.
func _br_env() -> void:
	var moon := DirectionalLight3D.new()
	Build.props(moon, {
		rotation = Vector3(deg_to_rad(-83.0), deg_to_rad(28.0), 0.0), light_color = Color(0.6, 0.66, 0.82),
		light_energy = 1.5, shadow_enabled = true, directional_shadow_max_distance = 120.0, light_angular_distance = 0.8,
		light_volumetric_fog_energy = 2.6,
	})
	add_child(moon)
	var sky_mat := ProceduralSkyMaterial.new()
	Build.props(sky_mat, {
		sky_top_color = Color(0.015, 0.017, 0.024), sky_horizon_color = Color(0.07, 0.065, 0.075),
		ground_bottom_color = Color(0.01, 0.01, 0.012), ground_horizon_color = Color(0.05, 0.048, 0.055),
		sun_angle_max = 1.0, sky_energy_multiplier = 0.6,
	})
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky, ambient_light_source = Environment.AMBIENT_SOURCE_COLOR,
		ambient_light_color = Color(0.3, 0.31, 0.36), ambient_light_energy = 1.1,
		reflected_light_source = Environment.REFLECTION_SOURCE_SKY, tonemap_mode = Environment.TONE_MAPPER_ACES,
		tonemap_exposure = 1.2, ssao_enabled = true, ssao_radius = 1.4, ssao_intensity = 1.3, glow_enabled = true,
		glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE, glow_intensity = 0.5, glow_bloom = 0.06,
		glow_hdr_threshold = 1.0, volumetric_fog_enabled = true, volumetric_fog_density = 0.013,
		volumetric_fog_albedo = Color(0.7, 0.72, 0.78), volumetric_fog_length = 64.0,
		volumetric_fog_ambient_inject = 0.12,
	})
	_add_env(env)

# A wall with openings cut through it: it stands on `face` (an x when `on_x`,
# else a z) and goes `th` from it in the direction `out` (1 or -1), from `lo`
# to `hi` along itself and `y0` to `y1` up; each opening is a Rect2 of (along,
# up). Laid in bands between the openings' sills and heads, each band in
# pieces between the openings in it.
func _br_wall(on_x: bool, face: float, out: float, th: float, lo: float, hi: float, y0: float, y1: float, holes: Array, mat: Material) -> void:
	var ys := [y0, y1]
	for h: Rect2 in holes:
		ys.append(clampf(h.position.y, y0, y1))
		ys.append(clampf(h.end.y, y0, y1))
	ys.sort()
	var f0 := minf(face, face + out * th)
	var f1 := maxf(face, face + out * th)
	for i in ys.size() - 1:
		var ya: float = ys[i]
		var yb: float = ys[i + 1]
		if yb - ya < 0.02:
			continue
		var cuts := []
		for h: Rect2 in holes:
			if h.position.y < yb - 0.01 and h.end.y > ya + 0.01:
				cuts.append(Vector2(h.position.x, h.end.x))
		cuts.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
		var a := lo
		for c: Vector2 in cuts:
			if c.x > a + 0.02:
				_br_slab(on_x, f0, f1, a, c.x, ya, yb, mat)
			a = maxf(a, c.y)
		if hi > a + 0.02:
			_br_slab(on_x, f0, f1, a, hi, ya, yb, mat)

func _br_slab(on_x: bool, f0: float, f1: float, a: float, b: float, ya: float, yb: float, mat: Material) -> void:
	if on_x:
		_aud_slab(f0, f1, a, b, ya, yb, mat)
	else:
		_aud_slab(a, b, f0, f1, ya, yb, mat)

# A beam of square section `th` from a to b.
func _br_beam(a: Vector3, b: Vector3, th: float, mat: Material, collide := false) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return
	var z := d / l
	var x := Vector3.UP.cross(z)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	_box_at(Vector3(th, th, l), Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5), mat, collide, false)

# A railing along a deck's edge from a to b (both on the deck): top rail, mid
# rail, posts and a striped toe board to see, a collider behind them.
func _br_rail(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.3:
		return
	var bs := Basis(Vector3.UP, atan2(d.x, d.z))
	var mid := (a + b) * 0.5
	var s: StandardMaterial3D = _br["steel"]
	_box_at(Vector3(0.06, 0.06, l), Transform3D(bs, mid + Vector3(0.0, 1.05, 0.0)), s, false, false)
	_box_at(Vector3(0.04, 0.04, l), Transform3D(bs, mid + Vector3(0.0, 0.55, 0.0)), s, false, false)
	_box_at(Vector3(0.03, 0.15, l), Transform3D(bs, mid + Vector3(0.0, 0.075, 0.0)), _br["hazard"], false, false)
	var n := maxi(1, ceili(l / 1.8))
	for i in n + 1:
		_box_at(Vector3(0.06, 1.08, 0.06), Transform3D(bs, a + d * (float(i) / float(n)) + Vector3(0.0, 0.54, 0.0)), s, false, false)
	_fk.collide_box(Vector3(0.1, 1.1, l), Transform3D(bs, mid + Vector3(0.0, 0.55, 0.0)))

# Rails along an edge at height y: along x at z = `fixed` (or along z at x =
# `fixed`) from lo to hi, left out over each span in `cuts`.
func _br_rails(along_x: bool, fixed: float, y: float, lo: float, hi: float, cuts: Array) -> void:
	var pt := func(v: float) -> Vector3: return Vector3(v, y, fixed) if along_x else Vector3(fixed, y, v)
	var spans := cuts.duplicate()
	spans.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
	var a := lo
	for c: Vector2 in spans:
		if c.x > a:
			_br_rail(pt.call(a), pt.call(c.x))
		a = maxf(a, c.y)
	if hi > a:
		_br_rail(pt.call(a), pt.call(hi))

# A deck sloping from foot (on the floor below) to top (the edge above), like
# _stair's slab without the treads; it runs on past the foot into the floor.
# Returns its basis.
func _br_slope(foot: Vector3, top: Vector3, width: float, mat: Material) -> Basis:
	var d := top - foot
	var b := Basis.from_euler(Vector3(-atan2(d.y, Vector2(d.x, d.z).length()), atan2(d.x, d.z), 0.0))
	_box_at(Vector3(width, 0.3, d.length() + 0.6), Transform3D(b, foot + d * 0.5 - d.normalized() * 0.3), mat, true)
	return b

# Colliders either side of a slope (a flight, a gantry) to the rail's height.
func _br_slope_sides(foot: Vector3, top: Vector3, half: float) -> void:
	var d := top - foot
	var yaw := atan2(d.x, d.z)
	var b := Basis.from_euler(Vector3(-atan2(d.y, Vector2(d.x, d.z).length()), yaw, 0.0))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	for sg: float in [-1.0, 1.0]:
		_fk.collide_box(Vector3(0.08, 1.1, d.length()), Transform3D(b, (foot + top) * 0.5 + side * sg * half + b.y * 0.7))

# The shaft: its floor, and its walls from under it up to the headhouse's,
# with what is cut through them (the rooms' landing doors east and south, the
# containment door; on the west the egress stair's hatches, slits and door).
func _br_shaft() -> void:
	var w := BR_W
	var t := BR_T
	var c: StandardMaterial3D = _br["concrete"]
	var y1 := BR_TOP - 0.6
	_aud_slab(-w - t, w + t, -w - t, w + t, -1.0, 0.0, _br["floor"])
	_aud_slab(-w - t, w + t, -w - t, -w, -1.0, y1, c)
	_br_wall(true, w, 1.0, t, -w, w, -1.0, y1, [Rect2(0.5, 48.0, 6.0, 4.2), Rect2(0.5, 24.0, 6.0, 4.2)], c)
	_br_wall(false, w, 1.0, t, -w - t, w + t, -1.0, y1,
		[Rect2(-4.5, 0.0, 9.0, 8.0), Rect2(-6.0, 36.0, 6.0, 4.2), Rect2(3.0, 12.0, 6.0, 4.2)], c)
	var west := [Rect2(BR_SS.x + 0.3, 0.0, 2.4, 3.6)]
	for p: Vector3 in _br_ports():
		west.append(Rect2(p.z - 0.45, p.y, 0.9, 2.0))
	for s: Vector2 in _br_slits():
		west.append(Rect2(s.x - 0.15, s.y, 0.3, 1.0))
	_br_wall(true, -w, -1.0, t, -w, w, -1.0, y1, west, c)
	# grime up the foot of the walls, and a striped band at each level
	for sx in [-1.0, 1.0]:
		_deco(Vector3(0.04, 1.6, w * 2.0), Vector3(sx * (w - 0.02), 0.8, 0.0), _br["grime"])
		_deco(Vector3(w * 2.0, 1.6, 0.04), Vector3(0.0, 0.8, sx * (w - 0.02)), _br["grime"])
	for k in range(1, 5):
		var y := BR_TOP - BR_STEP * float(k)
		_deco(Vector3(0.04, 0.3, w * 2.0), Vector3(w - 0.02, y + 4.8, 0.0), _br["hazard"])
		_deco(Vector3(w * 2.0, 0.3, 0.04), Vector3(0.0, y + 4.8, w - 0.02), _br["hazard"])
	# a cable tray up the east wall's corner and the south's, its cables hanging loose where it broke
	for p: Vector3 in [Vector3(w - 0.25, 0.0, -6.0), Vector3(-6.5, 0.0, w - 0.25)]:
		_deco(Vector3(0.3, BR_TOP, 0.3), Vector3(p.x, BR_TOP * 0.5, p.z), _br["steel"])
	for k in 5:
		var y := 8.0 + 11.0 * float(k)
		var at := Vector3(w - 0.3, y, -6.0 + 0.2 * float(k % 2))
		_br_beam(at, at + Vector3(-0.5, -3.5 - 1.5 * float(k % 3), 0.4), 0.05, _br["dark"])

# The egress stair's hatches into the shaft (each the middle of its sill, on
# the shaft's face): at its north landings onto the half levels' catwalks, at
# its south ones onto the levels' south-west corners.
func _br_ports() -> Array:
	var out := []
	for i in range(1, 10):
		out.append(Vector3(-BR_W, 6.0 * float(i), -7.0 if i % 2 == 1 else 10.0))
	return out

# ...and its slits, two by each flight that climbs beside the shaft (z, sill).
func _br_slits() -> Array:
	var out := []
	for i in range(0, 10, 2):
		for z: float in [4.0, -1.0]:
			out.append(Vector2(z, 6.0 * float(i) + (BR_SS.x - z) * 6.0 / (BR_SS.x - BR_SN.y) + 1.0))
	return out

# The service stair: a steel switchback bolted to the north wall. From each
# level's landing in the north-east corner (where its catwalks start) a flight
# comes down the inner lane to the half level's landing in the north-west, and
# the outer lane takes it on down to the next level's. A man on a flight is
# over a long drop: its sides are solid to the rail.
func _br_tower() -> void:
	var g: StandardMaterial3D = _br["grate"]
	var s: StandardMaterial3D = _br["steel"]
	for k in 5:
		var y := BR_TOP - BR_STEP * float(k)
		var h := y - BR_STEP * 0.5
		_aud_slab(BR_RUN, BR_W, -BR_W, BR_TOWER, y - 0.3, y, g)      # the level's landing
		_aud_slab(-BR_W, -BR_RUN, -BR_W, BR_TOWER, h - 0.3, h, g)    # the half level's
		for f: Array in [[Vector3(-BR_RUN, h, BR_LANES.x), Vector3(BR_RUN, y, BR_LANES.x)],
				[Vector3(BR_RUN, y - BR_STEP, BR_LANES.y), Vector3(-BR_RUN, h, BR_LANES.y)]]:
			_stair(f[0], f[1], 2.4, g, s)
			_br_slope_sides(f[0], f[1], 1.14)
		# rails on the landings' open edges (the catwalks, and a fallen gantry's head, go on from them)
		var cut := [Vector2(6.2, 9.0)] if k in BR_FALLEN else []
		_br_rails(true, BR_TOWER, y, BR_RUN, BR_W - BR_BAND if k > 0 else BR_W, cut)
		_br_rails(true, BR_TOWER, h, -BR_W + BR_BAND, -BR_RUN, [])
		if k == 0:
			_br_rails(false, BR_RUN, y, -9.3, BR_TOWER, [])     # (the top landing: nothing comes down to its outer lane)
		# brackets under both landings into the wall
		for x: float in [8.0, 11.0]:
			_br_beam(Vector3(x, y - 2.4, -BR_W), Vector3(x, y - 0.32, BR_TOWER + 0.2), 0.16, s)
			_br_beam(Vector3(-x, h - 2.4, -BR_W), Vector3(-x, h - 0.32, BR_TOWER + 0.2), 0.16, s)
	# (the last flight comes down onto the floor: nothing walks in under its low end)
	_stair_base(Vector3(BR_RUN, 0.0, BR_LANES.y), Vector3(-BR_RUN, BR_STEP * 0.5, BR_LANES.y), 2.4, _br["concrete"])
	# the frame: columns at its outer edge, the height of the shaft
	for x: float in [-BR_RUN, 0.0, BR_RUN]:
		_deco(Vector3(0.22, BR_TOP, 0.22), Vector3(x, BR_TOP * 0.5, BR_TOWER - 0.1), s)

# A level (B1 to B4: k 1..4): catwalks along the east wall from the service
# stair's landing and round the south to the south-west corner (open on its
# north edge: the half level is six metres under it), railed on the shaft side
# with the rail gone here and there, and what was left standing on it.
func _br_level(k: int) -> void:
	var y := BR_TOP - BR_STEP * float(k)
	var w := BR_W
	var inner := w - BR_BAND
	var g: StandardMaterial3D = _br["grate"]
	_aud_slab(inner, w, BR_TOWER, inner, y - 0.3, y, g)
	_aud_slab(-w, w, inner, w, y - 0.3, y, g)
	var south: Array = BR_SOUTH_GAPS[k].duplicate()
	if (k - 1) in BR_FALLEN:
		south.append(Vector2(6.2, 9.0))       # (the gantry from the level over it lies here)
	_br_rails(true, inner, y, -inner, inner, south)
	_br_rails(false, inner, y, BR_TOWER, inner, BR_EAST_GAPS[k])
	# brackets under it into the walls, and a channel along its edge
	var z := BR_TOWER + 1.0
	while z < inner:
		_br_beam(Vector3(w, y - 2.3, z), Vector3(inner + 0.15, y - 0.32, z), 0.14, _br["steel"])
		z += 4.0
	var x := -w + 1.0
	while x < w:
		_br_beam(Vector3(x, y - 2.3, w), Vector3(x, y - 0.32, inner + 0.15), 0.14, _br["steel"])
		x += 4.0
	_deco(Vector3(0.12, 0.34, inner - BR_TOWER), Vector3(inner + 0.06, y - 0.45, (inner + BR_TOWER) * 0.5), _br["steel"])
	_deco(Vector3(w * 2.0, 0.34, 0.12), Vector3(0.0, y - 0.45, inner + 0.06), _br["steel"])
	for p: Array in BR_LEVEL_PROPS[k]:
		_br_prop(p[0], Vector3(p[1].x, y, p[1].y), p[2])

# A half level (k 0..4, six metres under the level k, or under the headhouse):
# the catwalk along the west wall from the service stair's landing to the
# south-west corner (open on its east edge: the next level's south catwalk is
# six metres under it), its rail, its stair's hatch at its north end.
func _br_half(k: int) -> void:
	var h := BR_TOP - BR_STEP * float(k) - BR_STEP * 0.5
	var w := BR_W
	var inner := -w + BR_BAND
	_aud_slab(-w, inner, BR_TOWER, w, h - 0.3, h, _br["grate"])
	_br_rails(false, inner, h, BR_TOWER, w - BR_BAND, [Vector2(-1.5, 0.6)] if k % 2 == 0 else [Vector2(3.0, 5.0)])
	var z := BR_TOWER + 1.0
	while z < w:
		_br_beam(Vector3(-w, h - 2.3, z), Vector3(inner - 0.15, h - 0.32, z), 0.14, _br["steel"])
		z += 4.0
	_deco(Vector3(0.12, 0.34, w - BR_TOWER), Vector3(inner - 0.06, h - 0.45, (w + BR_TOWER) * 0.5), _br["steel"])
	for p: Array in BR_HALF_PROPS[k]:
		_br_prop(p[0], Vector3(p[1].x, h, p[1].y), p[2])

# Something left on a catwalk, standing at `at` (on the deck) turned `yaw`:
# "crate" a steel case (a metre deep along its x), "crates" two stacked, "drum" a cable drum on its side,
# "console" a control desk, its screen dead, "barrier" a steel shield to crouch
# behind, "climb" three cases stepped up one on another.
func _br_prop(kind: String, at: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var cr: StandardMaterial3D = _br["crate"]
	var s: StandardMaterial3D = _br["steel"]
	match kind:
		"crate", "crates":
			var n := 2 if kind == "crates" else 1
			for i in n:
				var o := Vector3(0.0, 1.2 * float(i), 0.0)
				var bi := b.rotated(Vector3.UP, 0.05 * float(i))
				_box_at(Vector3(1.0, 1.2, 1.4), Transform3D(bi, at + o + Vector3(0.0, 0.6, 0.0)), cr, true)
				_box_at(Vector3(1.04, 0.08, 1.44), Transform3D(bi, at + o + Vector3(0.0, 1.16, 0.0)), s, false, false)
				_box_at(Vector3(1.04, 0.08, 1.44), Transform3D(bi, at + o + Vector3(0.0, 0.04, 0.0)), s, false, false)
		"climb":
			for i in 3:
				var o := Vector3(0.0, 1.5 * float(i), 0.55 * float(i))
				_box_at(Vector3(1.0, 1.5, 1.3), Transform3D(b, at + b * o + Vector3(0.0, 0.75, 0.0)), cr, true)
				_box_at(Vector3(1.04, 0.08, 1.36), Transform3D(b, at + b * o + Vector3(0.0, 1.46, 0.0)), _br["hazard"], false, false)
		"drum":
			var xf := Transform3D(b * Basis(Vector3.BACK, PI * 0.5), at + Vector3(0.0, 0.7, 0.0))
			_cyl_at(0.7, 0.7, 0.9, xf, _br["rust"], true, 14)
			_cyl_at(0.36, 0.36, 0.94, xf, _br["dark"], false, 10, false)
		"console":
			_box_at(Vector3(1.8, 0.95, 0.8), Transform3D(b, at + Vector3(0.0, 0.475, 0.0)), s, true)
			var tilt := b * Basis(Vector3.RIGHT, -0.5)
			_box_at(Vector3(1.6, 0.6, 0.08), Transform3D(tilt, at + b * Vector3(0.0, 1.2, 0.22)), _br["screen"], false, false)
			_box_at(Vector3(1.7, 0.66, 0.06), Transform3D(tilt, at + b * Vector3(0.0, 1.2, 0.27)), s, false, false)
		"barrier":
			_box_at(Vector3(0.28, 1.15, 2.0), Transform3D(b, at + Vector3(0.0, 0.575, 0.0)), s, true)
			_box_at(Vector3(0.3, 0.2, 2.02), Transform3D(b, at + Vector3(0.0, 1.0, 0.0)), _br["hazard"], false, false)

# The room off a level through its landing doors: the observation room of a
# block of cells, two desks, and a cell behind it whose door was burst
# outward. B1's and B3's are behind the east wall, B2's and B4's the south.
func _br_room(k: int) -> void:
	var y := BR_TOP - BR_STEP * float(k)
	var east := k % 2 == 1
	var u0: float = -1.0 if east else (-8.0 if k == 2 else 1.0)
	var u1: float = u0 + (9.0 if east else 10.0)
	var cu := (u0 + u1) * 0.5
	var v0 := BR_W + BR_T
	var v1 := v0 + 7.0
	var t := BR_T
	var top := y + 4.6
	var c: StandardMaterial3D = _br["concrete"]
	var box := func(a0: float, a1: float, b0: float, b1: float, ya: float, yb: float, m: Material) -> void:
		if east:
			_aud_slab(b0, b1, a0, a1, ya, yb, m)
		else:
			_aud_slab(a0, a1, b0, b1, ya, yb, m)
	var at := func(u: float, v: float, up: float) -> Vector3:
		return Vector3(v, y + up, u) if east else Vector3(u, y + up, v)
	var face := -PI * 0.5 if east else PI          # (toward the shaft)
	box.call(u0 - t, u1 + t, BR_W, v1 + t, y - 1.0, y, _br["floor"])
	box.call(u0 - t, u1 + t, v0, v1 + t, top, top + 0.6, c)
	box.call(u0 - t, u0, v0, v1 + t, y, top, c)
	box.call(u1, u1 + t, v0, v1 + t, y, top, c)
	box.call(u0, cu - 1.0, v1, v1 + t, y, top, c)
	box.call(cu + 1.0, u1, v1, v1 + t, y, top, c)
	box.call(cu - 1.0, cu + 1.0, v1, v1 + t, y + 3.0, top, c)
	# the cell, low, its walls scored
	var cv := v1 + t
	box.call(cu - 2.5 - t, cu + 2.5 + t, cv, cv + 4.0 + t, y - 1.0, y, _br["floor"])
	box.call(cu - 2.5 - t, cu + 2.5 + t, cv, cv + 4.0 + t, y + 3.4, y + 4.0, c)
	box.call(cu - 2.5 - t, cu - 2.5, cv, cv + 4.0 + t, y, y + 3.4, c)
	box.call(cu + 2.5, cu + 2.5 + t, cv, cv + 4.0 + t, y, y + 3.4, c)
	box.call(cu - 2.5, cu + 2.5, cv + 4.0, cv + 4.0 + t, y, y + 3.4, c)
	# what held it: a frame on the back wall, its cuffs open, and the gouges round it
	var back: Vector3 = at.call(cu, cv + 3.85, 0.0)
	var along: Vector3 = (at.call(1.0, 0.0, 0.0) - at.call(0.0, 0.0, 0.0)).normalized()
	var s: StandardMaterial3D = _br["steel"]
	for sg: float in [-1.0, 1.0]:
		_br_beam(back + along * sg * 0.9, back + along * sg * 0.9 + Vector3(0.0, 3.2, 0.0), 0.14, s)
		_br_beam(back + along * sg * 0.35 + Vector3(0.0, 2.1, 0.0), back + along * sg * 1.2 + Vector3(0.0, 2.7, 0.0) - (at.call(0.0, 0.5, 0.0) - at.call(0.0, 0.0, 0.0)), 0.1, s)
		_br_beam(back + along * sg * 0.25 + Vector3(0.0, 0.5, 0.0), back + along * sg * 1.0 + Vector3(0.0, 0.2, 0.0) - (at.call(0.0, 0.6, 0.0) - at.call(0.0, 0.0, 0.0)), 0.1, s)
	for i in 5:
		var g0: Vector3 = at.call(cu - 2.4, cv + 0.6 + 0.7 * float(i), 1.0 + 0.3 * float(i % 2))
		_br_beam(g0, g0 + Vector3(0.0, 1.2, 0.0) + along * 0.02, 0.05, _br["dark"])
	# the door, burst out of its frame and lying in the room
	var door: Vector3 = at.call(cu + 0.4, v1 - 2.2, 0.05)
	_box_at(Vector3(2.0, 0.1, 3.0), Transform3D(Basis(Vector3.UP, face + 0.3) * Basis(Vector3.RIGHT, 0.06), door), s, false)
	# the desks, facing the shaft
	for du: float in [u0 + 2.2, u1 - 2.2]:
		_br_prop("console", at.call(du, v0 + 2.0, 0.0), face)

# The fallen gantries: maintenance bridges that spanned the shaft at a level
# (k in BR_FALLEN), torn off at their far end and come down onto the next
# level's south catwalk, lying from the level's stair landing as a ramp you can
# walk (and so can they). Railed: under them is the drop.
func _br_gantries() -> void:
	for k: int in BR_FALLEN:
		var y := BR_TOP - BR_STEP * float(k)
		var top := Vector3(7.6, y, BR_TOWER)
		var foot := Vector3(7.6, y - BR_STEP, BR_W - BR_BAND + 0.5)
		var b := _br_slope(foot, top, 2.8, _br["grate"])
		_br_slope_sides(foot, top, 1.35)
		var d := top - foot
		var side := b.x
		var s: StandardMaterial3D = _br["steel"]
		for sg: float in [-1.0, 1.0]:
			var o := side * sg * 1.42
			_br_beam(foot + o - b.y * 0.25, top + o - b.y * 0.25, 0.3, s)          # its girders
			_br_beam(foot + o + b.y * 1.2, top + o + b.y * 1.2, 0.06, s)          # its rails
			for i in 9:
				var p := foot + d * (float(i) / 8.0) + o
				_br_beam(p, p + b.y * 1.2, 0.06, s)
		# the torn end: its girders bent up off the catwalk, a rail twisted out
		_br_beam(foot + side * 1.42 - b.y * 0.25, foot + side * 1.9 + Vector3(0.0, 1.6, 0.9), 0.26, _br["rust"])
		_br_beam(foot - side * 1.42 + b.y * 1.2, foot - side * 2.3 + Vector3(0.0, 2.4, -0.4), 0.06, s)

# The shaft's floor: the elevator car where it came down, crumpled on the east
# side and pitched up on its own wreck (climb it, and from its top the catwalk
# over it is a jump away); the hoist's beam where it fell; and the containment
# door in the south wall, its leaves burst outward: one swung back, one flung
# clear across the floor.
func _br_bottom() -> void:
	var s: StandardMaterial3D = _br["steel"]
	var r: StandardMaterial3D = _br["rust"]
	var c: StandardMaterial3D = _br["concrete"]
	# the car: its floor pitched up from the north, its own wreck solid under it
	var foot := Vector3(5.8, 0.0, -5.0)
	var top := Vector3(5.8, 9.0, 8.0)
	_stair_base(foot, top, 5.6, r)
	var b := _br_slope(foot, top, 5.6, r)
	var d := top - foot
	for sg: float in [-1.0, 1.0]:
		var o := b.x * sg * 2.75
		var mid := (foot + top) * 0.5 + o + b.y * 0.55
		_box_at(Vector3(0.12, 1.1, d.length() * 0.9), Transform3D(b, mid), s, true)    # its sides, buckled low
		_br_beam(foot + o + b.y * 1.1, top + o + b.y * 2.8, 0.18, r)                  # its frame, torn up
	_br_beam(top + b.x * 2.75 + b.y * 2.8, top - b.x * 2.75 + b.y * 1.6, 0.22, r)     # the crosshead, bent over
	_box_at(Vector3(5.4, 1.6, 0.14), Transform3D(b * Basis(Vector3.RIGHT, 0.5), top + b.y * 0.9), s, false)   # its gate, folded down
	# the hoist's beam, down across the floor's west side
	_br_beam(Vector3(-11.0, 0.5, 6.5), Vector3(-7.6, 0.5, -1.0), 0.9, r, true)
	_br_beam(Vector3(-11.0, 0.5, 6.5), Vector3(-11.6, 2.8, 7.3), 0.7, r)
	# the containment door: hazard on its frame, one leaf swung right back, the other flung across the floor
	_deco(Vector3(1.1, 8.6, 0.4), Vector3(-5.05, 4.3, BR_W - 0.2), _br["hazard"])
	_deco(Vector3(1.1, 8.6, 0.4), Vector3(5.05, 4.3, BR_W - 0.2), _br["hazard"])
	_deco(Vector3(11.2, 0.7, 0.4), Vector3(0.0, 8.35, BR_W - 0.2), _br["hazard"])
	var hinge := Vector3(-4.5, 0.0, BR_W)
	var lb := Basis(Vector3.UP, deg_to_rad(100.0))
	_box_at(Vector3(4.5, 8.0, 0.7), Transform3D(lb, hinge + lb * Vector3(2.25, 4.0, 0.0)), s, true)
	_box_at(Vector3(3.6, 0.6, 0.76), Transform3D(lb, hinge + lb * Vector3(2.4, 3.0, 0.0)), _br["hazard"], false, false)
	_box_at(Vector3(4.5, 8.0, 0.7), Transform3D(Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.06), Vector3(-9.55, 0.45, -7.4)), s, true)
	# what came down the shaft after it: slabs off the headhouse's roof, rubble by the door
	_add_box3(Vector3(3.2, 0.6, 2.4), Vector3(10.4, 0.3, 10.4), Vector3(8.0, 25.0, -6.0), c)
	for i in 7:
		_add_box3(Vector3(_rng.randf_range(0.5, 1.2), _rng.randf_range(0.4, 0.9), _rng.randf_range(0.5, 1.1)),
			Vector3(_rng.randf_range(-3.5, 3.5), 0.3, _rng.randf_range(9.0, 11.4)),
			Vector3(_rng.randf_range(-20.0, 20.0), _rng.randf() * 90.0, _rng.randf_range(-20.0, 20.0)), c)
	_br_prop("crates", Vector3(-8.2, 0.0, 10.8), 0.2)
	_br_prop("barrier", Vector3(-1.0, 0.0, -4.4), PI * 0.5)

# The hall behind the containment door: twelve metres wide and ten high, ribbed;
# a decontamination arch inside the door; down both sides the cradles they were
# held in, their arms bent open; at the far end the inner door, a disc rolled
# aside, and past it a tunnel into the dark, fallen in.
func _br_hall() -> void:
	var c: StandardMaterial3D = _br["concrete"]
	var s: StandardMaterial3D = _br["steel"]
	var z0 := BR_W + BR_T
	var z1 := 36.0
	_aud_slab(-7.6, 7.6, z0, z1 + 1.6, -1.0, 0.0, _br["floor"])
	_aud_slab(-7.6, 7.6, z0, z1 + 1.6, 10.0, 11.0, c)
	_aud_slab(-7.6, -6.0, z0, z1 + 1.6, 0.0, 10.0, c)
	_aud_slab(6.0, 7.6, z0, z1 + 1.6, 0.0, 10.0, c)
	_br_wall(false, z1, 1.0, 1.6, -6.0, 6.0, 0.0, 10.0, [Rect2(-3.0, 0.0, 6.0, 6.0)], c)
	var z := z0 + 2.0
	while z < z1:
		for sx: float in [-1.0, 1.0]:
			_deco(Vector3(0.5, 10.0, 0.6), Vector3(sx * 5.75, 5.0, z), c)
		_deco(Vector3(12.0, 0.5, 0.6), Vector3(0.0, 9.75, z), c)
		z += 4.0
	# the arch: pipes round the way in, nozzles, the floor striped under it
	for sx: float in [-1.0, 1.0]:
		_br_beam(Vector3(sx * 5.4, 0.0, z0 + 1.6), Vector3(sx * 5.4, 7.0, z0 + 1.6), 0.18, s)
	_br_beam(Vector3(-5.4, 7.0, z0 + 1.6), Vector3(5.4, 7.0, z0 + 1.6), 0.18, s)
	_deco(Vector3(10.8, 0.02, 1.2), Vector3(0.0, 0.01, z0 + 1.6), _br["hazard"])
	# the cradles: a plinth each, four posts, the arms that closed on it bent out and open
	for cz: float in [z0 + 6.0, z0 + 12.0, z0 + 18.0]:
		for sx: float in [-1.0, 1.0]:
			var at := Vector3(sx * 4.2, 0.0, cz)
			_box_at(Vector3(2.6, 0.7, 3.2), Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.35, 0.0)), s, true)
			for px: float in [-1.1, 1.1]:
				for pz: float in [-1.4, 1.4]:
					_br_beam(at + Vector3(px, 0.7, pz), at + Vector3(px * 1.1, 3.6, pz), 0.12, s)
			for pz: float in [-0.8, 0.8]:
				_br_beam(at + Vector3(-1.1, 2.6, pz), at + Vector3(-1.9, 3.8, pz * 1.3), 0.1, _br["rust"])
				_br_beam(at + Vector3(1.1, 2.6, pz), at + Vector3(1.9, 3.9, pz * 1.3), 0.1, _br["rust"])
	# the inner door: its ring, the disc rolled aside, and the tunnel past it
	for sx: float in [-1.0, 1.0]:
		_deco(Vector3(0.5, 6.5, 0.3), Vector3(sx * 3.25, 3.25, z1 - 0.15), _br["hazard"])
	_deco(Vector3(7.0, 0.5, 0.3), Vector3(0.0, 6.25, z1 - 0.15), _br["hazard"])
	_cyl_at(3.3, 3.3, 0.9, Transform3D(Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(4.3, 3.3, z1 - 0.9)), s, true, 24)
	var tz := z1 + 1.6
	_aud_slab(-3.0, 3.0, tz, tz + 9.0, -1.0, 0.0, _br["dark"])
	_aud_slab(-4.6, 4.6, tz, tz + 9.0, 9.0, 10.0, _br["dark"])         # (high: the rubble at its end is climbed)
	_aud_slab(-4.6, -3.0, tz, tz + 9.0, 0.0, 9.0, _br["dark"])
	_aud_slab(3.0, 4.6, tz, tz + 9.0, 0.0, 9.0, _br["dark"])
	_aud_slab(-4.6, 4.6, tz + 9.0, tz + 10.6, 0.0, 10.0, _br["dark"])
	for i in 9:
		_add_box3(Vector3(_rng.randf_range(1.0, 2.2), _rng.randf_range(0.8, 1.8), _rng.randf_range(1.0, 2.0)),
			Vector3(_rng.randf_range(-2.4, 2.4), _rng.randf_range(0.3, 2.8), tz + 7.0 + _rng.randf_range(0.0, 2.0)),
			Vector3(_rng.randf_range(-25.0, 25.0), _rng.randf() * 90.0, _rng.randf_range(-25.0, 25.0)), c)

# The egress stair, behind the west wall: a concrete switchback from the floor
# to the top half level, a landing every six metres. In at its door on the
# floor; on the way up a hatch at every landing (_br_hatches) and slits in the
# wall beside the flights that climb along it.
func _br_egress() -> void:
	var c: StandardMaterial3D = _br["concrete"]
	var x0 := BR_SX.x
	var x1 := BR_SX.y
	var t := BR_T
	var zn := BR_SN.x
	var zs := BR_SS.y
	_aud_slab(x0 - t, x0, zn - t, zs + t, -1.0, 58.0, c)
	_aud_slab(x0 - t, x1, zn - t, zn, -1.0, 58.0, c)
	_aud_slab(x0 - t, x1, zs, zs + t, -1.0, 58.0, c)
	_aud_slab(x0, x1, zn, zs, -1.0, 0.0, c)
	_aud_slab(x0 - t, x1, zn - t, zs + t, 57.4, 58.0, c)
	_aud_slab(-16.75, -16.65, BR_SN.y, BR_SS.x, 0.0, 57.4, c)          # the core between its flights
	for i in 10:
		var y := 6.0 * float(i)
		var north := i % 2 == 1
		var zz: Vector2 = BR_SN if north else BR_SS
		if i > 0:
			_aud_slab(x0, x1, zz.x, zz.y, y - 0.3, y, c)
		if i == 9:
			continue
		if north:
			_stair(Vector3(-18.2, y, BR_SN.y), Vector3(-18.2, y + 6.0, BR_SS.x), 2.8, c, _br["steel"])
		else:
			_stair(Vector3(-15.2, y, BR_SS.x), Vector3(-15.2, y + 6.0, BR_SN.y), 2.8, c, _br["steel"])
	# (its first flight climbs off the floor: nothing walks in under it)
	_stair_base(Vector3(-15.2, 0.0, BR_SS.x), Vector3(-15.2, 6.0, BR_SN.y), 2.8, c)

# The headhouse: a squat concrete block over the shaft, its floor a ring round
# the shaft's mouth with the service stair's top landing in it, its roof torn
# open over the shaft from below. A steel stair up the outside of its north
# wall to the roof, the vehicle door on the south, a door east and west.
func _br_headhouse() -> void:
	var c: StandardMaterial3D = _br["concrete"]
	var s: StandardMaterial3D = _br["steel"]
	var y := BR_TOP
	var o := BR_HH
	var i := o - 1.0
	var top := y + BR_HH_H
	var w := BR_W
	_aud_slab(-o, o, -o, -w, y - 0.6, y, c)
	_aud_slab(-o, o, w, o, y - 0.6, y, c)
	_aud_slab(-o, -w, -w, w, y - 0.6, y, c)
	_aud_slab(w, o, -w, w, y - 0.6, y, c)
	_br_wall(false, -i, -1.0, 1.0, -o, o, y, top, [], c)
	_br_wall(false, i, 1.0, 1.0, -o, o, y, top, [Rect2(-4.0, y, 8.0, 6.0), Rect2(8.5, y + 5.6, 4.0, 1.4), Rect2(-12.5, y + 5.6, 4.0, 1.4)], c)
	_br_wall(true, i, 1.0, 1.0, -i, i, y, top, [Rect2(4.0, y, 1.8, 3.2), Rect2(-11.0, y + 5.6, 5.0, 1.4)], c)
	_br_wall(true, -i, -1.0, 1.0, -i, i, y, top, [Rect2(-6.0, y, 1.8, 3.2), Rect2(3.0, y + 5.6, 5.0, 1.4)], c)
	# the roof, round the breach, and its parapet (open where the stair comes up)
	var hr: Rect2 = BR_HOLE
	_aud_slab(-o, o, -o, hr.position.y, top, top + 0.8, c)
	_aud_slab(-o, o, hr.end.y, o, top, top + 0.8, c)
	_aud_slab(-o, hr.position.x, hr.position.y, hr.end.y, top, top + 0.8, c)
	_aud_slab(hr.end.x, o, hr.position.y, hr.end.y, top, top + 0.8, c)
	var rt := top + 0.8
	_aud_slab(-o, 6.0, -o, -o + 0.4, rt, rt + 1.0, c)
	_aud_slab(9.0, o, -o, -o + 0.4, rt, rt + 1.0, c)
	_aud_slab(-o, o, o - 0.4, o, rt, rt + 1.0, c)
	_aud_slab(-o, -o + 0.4, -o + 0.4, o - 0.4, rt, rt + 1.0, c)
	_aud_slab(o - 0.4, o, -o + 0.4, o - 0.4, rt, rt + 1.0, c)
	# the breach's edge: slabs hanging in from it on their bars, the bars bent up out of it
	for e: Array in [[Vector3(-2.0, top, hr.position.y), Vector3(0.0, 0.0, 1.0)], [Vector3(3.0, top, hr.end.y), Vector3(0.0, 0.0, -1.0)],
			[Vector3(hr.position.x, top, 2.0), Vector3(1.0, 0.0, 0.0)], [Vector3(hr.end.x, top, -1.0), Vector3(-1.0, 0.0, 0.0)]]:
		var at: Vector3 = e[0]
		var inward: Vector3 = e[1]
		var along := inward.cross(Vector3.UP)
		var hang := Basis(along, deg_to_rad(-62.0)) * Basis.looking_at(inward, Vector3.UP)
		_box_at(Vector3(4.0, 0.6, 2.6), Transform3D(hang, at + inward * 0.6 + Vector3(0.0, -1.0, 0.0)), c, false)
		for k in 6:
			var p := at + along * (float(k) - 2.5) * 0.9 + Vector3(0.0, 0.5, 0.0)
			_br_beam(p, p + inward * 0.8 + Vector3(0.0, 0.9 + 0.3 * float(k % 3), 0.0), 0.04, _br["rust"])
	# the stair up the north wall's outside, solid under it, its landing on the roof
	var sf := Vector3(-12.0, y, -o - 1.4)
	var st := Vector3(6.0, rt, -o - 1.4)
	_stair_base(sf, st, 2.4, c)
	_stair(sf, st, 2.4, c, s)
	_br_slope_sides(sf, st, 1.14)
	_aud_slab(6.0, 9.0, -o - 2.6, -o, rt - 0.3, rt, c)
	_br_rails(true, -o - 2.6, rt, 6.0, 9.0, [])
	_br_rails(false, 9.0, rt, -o - 2.6, -o, [])
	# the hoist's gantry: its east beam still across, a sheave hanging off it, the
	# cable run down the shaft and snapped; the west beam is on the shaft's floor
	_deco(Vector3(0.6, 1.0, o * 2.0), Vector3(9.5, top - 1.5, 0.0), s)
	_cyl_at(1.6, 1.6, 0.4, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(8.6, top - 3.2, -1.0)), _br["rust"], false, 20)
	for cz: Array in [[Vector3(4.6, 0.0, -4.6), 30.0], [Vector3(5.0, 0.0, -4.2), 9.0], [Vector3(-8.0, 0.0, 7.5), 44.0]]:
		var p: Vector3 = cz[0]
		_deco_cyl(0.05, top - 3.0 - float(cz[1]), Vector3(p.x, (top - 3.0 + float(cz[1])) * 0.5, p.z), _br["dark"])
	# inside: the hoist's desk, lockers, cases, a barrier by the door
	_br_prop("console", Vector3(14.0, y, -13.4), -PI * 0.5)
	_br_prop("crates", Vector3(-14.2, y, 9.0), 0.1)
	_br_prop("crate", Vector3(13.8, y, 10.0), -0.2)
	_br_prop("crate", Vector3(-13.0, y, -14.0), 0.0)
	_br_prop("barrier", Vector3(0.0, y, 14.3), PI * 0.5)
	for lz in 5:
		_box_at(Vector3(0.5, 2.0, 0.9), Transform3D(Basis.IDENTITY, Vector3(-i + 0.25, y + 1.0, 1.5 + 0.92 * float(lz))), s, true)
	# the rail round the shaft's mouth, torn away where it gave
	_br_rails(true, -w, y, -w, BR_RUN, [Vector2(-5.0, -2.0)])
	_br_rails(true, w, y, -w, w, [Vector2(-3.0, 1.0), Vector2(6.0, 8.0)])
	_br_rails(false, -w, y, -w, w, [Vector2(0.0, 3.5)])
	_br_rails(false, w, y, BR_TOWER, w, [Vector2(1.0, 4.0)])

# The surface: a plain of black stone, walled off unseen at BR_EDGE and running
# on into the dark; boulders on it, outcrops past the wall, and what the breach
# threw out of the headhouse lying round it.
func _br_surface() -> void:
	var st: Material = _br["stone"]
	var rk: StandardMaterial3D = _br["rock"]
	var o := BR_HH
	var e := BR_EDGE + 6.0
	var y := BR_TOP
	_aud_slab(-e, e, -e, -o, y - 1.0, y, st)
	_aud_slab(-e, e, o, e, y - 1.0, y, st)
	_aud_slab(-e, -o, -o, o, y - 1.0, y, st)
	_aud_slab(o, e, -o, o, y - 1.0, y, st)
	for far: Rect2 in [Rect2(-260.0, -260.0, 520.0, 260.0 - e), Rect2(-260.0, e, 520.0, 260.0 - e), Rect2(-260.0, -e, 260.0 - e, e * 2.0), Rect2(e, -e, 260.0 - e, e * 2.0)]:
		_aud_slab(far.position.x, far.end.x, far.position.y, far.end.y, y - 1.05, y - 0.05, st, false)   # (and on into the dark: only to be seen)
	# the yard: hemmed in by crags of the black stone (asked for 2026-11-29: "a
	# small backyard's size", to "force downward movement"; the plateau ran 55 m
	# out every way). Walled where the crags begin, unseen; the crags drawn just
	# outside it in two ragged rows, 7 to 15 m high.
	var yd := BR_YARD
	for b: Array in [[Vector3(yd.size.x + 4.0, 30.0, 2.0), Vector3(yd.get_center().x, y + 15.0, yd.position.y - 1.0)],
			[Vector3(yd.size.x + 4.0, 30.0, 2.0), Vector3(yd.get_center().x, y + 15.0, yd.end.y + 1.0)],
			[Vector3(2.0, 30.0, yd.size.y + 4.0), Vector3(yd.position.x - 1.0, y + 15.0, yd.get_center().y)],
			[Vector3(2.0, 30.0, yd.size.y + 4.0), Vector3(yd.end.x + 1.0, y + 15.0, yd.get_center().y)]]:
		_add_barrier(b[0], b[1])
	for row: Array in [[3.5, 6.5, 9.0, 4.5], [10.0, 9.0, 13.0, 6.0]]:
		var edge := yd.grow(float(row[0]))
		var per := 2.0 * (edge.size.x + edge.size.y)
		var d := 0.0
		while d < per:
			var q := Vector2.ZERO
			if d < edge.size.x:
				q = Vector2(edge.position.x + d, edge.position.y)
			elif d < edge.size.x + edge.size.y:
				q = Vector2(edge.end.x, edge.position.y + d - edge.size.x)
			elif d < 2.0 * edge.size.x + edge.size.y:
				q = Vector2(edge.end.x - (d - edge.size.x - edge.size.y), edge.end.y)
			else:
				q = Vector2(edge.position.x, edge.end.y - (d - 2.0 * edge.size.x - edge.size.y))
			_rock_cluster(Vector3(q.x, y - 0.4, q.y), _rng.randf_range(float(row[1]), float(row[2])), rk)
			d += float(row[3]) * _rng.randf_range(0.8, 1.2)
	for r: Vector2 in [Vector2(-22, 30), Vector2(18, 31), Vector2(-25, 4), Vector2(25, -2), Vector2(-24, -26), Vector2(22, -26),
			Vector2(-8, -24)]:
		var sz := _rng.randf_range(1.8, 3.4)
		_add_box3(Vector3(sz * 1.3, sz, sz * 1.1), Vector3(r.x, y + sz * 0.38, r.y),
			Vector3(_rng.randf_range(-10.0, 10.0), _rng.randf() * 90.0, _rng.randf_range(-10.0, 10.0)), rk)
		_rock_cluster(Vector3(r.x, y, r.y), sz, rk)
	for k in 30:
		var a := TAU * float(k) / 30.0 + _rng.randf_range(-0.08, 0.08)
		var dd := _rng.randf_range(68.0, 160.0)
		_rock_cluster(Vector3(cos(a) * dd, y - 0.6, sin(a) * dd), _rng.randf_range(4.0, 12.0), rk)
	# the roof's pieces, thrown out over the stone
	for k in 12:
		var a := _rng.randf() * TAU
		var dd := _rng.randf_range(20.0, 34.0)
		var p := Vector3(cos(a) * dd, y, sin(a) * dd)
		if p.distance_to(POD_ARRIVE[12][0]) < 9.0 or not BR_YARD.grow(-1.0).has_point(Vector2(p.x, p.z)) or POD_SITES[12].any(func(e: Array) -> bool: return (e[0] as Vector3).distance_to(p) < 8.0):
			continue
		var sz := _rng.randf_range(0.8, 2.2)
		_add_box3(Vector3(sz * 1.6, sz * 0.4, sz), p + Vector3(0.0, sz * 0.18, 0.0),
			Vector3(_rng.randf_range(-14.0, 14.0), _rng.randf() * 180.0, _rng.randf_range(-14.0, 14.0)), _br["concrete"])

# The egress stair's hatches: a steel leaf in each port, shut, flush with the
# shaft's face (from the shaft it is wall: _br_hatch_open is only ever called
# from the stair's side). Come up to one on the stair and it bangs open, out
# into the shaft, and stays open.
func _br_hatches() -> void:
	var s: StandardMaterial3D = _br["steel"]
	for p: Vector3 in _br_ports():
		var leaf := StaticBody3D.new()
		leaf.position = Vector3(-BR_W - 0.06, p.y, p.z - 0.45)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.1, 2.0, 0.9)
		cs.shape = bs
		cs.position = Vector3(0.0, 1.0, 0.45)
		leaf.add_child(cs)
		var mesh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		Build.props(bm, {size = Vector3(0.1, 2.0, 0.9), material = s})
		mesh.mesh = bm
		mesh.position = cs.position
		leaf.add_child(mesh)
		var bar := MeshInstance3D.new()
		var barm := BoxMesh.new()
		Build.props(barm, {size = Vector3(0.08, 0.08, 0.7), material = _br["hazard"]})
		bar.mesh = barm
		bar.position = Vector3(-0.09, 1.0, 0.45)       # (its push bar, on the stair's side)
		leaf.add_child(bar)
		add_child(leaf)
		var trig := Area3D.new()
		var ts := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 1.5
		ts.shape = sph
		trig.add_child(ts)
		trig.position = Vector3(-BR_W - BR_T - 1.0, p.y + 1.0, p.z)
		add_child(trig)
		trig.body_entered.connect(_br_hatch_open.bind(leaf, cs))

func _br_hatch_open(who: Node, leaf: StaticBody3D, shape: CollisionShape3D) -> void:
	if not who.is_in_group("player") or leaf.has_meta("open"):
		return
	leaf.set_meta("open", true)
	shape.set_deferred("disabled", true)
	var tw := leaf.create_tween()
	tw.tween_property(leaf, "rotation:y", deg_to_rad(100.0), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play_3d(self, leaf.global_position + Vector3(0.3, 1.0, 0.45), "at_bolt_close", 4.0, 0.5, 12.0)

# A lamp: its fitting (a box of `mat`) at `at`, its light reaching `reach`;
# `how` 0 steady, 1 a tube failing, 2 the emergency pulse.
func _br_lamp(at: Vector3, col: Color, reach: float, energy: float, mat: String, how := 0) -> void:
	_deco(Vector3(0.36, 0.16, 0.36), at, _br[mat])
	var l := _omni(at + Vector3(0.0, -0.3, 0.0), col, reach, energy)
	l.shadow_enabled = false
	if how > 0:
		_br_lamps.append([l, energy, _rng.randf() * 10.0, how])

# The light down the shaft: a red emergency lamp at each level and half level
# (pulsing, or failing), a work lamp at each of the service stair's landings,
# the rooms' and the hall's lamps, the egress stair's; and over the
# containment door its beacon, still turning.
func _br_lights() -> void:
	var red := Color(1.0, 0.16, 0.08)
	var work := Color(1.0, 0.86, 0.66)
	for k in range(1, 5):
		var y := BR_TOP - BR_STEP * float(k)
		_br_lamp(Vector3(BR_W - 0.3, y + 3.0, -2.5), red, 15.0, 2.6, "red", 2)
		_br_lamp(Vector3(-5.0, y + 3.0, BR_W - 0.3), red, 15.0, 2.6, "red", 2 if k % 2 == 0 else 1)
		_br_lamp(Vector3(9.0, y + 3.4, -BR_W + 0.3), work, 18.0, 2.6, "white", 1 if k == 3 else 0)
		var east := k % 2 == 1
		var room := Vector3(17.1, y + 4.3, 3.5) if east else Vector3(-3.0 if k == 2 else 6.0, y + 4.3, 17.1)
		_br_lamp(room, red, 9.0, 1.2, "red", 2)
		var cell := Vector3(24.2, y + 3.1, 3.5) if east else Vector3(-3.0 if k == 2 else 6.0, y + 3.1, 24.2)
		_br_lamp(cell, Color(0.8, 0.9, 1.0), 6.0, 0.9, "white", 1)
	for k in 5:
		var h := BR_TOP - BR_STEP * float(k) - BR_STEP * 0.5
		_br_lamp(Vector3(-BR_W + 0.3, h + 3.0, 3.0), red, 15.0, 2.4, "red", 2)
		_br_lamp(Vector3(-9.0, h + 3.4, -BR_W + 0.3), work, 18.0, 2.4, "white", 1 if k == 1 else 0)
	for i in 10:
		var z := (BR_SN.x + BR_SN.y) * 0.5 if i % 2 == 1 else (BR_SS.x + BR_SS.y) * 0.5
		_br_lamp(Vector3(BR_SX.x + 0.3, 6.0 * float(i) + 2.8, z), Color(1.0, 0.7, 0.4), 8.0, 0.7, "amber", 1 if i == 4 else 0)
	_br_lamp(Vector3(0.0, BR_TOP + BR_HH_H - 0.2, 13.5), work, 18.0, 2.2, "white", 1)
	_br_lamp(Vector3(0.0, BR_TOP + BR_HH_H - 0.2, -13.5), work, 18.0, 2.2, "white")
	_br_lamp(Vector3(-11.6, 4.0, -3.0), work, 18.0, 2.2, "white", 1)
	_br_lamp(Vector3(11.6, 6.0, -4.0), Color(0.8, 0.88, 1.0), 22.0, 2.6, "white")
	for hz: float in [18.0, 26.0, 33.0]:
		_br_lamp(Vector3(0.0, 9.7, hz), Color(0.85, 0.92, 1.0), 13.0, 1.3, "white", 1 if hz > 30.0 else 0)
	# a floodlight high on the east wall over each level, thrown down across the shaft to the half level
	for k in range(1, 5):
		var fy := BR_TOP - BR_STEP * float(k) + 5.4
		var at := Vector3(BR_W - 0.4, fy, 8.0)
		_deco(Vector3(0.5, 0.4, 0.7), at, _br["steel"])
		_deco(Vector3(0.06, 0.32, 0.6), at + Vector3(-0.27, 0.0, 0.0), _br["white"])
		if k == 2:
			continue                 # (B2's is out)
		var fl := SpotLight3D.new()
		Build.props(fl, {light_color = Color(0.85, 0.9, 1.0), light_energy = 6.0, spot_range = 30.0, spot_angle = 34.0,
			spot_attenuation = 0.8})
		add_child(fl)
		fl.look_at_from_position(at + Vector3(-0.4, 0.0, 0.0), Vector3(-8.0, fy - 14.0, 0.0))
	# the beacon over the door: a red lamp in a cage, two beams turning
	_deco_cyl(0.22, 0.4, Vector3(0.0, 9.3, BR_W - 0.5), _br["red"])
	_br_beacon = Node3D.new()
	_br_beacon.position = Vector3(0.0, 9.3, BR_W - 0.9)
	add_child(_br_beacon)
	for a: float in [0.0, PI]:
		var sp := SpotLight3D.new()
		Build.props(sp, {light_color = red, light_energy = 9.0, spot_range = 34.0, spot_angle = 20.0,
			rotation = Vector3(-0.12, a, 0.0)})
		_br_beacon.add_child(sp)

# The lamps that fail and pulse, and the beacon going round (main _process).
func _br_tick(delta: float) -> void:
	_br_t += delta
	for f: Array in _br_lamps:
		var l: OmniLight3D = f[0]
		if not is_instance_valid(l):
			continue
		var e: float = f[1]
		var ph: float = f[2]
		if int(f[3]) == 1:
			var on := fposmod(_br_t * 0.6 + ph, 4.0)
			l.light_energy = e * (0.06 if on < 0.09 or (on > 0.21 and on < 0.26) or (on > 2.6 and on < 2.64) else 1.0)
		else:
			l.light_energy = e * (0.5 + 0.5 * absf(sin(_br_t * 1.3 + ph)))
	if _br_beacon != null:
		_br_beacon.rotation.y = _br_t * 2.4

# A painted mark on a wall at `at`, facing `yaw` (0: toward +z).
func _br_label(text: String, at: Vector3, yaw: float, size: int, col: Color) -> void:
	var l := Label3D.new()
	Build.props(l, {
		text = text, font = Hud.display(2), font_size = size, pixel_size = 0.01, modulate = col,
		outline_size = 0, shaded = true, transform = Transform3D(Basis(Vector3.UP, yaw), at),
	})
	add_child(l)

# The paint: each level's name on the south wall over its catwalk and on the
# east by the stair, the half levels' on the west, CONTAINMENT over the door,
# the egress stair's landings and its hatches.
func _br_signs() -> void:
	var paint := Color(0.62, 0.6, 0.52)
	for k in range(1, 5):
		var y := BR_TOP - BR_STEP * float(k)
		_br_label("B%d" % k, Vector3(-8.6, y + 4.4, BR_W - 0.05), PI, 230, paint)
		_br_label("B%d" % k, Vector3(BR_W - 0.05, y + 3.3, -5.2), -PI * 0.5, 110, paint)
	for k in 5:
		var h := BR_TOP - BR_STEP * float(k) - BR_STEP * 0.5
		_br_label("%02d M" % int(BR_TOP - h), Vector3(-BR_W + 0.05, h + 3.4, 0.0), PI * 0.5, 90, paint)
	_br_label("CONTAINMENT", Vector3(0.0, 9.9, BR_W - 0.42), PI, 100, Color(0.7, 0.55, 0.14))
	_br_label("NO ENTRY", Vector3(0.0, BR_TOP + 3.2, -BR_HH + 1.02), 0.0, 70, Color(0.66, 0.12, 0.08))
	for i in range(1, 10):
		var y := 6.0 * float(i)
		var z := (BR_SN.x + BR_SN.y) * 0.5 if i % 2 == 1 else (BR_SS.x + BR_SS.y) * 0.5
		_br_label("%02d" % i, Vector3(BR_SX.x + 0.05, y + 2.0, z), PI * 0.5, 90, paint)
		var p: Vector3 = _br_ports()[i - 1]
		_br_label("EGRESS", Vector3(-BR_W - BR_T - 0.02, p.y + 2.35, p.z), -PI * 0.5, 34, Color(0.75, 0.6, 0.2))

func _spawn_breach_bots() -> void:
	if _boss_stage_setup(Vector3(0.0, BR_TOP + 30.0, 0.0)):
		return
	var top := BR_TOP + 1.0
	var roof := BR_TOP + BR_HH_H + 1.8
	# the surface: a few round the headhouse, posts on its roof, the guns out on the stone
	_pool("rifle", _clear_floor([Vector3(-21.0, top, 12.0), Vector3(21.0, top, 10.0), Vector3(-24.0, top, -18.0), Vector3(22.0, top, -20.0)]))
	_pool("runner", _clear_floor([Vector3(-18.0, top, 30.0), Vector3(17.0, top, 30.0)]))
	_pool("sentry", [Vector3(-14.5, roof, 14.5), Vector3(14.5, roof, 14.5), Vector3(-14.5, roof, -14.5)])
	_pool("sniper", [Vector3(14.5, roof, -14.0), Vector3(0.0, roof, 14.8)])
	_pool("artillery", _clear_floor([Vector3(-24.0, top, -24.0), Vector3(24.0, top, -23.0)]))
	# the headhouse's floor
	_pool("rifle", _clear_floor([Vector3(-14.0, top, 0.0), Vector3(14.0, top, -2.0), Vector3(-6.0, top, -14.0), Vector3(8.0, top, 14.0)]))
	_pool("signaller", _clear_floor([Vector3(-14.0, top, -10.0)]))
	# the levels, their rooms
	for k in range(1, 5):
		var y := BR_TOP - BR_STEP * float(k) + 1.0
		var east := k % 2 == 1
		var room := Vector3(17.0, y, 3.5) if east else Vector3(-3.0 if k == 2 else 6.0, y, 17.0)
		_pool("rifle", _clear_floor([Vector3(10.5, y, -1.0), Vector3(1.0, y, 10.5), Vector3(-10.5, y, 10.5), room]))
		_pool("runner", _clear_floor([Vector3(10.5, y, 6.0) if k % 2 == 0 else Vector3(8.0, y, 10.5)]))
		if k >= 2:
			_pool("brute", _clear_floor([Vector3(10.5, y, 10.5)]))
		if k == 3:
			_pool("signaller", _clear_floor([room + Vector3(0.0, 0.0, 2.5)]))
	# the half levels: a post at each stair landing, marksmen on two
	for k in 5:
		var h := BR_TOP - BR_STEP * float(k) - BR_STEP * 0.5 + 1.0
		_pool("rifle", _clear_floor([Vector3(-10.0, h, 3.5), Vector3(-10.5, h, -4.5)]))
		_pool("sentry", [Vector3(-9.0, h, -9.5)])
		if k == 1 or k == 3:
			_pool("sniper", [Vector3(-10.5, h, 10.5)])
	# the floor, the hall, the dark past it
	_pool("rifle", _clear_floor([Vector3(-1.0, 1.0, 9.0), Vector3(10.5, 1.0, 2.0), Vector3(-10.5, 1.0, -1.5),
		Vector3(1.5, 1.0, 19.0), Vector3(-1.5, 1.0, 30.0), Vector3(0.0, 1.0, 42.0)]))
	_pool("brute", _clear_floor([Vector3(-4.0, 1.0, -4.5), Vector3(0.0, 1.0, 24.0)]))
	_pool("warden", _clear_floor([Vector3(2.0, 1.0, 2.0), Vector3(0.0, 1.0, 34.0)]))
	_pool("runner", _clear_floor([Vector3(8.0, 1.0, 10.5)]))
	# drones down the open shaft, and one over the stone
	_pool("gargoyle", [Vector3(4.0, 52.0, 3.0), Vector3(-4.0, 40.0, 0.0), Vector3(3.0, 28.0, 4.0), Vector3(-3.0, 16.0, -1.0), Vector3(0.0, 75.0, 30.0)])
	# the field: open floor across all of it
	var field := [Vector3(-24.0, top, 20.0), Vector3(24.0, top, 16.0), Vector3(-24.0, top, -12.0), Vector3(24.0, top, -6.0),
		Vector3(-8.0, top, -24.0), Vector3(12.0, top, -24.0), Vector3(0.0, top, -14.0), Vector3(-14.0, top, 5.0), Vector3(14.0, top, 4.0),
		Vector3(-4.0, 1.0, 3.0), Vector3(1.0, 1.0, -2.0), Vector3(0.0, 1.0, 16.0), Vector3(0.0, 1.0, 31.0)]
	for k in range(1, 5):
		var y := BR_TOP - BR_STEP * float(k) + 1.0
		field.append_array([Vector3(10.5, y, 3.0), Vector3(3.5, y, 10.5), Vector3(-6.0, y, 10.5)])
	for k in 5:
		field.append(Vector3(-10.5, BR_TOP - BR_STEP * float(k) - BR_STEP * 0.5 + 1.0, 0.0))
	_pool("field", field)
	_muster()

func _start_music() -> void:
	var m := Node.new()
	m.set_script(load("res://scripts/music.gd"))
	# each destination gets its own score — unless a boss has claimed it
	m.set("track", _music_claim if _music_claim != NO_CLAIM else int(LEVEL_TRACK.get(_level, _level)))
	add_child(m)
	_music = m

# A boss with a theme of his own (the Bad Man) takes over the score. Bosses
# spawn before a map starts its music, so this usually just records the claim
# for _start_music to pick up; if the music is already playing, it is replaced.
func claim_music(track: int) -> void:
	_music_claim = track
	if _music != null and is_instance_valid(_music):
		_music.queue_free()
		_start_music()

# And when he dies, it stops: silence while the dark lifts.
func stop_music() -> void:
	if _music != null and is_instance_valid(_music):
		_music.queue_free()
	_music = null

# Music again after a silence (claim_music only swaps a track that is playing):
# THE RAIN's second phase starts its own after he has screamed.
func resume_music(track: int) -> void:
	_music_claim = track
	stop_music()
	_start_music()

func _spawn_player(pos: Vector3, yaw := 0.0) -> void:
	_used_spawns.append(pos)   # reserve it: a bot placed here would interpenetrate and be flung
	var player := CharacterBody3D.new()
	player.set_script(load("res://scripts/player.gd"))
	player.position = pos
	player.rotation.y = yaw
	# arriving by pod: it is down round you at the map's arrival site, dark, and
	# you stand where you stood in it in orbit
	var pod_in := _pod_arriving and _level in FIGHT_MAPS and POD_ARRIVE.has(_level)
	if pod_in:
		var ar: Array = POD_ARRIVE[_level]
		_pod_node = DropPod.new()
		_pod_node.main = self
		add_child(_pod_node)
		_pod_node.build()
		_pod_node.global_transform = Transform3D(Basis(Vector3.UP, float(ar[1])), ar[0])
		_pod_node.site = _pod_node.global_transform
		_pod_node.roofed = bool(ar[2])
		_used_spawns.append(ar[0])
	add_child(player)
	if pod_in or (_level == MAP_SHOP and _pod_node != null):
		_pod_node.place_player(player, _pod_carry)
		if pod_in:
			_pod_node.quiet_landing = _first_landing   # (the run's first touchdown: no thud as the game begins)
			_pod_node.arrive()
	if _level != MAP_SHOP:
		_first_landing = false
	_pod_arriving = false
	_pod_carry = {}

# Held from touchdown until a beat after the hatch opens, so you can step out
# before anyone opens up on you.
static func hold_enemies(ms: int) -> void:
	_hold_until = Time.get_ticks_msec() + ms

static func enemies_held() -> bool:
	return Time.get_ticks_msec() < _hold_until

func _build_hud() -> void:
	Fx.prime(self)                # every level builds its HUD once the player stands in it
	var layer := CanvasLayer.new()
	add_child(layer)
	# cinematic vignette (dark corners)
	var vg := Gradient.new()
	vg.set_offset(0, 0.45)
	vg.set_color(0, Color(0.0, 0.0, 0.0, 0.0))
	vg.set_offset(1, 1.0)
	vg.set_color(1, Color(0.0, 0.0, 0.0, 0.55))
	var vtex := GradientTexture2D.new()
	Build.props(vtex, {
		gradient = vg, fill = GradientTexture2D.FILL_RADIAL, fill_from = Vector2(0.5, 0.5),
		fill_to = Vector2(0.5, 0.0), width = 256, height = 256,
	})
	var vig := TextureRect.new()
	vig.texture = vtex
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	# under every HUD layer (the player's and the weapons' are built before this
	# one and would otherwise be dimmed by it in the corners where they sit)
	var vig_layer := CanvasLayer.new()
	vig_layer.layer = -1
	add_child(vig_layer)
	vig_layer.add_child(vig)
	# hitmarker (four diagonal ticks, hidden until a hit lands)
	_hitmarker = Control.new()
	Build.props(_hitmarker, {
		mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_left = 0.5, anchor_top = 0.5, anchor_right = 0.5,
		anchor_bottom = 0.5, modulate = Color(1.0, 1.0, 1.0, 0.0),
	})
	layer.add_child(_hitmarker)
	for d in [Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1)]:
		var r := ColorRect.new()
		Build.props(r, {
			color = Color(1.0, 1.0, 1.0, 0.95), mouse_filter = Control.MOUSE_FILTER_IGNORE,
			size = Vector2(2.0, 8.0), pivot_offset = Vector2(1.0, 4.0), rotation = deg_to_rad(45.0 * d.x * d.y),
			position = Vector2(d.x * 9.0 - 1.0, d.y * 9.0 - 4.0),
		})
		_hitmarker.add_child(r)
	var cross := Control.new()
	Build.props(cross, {
		mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_left = 0.5, anchor_top = 0.5, anchor_right = 0.5,
		anchor_bottom = 0.5,
	})
	cross.add_to_group("crosshair")
	layer.add_child(cross)
	var col := Color(0.93, 0.95, 1.0, 0.9)
	_tick(cross, col, -12.0, -1.0, 7.0, 2.0)
	_tick(cross, col, 5.0, -1.0, 7.0, 2.0)
	_tick(cross, col, -1.0, -12.0, 2.0, 7.0)
	_tick(cross, col, -1.0, 5.0, 2.0, 7.0)
	_tick(cross, Hud.AMBER, -1.5, -1.5, 3.0, 3.0)   # amber focal dot
	# the controls, at the start of a run's first wave only (asked for 2026-11-29:
	# every map had them): two lines, top left, each key picked out in amber;
	# then they fade (a cheat-sheet, not chrome)
	if _stage == 0 and _level in FIGHT_MAPS:
		var hint := RichTextLabel.new()
		Build.props(hint, {
			mouse_filter = Control.MOUSE_FILTER_IGNORE, bbcode_enabled = true, fit_content = true,
			scroll_active = false, autowrap_mode = TextServer.AUTOWRAP_OFF, position = Vector2(34.0, 22.0),
			size = Vector2(600.0, 44.0),
		})
		hint.add_theme_font_override("normal_font", Hud.caption(1))
		hint.add_theme_font_override("bold_font", Hud.display(1))
		hint.add_theme_font_size_override("normal_font_size", 12)
		hint.add_theme_font_size_override("bold_font_size", 13)
		hint.add_theme_color_override("default_color", Color(0.86, 0.89, 0.94, 0.85))
		hint.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
		hint.add_theme_constant_override("shadow_offset_y", 1)
		hint.add_theme_constant_override("shadow_outline_size", 4)
		var keys := func(pairs: Array) -> String:
			var out := PackedStringArray()
			for p: Array in pairs:
				out.append("[b][color=#ffa947]%s[/color][/b] %s" % [p[0], p[1]])
			return "    ".join(out)
		hint.text = keys.call([["WASD", "move"], ["SHIFT", "sprint"], ["SPACE", "jump ×2"], ["C", "crouch"], ["SHIFT+C", "slide"], ["V", "melee"]]) \
			+ "\n" + keys.call([["LMB", "fire"], ["RMB", "aim"], ["R", "reload"], ["1–7 / Q", "weapons"], ["F", "medkit"], ["G", "C4 (hold: detonate)"]])
		layer.add_child(hint)
		var ht := hint.create_tween()
		ht.tween_interval(9.0)
		ht.tween_property(hint, "modulate:a", 0.0, 2.0)
	# the count, top centre: how many are left, between two hairlines
	var top := VBoxContainer.new()
	Build.props(top, {
		mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_left = 0.5, anchor_right = 0.5, offset_left = -200.0,
		offset_right = 200.0, offset_top = 16.0,
	})
	top.add_theme_constant_override("separation", -6)
	layer.add_child(top)
	_enemy_caption = Hud.label("HOSTILES", 14, Hud.DIM, Hud.caption(5))
	_enemy_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_enemy_caption)
	var crow := HBoxContainer.new()
	crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_theme_constant_override("separation", 16)
	top.add_child(crow)
	for side in 2:
		var r := Hud.rule(64.0)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		crow.add_child(r)
		if side == 0:
			_enemy_label = Hud.label("", 40, Hud.INK, Hud.display(1))
			crow.add_child(_enemy_label)
	_update_enemy_label()
	# the stage, top right, and the ground it's being fought on
	var sbox := VBoxContainer.new()
	Build.props(sbox, {
		mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_left = 1.0, anchor_right = 1.0, offset_left = -420.0,
		offset_right = -34.0, offset_top = 16.0,
	})
	sbox.add_theme_constant_override("separation", -6)
	layer.add_child(sbox)
	var sc := Hud.label("WAVE", 14, Hud.DIM, Hud.caption(5))
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sbox.add_child(sc)
	_score_label = Hud.label("", 40, Hud.INK, Hud.display(1))
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sbox.add_child(_score_label)
	_map_label = Hud.label(str(MAP_NAMES.get(_level, "")), 14, Hud.DIM, Hud.caption(4))
	_map_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sbox.add_child(_map_label)
	_update_run_labels()
	# hunt pointer: an amber chevron orbiting the crosshair that points at the
	# nearest survivor once the garrison is nearly wiped
	_pointer = Polygon2D.new()
	Build.props(_pointer, {
		polygon = PackedVector2Array([Vector2(0, -15), Vector2(10, 6), Vector2(0, 1), Vector2(-10, 6)]),
		color = Color(1.0, 0.66, 0.28, 0.92), visible = false,
	})
	layer.add_child(_pointer)
	_pointer_dist = Hud.label("", 15, Hud.AMBER, Hud.display(2))
	_pointer_dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pointer_dist.visible = false
	layer.add_child(_pointer_dist)

func _update_run_labels() -> void:
	if _score_label != null:
		_score_label.text = "%02d" % [_stage + 1]
	if _shop_notes != null:
		var notes := PackedStringArray()
		if _story:
			notes.append("GUNS %d / %d" % [guns_carried(), GUN_SLOTS])
			notes.append("PERKS %d / %d" % [perks_held(), PERK_SLOTS])
		var next := _stage if _intro_shop else _stage + 1
		if _dbg_boss == "auto" and (next + 1) % boss_every() == 0:
			notes.append("A BOSS WAITS BELOW")
		_shop_notes.text = "   ·   ".join(notes)


# A crosshair stroke, on a dark keyline a pixel wider so it holds on any ground.
func _tick(parent: Control, col: Color, x: float, y: float, w: float, h: float) -> void:
	for k in 2:
		var e := 1.0 if k == 0 else 0.0
		var r := ColorRect.new()
		Build.props(r, {
			color = Color(0.0, 0.0, 0.0, 0.5 * col.a) if k == 0 else col,
			mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_left = 0.5, anchor_top = 0.5, anchor_right = 0.5,
			anchor_bottom = 0.5, offset_left = x - e, offset_top = y - e, offset_right = x + w + e,
			offset_bottom = y + h + e,
		})
		parent.add_child(r)
