extends RefCounted
# Procedural SFX: short waveforms synthesized once into AudioStreamWAV resources
# (cached by name), then played fire-and-forget as 2D (the player's own gun) or
# positional 3D (enemies / world impacts) one-shots that free themselves.
const Build = preload("res://scripts/build.gd")
const ViewSound = preload("res://scripts/view_sound.gd")
const WorldSound = preload("res://scripts/world_sound.gd")
const BossSound = preload("res://scripts/boss_sound.gd")
const ActTwoSound = preload("res://scripts/act_two_sound.gd")
const BenSound = preload("res://scripts/ben_sound.gd")

const RATE := 44100

static var _cache: Dictionary = {}
static var _close: Dictionary = {}
static var _lock := Mutex.new()                  # one synthesis at a time: the warmer and the game share the cache and _rng
static var _rng := RandomNumberGenerator.new()   # private, so synthesizing off-thread never races the game's global randf
static var _warm_task := -1
static var _warm_stop := false

# Synthesizing a sound takes anything from a few milliseconds to most of a
# second (the surf), and each used to be made the first time it was heard: the
# first scream, blast or radio call of a run stalled the frame it played in. So
# the game makes every sound once on a worker as it boots, the fight's own
# first and the level ambiences last; anything asked for sooner is made on the
# spot, as before.
const WARM := [
	"gore", "scream", "shriek", "explosion", "en_rifle", "sg_shot", "drone_rotor", "drone_crash",
	"drone_fail", "drone_shot", "drone_lock", "drone_hit", "er_jets", "er_lock", "er_launch", "er_missile", "er_pop", "en_clatter", "radio0", "radio1", "radio2", "toll", "despair",
	"shoot", "shoot_pistol", "shoot_lmg", "pistol_shot", "dry_fire", "mag_out", "mag_in", "slide_release",
	"brass", "draw", "sg_open", "sg_eject", "sg_hull", "sg_shell", "sg_close", "smg_shot",
	"smg_mag_out", "smg_mag_in", "smg_charge", "smg_bolt", "ar_shot", "ar_mag_out", "ar_mag_in", "ar_bolt", "at_shot", "sniper_shot", "at_bolt_open", "at_load", "at_bolt_close", "at_bolt_lock",
	"lmg_shot", "lmg_cover_open", "lmg_cover_close", "lmg_box_off", "lmg_box_on", "lmg_belt", "lmg_charge", "gl_shot",
	"gl_index", "gl_open", "gl_eject", "gl_load", "gl_close", "gl_case", "flesh", "gib",
	"step_iron", "step_pack", "step_rush", "step_scrim", "step_wet", "step_drag",
	"whistle", "en_step", "en_fall", "impact", "impact2", "impact3", "hit", "reload", "pickup", "pickup_ammo", "pickup_med", "kill", "heal", "sniper_bolt", "c4_plant", "c4_clacker", "swing", "so_jump", "so_land", "so_dash", "melee_hit",
	"shotgun", "marker", "aegis", "step", "pc_step0", "pc_step1", "pc_step2", "pc_step3", "pc_land", "pc_wet", "launch", "laugh", "heartbeat", "pod_door", "pod_rumble", "pod_hiss",
	"pod_fall", "pod_impact", "pod_launch", "rain", "surf",
	"swamp", "wyn_step", "wyn_whoosh", "wyn_clang", "wyn_slam", "wyn_roar", "wyn_stim", "wyn_quake",
	"wyn_charge", "wyn_braam", "fortress_drone", "fortress_horn", "fortress_beam", "mangler_groan", "mangler_screech", "mangler_step", "mangler_death",
	"shield_ping", "shield_bash", "nade_pin", "nade_bounce", "nade_tick",
	"rain_up", "rain_dart", "rain_twitch", "rain_solid", "rain_tell_slam", "rain_slam", "rain_tell_spear", "rain_spear",
	"rain_tell_barrage", "rain_shell", "rain_tell_summon", "rain_summon", "rain_tell_bolts", "rain_bolt", "rain_fall", "rain_scream",
	"rain_hail_form", "rain_hail", "rain_death", "blade_out", "blade_hum", "stab", "end_swell", "sunder", "wind", "snow", "thunder",
	"em_horn", "em_shot", "em_breech", "em_ram", "em_far", "rt_snap", "rt_groan", "rt_short", "torch", "bm_tag", "shell_open", "mine_land", "mine_tick", "mine_click", "cradle", "clock_tick", "glass_rain",
	"host_hum", "host_shriek", "host_burst", "host_death", "host_whip", "host_hiss", "host_spine", "host_squelch",
	"host_cut", "host_burrow", "host_erupt", "host_spit", "host_step", "host_crouch", "host_wings",
	# Dedicated hits and casts. See BossSound.CUES for the mix.
	"bm_fold", "bm_rake", "bm_hook", "bm_crush", "bm_parry", "wyn_draw", "wyn_edge",
	"wyn_cut", "wyn_floor", "wyn_split", "wyn_plunge", "wyn_tear", "fortress_guns",
	"fortress_turret", "fortress_incoming", "fortress_shell", "fortress_rack", "fortress_missile", "fortress_draw",
	"fortress_ignite", "fortress_vent", "host_pounce", "host_splash", "host_bite", "queen_tension",
	"queen_sweep", "queen_drop", "queen_slam", "queen_pulse", "rain_lance", "rain_break",
	"rain_cast", "rain_shard", "rain_sheet",
	# His TYPHOON stage, and the hospital coming down
	"rain_stagger", "rain_cry", "rain_point", "rain_lift", "rain_hurl", "rain_wreck", "rain_flood", "rain_draw",
	"rain_claw", "rain_grab", "rain_fling", "hos_crack", "hos_glass", "hos_fall", "hos_thud",
	"hos_rewind", "hos_open", "hos_wrath", "hos_shot", "hos_burst", "hos_recall", "hos_knit", "hos_topple", "hos_slam",
	"sky_creak", "sky_shut", "sky_crack", "sky_fall", "sky_land", "air_out", "air_in",
	# ACT II's: act_two_sound.gd
	"drown_hover", "drown_drop", "sword_swing", "sword_hit", "sword_crit", "rem_in", "rem_loop", "rem_out", "rem_full", "rem_him",
]

static func prewarm(tree: SceneTree) -> void:
	if _warm_task >= 0:
		return
	_rng.randomize()
	# quitting mid-warm: the scripting layer is torn down right after the tree,
	# and a worker still inside GDScript then crashes, so the tree waits for it
	var guard := Node.new()
	guard.tree_exiting.connect(_warm_halt)
	tree.root.add_child.call_deferred(guard)
	_warm_task = WorkerThreadPool.add_task(_warm_all, false, "sfx prewarm")

# Whether prewarm has made every sound (true if it never ran): the title's
# LOADING card waits for it (main.gd `_warm_up`).
static var _warmed := false
static func warmed() -> bool:
	if _warmed or _warm_task < 0:
		return true
	_warmed = WorkerThreadPool.is_task_completed(_warm_task)
	return _warmed

static func _warm_all() -> void:
	for n: String in WARM + WorldSound.names():
		if _warm_stop:
			return
		_stream(n)

# Sounds most runs never ask for, made on a worker once one does (BEN's:
# main.gd be_ben).
static var _more: Array[int] = []
static func warm_more(names: Array) -> void:
	_more.append(WorkerThreadPool.add_task(func() -> void:
		for n: String in names:
			if _warm_stop:
				return
			_stream(n), false, "sfx warm more"))

static func _warm_halt() -> void:
	_warm_stop = true
	WorkerThreadPool.wait_for_task_completion(_warm_task)
	for t in _more:
		WorkerThreadPool.wait_for_task_completion(t)
	_more.clear()

# A boss's blow, played at the level it was made at however close it lands.
static func _is_blow(name: String) -> bool:
	return BossSound.CUES.has(name) or name in BenSound.BLOWS

static func _room_bus(scene: Node, name: String) -> StringName:
	if name.begins_with("env_") or name.begins_with("step_") or name == "en_step" or _is_blow(name):
		return scene.get_meta(&"environment_bus", &"Master")
	return &"Master"

# A reload picked up part way through after a map load (gun.gd resume_reload): what
# of it was heard on the last map is not heard again.
static var hush := false

static func play_2d(node: Node, name: String, vol := 0.0, pitch := 1.0) -> void:
	if hush:
		return
	var scene := node.get_tree().current_scene
	if scene == null:
		return
	var p := AudioStreamPlayer.new()
	Build.props(p, {stream = _stream(name, node.is_in_group("weapon")), volume_db = vol, pitch_scale = pitch, bus = _room_bus(scene, name)})
	scene.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

# `reach` is the distance at which it plays at its own volume (unit_size): six
# metres for most, more for a sound meant to carry across a map.
# What the world is heard through while REMEMBRANCE has it (remembrance.gd): a
# bus of its own, and pitched down with its time. Yours (play_2d) are as they are.
static var world_bus := &""
static var world_pitch := 1.0

static func play_3d(node: Node, pos: Vector3, name: String, vol := 0.0, pitch := 1.0, reach := 6.0) -> void:
	var scene := node.get_tree().current_scene
	if scene == null:
		return
	var p := AudioStreamPlayer3D.new()
	# Keep each close hit at its authored level, including in a volley.
	if _is_blow(name):
		p.max_db = minf(0.0, vol)
	Build.props(p, {
		bus = _room_bus(scene, name) if world_bus == &"" else world_bus,
		stream = _stream(name), volume_db = vol, pitch_scale = pitch * world_pitch, unit_size = reach, max_distance = maxf(140.0, reach * 12.0),
	})
	scene.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

static func _stream(name: String, held := false) -> AudioStreamWAV:
	_lock.lock()
	if not _cache.has(name):
		_cache[name] = _synth(name)
		if ViewSound.FOLEY.has(name):
			_close[name] = ViewSound.close(name, _cache[name])
	var s: AudioStreamWAV = _close[name] if held and _close.has(name) else _cache[name]
	_lock.unlock()
	return s

static func _synth(name: String) -> AudioStreamWAV:
	if name.begins_with("env_"):
		return WorldSound.make(name)
	if BossSound.CUES.has(name):
		return BossSound.make(name)
	if ActTwoSound.CUES.has(name):
		return ActTwoSound.make(name)
	if BenSound.CUES.has(name):
		return BenSound.make(name)
	var s: AudioStreamWAV
	match name:
		"shoot": s = _make_shoot()
		"shoot_pistol": s = _make_shoot_pistol()
		"shoot_lmg": s = _make_shoot_lmg()
		"pistol_shot": s = _make_pistol_shot()
		"dry_fire": s = _make_dry_fire()
		"mag_out": s = _make_mag_out()
		"mag_in": s = _make_mag_in()
		"slide_release": s = _make_slide_release()
		"brass": s = _make_brass()
		"draw": s = _make_draw()
		"sg_shot": s = _make_sg_shot()
		"sg_open": s = _make_sg_open()
		"sg_eject": s = _make_sg_eject()
		"sg_hull": s = _make_sg_hull()
		"sg_shell": s = _make_sg_shell()
		"sg_close": s = _make_sg_close()
		"smg_shot": s = _make_smg_shot()
		"smg_mag_out": s = _make_smg_mag_out()
		"smg_mag_in": s = _make_smg_mag_in()
		"smg_charge": s = _make_smg_charge()
		"smg_bolt": s = _make_smg_bolt()
		"ar_shot": s = _make_ar_shot()
		"ar_mag_out": s = _make_ar_mag_out()
		"ar_mag_in": s = _make_ar_mag_in()
		"ar_bolt": s = _make_ar_bolt()
		"at_shot": s = _make_at_shot()
		"sniper_shot": s = _make_sniper_shot()
		"at_bolt_open": s = _make_at_bolt_open()
		"at_load": s = _make_at_load()
		"at_bolt_close": s = _make_at_bolt_close()
		"at_bolt_lock": s = _make_at_bolt_lock()
		"lmg_shot": s = _make_lmg_shot()
		"lmg_cover_open": s = _make_lmg_cover_open()
		"lmg_cover_close": s = _make_lmg_cover_close()
		"lmg_box_off": s = _make_lmg_box_off()
		"lmg_box_on": s = _make_lmg_box_on()
		"lmg_belt": s = _make_lmg_belt()
		"lmg_charge": s = _make_lmg_charge()
		"gl_shot": s = _make_gl_shot()
		"gl_index": s = _make_gl_index()
		"gl_open": s = _make_gl_open()
		"gl_eject": s = _make_gl_eject()
		"gl_load": s = _make_gl_load()
		"gl_close": s = _make_gl_close()
		"gl_case": s = _make_gl_case()
		"flesh": s = _make_flesh()
		"gib": s = _make_gib()
		"whistle": s = _make_whistle()
		"despair": s = _make_despair()
		"swamp": s = _make_swamp()
		"surf": s = _make_surf()
		"rain": s = _make_rain()
		"wind": s = _make_wind()
		"snow": s = _make_snow()
		"thunder": s = _make_thunder()
		"host_hum": s = _make_host_hum()
		"host_shriek": s = _make_host_shriek()
		"host_burst": s = _make_host_burst()
		"host_death": s = _make_host_death()
		"host_hiss": s = _make_host_hiss()
		"host_spine": s = _make_host_spine()
		"host_squelch": s = _make_host_squelch()
		"host_cut": s = _make_host_cut()
		"host_burrow": s = _make_host_burrow()
		"host_step": s = _make_host_step()
		"host_crouch": s = _make_host_crouch()
		"host_wings": s = _make_host_wings()
		"drone_shot": s = _make_drone_shot()
		"drone_lock": s = _make_drone_lock()
		"drone_rotor": s = _make_drone_rotor()
		"drone_hit": s = _make_drone_hit()
		"drone_fail": s = _make_drone_fail()
		"er_jets": s = _make_er_jets()
		"er_lock": s = _make_er_lock()
		"er_launch": s = _make_er_launch()
		"er_missile": s = _make_er_missile()
		"er_pop": s = _make_er_pop()
		"rt_snap": s = _make_rt_snap()
		"rt_groan": s = _make_rt_groan()
		"em_horn": s = _make_em_horn()
		"em_shot": s = _make_em_shot()
		"em_breech": s = _make_em_breech()
		"em_ram": s = _make_em_ram()
		"em_far": s = _make_em_far()
		"rt_short": s = _make_rt_short()
		"torch": s = _make_torch()
		"bm_tag": s = _make_bm_tag()
		"shell_open": s = _make_shell_open()
		"drone_crash": s = _make_drone_crash()
		"en_rifle": s = _make_en_rifle()
		"en_step": s = _make_en_step()
		"step_iron", "step_pack", "step_rush", "step_scrim", "step_wet", "step_drag":
			s = _make_en_step(name.trim_prefix("step_"))
		"en_fall": s = _make_en_fall()
		"en_clatter": s = _make_en_clatter()
		"impact": s = _make_impact()
		"hit": s = _make_hit()
		"reload": s = _make_reload()
		"pickup": s = _make_pickup()
		"pickup_ammo": s = _make_pickup_ammo()
		"heal": s = _make_heal()
		"c4_plant": s = _make_c4_plant()
		"mine_land": s = _make_mine_land()
		"mine_tick": s = _make_mine_tick()
		"mine_click": s = _make_mine_click()
		"cradle": s = _make_cradle()
		"clock_tick": s = _make_clock_tick()
		"glass_rain": s = _make_glass_rain()
		"c4_clacker": s = _make_c4_clacker()
		"sniper_bolt": s = _make_sniper_bolt()
		"pickup_med": s = _make_pickup_med()
		"kill": s = _make_kill()
		"swing": s = _make_swing()
		"so_jump": s = _make_so_jump()
		"so_land": s = _make_so_land()
		"so_dash": s = _make_so_dash()
		"melee_hit": s = _make_melee_hit()
		"shotgun": s = _make_shotgun()
		"marker": s = _make_marker()
		"aegis": s = _make_aegis()
		"step": s = _make_step()
		"pc_step0": s = _make_pc_step(0)
		"pc_step1": s = _make_pc_step(1)
		"pc_step2": s = _make_pc_step(2)
		"pc_step3": s = _make_pc_step(3)
		"pc_land": s = _make_pc_land()
		"pc_wet": s = _make_pc_wet()
		"launch": s = _make_launch()
		"explosion": s = _make_explosion()
		"gore": s = _make_gore()
		"shriek": s = _make_shriek()
		"scream": s = _make_scream()
		"laugh": s = _make_laugh()
		"toll": s = _make_toll()
		"radio0", "radio1", "radio2": s = _make_radio(int(name.right(1)))
		"heartbeat": s = _make_heartbeat()
		"pod_fall": s = _make_pod_fall()
		"pod_impact": s = _make_pod_impact()
		"pod_door": s = _make_pod_door()
		"pod_launch": s = _make_pod_launch()
		"pod_rumble": s = _make_pod_rumble()
		"pod_hiss": s = _make_pod_hiss()
		"wyn_step": s = _make_wyn_step()
		"wyn_whoosh": s = _make_wyn_whoosh()
		"wyn_clang": s = _make_wyn_clang()
		"wyn_slam": s = _make_wyn_slam()
		"wyn_roar": s = _make_wyn_roar()
		"wyn_stim": s = _make_wyn_stim()
		"wyn_quake": s = _make_wyn_quake()
		"wyn_charge": s = _make_wyn_charge()
		"wyn_braam": s = _make_wyn_braam()
		"fortress_drone": s = _make_fortress_drone()
		"fortress_horn": s = _make_fortress_horn()
		"mangler_groan": s = _make_mangler_groan()
		"mangler_screech": s = _make_mangler_screech()
		"mangler_step": s = _make_mangler_step()
		"mangler_death": s = _make_mangler_death()
		"shield_ping": s = _make_shield_ping()
		"shield_bash": s = _make_shield_bash()
		"nade_pin": s = _make_nade_pin()
		"nade_bounce": s = _make_nade_bounce()
		"nade_tick": s = _make_nade_tick()
		"rain_up": s = _make_rain_up()
		"rain_dart": s = _make_rain_dart()
		"rain_twitch": s = _make_rain_twitch()
		"rain_solid": s = _make_rain_solid()
		"rain_tell_slam": s = _make_rain_tell_slam()
		"rain_tell_spear": s = _make_rain_tell_spear()
		"rain_spear": s = _make_rain_spear()
		"rain_tell_barrage": s = _make_rain_tell_barrage()
		"rain_shell": s = _make_rain_shell()
		"rain_tell_summon": s = _make_rain_tell_summon()
		"rain_summon": s = _make_rain_summon()
		"rain_tell_bolts": s = _make_rain_tell_bolts()
		"rain_fall": s = _make_rain_fall()
		"blade_out": s = _make_blade_out()
		"blade_hum": s = _make_blade_hum()
		"stab": s = _make_stab()
		"sunder": s = _make_sunder()
		"end_swell": s = _make_end_swell()
		"rain_scream": s = _make_rain_scream()
		"rain_hail_form": s = _make_rain_hail_form()
		"rain_hail": s = _make_rain_hail()
		"rain_death": s = _make_rain_death()
		"rain_stagger": s = _make_rain_stagger()
		"rain_cry": s = _make_rain_cry()
		_: s = _make_impact()
	if LEVEL.has(name):
		s = _level(s, float(LEVEL[name]))
	return s

# How loud the handling and feedback sounds are made (2026-11-17, asked for:
# "many of the new sound effects are insanely quiet"). Built of struck
# resonators scaled to their own peaks, a ring's body is 15 to 20 dB under its
# peak, and they sat 20 to 30 dB under the shots and footsteps. Each named here
# has the RMS of its loudest 100 ms raised to its figure (dB under full scale;
# footsteps are about -17, a hit -12), its peaks held under full scale by a soft
# limit. Never made quieter. tools/probes/sfxlevels.gd measures them.
const LEVEL := {
	# the guns' handling: magazines, bolts, shells, belts
	"mag_out": -15.0, "mag_in": -15.0, "slide_release": -15.0, "ar_mag_out": -15.0, "ar_mag_in": -15.0,
	"ar_bolt": -15.0, "smg_mag_out": -15.0, "smg_mag_in": -15.0, "smg_charge": -15.0, "smg_bolt": -15.0,
	"sg_open": -15.0, "sg_eject": -15.0, "sg_hull": -15.0, "sg_shell": -15.0, "gl_index": -15.0,
	"gl_open": -15.0, "gl_eject": -15.0, "gl_load": -15.0, "gl_case": -15.0, "gl_close": -15.0,
	"lmg_cover_open": -15.0, "lmg_cover_close": -15.0, "lmg_box_off": -15.0, "lmg_box_on": -15.0,
	"lmg_belt": -15.0, "lmg_charge": -15.0, "reload": -15.0, "nade_pin": -15.0,
	"at_load": -15.0, "at_bolt_lock": -15.0, "at_bolt_open": -13.0, "at_bolt_close": -13.0,
	"c4_plant": -14.0, "c4_clacker": -13.0, "mine_land": -14.0, "mine_tick": -18.0, "mine_click": -12.0, "cradle": -14.0, "clock_tick": -17.0, "glass_rain": -16.0, "torch": -17.0, "bm_tag": -15.0, "shell_open": -10.0, "dry_fire": -18.0, "brass": -17.0, "draw": -17.0,
	# what tells you something: a pickup, a hit, a heal, a warning
	"pickup_ammo": -13.0, "pickup_med": -13.0, "pickup": -13.0, "heal": -14.0, "marker": -16.0,
	"aegis": -15.0, "heartbeat": -15.0, "nade_tick": -16.0, "sniper_bolt": -13.0, "sunder": -14.0,
	"so_jump": -15.0, "so_land": -14.0, "so_dash": -15.0, "melee_hit": -9.0,
	"er_lock": -15.0, "er_pop": -11.0, "em_breech": -11.0, "em_ram": -14.0,
}

# The RMS of a buffer's loudest 100 ms, in dB under full scale.
static func _loud_db(buf: PackedFloat32Array) -> float:
	var win := mini(int(RATE * 0.1), buf.size())
	var acc := 0.0
	var best := 0.0
	for i in buf.size():
		acc += buf[i] * buf[i]
		if i >= win:
			acc -= buf[i - win] * buf[i - win]
		best = maxf(best, acc)
	return 20.0 * log(maxf(sqrt(best / float(maxi(win, 1))), 0.00001)) / log(10.0)

# `s` raised to `target_db` (see LEVEL): a gain and a soft knee from 0.7 that
# holds the peaks under full scale; the knee takes some loudness back, so the
# gain is found again from what came out, three times (at most +30 dB).
static func _level(s: AudioStreamWAV, target_db: float) -> AudioStreamWAV:
	var data := s.data
	var n := data.size() / 2
	var src := PackedFloat32Array()
	src.resize(n)
	for i in n:
		src[i] = float(data.decode_s16(i * 2)) / 32767.0
	var g := pow(10.0, (target_db - _loud_db(src)) / 20.0)
	if g <= 1.0:
		return s
	var out := PackedFloat32Array()
	out.resize(n)
	for k in 3:
		g = minf(g, 31.6)
		for i in n:
			var v := src[i] * g
			var av := absf(v)
			out[i] = v if av < 0.7 else signf(v) * (0.7 + 0.29 * tanh((av - 0.7) / 0.29))
		var short := target_db - _loud_db(out)
		if absf(short) < 0.5:
			break
		g *= pow(10.0, short / 20.0)
	return _wav(out)

static func _wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	Build.props(s, {format = AudioStreamWAV.FORMAT_16_BITS, mix_rate = RATE, stereo = false})
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		var iv := int(clampf(buf[i], -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, iv)
	s.data = bytes
	return s

# The gunshot family. Every report has the same anatomy at a different weight:
# the instant (a full-band snap with a high crack on top), a pressure kick
# that drops through the hundreds of Hz in a few milliseconds, a barking mid
# body, a sub thump you feel more than hear, a first reflection slapping back
# off the nearest wall, and a room tail that closes down to rumble. Then a hard
# soft-clip, which is where the loudness lives.
#   sub   [hz, amp, decay]      kick  [f0, f1, decay]      body  [lowpass, decay]
#   tail  [amp, decay]          crack amp of the high snap  slap  first-reflection time
static func _make_gun(secs: float, sub: Array, kick: Array, crack: float, body: Array, tail: Array, slap: float, drive: float) -> AudioStreamWAV:
	var n := int(RATE * secs)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var hp := 0.0
	var room := 0.0
	var ph := 0.0
	var sub_hz: float = sub[0]
	var sub_amp: float = sub[1]
	var sub_dec: float = sub[2]
	var k0: float = kick[0]
	var k1: float = kick[1]
	var k_dec: float = kick[2]
	var b_cut: float = body[0]
	var b_dec: float = body[1]
	var t_amp: float = tail[0]
	var t_dec: float = tail[1]
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		var snap := noise * exp(-t * 520.0)
		hp += 0.55 * (noise - hp)
		var crk := (noise - hp) * exp(-t * 240.0) * crack          # high-passed: the crack
		var kf := lerpf(k0, k1, clampf(t / 0.03, 0.0, 1.0))
		ph += TAU * kf / RATE
		var kk := sin(ph) * exp(-t * k_dec)
		lp += b_cut * (noise - lp)
		var bark := lp * exp(-t * b_dec)
		var thump := sin(TAU * sub_hz * t) * exp(-t * sub_dec) * sub_amp
		var cut := lerpf(0.22, 0.03, clampf(t / secs, 0.0, 1.0))
		room += cut * (noise - room)
		var tl := room * exp(-t * t_dec) * t_amp * minf(t / 0.012, 1.0)
		var s := snap * 0.6 + crk + kk * 0.95 + bark * 0.62 + thump + tl
		var st := t - slap
		if st >= 0.0:
			s += (lp * 0.6 + sin(TAU * 900.0 * st) * 0.2) * exp(-st * 90.0) * 0.32
		buf[i] = tanh(s * drive) * 0.95
	return _wav(buf)

static func _make_shoot() -> AudioStreamWAV:          # assault rifle: the reference crack
	return _make_gun(0.34, [58.0, 0.7, 20.0], [380.0, 95.0, 36.0], 0.7, [0.4, 42.0], [0.5, 9.0], 0.055, 1.9)

static func _make_shoot_pistol() -> AudioStreamWAV:   # a sharp pop, little sub
	return _make_gun(0.26, [70.0, 0.45, 26.0], [520.0, 140.0, 48.0], 0.95, [0.5, 55.0], [0.35, 12.0], 0.04, 2.0)

static func _make_shoot_lmg() -> AudioStreamWAV:      # heavy: more body and sub
	return _make_gun(0.42, [50.0, 0.9, 16.0], [300.0, 70.0, 30.0], 0.6, [0.35, 34.0], [0.6, 7.0], 0.06, 2.1)

# Bullet hitting a hard surface: a sharp strike, a pair of inharmonic metallic
# ring partials, a stone knock underneath, and tiny debris ticks skittering off.
# A round striking stone: a hard crack, the dull thump of the face taking it,
# a puff of grit, and chips of it pattering down after. Noise throughout, no
# pure tones (a clean two-tone ring read as a coin dropped on the floor). Each
# name it is made under ("impact", "impact2", ...) rolls its own grit and its
# own chips, so a burst of fire striking a wall never repeats one sound.
static func _make_impact() -> AudioStreamWAV:
	var n := int(RATE * 0.24)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var r := 0.93                                    # the grit: a broad noisy band, not a ring
	var c1 := 2.0 * r * cos(TAU * _rng.randf_range(1100.0, 2000.0) / RATE)
	var y1 := 0.0
	var y2 := 0.0
	var hp := 0.0
	var lo := 0.0
	var chip := 0.0
	var ph := 0.0
	var f_body := _rng.randf_range(140.0, 220.0)
	var chips := []                                  # [when, how hard, how bright]
	for k in _rng.randi_range(5, 9):
		chips.append([_rng.randf_range(0.02, 0.17), _rng.randf_range(0.15, 0.5), _rng.randf_range(0.3, 0.8)])
	var peak := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		hp += 0.5 * (x - hp)
		var s := (x - hp) * exp(-t * 500.0)                                   # the crack
		ph += TAU * f_body * (1.0 + 0.8 * exp(-t * 60.0)) / RATE
		lo += 0.15 * (x - lo)
		s += (sin(ph) * 0.5 + lo * 1.6) * exp(-t * 45.0) * 0.8               # the face thumping
		var y := x * (1.0 - r) * 2.5 + c1 * y1 - r * r * y2
		y2 = y1
		y1 = y
		s += y * exp(-t * 28.0) * 0.9                                         # the puff of grit
		for ch in chips:                                                      # chips pattering down
			var lt := t - float(ch[0])
			if lt >= 0.0 and lt < 0.012:
				chip += float(ch[2]) * (x - chip)
				s += chip * exp(-lt * 600.0) * float(ch[1])
		buf[i] = s
		peak = maxf(peak, absf(s))
	var g := 0.85 / maxf(peak, 0.01)
	for i in n:
		buf[i] *= g * minf(float(n - i) / (RATE * 0.02), 1.0)
	return _wav(buf)

# Bullet hitting flesh: a wet, meaty pop — a soft crack, a deep pitch-dropping
# thud, and a low-passed squelch that wobbles as it fades.
static func _make_hit() -> AudioStreamWAV:
	var n := int(RATE * 0.16)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp2 += 0.5 * (noise - lp2)
		var crack := lp2 * exp(-t * 120.0) * 0.5
		var tf := lerpf(150.0, 82.0, clampf(t / 0.05, 0.0, 1.0))
		ph += TAU * tf / RATE
		var thud := sin(ph) * exp(-t * 26.0)
		lp += 0.09 * (noise - lp)
		var squelch := lp * (1.0 + sin(TAU * 23.0 * t) * 0.5) * exp(-t * 18.0)
		var sub := sin(TAU * 46.0 * t) * exp(-t * 20.0)
		buf[i] = clampf(crack + thud * 0.7 + squelch * 0.9 + sub * 0.5, -1.0, 1.0) * 0.9
	return _wav(buf)

# Reload: a full mechanical sequence over ~1.9s — mag release, the mag scraping
# free, a heavy seat with a latch bounce, then the charging handle dragging back
# against its spring and the bolt slamming home.
static func _make_reload() -> AudioStreamWAV:
	var n := int(RATE * 1.9)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		buf[i] = 0.0
	_click(buf, int(0.05 * RATE), 1500.0, 0.75)
	_scrape(buf, int(0.16 * RATE), 0.34, 0.3)
	_click(buf, int(0.90 * RATE), 700.0, 1.0)
	_click(buf, int(0.945 * RATE), 1050.0, 0.35)
	_click(buf, int(1.55 * RATE), 1250.0, 0.7)
	_scrape(buf, int(1.58 * RATE), 0.12, 0.28)
	_click(buf, int(1.70 * RATE), 620.0, 1.0)
	return _wav(buf)

# Shotgun: a concussive snap into a pitch-dropping boom, a blast roar whose
# filter closes down to rumble, and deep sub weight underneath it all.
static func _make_shotgun() -> AudioStreamWAV:
	var n := int(RATE * 0.55)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		var snap := noise * exp(-t * 260.0)
		var bf := lerpf(150.0, 46.0, clampf(t / 0.09, 0.0, 1.0))
		ph += TAU * bf / RATE
		var boom := sin(ph) * exp(-t * 9.0)
		var cut := lerpf(0.5, 0.05, clampf(t / 0.4, 0.0, 1.0))
		lp += cut * (noise - lp)
		var roar := lp * exp(-t * 7.5)
		var sub := sin(TAU * 38.0 * t) * exp(-t * 5.5)
		var s := snap * 0.5 + boom * 0.95 + roar * 0.85 + sub * 0.7 + (noise - lp) * exp(-t * 200.0) * 0.6
		buf[i] = tanh(s * 2.1) * 0.95
	return _wav(buf)

# Explosion: a detonation snap, a pressure boom that drops through the floor, a
# roaring blast wave whose filter closes down to rumble, debris crackling off,
# and a late slapback thud like the report bouncing off distant walls.
static func _make_explosion() -> AudioStreamWAV:
	var n := int(RATE * 1.0)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var crackles := []
	for k in 9:
		crackles.append(_rng.randf_range(0.12, 0.62))
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		var snap := noise * exp(-t * 240.0)
		var bf := lerpf(115.0, 36.0, clampf(t / 0.16, 0.0, 1.0))
		ph += TAU * bf / RATE
		var boom := sin(ph) * exp(-t * 6.0)
		var cut := lerpf(0.4, 0.035, clampf(t / 0.55, 0.0, 1.0))
		lp += cut * (noise - lp)
		var roar := lp * exp(-t * 3.4)
		var sub := sin(TAU * 33.0 * t) * exp(-t * 3.8)
		var s := snap * 0.5 + boom * 0.95 + roar * 0.9 + sub * 0.75
		for k in crackles.size():
			var lt: float = t - crackles[k]
			if lt >= 0.0:
				s += lp * exp(-lt * 160.0) * 0.5
		var st := t - 0.21
		if st >= 0.0:
			s += sin(TAU * 44.0 * st) * exp(-st * 9.0) * 0.35
		buf[i] = tanh(s * 1.7) * 0.95
	return _wav(buf)

# Player death: a wet, meaty gore hit — a sharp bone crack over a heavy flesh
# thud, trailing into a slow squelch and a second wet burst.
static func _make_gore() -> AudioStreamWAV:
	var n := int(RATE * 0.5)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp2 += 0.55 * (noise - lp2)                 # sharp bone crack
		var crack := lp2 * exp(-t * 55.0) * 0.7
		var thud := sin(TAU * 66.0 * t) * exp(-t * 11.0)   # heavy flesh thud
		var sub := sin(TAU * 40.0 * t) * exp(-t * 6.0)
		lp += 0.08 * (noise - lp)                   # wet low-passed squelch
		var squelch := lp * exp(-t * 7.0)
		var burst := 0.0
		if t > 0.14:
			burst = lp * exp(-(t - 0.14) * 15.0) * 0.5   # second wet burst
		buf[i] = clampf(crack + thud * 0.75 + sub * 0.6 + squelch * 0.8 + burst, -1.0, 1.0) * 0.95
	return _wav(buf)

# A wrong, dissonant shriek: two detuned falling tones with hard vibrato over
# rushing noise. The Bad Man's charge cry.
static func _make_shriek() -> AudioStreamWAV:
	var n := int(RATE * 0.65)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var fall := lerpf(1.0, 0.32, clampf(t / 0.5, 0.0, 1.0))
		var vib := 1.0 + sin(TAU * 13.0 * t) * 0.06
		var f1 := 1750.0 * fall * vib
		var f2 := 1840.0 * fall * vib          # detuned: beats against f1
		var env := sin(clampf(t / 0.65, 0.0, 1.0) * PI)
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += 0.3 * (noise - lp)
		buf[i] = clampf((sin(TAU * f1 * t) * 0.4 + sin(TAU * f2 * t) * 0.35 + lp * 0.35) * env, -1.0, 1.0) * 0.85
	return _wav(buf)

# The Bad Man's scream: his full charge, the one you learn to dread. Four
# throats a hair out of tune, sawtooth-rich, snapping up to pitch in 60 ms and
# wobbling like a voice rather than an oscillator, pushed through two vowel
# formants and clipped. What makes it alarming rather than just loud is the
# roughness: an 82 Hz amplitude flutter, the band human screams occupy and
# almost nothing else in a soundscape does. Under it, a sub-bass slam so the
# moment he moves is felt as well as heard.
static func _make_scream() -> AudioStreamWAV:
	var dur := 1.4
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ratios := [1.0, 1.012, 0.989, 1.497]     # three throats, and a shriek a fifth above them
	var gains := [0.9, 0.8, 0.8, 0.35]
	var ph := [0.0, 0.31, 0.62, 0.17]
	var jit := 0.0
	var lo1 := 0.0
	var bd1 := 0.0
	var lo2 := 0.0
	var bd2 := 0.0
	var hp := 0.0
	var sub_ph := 0.0
	var fa := 2.0 * sin(PI * 1150.0 / RATE)       # formant 1: the open "AA"
	var fb := 2.0 * sin(PI * 3100.0 / RATE)       # formant 2: the "EE" edge a scream leans into
	var peak := 0.0
	for i in n:
		var t := float(i) / RATE
		# pitch: snaps up, holds with a throat's wobble, then cracks and falls away
		var rise := smoothstep(0.0, 0.06, t)
		var fall := smoothstep(0.95, 1.4, t)
		jit = lerpf(jit, _rng.randf_range(-1.0, 1.0), 0.004)
		var f0 := lerpf(380.0, 920.0, rise) * (1.0 - fall * 0.5)
		f0 *= 1.0 + jit * 0.05 + sin(TAU * 6.5 * t) * 0.025
		var v := 0.0
		for k in 4:
			var p: float = float(ph[k]) + f0 * float(ratios[k]) / RATE
			p -= floorf(p)
			ph[k] = p
			v += (2.0 * p - 1.0) * float(gains[k])
		# two resonant bandpasses (Chamberlin state-variable filters)
		lo1 += fa * bd1
		bd1 += fa * (v - lo1 - 0.22 * bd1)
		lo2 += fb * bd2
		bd2 += fb * (v - lo2 - 0.18 * bd2)
		var voice := bd1 * 0.9 + bd2 * 0.7 + v * 0.15
		# rasp: a thin band of noise riding the top
		var noise := _rng.randf_range(-1.0, 1.0)
		hp += 0.5 * (noise - hp)
		voice += (noise - hp) * 0.9
		# roughness: the flutter that makes it a scream and not a whistle
		voice *= 1.0 - 0.6 * (0.5 + 0.5 * sin(TAU * 82.0 * t))
		var env := smoothstep(0.0, 0.015, t) * (1.0 - smoothstep(1.05, 1.4, t))
		var s := tanh(voice * 0.32) * env
		# the slam under it: a pitch-dropping sub, felt more than heard
		sub_ph += lerpf(95.0, 42.0, clampf(t / 0.25, 0.0, 1.0)) / RATE
		s += sin(TAU * sub_ph) * exp(-t * 7.0) * 0.6
		# glue it through a soft clip: otherwise the slam sets the peak and
		# normalising to it leaves the scream itself no louder than the old shriek
		s = tanh(s * 1.5)
		buf[i] = s
		peak = maxf(peak, absf(s))
	var g := 0.95 / maxf(peak, 0.01)
	for i in n:
		buf[i] *= g
	return _wav(buf)

# A faint, wrong little laugh: three staccato falling tones with a breathy edge.
# Played quietly from wherever the Bad Man is standing — an audio breadcrumb.
static func _make_laugh() -> AudioStreamWAV:
	var n := int(RATE * 0.62)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var starts := [0.0, 0.2, 0.4]
	var freqs := [420.0, 350.0, 285.0]
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += 0.2 * (noise - lp)
		var s := 0.0
		for k in 3:
			var lt: float = t - starts[k]
			if lt >= 0.0 and lt < 0.16:
				var env := sin(clampf(lt / 0.16, 0.0, 1.0) * PI)
				s += (sin(TAU * freqs[k] * (1.0 + sin(TAU * 9.0 * lt) * 0.03) * lt) * 0.5 + lp * 0.25) * env
		buf[i] = clampf(s, -1.0, 1.0) * 0.6
	return _wav(buf)

# The Bad Man has waited long enough: a deep tritone bell-toll with a slow
# wobble, a sub tone rising underneath — the sound of your time running out.
static func _make_toll() -> AudioStreamWAV:
	var n := int(RATE * 1.4)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var strike := exp(-t * 2.4)
		var wob := 1.0 + sin(TAU * 4.8 * t) * 0.25
		var bell := (sin(TAU * 92.5 * t) * 0.5 + sin(TAU * 138.6 * t) * 0.45 + sin(TAU * 185.4 * t) * 0.25 + sin(TAU * 277.2 * t) * 0.15) * strike * wob
		var sf := lerpf(28.0, 62.0, clampf(t / 1.1, 0.0, 1.0))
		ph += TAU * sf / RATE
		var rise := sin(ph) * sin(clampf(t / 1.4, 0.0, 1.0) * PI) * 0.55
		var shimmer := sin(TAU * 1108.7 * t) * exp(-t * 5.0) * 0.08
		var snap := _rng.randf_range(-1.0, 1.0) * exp(-t * 300.0) * 0.3
		buf[i] = tanh((bell + rise + shimmer + snap) * 1.4) * 0.9
	return _wav(buf)

# The signalman's call, a burst over his set: the key-up click and the pip of
# the call tone, a few clipped syllables of a man's voice squeezed through a
# telephone band (300 Hz to 3 kHz) and buried in hiss, gritted by the set, then
# the squelch as he lets go of the key, cut dead. Three of them (`v`), so the
# chatter never loops one phrase.
static func _make_radio(v: int) -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.8))
	var vowels := [
		[[730, 90, 1.0], [1090, 110, 0.5], [2440, 170, 0.22]],   # ah
		[[570, 80, 1.0], [840, 90, 0.55], [2410, 170, 0.18]],    # oh
		[[530, 80, 1.0], [1840, 120, 0.5], [2480, 170, 0.22]],   # eh
		[[300, 60, 1.0], [2200, 140, 0.45], [3000, 190, 0.2]],   # ee
		[[440, 70, 1.0], [1020, 90, 0.4], [2240, 160, 0.18]],    # oo
	]
	var words: Array = [[0, 2, 4, 1], [3, 0, 0, 2], [1, 4, 2, 3]][v % 3]
	var t := 0.06
	for k in words.size():
		var syl := 0.045 + 0.02 * float((v * 7 + k * 3) % 3)
		var f0 := 128.0 + 14.0 * float((v + k) % 3)
		var f1 := f0 * (0.9 if k == words.size() - 1 else 1.05)   # the last word falls
		_host_voice(buf, t, syl, f0, f1, 1.0, 0.02, vowels[int(words[k])], 0.35, 40 + v * 10 + k)
		t += syl + 0.014
	var talk := t
	buf.resize(int(RATE * (talk + 0.12)))
	_norm(buf, 1.0)
	var a_hp := exp(-TAU * 320.0 / RATE)
	var a_lp := 1.0 - exp(-TAU * 2900.0 / RATE)
	var hx := 0.0
	var hy := 0.0
	var lp := 0.0
	var sq := 0.0
	for i in buf.size():
		var tt := float(i) / RATE
		var x := buf[i]
		hy = a_hp * (hy + x - hx)                     # the band: off the bottom...
		hx = x
		lp += a_lp * (hy - lp)                        # ...and the top
		var s := tanh(lp * 2.5) * 0.6                 # the set's grit
		if tt < talk:
			s += _rng.randf_range(-1.0, 1.0) * 0.05   # hiss under the voice
		if tt < 0.004:
			s += _rng.randf_range(-1.0, 1.0) * 0.6    # the key-up click
		elif tt >= 0.008 and tt < 0.045:
			s += sin(TAU * 1450.0 * tt) * 0.22        # the call pip
		if tt >= talk:
			var u := (tt - talk) / 0.12
			sq += 0.35 * (_rng.randf_range(-1.0, 1.0) - sq)
			s += sq * 1.1 * (1.0 - u * 0.4) * (1.0 if u < 0.92 else 0.0)   # the squelch, cut dead
		buf[i] = s
	_norm(buf, 0.8)
	return _wav(buf)

# Your own footfall (player.gd _footstep), four takes of it so a run never
# repeats: a boot coming down heel first - the thump of the heel through the
# sole, its grit on the ground - and the toe rolling down after it, a little
# scuff and a tick of the kit you carry.
static func _make_pc_step(v: int) -> AudioStreamWAV:
	var n := int(RATE * 0.17)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + v
	var f0: float = [96.0, 88.0, 104.0, 92.0][v]
	var toe := 0.05 + 0.008 * float(v)
	var lo := 0.0
	var lo2 := 0.0
	var hp := 0.0
	var px := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.35 * (x - lo)                       # grit: noise with its top cut...
		lo2 += 0.08 * (x - lo2)
		hp = lo - lo2                               # ...and its rumble cut
		var s := sin(TAU * (f0 - 50.0 * t) * t) * exp(-t * 42.0) * 0.9        # the heel, through the sole
		s += hp * exp(-t * 75.0) * 1.3                                           # its grit
		var dt := t - toe
		if dt > 0.0:
			s += hp * exp(-dt * 95.0) * 0.7 + sin(TAU * 140.0 * dt) * exp(-dt * 70.0) * 0.25   # the toe rolling down
		var kt := t - toe - 0.012
		if kt > 0.0:
			s += sin(TAU * (2300.0 + 300.0 * float(v)) * kt) * exp(-kt * 220.0) * 0.08     # the kit, ticking
		px = s
		buf[i] = px
	_norm(buf, 0.75)
	return _wav(buf)

# Coming down off a jump or a drop: both boots at once, a deep thump and the
# ground's grit, and the whole kit rattling on you after.
static func _make_pc_land() -> AudioStreamWAV:
	var n := int(RATE * 0.32)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 710
	var lo := 0.0
	var lo2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.3 * (x - lo)
		lo2 += 0.06 * (x - lo2)
		var s := sin(TAU * (72.0 - 60.0 * t) * t) * exp(-t * 16.0) * 1.1
		s += (lo - lo2) * exp(-t * 40.0) * 1.4
		s += lo2 * exp(-t * 22.0) * 1.2
		for tk: Array in [[0.03, 2600.0], [0.055, 3400.0], [0.085, 2900.0], [0.12, 3800.0]]:
			var dt: float = t - float(tk[0])
			if dt > 0.0:
				s += sin(TAU * float(tk[1]) * dt) * exp(-dt * 160.0) * 0.12
		buf[i] = s
	_norm(buf, 0.85)
	return _wav(buf)

# A SubOperative driving off the ground (bot.gd _so_kick: a jump, and the second
# at the top of one): the push, the plates of his legs knocking together, the
# air he goes up through.
static func _make_so_jump() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.34))
	_slap(buf, 0, 0.55, 90.0)
	_knock(buf, _at(0.004), 1150.0, 0.3, 70.0, 0.5)
	_knock(buf, _at(0.02), 1720.0, 0.2, 85.0, 0.45)
	_puff(buf, _at(0.01), 0.3, 0.2, 0.35)
	return _soft(buf)

# A SubOperative's dash (2026-12-07): the air torn past him, its pitch swept up
# and falling away, a servo's whine rising under it, his boots skating.
# A melee blow landing on a man (2026-12-08): the stock driven into him, a
# heavy low thud through the body, the crack of plate and bone under it, the
# gun's steel ringing short, and the wet give of what it hit.
static func _make_melee_hit() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.42))
	_slap(buf, 0, 1.0, 58.0)                             # the weight of it, through him
	_slap(buf, _at(0.004), 0.7, 92.0)
	_knock(buf, 0, 118.0, 0.8, 24.0, 0.5, 5)            # the stock's body
	var n := _at(0.018)
	for j in n:                                          # the crack
		buf[j] += _rng.randf_range(-1.0, 1.0) * pow(1.0 - float(j) / float(n), 2.0) * 0.8
	for k in 7:                                          # crunch: plate and bone giving
		var t := 0.002 + _rng.randf() * 0.03
		_knock(buf, _at(t), _rng.randf_range(520.0, 1700.0), _rng.randf_range(0.15, 0.35), _rng.randf_range(90.0, 160.0), 0.4, 3)
	_knock(buf, _at(0.003), 2450.0, 0.2, 70.0, 0.5, 4)  # the steel's ring, short
	var lp := 0.0
	var m := _at(0.2)
	for j in m:                                          # the wet give
		var t := float(j) / RATE
		lp += 0.06 * (_rng.randf_range(-1.0, 1.0) - lp)
		buf[_at(0.01) + j] += lp * 2.2 * exp(-t * 18.0)
	return _soft(buf)

static func _make_so_dash() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.36))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	var y1 := 0.0
	var y2 := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		var fc := 500.0 + 2600.0 * sin(PI * minf(t / 0.36 * 1.4, 1.0))
		var w := TAU * fc / RATE
		var r := 0.9
		var y := rng.randf_range(-1.0, 1.0) * (1.0 - r) + 2.0 * r * cos(w) * y1 - r * r * y2
		y2 = y1
		y1 = y
		buf[i] = y * smoothstep(0.0, 0.05, t) * exp(-maxf(t - 0.05, 0.0) * 11.0) * 2.2
	_whine(buf, _at(0.005), 0.2, 1800.0, 3400.0, 0.12)
	_slide(buf, _at(0.01), 0.22, 0.1, 2600.0)
	return _soft(buf)

# ...and coming down: his weight through the plate, a knock, a scuff.
static func _make_so_land() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.4))
	_slap(buf, 0, 0.8, 70.0)
	_knock(buf, _at(0.006), 980.0, 0.34, 60.0, 0.5)
	_knock(buf, _at(0.03), 1480.0, 0.24, 75.0, 0.45)
	_slide(buf, _at(0.02), 0.16, 0.12, 1800.0)
	return _soft(buf)

# A boot in the Host's creep: it gives under you, wet, and lets go.
static func _make_pc_wet() -> AudioStreamWAV:
	var n := int(RATE * 0.24)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 720
	var lo := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.07 * (x - lo)
		var s := lo * 3.0 * (0.6 + 0.4 * sin(TAU * 13.0 * t)) * exp(-t * 14.0)
		s += sin(TAU * (120.0 + 260.0 * t) * t) * exp(-t * 26.0) * 0.5
		var dt := t - 0.11
		if dt > 0.0:
			s += sin(TAU * (330.0 + 900.0 * dt) * dt) * exp(-dt * 45.0) * 0.4      # letting go
		buf[i] = s
	_norm(buf, 0.75)
	return _wav(buf)

# Footstep: a heel-then-toe grit scuff with a soft low knock.
static func _make_step() -> AudioStreamWAV:
	var n := int(RATE * 0.13)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += 0.14 * (noise - lp)
		var heel := lp * exp(-t * 60.0)
		var knock := sin(TAU * 78.0 * t) * exp(-t * 50.0)
		var s := heel * 0.8 + knock * 0.4
		var lt := t - 0.055
		if lt >= 0.0:
			s += lp * exp(-lt * 90.0) * 0.5
		buf[i] = clampf(s, -1.0, 1.0) * 0.5
	return _wav(buf)

# Melee swing: a whoosh whose band opens then closes as it cuts the air, with a
# little low push behind it.
static func _make_swing() -> AudioStreamWAV:
	var n := int(RATE * 0.2)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		var fr := clampf(t / 0.2, 0.0, 1.0)
		var env := sin(fr * PI)
		var cut := 0.08 + sin(fr * PI) * 0.3
		lp += cut * (noise - lp)
		var push := sin(TAU * 70.0 * t) * env * 0.2
		buf[i] = clampf(lp * 1.3 * env + push, -1.0, 1.0) * 0.65
	return _wav(buf)

# A metal-on-metal click: a part striking a part. Every gun's handling is
# built of these. (2026-11-16: it was a noise tick and two sine partials, which
# is why the reloads sounded 8-bit; now it is a struck part like the rest:
# _knock, below.)
static func _click(buf: PackedFloat32Array, start: int, freq: float, amp := 0.8) -> void:
	_knock(buf, start, freq, amp * 0.75, 80.0, 0.55, 4)

# A dragging metallic scrape (mag sliding free, spring under tension).
static func _scrape(buf: PackedFloat32Array, start: int, dur: float, amp: float) -> void:
	var clen := int(RATE * dur)
	var lp := 0.0
	for j in clen:
		var idx := start + j
		if idx < 0 or idx >= buf.size():
			continue
		var t := float(j) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += 0.3 * (noise - lp)
		var env := sin(clampf(t / dur, 0.0, 1.0) * PI)
		var grain := 1.0 + sin(TAU * 34.0 * t) * 0.5
		buf[idx] = clampf(buf[idx] + lp * grain * env * amp, -1.0, 1.0)

# ---- the service pistol's own family: a 9 mm report with the action cycling
# inside it, and the handling sounds its reloads are timed to ----

# 9 mm: a hard supersonic crack, a short punchy blast that drops away fast, the
# slide slamming back (~9 ms) and home again (~40 ms) as two metal clacks inside
# the report, a tight first reflection, and a short room. Drier and snappier than
# the rifle, with the mechanism audible — that is what reads as a handgun.
static func _make_pistol_shot() -> AudioStreamWAV:
	var n := int(RATE * 0.42)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hp := 0.0
	var lp := 0.0
	var room := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		hp += 0.62 * (noise - hp)
		var crack := (noise - hp) * exp(-t * 380.0) * 1.1            # supersonic snap
		var kf := lerpf(620.0, 120.0, clampf(t / 0.018, 0.0, 1.0))
		ph += TAU * kf / RATE
		var kick := sin(ph) * exp(-t * 55.0) * 0.95                   # the pressure punch
		lp += 0.38 * (noise - lp)
		var blast := lp * exp(-t * 48.0) * 0.75                       # muzzle blast body
		var thump := sin(TAU * 72.0 * t) * exp(-t * 30.0) * 0.45
		var cut := lerpf(0.2, 0.03, clampf(t / 0.42, 0.0, 1.0))
		room += cut * (noise - room)
		var tail := room * exp(-t * 11.0) * 0.4 * minf(t / 0.01, 1.0)
		var s := crack + kick + blast + thump + tail
		var st := t - 0.034                                           # first wall
		if st >= 0.0:
			s += lp * exp(-st * 110.0) * 0.28
		buf[i] = tanh(s * 2.1) * 0.9
	_click(buf, int(0.009 * RATE), 2600.0, 0.35)    # the slide slams back
	_click(buf, int(0.040 * RATE), 1850.0, 0.42)    # and home into battery
	return ViewSound.report("pistol_shot",buf,RATE)

# The trigger breaking on nothing: a light, dead click.
static func _make_dry_fire() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.12))
	_click(buf, 0, 3200.0, 0.45)
	_click(buf, int(0.012 * RATE), 1900.0, 0.25)
	return _wav(buf)

# Magazine out: the release button, the mag sliding free, and a moment later
# hitting the floor somewhere below and bouncing once.
static func _make_mag_out() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.6))
	_click(buf, 0, 2400.0, 0.5)
	_scrape(buf, int(0.02 * RATE), 0.09, 0.22)
	_click(buf, int(0.38 * RATE), 900.0, 0.22)
	_click(buf, int(0.43 * RATE), 1300.0, 0.12)
	return _wav(buf)

# Magazine in: a short slide into the well and the catch taking it, firmly.
static func _make_mag_in() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.3))
	_scrape(buf, 0, 0.07, 0.2)
	_click(buf, int(0.07 * RATE), 1100.0, 0.9)
	_click(buf, int(0.085 * RATE), 1700.0, 0.35)
	return _wav(buf)

# Slide release: the thumb trips the stop and the spring throws the slide home.
static func _make_slide_release() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.35))
	_click(buf, 0, 2900.0, 0.3)
	_scrape(buf, int(0.01 * RATE), 0.025, 0.25)
	_click(buf, int(0.035 * RATE), 1250.0, 1.0)
	_click(buf, int(0.04 * RATE), 2200.0, 0.4)
	return _wav(buf)

# A spent case landing: a few bright, inharmonic pings off a thin brass tube,
# each with its own decay, so it reads as a small metal thing and not a bell.
static func _make_brass() -> AudioStreamWAV:
	var n := int(RATE * 0.22)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var parts := [[4100.0, 1.0, 38.0], [6350.0, 0.7, 52.0], [8900.0, 0.45, 70.0], [2750.0, 0.35, 30.0]]
	for i in n:
		var t := float(i) / RATE
		var v := _rng.randf_range(-1.0, 1.0) * exp(-t * 900.0) * 0.4
		for p in parts:
			v += sin(TAU * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]))
		buf[i] = v * 0.32
	return _wav(buf)

# The draw: a short rustle of cloth and the hands meeting on the grip.
static func _make_draw() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.3))
	var lp := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		lp += 0.18 * (_rng.randf_range(-1.0, 1.0) - lp)
		buf[i] = lp * sin(clampf(t / 0.18, 0.0, 1.0) * PI) * 0.5
	_click(buf, int(0.2 * RATE), 2100.0, 0.25)
	return _wav(buf)

# ---- the double gun's own family: a 12-gauge report, and the handling sounds
# its break-open reload is timed to ----

# 12 gauge: no supersonic crack worth the name, but a blunt slam of pressure —
# a broadband snap, a kick that falls from 240 Hz into the floor, a wide roaring
# blast, a heavy sub you feel in the chest, an early wall slap, and a long room
# that closes down to rumble. Lower and wider than any rifle: that is the shotgun.
static func _make_sg_shot() -> AudioStreamWAV:
	var n := int(RATE * 0.95)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hp := 0.0
	var lp := 0.0
	var room := 0.0
	var ph := 0.0
	var ph2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		var snap := noise * exp(-t * 640.0) * 0.75
		hp += 0.5 * (noise - hp)
		var crack := (noise - hp) * exp(-t * 210.0) * 0.55
		var kf := lerpf(240.0, 44.0, clampf(t / 0.045, 0.0, 1.0))
		ph += TAU * kf / RATE
		var kick := sin(ph) * exp(-t * 16.0) * 1.05                    # the pressure slam
		var bf := lerpf(96.0, 52.0, clampf(t / 0.12, 0.0, 1.0))
		ph2 += TAU * bf / RATE
		var boom := sin(ph2) * exp(-t * 8.0) * 0.6                     # the barrel's boom
		var cut := lerpf(0.42, 0.05, clampf(t / 0.3, 0.0, 1.0))
		lp += cut * (noise - lp)
		var blast := lp * exp(-t * 14.0) * 0.9                         # wide, roaring body
		var sub := sin(TAU * 34.0 * t) * exp(-t * 5.0) * 0.8
		var rc := lerpf(0.2, 0.025, clampf(t / 0.95, 0.0, 1.0))
		room += rc * (noise - room)
		var tail := room * exp(-t * 3.6) * 0.62 * minf(t / 0.015, 1.0)
		var s := snap + crack + kick + boom + blast + sub + tail
		var st := t - 0.058                                            # first wall
		if st >= 0.0:
			s += (lp * 0.7 + sin(TAU * 140.0 * st) * 0.3) * exp(-st * 40.0) * 0.4
		buf[i] = tanh(s * 2.3) * 0.95
	return ViewSound.report("sg_shot",buf,RATE)

# Breaking the action: the top lever clicking over against its spring, then the
# barrels swinging down on the hinge and fetching up on the stop with a heavy,
# low clack.
static func _make_sg_open() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.42))
	_click(buf, 0, 1750.0, 0.5)
	_scrape(buf, int(0.012 * RATE), 0.05, 0.16)
	_thud(buf, int(0.105 * RATE), 130.0, 0.45, 30.0)
	_click(buf, int(0.105 * RATE), 640.0, 0.8)
	_click(buf, int(0.114 * RATE), 1180.0, 0.35)
	return _wav(buf)

# An ejector firing: the spring-loaded kick, a bright ring, and the hull
# whooshing out past your ear.
static func _make_sg_eject() -> AudioStreamWAV:
	var n := int(RATE * 0.3)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += 0.25 * (noise - lp)
		var whoosh := lp * sin(clampf(t / 0.16, 0.0, 1.0) * PI) * 0.22
		buf[i] = whoosh
	_click(buf, 0, 2600.0, 0.75)
	return _wav(buf)

# A spent hull landing: a hollow plastic tock with the brass base ticking.
static func _make_sg_hull() -> AudioStreamWAV:
	var n := int(RATE * 0.22)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += 0.5 * (noise - lp)
		var tock := (sin(TAU * 610.0 * t) * 0.7 + sin(TAU * 1130.0 * t) * 0.35) * exp(-t * 55.0)
		var knock := lp * exp(-t * 180.0) * 0.6
		var tick := sin(TAU * 3100.0 * t) * exp(-t * 120.0) * 0.25
		buf[i] = (tock + knock + tick) * 0.5
	return _wav(buf)

# A shell going home: the hull sliding down the chamber, the rim seating.
static func _make_sg_shell() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.26))
	_scrape(buf, 0, 0.06, 0.14)
	_thud(buf, int(0.062 * RATE), 210.0, 0.35, 45.0)
	_click(buf, int(0.064 * RATE), 950.0, 0.55)
	_click(buf, int(0.07 * RATE), 2100.0, 0.25)
	return _wav(buf)

# The action closing: the barrels slammed up into the breech, the bolts
# snapping across into the lumps and the lever flicking back to centre.
static func _make_sg_close() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.4))
	_thud(buf, 0, 105.0, 0.55, 26.0)
	_click(buf, 0, 560.0, 0.8)
	_click(buf, int(0.006 * RATE), 1420.0, 0.6)
	_click(buf, int(0.03 * RATE), 2000.0, 0.45)
	return _wav(buf)

# A low, damped body thump under a mechanical event: the mass of the part.
static func _thud(buf: PackedFloat32Array, start: int, freq: float, amp: float, decay: float) -> void:
	var clen := int(RATE * 0.2)
	for j in clen:
		var idx := start + j
		if idx < 0 or idx >= buf.size():
			continue
		var t := float(j) / RATE
		buf[idx] = clampf(buf[idx] + sin(TAU * freq * t) * exp(-t * decay) * amp, -1.0, 1.0)

# ---- the SMG's own family: a short-barrelled 9 mm report with the bolt
# clattering inside it, and the handling sounds its reloads are timed to ----

# A short barrel throws a sharper, thinner bang than the pistol, with both of the
# bolt's strokes (back at ~5 ms, home at ~22 ms) inside it and only a short room,
# so that at 880 rounds a minute the shots run together into a ripping burst
# rather than a smear of tails.
static func _make_smg_shot() -> AudioStreamWAV:
	var n := int(RATE * 0.3)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hp := 0.0
	var lp := 0.0
	var room := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		hp += 0.66 * (noise - hp)
		var crack := (noise - hp) * exp(-t * 430.0) * 1.0
		var kf := lerpf(720.0, 150.0, clampf(t / 0.012, 0.0, 1.0))
		ph += TAU * kf / RATE
		var kick := sin(ph) * exp(-t * 72.0) * 0.85
		lp += 0.42 * (noise - lp)
		var blast := lp * exp(-t * 62.0) * 0.7
		var thump := sin(TAU * 82.0 * t) * exp(-t * 40.0) * 0.32
		var cut := lerpf(0.2, 0.04, clampf(t / 0.3, 0.0, 1.0))
		room += cut * (noise - room)
		var tail := room * exp(-t * 15.0) * 0.3 * minf(t / 0.008, 1.0)
		var s := crack + kick + blast + thump + tail
		var st := t - 0.028                                           # first wall
		if st >= 0.0:
			s += lp * exp(-st * 130.0) * 0.22
		buf[i] = tanh(s * 2.0) * 0.88
	_click(buf, int(0.005 * RATE), 2900.0, 0.3)     # the bolt thrown back
	_click(buf, int(0.022 * RATE), 1900.0, 0.36)    # and home into battery
	return ViewSound.report("smg_shot",buf,RATE)

# (its reload's handling: below, with the other struck things)

# ---- the rifle's own family: a 5.56 report through a muzzle brake, the
# buffer spring ringing inside the receiver, and its reload's handling ----

# 5.56 through a brake: the hardest supersonic crack in the kit, a blast thrown
# sideways by the brake as a harsh, wide slap, a short punch, then the buffer
# spring's metallic "sproing" ringing in the stock as the carrier runs back and
# home — the sound that says AR — and a mid-sized room.
static func _make_ar_shot() -> AudioStreamWAV:
	var n := int(RATE * 0.42)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hp := 0.0
	var lp := 0.0
	var bp := 0.0
	var room := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		hp += 0.7 * (noise - hp)
		var crack := (noise - hp) * exp(-t * 330.0) * 1.15             # supersonic snap
		var kf := lerpf(560.0, 110.0, clampf(t / 0.02, 0.0, 1.0))
		ph += TAU * kf / RATE
		var kick := sin(ph) * exp(-t * 48.0) * 0.9
		lp += 0.45 * (noise - lp)
		bp += 0.6 * (lp - bp)
		var slap := (lp - bp) * exp(-t * 70.0) * 0.9                   # the brake's sideways blast
		var thump := sin(TAU * 62.0 * t) * exp(-t * 24.0) * 0.45
		var cut := lerpf(0.22, 0.03, clampf(t / 0.42, 0.0, 1.0))
		room += cut * (noise - room)
		var tail := room * exp(-t * 9.0) * 0.38 * minf(t / 0.01, 1.0)
		var s := crack + kick + slap + thump + tail
		var st := t - 0.045                                            # first wall
		if st >= 0.0:
			s += lp * exp(-st * 90.0) * 0.26
		var sp := t - 0.012                                            # the buffer spring
		if sp >= 0.0:
			s += (sin(TAU * 1480.0 * sp) * 0.5 + sin(TAU * 2310.0 * sp) * 0.3) * exp(-sp * 38.0) * 0.12
		buf[i] = tanh(s * 2.15) * 0.92
	_click(buf, int(0.01 * RATE), 2500.0, 0.25)     # carrier back
	_click(buf, int(0.04 * RATE), 1700.0, 0.3)      # and locked home
	return ViewSound.report("ar_shot",buf,RATE)

# ---- the marksman's shot (bot.gd _sniper_fire, 2026-11-17: it was the
# shotgun's pitched down) ----
# A high-velocity round: the bullet's own crack first, an N-wave, hard and
# bright; the report behind it, a short dropping kick and a blast without the
# anti-tank rifle's weight; then the country answering it, a roll of echoes off
# far walls going on for most of two seconds. The roll is what says "a marksman"
# across a map, where the crack has gone thin.
const SNIPER_ECHOES := [[0.16, 0.55], [0.34, 0.75], [0.52, 0.5], [0.78, 0.6], [1.05, 0.35], [1.4, 0.22]]

static func _make_sniper_shot() -> AudioStreamWAV:
	var n := int(RATE * 2.2)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hp := 0.0
	var lp := 0.0
	var bp := 0.0
	var roll := 0.0
	var roll2 := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		hp += 0.75 * (noise - hp)
		var nw := 1.0 - t / 0.0009 if t < 0.0018 else 0.0              # the N-wave: up hard, down through, gone
		var crack := nw * 0.85 + (noise - hp) * exp(-t * 480.0) * 1.1
		var rep := 0.0
		var rt := t - 0.01
		lp += 0.42 * (noise - lp)
		bp += 0.6 * (lp - bp)
		if rt >= 0.0:
			var kf := lerpf(480.0, 90.0, clampf(rt / 0.025, 0.0, 1.0))
			ph += TAU * kf / RATE
			rep = sin(ph) * exp(-rt * 34.0) * 0.75 + (lp - bp) * exp(-rt * 45.0) * 1.0
		# the echoes: low noise (two poles), darker the longer it has been travelling
		var cut := lerpf(0.16, 0.035, clampf(t / 2.0, 0.0, 1.0))
		roll += cut * (noise - roll)
		roll2 += cut * (roll - roll2)
		var env := 0.0
		for e: Array in SNIPER_ECHOES:
			var et := t - float(e[0])
			if et >= 0.0:
				env += float(e[1]) * exp(-et * 6.5) * minf(et / 0.025, 1.0)
		var s := crack + rep + roll2 * env * 1.8
		buf[i] = tanh(s * 2.0) * 0.92
	return _wav(buf)

# ---- the end of the story's first run (ending.gd, 2026-11-17) ----

# The blade out of the forearm: something giving under the skin of the wrist,
# then a long edge drawn out along steel, ringing as it clears, and the light
# in it catching: a resonance climbing as it comes.
static func _make_blade_out() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(1.5))
	_slap(buf, 0, 0.35, 70.0)
	_rustle(buf, 0, 0.12, 0.25)
	_slide(buf, _at(0.05), 0.85, 0.42, 3100.0)
	_slide(buf, _at(0.08), 0.8, 0.22, 5200.0)
	_whine(buf, _at(0.06), 0.95, 600.0, 2400.0, 0.3, 0.9985)
	_knock(buf, _at(0.92), 2900.0, 0.55, 6.0, 0.6, 6)
	_knock(buf, _at(0.921), 4700.0, 0.28, 9.0, 0.5, 5)
	return _soft(buf)

# Its hum while it is out: a cold, unsteady thrum, noise rung through two
# low resonances an octave apart that beat against each other, and a fizz
# over them, eight seconds, swelling in.
static func _make_blade_hum() -> AudioStreamWAV:
	var n := _at(8.0)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var y := [0.0, 0.0, 0.0, 0.0]
	var hp := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		var s := 0.0
		for k in 2:
			var f := (96.0 if k == 0 else 193.5) * (1.0 + 0.006 * sin(TAU * (0.7 + 0.4 * float(k)) * t))
			var r := 0.9993
			var w := TAU * f / RATE
			var o := x * (1.0 - r) * 2.0 * sin(w) + 2.0 * r * cos(w) * float(y[k * 2]) - r * r * float(y[k * 2 + 1])
			y[k * 2 + 1] = y[k * 2]
			y[k * 2] = o
			s += o * (60.0 if k == 0 else 34.0)
		hp += 0.85 * (x - hp)
		var fizz := (x - hp) * 0.05 * (0.6 + 0.4 * sin(TAU * 11.0 * t))
		buf[i] = (s + fizz) * smoothstep(0.0, 1.2, t) * (0.85 + 0.15 * sin(TAU * 0.9 * t))
	return _soft(buf)

# It going in: the air of the thrust, the blow, the chest giving and the ice in
# him cracking round it, and something huge and low going out of him.
# SUNDER's mark going on (atrifle.gd, main.gd at_mark): a fracture running out
# through something hard, a quick spray of brittle ticks spreading wider and
# higher, over a dull knock of the blow, and a thin ring left after it.
static func _make_sunder() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.7))
	_knock(buf, 0, 210.0, 0.5, 18.0, 0.35, 4)
	var at := 0.0
	for k in 11:
		_knock(buf, _at(at), _rng.randf_range(2400.0, 3200.0) * (1.0 + 0.09 * float(k)), 0.34 - 0.02 * float(k), 34.0, 0.6, 5)
		at += _rng.randf_range(0.008, 0.02) * (1.0 + 0.12 * float(k))
	_knock(buf, _at(0.05), 5300.0, 0.16, 7.0, 0.4, 3)
	return _soft(buf)

static func _make_stab() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(2.2))
	_puff(buf, 0, 0.12, 0.3, 0.7)
	_slap(buf, _at(0.1), 1.0, 60.0)
	_slap(buf, _at(0.11), 0.6, 120.0)
	_rustle(buf, _at(0.1), 0.3, 0.5)
	for k in 7:
		_knock(buf, _at(0.1 + 0.018 * float(k) + _rng.randf_range(0.0, 0.01)), _rng.randf_range(1900.0, 4600.0), 0.32, 30.0, 0.55, 5)
	_whine(buf, _at(0.1), 1.9, 240.0, 34.0, 0.8, 0.9993)
	_knock(buf, _at(0.1), 70.0, 0.7, 6.0, 0.4, 3)
	return _soft(buf)

# The light taking everything: a roar of noise climbing through a resonance
# from the floor of hearing to the top of it, louder and louder, glass rain
# ticking all through it faster and faster, and then nothing, at once.
static func _make_end_swell() -> AudioStreamWAV:
	var dur := 5.6
	var n := _at(dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var y1 := 0.0
	var y2 := 0.0
	var z1 := 0.0
	var z2 := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var x := _rng.randf_range(-1.0, 1.0)
		var f := 60.0 * pow(110.0, u)                 # 60 Hz up to 6.6 kHz
		var r := 0.995
		var w := TAU * f / RATE
		var y := x * (1.0 - r) * 2.0 * sin(w) + 2.0 * r * cos(w) * y1 - r * r * y2
		y2 = y1
		y1 = y
		var w2 := TAU * f * 1.5 / RATE
		var z := x * (1.0 - r) * 2.0 * sin(w2) + 2.0 * r * cos(w2) * z1 - r * r * z2
		z2 = z1
		z1 = z
		lp += 0.05 * (x - lp)
		buf[i] = (y * 9.0 + z * 5.0 + lp * 0.6) * pow(u, 1.6)
	var at := 0.4
	while at < dur - 0.05:
		_knock(buf, _at(at), _rng.randf_range(2600.0, 7000.0), 0.08 + 0.3 * at / dur, 70.0, 0.5, 4)
		at += lerpf(0.22, 0.012, at / dur)
	return _soft(buf)

# ---- the anti-tank rifle (atrifle.gd): a 14.5 mm round out of a brake, and a
# heavy bolt worked by hand ----
# The shot: a crack, a deep kick dropping fast, the brake's blast thrown out
# sideways, a long low thump, and the map answering it twice.
static func _make_at_shot() -> AudioStreamWAV:
	var n := int(RATE * 1.5)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hp := 0.0
	var lp := 0.0
	var bp := 0.0
	var room := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		hp += 0.6 * (noise - hp)
		var crack := (noise - hp) * exp(-t * 220.0) * 1.3
		var kf := lerpf(320.0, 46.0, clampf(t / 0.05, 0.0, 1.0))
		ph += TAU * kf / RATE
		var kick := sin(ph) * exp(-t * 15.0) * 1.1
		lp += 0.3 * (noise - lp)
		bp += 0.5 * (lp - bp)
		var blast := (lp - bp) * exp(-t * 26.0) * 1.4
		var thump := sin(TAU * 38.0 * t) * exp(-t * 8.0) * 0.6
		var cut := lerpf(0.2, 0.015, clampf(t / 1.5, 0.0, 1.0))
		room += cut * (noise - room)
		var tail := room * exp(-t * 3.0) * 0.6 * minf(t / 0.015, 1.0)
		var s := crack + kick + blast + thump + tail
		var e1 := t - 0.11
		if e1 >= 0.0:
			s += lp * exp(-e1 * 20.0) * 0.32
		var e2 := t - 0.32
		if e2 >= 0.0:
			s += lp * exp(-e2 * 16.0) * 0.18
		buf[i] = tanh(s * 2.4) * 0.95
	return ViewSound.report("at_shot",buf,RATE)

# The recoil throwing the bolt open: the handle knocked up, the bolt flying
# back to its stop, the big case leaving, ringing.
static func _make_at_bolt_open() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.5))
	_knock(buf, 0, 900.0, 0.5, 70.0, 0.5, 5)
	_slide(buf, _at(0.012), 0.06, 0.3, 1800.0)
	_knock(buf, _at(0.07), 420.0, 0.8, 55.0, 0.45, 5)
	_knock(buf, _at(0.085), 3100.0, 0.35, 18.0, 0.8, 4)
	return _soft(buf)

# A round laid in the breech: brass along steel, then down on the bolt way.
static func _make_at_load() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.35))
	_slide(buf, 0, 0.07, 0.22, 2600.0)
	_knock(buf, _at(0.07), 2400.0, 0.45, 40.0, 0.7, 4)
	_knock(buf, _at(0.075), 650.0, 0.4, 60.0, 0.5, 4)
	return _soft(buf)

# The bolt driven home: the slide, the slam.
static func _make_at_bolt_close() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.4))
	_slide(buf, 0, 0.1, 0.3, 1500.0)
	_knock(buf, _at(0.1), 380.0, 0.9, 50.0, 0.4, 5)
	_knock(buf, _at(0.102), 1500.0, 0.35, 70.0, 0.6, 4)
	return _soft(buf)

# Its handle turned down: locked.
static func _make_at_bolt_lock() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.3))
	_knock(buf, 0, 1100.0, 0.45, 70.0, 0.55, 4)
	_knock(buf, _at(0.03), 520.0, 0.7, 60.0, 0.45, 5)
	return _soft(buf)

# Magazine out: the button pressed, an aluminium mag dragging out of the well.
static func _make_ar_mag_out() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.3))
	_click(buf, 0, 2600.0, 0.4)
	_scrape(buf, int(0.012 * RATE), 0.1, 0.26)
	_click(buf, int(0.115 * RATE), 1400.0, 0.3)
	return _wav(buf)

# Magazine in: driven up the well, the catch snapping over, a firm palm.
static func _make_ar_mag_in() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.3))
	_scrape(buf, 0, 0.055, 0.22)
	_thud(buf, int(0.058 * RATE), 170.0, 0.3, 40.0)
	_click(buf, int(0.06 * RATE), 1250.0, 0.8)
	_click(buf, int(0.07 * RATE), 2300.0, 0.35)
	return _wav(buf)

# The bolt catch slapped: the catch dropping, the carrier slamming home, the
# buffer spring ringing after it.
static func _make_ar_bolt() -> AudioStreamWAV:
	var n := int(RATE * 0.35)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / RATE
		var sp := t - 0.02
		if sp >= 0.0:
			buf[i] = (sin(TAU * 1480.0 * sp) * 0.5 + sin(TAU * 2310.0 * sp) * 0.3) * exp(-sp * 30.0) * 0.14
	_click(buf, 0, 2100.0, 0.4)
	_scrape(buf, int(0.004 * RATE), 0.016, 0.18)
	_thud(buf, int(0.02 * RATE), 150.0, 0.32, 32.0)
	_click(buf, int(0.02 * RATE), 950.0, 0.85)
	_click(buf, int(0.026 * RATE), 1900.0, 0.4)
	return _wav(buf)

# ---- the garrison's own family: their rifles, their boots, and the sounds
# of them going down. All of it plays out in the world (3D), so
# distance and direction do the rest ----

# A garrison rifle, heard from the other end of it: a hard crack, a short
# heavy body, and a long tail rolling off the walls, a shade lower and dirtier
# than your own carbine so a shot at you never sounds like one of yours.
static func _make_en_rifle() -> AudioStreamWAV:
	var n := int(RATE * 0.75)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hp := 0.0
	var lp := 0.0
	var room := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		hp += 0.62 * (noise - hp)
		var crack := (noise - hp) * exp(-t * 260.0) * 1.1
		ph += TAU * lerpf(420.0, 85.0, clampf(t / 0.03, 0.0, 1.0)) / RATE
		var kick := sin(ph) * exp(-t * 32.0) * 0.85
		lp += 0.3 * (noise - lp)
		var body := lp * exp(-t * 26.0) * 0.8
		room += lerpf(0.16, 0.025, clampf(t / 0.7, 0.0, 1.0)) * (noise - room)
		var tail := room * exp(-t * 5.5) * 0.55 * minf(t / 0.015, 1.0)
		var s := crack + kick + body + tail
		var e := t - 0.085                                  # the far wall
		if e >= 0.0:
			s += room * exp(-e * 22.0) * 0.4
		buf[i] = tanh(s * 1.9) * 0.9
	return _wav(buf)

# A boot coming down: a heel thud, the scuff of grit under the sole, and the
# kit on him rattling with the step.
static func _make_en_step(kit := "") -> AudioStreamWAV:
	var n := int(RATE * 0.22)
	var sole := 1.18 if kit == "rush" else (0.86 if kit in ["iron", "drag"] else 1.0)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += 0.18 * (noise - lp)
		lp2 += 0.05 * (lp - lp2)
		var scuff := (lp - lp2) * exp(-t * 38.0) * 1.3 * smoothstep(0.0, 0.006, t)
		var heel := sin(TAU * lerpf(110.0, 62.0, clampf(t / 0.04, 0.0, 1.0)) * t * sole) * exp(-t * 45.0 * sole) * 0.75
		buf[i] = tanh((scuff + heel) * 1.4)
	_click(buf, int(0.012 * RATE), 3400.0, 0.12)                # buckles
	_click(buf, int(0.03 * RATE), 4600.0, 0.08)
	# The sole and equipment share one sample and one spatial voice. Delay the
	# gear a fraction after heel contact so different loads have different weight.
	if kit != "":
		for i in n:
			buf[i] *= 0.68 * smoothstep(0.0, 0.0035, float(i) / RATE)
	match kit:
		"iron":
			_knock(buf, int(0.007 * RATE), 131.0, 0.46, 39.0, 0.54)
			_knock(buf, int(0.043 * RATE), 587.0, 0.35, 34.0, 0.68)
			_knock(buf, int(0.078 * RATE), 1063.0, 0.24, 45.0, 0.59)
		"pack":
			_slide(buf, int(0.011 * RATE), 0.089, 0.28, 1260.0)
			_knock(buf, int(0.041 * RATE), 408.0, 0.23, 62.0, 0.6)
			_knock(buf, int(0.071 * RATE), 1930.0, 0.12, 88.0)
		"rush":
			_slide(buf, int(0.005 * RATE), 0.062, 0.39, 2580.0)
			_knock(buf, int(0.019 * RATE), 291.0, 0.27, 76.0)
		"scrim":
			_slide(buf, int(0.016 * RATE), 0.15, 0.3, 3640.0)
			_slide(buf, int(0.059 * RATE), 0.09, 0.21, 1690.0)
		"wet":
			_slide(buf, int(0.008 * RATE), 0.161, 0.36, 1670.0)
			for k in 6:
				_knock(buf, int((0.014 + 0.022 * k) * RATE), _rng.randf_range(580, 2950), 0.28 - k * 0.022, 79.0, 0.29, 2)
		"drag":
			_slide(buf, int(0.041 * RATE), 0.143, 0.41, 805.0)
			_knock(buf, int(0.013 * RATE), 207.0, 0.31, 37.0, 0.51)
			_knock(buf, int(0.076 * RATE), 308.0, 0.15, 56.0, 0.34)
	if kit != "":
		_norm(buf, 0.86)
	return _wav(buf)

static func _norm(buf: PackedFloat32Array, peak := 0.92) -> void:
	var m := 0.0
	for v in buf:
		m = maxf(m, absf(v))
	var g := peak / maxf(m, 0.001)
	for i in buf.size():
		buf[i] *= g

# A body hitting the floor: the dead weight, the gear on him clattering, then
# the limbs a beat after.
static func _make_en_fall() -> AudioStreamWAV:
	var n := int(RATE * 0.6)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += 0.08 * (noise - lp)
		var whump := lp * exp(-t * 14.0) * 2.4
		var thud := sin(TAU * lerpf(85.0, 48.0, clampf(t / 0.08, 0.0, 1.0)) * t) * exp(-t * 18.0)
		buf[i] = tanh((whump + thud) * 1.3)
	_thud(buf, int(0.13 * RATE), 70.0, 0.4, 30.0)                 # the arms and legs
	_thud(buf, int(0.2 * RATE), 95.0, 0.22, 40.0)
	for k in 5:
		_click(buf, int(_rng.randf_range(0.01, 0.2) * RATE), _rng.randf_range(1800.0, 4200.0), _rng.randf_range(0.08, 0.18))   # buckles, magazines
	_norm(buf, 0.95)
	return _wav(buf)

# A rifle hitting the floor: a hard metallic clank that rings, a second smaller
# hit as it bounces, a scrape as it settles.
static func _make_en_clatter() -> AudioStreamWAV:
	var n := int(RATE * 0.6)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for hit in [[0.0, 1.0], [0.085, 0.5], [0.15, 0.25]]:
		var s0 := int(float(hit[0]) * RATE)
		var a: float = hit[1]
		var lp := 0.0
		for i in int(RATE * 0.4):
			var idx := s0 + i
			if idx >= n:
				break
			var t := float(i) / RATE
			var noise := _rng.randf_range(-1.0, 1.0)
			lp += 0.5 * (noise - lp)
			var strike := lp * exp(-t * 120.0) * 0.9
			var ring := (sin(TAU * 1120.0 * t) * 0.5 + sin(TAU * 1760.0 * t) * 0.4 + sin(TAU * 2930.0 * t) * 0.25 + sin(TAU * 410.0 * t) * 0.3) * exp(-t * 16.0)
			buf[idx] += (strike + ring * 0.5) * a
	_scrape(buf, int(0.2 * RATE), 0.12, 0.12)
	_norm(buf, 0.9)
	return _wav(buf)

# ---- the LMG's own family: a heavy belt-fed report with the open bolt
# hammering inside it, and the handling of its cover, pouch and belt ----

# Canvas and webbing dragged against something: low, soft, grainy.
static func _rustle(buf: PackedFloat32Array, start: int, dur: float, amp: float) -> void:
	var clen := int(RATE * dur)
	var lp := 0.0
	var lp2 := 0.0
	for j in clen:
		var idx := start + j
		if idx < 0 or idx >= buf.size():
			continue
		var t := float(j) / RATE
		lp += 0.12 * (_rng.randf_range(-1.0, 1.0) - lp)
		lp2 += 0.5 * (lp - lp2)
		var env := sin(clampf(t / dur, 0.0, 1.0) * PI) * (0.7 + 0.3 * sin(TAU * 23.0 * t))
		buf[idx] = clampf(buf[idx] + (lp - lp2 * 0.5) * env * amp * 3.0, -1.0, 1.0)

# The belt gun: the open bolt slams forward to fire (a heavy clack at the very
# front of it), then a deep, chesty report - more kick and sub than the rifle,
# a long rough body, no brake - with the feed pawl throwing the next link over
# and the bolt bottoming on its buffer inside the shot, and a long room behind
# it, so at 800 a minute it rolls into one torn-cloth roar.
static func _make_lmg_shot() -> AudioStreamWAV:
	var n := int(RATE * 0.5)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hp := 0.0
	var lp := 0.0
	var room := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		hp += 0.66 * (noise - hp)
		var crack := (noise - hp) * exp(-t * 300.0)
		var kf := lerpf(420.0, 72.0, clampf(t / 0.026, 0.0, 1.0))
		ph += TAU * kf / RATE
		var kick := sin(ph) * exp(-t * 36.0)
		lp += 0.34 * (noise - lp)
		var body := lp * exp(-t * 30.0) * 0.85
		var thump := sin(TAU * 52.0 * t) * exp(-t * 17.0) * 0.6
		var cut := lerpf(0.2, 0.028, clampf(t / 0.5, 0.0, 1.0))
		room += cut * (noise - room)
		var tail := room * exp(-t * 7.0) * 0.45 * minf(t / 0.012, 1.0)
		var s := crack + kick + body + thump + tail
		var st := t - 0.05                                             # first wall
		if st >= 0.0:
			s += lp * exp(-st * 80.0) * 0.28
		buf[i] = tanh(s * 2.2) * 0.9
	_click(buf, 0, 1150.0, 0.35)                     # the bolt slamming home to fire
	_click(buf, int(0.024 * RATE), 2100.0, 0.26)     # the pawl throwing the next link over
	_thud(buf, int(0.032 * RATE), 110.0, 0.22, 40.0)  # the bolt bottoming on its buffer
	_click(buf, int(0.033 * RATE), 1400.0, 0.24)
	return ViewSound.report("lmg_shot",buf,RATE)

# The cover: the latches pressed, the spring popping it, the swing up and the
# clank of it fetching up against its stop.
static func _make_lmg_cover_open() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.35))
	_click(buf, 0, 2400.0, 0.4)
	_click(buf, int(0.012 * RATE), 1600.0, 0.3)
	_scrape(buf, int(0.02 * RATE), 0.07, 0.16)
	_thud(buf, int(0.09 * RATE), 150.0, 0.25, 30.0)
	_click(buf, int(0.09 * RATE), 820.0, 0.7)
	return _wav(buf)

# The cover slammed shut on the belt: a heavy flat slap, both latches snapping
# over, and the receiver ringing a moment.
static func _make_lmg_cover_close() -> AudioStreamWAV:
	var n := int(RATE * 0.4)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / RATE
		buf[i] = (sin(TAU * 1310.0 * t) * 0.5 + sin(TAU * 2040.0 * t) * 0.3) * exp(-t * 22.0) * 0.08
	_thud(buf, 0, 125.0, 0.45, 26.0)
	_click(buf, 0, 680.0, 1.0)
	_click(buf, int(0.014 * RATE), 2000.0, 0.45)
	_click(buf, int(0.02 * RATE), 2300.0, 0.35)
	return _wav(buf)

# The pouch unclipped: the latch, canvas dragging free, the belt chattering out
# of the tray behind it.
static func _make_lmg_box_off() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.45))
	_click(buf, 0, 1900.0, 0.45)
	_rustle(buf, int(0.015 * RATE), 0.22, 0.5)
	for k in 6:
		_click(buf, int((0.05 + float(k) * 0.025 + _rng.randf_range(-0.006, 0.006)) * RATE), _rng.randf_range(2600.0, 3900.0), _rng.randf_range(0.16, 0.28))
	return _wav(buf)

# A fresh pouch clipped on: canvas, a firm snap of the frame into its rail, the
# weight of a hundred rounds settling.
static func _make_lmg_box_on() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.35))
	_rustle(buf, 0, 0.08, 0.35)
	_thud(buf, int(0.07 * RATE), 165.0, 0.38, 30.0)
	_click(buf, int(0.07 * RATE), 1300.0, 0.85)
	_click(buf, int(0.078 * RATE), 2600.0, 0.35)
	return _wav(buf)

# The belt laid on the tray: links rattling against each other and the steel.
static func _make_lmg_belt() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.3))
	_scrape(buf, 0, 0.12, 0.1)
	for k in 9:
		_click(buf, int((float(k) * 0.018 + _rng.randf_range(0.0, 0.01)) * RATE), _rng.randf_range(2400.0, 4200.0), _rng.randf_range(0.14, 0.3))
	_click(buf, int(0.2 * RATE), 1500.0, 0.3)
	return _wav(buf)

# The charging handle hauled back: the bolt spring winding up, and the bolt
# caught hard on the sear.
static func _make_lmg_charge() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.3))
	_click(buf, 0, 2200.0, 0.3)
	_scrape(buf, int(0.01 * RATE), 0.085, 0.24)
	_thud(buf, int(0.095 * RATE), 130.0, 0.3, 34.0)
	_click(buf, int(0.095 * RATE), 900.0, 0.9)
	_click(buf, int(0.102 * RATE), 1750.0, 0.35)
	return _wav(buf)

# ---- the grenade launcher's own family: a 40 mm thump, the clockwork that
# turns the cylinder, and the handling of its crane, ejector and rounds ----

# 40 mm: no crack - a low-pressure gun - but a deep hollow "thoomp": the striker
# clacking, a pressure push that sinks through the low hundreds of Hz, the
# barrel ringing like a pipe, a soft rush of gas, and a short room.
static func _make_gl_shot() -> AudioStreamWAV:
	var n := int(RATE * 0.55)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var bp := 0.0
	var room := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		var kf := lerpf(260.0, 55.0, clampf(t / 0.06, 0.0, 1.0))
		ph += TAU * kf / RATE
		var push := sin(ph) * exp(-t * 16.0)
		var pipe := (sin(TAU * 176.0 * t) * 0.6 + sin(TAU * 352.0 * t) * 0.25 + sin(TAU * 530.0 * t) * 0.12) * exp(-t * 24.0) * minf(t / 0.004, 1.0)
		lp += 0.18 * (noise - lp)
		bp += 0.5 * (lp - bp)
		var gas := (lp - bp * 0.6) * exp(-t * 20.0) * minf(t / 0.008, 1.0)
		var thump := sin(TAU * 44.0 * t) * exp(-t * 12.0) * 0.7
		room += lerpf(0.12, 0.025, clampf(t / 0.55, 0.0, 1.0)) * (noise - room)
		var tail := room * exp(-t * 8.0) * 0.3 * minf(t / 0.02, 1.0)
		buf[i] = tanh((push * 1.1 + pipe * 0.55 + gas * 0.9 + thump + tail) * 1.9) * 0.92
	_click(buf, 0, 1500.0, 0.45)                       # the striker
	return ViewSound.report("gl_shot",buf,RATE)

# The clockwork turning the next chamber up: the spring whirring the ratchet
# through its teeth and the cylinder stop dropping into its notch.
static func _make_gl_index() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.2))
	for k in 6:
		_click(buf, int(float(k) * 0.013 * RATE), 3100.0 - float(k) * 120.0, 0.16)
	_scrape(buf, 0, 0.08, 0.06)
	_click(buf, int(0.09 * RATE), 1650.0, 0.45)
	return _wav(buf)

# The latch thumbed and the cylinder swung out on its crane to the stop.
static func _make_gl_open() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.35))
	_click(buf, 0, 2200.0, 0.4)
	_scrape(buf, int(0.015 * RATE), 0.09, 0.18)
	_thud(buf, int(0.11 * RATE), 140.0, 0.3, 30.0)
	_click(buf, int(0.11 * RATE), 820.0, 0.75)
	return _wav(buf)

# The ejector stroked: the star driving the spent cases out, aluminium sliding
# on steel and knocking together as they go.
static func _make_gl_eject() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.35))
	_click(buf, 0, 1900.0, 0.35)
	_scrape(buf, int(0.01 * RATE), 0.12, 0.22)
	for k in 4:
		_click(buf, int((0.05 + float(k) * 0.03 + _rng.randf_range(0.0, 0.012)) * RATE), _rng.randf_range(1100.0, 1700.0), _rng.randf_range(0.2, 0.32))
	return _wav(buf)

# A round pushed home: the case sliding up the chamber and seating with a
# hollow knock.
static func _make_gl_load() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.25))
	_scrape(buf, 0, 0.06, 0.12)
	_thud(buf, int(0.06 * RATE), 210.0, 0.35, 34.0)
	_click(buf, int(0.06 * RATE), 1250.0, 0.55)
	return _wav(buf)

# The cylinder flicked shut: the crane slamming home and the latch snapping
# over it, the whole frame taking the knock.
static func _make_gl_close() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * 0.35))
	_scrape(buf, 0, 0.03, 0.14)
	_thud(buf, int(0.03 * RATE), 120.0, 0.42, 26.0)
	_click(buf, int(0.03 * RATE), 700.0, 1.0)
	_click(buf, int(0.042 * RATE), 2100.0, 0.45)
	_click(buf, int(0.1 * RATE), 1650.0, 0.25)
	return _wav(buf)

# A fat aluminium case landing: a hollow clonk with a dull ring, much lower
# and shorter than brass.
static func _make_gl_case() -> AudioStreamWAV:
	var n := int(RATE * 0.25)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var parts := [[920.0, 1.0, 26.0], [1460.0, 0.7, 34.0], [2310.0, 0.45, 46.0], [3240.0, 0.3, 60.0], [300.0, 0.6, 40.0]]
	for i in n:
		var t := float(i) / RATE
		var v := _rng.randf_range(-1.0, 1.0) * exp(-t * 600.0) * 0.5
		for p in parts:
			v += sin(TAU * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]))
		buf[i] = v * 0.3
	return _wav(buf)

# ---- gore and incoming fire ----

# A round going into a body: a short wet slap, a dull meaty thud under it, and a
# little spatter after.
static func _make_flesh() -> AudioStreamWAV:
	var n := int(RATE * 0.22)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += 0.35 * (noise - lp)
		lp2 += 0.08 * (noise - lp2)
		var slap := lp * exp(-t * 55.0) * 0.8
		var thud := sin(TAU * lerpf(150.0, 70.0, clampf(t / 0.05, 0.0, 1.0)) * t) * exp(-t * 30.0) * 0.6
		var wet := lp2 * exp(-t * 18.0) * 1.4 * (0.6 + 0.4 * sin(TAU * 41.0 * t))
		buf[i] = tanh((slap + thud + wet) * 1.6) * 0.8
	return _wav(buf)

# A body coming apart: a heavy wet burst, bone snapping inside it, and the
# pieces slapping down around after.
static func _make_gib() -> AudioStreamWAV:
	var n := int(RATE * 0.7)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += 0.3 * (noise - lp)
		lp2 += 0.06 * (noise - lp2)
		var burst := lp * exp(-t * 16.0) * 0.9
		var body := sin(TAU * lerpf(110.0, 48.0, clampf(t / 0.12, 0.0, 1.0)) * t) * exp(-t * 11.0) * 0.8
		var squelch := lp2 * exp(-t * 6.0) * 1.6 * (0.5 + 0.5 * sin(TAU * 13.0 * t))
		buf[i] = tanh((burst + body + squelch) * 1.7) * 0.85
	_click(buf, int(0.012 * RATE), 1900.0, 0.35)
	_click(buf, int(0.03 * RATE), 1300.0, 0.28)
	for k in 5:
		var at := int((0.22 + float(k) * 0.07 + _rng.randf_range(0.0, 0.04)) * RATE)
		_thud(buf, at, _rng.randf_range(140.0, 220.0), 0.18, 40.0)
	return _wav(buf)

# A shell coming in: a falling whistle, the pitch dropping and the air tearing
# louder as it nears, cut off at the end (the blast is its own sound).
static func _make_whistle() -> AudioStreamWAV:
	var n := int(RATE * 1.6)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / 1.6
		var f := lerpf(1650.0, 520.0, u * u)
		ph += TAU * f / RATE
		lp += 0.25 * (_rng.randf_range(-1.0, 1.0) - lp)
		var env := smoothstep(0.0, 0.25, u) * (0.35 + 0.65 * u) * (1.0 - smoothstep(0.94, 1.0, u))
		buf[i] = (sin(ph) * 0.55 + sin(ph * 2.01) * 0.12 + lp * 0.5) * env * 0.6
	return _wav(buf)

# ---- the hunter-killer drone's own family: its gun, the lock tone, the fans,
# rounds off its armour, its systems failing and the crash (nothing vocal: it
# is a machine) ----

# A crackle's single pop: a few milliseconds of snapping noise.
static func _pop(buf: PackedFloat32Array, start: int, amp: float) -> void:
	for j in int(RATE * 0.004):
		var idx := start + j
		if idx < 0 or idx >= buf.size():
			break
		buf[idx] += _rng.randf_range(-1.0, 1.0) * amp * exp(-float(j) / RATE * 1400.0)

# The hunter-killer's rotary: a short hard crack of a light cannon, a thump
# under it, the clack of the action, a ring off the barrels.
static func _make_drone_shot() -> AudioStreamWAV:
	var n := int(RATE * 0.28)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += 0.3 * (noise - lp)
		var crack := noise * exp(-t * 90.0) * 0.9 + lp * exp(-t * 26.0) * 1.2
		var thump := sin(TAU * lerpf(150.0, 60.0, clampf(t / 0.05, 0.0, 1.0)) * t) * exp(-t * 34.0) * 0.8
		var ring := (sin(TAU * 1730.0 * t) + 0.6 * sin(TAU * 2910.0 * t)) * exp(-t * 60.0) * 0.12
		buf[i] = crack + thump + ring
	_pop(buf, int(0.018 * RATE), 0.5)            # the action cycling
	_pop(buf, int(0.034 * RATE), 0.3)
	_norm(buf, 0.9)
	for i in n:
		buf[i] = tanh(buf[i] * 1.6) * 0.85
	return _wav(buf)

# The fans, as a seamless one-second loop: four ducted rotors each throbbing at
# its blade rate (a little apart, so they beat against each other), a motor
# whine over them, and the air they push. Pitched up and down live with the
# thrust.
static func _make_drone_rotor() -> AudioStreamWAV:
	var secs := 1.0
	var fade := int(RATE * 0.15)
	var n := int(RATE * secs) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lo := 0.0
	var mid := 0.0
	for i in n:
		var t := float(i) / RATE
		var buzz := 0.0
		for f: float in [86.0, 91.0, 97.0, 104.0]:
			var p := fmod(t * f, 1.0)
			buzz += pow(1.0 - p, 5.0) - 0.16
		var whine := sin(TAU * 1210.0 * t) * 0.05 + sin(TAU * 2420.0 * t) * 0.02 + sin(TAU * 615.0 * t) * 0.03
		var x := _rng.randf_range(-1.0, 1.0)
		lo += 0.03 * (x - lo)
		mid += 0.25 * (x - mid)
		buf[i] = buzz * 0.32 + whine + lo * 1.6 + (mid - lo) * 0.25
	var m := n - fade
	for i in fade:
		var u := float(i) / float(fade)
		buf[i] = buf[i] * u + buf[m + i] * (1.0 - u)
	buf.resize(m)
	_norm(buf, 0.75)
	var s := _wav(buf)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = m - 1
	return s

# A round off its armour: a hard bright ping (a few inharmonic partials off
# plate, gone in a moment) on a click.
static func _make_drone_hit() -> AudioStreamWAV:
	var n := int(RATE * 0.22)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var f0 := _rng.randf_range(0.95, 1.05)
	for i in n:
		var t := float(i) / RATE
		var ping := (sin(TAU * 1870.0 * f0 * t) * exp(-t * 26.0) + 0.7 * sin(TAU * 2960.0 * f0 * t) * exp(-t * 34.0)
			+ 0.45 * sin(TAU * 4420.0 * f0 * t) * exp(-t * 44.0) + 0.3 * sin(TAU * 6150.0 * f0 * t) * exp(-t * 60.0))
		buf[i] = ping * 0.5 + _rng.randf_range(-1.0, 1.0) * exp(-t * 300.0) * 0.6
	_norm(buf, 0.85)
	return _wav(buf)

# Shot down: its systems failing, a crackle of shorting electrics over the
# motors' whine falling away, sputtering as they cut in and out.
static func _make_drone_fail() -> AudioStreamWAV:
	var dur := 1.1
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		ph += lerpf(1250.0, 140.0, pow(u, 0.6)) / RATE
		var sput := 0.45 + 0.55 * _gate(sin(TAU * lerpf(9.0, 4.0, u) * t))
		var whine := (sin(TAU * ph) * 0.5 + (fmod(ph * 0.5, 1.0) * 2.0 - 1.0) * 0.25) * sput * (1.0 - u * 0.7)
		buf[i] = whine * 0.6 + _rng.randf_range(-1.0, 1.0) * exp(-t * 30.0) * 0.5
	for k in 26:
		var at := pow(_rng.randf(), 1.6) * 0.8
		_pop(buf, int(at * RATE), _rng.randf_range(0.2, 0.6) * (1.0 - at))
	_norm(buf, 0.9)
	return _wav(buf)

# On or off: a square gate from a wave.
static func _gate(v: float) -> float:
	return 1.0 if v > 0.0 else 0.0

# It hits the ground: the blast (a deep thump and a roar of noise), and metal
# coming down after it, clattering.
# ---- the drop pod ----
# A resonant band-pass step (two-pole, unity at the centre): returns the new
# output; the caller keeps [y1, y2] in `st`.
static func _bp(x: float, fc: float, r: float, st: PackedFloat32Array) -> float:
	var c := 2.0 * r * cos(TAU * fc / RATE)
	var y := x * (1.0 - r) * 2.0 * sin(TAU * fc / RATE) + c * st[0] - r * r * st[1]
	st[1] = st[0]
	st[0] = y
	return y

# The pod coming down out of orbit: a re-entry roar climbing in pitch and
# swelling as it nears, fire crackling in it, a thin shriek riding over the top.
# Ends at its loudest; the impact takes over from there.
static func _make_pod_fall() -> AudioStreamWAV:
	var dur := 3.6
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var lo := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var x := _rng.randf_range(-1.0, 1.0)
		var near := pow(u, 2.2)
		lo += 0.02 * (x - lo)
		var roar := _bp(x, lerpf(180.0, 760.0, near), 0.97, st) * 2.2 + _bp(x, lerpf(420.0, 1500.0, near), 0.95, st2) * 1.2
		ph += TAU * lerpf(520.0, 1350.0, near) * (1.0 + 0.012 * sin(TAU * 7.0 * t)) / RATE
		var shriek := sin(ph) * 0.12 * near
		var crackle := 0.0
		if _rng.randf() < 0.002 + 0.02 * near:
			crackle = _rng.randf_range(-1.0, 1.0) * 0.8
		buf[i] = (roar + lo * 6.0 + shriek + crackle) * (0.08 + 0.92 * near) * minf((dur - t) * 200.0, 1.0)
	_norm(buf, 0.85)
	return _wav(buf)

# The pod striking the ground: a sub boom with a pitch drop, the crunch of the
# ground giving, the hull ringing low and heavy, then debris rattling down and
# a long settling hiss of dust.
static func _make_pod_impact() -> AudioStreamWAV:
	var dur := 2.4
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lo := 0.0
	var mid := 0.0
	var parts := [[86.0, 1.0, 3.2], [173.0, 0.55, 4.5], [311.0, 0.35, 6.0], [467.0, 0.22, 8.0], [742.0, 0.12, 11.0]]
	var debris := []
	for k in 60:
		debris.append([pow(_rng.randf(), 1.7) * 1.6 + 0.1, _rng.randf_range(0.05, 0.35)])
	var dl := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		ph += TAU * (38.0 + 70.0 * exp(-t * 9.0)) / RATE
		var s := sin(ph) * exp(-t * 2.6) * 1.3                              # the boom
		lo += 0.06 * (x - lo)
		mid += 0.3 * (x - mid)
		s += (lo * 3.0 * exp(-t * 7.0) + mid * exp(-t * 16.0)) * 0.9      # the crunch
		var hull := 0.0
		for p in parts:
			hull += sin(TAU * float(p[0]) * t * (1.0 + 0.004 * sin(TAU * 3.0 * t))) * float(p[1]) * exp(-t * float(p[2]))
		s += hull * 0.32 * minf(t * 300.0, 1.0)                           # the hull ringing
		for dbr in debris:                                                # debris pattering down
			var lt := t - float(dbr[0])
			if lt >= 0.0 and lt < 0.01:
				dl += 0.4 * (x - dl)
				s += dl * exp(-lt * 500.0) * float(dbr[1])
		s += lo * 1.4 * exp(-t * 1.6) * minf(t * 4.0, 1.0)                # dust settling
		buf[i] = s * minf((dur - t) * 20.0, 1.0)
	_norm(buf, 0.95)
	return _wav(buf)

# The hatch: a hydraulic hiss, the motor whining as it drives, and the heavy
# clunk of it hitting its stop.
static func _make_pod_door() -> AudioStreamWAV:
	var dur := 1.5
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hp := 0.0
	var ph := 0.0
	var ph2 := 0.0
	var lo := 0.0
	var stop := 1.12
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		hp += 0.55 * (x - hp)
		var s := (x - hp) * 0.5 * exp(-t * 3.5) * minf(t * 60.0, 1.0)        # the hiss
		if t < stop:
			var f := lerpf(118.0, 168.0, t / stop)
			ph += TAU * f / RATE
			ph2 += TAU * f * 2.01 / RATE
			s += (sin(ph) * 0.35 + sin(ph2) * 0.2 + sin(ph * 3.0) * 0.08) * minf(t * 12.0, 1.0) * minf((stop - t) * 30.0, 1.0)
		else:
			var lt := t - stop
			lo += 0.08 * (x - lo)
			s += (sin(TAU * 62.0 * lt) * 1.1 + lo * 3.0) * exp(-lt * 14.0)  # the clunk
			s += sin(TAU * 341.0 * lt) * 0.25 * exp(-lt * 22.0)
		buf[i] = s * minf((dur - t) * 30.0, 1.0)
	_norm(buf, 0.85)
	return _wav(buf)

# The pod leaving: the motors lighting with a thud, then a thruster's roar
# that climbs away and fades into the sky.
static func _make_pod_launch() -> AudioStreamWAV:
	var dur := 4.5
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var lo := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lo += 0.05 * (x - lo)
		ph += TAU * (45.0 + 40.0 * exp(-t * 8.0)) / RATE
		var s := sin(ph) * exp(-t * 4.0) * 0.9                                # ignition
		var env := minf(t / 0.6, 1.0) * exp(-maxf(t - 1.2, 0.0) * 1.1)
		s += (lo * 4.0 + _bp(x, 900.0 - 300.0 * minf(t / dur, 1.0), 0.9, st) * 1.4) * env   # the roar
		if _rng.randf() < 0.006 * env:
			s += _rng.randf_range(-1.0, 1.0) * 0.5
		buf[i] = s * minf((dur - t) * 10.0, 1.0)
	_norm(buf, 0.85)
	return _wav(buf)

# Inside the pod as it climbs or falls: the hull shaking in a deep rumble, the
# frame creaking under it.
static func _make_pod_rumble() -> AudioStreamWAV:
	var dur := 3.2
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lo := 0.0
	var lo2 := 0.0
	var creaks := []
	for k in 5:
		creaks.append([_rng.randf_range(0.3, 2.6), _rng.randf_range(160.0, 320.0)])
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lo += 0.012 * (x - lo)
		lo2 += 0.06 * (x - lo2)
		var shake := 0.7 + 0.3 * sin(TAU * 5.3 * t) * sin(TAU * 1.7 * t)
		var s := (lo * 9.0 + lo2 * 1.2) * shake
		for c in creaks:
			var lt := t - float(c[0])
			if lt >= 0.0 and lt < 0.35:
				s += sin(TAU * float(c[1]) * lt * (1.0 + 0.3 * lt)) * sin(PI * lt / 0.35) * 0.12
		buf[i] = s * minf(t * 3.0, 1.0) * minf((dur - t) * 1.5, 1.0)
	_norm(buf, 0.85)
	return _wav(buf)

# Steam venting from the hull's seams once it has landed.
static func _make_pod_hiss() -> AudioStreamWAV:
	var dur := 1.2
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hp := 0.0
	var st := PackedFloat32Array([0.0, 0.0])
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		hp += 0.6 * (x - hp)
		buf[i] = ((x - hp) * 0.7 + _bp(x, 3200.0, 0.8, st) * 0.6) * minf(t * 40.0, 1.0) * exp(-t * 2.2)
	_norm(buf, 0.8)
	return _wav(buf)


# ---- Wynard: a grown soldier in heavy kit, a thermal greatsword, a stim rig ----

# His footfall: two metres of grafted muscle coming down in a boot, the grit
# under the sole, then the buckles and clips on him rattling a beat after.
static func _make_wyn_step() -> AudioStreamWAV:
	var dur := 0.42
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lo := 0.0
	var st := PackedFloat32Array([0.0, 0.0])
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		ph += TAU * (50.0 + 64.0 * exp(-t * 30.0)) / RATE
		var s := sin(ph) * exp(-t * 15.0) * 1.1
		lo += 0.25 * (x - lo)
		s += lo * exp(-t * 35.0) * 0.8
		var g := t - 0.035
		if g > 0.0:
			s += _bp(x, 3100.0, 0.97, st) * exp(-g * 28.0) * 0.55 * (0.6 + 0.4 * sin(TAU * 31.0 * g))
		buf[i] = s * minf((dur - t) * 30.0, 1.0)
	_norm(buf, 0.9)
	return _wav(buf)

# The greatsword through the air: a band of wind sweeping up and back down as
# the flat turns through it, and the weight of it underneath.
static func _make_wyn_whoosh() -> AudioStreamWAV:
	var dur := 0.55
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var x := _rng.randf_range(-1.0, 1.0)
		var env := pow(sin(PI * clampf(u * 1.12, 0.0, 1.0)), 2.0)
		var fc := 260.0 + 1300.0 * pow(sin(PI * u), 1.5)
		ph += TAU * (66.0 + 58.0 * u) / RATE
		var s := _bp(x, fc, 0.93, st) * 1.8 * (0.75 + 0.25 * sin(TAU * 17.0 * t))
		s += _bp(x, fc * 2.3, 0.9, st2) * 0.5
		s += sin(ph) * 0.4
		buf[i] = s * env
	_norm(buf, 0.9)
	return _wav(buf)

# A round off his ward: a hard bright ring, and the projector's electric snap
# under it, buzzing down as the field takes the hit.
static func _make_wyn_clang() -> AudioStreamWAV:
	var dur := 0.9
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var parts := [[1180.0, 1.0, 6.0], [2630.0, 0.7, 9.0], [4060.0, 0.5, 12.0], [5850.0, 0.35, 16.0], [7310.0, 0.2, 22.0]]
	var st := PackedFloat32Array([0.0, 0.0])
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		var s := x * exp(-t * 300.0) * 0.8
		for p in parts:
			s += sin(TAU * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2])) * 0.45
		var buzz := 1.0 if fposmod(t * 110.0, 1.0) < 0.5 else -1.0
		s += _bp(x, 2400.0 - 1600.0 * minf(t / 0.15, 1.0), 0.9, st) * 1.3 * exp(-t * 13.0) * (0.6 + 0.4 * buzz)
		buf[i] = s * minf((dur - t) * 20.0, 1.0)
	_norm(buf, 0.9)
	return _wav(buf)

# The blade driven into the floor: the boom, the crunch of what it broke, the
# steel ringing in his hands, chips of it pattering down.
static func _make_wyn_slam() -> AudioStreamWAV:
	var dur := 1.1
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lo := 0.0
	var mid := 0.0
	var dl := 0.0
	var ring := [[420.0, 0.5, 4.0], [1130.0, 0.35, 6.0], [2210.0, 0.22, 8.5]]
	var chips := []
	for k in 16:
		chips.append([0.05 + pow(_rng.randf(), 1.6) * 0.6, _rng.randf_range(0.1, 0.35)])
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		ph += TAU * (44.0 + 60.0 * exp(-t * 14.0)) / RATE
		var s := sin(ph) * exp(-t * 5.0) * 1.2
		lo += 0.05 * (x - lo)
		mid += 0.35 * (x - mid)
		s += (lo * 3.2 * exp(-t * 9.0) + mid * exp(-t * 22.0)) * 0.9
		for r in ring:
			s += sin(TAU * float(r[0]) * t) * float(r[1]) * exp(-t * float(r[2])) * minf(t * 500.0, 1.0)
		for c in chips:
			var lt := t - float(c[0])
			if lt >= 0.0 and lt < 0.008:
				dl += 0.45 * (x - dl)
				s += dl * exp(-lt * 600.0) * float(c[1])
		buf[i] = s * minf((dur - t) * 20.0, 1.0)
	_norm(buf, 0.95)
	return _wav(buf)

# The war cry when the stim hits (redone 2026-11-14: it was a falling groan,
# a beast's displeasure): a soldier's full-throated "RAAAH!". A pressed voice
# (a short open phase, and the hard closure that gives a shout its edge)
# through the formants of an open "ah", set off by a rolled R; the pitch comes
# up out of his chest and keeps on climbing as it swells, strained past itself
# (jitter, every other pulse weaker for the grit, breath through the glottis),
# until a glottal stop cuts it dead. Then one barked "HAH!", higher still. Two
# throats a hair apart for the size of him, his plate ringing as the arm is
# flung out, and the hall throwing it back. The braam under it is the low end.
static func _make_wyn_roar() -> AudioStreamWAV:
	var dur := 1.95
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	_war_cry(buf, 0.0, 1.0, 1.0, 1.0, 11)
	_war_cry(buf, 0.013, 0.993, 0.95, 0.55, 23)    # the second throat: a touch lower, a touch bigger
	for p in [[523.0, 0.07, 2.6], [1371.0, 0.05, 3.8], [2683.0, 0.03, 5.5], [4117.0, 0.016, 8.0]]:
		for i in int(RATE * 1.3):
			var t := float(i) / RATE
			buf[i] += sin(TAU * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2])) * minf(t * 400.0, 1.0)
	# the hall: three combs, darkened, under the dry voice, so the stop still cuts
	var wet := PackedFloat32Array()
	wet.resize(n)
	for dl in [0.041, 0.059, 0.083]:
		var d := int(RATE * dl)
		var y := PackedFloat32Array()
		y.resize(n)
		for i in n:
			y[i] = buf[i] + (0.6 * y[i - d] if i >= d else 0.0)
			wet[i] += y[i]
	var lo := 0.0
	for i in n:
		lo += 0.35 * (wet[i] - lo)
		buf[i] += lo * 0.07
	_dc_block(buf)
	_norm(buf, 1.0)
	for i in n:
		buf[i] = tanh(buf[i] * 2.2)      # bellowed: as loud as a throat goes, all of the way through
	_norm(buf, 0.92)
	return _wav(buf)

# One throat of the war cry into `buf`, `lag` s late, its pitch times `fm`, its
# formants times `fk` (a bigger throat sits lower), at `amp`. Made dry first and
# then driven by how hard he is pushing it, so the grit grows with the swell.
static func _war_cry(buf: PackedFloat32Array, lag: float, fm: float, fk: float, amp: float, seed: int) -> void:
	const CUT := 1.40          # the glottal stop
	const BARK := 1.49         # the "HAH!": its H...
	const BARK_V := 1.525      # ...its voice...
	const BARK_END := 1.71     # ...stopped dead too
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var m := int(BARK_END * RATE) + int(RATE * 0.03)
	var dry := PackedFloat32Array()
	dry.resize(m)
	var drv := PackedFloat32Array()
	drv.resize(m)
	var ph := 0.0
	var cyc_f := 1.0           # this glottal cycle's jitter...
	var cyc_a := 1.0           # ...and its strength
	var odd := false
	var g_prev := 0.0
	var drift := 0.0
	var chest := 0.0
	var co := PackedFloat32Array()     # per formant: a1, a2, gain, y1, y2, weight
	co.resize(24)
	var bws := [90.0, 110.0, 150.0, 220.0]
	var wts := [1.0, 1.2, 1.8, 1.5]
	for i in m:
		var t := float(i) / RATE
		var f0 := 0.0
		var voice := 0.0
		var breath := 0.0
		var open := 1.0            # the R opening into the "ah"
		var swell := 1.0
		if t < CUT:
			swell = smoothstep(0.03, 0.95, t)
			f0 = 112.0 + 50.0 * (1.0 - exp(-t / 0.11)) + 22.0 * smoothstep(0.3, 1.25, t) + 10.0 * smoothstep(1.15, 1.38, t)
			voice = smoothstep(0.0, 0.03, t) * (0.7 + 0.3 * swell) * (1.0 + 0.12 * smoothstep(1.2, 1.37, t)) * (1.0 - smoothstep(CUT - 0.012, CUT, t))
			# the rolled R: the tongue tapping shut three times as the cry opens
			voice *= lerpf(1.0, 0.25 + 0.75 * (0.5 - 0.5 * cos(TAU * 27.0 * t)), 1.0 - smoothstep(0.08, 0.14, t))
			open = smoothstep(0.03, 0.17, t)
			breath = (0.10 + 0.12 * swell) * (1.0 - smoothstep(CUT - 0.012, CUT, t))
			drv[i] = lerpf(1.0, 2.0, swell)
		elif t >= BARK:
			var tb := t - BARK
			var stop := 1.0 - smoothstep(BARK_END - BARK - 0.01, BARK_END - BARK, tb)
			f0 = 188.0 + 16.0 * smoothstep(0.035, 0.08, tb)
			voice = smoothstep(BARK_V - BARK, BARK_V - BARK + 0.008, tb) * 1.12 * stop
			breath = smoothstep(0.0, 0.006, tb) * lerpf(0.6, 0.15, smoothstep(BARK_V - BARK - 0.005, BARK_V - BARK + 0.01, tb)) * stop
			drv[i] = 2.2
		# the glottis: one cycle at a time, each a little off the last
		drift += (rng.randf_range(-1.0, 1.0) * 0.015 - drift) * 0.002
		var f := f0 * fm * cyc_f * (1.0 + drift)
		ph += f / RATE
		if ph >= 1.0:
			ph -= 1.0
			odd = not odd
			var strain := 0.4 + 0.6 * swell
			cyc_f = 1.0 + rng.randf_range(-0.022, 0.022) * strain + (0.012 if odd else -0.012) * strain
			cyc_a = (1.0 + rng.randf_range(-0.12, 0.12) * strain) * (1.0 - (0.32 * strain if odd else 0.0))
		var oq := lerpf(0.55, 0.36, swell)    # the louder, the more pressed: shut for longer, shut harder
		var tp := oq * 0.68
		var g := 0.0
		if ph < tp:
			g = 0.5 - 0.5 * cos(PI * ph / tp)
		elif ph < oq:
			g = cos(0.5 * PI * (ph - tp) / (oq - tp))
		var dg := (g - g_prev) * RATE / maxf(f, 60.0) * 0.18
		g_prev = g
		var src := (dg + (g - 0.35) * 0.3) * cyc_a * voice
		src += rng.randf_range(-1.0, 1.0) * breath * lerpf(1.0, 0.3 + 0.7 * g, clampf(voice * 3.0, 0.0, 1.0))
		if i % 32 == 0:
			var forms := [790.0, 1260.0, 2600.0, 3450.0]
			if t < CUT:
				forms = [lerpf(430.0, 700.0, open) + 60.0 * swell, lerpf(1080.0, 1180.0, open) + 40.0 * swell, lerpf(1650.0, 2500.0, open), 3350.0]
			for j in 4:
				var r := exp(-PI * float(bws[j]) / RATE)
				co[j * 6] = 2.0 * r * cos(TAU * float(forms[j]) * fk / RATE)
				co[j * 6 + 1] = -r * r
				co[j * 6 + 2] = 1.0 - r
				co[j * 6 + 5] = float(wts[j])
		var y := 0.0
		for j in 4:
			var b := j * 6
			var o := co[b] * co[b + 3] + co[b + 1] * co[b + 4] + co[b + 2] * src
			co[b + 4] = co[b + 3]
			co[b + 3] = o
			y += o * co[b + 5]
		chest += 0.04 * (src - chest)      # the chest under it: the fundamental, whole
		dry[i] = y + chest * 0.6
	var peak := 0.001
	for v in dry:
		peak = maxf(peak, absf(v))
	var i0 := int(lag * RATE)
	var hiss := 0.0
	for i in m:
		var k := i0 + i
		if k >= buf.size():
			break
		var d := maxf(drv[i], 1.0)
		hiss += 0.55 * (tanh(dry[i] / peak * d) / tanh(d) - hiss)    # driven, and the fizz taken off the top
		buf[k] += hiss * amp

# The stim going in: the injector's hard click and a pneumatic hiss.
static func _make_wyn_stim() -> AudioStreamWAV:
	var dur := 0.6
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hp := 0.0
	var st := PackedFloat32Array([0.0, 0.0])
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		hp += 0.5 * (x - hp)
		var s := (x - hp) * exp(-t * 900.0) * 1.6
		var g := t - 0.02
		if g > 0.0:
			s += ((x - hp) * 0.6 + _bp(x, 5200.0 - 2400.0 * minf(g / 0.4, 1.0), 0.85, st) * 0.7) * minf(g * 60.0, 1.0) * exp(-g * 5.5)
		buf[i] = s * minf((dur - t) * 30.0, 1.0)
	_norm(buf, 0.85)
	return _wav(buf)

# The fissure tearing along the floor: a deep rumble, rock cracking in it.
static func _make_wyn_quake() -> AudioStreamWAV:
	var dur := 1.3
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lo := 0.0
	var lo2 := 0.0
	var st := PackedFloat32Array([0.0, 0.0])
	var cracks := []
	for k in 22:
		cracks.append([pow(_rng.randf(), 1.3), _rng.randf_range(0.3, 1.0)])
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lo += 0.02 * (x - lo)
		lo2 += 0.02 * (lo - lo2)
		var env := minf(t / 0.05, 1.0) * exp(-t * 2.4)
		var s := lo2 * 14.0 * env + sin(TAU * 38.0 * t) * 0.35 * env
		var k := 0.0
		for c in cracks:
			var lt := t - float(c[0])
			if lt >= 0.0 and lt < 0.02:
				k += x * exp(-lt * 260.0) * float(c[1])
		s += _bp(k, 1800.0, 0.9, st) * 2.2
		buf[i] = s * minf((dur - t) * 20.0, 1.0)
	_norm(buf, 0.92)
	return _wav(buf)

# The wind-up: the edge heating, a whine climbing with a buzz in it and a band
# of air rising under it, cut off dead as he goes.
static func _make_wyn_charge() -> AudioStreamWAV:
	var dur := 1.0
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var ph2 := 0.0
	var st := PackedFloat32Array([0.0, 0.0])
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var x := _rng.randf_range(-1.0, 1.0)
		var f := 180.0 * pow(5.0, u)
		ph += f / RATE
		ph2 += f * 0.5 / RATE
		var tone := sin(TAU * ph) * 0.6 + (2.0 * fposmod(ph, 1.0) - 1.0) * 0.25 + sin(TAU * ph2) * 0.3
		tone *= 0.75 + 0.25 * sin(TAU * 60.0 * t)
		var air := _bp(x, lerpf(400.0, 3000.0, u * u), 0.92, st) * 1.2
		buf[i] = (tone + air) * pow(u, 1.4) * minf((dur - t) * 60.0, 1.0)
	_norm(buf, 0.85)
	return _wav(buf)

# His entrance, and the stim: a wall of detuned brass-synth on A with its fifth,
# the filter thrown open on the hit and closing slowly, a sub under all of it.
static func _make_wyn_braam() -> AudioStreamWAV:
	var dur := 2.6
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var voices := [[55.0 * 0.995, 1.0], [55.0, 1.0], [55.0 * 1.006, 1.0], [110.0, 0.7], [110.0 * 1.004, 0.7], [82.41, 0.5], [164.81, 0.3]]
	var phs := PackedFloat32Array()
	phs.resize(voices.size())
	for k in phs.size():
		phs[k] = _rng.randf()
	var l1 := 0.0
	var l2 := 0.0
	var lo := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		var s := 0.0
		for k in voices.size():
			phs[k] = fposmod(phs[k] + float(voices[k][0]) / RATE, 1.0)
			s += (2.0 * phs[k] - 1.0) * float(voices[k][1])
		var fc := 420.0 + 1700.0 * minf(t / 0.12, 1.0) * exp(-maxf(0.0, t - 0.12) * 1.6)
		var a := 1.0 - exp(-TAU * fc / RATE)
		l1 += a * (s - l1)
		l2 += a * (l1 - l2)
		var v := tanh(l2 * 0.5) * 1.2 + sin(TAU * 55.0 * t) * 0.6
		lo += 0.08 * (x - lo)
		v += lo * 2.0 * exp(-t * 18.0)
		buf[i] = v * minf(t / 0.02, 1.0) * exp(-t * 0.9) * minf((dur - t) * 4.0, 1.0)
	_norm(buf, 0.95)
	return _wav(buf)

static func _make_drone_crash() -> AudioStreamWAV:
	var dur := 1.4
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lp += 0.06 * (x - lp)
		var boom := lp * exp(-t * 4.0) * 3.0 * smoothstep(0.0, 0.01, t)
		var thump := sin(TAU * lerpf(70.0, 38.0, clampf(t / 0.2, 0.0, 1.0)) * t) * exp(-t * 7.0) * 0.9
		buf[i] = boom + thump + x * exp(-t * 18.0) * 0.4
	for k in 12:
		var at := 0.12 + pow(_rng.randf(), 1.4) * 0.9
		var s0 := int(at * RATE)
		var f := _rng.randf_range(900.0, 3200.0)
		var amp := _rng.randf_range(0.08, 0.22) * (1.2 - at)
		for j in int(0.12 * RATE):
			var t := float(j) / RATE
			if s0 + j < n:
				buf[s0 + j] += (sin(TAU * f * t) + 0.6 * sin(TAU * f * 1.53 * t)) * exp(-t * 40.0) * amp
	_norm(buf, 0.95)
	for i in n:
		buf[i] = tanh(buf[i] * 1.3) * 0.9
	return _wav(buf)

# Rain on glass, heard from just outside it: the steady hiss of a downpour, the
# patter of drops striking near, and a low gusting under it.
# The storm's wind (weather.gd): a loop of moving air, a low roar under it and
# a high moan riding on top, rising and falling in gusts, folded so it has no seam.
static func _make_wind() -> AudioStreamWAV:
	var secs := 10.0
	var fade := int(RATE * 0.5)
	var n := int(RATE * secs) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7341
	var lo := 0.0
	var lo2 := 0.0
	var bp_a := 0.0
	var bp_b := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.006 * (x - lo)
		lo2 += 0.02 * (lo - lo2)
		var gust := 0.55 + 0.45 * sin(TAU * t / secs * 3.0 + 1.3 * sin(TAU * t / secs * 2.0))
		# the moan: a resonance gliding between 300 and 700 Hz
		var f := 300.0 + 400.0 * (0.5 + 0.5 * sin(TAU * t / secs * 2.0 + 0.7))
		var w := TAU * f / RATE
		var q := 0.04
		bp_a += w * bp_b
		bp_b += w * (x * 0.4 - bp_a - q * bp_b)
		bp_b *= 0.997
		buf[i] = lo2 * 5.0 * (0.4 + 0.6 * gust) + bp_a * 0.05 * gust * gust
	var m := n - fade
	for i in fade:
		var u := float(i) / float(fade)
		buf[i] = buf[i] * u + buf[m + i] * (1.0 - u)
	buf.resize(m)
	_norm(buf, 0.7)
	var s := _wav(buf)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = m - 1
	return s

# Driven snow (weather.gd, the Homestead's storm): no rain's patter, but the
# dry hiss of ice on the wind, sifting and seething in gusts, with the fine
# rattle of grains against your hood, and under it the dull buffet of the air
# itself. A loop, folded so it has no seam.
static func _make_snow() -> AudioStreamWAV:
	var secs := 9.0
	var fade := int(RATE * 0.5)
	var n := int(RATE * secs) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9173
	var lp := 0.0          # (what is taken out of the hiss: everything low)
	var lp2 := 0.0
	var top := 0.0         # (and the very top smoothed, so it sifts rather than spits)
	var flut := 0.0        # the seethe: the hiss's own quick, uneven swell
	var buff := 0.0        # the air's buffet, low
	var buff2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lp += 0.22 * (x - lp)
		lp2 += 0.22 * (lp - lp2)
		top += 0.6 * ((x - lp2) - top)
		flut += 0.0025 * (rng.randf_range(0.0, 2.0) - flut)
		buff += 0.0035 * (x - buff)
		buff2 += 0.012 * (buff - buff2)
		var gust := 0.55 + 0.45 * sin(TAU * t / secs * 2.0 + 1.6 * sin(TAU * t / secs * 3.0 + 0.4))
		var squall := 0.5 + 0.5 * sin(TAU * t / secs * 5.0 + 2.0 * sin(TAU * t / secs))
		buf[i] = top * 0.5 * (0.35 + 0.65 * gust) * (0.55 + 0.45 * flut) * (0.75 + 0.25 * squall) + buff2 * 4.5 * gust
	# the grains: thousands of tiny ticks, more of them in the gusts
	for k in int(secs * 420.0):
		var s0 := rng.randi_range(0, n - 1)
		var tg := float(s0) / RATE
		var g := 0.55 + 0.45 * sin(TAU * tg / secs * 2.0 + 1.6 * sin(TAU * tg / secs * 3.0 + 0.4))
		if rng.randf() > g:
			continue
		var f0 := rng.randf_range(5200.0, 9500.0)
		var amp := rng.randf_range(0.006, 0.03)
		for j in int(0.004 * RATE):
			var tt := float(j) / RATE
			buf[(s0 + j) % n] += sin(TAU * f0 * tt) * exp(-tt * 1400.0) * amp
	var m := n - fade
	for i in fade:
		var u := float(i) / float(fade)
		buf[i] = buf[i] * u + buf[m + i] * (1.0 - u)
	buf.resize(m)
	_norm(buf, 0.7)
	var s := _wav(buf)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = m - 1
	return s

# Thunder (weather.gd): the crack of it, then the long roll, breaking up as it goes.
static func _make_thunder() -> AudioStreamWAV:
	var n := int(RATE * 4.2)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5513
	var lo := 0.0
	var lo2 := 0.0
	var bumps := []
	for k in 9:
		bumps.append([rng.randf_range(0.15, 3.2), rng.randf_range(0.5, 1.0)])
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.03 * (x - lo)
		lo2 += 0.08 * (lo - lo2)
		var roll := exp(-t * 0.9)
		for b in bumps:
			var dt := t - float(b[0])
			if dt > 0.0:
				roll += float(b[1]) * exp(-dt * 3.0) * (1.0 - exp(-dt * 40.0)) * 0.6
		var crack := x * exp(-t * 26.0) * 0.6
		buf[i] = lo2 * roll * 3.2 + crack
	_norm(buf, 0.85)
	return _wav(buf)

static func _make_rain() -> AudioStreamWAV:
	var secs := 8.0
	var fade := int(RATE * 0.4)
	var n := int(RATE * secs) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3131
	var lo := 0.0
	var hp := 0.0
	var bp := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.004 * (x - lo)
		bp += 0.35 * (x - bp)
		hp = bp - lo
		var gust := 0.6 + 0.4 * sin(TAU * t / secs * 2.0 + sin(TAU * t / secs) * 1.5)
		buf[i] = hp * 0.32 * (0.8 + 0.2 * gust) + lo * 2.2 * gust
	for k in int(secs * 70.0):
		var s0 := rng.randi_range(0, n - 1)
		var f0 := rng.randf_range(1800.0, 5200.0)
		var amp := rng.randf_range(0.02, 0.09)
		for j in int(0.012 * RATE):
			var tt := float(j) / RATE
			buf[(s0 + j) % n] += sin(TAU * f0 * tt) * exp(-tt * 420.0) * amp
	# fold the tail over the head so the loop has no seam
	var m := n - fade
	for i in fade:
		var u := float(i) / float(fade)
		buf[i] = buf[i] * u + buf[m + i] * (1.0 - u)
	buf.resize(m)
	_norm(buf, 0.7)
	var s := _wav(buf)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = m - 1
	return s

# The shore: the sea breaking on the beach, three waves to the loop, each
# drawing up out of the distant roar into a crash and running back down the
# sand in a long hiss; under it all the surf further off; and gulls, twice.
static func _make_surf() -> AudioStreamWAV:
	var secs := 12.0
	var fade := int(RATE * 0.4)
	var n := int(RATE * secs) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2121
	var lo := 0.0
	var mid := 0.0
	var breaks := [0.4, 4.6, 8.3]
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.012 * (x - lo)
		mid += 0.2 * (x - mid)
		var crash := 0.0
		var wash := 0.0
		for b: float in breaks:
			var d := fposmod(t - b, secs)
			crash += smoothstep(0.0, 0.9, d) if d < 0.9 else exp(-(d - 0.9) * 1.6)
			if d > 1.1:
				wash += smoothstep(1.1, 1.8, d) * exp(-(d - 1.8) * 0.75) if d > 1.8 else smoothstep(1.1, 1.8, d)
		buf[i] = lo * (2.2 + crash * 2.6) + (mid - lo) * crash * 0.75 + (x - mid) * wash * 0.16
	# the gulls: a falling cry, three times over
	for g: Array in [[3.0, 1.0], [9.7, 0.8]]:
		for c in 3:
			var s0 := int((float(g[0]) + float(c) * 0.34) * RATE)
			var dur := 0.26
			var ph := 0.0
			for j in int(dur * RATE):
				var t := float(j) / RATE
				var f := lerpf(2300.0, 1500.0, pow(t / dur, 0.7)) * float(g[1])
				ph += TAU * f / RATE
				var env := sin(PI * t / dur) * (0.7 + 0.3 * sin(TAU * 38.0 * t))
				buf[(s0 + j) % n] += (sin(ph) + 0.45 * sin(ph * 2.0) + 0.2 * sin(ph * 3.0)) * env * 0.05
	# fold the tail over the head so the loop has no seam
	var m := n - fade
	for i in fade:
		var u := float(i) / float(fade)
		buf[i] = buf[i] * u + buf[m + i] * (1.0 - u)
	buf.resize(m)
	_norm(buf, 0.7)
	var s := _wav(buf)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = m - 1
	return s

# The swamp itself, as a seamless eight-second loop: a high drone of insects
# beating in the heat, a cicada's pulsing rasp coming and going, two frogs
# calling to each other at different pitches, bubbles rising out of the mud
# and drips, and under it all a low murmur of air.
static func _make_swamp() -> AudioStreamWAV:
	var secs := 8.0
	var fade := int(RATE * 0.3)
	var n := int(RATE * secs) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1313
	var y1 := 0.0
	var y2 := 0.0
	var c1 := 0.0
	var c2 := 0.0
	var lp := 0.0
	var r := 0.985
	var w := TAU * 4600.0 / RATE
	var wc := TAU * 6800.0 / RATE
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		var y := x * (1.0 - r) * 4.0 + 2.0 * r * cos(w) * y1 - r * r * y2
		y2 = y1
		y1 = y
		var drone := y * (0.6 + 0.4 * sin(TAU * 27.0 * t)) * (0.7 + 0.3 * sin(TAU * t / secs * 2.0))
		var cc := x * (1.0 - r) * 4.0 + 2.0 * r * cos(wc) * c1 - r * r * c2
		c2 = c1
		c1 = cc
		var pulse := pow(maxf(0.0, sin(TAU * 4.5 * t)), 6.0) * smoothstep(0.0, 1.0, sin(TAU * t / secs) * 0.5 + 0.5)
		lp += 0.01 * (x - lp)
		buf[i] = drone * 0.5 + cc * pulse * 0.6 + lp * 0.8
	# the frogs: low throaty croaks, pulse-trains of a tone
	for e in [[0.4, 150.0, 0.32], [0.75, 150.0, 0.2], [2.1, 215.0, 0.28], [3.3, 150.0, 0.3], [3.62, 150.0, 0.18],
			[4.8, 205.0, 0.26], [5.9, 150.0, 0.34], [6.9, 220.0, 0.22], [7.15, 220.0, 0.16]]:
		var s0 := int(float(e[0]) * RATE)
		var f: float = e[1]
		var dur: float = e[2]
		var rate := f * 0.17
		for j in int(dur * RATE):
			var t := float(j) / RATE
			var env := sin(PI * t / dur) * pow(maxf(0.0, sin(TAU * rate * t)), 2.0)
			var v := (sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.0 * t) + 0.25 * sin(TAU * f * 3.1 * t)) * env * 0.22
			buf[(s0 + j) % n] += v
	# bubbles out of the mud, and drips
	for k in 7:
		var s0 := rng.randi_range(0, n - 1)
		var f0 := rng.randf_range(220.0, 420.0)
		for j in int(0.09 * RATE):
			var t := float(j) / RATE
			buf[(s0 + j) % n] += sin(TAU * (f0 + 2600.0 * t) * t) * exp(-t * 40.0) * 0.16
	for k in 9:
		var s0 := rng.randi_range(0, n - 1)
		var f0 := rng.randf_range(1400.0, 2600.0)
		for j in int(0.05 * RATE):
			var t := float(j) / RATE
			buf[(s0 + j) % n] += sin(TAU * f0 * t * (1.0 + 0.3 * exp(-t * 120.0))) * exp(-t * 90.0) * 0.08
	# fold the tail over the head so the loop has no seam
	var m := n - fade
	for i in fade:
		var u := float(i) / float(fade)
		buf[i] = buf[i] * u + buf[m + i] * (1.0 - u)
	buf.resize(m)
	_norm(buf, 0.7)
	var s := _wav(buf)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = m - 1
	return s

# The Bad Man's cry of despair, when a swat breaks his charge and something
# goes out of him: the scream's own throats, but hollow now. It cracks high
# and slides down and down for three seconds, breaking into sobs, the vowel
# sinking from an open "aah" to a moaning "ooh", breath in it, and a little
# of the dark answering it back.
static func _make_despair() -> AudioStreamWAV:
	var dur := 3.0
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ratios := [1.0, 1.009, 0.992]
	var gains := [0.9, 0.75, 0.7]
	var ph := [0.0, 0.37, 0.71]
	var jit := 0.0
	var lo1 := 0.0
	var bd1 := 0.0
	var lo2 := 0.0
	var bd2 := 0.0
	var br := 0.0
	var sob_ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		# the pitch: a crack up, then the long fall, catching on each sob
		jit = lerpf(jit, _rng.randf_range(-1.0, 1.0), 0.003)
		var f0 := lerpf(640.0, 150.0, pow(u, 0.7)) * (1.0 + 0.18 * exp(-t * 12.0))
		sob_ph += (2.6 + 1.2 * sin(TAU * 0.7 * t)) / RATE
		var sob := 0.5 + 0.5 * sin(TAU * sob_ph)
		f0 *= 1.0 - 0.06 * (1.0 - sob) + jit * 0.03 + sin(TAU * 5.2 * t) * 0.035
		var v := 0.0
		for k in 3:
			var p: float = float(ph[k]) + f0 * float(ratios[k]) / RATE
			p -= floorf(p)
			ph[k] = p
			v += (2.0 * p - 1.0) * float(gains[k])
		# the vowel sinking: formants gliding from AA toward OO
		var fa := 2.0 * sin(PI * lerpf(1050.0, 480.0, u) / RATE)
		var fb := 2.0 * sin(PI * lerpf(2500.0, 900.0, u) / RATE)
		lo1 += fa * bd1
		bd1 += fa * (v - lo1 - 0.25 * bd1)
		lo2 += fb * bd2
		bd2 += fb * (v - lo2 - 0.2 * bd2)
		var voice := bd1 * 0.9 + bd2 * 0.45 + v * 0.08
		br += 0.25 * (_rng.randf_range(-1.0, 1.0) - br)
		voice += br * 0.35 * (0.6 + 0.4 * (1.0 - sob))
		var env := smoothstep(0.0, 0.03, t) * (0.35 + 0.65 * pow(sob, 0.6)) * (1.0 - smoothstep(0.82, 1.0, u))
		buf[i] = tanh(voice * 0.3) * env
	# the dark answering: two late, soft echoes
	for d in [[0.19, 0.3], [0.41, 0.16]]:
		var off := int(float(d[0]) * RATE)
		for i in range(n - 1, off - 1, -1):
			buf[i] += buf[i - off] * float(d[1])
	_norm(buf, 0.9)
	return _wav(buf)

# THE BEHEMOTH, as a two-second seamless loop: a turbine hum you feel more
# than hear, four great lift fans thumping a little out of step with each
# other, the air they shove down, and a machine-shop whine riding over it.
static func _make_fortress_drone() -> AudioStreamWAV:
	var secs := 2.0
	var fade := int(RATE * 0.3)
	var n := int(RATE * secs) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lo := 0.0
	var lo2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var hum := sin(TAU * 41.0 * t + 0.3 * sin(TAU * 0.5 * t)) + sin(TAU * 82.0 * t) * 0.45 + sin(TAU * 123.0 * t) * 0.18
		var thump := 0.0
		for f: float in [6.2, 6.7, 7.1, 7.8]:
			thump += pow(1.0 - fmod(t * f, 1.0), 6.0)
		thump *= sin(TAU * 52.0 * t) * 0.55
		var x := _rng.randf_range(-1.0, 1.0)
		lo += 0.012 * (x - lo)
		lo2 += 0.06 * (x - lo2)
		var whine := sin(TAU * 310.0 * t + 2.0 * sin(TAU * 0.5 * t)) * 0.035 + sin(TAU * 620.0 * t) * 0.015
		buf[i] = hum * 0.42 + thump + lo * 4.0 + (lo2 - lo) * 0.35 + whine
	var m := n - fade
	for i in fade:
		var u := float(i) / float(fade)
		buf[i] = buf[i] * u + buf[m + i] * (1.0 - u)
	buf.resize(m)
	_norm(buf, 0.85)
	var s := _wav(buf)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = m - 1
	return s

# Its horn: a fog-horn the size of a building, a low chord of rough reeds that
# opens up as it swells, holds, and dies away over the map.
static func _make_fortress_horn() -> AudioStreamWAV:
	var dur := 3.4
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var voices := [[46.0, 1.0], [46.0 * 1.005, 0.9], [46.0 * 0.996, 0.9], [92.0, 0.6], [69.0, 0.55], [138.0, 0.3], [69.0 * 1.004, 0.4]]
	var phs := PackedFloat32Array()
	phs.resize(voices.size())
	for k in phs.size():
		phs[k] = _rng.randf()
	var l1 := 0.0
	var l2 := 0.0
	var lo := 0.0
	for i in n:
		var t := float(i) / RATE
		var vib := 1.0 + 0.004 * sin(TAU * 4.6 * t) * minf(t / 1.0, 1.0)
		var s := 0.0
		for k in voices.size():
			phs[k] = fposmod(phs[k] + float(voices[k][0]) * vib / RATE, 1.0)
			s += (2.0 * phs[k] - 1.0) * float(voices[k][1])
		var swell := smoothstep(0.0, 0.35, t)
		var fc := 180.0 + 900.0 * swell * (1.0 - 0.35 * smoothstep(1.2, 3.0, t))
		var a := 1.0 - exp(-TAU * fc / RATE)
		l1 += a * (s - l1)
		l2 += a * (l1 - l2)
		var x := _rng.randf_range(-1.0, 1.0)
		lo += 0.03 * (x - lo)
		var v := tanh(l2 * 0.6) * 1.1 + sin(TAU * 46.0 * t) * 0.5 + lo * 0.8
		var env := swell * (1.0 - smoothstep(2.3, dur, t))
		buf[i] = v * env
	_norm(buf, 0.95)
	return _wav(buf)

# THE MANGLER's groan: a throat that is not a throat. A low pulse with a stutter
# in it, through two vowel formants that drift, wet clicks and a gurgle under
# it, swelling and dying.
static func _make_mangler_groan() -> AudioStreamWAV:
	var dur := 1.9
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st1 := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var st3 := PackedFloat32Array([0.0, 0.0])
	var ph := 0.0
	var lo := 0.0
	for i in n:
		var t := float(i) / RATE
		var f0 := 52.0 + 10.0 * sin(TAU * 0.7 * t) + 6.0 * sin(TAU * 7.3 * t) + _rng.randf_range(-4.0, 4.0)
		ph += f0 / RATE
		var pulse := 0.0
		if ph >= 1.0:
			ph -= 1.0
			pulse = 1.0
		var x := _rng.randf_range(-1.0, 1.0)
		var src := pulse * 3.0 + x * 0.35
		var u := t / dur
		var v := _bp(src, lerpf(420.0, 560.0, u), 0.985, st1) * 1.4 + _bp(src, lerpf(780.0, 640.0, u), 0.98, st2) * 0.9
		lo += 0.02 * (x - lo)
		var gurgle := _bp(x, 160.0 + 60.0 * sin(TAU * 11.0 * t), 0.97, st3) * (0.5 + 0.5 * sin(TAU * 9.0 * t))
		var env := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(dur * 0.55, dur, t))
		buf[i] = (tanh(v * 1.5) + gurgle * 0.5 + lo * 2.0) * env
	for k in 9:
		var at := int(_rng.randf_range(0.1, dur - 0.1) * RATE)
		for j in int(RATE * 0.012):
			if at + j < n:
				buf[at + j] += _rng.randf_range(-1.0, 1.0) * 0.5 * exp(-float(j) / (RATE * 0.003))   # wet clicks
	_norm(buf, 0.9)
	return _wav(buf)

# Its screech, rearing to strike: a tearing scream sweeping up through
# resonances, a rattle of clicks under it.
static func _make_mangler_screech() -> AudioStreamWAV:
	var dur := 1.0
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st1 := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var st3 := PackedFloat32Array([0.0, 0.0])
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var f0 := lerpf(160.0, 340.0, smoothstep(0.0, 0.5, u)) * (1.0 + 0.04 * sin(TAU * 31.0 * t))
		ph = fposmod(ph + f0 / RATE, 1.0)
		var saw := 2.0 * ph - 1.0
		var x := _rng.randf_range(-1.0, 1.0)
		var src := saw * 0.7 + x * 0.6
		var v := _bp(src, lerpf(900.0, 2300.0, u), 0.96, st1) * 1.2 + _bp(src, lerpf(1800.0, 3400.0, u), 0.95, st2) * 0.7
		v += _bp(x, 3800.0, 0.9, st3) * 0.4 * (0.5 + 0.5 * sin(TAU * 43.0 * t))
		var env := smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.55, 1.0, u))
		buf[i] = tanh(v * 2.2) * env
	_norm(buf, 0.85)
	return _wav(buf)

# A footfall: a great weight put down on something wet.
static func _make_mangler_step() -> AudioStreamWAV:
	var dur := 0.6
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lo := 0.0
	var st := PackedFloat32Array([0.0, 0.0])
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lo += 0.05 * (x - lo)
		var thud := sin(TAU * lerpf(60.0, 34.0, clampf(t / 0.15, 0.0, 1.0)) * t) * exp(-t * 9.0)
		var squelch := _bp(x, 520.0 - 200.0 * t, 0.94, st) * exp(-maxf(0.0, t - 0.03) * 14.0) * smoothstep(0.0, 0.03, t)
		buf[i] = thud * 1.2 + lo * 2.5 * exp(-t * 12.0) + squelch * 0.6
	_norm(buf, 0.9)
	return _wav(buf)

# Its death: the groan breaking up into a long falling moan, the cords
# snapping, and the weight of it coming down.
static func _make_mangler_death() -> AudioStreamWAV:
	var dur := 2.8
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st1 := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var ph := 0.0
	var lo := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var f0 := lerpf(130.0, 38.0, smoothstep(0.0, 0.8, u)) * (1.0 + 0.06 * sin(TAU * 6.0 * t))
		ph = fposmod(ph + f0 / RATE, 1.0)
		var x := _rng.randf_range(-1.0, 1.0)
		var src := (2.0 * ph - 1.0) * 0.8 + x * 0.3
		var v := _bp(src, lerpf(700.0, 380.0, u), 0.98, st1) * 1.3 + _bp(src, lerpf(1300.0, 600.0, u), 0.97, st2) * 0.7
		lo += 0.03 * (x - lo)
		var fall := sin(TAU * 40.0 * t) * smoothstep(1.6, 1.7, t) * exp(-maxf(0.0, t - 1.7) * 5.0) * 1.4
		var env := smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(1.8, dur, t))
		buf[i] = tanh(v * 1.6) * env + lo * 3.0 * smoothstep(1.6, 1.7, t) * exp(-maxf(0.0, t - 1.7) * 4.0) + fall
	for k in 7:
		var at := int(_rng.randf_range(0.3, 1.6) * RATE)
		for j in int(RATE * 0.02):
			if at + j < n:
				buf[at + j] += _rng.randf_range(-1.0, 1.0) * 0.7 * exp(-float(j) / (RATE * 0.004))   # the cords snapping
	_norm(buf, 0.92)
	return _wav(buf)

# ---- the warden ----

# A round glancing off the ballistic plate: a hard tick, a bright steel ping
# that drops a little in pitch as it rings off (the ricochet), and a short
# tinny rattle of the plate on its straps. Short, because they come in strings.
static func _make_shield_ping() -> AudioStreamWAV:
	var dur := 0.42
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var base := _rng.randf_range(1850.0, 2350.0)
	var parts := [[1.0, 1.0, 16.0], [1.58, 0.6, 22.0], [2.37, 0.38, 30.0], [3.41, 0.22, 42.0]]
	var phs := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var st := PackedFloat32Array([0.0, 0.0])
	var hp := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		hp += 0.6 * (x - hp)
		var s := (x - hp) * exp(-t * 700.0) * 1.2                             # the tick
		var bend := 1.0 - 0.06 * minf(t / 0.25, 1.0)                           # the whine falls away
		for k in 4:
			var p: Array = parts[k]
			phs[k] += TAU * base * float(p[0]) * bend / RATE
			s += sin(phs[k]) * float(p[1]) * exp(-t * float(p[2])) * 0.5
		s += _bp(x, 900.0, 0.94, st) * exp(-t * 40.0) * 0.5                     # the plate rattling
		buf[i] = s * minf((dur - t) * 30.0, 1.0)
	_norm(buf, 0.8)
	return _wav(buf)

# The plate driven into you: a heavy padded thud, the steel booming behind it,
# the scuff of boots.
static func _make_shield_bash() -> AudioStreamWAV:
	var dur := 0.6
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lo := 0.0
	var st := PackedFloat32Array([0.0, 0.0])
	var ring := [[310.0, 0.5, 9.0], [742.0, 0.3, 13.0], [1290.0, 0.18, 18.0]]
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		ph += TAU * (70.0 + 90.0 * exp(-t * 30.0)) / RATE
		var s := sin(ph) * exp(-t * 14.0) * 1.3                                # the thud
		lo += 0.08 * (x - lo)
		s += lo * 2.2 * exp(-t * 25.0)
		for r in ring:                                                         # the plate booming
			s += sin(TAU * float(r[0]) * t) * float(r[1]) * exp(-t * float(r[2])) * 0.5
		s += _bp(x, 2600.0, 0.9, st) * exp(-pow((t - 0.02) / 0.02, 2.0)) * 0.6   # the clack of contact
		buf[i] = s * minf((dur - t) * 25.0, 1.0)
	_norm(buf, 0.9)
	return _wav(buf)

# The pin coming out of a grenade and the spoon flying: a ring of thin steel
# pulled through, a bright snap, and the spoon's ping as it springs free. The
# tell that something is about to come over the shield.
static func _make_nade_pin() -> AudioStreamWAV:
	var dur := 0.4
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var hp := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		hp += 0.5 * (x - hp)
		var s := 0.0
		if t < 0.07:
			s += _bp(x, 3800.0 + 9000.0 * t, 0.9, st) * 0.6 * smoothstep(0.0, 0.01, t)   # the pin drawn through
		var lt := t - 0.075
		if lt > 0.0:
			s += (x - hp) * exp(-lt * 900.0) * 1.3                                 # the snap
			s += sin(TAU * 3150.0 * lt) * exp(-lt * 22.0) * 0.35                   # the spoon ringing off
			s += sin(TAU * 4720.0 * lt) * exp(-lt * 30.0) * 0.2
		buf[i] = s * minf((dur - t) * 30.0, 1.0)
	_norm(buf, 0.75)
	return _wav(buf)

# A grenade landing and skittering: a dull iron knock on the ground and a
# short rattle as it hops on.
static func _make_nade_bounce() -> AudioStreamWAV:
	var dur := 0.3
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var ph := 0.0
	var f := _rng.randf_range(560.0, 700.0)
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		ph += TAU * f / RATE
		var s := sin(ph) * exp(-t * 38.0) * 0.7                                # the iron knock
		s += sin(ph * 2.71) * exp(-t * 55.0) * 0.3
		s += _bp(x, 1700.0, 0.85, st) * exp(-t * 90.0) * 1.1                    # the grit under it
		var lt := t - 0.11
		if lt > 0.0:
			s += sin(TAU * f * 1.1 * lt) * exp(-lt * 60.0) * 0.3                # the hop
		buf[i] = s * minf((dur - t) * 40.0, 1.0)
	_norm(buf, 0.8)
	return _wav(buf)

# ---- THE RAIN: a burned man's shape made over out of the storm. Water while he
# drifts, and nothing a round can find; ice and weight only in the moments he
# strikes. Halfway through, the rain turns and falls the wrong way ----

# A drop striking water, or a bubble breaking up through it: a plink chirping
# upward as the bubble under it closes. The lower it is, the longer it rings.
static func _drop(buf: PackedFloat32Array, start: int, freq: float, amp: float) -> void:
	var dec := 40.0 + freq * 0.05
	var k := exp(-dec / RATE)
	var e := amp
	var ph := 0.0
	for j in int(RATE * 4.0 / dec):
		var idx := start + j
		if idx < 0 or idx >= buf.size():
			break
		buf[idx] += sin(ph) * e
		ph += TAU * freq * (1.0 + float(j) / RATE * dec * 0.15) / RATE
		e *= k

# A sliver of ice breaking: a glassy tick, and two inharmonic partials ringing
# off it, the upper one dying first.
static func _shard(buf: PackedFloat32Array, start: int, freq: float, amp: float, decay := 60.0) -> void:
	var k := exp(-decay / RATE)
	var e := 1.0
	for j in int(RATE * 4.0 / decay):
		var idx := start + j
		if idx < 0 or idx >= buf.size():
			break
		var t := float(j) / RATE
		var s := sin(TAU * freq * t) * 0.6 + sin(TAU * freq * 2.43 * t) * 0.4 * e
		if j < 200:
			s += _rng.randf_range(-1.0, 1.0) * exp(-t * 1500.0) * 0.7
		buf[idx] += s * e * amp
		e *= k

# The rain turned over, as a seamless eight-second loop: the downpour's hiss
# with every drop in it played backwards, each one swelling up out of nothing,
# chirping as it rises, and cut off dead where it would have struck; and under
# it a hollow suction drawing upward through two bands of the noise, each
# climbing three octaves over the loop and fading out at the top as the other
# comes up from the bottom, so that it rises forever and never arrives.
static func _make_rain_up() -> AudioStreamWAV:
	var secs := 8.0
	var fade := int(RATE * 0.4)
	var n := int(RATE * secs) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1331
	var lo := 0.0
	var bp := 0.0
	var la := 0.0
	var ba := 0.0
	var lb := 0.0
	var bb := 0.0
	var fa := 0.0
	var fb := 0.0
	var wa := 0.0
	var wb := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		if i % 64 == 0:
			# the suction's two bands, half a loop apart, each climbing 220 Hz to
			# 1760 Hz; weighted by the sine and |cosine| of the one phase, so the
			# pair holds a single level all the way round
			var pa := fposmod(t / secs, 1.0)
			var pb := fposmod(pa + 0.5, 1.0)
			fa = 2.0 * sin(PI * 220.0 * pow(8.0, pa) / RATE)
			fb = 2.0 * sin(PI * 220.0 * pow(8.0, pb) / RATE)
			wa = sin(PI * pa)
			wb = sin(PI * pb)
		lo += 0.004 * (x - lo)
		bp += 0.35 * (x - bp)
		var gust := 0.6 + 0.4 * sin(TAU * t / secs * 2.0 + sin(TAU * t / secs) * 1.5)
		var bed := (bp - lo) * 0.2 * (0.8 + 0.2 * gust) + lo * 1.8 * gust
		la += fa * ba
		ba += fa * (x - la - 0.14 * ba)
		lb += fb * bb
		bb += fb * (x - lb - 0.14 * bb)
		buf[i] = bed + (ba * wa + bb * wb) * 0.16 * (0.8 + 0.2 * gust)
	# the drops, backwards: each one's decay run in reverse, so it swells in,
	# rising as it comes, and stops dead
	var w := int(0.03 * RATE)
	var g := exp(150.0 / RATE)
	for k in int(secs * 45.0):
		var s0 := rng.randi_range(0, n - 1)
		var f0 := rng.randf_range(1400.0, 4200.0)
		var amp := rng.randf_range(0.05, 0.16)
		var ph := 0.0
		var env := exp(-0.03 * 150.0)
		for j in w:
			ph += TAU * f0 * (0.8 + 0.5 * float(j) / float(w)) / RATE
			buf[(s0 + j) % n] += sin(ph) * env * minf(float(w - j) * 0.05, 1.0) * amp
			env *= g
	# fold the tail over the head so the loop has no seam
	var m := n - fade
	for i in fade:
		var u := float(i) / float(fade)
		buf[i] = buf[i] * u + buf[m + i] * (1.0 - u)
	buf.resize(m)
	_norm(buf, 0.7)
	var s := _wav(buf)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = m - 1
	return s

# His dart: no wind-up and no slowing, he is simply somewhere else. A wet,
# tearing whoosh at full force from the first sample, its band ripping down
# and shredding as it goes, the shove of the water he moved under it, and then
# nothing at all, cut dead.
static func _make_rain_dart() -> AudioStreamWAV:
	var dur := 0.22
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var ph := 0.0
	var rip := 1.0
	var cut_at := 0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var x := _rng.randf_range(-1.0, 1.0)
		if i >= cut_at:
			rip = _rng.randf_range(0.25, 1.0)                                    # the tear, coming away in strips
			cut_at = i + _rng.randi_range(40, 160)
		var s := _bp(x, lerpf(2800.0, 850.0, u), 0.86, st) * 2.0 * (0.4 + 0.6 * rip)
		s += _bp(x, 520.0 + 240.0 * sin(TAU * 29.0 * t), 0.93, st2) * 1.3        # the wet of it
		ph += TAU * lerpf(150.0, 70.0, u) / RATE
		s += sin(ph) * 0.45 * (1.0 - 0.5 * u)                                     # the water shoved aside
		s += x * exp(-t * 500.0) * 0.6                                            # no attack: it is simply there
		buf[i] = tanh(s * 1.1) * (1.0 - 0.25 * u) * minf((dur - t) * 400.0, 1.0)
	_norm(buf, 0.9)
	return _wav(buf)

# A twitch, the stop-motion jerk of him between darts: the dry crack of a
# joint that should not bend that way, a smaller one on its heels, and a wet
# edge to it, the water in him slapping as it catches up.
static func _make_rain_twitch() -> AudioStreamWAV:
	var dur := 0.08
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var hp := 0.0
	var ph := 0.0
	var f := _rng.randf_range(0.9, 1.12)
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		hp += 0.6 * (x - hp)
		var s := (x - hp) * exp(-t * 1300.0) * 1.5                                # the crack
		s += _bp(x, 2300.0 * f, 0.95, st) * exp(-t * 170.0) * 1.4                 # the knuckle of it
		var lt := t - 0.009
		if lt > 0.0:
			s += (x - hp) * exp(-lt * 1700.0) * 0.8                               # and again
			ph += TAU * lerpf(650.0, 1400.0, minf(lt / 0.03, 1.0)) * f / RATE
			s += sin(ph) * exp(-lt * 85.0) * 0.3                                  # the wet edge
			s += _bp(x, 640.0 * f, 0.93, st2) * exp(-lt * 70.0) * 0.7
		buf[i] = s * minf((dur - t) * 300.0, 1.0)
	_norm(buf, 0.8)
	return _wav(buf)

# He comes together to strike: water drawn in to him from everywhere at once,
# a hiss narrowing and climbing as it freezes, ice ticking through it faster
# and faster, and he sets with a wet crack.
static func _make_rain_solid() -> AudioStreamWAV:
	var dur := 0.5
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var st3 := PackedFloat32Array([0.0, 0.0])
	var hp := 0.0
	var ph := 0.0
	var tick := 0.0
	var form := 0.36
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		hp += 0.55 * (x - hp)
		var s := 0.0
		if t < form:
			var u := t / form
			s += _bp(x, lerpf(900.0, 4200.0, u * u), lerpf(0.8, 0.95, u), st) * 3.5 * pow(u, 1.5)   # drawn together
			if _rng.randf() < 0.0008 + 0.012 * u * u:
				tick = _rng.randf_range(0.4, 1.0)
			tick *= 0.9
			s += _bp(tick * x, 5600.0, 0.9, st2) * 2.5 * u                                         # freezing
		else:
			var lt := t - form
			s += (x - hp) * exp(-lt * 450.0) * 1.6                                                 # the crack
			ph += TAU * (60.0 + 110.0 * exp(-lt * 40.0)) / RATE
			s += sin(ph) * exp(-lt * 26.0) * 0.7
			s += _bp(x, 700.0 - 250.0 * minf(lt / 0.1, 1.0), 0.93, st3) * exp(-lt * 20.0) * 1.4      # the wet of it
			s += (sin(TAU * 3170.0 * lt) * 0.2 + sin(TAU * 4930.0 * lt) * 0.12) * exp(-lt * 28.0)    # and the ice, set
		buf[i] = s * minf((dur - t) * 30.0, 1.0)
	_norm(buf, 0.9)
	return _wav(buf)

# The tell for his slam: a deep, sucking draw, the water around him pulled up
# into him in a gurgling rush, and a groan rising out of the middle of it,
# held at the top.
static func _make_rain_tell_slam() -> AudioStreamWAV:
	var dur := 0.8
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var a := PackedFloat32Array([0.0, 0.0])
	var b := PackedFloat32Array([0.0, 0.0])
	var ph := 0.0
	var sub := 0.0
	var jit := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var x := _rng.randf_range(-1.0, 1.0)
		var draw := pow(u, 1.3)
		var s := _bp(x, lerpf(700.0, 2200.0, u), 0.9, st) * 2.6 * draw * (1.0 - 0.5 * smoothstep(0.6, 1.0, u))     # the draw
		s += _bp(x, 240.0 + 200.0 * u + 90.0 * sin(TAU * 13.0 * t), 0.97, st2) * 2.2 * draw * (0.55 + 0.45 * sin(TAU * 8.5 * t))   # the water, gurgling up
		sub += lerpf(30.0, 55.0, u) / RATE
		s += sin(TAU * sub) * 0.2 * draw                                                                       # the pull of it
		jit = (jit + _rng.randf_range(-1.0, 1.0) * 0.6) * 0.995
		ph += (62.0 + 18.0 * u + jit) / RATE
		var saw := 2.0 * fposmod(ph, 1.0) - 1.0
		var gr := _bp(saw, lerpf(420.0, 640.0, u), 0.985, a) + _bp(saw, 1050.0, 0.98, b) * 0.5
		s += tanh(gr * 4.0) * 0.8 * smoothstep(0.35, 0.85, u)                                                  # the groan
		buf[i] = s * minf((dur - t) * 60.0, 1.0)
	_dc_block(buf)
	_norm(buf, 0.9)
	return _wav(buf)

# The tell for his spear: ice climbing his arm. It crackles as it runs up him,
# creaks as it thickens, the creak climbing in pitch with it, and the point
# rings out sharp and glassy as it forms.
static func _make_rain_tell_spear() -> AudioStreamWAV:
	var dur := 0.72
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var cp := 0.0
	var jr := 1.0
	var tick := 0.0
	var form := 0.5
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		var s := 0.0
		if t < form:
			var u := t / form
			var rate := lerpf(30.0, 160.0, u) * jr
			cp += rate / RATE
			var pulse := -rate * 0.75 / RATE                                      # less their mean, or it leaks through as DC
			if cp >= 1.0:
				cp -= 1.0
				jr = _rng.randf_range(0.6, 1.4)                                       # stick and slip, never quite even
				pulse += _rng.randf_range(0.5, 1.0)
			s += _bp(pulse, 600.0 * pow(4.0, u), 0.985, st) * 40.0 * (0.3 + 0.7 * u)    # the creak, climbing
			if _rng.randf() < 0.002 + 0.02 * u:
				tick = _rng.randf_range(0.3, 1.0)
			tick *= 0.88
			s += _bp(tick * x, 4600.0 + 2400.0 * u, 0.88, st2) * 3.0 * (0.4 + 0.6 * u)   # the crackle running up
			s *= smoothstep(0.0, 0.05, t)
		else:
			var lt := t - form
			s += (sin(TAU * 2200.0 * lt) * 0.5 + sin(TAU * 6063.0 * lt) * 0.35 * exp(-lt * 6.0)
				+ sin(TAU * 11889.0 * lt) * 0.15 * exp(-lt * 14.0)) * exp(-lt * 12.0)       # the point, ringing like a bar of glass
			s += _rng.randf_range(-1.0, 1.0) * exp(-lt * 600.0) * 0.5
		buf[i] = s * minf((dur - t) * 25.0, 1.0)
	_norm(buf, 0.9)
	return _wav(buf)

# The spear rush: the ice point driven at you faster than he can be seen to
# move. A piercing shriek, two tones of it beating against each other and
# falling as it passes, a squeal of friction in the band around it, and the
# air torn open behind.
static func _make_rain_spear() -> AudioStreamWAV:
	var dur := 0.6
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var ph := 0.0
	var ph2 := 0.0
	var pl := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var x := _rng.randf_range(-1.0, 1.0)
		var env := smoothstep(0.0, 0.025, t) * exp(-maxf(0.0, t - 0.06) * 6.0)
		var f := lerpf(3900.0, 2100.0, pow(u, 0.6)) * (1.0 + 0.012 * sin(TAU * 41.0 * t))
		ph += TAU * f / RATE
		ph2 += TAU * f * 1.018 / RATE
		var s := sin(ph) * 0.5 + sin(ph2) * 0.4 + sin(ph * 1.51) * 0.12               # the shriek
		s += _bp(x, f * 0.98, 0.985, st2) * 2.2                                         # squealing
		s += _bp(x, lerpf(2800.0, 700.0, pow(u, 0.5)), 0.9, st) * 1.8                   # the air torn
		pl += TAU * lerpf(110.0, 55.0, u) / RATE
		s += sin(pl) * 0.35 * exp(-t * 8.0)
		buf[i] = tanh(s * env * 1.6) * minf((dur - t) * 30.0, 1.0)
	_norm(buf, 0.9)
	return _wav(buf)

# The tell for the barrage: columns of water jetting up off him into the sky.
# A geyser's roar building and climbing, three jets of it bursting up one on
# another's heels, spray hissing off the tops.
static func _make_rain_tell_barrage() -> AudioStreamWAV:
	var dur := 1.0
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var jets := [0.0, 0.2, 0.38]
	var jst := [PackedFloat32Array([0.0, 0.0]), PackedFloat32Array([0.0, 0.0]), PackedFloat32Array([0.0, 0.0])]
	var lo := 0.0
	var mid := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var x := _rng.randf_range(-1.0, 1.0)
		lo += 0.04 * (x - lo)
		mid += 0.3 * (x - mid)
		var rough := 0.75 + 0.25 * sin(TAU * (19.0 + 9.0 * u) * t + 2.0 * sin(TAU * 6.0 * t))
		var s := (lo * 3.0 + _bp(x, lerpf(300.0, 1100.0, u), 0.88, st) * 1.4) * rough * (0.35 + 0.65 * u)   # the roar building
		for k in 3:
			var lt := t - float(jets[k])
			if lt > 0.0 and lt < 0.6:
				var ju := lt / 0.6
				s += _bp(x, 500.0 * pow(5.0, ju), 0.9, jst[k]) * 2.0 * sin(PI * ju) * smoothstep(0.0, 0.04, lt)   # a jet bursting up
		s += (x - mid) * 0.35 * u * u                                                           # spray off the tops
		s += sin(TAU * 41.0 * t) * 0.3 * u
		buf[i] = s * smoothstep(0.0, 0.1, t) * minf((dur - t) * 12.0, 1.0)
	_norm(buf, 0.92)
	return _wav(buf)

# One of his shells bursting, heard over the blast itself: a hollow ball of
# ice shattering, the crack of it giving and the crunch, then a spray of
# shards ringing glassy and bright and thinning out as they come down.
static func _make_rain_shell() -> AudioStreamWAV:
	var dur := 0.7
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var hp := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		hp += 0.5 * (x - hp)
		var s := (x - hp) * exp(-t * 260.0) * 0.8                                 # the crack
		s += _bp(x, 3400.0, 0.82, st) * exp(-t * 16.0) * 0.9                       # the crunch of it giving
		buf[i] = s * minf((dur - t) * 20.0, 1.0)
	for k in 60:
		var at := pow(_rng.randf(), 1.6) * 0.5
		_shard(buf, int(at * RATE), _rng.randf_range(2200.0, 7400.0), _rng.randf_range(0.1, 0.4) * (1.0 - at), _rng.randf_range(40.0, 110.0))
	_norm(buf, 0.88)
	return _wav(buf)

# The tell for his summons: every puddle on the field boiling at once. Bubbles
# breaking all over it, thicker and thicker, and under them a drowned chorus,
# men groaning from under the water, muffled and out of tune with each other.
static func _make_rain_tell_summon() -> AudioStreamWAV:
	var dur := 1.2
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var f0s := [61.0, 73.5, 82.0, 97.0]
	var phs := PackedFloat32Array([0.0, 0.3, 0.55, 0.8])
	var a := PackedFloat32Array([0.0, 0.0])
	var b := PackedFloat32Array([0.0, 0.0])
	var c := PackedFloat32Array([0.0, 0.0])
	var mf := 0.0
	var lo := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var x := _rng.randf_range(-1.0, 1.0)
		var v := 0.0
		for k in 4:
			phs[k] = fposmod(phs[k] + float(f0s[k]) * (1.0 + 0.02 * sin(TAU * (0.9 + 0.4 * k) * t + k)) / RATE, 1.0)
			v += 2.0 * phs[k] - 1.0
		var ch := _bp(v, 380.0 + 40.0 * sin(TAU * 1.3 * t), 0.985, a) + _bp(v, 690.0, 0.98, b) * 0.6
		mf += 0.06 * (tanh(ch * 2.0) - mf)                                                 # heard from under the water
		var s := mf * 0.8 * (0.65 + 0.35 * sin(TAU * (6.0 + 3.0 * u) * t + 3.0 * sin(TAU * 2.1 * t)))
		lo += 0.03 * (x - lo)
		s += (_bp(x, 210.0 + 70.0 * sin(TAU * 7.0 * t), 0.96, c) * 1.6 + lo * 2.0) * u       # the boil
		buf[i] = s * smoothstep(0.0, 0.3, t) * minf((dur - t) * 10.0, 1.0)
	# the bubbles coming up through it, and bursting
	for k in 80:
		var at := pow(_rng.randf(), 0.6) * (dur - 0.1)
		_drop(buf, int(at * RATE), _rng.randf_range(160.0, 620.0), _rng.randf_range(0.1, 0.35) * (0.3 + 0.7 * at / dur))
	for k in 40:
		var at := pow(_rng.randf(), 0.7) * (dur - 0.1)
		_pop(buf, int(at * RATE), _rng.randf_range(0.05, 0.15) * (0.3 + 0.7 * at / dur))
	_dc_block(buf)
	_norm(buf, 0.9)
	return _wav(buf)

# His men coming up out of the water: the heave of it rising under them, a
# heavy splash as they break the surface, and the surge of it shed off them
# and pouring back down.
static func _make_rain_summon() -> AudioStreamWAV:
	var dur := 0.8
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var ph := 0.0
	var lo := 0.0
	var mid := 0.0
	var wob := 0.0
	var brk := 0.12
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lo += 0.05 * (x - lo)
		mid += 0.3 * (x - mid)
		wob += 0.002 * (x - wob)
		var s := 0.0
		if t < brk:
			var u := t / brk
			s += _bp(x, lerpf(250.0, 900.0, u), 0.92, st) * 2.0 * u * u + lo * 2.0 * u           # the heave
		else:
			var lt := t - brk
			ph += TAU * (40.0 + 50.0 * exp(-lt * 20.0)) / RATE
			s += sin(ph) * exp(-lt * 7.0) * 1.2 + lo * 3.0 * exp(-lt * 6.0)                     # the weight of them
			var churn := clampf(0.5 + wob * 28.0, 0.0, 1.0)
			s += ((mid - lo) * 1.5 + _bp(x, 1100.0 - 400.0 * minf(lt / 0.4, 1.0), 0.85, st2) * 1.4) * exp(-lt * 5.0) * smoothstep(0.0, 0.008, lt) * (0.5 + churn)   # the splash
			s += (x - mid) * 0.4 * exp(-lt * 10.0)
		buf[i] = tanh(s * 1.3) * minf((dur - t) * 20.0, 1.0)
	for k in 45:
		var at := 0.16 + pow(_rng.randf(), 1.4) * 0.55
		_drop(buf, int(at * RATE), _rng.randf_range(900.0, 3400.0), _rng.randf_range(0.04, 0.14) * (1.0 - (at - 0.16) * 1.2))
	_norm(buf, 0.92)
	return _wav(buf)

# The tell for his bolts: water lifting off him in drops over his head, each
# plinking higher than the last, then freezing where it hangs, a crackle of
# frost through them and a few glassy tinkles as they set.
static func _make_rain_tell_bolts() -> AudioStreamWAV:
	var dur := 0.45
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var tick := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		var fr := smoothstep(0.1, 0.24, t) * (1.0 - smoothstep(0.32, 0.45, t))
		if _rng.randf() < 0.012 * fr:
			tick = _rng.randf_range(0.3, 1.0)
		tick *= 0.85
		buf[i] = _bp(tick * x, 6400.0, 0.85, st) * 2.5 + x * 0.015 * fr                   # frost crackling through them
	for k in 7:
		_drop(buf, int((0.01 + 0.028 * k + _rng.randf_range(-0.006, 0.006)) * RATE), _rng.randf_range(700.0, 1200.0) * (1.0 + 0.12 * k), 0.35)
	for k in 9:
		_shard(buf, int(_rng.randf_range(0.16, 0.3) * RATE), _rng.randf_range(3000.0, 7400.0), _rng.randf_range(0.1, 0.25), _rng.randf_range(30.0, 45.0))
	_norm(buf, 0.75)
	return _wav(buf)

# His first life ending: all that water let go of at once from his height. A
# heavy wet thud, the slap of it hitting flat, the splash thrown up off it,
# an arm coming down a beat after, and the rest of him running off in a
# gurgle.
static func _make_rain_fall() -> AudioStreamWAV:
	var dur := 1.0
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var st3 := PackedFloat32Array([0.0, 0.0])
	var ph := 0.0
	var lo := 0.0
	var mid := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		ph += TAU * (34.0 + 50.0 * exp(-t * 16.0)) / RATE
		var s := sin(ph) * exp(-t * 6.0) * 1.3                                         # the thud
		lo += 0.06 * (x - lo)
		mid += 0.3 * (x - mid)
		s += lo * 3.2 * exp(-t * 9.0)
		s += _bp(x, 1500.0, 0.84, st) * exp(-t * 32.0) * 3.0 * smoothstep(0.0, 0.002, t)    # the slap
		s += (mid - lo) * exp(-t * 6.5) * 1.2 * smoothstep(0.0, 0.01, t)                   # the splash
		var lt := t - 0.13
		if lt > 0.0:
			s += _bp(x, 1150.0, 0.86, st2) * exp(-lt * 40.0) + sin(TAU * 70.0 * lt) * exp(-lt * 25.0) * 0.4   # an arm, after
		s += _bp(x, 230.0 + 80.0 * sin(TAU * 9.0 * t), 0.96, st3) * 1.4 * smoothstep(0.15, 0.35, t) * exp(-maxf(0.0, t - 0.35) * 3.5)   # running off
		buf[i] = tanh(s * 1.3) * minf((dur - t) * 20.0, 1.0)
	for k in 30:
		var at := 0.1 + pow(_rng.randf(), 1.5) * 0.75
		_drop(buf, int(at * RATE), _rng.randf_range(800.0, 3000.0), _rng.randf_range(0.03, 0.1) * (1.0 - at * 0.9))
	_norm(buf, 0.95)
	return _wav(buf)

# His scream, as his first life ends and the rain turns: nothing human in it.
# A throat far too big roaring underneath, choked and gargling with the water
# in it; over it a shriek of three throats a hair apart and a fourth a tritone
# off them, both climbing the whole way, roughened by the flutter that makes a
# scream a scream; a slam under the onset; and behind it all a wind getting
# up, rising and rising as the rain starts to fall the wrong way.
static func _make_rain_scream() -> AudioStreamWAV:
	var dur := 2.8
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ratios := [1.0, 1.013, 0.987, 1.414]
	var gains := [0.9, 0.8, 0.8, 0.4]
	var ph := PackedFloat32Array([0.0, 0.31, 0.62, 0.17])
	var rp := 0.0
	var gp := 0.0
	var jit := 0.0
	var wob := 0.0
	var l1 := 0.0
	var b1 := 0.0
	var l2 := 0.0
	var b2 := 0.0
	var l3 := 0.0
	var b3 := 0.0
	var l4 := 0.0
	var b4 := 0.0
	var hp := 0.0
	var sub := 0.0
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var fc := 2.0 * sin(PI * 1250.0 / RATE)       # the shriek's formants: an open "AA"
	var fd := 2.0 * sin(PI * 3200.0 / RATE)       # and the "EE" edge a scream leans into
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var x := _rng.randf_range(-1.0, 1.0)
		jit = (jit + _rng.randf_range(-1.0, 1.0) * 0.6) * 0.995
		wob += 0.002 * (x - wob)
		var climb := smoothstep(0.0, 0.75, u)
		# the roar, the water in its throat gargling: its vowel, its strength and
		# a wet band over it all thrown about at the gargle's rate
		gp += (19.0 + 9.0 * clampf(0.5 + wob * 28.0, 0.0, 1.0)) / RATE
		var garg := 0.5 + 0.5 * sin(TAU * gp)
		rp += (72.0 + 34.0 * climb + jit) * (1.0 + 0.03 * sin(TAU * 5.7 * t)) / RATE
		var saw := 2.0 * fposmod(rp, 1.0) - 1.0
		var src := saw * 0.8 + x * 0.3
		var fa := 2.0 * sin(PI * (560.0 + 260.0 * garg) / RATE)
		l1 += fa * b1
		b1 += fa * (src - l1 - 0.12 * b1)
		var fb := 2.0 * sin(PI * (1100.0 + 200.0 * garg) / RATE)
		l2 += fb * b2
		b2 += fb * (src - l2 - 0.15 * b2)
		var roar := tanh((b1 * 0.3 + b2 * 0.18 + saw * 0.2) * 2.4) * (0.45 + 0.55 * garg)
		var wet := _bp(x, 700.0 + 500.0 * garg, 0.95, st2) * garg * garg
		# the shriek over it
		var f0 := lerpf(430.0, 900.0, smoothstep(0.0, 0.05, t)) * (1.0 + 0.35 * climb)
		f0 *= 1.0 + jit * 0.004 + sin(TAU * 6.5 * t) * 0.025
		var v := 0.0
		for k in 4:
			var p: float = ph[k] + f0 * float(ratios[k]) / RATE
			p -= floorf(p)
			ph[k] = p
			v += (2.0 * p - 1.0) * float(gains[k])
		l3 += fc * b3
		b3 += fc * (v - l3 - 0.22 * b3)
		l4 += fd * b4
		b4 += fd * (v - l4 - 0.18 * b4)
		hp += 0.5 * (x - hp)
		var shriek := tanh((b3 * 0.9 + b4 * 0.7 + v * 0.15 + (x - hp) * 0.9) * 0.32)
		var voice := (roar * 0.6 + wet * 0.9 + shriek * 0.55) * (1.0 - 0.55 * (0.5 + 0.5 * sin(TAU * 82.0 * t)))
		voice *= smoothstep(0.0, 0.07, t) * (0.8 + 0.2 * smoothstep(0.1, 1.5, t)) * (1.0 - smoothstep(2.05, 2.75, t))
		# the wind getting up behind it
		var wind := _bp(x, 380.0 * pow(6.0, u), 0.9, st) * 1.2 * smoothstep(0.15, 1.9, t) * (1.0 - smoothstep(2.5, dur, t))
		sub += lerpf(90.0, 40.0, clampf(t / 0.3, 0.0, 1.0)) / RATE
		var s := voice + wind + sin(TAU * sub) * exp(-t * 5.0) * 0.5
		buf[i] = tanh(s * 1.25)
	_dc_block(buf)
	_norm(buf, 0.95)
	return _wav(buf)

# The throat of that scream again, led along curves of [seconds, value]: the
# shriek's pitch (Hz), how loud he is, how much water is in it (0 to 1) and how
# much of it is the roar underneath (0 to 1).
static func _rain_throat(dur: float, pitch: Array, loud: Array, water: Array, depth: Array) -> PackedFloat32Array:
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ratios := [1.0, 1.013, 0.987, 1.414]
	var gains := [0.9, 0.8, 0.8, 0.4]
	var ph := PackedFloat32Array([0.0, 0.31, 0.62, 0.17])
	var rp := 0.0
	var gp := 0.0
	var jit := 0.0
	var wob := 0.0
	var l1 := 0.0
	var b1 := 0.0
	var l2 := 0.0
	var b2 := 0.0
	var l3 := 0.0
	var b3 := 0.0
	var l4 := 0.0
	var b4 := 0.0
	var hp := 0.0
	var st := PackedFloat32Array([0.0, 0.0])
	var f_at := 0.0
	var a_at := 0.0
	var w_at := 0.0
	var d_at := 0.0
	for i in n:
		var t := float(i) / RATE
		if i % 32 == 0:
			f_at = _along(pitch, t)
			a_at = _along(loud, t)
			w_at = _along(water, t)
			d_at = _along(depth, t)
		var x := _rng.randf_range(-1.0, 1.0)
		jit = (jit + _rng.randf_range(-1.0, 1.0) * 0.6) * 0.995
		wob += 0.002 * (x - wob)
		gp += (15.0 + 11.0 * clampf(0.5 + wob * 28.0, 0.0, 1.0)) / RATE
		var garg := 1.0 - w_at * (0.5 - 0.5 * sin(TAU * gp))
		rp += (f_at * 0.115 + jit) * (1.0 + 0.03 * sin(TAU * 5.7 * t)) / RATE
		var saw := 2.0 * fposmod(rp, 1.0) - 1.0
		var src := saw * 0.8 + x * 0.3
		var fa := 2.0 * sin(PI * (560.0 + 260.0 * garg) / RATE)
		l1 += fa * b1
		b1 += fa * (src - l1 - 0.12 * b1)
		var fb := 2.0 * sin(PI * (1100.0 + 200.0 * garg) / RATE)
		l2 += fb * b2
		b2 += fb * (src - l2 - 0.15 * b2)
		var roar := tanh((b1 * 0.3 + b2 * 0.18 + saw * 0.2) * 2.4) * (0.3 + 0.7 * garg)
		var wet := _bp(x, 700.0 + 500.0 * garg, 0.95, st) * garg * garg * w_at
		var f0 := f_at * (1.0 + jit * 0.004 + sin(TAU * 5.4 * t) * 0.022)
		var v := 0.0
		for k in 4:
			var p: float = ph[k] + f0 * float(ratios[k]) / RATE
			p -= floorf(p)
			ph[k] = p
			v += (2.0 * p - 1.0) * float(gains[k])
		var fc := 2.0 * sin(PI * clampf(f_at * 1.45, 700.0, 1500.0) / RATE)
		var fd := 2.0 * sin(PI * 3000.0 / RATE)
		l3 += fc * b3
		b3 += fc * (v - l3 - 0.22 * b3)
		l4 += fd * b4
		b4 += fd * (v - l4 - 0.18 * b4)
		hp += 0.5 * (x - hp)
		var shriek := tanh((b3 * 0.9 + b4 * 0.6 + v * 0.15 + (x - hp) * 0.8) * 0.32)
		var rough := 1.0 - 0.42 * (0.5 + 0.5 * sin(TAU * 74.0 * t))
		buf[i] = (roar * d_at + wet * 0.9 + shriek * (1.0 - 0.6 * d_at)) * rough * a_at
	return buf

static func _along(c: Array, t: float) -> float:
	for k in range(1, c.size()):
		if t < float(c[k][0]):
			return lerpf(float(c[k - 1][1]), float(c[k][1]), smoothstep(float(c[k - 1][0]), float(c[k][0]), t))
	return float(c.back()[1])

# Hurt, his first bar gone: two breaths he can't get, choking on what he is
# made of.
static func _make_rain_stagger() -> AudioStreamWAV:
	var buf := _rain_throat(0.95,
		[[0.0, 520.0], [0.09, 640.0], [0.3, 330.0], [0.44, 460.0], [0.9, 210.0]],
		[[0.0, 0.0], [0.03, 1.0], [0.24, 0.55], [0.33, 0.05], [0.42, 0.7], [0.62, 0.4], [0.93, 0.0]],
		[[0.0, 0.5], [0.3, 1.0], [0.95, 1.0]], [[0.0, 0.5], [0.3, 0.85], [0.95, 0.95]])
	for k in 16:
		_drop(buf, int((0.18 + 0.7 * _rng.randf()) * RATE), _rng.randf_range(500.0, 1700.0), _rng.randf_range(0.06, 0.2))
	_dc_block(buf)
	_norm(buf, 0.9)
	return _wav(buf)

# The end of him, as anyone would take it (rain.gd _cry_out: 5.1 s, and then he
# drops): one great open cry over all the ruin of the place, up and up, a catch
# in it, and up again past where it broke; shaking itself to bits at the top;
# and cut off in the middle, on a wet click, as if someone had shut a door.
static func _make_rain_cry() -> AudioStreamWAV:
	var dur := 5.2
	var buf := _rain_throat(dur,
		[[0.0, 300.0], [0.35, 560.0], [1.3, 690.0], [2.05, 800.0], [2.2, 520.0], [2.45, 760.0], [3.4, 960.0], [4.2, 1080.0], [4.75, 1010.0], [5.08, 760.0]],
		[[0.0, 0.0], [0.12, 0.85], [1.0, 0.95], [2.0, 1.0], [2.17, 0.28], [2.36, 0.95], [3.6, 1.0], [4.6, 1.0], [5.06, 0.85], [5.085, 0.0]],
		[[0.0, 0.7], [0.6, 0.25], [2.0, 0.3], [2.2, 0.9], [2.6, 0.2], [4.0, 0.35], [5.0, 0.95]],
		[[0.0, 0.9], [0.7, 0.55], [2.1, 0.45], [3.0, 0.5], [4.4, 0.35], [5.1, 0.6]])
	var n := buf.size()
	var st := PackedFloat32Array([0.0, 0.0])
	var lo := 0.0
	var lo2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		# it shakes, wider and quicker the higher he goes
		var shake := smoothstep(2.6, 4.7, t)
		var s := buf[i] * (1.0 - 0.5 * shake * (0.5 + 0.5 * sin(TAU * (7.0 + 5.0 * shake) * t)))
		# the gale crying with him, and the ground under it
		var on := smoothstep(0.1, 2.6, t) * (1.0 - smoothstep(5.0, 5.12, t))
		lo += 0.03 * (x - lo)
		lo2 += 0.02 * (lo - lo2)
		s += _bp(x, 420.0 * pow(4.0, t / dur), 0.92, st) * 0.85 * on
		s += (lo2 * 3.4 + sin(TAU * 41.0 * t) * 0.2) * on
		buf[i] = tanh(s * 1.2)
	_drop(buf, int(5.09 * RATE), 640.0, 0.5)
	_dc_block(buf)
	_norm(buf, 0.95)
	return _wav(buf)

# The hail gathering: the rain that fell upward freezing into a ceiling over
# the whole field. Ice groaning as it spreads, deep and slow, creaking as it
# takes the strain; the long falling "pew" a sheet of ice sings as it cracks;
# a crackle spreading wider and wider; and under it all a pitch being wound
# tighter and tighter until it lets go.
static func _make_rain_hail_form() -> AudioStreamWAV:
	var dur := 2.6
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var cp := 0.0
	var jr := 1.0
	var lo := 0.0
	var lo2 := 0.0
	var tp := 0.0
	var sp := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var x := _rng.randf_range(-1.0, 1.0)
		# the groan: stick-slip pulses through a low body, their rate and its
		# pitch wandering, and climbing
		var rate := (24.0 + 14.0 * sin(TAU * 0.6 * t + 1.0) + 40.0 * u) * jr
		cp += rate / RATE
		var pulse := -rate * 0.7 / RATE                                                    # less their mean, or it leaks through as DC
		if cp >= 1.0:
			cp -= 1.0
			jr = _rng.randf_range(0.6, 1.4)
			pulse += _rng.randf_range(0.4, 1.0)
		var swell := 0.5 + 0.5 * sin(TAU * 0.9 * t + 2.0 * sin(TAU * 0.35 * t))
		var s := _bp(pulse, 160.0 + 70.0 * sin(TAU * 0.3 * t) + 220.0 * u, 0.99, st) * 40.0 * (0.35 + 0.65 * swell)
		s += _bp(pulse, 520.0 + 500.0 * u, 0.985, st2) * 24.0 * swell                    # the creak through it
		lo += 0.01 * (x - lo)
		lo2 += 0.03 * (lo - lo2)
		s += lo2 * 3.0 * (0.5 + 0.5 * u)                                                  # the weight of it overhead
		# the tension winding up: a low tone and its fifth climbing an octave,
		# and a thin glassy singing over them
		tp += (55.0 + 55.0 * u * u) / RATE
		s += (sin(TAU * tp) * 0.3 + sin(TAU * tp * 1.5) * 0.15) * u
		sp += (1500.0 + 700.0 * u) / RATE
		s += (sin(TAU * sp) + sin(TAU * sp * 1.006)) * 0.03 * u * u
		buf[i] = s * smoothstep(0.0, 0.5, t) * minf((dur - t) * 40.0, 1.0)
	# a sheet of it singing as it cracks: the long falling chirp of lake ice
	for at: float in [0.45, 1.15, 1.7, 2.12]:
		var s0 := int(at * RATE)
		var ph := 0.0
		for j in int(0.4 * RATE):
			var tt := float(j) / RATE
			ph += TAU * (260.0 + 2600.0 * exp(-tt * 22.0)) / RATE
			if s0 + j < n:
				buf[s0 + j] += sin(ph) * exp(-tt * 9.0) * smoothstep(0.0, 0.004, tt) * 0.25 * (0.6 + 0.4 * at / dur)
	# the crackle spreading
	for k in 220:
		var at := pow(_rng.randf(), 0.55) * (dur - 0.05)
		_pop(buf, int(at * RATE), _rng.randf_range(0.08, 0.4) * (0.3 + 0.7 * at / dur))
	_norm(buf, 0.92)
	return _wav(buf)

# The sky coming down: the whole frozen ceiling at once. A roar like an
# avalanche and a deep rumble under it, ice shattering everywhere in it,
# chunks of it striking the ground, thinning out as it ends.
static func _make_rain_hail() -> AudioStreamWAV:
	var dur := 2.4
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var st := PackedFloat32Array([0.0, 0.0])
	var lo := 0.0
	var lo2 := 0.0
	var mid := 0.0
	var wob := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		var x := _rng.randf_range(-1.0, 1.0)
		lo += 0.03 * (x - lo)
		lo2 += 0.02 * (lo - lo2)
		mid += 0.3 * (x - mid)
		wob += 0.002 * (x - wob)
		var env := smoothstep(0.0, 0.08, t) * (1.0 - 0.85 * smoothstep(0.6, 2.4, t))
		var s := (lo2 * 5.0 + sin(TAU * 36.0 * t) * 0.3) * env                                       # the rumble
		var churn := clampf(0.5 + wob * 28.0, 0.0, 1.0)
		s += (_bp(x, 1600.0 - 600.0 * u, 0.8, st) * 1.3 + (x - mid) * 0.45) * env * (0.55 + 0.9 * churn)   # the roar of it coming down
		buf[i] = s * minf((dur - t) * 15.0, 1.0)
	# the ice shattering all through it
	for k in 150:
		var at := pow(_rng.randf(), 1.4) * 2.1
		_shard(buf, int(at * RATE), _rng.randf_range(1800.0, 7400.0), _rng.randf_range(0.12, 0.4) * (1.0 - at / 2.4), _rng.randf_range(60.0, 120.0))
	# chunks of it striking the ground
	for k in 26:
		var s0 := int((0.05 + pow(_rng.randf(), 1.3) * 1.9) * RATE)
		var f := _rng.randf_range(90.0, 190.0)
		var amp := _rng.randf_range(0.2, 0.45) * (1.0 - float(s0) / n)
		for j in int(0.12 * RATE):
			var t := float(j) / RATE
			if s0 + j < n:
				buf[s0 + j] += (sin(TAU * f * t) * exp(-t * 35.0) + _rng.randf_range(-1.0, 1.0) * exp(-t * 300.0) * 0.5) * amp
	_dc_block(buf)
	_norm(buf, 0.95)
	return _wav(buf)

# THE RAIN's death: the throat of his scream (see _make_rain_scream) dying.
# The roar choked and gargling with water and the shriek over it climb as he
# seizes, shaking harder and harder; then he bursts (rain.gd's _dying, 1.3 s
# in): thunder's crack, a boom, a crash of water and ice, and the voice
# chokes on it. After that it plunges, breaking over and over as a dying
# voice does, the gargle slowing and drowning as the water takes the throat,
# into a bubbling wash that drains away to a last few drops.
static func _make_rain_death() -> AudioStreamWAV:
	var dur := 4.4
	var burst := 1.3
	var n := int(RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ratios := [1.0, 1.013, 0.987, 1.414]
	var gains := [0.9, 0.8, 0.8, 0.4]
	var ph := PackedFloat32Array([0.0, 0.31, 0.62, 0.17])
	var rp := 0.0
	var gp := 0.0
	var jit := 0.0
	var wob := 0.0
	var l1 := 0.0
	var b1 := 0.0
	var l2 := 0.0
	var b2 := 0.0
	var l3 := 0.0
	var b3 := 0.0
	var l4 := 0.0
	var b4 := 0.0
	var hp := 0.0
	var lo := 0.0
	var boom := 0.0
	var st := PackedFloat32Array([0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0])
	var cs := PackedFloat32Array([0.0, 0.0])
	var fc := 2.0 * sin(PI * 1250.0 / RATE)
	var fd := 2.0 * sin(PI * 3200.0 / RATE)
	# where the dying voice breaks off and catches again
	var breaks := []
	var bt0 := burst + 0.25
	while bt0 < burst + 2.4:
		breaks.append([bt0, _rng.randf_range(0.025, 0.07)])
		bt0 += _rng.randf_range(0.09, 0.22)
	var drops := []
	for k in 7:
		drops.append([burst + 1.7 + _rng.randf() * 1.2, _rng.randf_range(900.0, 2200.0), _rng.randf_range(0.12, 0.3)])
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		var climb := smoothstep(0.0, burst, t)
		var fall := smoothstep(burst, burst + 2.4, t)
		# the seizure shakes the pitch harder the closer the end
		jit = (jit + _rng.randf_range(-1.0, 1.0) * (0.6 + 1.4 * climb)) * 0.995
		wob += 0.002 * (x - wob)
		# the roar, gargling: quick and choked, then slowing and drowning
		gp += ((19.0 + 9.0 * clampf(0.5 + wob * 28.0, 0.0, 1.0)) * (1.0 - 0.6 * fall)) / RATE
		var garg := 0.5 + 0.5 * sin(TAU * gp)
		rp += (72.0 + 40.0 * climb + jit) * (1.0 - 0.55 * fall) * (1.0 + 0.04 * sin(TAU * 5.7 * t)) / RATE
		var saw := 2.0 * fposmod(rp, 1.0) - 1.0
		var src := saw * 0.8 + x * 0.3
		var fa := 2.0 * sin(PI * (560.0 + 260.0 * garg) * (1.0 - 0.35 * fall) / RATE)
		l1 += fa * b1
		b1 += fa * (src - l1 - 0.12 * b1)
		var fb := 2.0 * sin(PI * (1100.0 + 200.0 * garg) * (1.0 - 0.3 * fall) / RATE)
		l2 += fb * b2
		b2 += fb * (src - l2 - 0.15 * b2)
		var roar := tanh((b1 * 0.3 + b2 * 0.18 + saw * 0.2) * 2.6) * (0.45 + 0.55 * garg)
		var wet := _bp(x, (700.0 + 500.0 * garg) * (1.0 - 0.4 * fall), 0.95, st2) * garg * garg * (1.0 + 1.2 * fall)
		# the shriek: up as he seizes, then plunging
		var f0 := lerpf(520.0, 980.0, smoothstep(0.0, 0.06, t)) * (1.0 + 0.45 * climb) * (1.0 - 0.68 * fall)
		f0 *= 1.0 + jit * (0.004 + 0.008 * climb) + sin(TAU * (6.5 + 3.0 * climb) * t) * (0.025 + 0.03 * climb)
		var v := 0.0
		for k in 4:
			var p: float = ph[k] + f0 * float(ratios[k]) / RATE
			p -= floorf(p)
			ph[k] = p
			v += (2.0 * p - 1.0) * float(gains[k])
		l3 += fc * b3
		b3 += fc * (v - l3 - 0.22 * b3)
		l4 += fd * b4
		b4 += fd * (v - l4 - 0.18 * b4)
		hp += 0.5 * (x - hp)
		var shriek := tanh((b3 * 0.9 + b4 * 0.7 + v * 0.15 + (x - hp) * 0.9) * 0.34) * (1.0 - 0.5 * fall)
		var voice := (roar * 0.62 + wet * 0.9 + shriek * 0.6) * (1.0 - 0.55 * (0.5 + 0.5 * sin(TAU * 82.0 * t)))
		voice *= smoothstep(0.0, 0.06, t) * (0.8 + 0.2 * climb) * (1.0 - smoothstep(burst + 1.2, burst + 2.8, t))
		if t >= burst and t < burst + 0.07:
			voice *= 0.2                                      # it chokes on the burst
		for b in breaks:                                      # the dying voice breaking
			var bd := t - float(b[0])
			if bd > 0.0 and bd < float(b[1]):
				voice *= 0.15
		# the storm: a wind getting up to the burst; after it, the water draining
		var wind := _bp(x, 380.0 * pow(6.0, climb * 0.8) if t < burst else lerpf(2000.0, 420.0, fall), 0.9, st)
		wind *= (1.2 * smoothstep(0.1, burst, t)) if t < burst else 1.1 * exp(-(t - burst) * 0.9)
		var s := voice + wind
		# the burst: thunder's crack, a boom, water and ice crashing
		var bt := t - burst
		if bt >= 0.0:
			boom += TAU * (26.0 + 50.0 * exp(-bt * 6.0)) / RATE
			s += sin(boom) * exp(-bt * 2.4) * 1.2
			lo += 0.04 * (x - lo)
			s += lo * 3.5 * exp(-bt * 3.0)
			s += x * exp(-bt * 40.0) * 1.1
			s += _bp(x, 3800.0, 0.85, cs) * exp(-bt * 4.5) * 0.6
		# the last drops, into the quiet
		for d in drops:
			var dt := t - float(d[0])
			if dt > 0.0 and dt < 0.12:
				s += sin(TAU * float(d[1]) * (1.0 + 2.0 * dt) * dt) * exp(-dt * 45.0) * float(d[2])
		buf[i] = tanh(s * 1.25) * minf((dur - t) * 6.0, 1.0)
	_dc_block(buf)
	_norm(buf, 0.95)
	return _wav(buf)

# A one-pole DC blocker (a high-pass near 20 Hz): the heavy, lopsided thumps
# under some of THE RAIN's sounds leave the whole sound sitting a hair off
# zero. This takes the offset out without a step at the start (as subtracting
# the mean would) and without touching anything you can hear.
static func _dc_block(buf: PackedFloat32Array) -> void:
	var r := 1.0 - TAU * 20.0 / RATE
	var px := 0.0
	var py := 0.0
	for i in buf.size():
		var x := buf[i]
		py = x - px + r * py
		px = x
		buf[i] = py

# ---- THE HOST: a man's calm hum, and under it the thin voice of the thing in
# him (Mission); the wet work of its tail. Voices are a sawtooth through a few
# resonators (formants): cheap enough to make at boot.

static func _reso(f: float, bw: float) -> Array:
	var r := exp(-PI * bw / RATE)
	return [2.0 * r * cos(TAU * f / RATE), -r * r, 1.0 - r]

# A sung vowel into `buf` from `at` for `dur` s, the pitch gliding f0 -> f1.
# `forms`: [[freq, bandwidth, gain], ...]. `breath`: noise in the source.
static func _host_voice(buf: PackedFloat32Array, at: float, dur: float, f0: float, f1: float, amp: float,
		vib: float, forms: Array, breath := 0.0, seed := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var rs: Array = []
	for fm in forms:
		rs.append(_reso(float(fm[0]), float(fm[1])) + [0.0, 0.0, float(fm[2])])
	var i0 := int(at * RATE)
	var n := int(dur * RATE)
	var ph := 0.0
	for i in n:
		var k := i0 + i
		if k >= buf.size():
			break
		var t := float(i) / RATE
		var u := t / dur
		var f := lerpf(f0, f1, u) * (1.0 + vib * sin(TAU * 5.3 * t + sin(TAU * 0.7 * t)))
		ph = fmod(ph + f / RATE, 1.0)
		var x := (2.0 * ph - 1.0) * (1.0 - breath) + rng.randf_range(-1.0, 1.0) * breath
		var y := 0.0
		for r: Array in rs:
			var o: float = float(r[0]) * float(r[3]) + float(r[1]) * float(r[4]) + float(r[2]) * x
			r[4] = r[3]
			r[3] = o
			y += o * float(r[5])
		var env := smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.65, 1.0, u))
		buf[k] += y * env * amp

# A sung line into `buf` from `at`: `notes` [[Hz, seconds], ...] held one
# after another, each slid into over `glide` s (a voice, not a keyboard); one
# breath over the whole line, with a little swell on each note. `fail` > 0:
# the voice gives out over the line, the breath coming into it and the pitch
# sagging and the tone breaking up toward the end (his death).
static func _host_sing(buf: PackedFloat32Array, at: float, notes: Array, mult: float, amp: float,
		vib: float, forms: Array, breath := 0.0, seed := 1, glide := 0.07, fail := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var rs: Array = []
	for fm in forms:
		rs.append(_reso(float(fm[0]), float(fm[1])) + [0.0, 0.0, float(fm[2])])
	var total := 0.0
	for nt in notes:
		total += float(nt[1])
	var i0 := int(at * RATE)
	var n := int(total * RATE)
	var ph := 0.0
	var ni := 0
	var n_at := 0.0                            # when the note now sounding began
	var f_from := float(notes[0][0]) * mult    # ...and the pitch it slid in from
	for i in n:
		var k := i0 + i
		if k >= buf.size():
			break
		var t := float(i) / RATE
		while ni < notes.size() - 1 and t >= n_at + float(notes[ni][1]):
			f_from = float(notes[ni][0]) * mult
			n_at += float(notes[ni][1])
			ni += 1
		var u := t / total
		var f_to := float(notes[ni][0]) * mult
		var f := lerpf(f_from, f_to, smoothstep(0.0, glide, t - n_at))
		var give := fail * u * u                                   # how far gone the voice is
		f *= (1.0 - 0.3 * give) * (1.0 + (vib + 0.04 * give) * sin(TAU * (5.3 - 1.5 * give) * t + sin(TAU * 0.7 * t)))
		ph = fmod(ph + f / RATE, 1.0)
		var br := minf(breath + 0.6 * give, 0.95)
		var x := (2.0 * ph - 1.0) * (1.0 - br) + rng.randf_range(-1.0, 1.0) * br
		var y := 0.0
		for r: Array in rs:
			var o: float = float(r[0]) * float(r[3]) + float(r[1]) * float(r[4]) + float(r[2]) * x
			r[4] = r[3]
			r[3] = o
			y += o * float(r[5])
		var env := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(total - 0.4, total, t))
		env *= 0.85 + 0.15 * smoothstep(0.0, 0.08, t - n_at)
		if give > 0.0:
			env *= 1.0 - give * (0.5 + 0.5 * sin(TAU * 6.5 * t + 2.0 * sin(TAU * 1.1 * t)))   # catching, breaking
		buf[k] += y * env * amp

static func _host_buf(secs: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(RATE * secs))
	return buf

const HOST_MAN := [[310.0, 90.0, 1.0], [880.0, 130.0, 0.35], [2300.0, 220.0, 0.12]]     # "mm", low and closed
const HOST_HER := [[760.0, 110.0, 0.8], [1250.0, 160.0, 0.5], [2950.0, 260.0, 0.3]]    # a thin "ah"
# GLASS RAIN's own lullaby, its first phrase (music.gd GR_MEL_A: E D C C B A),
# as he hums it, down where a man hums: [Hz, seconds]
const HOST_TUNE := [[164.81, 0.72], [146.83, 0.36], [130.81, 0.36], [130.81, 0.54], [123.47, 0.2], [110.0, 1.0]]

# Calm: he hums the lullaby, low and closed-mouthed, and she sings it with
# him - thin, a twelfth above, a breath behind him and not quite in tune,
# fading in as she finds it. Two voices, one song.
static func _make_host_hum() -> AudioStreamWAV:
	var b := _host_buf(3.6)
	_host_sing(b, 0.0, HOST_TUNE, 1.0, 1.0, 0.006, HOST_MAN, 0.05, 11)
	_host_sing(b, 0.16, HOST_TUNE, 3.008, 0.26, 0.02, HOST_HER, 0.2, 12, 0.11)
	_norm(b, 0.55)
	return _wav(b)

# Its footfall: an ivory point set down toe first and the spur after it, two
# small hard ticks; the weight coming onto them, soft; her mantle drawn after
static func _make_host_step() -> AudioStreamWAV:
	var b := _host_buf(0.34)
	var rng := RandomNumberGenerator.new()
	rng.seed = 60
	var lo := 0.0
	var hp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.1 * (x - lo)
		hp += 0.35 * (x - hp)
		var s := 0.0
		for tk: Array in [[0.0, 1.0, 3300.0], [0.06, 0.6, 2700.0]]:
			var dt: float = t - float(tk[0])
			if dt >= 0.0:
				var f: float = tk[2]
				s += (sin(TAU * f * dt) * exp(-dt * 420.0) + 0.5 * sin(TAU * f * 1.71 * dt) * exp(-dt * 700.0)
					+ x * exp(-dt * 2500.0) * 0.5) * float(tk[1]) * 0.6
		var dw := t - 0.03
		if dw > 0.0:
			s += sin(TAU * (64.0 - 60.0 * dw) * dw) * exp(-dw * 20.0) * 0.5 + lo * exp(-dw * 34.0) * 0.9
		s += (x - hp) * 0.09 * smoothstep(0.04, 0.14, t) * (1.0 - smoothstep(0.16, 0.34, t))
		b[i] = s
	_norm(b, 0.7)
	return _wav(b)

# Hurt: her scream, rasped the way an insect's wing-case rasps, and his voice
# low under it
static func _make_host_shriek() -> AudioStreamWAV:
	var b := _host_buf(1.2)
	_host_voice(b, 0.0, 1.15, 640.0, 910.0, 1.0, 0.05, HOST_HER, 0.3, 21)
	for i in b.size():
		var t := float(i) / RATE
		b[i] *= 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.9, t)) * (0.5 + 0.5 * sin(TAU * 68.0 * t))
	_host_voice(b, 0.05, 1.0, 120.0, 98.0, 0.35, 0.01, HOST_MAN, 0.1, 22)
	_norm(b, 0.8)
	return _wav(b)

# A desperation: the two of them open their throats at once. His notes, low:
# C-sharp, its fifth, the octave. Hers over them find the major third and the
# octave above it - a chord that has no business being beautiful, and is - and
# rise off true; glass sings over it; her wings are thrown open at the start
# of it, and the ground answers under it all.
static func _make_host_burst() -> AudioStreamWAV:
	var b := _host_buf(3.0)
	_host_voice(b, 0.0, 2.9, 69.3, 69.3, 0.85, 0.008, HOST_MAN, 0.05, 31)
	_host_voice(b, 0.06, 2.8, 103.83, 103.83, 0.75, 0.008, HOST_MAN, 0.05, 32)
	_host_voice(b, 0.12, 2.7, 138.59, 138.59, 0.5, 0.008, HOST_MAN, 0.05, 35)
	_host_voice(b, 0.35, 2.5, 698.46, 712.0, 0.42, 0.03, HOST_HER, 0.18, 33)
	_host_voice(b, 0.55, 2.3, 1108.73, 1150.0, 0.26, 0.035, HOST_HER, 0.22, 34)
	var rng := RandomNumberGenerator.new()
	rng.seed = 36
	var y1 := 0.0
	var y2 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var s := 0.0
		if t < 1.6:
			s += sin(TAU * (45.0 - 8.0 * t) * t) * exp(-t * 2.2) * 1.4          # the ground under it
		var u := t / 0.32
		var x := rng.randf_range(-1.0, 1.0)
		if u < 1.8:                                                             # her wings, opening
			var r: Array = _reso(lerpf(240.0, 1500.0, clampf(u, 0.0, 1.0)), 450.0)
			var o: float = float(r[0]) * y1 + float(r[1]) * y2 + float(r[2]) * x
			y2 = y1
			y1 = o
			s += o * 2.4 * smoothstep(0.0, 1.0, u) * (1.0 - smoothstep(1.0, 1.7, u))
		var dt := t - 0.32
		if dt > 0.0:
			s += x * exp(-dt * 110.0) * 0.6                                     # ...and cracking taut
		var ge := smoothstep(0.45, 1.2, t) * (1.0 - smoothstep(2.1, 3.0, t))
		s += (sin(TAU * 2217.46 * t) + 0.7 * sin(TAU * 2793.83 * t) + 0.5 * sin(TAU * 3322.44 * t)) * 0.035 * ge \
			* (0.7 + 0.3 * sin(TAU * 6.5 * t))                                  # glass, singing the chord, shivering
		b[i] += s
	_norm(b, 0.9)
	return _wav(b)

# Its death: her cry rises and is cut off; his voice goes on alone, the last of
# the lullaby, sinking and breaking up, and then only his breath going out.
static func _make_host_death() -> AudioStreamWAV:
	var b := _host_buf(4.6)
	_host_voice(b, 0.1, 1.9, 700.0, 1150.0, 0.55, 0.07, HOST_HER, 0.3, 42)
	_host_sing(b, 0.0, [[123.47, 0.9], [110.0, 1.2], [98.0, 1.6]], 1.0, 1.0, 0.03, HOST_MAN, 0.15, 41, 0.12, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 43
	var lo := 0.0
	for i in b.size():
		var t := float(i) / RATE - 3.4
		if t < 0.0:
			continue
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.18 * (x - lo)
		b[i] += lo * 1.6 * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.5, 1.2, t))
	_norm(b, 0.8)
	return _wav(b)

# Going down onto all fours: a long breath out through her, a rattle of chitin
# quickening under it as the limbs fold, the hands coming down, and the mantle
# lifted off its back
static func _make_host_crouch() -> AudioStreamWAV:
	var b := _host_buf(0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var lo := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var r: Array = _reso(2100.0, 700.0)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.2 * (x - lo)
		var o: float = float(r[0]) * y1 + float(r[1]) * y2 + float(r[2]) * (x - lo)
		y2 = y1
		y1 = o
		var s := (o * 4.0 + (x - lo) * 0.25) * smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.45, 0.9, t))
		ph += lerpf(20.0, 58.0, smoothstep(0.0, 0.7, t)) / RATE
		s += exp(-fposmod(ph, 1.0) * 11.0) * (x * 0.5 + sin(TAU * 2350.0 * t) * 0.5) * 0.55 \
			* smoothstep(0.03, 0.25, t) * (1.0 - smoothstep(0.6, 0.85, t))
		var dh := t - 0.42
		if dh > 0.0:
			s += sin(TAU * (60.0 - 40.0 * dh) * dh) * exp(-dh * 15.0) * 0.7
		s += (x - lo) * 0.3 * smoothstep(0.4, 0.72, t) * (1.0 - smoothstep(0.72, 0.95, t))
		b[i] = s
	_norm(b, 0.75)
	return _wav(b)

# Her wings thrown open: the air they take, the membrane cracking taut, and
# the rays ringing a moment after
static func _make_host_wings() -> AudioStreamWAV:
	var b := _host_buf(1.1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 62
	var y1 := 0.0
	var y2 := 0.0
	var lo := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var u := t / 0.3
		var r: Array = _reso(lerpf(240.0, 1500.0, clampf(u, 0.0, 1.0)), 450.0)
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.06 * (x - lo)
		var o: float = float(r[0]) * y1 + float(r[1]) * y2 + float(r[2]) * x
		y2 = y1
		y1 = o
		var s := o * 3.2 * smoothstep(0.0, 1.0, u) * (1.0 - smoothstep(1.0, 1.7, u))
		var dt := t - 0.3
		if dt > 0.0:
			s += x * exp(-dt * 110.0) * 0.8 + (sin(TAU * 140.0 * dt) * 0.7 + lo * 2.0) * exp(-dt * 26.0)
			for q: Array in [[1870.0, 9.0], [2540.0, 11.0], [3320.0, 13.0], [4170.0, 16.0]]:
				s += sin(TAU * float(q[0]) * dt) * exp(-dt * float(q[1])) * 0.045
		b[i] = s
	_norm(b, 0.8)
	return _wav(b)

# breath drawn through a wet throat
static func _make_host_hiss() -> AudioStreamWAV:
	var b := _host_buf(0.75)
	var rng := RandomNumberGenerator.new()
	rng.seed = 52
	var lo := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var r: Array = _reso(3400.0, 900.0)
	for i in b.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.2 * (x - lo)
		var o: float = float(r[0]) * y1 + float(r[1]) * y2 + float(r[2]) * (x - lo)
		y2 = y1
		y1 = o
		b[i] = (o * 2.0 + (x - lo) * 0.3) * smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.45, 0.75, t))
		if t < 0.012:
			b[i] += x * 0.8
	_norm(b, 0.6)
	return _wav(b)

# the spine let fly: a click, a falling whistle, a wet thock
static func _make_host_spine() -> AudioStreamWAV:
	var b := _host_buf(0.35)
	var rng := RandomNumberGenerator.new()
	rng.seed = 53
	var ph := 0.0
	var lo := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += TAU * lerpf(1900.0, 280.0, clampf(t / 0.2, 0.0, 1.0)) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.1 * (x - lo)
		b[i] = sin(ph) * exp(-t * 14.0) * 0.5 + x * exp(-t * 300.0) * 0.8
		var dt := t - 0.2
		if dt > 0.0:
			b[i] += (lo * 3.0 + sin(TAU * 140.0 * dt) * 0.6) * exp(-dt * 30.0)
	_norm(b, 0.75)
	return _wav(b)

# a body jerking on the spine: wet, bubbling
static func _make_host_squelch() -> AudioStreamWAV:
	var b := _host_buf(0.65)
	var rng := RandomNumberGenerator.new()
	rng.seed = 54
	var lo := 0.0
	var pops := [[0.0, 190.0], [0.13, 260.0], [0.27, 220.0], [0.38, 330.0]]
	for i in b.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.05 * (x - lo)
		var s := lo * 2.5 * (0.6 + 0.4 * sin(TAU * 11.0 * t)) * exp(-t * 3.0)
		for p in pops:
			var dt: float = t - float(p[0])
			if dt > 0.0:
				s += sin(TAU * float(p[1]) * (1.0 + dt * 4.0) * dt) * exp(-dt * 28.0) * 0.6
		b[i] = s
	_norm(b, 0.7)
	return _wav(b)

# the spine cut through: a crack, a wet snap, and her squeal under it
static func _make_host_cut() -> AudioStreamWAV:
	var b := _host_buf(0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	for i in b.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		b[i] = x * exp(-t * 90.0) * 1.2 + sin(TAU * 95.0 * t) * exp(-t * 18.0) * 0.8
	_host_voice(b, 0.03, 0.5, 980.0, 1250.0, 0.35, 0.06, HOST_HER, 0.35, 56)
	_norm(b, 0.8)
	return _wav(b)

# into the ground and through it: a low churning rumble
static func _make_host_burrow() -> AudioStreamWAV:
	var b := _host_buf(1.4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 57
	var lo := 0.0
	var lo2 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lo += 0.02 * (x - lo)
		lo2 += 0.06 * (lo - lo2)
		var churn := 0.55 + 0.45 * sin(TAU * 8.0 * t + sin(TAU * 1.3 * t) * 2.0)
		b[i] = lo2 * churn * smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.9, 1.4, t)) * 4.0
	_norm(b, 0.8)
	return _wav(b)

# ---- struck things (2026-11-16, asked for: the pickups, the kill and the
# SMG's reload sounded 8-bit: they were built of sine pings and a chime) ----
# A real part struck rings at several inharmonic modes at once, each dying
# faster than the one below it; so these are a short burst of noise rung
# through a bank of resonators, never a tone. Each is scaled to its own `amp`
# at its peak, then added in.

# A struck part: `f0` its lowest mode, `decay` how fast that dies (1/s),
# `bright` how much of each mode the next one up keeps.
static func _knock(buf: PackedFloat32Array, start: int, f0: float, amp: float, decay := 50.0, bright := 0.5, modes := 5) -> void:
	var ratios := [1.0, 1.59, 2.14, 2.89, 3.61, 4.47]
	var n := int(RATE * minf(7.0 / decay, 0.45))
	var cs := PackedFloat32Array()
	var gs := PackedFloat32Array()
	var bs := PackedFloat32Array()
	var ws := PackedFloat32Array()
	for k in mini(modes, ratios.size()):
		var fc: float = f0 * float(ratios[k]) * _rng.randf_range(0.97, 1.03)
		if fc > RATE * 0.42:
			break
		var r := exp(-decay * (1.0 + 0.55 * float(k)) / RATE)
		var w := TAU * fc / RATE
		cs.append(2.0 * r * cos(w))
		gs.append((1.0 - r) * 2.0 * sin(w))
		bs.append(r * r)
		ws.append(pow(bright, float(k)))
	var y1 := PackedFloat32Array()
	var y2 := PackedFloat32Array()
	y1.resize(cs.size())
	y2.resize(cs.size())
	var tmp := PackedFloat32Array()
	tmp.resize(n)
	var exc := int(RATE * 0.0015)
	var prev := 0.0
	var peak := 0.0001
	for j in n:
		var x := _rng.randf_range(-1.0, 1.0) * (1.0 - float(j) / float(exc)) if j < exc else 0.0
		var out := (x - prev) * 0.06                # the strike itself, bright and brief
		prev = x
		for k in cs.size():
			var y := x * gs[k] + cs[k] * y1[k] - bs[k] * y2[k]
			y2[k] = y1[k]
			y1[k] = y
			out += y * ws[k]
		tmp[j] = out
		peak = maxf(peak, absf(out))
	_add_scaled(buf, start, tmp, amp / peak)

# Something dragged along something: noise through a resonance that wanders,
# in the stick-slip grains friction comes in.
static func _slide(buf: PackedFloat32Array, start: int, dur: float, amp: float, fc := 2200.0) -> void:
	var n := int(RATE * dur)
	var tmp := PackedFloat32Array()
	tmp.resize(n)
	var y1 := 0.0
	var y2 := 0.0
	var r := 0.93
	var grain := 0.0
	var next := 0
	var lp := 0.0
	var peak := 0.0001
	for j in n:
		var t := float(j) / RATE
		if j >= next:
			grain = _rng.randf_range(0.35, 1.0)
			next = j + int(RATE * _rng.randf_range(0.002, 0.006))
		grain *= 0.996
		var f := fc * (1.0 + 0.12 * sin(TAU * 6.0 * t) + _rng.randf_range(-0.04, 0.04))
		var w := TAU * f / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		var y := x * (1.0 - r) * 2.0 * sin(w) + 2.0 * r * cos(w) * y1 - r * r * y2
		y2 = y1
		y1 = y
		lp += 0.2 * (x - lp)
		var env := sin(clampf(t / dur, 0.0, 1.0) * PI)
		tmp[j] = (y * 4.0 + lp * 0.25) * grain * env
		peak = maxf(peak, absf(tmp[j]))
	_add_scaled(buf, start, tmp, amp / peak)

# The heel of a hand, or a body, hitting something: a dull, low burst.
static func _slap(buf: PackedFloat32Array, start: int, amp: float, low := 110.0) -> void:
	var n := int(RATE * 0.09)
	var tmp := PackedFloat32Array()
	tmp.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var peak := 0.0001
	for j in n:
		var t := float(j) / RATE
		lp += 0.22 * (_rng.randf_range(-1.0, 1.0) - lp)
		lp2 += 0.3 * (lp - lp2)
		tmp[j] = lp2 * exp(-t * 75.0) * 1.6 + sin(TAU * low * t) * exp(-t * 42.0) * 0.45
		peak = maxf(peak, absf(tmp[j]))
	_add_scaled(buf, start, tmp, amp / peak)

# A coil spring winding up under a pull: friction with a resonance climbing in it.
static func _spring(buf: PackedFloat32Array, start: int, dur: float, amp: float) -> void:
	var n := int(RATE * dur)
	var tmp := PackedFloat32Array()
	tmp.resize(n)
	var y1 := 0.0
	var y2 := 0.0
	var r := 0.996
	var peak := 0.0001
	for j in n:
		var t := float(j) / RATE
		var w := TAU * lerpf(1500.0, 3100.0, t / dur) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		var y := x * (1.0 - r) * 2.0 * sin(w) + 2.0 * r * cos(w) * y1 - r * r * y2
		y2 = y1
		y1 = y
		tmp[j] = y * sin(clampf(t / dur, 0.0, 1.0) * PI)
		peak = maxf(peak, absf(tmp[j]))
	_add_scaled(buf, start, tmp, amp / peak)
	_slide(buf, start, dur, amp * 0.6, 2600.0)

static func _add_scaled(buf: PackedFloat32Array, start: int, tmp: PackedFloat32Array, k: float) -> void:
	for j in tmp.size():
		var idx := start + j
		if idx >= 0 and idx < buf.size():
			buf[idx] += tmp[j] * k

# Everything summed, rounded off at the top rather than cut.
static func _soft(buf: PackedFloat32Array) -> AudioStreamWAV:
	for i in buf.size():
		buf[i] = tanh(buf[i] * 1.2) * 0.9
	return _wav(buf)

static func _at(t: float) -> int:
	return int(t * RATE)

# ---- the Rooftops torn (2026-12-07): what Rain's lightning breaks there ----

# A plank bridge giving way: its timber groaning under the gale, the crack as it
# goes, splinters running off the break, and the deck knocking away down the gap.
static func _make_rt_snap() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(2.3))
	_slide(buf, 0, 0.6, 0.35, 380.0)                    # the groan
	_slide(buf, _at(0.15), 0.45, 0.25, 620.0)
	var at := _at(0.55)
	_knock(buf, at, 160.0, 1.0, 22.0, 0.55, 6)          # the beam's body as it cracks
	_slap(buf, at, 0.9, 90.0)
	var n := _at(0.04)
	for j in n:                                          # the snap: a burst of bright noise
		buf[at + j] += _rng.randf_range(-1.0, 1.0) * (1.0 - float(j) / float(n)) * 0.9
	for k in 18:                                         # splinters
		var t := 0.58 + pow(_rng.randf(), 1.5) * 0.6
		_knock(buf, _at(t), _rng.randf_range(700.0, 2200.0), _rng.randf_range(0.12, 0.4) * (1.6 - t), _rng.randf_range(60.0, 140.0), 0.45, 4)
	for k in 4:                                          # the deck knocking away down the tower
		var t := 1.0 + float(k) * _rng.randf_range(0.2, 0.32)
		_knock(buf, _at(t), _rng.randf_range(110.0, 180.0), 0.5 * pow(0.7, float(k)), 30.0, 0.5, 5)
	return _soft(buf)

# Steel letting go: a water tower's frame buckling under the gale, a long low
# groan with the bolts popping in it and a leg folding, the frame rung by it.
static func _make_rt_groan() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(2.6))
	_slide(buf, 0, 1.6, 0.5, 170.0)
	_slide(buf, _at(0.3), 1.4, 0.35, 260.0)
	_slide(buf, _at(0.9), 1.2, 0.3, 120.0)
	for k in 6:                                          # the bolts letting go
		var t := 0.4 + float(k) * _rng.randf_range(0.15, 0.3)
		_knock(buf, _at(t), _rng.randf_range(420.0, 900.0), 0.35, 45.0, 0.6, 5)
	_knock(buf, _at(1.25), 72.0, 0.8, 5.0, 0.75, 6)     # a leg folding: the frame rung
	return _soft(buf)

# A neon sign shorting out: its transformer's buzz stuttering, crackling, a last
# pop and the glass ticking as it dies.
static func _make_rt_short() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.9))
	var ph := 0.0
	var on := true
	var next := 0
	for i in buf.size():
		if i >= next:
			on = _rng.randf() < 0.6
			next = i + int(RATE * _rng.randf_range(0.01, 0.06))
		var t := float(i) / RATE
		ph = fmod(ph + 100.0 / RATE, 1.0)
		var buzz := (ph * 2.0 - 1.0) * 0.5 + (0.4 if ph < 0.08 else 0.0)
		buf[i] = (buzz * 0.35 + _rng.randf_range(-1.0, 1.0) * 0.12) * (1.0 if on else 0.06) * clampf(1.0 - t / 0.7, 0.0, 1.0)
	for k in 12:
		_pop(buf, _at(_rng.randf() * 0.65), _rng.randf_range(0.2, 0.6))
	_pop(buf, _at(0.68), 0.9)
	_knock(buf, _at(0.68), 1800.0, 0.3, 90.0, 0.5, 4)
	return _soft(buf)

# The flashlight's tail switch (player.gd): a thumb on the rubber cap, the
# switch's spring giving, the contact snapping over. (Played higher on, lower off.)
static func _make_torch() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.16))
	_knock(buf, 0, 900.0, 0.22, 60.0, 0.25)            # (the thumb on the cap)
	_knock(buf, _at(0.026), 3600.0, 0.5, 120.0, 0.5)   # the snap
	_knock(buf, _at(0.027), 6100.0, 0.2, 150.0, 0.45)
	_knock(buf, _at(0.03), 1400.0, 0.25, 80.0, 0.35)   # the body of the light
	return _soft(buf)

# A word of the Bad Man's taunt slamming up (tagyou.gd): a dead thud under a
# burst of crushed static, his chip's grit, cut off short.
static func _make_bm_tag() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.2))
	_knock(buf, 0, 62.0, 0.7, 28.0, 0.15, 3)
	_knock(buf, 0, 140.0, 0.3, 45.0, 0.2, 3)
	var held := 0.0
	var hold := int(RATE / 1900.0)
	for i in _at(0.085):
		if i % hold == 0:
			held = _rng.randf_range(-1.0, 1.0)
		var t := float(i) / RATE
		buf[i] += snappedf(held, 0.25) * 0.28 * (1.0 - t / 0.085)
	return _soft(buf)

# A reserve's drop shell opening (dropshell.gd): its bolts going in a ragged
# string, the charge under its tail, a rush of the gas, then its four petals
# coming down on the ground about it close together, each a heavy plate
# ringing (they fall open over 0.42 s).
static func _make_shell_open() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(1.3))
	for k in 5:
		_knock(buf, _at(0.011 * float(k) + _rng.randf_range(0.0, 0.006)), 2300.0 + 260.0 * float(k), 0.5, 150.0, 0.5)
	_knock(buf, _at(0.03), 52.0, 0.95, 16.0, 0.3, 3)
	_puff(buf, _at(0.03), 0.5, 0.45, 0.4)
	for k in 4:
		var at := _at(0.42 + 0.028 * float(k) + _rng.randf_range(0.0, 0.014))
		_knock(buf, at, 85.0 + 22.0 * float(k), 0.8, 20.0, 0.45, 5)
		_knock(buf, at, 590.0 + 75.0 * float(k), 0.32, 28.0, 0.55, 5)
	return _soft(buf)

# ---- the SMG's reload: a polymer magazine in a steel well, a steel bolt ----

# Magazine out: the paddle pressed, the mag dragged down out of the well, its
# lip knocking the well's edge as it clears.
static func _make_smg_mag_out() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.32))
	_knock(buf, 0, 3400.0, 0.3, 95.0, 0.45)
	_knock(buf, _at(0.004), 1650.0, 0.18, 70.0, 0.4)
	_slide(buf, _at(0.012), 0.1, 0.22, 2100.0)
	_knock(buf, _at(0.115), 520.0, 0.42, 60.0, 0.35)
	_knock(buf, _at(0.117), 2600.0, 0.16, 85.0, 0.4)
	return _soft(buf)

# Magazine in: up the well, the polymer seating, the catch snapping over it, a
# palm on its base.
static func _make_smg_mag_in() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.32))
	_slide(buf, 0, 0.055, 0.2, 1900.0)
	_knock(buf, _at(0.058), 430.0, 0.55, 55.0, 0.3)
	_knock(buf, _at(0.06), 2900.0, 0.45, 85.0, 0.5)
	_knock(buf, _at(0.064), 4800.0, 0.16, 120.0, 0.4)
	_slap(buf, _at(0.068), 0.42)
	return _soft(buf)

# The charging handle hauled back: fingers on it, the spring winding up, the
# handle fetching up hard against its stop.
static func _make_smg_charge() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.24))
	_knock(buf, 0, 3800.0, 0.16, 110.0, 0.4)
	_spring(buf, _at(0.008), 0.075, 0.24)
	_knock(buf, _at(0.085), 1450.0, 0.6, 50.0, 0.5)
	_knock(buf, _at(0.087), 3100.0, 0.24, 90.0, 0.4)
	return _soft(buf)

# Let go: the bolt runs forward on its spring and slams into battery, heavy
# steel on steel, the gun ringing with it a moment.
static func _make_smg_bolt() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.34))
	_slide(buf, 0, 0.017, 0.14, 2600.0)
	_knock(buf, _at(0.017), 820.0, 0.85, 32.0, 0.55, 6)
	_knock(buf, _at(0.018), 2300.0, 0.38, 60.0, 0.45)
	_slap(buf, _at(0.017), 0.3, 120.0)
	_knock(buf, _at(0.03), 5200.0, 0.1, 140.0, 0.4)
	return _soft(buf)

# ---- what you pick up ----

# An ammo can: its lid clacking, the can's body, the rounds in it chinking
# against each other and settling.
static func _make_pickup_ammo() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.42))
	_knock(buf, 0, 1250.0, 0.55, 42.0, 0.6)
	_knock(buf, _at(0.002), 2700.0, 0.28, 70.0, 0.45)
	_knock(buf, _at(0.001), 310.0, 0.32, 45.0, 0.3)
	var at := 0.018
	for k in 9:
		_knock(buf, _at(at), _rng.randf_range(3800.0, 6600.0), _rng.randf_range(0.12, 0.28), _rng.randf_range(70.0, 110.0), 0.5, 4)
		at += _rng.randf_range(0.008, 0.03)
	_knock(buf, _at(0.22), 1550.0, 0.3, 55.0, 0.5)
	return _soft(buf)

# A medic's hard case: a hand on the polymer, its two latches snapping, the
# dressings inside shifting.
static func _make_pickup_med() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.42))
	_knock(buf, 0, 640.0, 0.42, 55.0, 0.35)
	_slap(buf, 0, 0.3, 140.0)
	for lt: float in [0.06, 0.12]:
		_knock(buf, _at(lt), 3300.0 * _rng.randf_range(0.95, 1.05), 0.42, 95.0, 0.45)
		_knock(buf, _at(lt + 0.001), 900.0, 0.24, 70.0, 0.3)
	_rustle(buf, _at(0.15), 0.17, 0.22)
	_knock(buf, _at(0.3), 330.0, 0.25, 50.0, 0.3)
	return _soft(buf)

# A kill: a dull, heavy thwack you feel, a body's weight dropping under it, and
# a crisp edge on top so it cuts through a firefight. Nothing in it is a tone.
static func _make_kill() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.32))
	var ph := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		ph += TAU * lerpf(96.0, 52.0, minf(t / 0.12, 1.0)) / RATE
		buf[i] = sin(ph) * exp(-t * 16.0) * 0.5
	_knock(buf, 0, 170.0, 0.7, 26.0, 0.45, 4)
	_slap(buf, 0, 0.5, 90.0)
	_knock(buf, _at(0.002), 2300.0, 0.22, 75.0, 0.45, 4)
	return _soft(buf)

# ---- the rest of the 8-bit sounds, made real (2026-11-16, asked for: "upgrade
# the remaining 8-bit sounds, period"): the hit and headshot ticks, the
# shop's take, a medkit used, AEGIS, the warden's grenade fuse, the drone's
# lock, the heartbeat, the tube launch, and the marksman's tell. Each was a
# sine or square tone with an envelope; each is struck, rubbed or blown now. ----

# Air through a gap: noise with the low end taken out, a quick rise and a
# fall over `dur`.
static func _puff(buf: PackedFloat32Array, start: int, dur: float, amp: float, bright := 0.6) -> void:
	var n := int(RATE * dur)
	var tmp := PackedFloat32Array()
	tmp.resize(n)
	var lp := 0.0
	var peak := 0.0001
	for j in n:
		var t := float(j) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lp += (1.0 - bright) * 0.5 * (x - lp)
		tmp[j] = (x - lp) * minf(t / 0.003, 1.0) * exp(-t * 4.0 / dur)
		peak = maxf(peak, absf(tmp[j]))
	_add_scaled(buf, start, tmp, amp / peak)

# A struck thing whose ring is pulled down in pitch as it goes (a ricochet
# whining off, a tube emptying): noise rung through one resonance sliding from
# `f0` to `f1` over `dur`.
static func _whine(buf: PackedFloat32Array, start: int, dur: float, f0: float, f1: float, amp: float, r := 0.997) -> void:
	var n := int(RATE * dur)
	var tmp := PackedFloat32Array()
	tmp.resize(n)
	var y1 := 0.0
	var y2 := 0.0
	var peak := 0.0001
	for j in n:
		var t := float(j) / RATE
		var w := TAU * lerpf(f0, f1, sqrt(t / dur)) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		var y := x * (1.0 - r) * 2.0 * sin(w) + 2.0 * r * cos(w) * y1 - r * r * y2
		y2 = y1
		y1 = y
		tmp[j] = y * minf(t / 0.002, 1.0) * exp(-t * 3.0 / dur)
		peak = maxf(peak, absf(tmp[j]))
	_add_scaled(buf, start, tmp, amp / peak)

# A hit landing: a crisp tick off something hard, with a touch of body under
# it. (It is every confirm in the game, pitched: up for a headshot, down for a
# refusal, the swap menu's ticks.)
static func _make_marker() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.1))
	_knock(buf, 0, 2700.0, 0.6, 140.0, 0.55, 4)
	_knock(buf, _at(0.0005), 5200.0, 0.22, 220.0, 0.4, 3)
	_slap(buf, 0, 0.16, 180.0)
	return _soft(buf)

# Taking a thing: a hand on it, a clamp letting go of it, its weight settling.
# (The shop's take and the swap menu's.)
static func _make_pickup() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.36))
	_rustle(buf, 0, 0.08, 0.22)
	_knock(buf, _at(0.05), 900.0, 0.5, 45.0, 0.5)
	_knock(buf, _at(0.052), 2400.0, 0.24, 80.0, 0.45)
	_slap(buf, _at(0.05), 0.32, 120.0)
	_knock(buf, _at(0.16), 1300.0, 0.28, 60.0, 0.45)
	return _soft(buf)

# A medkit used: the case's latch, the dressing torn out of its packet, the
# injector's click and its gas.
static func _make_heal() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.95))
	_knock(buf, 0, 3300.0, 0.32, 95.0, 0.45)
	_rustle(buf, _at(0.05), 0.26, 0.3)
	_knock(buf, _at(0.4), 2100.0, 0.48, 70.0, 0.5)         # (injector.gd JAB)
	_knock(buf, _at(0.401), 4400.0, 0.18, 130.0, 0.4)
	_puff(buf, _at(0.405), 0.42, 0.3, 0.75)
	return _soft(buf)

# AEGIS: a blow glancing off you, as a round glances off steel: the strike,
# and the whine of it going away.
static func _make_aegis() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.5))
	_knock(buf, 0, 2200.0, 0.55, 60.0, 0.55)
	_knock(buf, _at(0.001), 4600.0, 0.25, 140.0, 0.4)
	_whine(buf, _at(0.006), 0.42, 3900.0, 2100.0, 0.32)
	return _soft(buf)

# The warden's grenade fuse: a hard tick from its striker and the fizz of the
# fuse burning. It repeats faster as it runs down (handgrenade.gd); this is one.
static func _make_nade_tick() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.12))
	_knock(buf, 0, 4600.0, 0.55, 160.0, 0.5, 4)
	_knock(buf, _at(0.002), 2100.0, 0.24, 110.0, 0.45)
	_puff(buf, _at(0.003), 0.1, 0.24, 0.8)
	return _soft(buf)

# The drone's tell: its servos spinning the barrels up, the gear-train
# ticking faster, and the lock: three clacks of the relay as it comes on to you.
static func _make_drone_lock() -> AudioStreamWAV:
	var dur := 0.48
	var buf := PackedFloat32Array()
	buf.resize(_at(dur))
	var y1 := 0.0
	var y2 := 0.0
	var z1 := 0.0
	var z2 := 0.0
	var r := 0.994
	for i in buf.size():
		var t := float(i) / RATE
		var u := t / dur
		var f := lerpf(220.0, 1300.0, pow(u, 0.8))
		var x := _rng.randf_range(-1.0, 1.0)
		var w := TAU * f / RATE
		var y := x * (1.0 - r) * 2.0 * sin(w) + 2.0 * r * cos(w) * y1 - r * r * y2
		y2 = y1
		y1 = y
		var w2 := TAU * f * 2.0 / RATE
		var z := x * (1.0 - r) * 2.0 * sin(w2) + 2.0 * r * cos(w2) * z1 - r * r * z2
		z2 = z1
		z1 = z
		buf[i] = (y * 14.0 + z * 6.0) * smoothstep(0.0, 0.06, t) * (0.35 + 0.4 * u)
	var at := 0.02
	while at < 0.26:
		_knock(buf, _at(at), _rng.randf_range(3000.0, 4200.0), 0.08, 160.0, 0.4, 3)
		at += lerpf(0.035, 0.012, at / 0.26)
	for b: float in [0.27, 0.34, 0.41]:
		_knock(buf, _at(b), 1800.0, 0.42, 90.0, 0.5)
		_knock(buf, _at(b + 0.001), 4200.0, 0.18, 140.0, 0.4)
	return _soft(buf)

# Your own heart, badly hurt: two muffled thumps up through the chest.
static func _make_heartbeat() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.5))
	for k in 2:
		var at := 0.0 if k == 0 else 0.17
		var a := 1.0 if k == 0 else 0.72
		_knock(buf, _at(at), 52.0, 0.8 * a, 20.0, 0.35, 3)
		_slap(buf, _at(at), 0.45 * a, 60.0)
	return _soft(buf)

# A round thrown out of a tube (a mortar, a launcher): the pressure kick, the
# tube ringing hollow and dropping as it empties, and the gas after it.
static func _make_launch() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.26))
	_slap(buf, 0, 0.7, 90.0)
	_whine(buf, 0, 0.16, 430.0, 118.0, 0.55, 0.993)
	_knock(buf, 0, 480.0, 0.28, 30.0, 0.4)
	_slide(buf, _at(0.01), 0.14, 0.24, 700.0)
	return _soft(buf)

# The marksman's tell as he puts his eye to the glass: his rifle's bolt worked,
# up, back, home and down.
static func _make_sniper_bolt() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.26))
	_knock(buf, 0, 2600.0, 0.36, 90.0, 0.5)
	_slide(buf, _at(0.02), 0.06, 0.2, 2400.0)
	_knock(buf, _at(0.085), 1700.0, 0.55, 70.0, 0.5)
	_slide(buf, _at(0.1), 0.035, 0.14, 2600.0)
	_knock(buf, _at(0.14), 2300.0, 0.5, 80.0, 0.5)
	_knock(buf, _at(0.142), 900.0, 0.22, 60.0, 0.35)
	return _soft(buf)

# ---- C4 (c4.gd) ----

# A charge set down: the brick's dull weight on the ground, and the arming
# switch on its detonator snapping over.
static func _make_c4_plant() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.3))
	_slap(buf, 0, 0.5, 140.0)
	_knock(buf, 0, 420.0, 0.38, 60.0, 0.3)
	_knock(buf, _at(0.09), 3200.0, 0.34, 120.0, 0.45)
	_knock(buf, _at(0.092), 1700.0, 0.2, 90.0, 0.4)
	return _soft(buf)

# ---- a minelayer's mine (mine.gd) ----

# Dropped onto the ground: a steel drum's dull clang and its weight settling.
static func _make_mine_land() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.35))
	_slap(buf, 0, 0.55, 120.0)
	_knock(buf, 0, 310.0, 0.45, 38.0, 0.45)
	_knock(buf, _at(0.002), 980.0, 0.22, 70.0, 0.4)
	_slap(buf, _at(0.07), 0.2, 150.0)
	return _soft(buf)

# Its light's tick: a small relay snapping in the casing.
static func _make_mine_tick() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.08))
	_knock(buf, 0, 4100.0, 0.6, 180.0, 0.5)
	_knock(buf, _at(0.0015), 2300.0, 0.3, 140.0, 0.4)
	return _soft(buf)

# The Penthouse's hung glass set swinging by the thunder: a few hundred small
# drops touching, thick at first, then fewer and further apart.
static func _make_glass_rain() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(2.6))
	for i in 150:
		var u := pow(_rng.randf(), 1.9)
		var at := 0.02 + 2.0 * u
		_knock(buf, _at(at), _rng.randf_range(1900.0, 5200.0), _rng.randf_range(0.03, 0.16) * (1.0 - 0.65 * u), _rng.randf_range(16.0, 42.0), 0.35, 4)
	return _soft(buf)

# Stepped on: the pressure plate going down under a boot, and the striker cocking.
# Two steel balls of a desk toy meeting: a hard, bright knock with a short
# ring in it, and the frame under it.
static func _make_cradle() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.14))
	_knock(buf, 0, 4700.0, 0.6, 150.0, 0.55, 5)
	_knock(buf, _at(0.0004), 8900.0, 0.32, 240.0, 0.4, 3)
	_knock(buf, 0, 1850.0, 0.1, 110.0, 0.3, 3)
	return _soft(buf)

# A wall clock's escapement: a dry wooden tick, the case answering it.
static func _make_clock_tick() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.09))
	_knock(buf, 0, 2300.0, 0.5, 190.0, 0.45, 4)
	_knock(buf, _at(0.0015), 780.0, 0.26, 105.0, 0.3, 3)
	return _soft(buf)

static func _make_mine_click() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.2))
	_knock(buf, 0, 1900.0, 0.7, 90.0, 0.55)
	_knock(buf, _at(0.001), 4400.0, 0.3, 150.0, 0.4)
	_spring(buf, _at(0.008), 0.05, 0.14)
	_knock(buf, _at(0.06), 2700.0, 0.55, 120.0, 0.5)
	return _soft(buf)

# The firing device squeezed: two hard clacks of its lever, its spring under them.
static func _make_c4_clacker() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.26))
	_knock(buf, 0, 1500.0, 0.6, 70.0, 0.5)
	_knock(buf, _at(0.001), 3600.0, 0.28, 120.0, 0.4)
	_spring(buf, _at(0.01), 0.06, 0.12)
	_knock(buf, _at(0.085), 1300.0, 0.7, 65.0, 0.5)
	_knock(buf, _at(0.086), 3100.0, 0.3, 120.0, 0.4)
	return _soft(buf)

# ---- THE ERILIM (2026-12-16): its jets, its lock, its missiles ----

# A two-pole resonator rung by `x`: a narrow band of the noise, not a tone.
static func _ring(st: PackedFloat32Array, x: float, f: float, r: float) -> float:
	var y := 2.0 * r * cos(TAU * f / RATE) * st[0] - r * r * st[1] + x * (1.0 - r)
	st[1] = st[0]
	st[0] = y
	return y

static func _rms(buf: PackedFloat32Array) -> float:
	var s := 0.0
	for v in buf:
		s += v * v
	return sqrt(s / maxf(float(buf.size()), 1.0))

# Its lift jets, as a seamless loop: a deep roar of air, the hiss over it, and
# the turbines' whine (two narrow bands of the noise a little apart, so they
# beat), the roar swelling with the gusts of the exhaust.
static func _make_er_jets() -> AudioStreamWAV:
	var fade := _at(0.2)
	var n := _at(1.2) + fade
	var roar := PackedFloat32Array()
	var hiss := PackedFloat32Array()
	var whine := PackedFloat32Array()
	roar.resize(n)
	hiss.resize(n)
	whine.resize(n)
	var lo := 0.0
	var lo2 := 0.0
	var mid := 0.0
	var s1 := PackedFloat32Array([0.0, 0.0])
	var s2 := PackedFloat32Array([0.0, 0.0])
	var s3 := PackedFloat32Array([0.0, 0.0])
	var gust := 0.0
	var gv := 0.0
	for i in n:
		var x := _rng.randf_range(-1.0, 1.0)
		lo += 0.018 * (x - lo)
		lo2 += 0.05 * (lo - lo2)
		mid += 0.2 * (x - mid)
		gv += _rng.randf_range(-1.0, 1.0) * 0.002 - gv * 0.0004
		gust = clampf(gust + gv * 0.01, -0.35, 0.35)
		roar[i] = lo2 * (1.0 + gust)
		hiss[i] = x - mid
		whine[i] = _ring(s1, x, 2650.0, 0.9992) + _ring(s2, x, 2674.0, 0.9992) + 0.5 * _ring(s3, x, 5310.0, 0.999)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rr := 1.0 / maxf(_rms(roar), 1e-6)
	var rh := 1.0 / maxf(_rms(hiss), 1e-6)
	var rw := 1.0 / maxf(_rms(whine), 1e-6)
	for i in n:
		buf[i] = roar[i] * rr * 1.0 + hiss[i] * rh * 0.16 + whine[i] * rw * 0.22
	var m := n - fade
	for i in fade:
		var u := float(i) / float(fade)
		buf[i] = buf[i] * u + buf[m + i] * (1.0 - u)
	buf.resize(m)
	_norm(buf, 0.75)
	var s := _wav(buf)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = m - 1
	return s

# One tick of the lock warning in your helmet: a hard, bright electronic knock.
static func _make_er_lock() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(0.06))
	_knock(buf, 0, 3400.0, 0.6, 260.0, 0.65, 4)
	_knock(buf, _at(0.001), 5200.0, 0.3, 320.0, 0.5, 3)
	return _soft(buf)

# A missile leaving its tube: the ejection charge's crack, a low thump in the
# bay, then the motor lighting a tenth of a second on, a roar brightening as it
# runs up and dying away down range.
static func _make_er_launch() -> AudioStreamWAV:
	var n := _at(1.0)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lo := 0.0
	var band := 0.0
	var band2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lo += 0.012 * (x - lo)
		var k := lerpf(0.06, 0.45, clampf((t - 0.08) / 0.25, 0.0, 1.0))
		band += k * (x - band)
		band2 += 0.02 * (band - band2)
		var crack := x * exp(-t * 140.0) * 0.9
		var thump := lo * exp(-t * 18.0) * 6.0
		var motor := (band - band2) * smoothstep(0.07, 0.13, t) * exp(-maxf(t - 0.12, 0.0) * 3.2) * 1.6
		buf[i] = crack + thump + motor
	_norm(buf, 0.9)
	for i in n:
		buf[i] = tanh(buf[i] * 1.5) * 0.85
	return _wav(buf)

# Its motor in flight, as a loop: a ragged roar with the crackle of the burn.
static func _make_er_missile() -> AudioStreamWAV:
	var fade := _at(0.15)
	var n := _at(0.9) + fade
	var buf := PackedFloat32Array()
	buf.resize(n)
	var a := 0.0
	var b := 0.0
	var pop := 0.0
	for i in n:
		var x := _rng.randf_range(-1.0, 1.0)
		a += 0.3 * (x - a)
		b += 0.03 * (a - b)
		if _rng.randf() < 0.003:
			pop = _rng.randf_range(0.5, 1.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
		pop *= 0.93
		buf[i] = (a - b) * 1.4 + b * 2.0 + pop * 0.5
	var m := n - fade
	for i in fade:
		var u := float(i) / float(fade)
		buf[i] = buf[i] * u + buf[m + i] * (1.0 - u)
	buf.resize(m)
	_norm(buf, 0.8)
	var s := _wav(buf)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = m - 1
	return s

# A missile shot out of the air: its casing cracking open, a hard metallic
# knock, and the motor's fuel fizzing out.
static func _make_er_pop() -> AudioStreamWAV:
	var n := _at(0.5)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hp := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		hp += 0.35 * (x - hp)
		buf[i] = x * exp(-t * 90.0) * 0.8 + (x - hp) * exp(-t * 7.0) * 0.25
	_knock(buf, 0, 1300.0, 0.5, 45.0, 0.55, 5)
	_knock(buf, _at(0.002), 2900.0, 0.25, 80.0, 0.5, 4)
	return _soft(buf)

# ---- the siege gun (siegegun.gd) ----

# Its horn: compressed air through two big trumpets a fifth apart, two blasts of
# it, a rasp in the throat as the valve opens, the hill giving it back.
static func _make_em_horn() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(3.6))
	var ph := [0.1, 0.4, 0.7, 0.2]
	var fs := [98.0, 98.6, 146.8, 147.5]
	var lo := 0.0
	var l1 := 0.0
	var l2 := 0.0
	for i in _at(2.7):
		var t := float(i) / RATE
		var e := 0.0
		for b: Vector2 in [Vector2(0.0, 0.85), Vector2(1.15, 1.45)]:
			e = maxf(e, smoothstep(0.0, 0.07, t - b.x) * (1.0 - smoothstep(b.y - 0.12, b.y, t - b.x)))
		var s := 0.0
		for k in 4:
			ph[k] = fposmod(float(ph[k]) + float(fs[k]) * (0.94 + 0.06 * e) / RATE, 1.0)
			s += 2.0 * float(ph[k]) - 1.0
		lo += 0.12 * (_rng.randf_range(-1.0, 1.0) - lo)
		var a := 1.0 - exp(-TAU * (300.0 + 1500.0 * e) / RATE)
		l1 += a * (s * 0.34 * (1.0 + lo * 1.4) - l1)
		l2 += a * (l1 - l2)
		buf[i] = (tanh(l2 * 2.2) * 0.8 + lo * 0.35) * e
	for tap: Vector2 in [Vector2(0.31, 0.22), Vector2(0.57, 0.14), Vector2(0.88, 0.08)]:
		for i in range(buf.size() - 1, _at(tap.x), -1):
			buf[i] += buf[i - _at(tap.x)] * tap.y
	_norm(buf, 0.9)
	return _wav(buf)

# The gun itself: a crack like the air torn, the charge under it down to where
# it is felt and not heard, the mount slammed back on its stops, and the report
# rolling off the hills for four seconds.
static func _make_em_shot() -> AudioStreamWAV:
	var dur := 5.2
	var buf := PackedFloat32Array()
	buf.resize(_at(dur))
	var ph := 0.0
	var lo := 0.0
	var mid := 0.0
	var deep := 0.0
	var roll := 0.0
	var next := 0.0
	var surge := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		ph += TAU * (24.0 + 62.0 * exp(-t * 5.0)) / RATE
		lo += 0.05 * (x - lo)
		mid += 0.32 * (x - mid)
		deep += 0.012 * (x - deep)
		var s := x * exp(-t * 60.0) * 1.1 + mid * exp(-t * 13.0) * 1.5          # the crack, the blast off the muzzle
		s += sin(ph) * exp(-t * 1.5) * 1.5 + lo * 4.4 * exp(-t * 3.4)           # the charge
		if t > next:                                                            # the hills, one after another
			next = t + _rng.randf_range(0.16, 0.42)
			surge = _rng.randf_range(0.5, 1.0)
		surge *= 1.0 - 2.6 / RATE
		roll += 0.0012 * (surge - roll)
		s += deep * 26.0 * roll * smoothstep(0.1, 0.5, t) * exp(-t * 0.62)
		buf[i] = s * minf((dur - t) * 2.0, 1.0)
	_knock(buf, _at(0.16), 58.0, 1.0, 5.5, 0.7, 6)           # the mount on its stops
	_knock(buf, _at(0.19), 190.0, 0.5, 9.0, 0.6, 5)
	for k in 9:                                              # what was loose on it
		_knock(buf, _at(_rng.randf_range(0.25, 1.1)), _rng.randf_range(500.0, 1500.0), _rng.randf_range(0.05, 0.16), 34.0, 0.5, 4)
	for i in buf.size():
		buf[i] = tanh(buf[i] * 1.15)
	_norm(buf, 0.97)
	return _wav(buf)

# Its breech: the screw let off, tons of door swung on a dry hinge and fetched
# up against its stop.
static func _make_em_breech() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(2.4))
	for k in 7:
		_knock(buf, _at(0.07 * float(k)), 620.0 + 30.0 * float(k), 0.22, 60.0, 0.5, 4)
	_knock(buf, _at(0.55), 150.0, 0.6, 16.0, 0.6, 6)
	_slide(buf, _at(0.6), 1.0, 0.32, 190.0)
	_slide(buf, _at(0.75), 0.8, 0.16, 520.0)
	_knock(buf, _at(1.62), 66.0, 1.0, 7.0, 0.75, 6)
	_knock(buf, _at(1.64), 240.0, 0.45, 12.0, 0.6, 6)
	_puff(buf, _at(1.7), 0.6, 0.2, 0.4)
	return _soft(buf)

# A shell run up the rail: a winch taking the weight, its chain link by link,
# the shell groaning on the rollers, home.
static func _make_em_ram() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(_at(5.6))
	_puff(buf, 0, 0.4, 0.25, 0.5)
	_slide(buf, _at(0.15), 4.7, 0.2, 130.0)
	_slide(buf, _at(0.3), 4.4, 0.1, 340.0)
	var t := 0.2
	while t < 4.8:
		_knock(buf, _at(t), _rng.randf_range(330.0, 420.0), _rng.randf_range(0.16, 0.26), 42.0, 0.55, 5)
		t += 0.105
	_knock(buf, _at(4.95), 60.0, 1.0, 7.0, 0.7, 6)
	_knock(buf, _at(4.97), 210.0, 0.4, 14.0, 0.6, 5)
	return _soft(buf)

# Its shell coming down in the city, miles off: a thump through the ground and
# a long soft roll after it.
static func _make_em_far() -> AudioStreamWAV:
	var dur := 4.0
	var buf := PackedFloat32Array()
	buf.resize(_at(dur))
	var lo := 0.0
	var l2 := 0.0
	var ph := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		lo += 0.02 * (_rng.randf_range(-1.0, 1.0) - lo)
		l2 += 0.04 * (lo - l2)
		ph += TAU * (31.0 + 22.0 * exp(-t * 6.0)) / RATE
		buf[i] = (sin(ph) * exp(-t * 3.4) * 0.8 + l2 * 11.0 * exp(-t * 1.2) * (1.0 + 0.5 * sin(t * 9.0 + sin(t * 4.1)))) * minf(t * 24.0, 1.0) * minf((dur - t) * 2.0, 1.0)
	_norm(buf, 0.85)
	return _wav(buf)
