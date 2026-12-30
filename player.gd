extends CharacterBody3D

# Emit only on an audible contact, using actual movement after collisions and fatigue.
signal footfall(at: Vector3, hearing_range: float)

@export var walk_speed := 3.2
@export var sprint_speed := 5.4
@export var jump_speed := 4.2
@export var sensitivity := 0.002
@onready var camera: Camera3D = $Camera3D
var feet: Array[AudioStreamPlayer3D] = []
var next_foot := 0
var step_distance := 0.0
var step_random := RandomNumberGenerator.new()
var jumping := false
var jump_sound := AudioStreamPlayer3D.new()
var push_off: AudioStreamWAV
var landing: AudioStreamWAV


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for side in [-1, 1]:
		var foot := AudioStreamPlayer3D.new()
		foot.position = Vector3(0.14 * side, 0.06, 0)
		foot.unit_size = 1.6
		foot.stream = make_step(118.0 + 5.0 * side)
		add_child(foot)
		feet.append(foot)
	jump_sound.position.y = 0.06
	jump_sound.unit_size = 1.6
	add_child(jump_sound)
	push_off = make_step(145.0, 0.16, 1.6)
	landing = make_step(86.0, 0.75, 0.7)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif not held and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.screen_relative.x * sensitivity)
		camera.rotation.x = clampf(camera.rotation.x - event.screen_relative.y * sensitivity, -1.5, 1.5)


func _physics_process(delta: float) -> void:
	if held:
		return
	var direction := Vector3.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		direction.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		direction.z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		if is_on_floor() and Input.is_action_just_pressed("jump"):
			velocity.y = jump_speed
			jumping = true
			jump_sound.stream = push_off
			jump_sound.volume_db = -9.0
			jump_sound.play()
	var running := Input.is_key_pressed(KEY_SHIFT) and direction != Vector3.ZERO
	if illness:
		running = illness.sprint(delta, running)
	var speed := sprint_speed if running else walk_speed
	var target := basis * direction.normalized() * speed
	velocity.x = move_toward(velocity.x, target.x, 28.0 * delta)
	velocity.z = move_toward(velocity.z, target.z, 28.0 * delta)
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
	if jumping and is_on_floor():
		jumping = false
		jump_sound.stream = landing
		jump_sound.volume_db = -4.0
		jump_sound.play()
		footfall.emit(global_position, 12.0)
		step_distance = 1.0
		return
	update_steps(delta)


func update_steps(delta: float) -> void:
	var travel := get_position_delta()
	var distance := Vector2(travel.x, travel.z).length()
	if not is_on_floor() or distance < 0.15 * delta:
		step_distance = 0.0
		return
	var effort := smoothstep(walk_speed, sprint_speed, distance / delta)
	step_distance -= distance
	if step_distance <= 0.0:
		var foot := feet[next_foot]
		foot.volume_db = lerpf(-21, -17, effort) + step_random.randf_range(-1, 1)
		foot.pitch_scale = step_random.randf_range(0.94, 1.06) + 0.05 * effort
		foot.play()
		footfall.emit(global_position, lerpf(2.5, 10.0, effort))
		next_foot = 1 - next_foot
		step_distance += lerpf(1.38, 1.68, effort)


# A low heel impact followed by the sole slapping and scuffing the tile.
func make_step(tone: float, heel_gain := 0.50, scuff_gain := 1.0) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(2 * int(sound.mix_rate * 0.32))
	var low := 0.0
	var mid := 0.0
	for i in samples.size() / 2:
		var t := float(i) / sound.mix_rate
		var noise := step_random.randf_range(-1, 1)
		low = lerpf(low, noise, 0.065)
		mid = lerpf(mid, noise, 0.42)
		var heel := exp(-32 * t)
		var toe := maxf(0, t - 0.068)
		var sole := smoothstep(0, 0.006, toe) * exp(-24 * toe)
		var thud := sin(TAU * (tone * t + 0.8 * (1 - exp(-90 * t))))
		var impact := (heel_gain * thud + 1.7 * low) * heel + 1.2 * low * sole
		var scuff := scuff_gain * (mid - low) * (0.65 * exp(-115 * t) + 0.44 * sole)
		var fade := smoothstep(0, 0.002, t) * (1 - smoothstep(0.25, 0.32, t))
		samples.encode_s16(i * 2, int(tanh(impact + scuff) * fade * 26000))
	sound.data = samples
	return sound

var illness: Node
var held := false
var rest_view: Transform3D

func seize() -> void:
	held = true
	rest_view = camera.transform
	velocity = Vector3.ZERO

func struggle(face: Vector3, t: float) -> void:
	var weight := smoothstep(0, 0.26, t)
	var force := weight * (1.0 - smoothstep(1.95, 2.45, t))
	var jerk := Vector3(sin(29*t)+0.4*sin(51*t), sin(37*t), cos(23*t))
	var view := rest_view
	view.origin += jerk * 0.022 * force
	var aim := view.looking_at(to_local(face), Vector3.UP)
	view.basis = rest_view.basis.slerp(aim.basis, weight)
	view.basis *= Basis.from_euler(jerk * Vector3(0.038, 0.035, 0.093) * force)
	camera.transform = view

func release_grip() -> void:
	held = false
	camera.transform = rest_view

