extends RefCounted
# RUN HISTORY: what each run did, kept from one run to the next (2026-12-17,
# asked for: "stat tracking for runs ... a menu for prev runs ... damage dealt
# and taken, enemies killed, overall time, death point etc. particularly
# interested in tracking damage by source and medkit usage").
#
# `run` is the run being played ({} when there is none, so a probe's free play
# records nothing). main.gd begins one with a story run or a debug deploy, opens
# a wave on each fight map (wave_begin), closes it as the map is cleared
# (wave_end), and ends the run as you die, win or quit (finish). It is written to
# `path` as each wave ends and as the run does, newest first, the last KEEP. What
# feeds it:
#   dealt: Main.execute (EXECUTIONER's hook, in every enemy's take_damage) while
#     Main._src is one of your weapons, after every multiplier and no more than
#     the health it had left; and the burns (bot.gd);
#   taken: player.gd take_damage, by whoever struck (Main.foe_name) or what
#     Main._hurt_by names (the shelling, a mine, a shell's blast); a fall into the
#     void (player.gd void_fall);
#   kills: bot.gd and mangler.gd as they die by your hand, a boss as it falls;
#   medkits: picked up (player.gd add_medkit), used, and what they healed.
# A run still "running" in the file when it is read again, and not the one being
# played, was cut off (the window shut, a crash): it reads ABANDONED.

const Hud = preload("res://scripts/hud.gd")
const Build = preload("res://scripts/build.gd")

const PATH := "user://runs.json"
const KEEP := 60
# Your weapons, as Main._src names them, and what the history calls them.
const YOURS := {
	"pistol": "PISTOL", "smg": "SMG", "rifle": "ASSAULT RIFLE", "shotgun": "SHOTGUN", "lmg": "LMG",
	"launcher": "GRENADE LAUNCHER", "atrifle": "ANTI-TANK RIFLE", "c4": "C4", "melee": "MELEE", "burning": "BURNING",
}
const OUTCOME := {"died": "DIED", "won": "CLEARED", "quit": "QUIT", "abandoned": "ABANDONED", "running": "IN PROGRESS"}

const INK := Color(0.86, 0.88, 0.92)
const DIM := Color(0.6, 0.63, 0.68)
const GOLD := Color(0.86, 0.8, 0.62)
const DEALT_COL := Color(0.92, 0.72, 0.38)
const TAKEN_COL := Color(0.86, 0.26, 0.2)
const KILL_COL := Color(0.64, 0.7, 0.78)
const HEAL_COL := Color(0.46, 0.8, 0.56)

static var run := {}
static var path := PATH          # (a probe writes its own file: runstatscheck.gd)

# ------------------------------------------------------------ recording ----

static func begin(debug: bool, act := 1) -> void:
	var up: Script = load("res://scripts/updates.gd")
	run = {
		"id": int(Time.get_unix_time_from_system() * 1000.0), "date": Time.get_datetime_string_from_system(false, true),
		"version": str(up.call("version_text", up.call("local_entry"))), "debug": debug, "act": act,
		"outcome": "running", "wave": 0, "map": "", "by": "", "last": "", "time": 0.0,
		"dealt": {}, "taken": {}, "kills": {}, "kills_by": {}, "headshots": 0,
		"kits_found": 0, "kits_used": 0, "healed": 0.0, "waves": [], "guns": [], "perks": [],
	}

static func live() -> bool:
	return not run.is_empty() and str(run["outcome"]) == "running"

static func _wave() -> Dictionary:
	var w: Array = run["waves"]
	return w[w.size() - 1] if not w.is_empty() else {}

static func _add(d: Dictionary, k: String, x: float) -> void:
	d[k] = float(d.get(k, 0.0)) + x

static func dealt(src: String, amount: float) -> void:
	if not live() or amount <= 0.0 or not YOURS.has(src):
		return
	_add(run["dealt"], src, amount)
	var w := _wave()
	if not w.is_empty():
		_add(w, "dealt", amount)

static func taken(by: String, amount: float) -> void:
	if not live() or amount <= 0.0:
		return
	by = by if by != "" else "OTHER"
	_add(run["taken"], by, amount)
	run["last"] = by
	var w := _wave()
	if not w.is_empty():
		_add(w, "taken", amount)

# What ended you when nothing struck you (the run ended by your own hand).
static func cause(by: String) -> void:
	if live():
		run["last"] = by

static func kill(kind: String, src: String) -> void:
	if not live():
		return
	_add(run["kills"], kind, 1.0)
	if src != "":
		_add(run["kills_by"], src if YOURS.has(src) else "other", 1.0)
	var w := _wave()
	if not w.is_empty():
		_add(w, "kills", 1.0)

static func headshot() -> void:
	if live():
		run["headshots"] = int(run["headshots"]) + 1

static func kit_found() -> void:
	if live():
		run["kits_found"] = int(run["kits_found"]) + 1

static func kit_used(healed: float) -> void:
	if not live():
		return
	run["kits_used"] = int(run["kits_used"]) + 1
	run["healed"] = float(run["healed"]) + maxf(healed, 0.0)
	var w := _wave()
	if not w.is_empty():
		_add(w, "kits", 1.0)

# Play time: the run's own, and the wave's while you are on its map.
static func tick(delta: float, fighting: bool) -> void:
	if not live():
		return
	run["time"] = float(run["time"]) + delta
	var w := _wave()
	if fighting and not w.is_empty():
		_add(w, "time", delta)

static func wave_begin(wave: int, map: String) -> void:
	if not live():
		return
	var w := _wave()
	if not w.is_empty() and int(w["wave"]) == wave:
		return                       # (the same wave's map again)
	(run["waves"] as Array).append({"wave": wave, "map": map, "time": 0.0, "dealt": 0.0, "taken": 0.0, "kills": 0.0, "kits": 0.0, "cleared": false})
	run["wave"] = wave
	run["map"] = map
	save()                           # (so a run cut off on its first map is still there, ABANDONED)

static func wave_end(guns: Array, perks: Array) -> void:
	if not live():
		return
	var w := _wave()
	if not w.is_empty():
		w["cleared"] = true
	run["guns"] = guns
	run["perks"] = perks
	save()

static func finish(outcome: String, guns: Array, perks: Array) -> void:
	if not live():
		return
	run["outcome"] = outcome
	if outcome == "died":
		run["by"] = str(run["last"])
	run["guns"] = guns
	run["perks"] = perks
	save()

static func save() -> void:
	if run.is_empty():
		return
	var keep := [run.duplicate(true)]
	for r: Dictionary in load_all():
		if int(r.get("id", 0)) != int(run["id"]):
			keep.append(r)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(keep.slice(0, KEEP)))

static func load_all() -> Array:
	if not FileAccess.file_exists(path):
		return []
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (j is Array):
		return []
	var out := []
	for r: Variant in j:
		if r is Dictionary:
			var d: Dictionary = r
			if str(d.get("outcome", "")) == "running" and (run.is_empty() or int(d.get("id", 0)) != int(run.get("id", -1))):
				d["outcome"] = "abandoned"
			out.append(d)
	return out

# ------------------------------------------------------------- the panel ----

static func clock(secs: float) -> String:
	var h := int(secs / 3600.0)
	var m := int(secs / 60.0) % 60
	var s := int(secs) % 60
	return ("%d:%02d:%02d" % [h, m, s]) if h > 0 else ("%d:%02d" % [m, s])

static func num(x: float) -> String:
	var s := str(int(round(x)))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out

# "2026-12-17 14:03:22" as "17 DEC 14:03".
static func when(date: String) -> String:
	var p := date.split(" ")
	var d := p[0].split("-")
	if d.size() != 3:
		return date
	var months := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
	var mo := clampi(int(d[1]) - 1, 0, 11)
	return "%s %s %s" % [d[2], months[mo], p[1].left(5) if p.size() > 1 else ""]

static func headline(r: Dictionary) -> String:
	var o := str(r.get("outcome", ""))
	var w := "WAVE %02d" % int(r.get("wave", 0))
	match o:
		"won":
			return "CLEARED  ·  ALL %d WAVES" % int(r.get("wave", 0))
		"died":
			return "DIED ON %s" % w
		_:
			return "%s ON %s" % [str(OUTCOME.get(o, o.to_upper())), w]

static func _sum(d: Dictionary) -> float:
	var t := 0.0
	for k: String in d:
		t += float(d[k])
	return t

# The history as a panel over the menu's right (as the patch notes are): the
# runs down its left, newest first, and the one picked laid out beside them.
# `runs` is for the probes; the game reads the file.
static func panel(runs: Variant = null) -> PanelContainer:
	var all: Array = runs if runs is Array else load_all()
	var p := PanelContainer.new()
	Build.props(p, {anchor_left = 0.38, anchor_right = 0.97, anchor_top = 0.06, anchor_bottom = 0.94, visible = false})
	var sb := StyleBoxFlat.new()
	Build.props(sb, {
		bg_color = Color(0.03, 0.035, 0.05, 0.95), border_color = Color(GOLD, 0.45), border_width_left = 2,
		content_margin_left = 28.0, content_margin_right = 24.0, content_margin_top = 20.0, content_margin_bottom = 16.0,
	})
	p.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	var top := HBoxContainer.new()
	top.add_child(Hud.label("RUN HISTORY", 30, INK, Hud.display(6)))
	var count := Hud.label("   %d RUN%s" % [all.size(), "" if all.size() == 1 else "S"], 14, DIM, Hud.caption(4))
	count.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(count)
	vb.add_child(top)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	vb.add_child(body)
	var list_scroll := ScrollContainer.new()
	Build.props(list_scroll, {horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED, custom_minimum_size = Vector2(220.0, 0.0)})
	body.add_child(list_scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(list)
	var detail_scroll := ScrollContainer.new()
	Build.props(detail_scroll, {horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED, size_flags_horizontal = Control.SIZE_EXPAND_FILL})
	body.add_child(detail_scroll)
	var pad := MarginContainer.new()       # (clear of the scrollbar)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 16)
	detail_scroll.add_child(pad)
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 5)
	pad.add_child(detail)
	if all.is_empty():
		var none := Hud.label("No runs recorded yet. Runs are kept from now on: each one as it ends.", 15, DIM, Hud.caption(1))
		Build.props(none, {autowrap_mode = TextServer.AUTOWRAP_WORD_SMART, size_flags_horizontal = Control.SIZE_EXPAND_FILL})
		detail.add_child(none)
	var buttons: Array[Button] = []
	for i in all.size():
		var r: Dictionary = all[i]
		var b := Button.new()
		var tag := ("   ACT II" if int(r.get("act", 1)) == 2 else "") + ("   DEBUG" if bool(r.get("debug", false)) else "")
		Build.props(b, {
			text = "%s   %s%s\n%s" % [when(str(r.get("date", ""))), clock(float(r.get("time", 0.0))), tag, headline(r)],
			flat = true, focus_mode = Control.FOCUS_NONE, alignment = HORIZONTAL_ALIGNMENT_LEFT, toggle_mode = true,
		})
		b.add_theme_font_override("font", Hud.caption(2))
		b.add_theme_font_size_override("font_size", 13)
		var oc := str(r.get("outcome", ""))
		var c := TAKEN_COL.lightened(0.2) if oc == "died" else (HEAL_COL if oc == "won" else DIM)
		b.add_theme_color_override("font_color", c)
		b.add_theme_color_override("font_hover_color", Color(1.0, 0.78, 0.42))
		b.add_theme_color_override("font_pressed_color", Color(1.0, 0.86, 0.6))
		b.add_theme_color_override("font_hover_pressed_color", Color(1.0, 0.86, 0.6))
		list.add_child(b)
		buttons.append(b)
		b.pressed.connect(func() -> void:
			for o: Button in buttons:
				o.button_pressed = o == b
			_show(r, detail)
			detail_scroll.scroll_vertical = 0)
	if not all.is_empty():
		buttons[0].button_pressed = true
		_show(all[0], detail)
	var close := Button.new()
	Build.props(close, {text = "CLOSE", flat = true, focus_mode = Control.FOCUS_NONE, size_flags_horizontal = Control.SIZE_SHRINK_END})
	close.add_theme_font_override("font", Hud.display(3))
	close.add_theme_font_size_override("font_size", 18)
	close.add_theme_color_override("font_color", Color(0.78, 0.8, 0.84))
	close.add_theme_color_override("font_hover_color", Color(1.0, 0.78, 0.42))
	close.pressed.connect(func() -> void: p.visible = false)
	vb.add_child(close)
	return p

static func _line(col: VBoxContainer, text: String, size: int, c: Color, track := 1) -> Label:
	var l := Hud.label(text, size, c, Hud.caption(track))
	Build.props(l, {autowrap_mode = TextServer.AUTOWRAP_WORD_SMART, size_flags_horizontal = Control.SIZE_EXPAND_FILL})
	col.add_child(l)
	return l

static func _head(col: VBoxContainer, text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 10.0)
	col.add_child(gap)
	col.add_child(Hud.label(text, 14, GOLD, Hud.caption(5)))
	col.add_child(Hud.rule(360.0, Color(GOLD, 0.25)))

# A row of a breakdown: its name, a bar for its share of the most, the number
# and its share of the whole.
static func _bar(col: VBoxContainer, name: String, v: float, most: float, whole: float, c: Color, count := false) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var n := Hud.label(name, 14, INK, Hud.caption(1))
	n.custom_minimum_size = Vector2(150.0, 0.0)
	n.clip_text = true
	row.add_child(n)
	var track := ColorRect.new()
	Build.props(track, {color = Color(1.0, 1.0, 1.0, 0.06), custom_minimum_size = Vector2(130.0, 9.0), size_flags_vertical = Control.SIZE_SHRINK_CENTER, mouse_filter = Control.MOUSE_FILTER_IGNORE})
	var fill := ColorRect.new()
	Build.props(fill, {color = c, size = Vector2(130.0 * clampf(v / maxf(most, 0.001), 0.0, 1.0), 9.0), mouse_filter = Control.MOUSE_FILTER_IGNORE})
	track.add_child(fill)
	row.add_child(track)
	var val := Hud.label(num(v) if not count else str(int(v)), 14, INK, Hud.caption(1))
	val.custom_minimum_size = Vector2(56.0, 0.0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)
	row.add_child(Hud.label("%d%%" % int(round(100.0 * v / maxf(whole, 0.001))), 13, DIM, Hud.caption(1)))
	col.add_child(row)

static func _breakdown(col: VBoxContainer, title: String, d: Dictionary, c: Color, names: Dictionary, count := false) -> void:
	var whole := _sum(d)
	_head(col, "%s    %s" % [title, num(whole)])
	if d.is_empty():
		_line(col, "none", 14, DIM)
		return
	var keys := d.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return float(d[a]) > float(d[b]))
	var most := float(d[keys[0]])
	for k: Variant in keys:
		_bar(col, str(names.get(k, str(k).to_upper())), float(d[k]), most, whole, c, count)

static func _show(r: Dictionary, col: VBoxContainer) -> void:
	for c in col.get_children():
		c.queue_free()
	var oc := str(r.get("outcome", ""))
	var hc := TAKEN_COL.lightened(0.15) if oc == "died" else (HEAL_COL if oc == "won" else INK)
	col.add_child(Hud.label(headline(r), 24, hc, Hud.display(4)))
	var where := str(r.get("map", ""))
	var sub := [when(str(r.get("date", ""))), clock(float(r.get("time", 0.0)))]
	if where != "":
		sub.insert(1, where)
	_line(col, "  ·  ".join(sub), 14, DIM, 3)
	if oc == "died" and str(r.get("by", "")) != "":
		_line(col, "KILLED BY  " + str(r["by"]), 15, TAKEN_COL.lightened(0.25), 3)
	_line(col, "%sVERSION %s%s" % ["ACT II   ·   " if int(r.get("act", 1)) == 2 else "", str(r.get("version", "")), "   ·   DEBUG DEPLOY" if bool(r.get("debug", false)) else ""], 12, DIM, 3)
	var dealt_all := _sum(r.get("dealt", {}))
	var taken_all := _sum(r.get("taken", {}))
	var kills := _sum(r.get("kills", {}))
	_head(col, "THE RUN")
	_line(col, "KILLS %s    HEADSHOTS %s" % [num(kills), num(float(r.get("headshots", 0)))], 14, INK)
	_line(col, "DAMAGE DEALT %s    DAMAGE TAKEN %s" % [num(dealt_all), num(taken_all)], 14, INK)
	_line(col, "MEDKITS GAINED %d    USED %d    HEALED %s HP" % [int(r.get("kits_found", 0)), int(r.get("kits_used", 0)), num(float(r.get("healed", 0.0)))], 14, HEAL_COL)
	_breakdown(col, "DAMAGE DEALT, BY WEAPON", r.get("dealt", {}), DEALT_COL, YOURS)
	_breakdown(col, "DAMAGE TAKEN, BY SOURCE", r.get("taken", {}), TAKEN_COL, {})
	_breakdown(col, "KILLS, BY ENEMY", r.get("kills", {}), KILL_COL, {}, true)
	_breakdown(col, "KILLS, BY WEAPON", r.get("kills_by", {}), KILL_COL, YOURS.merged({"other": "OTHER"}), true)
	var waves: Array = r.get("waves", [])
	if not waves.is_empty():
		_head(col, "WAVE BY WAVE")
		var grid := GridContainer.new()
		grid.columns = 7
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 2)
		col.add_child(grid)
		for h: String in ["WAVE", "MAP", "TIME", "DEALT", "TAKEN", "KILLS", "KITS"]:
			grid.add_child(Hud.label(h, 12, DIM, Hud.caption(3)))
		for w: Dictionary in waves:
			var c := INK if bool(w.get("cleared", false)) else TAKEN_COL.lightened(0.25)   # (the wave the run ended on)
			for cell: String in ["%02d" % int(w.get("wave", 0)), str(w.get("map", "")), clock(float(w.get("time", 0.0))),
					num(float(w.get("dealt", 0.0))), num(float(w.get("taken", 0.0))), str(int(w.get("kills", 0))), str(int(w.get("kits", 0)))]:
				grid.add_child(Hud.label(cell, 13, c, Hud.caption(1)))
	var guns: Array = r.get("guns", [])
	var perks: Array = r.get("perks", [])
	if not guns.is_empty() or not perks.is_empty():
		_head(col, "LOADOUT AT THE END")
		if not guns.is_empty():
			_line(col, ",  ".join(guns), 14, INK)
		if not perks.is_empty():
			_line(col, ",  ".join(perks), 14, DIM)
