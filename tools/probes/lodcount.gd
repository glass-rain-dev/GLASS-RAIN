extends SceneTree
# How much work the soldiers' LOD leaves (windowed, so the camera's view counts;
# LVL default 10, STG default 14, SECS default 15): every physics tick, for each
# living soldier on foot, how often he is animated and moved by bot.gd's rules as
# they stand (_animate_lod, _move_lod: read from bot.gd's LOD_* constants) and
# as they were before 2026-11-20 (OLD below), summed into calls a tick, and the
# milliseconds that is at the Mire's measured costs (ANIM_US, MOVE_US a call).
# A count, not a timing: the laptop's timings swing by half from run to run.
const OLD_ANIM := [[6400.0, 8], [2025.0, 4], [484.0, 2]]
const OLD_MOVE := [[4900.0, 4], [1600.0, 3], [324.0, 2]]
const ANIM_US := 23.6
const MOVE_US := 20.7
var _t0 := 0
var _p: Node3D
var _ticks := 0
var _men := 0.0
var _seen := 0.0
var _a_old := 0.0
var _a_new := 0.0
var _m_old := 0.0
var _m_new := 0.0
var _hist := {}
var _far_kinds := {}

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "10")))
	ms.set("_stage", int(_env("STG", "14")) - 1)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()

static func _tier(d2: float, table: Array) -> int:
	for row in table:
		if d2 > float(row[0]):
			return int(row[1])
	return 1

func _physics_process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	_p.set("_hp", 99999.0)
	if t < 14.0:
		return false
	var Bot: GDScript = load("res://scripts/bot.gd")
	var new_anim: Array = Bot.get("LOD_ANIM")
	var new_move: Array = Bot.get("LOD_MOVE")
	_ticks += 1
	for b in get_nodes_in_group("bots"):
		if not (b is Node3D) or bool(b.get("_dead")) or b.get("is_gargoyle") == true or not b.has_method("_in_view"):
			continue
		var d2 := (b as Node3D).global_position.distance_squared_to(_p.global_position)
		var seen: bool = b.call("_in_view")
		_men += 1.0
		_seen += 1.0 if seen else 0.0
		var band := int(sqrt(d2) / 10.0) * 10
		if d2 > 3600.0:
			var kk := str(b.get("_kind")) + ("(sentry)" if b.get("is_sentry") == true else "") + ("(sniper)" if b.get("is_sniper") == true else "")
			_far_kinds[kk] = int(_far_kinds.get(kk, 0)) + 1
		_hist[band] = int(_hist.get(band, 0)) + 1
		for k in 2:
			var table: Array = OLD_ANIM if k == 0 else new_anim
			var every := _tier(d2, table)
			if b.get("is_warden") != true and not seen:
				every = maxi(every, 2 if d2 < 576.0 else 8)
			if k == 0:
				_a_old += 1.0 / float(every)
			else:
				_a_new += 1.0 / float(every)
		_m_old += 1.0 / float(_tier(d2, OLD_MOVE))
		_m_new += 1.0 / float(_tier(d2, new_move))
	if t > 14.0 + float(_env("SECS", "15")):
		var n := float(_ticks)
		var bands := PackedStringArray()
		var keys := _hist.keys()
		keys.sort()
		for k in keys:
			bands.append("%d-%dm %.0f" % [k, k + 10, float(_hist[k]) / n])
		print("LODCOUNT L%s stg%s: %.0f men on foot, %.0f in view | by distance: %s" % [_env("LVL", "10"), _env("STG", "14"), _men / n, _seen / n, ", ".join(bands)])
		var fk := PackedStringArray()
		for k in _far_kinds:
			fk.append("%s %.1f" % [k, float(_far_kinds[k]) / n])
		print("LODCOUNT beyond 60 m, by kind: " + ", ".join(fk))
		print("LODCOUNT animated a tick: %.1f before, %.1f now | moved a tick: %.1f before, %.1f now (men still on the floor skip it either way)" % [_a_old / n, _a_new / n, _m_old / n, _m_new / n])
		print("LODCOUNT at the Mire's costs: %.2f ms a tick before, %.2f now (%.2f saved)" % [(_a_old * ANIM_US + _m_old * MOVE_US) / n / 1000.0, (_a_new * ANIM_US + _m_new * MOVE_US) / n / 1000.0, ((_a_old - _a_new) * ANIM_US + (_m_old - _m_new) * MOVE_US) / n / 1000.0])
		quit()
		return true
	return false
