extends SceneTree
# How loud each sound is (headless; NAMES=a,b,... or the default list: the
# struck-thing sounds made 2026-11-16/17 and some older ones to set them by).
# For each: its length, its peak, and the RMS of its loudest 100 ms (what the
# ear goes by for a short sound), in dB below full scale.
const DEFAULT := "pickup_ammo,pickup_med,kill,heal,sniper_bolt,c4_plant,c4_clacker,marker,pickup,aegis,nade_tick,drone_lock,heartbeat,launch,smg_mag_out,smg_mag_in,smg_charge,smg_bolt,at_shot,at_bolt_open,at_load,at_bolt_close,at_bolt_lock,ar_mag_out,ar_mag_in,ar_bolt,mag_out,mag_in,slide_release,sg_shell,sg_close,gl_load,gl_close,lmg_box_on,lmg_charge,reload,ar_shot,sg_shot,hit,impact,swing,draw,dry_fire,pc_step0,explosion"

func _db(x: float) -> float:
	return 20.0 * log(maxf(x, 0.00001)) / log(10.0)

func _init() -> void:
	var Sfx: Script = load("res://scripts/sfx.gd")
	var names := (OS.get_environment("NAMES") if OS.get_environment("NAMES") != "" else DEFAULT).split(",")
	if OS.get_environment("NAMES") == "ALL":
		names = PackedStringArray(Sfx.get("WARM") if Sfx.get("WARM") != null else Sfx.WARM)
	for n: String in names:
		var s: AudioStreamWAV = Sfx._stream(n, OS.get_environment("HELD") == "1")
		if s == null:
			print("SFXLEVEL %-14s (none)" % n)
			continue
		var data := s.data
		# The two channels share a clock. Keep the peak of either and
		# average the power per frame for the same 100 ms window as mono.
		var channels := 2 if s.stereo else 1
		var count := data.size() / (2 * channels)
		var peak := 0.0
		var sq := PackedFloat32Array()
		sq.resize(count)
		for i in count:
			for j in channels:
				var v := float(data.decode_s16((i * channels + j) * 2)) / 32767.0
				peak = maxf(peak, absf(v))
				sq[i] += v * v / channels
		var win := int(s.mix_rate * 0.1)
		var best := 0.0
		var acc := 0.0
		for i in count:
			acc += sq[i]
			if i >= win:
				acc -= sq[i - win]
			best = maxf(best, acc)
		var rms := sqrt(best / float(mini(win, count)))
		print("SFXLEVEL %-14s %.2f s  peak %5.1f dB  loud %5.1f dB" % [n, s.get_length(), _db(peak), _db(rms)])
	quit()
