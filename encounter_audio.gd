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
	var duration: float = {"step":0.29,"grab":2.46,"wet":0.54,"thunder":2.9,"hiss":0.65,
		"notice":0.56,"sniff":1.25,
		"key":0.54,"steel":2.35,"knock":1.8,
		"switch":0.14,"tap":0.4,"swivel":1.75,"relay":1.6,"paper":0.34,
		"tape_breath":4.8,"tape_knocks":4.2}[cue]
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
			"switch":
				sample = (mid+0.38*sin(2750*t))*exp(-43*t)
			"tap":
				sample = (mid+0.6*sin(1600*t))*exp(-38*t)+0.23*sin(5180*t)*exp(-17*t)
			"paper":
				sample = (noise-mid)*0.27*pow(sin(29*t+low),4)*sin(PI*t/duration)
			"swivel":
				phase += TAU*(330+60*sin(6*t)+8*sin(75*t)+40*low)/clip.mix_rate
				sample = (0.17*sin(phase)+0.07*sin(2.07*phase)+low)*sin(PI*t/duration)
				sample += (mid+0.45*sin(530*t))*exp(-33*absf(t-1.64))
			"relay":
				sample = (mid+0.36*sin(1410*t))*exp(-45*absf(t-0.54))
				sample += (mid*0.33+0.25*sin(628*t))*(1-smoothstep(0.52,0.65,t))
				sample += (noise+0.3*sin(3100*t))*exp(-50*t)
			"tape_breath", "tape_knocks":
				sample = 0.058*(noise-mid)+0.12*low
				if cue == "tape_breath":
					var breath := pow(maxf(0,sin(3.4*t-0.8)),1.6)
					sample += (mid-low)*0.67*breath + low*0.8*breath
				else:
					for strike in [0.79,1.08,1.83,3.54]:
						var hit: float = t-strike
						if hit >= 0:
							sample += (0.47*sin(668*hit)+mid)*exp(-13*hit)
			"key":
				var strike := t if t < 0.085 else t-0.085
				sample = (0.25*sin(10380*t)+0.19*sin(15820*t)+mid)*exp(-17*strike)
			"steel":
				var stop := maxf(0,t-1.8)
				var roll := sin(PI*minf(1,t/1.8))
				sample = (3*low+0.12*mid+0.09*sin(590*t+sin(25*t)))*roll
				sample += (mid+0.6*sin(405*t))*(exp(-22*t)+smoothstep(0,0.003,stop)*exp(-9*stop))
			"knock":
				var hit := t if t < 0.29 else (t-0.29 if t < 1.04 else t-1.04)
				sample = (1.3*mid+sin(735*hit))*exp(-20*hit)+0.27*sin(401*hit)*exp(-6*hit)
			"notice":
				# Canvas pulling taut, then a short dry click as the head cocks.
				var pull := sin(PI*t/duration)
				sample = (mid-low)*0.45*pull*pull
				for beat in [0.09,0.19]:
					var hit: float = t-beat
					if hit >= 0:
						sample += (mid+0.38*sin(1170*hit)+0.4*sin(620*hit))*exp(-58*hit)
			"sniff":
				# Two short nasal intakes while checking opposite sides of the hall.
				phase += TAU*(710+80*sin(9*t)+60*low)/clip.mix_rate
				for beat in [0.06,0.72]:
					var draw: float = t-beat
					var air := smoothstep(0,0.09,draw)*(1-smoothstep(0.1,0.44,draw))
					sample += ((mid-low)*(0.65+0.24*sin(phase))+0.55*low+0.024*sin(phase))*air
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
