extends CharacterBody3D
# First-person controller: walk / sprint / crouch / coyote-buffered jump +
# double jump / variable jump height, plus health, damage flash, respawn.
# Roguelike: spawns only the weapons owned this run (pistol always; the rest are
# bought in the shop), carries hp/ammo between maps via the run state statics on
# main.gd, and applies combat perks (AEGIS / ADRENALINE / DEATH WISH /
# DEATH FROM ABOVE) in take_damage and damage_mult, and the kill perks
# (SKYHOOK III, LAST RESORT) in on_kill.

const Sfx = preload("res://scripts/sfx.gd")
const Hud = preload("res://scripts/hud.gd")     # the HUD's type, colour and pieces
const Main = preload("res://scripts/main.gd")
const Fx = preload("res://scripts/fx.gd")
const Creep = preload("res://scripts/creep.gd")
const Build = preload("res://scripts/build.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const Hands = preload("res://scripts/hands.gd")
const Loot = preload("res://scripts/loot.gd")
const PlayerBody = preload("res://scripts/player_body.gd")

# slot order: number keys 1..7, in this order; Q cycles
const WEAPON_KEYS := ["pistol", "smg", "rifle", "shotgun", "launcher", "lmg", "atrifle"]
const WEAPON_SCRIPTS := {
	"pistol": "res://scripts/pistol.gd",
	"smg": "res://scripts/smg.gd",
	"rifle": "res://scripts/weapon.gd",
	"shotgun": "res://scripts/shotgun.gd",
	"launcher": "res://scripts/grenadelauncher.gd",
	"lmg": "res://scripts/lmg.gd",
	"atrifle": "res://scripts/atrifle.gd",
}

const MOVE_SPEED := 9.9792    # 9.072 +10% (2026-11-29; 8.4 +8% on 2026-11-03, that +10% over the original 7.6)
const SPRINT_SPEED := 18.0576   # 16.416 +10% with the walk (2026-11-29; the same walk:sprint ratio since the original 13.8)
const CROUCH_SPEED_MULT := 0.5
const GROUND_ACCEL := 19.0
const AIR_ACCEL := 11.0
const GRAVITY := 26.0
const MAX_FALL := 62.0
const JUMP_VEL := 9.4
const JUMP_CUT := 0.42
const AIR_JUMP_MULT := 1.0
const MAX_JUMPS := 2
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12
const STEP_HEIGHT := 0.55   # ledges up to this are walked up, no jump needed
const STEP_HOLD := 0.12     # after a step up, held at the tread's height this long while the foot crosses its edge
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.1
const STAND_EYE := 1.7
const CROUCH_EYE := 0.95
const CROUCH_LERP := 13.0
const RADIUS := 0.4
const LOOK_SENS := 0.0022
const ADS_SENS_MULT := 0.45
# The view's height in degrees: 90 across a 16:10 screen, 95 across 16:9
# (2026-12-15, asked for: at 76, 103 to 108 across, everything was drawn small
# and a metre read short). What you hold was laid out at MADE_FOV; `_view`
# squashes it across by VIEW_SQUASH so it is drawn as it was there.
const FOV := 64.0108
const MADE_FOV := 76.0
static var VIEW_SQUASH := tan(deg_to_rad(FOV) * 0.5) / tan(deg_to_rad(MADE_FOV) * 0.5)
const MAX_HP := 160.0       # keep in sync with PLAYER_MAX_HP in main.gd (150 until 2026-12-29, asked for)
const KIT_HEAL := 48.0      # what a medkit gives back (a quarter of your health until 2026-12-29, asked for; 55 for a day's first half)
# (the medkit pouch holds Main.kit_cap(): 5, or 7 with MEDICAL EXPERT)
const BOB_AMP := 0.05       # view-bob amplitude
const LAND_DIP := 0.13      # camera dip depth on landing
const LAND_TIME := 0.22
const DDIR_COUNT := 8       # pool size for directional-damage arcs
const DDIR_DUR := 1.15      # seconds an indicator lingers after a hit
# slide: crouch while sprinting to drop into a fast, low, friction-decayed slide
const SLIDE_BOOST := 1.35   # entry speed multiplier
const SLIDE_MIN := 8.0      # slide ends once you slow to this
const SLIDE_FRICTION := 3.2

var _cam: Camera3D
var _body: PlayerBody
var _view: Node3D            # under the camera: everything held, squashed to draw as at MADE_FOV
var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _pitch_limit := deg_to_rad(89.0)

var _jumps_left := MAX_JUMPS
var _coyote := 0.0
var _jump_buf := 0.0
var _crouch_t := 0.0
var _was_on_floor := true
var _hp := MAX_HP
var _spawn_pos := Vector3.ZERO
var _dmg_t := 0.0
var _aim_amt := 0.0
var _bob_t := 0.0
var _stride_weight := 0.0
var _land_t := 0.0
var _hit_kick := 0.0
var _shake := 0.0
var _step_smooth := 0.0   # camera lag after a step-up, decays to 0 (smooth stairs)
var _step_hold := 0.0     # just stepped up: no gravity until the foot is over the tread
var _weapons: Array = []
var _weapon_keys: Array = []   # run-owned weapon key per slot (parallel to _weapons)
var _weapon_idx := 0
var _hp_num: RichTextLabel     # the health in figures, out of the run's maximum
var _hp_cap: Label
var _kits_ui                   # Hud.Kits: the medkit pouch
var _c4 := 0                   # C4 carried (c4.gd)
var _c4_fill := 0              # ammo cans picked up toward the next charge (ammo_found)
var _c4_ui                     # Hud.Charges
var _c4_hold := -1.0           # how long G has been held (-1: it isn't)
var _c4_fired := false         # ...and whether this hold has fired them
const C4 = preload("res://scripts/c4.gd")
const C4_HOLD := 0.4           # held this long, G fires every charge down; let go sooner, it throws one
const C4_THROW := 10.0         # how hard a charge is thrown (m/s), and a little up
const BLAST_HOLD := 0.7        # thrown by a blast (blast_push): this long the flight is the blast's (no steering, no friction, no jump cut)
var _blast_t := 0.0
var _adren_ui: Label           # ADRENALINE: the stack count and the time left on them
var _adren_bar: ColorRect      # ...and that time as a bar running down under it
var _adren_shown := -1
var _adren_secs := -1
var _wish_ui: Label            # DEATH WISH: the boost it gives now (over ADRENALINE's line when both show)
var _wish_bar: ColorRect       # ...and that boost as a bar, full at the most it can give
var _sky_ui: Label             # DEATH FROM ABOVE: the boost while you are off the ground, a number (_update_sky)
var _sky_shown := ""
var _wish_shown := ""
var _perk_list: Label          # the perks held, down the right side
var _dmg_flash: ColorRect
var _vignette: TextureRect             # low-health / hit danger vignette (edge glow)
var _dmg_dir_center: Control           # anchor for the directional-damage indicators
var _ddir_pivots: Array = []           # pooled arc indicators (Node2D pivots at screen centre)
var _ddir_life: Array = []             # remaining life 0..1 per indicator
var _player_hud: CanvasLayer
var _dying := false
var _medkits := 0
var _max_jumps := MAX_JUMPS   # 3 with the SKYHOOK perk
var _spd_mult := 1.0          # STRIDER
var _hp_max := MAX_HP         # (Main.player_max_hp)
var _weapon_spd := 1.0        # per-weapon move bonus (SMG: POINT BLANK)
var _adren_t := 0.0           # ADRENALINE: time left on the stacks (every hit resets it)
var _adren_n := 0             # ADRENALINE: stacks, one per hit taken: faster hands, a thicker skin (ADREN_RUSH, ADREN_GUARD)
const VOID_FALL_DMG := 20.0
const DROP_FALL_DMG := 30.0   # the Dam and Rooftops, in either weather
const ADREN_MAX := [0, 5, 8, 10]   # ADRENALINE: stacks top out here, by tier (I and II were 10 until 2026-12-07)
const ADREN_RUSH := [0.0, 0.056, 0.084, 0.1]     # per stack, by tier: fire rate and reload speed (I and II 40% up, 2026-11-13)
const ADREN_GUARD := [0.0, 0.017, 0.022, 0.032]   # per stack, by tier: off every blow taken (a fifth less since 2026-12-15, asked for; 0.021, 0.028, 0.04)
const ADREN_TIME := [0.0, 30.0, 40.0, 50.0]   # how long the stacks last after the last hit (30, 45, 90 until 2026-12-15)
const BASE_GUARD := 0.85      # every blow on you, perk or none (2026-12-15, asked for, with ADRENALINE cut; 0.91 until 2026-12-21, when the pile-up limit, which softened blows landing together, was taken out)
const ADREN_BAR := 190.0      # the countdown bar's length, full
const AEGIS_CHANCE := [0.0, 0.11, 0.16, 0.2]   # (III's first hit after 6 s unhurt, always shrugged, cut 2026-11-06: too good)
# LAST RESORT, by tier: what a kill gives back, and the most it will ever bring
# you up to. The one exception to medkits-only healing, kept to the bottom of
# the bar on purpose: never good, only enough that a stray round doesn't end you.
const LAST_RESORT_GAIN := [0.0, 1.0, 1.0, 2.0]
const LAST_RESORT_CAP := [0.0, 50.0, 80.0, 100.0]   # (30, 45, 50 until 2026-12-09, asked for)
# ---- ARSENAL OF CAPTIVITY's perks (2026-12-09, asked for) ----
# RAVAGING STRIKES: I a longer charge and reach and a quicker swing (its time
# runs RAV_SPEED times as fast, the gun's reach RAV_STRIKE more: gun.gd
# melee_reach); II twice the melee damage (gun.gd melee_strike); III a melee
# kill takes RAV_GUARD off every blow for RAV_TIME, started over by the next.
const RAV_REACH := 8.5        # the charge's reach (MELEE_REACH 6)
const RAV_LUNGE := 5.0        # ...and how far it carries you at most (MELEE_LUNGE 3.2; 4.8 until 2026-12-09)
const RAV_DASH := 5.0         # with no one to charge, every swing drives you on this far (2026-12-09, asked for: "propel forward, say, 5m as you strike"; it was MELEE_STEP's 0.9)
const RAV_SPEED := 1.4
const RAV_CD := 0.32          # (MELEE_CD 0.45)
const RAV_GUARD := 0.4
const RAV_TIME := 5.0
var _rav_t := 0.0
# ONE DAY ARMY II and III: a kill with another weapon than your last kill's (a
# melee kill neither counts nor resets it) adds ODA_STEP to your damage, up to
# ODA_MAX stacks, and starts the clock over; when it runs out they all go.
const ODA_STEP := 0.25
const ODA_MAX := [0, 0, 2, 4]
const ODA_TIME := [0.0, 0.0, 10.0, 12.0]
var _oda_n := 0
var _oda_t := 0.0
var _oda_last := ""           # what made your last kill (on_kill's src)
# PANIC ROOM: one charge, ready as a map begins. It is spent when more than
# PANIC_DMG is taken within PANIC_WINDOW, or by a blow that would kill you, which
# leaves you at 1 HP instead; either way a shield takes every blow for PANIC_SHIELD,
# and the charge is back PANIC_CD after it went. Each tier holds the shield longer
# and brings it back sooner; III gives PANIC_HEAL back as it goes up.
# (2026-12-29, asked for. For a few hours of that day it held a charge a tier, and
# you could hardly be killed: don't bank them again.)
const PANIC_DMG := 45.0            # (60 until 2026-12-09, asked for: "make PR 45")
const PANIC_WINDOW := 2.0
const PANIC_SHIELD := [0.0, 4.0, 4.75, 5.5]
const PANIC_CD := [0.0, 27.0, 24.0, 21.0]
const PANIC_HEAL := [0.0, 0.0, 0.0, 15.0]
const PANIC_COL := Color(0.5, 1.0, 0.82)
var _pr_t := 0.0              # the shield's time left
var _pr_cd := 0.0             # till the charge is back
var _pr_clock := 0.0
var _pr_hits: Array = []      # [_pr_clock, damage] of the blows in the window
var _pr_veil: TextureRect     # the shield, round the edge of your sight
# SKYHOOK: jumps given back in one flight (a kill in the air at III, a blast, a
# throw) come to AIR_REFILLS at most, and never past the most you hold (asked
# for 2026-12-09: with SKYHOOK six jumps at most between the ground and the ground)
const AIR_REFILLS := 3
var _air_refills := 0
# the trackers over the health (_layout_rows): RAVAGING STRIKES' guard, ONE DAY
# ARMY's stacks, PANIC ROOM's shield and recharge; each {label, track, bar}
var _rav_row := {}
var _oda_row := {}
var _pr_row := {}
var _air_t := 0.0             # seconds off the ground (DEATH FROM ABOVE III)
var _k_tap_ms := -100000      # last K tap (double-tap = end the run)
var _sliding := false         # mid crouch-slide

func _ready() -> void:
	# held to the ground going down stairs and slopes (a step's depth of snap, so
	# you walk down a flight instead of dropping off every tread), and the same
	# speed up a slope as down it
	floor_snap_length = STEP_HEIGHT + 0.05
	floor_constant_speed = true
	_capsule = CapsuleShape3D.new()
	_capsule.radius = RADIUS
	_capsule.height = STAND_HEIGHT
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = STAND_HEIGHT * 0.5
	add_child(_shape)
	_cam = Camera3D.new()
	_cam.position.y = STAND_EYE
	_cam.fov = FOV
	add_child(_cam)
	# what you hold is squashed across and up in the camera's space by as much as
	# the view narrowed, so it is drawn on the screen exactly as it was at MADE_FOV
	# while the world is drawn larger
	_view = Node3D.new()
	_view.scale = Vector3(VIEW_SQUASH, VIEW_SQUASH, 1.0)
	_cam.add_child(_view)
	_lift = Node3D.new()   # what you hold, brought up off a wall (_lift_tick)
	_view.add_child(_lift)
	_hand = Node3D.new()   # everything held: the melee swing animates this
	_lift.add_child(_hand)
	get_tree().node_added.connect(_held_layer)
	_build_torch()
	Main.hold_mouse(Input.MOUSE_MODE_CAPTURED)
	set_process_unhandled_input(true)
	_cam.current = true
	_body = PlayerBody.new()
	add_child(_body)
	_body.build(self, VIEW_LAYER)
	_spawn_weapon()
	_spawn_dust()
	add_to_group("player")
	_spawn_pos = global_position
	apply_upgrades()   # sets _hp_max before the clamp below
	_hp = clampf(Main._saved_hp, 1.0, _hp_max)   # carry hp through the run
	_medkits = clampi(Main._saved_kits, 0, Main.kit_cap())
	_c4 = clampi(Main._saved_c4, 0, C4.cap())
	_c4_fill = clampi(Main._saved_c4_fill, 0, C4.PER_AMMO - 1)
	_adren_n = clampi(int(Main._saved_adren.x), 0, ADREN_MAX[Main.tier("adrenaline")])   # ADRENALINE's stacks come with you (since 2026-11-14)
	_adren_t = Main._saved_adren.y if _adren_n > 0 else 0.0
	_build_player_hud()
	_update_hp()
	_update_kits()
	_update_c4()

func _spawn_dust() -> void:
	var mat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.72, 0.76, 0.88, 0.22), billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES,
		billboard_keep_scale = true,   # without this the quad ignores scale_amount and renders a full 1 m square
	})
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.0, 1.0)
	mesh.material = mat
	var p := CPUParticles3D.new()
	Build.props(p, {
		mesh = mesh, amount = 48, lifetime = 7.0, preprocess = 4.0, local_coords = false,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(9.0, 6.0, 9.0),
		direction = Vector3(0.2, -1.0, 0.0), gravity = Vector3(0.0, -0.04, 0.0), initial_velocity_min = 0.05,
		initial_velocity_max = 0.22, scale_amount_min = 0.012, scale_amount_max = 0.03,
	})
	_cam.add_child(p)

func _spawn_weapon() -> void:
	_weapons = []
	_weapon_keys = []
	for k in WEAPON_KEYS:
		if not Main._owned.get(k, false):
			continue
		var w := Node3D.new()
		w.set_script(load(WEAPON_SCRIPTS[k]))
		_hand.add_child(w)
		# restore ammo carried over from the previous map / bought in the shop
		if Main._saved_ammo.has(k):
			var st: Dictionary = Main._saved_ammo[k]
			w.set("_mag", int(st.get("mag", w.get("_mag"))))
			var rs := int(st.get("reserve", w.get("_reserve")))
			var rcap: int = w.call("reserve_cap") if w.has_method("reserve_cap") else 0
			w.set("_reserve", mini(rs, rcap) if rcap > 0 else rs)
			w.call("_update_ammo")
		_weapons.append(w)
		_weapon_keys.append(k)
	# re-equip the gun you had out on the last map (fall back to the first owned)
	_weapon_idx = maxi(0, _weapon_keys.find(Main._saved_weapon))
	for i in _weapons.size():
		_weapons[i].set_active(i == _weapon_idx)
	if not _weapons.is_empty():
		var at := float((Main._saved_ammo.get(_weapon_keys[_weapon_idx], {}) as Dictionary).get("reload", -1.0))
		if at >= 0.0:
			_weapons[_weapon_idx].resume_reload(at)      # (you were reloading it as the last map went)

# Re-read the run's permanent perks (called on spawn and after shop buys).
func apply_upgrades() -> void:
	_max_jumps = 3 if Main._upgrades.get("triplejump", false) else MAX_JUMPS
	_spd_mult = Main.speed_mult()
	_hp_max = Main.player_max_hp()
	_hp = minf(_hp, _hp_max)
	_medkits = mini(_medkits, Main.kit_cap())
	if _kits_ui != null:
		# MEDICAL EXPERT: the pouch's places, and the C4 beside them moved over for them
		_kits_ui.most = Main.kit_cap()
		_kits_ui.queue_redraw()
		_c4_ui.position.x = float(Main.kit_cap()) * 19.0 + 45.0
		_update_c4()
		_update_hp()
	_update_perk_list()

# The perks held, each by its name and tier ("STRIDER II"), one a line.
func _update_perk_list() -> void:
	if _perk_list == null:
		return
	var names := PackedStringArray()
	for k in Main.PRICE_UPGRADE:
		if Main._upgrades.get(k, false):
			names.append(Main.perk_label(k).get_slice("
", 0))
	_perk_list.text = "
".join(names)

# What comes and goes with main.gd's quiet HUD: the perks held fade a moment into
# a wave and stand in the shop; TAB held brings them back, and with them your
# guns, each with what is in it and its mods, the one in your hands last (its
# count is under them already).
var _guns_ui: VBoxContainer
var _guns_said := ""

func _update_status() -> void:
	if _perk_list == null:
		return
	_perk_list.modulate.a = 0.85 * Main._status_k
	_guns_ui.visible = Main._tab_k > 0.0
	_guns_ui.modulate.a = Main._tab_k
	if not _guns_ui.visible:
		return
	var rows := []                      # [name, ammunition, mods]
	for i in _weapons.size():
		if i != _weapon_idx:
			var k: String = _weapon_keys[i]
			var said := str(_weapons[i].get("_ammo_label").text).trim_prefix("RELOAD").trim_prefix("LOADING").strip_edges()
			rows.append([str(Main.WEAPON_NAMES.get(k, k.to_upper())), said, Main.gun_mods(k)])
	if not Main.gun_mods("c4").is_empty():
		rows.append(["C4", "", Main.gun_mods("c4")])
	if _weapon_idx < _weapon_keys.size():
		rows.append(["", "", Main.gun_mods(_weapon_keys[_weapon_idx])])
	var sum := str(rows)
	if sum == _guns_said:
		return
	_guns_said = sum
	for c in _guns_ui.get_children():
		_guns_ui.remove_child(c)
		c.queue_free()
	for r: Array in rows:
		var mods: PackedStringArray = r[2]
		if r[0] == "" and mods.is_empty():
			continue
		if r[0] == "":                  # (the held gun's, set apart: they belong to the count under them)
			var gap := Control.new()
			gap.custom_minimum_size.y = 8.0
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_guns_ui.add_child(gap)
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", -3 if r[1] != "" else 1)
		_guns_ui.add_child(box)
		if r[0] != "":
			var line := HBoxContainer.new()
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.alignment = BoxContainer.ALIGNMENT_END
			line.add_theme_constant_override("separation", 14)
			box.add_child(line)
			line.add_child(Hud.label(r[0], 14, Hud.INK, Hud.caption(4)))
			if r[1] != "":
				line.add_child(Hud.label(r[1], 20, Hud.INK, Hud.display(1)))
		if not mods.is_empty():
			var m := Hud.label("  ·  ".join(mods), 13, Hud.AMBER, Hud.caption(3))
			m.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			box.add_child(m)

# The ADRENALINE count, bottom left over the health: the stacks and a clock
# counting down the seconds left on them, a bar under it running out with the
# clock, and both dimming as it does.
func _update_adren() -> void:
	if _adren_ui == null:
		return
	var secs := ceili(_adren_t)
	if _adren_n != _adren_shown or secs != _adren_secs:
		_adren_shown = _adren_n
		_adren_secs = secs
		_adren_ui.visible = _adren_n > 0
		_adren_bar.get_parent().visible = _adren_n > 0
		_adren_ui.text = "ADRENALINE  ×%d    %d:%02d" % [_adren_n, secs / 60, secs % 60]
	if _adren_n > 0:
		var left := clampf(_adren_t / maxf(float(ADREN_TIME[Main.tier("adrenaline")]), 0.1), 0.0, 1.0)
		_adren_bar.size.x = ADREN_BAR * left
		_adren_ui.modulate.a = 0.45 + 0.55 * left
		_adren_bar.color.a = 0.5 + 0.5 * left

# The DEATH WISH count, over the health (and over ADRENALINE's line when that is
# up): the damage it adds now, "x3" while III triples it, and a bar filling
# toward the most it can give (+30%, +60% at II, +180% at III with no medkits).
# Shown while the perk is held, dim over half health (where it gives nothing).
func _update_wish() -> void:
	if _wish_ui == null:
		return
	var t := Main.tier("berserker")
	var wtrack := _wish_bar.get_parent() as Control
	if t == 0:
		_wish_ui.visible = false
		wtrack.visible = false
		return
	var b := _wish()
	var pct := roundi(b * 100.0)
	var tripled := t >= 3 and _medkits == 0
	var txt := "DEATH WISH  +%d%%  DAMAGE%s" % [pct, "   ×3" if tripled else ""]
	if txt != _wish_shown:
		_wish_shown = txt
		_wish_ui.text = txt
	_wish_ui.visible = true
	wtrack.visible = true
	var most := (WISH_II if t >= 2 else WISH_MOST) * (3.0 if tripled else 1.0)
	_wish_bar.size.x = ADREN_BAR * clampf(b / most, 0.0, 1.0)
	_wish_ui.modulate.a = 0.7 + 0.3 * clampf(b / WISH_MOST, 0.0, 1.0)

# The DEATH FROM ABOVE line (asked for 2026-11-29: a number, then named like
# DEATH WISH's, with no bar), over the health and over ADRENALINE's and DEATH
# WISH's lines when they are up: while you are off the ground, the damage it adds now (+25% at I, +40% at II; at III
# climbing ten a second you stay up), and nothing on the ground.
const SKY_COL := Color(0.62, 0.82, 1.0)
func _update_sky() -> void:
	if _sky_ui == null:
		return
	var b := _sky()
	if b <= 0.0:
		_sky_ui.visible = false
		return
	var txt := "DEATH FROM ABOVE  +%d%%  DAMAGE" % roundi(b * 100.0)
	if txt != _sky_shown:
		_sky_shown = txt
		_sky_ui.text = txt
	_sky_ui.visible = true

# ---- THE ERILIM's warning (bot.gd _er_tick, missile.gd) ----
# A lock building on you is told every tick by the Erilim that has it
# (missile_warn, the strongest one held a moment); a line under your sights,
# MISSILE LOCK, pulsing with a tick in your helmet that quickens as the lock
# comes on; while any of their missiles are in the air at you, MISSILES INCOMING
# and the tick at its fastest.
const LOCK_COL := Color(1.0, 0.32, 0.22)
var _lock_k := 0.0
var _lock_hold := 0.0
var _lock_tick := 0.0
var _lock_pulse := 0.0
var _lock_ui: Label

func missile_warn(k: float) -> void:
	_lock_k = maxf(_lock_k, clampf(k, 0.0, 1.0))
	_lock_hold = 0.12

# The siege gun about to go off with you above ground and in front of it
# (siegegun.gd, every tick till you are under cover or it has).
var _cover_hold := 0.0
var _cover_text := "TAKE COVER"
func cover_warn(message := "TAKE COVER") -> void:
	_cover_text = message
	_cover_hold = 0.15

func _update_lock(delta: float) -> void:
	if _lock_ui == null:
		return
	_lock_hold -= delta
	if _lock_hold <= 0.0:
		_lock_k = 0.0
	var incoming := 0
	for m in get_tree().get_nodes_in_group("er_missile"):
		if m.get("target") == self:
			incoming += 1
	_cover_hold -= delta
	if _lock_k <= 0.0 and incoming == 0 and _cover_hold > 0.0:
		_lock_pulse = fposmod(_lock_pulse - delta * 2.6, 1.0)
		_lock_ui.text = _cover_text
		_lock_ui.modulate.a = 0.45 + 0.55 * _lock_pulse
		_lock_ui.visible = true
		return
	if _lock_k <= 0.0 and incoming == 0:
		if _lock_ui.visible:
			_lock_ui.visible = false
		_lock_tick = 0.0
		return
	_lock_tick -= delta
	if _lock_tick <= 0.0:
		_lock_tick = 0.05 if incoming > 0 else lerpf(0.2, 0.06, _lock_k)
		Sfx.play_2d(self, "er_lock", -5.0 if incoming > 0 else -8.0, 1.3 if incoming > 0 else 1.0)
		_lock_pulse = 1.0
	_lock_pulse = maxf(_lock_pulse - delta * 9.0, 0.0)
	var txt := "MISSILES INCOMING" if incoming > 0 else "MISSILE LOCK"
	if _lock_ui.text != txt:
		_lock_ui.text = txt
	_lock_ui.modulate.a = 0.45 + 0.55 * _lock_pulse
	_lock_ui.visible = true

# ---- ARSENAL OF CAPTIVITY's trackers ----
# A line of its own colour over the health with a bar under it, for a perk's
# timed effect.
func _hud_row(parent: Control, col: Color) -> Dictionary:
	var lb := Hud.label("", 14, col, Hud.caption(4))
	lb.visible = false
	parent.add_child(lb)
	var track := ColorRect.new()
	Build.props(track, {color = Color(col, 0.16), size = Vector2(ADREN_BAR, 3.0), mouse_filter = Control.MOUSE_FILTER_IGNORE, visible = false})
	parent.add_child(track)
	var bar := ColorRect.new()
	Build.props(bar, {color = col, size = Vector2(ADREN_BAR, 3.0), mouse_filter = Control.MOUSE_FILTER_IGNORE})
	track.add_child(bar)
	return {"label": lb, "track": track, "bar": bar}

func _row_show(r: Dictionary, on: bool, txt := "", fill := 1.0, alpha := 1.0) -> void:
	if r.is_empty():
		return
	var lb: Label = r["label"]
	lb.visible = on
	(r["track"] as Control).visible = on
	if not on:
		return
	if lb.text != txt:
		lb.text = txt
	(r["bar"] as ColorRect).size.x = ADREN_BAR * clampf(fill, 0.0, 1.0)
	lb.modulate.a = alpha

static func _secs(t: float) -> String:
	var s := ceili(t)
	return "%d:%02d" % [s / 60, s % 60]

func _update_rows() -> void:
	if _rav_row.is_empty():
		return
	_row_show(_rav_row, _rav_t > 0.0, "RAVAGING STRIKES  -%d%%  DAMAGE TAKEN    %s" % [roundi(RAV_GUARD * 100.0), _secs(_rav_t)],
		_rav_t / RAV_TIME, 0.5 + 0.5 * _rav_t / RAV_TIME)
	var oda := Main.tier("onedayarmy")
	var ot := maxf(float(ODA_TIME[oda]), 0.1)
	_row_show(_oda_row, _oda_n > 0, "ONE DAY ARMY  ×%d  +%d%%  DAMAGE    %s" % [_oda_n, roundi(ODA_STEP * 100.0 * float(_oda_n)), _secs(_oda_t)],
		_oda_t / ot, 0.5 + 0.5 * _oda_t / ot)
	var pr := Main.tier("panicroom")
	if pr == 0:
		_row_show(_pr_row, false)
	else:
		if _pr_t > 0.0:
			_row_show(_pr_row, true, "PANIC ROOM  SHIELD UP    %s" % _secs(_pr_t), _pr_t / float(PANIC_SHIELD[pr]))
		elif _pr_cd > 0.0:
			_row_show(_pr_row, true, "PANIC ROOM  RECHARGING    %s" % _secs(_pr_cd), 1.0 - _pr_cd / float(PANIC_CD[pr]), 0.55)
		else:
			_row_show(_pr_row, true, "PANIC ROOM  READY", 1.0, 0.75)
	_layout_rows()

# The trackers stacked up from over the health, each over the last that shows:
# ADRENALINE, DEATH WISH, DEATH FROM ABOVE, then this update's.
func _layout_rows() -> void:
	var rows: Array = [[_adren_ui, _adren_bar.get_parent()], [_wish_ui, _wish_bar.get_parent()], [_sky_ui, null]]
	for r: Dictionary in [_rav_row, _oda_row, _pr_row]:
		rows.append([r["label"], r["track"]])
	var y := -30.0
	for r: Array in rows:
		var lb := r[0] as Control
		if lb == null or not lb.visible:
			continue
		lb.position.y = y
		if r[1] != null:
			(r[1] as Control).position.y = y + 21.0
		y -= 22.0

# The perks' clocks (from the movement, so they stand still while paused).
func _tick_perks(delta: float) -> void:
	_rav_t = maxf(0.0, _rav_t - delta)
	_oda_t = maxf(0.0, _oda_t - delta)
	if _oda_t <= 0.0:
		_oda_n = 0
	_pr_clock += delta
	if _pr_t > 0.0:
		_pr_t -= delta
		if _pr_t <= 0.0:
			_pr_t = 0.0
			Sfx.play_2d(self, "aegis", -10.0, 0.62)          # (the shield going down)
	_pr_cd = maxf(0.0, _pr_cd - delta)
	if _pr_veil != null:
		var on := _pr_t > 0.0
		_pr_veil.visible = on
		if on:
			var fade := minf(_pr_t / 0.6, 1.0)                  # (it thins out over its last moments)
			_pr_veil.modulate.a = (0.42 + 0.14 * sin(_pr_clock * 9.0)) * fade
	_update_rows()

# PANIC ROOM's shield goes up, on its charge.
func _panic_up(pr: int) -> void:
	_pr_t = float(PANIC_SHIELD[pr])
	_pr_hits.clear()
	_pr_cd = float(PANIC_CD[pr])
	if float(PANIC_HEAL[pr]) > 0.0:
		add_health(float(PANIC_HEAL[pr]))
	Sfx.play_2d(self, "aegis", -2.0, 0.55)
	Sfx.play_2d(self, "shield_ping", -4.0, 0.8)
	add_shake(0.05)

# Outgoing damage multiplier, read by every weapon per shot: DEATH WISH scales
# with missing health; DEATH FROM ABOVE rewards fighting off the ground (+25%,
# +40% at II, and at III another 10% for every second you have been up).
func damage_mult() -> float:
	return (1.0 + _wish()) * (1.0 + _sky()) * (1.0 + ODA_STEP * float(_oda_n))   # (ONE DAY ARMY's stacks)

# DEATH FROM ABOVE's boost now: none on the ground; off it +25% (I), +40% (II),
# and at III another 10% for every second you have been up.
func _sky() -> float:
	var sky := Main.tier("skyfall")
	if sky == 0 or is_on_floor() or _wade_in > 0.5:
		return 0.0
	return (0.25 if sky == 1 else 0.4) + (0.1 * _air_t if sky >= 3 else 0.0)   # (+40% and +50% until 2026-11-29)

# DEATH WISH: nothing above WISH_FROM of your health, then up to WISH_MOST
# (+45%) at death's door, scaling with how far under it you are; II makes the
# most WISH_II (+90%); III triples it while the medkit pouch is empty. (Asked
# for 2026-11-17: it ran from full health to +60% at I and spent the same on
# fire rate and reload at II, and was far too strong; I and II were +30% and
# +60% until 2026-11-29.)
const WISH_FROM := 0.5
const WISH_MOST := 0.45
const WISH_II := 0.9
func _wish() -> float:
	var t := Main.tier("berserker")
	if t == 0:
		return 0.0
	var b := clampf((WISH_FROM - _hp / _hp_max) / WISH_FROM, 0.0, 1.0) * (WISH_II if t >= 2 else WISH_MOST)
	return b * 3.0 if t >= 3 and _medkits == 0 else b

func _exit_tree() -> void:
	Main._rush = 1.0     # ADRENALINE's speed goes with the player who earned it

# A kill (each soldier reports his own death, and `src`, what of yours last
# struck him: Main._src): SKYHOOK III gives a jump back while you are in the
# air (_refill_jumps); LAST RESORT gives back a little blood, but only while you
# are down under its cap, and never past it; RAVAGING STRIKES III's guard on a
# melee kill; ONE DAY ARMY's stack on a kill with another weapon than the last.
# (ADRENALINE III used to start its clock over on a kill: since 2026-11-13 III
# is bigger stacks instead.)
func on_kill(src := "") -> void:
	if Main.tier("triplejump") >= 3 and not is_on_floor():
		_refill_jumps(1)
	if src == "melee" and Main.tier("ravaging") >= 3 and not _dying:
		_rav_t = RAV_TIME
	var oda := Main.tier("onedayarmy")
	if oda >= 2 and src != "" and src != "melee":
		if _oda_last != "" and src != _oda_last:
			_oda_n = mini(_oda_n + 1, ODA_MAX[oda])
			_oda_t = ODA_TIME[oda]
		_oda_last = src
	var lr := Main.tier("lastresort")
	if lr > 0 and not _dying and _hp < float(LAST_RESORT_CAP[lr]):
		_hp = minf(_hp + float(LAST_RESORT_GAIN[lr]), float(LAST_RESORT_CAP[lr]))
		_update_hp()

# Stash a picked-up healthkit; false when the pouch is full (kit stays put).
func add_medkit() -> bool:
	if _medkits >= Main.kit_cap():
		return false
	Main.RunStats.kit_found()   # (RUN HISTORY)
	_medkits += 1
	Main._saved_kits = _medkits   # persist now, so pickups after AREA PACIFIED aren't lost
	_update_kits()
	return true

func _update_kits() -> void:
	if _kits_ui != null:
		_kits_ui.set_count(_medkits)

# ---- C4 (c4.gd) ----
# An ammo can picked up (pickup.gd): every C4.PER_AMMO of them is a charge
# (2026-12-07, asked for: "every 6 ammo boxes you pick up gives you 1 explosive
# back"). Carrying all you can, a can counts for nothing (2026-12-09, asked
# for: no progress built up past the cap; until then the count waited full and
# paid out the charge as you threw one).
func ammo_found() -> void:
	if _c4 >= C4.cap():
		return
	_c4_fill += 1
	if _c4_fill >= C4.PER_AMMO:
		_c4 += 1
		_c4_fill = 0
		Sfx.play_2d(self, "pickup", -3.0, 0.9)
	Main._saved_c4 = _c4
	Main._saved_c4_fill = _c4_fill
	_update_c4()

func _c4_down() -> Array:
	return get_tree().get_nodes_in_group("c4").filter(func(c): return is_instance_valid(c) and not bool(c.get("_done")))

func _update_c4() -> void:
	if _c4_ui != null:
		_c4_ui.most = C4.cap()        # (DEMOLITIONIST's two places, the moment it is taken)
		_c4_ui.set_count(_c4, _c4_down().size(), _c4_fill)

# G: a tap throws a charge (one in hand, fewer than C4.cap() down); held for
# C4_HOLD, every charge down goes off, a beat apart, nearest you last.
func _c4_update(delta: float) -> void:
	if unarmed or hands_full():
		return
	if Input.is_action_just_pressed("c4") and not _dying:
		_c4_hold = 0.0
		_c4_fired = false
	if _c4_hold < 0.0:
		return
	if Input.is_action_pressed("c4"):
		_c4_hold += delta
		if not _c4_fired and _c4_hold >= C4_HOLD:
			_c4_fired = true
			var down := _c4_down()
			Sfx.play_2d(self, "c4_clacker", -1.0, 1.0)
			down.sort_custom(func(a, b): return (a as Node3D).global_position.distance_to(global_position) > (b as Node3D).global_position.distance_to(global_position))
			for i in down.size():
				down[i].call("detonate", 0.12 + 0.09 * float(i))
			get_tree().create_timer(0.6, false, false, true).timeout.connect(_update_c4)
		return
	# let go: a tap throws one (the hand comes up with it and lobs it: _c4_anim_update)
	if not _c4_fired and _c4 > 0 and _c4_down().size() < C4.cap() and _c4_anim < 0.0:
		_c4 -= 1
		Main._saved_c4 = _c4
		_c4_anim = 0.0
		_c4_thrown = false
		get_tree().create_timer(0.05, false, false, true).timeout.connect(_update_c4)
	_c4_hold = -1.0

# ---- the throw, seen (2026-11-17, asked for: "add an animation for throwing
# down c4"): the gun dips out of the way, the left hand comes up from low on the
# left with a brick lying across its palm, the fingers curled over its edge,
# draws back and lobs it underhand; the charge leaves the hand where the brick
# is at C4_RELEASE, and the hand drops away as the gun comes back up. ----
var _c4_vm: Node3D                     # the hand and its brick, in the camera's space
var _c4_vm_brick: Node3D
var _throw_fingers: Array = []
var _throw_arm: Node3D
var _c4_anim := -1.0                   # time into the throw (-1: none)
var _c4_thrown := false
const C4_ANIM := 0.62
const C4_RELEASE := 0.37
# the hand's keys: time, where (camera space), how it is turned (radians)
const C4_KEYS := [
	[0.0, Vector3(-0.3, -0.62, -0.3), Vector3(0.7, 0.0, 0.0)],
	[0.16, Vector3(-0.2, -0.24, -0.42), Vector3(0.0, 0.0, 0.0)],
	[0.28, Vector3(-0.23, -0.33, -0.32), Vector3(0.45, 0.12, 0.05)],
	[0.37, Vector3(-0.11, -0.17, -0.6), Vector3(-0.55, -0.1, 0.0)],
	[0.62, Vector3(-0.26, -0.72, -0.45), Vector3(-0.3, 0.0, 0.0)],
]
const C4_DIP_P := Vector3(0.06, -0.24, 0.08)    # the gun lowered out of the way
const C4_DIP_R := Vector3(-0.55, 0.35, 0.45)

func _c4_build_vm() -> void:
	_c4_vm = Node3D.new()
	_c4_vm.visible = false
	_view.add_child(_c4_vm)
	# the grip's frame: Y along the brick, the palm on its -X face, the fingers
	# round its -Z edge (hands.gd wrap_finger), set so the brick lies across the
	# palm turned up, pointing a little right and up
	var y := Vector3(0.35, 0.15, -0.92).normalized()
	var x := Vector3(0.15, 1.0, 0.1)
	x = (x - y * x.dot(y)).normalized()
	var gb := Basis(x, y, x.cross(y))
	var gf := Node3D.new()
	gf.transform = Transform3D(gb, Vector3.ZERO)
	_c4_vm.add_child(gf)
	# the brick, at half the dropped one's size, centred on the grip
	var mi := MeshInstance3D.new()
	Build.props(mi, {mesh = Loot.c4(), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		transform = Transform3D(Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)).scaled(Vector3.ONE * 0.5), Vector3(-0.026, 0.0, 0.0))})
	gf.add_child(mi)
	_c4_vm_brick = mi
	var hd := Vector2(0.026, 0.068)
	var hk := 0.006
	var h := Hands.new("c4")
	var mcp: Array = []
	var sk := Vector3.ZERO
	for f in [[0.042, 0.0128, 0.03, [0.058, 0.038, 0.03]], [0.017, 0.0134, 0.03, [0.062, 0.04, 0.032]],
			[-0.008, 0.0128, 0.032, [0.058, 0.038, 0.03]], [-0.031, 0.0112, 0.036, [0.048, 0.032, 0.026]]]:
		var finger := h.jointed_finger(gf, f[0], f[1], f[2], f[3], -1.0, Vector2.ZERO, hd, hk)
		_throw_fingers.append(finger)
		mcp.append(finger["knuckle"])
		sk += mcp[mcp.size() - 1] / 4.0
	var fore := gb.inverse() * Vector3(-0.55, -0.55, 0.62)
	var wrist := h.hand_body(gf, mcp, Vector3.LEFT, Vector3.BACK, Vector3(0.06, 0.0, 0.0), fore, true, true)
	_throw_arm = h.forearm
	var tx := -hd.x - 0.013
	h.thumb(gf, [sk.lerp(wrist, 0.5) + Vector3(-0.004, 0.03, 0.01), Vector3(tx, 0.065, 0.03),
		Vector3(tx, 0.088, 0.016), Vector3(tx + 0.002, 0.108, 0.004), Vector3(tx + 0.004, 0.124, -0.004)],
		0.0136, Vector3(-1.0, 0.0, 0.0))

func _c4_anim_update(delta: float) -> void:
	if _c4_anim < 0.0:
		return
	if _c4_vm == null:
		_c4_build_vm()
	_c4_anim += delta
	var t := minf(_c4_anim, C4_ANIM)
	var i := 0
	while i < C4_KEYS.size() - 2 and t > float(C4_KEYS[i + 1][0]):
		i += 1
	var a: Array = C4_KEYS[i]
	var b: Array = C4_KEYS[i + 1]
	var k := smoothstep(float(a[0]), float(b[0]), t)
	_c4_vm.visible = true
	_c4_vm.position = (a[1] as Vector3).lerp(b[1], k)
	_c4_vm.rotation = (a[2] as Vector3).lerp(b[2], k)
	# The elbow leads into the throw. The wrist follows through after release.
	var lead := smoothstep(0.17,0.29,t)*(1.0-smoothstep(0.29,C4_RELEASE,t))
	var cast := smoothstep(0.29,C4_RELEASE,t)*(1.0-smoothstep(C4_RELEASE,0.49,t))
	var follow := smoothstep(C4_RELEASE,0.435,t)*(1.0-smoothstep(0.435,C4_ANIM,t))
	_throw_arm.rotation = Vector3(0.04*lead,-0.19*lead+0.24*cast-0.1*follow,0.1*cast)
	_c4_vm.rotation += Vector3(-0.17,0.09,-0.18)*follow
	var spread := smoothstep(C4_RELEASE-0.045,C4_RELEASE+0.053,t) * (1.0-smoothstep(C4_RELEASE+0.105,C4_ANIM,t))
	Hands.pose_fingers(_throw_fingers, Hands.blend(_throw_fingers, Vector3(0,-1,-1), Vector3(-0.61,0.22,0.14), spread))
	_c4_vm_brick.visible = not _c4_thrown
	# the gun dips out of the way and comes back (unless a swing has it)
	if _melee_t < 0.0:
		var w := smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.42, C4_ANIM, t))
		_hand.position = C4_DIP_P * w
		_hand.rotation = C4_DIP_R * w
	if not _c4_thrown and t >= C4_RELEASE:
		_c4_thrown = true
		var fwd := -_cam.global_basis.z
		var c := C4.new()
		get_tree().current_scene.add_child(c)
		c.throw(held_out(_c4_vm_brick.global_position + fwd * 0.1 * _held_k),
			fwd * C4_THROW + Vector3.UP * 2.5 + Vector3(velocity.x, 0.0, velocity.z) * 0.4, self)
		_c4_vm_brick.visible = false
		Sfx.play_2d(self, "swing", -8.0, 1.25)
		get_tree().create_timer(0.05, false, false, true).timeout.connect(_update_c4)
	if _c4_anim >= C4_ANIM:
		_c4_anim = -1.0
		_c4_vm.visible = false
		if _melee_t < 0.0:
			_hand.position = Vector3.ZERO
			_hand.rotation = Vector3.ZERO

# ---- THE MEDKIT (2026-12-31, asked for: it "should take about half a second,
# involve you injecting yourself, and block you from attacking while doing it.
# this should make heals less effortlessly spammable"; twice as long since that
# evening, asked for: "too fast and convenient") ----
# The key starts it if you have a kit and want for health: the gun goes down out
# of the way, your left forearm comes up and you put an injector into it
# (injector.gd). The kit is spent and the health is yours as the needle goes in
# (Injector.JAB), so one cut short costs nothing. Until it is over both your hands
# are full (`hands_full`): no shot, aim or reload (gun.gd `_tap`, `_down`; one
# under way waits where it is, `_work`), no blow, no charge thrown or set off. A
# swing or a throw already begun is finished first, and a press in the last
# INJ_HOLD of anything is kept.
const Injector = preload("res://scripts/injector.gd")
const INJ_HOLD := 0.35
const INJ_DIP_P := Vector3(0.12, -0.5, 0.14)
const INJ_DIP_R := Vector3(-0.75, 0.25, 0.3)
var _inj_t := -1.0                     # time into it (-1: none)
var _inj_did := false
var _inj_want := 0.0
var _inj_vm: Injector

func hands_full() -> bool:
	return _inj_t >= 0.0

func _inject_update(delta: float) -> void:
	_inj_want = maxf(0.0, _inj_want - delta)
	if Input.is_action_just_pressed("heal"):
		_inj_want = INJ_HOLD
	if _inj_t < 0.0:
		if _inj_want <= 0.0 or _medkits <= 0 or _hp >= _hp_max - 0.1 or _dying or unarmed or _melee_t >= 0.0 or _c4_anim >= 0.0:
			return
		_inj_want = 0.0
		_inj_t = 0.0
		_inj_did = false
		_c4_hold = -1.0
		if _inj_vm == null:
			_inj_vm = Injector.new()
			_view.add_child(_inj_vm)
		_inj_vm.visible = true
		Sfx.play_2d(self, "heal", -2.0, randf_range(0.97, 1.03))    # (its cap, and its jab at Injector.JAB)
	_inj_t += delta
	var t := minf(_inj_t, Injector.TIME)
	_inj_vm.pose(t)
	var w := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(Injector.OFF, Injector.TIME, t))
	_hand.position = INJ_DIP_P * w
	_hand.rotation = INJ_DIP_R * w
	if not _inj_did and t >= Injector.JAB:
		_inj_did = true
		add_shake(0.03)
		_medkits -= 1
		Main._saved_kits = _medkits   # keep the run state authoritative at all times
		var was := _hp
		add_health(KIT_HEAL)
		Main.RunStats.kit_used(_hp - was)   # (RUN HISTORY: what it healed)
		_adren_n = 0         # ADRENALINE: a medkit spends every stack (2026-12-15, asked for)
		_adren_t = 0.0
		_update_kits()
	if _inj_t >= Injector.TIME or _dying:
		_inject_stop()

func _inject_stop() -> void:
	if _inj_t < 0.0:
		return
	_inj_t = -1.0
	_inj_vm.visible = false
	_hand.position = Vector3.ZERO
	_hand.rotation = Vector3.ZERO

# On the two exposed maps return to the arrival pad, even on a debug
# deploy. A little clearance above the pad also clears a landed pod deck.
func void_fall() -> void:
	if Main._noclip:
		return                 # (flying: below the roofs is where you meant to be)
	var pad := Main._level in [2, 17]
	var loss := DROP_FALL_DMG if pad else VOID_FALL_DMG
	if not Main._godmode:
		Main.taken(null, minf(loss, _hp - 1.0), "THE FALL")
		_hp = maxf(1.0, _hp - loss)
	if pad:
		var arrival: Array = Main.POD_ARRIVE[Main._level]
		global_position = arrival[0] + Vector3.UP * 0.42
		rotation.y = arrival[1]
		_cam.rotation.x = 0.0
		_blast_t = 0.0
		_lunge_t = 0.0
	else:
		global_position = _spawn_pos
	velocity = Vector3.ZERO
	_dmg_t = 0.4
	_hit_kick = 0.09
	_update_hp()
	Sfx.play_2d(self, "hit", -2.0, 0.75)

# Snapshot hp + per-weapon ammo into the run state (called on map clear).
func save_run_state() -> void:
	Main._saved_hp = _hp
	Main._saved_kits = _medkits
	Main._saved_c4 = _c4
	Main._saved_c4_fill = _c4_fill
	if _weapon_idx >= 0 and _weapon_idx < _weapon_keys.size():
		Main._saved_weapon = _weapon_keys[_weapon_idx]   # carry the equipped gun over
	for i in _weapons.size():
		Main._saved_ammo[_weapon_keys[i]] = {
			"mag": _weapons[i].get("_mag"),
			"reserve": _weapons[i].get("_reserve"),
			"reload": _weapons[i].reload_at(),     # (one under way goes on after the load)
		}

func _set_weapon_key(k: String) -> void:
	var idx := _weapon_keys.find(k)
	if idx >= 0:
		_set_weapon(idx)

# Rebuild the weapon rack after a shop purchase; `equip` is a gun to bring up
# in hand (one taken in trade for the gun that was there).
func refresh_weapons(equip := "") -> void:
	save_run_state()
	if equip != "":
		Main._saved_weapon = equip
	for w in _weapons:
		w.queue_free()
	_spawn_weapon()

func add_shake(a: float) -> void:
	_shake = maxf(_shake, a)

# ---- recoil: the gun moves your aim. Every shot kicks the view up and a little
# to the side; most of that springs back over the next fraction of a second,
# the rest stays until you pull it down yourself. Heat builds under sustained
# fire and scales the kick (and, through recoil_heat(), the guns' spread), so
# long bursts climb and wander; it cools when you let off. Aiming, crouching
# and standing still steady the gun; sprinting and being airborne do not. ----
const RECOIL_RECOVER := 11.0   # spring-back rate of the recovering part
const RECOIL_COOL := 0.75      # heat lost per second off the trigger
var _rc_pitch := 0.0           # view punch still to spring back (radians, +up)
var _rc_yaw := 0.0
var _rc_heat := 0.0
var _rc_dir := 1.0             # which way this burst wanders
var _rc_roll := 0.0            # camera cant from the sideways kick

func add_recoil(pitch_deg: float, yaw_deg: float, permanent: float, heat_gain: float, shake := 0.0, steady_moving := false) -> void:
	var steady := lerpf(1.0, 0.62, _aim_amt) * lerpf(1.0, 0.8, _crouch_t)
	if not steady_moving:              # (the SMG kicks the same on the move as standing)
		if not is_on_floor():
			steady *= 1.35
		steady *= 1.0 + clampf(Vector2(velocity.x, velocity.z).length() / SPRINT_SPEED, 0.0, 1.0) * 0.25
	var heat_k := 1.0 + _rc_heat * 0.7
	var k := deg_to_rad(pitch_deg) * steady * heat_k * randf_range(0.85, 1.15)
	if _rc_heat < 0.05:
		_rc_dir = 1.0 if randf() < 0.5 else -1.0     # a fresh burst picks its drift
	elif randf() < 0.12:
		_rc_dir = -_rc_dir                          # and occasionally reverses it
	var ky := deg_to_rad(yaw_deg) * steady * (1.0 + _rc_heat * 0.5) * randf_range(0.3, 1.0) * _rc_dir
	_cam.rotation.x = clampf(_cam.rotation.x + k, -_pitch_limit, _pitch_limit)
	rotate_y(ky)
	_rc_pitch += k * (1.0 - permanent)
	_rc_yaw += ky * (1.0 - permanent * 0.5)
	_rc_roll += ky * 1.6
	_rc_heat = minf(_rc_heat + heat_gain, 1.0)
	if shake > 0.0:
		add_shake(shake)

func recoil_heat() -> float:
	return _rc_heat

# ---- melee: one swing for every gun. The hand (everything held, under the
# camera) winds back and across to the right, whips forward and down in a
# butt-stroke that sweeps across the view, and settles. The hit lands at the
# end of the whip, not on the key press, and the gun in hand decides what the
# hit does (melee_strike). Timed in seconds, a part at a time: the windup and
# the whip were halved 2026-11-05 (the hit lands 0.078 s after the press, from
# 0.156, itself a quarter off 2026-11-03), the settle kept as it was.
# Reworked 2026-12-08 (asked for: "a slightly more visceral punch for the melee
# ... perhaps adding a small charge forward"): the swing charges you at the man
# in your sights (_melee_begin), the blow is a sweep of rays (gun.gd
# melee_strike), and a blow that lands punches the view, rebounds the gun and
# knocks him back (it stopped the world for a moment too, a hit-stop, until the
# same day: asked for, "get rid of the slomo entirely for hits"). ----
const MELEE_WIND := 0.0375            # the snap back
const MELEE_WHIP := 0.051             # the whip across
const MELEE_SETTLE := 0.163           # back to rest
const MELEE_HIT := 0.8                # how far into the whip the strike connects
const MELEE_CD := 0.45
const MELEE_WIND_P := Vector3(0.06, 0.03, 0.06)
const MELEE_WIND_R := Vector3(0.16, -0.50, 0.38)     # muzzle up, swung right, canted
const MELEE_COCK_P := Vector3(0.03, 0.02, 0.05)      # held cocked through a charge: drawn further back
const MELEE_COCK_R := Vector3(0.1, -0.18, 0.12)
const MELEE_STRIKE_P := Vector3(-0.07, -0.07, -0.30)
const MELEE_STRIKE_R := Vector3(-0.38, 0.58, -0.32)  # muzzle down, swept left, forward
const MELEE_REBOUND_P := Vector3(0.03, 0.04, 0.11)   # a blow that lands throws the gun back off him...
const MELEE_REBOUND_R := Vector3(0.3, -0.24, 0.14)   # ...muzzle up and back the way it came
# The charge: a swing finds the man nearest your sights within MELEE_CONE and
# MELEE_REACH (a wall between rules him out) and drives you at him, to
# MELEE_STOP short of him and at most MELEE_LUNGE, the swing held cocked until
# you are there; with no one there you still step MELEE_STEP into it, on the
# ground and only onto floor.
const MELEE_REACH := 6.0
const MELEE_CONE := 0.36              # radians off your sights
const MELEE_STOP := 1.35
const MELEE_LUNGE := 3.2
const MELEE_STEP := 0.9
const MELEE_COMING := 7.0             # m/s toward you: no charge at him
const MELEE_LUNGE_T := 0.06           # the charge takes this, and...
const MELEE_LUNGE_PER := 0.034        # ...this a metre (3.2 m in 0.17 s)
var _hand: Node3D
var _melee_t := -1.0                  # time into the swing, or -1 when idle
var _melee_cd := 0.0
var _melee_hit := false
var _melee_wind := MELEE_WIND         # this swing's windup: longer through a charge
var _melee_conn := -1.0               # when into the swing it connected, or -1
var _cock_amt := 0.0                  # how far the swing is drawn on past its windup
var _lunge_t := 0.0                   # the charge's time left
var _lunge_v := 0.0                   # its speed
var _lunge_dir := Vector3.ZERO
var _lunge_to: Node3D = null          # the man it is going for, or none

func _melee_update(delta: float) -> void:
	if unarmed:
		return
	if Main.act_two():
		_sword_update(delta)
		return
	_melee_cd = maxf(0.0, _melee_cd - delta)
	var rav := Main.tier("ravaging") >= 1     # RAVAGING STRIKES: a longer charge, a quicker swing
	if Input.is_action_just_pressed("melee") and _melee_cd <= 0.0 and _melee_t < 0.0 and not _dying and not hands_full():
		_melee_cd = RAV_CD if rav else MELEE_CD
		_melee_t = 0.0
		_melee_hit = false
		_melee_conn = -1.0
		_cock_amt = 0.0
		_melee_begin()
	if _melee_t < 0.0:
		return
	_melee_t += delta * (RAV_SPEED if rav else 1.0)
	var t := _melee_t
	# a charge's swing whips the moment he is in the gun's reach (never sooner than
	# an ordinary swing would), so the blow never lands later than one would
	if t < _melee_wind and _melee_wind > MELEE_WIND and _melee_in_reach():
		_melee_wind = maxf(MELEE_WIND, t)
	var wind := _melee_wind
	var p: Vector3
	var r: Vector3
	if t < wind:
		var k := 1.0 - pow(1.0 - minf(t / MELEE_WIND, 1.0), 2.0)                 # snap back fast...
		_cock_amt = smoothstep(MELEE_WIND, wind, t) if wind > MELEE_WIND else 0.0   # ...and draw on through the charge
		p = MELEE_WIND_P * k + MELEE_COCK_P * _cock_amt
		r = MELEE_WIND_R * k + MELEE_COCK_R * _cock_amt
	elif t < wind + MELEE_WHIP:
		var k := smoothstep(0.0, 1.0, (t - wind) / MELEE_WHIP)  # the whip
		p = (MELEE_WIND_P + MELEE_COCK_P * _cock_amt).lerp(MELEE_STRIKE_P, k)
		r = (MELEE_WIND_R + MELEE_COCK_R * _cock_amt).lerp(MELEE_STRIKE_R, k)
	else:
		var k := smoothstep(0.0, 1.0, (t - wind - MELEE_WHIP) / MELEE_SETTLE)   # settle
		p = MELEE_STRIKE_P.lerp(Vector3.ZERO, k)
		r = MELEE_STRIKE_R.lerp(Vector3.ZERO, k)
	if _melee_conn >= 0.0:
		# it landed: the gun rebounds off him and the shock comes up your arms
		var e := t - _melee_conn
		var bk := minf(e / 0.03, 1.0) * exp(-e * 11.0)
		p += MELEE_REBOUND_P * bk
		r += MELEE_REBOUND_R * bk
	_hand.position = p
	_hand.rotation = r
	if not _melee_hit and t >= wind + MELEE_WHIP * MELEE_HIT:
		_melee_hit = true
		_melee_land()
	if t >= wind + MELEE_WHIP + MELEE_SETTLE:
		_melee_t = -1.0
		_hand.position = Vector3.ZERO
		_hand.rotation = Vector3.ZERO

# ---- THE SWORD (ACT II, 2026-12-24, asked for: "Daybreak can now use his sword as
# his melee, which is faster, has longer reach, and has a flat 20% crit chance") ----
# The blade out of his arm (blade_arm.gd, the ending's), on the left one, the gun
# let down out of its way: a forehand from high on the left down across you, then
# back the other way, turn about while you keep at it. All of the melee's rules
# are as they are (the charge, what it knocks, RAVAGING STRIKES, the Bad Man's
# swat; the damage is the gun in hand's own): what it changes is SWORD_CD between
# swings (0.45 before), SWORD_REACH more reach (gun.gd) and its crit (gun.gd
# SWORD_CRIT). The blow lands when a gun's would, 0.078 s after the press.
# The arm is laid by where its elbow and its fist are (in _view's space), the
# blade carrying on along the forearm, edge first; a band of its light is left
# along the way it came.
const BladeArm = preload("res://scripts/blade_arm.gd")
const SWORD_CD := 0.3
const SWORD_RAV_CD := 0.21            # (with RAVAGING STRIKES)
const SWORD_WIND := 0.04
const SWORD_WHIP := 0.09
const SWORD_HIT := 0.42               # how far through the cut it is on him
const SWORD_SETTLE := 0.16
const SWORD_STAY := 0.4               # ...and it is kept up this long after, for another
const SWORD_DIP_P := Vector3(0.09, -0.2, 0.1)      # the gun meanwhile
const SWORD_DIP_R := Vector3(-0.42, -0.3, -0.35)
const SWORD_CUTS := [
	[[Vector3(-0.52, -0.2, -0.05), Vector3(-0.5, 0.1, -0.28)], [Vector3(-0.36, -0.26, -0.12), Vector3(-0.15, -0.05, -0.43)],
		[Vector3(-0.17, -0.25, -0.22), Vector3(0.13, -0.27, -0.4)]],
	[[Vector3(-0.2, -0.22, -0.2), Vector3(0.1, -0.03, -0.34)], [Vector3(-0.2, -0.28, -0.1), Vector3(-0.15, -0.12, -0.43)],
		[Vector3(-0.34, -0.3, -0.06), Vector3(-0.5, -0.2, -0.3)]],
]
const SWORD_GUARD := [Vector3(-0.44, -0.5, -0.08), Vector3(-0.37, -0.33, -0.34)]
const SWORD_LOW := [Vector3(-0.46, -0.85, 0.02), Vector3(-0.43, -0.64, -0.2)]
var _sword: Node3D = null             # the arm, held in _view; its own model is mirrored under it
var _sword_arm: Node3D
var _sword_band: MeshInstance3D
var _sword_cut := 0
var _sword_from := Transform3D.IDENTITY
var _sword_stay := 0.0
var _sword_out := 0.0                 # how far up out of nowhere it is (and the blade out of it)
var _sword_dip := 0.0
var _sword_flash := 0.0               # a crit: the blade gone white

func _sword_build() -> void:
	_sword = Node3D.new()
	_view.add_child(_sword)
	_sword_arm = BladeArm.new()
	_sword_arm.scale = Vector3(-1.0, 1.0, 1.0)
	_sword.add_child(_sword_arm)
	_sword.transform = _sword_lay(SWORD_LOW[0], SWORD_LOW[1], Vector3.RIGHT)
	_sword.visible = false
	_sword_band = MeshInstance3D.new()
	Build.props(_sword_band, {mesh = ImmediateMesh.new(), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, visible = false,
		material_override = Build.mat({
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
			blend_mode = BaseMaterial3D.BLEND_MODE_ADD, cull_mode = BaseMaterial3D.CULL_DISABLED, vertex_color_use_as_albedo = true,
			disable_fog = true, depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED,
		})})
	_view.add_child(_sword_band)

# The arm with its elbow and fist there, the flat of the blade turned so that it
# goes edge first along `way`, and his palm to the floor.
func _sword_lay(elbow: Vector3, fist: Vector3, way: Vector3) -> Transform3D:
	var z := (elbow - fist).normalized()
	var x := (way - z * way.dot(z))
	x = x.normalized() if x.length() > 0.001 else z.cross(Vector3.UP).normalized()
	var y := z.cross(x)
	if y.y < 0.0:
		x = -x
		y = -y
	return Transform3D(Basis(x, y, z), fist)

func _sword_at(cut: int, u: float) -> Transform3D:
	var k: Array = SWORD_CUTS[cut]
	var w := [2.0 * (u - 0.5) * (u - 1.0), 4.0 * u * (1.0 - u), 2.0 * u * (u - 0.5)]
	var v := [4.0 * u - 3.0, 4.0 - 8.0 * u, 4.0 * u - 1.0]
	var e := Vector3.ZERO
	var f := Vector3.ZERO
	var way := Vector3.ZERO
	for i in 3:
		e += k[i][0] * float(w[i])
		f += k[i][1] * float(w[i])
		way += ((k[i][1] as Vector3) * 2.6 - (k[i][0] as Vector3) * 1.6) * float(v[i])    # (how its point is moving)
	return _sword_lay(e, f, way)

func _sword_update(delta: float) -> void:
	if _sword == null:
		_sword_build()
	_melee_cd = maxf(0.0, _melee_cd - delta)
	var rav := Main.tier("ravaging") >= 1
	if Input.is_action_just_pressed("melee") and _melee_cd <= 0.0 and (_melee_t < 0.0 or _melee_hit) and not _dying and not hands_full():
		_melee_cd = SWORD_RAV_CD if rav else SWORD_CD
		_sword_cut = 1 - _sword_cut if _sword_out > 0.5 else 0
		_sword_from = _sword.transform
		_melee_t = 0.0
		_melee_hit = false
		_melee_conn = -1.0
		_sword_stay = SWORD_STAY
		_melee_begin()
	var on := _melee_t >= 0.0
	if not on and _sword_out <= 0.0:
		return
	if not on:
		# kept up a moment for another, unless you want your hands for something
		_sword_stay = maxf(_sword_stay - delta, 0.0)
		if _c4_anim >= 0.0 or hands_full() or Input.is_action_pressed("fire") or Input.is_action_pressed("aim") or Input.is_action_pressed("reload"):
			_sword_stay = 0.0
	_sword_out = move_toward(_sword_out, 1.0 if on or _sword_stay > 0.0 else 0.0, delta / (0.035 if on else 0.16))
	_sword_dip = move_toward(_sword_dip, 1.0 if on or _sword_stay > 0.0 else 0.0, delta / (0.07 if on else 0.15))
	_sword_flash = maxf(_sword_flash - delta * 4.0, 0.0)
	_sword.visible = true
	var band := 0.0
	var u := 0.0
	if on:
		_melee_t += delta * (RAV_SPEED if rav else 1.0)
		var t := _melee_t
		if t < _melee_wind and _melee_wind > SWORD_WIND and _melee_in_reach():
			_melee_wind = maxf(SWORD_WIND, t)
		var wind := _melee_wind
		if t < wind:
			_sword.transform = _sword_from.interpolate_with(_sword_at(_sword_cut, 0.0), 1.0 - pow(1.0 - minf(t / SWORD_WIND, 1.0), 2.0))
		elif t < wind + SWORD_WHIP:
			u = smoothstep(-0.35, 1.0, (t - wind) / SWORD_WHIP)
			u = (u - smoothstep(-0.35, 1.0, 0.0)) / (1.0 - smoothstep(-0.35, 1.0, 0.0))
			_sword.transform = _sword_at(_sword_cut, u)
			band = 1.0
		else:
			var k := minf((t - wind - SWORD_WHIP) / SWORD_SETTLE, 1.0)
			u = 1.0
			band = pow(1.0 - k, 2.0)
			_sword.transform = _sword_at(_sword_cut, 1.0).interpolate_with(_sword_lay(SWORD_GUARD[0], SWORD_GUARD[1], Vector3.RIGHT), smoothstep(0.25, 1.0, k))
		if not _melee_hit and t >= wind + SWORD_WHIP * SWORD_HIT:
			_melee_hit = true
			_melee_land()
		if t >= wind + SWORD_WHIP + SWORD_SETTLE:
			_melee_t = -1.0
	else:
		var g := _sword_lay(SWORD_GUARD[0], SWORD_GUARD[1], Vector3.RIGHT)
		_sword.transform = _sword_lay(SWORD_LOW[0], SWORD_LOW[1], Vector3.RIGHT).interpolate_with(g, smoothstep(0.0, 1.0, _sword_out))
	_sword_arm.call("slide", smoothstep(0.0, 0.8, _sword_out), 1.0 + 1.6 * _sword_flash)
	_sword_streak(u, band)
	if on or (_c4_anim < 0.0 and not hands_full()):
		var d := smoothstep(0.0, 1.0, _sword_dip)
		_hand.position = SWORD_DIP_P * d
		_hand.rotation = SWORD_DIP_R * d
	if not on and _sword_out <= 0.0 and _sword_dip <= 0.0:
		_sword.visible = false
		_sword_band.visible = false

# The band of light behind the edge, from where the cut is back over what it has crossed.
func _sword_streak(u: float, a: float) -> void:
	_sword_band.visible = a > 0.01
	if not _sword_band.visible:
		return
	var im := _sword_band.mesh as ImmediateMesh
	im.clear_surfaces()
	var col := BladeArm.BLADE_COL.lerp(Color.WHITE, 0.08 + 0.9 * _sword_flash)
	# (three strips of it, so it dies away at the wrist and past the point both)
	var rows := [[0.1, 0.0], [0.62, 0.32], [0.95, 1.0], [1.06, 0.0]]
	for r in 3:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 19:
			var k := float(i) / 18.0
			var xf := _sword_at(_sword_cut, maxf(u - 0.62 * k, 0.0))
			var lit := a * pow(1.0 - k, 1.7) * minf(k * 9.0 + 0.35, 1.0) * (0.62 + 0.8 * _sword_flash)
			for e: Array in [rows[r], rows[r + 1]]:
				var c := lit * float(e[1])
				im.surface_set_color(Color(col.r * c, col.g * c, col.b * c, 1.0))
				im.surface_add_vertex(xf * Vector3(0.0, BladeArm.BLADE_Y, -BladeArm.BLADE_LEN * float(e[0])))
		im.surface_end()

# The swing starts: the charge, if there is anyone to charge, else a step into it.
func _melee_begin() -> void:
	var sword := Main.act_two()
	_melee_wind = SWORD_WIND if sword else MELEE_WIND
	_lunge_to = _melee_target()
	var dist := 0.0
	var go := Vector3.ZERO
	if _lunge_to != null:
		go = _lunge_to.global_position - global_position
		go.y = 0.0
		dist = clampf(go.length() - MELEE_STOP, 0.0, RAV_LUNGE if Main.tier("ravaging") >= 1 else MELEE_LUNGE)
		go = go.normalized()
		# a man already rushing you is let come (the Bad Man's charge): meeting
		# him halfway only brings his blow in before yours
		var tv = _lunge_to.get("velocity")
		if tv is Vector3 and (tv as Vector3).dot(-go) > MELEE_COMING:
			dist = 0.0
			go = Vector3.ZERO
	if Main.tier("ravaging") >= 1 and (_lunge_to == null or go != Vector3.ZERO):
		# RAVAGING STRIKES: every swing drives you RAV_DASH on, at the man if
		# there is one (through where he stands: the blow knocks him clear) and
		# else the way you look (2026-12-15, asked for: "a solid 5 meters"; at a
		# man it stopped MELEE_STOP short, 0.7 m of charge at 2.5 m), in the air
		# too; on the ground only as far as there is floor (half way and the end)
		if go == Vector3.ZERO:
			go = -_cam.global_basis.z
			go.y = 0.0
			go = go.normalized()
		if go.length() > 0.5:
			dist = RAV_DASH
			if is_on_floor():
				while dist > 1.5 and not (_melee_floor(go * dist) and _melee_floor(go * dist * 0.5)):
					dist -= 1.0
				if dist <= 1.5:
					dist = MELEE_STEP if _melee_floor(go * 1.3) else 0.0
	elif _lunge_to == null and is_on_floor():
		go = -_cam.global_basis.z
		go.y = 0.0
		go = go.normalized()
		if go.length() > 0.5 and _melee_floor(go * 1.3):
			dist = MELEE_STEP
	dist *= lerpf(1.0, 0.4, _wade_in)           # (WADING: less than half as far, and slower)
	if dist > 0.15:
		_lunge_t = MELEE_LUNGE_T + MELEE_LUNGE_PER * dist * lerpf(1.0, 2.2, _wade_in)
		_lunge_v = dist / _lunge_t
		_lunge_dir = go
		# out of reach, the swing is held cocked until you arrive (or he is in
		# reach sooner: _melee_update), the whip starting just before
		if _lunge_to != null and not _melee_in_reach():
			_melee_wind = maxf(_melee_wind, _lunge_t * (RAV_SPEED if Main.tier("ravaging") >= 1 else 1.0) - MELEE_WHIP * 0.5)   # (in the swing's time)
		_rc_roll -= 0.03 * minf(dist, 2.0)                                     # you lean into it
		if not mute_steps:
			Sfx.play_2d(self, "env_step_%s_%d" % [_surface(), randi_range(0, 3)], -6.0, randf_range(0.9, 1.0))
	Sfx.play_2d(self, "sword_swing" if sword else "swing", -4.0 + minf(dist, 2.0), randf_range(0.95, 1.08) - 0.06 * minf(dist, 2.0))

# The man the charge is going for is within the gun's own melee reach.
func _melee_in_reach() -> bool:
	if _lunge_to == null or not is_instance_valid(_lunge_to) or _weapon_idx >= _weapons.size():
		return false
	var w = _weapons[_weapon_idx]
	var reach: float = w.melee_reach() if w.has_method("melee_reach") else 3.0
	var at := _lunge_to.global_position + Vector3.UP * 1.1
	return _cam.global_position.distance_to(at) <= reach - 0.3

# The man nearest your sights within the charge's cone and reach, with nothing
# solid between, or none.
func _melee_target() -> Node3D:
	var eye := _cam.global_position
	var fwd := -_cam.global_basis.z
	var space := get_world_3d().direct_space_state
	var best: Node3D = null
	var best_s := INF
	for n in get_tree().get_nodes_in_group("bots"):
		var b := n as Node3D
		if b == null or not b.is_visible_in_tree() or bool(b.get("_dead")):
			continue
		var at := b.global_position + Vector3.UP * 1.1
		var to := at - eye
		var d := to.length()
		if d > (RAV_REACH if Main.tier("ravaging") >= 1 else MELEE_REACH) or d < 0.3 or absf(to.y) > 2.2:
			continue
		var ang := fwd.angle_to(to)
		if ang > MELEE_CONE:
			continue
		var s := ang * 4.0 + d * 0.25
		if s >= best_s:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, at, 1)
		var ex: Array[RID] = [get_rid()]
		if b is CollisionObject3D:
			ex.append((b as CollisionObject3D).get_rid())
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and not (hit.collider is Node and (hit.collider as Node).is_in_group("bots")):
			continue
		best = b
		best_s = s
	return best

# Floor `off` ahead of you, not more than a step and a half down.
func _melee_floor(off: Vector3) -> bool:
	var a := global_position + off + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN * 2.0, 1)
	var ex: Array[RID] = [get_rid()]
	q.exclude = ex
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# The charge carries you (from the movement, after the steering): your feet are
# its until you are there, then most of the speed is let go.
func _lunge_tick(delta: float) -> void:
	if _lunge_t <= 0.0:
		return
	_lunge_t -= delta
	var arrived := false
	if _lunge_to != null and is_instance_valid(_lunge_to):
		var to := _lunge_to.global_position - global_position
		to.y = 0.0
		arrived = to.length() <= MELEE_STOP and Main.tier("ravaging") < 1   # (RAVAGING STRIKES runs on through: the blow knocks him clear)
		if to.length() > (MELEE_STOP if Main.tier("ravaging") >= 1 else 0.2):
			_lunge_dir = to.normalized()      # (it follows him if he moves)
	if _lunge_t <= 0.0 or arrived:
		_lunge_t = 0.0
		velocity.x = _lunge_dir.x * _lunge_v * 0.2
		velocity.z = _lunge_dir.z * _lunge_v * 0.2
	else:
		velocity.x = _lunge_dir.x * _lunge_v
		velocity.z = _lunge_dir.z * _lunge_v

# The blow lands, or doesn't.
func _melee_land() -> void:
	_melee_punch(-1.1, 1.0)                                    # the body follows the swing
	if _weapon_idx >= _weapons.size() or not _weapons[_weapon_idx].has_method("melee_strike"):
		return
	var w = _weapons[_weapon_idx]
	var aim := Vector3.INF
	if _lunge_to != null and is_instance_valid(_lunge_to) and not bool(_lunge_to.get("_dead")):
		aim = _lunge_to.global_position + Vector3.UP * 1.1
	if not w.melee_strike(aim):
		return
	_melee_conn = _melee_t
	var kind: int = w.get("melee_hit_kind") if w.get("melee_hit_kind") != null else 0
	if kind == 0:
		add_shake(0.05)                                        # the world: a jar up the arms
		_melee_punch(-0.5, -0.4)
		return
	if bool(w.get("melee_crit")):
		_sword_flash = 1.0
		add_shake(0.17)
	add_shake(0.1 if kind == 2 else 0.08)
	_melee_punch(-1.8, 1.3)                                    # the shock of it
	if _lunge_t > 0.0 and Main.tier("ravaging") >= 1:
		_lunge_to = null                                       # RAVAGING STRIKES: on through, straight, the full RAV_DASH
	elif _lunge_t > 0.0:
		_lunge_t = 0.0                                         # you stop dead on him
		velocity.x *= 0.15
		velocity.z *= 0.15

# A kick to the view that springs back (the recoil's own channels).
func _melee_punch(pitch_deg: float, yaw_deg: float) -> void:
	var k := deg_to_rad(pitch_deg)
	_cam.rotation.x = clampf(_cam.rotation.x + k, -_pitch_limit, _pitch_limit)
	_rc_pitch += k
	var ky := deg_to_rad(yaw_deg)
	rotate_y(ky)
	_rc_yaw += ky
	_rc_roll += ky * 1.8

# Spring the view back through the recovering part of the last kicks.
func _recoil_settle(delta: float) -> void:
	var rec := 1.0 - exp(-RECOIL_RECOVER * delta)
	var dp := _rc_pitch * rec
	_cam.rotation.x = clampf(_cam.rotation.x - dp, -_pitch_limit, _pitch_limit)
	_rc_pitch -= dp
	var dy := _rc_yaw * rec
	rotate_y(-dy)
	_rc_yaw -= dy
	_rc_roll = lerpf(_rc_roll, 0.0, 1.0 - exp(-12.0 * delta))
	_rc_heat = maxf(0.0, _rc_heat - delta * RECOIL_COOL)

# Flung (a warden's bash, a mangler's throw, a boss's blow): take the velocity and
# refresh air jumps so you can catch yourself with a double-jump.
func launch(vel: Vector3) -> void:
	vel *= lerpf(1.0, WADE_THROW, _wade_in)
	if absf(vel.x) > 0.01 or absf(vel.z) > 0.01:
		velocity.x = vel.x
		velocity.z = vel.z
	velocity.y = vel.y
	_refill_jumps(_max_jumps)
	_coyote = 0.0
	_was_on_floor = false
	add_shake(0.04)

# Thrown by a blast (c4.gd): `v` added to how you were going (a fall is
# stopped first, if it throws you up), your air jumps back, and for BLAST_HOLD
# the flight is the blast's: no steering or friction eats it, and letting go of
# jump does not cut it.
func blast_push(v: Vector3) -> void:
	v *= lerpf(1.0, WADE_THROW, _wade_in)
	if v.y > 0.0 and velocity.y < 0.0:
		velocity.y = 0.0
	velocity += v                 # (uncapped, asked for 2026-11-17: chained charges stack)
	_blast_t = BLAST_HOLD
	_refill_jumps(_max_jumps)
	_coyote = 0.0
	_was_on_floor = false
	add_shake(0.06)

# HELD (2026-12-22): something has hold of you (THE RAIN's claw, rain_claw.gd; a
# building coming down round you, hospital.gd hold_in). You are where it says
# (`held_at`, your feet) until it lets go; you can still look round, shoot and
# heal. One holder at a time: the next takes you off the last.
var held_by: Node = null
var held_at := Vector3.ZERO

func hold(by: Node) -> void:
	held_by = by
	held_at = global_position
	velocity = Vector3.ZERO
	_sliding = false
	_blast_t = 0.0

func let_go(vel: Vector3) -> void:
	held_by = null
	velocity = vel
	_jumps_left = _max_jumps
	_air_refills = 0
	_coyote = 0.0
	_was_on_floor = false

func _held_tick(delta: float) -> void:
	global_position = held_at
	velocity = Vector3.ZERO
	_jump_buf = 0.0
	_was_on_floor = false
	_air_t += delta
	_after_move(delta, false)

# Jumps given back in the air: never past the most you hold, nor past
# AIR_REFILLS in one flight.
func _refill_jumps(n: int) -> void:
	var give := mini(mini(n, AIR_REFILLS - _air_refills), _max_jumps - _jumps_left)
	if give > 0:
		_jumps_left += give
		_air_refills += give

func add_health(amount: float) -> void:
	_hp = minf(_hp + amount, _hp_max)
	_update_hp()

func _set_weapon(idx: int) -> void:
	if unarmed:
		return
	if idx < 0 or idx >= _weapons.size() or idx == _weapon_idx:
		return
	_weapon_idx = idx
	for i in _weapons.size():
		_weapons[i].set_active(i == idx)

func take_damage(amount: float, point: Vector3, attacker: Node = null) -> void:
	if puppet:
		return                 # (the ending has you: nothing else does)
	if _pr_t > 0.0:
		# PANIC ROOM: the shield takes it
		Sfx.play_2d(self, "shield_ping", -9.0, randf_range(1.2, 1.4))
		_dmg_dir_from(attacker, point, true)
		return
	# AEGIS: a chance the shot glances off (11%, 16% at II, 20% at III)
	var aegis := Main.tier("aegis")
	if aegis > 0 and randf() < float(AEGIS_CHANCE[aegis]):
		Sfx.play_2d(self, "marker", -6.0, 1.45)
		Sfx.play_2d(self, "aegis", -4.0, randf_range(0.97, 1.03))   # (a bell over it)
		_dmg_dir_from(attacker, point, true)              # light, where the hit would have shown
		return
	# Every blow lands at BASE_GUARD: a core of the game, not a perk's
	amount *= BASE_GUARD
	# ADRENALINE: each stack takes a little off every blow
	if _adren_n > 0:
		amount *= 1.0 - float(ADREN_GUARD[Main.tier("adrenaline")]) * float(_adren_n)
	if _emplaced():
		amount *= 0.6                      # EMPLACEMENT: planted, 40% off every blow
	if _rav_t > 0.0:
		amount *= 1.0 - RAV_GUARD          # RAVAGING STRIKES III: a melee kill just now
	# PANIC ROOM: charged, a killing blow leaves you at 1 HP, and the shield goes up
	var pr := Main.tier("panicroom")
	var saved := false
	var charged := pr > 0 and _pr_cd <= 0.0
	if charged and not _dying and not Main._godmode and _hp - amount < 1.0:
		amount = maxf(_hp - 1.0, 0.0)
		saved = true
	# (GODMODE, the console's: the blow is felt as any other, and takes nothing)
	if not Main._godmode:
		if not _dying:
			Main.taken(attacker, minf(amount, maxf(_hp, 0.0)))   # (RUN HISTORY: by whoever struck)
		_hp -= amount
	if pr > 0:
		# PANIC ROOM: more than PANIC_DMG within PANIC_WINDOW raises it, if it is charged
		_pr_hits.append([_pr_clock, amount])
		var sum := 0.0
		var keep: Array = []
		for h: Array in _pr_hits:
			if _pr_clock - float(h[0]) <= PANIC_WINDOW:
				keep.append(h)
				sum += float(h[1])
		_pr_hits = keep
		if saved or (sum > PANIC_DMG and charged and _hp > 0.0):
			_panic_up(pr)
	_dmg_t = 0.25
	_hit_kick = 0.07
	# flare a directional indicator at whoever hit us (the attacker is the true
	# source; the impact point is a fallback for sourceless damage)
	_dmg_dir_from(attacker, point)
	if Main.tier("adrenaline") > 0:
		# ADRENALINE: pain is fuel. Every hit adds a stack (up to ten) and starts
		# the clock over (30 s, 45 at II, 90 at III), so the stacks only fall
		# away once you stop being hit.
		_adren_n = mini(_adren_n + 1, ADREN_MAX[Main.tier("adrenaline")])
		_adren_t = ADREN_TIME[Main.tier("adrenaline")]
	_update_hp()
	Sfx.play_2d(self, "hit", -4.0, randf_range(0.9, 1.0))
	if _hp <= 0.0:
		_die()

# A held-weapon move-speed multiplier (the SMG sets it on equip/holster).
# Moving in the sense the LMG cares about: sprinting, sliding, or off the ground.
func is_mobile() -> bool:
	return not is_on_floor() or _sliding or Vector2(velocity.x, velocity.z).length() > MOVE_SPEED * 1.15

# Braced, in the sense the LMG's DUG IN cares about: crouched, on the ground,
# and all but still (a crouch-walk picks the bipod back up).
func is_braced() -> bool:
	return _crouch_t > 0.85 and is_on_floor() and not _sliding and Vector2(velocity.x, velocity.z).length() < 1.0

# EMPLACEMENT (the LMG's second mod): behind a planted bipod, everything lands
# 40% lighter, from whatever side it comes.
func _emplaced() -> bool:
	if not Main._upgrades.get("wu_lmg_emplace", false):
		return false
	return _weapon_idx >= 0 and _weapon_idx < _weapons.size() and _weapons[_weapon_idx].has_method("is_planted") \
			and bool(_weapons[_weapon_idx].is_planted())

func set_weapon_speed(m: float) -> void:
	_weapon_spd = m

# The Bad Man's strikes wrench your view: the camera snaps instantly to a
# point in the world. You will look at him.
func force_look(at: Vector3) -> void:
	if _dying:
		return
	var d := at - _cam.global_position
	if d.length() < 0.05:
		return
	rotation.y = atan2(-d.x, -d.z)
	_cam.rotation.x = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -_pitch_limit, _pitch_limit)

func _die() -> void:
	if _dying:
		return
	_dying = true
	_body.away()
	_hp = 0.0
	Sfx.play_2d(self, "gore", 3.0, randf_range(0.95, 1.05))
	# your gun and ammo vanish
	for w in _weapons:
		if is_instance_valid(w):
			w.set_active(false)
	# drop the combat HUD (hp bar, medkit counter, damage vignette)
	if _player_hud != null:
		_player_hud.visible = false
	# first-person collapse: the view crumples down to the floor and lolls over
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	tw.parallel().tween_property(_cam, "position:y", 0.3, 0.75)
	tw.parallel().tween_property(_cam, "position:z", 0.22, 0.75)
	tw.parallel().tween_property(_cam, "rotation:z", deg_to_rad(82.0), 0.85)
	tw.parallel().tween_property(_cam, "rotation:x", deg_to_rad(-16.0), 0.85)
	# permadeath: hand off to the game manager (records score, fades out, menu)
	get_tree().call_group("game", "on_player_died")
	set_physics_process(false)
	set_process_unhandled_input(false)

func _build_player_hud() -> void:
	var layer := CanvasLayer.new()
	_player_hud = layer
	add_child(layer)
	_dmg_flash = ColorRect.new()
	Build.props(_dmg_flash, {
		color = Color(0.8, 0.0, 0.0, 0.0), mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0,
		anchor_bottom = 1.0,
	})
	layer.add_child(_dmg_flash)
	# danger vignette: red glow that creeps in from the screen edges (low health /
	# hit sting) — reads as urgency without whiting out the centre of the view
	_vignette = TextureRect.new()
	Build.props(_vignette, {
		texture = _make_vignette_tex(), mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0,
		anchor_bottom = 1.0, expand_mode = TextureRect.EXPAND_IGNORE_SIZE,
		stretch_mode = TextureRect.STRETCH_SCALE, modulate = Color(1.0, 1.0, 1.0, 0.0),
	})
	layer.add_child(_vignette)
	# directional damage indicators: red arcs that flare on the side a hit came
	# from, so you can tell where you're being shot from in the round-arena chaos
	_dmg_dir_center = Control.new()
	Build.props(_dmg_dir_center, {
		mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_left = 0.5, anchor_right = 0.5, anchor_top = 0.5,
		anchor_bottom = 0.5,
	})
	layer.add_child(_dmg_dir_center)
	for i in DDIR_COUNT:
		var piv := Node2D.new()
		_dmg_dir_center.add_child(piv)
		var poly := Polygon2D.new()
		poly.polygon = _dmg_arc_points()
		poly.color = Color(0.98, 0.12, 0.08)
		piv.add_child(poly)
		# AEGIS: the same arc in light, a soft glow either side of it (shown
		# instead of the red when a blow glances off)
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		for band in [[46.0, 73.0, 0.0, 0.55], [73.0, 118.0, 0.55, 0.0]]:
			var glow := Polygon2D.new()
			glow.polygon = _dmg_arc_points(band[0], band[1], 0.62)
			var cols := PackedColorArray()
			for k in glow.polygon.size():   # (the outer edge first, then the inner)
				cols.append(Color(1.0, 0.9, 0.58, band[3] if k < glow.polygon.size() / 2 else band[2]))
			Build.props(glow, {vertex_colors = cols, material = add, visible = false})
			piv.add_child(glow)
		var lit := Polygon2D.new()
		Build.props(lit, {
			polygon = _dmg_arc_points(66.0, 80.0, 0.42), color = Color(1.0, 0.97, 0.84), visible = false,
		})
		piv.add_child(lit)
		piv.visible = false
		_ddir_pivots.append(piv)
		_ddir_life.append(0.0)
	# --- vitals, bottom left: the health in figures, and the medkits carried
	#     under them ---
	var vit := Control.new()
	Build.props(vit, {
		mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_top = 1.0, anchor_bottom = 1.0, offset_left = 34.0,
		offset_right = 34.0 + 300.0, offset_top = -126.0, offset_bottom = -26.0,
	})
	layer.add_child(vit)
	_hp_cap = Hud.label("HEALTH", 14, Hud.DIM, Hud.caption(4))
	vit.add_child(_hp_cap)
	_hp_num = Hud.rich(Hud.display(1))
	_hp_num.position = Vector2(-2.0, 10.0)
	_hp_num.size = Vector2(300.0, 72.0)
	vit.add_child(_hp_num)
	_kits_ui = Hud.Kits.new()
	_kits_ui.most = Main.kit_cap()
	_kits_ui.position = Vector2(0.0, 86.0)
	_kits_ui.size = Vector2(160.0, 16.0)
	vit.add_child(_kits_ui)
	_c4_ui = Hud.Charges.new()
	_c4_ui.most = C4.cap()
	_c4_ui.per = C4.PER_AMMO
	_c4_ui.position = Vector2(float(Main.kit_cap()) * 19.0 + 45.0, 86.0)   # (140 with the pouch's five)
	_c4_ui.size = Vector2(260.0, 16.0)
	vit.add_child(_c4_ui)
	# ADRENALINE: the stacks and their countdown, over the health, and the time
	# left as a bar running down under them
	_adren_ui = Hud.label("", 14, Hud.AMBER, Hud.caption(4))
	_adren_ui.position = Vector2(0.0, -30.0)
	_adren_ui.visible = false
	vit.add_child(_adren_ui)
	var track := ColorRect.new()
	Build.props(track, {
		color = Color(Hud.AMBER, 0.16), position = Vector2(0.0, -9.0), size = Vector2(ADREN_BAR, 3.0),
		mouse_filter = Control.MOUSE_FILTER_IGNORE, visible = false,
	})
	vit.add_child(track)
	_adren_bar = ColorRect.new()
	Build.props(_adren_bar, {color = Hud.AMBER, size = Vector2(ADREN_BAR, 3.0), mouse_filter = Control.MOUSE_FILTER_IGNORE})
	track.add_child(_adren_bar)
	# DEATH WISH: the boost it gives at this health, in blood, the same way, with
	# a bar filling toward the most it can give
	_wish_ui = Hud.label("", 14, Color(1.0, 0.45, 0.38), Hud.caption(4))   # (a lighter blood: BLOOD is lost over anything warm)
	_wish_ui.position = Vector2(0.0, -30.0)
	_wish_ui.visible = false
	vit.add_child(_wish_ui)
	var wtrack := ColorRect.new()
	Build.props(wtrack, {
		color = Color(Hud.BLOOD, 0.16), position = Vector2(0.0, -9.0), size = Vector2(ADREN_BAR, 3.0),
		mouse_filter = Control.MOUSE_FILTER_IGNORE, visible = false,
	})
	vit.add_child(wtrack)
	_wish_bar = ColorRect.new()
	Build.props(_wish_bar, {color = Hud.BLOOD, size = Vector2(0.0, 3.0), mouse_filter = Control.MOUSE_FILTER_IGNORE})
	wtrack.add_child(_wish_bar)
	# THE ERILIM's lock on you, under your sights (_update_lock)
	_lock_ui = Hud.label("", 18, LOCK_COL, Hud.caption(6))
	Build.props(_lock_ui, {anchor_left = 0.0, anchor_right = 1.0, anchor_top = 0.6, anchor_bottom = 0.6,
		horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER, visible = false})
	layer.add_child(_lock_ui)
	# DEATH FROM ABOVE: while you are in the air, its number, in a pale sky blue
	_sky_ui = Hud.label("", 14, SKY_COL, Hud.caption(4))
	_sky_ui.position = Vector2(0.0, -30.0)
	_sky_ui.visible = false
	vit.add_child(_sky_ui)
	# ARSENAL OF CAPTIVITY's: RAVAGING STRIKES' guard in bone, ONE DAY ARMY's
	# stacks in brass, PANIC ROOM's shield and recharge in its own green
	_rav_row = _hud_row(vit, Color(0.93, 0.88, 0.78))
	_oda_row = _hud_row(vit, Color(0.9, 0.82, 0.42))
	_pr_row = _hud_row(vit, PANIC_COL)
	# PANIC ROOM's shield up: the edge of your sight glows its colour
	_pr_veil = TextureRect.new()
	Build.props(_pr_veil, {
		texture = _make_vignette_tex(Color(1.0, 1.0, 1.0)), mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0,
		anchor_bottom = 1.0, expand_mode = TextureRect.EXPAND_IGNORE_SIZE,
		stretch_mode = TextureRect.STRETCH_SCALE, self_modulate = PANIC_COL, visible = false,
	})
	layer.add_child(_pr_veil)
	# the perks held, down the right-hand side under the wave and its map
	_perk_list = Hud.label("", 13, Hud.INK, Hud.caption(3))
	_perk_list.anchor_left = 1.0
	_perk_list.anchor_right = 1.0
	_perk_list.offset_top = 100.0
	_perk_list.offset_left = -360.0
	_perk_list.offset_right = -34.0
	_perk_list.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_perk_list.add_theme_constant_override("line_spacing", 3)
	layer.add_child(_perk_list)
	_update_perk_list()
	# TAB's: your guns, stacked up from over the ammunition count
	_guns_ui = VBoxContainer.new()
	Build.props(_guns_ui, {
		mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_left = 1.0, anchor_right = 1.0, anchor_top = 1.0, anchor_bottom = 1.0,
		offset_left = -520.0, offset_right = -34.0, offset_top = -140.0, offset_bottom = -140.0,
		grow_vertical = Control.GROW_DIRECTION_BEGIN, alignment = BoxContainer.ALIGNMENT_END, visible = false,
	})
	_guns_ui.add_theme_constant_override("separation", 7)
	layer.add_child(_guns_ui)
	_update_status()

# A radial red vignette texture: transparent in the middle, opaque at the edges.
func _make_vignette_tex(col := Color(0.92, 0.06, 0.04)) -> ImageTexture:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var c := Vector2(s - 1, s - 1) * 0.5
	var maxd := c.length()
	for y in s:
		for x in s:
			var d := Vector2(x, y).distance_to(c) / maxd
			var a := smoothstep(0.5, 1.0, d)
			img.set_pixel(x, y, Color(col, a))
	return ImageTexture.create_from_image(img)

# A curved arc-band polygon centred on "up" (local -Y); the pivot's rotation
# swings it to the screen bearing of the damage source.
func _dmg_arc_points(ri := 64.0, ro := 82.0, half := 0.36) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var steps := 8
	for i in steps + 1:
		var t := lerpf(-half, half, float(i) / float(steps))
		pts.append(Vector2(sin(t) * ro, -cos(t) * ro))
	for i in steps + 1:
		var t := lerpf(half, -half, float(i) / float(steps))
		pts.append(Vector2(sin(t) * ri, -cos(t) * ri))
	return pts

# At whoever it was (the attacker is the true source; the impact point is a
# fallback for sourceless damage).
func _dmg_dir_from(attacker: Node, point: Vector3, aegis := false) -> void:
	if attacker != null and is_instance_valid(attacker) and attacker is Node3D:
		_dmg_dir_hit((attacker as Node3D).global_position, aegis)
	elif point != Vector3.ZERO:
		_dmg_dir_hit(point, aegis)

# Flare a directional indicator toward a world-space damage source. Bearing is
# measured against the camera facing: 0 = dead ahead (top), +90 = right, 180 = behind.
func _dmg_dir_hit(src: Vector3, aegis := false) -> void:
	if _dmg_dir_center == null or _cam == null:
		return
	var to := src - _cam.global_position
	to.y = 0.0
	if to.length() < 0.5:
		return
	to = to.normalized()
	var fwd := -_cam.global_transform.basis.z
	fwd.y = 0.0
	var right := _cam.global_transform.basis.x
	right.y = 0.0
	if fwd.length() < 0.01 or right.length() < 0.01:
		return
	var phi := atan2(to.dot(right.normalized()), to.dot(fwd.normalized()))
	# reuse an indicator already near this bearing (so repeated fire from one spot
	# just refreshes one arc), otherwise grab the most-faded slot
	var pick := 0
	var faded := -1.0
	for i in _ddir_pivots.size():
		var life_i: float = _ddir_life[i]
		if life_i > 0.05 and absf(wrapf((_ddir_pivots[i] as Node2D).rotation - phi, -PI, PI)) < 0.3:
			pick = i
			break
		var f := 1.0 - life_i
		if f > faded:
			faded = f
			pick = i
	var piv := _ddir_pivots[pick] as Node2D
	piv.rotation = phi
	piv.visible = true
	for k in piv.get_child_count():
		(piv.get_child(k) as CanvasItem).visible = (k > 0) == aegis   # the red arc, or the light
	piv.scale = Vector2.ONE
	if aegis:
		piv.scale = Vector2.ONE * 1.3
		piv.create_tween().tween_property(piv, "scale", Vector2.ONE, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_ddir_life[pick] = 1.0

func _update_hp() -> void:
	if _hp_num == null:
		return
	# off-white while you're standing, blood red once it is getting serious
	var hurt := _hp / _hp_max < 0.35
	_hp_num.text = "[color=#%s][font_size=58]%d[/font_size][/color][color=#%s][font_size=22]   / %d[/font_size][/color]" % [
		(Hud.BLOOD if hurt else Hud.INK).to_html(false), int(ceil(_hp)), Hud.DIM.to_html(false), int(round(_hp_max))]

func _unhandled_input(event: InputEvent) -> void:
	if puppet:
		if puppet_pause and event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			get_tree().call_group("game", "open_pause")
			return
		# not yours: anything pressed, or the mouse moved, says so, and does nothing
		if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo():
			get_tree().call_group("ending", "refused")
		elif event is InputEventMouseMotion:
			_refuse_motion += (event as InputEventMouseMotion).relative.length()
			if _refuse_motion > 60.0:
				_refuse_motion = 0.0
				get_tree().call_group("ending", "refused")
		get_viewport().set_input_as_handled()
		return
	# double-tap K within a second: end the run on your own terms
	if event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_K:
		var now := Time.get_ticks_msec()
		if now - _k_tap_ms <= 1000 and not _dying:
			Main.RunStats.cause("YOUR OWN HAND")   # (RUN HISTORY: what ended it)
			_hp = 0.0
			_update_hp()
			_die()
		_k_tap_ms = now
	if event is InputEventMouseMotion and Main._mouse == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		var sens := LOOK_SENS * lerpf(1.0, ADS_SENS_MULT, _aim_amt)
		rotate_y(-mm.relative.x * sens)
		_cam.rotation.x = clampf(_cam.rotation.x - mm.relative.y * sens, -_pitch_limit, _pitch_limit)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and Main._mouse != Input.MOUSE_MODE_CAPTURED:
			Main.hold_mouse(Input.MOUSE_MODE_CAPTURED)
	elif event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		get_tree().call_group("game", "open_pause")   # (main.gd: everything stops; RESUME or MAIN MENU)

func _physics_process(delta: float) -> void:
	if puppet:
		_inject_stop()
		_puppet_tick(delta)
		return
	delta *= Main.mine                 # (REMEMBRANCE: the world slowed, and not you)
	if Input.is_action_just_pressed("weapon_pistol"):
		_set_weapon_key("pistol")
	if Input.is_action_just_pressed("weapon_smg"):
		_set_weapon_key("smg")
	if Input.is_action_just_pressed("weapon_rifle"):
		_set_weapon_key("rifle")
	if Input.is_action_just_pressed("weapon_shotgun"):
		_set_weapon_key("shotgun")
	if Input.is_action_just_pressed("weapon_grenade"):
		_set_weapon_key("launcher")
	if Input.is_action_just_pressed("weapon_lmg"):
		_set_weapon_key("lmg")
	if Input.is_action_just_pressed("weapon_atrifle"):
		_set_weapon_key("atrifle")
	_melee_update(delta)
	if Input.is_action_just_pressed("weapon_swap") and _weapons.size() > 1:
		_set_weapon((_weapon_idx + 1) % _weapons.size())
	_c4_update(delta)
	_c4_anim_update(delta)
	_lift_tick(delta)
	_inject_update(delta)
	if Input.is_action_just_pressed("torch"):
		_torch_toggle()
	_torch_tick(delta)
	var want_crouch := Input.is_action_pressed("crouch") and not Main._noclip   # (flying, CROUCH is down)
	_crouch_t = move_toward(_crouch_t, 1.0 if want_crouch else 0.0, CROUCH_LERP * delta)
	var h := lerpf(STAND_HEIGHT, CROUCH_HEIGHT, _crouch_t)
	_capsule.height = h
	_shape.position.y = h * 0.5
	_cam.position.y = lerpf(STAND_EYE, CROUCH_EYE, _crouch_t)
	_aim_amt = lerpf(_aim_amt, 1.0 if Input.is_action_pressed("aim") and not hands_full() else 0.0, 1.0 - exp(-14.0 * delta))

	var input_dir := Input.get_vector("move_left", "move_right", "move_fwd", "move_back")
	var wish := transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
	wish.y = 0.0
	if wish.length() > 1.0:
		wish = wish.normalized()
	var moving := input_dir.length() > 0.01
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else MOVE_SPEED
	_wade_tick(delta)
	speed *= lerpf(1.0, WADE_SPRINT if Input.is_action_pressed("sprint") else WADE_WALK, _wade)
	speed *= _spd_mult
	if Creep.player_on:
		speed *= 1.0 - Creep.SLOW   # wading in the Host's creep
	speed *= _weapon_spd   # the SMG while equipped
	# (held in orbit: the stacks wait out the pod and the shop, and carry on
	# from map to map, so only a fight spends them)
	if Main._level != Main.MAP_SHOP:
		_adren_t = maxf(0.0, _adren_t - delta)
	if _adren_t <= 0.0:
		_adren_n = 0
	Main._saved_adren = Vector2(_adren_n, _adren_t)
	# ADRENALINE: the guns read this as fire rate and reload speed
	Main._rush = 1.0 + float(ADREN_RUSH[Main.tier("adrenaline")]) * float(_adren_n)
	_update_adren()
	_update_wish()
	_update_sky()
	_update_lock(delta)
	_tick_perks(delta)
	if held_by != null:
		if is_instance_valid(held_by) and not _dying and not Main._noclip:
			_held_tick(delta)
			return
		held_by = null
	if Main._noclip:
		_fly(delta)
		_after_move(delta, false)
		return
	var sky_hook := Main.tier("triplejump")
	var jump_v := JUMP_VEL * (sqrt(1.3) if sky_hook >= 2 else 1.0)   # SKYHOOK II: 30% higher
	jump_v *= lerpf(1.0, WADE_JUMP, _wade)
	speed *= lerpf(1.0, CROUCH_SPEED_MULT, _crouch_t)

	if Input.is_action_just_pressed("jump"):
		_jump_buf = JUMP_BUFFER
	_jump_buf = maxf(0.0, _jump_buf - delta)
	_coyote = maxf(0.0, _coyote - delta)

	var grounded := is_on_floor()
	_blast_t = maxf(0.0, _blast_t - delta)
	if _blast_t > BLAST_HOLD - 0.12:
		grounded = false                  # (the frame a blast throws you, you have left the ground)
	if _jump_buf > 0.0:
		if grounded or _coyote > 0.0:
			velocity.y = maxf(velocity.y, jump_v) if _blast_t > 0.0 else jump_v
			_coyote = 0.0
			_jump_buf = 0.0
			_jumps_left = _max_jumps - 1
			_air_refills = 0
		elif _jumps_left > 0:
			velocity.y = jump_v * AIR_JUMP_MULT
			_jumps_left -= 1
			_jump_buf = 0.0

	# variable jump height: releasing jump early cuts the rise for a short hop
	if Input.is_action_just_released("jump") and velocity.y > 0.0 and _blast_t <= 0.0:
		velocity.y *= JUMP_CUT

	# crouch-slide: from a sprint, tapping crouch drops you into a fast low glide
	if Input.is_action_just_pressed("crouch") and grounded and not _sliding and _wade_in < 0.3:
		var hs0 := Vector2(velocity.x, velocity.z).length()
		if Input.is_action_pressed("sprint") and hs0 > MOVE_SPEED * 0.9:
			_sliding = true
			var flat := Vector3(velocity.x, 0.0, velocity.z).normalized()
			velocity.x = flat.x * hs0 * SLIDE_BOOST
			velocity.z = flat.z * hs0 * SLIDE_BOOST
			add_shake(0.045)
			Sfx.play_2d(self, "step", -5.0, 0.65)
	if _sliding and (not want_crouch or not grounded or _wade_in > 0.5 or Vector2(velocity.x, velocity.z).length() < SLIDE_MIN):
		_sliding = false

	if _sliding:
		var sd := 1.0 - exp(-SLIDE_FRICTION * delta)   # committed glide: friction only, no steering
		velocity.x = lerpf(velocity.x, 0.0, sd)
		velocity.z = lerpf(velocity.z, 0.0, sd)
	else:
		var air := AIR_ACCEL * (2.0 if sky_hook >= 2 else 1.0)   # SKYHOOK II: twice the steering in the air
		var accel := GROUND_ACCEL if grounded else (air if moving else 0.0)
		if _blast_t > 0.0 and not grounded:
			accel = 0.0                   # (a blast's flight: yours again after BLAST_HOLD)
		if _wade_in > 0.0:                # (the water has you, moving or not, on the bottom or off it, and the harder the faster you go)
			accel = lerpf(accel, WADE_ACCEL + 0.6 * maxf(0.0, Vector2(velocity.x, velocity.z).length() - speed), _wade_in)
		if accel > 0.0:
			var a := 1.0 - exp(-accel * delta)
			velocity.x = lerpf(velocity.x, wish.x * speed, a)
			velocity.z = lerpf(velocity.z, wish.z * speed, a)
	_lunge_tick(delta)
	# DEATH FROM ABOVE II: on the way down you fall 30% slower (the rise is untouched)
	var slow_fall := 0.7 if Main.tier("skyfall") >= 2 and velocity.y < 0.0 else 1.0
	velocity.y -= GRAVITY * delta * slow_fall * lerpf(1.0, WADE_WEIGHT, _float)
	if velocity.y < -MAX_FALL * slow_fall:
		velocity.y = -MAX_FALL * slow_fall
	if _float > 0.0 and velocity.y < -WADE_SINK:
		velocity.y = lerpf(velocity.y, -WADE_SINK, 1.0 - exp((1.8 * velocity.y - 4.0) * _float * delta))

	var fall_v := velocity.y
	# THE STORM: out in a downpour or a typhoon the wind leans on you (a wall
	# at your back against it shelters you: weather.gd)
	var wind := (Main._wind_push * lerpf(1.0, 0.3, _wade_in) + Main._surge_push) / Main.mine     # (and THE RAIN's flood, while you stand in it: rain_flood.gd)
	velocity.x += wind.x
	velocity.z += wind.z
	var now_floor := _move_and_step(delta)
	velocity.x -= wind.x
	velocity.z -= wind.z
	_air_t = 0.0 if now_floor or _wade_in > 0.5 else _air_t + delta     # (floating is not flying)
	if now_floor and not _was_on_floor:
		_jumps_left = _max_jumps
		_air_refills = 0
		_land_t = LAND_TIME * clampf(-fall_v / 22.0, 0.25, 1.0)   # bigger dip on harder landings
		if fall_v < -5.0:                                        # (not a stair stepped down)
			var hard := clampf((-fall_v - 5.0) / 17.0, 0.0, 1.0)
			if not mute_steps:
				Sfx.play_2d(self, "env_land_" + _surface(), lerpf(-11.0, -1.0, hard), randf_range(1.02, 1.08) - 0.12 * hard)
	elif _was_on_floor and not now_floor:
		_coyote = COYOTE_TIME
	_was_on_floor = now_floor
	_after_move(delta, now_floor, moving)

# WADING (2026-12-25, asked for, of the Slums' typhoon: "have it slow you down a
# lot and make your movements floaty. you should not want to be here bc it
# hobbles your movement"). Where a flood is deep (Main.wade_depth) your legs are
# slow in it, and slow to start, turn and stop; it carries most of your weight,
# so a jump is a push off the bottom that hangs and sinks back; you can't slide,
# a charge or a blast takes you less far, and being off the bottom is not being
# in the air. It takes no health and sends you nowhere.
const WADE_FROM := 0.35        # to here it only wets your feet...
const WADE_FULL := 1.1         # ...and from here it has all of you
const WADE_WALK := 0.36        # of your walk (3.6 m/s)
const WADE_SPRINT := 0.26      # and of your sprint (4.7)
const WADE_ACCEL := 2.6        # GROUND_ACCEL's place in it (19)
const WADE_WEIGHT := 0.07      # what you weigh in it, of GRAVITY
const WADE_SINK := 1.1         # and the quickest you go down
const WADE_JUMP := 0.32        # of a jump's speed
const WADE_THROW := 0.65       # of what a blast or a blow throws you by
var _wade_in := 0.0            # how much of you it has, 0 to 1
var _wade := 0.0               # the same, but it runs off you for a moment as you come up out of it (your speed and your jumps: a stroke at the top of one is no jump from dry land)
var _float := 0.0              # how much of your weight it carries
var _swell_t := 0.0
var _under := 0.0              # how deep your feet were a tick ago

func _wade_tick(delta: float) -> void:
	var deep := Main.wade_depth(global_position)
	if deep <= 0.0 and _wade <= 0.0 and _under <= 0.0:
		return
	_wade_in = smoothstep(WADE_FROM, WADE_FULL, deep)
	_wade = _wade_in if is_on_floor() else maxf(_wade_in, _wade - 0.7 * delta)
	_float = smoothstep(0.0, 0.7, deep)
	# in with a splash, as hard as you were going
	var v := maxf(-velocity.y, 0.6 * Vector2(velocity.x, velocity.z).length() - 2.0)
	if deep > 0.25 and _under <= 0.25 and v > 2.5:
		var hard := clampf(v / 16.0, 0.0, 1.0)
		var scene := get_tree().current_scene
		Fx.impact(scene, _surface_at(), Vector3.UP, Color.WHITE, 1.2 + 2.4 * hard, false, false, "water")
		Fx.ring(scene, _surface_at(), Vector3.UP, 2.0 + 3.0 * hard, 1.3, 0.2)
		if not mute_steps:
			Sfx.play_2d(self, "env_land_water", lerpf(-9.0, 1.0, hard), randf_range(0.74, 0.82) - 0.1 * hard)
	_under = deep

# Over your feet, where the water ends.
func _surface_at() -> Vector3:
	return Vector3(global_position.x, Main._flood_y, global_position.z)

# NOCLIP (the debug console): no weight and nothing solid. You fly where you
# look (WASD on the view, JUMP up, CROUCH down, SPRINT three times as fast),
# straight through the walls; the map's kill floors let you be.
const NOCLIP_SPEED := 9.0

func _fly(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_fwd", "move_back")
	var dir := _cam.global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
	if Input.is_action_pressed("jump"):
		dir += Vector3.UP
	if Input.is_action_pressed("crouch"):
		dir += Vector3.DOWN
	if dir.length() > 1.0:
		dir = dir.normalized()
	var spd := NOCLIP_SPEED * (3.0 if Input.is_action_pressed("sprint") else 1.0)
	velocity = velocity.lerp(dir * spd, 1.0 - exp(-10.0 * delta))
	global_position += velocity * delta
	_jumps_left = _max_jumps
	_was_on_floor = false
	_air_t = 0.0

# After the move: the view's feel, the hit flash, the vignette,
# the damage arcs.
func _after_move(delta: float, now_floor: bool, moving := false) -> void:
	_update_view_feel(delta, now_floor, moving)

	# brief red hit flash (full-screen sting on the moment of impact)
	var flash_a := 0.0
	if _dmg_t > 0.0:
		_dmg_t -= delta
		flash_a = clampf(_dmg_t / 0.25, 0.0, 1.0) * 0.34
	if _dmg_flash != null:
		_dmg_flash.color = Color(0.85, 0.0, 0.0, flash_a)
	# low-health danger vignette (edge glow, pulsing) — uses the run's real max HP
	var low := clampf(1.0 - _hp / (_hp_max * 0.4), 0.0, 1.0)
	var t := float(Time.get_ticks_msec()) * 0.001
	var pulse := (0.5 + 0.5 * sin(t * 6.0)) * 0.62 * low
	if _vignette != null:
		_vignette.modulate.a = maxf(pulse, flash_a * 0.9)
	# fade the directional damage arcs
	for i in _ddir_pivots.size():
		if _ddir_life[i] > 0.0:
			_ddir_life[i] = maxf(0.0, _ddir_life[i] - delta / DDIR_DUR)
			var piv := _ddir_pivots[i] as Node2D
			if _ddir_life[i] <= 0.0:
				piv.visible = false
			else:
				piv.modulate.a = clampf(_ddir_life[i] * 1.4, 0.0, 1.0)

# Walking up steps. move_and_slide climbs anything it can stand on by itself
# (slopes up to the floor angle); what it can't is a ledge: a riser, a kerb, a
# low block. Blocked by something steep, we look a step's height up and far
# enough across for the whole foot to be over the tread, and drop onto it: if
# that's floor, the body is lifted to the tread's height and moved on by only
# this frame's motion, then held at that height a moment (no gravity) while it
# carries on over the edge. So a flight is climbed at exactly walking pace (the
# old assist added a fixed shove forward at every step, and fired on any
# upslope at all, which is what made stairs and smooth ground surge), and the
# rounded foot never catches on a tread's edge. The lift itself is hidden by
# holding the camera back and gliding it up (_step_smooth).
func _move_and_step(delta: float) -> bool:
	_step_hold = maxf(0.0, _step_hold - delta)
	if _step_hold > 0.0:
		velocity.y = maxf(velocity.y, 0.0)
	var motion := Vector3(velocity.x, 0.0, velocity.z) * delta
	var was_floor := is_on_floor() or _step_hold > 0.0
	var ledge := _ledge_ahead(motion) if was_floor and motion.length() > 0.002 else 0
	if ledge > 0:
		var up := Vector3.UP * STEP_HEIGHT
		if not test_move(global_transform, up):
			var raised := global_transform.translated(up)
			var reach := motion.normalized() * maxf(motion.length(), RADIUS + 0.06)
			if not test_move(raised, reach):
				var params := PhysicsTestMotionParameters3D.new()
				params.from = raised.translated(reach)
				params.motion = Vector3.DOWN * (STEP_HEIGHT + 0.05)
				var res := PhysicsTestMotionResult3D.new()
				if PhysicsServer3D.body_test_motion(get_rid(), params, res) and res.get_collision_normal().y >= 0.7:
					var rise := STEP_HEIGHT + res.get_travel().y
					if rise > 0.02 and (ledge == 1 or (rise < 0.2 and res.get_collision_normal().y > 0.95)):
						global_position += Vector3(motion.x, rise, motion.z)
						velocity.y = 0.0
						_step_hold = STEP_HOLD
						_step_smooth = minf(_step_smooth + rise, STEP_HEIGHT * 1.6)
						return true
	velocity *= Main.mine               # (the slide goes by the world's clock)
	move_and_slide()
	velocity /= Main.mine
	if is_on_floor():
		return true
	if was_floor and velocity.y <= 0.0:
		return _settle_down(motion)
	return false

# Walking off a step. The floor snap won't take it: as the rounded foot rolls
# over a tread's edge, all that's under it is the edge, a steep contact, so the
# body would drop off every tread with a jolt and a landing dip. Instead: if a
# tread lies within a step's depth under the body, it's set down on it (the
# camera easing the drop); if all that's under the foot so far is the edge, and
# there's a tread beyond it, the body is held at this height a moment (no
# gravity) while it clears the edge. A real drop, deeper than a step, falls.
func _settle_down(motion: Vector3) -> bool:
	var params := PhysicsTestMotionParameters3D.new()
	params.from = global_transform
	params.motion = Vector3.DOWN * (STEP_HEIGHT + 0.05)
	var res := PhysicsTestMotionResult3D.new()
	if not PhysicsServer3D.body_test_motion(get_rid(), params, res):
		return false
	if res.get_collision_normal().y >= 0.7:
		var drop := res.get_travel()
		global_position += drop
		velocity.y = 0.0
		_step_hold = 0.0
		_step_smooth = maxf(_step_smooth + drop.y, -STEP_HEIGHT * 1.6)
		return true
	var dir := motion.normalized() if motion.length() > 0.001 else -global_transform.basis.z
	params.from = global_transform.translated(dir * (RADIUS + 0.05))
	if PhysicsServer3D.body_test_motion(get_rid(), params, res) and res.get_collision_normal().y >= 0.7:
		velocity.y = 0.0
		_step_hold = STEP_HOLD
		return true
	return false

# Is this frame's move blocked by something steep (a riser, a kerb, a wall)?
# Tested from a few centimetres up, so the floor underfoot doesn't count; every
# contact is looked at, so a riser behind a scrape of floor still does.
# 0 nothing, 1 a riser, 2 perhaps a low one: met those centimetres up, the edge
# of a thing 12 to 17 cm high leans no more than a slope you can walk, though
# from the floor it stops you dead (a door lying flat did, 2026-12-30). That one
# is stepped onto only if what is on top of it is level.
func _ledge_ahead(motion: Vector3) -> int:
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform.translated(Vector3.UP * 0.05), motion, hit, 0.001, false, 4):
		return 0
	var got := 0
	for c in hit.get_collision_count():
		var lean := hit.get_normal(c).y
		if lean < 0.7:
			return 1
		if lean < 0.7 + 0.05 / RADIUS + 0.02:
			got = 2
	return got

# Your footfall: one of four takes of a boot coming down (never the same one
# twice running), harder the faster you go and soft crouched; in the Host's
# creep it is wet.
func _surface() -> String:
	if Creep.player_on or Main.wet_at(global_position):
		return "water"
	return Surfaces.underfoot(self)

var _last_step := -1
const SHUFFLE_DB := -10.0      # a boot moved only because you looked round (2026-12-26, asked for: they were as loud as a slow step)
func _footstep(hspeed: float, shuffled := false) -> void:
	if mute_steps:
		return
	var k := clampf((hspeed - 2.0) / (SPRINT_SPEED - 2.0), 0.0, 1.0)
	var vol := lerpf(-12.0, -5.0, k) - 7.0 * clampf(_crouch_t, 0.0, 1.0)
	var kind := _surface()
	if kind == "water":
		vol -= 1.0
	if shuffled:
		vol += SHUFFLE_DB
	var v := randi() % 3
	if v >= _last_step:
		v += 1                                  # (skips the last one)
	_last_step = v
	Sfx.play_2d(self, "env_step_%s_%d" % [kind, v], vol + 4.0 * _wade_in, randf_range(0.93, 1.05) + 0.05 * k - 0.24 * _wade_in)
	if _wade_in > 0.2:
		Fx.ring(get_tree().current_scene, _surface_at(), Vector3.UP, randf_range(1.5, 2.1), 1.1, 0.45)

func _update_view_feel(delta: float, grounded: bool, moving := true) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var stepping := grounded and hspeed>0.6 and not _sliding
	_bob_t = _body.advance(delta, self, grounded and not _sliding, moving, _crouch_t)
	if _body.strike_speed>0.0:
		_footstep(_body.strike_speed, _body.shuffled)
	# The foot takes weight just after contact. A brief dip and a longer
	# rebound, with slight left/right variation. Leave pitch and yaw alone.
	var pace := minf(hspeed/SPRINT_SPEED,1.0) if stepping else 0.0
	_stride_weight = lerpf(_stride_weight,pace,1.0-exp(-16.0*delta))
	var amp := _stride_weight*BOB_AMP*lerpf(1.0,0.18,_aim_amt)
	var bob_x := cos(_bob_t-0.52)*amp*0.72
	var impact := cos(_bob_t*2.0-0.94)+0.21*cos(_bob_t*4.0-1.38)
	var bob_y := -amp*0.63*impact*(1.0+0.059*cos(_bob_t))
	var roll := amp*0.139*sin(_bob_t-0.75)*(1.0-_aim_amt)
	if _wade_in > 0.0:
		# the swell of it lifts you and tips you a little, more off your feet
		_swell_t += delta
		var lift := _wade_in * (1.0 if grounded else 1.8)
		bob_y += (sin(_swell_t * 1.9) + 0.4 * sin(_swell_t * 3.1 + 1.0)) * 0.016 * lift
		roll += sin(_swell_t * 1.27 + 0.6) * 0.012 * lift * (1.0 - _aim_amt)
	_land_t = maxf(0.0, _land_t - delta)
	var dip := -sin((_land_t / LAND_TIME) * PI) * LAND_DIP if _land_t > 0.0 else 0.0
	_hit_kick = move_toward(_hit_kick, 0.0, delta * 0.45)
	_shake = move_toward(_shake, 0.0, delta * 0.7)
	_recoil_settle(delta)
	_step_smooth = lerpf(_step_smooth, 0.0, 1.0 - exp(-16.0 * delta))   # glide the step out
	var eye_y := lerpf(STAND_EYE, CROUCH_EYE, _crouch_t)
	_cam.position.x = bob_x + randf_range(-_shake, _shake)
	_cam.position.y = eye_y + bob_y + dip - _hit_kick - _step_smooth + randf_range(-_shake, _shake)
	_cam.rotation.z = _rc_roll + puppet_roll + roll
	if not _dying and not Main._noclip and _cam.current:
		_body.pose(delta, self, grounded, dip, _bob_t, _crouch_t, _sliding, _step_smooth,
			_cam.rotation.x < -0.08 and (_cam.cull_mask & VIEW_LAYER) != 0)
	else:
		_body.away()

# ---- the ending (ending.gd, 2026-11-17) and the void after it ----
# Daybreak walked by the game, not by you: whatever you press only brings up,
# in the corner, "your body is no longer yours." (ending.gd refused). The game
# sets the walk (`puppet_go`) and turns your head (look_toward).
var puppet := false
var puppet_go := Vector3.ZERO        # the walk it has you on: a level velocity
var puppet_roll := 0.0               # the head tipped over for you (the ending)
var unarmed := false                 # (nothing in your hands, and nothing can be drawn: disarm)
var puppet_pause := false            # (Egret's scene: ESC still brings up the pause menu; the ending eats it)
var mute_steps := false              # (the void: there is nothing to walk on)
var _refuse_motion := 0.0

func _puppet_tick(delta: float) -> void:
	var a := 1.0 - exp(-8.0 * delta)
	velocity.x = lerpf(velocity.x, puppet_go.x, a)
	velocity.z = lerpf(velocity.z, puppet_go.z, a)
	velocity.y -= GRAVITY * delta
	_lift_tick(delta)
	var now_floor := _move_and_step(delta)
	_was_on_floor = now_floor
	_update_view_feel(delta, now_floor, not puppet_go.is_zero_approx())

# Your head turned for you: toward `at`, eased at `rate`.
func look_toward(at: Vector3, rate: float, delta: float) -> void:
	var d := at - _cam.global_position
	if d.length() < 0.05:
		return
	var a := 1.0 - exp(-rate * delta)
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), a)
	_cam.rotation.x = lerpf(_cam.rotation.x, clampf(atan2(d.y, Vector2(d.x, d.z).length()), -_pitch_limit, _pitch_limit), a)

# Nothing in your hands: every gun put away with its HUD, and the player's HUD
# with them, and none of them can be drawn again.
func disarm() -> void:
	unarmed = true
	_inject_stop()
	for w in _weapons:
		if is_instance_valid(w):
			w.set_active(false)
	if _player_hud != null:
		_player_hud.visible = false
	_hand.position = Vector3.ZERO
	_hand.rotation = Vector3.ZERO
	_lift_k = 0.0
	_lift.transform = Transform3D.IDENTITY

# The gun back in your hands and the HUD with it (Egret's scene gives you
# back to yourself: egretend.gd).
func rearm() -> void:
	unarmed = false
	for i in _weapons.size():
		if is_instance_valid(_weapons[i]):
			_weapons[i].set_active(i == _weapon_idx)
	if _player_hud != null:
		_player_hud.visible = true

# ---- what you hold, and a wall (2026-12-23, asked for: "lets not have gun
# models wallclip when you get near a wall. instead, have daybreak lift the gun
# up, and have the model fully visible regardless") ----
# Two things. What you hold is never drawn into anything: each frame a small ball
# is swept from the eye along it and round it (HELD_FEEL), and if that meets
# something, everything under `_view` is drawn that much smaller and that much
# nearer the eye (_held_k), the near plane drawn in with it. On the screen it is
# the same picture to the pixel; in the world it stops short of the wall. What
# leaves the gun (brass, a tracer, a grenade, a charge) comes out where it would
# have at its true size: held_out, held_basis.
# And facing a wall nearer than the gun is long, he brings it up out of the way,
# muzzle high (_lift_tick). Firing, aiming, reloading, a blow or a throw brings
# it straight back down, and nothing you do waits for it. Only walls do it: not a
# floor, and not a man.
const HELD_REACH := {"pistol": 0.8, "smg": 1.0, "rifle": 1.28, "shotgun": 1.2, "lmg": 1.22, "launcher": 0.95, "atrifle": 1.8}   # from the eye to the muzzle
const HELD_FEEL: Array[Vector3] = [Vector3(0.0, 0.0, -1.0), Vector3(0.27, -0.2, -0.94), Vector3(0.05, -0.6, -0.8),
	Vector3(0.28, 0.42, -0.86), Vector3(0.8, -0.35, -0.5), Vector3(-0.55, -0.35, -0.75)]
const HELD_BALL := 0.13
const HELD_LEAST := 0.05          # (as near the eye as it is ever drawn: this share of its true distance)
const CAM_NEAR := 0.05
const LIFT_ABOUT := Vector3(0.26, -0.21, -0.44)   # the firing hand: he turns it up about this...
const LIFT_SHORT := Vector3(-0.03, -0.09, 0.0)     # ...brings a short gun (the pistol) to here, and a long
const LIFT_LONG := Vector3(-0.01, -0.24, -0.16)   # one lower and further off, so all of it is in sight...
const LIFT_R := Vector3(0.8, 0.29, 0.21)          # ...muzzle up, over a little to the middle
const LIFT_REST := 0.6            # this long after a shot, a reload or a blow before it goes up again
var _lift: Node3D
var _lift_k := 0.0
var _lift_wait := 0.0
var _held_k := 1.0
var _held_ball: PhysicsShapeQueryParameters3D

func _process(_delta: float) -> void:
	_held_clear()
	_update_status()

func _held_reach() -> float:
	return float(HELD_REACH.get(_weapon_keys[_weapon_idx], 1.3)) if _weapon_idx < _weapon_keys.size() else 1.0

func _held_clear() -> void:
	var k := 1.0
	if not unarmed:                    # (the ending's arm is aimed at a place in the world: it keeps its size)
		if _held_ball == null:
			var ball := SphereShape3D.new()
			ball.radius = HELD_BALL
			_held_ball = PhysicsShapeQueryParameters3D.new()
			Build.props(_held_ball, {shape = ball, collision_mask = 1 | 1 << 9, exclude = [get_rid()] as Array[RID]})
		var space := get_world_3d().direct_space_state
		var reach := _held_reach()
		var eye := _cam.global_transform.orthonormalized()
		_held_ball.transform = Transform3D(Basis.IDENTITY, eye.origin)
		for d in HELD_FEEL:
			_held_ball.motion = eye.basis * d.normalized() * reach
			k = minf(k, space.cast_motion(_held_ball)[0])
		k = 1.0 if k >= 1.0 else maxf(k * 0.85, HELD_LEAST)
		# Looking down, the knees can come closer than the muzzle, especially
		# in a crouch, and looking straight down so does his belly. Keep the
		# same projected size and true muzzle position.
		if _body.seen:
			var room := lerpf(lerpf(0.65, 0.36, smoothstep(0.95, 1.3, -_cam.rotation.x)), 0.21, _crouch_t)
			var down := smoothstep(0.25,0.83,-_cam.rotation.x)
			k = minf(k,lerpf(1.0,room/reach,down))
	if k == _held_k:
		return
	_held_k = k
	_view.scale = Vector3(VIEW_SQUASH, VIEW_SQUASH, 1.0) * k
	_cam.near = CAM_NEAR * k

# Where something leaving what you hold at `p`, as it is drawn, comes out into the
# world: where it would be at its true size, or as far that way from the eye as
# is clear. (On the screen, the same point.)
func held_out(p: Vector3) -> Vector3:
	var eye := _cam.global_position
	var to := eye + (p - eye) / _held_k
	var q := PhysicsRayQueryParameters3D.create(eye, to + (to - eye).normalized() * 0.08, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return to if hit.is_empty() else eye.lerp(hit.position, 0.85)

# The frame of something you hold, at its true size.
func held_basis(n: Node3D) -> Basis:
	return n.global_basis.scaled(Vector3.ONE / _held_k)

func _lift_tick(delta: float) -> void:
	var gun: Node3D = _weapons[_weapon_idx] if _weapon_idx < _weapons.size() else null
	var want := 0.0
	_lift_wait = maxf(0.0, _lift_wait - delta)
	if gun != null and not puppet and not unarmed and not _dying:
		var firing := Input.is_action_pressed("fire") or Input.is_action_pressed("altfire")
		if firing or Input.is_action_pressed("aim") or bool(gun.get("_reloading")) or float(gun.get("_rack_t") if gun.get("_rack_t") != null else -1.0) >= 0.0 or _melee_t >= 0.0 or _c4_anim >= 0.0 or hands_full() \
				or float(gun.get("_since_shot")) < LIFT_REST:
			_lift_wait = maxf(_lift_wait, 0.25)
			if firing:
				_lift_k *= 0.15             # (it is level again for the shot)
		elif _lift_wait <= 0.0:
			want = _wall_ahead(_held_reach())
	_lift_k = lerpf(_lift_k, want, 1.0 - exp(-(9.0 if want > _lift_k else 17.0) * delta))
	if _lift_k < 0.001 and want == 0.0:
		_lift_k = 0.0
	var k := _lift_k
	var r := LIFT_R * k
	if gun != null and gun.get("_dual") == true:
		r = Vector3(r.x, 0.0, 0.0)          # (AKIMBO: straight up, the pair of them)
	var b := Basis.from_euler(r)
	var reach := _held_reach()
	var at := LIFT_SHORT.lerp(LIFT_LONG, clampf((reach - 0.8) / 0.42, 0.0, 1.0)) + Vector3.DOWN * 0.13 * maxf(reach - 1.3, 0.0)
	_lift.transform = Transform3D(b, LIFT_ABOUT - b * LIFT_ABOUT + at * k)

# How far to lift it, 0 to 1, for the wall you face: from just past the end of
# the gun to well inside it.
func _wall_ahead(reach: float) -> float:
	var eye := _cam.global_position
	var q := PhysicsRayQueryParameters3D.create(eye, eye - _cam.global_basis.z * (reach + 0.2), 1, [get_rid()])
	var hit := Main.seen_ray(get_world_3d().direct_space_state, q)   # (never for a wall that isn't there to be seen)
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.64 or hit.collider is CharacterBody3D or hit.collider is RigidBody3D:
		return 0.0
	return 1.0 - smoothstep(reach * 0.68, reach + 0.15, eye.distance_to(hit.position))

# ---- the flashlight (2026-12-07, asked for: "can we get daybreak a damned
# flashlight? i love the darkness but some of these maps are basically
# impossible to traverse beyond a point, and i want him to have an option to see
# somewhat at least"). T switches it (action "torch"), and it stays as you left
# it from map to map (Main._torch_lit). A spot just right of and under the eye,
# along where you look, throwing shadows so it reads as a light carried into a
# room; what you hold (everything under the camera, on VIEW_LAYER) is neither
# lit by it (beside it, it washed out) nor throws a shadow from it (your gun.s
# shadow would lie across all you look at).
# (2026-12-09, asked for: "MUCH more powerful and go MUCH farther"; it was 34 m,
# 25 degrees, 2.2 and a falloff of 0.4: 0.9 at 9 m, 0.6 at 25)
const TORCH_RANGE := 90.0
const TORCH_ANGLE := 19.0                    # (half the cone, degrees: 28 until 2026-12-17, asked for, when it lit the whole screen)
const TORCH_ENERGY := 4.5
const TORCH_COL := Color(0.93, 0.96, 1.0)
const TORCH_EDGE := 0.6                     # how its light gives out toward the cone's edge (spot_angle_attenuation: under 1 it fades from the middle out, a beam; 0.9 until 2026-12-17)
const TORCH_FALL := 0.2                     # its falloff with distance, 1/d^0.2: 4.5 a metre off, 2.9 at 9 m, 2.4 at 25, 2.0 at 60 (inverse square, 2.0, lit a wall a metre off white and nothing at 15 m)
const TORCH_AT := Vector3(0.2, -0.16, 0.0)   # from the eye
const VIEW_LAYER := 1 << 17                  # render layer 18: what you hold
var _torch: SpotLight3D = null

func _build_torch() -> void:
	_torch = SpotLight3D.new()
	Build.props(_torch, {position = TORCH_AT, spot_range = TORCH_RANGE, spot_angle = TORCH_ANGLE, spot_angle_attenuation = TORCH_EDGE, spot_attenuation = TORCH_FALL,
		light_energy = TORCH_ENERGY, light_color = TORCH_COL, light_specular = 0.35, shadow_enabled = true, shadow_blur = 1.5,
		shadow_caster_mask = 0xFFFFF & ~VIEW_LAYER, light_cull_mask = 0xFFFFF & ~VIEW_LAYER, light_volumetric_fog_energy = 0.35,
		visible = Main._torch_lit and Main._level != Main.LEVEL_VOID})
	_cam.add_child(_torch)

# What you hold goes on VIEW_LAYER as it is made (the guns, the hands, the C4 brick).
func _held_layer(n: Node) -> void:
	if n is GeometryInstance3D and _cam != null and _cam.is_ancestor_of(n):
		(n as GeometryInstance3D).layers = VIEW_LAYER

func _torch_toggle() -> void:
	if _torch == null or Main._level == Main.LEVEL_VOID:
		return
	_torch.visible = not _torch.visible
	Main._torch_lit = _torch.visible
	Sfx.play_2d(self, "torch", -4.0, 1.12 if _torch.visible else 0.9)

# In the Bad Man's fight (2026-12-16, asked for: "make your flashlight flicker
# heavily during the fight and stop working entirely when close to him"):
# badman.gd hands `haunt_torch` how far off he is, every tick of his fight. Out
# past DREAD_NEAR the light browns, stutters and drops out in fits; nearer, the
# drop-outs come oftener and last longer and the light is weaker; inside
# DREAD_DEAD it is dead. Once he stops calling (he is dead) it lapses, and the
# light is itself again.
const DREAD_DEAD := 8.0
const DREAD_NEAR := 22.0
var _dread := 99.0
var _dread_t := 0.0             # ...his last call holds this long
var _fl_mode := 0               # the fit it is in: 0 lit and browning, 1 stuttering, 2 out
var _fl_t := 0.0                # ...and how long that has left
var _fl_k := 1.0                # the light's share of itself
var _fl_dead := false

func haunt_torch(dist: float) -> void:
	_dread = dist
	_dread_t = 0.2

func _torch_tick(delta: float) -> void:
	if _torch == null:
		return
	if _dread_t <= 0.0:
		if _fl_k != 1.0 or _fl_dead:
			_fl_k = 1.0
			_fl_dead = false
			_torch.light_energy = TORCH_ENERGY
		return
	_dread_t -= delta
	if _dread < DREAD_DEAD:
		if not _fl_dead and _torch.visible:
			Sfx.play_2d(self, "torch", -10.0, 0.62)     # the bulb going
		_fl_dead = true
		_fl_k = 0.0
		_torch.light_energy = 0.0
		return
	if _fl_dead:
		_fl_dead = false
		_fl_mode = 1                                    # it comes back in a stutter
		_fl_t = randf_range(0.3, 0.7)
	var near := clampf((DREAD_NEAR - _dread) / (DREAD_NEAR - DREAD_DEAD), 0.0, 1.0)
	_fl_t -= delta
	if _fl_t <= 0.0:
		var r := randf()
		var out := lerpf(0.22, 0.5, near)
		if r < out:
			_fl_mode = 2
			_fl_t = randf_range(0.06, lerpf(0.6, 1.5, near))
		elif r < out + 0.4:
			_fl_mode = 1
			_fl_t = randf_range(0.12, 0.6)
		else:
			_fl_mode = 0
			_fl_t = randf_range(lerpf(0.3, 0.12, near), lerpf(1.4, 0.5, near))
	match _fl_mode:
		0:
			_fl_k = lerpf(_fl_k, randf_range(0.5, 1.0), 0.3)                 # browning: never quite steady
		1:
			_fl_k = 1.0 if randf() < 0.45 else randf_range(0.0, 0.12)       # stuttering, tick by tick
		_:
			_fl_k = randf_range(0.0, 0.03)                                    # out, the filament barely glowing
	_torch.light_energy = TORCH_ENERGY * _fl_k * lerpf(1.0, 0.5, near)
