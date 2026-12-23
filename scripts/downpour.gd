extends Node3D
# THE RAIN's weather (rain.gd): while he is in the fight it pours on the whole
# map, indoors as well as out, because it is him. A box of falling streaks
# rides along with the player, wherever the player goes, under any roof: the
# drops start just under whatever ceiling is over the player (or high in the
# open sky), so it rains in the penthouse's halls and the cathedral's nave as
# hard as it does on the shore. Splashes jump off the floor round the player's
# feet, the downpour hisses over everything, the light goes grey and the
# lightning comes. In his second phase it falls upward: the drops tear up off
# the floor and are gone into the ceiling or the sky. For Hailfall it hangs
# almost still in the air (it is freezing), then lets go.
#
# It is a child of the level, not of him, so it can outlive him long enough
# to fade out, and it puts back everything it changed (the light, the fog, the
# map's own weather) when it is done or the level goes.

const Sfx = preload("res://scripts/sfx.gd")
const Build = preload("res://scripts/build.gd")
const Fx = preload("res://scripts/fx.gd")

const BOX := 18.0             # half the width of the column that rides with the player
const TOP := 16.0             # how high over the player the drops start, under open sky
const LOW := 5.0              # (below this much headroom only the short drops fall,
const HIGH := 11.0            # above this only the long; between, both)
const DARK := 0.74            # the exposure the storm takes the world down to (a fraction of what it was)

var _player: Node3D
var _tall: GPUParticles3D        # long drops, for open sky and tall halls
var _short: GPUParticles3D       # short ones, for low rooms (most of their fall would be in the floor)
var _splash: GPUParticles3D
var _tall_pm: ParticleProcessMaterial
var _short_pm: ParticleProcessMaterial
var _splash_pm: ParticleProcessMaterial
var _hiss: AudioStreamPlayer     # the downpour
var _hiss_up: AudioStreamPlayer  # the downpour falling upward
var _ratio := 0.0                # how hard it is raining (0..1), eased toward _ratio_to
var _ratio_to := 1.0
var _ratio_rate := 0.5
var _speed := 1.0                # the storm's own speed (it slows to a near stop to freeze)
var _speed_to := 1.0
var _speed_rate := 2.0
var _up := false
var _head := TOP                 # the headroom over the player, probed a few times a second
var _probe_t := 0.0
var _flash_t := 6.0
var _flash_gap := Vector2(7.0, 15.0)
var _env: Environment
var _store := {}                 # what the storm changed, to put back
var _lights: Array = []          # [light, its energy, its colour]
var _muted: Array = []           # the map's own weather, paused while this falls
var _ending := false
var _restored := false
# What the sky over his last stage (rain_sky.gd) leaves of the light, and
# whether there is any air for the lightning to go through.
var sun_k := 1.0
var amb_k := 1.0
var calm := false
var _flashing := 0.0

func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_build()
	_darken()
	for w in get_tree().get_nodes_in_group("weather"):
		if w is GPUParticles3D or w is CPUParticles3D:
			_muted.append([w, w.emitting, w.visible])
			w.emitting = false
			w.visible = false

# A streak: soft across, drawn out to nothing at both ends (a plain quad near
# the eye was a pane of glass going by).
static var _streak_img: ImageTexture
static func _streak_tex() -> ImageTexture:
	if _streak_img == null:
		var img := Image.create(16, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 16:
				var u := (x + 0.5) / 8.0 - 1.0
				var v := (y + 0.5) / 32.0 - 1.0
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(pow(1.0 - u * u, 1.5) * (1.0 - pow(absf(v), 2.5)), 0.0, 1.0)))
		img.generate_mipmaps()
		_streak_img = ImageTexture.create_from_image(img)
	return _streak_img

func _streak_mat() -> StandardMaterial3D:
	var mat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.62, 0.7, 0.84, 0.42), billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y, albedo_texture = _streak_tex(),
		distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA,   # a streak past the eye is a white bar, not rain
		distance_fade_min_distance = 0.8, distance_fade_max_distance = 3.2,
	})
	return mat

func _drops(amount: int, life: float, length: float) -> GPUParticles3D:
	var qm := QuadMesh.new()
	qm.size = Vector2(0.036, length)
	qm.material = _streak_mat()
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX,
		emission_box_extents = Vector3(BOX, 0.5, BOX), direction = Vector3(0.1, -1.0, 0.04), spread = 2.0,
		gravity = Vector3.ZERO,
		collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT,   # (stopped by the drop pod's hull, as the yard rain is)
	})
	var p := GPUParticles3D.new()
	Build.props(p, {
		amount = amount, lifetime = life, preprocess = life, process_material = pm, draw_pass_1 = qm,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, amount_ratio = 0.0,
		visibility_aabb = AABB(Vector3(-BOX - 4.0, -TOP - 4.0, -BOX - 4.0), Vector3(BOX * 2.0 + 8.0, TOP * 2.0 + 8.0, BOX * 2.0 + 8.0)),
	})
	add_child(p)
	return p

func _build() -> void:
	_tall = _drops(3600, 0.7, 0.8)
	_tall_pm = _tall.process_material
	_short = _drops(1800, 0.24, 0.6)
	_short_pm = _short.process_material
	# splashes jumping off the floor round the player's feet
	var sm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.72, 0.78, 0.88, 0.5), billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED, albedo_texture = Fx.soft_dot(),
	})
	var dq := QuadMesh.new()
	dq.size = Vector2(0.07, 0.07)
	dq.material = sm
	_splash_pm = ParticleProcessMaterial.new()
	Build.props(_splash_pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX,
		emission_box_extents = Vector3(10.0, 0.02, 10.0), direction = Vector3(0.0, 1.0, 0.0), spread = 40.0,
		initial_velocity_min = 0.7, initial_velocity_max = 1.8, gravity = Vector3(0.0, -9.0, 0.0),
		scale_min = 0.6, scale_max = 1.4,
	})
	_splash = GPUParticles3D.new()
	Build.props(_splash, {
		amount = 900, lifetime = 0.3, process_material = _splash_pm, draw_pass_1 = dq,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, amount_ratio = 0.0,
		position = Vector3(0.0, 0.08, 0.0),
		visibility_aabb = AABB(Vector3(-11.0, -1.0, -11.0), Vector3(22.0, 4.0, 22.0)),
	})
	add_child(_splash)
	_aim(false)
	# the hiss of it, everywhere (2D: it is falling on you, wherever you are)
	_hiss = AudioStreamPlayer.new()
	_hiss.stream = Sfx._stream("rain")
	_hiss.volume_db = -60.0
	add_child(_hiss)
	_hiss.play()
	_hiss_up = AudioStreamPlayer.new()
	_hiss_up.stream = Sfx._stream("rain_up")
	_hiss_up.volume_db = -60.0
	add_child(_hiss_up)

# Which way the drops go: down out of the ceiling or the sky, or (his second
# phase) up off the floor, quickening as they rise.
func _aim(up: bool) -> void:
	if up:
		_tall_pm.direction = Vector3(-0.06, 1.0, -0.03)
		_tall_pm.initial_velocity_min = 6.0
		_tall_pm.initial_velocity_max = 9.0
		_tall_pm.gravity = Vector3(0.0, 40.0, 0.0)
		_short_pm.direction = Vector3(-0.06, 1.0, -0.03)
		_short_pm.initial_velocity_min = 16.0
		_short_pm.initial_velocity_max = 20.0
		_short_pm.gravity = Vector3(0.0, 24.0, 0.0)
		_splash_pm.gravity = Vector3(0.0, 6.0, 0.0)          # droplets peel up off the floor and keep going
		_splash_pm.initial_velocity_min = 1.0
		_splash_pm.initial_velocity_max = 3.0
	else:
		for pm in [_tall_pm, _short_pm]:
			pm.direction = Vector3(0.1, -1.0, 0.04)
			pm.initial_velocity_min = 24.0
			pm.initial_velocity_max = 30.0
			pm.gravity = Vector3.ZERO
		_splash_pm.gravity = Vector3(0.0, -9.0, 0.0)
		_splash_pm.initial_velocity_min = 0.7
		_splash_pm.initial_velocity_max = 1.8

# ---- what rain.gd drives ----

# The rain turns over: from here on it falls upward.
func set_upward(on: bool) -> void:
	_up = on
	_aim(on)
	_flash_gap = Vector2(4.5, 9.0) if on else Vector2(7.0, 15.0)

# How hard it rains (0..1), reached over `secs`.
func set_strength(r: float, secs := 1.0) -> void:
	_ratio_to = clampf(r, 0.0, 1.0)
	_ratio_rate = absf(_ratio_to - _ratio) / maxf(secs, 0.01)

# The storm's own clock: 1 is the rain as it falls; near 0 it hangs in the air.
func set_speed(s: float, secs := 0.5) -> void:
	_speed_to = maxf(s, 0.0)
	_speed_rate = absf(_speed_to - _speed) / maxf(secs, 0.01)

# Lightning: every light in the level spikes in a double flicker, and the
# thunder rolls in a moment after.
func flash(power := 1.0) -> void:
	if _restored or calm:
		return
	_flashing = 0.7
	for l in _lights:
		var light: Light3D = l[0]
		if not is_instance_valid(light):
			continue
		var base: float = float(l[1]) * DARK * 0.8 * sun_k
		var tw := light.create_tween()
		tw.tween_property(light, "light_energy", base + 2.6 * power, 0.04)
		tw.tween_property(light, "light_energy", base + 0.5 * power, 0.09)
		tw.tween_property(light, "light_energy", base + 1.9 * power, 0.05)
		tw.tween_property(light, "light_energy", base, 0.45)
	if _env != null and _store.has("amb"):
		var amb: float = float(_store["amb"]) * 0.7 * amb_k
		var et := create_tween()
		et.tween_property(_env, "ambient_light_energy", amb + 1.6 * power, 0.04)
		et.tween_property(_env, "ambient_light_energy", amb + 0.3 * power, 0.09)
		et.tween_property(_env, "ambient_light_energy", amb + 1.1 * power, 0.05)
		et.tween_property(_env, "ambient_light_energy", amb, 0.45)
	get_tree().create_timer(randf_range(0.3, 1.1), false).timeout.connect(func() -> void:
		if is_instance_valid(self):
			Sfx.play_2d(self, "explosion", -9.0 + 3.0 * power, randf_range(0.3, 0.42)))

# The light as the sky has it now (rain_sky.gd, every frame it is changing).
func light_by(sun: float, amb: float) -> void:
	sun_k = sun
	amb_k = amb
	if _restored or _ending or _flashing > 0.0:
		return
	for l in _lights:
		if is_instance_valid(l[0]):
			(l[0] as Light3D).light_energy = float(l[1]) * DARK * 0.8 * sun_k
	if _env != null and _store.has("amb"):
		_env.ambient_light_energy = float(_store["amb"]) * 0.7 * amb_k

# He is gone: the rain thins away over `secs`, the light comes back, the map's
# own weather resumes, and this goes.
func end(secs := 3.0) -> void:
	if _ending:
		return
	_ending = true
	set_strength(0.0, secs)           # (the hiss follows it down: see _process)
	var tw := create_tween()
	tw.tween_interval(secs + 0.2)
	tw.tween_callback(func() -> void:
		_restore()
		queue_free())
	_lighten(secs)

func _exit_tree() -> void:
	_restore()          # never leave the level drowned (a death, a reload)

# ---- the light ----

func _darken() -> void:
	_env = get_world_3d().environment if get_world_3d() != null else null
	var level := get_parent()
	if level != null:
		for c in level.get_children():
			if c is DirectionalLight3D:
				_lights.append([c, (c as Light3D).light_energy, (c as Light3D).light_color])
	if _env != null:
		_store = {"exp": _env.tonemap_exposure, "amb": _env.ambient_light_energy,
			"fog": _env.fog_light_color, "fogd": _env.fog_density, "bg": _env.background_color}
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_env, "tonemap_exposure", float(_store["exp"]) * DARK, 3.0)
		tw.tween_property(_env, "ambient_light_energy", float(_store["amb"]) * 0.7, 3.0)
		tw.tween_property(_env, "fog_light_color", (_store["fog"] as Color).lerp(Color(0.3, 0.36, 0.44), 0.6), 3.0)
		tw.tween_property(_env, "fog_density", float(_store["fogd"]) * 1.35, 3.0)
		tw.tween_property(_env, "background_color", (_store["bg"] as Color).darkened(0.4), 3.0)
	for l in _lights:
		var light: Light3D = l[0]
		var lt := light.create_tween().set_parallel(true)
		lt.tween_property(light, "light_energy", float(l[1]) * DARK * 0.8, 3.0)
		lt.tween_property(light, "light_color", (l[2] as Color).lerp(Color(0.72, 0.8, 1.0), 0.5), 3.0)

func _lighten(secs: float) -> void:
	if _env != null and not _store.is_empty():
		var et := create_tween().set_parallel(true)
		et.tween_property(_env, "tonemap_exposure", float(_store["exp"]), secs)
		et.tween_property(_env, "ambient_light_energy", float(_store["amb"]), secs)
		et.tween_property(_env, "fog_light_color", _store["fog"], secs)
		et.tween_property(_env, "fog_density", float(_store["fogd"]), secs)
		et.tween_property(_env, "background_color", _store["bg"], secs)
	for l in _lights:
		var light: Light3D = l[0]
		if is_instance_valid(light):
			var lt := light.create_tween().set_parallel(true)
			lt.tween_property(light, "light_energy", float(l[1]), secs)
			lt.tween_property(light, "light_color", l[2], secs)

# Everything back as the level had it (at once: the fade, when there is one,
# has already happened by now).
func _restore() -> void:
	if _restored:
		return
	_restored = true
	if _env != null and not _store.is_empty():
		_env.tonemap_exposure = float(_store["exp"])
		_env.ambient_light_energy = float(_store["amb"])
		_env.fog_light_color = _store["fog"]
		_env.fog_density = float(_store["fogd"])
		_env.background_color = _store["bg"]
	for l in _lights:
		var light: Light3D = l[0]
		if is_instance_valid(light):
			light.light_energy = float(l[1])
			light.light_color = l[2]
	for m in _muted:
		var w: Node = m[0]
		if is_instance_valid(w):
			w.set("emitting", m[1])
			w.set("visible", m[2])
	_muted.clear()

# ---- each frame ----

func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	_ratio = move_toward(_ratio, _ratio_to, _ratio_rate * delta)
	_speed = move_toward(_speed, _speed_to, _speed_rate * delta)
	# ride along with the player (a little ahead of a slide or a launch, so
	# they never outrun the column)
	var vel := Vector3.ZERO
	if _player is CharacterBody3D:
		vel = (_player as CharacterBody3D).velocity
	var feet := _player.global_position
	global_position = Vector3(feet.x + vel.x * 0.35, feet.y, feet.z + vel.z * 0.35)
	# how much room there is over the player, every quarter second
	_probe_t -= delta
	if _probe_t <= 0.0:
		_probe_t = 0.25
		var q := PhysicsRayQueryParameters3D.create(feet + Vector3(0.0, 1.6, 0.0), feet + Vector3(0.0, TOP + 2.0, 0.0))
		q.collision_mask = 1
		if _player is CollisionObject3D:
			q.exclude = [(_player as CollisionObject3D).get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		_head = clampf(((hit.position as Vector3).y - feet.y - 0.3) if not hit.is_empty() else TOP, 2.2, TOP)
	var tall_k := clampf((_head - LOW) / (HIGH - LOW), 0.0, 1.0)
	_tall.amount_ratio = _ratio * tall_k
	_short.amount_ratio = _ratio * (1.0 - tall_k)
	_splash.amount_ratio = _ratio
	_tall.speed_scale = _speed * (1.25 if _up else 1.0)
	_short.speed_scale = _speed * (1.25 if _up else 1.0)
	_splash.speed_scale = maxf(_speed, 0.05)
	if _up:
		_tall.position.y = 0.05
		_short.position.y = 0.05
	else:
		_tall.position.y = _head
		_short.position.y = _head
	# the hiss follows how hard it rains, and which way
	var loud := linear_to_db(maxf(_ratio, 0.0001)) - 11.0 - (8.0 * (1.0 - clampf(_speed, 0.0, 1.0)))
	_hiss.volume_db = loud if not _up else -60.0
	_hiss_up.volume_db = loud + 1.0 if _up else -60.0
	if _up and not _hiss_up.playing:
		_hiss_up.play()
	_flashing = maxf(0.0, _flashing - delta)
	if _restored or _ending:
		return
	_flash_t -= delta
	if _flash_t <= 0.0:
		_flash_t = randf_range(_flash_gap.x, _flash_gap.y)
		flash(randf_range(0.6, 1.0))
