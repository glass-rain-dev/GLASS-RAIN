extends CharacterBody3D
# Enemy soldier: NavigationAgent pathfinding, line-of-sight perception, squad
# alerting. The body is one skinned mesh on a skeleton (soldier.gd), posed
# procedurally: feet planted by a stride cycle with the pelvis riding over
# them, legs and arms solved to reach (hands stay on the weapon, leave it to
# reload, let go of it in death), a torso that leans, twists onto the target,
# breathes and rocks under fire, a head that finds you. Riflemen shoulder their
# carbines, fire a magazine and reload; every man reacts to where a round hits
# him, staggers under heavy blows, and dies in one of a few ways with his
# weapon falling on its own. Fires straight-line projectiles at a
# slightly-lagged player position so shots stay dodgeable.
# Variants: brute (big heavy gunner), sentry (battlement sniper), runner (fast
# fragile melee), and gargoyle (flying stone terror that orbits at range, keeps
# repositioning on the wing, and rakes the player with short arcane bursts).

const Sfx = preload("res://scripts/sfx.gd")
const Projectile = preload("res://scripts/projectile.gd")
const Shell = preload("res://scripts/shell.gd")
const Pickup = preload("res://scripts/pickup.gd")
const Healthkit = preload("res://scripts/healthkit.gd")
const Main = preload("res://scripts/main.gd")   # run-state perks
const Creep = preload("res://scripts/creep.gd")
const Director = preload("res://scripts/director.gd")   # who gets the aimed shots
const Shield = preload("res://scripts/shield.gd")
const HandGrenade = preload("res://scripts/handgrenade.gd")
const Tex = preload("res://scripts/tex.gd")
const Soldier = preload("res://scripts/soldier.gd")   # the skinned body and its skeleton
const FieldGear = preload("res://scripts/field_gear.gd")
const Drone = preload("res://scripts/drone.gd")       # the hunter-killer drone's airframe
const Erilim = preload("res://scripts/erilim.gd")     # THE ERILIM's airframe
const Missile = preload("res://scripts/missile.gd")   # ...and its missiles
const Ragdoll = preload("res://scripts/ragdoll.gd")   # the body going limp as he dies
const Fx = preload("res://scripts/fx.gd")             # blood, gibs, blasts
const Build = preload("res://scripts/build.gd")
const Hitbox = preload("res://scripts/hitbox.gd")
const Drowned = preload("res://scripts/drowned.gd")
const Burning = preload("res://scripts/burning.gd")   # the water on ACT II's drowned

const DROP_CHANCE := 0.27          # chance to drop an ammo pickup on death
const WILDFIRE_REACH := 6.0        # WILDFIRE: a burning man's death sets alight everyone this near
const WILDFIRE_BURN := 4.5         # ...for as long as a shotgun pellet would
const FIRE_GROUND_TIME := 6.0      # ...and the ground where he falls burns this long
const FIRE_GROUND_RADIUS := 2.4    # ...this wide, lighting whoever stands in it
const HEALTH_DROP_CHANCE := 0.10   # chance to drop a healthkit on death

const MAX_HP := 100.0
const MOVE_SPEED := 4.6
const GRAVITY := 24.0
const SIGHT_RANGE := 85.0
const FOV_DOT := -0.10        # ~190 deg of vision (alert soldiers, wide peripheral)
const CLOSE_RANGE := 16.0     # sense anyone this close regardless of facing (with LOS)
const FIRE_RANGE := 60.0
const FIRE_INTERVAL := 0.68    # a string of aimed shots between reloads (was 0.9 with no reloads: same pressure)
const MAG_ROUNDS := 8          # riflemen fire a magazine, then reload: a window to push
const RELOAD_TIME := 2.1
const FIRE_WINDUP := 0.3      # a visible muzzle-charge tell before a rifleman fires (dodgeable)
const REPATH_TIME := 0.3
const STOP_DIST := 14.0
const SEARCH_REACH := 2.5     # how close to a last-known spot counts as "arrived"

# The elite: a rifleman of the first rank (main.gd ELITE_FROM: a few of the
# line from that wave, most of it by ELITE_BY). Everything a rifleman is, and:
# twice the health, under plate a headshot barely gets through; a head taller,
# black-armoured, a closed helm with a lit chevron for a visor; he fires three
# rounds at a time, tighter than the line's, planted through the burst; and a
# hit does not shake him off you the way it does them. His kind is still
# "rifle" (the carbine, the reload, the cover and the walking are a rifleman's).
const ELITE_HP := 200.0
const ELITE_SCALE := 1.1            # (2.64 m with BODY_SCALE: under the signalman, clear of every 2.9 m overhead)
const ELITE_HEADSHOT := 1.1         # what a round in his helm is worth (a rifleman's head: HEADSHOT)
const ELITE_BURST := 3
const ELITE_BURST_GAP := 0.11       # between the rounds of a burst
const ELITE_FIRE_INTERVAL := 1.75   # a burst's first round to the next tell
const ELITE_MAG := 12               # four bursts, then he reloads: the same window to push
const ELITE_TIGHT := 0.014          # his aimed spread, locked on (a rifleman's: 0.025)...
const ELITE_LOOSE := 0.03           # ...and his pressure fire's (0.05)
const ELITE_CLIMB := 0.3            # each round of a burst this much looser than the one before
const ELITE_FLINCH := 0.5           # of a rifleman's flinch: how long it puts him off, how far it knocks his aim
const ELITE_STAGGER := 80.0         # what must land within a moment to stagger him (a rifleman: 45)
const ELITE_TRACER := Color(1.0, 0.86, 0.62)   # his rounds burn paler than the line's

# Brute variant: a big, slow, heavily-armored heavy gunner
const BRUTE_HP := 450.0
const BRUTE_SCALE := 1.6
const BRUTE_MOVE_SPEED := 4.3
const BRUTE_FIRE_RANGE := 58.0
const BRUTE_STOP := 26.0           # holds at range and shells the player
const BRUTE_FIRE_CD := 2.6         # big and slow
const BRUTE_SHELL_DAMAGE := 45.0   # super destructive to the player
const BRUTE_SHELL_SPEED := 23.4    # slow round -> dodgeable
# How he holds the Maul (chest space): its breech braced on his right hip when he
# fires, laid from there onto the target; carried at low port, muzzle down across
# his left knee, canted in; his left shoulder bladed into the target so his left
# hand reaches over to the carry handle, sliding back along it on patrol.
const BRUTE_HIP := Vector3(0.16, -0.14, -0.17)
const BRUTE_CARRY_AT := Vector3(0.17, -0.11, -0.15)
const BRUTE_CARRY_ROT := Vector3(-0.34, 0.40, -0.12)
const BRUTE_BLADE := -0.35
const BRUTE_HANDLE_CARRY := Vector3(0.0, 0.2, -0.2)     # the left hand's grip on patrol (weapon space)
const BRUTE_PITCH := Vector2(-0.30, 0.55)                # how far the hip hold tips down / up (the shell aims itself)
const BRUTE_BRACE := 0.55                                # s before a shell that he leans in and sinks (the tell)
# The elite brute (is_brute and is_elite; 2026-12-07, asked for: "an elite
# variant of the brute ... start spawning in around wave 16ish"): the first
# rank's heavy. Twice the brute's health under the first rank's black plate, his
# helm taking more of a round (it rings), harder to stagger, and the Maul with
# three barrels: a volley of EBRUTE_VOLLEY shells EBRUTE_VOLLEY_GAP apart, each
# laid on you as it leaves, so a change of direction between them beats it.
# Who is one: main.gd EBRUTE_*.
const EBRUTE_HP := 900.0
const EBRUTE_HEADSHOT := 1.2         # what a round in his helm is worth (a brute's: HEADSHOT, 1.5)
const EBRUTE_STAGGER := 150.0        # what must land within a moment to stagger him (a brute: 45)
const EBRUTE_VOLLEY := 3
const EBRUTE_VOLLEY_GAP := 0.3       # between the shells of a volley
const EBRUTE_FIRE_CD := 3.6          # a volley's first shell to the next (a brute's single: BRUTE_FIRE_CD)
const EBRUTE_SHELL_DAMAGE := 32.0    # each (all three: 96; a brute's one: 45)
const EBRUTE_SHELL_SPEED := 26.0
const EBRUTE_BARRELS := [0.0, 0.13, -0.13]     # each shell's barrel, across the Maul (its muzzle space)
# Runner variant: small, fast, fragile melee skirmisher that jumps
const RUNNER_HP := 35.0
const RUNNER_SCALE := 1.0          # a rifleman's height (0.85 until 2026-11-22: with the slim breacher's kit and the crouch he read as a child)
const RUNNER_MOVE_SPEED := 10.5
const RUNNER_MELEE_RANGE := 2.6
const RUNNER_MELEE_DAMAGE := 12.6
const RUNNER_MELEE_CD := 0.8
const RUNNER_SWING_TIME := 0.25
const RUNNER_CUT_TIME := 0.34      # a runner's own cut, as it is seen (the blow lands as it starts): time to read it (the bare-handed keep the 0.25)
const RUNNER_JUMP_VEL := 9.5
const RUNNER_JUMP_CD := 2.2
const RUNNER_LUNGE_SPEED := 12.5  # the leap at you from a few metres out: low, fast, ~4 m
const RUNNER_LUNGE_UP := 4.0
const RUNNER_LUNGE_TIME := 0.5
# The SubOperative (2026-11-27, asked for: "lesser daybreak-like operatives"
# from about wave 18, "hypermobile, capable of jumping, dont just rush you but
# actually try to secure and maintain distance", "lesser weapons that were
# developed along the way": old Jubilee models escaped, as the bosses are; a
# gun, and a blade if you get into melee range, "but they massively prefer
# gun"; "a living variant, which is faster, and a drowned variant, which is
# much tankier even as it retains high mobility"). Daybreak's armour (soldier.gd
# kind "daybreak", headgear 11) on the garrison's rig, worn and greyer than
# his, the line in the helmet dimmer (a drowned one's blue), carrying the
# line's carbine with a bayonet fixed under it. His kind stays "rifle" (the
# carbine, its reload and its hold are a rifleman's); what he does is
# _subop_engage. He picks a place to fight from (_so_pick: about SUBOP_IDEAL
# off you, where he can see you, higher if it is there, never across you), runs
# there or leaps there (_so_leap_to: a jump and a second one at the top of it),
# and keeps moving across your line once he has it. Closed on, he gives ground
# and leaps back off you (_so_leap_off); with your sights on him he hops aside
# (_so_hop). He fires bursts on the move and in the air (looser there). Within
# reach of the bayonet he drives it into you (_so_cut_tick), then leaps clear.
const SUBOP_HP := 3528.0           # a miniboss: 28% of Wynard's 12600 (2026-12-01, asked for: 60% off the 8820 of 2026-11-29; 150 before that)
const SUBOP_DROWNED_HP := 5040.0     # a drowned one, the tankier: 40% of Wynard's 12600 (2026-12-01: 60% off his whole; 480 before that)
const SUBOP_SCALE := 1.0            # (Daybreak's build at the garrison's height: BODY_SCALE)
const SUBOP_SPEED := 12.6           # living: quicker than your walk (9.98), slower than your sprint (18.06) (10.2 until 2026-12-07)
const SUBOP_DROWNED_SPEED := 9.4    # (7.8 until 2026-12-07)
const SUBOP_RANGE := Vector2(12.0, 30.0)   # the band he fights from...
const SUBOP_IDEAL := 19.0           # ...where in it he wants to be (times his _aggr)
const SUBOP_CLOSE := 9.0            # nearer than this he gives ground; under 0.7 of it he leaps back
const SUBOP_REPICK := Vector2(1.4, 2.6)   # how often he looks again for a better place
const SUBOP_HOLD := Vector2(4.0, 7.0)      # how long he holds a place he can see you from before he moves on
const SUBOP_STAGGER := 400.0        # what must land within a moment to stagger him (a rifleman: 45; 70 until he had a boss's blood, when a stream of fire would have held him staggered)
const SUBOP_DROWNED_STAGGER := 650.0   # (120 until 2026-11-29)
const SUBOP_JUMP := 9.0             # a jump's speed up (yours: 9.4)
const SUBOP_LEAP_REACH := 12.0      # how far across he leaps to a place...
const SUBOP_LEAP_RISE := 5.5        # ...how far up (a jump, and a second at the top of it)...
const SUBOP_LEAP_FAST := 17.0       # ...and the most he goes across in the air (13.5 until 2026-12-07: a flat leap over 10 m was never taken)
const SUBOP_HOP := 11.0             # a hop aside, out of your sights: across... (8.5 until 2026-12-07)
const SUBOP_HOP_UP := 6.0           # ...and up (6.5: lower and quicker now)
const SUBOP_HOP_CD := Vector2(2.0, 3.4)   # between hops (a drowned one's 1.3 times)
const SUBOP_HOP_ODDS := 1.8         # how likely a second, while your sights are on him
const SUBOP_AIMED := 0.06           # rad: your sights this near him and he knows it
const SUBOP_BACK := 14.0            # a leap back off you: across... (12 until 2026-12-07)
const SUBOP_BACK_UP := 7.0          # ...and up (about 7 m, 13 with the second jump)
const SUBOP_BURST := 3
const SUBOP_BURST_GAP := 0.09
const SUBOP_FIRE_INTERVAL := 1.3    # a burst's first round to the next tell
const SUBOP_WINDUP := 0.22          # the tell before a burst (a rifleman's: FIRE_WINDUP)
const SUBOP_MAG := 15               # five bursts
const SUBOP_DAMAGE := 8.0           # a round (a rifleman's: Projectile.DAMAGE, 7.2)
const SUBOP_TIGHT := 0.016          # his aimed spread, locked on...
const SUBOP_LOOSE := 0.034          # ...and his pressure fire's
const SUBOP_CLIMB := 0.25           # each round of a burst this much looser than the last
const SUBOP_AIR_SPREAD := 1.6       # fired in the air, this much looser
const SUBOP_CUT_RANGE := 2.9        # the bayonet's reach
const SUBOP_CUT_DAMAGE := 18.0
const SUBOP_CUT_CD := 1.6
const SUBOP_CUT_TIME := 0.34        # the thrust: drawn back, driven in, recovered...
const SUBOP_CUT_LAND := 0.12        # ...the blow landing this far into it
const SUBOP_LUNGE := 5.5            # the step in behind it (m/s)
# How he moves (2026-12-07, asked for: his leaps were a run in the air, "bicycle
# kick jumps", and he moved in "fairly slow motion"; wanted "grace, speed, and
# velocity ... arasaka cyberninja type movements"): off the ground a split leap,
# tucked somersaults, a deep landing; on it dashes that leave afterimages, and at
# his place bursts across your line and a plant, not a jog from side to side.
const SUBOP_FLIP_ODDS := Vector3(0.35, 0.55, 0.45)   # a somersault on a single leap, a leap back, a hop (a second jump always turns one)
const SUBOP_FLIP_T := 0.56           # the longest a somersault takes (sooner if he will land sooner)...
const SUBOP_FLIP_MIN := 0.3          # ...and with less air than this left, none
const SUBOP_DASH := 25.0             # a dash: m/s as it starts...
const SUBOP_DASH_T := 0.24           # ...falling off over this (about 4.8 m; a drowned one's 0.8 of it)
const SUBOP_DASH_ODDS := 0.5         # out of your sights: a dash on the floor rather than a hop
const SUBOP_GHOST_EVERY := 0.035     # a dash leaves an afterimage of him this often...
const SUBOP_GHOST_LIFE := 0.32       # ...each fading over this
const SUBOP_RUSH := Vector2(0.3, 0.55)    # at his place: a burst across your line this long...
const SUBOP_PLANT := Vector2(0.45, 1.1)   # ...then planted this long, aiming
const SUBOP_CROUCH := 0.36           # how far a hard landing sinks his hips...
const SUBOP_LAND_T := 0.42           # ...and how long he takes coming up out of it
const SUBOP_TURN := 16.0             # how fast he turns onto you (a rifleman: 10)
const SUBOP_TRACER := Color(0.86, 0.92, 1.0)
const SUBOP_DROWNED_TRACER := Color(0.5, 0.78, 1.0)
const SUBOP_VISOR := Color(0.9, 0.94, 1.0)            # the line in the helmet (Daybreak's: daybreak.gd VISOR, at 4)
const SUBOP_DROWNED_VISOR := Color(0.42, 0.7, 1.0)    # (THE RAIN's cold)
const SUBOP_VISOR_GLOW := 3.0
# Gargoyle variant (named for what it once was): the hunter-killer drone
# (drone.gd), an armed flying machine that keeps its distance, constantly
# relocates, and rakes the player with short bursts from a chin-mounted rotary
const GARGOYLE_HP := 52.0          # a little tougher than a runner (35)
const GARGOYLE_SCALE := 1.2      # the drone is flat: this keeps its target the size the gargoyle's was
const GARGOYLE_SPEED := 12.0
const GARGOYLE_FIRE_RANGE := 50.0
const GARGOYLE_PREF_DIST := 24.0   # standoff radius it likes to orbit at
const GARGOYLE_DIST_BAND := 10.0   # how much the standoff radius wanders
const GARGOYLE_HOVER_Y := 7.0      # preferred height above the player
const GARGOYLE_TOP := 28.0        # never held off a face higher than this over you (2026-12-06: drones were found 2.5 km over Breachsite)
const GARGOYLE_REPOS_CD := 1.5     # base time before it jumps to a new orbit spot
const GARGOYLE_FIRE_CD := 2.4      # time between bursts
const GARGOYLE_BURST := 3          # shots per burst
const GARGOYLE_BURST_GAP := 0.13   # spacing of shots within a burst
const GARGOYLE_DAMAGE := 8.1
const GARGOYLE_PROJ_SPEED := 25.2
const GARGOYLE_GATHER := 0.45     # the tell: the barrels spin up and the optic flares this long before a volley
const DRONE_CENTRE := 1.25         # the airframe's height over the bot's origin (rig units)
const DRONE_EYE := Color(1.0, 0.16, 0.08)   # the optic's red
# THE MINELAYER (2026-12-09, asked for: drones that "dont attack but lay mines
# across your pathways"): a drone (is_gargoyle) with no gun and a rack of mines
# under its belly. Every MINE_EVERY it picks a place on your way (_ml_pick: one
# you have walked, Main._trail, MINE_FROM_YOU off you, or ahead of you along
# your way), flies there MINELAYER_DROP_H over it and lets a mine go (mine.gd);
# between, and once Main.MINE_CAP are down, it loiters out at MINELAYER_LOITER.
const MINELAYER_HP := 60.0
const MINELAYER_SPEED := 10.0
const MINELAYER_DROP_H := 3.0        # over the place, as it lets go
const MINELAYER_DROP_R := 1.4        # within this across of it
const MINELAYER_LOITER := Vector2(30.0, 10.0)   # out from you and up, waiting
const MINELAYER_GIVE_UP := 12.0      # a place not reached by then is left
const MINE_EVERY := Vector2(5.0, 8.0)
const MINE_FROM_YOU := Vector2(7.0, 45.0)       # how far off you a mine is laid
const MINE_APART := 4.0              # from any other mine
const MINELAYER_HULL := Color(0.5, 0.42, 0.13)  # its plate: hazard yellow gone dull, not the hunter's olive
# THE ERILIM (2026-12-16, asked for: "flying anti air units who only have a
# small and weak attack while youre on the ground, but rapidly lock onto you and
# barrage you with missiles while youre on the air", "fairly noticeably large",
# "substantial health pools", "largely establish distance from the player via
# slowish hovering away", "they also need line of sight", missiles "very
# quickly with a lockon warning, but can be destroyed by shooting it"; "theyre
# also drones"; "hoverjets rather than rotors and bulk to store the missiles").
# A drone (is_gargoyle) on its own airframe (erilim.gd). It keeps ERILIM_DIST
# off you, ERILIM_HOVER over you, at ERILIM_SPEED (you can run it down), drifting
# round, and further round and up while it can't see you (_er_desired). On the
# ground it has only its light gun (_er_gun). Once you have been off the ground
# ERILIM_AIR in its sight within ERILIM_RANGE, it locks on over ERILIM_LOCK (the
# warning: player.gd missile_warn; landing drains it twice as fast) and fires
# ERILIM_SALVO missiles out of its bays (missile.gd), then reloads (_er_tick).
const ERILIM_HP := 1400.0
const ERILIM_SCALE := Erilim.SCALE   # (6.9 m across its jets: at its standoff a drone is a dot)
const ERILIM_HULL := Color(0.25, 0.28, 0.31)   # blue-grey plate: not the hunter's olive
const ERILIM_EYE := Color(1.0, 0.6, 0.15)      # its optic's amber, red as it locks
const ERILIM_SPEED := 5.5
const ERILIM_DIST := Vector2(38.0, 56.0)
const ERILIM_HOVER := Vector2(10.0, 16.0)
const ERILIM_TOP := 40.0             # the highest it climbs over you to get over what is between
const ERILIM_RANGE := 110.0
const ERILIM_AIR := 0.12            # off the ground this long before it counts (a step down is no flight)
const ERILIM_LOCK := 0.45
const ERILIM_SALVO := 5
const ERILIM_SALVO_GAP := 0.11
const ERILIM_RELOAD := 3.2          # from a salvo's last missile until it can lock again
const ERILIM_GUN_CD := Vector2(1.8, 2.6)
const ERILIM_GUN_DAMAGE := 3.0
const ERILIM_GUN_SPEED := 34.0
const ERILIM_GUN_RANGE := 70.0
const ERILIM_MASS := 0.2            # how far a round knocks it about, against a hunter
# Warden variant: a lean riot trooper, a rifleman's height, crouched behind a
# tall curved ballistic shield. The shield blocks the player's fire outright
# (and shelters whoever he is screening) until its integrity is spent. It
# turns to follow you briskly but no faster than WARDEN_TURN, so a sprinting
# flank close in gets round it; a melee blow on the plate knocks his guard
# wide; blasts go round it. He fights with hand grenades lobbed over the
# shield, and to throw one he has to open his guard; get right up in front of
# him and he drives the shield into you instead.
const WARDEN_HP := 160.0
const WARDEN_SCALE := 1.0
const WARDEN_MOVE_SPEED := 3.6
const WARDEN_STOP := 11.0           # with no one to screen, he holds his own line about here
const WARDEN_SHIELD_HP := 650.0
const WARDEN_CROUCH := 0.13         # rig units: the guard crouch behind the plate
const WARDEN_TURN := 1.75           # rad/s: the fastest the guard can swing round
const WARDEN_SCREEN := 2.4          # metres out in front of the man he covers, toward you
const WARDEN_WARD_REACH := 18.0     # how far he looks for someone to cover
const WARDEN_FIRE_RANGE := 24.0     # the furthest he lobs a grenade
const WARDEN_FIRE_MIN := 4.5        # (closer than this he bashes instead)
const WARDEN_FIRE_CD := 4.6
const WARDEN_THROW_TIME := 1.05     # the whole throw: the pin, the wind-up, the release, the follow-through
const WARDEN_RELEASE := 0.62        # (when in it the grenade leaves his hand)
const WARDEN_BASH_RANGE := 2.9
const WARDEN_BASH_WIND := 0.32
const WARDEN_BASH_CD := 2.4
const WARDEN_BASH_DAMAGE := 14.0
const WARDEN_BASH_PUSH := 10.0
const WARDEN_STUN := 1.3            # a melee blow on the shield knocks the guard aside this long
# --- extreme-range sniper: a telegraphed one-shot threat at range, near-helpless
#     up close (slow, so you can advance on it and it can't just retreat) ---
const SNIPER_HP := 80.0
const SNIPER_SCALE := 1.08
const SNIPER_MOVE_SPEED := 2.6      # deliberately slow: you can run it down
const SNIPER_STOP := 40.0           # backs off (slowly) only when you get inside this
const SNIPER_BLIND := 10.0         # this long without a sight of you and he leaves his spot to find one
const SNIPER_BLIND_ON := 1.5      # ...once he has left it, this long and he walks on
const SENTRY_BLIND := 20.0         # ...and a sentry, this long: a post nobody comes past is no post
const SNIPER_FIRE_RANGE := 135.0    # fires from clear across the map
const SNIPER_FIRE_CD := 4.2         # one careful shot at a time
const SNIPER_CHARGE := 1.82         # the red aim-line telegraph before the shot (1.3 until 2026-12-21, asked for: 40% longer)
const SNIPER_SHOT_DAMAGE := 55.8    # a hit really hurts
const SNIPER_PROJ_SPEED := 189.0    # near-hitscan, but still has travel time at range (157.5 until 2026-11-29, +20%)
const SNIPER_REPORT := 22.0         # his shot's sound carries (play_3d's reach): a crack heard across the map
# his scope's glint (_glint_tick): where it sits on the rifle (the objective's
# face), its size (fixed on screen), how near to looking straight down the
# rifle you must be to see it, how faint while he only has you in his glass,
# and how close he must be before it is let fade (you can see him by then)
const GLINT_AT := Vector3(0.0, 0.122, -0.62)
const GLINT_SIZE := 0.06
const GLINT_CONE := 0.94
const GLINT_IDLE := 0.6
const GLINT_NEAR := 7.0

# A round that lands above the neck does half again. The rifle's aimed laser is
# what lands these reliably; the spread guns catch them by luck.
const HEADSHOT := 1.5
const NECK := 1.55                 # rig units above the feet (times the bot's scale)
# SKULLCRACKER (2026-12-09, asked for): I your headshot stuns him SKULL_STUN; II
# the headshot multiplier up (Main.head_mult); III the round goes on into the
# head of the nearest other man within SKULL_CHAIN, a headshot too (_skull_chain).
const SKULL_STUN := 1.5
const SKULL_CHAIN := 10.0
const SKULL_HALF := 0.5           # III's chained blow is this much of the first (2026-12-10, asked for: it was too strong)
const SKULL_STUN_SLOW := 0.05      # how much of his slide he keeps, stunned (_shock_k)
# --- Signalman: the support officer, who never fires. He hangs back with the
#     handset at his ear and a radio set on his back, its whip antenna over his
#     head, calling the fight in: each call washes a buff aura over the
#     garrison — buffed allies fire faster, slowly knit back together, and glow
#     a war-fury red. Slow and beefy, so he is a high-priority target: silence
#     the radio and the whole line goes quiet. (He was the war drummer until
#     2026-11-06; only his look and voice changed.) ---
const SIGNALMAN_HP := 240.0
const SIGNALMAN_SCALE := 1.15
const SIGNALMAN_MOVE_SPEED := 3.4     # slow: hangs in the backline behind the fight
const SIGNALMAN_STOP := 30.0          # keeps this far off the player, out of the melee
const SIGNALMAN_AURA := 26.0          # buff radius — wide enough to cover the frontline
const SIGNALMAN_PULSE := 0.8          # seconds between calls (each one a buff wave)
# The handset at his right ear, in his head's own space: the earpiece against
# the ear, the mouthpiece by the corner of his mouth.
const HANDSET_EAR := Vector3(0.112, 0.095, 0.012)
const HANDSET_MOUTH := Vector3(0.066, 0.008, -0.082)
# Where his right fist closes on it (head space, as [bar, index side, palm side]):
# round its lower end under his jaw, the fist across it (index back, palm out),
# so the wrist hangs below and the elbow drops before his chest, as a man's does
# on a phone. (Gripped along the handle the wrist sat over the shoulder and the
# elbow could only go up.)
const HANDSET_GRIP := [Vector3(0.078, 0.012, -0.07), Vector3(0.0, -0.25, 1.0), Vector3(1.0, 0.0, 0.0)]
const DROWNED_ROF := 0.62           # THE RAIN's drowned fire on a cooldown ×0.62 (~1.6x faster); a signalman's call did too, until 2026-12-16
const BUFF_LOCK := 2.0              # under a signalman's call, aim locks onto you twice as fast (`_track`, the Erilim's lock)
                                    # ...and their rounds hit 30% harder, burning light red (projectile.gd CALLED_*)
const BUFF_HOLD := 0.6              # the buff lingers this long after the last beat
# --- Artillery: a siege gunner. It never engages directly — it plants at long
#     range and lobs heavy shells on a high arc, painting the ground where each
#     one will land. The shell's arc is solved against the ceiling over the flight
#     path, so the same unit works under a 5 m penthouse roof (where it flattens
#     into a line-drive) as in an open canyon (where it mortars properly). ---
const ARTILLERY_HP := 210.0
const ARTILLERY_SCALE := 1.12
const ARTILLERY_MOVE_SPEED := 2.9      # siege pace: it repositions, it doesn't chase
const ARTILLERY_STOP := 52.0           # holds well back, behind the line (34 until 2026-11-16)
const ARTILLERY_MIN_RANGE := 11.0      # too close to depress the tube: it backs off
const ARTILLERY_FIRE_RANGE := 135.0    # (82 until 2026-11-16, asked for: "a longer range so he can really rain down hell on you")
const ARTILLERY_FIRE_CD := 6.5         # from one salvo's tell to the next
# What makes him the gunner and not a slow brute (2026-11-16, asked for): he
# always knows where you are and shells it from anywhere in his range, over
# whatever you are behind (sight or none), and he walks his rounds in. Each tell
# sends ARTILLERY_SALVO rounds ARTILLERY_SALVO_GAP apart, each aimed where you
# are as it leaves the tube, the first ARTILLERY_WALK[0] metres short on his
# side of you, the next nearer, the last on you: stand still and the third
# lands on you; move and you have outrun two. He stands to fire.
const ARTILLERY_SALVO := 3
const ARTILLERY_SALVO_GAP := 0.5
const ARTILLERY_WALK := [7.0, 3.5, 0.0]
const ARTILLERY_BLIND_MISS := 2.5      # how far off a round may land when he cannot see you (seeing you: his own aim)
const ARTILLERY_NO_ARC := 2.0          # a round with no arc that fits (a roof over him): the salvo is off, and he walks on toward you this long
const ARTILLERY_LOB := 8.0             # the least headroom over him that is a lob: under less, his shot is a line drive, and he fires that only at a man he can see
var _no_arc_t := 0.0
const ARTILLERY_WINDUP := 1.05         # tube glows before it thumps: your cue to move
const ARTILLERY_MAX_APEX := 26.0        # a readable mortar arc under open sky (high enough for his reach: 16 until 2026-11-16); a low roof shrinks it further
const SPAWN_GRACE := 2.0   # nobody opens fire for the first 2s after spawning:
                           # you get a beat to read the room instead of eating a
                           # volley on the loading screen. Every variant gates its
                           # shot on _fire_t, so seeding it here covers them all.
const AIM_LAG := 9.0       # how fast the aim chases the player; lower = more lag = easier to dodge
const SLOW_AIM := 2.2      # how fast the crowd's pressure fire follows you: it lands where you were a moment ago
const LEAD := 0.45         # how much of a moving target an aimed (token) shot leads, with no lock on you...
const LEAD_LOCKED := 0.9   # ...and fully locked on: a sprint (held under LOCK_SPRINT_CAP) is led about 60% of the way
# The lock (how pinned you are, 0..1), by how you move, a second (2026-11-03:
# sprinting used to wipe it in well under a second, so circling at a sprint was
# all but mandatory, and in rooms all but untouchable)
const LOCK_STILL := 0.3        # standing still (was 0.5)
const LOCK_WALK := 0.12        # on the move at a walk (was 0.15)
const LOCK_SPRINT := 0.08      # at a sprint, a slide or in the air it still builds, slowly...
const LOCK_SPRINT_CAP := 0.32  # ...and no further than this (was 0.4 until 2026-11-10: running is a little better cover)
const LOCK_SPRINT_EASE := 0.5  # a lock past that cap eases back down to it this fast
const LOCK_CATCH := 0.7        # how far a locked-on crowd's pressure fire catches up, from where you were to where you are
const LOCK_GLEAM := 0.65      # a lock past this shows as a red gleam over his eyes (_gleam_tick)...
const LOCK_GLEAM_FULL := 0.95 # ...at full here
const LOCK_GLEAM_SIZE := 0.06   # its quad on screen (fixed_size: the marksman's glint is 0.06); the hot point is a tenth of it, the rest its glow
const LOCK_GLEAM_COL := Color(1.0, 0.09, 0.05)   # the glow's red...
const LOCK_GLEAM_HOT := Color(1.0, 0.8, 0.72)    # ...and the point's white heat
const LOCK_GLEAM_GAIN := 2.6  # over 1: it blooms
const LOCK_GLEAM_UP := 0.1    # over the base of his skull, rig units: his eyes
const LOCK_GLEAM_OUT := 0.22  # toward you, out past his helmet
const MAX_TWIST := 1.0     # how far (rad) the torso can twist to hold aim off the body's facing
const BODY_SCALE := 1.2     # the soldier body is built man-sized; the garrison stands taller than you
# Shared ominous accent tying every enemy together: a cursed amber ember that
# glows from soldier visors, equipment lamps, and gargoyle eyes (echoes the torches).
const EYE_GLOW := Color(1.0, 0.46, 0.16)
const ERILIM_DROWNED_HP := 1.6    # (ACT II's drowned Erilim: 2240, not 3080)
const DROWNED_HP := 2.2           # THE RAIN's men: this much tougher than the garrison's

var _move_acc := 0.0        # physics time banked while a distant bot skips its slide
var _hp := MAX_HP
var _hp_max := MAX_HP          # per-variant max (EXECUTIONER threshold)
var _player: Node3D
var _agent: NavigationAgent3D
var _eyes: Marker3D
var _iris: StandardMaterial3D  # unique to this soldier, only for exposed eyes
var _muzzle: Marker3D
var _body_mat: StandardMaterial3D
var _kit_fx: FieldGear
var _shape: CollisionShape3D
var _hitbox: StaticBody3D             # a brute's: the whole of him, for the rounds (he walks on a smaller capsule)
const HITBOX_LAYER := 1 << 9          # rays find it, nothing walks into it (as the Mangler's, the Bad Man's)
const WALK_RADIUS := 0.45             # a brute's walking capsule: through any way the navmesh leaves...
const WALK_HEIGHT := 2.5              # ...and under any door
var _flash: MeshInstance3D
var _flash_light: OmniLight3D
var _blob: MeshInstance3D      # contact shadow disc
static var force_kit := -1        # (the probes: every man built after wears this kit, 0..2; bruteshot.gd KIT)
var _headgear := 0             # 0 covered helmet, 1 bare helmet, 2 none (rolled per soldier); 3 riot, 4 brute, 5 officer's cap, 7 the elite's helm, 8 the gunner's, 9 the marksman's hood, 10 the runner's helmet and night sight, 12 the elite brute's, 13 the brute's gas hood, 14 the runner's hood, 15 the runner's goggles and respirator
var _masked := false
var _fx_t := 0.0
var _can_see := false
var _held := false                 # standing at ease while a pod comes down (Main.soldiers_held)
var _fire_t := 0.0
var _windup_t := 0.0          # basic rifleman: remaining pre-shot charge tell
var _blood_cd := 0.0          # throttle so rapid fire doesn't spew endless blood bursts
var _splat_cd := 0.0          # and a longer one on the splats it throws onto the walls
var _last_hit := 0.0          # the blow that killed him: a big one tears him apart
var _repath_t := 0.0
var _flash_hit := 0.0
var _dead := false
var _base_col := Color(0.26, 0.28, 0.23)   # slate-olive (grim garrison): the weave darkens it a shade
var _last_known := Vector3.ZERO   # last spot the player was seen or heard
var _has_target := false          # do we have any lead to chase?
var _scan_base := 0.0
var _scan_t := 0.0
var is_brute := false             # set before add_child to spawn a brute
var is_elite := false             # set before add_child: a rifleman (or a sentry) of the first rank: armoured, burst-firing; with is_brute, the elite brute (EBRUTE_*)
var is_sentry := false            # set before add_child: holds position and snipes (battlements)
var is_runner := false            # set before add_child: fast fragile melee skirmisher
var is_gargoyle := false          # set before add_child: flying, evasive burst-firer
var is_minelayer := false         # set before add_child, with is_gargoyle: a drone that never fires and lays mines (MINELAYER_*)
var is_erilim := false            # set before add_child, with is_gargoyle: THE ERILIM, the anti-air drone (ERILIM_*)
var is_warden := false            # set before add_child: armoured shield-bearer
var is_sniper := false            # set before add_child: extreme-range marksman
var is_signalman := false         # set before add_child: the buffing support officer (never fires)
var is_artillery := false         # set before add_child: lobs arcing explosive shells
var is_subop := false             # set before add_child: a SubOperative, one of Jubilee's old models (hypermobile, keeps his distance)
var _so_goal := Vector3.INF       # a SubOperative: the place he means to fight from
var _so_pick_t := 0.0             # ...until he looks again for a better one
var _so_bad: Array = []           # ...places lately found out of reach (his road ran out short of them)
var _so_held := 0.0              # ...how long he has held the place he has (he moves on after SUBOP_HOLD)
var _so_hunt := false            # ...nowhere in his band sees you: he is coming to find you (and stops once he does)
var _so_hunt_cd := 0.0           # ...come as near as the navmesh lets him and still blind: he waits this long before he tries again
var _so_stood := Vector3.INF      # ...where he last stood (the air brings him back over it: _subop_engage)
var _so_air := false              # ...in a leap or a hop: the jump carries him, nothing steers
var _so_air_t := 0.0
var _so_second := 0.0             # ...a second jump owed at the top of this one (its speed up), or 0
var _so_hop_cd := 0.0
var _so_cut_t := 0.0              # ...time left on a bayonet thrust (0: none)
var _so_cut_cd := 0.0
var _so_cut_hit := false
var _visor_mat: StandardMaterial3D = null   # ...the line in his helmet (it goes out as he dies)
var _so_flip_t := -1.0             # ...how far into a somersault (<0: none)
var _so_flip_len := 0.0
var _so_flip_axis := Vector3.ZERO  # ...the world's axis he turns about
var _so_flip_f := Transform3D.IDENTITY   # ...the turn as posed this frame (_pose: the pelvis, and the feet with it)
var _so_land_y := 0.0              # ...the floor his leap comes down on
var _so_vy := 0.0                  # ...how fast he was falling, the last tick in the air
var _so_lead := 0                  # ...the leg that leads his leaps
var _so_crouch_t := 9.0            # ...since he landed (he comes up out of the crouch)
var _so_crouch_d := 0.0            # ...and how deep it was
var _so_dash_t := 0.0              # ...a dash's time left, and its way
var _so_dash_dir := Vector3.ZERO
var _so_ghost_t := 0.0
var _so_rush_t := 0.0              # ...at his place: a burst across your line's time left...
var _so_plant_t := 0.0             # ...or how long more he stays planted
var ambient := false              # set before add_child: the title screen's garrison, at ease (no player; never fights)
var amb_watch := Vector3.INF      # set before add_child, with ambient: a point he stands looking at (the title's Wynard), never walking off
var amb_wall := Vector3.INF       # set before add_child, with ambient, on a runner facing away from it: the foot of a wall he leans on (_lean)
var _film: ShaderMaterial = null   # ACT II: the water on a drowned one (drowned.gd); a drone's is its own, and its edge warns of what its dead lamps would have
var drowned := false              # set before add_child: one of THE RAIN's, up out of a puddle (tougher, quicker to fire, cold-eyed)
var infested := false             # set before add_child: raised by THE HOST out of a corpse (tougher, faster, no flinch; its corpse its second form can raise again)
const INFESTED_HP := 5.0           # (12.25 until 2026-12-12, asked for: "12 is unsurvivable"; 1.75 until 2026-11-29)
const INFESTED_SPEED := 1.35        # (a brute half that much more)
const INFESTED_EYE := Color(0.0, 1.0, 0.06)    # the raised dead's eyes: THE HOST's green (a hard yellow until 2026-11-29: they could not be told from the garrison)
const INFESTED_EYE_GLOW := 3.2     # (at 6 with a paler green, the tone mapping washed them toward white: 2026-12-06, asked for "more vividly green")
var _rush := false                 # fights as a runner does: a runner, or any of THE HOST's raised but a brute (set in _ready)
# An infested brute has no use for the Maul's shells (asked for 2026-12-06: they
# "still shoot and they should not"): he runs you down, straight, and clubs you
# with it. The blow is told (reared back over his shoulder) and lands MAUL_LAND
# in, only if you are still in reach: step back and it goes by.
const MAUL_SPEED := 2.0            # x his walk (4.3): about your own walk
const MAUL_RANGE := 1.9            # x his scale (1.92): about 3.6 m
const MAUL_TIME := 0.85            # the blow, reared back to recovered
const MAUL_LAND := 0.45            # ...landing this far in
const MAUL_DAMAGE := 32.0
const MAUL_CD := 1.7
var _maul := false                 # an infested brute (set in _ready)
var _maul_t := 0.0                 # time left on a blow (0: none)
var _maul_hit := false             # ...and whether it has landed
const RISE_TIME := 1.3            # (a raised one) up off the ground: face down, then onto its knees, then up
var rising := 0.0                  # >0: still getting up (set by main.raise_infested)
var _amb_t := 0.0                 # until he next does something
var _amb_home := Vector3.ZERO     # where he was posted; he never strays far from it
var _amb_goal := Vector3.ZERO
var _amb_walk := false
var _amb_face := 0.0              # the way he's turning to
var _amb_sight := 0.0             # shouldering his weapon, looking down it at nothing
var _amb_look := Vector3.ZERO     # what he's looking at down it
var _sniper_aiming := false       # mid red-line telegraph
var _blind_t := 0.0               # a marksman: how long since he last saw you
var _sn_left := false             # ...and he (or a sentry) has left his spot to find you: he walks on as soon as he loses you (SNIPER_BLIND_ON)
var _aim_charge := 0.0            # seconds left before the shot
var _aim_line: MeshInstance3D     # the red trajectory laser (a scene-space mesh)
var _glint: MeshInstance3D        # a marksman: the spark on his scope (_glint_tick)
var _glint_mat: StandardMaterial3D
var _glint_a := 0.0
static var _glint_tex: ImageTexture
var _gleam: MeshInstance3D        # his lock on you, high: a red gleam over his eyes (_gleam_tick)
var _gleam_mat: StandardMaterial3D
var _gleam_a := 0.0
var _gleam_flare := 0.0           # a flash as the lock first comes full
var _gleam_full := false
static var _gleam_tex: ImageTexture
var _buff_t := 0.0                # remaining time under a signalman's aura buff
var _pulse_t := 0.0              # signalman: time until his next call
var _lamp_glow := 0.0            # signalman: the antenna lamp, flaring on each call
var _lamp_mat: StandardMaterial3D  # signalman: the antenna lamp's material
var _shield: StaticBody3D
var _shield_up := true
var _ward: Node3D               # warden: the man he is screening (or null)
var _ward_t := 0.0
var _throw_t := -1.0            # warden: time into a throw, or -1
var _throw_stage := 0            # 0 winding up, 1 the pin out, 2 thrown
var _bash_t := -1.0             # warden: time into a bash, or -1
var _bash_hit := false
var _bash_cd := 0.0
var _stun_t := 0.0              # warden: his guard knocked wide by a melee blow
var _open := 0.0                # warden: how far the guard is open (0 shut, 1 swung wide to throw)
var _jolt := 0.0                # warden: the plate knocked back by hits
var _nade: MeshInstance3D       # warden: the grenade in his hand
var _scale := 1.0
var _anim_off := false             # (a probe's switch: tools/probes/cpuprof.gd OFF=anim)
var _path_goal := Vector3.INF       # the goal last handed to the nav agent (_resubmit)
var _path_age := 0.0
var _ga_tick := -100                # _ground_ahead's last answer, kept a few ticks
var _ga_dir := Vector3.ZERO
var _ga_pos := Vector3.ZERO
var _ga_ok := true
var _ga_q: PhysicsRayQueryParameters3D
var _still_n := 0                   # ticks a man standing still has skipped his slide (_move_lod)
# a drone's pivots (set when it is built) and what its flight rays last found
var _gn_body: Node3D
var _gn_gun: Node3D
var _gn_barrels: Node3D
var _gn_tail: Node3D
var _gn_strobe: Node3D
var _gn_ducts: Array = []
var _gn_rotors: Array = []
var _gn_legs: Array = []
var _g_cast_shown := -1.0           # the cast glow last written to the iris and halo
var _g_ceil_goal := INF             # the ceiling over where it wants to be
var _g_ceil_here := INF             # and over itself
var _g_hop_at := Vector3.INF        # the hop round a wall, or INF with a clear line
var _g_hold := false              # ...and whether it is only holding off the face of what is in the way (no road round it)
var _g_block_at := Vector3.INF      # off the face of what last stood in its line of flight
var _g_dig_t := 0.0                 # till it next makes sure it is not under the ground
var _g_q: PhysicsRayQueryParameters3D
var _g_ex_self: Array[RID] = []
var _g_ex_both: Array[RID] = []
# the rifleman's reload sounds: [fraction of the reload, flag, sound]
const RELOAD_CUES := [[0.13, 1, "ar_mag_out"], [0.68, 2, "ar_mag_in"], [0.76, 4, "ar_bolt"]]
var _off: Array = Soldier.OFFSET                 # this body's bone rests (a brute's limbs sit wider: Soldier.offsets)
var _arm_len := Vector2(Soldier.UPPER, Soldier.FORE)
var _plate_mat: StandardMaterial3D = null        # a brute's iron, an elite's plate: it burns and greys with his cloth (_tint)
var _plate_col := Color.BLACK
var _swing_t := 0.0
var _jump_cd := 0.0
var _burn_t := 0.0            # DRAGON'S BREATH: remaining burn time
var _burn_tick := 0.0
var _fire: Burning = null    # ...and the film of flame on him while it lasts
var _vis_cd := 0.0           # throttle: seconds until the next LOS re-check
# combat personality: per-bot variance so the garrison never moves in lockstep
var _spd_var := 1.0           # stride/speed multiplier
var _aggr := 1.0              # preferred engagement-range multiplier
var _jink_phase := 0.0        # phase of the serpentine approach weave
var _strafe_dir := 1.0        # current jockeying direction
var _strafe_t := 0.0          # time until the strafe direction is reconsidered
var _settle_t := 0.0          # brief plant after firing (move-shoot-move rhythm)
var _aim_twist := 0.0         # torso yaw offset keeping the gun on target while the body faces travel
# gargoyle flight state
var _orbit_ang := 0.0
var _orbit_dir := 1.0
var _orbit_r := 24.0
var _orbit_h := 7.0
var _g_path := PackedVector3Array()   # a drone's way round a wall, along the navmesh
var _g_path_t := 0.0
var _repos_t := 0.0
var _burst_left := 0
var _burst_t := 0.0
var _home := Vector3.ZERO
# the drone's body: rigid parts on pivots (drone.gd), posed every animated
# frame from a handful of numbers by _garg_apply: the airframe's pitch, bank
# and hover bob, the fans' spin and how hard they're working, where the sensor
# head looks, how far into a volley it is (the barrels spinning up), the talons
# tucked or hanging, the knock of a hit
var _g_nodes := {}                   # body, head, gun, barrels, ducts, rotors, legs, tail, strobe
var _g_ember: StandardMaterial3D     # the optic's red iris
var _ml_goal := Vector3.INF          # THE MINELAYER: where it is laying its next mine
var _ml_t := 2.0                     # ...the time before it picks one
var _er_lock := 0.0                  # THE ERILIM: how far its lock on you has come (1: it fires)
var _er_salvo := 0                   # ...missiles still to go in this salvo
var _er_salvo_t := 0.0
var _er_reload := 0.0                # ...until it can lock again
var _er_tube := 0                    # ...the next tube to fire (erilim.gd tube_at)
var _er_gun_t := 2.0                 # ...until its gun's next round
var _er_noses: Array = []            # ...the warheads in its tubes
var _er_plumes: Array = []           # ...its jets' exhaust
var _er_hot: StandardMaterial3D      # ...the nozzles' glowing mouths
var _er_main: Node                   # ...main, for the map's bounds
var _er_shown := -1.0                # ...the lock its optic last showed
var _g_eye := DRONE_EYE              # the optic's colour (THE ERILIM's amber)
var _g_gun_at := Drone.GUN_AT        # where the gun hangs under the head
var _g_mass := 1.0                   # how far a round knocks it about
var _g_girth := 1.3                  # half the room it keeps to itself among the others (_g_apart)
var _ml_age := 0.0                   # ...and how long it has been going for it
var _g_orb: MeshInstance3D           # the heat at the muzzle as the barrels spin up
var _g_halo: MeshInstance3D          # the optic's glow, so it reads at range
var _g_phase := 0.0                  # the fans' angle
var _g_amp := 0.8                    # thrust: how hard the fans are working
var _g_flinch := 0.0
var _g_body := Vector3.ZERO          # the airframe's pitch, yaw, roll
var _g_bob := 0.0
var _g_look := Vector2.ZERO          # the head's pitch and yaw on the airframe
var _g_cast := 0.0
var _g_gather := 0.0                 # how long the current tell has run (0: none)
var _g_trail := 0.0                  # how fast it's going (the talons tuck)
var _g_tail := 0.0                   # the barrels' angle
var _g_hit := Vector3.ZERO
var _g_hitv := Vector3.ZERO
var _g_floor := 0.0                  # where a dead one comes down
var _g_landed := false
var _g_spin := Vector3.ZERO
var _g_dust: CPUParticles3D          # the smoke it trails going down, and the wreck gives off
var _g_drip: CPUParticles3D          # a drowned one's water running off it
var _g_warn := 0.0                   # ...and how lit its edge is
var _g_rotor: AudioStreamPlayer3D    # the fans' whine

# animated rig
var _rig: Node3D
var _upper: Node3D
var _head: Node3D
var _gunarm: Node3D
var _tinted := false         # body colour is currently something other than the base
var _anim_acc := 0.0        # delta banked while the rig is skipping frames
var _anim_phase := 0        # which frame of the cycle this bot animates on
var _think_acc := 0.0       # delta banked while a distant man skips his thinking (_think_now)
var _breath_t := 0.0
var _ready_amt := 0.0
var _prev_yaw := 0.0
var _aim_pitch := 0.0
var _gun_recoil := 0.0
var _aim_pos := Vector3.ZERO   # lagged player position the bot aims/fires at
# the fight director's say (director.gd): whether this one's shots are the aimed
# kind, and how well it has you pinned
var _token := false
var _token_t := 0.0
var _token_rest := 0.0
var _token_wait := 0.0
var _on_screen := true
var _lock := 0.0                 # 0..1: how long it has had you in its sights while you held still
var _slow_aim := Vector3.ZERO    # where pressure fire goes: you, a moment ago
var _aim_init := false

# the death
var _death_t := 0.0

# ---- the skinned body (every man but the gargoyle): see soldier.gd ----
var _sk: Skeleton3D
var _kind := ""
var _field := false              # a standard rifleman or a runner
var _pace := 0.0
var _flight := 0.0
var _jump_right := false
var _lunge_pose := 0.0
var _bank := 0.0
var _body_turn := 0.0
var _gait := 0.0                 # the stride cycle, 0..1 (the right foot plants at 0)
var _gait_w := 0.0               # how much of the stride shows: 0 standing, 1 walking
var _stride := Vector3.FORWARD   # the way the feet are travelling (body space)
var _feet: Array = [Vector3(0.11, 0.09, 0.0), Vector3(-0.11, 0.09, 0.0)]
var _toe: Array = [0.0, 0.0]     # foot pitch: heel strike, toe-off
var _spr := 0.0                  # how much of a sprint his gait is (0 walking, 1 flat out)
var _juke := 0.0                 # runner: how hard he is cutting off his line right now
var _prog_at := Vector3.INF      # unjamming (_unjam): where he last made headway...
var _prog_t := 0.0               # ...and how long ago
var _side_t := 0.0               # a sidestep under way: time left on it
var _side_dir := Vector3.ZERO
var _side_sign := 1.0            # which hand he tries first (his right), turned over by a sidestep that failed
var _side_tried := false         # a sidestep made, and no headway since
var _jam_at := Vector3.INF       # where he last jammed, and how many times running there
var _jam_n := 0
var _skip_n := 0                 # points of his road he is past though the agent is not (_next_point)...
var _skip_i := -1                # ...counted from this one of its,
var _skip_at := Vector3.INF      # which was here
var _squeeze: Array = []         # the comrades he is squeezing past, each with the tick he has to do it by (_squeeze_by)
var _boxed_t := 0.0              # how long he has had nowhere to jockey (_combat_jockey); under 0, on his road instead
var _unjam_f := 0                # the physics frame he last walked his road
var _juke_to := 0.0
var _juke_t := 0.0               # ...what is left of the cut he is making, or the straight before he may make another
var _juke_n := 0                 # ...and the cuts he has still to make in this one dodge
var _nerve := 0.5                # how readily he dodges: 0 comes straight down your sights, 1 never sits in them
var _line := 0.0                 # the way round he is taking to you, off the straight road (+ his left)
var _line_t := 0.0
var _lunge_t := 0.0              # runner: mid-leap
var _crowd := false              # he steers round the men about him (CROWD_MAPS)
var _want_v := Vector3.ZERO      # ...the way he means to walk, as his thinking last left it
var _safe_v := Vector3.ZERO      # ...and the way the navigation server's avoidance says he can
var _safe_f := -9                # (the physics frame it said so)
var _road_v := Vector3.ZERO      # walking his road: the way he means to go at his pace (his velocity only eases toward it)
var _road_k := 0.0               # ...how far it eased this tick
var _road_f := -9                # ...and the physics frame he walked it
var _v0 := Vector3.ZERO          # his velocity before he thought this tick
var _planted: Array = [true, true]
var _pel := Vector3(0.0, 0.935, 0.0)
var _pel_rot := Vector3.ZERO
var _spine_rot := Vector3.ZERO
var _chest_rot := Vector3.ZERO
var _neck_rot := Vector3.ZERO
var _head_rot := Vector3.ZERO
var _look := Vector2.ZERO        # where the head is turned (pitch, yaw)
var _gun_xf := Transform3D.IDENTITY   # the weapon in the chest's space
var _mag_xf := Transform3D.IDENTITY   # the magazine in the weapon's
var _hands: Array = [null, null] # where each hand is wanted (body space), or null: let it hang
var _gun_rot := Vector3.ZERO     # a chest-hung weapon's swing
var _brace := 0.0                # a brute leaning into the Maul in the beat before a shot
var _blade := 0.0                # turned side-on behind a shouldered weapon
var _kick := 0.0                 # a shouldered weapon's recoil, on a spring
var _kickv := 0.0
var _limb_q: Array = []          # the limbs' last solved local rotations (arms, then legs)
# hit reactions, all springs: torso (pitch, yaw, roll), head (pitch, yaw), knees
var _fl := Vector3.ZERO
var _flv := Vector3.ZERO
var _fh := Vector2.ZERO
var _fhv := Vector2.ZERO
var _dip := 0.0
var _dipv := 0.0
var _helm_cd := 0.0             # (an elite's helm rings no oftener than this)
var _stagger_t := 0.0
var _skull_t := 0.0                   # SKULLCRACKER: stunned by your headshot (_skull_stun)
var _last_src := ""                  # what of yours last struck him (Main._src), told to player.gd on_kill as he dies
var _hit_acc := 0.0              # damage taken in the last moment (a shotgun blast is one blow)
var _hit_dir := Vector3.BACK     # the last round's travel (body space)
var _hit_part := 1               # where it struck: 0 head, 1 body, 2 legs
var _hit_dmg := 0.0             # the blow: every round landing within BLOW_MS of the last adds to it (a shotgun's pellets are one blow)
var _hit_ms := 0
var _hit_blast := false          # ...and it was an explosion's
const BLOW_MS := 90
# the rifleman's magazine
var _rounds := MAG_ROUNDS
var _reload_t := -1.0
var _reload_sfx := 0
# the dying
var _d_gun := Transform3D.IDENTITY
var _d_gun_v := Vector3.ZERO
var _d_gun_w := Vector3.ZERO
var _d_gun_rest := false
var _d_thud := false
var _ragdoll = null               # his body under physics as he dies (ragdoll.gd); null for a drone
var _limp_wait := 0               # dead and not limp yet: the physics ticks until he is (_book_limp)
# Men going limp, at most LIMP_PER_TICK a physics tick: a ragdoll costs about a
# millisecond to make, and a charge that killed ten made ten in one frame (a
# hitch, asked about 2026-12-08). The rest hold their last pose a tick or two.
const LIMP_PER_TICK := 3
static var _limp_at := 0           # the tick the next is booked for
static var _limp_used := 0         # how many are booked on it
var _d_chest := Transform3D.IDENTITY   # the chest's last pose (rig space): the dropped gun is written off it
var _grip_cache: Array = []      # this variant's grips, worked out once

func _ready() -> void:
	add_to_group("bots")
	if is_brute:
		_hp = BRUTE_HP
		_scale = BRUTE_SCALE
		_base_col = Color(0.255, 0.096, 0.079)   # oxblood, showing only at his joints under the iron
		if is_elite:
			_hp = EBRUTE_HP
			_base_col = Color(0.085, 0.09, 0.1)   # (the first rank's black serge under the plate)
	elif is_runner:
		_hp = RUNNER_HP
		_scale = RUNNER_SCALE
		_base_col = Color(0.23, 0.235, 0.245)  # urban grey fatigues under black kit (soldier.gd _runner_kit; brown read as bare skin, dark green as the elite's black)
	elif is_gargoyle:
		_hp = GARGOYLE_HP
		_scale = GARGOYLE_SCALE
		_base_col = Color(0.25, 0.27, 0.23)   # olive drab armour, scuffed
		if is_minelayer:
			_hp = MINELAYER_HP
			_base_col = MINELAYER_HULL
			_ml_t = randf_range(1.5, 4.0)
		if is_erilim:
			_hp = ERILIM_HP
			_scale = ERILIM_SCALE
			_base_col = ERILIM_HULL
			_g_eye = ERILIM_EYE
			_g_gun_at = Erilim.GUN_AT
			_g_mass = ERILIM_MASS
			_er_gun_t = randf_range(1.0, 3.0)
	elif is_warden:
		_hp = WARDEN_HP
		_scale = WARDEN_SCALE
		_base_col = Color(0.15, 0.18, 0.25)   # riot navy
	elif is_sniper:
		_hp = SNIPER_HP
		_scale = SNIPER_SCALE
		_base_col = Color(0.14, 0.19, 0.13)   # dark ghillie green
	elif is_artillery:
		_hp = ARTILLERY_HP
		_scale = ARTILLERY_SCALE
		_base_col = Color(0.20, 0.20, 0.17)   # drab siege-crew olive
	elif is_signalman:
		_hp = SIGNALMAN_HP
		_scale = SIGNALMAN_SCALE
		_base_col = Color(0.13, 0.13, 0.14)   # an officer's charcoal serge
	elif is_subop:
		_hp = SUBOP_HP
		_scale = SUBOP_SCALE
		_base_col = Color(0.05, 0.05, 0.056)   # the undersuit's black, under the plate
		_rounds = SUBOP_MAG
	elif is_elite:
		_hp = ELITE_HP
		_scale = ELITE_SCALE
		_base_col = Color(0.085, 0.09, 0.1)    # black serge under the plate
		_rounds = ELITE_MAG
	if drowned:
		# THE RAIN's own: drowned men, the kit black and blue with the wet, harder
		# to put down and on the trigger as if a signalman were always calling
		_hp *= ERILIM_DROWNED_HP if is_erilim else DROWNED_HP
		_base_col = _base_col.lerp(Color(0.1, 0.15, 0.2), 0.65)
		add_to_group("drowned")
		if is_subop:
			_hp = SUBOP_DROWNED_HP
	if is_subop:
		_so_pick_t = randf_range(0.0, 0.6)
		_so_hop_cd = randf_range(1.0, 2.5)
	if infested:
		_hp *= INFESTED_HP
		_base_col = Color(0.0, 0.0, 0.0)   # pitch black through and through (every material: _build_visuals, _pitch)
		add_to_group("infested")
	_rush = is_runner or (infested and not is_brute)   # (THE HOST's raised rush you bare-handed, whatever they were: asked for 2026-11-29)
	_maul = infested and is_brute                      # (...and a brute with the Maul for a club)
	_hp_max = _hp   # remembered for the EXECUTIONER threshold
	# individuality: soldiers and runners vary slightly in height and colouring
	if not (is_brute or is_gargoyle or is_warden or is_sniper or is_signalman or is_artillery or is_elite or is_subop):   # (the first rank stand all one height; the SubOperatives were made so)
		_scale *= randf_range(0.93, 1.05)
		var vshift := randf_range(-0.05, 0.06)
		_base_col = _base_col.lightened(vshift) if vshift > 0.0 else _base_col.darkened(-vshift)
	if not is_gargoyle:
		_scale *= BODY_SCALE   # every man stands a fifth taller than his frame (hitbox and headshot line with him)
	_spd_var = randf_range(0.88, 1.12)
	if infested:
		_spd_var *= lerpf(1.0, INFESTED_SPEED, 0.5 if is_brute else 1.0)
	_aggr = randf_range(0.75, 1.25)
	if is_signalman:
		_pulse_t = randf() * SIGNALMAN_PULSE   # desync so two signalmen never call in lockstep
	_fire_t = SPAWN_GRACE
	_vis_cd = randf() * 0.1   # stagger LOS re-checks so bots don't all raycast together
	_repath_t = randf() * REPATH_TIME   # ...and the path queries, which all landed on one frame
	_anim_phase = randi()   # stagger the animation LOD so a distant crowd never updates in lockstep
	_jink_phase = randf() * TAU
	_nerve = randf()
	_strafe_dir = 1.0 if randf() < 0.5 else -1.0
	_strafe_t = randf_range(0.8, 2.2)
	_build_visuals()
	_build_fx()
	if not is_gargoyle:
		_build_blob()
	_agent = NavigationAgent3D.new()
	Build.props(_agent, {
		path_desired_distance = 1.0, target_desired_distance = 2.0,
		radius = 0.6 if is_brute else (0.35 if is_runner else 0.5),
	})
	add_child(_agent)
	_crowd_setup()
	_player = get_tree().get_first_node_in_group("player")
	_scan_base = rotation.y
	_prev_yaw = rotation.y
	_scan_t = randf() * TAU   # desync idle scans so the garrison doesn't sweep in lockstep
	_breath_t = randf() * TAU   # desync breathing/idle so they aren't in lockstep
	if is_gargoyle:
		_home = global_position
		_orbit_ang = randf() * TAU
		_orbit_dir = 1.0 if randf() < 0.5 else -1.0
		_orbit_r = GARGOYLE_PREF_DIST
		_orbit_h = GARGOYLE_HOVER_Y

func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	return p

func _mesh(parent: Node3D, mat: StandardMaterial3D, sz: Vector3, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	Build.props(m, {
		mesh = bm, position = pos, rotation = Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)),
	})
	# enemies never cast shadows: at high density their ~50-mesh rigs, re-rendered
	# across the sun's shadow cascades, are by far the biggest cost. Cutting them
	# from the shadow passes keeps the world shadow but flattens the density hit.
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

# A tapered cylinder (rt/rb = top/bottom radius) — anatomical limbs, cuffs, barrels.
func _cyl(parent: Node3D, mat: StandardMaterial3D, rt: float, rb: float, h: float, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = rt, bottom_radius = rb, height = h, radial_segments = 12, rings = 1, material = mat,
	})
	Build.props(m, {
		mesh = cm, position = pos, rotation = Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	parent.add_child(m)
	return m

# A sphere or (hemi) dome — rounded joints, skull, helmet crown, lenses.
func _sph(parent: Node3D, mat: StandardMaterial3D, r: float, h: float, pos: Vector3, rot := Vector3.ZERO, hemi := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	Build.props(sm, {radius = r, height = h, radial_segments = 16, rings = 8, is_hemisphere = hemi, material = mat})
	Build.props(m, {
		mesh = sm, position = pos, rotation = Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	parent.add_child(m)
	return m


# A capsule: the organic limb primitive. Tapered cylinders with sphere caps
# were the old way; a capsule is one mesh with no seam.
func _cap(parent: Node3D, mat: StandardMaterial3D, r: float, h: float, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	Build.props(cm, {radius = r, height = h, radial_segments = 12, rings = 4, material = mat})
	Build.props(m, {
		mesh = cm, position = pos, rotation = Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	parent.add_child(m)
	return m

# A torus: a strap or band that actually goes round the limb instead of a
# rectangle hovering beside it. `sq` squashes it for elliptical sections.
func _ring(parent: Node3D, mat: StandardMaterial3D, r: float, t: float, pos: Vector3, rot := Vector3.ZERO, sq := Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	Build.props(tm, {inner_radius = r - t, outer_radius = r + t, rings = 18, ring_segments = 6, material = mat})
	Build.props(m, {
		mesh = tm, position = pos, rotation = Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)),
		scale = sq, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	parent.add_child(m)
	return m

# The rig's surface textures, baked once per process and shared by every enemy
# on the map. Fifty soldiers each baking their own would be fifty times the
# cost for an identical result.
static var _rig_tex := {}
static var _blob_tex: ImageTexture
static var _flash_tex: ImageTexture

static func _rig_textures() -> Dictionary:
	if _rig_tex.is_empty():
		_rig_tex = {
			"cloth": Tex.cloth(501), "plate": Tex.plate(502), "skin": Tex.skin(503),
			"leather": Tex.leather(504), "gunmetal": Tex.gunmetal(505), "camo": Tex.camo(506),
			"canvas": Tex.camo(507, false),
			"ripstop": Soldier.Line.ripstop(),
			"twill": Tex.uniform(508), "enamel": Tex.uniform(509, true),
		}
		_blob_tex = Tex.blob()
		_flash_tex = Tex.flash()
		FieldGear.weather_tile()
	return _rig_tex

# The contact shadow: a soft dark disc under the boots. Enemies cast no real
# shadows (the cost at density is the single biggest line in the frame), and
# without this they float over the ground like paper cut-outs.
func _build_blob() -> void:
	_rig_textures()
	var mat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_texture = _blob_tex, albedo_color = Color(0.0, 0.0, 0.0, 0.62),
		cull_mode = BaseMaterial3D.CULL_DISABLED, no_depth_test = false,
	})
	_blob = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.25, 1.25) * _scale
	qm.material = mat
	_blob.mesh = qm
	_blob.rotation.x = deg_to_rad(-90.0)
	_blob.position.y = 0.035
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blob)

func _build_visuals() -> void:
	if is_gargoyle:
		_build_gargoyle()
		return
	# ---- who this man is: his kit is rolled once, his body comes from the cache ----
	var look := randi()
	# Keep the first rank and the manufactured SubOperatives at regulation
	# height. Leave room under lintels for the taller specialists.
	if not (is_elite or is_subop) and (is_brute or is_warden or is_sniper or is_signalman or is_artillery):
		_scale *= lerpf(0.966, 1.02, float(look >> 16) / 65535.0)
	# his kit, of his type's three (_look_of): the runner's and brute's even, the
	# rifleman's the line's half the time (force_kit: the probes')
	var lk := _look_of({
		"kit3": (look / 29) % 3 if force_kit < 0 else force_kit,
		"kit4": [0, 0, 1, 2][(look / 29) % 4] if force_kit < 0 else force_kit,
		"hr": look % 100, "masked": (look / 100) % 100 < 23, "cap": (look / 3) % 2,
		"goggles": (look / 11) % 3 == 0, "ears": (look / 13) % 2 == 0, "beard": (look / 17) % 3 == 0,
	})
	var built: Dictionary = Soldier.mesh_for(lk, _build_weapon)


	# ---- materials: baked textures, tinted through albedo_color ----
	# The tint is doing double duty. It is the garment colour, and it is also how
	# the body flashes on a hit, glows while burning, pulses under a signalman and
	# greys out as a corpse - all of which write _body_mat.albedo_color. So the
	# textures are neutral and every colour lives here.
	var skin_tone: Color = [Color(0.52, 0.41, 0.35), Color(0.43, 0.33, 0.27),
		Color(0.35, 0.26, 0.21), Color(0.27, 0.2, 0.16)][(look / 7) % 4]
	# the plain rifleman's fatigues are camouflage (2026-11-22: Tex.camo, its blotches
	# tinted by _base_col like the plain twill), every other man's plain twill
	var infantry := _kind == "rifle" and not is_elite and not is_subop
	_body_mat = _rig_mat("camo", _base_col, 2.35, 0.93, 0.0, 0.64) if infantry \
			else _rig_mat("twill", _base_col, 2.1, 0.96, 0.0, 0.77)
	var mats := {
		"cloth": _body_mat,
		"web": _rig_mat("canvas", Color(0.28, 0.26, 0.2), 3.8, 0.96, 0.0, 0.62) if infantry else _rig_mat("cloth", Color(0.14, 0.15, 0.12), 5.0, 0.98, 0.0, 0.7),
		"strap": _rig_mat("leather", Color(0.085, 0.078, 0.07), 5.0, 0.88, 0.0, 0.8),
		"glove": _rig_mat("leather", Color(0.12, 0.10, 0.09), 5.0, 0.82, 0.0, 0.8),
		"skin": _rig_mat("skin", skin_tone, 3.0, 0.7, 0.0, 0.5),
		"metal": _rig_mat("gunmetal", Color(0.30, 0.30, 0.33), 6.0, 0.38, 0.85, 0.4),
		"gun": _rig_mat("gunmetal", Color(0.075, 0.075, 0.085), 5.0, 0.5, 0.6, 0.6),
	}
	if infantry:
		mats["gear"] = _rig_mat("twill", Color(0.206, 0.225, 0.188), 2.85, 0.95, 0.0, 0.65)
		mats["helm"] = _rig_mat("enamel", Color(0.148, 0.158, 0.133), 3.35, 0.76, 0.09, 0.7)
		mats["cover"] = _rig_mat("ripstop", Color(0.17, 0.182, 0.146), 6.1, 0.96, 0.0, 0.73)
		mats["tape"] = _rig_mat("canvas", Color(0.69, 0.61, 0.43), 6.0, 0.94, 0.0, 0.48)
	else:
		mats["gear"] = _rig_mat("plate", Color(0.17, 0.19, 0.15), 2.4, 0.9, 0.03, 0.6)
		mats["cover"] = _rig_mat("cloth", Color(0.15, 0.145, 0.1), 4.2, 0.95, 0.0, 0.9)
		mats["helm"] = _rig_mat("plate", Color(0.105, 0.115, 0.095), 2.6, 0.72, 0.05, 0.6)
		var tape := Color("c29b62")
		if is_signalman or is_warden:
			tape = Color("c04e24")
		elif is_elite or is_subop:
			tape = Color("a7afb6")
		elif is_sniper:
			tape = Color("857656")
		mats["tape"] = _rig_mat("canvas", tape, 3.7, 0.87)
	var rubber := Build.mat({
		# soles, seals, butt pads
		albedo_color = Color(0.045, 0.045, 0.05), roughness = 0.97,
	})
	mats["rubber"] = rubber
	var dark := Build.mat({
		# eye hollows, the mouth, slots: near-black, matte
		albedo_color = Color(0.025, 0.022, 0.022), roughness = 1.0,
	})
	mats["dark"] = dark
	var ember := Build.mat({
		# Identification lamp, visor or illuminated optic. Exposed eyes are lit normally.
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED,
		albedo_color = EYE_GLOW if not drowned else Color(0.62, 0.86, 1.0),
	})
	if infested:
		# THE HOST's raised dead: the embers on their kit burn
		# green, lit far past white so they bloom, the one light on a black body
		ember = Build.mat({
			albedo_color = Color(0.0, 0.25, 0.0), roughness = 1.0, emission_enabled = true,
			emission = INFESTED_EYE, emission_energy_multiplier = INFESTED_EYE_GLOW,
		})
	mats["ember"] = ember
	if "eye" in built.slots and not infested:
		_iris = Build.mat({albedo_texture = Soldier.Line.eyes(), roughness = 0.42, texture_repeat = false})
		mats["eye"] = _iris
	var lens := Build.mat({
		# optic glass, goggles: faint tint, a hard sheen
		albedo_color = Color(0.03, 0.05, 0.06), roughness = 0.08, metallic = 0.6,
	})
	mats["lens"] = lens
	if infantry:
		lens.albedo_color = Color(0.109, 0.148, 0.168)
		lens.metallic = 0.24
		lens.roughness = 0.19
	if infantry or is_runner:
		for slot in Soldier.Line.TINTED:
			mats[slot].vertex_color_use_as_albedo = true
	var wood := Build.mat({albedo_color = Color(0.15, 0.09, 0.06), roughness = 0.9})
	mats["wood"] = wood
	if is_brute:
		# Phosphated steel over oxblood twill. The first rank wears blued
		# plate, with pale enamel rank bars on the helmet and shoulders.
		_plate_col = Color("3a424a") if is_elite else Color("52514b")
		if drowned:
			_plate_col = _plate_col.lerp(Color(0.1, 0.15, 0.2), 0.4)
		if infested:
			_plate_col = _plate_col.lerp(Color(0.2, 0.05, 0.05), 0.3)
		_plate_mat = _rig_mat("enamel", _plate_col, 2.65, 0.65 if is_elite else 0.76, 0.31, 0.55)
		mats["gear"] = _plate_mat
		mats["helm"] = _rig_mat("plate", _plate_col.darkened(0.12), 2.3, 0.61 if is_elite else 0.7, 0.43, 0.44)
		mats["metal"] = _rig_mat("gunmetal", Color("939ba0") if is_elite else Color("9d9077"), 5.2, 0.53, 0.68, 0.43)
		mats["gun"] = _rig_mat("gunmetal", Color("343b40"), 3.75, 0.58, 0.55, 0.42)
		mats["cover"] = _rig_mat("ripstop", Color("262a2e") if is_elite else Color("433d32"), 5.1, 0.93, 0.0, 0.74)
		mats["web"].albedo_color = Color("34383a") if is_elite else Color("514938")
		mats["tape"].albedo_color = Color("888a86") if is_elite else Color("958564")
		if is_elite:
			mats["mark"] = Build.mat({albedo_color = Color("ece9de"), roughness = 0.79})
			mats["mark"].vertex_color_use_as_albedo = true
		for slot in Soldier.Line.TINTED + ["gun", "metal"]:
			mats[slot].vertex_color_use_as_albedo = true
	if is_elite and not is_brute:
		# black plate over black serge, the kit under it black too, and the first
		# rank's mark in bone white: a double chevron on the breast, a stripe over
		# the crown. The plate burns and greys with him (_tint).
		_plate_col = Color("393f46")
		_plate_mat = _rig_mat("plate", _plate_col, 2.4, 0.63, 0.4, 0.54)
		if drowned:
			_plate_col = _plate_col.lerp(Color(0.1, 0.15, 0.2), 0.45)   # (THE RAIN's: the plate blue-black with the wet)
			_plate_mat.albedo_color = _plate_col
		mats["armour"] = _plate_mat
		mats["mark"] = Build.mat({albedo_color = Color("eeeade"), roughness = 0.78})
		mats["gear"] = _rig_mat("enamel", Color("2c3034"), 2.7, 0.75, 0.22, 0.6)
		mats["web"] = _rig_mat("canvas", Color("27282a"), 4.5, 0.97, 0.0, 0.65)
	if is_artillery:
		# the gunner's leather apron, scorched tan (the one warm thing on him, what
		# you pick him out of a line by), and the ochre bands on his bombs
		mats["apron"] = _rig_mat("leather", Color(0.36, 0.25, 0.15), 3.2, 0.78, 0.0, 0.9)
		mats["mark"] = Build.mat({albedo_color = Color(0.72, 0.55, 0.16), roughness = 0.65})
		if drowned:
			(mats["apron"] as StandardMaterial3D).albedo_color = Color(0.36, 0.25, 0.15).lerp(Color(0.1, 0.15, 0.2), 0.55)
	if is_sniper:
		# the ghillie mantle's burlap, dead-grass olive over his dark green: most of
		# what you see of him, so it burns and greys with him (_tint)
		_plate_col = Color(0.31, 0.28, 0.17)
		if drowned:
			_plate_col = _plate_col.lerp(Color(0.1, 0.15, 0.2), 0.55)
		_plate_mat = _rig_mat("cloth", _plate_col, 5.0, 0.98, 0.0, 1.0)
		mats["ghillie"] = _plate_mat
		mats["cover"] = _rig_mat("cloth", Color(0.22, 0.2, 0.13) if not drowned else Color(0.12, 0.14, 0.16), 5.0, 0.98, 0.0, 1.0)
	if is_runner:
		# the runner's (soldier.gd _runner_kit, _head 10): a breacher in black kit
		# (carrier, helmet, night sight, pads) over grey fatigues, a black
		# balaclava, and the runners' orange as his ID (tape, panels), what you
		# know him by across a map, so it burns and greys with him (_tint)
		_plate_col = Color(0.62, 0.29, 0.09)   # (a dull orange; 0.9, 0.38, 0.05 and glowing until 2026-11-21: goofy)
		if drowned:
			_plate_col = _plate_col.lerp(Color(0.1, 0.15, 0.2), 0.55)
		_plate_mat = _rig_mat("cloth", _plate_col, 5.0, 0.8, 0.0, 0.9)
		mats["sash"] = _plate_mat
		mats["blade"] = Build.mat({albedo_color = Color(0.5, 0.51, 0.53), metallic = 0.45, roughness = 0.32})
		mats["edge"] = Build.mat({albedo_color = Color(0.82, 0.84, 0.87), metallic = 0.5, roughness = 0.2})
		var kit := Color(0.075, 0.078, 0.084) if not drowned else Color(0.06, 0.08, 0.1)
		mats["gear"] = _rig_mat("ripstop", kit.lightened(0.038), 5.6, 0.93, 0.0, 0.68)
		mats["gear"].vertex_color_use_as_albedo = true
		(mats["helm"] as StandardMaterial3D).albedo_color = kit.lightened(0.04)
		(mats["web"] as StandardMaterial3D).albedo_color = Color(0.1, 0.1, 0.105)
		mats["bala"] = _rig_mat("twill", Color(0.084, 0.085, 0.09), 4.1, 0.95, 0.0, 0.6)
	if is_subop:
		# Daybreak's plate, an older make: greyer than his and worn dull (a drowned
		# one's blue-black and wet), the black suit under it; the line in the
		# helmet lit dimmer than his, white (a drowned one's THE RAIN's cold blue).
		# The plate is most of what you see of him, so it burns and greys
		# with him (_tint).
		_plate_col = Color("393a3d")
		var rough := 0.66
		if drowned:
			_plate_col = _plate_col.lerp(Color(0.1, 0.15, 0.2), 0.5)
			rough = 0.38
		_plate_mat = _rig_mat("plate", _plate_col, 2.0, rough, 0.32, 0.4)
		mats["plate"] = _plate_mat
		mats["gear"] = _plate_mat
		mats["suit"] = _body_mat
		var hide := Color(0.07, 0.07, 0.076) if not drowned else Color(0.06, 0.075, 0.095)
		mats["boot"] = _rig_mat("leather", hide, 3.0, 0.62, 0.1, 0.8)
		mats["glove"] = _rig_mat("leather", hide, 4.0, 0.6, 0.1, 0.8)
		_visor_mat = Build.mat({albedo_color = Color(0.0, 0.0, 0.0), emission_enabled = true,
			emission = SUBOP_DROWNED_VISOR if drowned else SUBOP_VISOR, emission_energy_multiplier = SUBOP_VISOR_GLOW})
		mats["visor"] = _visor_mat
		mats["blade"] = Build.mat({albedo_color = Color(0.5, 0.51, 0.53), metallic = 0.45, roughness = 0.32})
		mats["edge"] = Build.mat({albedo_color = Color(0.82, 0.84, 0.87), metallic = 0.5, roughness = 0.2})
	if not infantry:
		for k in ["armour", "helm", "gear"]:
			if not (is_brute or is_elite or is_subop) and mats.has(k):
				_fabric(mats[k], "enamel", 2.15 if not is_runner else 1.45)
		_fabric(mats["web"], "canvas", 2.45)
		if is_sniper:
			_fabric(mats["ghillie"], "camo", 1.27)
			_fabric(mats["cover"], "twill", 1.8)
		if is_runner:
			_fabric(mats["sash"], "canvas", 2.3)
		if is_elite or is_artillery:
			_fabric(mats["mark"], "enamel", 1.7)
	if is_sentry:
		mats["tape"].albedo_color = Color("a88750")
		mats["web"].albedo_color = Color("505051")
		mats["cover"] = _rig_mat("canvas", Color("565340") if not is_elite else Color("414349"), 4.8, 0.95, 0.0, 0.73)
	if not (infantry or is_runner or is_brute):
		if is_warden:
			mats["gear"].albedo_color = Color("374047")
			mats["helm"].albedo_color = Color("353b42")
			lens.albedo_color = Color("414b54")
			lens.roughness = 0.27
			lens.metallic = 0.34
		elif is_signalman or is_artillery:
			mats["web"].albedo_color = Color("484437")
			mats["helm"].albedo_color = Color("383a32")
		mats["gun"] = _rig_mat("gunmetal", Color("34383b"), 3.5, 0.58, 0.52, 0.45)
		mats["metal"] = _rig_mat("gunmetal", Color("737679"), 5.2, 0.49, 0.63, 0.48)
		for slot in Soldier.Line.TINTED + ["armour", "plate", "gun", "metal", "mark"]:
			if mats.has(slot):
				mats[slot].vertex_color_use_as_albedo = true
	if drowned:
		for k in ["gear", "web", "strap", "tape", "helm", "cover", "glove", "mark", "skin"]:
			if mats.has(k) and mats[k] != _plate_mat:
				mats[k].albedo_color = mats[k].albedo_color.lerp(Color("2a4b61"), 0.59)
				mats[k].roughness *= 0.56
		_fabric(_body_mat, "twill", 1.7)
		_body_mat.roughness = 0.44
	if infested:
		# THE HOST's raised dead: pitch black through and through, every
		# material on them (cloth, kit, armour, skin) with no more sheen than an
		# edge, so the only light on them is their green eyes (2026-11-29, asked
		# for: dark grey and glossy with yellow eyes, they could not be told from
		# the garrison)
		for k in mats:
			if k != "ember" and mats[k] is StandardMaterial3D:
				_pitch(mats[k])
		# Exposed eyes and sealed optics carry the same green on the raised.
		if "eye" in built.slots:
			mats["eye"] = ember
		_pitch(_body_mat)
		if _plate_mat != null:
			_plate_col = Color(0.0, 0.0, 0.0)   # (_tint works from here)
			_pitch(_plate_mat)
	if is_signalman:
		# the lamp at his antenna's tip and on the set: a dull red that flares
		# hot on every call (_lamp_glow), so you can count him out across a map
		_lamp_mat = Build.mat({
			albedo_color = Color(0.22, 0.03, 0.02), roughness = 0.35, emission_enabled = true,
			emission = Color(1.0, 0.16, 0.07), emission_energy_multiplier = 0.6,
		})
		if infested:
			_lamp_mat.emission = INFESTED_EYE     # (THE HOST's green, like every light on them)
		mats["lamp"] = _lamp_mat

	_rig = Node3D.new()
	add_child(_rig)
	_rig.scale = Vector3.ONE * _scale   # a brute is a scaled-up man on his own wider frame
	var sb = Soldier.new(_gun_rest(), _mag_rest(), _kind)
	_off = sb.off
	_arm_len = Vector2(-(_off[Soldier.FARM_R] as Vector3).y, -(_off[Soldier.HAND_R] as Vector3).y)
	_sk = sb.skeleton()
	var variation := 0.45 if is_elite or is_subop or is_brute else (0.72 if is_runner or is_warden else 1.0)
	var fit := sb.fit_uniform(_sk, look, variation)
	_rig.add_child(_sk)
	if _rush and not is_runner:
		# _bone only copies position and rotation. Keep the raised dead's
		# unused prop hidden even when the rest of the skeleton animates.
		_sk.set_bone_pose_scale(Soldier.GUN, Vector3.ONE * 0.001)
	var mi := MeshInstance3D.new()
	mi.mesh = built["mesh"]
	mi.skin = fit
	_vest_fit = fit.get_bind_pose(Soldier.CHEST).basis.get_scale()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # see _build_blob
	var slots: Array = built["slots"]
	if not infested:
		_kit_fx = FieldGear.new(mi, _jink_phase, drowned)
	for i in slots.size():
		var slot: String = slots[i]
		var source: StandardMaterial3D = mats.get(slot, dark)
		var material: Material = source
		if _kit_fx != null:
			material = _kit_fx.fit(slot, source, _body_mat, _plate_mat, infantry or is_runner)
		mi.set_surface_override_material(i, material)
	_sk.add_child(mi)
	if is_sentry or drowned or infested:
		var state := "infested" if infested else ("drowned" if drowned else "sentry")
		var extra := MeshInstance3D.new()
		extra.skin = fit
		Build.props(extra, {mesh = Soldier.Garrison.layer(sb, state, is_brute),
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		extra.set_surface_override_material(0, mats["web" if infested else "cover"])
		if not infested:
			extra.set_surface_override_material(1, mats["strap" if drowned else "tape"])
		_sk.add_child(extra)
	if drowned and Main.act_two():
		_film = Drowned.film()       # (ACT II's: the water still running down him, lit along its edge)
		Drowned.lay(_sk, _film)
	# markers that ride the bones: the weapon (its muzzle and flash hang off it)
	# and the head
	_gunarm = Node3D.new()
	_rig.add_child(_gunarm)
	_head = Node3D.new()
	_rig.add_child(_head)
	_upper = Node3D.new()      # (the gargoyle's pivots; a man's body is the skeleton)
	_rig.add_child(_upper)
	_rest_pose()

	_shape = CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.4 * _scale
	cs.height = 2.0 * _scale
	if is_warden:
		# a lean man in a crouch: narrower, and no taller than his helmet, so
		# nothing of him stands clear over the top of the plate
		cs.radius = 0.33 * _scale
		cs.height = 1.7 * _scale
	_shape.shape = cs
	_shape.position.y = cs.height * 0.5
	add_child(_shape)
	if is_brute:
		# A brute is wider than the ways the navmesh leaves (made for a 0.5 m man)
		# and taller than a penthouse door, so he wedged in doorways. He walks on
		# a man's capsule now (his head goes through the lintel), and the rounds
		# find all of him on a hitbox the size of him, as the Bad Man's do.
		_hitbox = Hitbox.new()
		Build.props(_hitbox, {body = self, collision_layer = HITBOX_LAYER, collision_mask = 0})
		_hitbox.add_to_group("bot_part")
		var hs := CollisionShape3D.new()
		var hc := CapsuleShape3D.new()
		hc.radius = cs.radius
		hc.height = cs.height
		hs.shape = hc
		hs.position.y = hc.height * 0.5
		_hitbox.add_child(hs)
		add_child(_hitbox)
		cs.radius = WALK_RADIUS
		cs.height = WALK_HEIGHT
		_shape.position.y = WALK_HEIGHT * 0.5
	_eyes = Marker3D.new()
	_eyes.position = Vector3(0.0, 1.74 * _scale, 0.0)
	add_child(_eyes)
	_muzzle = Marker3D.new()
	_muzzle.position = _muzzle_at()
	_gunarm.add_child(_muzzle)
	if is_sniper:
		_build_glint()
	if is_warden:
		_build_warden_shield()

# What he wears, from his rolls (`r`: kit3, kit4, hr, masked, cap, goggles, ears,
# beard; _build_visuals rolls them, warm_jobs walks every one): the key
# soldier.gd caches his mesh under. Sets his _headgear, _masked and _kind.
func _look_of(r: Dictionary) -> Dictionary:
	var kit3: int = r["kit3"]
	var kit4: int = r["kit4"]
	var vary := not (is_brute or is_warden or is_sniper or is_artillery or is_signalman or is_elite or is_runner or is_subop)
	var headgear := 0            # 0 covered helmet, 1 bare helmet, 2 no helmet
	var masked := false
	if vary:
		var hr: int = r["hr"]
		headgear = 0 if hr < 50 else (1 if hr < 72 else 2)
		masked = r["masked"]
	elif is_brute:
		headgear = 12 if is_elite else 4   # his own iron helm (soldier.gd _brute_head); the elite brute's with a lit chevron for its slit
		if not is_elite and kit3 == 1:
			headgear = 13            # a gas hood under a steel pot (soldier.gd _brute_gas_head)
		masked = false
	elif is_warden:
		headgear = 3                 # the riot helmet, its visor down
	elif is_sniper:
		headgear = 9                 # the hood, a hollow for a face, one lit lens (soldier.gd _head, _marksman_kit)
	elif is_signalman:
		headgear = 5                 # an officer's peaked cap (soldier.gd _head)
	elif is_artillery:
		headgear = 8                 # the gunner's brimmed helmet, ear defenders and goggles (soldier.gd _head)
	elif is_elite:
		headgear = 7                 # the closed helm, a lit chevron for its visor (soldier.gd _head)
	elif is_runner:
		# A helmet with a jaw guard and night sight (soldier.gd _head, _runner_kit),
		# or a hood with goggles up; or the helmet bare with goggles and a respirator
		headgear = [10, 14, 15][kit3]
	elif is_subop:
		headgear = 11                # Daybreak's helmet, the line round it (soldier.gd _daybreak_head)
	_headgear = headgear
	_masked = masked
	_kind = _kind_name()
	_field = is_runner or (_kind == "rifle" and not (is_elite or is_subop or is_sentry or _rush))
	# Only include rolls used by this head in its cache key. The old beard
	# roll picks a field scarf. The assault helmet takes a guard or radio
	# boom, while porters and watch caps favour soft kit.
	var scarf := headgear < 3 and not masked and (headgear == 2 or kit4 == 2 or (kit4 == 0 and bool(r["beard"])))
	var lk := {"kind": _kind, "headgear": headgear, "masked": masked, "cap": r["cap"] if headgear == 2 else 0,
		"goggles": headgear < 2 and r["goggles"], "ears": headgear < 2 and r["ears"],
		"holster": _kind != "runner", "scarf": scarf, "gun_rest": _gun_rest(), "mag_rest": _mag_rest()}
	if is_elite:
		lk["elite"] = true
	# which of his type's kits he wears (2026-12-08, asked for: "some model variants for
	# the base soldiers, runners, and brutes"): a plain rifleman's pack, an
	# assaulter's kit or a porter's rucksack (soldier.gd _rifle_kit, _rifle_kit_b);
	# a brute's shell case or a drum on his back (Heavy.carrier). A runner's is his head.
	if _kind == "rifle" and not is_elite and not is_subop:
		lk["kit"] = kit4
	if is_brute and not is_elite and kit3 == 2:
		lk["kit"] = 2
	if is_subop:
		# Daybreak's armour, head to foot (soldier.gd _daybreak_body), round the
		# line's carbine (_build_weapon: his kind is still "rifle")
		lk = {"kind": "daybreak", "headgear": 11, "subop": true, "gun_rest": _gun_rest(), "mag_rest": _mag_rest()}
	return lk

# Every look the garrison can wear, each with a man of its kind to build its
# weapon (main.gd `_warm_up`, behind the title's LOADING card, 2026-12-09, asked
# for): soldier.gd builds a look the first time it is met, about 40 ms with its
# LODs, and a reserve, a raised man or a SubOperative met mid-fight in a new
# look stalled the frame. Returns {"men": the men, free them after; "jobs":
# [[man, look], ...]}, Daybreak's own (daybreak.gd) last, with no man.
static func warm_jobs() -> Dictionary:
	var B: GDScript = load("res://scripts/bot.gd")
	var men := []
	var jobs := []
	var seen := {}
	for flags: Dictionary in [{}, {"is_elite": true}, {"is_runner": true}, {"is_brute": true},
			{"is_brute": true, "is_elite": true}, {"is_warden": true}, {"is_sniper": true},
			{"is_signalman": true}, {"is_artillery": true}, {"is_subop": true}]:
		var man: Node = B.new()
		for k: String in flags:
			man.set(k, flags[k])
		men.append(man)
		for kit3 in 3:
			for kit4 in 3:
				for hr in [0, 60, 90]:
					for bits in 32:
						var lk: Dictionary = man.call("_look_of", {"kit3": kit3, "kit4": kit4, "hr": hr,
							"masked": bits & 1 != 0, "cap": (bits >> 1) & 1, "goggles": bits & 4 != 0,
							"ears": bits & 8 != 0, "beard": bits & 16 != 0})
						var key := str(lk)
						if not seen.has(key):
							seen[key] = true
							jobs.append([man, lk])
	jobs.append([null, {"kind": "daybreak", "headgear": 11}])
	return {"men": men, "jobs": jobs}

func _kind_name() -> String:
	if is_brute: return "brute"
	if is_runner: return "runner"
	if is_warden: return "warden"
	if is_sniper: return "sniper"
	if is_artillery: return "artillery"
	if is_signalman: return "signalman"
	return "rifle"

# Shouldered long guns (the rifleman's carbine, the marksman's rifle) are built
# butt first and ride from the shoulder; everything else hangs off the chest as
# the old weapons did.
func _shouldered() -> bool:
	return _kind == "rifle" or _kind == "sniper"

func _gun_rest() -> Vector3:
	return Soldier.RIFLE_REST if (is_sniper or not (is_brute or is_runner or is_warden or is_artillery or is_signalman)) else Vector3.ZERO

func _mag_rest() -> Vector3:
	if is_sniper:
		return Vector3(0.0, -0.02, -0.36)
	return Soldier.RIFLE_MAG if not (is_brute or is_runner or is_warden or is_artillery or is_signalman) else Vector3.ZERO

func _muzzle_at() -> Vector3:
	match _kind:
		"rifle": return Soldier.RIFLE_MUZZLE
		"sniper": return Vector3(0.0, 0.058, -1.34)
		"brute": return Vector3(0.0, 0.0, -1.22)      # just past the Maul's brake
		"artillery": return Vector3(0.16, 0.36, -0.66)
	return Vector3(0.16, 0.02, -0.82)

# Where each hand closes on the weapon (weapon space), as [bar, index side, palm
# side]; null leaves that hand free.
func _grips() -> Array:
	if not _grip_cache.is_empty():
		return _grip_cache
	_grip_cache = _grips_of()
	return _grip_cache

func _grips_of() -> Array:
	match _kind:
		"rifle":
			if not is_elite and not is_subop:
				return [Soldier.GRIP_R, Soldier.Line.SUPPORT]
			return [Soldier.GRIP_R, Soldier.GRIP_L]
		"sniper":
			return [[Vector3(0.0, -0.045, -0.29), Vector3(0.0, 0.951, -0.309), Vector3(0.7, 0.0, 0.7)],
				[Vector3(0.0, 0.03, -0.58), Vector3(0.0, 0.0, -1.0), Vector3(-0.55, -0.83, 0.0)]]
		"brute":
			# right: the fist round the raked pistol grip, the forearm back to an elbow
			# behind the hip; left: across his belly, palm down over the carry handle,
			# thumb toward him (a left hand over a fore-aft bar has its index side BACK)
			return [[Vector3(0.0, -0.155, -0.07), Vector3(0.0, 0.906, -0.423), Vector3(0.952, -0.129, -0.276)],
				[Vector3(0.0, 0.2, -0.3), Vector3(0.0, 0.0, 1.0), Vector3(-0.304, 0.953, 0.0)]]
		"runner":
			return [[Vector3(0.22, -0.13, -0.2), Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.35, 0.0)], null]
		"warden":
			return [null, null]           # his hands are the shield's and the grenade's (_warden_hands)
		"artillery":
			return [[Vector3(0.2, -0.13, -0.17), Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.0, 0.0)],
				[Vector3(0.05, 0.08, -0.39), Vector3(0.0, 0.643, -0.766), Vector3(-1.0, 0.0, 0.0)]]
		"signalman":
			return [HANDSET_GRIP, null]   # (in his head's space: _handset_hold)
	return [null, null]

# The variant's weapon (and any kit of its own), added to a body being built.
func _build_weapon(b) -> void:
	match _kind:
		"rifle":
			b.build_rifle()
			Soldier.Line.carbine(b)
			if is_elite:
				b.elite_rifle()       # (two magazines clamped together, the white band)
			if is_subop:
				b.subop_rifle()       # (a bayonet fixed under the muzzle)
		"sniper":
			# a long precision rifle: a heavy stock, a long fluted barrel and brake,
			# a big glass optic on rings, a folded bipod, a box magazine
			b.on(Soldier.GUN)
			var G := {Soldier.GUN: 1.0}
			b.rbox("rubber", Vector3(0.044, 0.12, 0.024), Vector3(0.0, -0.004, -0.012), Vector3.ZERO, 5.0, G)
			b.rbox("gun", Vector3(0.048, 0.11, 0.2), Vector3(0.0, -0.002, -0.12), Vector3(3, 0, 0), 4.0, G)
			b.rbox("gun", Vector3(0.044, 0.03, 0.14), Vector3(0.0, 0.06, -0.12), Vector3.ZERO, 5.0, G)
			b.rbox("gun", Vector3(0.05, 0.07, 0.34), Vector3(0.0, 0.03, -0.37), Vector3.ZERO, 6.0, G)
			b.rbox("gun", Vector3(0.03, 0.095, 0.042), Vector3(0.0, -0.035, -0.29), Vector3(-18, 0, 0), 4.0, G)
			b.rbox("gun", Vector3(0.05, 0.05, 0.34), Vector3(0.0, 0.03, -0.66), Vector3.ZERO, 6.0, G)
			b.cyl("metal", 0.013, 0.011, 0.5, Vector3(0.0, 0.058, -1.04), Vector3(90, 0, 0), G, 10)
			b.cyl("gun", 0.02, 0.02, 0.09, Vector3(0.0, 0.058, -1.3), Vector3(90, 0, 0), G, 10)
			for sx in [1.0, -1.0]:
				b.rbox("dark", Vector3(0.006, 0.02, 0.016), Vector3(sx * 0.018, 0.058, -1.29), Vector3.ZERO, 6.0, G)
			for zr in [-0.3, -0.48]:
				b.rbox("gun", Vector3(0.03, 0.05, 0.03), Vector3(0.0, 0.085, zr), Vector3.ZERO, 6.0, G)
			b.cyl("gun", 0.022, 0.022, 0.3, Vector3(0.0, 0.122, -0.39), Vector3(90, 0, 0), G, 14)
			b.cyl("gun", 0.034, 0.026, 0.07, Vector3(0.0, 0.122, -0.57), Vector3(90, 0, 0), G, 14)
			b.cyl("gun", 0.026, 0.03, 0.05, Vector3(0.0, 0.122, -0.21), Vector3(90, 0, 0), G, 14)
			Soldier.Garrison.precision_rifle(b, G)
			b.cyl("metal", 0.011, 0.011, 0.03, Vector3(0.0, 0.155, -0.39), Vector3.ZERO, G, 8)
			# wrapped in burlap like the man (2026-11-17): bands of it round the
			# stock, the fore-end and the barrel, and rags hanging off it
			b.band("cover", Vector3(0.0, -0.002, -0.1), Vector3(0, 0, 1), Vector2(0.033, 0.064), 0.05, Vector3.UP, G)
			b.band("ghillie", Vector3(0.0, 0.03, -0.75), Vector3(0, 0, 1), Vector2(0.034, 0.034), 0.06, Vector3.UP, G)
			for zb in [-0.88, -1.0, -1.12]:
				b.band("cover" if zb != -1.0 else "ghillie", Vector3(0.0, 0.058, zb), Vector3(0, 0, 1), Vector2(0.021, 0.021), 0.035, Vector3.UP, G)
			for rag: Array in [[-0.76, 0.012, 0.11], [-0.9, -0.01, 0.08], [-1.02, 0.008, 0.1], [-0.14, -0.006, 0.09]]:
				var z: float = rag[0]
				var y0 := 0.054 if z < -0.8 else (0.006 if z < -0.5 else -0.052)
				b.tube("ghillie" if z != -0.9 else "cover", [Vector3(0.0, y0, z), Vector3(float(rag[1]) * 0.5, y0 - float(rag[2]) * 0.5, z + 0.012),
						Vector3(float(rag[1]), y0 - float(rag[2]), z + 0.02)],
					[Vector2(0.017, 0.004), Vector2(0.015, 0.004), Vector2(0.011, 0.003)], Vector3.RIGHT, [G, G, G], 4.0, false, false, 6, 2)
			b.on(Soldier.MAG)
			b.rbox("gun", Vector3(0.036, 0.1, 0.07), Vector3(0.0, -0.05, 0.0), Vector3.ZERO, 6.0, {Soldier.MAG: 1.0})
		"brute":
			# The Maul is built along -Z from the rear of the receiver.
			# Grip and lifting handle match the two targets in _brute_hold.
			# Heavy.maul supplies the feed drums, barrel jacket and brakes.
			b.on(Soldier.GUN)
			var G := {Soldier.GUN: 1.0}
			b.rbox("rubber", Vector3(0.11, 0.15, 0.035), Vector3(0.0, -0.02, 0.095), Vector3.ZERO, 5.0, G)
			b.cyl("gun", 0.04, 0.04, 0.08, Vector3(0.0, -0.015, 0.04), Vector3(90, 0, 0), G, 12)
			b.rbox("gun", Vector3(0.15, 0.19, 0.46), Vector3(0.0, -0.01, -0.23), Vector3.ZERO, 7.0, G)
			b.rbox("gun", Vector3(0.13, 0.04, 0.26), Vector3(0.0, 0.1, -0.15), Vector3.ZERO, 6.0, G)
			b.cyl("metal", 0.012, 0.012, 0.15, Vector3(0.0, 0.1, -0.015), Vector3(0, 0, 90), G, 8)
			b.rbox("metal", Vector3(0.05, 0.026, 0.03), Vector3(0.095, 0.03, -0.2), Vector3.ZERO, 6.0, G)
			b.rbox("dark", Vector3(0.006, 0.05, 0.12), Vector3(0.076, 0.015, -0.29), Vector3.ZERO, 6.0, G)
			b.rbox("rubber", Vector3(0.042, 0.15, 0.06), Vector3(0.0, -0.165, -0.065), Vector3(-25, 0, 0), 5.0, G)
			b.rbox("gun", Vector3(0.014, 0.014, 0.08), Vector3(0.0, -0.165, -0.135), Vector3.ZERO, 6.0, G)
			b.rbox("gun", Vector3(0.014, 0.06, 0.014), Vector3(0.0, -0.135, -0.175), Vector3.ZERO, 6.0, G)
			b.rbox("metal", Vector3(0.01, 0.04, 0.012), Vector3(0.0, -0.13, -0.125), Vector3(-15, 0, 0), 6.0, G)
			for z in [-0.13, -0.41]:
				b.rbox("gun", Vector3(0.03, 0.1, 0.035), Vector3(0.0, 0.135, z), Vector3.ZERO, 6.0, G)
			b.cyl("strap", 0.021, 0.021, 0.31, Vector3(0.0, 0.2, -0.27), Vector3(90, 0, 0), G, 10)
			Soldier.Heavy.maul(b, G, is_elite)
		"runner":
			b.on(Soldier.GUN)
			var G := {Soldier.GUN: 1.0}
			# a fighting knife (2026-11-21: it was a machete, and read as medieval):
			# a moulded grip ribbed for the hand, a steel striker at its butt, a
			# finger guard, and a tanto blade of bare satin steel (black it was lost
			# against his kit), its spine straight to the point, its edge straight to
			# the tanto's corner then angled up to it, both ground bright. A big
			# knife, 0.22 m of blade: half the machete's, and it fits his sheath.
			b.rbox("rubber", Vector3(0.03, 0.036, 0.125), Vector3(0.22, -0.13, -0.205), Vector3.ZERO, 3.0, G)        # the grip
			for z in [-0.172, -0.205, -0.238]:
				b.rbox("gun", Vector3(0.033, 0.039, 0.008), Vector3(0.22, -0.13, z), Vector3.ZERO, 4.0, G)            # its ribs
			b.rbox("metal", Vector3(0.026, 0.03, 0.024), Vector3(0.22, -0.13, -0.134), Vector3.ZERO, 4.0, G)          # the striker
			b.rbox("gun", Vector3(0.022, 0.076, 0.016), Vector3(0.22, -0.128, -0.274), Vector3.ZERO, 4.0, G)          # the guard
			var spine := -0.11
			var edge := -0.148
			var pts: Array = []
			var rads: Array = []
			var wts: Array = []
			for t: float in [0.0, 0.2, 0.4, 0.6, 0.8, 0.87, 0.94, 1.0]:      # (one sample on the tanto's corner, so it stays sharp)
				var low := edge if t <= 0.8 else lerpf(edge, spine - 0.004, (t - 0.8) / 0.2)
				pts.append(Vector3(0.22, (spine + low) * 0.5, lerpf(-0.282, -0.5, t)))
				rads.append(Vector2(0.0042 if t < 1.0 else 0.002, maxf((spine - low) * 0.5, 0.003)))
				wts.append(G)
			b.tube("blade", pts, rads, Vector3.UP, wts, 5.0, true, true, 10, 3)
			b.rbox("edge", Vector3(0.0092, 0.008, 0.172), Vector3(0.22, edge + 0.004, -0.369), Vector3.ZERO, 6.0, G)   # the ground edge
			b.rbox("edge", Vector3(0.0092, 0.008, 0.054), Vector3(0.22, (edge + spine - 0.004) * 0.5 + 0.003, -0.478), Vector3(38, 0, 0), 6.0, G)   # ...and the tanto's
		"warden":
			# The riot suit is fitted in Garrison._watch. The grenade sling
			# remains with the thrower's weapon setup.
			b.body(Soldier.CHEST)
			var C := {Soldier.CHEST: 1.0}
			b.band("gear", Vector3(0.0, 1.5, 0.0), Vector3.UP, Vector2(0.095, 0.09), 0.055, Vector3.FORWARD, {Soldier.CHEST: 0.7, Soldier.NECK: 0.3}, 3.0)
			b.strap("strap", [Vector3(0.15, 1.47, -0.11), Vector3(0.04, 1.3, -0.185), Vector3(-0.09, 1.12, -0.17), Vector3(-0.17, 1.0, -0.1)], 0.03, 0.006, Vector3.FORWARD, C)
			for k in 4:
				var p := Vector3(0.12, 1.43, -0.15).lerp(Vector3(-0.12, 1.08, -0.18), float(k) / 3.0) + Vector3(0.0, 0.0, -0.04)
				b.ball("gear", 0.036, p, C)
				b.cyl("metal", 0.013, 0.015, 0.02, p + Vector3(0.0, 0.04, 0.0), Vector3.ZERO, C, 8)
		"artillery":
			# a stubby wide-bore mortar braced across the body, tube canted up so the
			# silhouette reads "indirect fire" at a glance
			b.on(Soldier.GUN)
			var G := {Soldier.GUN: 1.0}
			Soldier.Garrison.mortar(b, G)
			b.rbox("gun", Vector3(0.28, 0.06, 0.26), Vector3(0.16, -0.18, -0.14), Vector3.ZERO, 6.0, G)
			b.cyl("metal", 0.016, 0.016, 0.16, Vector3(0.2, -0.13, -0.17), Vector3(90, 0, 0), G, 8)   # baseplate handle
			b.cyl("strap", 0.02, 0.02, 0.12, Vector3(0.05, 0.08, -0.39), Vector3(-50, 0, 0), G, 8)     # tube grip
			# (the bombs on his back are his body's: soldier.gd _gunner_kit)
		"signalman":
			# a field radio set on a pack frame, high on his back over the vest's
			# own pack: the set in its canvas harness, the battery box under it,
			# dials and a lamp on its top, and a whip antenna off its corner,
			# leaning back over his head with the lamp at its tip
			b.body(Soldier.CHEST)
			var C := {Soldier.CHEST: 1.0}
			var low := {Soldier.SPINE: 0.4, Soldier.CHEST: 0.6}
			for sx in [1.0, -1.0]:
				b.cyl("metal", 0.011, 0.011, 0.64, Vector3(sx * 0.175, 1.26, 0.2), Vector3(4, 0, 0), C, 8)                # the frame's rails
				b.strap("strap", [Vector3(sx * 0.12, 1.47, 0.215), Vector3(sx * 0.125, 1.535, 0.06),
					Vector3(sx * 0.125, 1.5, -0.1), Vector3(sx * 0.12, 1.38, -0.172)], 0.022, 0.006, Vector3.RIGHT, C)   # its shoulder straps
			b.rbox("helm", Vector3(0.33, 0.34, 0.19), Vector3(0.0, 1.33, 0.305), Vector3(4, 0, 0), 6.0, C)               # the set
			b.rbox("gun", Vector3(0.336, 0.014, 0.196), Vector3(0.0, 1.462, 0.296), Vector3(4, 0, 0), 6.0, C)             # its lid seam
			b.rbox("helm", Vector3(0.31, 0.14, 0.18), Vector3(0.0, 1.09, 0.29), Vector3(4, 0, 0), 6.0, low)              # the battery box
			for y in [1.4, 1.22]:
				b.rbox("web", Vector3(0.344, 0.042, 0.204), Vector3(0.0, y, 0.305), Vector3(4, 0, 0), 6.0, C)            # the harness
			b.rbox("web", Vector3(0.05, 0.36, 0.012), Vector3(0.09, 1.25, 0.405), Vector3(4, 0, 0), 6.0, C)
			b.cyl("metal", 0.022, 0.022, 0.03, Vector3(0.07, 1.512, 0.27), Vector3(4, 0, 0), C, 10)                    # dials
			b.cyl("metal", 0.016, 0.016, 0.03, Vector3(0.13, 1.51, 0.32), Vector3(4, 0, 0), C, 10)
			b.cyl("gun", 0.03, 0.03, 0.022, Vector3(0.0, 1.508, 0.33), Vector3(4, 0, 0), C, 12)
			b.cyl("lamp", 0.012, 0.012, 0.016, Vector3(0.075, 1.51, 0.365), Vector3(4, 0, 0), C, 8)                  # the set's lamp
			var mount := Vector3(-0.12, 1.545, 0.36)
			b.cyl("rubber", 0.02, 0.014, 0.09, mount, Vector3(10, 0, 8), C, 10)                                       # the antenna's base
			var up := Basis.from_euler(Vector3(10, 0, 8) * (PI / 180.0)).y
			# The warning lamp must stay seated on the tip. Keep the mast
			# rigid and model the sprung base and whip ferrules.
			for i in 5:
				b.cyl("metal", 0.016, 0.016, 0.006, mount + up * (0.017 + 0.011 * i), Vector3(10, 0, 8), C, 10)
			b.cyl("metal", 0.009, 0.009, 0.03, mount + up * 0.45, Vector3(10, 0, 8), C, 8)
			b.tube("gun", [mount + up * 0.04, mount + up * 0.43, mount + up * 0.87, mount + up * 1.15],
				[Vector2.ONE * 0.007, Vector2.ONE * 0.0058, Vector2.ONE * 0.0045, Vector2.ONE * 0.0038],
				Vector3.RIGHT, [C, C, C, C], 2.0, false, true, 8, 2)
			b.cyl("gun", 0.013, 0.021, 0.04, mount + up * 1.129, Vector3(10, 0, 8), C, 12)
			b.ball("lamp", 0.02, mount + up * 1.15, C)                                                                 # the lamp at its tip
			# the handset at his ear (his head's, so it follows his look) and its
			# cord, over his right shoulder to the set
			var hs: Transform3D = Transform3D(Basis.IDENTITY, b.rest[Soldier.HEAD]) * _handset_xf()
			var HD := {Soldier.HEAD: 1.0}
			var cord := Vector2(0.007, 0.007)
			b.tube("rubber", [Vector3(0.16, 1.46, 0.22), Vector3(0.175, 1.53, 0.08), Vector3(0.16, 1.5, -0.06),
				Vector3(0.12, 1.5, -0.11), hs * Vector3(0.006, -0.088, 0.0)], [cord, cord, cord, cord, cord],
				Vector3.RIGHT, [C, C, C, {Soldier.CHEST: 0.5, Soldier.NECK: 0.5}, HD], 2.0, false, false, 6, 2)
			b.on(Soldier.HEAD)
			b.frame = b.frame * _handset_xf()
			b.rbox("helm", Vector3(0.028, 0.12, 0.036), Vector3(0.008, 0.0, 0.0), Vector3.ZERO, 6.0, HD)               # the handle
			b.rbox("rubber", Vector3(0.012, 0.04, 0.012), Vector3(0.012, 0.012, -0.022), Vector3.ZERO, 4.0, HD)        # press to talk
			b.cyl("helm", 0.03, 0.03, 0.024, Vector3(-0.004, 0.068, 0.0), Vector3(0, 0, 90), HD, 12)                    # earpiece
			b.cyl("rubber", 0.026, 0.026, 0.006, Vector3(-0.018, 0.068, 0.0), Vector3(0, 0, 90), HD, 12)
			b.cyl("helm", 0.024, 0.024, 0.022, Vector3(-0.003, -0.068, 0.0), Vector3(0, 0, 90), HD, 12)                 # mouthpiece
			b.body(Soldier.CHEST)

# Tint the body: the burn, the signalman's pulse, the corpse's grey, and a
# drone's hit flash. A brute is mostly iron, so his plate takes the same change
# (brighter leans it toward the cloth's tint, darker scales it alike), or most of
# him would never show it.
func _tint(c: Color) -> void:
	_body_mat.albedo_color = c
	if _kit_fx != null and _kit_fx.cloth != null:
		_kit_fx.cloth.set_shader_parameter(&"dye", c)
	if _plate_mat == null:
		return
	var b0 := maxf(_base_col.get_luminance(), 0.01)
	var d := c.get_luminance() - b0
	var p := _plate_col.lerp(c, clampf(d * 2.0, 0.0, 1.0)) if d >= 0.0 else _plate_col * (c.get_luminance() / b0)
	p.a = 1.0
	_plate_mat.albedo_color = p
	if _kit_fx != null and _kit_fx.plate != null:
		_kit_fx.plate.set_shader_parameter(&"dye", p)
	if _plate_mat.emission_enabled:
		_plate_mat.emission = p        # (the runner's tape: it burns and greys with the rest)

# A material made pitch black (THE HOST's raised): no colour, no metal, the
# faintest edge of sheen, nothing lit.
func _pitch(m: StandardMaterial3D) -> void:
	if m == null:
		return
	m.albedo_color = Color(0.0, 0.0, 0.0)
	m.metallic = 0.0
	m.metallic_specular = 0.12
	m.roughness = maxf(m.roughness, 0.85)
	m.emission_enabled = false

# A textured rig material. The texture coordinates are baked into the body at
# rest (soldier.gd), so the pattern rides with the limb as it bends; world or
# object triplanar would have the weave sliding over the body as it walked.
func _fabric(mat: StandardMaterial3D, kind: String, uv: float) -> void:
	var tex: Dictionary = _rig_textures()[kind]
	mat.albedo_texture = tex["albedo"]
	mat.roughness_texture = tex["rough"]
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_texture = tex["normal"]
	mat.uv1_scale = Vector3.ONE * uv

func _rig_mat(kind: String, tint: Color, uv: float, rough: float, metal := 0.0, nscale := 1.0) -> StandardMaterial3D:
	var t: Dictionary = _rig_textures()[kind]
	var m := Build.mat({
		albedo_color = tint, albedo_texture = t["albedo"], roughness = rough, roughness_texture = t["rough"],
		roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED, metallic = metal, normal_enabled = true,
		normal_texture = t["normal"], normal_scale = nscale, uv1_scale = Vector3(uv, uv, uv),
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
	})
	return m

# The warden's ballistic shield (shield.gd), and the grenade he takes from his
# bandolier to throw (shown only while it is in his hand).
func _build_warden_shield() -> void:
	_shield = Shield.new()
	add_child(_shield)
	_shield.setup(_scale, WARDEN_SHIELD_HP, self, EYE_GLOW)
	var sx := _shield_xf()
	_shield.transform = Transform3D(sx.basis, sx.origin * _scale)
	var olive := Build.mat({albedo_color = Color(0.24, 0.27, 0.16), roughness = 0.55})
	_nade = MeshInstance3D.new()
	var sm := SphereMesh.new()
	Build.props(sm, {radius = 0.065, height = 0.16, material = olive})
	_nade.mesh = sm
	_nade.visible = false
	_rig.add_child(_nade)

# Where the plate is (rig space): held low and close in his crouch, a little
# higher on the move; swung aside and in while he throws, knocked wide by a
# melee blow, drawn in and driven out in a bash, rocked back by hits.
func _shield_xf() -> Transform3D:
	var pos := Vector3(-0.04, lerpf(0.955, 1.0, _gait_w), -0.47)
	var rot := Vector3(-0.03, 0.0, 0.0)
	pos += Vector3(-0.12, 0.0, 0.1) * _open
	rot.y += 0.6 * _open
	var st := clampf(_stun_t / (WARDEN_STUN * 0.3), 0.0, 1.0)
	pos += Vector3(-0.22, -0.06, 0.14) * st
	rot += Vector3(0.0, 0.95, 0.25) * st
	if _bash_t >= 0.0:
		var b := _bash_t
		pos.z += 0.1 * smoothstep(0.0, WARDEN_BASH_WIND, b) * (1.0 - smoothstep(WARDEN_BASH_WIND, WARDEN_BASH_WIND + 0.06, b)) \
			- 0.17 * smoothstep(WARDEN_BASH_WIND, WARDEN_BASH_WIND + 0.08, b) * (1.0 - smoothstep(WARDEN_BASH_WIND + 0.16, WARDEN_BASH_WIND + 0.45, b))
	pos.z += 0.05 * _jolt
	rot.x += 0.08 * _jolt
	return Transform3D(Basis.from_euler(rot), pos)

# His hands: the left on the shield's handle, the right braced on its edge;
# to throw, the right goes to his bandolier, back over his shoulder, and over.
func _warden_hands(gc: Transform3D) -> void:
	_gun_xf = Transform3D.IDENTITY
	var sx := _shield_xf()
	var up := _shield_up and is_instance_valid(_shield)
	if up:
		_shield.transform = Transform3D(sx.basis, sx.origin * _scale)
	_hands[1] = _grip_xf(sx, Shield.GRIP, -1.0) if up else null
	var rest = _grip_xf(sx, [Vector3(0.27, 0.02, 0.08), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0)], 1.0) if up else null
	var hand = rest
	var show := false
	if _throw_t >= 0.0:
		var u := _throw_t / WARDEN_THROW_TIME
		var from: Transform3D = rest if rest != null else _throw_hand(gc, Vector3(0.21, -0.36, -0.06), 0.2)
		var pouch := _throw_hand(gc, Vector3(0.1, -0.12, -0.2), 0.3)
		var back := _throw_hand(gc, Vector3(0.24, 0.24, 0.17), 2.5)
		var out := _throw_hand(gc, Vector3(0.12, 0.3, -0.44), 1.1)
		if u < 0.16:
			hand = from.interpolate_with(pouch, smoothstep(0.0, 0.16, u))
		elif u < 0.5:
			hand = pouch.interpolate_with(back, smoothstep(0.16, 0.5, u))
		elif u < WARDEN_RELEASE:
			hand = back.interpolate_with(out, smoothstep(0.5, WARDEN_RELEASE, u))
		else:
			hand = out.interpolate_with(from, smoothstep(WARDEN_RELEASE, 1.0, u))
		show = u >= 0.12 and _throw_stage < 2
	_hands[0] = hand
	if _nade == null:
		return                    # (the first pose, before the kit is all on him)
	_nade.visible = show
	if show:
		_nade.position = (hand as Transform3D) * Vector3(-0.026, -0.088, -0.03)

func _throw_hand(gc: Transform3D, pos: Vector3, pitch: float) -> Transform3D:
	return Transform3D(gc.basis * Basis.from_euler(Vector3(pitch, 0.0, -0.25)), gc * pos)

# The warden's own clock: the throw (the pin, the release), the bash, his
# guard knocked wide, the plate settling from hits. Every physics frame.
func _warden_step(delta: float, ppos: Vector3, dist: float) -> void:
	_stun_t = maxf(0.0, _stun_t - delta)
	_bash_cd = maxf(0.0, _bash_cd - delta)
	_jolt = lerpf(_jolt, 0.0, 1.0 - exp(-9.0 * delta))
	var want_open := 0.0
	if _throw_t >= 0.0:
		_throw_t += delta
		var u := _throw_t / WARDEN_THROW_TIME
		want_open = 1.0 if u > 0.08 and u < 0.85 else 0.0
		if _throw_stage == 0 and u >= 0.1:
			_throw_stage = 1
			Sfx.play_3d(self, global_position + Vector3(0.0, 1.4 * _scale, 0.0), "nade_pin", -1.0, randf_range(0.95, 1.05))
		if _throw_stage == 1 and u >= WARDEN_RELEASE:
			_throw_stage = 2
			_release_grenade(ppos)
		if u >= 1.0:
			_throw_t = -1.0
	_open = move_toward(_open, want_open, delta * 4.5)
	# right up in front of him, he drives the shield into you
	if _bash_t < 0.0 and _bash_cd <= 0.0 and _throw_t < 0.0 and _stun_t <= 0.0 and _shield_up and _can_see and dist < WARDEN_BASH_RANGE:
		var to := ppos - global_position
		to.y = 0.0
		if to.length() > 0.01 and to.normalized().dot(-global_transform.basis.z) > 0.6:
			_bash_t = 0.0
			_bash_hit = false
	if _bash_t >= 0.0:
		_bash_t += delta
		if not _bash_hit and _bash_t >= WARDEN_BASH_WIND:
			_bash_hit = true
			var fwd := -global_transform.basis.z
			velocity.x += fwd.x * 5.0
			velocity.z += fwd.z * 5.0
			var at: Vector3 = _shield.global_position if is_instance_valid(_shield) else global_position + Vector3.UP
			Sfx.play_3d(self, at, "shield_bash", 1.0, randf_range(0.95, 1.05))
			var to := _player.global_position - global_position
			to.y = 0.0
			if to.length() < WARDEN_BASH_RANGE + 0.6 and to.length() > 0.01 and to.normalized().dot(fwd) > 0.4:
				_player.take_damage(WARDEN_BASH_DAMAGE, at, self)
				if _player.has_method("launch"):
					_player.launch(to.normalized() * WARDEN_BASH_PUSH + Vector3.UP * 3.5)
		if _bash_t >= WARDEN_BASH_WIND + 0.45:
			_bash_t = -1.0
			_bash_cd = WARDEN_BASH_CD

# Off his fire clock: a grenade, from far enough out (closer, he bashes).
func _warden_attack(dist: float) -> void:
	if _throw_t >= 0.0 or _bash_t >= 0.0 or _stun_t > 0.0:
		return
	if dist > WARDEN_FIRE_MIN and dist < WARDEN_FIRE_RANGE:
		_fire_t = WARDEN_FIRE_CD * (0.6 if not _shield_up else 1.0) * randf_range(0.85, 1.2) * _rof_mul()
		_throw_t = 0.0
		_throw_stage = 0

# The grenade leaves his hand: lobbed onto you (leading you a little, when the
# director has given him the shot) or somewhere about you (when it hasn't),
# under whatever roof there is. No sane lob, and he simply keeps it.
func _release_grenade(ppos: Vector3) -> void:
	var from := _nade.global_position
	var tgt := ppos
	if _token and _player is CharacterBody3D:
		var v := (_player as CharacterBody3D).velocity
		tgt += Vector3(v.x, 0.0, v.z) * 0.75
		tgt += Vector3(randf_range(-0.8, 0.8), 0.0, randf_range(-0.8, 0.8))
	else:
		var a := randf() * TAU
		tgt += Vector3(cos(a), 0.0, sin(a)) * randf_range(1.6, 3.6)
	tgt = _shock_miss(tgt)
	var flat :=Vector2(tgt.x - from.x, tgt.z - from.z).length()
	var apex := minf(clampf(flat * 0.22, 1.0, 4.5), HandGrenade.headroom(self, from, tgt))
	var sol: Array = HandGrenade.solve(from, tgt, apex)
	if sol[0] == Vector3.ZERO:
		return
	var g := HandGrenade.new()
	get_tree().current_scene.add_child(g)
	g.setup(from, sol[0], self, sol[1])
	Sfx.play_3d(self, from, "swing", -5.0, 0.8)

# Knocked off his throw (or killed in it) with the pin already out: the
# grenade drops at his feet, live, and it takes him with it.
func _fumble() -> void:
	if _nade == null or _player == null:
		return
	var g := HandGrenade.new()
	g.fumble = true
	get_tree().current_scene.add_child(g)
	g.setup(_nade.global_position, Vector3(randf_range(-1.0, 1.0), 1.5, randf_range(-1.0, 1.0)), self, 0.25)
	_nade.visible = false
	_throw_stage = 2

# He is screening someone: posted WARDEN_SCREEN out in front of them, on the
# line to you. INF when there's no one to cover (or you're already on top of
# them), and he holds his own line instead.
func _warden_post(ppos: Vector3, delta: float) -> Vector3:
	_ward_t -= delta
	if _ward != null and (not is_instance_valid(_ward) or bool(_ward.get("_dead"))):
		_ward = null
		_ward_t = 0.0
	if _ward_t <= 0.0:
		_ward_t = randf_range(1.2, 1.8)
		_ward = _pick_ward()
	if _ward == null:
		return Vector3.INF
	var w := _ward.global_position
	var to := ppos - w
	to.y = 0.0
	if to.length() < WARDEN_SCREEN + 2.5:
		return Vector3.INF
	return w + to.normalized() * WARDEN_SCREEN

# The nearest gun worth covering: a rifleman, a marksman, a gunner, a signalman
# (not the brutes, the runners or another warden), on his own floor, and not
# already covered by someone else.
func _pick_ward() -> Node3D:
	var best: Node3D = null
	var best_d := WARDEN_WARD_REACH * WARDEN_WARD_REACH
	for b in get_tree().get_nodes_in_group("bots"):
		if b == self or not (b is Node3D) or b.get("is_warden") == null:
			continue
		if b.is_warden or b._rush or b.is_brute or b.is_gargoyle or b.is_sentry or b.ambient or b._dead:
			continue
		var cover = b.get_meta("warded_by") if b.has_meta("warded_by") else null
		if cover != null and cover != self and is_instance_valid(cover) and not bool(cover.get("_dead")):
			continue
		var bp := (b as Node3D).global_position
		if absf(bp.y - global_position.y) > 2.5:
			continue
		var d := global_position.distance_squared_to(bp)
		if d < best_d:
			best_d = d
			best = b
	if best != null:
		best.set_meta("warded_by", self)
	return best

# The shield took a round: the plate rocks back on his arm.
func shield_hit(amount: float) -> void:
	_jolt = minf(_jolt + amount / 50.0, 1.0)

# A melee blow on the plate: his guard is knocked wide, he reels back a step,
# and if he had a grenade's pin out he drops it.
func shield_bashed() -> void:
	if _dead:
		return
	_stun_t = WARDEN_STUN
	_bash_t = -1.0
	_fire_t = maxf(_fire_t, WARDEN_STUN + 0.4)
	if _throw_t >= 0.0:
		if _throw_stage == 1:
			_fumble()
		_throw_t = -1.0
	_dipv += 1.2
	_flv += Vector3(1.0, 0.8, 0.0)
	var back := global_transform.basis.z
	velocity.x += back.x * 3.0
	velocity.z += back.z * 3.0
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.2 * _scale, 0.0), "wyn_clang", -3.0, 0.78)

# The warden's shield just shattered: he stands up out of his crouch, exposed,
# and fights harder.
func shield_down() -> void:
	_shield_up = false
	_open = 0.0
	if _shape != null and _shape.shape is CapsuleShape3D:
		(_shape.shape as CapsuleShape3D).height = 1.95 * _scale   # stood up out of the crouch
		_shape.position.y = 0.975 * _scale

# The drone (drone.gd): its armour tinted like the men's kit (the hull's tint is
# how it flashes when hit, and chars when it goes down), a gunmetal frame, worn
# hazard paint, the red iris of its optic, and the heat that builds at the
# muzzle as the barrels spin up before a volley.
func _build_gargoyle() -> void:
	var tex := _rig_textures()
	_body_mat = _drone_mat(tex["enamel"], _base_col, 2.2, 0.88, 0.24)
	var dark := _drone_mat(tex["gunmetal"], Color(0.2, 0.2, 0.21), 3.2, 0.69, 0.63)
	var black := _drone_mat(tex["gunmetal"], Color(0.055, 0.055, 0.06), 3.2, 0.6, 0.4)
	var hazard := _drone_mat(tex["plate"], Color(0.5, 0.38, 0.12), 3.5, 0.78, 0.1)   # gone dull under the grime
	var glass := Build.mat({albedo_color = Color(0.02, 0.02, 0.025), roughness = 0.06, metallic = 0.3})
	_g_ember = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = _g_eye})
	var disc := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.13, 0.13, 0.14, 0.3), cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	var strobe := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(1.0, 0.62, 0.18),
	})
	var mats := {"hull": _body_mat, "dark": dark, "black": black, "hazard": hazard,
		"glass": glass, "eye": _g_ember, "disc": disc, "strobe": strobe}
	if is_erilim:
		# its jets' hot mouths and their plumes (the plume's falloff is erilim.gd's)
		_er_hot = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(0.78, 0.9, 1.0)})
		mats["hot"] = _er_hot
		mats["plume"] = Build.mat({
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
			blend_mode = BaseMaterial3D.BLEND_MODE_ADD, cull_mode = BaseMaterial3D.CULL_DISABLED,
			albedo_texture = Erilim.plume_tex(), albedo_color = Color(0.45, 0.68, 1.0, 0.85),
		})
		_g_nodes = Erilim.build(mats)
		_er_noses = _g_nodes["noses"]
		_er_plumes = _g_nodes["plumes"]
	else:
		_g_nodes = Drone.build(mats, is_minelayer)
	_rig = Node3D.new()
	add_child(_rig)
	_rig.scale = Vector3.ONE * _scale
	var body: Node3D = _g_nodes["body"]
	body.position = Vector3(0.0, DRONE_CENTRE, 0.0)
	_rig.add_child(body)
	_head = _g_nodes["head"]
	_gunarm = _g_nodes["gun"]
	# its pivots, typed, so the flight's animation doesn't look each up by name every tick
	_gn_body = body
	_gn_gun = _gunarm
	_gn_barrels = _g_nodes["barrels"]
	_gn_tail = _g_nodes["tail"]
	_gn_strobe = _g_nodes["strobe"]
	_gn_ducts = _g_nodes["ducts"]
	_gn_rotors = _g_nodes["rotors"]
	_gn_legs = _g_nodes["legs"]
	_upper = body
	_muzzle = Marker3D.new()
	_muzzle.position = Erilim.MUZZLE if is_erilim else Drone.MUZZLE
	_gunarm.add_child(_muzzle)
	# the heat at the muzzle: a hot core in a soft glow, grown through the tell
	var om := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
		albedo_texture = Fx._glow_tex(), albedo_color = Color(1.0, 0.6, 0.28, 1.0),
	})
	_g_orb = MeshInstance3D.new()
	var oq := QuadMesh.new()
	oq.size = Vector2(0.34, 0.34) * (1.8 if is_erilim else 1.0)
	oq.material = om
	Build.props(_g_orb, {
		mesh = oq, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, position = _muzzle.position,
		visible = false,
	})
	_gunarm.add_child(_g_orb)
	var core := MeshInstance3D.new()
	var cm := SphereMesh.new()
	Build.props(cm, {radius = 0.022, height = 0.044, radial_segments = 8, rings = 4})
	var cmat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(1.0, 0.9, 0.7),
	})
	cm.material = cmat
	core.mesh = cm
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_g_orb.add_child(core)
	# the optic's glow: one red spark is invisible at forty metres
	var hm := om.duplicate() as StandardMaterial3D
	hm.albedo_color = Color(_g_eye.r, _g_eye.g, _g_eye.b, 0.5)
	_g_halo = MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(0.17, 0.17) * (3.0 if is_erilim else 1.0)
	hq.material = hm
	Build.props(_g_halo, {
		mesh = hq, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		position = (Erilim.EYE_AT + Vector3(0.0, 0.0, -0.03)) if is_erilim else (Drone.EYE_AT + Vector3(0.0, 0.0, -0.014)),
	})
	_head.add_child(_g_halo)
	# the fans' whine, rising and falling with how hard they're working
	_g_rotor = AudioStreamPlayer3D.new()
	Build.props(_g_rotor, {
		stream = Sfx._stream("er_jets" if is_erilim else "drone_rotor"), volume_db = -9.0 if is_erilim else -16.0,
		unit_size = 10.0 if is_erilim else 4.0, max_distance = 160.0 if is_erilim else 60.0,
		position = Vector3(0.0, DRONE_CENTRE * _scale, 0.0),
	})
	add_child(_g_rotor)
	_g_rotor.play(randf() * 0.9)
	for s in ["drone_shot", "drone_lock", "drone_hit", "drone_fail", "drone_crash", "er_launch", "er_missile", "er_pop", "er_lock"]:
		Sfx._stream(s)                  # synthesized now, not mid-fight
	if is_minelayer:
		_gunarm.visible = false  # the carrier's magazine is baked into its hull
	_g_phase = randf() * TAU
	if drowned:
		_drowned_frame(disc)
	_garg_apply()
	# the hit box: the airframe's own extent, fans and all, deep enough to take
	# in the talons hanging under it
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = (Erilim.BOX if is_erilim else Vector3(1.55, 0.62, 1.3)) * _scale
	_shape.shape = bs
	_shape.position.y = (DRONE_CENTRE - (0.12 if is_erilim else 0.09)) * _scale
	add_child(_shape)
	_g_girth = bs.size.x * 0.7
	# the others in the air: kept off by steering (_g_apart), never by the physics
	for o in get_tree().get_nodes_in_group("flyer"):
		if o is PhysicsBody3D:
			add_collision_exception_with(o)
			(o as PhysicsBody3D).add_collision_exception_with(self)
	add_to_group("flyer")
	_eyes = Marker3D.new()
	_eyes.position = Vector3(0.0, DRONE_CENTRE * _scale, -0.42 * _scale)
	if is_erilim:
		_eyes.position = (Vector3(0.0, DRONE_CENTRE, 0.0) + Erilim.HEAD_AT + Erilim.EYE_AT + Vector3(0.0, 0.0, -0.2)) * _scale   # (out past its lens: the airframe is in its own way)
	add_child(_eyes)

# A drowned one (ACT II, asked for: they "appear to be only functional bc a veneer
# of water is controlling them, and have no lights on of their own"): a dead
# machine held up in the air by the water on it (drowned.gd). Its fans stand
# still, its optic, strobe, jets and muzzle are dark; what you hear is the
# water. Its edge brightens as the thing in it means to fire (_drowned_look).
func _drowned_frame(disc: Material) -> void:
	_film = Drowned.veneer(0.05 if is_erilim else 0.024, 0.075 if is_erilim else 0.034, 2.4 if is_erilim else 1.0)
	var todo: Array[Node] = [_rig]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		todo.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).material_override == disc:
			n.queue_free()                   # (the blur of a fan that is not turning)
	_gn_strobe.visible = false
	_g_halo.visible = false
	_g_orb.visible = false
	_g_ember.albedo_color = Color(0.03, 0.03, 0.035)
	for p: Node3D in _er_plumes:
		p.visible = false
	if _er_hot != null:
		_er_hot.albedo_color = Color(0.03, 0.035, 0.04)
	Drowned.lay(_rig, _film, [_g_orb, _g_halo, _gn_strobe] + _er_plumes)
	var box: Vector3 = Erilim.BOX if is_erilim else Vector3(1.4, 0.1, 1.2)
	_g_drip = Drowned.drip(self, Vector3(box.x, 0.1, box.z) * _scale * 0.8, Vector3(0.0, DRONE_CENTRE * _scale, 0.0), 46 if is_erilim else 16)
	Build.props(_g_rotor, {stream = Sfx._stream("drown_hover"), pitch_scale = 0.72 if is_erilim else 1.0})
	_g_rotor.play(randf() * 1.5)

# Its water, each time it is animated: the edge lit by whatever its lamps would
# have shown (a volley coming, a lock on you).
func _drowned_look() -> void:
	var w := _g_cast
	if is_erilim:
		w = maxf(w, 1.0 if _er_salvo > 0 else _er_lock)
	elif not is_minelayer and _can_see:
		w = maxf(w, 0.7 * smoothstep(LOCK_GLEAM, LOCK_GLEAM_FULL, _lock))
	w = snappedf(w, 0.02)
	if w != _g_warn:
		_g_warn = w
		_film.set_shader_parameter("warn", w)

# A drone material: the rig's textures laid on in the airframe's own space
# (they ride with it; it has no baked texture coordinates).
func _drone_mat(t: Dictionary, tint: Color, uv: float, rough: float, metal: float) -> StandardMaterial3D:
	var m := Build.mat({
		albedo_color = tint, albedo_texture = t["albedo"], roughness = rough, metallic = metal,
		roughness_texture = t["rough"], roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED,
		normal_enabled = true, normal_texture = t["normal"], normal_scale = 0.8, uv1_triplanar = true,
		uv1_scale = Vector3.ONE * uv,
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
	})
	return m

func _build_fx() -> void:
	_rig_textures()
	# Muzzle flash: a four-point star on a camera-facing quad, added to the scene
	# rather than drawn over it, with a light that only exists for the frame the
	# flash does. The old one was a glowing yellow ball.
	var fmat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
		albedo_texture = _flash_tex, albedo_color = Color(1.0, 1.0, 1.0, 1.0),
	})
	if is_gargoyle:
		fmat.albedo_color = Color(1.0, 0.8, 0.5, 1.0)   # the rotary's flash, small and hot
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flash = MeshInstance3D.new()
	var qm := QuadMesh.new()
	var fs := 0.9 if is_brute else (0.36 if is_gargoyle else 0.55)
	qm.size = Vector2(fs, fs)
	qm.material = fmat
	Build.props(_flash, {
		mesh = qm, position = _muzzle.position, visible = false,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	_gunarm.add_child(_flash)
	_flash_light = OmniLight3D.new()
	Build.props(_flash_light, {
		light_color = Color(1.0, 0.72, 0.38), omni_range = 4.5 if is_brute else 3.2, light_energy = 0.0,
		visible = false, position = _muzzle.position + Vector3(0.0, 0.0, 0.15),
	})
	_gunarm.add_child(_flash_light)

# A man close by just went down: a flinch away from him, and a look at him.
func ally_down(at: Vector3) -> void:
	if _dead or _sk == null or is_gargoyle:
		return
	var d := global_transform.basis.inverse() * (at - global_position)
	_dipv += 0.7
	_flv += Vector3(-0.4, -signf(d.x) * 0.5, 0.0)
	_fhv.y += clampf(atan2(-d.x, -d.z), -1.0, 1.0) * 4.0

# Melee-swing broadcast (only the Bad Man reacts; everyone else ignores it).
func melee_swung(_pos: Vector3) -> void:
	pass

func _exit_tree() -> void:
	if _aim_line != null and is_instance_valid(_aim_line):
		_aim_line.queue_free()   # never leave a sniper's aim line orphaned

# DRAGON'S BREATH: set alight for `t` seconds of burn (shotgun pellets, flames).
func ignite(t: float) -> void:
	if _dead:
		return
	_burn_t = maxf(_burn_t, t)
	if _fire == null and _rig != null:
		_fire = Burning.new(_rig, 0.0 if is_gargoyle else 2.0 * _scale, 1.6 if is_erilim else (1.25 if is_brute else 1.0), _worn(), _bare())

# What lies over all of him, under any fire: SHELLSHOCK's static, the drowned's water.
func _worn() -> Material:
	if _dead:
		return null
	return shock_film() if _shock_t > 0.0 else _film

# ...and what of him never wears any of it: his lights.
func _bare() -> Array:
	return [_glint, _gleam, _flash, _g_orb, _g_halo, _gn_strobe] + _er_plumes

# POINT BLANK (the SMG's first upgrade): a round from close up jolts him off his
# aim, every time, where the ordinary stagger needs a heavy blow and then rests.
# The shot he was lining up is spoiled, his next is pushed back, the aim he had
# built on you is gone and his sights are knocked off you, so the first rounds
# he does get away go wide.
const FLINCH_DELAY := 0.6

# THE HOST's raised: it gets up where the body lay - face down, then a heave
# up onto its knees, jerking, then upright - and only then is it one of them.
func _rise(delta: float) -> void:
	rising = maxf(0.0, rising - delta)
	var u := 1.0 - rising / RISE_TIME
	var up := smoothstep(0.15, 0.55, u) * 0.62 + smoothstep(0.62, 1.0, u) * 0.38
	var jerk := 0.07 * (1.0 - u) * sin(u * 60.0)
	if _rig != null:
		_rig.rotation = Vector3(-PI * 0.5 * (1.0 - up) + jerk, 0.0, jerk * 0.6)
	if not is_on_floor():
		velocity = Vector3(0.0, velocity.y - 20.0 * delta, 0.0)
		move_and_slide()
	if rising <= 0.0 and _rig != null:
		_rig.rotation = Vector3.ZERO

func flinch() -> void:
	if _dead or infested:
		return
	var shaken := ELITE_FLINCH if is_elite or is_subop else 1.0          # (the first rank, and the SubOperatives, are harder to put off)
	_fire_t = maxf(_fire_t, FLINCH_DELAY * shaken)
	_lock *= 1.0 - shaken
	if _windup_t > 0.0:
		_windup_t = 0.0
		if _flash != null:
			_flash.visible = false
			_flash.scale = Vector3.ONE
	var jolt := Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.8), randf_range(-1.0, 1.0)) * 1.6 * shaken
	_aim_pos += jolt
	_slow_aim += jolt
	_dipv += 0.5

# SHELLSHOCK (C4's second mod, wu_c4_shock, 2026-12-08, asked for: anyone a
# charge did not kill, or within twice its reach, "is massively slowed and loses
# all lockon for 10 seconds", and "their shots are massively wide and
# inaccurate for that period"; the Manglers too, mangler.gd). For SHOCK_TIME he moves at SHOCK_SLOW of his
# pace (on the floor, and a drone in the air: a man in mid-leap is left to land
# where his leap was solved to), never leaps, hops or dashes, his `_lock` on you
# is held at nothing, and everything he looses goes wide: every round from
# `_shot_dir` SHOCK_WIDE looser and laid where you were, the marksman's too, and
# a lobbed round or grenade put down SHOCK_MISS off. Bosses are not shocked.
const WADE_PACE := 0.6           # a man's pace up to his chest in the Slums' flood (yours is about a third: player.gd WADING)
const SHOCK_SLOW := 0.16         # (they go about a quarter of their pace: what jostles them adds a little)
const SHOCK_WIDE := 0.3          # (a rifleman's round is 0.05 off at worst)
const SHOCK_MISS := Vector2(5.0, 11.0)

var _shock_t := 0.0

func shellshock(secs: float) -> void:
	if _dead or rising > 0.0:
		return
	_shock_t = maxf(_shock_t, secs)
	_lock = 0.0
	_burst_left = 0
	if _windup_t > 0.0:              # (the blast puts him off the shot he was laying)
		_windup_t = 0.0
		if _flash != null:
			_flash.visible = false
			_flash.scale = Vector3.ONE
	if _sniper_aiming:
		_sniper_cancel_aim()
	_dipv += 1.0
	_shock_fx()

# The tell (asked for the same day: "a faint indicator ... a light grey static
# texture over them to represent disorientation"): SHOCK_SHADER laid over every
# mesh of him (material_overlay), his glint and muzzle flash left alone, until
# the shock wears off or he dies. One material for everyone.
const SHOCK_SHADER := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform float strength = 0.12;    // (faint: a little light on near-black plate reads as a lot)
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void fragment() {
	vec2 cell = floor(FRAGCOORD.xy / 2.0);
	float t = floor(TIME * 22.0);
	float n = hash(cell + vec2(t * 17.0, t * 31.0));
	float roll = 0.8 + 0.2 * step(0.92, hash(vec2(floor(FRAGCOORD.y / 3.0), t)));
	float speck = step(0.6, n);               // (two cells in five: specks, not a coat)
	ALBEDO = vec3(0.7 + 0.2 * n);
	ALPHA = strength * speck * (0.5 + 0.5 * n) * roll;
}"
static var _shock_mat: ShaderMaterial

func _shock_fx() -> void:
	if _fire != null:
		_fire.wear(_worn())
	elif _rig != null:
		Burning.lay(_rig, _worn(), _bare())

static func shock_film() -> ShaderMaterial:
	if _shock_mat == null:
		var sh := Shader.new()
		sh.code = SHOCK_SHADER
		_shock_mat = ShaderMaterial.new()
		_shock_mat.shader = sh
	return _shock_mat

# The static laid over (or taken off) every mesh under `root` but `skip`: the
# Mangler's too (mangler.gd).
# Off, what was under it is put back (`rest`: the drowned's water).
static func shock_overlay(root: Node, on: bool, skip: Array = [], rest: Material = null) -> void:
	Burning.lay(root, shock_film() if on else rest, skip)

# What his slide is scaled by: SHOCK_SLOW while shellshocked, but not in a leap
# or lunge he was already in (it was solved to land where it lands).
func _shock_k() -> float:
	if _skull_t > 0.0 and not _so_air:
		return SKULL_STUN_SLOW                  # (SKULLCRACKER: reeling where he stands)
	if _so_air or _lunge_t > 0.0 or is_gargoyle and _shock_t <= 0.0:
		return 1.0
	if _shock_t > 0.0:
		return SHOCK_SLOW
	return lerpf(1.0, WADE_PACE, smoothstep(0.35, 1.1, Main.wade_depth(global_position))) if Main._wade else 1.0

# A slide, slowed while shellshocked (a drone in all three, a man across).
func _shock_slide() -> void:
	var sk := _shock_k()
	if sk >= 1.0:
		move_and_slide()
		return
	var keep_y := velocity.y
	velocity *= sk
	if not is_gargoyle:
		velocity.y = keep_y
	move_and_slide()
	velocity.x /= sk
	velocity.z /= sk
	if is_gargoyle:
		velocity.y /= sk

# Where a lobbed round or grenade comes down: aimed at `tgt`, or, shellshocked,
# well off it.
func _shock_miss(tgt: Vector3) -> Vector3:
	if _shock_t <= 0.0:
		return tgt
	var a := randf() * TAU
	return tgt + Vector3(cos(a), 0.0, sin(a)) * randf_range(SHOCK_MISS.x, SHOCK_MISS.y)

# A signalman's call washes over us for a spell: our rounds hit harder and burn
# light red, and we pin you twice as fast (BUFF_LOCK, projectile.gd CALLED_*).
# (The hit points it knitted back and the faster fire were cut 2026-12-16,
# asked for: "it sucks".)
# (Signalmen don't buff themselves or each other — only real combatants.)
func apply_buff(t: float) -> void:
	if _dead or is_signalman:
		return
	_buff_t = maxf(_buff_t, t)

func _rof_mul() -> float:
	return DROWNED_ROF if (drowned and not is_subop) else 1.0   # (a drowned SubOperative is tougher, not quicker on the trigger)

# Is he under a signalman's call? (projectile.gd asks, for every round he fires.)
func called_in() -> bool:
	return _buff_t > 0.0 and not _dead

# Is a round landing here a headshot? (The pistol asks, for HEADHUNTER.)
func is_head_point(point: Vector3) -> bool:
	if is_gargoyle or point == Vector3.ZERO:
		return false
	# by where his head is as he stands now (2026-12-15, asked for: a fixed
	# height missed the head of a man crouched, lunging, landing or bent, and
	# counted the plate under it): from just under the skull's base up over
	# his helmet, the band the capsule is struck in round it
	var base := _skull_base()
	if point.y >= base.y - 0.07 * _scale and point.y <= base.y + 0.42 * _scale:
		return true
	# Up close and from under him a round at his head goes into his capsule
	# (as wide as his shoulders: a brute's is 0.77 m) well below it, so follow
	# the line from your eye on through him to see whether it meets the skull.
	# (The garrison's and the infected's blows don't come from your eye.)
	if Main._src in ["garrison", "infected", "host", "storm"]:
		return false
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var dir := (point - cam.global_position).normalized()
	var c := base + Vector3.UP * 0.13 * _scale
	var t := clampf((c - point).dot(dir), 0.0, 0.8 * _scale)   # (only as far as he goes)
	return (point + dir * t).distance_to(c) <= HEAD_R * _scale

# The base of his skull as he is posed (the head bone); stood up straight
# without a skeleton.
const HEAD_R := 0.11   # the skull and helmet, rig units, for a line through him
func _skull_base() -> Vector3:
	if _sk != null and is_instance_valid(_sk):
		return _sk.to_global(_sk.get_bone_global_pose(Soldier.HEAD).origin)
	return global_position + Vector3.UP * (_neck() + 0.03) * _scale

# Where his neck is (rig units): a warden in his crouch carries his head lower.
func _neck() -> float:
	return NECK - (WARDEN_CROUCH if is_warden and _shield_up else 0.0)

# Dead, he still takes what hits him (asked for 2026-12-29): the wound on his
# body and the blood of it, and, till he lies still, a shove. Nothing else: no
# marker, no damage counted, and he stays whole (THE HOST may want him). A round
# comes by Main.shoot_dead, a blast by take_damage.
const DEAD_SHOVE := 0.012        # of the round's damage, a second's speed (m/s) to the piece it strikes...
const DEAD_SHOVE_MOST := 3.0     # ...at most
var _died_f := -1                # the physics tick he died in: that shot was already his death
var _dead_bled := -1000          # when he last bled for one (msec)

func dead_hit(amount: float, point: Vector3, dir: Vector3, piece: Object = null, blast := false) -> void:
	if not _dead or is_gargoyle or _sk == null or not is_visible_in_tree() or Engine.get_physics_frames() == _died_f:
		return
	if piece is RigidBody3D:
		var rb := piece as RigidBody3D
		rb.apply_impulse(dir * minf(amount * DEAD_SHOVE, DEAD_SHOVE_MOST) * rb.mass, point - rb.global_position)
	if _kit_fx != null:
		Soldier.mark_hit(_kit_fx, _sk, _sk.to_local(point), (_sk.global_basis.inverse() * dir).normalized(), false, is_brute, amount, blast)
	var now := Time.get_ticks_msec()
	if blast or now - _dead_bled < 60:
		return
	_dead_bled = now
	Fx.blood(get_tree().current_scene, point, dir, clampf(amount / 40.0, 0.6, 1.3), [get_rid()], randf() < 0.4)

func take_damage(amount: float, point: Vector3) -> void:
	if _dead:
		if Main._blast_at.is_finite() and _ragdoll != null:
			var lies: Vector3 = _ragdoll.pelvis_world()
			dead_hit(amount, lies, (lies - Main._blast_at).normalized(), null, true)
		return
	if Main._src != "":
		_last_src = Main._src
	var head := false
	var raw := amount
	if is_head_point(point):
		amount *= ((EBRUTE_HEADSHOT if is_brute else ELITE_HEADSHOT) if is_elite else HEADSHOT) * Main.head_mult()   # (SKULLCRACKER II)
		head = true
		if Main._src != "" and Main.tier("skullcracker") >= 1:
			_skull_stun()
			if Main.tier("skullcracker") >= 3 and not Main._chaining:
				_skull_chain.call_deferred(raw, Main._src)
		get_tree().call_group("game", "note_headshot")
		if is_elite and _helm_cd <= 0.0:
			# it rang off his helm: sparks and the ring of it, so you know why he is still standing
			_helm_cd = 0.08
			var off := (point - _player.global_position).normalized() if _player != null else Vector3.UP
			Fx.impact(get_tree().current_scene, point, -off, Color(1.0, 0.82, 0.55), 0.75, false, false)
			Sfx.play_3d(self, point, "shield_ping", -5.0, randf_range(1.15, 1.35))
	amount *= Main.mark_mult(self)   # SUNDER: struck by the anti-tank rifle in the last 30 s (main.gd)
	if infested and Main._src == "garrison":
		amount *= INF_TAKEN              # (THE INFECTED: the garrison's blows tell on them)
	# EXECUTIONER: the wounded die faster (Main.execute has the tiers)
	amount = Main.execute(amount, _hp, _hp_max, is_subop, head)   # (a SubOperative is a miniboss: a boss's lines)
	Main.dealt(amount, _hp)
	_hp -= amount
	if is_gargoyle:
		_flash_hit = 0.12                # (a machine's hull; a man only bleeds: 2026-12-26, asked for, as a brute's iron went white all over)
	_gun_recoil = maxf(_gun_recoil, 0.22)   # whole-body flinch (feeds the torso lean)
	_last_hit = amount
	# the wound: a mist and droplets thrown on along the round's path, and a
	# splat on the wall behind and the floor below (throttled so sustained fire
	# doesn't flood it). A gargoyle is stone: it sheds grit, not blood.
	if _blood_cd <= 0.0 and point != Vector3.ZERO:
		_blood_cd = 0.06
		var on := (point - _player.global_position).normalized() if _player != null else Vector3.UP
		var scene := get_tree().current_scene
		if is_gargoyle:
			Fx.impact(scene, point, -on, Color(0.32, 0.32, 0.3), 0.9, false, false)
			Sfx.play_3d(self, point, "drone_hit", -6.0, randf_range(0.88, 1.15))
		else:
			var big := clampf(amount / 40.0, 0.7, 1.5) * (1.5 if head else 1.0)
			Fx.blood(scene, point, on, big, [get_rid()], _splat_cd <= 0.0)
			if _splat_cd <= 0.0:
				_splat_cd = 0.2
	if _kit_fx != null and point != Vector3.ZERO and amount > 0.0:
		var blast := Main._blast_at.is_finite()
		var local := _sk.to_local(point)
		var cam := get_viewport().get_camera_3d()
		var incoming := Vector3(0, 1.26, 0) - local
		if blast:
			incoming = local - _sk.to_local(Main._blast_at)
		elif cam != null and Main._src not in ["garrison", "infected", "host", "storm"]:
			incoming = local - _sk.to_local(cam.global_position)
		if incoming != Vector3.ZERO:
			Soldier.mark_hit(_kit_fx, _sk, local, incoming.normalized(), head, is_brute, raw, blast)
	_react(amount, point)
	_set_alerted()
	if _hp <= 0.0:
		_die()

# There is no detection system any more. The garrison knows where you are from
# the moment it spawns, so this only refreshes the lead. What used to live here
# — a noise broadcast to every bot on every shot, and an alert that recursed
# through the whole garrison inside one frame — was most of the stutter.
func _set_alerted() -> void:
	_has_target = true
	if _player != null:
		_last_known = _player.global_position

# What RUN HISTORY calls him (runstats.gd: the kills by enemy, and who struck you).
func stat_name() -> String:
	var n := "RIFLEMAN"
	if is_subop:
		n = "SUBOPERATIVE"
	elif is_erilim:
		n = "ERILIM"
	elif is_minelayer:
		n = "MINELAYER"
	elif is_gargoyle:
		n = "DRONE"
	elif is_brute:
		n = "ELITE BRUTE" if is_elite else "BRUTE"
	elif is_runner:
		n = "RUNNER"
	elif is_sniper:
		n = "MARKSMAN"
	elif is_artillery:
		n = "ARTILLERY MAN"
	elif is_warden:
		n = "WARDEN"
	elif is_signalman:
		n = "SIGNALMAN"
	elif is_elite:
		n = "ELITE"
	if infested:
		return "INFESTED " + n
	return ("DROWNED " + n) if drowned else n

# Its rounds burn cold (projectile.gd: ACT II's drowned).
func cold_rounds() -> bool:
	return drowned and _film != null

func _die() -> void:
	_dead = true
	_died_f = Engine.get_physics_frames()
	if _kit_fx != null:
		_kit_fx.release()
	if _shock_t > 0.0:
		_shock_t = 0.0
		_shock_fx()
	if drowned and _film != null and not is_gargoyle:
		Drowned.lay(_sk, null)           # (ACT II: the water lets go of him)
		Drowned.let_go(get_tree().current_scene, global_position + Vector3(0.0, 1.1 * _scale, 0.0), 0.8 if is_brute else 0.45)
		Sfx.play_3d(self, global_position + Vector3(0.0, 1.0, 0.0), "drown_drop", -5.0, randf_range(1.15, 1.35))
	if _fire != null:
		_fire.wear(null)
		_fire.out(self)                  # (it burns down over him where he falls)
	if infested:
		# THE HOST's: its creep spreads from under it. It lies where it fell (it
		# melted away until 2026-12-09, QUEEN OF CORPSES: the second form raises
		# the Host's own dead again, hostqueen.gd)
		var at := global_position
		get_tree().create_timer(1.4, false).timeout.connect(func() -> void:
			if Creep.live != null and is_instance_valid(Creep.live):
				Creep.live.add_patch(at, 2.6, 30.0, 0.05))
	# the death: blood and pieces thrown, a pool spreading under the body; a big
	# enough blow (a blast, a brute's worth of lead) tears him apart. A drone is
	# armour plate: it goes down sparking and smoking, and goes up where it lands.
	var gpos := global_position + Vector3(0.0, 1.0 * _scale, 0.0)
	# the anti-tank rifle's round (atrifle.gd, Main._at_round while it strikes)
	# leaves nothing of a man smaller than a brute: no body falls (Fx.pulverize);
	# nor does your C4 (2026-12-09, asked for: "C4 should gore bodies like the
	# anti tank gun: the grenade launcher should not")
	var pulped := (Main._at_round == self or _last_src == "c4") and not (is_brute or is_subop or is_gargoyle)
	if is_gargoyle:
		_g_floor = _floor_below()
	elif pulped:
		Fx.pulverize(get_tree().current_scene, gpos, global_transform.basis * _hit_dir, _scale, _base_col.lightened(0.04), [get_rid()])
	else:
		Fx.gibs(get_tree().current_scene, gpos, _scale, _base_col.lightened(0.04), _last_hit >= 90.0 and _last_src != "launcher", [get_rid()])   # (your launcher's kills fall whole)
	if _aim_line != null and is_instance_valid(_aim_line):
		_aim_line.queue_free()   # the red line dies with the marksman
		_aim_line = null
	if _glint != null:
		_glint.visible = false   # ...and his glass goes dark
		_glint = null
	if _gleam != null:
		_gleam.visible = false
	if _visor_mat != null:
		_visor_mat.emission_energy_multiplier = 0.12   # a SubOperative: the line in his helmet goes out
	_so_air = false
	get_tree().call_group("game", "on_bot_killed")
	# the men beside him flinch from it and look
	for b in get_tree().get_nodes_in_group("bots"):
		if b != self and b is Node3D and b.has_method("ally_down") and global_position.distance_squared_to((b as Node3D).global_position) < 36.0:
			b.ally_down(global_position)
	var yours := not (_last_src in ["host", "garrison", "storm", "infected"])   # (another's kill is none of your markers or perks)
	if yours:
		get_tree().call_group("game", "flash_hitmarker", true)
	if is_instance_valid(_shield):
		_shield.break_shield()   # drop the shield so the corpse stops blocking fire
	if is_warden and _throw_t >= 0.0 and _throw_stage == 1:
		_fumble()                # killed with the pin out: it drops, live
	if yours:   # (nor one the storm downed: egretend.gd, nor one the infected had)
		Main.killed(self, _last_src)       # (RUN HISTORY)
		if drowned:
			get_tree().call_group("remembrance", "on_drowned")        # (ACT II: what fills REMEMBRANCE)
		get_tree().call_group("player", "on_kill", _last_src)    # SKYHOOK III, LAST RESORT, RAVAGING STRIKES III, ONE DAY ARMY (not a man THE HOST killed, or one of his own: host.gd _hit_men)
	# DEAD MAN'S FUSE: a brute erupts as he dies (and a signalman, at II: his radio's batteries). (III
	# used to set off whatever a blast killed, in chains: far too strong. It is
	# the Mangler's now: mangler.gd _nuke.)
	if _last_src == "infected" and not infested and not is_gargoyle and not is_subop:
		_rise_infected()             # (THE INFECTED: up again as one of them)
	var fuse := Main.tier("fuse")
	var chain := Main._blast_depth
	if fuse >= 1 and (is_brute or (is_signalman and fuse >= 2)):
		_fuse_blast(chain + 1, 1.0)
	var drop := global_position
	if is_gargoyle:
		drop.y = _g_floor                 # on the ground under it, not in the sky where it died
	# WILDFIRE (the shotgun's second mod): a man who dies burning passes it on,
	# to the men round him and to the ground he falls on
	if _burn_t > 0.0 and Main._upgrades.get("wu_shotgun_wildfire", false):
		_wildfire(drop)
	if randf() < DROP_CHANCE:
		var pk := Pickup.new()
		get_tree().current_scene.add_child(pk)
		pk.global_position = drop + Vector3(0.0, 0.1, 0.0)
	if randf() < HEALTH_DROP_CHANCE * (2.0 if Main.tier("medic") >= 3 and Main._saved_kits == 0 else 1.0):   # (MEDICAL EXPERT III: twice, your pouch empty)
		var hk := Healthkit.new()
		get_tree().current_scene.add_child(hk)
		hk.global_position = drop + Vector3(0.5, 0.1, 0.0)
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.0, 0.0), "hit", -1.0, 0.7)
	_shape.disabled = true
	if _hitbox != null:
		_hitbox.queue_free()             # (the dead stop no rounds)
		_hitbox = null
	_flash.visible = false
	if _flash_light != null:
		_flash_light.visible = false
	if _blob != null:
		_blob.visible = false
	_death_t = 0.0
	if is_gargoyle:
		_garg_death_begin()
		return
	if pulped:
		visible = false                  # (THE HOST finds no body in him: host.gd _usable)
		set_physics_process(false)
		return
	_death_begin()
	_book_limp()

func _physics_process(delta: float) -> void:
	if _dead:
		_death_step(delta)
		return
	if _kit_fx != null:
		_kit_fx.weather(delta, self, _scale, Main._level, Main.water_height)
	if rising > 0.0:
		_rise(delta)
		return
	if has_meta("host_taken") and not has_meta("host_denied"):
		# THE HOST's spine is in him (2026-11-29: it takes the living too, when
		# there are no dead in its reach): held where he stands, jerking on it
		# (host.gd moves him), he does nothing until it lets go or he is its
		velocity = Vector3.ZERO
		_animate_lod(delta)
		return
	if _fx_t > 0.0:
		_fx_t -= delta
		if _flash_light != null:
			_flash_light.light_energy *= 0.55
		if _fx_t <= 0.0:
			_flash.visible = false
			if _flash_light != null:
				_flash_light.visible = false
	if _flash_hit > 0.0:
		_flash_hit -= delta
		var k := clampf(_flash_hit / 0.12, 0.0, 1.0)
		_tint(_base_col.lerp(Color(1.0, 0.9, 0.9), k))
		_tinted = true
	_blood_cd = maxf(0.0, _blood_cd - delta)
	_helm_cd = maxf(0.0, _helm_cd - delta)
	_splat_cd = maxf(0.0, _splat_cd - delta)
	_stagger_t = maxf(0.0, _stagger_t - delta)
	_skull_t = maxf(0.0, _skull_t - delta)
	if _shock_t > 0.0:
		_shock_t -= delta
		if _shock_t <= 0.0:
			_shock_t = 0.0
			_shock_fx()
	_hit_acc = maxf(0.0, _hit_acc - delta * 160.0)   # blows within a tenth of a second add up
	if _glint != null and not infested:
		_glint_tick(delta)
	# the rifleman's reload runs on its own clock, with its sounds at their moments
	if _reload_t >= 0.0:
		_reload_t += delta
		var u := _reload_t / RELOAD_TIME
		for e in RELOAD_CUES:
			if u >= float(e[0]) and not (_reload_sfx & int(e[1])):
				_reload_sfx |= int(e[1])
				Sfx.play_3d(self, global_position + Vector3(0.0, 1.2 * _scale, 0.0), e[2], -9.0, randf_range(0.9, 1.0))
		if u >= 1.0:
			_reload_t = -1.0
			_rounds = _mag_size()
	# Signalman buff: a throbbing war-fury red while the aura holds us (and it settles
	# back to base once the call fades — e.g. the moment the signalman dies)
	_buff_t = maxf(0.0, _buff_t - delta)
	if _flash_hit <= 0.0:
		if _buff_t > 0.0:
			_tint(_base_col.lerp(Color(0.95, 0.13, 0.08), 0.26 + 0.16 * sin(_breath_t * 9.0)))
			_tinted = true
		elif _tinted:
			_tinted = false
			_tint(_base_col)   # only when something actually tinted it
	# DRAGON'S BREATH burn: ticking damage, and the film of fire on him (burning.gd)
	if _fire != null:
		_fire.tick(delta, _burn_t, velocity)
		if _burn_t <= 0.0:
			_fire.off(_worn())
			_fire = null
	if _burn_t > 0.0:
		_burn_t -= delta
		_burn_tick -= delta
		if _burn_tick <= 0.0:
			_burn_tick = 0.5
			Main.dealt(5.0 * Main.mark_mult(self), _hp, "burning")
			_hp -= 5.0 * Main.mark_mult(self)   # DRAGON'S BREATH: a little stronger (and SUNDER's mark)
			if _hp <= 0.0:
				_die()
				return
	if ambient:
		_ambient(delta)
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		return
	var aim_tgt := _player.global_position + Vector3(0.0, 1.2, 0.0)
	if _aim_init:
		_aim_pos = _aim_pos.lerp(aim_tgt, 1.0 - exp(-AIM_LAG * delta))
		_slow_aim = _slow_aim.lerp(aim_tgt, 1.0 - exp(-SLOW_AIM * delta))
	else:
		_aim_pos = aim_tgt
		_slow_aim = aim_tgt
		_aim_init = true
	# no stealth here: every bot always knows where you are
	_last_known = _player.global_position
	_has_target = true
	# The pod releases the garrison when you cross the sill or run out of time.
	if Main.soldiers_held():
		_held = true
		_can_see = false
		if is_gargoyle:
			velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-3.0 * delta))
			_g_apart(delta)
			move_and_slide()
			_animate_lod(delta)
		else:
			_ambient(delta)
		return
	if _held:
		_held = false
		_amb_walk = false
		_amb_sight = 0.0
		_fire_t = maxf(_fire_t, randf_range(0.0, 0.5))   # not the whole garrison on the same frame
	if routed:
		_rout_tick(delta)                 # (the Bad Man is dead: he runs, and fires no more)
		return
	_track(delta)
	_gleam_tick(delta)
	if is_gargoyle:
		_update_vision(delta)
		_fly_engage(delta)
		_shock_slide()
		_animate_lod(delta)
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	_update_vision(delta)
	if not _squeeze.is_empty():
		_squeeze_tick()
	_think_acc += delta
	if _think_now():
		_v0 = velocity
		if not _fight_host(_think_acc):
			_engage(_think_acc)
		_think_acc = 0.0
		_want_v = _road_v if _road_f == Engine.get_physics_frames() else Vector3(velocity.x, 0.0, velocity.z)
	_crowd_step()
	_move_lod(delta)
	_animate_lod(delta)

# At ease, on the title screen: he stands his post and breathes and looks about,
# and every few seconds does one thing: strolls a few steps and stops, turns to
# face somewhere else, shoulders his weapon and looks down it a moment, or (a
# rifleman) drops the magazine, checks it and seats it again.
const AMB_ROAM := 3.5
const AMB_WALK := 1.3

func _ambient(delta: float) -> void:
	if _leans():
		_lean(delta)
		return
	if _amb_home == Vector3.ZERO:
		_amb_home = global_position
		_amb_face = rotation.y
		_amb_t = randf_range(1.0, 5.0)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	_amb_t -= delta
	_amb_sight = maxf(0.0, _amb_sight - delta)
	if _amb_t <= 0.0 and not _amb_walk and _reload_t < 0.0 and _amb_sight <= 0.0:
		var r := randf()
		if r < 0.32:
			var a := randf() * TAU
			_amb_goal = _amb_home + Vector3(cos(a), 0.0, sin(a)) * randf_range(1.2, AMB_ROAM)
			_agent.target_position = _amb_goal
			_path_goal = Vector3.INF          # (the fight's goal goes in afresh after a hold)
			_amb_walk = true
		elif r < 0.5 and _shouldered() and not is_sniper:
			_reload_t = 0.0
			_reload_sfx = 0
		elif r < 0.72 and not is_signalman:
			_amb_sight = randf_range(1.4, 2.6)
			var fwd := -global_transform.basis.z
			_amb_look = global_position + Vector3(0.0, 1.3 * _scale, 0.0) + fwd.rotated(Vector3.UP, randf_range(-0.5, 0.5)) * 14.0 + Vector3(0.0, randf_range(-1.5, 1.0), 0.0)
		else:
			_amb_face = rotation.y + randf_range(-1.7, 1.7)
		_amb_t = randf_range(3.0, 7.5)
	if amb_watch != Vector3.INF:
		# (stood round Wynard on the title: his eyes on him, never off on a walk or
		# shouldering at nothing; he still checks his weapon now and then)
		_amb_walk = false
		_amb_sight = 0.0
		var w := amb_watch - global_position
		_amb_face = atan2(-w.x, -w.z)
	var hv := Vector3.ZERO
	if _amb_walk:
		var next := _next_point()
		var to := next - global_position
		to.y = 0.0
		var left := Vector2(_amb_goal.x - global_position.x, _amb_goal.z - global_position.z).length()
		if left < 0.5 or _agent.is_navigation_finished() or to.length() < 0.05:
			_amb_walk = false
			_amb_face = rotation.y + randf_range(-1.2, 1.2)
		else:
			hv = to.normalized() * AMB_WALK
			_amb_face = atan2(-hv.x, -hv.z)
	velocity.x = move_toward(velocity.x, hv.x, 6.0 * delta)
	velocity.z = move_toward(velocity.z, hv.z, 6.0 * delta)
	rotation.y = lerp_angle(rotation.y, _amb_face, 1.0 - exp(-2.5 * delta))
	_aim_twist = lerpf(_aim_twist, 0.0, 1.0 - exp(-4.0 * delta))
	_aim_pos = _amb_look if _amb_sight > 0.0 else global_position + Vector3(0.0, 1.3 * _scale, 0.0) - global_transform.basis.z * 10.0
	if amb_watch != Vector3.INF:
		_aim_pos = amb_watch
	_aim_init = true
	move_and_slide()
	_animate_lod(delta)      # the held garrison on the same distance / view LOD as a fighting one

# A runner waiting (2026-12-27, asked for of the one behind Wynard on the title:
# "alter this to give a more plausibly human pose? maybe the knife is sheathed,
# and hes leaning against the wall, occasionally taking it out"; until then he
# stood there as he runs, his arms bent before him). With `amb_wall` set, the
# foot of a wall at his back, he leans on it: his shoulders to it and his hips
# off it, one boot flat on it behind him, his arms folded, the knife in the
# sheath on his chest; he watches `amb_watch`, now and then looking at something
# else. Every LEAN_GAP seconds he draws the knife, turns it over in the light,
# looks up over it, and puts it back. All of it in his own chest's space, but the
# feet; the wall is LEAN_OUT behind his origin, in his own scale.
const LEAN_OUT := 0.43
const LEAN_GAP := Vector2(10.0, 22.0)
const LEAN_PLAY := 9.4
const LEAN_LOOK := [Vector3(0.05, -0.02, -0.34), Vector3(-0.42, 0.88, -0.2), Vector3(0.95, 0.3, 0.1)]     # the knife held up before him
const LEAN_HELD := [Vector3(0.1, -0.17, -0.3), Vector3(-0.62, 0.5, -0.6), Vector3(0.75, 0.6, 0.0)]        # ...and let down while he looks over it
var _lean_t := 8.0                # until he next draws it
var _lean_u := -1.0               # seconds into that (-1: his arms folded)
var _lean_glance := 5.0
var _vest_fit := Vector3.ONE      # how his build has stretched his vest, and the sheath on it (soldier.gd fit_uniform)
var _lean_off := Vector3.ZERO     # what he is looking at instead, from amb_watch

func _leans() -> bool:
	return is_runner and amb_wall != Vector3.INF

func _lean(delta: float) -> void:
	if _amb_home == Vector3.ZERO:
		_amb_home = global_position
		var out := -global_transform.basis.z * LEAN_OUT * _scale
		global_position = Vector3(amb_wall.x + out.x, global_position.y, amb_wall.z + out.z)
		_lean_t = randf_range(6.0, 11.0)
	velocity = Vector3(0.0, 0.0 if is_on_floor() else velocity.y - GRAVITY * delta, 0.0)
	move_and_slide()
	if _lean_u >= 0.0:
		_lean_u += delta
		if _lean_u >= LEAN_PLAY:
			_lean_u = -1.0
			_lean_t = randf_range(LEAN_GAP.x, LEAN_GAP.y)
	else:
		_lean_t -= delta
		if _lean_t <= 0.0:
			_lean_u = 0.0
	_lean_glance -= delta
	if _lean_glance <= 0.0:
		var away := _lean_off == Vector3.ZERO
		_lean_off = Vector3(randf_range(-3.5, 3.5), randf_range(-1.6, 0.2), randf_range(0.0, 2.0)) if away else Vector3.ZERO
		_lean_glance = randf_range(1.6, 3.4) if away else randf_range(5.0, 11.0)
	var ahead := global_position - global_transform.basis.z * 6.0 + Vector3(0.0, 1.5 * _scale, 0.0)
	var at := (amb_watch if amb_watch != Vector3.INF else ahead) + _lean_off
	at = at.lerp(_gunarm.global_transform * Vector3(0.22, -0.13, -0.36), _lean_eyes())
	_aim_pos = _aim_pos.lerp(at, 1.0 - exp(-5.0 * delta)) if _aim_init else at
	_aim_init = true
	_animate_lod(delta)

# From a to b seconds into it, and back by d: 0, 1, 0.
func _lean_k(a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, _lean_u) * (1.0 - smoothstep(c, d, _lean_u))

# How far his eyes are on the knife: while he turns it over, and a glance down as
# it goes home.
func _lean_eyes() -> float:
	return maxf(_lean_k(1.3, 2.0, 5.2, 5.7), 0.7 * _lean_k(6.7, 7.1, 7.7, 8.1))

# His body against the wall, over what the stride and the lean of a man on his
# feet have made of it.
func _lean_body() -> void:
	var breath := sin(_breath_t * 1.6)
	var shift := sin(_breath_t * 0.31)
	_pel = Vector3(0.012 + 0.008 * shift, 0.882, 0.15 + 0.2 * (1.0 - _vest_fit.z))
	_pel_rot = Vector3(0.2, 0.05, 0.03 + 0.012 * shift)
	_spine_rot = Vector3(0.1 + _fl.x * 0.4, -0.02, -0.02)
	_chest_rot = Vector3(-0.1 + breath * 0.012 + _fl.x * 0.6, -0.02, -0.02 - 0.008 * shift)
	_feet[0] = Vector3(0.12, Soldier.ANKLE, -0.1)
	_toe[0] = 0.0
	_feet[1] = Vector3(-0.11, 0.42, LEAN_OUT - Soldier.ANKLE - 0.01)
	_toe[1] = -1.42

# A hand at `wrist`, its fingers along `along` and its thumb toward `thumb`.
static func _lean_fist(wrist: Vector3, along: Vector3, thumb: Vector3) -> Transform3D:
	var y := -along.normalized()
	var z := -(thumb - y * thumb.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), wrist)

# The knife (its bone, in his chest's space) as its sheath holds it, the blade up
# in it and the grip hanging under (soldier.gd _runner_kit); `drawn` metres down
# out of it.
func _lean_sheath(drawn: float) -> Transform3D:
	var s := Basis.from_euler(Vector3(deg_to_rad(-2.0), 0.0, deg_to_rad(-14.0)))
	var mouth := (Vector3(-0.075, 0.01, -0.176) - s.y * 0.123) * _vest_fit - s.y * drawn - s.z * 0.35 * drawn
	var b := Basis(-s.z, s.x, -s.y)
	return Transform3D(b, mouth - b * Vector3(0.22, -0.129, -0.282))

func _lean_hands(gc: Transform3D) -> void:
	var grip := _grip_xf(Transform3D.IDENTITY, _grips()[0], 1.0)     # his hand on the knife, in the knife's space
	var home := _lean_sheath(0.0)
	var folded := _lean_fist(Vector3(-0.03, -0.175, -0.232), Vector3(-1.0, 0.12, 0.12), Vector3(0.1, 1.0, -0.1))
	var knife := home
	var hand := folded
	if _lean_u >= 0.0:
		var u := _lean_u
		var out := _lean_sheath(0.12)        # (as far down as he can reach; the point clears it as he swings it up)
		var look := _grip_xf(Transform3D.IDENTITY, LEAN_LOOK, 1.0) * grip.affine_inverse()
		var held := _grip_xf(Transform3D.IDENTITY, LEAN_HELD, 1.0) * grip.affine_inverse()
		# turned over about its own length, one side to the light and then the other
		var roll := 1.15 * _lean_k(2.3, 3.0, 3.5, 4.3) - 0.45 * _lean_k(3.6, 4.3, 4.8, 5.4)
		var about := Vector3(0.22, -0.13, 0.0)
		look = look * Transform3D(Basis.IDENTITY, about) * Transform3D(Basis(Vector3.BACK, roll), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -about)
		knife = home.interpolate_with(out, _lean_k(1.05, 1.4, 7.4, 7.9))
		var up := _lean_k(1.3, 2.1, 6.6, 7.45)
		knife = knife.interpolate_with(look, up)
		knife.origin.z -= 0.07 * sin(PI * up)            # (out before the vest, not up through it)
		knife = knife.interpolate_with(held, _lean_k(5.1, 5.8, 6.5, 7.2))
		var on := _lean_k(0.25, 0.9, 8.0, 8.7)
		hand = folded.interpolate_with(knife * grip, on)
		hand.origin += Vector3(0.0, -0.02, -0.06) * sin(PI * on)
	_gun_xf = knife
	_hands[0] = gc * hand
	# the left arm folded over it, and out of its way first: the thumb in his belt
	var over := _lean_fist(Vector3(0.045, -0.115, -0.3), Vector3(1.0, 0.16, 0.42), Vector3(-0.1, 1.0, 0.0))
	var belt := _lean_fist(Vector3(-0.2, -0.27, -0.13), Vector3(0.35, -0.75, -0.3), Vector3(0.7, 0.3, 0.3))
	var low := _lean_k(0.0, 0.8, 8.3, 9.3) if _lean_u >= 0.0 else 0.0
	var left := over.interpolate_with(belt, low)
	left.origin += Vector3(-0.05, 0.0, -0.05) * sin(PI * low)
	_hands[1] = gc * left

# Sliding a body along the ground is the costliest thing a bot does each frame
# (on sculpted ground most of all, where the foot rests on several triangles at
# once and every slide works through all of them), and the least visible at
# range. Up close a man slides every frame; past 18 m every second, past 40 m
# every third, past 70 m every fourth, each time carrying the frames between at
# once, so he goes the
# same way at the same speed in fewer, longer steps. The phase is per-bot, as
# the animation's is, so the crowd never all slides on the same frame.
# ---- THE ROUT (2026-12-16, asked for: once the Bad Man is dead, "have enemies
# retreat, stop firing, and despawn after a few seconds of breaking contact").
# main `rout_garrison` calls `rout` on every man as he goes: he lowers his
# weapon, fires no more, and runs along the navmesh for somewhere ROUT_FAR off
# on the far side of him from you. Out of contact with you for ROUT_GONE he is
# gone, as though he got away (no kill, no body): out of contact is no line
# between his eyes and you, or, further off than ROUT_NEAR, off your screen.
# Past ROUT_MAX in the rout (cornered, say), off your screen is enough.
const ROUT_GONE := 3.0
const ROUT_FAR := 36.0
const ROUT_NEAR := 12.0
const ROUT_MAX := 20.0
const ROUT_PACE := 1.35          # a rifleman's or a brute's walk, hurried (a runner runs as ever)
var routed := false
var _rout_t := 0.0               # how long he has been out of contact
var _rout_age := 0.0             # how long he has been running
var _rout_goal := Vector3.INF
var _rout_los := true
var _rout_cd := 0.0

func rout() -> void:
	if _dead or routed or ambient:
		return
	routed = true
	_burst_left = 0
	_windup_t = 0.0
	_lock = 0.0
	_rout_goal = Vector3.INF
	_repath_t = 0.0
	if _gleam != null:
		_gleam.visible = false
	if _glint != null:
		_glint.visible = false
	if _aim_line != null and is_instance_valid(_aim_line):
		_aim_line.visible = false

func _rout_tick(delta: float) -> void:
	_can_see = false                  # (his weapon stays down: _carry)
	_rout_age += delta
	_rout_cd -= delta
	var ppos := _player.global_position
	if _rout_cd <= 0.0:
		_rout_cd = 0.2
		_rout_los = global_position.distance_to(ppos) < minf(SIGHT_RANGE, Main._storm_sight) and _has_los_to_player()
	var near := global_position.distance_squared_to(ppos) < ROUT_NEAR * ROUT_NEAR
	var on_screen := _in_view()
	var contact := _rout_los and (near or on_screen)
	if _rout_age > ROUT_MAX and not on_screen:
		contact = false
	_rout_t = 0.0 if contact else _rout_t + delta
	if _rout_t >= ROUT_GONE:
		_rout_away()
		return
	var away := global_position - ppos
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else -global_transform.basis.z
	if is_gargoyle:
		velocity = velocity.lerp(away * 9.0 + Vector3.UP * 2.5, 1.0 - exp(-2.0 * delta))
		move_and_slide()
		_animate_lod(delta)
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	_repath_t -= delta
	_path_age += delta
	if _repath_t <= 0.0:
		_repath_t = REPATH_TIME
		if _rout_goal == Vector3.INF or global_position.distance_squared_to(_rout_goal) < 6.0:
			_rout_goal = _rout_spot(away)
		_resubmit(_rout_goal)
	var go := _next_point() - global_position
	go.y = 0.0
	var spd := (RUNNER_MOVE_SPEED if _rush else (BRUTE_MOVE_SPEED if is_brute else MOVE_SPEED) * ROUT_PACE) * _spd_var
	var acc := 1.0 - exp(-6.0 * delta)
	if go.length() > 0.3:
		go = _unjam(go.normalized(), delta)
		velocity.x = lerpf(velocity.x, go.x * spd, acc)
		velocity.z = lerpf(velocity.z, go.z * spd, acc)
		rotation.y = lerp_angle(rotation.y, atan2(-go.x, -go.z), 1.0 - exp(-8.0 * delta))
	else:
		velocity.x = lerpf(velocity.x, 0.0, acc)
		velocity.z = lerpf(velocity.z, 0.0, acc)
	_move_lod(delta)
	_animate_lod(delta)

# Where to run: of five points ROUT_FAR off, straight away from you and turned
# up to 80 degrees either side, put on the navmesh, the one furthest from you.
func _rout_spot(away: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	var ppos := _player.global_position
	var best := global_position
	var bd := -1.0
	for a: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var p := NavigationServer3D.map_get_closest_point(map, global_position + away.rotated(Vector3.UP, a) * ROUT_FAR)
		var d := p.distance_to(ppos)
		if d > bd:
			bd = d
			best = p
	return best

# Got away: gone, no kill and no body; the count goes down as a death's would.
func _rout_away() -> void:
	_dead = true
	remove_from_group("bots")
	get_tree().call_group("game", "on_bot_killed")
	queue_free()

# The LOD's steps, by squared distance from you, furthest first: [beyond, every
# nth tick]. Animation: 22, 32, 55 and 80 m; movement: 18, 30 and 55 m (asked
# for 2026-11-20, the Mire at wave 14 dipping under 60: its garrison stands 20
# to 50 m off in plain view; the steps at 32 and 55 were 45 and 70, and nothing
# nearer changed). lodcount.gd counts what they leave.
const LOD_ANIM := [[6400.0, 8], [3025.0, 5], [1024.0, 3], [484.0, 2]]
const LOD_MOVE := [[3025.0, 4], [900.0, 3], [324.0, 2]]

# And far off he thinks less often (2026-11-20, the same ask: measured in the
# Mire, the men beyond 60 m spent more on _engage than on anything else, every
# tick however far): beyond 60 m every second tick, beyond 110 m every third,
# the skipped time banked so his clocks run true, on a phase a tick off his
# animation's so the two don't land together. Not a marksman or a gunner (they
# fight from out there: the aim line, the glint and the tells stay smooth), not
# mid-burst, and never more than a tenth of a second behind.
const LOD_THINK := [[12100.0, 3], [3600.0, 2]]
# And when the game falls behind (2026-12-22): it then runs several ticks to a
# drawn frame, up to eight, and every man near you was posed, slid and thought
# through in each of them, for one picture. That work was what kept it behind:
# wave 14 at Breachsite, the garrison round you, sat at 15 frames a second with
# four ticks to each. So he is posed once a drawn frame, and slides and thinks
# once a frame or every CATCH_UP ticks, the time between banked as it is at
# range. At one tick a frame or fewer nothing changes.
const CATCH_UP := 3
var _anim_f := -1            # the drawn frame he was last posed in...
var _move_f := -1            # ...slid in...
var _think_f := -1           # ...and thought in

func _think_now() -> bool:
	if _player == null or is_sniper or is_subop or _kind == "artillery" or _burst_left > 0 or _think_acc > 0.1:
		return true
	var every := _lod_every(global_position.distance_squared_to(_player.global_position), LOD_THINK)
	if every > 1 and (Engine.get_physics_frames() + _anim_phase + 1) % every != 0:
		return false
	var f := Engine.get_process_frames()
	if f == _think_f and _think_acc < (float(CATCH_UP) - 0.5) / Engine.physics_ticks_per_second:
		return false
	_think_f = f
	return true

static func _lod_every(d2: float, table: Array) -> int:
	for row in table:
		if d2 > float(row[0]):
			return int(row[1])
	return 1

# THE CROWD (2026-12-08, asked for: on Breachsite's stair "enemies constantly
# clump and get stuck"; stairflow.gd). Nothing steered a man round another:
# their capsules only shoved, and twenty walking down to the same corner of a
# landing (the turn round the end of the divider between two flights) stood
# in a ring round it pushing inward, the front ones unable to turn into the
# flight, half their time there crawling. On CROWD_MAPS each man is an
# avoidance agent of the navigation server (reciprocal velocity obstacles,
# worked out in its own C++): what he means to do on his feet is handed to it
# each tick (`_want_v`, as his thinking left it) and the way it gives back,
# that keeps clear of the men round him, is what he walks the next. A man
# standing hands it nothing (still, an obstacle the rest go round); a man in
# the air, in a leap or lunge, or a SubOperative (his own leaps and dashes) is
# left to himself. Avoidance is in the flat, with his height: men on the
# flight or the level overhead are not in his way.
const CROWD_MAPS := [12, 14, 16, 17, 19]     # Breachsite; Fallback (its squeeze, its bridge, the rockfall's gap)
const CROWD_RADIUS := 0.44      # times his scale: his capsule's 0.4 and a little room
const CROWD_NEAR := 5.0         # how far off he heeds another
const CROWD_HORIZON := 1.2      # how far ahead (s) he looks to keep clear of them

# Is he on one of the map's flights (main.gd `flights`: foot, top, width)? A
# man who stopped there to fight (he had you in sight across Breachsite's
# shaft) walled in a flight a man wide and everyone climbing behind him, who
# could not see out of it (2026-12-08). Asked once in a while, not every tick.
var _fl_at := -1.0
var _fl_on := false

func _on_flight() -> bool:
	var now := float(Time.get_ticks_msec()) * 0.001
	if now - _fl_at < 0.3:
		return _fl_on
	_fl_at = now
	_fl_on = false
	var gp := global_position
	for fl: Array in Main.flights:
		var foot: Vector3 = fl[0]
		var d: Vector3 = fl[1] - foot
		var flat := Vector2(d.x, d.z)
		var ln := flat.length()
		if ln < 0.5:
			continue
		var p := Vector2(gp.x - foot.x, gp.z - foot.z)
		var along := p.dot(flat) / ln
		if along < 0.0 or along > ln or absf(p.cross(flat)) / ln > float(fl[2]) * 0.5:
			continue
		if absf(gp.y - (foot.y + d.y * along / ln)) < 1.2:
			_fl_on = true
			break
	if not _fl_on:
		for sp: Array in Main.spirals:
			var c: Vector3 = sp[0]
			var r := Vector2(gp.x - c.x, gp.z - c.z).length()
			if r > float(sp[1]) and r < float(sp[2]) and gp.y > c.y + float(sp[3]) and gp.y < c.y + float(sp[4]):
				_fl_on = true
				break
	return _fl_on

func _crowd_setup() -> void:
	var e := OS.get_environment("CROWD")
	_crowd = (e == "1") if e != "" else Main._level in CROWD_MAPS
	if is_gargoyle or is_subop:
		_crowd = false
	if not _crowd:
		return
	Build.props(_agent, {
		avoidance_enabled = true, radius = CROWD_RADIUS * _scale, height = 2.0 * _scale,
		neighbor_distance = CROWD_NEAR, max_neighbors = 10, time_horizon_agents = CROWD_HORIZON,
		max_speed = 12.0,
	})
	_agent.velocity_computed.connect(func(v: Vector3) -> void:
		_safe_v = v
		_safe_f = Engine.get_physics_frames())

# Where a man on his road means to go, at his full pace, for the avoidance.
# Whoever walks one says so: a marksman and a sentry did not, and it was handed
# the speed they had, not the one they wanted; from a stand it gave them back a
# stand, and they crept along at a fifth of a metre a second (2026-12-22).
func _road(v: Vector3, k: float) -> void:
	_road_v = Vector3(v.x, 0.0, v.z)
	_road_k = k
	_road_f = Engine.get_physics_frames()

func _crowd_step() -> void:
	if not _crowd:
		return
	var walking := is_on_floor() and _lunge_t <= 0.0 and _want_v.length_squared() > 0.09
	_agent.velocity = _want_v if walking else Vector3.ZERO
	# (within its target_desired_distance, 2 m, of where he is going the agent calls
	# the road finished and hands the server nothing more: the way it gives back is
	# a standstill, and a warden stood for good two metres short of his post)
	if walking and Engine.get_physics_frames() - _safe_f <= 2 and not _agent.is_navigation_finished():
		# it turns him; it never drives him faster than he meant (pressed into
		# one another, men overlap, and it would throw them apart at 30 m/s)
		var s := Vector3(_safe_v.x, 0.0, _safe_v.z)
		var cap := _want_v.length() * 1.1 + 0.3
		if s.length() > cap:
			s = s.normalized() * cap
		if _road_f == Engine.get_physics_frames():
			s = Vector3(_v0.x, 0.0, _v0.z).lerp(s, _road_k)   # (eased toward it, as he eases toward his road)
		velocity.x = s.x
		velocity.z = s.z

# Keep the capsule and the moving skeleton on the same ticks. A runner
# covers half a metre in three frames, enough to skip his whole foot plant.
func _field_every(d2: float, every: int) -> int:
	if not _field or velocity.length_squared() < 1.0 or not _in_view():
		return every
	if d2 < (1444.0 if is_runner else 676.0):
		return 1
	if d2 < (3969.0 if is_runner else 1521.0):
		return mini(every, 2)
	return every

func _move_lod(delta: float) -> void:
	# a man standing still on the floor goes nowhere: he skips the slide, but
	# still slides every 8th tick so a floor blown out from under him is noticed
	if is_on_floor() and velocity.y == 0.0 and velocity.x * velocity.x + velocity.z * velocity.z < 0.0004 and _still_n < 8:
		_still_n += 1
		_move_acc = 0.0
		return
	_still_n = 0
	_move_acc += delta
	var every := 1
	if _player != null and not is_subop:      # (a SubOperative's leaps are aimed: he slides every tick)
		var d2 := global_position.distance_squared_to(_player.global_position)
		every = _field_every(d2, _lod_every(d2, LOD_MOVE))
	if every > 1 and (Engine.get_physics_frames() + _anim_phase) % every != 0:
		return
	var f := Engine.get_process_frames()
	if f == _move_f and _move_acc < delta * (float(CATCH_UP) - 0.5) and not is_subop:
		return
	_move_f = f
	var k := _move_acc / delta
	_move_acc = 0.0
	var want := Vector3(velocity.x, 0.0, velocity.z) * maxf(k, 1.0) * _shock_k()
	var from := global_position
	if k > 1.01:
		velocity *= k
		_shock_slide()
		velocity /= k
	else:
		_shock_slide()
	# walked into a riser? (only then: a man going where he means to costs nothing more)
	if want.length_squared() > 0.64 and is_on_floor() and is_on_wall():
		var got := global_position - from
		if Vector2(got.x, got.z).length() < want.length() * delta * 0.5:
			_step_over(want * delta)

# Up a step. A capsule can't ride over a riser much past a few centimetres, so
# a man walking into one (the dais's steps, a kerb, a pew's foot) would stand
# against it for ever while the navmesh, which climbs half a metre, keeps
# sending him over it. Blocked like that, he is tried a step higher: if there is
# room over it and a tread to stand on beyond, he is set down on it.
const CLAMBER_UP := 0.7        # ...and, jammed CLAMBER_AFTER times running on one spot, this
const CLAMBER_AFTER := 3
const STEP_UP := 0.42          # the tallest riser he takes in his stride (rig units: a brute's is taller)

func _step_over(motion: Vector3) -> void:
	# jammed on the same spot time after time, his road going over it: he
	# clambers up a little more than a step (a fallen beam in Breachsite's shaft
	# was 8 cm too tall), but only onto what the navmesh covers, never a rail
	var clamber := _jam_n >= CLAMBER_AFTER
	var h := (CLAMBER_UP if clamber else STEP_UP) * _scale
	var up := Vector3.UP * h
	if test_move(global_transform, up):
		return                                   # (no headroom)
	var raised := global_transform.translated(up)
	var reach := motion.normalized() * maxf(motion.length(), 0.3 * _scale)
	if test_move(raised, reach):
		return                                   # (more than a step: a wall)
	var params := PhysicsTestMotionParameters3D.new()
	params.from = raised.translated(reach)
	params.motion = Vector3.DOWN * (h + 0.05)
	var res := PhysicsTestMotionResult3D.new()
	if PhysicsServer3D.body_test_motion(get_rid(), params, res) and res.get_collision_normal().y >= 0.7:
		var rise := h + res.get_travel().y
		if clamber and rise > STEP_UP * _scale:
			var top := global_position + Vector3(reach.x, rise, reach.z)
			var on := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, top) - top
			if Vector2(on.x, on.z).length() > 0.2 or absf(on.y) > 1.1:
				return
		if rise > 0.03:
			global_position += Vector3(reach.x, rise, reach.z)
			velocity.y = 0.0

# Unjamming. Walking his road, a man pressed square against something the road
# goes past (another man planted in a bridge's mouth, or coming the other way
# over it; a rail's end he is clipping, his capsule wider than the 0.5 m man the
# navmesh is cut for) has his push cancelled by the slide and stands there for
# good: two men facing each other on a bridge waited out the whole wave. Made no
# headway (UNJAM_GAIN) in UNJAM_WAIT, he sidesteps for UNJAM_STEP, to his right
# first, so two meeting head on both go to their own right and pass; a sidestep
# that got him nowhere turns his next one to the left. Never off a ledge: no
# floor that side, he tries the other, and with neither he backs off a pace.
const UNJAM_WAIT := 0.8
const UNJAM_GAIN := 0.3
const UNJAM_STEP := 0.5
const UNJAM_SAME := 1.0

func _unjam(dir: Vector3, delta: float) -> Vector3:
	var f := Engine.get_physics_frames()
	if f - _unjam_f > 15:
		_prog_at = Vector3.INF            # (back on the road after a stand: start counting afresh)
	_unjam_f = f
	if _side_t > 0.0:
		_side_t -= delta
		if _side_t <= 0.0:
			_prog_at = global_position    # (judged from where the sidestep left him)
			_prog_t = 0.0
		return _side_dir
	if _prog_at == Vector3.INF or global_position.distance_squared_to(_prog_at) > UNJAM_GAIN * UNJAM_GAIN:
		_prog_at = global_position
		_prog_t = 0.0
		_side_tried = false
		return dir
	_prog_t += delta
	if _prog_t < UNJAM_WAIT:
		return dir
	# Back where he jammed before: the sidestep took him clear and his road
	# brought him straight back to the same door jamb, which counted as headway,
	# and he went on stepping to his right and walking into it (2026-12-22). So
	# the other hand each time, and further.
	_jam_n = _jam_n + 1 if global_position.distance_squared_to(_jam_at) < UNJAM_SAME * UNJAM_SAME else 0
	_jam_at = global_position
	if _side_tried or _jam_n > 0:
		_side_sign = -_side_sign          # (the last sidestep got him nowhere: the other hand)
		_squeeze_by(dir)                  # (and if it is a man who has him pinned, past him)
	var side := Vector3(-dir.z, 0.0, dir.x) * _side_sign     # (his right, facing along dir)
	if not _ground_ahead(side):
		side = -side
		if not _ground_ahead(side):
			side = Vector3.ZERO
	_side_dir = (side * 0.95 + dir * 0.3).normalized() if side != Vector3.ZERO else -dir
	_side_t = UNJAM_STEP * (1.0 + 0.5 * float(mini(_jam_n / 2, 3)))
	if _side_tried or _jam_n > 0:
		_squeeze_by(_side_dir)            # (or a man beside him: a crate before him, a sentry at his elbow)
	_side_tried = true
	return _side_dir

# The next point of his road that he is not standing at already. The agent
# passes a point when he comes within a metre of it, height and all, and the
# navmesh lies up to a metre over a heap of rubble: put down there, his road's
# first point was straight over his head, never passed, with no way to walk
# toward it, and he stood under it for good (a signalman on the Stronghold's
# breach, 2026-12-22; standwatch.gd). A point he is under or over is behind him.
const POINT_AT := 0.5
const POINT_UP := 1.6

func _next_point() -> Vector3:
	var next := _agent.get_next_path_position()
	var i := _agent.get_current_navigation_path_index()
	if i != _skip_i or next != _skip_at:
		_skip_i = i
		_skip_at = next
		_skip_n = 0
	if _skip_n == 0 and not _at_point(next):
		return next
	var path := _agent.get_current_navigation_path()
	while i + _skip_n < path.size() - 1 and _at_point(path[i + _skip_n]):
		_skip_n += 1
	return path[i + _skip_n] if i + _skip_n < path.size() else next

func _at_point(p: Vector3) -> bool:
	var d := p - global_position
	return d.x * d.x + d.z * d.z < POINT_AT * POINT_AT and absf(d.y) < POINT_UP

# Off a perch (2026-12-22). Men drop from E's upper roof on the Rooftops onto
# the tin awning beside it, which is no part of the navmesh: a drop of three
# metres on every side, more than `_ground_ahead` calls floor, so he stood on it
# all wave. Stood still over PERCH_WAIT with the navmesh PERCH_OVER or more
# under him, he steps off whichever side has floor within PERCH_DROP and room to
# go. (The posts, some of them off the navmesh on purpose, are sentries' and
# marksmen's: they never come here.)
const PERCH_WAIT := 2.0
const PERCH_OVER := 1.2
const PERCH_DROP := 8.0
var _perch_t := 0.0              # how long he has stood up there; under 0, stepping off
var _perch_cd := 0.0
var _perch_dir := Vector3.ZERO

func _step_off(delta: float) -> bool:
	if _perch_t < 0.0:
		_perch_t = minf(0.0, _perch_t + delta)
		if is_on_floor():
			velocity.x = _perch_dir.x * MOVE_SPEED * 0.7
			velocity.z = _perch_dir.z * MOVE_SPEED * 0.7
		return true
	if not is_on_floor() or velocity.x * velocity.x + velocity.z * velocity.z > 0.1:
		_perch_t = 0.0
		return false
	_perch_t += delta
	_perch_cd -= delta
	if _perch_t < PERCH_WAIT or _perch_cd > 0.0:
		return false
	_perch_cd = 1.0
	var map := get_world_3d().navigation_map
	var on := NavigationServer3D.map_get_closest_point(map, global_position)
	if global_position.y - on.y < PERCH_OVER:
		# (or up on a scrap of navmesh of its own, a ledge of the Stronghold's wall:
		# his road ends under his feet and you are nowhere near)
		var end := _agent.get_final_position()
		if not _agent.is_navigation_finished() or end.distance_to(global_position) > 1.5 or global_position.distance_to(_agent.target_position) < 6.0:
			return false
	var space := get_world_3d().direct_space_state
	var to := Vector3(on.x - global_position.x, 0.0, on.z - global_position.z)
	to = to.normalized() if to.length() > 0.1 else -global_transform.basis.z
	for i in 8:
		var d := to.rotated(Vector3.UP, TAU / 8.0 * float((i + 1) / 2) * (1.0 if i % 2 == 0 else -1.0))
		if test_move(global_transform.translated(Vector3.UP * 0.15), d * 1.2):
			continue
		var from := global_position + d * 1.7 + Vector3.UP * 0.5
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (PERCH_DROP + 0.5), 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.7 or hit.collider is CharacterBody3D or global_position.y - (hit.position as Vector3).y < 0.6:
			continue
		if NavigationServer3D.map_get_closest_point(map, hit.position).distance_to(hit.position) > 1.5:
			continue
		_perch_dir = d
		_perch_t = -0.9
		return true
	return false

# Squeezing by (2026-12-22): on a catwalk a sentry stood at his post and a
# rifleman, coming past, was pinned between him and the rail, his sidesteps
# taking him into one or the other, for as long as the sentry stood there. Two
# sidesteps gone for nothing, whichever comrade is in his way stops being solid
# to him, and he to that man, for SQUEEZE_FOR ticks and until they are clear of
# each other (SQUEEZE_MOST at once: a crowd packed in a bridge's mouth).
const SQUEEZE_MOST := 3
const SQUEEZE_FOR := 180

func _squeeze_by(dir: Vector3) -> void:
	if _squeeze.size() >= SQUEEZE_MOST:
		return
	var kc := KinematicCollision3D.new()
	if not test_move(global_transform, dir * 0.4, kc, 0.001, false, 4):
		return
	for c in kc.get_collision_count():
		var o := kc.get_collider(c) as Node3D
		if o != null and o != self and o.get_script() == get_script() and not get_collision_exceptions().has(o):
			_squeeze.append([o, Engine.get_physics_frames() + SQUEEZE_FOR])
			add_collision_exception_with(o)
			(o as PhysicsBody3D).add_collision_exception_with(self)
			return

func _squeeze_tick() -> void:
	for i in range(_squeeze.size() - 1, -1, -1):
		if Engine.get_physics_frames() < int(_squeeze[i][1]):
			continue
		var o = _squeeze[i][0]        # (untyped: he may have been freed since)
		if is_instance_valid(o):
			var d: Vector3 = o.global_position - global_position
			if Vector2(d.x, d.z).length() < 0.4 * (_scale + float(o._scale)) + 0.1 and absf(d.y) < 2.0 * _scale:
				continue
			remove_collision_exception_with(o)
			o.remove_collision_exception_with(self)
		_squeeze.remove_at(i)

func _decel(delta: float) -> void:
	var d := 1.0 - exp(-9.0 * delta)
	velocity.x = lerpf(velocity.x, 0.0, d)
	velocity.z = lerpf(velocity.z, 0.0, d)

# Combat jockeying: hold a preferred band around the player, strafing sideways
# and periodically reversing; plants briefly after each shot (move-shoot-move).
const BOXED_WAIT := 1.5
const BOXED_ROAD := 2.5

func _combat_jockey(delta: float, ppos: Vector3, dist: float, band: float) -> void:
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe_t = randf_range(1.0, 2.4)
		if randf() < 0.65:
			_strafe_dir = -_strafe_dir
	var to_p := ppos - global_position
	to_p.y = 0.0
	if to_p.length() < 0.1:
		return
	to_p = to_p.normalized()
	var side := Vector3(-to_p.z, 0.0, to_p.x) * _strafe_dir
	var radial := 0.0
	if dist > band * 1.3:
		radial = 1.0        # too far: press in
	elif dist < band * 0.7:
		radial = -0.9       # too close: give ground
	var wish := (side * 0.85 + to_p * radial).normalized()
	if not _ground_ahead(wish):
		var other := (to_p * radial - side * 0.85).normalized()
		if _ground_ahead(other):
			wish = other               # ledge ahead: reverse the orbit
			_strafe_dir = -_strafe_dir
		elif radial != 0.0 and _ground_ahead(side):
			wish = side                # a drop between him and where he wants to be: along its edge
		elif radial != 0.0 and _ground_ahead(-side):
			wish = -side
			_strafe_dir = -_strafe_dir
		else:
			wish = Vector3.ZERO        # boxed in on both sides: hold here...
	if wish != Vector3.ZERO or radial < 0.0:
		_boxed_t = 0.0
	else:
		_boxed_t += delta
		if _boxed_t > BOXED_WAIT:
			_boxed_t = -BOXED_ROAD     # ...but not for good: by his road for a while (_engage)
	var spd := MOVE_SPEED * _spd_var * (0.45 if _settle_t > 0.0 else 0.8)
	var acc := 1.0 - exp(-6.0 * delta)
	velocity.x = lerpf(velocity.x, wish.x * spd, acc)
	velocity.z = lerpf(velocity.z, wish.z * spd, acc)

# Is there floor ~1.7 m ahead in `dir`? Keeps jockeying bots off ledge lips
# (rooftop voids, catwalk edges).
# Hand the nav agent a new goal only when it has really moved (4% of the way
# there, at least 0.3 m) or every 2 s regardless (a rebaked navmesh): setting
# target_position throws the path away and re-queries the navmesh, and a goal
# that has hardly moved has the same road to it.
func _resubmit(target: Vector3) -> void:
	var slack := maxf(0.3, global_position.distance_to(target) * 0.04)
	if _path_age > 2.0 or _path_goal.distance_squared_to(target) > slack * slack:
		_agent.target_position = target
		_path_goal = target
		_path_age = 0.0

func _ground_ahead(dir: Vector3) -> bool:
	# the floor 1.7 m ahead doesn't change in a few ticks of walking the same way:
	# the answer is kept up to 4 ticks while he heads the same way from about the
	# same spot, and the one ray query is reused
	var f := Engine.get_physics_frames()
	if f - _ga_tick < 4 and dir.dot(_ga_dir) > 0.985 and global_position.distance_squared_to(_ga_pos) < 0.09:
		return _ga_ok
	if _ga_q == null:
		_ga_q = PhysicsRayQueryParameters3D.new()
		var ex: Array[RID] = [get_rid()]
		_ga_q.exclude = ex
	# (from 1.4 m up: from 0.6, a flight going up was over the ray's start and
	# it found nothing, and a marksman walking up one stopped dead on it,
	# the men behind him with him: stairflow.gd, 2026-12-08)
	var from := global_position + dir * 1.7 + Vector3(0.0, 1.4, 0.0)
	_ga_q.from = from
	_ga_q.to = from + Vector3(0.0, -3.6, 0.0)
	_ga_ok = not get_world_3d().direct_space_state.intersect_ray(_ga_q).is_empty()
	_ga_tick = f
	_ga_dir = dir
	_ga_pos = global_position
	return _ga_ok

# Vision: in range, within the field of view (or simply very close), with LOS.
# Line-of-sight is the bot's most expensive per-frame op (a physics raycast), so
# we re-check it at ~10 Hz (staggered per bot) and hold the result between —
# imperceptible in play, but ~6x fewer raycasts. Distant bots re-check slower.
func _update_vision(delta: float) -> void:
	_vis_cd -= delta
	if _vis_cd > 0.0:
		return
	var far := _player != null and global_position.distance_squared_to(_player.global_position) > 2025.0  # >45 m
	_vis_cd = 0.22 if far else 0.1
	_can_see = _check_vision()

# Posts face across the gorge. Let their rifles reach the opposite side of
# the bow, still subject to weather, facing, line of sight and the director.
func _dam_rifle() -> bool:
	return Main._level == 17 and (is_sentry or is_sniper or (_kind == "rifle" and not is_subop))

func _check_vision() -> bool:
	if _player == null:
		return false
	var to_player := _player.global_position - _eyes.global_position
	var dist := to_player.length()
	var sight := Main.Dam.CROSSFIRE if _dam_rifle() else SIGHT_RANGE
	if dist > minf(sight, Main._storm_sight):
		return false
	if dist > CLOSE_RANGE:
		var facing := -global_transform.basis.z
		if facing.dot(to_player.normalized()) < FOV_DOT:
			return false
	return _has_los_to_player()

# Shot down: sparks burst off it and the optic stutters out, the fans lose
# their thrust, and it drops out of the sky in a flat spin trailing black
# smoke, until it hits the ground and goes up (_garg_land). One that falls off
# the world is gone.
func _garg_death_begin() -> void:
	_g_landed = false
	_g_gather = 0.0
	_burst_left = 0
	_g_orb.visible = false
	var turn := 1.0 if randf() < 0.5 else -1.0
	_g_spin = Vector3(randf_range(-0.7, 0.7), turn * randf_range(3.0, 5.5), randf_range(-1.5, 1.5))
	velocity *= 0.6
	velocity.y = maxf(velocity.y, 0.0) + 1.2           # the blow lifts it a moment before it drops
	var at := global_position + Vector3(0.0, DRONE_CENTRE * _scale, 0.0)
	if drowned:
		# the water lets go of it, and it is only a dead machine, and falls
		Drowned.lay(_rig, null)
		Drowned.let_go(get_tree().current_scene, at, 2.2 if is_erilim else 0.7)
		_g_drip.emitting = false
		_g_rotor.stop()
		_g_spin = Vector3(randf_range(-1.8, 1.8), randf_range(-1.0, 1.0), randf_range(-1.8, 1.8))
		velocity *= 0.3
		velocity.y = minf(velocity.y, 0.0)
		_er_salvo = 0
		Sfx.play_3d(self, at, "drown_drop", 3.0 if is_erilim else 0.0, randf_range(0.94, 1.06) * (0.75 if is_erilim else 1.0))
		return
	Fx.impact(get_tree().current_scene, at, Vector3.UP, Color(0.3, 0.3, 0.3), 1.6, false, true)
	for p: Node3D in _er_plumes:
		p.visible = false                 # (THE ERILIM's jets flame out)
	if _er_hot != null:
		_er_hot.albedo_color = Color(0.3, 0.16, 0.1)
	_er_salvo = 0
	Sfx.play_3d(self, at, "drone_fail", 0.0, randf_range(0.94, 1.06))
	_g_dust = CPUParticles3D.new()
	Build.props(_g_dust, {
		mesh = Fx._sprite("dust", "smoke", false, true),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, local_coords = false, amount = 40,
		lifetime = 1.8, emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE,
		emission_sphere_radius = 0.15 * _scale, direction = Vector3.UP, spread = 35.0,
		initial_velocity_min = 0.3, initial_velocity_max = 1.2, gravity = Vector3(0.0, 0.9, 0.0),
		scale_amount_min = 0.35, scale_amount_max = 0.8,
		scale_amount_curve = Fx._curve([Vector2(0.0, 0.5), Vector2(1.0, 2.0)]), angle_max = 360.0,
		color_ramp = Fx._ramp([[0.0, Color(0.09, 0.085, 0.08, 0.0)], [0.12, Color(0.1, 0.095, 0.09, 0.7)], [1.0, Color(0.2, 0.19, 0.18, 0.0)]]),
	})
	add_child(_g_dust)
	_g_dust.position = Vector3(0.0, DRONE_CENTRE * _scale, 0.0)
	_g_dust.emitting = true

func _death_step_gargoyle(delta: float) -> void:
	_death_t += delta
	if _g_landed:
		return
	velocity.y -= GRAVITY * 0.8 * delta
	velocity.x *= exp(-1.0 * delta)
	velocity.z *= exp(-1.0 * delta)
	global_position += velocity * delta
	rotation += _g_spin * delta
	_g_amp = lerpf(_g_amp, 0.0, 1.0 - exp(-1.4 * delta))          # the fans spinning down
	_g_phase = fmod(_g_phase + delta * 62.0 * _g_amp, TAU)
	_g_tail = fmod(_g_tail + delta * 4.0 * _g_amp, TAU)
	_g_cast = maxf(_g_cast - delta * 4.0, 0.0)
	_g_trail = lerpf(_g_trail, 0.0, 1.0 - exp(-3.0 * delta))       # the talons drop
	_gun_recoil = 0.0
	var u := clampf(_death_t / 0.8, 0.0, 1.0)
	var fl := (randf_range(0.3, 1.0) if randf() < 0.65 else 0.0) * (1.0 - u)   # the optic stuttering out
	if not drowned:
		_g_ember.albedo_color = Color(0.04, 0.02, 0.02).lerp(_g_eye, fl)
		_g_halo.visible = fl > 0.2
	(_g_nodes["strobe"] as Node3D).visible = false
	_tint(_base_col.lerp(_base_col.darkened(0.45), u))
	if _g_rotor != null:
		_g_rotor.pitch_scale = maxf(0.35, 0.85 + 0.3 * _g_amp - 0.35 * u)
	_garg_apply()
	if global_position.y <= _g_floor:
		_garg_land()
	elif _death_t > 6.0:
		visible = false
		if _g_rotor != null:
			_g_rotor.stop()
		set_physics_process(false)

# It hits the ground and goes up: a blast, pieces of it thrown out, and the
# wreck left lying on its belly where it fell, a fan torn off, smoking.
func _garg_land() -> void:
	_g_landed = true
	global_position.y = _g_floor
	var scene := get_tree().current_scene
	var at := global_position + Vector3(0.0, 0.3, 0.0)
	if drowned:
		Drowned.let_go(scene, at, 1.6 if is_erilim else 0.5)      # (nothing in it was running: it does not go up)
		Fx.impact(scene, at, Vector3.UP, Color(0.3, 0.32, 0.35), 3.0 if is_erilim else 1.6, false, true)
	else:
		Fx.explosion(scene, at, 1.4 if is_erilim else 0.5)
	Sfx.play_3d(self, at, "drone_crash", 6.0 if is_erilim else 3.0, randf_range(0.92, 1.04) * (0.7 if is_erilim else 1.0))
	if _g_rotor != null:
		_g_rotor.stop()
	var ch := Fx.Chunks.new()
	scene.add_child(ch)
	ch.sound = "impact"
	ch.hold = 8.0
	var bm := BoxMesh.new()
	var mat := Fx._lit("dronescrap", Color(0.17, 0.17, 0.16), 0.55, 0.6)
	for i in (16 if is_erilim else 7):
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.3, 1.0), randf_range(-1.0, 1.0)).normalized()
		ch.add(bm, mat, at + d * 0.2, d * randf_range(2.0, 6.0), randf_range(0.05, 0.13) * _scale * (2.6 if is_erilim else 1.0),
			Vector3(randf_range(0.6, 2.4), randf_range(0.2, 0.5), randf_range(0.6, 1.6)))
	# the wreck: down on its belly, a fan gone, the rest knocked askew, dark
	rotation = Vector3(0.0, rotation.y, 0.0)
	var body: Node3D = _g_nodes["body"]
	body.position = Vector3(0.0, Erilim.WRECK_Y if is_erilim else 0.17, 0.0)
	body.rotation = Vector3(randf_range(-0.2, 0.2), 0.0, randf_range(-0.5, 0.5))
	var ducts: Array = _g_nodes["ducts"]
	var gone := randi() % ducts.size()
	for i in ducts.size():
		var dn: Node3D = ducts[i]
		dn.visible = i != gone
		dn.rotation = Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.4), randf_range(-0.8, 0.8))
	for leg: Node3D in _g_nodes["legs"]:
		leg.rotation = Vector3(-1.3, 0.0, randf_range(-0.4, 0.4))
	(_g_nodes["head"] as Node3D).rotation = Vector3(randf_range(-0.5, 0.2), randf_range(-0.7, 0.7), 0.0)
	_g_halo.visible = false
	_g_ember.albedo_color = Color(0.04, 0.02, 0.02)
	_tint(_base_col.darkened(0.6))
	if _g_dust != null:
		_g_dust.position = Vector3(0.0, 0.3, 0.0)
		# it smokes a while, then dies down (the timer is the smoke's own, so it
		# goes with it if the scene does first)
		var tm := Timer.new()
		Build.props(tm, {wait_time = 7.0, one_shot = true, autostart = true})
		tm.timeout.connect(_g_dust.set.bind("emitting", false))
		_g_dust.add_child(tm)
	set_physics_process(false)

# How far down the ground is under a gargoyle (for where it falls and drops).
func _floor_below() -> float:
	var from := global_position + Vector3(0.0, 0.5, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0.0, 90.0, 0.0))
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else global_position.y - 90.0

# Limb animation is by far the most expensive thing a bot does each frame — some
# forty transform writes across the rig — and the least visible at range. Up
# close it runs every frame; further out every second, third, fifth or eighth (LOD_ANIM), banking
# the delta so the walk cycle still runs at the right speed. The phase is
# per-bot, so a distant crowd never all updates on the same frame and trades a
# steady cost for a spike.
func _animate_lod(delta: float) -> void:
	if _anim_off:
		return
	_anim_acc += delta
	var every := 1
	var d2 := 0.0
	if _player != null:
		d2 = global_position.distance_squared_to(_player.global_position)
		every = _field_every(d2, _lod_every(d2, LOD_ANIM))
	# out of the camera's view he is posed far less often: his body casts no
	# shadow, so nobody can tell (within earshot, 24 m, his footfalls keep every
	# second tick); a warden's pose also moves his shield, so he keeps his rate
	if not is_warden and not _in_view():
		every = maxi(every, 2 if d2 < 576.0 else 8)
	elif is_subop:
		every = 1        # (a SubOperative in view: his somersaults and dashes are seen whole)
	if every > 1 and (Engine.get_physics_frames() + _anim_phase) % every != 0:
		return
	var f := Engine.get_process_frames()
	if f == _anim_f:
		return           # (posed for this picture already: CATCH_UP)
	_anim_f = f
	_animate(_anim_acc)
	_anim_acc = 0.0

# The camera's view cone, worked out once a physics tick for every bot: the
# screen's half-diagonal (never narrower than hip-fire, so unscoping can't
# reveal a stale pose) plus 20 deg for a fast turn. Within 7 m, always in view.
static var _vw_frame := -1
static var _vw_pos := Vector3.ZERO
static var _vw_fwd := Vector3.FORWARD
static var _vw_cos := -2.0          # no camera: everyone counts as in view

func _in_view() -> bool:
	var f := Engine.get_physics_frames()
	if f != _vw_frame:
		_vw_frame = f
		_vw_cos = -2.0
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var xf := cam.global_transform
			_vw_pos = xf.origin
			_vw_fwd = -xf.basis.z
			var asp := get_viewport().get_visible_rect().size.aspect()
			var hv := deg_to_rad(maxf(cam.fov, 76.0)) * 0.5
			var hd := atan(tan(hv) * sqrt(1.0 + asp * asp))
			_vw_cos = cos(minf(hd + deg_to_rad(20.0), PI))
	var to := global_position - _vw_pos
	to.y += _scale
	var d2 := to.length_squared()
	if d2 < 49.0:
		return true
	return to.dot(_vw_fwd) >= _vw_cos * sqrt(d2)

# Pose him now if frames are owed: an unseen man's gun must be where it is when
# he fires (the muzzle, its flash and the tracer all come off it).
func _pose_now() -> void:
	if _anim_acc > 0.0 and not _anim_off:
		_animate(_anim_acc)
		_anim_acc = 0.0


# ------------------------------------------------------------- the body ----
# A man is posed every animated frame from a handful of numbers: where his
# feet are (a stride cycle that plants them and lets the ground slide under
# them, so they do not skate), how his pelvis rides over them (it sinks to
# whatever height lets both planted legs reach the floor, which is the bob of
# a walk), how his torso leans, twists onto the target and rocks when hit,
# where his head looks, and where his weapon is. Legs and arms are then solved
# to reach: the feet to their spots, the hands to the weapon's grips (or to the
# magazine, or the bolt catch, or nothing at all).

func _animate(delta: float) -> void:
	if is_gargoyle:
		_animate_gargoyle(delta)
		return
	_breath_t += delta
	var lv := (global_transform.basis.inverse() * velocity) / _scale
	if _shock_t > 0.0 or Main._wade:       # (SHELLSHOCK, and wading: his legs go at the pace he really goes)
		var sk := _shock_k()
		lv.x *= sk
		lv.z *= sk
	var yawrate := wrapf(rotation.y - _prev_yaw, -PI, PI) / maxf(delta, 0.001)
	_prev_yaw = rotation.y
	_springs(delta)
	_locomote(delta, lv, yawrate)
	_carry(delta, lv, yawrate)
	if _leans():
		_lean_body()
	_pose(delta)
	if _kit_fx != null:
		# Beyond this the shift is subpixel, even on most packs.
		if _player == null or global_position.distance_squared_to(_player.global_position) < 3600.0:
			_kit_fx.move(delta, global_basis, lv, yawrate, _gunarm.transform, _gait, _gait_w)
		elif _kit_fx.moving:
			_kit_fx.release()

# The reaction springs: torso and head knocked by hits, the knees buckling, the
# weapon's kick. Stepped finely so a distant man animating every eighth frame
# still settles the same way.
func _springs(delta: float) -> void:
	var t := delta
	var kk := 90.0 if is_brute else 240.0     # the Maul's kick is slower and heavier, settling in ~0.7 s
	var kc := 11.0 if is_brute else 19.0
	while t > 0.0:
		var h := minf(t, 1.0 / 60.0)
		t -= h
		_flv += (-150.0 * _fl - 13.0 * _flv) * h
		_fl += _flv * h
		_fhv += (-210.0 * _fh - 15.0 * _fhv) * h
		_fh += _fhv * h
		_dipv += (-110.0 * _dip - 12.0 * _dipv) * h
		_dip += _dipv * h
		_kickv += (-kk * _kick - kc * _kickv) * h
		_kick += _kickv * h

# The foot rolls about the heel and toe rather than the ankle. In flight,
# keep travelling back at ground speed on both sides of the contact, folding
# the heel early, passing the other shin and reaching ahead before touchdown.
# Returns distance along the stride, ankle lift and boot pitch.
static func _field_step(p: float, duty: float, span: float, run: float, sprint := false) -> Vector3:
	var land := span * lerpf(0.49, 0.39 if not sprint else 0.3, run)     # (a runner lands under himself and drives it all back)
	var heel := lerpf(0.22, 0.035, run)
	var push := lerpf(0.44, 0.89, run)
	var pitch: float
	var along: float
	var lift := 0.0
	if p < duty:
		var t := p / duty
		along = land - span * t
		pitch = heel * (1.0 - smoothstep(0.0, 0.30, t)) - push * smoothstep(0.46, 1.0, t)
	else:
		var t := (p - duty) / (1.0 - duty)
		var speed := span * (1.0 - duty) / duty
		var back := 1.0 - clampf(t / 0.125, 0.0, 1.0)
		var front := clampf((t - 0.87) / 0.13, 0.0, 1.0)
		var trail := land - span - speed * (0.125 / 3.0) * (1.0 - back * back * back)
		var reach := land + speed * (0.13 / 3.0) * (1.0 - front * front * front)
		along = lerpf(trail, reach, smoothstep(0.08, 0.87, t))
		pitch = lerpf(-push, 0.27, smoothstep(0.31, 0.81, t)) - (0.27 - heel) * smoothstep(0.81, 1.0, t)
		lift = lerpf(0.057, 0.345, run) * sin(PI * t) * (1.0 + 0.12 * sin(TAU * t))
		lift *= smoothstep(0.0, 0.12, t) * smoothstep(0.0, 0.12, 1.0 - t)
	var edge := 0.19 if pitch < 0.0 else 0.065
	lift += edge * absf(sin(pitch)) + Soldier.ANKLE * (cos(pitch) - 1.0)
	return Vector3(along, lift, pitch)

# Riflemen and runners. Ease stride length separately from the clock so a
# sudden stop or reversal doesn't teleport a planted foot across the body.
func _field_stride(delta: float, lv: Vector3, yawrate: float) -> void:
	var flat := Vector3(lv.x, 0.0, lv.z)
	var speed := flat.length()
	var turn := minf(absf(yawrate) / 3.0, 1.0)
	var response := 1.0 - exp(-14.0 * delta)
	_pace = lerpf(_pace, speed, response)
	_spr = smoothstep(3.2, 8.0, _pace)
	var run := smoothstep(1.85, 7.5, _pace)
	var stepping := maxf(smoothstep(0.08, 1.2, speed), 0.56 * turn)
	_gait_w = lerpf(_gait_w, stepping, 1.0 - exp(-10.0 * delta))
	if speed > 0.20:
		_stride = _stride.lerp(flat / speed, response)
	elif turn > 0.2:
		_stride = _stride.lerp(Vector3(signf(yawrate), 0.0, 0.0), response)
	# Carry a split stance over the whole jump, including the apex. Extend
	# the leading leg on descent, then compress as the weight comes down.
	var flying := not is_on_floor() and (absf(lv.y) > 1.5 or (_flight > 0.1 and not is_zero_approx(lv.y)) or _lunge_t > 0.0)
	if flying and _flight < 0.1:
		_jump_right = (_feet[0] as Vector3).z < (_feet[1] as Vector3).z
	_flight = lerpf(_flight, 1.0 if flying else 0.0, 1.0 - exp(-18.0 * delta))
	_lunge_pose = lerpf(_lunge_pose, 1.0 if _lunge_t > 0.0 else 0.0, response)
	var pace := maxf(_pace, turn * 0.92)
	var freq := lerpf(1.0 + 0.34 * pace, minf(1.54 + 0.078 * pace, 2.65), run)
	if is_runner:
		freq = lerpf(freq, 2.95, _spr)      # flat out his feet hammer: at a rifleman's cadence he bounded, and hung in the air
	freq *= minf(1.0, pace / 1.65)
	_gait = fposmod(_gait + freq * delta * (1.0 - _flight), 1.0)
	var cycle := pace / maxf(freq, 0.01)
	var duty := minf(lerpf(0.59, 0.33, run), lerpf(0.62, 0.745, run) / maxf(cycle, 0.01))
	var weight := _gait_w * (1.0 - _flight)
	var brace := _ready_amt * (1.0 - _gait_w)
	var beat := TAU * (_gait - duty * 0.49)
	var sway := lerpf(0.032, 0.016, run) * weight * cos(beat)
	var lead := cos(TAU * (_gait + 0.04)) * weight
	var twist := lead * lerpf(0.12, 0.19, run) * -_stride.z - 0.07 * brace
	_pel_rot = Vector3(-0.095 * run, twist, -1.45 * sway)
	var height := 0.933 - 0.038 * _ready_amt - 0.037 * run - _dip
	height -= (0.014 + 0.023 * run) * weight * cos(2.0 * beat)
	var back := 0.0
	if is_runner:
		# pitched forward from the hips, which run low and level behind his
		# shoulders; stood to fight, down on his knees, and thrown in by the cut
		_pel_rot.x -= 0.1 * _spr + 0.1 * _cut_k()
		height -= 0.035 * _spr + 0.05 * brace
		height += 0.014 * _spr * weight * cos(2.0 * beat)
		back = 0.07 * _spr - 0.13 * _cut_k()
	if not flying:
		height -= 0.18 * _flight * (1.0 - _flight)
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var p := fposmod(_gait + 0.5 * side, 1.0)
		var step := _field_step(p, duty, cycle * duty, run, is_runner)
		var foot := Vector3(s * (0.112 + 0.028 * brace), Soldier.ANKLE, s * (0.2 if is_runner else 0.086) * brace)
		foot += (_stride * step.x + Vector3.UP * step.y) * _gait_w
		foot.x = s * maxf(0.063, foot.x * s)
		var toe := step.z * _gait_w
		if _flight > 0.001:
			var up := smoothstep(-4.0, 3.5, lv.y)
			var ahead := _jump_right == (side == 0)
			var tuck := Vector3(0.13 * s, 0.13 + 0.19 * up, -0.35 + 0.13 * up) if ahead else Vector3(0.13 * s, 0.29, 0.40)
			if is_runner:
				# the leading knee driven up at you, the other leg stretched out behind
				tuck = Vector3(0.1 * s, 0.16 + 0.24 * up, -0.36 + 0.08 * up) if ahead else Vector3(0.12 * s, 0.3, 0.56)
			foot = foot.lerp(tuck, _flight)
			toe = lerpf(toe, 0.08 - 0.46 * up if ahead else -0.92, _flight)
		var down := p < duty and not flying
		if down and not _planted[side] and weight > 0.35:
			_footstep(speed)
		_planted[side] = down
		_feet[side] = foot
		_toe[side] = toe
		# Account for the hip travelling with its leg. Keep some bend even
		# at full extension so the knee doesn't lock and pop on the next tick.
		var dx := foot.x - s * 0.095 - sway
		var dz := foot.z - back + s * 0.095 * twist
		var limit := sqrt(maxf(0.01, 0.832 * 0.832 - dx * dx - dz * dz)) + foot.y + 0.03
		height = minf(height, limit)
	_pel = Vector3(sway, lerpf(_pel.y, height, 1.0 - exp(-33.0 * delta)), back)

func _locomote(delta: float, lv: Vector3, yawrate: float) -> void:
	if _field:
		_field_stride(delta, lv, yawrate)
		return
	if is_subop and (_so_dash_t > 0.0 or _so_air or (not is_on_floor() and absf(velocity.y) > 2.5)):
		if _so_dash_t > 0.0:
			_so_dash_pose(delta, lv)
		else:
			_so_air_pose(delta, lv)
		return
	var hs := Vector2(lv.x, lv.z).length()
	var run := clampf((hs - 2.6) / 4.0, 0.0, 1.0)
	_spr = lerpf(_spr, clampf((hs - 3.4) / 3.6, 0.0, 1.0), 1.0 - exp(-6.0 * delta))
	var turn := clampf(absf(yawrate) / 3.0, 0.0, 1.0)
	_gait_w = lerpf(_gait_w, clampf(maxf(hs / 0.9, turn * 0.7), 0.0, 1.0), 1.0 - exp(-7.0 * delta))
	if hs > 0.25:
		_stride = _stride.lerp(Vector3(lv.x, 0.0, lv.z) / hs, 1.0 - exp(-10.0 * delta)).normalized()
	elif turn > 0.2:
		_stride = _stride.lerp(Vector3(signf(yawrate), 0.0, 0.0), 1.0 - exp(-6.0 * delta)).normalized()
	# One cycle is two steps. Walking, the cycle lengthens with speed and a foot
	# is down most of it. Sprinting, the legs turn over faster (to ~2.5 strides a
	# second) and each stride covers metres: the foot is down for a fifth of it,
	# lands just ahead of the hip and drives off well behind, and the rest is
	# flight, the heel whipping up under the backside and the knee driving
	# through high before the leg reaches for the ground again.
	var walk_f := maxf(hs, turn * 1.1) / ((1.1 if is_brute else 0.9) + 0.33 * hs)   # a brute plods: fewer, longer steps
	var f := lerpf(walk_f, (1.62 if is_subop else 1.45) + 0.1 * hs, _spr)   # (a SubOperative's legs turn over quicker)
	_gait = fposmod(_gait + f * delta, 1.0)
	var stride := maxf(hs, turn * 1.1) / maxf(f, 0.01)
	var duty := lerpf(minf(lerpf(0.62, 0.38, run), (0.8 if is_brute else 0.7) / maxf(stride, 0.01)), minf(0.75 / maxf(stride, 0.01), 0.42), _spr)
	if is_brute:
		duty = maxf(duty, 0.5)          # a foot always on the ground: he never skips
	var span := stride * duty
	var lift := 0.05 + 0.05 * clampf(hs / 3.0, 0.0, 1.0) + 0.12 * run
	var tuck := clampf(hs / 8.0, 0.4, 1.0) * _spr        # how high the sprint swing carries the foot
	var squared := _ready_amt * (1.0 - _gait_w)     # stood to fight: the left foot forward
	# where the feet stand: a brute wide, and squared up to fire wider still, the
	# right foot well back and braced
	var fx := lerpf(0.13, 0.17, squared) if is_brute else 0.11
	var crouch := _so_crouch() / SUBOP_CROUCH if is_subop else 0.0
	fx += 0.07 * crouch                 # (a SubOperative come down: his feet wide, one back)
	var fz := Vector2(0.15, -0.13) if is_brute else Vector2(0.08, -0.1)
	var sink := 0.0            # a brute settling onto the leg that just landed
	var air := absf(velocity.y) > 2.5 or _so_air
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var p := fposmod(_gait + 0.5 * float(side), 1.0)
		var down := p < duty
		# the walk: the foot centred under the hip, a low arc forward
		var wo := 0.0
		var wh := 0.0
		var wp := 0.0
		# the sprint: landing a little ahead, the long drive back, the high recovery
		var land := span * 0.36
		var off := land - span
		var so := 0.0
		var sh := 0.0
		var sp := 0.0
		if down:
			var u := p / duty
			wo = (0.5 - u) * span
			wp = 0.3 * (1.0 - smoothstep(0.0, 0.25, u)) - 0.5 * smoothstep(0.65, 1.0, u)   # heel strike, toe-off
			so = land - span * u
			sh = 0.12 * smoothstep(0.35, 1.0, u)                                            # up on the toes
			sp = lerpf(-0.12, -0.95, smoothstep(0.3, 1.0, u))
			if is_brute:
				sink = maxf(sink, sin(PI * clampf(u / 0.3, 0.0, 1.0)))
		else:
			var u := (p - duty) / (1.0 - duty)
			wo = (smoothstep(0.0, 1.0, u) - 0.5) * span
			wh = sin(PI * u) * lift
			wp = lerpf(-0.5, 0.3, smoothstep(0.0, 1.0, u))
			var path := _recovery(u, off, land)
			so = path.x
			sh = path.y * tuck
			sp = _recovery_pitch(u)
		var o := lerpf(wo, so, _spr)
		var h := lerpf(wh, sh, _spr)
		var spot := Vector3(fx * s, Soldier.ANKLE, (fz.x if side == 0 else fz.y) * squared)
		if crouch > 0.0:
			spot.z += (-0.14 if side == _so_lead else 0.2) * crouch
		var fpos := spot + _stride * (o * _gait_w) + Vector3(0.0, h * _gait_w, 0.0)
		if air:
			fpos += Vector3(0.0, 0.22, 0.04)
		if down and not _planted[side] and _gait_w > 0.35 and not air:
			_footstep(hs)
		_planted[side] = down
		_feet[side] = fpos
		_toe[side] = lerpf(wp, sp, _spr) * _gait_w
	# the pelvis rides as high as the planted legs allow: that is the walk's bob;
	# sprinting he runs low and sinks into each landing
	var drop := 0.025 + 0.035 * _ready_amt * (1.0 - run) + 0.04 * run - 0.015 * _spr + _dip
	if is_brute:
		drop += 0.035 + 0.02 * _brace     # bent-kneed under the weight; sinking before the shot
	if is_subop:
		drop += 0.05 * _spr + _so_crouch()   # low in his run; sunk into a landing, or a plant
	if _rush:
		drop += 0.015                     # a little lower on his knees than a rifleman (he rocked on the balls of his feet until 2026-11-21: goofy)
	var ph := 0.96 - drop + lerpf(0.0, -0.022, _spr) * cos(TAU * 2.0 * (_gait - duty * 0.5)) * _gait_w
	if is_warden and _shield_up:
		ph -= WARDEN_CROUCH          # down in his guard crouch behind the plate
	for side in 2:
		if _planted[side] and not air:
			var fp: Vector3 = _feet[side]
			var hip := Vector3((_off[Soldier.THIGH_R] as Vector3).x * (1.0 if side == 0 else -1.0), 0.0, 0.0)
			var d := Vector2(fp.x - hip.x, fp.z - hip.z).length()
			ph = minf(ph, sqrt(maxf(0.833 * 0.833 - d * d, 0.01)) + fp.y + 0.03 - _dip)
	if is_brute:
		ph -= 0.02 * sink * _gait_w      # he settles onto each leg as it lands
	var sway := (0.035 if is_brute else 0.022) * (1.0 - run) * cos(TAU * (_gait - duty * 0.5)) * _gait_w
	# (a brute's hips are shoved back by the Maul's kick, his feet planted)
	_pel = Vector3(sway, lerpf(_pel.y, ph, 1.0 - exp(-30.0 * delta)), _kick * 0.3 if is_brute else 0.0)
	var hip_yaw := clampf(((_feet[1] as Vector3).z - (_feet[0] as Vector3).z) * 0.45, -0.22 - 0.08 * _spr, 0.22 + 0.08 * _spr)
	_pel_rot = Vector3(-0.08 * run * _gait_w - 0.1 * _spr, hip_yaw, -sway * (2.0 if is_brute else 1.5))

# The sprinting foot's flight, from toe-off (`off`, behind the hip) to the next
# landing (`land`, just ahead of it), as (distance along the stride, height of
# the ankle over its standing height): up behind, the heel tucked under the
# backside, carried through high under the driving knee, reaching forward,
# and pawed back down onto the ground.
static func _recovery(u: float, off: float, land: float) -> Vector2:
	const KEYS := [[0.0, 0.0, 0.12], [0.16, -0.08, 0.3], [0.34, 0.15, 0.5], [0.52, 0.5, 0.46],
		[0.7, 1.25, 0.3], [0.86, 1.15, 0.11], [1.0, 1.0, 0.0]]
	# key: [u, fraction of the way from `off` to `land` (outside 0..1 is past them), height]
	var i := 0
	while i < KEYS.size() - 2 and u > float(KEYS[i + 1][0]):
		i += 1
	var a: Array = KEYS[maxi(i - 1, 0)]
	var b: Array = KEYS[i]
	var c: Array = KEYS[i + 1]
	var d: Array = KEYS[mini(i + 2, KEYS.size() - 1)]
	var t := clampf((u - float(b[0])) / maxf(float(c[0]) - float(b[0]), 0.0001), 0.0, 1.0)
	var k := Vector2(float(b[1]), float(b[2])).cubic_interpolate(Vector2(float(c[1]), float(c[2])),
		Vector2(float(a[1]), float(a[2])), Vector2(float(d[1]), float(d[2])), t)
	var reach := land - off
	return Vector2(off + k.x * reach, k.y)

# The sprinting foot's pitch through its flight: toes trailing down behind,
# then pulled up as the leg reaches forward, flat-ish to land on the ball.
static func _recovery_pitch(u: float) -> float:
	if u < 0.35:
		return lerpf(-0.95, -1.15, smoothstep(0.0, 0.35, u))
	if u < 0.75:
		return lerpf(-1.15, 0.2, smoothstep(0.35, 0.75, u))
	return lerpf(0.2, -0.12, smoothstep(0.75, 1.0, u))

func _footstep(hs: float) -> void:
	if _player == null or global_position.distance_squared_to(_player.global_position) > 576.0:
		return   # only the men close enough to hear
	var step := "en_step"
	if infested:
		step = "step_drag"
	elif drowned:
		step = "step_wet"
	elif is_brute or is_warden or is_elite:
		step = "step_iron"
	elif is_signalman or is_artillery:
		step = "step_pack"
	elif is_runner or is_subop:
		step = "step_rush"
	elif is_sniper:
		step = "step_scrim"
	Sfx.play_3d(self, global_position, step, lerpf(-15.0, -7.0, clampf(hs / 6.0, 0.0, 1.0)) + (3.0 if is_brute else 0.0),
		randf_range(0.88, 1.08) * (0.8 if is_brute else 1.0))

# The upper body: lean, twist onto the target, breathing, the weapon's own
# motion per variant.
func _carry(delta: float, lv: Vector3, yawrate: float) -> void:
	if is_runner:
		# Shoulder, elbow, blade and guard all read the same frame of the cut.
		_swing_t = maxf(0.0, _swing_t - delta)
	var hs := _pace if _field else Vector2(lv.x, lv.z).length()
	var run := clampf((hs - 2.6) / 4.0, 0.0, 1.0)
	var dist := global_position.distance_to(_player.global_position) if _player != null else 99.0
	# is he up and fighting? (the runner raises his blade as he closes)
	var want_ready := (_amb_sight > 0.0 if ambient else (_can_see or dist < FIRE_RANGE * 1.2)) and _reload_t < 0.0
	if _rush:
		want_ready = (_can_see and dist < RUNNER_MELEE_RANGE + 8.0) or (is_runner and _swing_t > 0.0)
	if routed:
		want_ready = false                # (running: the weapon down)
	_ready_amt = lerpf(_ready_amt, 1.0 if want_ready else 0.0, 1.0 - exp(-6.0 * delta))
	if _rush and not want_ready and _can_see:
		_ready_amt = maxf(_ready_amt, clampf(1.0 - (dist - RUNNER_MELEE_RANGE) / 8.0, 0.0, 1.0))
	# a hunch, deeper on the move; flat out he drives forward from the hips
	var lean := -(0.05 + 0.1 * clampf(hs / 4.6, 0.0, 1.0) + 0.1 * run + 0.14 * _spr) - 0.05 * _ready_amt
	if is_warden and _shield_up:
		lean -= 0.07                                   # hunched in behind the plate
	if _rush:
		lean -= 0.05 + 0.05 * _ready_amt                # a predator's crouch, over his blade as he closes
		if is_runner:
			lean -= 0.02 * _spr + 0.05 * _ready_amt * _spr + 0.1 * _lunge_pose + 0.1 * _ready_amt * (1.0 - _spr)
		elif _lunge_t > 0.0:
			lean -= 0.22                               # thrown forward into the leap
		lean -= (0.22 if is_runner else 0.24) * _cut_k()
	if is_subop:
		lean -= 0.3 * _thrust_k()                      # a SubOperative: in behind the bayonet
		lean -= 0.18 * _spr + 0.42 * _so_crouch() / SUBOP_CROUCH   # ...low in his run, over his knees as he lands
		lean -= 0.38 * _so_tuck()                      # ...curled into a somersault
		if _so_dash_t > 0.0:
			lean -= 0.16                               # ...and down into a dash
	if is_brute:
		# the Maul's weight hangs out in front: he sits back against it, and in
		# the beat before a shell leans in over it and sinks (the tell: the
		# shot's timing is unchanged)
		var bt := 0.0
		if _can_see and _ready_amt > 0.5 and dist < (MAUL_RANGE * _scale * 1.5 if _maul else BRUTE_FIRE_RANGE):
			bt = 1.0 - clampf(_fire_t / BRUTE_BRACE, 0.0, 1.0)
		_brace = lerpf(_brace, bt, 1.0 - exp(-12.0 * delta))
		lean = 0.04 + 0.08 * _ready_amt - 0.05 * clampf(hs / 2.4, 0.0, 1.0) - 0.08 * _brace
		if _maul:
			lean -= 0.14 * clampf(hs / 6.0, 0.0, 1.0)   # head down into the charge
	var bank := clampf(yawrate * 0.04, -0.15, 0.15) - clampf(lv.x / 4.6, -1.0, 1.0) * 0.08
	var breath := sin(_breath_t * 1.6)
	var blade_to := -0.42 * _ready_amt if _shouldered() and _reload_t < 0.0 else 0.0
	if is_brute:
		blade_to = BRUTE_BLADE * _ready_amt      # left shoulder into the target, the Maul on his right hip
	_blade = lerpf(_blade, blade_to, 1.0 - exp(-6.0 * delta))
	var yaw := _aim_twist + _blade - _pel_rot.y * (1.3 + 0.5 * _spr)
	if _field:
		# Shoulder mass follows a cut in direction a little after the hips.
		_body_turn = lerpf(_body_turn, _aim_twist, 1.0 - exp(-17.0 * delta))
		_bank = lerpf(_bank, bank, 1.0 - exp(-10.0 * delta))
		bank = _bank
		yaw = _body_turn + _blade - _pel_rot.y * (1.48 if is_runner else 1.38 - 0.32 * _ready_amt)
		if not is_runner:
			bank -= 0.024 * _gait_w * sin(TAU * _gait - 0.37)
			lean += 0.014 * _gait_w * cos(2.0 * TAU * _gait - 0.82)
	if _rush:
		# the blade arm's shoulder drawn back while it is raised, then the whole
		# torso thrown round through the cut
		var twist := 0.3 * _ready_amt
		if is_runner:
			# Forward is -Z. Negative yaw draws back the right shoulder.
			twist = lerpf(-0.3 * _ready_amt - 0.12 * _lunge_pose, 0.55, _cut_k())
		elif _swing_t > 0.0:
			var u := 1.0 - _swing_t / RUNNER_SWING_TIME
			twist = lerpf(twist, -0.55, smoothstep(0.0, 0.38, u)) * (1.0 - smoothstep(0.5, 1.0, u)) + twist * smoothstep(0.5, 1.0, u)
		yaw += twist
	_spine_rot = Vector3(lean * 0.5 + _fl.x * 0.4, yaw * 0.45 + _fl.y * 0.4, bank * 0.5 + _fl.z * 0.5)
	_chest_rot = Vector3(lean * 0.5 + breath * 0.012 + _fl.x * 0.6, yaw * 0.55 + _fl.y * 0.6, bank * 0.5 + _fl.z * 0.5)
	if _kind != "rifle" or is_sentry or is_elite or is_subop or drowned or infested:
		_load_shift()
	if is_brute:
		_spine_rot.z -= _pel_rot.z * 0.6     # the waist rolls against the hips: shoulders level over the plod
	# chest-hung weapons swing as the old ones did; shouldered ones are solved in _pose
	_gun_recoil = lerpf(_gun_recoil, 0.0, 1.0 - exp(-11.0 * delta))
	if _rush:
		if not is_runner:
			_swing_t = maxf(0.0, _swing_t - delta)
	elif is_signalman:
		_lamp_mat.emission_energy_multiplier = 0.6 + _lamp_glow * 9.0   # (his hold is the handset's: _handset_hold)
	elif not _shouldered() and not is_brute:      # (the brute's Maul is laid from his hip: _brute_hold)
		var aim_pitch := -0.1
		if _aim_init:
			var d := _aim_pos - _gunarm.global_position
			aim_pitch = clampf(atan2(d.y, maxf(Vector2(d.x, d.z).length(), 0.001)), -1.0, 1.0)
		_aim_pitch = lerpf(_aim_pitch, aim_pitch, 1.0 - exp(-13.0 * delta))
		var base_pitch := lerpf(-0.6, _aim_pitch, _ready_amt)   # -0.6 = lowered on patrol
		var breath_sway := (sin(_breath_t * 1.3) * 0.02 + sin(_breath_t * 0.5) * 0.012) * _ready_amt
		_gun_rot.x = base_pitch + _gun_recoil + breath_sway
		_gun_rot.z = sin(_breath_t * 1.1) * 0.02 * _ready_amt + sin(_gait * TAU) * 0.03 * _gait_w * (1.0 - _ready_amt)

# The target, in the body's own space.
func _aim_body() -> Vector3:
	return _rig.global_transform.affine_inverse() * _aim_pos

# Look with the eyes ahead of the slower head turn. Aim and magazine are
# already in rig space. Take out the head's tilt, including the cheek weld.
func _gaze(delta: float, head: Transform3D, aim: Vector3, gun: Transform3D) -> void:
	var local := head.affine_inverse()
	var eye := Vector3(0, 0.103, -0.084)
	var direction := Vector3.FORWARD
	if _reload_t > RELOAD_TIME * 0.12 and _reload_t < RELOAD_TIME * 0.76:
		direction = local * (gun * _mag_xf.origin) - eye
	elif not routed and (_can_see or _amb_sight > 0.0 or _leans()):
		direction = local * aim - eye
	else:
		var travel := global_basis.inverse() * velocity
		travel.y = 0.0
		if travel.length_squared() > 0.25:
			travel = travel.normalized()
			# Glance along a strafe without trying to look behind on a backstep.
			direction = local.basis * Vector3(travel.x, -0.08, minf(-0.35, travel.z))
	var d := direction.normalized()
	# Line.eye maps a 30 by 15 mm patch with both axes reversed. Shift
	# just the iris texture by at most 5.7 mm sideways and 1.8 mm up/down.
	var offset := Vector3(clampf(d.x * 0.41, -0.19, 0.19), clampf(d.y * 0.79, -0.12, 0.12), 0)
	_iris.uv1_offset = _iris.uv1_offset.lerp(offset, 1.0 - exp(-23.0 * delta))

# Pose the skeleton: the chain from the pelvis up, the head onto the target, the
# weapon, then the limbs solved to reach.
func _pose(delta: float) -> void:
	_so_flip_f = _so_flip_xf() if _so_flip_t >= 0.0 else Transform3D.IDENTITY
	var gp := _so_flip_f * Transform3D(Basis.from_euler(_pel_rot), _pel)
	var gs := gp * Transform3D(Basis.from_euler(_spine_rot), Soldier.OFFSET[Soldier.SPINE])
	var gc := gs * Transform3D(Basis.from_euler(_chest_rot), Soldier.OFFSET[Soldier.CHEST])
	# the head finds the target, or looks about while he patrols
	var aim := _aim_body()
	if _so_flip_t >= 0.0:
		aim = aim.lerp(_so_flip_f * Vector3(0.0, 1.35, -6.0), _so_flip_w())   # (over in a somersault, the gun and his eyes go with him)
	var gn0 := gc * Transform3D(Basis.IDENTITY, Soldier.OFFSET[Soldier.NECK])
	var ll := gn0.basis.inverse() * (aim - gn0.origin - gn0.basis.y * 0.15)
	var want := Vector2(clampf(atan2(ll.y, maxf(Vector2(ll.x, ll.z).length(), 0.001)), -0.7, 0.6),
		clampf(atan2(-ll.x, -ll.z), -1.1, 1.1))
	var scan := Vector2(-0.06, sin(_breath_t * 0.5) * 0.35)
	# (a runner never takes his eyes off you once he has you, however far off)
	var eyes := 1.0 if (is_runner and _can_see and not ambient) or _leans() else _ready_amt
	_look = _look.lerp(scan.lerp(want, eyes), 1.0 - exp(-7.0 * delta))
	var weld := _ready_amt * (1.0 if _shouldered() and _reload_t < 0.0 else 0.0)   # cheek down on the stock
	_neck_rot = Vector3(_look.x * 0.4 - 0.1 * weld, _look.y * 0.4, 0.0)
	_head_rot = Vector3(_look.x * 0.6 - 0.12 * weld + _fh.x, _look.y * 0.6 + _fh.y, -0.22 * weld)
	if _rush:
		# closing in, chin down and glaring up at you over the blade
		_neck_rot.x -= 0.14 * _ready_amt
		_head_rot.x += 0.06 * _ready_amt
	_role_motion()
	var gn := gc * Transform3D(Basis.from_euler(_neck_rot), Soldier.OFFSET[Soldier.NECK])
	var gh := gn * Transform3D(Basis.from_euler(_head_rot), Soldier.OFFSET[Soldier.HEAD])
	if is_signalman:
		_handset_hold(gh)
	else:
		_weapon_pose(gc, aim)
	var gg := gc * _gun_xf
	_bone(Soldier.PELVIS, gp)
	_bone(Soldier.SPINE, gp.affine_inverse() * gs)
	_bone(Soldier.CHEST, gs.affine_inverse() * gc)
	_bone(Soldier.NECK, gc.affine_inverse() * gn)
	_bone(Soldier.HEAD, gn.affine_inverse() * gh)
	_bone(Soldier.GUN, _gun_xf)
	_bone(Soldier.MAG, _mag_xf)
	_gunarm.transform = gg
	if _iris != null and not _dead and not infested and (_player == null or global_position.distance_squared_to(_player.global_position) < 625.0):
		_gaze(delta, gh, aim, gg)
	_head.transform = gh
	for side in 2:
		_arm(side, gc)
		_leg(side, gp)

# Carry the weight of the upper kit a little behind the feet. Apply before
# the arm solve, so hands remain on the handset and grips through the sway.
func _load_shift() -> void:
	var stride := _gait * TAU
	var swing := sin(stride - 0.54) * _gait_w
	var plant := cos(2.0 * stride - 0.77) * _gait_w
	var free := 1.0 - _ready_amt
	var breath := sin(_breath_t * 1.85)
	if infested:
		_spine_rot.x -= 0.086 + 0.035 * plant
		_chest_rot.z -= 0.057 + 0.062 * swing
	elif drowned:
		_spine_rot.z += 0.037 * breath
		_chest_rot.x -= 0.062 * free + 0.022 * swing
	elif is_runner:
		_spine_rot.x -= 0.033 * _gait_w + 0.018 * plant
		_chest_rot.y += 0.048 * swing
		_chest_rot.z += 0.033 * swing
	elif is_signalman:
		_spine_rot.x -= 0.054 + 0.017 * plant
		_chest_rot.z += 0.04 * swing - 0.032 * _lamp_glow
		_chest_rot.y += 0.023 * breath * free + 0.043 * _lamp_glow
	elif is_artillery:
		_spine_rot.x -= 0.075 + 0.022 * plant
		_chest_rot.z += 0.031 * swing - 0.019 * free
		_chest_rot.y -= 0.024 * swing * free
	elif is_brute:
		# The shoulder on the handle sinks into each plant. Settle both
		# shoulders as the gun comes up and the brace takes his weight.
		var loose := 1.0 - _brace
		_spine_rot.x -= (0.028 * plant + 0.012 * breath) * loose
		_chest_rot.z += (0.047 * swing - 0.027 * free) * loose
		_chest_rot.y -= 0.031 * swing * free
	elif is_warden:
		_chest_rot.z += 0.032 * swing
		_spine_rot.x -= 0.029 * plant + 0.012 * breath
		_chest_rot.y -= 0.018 * swing * free
	elif is_sniper or is_sentry:
		_spine_rot.x -= 0.058 * free + 0.021 * _ready_amt
		_chest_rot.y += free * 0.054 * sin(_breath_t * 1.24 - 0.7)
		_chest_rot.z += 0.016 * swing * free
	elif is_elite or is_subop:
		_chest_rot.y += (0.068 if is_subop else 0.032) * swing * free
		_spine_rot.z -= 0.029 * swing * free
		_spine_rot.x -= 0.019 * plant * free
	else:
		_chest_rot.y += 0.035 * swing * free
		_spine_rot.z -= 0.032 * swing * free

# Follow-through on the existing gait. Avoid moving the body root, foot
# targets or attack windups. Attention settles as the character takes aim.
func _role_motion() -> void:
	var free := 1.0 - _ready_amt
	var stride := _gait * TAU
	var t := _breath_t
	var turn := sin(stride - 0.64) * _gait_w
	if infested:
		var twitch := pow(maxf(0.0, sin(t * 3.11)), 18.0)
		_head_rot.z += 0.157 + 0.211 * twitch
		_neck_rot.x -= 0.141 + 0.063 * turn
		_head_rot.y += 0.083 * sin(t * 5.1) * twitch
	elif drowned:
		_head_rot.z += 0.095 * cos(t * 1.05)
		_neck_rot.x -= 0.089 * free
	elif is_runner:
		# his head rides level over the sprint, his chin down
		if not _can_see:
			_neck_rot.x += 0.24 * _spr
			_head_rot.x += 0.2 * _spr
		_head_rot.z -= 0.02 * turn
	elif is_signalman:
		_head_rot.z -= 0.123 + 0.069 * sin(t * 1.87)
		_neck_rot.x += 0.066 * sin(t * 2.98) - 0.11 * _lamp_glow
	elif is_brute or is_warden or is_artillery:
		_neck_rot.x -= (0.04 + 0.045 * cos(2.0 * stride - 0.8) * _gait_w) * (1.0 - _brace)
		_head_rot.z += turn * 0.049
	elif is_sniper or is_sentry:
		_head_rot.y += 0.171 * tanh(3.0 * sin(1.24 * t)) * free
		_head_rot.x += 0.048 * cos(t * 1.14) * free
	elif is_subop or is_elite:
		_head_rot.y += 0.093 * tanh(4.0 * sin(t * 1.7)) * free
		_neck_rot.z -= 0.046 * turn

func _bone(i: int, t: Transform3D) -> void:
	_sk.set_bone_pose_position(i, t.origin)
	_sk.set_bone_pose_rotation(i, t.basis.get_rotation_quaternion())

# The weapon: shouldered guns aimed down the line to the target from the right
# shoulder pocket (or carried at the low ready on patrol), chest-hung ones
# swung as before. Sets where the hands go and where the magazine is.
func _weapon_pose(gc: Transform3D, aim: Vector3) -> void:
	var grips := _grips()
	_mag_xf = Transform3D(Basis.IDENTITY, _mag_rest())
	if _rush and not is_runner:
		# THE HOST's raised (2026-11-29): the gun let fall (its bone shrunk to
		# nothing inside him), the bare hand where a runner's knife hand goes:
		# pumping, on guard, clawing down across him
		_gun_xf = Transform3D(Basis.IDENTITY, Vector3(0.0, -0.3, 0.0))
		_hands[0] = _runner_hand(gc)
		_hands[1] = null
		return
	if not _shouldered():
		if _leans():
			_lean_hands(gc)
			return
		if is_runner:
			# the knife goes where his fist goes: pumping, on guard, slashing
			var hand := _knife_hand(gc)
			var k := _grip_xf(Transform3D.IDENTITY, grips[0], 1.0)
			_gun_xf = gc.affine_inverse() * (hand * k.affine_inverse())
			_hands[0] = hand
			_hands[1] = null
			return
		if is_warden:
			_warden_hands(gc)
			return
		if is_brute:
			_brute_hold(gc, aim, grips)
			return
		_gun_xf = Transform3D(Basis.from_euler(_gun_rot), Vector3.ZERO)
		var gg := gc * _gun_xf
		for side in 2:
			_hands[side] = _grip_xf(gg, grips[side], 1.0 if side == 0 else -1.0) if grips[side] != null else null
		return
	var pocket := gc * Vector3(0.1, 0.17, -0.09)
	var f := aim - pocket
	if f.length() < 0.5:
		f = -gc.basis.z
	f = f.normalized()
	var aimed := Transform3D(Basis.from_euler(Vector3(clampf(asin(clampf(f.y, -1.0, 1.0)), -1.0, 1.0), atan2(-f.x, -f.z), 0.0)), pocket)
	var sway := Vector3(sin(_breath_t * 1.3) * 0.012 + sin(_breath_t * 0.5) * 0.008, sin(_breath_t * 0.9) * 0.01, 0.0)
	aimed = aimed * Transform3D(Basis.from_euler(sway + Vector3(_kick * 0.9, 0.0, 0.0)), Vector3(0.0, 0.0, _kick * 0.2))
	if is_subop and _so_cut_t > 0.0:
		# the bayonet: drawn back, then driven down his line into you, and back
		aimed = aimed * Transform3D(Basis.from_euler(Vector3(-0.12 * _thrust_k(), 0.0, 0.0)), Vector3(0.0, -0.03 * _thrust_k(), -_thrust_push()))
	var infantry := _kind == "rifle" and not is_elite and not is_subop
	var low: Transform3D
	if infantry:
		low = gc * Transform3D(Basis.from_euler(Vector3(-0.61, 0.71, -0.24)), Vector3(0.12, 0.079, -0.113))
		if _field:
			# Give the supported rifle a little inertia before he shoulders it.
			var phase := _gait * TAU - 0.44
			var roll := sin(phase) * _gait_w
			var dip := cos(2.0 * phase) * _gait_w
			low *= Transform3D(Basis.from_euler(Vector3(0.036 * dip, 0.042 * roll, 0.024 * roll)), Vector3(0.012 * roll, -0.009 * dip, 0.0))
	else:
		low = gc * Transform3D(Basis.from_euler(Vector3(-0.75, 0.55, -0.3)), Vector3(0.11, 0.0, -0.17))
	var hold := low.interpolate_with(aimed, _ready_amt)
	if infantry:
		# Tuck the butt as it clears the vest on the way to the shoulder.
		hold.origin += hold.basis.z * (0.14 * _ready_amt * (1.0 - _ready_amt))
	var hand_l: Transform3D
	if _reload_t >= 0.0:
		# reloading: the rifle is brought in and canted, magazine well toward the left hand
		var u := _reload_t / RELOAD_TIME
		var rk := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.84, 1.0, u))
		var load: Transform3D
		if infantry:
			# Cant the well in toward the support hand while it strips the magazine.
			load = gc * Transform3D(Basis.from_euler(Vector3(0.15, 0.64, -0.52)), Vector3(0.117, 0.065, -0.15))
		else:
			load = gc * Transform3D(Basis.from_euler(Vector3(0.1, 0.35, 0.6)), Vector3(0.1, 0.02, -0.24))
		hold = hold.interpolate_with(load, rk)
		hand_l = _reload_hand(hold, gc, u)
	else:
		hand_l = _grip_xf(hold, grips[1], -1.0)
	_gun_xf = gc.affine_inverse() * hold
	_hands[0] = _grip_xf(hold, grips[0], 1.0)
	_hands[1] = hand_l

# The brute's Maul: its breech braced on his right hip and laid from there onto
# the target (BRUTE_PITCH keeps the arms in reach; the shell aims itself), each
# shot kicking the muzzle up and the breech back into his hip; on patrol it rides
# at low port across his left knee, nodding and swinging with his stride. Both
# hands keep their grips through the raise, the left sliding along the handle.
func _brute_hold(gc: Transform3D, aim: Vector3, grips: Array) -> void:
	var pivot := gc * BRUTE_HIP
	var f := aim - pivot
	if f.length() < 0.5:
		f = -gc.basis.z
	f = f.normalized()
	var pitch := clampf(asin(clampf(f.y, -1.0, 1.0)), BRUTE_PITCH.x, BRUTE_PITCH.y)
	var aimed := Transform3D(Basis.from_euler(Vector3(pitch, atan2(-f.x, -f.z), 0.0)), pivot)
	var sway := Vector3(sin(_breath_t * 1.3) * 0.012, sin(_breath_t * 0.9) * 0.01, 0.0)
	aimed = aimed * Transform3D(Basis.from_euler(sway + Vector3(_gun_recoil * 0.4, 0.0, 0.0)), Vector3(0.0, 0.0, _gun_recoil * 0.12))
	if _maul_t > 0.0:
		# the blow: the Maul's head reared up and drawn back to his hip, then
		# driven down and out into you, and hauled back
		var mk := _maul_k()
		aimed = aimed * Transform3D(Basis.from_euler(Vector3(0.75 * maxf(mk, 0.0) + 0.5 * minf(mk, 0.0), 0.0, 0.0)),
			Vector3(0.0, 0.06 * maxf(mk, 0.0), 0.18 * maxf(mk, 0.0) + 0.4 * minf(mk, 0.0)))
	var step := TAU * _gait
	var load := cos(2.0 * step - 1.14) * _gait_w
	var drift := sin(step - 0.78) * _gait_w
	var bob := Vector3(-0.029 * load, 0.034 * drift, -0.032 * drift)
	var carry := BRUTE_CARRY_AT + Vector3(0.013 * drift, -0.014 * load, 0.008 * load)
	var low := gc * Transform3D(Basis.from_euler(BRUTE_CARRY_ROT + bob), carry)
	var hold := low.interpolate_with(aimed, _ready_amt)
	_gun_xf = gc.affine_inverse() * hold
	var gl: Array = (grips[1] as Array).duplicate()
	gl[0] = BRUTE_HANDLE_CARRY.lerp(gl[0], _ready_amt)
	_hands[0] = _grip_xf(hold, grips[0], 1.0)
	_hands[1] = _grip_xf(hold, gl, -1.0)

# The signalman carries no weapon, only the handset at his ear: it rides his
# head (`gh`) as he looks about, his right hand rides it, the left hangs free.
func _handset_hold(gh: Transform3D) -> void:
	_mag_xf = Transform3D(Basis.IDENTITY, _mag_rest())
	_gun_xf = Transform3D.IDENTITY
	_hands[0] = _grip_xf(gh, _grips()[0], 1.0)
	_hands[1] = null

# The handset's own frame in his head's space: centred between ear and mouth,
# +Y up it to the earpiece, +X out from his cheek.
static func _handset_xf() -> Transform3D:
	var y := (HANDSET_EAR - HANDSET_MOUTH).normalized()
	var x := (Vector3.RIGHT - y * y.x).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), (HANDSET_EAR + HANDSET_MOUTH) * 0.5)

# The left hand's reload: onto the magazine, strip it, stow it in the vest and
# draw a fresh one, up into the well, seat it, slap the bolt catch, back to the
# handguard. Moves the magazine with it while it holds one.
func _reload_hand(gg: Transform3D, gc: Transform3D, u: float) -> Transform3D:
	var home := gg * Transform3D(Basis.IDENTITY, _mag_rest())
	var out := gg * Transform3D(Basis(Vector3.RIGHT, 0.2), _mag_rest() + Vector3(0.0, -0.18, 0.02))
	var under := gg * Transform3D(Basis.IDENTITY, _mag_rest() + Vector3(0.0, -0.09, 0.0))
	var pouch := gc * Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(-0.088, -0.08, -0.175))
	var guard := _grip_xf(gg, _grips()[1], -1.0)
	var slap := _grip_xf(gg, [Vector3(-0.05, 0.025, -0.37), Vector3(0.0, 0.0, -1.0), Vector3(-1.0, 0.3, 0.0)], -1.0)
	# the magazine's path, and where the hand rides on it
	var keys := [0.13, 0.25, 0.42, 0.48, 0.62, 0.7]
	var mags := [home, out, pouch, pouch, under, home]
	var m := home
	if u >= keys[0] and u < keys[5]:
		for k in 5:
			if u < keys[k + 1]:
				m = (mags[k] as Transform3D).interpolate_with(mags[k + 1], smoothstep(keys[k], keys[k + 1], u))
				break
		_mag_xf = gg.affine_inverse() * m
		return _grip_xf(m, Soldier.MAG_GRIP, -1.0)
	if u < keys[0]:
		return guard.interpolate_with(_grip_xf(home, Soldier.MAG_GRIP, -1.0), smoothstep(0.0, keys[0], u))
	if u < 0.78:
		var k := smoothstep(0.7, 0.78, u)
		return _grip_xf(home, Soldier.MAG_GRIP, -1.0).interpolate_with(slap, k * k)
	return slap.interpolate_with(guard, smoothstep(0.8, 0.95, u))

# A sprinting arm: bent at the elbow and swung hard against its own leg, the
# fist driving back past the hip as that foot lands ahead, and coming up by the
# chin half a stride later.
func _pump_hand(side: int, gc: Transform3D) -> Transform3D:
	var s := 1.0 if side == 0 else -1.0
	if is_runner:
		var arm := _runner_arm(side)
		return gc * Transform3D(Basis.from_euler(Vector3(arm[1] + 0.3 * arm[2], 0.0, -0.22 * s)), arm[0])
	var k := 0.5 - 0.5 * cos(TAU * fposmod(_gait + 0.5 * float(side), 1.0))
	var back := Vector3(0.22 * s, -0.3, 0.18)
	var front := Vector3(0.06 * s, 0.07, -0.32)
	var pos := back.lerp(front, k) + Vector3(0.03 * s, 0.05, 0.0) * sin(k * PI)
	return Transform3D(gc.basis * Basis.from_euler(Vector3(lerpf(0.55, 1.55, k), 0.0, -0.3 * s)), gc * pos)

# The runner's knife hand (redone 2026-11-21 with the knife: the machete's holds,
# cocked over the shoulder and raised in the leap, read as a sword's high guard,
# and from the front his fist at his ear with a dark blade over it was the
# signalman's handset). Far off, flat out, the knife carried low and trailing,
# pumping a little with the stride; closing in, on guard: raised before his right
# chest, the point toward you and up, weaving slowly, the empty hand up in a
# guard before him; in the leap, the arm thrown out and the point leading; then
# the slash: drawn back by his shoulder, a quickening cut down across him to his
# left hip, and back to guard. Toned down 2026-11-21 (asked for: "WAAAAY too
# goofy and robotic"): his head no longer snaps from point to point and he no
# longer rocks on the balls of his feet. Then (asked for the same day: "i liked
# how the runner held their blade up like they were about to fuck you up.
# restore that and give their motions a bit more menace/intensity") the guard
# raised to his upper chest, the lean, twist and leap put back, the knife's
# weave, and his chin down glaring up at you as he closes. (The blow lands as
# the swing starts, _runner_swing: this is how it looks.)
const RUNNER_TRAIL := [Vector3(0.26, -0.33, 0.12), Vector3(0.12, -0.5, 0.86), Vector3(-0.95, 0.05, 0.1)]
const RUNNER_RAISED := [Vector3(0.2, 0.04, -0.24), Vector3(0.0, 0.42, -0.91), Vector3(0.95, 0.0, 0.0)]
const RUNNER_OVERHEAD := [Vector3(0.12, 0.02, -0.42), Vector3(0.0, 0.1, -1.0), Vector3(1.0, 0.0, 0.0)]
const RUNNER_COCK := [Vector3(0.25, 0.14, 0.0), Vector3(-0.3, 0.45, -0.84), Vector3(0.9, 0.3, -0.1)]
const RUNNER_CUT := [Vector3(-0.2, -0.3, -0.34), Vector3(-0.62, -0.62, -0.47), Vector3(0.25, 0.92, -0.2)]

# A runner's arm at the sprint, swung from the shoulder and folded at the elbow
# (2026-12-26, asked for: the last rework's read as goofy, his elbow out like a
# wing, the knife pointed behind him, both hands held out before him like a tray
# as he closed). Flat out both fists drive from the hip to the chin, close to his
# ribs; closing in (`g`), the knife comes up before his right shoulder and the
# empty hand goes out for you, and both still work with his stride. Worked in
# angles, down his arm from hanging (0) forward, so nothing ever flips over.
# Returns [the wrist, in his chest's space; the forearm's angle; g].
const RUNNER_DRIVE := 0.95         # how far each arm swings either way, flat out
func _runner_arm(side: int) -> Array:
	var s := 1.0 if side == 0 else -1.0
	var g := smoothstep(0.0, 1.0, _ready_amt)
	var c := -s * cos(TAU * _gait - 0.22) * _gait_w * lerpf(0.35, 1.0, _spr)      # 1: the fist up before him
	var arm := lerpf(0.1, 0.0, _spr) + RUNNER_DRIVE * c
	var fore := arm + lerpf(lerpf(0.45, 1.1, _gait_w), 1.68, _spr) + 0.3 * c      # (stood still, his arms hang)
	arm = lerpf(arm, (0.0 + 0.3 * c) if side == 0 else (0.88 + 0.34 * c), g)
	fore = lerpf(fore, (2.2 + 0.24 * c) if side == 0 else (2.4 + 0.24 * c), g)
	if side == 1:
		arm = lerpf(arm, 1.35, _lunge_pose)           # in the leap the empty hand is thrown out at you
		fore = lerpf(fore, 2.1, _lunge_pose)
	var out := lerpf(0.09, 0.19 if side == 0 else 0.1, g)       # the elbow off his ribs...
	var over := lerpf(0.2, 0.0 if side == 0 else 0.12, g) + 0.14 * c * (1.0 - g)     # ...and the fist in across him as it comes up
	var wrist: Vector3 = _off[Soldier.UARM_R if side == 0 else Soldier.UARM_L]
	wrist += Vector3(out * s, -cos(arm), -sin(arm)).normalized() * _arm_len.x
	wrist += Vector3(-over * s, -cos(fore), -sin(fore)).normalized() * _arm_len.y
	return [wrist, fore, g]

# The knife goes with his forearm: in the sprint it stands out of his fist, point
# forward as the fist passes his hip and up as it comes by his chin; closing in
# the point stands up before his shoulder, the flat of it turned to you (straight
# at you it was a black dot). Then the leap, the fist cocked
# high by his shoulder, and the cut, from there down across him to his left hip.
const RUNNER_HIGH := [Vector3(0.31, 0.36, -0.06), Vector3(-0.42, 0.88, -0.24), Vector3(0.8, 0.3, 0.5)]
func _knife_hand(gc: Transform3D) -> Transform3D:
	var arm := _runner_arm(0)
	var g: float = arm[2]
	var fore: float = arm[1]
	var tip := fore + lerpf(0.95, 0.8, g)
	var along := Vector3(0.0, -cos(fore), -sin(fore))
	var hand := _grip_xf(Transform3D.IDENTITY, [(arm[0] as Vector3) + along * 0.088,
		Vector3(-0.26 * g, -cos(tip), -sin(tip)), Vector3(1.0, 0.0, 0.9 * g)], 1.0)
	var high := _grip_xf(Transform3D.IDENTITY, RUNNER_HIGH, 1.0)
	hand = hand.interpolate_with(high, _lunge_pose)
	if _swing_t > 0.0:
		var end := _grip_xf(Transform3D.IDENTITY, RUNNER_CUT, 1.0)
		var u := 1.0 - _swing_t / RUNNER_CUT_TIME
		var through := smoothstep(0.1, 0.42, u)
		var slash := high.interpolate_with(end, through)
		slash.origin += Vector3(0.05, 0.02, -0.2) * sin(PI * through)      # round before him, not through his chest
		hand = hand.interpolate_with(slash, smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.62, 1.0, u)))
	return gc * hand

# The Host's empty-handed rush.
func _runner_hand(gc: Transform3D) -> Transform3D:
	var trail := _pump_hand(0, gc).interpolate_with(_grip_xf(gc, RUNNER_TRAIL, 1.0), 0.7)
	var raised := _grip_xf(gc, RUNNER_RAISED, 1.0)
	# on guard the point is never still: a slow weave, a few centimetres, a figure of eight
	raised.origin += gc.basis * Vector3(sin(_breath_t * 2.3) * 0.025, sin(_breath_t * 4.6) * 0.016, cos(_breath_t * 2.3) * 0.02)
	if _lunge_t > 0.0:
		raised = raised.interpolate_with(_grip_xf(gc, RUNNER_OVERHEAD, 1.0), smoothstep(0.0, 0.12, RUNNER_LUNGE_TIME - _lunge_t))
	var hold := trail.interpolate_with(raised, _ready_amt)
	if _swing_t <= 0.0:
		return hold
	var cocked := _grip_xf(gc, RUNNER_COCK, 1.0)
	var cut := _grip_xf(gc, RUNNER_CUT, 1.0)
	var u := 1.0 - _swing_t / RUNNER_SWING_TIME
	if u < 0.12:
		return raised.interpolate_with(cocked, smoothstep(0.0, 0.12, u))
	if u < 0.42:
		var k := (u - 0.12) / 0.3
		return cocked.interpolate_with(cut, k * k)
	if u < 0.48:
		return cut
	return cut.interpolate_with(hold, smoothstep(0.48, 1.0, u))

# How far into his cut a runner is, as the body goes with it (0 to 1 and back).
func _cut_k() -> float:
	if _swing_t <= 0.0:
		return 0.0
	if is_runner:
		var v := 1.0 - _swing_t / RUNNER_CUT_TIME
		return smoothstep(0.08, 0.42, v) * (1.0 - smoothstep(0.62, 1.0, v))
	var u := 1.0 - _swing_t / RUNNER_SWING_TIME
	return smoothstep(0.1, 0.4, u) * (1.0 - smoothstep(0.48, 1.0, u))

# A hand closed on a grip [bar, index side, palm side] in `frame`: where the
# hand's own bone (the wrist) has to be, and which way it turns.
func _grip_xf(frame: Transform3D, grip: Array, s: float) -> Transform3D:
	var bar: Vector3 = frame * (grip[0] as Vector3)
	var hb := _gframe(frame.basis * (grip[1] as Vector3), frame.basis * (grip[2] as Vector3)) \
		* _gframe(Vector3.FORWARD, Vector3(s, 0.0, 0.0)).transposed()
	return Transform3D(hb, bar - hb * Vector3(Soldier.BAR.x * s, Soldier.BAR.y, Soldier.BAR.z))

static func _gframe(a: Vector3, n: Vector3) -> Basis:
	var x := a.normalized()
	var y := (n - x * n.dot(x)).normalized()
	return Basis(x, y, x.cross(y))

# Two bones from `root` reaching for `tgt`, the middle joint bent toward
# `pole`. Returns the two bones' body-space bases (each bone runs down its own
# -Y; both hinge about their X) and the middle joint.
static func _two_bone(root: Vector3, tgt: Vector3, a: float, b: float, pole: Vector3, leg: bool) -> Array:
	var d := tgt - root
	var len := d.length()
	var dir := d / len if len > 0.0001 else Vector3.DOWN
	var dist := clampf(len, absf(a - b) + 0.01, a + b - 0.0005)
	var ca := clampf((a * a + dist * dist - b * b) / (2.0 * a * dist), -1.0, 1.0)
	var pp := pole - dir * pole.dot(dir)
	if pp.length() < 0.0001:
		pp = dir.cross(Vector3.RIGHT)
	pp = pp.normalized()
	var mid := root + dir * (a * ca) + pp * (a * sqrt(1.0 - ca * ca))
	var u1 := (mid - root).normalized()
	var u2 := (root + dir * dist - mid).normalized()
	var x := (u1.cross(pp) if leg else pp.cross(u1)).normalized()
	return [Basis(x, -u1, x.cross(-u1)), Basis(x, -u2, x.cross(-u2)), mid]

func _arm(side: int, gc: Transform3D) -> void:
	var s := 1.0 if side == 0 else -1.0
	var ua := Soldier.UARM_R if side == 0 else Soldier.UARM_L
	var sh := gc * (_off[ua] as Vector3)
	var hand: Transform3D
	var free := _hands[side] == null
	if free:
		# a free arm hangs and swings against its own leg; running, it bends at
		# the elbow and pumps
		var sw := -sin(TAU * (_gait + 0.5 * float(side))) * 0.3 * _gait_w
		hand = Transform3D(gc.basis * Basis(Vector3.RIGHT, sw * 0.6 + 0.15), sh + gc.basis * Vector3(0.05 * s, -0.5, -sw * 0.35 - 0.05))
		if _spr > 0.01:
			hand = hand.interpolate_with(_pump_hand(side, gc), _spr)
		if is_runner:
			hand = _pump_hand(side, gc)
		elif _rush and side == 1 and _ready_amt > 0.01:
			# closing in, the empty hand up in a fighter's guard out before his chest,
			# bent at the elbow (straight out level it was a sleepwalker's arm)
			var reach := Transform3D(gc.basis * Basis.from_euler(Vector3(1.15, 0.0, 0.45)), gc * Vector3(-0.19, 0.1, -0.34))
			hand = hand.interpolate_with(reach, _ready_amt * 0.8)
		if _rush and side == 1 and _swing_t > 0.0:
			# and in the slash it comes up before his face, guarding
			var torn := Transform3D(gc.basis * Basis.from_euler(Vector3(1.35, 0.0, 0.55)), gc * Vector3(-0.12, 0.2, -0.26))
			hand = hand.interpolate_with(torn, _cut_k())
	else:
		hand = _hands[side]
	var pole := Vector3(0.75 * s, -0.45, 0.5).lerp(Vector3(0.35 * s, -0.2, 1.0), _spr if (free or _rush) else 0.0)
	if is_runner:
		# elbows back and close in the drive, the knife's out as it is cocked and cut
		var wide := maxf(_lunge_pose, _cut_k()) if side == 0 else 0.0
		pole = Vector3(lerpf(0.22, 0.3, _ready_amt) * s, -0.35, 1.0).lerp(Vector3(0.9, -0.45, 0.6), wide)
		if _leans():
			pole = Vector3(0.75 * s, -0.6, 0.12)    # (folded, or at the knife: his elbows down and out)
	if is_brute and not free and side == 0:
		pole = Vector3(0.45, -0.4, 1.0)    # the gun elbow tucked back along his ribs
	elif is_signalman and side == 0:
		pole = Vector3(0.35, -0.85, -0.55)  # the handset elbow down before his chest
	var ik := _two_bone(sh, hand.origin, _arm_len.x, _arm_len.y, gc.basis * pole, false)
	var ub: Basis = ik[0]
	var fb: Basis = ik[1]
	_limb_q[side * 3] = (gc.basis.inverse() * ub).get_rotation_quaternion()
	_limb_q[side * 3 + 1] = (ub.inverse() * fb).get_rotation_quaternion()
	_limb_q[side * 3 + 2] = (fb.inverse() * hand.basis).orthonormalized().get_rotation_quaternion()
	_sk.set_bone_pose_rotation(ua, _limb_q[side * 3])
	_sk.set_bone_pose_rotation(ua + 1, _limb_q[side * 3 + 1])
	_sk.set_bone_pose_rotation(ua + 2, _limb_q[side * 3 + 2])

func _leg(side: int, gp: Transform3D) -> void:
	var s := 1.0 if side == 0 else -1.0
	var th := Soldier.THIGH_R if side == 0 else Soldier.THIGH_L
	var pole := Vector3(0.12 * s, 0.0, -1.0)
	var yaw := -0.1 * s
	if is_brute:
		# a power stance: knees driven out over turned-out toes, the braced back
		# (right) foot turned 30 deg once he has squared up to fire
		var sq := _ready_amt * (1.0 - _gait_w)
		pole = Vector3(0.3 * s, 0.0, -1.0)
		yaw = -(0.22 + (0.3 * sq if side == 0 else 0.0)) * s
	var ik := _two_bone(gp * (_off[th] as Vector3), _so_flip_f * (_feet[side] as Vector3), Soldier.THIGH, Soldier.SHIN, _so_flip_f.basis * pole, true)
	var tb: Basis = ik[0]
	var sb: Basis = ik[1]
	var fb := _so_flip_f.basis * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _toe[side])
	_limb_q[6 + side * 3] = (gp.basis.inverse() * tb).get_rotation_quaternion()
	_limb_q[6 + side * 3 + 1] = (tb.inverse() * sb).get_rotation_quaternion()
	_limb_q[6 + side * 3 + 2] = (sb.inverse() * fb).get_rotation_quaternion()
	_sk.set_bone_pose_rotation(th, _limb_q[6 + side * 3])
	_sk.set_bone_pose_rotation(th + 1, _limb_q[6 + side * 3 + 1])
	_sk.set_bone_pose_rotation(th + 2, _limb_q[6 + side * 3 + 2])

# A standing man at rest, before his first animated frame.
func _rest_pose() -> void:
	_limb_q.resize(12)
	for i in 12:
		_limb_q[i] = Quaternion.IDENTITY
	_pose(0.0)

# ---------------------------------------------------------------- hits ------

# How a man takes a round: the torso knocked back and twisted away from the side
# it struck, the head snapped back by a headshot, the knees buckling under a leg
# hit; a heavy blow staggers him a step and spoils his aim.
func _react(amount: float, point: Vector3) -> void:
	if _rig == null:
		return
	if is_gargoyle:
		_garg_react(amount, point)
		return
	var lp := _rig.global_transform.affine_inverse() * point if point != Vector3.ZERO else Vector3(0.0, 1.25, 0.0)
	var from := _player.global_position + Vector3(0.0, 1.4, 0.0) if _player != null else global_position - global_transform.basis.z * 5.0
	var dw := (point - from).normalized() if point != Vector3.ZERO else global_transform.basis.z
	_hit_blast = Main._blast_at.is_finite()
	if _hit_blast:
		# a blast: away from where it went off, and up off his feet
		var off := global_position + Vector3(0.0, 0.9 * _scale, 0.0) - Main._blast_at
		off.y = maxf(off.y, 0.0) + 0.6
		dw = off.normalized()
	var d := global_transform.basis.inverse() * dw
	var k := clampf(amount / 40.0, 0.25, 2.2)
	_hit_dir = d
	_hit_part = 0 if lp.y >= _neck() else (2 if lp.y < 0.86 else 1)
	var now := Time.get_ticks_msec()
	_hit_dmg = (_hit_dmg if now - _hit_ms < BLOW_MS else 0.0) + amount
	_hit_ms = now
	var side := clampf(lp.x / 0.2, -1.0, 1.0)
	match _hit_part:
		0:
			_fhv += Vector2(d.z * 7.0, -side * d.z * 6.0 + d.x * 3.0) * k
			_flv += Vector3(d.z * 1.4, -side * 1.2 * d.z, -d.x * 1.0) * k
		1:
			_flv += Vector3(d.z * 2.8, -side * 3.0 * d.z, -d.x * 2.2) * k
			_fhv += Vector2(d.z * 1.5, 0.0) * k
			_dipv += 0.25 * k
		2:
			_dipv += 1.0 * k
			_flv += Vector3(-1.4, -side * 1.0, 0.0) * k
	_hit_acc += amount
	if _hit_acc >= _stagger_at() and _stagger_t <= 0.0 and _hp > 0.0:
		# staggered: a step back, the shot he was lining up is spoiled
		_stagger_t = 0.45
		var push := Vector3(dw.x, 0.0, dw.z).normalized() * 3.2
		velocity.x += push.x
		velocity.z += push.z
		_dipv += 1.2
		if _windup_t > 0.0:
			_windup_t = 0.0
			_flash.visible = false
			_flash.scale = Vector3.ONE
		_fire_t = maxf(_fire_t, 0.55)
		_settle_t = 0.0

# Your melee landed on him and he lived (gun.gd melee_strike, 2026-12-08): driven
# back a step along `dir`, rocked, and the shot he was laying spoiled. A brute
# gives half as far; a SubOperative or an elite brute barely gives and is not
# put off his stride; a drone or gargoyle is only shoved.
func melee_knock(dir: Vector3) -> void:
	if _dead:
		return
	var heavy := is_subop or (is_brute and is_elite)
	var push := 1.2 if heavy else (2.6 if is_brute else 5.2)
	velocity.x += dir.x * push
	velocity.z += dir.z * push
	if is_gargoyle or heavy:
		return
	_stagger_t = maxf(_stagger_t, 0.55)
	_dipv += 1.4
	if _windup_t > 0.0:
		_windup_t = 0.0
		_flash.visible = false
		_flash.scale = Vector3.ONE
	_fire_t = maxf(_fire_t, 0.6)
	_settle_t = 0.0

# SKULLCRACKER I: your round in his head and he reels: rocked back, his slide
# all but stopped (_shock_k), nothing fired, laid or begun for SKULL_STUN
# (_stagger_t), the shot he was laying spoiled. Each headshot starts it over.
func _skull_stun() -> void:
	_skull_t = SKULL_STUN
	_stagger_t = maxf(_stagger_t, SKULL_STUN)
	_fire_t = maxf(_fire_t, SKULL_STUN)
	_settle_t = 0.0
	_dipv += 1.6
	_lunge_t = 0.0
	if _windup_t > 0.0:
		_windup_t = 0.0
		if _flash != null:
			_flash.visible = false
			_flash.scale = Vector3.ONE

# Where his head is (for SKULLCRACKER III's second headshot).
func head_point() -> Vector3:
	return _skull_base() + Vector3.UP * 0.13 * _scale

func skull_target() -> bool:
	return not _dead and not is_gargoyle and is_visible_in_tree()

# SKULLCRACKER III: a headshot goes on into the head of the nearest other man
# within SKULL_CHAIN (the same blow, before his own multipliers; a headshot of
# its own, so he is stunned, but it chains no further). A crack of light runs
# from head to head. (Deferred to the end of the frame: a round can't strike two
# men inside one take_damage.)
func _skull_chain(amount: float, src: String) -> void:
	var from := head_point()
	var best: Node3D = null
	var bd := SKULL_CHAIN
	for n in get_tree().get_nodes_in_group("bots"):
		if n == self or not n.has_method("skull_target") or not bool(n.skull_target()):
			continue
		var d := from.distance_to(n.head_point())
		if d < bd:
			bd = d
			best = n
	if best == null:
		return
	var to: Vector3 = best.head_point()
	Main._chaining = true
	Main._src = src
	best.take_damage(amount * SKULL_HALF, to)
	Main._src = ""
	Main._chaining = false
	var scene := get_tree().current_scene
	Fx.impact(scene, to, (from - to).normalized(), Color(0.95, 0.9, 0.8), 0.7, false, false)
	var line := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.025, from.distance_to(to))
	var lm := StandardMaterial3D.new()
	Build.props(lm, {shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, albedo_color = Color(1.0, 0.92, 0.78, 0.9)})
	bm.material = lm
	Build.props(line, {mesh = bm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	scene.add_child(line)
	line.global_transform = Transform3D(Basis.looking_at(to - from, Vector3.UP if absf((to - from).normalized().y) < 0.95 else Vector3.RIGHT), (from + to) * 0.5)
	var tw := line.create_tween()
	tw.tween_property(lm, "albedo_color:a", 0.0, 0.22)
	tw.tween_callback(line.queue_free)

# What must land on him within a moment to stagger him.
func _stagger_at() -> float:
	if is_subop:
		return SUBOP_DROWNED_STAGGER if drowned else SUBOP_STAGGER
	if is_elite and is_brute:
		return EBRUTE_STAGGER
	return ELITE_STAGGER if is_elite else 45.0

# --------------------------------------------------------------- dying ------
# A man shot dead goes limp (ragdoll.gd, started by _go_limp): carried on by
# the blow and by how he was moving, he folds and drops onto whatever is under
# him - a floor, a stair, off a wall walk - thuds, settles, and is frozen where
# he lies. His weapon leaves his hands and falls on its own, and clatters.

func _death_begin() -> void:
	# the weapon falls on its own from where it was, out ahead of him or behind
	# as the blow takes him
	var back := _hit_dir.z > 0.3
	var lv := (global_transform.basis.inverse() * velocity) / _scale
	var slide := Vector3(lv.x, 0.0, lv.z) * 0.22
	var gc := _chain_chest()
	_d_gun = gc * _gun_xf
	var fwd := Vector3(0.0, 0.0, 1.0 if back else -1.0)
	_d_gun_v = Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 1.0), 0.0) + fwd * randf_range(0.3, 0.9) + slide * 2.0
	_d_gun_w = Vector3(randf_range(-5.0, 5.0), randf_range(-3.0, 3.0), randf_range(-6.0, 6.0))
	_d_gun_rest = false
	_d_thud = false

# He goes limp: his body is handed to the ragdoll (ragdoll.gd), thrown by the
# blow that killed him - the rounds that landed together (a shotgun's pellets
# are one blow), harder the more they did - and carried on by how he was
# moving. Shot in the chest he goes over backwards, in the head it snaps back
# and takes him with it, in the legs they go out from under him; a blast lifts
# him off his feet and throws him away from it.
func _book_limp() -> void:
	var now := Engine.get_physics_frames()
	if _limp_at < now:
		_limp_at = now
		_limp_used = 0
	if _limp_used >= LIMP_PER_TICK:
		_limp_at += 1
		_limp_used = 0
	_limp_used += 1
	_limp_wait = _limp_at - now
	if _limp_wait <= 0:
		_go_limp()

func _go_limp() -> void:
	_limp_wait = 0
	if _sk == null:
		return
	_ragdoll = Ragdoll.new(self, _sk, _scale, _arm_len)
	var travel := global_transform.basis * _hit_dir
	var rise := maxf(travel.y, 0.0)
	travel.y = 0.0
	travel = travel.normalized() if travel.length() > 0.01 else -global_transform.basis.z
	var big := _hit_dmg >= 90.0
	var k := clampf(1.4 + _hit_dmg / 25.0, 1.8, 4.6) * (1.3 if big else 1.0) / sqrt(maxf(_scale, 0.5))
	var up := 0.3 + (0.5 if big else 0.0) + (rise * k * 0.8 if _hit_blast else 0.0)
	var push := travel * k + Vector3.UP * up
	var v := velocity * 0.6
	v.y = maxf(v.y, 0.0)
	_ragdoll.start(v, push, 1 if _hit_blast else _hit_part)
	_d_chest = _sk.get_bone_global_pose(Soldier.CHEST)

# Dying under the ragdoll: the pose each tick until it freezes, the thud and
# the dust as he lands, the colour going out of him, the weapon falling on its own.
func _death_limp(delta: float) -> void:
	_death_t += delta
	if not _ragdoll.frozen:
		_d_chest = _ragdoll.step(delta)
		if _ragdoll.landed and not _d_thud:
			_d_thud = true
			var at: Vector3 = _ragdoll.pelvis_world()
			Sfx.play_3d(self, at, "en_fall", -2.0 + (4.0 if is_brute else 0.0), randf_range(0.9, 1.05) * (0.8 if is_brute else 1.0))
			_burst(at + Vector3(0.0, -0.1, 0.0), 6, Color(0.32, 0.29, 0.25), 1.0, 2.2, 0.4, 0.8, 0.5, 80.0)   # dust off the floor
		if _ragdoll.frozen:
			_settle_corpse()
	_tint(_base_col.lerp(_base_col.darkened(0.55), clampf(_death_t / 1.2, 0.0, 1.0)))
	_drop_weapon(delta, _d_chest)
	if _ragdoll.frozen and _d_gun_rest:
		set_physics_process(false)           # the corpse is final; stop processing

# The ragdoll has frozen: the corpse's own origin moves to where his pelvis
# lies (on the floor under it), so whatever looks for the body - THE HOST's
# spine, the infested rising from it - finds it there; the pose and the dropped
# gun are put back where they were.
func _settle_corpse() -> void:
	var pw: Vector3 = _ragdoll.pelvis_world()
	var to := Vector3(pw.x, global_position.y, pw.z)
	var q := PhysicsRayQueryParameters3D.create(pw + Vector3.UP * 0.3, pw + Vector3.DOWN * 3.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		to.y = (hit.position as Vector3).y
	var gun_w := _rig.global_transform * _d_gun
	global_position = to
	_d_gun = _rig.global_transform.affine_inverse() * gun_w
	_ragdoll.reapply()
	_ragdoll.lay_out()
	_d_chest = _sk.get_bone_global_pose(Soldier.CHEST)

func _chain_chest() -> Transform3D:
	var gp := Transform3D(Basis.from_euler(_pel_rot), _pel)
	var gs := gp * Transform3D(Basis.from_euler(_spine_rot), Soldier.OFFSET[Soldier.SPINE])
	return gs * Transform3D(Basis.from_euler(_chest_rot), Soldier.OFFSET[Soldier.CHEST])

func _death_step(delta: float) -> void:
	if is_gargoyle or _sk == null:
		_death_step_gargoyle(delta)
		return
	if _ragdoll == null:
		_limp_wait -= 1        # (booked for a later tick: _book_limp)
		if _limp_wait <= 0:
			_go_limp()
		return
	_death_limp(delta)

# The weapon on its own: thrown from his hands, tumbling, landing flat with a
# clatter (one short bounce).
func _drop_weapon(delta: float, gc: Transform3D) -> void:
	if is_warden or is_signalman:
		_d_gun_rest = true        # (he carries no gun: nothing falls but the shield; the handset stays at his ear)
	if not _d_gun_rest and _death_t > 0.05:
		_d_gun_v.y -= 9.8 / _scale * delta
		_d_gun.origin += _d_gun_v * delta
		if _d_gun_w.length() > 0.001:
			_d_gun.basis = (Basis(_d_gun_w.normalized(), _d_gun_w.length() * delta) * _d_gun.basis).orthonormalized()
		var floor_y := _drop_floor()
		if _d_gun.origin.y < floor_y + 0.03:
			_d_gun.origin.y = floor_y + 0.03
			if _d_gun_v.y < -1.6:
				_d_gun_v = Vector3(_d_gun_v.x * 0.4, -_d_gun_v.y * 0.25, _d_gun_v.z * 0.4)
				_d_gun_w *= 0.4
				Sfx.play_3d(self, global_transform * (_d_gun.origin * _scale), "en_clatter", -3.0, randf_range(0.9, 1.1) * (0.7 if is_brute else 1.0))
			else:
				_d_gun_rest = true
				# lie flat: keep its heading; a long gun rolls onto its side
				var fz := _d_gun.basis.z
				fz.y = 0.0
				if fz.length() < 0.01:
					fz = Vector3.BACK
				var flat := Basis.looking_at(-fz.normalized(), Vector3.UP)
				if _shouldered() or is_brute:
					flat = flat * Basis(Vector3.BACK, PI * 0.5 * (1.0 if randf() < 0.5 else -1.0))
				_d_gun.basis = flat
				_d_gun.origin.y = floor_y
				Sfx.play_3d(self, global_transform * (_d_gun.origin * _scale), "en_clatter", -5.0, randf_range(0.95, 1.12) * (0.7 if is_brute else 1.0))
	_bone(Soldier.GUN, gc.affine_inverse() * _d_gun)
	_bone(Soldier.MAG, Transform3D(Basis.IDENTITY, _mag_rest()))

# How high a dropped weapon's own origin sits once it lies on the floor (a
# chest-hung weapon's origin is the old chest pivot, well off the steel).
func _drop_floor() -> float:
	match _kind:
		"brute": return 0.09      # the Maul on its side, on the brake's rim
		"runner": return 0.15
		"warden": return 0.25
		"artillery": return 0.22
	return 0.024

func _engage(delta: float) -> void:
	var ppos := _player.global_position
	var dist := global_position.distance_to(ppos)
	if is_signalman and not infested:
		_last_known = ppos          # a signalman always knows where the fight is
		_signal_pulse(delta)
	# a rifleman's magazine: empty, or a lull with half of it gone, and he reloads
	var rifleman := _kind == "rifle" and not _rush
	if rifleman and _reload_t < 0.0 and _windup_t <= 0.0 and (_rounds <= 0 or (not _can_see and _rounds < _mag_size() / 2)):
		_reload_t = 0.0
		_reload_sfx = 0
	# an elite's burst (and a SubOperative's): the rounds after the first, on
	# their own clock. Lose sight of you, or be staggered, and the rest of it is
	# not fired.
	if is_brute and _burst_left > 0:
		# an elite brute's volley: the shells after the first, a barrel at a
		# time, each laid on you as it goes. Lose sight of you, or be staggered,
		# and the rest of it is not fired.
		_burst_t -= delta
		if _burst_t <= 0.0:
			if _can_see and _stagger_t <= 0.0 and not _maul:
				_burst_t = EBRUTE_VOLLEY_GAP
				_brute_fire(EBRUTE_VOLLEY - _burst_left)
				_burst_left -= 1
			else:
				_burst_left = 0
	elif (is_elite or is_subop) and _burst_left > 0:
		if _so_flip_t < 0.0:
			_burst_t -= delta                          # (a SubOperative fires the rest once he is over)
		if _burst_t <= 0.0:
			if _can_see and _stagger_t <= 0.0 and _reload_t < 0.0 and _rounds > 0:
				_burst_t = SUBOP_BURST_GAP if is_subop else ELITE_BURST_GAP
				_fire_round((SUBOP_BURST if is_subop else ELITE_BURST) - _burst_left)
				_burst_left -= 1
			else:
				_burst_left = 0
	if is_subop:
		_subop_engage(delta, ppos, dist)
		return
	if is_sentry:
		# battlement sniper: hold position, face the target, fire at extended range.
		# Long out of sight of you (put on a crypt's floor, or you have gone where
		# his post can't see), he goes to find you along the navmesh, and holds
		# wherever he has you again.
		_blind_t = 0.0 if _can_see else _blind_t + delta
		# (off it, as a marksman: a glimpse of you parked him another 20 s wherever
		# he was, on Breachsite's stair as often as not, and never on a flight)
		if _blind_t > (SNIPER_BLIND_ON if _sn_left else SENTRY_BLIND) or (_sn_left and _on_flight()):
			_sn_left = true
			_repath_t -= delta
			_path_age += delta
			if _repath_t <= 0.0:
				_repath_t = REPATH_TIME
				_resubmit(ppos)
			var go := _next_point() - global_position
			go.y = 0.0
			if go.length() > 0.1:
				go = _unjam(go.normalized(), delta)
				var acc := 1.0 - exp(-6.0 * delta)
				velocity.x = lerpf(velocity.x, go.x * MOVE_SPEED * 0.8, acc)
				velocity.z = lerpf(velocity.z, go.z * MOVE_SPEED * 0.8, acc)
				_road(go * MOVE_SPEED * 0.8, acc)
				rotation.y = lerp_angle(rotation.y, atan2(-go.x, -go.z), 1.0 - exp(-6.0 * delta))
				return
		velocity.x = 0.0
		velocity.z = 0.0
		var lk := (ppos if _can_see else _last_known) - global_position
		lk.y = 0.0
		if lk.length() > 0.1:
			rotation.y = lerp_angle(rotation.y, atan2(-lk.x, -lk.z), 1.0 - exp(-8.0 * delta))
		_fire_t -= delta
		if _can_see and dist < token_range() and _fire_t <= 0.0 and _reload_t < 0.0 and _stagger_t <= 0.0:
			_fire_t = (ELITE_FIRE_INTERVAL if is_elite else FIRE_INTERVAL) * _rof_mul()
			_shoot_at_player()
		return
	if is_sniper and not _rush:
		_sniper_engage(delta, ppos, dist)
		return
	if is_artillery and not _rush:
		_artillery_engage(delta, ppos, dist)
		return
	# chase the player when seen, otherwise advance on the last-known spot (a
	# warden with someone to screen goes to his post in front of them instead)
	var target := ppos if _can_see else _last_known
	var post := Vector3.INF
	if is_warden:
		_warden_step(delta, ppos, dist)
		if _shield_up:
			post = _warden_post(ppos, delta)
			if post != Vector3.INF:
				target = post
	_repath_t -= delta
	_path_age += delta
	if _repath_t <= 0.0:
		_repath_t = REPATH_TIME
		_resubmit(target)
	var spd := MOVE_SPEED
	var stop := STOP_DIST
	if is_brute:
		spd = BRUTE_MOVE_SPEED
		stop = BRUTE_STOP
		if _maul:
			spd *= MAUL_SPEED
			stop = MAUL_RANGE * _scale * 0.7
	elif _rush:
		spd = RUNNER_MOVE_SPEED
		stop = RUNNER_MELEE_RANGE * _scale
	elif is_warden:
		spd = WARDEN_MOVE_SPEED * (1.6 if not _shield_up else (0.5 if _throw_t >= 0.0 else 1.0))   # enraged once the shield breaks
		stop = WARDEN_STOP
	elif is_artillery:
		spd = ARTILLERY_MOVE_SPEED
		stop = ARTILLERY_STOP
	elif is_signalman:
		spd = SIGNALMAN_MOVE_SPEED
		stop = SIGNALMAN_STOP        # keeps well back from the player, out of the melee
	_jump_cd = maxf(0.0, _jump_cd - delta)
	_settle_t = maxf(0.0, _settle_t - delta)
	var tdist := global_position.distance_to(target)
	var basic := not (is_brute or _rush or is_warden or is_signalman or is_artillery)
	var stepping := _on_flight()             # (on a flight he never plants: he walks on to its landing first)
	if _step_off(delta):
		pass                       # (stranded up on something: he is on his way off it)
	elif basic and _can_see and dist < FIRE_RANGE * 1.05 and not stepping and _boxed_t >= 0.0:
		# basic riflemen in an open firefight jockey — strafing a preferred band
		# around the player instead of planting like turrets
		_combat_jockey(delta, ppos, dist, stop * _aggr)
	elif _rush and _lunge_t > 0.0 and (not is_on_floor() or _lunge_t > RUNNER_LUNGE_TIME - 0.12):
		_lunge_t -= delta          # mid-leap: the leap carries him, nothing steers
	else:
		_lunge_t = maxf(0.0, _lunge_t - delta)
		if _boxed_t < 0.0:
			_boxed_t = minf(0.0, _boxed_t + delta)
		var should_move := (dist > stop) if _can_see else (tdist > SEARCH_REACH)
		if stepping and not _agent.is_navigation_finished():
			should_move = true
		if post != Vector3.INF:
			should_move = tdist > 0.9            # on his post, he plants
		if is_warden and (_stun_t > 0.0 or _bash_t >= 0.0):
			should_move = false
		if should_move:
			var next := _next_point()
			var dir := next - global_position
			dir.y = 0.0
			var stranded := tdist > SEARCH_REACH + 3.0 and _path_age > 1.0 and _agent.is_navigation_finished()
			if dir.length() > 0.1 and not stranded:
				dir = dir.normalized()
				if _rush:
					dir = _runner_line(dir, dist, delta)
				elif not is_brute and not is_warden:
					# gentle drift off the straight line — a long, lazy curve rather than
					# a snake (brutes and wardens stay implacably straight: their menace)
					dir = (dir + Vector3(-dir.z, 0.0, dir.x) * sin(_breath_t * 0.8 + _jink_phase) * 0.18).normalized()
				dir = _unjam(dir, delta)
				var acc := 1.0 - exp(-(12.0 if _rush else 7.0) * delta)   # ease up to speed instead of snapping
				velocity.x = lerpf(velocity.x, dir.x * spd * _spd_var, acc)
				velocity.z = lerpf(velocity.z, dir.z * spd * _spd_var, acc)
				_road(dir * spd * _spd_var, acc)
				# runners vault genuinely tall obstacles, and from a few metres out
				# they leap at you, low and fast, blade up
				if _rush and is_on_floor() and _jump_cd <= 0.0:
					var climb := (next.y - global_position.y) > 0.9
					var lunge := _can_see and dist > 3.6 and dist < 7.0 and randf() < 0.05 and _shock_t <= 0.0
					if climb:
						velocity.y = RUNNER_JUMP_VEL
						_jump_cd = RUNNER_JUMP_CD
					elif lunge:
						var at := ppos - global_position
						at.y = 0.0
						at = at.normalized()
						velocity = at * RUNNER_LUNGE_SPEED + Vector3.UP * RUNNER_LUNGE_UP
						_lunge_t = RUNNER_LUNGE_TIME
						_jump_cd = RUNNER_JUMP_CD
						Sfx.play_3d(self, global_position + Vector3(0.0, 1.2 * _scale, 0.0), "swing", -3.0, randf_range(0.7, 0.8))
			elif stranded:
				# the road ran out short of it: he is on an island of the navmesh (up on
				# a tomb chest, a ledge the bake never joined to the floor). He steps
				# off it straight at the goal, if there is ground below to land on.
				var off := target - global_position
				off.y = 0.0
				if off.length() > 0.1 and _ground_ahead(off.normalized()):
					off = off.normalized()
					var acc := 1.0 - exp(-7.0 * delta)
					velocity.x = lerpf(velocity.x, off.x * spd * 0.7, acc)
					velocity.z = lerpf(velocity.z, off.z * spd * 0.7, acc)
				else:
					_decel(delta)
			else:
				_decel(delta)
		else:
			_decel(delta)
			if not _can_see:
				_has_target = false   # reached the lead and found nothing; hold and watch
	_face_fight(delta, ppos if _can_see else target)
	# basic rifleman's charge tell: a growing muzzle glow before the shot lands, so
	# breaking line of sight (or dashing behind cover) during the windup dodges it
	if _windup_t > 0.0:
		_windup_t -= delta
		_charge_glow(1.0 - clampf(_windup_t / FIRE_WINDUP, 0.0, 1.0))
		if _windup_t <= 0.0:
			if _can_see:
				_shoot_at_player()
			else:
				_flash.visible = false
				_flash.scale = Vector3.ONE   # lost the shot: the tell fizzles out
	if _maul_t > 0.0:
		_maul_tick(delta, dist)
	_fire_t -= delta
	if _fire_t <= 0.0 and _can_see:
		if _maul:
			if dist <= MAUL_RANGE * _scale and _maul_t <= 0.0:
				_fire_t = MAUL_CD * _rof_mul()
				_maul_swing()
		elif is_brute:
			if dist < BRUTE_FIRE_RANGE:
				_fire_t = (EBRUTE_FIRE_CD if is_elite else BRUTE_FIRE_CD) * randf_range(0.85, 1.2) * _rof_mul()
				_brute_fire()
				if is_elite:
					# the first of the volley: the rest follow on the burst's clock (_engage)
					_burst_left = EBRUTE_VOLLEY - 1
					_burst_t = EBRUTE_VOLLEY_GAP
		elif _rush:
			if dist <= RUNNER_MELEE_RANGE * _scale:
				_fire_t = RUNNER_MELEE_CD * _rof_mul()
				_runner_swing()
		elif is_warden:
			_warden_attack(dist)
		elif dist < token_range() and not is_signalman and _windup_t <= 0.0 and _reload_t < 0.0 and _stagger_t <= 0.0 and not (is_elite and _burst_left > 0):
			# begin the charge tell; the shot fires when the windup elapses
			_windup_t = FIRE_WINDUP
			if is_elite:
				# drilled: the same beat between bursts every time, and he stands through all three rounds
				_fire_t = (ELITE_FIRE_INTERVAL + FIRE_WINDUP) * randf_range(0.92, 1.12) * _rof_mul()
				_settle_t = FIRE_WINDUP + ELITE_BURST_GAP * float(ELITE_BURST - 1) + randf_range(0.15, 0.3)
			else:
				_fire_t = (FIRE_INTERVAL + FIRE_WINDUP) * randf_range(0.75, 1.3) * _rof_mul()
				_settle_t = FIRE_WINDUP + randf_range(0.12, 0.28)   # plant through the tell + a beat

# Facing is decoupled from aiming: the BODY turns toward its travel direction
# (clamped so the torso can still twist the gun onto the target), while the
# torso twist (_aim_twist, applied in _animate) holds the weapon on `at`.
func _face_fight(delta: float, at: Vector3) -> void:
	var look := at - global_position
	look.y = 0.0
	if look.length() > 0.1:
		var aim_yaw := atan2(-look.x, -look.z)
		var desired := aim_yaw
		var hv := Vector2(velocity.x, velocity.z)
		if _can_see and not is_warden and hv.length() > 1.2:
			var move_yaw := atan2(-velocity.x, -velocity.z)
			var off := wrapf(move_yaw - aim_yaw, -PI, PI)
			desired = aim_yaw + clampf(off, -MAX_TWIST, MAX_TWIST)
		if is_warden:
			# the guard swings round to you briskly, so strafing won't slip it, but
			# never faster than WARDEN_TURN (a third of that while it's knocked
			# wide): a sprinting flank close in gets round it
			var err := wrapf(desired - rotation.y, -PI, PI)
			var cap := WARDEN_TURN * (0.35 if _stun_t > 0.0 else 1.0)
			rotation.y += clampf(err * 8.0, -cap, cap) * delta
		else:
			rotation.y = lerp_angle(rotation.y, desired, 1.0 - exp(-(SUBOP_TURN if is_subop else 10.0) * delta))
		_aim_twist = clampf(wrapf(aim_yaw - rotation.y, -PI, PI), -MAX_TWIST, MAX_TWIST)

# ---- the SubOperative (is_subop: see SUBOP_*) ----
# Where he is going, how he gets there, when he leaps, what he fires.
func _subop_engage(delta: float, ppos: Vector3, dist: float) -> void:
	if NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) == 0:
		_decel(delta)                                  # (the navmesh not yet made: he waits for it, it is all he goes by)
		return
	_so_hop_cd = maxf(0.0, _so_hop_cd - delta)
	_so_cut_cd = maxf(0.0, _so_cut_cd - delta)
	_so_hunt_cd = maxf(0.0, _so_hunt_cd - delta)
	_jump_cd = maxf(0.0, _jump_cd - delta)
	_so_pick_t -= delta
	_repath_t -= delta
	_path_age += delta
	_so_crouch_t += delta
	if _so_flip_t >= 0.0:
		_so_flip_t += delta
		if _so_flip_t >= _so_flip_len:
			_so_flip_t = -1.0
	# off the ground with nothing under him (a hop that came off a rail and on
	# over the roof's edge): he turns in the air back to where he last stood
	if is_on_floor():
		_so_stood = global_position
	elif _so_stood.is_finite() and Engine.get_physics_frames() % 3 == 0:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.5, 0.0), global_position + Vector3(0.0, -5.0, 0.0))
		q.collision_mask = 1
		var ex: Array[RID] = [get_rid()]
		q.exclude = ex
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			var back := _so_stood - global_position
			back.y = 0.0
			if back.length() > 0.2:
				back = back.normalized() * 9.0
				velocity.x = back.x
				velocity.z = back.z
				_so_second = 0.0
	if _so_air:
		# a leap or a hop carries him; a second jump at the top of the first
		_so_air_t += delta
		if not is_on_floor():
			_so_vy = velocity.y
		if _so_second > 0.0 and velocity.y <= 0.6:
			velocity.y = _so_second
			_so_second = 0.0
			_so_kick()
			_so_flip_start(1.0)                        # (over in a somersault off it)
		if (is_on_floor() and _so_air_t > 0.12) or _so_air_t > 3.0:
			_so_land()
	elif _so_dash_t > 0.0:
		# a dash carries him, falling off, leaving afterimages; it ends short if the
		# floor ahead does, or a blow staggers him, and he skids into a crouch
		_so_dash_t -= delta
		var u := 1.0 - clampf(_so_dash_t / SUBOP_DASH_T, 0.0, 1.0)
		var v := SUBOP_DASH * (0.8 if drowned else 1.0) * (1.0 - 0.65 * u * u)
		if _stagger_t > 0.0 or not _so_floor_at(global_position + _so_dash_dir * 1.8, Vector3.ZERO, 1.0):
			_so_dash_t = 0.0
		velocity.x = _so_dash_dir.x * v
		velocity.z = _so_dash_dir.z * v
		_so_ghost_t -= delta
		if _so_ghost_t <= 0.0:
			_so_ghost_t = SUBOP_GHOST_EVERY
			_so_ghost()
		if _so_dash_t <= 0.0:
			velocity.x *= 0.3
			velocity.z *= 0.3
			_so_crouch_t = 0.0
			_so_crouch_d = SUBOP_CROUCH * 0.55
	elif _so_cut_t > 0.0:
		# into the thrust: the step in behind it carries him, slowing
		var d := 1.0 - exp(-4.0 * delta)
		velocity.x = lerpf(velocity.x, 0.0, d)
		velocity.z = lerpf(velocity.z, 0.0, d)
	else:
		# his place looked at again soon if you have come onto it, or gone on out
		# of his band of it
		var gd := Vector2(_so_goal.x - ppos.x, _so_goal.z - ppos.z).length() if _so_goal.is_finite() else INF
		if (dist < SUBOP_CLOSE and gd < SUBOP_CLOSE + 3.0) or gd > SUBOP_RANGE.y + 6.0:
			_so_pick_t = minf(_so_pick_t, 0.35)
		# come to find you, and has: here will do; come as near as the navmesh goes
		# (or you are on him) and still blind: he gives it up a while, and waits
		# where he would have stood
		if _so_hunt and _can_see and dist >= SUBOP_CLOSE * 0.8:
			_so_hunt = false
			_so_goal = global_position
		elif _so_hunt and not _can_see and (global_position.distance_to(_so_goal) < 3.0 or dist < SUBOP_CLOSE):
			_so_hunt = false
			_so_hunt_cd = randf_range(6.0, 9.0)
			_so_pick_t = 0.0
		# there, and blind of you: it is no place to fight from
		_blind_t = 0.0 if _can_see else _blind_t + delta
		var there := _so_goal.is_finite() and global_position.distance_to(_so_goal) < 2.5
		if _blind_t > 1.2 and there:
			_blind_t = 0.0
			_so_bad.append(_so_goal)
			if _so_bad.size() > 6:
				_so_bad.pop_front()
			_so_pick_t = 0.0
		# and never long in one place, however good: held a while, he moves on
		_so_held = _so_held + delta if there else 0.0
		if _so_held > SUBOP_HOLD.y or (_so_held > SUBOP_HOLD.x and randf() < delta / (SUBOP_HOLD.y - SUBOP_HOLD.x)):
			_so_held = 0.0
			_so_pick(ppos, true)
			_so_pick_t = randf_range(SUBOP_REPICK.x, SUBOP_REPICK.y)
		if _so_pick_t <= 0.0 or not _so_goal.is_finite():
			_so_pick_t = randf_range(SUBOP_REPICK.x, SUBOP_REPICK.y)
			_so_pick(ppos)
		var leapt := false
		if is_on_floor() and _jump_cd <= 0.0 and _stagger_t <= 0.0:
			if dist < SUBOP_CLOSE * 0.7:
				leapt = _so_leap_off(ppos)                 # you are on him: back off you, through the air
			elif _so_hop_cd <= 0.0 and _can_see and randf() < SUBOP_HOP_ODDS * delta and _aimed_at():
				leapt = _so_hop(ppos)                      # your sights are on him: aside
		if not leapt:
			_so_move(delta, ppos, dist)
	# come down on your head (you ran in under his leap): off you
	var over := global_position - ppos
	if not _so_air and is_on_floor() and over.y > 1.0 and over.y < 2.8 and Vector2(over.x, over.z).length() < 1.0:
		var off := Vector3(over.x, 0.0, over.z)
		off = off.normalized() if off.length() > 0.05 else Vector3(1.0, 0.0, 0.0)
		velocity.x = off.x * 7.0
		velocity.z = off.z * 7.0
	_so_cut_tick(delta, dist, ppos)
	if _so_flip_t < 0.0:
		_face_fight(delta, ppos)                       # (over in a somersault, he turns with it, not onto you)
	# the tell, then the burst (its later rounds: _engage); fired on the move,
	# in the air, never in the thrust or upside down
	if _windup_t > 0.0 and _so_flip_t < 0.0:
		_windup_t -= delta
		_charge_glow(1.0 - clampf(_windup_t / SUBOP_WINDUP, 0.0, 1.0))
		if _windup_t <= 0.0:
			if _can_see:
				_shoot_at_player()
			else:
				_flash.visible = false
				_flash.scale = Vector3.ONE
	_fire_t -= delta
	if _fire_t <= 0.0 and _can_see and dist < FIRE_RANGE and _windup_t <= 0.0 and _reload_t < 0.0 and _stagger_t <= 0.0 \
			and _burst_left <= 0 and _so_cut_t <= 0.0 and _so_flip_t < 0.0:
		_windup_t = SUBOP_WINDUP
		_fire_t = (SUBOP_FIRE_INTERVAL + SUBOP_WINDUP) * randf_range(0.88, 1.15) * _rof_mul()

# On foot: along the navmesh to his place (or a leap to it, if it is up or
# across from him and the air is clear), and there, side to side across your
# line, giving ground if you come on and pressing in if you fall back.
func _so_move(delta: float, ppos: Vector3, dist: float) -> void:
	var spd := (SUBOP_DROWNED_SPEED if drowned else SUBOP_SPEED) * _spd_var
	var acc := 1.0 - exp(-14.0 * delta)               # (quick off the mark and quick to stop: 10 until 2026-12-07)
	if not _so_goal.is_finite():
		_decel(delta)                                  # (no place yet: he stops where he is)
		return
	var to := _so_goal - global_position
	var flat := Vector2(to.x, to.z).length()
	if flat > 1.6 or absf(to.y) > 1.5:                 # (a place on the deck over his head is not reached)
		if is_on_floor() and _jump_cd <= 0.0 and _stagger_t <= 0.0 and (to.y > 1.3 or (flat > 5.0 and randf() < 0.9 * delta)):
			if _so_leap_to(_so_goal):
				return
		if _repath_t <= 0.0:
			_repath_t = REPATH_TIME
			_resubmit(_so_goal)
		var next := _next_point()
		var dir := next - global_position
		dir.y = 0.0
		if _path_age > 0.8 and _agent.is_navigation_finished() and global_position.distance_to(_so_goal) > 3.0:
			# his road ran out short of it (another island of the navmesh): he
			# remembers it and looks elsewhere (no leaping for it: _so_reach)
			_so_bad.append(_so_goal)
			if _so_bad.size() > 6:
				_so_bad.pop_front()
			_so_goal = Vector3.INF
			return
		if dir.length() > 0.1:
			dir = dir.normalized()
			velocity.x = lerpf(velocity.x, dir.x * spd, acc)
			velocity.z = lerpf(velocity.z, dir.z * spd, acc)
			if is_on_floor() and _jump_cd <= 0.0 and next.y - global_position.y > 0.9:
				velocity.y = SUBOP_JUMP                   # a riser too tall to walk: up it
				_jump_cd = 0.8
				_so_kick()
			# jammed (no headway in UNJAM_WAIT): not the line's sidestep (at his pace
			# its back-off took him 5 m off a roof), but over it along his road, and
			# if that gets him nowhere, somewhere else
			if _prog_at == Vector3.INF or global_position.distance_squared_to(_prog_at) > UNJAM_GAIN * UNJAM_GAIN:
				_prog_at = global_position
				_prog_t = 0.0
			else:
				_prog_t += delta
				if _prog_t > UNJAM_WAIT:
					_prog_t = 0.0
					if is_on_floor() and _jump_cd <= 0.0 and not _side_tried:
						velocity.y = SUBOP_JUMP
						_jump_cd = 0.8
						_side_tried = true
						_so_kick()
					else:
						_side_tried = false
						_so_bad.append(_so_goal)
						if _so_bad.size() > 6:
							_so_bad.pop_front()
						_so_pick_t = 0.0
		else:
			_decel(delta)
		return
	# there: never still for long, and never a jog from side to side (until
	# 2026-12-07, at half his pace): a burst across your line, now and then a
	# dash, then planted, aiming; giving ground if you come on and pressing in if
	# you fall back
	var tp := ppos - global_position
	tp.y = 0.0
	if tp.length() < 0.1:
		return
	tp = tp.normalized()
	var radial := 0.0
	if dist > SUBOP_RANGE.y:
		radial = 1.0
	elif dist < SUBOP_CLOSE + 3.0:
		radial = -1.0
	if _so_rush_t <= 0.0:
		_so_plant_t -= delta
		if _so_plant_t > 0.0:
			var b := 1.0 - exp(-12.0 * delta)          # planted: his feet stop him, a short skid
			velocity.x = lerpf(velocity.x, 0.0, b)
			velocity.z = lerpf(velocity.z, 0.0, b)
			return
		_so_plant_t = randf_range(SUBOP_PLANT.x, SUBOP_PLANT.y)
		if randf() < 0.7:
			_strafe_dir = -_strafe_dir
		var go := (Vector3(-tp.z, 0.0, tp.x) * _strafe_dir * 0.85 + tp * radial).normalized()
		if randf() < SUBOP_DASH_ODDS * 0.5 and _so_dash(go):
			return
		_so_rush_t = randf_range(SUBOP_RUSH.x, SUBOP_RUSH.y)
	_so_rush_t -= delta
	var side := Vector3(-tp.z, 0.0, tp.x) * _strafe_dir
	var wish := (side * 0.85 + tp * radial).normalized()
	if not _so_floor_at(global_position + wish * 1.8, Vector3.ZERO, 1.0):       # (no step toward a drop: _ground_ahead allows 2.2 m)
		_strafe_dir = -_strafe_dir
		wish = (-side * 0.85 + tp * radial).normalized()
		if not _so_floor_at(global_position + wish * 1.8, Vector3.ZERO, 1.0):
			wish = Vector3.ZERO
	velocity.x = lerpf(velocity.x, wish.x * spd, acc)
	velocity.z = lerpf(velocity.z, wish.z * spd, acc)
	if _so_rush_t <= 0.0:
		_so_crouch_t = 0.0                             # and he plants, sinking into it
		_so_crouch_d = SUBOP_CROUCH * 0.4

# Where to fight from: places on the navmesh about SUBOP_IDEAL off you, on his
# side of you and round to your flanks, some looked for a storey or two up (the
# nearest navmesh to a point over the ground is a balcony, a roof, a gantry).
# Each is scored: off his range, far from him, under you or without a sight of
# you, his road across you, lately out of reach, all count against it; being
# over you counts for it. The place he has is kept unless one is clearly better
# (`move_on`: he has held it long enough, and goes somewhere else).
func _so_pick(ppos: Vector3, move_on := false) -> void:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		_so_goal = global_position
		return
	var ideal := clampf(SUBOP_IDEAL * _aggr, SUBOP_RANGE.x + 2.0, SUBOP_RANGE.y - 3.0)
	var from := global_position - ppos
	var base := atan2(from.z, from.x) if Vector2(from.x, from.z).length() > 0.5 else randf() * TAU
	var best := Vector3.INF
	var best_s := INF
	var keep := INF
	var best_sees := false
	var scored: Array = []
	var cands: Array = []
	for i in 8:
		var a := base + randf_range(-1.9, 1.9)
		var r := ideal * randf_range(0.8, 1.2)
		cands.append(NavigationServer3D.map_get_closest_point(map, ppos + Vector3(cos(a) * r, [0.0, 4.5][i % 2], sin(a) * r)))
	# and some of the places the map lets its garrison stand, within his band of
	# you: its posts (battlements, lookouts, balconies) and its open floor, on
	# every storey (the ring's points mostly come down to the ground under them)
	var spots := _so_spots()
	var tries := 0
	var added := 0
	while added < 6 and tries < 40 and not spots.is_empty():
		tries += 1
		var p: Vector3 = spots[randi() % spots.size()]
		var pd := Vector2(p.x - ppos.x, p.z - ppos.z).length()
		if pd >= SUBOP_RANGE.x and pd <= SUBOP_RANGE.y:
			cands.append(NavigationServer3D.map_get_closest_point(map, p))
			added += 1
	if _so_goal.is_finite():
		cands.append(_so_goal)
	for c: Vector3 in cands:
		if c.y < Main.OOB_Y + 2.0:
			continue
		if move_on and _so_goal.is_finite() and c.distance_to(_so_goal) < 5.0:
			continue                                     # (moving on: somewhere else)
		var d := Vector2(c.x - ppos.x, c.z - ppos.z).length()
		var s := absf(d - ideal) + minf(global_position.distance_to(c), 40.0) * 0.2 - clampf(c.y - ppos.y, -3.0, 6.0) * 1.1
		s += maxf(SUBOP_RANGE.x - d, 0.0) * 3.0 + maxf(d - SUBOP_RANGE.y, 0.0) * 1.5   # (out of his band: the further, the worse)
		var cl := Geometry3D.get_closest_point_to_segment(ppos, global_position, c)
		if Vector2(cl.x - ppos.x, cl.z - ppos.z).length() < SUBOP_CLOSE:
			s += 14.0                                    # (his road there runs across you)
		for b: Vector3 in _so_bad:
			if b.distance_to(c) < 3.0:
				s += 20.0
		var sees := _sees_from(c, ppos)
		if not sees:
			s += 12.0
		if c == _so_goal:
			keep = s
		scored.append([s, c, sees])
	# the best of them that has floor all round it (the nearest navmesh to a
	# point off a roof is the roof's very edge: stood or landed there, half of
	# him over the drop, two slid off into the street)
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for i in mini(scored.size(), 5):
		var e: Array = scored[i]
		if e[1] == _so_goal or (_so_firm(e[1]) and _so_reach(e[1])):
			best_s = e[0]
			best = e[1]
			best_sees = e[2]
			break
	_so_hunt = false
	var far := best.is_finite() and Vector2(best.x - ppos.x, best.z - ppos.z).length() > SUBOP_RANGE.y + 4.0
	if best.is_finite() and (far or (not best_sees and _so_hunt_cd <= 0.0)):
		# nowhere in his band, or nowhere there he would see you from (you are
		# indoors, under cover): he comes to find you, and stops where he does
		best = NavigationServer3D.map_get_closest_point(map, ppos)
		keep = INF
		_so_hunt = true
	if move_on:
		keep = INF
	if best.is_finite() and (keep == INF or best_s < keep - 2.0):
		_so_goal = best

# Can he walk there? (The navmesh's road to it ends on it: the tops of the
# Rooftops' plant units are islands of it, and leaping for one he clipped it and
# was thrown off the roof.)
func _so_reach(c: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, c, true)
	return not path.is_empty() and path[path.size() - 1].distance_to(c) < 1.5

# Floor a metre out from `c` on every side, near its level (no drop beside it).
func _so_firm(c: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [get_rid()]
	for dv: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var p := c + dv
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 0.6, 0.0), p + Vector3(0.0, -1.0, 0.0))   # (from under a rail's top: that is no floor)
		q.collision_mask = 1
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.6:
			return false
	return true

# Every place this map lets its garrison stand (main's pools: the posts and the
# open floor), gathered once a map.
static var _so_spot_list: Array = []
static var _so_spot_of := 0

func _so_spots() -> Array:
	var game := get_tree().get_first_node_in_group("game")
	if game == null:
		return []
	if _so_spot_of != game.get_instance_id():
		_so_spot_of = game.get_instance_id()
		_so_spot_list = []
		var pools = game.get("_pools")
		if pools is Dictionary:
			for k in pools:
				if k != "gargoyle":
					_so_spot_list.append_array(pools[k])
	return _so_spot_list

# Could a man standing at `at` see you? (As his own eyes judge it: _has_los_to_player,
# your head or your middle, through anything but the garrison's shields; a man
# in the way doesn't count, he will have moved.)
func _sees_from(at: Vector3, ppos: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [get_rid()]
	for off: Vector3 in [Vector3(0.0, 1.6, 0.0), Vector3(0.0, 0.9, 0.0)]:
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 1.74 * _scale, 0.0), ppos + off)
		q.collision_mask = 0xFFFFFFFF & ~Shield.LAYER
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.collider == _player or (hit.collider as Node).is_in_group("bots") or (hit.collider as Node).is_in_group("bot_part"):
			return true
	return false

# Nothing solid on the line from a to b (the men don't count: he goes over them).
func _so_clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.collision_mask = 1
	var ex: Array[RID] = [get_rid()]
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit.collider as Node).is_in_group("bots")

# Floor to come down on at `at` and on past it the way he is going (`run`: he
# slides a little landing), no more than 4 m under where he stands, never the
# kill floor.
func _so_floor_at(at: Vector3, run := Vector3.ZERO, depth := 4.0) -> bool:
	var space := get_world_3d().direct_space_state
	var map := get_world_3d().navigation_map
	var ex: Array[RID] = [get_rid()]
	for p: Vector3 in [at, at + run]:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 2.5, 0.0), Vector3(p.x, global_position.y - depth, p.z))
		q.collision_mask = 1
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.6 or (hit.position as Vector3).y < Main.OOB_Y + 2.0:
			return false
		# and floor the garrison walks (a parapet's top or a rail's is flat too:
		# leapt onto one off a roof, he went over it into the street)
		var hp: Vector3 = hit.position
		var nav := NavigationServer3D.map_get_closest_point(map, hp)
		if Vector2(nav.x - hp.x, nav.z - hp.z).length() > 0.6 or absf(nav.y - hp.y) > 0.5:
			return false
	return true

# A leap to `goal`: a jump, and a second at the top of it if the place is higher
# than one jump takes him, across at whatever pace lands him on it. Only if it is
# within SUBOP_LEAP_REACH and SUBOP_LEAP_RISE and nothing stands in the arc.
func _so_leap_to(goal: Vector3) -> bool:
	if _shock_t > 0.0:
		return false
	var d := goal - global_position
	var span := Vector2(d.x, d.z).length()
	if span < 2.5 or span > SUBOP_LEAP_REACH or d.y > SUBOP_LEAP_RISE or d.y < -6.0:
		return false
	var h1 := SUBOP_JUMP * SUBOP_JUMP / (2.0 * GRAVITY)
	var top := maxf(maxf(d.y, 0.0) + 1.4, h1)
	var j2 := sqrt(2.0 * GRAVITY * (top - h1)) if top > h1 + 0.05 else 0.0
	var rise := (SUBOP_JUMP + j2) / GRAVITY
	var t := rise + sqrt(2.0 * (top - d.y) / GRAVITY)
	var across := span / t
	if across > SUBOP_LEAP_FAST:
		return false
	var chest := Vector3(0.0, 1.2 * _scale, 0.0)
	var k := rise / t
	var apex := global_position + Vector3(d.x * k, top, d.z * k) + chest
	if not _so_clear(global_position + chest, apex) or not _so_clear(apex, goal + chest + Vector3(0.0, 0.3, 0.0)):
		return false
	# never over a drop: floor the garrison walks all the way under him, so a
	# leap that clips something on the way comes down on floor (across the gap
	# between two roofs, two went into the street)
	for f: float in [0.3, 0.55, 0.8]:
		if not _so_floor_at(global_position + Vector3(d.x * f, 0.0, d.z * f), Vector3.ZERO, 1.0 + maxf(0.0, -d.y)):
			return false
	if not _so_firm(goal) or not _so_firm(global_position):
		return false                                   # (nor from beside one, nor to beside one)
	velocity = Vector3(d.x / span * across, SUBOP_JUMP, d.z / span * across)
	_so_second = j2
	_so_land_y = goal.y
	_so_launch(1.2)
	if j2 <= 0.0:
		_so_flip_start(SUBOP_FLIP_ODDS.x)              # (with a second jump, it is off that: _subop_engage)
	return true

# Back off you through the air: straight away, or as near it as there is floor
# to come down on.
func _so_leap_off(ppos: Vector3) -> bool:
	if _shock_t > 0.0:
		return false
	var away := global_position - ppos
	away.y = 0.0
	if away.length() < 0.1:
		away = global_transform.basis.z
	away = away.normalized()
	var t := 2.0 * SUBOP_BACK_UP / GRAVITY
	var chest := Vector3(0.0, 1.2 * _scale, 0.0)
	var knee := Vector3(0.0, 0.55 * _scale, 0.0)          # (a parapet or a rail under his chest trips him)
	for a: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var dir := away.rotated(Vector3.UP, a)
		var land := global_position + dir * SUBOP_BACK * t
		if _so_floor_at(land, dir * 2.0, 1.5) and _so_floor_at(global_position + dir * SUBOP_BACK * t * 0.5, Vector3.ZERO, 1.5) \
				and _so_clear(global_position + chest, land + chest + Vector3(0.0, 1.0, 0.0)) and _so_clear(global_position + knee, land + knee) and _so_firm(land):
			velocity = dir * SUBOP_BACK + Vector3.UP * SUBOP_BACK_UP
			_so_second = 0.0
			var on := global_position + dir * SUBOP_BACK * (t + 0.45)
			if randf() < 0.6 and _so_floor_at(on, dir * 2.0, 1.5) and _so_clear(land + chest, on + chest):
				_so_second = SUBOP_JUMP * 0.7          # (and on again from the top of it)
			_so_land_y = global_position.y
			_so_launch(0.35)
			if _so_second <= 0.0:
				_so_flip_start(SUBOP_FLIP_ODDS.y)      # (back over, as a rule: he leaps away from you facing you)
			return true
	_jump_cd = 0.4                                     # (boxed in: he looks again in a moment)
	return false

# Out of your sights: a hop to one side or the other, now and then a second
# jump on from the top of it.
func _so_hop(ppos: Vector3) -> bool:
	if _shock_t > 0.0:
		return false
	var tp := ppos - global_position
	tp.y = 0.0
	tp = tp.normalized()
	var side := Vector3(-tp.z, 0.0, tp.x) * (1.0 if randf() < 0.5 else -1.0)
	if randf() < SUBOP_DASH_ODDS and (_so_dash(side) or _so_dash(-side)):
		_so_hop_cd = randf_range(SUBOP_HOP_CD.x, SUBOP_HOP_CD.y) * (1.3 if drowned else 1.0)
		return true                                    # (or out of them along the floor, a blur)
	var t := 2.0 * SUBOP_HOP_UP / GRAVITY
	var chest := Vector3(0.0, 1.2 * _scale, 0.0)
	var knee := Vector3(0.0, 0.55 * _scale, 0.0)
	_so_hop_cd = randf_range(SUBOP_HOP_CD.x, SUBOP_HOP_CD.y) * (1.3 if drowned else 1.0)
	for s: Vector3 in [side, -side]:
		var land := global_position + s * SUBOP_HOP * t
		if _so_floor_at(land, s * 2.0, 1.5) and _so_floor_at(global_position + s * SUBOP_HOP * t * 0.5, Vector3.ZERO, 1.5) \
				and _so_clear(global_position + chest, land + chest) and _so_clear(global_position + knee, land + knee) and _so_firm(land):
			velocity = s * SUBOP_HOP + Vector3.UP * SUBOP_HOP_UP
			_so_second = 0.0
			if randf() < 0.4 and _so_floor_at(global_position + s * SUBOP_HOP * (t + 0.4), s * 2.0, 1.5):
				_so_second = SUBOP_JUMP * 0.7
			_so_land_y = global_position.y
			_so_launch(0.6)
			if _so_second <= 0.0:
				_so_flip_start(SUBOP_FLIP_ODDS.z)      # (a cartwheel through the air, going aside)
			return true
	return false

# Off the ground: the jump's sound, and no other till he is down (`cd` more).
func _so_launch(cd: float) -> void:
	_so_air = true
	_so_air_t = 0.0
	_so_vy = velocity.y
	_jump_cd = cd
	_so_flip_t = -1.0
	_so_dash_t = 0.0
	# the leg that leads: the one on the side he is going, or turn about
	var lf := global_transform.basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
	if absf(lf.x) > absf(lf.z) * 0.8:
		_so_lead = 0 if lf.x > 0.0 else 1
	else:
		_so_lead = 1 - _so_lead
	_so_kick()

func _so_kick() -> void:
	Sfx.play_3d(self, global_position + Vector3(0.0, 0.3, 0.0), "so_jump", -3.0, randf_range(0.92, 1.08) * (0.86 if drowned else 1.0))

func _so_land() -> void:
	_so_air = false
	_so_second = 0.0
	_so_flip_t = -1.0
	_so_crouch_t = 0.0                                 # the knees take it, deeper the harder he came down...
	_so_crouch_d = SUBOP_CROUCH * clampf(-_so_vy / 11.0, 0.55, 1.0)
	velocity.x *= 0.3                                  # ...and his feet stop him (carried on, he slid off the roof he leapt to)
	velocity.z *= 0.3
	_path_age = 9.0                                    # and a new road from where he came down (on the old one's next
	_repath_t = 0.0                                    # corner, a stair under a gallery's edge, he walked off the gallery)
	Sfx.play_3d(self, global_position + Vector3(0.0, 0.2, 0.0), "so_land", -3.0, randf_range(0.9, 1.05) * (0.86 if drowned else 1.0))

# Into a somersault, if he has the air for one (`odds`, a drowned one's 0.6 of
# them): about the level axis across his flight, so front over going forward,
# back over going backward and a cartwheel going aside; over within
# SUBOP_FLIP_T and done a beat before he lands, or not begun.
func _so_flip_start(odds: float) -> void:
	if randf() >= odds * (0.6 if drowned else 1.0):
		return
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	if hv.length() < 1.5:
		return
	var h := maxf(global_position.y - _so_land_y, 0.0)
	var vy := velocity.y
	var t_land := (vy + sqrt(maxf(vy * vy + 2.0 * GRAVITY * h, 0.0))) / GRAVITY
	var span := minf(SUBOP_FLIP_T, t_land - 0.1)
	if span < SUBOP_FLIP_MIN:
		return
	_so_flip_axis = Vector3.UP.cross(hv.normalized())
	_so_flip_len = span
	_so_flip_t = 0.0

func _so_flip_u() -> float:
	return clampf(_so_flip_t / maxf(_so_flip_len, 0.01), 0.0, 1.0)

# The somersault as posed this frame, in his rig's space: a whole turn about his
# middle, quick through the middle of it and easing at each end (as a body
# tucks and opens).
func _so_flip_xf() -> Transform3D:
	var ax := global_transform.basis.inverse() * _so_flip_axis
	if ax.length() < 0.5:
		return Transform3D.IDENTITY
	var u := _so_flip_u()
	var b := Basis(ax.normalized(), TAU * (u - sin(TAU * u) / TAU))
	var pivot := Vector3(0.0, 0.95, 0.0)
	return Transform3D(b, pivot - b * pivot)

# How tucked he is (knees to his chest), and how far his gun and eyes have left
# you for the turn.
func _so_tuck() -> float:
	if _so_flip_t < 0.0:
		return 0.0
	var u := _so_flip_u()
	return smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.72, 1.0, u))

func _so_flip_w() -> float:
	if _so_flip_t < 0.0:
		return 0.0
	var u := _so_flip_u()
	return smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.84, 1.0, u))

# How far his hips are sunk, landed or planted: down in a blink, up over
# SUBOP_LAND_T.
func _so_crouch() -> float:
	if _so_crouch_t >= SUBOP_LAND_T:
		return 0.0
	var u := _so_crouch_t / SUBOP_LAND_T
	return _so_crouch_d * smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.3, 1.0, u))

# A dash along the floor (2026-12-07): SUBOP_DASH falling off over SUBOP_DASH_T,
# low, leaving afterimages; only where there is floor the garrison walks all
# the way, firm at its end, and nothing in the way at his knee or chest.
func _so_dash(dir: Vector3) -> bool:
	dir.y = 0.0
	if dir.length() < 0.1 or not is_on_floor() or _stagger_t > 0.0 or _shock_t > 0.0:
		return false
	dir = dir.normalized()
	var reach := SUBOP_DASH * SUBOP_DASH_T * 0.8 * (0.8 if drowned else 1.0)
	var land := global_position + dir * reach
	var chest := Vector3(0.0, 1.2 * _scale, 0.0)
	var knee := Vector3(0.0, 0.55 * _scale, 0.0)
	if not _so_clear(global_position + chest, land + chest) or not _so_clear(global_position + knee, land + knee):
		return false
	for f: float in [0.35, 0.7]:
		if not _so_floor_at(global_position + dir * (reach * f), Vector3.ZERO, 1.0):
			return false
	if not _so_floor_at(land, dir * 1.5, 1.0) or not _so_firm(land):
		return false
	_so_dash_t = SUBOP_DASH_T
	_so_dash_dir = dir
	_so_ghost_t = 0.0
	_jump_cd = maxf(_jump_cd, 0.35)
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.0, 0.0), "so_dash", -2.0, randf_range(0.94, 1.06) * (0.86 if drowned else 1.0))
	return true

# An afterimage: his body as it is this moment, left behind in his visor's light
# and fading (a copy of his skeleton and its skin, posed as he is, every surface
# one cold glow).
func _so_ghost() -> void:
	if _sk == null or not _in_view():
		return
	var g := _sk.duplicate(0) as Skeleton3D
	get_tree().current_scene.add_child(g)
	g.global_transform = _sk.global_transform
	for i in _sk.get_bone_count():
		g.set_bone_pose_position(i, _sk.get_bone_pose_position(i))
		g.set_bone_pose_rotation(i, _sk.get_bone_pose_rotation(i))
	var col := SUBOP_DROWNED_VISOR if drowned else SUBOP_VISOR
	var m: StandardMaterial3D = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED,
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD,
		albedo_color = Color(col.r * 0.55, col.g * 0.6, col.b * 0.75, 0.3),
		no_depth_test = false,
	})
	for c in g.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).material_override = m
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := g.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, SUBOP_GHOST_LIFE).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(g.queue_free)

# Off the ground (2026-12-07: his legs ran on in the air, a bicycle kick): rising,
# a split leap, the leading knee driven up and the other leg stretched out behind
# along his flight; falling, both legs reaching down for the floor; in a
# somersault, tucked. Eased in from his stride, so the one flows into the other.
func _so_air_pose(delta: float, lv: Vector3) -> void:
	var hv := Vector3(lv.x, 0.0, lv.z)
	var f := hv.normalized() if hv.length() > 0.8 else Vector3(0.0, 0.0, -1.0)
	var up := smoothstep(-0.45, 0.35, clampf(velocity.y / SUBOP_JUMP, -1.0, 1.0))   # 1 rising, 0 coming down
	var tk := _so_tuck()
	var k := 1.0 - exp(-16.0 * delta)
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var lead := side == _so_lead
		var base := Vector3(0.11 * s, Soldier.ANKLE, 0.0)
		var rise_at := base + (f * 0.3 + Vector3(0.0, 0.42, 0.0) if lead else -f * 0.52 + Vector3(0.0, 0.3, 0.0))
		var fall_at := base + (f * 0.16 + Vector3(0.0, 0.3, 0.0) if lead else -f * 0.06 + Vector3(0.0, 0.4, 0.0))   # (knees bent, ready to take it)
		var at := fall_at.lerp(rise_at, up).lerp(Vector3(0.1 * s, 0.62, -0.1), tk)
		_feet[side] = (_feet[side] as Vector3).lerp(at, k)
		_toe[side] = lerpf(_toe[side], lerpf(lerpf(-0.35, -0.2 if lead else -1.05, up), -0.7, tk), k)
		_planted[side] = false
	_gait_w = lerpf(_gait_w, 0.0, k)
	_spr = lerpf(_spr, 0.0, 1.0 - exp(-4.0 * delta))
	_pel = _pel.lerp(Vector3(0.0, 0.95 - 0.05 * tk, 0.0), k)
	# the hips pitched into his flight, banked into a flight aside
	_pel_rot = _pel_rot.lerp(Vector3(0.16 * f.z * up, 0.0, -0.14 * f.x * up), k)

# In a dash: low and wide, skating, the foot toward it out ahead and the other
# trailing, the hips dropped and banked into it.
func _so_dash_pose(delta: float, lv: Vector3) -> void:
	var hv := Vector3(lv.x, 0.0, lv.z)
	var f := hv.normalized() if hv.length() > 0.5 else Vector3(0.0, 0.0, -1.0)
	var k := 1.0 - exp(-24.0 * delta)
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var lead := s * f.x > 0.0 if absf(f.x) > 0.3 else side == _so_lead
		var at := Vector3(0.17 * s, Soldier.ANKLE, 0.0) + f * (0.34 if lead else -0.32)
		_feet[side] = (_feet[side] as Vector3).lerp(at, k)
		_toe[side] = lerpf(_toe[side], 0.0 if lead else -0.45, k)
		_planted[side] = false
	_gait_w = lerpf(_gait_w, 0.0, k)
	_pel = _pel.lerp(Vector3(0.0, 0.66, 0.0), k)
	_pel_rot = _pel_rot.lerp(Vector3(0.18 * f.z, 0.0, -0.2 * f.x), k)

# The bayonet: within its reach and on his feet he drives it into you, a step
# in behind it, the blow landing SUBOP_CUT_LAND in; then he leaps clear.
func _so_cut_tick(delta: float, dist: float, ppos: Vector3) -> void:
	if _so_cut_t > 0.0:
		var was := _so_cut_t
		_so_cut_t = maxf(0.0, _so_cut_t - delta)
		if not _so_cut_hit and SUBOP_CUT_TIME - _so_cut_t >= SUBOP_CUT_LAND:
			_so_cut_hit = true
			if dist <= SUBOP_CUT_RANGE + 0.8 and _player != null and _player.has_method("take_damage"):
				_player.take_damage(SUBOP_CUT_DAMAGE, _player.global_position, self)
		if was > 0.0 and _so_cut_t <= 0.0:
			_jump_cd = 0.0                             # (and clear of you, next)
		return
	# (only when he can't leap clear of you this moment: the gun is what he wants)
	if _so_cut_cd > 0.0 or dist > SUBOP_CUT_RANGE or _so_air or _so_dash_t > 0.0 or _stagger_t > 0.0 or not is_on_floor() or _jump_cd <= 0.0:
		return
	_so_cut_t = SUBOP_CUT_TIME
	_so_cut_hit = false
	_so_cut_cd = SUBOP_CUT_CD
	_burst_left = 0
	if _windup_t > 0.0:
		_windup_t = 0.0
		_flash.visible = false
		_flash.scale = Vector3.ONE
	var at := ppos - global_position
	at.y = 0.0
	if at.length() > 0.1:
		at = at.normalized() * SUBOP_LUNGE
		velocity.x = at.x
		velocity.z = at.z
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.4 * _scale, 0.0), "swing", -1.0, randf_range(0.85, 0.95))

# How far into the thrust the gun is pushed (metres along its line: back first)
# and how far he is in behind it (for his lean: a little back as he draws it).
func _thrust_push() -> float:
	if _so_cut_t <= 0.0:
		return 0.0
	var u := 1.0 - _so_cut_t / SUBOP_CUT_TIME
	if u < 0.25:
		return -0.1 * smoothstep(0.0, 0.25, u)
	if u < 0.37:
		return lerpf(-0.1, 0.2, smoothstep(0.25, 0.37, u))
	return 0.2 * (1.0 - smoothstep(0.55, 1.0, u))

func _thrust_k() -> float:
	if _so_cut_t <= 0.0:
		return 0.0
	var u := 1.0 - _so_cut_t / SUBOP_CUT_TIME
	if u < 0.25:
		return -0.25 * smoothstep(0.0, 0.25, u)
	if u < 0.37:
		return lerpf(-0.25, 1.0, smoothstep(0.25, 0.37, u))
	return 1.0 - smoothstep(0.55, 1.0, u)

# A runner's way to you (2026-12-28, asked for: until then every one of them wove
# left and right the whole way in, seen or not, all to one rhythm). He runs at
# you. What turns him off it is what is happening: far out in the open he may
# take a way round, and think again now and then; and if your sights come onto
# him, or you have just hit him, he throws himself out of them, a hard cut or
# two of no set length, then runs again. Some do it at once, some hardly at all
# (_nerve). For the last few metres he only comes.
const RUNNER_COMMIT := 7.0       # m: nearer than this there is no more dodging (2 m either way, by his nerve)
func _runner_line(dir: Vector3, dist: float, delta: float) -> Vector3:
	var left := Vector3(dir.z, 0.0, -dir.x)
	_juke_t -= delta
	_line_t -= delta
	var near := RUNNER_COMMIT + lerpf(-2.0, 2.0, _nerve)
	if not _can_see or dist < near:
		_juke_n = 0
		_juke_to = 0.0
	elif _juke_t <= 0.0:
		if _juke_n > 0:
			# into the cut, or straight on into the next one
			_juke_n -= 1
			var way := -signf(_juke_to) if absf(_juke_to) > 0.01 and randf() < 0.75 else _dodge_side(left)
			_juke_to = way * randf_range(0.45, 1.15)
			_juke_t = randf_range(0.18, 0.5)
		elif _juke_to != 0.0:
			# out of it, and on for a while
			_juke_to = 0.0
			_juke_t = lerpf(2.4, 0.6, _nerve) * randf_range(0.5, 1.6)
		elif Time.get_ticks_msec() - _hit_ms < 300 or (_aimed_at() and randf() < delta * lerpf(0.5, 5.0, _nerve)):
			_juke_n = 2 if randf() < _nerve * 0.5 else 1
			_juke_t = 0.0
	if _line_t <= 0.0:
		_line_t = randf_range(1.6, 5.0)
		_line = 0.0 if randf() < 0.45 else randf_range(-0.6, 0.6)
	var round_you := _line * clampf((dist - 10.0) / 12.0, 0.0, 1.0) if _can_see and _juke_to == 0.0 else 0.0
	var want := _juke_to + round_you
	_juke = lerpf(_juke, want, 1.0 - exp(-(13.0 if _juke_to != 0.0 else 4.0) * delta))
	if absf(_juke) < 0.04:
		return dir
	var cut := (dir + left * _juke).normalized()
	if absf(_juke) > 0.15 and not _ground_ahead(cut):
		_juke_to = -_juke_to * 0.5      # never off a ledge
		_line = 0.0
		return dir
	return cut

# Which way gets him out from under your sights soonest: the side of them he is
# already on, but for one time in four.
func _dodge_side(left: Vector3) -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null or randf() < 0.25:
		return 1.0 if randf() < 0.5 else -1.0
	var to := global_position - cam.global_position
	var ray := -cam.global_transform.basis.z
	var off := to - ray * to.dot(ray)
	return 1.0 if off.dot(left) >= 0.0 else -1.0

# Are your sights on him? (Within SUBOP_AIMED of looking straight at him, or
# anywhere over him up close.)
func _aimed_at() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var to := global_position + Vector3(0.0, 1.1 * _scale, 0.0) - cam.global_position
	var d := to.length()
	if d > 70.0 or d < 0.5:
		return false
	return (-cam.global_transform.basis.z).dot(to / d) > cos(maxf(SUBOP_AIMED, 0.9 / d))

# DEAD MAN'S FUSE: a dying brute erupts, shredding any enemy caught in the
# blast (the player is spared — it's their perk).
# WILDFIRE: the fire jumps to everyone near, and a patch of burning ground is
# left where he fell.
func _wildfire(at: Vector3) -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if b != self and b is Node3D and is_instance_valid(b) and b.has_method("ignite") and not bool(b.get("_dead")):
			if global_position.distance_to((b as Node3D).global_position) < WILDFIRE_REACH:
				b.ignite(WILDFIRE_BURN)
	var fire := GroundFire.new()
	fire.life = FIRE_GROUND_TIME
	fire.radius = FIRE_GROUND_RADIUS
	get_tree().current_scene.add_child(fire)
	fire.global_position = at + Vector3(0.0, 0.05, 0.0)
	Sfx.play_3d(self, at, "wyn_whoosh", -2.0, 0.55)

# A patch of burning ground (WILDFIRE): flames and their light, and anyone of
# the garrison standing in it is kept alight. It never hurts the player.
class GroundFire extends Node3D:
	static var _puff: ImageTexture = null    # a soft WHITE round (Tex.blob is black: a shadow) for the ramp to colour
	var life := 6.0
	var radius := 2.4
	var _t := 0.0
	var _tick := 0.0
	var _light: OmniLight3D
	var _flames: CPUParticles3D

	func _ready() -> void:
		var mat := Build.mat({
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED,
			transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, blend_mode = BaseMaterial3D.BLEND_MODE_ADD,
			billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES,
			billboard_keep_scale = true,   # or scale_amount is ignored
			vertex_color_use_as_albedo = true,
		})
		if _puff == null:
			var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
			for py in 32:
				for px in 32:
					var r := Vector2(float(px) + 0.5 - 16.0, float(py) + 0.5 - 16.0).length() / 16.0
					var a := 1.0 - smoothstep(0.2, 1.0, r)
					img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a * a))
			img.generate_mipmaps()
			_puff = ImageTexture.create_from_image(img)
		mat.albedo_texture = _puff
		var quad := QuadMesh.new()
		quad.material = mat
		_flames = CPUParticles3D.new()
		Build.props(_flames, {
			mesh = quad, amount = 90, lifetime = 0.6, emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX,
			emission_box_extents = Vector3(radius * 0.65, 0.05, radius * 0.65), direction = Vector3.UP,
			spread = 12.0, gravity = Vector3(0.0, 1.6, 0.0), initial_velocity_min = 0.8,
			initial_velocity_max = 1.8, scale_amount_min = 0.2, scale_amount_max = 0.5,
		})
		var shrink := Curve.new()
		shrink.add_point(Vector2(0.0, 0.7))
		shrink.add_point(Vector2(0.3, 1.0))
		shrink.add_point(Vector2(1.0, 0.15))
		_flames.scale_amount_curve = shrink
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.0, 0.62, 0.18, 0.8))
		ramp.set_color(1, Color(0.45, 0.04, 0.0, 0.0))
		ramp.add_point(0.3, Color(1.0, 0.34, 0.05, 0.65))
		_flames.color_ramp = ramp
		add_child(_flames)
		_light = OmniLight3D.new()
		Build.props(_light, {
			light_color = Color(1.0, 0.5, 0.16), omni_range = radius * 2.6, position = Vector3(0.0, 0.7, 0.0),
		})
		add_child(_light)

	func _physics_process(delta: float) -> void:
		_t += delta
		life -= delta
		var fade := clampf(life / 1.0, 0.0, 1.0)
		_light.light_energy = (1.7 + 0.35 * sin(_t * 23.0) + 0.25 * sin(_t * 9.0)) * fade
		if life <= 1.0:
			_flames.emitting = false          # the last of it gutters out
		if life <= -0.8:
			queue_free()
			return
		_tick -= delta
		if _tick <= 0.0 and life > 0.0:
			_tick = 0.25
			for b in get_tree().get_nodes_in_group("bots"):
				if b is Node3D and is_instance_valid(b) and b.has_method("ignite") and not bool(b.get("_dead")):
					var d := (b as Node3D).global_position - global_position
					if Vector2(d.x, d.z).length() < radius and absf(d.y) < 2.0:
						b.ignite(1.5)

# DEAD MAN'S FUSE: the corpse goes up. `depth` is how far down a chain this
# blast is (0: a kill by anything else) and `k` scales it (a chained eruption is
# smaller); FUSE II makes every one 20% wider.
func _fuse_blast(depth := 0, k := 1.0) -> void:
	var pos := global_position + Vector3(0.0, 1.0 * _scale, 0.0)
	var reach := 9.0 * k * (1.2 if Main.tier("fuse") >= 2 else 1.0)
	Sfx.play_3d(self, pos, "explosion", 4.0 - 4.0 * (1.0 - k), 0.8 + 0.3 * (1.0 - k))
	var outer := Main._blast_depth
	var outer_at := Main._blast_at
	Main._blast_at = pos              # (the dead are thrown away from it)
	Main._blast_depth = depth          # whoever this kills was killed by a blast
	for b in get_tree().get_nodes_in_group("bots"):
		if b != self and b is Node3D and is_instance_valid(b) and b.has_method("take_damage") and not bool(b.get("_dead")):
			var d: float = pos.distance_to((b as Node3D).global_position)
			if d < reach:
				b.take_damage(lerpf(170.0, 40.0, d / reach) * k, (b as Node3D).global_position)
	Main._blast_depth = outer
	Main._blast_at = outer_at
	var pl := get_tree().get_first_node_in_group("player")
	if pl != null and pl.has_method("add_shake"):
		pl.add_shake(clampf(1.0 - pos.distance_to((pl as Node3D).global_position) / 40.0, 0.0, 1.0) * 0.22 * k)
	# the blast itself (spawned on the scene so it outlives this corpse)
	Fx.explosion(get_tree().current_scene, pos, 1.6 * reach / 9.0, Color(1.0, 0.45, 0.12), Vector3.ZERO, reach, 40.0 / 170.0)

# ---- THE HOST, turned on (2026-12-09, QUEEN OF CORPSES, asked for: "enemies
# fight the host when they are nearby and/or within their radius"). The
# garrison is what it feeds on, and they know it: a man with THE HOST (or what
# comes of it, hostqueen.gd: whatever is in group "host_boss") in sight within
# FOE_NEAR of him, or himself inside its reach for the dead (its ring_radius),
# turns his weapon on it and leaves you be. A rifleman stands and fires at it
# (backing off it inside FOE_BACK), a brute puts his Maul's shells flat into it,
# a runner goes in with the knife. Their rounds are aimed to hit it
# (projectile.gd targets "host_foe", its hitbox; Main._src "garrison") and do it
# half what they would do you (host.gd GARRISON_MULT). Signalmen, gunners,
# drones, SubOperatives and its own risen keep to you. He looks again every
# FOE_LOOK, and holds to it FOE_HOLD after he last had it.
const FOE_NEAR := 14.0
const FOE_LOOK := 0.5
const FOE_HOLD := 2.0
const FOE_BACK := 7.0
const FOE_SPREAD := 0.035
const FOE_KNIFE := 18.0
const FOE_SHELL := 30.0
# ---- THE INFECTED (2026-12-09, asked for: "infected fight normal enemies (and
# vice versa). normal enemies, when killed by infected, come back as infected
# themselves - infected, when killed, just die"). THE HOST's raised, and the
# infected a wave brings from wave 16 (main.gd THE INFECTED), are the
# garrison's foes as THE HOST is: a man with one in sight within FOE_NEAR turns
# on it, and one of them with a man nearer than you in sight within INF_NEAR
# goes for him (_pick_foe). Their blows on a man (INF_CUT a cut, INF_MAUL a
# brute's club) are Main._src "infected", and a man they kill gets up one of
# them INF_RISE later (_rise_infected), the body gone. The garrison's rounds and
# knives take INF_TAKEN times what they would off them (made to be hard for you,
# they have INFESTED_HP times a man's health, and the garrison barely marked them).
const INF_NEAR := 16.0
const INF_CUT := 24.0
const INF_MAUL := 60.0
const INF_RISE := 2.6
const INF_TAKEN := 3.0
var _maul_foe: Node3D = null
var _foe: Node3D = null
var _foe_t := 0.0
var _foe_hold := 0.0
var _foe_no: Node3D = null      # one he found no road to (a sentry on his wall): left alone for FOE_NO
var _foe_no_t := 0.0
const FOE_NO := 10.0

func _fight_host(delta: float) -> bool:
	if is_gargoyle or is_subop or ambient or rising > 0.0 or has_meta("host_taken") or (not infested and (is_signalman or is_artillery)):
		return false
	_foe_t -= delta
	_foe_hold = maxf(0.0, _foe_hold - delta)
	_foe_no_t -= delta
	if _foe_t <= 0.0:
		_foe_t = FOE_LOOK * randf_range(0.8, 1.25)
		var f := _pick_foe()
		if f != null:
			_foe = f
			_foe_hold = FOE_HOLD
		elif _foe_hold <= 0.0:
			_foe = null
	if not _foe_ok(_foe):
		_foe = null
		return false
	var aim := _foe_aim(_foe)
	var to := _foe.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var dir := to / maxf(dist, 0.01)
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-8.0 * delta))
	_aim_pos = aim
	_slow_aim = aim
	var want := Vector3.ZERO
	_fire_t -= delta
	var reach: float = float(_foe.call("melee_reach")) if _foe.has_method("melee_reach") else 2.0
	var quick := INFESTED_SPEED if infested else 1.0
	if _rush:
		# in with the knife (or the bare hand: one of the infected)
		if dist > RUNNER_MELEE_RANGE * _scale + reach:
			want = _foe_road(delta) * RUNNER_MOVE_SPEED * quick
		elif _fire_t <= 0.0 and _stagger_t <= 0.0:
			_fire_t = randf_range(0.7, 1.0)
			_swing_t = RUNNER_CUT_TIME if is_runner else RUNNER_SWING_TIME
			Sfx.play_3d(self, global_position + Vector3(0.0, 1.4 * _scale, 0.0), "swing", 0.0, randf_range(1.05, 1.2))
			_foe_hit(_foe, INF_CUT if infested else FOE_KNIFE)
	elif _maul:
		# an infected brute: in, and the Maul for a club (its blow lands as on you, _maul_tick)
		if _maul_t > 0.0:
			_maul_t -= delta
			if not _maul_hit and MAUL_TIME - _maul_t >= MAUL_LAND:
				_maul_hit = true
				_flv += Vector3(-2.8, randf_range(-0.4, 0.4), 0.0)
				_dipv += 1.0
				_fhv.x -= 1.3
				if _foe_ok(_maul_foe) and global_position.distance_to(_maul_foe.global_position) <= MAUL_RANGE * _scale * 1.2 + 0.6:
					_foe_hit(_maul_foe, INF_MAUL)
					Sfx.play_3d(self, _maul_foe.global_position, "flesh", 2.0, 0.7)
		elif dist > MAUL_RANGE * _scale:
			want = _foe_road(delta) * BRUTE_MOVE_SPEED * MAUL_SPEED
		elif _fire_t <= 0.0 and _stagger_t <= 0.0:
			_fire_t = MAUL_CD
			_maul_swing()
			_maul_foe = _foe
	else:
		if dist < FOE_BACK + reach and _ground_ahead(-dir):
			want = -dir * (BRUTE_MOVE_SPEED if is_brute else MOVE_SPEED) * 0.8
		if not is_brute and _reload_t < 0.0 and _rounds <= 0:
			_reload_t = 0.0
			_reload_sfx = 0
		if _fire_t <= 0.0 and _stagger_t <= 0.0 and (is_brute or (_reload_t < 0.0 and _rounds > 0)):
			if is_brute:
				_fire_t = BRUTE_FIRE_CD * _rof_mul()
			else:
				_fire_t = FIRE_INTERVAL * _rof_mul() * (0.6 if is_elite else 1.0) * randf_range(0.85, 1.2)
			_foe_round(aim)
	var acc := 1.0 - exp(-8.0 * delta)
	velocity.x = lerpf(velocity.x, want.x, acc)
	velocity.z = lerpf(velocity.z, want.z, acc)
	return true

# THE HOST, if it is near enough to turn on and he can see it; else the
# nearest of the infected he can see. One of the infected: the nearest of the
# garrison he can see, if nearer than you.
func _pick_foe() -> Node3D:
	if infested:
		return _pick_near(false)
	var h := get_tree().get_first_node_in_group("host_boss") as Node3D
	if h != null and h.has_method("aim_point"):
		var d := global_position.distance_to(h.global_position)
		var reach: float = float(h.call("ring_radius")) if h.has_method("ring_radius") else 0.0
		if d <= maxf(FOE_NEAR, reach):
			var space := get_world_3d().direct_space_state
			var q := PhysicsRayQueryParameters3D.create(_eyes.global_position, h.call("aim_point"))
			q.collide_with_areas = false
			q.exclude = [get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty() or (hit.collider is Node and ((hit.collider as Node).is_in_group("host_foe") or hit.collider == h)):
				return h
	return _pick_near(true)

func _pick_near(want_infected: bool) -> Node3D:
	var list := get_tree().get_nodes_in_group("infested" if want_infected else "bots")
	if list.is_empty():
		return null
	var bd := FOE_NEAR if want_infected else INF_NEAR
	if not want_infected and _player != null:
		bd = minf(bd, global_position.distance_to(_player.global_position))
	var best: Node3D = null
	for b in list:
		if b == self or not _foe_ok(b) or (b == _foe_no and _foe_no_t > 0.0):
			continue
		var d := global_position.distance_to((b as Node3D).global_position)
		if d < bd:
			bd = d
			best = b
	if best == null:
		return null
	var q := PhysicsRayQueryParameters3D.create(_eyes.global_position, _foe_aim(best))
	q.collide_with_areas = false
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return best if hit.is_empty() or hit.collider == best else null

# Whether `f` is still his to fight: THE HOST (never for its own), or one of
# the other side alive and on his feet (a man of the garrison for the infected:
# never a drone or a SubOperative).
func _foe_ok(f) -> bool:
	if f == null or not is_instance_valid(f) or not (f is Node3D):
		return false
	if (f as Node).is_in_group("host_boss"):
		return not infested
	if (f as Node).get_script() != get_script() or f.get("_dead") == true or f.get("ambient") == true or (f as Node).has_meta("host_taken"):
		return false
	if float(f.get("rising")) > 0.0:
		return false
	var fi: bool = f.get("infested") == true
	if fi == infested:
		return false
	return fi or not (f.get("is_gargoyle") == true or f.get("is_subop") == true)

func _foe_aim(f: Node3D) -> Vector3:
	if f.has_method("aim_point"):
		return f.call("aim_point")
	return f.global_position + Vector3(0.0, 1.3 * float(f.get("_scale")), 0.0)

# A blow on it: THE HOST takes who struck; a man, only the blow.
func _foe_hit(f: Node3D, amount: float) -> void:
	if not _foe_ok(f):
		return
	Main._src = "infected" if infested else "garrison"
	if f.has_method("aim_point"):
		f.call("take_damage", amount, _foe_aim(f), self)
	else:
		f.call("take_damage", amount, _foe_aim(f))
	Main._src = ""

# The way to it, along the navmesh.
func _foe_road(delta: float) -> Vector3:
	_repath_t -= delta
	if _repath_t <= 0.0:
		_repath_t = REPATH_TIME
		_resubmit(_foe.global_position)
		# no road that ends at him (up on a post, over a wall): drop him and
		# go back to what he was doing, or the infected stood in a heap under
		# the wall for good (2026-12-15)
		if _agent.get_final_position().distance_to(_foe.global_position) > 2.5:
			_foe_no = _foe
			_foe_no_t = FOE_NO
			_foe = null
			return Vector3.ZERO
	var go := _next_point() - global_position
	go.y = 0.0
	return _unjam(go.normalized(), delta) if go.length() > 0.1 else Vector3.ZERO

# Killed by one of the infected: up as one of them, the body gone.
func _rise_infected() -> void:
	get_tree().create_timer(INF_RISE, false).timeout.connect(func() -> void:
		if not is_instance_valid(self) or not visible or has_meta("host_taken"):
			return
		var main := get_tree().get_first_node_in_group("game")
		if main == null or not main.has_method("raise_infested"):
			return
		var at := global_position
		visible = false
		main.call("raise_infested", at + Vector3(0.0, 0.3, 0.0), self)
		Fx.impact(get_tree().current_scene, at + Vector3(0.0, 0.8, 0.0), Vector3.UP, INFESTED_EYE, 1.2)
		Sfx.play_3d(self, at, "host_squelch", 0.0, 0.8))

# One round at it (a brute's, a shell).
func _foe_round(aim: Vector3) -> void:
	_pose_now()
	var from := _muzzle.global_position
	var dir := (aim - from).normalized() + Vector3(randf_range(-FOE_SPREAD, FOE_SPREAD), randf_range(-FOE_SPREAD, FOE_SPREAD), randf_range(-FOE_SPREAD, FOE_SPREAD))
	var proj := Projectile.new()
	get_tree().current_scene.add_child(proj)
	if is_brute:
		proj.setup(from, dir.normalized(), self, FOE_SHELL, BRUTE_SHELL_SPEED, PackedStringArray(["host_foe", "infested"]), Color(1.0, 0.35, 0.18))
		proj.scale = Vector3.ONE * 2.2
		_gun_recoil = 0.5
		_brute_recoil()
		Sfx.play_3d(self, from, "explosion", -7.0, 0.95)
	else:
		proj.setup(from, dir.normalized(), self, Projectile.DAMAGE, Projectile.SPEED, PackedStringArray(["host_foe", "infested"]), ELITE_TRACER if is_elite else Color(1.0, 0.6, 0.25))
		_kickv += 6.0
		_flv.x += 0.4
		_gun_recoil = 0.22
		_rounds -= 1
		Sfx.play_3d(self, from, "en_rifle", -4.0, randf_range(0.93, 1.03))
	_fire_fx()

# One of the garrison THE HOST has already had, lying where he fell (main
# host_bodies, 2026-12-09: it wakes among them): dead, with no kill, no drop and
# no sound, and limp on the floor.
func lie_dead() -> void:
	_dead = true
	_hp = 0.0
	_shape.disabled = true
	if _hitbox != null:
		_hitbox.queue_free()
		_hitbox = null
	_flash.visible = false
	if _flash_light != null:
		_flash_light.visible = false
	if _aim_line != null and is_instance_valid(_aim_line):
		_aim_line.queue_free()
		_aim_line = null
	if _glint != null:
		_glint.visible = false
		_glint = null
	if _gleam != null:
		_gleam.visible = false
	_hit_dir = Vector3(randf_range(-0.4, 0.4), 0.0, 0.6 if randf() < 0.5 else -0.6)
	_death_t = 0.0
	_death_begin()
	_book_limp()

func _runner_swing() -> void:
	_swing_t = RUNNER_CUT_TIME if is_runner else RUNNER_SWING_TIME
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.4 * _scale, 0.0), "swing", 0.0, randf_range(1.05, 1.2))
	if _player != null and _player.has_method("take_damage"):
		_player.take_damage(RUNNER_MELEE_DAMAGE, _player.global_position, self)

func _maul_swing() -> void:
	_maul_t = MAUL_TIME
	_maul_hit = false
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.4 * _scale, 0.0), "wyn_whoosh", 1.0, randf_range(0.6, 0.7))

func _maul_tick(delta: float, dist: float) -> void:
	_maul_t -= delta
	if _maul_hit or MAUL_TIME - _maul_t < MAUL_LAND:
		return
	_maul_hit = true
	_flv += Vector3(-2.8, randf_range(-0.4, 0.4), 0.0)   # his weight in behind it
	_dipv += 1.0
	_fhv.x -= 1.3
	if dist <= MAUL_RANGE * _scale * 1.2 and _player != null and _player.has_method("take_damage"):
		_player.take_damage(MAUL_DAMAGE, _player.global_position, self)
		Sfx.play_3d(self, _player.global_position, "flesh", 2.0, 0.7)
		if _player.has_method("add_shake"):
			_player.add_shake(0.35)

# Where the blow is: 1 reared back at its height, -1 driven home, 0 at rest.
func _maul_k() -> float:
	var u := 1.0 - _maul_t / MAUL_TIME
	if u < 0.42:
		return smoothstep(0.0, 0.42, u)
	if u < 0.55:
		return lerpf(1.0, -1.0, smoothstep(0.42, 0.55, u))
	return -1.0 + smoothstep(0.6, 1.0, u)

# A shell out of the Maul (`i`: which of an elite brute's volley, out of which
# of its three barrels).
func _brute_fire(i := 0) -> void:
	if _player == null:
		return
	_pose_now()
	var from := _muzzle.global_position
	var speed := BRUTE_SHELL_SPEED
	var dmg := BRUTE_SHELL_DAMAGE
	if is_elite:
		from = _muzzle.global_transform * Vector3(float(EBRUTE_BARRELS[i % EBRUTE_VOLLEY]), 0.0, 0.0)
		speed = EBRUTE_SHELL_SPEED
		dmg = EBRUTE_SHELL_DAMAGE
	var aim := _shot_dir(from, speed, 0.012, 0.035)
	var shell := Projectile.new()
	get_tree().current_scene.add_child(shell)
	shell.setup(from, aim, self, dmg, speed,
		PackedStringArray(["player"]), Color(1.0, 0.35, 0.18))
	shell.scale = Vector3.ONE * 2.2
	_gun_recoil = 0.5      # the muzzle kicks up and the breech drives back into his hip (_brute_hold)
	_brute_recoil()
	Sfx.play_3d(self, from, "explosion", -5.0, 0.95)
	_fire_fx()

# A shell going out goes into him too: his hips shoved back, the torso rocked
# back about 6 deg, the knees giving, the head nodding back; all settled in
# about 0.7 s, long before the next.
func _brute_recoil() -> void:
	_kickv += 3.4
	_flv += Vector3(2.4, randf_range(-0.5, 0.5), randf_range(-0.3, 0.3))
	_dipv += 0.7
	_fhv.x += 1.4

# --- Gargoyle flight: orbit the player at a wandering standoff distance, jump to
# a fresh spot every so often (and sometimes reverse), and fire short bursts. ---
# Each volley is told: the ember gathers between its claws for GARGOYLE_GATHER
# first, started that long before the cooldown runs out so the volley lands
# when it always did.
func _fly_engage(delta: float) -> void:
	var ppos := _player.global_position
	var dist := global_position.distance_to(ppos)
	_repos_t -= delta
	if _repos_t <= 0.0:
		_repos_t = GARGOYLE_REPOS_CD * randf_range(0.75, 1.35)
		if randf() < 0.4:
			_orbit_dir = -_orbit_dir                                   # sometimes swap orbit direction
		_orbit_ang += _orbit_dir * randf_range(0.9, 2.1)              # sudden lateral relocation
		_orbit_r = GARGOYLE_PREF_DIST + randf_range(-1.0, 1.0) * GARGOYLE_DIST_BAND * 0.5
		_orbit_h = GARGOYLE_HOVER_Y + randf_range(-2.5, 3.5)
		if is_erilim:
			_repos_t *= 3.0
			_orbit_h = randf_range(ERILIM_HOVER.x, ERILIM_HOVER.y)
	_orbit_ang += _orbit_dir * delta * 0.5                           # constant slide so it's never static
	var desired := ppos + Vector3(cos(_orbit_ang), 0.0, sin(_orbit_ang)) * _orbit_r
	desired.y = ppos.y + _orbit_h + sin(_breath_t * 2.2) * 1.0
	var hop_to := ppos
	if is_minelayer:
		desired = _ml_desired(ppos, desired)      # THE MINELAYER: to its place, or waiting out of the way
		if _ml_goal != Vector3.INF:
			hop_to = _ml_goal
	if is_erilim:
		desired = _er_desired(ppos, delta)      # THE ERILIM: out at its standoff, high over you
		hop_to = desired
	# Under a roof (the catacombs' vaults, a crypt) it holds below it, and a
	# wall between it and where it wants to be is gone round along the
	# soldiers' navmesh: flown straight at its orbit point it pressed itself up
	# against the stone, and sat there, stuck, in some other room.
	# Its rays (the ceiling over its goal and over itself, a clear line to the
	# goal, the hop round a wall) are re-cast at 20 Hz, each drone on its own
	# beat: between them it flies at most 0.4 m, inside the ceiling margins, and
	# it steers smoothly toward the answer anyway.
	_g_path_t -= delta
	if _g_ceil_here == INF or (Engine.get_physics_frames() + _anim_phase) % 3 == 0:
		_g_ceil_goal = _ceil_over(desired)
		var capped := desired
		capped.y = minf(capped.y, _g_ceil_goal - 1.2)
		_g_hop_at = Vector3.INF
		_g_hold = false
		if not _fly_clear(global_position, capped):
			var off := _g_block_at - _g_mid()
			if is_erilim and global_position.y < ppos.y + ERILIM_TOP and _g_ceil_here - global_position.y > 6.0:
				# (THE ERILIM goes up over what is in its way, too big and too high
				# for the soldiers' roads round it; at ERILIM_TOP, as a drone does)
				_g_hop_at = Vector3(global_position.x, minf(global_position.y + 8.0, ppos.y + ERILIM_TOP), global_position.z)
			else:
				_g_hop_at = _fly_hop(hop_to)
			if _g_hop_at == Vector3.INF:
				_g_hop_at = off        # (no road round it either: it holds off the face of what is in the way, never pressed into it)
				_g_hold = true
		_g_ceil_here = _ceil_over(global_position + _g_mid())
	_g_dig_t -= delta
	if _g_dig_t <= 0.0:
		_g_dig_t = 1.0
		_unearth()
	desired.y = minf(desired.y, _g_ceil_goal - 1.2)
	if _g_hop_at != Vector3.INF:
		desired = _g_hop_at
		if _g_hold:
			# Held off a face, each look 1.5 m over where its line struck: up a
			# tall face (another drone, a man, a wall it has no road round) that
			# climbs with it, again and again. Never past GARGOYLE_TOP over you,
			# nor higher than it already is once over that.
			desired.y = minf(desired.y, maxf(ppos.y + GARGOYLE_TOP, minf(global_position.y, desired.y)))
	desired.y = minf(desired.y, _g_ceil_here - 1.0)
	if global_position.y > ppos.y + (ERILIM_TOP if is_erilim else GARGOYLE_TOP) and velocity.y > 0.0 and not (_g_hop_at != Vector3.INF and not _g_hold):
		velocity.y = 0.0              # (nothing it does up there is worth climbing for: anything flung up, a pod's lift, stops)
	var steer := (desired - global_position) * 2.2
	var top := MINELAYER_SPEED if is_minelayer else GARGOYLE_SPEED
	var want := steer.limit_length(top)
	if is_erilim:
		# heavy and slow to answer, its climb its own (backing off at its
		# pace from you sprinting at it, it still keeps its height over you)
		want = Vector3(steer.x, 0.0, steer.z).limit_length(ERILIM_SPEED) + Vector3(0.0, clampf(steer.y, -3.0, 4.5), 0.0)
	velocity = velocity.lerp(want, 1.0 - exp(-(1.8 if is_erilim else 5.0) * delta))
	_g_apart(delta)
	var look := ppos - global_position
	if is_minelayer and Vector2(velocity.x, velocity.z).length() > 2.0:
		look = velocity                         # (it faces its way; its optic still turns to you)
	if Vector2(look.x, look.z).length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-look.x, -look.z), 1.0 - exp(-(2.5 if is_erilim else 9.0) * delta))
	if is_minelayer:
		_ml_tick(delta)
		return
	if is_erilim:
		_er_tick(delta, dist)
		return
	# burst fire: the tell, a quick volley, then cool down before the next
	_fire_t -= delta
	if _burst_left > 0:
		_burst_t -= delta
		if _burst_t <= 0.0:
			_gargoyle_fire()
			_burst_left -= 1
			_burst_t = GARGOYLE_BURST_GAP
			if _burst_left == 0:
				_fire_t = GARGOYLE_FIRE_CD * randf_range(0.85, 1.2) * _rof_mul()
	elif _g_gather > 0.0:
		_g_gather += delta
		if not _can_see or dist >= GARGOYLE_FIRE_RANGE:
			_g_gather = 0.0                                            # lost you: the ember gutters
		elif _g_gather >= GARGOYLE_GATHER:
			_g_gather = 0.0
			_burst_left = GARGOYLE_BURST
			_burst_t = 0.0
	elif _fire_t <= GARGOYLE_GATHER and _can_see and dist < GARGOYLE_FIRE_RANGE:
		_g_gather = 0.001
		_g_alarm()

# The lock it sounds as it finds you (2026-12-31, asked for: "make it so that the
# drones arent constantly doing that mini alarm sound effect, its spammy": it
# went before every burst of every drone). Now once as one picks you up, again
# only if it has had no line to you for ALARM_LOST, and never two of them within
# ALARM_GAP of one another. Before each burst its ember still gathers.
const ALARM_LOST := 12000        # ms
const ALARM_GAP := 9000
static var _alarm_at := -100000
var _g_had := -100000            # when it last laid a burst on you

func _g_alarm() -> void:
	var now := Time.get_ticks_msec()
	var fresh := now - _g_had > ALARM_LOST
	_g_had = now
	if fresh and now - _alarm_at > ALARM_GAP:
		_alarm_at = now
		Sfx.play_3d(self, _muzzle.global_position, "drone_lock", -7.0, randf_range(0.95, 1.05))

# Drones keep off one another by steering (2026-12-22). Until then they collided,
# and two set down into one another were each shoved clear of where the other had
# been a tick before, both the same way (up, the airframe's thin side): they went
# up together at 45 m/s for as long as the garrison was held, and began the wave
# 200 m over it. Two at the very same place part along a line both work out alike,
# one each way.
const G_APART := 45.0
func _g_apart(delta: float) -> void:
	var push := Vector3.ZERO
	for o in get_tree().get_nodes_in_group("flyer"):
		if o == self or o._dead:
			continue
		var r: float = _g_girth + o._g_girth
		var d: Vector3 = global_position - o.global_position
		var l := d.length()
		if l >= r:
			continue
		if l < 0.2:
			d = Vector3.RIGHT.rotated(Vector3.UP, float((get_instance_id() + o.get_instance_id()) % 628) * 0.01) * (1.0 if get_instance_id() > o.get_instance_id() else -1.0)
		push += d.normalized() * (1.0 - l / r)
	velocity += push * G_APART * delta

# The ceiling over a point (anything solid up to 30 m over it), or 30 m up.
# Only what faces down counts: the ground seen from under it is no roof. (Cast
# from a drone skimming a slope, its foot a hair into the hill, the ground over
# that foot read as a ceiling and held it a metre under it: it dived into the
# hill and was shut in under it, Shoreline's ground colliding from both sides.)
func _ceil_over(p: Vector3) -> float:
	var q := _drone_q(false)
	q.hit_back_faces = false
	q.from = p
	q.to = p + Vector3.UP * 30.0
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return (h.position as Vector3).y if not h.is_empty() else p.y + 30.0

# Can it fly straight from a to b? (Its origin to a point for its origin, but
# tested where the airframe is: the origin hangs a metre under it, in the
# ground whenever it flies low.)
func _fly_clear(a: Vector3, b: Vector3) -> bool:
	var q := _drone_q(true)
	q.hit_back_faces = true
	q.from = a + _g_mid()
	q.to = b + _g_mid()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	_g_block_at = (hit.position as Vector3) + (hit.normal as Vector3) * 2.5 + Vector3.UP * 1.5
	return false

# Where the airframe is over the origin.
func _g_mid() -> Vector3:
	return Vector3(0.0, DRONE_CENTRE * _scale, 0.0)

# Under the ground? (Its airframe beneath a sheet of ground: a ray up meets it
# only from behind.) Then it is lifted out on top, however it got there.
func _unearth() -> void:
	var q := _drone_q(false)
	q.from = global_position + _g_mid()
	q.to = q.from + Vector3.UP * 60.0
	q.hit_back_faces = true
	var ss := get_world_3d().direct_space_state
	var any := ss.intersect_ray(q)
	if any.is_empty():
		return
	q.hit_back_faces = false
	var front := ss.intersect_ray(q)
	var y: float = (any.position as Vector3).y
	if front.is_empty() or (front.position as Vector3).y > y + 0.05:
		global_position.y = y + 0.6 - (DRONE_CENTRE - 0.5) * _scale   # (its airframe just clear of the top)
		velocity.y = maxf(velocity.y, 0.0)
		_g_ceil_here = INF

# The drone's one ray query, reused (the world only, past itself and, for a
# line of flight, past you too): building one per ray cost more than the ray.
func _drone_q(past_player: bool) -> PhysicsRayQueryParameters3D:
	if _g_q == null:
		_g_q = PhysicsRayQueryParameters3D.new()
		_g_q.collision_mask = 1
		var me: Array[RID] = [get_rid()]
		_g_ex_self = me
		var both: Array[RID] = [get_rid()]
		if _player is CollisionObject3D:
			both.append((_player as CollisionObject3D).get_rid())
		_g_ex_both = both
	_g_q.exclude = _g_ex_both if past_player else _g_ex_self
	return _g_q

# The next point along the navmesh toward you, flown 2 m over its floor (held
# under the ceiling there), or INF with no navmesh to ask.
func _fly_hop(goal: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return Vector3.INF
	if _g_path_t <= 0.0 or _g_path.is_empty():
		_g_path_t = 0.5
		_g_path = NavigationServer3D.map_get_path(map, _g_road_from(map), goal, true)
	for p in _g_path:
		if Vector2(p.x - global_position.x, p.z - global_position.z).length() > 1.6:
			var at := p + Vector3.UP * 2.0
			at.y = minf(at.y, _ceil_over(p + Vector3.UP * 0.3) - 0.9)
			if _fly_clear(global_position, at):
				return at
	return Vector3.INF

# Where its road starts: the navmesh on the floor under it. (It was the nearest
# point all round, and high in a room the top of that room's own roof, baked
# as navmesh under the warren's higher cap, was nearer than its floor: a road
# from there never left the roof, and the drone hung under the ceiling of the
# Catacombs' sepulchre for good, 2026-11-29.)
func _g_road_from(map: RID) -> Vector3:
	var q := _drone_q(false)
	q.hit_back_faces = false
	q.from = global_position + _g_mid()
	q.to = q.from + Vector3.DOWN * 40.0
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var at := global_position + Vector3.DOWN * 2.0
	if not h.is_empty():
		at = h.position as Vector3
	return NavigationServer3D.map_get_closest_point(map, at)

# The flight's animation. A drone leans its whole frame into where it's going
# (nose down to run, banked into turns and slips) and bobs on its thrust; the
# fans spin with how hard they're working and tilt to vector it; the talons
# fold up at speed and hang when it hovers; the head stays on you. Through the
# tell the barrels spin up and the optic flares; each round kicks the gun back.
func _animate_gargoyle(delta: float) -> void:
	_breath_t += delta
	var lv := global_transform.basis.inverse() * velocity
	var spd := lv.length()
	var fwd := clampf(-lv.z / GARGOYLE_SPEED, -1.0, 1.0)
	var side := clampf(lv.x / GARGOYLE_SPEED, -1.0, 1.0)
	var climb := clampf(lv.y / GARGOYLE_SPEED, -1.0, 1.0)
	var yawrate := wrapf(rotation.y - _prev_yaw, -PI, PI) / maxf(delta, 0.001)
	_prev_yaw = rotation.y
	var k := 1.0 - exp(-4.0 * delta)
	_g_flinch *= exp(-5.0 * delta)
	_g_amp = lerpf(_g_amp, clampf(0.7 + 0.3 * maxf(climb, 0.0) + 0.25 * absf(fwd) + 0.2 * absf(side) + 0.6 * _g_flinch, 0.4, 1.5), k)
	if not drowned:
		_g_phase = fmod(_g_phase + delta * 62.0 * _g_amp, TAU)
	var drift := _breath_t * (1.2 if is_erilim else (1.77 if is_minelayer else 2.65))
	_g_bob = (0.029 if is_minelayer else 0.043) * sin(drift) + 0.008 * sin(_breath_t * 6.7)
	var pitch := -0.34 * fwd + 0.08 * climb
	var roll := clampf(-0.5 * side + 0.09 * yawrate, -0.6, 0.6)
	var sway := 0.026 * (1.0 - _g_trail) * (1.0 - _g_cast)
	_g_body = _g_body.lerp(Vector3(pitch + sway * cos(drift), 0.0, roll + sway * sin(drift * 0.7)),
		1.0 - exp(-(2.0 if is_erilim else (3.6 if is_minelayer else 5.4)) * delta))
	_g_trail = lerpf(_g_trail, clampf(spd / (GARGOYLE_SPEED * 0.55), 0.0, 1.0), k)
	var casting := _g_gather > 0.0 or _burst_left > 0
	_g_cast = lerpf(_g_cast, 1.0 if casting else 0.0, 1.0 - exp(-(9.0 if casting else 3.0) * delta))
	_g_tail = fmod(_g_tail + delta * (1.5 + 40.0 * _g_cast), TAU)
	_gun_recoil = lerpf(_gun_recoil, 0.0, 1.0 - exp(-12.0 * delta))
	# the head on you, within the gimbal's travel
	var want := Vector2(-0.15, 0.0)
	if _aim_init:
		var lp := _gn_body.global_transform.affine_inverse() * _aim_pos
		want = Vector2(clampf(atan2(lp.y, maxf(Vector2(lp.x, lp.z).length(), 0.001)), -1.1, 0.5), clampf(atan2(-lp.x, -lp.z), -1.2, 1.2))
	_g_look = _g_look.lerp(want, 1.0 - exp(-10.0 * delta))
	# a hit's knock, springing back (stepped finely: a distant one animates rarely)
	var dt := delta
	while dt > 0.0:
		var h := minf(dt, 1.0 / 90.0)
		_g_hitv += (-_g_hit * 110.0 - _g_hitv * 12.0) * h
		_g_hit += _g_hitv * h
		dt -= h
	var g := clampf(_g_gather / GARGOYLE_GATHER, 0.0, 1.0) if _g_gather > 0.0 else (1.0 if _burst_left > 0 else 0.6)
	var sz := (0.15 + 0.85 * g) * _g_cast + _gun_recoil * 0.5
	if drowned:
		_g_bob *= 2.2                    # (carried, not flying)
		_drowned_look()
		_garg_apply()
		return
	_g_orb.visible = sz > 0.05
	if _g_orb.visible:
		_g_orb.scale = Vector3.ONE * sz * randf_range(0.88, 1.12)
	# the iris and its halo only when the glow has visibly changed (it decays
	# forever toward zero, so unguarded they were rewritten every tick)
	var cast_q := snappedf(_g_cast, 0.004)
	if cast_q != _g_cast_shown:
		_g_cast_shown = cast_q
		_g_ember.albedo_color = _g_eye.lerp(Color(1.0, 0.72, 0.6), 0.6 * cast_q)
		_g_halo.scale = Vector3.ONE * (1.0 + 0.9 * cast_q)
	var strobe_on := fmod(_breath_t + _g_phase * 0.01, 1.1) < 0.09
	if _gn_strobe.visible != strobe_on:
		_gn_strobe.visible = strobe_on
	if _g_rotor != null:
		_g_rotor.pitch_scale = (0.74 if is_minelayer else 0.85) + 0.3 * _g_amp + 0.013 * cos(drift)
	if is_erilim:
		_er_look()
	_garg_apply()

# A round into its armour: the airframe knocked back and twisted away from the
# side it struck, the fans racing to recover, and a little shove off its line.
func _garg_react(amount: float, point: Vector3) -> void:
	var from := _player.global_position + Vector3(0.0, 1.4, 0.0) if _player != null else global_position - global_transform.basis.z * 5.0
	var dw := (point - from).normalized() if point != Vector3.ZERO else global_transform.basis.z
	var d := global_transform.basis.inverse() * dw
	var lp := _rig.global_transform.affine_inverse() * point if point != Vector3.ZERO else Vector3(0.0, DRONE_CENTRE, 0.0)
	var k := clampf(amount / 30.0, 0.3, 1.6)
	var side := clampf(lp.x / 0.3, -1.0, 1.0)
	_g_hitv += Vector3(d.z * 3.2, -side * 2.4, -d.x * 2.0 - side * 1.6) * k * _g_mass
	_g_flinch = minf(_g_flinch + 0.6 * k * _g_mass, 1.0)
	velocity += dw * 1.2 * k * _g_mass

# The pose numbers onto the pivots: the airframe, the head and its gun, each
# fan's tilt and spin (pairs turning opposite ways), the talons, the tail.
func _garg_apply() -> void:
	var b := _g_body + _g_hit
	# the airframe and the gun each in one write (one walk of what hangs under
	# them, not two); both have unit scale, and from_euler is the nodes' own YXZ
	_gn_body.transform = Transform3D(Basis.from_euler(b), Vector3(0.0, DRONE_CENTRE + _g_bob, 0.0))
	_head.rotation = Vector3(_g_look.x, _g_look.y, -b.z * 0.5)
	_gn_gun.transform = Transform3D(Basis(Vector3.RIGHT, _gun_recoil * 0.12), _g_gun_at + Vector3(0.0, 0.0, _gun_recoil * 0.05))
	_gn_barrels.rotation.z = _g_tail
	for i in _gn_ducts.size():
		var s := 1.0 if i % 2 == 0 else -1.0
		(_gn_ducts[i] as Node3D).rotation = Vector3(-b.x * 0.55 + 0.05 * sin(_breath_t * 3.1 + float(i)), 0.0, -b.z * 0.45 + s * 0.06)
		(_gn_rotors[i] as Node3D).rotation.y = _g_phase * (1.0 if i == 0 or i == 3 else -1.0) + float(i)
	var tuck := _g_trail * (1.0 - 0.6 * _g_cast)
	for i in _gn_legs.size():
		(_gn_legs[i] as Node3D).rotation = Vector3(lerpf(0.15, -1.25, tuck) + 0.3 * _g_cast + 0.04 * sin(_breath_t * 2.0 + float(i)), 0.0, 0.0)
	_gn_tail.rotation = Vector3(0.0, -b.z * 0.25 + 0.04 * sin(_breath_t * 1.7), 0.0)

# THE MINELAYER at work (from _fly_engage, after it has steered): picks a place,
# goes, lets a mine go over it, waits, again. Never more than Main.MINE_CAP
# down on a map.
func _ml_tick(delta: float) -> void:
	_ml_t -= delta
	if _ml_goal == Vector3.INF:
		if _ml_t <= 0.0:
			if get_tree().get_nodes_in_group("mine").size() >= Main.MINE_CAP:
				_ml_t = 2.0
				return
			_ml_goal = _ml_pick()
			_ml_age = 0.0
			if _ml_goal == Vector3.INF:
				_ml_t = 1.0
		return
	_ml_age += delta
	var flat := Vector2(_ml_goal.x - global_position.x, _ml_goal.z - global_position.z).length()
	if flat < MINELAYER_DROP_R and global_position.y < _ml_goal.y + MINELAYER_DROP_H + 2.0:
		var m := Node3D.new()
		m.set_script(load("res://scripts/mine.gd"))
		get_tree().current_scene.add_child(m)
		m.call("drop", global_position + _g_mid() + Vector3.DOWN * 0.45 * _scale, velocity)
		Sfx.play_3d(self, global_position + _g_mid(), "mine_tick", -4.0, 0.55)   # (the rack's latch)
		_ml_goal = Vector3.INF
		_ml_t = randf_range(MINE_EVERY.x, MINE_EVERY.y)
	elif _ml_age > MINELAYER_GIVE_UP:
		_ml_goal = Vector3.INF
		_ml_t = 0.5

# Where it flies: MINELAYER_DROP_H over its place, or with none, out at
# MINELAYER_LOITER from you on its orbit's bearing (`orbit`: the hunter's point).
func _ml_desired(ppos: Vector3, orbit: Vector3) -> Vector3:
	if _ml_goal != Vector3.INF:
		return _ml_headroom(_ml_goal, _ml_goal + Vector3.UP * MINELAYER_DROP_H)
	var o := orbit - ppos
	o.y = 0.0
	if o.length() < 0.1:
		o = Vector3.FORWARD
	var at := ppos + o.normalized() * MINELAYER_LOITER.x
	return _ml_headroom(at, at + Vector3.UP * MINELAYER_LOITER.y)

# Held under whatever roofs the place (2026-12-09: loitering 10 m up, in the
# Penthouse they flew into its ceiling and over it, and hung there): a ray up
# from the floor, cast again only when the place has moved.
var _ml_cap_at := Vector3.INF
var _ml_cap := INF
func _ml_headroom(foot: Vector3, want: Vector3) -> Vector3:
	if _ml_cap_at == Vector3.INF or Vector2(foot.x - _ml_cap_at.x, foot.z - _ml_cap_at.z).length() > 1.5 or absf(foot.y - _ml_cap_at.y) > 1.0:
		_ml_cap_at = foot
		var q := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.6, want + Vector3.UP * 2.0)
		q.collision_mask = 1
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		_ml_cap = INF if hit.is_empty() else float((hit.position as Vector3).y) - 2.0
	if want.y > _ml_cap:
		want.y = maxf(_ml_cap, foot.y + 0.8)
	return want

# A place on your way, on the navmesh, MINE_FROM_YOU off you and MINE_APART
# from any other mine: one you have walked (you come back through a map's ways:
# Main._trail), or ahead of you along the way you are going.
func _ml_pick() -> Vector3:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0 or _player == null:
		return Vector3.INF
	var ppos := _player.global_position
	var cands: Array = []
	for p: Vector3 in Main._trail:
		var d := p.distance_to(ppos)
		if d >= MINE_FROM_YOU.x and d <= MINE_FROM_YOU.y:
			cands.append(p)
	var v := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	if v.length() > 2.0:
		for d in [9.0, 12.0, 15.0, 19.0]:
			for _k in 3:                       # (as likely as the whole trail, near enough)
				cands.append(ppos + v.normalized() * d)
	if cands.is_empty():
		for i in 6:
			var a := randf() * TAU
			cands.append(ppos + Vector3(cos(a), 0.0, sin(a)) * randf_range(9.0, 16.0))
	cands.shuffle()
	var mines := get_tree().get_nodes_in_group("mine")
	for c: Vector3 in cands.slice(0, 10):
		var on := NavigationServer3D.map_get_closest_point(map, c)
		if on.distance_to(c) > 3.0 or on.distance_to(ppos) < MINE_FROM_YOU.x or absf(on.y - ppos.y) > 12.0:
			continue
		var free := true
		for m in mines:
			if (m as Node3D).global_position.distance_to(on) < MINE_APART:
				free = false
				break
		if free:
			return on
	return Vector3.INF

# ---- THE ERILIM (ERILIM_*, erilim.gd, missile.gd) ----

# Where it means to be: out along the line from you to it, as far as it is
# but never nearer than ERILIM_DIST.x nor further than .y (closed on, it backs
# off at its pace; left far off, it comes in), _orbit_h over you, drifting
# slowly round you; out of your sight it goes round faster and climbs,
# looking for a line on you. Kept inside the map's bounds where it has them.
func _er_desired(ppos: Vector3, delta: float) -> Vector3:
	_blind_t = 0.0 if _can_see else _blind_t + delta
	var off := global_position - ppos
	off.y = 0.0
	if off.length() < 0.5:
		off = Vector3(cos(_orbit_ang), 0.0, sin(_orbit_ang))
	var ang := atan2(off.z, off.x) + _orbit_dir * (0.02 if _blind_t < 1.0 else 0.25)
	var r := clampf(off.length(), ERILIM_DIST.x, ERILIM_DIST.y)
	var desired := ppos + Vector3(cos(ang), 0.0, sin(ang)) * r
	desired.y = ppos.y + _orbit_h + clampf((_blind_t - 1.0) * 3.0, 0.0, 14.0) + sin(_breath_t * 0.9) * 0.8
	if _er_main == null:
		_er_main = get_tree().get_first_node_in_group("game")
	if _er_main != null:
		var rect: Variant = _er_main.get("_play_rect")
		if rect is Rect2 and (rect as Rect2).has_area():
			var b := (rect as Rect2).grow(-6.0)
			desired.x = clampf(desired.x, b.position.x, b.end.x)
			desired.z = clampf(desired.z, b.position.y, b.end.y)
	return desired

# Its weapons, each tick of its flight: a salvo going out, a tube at a time;
# else the lock, building while you are off the ground in its sight and in
# its reach (and its bays loaded), draining twice as fast once you are down
# (told to you while it builds: player.gd missile_warn); else, at you on the
# ground, its light gun now and then.
func _er_tick(delta: float, dist: float) -> void:
	if _er_reload > 0.0:
		_er_reload -= delta
		if _er_reload <= 0.0:
			for n: Node3D in _er_noses:
				n.visible = true           # the bays loaded again
	if _er_salvo > 0:
		_er_salvo_t -= delta
		if _er_salvo_t <= 0.0:
			_er_launch()
			_er_salvo -= 1
			_er_salvo_t = ERILIM_SALVO_GAP
			if _er_salvo == 0:
				_er_reload = ERILIM_RELOAD * _rof_mul()
		return
	var air: Variant = _player.get("_air_t")
	var aloft := air is float and float(air) > ERILIM_AIR
	if aloft and _can_see and dist < ERILIM_RANGE and _er_reload <= 0.0 and _shock_t <= 0.0:
		_er_lock += delta / ERILIM_LOCK * (BUFF_LOCK if _buff_t > 0.0 else 1.0)
		if _er_lock >= 1.0:
			_er_lock = 0.0
			_er_salvo = ERILIM_SALVO
			_er_salvo_t = 0.0
			return
	else:
		_er_lock = maxf(_er_lock - delta * 2.0 / ERILIM_LOCK, 0.0)
	if _er_lock > 0.0 and _player.has_method("missile_warn"):
		_player.missile_warn(_er_lock)
	_er_gun_t -= delta
	if _er_gun_t <= 0.0 and _er_lock <= 0.0 and _can_see and dist < ERILIM_GUN_RANGE:
		_er_gun_t = randf_range(ERILIM_GUN_CD.x, ERILIM_GUN_CD.y) * _rof_mul()
		_er_gun()

# A round off the light rotary under its sensor ball: all it has for a man
# on his feet.
func _er_gun() -> void:
	_pose_now()
	var from := _muzzle.global_position
	var aim := _shot_dir(from, ERILIM_GUN_SPEED, 0.03, 0.06)
	var bolt := Projectile.new()
	get_tree().current_scene.add_child(bolt)
	bolt.setup(from, aim, self, ERILIM_GUN_DAMAGE, ERILIM_GUN_SPEED,
		PackedStringArray(["player"]), Color(1.0, 0.78, 0.4))
	_gun_recoil = 1.0
	Sfx.play_3d(self, from, "drone_shot", -6.0, randf_range(1.25, 1.4))
	_fire_fx()

# A missile out of the next tube (the bays turn about): its warhead gone from
# the tube, kicked out forward and up, and the frame rocked by it.
func _er_launch() -> void:
	if _player == null:
		return
	var i := _er_tube
	_er_tube = (_er_tube + 1) % Erilim.TUBE_N
	if i < _er_noses.size():
		(_er_noses[i] as Node3D).visible = false
	var bx := _gn_body.global_transform
	var from := bx * Erilim.tube_at(i)
	var m := Missile.new()
	get_tree().current_scene.add_child(m)
	m.launch(from, (-bx.basis.z + Vector3.UP * 0.35).normalized(), self, _player)
	Sfx.play_3d(self, from, "er_launch", 2.0, randf_range(0.92, 1.08), 40.0)
	_g_hitv.x -= 0.4

# Its look in flight, over the drones' (_animate_gargoyle): the jets' plumes
# with their thrust, and its optic going from amber to red as it locks.
func _er_look() -> void:
	var thrust := 1.3 * (0.55 + 0.45 * _g_amp)
	for p: Node3D in _er_plumes:
		p.scale = Vector3(1.0, thrust * randf_range(0.88, 1.12), 1.0)
	var hot := snappedf(1.0 if _er_salvo > 0 else _er_lock, 0.02)
	if hot != _er_shown:
		_er_shown = hot
		_g_ember.albedo_color = _g_eye.lerp(Color(1.0, 0.06, 0.03), hot)
		_g_halo.scale = Vector3.ONE * (1.0 + 0.9 * hot)

# A round off the rotary under its chin, the gun kicking back on its mount.
func _gargoyle_fire() -> void:
	_pose_now()
	var from := _muzzle.global_position
	var aim := _shot_dir(from, GARGOYLE_PROJ_SPEED, 0.018, 0.04)
	var bolt := Projectile.new()
	get_tree().current_scene.add_child(bolt)
	bolt.setup(from, aim, self, GARGOYLE_DAMAGE, GARGOYLE_PROJ_SPEED,
		PackedStringArray(["player"]), Color(1.0, 0.52, 0.22))   # a hot tracer
	_gun_recoil = 1.0
	Sfx.play_3d(self, from, "drone_shot", -3.0, randf_range(0.94, 1.06))
	_fire_fx()

# The warden fires a heavy bolt from beside its shield (clear of the plate).
# The extreme-range sniper: holds far off and slowly manages spacing, faces you,
# then commits to a slow, telegraphed shot — a bright red aim line snaps onto you
# a beat before the round fires. Break line of sight or keep juking laterally and
# the shot whiffs; but a clean hit takes a big bite out of you.
func _sniper_engage(delta: float, ppos: Vector3, dist: float) -> void:
	_last_known = ppos          # always knows where you are (auto-acquire)
	# face the target (steady, deliberate)
	var lk := ppos - global_position
	lk.y = 0.0
	if lk.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-lk.x, -lk.z), 1.0 - exp(-6.0 * delta))
		_aim_twist = 0.0
	# slow spacing: give ground if crowded, creep up if out of range, else hold;
	# and a marksman who has had no sight of you for a while (put down on the
	# floor of a hall, or you have gone round behind the stone) leaves his spot
	# and walks the navmesh toward you until he has one
	_blind_t = 0.0 if _can_see else _blind_t + delta
	var wish := Vector3.ZERO
	if _can_see and dist < SNIPER_STOP:
		wish = global_position - ppos                    # retreat (slowly)
	elif _blind_t > (SNIPER_BLIND_ON if _sn_left else SNIPER_BLIND) or (_sn_left and _on_flight()):
		_sn_left = true      # (off his spot: a glimpse of you no longer parks him for long, on a flight among men walking it)
		_repath_t -= delta
		_path_age += delta
		if _repath_t <= 0.0:
			_repath_t = REPATH_TIME
			_resubmit(ppos)
		wish = _next_point() - global_position
		wish.y = 0.0
		if wish.length() > 0.1:
			wish = _unjam(wish.normalized(), delta)
	elif dist > SNIPER_FIRE_RANGE * 0.85:
		wish = ppos - global_position                    # edge into range
	wish.y = 0.0
	if wish.length() > 0.1 and _ground_ahead(wish.normalized()):
		var acc := 1.0 - exp(-6.0 * delta)
		var spd := SNIPER_MOVE_SPEED
		velocity.x = lerpf(velocity.x, wish.normalized().x * spd, acc)
		velocity.z = lerpf(velocity.z, wish.normalized().z * spd, acc)
		_road(wish.normalized() * spd, acc)
	else:
		_decel(delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	_shock_slide()
	_animate_lod(delta)
	# aim + fire cycle
	if _sniper_aiming:
		_aim_charge -= delta
		if not _can_see:
			_sniper_cancel_aim()
		else:
			_update_aim_line(ppos)
			if _aim_charge <= 0.0:
				_sniper_fire()
	else:
		_fire_t -= delta
		if _can_see and dist < (Main.Dam.CROSSFIRE if _dam_rifle() else SNIPER_FIRE_RANGE) and _fire_t <= 0.0:
			_sniper_begin_aim()

# The marksman's glass catching the light (2026-11-17, with his own look): a
# spark on his scope's objective, seen only from down its line, so it is there
# while he has you in his glass (GLINT_IDLE) and burns full as he lays on for
# the shot. It is drawn the same size at any range (fixed_size), which is the
# point: across a map he is a few pixels, and this is how you find him first.
func _build_glint() -> void:
	if _glint_tex == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var u := (float(x) + 0.5) / float(n) * 2.0 - 1.0
				var v := (float(y) + 0.5) / float(n) * 2.0 - 1.0
				var core := exp(-(u * u + v * v) * 16.0)
				var rays := exp(-absf(u) * 26.0) * exp(-absf(v) * 2.2) + exp(-absf(v) * 26.0) * exp(-absf(u) * 2.2)
				var edge := clampf(1.0 - maxf(absf(u), absf(v)), 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(core + rays * 0.8, 0.0, 1.0) * edge))
		_glint_tex = ImageTexture.create_from_image(img)
	_glint_mat = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_texture = _glint_tex, albedo_color = Color(2.4, 2.2, 1.8, 0.0),
		billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED, fixed_size = true, cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * GLINT_SIZE
	qm.material = _glint_mat
	_glint = MeshInstance3D.new()
	Build.props(_glint, {mesh = qm, position = GLINT_AT, visible = false, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	_gunarm.add_child(_glint)

func _glint_tick(delta: float) -> void:
	var want := 0.0
	var cam := get_viewport().get_camera_3d()
	if cam != null and _can_see:
		var to := cam.global_position - _glint.global_position
		var d := to.length()
		var down := (-_gunarm.global_basis.z).normalized()       # (the rifle's muzzle is down its -Z)
		want = smoothstep(GLINT_CONE, 0.997, down.dot(to / maxf(d, 0.01))) * smoothstep(GLINT_NEAR, GLINT_NEAR * 2.0, d)
		if not _sniper_aiming:
			want *= GLINT_IDLE
	_glint_a = lerpf(_glint_a, want, 1.0 - exp(-12.0 * delta))
	_glint.visible = _glint_a > 0.01
	if _glint.visible:
		var tw := 1.0 + 0.18 * sin(_breath_t * 23.0) if _sniper_aiming else 1.0   # (it shimmers as he settles the crosshair)
		_glint_mat.albedo_color.a = clampf(_glint_a * tw, 0.0, 1.0)
		_glint.scale = Vector3.ONE * lerpf(0.75, 1.0 + 0.5 * float(_sniper_aiming), _glint_a)

func _sniper_begin_aim() -> void:
	_sniper_aiming = true
	_aim_charge = SNIPER_CHARGE
	if _aim_line == null:
		_aim_line = MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.05, 0.05, 1.0)
		var lmat := Build.mat({
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true,
			emission = Color(1.0, 0.08, 0.05), emission_energy_multiplier = 3.4,
			transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, albedo_color = Color(1.0, 0.12, 0.08, 0.72),
		})
		lm.material = lmat
		_aim_line.mesh = lm
		var sc := get_tree().current_scene
		if sc != null:
			sc.add_child(_aim_line)
	if _aim_line != null:
		_aim_line.visible = true
	Sfx.play_3d(self, global_position, "sniper_bolt", -4.0, randf_range(0.95, 1.05))   # his bolt worked as he puts his eye to the glass (it was a low tone)

func _update_aim_line(target: Vector3) -> void:
	if _aim_line == null:
		return
	_pose_now()
	var from := _muzzle.global_position
	var to := target + Vector3(0.0, 1.0, 0.0)
	var d := from.distance_to(to)
	if d < 0.3:
		return
	(_aim_line.mesh as BoxMesh).size = Vector3(0.05, 0.05, d)
	_aim_line.global_position = (from + to) * 0.5
	var up := Vector3.UP
	if absf((to - from).normalized().dot(up)) > 0.98:
		up = Vector3.FORWARD
	_aim_line.look_at(to, up)

func _sniper_cancel_aim() -> void:
	_sniper_aiming = false
	if _aim_line != null and is_instance_valid(_aim_line):
		_aim_line.visible = false
	_fire_t = 0.5   # re-acquire quickly once it can see you again

# Artillery: plant at range and lob salvos, sight or none. It deliberately does NOT close — it
# backs off if you rush it, because a mortar can't depress onto a target in its
# lap. Every shot is solved against the ceiling over the flight path first, so the
# gunner simply holds fire when there's genuinely no arc that fits, instead of
# firing a shell into the roof above its own head.
func _artillery_engage(delta: float, ppos: Vector3, dist: float) -> void:
	_last_known = ppos          # a siege crew is spotted onto the target, like the signalman
	var target := ppos                    # (he always knows where you are)
	# face the target
	var lk := target - global_position
	lk.y = 0.0
	if lk.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-lk.x, -lk.z), 1.0 - exp(-6.0 * delta))
	# hold the firing band: back away if crowded, walk up if out of range
	var want_move := false
	var dir := Vector3.ZERO
	if dist < ARTILLERY_MIN_RANGE:
		dir = (global_position - ppos)          # too close to depress the tube
		dir.y = 0.0
		want_move = dir.length() > 0.1
	elif (dist > ARTILLERY_STOP or _no_arc_t > 0.0) and _windup_t <= 0.0 and _burst_left <= 0:
		# too far back, or a roof over him: walk up (he stands while he fires)
		_repath_t -= delta
		_path_age += delta
		if _repath_t <= 0.0:
			_repath_t = REPATH_TIME
			_resubmit(target)
		dir = _next_point() - global_position
		dir.y = 0.0
		want_move = dir.length() > 0.1
		if want_move:
			dir = _unjam(dir.normalized(), delta)
	if want_move:
		dir = dir.normalized()
		var s := ARTILLERY_MOVE_SPEED * _spd_var
		velocity.x = dir.x * s
		velocity.z = dir.z * s
	else:
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
	# windup -> the salvo, a round at a time
	_fire_t -= delta
	_no_arc_t -= delta
	if _burst_left > 0:
		_burst_t -= delta
		if _burst_t <= 0.0:
			_burst_t = ARTILLERY_SALVO_GAP
			_artillery_launch(ppos, ARTILLERY_SALVO - _burst_left)
			_burst_left -= 1
		return
	if _windup_t > 0.0:
		_windup_t -= delta
		_charge_glow(1.0 - _windup_t / ARTILLERY_WINDUP)   # tube heats visibly as it charges
		if _windup_t <= 0.0:
			_burst_left = ARTILLERY_SALVO
			_burst_t = 0.0
		return
	if _fire_t <= 0.0 and dist > ARTILLERY_MIN_RANGE and dist < ARTILLERY_FIRE_RANGE:
		_fire_t = ARTILLERY_FIRE_CD * randf_range(0.85, 1.2) * _rof_mul()
		_windup_t = ARTILLERY_WINDUP

		Sfx.play_3d(self, global_position, "launch", -2.0, 0.7)

# One round of a salvo: `k` 0 is the first. Walked in from his side of you
# (ARTILLERY_WALK); laid by his own eye when he can see you, with
# ARTILLERY_BLIND_MISS of slack when he cannot.
func _artillery_launch(ppos: Vector3, k := ARTILLERY_SALVO - 1) -> void:
	if _dead or _player == null or not is_instance_valid(_player):
		return
	_pose_now()
	var muzzle := _muzzle.global_position if _muzzle != null else global_position + Vector3(0.0, 1.6, 0.0)
	# a token holder leads the target a little so a running player still has to
	# react, not just walk; otherwise the round is dropped round where you were,
	# closing in the longer you stay put
	var aim := ppos
	if _token and _player is CharacterBody3D:
		aim += (_player as CharacterBody3D).velocity * 0.35
	elif not _token:
		var miss := lerpf(3.5, 1.0, _lock)
		var a := randf() * TAU
		aim = Vector3(_slow_aim.x, ppos.y, _slow_aim.z) + Vector3(cos(a), 0.0, sin(a)) * miss * sqrt(randf())
	if not _can_see:
		var a2 := randf() * TAU
		aim = ppos + Vector3(cos(a2), 0.0, sin(a2)) * ARTILLERY_BLIND_MISS * sqrt(randf())
	aim = _shock_miss(aim)
	var back :=Vector3(global_position.x - aim.x, 0.0, global_position.z - aim.z)
	if back.length() > 0.5:
		aim += back.normalized() * float(ARTILLERY_WALK[clampi(k, 0, ARTILLERY_WALK.size() - 1)])
	aim.y = ppos.y
	var near := clampf(8.0 / maxf(Vector2(aim.x - muzzle.x, aim.z - muzzle.z).length(), 1.0), 0.05, 0.35)
	var apex: float = minf(Shell.headroom(self, muzzle, aim, near), ARTILLERY_MAX_APEX)   # (only a roof over him, his first 8 m, flattens the shot: not one over you, nor a wall between)
	var vel := Shell.solve(muzzle, aim, apex)
	if vel == Vector3.ZERO or (apex < ARTILLERY_LOB and not _can_see):
		# no arc fits from here, or only a line drive at a man he cannot see (a roof
		# over him): the salvo is off; walk on, then try again
		_burst_left = 0
		_fire_t = maxf(_fire_t, ARTILLERY_NO_ARC + 0.5)
		_no_arc_t = ARTILLERY_NO_ARC
		return
	var sh = Shell.new()
	get_tree().current_scene.add_child(sh)
	sh.setup(muzzle, vel, self, aim)
	Sfx.play_3d(self, muzzle, "launch", -2.0, randf_range(0.66, 0.74))   # (a thump out of the tube a round)
	Sfx.play_3d(self, muzzle, "explosion", -6.0, 1.5)
	_fire_fx()

func _sniper_fire() -> void:
	_sniper_aiming = false
	if _aim_line != null and is_instance_valid(_aim_line):
		_aim_line.visible = false
	_fire_t = SNIPER_FIRE_CD * randf_range(0.9, 1.15) * _rof_mul()
	if _player == null:
		return
	_pose_now()
	var origin := _muzzle.global_position
	var aim := ((_player.global_position + Vector3(0.0, 1.0, 0.0)) - origin).normalized()
	if _shock_t > 0.0:
		aim = (aim + Vector3(randf_range(-SHOCK_WIDE, SHOCK_WIDE), randf_range(-SHOCK_WIDE, SHOCK_WIDE), randf_range(-SHOCK_WIDE, SHOCK_WIDE))).normalized()
	var proj := Projectile.new()
	get_tree().current_scene.add_child(proj)
	proj.setup(origin, aim, self, SNIPER_SHOT_DAMAGE, SNIPER_PROJ_SPEED,
		PackedStringArray(["player"]), Color(1.0, 0.2, 0.1))
	_gun_recoil = 0.5
	Sfx.play_3d(self, origin, "sniper_shot", 0.0, randf_range(0.96, 1.04), SNIPER_REPORT)   # his own: a crack, then the map rolling it back
	_fire_fx()

# --- Signalman: call the fight in on a steady cadence. Each call washes a buff
# aura over every ally within SIGNALMAN_AURA (refreshing it so it holds while they
# stay in range and fades shortly after), crackles out of his set, flares the
# antenna lamp, and rolls a red ring across the ground. ---
func _signal_pulse(delta: float) -> void:
	_lamp_glow = maxf(0.0, _lamp_glow - delta * 3.4)   # the lamp's flare fades between calls
	_pulse_t -= delta
	if _pulse_t <= 0.0:
		_pulse_t = SIGNALMAN_PULSE
		_signal_call()

func _signal_call() -> void:
	_lamp_glow = 1.0
	for b in get_tree().get_nodes_in_group("bots"):
		if b == self or not (b is Node3D) or not b.has_method("apply_buff"):
			continue
		if global_position.distance_to((b as Node3D).global_position) <= SIGNALMAN_AURA:
			b.apply_buff(SIGNALMAN_PULSE + BUFF_HOLD)
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.2, 0.0), "radio%d" % randi_range(0, 2), 1.0, randf_range(0.97, 1.03))   # a burst of chatter, one of three
	_spawn_aura_ring()

# A translucent red ring that expands out to the aura's edge and fades — a
# visible shockwave so the player can read the signalman's reach and rhythm.
func _spawn_aura_ring() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.05
	var rmat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		emission_enabled = true, emission = Color(1.0, 0.18, 0.10), emission_energy_multiplier = 3.2,
		albedo_color = Color(1.0, 0.22, 0.12, 0.5),
	})
	tm.material = rmat
	ring.mesh = tm
	scene.add_child(ring)
	ring.global_position = global_position + Vector3(0.0, 0.12, 0.0)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(SIGNALMAN_AURA, 1.0, SIGNALMAN_AURA), 0.6)
	tw.tween_property(rmat, "albedo_color:a", 0.0, 0.6)
	tw.chain().tween_callback(ring.queue_free)

func _has_los_to_player() -> bool:
	if _player == null:
		return false
	var from := _eyes.global_position
	var space := get_world_3d().direct_space_state
	# check head / torso / shins so partial cover doesn't fully blind the bot
	var ex := [get_rid()]
	if is_instance_valid(_shield):
		ex.append(_shield.get_rid())   # a warden sees past its own shield
	for off in [Vector3(0.0, 1.6, 0.0), Vector3(0.0, 0.9, 0.0), Vector3(0.0, 0.25, 0.0)]:
		var q := PhysicsRayQueryParameters3D.create(from, _player.global_position + off)
		q.collide_with_areas = false
		q.collision_mask = 0xFFFFFFFF & ~Shield.LAYER   # the garrison sees through its own shields
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.collider == _player:
			return true
	return false

# ---- the director's side of it (see director.gd) ----

# What a token costs this kind of enemy (0: it never takes one). Runners are
# rationed by having to reach you, the signalman never fires, and the sniper's
# laser already tells you exactly which shot is coming.
func token_cost() -> int:
	if _rush or is_signalman or is_sniper:
		return 0
	if is_brute or is_artillery:
		return 2
	return 1

func token_range() -> float:
	if _dam_rifle():
		return Main.Dam.CROSSFIRE
	if is_artillery:
		return ARTILLERY_FIRE_RANGE
	if is_brute:
		return BRUTE_FIRE_RANGE
	if is_gargoyle:
		return GARGOYLE_FIRE_RANGE
	if is_warden:
		return WARDEN_FIRE_RANGE
	if is_sentry:
		return FIRE_RANGE * 1.4
	return FIRE_RANGE

# The director's clock, and the lock: it builds while this one can see you,
# fastest while you hold still, slower while you walk, slowest at a sprint, a
# slide or a jump (which also hold it under LOCK_SPRINT_CAP), and it goes when
# it loses sight of you. Nothing off your screen ever gets you more than partly
# pinned.
func _track(delta: float) -> void:
	Director.tick(get_tree(), _player, Main._stage)
	_token_t -= delta
	_token_rest -= delta
	if not _token:
		_token_wait += delta
	if _can_see:
		var gain := BUFF_LOCK if _buff_t > 0.0 else 1.0   # (a signalman's call: twice as fast)
		var mobile := bool(_player.call("is_mobile")) if _player.has_method("is_mobile") else false
		var hs := 0.0
		if _player is CharacterBody3D:
			var v := (_player as CharacterBody3D).velocity
			hs = Vector2(v.x, v.z).length()
		if Creep.player_on:
			_lock += delta * LOCK_STILL * gain   # in the Host's creep you are a man standing still, however you move
		elif mobile:
			_lock = _lock + delta * LOCK_SPRINT * gain if _lock < LOCK_SPRINT_CAP else maxf(_lock - delta * LOCK_SPRINT_EASE, LOCK_SPRINT_CAP)
		else:
			_lock += delta * (LOCK_WALK if hs > 1.5 else LOCK_STILL) * gain
	else:
		_lock -= delta * 2.0
	_lock = clampf(_lock, 0.0, 1.0 if _on_screen else 0.4)
	if _shock_t > 0.0:
		_lock = 0.0                      # (SHELLSHOCK: he can't pin you)

# The lock's gleam (2026-12-16, asked for: "a visual indicator for when someone
# is highly locked on, maybe a slight gleam in their eyes or a red dot"): a red
# point of light over his eyes once his lock on you passes LOCK_GLEAM, full by
# LOCK_GLEAM_FULL, throbbing there. It is light, not a picture of it (asked for
# the same day: it read as "a red jpeg"): added to what is behind it, a point of
# white heat in a red glow that falls off as light does, a faint four-point
# star through it, shimmering, and a flash as the lock first comes full. It is
# drawn the same size at any range (fixed_size, as the marksman's glint), out in
# front of his face toward you so his own helmet never hides it; walls still
# do; fog doesn't dim it. Only men whose rounds the lock steers show it: not a
# runner, the infested, a signalman, a marksman (his glint is his) or the
# Erilim (its optic and your HUD are its). Built the first time a man's lock
# gets there.
func _gleam_tick(delta: float) -> void:
	var want := 0.0
	if _can_see and not _dead and not (_rush or _maul or is_signalman or is_sniper or is_erilim or (is_gargoyle and drowned)):
		want = smoothstep(LOCK_GLEAM, LOCK_GLEAM_FULL, _lock)
	if _gleam == null:
		if want <= 0.0:
			return
		_build_gleam()
	_gleam_a = lerpf(_gleam_a, want, 1.0 - exp(-10.0 * delta))
	if want >= 1.0 and not _gleam_full:
		_gleam_full = true
		_gleam_flare = 1.0               # (it catches the light as he settles on you)
	elif want < 0.5:
		_gleam_full = false
	_gleam_flare = maxf(_gleam_flare - delta * 3.0, 0.0)
	_gleam.visible = _gleam_a > 0.02
	if not _gleam.visible:
		return
	var cam := get_viewport().get_camera_3d()
	var at := _eyes.global_position if is_gargoyle else _skull_base() + Vector3.UP * LOCK_GLEAM_UP * _scale
	if cam != null:
		at += (cam.global_position - at).normalized() * LOCK_GLEAM_OUT * _scale
	_gleam.global_position = at
	var full := smoothstep(0.85, 1.0, _gleam_a)
	var throb := (0.5 + 0.5 * sin(_breath_t * 9.0)) * full
	var shimmer := 1.0 + 0.12 * sin(_breath_t * 37.0) * sin(_breath_t * 23.0 + 1.3)
	var f := _gleam_flare * _gleam_flare
	var gain := LOCK_GLEAM_GAIN * (0.8 + 0.35 * throb) * shimmer * (1.0 + 1.6 * f)
	_gleam_mat.albedo_color = Color(gain, gain, gain, clampf(_gleam_a, 0.0, 1.0))
	_gleam.scale = Vector3.ONE * lerpf(0.6, 1.0, _gleam_a) * (1.0 + 0.12 * throb) * (1.0 + 0.9 * f)

func _build_gleam() -> void:
	if _gleam_tex == null:
		var n := 128
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var u := (float(x) + 0.5) / float(n) * 2.0 - 1.0
				var v := (float(y) + 0.5) / float(n) * 2.0 - 1.0
				var r2 := u * u + v * v
				var fade := clampf(1.0 - r2, 0.0, 1.0)
				fade *= fade                     # (round, and nothing left at the quad's edge)
				var hot := exp(-r2 * 160.0)      # the point
				var glow := 0.3 / (1.0 + r2 * 420.0)   # the light round it, with a long tail
				var rays := 0.42 * exp(-absf(v) * 30.0) * pow(1.0 - absf(u), 2.0) + 0.22 * exp(-absf(u) * 30.0) * pow(1.0 - absf(v), 2.0)   # (a pixel wide on screen)
				var a := (hot + glow + rays) * fade
				var c := LOCK_GLEAM_COL.lerp(LOCK_GLEAM_HOT, clampf(hot * 1.2 / maxf(hot + glow + rays, 0.001), 0.0, 1.0))
				img.set_pixel(x, y, Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0)))
		img.generate_mipmaps()
		_gleam_tex = ImageTexture.create_from_image(img)
	_gleam_mat = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, disable_fog = true,
		albedo_texture = _gleam_tex, albedo_color = Color(LOCK_GLEAM_GAIN, LOCK_GLEAM_GAIN, LOCK_GLEAM_GAIN, 0.0),
		billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED, fixed_size = true, cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * LOCK_GLEAM_SIZE
	qm.material = _gleam_mat
	_gleam = MeshInstance3D.new()
	Build.props(_gleam, {mesh = qm, top_level = true, visible = false, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	add_child(_gleam)

# Where a shot goes. A token holder's is aimed: at you, led part of the way to
# where you are going, tightening as it pins you (`tight` is its spread fully
# locked on; it starts at twice that). Everyone else's is pressure fire: at
# where you were a moment ago (catching up on where you are as it pins you),
# looser (`loose` locked, twice that not), and looser still from off your screen. Pressure fire is full damage. Stand in it
# and it lands; keep moving and it chews the ground behind you.
func _shot_dir(from: Vector3, speed: float, tight: float, loose: float) -> Vector3:
	var tgt := _slow_aim.lerp(_aim_pos, _lock * LOCK_CATCH)   # (the more it has you pinned, the nearer where you are)
	var spread := lerpf(loose * 2.0, loose, _lock) * (1.0 if _on_screen else 1.4)
	if _token:
		tgt = _aim_pos
		if _player is CharacterBody3D:
			var v := (_player as CharacterBody3D).velocity
			tgt += Vector3(v.x, 0.0, v.z) * (from.distance_to(_aim_pos) / speed) * lerpf(LEAD, LEAD_LOCKED, _lock)   # where you are running, not jumping: better read the longer it has had you
		spread = lerpf(tight * 2.0, tight, _lock)
	if _shock_t > 0.0:
		tgt = _slow_aim                  # (SHELLSHOCK: where you were, and wide of it)
		spread += SHOCK_WIDE
	var aim := (tgt - from).normalized()
	aim += Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))
	return aim.normalized()

func _shoot_at_player() -> void:
	_fire_round(0)
	if is_elite or is_subop:
		# the first of three: the rest follow on _engage's clock
		_burst_left = mini((SUBOP_BURST if is_subop else ELITE_BURST) - 1, _rounds)
		_burst_t = SUBOP_BURST_GAP if is_subop else ELITE_BURST_GAP

# A rifleman's magazine (an elite's is four bursts, a SubOperative's five).
func _mag_size() -> int:
	if is_subop:
		return SUBOP_MAG
	return ELITE_MAG if is_elite else MAG_ROUNDS

# One round out of the carbine. `i`: which round of an elite's burst it is.
func _fire_round(i: int) -> void:
	_pose_now()
	var from := _muzzle.global_position
	var proj := Projectile.new()
	get_tree().current_scene.add_child(proj)
	if is_subop:
		# on the move and in the air: tight for that, looser off the ground
		var loose := (1.0 + SUBOP_CLIMB * float(i)) * (SUBOP_AIR_SPREAD if _so_air else 1.0)
		proj.setup(from, _shot_dir(from, Projectile.SPEED, SUBOP_TIGHT * loose, SUBOP_LOOSE * loose), self, SUBOP_DAMAGE,
			Projectile.SPEED, PackedStringArray(["player"]), SUBOP_DROWNED_TRACER if drowned else SUBOP_TRACER)
		_kickv += 4.0
		_flv.x += 0.2
		Sfx.play_3d(self, from, "en_rifle", -2.0, randf_range(1.06, 1.12))   # a sharper crack than the line's
	elif is_elite:
		var climb := 1.0 + ELITE_CLIMB * float(i)
		proj.setup(from, _shot_dir(from, Projectile.SPEED, ELITE_TIGHT * climb, ELITE_LOOSE * climb), self, Projectile.DAMAGE,
			Projectile.SPEED, PackedStringArray(["player"]), ELITE_TRACER)
		_kickv += 4.0                   # (braced: three short kicks, not one rock back)
		_flv.x += 0.25
		Sfx.play_3d(self, from, "en_rifle", -2.0, randf_range(0.8, 0.85))   # a heavier report than the line's
	else:
		proj.setup(from, _shot_dir(from, Projectile.SPEED, 0.025, 0.05), self, Projectile.DAMAGE)
		_kickv += 7.0                   # the rifle bucks in his shoulder, the torso rocks
		_flv.x += 0.45
		Sfx.play_3d(self, from, "en_rifle", -3.0, randf_range(0.93, 1.03))
	_gun_recoil = 0.22
	_rounds -= 1
	_fire_fx()

# A one-shot particle burst spawned on the scene (so it outlives the corpse):
# little cubes flung out under gravity, used for blood sprays and death gibs.
func _burst(pos: Vector3, count: int, col: Color, vmin: float, vmax: float, smin: float, smax: float, life: float, spread: float, dir := Vector3(0.0, 0.5, 0.0)) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		scene = get_parent()                 # fallback so gore never silently no-ops
	if scene == null:
		return
	var mat := Build.mat({
		albedo_color = col, roughness = 0.9,
		emission_enabled = true,   # a faint self-lit so gore still reads in dark maps
		emission = col, emission_energy_multiplier = 0.3,
	})
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.07, 0.07, 0.07)    # small, restrained bits
	mesh.material = mat
	var p := CPUParticles3D.new()
	Build.props(p, {
		mesh = mesh,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,   # gore never shadows (cheap at scale)
		local_coords = true,   # render relative to this node so the spray sticks to the
	})
	                         # death spot (world-space emission bakes in a stale origin
	                         # transform when spawned from a physics callback)
	Build.props(p, {
		amount = maxi(1, count), one_shot = true, explosiveness = 1.0, lifetime = life, direction = dir,
		spread = spread, gravity = Vector3(0.0, -13.0, 0.0), initial_velocity_min = vmin,
		initial_velocity_max = vmax, scale_amount_min = smin, scale_amount_max = smax, damping_min = 0.4,
		damping_max = 2.0, angular_velocity_min = -720.0, angular_velocity_max = 720.0,
	})
	scene.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(life + 0.5, false).timeout.connect(p.queue_free)

# The pre-shot tell: a warm muzzle glow that swells from a spark to a full charge.
func _charge_glow(t: float) -> void:
	_flash.visible = true
	_flash.scale = Vector3.ONE * lerpf(0.25, 1.1, clampf(t, 0.0, 1.0)) * (1.35 if _token else 1.0)   # the aimed ones glow bigger

func _fire_fx() -> void:
	_flash.visible = true
	_flash.scale = Vector3.ONE * randf_range(0.75, 1.25)
	if _flash_light != null:
		_flash_light.visible = true
		_flash_light.light_energy = 3.6 if is_brute else 2.4
	_fx_t = 0.06
