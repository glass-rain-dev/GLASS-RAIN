extends Node
# Procedural score: one distinct looping track per destination, synthesized once
# into an AudioStreamWAV. `track` is the level id, set by main before add_child.
#
#  0 fort       ESCALADE     160 BPM  D minor   assault drums, muted fifths and a climbing horn call
#  1 catacombs  OSSUARY      130 BPM  E phrygian down the warren: bones, monks, the bell, rain over the yard
#  2 rooftops   NEON SPRINT  145 BPM  B minor   anthemic supersaw skyline chase
#  4 homestead  WHITEOUT     150 BPM  D minor   a war in a blizzard: the FM-bell cascade over driven bass and war drums
#  6 penthouse  GLASS RAIN   138 BPM  A minor   the title track: a snow globe in a storm, a fight inside
#  8 shoreline  BEACHHEAD    108 BPM  F minor   a cold landing ground: the sea, a bell buoy, low strings, war drums, a falling horn
#  3 shop       RESPITE       92 BPM  A minor   warm lo-fi breather between fights
# -1 menu       THE GATE     100 BPM  A minor   brooding swells before the run
# 11 bad man    HUSH          88 BPM  A minor   a Game Boy lullaby gone wrong (his, not the map's)
# 12 wynard     BLADE OF VICTORY  92 BPM  D minor   hybrid trailer score: strings, choir, war drums, his horn theme
# 13 wynard     (rallied)    124 BPM  D minor   the same, stimmed: doubled up, the theme an octave higher
# 14 behemoth   IRON SKY     100 BPM  C minor   a war machine overhead: engine pulse, march, brass, siren, its falling horn theme
# 15 behemoth   (last stand) 132 BPM  C minor   the same, burning: engine in sixteenths, the theme an octave up
# 16 the rain   DELUGE        92 BPM  A minor   GLASS RAIN drowned: slowed, an octave down, the box warped, a horn in the storm
# 17 the rain   (upward)     152 BPM  A minor   the same, risen: violent, in its own register, the storm played backwards
# 18 cutscenes  (no title)    free     D         foreboding: a beating drone, a semitone choir, a far toll, a heartbeat
# 21 breachsite NOTHING CONTAINED  80 BPM  C minor  a shaft's hum, its air, a dead alarm, steel struck below
#
# All combat tracks escalate across four 4-bar sections, then loop.
const Build = preload("res://scripts/build.gd")

const RATE := 22050

# Composed tracks are cached for the whole session (maps repeat within a run, so
# each track is only ever synthesized once). Synthesis runs on a worker: the
# track this level needs goes first, then the warmer keeps going through every
# track not yet cached, so by the time a run reaches a later map its score is
# already there. The composing happens on a detached instance of this script
# that outlives level nodes, so a level change never has to wait on a half-
# composed track (the old per-level thread was joined in _exit_tree, which
# froze the transition for as long as the track had left to render).
static var _cache: Dictionary = {}
static var _composer: Node          # the detached instance the worker runs on
static var _queue: Array = []       # track ids still to compose, in order
static var _busy_id := 99           # the id composing right now (99: none)
static var _task := -1
static var _abort := false          # set at quit so a long render bails out
static var _waiting: Array = []      # the live music nodes waiting on a track to compose (a cutscene's can wait alongside the level's)
const ALL_TRACKS := [-1, 0, 1, 2, 3, 4, 6, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]

# Every track at once behind the title's LOADING card (warm_all, 2026-12-09,
# asked for: what would be warmed in play warmed there instead). One at a time
# they take about a minute on this laptop; spread over the worker pool, about
# as long as the slowest (the Cathedral's, 7 s). Each is composed on a
# detached instance of its own, so no two share an _rng; the slowest first.
const SLOWEST := [9, 1, 26, 20, 28, 19, 16, 22, 24, 17, 15, 6, 13, 4]
static var _batch_task := -1
static var _batch_ids: Array = []
static var _batch_with: Array = []   # the instance composing each
static var _batch_out: Array = []    # what each came out as, set on its worker
static var _batch_mx := Mutex.new()

var track := 0
var _player: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()   # private, so composing off-thread never races the game's global randf

func _ready() -> void:
	set_process(false)
	if self == _composer:
		return   # the composer sits in the tree only so it can be waited on at quit
	_player = AudioStreamPlayer.new()
	_player.volume_db = _vol_for(track)
	_player.bus = "Master"
	add_child(_player)
	if _cache.has(track):
		_start(_cache[track])
		return
	_waiting.append(self)
	if _batch_task >= 0:
		set_process(true)      # (warm_all's work collected, and this one started, once it is done)
	_queue_first(track)
	_warm_next()

# Waiting on a track warm_all is composing (the title left before it was done):
# its work collected once it is, which starts this one.
func _process(_d: float) -> void:
	if warmed():
		set_process(false)

func _exit_tree() -> void:
	_waiting.erase(self)
	if self == _composer and (_task >= 0 or _batch_task >= 0):
		# quitting with a render in flight: the scripting layer is torn down
		# right after the tree, and a worker still inside GDScript then crashes
		_abort = true
		if _task >= 0:
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
		if _batch_task >= 0:
			WorkerThreadPool.wait_for_group_task_completion(_batch_task)
			_batch_task = -1

# Put `id` at the head of the queue (unless it is already composing) and make
# sure every other uncached track follows it, the cathedral first because it is
# by far the slowest to render.
# Put `id` at the head of the queue, and warm the rest ONLY from a calm screen.
# Rendering a minute of audio saturates a core for seconds; doing that for the
# eleven tracks you are not listening to while a fight is on costs frames. The
# menu and the shop are where a hitch does not matter, so that is where the run
# gets warmed — and entering a map drops whatever is still pending.
static func _queue_first(id: int) -> void:
	if _batch_ids.has(id):
		return                  # (warm_all is on it)
	var calm := id == -1 or id == 3
	if not calm and id != 18:     # (a cutscene's own theme is no new map: it drops nothing)
		_queue.clear()
		for w in _waiting:          # (bar a track something still live is waiting on)
			if is_instance_valid(w) and not w.is_queued_for_deletion() and w.track != id and w.track != _busy_id and not _queue.has(w.track):
				_queue.append(w.track)
	_queue.erase(id)
	if id != _busy_id:
		_queue.push_front(id)
	# THE RAIN breaks and rises mid-fight: his next two themes compose right
	# behind his first, so each is there when he screams
	# (and BEN's second half behind his first)
	for next: int in ([28, 17] if id == 16 else ([31] if id == 30 else [])):
		if not _cache.has(next) and _busy_id != next and not _queue.has(next):
			_queue.append(next)
	if not calm:
		return
	var rest := [18, 9]    # (18 first, so a cutscene is never silent: the story opens on one; then the slow one)
	rest.append_array(ALL_TRACKS)
	for t in rest:
		if not _cache.has(t) and t != _busy_id and not _queue.has(t) and not _batch_ids.has(t):
			_queue.append(t)

# Tracks no list has, for whoever has just asked for them (BEN's: main.gd
# be_ben): composed behind whatever is already waiting.
static func ask(ids: Array) -> void:
	for id: int in ids:
		if not _cache.has(id) and id != _busy_id and not _queue.has(id):
			_queue.append(id)
	_warm_next()

# Every track not yet composed, at once (above). The one the queue's composer
# is on is left to it.
static func warm_all() -> void:
	if _batch_task >= 0:
		return
	var order := SLOWEST.duplicate()
	for t in ALL_TRACKS:
		if not order.has(t):
			order.append(t)
	for t in order:
		if not _cache.has(t) and t != _busy_id:
			_batch_ids.append(t)
			_queue.erase(t)
	if _batch_ids.is_empty():
		return
	if _composer == null:      # (the guard that waits for the work at quit)
		_composer = Node.new()
		_composer.set_script(load("res://scripts/music.gd"))
		(Engine.get_main_loop() as SceneTree).root.call_deferred("add_child", _composer)
	for t in _batch_ids:
		var n := Node.new()
		n.set_script(load("res://scripts/music.gd"))
		_batch_with.append(n)
		_batch_out.append(null)
	# at low priority, about a third of the pool: composing scales badly past a
	# few threads (musicwarm.gd, on 20: 4 threads 21 s, 8 16 s, 16 40 s, low
	# priority 16.6 s; one at a time about a minute). Env MT threads, MP=1 high
	# priority, for the probe.
	var n := int(OS.get_environment("MT")) if OS.get_environment("MT") != "" else -1
	_batch_task = WorkerThreadPool.add_group_task(_batch_one, _batch_ids.size(), n, OS.get_environment("MP") == "1", "music warm")

static func _batch_one(i: int) -> void:
	var m: Node = _batch_with[i]
	(m.get("_rng") as RandomNumberGenerator).randomize()
	var stream = m.call("_compose_for", _batch_ids[i])
	_batch_mx.lock()
	_batch_out[i] = stream
	_batch_mx.unlock()

# Whether warm_all is done (true if it never ran); once it is, its tracks go
# into the cache and anything waiting on one starts.
static func warmed() -> bool:
	if _batch_task < 0:
		return true
	if not WorkerThreadPool.is_group_task_completed(_batch_task):
		return false
	WorkerThreadPool.wait_for_group_task_completion(_batch_task)
	_batch_task = -1
	for i in _batch_ids.size():
		var stream = _batch_out[i]
		if stream != null:
			_cache[_batch_ids[i]] = stream
			for w in _waiting.duplicate():
				if is_instance_valid(w) and w.track == _batch_ids[i] and w.is_inside_tree():
					w._start(stream)
					_waiting.erase(w)
		(_batch_with[i] as Node).free()
	_batch_ids.clear()
	_batch_with.clear()
	_batch_out.clear()
	_warm_next()
	return true

static func _warm_next() -> void:
	if _busy_id != 99:
		return
	while not _queue.is_empty() and (_cache.has(_queue[0]) or _batch_ids.has(_queue[0])):
		_queue.pop_front()
	if _queue.is_empty():
		return
	if _composer == null:
		_composer = Node.new()
		_composer.set_script(load("res://scripts/music.gd"))
		(Engine.get_main_loop() as SceneTree).root.call_deferred("add_child", _composer)
	_busy_id = _queue.pop_front()
	_task = WorkerThreadPool.add_task(Callable(_composer, "_warm_compose").bind(_busy_id))

func _warm_compose(id: int) -> void:
	_rng.randomize()
	var stream := _compose_for(id)
	call_deferred("_warm_done", id, stream)

func _warm_done(id: int, stream: AudioStreamWAV) -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if stream == null:
		return   # abandoned at quit
	_cache[id] = stream
	_busy_id = 99
	for w in _waiting.duplicate():
		if not is_instance_valid(w):
			_waiting.erase(w)
		elif w.track == id and w.is_inside_tree():
			w._start(stream)
			_waiting.erase(w)
	_warm_next()

func _start(stream: AudioStreamWAV) -> void:
	if _player == null:
		return
	_player.stream = stream
	_player.play()
	_player.stream_paused = not can_process()   # (ready while the game is paused, under a cutscene: it waits for the game)

func _compose_for(id: int) -> AudioStreamWAV:
	match id:
		-1: return _compose_menu()
		1: return _compose_catacombs()
		2: return _compose_rooftops()
		3: return _compose_shop()
		4: return _compose_homestead()
		6: return _compose_penthouse()
		8: return _compose_beach()
		9: return _compose_cathedral()
		10: return _compose_mire()
		11: return _compose_badman()
		23: return _compose_badman(true)
		12: return _compose_wynard(false)
		13: return _compose_wynard(true)
		14: return _compose_behemoth(false)
		15: return _compose_behemoth(true)
		16: return _compose_rain(false)
		17: return _compose_rain(true)
		28: return _compose_rain_gale()
		18: return _compose_cutscene()
		19: return _compose_host(false)
		20: return _compose_host(true)
		21: return _compose_breach()
		22: return _compose_city()
		24: return _compose_fallback()
		25: return _compose_host_frantic()
		26: return _compose_emplacement()
		27: return _compose_dam()
		29: return _compose_slum()
		30: return _compose_ben(false)
		31: return _compose_ben(true)
		_: return _compose_fort()

# The Dam. Two interlocking lines across the gorge. A low D pedal,
# strings in 3+3+2 and their answer a bar later on the other bank.
func _compose_dam() -> AudioStreamWAV:
	var step := 60.0 / 96.0 / 2.0
	var bar := 8.0 * step
	var n := int(24 * bar * RATE)
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	var wet := PackedFloat32Array()
	left.resize(n)
	right.resize(n)
	wet.resize(n)
	var drums := _drum(1.0)
	var pulse := _wyn_bass(36.708, step * 2.8)
	var pads := {}
	var bows := {}
	var bells := {}
	var motif := [12, 19, 20, 15, 14, 12, 10, 7]
	var chords := [[146.83,220.0,293.66], [116.54,174.61,261.63], [98.0,146.83,220.0], [110.0,164.81,233.08]]
	for i in 24:
		var t := bar*i
		var chord := (i / 2) % 4
		if i % 2 == 0:
			if not pads.has(chord):
				pads[chord] = _wyn_pad(chords[chord],bar*2)
			_lay(left,right,wet,pads[chord],int(t*RATE),0.17,0.0,0.73)
		for k in [0,3,6]:
			var at := int((t+k*step)*RATE)
			_lay(left,right,wet,pulse,at,0.38 if k == 0 else 0.22,0.0,0.08)
			if i >= 4 and i < 22:
				_lay(left,right,wet,drums,at,0.34 if k == 0 else 0.16,-0.12,0.43)
		for j in 8:
			var at := int((t+j*step)*RATE)
			var beat := j in [0,3,6]
			if not beat and (i < 8 or i >= 22):
				continue
			var semi: int = motif[(j if i%2 == 0 else 7-j)]
			var hz := 73.416 * pow(2.0,semi/12.0)
			if not bows.has(semi):
				bows[semi] = _em_string(hz,0.68)
				bells[semi] = _wyn_pluck(hz*2)
			var pan := -0.48 if i%2 == 0 else 0.48
			_lay(left,right,wet,bows[semi],at,0.19 if beat else 0.083,pan,0.45)
			if i >= 8 and i < 22 and (beat or i >= 16):
				_lay(left,right,wet,bells[semi],at+int(1.5*step*RATE),0.114,-pan,0.72)
	var echo := _reverb(wet,3.4,0.42)
	var peak := 0.001
	for i in n:
		left[i] += echo[i]*0.21
		right[i] += echo[(i+int(RATE*0.019))%n]*0.21
		peak = maxf(peak,maxf(absf(left[i]),absf(right[i])))
	for i in n:
		left[i] *= 0.89/peak
		right[i] *= 0.89/peak
	return _wav_loop_stereo(left,right)

# --------------------------------------------------------------- 29 · ANTHILL
# The slums' (main.gd level 19): 132 BPM in E minor with its second flattened,
# all of it struck on what is lying about. The beat is baile funk's, broken
# over the bar (3+3+..), on oil drums, tins and a blown speaker; the tune is a
# wire strung on a stick with a gourd at the end of it, two notes a tone apart
# and a buzz between them. Under it low strings that never settle.
#
#   bars 0-3    the wire, a shaker, an oil drum a long way off
#   bars 4-7    the beat comes in under it, and the bass
#   bars 8-15   all of the beat
#   bars 16-23  the strings on the off beats, the plucked line
#   bars 24-27  it drops away: the wire low, the pad, a roll building on the tins
#   bars 28-35  everything, the strings an octave up
func _compose_slum() -> AudioStreamWAV:
	var step := 60.0 / 132.0 / 4.0
	var bars := 36
	var n := int(bars * 16 * step * RATE)
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	var wet := PackedFloat32Array()
	left.resize(n)
	right.resize(n)
	wet.resize(n)
	var e2 := 82.407
	# the wire: open, and with the stone pressed to it; low, and the buzz of it half pressed
	var wire := {
		"o": _slum_wire(e2 * 2.0, 0.0, 1.1), "p": _slum_wire(e2 * 2.0 * pow(2.0, 1.0 / 12.0), 0.1, 0.9), "x": _slum_wire(e2 * 2.0 * 1.03, 1.0, 0.16),
		"h": _slum_wire(e2 * 2.0 * pow(2.0, 3.0 / 12.0), 0.15, 0.8), "l": _slum_wire(e2, 0.0, 1.5),
	}
	var lines := [
		"x.x.o..p..x.o...", "x.x.p..o..x.xx..", "x.x.o..p..x.h...", "x.xxp..o....xx.x",
	]
	var drum := [_slum_barrel(1.0), _slum_barrel(1.24), _slum_barrel(1.56)]
	var tin := [_slum_tin(1.0), _slum_tin(1.33), _slum_tin(0.74), _slum_tin(1.71)]
	var shake := [_slum_shake(0.05), _slum_shake(0.1)]
	var slap := _slum_slap()
	var kick := _kick_cata()
	var crash := _crash()
	for hit: PackedFloat32Array in [kick, crash]:      # (half a millisecond of attack, or it clicks)
		for i in 14:
			hit[i] *= smoothstep(0.0, 14.0, float(i))
	# the beat, two bars turning about: the low drum, the slap, and what fills it
	var low := ["x......x..x.....", "x.......x.x...x."]
	var high := ["...x..x.....x...", "...x..x....xx..."]
	var fill := ["..............t.", ".........t......", ".....t........t.", "..t......t..t.tt"]
	# semitones over E, a bar each, four bars about: E, E, F, and down through G to F sharp
	var roots := [0, 0, 1, -2]
	var subs := {}
	var pads := {}
	var bows := {}
	var picks := {}
	for r: int in roots:
		var f := e2 * 0.5 * pow(2.0, r / 12.0)
		if not subs.has(r):
			subs[r] = [_slum_sub(f, step * 5.5, 1.0), _slum_sub(f, step * 3.0, 1.0), _slum_sub(f * 1.4983, step * 3.4, 0.6674)]
			pads[r] = _wyn_pad([f * 2.0, f * 2.9966, f * 4.0 * pow(2.0, (3.0 if r != 1 else 4.0) / 12.0)], 15.0 * step)
	for bar in bars:
		var at := func(k: float) -> int: return roundi((float(bar) * 16.0 + k) * step * RATE)
		var turn := bar % 4
		var root: int = roots[turn]
		var beat := (bar >= 4 and bar < 24) or bar >= 28
		var full := (bar >= 8 and bar < 24) or bar >= 28
		var last := bar >= 28
		# ---- the wire ----
		var line: String = lines[turn]
		for k in 16:
			var c := line[k]
			if c == ".":
				continue
			var g := 0.5 if not full else 0.52
			if c == "x":
				g *= 0.62
			_lay(left, right, wet, wire["l" if bar >= 24 and bar < 28 and c == "o" else c], at.call(k), g * _rng.randf_range(0.9, 1.06), -0.16, 0.42)
		# ---- the shaker, a hair behind on the off ones ----
		for k in 16:
			if bar >= 24 and bar < 27 and k % 4 != 2:
				continue
			var hard := k % 4 == 2
			_lay(left, right, wet, shake[1 if hard else 0], at.call(k + (0.12 if k % 2 == 1 else 0.0)), (0.2 if hard else 0.095) * (1.2 if last else 1.0), 0.42, 0.18)
		# ---- a drum a long way off, before the beat ----
		if not beat:
			_lay(left, right, wet, drum[0], at.call(0), 0.2, 0.3, 1.6)
			if turn == 3 and bar < 24:
				for k in [10, 12, 14]:
					_lay(left, right, wet, drum[1], at.call(k), 0.1 + 0.02 * k, 0.1, 1.0)
		# ---- the beat ----
		if beat:
			for k in 16:
				if low[bar % 2][k] == "x":
					_lay(left, right, wet, kick, at.call(k), 0.36, 0.0, 0.05)
					_lay(left, right, wet, drum[0], at.call(k), 0.24, -0.08, 0.2)
				if high[bar % 2][k] == "x":
					_lay(left, right, wet, slap, at.call(k), 0.56 if full else 0.32, 0.07, 0.24)
					_lay(left, right, wet, drum[2 if k == 6 else 1], at.call(k), 0.3, 0.3 if k == 3 else -0.3, 0.24)
				if full and fill[turn][k] == "t":
					_lay(left, right, wet, tin[(bar + k) % 4], at.call(k), 0.3, -0.55 if k % 3 == 0 else 0.6, 0.4)
				if last and k % 2 == 1 and _rng.randf() < 0.4:
					_lay(left, right, wet, tin[3], at.call(k), 0.12, 0.65, 0.3)
			# the bass goes with the low drum, and slides down into the turn
			var hits := [0, 7, 10] if bar % 2 == 0 else [0, 8, 10, 14]
			for h in hits.size():
				var s: PackedFloat32Array = subs[root][0 if h == 0 else 1]
				if turn == 3 and h == hits.size() - 1:
					s = subs[root][2]
				_lay(left, right, wet, s, at.call(hits[h]), 0.3 if full else 0.22, 0.0, 0.02)
		# ---- the roll, before each new part ----
		if bar in [7, 15, 23]:
			for k in [8, 10, 12, 13, 14, 15]:
				_lay(left, right, wet, drum[(k + bar) % 3], at.call(k), 0.12 + 0.014 * k, 0.5 - 0.066 * k, 0.4)
		if bar == 27:
			for k in 16:
				_lay(left, right, wet, tin[k % 4], at.call(k), 0.07 + 0.017 * k, -0.6 + 0.08 * k, 0.4)
				if k >= 8:
					_lay(left, right, wet, drum[k % 3], at.call(k), 0.1 + 0.016 * k, 0.4 - 0.05 * k, 0.3)
		if bar in [8, 16, 28]:
			_lay(left, right, wet, crash, at.call(0), 0.24, 0.2, 0.5)
		# ---- the pad: always there, hardly ---- 
		if bar >= 2:
			_lay(left, right, wet, pads[root], at.call(-0.6), 0.26 if bar >= 24 and bar < 28 else 0.17, 0.05, 0.6)
		# ---- the strings, off the beat, and the plucked line ----
		if (bar >= 16 and bar < 24) or last:
			var oct := 2.0 if last else 1.0
			for k in [2, 5, 8, 11, 14]:
				var semi: int = root + (7 if k == 8 else (12 if k == 14 else (3 if root != 1 else 4) if k == 11 else 0))
				var hz := e2 * oct * pow(2.0, semi / 12.0)
				var key := semi + int(oct) * 100
				if not bows.has(key):
					bows[key] = _em_string(hz, 0.8)
				_lay(left, right, wet, bows[key], at.call(k), 0.42, -0.4, 0.34)
				if last:
					_lay(left, right, wet, bows[key], at.call(k) + 260, 0.26, 0.55, 0.5)
			var tune := [[0, 12], [3, 15], [6, 13], [10, 12], [13, 7]] if turn % 2 == 0 else [[0, 13], [3, 12], [6, 10], [9, 8], [12, 7], [14, 8]]
			for p: Array in tune:
				if not picks.has(p[1]):
					picks[p[1]] = _wyn_pluck(e2 * 4.0 * pow(2.0, float(p[1]) / 12.0) * 0.5)
				_lay(left, right, wet, picks[p[1]], at.call(p[0]), 0.32 if last else 0.26, 0.4, 0.7)
	var echo := _reverb(wet, 1.5, 0.38)
	var peak := 0.001
	for i in n:
		# a little too loud for the speaker it is coming out of
		left[i] = tanh((left[i] + echo[i] * 0.24) * 1.15)
		right[i] = tanh((right[i] + echo[(i + 317) % n] * 0.24) * 1.15)
		peak = maxf(peak, maxf(absf(left[i]), absf(right[i])))
	for i in n:
		left[i] *= 0.89 / peak
		right[i] *= 0.89 / peak
	return _wav_loop_stereo(left, right)

# A steel wire struck with a stick, a gourd at its foot opening and shutting on
# it (`buzz` 1: the stone held loosely against it, so it rattles and is gone).
func _slum_wire(f: float, buzz: float, secs: float) -> PackedFloat32Array:
	var n := int((secs + 0.05) * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var d := float(RATE) / f - 0.5
	var size := int(d) + 2
	var line := PackedFloat32Array()
	line.resize(size)
	# struck near its end: a sharp bump, and its shadow coming back off the end
	for i in size:
		var u := float(i) / d
		line[i] = (exp(-pow((u - 0.13) * 22.0, 2.0)) - exp(-pow((u - 0.87) * 22.0, 2.0))) * 0.9 + _rng.randf_range(-0.22, 0.22) * exp(-u * 3.0)
	var w := 0
	var keep := pow(0.001, 1.0 / (f * secs * (1.0 if buzz < 0.5 else 1.4)))
	var last := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var c1 := 0.0
	var c2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var r := float(w) - d
		if r < 0.0:
			r += float(size)
		var r0 := int(r)
		var fr := r - float(r0)
		var v := line[r0 % size] * (1.0 - fr) + line[(r0 + 1) % size] * fr
		var y := (v + last) * 0.5 * keep
		last = v
		if buzz > 0.0:
			y -= clampf(y - 0.12 / (0.2 + buzz), 0.0, 1.0) * 0.5 * buzz      # (it strikes the stone and comes back short)
		line[w] = y
		w = (w + 1) % size
		# the gourd: two resonances, the lower one sliding up as it opens
		var body := 320.0 + 260.0 * (1.0 - exp(-t * 9.0)) * (0.5 + 0.5 * cos(t * 7.0))
		var k1 := 2.0 * sin(PI * body / RATE)
		b1 += k1 * b2
		b2 += k1 * (v - b1 - 0.24 * b2)
		var k2 := 2.0 * sin(PI * 1180.0 / RATE)
		c1 += k2 * c2
		c2 += k2 * (v - c1 - 0.4 * c2)
		var stick := _rng.randf_range(-1.0, 1.0) * exp(-t * 420.0) * 0.5
		var rattle := _rng.randf_range(-1.0, 1.0) * absf(v) * buzz * 1.4 * exp(-t * 20.0)
		b[i] = (v * 0.42 + b2 * 0.5 + c2 * 0.34 + stick + rattle) * (1.0 - smoothstep(secs - 0.05, secs + 0.05, t))
	return _peak1(b)

# An oil drum struck on its end: a boom with a dent in it, and the steel ringing.
func _slum_barrel(k: float) -> PackedFloat32Array:
	var secs := 0.62
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	var parts := [[173.0, 0.5, 8.0], [291.0, 0.42, 10.0], [422.0, 0.3, 13.0], [668.0, 0.22, 17.0], [1043.0, 0.16, 24.0], [1720.0, 0.1, 34.0]]
	var phs := []
	for p in parts:
		phs.append(_rng.randf() * TAU)
	var ph := 0.0
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += 71.0 * k * (1.0 + 0.7 * exp(-t * 34.0)) / RATE
		var v := sin(TAU * ph) * exp(-t * 9.0) * 1.1
		for j in parts.size():
			v += sin(TAU * float(parts[j][0]) * k * t + float(phs[j])) * float(parts[j][1]) * exp(-t * float(parts[j][2]))
		lp += 0.35 * (_rng.randf_range(-1.0, 1.0) - lp)
		v += lp * exp(-t * 70.0) * 1.1
		b[i] = v * minf(t * 2200.0, 1.0) * minf((secs - t) * 24.0, 1.0)
	return _peak1(b)

# A paint tin, or a hubcap, or a length of gutter.
func _slum_tin(k: float) -> PackedFloat32Array:
	var secs := 0.3
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	var parts := [[612.0, 0.8, 21.0], [1033.0, 0.9, 25.0], [1571.0, 0.7, 30.0], [2468.0, 0.5, 38.0], [3517.0, 0.4, 47.0], [5190.0, 0.22, 60.0]]
	var phs := []
	for p in parts:
		phs.append(_rng.randf() * TAU)
	var x1 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var v := 0.0
		for j in parts.size():
			var f := float(parts[j][0]) * k
			if f < 9800.0:
				v += sin(TAU * f * t + float(phs[j])) * float(parts[j][1]) * exp(-t * float(parts[j][2]))
		var x := _rng.randf_range(-1.0, 1.0)
		v += (x - x1) * 0.5 * exp(-t * 130.0)
		x1 = x
		b[i] = v * minf(t * 3500.0, 1.0) * minf((secs - t) * 30.0, 1.0)
	return _peak1(b)

# Seeds, or gravel, in something woven.
func _slum_shake(secs: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int((secs + 0.03) * RATE))
	var x1 := 0.0
	var x2 := 0.0
	var grain := 0.0
	for i in b.size():
		var t := float(i) / RATE
		if _rng.randf() < 0.09:
			grain = _rng.randf_range(0.4, 1.0)
		grain *= 0.86
		var x := _rng.randf_range(-1.0, 1.0)
		var v := x - 1.2 * x1 + 0.5 * x2
		x2 = x1
		x1 = x
		b[i] = v * (0.35 + grain) * smoothstep(0.0, secs * 0.35, t) * exp(-maxf(0.0, t - secs * 0.35) * 3.4 / secs) * minf((secs + 0.03 - t) * 90.0, 1.0)
	return _peak1(b)

# The slap: a hand on a drum's skin, a sheet of iron under it.
func _slum_slap() -> PackedFloat32Array:
	var secs := 0.24
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	var ph := 0.0
	var lp := 0.0
	var bp := 0.0
	var bv := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += (238.0 + 190.0 * exp(-t * 60.0)) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lp += 0.5 * (x - lp)
		var k := 2.0 * sin(PI * 1750.0 / RATE)
		bv += k * bp
		bp += k * (x - bv - 0.5 * bp)
		# three hands not quite together
		var hands := exp(-t * 46.0) + 0.6 * exp(-absf(t - 0.011) * 160.0) + 0.45 * exp(-absf(t - 0.021) * 150.0)
		b[i] = (sin(TAU * ph) * exp(-t * 24.0) * 0.7 + bp * hands * 0.7 + (x - lp) * exp(-t * 38.0) * 0.2) * minf(t * 3000.0, 1.0) * minf((secs - t) * 40.0, 1.0)
	return _peak1(b)

# The bass, out of a speaker with a torn cone: a sine driven until it squares,
# sliding to `to` of itself by its end.
func _slum_sub(f: float, secs: float, to: float) -> PackedFloat32Array:
	var n := int((secs + 0.05) * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	var lp := 0.0
	var hp := 0.0
	for i in n:
		var t := float(i) / RATE
		var g := lerpf(1.0, to, smoothstep(secs * 0.25, secs * 0.8, t)) * (1.0 + 0.5 * exp(-t * 60.0))
		ph += f * g / RATE
		ph -= floorf(ph)
		var s := sin(TAU * ph)
		var torn := tanh(s * 4.2) + 0.28 * sin(TAU * ph * 3.0 + 0.6) * absf(s)
		lp += 0.3 * (torn - lp)
		hp += 0.03 * (lp - hp)
		b[i] = (s * 0.4 + (lp - hp) * 0.9) * minf(t * 260.0, 1.0) * exp(-t * 0.9 / maxf(secs, 0.1)) * (1.0 - smoothstep(secs - 0.03, secs + 0.05, t))
	return _peak1(b)

func _vol_for(id: int) -> float:
	match id:
		-1: return -12.0
		3: return -13.5
		9: return -8.5
		11, 23: return -10.5     # thin pulse waves read loud; this sits under the scream
		22: return -12.5     # (the march is 3 dB hotter than the other maps' themes)
		0, 26, 27, 29: return -11.5  # (2 dB hotter, as the Homestead's)
		4: return -11.5      # (the remix of 2026-11-29 runs 2 dB hotter than the other maps' themes)
		18: return -13.0     # (under the talking)
		19, 20: return -11.0     # (the lullaby runs a little hot)
		25: return -12.0     # (its frantic remix, hotter still)
		28: return -10.2     # (a little hotter than his other two)
		30: return -9.0       # (BEN's: his tape is quieter than the Bad Man's box...
		31: return -10.5      # ...and his gallop is not)
		_: return -9.5

func _saw(ph: float) -> float:
	return 2.0 * fposmod(ph, 1.0) - 1.0

func _sqr(ph: float, duty := 0.5) -> float:
	return 1.0 if fposmod(ph, 1.0) < duty else -1.0

# ----------------------------------------------------------- 0 · ESCALADE
# D minor, 160 BPM. The same three accents (3+3+2 eighths) pass from the
# battering drums to the low strings and finally to the horns above them.
# Forty bars: approach, first charge, the gate, the climb, the last push.
func _compose_fort() -> AudioStreamWAV:
	var step := 60.0 / 160.0 / 4.0
	var n := int(40 * 16 * step * RATE)
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	var wet := PackedFloat32Array()
	left.resize(n)
	right.resize(n)
	wet.resize(n)
	var kick := _kick_cata()
	var snare := _snare_cata()
	var drum := _drum(1.0)
	var hats := [_hat_cata(0.051), _hat_cata(0.09), _hat_cata(0.235)]
	var toms := [_tom_cata(156), _tom_cata(117), _tom_cata(87)]
	var crash := _crash()
	var iron := _clank()
	# Give each drum transient half a millisecond of attack, including
	# the stacked kick and crash right on the loop boundary.
	for hit: PackedFloat32Array in [kick, drum, snare, crash] + hats + toms:
		for i in 11:
			hit[i] *= smoothstep(0.0,11.0,float(i))
	var strings := {}
	var bass := {}
	var chug := {}
	var horns := {}
	var chimes := {}
	var choir := {}
	# Close voicings above the bass. Keep D in the choir over E-flat.
	var voicings := {
		0: [146.83,220.0,349.23], -4: [174.61,233.08,293.66],
		-2: [196.0,261.63,329.63], 1: [155.56,233.08,293.66],
		-5: [164.81,220.0,277.18],
	}
	# Semitones from D. A low pedal under the first four bars, then the
	# flattened second before the dominant at each eight-bar turnaround.
	var roots := [
		0,0,0,0,-4,-2,1,-5,  0,0,-4,-2,0,-4,1,-5,
		0,0,1,0,-4,-2,1,-5,  -4,-2,0,0,-4,-2,1,-5,
		0,0,-4,-2,0,-4,1,-5,
	]
	# Horn calls: onset and length in sixteenths, note above D3.
	var call := [
		[[0,5,0],[6,5,7],[12,3,10]], [[0,10,12],[11,3,10],[14,2,7]],
		[[0,6,8],[6,6,5],[12,4,3]], [[0,9,10],[10,3,7],[13,3,5]],
		[[0,5,3],[6,5,7],[12,4,12]], [[0,9,15],[10,6,12]],
		[[0,6,13],[6,6,10],[12,4,8]], [[0,7,7],[8,3,4],[12,3,-1]],
	]
	var march := [[0,3,6,8,10,12], [0,2,6,9,12,14], [0,3,6,8,11,14], [0,6,8,10,12,15]]
	for bar in 40:
		var phrase := bar % 8
		var root: int = roots[bar]
		var gate := bar >= 16 and bar < 20
		var charge := (bar >= 8 and bar < 16) or bar >= 32
		var build := bar >= 20 and bar < 32
		var at := roundi(bar * 16 * step * RATE)
		if not bass.has(root):
			var pitch := 73.416 * pow(2.0, root / 12.0)
			chug[root] = _fort_chug(pitch)
			bass[root] = _wyn_bass(pitch * 0.5, 5.6 * step)
			choir[root] = _wyn_pad(voicings[root],13.0*step)
		if not gate:
			_lay(left,right,wet,choir[root],at-1820,0.245 if bar >= 32 else 0.17,0.14,0.66)
		if phrase == 0 or bar in [4,20,28]:
			_lay(left,right,wet,crash,at,0.27,-0.31,0.47)
		if phrase in [0,4] or gate:
			_lay(left,right,wet,iron,at,0.12,0.37,0.72)
		for k in 16:
			var t := roundi((bar * 16 + k) * step * RATE)
			var accent := k in [0,6,12]
			var fill := phrase == 7 and k >= 10
			if bar == 39 and k >= 13:
				break   # a breath before the downbeat comes round again
			if accent:
				_lay(left,right,wet,drum,t,0.43 if gate else 0.26,-0.1,0.31)
				_lay(left,right,wet,bass[root],t,0.31,0.0,0.02)
			var pickup := bar % 4 == 3 and k in [7,14]
			if (k in march[bar % 4] or pickup) and (not gate or accent or k == 8):
				_lay(left,right,wet,kick,t,0.63 if accent else 0.45,0.0,0.05)
			if k == 12 or (k == 4 and not gate):
				_lay(left,right,wet,snare,t,0.55,0.06,0.31)
				_lay(left,right,wet,toms[0],t+136,0.17,-0.22,0.25)
			elif (k == 3 or k == 11) and bar % 2 == 1:
				_lay(left,right,wet,snare,t+74,0.13,-0.29,0.2)
			if fill or (k in [7,10,14] and (gate or bar % 4 == 3)):
				_lay(left,right,wet,toms[clampi((k-10)/2,0,2)],t,0.36,(k-12)*0.13,0.32)
			if (fill or (bar % 4 == 3 and k >= 14)) and not (bar == 39 and k >= 12):
				_lay(left,right,wet,snare,t+roundi(step*RATE*0.5),0.11+0.026*(k-10),-0.2,0.16)
			if not gate and (k % 2 == 0 or (k % 4 == 3 and (charge or build))):
				var open := k == 14 or (k == 6 and bar % 2 == 1)
				_lay(left,right,wet,hats[2 if open else (k/2)%2],t,0.17 if open else 0.104,0.38,0.13)
			# Tight double-tracked downstrokes with a gap for the backbeat.
			if accent or (not gate and k in [2,3,8,10,14]) or (charge and k == 11):
				var level := 0.34 if accent else 0.195
				_lay(left,right,wet,chug[root],t,level,-0.56,0.07)
				_lay(left,right,wet,chug[root],t+191,level*0.88,0.56,0.09)
			if not gate and (k%2 == 0 or (build and bar >= 28)):
				var figure := [0,7,12,7,0,12,7,12]
				var note: int = root + figure[(k/2)%8] + (12 if k%2 else 0)
				if not strings.has(note):
					strings[note] = _em_string(146.832*pow(2.0,note/12.0),0.8)
				_lay(left,right,wet,strings[note],t,0.18 if accent else 0.102,-0.38 if k%4==0 else 0.27,0.26)
		# First a distant answer, then the full climbing line. At the gate
		# the horns fall back to short stabs. Glass doubles the final charge.
		if charge or gate or bar in [0,1,4,5,6,7,20,21,22,23,24,25,28,29,30,31]:
			for cue: Array in call[phrase]:
				var offset: int = cue[0]
				if not charge and offset != 0:
					continue
				var note: int = cue[2] if charge else root + (7 if build else 0)
				var duration: int = cue[1] if charge else (5 if gate else 11)
				var key := Vector2i(note,duration)
				var hz := 146.832*pow(2.0,note/12.0)
				if not horns.has(key):
					horns[key] = _wyn_horn(hz,duration*step)
				var t := at+roundi(offset*step*RATE)
				_lay(left,right,wet,horns[key],t,0.34 if charge else 0.23,0.04,0.41)
				if bar >= 32:
					if not chimes.has(note):
						chimes[note] = _glass(hz*2.0,0.71)
					_lay(left,right,wet,chimes[note],t,0.105,-0.25,0.63)
					_lay(left,right,wet,chimes[note],t+roundi(step*3*RATE),0.044,0.4,0.41)
	# A short stone tail around the drums and brass. Keep the sub dry.
	# Prime the reverb with the last two seconds so its tail crosses the loop.
	var send := wet.slice(n - 2 * RATE)
	send.append_array(wet)
	var room := _reverb(send,1.85,0.48).slice(2 * RATE)
	var peak := 0.001
	for i in n:
		left[i] = tanh((left[i]+room[i]*0.19)*1.36)
		right[i] = tanh((right[i]+room[(i+337)%n]*0.19)*1.36)
		peak = maxf(peak,maxf(absf(left[i]),absf(right[i])))
	for i in n:
		left[i] *= 0.91/peak
		right[i] *= 0.91/peak
	return _wav_loop_stereo(left,right)

# A muted fifth. The pitch drops into tune under the pick and the filter
# closes before the next sixteenth, leaving the low string ringing.
func _fort_chug(f: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE*0.205))
	var low := 0.0
	var smooth := 0.0
	var dc := 0.0
	for i in b.size():
		var t := i / float(RATE)
		var bite := exp(-t*33.0)
		var ph := f*t+0.09*(1.0-bite)
		var pick := _rng.randf_range(-1.0,1.0)*exp(-t*164.0)
		var x := _saw(ph)*0.78 + _saw(ph*1.4983+0.37)*0.57 + sin(TAU*ph*2.003)*0.31
		low += (0.19+bite*0.48)*(x+pick*0.42-low)
		smooth += 0.43*(tanh(3.1*low)-smooth)
		dc += 0.016*(smooth-dc)
		b[i] = (smooth-dc)*minf(1.0,t*650.0)*exp(-t*16.0)*(1.0-smoothstep(0.12,0.20,t))
	return _peak1(b)

# --------------------------------------------------------------- 1 · OSSUARY
# The catacombs: a minute in E phrygian at 130 that follows the warren down,
# four parts of eight bars.
#  DESCENT    water dripping into a long stone echo, a cave wind, the great
#             bell, and the theme on a marimba of bones: GLASS RAIN's lullaby,
#             its rhythm and its falling line, turned phrygian. A heartbeat;
#             then a half-time kick and sub, and the monks humming "oo".
#  WARREN     the fight: four to the floor, the old DEEP PRESSURE chug on a
#             growling bass (its b2 stings kept), bones clattering in 16ths, a
#             snare that rings off down the tunnels, an iron clank, the monks
#             on "oh", the theme back on the bones in two octaves.
#  THE YARD   the sky opens: a thunderclap, rain all round, the harmony lifts
#             (C, Dm, Em), the choir opens to "ah" an octave up, and the theme
#             goes to the glass bell, the title track's own voice for the rain.
#  SEPULCHRE  back under, the rain cut off: a doom half-time, the theme at half
#             speed on the bones under the bell, and for the last two bars only
#             the bell, the monks and the water, down into the descent again.
# The drums and every struck thing are rendered once and laid in; the beds
# (bass, choir, wind, rain) run per sample on their own phase accumulators.
func _compose_catacombs() -> AudioStreamWAV:
	var bpm := 130.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var six := beat * 0.25
	var bars := 32
	var bar_n := int(RATE * bar)
	var n := bar_n * bars
	var loop_t := float(n) / RATE
	var L := PackedFloat32Array(); L.resize(n)
	var R := PackedFloat32Array(); R.resize(n)
	var W := PackedFloat32Array(); W.resize(n)          # the send into the cavern's echo

	# ---- harmony, one chord a bar: [bass root, the monks' four voices] ----
	var Em := [82.41, [82.41, 123.47, 164.81, 196.0]]
	var F := [87.31, [87.31, 130.81, 174.61, 220.0]]
	var Am := [55.0, [110.0, 164.81, 220.0, 261.63]]
	var C := [65.41, [130.81, 196.0, 261.63, 329.63]]
	var Dm := [73.42, [146.83, 220.0, 293.66, 349.23]]
	var Eh := [82.41, [164.81, 246.94, 329.63, 392.0]]     # the yard's Em, the choir an octave up
	var OO := [[320.0, 80.0, 1.0], [800.0, 120.0, 0.45], [2400.0, 200.0, 0.1]]
	var OH := [[450.0, 100.0, 1.0], [850.0, 130.0, 0.5], [2500.0, 220.0, 0.13]]
	var roots := PackedFloat32Array(); roots.resize(bars)
	var voice_f := []
	var voice_t := []
	var tabs := {}
	for bi in bars:
		var sec := bi / 8
		var ch: Array = ([C, Dm, Eh, Eh] if sec == 2 else [Em, F, Am, Em])[bi % 4]
		roots[bi] = float(ch[0])
		var vowel: Array = [OO, OH, VOWEL_AH, OO][sec]
		var ts := []
		for f in ch[1]:
			var key := "%d %.2f" % [sec, f]
			if not tabs.has(key):
				tabs[key] = _choir_table(float(f), vowel)
			ts.append(tabs[key])
		voice_f.append(ch[1])
		voice_t.append(ts)

	# ---- the theme: GLASS RAIN's lullaby (E D C C B A | D F E D B G# B, A minor)
	# in E phrygian, B A G G F E | A C B A F D E, [Hz, beats] ----
	var theme := [[493.88, 2.0], [440.0, 1.0], [392.0, 1.0], [392.0, 1.5], [349.23, 0.5], [329.63, 2.0],
		[440.0, 1.0], [523.25, 1.0], [493.88, 1.0], [440.0, 1.0], [349.23, 2.0], [293.66, 1.0], [329.63, 1.0]]
	var bones := {}
	var glass := {}
	# [first bar, octave, gain, pan, on the glass bell, stretch]
	for sm in [[0, 1.0, 0.26, -0.25, false, 1.0], [0, 0.5, 0.12, 0.3, false, 1.0], [4, 0.5, 0.24, -0.3, false, 1.0], [4, 1.0, 0.11, 0.35, false, 1.0],
			[12, 1.0, 0.24, 0.2, false, 1.0], [12, 0.5, 0.18, -0.35, false, 1.0],
			[16, 1.0, 0.23, 0.1, true, 1.0], [16, 0.5, 0.11, -0.4, false, 1.0],
			[20, 1.0, 0.21, -0.1, true, 1.0], [20, 2.0, 0.09, 0.45, true, 1.0],
			[24, 0.5, 0.3, 0.0, false, 2.0]]:
		var b0 := float(sm[0]) * bar
		var acc := 0.0
		for nt in theme:
			var f: float = float(nt[0]) * float(sm[1])
			var key := snappedf(f, 0.01)
			var p := int((b0 + acc * beat) * RATE)
			acc += float(nt[1]) * float(sm[5])
			if bool(sm[4]):
				if not glass.has(key):
					glass[key] = _glass(f, 1.6)
				_lay(L, R, W, glass[key], p, float(sm[2]), float(sm[3]), 0.65)
			else:
				if not bones.has(key):
					bones[key] = _bone_bar(f)
				_lay(L, R, W, bones[key], p, float(sm[2]), float(sm[3]), 0.5)

	# ---- the bones' ostinato: eighths over each chord through the fight (the
	# monks' upper three voices an octave up), creeping in at the end of the
	# descent ----
	for bi in bars:
		var sec := bi / 8
		var every := 0
		var og := 0.0
		if sec == 1 or sec == 2:
			every = 1
			og = 0.16 if sec == 1 else 0.13
		elif sec == 0 and bi % 8 >= 6:
			every = 2
			og = 0.1
		if every == 0:
			continue
		var vs: Array = voice_f[bi]
		var up := 2.0 if sec == 2 else 4.0                     # the music box's register (the yard's chords are an octave up already)
		var tones := [float(vs[1]) * up, float(vs[2]) * up, float(vs[3]) * up]
		for k in range(0, 8, every):
			var f: float = tones[[0, 1, 2, 1, 0, 2, 1, 2][k]]
			var key := snappedf(f, 0.01)
			if not bones.has(key):
				bones[key] = _bone_bar(f)
			_lay(L, R, W, bones[key], bi * bar_n + int(float(k) * beat * 0.5 * RATE), og * (1.15 if k % 2 == 0 else 1.0), 0.45 if k % 2 == 0 else -0.45, 0.35)

	# ---- the bells, and the water ----
	var great := _peak1(_bell(82.41, 9.0, 0.4, 1.0))
	var small := _peak1(_bell(246.94, 4.0, 0.9, 1.0))
	for b in [0, 4, 24, 28]:
		_lay(L, R, W, great, b * bar_n, 0.22, 0.0, 0.5)
	for b in [26, 30]:
		_lay(L, R, W, small, b * bar_n + int(2.0 * beat * RATE), 0.12, 0.3, 0.6)
	var drips := []
	for k in 8:
		drips.append(_droplet(_rng.randf_range(800.0, 2600.0)))
	for k in int(loop_t * 1.4):
		var p := _rng.randi_range(0, n - 1)
		var dsec := (p / bar_n) / 8
		_lay(L, R, W, drips[k % 8], p, _rng.randf_range(0.04, 0.1) * (1.0 if dsec == 0 or dsec == 3 else 0.55), _rng.randf_range(-0.9, 0.9), 0.85)

	# ---- the drums ----
	var kick := _kick_cata()
	var thump := _thump()
	var snare := _snare_cata()
	var hat := _hat_cata(0.035)
	var ohat := _hat_cata(0.22)
	var clacks := [_clack(1650.0), _clack(2100.0), _clack(2600.0)]
	var toms := [_tom_cata(140.0), _tom_cata(105.0), _tom_cata(78.0)]
	var clank := _clank()
	var chains := [_chain(), _chain(), _chain()]
	var crash := _crash()
	var accent := [1.0, 0.35, 0.6, 0.35, 0.85, 0.35, 0.6, 0.5, 1.0, 0.35, 0.6, 0.35, 0.85, 0.5, 0.7, 0.45]
	var kicks := PackedInt32Array()            # every kick, for the bass and the choir to duck under
	var s16n := six * RATE
	for bi in bars:
		var sec := bi / 8
		var sb := bi % 8
		var b0 := bi * bar_n
		var k16: Array = []
		var n16: Array = []
		match sec:
			0:
				if sb >= 4:
					k16 = [0, 6, 10] if sb == 7 else [0, 6]
					n16 = [8]
			1:
				k16 = [0, 4, 8, 12]
				n16 = [4, 12]
			2:
				k16 = [0, 4, 7, 8, 12, 15]
				n16 = [4, 12]
			3:
				if sb < 6:
					k16 = [0, 3, 10]
					n16 = [8]
		if sec == 0 and sb < 4:
			for hb in [0.0, 0.28, 2.0, 2.28]:                   # the heartbeat
				_lay(L, R, W, thump, b0 + int(hb * beat * RATE), 0.42 if fposmod(hb, 1.0) < 0.1 else 0.27, 0.0, 0.15)
		for k in k16:
			var p := b0 + int(float(k) * s16n)
			_lay(L, R, W, kick, p, 0.62 if int(k) % 4 == 0 else 0.46, 0.0, 0.05)
			kicks.append(p)
		for k in n16:
			_lay(L, R, W, snare, b0 + int(float(k) * s16n), 0.4 if sec != 3 else 0.42, 0.0, 0.5 if sec != 3 else 0.8)
		# hats: closed on the off-beats in the warren, open in the yard
		if sec == 1 or sec == 2:
			for k in [2, 6, 10, 14]:
				_lay(L, R, W, ohat if sec == 2 else hat, b0 + int(float(k) * s16n), 0.12 if sec == 2 else 0.11, 0.2 if k % 8 == 2 else -0.2, 0.15)
			if sec == 2:
				for k in [1, 3, 5, 7, 9, 11, 13, 15]:
					_lay(L, R, W, hat, b0 + int(float(k) * s16n), 0.04, -0.3, 0.05)
		# the bones: clattering every 16th through the fight, sparse before it,
		# a rattle into each bar of the sepulchre
		var bone16: Array = []
		var bg := 0.0
		if sec == 1 or sec == 2:
			bone16 = range(16)
			bg = 0.2 if sec == 1 else 0.15
		elif sec == 0 and sb >= 4:
			bone16 = [3, 7, 11, 14]
			bg = 0.08
		elif sec == 3 and sb < 6:
			bone16 = [13, 14, 15] if sb != 3 else [8, 9, 10, 11, 12, 13, 14, 15]
			bg = 0.08
		for k in bone16:
			var ac: float = accent[int(k)] if bone16.size() == 16 else 0.8
			_lay(L, R, W, clacks[(int(k) + bi) % 3], b0 + int(float(k) * s16n), bg * ac, _rng.randf_range(-0.55, 0.55), 0.3)
		# the iron: a clank at the end of every other bar in the fight, on every
		# third beat down in the sepulchre
		if (sec == 1 or sec == 2) and bi % 2 == 1:
			_lay(L, R, W, clank, b0 + int(14.0 * s16n), 0.16, 0.3 if bi % 4 == 1 else -0.3, 0.5)
		if sec == 3 and sb < 6:
			_lay(L, R, W, clank, b0 + int(12.0 * s16n), 0.15, -0.2, 0.7)
		# the chains hung through the crypt, shaken on the last 16th of every beat
		# in the fight, once a bar, slow, in the sepulchre
		if sec == 1 or sec == 2:
			for k in [3, 7, 11, 15]:
				_lay(L, R, W, chains[(int(k) / 4 + bi) % 3], b0 + int(float(k) * s16n), 0.12 if sec == 1 else 0.13, _rng.randf_range(-0.6, 0.6), 0.25)
		elif sec == 3 and sb < 6:
			_lay(L, R, W, chains[bi % 3], b0 + int(4.0 * s16n), 0.08, 0.4, 0.6)
		# toms: tumbling into each part, pulsing under the sepulchre
		if sb == 7 and bi != bars - 1:
			for k in 4:
				_lay(L, R, W, toms[[0, 0, 1, 2][k]], b0 + int(float(12 + k) * s16n), 0.3, [0.4, 0.15, -0.15, -0.4][k], 0.35)
		elif (sec == 1 or sec == 2) and sb == 3:
			_lay(L, R, W, toms[1], b0 + int(14.0 * s16n), 0.26, 0.3, 0.3)
			_lay(L, R, W, toms[2], b0 + int(15.0 * s16n), 0.28, -0.3, 0.3)
		if sec == 3 and sb < 6:
			for k in [6, 14]:
				_lay(L, R, W, toms[2], b0 + int(float(k) * s16n), 0.24, 0.0, 0.5)
		if sb == 0 or (sb == 4 and sec != 0):
			_lay(L, R, W, crash, b0, 0.2 if sec != 3 else 0.24, 0.0, 0.3)

	# ---- the storm over the yard ----
	_lay(L, R, W, _thunder(0.45), 15 * bar_n + int(3.0 * beat * RATE), 0.55, -0.5, 0.15)
	_lay(L, R, W, _crack(), 16 * bar_n - int(0.03 * RATE), 0.8, 0.15, 0.25)
	_lay(L, R, W, _thunder(0.7), 20 * bar_n + int(2.0 * beat * RATE), 0.65, 0.5, 0.15)
	_lay(L, R, W, _thunder(0.5), 23 * bar_n + int(1.0 * beat * RATE), 0.5, -0.3, 0.15)

	# ---- the beds, per sample ----
	const NM := 131071
	var nz := PackedFloat32Array()
	nz.resize(NM + 1)
	for k in NM + 1:
		nz[k] = _rng.randf_range(-1.0, 1.0)
	var semi := PackedFloat32Array()
	for k in 13:
		semi.append(pow(2.0, float(k) / 12.0))
	var riff_e := [0, 0, 12, 0, 1, 0, 12, 0, 0, 3, 0, 1, 12, 0, 1, 0]      # DEEP PRESSURE's chug, b2 stings and all
	var riff_x := [0, 0, 12, 0, 0, 0, 12, 0, 0, 7, 0, 0, 12, 0, 7, 0]
	var vpan := [-0.6, 0.6, -0.25, 0.25]
	var cho := PackedFloat32Array(); cho.resize(8)
	var inv := 1.0 / RATE
	var ph0 := 0.0; var ph1 := 0.0; var subp := 0.0; var blp := 0.0
	var rl := 0.0; var rr := 0.0; var hl := 0.0; var hr := 0.0
	var wa0 := 0.0; var wa1 := 0.0; var wb0 := 0.0; var wb1 := 0.0
	var wca := 0.0; var wcb := 0.0; var wga := 0.0; var wgb := 0.0; var gust := 0.0
	const WR := 0.993
	# the wind's filters warmed on the loop's last stretch first, so its first
	# sample follows on from its last and the seam doesn't click
	for i in range(n - 4096, n):
		if (i & 31) == 0:
			var wc := _cata_wind(float(i) * inv, loop_t, (i / bar_n) / 8, WR)
			wca = wc[0]; wcb = wc[1]; wga = wc[2]; wgb = wc[3]; gust = wc[4]
		var ya0 := nz[(i * 7 + 9001) & NM] * wga + wca * wa0 - WR * WR * wa1
		wa1 = wa0
		wa0 = ya0
		var yb0 := nz[(i * 5 + 71003) & NM] * wgb + wcb * wb0 - WR * WR * wb1
		wb1 = wb0
		wb0 = yb0
	var ki := 0
	var last_k := -1000000
	var beat_s := beat * RATE
	var cur := -1
	var vf: Array = []
	var vt: Array = []
	for i in n:
		if (i & 0xFFFF) == 0 and _abort:
			return null                                    # the game is quitting
		while ki < kicks.size() and kicks[ki] <= i:
			last_k = kicks[ki]
			ki += 1
		var duck := clampf(0.25 + 2.6 * float(i - last_k) / beat_s, 0.0, 1.0)
		var bi := i / bar_n
		if bi != cur:
			cur = bi
			vf = voice_f[bi]
			vt = voice_t[bi]
		var sec := bi / 8
		var sb := bi % 8
		var ib := i - bi * bar_n
		var tb := float(ib) * inv
		var bf := tb / beat
		var k16 := mini(int(bf * 4.0), 15)
		var st := tb - float(k16) * six
		var t := float(i) * inv
		var root: float = roots[bi]
		var c := 0.0
		var cl := 0.0
		var cr := 0.0

		# the bass: a sub under the half-time kick, the growling chug through the
		# fight, long doom notes in the sepulchre
		subp += root * inv
		if subp >= 1.0:
			subp -= 1.0
		if sec == 0 and sb >= 4:
			var e := exp(-float(i - last_k) * inv * 3.0)
			c += sin(TAU * subp) * e * minf(float(i - last_k) * inv * 300.0, 1.0) * 0.3
		elif sec == 1 or sec == 2:
			var off: int = (riff_e if root > 82.0 and root < 83.0 else riff_x)[k16]
			var bhz := root * semi[off]
			ph0 += bhz * 1.007 * inv
			if ph0 >= 1.0:
				ph0 -= 1.0
			ph1 += bhz * 0.993 * inv
			if ph1 >= 1.0:
				ph1 -= 1.0
			var benv := minf(st * 450.0, 1.0) * exp(-st * 9.0) * minf((six - st) * 130.0, 1.0)
			blp += (0.05 + 0.32 * benv) * (ph0 + ph1 - 1.0 - blp)
			c += (blp * 0.75 + sin(TAU * subp) * (0.42 if off == 0 or off == 12 else 0.22)) * benv * duck * 0.18
		elif sec == 3 and sb < 6:
			var ns := 0 if k16 < 10 else 10
			var ne := 10 if k16 < 10 else 16
			var nt := tb - float(ns) * six
			var benv := minf(nt * 300.0, 1.0) * exp(-nt * 1.3) * minf((float(ne) * six - tb) * 40.0, 1.0)
			ph0 += root * 1.006 * inv
			if ph0 >= 1.0:
				ph0 -= 1.0
			ph1 += root * 0.994 * inv
			if ph1 >= 1.0:
				ph1 -= 1.0
			blp += (0.03 + 0.14 * benv) * (ph0 + ph1 - 1.0 - blp)
			c += (blp * 0.8 + sin(TAU * subp) * 0.6) * benv * duck * 0.22

		# the monks: from the second half of the descent to the end, breathing at
		# every bar line, "oo", "oh", "ah" up in the yard, "oo" again below
		var cg := 0.0
		if sec == 0:
			if sb >= 4:
				cg = 0.03 * minf((float(sb - 4) * bar + tb) / 3.0, 1.0)
		elif sec == 1:
			cg = 0.022 * (0.6 + 0.4 * duck)
		elif sec == 2:
			cg = 0.034 * (0.7 + 0.3 * duck)
		else:
			cg = 0.03 * (1.0 - tb / bar if bi == bars - 1 else 1.0)
		if cg > 0.0:
			var g := cg * minf(tb / 0.14, 1.0) * minf((bar - tb) / 0.22, 1.0) * (1.0 + 0.03 * sin(TAU * 5.1 * t))
			for vi in 4:
				var f: float = vf[vi]
				var tab: PackedFloat32Array = vt[vi]
				var pa := cho[vi * 2] + f * inv
				if pa >= 1.0:
					pa -= 1.0
				var pb := cho[vi * 2 + 1] + f * 1.0047 * inv
				if pb >= 1.0:
					pb -= 1.0
				cho[vi * 2] = pa
				cho[vi * 2 + 1] = pb
				var v := (_tabp(tab, pa) + _tabp(tab, pb)) * g
				var pn: float = vpan[vi]
				cl += v * (1.0 - pn) * 0.5
				cr += v * (1.0 + pn) * 0.5
				W[i] += v * 0.3

		# the wind down the tunnels: noise through two slow low resonances
		if (i & 31) == 0:
			var wc := _cata_wind(t, loop_t, sec, WR)
			wca = wc[0]; wcb = wc[1]; wga = wc[2]; wgb = wc[3]; gust = wc[4]
		var ya := nz[(i * 7 + 9001) & NM] * wga + wca * wa0 - WR * WR * wa1
		wa1 = wa0
		wa0 = ya
		var yb := nz[(i * 5 + 71003) & NM] * wgb + wcb * wb0 - WR * WR * wb1
		wb1 = wb0
		wb0 = yb
		cl += ya * gust
		cr += yb * gust

		# the rain in the yard: a body and a hiss either side, in over the last
		# beat before it, cut off over the first beat and a half back under
		var rain := 0.0
		if sec == 2:
			rain = 1.0
		elif bi == 15 and bf >= 3.0:
			rain = bf - 3.0
		elif bi == 24:
			rain = maxf(0.0, 1.0 - tb / (beat * 1.5))
		if rain > 0.0:
			var xl := nz[(i * 3 + 23011) & NM]
			var xr := nz[(i * 13 + 4441) & NM]
			rl += 0.08 * (xl - rl)
			rr += 0.08 * (xr - rr)
			hl += 0.5 * (xl - hl)
			hr += 0.5 * (xr - hr)
			cl += (rl * 0.085 + (xl - hl) * 0.03) * rain
			cr += (rr * 0.085 + (xr - hr) * 0.03) * rain

		# risers into the warren and into the yard
		if bi == 7 or bi == 15:
			var u := tb / bar
			c += nz[(i * 11 + 5003) & NM] * u * u * (0.05 if bi == 7 else 0.09)

		L[i] += c + cl
		R[i] += c + cr

	# ---- the cavern: a long dark echo, the right reading it a little late. The
	# echo runs over the loop's last four seconds before the loop itself, so
	# what rings at the top of the loop is exactly what rang off its end ----
	var pre := int(RATE * 4.0)
	var src := PackedFloat32Array()
	src.resize(pre + n)
	for i in pre:
		src[i] = W[n - pre + i]
	for i in n:
		src[pre + i] = W[i]
	var wet := _reverb(src, 3.6, 0.32).slice(pre)
	var haas := int(RATE * 0.013)
	for i in n:
		var wl := wet[i]
		var wr := wet[i - haas] if i >= haas else wet[n - haas + i]
		L[i] = tanh((L[i] + wl * 0.6) * 1.1)
		R[i] = tanh((R[i] + wr * 0.6) * 1.1)
	var peak := 0.0
	for i in n:
		peak = maxf(peak, maxf(absf(L[i]), absf(R[i])))
	var gn := 0.9 / maxf(peak, 0.05)
	for i in n:
		L[i] *= gn
		R[i] *= gn
	return _wav_loop_stereo(L, R)

# The cave wind's two resonances at time t, [coef a, coef b, gain a, gain b,
# gust]: low and slow, each sweep a whole number of times round the loop.
func _cata_wind(t: float, loop_t: float, sec: int, wr: float) -> Array:
	var fa := maxf(110.0, 190.0 + 90.0 * sin(TAU * t / (loop_t / 5.0)) + 40.0 * sin(TAU * t / (loop_t / 13.0)))
	var fb := maxf(110.0, 240.0 + 100.0 * sin(TAU * t / (loop_t / 4.0) + 2.1) + 40.0 * sin(TAU * t / (loop_t / 11.0) + 1.3))
	var gust: float = (0.4 + 0.6 * pow(0.5 + 0.5 * sin(TAU * t / (loop_t / 6.0) + 1.0), 2.0)) * float([0.85, 0.2, 0.2, 0.75][sec]) * 1.5
	return [2.0 * wr * cos(TAU * fa / RATE), 2.0 * wr * cos(TAU * fb / RATE), (1.0 - wr) * 2.0 * sin(TAU * fa / RATE), (1.0 - wr) * 2.0 * sin(TAU * fb / RATE), gust]

# A bar of bone: a dry knock with a hollow ring, a marimba's inharmonic
# overtones dying fast over it, and the strike's click on top.
func _bone_bar(f0: float) -> PackedFloat32Array:
	var secs := 0.6                                       # its ring is gone by then: shorter is faster to lay in
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	var lp := 0.0
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += f0 * (1.0 + 0.015 * exp(-t * 70.0)) / RATE
		var v := sin(TAU * ph) * exp(-t * 7.0)
		v += sin(TAU * f0 * 3.93 * t) * 0.32 * exp(-t * 24.0)
		v += sin(TAU * f0 * 9.2 * t) * 0.1 * exp(-t * 60.0)
		lp += 0.3 * (_rng.randf_range(-1.0, 1.0) - lp)
		v += lp * exp(-t * 320.0) * 0.6
		b[i] = v * minf(t * 2500.0, 1.0) * minf((secs - t) * 12.0, 1.0)
	return _peak1(b)

# Two bones knocked together: a hard click rung through a hollow resonance,
# and the second bone's rebound a few milliseconds behind it.
func _clack(f0: float) -> PackedFloat32Array:
	var secs := 0.09
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	var r := 0.985
	var cf := 2.0 * r * cos(TAU * f0 / RATE)
	var y1 := 0.0
	var y2 := 0.0
	var reb := int(_rng.randf_range(0.011, 0.019) * RATE)
	for i in b.size():
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0) * exp(-t * 900.0)
		if i >= reb:
			x += _rng.randf_range(-1.0, 1.0) * exp(-float(i - reb) / RATE * 1100.0) * 0.55
		var y := x * (1.0 - r) * 4.0 + cf * y1 - r * r * y2
		y2 = y1
		y1 = y
		b[i] = (y + x * 0.2) * minf((secs - t) * 60.0, 1.0)
	return _peak1(b)

# A floor tom in a stone room: a skin's pitch falling as it rings.
func _tom_cata(f0: float) -> PackedFloat32Array:
	var secs := 0.7
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += f0 * (1.0 + 0.55 * exp(-t * 26.0)) / RATE
		b[i] = (sin(TAU * ph) * exp(-t * 6.0) + _rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.2) * minf((secs - t) * 20.0, 1.0)
	return _peak1(b)

# Iron struck on stone, a gate or a chain: a few inharmonic metal partials
# choked fast, a bite of noise on the hit.
func _clank() -> PackedFloat32Array:
	var parts := [[523.0, 1.0, 14.0], [1287.0, 0.7, 19.0], [2190.0, 0.5, 26.0], [3466.0, 0.35, 34.0], [4870.0, 0.2, 45.0]]
	var secs := 0.6
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	for i in b.size():
		var t := float(i) / RATE
		var v := _rng.randf_range(-1.0, 1.0) * exp(-t * 160.0) * 0.6
		for p in parts:
			v += sin(TAU * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]))
		b[i] = v * minf(t * 4000.0, 1.0) * minf((secs - t) * 20.0, 1.0)
	return _peak1(b)

# A shake of chain: a scatter of small links striking, each a bright pair of
# metal partials gone in a few milliseconds, over a tenth of a second.
func _chain() -> PackedFloat32Array:
	var secs := 0.16
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	for k in 9:
		var at := int(pow(_rng.randf(), 1.4) * 0.1 * RATE)
		var f := _rng.randf_range(3200.0, 7600.0)
		var a := _rng.randf_range(0.4, 1.0)
		for j in int(0.03 * RATE):
			if at + j >= b.size():
				break
			var t := float(j) / RATE
			b[at + j] += (sin(TAU * f * t) + 0.6 * sin(TAU * f * 1.61 * t)) * exp(-t * 160.0) * a
	return _peak1(b)

# The kick: a deep sweep and a hard click, big enough to fill a vault.
func _kick_cata() -> PackedFloat32Array:
	var secs := 0.45
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += (44.0 + 120.0 * exp(-t * 30.0)) / RATE
		b[i] = (sin(TAU * ph) * exp(-t * 6.5) + _rng.randf_range(-1.0, 1.0) * exp(-t * 240.0) * 0.18) * minf((secs - t) * 40.0, 1.0)
	return b

# A heartbeat: a soft low thump with no click to it.
func _thump() -> PackedFloat32Array:
	var secs := 0.35
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += (58.0 + 36.0 * exp(-t * 28.0)) / RATE
		b[i] = sin(TAU * ph) * exp(-t * 9.0) * minf(t * 600.0, 1.0) * minf((secs - t) * 30.0, 1.0)
	return b

# The snare: a crack of noise doubled like a clap over a short tuned body.
func _snare_cata() -> PackedFloat32Array:
	var secs := 0.5
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lp += 0.35 * (x - lp)
		var e := exp(-t * 16.0) + (0.5 * exp(-(t - 0.012) * 40.0) if t > 0.012 else 0.0)
		b[i] = ((x - lp) * e * 0.8 + sin(TAU * 182.0 * t) * exp(-t * 28.0) * 0.55) * minf((secs - t) * 30.0, 1.0)
	return _peak1(b)

# A hat: bright noise, closed (short) or open (long).
func _hat_cata(secs: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int((secs + 0.02) * RATE))
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lp += 0.6 * (x - lp)
		b[i] = (x - lp) * exp(-t * 3.0 / secs) * minf((secs + 0.02 - t) * 80.0, 1.0)
	return _peak1(b)

# The thunderclap over the yard: a split-second tearing crack, then the roll.
func _crack() -> PackedFloat32Array:
	var b := _thunder(1.15)
	var lp := 0.0
	for k in 7:
		var at := int(_rng.randf_range(0.0, 0.22) * RATE)
		var a := _rng.randf_range(0.5, 1.0)
		for j in int(0.06 * RATE):
			var x := _rng.randf_range(-1.0, 1.0)
			lp += 0.5 * (x - lp)
			b[at + j] += (x - lp) * exp(-float(j) / RATE * 60.0) * a * 1.4
	return b

# Scale a rendered sound so its loudest sample is 1.
func _peak1(b: PackedFloat32Array) -> PackedFloat32Array:
	var pk := 0.0
	for v in b:
		pk = maxf(pk, absf(v))
	if pk > 0.0:
		for i in b.size():
			b[i] /= pk
	return b

# ------------------------------------------------------------ 2 · NEON SPRINT
# The fastest track: B minor anthem at 145. Driving octave 8th bass, a hooky
# supersaw lead over Bm-G-D-A, sustained pads, four-floor kick, claps and open
# hats — a chase across the skyline.
func _compose_rooftops() -> AudioStreamWAV:
	var bpm := 145.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var sixteenth := beat * 0.25
	var bars := 16
	var n := int(RATE * bar * float(bars))
	var buf := PackedFloat32Array()
	buf.resize(n)

	var roots := [123.47, 98.0, 146.83, 110.0]                    # B2 G2 D3 A2
	var triads := [
		[246.94, 293.66, 369.99],   # Bm
		[196.0, 246.94, 293.66],    # G
		[293.66, 369.99, 440.0],    # D
		[220.0, 277.18, 329.63],    # A
	]
	var hook := [0, 2, 1, 2, 3, 2, 1, 2]                          # per 8th; 3 = octave root

	for i in n:
		var t := float(i) / RATE
		var bi := int(t / bar)
		var sec := bi / 4
		var ci := bi % 4
		var tb := t - float(bi) * bar
		var bf := tb / beat
		var beat_i := int(bf)
		var bt := (bf - float(beat_i)) * beat
		var s16 := int(bf * 4.0) % 16
		var s8 := s16 / 2
		var st := fposmod(tb, sixteenth)
		var st8 := fposmod(tb, beat * 0.5)
		var root: float = roots[ci]
		var tri = triads[ci]
		var duck := clampf(0.2 + 2.6 * (bt / beat), 0.0, 1.0)

		var s := 0.0

		# bass: straight 8ths, octave alternation — the sprint
		if s16 % 2 == 0:
			var bf_hz := root * (2.0 if s8 % 2 == 1 else 1.0)
			var benv := minf(st * 500.0, 1.0) * exp(-st * 8.0)
			s += (_saw(bf_hz * t) * 0.7 + _sqr(bf_hz * t, 0.5) * 0.3) * benv * duck * 0.16
			s += sin(TAU * root * 0.5 * t) * benv * duck * 0.10
		# supersaw hook, one note per 8th
		if sec >= 1:
			var ai: int = hook[s8]
			var af: float = (float(tri[0]) * 4.0) if ai == 3 else (float(tri[ai]) * 2.0)
			var aenv := minf(st8 * 400.0, 1.0) * exp(-st8 * 9.0)
			var lead := _saw(af * t) + _saw(af * 1.012 * t) + _saw(af * 0.991 * t)
			s += lead * aenv * (0.4 + 0.6 * duck) * 0.042
			if sec >= 3 and s16 % 2 == 1:
				s += sin(TAU * af * 2.0 * t) * minf(st * 500.0, 1.0) * exp(-st * 13.0) * 0.03
		# sustained pad shimmer under it all
		if sec >= 2:
			var pv := 0.0
			for f in tri:
				pv += sin(TAU * float(f) * 2.0 * t)
			s += pv * duck * 0.03
		# kick: four on the floor
		var kf := 160.0 * exp(-bt * 35.0) + 48.0
		s += sin(TAU * kf * bt) * exp(-bt * 7.0) * 0.5
		s += _rng.randf_range(-1.0, 1.0) * exp(-bt * 220.0) * 0.10
		# clap on 2 & 4
		if beat_i == 1 or beat_i == 3:
			var ce := exp(-bt * 42.0)
			if bt > 0.02:
				ce += 0.55 * exp(-(bt - 0.02) * 42.0)
			s += _rng.randf_range(-1.0, 1.0) * ce * 0.20
		# hats: 16ths + wide open hat on every off-8th
		var hacc := 0.075 if (s16 % 4 == 2) else 0.045
		s += _rng.randf_range(-1.0, 1.0) * exp(-st * 90.0) * hacc
		if sec >= 1 and s16 % 4 == 2:
			s += _rng.randf_range(-1.0, 1.0) * exp(-st * 15.0) * 0.055
		# crash / fill / riser
		if bi % 4 == 0:
			s += _rng.randf_range(-1.0, 1.0) * exp(-tb * 2.6) * 0.13
		if ci == 3 and beat_i == 3:
			s += _rng.randf_range(-1.0, 1.0) * exp(-st * 40.0) * 0.16
		if bi == bars - 1:
			var rr := tb / bar
			s += _rng.randf_range(-1.0, 1.0) * rr * rr * 0.09

		buf[i] = s

	return _finish(buf, 1.3, 0.165, 0.22)

# -------------------------------------------------------------- 4 · WHITEOUT
# D minor at 150: a war in a blizzard (remixed 2026-11-29, asked for: the old
# one at 136 was "too boilerplate"; "more high octane/intense to mark this
# being a warzone"). The icy FM-bell cascade is still the tune, over Dm Bb F
# C, driven now: a distorted saw bass pumping the 16ths under a sidechained
# kick, power-chord stabs on the off-beats, snare rolls into the phrases, war
# drums. 32 bars: the build (bells, toms, the bass coming in), the drop, the
# break (the war drums and the bells bare in the wind), the drop again with a
# supersaw lead on the cascade's top line.
func _compose_homestead() -> AudioStreamWAV:
	var bpm := 150.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var sixteenth := beat * 0.25
	var bars := 32
	var n := int(RATE * bar * float(bars))
	var buf := PackedFloat32Array()
	buf.resize(n)

	var roots := [73.42, 58.27, 87.31, 65.41]                     # D2 Bb1 F2 C2
	var triads := [
		[293.66, 349.23, 440.0],    # Dm
		[233.08, 293.66, 349.23],   # Bb
		[349.23, 440.0, 523.25],    # F
		[261.63, 329.63, 392.0],    # C
	]
	var cascade := [2, 1, 0, 1, 2, 0, 1, 0, 2, 1, 0, 2, 1, 0, 1, 0]
	var stab := [false, false, true, false, false, false, true, true, false, false, true, false, false, true, false, true]   # the power chords' 16ths
	var toms := [110.0, 98.0, 82.0, 73.0]
	var wlp := 0.0
	var blp := 0.0

	for i in n:
		var t := float(i) / RATE
		var bi := int(t / bar)
		var sec := bi / 8                   # 0 the build, 1 the drop, 2 the break, 3 the drop again
		var ci := bi % 4
		var tb := t - float(bi) * bar
		var bf := tb / beat
		var beat_i := int(bf)
		var bt := (bf - float(beat_i)) * beat
		var s16 := int(bf * 4.0) % 16
		var st := fposmod(tb, sixteenth)
		var root: float = roots[ci]
		var tri: Array = triads[ci]
		var drop := sec == 1 or sec == 3
		var brk := sec == 2
		var duck := clampf(0.15 + 2.8 * (bt / beat), 0.0, 1.0)

		var s := 0.0

		# the tune: the icy FM-bell cascade in 16ths (8ths for the build's first half)
		if sec > 0 or bi >= 4 or s16 % 2 == 0:
			var bfq: float = float(tri[cascade[s16]]) * 2.0
			var fmb := (2.6 if drop else 2.0) * exp(-st * 12.0)
			var benv := minf(st * 600.0, 1.0) * exp(-st * (9.0 if brk else 11.0))
			s += sin(TAU * bfq * t + fmb * sin(TAU * bfq * 2.01 * t)) * benv * (0.45 + 0.55 * duck) * (0.08 if brk else 0.06)
		# the bass: two detuned saws and a sub, driven, pumping the 16ths, root and octave
		if not brk or bi % 8 >= 6:
			var bhz: float = root * (2.0 if s16 % 4 == 2 else 1.0)
			var benv2 := minf(st * 500.0, 1.0) * exp(-st * 6.0)
			var raw := _saw(bhz * t) * 0.6 + _saw(bhz * 1.007 * t) * 0.4 + sin(TAU * bhz * 0.5 * t) * 0.6
			blp += 0.25 * (raw - blp)
			var amt := 1.0 if drop else (0.5 if bi < 4 else 0.75)
			s += tanh(blp * 3.0) * benv2 * duck * 0.16 * amt
		# power chords on the off-beats in the drops: root, fifth, octave, driven
		if drop and stab[s16]:
			var senv := minf(st * 800.0, 1.0) * exp(-st * 14.0)
			var r2: float = root * 2.0
			var pc := _saw(r2 * t) + _saw(r2 * 1.498 * t) * 0.8 + _saw(r2 * 2.0 * t) * 0.6 + _saw(r2 * 1.004 * t) * 0.5
			s += tanh(pc * 1.8) * senv * 0.07
		# the lead, the last section: a supersaw on the cascade an octave up, 8ths
		if sec == 3 and s16 % 2 == 0:
			var lf: float = float(tri[cascade[s16]]) * 4.0
			var lenv := minf(st * 300.0, 1.0) * exp(-st * 4.0)
			s += (_saw(lf * t) + _saw(lf * 1.006 * t) + _saw(lf * 0.994 * t)) * lenv * 0.022
		# the blizzard under it all, loudest in the break
		var wn := _rng.randf_range(-1.0, 1.0)
		wlp += 0.02 * (wn - wlp)
		s += wlp * (0.5 + 0.5 * sin(TAU * t / (bar * 2.0))) * (0.1 if brk else 0.045)
		# kick: four on the floor (in the break on 1 and 3), a pickup 16th before each new chord
		if not brk or beat_i % 2 == 0:
			var kf := 160.0 * exp(-bt * 34.0) + 45.0
			s += sin(TAU * kf * bt) * exp(-bt * 7.5) * 0.55
			s += _rng.randf_range(-1.0, 1.0) * exp(-bt * 240.0) * 0.12
		if s16 == 14 and not brk:
			s += sin(TAU * (150.0 * exp(-st * 34.0) + 45.0) * st) * exp(-st * 9.0) * 0.4
		# snare on 2 and 4 once it drops in, and a roll into each phrase
		if (beat_i == 1 or beat_i == 3) and bi >= 4:
			s += _rng.randf_range(-1.0, 1.0) * exp(-bt * 30.0) * 0.26
			s += sin(TAU * 190.0 * bt) * exp(-bt * 26.0) * 0.12
		if ci == 3 and beat_i >= 2 and (bi % 8 == 7 or drop):
			var roll := (bf - 2.0) / 2.0            # 0..1 over the bar's last two beats
			s += _rng.randf_range(-1.0, 1.0) * exp(-st * 42.0) * (0.06 + 0.16 * roll)
		# war drums: toms in the build and the break, falling through the bar
		if (brk or sec == 0) and s16 % 4 != 1:
			var tom: float = toms[beat_i]
			s += sin(TAU * tom * exp(-st * 3.0) * st) * exp(-st * 9.0) * (0.22 if s16 % 4 == 0 else 0.12)
		# hats: 16ths, open on the off-beats in the drops
		var hacc := 0.07 if (s16 % 4 == 2) else 0.04
		s += _rng.randf_range(-1.0, 1.0) * exp(-st * 95.0) * hacc * (0.5 if brk else 1.0)
		if drop and s16 % 4 == 2:
			s += _rng.randf_range(-1.0, 1.0) * exp(-st * 14.0) * 0.05
		# where each section lands: a boom and a crash
		if bi % 8 == 0:
			if sec > 0:
				s += sin(TAU * 42.0 * tb) * exp(-tb * 2.2) * 0.35
			s += _rng.randf_range(-1.0, 1.0) * exp(-tb * 2.4) * 0.13
		# risers into the drops
		if bi % 8 == 7 and (sec == 0 or sec == 2):
			var rr := tb / bar
			s += _rng.randf_range(-1.0, 1.0) * rr * rr * 0.12

		buf[i] = s

	return _finish(buf, 1.35, 0.3, 0.12)


# ------------------------------------------------------------- 6 · GLASS RAIN
# Its notes, kept as consts so THE RAIN (16 / 17) can play them drowned: Am,
# F, Dm, E, a bar each; the box's arpeggio tones, the bass roots, the strings;
# and the lullaby, two phrases of four bars, [Hz, beats].
# The tables more than one track is written from are `var`, not `const`, so each
# composer has its own: a constant table is one array for every thread, and Godot
# 4.4 corrupts one that several read at once (rows of it came out empty, memory
# freed twice: the "array.cpp:61" errors some launches printed, and a chance of a
# crash), as the title's warm-up composes every track side by side (2026-12-22).
var GR_ARPS := [[440.0, 523.25, 659.26, 880.0], [349.23, 440.0, 523.25, 698.46],
	[349.23, 440.0, 587.33, 698.46], [329.63, 415.3, 493.88, 659.26]]
var GR_ROOTS := [55.0, 43.65, 73.42, 41.2]
var GR_PADS := [[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [146.83, 174.61, 220.0], [164.81, 207.65, 246.94]]
var GR_MEL_A := [[659.26, 2.0], [587.33, 1.0], [523.25, 1.0], [523.25, 1.5], [493.88, 0.5], [440.0, 2.0],
	[587.33, 1.0], [698.46, 1.0], [659.26, 1.0], [587.33, 1.0], [493.88, 2.0], [415.3, 1.0], [493.88, 1.0]]
var GR_MEL_B := [[880.0, 1.0], [659.26, 1.0], [523.25, 1.0], [659.26, 1.0], [698.46, 2.0], [659.26, 1.0], [523.25, 1.0],
	[587.33, 1.5], [659.26, 0.5], [698.46, 1.0], [880.0, 1.0], [830.61, 2.0], [987.77, 1.0], [659.26, 1.0]]

# The penthouse, and the game's title track: a snow globe in a storm, with a
# fight inside it. 138 BPM, A minor. A music box turns a lullaby in triplets
# (Am, F, Dm, E), tiny and bright and right by your ear, while outside the
# glass the rain sheets and ticks, the wind howls in gusts and thunder rolls,
# muffled. Inside, the fight comes up under the box: first only a heartbeat,
# then a hard kick, a growling detuned bass, claps and hats and a low string
# swell. At the peak the glass cracks (a shatter, shards tinkling down) and a
# glass bell takes the lullaby up an octave; the storm crests over the last
# section, and in the final bar the box winds down, flat and slowing, until
# a ratchet winds it up again for the loop. Stereo: the box spread wide, the
# storm all round, the fight in the middle.
func _compose_penthouse() -> AudioStreamWAV:
	var bpm := 138.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var sixteenth := beat * 0.25
	var bars := 16
	var bar_n := int(RATE * bar)
	var n := bar_n * bars
	var loop_t := float(n) / RATE
	var L := PackedFloat32Array(); L.resize(n)
	var R := PackedFloat32Array(); R.resize(n)
	var W := PackedFloat32Array(); W.resize(n)          # the reverb send: box, bells, shards

	# Am, F, Dm, E: the box's arpeggio tones, the bass root, the strings; the
	# lullaby, two phrases of four bars: [Hz, beats] (the GR_ consts above)
	var arps := GR_ARPS
	var roots := GR_ROOTS
	var pads := GR_PADS
	var mel_a := GR_MEL_A
	var mel_b := GR_MEL_B

	# ---- the music box: a triplet arpeggio every bar ----
	var tines := {}
	var step := beat / 3.0
	var pat := [0, 1, 2, 3, 2, 1, 0, 1, 2, 3, 2, 1]
	for bi in bars - 1:
		var sec := bi / 4
		var tones: Array = arps[bi % 4]
		for k in 12:
			var f: float = tones[pat[k]]
			if sec == 2 and k % 3 == 2:
				f *= 2.0                                     # the peak: every third note an octave up
			var key := snappedf(f, 0.01)
			if not tines.has(key):
				tines[key] = _tine(f, 0.55)
			var g: float = [0.19, 0.13, 0.15, 0.12][sec] * (1.15 if k % 3 == 0 else 1.0)
			_lay(L, R, W, tines[key], int((float(bi) * bar + float(k) * step) * RATE), g, 0.65 * sin(float(k) * 0.9 + float(bi) * 1.7), 0.55)
	# the last bar: the box runs down, slowing and going flat, then the ratchet
	var td := 0.0
	for k in 8:
		var tones: Array = arps[3]
		var f: float = tones[pat[k]] * (1.0 - 0.007 * float(k))
		_lay(L, R, W, _tine(f, 0.9), int((15.0 * bar + td) * RATE), 0.19 - 0.014 * float(k), 0.5 * sin(float(k)), 0.7)
		td += step * (1.0 + 0.16 * float(k))
	for k in 11:
		var at := 15.0 * bar + bar - 0.42 + 0.42 * (1.0 - pow(1.0 - float(k) / 11.0, 1.6))
		_lay(L, R, W, _ratchet(), int(at * RATE), 0.22, 0.0, 0.1)

	# ---- the lullaby: on the box at first, then a glass bell, doubled at the peak ----
	var bells := {}
	for sec in 4:
		var phrase: Array = mel_a if sec % 2 == 0 else mel_b
		var b0 := float(sec * 4) * bar
		var bt := 0.0
		for nt in phrase:
			var f: float = nt[0]
			var at := b0 + bt * beat
			bt += float(nt[1])
			if at >= 15.0 * bar:
				break                                        # the wind-down bar is the box's alone
			var key := snappedf(f, 0.01)
			if sec == 0:
				if not tines.has(key):
					tines[key] = _tine(f, 0.55)
				_lay(L, R, W, tines[key], int(at * RATE), 0.27, -0.2, 0.6)
			else:
				if not bells.has(key):
					bells[key] = _glass(f, 1.4)
				_lay(L, R, W, bells[key], int(at * RATE), 0.2, 0.15, 0.7)
				if sec == 2:
					var k2 := snappedf(f * 2.0, 0.01)
					if not tines.has(k2):
						tines[k2] = _tine(f * 2.0, 0.55)
					_lay(L, R, W, tines[k2], int(at * RATE), 0.12, -0.45, 0.6)

	# ---- the storm's events: thunder, the droplets on the glass ----
	for e in [[0.3, 0.55, -0.4], [6.0 * bar + 0.1, 0.8, 0.5], [12.0 * bar, 1.0, -0.1], [10.0 * bar + 2.0 * beat, 0.5, 0.7]]:
		_lay(L, R, W, _thunder(float(e[1])), int(float(e[0]) * RATE), 1.0, float(e[2]), 0.0)
	var drops: Array = []
	for k in 6:
		drops.append(_droplet(_rng.randf_range(2600.0, 6200.0)))
	for k in int(loop_t * 7.0):
		_lay(L, R, W, drops[k % 6], _rng.randi_range(0, n - 1), _rng.randf_range(0.03, 0.08), _rng.randf_range(-0.9, 0.9), 0.4)
	# the glass cracking open over the peak, and the cymbals either side of it
	_lay(L, R, W, _shatter(), int(8.0 * bar * RATE) - 300, 0.55, 0.0, 0.5)
	for b in [4, 12]:
		_lay(L, R, W, _crash(), int(float(b) * bar * RATE), 0.17, 0.0, 0.2)

	# ---- the fight, and the storm's beds, sample by sample ----
	# (noise from one table read at different heads, the wind's filter retuned
	# every 32 samples, the saws inlined: a call per sample per voice is most
	# of what makes a track slow to compose)
	var strings := _table([[1, 1.0], [2, 0.5], [3, 0.33], [4, 0.25], [5, 0.2], [6, 0.16], [7, 0.12], [8, 0.1], [10, 0.06]])
	const NM := 131071
	var nz := PackedFloat32Array()
	nz.resize(NM + 1)
	for k in NM + 1:
		nz[k] = _rng.randf_range(-1.0, 1.0)
	var gate := [1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 0, 1, 0, 1, 1, 0]
	var oct := [0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1, 0]
	var rl := 0.0
	var rr := 0.0
	var wa0 := 0.0; var wa1 := 0.0; var wb0 := 0.0; var wb1 := 0.0
	var wca := 0.0; var wcb := 0.0; var wga := 0.0; var wgb := 0.0; var gust := 0.0
	const WR := 0.992
	var blp := 0.0
	var sp0 := 0.0; var sp1 := 0.0; var sp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var bi := i / bar_n
		var sec := bi / 4
		var ci := bi % 4
		var tb := t - float(bi) * bar
		var bf := tb / beat
		var beat_i := int(bf)
		var bt := (bf - float(beat_i)) * beat
		var s16 := int(bf * 4.0) % 16
		var st := fposmod(tb, sixteenth)
		var last := bi == bars - 1
		var duck := clampf(0.25 + 2.6 * (bt / beat), 0.0, 1.0) if sec > 0 and not last else 1.0
		var nd := nz[(i * 3 + 23011) & NM]
		var c := 0.0                                         # the centre: the fight
		var sl := 0.0                                        # left and right only: the storm
		var sr := 0.0

		# rain on the glass, swelling over the loop and cresting in the last section
		var swell := 0.75 + 0.25 * sin(TAU * t / (loop_t / 3.0)) + (0.25 if sec == 3 else 0.0)
		rl += 0.07 * (nz[i & NM] - rl)
		rr += 0.07 * (nz[(i + 65537) & NM] - rr)
		sl += rl * 0.06 * swell
		sr += rr * 0.06 * swell
		# the wind: noise through a resonance that sweeps and gusts, one each side
		if (i & 31) == 0:
			# (kept well above zero: a resonance swept down to DC has no ceiling
			# on its gain; and its input scaled so it peaks at 1 at any pitch)
			var fa := maxf(260.0, 560.0 + 300.0 * sin(TAU * t / (loop_t / 3.0)) + 120.0 * sin(TAU * t / (loop_t / 11.0)))
			var fb := maxf(260.0, 560.0 + 300.0 * sin(TAU * t / (loop_t / 4.0) + 2.1) + 120.0 * sin(TAU * t / (loop_t / 11.0) + 1.3))
			wca = 2.0 * WR * cos(TAU * fa / RATE)
			wcb = 2.0 * WR * cos(TAU * fb / RATE)
			wga = (1.0 - WR) * 2.0 * sin(TAU * fa / RATE)
			wgb = (1.0 - WR) * 2.0 * sin(TAU * fb / RATE)
			gust = (0.35 + 0.65 * pow(0.5 + 0.5 * sin(TAU * t / (loop_t / 4.0) + 1.0), 2.0)) * (0.9 if sec == 3 else 0.6) * 2.2
		var ya := nz[(i * 7 + 9001) & NM] * wga + wca * wa0 - WR * WR * wa1
		wa1 = wa0; wa0 = ya
		var yb := nz[(i * 5 + 71003) & NM] * wgb + wcb * wb0 - WR * WR * wb1
		wb1 = wb0; wb0 = yb
		sl += ya * gust
		sr += yb * gust

		# the strings: low and held under everything once the fight is on
		if sec > 0:
			var pv: float = [0.0, 0.034, 0.045, 0.05][sec] * minf(tb / 0.4, 1.0) * duck
			var chord: Array = pads[ci]
			sp0 = fposmod(sp0 + float(chord[0]) / RATE, 1.0)
			sp1 = fposmod(sp1 + float(chord[1]) * 1.002 / RATE, 1.0)
			sp2 = fposmod(sp2 + float(chord[2]) * 0.998 / RATE, 1.0)
			var v0 := _tabp(strings, sp0) * pv
			var v1 := _tabp(strings, sp1) * pv
			var v2 := _tabp(strings, sp2) * pv
			sl += v0 + v1 * 0.6
			sr += v2 + v1 * 0.6

		# the bass: a pulse at first, then the growl, a detuned pair through a
		# filter that opens on every hit
		var root: float = roots[ci]
		var play: bool = (int(gate[s16]) == 1) if sec > 0 else (s16 == 0 or s16 == 10)
		if last and beat_i > 0:
			play = false
		if play:
			var bhz := root * (2.0 if oct[s16] == 1 and sec > 0 else 1.0)
			var benv := minf(st * 450.0, 1.0) * exp(-st * (6.0 if sec > 0 else 4.0))
			var raw := fposmod(bhz * 1.007 * t, 1.0) + fposmod(bhz * 0.993 * t, 1.0) - 1.0
			blp += (0.04 + 0.3 * benv) * (raw - blp)
			c += (blp * 0.6 + sin(TAU * bhz * t) * 0.6) * benv * duck * (0.2 if sec > 0 else 0.13)
		# the kick: a heartbeat to begin with, then four to the floor
		if sec == 0:
			var hp := fposmod(bf, 2.0)
			if hp < 0.9:
				var hs := hp * beat
				c += sin(TAU * (60.0 + 40.0 * exp(-hs * 30.0)) * hs) * exp(-hs * 9.0) * 0.42
			if hp >= 0.26 and hp < 1.16:
				var hs := (hp - 0.26) * beat
				c += sin(TAU * (60.0 + 40.0 * exp(-hs * 30.0)) * hs) * exp(-hs * 9.0) * 0.26
		elif not last or beat_i == 0:
			var kf := 160.0 * exp(-bt * 34.0) + 47.0
			c += sin(TAU * kf * bt) * exp(-bt * 7.0) * 0.52
			c += nd * exp(-bt * 230.0) * 0.1
		if sec > 0 and not last:
			# clap and snare on 2 and 4, ghosts at the peak, a roll into the last bar
			if beat_i == 1 or beat_i == 3:
				var ce := exp(-bt * 38.0)
				if bt > 0.018:
					ce += 0.5 * exp(-(bt - 0.018) * 40.0)
				c += nd * ce * 0.2 + sin(TAU * 188.0 * bt) * exp(-bt * 30.0) * 0.12
			if sec >= 2 and (s16 == 7 or s16 == 15):
				c += nd * exp(-st * 50.0) * 0.06
			if bi == 14 and beat_i == 3:
				var r32 := fposmod(tb, sixteenth * 0.5)
				c += nd * exp(-r32 * 60.0) * (0.06 + 0.1 * (bt / beat))
			# hats, and open hats on the off-beats at the peak
			var nh := nz[(i * 11 + 5003) & NM]
			c += nh * exp(-st * 105.0) * (0.065 if s16 % 4 == 2 else 0.038)
			if sec >= 2 and s16 % 4 == 2:
				c += nh * exp(-st * 14.0) * 0.045
			# toms tumbling down into the peak and into the last section
			if (bi == 7 or bi == 11) and beat_i == 3:
				var tk := int(bt / sixteenth)
				var tt := fposmod(bt, sixteenth)
				var tf: float = [150.0, 120.0, 95.0, 75.0][mini(tk, 3)]
				c += sin(TAU * (tf + 60.0 * exp(-tt * 40.0)) * tt) * exp(-tt * 14.0) * 0.3
			# the riser into the peak
			if bi == 7:
				var ru := tb / bar
				c += nd * ru * ru * 0.08
		L[i] += c + sl
		R[i] += c + sr

	# the room the box sits in: a long glassy reverb, a little wider on the right
	var rv := _reverb(W, 2.4, 0.28)
	var off := int(RATE * 0.013)
	for i in n:
		L[i] = tanh((L[i] + rv[i] * 0.55) * 1.0) * 0.84
		R[i] = tanh((R[i] + rv[(i - off + n) % n] * 0.55) * 1.0) * 0.84
	return _wav_loop_stereo(L, R)

# Add a rendered note into the stereo mix at `at` samples, panned (-1..1),
# with `w` of it sent to the reverb. Tails wrap round into the loop's start,
# so nothing is cut off at the seam.
func _lay(L: PackedFloat32Array, R: PackedFloat32Array, W: PackedFloat32Array, src: PackedFloat32Array,
		at: int, g: float, pan: float, w: float) -> void:
	var n := L.size()
	var gl := g * cos((pan + 1.0) * PI * 0.25)
	var gr := g * sin((pan + 1.0) * PI * 0.25)
	var gw := g * w
	at = posmod(at, n)
	for j in src.size():
		var k := at + j
		if k >= n:
			k -= n
		var v := src[j]
		L[k] += v * gl
		R[k] += v * gr
		W[k] += v * gw

# A music-box tine: a bright fundamental, a ring of steel overtones dying
# faster, and the tiny click of the pin plucking it.
func _tine(f0: float, secs: float) -> PackedFloat32Array:
	var parts := [[1.0, 1.0, 2.6], [2.0, 0.2, 5.0], [4.07, 0.13, 8.0], [6.2, 0.06, 13.0]]
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	var det := 1.0 + _rng.randf_range(-0.0025, 0.0025)
	for i in b.size():
		var t := float(i) / RATE
		var v := 0.0
		for p in parts:
			v += sin(TAU * f0 * det * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]))
		v += _rng.randf_range(-1.0, 1.0) * exp(-t * 900.0) * 0.25
		b[i] = v * minf(t * 3000.0, 1.0) * minf((secs - t) * 20.0, 1.0)
	return b

# A glass bell: FM with an inharmonic modulator, its brightness falling away
# faster than its ring.
func _glass(f0: float, secs: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	for i in b.size():
		var t := float(i) / RATE
		var idx := 2.2 * exp(-t * 5.0)
		var v := sin(TAU * f0 * t + idx * sin(TAU * f0 * 3.47 * t)) * exp(-t * 2.2)
		v += sin(TAU * f0 * 2.0 * t) * exp(-t * 4.5) * 0.18
		b[i] = v * minf(t * 1500.0, 1.0) * minf((secs - t) * 10.0, 1.0)
	return b

# One click of the winding key's ratchet.
func _ratchet() -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(0.02 * RATE))
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lp += 0.5 * (x - lp)
		b[i] = ((x - lp) * 0.8 + sin(TAU * 2400.0 * t) * 0.4) * exp(-t * 400.0)
	return b

# Thunder through thick glass: a slow low roll with the crack taken off it.
func _thunder(size: float) -> PackedFloat32Array:
	var secs := 2.2 + 1.6 * size
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	var lp := 0.0
	var lp2 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += 0.02 * (_rng.randf_range(-1.0, 1.0) - lp)
		lp2 += 0.05 * (lp - lp2)
		var env := minf(t * 4.0, 1.0) * exp(-t * (1.4 / size)) * (0.75 + 0.25 * sin(TAU * 2.3 * t) * sin(TAU * 0.7 * t))
		b[i] = (lp2 * 6.0 + sin(TAU * 34.0 * t) * 0.25) * env * 0.5 * size
	return b

# A raindrop striking the glass: a tiny high ping.
func _droplet(f0: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(0.05 * RATE))
	for i in b.size():
		var t := float(i) / RATE
		b[i] = sin(TAU * f0 * t * (1.0 + 0.4 * exp(-t * 200.0))) * exp(-t * 110.0)
	return b

# The globe cracking: a burst of broken glass, then the shards ringing as they
# fall, thinning out.
func _shatter() -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(1.6 * RATE))
	var lp := 0.0
	for i in int(0.3 * RATE):
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lp += 0.35 * (x - lp)
		b[i] += (x - lp) * exp(-t * 14.0) * 0.9
	for k in 34:
		var at := int(pow(_rng.randf(), 1.8) * 1.2 * RATE)
		var f := _rng.randf_range(2200.0, 7500.0)
		var d := _rng.randf_range(10.0, 30.0)
		var a := _rng.randf_range(0.15, 0.4) * (1.0 - float(at) / (1.3 * RATE))
		for j in int(0.25 * RATE):
			var idx := at + j
			if idx >= b.size():
				break
			var t := float(j) / RATE
			b[idx] += (sin(TAU * f * t) + 0.4 * sin(TAU * f * 2.76 * t)) * exp(-t * d) * a
	return b

# A crash cymbal: bright noise with a long shimmering tail.
func _crash() -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(1.8 * RATE))
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lp += 0.45 * (x - lp)
		b[i] = (x - lp) * (exp(-t * 2.2) * 0.8 + exp(-t * 20.0) * 0.6)
	return b

# ------------------------------------------------------------- 8 · BEACHHEAD
# The Shoreline's (2026-12-17, asked for: "recompose the music as something
# grimmer", with the coast made a cold storm coast where the Redoubt landed;
# until then it was SHOREBREAK, bright surf-rock in A major at 142). F minor at
# 108 over i-VI-iv-V (F minor, D-flat, B-flat minor, C), a chord every two bars.
# The sea under all of it, a swell every two bars and the shingle dragged back
# after it; a bell buoy rocking out on the water, ringing unevenly, coming back
# off the cliffs; a low brass swell; far guns. Then low strings in eighths
# turning on a minor second, timpani, a kick; then war drums on every beat, a
# snare march with a roll into each chord, brass on each chord and a horn over
# it, falling, that climbs to the dominant and starts down again.
#
#   bars 0-7    the sea, the buoy, the brass swell, the guns
#   bars 8-15   the strings, the timpani, the kick
#   bars 16-23  the drums, the snare, the brass, the horn
func _compose_beach() -> AudioStreamWAV:
	var bpm := 108.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var bars := 24
	var n := int(RATE * bar * float(bars))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var roots := [87.31, 69.3, 58.27, 65.41]        # F2 Db2 Bb1 C2
	var chords := [[174.61, 207.65, 261.63], [138.59, 174.61, 207.65], [116.54, 138.59, 174.61], [130.81, 164.81, 196.0]]
	var figure := [1.0, 1.0, 1.0595, 1.0, 1.189, 1.0595, 1.0, 0.891]
	# the horn over each chord: [beat into the chord, Hz, beats held]
	var horn := [
		[[0.0, 523.25, 2.5], [3.0, 415.3, 1.0], [4.0, 392.0, 1.5], [6.0, 349.23, 2.0]],
		[[0.0, 349.23, 2.5], [3.0, 311.13, 1.0], [4.0, 277.18, 1.5], [6.0, 261.63, 2.0]],
		[[0.0, 277.18, 2.5], [3.0, 261.63, 1.0], [4.0, 233.08, 4.0]],
		[[0.0, 261.63, 1.5], [2.0, 329.63, 1.5], [4.0, 392.0, 4.0]],
	]
	var sea_lp := 0.0
	var sea_lp2 := 0.0
	var drag_lp := 0.0
	var swell_lp := 0.0
	var str_lp := 0.0
	var oct_lp := 0.0
	var brass_lp := 0.0
	var horn_lp := 0.0
	var horn_ph := 0.0
	var horn_hz := 523.25
	var horn_env := 0.0
	var sn_lp := 0.0
	var dr_lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var bi := int(t / bar)
		var sec := bi / 8
		var tb := t - float(bi) * bar
		var bf := tb / beat
		var beat_i := int(bf)
		var bt := (bf - float(beat_i)) * beat
		var ci := (bi / 2) % 4
		var root: float = roots[ci]
		var tc := t - float(bi - bi % 2) * bar          # time into the chord
		var nz := _rng.randf_range(-1.0, 1.0)
		var s := 0.0
		# the sea: a dark swell every two bars, and the shingle dragged back after it
		var wave := fposmod(t / (bar * 2.0) + 0.3, 1.0)
		var surge := pow(sin(PI * minf(wave * 1.6, 1.0)), 2.0)
		sea_lp += 0.035 * (nz - sea_lp)
		sea_lp2 += 0.035 * (sea_lp - sea_lp2)
		s += sea_lp2 * (0.3 + 0.7 * surge) * 1.5
		drag_lp += 0.45 * (nz - drag_lp)
		s += (nz - drag_lp) * smoothstep(0.55, 0.7, wave) * (1.0 - smoothstep(0.72, 1.0, wave)) * 0.05
		# the brass swell: the root and its fifth, in and out over four bars
		var sw_amp := 0.5 - 0.5 * cos(TAU * t / (bar * 4.0))
		var sw := _saw(root * t) + _saw(root * 1.4983 * t) * 0.7 + _saw(root * 1.004 * t) * 0.6
		swell_lp += (0.015 + 0.03 * sw_amp) * (sw - swell_lp)
		s += swell_lp * sw_amp * (0.11 if sec == 0 else 0.06)
		# the strings, the timpani, the kick
		if sec >= 1:
			var e8 := fposmod(tb, beat * 0.5)
			var hz := root * 2.0 * float(figure[int(bf * 2.0) % 8])
			var sv := _saw(hz * t) + _saw(hz * 1.005 * t) * 0.8
			str_lp += (0.1 + 0.3 * exp(-e8 * 18.0)) * (sv - str_lp)
			var sen := minf(e8 * 250.0, 1.0) * (0.35 + 0.65 * exp(-e8 * 6.0))
			s += str_lp * sen * 0.12
			if sec >= 2:
				var ov := _saw(hz * 2.0 * t) + _saw(hz * 2.007 * t) * 0.7
				oct_lp += 0.14 * (ov - oct_lp)
				s += oct_lp * sen * 0.05
			if beat_i == 0 or (beat_i == 3 and bt >= beat * 0.5):
				var tt := bt if beat_i == 0 else bt - beat * 0.5
				s += (sin(TAU * root * tt) + sin(TAU * root * 1.51 * tt) * 0.3 + nz * exp(-tt * 40.0) * 0.3) * exp(-tt * 4.0) * minf(tt * 600.0, 1.0) * (0.26 if beat_i == 0 else 0.15)
			if beat_i == 0 or beat_i == 2:
				s += sin(TAU * (95.0 * exp(-bt * 24.0) + 46.0) * bt) * exp(-bt * 7.0) * 0.3
		# the drums, the snare, the brass, the horn
		if sec >= 2:
			dr_lp += 0.25 * (nz - dr_lp)
			s += (sin(TAU * (70.0 * exp(-bt * 14.0) + 52.0) * bt) * 0.8 + dr_lp * 0.3) * exp(-bt * 5.0) * 0.22
			var roll := bi % 2 == 1 and beat_i == 3
			if beat_i == 1 or beat_i == 3:
				var te := fposmod(tb, beat * 0.25) if roll else bt
				var g := (0.07 + 0.15 * bt / beat) if roll else 0.22
				sn_lp += 0.5 * (nz - sn_lp)
				s += ((nz - sn_lp) * 0.8 + sin(TAU * 185.0 * te) * 0.35) * exp(-te * 16.0) * g
			s += nz * exp(-fposmod(tb, beat * 0.5) * 70.0) * 0.022
			if tc < 1.2:
				var bv := 0.0
				for f: float in chords[ci]:
					bv += _saw(f * 2.0 * t) + _saw(f * 2.006 * t) * 0.6
				brass_lp += (0.05 + 0.25 * exp(-tc * 6.0)) * (bv - brass_lp)
				s += brass_lp * minf(tc * 30.0, 1.0) * exp(-tc * 3.0) * 0.07
			# one voice, legato: it glides to each note and swells into it, and
			# lets go after it is held (no note cut short, no click)
			var cb := tc / beat
			var cur: Array = horn[ci][0]
			for nt: Array in horn[ci]:
				if cb >= float(nt[0]):
					cur = nt
			var into := (cb - float(cur[0])) * beat
			var want := 0.0 if into > float(cur[2]) * beat else 0.7 + 0.3 * minf(into * 6.0, 1.0)
			horn_env += (0.004 if want > horn_env else 0.0012) * (want - horn_env)
			horn_hz += 0.0025 * (float(cur[1]) - horn_hz)
			horn_ph = fposmod(horn_ph + horn_hz * (1.0 + 0.006 * sin(TAU * 5.0 * t)) / RATE, 1.0)
			var hw := _saw(horn_ph) * 0.55 + _sqr(horn_ph, 0.5) * 0.2 + sin(TAU * horn_ph) * 0.35
			horn_lp += 0.09 * (hw - horn_lp)
			s += horn_lp * horn_env * 0.15
		buf[i] = s
	# the bell buoy, rocking: two strokes close or one alone, then a pause; each
	# struck note comes back twice off the cliffs
	var bell := _bell(523.25, 3.0, 0.45, 0.085)
	var at := beat * 0.7
	while at < bar * float(bars) - 0.5:
		for echo: Array in [[0.0, 1.0], [0.41, 0.3], [0.97, 0.14]]:
			var i0 := int((at + float(echo[0])) * RATE)
			var gain: float = echo[1]
			for k in bell.size():
				if i0 + k >= n:
					break
				buf[i0 + k] += bell[k] * gain
		at += _rng.randf_range(beat * 0.55, beat * 1.0) if _rng.randf() < 0.45 else _rng.randf_range(beat * 2.5, beat * 6.0)
	# far guns: a thud and its roll, now and then, and a near one on each section's downbeat
	var gun_at := beat * 3.0
	while gun_at < bar * float(bars) - 2.0:
		var near := false
		for s0 in [0, 8, 16]:
			if absf(gun_at - float(s0) * bar) < 0.01:
				near = true
		var amp := 0.38 if near else _rng.randf_range(0.06, 0.14)
		var lp := 0.0
		var i0 := int(gun_at * RATE)
		for k in int(1.8 * RATE):
			if i0 + k >= n:
				break
			var dt := float(k) / RATE
			lp += 0.02 * (_rng.randf_range(-1.0, 1.0) - lp)
			buf[i0 + k] += (sin(TAU * (34.0 + 50.0 * exp(-dt * 9.0)) * dt) * exp(-dt * 2.4) + lp * 6.0 * exp(-dt * 1.6)) * minf(dt * 300.0, 1.0) * amp
		gun_at = gun_at + _rng.randf_range(beat * 4.0, beat * 11.0)
		for s0 in [8, 16]:
			var sat := float(s0) * bar
			if gun_at > sat and gun_at - sat < beat * 4.0 and absf(gun_at - sat) > 0.01:
				gun_at = sat
	# (the loop's seam eased: the held voices' phases don't meet across it)
	var ease := int(0.03 * RATE)
	for k in ease:
		buf[k] *= float(k) / float(ease)
		buf[n - 1 - k] *= float(k) / float(ease)
	return _finish(buf, 1.3, 0.42, 0.18)

# ------------------------------------------------------------- 9 · SANCTUM
# The cathedral score, and the one track here that is not a dance record with
# an organ patch on it. A slow sacred piece in D: pipe organ built from stop-
# mixed wavetables with a tremulant and a chorus, a choir from formant-shaped
# wavetables spread across the stereo field, bells with real inharmonic
# partials, and a deep drum on the downbeats once the fight is on, all of it
# through a Schroeder reverb long enough to be a stone room. Stereo, unlike the
# other tracks: width is most of what makes a choir a choir.
#
#   bars 0-3   organ pedal and a soft principal chord, the great bell once
#   bars 4-7   the choir enters under a plainchant line on the flute stop
#   bars 8-11  full organ, the tenor bell every bar, the drum
#   bars 12-15 everything, then the cadence hands straight back to bar 0
#
# Every voice keeps its own phase accumulator across chord changes (no clicks,
# and no fposmod per sample), the bells and drum are rendered once and mixed in
# by index, and the chant is followed with a pointer rather than searched.
# That is what gets a minute of this down from sixteen seconds to compose to a
# few, which matters because it composes on first entry to the map.

const CT_N := 2048

# A single-cycle wavetable from a list of [harmonic, amplitude] pairs.
func _table(harm: Array) -> PackedFloat32Array:
	var t := PackedFloat32Array()
	t.resize(CT_N)
	var peak := 0.0
	for i in CT_N:
		var v := 0.0
		for h in harm:
			v += sin(TAU * float(h[0]) * float(i) / float(CT_N)) * float(h[1])
		t[i] = v
		peak = maxf(peak, absf(v))
	for i in CT_N:
		t[i] /= peak
	return t

# Read a table at a phase already kept in 0..1.
func _tabp(t: PackedFloat32Array, ph: float) -> float:
	var x := ph * float(CT_N)
	var i := int(x)
	return t[i] + (t[(i + 1) & (CT_N - 1)] - t[i]) * (x - float(i))

# A choir "ah" (or another vowel's [Hz, width, gain] formants): the harmonic
# series of the pitch shaped by three vowel formants, so the same table sings
# the right vowel whatever note it is built for.
var VOWEL_AH := [[700.0, 130.0, 1.0], [1150.0, 170.0, 0.55], [2650.0, 220.0, 0.22]]

func _choir_table(f0: float, forms: Array = VOWEL_AH) -> PackedFloat32Array:
	var harm := []
	for k in range(1, 36):
		var fk := f0 * float(k)
		if fk > 9000.0:
			break
		var a := 0.02 / float(k)
		for fm in forms:
			var d := (fk - float(fm[0])) / float(fm[1])
			a += float(fm[2]) * exp(-d * d)
		harm.append([k, a])
	return _table(harm)

# A bell, rendered once: inharmonic partials, each with its own decay.
func _bell(f0: float, secs: float, decay: float, amp: float) -> PackedFloat32Array:
	var parts := [[1.0, 1.0, 1.1], [2.0, 0.55, 1.7], [2.4, 0.35, 2.4], [3.0, 0.25, 3.0], [4.5, 0.14, 4.6], [5.33, 0.08, 6.5]]
	var n := int(secs * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for p in parts:
			v += sin(TAU * f0 * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]) * decay)
		b[i] = v * amp * minf(t * 400.0, 1.0)
	return b

# A deep skin drum, rendered once: a pitch drop with a little noise on the hit.
func _drum(amp: float) -> PackedFloat32Array:
	var n := int(0.7 * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		var t := float(i) / RATE
		var f := 46.0 + 70.0 * exp(-t * 22.0)
		b[i] = (sin(TAU * f * t) * exp(-t * 5.5) + _rng.randf_range(-1.0, 1.0) * exp(-t * 60.0) * 0.17) * amp
	return b

# Schroeder reverb: four damped combs in parallel into two allpasses. Returns
# the wet signal only.
func _reverb(src: PackedFloat32Array, rt60: float, damp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(src.size())
	var combs := [1687, 1601, 2053, 2251]
	var cb := []
	var cg := []
	for c in combs:
		var b := PackedFloat32Array()
		b.resize(c)
		cb.append(b)
		cg.append(pow(10.0, -3.0 * float(c) / (rt60 * float(RATE))))
	var a0 := PackedFloat32Array(); a0.resize(347)
	var a1 := PackedFloat32Array(); a1.resize(113)
	var i0 := 0
	var i1 := 0
	var c0: PackedFloat32Array = cb[0]; var c1: PackedFloat32Array = cb[1]
	var c2: PackedFloat32Array = cb[2]; var c3: PackedFloat32Array = cb[3]
	var g0: float = cg[0]; var g1: float = cg[1]; var g2: float = cg[2]; var g3: float = cg[3]
	var l0 := 0.0; var l1 := 0.0; var l2 := 0.0; var l3 := 0.0
	var p0 := 0; var p1 := 0; var p2 := 0; var p3 := 0
	for i in src.size():
		var x := src[i]
		var y0 := c0[p0]; l0 += damp * (y0 - l0); c0[p0] = x + l0 * g0; p0 += 1; if p0 == 1687: p0 = 0
		var y1 := c1[p1]; l1 += damp * (y1 - l1); c1[p1] = x + l1 * g1; p1 += 1; if p1 == 1601: p1 = 0
		var y2 := c2[p2]; l2 += damp * (y2 - l2); c2[p2] = x + l2 * g2; p2 += 1; if p2 == 2053: p2 = 0
		var y3 := c3[p3]; l3 += damp * (y3 - l3); c3[p3] = x + l3 * g3; p3 += 1; if p3 == 2251: p3 = 0
		var acc := (y0 + y1 + y2 + y3) * 0.25
		var q0 := a0[i0]; var v0 := acc + q0 * 0.5; a0[i0] = v0; acc = q0 - v0 * 0.5; i0 += 1; if i0 == 347: i0 = 0
		var q1 := a1[i1]; var v1 := acc + q1 * 0.5; a1[i1] = v1; acc = q1 - v1 * 0.5; i1 += 1; if i1 == 113: i1 = 0
		out[i] = acc
	return out

func _compose_cathedral() -> AudioStreamWAV:
	var bpm := 64.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var bars := 16
	var bar_n := int(RATE * bar)
	var beat_n := int(RATE * beat)
	var n := bar_n * bars
	var dry := PackedFloat32Array()
	var right_extra := PackedFloat32Array()   # what only the right channel gets (choir spread)
	var left_extra := PackedFloat32Array()
	dry.resize(n); right_extra.resize(n); left_extra.resize(n)

	# ---- stops ----
	var principal := _table([[1, 1.0], [2, 0.5], [3, 0.33], [4, 0.2], [5, 0.1], [6, 0.06]])
	var flute := _table([[1, 1.0], [2, 0.14], [3, 0.05]])
	var plenum := _table([[1, 1.0], [2, 0.7], [3, 0.5], [4, 0.45], [6, 0.3], [8, 0.25], [12, 0.1]])

	# ---- harmony: one chord a bar, D minor, cadencing home so the loop is seamless ----
	# [pedal, [manual voices], [choir voices]]
	var D2 := 73.42; var A1 := 55.0; var Bb1 := 58.27; var G1 := 49.0; var F2 := 87.31; var C2 := 65.41
	var chords := [
		[D2, [146.83, 174.61, 220.0, 293.66], [293.66, 349.23, 440.0, 587.33]],   # i
		[Bb1, [174.61, 233.08, 293.66, 349.23], [349.23, 466.16, 587.33, 698.46]], # VI
		[G1, [146.83, 196.0, 233.08, 293.66], [293.66, 392.0, 466.16, 587.33]],   # iv
		[A1, [164.81, 220.0, 277.18, 329.63], [329.63, 440.0, 554.37, 659.26]],   # V
		[D2, [146.83, 174.61, 220.0, 293.66], [293.66, 349.23, 440.0, 587.33]],   # i
		[F2, [174.61, 220.0, 261.63, 349.23], [349.23, 440.0, 523.25, 698.46]],   # III
		[C2, [164.81, 196.0, 261.63, 329.63], [329.63, 392.0, 523.25, 659.26]],   # VII
		[A1, [164.81, 220.0, 277.18, 329.63], [329.63, 440.0, 554.37, 659.26]],   # V
		[D2, [146.83, 174.61, 220.0, 293.66], [293.66, 349.23, 440.0, 587.33]],
		[Bb1, [174.61, 233.08, 293.66, 349.23], [349.23, 466.16, 587.33, 698.46]],
		[G1, [146.83, 196.0, 233.08, 293.66], [293.66, 392.0, 466.16, 587.33]],
		[A1, [164.81, 220.0, 277.18, 329.63], [329.63, 440.0, 554.37, 659.26]],
		[Bb1, [174.61, 233.08, 293.66, 349.23], [349.23, 466.16, 587.33, 698.46]], # VI
		[G1, [146.83, 196.0, 233.08, 293.66], [293.66, 392.0, 466.16, 587.33]],   # iv
		[A1, [164.81, 220.0, 277.18, 329.63], [329.63, 440.0, 554.37, 659.26]],   # V
		[D2, [146.83, 174.61, 220.0, 293.66], [293.66, 349.23, 440.0, 587.33]],   # i, so bar 0 follows cleanly
	]
	var choir_tabs := {}
	for ch in chords:
		for f in ch[2]:
			if not choir_tabs.has(f):
				choir_tabs[f] = _choir_table(float(f))

	# ---- the chant: [dorian degree, beats], expanded to [start, end, freq] ----
	var dorian := [0, 2, 3, 5, 7, 9, 10]
	var chant_a := [[0, 2], [1, 1], [2, 1], [4, 2], [3, 1], [2, 1], [1, 2], [0, 2],
		[2, 1], [1, 1], [-1, 2], [0, 2], [4, 1], [3, 1], [2, 1], [1, 1], [0, 3], [-1, 1], [0, 2], [0, 2]]
	var chant_b := [[4, 2], [5, 1], [4, 1], [2, 2], [3, 1], [4, 1], [5, 2], [4, 2],
		[2, 1], [1, 1], [0, 2], [2, 2], [4, 2], [3, 1], [1, 1], [2, 1], [0, 1], [0, 2], [-1, 1], [0, 3]]
	var chant := []
	var acc := 0.0
	for seq in [chant_a, chant_b]:
		for nt in seq:
			var deg: int = int(nt[0])
			var oct := 0
			while deg < 0:
				deg += 7
				oct -= 1
			var semis: int = int(dorian[deg % 7]) + 12 * (deg / 7) + 12 * oct
			chant.append([acc, acc + float(nt[1]), 293.66 * pow(2.0, float(semis) / 12.0)])
			acc += float(nt[1])
	chant.append([acc, acc + 1000.0, 0.0])   # sentinel: silence past the end

	# ---- one-shots ----
	var great := _bell(73.42, 8.0, 0.45, 0.22)
	var tenor := _bell(293.66, bar, 1.0, 0.14)
	var drum := _drum(0.36)

	# ---- voices: phase accumulators, so changes never click ----
	var ped0 := 0.0; var ped1 := 0.0
	var man := [0.0, 0.0, 0.0, 0.0]
	var cho := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]     # two singers per voice
	var chp := 0.0
	var chant_i := 0
	var chorus := PackedFloat32Array(); chorus.resize(2048)
	var cw := 0
	var inv := 1.0 / RATE
	var pan := [-0.62, 0.62, -0.28, 0.28]

	for i in n:
		if (i & 0xFFFF) == 0 and _abort:
			return null                             # the game is quitting
		var bi := i / bar_n
		var sec := bi / 4
		var ib := i - bi * bar_n                    # sample within the bar
		var tb := float(ib) * inv
		var beat_i := ib / beat_n
		var ibt := ib - beat_i * beat_n
		var t := float(i) * inv
		var ch: Array = chords[bi]
		var edge: float = minf(tb / 0.09, 1.0) * minf((bar - tb) / 0.16, 1.0)
		if bi == bars - 1:
			edge = minf(tb / 0.09, 1.0)             # let the last chord ring into the loop
		var trem := 1.0 + 0.022 * sin(TAU * 5.3 * t)
		var organ := 0.0

		# pedal: 16' + 8' principal on the root
		var pf: float = ch[0]
		ped0 += pf * 0.5 * inv; if ped0 >= 1.0: ped0 -= 1.0
		ped1 += pf * inv; if ped1 >= 1.0: ped1 -= 1.0
		organ += (_tabp(principal, ped0) * 0.55 + _tabp(principal, ped1) * 0.45) * 0.17 * edge

		# manual: principal, or the plenum once the full sections arrive
		var voices: Array = ch[1]
		var stop := principal if sec < 2 else plenum
		var mg := (0.052 if sec < 2 else 0.040) * edge * trem
		var nv: int = 3 if sec < 2 else 4
		for vi in nv:
			var f: float = voices[vi]
			var p: float = man[vi] + f * inv
			if p >= 1.0: p -= 1.0
			man[vi] = p
			organ += _tabp(stop, p) * mg

		# the chant: flute stop, followed with a pointer
		if sec >= 1:
			var cbt := (t - 4.0 * bar) / beat
			while cbt >= float(chant[chant_i][1]):
				chant_i += 1
			var nt: Array = chant[chant_i]
			var f: float = nt[2]
			if f > 0.0:
				chp += f * inv; if chp >= 1.0: chp -= 1.0
				var on := (cbt - float(nt[0])) * beat
				var off := (float(nt[1]) - cbt) * beat
				var env: float = minf(on / 0.05, 1.0) * minf(off / 0.14, 1.0)
				organ += (_tabp(flute, chp) * 0.8 + _tabp(principal, chp) * 0.25) * env * 0.12 * trem

		# chorus on the organ bus: a short delay swept slowly, mixed back in
		chorus[cw] = organ
		var dl := (0.022 + 0.004 * sin(TAU * 0.55 * t)) * RATE
		var rp := float(cw) - dl
		if rp < 0.0: rp += 2048.0
		var ri := int(rp)
		var wet_c: float = chorus[ri] + (chorus[(ri + 1) & 2047] - chorus[ri]) * (rp - float(ri))
		cw = (cw + 1) & 2047
		organ = organ * 0.72 + wet_c * 0.45

		var l := organ
		var r := organ

		# choir: one voice per chord tone, two detuned singers each, spread
		if sec >= 1:
			var cv: Array = ch[2]
			var cg := 0.034 * edge * (0.7 if sec == 1 else 1.0)
			for vi in 4:
				var f: float = cv[vi]
				var tabl: PackedFloat32Array = choir_tabs[f]
				var pa: float = cho[vi * 2] + f * inv
				if pa >= 1.0: pa -= 1.0
				var pb: float = cho[vi * 2 + 1] + f * 1.0045 * inv
				if pb >= 1.0: pb -= 1.0
				cho[vi * 2] = pa
				cho[vi * 2 + 1] = pb
				var v := (_tabp(tabl, pa) + _tabp(tabl, pb)) * cg
				var pn: float = pan[vi]
				l += v * (1.0 - pn) * 0.5
				r += v * (1.0 + pn) * 0.5

		# bells: the great bell at the top of the loop and of the full section,
		# the tenor bell on every bar once the organ is out
		if (bi == 0 or bi == 8) and ib < great.size():
			var g := great[ib]
			l += g * 0.85; r += g
		if sec >= 2 and ib < tenor.size():
			var tn := tenor[ib]
			l += tn * 0.9; r += tn
		# the drum on 1 and 3 through the full sections
		if sec >= 2 and (beat_i == 0 or beat_i == 2) and ibt < drum.size():
			var d := drum[ibt]
			l += d; r += d

		dry[i] = (l + r) * 0.5
		left_extra[i] = l - dry[i]
		right_extra[i] = r - dry[i]

	# ---- the room: one reverb on the mono sum, the right channel reads it a
	# few milliseconds late so the tail has width ----
	var wet := _reverb(dry, 3.8, 0.28)
	var haas := int(RATE * 0.011)
	var left := PackedFloat32Array(); left.resize(n)
	var right := PackedFloat32Array(); right.resize(n)
	var tail := int(RATE * 2.5)
	for i in n:
		var wl := wet[i]
		var wr := wet[i - haas] if i >= haas else 0.0
		# feed the end of the tail into the head so the loop point is a room, not a cut
		if i < tail:
			var k := 1.0 - float(i) / float(tail)
			wl += wet[n - tail + i] * k
			wr += wet[n - tail + i] * k
		left[i] = tanh(((dry[i] + left_extra[i]) * 0.80 + wl * 0.58) * 1.15)
		right[i] = tanh(((dry[i] + right_extra[i]) * 0.80 + wr * 0.58) * 1.15)
	# normalise: the soft clip above leaves the peak wherever the bell lands,
	# so bring the loudest sample to a fixed level rather than guessing the gain
	var peak := 0.0
	for i in n:
		peak = maxf(peak, maxf(absf(left[i]), absf(right[i])))
	var g := 0.92 / maxf(peak, 0.05)
	for i in n:
		left[i] *= g
		right[i] *= g
	return _wav_loop_stereo(left, right)

func _wav_loop_stereo(l: PackedFloat32Array, r: PackedFloat32Array) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	Build.props(s, {
		format = AudioStreamWAV.FORMAT_16_BITS, mix_rate = RATE, stereo = true,
		loop_mode = AudioStreamWAV.LOOP_FORWARD, loop_begin = 0, loop_end = l.size() - 1,
	})
	var bytes := PackedByteArray()
	bytes.resize(l.size() * 4)
	for i in l.size():
		bytes.encode_s16(i * 4, int(clampf(l[i], -1.0, 1.0) * 32767.0))
		bytes.encode_s16(i * 4 + 2, int(clampf(r[i], -1.0, 1.0) * 32767.0))
	s.data = bytes
	return s

func _compose_mire() -> AudioStreamWAV:
	var bpm := 88.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var bars := 16
	var n := int(RATE * bar * float(bars))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var roots := [73.42, 58.27, 73.42, 55.0]                      # D2 Bb1 D2 A1
	var triads := [
		[146.83, 174.61, 220.0],   # Dm
		[116.54, 146.83, 174.61],  # Bb
		[146.83, 174.61, 220.0],   # Dm
		[110.0, 138.59, 164.81],   # A
	]
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var bi := int(t / bar)
		var sec := bi / 4
		var ci := bi % 4
		var tb := t - float(bi) * bar
		var bf := tb / beat
		var beat_i := int(bf)
		var bt := (bf - float(beat_i)) * beat
		var st8 := fposmod(tb, beat * 0.5)
		var root: float = roots[ci]
		var tri = triads[ci]
		var s := 0.0
		# murky low-passed detuned-saw drone bed
		var dn := _saw(root * t) * 0.5 + _saw(root * 1.005 * t) * 0.5
		lp += 0.08 * (dn - lp)
		s += lp * 0.14
		# eerie slow high glimmer
		var gl := 0.0
		for f in tri:
			gl += sin(TAU * float(f) * 4.0 * t)
		s += gl * (0.5 + 0.5 * sin(TAU * t / (bar * 4.0))) * 0.008
		# slow heartbeat kick on 1
		if beat_i == 0:
			var kf := 120.0 * exp(-bt * 26.0) + 40.0
			s += sin(TAU * kf * bt) * exp(-bt * 5.0) * 0.5
		# a wet thud on 3
		if sec >= 1 and beat_i == 2:
			lp2 += 0.4 * (_rng.randf_range(-1.0, 1.0) - lp2)
			s += lp2 * exp(-bt * 22.0) * 0.22
		# menacing off-beat bass pluck
		if sec >= 2 and int(bf * 2.0) % 2 == 1:
			var bhz := root * 2.0
			var benv := minf(st8 * 200.0, 1.0) * exp(-st8 * 6.0)
			s += (_saw(bhz * t) * 0.6 + sin(TAU * bhz * t) * 0.4) * benv * 0.1
		# sputtering swamp-gas ticks
		if sec >= 2 and _rng.randf() < 0.02:
			s += _rng.randf_range(-1.0, 1.0) * 0.06
		if sec >= 3:
			s += _rng.randf_range(-1.0, 1.0) * exp(-st8 * 70.0) * 0.025
		if bi == bars - 1:
			var rr := tb / bar
			s += _rng.randf_range(-1.0, 1.0) * rr * rr * 0.06
		buf[i] = s
	return _finish(buf, 1.35, 0.24, 0.28)

# ---------------------------------------------------- 21 · NOTHING CONTAINED
# Breachsite: 80 BPM, C minor. The shaft's machine hum, its second harmonic
# buzzing; the air breathing up it; a dead alarm still sounding its two notes
# every other bar, flat; steel struck somewhere below on no beat you can
# count. Then a slow pulse under it, a low tom and a rail hammered on the four,
# the alarm doubled a fifth up, an eighth-note figure in the bass, and in the
# last bar the air rising up the shaft again.
func _compose_breach() -> AudioStreamWAV:
	var bpm := 80.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var bars := 16
	var n := int(RATE * bar * float(bars))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var roots := [65.41, 65.41, 51.91, 58.27]       # C2 C2 Ab1 Bb1
	var figure := [1.0, 1.0, 1.5, 1.0, 1.189, 1.0, 1.5, 2.0]
	var hum_lp := 0.0
	var air := 0.0
	var air_lo := 0.0
	var tom_lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var bi := int(t / bar)
		var sec := bi / 4
		var tb := t - float(bi) * bar
		var bf := tb / beat
		var beat_i := int(bf)
		var bt := (bf - float(beat_i)) * beat
		var root: float = roots[bi % 4]
		var s := 0.0
		# the hum
		var hum := sin(TAU * root * t) * 0.6 + sin(TAU * root * 2.0 * t + 0.4) * 0.32 + _saw(root * 3.0 * t) * 0.1
		hum_lp += 0.06 * (hum - hum_lp)
		s += hum_lp * (0.15 + 0.03 * float(sec))
		# the air up the shaft
		var nz := _rng.randf_range(-1.0, 1.0)
		air += 0.03 * (nz - air)
		air_lo += 0.003 * (nz - air_lo)
		s += (air - air_lo) * (0.5 + 0.5 * sin(TAU * t / (bar * 2.0) - 1.2)) * 0.45
		# the dead alarm: two falling notes every other bar, flat
		if bi % 2 == 0 and bf < 2.0:
			var note := (523.25 if bf < 1.0 else 392.0) * 0.982
			var env := minf(bt * 30.0, 1.0) * exp(-bt * 2.2)
			s += (_sqr(note * t, 0.42) * 0.4 + sin(TAU * note * t) * 0.6) * env * 0.055
			if sec >= 2:
				s += sin(TAU * note * 1.5 * t) * env * 0.03
		# the pulse, from the second section: a soft low kick on the one and the three
		if sec >= 1 and (beat_i == 0 or beat_i == 2):
			s += sin(TAU * (90.0 * exp(-bt * 20.0) + 38.0) * bt) * exp(-bt * 6.0) * 0.24
		# the third: a low tom on the and of two, a rail hammered on the four
		if sec >= 2:
			if beat_i == 1 and bt >= beat * 0.5:
				var tt := bt - beat * 0.5
				tom_lp += 0.3 * (_rng.randf_range(-1.0, 1.0) - tom_lp)
				s += (sin(TAU * (110.0 * exp(-tt * 9.0) + 60.0) * tt) * 0.7 + tom_lp * 0.3) * exp(-tt * 7.0) * 0.28
			if beat_i == 3:
				s += (sin(TAU * 612.0 * bt) * 0.5 + sin(TAU * 1689.0 * bt) * 0.3 + _rng.randf_range(-1.0, 1.0) * 0.4) * exp(-bt * 16.0) * 0.11
		# the fourth: the figure in the bass
		if sec >= 3:
			var e8 := fposmod(tb, beat * 0.5)
			var bhz := root * 2.0 * float(figure[int(bf * 2.0) % 8])
			s += (_saw(bhz * t) * 0.5 + sin(TAU * bhz * t) * 0.5) * minf(e8 * 200.0, 1.0) * exp(-e8 * 7.0) * 0.07
		if bi == bars - 1:
			var rr := tb / bar
			s += _rng.randf_range(-1.0, 1.0) * rr * rr * 0.05
		buf[i] = s
	# steel, struck somewhere below: a ring of inharmonic partials now and then
	var at := beat * 0.7
	while at < bar * float(bars) - 2.4:
		var f := _rng.randf_range(170.0, 430.0)
		var wgt := _rng.randf_range(0.4, 1.0)
		var i0 := int(at * RATE)
		for k in int(2.2 * RATE):
			var dt := float(k) / RATE
			var ring := sin(TAU * f * dt) * exp(-dt * 2.6) + sin(TAU * f * 2.76 * dt) * exp(-dt * 4.4) * 0.55 \
				+ sin(TAU * f * 5.4 * dt) * exp(-dt * 8.0) * 0.35 + sin(TAU * f * 8.93 * dt) * exp(-dt * 13.0) * 0.2
			buf[i0 + k] += ring * wgt * minf(dt * 300.0, 1.0) * 0.085
		at += _rng.randf_range(beat * 1.3, beat * 4.6)
	return _finish(buf, 1.3, 0.32, 0.3)

# ------------------------------------------------------------ 24 · LAST LIGHT
# Fallback's (main.gd level 14, 2026-12-09): a last stand in D minor at 104,
# i-i-VI-VII a chord every two bars. A low drone and a held chord of soft saws
# under all of it, a glass bell on each chord, and a heartbeat in the kick (the
# one, and a quick second after it); then a plucked ostinato in eighths
# (D D F D E D C D) and toms on the four; then war drums on every beat with a
# snare on two and four, the ostinato an octave up, the chord swelling, and a
# call over it, falling. Water drips into the dark throughout and comes back
# off the rock.
#
#   bars 0-7    the drone, the chord, the bell, the heartbeat, the drips
#   bars 8-15   the ostinato, the toms
#   bars 16-23  the drums and snare, the swell, the call
func _compose_fallback() -> AudioStreamWAV:
	var bpm := 104.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var bars := 24
	var n := int(RATE * bar * float(bars))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var roots := [73.42, 73.42, 58.27, 65.41]       # D2 D2 Bb1 C2
	var chords := [[146.83, 174.61, 220.0], [146.83, 174.61, 220.0], [116.54, 146.83, 174.61], [130.81, 164.81, 196.0]]
	var bells := [587.33, 698.46, 466.16, 523.25]   # D5 F5 Bb4 C5
	var figure := [1.0, 1.0, 1.189, 1.0, 1.122, 1.0, 0.891, 1.0]
	var calls := [440.0, 349.23, 293.66]
	var drone_lp := 0.0
	var pad_lp := 0.0
	var pad_lp2 := 0.0
	var pl_lp := 0.0
	var tom_lp := 0.0
	var sn_lp := 0.0
	var call_lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var bi := int(t / bar)
		var sec := bi / 8
		var tb := t - float(bi) * bar
		var bf := tb / beat
		var beat_i := int(bf)
		var bt := (bf - float(beat_i)) * beat
		var ci := (bi / 2) % 4
		var root: float = roots[ci]
		var tc := t - float(bi - bi % 2) * bar          # time into the chord
		var s := 0.0
		# the drone
		var dr := sin(TAU * 36.71 * t) * 0.5 + sin(TAU * 55.0 * 1.002 * t) * 0.3 + _saw(73.42 * 0.998 * t) * 0.2
		drone_lp += 0.05 * (dr - drone_lp)
		s += drone_lp * 0.13
		# the chord: soft saws, detuned, through a filter that opens as the sections build
		var pad := 0.0
		for f: float in chords[ci]:
			pad += _saw(f * t) + _saw(f * 1.006 * t) * 0.7
		var cut := 0.05 + 0.03 * float(sec) + 0.02 * sin(TAU * t / (bar * 2.0))
		pad_lp += cut * (pad - pad_lp)
		pad_lp2 += cut * (pad_lp - pad_lp2)
		var pad_amp := 0.05 + 0.015 * float(sec)
		if sec >= 2:
			pad_amp += 0.03 * sin(PI * tc / (bar * 2.0))
		s += pad_lp2 * pad_amp * minf(tc * 4.0, 1.0)
		# the bell on each chord: a struck glass, two inharmonic partials over the note
		var bh: float = bells[ci]
		s += (sin(TAU * bh * tc) + sin(TAU * bh * 2.76 * tc) * 0.35 * exp(-tc * 3.0) + sin(TAU * bh * 5.4 * tc) * 0.12 * exp(-tc * 6.0)) * exp(-tc * 1.1) * minf(tc * 800.0, 1.0) * 0.07
		# the heartbeat
		if beat_i == 0 or (sec >= 1 and beat_i == 2):
			s += sin(TAU * (90.0 * exp(-bt * 22.0) + 48.0) * bt) * exp(-bt * 7.0) * 0.34
		if beat_i == 0 and bt > beat * 0.28:
			var t2 := bt - beat * 0.28
			s += sin(TAU * (80.0 * exp(-t2 * 22.0) + 45.0) * t2) * exp(-t2 * 8.0) * 0.22
		# the ostinato and the toms
		if sec >= 1:
			var e8 := fposmod(tb, beat * 0.5)
			var hz := root * 4.0 * float(figure[int(bf * 2.0) % 8]) * (2.0 if sec >= 2 else 1.0)
			var pl := _saw(hz * t) * 0.6 + _sqr(hz * t, 0.3) * 0.3 + sin(TAU * hz * t) * 0.3
			pl_lp += (0.25 + 0.5 * exp(-e8 * 20.0)) * (pl - pl_lp)
			s += pl_lp * minf(e8 * 300.0, 1.0) * exp(-e8 * 7.0) * 0.19
			if beat_i == 3:
				var tt := fposmod(bt, beat * 0.5)
				tom_lp += 0.3 * (_rng.randf_range(-1.0, 1.0) - tom_lp)
				var hzt := 120.0 if bt < beat * 0.5 else 92.0
				s += (sin(TAU * (hzt * exp(-tt * 7.0) + 60.0) * tt) * 0.75 + tom_lp * 0.35) * exp(-tt * 6.0) * 0.3
		# the drums and snare, the call
		if sec >= 2:
			s += sin(TAU * (70.0 * exp(-bt * 14.0) + 50.0) * bt) * exp(-bt * 5.0) * 0.2
			if beat_i == 1 or beat_i == 3:
				var nz := _rng.randf_range(-1.0, 1.0)
				sn_lp += 0.5 * (nz - sn_lp)
				s += ((nz - sn_lp) * 0.8 + sin(TAU * 190.0 * bt) * 0.4) * exp(-bt * 14.0) * 0.22
			var e16 := fposmod(tb, beat * 0.25)
			var hn := _rng.randf_range(-1.0, 1.0)
			s += hn * exp(-e16 * 90.0) * 0.025
			if bi % 2 == 1 and beat_i < 3:
				var chz: float = calls[beat_i] * (1.0 + 0.005 * sin(TAU * 5.5 * t))
				var cw := _saw(chz * t) * 0.6 + _sqr(chz * t, 0.5) * 0.25 + _saw(chz * 2.0 * t) * 0.15
				call_lp += 0.18 * (cw - call_lp)
				s += call_lp * minf(bt * 12.0, 1.0) * (0.55 + 0.45 * exp(-bt * 2.0)) * 0.16
		buf[i] = s
	# water, dripping into the dark: a pluck rising in pitch, and twice more off the rock
	var at := beat * 0.4
	while at < bar * float(bars) - 1.2:
		var f0 := _rng.randf_range(900.0, 1600.0)
		var wgt := _rng.randf_range(0.5, 1.0)
		for echo: Array in [[0.0, 1.0], [0.23, 0.4], [0.51, 0.18]]:
			var i0 := int((at + float(echo[0])) * RATE)
			for k in int(0.09 * RATE):
				var dt := float(k) / RATE
				var ph := TAU * (f0 * dt + f0 * 1.4 * dt * dt / 0.09 * 0.5)
				buf[i0 + k] += sin(ph) * exp(-dt * 50.0) * minf(dt * 2000.0, 1.0) * wgt * float(echo[1]) * 0.16
		at += _rng.randf_range(beat * 1.1, beat * 5.0)
	# (the loop's seam eased: the held voices' phases don't meet across it)
	var ease := int(0.03 * RATE)
	for k in ease:
		buf[k] *= float(k) / float(ease)
		buf[n - 1 - k] *= float(k) / float(ease)
	return _finish(buf, 1.25, 0.34, 0.24)

# ------------------------------------------------------- 26 · THE GREAT GUN
# The Emplacement's (main.gd level 16, 2026-12-18): a machine's march in G minor,
# in slow twelve-eight at 76, a chord a bar over i-i-VI-iv, i-VII-VI-V (the last
# a major D, so it leans back into the start). What it is made of is what is out
# there: steel struck on steel, low strings grinding round in threes like a
# breech being wound, timpani, men's voices held low; then the brass, and drums
# under it. The gun itself on each section's downbeat, and its echo off the city.
#
#   bars 0-7    the drone, the timpani, the steel; the strings from bar 4
#   bars 8-15   the strings, the voices
#   bars 16-23  the brass and the drums over all of it
func _em_string(f: float, hard: float) -> PackedFloat32Array:
	var n := int(0.42 * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var p0 := 0.0
	var p1 := 0.37
	var p2 := 0.71
	var l1 := 0.0
	var l2 := 0.0
	for i in n:
		var t := float(i) / RATE
		p0 = fposmod(p0 + f / RATE, 1.0)
		p1 = fposmod(p1 + f * 1.006 / RATE, 1.0)
		p2 = fposmod(p2 + f * 0.5 / RATE, 1.0)
		var x := _saw(p0) + _saw(p1) * 0.8 + _saw(p2) * 0.5
		var a := 0.04 + (0.1 + 0.22 * hard) * exp(-t * 13.0)      # (the bow's bite, then the string)
		l1 += a * (x - l1)
		l2 += a * 1.6 * (l1 - l2)
		b[i] = tanh(l2 * 1.5) * minf(t * 130.0, 1.0) * exp(-t * 6.5) * (1.0 - smoothstep(0.34, 0.42, t))
	return b

# Men's voices on one note, three to a part, none quite together.
func _em_men(f: float, secs: float) -> PackedFloat32Array:
	var tab := _choir_table(f, [[420.0, 110.0, 1.0], [760.0, 120.0, 0.5], [2500.0, 260.0, 0.1]])
	var n := int((secs + 0.9) * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := [0.0, 0.33, 0.7]
	var det := [0.9965, 1.0, 1.0042]
	var rate := [4.6, 5.1, 4.2]
	for i in n:
		var t := float(i) / RATE
		var x := 0.0
		for k in 3:
			ph[k] = fposmod(float(ph[k]) + f * float(det[k]) * (1.0 + 0.0045 * sin(TAU * float(rate[k]) * t + float(k) * 2.0)) / RATE, 1.0)
			x += _tabp(tab, float(ph[k]))
		b[i] = x * 0.33 * smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(secs - 0.1, secs + 0.88, t))
	return b

func _compose_emplacement() -> AudioStreamWAV:
	var beat := 60.0 / 76.0                             # (a dotted crotchet: three quavers)
	var q := beat / 3.0
	var bar := beat * 4.0
	var bars := 24
	var n := int(RATE * bar * float(bars))
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	var wet := PackedFloat32Array()
	left.resize(n)
	right.resize(n)
	wet.resize(n)
	const G1 := 48.999
	var hz := func(semi: int) -> float: return G1 * pow(2.0, float(semi) / 12.0)
	var roots := [0, 0, 8, 5, 0, 10, 8, 7]              # G G Eb C, G F Eb D (over G1)
	var thirds := [3, 3, 4, 3, 3, 4, 4, 4]
	# the strings' bar: semitones over the root, the last three turning toward the next
	var figure := [0, 0, 3, 0, 0, 2, 0, 0, 3, 7, 3, 2]
	# the drone: G and D far down, breathing over four bars
	var d1 := 0.0
	var dl := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _saw(G1 * t) + _saw(G1 * 1.4983 * t) * 0.5 + _saw(G1 * 1.003 * t) * 0.8
		dl += 0.02 * (x - dl)
		d1 = dl * (0.075 + 0.03 * sin(TAU * t / (bar * 4.0)))
		left[i] += d1 + sin(TAU * G1 * t) * 0.05
		right[i] += d1 + sin(TAU * G1 * t) * 0.05
	# the steel: three bars of it, each struck its own way
	var steel: Array = []
	for e: Array in [[318.0, 1.5], [402.0, 1.1], [247.0, 2.1]]:
		var b := PackedFloat32Array()
		b.resize(int(float(e[1]) * RATE))
		var f: float = e[0]
		for i in b.size():
			var t := float(i) / RATE
			var v := 0.0
			for p: Array in [[1.0, 0.6, 3.2], [2.32, 1.0, 4.6], [3.87, 0.8, 6.5], [5.41, 0.55, 10.0], [7.93, 0.35, 17.0]]:
				v += sin(TAU * f * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]) * 1.6 / float(e[1]))
			b[i] = (v * 0.3 + _rng.randf_range(-1.0, 1.0) * exp(-t * 190.0) * 0.8) * minf(t * 1500.0, 1.0)
		steel.append(b)
	var timp := {}
	var bow := {}
	var men := {}
	var skin := _drum(1.0)
	for bi in bars:
		var c := bi % 8
		var sec := bi / 8
		var root: int = roots[c]
		var at := float(bi) * bar
		# the timpani: the one, and a pickup of three into it; a roll up at each section's end
		var troot := root if root < 6 else root - 12
		if not timp.has(troot):
			var b := PackedFloat32Array()
			b.resize(int(1.7 * RATE))
			var f: float = hz.call(troot + 12)
			var lp := 0.0
			for i in b.size():
				var t := float(i) / RATE
				lp += 0.2 * (_rng.randf_range(-1.0, 1.0) - lp)
				b[i] = (sin(TAU * f * (1.0 + 0.04 * exp(-t * 30.0)) * t) * exp(-t * 2.6) + sin(TAU * f * 1.5 * t) * 0.45 * exp(-t * 4.0) + sin(TAU * f * 1.98 * t) * 0.25 * exp(-t * 6.0) + lp * exp(-t * 34.0)) * minf(t * 700.0, 1.0)
			timp[troot] = b
		_lay(left, right, wet, timp[troot], int(at * RATE), 0.3, -0.15, 0.5)
		for k in 3:
			_lay(left, right, wet, timp[troot], int((at + beat * 3.0 + q * float(k)) * RATE), 0.1 + 0.05 * float(k), -0.15, 0.5)
		if c == 7:
			for k in 12:
				_lay(left, right, wet, timp[troot], int((at + beat * 2.0 + q * 0.5 * float(k)) * RATE), 0.03 + 0.017 * float(k), 0.1, 0.5)
		# the steel: off the beat and unhurried, then driven
		var blows := [[6, 0, 0.5], [9, 1, 0.3]] if sec == 0 else [[3, 0, 0.42], [8, 2, 0.2], [9, 1, 0.4]]
		if sec == 2:
			blows = [[3, 0, 0.5], [5, 2, 0.22], [8, 2, 0.26], [9, 1, 0.5], [11, 2, 0.2]]
		if bi % 2 == 1:
			blows.append([10, 2, 0.16])
		for b: Array in blows:
			_lay(left, right, wet, steel[b[1]], int((at + q * float(b[0])) * RATE), float(b[2]) * 0.3 * _rng.randf_range(0.85, 1.1), [0.5, -0.45, 0.2][b[1]], 0.7)
		# the strings, round and round in threes
		if bi >= 4:
			for k in 12:
				var up: int = figure[k]
				if up == 3:
					up = thirds[c]
				var note := root + 12 + up
				if note > 22:
					note -= 12
				var hard := 1.0 if k % 3 == 0 else 0.35
				var key := note * 2 + int(hard)
				if not bow.has(key):
					bow[key] = _em_string(hz.call(note), hard)
				var g := (0.22 + 0.06 * float(sec)) * (1.0 if k % 3 == 0 else 0.66) * (0.6 if bi < 6 else 1.0)
				_lay(left, right, wet, bow[key], int((at + q * float(k)) * RATE), g, -0.3, 0.2)
				if sec == 2:                                        # (and the violas over them)
					var hi := note + 12
					if not bow.has(hi * 2 + int(hard)):
						bow[hi * 2 + int(hard)] = _em_string(hz.call(hi), hard)
					_lay(left, right, wet, bow[hi * 2 + int(hard)], int((at + q * float(k)) * RATE), g * 0.45, 0.35, 0.3)
		# the men: root, fifth, and the third over them
		if sec >= 1:
			var parts := [[root + 12 if root < 8 else root, 0.0], [(root + 7) % 12 + 12, -0.5], [(root + int(thirds[c])) % 12 + 24, 0.45]]
			for p: Array in parts:
				if not men.has(p[0]):
					men[p[0]] = _em_men(hz.call(p[0]), bar)
				_lay(left, right, wet, men[p[0]], int((at - 0.2) * RATE), (0.17 if sec == 1 else 0.2), p[1], 0.8)
		# the drums under the last of it
		if sec == 2:
			for k in [0, 3, 6, 8, 9, 11]:
				_lay(left, right, wet, skin, int((at + q * float(k)) * RATE), 0.34 if k % 6 == 0 else 0.19, 0.0, 0.35)
	# the brass: the tune, low, in eight bars (semitones over G1, from which quaver, how many)
	var tune := [[24, 0, 9], [27, 9, 3], [26, 12, 9], [22, 21, 3], [20, 24, 6], [24, 30, 6], [27, 36, 9], [29, 45, 3],
			[31, 48, 9], [29, 57, 3], [29, 60, 6], [26, 66, 6], [27, 72, 6], [24, 78, 3], [22, 81, 3], [26, 84, 12]]
	for e: Array in tune:
		var secs := float(e[2]) * q - 0.12
		var a := _wyn_horn(hz.call(e[0]), secs)
		var low := _wyn_horn(hz.call(int(e[0]) - 12), secs)
		var i0 := int((bar * 16.0 + float(e[1]) * q) * RATE)
		_lay(left, right, wet, a, i0, 0.27, 0.25, 0.6)
		_lay(left, right, wet, low, i0, 0.24, -0.1, 0.45)
	# the gun, a section each, and what comes back off the city
	for e: Array in [[0.0, 0.5], [8.0, 0.42], [16.0, 0.62], [3.06, 0.1], [11.06, 0.08], [19.06, 0.12]]:
		var b := PackedFloat32Array()
		b.resize(int(3.2 * RATE))
		var lp := 0.0
		for i in b.size():
			var t := float(i) / RATE
			lp += 0.03 * (_rng.randf_range(-1.0, 1.0) - lp)
			b[i] = (sin(TAU * (31.0 * t + 4.5 * (1.0 - exp(-t * 9.0)))) * exp(-t * 1.7) + lp * 5.0 * exp(-t * 1.5)) * minf(t * 250.0, 1.0)
		_lay(left, right, wet, b, int(float(e[0]) * bar * RATE), e[1], 0.0, 0.5)
	var room := _reverb(wet, 2.8, 0.35)
	var peak := 0.001
	var shift := int(0.013 * RATE)
	for i in n:
		left[i] = tanh((left[i] + room[i] * 0.16) * 1.15)
		right[i] = tanh((right[i] + room[(i - shift + n) % n] * 0.16) * 1.15)
		peak = maxf(peak, maxf(absf(left[i]), absf(right[i])))
	var ease := int(0.02 * RATE)                         # (the drone's phases don't meet across the seam)
	for i in n:
		var g := 0.9 / peak
		if i < ease:
			g *= float(i) / float(ease)
		elif i > n - ease:
			g *= float(n - i) / float(ease)
		left[i] *= g
		right[i] *= g
	return _wav_loop_stereo(left, right)

# ------------------------------------------------------------ 22 · AIR RAID
# The city's (main.gd level 13): a war march in D minor at 128 over i-VI-III-VII
# (D minor, B-flat, F, C). Low strings held on the chord swell up and
# back over a snare march and timpani to open it; then a four-floor kick pumping a distorted saw bass in
# octave eighths, staccato strings in sixteenths, the march on the backbeat,
# hats; then a brass line over it, grim and falling; a breakdown back to the
# pad, the strings alone and a snare roll building; then all of it, the brass
# an octave up. A shell's impact on every section's downbeat. (Asked for
# 2026-11-29: "the city needs theme music fitting it"; its first score, a drone
# and far guns, read as no music at all. Its siren, in the opening and the
# breakdown, came out 2026-12-07, asked for: "unbearable".)
#
#   bars 0-7    the pad, the timpani, the march; the bass from bar 4
#   bars 8-15   the beat, the bass, the strings
#   bars 16-23  the brass
#   bars 24-27  the breakdown: the pad again, the strings, the roll
#   bars 28-31  everything, the brass an octave up
func _compose_city() -> AudioStreamWAV:
	var bpm := 128.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var bars := 32
	var n := int(RATE * bar * float(bars))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var roots := [73.42, 58.27, 87.31, 65.41]                   # D2 Bb1 F2 C2
	var thirds := [3, 4, 4, 4]                                   # minor on D, major on the rest
	var figure := [0, 0, 12, 0, 7, 0, 12, 10]                    # the bass's eighths, semitones over the root
	var arp := [0, 12, 7, 12, 3, 12, 7, 15, 0, 12, 7, 19, 3, 15, 7, 12]   # the strings' sixteenths (3: the chord's third)
	# the brass: [semitones from D4, beats], four bars
	var line := [[0, 2.0], [3, 1.0], [5, 1.0], [7, 3.0], [5, 1.0], [3, 2.0], [2, 1.0], [0, 1.0], [-2, 2.0], [0, 2.0]]
	var inv := 1.0 / float(RATE)
	var kick_ph := 0.0
	var bass_ph := 0.0
	var bass_ph2 := 0.0
	var bass_lp := 0.0
	var str_ph := 0.0
	var str_lp := 0.0
	var pad_f: Array = []                                      # the pad's voices by chord: root, fifth and octave from the third octave, the chord's third over it, and the root again a touch sharp
	for c in 4:
		var r2: float = roots[c] * 2.0
		pad_f.append([r2, r2 * 1.4983, r2 * 2.0, r2 * 2.0 * pow(2.0, float(thirds[c]) / 12.0), r2 * 1.006])
	var pad_ph := [0.0, 0.0, 0.0, 0.0, 0.0]
	var pad_lp := 0.0
	var brass_ph := [0.0, 0.0, 0.0]
	var brass_lp := 0.0
	var hat_lp := 0.0
	var snr_lp := 0.0
	for i in n:
		var t := float(i) * inv
		var bi := int(t / bar)
		var tb := t - float(bi) * bar
		var bf := tb / beat
		var beat_i := int(bf)
		var bt := (bf - float(beat_i)) * beat                  # into the beat
		var chord := bi % 4
		var root: float = roots[chord]
		var full := bi >= 8 and not (bi >= 24 and bi < 28)    # the beat is in
		var s := 0.0
		# ---- the kick, and its pump on everything else ----
		var pump := 1.0
		if full:
			var kf := 48.0 + 120.0 * exp(-bt * 32.0)
			kick_ph += kf * inv
			kick_ph -= floorf(kick_ph)
			s += sin(TAU * kick_ph) * exp(-bt * 7.5) * 0.62
			pump = 0.35 + 0.65 * smoothstep(0.0, beat * 0.42, bt)
		var m := 0.0                                           # what pumps
		# ---- the bass: distorted saws in octave eighths, from bar 4 ----
		if bi >= 4:
			var e8 := int(bf * 2.0)
			var e8t := (bf * 2.0 - float(e8)) * beat * 0.5
			var bhz := root * pow(2.0, float(figure[e8 % 8]) / 12.0)
			bass_ph += bhz * inv
			bass_ph -= floorf(bass_ph)
			bass_ph2 += bhz * 1.006 * inv
			bass_ph2 -= floorf(bass_ph2)
			var raw := (_saw(bass_ph) + _saw(bass_ph2)) * 0.5
			bass_lp += (0.08 + 0.18 * exp(-e8t * 9.0)) * (raw - bass_lp)
			var benv := minf(e8t * 150.0, 1.0) * (0.55 + 0.45 * exp(-e8t * 5.0))
			m += tanh(bass_lp * 2.6) * benv * 0.3 + sin(TAU * bhz * 0.5 * t) * benv * 0.18
		# ---- the strings: staccato sixteenths on the chord, brightening ----
		if bi >= 8:
			var s16 := int(bf * 4.0)
			var s16t := (bf * 4.0 - float(s16)) * beat * 0.25
			var semi: int = arp[s16 % 16]
			if semi == 3 or semi == 15:
				semi += int(thirds[chord]) - 3
			var shz := root * 4.0 * pow(2.0, float(semi) / 12.0)
			str_ph += shz * inv
			str_ph -= floorf(str_ph)
			var bright := 0.12 + 0.1 * clampf(float(bi - 8) / 16.0, 0.0, 1.0)
			str_lp += bright * (_saw(str_ph) - str_lp)
			m += str_lp * exp(-s16t * 26.0) * (0.13 if not (bi >= 24 and bi < 28) else 0.17)
		s += m * pump
		# ---- the snare: the march (eighths, accented, under a blanket) in the
		# opening and the breakdown, the backbeat with the beat, a roll into each
		# section ----
		var nz := _rng.randf_range(-1.0, 1.0)
		snr_lp += 0.45 * (nz - snr_lp)
		var snare := 0.0
		var roll := bi % 8 == 7 and beat_i >= 2
		if roll:
			var r32 := fposmod(bf * 8.0, 1.0) * beat * 0.125
			snare = exp(-r32 * 60.0) * (0.04 + 0.12 * (bf - 2.0) / 2.0)
		elif full:
			if beat_i == 1 or beat_i == 3:
				snare = exp(-bt * 14.0) * 0.26
		else:
			var e8 := fposmod(bf * 2.0, 1.0) * beat * 0.5
			var step := int(bf * 2.0) % 8
			if step != 3 and step != 7:
				snare = exp(-e8 * 30.0) * (0.12 if step == 0 or step == 4 else 0.06)
		s += (snr_lp * 0.8 + sin(TAU * 190.0 * bt) * 0.3) * snare
		# ---- hats: on the off-eighths, an open one on the and of four ----
		if full:
			hat_lp += 0.6 * (nz - hat_lp)
			var hp := nz - hat_lp
			var off := fposmod(bf * 2.0, 1.0)
			if off >= 0.5:
				var ht := (off - 0.5) * beat * 0.5
				s += hp * exp(-ht * (12.0 if beat_i == 3 else 55.0)) * 0.08
		# ---- the pad and the timpani, in the opening and the breakdown (where an
		# air-raid siren wound up and down until 2026-12-07): low strings held on
		# the chord, swelling up and back every two bars, and a drum on one and
		# three (on one alone in the breakdown) ----
		if bi < 8 or (bi >= 24 and bi < 28):
			var cyc := fposmod(t, bar * 2.0) / (bar * 2.0)
			var swell := sin(PI * cyc)
			var pf: Array = pad_f[chord]
			var pv := 0.0
			for k in 5:
				var ph: float = pad_ph[k] + float(pf[k]) * inv
				ph -= floorf(ph)
				pad_ph[k] = ph
				pv += _saw(ph)
			pad_lp += (0.07 + 0.12 * swell) * (pv / 5.0 - pad_lp)
			s += pad_lp * (0.4 + 0.6 * swell) * (0.5 if bi < 8 else 0.3)
			var half := fposmod(tb, beat * 2.0)
			if bi < 8 or tb < beat * 2.0:
				var tt := tb if bi >= 24 else half
				var tf := root * 2.0 * (1.0 + 0.05 * exp(-tt * 18.0))
				var hit := 0.3 if (bi >= 24 or tb < beat * 2.0) else 0.17
				s += sin(TAU * tf * tt) * exp(-tt * 4.2) * minf(tt * 400.0, 1.0) * hit
		# ---- the brass: from bar 16 (not in the breakdown), an octave up at the end ----
		if (bi >= 16 and bi < 24) or bi >= 28:
			var pb := fposmod(t / beat, 16.0)
			var acc := 0.0
			for nt: Array in line:
				var nb: float = nt[1]
				if pb < acc + nb:
					var into := (pb - acc) * beat
					var f := 293.66 * pow(2.0, float(nt[0]) / 12.0) * (2.0 if bi >= 28 else 1.0)
					f *= 1.0 + (0.006 * sin(TAU * 5.5 * t) if into > 0.18 else 0.0)
					var sawsum := 0.0
					for k in 3:
						var ph: float = brass_ph[k] + f * (1.0 + (float(k) - 1.0) * 0.004) * inv
						ph -= floorf(ph)
						brass_ph[k] = ph
						sawsum += _saw(ph)
					var open := 0.05 + 0.25 * minf(into * 6.0, 1.0) * (0.75 + 0.25 * exp(-into * 2.0))
					brass_lp += open * (sawsum / 3.0 - brass_lp)
					var env := minf(into * 18.0, 1.0) * minf((nb * beat - into) * 10.0, 1.0)
					s += brass_lp * env * 0.22 * (0.8 + 0.2 * pump)
					break
				acc += nb
		buf[i] = s
	# a shell's impact on each section's downbeat (and the roll's end)
	for b in [8, 16, 24, 28]:
		var i0 := int(float(b) * bar * RATE)
		var lp := 0.0
		for k in int(2.4 * RATE):
			if i0 + k >= n:
				break
			var dt := float(k) / RATE
			lp += 0.05 * (_rng.randf_range(-1.0, 1.0) - lp)
			var boom := sin(TAU * (40.0 + 70.0 * exp(-dt * 6.0)) * dt) * exp(-dt * 3.0) * 0.6 + lp * exp(-dt * 2.0) * 2.2
			buf[i0 + k] += boom * minf(dt * 200.0, 1.0) * 0.32
	# the echo (_finish's, done here so that it comes before the seam is eased),
	# then the loop's seam eased: the whole march cut straight into the pad and clicked
	var echo := int(RATE * beat * 0.75)
	for i in range(echo, n):
		buf[i] += buf[i - echo] * 0.16
	var ease := int(0.006 * RATE)
	for k in ease:
		var g := float(k) / float(ease)
		buf[k] *= g
		buf[n - 1 - k] *= g
	return _finish(buf, 1.35)

# --------------------------------------------------------------- 3 · RESPITE
# The shop breather: 92 BPM lo-fi. Warm tremolo EP sevenths over a round bass,
# soft dusty drums and vinyl crackle. Count your coin, catch your breath.
func _compose_shop() -> AudioStreamWAV:
	var bpm := 92.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var bars := 8
	var n := int(RATE * bar * float(bars))
	var buf := PackedFloat32Array()
	buf.resize(n)

	var chords := [
		[220.0, 261.63, 329.63, 392.0],     # Am7
		[174.61, 220.0, 261.63, 329.63],    # Fmaj7
		[261.63, 329.63, 392.0, 246.94],    # Cmaj7
		[196.0, 246.94, 293.66, 329.63],    # G6
	]
	var broots := [110.0, 87.31, 130.81, 98.0]
	var slp := 0.0

	for i in n:
		var t := float(i) / RATE
		var bi := int(t / bar)
		var ci := bi % 4
		var tb := t - float(bi) * bar
		var bf := tb / beat
		var beat_i := int(bf)
		var bt := (bf - float(beat_i)) * beat
		var chord = chords[ci]
		var trem := 1.0 + 0.25 * sin(TAU * 4.6 * t)

		var s := 0.0

		# EP chord: struck on 1 and the and-of-2, long warm decay
		for hs in [0.0, 1.5 * beat]:
			var ht: float = tb - hs
			if ht >= 0.0:
				var henv := minf(ht * 80.0, 1.0) * exp(-ht * 3.2)
				var cv := 0.0
				for f in chord:
					cv += sin(TAU * float(f) * t) + 0.28 * sin(TAU * float(f) * 2.0 * t)
				s += cv * henv * trem * 0.055
		# round bass on 1 and 3
		if beat_i == 0 or beat_i == 2:
			s += sin(TAU * float(broots[ci]) * t) * exp(-bt * 2.5) * 0.13
		# soft kick 1 & 3, dusty snare 2 & 4
		if beat_i == 0 or beat_i == 2:
			var kf := 90.0 * exp(-bt * 30.0) + 45.0
			s += sin(TAU * kf * bt) * exp(-bt * 9.0) * 0.3
		else:
			var sn := _rng.randf_range(-1.0, 1.0)
			slp += 0.15 * (sn - slp)
			s += slp * exp(-bt * 28.0) * 0.35
		# lazy hats on the 8ths
		var st8 := fposmod(tb, beat * 0.5)
		s += _rng.randf_range(-1.0, 1.0) * exp(-st8 * 80.0) * 0.028
		# vinyl crackle
		if _rng.randf() < 0.0015:
			s += _rng.randf_range(-0.5, 0.5) * 0.05

		buf[i] = s

	return _finish(buf, 1.1, 0.26, 0.2)

# --------------------------------------------------------------- -1 · THE GATE
# The menu: 100 BPM brooding. A detuned Am(add9) pad swelling over two-bar
# breaths, a slow heartbeat pulse, a distant four-note bell motif, and wind.
func _compose_menu() -> AudioStreamWAV:
	var bpm := 100.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var bars := 8
	var n := int(RATE * bar * float(bars))
	var buf := PackedFloat32Array()
	buf.resize(n)

	var pad := [110.0, 164.81, 220.0, 246.94, 261.63]             # A2 E3 A3 B3 C4
	var motif := [659.26, 523.25, 493.88, 440.0]                  # E5 C5 B4 A4
	var wlp := 0.0

	for i in n:
		var t := float(i) / RATE
		var bi := int(t / bar)
		var tb := t - float(bi) * bar
		var bf := tb / beat
		var beat_i := int(bf)
		var bt := (bf - float(beat_i)) * beat

		var s := 0.0

		# the pad: wide detuned swell breathing over two bars
		var swell := sin(PI * fposmod(t, bar * 2.0) / (bar * 2.0))
		var pv := 0.0
		for f in pad:
			pv += sin(TAU * float(f) * t) + sin(TAU * float(f) * 1.0015 * t)
		s += pv * swell * 0.035
		# heartbeat pulse on every beat, deep and soft
		var kf := 70.0 * exp(-bt * 18.0) + 36.0
		s += sin(TAU * kf * bt) * exp(-bt * 6.0) * 0.28
		s += sin(TAU * 55.0 * t) * exp(-bt * 3.0) * 0.07
		# the bell motif, once every other bar
		if bi % 2 == 1:
			for k in 4:
				var lt := tb - beat * float(k)
				if lt >= 0.0:
					var env := minf(lt * 300.0, 1.0) * exp(-lt * 2.2)
					var f2: float = motif[k]
					s += sin(TAU * f2 * t + 1.4 * exp(-lt * 6.0) * sin(TAU * f2 * 2.01 * t)) * env * 0.045
		# wind
		var wn := _rng.randf_range(-1.0, 1.0)
		wlp += 0.015 * (wn - wlp)
		s += wlp * 0.05
		# a faint riser into the loop
		if bi == bars - 1:
			var rr := tb / bar
			s += _rng.randf_range(-1.0, 1.0) * rr * rr * 0.04

		buf[i] = s

	return _finish(buf, 1.1, 0.32, 0.3)


# --------------------------------------------------------------- 11 · HUSH
# The Bad Man's theme, and the only score here that is not about the fight: a
# Game Boy lullaby gone wrong. Four chip channels and nothing else, each one
# stepped to 4-bit volume the way the hardware did it.
#
#   music box  a thin pulse playing tritone pairs that sink a semitone every
#              beat, a few cents sharp of everything around it, echoing
#   bass       a soft 4-bit wave that cannot settle between A and the B-flat
#              a semitone above it
#   clock      a noise tick on the strong beats that, late in the loop,
#              forgets to tick
#   the tune   a nursery melody that wanders into notes a nursery melody
#              should not have, and on its second pass drops an octave and
#              sags flat on every note, like a tape running down
#
# No drums and no reverb: the empty space is the point. It plays while he is
# in the dark with you, and stops when he dies.
#
#   bars 0-3    the music box alone
#   bars 4-11   the tune
#   bars 12-19  the tune again, an octave down, sagging
#
# His second half (23, `hot`: asked for 2026-11-29, "a more frantic tone"): the
# same chip and the same tune, but at 150, the box running in sixteenths, the
# bass pumping in octaves, drums (a chip kick on every beat, a noise snare on
# two and four, hats in sixteenths), the clock ticking every eighth and
# stumbling, the tune an octave up both times through, its pitch jittering.
func _compose_badman(hot := false) -> AudioStreamWAV:
	var bpm := 150.0 if hot else 88.0
	var beat := 60.0 / bpm
	var eighth := beat * (0.25 if hot else 0.5)
	var bar := beat * 4.0
	var bars := 20
	var n := int(RATE * bar * float(bars))
	var box_buf := PackedFloat32Array()
	box_buf.resize(n)
	var buf := PackedFloat32Array()
	buf.resize(n)

	# semitones from A4. The box: a tritone pair sinking a semitone each beat.
	var box := [12, 18, 12, 17, 11, 17, 11, 16, 10, 16, 10, 15, 9, 15, 8, 14]
	# the tune: [semitones from A4, beats], eight bars of four
	var tune := [[7, 1], [5, 1], [3, 2], [2, 1], [3, 1], [0, 2], [6, 2], [7, 1], [1, 1],
		[0, 4], [3, 1], [7, 1], [12, 2], [11, 1], [7, 1], [3, 2], [1, 1], [0, 1],
		[-6, 2], [-5, 2], [-6, 2]]
	# expand it to [start beat, end beat, semitones] for both passes
	var ev := []
	for pass_i in 2:
		var at := 16.0 + 32.0 * float(pass_i)            # beats: bar 4, then bar 12
		for nt in tune:
			var semis: int = int(nt[0]) - (12 if pass_i == 1 else 0) + (12 if hot else 0)
			ev.append([at, at + float(nt[1]), semis, pass_i])
			at += float(nt[1])
	ev.append([1.0e9, 1.0e9, 0, 0])                      # sentinel

	var box_ph := 0.0
	var lead_ph := 0.0
	var bass_ph := 0.0
	var kick_ph := 0.0
	var lfsr := 0x7FFF
	var ev_i := 0
	var lp := 0.0
	var inv := 1.0 / float(RATE)
	for i in n:
		var t := float(i) * inv
		var beats := t / beat
		var bi := int(t / bar)
		var s := 0.0

		# ---- music box: 12.5% pulse, plucked, a hair sharp ----
		var k := int(t / eighth)
		var nt_t := t - float(k) * eighth
		var bf := 440.0 * pow(2.0, float(box[k % 16]) / 12.0) * 1.007
		box_ph += bf * inv
		box_ph -= floorf(box_ph)
		var benv := _q4(exp(-nt_t * 6.5))
		box_buf[i] = _sqr(box_ph, 0.125) * benv * 0.15

		# ---- bass: a 4-bit triangle, A2 against the B-flat above it (hot: pumping eighths, the octave jumping) ----
		var half := int(beats / 2.0)
		var bsemi := -24 if (half % 4) != 3 else -23
		var ht := beats - float(half) * 2.0
		if hot:
			var e8 := int(beats * 2.0)
			bsemi += 12 if e8 % 2 == 1 else 0
			ht = beats * 2.0 - float(e8)
		bass_ph += 440.0 * pow(2.0, float(bsemi) / 12.0) * inv
		bass_ph -= floorf(bass_ph)
		var tri := 1.0 - 4.0 * absf(bass_ph - 0.5)
		tri = floorf((tri * 0.5 + 0.5) * 15.0 + 0.5) / 15.0 * 2.0 - 1.0   # stepped, like the wave RAM
		var bassenv := _q4(minf(ht * 20.0, 1.0) * (0.55 + 0.45 * exp(-ht * (6.0 if hot else 1.2))))
		s += tri * bassenv * 0.26

		# ---- the clock: a noise tick on beats 1 and 3, which starts forgetting ----
		var bt_i := int(beats)
		var tick_t := (beats - float(bt_i)) * beat
		var skip := bi >= 12 and (bt_i % 7 == 3 or bt_i % 11 == 5)
		if hot:
			# every eighth, and it stumbles from the start
			var e8 := int(beats * 2.0)
			tick_t = (beats * 2.0 - float(e8)) * beat * 0.5
			skip = e8 % 9 == 4 or e8 % 13 == 7
			bt_i = 0
		if bt_i % 2 == 0 and tick_t < 0.05 and not skip:
			var bit := (lfsr ^ (lfsr >> 1)) & 1
			lfsr = (lfsr >> 1) | (bit << 14)
			s += (1.0 if (lfsr & 1) == 0 else -1.0) * _q4(exp(-tick_t * 70.0)) * 0.05

		# ---- hot: the drums. A chip kick on every beat, a noise snare on two and
		# four, closed hats in sixteenths ----
		if hot:
			var bt := (beats - floorf(beats)) * beat
			var kf := 40.0 + 110.0 * exp(-bt * 28.0)
			kick_ph += kf * inv
			kick_ph -= floorf(kick_ph)
			var ktri := 1.0 - 4.0 * absf(kick_ph - 0.5)
			s += ktri * _q4(exp(-bt * 14.0)) * 0.32
			var nbit := (lfsr ^ (lfsr >> 1)) & 1
			lfsr = (lfsr >> 1) | (nbit << 14)
			var nz := 1.0 if (lfsr & 1) == 0 else -1.0
			if int(beats) % 2 == 1:
				s += nz * _q4(exp(-bt * 16.0)) * 0.13
			var s16 := fposmod(beats * 4.0, 1.0) * beat * 0.25
			s += nz * _q4(exp(-s16 * 90.0)) * 0.035

		# ---- the tune: 25% pulse, followed with a pointer ----
		while beats >= float(ev[ev_i][1]):
			ev_i += 1
		var e: Array = ev[ev_i]
		if beats >= float(e[0]):
			var nlen: float = (float(e[1]) - float(e[0])) * beat
			var nt2: float = (beats - float(e[0])) * beat
			var lf := 440.0 * pow(2.0, float(e[2]) / 12.0)
			if hot:
				lf *= 1.0 + sin(TAU * 11.0 * nt2) * 0.012 + (0.02 if int(beats * 4.0) % 7 == 3 else 0.0)   # jittering, now and then a semitone's slip
			elif int(e[3]) == 1:
				lf *= 1.0 - 0.022 * (nt2 / nlen)              # the second pass sags flat
			if nt2 > 0.3:
				lf *= 1.0 + sin(TAU * 5.0 * nt2) * 0.006      # the chip's delayed vibrato
			lead_ph += lf * inv
			lead_ph -= floorf(lead_ph)
			var lenv := minf(nt2 * 200.0, 1.0) * (0.7 + 0.3 * exp(-nt2 * 3.0)) * minf((nlen - nt2) * 25.0, 1.0)
			s += _sqr(lead_ph, 0.25) * _q4(lenv) * (0.17 if int(e[3]) == 0 else 0.15)

		buf[i] = s

	# the box echoes, and the echo wraps round the loop so the seam is seamless
	var d1 := int(RATE * beat * 1.5)
	var d2 := d1 * 2
	var mix := PackedFloat32Array()
	mix.resize(n)
	for i in n:
		mix[i] = buf[i] + box_buf[i] + box_buf[(i - d1 + n) % n] * 0.34 + box_buf[(i - d2 + n) % n] * 0.12
	# take the worst of the aliasing edge off — warming the filter on the end of
	# the loop first, so it enters sample 0 in the state it left the last one
	for i in range(n - 64, n):
		lp += 0.72 * (mix[i] - lp)
	var peak := 0.0
	for i in n:
		lp += 0.72 * (mix[i] - lp)
		buf[i] = lp
		peak = maxf(peak, absf(lp))
	var g := 0.9 / maxf(peak, 0.01)
	for i in n:
		buf[i] *= g
	return _wav_loop(buf)

# --------------------------------------------------------- 30 / 31 · BATHTIME
# BEN's (ben.gd: a joke, so it is in no list and is only composed once asked
# for, `ask`). A bath-time waltz of our own, sixteen bars in F, the first half in
# the minor and the second in the major, on a music box and a toy reed organ;
# and none of it is heard that way round. It is laid on a tape and the tape is
# played backward: each note swells up out of its own echo and is bitten off, the
# tune goes from its last note to its first, and the happy half comes before the
# sad one. The tape drags and flutters, it is all heard through bath water, held
# in as few bits as a cartridge had, and here and there it sticks. Bubbles, a
# low hum and one struck glass every four bars go the right way over it.
#
# His second half (31, `hot`) is the same tape at a gallop, twice, the second
# time three semitones up, over a band going forward: a fat bass on the one, and
# him laughing on the two and the three.
var BEN_TUNE := [[7, 1], [12, 1], [15, 1], [14, 2], [11, 1], [12, 1], [8, 1], [5, 1], [7, 3],
	[3, 1], [7, 1], [12, 1], [11, 2], [7, 1], [8, 1], [5, 1], [2, 1], [3, 3],
	[7, 1], [16, 1], [14, 1], [12, 2], [9, 1], [5, 1], [9, 1], [14, 1], [11, 3],
	[12, 1], [7, 1], [4, 1], [5, 2], [9, 1], [7, 1], [2, 1], [-1, 1], [0, 3]]      # semitones from F4, beats
var BEN_CHORDS := [[0, 0, 3, 7], [-5, -1, 2, 7], [-7, 0, 5, 8], [-5, -1, 2, 7], [0, 0, 3, 7], [-5, -1, 2, 7], [2, 2, 5, 8], [0, 0, 3, 7],
	[0, 0, 4, 7], [-3, 0, 4, 9], [2, 2, 5, 9], [-5, -1, 2, 7], [0, 0, 4, 7], [-7, 0, 5, 9], [-5, -1, 2, 5], [0, 0, 4, 7]]   # a bar each: its bass from F2, its three notes from F3

func _compose_ben(hot: bool) -> AudioStreamWAV:
	var beat := 60.0 / (216.0 if hot else 84.0)
	var passes := 2 if hot else 1
	var beats := 48 * passes
	var n := int(RATE * beat * float(beats))
	var L := PackedFloat32Array(); L.resize(n)
	var R := PackedFloat32Array(); R.resize(n)
	var W := PackedFloat32Array(); W.resize(n)

	# the tape, the right way round
	for p in passes:
		var up := pow(2.0, 3.0 / 12.0) if hot and p == 0 else 1.0       # (first on it, so heard second)
		var at := float(48 * p)
		for nt: Array in BEN_TUNE:
			var f := 349.23 * up * pow(2.0, float(nt[0]) / 12.0)
			var secs := float(nt[1]) * beat
			var i0 := int(at * beat * RATE)
			_lay(L, R, W, _tine(f * 2.0, 0.7 if hot else 2.3), i0, 0.34, 0.22, 0.5)
			_lay(L, R, W, _ben_reed(f, secs + 0.05), i0, 0.2, -0.25, 0.35)
			at += float(nt[1])
		if not hot:
			for b in 16:
				var c: Array = BEN_CHORDS[b]
				var i0 := int(float(b) * 3.0 * beat * RATE)
				_lay(L, R, W, _tine(87.31 * pow(2.0, float(c[0]) / 12.0), 2.6), i0, 0.42, 0.0, 0.3)
				for k in 2:
					for v: int in [1 + k, 3]:
						_lay(L, R, W, _tine(174.61 * pow(2.0, float(c[v]) / 12.0), 1.3), i0 + int(float(k + 1) * beat * RATE), 0.13, -0.4 + 0.8 * float(k), 0.4)
	# its echo, already going as the tape begins, so the loop has no seam in it
	var lead := RATE * (1 if hot else 3)
	var wet := _reverb(W.slice(n - lead) + W, 1.1 if hot else 3.4, 0.42).slice(lead)
	for i in n:
		L[i] += wet[i] * 0.8
		R[i] += wet[(i + 379) % n] * 0.8
	L.reverse()
	R.reverse()
	W.fill(0.0)
	if _abort:
		return null

	# over it, going forward
	var secs_all := float(n) / float(RATE)
	if hot:
		for b in 16 * passes:
			var from := 16 * passes - 1 - b                     # the bar of the tape now under it
			var up := 3 if from < 16 else 0
			var c: Array = BEN_CHORDS[from % 16]
			var i0 := int(float(b) * 3.0 * beat * RATE)
			var late := b >= 16
			_lay(L, R, W, _ben_oom(87.31 * pow(2.0, float(int(c[0]) + up) / 12.0)), i0, 0.62, 0.0, 0.0)
			for k in 3:
				var ik := i0 + int(float(k) * beat * RATE)
				if k == 0 or late:
					_lay(L, R, W, _ben_kick(), ik, 0.6 if k == 0 else 0.4, 0.0, 0.0)
				if k > 0:
					_lay(L, R, W, _ben_ha(349.23 * pow(2.0, float(int(c[k + 1]) + up) / 12.0)), ik, 0.42, -0.45 if k == 1 else 0.45, 0.0)
					_lay(L, R, W, _hat_cata(0.09), ik, 0.2, 0.0, 0.0)
				for h in (4 if late else 2):
					_lay(L, R, W, _hat_cata(0.03), ik + int(float(h) * beat * RATE / (4.0 if late else 2.0)), 0.09, 0.3, 0.0)
			if b % 4 == 3:
				_lay(L, R, W, _hat_cata(0.5), i0 + int(2.0 * beat * RATE), 0.22, -0.2, 0.0)
	else:
		for k in 4:
			var c: Array = BEN_CHORDS[15 - k * 4]
			_lay(L, R, W, _glass(349.23 * pow(2.0, float(c[0]) / 12.0), 3.2), int(float(k) * 12.0 * beat * RATE), 0.17, 0.35, 0.0)
		var hum := [[43.65, 0.07], [87.31, 0.045], [65.41, 0.035], [130.9, 0.018]]
		for h: Array in hum:
			var f := roundf(float(h[0]) * secs_all) / secs_all      # (whole turns of it to the loop)
			for i in n:
				var v := sin(TAU * f * float(i) / RATE) * float(h[1]) * (0.75 + 0.25 * sin(TAU * 5.0 * float(i) / float(n) + float(h[0])))
				L[i] += v
				R[i] += v
	for k in (10 if hot else 22):
		var i0 := _rng.randi_range(0, n - 1)
		var pan := _rng.randf_range(-0.7, 0.7)
		for j in _rng.randi_range(1, 4):
			_lay(L, R, W, _droplet(_rng.randf_range(260.0, 900.0)), i0 + int(float(j) * 0.07 * RATE), 0.1, pan, 0.0)
	if _abort:
		return null

	# played on what it is played on
	var stuck := [[21.0, 1.0, 5.0], [40.5, 1.5, 7.0]] if not hot else [[46.0, 2.0, 8.0], [94.0, 2.0, 8.0]]    # [beat, for so many, cut so fine]
	var out: Array[PackedFloat32Array] = []
	var peak := 0.01
	for src: PackedFloat32Array in [L, R]:
		var o := PackedFloat32Array()
		o.resize(n)
		var wow := (0.014 if hot else 0.0085) * float(n) / (TAU * 3.0)
		var flut := 0.0022 * float(n) / (TAU * 101.0)
		var lp := 0.0
		var held := 0.0
		for i in range(-600, n):                   # (the filter let settle on the loop's own end)
			var j := posmod(i, n)
			var u := float(j) / float(n)
			var bt := u * float(beats)
			var at := float(j)
			for s: Array in stuck:
				if bt >= float(s[0]) and bt < float(s[0]) + float(s[1]):
					var a := float(s[0]) * beat * RATE
					at = a + fmod(at - a, beat * RATE / float(s[2]) * 0.98)
			at += wow * sin(TAU * 3.0 * u) + flut * sin(TAU * 101.0 * u)
			var k := int(floorf(at))
			var x := lerpf(src[posmod(k, n)], src[posmod(k + 1, n)], at - floorf(at))
			var open := (0.62 + 0.16 * sin(TAU * 7.0 * u)) if hot else (0.36 + 0.2 * sin(TAU * 4.0 * u - 1.0))
			lp += open * (x - lp)
			if j % 2 == 0:
				held = roundf(lp * 90.0) / 90.0
			if i >= 0:
				o[i] = lerpf(lp, held, 0.75)
				peak = maxf(peak, absf(o[i]))
		out.append(o)
	for o in out:
		var g := (1.9 if hot else 1.5) / peak
		for i in n:
			o[i] = tanh(o[i] * g) * 0.86
	return _wav_loop_stereo(out[0], out[1])

# A toy organ's reed.
func _ben_reed(f: float, secs: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += TAU * f * (1.0 + 0.004 * sin(TAU * 5.1 * t)) / RATE
		b[i] = (sin(ph) + 0.4 * sin(3.0 * ph) + 0.22 * sin(5.0 * ph) + 0.12 * sin(2.0 * ph)) * 0.6 * (1.0 + 0.13 * sin(TAU * 5.1 * t + 1.0)) * minf(t / 0.03, 1.0) * minf((secs - t) / 0.07, 1.0)
	return b

# One "ha" of his laugh, to a note.
func _ben_ha(f: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(0.13 * RATE))
	var fa := 2.0 * sin(PI * 850.0 / RATE)
	var fb := 2.0 * sin(PI * 2700.0 / RATE)
	var ph := 0.0
	var lo1 := 0.0
	var bd1 := 0.0
	var lo2 := 0.0
	var bd2 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var u := float(i) / float(b.size())
		ph += f * (1.05 - 0.14 * u) / RATE
		var x := _saw(ph) * 0.8 + _rng.randf_range(-1.0, 1.0) * 0.9 * exp(-t * 60.0)
		lo1 += fa * bd1
		bd1 += fa * (x - lo1 - 0.25 * bd1)
		lo2 += fb * bd2
		bd2 += fb * (x - lo2 - 0.3 * bd2)
		b[i] = tanh((bd1 * 0.8 + bd2 * 0.5 + x * 0.08) * 0.8) * minf(t / 0.008, 1.0) * pow(1.0 - u, 0.8)
	return b

func _ben_oom(f: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(0.24 * RATE))
	var ph := 0.0
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += f * (1.0 + 0.05 * exp(-t * 40.0)) / RATE
		lp += 0.16 * (_saw(ph) * 0.7 + _sqr(ph * 0.5, 0.5) * 0.35 - lp)
		b[i] = lp * 1.5 * minf(t / 0.006, 1.0) * exp(-t * 6.5) * minf((0.24 - t) / 0.02, 1.0)
	return b

func _ben_kick() -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(0.14 * RATE))
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += TAU * (44.0 + 130.0 * exp(-t * 34.0)) / RATE
		b[i] = sin(ph) * exp(-t * 17.0) * minf((0.14 - t) / 0.02, 1.0)
	return b

# 4-bit volume, as the hardware's envelopes stepped it.
func _q4(x: float) -> float:
	return floorf(clampf(x, 0.0, 1.0) * 15.0 + 0.5) / 15.0
# Master chain: optional single-tap feedback echo (reading already-echoed
# samples gives natural repeating decays), then a soft-knee tanh master.
func _finish(buf: PackedFloat32Array, drive: float, echo_d := 0.0, echo_mix := 0.0) -> AudioStreamWAV:
	if echo_mix > 0.0:
		var d := int(RATE * echo_d)
		for i in range(d, buf.size()):
			buf[i] += buf[i - d] * echo_mix
	for i in buf.size():
		buf[i] = tanh(buf[i] * drive) * 0.82
	return _wav_loop(buf)

func _wav_loop(buf: PackedFloat32Array) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	Build.props(s, {
		format = AudioStreamWAV.FORMAT_16_BITS, mix_rate = RATE, stereo = false,
		loop_mode = AudioStreamWAV.LOOP_FORWARD, loop_begin = 0, loop_end = buf.size() - 1,
	})
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		var iv := int(clampf(buf[i], -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, iv)
	s.data = bytes
	return s

# ------------------------------------------------- 12 / 13 · BLADE OF VICTORY
# Wynard's, the duel: a hybrid trailer score in D minor. Staccato strings
# driving under a choir, war drums, an anvil clang for his blade, braams on the
# downbeats, and his theme on a brass-synth horn over i–VI–iv–V and then the
# build. When he stims (13) the same music comes back at 124, everything
# doubled up and the theme an octave higher.
func _compose_wynard(hot: bool) -> AudioStreamWAV:
	var bpm := 124.0 if hot else 92.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var six := beat * 0.25
	var bars := 16
	var bar_n := int(RATE * bar)
	var n := bar_n * bars
	var L := PackedFloat32Array(); L.resize(n)
	var R := PackedFloat32Array(); R.resize(n)
	var W := PackedFloat32Array(); W.resize(n)          # the send into the hall

	# ---- harmony, a chord a bar: [bass root, the choir's four voices, the strings' three] ----
	var Dm := [73.42, [146.83, 220.0, 293.66, 349.23], [293.66, 349.23, 440.0]]
	var Bb := [58.27, [116.54, 174.61, 233.08, 293.66], [233.08, 293.66, 349.23]]
	var Gm := [98.0, [196.0, 233.08, 293.66, 392.0], [293.66, 392.0, 466.16]]
	var A := [55.0, [220.0, 277.18, 329.63, 440.0], [277.18, 329.63, 440.0]]
	var C := [65.41, [130.81, 196.0, 261.63, 329.63], [261.63, 329.63, 392.0]]
	var prog := [Dm, Dm, Bb, Bb, Gm, Gm, A, A, Dm, Bb, Gm, A, Dm, Bb, C, A]

	# ---- the choir: each bar's chord swelling in, louder through the build ----
	var pads := {}
	var haas := int(RATE * 0.017)
	for bi in bars:
		var ch: Array = prog[bi]
		var key := str(ch[0])
		if not pads.has(key):
			pads[key] = _wyn_pad(ch[1], bar)
		var g := (0.17 if bi < 8 else 0.24) * (1.25 if hot else 1.0)
		_lay(L, R, W, pads[key], bi * bar_n, g, -0.55, 0.55)
		_lay(L, R, W, pads[key], bi * bar_n + haas, g, 0.55, 0.55)

	# ---- the bass: the root on the beat, an octave under on the off-beat when hot ----
	var basses := {}
	for bi in bars:
		var f: float = float(prog[bi][0])
		if f > 80.0:
			f *= 0.5
		var hits: Array = [[0.0, 2.0], [2.0, 2.0]] if not hot else [[0.0, 0.5], [0.5, 0.5], [1.0, 0.5], [1.5, 0.5], [2.0, 0.5], [2.5, 0.5], [3.0, 0.5], [3.5, 0.5]]
		for h in hits:
			var secs: float = float(h[1]) * beat
			var key := "%.2f %.2f" % [f, secs]
			if not basses.has(key):
				basses[key] = _wyn_bass(f, secs)
			_lay(L, R, W, basses[key], bi * bar_n + int(float(h[0]) * beat * RATE), 0.24 if bi >= 4 or hot else 0.17, 0.0, 0.05)

	# ---- the strings: a staccato ostinato on the chord, eighths (sixteenths
	# when hot), creeping in, then driving ----
	var plucks := {}
	var pat := [0, 1, 2, 1, 0, 2, 1, 2]
	for bi in bars:
		var tones: Array = prog[bi][2]
		var steps := 16 if hot else 8
		if not hot and bi < 2:
			continue
		for k in steps:
			var f: float = float(tones[pat[k % 8]])
			var key := snappedf(f, 0.01)
			if not plucks.has(key):
				plucks[key] = _wyn_pluck(f)
			var acc := 1.0 if k % (4 if hot else 2) == 0 else 0.7
			var g := (0.2 if bi < 4 and not hot else 0.28) * acc
			_lay(L, R, W, plucks[key], bi * bar_n + int(float(k) * (six if hot else six * 2.0) * RATE), g, 0.35 if k % 2 == 0 else -0.35, 0.3)

	# ---- his theme, on the horn: over the build, and (rallied) the whole way,
	# an octave higher the second time ----
	var theme := [
		[293.66, 2.0], [440.0, 1.0], [392.0, 0.5], [349.23, 0.5],
		[349.23, 2.0], [293.66, 1.0], [349.23, 1.0],
		[392.0, 1.5], [440.0, 0.5], [466.16, 1.0], [440.0, 1.0],
		[329.63, 3.0], [277.18, 1.0],
		[293.66, 2.0], [349.23, 1.0], [440.0, 1.0],
		[466.16, 2.0], [440.0, 1.0], [392.0, 1.0],
		[329.63, 1.5], [392.0, 0.5], [523.25, 2.0],
		[440.0, 3.0]]
	var horns := {}
	var starts := [[8, 1.0, 0.36]] if not hot else [[0, 1.0, 0.32], [8, 2.0, 0.26]]
	for st: Array in starts:
		var acc := 0.0
		for nt in theme:
			var f: float = float(nt[0]) * float(st[1])
			var secs: float = float(nt[1]) * beat
			var key := "%.2f %.2f" % [f, secs]
			if not horns.has(key):
				horns[key] = _wyn_horn(f, secs)
			_lay(L, R, W, horns[key], int(st[0]) * bar_n + int(acc * beat * RATE), float(st[2]), 0.0, 0.6)
			acc += float(nt[1])

	# ---- the drums ----
	var taiko := _tom_cata(68.0)
	var kick := _kick_cata()
	var snare := _snare_cata()
	var hat := _hat_cata(0.035)
	var toms := [_tom_cata(150.0), _tom_cata(112.0), _tom_cata(84.0), _tom_cata(64.0)]
	var anvil := _clank()
	var crash := _crash()
	var braam := _wyn_braam_hit()
	var s16 := six * RATE
	for bi in bars:
		var b0 := bi * bar_n
		var sb := bi % 4
		var t16: Array = []
		if hot:
			t16 = [0, 3, 6, 8, 11, 12, 14]
		elif bi < 4:
			t16 = [0, 10]
		elif bi < 8:
			t16 = [0, 6, 8, 11]
		else:
			t16 = [0, 3, 6, 8, 10, 12, 14]
		for k in t16:
			_lay(L, R, W, taiko, b0 + int(float(k) * s16), 0.4 if int(k) % 8 == 0 else 0.28, _rng.randf_range(-0.2, 0.2), 0.3)
		if hot:
			for k in [0, 4, 8, 12]:
				_lay(L, R, W, kick, b0 + int(float(k) * s16), 0.5, 0.0, 0.05)
			for k in [4, 12]:
				_lay(L, R, W, snare, b0 + int(float(k) * s16), 0.36, 0.0, 0.45)
			for k in 16:
				_lay(L, R, W, hat, b0 + int(float(k) * s16), 0.09 if k % 2 == 0 else 0.05, 0.25 if k % 4 == 2 else -0.2, 0.1)
		elif bi >= 8:
			_lay(L, R, W, snare, b0 + int(8.0 * s16), 0.38, 0.0, 0.6)       # a half-time backbeat through the build
		# the anvil: his blade ringing on the last sixteenth of every other bar
		if hot or bi % 2 == 1:
			_lay(L, R, W, anvil, b0 + int(14.0 * s16), 0.2, 0.3 if bi % 4 == 1 else -0.3, 0.55)
		if hot and bi % 2 == 0:
			_lay(L, R, W, anvil, b0 + int(6.0 * s16), 0.1, -0.35, 0.5)
		# toms tumbling into each phrase
		if sb == 3:
			for k in 4:
				_lay(L, R, W, toms[k], b0 + int(float(12 + k) * s16), 0.32, [0.4, 0.15, -0.15, -0.4][k], 0.35)
		# braams and crashes on the downbeats of the phrases
		if bi == 0 or bi == 8 or (hot and sb == 0):
			_lay(L, R, W, braam, b0, 0.32 if bi % 8 == 0 else 0.24, 0.0, 0.45)
			_lay(L, R, W, crash, b0, 0.16, 0.25, 0.5)

	# ---- risers into the build and back to the top ----
	for bi in [7, 15]:
		var b0: int = bi * bar_n
		var lp := 0.0
		for i in bar_n:
			var u := float(i) / float(bar_n)
			var x := _rng.randf_range(-1.0, 1.0)
			lp += (0.05 + 0.5 * u * u) * (x - lp)
			var v := lp * u * u * 0.22 * (1.0 - smoothstep(0.985, 1.0, u))
			L[b0 + i] += v
			R[b0 + i] += v
			W[b0 + i] += v * 0.6

	# ---- the hall: a long echo run over the loop's tail before the loop, so
	# the top of it rings with exactly what rang off its end ----
	var pre := int(RATE * 4.0)
	var src := PackedFloat32Array()
	src.resize(pre + n)
	for i in pre:
		src[i] = W[n - pre + i]
	for i in n:
		src[pre + i] = W[i]
	var wet := _reverb(src, 3.0, 0.3).slice(pre)
	var hw := int(RATE * 0.013)
	for i in n:
		var wl := wet[i]
		var wr := wet[i - hw] if i >= hw else wet[n - hw + i]
		L[i] = tanh((L[i] + wl * 0.55) * 1.15)
		R[i] = tanh((R[i] + wr * 0.55) * 1.15)
	var peak := 0.0
	for i in n:
		peak = maxf(peak, maxf(absf(L[i]), absf(R[i])))
	var gn := 0.9 / maxf(peak, 0.05)
	for i in n:
		L[i] *= gn
		R[i] *= gn
	return _wav_loop_stereo(L, R)

# A choir chord: four voices on "ah", each drifting a little in pitch, swelling
# in and dying away just past the bar.
func _wyn_pad(voices: Array, secs: float) -> PackedFloat32Array:
	var n := int((secs + 0.6) * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	for vi in voices.size():
		var f: float = float(voices[vi])
		var tab := _choir_table(f)
		var ph := _rng.randf()
		var vr := 4.6 + float(vi) * 0.7
		var det := 1.0 + (float(vi) - 1.5) * 0.0015
		for i in n:
			var t := float(i) / RATE
			ph = fposmod(ph + f * det * (1.0 + 0.003 * sin(TAU * vr * t)) / RATE, 1.0)
			b[i] += _tabp(tab, ph)
	for i in n:
		var t := float(i) / RATE
		b[i] *= smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(secs - 0.05, secs + 0.55, t))
	return _peak1(b)

# A bass note: a sine and a little saw, dark, hit and dying over its length.
func _wyn_bass(f: float, secs: float) -> PackedFloat32Array:
	var n := int((secs + 0.08) * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		ph = fposmod(ph + f / RATE, 1.0)
		lp += 0.08 * ((2.0 * ph - 1.0) - lp)
		b[i] = (sin(TAU * ph) + lp * 0.5) * minf(t * 200.0, 1.0) * exp(-t * (1.2 / maxf(secs, 0.1))) * (1.0 - smoothstep(secs - 0.02, secs + 0.08, t))
	return _peak1(b)

# A staccato string: two saws a hair apart and the octave under, the bow's bite
# closing fast.
func _wyn_pluck(f: float) -> PackedFloat32Array:
	var n := int(0.3 * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var p1 := 0.0
	var p2 := 0.37
	var p3 := 0.0
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		p1 = fposmod(p1 + f / RATE, 1.0)
		p2 = fposmod(p2 + f * 1.006 / RATE, 1.0)
		p3 = fposmod(p3 + f * 0.5 / RATE, 1.0)
		var x := (2.0 * p1 - 1.0) + (2.0 * p2 - 1.0) + sin(TAU * p3) * 0.6
		var a := 0.06 + 0.5 * exp(-t * 22.0)
		lp += a * (x - lp)
		lp2 += a * (lp - lp2)
		b[i] = lp2 * minf(t * 400.0, 1.0) * exp(-t * 11.0)
	return _peak1(b)

# A horn: three detuned saws and the octave under through a filter that opens
# on the attack, vibrato coming in as the note holds.
func _wyn_horn(f: float, secs: float) -> PackedFloat32Array:
	var n := int((secs + 0.35) * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var ps := [0.0, 0.31, 0.67]
	var dets := [0.997, 1.0, 1.004]
	var p4 := 0.0
	var l1 := 0.0
	var l2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var vib := 1.0 + 0.006 * sin(TAU * 4.8 * t) * smoothstep(0.25, 0.6, t)
		var x := 0.0
		for k in 3:
			ps[k] = fposmod(float(ps[k]) + f * float(dets[k]) * vib / RATE, 1.0)
			x += 2.0 * float(ps[k]) - 1.0
		p4 = fposmod(p4 + f * 0.5 * vib / RATE, 1.0)
		x += sin(TAU * p4) * 0.8
		var fc := 380.0 + 1500.0 * smoothstep(0.0, 0.12, t) * (0.55 + 0.45 * exp(-t * 2.5))
		var a := 1.0 - exp(-TAU * fc / RATE)
		l1 += a * (x - l1)
		l2 += a * (l1 - l2)
		b[i] = tanh(l2 * 0.6) * smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(secs - 0.02, secs + 0.32, t))
	return _peak1(b)

# The braam: a wall of detuned brass-synth on D with its fifth, the filter
# thrown open on the hit and closing, a sub under it.
func _wyn_braam_hit() -> PackedFloat32Array:
	var n := int(2.8 * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var fs := [36.71 * 0.995, 36.71 * 1.005, 73.42, 73.42 * 1.004, 110.0, 146.83]
	var gs := [0.6, 0.6, 0.8, 0.8, 0.55, 0.3]
	var ps := PackedFloat32Array()
	ps.resize(fs.size())
	var l1 := 0.0
	var l2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := 0.0
		for k in fs.size():
			ps[k] = fposmod(ps[k] + float(fs[k]) / RATE, 1.0)
			x += (2.0 * ps[k] - 1.0) * float(gs[k])
		var fc := 300.0 + 1600.0 * minf(t / 0.1, 1.0) * exp(-maxf(0.0, t - 0.1) * 1.5)
		var a := 1.0 - exp(-TAU * fc / RATE)
		l1 += a * (x - l1)
		l2 += a * (l1 - l2)
		b[i] = (tanh(l2 * 0.45) + sin(TAU * 36.71 * t) * 0.25) * minf(t * 60.0, 1.0) * exp(-t * 0.85) * minf((2.8 - t) * 4.0, 1.0)
	return _peak1(b)

# -------------------------------------------------------- 14 / 15 · IRON SKY
# The Behemoth's: a war machine overhead. C minor leaning on the Neapolitan
# D-flat for its menace, at a march (100). Under it all the engine: a low pulse
# in eighths like its fans; a choir of men holding the chords; low brass
# hammering the chord in staccato; military snare rolls; war drums; an anvil
# for its plating; an air-raid siren winding up at the head of each phrase;
# and its theme on the horn, falling. At its LAST STAND (15) the same at 132,
# the engine in sixteenths, the snare driving, the theme an octave up.
func _compose_behemoth(hot: bool) -> AudioStreamWAV:
	var bpm := 132.0 if hot else 100.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var six := beat * 0.25
	var bars := 16
	var bar_n := int(RATE * bar)
	var n := bar_n * bars
	var L := PackedFloat32Array(); L.resize(n)
	var R := PackedFloat32Array(); R.resize(n)
	var W := PackedFloat32Array(); W.resize(n)

	# ---- harmony, a chord a bar: [bass root, the choir, the brass] ----
	var Cm := [65.41, [130.81, 196.0, 261.63, 311.13], [130.81, 155.56, 196.0]]
	var Db := [69.3, [138.59, 207.65, 277.18, 349.23], [138.59, 174.61, 207.65]]
	var Ab := [51.91, [103.83, 155.56, 207.65, 261.63], [103.83, 130.81, 155.56]]
	var Fm := [87.31, [174.61, 207.65, 261.63, 349.23], [174.61, 207.65, 261.63]]
	var G := [49.0, [98.0, 146.83, 196.0, 246.94], [98.0, 123.47, 146.83]]
	var prog := [Cm, Cm, Db, Db, Cm, Cm, Ab, G, Cm, Db, Ab, G, Fm, Db, G, G]

	# ---- the choir: dark, low, swelling bar by bar, fuller through the build ----
	var pads := {}
	var haas := int(RATE * 0.019)
	for bi in bars:
		var ch: Array = prog[bi]
		var key := str(ch[0])
		if not pads.has(key):
			pads[key] = _wyn_pad(ch[1], bar)
		var g := (0.15 if bi < 8 else 0.22) * (1.2 if hot else 1.0)
		_lay(L, R, W, pads[key], bi * bar_n, g, -0.5, 0.55)
		_lay(L, R, W, pads[key], bi * bar_n + haas, g, 0.5, 0.55)

	# ---- the engine: the root pulsing in eighths (sixteenths at its last
	# stand), the off-beats lighter, like its fans pushing air ----
	var basses := {}
	for bi in bars:
		var f: float = float(prog[bi][0])
		if f > 90.0:
			f *= 0.5
		var steps := 16 if hot else 8
		var step := six if hot else six * 2.0
		var dur := step * 0.92
		for k in steps:
			var key := "%.2f %.3f" % [f, dur]
			if not basses.has(key):
				basses[key] = _wyn_bass(f, dur)
			var acc := 1.0 if k % (4 if hot else 2) == 0 else 0.6
			_lay(L, R, W, basses[key], bi * bar_n + int(float(k) * step * RATE), 0.16 * acc, 0.0, 0.04)

	# ---- the brass: the chord hammered, staccato, on the march ----
	var stabs := {}
	for bi in bars:
		var hits16: Array = [0, 3, 6, 8, 11, 14]
		if hot:
			hits16 = [0, 2, 3, 6, 8, 10, 11, 14]
		elif bi < 4:
			hits16 = [0, 6, 8]
		var tones: Array = prog[bi][2]
		for k: int in hits16:
			for f in tones:
				var key := snappedf(float(f), 0.01)
				if not stabs.has(key):
					stabs[key] = _beh_stab(float(f))
				_lay(L, R, W, stabs[key], bi * bar_n + int(float(k) * six * RATE), 0.18 if k % 8 == 0 else 0.13, 0.2 if k % 2 == 0 else -0.2, 0.25)

	# ---- its theme on the horn, falling: over the build, and (last stand)
	# the whole way, an octave up the second time ----
	var theme := [
		[523.25, 1.5], [466.16, 0.5], [415.3, 1.0], [392.0, 1.0],
		[369.99, 2.0], [415.3, 1.0], [349.23, 1.0],
		[392.0, 2.0], [311.13, 1.0], [293.66, 1.0],
		[261.63, 3.0], [277.18, 1.0],
		[311.13, 1.5], [349.23, 0.5], [392.0, 1.0], [415.3, 1.0],
		[466.16, 2.0], [415.3, 1.0], [392.0, 1.0],
		[369.99, 1.0], [349.23, 1.0], [311.13, 1.0], [293.66, 1.0],
		[392.0, 4.0]]
	var horns := {}
	var starts := [[8, 0.5, 0.36]] if not hot else [[0, 0.5, 0.3], [8, 1.0, 0.25]]
	for st: Array in starts:
		var at := 0.0
		for nt in theme:
			var f: float = float(nt[0]) * float(st[1])
			var secs: float = float(nt[1]) * beat
			var key := "%.2f %.2f" % [f, secs]
			if not horns.has(key):
				horns[key] = _wyn_horn(f, secs)
			_lay(L, R, W, horns[key], int(st[0]) * bar_n + int(at * beat * RATE), float(st[2]), 0.0, 0.6)
			at += float(nt[1])

	# ---- the drums: war drums, a kick, the march on the snare, the anvil ----
	var taiko := _tom_cata(60.0)
	var kick := _kick_cata()
	var snare := _snare_cata()
	var hat := _hat_cata(0.03)
	var toms := [_tom_cata(140.0), _tom_cata(105.0), _tom_cata(80.0), _tom_cata(60.0)]
	var anvil := _clank()
	var crash := _crash()
	var braam := _wyn_braam_hit()
	var s16 := six * RATE
	for bi in bars:
		var b0 := bi * bar_n
		var sb := bi % 4
		var t16: Array = [0, 3, 6, 8, 11, 14]
		if not hot and bi < 4:
			t16 = [0, 8]
		elif not hot and bi < 8:
			t16 = [0, 6, 8, 14]
		for k in t16:
			_lay(L, R, W, taiko, b0 + int(float(k) * s16), 0.42 if int(k) % 8 == 0 else 0.3, _rng.randf_range(-0.2, 0.2), 0.3)
		if bi >= 4 or hot:
			for k in ([0, 8] if not hot else [0, 4, 8, 12]):
				_lay(L, R, W, kick, b0 + int(float(k) * s16), 0.48, 0.0, 0.05)
			# the march: the backbeat, and a roll of sixteenths into the bar's end
			for k in [4, 12]:
				_lay(L, R, W, snare, b0 + int(float(k) * s16), 0.32, 0.0, 0.4)
			var roll: Array = [13, 14, 15] if not hot else [9, 10, 11, 13, 14, 15]
			for k in roll:
				_lay(L, R, W, snare, b0 + int(float(k) * s16), 0.12 + 0.03 * float(int(k) % 4), 0.1, 0.3)
		if hot:
			for k in 16:
				_lay(L, R, W, hat, b0 + int(float(k) * s16), 0.08 if k % 2 == 0 else 0.045, 0.25 if k % 4 == 2 else -0.2, 0.1)
		# the anvil: its plating struck on the backbeat of odd bars
		if hot or bi % 2 == 1:
			_lay(L, R, W, anvil, b0 + int(4.0 * s16), 0.15, -0.3, 0.5)
			_lay(L, R, W, anvil, b0 + int(12.0 * s16), 0.18, 0.3, 0.5)
		# toms tumbling into each phrase
		if sb == 3:
			for k in 4:
				_lay(L, R, W, toms[k], b0 + int(float(12 + k) * s16), 0.3, [0.4, 0.15, -0.15, -0.4][k], 0.35)
		if bi == 0 or bi == 8 or (hot and sb == 0):
			_lay(L, R, W, braam, b0, 0.34 if bi % 8 == 0 else 0.25, 0.0, 0.45)
			_lay(L, R, W, crash, b0, 0.15, 0.25, 0.5)

	# ---- the air-raid siren, winding up over the two bars before a phrase ----
	var siren := _beh_siren(bar * 2.0)
	for bi in ([6, 14] if not hot else [2, 6, 10, 14]):
		_lay(L, R, W, siren, bi * bar_n, 0.11 if not hot else 0.08, -0.3 if bi % 8 == 6 else 0.3, 0.7)

	# ---- risers into the build and back to the top ----
	for bi in [7, 15]:
		var b0: int = bi * bar_n
		var lp := 0.0
		for i in bar_n:
			var u := float(i) / float(bar_n)
			var x := _rng.randf_range(-1.0, 1.0)
			lp += (0.05 + 0.5 * u * u) * (x - lp)
			var v := lp * u * u * 0.2 * (1.0 - smoothstep(0.985, 1.0, u))
			L[b0 + i] += v
			R[b0 + i] += v
			W[b0 + i] += v * 0.6

	# ---- the hall, run over the loop's tail first so the seam rings true ----
	var pre := int(RATE * 4.0)
	var src := PackedFloat32Array()
	src.resize(pre + n)
	for i in pre:
		src[i] = W[n - pre + i]
	for i in n:
		src[pre + i] = W[i]
	var wet := _reverb(src, 3.2, 0.3).slice(pre)
	var hw := int(RATE * 0.013)
	for i in n:
		var wl := wet[i]
		var wr := wet[i - hw] if i >= hw else wet[n - hw + i]
		L[i] = tanh((L[i] + wl * 0.55) * 1.15)
		R[i] = tanh((R[i] + wr * 0.55) * 1.15)
	var peak := 0.0
	for i in n:
		peak = maxf(peak, maxf(absf(L[i]), absf(R[i])))
	var gn := 0.9 / maxf(peak, 0.05)
	for i in n:
		L[i] *= gn
		R[i] *= gn
	return _wav_loop_stereo(L, R)

# A low brass stab: three saws a hair apart through a filter slammed open and
# shut, short and heavy.
func _beh_stab(f: float) -> PackedFloat32Array:
	var n := int(0.32 * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var ps := [0.0, 0.33, 0.71]
	var dets := [0.996, 1.0, 1.005]
	var l1 := 0.0
	var l2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := 0.0
		for k in 3:
			ps[k] = fposmod(float(ps[k]) + f * float(dets[k]) / RATE, 1.0)
			x += 2.0 * float(ps[k]) - 1.0
		var fc := 250.0 + 2200.0 * exp(-t * 18.0)
		var a := 1.0 - exp(-TAU * fc / RATE)
		l1 += a * (x - l1)
		l2 += a * (l1 - l2)
		b[i] = tanh(l2 * 0.7) * smoothstep(0.0, 0.006, t) * exp(-t * 9.0)
	return _peak1(b)

# An air-raid siren: a rotor-chopped tone winding up from a growl to a wail and
# falling away, a fifth over it for the second horn.
func _beh_siren(secs: float) -> PackedFloat32Array:
	var n := int(secs * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / secs
		var f := lerpf(110.0, 520.0, smoothstep(0.0, 0.55, u)) * (1.0 - 0.35 * smoothstep(0.7, 1.0, u))
		p1 = fposmod(p1 + f / RATE, 1.0)
		p2 = fposmod(p2 + f * 1.5 / RATE, 1.0)
		var chop := 0.75 + 0.25 * sin(TAU * 11.0 * t)
		var tone := sin(TAU * p1) * 0.7 + sin(TAU * p2) * 0.35 + (2.0 * p1 - 1.0) * 0.15
		b[i] = tone * chop * smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.75, 1.0, u))
	return _peak1(b)

# ------------------------------------------------------------ 16 / 17 · DELUGE
# THE RAIN's, and the title track drowned. GLASS RAIN's own notes (the GR_
# consts) slowed to 92 and let down an octave, its E major gone minor and, the
# last time round, a Neapolitan B-flat where the D minor was. The music box
# still turns its triplets, but under water: the whole box read back off a
# wavering tape, held and stepped like a worn-out recording, dragging flat into
# every phrase end, and in the last bar running down for the ratchet as it
# always did. Under it a men's choir, a sub playing GLASS RAIN's bass line at
# half speed, a heartbeat, then taiko and a half-time kit; the lullaby on the
# box, then on the low glass bell, then on a dark horn, driven, with the glass
# back at its old height over it; and the storm all through: a downpour,
# thunder, droplets, and at the peak the globe cracking again, slowed. When he
# screams and the rain turns (17) it comes back at 152 in GLASS RAIN's own key
# and register, and violent: four to the floor, sixteenth hats, snare rolls,
# the box driving in sixteenths, a braam on A at every phrase, the theme the
# whole way on the horn with the glass over it, and the storm played backwards
# (droplets, bells, thunder, the shatter) so it is sucked up into the
# downbeats, over bands of rain that rise and rise.
func _compose_rain(hot: bool) -> AudioStreamWAV:
	var bpm := 152.0 if hot else 92.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var six := beat * 0.25
	var bars := 16
	var bar_n := int(RATE * bar)
	var n := bar_n * bars
	var loop_t := float(n) / RATE
	var s16 := six * RATE
	var L := PackedFloat32Array(); L.resize(n)
	var R := PackedFloat32Array(); R.resize(n)
	var W := PackedFloat32Array(); W.resize(n)          # the send into the hall
	var BL := PackedFloat32Array(); BL.resize(n)        # the music box on its own, read back in the beds
	var BR := PackedFloat32Array(); BR.resize(n)
	var BW := PackedFloat32Array(); BW.resize(n)

	# ---- harmony, a chord a bar: GLASS RAIN's Am, F, Dm, E, the last D minor a
	# Neapolitan B-flat (the box keeps D minor's arpeggio, its A pushed up to
	# B-flat); drowned, the E minor and the D's root an octave down.
	# [bass root, the choir's four voices, the box's arpeggio] ----
	var Am := [GR_ROOTS[0], [110.0, 164.81, 220.0, 261.63], GR_ARPS[0]]
	var F := [GR_ROOTS[1], [87.31, 130.81, 174.61, 220.0], GR_ARPS[1]]
	var Dm := [float(GR_ROOTS[2]) * (1.0 if hot else 0.5), [146.83, 174.61, 220.0, 293.66], GR_ARPS[2]]
	var E := [GR_ROOTS[3], [123.47, 164.81, 207.65 if hot else 196.0, 246.94], GR_ARPS[3]]
	var Bb := [58.27, [116.54, 174.61, 233.08, 293.66], [349.23, 466.16, 587.33, 698.46]]
	var prog := [Am, F, Dm, E, Am, F, Dm, E, Am, F, Dm, E, Am, F, Bb, E]

	# ---- the choir, low: each bar's chord swelling in, fuller as the fight comes up ----
	var pads := {}
	var haas := int(RATE * 0.019)
	for bi in bars:
		var ch: Array = prog[bi]
		var key := str(ch[0])
		if not pads.has(key):
			pads[key] = _wyn_pad(ch[1], bar)
		var g: float = ([0.2, 0.2, 0.24, 0.24] if hot else [0.12, 0.16, 0.2, 0.22])[bi / 4]
		_lay(L, R, W, pads[key], bi * bar_n, g, -0.55, 0.55)
		_lay(L, R, W, pads[key], bi * bar_n + haas, g, 0.55, 0.55)

	# ---- the bass: GLASS RAIN's line under each chord, its rhythm and its
	# octave jumps; drowned, at half speed (two bars to its one), and a long
	# note a bar until the fight. A growl of low brass on its hits once the
	# fight is on ----
	var basses := {}
	var growls := {}
	for bi in bars:
		var root: float = prog[bi][0]
		# [16th, how many sixteenths, octave]
		var line: Array = [[0, 3, 1.0], [3, 3, 2.0], [6, 2, 1.0], [8, 3, 1.0], [11, 2, 2.0], [13, 1, 1.0], [14, 2, 2.0]]
		if not hot:
			if bi < 4 or bi == bars - 1:
				line = [[0, 15, 1.0]]
			elif bi % 2 == 0:
				line = [[0, 6, 1.0], [6, 6, 2.0], [12, 4, 1.0]]
			else:
				line = [[0, 6, 1.0], [6, 4, 2.0], [10, 2, 1.0], [12, 4, 2.0]]
		for h: Array in line:
			var f: float = root * float(h[2])
			var secs: float = float(h[1]) * six * 0.94
			var key := "%.2f %.3f" % [f, secs]
			if not basses.has(key):
				basses[key] = _wyn_bass(f, secs)
			var p := bi * bar_n + int(float(h[0]) * s16)
			_lay(L, R, W, basses[key], p, 0.24 if hot or bi >= 4 else 0.22, 0.0, 0.05)
			if hot or (bi >= 8 and bi != bars - 1):
				var gk := snappedf(f * 2.0, 0.01)
				if not growls.has(gk):
					growls[gk] = _beh_stab(f * 2.0)
				_lay(L, R, W, growls[gk], p, 0.07 if hot else 0.06, 0.0, 0.2)

	# ---- the music box, on its own bus: GLASS RAIN's arpeggio in triplets
	# (risen, in driving sixteenths), every third (fourth) note an octave up at
	# the peak. Drowned, it drags flat into every phrase end, its last notes
	# late and sagging, and the last bar runs down for the ratchet ----
	var tines := {}
	var steps := 16 if hot else 12
	var step := six if hot else beat / 3.0
	var every := 4 if hot else 3
	var pat := [0, 1, 2, 3, 2, 1, 0, 1, 2, 3, 2, 1, 0, 1, 2, 3]
	var ring := 0.32 if hot else 0.55
	for bi in (bars if hot else bars - 1):
		var sec := bi / 4
		var arp: Array = prog[bi][2]
		var drag := not hot and bi % 4 == 3
		for k in steps:
			var f := _rain_note(float(arp[pat[k]]), hot)
			if sec == 2 and k % every == every - 1:
				f *= 2.0
			var at := float(bi) * bar + float(k) * step
			var secs := ring
			if drag and k >= 6:
				var j := float(k - 5) / 6.0
				at += step * 0.9 * j * j
				f *= 1.0 - 0.028 * j
				secs = 0.8
			var key := "%.2f %.2f" % [f, secs]
			if not tines.has(key):
				tines[key] = _tine(f, secs)
			var g: float = ([0.13, 0.12, 0.13, 0.12] if hot else [0.2, 0.15, 0.16, 0.13])[sec] * (1.15 if k % every == 0 else 1.0)
			_lay(BL, BR, BW, tines[key], int(at * RATE), g, 0.65 * sin(float(k) * 0.9 + float(bi) * 1.7), 0.55)
	if not hot:
		var td := 0.0
		for k in 8:
			var f := _rain_note(float(GR_ARPS[3][pat[k]]), false) * (1.0 - 0.009 * float(k))
			_lay(BL, BR, BW, _tine(f, 0.8), int((15.0 * bar + td) * RATE), 0.2 - 0.015 * float(k), 0.5 * sin(float(k)), 0.7)
			td += step * (1.0 + 0.18 * float(k))
		for k in 11:
			var at := 16.0 * bar - 0.6 + 0.6 * (1.0 - pow(1.0 - float(k) / 11.0, 1.6))
			_lay(L, R, W, _ratchet(), int(at * RATE), 0.2, 0.0, 0.15)

	# ---- the lullaby. Drowned: on the box, then on the low glass bell, then on
	# a dark horn, driven, the glass back at its old height over it, the last
	# note hanging over the run-down. Risen: on the horn the whole way, the
	# glass with it, then an octave over it ----
	var bells := {}
	var horns := {}
	for sec in 4:
		var phrase: Array = GR_MEL_A if sec % 2 == 0 else GR_MEL_B
		var b0 := float(sec * 4) * bar
		var acc := 0.0
		for nt in phrase:
			var f := _rain_note(float(nt[0]), hot)
			var beats: float = nt[1]
			var at := b0 + acc * beat
			acc += beats
			if not hot and at >= 15.0 * bar:
				break                                        # the run-down bar is the box's alone
			var p := int(at * RATE)
			if not hot and sec == 0:
				var key := "%.2f %.2f" % [f, ring]
				if not tines.has(key):
					tines[key] = _tine(f, ring)
				_lay(BL, BR, BW, tines[key], p, 0.27, -0.2, 0.6)
				continue
			var gf := f * (2.0 if sec >= 2 else 1.0)
			var gk := snappedf(gf, 0.01)
			if not bells.has(gk):
				bells[gk] = _glass(gf, 1.5)
			_lay(L, R, W, bells[gk], p, 0.1 if sec >= 2 else (0.13 if hot else 0.22), 0.15, 0.7)
			if not hot and sec == 1:
				continue
			var hold := beats + (3.0 if not hot and at + beats * beat > 15.0 * bar - 0.01 else 0.0)
			var secs := hold * beat
			var hk := "%.2f %.2f" % [f, secs]
			if not horns.has(hk):
				var h := _wyn_horn(f, secs)
				if not hot:
					for i in h.size():
						h[i] = tanh(h[i] * 2.2)              # driven, breaking up
				horns[hk] = h
			_lay(L, R, W, horns[hk], p, 0.3, 0.0, 0.6)

	# ---- the drums. Drowned: the heartbeat, slowed, then taiko and a
	# half-time kit, the rain ticking the off-beats for its hats. Risen: four
	# to the floor, war drums on the off-beats, sixteenth hats, the snare
	# rolling into the phrases ----
	var taiko := _tom_cata(62.0)
	var kick := _kick_cata()
	var snare := _snare_cata()
	var hat := _hat_cata(0.03)
	var ohat := _hat_cata(0.18)
	var toms := [_tom_cata(150.0), _tom_cata(112.0), _tom_cata(84.0), _tom_cata(62.0)]
	var thump := _thump()
	var crash := _crash()
	var braam := _rain_braam(55.0)
	var ticks := [_droplet(2900.0), _droplet(3500.0), _droplet(4100.0)]
	for bi in bars:
		var b0 := bi * bar_n
		var sec := bi / 4
		var sb := bi % 4
		var last := not hot and bi == bars - 1             # the run-down: its downbeat, then nothing
		var kick16: Array = [0, 4, 8, 12]
		var snare16: Array = [4, 12]
		var taiko16: Array = [0, 3, 6, 8, 11, 14]
		if not hot:
			if last or sec == 0:
				kick16 = [0] if last else []
				snare16 = []
				taiko16 = [0]
			elif sec == 1:
				kick16 = [0, 10]
				snare16 = [8]
				taiko16 = [0, 6]
			else:
				kick16 = [0, 3, 10]
				snare16 = [8]
				taiko16 = [0, 6, 10, 12] if sec == 2 else [0, 3, 6, 8, 10, 12, 14]
		for k in taiko16:
			_lay(L, R, W, taiko, b0 + int(float(k) * s16), 0.42 if int(k) % 8 == 0 else 0.3, _rng.randf_range(-0.2, 0.2), 0.3)
		for k in kick16:
			_lay(L, R, W, kick, b0 + int(float(k) * s16), 0.5, 0.0, 0.05)
		for k in snare16:
			_lay(L, R, W, snare, b0 + int(float(k) * s16), 0.34 if hot else 0.4, 0.0, 0.45 if hot else 0.65)
		if not hot and sec == 0:
			for hb in [0.0, 0.28, 2.0, 2.28]:
				_lay(L, R, W, thump, b0 + int(float(hb) * beat * RATE), 0.42 if fposmod(float(hb), 1.0) < 0.1 else 0.27, 0.0, 0.15)
		if hot:
			for k in 16:
				_lay(L, R, W, hat, b0 + int(float(k) * s16), 0.085 if k % 2 == 0 else 0.05, 0.25 if k % 4 == 2 else -0.2, 0.1)
			if sec >= 2:
				for k in [2, 6, 10, 14]:
					_lay(L, R, W, ohat, b0 + int(float(k) * s16), 0.05, 0.3, 0.15)
		elif sec >= 2 and not last:
			for k in [2, 6, 10, 14]:
				_lay(L, R, W, ticks[(int(k) / 4 + bi) % 3], b0 + int(float(k) * s16), 0.08, 0.4 if int(k) % 8 == 2 else -0.4, 0.3)
		# into the next phrase: the toms tumbling, or (risen, into the middle and
		# the top) the snare rolling, sixteenths into thirty-seconds
		if sb == 3 and (hot or bi == 7 or bi == 11):
			if hot and (bi == 7 or bi == 15):
				for j in 12:
					var at16 := float(8 + j) if j < 4 else 12.0 + float(j - 4) * 0.5
					_lay(L, R, W, snare, b0 + int(at16 * s16), 0.08 + 0.2 * float(j) / 11.0, 0.15 * sin(float(j) * 1.3), 0.35)
			else:
				for k in 4:
					_lay(L, R, W, toms[k], b0 + int(float(12 + k) * s16), 0.32, [0.4, 0.15, -0.15, -0.4][k], 0.35)
		# braams and crashes on the phrases (drowned, a braam at the top and the peak)
		if (hot and sb == 0) or (not hot and (bi == 0 or bi == 8)):
			_lay(L, R, W, braam, b0, (0.34 if bi % 8 == 0 else 0.26) if hot else (0.3 if bi == 8 else 0.22), 0.0, 0.45)
		if sb == 0 and (hot or bi > 0):
			_lay(L, R, W, crash, b0, 0.16, 0.25, 0.5)

	# ---- the storm. Droplets striking all through (risen, each one played
	# backwards: out of nothing, rising, snatched away up into the sky) ----
	var drops: Array = []
	for k in 6:
		var d := _droplet(_rng.randf_range(2600.0, 6200.0) * (1.0 if hot else 0.5))
		if hot:
			d.reverse()
		drops.append(d)
	for k in int(loop_t * 7.0):
		_lay(L, R, W, drops[k % 6], _rng.randi_range(0, n - 1), _rng.randf_range(0.03, 0.08), _rng.randf_range(-0.9, 0.9), 0.4)
	if not hot:
		# thunder rolling all round; a riser of rain into the peak, and at the
		# peak a clap right overhead and the globe cracking again, slowed
		for e in [[0.3, 0.6, -0.4], [3.0 * bar + 2.0 * beat, 0.5, 0.6], [5.0 * bar + 0.1, 0.8, 0.5],
				[10.0 * bar + 2.0 * beat, 0.6, 0.7], [12.0 * bar, 1.0, -0.1], [14.0 * bar + beat, 0.7, -0.5]]:
			_lay(L, R, W, _thunder(float(e[1])), int(float(e[0]) * RATE), 1.0, float(e[2]), 0.0)
		var b7 := 7 * bar_n
		var lp := 0.0
		for i in bar_n:
			var u := float(i) / float(bar_n)
			lp += (0.05 + 0.5 * u * u) * (_rng.randf_range(-1.0, 1.0) - lp)
			var v := lp * u * u * 0.2 * (1.0 - smoothstep(0.985, 1.0, u))
			L[b7 + i] += v
			R[b7 + i] += v
			W[b7 + i] += v * 0.6
		_lay(L, R, W, _crack(), 8 * bar_n - int(0.03 * RATE), 0.7, 0.15, 0.25)
		_lay(L, R, W, _slow(_shatter(), 0.6), 8 * bar_n - 300, 0.5, 0.0, 0.5)
	else:
		# the storm played backwards into the downbeats: a glass bell into every
		# bar (the coming chord's root), thunder into every phrase, and into the
		# peak and the top the shatter, the globe putting itself back together
		var rbells := {}
		for bi in bars:
			var nb := (bi + 1) % bars
			var f: float = float(prog[nb][2][0]) * 2.0
			var key := snappedf(f, 0.01)
			if not rbells.has(key):
				var rg := _glass(f, 1.2)
				rg.reverse()
				rbells[key] = rg
			var rbell: PackedFloat32Array = rbells[key]
			_lay(L, R, W, rbell, nb * bar_n - rbell.size(), 0.16 if nb % 4 == 0 else 0.09, -0.35 if bi % 2 == 0 else 0.35, 0.6)
		for e in [[0, 0.9, -0.3], [4, 0.6, 0.4], [8, 0.9, 0.3], [12, 0.6, -0.4]]:
			var th := _thunder(float(e[1]))
			th.reverse()
			_lay(L, R, W, th, int(e[0]) * bar_n - th.size(), 0.9, float(e[2]), 0.1)
		var sh := _shatter()
		sh.reverse()
		for b in [0, 8]:
			_lay(L, R, W, sh, int(b) * bar_n - sh.size(), 0.45, 0.0, 0.45)

	# ---- the beds, sample by sample: the downpour either side, and the box.
	# Drowned, the box is read back off a wavering tape (wow and flutter, each a
	# whole number of turns round the loop), held every other sample and
	# stepped like a worn-out recording, its edges softened. Risen, it plays
	# straight, and three bands of the rain an octave apart each climb three
	# octaves a phrase, fading in at the bottom and out at the top, so the rain
	# rises and rises. The loop's last stretch runs first, unheard, so every
	# filter enters sample 0 as it left the last ----
	const NM := 131071
	const RQ := 0.986
	const RQ2 := RQ * RQ
	var nz := PackedFloat32Array()
	nz.resize(NM + 1)
	for k in NM + 1:
		nz[k] = _rng.randf_range(-1.0, 1.0)
	var inv := 1.0 / RATE
	var w1 := TAU * roundf(loop_t * 0.5) / loop_t
	var w2 := TAU * roundf(loop_t * 0.19) / loop_t
	var w3 := TAU * roundf(loop_t * 6.5) / loop_t
	var rise := bar * 4.0
	var bk := PackedFloat64Array(); bk.resize(6)
	var rl := 0.0; var rr := 0.0; var hl := 0.0; var hr := 0.0; var pour := 0.0
	var ql := 0.0; var qr := 0.0; var qw := 0.0; var ol := 0.0; var orr := 0.0
	var c0 := 0.0; var c1 := 0.0; var c2 := 0.0; var g0 := 0.0; var g1 := 0.0; var g2 := 0.0
	var y01 := 0.0; var y02 := 0.0; var y11 := 0.0; var y12 := 0.0; var y21 := 0.0; var y22 := 0.0
	for ii in range(-4096, n):
		var i := ii + n if ii < 0 else ii
		if (i & 0xFFFF) == 0 and _abort:
			return null                                    # the game is quitting
		if (i & 31) == 0:
			var t := float(i) * inv
			pour = (0.85 + 0.15 * sin(TAU * t * 3.0 / loop_t)) * (1.3 if not hot and i < 4 * bar_n else 1.0)
			if hot:
				for k in 3:
					var u := fposmod(t / rise + float(k) / 3.0, 1.0)
					var w := TAU * 280.0 * pow(8.0, u) * inv
					var a := sin(PI * u)
					bk[k] = 2.0 * RQ * cos(w)
					bk[k + 3] = (1.0 - RQ) * 2.0 * sin(w) * a * a
				c0 = bk[0]; c1 = bk[1]; c2 = bk[2]; g0 = bk[3]; g1 = bk[4]; g2 = bk[5]
		var xl := nz[(i * 3 + 23011) & NM]
		var xr := nz[(i * 13 + 4441) & NM]
		rl += 0.1 * (xl - rl)
		rr += 0.1 * (xr - rr)
		hl += 0.5 * (xl - hl)
		hr += 0.5 * (xr - hr)
		var dl := (rl * 0.08 + (xl - hl) * 0.028) * pour
		var dr := (rr * 0.08 + (xr - hr) * 0.028) * pour
		var dw := 0.0
		if hot:
			var v0 := nz[(i * 7 + 9001) & NM] * g0 + c0 * y01 - RQ2 * y02
			y02 = y01; y01 = v0
			var v1 := nz[(i * 5 + 71003) & NM] * g1 + c1 * y11 - RQ2 * y12
			y12 = y11; y11 = v1
			var v2 := nz[(i * 11 + 30011) & NM] * g2 + c2 * y21 - RQ2 * y22
			y22 = y21; y21 = v2
			dl += (v0 * 0.85 + v1 * 0.35 + v2 * 0.6) * 0.5 + BL[i]
			dr += (v0 * 0.35 + v1 * 0.85 + v2 * 0.6) * 0.5 + BR[i]
			dw = (v0 + v1 + v2) * 0.15 + BW[i]
		else:
			if (i & 1) == 0:
				var t := float(i) * inv
				var p := float(i) - 150.0 - 70.0 * sin(w1 * t) - 30.0 * sin(w2 * t + 1.3) - 1.6 * sin(w3 * t)
				if p < 0.0:
					p += float(n)
				var j := int(p)
				var fr := p - float(j)
				var j2 := j + 1 if j + 1 < n else 0
				ql = snappedf(BL[j] + (BL[j2] - BL[j]) * fr, 0.0125)
				qr = snappedf(BR[j] + (BR[j2] - BR[j]) * fr, 0.0125)
				qw = BW[j] + (BW[j2] - BW[j]) * fr
			ol += 0.55 * (ql - ol)
			orr += 0.55 * (qr - orr)
			dl += ol
			dr += orr
			dw = qw
		if ii >= 0:
			L[i] += dl
			R[i] += dr
			W[i] += dw

	# ---- the hall, run over the loop's tail first so the seam rings true;
	# longer when drowned, and everything driven harder ----
	var pre := int(RATE * 4.0)
	var src := PackedFloat32Array()
	src.resize(pre + n)
	for i in pre:
		src[i] = W[n - pre + i]
	for i in n:
		src[pre + i] = W[i]
	var wet := _reverb(src, 3.0 if hot else 3.6, 0.3).slice(pre)
	var hw := int(RATE * 0.013)
	var drive := 1.2 if hot else 1.35
	for i in n:
		var wl := wet[i]
		var wr := wet[i - hw] if i >= hw else wet[n - hw + i]
		L[i] = tanh((L[i] + wl * 0.6) * drive)
		R[i] = tanh((R[i] + wr * 0.6) * drive)
	var peak := 0.0
	for i in n:
		peak = maxf(peak, maxf(absf(L[i]), absf(R[i])))
	var gn := 0.9 / maxf(peak, 0.05)
	for i in n:
		L[i] *= gn
		R[i] *= gn
	return _wav_loop_stereo(L, R)

# 28: THE RAIN - TYPHOON (2026-12-22, his second bar at the Hospital). Between
# the drowned tune and the risen one, the same chords and the same lullaby out
# in open sea: a heaving 12/8 at 126. Low strings roll up and over each bar like
# a swell, a choir comes and goes with them, war drums gallop under it, and
# every second bar a wave gathers, breaks on the downbeat and runs back. Horns
# carry the lullaby at half its pace, so it takes eight bars to say what it said
# in four; the second time trombones and glass are with them. Then the eye: two
# bars with nothing in them but the music box, a heart, and the wind going
# round. And then all of it again, climbing, into the top. 24 bars, 46 s.
func _compose_rain_gale() -> AudioStreamWAV:
	var bar := 60.0 / 126.0 * 4.0
	var bars := 24
	var bar_n := int(RATE * bar)
	var n := bar_n * bars
	var loop_t := float(n) / RATE
	var e8 := float(bar_n) / 12.0                       # an eighth of the 12/8
	var L := PackedFloat32Array(); L.resize(n)
	var R := PackedFloat32Array(); R.resize(n)
	var W := PackedFloat32Array(); W.resize(n)

	# ---- [bass root, the choir's four voices, the box's arpeggio]; two bars to a
	# chord under the tune, one once it is climbing, its last D minor the B-flat ----
	var Am := [55.0, [110.0, 164.81, 220.0, 261.63], GR_ARPS[0]]
	var F := [43.65, [87.31, 130.81, 174.61, 220.0], GR_ARPS[1]]
	var Dm := [36.71, [73.42, 110.0, 146.83, 174.61], GR_ARPS[2]]
	var E := [41.2, [82.41, 123.47, 164.81, 207.65], GR_ARPS[3]]
	var Bb := [58.27, [116.54, 174.61, 233.08, 293.66], [349.23, 466.16, 587.33, 698.46]]
	var prog := [Am, Am, F, F, Dm, Dm, E, E, Am, Am, F, F, Dm, Dm, E, E, Am, F, Dm, E, Am, F, Bb, E]
	const EYE := 16                                     # (two bars from here)
	const CLIMB := 18

	# ---- the strings: up through the chord and down again twice a bar, loudest
	# at the top of the swell; at the last, each bar starts a step higher ----
	var strs := {}
	var turn := [0, 1, 2, 3, 2, 1]
	for bi in bars:
		if bi >= EYE and bi < CLIMB:
			continue
		var v: Array = prog[bi][1]
		var up: int = 0 if bi < CLIMB else [0, 1, 2, 2, 3, 4][bi - CLIMB]
		for k in 12:
			var at: int = int(turn[k % 6]) + up + (1 if bi % 2 == 1 and k >= 6 and bi < CLIMB else 0)
			var f: float = float(v[at % 4]) * pow(2.0, float(at / 4))
			var swell := pow(sin(PI * (float(k) + 0.6) / 12.6), 1.4)
			for oct: float in ([1.0, 2.0] if bi < 8 else [1.0, 2.0, 4.0]):
				var key := "%.2f %d" % [f * oct, int(swell * 3.0)]
				if not strs.has(key):
					strs[key] = _em_string(f, 0.5 + 0.3 * int(swell * 3.0)) if oct == 1.0 else _wyn_pluck(f * oct)     # (the basses bow it, the rest bite)
				var g := (0.13 + 0.17 * swell) * (1.0 if oct == 1.0 else (0.62 if oct == 2.0 else 0.3)) * (1.12 if k % 3 == 0 else 1.0)
				_lay(L, R, W, strs[key], bi * bar_n + int(k * e8), g, (-0.5 if k % 2 == 0 else 0.5) * (1.0 if oct == 1.0 else -1.0), 0.3)

	# ---- the choir, coming up under each bar and going down behind it ----
	var pads := {}
	var haas := int(RATE * 0.019)
	for bi in bars:
		var key := str(prog[bi][0])
		if not pads.has(key):
			var p := _wyn_pad(prog[bi][1], bar)
			for i in p.size():
				var u := float(i) / float(bar_n)
				p[i] *= 0.22 + 0.78 * pow(sin(PI * clampf(u * 0.86, 0.0, 1.0)), 1.6)
			pads[key] = p
		var g := 0.2 if bi < 8 else (0.27 if bi < EYE else (0.13 if bi < CLIMB else 0.24 + 0.02 * (bi - CLIMB)))
		_lay(L, R, W, pads[key], bi * bar_n, g, -0.6, 0.6)
		_lay(L, R, W, pads[key], bi * bar_n + haas, g, 0.6, 0.6)

	# ---- the bass and the low brass on it ----
	var basses := {}
	var growls := {}
	for bi in bars:
		var root: float = prog[bi][0]
		var line: Array = [[0, 3, 1.0], [3, 2, 1.0], [5, 1, 2.0], [6, 3, 1.0], [9, 2, 2.0], [11, 1, 1.0]]
		if bi >= EYE and bi < CLIMB:
			line = [[0, 12, 1.0]]
		for h: Array in line:
			var f := root * float(h[2])
			var secs: float = float(h[1]) * bar / 12.0 * 0.94
			var key := "%.2f %.3f" % [f, secs]
			if not basses.has(key):
				basses[key] = _wyn_bass(f, secs)
			var p := bi * bar_n + int(float(h[0]) * e8)
			_lay(L, R, W, basses[key], p, 0.18, 0.0, 0.05)
			if line.size() > 1 and (int(h[0]) % 6 == 0 or bi >= CLIMB):
				var gk := snappedf(f * 2.0, 0.01)
				if not growls.has(gk):
					growls[gk] = _beh_stab(f * 2.0)
				_lay(L, R, W, growls[gk], p, 0.14, 0.0, 0.25)

	# ---- the lullaby at half its pace, on horns; its second half with trombones
	# under them and glass over ----
	var horns := {}
	var bells := {}
	for sec in 2:
		var acc := 0.0
		for nt: Array in (GR_MEL_A if sec == 0 else GR_MEL_B):
			var f := float(nt[0]) * 0.5
			var secs := float(nt[1]) * 2.0 * bar * 0.25
			var p := int((float(sec * 8) * bar + acc) * RATE)
			acc += secs
			for o: float in ([1.0] if sec == 0 else [1.0, 0.5]):
				var hk := "%.2f %.2f" % [f * o, secs]
				if not horns.has(hk):
					horns[hk] = _wyn_horn(f * o, secs * 0.97)
				_lay(L, R, W, horns[hk], p, 0.46 if o == 1.0 else 0.26, 0.12 if o == 1.0 else -0.2, 0.6)
			if sec == 1:
				var gk := snappedf(f * 2.0, 0.01)
				if not bells.has(gk):
					bells[gk] = _glass(f * 2.0, 1.5)
				_lay(L, R, W, bells[gk], p, 0.17, 0.2, 0.7)
	# (and over the climb one note a bar, each higher than the last)
	for k in 6:
		var f: float = [349.23, 415.3, 440.0, 523.25, 587.33, 659.26][k]
		var p := (CLIMB + k) * bar_n
		_lay(L, R, W, _wyn_horn(f, bar * 0.97), p, 0.4 + 0.03 * k, 0.1, 0.6)
		_lay(L, R, W, _wyn_horn(f * 0.5, bar * 0.97), p, 0.26, -0.25, 0.6)
		_lay(L, R, W, _glass(f * 2.0, 1.6), p, 0.15, 0.3, 0.7)

	# ---- the box: by itself in the eye, dragging; then an octave up over the climb ----
	var tines := {}
	for bi in range(EYE, bars):
		var arp: Array = prog[bi][2]
		for k in 12:
			var f := float(arp[turn[k % 6]]) * (1.0 if bi < CLIMB else 2.0)
			var at := float(k) * e8
			if bi == CLIMB - 1 and k >= 6:
				var j := float(k - 5) / 6.0
				at += e8 * 0.7 * j * j
				f *= 1.0 - 0.02 * j
			var key := "%.2f" % f
			if not tines.has(key):
				tines[key] = _tine(f, 0.6)
			_lay(L, R, W, tines[key], bi * bar_n + int(at), 0.24 if bi < CLIMB else 0.1, 0.6 * sin(float(k) * 0.9 + float(bi) * 1.7), 0.6)

	# ---- the drums ----
	var taiko := _tom_cata(62.0)
	var kick := _kick_cata()
	var snare := _snare_cata()
	var thump := _thump()
	var crash := _crash()
	var braam := _rain_braam(55.0)
	var braam_f := _rain_braam(43.65)
	var toms := [_tom_cata(150.0), _tom_cata(112.0), _tom_cata(84.0), _tom_cata(62.0)]
	for bi in bars:
		var b0 := bi * bar_n
		if bi >= EYE and bi < CLIMB:
			for k: int in [0, 1, 6, 7]:
				_lay(L, R, W, thump, b0 + int(k * e8), 0.5 if k % 6 == 0 else 0.32, 0.0, 0.2)
			continue
		var gallop: Array = [0, 3, 5, 6, 9, 11] if bi < 8 else ([0, 2, 3, 5, 6, 8, 9, 11] if bi < EYE else [0, 2, 3, 5, 6, 8, 9, 10, 11])
		for k: int in gallop:
			_lay(L, R, W, taiko, b0 + int(k * e8), (0.4 if k % 6 == 0 else (0.32 if k % 3 == 0 else 0.22)), _rng.randf_range(-0.25, 0.25), 0.32)
		for k: int in ([0, 6] if bi < 8 else ([0, 5, 6] if bi < EYE else [0, 3, 6, 9])):
			_lay(L, R, W, kick, b0 + int(k * e8), 0.4, 0.0, 0.05)
		for k: int in ([6] if bi < 8 else [3, 9]):
			_lay(L, R, W, snare, b0 + int(k * e8), 0.46, 0.0, 0.6)
		if bi == 7 or bi == 15:
			for k in 4:
				_lay(L, R, W, toms[k], b0 + int((8 + k) * e8), 0.36, [0.4, 0.15, -0.15, -0.4][k], 0.35)
		if bi >= 22:
			for j in 24:
				var u := (float(bi - 22) + float(j) / 24.0) * 0.5
				_lay(L, R, W, snare, b0 + int(j * e8 * 0.5), 0.03 + 0.2 * u * u, 0.2 * sin(j * 1.3), 0.4)
	for e: Array in [[0, 0.36], [8, 0.34], [18, 0.3], [20, 0.28], [22, 0.3]]:
		_lay(L, R, W, braam if int(e[0]) != 22 else braam_f, int(e[0]) * bar_n, float(e[1]), 0.0, 0.45)
	for b: int in [0, 4, 8, 12, 18, 22]:
		_lay(L, R, W, crash, b * bar_n, 0.17, 0.25 if b % 8 == 0 else -0.25, 0.5)
	for e: Array in [[0, 1.0, -0.2], [6, 0.6, 0.6], [8, 0.9, 0.3], [13, 0.6, -0.6], [18, 1.0, 0.0], [21, 0.7, 0.5]]:
		_lay(L, R, W, _thunder(float(e[1])), int(e[0]) * bar_n, 1.0, float(e[2]), 0.05)

	# ---- the sea and the wind, sample by sample. A wave to every two bars: it
	# gathers low, stands up, breaks on the downbeat in foam, and hisses back.
	# The wind is one band of noise that climbs as the wave does. The loop's last
	# stretch runs first, unheard, so the filters meet at the seam ----
	const NM := 131071
	const RQ := 0.985
	var nz := PackedFloat32Array()
	nz.resize(NM + 1)
	for k in NM + 1:
		nz[k] = _rng.randf_range(-1.0, 1.0)
	var rl := 0.0; var rr := 0.0; var hl := 0.0; var hr := 0.0
	var y1 := 0.0; var y2 := 0.0; var c := 0.0; var gw := 0.0
	var low := 0.0; var high := 0.0; var pl := 1.0; var pr := 1.0
	for ii in range(-4096, n):
		var i := ii + n if ii < 0 else ii
		if (i & 0xFFFF) == 0 and _abort:
			return null                                    # the game is quitting
		if (i & 31) == 0:
			var u := float(i % (bar_n * 2)) / float(bar_n * 2)
			var eye := i >= EYE * bar_n and i < CLIMB * bar_n
			var gather := pow(u, 3.0)
			var foam := exp(-u * 8.0)
			var much := 0.45 if eye else 1.0
			low = (0.05 + 0.17 * gather + 0.1 * foam) * much
			high = (0.022 + 0.06 * gather * gather + 0.24 * foam) * much
			var side := sin(TAU * float(i) / float(bar_n * 4)) * 0.5 * gather
			pl = 1.0 - side
			pr = 1.0 + side
			var hz := 260.0 + 620.0 * (gather if not eye else 0.5 + 0.5 * sin(PI * float(i - EYE * bar_n) / float(bar_n * 2)))
			var w := TAU * hz / RATE
			c = 2.0 * RQ * cos(w)
			gw = (1.0 - RQ) * 2.0 * sin(w) * (0.5 + 1.1 * gather if not eye else 1.7)
		var xl := nz[(i * 3 + 23011) & NM]
		var xr := nz[(i * 13 + 4441) & NM]
		rl += 0.09 * (xl - rl)
		rr += 0.09 * (xr - rr)
		hl += 0.5 * (xl - hl)
		hr += 0.5 * (xr - hr)
		var y0 := nz[(i * 7 + 9001) & NM] * gw + c * y1 - RQ * RQ * y2
		y2 = y1
		y1 = y0
		if ii >= 0:
			L[i] += (rl * low + (xl - hl) * high) * pl + y0 * 0.5
			R[i] += (rr * low + (xr - hr) * high) * pr + y0 * 0.5
			W[i] += y0 * 0.35 + (rl + rr) * low * 0.12

	# ---- the hall, run over the loop's tail first so the seam rings true ----
	var pre := int(RATE * 4.0)
	var src := PackedFloat32Array()
	src.resize(pre + n)
	for i in pre:
		src[i] = W[n - pre + i]
	for i in n:
		src[pre + i] = W[i]
	var wet := _reverb(src, 3.2, 0.3).slice(pre)
	var hw := int(RATE * 0.013)
	for i in n:
		L[i] = tanh((L[i] + wet[i] * 0.6) * 1.25)
		R[i] = tanh((R[i] + (wet[i - hw] if i >= hw else wet[n - hw + i]) * 0.6) * 1.25)
	var peak := 0.0
	for i in n:
		peak = maxf(peak, maxf(absf(L[i]), absf(R[i])))
	var gn := 0.9 / maxf(peak, 0.05)
	for i in n:
		L[i] *= gn
		R[i] *= gn
	return _wav_loop_stereo(L, R)

# GLASS RAIN's notes as THE RAIN plays them: once he has risen, as they are;
# drowned, an octave down, and every G sharp (the E major's third, the
# lullaby's leading note) let down to G, so the E goes minor.
func _rain_note(f: float, hot: bool) -> float:
	if hot:
		return f
	var o := log(f / 415.3) / log(2.0)
	if absf(o - roundf(o)) < 0.01:
		f *= 0.943874
	return f * 0.5

# The braam on any root (THE RAIN's on A, 55 Hz): Wynard's wall of detuned
# brass-synth with its octave, fifth and double octave, the filter thrown open
# on the hit and closing, a sub under it.
func _rain_braam(f: float) -> PackedFloat32Array:
	var n := int(2.8 * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var fs := [f * 0.995, f * 1.005, f * 2.0, f * 2.0 * 1.004, f * 3.0, f * 4.0]
	var gs := [0.6, 0.6, 0.8, 0.8, 0.55, 0.3]
	var ps := PackedFloat32Array()
	ps.resize(fs.size())
	var l1 := 0.0
	var l2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := 0.0
		for k in fs.size():
			ps[k] = fposmod(ps[k] + float(fs[k]) / RATE, 1.0)
			x += (2.0 * ps[k] - 1.0) * float(gs[k])
		var fc := 300.0 + 1600.0 * minf(t / 0.1, 1.0) * exp(-maxf(0.0, t - 0.1) * 1.5)
		var a := 1.0 - exp(-TAU * fc / RATE)
		l1 += a * (x - l1)
		l2 += a * (l1 - l2)
		b[i] = (tanh(l2 * 0.45) + sin(TAU * f * t) * 0.25) * minf(t * 60.0, 1.0) * exp(-t * 0.85) * minf((2.8 - t) * 4.0, 1.0)
	return _peak1(b)

# A rendered sound played back slower, so lower and longer, as off a dragging
# tape (0.5: an octave down and twice the length).
func _slow(b: PackedFloat32Array, ratio: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(float(b.size() - 1) / ratio))
	for i in out.size():
		var x := float(i) * ratio
		var j := int(x)
		out[i] = b[j] + (b[j + 1] - b[j]) * (x - float(j))
	return out

# 18: under a cutscene. Nothing moving, something wrong. A drone low in D with
# a second D a hair sharp beating against it, breathing in eights; a choir
# holding a cluster a semitone wide; a toll far off, its own echo swelling up
# backward into each strike; glass ringing high and alone; and a heartbeat,
# slow, under all of it. A 24 s loop.
func _compose_cutscene() -> AudioStreamWAV:
	var secs := 24.0
	var n := int(RATE * secs)
	var L := PackedFloat32Array()
	L.resize(n)
	var R := PackedFloat32Array()
	R.resize(n)
	var W := PackedFloat32Array()
	W.resize(n)
	# the drone
	for i in n:
		var t := float(i) / RATE
		var swell := 0.6 + 0.4 * sin(TAU * t / 8.0 - PI * 0.5)
		var v := (sin(TAU * 36.71 * t) + sin(TAU * 37.15 * t) * 0.8 + sin(TAU * 55.0 * t) * 0.25) * 0.22 * swell
		L[i] += v
		R[i] += v
		W[i] += v * 0.15
	# the choir: D, E-flat and A held together, three times round
	for k in 3:
		_lay(L, R, W, _wyn_pad([146.83, 155.56, 220.0], 8.0), int(RATE * 8.0 * float(k)), 0.16, -0.25 + 0.25 * float(k), 0.8)
	# the toll, and itself swelling up backward into it
	for at in [0.0, 12.0]:
		var toll := _bell(73.42, 7.0, 0.3, 0.9)
		var rev := toll.slice(0, int(RATE * 2.5))
		rev.reverse()
		_lay(L, R, W, rev, int(RATE * (float(at) - 2.5)), 0.12, 0.0, 1.0)
		_lay(L, R, W, toll, int(RATE * float(at)), 0.3, 0.0, 0.9)
	# glass, high and alone
	for g in [[4.5, 932.33, -0.6], [10.0, 880.0, 0.5], [15.5, 1244.51, -0.3], [21.0, 932.33, 0.7]]:
		_lay(L, R, W, _glass(float(g[1]), 3.0), int(RATE * float(g[0])), 0.07, float(g[2]), 1.0)
	# the heartbeat
	var beat := PackedFloat32Array()
	beat.resize(int(RATE * 0.35))
	for i in beat.size():
		var t := float(i) / RATE
		beat[i] = sin(TAU * (42.0 + 30.0 * exp(-t * 25.0)) * t) * exp(-t * 11.0)
	var bt := 0.0
	while bt < secs:
		_lay(L, R, W, beat, int(RATE * bt), 0.35, 0.0, 0.1)
		_lay(L, R, W, beat, int(RATE * (bt + 0.32)), 0.22, 0.0, 0.1)
		bt += 2.0
	# the hall, run over the loop's tail first so the seam rings true
	var pre := int(RATE * 4.0)
	var src := PackedFloat32Array()
	src.resize(pre + n)
	for i in pre:
		src[i] = W[n - pre + i]
	for i in n:
		src[pre + i] = W[i]
	var wet := _reverb(src, 4.2, 0.35).slice(pre)
	var hw := int(RATE * 0.013)
	for i in n:
		var wl := wet[i]
		var wr := wet[i - hw] if i >= hw else wet[n - hw + i]
		L[i] = tanh((L[i] + wl * 0.6) * 1.1)
		R[i] = tanh((R[i] + wr * 0.6) * 1.1)
	var peak := 0.0
	for i in n:
		peak = maxf(peak, maxf(absf(L[i]), absf(R[i])))
	var gn := 0.9 / maxf(peak, 0.05)
	for i in n:
		L[i] *= gn
		R[i] *= gn
	return _wav_loop_stereo(L, R)

# ----------------------------------------------------------- 19 / 20 · LULLABY
# THE HOST's: a lullaby, sung in a nave. A man humming a cradle song in
# C-sharp minor, calm and tender, over an organ's pedal and her slow heart -
# Dr. Racquel, singing her to sleep - and her thin high voice with him from
# the first note, a hair sharp: two of them, one song. It is a court's music
# and a church's at once, as the two of them are a king and a relic: a bell
# tolled at the head of it, the strings plucked, a music box breaking each
# chord under the tune, the steady tick of her chitin for a clock; then a
# choir, and in the second half a slow drum for a procession and the song
# again in glass, two beats behind him, with a horn under the last phrase.
# When it turns desperate (20, from its second desperation) the same song at
# 92, the drum driving and stepping up into every bar, the tick in
# sixteenths, the bell and a braam at the head of every phrase, and her voice
# as loud as his.
var HOST_OO := [[320.0, 80.0, 1.0], [800.0, 120.0, 0.4], [2400.0, 220.0, 0.12]]     # his "oo", closed
var HOST_EE := [[480.0, 100.0, 0.55], [1950.0, 190.0, 0.6], [2950.0, 260.0, 0.35]]  # hers, thin and bright
# the tune: [semitones over C-sharp, beats], two phrases of four bars
var HOST_MEL_A := [[7, 2.0], [3, 1.0], [5, 1.0], [7, 1.5], [8, 0.5], [7, 1.0], [3, 1.0], [5, 2.0], [2, 1.0], [-2, 1.0], [0, 4.0]]
var HOST_MEL_B := [[3, 2.0], [5, 1.0], [7, 1.0], [10, 1.5], [8, 0.5], [7, 1.0], [5, 1.0], [3, 1.0], [2, 1.0], [3, 1.0], [5, 1.0], [7, 4.0]]
var HOST_ROOTS := [69.3, 55.0, 61.74, 69.3, 69.3, 55.0, 46.25, 51.91]          # c#m A B c#m | c#m A f#m G#
var HOST_PADS := [[138.59, 164.81, 207.65], [138.59, 164.81, 220.0], [123.47, 155.56, 185.0], [138.59, 164.81, 207.65],
	[138.59, 164.81, 207.65], [138.59, 164.81, 220.0], [138.59, 185.0, 220.0], [130.81, 155.56, 207.65]]

var _host_tabs := {}

# One sung note on a vowel table: a soft onset, a vibrato that blooms, a
# breath of noise; `sharp` pushes it off true (hers is never quite in tune).
func _host_note(f: float, secs: float, forms: Array, vib: float, sharp := 1.0) -> PackedFloat32Array:
	var key := "%d|%s" % [int(f * 10.0), str(forms[0][0])]
	if not _host_tabs.has(key):
		_host_tabs[key] = _choir_table(f, forms)
	var tab: PackedFloat32Array = _host_tabs[key]
	var n := int((secs + 0.25) * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := _rng.randf()
	var vr := _rng.randf_range(4.6, 5.6)
	for i in n:
		var t := float(i) / RATE
		var v := vib * sin(TAU * vr * t) * smoothstep(0.1, 0.6, t)
		ph = fposmod(ph + f * sharp * (1.0 + v) / RATE, 1.0)
		var env := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(secs - 0.05, secs + 0.25, t))
		b[i] = (_tabp(tab, ph) + _rng.randf_range(-1.0, 1.0) * 0.04) * env
	return b

func _compose_host(hot: bool) -> AudioStreamWAV:
	var bpm := 92.0 if hot else 72.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var bars := 16
	var n := int(RATE * bar * float(bars))
	var L := PackedFloat32Array()
	L.resize(n)
	var R := PackedFloat32Array()
	R.resize(n)
	var W := PackedFloat32Array()
	W.resize(n)
	# the pedal: C-sharp and the fifth over it, held as an organ holds them
	# under a hymn, breathing
	for i in n:
		var t := float(i) / RATE
		var swell := 0.65 + 0.35 * sin(TAU * t / (bar * 4.0) - PI * 0.5)
		var v := (sin(TAU * 34.65 * t) + sin(TAU * 34.95 * t) * 0.8 + sin(TAU * 69.3 * t) * 0.3 + sin(TAU * 103.83 * t) * 0.14) * 0.12 * swell
		L[i] += v
		R[i] += v
		W[i] += v * 0.12
	# her heart, once a bar (twice, hot)
	var heart := PackedFloat32Array()
	heart.resize(int(RATE * 0.35))
	for i in heart.size():
		var t := float(i) / RATE
		heart[i] = sin(TAU * (40.0 + 32.0 * exp(-t * 25.0)) * t) * exp(-t * 11.0)
	for b in bars:
		for h in (2 if hot else 1):
			var at := float(b) * bar + float(h) * bar * 0.5
			_lay(L, R, W, heart, int(RATE * at), 0.4, 0.0, 0.08)
			_lay(L, R, W, heart, int(RATE * (at + 0.3)), 0.26, 0.0, 0.08)
	# a bell, tolled on C-sharp at the head of the song and of its second half
	# (of every phrase, hot)
	var toll := _bell(138.59, minf(bar * 2.0, 6.0), 0.8, 0.4)
	for b in range(0, bars, 4 if hot else 8):
		_lay(L, R, W, toll, int(RATE * float(b) * bar), 0.3, 0.0, 0.7)
	# his song, twice through (resolving home the second time); hers over it
	# from the first note now, the two of them one, and growing; and the second
	# time through the song again in glass, an octave up and two beats behind
	# him: GLASS RAIN's own lullaby, answering itself
	var mel: Array = HOST_MEL_A + HOST_MEL_B + HOST_MEL_A + HOST_MEL_B.slice(0, HOST_MEL_B.size() - 1) + [[0, 4.0]]
	var bt := 0.0
	for nt in mel:
		var semi: int = int(nt[0])
		var secs: float = float(nt[1]) * beat
		var f := 138.59 * pow(2.0, float(semi) / 12.0)
		var bi := int(bt / 4.0)
		_lay(L, R, W, _host_note(f * (2.0 if hot else 1.0), secs * 0.96, HOST_OO, 0.006), int(RATE * bt * beat), 0.34, -0.15, 0.5)
		var g := 0.2 if hot else (0.06 if bi < 4 else (0.1 if bi < 8 else 0.14))
		_lay(L, R, W, _host_note(f * 4.0, secs * 0.96, HOST_EE, 0.018, 1.004), int(RATE * bt * beat), g, 0.3, 0.9)
		if hot or bi >= 8:
			_lay(L, R, W, _glass(f * 2.0, minf(secs + 0.9, 2.6)), int(RATE * (bt + 2.0) * beat), 0.11 if hot else 0.1, -0.4, 0.8)
		bt += float(nt[1])
	# the choir round them (from the second phrase; all through, hot)
	for b in bars:
		if not hot and b < 4:
			continue
		_lay(L, R, W, _wyn_pad(HOST_PADS[b % 8], bar), int(RATE * float(b) * bar), 0.1 if not hot else 0.13, 0.15 * sin(float(b)), 0.85)
	# a music box under them, each bar's chord broken in eighths: the cradle
	# song's own instrument (from the second phrase; an octave higher in the
	# back half of each bar, hot)
	var tines := {}
	for b in bars:
		if not hot and b < 4:
			continue
		var ch: Array = HOST_PADS[b % 8]
		for e in 8:
			var f: float = float(ch[int([0, 1, 2, 1, 0, 2, 1, 2][e])]) * (8.0 if hot and e >= 4 else 4.0)
			var key := int(f * 10.0)
			if not tines.has(key):
				tines[key] = _tine(f, 0.9)
			_lay(L, R, W, tines[key], int(RATE * (float(b) * bar + float(e) * beat * 0.5)), 0.075 + (0.025 if e % 4 == 0 else 0.0),
				0.45 if e % 2 == 0 else -0.45, 0.6)
	# the court's strings, plucked: each bar's bass and the fifth over it (the
	# whole figure, root fifth octave fifth, hot)
	var plucks := {}
	for b in bars:
		if not hot and b < 2:
			continue
		var root: float = HOST_ROOTS[b % 8]
		for q in 4:
			if not hot and q % 2 == 1:
				continue
			var f: float = root * 4.0 * float([1.0, 1.5, 2.0, 1.5][q])
			var key := int(f * 10.0)
			if not plucks.has(key):
				plucks[key] = _wyn_pluck(f)
			_lay(L, R, W, plucks[key], int(RATE * (float(b) * bar + float(q) * beat)), 0.15 if q == 0 else 0.11, -0.2, 0.45)
	# a horn holding each bar's root under the last phrase (all through, hot)
	var horns := {}
	for b in bars:
		if not hot and b < 12:
			continue
		var f: float = float(HOST_ROOTS[b % 8]) * 4.0
		var key := int(f * 10.0)
		if not horns.has(key):
			horns[key] = _wyn_horn(f, bar * 0.92)
		_lay(L, R, W, horns[key], int(RATE * float(b) * bar), 0.11 if hot else 0.07, 0.1, 0.7)
	# her: the tick of chitin, steady as a clock, left then right (in
	# sixteenths, hot), and at the end of each fourth bar a rattle of it, quickening
	var clicks := [_clack(1900.0), _clack(2400.0), _clack(1500.0)]
	var div := 4 if hot else 2
	for b in bars:
		if not hot and b < 2:
			continue
		for e in 4 * div:
			var at := float(b) * bar + float(e) * beat / float(div)
			var g := 0.05 + (0.03 if e % div == 0 else 0.0) + _rng.randf_range(0.0, 0.015)
			_lay(L, R, W, clicks[e % 3], int(RATE * at), g, 0.6 if e % 2 == 0 else -0.6, 0.35)
		if b % 4 == 3:
			for r in 14:
				var u := float(r) / 13.0
				var at := float(b + 1) * bar - 2.0 * beat * (1.0 - u) * (1.0 - u)
				_lay(L, R, W, clicks[r % 3], int(RATE * at) - 1, 0.03 + 0.06 * u, _rng.randf_range(-0.5, 0.5), 0.4)
	# the procession: a drum on the first of the bar and a softer one on the
	# third, the bass with them (the back half; all through and driving, hot,
	# with a step up into every bar)
	var drum := _drum(1.0)
	var basses := {}
	for b in bars:
		if not hot and b < 8:
			continue
		var root: float = HOST_ROOTS[b % 8]
		var key := int(root * 10.0)
		if not basses.has(key):
			basses[key] = _wyn_bass(root * 2.0, beat * 1.7)
		for q in [0, 2]:
			var at := float(b) * bar + float(q) * beat
			_lay(L, R, W, drum, int(RATE * at), 0.5 if q == 0 else (0.36 if hot else 0.2), 0.0, 0.35)
			_lay(L, R, W, basses[key], int(RATE * at), 0.22 if q == 0 else 0.16, 0.0, 0.1)
		if hot:
			_lay(L, R, W, drum, int(RATE * (float(b + 1) * bar - beat * 0.5)), 0.24, 0.0, 0.35)
	if hot:
		var braam := _wyn_braam_hit()
		for b in range(0, bars, 4):
			_lay(L, R, W, braam, int(RATE * float(b) * bar), 0.3, 0.0, 0.6)
	# the last bar rises back into the first
	for i in int(RATE * bar):
		var k := n - int(RATE * bar) + i
		var u := float(i) / (RATE * bar)
		var x := _rng.randf_range(-1.0, 1.0) * u * u * 0.04
		L[k] += x
		R[k] += x
		W[k] += x
	# the hall - a nave, now - run over the loop's tail first so the seam rings true
	var pre := int(RATE * 3.0)
	var src := PackedFloat32Array()
	src.resize(pre + n)
	for i in pre:
		src[i] = W[n - pre + i]
	for i in n:
		src[pre + i] = W[i]
	var wet := _reverb(src, 4.2, 0.36).slice(pre)
	var hw := int(RATE * 0.013)
	for i in n:
		var wl := wet[i]
		var wr := wet[i - hw] if i >= hw else wet[n - hw + i]
		L[i] = tanh((L[i] + wl * 0.6) * 1.15)
		R[i] = tanh((R[i] + wr * 0.6) * 1.15)
	var peak := 0.0
	for i in n:
		peak = maxf(peak, maxf(absf(L[i]), absf(R[i])))
	var gn := 0.9 / maxf(peak, 0.05)
	for i in n:
		L[i] *= gn
		R[i] *= gn
	return _wav_loop_stereo(L, R)

# ---------------------------------------------------- 25 · LULLABY, FRANTIC
# THE HOST's second form (hostqueen.gd, 2026-12-09, QUEEN OF CORPSES, asked
# for: "frantic remix of music plays, of course"). The cradle song at 140, in
# C-sharp minor still, and his voice gone out of it: hers alone on the tune,
# an octave up and further off true; under her a kick on every beat pumping a
# distorted bass in eighths, the war drums with a roll into every fourth bar, a
# snare on two and four, hats in sixteenths, the choir, a braam every second
# bar, the bell every fourth, and the music box shattered: its tines in
# sixteenths, octaves thrown about, some of them gone.
func _compose_host_frantic() -> AudioStreamWAV:
	var bpm := 140.0
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var bars := 16
	var n := int(RATE * bar * float(bars))
	var L := PackedFloat32Array()
	L.resize(n)
	var R := PackedFloat32Array()
	R.resize(n)
	var W := PackedFloat32Array()
	W.resize(n)
	var kick := _kick_cata()
	var snare := _snare_cata()
	var hat := _hat_cata(0.05)
	var drum := _drum(1.0)
	for b in bars:
		for q in 4:
			var at := float(b) * bar + float(q) * beat
			_lay(L, R, W, kick, int(RATE * at), 0.52, 0.0, 0.05)
			if q == 1 or q == 3:
				_lay(L, R, W, snare, int(RATE * at), 0.28, 0.05, 0.3)
			if q == 0 or q == 2:
				_lay(L, R, W, drum, int(RATE * at), 0.42, -0.1, 0.35)
		if b % 2 == 1:
			_lay(L, R, W, kick, int(RATE * (float(b) * bar + 3.5 * beat)), 0.36, 0.0, 0.05)
		for e in 16:
			_lay(L, R, W, hat, int(RATE * (float(b) * bar + float(e) * beat * 0.25)), 0.05 + (0.03 if e % 4 == 2 else 0.0), 0.5 if e % 2 == 0 else -0.5, 0.2)
		if b % 4 == 3:
			for r in 8:
				_lay(L, R, W, drum, int(RATE * (float(b) * bar + 2.0 * beat + float(r) * beat * 0.25)), 0.18 + 0.04 * float(r), _rng.randf_range(-0.4, 0.4), 0.35)
	# the bass, distorted, pumped by the kick
	var basses := {}
	for b in bars:
		var root: float = float(HOST_ROOTS[b % 8]) * 2.0
		var key := int(root * 10.0)
		if not basses.has(key):
			var note := PackedFloat32Array()
			note.resize(int(RATE * beat * 0.5))
			for i in note.size():
				var t := float(i) / RATE
				var x := _saw(root * t) + _saw(root * 1.006 * t) * 0.8 + sin(TAU * root * 0.5 * t) * 1.2
				var env := minf(t * 400.0, 1.0) * (1.0 - 0.75 * smoothstep(0.0, beat * 0.5, t))
				note[i] = tanh(x * 2.2) * env * (1.0 - exp(-t * 14.0) * 0.85)
			basses[key] = note
		for e in 8:
			_lay(L, R, W, basses[key], int(RATE * (float(b) * bar + float(e) * beat * 0.5)), 0.16 if e % 2 == 0 else 0.12, 0.0, 0.05)
	# her, alone on the tune
	var mel: Array = HOST_MEL_A + HOST_MEL_B + HOST_MEL_A + HOST_MEL_B.slice(0, HOST_MEL_B.size() - 1) + [[0, 4.0]]
	var bt := 0.0
	for nt in mel:
		var semi: int = int(nt[0])
		var secs: float = float(nt[1]) * beat
		var f := 138.59 * pow(2.0, float(semi) / 12.0)
		_lay(L, R, W, _host_note(f * 4.0, secs * 0.92, HOST_EE, 0.03, 1.012), int(RATE * bt * beat), 0.26, 0.15, 0.8)
		if bt >= 32.0:
			_lay(L, R, W, _glass(f * 2.0, minf(secs + 0.6, 1.8)), int(RATE * (bt + 1.0) * beat), 0.1, -0.45, 0.8)
		bt += float(nt[1])
	# the choir, the bell, the braam
	for b in bars:
		_lay(L, R, W, _wyn_pad(HOST_PADS[b % 8], bar), int(RATE * float(b) * bar), 0.12, 0.15 * sin(float(b)), 0.85)
	var toll := _bell(138.59, minf(bar * 2.0, 4.0), 0.8, 0.4)
	for b in range(0, bars, 4):
		_lay(L, R, W, toll, int(RATE * float(b) * bar), 0.26, 0.0, 0.7)
	var braam := _wyn_braam_hit()
	for b in range(0, bars, 2):
		_lay(L, R, W, braam, int(RATE * float(b) * bar), 0.26, 0.0, 0.6)
	# the music box, shattered
	var tines := {}
	for b in bars:
		var ch: Array = HOST_PADS[b % 8]
		for e in 16:
			if _rng.randf() < 0.3:
				continue
			var f: float = float(ch[_rng.randi() % 3]) * (8.0 if _rng.randf() < 0.45 else 4.0)
			var key := int(f * 10.0)
			if not tines.has(key):
				tines[key] = _tine(f, 0.5)
			_lay(L, R, W, tines[key], int(RATE * (float(b) * bar + float(e) * beat * 0.25)), _rng.randf_range(0.04, 0.08), _rng.randf_range(-0.7, 0.7), 0.6)
	# the last bar rises back into the first
	for i in int(RATE * bar):
		var k := n - int(RATE * bar) + i
		var u := float(i) / (RATE * bar)
		var x := _rng.randf_range(-1.0, 1.0) * u * u * 0.06
		L[k] += x
		R[k] += x
		W[k] += x
	var pre := int(RATE * 2.0)
	var src := PackedFloat32Array()
	src.resize(pre + n)
	for i in pre:
		src[i] = W[n - pre + i]
	for i in n:
		src[pre + i] = W[i]
	var wet := _reverb(src, 2.6, 0.3).slice(pre)
	var hw := int(RATE * 0.011)
	for i in n:
		var wl := wet[i]
		var wr := wet[i - hw] if i >= hw else wet[n - hw + i]
		L[i] = tanh((L[i] + wl * 0.45) * 1.3)
		R[i] = tanh((R[i] + wr * 0.45) * 1.3)
	var peak := 0.0
	for i in n:
		peak = maxf(peak, maxf(absf(L[i]), absf(R[i])))
	var gn := 0.9 / maxf(peak, 0.05)
	for i in n:
		L[i] *= gn
		R[i] *= gn
	return _wav_loop_stereo(L, R)
