extends RefCounted
# The patch notes, newest first, read from the title screen (PATCH NOTES in
# main.gd _build_menu, which opens panel()). Kept since 2026-11-14: one update
# per day (asked for 2026-11-15), whatever went in that day. Short and
# functional (asked for 2026-11-16): what changed, in a line, no flavour prose;
# the date and a word or two to name it. A change made on a day
# that already has an entry goes into that entry.

const Hud = preload("res://scripts/hud.gd")
const Build = preload("res://scripts/build.gd")

const NOTES := [
	["09 DEC 2026", "ARSENAL OF CAPTIVITY", [
		"New perk RAVAGING STRIKES. I: melee charge reaches 8.5 m (was 6) and carries you up to 4.8 m (was 3.2), the swing 40% faster, 0.32 s between swings (was 0.45). II: double melee damage. III: a melee kill takes 40% off all damage for 5 s (renews, does not stack).",
		"New perk SKULLCRACKER. I: your headshot stuns a soldier for 1.5 s (no firing, barely moving). II: headshots do 35% more. III: a headshot also headshots the nearest other soldier within 10 m (and stuns him). Bosses and the Mangler take II's extra damage but are not stunned.",
		"New perk MEDICAL EXPERT. I: carry 7 medkits (was 5). II: +40 max health (190). III: twice the medkit drops while you carry none.",
		"New perk ONE DAY ARMY. I: carry three guns besides the pistol. II: a kill with a different gun from your last kill's gives +25% damage for 10 s, stacking to +50%; each stack restarts the clock; melee kills neither count nor reset it. III: stacks to +100%, 12 s. While it carries your third gun it can't be traded away.",
		"New perk PANIC ROOM. I: taking more than 60 damage within 2 s raises a shield: no damage for 3 s, then 45 s to recharge. Ready again on every map. II: once a map, a killing blow leaves you at 1 HP and raises the shield, recharging or not. III: shield 4.5 s, recharge 35 s.",
		"New enemy: the MINELAYER, a yellow drone with no gun, from wave 5 (a chance each wave, more and likelier later). Every 5 to 8 s it lays a mine on ground you have walked or ahead of where you are going, 7 m or more from you. 60 HP.",
		"Mines stay for the rest of the map (28 down at most). Each arms 1.4 s after landing and blinks red, faster with a tick within 7 m of you. Step on one and it clicks and goes off 0.16 s later: up to 45 damage to you within 4.5 m, and up to 160 to soldiers. Your rounds, grenades and C4 set them off; the enemy's don't. They go dark when the map is cleared.",
		"The Behemoth launches minelayers too, on their own: 1 at a time (2 in its later lives), at most 3 up, every 36 / 30 / 26 s from 18 s in. They don't count against its 8 hunter drones.",
		"HUD: trackers over the health for RAVAGING STRIKES' damage cut, ONE DAY ARMY's stacks, and PANIC ROOM's shield, recharge and once-a-map save, each with its time left.",
		"Jumps given back in the air (SKYHOOK III kills, C4 and launcher blasts): at most 3 in one flight, and never more than your most jumps (3 with SKYHOOK): 6 jumps at most between landings.",
		"LAST RESORT: heals while under 50 / 80 / 100 HP (was 30 / 45 / 50).",
		"STRIDER: +13% / +23% / +38% move speed (was 10 / 20 / 35).",
		"Ammo caps: reserve holds at most SMG 750, assault rifle 500, LMG 1200, grenade launcher 80, shotgun 120, anti-tank rifle 20 (was 9).",
		"Pod shop: 5 offers (was 4) besides the medkits; take one by holding E a quarter second. The hatch control is now beside the door.",
		"Ragdolls: bodies no longer freeze in mid-air (a body a blast threw far could stop where it was flying).",
	]],
	["09 DEC 2026", "THE LIGHTHOUSE; FALLBACK", [
		"New map: FALLBACK. You start on open ground before a cave mouth in a cliff, and every enemy comes up the canyon at your back. The cave winds about 290 m into the rock and ends in a dead end: there is no way out.",
		"Fallback: points to fall back to along the cave, each easier to hold than the last: boulders at the mouth, a 3 m rock step with a parapet, a narrow squeeze, a chamber with two columns, a great hall crossed by a rock bridge over a 6 m drop, a ridge of fallen rock with one gap, and the grotto at the end.",
		"Fallback: the light fails the deeper you go; the far end is near black (T for the flashlight).",
		"Fallback: at most 70 enemies in the field at once, the rest held back until there is room. Its own music track.",
		"Shoreline: the lighthouse can be entered. A 33 m tower with a porch on its east side and a spiral stair inside, four and a half turns up past slit windows to a top landing; a door from it opens onto the gallery round the tower, 23 m over the bluff. Soldiers climb it, and a marksman may be posted on the gallery.",
		"Shoreline: the cliff tops behind the bluff and over the headlands are walled off (from the gallery a double jump reached them).",
		"Fallback - TYPHOON: Fallback's typhoon variant, after the Behemoth. Two falls pour off the cliff either side of the cave mouth, the apron before it is flooded, a stream runs down the canyon, and two rockslides have come down its walls (new cover). Inside, water falls through the knot's crack and runs on toward the hall, the pit under the rock bridge and the grotto's floor stand in black water, and the daylight at the mouth is about half as bright.",
		"Stronghold: the saplings on the wall walks and bastions are gone.",
		"Pines (Stronghold, Homestead, the Cathedral's yard): rebuilt as layers of drooping boughs, darker inside, instead of stacked cones. Distant trees are drawn simpler, so the forests cost about the same.",
		"Fires: braziers are iron baskets on three legs holding coals and logs with glowing cracks, under a moving flame, with sparks, smoke and a flickering light. Wall torches have the same flame. Both were glowing balls.",
		"Stronghold: the modern leftovers are remade at real size in weathered paint and rust instead of flat orange. Two old saloons by the road (one with its door hanging open, one with its bonnet up) lie on the slope; the camp's shields are corrugated iron on a timber frame, 2.9 x 1.9 m (were 4.2 x 2.5); its drums are 200 l, 0.58 x 0.9 m (were 1.0 x 1.3), in two huddles; the containers have corner posts, rails and doors; the lamp post is a street lamp; posts, floodlights, scaffolding, pylons and the mast are galvanized steel.",
		"C4: ammo cans no longer count toward a charge while you carry the most you can (the count waited full and paid out when you threw one).",
		"Title screen: two more backdrops, picked at random (never the same twice running): a burnt room in the Homestead looking out into the snowbound wood, and Wynard knelt motionless on the Auditorium's stage with soldiers stood round him. The penthouse is still one of the three.",
		"Title screen: a LOADING card shows over black while the backdrop is built, instead of the menu frozen over black.",
		"Title screen: all music, every soldier model variant and every sound are now made behind the LOADING card (about 20 s at launch) instead of during play: no stall the first time a reserve, raised enemy or SubOperative appears in a new model, and no map or boss starting without music while its track is made.",
		"Story: Magdelaine's opening briefing fades in from black.",
		"Cutscenes: the HUD, crosshair and held gun are hidden while a scene is up.",
		"Wave 1: the controls hint is three shorter lines and no longer runs into the enemy counter.",
		"Wynard: headshots do 1.1x damage (was 1.5x).",
	]],
	["08 DEC 2026", "SUBOPERATIVES IN MOTION; MELEE; SHOTGUN; SMG; KITS; C4 MODS", [
		"SubOperatives move faster: run 12.6 m/s (was 10.2), drowned 9.4 (was 7.8); quicker to start, stop and turn.",
		"SubOperatives: new air animations: a split leap, tucked somersaults (front, back or a cartwheel, by the way they leap; always off a second jump), knees bent for the landing and a deep landing crouch. No more running legs in the air.",
		"SubOperatives: new dash: a low 25 m/s burst along the ground (about 4.8 m) that leaves fading afterimages, with its own sound. Used to get out of your sights (half the time instead of a hop) and while holding a position.",
		"SubOperatives: holding a position, they now burst across your line and plant to aim, instead of jogging side to side at half speed. Hops are lower and quicker (11 m/s across), leaps back longer (14 m/s), and longer flat leaps are taken. They don't fire mid-somersault.",
		"Melee: a swing now charges you at the nearest enemy within 6 m and about 20 degrees of your sights (up to 3.2 m, stopping 1.35 m short of him); with nobody there you still step 0.9 m into it, if there is floor. No charge at an enemy already rushing you (the Bad Man's charge).",
		"Melee: the blow is a sweep, not a single ray: near misses either side of the crosshair now land.",
		"Low health: the heartbeat sound is gone.",
		"The Bad Man: his TAG ME BEFORE I TAG YOU taunt now only comes after a charge's full three-strike flurry lands (it came with the first strike). Never on his half-health rushes, and not if your melee stops the flurry.",
		"Shotgun: the support hand no longer passes through the gun as it brings a shell up and goes back to the fore-end.",
		"SMG: new handguard; the support hand now holds it, not the barrel. The stock is gone. From empty, the old magazine drops free. Reload hand paths smoothed.",
		"C4: no more hitch on the first blast of a map (its effects are built as the map loads). Bodies from a blast go limp three a tick, not all at once.",
		"Boss music: the Bad Man's, Wynard's and the Behemoth's tracks play on through their defeat scenes, then fade.",
		"Anti-tank rifle: a soldier smaller than a brute killed by its round is blown apart (no body left). Brutes, SubOperatives and drones die as before.",
		"Catacombs: the yard's rain sound follows the storm; silent when it is not raining.",
		"Breachsite: soldiers no longer pile up on the service stair. They steer round each other there, never stop to fight on a flight, and the landing sentries stand clear of the turns.",
		"Marksmen: no longer stop dead walking up stairs. Once off their post, they move on 1.5 s after losing sight of you (was 10).",
		"The game's icon: the face now fills the tile the same at every size, so the taskbar and title bar icon matches the exe's (the small sizes were zoomed out).",
		"Melee: a blow that lands on an enemy punches the view, throws the gun back off him, and has a new heavy impact sound. The blow still lands no later than before (0.078 s at the earliest).",
		"Melee: an enemy struck and not killed is knocked back a step (5.2 m/s; a brute half that; SubOperatives and elite brutes barely move) and staggered, his shot spoiled.",
		"Shotgun: new receiver finish (dark case-hardened steel instead of the pale blue blotches), tapered barrels with a chamber swell, chamfered action, bordered side plates, fore-end iron, lever spur and tang screws.",
		"Shotgun: smoke curls off the muzzle for a second after a shot; the hands catch the gun a beat after the kick; reloading flicks the hulls out, swings the barrels down before slamming them shut, and the lever snaps back past centre.",
		"Riflemen now come in three kits: the line's small pack (half of them), an assaulter's (no pack, a breaching bar across his back, arm and neck armour, a groin guard) or a porter's framed rucksack with a bedroll.",
		"Runners now have three heads: the helmet and night sight, a hood with goggles pushed up and a scarf, or the helmet bare with goggles down and a respirator.",
		"Brutes now come three ways: the iron helm and shell case, a gas hood with two lit eyepieces under a steel pot, or an ammunition drum on his back. Elite brutes are unchanged.",
		"Beta builds: every update is built into one GLASS_RAIN.exe on GitHub's beta release (only the latest is kept). In it, the title flashes UPDATE AVAILABLE when there is a newer build; pressing it downloads the new exe while you keep playing, and it replaces the old one when the game closes, or at once with RESTART TO UPDATE. The version (and the build's commit) is in the bottom right corner. Nothing shows while the repository is private or you are offline.",
		"Beta builds keep their own texture cache, rebuilt once after each update.",
		"THE HOST's scene: MISSION's lines are crimson red (were green).",
		"C4: two new mods in the shop, offered like a gun's (C4 is always held): DEMOLITIONIST (+2 charges carried and +2 down at once: 5 and 5), then SHELLSHOCK.",
		"C4 SHELLSHOCK: every enemy a charge leaves alive within 15 m (twice its blast) is shellshocked for 10 s: a quarter of his speed, no leaps or dashes, no lock on you, and his shots go wide (about 16 degrees off on average, against 5); lobbed shells and grenades land 5 to 11 m off. A faint grey static flickers over him while it lasts. Manglers too: a quarter of their speed (their swings and slams unaffected). Bosses are not affected.",
	]],
	["07 DEC 2026", "STRAYS AND THE RAISED", [
		"Soldiers and drones that end up where you can't reach them (outside a map's walls, far off the walkable ground for 8 s, or a drone over 100 m above you) are set down again out of your sight, so a wave can't be left with one you can never kill.",
		"Drones no longer climb out of the map: one held up against something in its way stops rising 28 m over you, and a pod lifting off no longer carries anything up with it.",
		"The Stronghold: the map's edge is walled where the ground ends (you could walk off the edge of the field and fall through).",
		"The Homestead: soldiers can no longer path outside the edge wall.",
		"THE HOST's raised brutes no longer fire: they run you down at about your walking speed and club you with the Maul (32 damage, a told swing about every 1.7 s; step back out of reach and it misses).",
		"THE HOST's raised: their eyes are a purer, more vivid green.",
		"The Behemoth (story wave 15): at 0 HP it no longer blows up; it stops dead in the sky and Egret has a scene with you, with what happens next played out in the game. You are not in control until it ends (ESC still pauses), then the gun is back in your hands and the wave ends as before.",
		"The storm worsens there and then during that scene, not only on the next map.",
		"The Rooftops: when the storm worsens in that scene, the block is wrecked there and then, over about 20 s, into the Rooftops - Typhoon: half the signs short out, the low roofs flood, four bridges break and fall (never while you stand on one), the other three lose a length of rail, H's billboard tips over and F's water tower falls.",
		"The Rooftops: the little shelter you started in on the spawn roof is gone; you start in the open, facing the map.",
		"ADRENALINE: on the pistol, shotgun, grenade launcher and anti-tank rifle each stack now gives damage instead of fire rate, 70% of the fire rate figure (+3.9%, +5.9%, +7% a stack by tier). Reload speed is unchanged.",
		"ADRENALINE: stacks cap at 5 at tier I and 8 at II (both were 10); III still caps at 10.",
		"A flashlight: T switches it on and off. It stays as you left it from map to map.",
		"The Bad Man: a rush of his that reaches you comes with a taunt.",
		"Enemy reserves come in their own drop shells: fired in at a slant, nose buried, the back half opening in four petals, six men out of the front. The empty shell stays as cover.",
		"Cutscenes: F no longer skips a whole scene. Click, SPACE, ENTER or E still finish a line or move to the next.",
		"Enemy numbers grow more slowly: 0.12 of a map's garrison a wave (was 0.13), topping out at 1.65 (was 1.8). About 7% fewer by wave 10, 8% from wave 14 on.",
		"Wynard: faster. Walks at 4.4 m/s (was 2.6), lunges at 25 (was 21.5); the lunge's tell 0.62 s (was 0.9), each cut's raise 0.27 s (was 0.34); openings 1.05 s after a combo (was 1.6), 1.4 after a missed lunge (was 2.05), 2.2 into a wall (was 3). He takes 1.15x while attacking (was 1.35x).",
		"Wynard: combos are 2 or 3 cuts (3 or 4 stimmed); within reach he cuts at once with no lunge; each cut steps in up to 11 m/s and turns faster. His side cuts are level sweeps: jump them. The overhead and leaping cuts can't be jumped.",
		"Wynard: back off out of his reach mid-combo and the next cut is a leaping one (up to 12 m, 28 damage). Sidestep his lunge and half the time he turns on you with one (80% stimmed); driven at a wall or seats, he springs off it at you 40% of the time (70% stimmed) instead of staggering.",
		"Wynard: blocks far more. The ward comes up after 50 damage while he walks (was 140), and on its own after 0.6 to 1.6 s of walking, 3 times in 4; he keeps walking at you behind it and attacks out of it 0.35 to 0.9 s after it goes up. After an attack or an opening it comes up first 70% of the time.",
		"Wynard: jump near him (within 7.5 m) and he springs up and cuts you out of the air (22 damage, thrown down; every 3.5 s, 2.5 stimmed).",
		"Wynard: leaps in both halves of the fight (was stimmed only), from 9 m (was 12) or up onto a ledge you stand on; higher, with a somersault, landing blade first (0.8 s open, was 1.25).",
		"The City: a city being evacuated under fire instead of a grey war ruin. The grey dust is mostly gone; the light and fog are cold blue; buildings in brick, painted plaster (blue, teal, slate, ochre, white) and panels, with glass in the windows, shutters, awnings and balconies.",
		"The City: the buildings are much taller: the blocks round the edge 7 to 13 storeys (were 3 to 7), the inner ones 4 to 8. Fewer are down or torn. Plank bridges and cables run between some high rooftops; radio masts and hoardings on others. Marksmen post on roofs up to 30 m.",
		"The City: the evacuation left behind: cars queued along the streets with their doors open, coaches at a pickup point with luggage and crowd barriers, a checkpoint (booth, boom, barriers, an army truck), an aid station (medical tent, canopy, ambulance, water pallets, a generator), floodlights, loudspeakers, evacuation signs and painted arrows. The gun pit, a planter and a crater in the square are gone; the burnt bus is a coach.",
		"The City: the street trees are bare winter trees with branches (were burnt stumps).",
		"The City's music: the air-raid siren is gone from the opening and the breakdown; held low strings and timpani play there instead.",
		"C4: no longer dropped by the dead. Every 6 ammo cans you pick up give you a charge (still 3 at most). A strip of 6 under the C4 on the HUD fills with each can; carrying 3, it waits full and the charge comes as soon as you throw one.",
		"Elite brutes: from wave 16 some brutes come as elites, in black plate with bone-white chevrons and a lit slit visor. 900 HP (a brute: 450), head hits 1.2x (1.5x), about 3x as hard to stagger, and a three-barrel Maul firing a volley of 3 shells 0.3 s apart every 3.6 s (32 damage each; a brute: one shell of 45 every 2.6 s). About 3 in 10 brutes at wave 16, 2 in 3 by wave 24; a map's first brute from wave 16 is always one.",
	]],
	["06 DEC 2026", "TYPHOONS ON EVERY MAP", [
		"The Shoreline - Typhoon: once the Behemoth is down (THE RAIN's wave included), a storm surge: the sea up the beach to where you wade in, running high, the jetty's seaward end gone, the palms bowed over, the lighthouse dark, the bonfire out, wreckage along the tideline.",
		"The Mire - Typhoon: once the Behemoth is down, the Mire comes up in the storm at its worst: the water up to 0.75 m, three runs of the high road washed out (go down a platform's steps and back up, or jump), a third of the big cypress in the way blown down (cover), half the lanterns out.",
		"The Mire: the two flights of steps in the second clearing now reach their platforms (the west one stopped short in the air, the east one came up into the shack); that shack moved to the platform's far corner.",
		"The City - Typhoon: once the Behemoth is down, the City comes up flooded: water over every street, water pouring off the rooftops, half the boulevard's trees snapped off, the street fires out.",
		"Breachsite - Typhoon: once the Behemoth is down, the storm pours down the shaft in two falls, the shaft's floor and the hall behind it flooded, a quarter of the lamps shorted out and half the rest failing.",
		"The Penthouse - Typhoon: once the Behemoth is down, seven panes on the north and east sides and the skylight are blown in: rain driving in at each, glass and paper over the floor, the drapes blown in, some hall lights out. The broken panes still stop you.",
	]],
	["02 DEC 2026", "TYPHOONS: THE STRONGHOLD, THE HOMESTEAD", [
		"The Stronghold - Typhoon: once the Behemoth is down, the Stronghold comes up in the storm at its worst: the middle wall breached west of its archway (a rubble ramp from the outer bailey into the inner ward), the ditch flooded, water standing in the field's hollows, a third of the treeline down (fallen trees are cover), the camp blown flat, most fires out.",
		"The Homestead - Typhoon: once the Behemoth is down, the Homestead comes up in its blizzard at gale force: the roof torn off the second floor's middle rooms and holed in two more places (snow blows in), the wood blown down or snapped off in patches (fallen trees are cover), the chimney and the pergola down, the front canopy gone, most fires out.",
	]],
	["01 DEC 2026", "TYPHOONS: THE CATACOMBS, THE ROOFTOPS", [
		"Rooftops: H's hut moved 3.5 m east, off the G-H bridge's landing (the bridge ran into its wall); enemies now cross between G and H. H's solar shelter moved 1 m east with it, and H's west edge has rails either side of the bridge.",
		"The Rooftops - Typhoon: once the Behemoth is down, the Rooftops comes up in the storm at its worst: four of the seven plank bridges washed out (A-B, B-C, D to the cabin, G-H; a sprinting double jump still clears each gap, and every roof can still be walked to by the ramps), the other three missing a length of rail, the low roofs (F, G, H) flooded, F's water tower down, half the neon and billboards dark. Also in the debug deploy's map list.",
		"The Catacombs - Typhoon: once the Behemoth is down, the Catacombs comes up flooded by the storm: the warren shin-deep in water, four sinkholes open to the sky (over the rotunda, the hypostyle, the great crypt and the sepulchre) with heaps of fallen earth and stone under them as cover, half the torches and braziers out, and the storm's rain, wind and lightning coming down the holes. Also in the debug deploy's map list.",
		"SubOperatives: health 3528 (was 8820); drowned 5040 (was 12600).",
	]],
	["29 NOV 2026", "SUBOPERATIVES, THE CITY", [
		"The Cathedral - Typhoon: once the Behemoth is down, the Cathedral comes up breached by the storm: the vault torn open over the nave, the rose window and two north windows blown in, the north aisle wall broken through, the floor flooded, the storm at its worst inside. Also in the debug deploy's map list.",
		"Shotgun: pellets lose damage past 12 m, down to half at 30 m and beyond (full damage up close as before).",
		"SMG: aimed spread tightened (0.024 to 0.020).",
		"Story: the Bad Man and Wynard each have a scene after their defeat, then Magdelaine on the line. The cleared card and the pod wait for it.",
		"THE HOST: with no dead in reach it takes living soldiers too, holding each 3 s on its spine (the dead take 1 s). Cut the spine to save him.",
		"THE HOST's raised: pitch black with bright green eyes, 7x the health (a rifleman 1225), and melee only: whatever they were (all but brutes), they drop their guns and rush you like runners.",
		"The Homestead: its music is remixed, faster (150 bpm) and harder: driven bass, power chords, war drums.",
		"SubOperatives: now minibosses. Each has a boss health bar at the top of the screen and a name (SUBOPERATIVE and a NATO word; the nearest three shown). Health 8820 (was 150); drowned 12600 (was 480). Only a heavy blow staggers them (400 / 650 damage at once, was 70 / 120). EXECUTIONER treats them as bosses.",
		"Breachsite: the surface is now a small yard round the headhouse, walled in by black crags (was 110 m across). You arrive in the yard.",
		"The City: marksmen's roof posts face into the city and stand at the roof's edge, and posts that see little of the streets are never manned.",
		"Marksmen: rounds travel 20% faster (189 m/s).",
		"Egret's shelling: no more whistle before each shell.",
		"DEATH FROM ABOVE: its readout is named, like DEATH WISH's (no bar).",
		"Controls: the key list only shows at the start of a run's first wave.",
		"Weather: the sun no longer shows through the clouds once the rain starts (the Shoreline).",
		"Drop pods: no longer come down with trees inside them (the Homestead's wood, the Stronghold's forest edge).",
		"The City: its music now plays.",
		"Breachsite and the City: the storm now worsens with each boss beaten, as on the other maps.",
		"Stairs: fixed a lip at the top of stairs that stopped you running down them (the Homestead's house and pool stairs, all of Breachsite's).",
		"The Homestead: a wall no longer stands across the slab fallen from the second floor, halfway up it.",
		"The City: rubble heaps can be climbed anywhere without jumping (steps of 0.42 m at most), and the two fallen slabs on the big heap are proper ramps to its top.",
		"Movement: walk and sprint speed +10% (walk 9.98, sprint 18.06 m/s).",
		"STRIDER: move speed only, +10% / +20% / +35% at I / II / III. Gone: the extra +20% sprint at II and III's sprint dodge (wider enemy fire, -70% blasts).",
		"DEATH WISH: up to +45% damage at I (was +30%) and +90% at II (was +60%); III still triples it with no medkits.",
		"DEATH FROM ABOVE: +25% damage in the air at I (was +40%) and +40% at II (was +50%); III still adds 10% for every second in the air.",
		"The Stronghold: the ground falls away below the castle. A dry ditch runs round the walls with the ravelin standing up out of it, then a slope down to rolling ground with knolls, the camp on its own terrace. Inside: two heaps of fallen masonry in the outer bailey, two raised gun platforms with ramps in the inner ward.",
		"Reserves: on most waves from wave 6 (was about a third, from wave 4). They come down in drop pods like yours, with the same noise and impact, wherever the sky is open; elsewhere they still arrive on foot.",
		"Drones: fixed drones getting stuck under the ceiling of a tall room (the Catacombs' sepulchre) instead of coming after you.",
		"The Bad Man: his laugh is louder and carries much further. He charges when you come within 5 m (was 7), and only with a clear line to you: a wall or a corner between you stops it (soldiers and bodies do not). At half health he stops, the music cuts out and he screams before his rushes; his music then comes back faster and frantic.",
		"DEATH FROM ABOVE: its bonus shows as a number over your health while you are in the air (+40%, +50%; at III it climbs the longer you stay up).",
		"The City: new music, a war march.",
		"The Catacombs: fixed walls flickering between brick and stone where a tunnel meets a doorway.",
		"New map: The City. Bombed-out streets on a grid (a 20 m boulevard with a tram line, two side streets, three cross streets) round a square, a block collapsed into rubble heaps, a gutted office (three floors and a roof, stairs) and a car park (three decks and a roof, ramps). Every street ends in a collapsed building. Marksmen on the rooftops. In the map rotation.",
		"New enemy from wave 18: the SubOperative, two a wave at first, five by wave 23, on top of the usual garrison. Holds 12 to 30 m from you (about 19), moves to a new spot every 4 to 7 s, takes high ground, and jumps: leaps (with a second jump) to a spot, hops aside when your sights are on it, leaps back when you close in. Fires three-round bursts on the move and in the air (8 a round, looser in the air). Within 2.9 m it stabs with a bayonet (18), then leaps clear. Living: 150 HP, runs 10.2 m/s. Drowned: 480 HP, 7.8 m/s, a blue light in its helmet.",
	]],
	["27 NOV 2026", "THE SHELLING", [
		"Waves 11 to 14: shelling. Shells fall anywhere open to the sky, walked in on you (wide, closer, on you, then again), quickening through each wave (a shell every 9 s at the start to about every 2.6 s after two and a half minutes) and wave on wave, in pairs as it builds. Each is heard coming (a whistle) and seen falling. Up to 45 damage to you, 100 to enemies, 7 m reach; a roof or a wall between you and it is shelter. It sets off C4.",
	]],
	["26 NOV 2026", "THE ESTATE", [
		"Map: the Homestead is now the burnt ruin of a three-storey estate house on one side and a much denser pine wood on the other. The house is whole but smoked at its west end, burnt through toward the east (holes in the floors, the roof gone), and its east third has collapsed into rubble. Stairs to every floor; two fallen floor slabs are ramps up from the rubble; a balcony, a pool terrace with the empty pool sunk in it, a burnt-out car in the forecourt. Under the house's roof the blizzard can't reach you; the wood is close, with fallen trunks and young pines for cover.",
		"Graphics: on HIGH, the Homestead has no global illumination (now half indoors, its rooms went dark round you).",
	]],
	["22 NOV 2026", "THE GARRISON", [
		"Rifleman: a higher-detail model. Smoother limbs, torso and helmet; camouflage fatigues; a bedroll, side pockets and straps on his pack, a hydration tube, a tourniquet, side magazine pouches, a canteen, sleeve pockets and a covered helmet's mount and strobe. Every soldier now has simpler versions drawn at a distance, so the extra detail costs nothing measurable on the GPU.",
		"Runner: a rifleman's height (was 85% of it).",
	]],
	["21 NOV 2026", "BREACHSITE", [
		"GRAPHICS setting (title menu and pause menu, STANDARD by default): HIGH adds global illumination (outdoor maps), soft 8k shadows with the fires and lamps casting them, finer volumetric light, full-size ambient occlusion and 4x anti-aliasing, on every map. Switched from the pause menu it applies at once. GPU time a frame at 1080p on an RTX 4060: 4 to 12 ms on HIGH, 1.7 to 5 on STANDARD.",
		"Graphics: on HIGH, the Catacombs and the other indoor maps no longer go dark round you as you move (global illumination is off there; it took away their fill light).",
		"Bosses: a boss that falls out of the map is put back, and the Bad Man can no longer be left falling under the Penthouse. Each map and boss is written to a run log (runlog.txt in the game's user folder).",
		"Graphics, both settings: antialiasing (FXAA; STANDARD had none), AgX tone mapping instead of ACES (fires, lights and lightning no longer clip to flat orange and white), a colour grade per map, softer sun and moon shadows on five more maps, map textures at 512 px (were 160), and large-scale variation over every map surface so tiling no longer repeats. About 0.65 ms more GPU time a frame at 1080p. Textures are baked once and kept (about 20 MB a map); a map's first load after an update takes a few seconds longer.",
		"Story: the Behemoth (wave 15) has a scene as it arrives.",
		"Story: THE RAIN (wave 25) has a scene before the fight. RAIN's and Wynard's portraits in the scenes show their current models.",
		"Story: Daybreak has his own portrait in the scenes: grey-black armour head to toe, a helmet with a line of white light at the eyes.",
		"Runner: new look, modern kit: black plate carrier and helmet over grey fatigues, a night sight flipped up on the helmet, an orange ID strip on the chest and one band of orange tape on each arm and thigh, a steel fighting knife held raised before his chest, point toward you (was a harness, sash, hood and machete). On guard the knife weaves and he closes chin down; no head snapping or bouncing on his feet. Damage and timing unchanged.",
		"Map: Breachsite (new, in the rotation): a headhouse on a plain of black stone over a 60 m freight shaft. Down by the service stair, two fallen gantries, or by dropping from corner to corner; the containment entrance at the bottom.",
		"Map: Breachsite: an egress stair climbs from the shaft's floor back to the top; its hatch onto each level opens only from the stair side.",
		"Map: Breachsite: at most 90 enemies on the field at once; the rest of the wave comes in out of sight (the wave is the same size).",
		"Music: Breachsite has its own track.",
	]],
	["20 NOV 2026", "FRACTURE", [
		"Anti-tank rifle: SUNDER's mark shows: a blue crack where the round struck, fading over its 30 s, with a sound as it goes on.",
		"Pistol: the reload holds the gun near upright at the chest (about 20 degrees of cant), not rolled onto its side in front of your face.",
		"Performance: distant soldiers update less often (animation from 32 m, movement from 30 m, decisions from 60 m; marksmen and artillery men keep full rate). About 10% less soldier CPU in the Mire.",
		"Map: Mire: at most 100 enemies on the field at once; the rest of the wave comes in out of sight as they fall (the wave is the same size).",
		"Runner: new look (no pack: a crossed harness, an orange sash, a hood with the face wrapped and slits for eyes, a heavy machete) and new moves (blade trailing in the sprint, cocked overhead as he closes, a full chop with his body behind it, overhead in the leap). Damage and timing unchanged.",
	]],
	["17 NOV 2026", "INDIRECT FIRE", [
		"DEATH WISH: nothing above half health, then up to +30% damage at I and +60% at II (was +60% from full health); II no longer speeds fire rate and reload; III still triples it with no medkits (up to +180%).",
		"Perks: SCRAP HARVEST is out of the shop for now.",
		"Perks: SCAVENGER is gone for good (it had been out of the shop since 31 OCT).",
		"HUD: DEATH WISH shows its current damage boost over your health (x3 while III triples it), with a bar filling toward its most.",
		"Story: beating THE RAIN now plays the ending of Act I (it replaces the STORY COMPLETE card).",
		"Story: the ending's stab reworked: you stand to one side and the arm goes in from the right, with a wind-up and a step into the thrust; the arm stays in him as he convulses; the camera no longer ends up inside him.",
		"Story: THE RAIN is always fought on the Shoreline.",
		"Title: seeing the ending through adds STORY MODE - ACT II (not playable yet). STORY MODE - ACT I is under it.",
		"New: C4. Tap G to toss a charge; it stands where it lands. Hold G to set off every charge you've placed.",
		"C4 also goes off when shot, or when any blast reaches it, including another charge.",
		"C4: throwing one is animated. The gun dips, your left hand brings the brick up and lobs it underhand; it leaves your hand about 0.4 s after the tap.",
		"C4 does 420 damage at the centre down to 80 at 7.5 m (a launcher grenade does 176 to 33 at 6.5 m), and never hurts you.",
		"You start a run with 3 C4 and can carry and place 3 at most. More only come from very rare bricks dropped by enemies.",
		"C4 throws you: a charge at your feet sends you about 8 m up and 12 m along, and gives your double jump back. It pushes you away from the blast, always with some lift, unless a wall is in the way.",
		"Your own launcher grenades push you a little when they go off within 3.5 m (about 1.4 m of lift at your feet, against C4's 8 m), and give your double jump back.",
		"The Bad Man: a melee only stuns him while he is charging or attacking. Hit him while he stands waiting and he answers with his full flurry, point blank, at once.",
		"The Bad Man: get within 7 m of him while he waits and he charges you (it was 9 m before it was taken out).",
		"The Bad Man has a second phase. At half health he stops dead and his grin turns into a frown (on the soldiers' masks too), then he rushes you 3 times in a row. A melee on one of these rushes doesn't stun him: he vanishes and the next rush comes at once from elsewhere. After that his countdown to the enraged rush is halved (12.5 s, was 25).",
		"Snipers have their own look: a hooded ghillie mantle of burlap strips down to the knees, one lit lens in the hood's shadow, a burlap-wrapped rifle.",
		"Snipers: their scope glints when they have you in their sights, and flares as they line up a shot. It shows the same size at any distance.",
		"Snipers: new gunshot, a sharp crack with a rolling echo, heard much farther away (it was the shotgun's sound pitched down).",
		"Artillery men always know where you are and shell you over cover, from up to 135 m (was 82 m, and only with line of sight).",
		"Artillery men fire 3-round salvos that walk in on you: the first lands short, the next closer, the last on you. Keep moving.",
		"Artillery men hold 52 m back (was 34 m). Under a roof they can't lob, so they only fire when they can see you.",
		"New gun: the ANTI-TANK RIFLE (key 7). One round at a time: 800 damage, reloaded by hand after every shot (2 s from shot to shot).",
		"Anti-tank rifle: goes through every enemy in its line (10% less after each) and through any cover, however thick and however much of it, with no loss. Not through the ground or hills.",
		"Anti-tank rifle: dead accurate aimed, very inaccurate from the hip. Carries 10 rounds at most; ammo packs give it about a third of a round (a sixth if it's in your hands).",
		"Anti-tank rifle: you move 12% slower with it out. Mods: HEAVY CORE (+35% damage), then SUNDER (anything it hits takes 25% more damage from everything else for 30 s; another hit restarts the 30 s, it does not stack).",
		"Anti-tank rifle: EXTENDED MAGS works on it: 2 / 3 / 4 rounds at I / II / III. With rounds left the bolt is worked between shots (about 1.1 s shot to shot, 2 s from empty); a reload fills it in one go.",
		"Rooftops: detail pass. Plant units, skylights (lit), water towers, roof huts (door lamps) and antennas redone; every block's edges bevelled.",
		"Rooftops: the stair from H up to E ended 0.15 m above E's roof; brutes stuck on the lip. Both stairs now end flush.",
		"Rooftops: rails beside the ramp heads on K and D and beside the bridge's end on F. Soldiers crowding there got pushed off the roof.",
		"Rooftops: no skylight under the pod's landing site on G, or under the water tower on C.",
		"Rooftops: the spawn shelter on G is 3 m tall inside (was 2.7). The tallest soldiers could not stand in it.",
		"Stronghold: the passage under the high end of the rampart stairs is 3.0 m tall (was 2.6). Soldiers walking under it got wedged.",
		"Stronghold: no soldiers start on top of the inner north wall. They dropped onto the ledges outside its parapets and got stuck.",
		"Stronghold: the stone belt round the walls is no longer a ledge you can stand on. It hung over the edge of the wall stairs, where tall soldiers got wedged, and soldiers dropped onto it and got stuck.",
		"Sound: reloads, bolts, pickups, the hit marker, heals, C4 and other new sounds were far too quiet. They are 8 to 15 dB louder, about as loud as footsteps.",
		"Catacombs: brick, stone, floors and the drowned yard's wet stone and paths now have coursed, jointed textures (they were flat colours).",
		"Homestead: the two raised platforms are now wooden guard outposts: a plank hut on a braced log tower, chest-high walls with a window band to shoot from, a stair up to its door. 3.1 m tall inside.",
		"Homestead: a dense pine wood now starts at the outposts and sentry crags (about 44 m out) and runs to the edge of the map. The clearing in the middle is smaller.",
		"Auditorium: rubble under the low end of the fallen balcony bay. Soldiers could walk in under it and get wedged.",
		"Cathedral: soldiers could start wedged in the base of the triforium stairs. Two gallery spawn points moved back from them.",
		"Mire: soldiers could start inside the shacks (too small to walk out of) and stay there all wave. Fixed.",
		"Shoreline: the gun pits' back corners are open, so the riflemen inside come out to fight (they never left before), and you have two more ways in.",
		"Shoreline: a gangplank from the wreck's breach down to the sand, and a step from its stern deck to the hold. The deck is reachable on foot, and men on it can get off.",
		"All maps: a soldier who starts off walkable ground (pushed aside by a crowded spawn) is set back on it once the level loads.",
	]],
	["16 NOV 2026", "THE DROWNED MAN", [
		"THE RAIN: new body (a burnt, emaciated corpse) and new animation: jerky thrown poses, convulsions, head snaps.",
		"THE RAIN: a glowing heart in his chest shows where he is while he's intangible, and takes the colour of his next attack.",
		"THE RAIN: summons twice as many men (6, or 8 in his second phase). All his riflemen are elites.",
		"New enemy: the ELITE soldier. 2x health, 1.1x headshot damage (soldiers take 1.5x), 3-round bursts, tighter aim, harder to flinch or stagger.",
		"Elites replace some soldiers from wave 13 (about 10%), rising to 80% by wave 24.",
		"Cathedral: detail pass. Galleries, loft, stairs and triforium now stand on stone arches and piers; pointed arches and windows throughout.",
		"Cathedral: gallery piers along the aisles add cover on the floor.",
		"Cathedral: new church offices off the south aisle, linking the aisle to the south transept. Its window shows the current storm outside.",
		"Cathedral: the nave chandeliers are solid. A sprinting double jump off the triforium lands you on one.",
		"Penthouse: three new rooms, each a shortcut: a butler's pantry (kitchen to corridor), a dressing room (bedroom to gallery), a bar (media room to foyer).",
		"Penthouse: the weather now follows the run's storm: dry at first, then rain, then lightning as bosses fall.",
		"Mire: soldiers now walk up and down the walkway stairs instead of getting stuck on them.",
		"Ammo pickups: the gun in your hands gets half its share, every other gun gets its full share. Holding the pistol, every gun gets full.",
		"New sounds for ammo and medkit pickups, kills, and the SMG reload.",
		"Every remaining 8-bit sound replaced: hit and headshot markers, shop picks, using a medkit, AEGIS (now a ricochet), the warden's grenade fuse, the drone's lock-on, the heartbeat, the tube launch, and every gun's reload clicks.",
		"The marksman now works his rifle's bolt as he takes aim (it was a low tone).",
		"Artillery men have their own look: a broad-brimmed helmet, ear defenders, glowing round goggles, a tan leather blast apron, and a rack of mortar bombs on the back.",
		"A cleared map now reads HOSTILES PACIFIED (it was AREA CLEARED).",
		"Death screen: SITUATION UNSALVAGEABLE, \"DAYBREAK FELL ON WAVE 07\".",
		"Pause menu: SOUND on/off. It is saved, as is the title screen's.",
		"Patch notes rewritten to be shorter.",
	]],
	["15 NOV 2026", "WHITEOUT", [
		"Homestead: the storm is now a blizzard that worsens with each boss beaten, from light snow to whiteout.",
		"Homestead: snow cuts visibility and frost builds at the screen edges while you're outdoors; both clear under cover.",
		"Homestead: map is about 20% smaller.",
		"Mire: the walkways are one continuous raised road 5 m above the swamp, with stairs down at every platform.",
		"Cathedral: new third level (the triforium) above the galleries, reached by stairs from the galleries.",
		"LMG: new reload animation.",
		"Pistol: new reload animation.",
		"THE HOST: new model for the spine it raises the dead with.",
		"New ammo and medkit pickup models.",
		"Ammo pickups give 15% less.",
		"Soldiers no longer stand stuck when they meet head-on in narrow spots.",
		"Shop: leaving without picking anything now takes holding E.",
		"No impact sound on a new game's first landing.",
		"Stronghold: flags and banners removed.",
		"Breakable walls removed.",
		"Debug deploy: shows a picks budget for the loadout against the wave.",
	]],
	["14 NOV 2026", "THE AUDITORIUM", [
		"New map: THE AUDITORIUM, Wynard's arena (wave 10).",
		"Wynard: intro scene, faster, better tracking, no longer lunges into ledges, war cry at half health.",
		"Wynard's reinforcements spawn closer.",
		"The Bad Man's reinforcements arrive 15% faster.",
		"Behemoth: its final beam now tracks you for 4 s. Sprint to outrun it, or break line of sight.",
		"ENDLESS mode and its perks removed.",
		"Debug console (~): noclip, wallhacks.",
		"ADRENALINE stacks carry between waves; their timer shows over your health.",
		"Unequipped guns get half ammo from pickups.",
		"Rooftops: shelter added to most roofs.",
		"Soldiers no longer get stuck under the Rooftops' stairs and water towers.",
		"Drones no longer get trapped under Shoreline's hills.",
		"Rain only falls in the open, never under cover.",
		"Wave counter reads \"WAVE 07\" (no \"OF 25\").",
		"Patch notes added to the title screen.",
	]],
	["13 NOV 2026", "THE BRIEFING", [
		"Magdelaine's briefing plays first, over black.",
		"Bodies react to the killing blow: knocked back, legs taken out, thrown by blasts.",
		"ADRENALINE: lasts 30 / 45 / 90 s at I / II / III. I and II are 40% stronger; III no longer refreshes on kills but is stronger per stack.",
		"The Bad Man is always in the Penthouse, the Behemoth always on the Rooftops.",
		"Behemoth: first two phases have 20% less health.",
		"Soldiers no longer get stuck in the Catacombs and the Cathedral.",
	]],
]

const INK := Color(0.86, 0.88, 0.92)
const GOLD := Color(0.86, 0.8, 0.62)

# The notes as a panel over the menu's right-hand side: a scrolling column of
# batches, newest at the top, and CLOSE (or PATCH NOTES again) to put it away.
static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	Build.props(p, {
		anchor_left = 0.5, anchor_right = 0.95, anchor_top = 0.08, anchor_bottom = 0.92, visible = false,
	})
	var sb := StyleBoxFlat.new()
	Build.props(sb, {
		bg_color = Color(0.03, 0.035, 0.05, 0.94), border_color = Color(GOLD, 0.45), border_width_left = 2,
		content_margin_left = 30.0, content_margin_right = 26.0, content_margin_top = 22.0, content_margin_bottom = 18.0,
	})
	p.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)
	vb.add_child(Hud.label("PATCH NOTES", 30, INK, Hud.display(6)))
	var scroll := ScrollContainer.new()
	Build.props(scroll, {
		horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED, size_flags_vertical = Control.SIZE_EXPAND_FILL,
	})
	vb.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	scroll.add_child(col)
	for n: Array in NOTES:
		var head := Hud.label("%s    %s" % [n[0], n[1]], 15, GOLD, Hud.caption(5))
		col.add_child(head)
		col.add_child(Hud.rule(380.0, Color(GOLD, 0.25)))
		for line: String in n[2]:
			var l := Hud.label("·  " + line, 15, INK, Hud.caption(1))
			Build.props(l, {autowrap_mode = TextServer.AUTOWRAP_WORD_SMART, size_flags_horizontal = Control.SIZE_EXPAND_FILL})
			col.add_child(l)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0.0, 14.0)
		col.add_child(gap)
	var close := Button.new()
	Build.props(close, {text = "CLOSE", flat = true, focus_mode = Control.FOCUS_NONE, size_flags_horizontal = Control.SIZE_SHRINK_END})
	close.add_theme_font_override("font", Hud.display(3))
	close.add_theme_font_size_override("font_size", 18)
	close.add_theme_color_override("font_color", Color(0.78, 0.8, 0.84))
	close.add_theme_color_override("font_hover_color", Color(1.0, 0.78, 0.42))
	close.pressed.connect(func() -> void: p.visible = false)
	vb.add_child(close)
	return p
