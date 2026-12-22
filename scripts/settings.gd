extends RefCounted
# The player's settings, kept in user://settings.cfg between sessions: the
# sound on or off (the Master bus muted: the title menu's SOUND and the pause
# menu's, since 2026-11-16), and the frame cap: the game does all its per-frame work as often as it
# draws, and on a high-refresh laptop screen (this one is 165 Hz) that roughly
# doubles the CPU load (measured: 1.18 cores uncapped against 0.68 capped at
# 60), which is what heats the machine until it throttles. Changed from the
# pause menu (pausemenu.gd); applied at boot by main.gd. And how far the story
# has been seen: `act_two`, set as THE RAIN falls at the end of the
# first run (main.gd rain_felled), which puts STORY MODE - ACT II on the title menu. And the
# graphics, `hifi` (2026-11-21, asked for: the high render quality made a switch,
# not a few maps'): main.gd `_render_quality` and `_hifi_scene`, about three
# times the GPU's work; off by default, switched from the title menu's GRAPHICS
# and the pause menu's (applied at once in a map: main `apply_graphics`).

const PATH := "user://settings.cfg"
const FPS_CAPS := [60, 90, 120, 0]       # 0: uncapped (vsync alone)

static var fps_cap := 60
static var sound := true
static var act_two := false
static var hifi := false
static var _loaded := false

static func load_and_apply() -> void:
	if not _loaded:
		_loaded = true
		var cf := ConfigFile.new()
		if cf.load(PATH) == OK:
			fps_cap = int(cf.get_value("video", "fps_cap", fps_cap))
			sound = bool(cf.get_value("audio", "sound", sound))
			act_two = bool(cf.get_value("story", "act_two", act_two))
			hifi = bool(cf.get_value("video", "hifi", hifi))
	apply()

static func apply() -> void:
	Engine.max_fps = fps_cap
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), not sound)

static func save() -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)                         # (keep anything else written there)
	cf.set_value("video", "fps_cap", fps_cap)
	cf.set_value("audio", "sound", sound)
	cf.set_value("story", "act_two", act_two)
	cf.set_value("video", "hifi", hifi)
	cf.save(PATH)

# The next cap round FPS_CAPS, applied and saved.
static func next_fps_cap() -> void:
	var i := FPS_CAPS.find(fps_cap)
	fps_cap = FPS_CAPS[(i + 1) % FPS_CAPS.size()]
	apply()
	save()

static func fps_cap_text() -> String:
	return "FRAME CAP: %s" % (str(fps_cap) if fps_cap > 0 else "OFF")

# Sound on or off, applied and saved.
static func toggle_sound() -> void:
	sound = not sound
	apply()
	save()

static func sound_text() -> String:
	return "SOUND: %s" % ("ON" if sound else "OFF")

# THE RAIN has fallen and the first run is over: ACT II is open, from now on.
static func unlock_act_two() -> void:
	act_two = true
	save()

# The graphics high or standard, saved (main.gd applies it: `apply_graphics`).
static func toggle_hifi() -> void:
	hifi = not hifi
	save()

static func hifi_text() -> String:
	return "GRAPHICS: %s" % ("HIGH" if hifi else "STANDARD")
