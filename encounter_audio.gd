extends RefCounted

# Short spatial Foley cues. Share the generated PCM across all floors.
static var clips := {}

static func source(parent: Node3D, cue: String) -> AudioStreamPlayer3D:
	if not clips.has(cue):
		clips[cue] = synthesize(cue)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = clips[cue]
	sound.unit_size = 3.0
	sound.max_distance = 22
	sound.max_db = -6
	parent.add_child(sound)
	return sound

static func synthesize(cue: String) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var duration: float = {"step":0.29,"grab":2.46,"wet":0.54,"thunder":2.9,"hiss":0.65}[cue]
	var bytes := PackedByteArray()
	bytes.resize(2*int(duration*clip.mix_rate))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9231
	var low := 0.0
	var mid := 0.0
	var phase := 0.0
	for i in bytes.size()/2:
		var t := float(i)/clip.mix_rate
		var noise := rng.randf_range(-1,1)
		low += 0.025*(noise-low)
		mid += 0.23*(noise-mid)
		var sample := 0.0
		match cue:
			"step":
				sample = 0.65*sin(TAU*t*(90-105*t))*exp(-20*t)+mid*0.42*exp(-9*t)
			"grab":
				var shake := pow(absf(sin(29*t)),5)
				sample = (sin(380*t)+mid)*exp(-12*t)+(low*2.7+mid*0.3)*shake
			"wet":
				phase += TAU*(140+390*t+85*sin(62*t)+24*mid)/clip.mix_rate
				sample = (0.17*sin(phase)+0.32*mid)*pow(absf(cos(27*t)),4)*exp(-3*t)
			"thunder":
				sample = mid*exp(-14*t)+low*4.4*(0.78+0.22*sin(19*t))*exp(-1.25*t)
			"hiss":
				sample = (mid+0.25*sin(2400*t-1540*t*t))*exp(-5*t)
		var fade := smoothstep(0,0.005,t)*(1-smoothstep(duration*0.82,duration,t))
		bytes.encode_s16(2*i,int(tanh(sample)*fade*26000))
	clip.data = bytes
	return clip
