extends RefCounted
# Close mix for Daybreak. Keep the direct sound in the centre. The sides
# carry the early reflections, with the low end common to both channels.
# These are baked once on the existing audio worker, including the foley.
const Build = preload("res://scripts/build.gd")

# Thump pitch, shell resonance, brightness, bloom, first return in ms,
# direct gain and peak ceiling. Short, dry clicks leave space between the
# SMG's notes. The two big, slower voices have a longer, darker return.
const VOICES := {
	"pistol_shot": [123., 1480., 0.86, 0.21, 21., 0.78, 0.89],
	"smg_shot": [153., 2230., 0.92, 0.12, 14., 0.76, 0.82],
	"ar_shot": [98., 965., 0.79, 0.26, 28., 0.77, 0.89],
	"sg_shot": [71., 496., 0.43, 0.48, 46., 0.58, 0.84],
	"gl_shot": [91., 352., 0.29, 0.36, 35., 0.49, 0.61],
	"lmg_shot": [83., 692., 0.64, 0.27, 23., 0.67, 0.86],
	"at_shot": [60., 817., 0.54, 0.60, 65., 0.52, 0.76],
}

# Pitch of the little knock heard through the glove. Leave the existing
# spatial versions alone where other actors use the same sounds.
const FOLEY := {
	"draw": 268., "mag_out": 470., "mag_in": 328., "slide_release": 789.,
	"smg_mag_out": 640., "smg_mag_in": 512., "smg_charge": 893., "smg_bolt": 675.,
	"ar_mag_out": 409., "ar_mag_in": 279., "ar_bolt": 531.,
	"sg_open": 318., "sg_eject": 923., "sg_shell": 577., "sg_close": 196.,
	"gl_index": 569., "gl_open": 299., "gl_eject": 611., "gl_load": 385., "gl_close": 231.,
	"lmg_cover_open": 265., "lmg_cover_close": 199., "lmg_box_off": 255., "lmg_box_on": 189.,
	"lmg_belt": 768., "lmg_charge": 384.,
	"at_bolt_open": 227., "at_load": 453., "at_bolt_close": 183., "at_bolt_lock": 321.,
}

static func _limit(x: float, ceiling: float) -> float:
	var knee := 0.69*ceiling
	if absf(x)<knee: return x
	return signf(x)*(knee+(ceiling-knee)*tanh((absf(x)-knee)/(ceiling-knee)))

static func _result(rate: int, pcm: PackedByteArray, stereo: bool) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	Build.props(s, {mix_rate = rate, format = AudioStreamWAV.FORMAT_16_BITS, stereo = stereo, data = pcm})
	return s

static func report(key: String, dry: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var v: Array = VOICES[key]
	var low: float = v[0]
	var ring: float = v[1]
	var air: float = v[2]
	var space: float = v[3]
	var ms: float = v[4]
	var gain: float = v[5]
	var ceiling: float = v[6]
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	var size := dry.size()
	var room := PackedFloat32Array()
	room.resize(size)
	var pcm := PackedByteArray()
	pcm.resize(size*4)
	var a := int(ms*0.001*rate)
	var b := int(ms*0.00137*rate)
	var c := int(ms*0.00231*rate)
	var d := int(ms*0.00318*rate)
	var body := 0.0
	var band := 0.0
	var slow := 0.0
	var ring_noise := 0.0
	var air_noise := 0.0
	var dc := 0.0
	var phase := 0.0
	# A ragged attack, then a delayed cluster of high partials. The
	# quickest voice gets one short chirr. The broader ones get a second
	# scatter, whose pitch drops into the return from the room.
	var accents := PackedFloat32Array()
	accents.resize(size)
	_strike(accents,rate,rng,0.001,ring*0.61,0.32+air*0.17,0.014+space*0.023)
	_strike(accents,rate,rng,ms*0.0022,ring*1.28,0.16+0.10*air,0.019+space*0.031)
	match key:
		"pistol_shot":
			_strike(accents,rate,rng,0.079,3130.,0.25,0.029)
			_strike(accents,rate,rng,0.089,2100.,0.14,0.046)
		"smg_shot":
			_strike(accents,rate,rng,0.015,2530.,0.32,0.009)
		"ar_shot":
			_strike(accents,rate,rng,0.037,393.,0.30,0.036)
			_strike(accents,rate,rng,0.108,880.,0.19,0.042)
		"sg_shot":
			_strike(accents,rate,rng,0.066,243.,0.30,0.072)
			_strike(accents,rate,rng,0.178,672.,0.17,0.061)
		"gl_shot":
			_strike(accents,rate,rng,0.113,266.,0.29,0.058)
		"lmg_shot":
			for j in 3: _strike(accents,rate,rng,0.031+j*0.013,1429.-302.*j,0.25-j*0.05,0.014)
		"at_shot":
			_strike(accents,rate,rng,0.107,184.,0.37,0.089)
			_strike(accents,rate,rng,0.259,361.,0.16,0.081)
	for i in size:
		var t := float(i)/rate
		var white := rng.randf_range(-1.,1.)
		air_noise += 0.56*(white-air_noise)
		ring_noise += 0.19*(white-ring_noise)
		var grit := air_noise-ring_noise
		# Punch through a small speaker with a second harmonic. Shorten
		# the sustained, nearly square peaks in the original heavy voices.
		body += 0.053*(dry[i]-body)
		band += 0.38*(dry[i]-band)
		slow += 0.004*(body-slow)
		phase += TAU*low*(1.0+0.68*exp(-t*73.0))/rate
		var weight := (sin(phase)+0.37*sin(phase*2.01))*exp(-t*(17.+air*21.))
		var snap := (grit+air*(white-air_noise))*exp(-t*(81.+154.*air))
		var tone := ring*t*TAU
		var ping := (sin(tone)+0.63*sin(tone*1.682)+0.4*sin(tone*2.391))*exp(-t*54.)
		var direct := gain*(dry[i]*0.84-slow*0.72+0.62*(band-body)+0.38*weight+0.65*snap+0.135*ping)
		direct += accents[i]
		# A second, duller impulse breaks up the tail. Its delay and
		# overtones belong to the voice, independent of playback pitch.
		var u := t-ms*0.00078
		if u>=0. and u<0.123:
			direct += (0.28*grit+0.095*sin(ring*TAU*u*0.71))*exp(-u*(62.+air*45.))
		dc += 0.002*(direct-dc)
		direct -= dc
		room[i] = (0.67*body+0.33*band-slow)*gain
		var left := room[i-a] if i>=a else 0.
		var right := room[i-b] if i>=b else 0.
		if i>=c: left -= 0.61*room[i-c]
		if i>=d: right -= 0.53*room[i-d]
		var wash := (0.09+space)*(1.04*ring_noise+0.26*grit)*exp(-t*(4.5+air*8.))*minf(1.,t*68.)
		var fade := minf(1.,float(size-1-i)/(0.024*rate))
		var common := direct+wash
		pcm.encode_s16(i*4,int(32767.*fade*_limit(common+space*left,ceiling)))
		pcm.encode_s16(i*4+2,int(32767.*fade*_limit(common+space*right,ceiling)))
	return _result(rate,pcm,true)

static func _strike(buf: PackedFloat32Array, rate: int, rng: RandomNumberGenerator, at: float, hz: float, level: float, decay: float) -> void:
	var start := int(at*rate)
	var fuzz := 0.0
	var tone := 0.0
	var base := TAU*hz/rate
	for i in mini(buf.size()-start,int(decay*4.0*rate)):
		var t := i/(decay*rate)
		var noise := rng.randf_range(-1.,1.)
		fuzz += 0.32*(noise-fuzz)
		tone += base*(1.0+0.12*fuzz+0.31*exp(-t*3.7))
		var voice := (0.52*sin(tone)+0.32*sin(tone*1.72)+0.13*sin(tone*2.68))
		buf[start+i] += level*exp(-t)*(voice*(0.49+0.7*fuzz)+0.9*fuzz+0.41*noise*exp(-t*3.5))

static func close(key: String, src: AudioStreamWAV) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	var hz: float = FOLEY[key]
	var rate := src.mix_rate
	var pcm := src.data.duplicate()
	var n := pcm.size()/2
	var roll := 0.0
	var cloth := 0.0
	var last := 0.0
	var start := 0.158 if key=="draw" else 0.012+0.000025*hz
	for i in n:
		var t := float(i)/rate
		var x := float(pcm.decode_s16(2*i))/32767.
		var white := rng.randf_range(-1.,1.)
		roll += 0.078*(x-roll)
		cloth += 0.24*(white-cloth)
		last += 0.037*(cloth-last)
		var swish := (cloth-last)*sin(minf(1.,t/(0.078+start))*PI)
		var mix := 0.81*x+0.23*roll+swish*(0.39 if key=="draw" else 0.19)
		var u := t-start
		if u>=0.0:
			var p := TAU*hz*u
			mix += (0.218*sin(p)+0.123*sin(p*2.7)+0.084*white)*exp(-u*57.)
		var fade := minf(1.,float(n-1-i)/(0.007*rate))
		pcm.encode_s16(2*i,int(32767.*fade*_limit(mix,0.91)))
	return _result(rate,pcm,false)
