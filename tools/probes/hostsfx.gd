extends SceneTree
# THE HOST's voice, synthesized (headless): builds each of its sounds (NAMES,
# default the hum, the death and the footfall), prints each one's length and
# peak, and writes them as WAVs to tools/probes/out/<name>.wav to be listened to.
const OUT := "res://tools/probes/out/"
func _init() -> void:
	var Sfx: Script = load("res://scripts/sfx.gd")
	var names := (OS.get_environment("NAMES") if OS.get_environment("NAMES") != "" else "host_hum,host_death,host_step").split(",")
	for n: String in names:
		var t0 := Time.get_ticks_msec()
		var s: AudioStreamWAV = Sfx._stream(n)
		var ms := Time.get_ticks_msec() - t0
		var data := s.data
		var peak := 0
		for i in range(0, data.size(), 2):
			var v := data.decode_s16(i)
			peak = maxi(peak, absi(v))
		print("HOSTSFX %-12s %.2f s  peak %.2f  built in %d ms" % [n, s.get_length(), float(peak) / 32767.0, ms])
		s.save_to_wav(OUT + n + ".wav")
	quit()
