extends CharacterBody3D
# THE RAIN: the last of them. Met at the end of the story (its twenty-fifth
# wave).
#
# A man, once: tall and starved, burnt black, the ribs out through the char,
# the jaw hanging. He hangs a little off the ground like something hung, and
# the rain comes with him: while he is in the fight it pours on the whole map,
# under any roof (downpour.gd).
#
# Most of the time there is nothing there to hit: a shape of rain and smoke,
# and rounds go straight through it. He moves wrong. He does not walk or
# glide: he is dead still, then he is somewhere else, crossing the whole space
# between at once and stopping dead, always across your line of sight rather
# than toward you, and his body jumps from one pose to the next with nothing
# in between, like a film missing frames, things in him twitching.
#
# The body is the dead part (redrawn 2026-11-15, asked for: an emaciated
# corpse, sudden and volatile, more alive in the energies round it than in
# itself). It is sculpted on its joints (_sculpt): a cage of ribs standing off
# a chest sunk back to the spine, a belly drawn in to nothing, a charred skull
# with black sockets, a point of light in each, and its teeth bare. It never
# moves itself: it is thrown from pose to pose like a weight on a line, the
# hands and feet and head left behind and then swinging, and between attacks
# it convulses, or its head snaps round onto you. What is alive is what it
# carries (_process, smooth while the body stutters): a knot of the storm
# beating where the heart was, lighting the cage from inside, the colour of
# whatever he is about to do; rain held in the air round him, turning, left
# hanging where he was; the cold coming off him.
#
# When he attacks he has to come into the world to do it. He goes solid, the
# char and the bone and the wet, and for that while he can be hurt. Each
# attack shows itself the moment he does, by how he holds himself, the colour
# in his eyes and the sound of it:
#   - the slam: up, both fists over his head (white), a ring on the floor
#     where you are; then he drops onto it
#   - the spear: his right arm freezes into a lance of ice (cyan), crouched
#     like a sprinter, a line on the floor through you; then he runs it
#   - the barrage: arms flung up and wide (deep blue), water jetting into the
#     sky; it comes back down as ice, all round you, each one marked
#   - the drowned: on his knees, palms on the floor (green), puddles spreading;
#     out of them come men, his, harder than the garrison's
#   - the bolts: one hand up (pale blue), water rising off him and freezing
#     over his head; then it all comes at you, fast, with almost no warning
# There is no trick to him. Hit him when he is there, read him, don't die.
#
# On his own ground, the hospital (hospital.gd, 2026-12-22), he has three bars.
# THE RAIN is met standing at the statue with his back to you, in a quiet rain.
# Take that bar and he stumbles, goes down on his hands and struggles there,
# gets to his knees and screams; and then the whole of the typhoon comes down
# on the two of you, and he is THE RAIN  ·  TYPHOON: quicker at everything,
# and with the place itself to fight with:
#   - he points (red), lightning strikes where he does, and that part of a
#     building comes down and throws hunks of itself over the plaza
#   - the hurl (amber): a hunk, two once he is under half, drawn up over his
#     head in a skin of water and thrown at you; it goes on through whatever is
#     behind you
#   - the flood (teal): two of them stood before him, and all the water behind
#     him let go at you with them in it (rain_flood.gd)
#   - the claw (violet): his arm goes out as a hand of the sea, takes you up,
#     and puts you through a building that comes down round you (rain_claw.gd)
# What is left standing comes down by itself as he is worn away. At nothing he
# cries out, long, every wall still up goes with it, and he drops out of the
# air and lies still. The gale dies; the game says it is over. Then the rain
# starts to leave the water, upward, and he gets up: THE RAIN  ·  RISEN.
#
# Risen (2026-12-22), he screams and all of it goes back up, as it came down,
# and hangs there in pieces with light between them (hospital_risen.gd). It is
# his to use:
#   - the volley (red): every room of a building thrown at you, one hard after
#     another; then they go home and it is whole
#   - and at any time, whatever else he is at: stand too near a wall and it is
#     put over on top of you, and stands up again
# And the rain is going up, and freezing up there (rain_sky.gd). When the whole
# of the sky is shut he goes up over the statue and drops it on you, a fourth of
# it at a time. Nothing marks where: look up. It has taken all he had, and he
# comes down after it on his knees, in no air, under the stars, and can be hurt.
# Then there is a sky again, and it begins to freeze.
#
# Anywhere else (a debug deploy, a probe) he has the two bars he always had, the
# first and the last of those: he falls out of the air, gets up and screams, the
# rain turns over and falls UP, and he has HAILFALL: the rising rain freezes
# into a ceiling of ice over everything, the rain parts in a few places (lit
# columns, rings on the floor), and three seconds later the whole sky comes
# down. Be under one of the gaps. He hangs there in the storm, solid, while it
# gathers.
#
# Take the last and he seizes, comes apart, and is thrown down out of the
# sky at the place it ends (main.gd ending_spot), where he lies trying to get
# up. The ending (ending.gd) has the rest.

const Sfx = preload("res://scripts/sfx.gd")
const Main = preload("res://scripts/main.gd")
const Cutscene = preload("res://scripts/cutscene.gd")
const Fx = preload("res://scripts/fx.gd")
const Tex = preload("res://scripts/tex.gd")
const Projectile = preload("res://scripts/projectile.gd")
const Downpour = preload("res://scripts/downpour.gd")
const Build = preload("res://scripts/build.gd")
const Hands = preload("res://scripts/hands.gd")   # (its loft: his body is sculpted with it)
const Hitbox = preload("res://scripts/hitbox.gd")
const Wet = preload("res://scripts/rain_fx.gd")
const Flood = preload("res://scripts/rain_flood.gd")
const Claw = preload("res://scripts/rain_claw.gd")
const Dome = preload("res://scripts/rain_sky.gd")

const PHASE_HP := 7000.0
const BARS := [7000.0, 9000.0, 9000.0]     # on his own ground, all three
const HEADSHOT := 1.5
const NAMES := ["THE RAIN", "THE RAIN  ·  TYPHOON", "THE RAIN  ·  RISEN"]
const THEME := 16                  # music.gd: the drowned reprise of GLASS RAIN
const THEME_GALE := 28             # ...in the typhoon
const THEME_HOT := 17              # ...and risen
const HITBOX_LAYER := 1 << 9       # rays find it, nothing walks into it (as the Mangler's)
const HOVER := 0.6                 # how far off the floor he hangs
const SIZE := 1.3                  # a head and more over any man (his body, his hitbox, the room he needs)
# his frame: a tall man starved to the bone, the limbs too long (his body is
# sculpted on it: _sculpt)
const HIP_H := 1.06                # the pelvis over the soles, standing straight
const THIGH := 0.5
const SHIN := 0.5
const UARM := 0.42
const FARM := 0.42
# the darts: dead still, then somewhere else, at once ([phase 1, phase 2])
const DART_SPEED := [30.0, 42.0]
const HOLD := [Vector2(0.28, 0.75), Vector2(0.15, 0.42)]
const NEAR := 8.0                  # (he keeps between these from you)
const FAR := 20.0
const STEP := [0.085, 0.062]       # stop motion: how often his body is redrawn
const TWITCH := [0.22, 0.38]       # the chance, each redraw, that something in him jerks
const GAP := [Vector2(1.2, 2.0), Vector2(0.55, 1.1)]   # drifting between attacks
# the attacks ([phase 1, phase 2])
const SLAM_TELL := [1.05, 0.8]          # (every tell: a quarter-second longer solid before he strikes)
const SLAM_R := 5.5
const SLAM_HIGH := 5.0             # how far over the ring's floor the drop still lands on you (no jumping it)
const SLAM_DMG := [42.0, 52.0]
const SLAM_SPEED := 60.0
const SPEAR_TELL := [0.95, 0.7]
const SPEAR_RETELL := 0.55          # (phase 2 runs it twice; the second is aimed fast)
const SPEAR_SPEED := 40.0
const SPEAR_DMG := [38.0, 46.0]
const SPEAR_REACH := 2.6           # either side of his line along the floor: the strip marks it
const SPEAR_HIGH := 4.5            # and this far up off the floor: a jump does not clear a lance a giant runs
const BARRAGE_TELL := [0.85, 0.65]
const BARRAGE_CAST := 0.7          # (all of it in the air within this)
const SHELLS := [12, 18]
const SHELL_AIMED := 3             # the first few at you (and where you are going), the rest packed round
const SHELL_WARN := [0.7, 0.55]    # its ring to its landing: fast
const SHELL_POWER := 0.85          # of artillery_impact's shell (49.5 at the heart)
const SHELL_REACH := 4.0
const SUMMON_TELL := [1.45, 1.15]
const SUMMON_N := [6, 8]            # (doubled 2026-11-16: they were 3 and 4)
const SUMMON_CAP := [10, 14]        # his own men alive at once, at most (doubled with them, or the cap ate the doubling)
const SUMMON_CD := [20.0, 16.0]
const BOLT_TELL := [0.67, 0.55]
const BOLTS := [5, 8]
const BOLT_GAP := [0.09, 0.065]
const BOLT_SPEED := 78.0
const BOLT_DMG := [8.0, 9.0]
const HAIL_TELL := 3.05
const HAIL_DMG := 80.0
const HAIL_PATCH := 2.6            # the radius of a gap in the hail
const HAIL_GAPS := 3
const HAIL_EVERY := Vector2(22.0, 28.0)
# THE RAIN  ·  TYPHOON: what he does with the hospital
const TELLS := {"point": 0.62, "hurl": 1.0, "flood": 1.5, "claw": 0.95, "sky": 1.3}
const HURL_SPEED := 37.0
const HURL_GAP := 0.52             # (the second of two)
const HURL_HIGH := 5.2             # how high over the floor he holds them
const HURL_LEAD := 0.7
const FLOOD_DOWN := 0.7            # into his tell: the two of them are set down, and the way of it is fixed
const FLOOD_CD := Vector2(9.0, 13.0)
const CLAW_CD := Vector2(10.0, 14.0)
const POINT_N := 4                 # the hunks a part he points at throws
const POINT_CD := 4.0
const HIDE_LONG := 4.0             # this long in a doorway, and that is the building he points at
const GAP_GALE := Vector2(0.2, 0.6)     # (as GAP: he hardly lets up)
const BLIND := 0.8                 # this long without sight of you on his own ground, and he goes through whatever is between
const LOST := 2.5                  # ...and this long with nowhere to go that has you in sight, and he comes out for you
const GALE_MEN := 4
# THE RAIN  ·  RISEN, on his own ground: the place in pieces, and the sky
const VOLLEY_CD := Vector2(6.5, 10.0)   # (two thirds of that once he is under half)
const TOPPLE_CD := Vector2(4.5, 7.0)
const TOPPLE_AFTER := 0.45         # this long too near a wall
const SKY_BY := 0.4                # this much of a bar gone since it began to freeze, and it is shut, whatever the time
const SKY_AT := Vector3(0.0, 7.6, 0.0)      # over the statue
const SPENT_AT := 8.0              # and down on his knees this far out from it, on your side
const VIGIL_NEAR := 13.0           # he stands at the statue until you are this near, or have shot him...
const VIGIL_LATE := 40.0           # ...or this long
const RECOVER := {"slam": [1.0, 0.75], "spear": [0.8, 0.6], "barrage": [0.6, 0.4], "summon": [0.8, 0.6],
	"bolts": [0.5, 0.35], "hail": [1.6, 1.6], "point": [0.5, 0.45], "hurl": [0.6, 0.5], "flood": [0.9, 0.9], "claw": [0.6, 0.55],
	"volley": [0.7, 0.7], "sky": [4.6, 4.6]}
const COL_ICE := Color(0.5, 0.72, 1.0)       # (the icy round fx.gd already warms)
const ICE_TINT := Color(0.55, 0.78, 1.0)
const EYE := Color(0.72, 0.9, 1.0)
const TELL_COL := {"slam": Color(1.0, 1.0, 1.0), "spear": Color(0.3, 1.0, 1.0), "barrage": Color(0.25, 0.4, 1.0),
	"summon": Color(0.3, 0.95, 0.55), "bolts": Color(0.7, 0.85, 1.0), "hail": Color(0.85, 0.97, 1.0),
	"point": Color(1.0, 0.24, 0.16), "hurl": Color(1.0, 0.66, 0.2), "flood": Color(0.1, 0.95, 0.85), "claw": Color(0.66, 0.36, 1.0),
	"volley": Color(1.0, 0.24, 0.16), "sky": Color(0.85, 0.97, 1.0)}
const JOINTS := ["pelvis", "spine", "chest", "neck", "head", "jaw", "sh_r", "el_r", "wr_r", "sh_l", "el_l", "wr_l",
	"hip_r", "kn_r", "an_r", "hip_l", "kn_l", "an_l"]
const TWITCHY := ["neck", "head", "jaw", "sh_r", "el_r", "wr_r", "sh_l", "el_l", "wr_l", "kn_r", "kn_l", "chest"]
# His poses: each joint's turn (radians) from hanging straight; "y" drops the
# pelvis, "hov" is how far off the floor he hangs in it. He never eases from
# one to the next: he is thrown into it (one frame flung past it, _set_pose),
# and what hangs off him swings a few frames after.
const FLOAT_LEGS := {"hip_r": Vector3(0.1, 0.0, 0.04), "kn_r": Vector3(-0.22, 0.0, 0.0), "an_r": Vector3(-1.15, 0.0, 0.0),
	"hip_l": Vector3(0.02, 0.0, -0.03), "kn_l": Vector3(-0.12, 0.0, 0.0), "an_l": Vector3(-1.25, 0.0, 0.0)}
const KNEEL_LEGS := {"hip_r": Vector3(0.05, 0.0, 0.12), "kn_r": Vector3(-1.57, 0.0, 0.0), "an_r": Vector3(-0.5, 0.0, 0.0),
	"hip_l": Vector3(0.05, 0.0, -0.12), "kn_l": Vector3(-1.57, 0.0, 0.0), "an_l": Vector3(-0.5, 0.0, 0.0)}
const STAND_LEGS := {"hip_r": Vector3(0.02, 0.0, 0.03), "kn_r": Vector3(-0.05, 0.0, 0.0), "an_r": Vector3(0.03, 0.0, 0.0),
	"hip_l": Vector3(0.0, 0.0, -0.03), "kn_l": Vector3(-0.03, 0.0, 0.0), "an_l": Vector3(0.03, 0.0, 0.0)}
# (the ending's: down on his knees and sat back on his heels, slumped)
const SIT_LEGS := {"hip_r": Vector3(0.9, 0.0, 0.12), "kn_r": Vector3(-2.3, 0.0, 0.0), "an_r": Vector3(0.3, 0.0, 0.0),
	"hip_l": Vector3(0.9, 0.0, -0.12), "kn_l": Vector3(-2.3, 0.0, 0.0), "an_l": Vector3(0.3, 0.0, 0.0)}
const POSES := {
	"float": {   # hung: limp, the head lolled over on one shoulder, toes down
		"spine": Vector3(-0.08, 0.0, 0.05), "chest": Vector3(-0.14, 0.0, 0.0),
		"neck": Vector3(-0.35, 0.0, 0.3), "head": Vector3(-0.2, 0.25, 0.35), "jaw": Vector3(-0.12, 0.0, 0.0),
		"sh_r": Vector3(0.12, 0.0, 0.1), "el_r": Vector3(0.22, 0.0, 0.0), "wr_r": Vector3(0.25, 0.0, 0.0),
		"sh_l": Vector3(0.06, 0.0, -0.12), "el_l": Vector3(0.38, 0.0, 0.0), "wr_l": Vector3(0.1, 0.0, 0.0)},
	"float_b": {   # the same, the head dropped the other way, a shoulder hitched
		"spine": Vector3(-0.05, 0.1, -0.06), "chest": Vector3(-0.1, -0.1, 0.0),
		"neck": Vector3(-0.25, 0.0, -0.4), "head": Vector3(-0.1, -0.35, -0.3), "jaw": Vector3(-0.25, 0.0, 0.0),
		"sh_r": Vector3(0.3, 0.0, 0.32), "el_r": Vector3(0.9, 0.0, 0.0), "wr_r": Vector3(-0.4, 0.0, 0.0),
		"sh_l": Vector3(0.0, 0.0, -0.08), "el_l": Vector3(0.18, 0.0, 0.0), "wr_l": Vector3(0.3, 0.0, 0.0)},
	"float_c": {   # looking at you, straight, the arms a little out from him
		"spine": Vector3(0.0, 0.0, 0.0), "chest": Vector3(-0.05, 0.0, 0.0),
		"neck": Vector3(0.1, 0.0, 0.0), "head": Vector3(0.05, 0.0, 0.0), "jaw": Vector3(-0.3, 0.0, 0.0),
		"sh_r": Vector3(0.05, 0.0, 0.3), "el_r": Vector3(0.15, 0.0, 0.0), "wr_r": Vector3(0.0, 0.0, 0.0),
		"sh_l": Vector3(0.05, 0.0, -0.3), "el_l": Vector3(0.15, 0.0, 0.0), "wr_l": Vector3(0.0, 0.0, 0.0)},
	"dart": {   # flung: everything trailing back off him
		"spine": Vector3(-0.3, 0.0, 0.0), "chest": Vector3(-0.25, 0.0, 0.0),
		"neck": Vector3(0.2, 0.0, 0.0), "head": Vector3(0.25, 0.0, 0.0), "jaw": Vector3(-0.3, 0.0, 0.0),
		"sh_r": Vector3(-0.7, 0.0, 0.25), "el_r": Vector3(0.1, 0.0, 0.0), "wr_r": Vector3(0.0, 0.0, 0.0),
		"sh_l": Vector3(-0.7, 0.0, -0.25), "el_l": Vector3(0.1, 0.0, 0.0), "wr_l": Vector3(0.0, 0.0, 0.0),
		"hip_r": Vector3(-0.35, 0.0, 0.06), "kn_r": Vector3(-0.5, 0.0, 0.0), "an_r": Vector3(-1.3, 0.0, 0.0),
		"hip_l": Vector3(-0.25, 0.0, -0.06), "kn_l": Vector3(-0.7, 0.0, 0.0), "an_l": Vector3(-1.3, 0.0, 0.0)},
	"slam_tell": {   # arched back, both fists high over his head, legs drawn up
		"spine": Vector3(0.18, 0.0, 0.0), "chest": Vector3(0.22, 0.0, 0.0),
		"neck": Vector3(-0.1, 0.0, 0.0), "head": Vector3(-0.35, 0.0, 0.0), "jaw": Vector3(-0.4, 0.0, 0.0),
		"sh_r": Vector3(2.85, 0.0, -0.12), "el_r": Vector3(0.35, 0.0, 0.0), "wr_r": Vector3(0.4, 0.0, 0.0),
		"sh_l": Vector3(2.85, 0.0, 0.12), "el_l": Vector3(0.35, 0.0, 0.0), "wr_l": Vector3(0.4, 0.0, 0.0),
		"hip_r": Vector3(0.6, 0.0, 0.1), "kn_r": Vector3(-1.3, 0.0, 0.0), "an_r": Vector3(-0.9, 0.0, 0.0),
		"hip_l": Vector3(0.6, 0.0, -0.1), "kn_l": Vector3(-1.3, 0.0, 0.0), "an_l": Vector3(-0.9, 0.0, 0.0)},
	"slam_hit": {   # down in a crouch, both fists driven into the floor
		"y": -0.5, "hov": 0.0,
		"pelvis": Vector3(-0.3, 0.0, 0.0), "spine": Vector3(-0.45, 0.0, 0.0), "chest": Vector3(-0.35, 0.0, 0.0),
		"neck": Vector3(0.45, 0.0, 0.0), "head": Vector3(0.3, 0.0, 0.0), "jaw": Vector3(-0.35, 0.0, 0.0),
		"sh_r": Vector3(1.05, 0.0, 0.18), "el_r": Vector3(0.15, 0.0, 0.0), "wr_r": Vector3(0.6, 0.0, 0.0),
		"sh_l": Vector3(1.05, 0.0, -0.18), "el_l": Vector3(0.15, 0.0, 0.0), "wr_l": Vector3(0.6, 0.0, 0.0),
		"hip_r": Vector3(1.45, 0.0, 0.25), "kn_r": Vector3(-2.2, 0.0, 0.0), "an_r": Vector3(0.75, 0.0, 0.0),
		"hip_l": Vector3(1.45, 0.0, -0.25), "kn_l": Vector3(-2.2, 0.0, 0.0), "an_l": Vector3(0.75, 0.0, 0.0)},
	"spear_tell": {   # a sprinter's crouch, the ice arm drawn back
		"y": -0.25,
		"pelvis": Vector3(-0.2, 0.25, 0.0), "spine": Vector3(-0.3, 0.2, 0.0), "chest": Vector3(-0.2, 0.25, 0.0),
		"neck": Vector3(0.3, -0.3, 0.0), "head": Vector3(0.2, -0.25, 0.0), "jaw": Vector3(-0.2, 0.0, 0.0),
		"sh_r": Vector3(-1.0, 0.0, 0.35), "el_r": Vector3(0.15, 0.0, 0.0), "wr_r": Vector3(0.0, 0.0, 0.0),
		"sh_l": Vector3(1.25, 0.0, -0.2), "el_l": Vector3(0.7, 0.0, 0.0), "wr_l": Vector3(0.2, 0.0, 0.0),
		"hip_r": Vector3(0.2, 0.0, 0.08), "kn_r": Vector3(-0.9, 0.0, 0.0), "an_r": Vector3(-0.6, 0.0, 0.0),
		"hip_l": Vector3(0.95, 0.0, -0.08), "kn_l": Vector3(-1.4, 0.0, 0.0), "an_l": Vector3(-0.2, 0.0, 0.0)},
	"spear_rush": {   # flung flat along the line, the lance first
		"pelvis": Vector3(-1.25, 0.0, 0.0), "spine": Vector3(-0.1, 0.0, 0.0), "chest": Vector3(-0.05, 0.0, 0.0),
		"neck": Vector3(0.8, 0.0, 0.0), "head": Vector3(0.45, 0.0, 0.0), "jaw": Vector3(-0.45, 0.0, 0.0),
		"sh_r": Vector3(2.9, 0.0, 0.0), "el_r": Vector3(0.0, 0.0, 0.0), "wr_r": Vector3(0.0, 0.0, 0.0),
		"sh_l": Vector3(-0.5, 0.0, -0.35), "el_l": Vector3(0.2, 0.0, 0.0), "wr_l": Vector3(0.0, 0.0, 0.0),
		"hip_r": Vector3(-0.1, 0.0, 0.08), "kn_r": Vector3(-0.3, 0.0, 0.0), "an_r": Vector3(-1.4, 0.0, 0.0),
		"hip_l": Vector3(-0.2, 0.0, -0.08), "kn_l": Vector3(-0.6, 0.0, 0.0), "an_l": Vector3(-1.4, 0.0, 0.0)},
	"barrage_tell": {   # arms flung up and wide, the head thrown back
		"spine": Vector3(0.15, 0.0, 0.0), "chest": Vector3(0.3, 0.0, 0.0),
		"neck": Vector3(0.35, 0.0, 0.0), "head": Vector3(0.5, 0.0, 0.0), "jaw": Vector3(-0.55, 0.0, 0.0),
		"sh_r": Vector3(0.3, 0.0, 2.35), "el_r": Vector3(0.1, 0.0, 0.0), "wr_r": Vector3(-0.3, 0.0, 0.0),
		"sh_l": Vector3(0.3, 0.0, -2.35), "el_l": Vector3(0.1, 0.0, 0.0), "wr_l": Vector3(-0.3, 0.0, 0.0),
		"hip_r": Vector3(0.0, 0.0, 0.12), "kn_r": Vector3(-0.1, 0.0, 0.0), "an_r": Vector3(-1.3, 0.0, 0.0),
		"hip_l": Vector3(0.0, 0.0, -0.12), "kn_l": Vector3(-0.1, 0.0, 0.0), "an_l": Vector3(-1.3, 0.0, 0.0)},
	"barrage_cast": {   # both arms snapped down and out at you: the throw
		"spine": Vector3(-0.25, 0.0, 0.0), "chest": Vector3(-0.3, 0.0, 0.0),
		"neck": Vector3(0.3, 0.0, 0.0), "head": Vector3(0.2, 0.0, 0.0), "jaw": Vector3(-0.3, 0.0, 0.0),
		"sh_r": Vector3(1.35, 0.0, 0.35), "el_r": Vector3(0.25, 0.0, 0.0), "wr_r": Vector3(0.3, 0.0, 0.0),
		"sh_l": Vector3(1.35, 0.0, -0.35), "el_l": Vector3(0.25, 0.0, 0.0), "wr_l": Vector3(0.3, 0.0, 0.0),
		"hip_r": Vector3(-0.2, 0.0, 0.1), "kn_r": Vector3(-0.4, 0.0, 0.0), "an_r": Vector3(-1.3, 0.0, 0.0),
		"hip_l": Vector3(-0.2, 0.0, -0.1), "kn_l": Vector3(-0.4, 0.0, 0.0), "an_l": Vector3(-1.3, 0.0, 0.0)},
	"summon_tell": {   # on his knees, palms flat on the floor, the head bowed
		"y": -0.5, "hov": 0.0, "legs": "kneel",
		"spine": Vector3(-0.55, 0.0, 0.0), "chest": Vector3(-0.45, 0.0, 0.0),
		"neck": Vector3(-0.2, 0.0, 0.0), "head": Vector3(-0.3, 0.0, 0.0), "jaw": Vector3(-0.2, 0.0, 0.0),
		"sh_r": Vector3(0.45, 0.0, 0.3), "el_r": Vector3(0.1, 0.0, 0.0), "wr_r": Vector3(1.2, 0.0, 0.0),
		"sh_l": Vector3(0.45, 0.0, -0.3), "el_l": Vector3(0.1, 0.0, 0.0), "wr_l": Vector3(1.2, 0.0, 0.0)},
	"summon_rise": {   # kneeling up, the palms raised: calling them up
		"y": -0.5, "hov": 0.0, "legs": "kneel",
		"spine": Vector3(0.1, 0.0, 0.0), "chest": Vector3(0.2, 0.0, 0.0),
		"neck": Vector3(0.25, 0.0, 0.0), "head": Vector3(0.35, 0.0, 0.0), "jaw": Vector3(-0.5, 0.0, 0.0),
		"sh_r": Vector3(1.9, 0.0, 0.55), "el_r": Vector3(0.3, 0.0, 0.0), "wr_r": Vector3(-0.8, 0.0, 0.0),
		"sh_l": Vector3(1.9, 0.0, -0.55), "el_l": Vector3(0.3, 0.0, 0.0), "wr_l": Vector3(-0.8, 0.0, 0.0)},
	"bolts_tell": {   # one hand up high, the fingers spread, the head cocked
		"spine": Vector3(0.05, 0.0, -0.08), "chest": Vector3(0.1, 0.0, -0.08),
		"neck": Vector3(-0.1, 0.0, 0.35), "head": Vector3(0.1, 0.0, 0.4), "jaw": Vector3(-0.2, 0.0, 0.0),
		"sh_r": Vector3(2.95, 0.0, -0.05), "el_r": Vector3(0.1, 0.0, 0.0), "wr_r": Vector3(-0.3, 0.0, 0.0),
		"sh_l": Vector3(0.1, 0.0, -0.15), "el_l": Vector3(0.3, 0.0, 0.0), "wr_l": Vector3(0.1, 0.0, 0.0)},
	"bolts_fire": {   # the arm thrown out straight at you
		"chest": Vector3(-0.1, 0.0, 0.0),
		"neck": Vector3(0.1, 0.0, 0.0), "head": Vector3(0.05, 0.0, 0.0), "jaw": Vector3(-0.35, 0.0, 0.0),
		"sh_r": Vector3(1.55, 0.0, 0.0), "el_r": Vector3(0.0, 0.0, 0.0), "wr_r": Vector3(-0.2, 0.0, 0.0),
		"sh_l": Vector3(-0.3, 0.0, -0.3), "el_l": Vector3(0.4, 0.0, 0.0), "wr_l": Vector3(0.0, 0.0, 0.0)},
	"fall": {   # face down on the floor, broken
		"y": -0.94, "hov": 0.0,
		"pelvis": Vector3(-1.5, 0.3, 0.15), "spine": Vector3(0.1, 0.0, 0.1), "chest": Vector3(0.05, 0.0, 0.0),
		"neck": Vector3(0.1, 0.0, 0.6), "head": Vector3(0.0, 0.7, 0.3), "jaw": Vector3(-0.3, 0.0, 0.0),
		"sh_r": Vector3(2.4, 0.0, 0.7), "el_r": Vector3(0.9, 0.0, 0.0), "wr_r": Vector3(0.2, 0.0, 0.0),
		"sh_l": Vector3(0.8, 0.0, -1.3), "el_l": Vector3(1.5, 0.0, 0.0), "wr_l": Vector3(0.0, 0.0, 0.0),
		"hip_r": Vector3(0.2, 0.0, 0.25), "kn_r": Vector3(-0.8, 0.0, 0.0), "an_r": Vector3(-1.3, 0.0, 0.0),
		"hip_l": Vector3(-0.05, 0.0, -0.3), "kn_l": Vector3(-0.2, 0.0, 0.0), "an_l": Vector3(-1.2, 0.0, 0.0)},
	"scream": {   # up on his knees, the head flung back, arms out, the jaw wide
		"y": -0.5, "hov": 0.0, "legs": "kneel",
		"spine": Vector3(0.25, 0.0, 0.0), "chest": Vector3(0.35, 0.0, 0.0),
		"neck": Vector3(0.55, 0.0, 0.0), "head": Vector3(0.55, 0.0, 0.0), "jaw": Vector3(-0.75, 0.0, 0.0),
		"sh_r": Vector3(0.25, 0.0, 1.7), "el_r": Vector3(0.2, 0.0, 0.0), "wr_r": Vector3(-0.5, 0.0, 0.0),
		"sh_l": Vector3(0.25, 0.0, -1.7), "el_l": Vector3(0.2, 0.0, 0.0), "wr_l": Vector3(-0.5, 0.0, 0.0)},
	"hail": {   # hung up in the storm, arms out like a cross, the head back
		"spine": Vector3(0.1, 0.0, 0.0), "chest": Vector3(0.2, 0.0, 0.0),
		"neck": Vector3(0.3, 0.0, 0.0), "head": Vector3(0.45, 0.0, 0.0), "jaw": Vector3(-0.6, 0.0, 0.0),
		"sh_r": Vector3(0.0, 0.0, 1.55), "el_r": Vector3(0.0, 0.0, 0.0), "wr_r": Vector3(0.0, 0.0, 0.0),
		"sh_l": Vector3(0.0, 0.0, -1.55), "el_l": Vector3(0.0, 0.0, 0.0), "wr_l": Vector3(0.0, 0.0, 0.0),
		"hip_r": Vector3(0.0, 0.0, 0.03), "kn_r": Vector3(0.0, 0.0, 0.0), "an_r": Vector3(-1.4, 0.0, 0.0),
		"hip_l": Vector3(0.0, 0.0, -0.03), "kn_l": Vector3(0.0, 0.0, 0.0), "an_l": Vector3(-1.4, 0.0, 0.0)},
	# his own ground (2026-12-22)
	"vigil": {   # stood at the statue, looking up at her
		"hov": 0.0, "legs": "stand",
		"spine": Vector3(0.02, 0.0, 0.02), "chest": Vector3(0.05, 0.0, 0.0),
		"neck": Vector3(0.28, 0.0, 0.03), "head": Vector3(0.3, 0.0, 0.06), "jaw": Vector3(-0.05, 0.0, 0.0),
		"sh_r": Vector3(0.02, 0.0, 0.08), "el_r": Vector3(0.12, 0.0, 0.0), "wr_r": Vector3(0.1, 0.0, 0.0),
		"sh_l": Vector3(0.03, 0.0, -0.06), "el_l": Vector3(0.1, 0.0, 0.0), "wr_l": Vector3(0.12, 0.0, 0.0)},
	"point": {   # one arm out dead straight at it, the head after it
		"spine": Vector3(-0.02, 0.1, 0.0), "chest": Vector3(0.05, 0.25, 0.0),
		"neck": Vector3(0.14, -0.2, 0.0), "head": Vector3(0.12, -0.1, 0.0), "jaw": Vector3(-0.3, 0.0, 0.0),
		"sh_r": Vector3(1.85, 0.0, 0.1), "el_r": Vector3(0.0, 0.0, 0.0), "wr_r": Vector3(0.05, 0.0, 0.0),
		"sh_l": Vector3(-0.15, 0.0, -0.25), "el_l": Vector3(0.2, 0.0, 0.0), "wr_l": Vector3(0.1, 0.0, 0.0)},
	"lift": {   # leant back under the weight of it, one hand up flat beneath it
		"spine": Vector3(0.12, -0.12, -0.06), "chest": Vector3(0.14, -0.2, -0.08),
		"neck": Vector3(0.02, 0.25, 0.0), "head": Vector3(0.05, 0.1, 0.0), "jaw": Vector3(-0.4, 0.0, 0.0),
		"sh_r": Vector3(2.6, 0.0, 0.32), "el_r": Vector3(0.5, 0.0, 0.0), "wr_r": Vector3(-1.0, 0.0, 0.0),
		"sh_l": Vector3(0.25, 0.0, -0.6), "el_l": Vector3(0.6, 0.0, 0.0), "wr_l": Vector3(-0.3, 0.0, 0.0),
		"hip_r": Vector3(-0.15, 0.0, 0.1), "kn_r": Vector3(-0.35, 0.0, 0.0), "an_r": Vector3(-1.1, 0.0, 0.0),
		"hip_l": Vector3(0.35, 0.0, -0.08), "kn_l": Vector3(-0.7, 0.0, 0.0), "an_l": Vector3(-0.9, 0.0, 0.0)},
	"lift_two": {   # the same with both, one over each hand
		"spine": Vector3(0.16, 0.0, 0.0), "chest": Vector3(0.22, 0.0, 0.0),
		"neck": Vector3(-0.05, 0.0, 0.0), "head": Vector3(-0.08, 0.0, 0.0), "jaw": Vector3(-0.55, 0.0, 0.0),
		"sh_r": Vector3(2.3, 0.0, 0.85), "el_r": Vector3(0.35, 0.0, 0.0), "wr_r": Vector3(-1.0, 0.0, 0.0),
		"sh_l": Vector3(2.3, 0.0, -0.85), "el_l": Vector3(0.35, 0.0, 0.0), "wr_l": Vector3(-1.0, 0.0, 0.0),
		"hip_r": Vector3(0.05, 0.0, 0.14), "kn_r": Vector3(-0.4, 0.0, 0.0), "an_r": Vector3(-1.1, 0.0, 0.0),
		"hip_l": Vector3(0.05, 0.0, -0.14), "kn_l": Vector3(-0.4, 0.0, 0.0), "an_l": Vector3(-1.1, 0.0, 0.0)},
	"hurl": {   # the whole of him thrown after it
		"pelvis": Vector3(-0.25, 0.15, 0.0), "spine": Vector3(-0.4, 0.2, 0.0), "chest": Vector3(-0.4, 0.25, 0.0),
		"neck": Vector3(0.5, -0.2, 0.0), "head": Vector3(0.35, -0.15, 0.0), "jaw": Vector3(-0.6, 0.0, 0.0),
		"sh_r": Vector3(1.25, 0.0, -0.12), "el_r": Vector3(0.08, 0.0, 0.0), "wr_r": Vector3(0.6, 0.0, 0.0),
		"sh_l": Vector3(-0.8, 0.0, -0.4), "el_l": Vector3(0.3, 0.0, 0.0), "wr_l": Vector3(0.0, 0.0, 0.0),
		"hip_r": Vector3(-0.35, 0.0, 0.08), "kn_r": Vector3(-0.5, 0.0, 0.0), "an_r": Vector3(-1.3, 0.0, 0.0),
		"hip_l": Vector3(0.5, 0.0, -0.08), "kn_l": Vector3(-0.8, 0.0, 0.0), "an_l": Vector3(-1.0, 0.0, 0.0)},
	"hurl_two": {   # ...and with the other arm
		"pelvis": Vector3(-0.25, -0.15, 0.0), "spine": Vector3(-0.4, -0.2, 0.0), "chest": Vector3(-0.4, -0.25, 0.0),
		"neck": Vector3(0.5, 0.2, 0.0), "head": Vector3(0.35, 0.15, 0.0), "jaw": Vector3(-0.6, 0.0, 0.0),
		"sh_l": Vector3(1.25, 0.0, 0.12), "el_l": Vector3(0.08, 0.0, 0.0), "wr_l": Vector3(0.6, 0.0, 0.0),
		"sh_r": Vector3(-0.8, 0.0, 0.4), "el_r": Vector3(0.3, 0.0, 0.0), "wr_r": Vector3(0.0, 0.0, 0.0)},
	"flood_tell": {   # bent over the two of them, both hands low and turned up
		"spine": Vector3(-0.32, 0.0, 0.0), "chest": Vector3(-0.28, 0.0, 0.0),
		"neck": Vector3(0.4, 0.0, 0.0), "head": Vector3(0.25, 0.0, 0.0), "jaw": Vector3(-0.3, 0.0, 0.0),
		"sh_r": Vector3(0.75, 0.0, 0.5), "el_r": Vector3(0.45, 0.0, 0.0), "wr_r": Vector3(-1.0, 0.0, 0.0),
		"sh_l": Vector3(0.75, 0.0, -0.5), "el_l": Vector3(0.45, 0.0, 0.0), "wr_l": Vector3(-1.0, 0.0, 0.0)},
	"flood_lift": {   # drawing them up off the floor, and everything behind him with them
		"spine": Vector3(0.1, 0.0, 0.0), "chest": Vector3(0.2, 0.0, 0.0),
		"neck": Vector3(0.1, 0.0, 0.0), "head": Vector3(0.05, 0.0, 0.0), "jaw": Vector3(-0.55, 0.0, 0.0),
		"sh_r": Vector3(1.5, 0.0, 0.95), "el_r": Vector3(0.6, 0.0, 0.0), "wr_r": Vector3(-0.9, 0.0, 0.0),
		"sh_l": Vector3(1.5, 0.0, -0.95), "el_l": Vector3(0.6, 0.0, 0.0), "wr_l": Vector3(-0.9, 0.0, 0.0)},
	"flood_cast": {   # both arms flung out at you: go
		"pelvis": Vector3(-0.2, 0.0, 0.0), "spine": Vector3(-0.3, 0.0, 0.0), "chest": Vector3(-0.3, 0.0, 0.0),
		"neck": Vector3(0.45, 0.0, 0.0), "head": Vector3(0.3, 0.0, 0.0), "jaw": Vector3(-0.75, 0.0, 0.0),
		"sh_r": Vector3(1.7, 0.0, 0.3), "el_r": Vector3(0.05, 0.0, 0.0), "wr_r": Vector3(-0.7, 0.0, 0.0),
		"sh_l": Vector3(1.7, 0.0, -0.3), "el_l": Vector3(0.05, 0.0, 0.0), "wr_l": Vector3(-0.7, 0.0, 0.0)},
	"claw_tell": {   # wound right back on it, the arm low and wide behind him, running with water
		"y": -0.2, "pelvis": Vector3(-0.1, -0.4, 0.0), "spine": Vector3(-0.15, -0.25, 0.0), "chest": Vector3(-0.05, -0.35, 0.0),
		"neck": Vector3(0.15, 0.5, 0.0), "head": Vector3(0.1, 0.4, 0.0), "jaw": Vector3(-0.6, 0.0, 0.0),
		"sh_r": Vector3(-0.9, 0.0, 0.8), "el_r": Vector3(0.5, 0.0, 0.0), "wr_r": Vector3(-0.6, 0.0, 0.0),
		"sh_l": Vector3(1.1, 0.0, -0.35), "el_l": Vector3(0.5, 0.0, 0.0), "wr_l": Vector3(0.1, 0.0, 0.0),
		"hip_r": Vector3(-0.2, 0.0, 0.12), "kn_r": Vector3(-0.7, 0.0, 0.0), "an_r": Vector3(-0.8, 0.0, 0.0),
		"hip_l": Vector3(0.75, 0.0, -0.1), "kn_l": Vector3(-1.1, 0.0, 0.0), "an_l": Vector3(-0.4, 0.0, 0.0)},
	"claw_out": {   # the arm out straight at you, and going on
		"pelvis": Vector3(-0.15, 0.2, 0.0), "spine": Vector3(-0.2, 0.2, 0.0), "chest": Vector3(-0.15, 0.3, 0.0),
		"neck": Vector3(0.25, -0.35, 0.0), "head": Vector3(0.2, -0.25, 0.0), "jaw": Vector3(-0.8, 0.0, 0.0),
		"sh_r": Vector3(1.6, 0.0, 0.04), "el_r": Vector3(0.0, 0.0, 0.0), "wr_r": Vector3(-0.25, 0.0, 0.0),
		"sh_l": Vector3(-0.5, 0.0, -0.5), "el_l": Vector3(0.3, 0.0, 0.0), "wr_l": Vector3(0.0, 0.0, 0.0)},
	"claw_up": {   # you, held up over him; his head back to see
		"spine": Vector3(0.12, 0.0, 0.0), "chest": Vector3(0.15, 0.1, 0.0),
		"neck": Vector3(0.35, -0.1, 0.0), "head": Vector3(0.35, 0.0, 0.0), "jaw": Vector3(-0.5, 0.0, 0.0),
		"sh_r": Vector3(2.35, 0.0, 0.08), "el_r": Vector3(0.1, 0.0, 0.0), "wr_r": Vector3(-0.4, 0.0, 0.0),
		"sh_l": Vector3(0.1, 0.0, -0.35), "el_l": Vector3(0.35, 0.0, 0.0), "wr_l": Vector3(0.0, 0.0, 0.0)},
	"claw_fling": {   # swung round and let go
		"pelvis": Vector3(-0.2, 0.5, 0.0), "spine": Vector3(-0.25, 0.45, 0.0), "chest": Vector3(-0.2, 0.5, 0.0),
		"neck": Vector3(0.3, -0.5, 0.0), "head": Vector3(0.2, -0.4, 0.0), "jaw": Vector3(-0.85, 0.0, 0.0),
		"sh_r": Vector3(1.4, 0.0, -0.5), "el_r": Vector3(0.05, 0.0, 0.0), "wr_r": Vector3(0.4, 0.0, 0.0),
		"sh_l": Vector3(-0.6, 0.0, -0.8), "el_l": Vector3(0.3, 0.0, 0.0), "wr_l": Vector3(0.0, 0.0, 0.0)},
	"stagger_a": {   # on his feet, thrown back on his heels, a hand to the hole in him
		"hov": 0.0, "y": -0.07,
		"pelvis": Vector3(0.12, 0.0, 0.05), "spine": Vector3(0.25, 0.1, 0.1), "chest": Vector3(0.25, 0.1, 0.0),
		"neck": Vector3(-0.3, 0.0, 0.2), "head": Vector3(-0.4, 0.1, 0.2), "jaw": Vector3(-0.5, 0.0, 0.0),
		"sh_r": Vector3(0.95, 0.0, -0.35), "el_r": Vector3(1.75, 0.0, 0.0), "wr_r": Vector3(0.3, 0.0, 0.0),
		"sh_l": Vector3(-0.5, 0.0, -1.0), "el_l": Vector3(0.4, 0.0, 0.0), "wr_l": Vector3(0.2, 0.0, 0.0),
		"hip_r": Vector3(0.4, 0.0, 0.1), "kn_r": Vector3(-0.5, 0.0, 0.0), "an_r": Vector3(0.05, 0.0, 0.0),
		"hip_l": Vector3(-0.35, 0.0, -0.14), "kn_l": Vector3(-0.35, 0.0, 0.0), "an_l": Vector3(0.1, 0.0, 0.0)},
	"stagger_b": {   # ...and doubled over it, a knee going
		"hov": 0.0, "y": -0.24,
		"pelvis": Vector3(-0.35, 0.0, 0.1), "spine": Vector3(-0.45, 0.0, -0.1), "chest": Vector3(-0.35, 0.0, 0.0),
		"neck": Vector3(-0.15, 0.0, -0.3), "head": Vector3(-0.25, 0.0, -0.2), "jaw": Vector3(-0.65, 0.0, 0.0),
		"sh_r": Vector3(0.6, 0.0, 0.5), "el_r": Vector3(0.5, 0.0, 0.0), "wr_r": Vector3(0.2, 0.0, 0.0),
		"sh_l": Vector3(0.95, 0.0, 0.25), "el_l": Vector3(1.6, 0.0, 0.0), "wr_l": Vector3(0.2, 0.0, 0.0),
		"hip_r": Vector3(1.0, 0.0, 0.12), "kn_r": Vector3(-1.05, 0.0, 0.0), "an_r": Vector3(0.35, 0.0, 0.0),
		"hip_l": Vector3(0.35, 0.0, -0.12), "kn_l": Vector3(-0.85, 0.0, 0.0), "an_l": Vector3(0.35, 0.0, 0.0)},
	"cry": {   # hung up in all of it, flung open, crying out
		"spine": Vector3(0.3, 0.0, 0.0), "chest": Vector3(0.4, 0.0, 0.0),
		"neck": Vector3(0.6, 0.0, 0.0), "head": Vector3(0.6, 0.0, 0.0), "jaw": Vector3(-1.0, 0.0, 0.0),
		"sh_r": Vector3(0.35, 0.0, 2.0), "el_r": Vector3(0.3, 0.0, 0.0), "wr_r": Vector3(-0.8, 0.0, 0.0),
		"sh_l": Vector3(0.35, 0.0, -2.0), "el_l": Vector3(0.3, 0.0, 0.0), "wr_l": Vector3(-0.8, 0.0, 0.0),
		"hip_r": Vector3(0.3, 0.0, 0.14), "kn_r": Vector3(-0.8, 0.0, 0.0), "an_r": Vector3(-1.3, 0.0, 0.0),
		"hip_l": Vector3(-0.1, 0.0, -0.14), "kn_l": Vector3(-0.35, 0.0, 0.0), "an_l": Vector3(-1.3, 0.0, 0.0)},
	# the end (2026-11-17): thrown down, face down, he tries to get up and can't
	"struggle_a": {   # face down, pushing up on his arms, the head hanging
		"y": -0.92, "hov": 0.0,
		"pelvis": Vector3(-1.45, 0.2, 0.1), "spine": Vector3(0.35, 0.0, 0.0), "chest": Vector3(0.3, 0.0, 0.0),
		"neck": Vector3(-0.45, 0.0, 0.2), "head": Vector3(-0.3, 0.2, 0.15), "jaw": Vector3(-0.4, 0.0, 0.0),
		"sh_r": Vector3(0.15, 0.0, 0.25), "el_r": Vector3(1.4, 0.0, 0.0), "wr_r": Vector3(-0.9, 0.0, 0.0),
		"sh_l": Vector3(0.25, 0.0, -0.3), "el_l": Vector3(1.2, 0.0, 0.0), "wr_l": Vector3(-0.8, 0.0, 0.0),
		"hip_r": Vector3(0.2, 0.0, 0.25), "kn_r": Vector3(-0.4, 0.0, 0.0), "an_r": Vector3(-1.2, 0.0, 0.0),
		"hip_l": Vector3(0.1, 0.0, -0.2), "kn_l": Vector3(-0.15, 0.0, 0.0), "an_l": Vector3(-1.2, 0.0, 0.0)},
	"struggle_b": {   # up on his hands and knees, the head hanging, about to go down again
		"y": -0.51, "hov": 0.0,
		"pelvis": Vector3(-1.3, 0.0, 0.0), "spine": Vector3(0.1, 0.0, 0.0), "chest": Vector3(0.05, 0.0, 0.0),
		"neck": Vector3(-0.4, 0.0, 0.0), "head": Vector3(-0.35, 0.0, 0.1), "jaw": Vector3(-0.45, 0.0, 0.0),
		"sh_r": Vector3(1.15, 0.0, 0.12), "el_r": Vector3(0.25, 0.0, 0.0), "wr_r": Vector3(-1.0, 0.0, 0.0),
		"sh_l": Vector3(1.15, 0.0, -0.12), "el_l": Vector3(0.3, 0.0, 0.0), "wr_l": Vector3(-1.0, 0.0, 0.0),
		"hip_r": Vector3(1.3, 0.0, 0.08), "kn_r": Vector3(-1.57, 0.0, 0.0), "an_r": Vector3(-0.3, 0.0, 0.0),
		"hip_l": Vector3(1.3, 0.0, -0.08), "kn_l": Vector3(-1.57, 0.0, 0.0), "an_l": Vector3(-0.3, 0.0, 0.0)},
	"kneel_slump": {   # up on his knees, sat back on his heels, folded forward, the arms hanging, the head down
		"y": -0.66, "hov": 0.0, "legs": "sit",
		"spine": Vector3(-0.3, 0.0, 0.0), "chest": Vector3(-0.25, 0.0, 0.0),
		"neck": Vector3(-0.3, 0.0, 0.0), "head": Vector3(-0.35, 0.0, 0.15), "jaw": Vector3(-0.3, 0.0, 0.0),
		"sh_r": Vector3(0.3, 0.0, 0.15), "el_r": Vector3(0.3, 0.0, 0.0), "wr_r": Vector3(0.2, 0.0, 0.0),
		"sh_l": Vector3(0.25, 0.0, -0.12), "el_l": Vector3(0.4, 0.0, 0.0), "wr_l": Vector3(0.1, 0.0, 0.0)},
	"kneel_slump_b": {   # the same, swaying over, the head lolled on a shoulder
		"y": -0.68, "hov": 0.0, "legs": "sit",
		"spine": Vector3(-0.2, 0.15, 0.1), "chest": Vector3(-0.3, 0.0, -0.08),
		"neck": Vector3(-0.15, 0.0, 0.35), "head": Vector3(0.0, 0.2, 0.3), "jaw": Vector3(-0.4, 0.0, 0.0),
		"sh_r": Vector3(0.5, 0.0, 0.2), "el_r": Vector3(0.6, 0.0, 0.0), "wr_r": Vector3(0.3, 0.0, 0.0),
		"sh_l": Vector3(0.2, 0.0, -0.2), "el_l": Vector3(0.3, 0.0, 0.0), "wr_l": Vector3(0.0, 0.0, 0.0)},
	"kneel_look": {   # his head comes up: he is looking at you, and at what is in your hand
		"y": -0.5, "hov": 0.0, "legs": "kneel",
		"spine": Vector3(-0.15, 0.0, 0.0), "chest": Vector3(-0.05, 0.0, 0.0),
		"neck": Vector3(0.15, 0.0, 0.0), "head": Vector3(0.12, 0.0, 0.0), "jaw": Vector3(-0.5, 0.0, 0.0),
		"sh_r": Vector3(0.35, 0.0, 0.3), "el_r": Vector3(0.4, 0.0, 0.0), "wr_r": Vector3(0.1, 0.0, 0.0),
		"sh_l": Vector3(0.35, 0.0, -0.3), "el_l": Vector3(0.4, 0.0, 0.0), "wr_l": Vector3(0.1, 0.0, 0.0)},
	"impaled": {   # the blade in him: thrown up straight on his knees, the head back, the jaw wide, his hands coming up at you
		"y": -0.48, "hov": 0.0, "legs": "kneel",
		"spine": Vector3(0.12, 0.0, 0.0), "chest": Vector3(0.18, 0.0, 0.0),
		"neck": Vector3(0.35, 0.0, 0.0), "head": Vector3(0.45, 0.0, 0.0), "jaw": Vector3(-0.8, 0.0, 0.0),
		"sh_r": Vector3(1.3, 0.0, 0.35), "el_r": Vector3(0.6, 0.0, 0.0), "wr_r": Vector3(-0.4, 0.0, 0.0),
		"sh_l": Vector3(1.2, 0.0, -0.35), "el_l": Vector3(0.7, 0.0, 0.0), "wr_l": Vector3(-0.3, 0.0, 0.0)},
	"impaled_b": {   # folding onto it, onto you: the head up into your face, his arms round you
		"y": -0.5, "hov": 0.0, "legs": "kneel",
		"spine": Vector3(-0.12, 0.0, 0.0), "chest": Vector3(-0.08, 0.0, 0.0),
		"neck": Vector3(0.3, 0.0, 0.0), "head": Vector3(0.22, 0.0, 0.0), "jaw": Vector3(-0.65, 0.0, 0.0),
		"sh_r": Vector3(0.95, 0.0, 0.55), "el_r": Vector3(1.2, 0.0, 0.0), "wr_r": Vector3(0.2, 0.0, 0.0),
		"sh_l": Vector3(0.95, 0.0, -0.55), "el_l": Vector3(1.2, 0.0, 0.0), "wr_l": Vector3(0.2, 0.0, 0.0)},
}
const GHOST_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform vec4 body : source_color = vec4(0.05, 0.07, 0.09, 0.42);
uniform vec4 rim : source_color = vec4(0.62, 0.76, 0.92, 1.0);
uniform float fade = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec2 cell = floor(vec2(wp.x + wp.z, wp.z - wp.x) * 22.0);
	float lane = step(0.62, hash(cell));
	float fall = fract(wp.y * 1.3 + TIME * (2.2 + hash(cell + 3.1) * 2.0) + hash(cell) * 7.0);
	float streak = lane * smoothstep(0.82, 1.0, fall);
	ALBEDO = mix(body.rgb, rim.rgb, clamp(r * 0.85 + streak * 0.7, 0.0, 1.0));
	ALPHA = clamp((body.a + r * 0.5 + streak * 0.35) * fade, 0.0, 1.0);
}
"""

static var _skin_tex: Dictionary = {}    # his char (Tex.bark, made once a session)
static var _ice_tex: Dictionary = {}
const Strike = preload("res://scripts/boss_fx.gd")
static var _splinter: ArrayMesh
var _spike_mesh: ArrayMesh
var _snap := 0.0

var is_boss := true                 # (main sends a boss that falls out of the world to _vanish)
var _dead := false                  # every loop over the "bots" group reads this
var _hp := PHASE_HP
var _ph := 0                        # 0, 1: how quick he is (every [phase 1, phase 2] above)
var _bar := 0                       # which bar: 0 THE RAIN, 1 TYPHOON (on his own ground only), 2 RISEN
var _hos: Node3D                    # his own ground (hospital.gd), if this is it
var _st := "wait"                   # wait | drift | tell | act | recover | break | dying | gone | actor
var actor := false                  # set before add_child: a figure in a scene (egretend.gd), not the boss (see _ready)
var _intro_done := false            # the story: Daybreak's last word with him, once, as he first moves (Cutscene.rain_intro)
var _t := 0.0                       # time in the state
var _atk := ""
var _last_atk := ""
var _sub := 0                       # (a step inside an attack: the second spear run, the next bolt)
var _solid := false
var _player: Node3D
var _game: Node
var _rain: Node3D                   # the downpour (downpour.gd), the level's child
var _settled := false               # placed on the map once the navmesh is there
# moving: a straight line at one speed, no easing either end
var _mv := {}
var _hold_t := 0.5
var _next_atk := 2.0
var _summon_cd := 6.0
var _hail_t := 99.0
var _side := 1.0                    # which side of you he favours cutting across to (flips)
# the body
var _model: Node3D
var _j := {}                        # joint name -> its pivot
var _parts: Array = []              # every piece of him (the ghost swaps over these)
var _pose := "float"
var _pose_t := 0.0
var _flicker := 0                   # going solid: a few redraws flickering between the two
var _lean := Vector3.ZERO           # thrown over by a dart
var _yaw := 0.0
var _face_lock := false             # (the run and the fall keep their own heading)
var _hit_flash := 0.0
var _splash_cd := 0.0
var _spear: Node3D                  # the lance's pivot at his right hand
var _spear_k := 0.0
var _orbs: Array = []
var _m_char: StandardMaterial3D
var _m_ash: StandardMaterial3D
var _m_dark: StandardMaterial3D
var _m_eye: StandardMaterial3D
var _m_ghost: ShaderMaterial
var _m_ice: StandardMaterial3D
var _m_water: StandardMaterial3D
var _m_mark: StandardMaterial3D     # (rings and lines on the floor)
var _m_puddle: StandardMaterial3D
var _m_column: StandardMaterial3D
var _char_col := Color(0.42, 0.38, 0.36)
var _drips: CPUParticles3D
var _m_tooth: StandardMaterial3D
var _m_core: StandardMaterial3D     # the knot in his chest
var _heart: MeshInstance3D
var _heart_light: OmniLight3D
var _glow: MeshInstance3D           # its light in the air of the cage
var _m_glow: StandardMaterial3D
var _beat := 0.0
var _shroud: CPUParticles3D         # the rain held in the air round him
var _vapour: CPUParticles3D
# how he is thrown from pose to pose (_set_pose, _redraw)
var _from := {}                     # the pose he has just left, each joint's turn
var _whip := 0                      # redraws left of the frame he is thrown in
var _limp := {}                     # what hangs off him, still swinging: joint -> turn, flipped and lessened each redraw
var _fit := 0                       # redraws left of a convulsion
var _look := 0                      # redraws left with his head round onto you
# the hitbox
var _hitbox: Hitbox
var _hb_torso: CollisionShape3D
var _hb_head: CollisionShape3D
var _hb_legs: CollisionShape3D
# what an attack has put in the world (cleared when it ends)
var _marks: Array = []
var _target := Vector3.ZERO         # the slam's floor; the hail's ice height
var _lane := [Vector3.ZERO, Vector3.ZERO]
var _hit_once := false
var _bolt_i := 0
var _bolt_t := 0.0
var _puddles: Array = []
var _gaps: Array = []
var _ice: Node3D
var _fall_v := 0.0
var _landed := false
var _break_marks := 0               # (which beats of the break have happened)
var _trail_t := 0.0                # (the rush: the next smear of him, the metres since the last burst)
var _trail_d := 0.0
# his own ground
var _hunks: Array = []              # what he has hold of (wreck.gd)
var _hunk_from: Array = []
var _thrown := 0
var _hurls := 0                     # how many he has thrown running
var _point := -1                    # the part of a building he means
var _point_cd := 0.0
var _spark := 0.0                  # ...until it crackles off his finger again
var _flood_cd := 5.0
var _claw_cd := 7.0
var _hide_t := 0.0                  # how long you have been in a doorway, or anywhere else inside
var _blind_t := 0.0                 # ...and out of his sight
var _claw: Node3D
var _roused := false                # (at the statue: he has been shot)
var _vigil := 0.0
var _over: Node3D                   # the sky, freezing (rain_sky.gd)
var _volley_cd := 0.0
var _topple_cd := 0.0
var _close_t := 0.0                 # how long you have been too near a wall
var _set := -1                      # the building he is about to throw (hospital_risen.gd SETS)
var _goes := Vector2.ZERO           # ...when the first of it goes, and the last has
var _sky_from := 1.0                # what he had left when it began to freeze
var _beats: Array = []              # what is still to come of a break: [when, a pose or what happens]
var _cry := false
var _bolt_in := 0.0
var _ember := 1.0                   # his heart's light (0: out)

func _ready() -> void:
	collision_layer = 0             # nothing hits or bumps the body itself: only the hitbox, when he is there
	collision_mask = 0
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_game = get_tree().get_first_node_in_group("game")
	_materials()
	_build_body()
	_build_hitbox()
	if actor:
		# in a scene (egretend.gd): solid, posed and moved by it; no fight, no
		# bar, no music, no downpour, nothing to shoot, not one of the garrison
		_set_hitbox(false)
		_st = "actor"
		_solid = true
		_face_lock = true
		_set_pose("float_c")
		_redraw()
		_prime.call_deferred()
		return
	add_to_group("bots")
	add_to_group("the_rain")
	_hos = get_tree().get_first_node_in_group("hospital") as Node3D
	_hp = _full()
	if _hos != null:
		# stood at the statue, himself, until you come to him (_vigil_tick); the
		# rain there is the map's own
		_set_pose("vigil")
		_yaw = 0.0
		_face_lock = true
		_settled = true
		_set_hitbox(true)
		_redraw()
	else:
		_set_pose("float")
		_ghost(true)
		_redraw()
		# the rain: falling on the whole map from the moment he is here
		_rain = Downpour.new()
		var level := get_parent()
		if level != null:
			level.add_child.call_deferred(_rain)
	get_tree().call_group("game", "boss_bar_init", NAMES[0])
	get_tree().call_group("game", "claim_music", THEME)
	_prime.call_deferred()

func _full() -> float:
	return float(BARS[_bar]) if _hos != null else PHASE_HP

# ---- what the rest of the game asks of anything in the garrison ----

func alert(_pos: Vector3) -> void:
	pass

func melee_swung(_pos: Vector3) -> void:
	pass

func melee_struck() -> void:
	pass

func ignite(_secs: float) -> void:
	pass                            # (water)

func is_head_point(point: Vector3) -> bool:
	return _solid and not _dead and point != Vector3.ZERO and point.distance_to(_head_c()) < 0.22 * SIZE

func take_damage(amount: float, point: Vector3, _attacker: Node = null) -> void:
	# a shape of rain has nothing in it to hurt (blasts reach every body in
	# range by distance, not by a ray, so this has to say no as well)
	if _st == "wait":
		_roused = true
	if _dead or not _solid or _st == "break" or _st == "wait":
		return
	var head := is_head_point(point)
	if head:
		amount *= HEADSHOT * Main.head_mult()
		get_tree().call_group("game", "note_headshot")
	amount *= Main.mark_mult(self)   # SUNDER: struck by the anti-tank rifle in the last 30 s (main.gd)
	amount = Main.execute(amount, _hp, _full(), true, head)      # EXECUTIONER, on each bar
	Main.dealt(amount, _hp)
	_hp -= amount
	_hit_flash = 0.09
	get_tree().call_group("game", "boss_hp", clampf(_hp / _full(), 0.0, 1.0))
	if point != Vector3.ZERO and _splash_cd <= 0.0:
		_splash_cd = 0.05
		var face := (point - _chest_c()).normalized()
		Fx.impact(get_tree().current_scene, point, face, ICE_TINT, 0.55, false, false)
	if _hp <= 0.0:
		if _bar < 2:
			_break()
		else:
			_die()

# Main found him out of the world (a void, out of bounds): back onto the map.
func _vanish() -> void:
	if _dead:
		return
	_mv = {}
	_settled = false
	_settle(true)

# ---- each tick ----

func _physics_process(delta: float) -> void:
	if actor:
		delta *= Main.mine
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	delta *= Main.his                  # (REMEMBRANCE: he has it as you do)
	_let_come(delta)
	_t += delta
	_splash_cd = maxf(0.0, _splash_cd - delta)
	_summon_cd = maxf(0.0, _summon_cd - delta)
	if _hos != null:
		_ground_tick(delta)
	if _hit_flash > 0.0:
		_hit_flash -= delta
		_m_char.albedo_color = _char_col.lerp(Color(1.0, 1.0, 1.0), clampf(_hit_flash / 0.09, 0.0, 1.0) * 0.8)
	elif _m_char.albedo_color != _char_col:
		_m_char.albedo_color = _char_col
	match _st:
		"wait":
			_wait(delta)
		"drift":
			_drift(delta)
		"tell":
			_tell(delta)
		"act":
			_act(delta)
		"recover":
			if _atk == "sky":
				_spent()
			if _t >= float(RECOVER[_atk][_ph]):
				_end_attack()
		"break":
			_break_tick(delta)
		"dying":
			_dying(delta)
		"felled":
			_felled_tick(delta)
		"impaled":
			_impaled_tick(delta)
	# the body is redrawn in steps, never in between
	_pose_t -= delta
	_snap=move_toward(_snap,0.0,delta*3.65)
	if _pose_t <= 0.0:
		_pose_t = float(STEP[_ph]) * (0.6 if _st == "dying" else 1.0)
		_redraw()

# What is alive about him, running smooth while the body stutters: the knot in
# his chest beating (two beats and a rest; quicker risen, racing as he gathers
# to strike and as he dies), its light on the ribs from inside, the held rain
# turning round him; all of it the colour of his eyes, which is the colour of
# what he is about to do. While he is only a shape of rain it is dim: a light
# in the rain, where he is.
func _process(delta: float) -> void:
	if _heart == null:
		return
	delta *= Main.his if not actor else Main.mine      # (and a figure of him in it moves as you do)
	if _st == "gone":
		_shroud.emitting = false
		return
	var rate := 2.2 if _st == "tell" or _st == "dying" else 1.0
	if _st == "felled":
		rate = 0.55                    # (thrown down: slow, and failing)
	elif _st == "impaled":
		rate = 1.6 + 2.6 * _draw_k     # (racing, as the light comes)
	if _cry:
		rate = 3.2
	_beat += delta * (1.25 if _ph == 0 else 1.7) * rate
	var ph := fposmod(_beat, 1.0)
	var pulse := exp(-ph * 9.0) + (0.7 * exp(-(ph - 0.22) * 11.0) if ph >= 0.22 else 0.0)
	var k := (1.0 if _solid or _st == "dying" or _st == "felled" or _st == "impaled" or _st == "break" else 0.4) * _ember
	var grow := 1.0 + 2.5 * _draw_k       # (the ending: the light coming up out of the wound)
	var col: Color = _m_eye.albedo_color
	_m_core.albedo_color = col.lerp(Color(1.0, 1.0, 1.0), 0.35 * pulse)
	_heart.scale = HEART * (0.8 + 0.5 * pulse) * (0.7 + 0.3 * k) * grow
	if _cry:
		grow = 1.6
	_glow.scale = Vector3.ONE * (0.7 + 0.65 * pulse) * grow * grow
	_m_glow.albedo_color = Color(col, (0.3 + 0.55 * pulse) * k)
	_heart_light.light_color = col
	_heart_light.light_energy = (0.45 + 1.5 * pulse) * k * grow * grow
	_shroud.global_position = _chest_c()      # (round him kneeling or lying too; what is already hung stays where it was)
	_shroud.color = Color(col, 0.6 if _solid else 0.4)
	_shroud.gravity = Vector3(0.0, 0.5 if _bar < 2 else 2.4, 0.0)       # (risen, his rain goes up with all the rest)
	_shroud.emitting = _ember > 0.05

# Before the fight: hung where he was put, twitching, until the pod opens.
func _wait(_delta: float) -> void:
	if not _settled:
		_settle(_t > 6.0)          # (no navmesh by now: place him by the floor alone)
	if Main.enemies_held() or not _settled:
		return
	if _hos != null and not _vigil_over(_delta):
		return
	if Main.scenes() and not _intro_done:
		_intro_done = true     # (here, in the shape of rain, about to begin: the tree stops while Daybreak talks)
		Cutscene.play(get_tree(), Cutscene.rain_intro())
	if _hos != null:
		_set_hitbox(false)
		_ghost(true)
		global_position.y = _floor_under(global_position).y + HOVER
		_set_pose("float_c")
	_st = "drift"
	_t = 0.0
	_hold_t = 0.3
	_next_atk = randf_range(1.0, 1.6)

# ---- drifting: holding dead still, then darting across your view ----

func _drift(delta: float) -> void:
	if not _mv.is_empty():
		if _move(delta):
			# arrived: dead still, in some new way of hanging
			_hold_t = randf_range(HOLD[_ph].x, HOLD[_ph].y) * (0.18 if randf() < 0.2 else 1.0)   # (sometimes he goes again at once)
			_set_pose(["float", "float_b", "float_c"][randi() % 3])
		return
	_hold_t -= delta
	_next_atk -= delta
	if _bar == 2:
		_hail_t -= delta
	if _hold_t > 0.0:
		return
	if _next_atk <= 0.0:
		var a := _choose()
		if a != "":
			_begin(a)
			return
	if _dart():
		_set_pose("dart")
		Sfx.play_3d(self, _chest_c(), "rain_dart", 2.0, randf_range(0.9, 1.15))
	elif _hos != null and (_blind_t > LOST or not _hos.on_tiles(global_position, 0.3)):
		_come_out()
	else:
		_hold_t = 0.2

# Out of wherever that has left him (in at a doorway, up on what has come down,
# the wrong side of a wall from you) and back over the tiles, in sight of you if
# there is anywhere that is: as rain he goes through whatever is between.
func _come_out() -> void:
	var pp := _player.global_position
	var mid := Vector3(-pp.x, 0.0, -pp.z)
	mid = mid.normalized() if mid.length() > 2.0 else Vector3.BACK
	var best := Vector3.INF
	for i in 24:
		var p := _land(pp + mid.rotated(Vector3.UP, randf_range(-1.3, 1.3)) * randf_range(NEAR, FAR))
		if p == Vector3.INF:
			continue
		if _clear(p + Vector3.UP * (HOVER + 2.1), _player_c()):
			best = p
			break
		if best == Vector3.INF:
			best = p
	if best == Vector3.INF:
		best = _open_place()
	_go(best + Vector3.UP * HOVER, float(DART_SPEED[_ph]))
	_set_pose("dart")
	Sfx.play_3d(self, _chest_c(), "rain_dart", 2.0, randf_range(0.9, 1.15))

# He does not go in under what is on its way down: as far as the front of it, and no further.
func _not_under(p: Vector3) -> Vector3:
	if _hos == null:
		return p
	for i in 24:
		if not _hos.going(p):
			break
		p = p.move_toward(Vector3(0.0, p.y, 0.0), 0.6)
	return p

# There is always room for him here: before the statue, or behind it, whichever is your side of it.
func _open_place() -> Vector3:
	return _floor_under(Vector3(0.0, 2.0, 9.0 if _player.global_position.z >= 0.0 else -9.0))

# Somewhere else, across your line of sight from where he is: a long cut most
# of the time, a short hard jerk sometimes, always still in range of you and
# with you in sight, and never through a wall.
func _dart() -> bool:
	var pp := _player.global_position
	var me := global_position
	var away := me - pp
	away.y = 0.0
	if away.length() < 0.5:
		away = Vector3(1.0, 0.0, 0.0)
	var cur := away.length()
	var short := randf() < 0.25
	for i in 10:
		if i % 3 == 0:
			_side = -_side
		var to := Vector3.INF
		if short:
			var jerk := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized() * randf_range(1.2, 2.6)
			to = me + jerk
		else:
			var want := clampf(cur + randf_range(-4.0, 4.0), NEAR, FAR)
			if cur < NEAR or cur > FAR:
				want = randf_range(NEAR + 2.0, FAR - 4.0)
			to = pp + away.normalized().rotated(Vector3.UP, _side * randf_range(0.45, 1.5)) * want
		var p := _land(to)
		if p == Vector3.INF or Vector2(p.x - me.x, p.z - me.z).length() < 1.0:
			continue
		var at := p + Vector3.UP * HOVER
		if not (_hos != null and _blind_t > BLIND) and not _clear(me + Vector3.UP * 1.6, at + Vector3.UP * 1.6):
			continue
		if not _clear(at + Vector3.UP * 2.1, _player_c()):
			continue
		_go(at, float(DART_SPEED[_ph]))
		return true
	return false

# A straight line at one speed, starting at full speed and stopping dead.
func _go(to: Vector3, speed: float) -> void:
	var d := global_position.distance_to(to)
	_mv = {"from": global_position, "to": to, "t": 0.0, "len": maxf(d / speed, 0.04)}
	var dir := to - global_position
	dir.y = 0.0
	if dir.length() > 0.1 and _model != null:
		# thrown over toward where he is going, in his own frame
		var local := _model.global_transform.basis.inverse() * dir.normalized()
		_lean = Vector3(local.z * 0.45, 0.0, -local.x * 0.45)

func _move(delta: float) -> bool:
	_mv["t"] = float(_mv["t"]) + delta
	var u := clampf(float(_mv["t"]) / float(_mv["len"]), 0.0, 1.0)
	global_position = (_mv["from"] as Vector3).lerp(_mv["to"], u)
	if u >= 1.0:
		_mv = {}
		_lean = Vector3.ZERO
		return true
	return false

# ---- THE TWO OF YOU (ACT II, 2026-12-24, asked for: he "activates his own slowtime
# as you do, thus enabling you both to move freely while freezing the world around
# almost completely"; "rain can activate things as attacks, but theyll only movea
# small bit and wont go until its done"; as many as he likes) ----
# While REMEMBRANCE (remembrance.gd) has the world all but stopped he goes on at his
# own pace, Main.his: he darts, he tells, he strikes. What he makes is the
# world's, and hangs where he made it, aimed once, as he let go of it: his bolts,
# his ice, what he throws, the flood, his men, a building coming down. The two
# that are his own body landing on you are hung too (_hang): the drop and the
# lance leave their mark on the floor, and go off along it, one after another,
# as time comes back (_let_come). What is worked by the world's clock from end
# to end (the claw, the sky, the hail) he does not begin, and if he is at it as
# you do this, he hangs with it (`in_it`).
const HUNG_FIRST := 0.45           # s after it is over that the first of them goes
const HUNG_EVERY := 0.16
var _hung: Array = []              # [what it does, its marks on the floor]
var _hung_t := 0.0

func in_it() -> String:
	if _dead or _st in ["break", "dying", "felled", "impaled", "gone"]:
		return "down"
	if _st == "wait":
		return "no"
	return "held" if _st != "drift" and _atk in ["claw", "sky", "hail"] else "free"

func _stopped() -> bool:
	return Main.his > 4.0

# (its marks are taken out of `_marks`, which goes with the attack)
func _hang(what: Callable) -> void:
	_hung.append([what, _marks.duplicate()])
	_marks.clear()
	_hung_t = HUNG_FIRST

func _let_come(delta: float) -> void:
	if _hung.is_empty() or _stopped():
		return
	_hung_t -= delta
	if _hung_t > 0.0:
		return
	_hung_t = HUNG_EVERY
	var h: Array = _hung.pop_front()
	_unhang(h)
	(h[0] as Callable).call()

func _unhang(h: Array) -> void:
	for m in h[1]:
		if is_instance_valid(m):
			(m as Node).queue_free()

func _drop_hung() -> void:
	for h: Array in _hung:
		_unhang(h)
	_hung = []

# What next: the bolts most, the rest by turns; never the same twice running;
# his men only when there is room for them and it has been a while; and in
# the second phase, when it is time, the hail over everything else.
func _choose() -> String:
	if _bar == 1 and _point_cd <= 0.0 and _hide_t > HIDE_LONG:
		var in_way: int = _hos.inside(_player.global_position)
		if _hos.stands(in_way):
			_point = in_way
			return "point"          # (he knows which one you are in, in sight or not)
	if _bar == 2 and _over != null:
		if _over.call("is_shut") and not _stopped():
			return "sky"
		if _volley_cd <= 0.0 and float(_over.get("f")) < 0.93:
			_set = _hos.risen.pick(_player.global_position, -_player.global_basis.z)
			if _set >= 0:
				return "volley"        # (nor does he have to see you for that)
	if not _clear(_chest_c(), _player_c()):
		_hold_t = 0.0
		_next_atk = 0.05
		return ""                   # (out of sight of you: he darts to where he can see you first)
	if _bar == 2 and _hail_t <= 0.0 and _hos == null and not _stopped():
		return "hail"
	var dist := global_position.distance_to(_player.global_position)
	if _bar == 1:
		if _stopped():
			_claw_cd = maxf(_claw_cd, 0.5)       # (not that: THE TWO OF YOU)
		return _choose_gale(dist)
	var w := {"bolts": 3.0, "spear": 2.0, "slam": 2.0 if dist < 18.0 else 0.6, "barrage": 1.6}
	if _summon_cd <= 0.0 and _drowned() <= int(SUMMON_CAP[_ph]) - 2:
		w["summon"] = 1.5
	w.erase(_last_atk)
	var total := 0.0
	for k in w:
		total += float(w[k])
	var r := randf() * total
	for k in w:
		r -= float(w[k])
		if r <= 0.0:
			return k
	return "bolts"

# ---- the attacks ----

func _begin(a: String) -> void:
	_atk = a
	_last_atk = a if a != "hail" else _last_atk
	_st = "tell"
	_t = 0.0
	_sub = 0
	_hit_once = false
	_solidify()
	_m_eye.albedo_color = TELL_COL[a]
	match a:
		"slam":
			_target = _floor_under(_not_under(_player.global_position))
			_marks.append(_ring(_target, SLAM_R, Color(0.9, 0.95, 1.0, 0.7)))
			# up, for the drop (not into a ceiling)
			var room := _ceil_at(global_position) - global_position.y - 2.4 * SIZE
			global_position.y += clampf(room, 0.0, 2.4)
			_set_pose("slam_tell")
			Sfx.play_3d(self, _chest_c(), "rain_tell_slam", 5.0, 1.0)
		"spear":
			_aim_lane()
			_spear_k = 0.0
			_spear.visible = true
			_spear.scale = Vector3(1.0, 0.05, 1.0)
			_set_pose("spear_tell")
			Sfx.play_3d(self, _chest_c(), "rain_tell_spear", 5.0, 1.0)
		"barrage":
			var room := _ceil_at(global_position) - global_position.y - 2.4 * SIZE
			global_position.y += clampf(room, 0.0, 1.5)
			_set_pose("barrage_tell")
			for side in ["wr_r", "wr_l"]:
				var jet := _jet()
				_marks.append(jet)
				jet.set_meta("hand", side)
			Sfx.play_3d(self, _chest_c(), "rain_tell_barrage", 6.0, 1.0)
		"summon":
			_set_pose("summon_tell")
			_puddles = []
			for p in _summon_spots(int(SUMMON_N[_ph]) if _hos == null or _bar == 0 else GALE_MEN):
				var disc := _disc(p, 1.1, _m_puddle)
				disc.scale = Vector3(0.15, 1.0, 0.15)
				_marks.append(disc)
				_puddles.append([p, disc])
			Sfx.play_3d(self, _chest_c(), "rain_tell_summon", 6.0, 1.0)
		"bolts":
			_set_pose("bolts_tell")
			_orbs = []
			var n := int(BOLTS[_ph])
			for i in n:
				var o := MeshInstance3D.new()
				var sm := SphereMesh.new()
				Build.props(sm, {radius = 0.12, height = 0.24, radial_segments = 10, rings = 6})
				Build.props(o, {
					mesh = sm, material_override = _m_water,
					cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, visible = false,
				})
				_model.add_child(o)
				var a2 := lerpf(-1.15, 1.15, float(i) / maxf(float(n - 1), 1.0))
				o.position = Vector3(sin(a2) * 0.85, HIP_H + 1.55 + cos(a2) * 0.35, 0.1)
				_orbs.append(o)
			Sfx.play_3d(self, _chest_c(), "rain_tell_bolts", 5.0, 1.0)
		"hail":
			_hail_begin()
		"point", "hurl", "flood", "claw":
			_gale_begin(a)
		"volley", "sky":
			_risen_begin(a)

func _tell(delta: float) -> void:
	match _atk:
		"slam":
			_pulse_marks()
			if _t >= float(SLAM_TELL[_ph]):
				_st = "act"
				_t = 0.0
				_face_lock = true
				_target = _not_under(_target)
				_go(_target + Vector3.UP * HOVER, SLAM_SPEED)
				_set_pose("dart")
		"spear":
			# the lance grows down his arm in jerks
			_spear_k = minf(1.0, _spear_k + delta / maxf(_tell_time() * 0.75, 0.05))
			_pulse_marks()
			if _t >= _tell_time():
				_spear.scale = Vector3.ONE
				_st = "act"
				_t = 0.0
				_face_lock = true
				_go(_lane[1], SPEAR_SPEED)
				_set_pose("spear_rush")
				Sfx.play_3d(self, _chest_c(), "rain_lance", 2.0, randf_range(0.95, 1.05), 15.0)
				_rush_start()
		"barrage":
			_pulse_marks()
			if _t >= float(BARRAGE_TELL[_ph]):
				_barrage()
		"summon":
			for p in _puddles:
				var disc: Node3D = p[1]
				if is_instance_valid(disc):
					disc.scale = Vector3.ONE * clampf(_t / float(SUMMON_TELL[_ph]), 0.15, 1.0)
			if _t >= float(SUMMON_TELL[_ph]):
				_rise()
		"bolts":
			var shown := ceili(float(_orbs.size()) * clampf(_t / (float(BOLT_TELL[_ph]) * 0.7), 0.0, 1.0))
			for i in _orbs.size():
				(_orbs[i] as Node3D).visible = i < shown
			if _t >= float(BOLT_TELL[_ph]):
				for o in _orbs:
					(o as MeshInstance3D).material_override = _m_ice    # frozen
					(o as Node3D).visible = true
				_st = "act"
				_t = 0.0
				_bolt_i = 0
				_bolt_t = 0.0
				_set_pose("bolts_fire")
		"hail":
			_hail_tell(delta)
		"point", "hurl", "flood", "claw":
			_gale_tell(delta)
		"volley", "sky":
			_risen_tell(delta)

func _tell_time() -> float:
	if _atk == "spear":
		return SPEAR_RETELL if _sub > 0 else float(SPEAR_TELL[_ph])
	return float(TELLS.get(_atk, 0.5))

func _act(delta: float) -> void:
	match _atk:
		"slam":
			if _mv.is_empty() or _move(delta):
				_slam_hit()
		"spear":
			var before := global_position
			var done := _mv.is_empty() or _move(delta)
			if not _stopped():
				_spear_sweep(before, global_position)
			_rush_trail(before, global_position, delta)
			if done:
				_rush_end()
				if _stopped() and _lane.size() > 1:
					_hang(_lane_opens.bind(_lane[0], _lane[1]))
				if _ph == 1 and _sub == 0:
					# the second run: turned on you again at once
					_sub = 1
					_clear_marks()
					_aim_lane()
					_st = "tell"
					_t = 0.0
					_face_lock = false
					_hit_once = false
					_set_pose("spear_tell")
					Sfx.play_3d(self, _chest_c(), "rain_tell_spear", 4.0, 1.25)
				else:
					_recover()
		"barrage":
			if _t >= BARRAGE_CAST:
				_recover()
		"summon":
			if _t >= 0.5:
				_recover()
		"bolts":
			_bolt_t -= delta
			if _bolt_t <= 0.0 and _bolt_i < _orbs.size():
				_bolt_t = float(BOLT_GAP[_ph])
				_fire_bolt(_orbs[_bolt_i])
				_bolt_i += 1
			if _bolt_i >= _orbs.size() and _bolt_t <= 0.0:
				_recover()
		"hail":
			_recover()
		"point", "hurl", "flood", "claw":
			_gale_act(delta)
		"volley", "sky":
			_risen_act(delta)

func _recover() -> void:
	_st = "recover"
	_t = 0.0
	_face_lock = false
	if not _atk in ["slam", "hurl", "flood", "sky"]:
		_set_pose(["float", "float_c"][randi() % 2])    # (the slam stays down in its crouch, a throw hung out at the end of it)

func _end_attack() -> void:
	_clear_marks()
	if _atk == "spear":
		_shatter(_spear_tip())
		_spear.visible = false
	for o in _orbs:
		if is_instance_valid(o):
			(o as Node3D).queue_free()
	_orbs = []
	_ghost(true)
	_solid = false
	_set_hitbox(false)
	_m_eye.albedo_color = EYE
	_st = "drift"
	_t = 0.0
	_hold_t = 0.0                  # (and gone, at once)
	var gap: Vector2 = GAP_GALE if _hos != null and _bar > 0 else GAP[_ph]
	if _stopped():
		gap = GAP_GALE             # (he means to have as much of it up as he can)
	_next_atk = randf_range(gap.x, gap.y)
	if _atk == "hail":
		_hail_t = randf_range(HAIL_EVERY.x, HAIL_EVERY.y)
	if _atk == "sky":
		_vapour.emitting = true
		_topple_cd = maxf(_topple_cd, 2.5)
	if global_position.y > _floor_under(global_position).y + HOVER + 0.3:
		global_position.y = _floor_under(global_position).y + HOVER   # (down from wherever the attack left him)
	if _hos != null and not _hos.on_tiles(global_position, 0.3):
		_come_out()

# The slam: he lands on the ring.
func _slam_hit() -> void:
	_set_pose("slam_hit")
	global_position = _target + Vector3.UP * HOVER    # (the crouch takes him down to the floor)
	if _stopped():
		_hang(_slam_lands.bind(_target))
	else:
		_clear_marks()
		_slam_lands(_target)
	_recover()

func _slam_lands(_target: Vector3) -> void:
	var pl := _player
	var d := Vector2(pl.global_position.x - _target.x, pl.global_position.z - _target.z).length()
	var up := pl.global_position.y - _target.y
	if d < SLAM_R and up > -1.5 and up < SLAM_HIGH:
		var k := lerpf(1.0, 0.45, clampf((d - 1.5) / (SLAM_R - 1.5), 0.0, 1.0))
		_hurt(float(SLAM_DMG[_ph]) * k, _target)
		var out := pl.global_position - _target
		out.y = 0.0
		out = out.normalized() if out.length() > 0.05 else -pl.global_transform.basis.z
		if pl.has_method("launch"):
			pl.call("launch", out * 9.0 + Vector3.UP * 5.0)
	_shake(0.3, 30.0)
	_snap=1.0
	_splash(_target+Vector3.UP*.2,2.16)
	Strike.ground(get_tree().current_scene,_target,Color(.64,.76,.8,.39),1.52)
	_shockwave(_target + Vector3.UP * 0.1, SLAM_R * 1.18, 0.5, Color(0.85, 0.95, 1.0, 0.77))
	_spikes(_target, 14, 1.2, SLAM_R + 0.5)
	_shatter(_target + Vector3.UP * 0.3)
	Sfx.play_3d(self, _target, "rain_slam", 2.0, randf_range(0.95, 1.05), 12.0)

# The spear's line: from him through where you are and on past you, stopped
# short of any wall.
func _aim_lane() -> void:
	var me := global_position
	var dir := _player.global_position - me
	dir.y = 0.0
	var dist := dir.length()
	dir = dir.normalized() if dist > 0.1 else -_model.global_transform.basis.z
	var length := clampf(dist + 6.0, 8.0, 30.0)
	var from := me + Vector3.UP * 1.4
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * length, 1, _exclude())
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		length = maxf(2.0, from.distance_to(hit.position) - 1.0)
	if _hos != null:
		# (in at a doorway after you, but never on into a building that is up: there is nothing to stop him at the side of one)
		while length > 0.4 and _hos.inside(me + dir * length) >= 0 and (_hos.way_at(me + dir * length) < 0 or _hos.going(me + dir * length)):
			length = maxf(length - 0.6, 0.4)        # (stood in the doorway already, he has nowhere to go)
	_yaw = atan2(-dir.x, -dir.z)
	var a := _floor_under(me)
	var b := _floor_under(me + dir * length)
	var end := me + dir * length
	end.y = maxf(end.y, b.y + HOVER)       # (up onto whatever is at the far end of it, not into it)
	_lane = [me, end]
	_marks.append(_strip(a, b, SPEAR_REACH * 2.0, Color(0.5, 0.95, 1.0, 0.32)))   # (as wide as it cuts)
	_marks.append(_strip(a, b, 0.5, Color(0.5, 0.95, 1.0, 0.6)))

# A lance run while the world was stopped, as it comes back: the whole line of it at once.
func _lane_opens(a: Vector3, b: Vector3) -> void:
	_hit_once = false
	_spear_sweep(a, b)
	for i in 5:
		var at := a.lerp(b, (float(i) + 0.5) / 5.0)
		_shatter(at)
		_spikes(_floor_under(at), 5, 0.3, SPEAR_REACH)
	_shake(0.16, 30.0)
	Sfx.play_3d(self, a.lerp(b, 0.5), "rain_break", 4.0, 0.85, 14.0)

func _spear_sweep(a: Vector3, b: Vector3) -> void:
	if _hit_once:
		return
	# judged along the floor: how far you are off his line, at any height a
	# jump can take you (a lance a giant runs is not something you hop over)
	var pp := _player.global_position
	var flat := Geometry3D.get_closest_point_to_segment(Vector3(pp.x, 0.0, pp.z), Vector3(a.x, 0.0, a.z), Vector3(b.x, 0.0, b.z))
	var up := pp.y - (minf(a.y, b.y) - HOVER)
	var p := pp + Vector3.UP * 1.0
	var c := Vector3(flat.x, p.y, flat.z)
	if Vector2(pp.x - flat.x, pp.z - flat.z).length() < SPEAR_REACH and up > -1.5 and up < SPEAR_HIGH:
		_hit_once = true
		_hurt(float(SPEAR_DMG[_ph]), c)
		Sfx.play_3d(self, c, "rain_break")
		var side := p - c
		side.y = 0.0
		var run := b - a
		run.y = 0.0
		side = side.normalized() if side.length() > 0.05 else run.normalized().cross(Vector3.UP)
		if _player.has_method("launch"):
			_player.call("launch", side * 9.0 + run.normalized() * 6.0 + Vector3.UP * 3.5)
		_shake(0.22, 20.0)
		_shatter(c)

# The barrage: the jets drop away, and it all comes down round you as ice.
func _barrage() -> void:
	_clear_marks()
	_set_pose("barrage_cast")
	_st = "act"
	_t = 0.0
	var n := int(SHELLS[_ph])
	var pl := _player
	var lead := Vector3.ZERO
	if pl is CharacterBody3D:
		var v := (pl as CharacterBody3D).velocity
		lead = Vector3(v.x, 0.0, v.z) * float(SHELL_WARN[_ph]) * 0.5
	for i in n:
		var at := pl.global_position + lead + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * (0.0 if i == 0 else 1.8) if i < SHELL_AIMED else \
			pl.global_position + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized() * randf_range(2.5, 8.0)
		var t := _floor_under(at)
		var delay := float(i) * BARRAGE_CAST / float(n) / Main.his       # (all of it up over you, and hung)
		get_tree().create_timer(delay, false).timeout.connect(_shell.bind(t, float(SHELL_WARN[_ph]) + (0.05 * i if _stopped() else 0.0)))
	Sfx.play_3d(self, _chest_c(), "rain_cast", 2.0, 1.0, 16.0)

# One ice shell: a ring on the floor where it will land, and the ice coming
# down onto it out of the storm (or from under the ceiling, indoors). Its
# own nodes carry it, so it lands even if he is gone by then.
func _shell(t: Vector3, warn: float) -> void:
	var scene := get_tree().current_scene
	if scene == null or _game == null:
		return
	var mm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.5, 0.75, 1.0, 0.3),
	})
	var mark := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = SHELL_REACH, bottom_radius = SHELL_REACH, height = 0.05, radial_segments = 32,
		material = mm,
	})
	mark.mesh = cm
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(mark)
	mark.global_position = t + Vector3(0.0, 0.1, 0.0)
	mark.scale = Vector3(0.3, 1.0, 0.3)
	var mt := mark.create_tween()
	mt.tween_property(mark, "scale", Vector3.ONE, minf(0.3, warn * 0.3))
	mt.tween_property(mm, "albedo_color:a", 0.62, warn * 0.7)
	var shard := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	Build.props(sm, {
		top_radius = 0.28, bottom_radius = 0.0, height = 1.5, radial_segments = 6, rings = 1, material = _m_ice,
	})
	shard.mesh = sm
	shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(shard)
	var top := minf(_ceil_at(t) - 0.6, t.y + 26.0)
	shard.global_position = Vector3(t.x, top, t.z)
	var tw := shard.create_tween()
	tw.tween_property(shard, "global_position", t + Vector3.UP * 0.5, warn).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(Callable(_game, "artillery_impact").bind(t, SHELL_POWER, SHELL_REACH, ICE_TINT, 1.0, "rain_shard"))
	tw.tween_callback(Callable(self, "_shell_fx").bind(t))
	tw.tween_callback(mark.queue_free)
	tw.tween_callback(shard.queue_free)

# His men come up out of the puddles.
func _rise() -> void:
	_set_pose("summon_rise")
	_st = "act"
	_t = 0.0
	_summon_cd = float(SUMMON_CD[_ph]) / Main.BOSS_ADD_RATE
	for i in _puddles.size():
		var p: Vector3 = _puddles[i][0]
		var kind := "runner" if i % 3 == 2 else "rifle"   # (a runner in every three; every rifleman of his is an elite: main.spawn_add)
		get_tree().call_group("game", "spawn_add", p + Vector3.UP * 0.6, kind, true)
		_splash(p + Vector3.UP * 0.3, 1.6)
	Sfx.play_3d(self, _chest_c(), "rain_summon", 6.0, 1.0)

# Where his men come up: round you, eight to thirteen metres off, spread out,
# on your own floor, somewhere a man can stand (at the Hospital, out on the tiles).
func _summon_spots(n: int) -> Array:
	var out: Array = []
	var pp := _player.global_position
	var base := randf() * TAU
	for i in n:
		for tries in 12:
			var a := base + TAU * float(i) / float(n) + randf_range(-0.4, 0.4) * (1.0 + 0.6 * tries)
			var p := _land(pp + Vector3(cos(a), 0.0, sin(a)) * randf_range(8.0, 13.0))
			if p == Vector3.INF or absf(p.y - pp.y) > 3.0:
				continue
			if _hos != null and not (_hos.on_tiles(p, 3.2) and _hos.clear_of_stone(p, 0.6)):
				continue                       # (never in a building, or on what is left of one)
			var ok := true
			for q in out:
				if (q as Vector3).distance_to(p) < 4.0:
					ok = false
			if ok:
				out.append(p)
				break
	return out

# His own men alive now.
func _drowned() -> int:
	var n := 0
	for b in get_tree().get_nodes_in_group("drowned"):
		if is_instance_valid(b) and not bool(b.get("_dead")):
			n += 1
	return n

func _fire_bolt(o: Node3D) -> void:
	if not is_instance_valid(o):
		return
	var from := o.global_position
	var tgt := _player_c()
	if _player is CharacterBody3D:
		var v := (_player as CharacterBody3D).velocity
		tgt += Vector3(v.x, 0.0, v.z) * (from.distance_to(tgt) / BOLT_SPEED) * 0.6
	var spread := 0.012
	var dir := (tgt - from).normalized() + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))
	var p := Projectile.new()
	get_tree().current_scene.add_child(p)
	p.setup(from, dir.normalized(), self, float(BOLT_DMG[_ph]), BOLT_SPEED, PackedStringArray(["player"]), COL_ICE)
	Strike.spray(get_tree().current_scene,from,-dir,COL_ICE,.102,2.6,8)
	_snap=.68
	o.visible = false
	Sfx.play_3d(self, from, "rain_bolt", -1.0, randf_range(0.92, 1.1), 11.0)

# ---- HAILFALL (the second phase) ----

func _hail_begin() -> void:
	# up into the storm, somewhere he can see you from
	var pp := _player.global_position
	var away := global_position - pp
	away.y = 0.0
	if away.length() > 15.0 or away.length() < 8.0:
		var spot := _land(pp + away.normalized() * 11.0)
		if spot != Vector3.INF:
			global_position = spot + Vector3.UP * HOVER
	var roof := _ceil_at(global_position)
	global_position.y = minf(global_position.y + 3.5, roof - 3.0 * SIZE) if roof < INF else global_position.y + 3.5
	_set_pose("hail")
	# the ice over everything: just under any ceiling, else high over you
	var c_over := _ceil_at(pp)
	_target = Vector3(pp.x, minf(c_over - 0.3, pp.y + 11.0) if c_over < INF else pp.y + 11.0, pp.z)
	_ice = _ice_sheet(_target)
	_marks.append(_ice)
	# the gaps the rain leaves: round you, apart from each other
	_gaps = []
	var base := randf() * TAU
	for i in HAIL_GAPS:
		for tries in 8:
			var a := base + TAU * float(i) / float(HAIL_GAPS) + randf_range(-0.5, 0.5)
			var p := _land(pp + Vector3(cos(a), 0.0, sin(a)) * randf_range(6.0, 15.0))
			if p == Vector3.INF or absf(p.y - pp.y) > 3.0 or not _reachable(pp, p, 24.0):
				continue
			_gaps.append(p)
			break
	if _gaps.is_empty():
		_gaps.append(_floor_under(pp + Vector3(3.0, 0.0, 0.0)))   # (never none)
	for g in _gaps:
		_marks.append(_ring(g, HAIL_PATCH, Color(0.85, 0.97, 1.0, 0.8)))
		_marks.append(_column(g, HAIL_PATCH * 0.92, _target.y - g.y))
	if is_instance_valid(_rain):
		_rain.call("set_speed", 0.06, 1.4)         # the rain stops in the air: it is freezing
	Sfx.play_2d(self, "rain_hail_form", 4.0, 1.0)
	_shake(0.08, 99.0)

func _hail_tell(_delta: float) -> void:
	_pulse_marks()
	if is_instance_valid(_ice):
		var k := clampf(_t / HAIL_TELL, 0.0, 1.0)
		var step := floorf(k * 6.0) / 6.0       # it grows over you in jerks
		for s in _ice.get_children():
			if s is Node3D and s.has_meta("len"):
				(s as Node3D).scale = Vector3(1.0, maxf(step, 0.05), 1.0)
		var mat: StandardMaterial3D = _ice.get_meta("mat")
		mat.albedo_color.a = 0.15 + 0.55 * step
	if _t >= HAIL_TELL:
		_hail_fall()

func _hail_fall() -> void:
	var pp := _player.global_position
	var safe := false
	for g in _gaps:
		if Vector2(pp.x - g.x, pp.z - g.z).length() < HAIL_PATCH + 0.25 and absf(pp.y - g.y) < 3.0:
			safe = true
	if not safe:
		_hurt(HAIL_DMG, pp + Vector3.UP * 1.6)
	_shake(0.38, 99.0)
	Sfx.play_2d(self, "rain_sheet", 0.0, 1.0)
	# the whole sheet comes down in pieces
	var scene := get_tree().current_scene
	var shards := Fx._emitter(scene, Vector3(pp.x, _target.y - 0.4, pp.z), _ice_shard_mesh(), 320, maxf((_target.y - pp.y) / 22.0, 0.25) + 0.15)
	shards.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	shards.emission_box_extents = Vector3(20.0, 0.3, 20.0)
	shards.direction = Vector3.DOWN
	shards.spread = 6.0
	shards.gravity = Vector3(0.0, -30.0, 0.0)
	shards.initial_velocity_min = 16.0
	shards.initial_velocity_max = 24.0
	shards.particle_flag_align_y = true
	shards.scale_amount_min = 0.6
	shards.scale_amount_max = 1.4
	if is_instance_valid(_rain):
		_rain.call("set_speed", 1.0, 0.35)
		_rain.call("flash", 1.3)
	_clear_marks()
	_st = "act"
	_t = 0.0

# Can you get from here to there on foot, about this far?
func _reachable(a: Vector3, b: Vector3, most: float) -> bool:
	if not _nav_ready():
		return true
	var map := get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, a), b, true)
	if path.size() < 2:
		return false
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	return total <= most and path[path.size() - 1].distance_to(b) < 1.5

# ---- the first bar gone: he falls, lies there, gets up and screams ----

func _break() -> void:
	_ph = 1
	_bar = _bar + 1 if _hos != null else 2
	_st = "break"
	_t = 0.0
	_hp = 0.0
	_mv = {}
	_lean = Vector3.ZERO
	_clear_marks()
	_drop_hung()
	_spear.visible = false
	for o in _orbs:
		if is_instance_valid(o):
			(o as Node3D).queue_free()
	_orbs = []
	_set_hitbox(false)
	_solid = false
	_ghost(false)                   # (you see the body come down, but it can't be hurt)
	_m_eye.albedo_color = EYE
	_fall_v = 0.0
	_landed = false
	_break_marks = 0
	_face_lock = true
	get_tree().call_group("game", "flash_hitmarker", true)
	get_tree().call_group("game", "stop_music")
	if _hos != null:
		_let_all_go()
		if _bar == 1:
			_stumble()
		else:
			_cry_out()
		return
	_set_pose("dart")
	if is_instance_valid(_rain):
		_rain.call("set_strength", 0.12, 0.6)    # the rain all but stops

func _break_tick(delta: float) -> void:
	if _hos != null:
		_beat_tick(delta)
		return
	if not _landed:
		var floor_y := _floor_under(global_position).y
		_fall_v += 26.0 * delta
		global_position.y -= _fall_v * delta
		if global_position.y <= floor_y:
			global_position.y = floor_y
			_landed = true
			_t = 0.0
			_set_pose("fall")
			_splash(global_position + Vector3.UP * 0.2, 1.4)
			_shake(0.14, 30.0)
			Sfx.play_3d(self, global_position, "rain_fall", 7.0, 1.0)
		return
	if _break_marks == 0 and _t >= 2.2:
		_break_marks = 1
		_set_pose("scream")
	if _break_marks == 1 and _t >= 2.35:
		_break_marks = 2
		Sfx.play_2d(self, "rain_scream", 6.0, 1.0)
		_shake(0.45, 99.0)
		if is_instance_valid(_rain):
			_rain.call("set_upward", true)            # and the rain turns over
			_rain.call("set_strength", 1.0, 0.8)
			_rain.call("flash", 1.5)
		_new_bar()
	if _break_marks == 2 and _t >= 3.0:
		_break_marks = 3
		get_tree().call_group("game", "resume_music", THEME_HOT)
	if _break_marks == 3 and _t >= 4.8:
		_break_marks = 4
		_fight_on()

func _new_bar() -> void:
	get_tree().call_group("game", "boss_bar_init", NAMES[_bar])
	get_tree().call_group("game", "boss_hp", 0.0)
	var fill := create_tween()
	fill.tween_method(func(v: float) -> void: get_tree().call_group("game", "boss_hp", v), 0.0, 1.0, 2.2)

func _fight_on() -> void:
	_hp = _full()
	_face_lock = false
	_lean = Vector3.ZERO
	global_position.y = _floor_under(global_position).y + HOVER
	_ghost(true)
	_st = "drift"
	_t = 0.0
	_hold_t = 0.0
	_next_atk = 0.8
	_hail_t = 3.5                  # (and the hail, soon: that is what he is now)
	_set_pose("float_c")

# ==== his own ground (hospital.gd) ====

# Whatever he does there, all the time: the clocks, how long you have been in
# a doorway, and how much of the place should be down by now.
func _ground_tick(delta: float) -> void:
	_point_cd = maxf(0.0, _point_cd - delta)
	_flood_cd = maxf(0.0, _flood_cd - delta)
	_claw_cd = maxf(0.0, _claw_cd - delta)
	_hide_t = _hide_t + delta if _hos.inside(_player.global_position) >= 0 else maxf(0.0, _hide_t - delta * 2.0)
	if _st == "drift":
		_blind_t = 0.0 if _clear(_chest_c(), _player_c()) else _blind_t + delta
	if _bar == 1 and _st != "break":
		_hos.ruin_by(1.0 - _hp / _full())
	elif _bar == 0 and _st != "wait" and _hp < _full() * 0.5:
		_storm_to(2)                   # (the quiet rain sets in properly)
	elif _bar == 2 and _over != null and _st != "break" and not _dead:
		_risen_tick(delta)

# The map's weather to a state (weather.gd), there and then. (Never down by
# this: the lull has its own.)
var _storm_is := -1
func _storm_to(state: int) -> void:
	if _storm_is == state:
		return
	_storm_is = state
	for w in get_tree().get_nodes_in_group("storm"):
		if is_instance_valid(w) and int(w.get("state")) != state:
			w.call("step_up", state)

# At the statue, looking up at her, until you are near or have shot him; then
# he is looking at you. True once he has been for a moment.
func _vigil_over(delta: float) -> bool:
	_vigil += delta
	if _face_lock:
		var d := Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
		if not _roused and d > VIGIL_NEAR and _vigil < VIGIL_LATE:
			_t = 0.0
			return false
		_face_lock = false
		_t = 0.0
		_set_pose("float_c")
		Sfx.play_3d(self, _chest_c(), "rain_twitch", 4.0, 0.8, 14.0)
	return _t > 0.9

# ---- with the hospital in his hands ----

# In the gale: hunks if there are any, for choice, and if there are none a part
# of the place brought down for more.
func _choose_gale(dist: float) -> String:
	var n: int = _hos.wrecks(global_position).size()
	if _point_cd <= 0.0 and n == 0 and _hos.coming() == 0 and _hos.standing() > 0:
		_point = -1
		return "point"
	var w := {"bolts": 1.3, "spear": 1.1, "slam": 1.0 if dist < 18.0 else 0.3, "barrage": 0.8}
	if _summon_cd <= 0.0 and _drowned() <= GALE_MEN:
		w["summon"] = 1.3
	w.erase(_last_atk)
	if n > 0 and _hurls < 3:
		w["hurl"] = 5.0 if _last_atk != "hurl" else 2.6
	if n > 1 and _flood_cd <= 0.0 and dist > 6.0:
		w["flood"] = 2.6
	if _claw_cd <= 0.0 and dist > 5.0 and dist < 34.0:
		w["claw"] = 2.2
	var total := 0.0
	for k in w:
		total += float(w[k])
	var r := randf() * total
	for k: String in w:
		r -= float(w[k])
		if r <= 0.0:
			return k
	return "bolts"

func _gale_begin(a: String) -> void:
	_hurls = _hurls + 1 if a == "hurl" else 0
	match a:
		"point":
			if not _hos.stands(_point):
				_point = _hos.pick(_player.global_position, -_player.global_basis.z)
			_point_cd = POINT_CD
			_face_lock = true
			var to: Vector3 = _hos.mod_at(_point) - global_position
			_yaw = atan2(-to.x, -to.z)
			_set_pose("point")
			Sfx.play_3d(self, _chest_c(), "rain_tell_bolts", 5.0, 0.6)
		"hurl":
			_grab_hunks(2 if _hp < _full() * 0.5 else 1)
			_set_pose("lift_two" if _hunks.size() > 1 else "lift")
		"flood":
			_flood_cd = randf_range(FLOOD_CD.x, FLOOD_CD.y)
			_grab_hunks(2)
			for h in _hunks:
				h.set("_cover_to", 0.0)            # (the water comes over them once they are down)
			_set_pose("flood_tell")
		"claw":
			_claw_cd = randf_range(CLAW_CD.x, CLAW_CD.y)
			_set_pose("claw_tell")
			Sfx.play_3d(self, _chest_c(), "rain_draw", 6.0, 1.0, 16.0)

func _grab_hunks(n: int) -> void:
	_hunks = []
	_hunk_from = []
	_thrown = 0
	for h: Node3D in _hos.wrecks(global_position).slice(0, n):
		h.call("take", self)
		_hunks.append(h)
		_hunk_from.append(h.global_position)
		Sfx.play_3d(self, h.global_position, "rain_lift", 5.0, randf_range(0.92, 1.06), 18.0)
		_hos.ripple(h.global_position, 2.0)

# Where the i-th of what he holds hangs: over the hand on that side.
func _hunk_at(i: int) -> Vector3:
	var s := 1.0 if i == 0 else -1.0
	var out := 1.1 if _hunks.size() < 2 else 2.5
	var on := Vector3(global_position.x, _floor_under(global_position).y, global_position.z)
	return on + Basis(Vector3.UP, _yaw) * Vector3(s * out, HURL_HIGH + 0.25 * sin(_t * 3.0 + i), 0.4)

# ...and where the two of them stand for the flood.
func _flood_at(i: int) -> Vector3:
	var s := 1.0 if i == 0 else -1.0
	var on := Vector3(global_position.x, _floor_under(global_position).y, global_position.z)
	return on + Basis(Vector3.UP, _yaw) * Vector3(s * 3.0, 0.0, -3.4)

func _held_hunk(i: int) -> Node3D:
	return _hunks[i] as Node3D if i < _hunks.size() and is_instance_valid(_hunks[i]) and int(_hunks[i].get("st")) == 2 else null     # (2: HELD)

func _gale_tell(delta: float) -> void:
	match _atk:
		"point":
			# (it crackles off his finger the way it is going to go)
			_spark -= delta
			if _spark <= 0.0:
				_spark = 0.05
				var way: Vector3 = (_hos.mod_at(_point) - claw_from()).normalized()
				_hos.streamer(claw_from() + way * 0.35, claw_from() + way * lerpf(1.2, 11.0, _t / float(TELLS["point"])))
			if _t >= float(TELLS["point"]):
				_st = "act"
				_t = 0.0
				_strike_it()
		"hurl":
			# off the floor, over to him and up, the water shut round it
			var u := smoothstep(0.08, 0.78, _t)
			for i in _hunks.size():
				var h := _held_hunk(i)
				if h != null:
					h.call("carry", (_hunk_from[i] as Vector3).lerp(_hunk_at(i), u) + Vector3.UP * sin(PI * u) * 1.6, delta, 22.0, 1.1)
			if _t >= float(TELLS["hurl"]):
				_st = "act"
				_t = 0.0
				_throw_hunk()
		"flood":
			_flood_tell(delta)
		"claw":
			if randf() < delta * 22.0:
				Wet.burst(get_tree().current_scene, claw_from(), Vector3.DOWN + Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6)), 0.22)
			if _t >= float(TELLS["claw"]):
				_st = "act"
				_t = 0.0
				_set_pose("claw_out")
				_claw = Claw.new()
				_claw.call("reach", _hos, self, _player)
				_snap = 1.0
				_shake(0.16, 40.0)

func _flood_tell(delta: float) -> void:
	var before := _t - delta
	if _t < FLOOD_DOWN:
		var u := smoothstep(0.0, FLOOD_DOWN, _t)
		for i in _hunks.size():
			var h := _held_hunk(i)
			if h != null:
				var to := _flood_at(i) + Vector3.UP * float((h.get("half") as Vector3).y) * 0.9
				h.call("carry", (_hunk_from[i] as Vector3).lerp(to, u) + Vector3.UP * sin(PI * u) * 3.2, delta, 24.0, 0.9)
		return
	if before < FLOOD_DOWN:
		# down, both of them; from here the way it will go is fixed, and shown
		_face_lock = true
		_set_pose("flood_lift")
		_shake(0.2, 40.0)
		for i in _hunks.size():
			var h := _held_hunk(i)
			if h != null:
				h.set("_cover_to", 1.0)
				Sfx.play_3d(self, h.global_position, "hos_thud", 5.0, 0.9 + 0.12 * i, 18.0)
				_hos.ripple(h.global_position, 2.4)
				_splash(h.global_position - Vector3.UP * 0.8, 1.6)
		Sfx.play_3d(self, _chest_c(), "rain_lift", 5.0, 0.8, 18.0)
		var fwd := Basis(Vector3.UP, _yaw) * Vector3(0.0, 0.0, -1.0)
		var out := Basis(Vector3.UP, _yaw) * Vector3(1.0, 0.0, 0.0)
		var on := _floor_under(global_position) + Vector3.UP * float(_hos.get("level"))
		var far := 4.0
		while far < 80.0 and _hos.on_tiles(on + fwd * far, 0.5):
			far += 1.0
		for s: float in [-1.0, 1.0]:
			_marks.append(_strip(on + out * s * Flood.WIDE, on + out * s * Flood.WIDE + fwd * far, 0.4, Color(0.4, 1.0, 0.92, 0.6)))
	_pulse_marks()
	var k := smoothstep(FLOOD_DOWN + 0.12, float(TELLS["flood"]), _t)
	for i in _hunks.size():
		var h := _held_hunk(i)
		if h != null:
			h.call("carry", _flood_at(i) + Vector3.UP * (float((h.get("half") as Vector3).y) * 0.9 + 0.75 * k + 0.06 * sin(_t * 13.0 + i)), delta, 12.0, 0.35)
	if _t >= float(TELLS["flood"]):
		_st = "act"
		_t = 0.0
		_set_pose("flood_cast")
		_snap = 1.0
		_shake(0.3, 60.0)
		var list: Array = []
		for i in _hunks.size():
			if _held_hunk(i) != null:
				list.append(_hunks[i])
		Flood.new().run(_hos, global_position, global_position + Basis(Vector3.UP, _yaw) * Vector3(0.0, 0.0, -1.0), list)
		_hunks = []

func _gale_act(delta: float) -> void:
	match _atk:
		"point":
			if _t >= 0.35:
				_recover()
		"hurl":
			for i in range(_thrown, _hunks.size()):
				var h := _held_hunk(i)
				if h != null:
					h.call("carry", _hunk_at(i), delta, 14.0, 1.1)
			if _thrown < _hunks.size():
				if _t >= HURL_GAP:
					_t = 0.0
					_throw_hunk()
			elif _t >= 0.12:
				_recover()
		"flood":
			if _t >= 0.45:
				_recover()
		"claw":
			if not is_instance_valid(_claw) or bool(_claw.call("done")) or _t > 6.0:
				_recover()

# It goes at where you will be, flat and hard, and past you into whatever is
# behind (wreck.gd: neither you nor the tiles stop one).
func _throw_hunk() -> void:
	var h := _held_hunk(_thrown)
	_set_pose("hurl" if _thrown == 0 else "hurl_two")
	_thrown += 1
	_snap = 1.0
	if h == null:
		return
	var from := h.global_position
	var c := _player.global_position + Vector3.UP * 1.0
	var secs := from.distance_to(c) / HURL_SPEED
	if _player is CharacterBody3D:
		var v := (_player as CharacterBody3D).velocity
		c += Vector3(v.x, 0.0, v.z) * secs * HURL_LEAD
	h.call("fling", (c - from).normalized() * HURL_SPEED + Vector3.UP * 2.0 * secs)
	Sfx.play_3d(self, from, "rain_hurl", 5.0, randf_range(0.94, 1.06), 20.0)
	Wet.burst(get_tree().current_scene, from, (from - c).normalized() + Vector3.UP * 0.3, 1.4)
	_shake(0.14, 40.0)

# What he points at: struck out of the sky, and down it comes.
func _strike_it() -> void:
	var at: Vector3 = _hos.mod_at(_point)
	_hos.bolt(at)
	for w in get_tree().get_nodes_in_group("storm"):
		if is_instance_valid(w):
			w.call("_strike")
	Sfx.play_2d(self, "rain_point", 3.0, randf_range(0.94, 1.04))
	_shake(0.36, 99.0)
	_hos.bring_down(_point, 0.85, POINT_N)

# (rain_claw.gd) where it comes out of him; that it has you, or has done; and
# which way it is about to throw you.
func claw_from() -> Vector3:
	return (_j["wr_r"] as Node3D).global_position

func claw_has(on: bool) -> void:
	if _st == "act" and _atk == "claw":
		_set_pose("claw_up" if on else "claw_fling")

func claw_flings(at: Vector3) -> void:
	if _st == "act" and _atk == "claw":
		_set_pose("claw_fling")
		_snap = 1.0
		_shake(0.2, 60.0)
		var to := at - global_position
		_yaw = atan2(-to.x, -to.z)

# ---- risen, with all of it in pieces round you ----

# The sky over it beginning to freeze (rain_sky.gd), and all of it back up
# (hospital_risen.gd). `now`: it is simply so (a probe).
func _frost_over() -> void:
	_over = Dome.new()
	get_parent().add_child(_over)
	_over.call("set_up", _hos, _rain)

func _raise(now := false) -> void:
	if _over == null:
		_frost_over()
	_hos.rewind(now)
	_sky_from = 1.0
	_volley_cd = 2.2
	_topple_cd = 3.0

func _risen_tick(delta: float) -> void:
	_volley_cd = maxf(0.0, _volley_cd - delta)
	_topple_cd = maxf(0.0, _topple_cd - delta)
	var left := _hp / _full()
	if str(_over.get("st")) == "freeze":
		_over.call("least", (_sky_from - left) / SKY_BY)       # (the more he is hurt the faster it closes)
	else:
		_sky_from = left
	if _atk == "sky" and _st != "drift":
		_close_t = 0.0                 # (one thing over your head at a time; and after it he has nothing left to do it with)
		return
	var near: Array = _hos.risen.too_close(_player.global_position)
	_close_t = _close_t + delta if not near.is_empty() else maxf(0.0, _close_t - delta * 2.0)
	if _close_t < TOPPLE_AFTER or _topple_cd > 0.0 or near.is_empty():
		return
	_topple_cd = randf_range(TOPPLE_CD.x, TOPPLE_CD.y)
	_hos.risen.topple(near[0], near[1], near[2])
	if _st == "drift":
		# (an arm out at it, whatever he was about to do)
		var to := _player.global_position - global_position
		_yaw = atan2(-to.x, -to.z)
		_mv = {}
		_set_pose("point")
		_hold_t = maxf(_hold_t, 0.55)

func _risen_begin(a: String) -> void:
	match a:
		"volley":
			_volley_cd = randf_range(VOLLEY_CD.x, VOLLEY_CD.y) * (0.66 if _hp < _full() * 0.5 else 1.0)
			_goes = _hos.risen.volley(_set)
			_set_pose("flood_lift")
			_shake(0.12, 60.0)
		"sky":
			_go(SKY_AT, 26.0)
			_set_pose("cry")
			Sfx.play_2d(self, "rain_hail_form", 4.0, 0.86)
			_shake(0.1, 99.0)

func _risen_tell(delta: float) -> void:
	if not _mv.is_empty():
		_move(delta)
	match _atk:
		"volley":
			if _t >= _goes.x:
				_st = "act"
				_t = 0.0
				_set_pose("flood_cast")
				_snap = 1.0
		"sky":
			if _t >= float(TELLS["sky"]):
				_st = "act"
				_t = 0.0
				_goes.y = _over.call("fall")
				_sub = -1

func _risen_act(delta: float) -> void:
	match _atk:
		"volley":
			# (each lot of it thrown, not let go of)
			if _t >= 0.34 * (_sub + 1):
				_sub += 1
				_set_pose(["flood_cast", "hurl", "hurl_two"][_sub % 3])
				_snap = 1.0
			if _t >= _goes.y - _goes.x:
				_recover()
		"sky":
			var i := int(_t / Dome.EVERY)
			var down := _t - i * Dome.EVERY >= Dome.LURCH * 0.86
			if _sub < 100 and i < 4 and _sub != i * 2 + int(down):
				_sub = i * 2 + int(down)
				_set_pose("flood_cast" if down else "cry")      # (up for it, and down with it)
				_snap = 1.0
			if _t < _goes.y + 0.1:
				return
			if _sub < 100:
				# nothing left in him: he comes down like something dropped
				_sub = 100
				var way := _player.global_position - SKY_AT
				way.y = 0.0
				var at := SKY_AT + (way.normalized() if way.length() > 0.5 else Vector3.BACK) * SPENT_AT
				for tries in 8:
					if _hos.on_tiles(at, 2.0) and _hos.clear_of_stone(at, 0.8):
						break
					at = SKY_AT + (at - SKY_AT).rotated(Vector3.UP, 0.4)
				_set_pose("dart")
				_go(Vector3(at.x, _floor_under(Vector3(at.x, 2.0, at.z)).y + HOVER, at.z), 20.0)
				_lean = Vector3.ZERO
			elif _move(delta):
				_down("kneel_slump", 1.2)
				_m_eye.albedo_color = EYE
				_recover()

# On his knees after it: swaying there, and at the end of it his head comes up.
func _spent() -> void:
	_vapour.emitting = false          # (there is no air for it to hang in)
	var want := "kneel_look" if _t > 3.7 else ("kneel_slump_b" if fmod(_t, 2.2) > 1.1 else "kneel_slump")
	if _pose != want:
		_set_pose(want)

# He is struck out of whatever he was doing: what he held falls.
func _let_all_go() -> void:
	for i in _hunks.size():
		var h := _held_hunk(i)
		if h != null:
			h.call("let_fall")
	_hunks = []
	if is_instance_valid(_claw):
		_claw.call("abort")
	_claw = null

# His men go down with him.
func _men_fall() -> void:
	for b in get_tree().get_nodes_in_group("drowned"):
		if is_instance_valid(b) and not bool(b.get("_dead")) and b.has_method("take_damage"):
			b.take_damage(float(b.get("_hp")) + 1.0, (b as Node3D).global_position + Vector3.UP)

# ---- between his bars ----

func _beat_tick(delta: float) -> void:
	if not _mv.is_empty():
		_move(delta)
	if _cry:
		_cry_tick(delta)
	if _fall_v >= 0.0 and not _landed and _bar == 2 and not _cry:
		_drop_tick(delta)
		return
	while not _beats.is_empty() and _t >= float(_beats[0][0]):
		var what: Variant = (_beats.pop_front() as Array)[1]
		if what is String:
			_set_pose(what)
		else:
			(what as Callable).call()

# Thrown a step, on his feet, one hand out for something that isn't there.
func _step(pose: String, by: Vector3) -> void:
	_set_pose(pose)
	var to := global_position + by
	to.y = _floor_under(to).y
	if _hos.on_tiles(to, 1.5) and _hos.clear_of_stone(to, 0.7):
		_go(to, 8.0)
	_hos.ripple(to, 1.4)
	_splash(to + Vector3.UP * 0.1, 0.7)
	Sfx.play_3d(self, _chest_c(), "rain_stagger", 6.0, randf_range(0.9, 1.1), 16.0)

func _down(pose: String, how: float) -> void:
	_set_pose(pose)
	_mv = {}
	_lean = Vector3.ZERO
	_hos.ripple(global_position, 1.8 * how)
	_splash(global_position + Vector3.UP * 0.2, how)
	_shake(0.1 * how, 30.0)
	Sfx.play_3d(self, global_position, "rain_fall", 2.0 + 4.0 * how, randf_range(0.95, 1.1), 14.0)

# The first bar gone. He stumbles; goes down; struggles there on his hands;
# gets to his knees, and looks at you, and screams; and THEN the storm.
func _stumble() -> void:
	_men_fall()
	global_position.y = _floor_under(global_position).y
	_landed = true
	var away := global_position - _player.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.2 else Vector3.BACK
	var across := away.cross(Vector3.UP)
	_face_lock = false
	_beats = [
		[0.02, func() -> void: _step("stagger_a", away * 1.4)],
		[0.5, func() -> void: _step("stagger_b", across * 1.0 - away * 0.4)],
		[0.98, func() -> void: _step("stagger_a", away * 1.1 - across * 0.6)],
		[1.4, func() -> void: _step("stagger_b", -across * 0.8)],
		[1.85, func() -> void:
			_face_lock = true
			_down("struggle_b", 1.0)],
		[2.6, "struggle_a"],
		[3.0, func() -> void: _down("fall", 0.8)],
		[3.8, "struggle_a"],
		[4.3, func() -> void:
			_set_pose("struggle_b")
			Sfx.play_3d(self, _chest_c(), "rain_stagger", 6.0, 0.8, 16.0)],
		[5.0, func() -> void: _down("struggle_a", 0.6)],
		[5.5, "struggle_b"],
		[6.1, func() -> void:
			_face_lock = false
			_set_pose("kneel_slump")],
		[6.7, "kneel_slump_b"],
		[7.2, "kneel_look"],
		[8.0, func() -> void:
			_set_pose("scream")
			Sfx.play_2d(self, "rain_scream", 6.0, 0.94)
			_shake(0.45, 99.0)],
		[8.7, _gale_in],
		[9.3, func() -> void: get_tree().call_group("game", "resume_music", THEME_GALE)],
		[9.7, func() -> void:
			_point = _hos.pick(_player.global_position, -_player.global_basis.z)
			_hos.bolt(_hos.mod_at(_point))
			Sfx.play_2d(self, "rain_point", 2.0, 0.9)
			_hos.bring_down(_point, 1.1, POINT_N)],
		[10.9, func() -> void:
			_fight_on()
			_next_atk = 1.4
			_point_cd = 6.0],
	]

func _gale_in() -> void:
	_storm_to(4)
	_hos.storm_on()
	Sfx.play_2d(self, "rain_point", 5.0, 0.8)
	_shake(0.5, 99.0)
	_splash(global_position + Vector3.UP * 0.3, 2.6)
	_shockwave(_floor_under(global_position) + Vector3.UP * (float(_hos.get("level")) + 0.05), 26.0, 0.9, Color(0.75, 0.85, 0.95, 0.8))
	_player.call("blast_push", (_player.global_position - global_position).normalized() * 9.0 + Vector3.UP * 3.0)
	for i in 6:
		_hos.ripple(global_position, 3.0)
	_new_bar()

# The second bar gone: up into the storm he goes, crying out, and everything
# still standing comes down round the two of you while he does.
func _cry_out() -> void:
	_men_fall()
	_cry = true
	_bolt_in = 0.0
	_m_eye.albedo_color = Color(1.0, 1.0, 1.0)
	_set_pose("cry")
	Sfx.play_2d(get_tree().current_scene, "rain_cry", 8.0, 1.0)
	_hos.last_fall(4.5, global_position)
	_beats = [[5.1, _cut_dead]]

func _cry_tick(delta: float) -> void:
	var top := _floor_under(global_position).y + 3.6
	global_position.y = move_toward(global_position.y, top, delta * 3.2)
	_shake(0.16 + 0.1 * absf(sin(_t * 7.0)), 99.0)
	_bolt_in -= delta
	if _bolt_in <= 0.0:
		_bolt_in = randf_range(0.28, 0.6)
		var a := randf() * TAU
		_hos.bolt(Vector3(cos(a) * 36.0, randf_range(8.0, 26.0), sin(a) * 32.0))
		for w in get_tree().get_nodes_in_group("storm"):
			if is_instance_valid(w):
				w.call("_strike")

# Cut off in the middle of it. He drops out of the air like the first time
# anything died here.
func _cut_dead() -> void:
	_cry = false
	_landed = false
	_fall_v = 0.0
	_ember = 0.0
	_m_eye.albedo_color = Color(0.03, 0.03, 0.04)
	_beats = []
	_set_pose("dart")

func _drop_tick(delta: float) -> void:
	var on := _floor_under(global_position).y
	_fall_v += 26.0 * delta
	global_position.y -= _fall_v * delta
	if global_position.y > on:
		return
	global_position.y = on
	_landed = true
	_t = 0.0
	_hos.ripple(global_position, 3.0)
	_down("fall", 1.6)
	_shake(0.3, 60.0)
	_hush()

# And that is that: the gale lies down, the water goes still, the bar goes,
# and after a moment the game says what it always says. He does not move for a
# good while. Then the first of the water leaves the ground.
func _hush() -> void:
	_storm_to(0)
	_hos.lull(3.0)
	get_tree().call_group("game", "boss_bar_hide")
	_beats = [
		[1.9, func() -> void: get_tree().call_group("game", "rain_feint", true)],
		[6.6, func() -> void:
			_hos.turn_up()
			_rain = Downpour.new()
			get_parent().add_child(_rain)
			_rain.call("set_upward", true)
			_rain.call("set_strength", 0.16, 1.4)],
		[7.9, func() -> void:
			_ember = 0.5
			_m_eye.albedo_color = EYE
			_set_pose("struggle_a")
			Sfx.play_3d(self, _chest_c(), "rain_twitch", 6.0, 0.7, 20.0)],
		[8.5, "fall"],
		[8.75, "struggle_b"],
		[8.9, _frost_over],               # (made a beat ahead of the scream: both at once were a frame you could see)
		[9.1, func() -> void:
			_face_lock = false
			_ember = 1.0
			_set_pose("kneel_slump")],
		[9.6, "kneel_look"],
		[10.1, func() -> void:
			_set_pose("scream")
			Sfx.play_2d(self, "rain_scream", 6.0, 1.0)
			_shake(0.45, 99.0)
			_rain.call("set_strength", 1.0, 0.8)
			_rain.call("flash", 1.5)
			get_tree().call_group("game", "rain_feint", false)
			_new_bar()
			_raise()],
		[10.8, func() -> void: get_tree().call_group("game", "resume_music", THEME_HOT)],
		[11.3, func() -> void:
			# (up off the ground, and it goes up round him)
			_set_pose("cry")
			_go(global_position + Vector3.UP * 2.8, 1.5)],
		[14.6, _fight_on],
	]

# ---- the last bar gone ----

func _die() -> void:
	_dead = true
	_st = "dying"
	_t = 0.0
	_mv = {}
	_clear_marks()
	_drop_hung()
	_spear.visible = false
	for o in _orbs:
		if is_instance_valid(o):
			(o as Node3D).queue_free()
	_orbs = []
	_set_hitbox(false)
	_solid = false
	_ghost(false)
	_face_lock = true
	_set_pose("hail")
	if _over != null:
		# he has no hold on any of it now
		_over.call("let_go")
		_hos.risen.let_go(2.6)
	get_tree().call_group("game", "flash_hitmarker", true)
	Sfx.play_2d(get_tree().current_scene, "rain_death", 6.0, 1.0)   # (the level carries it: his body goes before it ends)

func _dying(_delta: float) -> void:
	# seizing in the air; then he comes apart into water where he is, and is
	# thrown down out of the sky at the place it ends (main.gd ending_spot),
	# face down, broken, trying to get up (_felled_tick)
	if _t < 1.1:
		global_position.y += 0.25 * get_physics_process_delta_time()
		return
	_splash(_chest_c(), 2.6)
	_shake(0.25, 40.0)
	if is_instance_valid(_rain):
		_rain.call("flash", 1.2)
		_rain.call("set_strength", 0.4, 1.5)        # (it eases, and goes on: he is still here)
	_men_fall()
	get_tree().call_group("game", "stop_music")
	get_tree().call_group("game", "boss_bar_hide")
	_end_at = _floor_under(global_position)
	if _game != null and _game.has_method("ending_spot"):
		_end_at = _game.call("ending_spot", global_position)
	if _hos != null:
		# (nothing lying where he comes down, or in the way of walking to him)
		_hos.clear_lane(_game.call("ending_from", _end_at, _player.global_position if is_instance_valid(_player) else _end_at) if _game != null and _game.has_method("ending_from") else _end_at, _end_at, 3.4)
	global_position = _end_at + Vector3.UP * FELL_FROM
	var to := _player.global_position - _end_at
	to.y = 0.0
	if to.length() > 0.1:
		_yaw = atan2(-to.x, -to.z)                 # (he lands with his head toward you)
	_st = "felled"
	_t = 0.0
	_fall_v = 0.0
	_landed = false
	_kneel = false
	_struggle_i = 0
	_set_pose("dart")

# ---- the end (2026-11-17, asked for: the ending of the story's first run) ----
# Thrown down at the place it ends, he lies on his face and tries to get up,
# over and over: up on his arms, onto his hands and knees, down again. The
# ending (ending.gd, main.gd rain_felled) has him as far as his knees as you
# come, his head up at the blade, and then the blade in him: he is thrown up
# straight, then folds forward onto it and onto you, as the two of you are
# drawn together (draw_in).
const FELL_FROM := 6.0              # how far over the place he is thrown down from
const STRUGGLE := [["fall", 1.0, 1.5], ["struggle_a", 0.5, 0.9], ["fall", 0.35, 0.7], ["struggle_a", 0.4, 0.8],
	["struggle_b", 0.6, 1.1], ["fall", 0.5, 0.9]]   # (pose, shortest and longest hold)
var _end_at := Vector3.ZERO
var _kneel := false
var _struggle_i := 0
var _struggle_t := 0.0
var _draw_k := 0.0                  # how far he has been drawn onto the blade (0 to 1)

func _felled_tick(delta: float) -> void:
	if not _landed:
		_fall_v += 26.0 * delta
		global_position.y -= _fall_v * delta
		if global_position.y <= _end_at.y:
			global_position.y = _end_at.y
			_landed = true
			_t = 0.0
			_set_pose("fall")
			_splash(global_position + Vector3.UP * 0.2, 1.8)
			_shake(0.3, 60.0)
			Sfx.play_3d(self, global_position, "rain_fall", 8.0, 0.9)
			_struggle_t = randf_range(1.0, 1.5)
			get_tree().call_group("game", "rain_felled", self)
		return
	_struggle_t -= delta
	if _struggle_t > 0.0:
		return
	if _kneel:
		# up off the sand as far as his knees, swaying there, facing you
		match _pose:
			"fall", "struggle_a":
				_set_pose("struggle_b")
				_struggle_t = 0.45
			"struggle_b":
				_set_pose("kneel_slump")
				_face_lock = false
				_struggle_t = randf_range(0.5, 0.9)
			"kneel_look":
				_struggle_t = 9.0                  # (held: he has seen it)
			_:
				_set_pose("kneel_slump_b" if _pose == "kneel_slump" else "kneel_slump")
				_struggle_t = randf_range(0.5, 1.1)
		return
	# down: up on his arms, onto his hands and knees, and down again
	_struggle_i = (_struggle_i + 1) % STRUGGLE.size()
	var s: Array = STRUGGLE[_struggle_i]
	_set_pose(s[0])
	_struggle_t = randf_range(float(s[1]), float(s[2]))
	if s[0] == "fall":
		_splash(_chest_c(), 0.6)
		Sfx.play_3d(self, global_position, "rain_fall", -3.0, randf_range(1.1, 1.3))

# The blade in him: thrown up straight on it, then, as the two of you are drawn
# together, folding forward onto it and onto you, in stops and starts.
func _impaled_tick(delta: float) -> void:
	_struggle_t -= delta
	_lean.x = -0.12 * _draw_k              # (onto it: toward you, his chest still on the blade)
	if _struggle_t <= 0.0:
		_struggle_t = randf_range(0.14, 0.32) * (1.0 - 0.5 * _draw_k)
		_set_pose("impaled_b" if randf() < 0.25 + 0.7 * _draw_k else "impaled")

# Up onto his knees, facing you (the ending, as you come).
func rise_to_knees() -> void:
	_kneel = true
	_struggle_t = minf(_struggle_t, 0.15)

# His head comes up to you and the blade (held until he is struck).
func look_up() -> void:
	_kneel = true
	_face_lock = false
	_set_pose("kneel_look")
	_struggle_t = 9.0

# The blade goes in.
func impale() -> void:
	_st = "impaled"
	_t = 0.0
	_face_lock = true
	_struggle_t = 0.35
	_set_pose("impaled")
	_m_eye.albedo_color = Color(0.55, 0.85, 1.0)   # (the blade's blue, in him)
	_hit_flash = 0.12
	_splash(_chest_c(), 1.4)

# How far the two of you have been drawn together (0 to 1): he folds onto it.
func draw_in(k: float) -> void:
	_draw_k = clampf(k, 0.0, 1.0)

# Where the blade goes: the knot in his chest.
func heart_at() -> Vector3:
	return _heart.global_position if _heart != null else _chest_c()

# ---- the body: his poses, drawn in steps ----

# What hangs off him, and what it hangs from: thrown into a new pose, these
# are left behind by it for a frame, then swing.
const LIMP := {"el_r": "sh_r", "el_l": "sh_l", "wr_r": "sh_r", "wr_l": "sh_l", "kn_r": "hip_r", "kn_l": "hip_l",
	"an_r": "hip_r", "an_l": "hip_l", "head": "chest", "jaw": "neck"}
const FIT := [0.012, 0.03]         # the chance, each redraw between attacks, that he convulses ([phase 1, phase 2])
const HEART := Vector3(0.034, 0.044, 0.028)   # the knot in his chest, at rest
const LOOK := 0.06                 # ...and that, hung as he is, his head snaps round onto you

# A pose as every joint's turn.
func _pose_rots(name: String) -> Dictionary:
	var p: Dictionary = POSES[name]
	var legs: Dictionary = {"kneel": KNEEL_LEGS, "sit": SIT_LEGS, "stand": STAND_LEGS}.get(p.get("legs", ""), FLOAT_LEGS)
	var out := {}
	for k in JOINTS:
		out[k] = p.get(k, legs.get(k, Vector3.ZERO))
	return out

func _set_pose(name: String) -> void:
	if _pose != name:
		# thrown into it (2026-11-15): for one frame the trunk and the roots
		# of the limbs are flung past where they are going and what hangs off
		# them has not left yet; then he is in the pose, and the hands, the
		# feet, the head are still swinging from it. Nothing in him moves
		# itself: he is a dead weight on the end of something that does.
		_from = _pose_rots(_pose)
		var to := _pose_rots(name)
		_whip = 1
		for k: String in LIMP:
			var d: Vector3 = (_from[LIMP[k]] as Vector3) - (to[LIMP[k]] as Vector3)
			var w := 0.16 if k.begins_with("el") or k.begins_with("kn") else 0.3
			_limp[k] = Vector3(clampf(d.x * w, -0.8, 0.8), 0.0, clampf(d.z * w, -0.6, 0.6))
		_pose = name
		_pose_t = 0.0                  # (at once)

func _redraw() -> void:
	var p: Dictionary = POSES[_pose]
	var rots := _pose_rots(_pose)
	for k in JOINTS:
		var r: Vector3 = rots[k]
		if _whip > 0 and _from.has(k):
			r = (_from[k] as Vector3).lerp(r, 0.3 if LIMP.has(k) else 1.28)   # (the frame he is thrown in)
		elif _limp.has(k):
			r += _limp[k]
		(_j[k] as Node3D).rotation = r
	if _whip > 0:
		_whip -= 1
	else:
		for k: String in _limp.keys():
			var l: Vector3 = -(_limp[k] as Vector3) * 0.55          # back the other way, less
			if l.length() < 0.03:
				_limp.erase(k)
			else:
				_limp[k] = l
	(_j["pelvis"] as Node3D).position.y = HIP_H + float(p.get("y", 0.0))
	if _cry:
		for k in JOINTS:
			(_j[k] as Node3D).rotation += Vector3(randf_range(-0.22, 0.22), randf_range(-0.14, 0.14), randf_range(-0.2, 0.2))
	elif _st == "dying":
		# a seizure: everything at once, every redraw
		for k in JOINTS:
			(_j[k] as Node3D).rotation += Vector3(randf_range(-0.7, 0.7), randf_range(-0.4, 0.4), randf_range(-0.6, 0.6))
	elif _st == "impaled":
		# the blade in him: everything in him jerking, more as he is drawn in
		for k in JOINTS:
			if randf() < 0.5:
				(_j[k] as Node3D).rotation += Vector3(randf_range(-0.2, 0.2), randf_range(-0.12, 0.12), randf_range(-0.18, 0.18)) * (1.0 + _draw_k)
	elif _st == "wait" and _hos != null:
		pass                           # (at the statue: not a thing in him moves)
	elif not ((_st == "break" or _st == "felled") and _pose == "fall") or (randf() < 0.08 and _ember > 0.0):
		# something in him jerks out of the pose for a frame
		if randf() < float(TWITCH[_ph]):
			for i in (1 if randf() < 0.6 else 2):
				var k: String = TWITCHY[randi() % TWITCHY.size()]
				(_j[k] as Node3D).rotation += Vector3(randf_range(-0.55, 0.55), randf_range(-0.3, 0.3), randf_range(-0.45, 0.45))
	if _st == "drift" or (_st == "wait" and _hos == null) or _st == "recover":
		if _fit > 0:
			# a convulsion: most of him at once, the head thrown back, for a few frames
			_fit -= 1
			for k in JOINTS:
				if randf() < 0.55:
					(_j[k] as Node3D).rotation += Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.3), randf_range(-0.5, 0.5))
			(_j["head"] as Node3D).rotation.x += 0.5
			(_j["jaw"] as Node3D).rotation.x = -0.7
		elif randf() < float(FIT[_ph]):
			_fit = 2 + randi() % 2
		if _look > 0:
			# hung as he is, the head round onto you, straight, the jaw dropped
			_look -= 1
			(_j["neck"] as Node3D).rotation = Vector3(0.12, 0.0, 0.0)
			(_j["head"] as Node3D).rotation = Vector3(0.1, 0.0, 0.0)
			(_j["jaw"] as Node3D).rotation = Vector3(-0.55, 0.0, 0.0)
		elif _st == "drift" and _fit == 0 and (_pose == "float" or _pose == "float_b") and randf() < LOOK:
			_look = 2
	# Hold the recognisable stop-motion cadence. Load the rib cage on
	# the tell and let the loose jaw and wrists follow through on release.
	if _st=="tell":
		var span:=_tell_time()
		match _atk:
			"slam": span=SLAM_TELL[_ph]
			"summon": span=SUMMON_TELL[_ph]
			"bolts": span=BOLT_TELL[_ph]
			"barrage": span=BARRAGE_TELL[_ph]
			"hail": span=HAIL_TELL
		var drawn:=smoothstep(0.0,.87,_t/span)
		(_j["chest"] as Node3D).rotation.x+=.092*drawn
		(_j["head"] as Node3D).rotation.x-=.14*drawn
		(_j["jaw"] as Node3D).rotation.x-=.32*drawn
		(_j["wr_l"] as Node3D).rotation.z-=.25*drawn
		if _atk!="spear":(_j["wr_r"] as Node3D).rotation.z+=.25*drawn
	elif _snap>0.0 and _st in ["act","recover"]:
		(_j["neck"] as Node3D).rotation.x+=.28*_snap
		(_j["jaw"] as Node3D).rotation.x-=.22*_snap
		(_j["wr_l"] as Node3D).rotation.z+=.36*_snap
	_model.position = Vector3(randf_range(-0.14, 0.14), 0.0, randf_range(-0.1, 0.1)) if randf() < 0.05 else Vector3.ZERO
	# he hangs off the floor (or doesn't: kneeling, crouched, lying)
	_model.position.y = (float(p.get("hov", HOVER)) - HOVER) if not (_st == "break" or _st == "felled" or _st == "impaled") else 0.0
	# turned on you, snapped (the run and the fall keep their own heading)
	if not _face_lock:
		var to := _player.global_position - global_position if _player != null else Vector3.FORWARD
		to.y = 0.0
		if to.length() > 0.1:
			_yaw = atan2(-to.x, -to.z)
	_model.rotation = Vector3(_lean.x, _yaw, _lean.z)
	if _flicker > 0:
		_flicker -= 1
		_ghost(_flicker % 2 == 1)
	# the lance grows in jerks; the orbs over his head point at you
	if _atk == "spear" and _spear.visible and _st == "tell":
		_spear.scale = Vector3(1.0, maxf(floorf(_spear_k * 5.0) / 5.0, 0.05), 1.0)
	var frozen := _atk == "bolts" and (_st == "act" or (_st == "tell" and _t >= float(BOLT_TELL[_ph]) * 0.9))
	if frozen:
		for o in _orbs:
			if is_instance_valid(o) and (o as Node3D).visible:
				var oo := o as Node3D
				oo.scale = Vector3(0.55, 0.55, 1.9)
				if oo.global_position.distance_to(_player_c()) > 0.5:
					oo.look_at(_player_c(), Vector3.UP)
	_sync_hitbox()

# Going solid: a few redraws flickering between rain and body, then body.
func _solidify() -> void:
	_solid = true
	_set_hitbox(true)
	_flicker = 4
	_ghost(false)
	Sfx.play_3d(self, _chest_c(), "rain_solid", 3.0, randf_range(0.95, 1.05))

func _ghost(on: bool) -> void:
	for p in _parts:
		(p as MeshInstance3D).material_override = _m_ghost if on else null

func _set_hitbox(on: bool) -> void:
	for s in [_hb_torso, _hb_head, _hb_legs]:
		(s as CollisionShape3D).set_deferred("disabled", not on)

func _sync_hitbox() -> void:
	var pelvis: Vector3 = (_j["pelvis"] as Node3D).global_position
	var neck: Vector3 = (_j["neck"] as Node3D).global_position
	_hb_torso.global_transform = _along(pelvis, neck)
	_hb_head.global_position = _head_c()
	var feet: Vector3 = ((_j["an_r"] as Node3D).global_position + (_j["an_l"] as Node3D).global_position) * 0.5
	_hb_legs.global_transform = _along(pelvis, feet)

static func _along(a: Vector3, b: Vector3) -> Transform3D:
	var y := b - a
	if y.length() < 0.01:
		return Transform3D(Basis.IDENTITY, a)
	y = y.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)

# ---- building him ----

func _materials() -> void:
	if _skin_tex.is_empty():
		_skin_tex = Tex.bark(4021, Color(0.13, 0.11, 0.1), 7)
		_ice_tex = Tex.ice(77, Color(0.32, 0.46, 0.58), Color(0.82, 0.9, 0.96))
	_m_char = Build.mat({
		albedo_texture = _skin_tex["albedo"], albedo_color = _char_col, normal_enabled = true,
		normal_texture = _skin_tex["normal"], roughness_texture = _skin_tex["rough"], roughness = 0.62,
		clearcoat_enabled = true,   # rain-soaked: a wet skin over the char
		clearcoat = 0.41, clearcoat_roughness = 0.19, uv1_triplanar = true, uv1_scale = Vector3(4.3, 1.82, 4.3),
		normal_scale=.74, roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED,
	})
	# (bone where it shows through the char: burnt grey, cracked as the char is)
	_m_ash = Build.mat({
		albedo_color=Color(.52,.48,.42),albedo_texture=_ice_tex["albedo"],roughness=.55,
		normal_enabled=true,normal_texture=_skin_tex["normal"],normal_scale=.43,
		uv1_triplanar=true,uv1_scale=Vector3(4.0,2.3,4.0),
	})
	# (his teeth: burnt nearly as dark as the skin, and small. Pale and full-sized they were the brightest thing on him)
	_m_tooth = Build.mat({
		albedo_color = Color(0.115, 0.1, 0.085), roughness = 0.72, normal_enabled = true, normal_texture = _skin_tex["normal"],
		uv1_triplanar = true, uv1_scale = Vector3(9.0, 9.0, 9.0),
	})
	_m_core = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = EYE})
	_m_dark = Build.mat({albedo_color = Color(0.008, 0.008, 0.01), roughness = 1.0})
	_m_eye = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = EYE})
	var sh := Shader.new()
	sh.code = GHOST_SHADER
	_m_ghost = ShaderMaterial.new()
	_m_ghost.shader = sh
	_m_ice = Build.mat({
		albedo_texture = _ice_tex["albedo"], normal_enabled = true, normal_texture = _ice_tex["normal"],
		albedo_color = Color(0.85, 0.94, 1.0, 0.82), transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		roughness = 0.08, metallic = 0.25, emission_enabled = true, emission = Color(0.42, 0.66, 0.95),
		emission_energy_multiplier=.43,uv1_triplanar=true,uv1_scale=Vector3(2.1,.8,2.1),
		clearcoat_enabled=true,clearcoat=.63,clearcoat_roughness=.1,
	})
	_m_water = Build.mat({
		albedo_color = Color(0.3, 0.45, 0.6, 0.55), transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		roughness = 0.04, metallic = 0.3, emission_enabled = true, emission = Color(0.2, 0.35, 0.55),
		emission_energy_multiplier = 0.5,
	})
	_m_mark = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, cull_mode = BaseMaterial3D.CULL_DISABLED,
		albedo_color = Color(0.8, 0.92, 1.0, 0.7),
	})
	_m_puddle = Build.mat({albedo_color = Color(0.015, 0.025, 0.035), roughness = 0.02, metallic = 0.6})
	_m_column = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, cull_mode = BaseMaterial3D.CULL_DISABLED,
		albedo_color = Color(0.75, 0.88, 1.0, 0.14),
	})

func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.set_surface_override_material(0, mat)
	Build.props(mi, {position = pos, rotation = rot, scale = scl})
	parent.add_child(mi)
	_parts.append(mi)
	return mi

static func _sph(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	Build.props(m, {radius = r, height = r * 2.0, radial_segments = 12, rings = 6})
	return m

static func _box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m

func _build_body() -> void:
	_model = Node3D.new()
	add_child(_model)
	_model.scale = Vector3.ONE * SIZE
	var j := {}
	j["pelvis"] = _joint(_model, Vector3(0.0, HIP_H, 0.0))
	j["spine"] = _joint(j["pelvis"], Vector3(0.0, 0.1, 0.0))
	j["chest"] = _joint(j["spine"], Vector3(0.0, 0.34, 0.0))
	j["neck"] = _joint(j["chest"], Vector3(0.0, 0.36, 0.01))
	j["head"] = _joint(j["neck"], Vector3(0.0, 0.2, 0.0))
	j["jaw"] = _joint(j["head"], Vector3(0.0, 0.03, -0.035))
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var n := "_r" if side == 0 else "_l"
		j["sh" + n] = _joint(j["chest"], Vector3(s * 0.2, 0.3, 0.0))
		j["el" + n] = _joint(j["sh" + n], Vector3(0.0, -UARM, 0.0))
		j["wr" + n] = _joint(j["el" + n], Vector3(0.0, -FARM, 0.0))
		j["hip" + n] = _joint(j["pelvis"], Vector3(s * 0.1, -0.03, 0.0))
		j["kn" + n] = _joint(j["hip" + n], Vector3(0.0, -THIGH, 0.0))
		j["an" + n] = _joint(j["kn" + n], Vector3(0.0, -SHIN, 0.0))
	_j = j
	# his flesh, such as it is: sculpted once a session, a mesh for each joint
	# and each stuff it is made of, hung on the joints
	if _flesh.is_empty():
		_sculpt()
		for key: String in _acc:
			_flesh[key] = (_acc[key] as SurfaceTool).commit()
		_acc.clear()
	var stuff := {"char": _m_char, "bone": _m_ash, "dark": _m_dark, "eye": _m_eye, "tooth": _m_tooth}
	for key: String in _flesh:
		var at := key.split("|")
		_part(j[at[0]], _flesh[key], stuff[at[1]], Vector3.ZERO)
	# the one thing in him that is alive: a knot of the storm where his heart
	# was, seen between the ribs, beating, lighting the cage from inside. It
	# takes the colour of whatever he is about to do (the eyes' colour).
	_heart = MeshInstance3D.new()
	Build.props(_heart, {mesh = _sph(1.0), position = Vector3(0.0, 0.17, -0.07), scale = HEART,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	_heart.material_override = _m_core
	(j["chest"] as Node3D).add_child(_heart)
	# (the knot itself is small and hard; this is its light in the hollow, hidden by each rib it is behind)
	_m_glow = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED, billboard_keep_scale = true,
		albedo_texture = Fx._glow_tex(), albedo_color = Color(EYE, 0.6), cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	var gq := QuadMesh.new()
	gq.size = Vector2(0.42, 0.42)
	_glow = MeshInstance3D.new()
	Build.props(_glow, {mesh = gq, material_override = _m_glow, position = Vector3(0.0, 0.17, -0.07),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	(j["chest"] as Node3D).add_child(_glow)
	_heart_light = OmniLight3D.new()
	Build.props(_heart_light, {light_color = EYE, omni_range = 2.6, light_energy = 0.9, shadow_enabled = false,
		position = Vector3(0.0, 0.17, -0.1)})
	(j["chest"] as Node3D).add_child(_heart_light)
	# the rain that will not fall: drops held in the air all round him, turning
	# about him, left hanging where he was when he is suddenly somewhere else
	_shroud = CPUParticles3D.new()
	Build.props(_shroud, {
		mesh = Fx._rod("spark", Color(1.0, 1.0, 1.0), 0.09, 0.008), amount = 56,          # (not turned along their way: each hangs upright, as rain is)
		lifetime = 1.5, local_coords = false, emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE,
		emission_sphere_radius = 1.25, direction = Vector3.UP, spread = 180.0, gravity = Vector3(0.0, 0.5, 0.0),
		initial_velocity_min = 0.1, initial_velocity_max = 0.45, tangential_accel_min = 1.2,
		tangential_accel_max = 2.6, radial_accel_min = -1.6, radial_accel_max = -0.6,
		color = Color(EYE, 0.55), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, emitting = false,
	})
	add_child(_shroud)
	_shroud.position = Vector3(0.0, 2.0, 0.0)
	_shroud.set_deferred("emitting", true)
	# and the cold coming off him
	_vapour = CPUParticles3D.new()
	Build.props(_vapour, {
		mesh = Fx._sprite("mist", "smoke", false), amount = 9, lifetime = 2.2, local_coords = false,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(0.3, 0.5, 0.2),
		direction = Vector3.UP, spread = 25.0, gravity = Vector3(0.0, 0.35, 0.0), initial_velocity_min = 0.15,
		initial_velocity_max = 0.45, scale_amount_min = 0.5, scale_amount_max = 1.1,
		color = Color(0.5, 0.6, 0.72, 0.16), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		emitting = false,
	})
	(j["chest"] as Node3D).add_child(_vapour)
	_vapour.set_deferred("emitting", true)

	# the lance: a pivot at his right hand, the ice running on from the fist
	_spear = Node3D.new()
	(j["wr_r"] as Node3D).add_child(_spear)
	_spear.position = Vector3(0.0, -0.12, 0.0)
	# A single fracture runs along the spear. Keep the point in the
	# original position and let a cluster of shorter crystals bind the wrist.
	var ice:=SurfaceTool.new()
	ice.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crystal(ice,Vector3.ZERO,Vector3.DOWN*1.7,.085,0)
	for i in 7:
		var d:=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var base:=d*.031+Vector3.UP*(.042*i-.19)
		_crystal(ice,base,base+Vector3.UP*(.19+.04*(i%3))+d*(.095+.029*(i%2)),.043,i)
	var lance:=MeshInstance3D.new()
	lance.mesh=ice.commit()
	lance.material_override=_m_ice
	_spear.add_child(lance)
	_spear.visible = false
	# water running off him, always
	_drips = CPUParticles3D.new()
	Build.props(_drips, {
		mesh = Fx._rod("spark", Color(1.0, 1.0, 1.0), 0.09, 0.008), particle_flag_align_y = true, amount = 26,
		lifetime = 0.6, local_coords = false, emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX,
		emission_box_extents = Vector3(0.2, 0.45, 0.12), direction = Vector3.DOWN, spread = 8.0,
		gravity = Vector3(0.0, -12.0, 0.0), initial_velocity_min = 0.5, initial_velocity_max = 1.5,
		color = Color(0.55, 0.7, 0.9, 0.55), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		emitting = false,
	})
	(j["chest"] as Node3D).add_child(_drips)
	_drips.position = Vector3(0.0, 0.05, 0.0)
	_drips.set_deferred("emitting", true)       # (lit once it is in the world)

func _build_hitbox() -> void:
	_hitbox = Hitbox.new()
	Build.props(_hitbox, {body = self, collision_layer = HITBOX_LAYER, collision_mask = 0})
	_hitbox.add_to_group("bot_part")
	add_child(_hitbox)
	_hb_torso = CollisionShape3D.new()
	var tc := CapsuleShape3D.new()
	tc.radius = 0.22 * SIZE
	tc.height = 1.25 * SIZE
	_hb_torso.shape = tc
	_hitbox.add_child(_hb_torso)
	_hb_head = CollisionShape3D.new()
	var hs := SphereShape3D.new()
	hs.radius = 0.17 * SIZE
	_hb_head.shape = hs
	_hitbox.add_child(_hb_head)
	_hb_legs = CollisionShape3D.new()
	var lc := CapsuleShape3D.new()
	lc.radius = 0.17 * SIZE
	lc.height = 1.1 * SIZE
	_hb_legs.shape = lc
	_hitbox.add_child(_hb_legs)
	_set_hitbox(false)

# Every material he can show, drawn once at load (tiny, in front of the
# camera), so his first slam or his first lance doesn't stall a frame.
# ---- sculpting him ----
# A corpse starved before it burned: skin gone to char drawn over the bone, the
# joints standing out as knobs, the belly a hollow, the cage of the ribs out
# through the char round an empty chest, a skull with the jaw hanging. Each
# piece is a loft (hands.gd: a tube through points, an oval at each) or a knob,
# in the space of the joint it hangs on, merged a mesh to a joint and a stuff:
# "char" his skin, "bone" where it shows through, "dark" the hollows, "tooth".
static var _flesh := {}         # "joint|stuff" -> its mesh
var _acc := {}                  # the same, while it is being sculpted: -> SurfaceTool

func _add(jn: String, stuff: String, mesh: Mesh, xf: Transform3D) -> void:
	var key := jn + "|" + stuff
	if not _acc.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_acc[key] = st
	(_acc[key] as SurfaceTool).append_from(mesh, 0, xf)

# A tube through `pts`, oval at each (`rads`: across, and along `up`).
func _lf(jn: String, stuff: String, pts: Array, rads: Array, up := Vector3.BACK) -> void:
	_add(jn, stuff, Hands._loft_mesh(pts, rads, up, true, true), Transform3D.IDENTITY)

# A knob: a ball of radius `r` at `at`, squashed by `scl`.
func _kn(jn: String, stuff: String, r: float, at: Vector3, scl := Vector3.ONE) -> void:
	_add(jn, stuff, _sph(1.0), Transform3D(Basis.IDENTITY.scaled(scl * r), at))

func _bx(jn: String, stuff: String, size: Vector3, at: Vector3) -> void:
	_add(jn, stuff, _box(size), Transform3D(Basis.IDENTITY, at))

func _sculpt() -> void:
	# ---- the pelvis: a bowl of char slung between the hips, their crests out
	# through it, the tail of the spine down the back ----
	_lf("pelvis", "char", [Vector3(-0.135, 0.035, 0.01), Vector3(-0.07, 0.0, 0.0), Vector3(0.0, -0.02, 0.012),
		Vector3(0.07, 0.0, 0.0), Vector3(0.135, 0.035, 0.01)],
		[Vector2(0.05, 0.05), Vector2(0.06, 0.066), Vector2(0.052, 0.058), Vector2(0.06, 0.066), Vector2(0.05, 0.05)], Vector3.UP)
	for s: float in [1.0, -1.0]:
		_lf("pelvis", "bone", [Vector3(s * 0.06, 0.085, 0.055), Vector3(s * 0.125, 0.095, 0.01), Vector3(s * 0.15, 0.07, -0.045),
			Vector3(s * 0.125, 0.015, -0.085)],
			[Vector2(0.014, 0.02), Vector2(0.016, 0.024), Vector2(0.015, 0.022), Vector2(0.012, 0.016)], Vector3.UP)
	_lf("pelvis", "bone", [Vector3(0.0, 0.09, 0.07), Vector3(0.0, 0.0, 0.082), Vector3(0.0, -0.075, 0.055)],
		[Vector2(0.03, 0.014), Vector2(0.022, 0.012), Vector2(0.01, 0.008)])
	# ---- the belly: nothing, drawn in to the spine, whose knuckles stand down the back ----
	_lf("spine", "char", [Vector3(0.0, -0.03, 0.0), Vector3(0.0, 0.09, 0.022), Vector3(0.0, 0.21, 0.026), Vector3(0.0, 0.345, 0.012)],
		[Vector2(0.105, 0.062), Vector2(0.066, 0.04), Vector2(0.072, 0.042), Vector2(0.115, 0.07)])
	for side:float in [-1.,1.]:
		_lf("spine","char",[Vector3(.07*side,.005,-.041),Vector3(.047*side,.108,-.022),
			Vector3(.06*side,.22,-.014),Vector3(.103*side,.342,-.023)],
			[Vector2(.027,.018),Vector2(.013,.014),Vector2(.011,.012),Vector2(.025,.021)])
	for k in 5:
		_kn("spine", "bone", 0.02, Vector3(0.0, 0.03 + 0.072 * float(k), 0.066 + (0.006 if k % 2 == 0 else 0.0)), Vector3(1.0, 0.8, 1.0))
	# ---- the chest: what is left of it sunk back against the spine, and the
	# cage standing off it all round, six ribs a side (the last two short of
	# the breastbone), so there is a hollow behind them where the heart was ----
	_lf("chest", "char", [Vector3(0.0, -0.03, 0.02), Vector3(0.0, 0.06, 0.03), Vector3(0.0, 0.17, 0.032), Vector3(0.0, 0.27, 0.028),
		Vector3(0.0, 0.345, 0.02)],
		[Vector2(0.1, 0.06), Vector2(0.138, 0.078), Vector2(0.15, 0.085), Vector2(0.14, 0.078), Vector2(0.1, 0.06)])
	for k in 6:
		var y0 := 0.3 - 0.05 * float(k)
		var grow := 1.0 - 0.06 * absf(float(k) - 2.0)
		var reach := 2.72 if k < 4 else (2.2 if k == 4 else 1.75)
		for s: float in [1.0, -1.0]:
			var pts: Array = []
			var rads: Array = []
			for q in 5:
				var f := float(q) / 4.0
				var phi := lerpf(0.4, reach, f)
				pts.append(Vector3(s * 0.165 * grow * sin(phi), y0 - (0.05 + 0.012 * float(k)) * f * f - 0.01 * sin(f * PI), 0.125 * grow * cos(phi)))
				rads.append(Vector2(lerpf(0.011, 0.008, f), lerpf(0.016, 0.011, f)))
			_lf("chest", "bone", pts, rads, Vector3.UP)
			# Shreds of tissue drawn taut between ribs, broken on one side.
			if k<5 and not (s<0.0 and k==2):
				var joint:Vector3=pts[3]
				_lf("chest","char",[joint+Vector3.UP*.01,joint+Vector3(-s*.006,-.023,.005),
					joint+Vector3(-s*.008,-.067,.017)],[Vector2(.021,.009),Vector2(.01,.006),Vector2(.016,.009)])
			if k<4:
				var end:Vector3=pts[4]
				_lf("chest","bone",[end,end+Vector3(-s*.018,-.006,-.005),Vector3(s*.018,end.y-.002,-.119)],
					[Vector2(.01,.008),Vector2(.008,.006),Vector2(.005,.005)],Vector3.UP)
	_lf("chest", "bone", [Vector3(0.0, 0.31, -0.108), Vector3(0.0, 0.22, -0.122), Vector3(0.0, 0.12, -0.118)],
		[Vector2(0.024, 0.01), Vector2(0.018, 0.009), Vector2(0.012, 0.007)])                       # the breastbone
	for s: float in [1.0, -1.0]:
		_lf("chest", "bone", [Vector3(s * 0.02, 0.325, -0.1), Vector3(s * 0.1, 0.345, -0.085), Vector3(s * 0.185, 0.33, -0.025)],
			[Vector2(0.012, 0.012), Vector2(0.011, 0.011), Vector2(0.013, 0.013)], Vector3.UP)       # collarbones
		_lf("chest", "char", [Vector3(s * 0.055, 0.31, 0.118), Vector3(s * 0.12, 0.23, 0.128), Vector3(s * 0.1, 0.12, 0.118)],
			[Vector2(0.028, 0.012), Vector2(0.046, 0.014), Vector2(0.02, 0.01)])                     # the blades of the shoulders
	for k in 4:
		_kn("chest", "bone", 0.019, Vector3(0.0, 0.03 + 0.085 * float(k), 0.122), Vector3(1.0, 0.8, 1.0))
	# ---- the neck: too long, a cord either side of it ----
	_lf("neck", "char", [Vector3(0.0, -0.03, 0.012), Vector3(0.0, 0.09, 0.004), Vector3(0.0, 0.215, -0.002)],
		[Vector2(0.042, 0.038), Vector2(0.027, 0.028), Vector2(0.032, 0.034)])
	for s: float in [1.0, -1.0]:
		_lf("neck", "char", [Vector3(s * 0.055, -0.035, -0.035), Vector3(s * 0.034, 0.07, -0.022), Vector3(s * 0.04, 0.2, 0.0)],
			[Vector2(0.011, 0.011), Vector2(0.008, 0.008), Vector2(0.01, 0.01)])
	_kn("neck", "bone", 0.018, Vector3(0.0, 0.02, 0.04))
	_kn("neck", "bone", 0.016, Vector3(0.0, 0.105, 0.03))
	_kn("neck", "char", 0.014, Vector3(0.0, 0.1, -0.03))
	# ---- the skull: the char drawn tight on it, the face a wedge under a brow,
	# the cheekbones standing in it; the sockets black with a point of light in
	# each, the nose gone, the upper teeth bare. (All of it char: pale bone laid
	# on it read as fingers over an egg. The hollows and the teeth make the face.) ----
	_lf("head", "char", [Vector3(0.0, -0.005, 0.014), Vector3(0.0, 0.055, 0.012), Vector3(0.0, 0.125, 0.014), Vector3(0.0, 0.185, 0.02),
		Vector3(0.0, 0.212, 0.024)],
		[Vector2(0.056, 0.066), Vector2(0.088, 0.104), Vector2(0.097, 0.116), Vector2(0.072, 0.09), Vector2(0.03, 0.04)])
	_lf("head", "char", [Vector3(0.0, 0.132, -0.058), Vector3(0.0, 0.09, -0.07), Vector3(0.0, 0.045, -0.068), Vector3(0.0, 0.008, -0.06)],
		[Vector2(0.08, 0.042), Vector2(0.079, 0.04), Vector2(0.064, 0.04), Vector2(0.05, 0.036)])                # the face
	_lf("head", "char", [Vector3(-0.08, 0.116, -0.066), Vector3(-0.042, 0.128, -0.098), Vector3(0.0, 0.122, -0.104), Vector3(0.042, 0.128, -0.098),
		Vector3(0.08, 0.116, -0.066)],
		[Vector2(0.012, 0.012), Vector2(0.013, 0.012), Vector2(0.011, 0.011), Vector2(0.013, 0.012), Vector2(0.012, 0.012)], Vector3.UP)   # the brow
	for s: float in [1.0, -1.0]:
		_lf("head", "char", [Vector3(s * 0.088, 0.072, -0.03), Vector3(s * 0.076, 0.058, -0.074), Vector3(s * 0.046, 0.046, -0.098)],
			[Vector2(0.011, 0.012), Vector2(0.013, 0.014), Vector2(0.01, 0.011)], Vector3.UP)                 # a cheekbone
		# (the socket barely breaks the face, under the brow and over the cheekbone: stood proud of it, it was a black eyeball)
		_kn("head", "dark", 0.032, Vector3(s * 0.04, 0.088, -0.092), Vector3(1.0, 0.92, 0.44))
		_kn("head", "eye", 0.0062, Vector3(s * 0.04, 0.086, -0.1035))
		_lf("head","bone",[Vector3(s*.08,.09,-.058),Vector3(s*.067,.061,-.084),
			Vector3(s*.033,.052,-.099)],[Vector2(.005,.007),Vector2(.009,.006),Vector2(.001,.002)],Vector3.UP)
		_lf("head","char",[Vector3(s*.077,.127,.014),Vector3(s*.083,.151,-.019),Vector3(s*.047,.186,-.045),
			Vector3(s*.013,.209,-.009)],[Vector2(.013,.006),Vector2(.009,.008),Vector2(.014,.006),Vector2(.002,.004)])
	_kn("head", "dark", 0.017, Vector3(0.0, 0.052, -0.1035), Vector3(0.85, 1.35, 0.55))
	_kn("head", "dark", 0.03, Vector3(0.0, 0.004, -0.07), Vector3(1.5, 0.5, 1.0))                               # the dark of the mouth behind the teeth
	for i in 7:
		var a := -0.039 + 0.013 * float(i)
		_bx("head", "tooth", Vector3(0.0075, 0.012 - 0.003 * absf(float(i) - 3.0) / 3.0, 0.006), Vector3(a, 0.004, -0.1 + 13.0 * a * a))
	# ---- the jaw: hanging, on what is left of its hinge ----
	_lf("jaw", "char", [Vector3(-0.072, 0.02, 0.04), Vector3(-0.066, -0.03, 0.0), Vector3(-0.04, -0.05, -0.045), Vector3(0.0, -0.056, -0.066),
		Vector3(0.04, -0.05, -0.045), Vector3(0.066, -0.03, 0.0), Vector3(0.072, 0.02, 0.04)],
		[Vector2(0.012, 0.02), Vector2(0.011, 0.016), Vector2(0.011, 0.015), Vector2(0.012, 0.016), Vector2(0.011, 0.015), Vector2(0.011, 0.016),
		Vector2(0.012, 0.02)], Vector3.UP)
	for i in 6:
		var a := -0.0325 + 0.013 * float(i)
		_bx("jaw", "tooth", Vector3(0.007, 0.01, 0.006), Vector3(a, -0.038, -0.061 + 12.0 * a * a))
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var n := "_r" if side == 0 else "_l"
		# ---- the arms: too long, a knob at the shoulder and the elbow and the
		# wrist, the hands long claws hanging open ----
		_kn("sh" + n, "bone", 0.04, Vector3.ZERO, Vector3(1.0, 0.9, 1.0))
		_lf("sh"+n,"char",[Vector3(-.026*s,.02,0),Vector3(.014*s,-.017,.004),
			Vector3(.026*s,-.105,0),Vector3(.014*s,-.24,0)],
			[Vector2(.025,.02),Vector2(.042,.045),Vector2(.024,.022),Vector2(.011,.009)])
		_lf("el"+n,"bone",[Vector3(.02*s,-.035,.002),Vector3(.03*s,-.137,-.005),
			Vector3(.015*s,-.308,0)],[Vector2(.012,.01),Vector2(.008,.009),Vector2(.005,.006)])
		for j in 2:
			_lf("hip"+n,"char",[Vector3(.013*s,.0,.012),Vector3(s*(.04-j*.072),-.13,-.021),
				Vector3(s*(.029-j*.054),-.29,-.019),Vector3(.0,-THIGH,-.018)],
				[Vector2(.023,.014),Vector2(.021,.022),Vector2(.013,.012),Vector2(.009,.008)])
		_lf("sh" + n, "char", [Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.13, 0.004), Vector3(0.0, -0.3, 0.0), Vector3(0.0, -UARM, 0.0)],
			[Vector2(0.034, 0.034), Vector2(0.029, 0.03), Vector2(0.022, 0.024), Vector2(0.027, 0.028)])
		_kn("el" + n, "bone", 0.031, Vector3(0.0, 0.0, 0.012), Vector3(1.0, 1.15, 1.0))
		_lf("el" + n, "char", [Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.14, 0.0), Vector3(0.0, -0.32, 0.0), Vector3(0.0, -FARM, 0.0)],
			[Vector2(0.027, 0.025), Vector2(0.024, 0.02), Vector2(0.018, 0.015), Vector2(0.02, 0.016)])
		_kn("wr" + n, "bone", 0.019, Vector3(s * 0.012, 0.0, 0.0))
		_lf("wr" + n, "char", [Vector3(0.0, -0.005, 0.0), Vector3(0.0, -0.05, -0.004), Vector3(0.0, -0.098, -0.008)],
			[Vector2(0.02, 0.011), Vector2(0.033, 0.01), Vector2(0.036, 0.009)])
		for f in 4:
			var x := s * (-0.027 + 0.018 * float(f))
			var l: float = [0.92, 1.0, 0.95, 0.8][f]
			_lf("wr" + n, "char", [Vector3(x, -0.098, -0.008), Vector3(x * 1.12, -0.098 - 0.06 * l, -0.02),
				Vector3(x * 1.22, -0.098 - 0.11 * l, -0.046), Vector3(x * 1.28, -0.098 - 0.142 * l, -0.08)],
				[Vector2(0.0088, 0.0088), Vector2(0.0078, 0.0078), Vector2(0.007, 0.007), Vector2(0.0055, 0.0055)])
			_kn("wr" + n, "bone", 0.0105, Vector3(x, -0.098, -0.008))
		_lf("wr" + n, "char", [Vector3(-s * 0.03, -0.035, -0.008), Vector3(-s * 0.055, -0.085, -0.028), Vector3(-s * 0.062, -0.125, -0.05)],
			[Vector2(0.0095, 0.0095), Vector2(0.008, 0.008), Vector2(0.006, 0.006)])
		# ---- the legs: the same, the shin's edge out through the char, the
		# feet long and pointed, hanging ----
		_kn("hip" + n, "bone", 0.032, Vector3(s * 0.035, 0.0, 0.005))
		_lf("hip" + n, "char", [Vector3(0.0, 0.02, 0.0), Vector3(0.0, -0.15, -0.004), Vector3(0.0, -0.34, 0.002), Vector3(0.0, -THIGH, 0.0)],
			[Vector2(0.05, 0.048), Vector2(0.039, 0.04), Vector2(0.03, 0.031), Vector2(0.034, 0.035)])
		_kn("kn" + n, "bone", 0.036, Vector3(0.0, 0.0, -0.02), Vector3(0.95, 1.1, 0.9))
		_lf("kn" + n, "char", [Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.15, 0.008), Vector3(0.0, -0.35, 0.002), Vector3(0.0, -SHIN, 0.0)],
			[Vector2(0.033, 0.035), Vector2(0.029, 0.036), Vector2(0.021, 0.023), Vector2(0.021, 0.021)])
		_lf("kn" + n, "bone", [Vector3(0.0, -0.04, -0.031), Vector3(0.0, -0.24, -0.028), Vector3(0.0, -0.45, -0.019)],
			[Vector2(0.008, 0.006), Vector2(0.009, 0.007), Vector2(0.007, 0.006)])
		for a: float in [1.0, -1.0]:
			_kn("an" + n, "bone", 0.019, Vector3(a * 0.022, 0.0, 0.0))
		_lf("an" + n, "char", [Vector3(0.0, -0.015, 0.035), Vector3(0.0, -0.035, -0.05), Vector3(0.0, -0.04, -0.13), Vector3(0.0, -0.044, -0.188)],
			[Vector2(0.022, 0.024), Vector2(0.028, 0.02), Vector2(0.031, 0.013), Vector2(0.024, 0.009)], Vector3.UP)
		for t in 4:
			var x := -0.021 + 0.014 * float(t)
			_lf("an" + n, "char", [Vector3(x, -0.045, -0.185), Vector3(x * 1.1, -0.05, -0.222 + 0.006 * float(t))],
				[Vector2(0.007, 0.007), Vector2(0.0055, 0.0055)], Vector3.UP)

func _prime() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var cam: Camera3D = _player.get("_cam")
	if cam == null:
		return
	var holder := Node3D.new()
	cam.add_child(holder)
	holder.position = Vector3(0.0, 0.0, -1.0)
	holder.scale = Vector3.ONE * 0.002
	for m in [_m_char, _m_ash, _m_dark, _m_eye, _m_tooth, _m_core, _m_glow, _m_ice, _m_water, _m_mark, _m_puddle, _m_column]:
		var mi := MeshInstance3D.new()
		mi.mesh = _box(Vector3.ONE)
		mi.material_override = m
		holder.add_child(mi)
	get_tree().create_timer(0.6, false).timeout.connect(holder.queue_free)

# ---- placing him ----

# Somewhere on the map near you, once the navmesh is there (a boss put down
# over the rooftops' street, or out of the world, is brought back by this).
func _settle(need_sight: bool) -> void:
	if not _nav_ready() and not need_sight:
		return
	var pp := _player.global_position
	var base := randf() * TAU
	for i in 16:
		var a := base + TAU * float(i) / 16.0
		var p := _land(pp + Vector3(cos(a), 0.0, sin(a)) * randf_range(14.0, 22.0))
		if p == Vector3.INF or absf(p.y - pp.y) > 4.0:
			continue
		if need_sight and not _clear(p + Vector3.UP * 2.1, _player_c()):
			continue
		global_position = p + Vector3.UP * HOVER
		_settled = true
		return
	if need_sight:
		global_position = (_floor_under(pp + Vector3(6.0, 0.0, 0.0)) if _hos == null else _open_place()) + Vector3.UP * HOVER
		_settled = true

func _nav_ready() -> bool:
	return NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) > 0

# A floor near `p` where he can hang (on the navmesh, with room over it for
# him), or INF.
func _land(p: Vector3) -> Vector3:
	var q := p
	if _nav_ready():
		q = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, p)
		if Vector2(q.x - p.x, q.z - p.z).length() > 3.5:
			return Vector3.INF
	var g := _floor_hit(q + Vector3.UP * 1.0)
	if g == Vector3.INF:
		return Vector3.INF
	if _ceil_at(g) - g.y < HOVER + 2.3 * SIZE:
		return Vector3.INF
	if _hos != null:
		# (his own ground: on the tiles, clear of the stone and of what is lying)
		if not _hos.on_tiles(g, 1.6) or not _hos.clear_of_stone(g, 1.3):
			return Vector3.INF
		for h: Node3D in get_tree().get_nodes_in_group("wreck"):
			if Vector2(h.global_position.x - g.x, h.global_position.z - g.z).length() < 2.7:
				return Vector3.INF
	return g

func _floor_hit(from: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.0, from - Vector3.UP * 30.0, 1, _exclude())
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF

func _floor_under(p: Vector3) -> Vector3:
	var g := _floor_hit(p + Vector3.UP * 0.6)
	return g if g != Vector3.INF else Vector3(p.x, p.y - 1.0, p.z)

func _ceil_at(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.4, p + Vector3.UP * 40.0, 1, _exclude())
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else INF

func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, _exclude())
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _exclude() -> Array[RID]:
	var ex: Array[RID] = []
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	return ex

func _player_c() -> Vector3:
	return _player.global_position + Vector3.UP * 1.25

func _chest_c() -> Vector3:
	return (_j["chest"] as Node3D).global_transform * Vector3(0.0, 0.15, 0.0) if _j.has("chest") else global_position + Vector3.UP * 1.6

func _head_c() -> Vector3:
	return (_j["head"] as Node3D).global_transform * Vector3(0.0, 0.09, 0.0)

func _spear_tip() -> Vector3:
	return _spear.global_transform * Vector3(0.0, -1.6, 0.0)

# ---- what his attacks put in the world ----

func _hurt(amount: float, at: Vector3) -> void:
	if _player != null and _player.has_method("take_damage"):
		_player.call("take_damage", amount, at, self)

func _shake(a: float, reach: float) -> void:
	if _player == null or not _player.has_method("add_shake"):
		return
	var d := _player.global_position.distance_to(global_position)
	_player.call("add_shake", a * clampf(1.0 - d / reach, 0.25, 1.0))

func _ring(at: Vector3, r: float, col: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	Build.props(tm, {inner_radius = maxf(r - 0.22, 0.05), outer_radius = r, rings = 40, ring_segments = 6})
	var mat := _m_mark.duplicate() as StandardMaterial3D
	mat.albedo_color = col
	tm.material = mat
	Build.props(m, {
		mesh = tm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, scale = Vector3(1.0, 0.12, 1.0),
	})
	m.set_meta("pulse", mat)
	get_tree().current_scene.add_child(m)
	m.global_position = at + Vector3.UP * 0.06
	return m

func _disc(at: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	Build.props(cm, {top_radius = r, bottom_radius = r, height = 0.03, radial_segments = 24, material = mat})
	m.mesh = cm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(m)
	m.global_position = at + Vector3.UP * 0.03
	return m

# A line along the floor from a to b.
func _strip(a: Vector3, b: Vector3, width: float, col: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var d := b - a
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.02, d.length())
	var mat := _m_mark.duplicate() as StandardMaterial3D
	mat.albedo_color = col
	bm.material = mat
	m.mesh = bm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_meta("pulse", mat)
	get_tree().current_scene.add_child(m)
	m.global_position = (a + b) * 0.5 + Vector3.UP * 0.06
	if d.length() > 0.1:
		m.look_at(b + Vector3.UP * 0.06, Vector3.UP)
	return m

# A lit column of clear air from the floor up into the ice: a gap in the hail.
func _column(at: Vector3, r: float, h: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = r, bottom_radius = r, height = maxf(h, 1.0), radial_segments = 24, cap_top = false,
		cap_bottom = false, material = _m_column,
	})
	m.mesh = cm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(m)
	m.global_position = at + Vector3.UP * maxf(h, 1.0) * 0.5
	return m

# A jet of water from one of his hands up into the sky (or the ceiling).
func _jet() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = 0.16, bottom_radius = 0.08, height = 1.0, radial_segments = 8, material = _m_water,
	})
	m.mesh = cm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(m)
	m.visible = false
	return m

func _pulse_marks() -> void:
	var a := 0.45 + 0.4 * absf(sin(_t * 14.0))
	for m in _marks:
		if is_instance_valid(m) and m.has_meta("pulse"):
			var mat: StandardMaterial3D = m.get_meta("pulse")
			mat.albedo_color.a = a
	# the barrage's jets climb from his hands, in jerks
	if _atk == "barrage":
		var k := floorf(clampf(_t / float(BARRAGE_TELL[_ph]), 0.0, 1.0) * 5.0) / 5.0
		for m in _marks:
			if is_instance_valid(m) and m.has_meta("hand"):
				var hand := (_j[m.get_meta("hand")] as Node3D).global_position
				var room := minf(_ceil_at(hand) - hand.y - 0.2, 14.0)
				var h := maxf(room * k, 0.3)
				var jet := m as MeshInstance3D
				jet.visible = true
				jet.global_position = hand + Vector3.UP * h * 0.5
				jet.scale = Vector3(1.0, h, 1.0)

func _clear_marks() -> void:
	for m in _marks:
		if is_instance_valid(m):
			(m as Node).queue_free()
	_marks = []
	_puddles = []

# The ice that forms over everything before the hail: a sheet and the
# icicles hanging off it, over you.
func _ice_sheet(at: Vector3) -> Node3D:
	var root := Node3D.new()
	get_tree().current_scene.add_child(root)
	root.global_position = at
	var mat := _m_ice.duplicate() as StandardMaterial3D
	mat.albedo_color.a = 0.15
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.set_meta("mat", mat)
	var sheet := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(64.0, 64.0)
	pm.material = mat
	sheet.mesh = pm
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sheet)
	var cone := CylinderMesh.new()
	Build.props(cone, {
		top_radius = 0.22, bottom_radius = 0.0, height = 1.0, radial_segments = 5, rings = 1, material = mat,
	})
	for i in 70:
		var s := Node3D.new()
		root.add_child(s)
		s.position = Vector3(randf_range(-26.0, 26.0), 0.0, randf_range(-26.0, 26.0))
		var drop := randf_range(0.6, 2.4)
		s.set_meta("len", drop)
		var ic := MeshInstance3D.new()
		Build.props(ic, {
			mesh = cone, scale = Vector3(1.0, drop, 1.0), position = Vector3(0.0, -drop * 0.5, 0.0),
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		})
		s.add_child(ic)
		s.scale = Vector3(1.0, 0.05, 1.0)
	return root

# A broken hexagonal prism, with a sharp change of plane near the root.
static func _crystal(st: SurfaceTool, base: Vector3, tip: Vector3, radius: float, seed_i: int) -> void:
	var axis:=(tip-base).normalized()
	var right:=axis.cross(Vector3.BACK if absf(axis.z)<.9 else Vector3.RIGHT).normalized()
	var low:=PackedVector3Array()
	var high:=PackedVector3Array()
	for i in 6:
		var spoke:=right.rotated(axis,TAU*i/6.0+seed_i)*radius*(.89+.11*cos(i*7.0+seed_i))
		low.append(base+spoke*.68)
		high.append(base.lerp(tip,.26+.08*sin(i*1.9+seed_i))+spoke)
	for i in 6:
		var j:=(i+1)%6
		for triangle in [[base,low[i],low[j]],[low[i],high[i],low[j]],[high[i],high[j],low[j]],[high[i],tip,high[j]]]:
			var n:Vector3=(triangle[2]-triangle[0]).cross(triangle[1]-triangle[0]).normalized()
			st.set_normal(n)
			for p in triangle:st.add_vertex(p)

func _ice_shard_mesh() -> Mesh:
	if not _splinter:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_crystal(st,Vector3.DOWN*.22,Vector3.UP*.28,.031,0)
		_splinter=st.commit()
		_splinter.surface_set_material(0,Build.mat({albedo_color=Color(.72,.86,.96),roughness=.12,
			emission_enabled=true,emission=Color(.35,.55,.73),emission_energy_multiplier=.47}))
	return _splinter

# Water thrown up off a blow: a burst of spray and a mist.
func _splash(at: Vector3, power: float) -> void:
	var scene := get_tree().current_scene
	Strike.spray(scene,at,Vector3.UP,Color(.63,.81,1.,.85),.177,4.3+power*1.25,int(23*power))
	var mi := Fx._emitter(scene, at, Fx._sprite("dust", "smoke", false, true), int(6.0 * power) + 2, 1.1)
	mi.direction = Vector3.UP
	mi.spread = 80.0
	mi.gravity = Vector3(0.0, 0.4, 0.0)
	mi.initial_velocity_min = 0.8 * power
	mi.initial_velocity_max = 2.4 * power
	mi.damping_min = 2.0
	mi.damping_max = 3.5
	mi.scale_amount_min = 0.4 * power
	mi.scale_amount_max = 0.9 * power
	mi.scale_amount_curve = Fx._curve([Vector2(0.0, 0.5), Vector2(1.0, 1.8)])
	mi.angle_max = 360.0
	mi.color_ramp = Fx._ramp([[0.0, Color(0.7, 0.78, 0.86, 0.32)], [1.0, Color(0.7, 0.78, 0.86, 0.0)]])

# Ice breaking: a burst of glassy shards.
func _shatter(at: Vector3) -> void:
	var sh := Fx._emitter(get_tree().current_scene, at, _ice_shard_mesh(), 16, 0.6)
	sh.particle_flag_align_y = true
	sh.direction = Vector3.UP
	sh.spread = 90.0
	sh.gravity = Vector3(0.0, -18.0, 0.0)
	sh.initial_velocity_min = 2.0
	sh.initial_velocity_max = 6.0
	sh.scale_amount_min = 0.15
	sh.scale_amount_max = 0.4
	sh.angular_velocity_min = -600.0
	sh.angular_velocity_max = 600.0


# ---- the blows, made big ----

# A ring of shock running out over the floor from a blow, fading as it goes.
func _shockwave(at: Vector3, r_end: float, secs: float, col: Color) -> void:
	var m := MeshInstance3D.new()
	var wave:=PlaneMesh.new()
	wave.size=Vector2(2,2)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://scripts/rain_surge.gdshader")
	mat.set_shader_parameter("tint",col)
	mat.set_shader_parameter("foam",_ice_tex["albedo"])
	mat.set_shader_parameter("age",0.0)
	wave.material=mat
	m.mesh=wave
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(m)
	m.global_position = at
	m.scale = Vector3(0.3, 0.25, 0.3)
	var tw := m.create_tween().set_parallel(true)
	tw.tween_property(m, "scale", Vector3(r_end, 0.6, r_end), secs).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat,"shader_parameter/age",1.0,secs)
	tw.chain().tween_callback(m.queue_free)

# Ice bursting up out of the floor round a blow: spikes that stab up at once
# and sink away.
func _spikes(at: Vector3, n: int, r0: float, r1: float) -> void:
	var scene := get_tree().current_scene
	if not _spike_mesh:
		var ice:=SurfaceTool.new()
		ice.begin(Mesh.PRIMITIVE_TRIANGLES)
		_crystal(ice,Vector3.DOWN*.5,Vector3.UP*.52,.171,1)
		_crystal(ice,Vector3.DOWN*.5,Vector3(.307,.07,-.024),.101,3)
		_crystal(ice,Vector3.DOWN*.5,Vector3(-.227,.26,.17),.119,5)
		_spike_mesh=ice.commit()
		_spike_mesh.surface_set_material(0,_m_ice)
	for i in n:
		var a := TAU * float(i) / float(n) + randf_range(-0.2, 0.2)
		var s := MeshInstance3D.new()
		s.mesh=_spike_mesh
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		scene.add_child(s)
		Build.props(s, {
			global_position = at + Vector3(cos(a), 0.0, sin(a)) * randf_range(r0, r1),
			rotation = Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35)),
			scale = Vector3(1.0, 0.05, 1.0),
		})
		var extent:=randf_range(1.0,2.4)
		var tw:=s.create_tween()
		tw.tween_interval(.012*(i%4))
		tw.tween_property(s,"scale",Vector3(1,extent,1),.093).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_interval(randf_range(.4,.7))
		tw.tween_property(s,"scale",Vector3(.6,.05,.6),.35)
		tw.tween_callback(s.queue_free)

# The rush leaves smears of him hanging on the air behind it.
func _smear(at: Vector3, dir: Vector3) -> void:
	var m := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.3 * SIZE
	cm.height = 1.9 * SIZE
	m.mesh = cm
	var mat := _m_ghost.duplicate() as ShaderMaterial
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(m)
	m.global_position = at
	if dir.length() > 0.05:
		m.look_at(at + dir, Vector3.UP)
		m.rotate_object_local(Vector3.RIGHT, PI * 0.5)       # (lying along the rush)
	var tw := m.create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("fade", v), 0.9, 0.0, 0.35)
	tw.tween_callback(m.queue_free)

# The rush's line frozen white on the floor behind him, thawing away.
func _frost_trail(a: Vector3, b: Vector3) -> void:
	var s := _strip(_floor_under(a), _floor_under(b), 1.6, Color(0.75, 0.95, 1.0, 0.75))
	var mat: StandardMaterial3D = s.get_meta("pulse")
	var tw := s.create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.2)
	tw.tween_callback(s.queue_free)

func _rush_start() -> void:
	_shockwave(_floor_under(global_position) + Vector3.UP * 0.1, 4.5, 0.35, Color(0.5, 0.95, 1.0, 0.9))
	_splash(global_position + Vector3.UP * 0.2, 1.4)
	_shatter(_chest_c())
	_shake(0.12, 25.0)
	_trail_t = 0.0
	_trail_d = 0.0

func _rush_trail(a: Vector3, b: Vector3, delta: float) -> void:
	_trail_t -= delta
	_trail_d += a.distance_to(b)
	if _trail_t <= 0.0:
		_trail_t = 0.035
		_smear(_chest_c(), b - a)
	if _trail_d >= 2.2:
		_trail_d = 0.0
		_shatter(b + Vector3.UP * 0.6)
		_splash(_floor_under(b) + Vector3.UP * 0.1, 0.55)

func _rush_end() -> void:
	_frost_trail(_lane[0], global_position)
	var ground := _floor_under(global_position)
	_shockwave(ground + Vector3.UP * 0.1, 5.5, 0.45, Color(0.6, 0.97, 1.0, 0.9))
	_spikes(ground, 8, 0.8, 2.6)
	_splash(global_position + Vector3.UP * 0.3, 1.8)
	_shake(0.2, 25.0)
	Sfx.play_3d(self, global_position, "rain_break", -1.0, .83, 8.0)

# An ice shell landing: spikes up out of the floor, glass flying.
func _shell_fx(t: Vector3) -> void:
	_spikes(t, 6, 0.5, 2.2)
	_shatter(t + Vector3.UP * 0.4)

func _exit_tree() -> void:
	_clear_marks()
	if _ice != null and is_instance_valid(_ice):
		_ice.queue_free()
