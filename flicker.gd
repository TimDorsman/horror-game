extends RefCounted

# A failing starter cuts out, arcs briefly, then settles back to a dim glow.
const OUTAGE := 0.32
const ARC := 0.15
static var starter_clip: AudioStreamWAV
var lamp: OmniLight3D
var starter := AudioStreamPlayer3D.new()
var power: float
var remaining: float
var interval: float
var strength := 1.0

func _init(light: OmniLight3D, delay: float, period: float) -> void:
	lamp = light
	power = lamp.light_energy
	remaining = delay
	interval = period
	if starter_clip == null:
		starter_clip = make_starter_clip()
	starter.stream = starter_clip
	starter.unit_size = 3.0
	starter.max_distance = 5.5
	starter.volume_db = -13
	lamp.add_child(starter)

func advance(delta: float, blackout := false, audible := true) -> float:
	remaining -= delta
	if remaining <= -OUTAGE - ARC:
		remaining = interval * randf_range(0.7, 1.3)
	var next := 1.0
	if blackout or remaining <= 0.0:
		next = 0.01
		if not blackout and remaining <= -OUTAGE:
			next = 3.4
			if audible and strength != next and lamp.global_position.distance_to(lamp.get_viewport().get_camera_3d().global_position) < starter.max_distance:
				starter.pitch_scale = randf_range(0.92, 1.08)
				starter.play()
	if strength != next:
		strength = next
		lamp.light_energy = power * strength
	return strength

static func make_starter_clip() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(2 * int(sound.mix_rate * ARC))
	var noise := RandomNumberGenerator.new()
	noise.seed = 731
	var filtered := 0.0
	var low := 0.0
	for i in samples.size() / 2:
		var t := float(i) / sound.mix_rate
		# Two light contact taps excite the metal housing.
		var tap := contact(t) + 0.32 * contact(t - 0.023)
		# A brief band of irregular arc noise dies away as the tube catches.
		filtered += 0.48 * (noise.randf_range(-1, 1) - filtered)
		low += 0.12 * (filtered - low)
		var arc: float = (filtered - low) * (0.25 + 0.75 * pow(cos(TAU * 50 * t), 4))
		var tail := smoothstep(0, 0.003, t) * exp(-27 * t) * (1.0 - smoothstep(0.08, ARC, t))
		samples.encode_s16(i * 2, int((tap + arc * tail * 0.65) * 14500))
	sound.data = samples
	return sound

static func contact(t: float) -> float:
	if t < 0:
		return 0.0
	var body := 0.31 * sin(TAU * 468 * t) * exp(-108 * t)
	var tick := 0.23 * sin(TAU * 1537 * t) * exp(-235 * t)
	return (body + tick) * smoothstep(0, 0.0007, t)
