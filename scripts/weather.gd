extends Node3D
# THE STORM. A run's weather is coming in: every boss beaten moves every map
# with sky over it a state further on, all of them starting CLOUDY (main.gd:
# Main._storm, STORM_MAPS). Five states:
#   CLOUDY    the light gone flat and grey, a breeze, no rain
#   DRIZZLE   a fine rain, a little hiss, the fog thickening
#   RAIN      a steady rain, its hiss everywhere, lightning now and then
#   DOWNPOUR  heavy rain driven by the wind, curtains of it sweeping across,
#             thunder close; gusts lean on you out in the open, slow rounds
#             drift, and nobody sees much past 75 m
#   TYPHOON   the rain all but sideways, the air full of it and of whatever the
#             wind has torn loose, the sky lit every few seconds, the wind's
#             howl over everything; out in it the wind shoves you hard (a wall
#             at your back shelters you), rounds blow off line, and you, and
#             they, see 55 m
# On the Homestead the storm comes as snow, with five states of its own from
# a few flakes to a whiteout (W, _build_snow, _snow_tick, _apply_snow_sky). In the
# catacombs it is the drowned yard's, the one open sky down there: its rain,
# its lightning, its moonlight, its wind, and in the warren round it only the
# sound of it, faint.
#
# The rain is a column riding with you (no map rains everywhere at once), and
# it never stops for you: what stops is each drop, on whatever is over it. A
# map of the cover round you (_cover: the map as it was built, seen from
# above) ends a drop on the first roof, ledge or bough it meets, so under a
# porch it pours just past the eaves, and out in it none falls inside an open
# doorway. Under a roof only its sound changes. It is all "weather": THE
# RAIN's own storm mutes it, and this stands down while his falls (his rain is
# not ours to stop: it falls indoors).
#
# Everything is relative to how the map was made: a map built in the rain (the
# Catacombs, for its drowned yard) is lit for that, so CLOUDY lifts it and the
# states past RAIN take it further down.

const Sfx = preload("res://scripts/sfx.gd")
const Main = preload("res://scripts/main.gd")
const Build = preload("res://scripts/build.gd")

const NAMES := ["CLOUDY", "DRIZZLE", "RAIN", "DOWNPOUR", "TYPHOON"]
const OVERCAST := [0.6, 0.74, 0.86, 0.95, 1.0]   # how far the sky has clouded over, by state
const SUN_LEFT := [1.0, 0.25, 0.0, 0.0, 0.0]     # how much of the sun still shows in the sky by state, past the state a map was made in (2026-11-29: the Shoreline's shone on through the rain)
const BOX := 30.0          # half the column's width
const TOP := 22.0          # how high over you the drops start
# The cover map: COVER m either way round you, from COVER_LOW under your feet
# to COVER_HIGH over them (a roof higher than that is too high to keep the
# drops off), redrawn each time you have gone COVER_STEP from where it was
# last drawn. It sees only what is on BUILT_LAYER, and stops only what is on
# RAIN_LAYER (THE RAIN's downpour and the yard's own rain are not).
const COVER := 44.0
const COVER_LOW := 8.0
const COVER_HIGH := 34.0
const COVER_STEP := 2.0
const BUILT_LAYER := 1 << 18    # render layer 19: the map as it was built
const RAIN_LAYER := 1 << 19     # render layer 20: this storm's drops, splashes, curtains, debris
# Per state:
#  drops      raindrops in the column
#  len, fall  a streak's length (m), its fall (m/s)
#  wind, gust the wind (m/s, carrying the rain) and how much more it gusts
#  fog        fog density, at least this (a map with more keeps its own)...
#  fogx       ...or the map's own times this, relative to its base state
#  light      the sun, sky and ambient, as a fraction of a clear day's (relative to the base state)
#  sat        the colour left in it (likewise)
#  bolt       seconds between lightning, about (0: none)
#  hiss, howl the rain's and the wind's volume (dB)
#  push       how hard the wind leans on you out in it (m/s at its strongest)
#  drift      how hard it blows slow rounds off line (m/s^2)
#  sight      how far anyone sees (m)
#  sheets     curtains of rain sweeping across; debris: what the wind carries
const S := [
	{"drops": 0, "len": 0.5, "fall": 14.0, "wind": 2.5, "gust": 1.5, "fog": 0.0016, "fogx": 1.0, "light": 0.82, "sat": 0.9, "bolt": 0.0,
		"hiss": -80.0, "howl": -30.0, "push": 0.0, "drift": 0.0, "sight": 9999.0, "sheets": 0, "debris": 0},
	{"drops": 3000, "len": 0.45, "fall": 13.0, "wind": 3.5, "gust": 2.0, "fog": 0.0024, "fogx": 1.25, "light": 0.72, "sat": 0.86, "bolt": 0.0,
		"hiss": -24.0, "howl": -26.0, "push": 0.0, "drift": 0.0, "sight": 9999.0, "sheets": 0, "debris": 0},
	{"drops": 9000, "len": 0.9, "fall": 24.0, "wind": 5.5, "gust": 3.0, "fog": 0.003, "fogx": 1.6, "light": 0.62, "sat": 0.82, "bolt": 22.0,
		"hiss": -13.0, "howl": -21.0, "push": 0.0, "drift": 0.0, "sight": 9999.0, "sheets": 0, "debris": 0},
	{"drops": 15000, "len": 1.3, "fall": 29.0, "wind": 11.0, "gust": 6.0, "fog": 0.0065, "fogx": 2.6, "light": 0.5, "sat": 0.74, "bolt": 9.0,
		"hiss": -7.0, "howl": -13.0, "push": 1.5, "drift": 2.5, "sight": 75.0, "sheets": 16, "debris": 0},
	{"drops": 24000, "len": 1.5, "fall": 33.0, "wind": 26.0, "gust": 13.0, "fog": 0.015, "fogx": 6.0, "light": 0.38, "sat": 0.62, "bolt": 3.5,
		"hiss": -3.0, "howl": -4.0, "push": 3.4, "drift": 7.0, "sight": 55.0, "sheets": 42, "debris": 280},
]

# The Homestead's storm is snow, with five states of its own. The wind, how it
# leans on you and on slow rounds, how far anyone sees and the wind's howl are
# the storm's (S): a whiteout is a typhoon in white.
#   OVERCAST   the sky closed over, a few flakes wandering down
#   FLURRIES   a light snow on a rising breeze
#   SNOWFALL   a heavy snow, fat flakes thick in the air, drift beginning to
#              run, the far trees going
#   SNOWSTORM  the snow driven flat and streaking, streaming over the ground,
#              squalls of it blotting out the treeline; frost at the edges of
#              your sight; 75 m is all anyone sees
#   WHITEOUT   a blizzard: the air a white roar, ground and sky one colour, the
#              trees thirty metres off ghosts and nothing past them, the world
#              gone altogether in the gusts, frost closing in round your eyes
#              for as long as you stand out in it
# Per state:
#  flakes     soft flakes in the air round you; size (m), fall (m/s), life (s)
#  streaks    snow driven so hard it reads as streaks; streak: their length (m)
#  drift      streamers of snow running over the ground
#  sheets     squalls: curtains of it across the middle distance; sheet_a: how thick
#  fog        the fog's density (from SNOWFALL on it surges with the gusts)
#  light      the light left, of the map's own; sun: of that, how much is
#             still the sun's (a whiteout casts no shadows)
#  sat        the colour left
#  white      how far the sky and the fog have gone to one white
#  frost      how far frost creeps in from the edges of your sight, out in it
#  veil       how much of the world a gust takes, at its worst
#  seethe     the driven snow's hiss (dB)
#  bolt       seconds between thundersnow, about (0: none)
const AURORA := [0.75, 0.45, 0.12, 0.0, 0.0]     # how much of the Homestead's aurora still shows through, by state
const W := [
	{"flakes": 1000, "size": 0.07, "fall": 1.5, "life": 4.0, "streaks": 0, "streak": 0.0, "drift": 0, "sheets": 0, "sheet_a": 0.0,
		"fog": 0.0022, "light": 0.94, "sun": 0.85, "sat": 0.92, "white": 0.3, "frost": 0.0, "veil": 0.0, "seethe": -80.0, "bolt": 0.0},
	{"flakes": 3200, "size": 0.085, "fall": 1.9, "life": 4.0, "streaks": 0, "streak": 0.0, "drift": 0, "sheets": 0, "sheet_a": 0.0,
		"fog": 0.0042, "light": 0.86, "sun": 0.65, "sat": 0.84, "white": 0.5, "frost": 0.0, "veil": 0.0, "seethe": -34.0, "bolt": 0.0},
	{"flakes": 9500, "size": 0.12, "fall": 2.5, "life": 3.6, "streaks": 0, "streak": 0.0, "drift": 26, "sheets": 8, "sheet_a": 0.05,
		"fog": 0.009, "light": 0.76, "sun": 0.4, "sat": 0.7, "white": 0.7, "frost": 0.0, "veil": 0.04, "seethe": -24.0, "bolt": 0.0},
	{"flakes": 5000, "size": 0.1, "fall": 3.2, "life": 2.2, "streaks": 9000, "streak": 0.3, "drift": 90, "sheets": 26, "sheet_a": 0.075,
		"fog": 0.014, "light": 0.66, "sun": 0.18, "sat": 0.5, "white": 0.88, "frost": 0.3, "veil": 0.12, "seethe": -14.0, "bolt": 0.0},
	# WHITEOUT made worse 2026-12-09 (asked for: "more intense and worse for long
	# term visibility in particular"): fog 0.034 to 0.06 (about 90 m of sight to
	# 50), streaks 19000 to 26000, sheets 46 to 64 and thicker, the veil and frost
	# up, the volumetric fog x3.4 (2.2)
	{"flakes": 6500, "size": 0.09, "fall": 4.4, "life": 1.4, "streaks": 26000, "streak": 0.55, "drift": 240, "sheets": 64, "sheet_a": 0.14,
		"fog": 0.06, "light": 0.55, "sun": 0.04, "sat": 0.25, "white": 1.0, "frost": 0.7, "veil": 0.3, "seethe": -5.0, "bolt": 34.0},
]

var state := 0             # set before add_child (Main.storm_state)
var base := 0              # the state the map was built in (its own weather is that)
var snow := false          # the Homestead: the storm comes as snow
var yard := false          # the catacombs, the Cathedral: only one yard has sky over it
var yard_at := Vector3(0.0, 0.0, -211.0)   # ...here (the catacombs' drowned yard, unless main says otherwise),
var yard_ext := Vector2(31.0, 24.5)        # ...this big (its open shaft's half-size),
var yard_bolt := "_grave_lightning"       # ...and this is main's lightning for it
var yard_indoor := false   # the Cathedral: the yard is outside a window, never stood in (always under a roof; the rain's sound by how near the window you are)
var warren := false        # the Catacombs' typhoon: an open map's storm (its rain down the sinkholes), but under 22 m of earth everywhere else: no drift on rounds, no limit on sight, the thunder muffled under the roof

var _p: Node3D
var _env: Environment
var _sun: DirectionalLight3D
var _fills: Array = []     # [light, its energy]
var _store := {}
var _wind_dir := Vector3(1.0, 0.0, 0.0)
var _t := 0.0
var _gust := 0.0
var _drops: GPUParticles3D
var _drops_pm: ParticleProcessMaterial
var _splash: GPUParticles3D
var _sheets: GPUParticles3D
var _sheets_pm: ParticleProcessMaterial
var _debris: GPUParticles3D
var _debris_pm: ParticleProcessMaterial
var _cover: GPUParticlesCollisionHeightField3D
var _hiss: AudioStreamPlayer
var _howl: AudioStreamPlayer
var _flash: ColorRect
var _bolt_t := 6.0
var _probe_t := 0.0
var _roofed := false
var _sheltered := false
var _muted := false
var _shake_t := 0.0
var _hiss_db := -80.0      # the rain's hiss, or the snow's seethe, at this state
# the snow (the Homestead): _build_snow, _snow_tick
var _flakes: GPUParticles3D
var _flakes_pm: ParticleProcessMaterial
var _streaks: GPUParticles3D
var _streaks_pm: ParticleProcessMaterial
var _drift: GPUParticles3D
var _drift_pm: ParticleProcessMaterial
var _frost_mat: ShaderMaterial
var _frost_k := 0.0
var _veil_k := 0.0
var _fog0 := 0.0           # the state's fog, before the gusts surge it
var _sat_out := 1.0        # the colour left out in the snow, and what the map had (indoors most of it comes back)
var _sat_in := 1.0
var _ground_y := 0.0       # the ground under you (the drift runs over it)
var _roar: AudioStreamPlayer
var _whistle: AudioStreamPlayer
var _strikes: Array = []          # a strike's flash on the light, while it runs (step_up puts it out)
var _strike_from := [0.0, 0.0]      # ...and the sun and the sky as they were under it

func _ready() -> void:
	add_to_group("storm")
	_p = get_tree().get_first_node_in_group("player") as Node3D
	var game := get_parent()
	for c in game.get_children():
		if c is WorldEnvironment:
			_env = (c as WorldEnvironment).environment
		elif c is DirectionalLight3D:
			if (c as DirectionalLight3D).shadow_enabled and _sun == null:
				_sun = c
			else:
				_fills.append([c, (c as DirectionalLight3D).light_energy])
	# the wind's quarter: one per map, the same every time
	var a := float(Main._level) * 2.399 + 0.6
	_wind_dir = Vector3(cos(a), 0.0, sin(a))
	if yard:
		# the yard's own rain gives way to the storm's (its lightning already has: main)
		for w in get_tree().get_nodes_in_group("weather"):
			if w is GPUParticles3D or w is CPUParticles3D:
				w.emitting = false
				w.visible = false
			elif w is AudioStreamPlayer3D:
				# its rain's sound, made for the state it was built in: louder or
				# softer by the storm's hiss against that one, and none at all
				# when nothing falls (2026-12-08, asked for: it rained in the
				# yard's sound under a dry sky)
				var snd := w as AudioStreamPlayer3D
				if int(S[state]["drops"]) <= 0:
					snd.stop()
					snd.queue_free()
				else:
					if not snd.has_meta("db0"):
						snd.set_meta("db0", snd.volume_db)   # (as it was built: a storm stepped up reads it again)
					snd.volume_db = float(snd.get_meta("db0")) + minf(float(S[state]["hiss"]) - float(S[base]["hiss"]), 4.0)   # (the storm's own hiss rises over it: no more than 4 dB louder)
		_yard_sky()
	elif snow:
		# the map's own gentle snowfall gives way to the storm's (it falls straight
		# down whatever the wind is doing)
		for w in get_tree().get_nodes_in_group("weather"):
			if w is CPUParticles3D:
				w.queue_free()
		_ground_y = _p.global_position.y if _p != null else 0.0
		for curtain in get_tree().get_nodes_in_group("aurora"):
			var am := (curtain as MeshInstance3D).mesh.surface_get_material(0)
			if am is ShaderMaterial:
				(am as ShaderMaterial).set_shader_parameter("much", float(AURORA[state]))
			elif (curtain as MeshInstance3D).mesh is QuadMesh:
				(((curtain as MeshInstance3D).mesh as QuadMesh).material as StandardMaterial3D).albedo_color.a *= float(AURORA[state])
			(curtain as Node3D).visible = float(AURORA[state]) > 0.0
		_apply_snow_sky()
	else:
		_apply_sky()
	_build()
	var s: Dictionary = S[state]
	if not yard and not warren:       # (the warren is no place for the storm to reach)
		Main._wind_drift = _wind_dir * float(s["drift"])
		Main._storm_sight = float(s["sight"])
	_bolt_t = randf_range(3.0, maxf(_bolt_every(), 3.0))

func _exit_tree() -> void:
	Main._wind_push = Vector3.ZERO
	Main._wind_drift = Vector3.ZERO
	Main._storm_sight = 9999.0

# The drowned yard: its moonlight and its sky brighter or darker by the state
# against the rain it was made in; the warren's own light is left alone.
func _yard_sky() -> void:
	var light := float(S[state]["light"]) / float(S[base]["light"])
	var g := get_parent()
	var moon = g.get("_grave_moon")
	if moon is Light3D:
		var rest: float = float(g.get("_grave_moon_rest")) * lerpf(1.0, light, 0.85)
		g.set("_grave_moon_rest", rest)
		(moon as Light3D).light_energy = rest
	var oc = g.get("_oculus_moon")                 # (the rotunda's oculus, main _cata_oculus: the same sky)
	if oc is Light3D:
		var orest: float = float(g.get("_oculus_rest")) * lerpf(1.0, light, 0.85)
		g.set("_oculus_rest", orest)
		(oc as Light3D).light_energy = orest
	if _env != null and _env.sky != null and _env.sky.sky_material is ShaderMaterial:
		var sm := _env.sky.sky_material as ShaderMaterial
		for key in ["sky_col", "cloud_col"]:
			var was = sm.get_shader_parameter(key)
			if was is Color:
				sm.set_shader_parameter(key, (was as Color) * light)

# The light and the fog, taken down from what the map had, by how much worse
# this state is than the one it was built in.
func _apply_sky() -> void:
	var s: Dictionary = S[state]
	var b: Dictionary = S[base]
	var light := float(s["light"]) / float(b["light"])
	var k := float(state) / 4.0
	if _env != null:
		_store = {"fog": _env.fog_density, "vfog": _env.volumetric_fog_density, "amb": _env.ambient_light_energy,
			"bg": _env.background_energy_multiplier, "sat": _env.adjustment_saturation}
		# thicker, to at least the state's own, and never more than that much
		# again over what a foggy map (the Mire) already had
		var own: float = _env.fog_density if _env.fog_enabled else 0.0
		var rel := float(s["fogx"]) / float(b["fogx"])
		_env.fog_enabled = true
		_env.fog_density = maxf(minf(own * rel, own + float(s["fog"])), float(s["fog"]))
		if state > base:
			# a storm's air is dark: greyer, and darker as the light goes
			_env.fog_light_color = _env.fog_light_color.lerp(Color(0.3, 0.33, 0.37) * light, clampf(k * 1.1, 0.0, 0.9))
		if _env.volumetric_fog_enabled:
			_env.volumetric_fog_density *= minf(rel, 2.5)
			_env.volumetric_fog_albedo *= lerpf(1.0, light, 0.8)
		_env.ambient_light_energy *= lerpf(1.0, light, 0.7)
		_env.background_energy_multiplier *= light
		_env.adjustment_enabled = true
		_env.adjustment_saturation *= float(s["sat"]) / float(b["sat"])
	# the sky clouding over: on a sky drawn by the maps' cloud shader, the cover
	# thickens and greys and the sun's glow goes (a map built overcast only gets
	# what this state has past its own)
	var ov := float(OVERCAST[state])
	if base > 0:
		ov = maxf(0.0, (ov - float(OVERCAST[base])) / (1.0 - float(OVERCAST[base])))
	if _env != null and _env.sky != null and _env.sky.sky_material is ShaderMaterial:
		var sm := _env.sky.sky_material as ShaderMaterial
		if sm.get_shader_parameter("coverage") != null:
			var grey := {"zenith": Color(0.3, 0.33, 0.36), "horizon": Color(0.46, 0.48, 0.51), "glow": Color(0.5, 0.52, 0.55),
				"cloud_lit": Color(0.52, 0.54, 0.57), "cloud_dark": Color(0.2, 0.21, 0.24)}
			for key in grey:
				var was = sm.get_shader_parameter(key)
				if was is Color:
					sm.set_shader_parameter(key, (was as Color).lerp(grey[key] * light, ov))
			sm.set_shader_parameter("coverage", lerpf(float(sm.get_shader_parameter("coverage")), 0.96, ov))
			if state > base:                 # (a uniform never set reads null: it is there on every map drawn by this shader)
				sm.set_shader_parameter("sun_amt", float(SUN_LEFT[state]))
	if _env != null and state > base:
		_env.fog_sun_scatter *= float(SUN_LEFT[state])     # (the fog's own glow round the sun)
	if _sun != null:
		_sun.light_energy *= light
		_sun.light_color = _sun.light_color.lerp(Color(0.8, 0.83, 0.88), ov * 0.7)
		if not _sun.has_meta("dappled"):       # (through leaves, blurred wide, every patch of light came out in dots)
			_sun.shadow_blur = maxf(_sun.shadow_blur, 1.0 + 3.0 * ov)
	for f in _fills:
		(f[0] as DirectionalLight3D).light_energy = float(f[1]) * lerpf(1.0, light, 0.6)
		f[1] = (f[0] as DirectionalLight3D).light_energy

func _build() -> void:
	var s: Dictionary = S[state]
	var n := 0
	if snow:
		_build_snow()
		n = int(W[state]["flakes"])
	else:
		# the drops: crossed streaks turned along their flight, so a rain the wind
		# drives slantwise reads slantwise from any side
		n = int(s["drops"])
		if yard:
			n = int(float(n) * minf(1.0, yard_ext.x * yard_ext.y * 4.0 / 3600.0))   # (as many to the square metre as a column's)
		if n > 0:
			_drops_pm = ParticleProcessMaterial.new()
			Build.props(_drops_pm, {
				emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX,
				emission_box_extents = Vector3(yard_ext.x, 0.5, yard_ext.y) if yard else Vector3(BOX, 0.5, BOX),
				spread = 3.0, gravity = Vector3.ZERO, particle_flag_align_y = true,
				collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT,   # (gone on the first cover it meets)
			})
			_drops = GPUParticles3D.new()
			_drops.amount = n
			var fall := _fall()
			_drops.lifetime = (TOP + 4.0) / fall
			_drops.preprocess = _drops.lifetime
			Build.props(_drops, {
				local_coords = false, process_material = _drops_pm, draw_pass_1 = _streak_mesh(float(s["len"])),
				cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
				visibility_aabb = AABB(Vector3(-BOX - 60.0, -TOP - 8.0, -BOX - 60.0), Vector3(BOX * 2.0 + 120.0, TOP * 2.0 + 16.0, BOX * 2.0 + 120.0)),
				# a streak goes as its foot touches cover, so none ever pokes through a
				# roof; stepped at 60 a second, not 30, so it goes within half a metre
				# of the ground in a downpour, not a metre
				layers = 1 | RAIN_LAYER, collision_base_size = float(s["len"]) * 0.5,
				fixed_fps = 60,
			})
			_drops.add_to_group("weather")
			add_child(_drops)
			_aim_drops(float(s["wind"]))
			_splash = _splashes(int(minf(n / 9.0, 2200.0)))
	# curtains of rain sweeping across (in snow: squalls of it blotting out the
	# middle distance), and in the worst of it whatever the wind has torn loose:
	# leaves, twigs, scraps
	var sheets := int(W[state]["sheets"]) if snow else int(s["sheets"])
	if sheets > 0:
		var sm := Build.mat({
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED,
			transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
			albedo_color = Color(0.72, 0.76, 0.82, 0.05 if state == 3 else 0.075) if not snow else Color(0.93, 0.96, 1.0, float(W[state]["sheet_a"])),
			albedo_texture = _soft_tex(), billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
			vertex_color_use_as_albedo = true,
		})
		var sq := QuadMesh.new()
		sq.size = Vector2(14.0, 10.0)
		sq.material = sm
		_sheets_pm = ParticleProcessMaterial.new()
		Build.props(_sheets_pm, {
			emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX,
			emission_box_extents = Vector3(42.0, 3.0, 42.0), spread = 8.0, gravity = Vector3.ZERO,
			color_ramp = _life_ramp(),     # (it comes in from nothing: one born under cover stood there whole for a frame)
			collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT,   # (a curtain blown in under a roof is gone)
		})
		_sheets = GPUParticles3D.new()
		Build.props(_sheets, {
			amount = sheets, lifetime = 3.0, preprocess = 3.0, local_coords = false,
			process_material = _sheets_pm, draw_pass_1 = sq,
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			visibility_aabb = AABB(Vector3(-140.0, -20.0, -140.0), Vector3(280.0, 40.0, 280.0)),
			layers = 1 | RAIN_LAYER, collision_base_size = 0.5,
		})
		_sheets.add_to_group("weather")
		add_child(_sheets)
	if int(s["debris"]) > 0 and not snow:
		var dm := Build.mat({
			albedo_color = Color(0.2, 0.19, 0.13), roughness = 1.0, cull_mode = BaseMaterial3D.CULL_DISABLED,
		})
		var dq := QuadMesh.new()
		dq.size = Vector2(0.14, 0.09)
		dq.material = dm
		_debris_pm = ParticleProcessMaterial.new()
		Build.props(_debris_pm, {
			emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX,
			emission_box_extents = Vector3(34.0, 5.0, 34.0), spread = 22.0, gravity = Vector3(0.0, -2.0, 0.0),
			angular_velocity_min = -720.0, angular_velocity_max = 720.0, turbulence_enabled = true,
			turbulence_noise_strength = 6.0, particle_flag_rotate_y = true,
			collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT,
		})
		_debris = GPUParticles3D.new()
		Build.props(_debris, {
			amount = int(s["debris"]), lifetime = 2.6, preprocess = 2.6, local_coords = false,
			process_material = _debris_pm, draw_pass_1 = Main.FallbackArt.leaf() if Main._level == 14 and Main._typhoon else dq,
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			visibility_aabb = AABB(Vector3(-120.0, -20.0, -120.0), Vector3(240.0, 40.0, 240.0)),
			layers = 1 | RAIN_LAYER, collision_base_size = 0.05,
		})
		_debris.add_to_group("weather")
		add_child(_debris)
	# the cover over it all: in the drowned yard drawn once over the shaft,
	# elsewhere round you, wherever you go (_process)
	if n > 0 or sheets > 0:
		_mark_built()
		_cover = GPUParticlesCollisionHeightField3D.new()
		var ext := Vector3(yard_ext.x + 4.0, 0.0, yard_ext.y + 4.0) if yard else Vector3(COVER, 0.0, COVER)
		Build.props(_cover, {
			size = Vector3(ext.x * 2.0, COVER_LOW + COVER_HIGH, ext.z * 2.0),
			resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_1024,
			update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED,
			heightfield_mask = BUILT_LAYER, cull_mask = RAIN_LAYER,
		})
		add_child(_cover)
		_cover.global_position = (yard_at if yard or _p == null else _p.global_position) + Vector3(0.0, (COVER_HIGH - COVER_LOW) * 0.5, 0.0)
	# the sound of it, everywhere: the rain's hiss, or the driven snow's seethe
	_hiss_db = float(W[state]["seethe"]) if snow else float(s["hiss"])
	_hiss = AudioStreamPlayer.new()
	_hiss.stream = Sfx._stream("snow" if snow else "rain")
	_hiss.volume_db = _hiss_db
	add_child(_hiss)
	if _hiss.volume_db > -70.0:
		_hiss.play()
	_howl = AudioStreamPlayer.new()
	_howl.stream = Sfx._stream("wind")
	_howl.volume_db = float(s["howl"]) + (3.0 if snow else 0.0)
	add_child(_howl)
	_howl.play()
	if snow and state >= 3:
		# a snowstorm's wind has a body the rain's has not: the same air an octave
		# down, a roar under everything, and up above it a whistle the gusts bring
		_roar = AudioStreamPlayer.new()
		Build.props(_roar, {stream = Sfx._stream("wind"), pitch_scale = 0.55, volume_db = float(s["howl"]) - 4.0})
		add_child(_roar)
		_roar.play(3.0)
		_whistle = AudioStreamPlayer.new()
		Build.props(_whistle, {stream = Sfx._stream("wind"), pitch_scale = 1.85, volume_db = -40.0})
		add_child(_whistle)
		_whistle.play(6.0)
	# the flash, for a strike close by
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	_flash = ColorRect.new()
	_flash.color = Color(0.9, 0.93, 1.0, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_flash)

# ---- the Homestead's snow ----
const SNOW_R := 26.0         # the snow rides with you in a box this far either way...
const SNOW_H := 14.0         # ...and this high, from two metres under your feet
const DRIFT_LIFE := 2.4

# Frost on your sight, and the world taken by a gust: white creeping in from
# the edges in crystals (`frost`), and a veil over all of it (`veil`).
const FROST_SHADER := "shader_type canvas_item;
uniform float frost = 0.0;
uniform float veil = 0.0;
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	mat2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 5; i++) {
		s += a * noise(p);
		p = r * p * 2.03 + 17.0;
		a *= 0.5;
	}
	return s;
}
void fragment() {
	vec2 c = UV - 0.5;
	vec2 q = UV * vec2(1.78, 1.0);
	float edge = length(c * vec2(1.0, 1.12)) * 1.6;
	float n = fbm(q * 3.5);
	float fine = fbm(q * 15.0);
	float a = smoothstep(1.2 - frost * 0.85, 1.55 - frost * 0.5, edge + (n - 0.5) * 0.6) * smoothstep(0.0, 0.06, frost);
	a *= 0.7 + 0.6 * fine;
	a = clamp(a * 0.62, 0.0, 0.58);
	vec3 ice = mix(vec3(0.78, 0.86, 0.96), vec3(0.94, 0.97, 1.0), fine);
	COLOR = vec4(mix(vec3(0.94, 0.96, 1.0), ice, a / (a + veil + 0.0001)), clamp(a + veil, 0.0, 0.8));
}
"

# A flake's life in its alpha: in out of nothing, and out again (none pops).
func _life_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.14, 0.78, 1.0])
	g.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.0), Color.WHITE, Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

# Two soft quads crossed along +Y (the way it flies): one `wide` across the
# particle's Z (flat to the ground, for a wind that blows level), one `tall`
# across its X. A streak of driven snow, or a streamer of drift.
func _wisp_mesh(length: float, wide: float, tall: float, alpha: float) -> ArrayMesh:
	var mat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.95, 0.97, 1.0, alpha), albedo_texture = _soft_tex(),
		vertex_color_use_as_albedo = true, cull_mode = BaseMaterial3D.CULL_DISABLED,
		distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA,   # (one across your eye is a white bar)
		distance_fade_min_distance = 0.3, distance_fade_max_distance = 1.6,
	})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := length * 0.5
	for ax in [Vector3(0.0, 0.0, wide * 0.5), Vector3(tall * 0.5, 0.0, 0.0)]:
		var a: Vector3 = ax
		for v in [[-a + Vector3(0.0, -h, 0.0), Vector2(0.0, 0.0)], [a + Vector3(0.0, -h, 0.0), Vector2(1.0, 0.0)],
				[a + Vector3(0.0, h, 0.0), Vector2(1.0, 1.0)], [-a + Vector3(0.0, -h, 0.0), Vector2(0.0, 0.0)],
				[a + Vector3(0.0, h, 0.0), Vector2(1.0, 1.0)], [-a + Vector3(0.0, h, 0.0), Vector2(0.0, 1.0)]]:
			st.set_color(Color.WHITE)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var m := st.commit()
	m.surface_set_material(0, mat)
	return m

func _snow_emitter(amount: int, life: float, pm: ParticleProcessMaterial, mesh: Mesh, base: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	Build.props(p, {
		amount = amount, lifetime = life, preprocess = life, local_coords = false, process_material = pm,
		draw_pass_1 = mesh, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		visibility_aabb = AABB(Vector3(-160.0, -40.0, -160.0), Vector3(320.0, 80.0, 320.0)),
		layers = 1 | RAIN_LAYER, collision_base_size = base,
	})
	p.add_to_group("weather")
	add_child(p)
	return p

# The snow in the air. Not a column falling from overhead, as the rain is (in
# a wind a flake goes a hundred metres across for every few it falls, and a
# column's snow all passes over your head): a box of it round you, every flake
# born somewhere in the box and gone a moment later somewhere downwind, so the
# air you stand in is full of it at any wind. Soft flakes that tumble; from
# SNOWSTORM on, most of it driven so hard it is streaks; and low over the
# ground, the drift running in streamers.
func _build_snow() -> void:
	var w: Dictionary = W[state]
	var k := float(state) / 4.0
	var ramp := _life_ramp()
	var fmat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.96, 0.98, 1.0, 0.9), albedo_texture = _soft_tex(),
		billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES, billboard_keep_scale = true,
		vertex_color_use_as_albedo = true,
		distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA,
		distance_fade_min_distance = 0.25, distance_fade_max_distance = 1.3,
	})
	var fq := QuadMesh.new()
	fq.size = Vector2.ONE
	fq.material = fmat
	var size := float(w["size"])
	_flakes_pm = ParticleProcessMaterial.new()
	Build.props(_flakes_pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX,
		emission_box_extents = Vector3(SNOW_R, SNOW_H * 0.5, SNOW_R),
		spread = lerpf(22.0, 8.0, k), gravity = Vector3.ZERO, scale_min = size * 0.6, scale_max = size * 1.5,
		color_ramp = ramp, turbulence_enabled = true, turbulence_noise_strength = lerpf(1.2, 5.0, k),
		turbulence_noise_scale = 3.0, turbulence_influence_min = 0.08, turbulence_influence_max = 0.25,
		collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT,
	})
	_flakes = _snow_emitter(int(w["flakes"]), float(w["life"]), _flakes_pm, fq, 0.05)
	if int(w["streaks"]) > 0:
		_streaks_pm = ParticleProcessMaterial.new()
		Build.props(_streaks_pm, {
			emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX,
			emission_box_extents = Vector3(SNOW_R, SNOW_H * 0.5, SNOW_R),
			# (no turbulence on these: it turns each one its own way, and a driven snow
			# all goes the wind's way)
			spread = 4.0, gravity = Vector3.ZERO, particle_flag_align_y = true, scale_min = 0.6, scale_max = 1.4,
			color_ramp = ramp,
			collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT,
		})
		_streaks = _snow_emitter(int(w["streaks"]), float(w["life"]), _streaks_pm,
			_wisp_mesh(float(w["streak"]), 0.05, 0.05, 0.5), 0.08)
	if int(w["drift"]) > 0:
		_drift_pm = ParticleProcessMaterial.new()
		Build.props(_drift_pm, {
			emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX,
			emission_box_extents = Vector3(40.0, 0.3, 40.0), spread = 4.0, gravity = Vector3.ZERO,
			particle_flag_align_y = true, scale_min = 0.6, scale_max = 1.5, color_ramp = ramp,
			collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT,
		})
		_drift = _snow_emitter(int(w["drift"]), DRIFT_LIFE, _drift_pm,
			_wisp_mesh(5.5, 1.3, 0.45, lerpf(0.14, 0.26, k)), 0.2)
	# frost on your sight, and the veil a gust throws over everything
	if float(w["frost"]) > 0.0 or float(w["veil"]) > 0.0:
		var layer := CanvasLayer.new()
		layer.layer = 0                      # (under the HUD)
		add_child(layer)
		var sh := Shader.new()
		sh.code = FROST_SHADER
		_frost_mat = ShaderMaterial.new()
		_frost_mat.shader = sh
		var rect := ColorRect.new()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.material = _frost_mat
		layer.add_child(rect)

# The snow this moment: the box of it stood upwind of you by half a flake's
# flight, so the middle of every flight is where you are; the drift likewise
# along the ground under you; the fog surging with the gusts; frost creeping in
# while you stand out in it, and going when you get under a roof or behind a wall.
func _snow_tick(delta: float, wind: float, pp: Vector3) -> void:
	var w: Dictionary = W[state]
	var v := _wind_dir * wind + Vector3.DOWN * float(w["fall"])
	var at := pp + Vector3(0.0, SNOW_H * 0.5 - 2.0, 0.0) - v * float(w["life"]) * 0.5
	if _flakes != null:
		_flakes.global_position = at
		_flakes_pm.direction = v.normalized()
		_flakes_pm.initial_velocity_min = v.length() * 0.75
		_flakes_pm.initial_velocity_max = v.length() * 1.1
	if _streaks != null:
		_streaks.global_position = at
		_streaks_pm.direction = v.normalized()
		_streaks_pm.initial_velocity_min = v.length() * 0.9
		_streaks_pm.initial_velocity_max = v.length() * 1.2
	if _drift != null:
		_drift.global_position = Vector3(pp.x, _ground_y + 0.4, pp.z) - _wind_dir * wind * DRIFT_LIFE * 0.45
		_drift_pm.direction = _wind_dir
		_drift_pm.initial_velocity_min = wind * 0.65
		_drift_pm.initial_velocity_max = wind * 1.0
	if state >= 2 and _env != null and not _muted:
		_env.fog_density = _fog0 * (0.78 + 0.5 * _gust)
	if _env != null:
		# under a roof the colour comes back into things: the white is out there
		_env.adjustment_saturation = lerpf(_env.adjustment_saturation, lerpf(_sat_out, _sat_in, 0.75) if _roofed else _sat_out, 1.0 - exp(-2.0 * delta))
	var out := not _sheltered and not _muted
	if _frost_mat != null:
		_frost_k = move_toward(_frost_k, float(w["frost"]) if out else 0.0, delta * (0.09 if out else 0.4))
		_veil_k = lerpf(_veil_k, float(w["veil"]) * smoothstep(0.5, 1.0, _gust) if out else 0.0, 1.0 - exp(-2.5 * delta))
		_frost_mat.set_shader_parameter("frost", _frost_k)
		_frost_mat.set_shader_parameter("veil", _veil_k)
	if _roar != null:
		var hush := (9.0 if _roofed else (5.0 if _sheltered else 0.0)) + (60.0 if _muted else 0.0)
		_roar.volume_db = lerpf(_roar.volume_db, float(S[state]["howl"]) - 4.0 + 4.0 * (_gust - 0.5) - hush, 1.0 - exp(-3.0 * delta))
		_whistle.volume_db = lerpf(_whistle.volume_db, (-30.0 if state < 4 else -22.0) + 16.0 * (_gust - 0.45) - hush * 1.5, 1.0 - exp(-4.0 * delta))

# The light and the air for snow, from what the map had: the sky and the fog
# go to one white, the sun goes out of it (a whiteout casts no shadows: what
# light there is comes from everywhere), the colour drains.
func _apply_snow_sky() -> void:
	var w: Dictionary = W[state]
	var light := float(w["light"])
	var white := float(w["white"])
	# (on the Emplacement the day is all but gone: its white is a dark blue one,
	# and it keeps most of its colour, or the red lamps in its trenches go out of it.
	# At the Homestead it is night, and the heavier the snow the less of the moon)
	var night := 1.0 if Main._level == 16 else (float(state) * 0.19 if Main._level == 4 else 0.0)
	var pale := Color(0.8, 0.84, 0.9).lerp(Color(0.25, 0.36, 0.56), night)
	var sat := lerpf(1.0, float(w["sat"]), lerpf(1.0, 0.2, night))
	if _env != null:
		var air := _env.fog_light_color.lerp(pale, white) * lerpf(1.0, light, 0.5)
		_sat_in = _env.adjustment_saturation if _env.adjustment_enabled else 1.0
		_sat_out = _sat_in * sat
		Build.props(_env, {
			fog_enabled = true, fog_light_color = air, fog_density = maxf(_env.fog_density, float(w["fog"])),
			fog_sky_affect = lerpf(_env.fog_sky_affect, 1.0, white),
			fog_aerial_perspective = lerpf(_env.fog_aerial_perspective, 0.15, white),
			ambient_light_energy = _env.ambient_light_energy * lerpf(1.0, light, 0.5) * (1.0 + 0.3 * (1.0 - float(w["sun"]))),
			background_energy_multiplier = _env.background_energy_multiplier * light,
			adjustment_enabled = true, adjustment_saturation = _env.adjustment_saturation * sat,
		})
		if _env.volumetric_fog_enabled:
			_env.volumetric_fog_density *= float([1.0, 1.1, 1.25, 1.5, 3.4][state])    # (with the fog's own: the treeline ghosts at SNOWSTORM, gone at WHITEOUT)
			_env.volumetric_fog_albedo = _env.volumetric_fog_albedo.lerp(Color(0.88, 0.91, 0.96).lerp(Color(0.62, 0.75, 0.97), night), white)
		if _env.sky != null and _env.sky.sky_material is ProceduralSkyMaterial:
			var sm := _env.sky.sky_material as ProceduralSkyMaterial
			for key in ["sky_top_color", "sky_horizon_color", "ground_bottom_color", "ground_horizon_color"]:
				sm.set(key, (sm.get(key) as Color).lerp(air, white))
		elif _env.sky != null and _env.sky.sky_material is ShaderMaterial:             # (a sky drawn by the maps' cloud shader: the Emplacement's)
			var cm := _env.sky.sky_material as ShaderMaterial
			for key in ["zenith", "horizon", "glow", "ground", "cloud_lit", "cloud_dark"]:
				var was = cm.get_shader_parameter(key)
				if was is Color:
					cm.set_shader_parameter(key, (was as Color).lerp(air * (0.8 if key == "cloud_dark" else 1.0), white))
			if cm.get_shader_parameter("sun_amt") != null:
				cm.set_shader_parameter("sun_amt", float(cm.get_shader_parameter("sun_amt")) * float(w["sun"]))
		_fog0 = _env.fog_density
	if _sun != null:
		_sun.light_energy *= light * float(w["sun"])
		_sun.light_color = _sun.light_color.lerp(Color(0.86, 0.89, 0.94).lerp(Color(0.62, 0.74, 1.0), night), white * 0.8)
		if not _sun.has_meta("dappled"):             # (through leaves, a wide blur comes out in dots on STANDARD)
			_sun.shadow_blur = maxf(_sun.shadow_blur, 1.0 + 3.0 * white)
	for f in _fills:
		(f[0] as DirectionalLight3D).light_energy = float(f[1]) * lerpf(1.0, light, 0.5)
		f[1] = (f[0] as DirectionalLight3D).light_energy

# The map as it was built goes on BUILT_LAYER, the one layer the cover map
# sees: all that is drawn but the effects and whatever moves (you and your gun,
# the garrison, a boss, anything with a body of its own to be thrown about, a
# pickup, the drop pod). What comes later (the dead, the pod) is never cover,
# so no drop stops on a place a man stood the last time it was drawn.
func _mark_built() -> void:
	var game := get_parent()
	for g in game.find_children("*", "GeometryInstance3D", true, false):
		if g is GPUParticles3D or g is CPUParticles3D or g is SpriteBase3D:
			continue
		var moves := false
		var up: Node = g.get_parent()
		while up != null and up != game:
			if up is CharacterBody3D or up is RigidBody3D or up is Area3D or up is AnimatableBody3D or up.get_script() == Main.DropPod:
				moves = true
				break
			up = up.get_parent()
		if not moves:
			(g as GeometryInstance3D).layers |= BUILT_LAYER

func _fall() -> float:
	return float(W[state]["fall"]) if snow else float(S[state]["fall"])

# Seconds between lightning, about (0: none): in snow, only a whiteout has it.
func _bolt_every() -> float:
	return float(W[state]["bolt"]) if snow else float(S[state]["bolt"])

# Two thin quads crossed along +Y: a streak that reads from any side.
func _streak_mesh(length: float) -> ArrayMesh:
	var mat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
	})
	# (in the dark of the worse states a bright streak glows: they go greyer as the light goes)
	var lit := float(S[state]["light"])
	Build.props(mat, {
		albedo_color = Color(0.68 * (0.55 + 0.45 * lit), 0.74 * (0.55 + 0.45 * lit), 0.84 * (0.6 + 0.4 * lit), [0.24, 0.24, 0.24, 0.2, 0.15][state]),
		cull_mode = BaseMaterial3D.CULL_DISABLED,
		distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA,   # one past the eye is a white bar, not rain
		distance_fade_min_distance = 0.6, distance_fade_max_distance = 2.4,
	})
	if Main._level == 14 and Main._typhoon:
		return Main.FallbackArt.rain_streak(length, mat)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.014
	var h := length * 0.5
	for ax in [Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0)]:
		var a: Vector3 = ax * w
		for v in [-a + Vector3(0.0, -h, 0.0), a + Vector3(0.0, -h, 0.0), a + Vector3(0.0, h, 0.0),
				-a + Vector3(0.0, -h, 0.0), a + Vector3(0.0, h, 0.0), -a + Vector3(0.0, h, 0.0)]:
			st.add_vertex(v)
	var m := st.commit()
	m.surface_set_material(0, mat)
	return m

func _splashes(amount: int) -> GPUParticles3D:
	var sm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_texture = _soft_tex(), albedo_color = Color(0.74, 0.8, 0.88, 0.3),
		billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
	})
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	q.material = sm
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX,
		emission_box_extents = Vector3(yard_ext.x, 0.02, yard_ext.y) if yard else Vector3(12.0, 0.02, 12.0),
		direction = Vector3(0.0, 1.0, 0.0), spread = 40.0, initial_velocity_min = 0.8,
		initial_velocity_max = 1.9, gravity = Vector3(0.0, -9.0, 0.0),
		collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT,   # (thrown up under a roof: gone at once)
	})
	var p := GPUParticles3D.new()
	Build.props(p, {
		amount = amount, lifetime = 0.3, local_coords = false, process_material = pm, draw_pass_1 = q,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		visibility_aabb = AABB(Vector3(-34.0, -2.0, -34.0), Vector3(68.0, 5.0, 68.0)) if yard else AABB(Vector3(-14.0, -2.0, -14.0), Vector3(28.0, 5.0, 28.0)),
		layers = 1 | RAIN_LAYER, collision_base_size = 0.02,
	})
	p.add_to_group("weather")
	add_child(p)
	return p

# A soft round puff (the curtains of rain are these, stretched).
static var _soft: ImageTexture
func _soft_tex() -> ImageTexture:
	if _soft != null:
		return _soft
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(float(x) + 0.5 - 32.0, (float(y) + 0.5 - 32.0) * 1.3).length() / 32.0
			var a := 1.0 - smoothstep(0.1, 1.0, r)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	img.generate_mipmaps()
	_soft = ImageTexture.create_from_image(img)
	return _soft

# Horizontal gust (fraction of a gale), rainfall and snowfall. Measure
# the ambient storm here. Each soldier tests his own roof and windbreak.
func field_conditions() -> Vector4:
	if yard_indoor or _muted:
		return Vector4.ZERO
	var s: Dictionary = S[state]
	var breeze := _wind_dir * ((float(s.wind) + _gust * float(s.gust)) / 39.0)
	var fall: float = [0.0, 0.24, 0.53, 0.79, 1.0][state]
	return Vector4(breeze.x, breeze.z, 0.0 if snow else fall, fall if snow else 0.0)

# Where the rain comes from this moment: down at its fall, across at the wind.
func _aim_drops(wind: float) -> void:
	if _drops_pm == null:
		return
	var v := _wind_dir * wind + Vector3.DOWN * _fall()
	_drops_pm.direction = v.normalized()
	_drops_pm.initial_velocity_min = v.length() * 0.92
	_drops_pm.initial_velocity_max = v.length() * 1.05

func _process(delta: float) -> void:
	if _p == null or not is_instance_valid(_p):
		_p = get_tree().get_first_node_in_group("player") as Node3D
		return
	_t += delta
	var s: Dictionary = S[state]
	# THE RAIN's own storm has muted ours: stand down while his falls
	var fall_of := _flakes if snow else _drops
	_muted = fall_of != null and not fall_of.visible
	# the gusts: the wind rising and falling, in bursts
	var g := 0.5 + 0.5 * sin(_t * 0.7) * sin(_t * 0.23 + 1.1)
	_gust = lerpf(_gust, g, 1.0 - exp(-1.5 * delta))
	var wind := float(s["wind"]) + float(s["gust"]) * _gust
	_aim_drops(wind)
	var pp := _p.global_position
	if snow:
		_snow_tick(delta, wind, pp)
	if _drops != null:
		# the column stood upwind of you, so its slant still comes down round you
		var over := yard_at if yard else pp
		_drops.global_position = over + Vector3(0.0, TOP, 0.0) - _wind_dir * wind * (TOP / _fall()) * 0.5
	if _splash != null:
		_splash.global_position = (yard_at if yard else pp) + Vector3(0.0, 0.08, 0.0)
	if _sheets != null:
		_sheets.global_position = (yard_at if yard else pp) + Vector3(0.0, 4.0, 0.0) - _wind_dir * 30.0
		_sheets_pm.direction = _wind_dir
		_sheets_pm.initial_velocity_min = wind * 0.85
		_sheets_pm.initial_velocity_max = wind * 1.1
	if _debris != null:
		_debris.global_position = (yard_at if yard else pp) + Vector3(0.0, 3.0, 0.0) - _wind_dir * 26.0
		_debris_pm.direction = (_wind_dir + Vector3.UP * 0.12).normalized()
		_debris_pm.initial_velocity_min = wind * 0.6
		_debris_pm.initial_velocity_max = wind * 1.0
	# the cover map drawn again once you have gone a few steps from where it
	# last was (a jump is not enough)
	if _cover != null and not yard:
		var off := pp + Vector3(0.0, (COVER_HIGH - COVER_LOW) * 0.5, 0.0) - _cover.global_position
		if maxf(absf(off.x), absf(off.z)) > COVER_STEP or absf(off.y) > 3.0:
			_cover.global_position += off
	# under a roof: the rain's sound muffled (the drops stop on the roof by
	# themselves); with a wall at your back against the wind: no wind on you
	_probe_t -= delta
	if _probe_t <= 0.0:
		_probe_t = 0.25
		var space := get_world_3d().direct_space_state
		var ex: Array[RID] = []
		if _p is CollisionObject3D:
			ex.append((_p as CollisionObject3D).get_rid())
		var up := PhysicsRayQueryParameters3D.create(pp + Vector3.UP * 1.8, pp + Vector3.UP * 30.0, 1, ex)
		_roofed = not space.intersect_ray(up).is_empty()
		var lee := PhysicsRayQueryParameters3D.create(pp + Vector3.UP * 1.2, pp + Vector3.UP * 1.2 - _wind_dir * 6.0, 1, ex)
		_sheltered = _roofed or not space.intersect_ray(lee).is_empty()
		if yard_indoor:
			_roofed = true                # (a nave's vault is higher than the ray reaches)
			_sheltered = true
		if snow:
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(pp + Vector3.UP * 1.0, pp + Vector3.DOWN * 30.0, 1, ex))
			if not down.is_empty():
				_ground_y = (down["position"] as Vector3).y
	var quiet := -60.0 if _muted else 0.0
	var under := (28.0 if yard else 9.0) if _roofed else 0.0           # (down in the warren, only the sound of the yard, faint)
	if yard_indoor:
		# through the wall: plain at the window, all but gone across the building
		var off := Vector2(maxf(absf(pp.x - yard_at.x) - yard_ext.x, 0.0), maxf(absf(pp.z - yard_at.z) - yard_ext.y, 0.0)).length()
		under = lerpf(9.0, 32.0, clampf((off - 4.0) / 40.0, 0.0, 1.0))
	if _hiss.playing:
		_hiss.volume_db = lerpf(_hiss.volume_db, _hiss_db + (3.0 * (_gust - 0.5) if snow else 0.0) - under + quiet, 1.0 - exp(-3.0 * delta))
	_howl.volume_db = lerpf(_howl.volume_db, float(s["howl"]) + (3.0 if snow else 0.0) + 5.0 * (_gust - 0.5) - maxf(under, 6.0 if _sheltered else 0.0) + quiet, 1.0 - exp(-3.0 * delta))
	# the wind on you, out in it
	var push := float(s["push"]) * (0.45 + 0.55 * _gust)
	Main._wind_push = Vector3.ZERO if _sheltered or _muted else _wind_dir * push
	if state >= 4 and not _sheltered and not _muted:
		_shake_t -= delta
		if _shake_t <= 0.0 and _gust > 0.7 and _p.has_method("add_shake"):
			_shake_t = 0.6
			_p.call("add_shake", 0.05 * _gust)
	# lightning
	if _bolt_every() > 0.0 and not _muted:
		_bolt_t -= delta
		if _bolt_t <= 0.0:
			_bolt_t = randf_range(_bolt_every() * 0.5, _bolt_every() * 1.5)
			_strike()

# A bolt: the sky and the land flash, twice, and the thunder follows, close
# (loud, soon) or far (low, late).
func _strike() -> void:
	if yard:
		# the yard's own lightning: the moon down the shaft, the sky, its thunder
		get_parent().call(yard_bolt)
		if not _roofed and state >= 3 and randf() < 0.35:
			var ty := create_tween()
			ty.tween_property(_flash, "color:a", 0.2, 0.03)
			ty.tween_property(_flash, "color:a", 0.0, 0.35)
		return
	var near := randf() < (0.15 + 0.15 * float(state - 2)) if state >= 2 and not snow else false   # (thundersnow is always far off, and dull)
	var power := randf_range(0.6, 1.0) * (1.3 if near else 1.0)
	_strikes = _strikes.filter(func(t: Tween) -> bool: return t.is_valid() and t.is_running())
	if _strikes.is_empty():
		_strike_from = [_sun.light_energy if _sun != null else 0.0, _env.background_energy_multiplier if _env != null else 0.0]
	# (one on top of another goes back to the light there was before the first:
	# each going back to the last one's flash, THE RAIN's cry left the sky white)
	for t in _strikes:
		(t as Tween).kill()
	_strikes.clear()
	if _sun != null:
		var e := float(_strike_from[0])
		var tw := create_tween()
		_strikes.append(tw)
		tw.tween_property(_sun, "light_energy", e + 2.4 * power, 0.04)
		tw.tween_property(_sun, "light_energy", e + 0.5 * power, 0.07)
		tw.tween_property(_sun, "light_energy", e + 1.6 * power, 0.05)
		tw.tween_property(_sun, "light_energy", e, 0.45)
	if _env != null:
		var bg := float(_strike_from[1])
		var tb := create_tween()
		_strikes.append(tb)
		tb.tween_property(_env, "background_energy_multiplier", bg * (1.0 + 2.5 * power), 0.05)
		tb.tween_property(_env, "background_energy_multiplier", bg, 0.5)
	if near and not _roofed:
		var tf := create_tween()
		tf.tween_property(_flash, "color:a", 0.22 + 0.1 * float(state - 2), 0.03)
		tf.tween_property(_flash, "color:a", 0.0, 0.35)
	var delay := randf_range(0.15, 0.6) if near else randf_range(1.2, 3.5)
	get_tree().create_timer(delay, false).timeout.connect(func() -> void:
		if is_inside_tree():
			Sfx.play_2d(self, "thunder", (2.0 if near else -9.0) + 2.0 * float(state - 2) - (14.0 if warren and _roofed else 0.0), randf_range(0.85, 1.05) if near else randf_range(0.6, 0.8)))

# The storm a step worse there and then (main storm_up_live: Egret's scene,
# THE RAIN calling it up). A storm at `to` takes this one's place, made against
# the sky as this one leaves it (its base is this one's state); a strike's
# flash still on the light is put out first, or the new storm would take the
# flash for the light. It strikes at once.
func step_up(to: int) -> Node:
	var lit := false
	for t in _strikes:
		if (t as Tween).is_valid() and (t as Tween).is_running():
			(t as Tween).kill()
			lit = true
	if lit:
		if _sun != null:
			_sun.light_energy = float(_strike_from[0])
		if _env != null:
			_env.background_energy_multiplier = float(_strike_from[1])
	var w := Node3D.new()
	w.set_script(get_script())
	for key in ["snow", "yard", "yard_at", "yard_ext", "yard_bolt", "yard_indoor", "warren"]:
		w.set(key, get(key))
	w.set("state", to)
	w.set("base", state)
	var g := get_parent()
	g.remove_child(self)          # (out now, so its _exit_tree has let go of the wind before the new one takes it)
	queue_free()
	g.add_child(w)
	w.call("_strike")
	return w
