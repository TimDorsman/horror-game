extends Node3D

const CARETAKER := preload("res://caretaker.tscn")

# Coordinates are relative to the centre of the new wing on the ninth floor.
const STOREY := 3.3
const PLASTER := Color("b7ab92")
const IRON := Color("393937")
const TIMBER := Color("633f30")
const DARK := Color("181718")
const RED := Color("82231b")
const ENAMEL := [Color("365c56"), Color("435965"), Color("796039"), Color("563845"), Color("461f20")]
const COLD := Color("8fcaff")
const WARM := Color("ffb16b")
const ALARM := Color("ff3920")

var body: StaticBody3D
var batches := {}
var cubes := {}
var level := 0
var access := preload("res://lab_access.gd").new()
var rng := RandomNumberGenerator.new()
const Flicker = preload("res://flicker.gd")
var lamps: Array[Flicker] = []
var strips: Array[StandardMaterial3D] = []
var figures: Array[Node3D] = []
var caretakers: Array[Node3D] = []
var doorways: Array[Vector3] = []
var floating: Array[Node3D] = []
var elapsed := 0.0
var grain := NoiseTexture2D.new()
var tv_mesh := QuadMesh.new()
var tv_noise := AudioStreamWAV.new()
var tv_speakers: Array[AudioStreamPlayer3D] = []
@onready var player: CharacterBody3D = $"../Player"

func _ready() -> void:
	add_child(flash)
	flash.light_color = Color("b6d6ff")
	flash.omni_range = 13
	flash.shadow_enabled = true
	flash.hide()
	thunder = preload("res://encounter_audio.gd").source(flash,"thunder")
	thunder.unit_size = 9
	rng.seed = 10913
	var noise := FastNoiseLite.new()
	noise.frequency = 0.055
	grain.noise = noise
	grain.seamless = true
	prepare_tv()
	add_child(access)
	for i in 5:
		level = i
		body = StaticBody3D.new()
		body.name = "Floor%d" % (9+i)
		add_child(body)
		body.position.y = i*STOREY
		doorways = []
		build_floor()
		stairs()
		haunting()
		if level == 4:
			access.build_gate(self)
			flush()
			var lab := preload("res://laboratory.gd").new()
			lab.build(self)
			flush(lab.dressing.hardware(Color.WHITE,0.17,0.52,true))
		else:
			flush()
	add_child(preload("res://illness.gd").new())

func solid(p: Vector3, size: Vector3, tilt := 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	collider.position = p
	collider.rotation.x = tilt

func box(p: Vector3, size: Vector3, tint: Color, block := false, glow := false, yaw := 0.0) -> void:
	# Godot culls an entire MultiMesh at once. Keep each apartment, corridor
	# section and stairwell separate, with long slabs and pipes in their own batch.
	var side := int(signf(p.x)) if absf(p.x) >= 1.8 else 0
	var section := floori((p.z + 15.0) / 6.0)
	if size.z > 6.0 or size.x > 8.0:
		side = 0
		section = -1
	var key := Vector4i(int(glow), int(tint == IRON), side, section)
	if not batches.has(key):
		batches[key] = []
	batches[key].append([Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),p),tint])
	if block:
		solid(p,size)

func cube_for(key: Vector2i) -> BoxMesh:
	if not cubes.has(key):
		var cube := BoxMesh.new()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://aged.gdshader")
		mat.set_shader_parameter("grain",grain)
		mat.set_shader_parameter("glow",float(key.x))
		mat.set_shader_parameter("metal",float(key.y))
		cube.material = mat
		cubes[key] = cube
	return cubes[key]

func flush(finish: Material = null) -> void:
	for key: Vector4i in batches:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = cube_for(Vector2i(key.x, key.y))
		batch.instance_count = batches[key].size()
		for j in batch.instance_count:
			var item: Array = batches[key][j]
			batch.set_instance_transform(j,item[0])
			batch.set_instance_color(j,item[1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		if finish and not key.x:
			node.material_override = finish
		body.add_child(node)
	batches.clear()

func sign_text(words: String, p: Vector3, height: float, yaw := 0.0, tint := PLASTER) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 80
	label.outline_size = 0
	label.pixel_size = height/80
	label.modulate = tint
	label.rotation.y = yaw
	label.position = p
	body.add_child(label)

func lamp(p: Vector3, tint: Color, power: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = tint
	light.light_energy = power * 0.18
	light.omni_range = reach
	light.omni_attenuation = 1.35
	light.distance_fade_enabled = true
	light.distance_fade_begin = 20
	light.distance_fade_length = 8
	body.add_child(light)
	return light

func occlude(p: Vector3, size: Vector3) -> void:
	var shape := BoxOccluder3D.new()
	shape.size = size
	var instance := OccluderInstance3D.new()
	instance.occluder = shape
	instance.position = p
	body.add_child(instance)

func wall(x: float,z: float,w: float,d: float) -> void:
	occlude(Vector3(x,1.55,z),Vector3(w,3.1,d))
	solid(Vector3(x,1.55,z),Vector3(w,3.1,d))
	for band in [[0.66,1.32,ENAMEL[level],0.0],[2.21,1.78,PLASTER,0.0],
			[1.32,0.045,IRON,0.015],[0.06,0.12,IRON,0.045],[3.04,0.12,IRON,0.05]]:
		box(Vector3(x,band[0],z),Vector3(w+band[3],band[1],d+band[3]),band[2])

func build_floor() -> void:
	occlude(Vector3(0,-0.1,0),Vector3(18,0.2,30))
	box(Vector3(0,-0.1,0),Vector3(18,0.2,30),Color("655c50"),true)
	if level == 4:
		box(Vector3(0,3.2,0),Vector3(18,0.2,30),IRON,true)
		for side in [-1, 1]:
			wall(side * 4.9, -15, 8.2, 0.18)
		box(Vector3(0, 2.75, -15), Vector3(1.6, 0.7, 0.18), IRON, true)
	else:
		wall(0,-15,18,0.18)
	wall(-5.4,15,7.2,0.18)
	wall(5.4,15,7.2,0.18)
	for i in range(-4,4):
		for j in range(-33,33):
			box(Vector3((i+0.5)*0.45,0,(j+0.5)*0.45),Vector3(0.446,0.014,0.446),
				Color("867e70").darkened(0.36 if i in [-4,3] else rng.randf_range(0,0.15)))
	for s in [-1,1]:
		for x in [1.35,1.56]:
			box(Vector3(s*x,2.77,0),Vector3(0.08,0.08,30),IRON)
		for j in 5:
			var z := float(j*6-12)
			box(Vector3(s*1.45,2.7,z),Vector3(0.7,0.07,0.06),IRON)
			if level == 0 and j == 2 and s == 1:
				bridge()
			else:
				flat(s,z,2*j+(1 if s == -1 else 2))
		for z in [-9,-3,3,9]:
			wall(s*5.4,z,7.2,0.14)
	for j in 6:
		var z := float(j*5-12)
		var tint := ALARM if (j+level)%4 == 3 or level == 4 else Color("c2ffdf")
		box(Vector3(0,3,z),Vector3(0.41,0.18,1.42),IRON)
		var strip := StandardMaterial3D.new()
		strip.albedo_color = DARK
		strip.emission_enabled = true
		strip.emission = tint
		strips.append(strip)
		for x in [-0.1,0.1]:
			var tube := MeshInstance3D.new()
			tube.mesh = BoxMesh.new()
			tube.position = Vector3(x,2.89,z)
			tube.scale = Vector3(0.052,0.05,1.31)
			tube.material_override = strip
			body.add_child(tube)
		var light := lamp(Vector3(0,2.59,z),tint,2.8 if j%2 else 1.25,5.3)
		lamps.append(Flicker.new(light, 0.65 + j * 0.92, 6.5 - level * 0.75))
		light.shadow_enabled = true
		light.distance_fade_shadow = 9
	for j in 37:
		box(Vector3(rng.randf_range(-1.6,1.6),0.012+j*0.0002,rng.randf_range(-14,14)),
			Vector3(0.17,0.002,0.23),PLASTER,false,false,rng.randf_range(-2,2))
	if level == 4:
		return
	sign_text(str(level+9),Vector3(0,2,-14.89),1.25,0,RED)
	sign_text("Э Т А Ж",Vector3(0,1.1,-14.88),0.16)

func bridge() -> void:
	# The imported ceiling already covers x >= 9 at y = 3.1.
	for s in [-1,1]:
		wall(1.8,s*2.3,0.18,1.4)
		wall(6.23,s*1.64,8.9,0.16)
	box(Vector3(9.8,-0.09,0),Vector3(1.6,0.18,3.3),IRON)
	box(Vector3(6,0,0),Vector3(12,0.01,2.75),Color("514f48"))
	for x in [3,7,10]:
		box(Vector3(x,2.95,0),Vector3(0.22,0.3,3.3),IRON)
		box(Vector3(x,2.78,0),Vector3(0.08,0.06,1.3),WARM,false,true)
		lamp(Vector3(x,2.47,0),WARM,2.6,4)
	box(Vector3(9.8,2.32,0),Vector3(0.12,0.46,2.5),ENAMEL[0])
	sign_text("B   /   09 – 13",Vector3(9.87,2.32,0),0.27,PI/2)
	sign_text("STAIRS   ←",Vector3(-1.696,2.5,0),0.21,PI/2,DARK)
	box(Vector3(15,2.47,1.84),Vector3(1.54,0.34,0.09),ENAMEL[0])
	sign_text("←   B    09 – 13",Vector3(15,2.47,1.90),0.18)


func stairs() -> void:
	for s in [-1,1]:
		wall(1.81*s,17.5,0.18,5)
	wall(0,20,3.8,0.18)
	# Cover the seam between wall panels at each storey.
	for s in [-1,1]:
		box(Vector3(1.81*s,3.2,17.5),Vector3(0.18,0.22,5),IRON)
	box(Vector3(0,3.2,20),Vector3(3.8,0.22,0.18),IRON)
	sign_text(str(level+9),Vector3(0,2.4,19.88),0.72,PI,RED)
	if level == 0:
		box(Vector3(0.9,-0.1,16.5),Vector3(1.8,0.2,3),IRON,true)
		box(Vector3(0.9,0.75,16.5),Vector3(1.8,1.5,3),IRON,true)
		sign_text("↑   10 – 13",Vector3(0.9,1.1,14.98),0.23,PI,PLASTER)
	if level == 4:
		box(Vector3(0,3.2,17.5),Vector3(3.8,0.2,5),IRON,true)
		wall(-0.9,15.1,1.8,0.18)
		sign_text("13",Vector3(-0.9,1.9,14.99),0.76,PI,RED)
		return
	box(Vector3(0,1.55,19),Vector3(3.6,0.2,2),IRON,true)
	lamp(Vector3(0,3.55,19.35),COLD if level < 3 else ALARM,4,5)
	for s in [-1,1]:
		# Two ten-tread flights with smooth capsule collision.
		var y := 0.825 if s < 0 else 2.475
		var tilt: float = atan(0.55)*s
		solid(Vector3(s*0.9,y-0.032,16.5),Vector3(1.8,0.2,3.424),tilt)
		for j in 10:
			var z: float = 16.5+s*(1.35-j*0.3)
			var h := y+(j-4)*0.165
			box(Vector3(s*0.9,h-0.135,z),Vector3(1.8,0.27,0.302),Color("837e72"))
			box(Vector3(s*0.9,h,z+s*0.13),Vector3(1.8,0.012,0.034),IRON)
			box(Vector3(s*0.06,h+0.43,z),Vector3(0.034,0.86,0.034),IRON)
			box(Vector3(s*0.06,h+0.87,z),Vector3(0.094,0.07,0.31),TIMBER)
	solid(Vector3(0,1.65,16.5),Vector3(0.15,3.3,3))

func flat(s: int,z: float,num: int) -> void:
	var kind := (num+level)%4
	var flip := 1 if kind < 2 else -1
	if num == 1:
		flip = -1
	var door := z-1.1*flip
	# Corridor turns for investigating sounds inside the flats.
	doorways.append(Vector3(0, 0, door))
	for k in [-1,1]:
		var edge: float = z+3*k
		var jamb: float = door+0.63*k
		wall(1.8*s,(jamb+edge)/2,0.18,absf(edge-jamb))
		box(Vector3(1.8*s,1.15,jamb),Vector3(0.31,2.3,0.11),TIMBER)
	box(Vector3(1.8*s,2.69,door),Vector3(0.22,0.82,1.3),PLASTER)
	box(Vector3(1.8*s,2.27,door),Vector3(0.33,0.12,1.39),TIMBER)
	box(Vector3(1.65*s,2.51,door),Vector3(0.08,0.26,0.72),DARK)
	sign_text("%02d%02d" % [9+level,num],Vector3(1.60*s,2.51,door),0.19,-s*PI/2)
	box(Vector3(s*1.35,0.022,door),Vector3(0.63,0.02,1.13),TIMBER)
	var hinge := door-0.56*flip
	box(Vector3(s*2.46,1.1,hinge),Vector3(1.12,2.2,0.09),TIMBER,true)
	for h in [0.56,1.63]:
		box(Vector3(s*2.46,h,hinge),Vector3(0.89,0.87,0.12),Color("442b26"))
	box(Vector3(s*2.88,1,hinge),Vector3(0.08,0.08,0.27),Color("bd944a"))
	if num == access.ROOMS[level]:
		access.mount_key(self, s, door, hinge, flip)
	if level == 0 and num == 7:
		box(Vector3(-1.8,1.1,door),Vector3(0.1,2.2,1.2),TIMBER,true)
	if num == 1:
		patient_room()
		return
	# Separate the sleeping alcove from the living area.
	wall(s*5.28,z+1.04*flip,0.14,3.87)
	wall(s*9,z,0.17,6)
	for i in 12:
		box(Vector3(s*5.42,0,z-2.75+i*0.5),Vector3(7,0.018,0.493),
			Color("805942").darkened(rng.randf_range(0,0.22)))
	box(Vector3(s*8.89,1.91,z),Vector3(0.05,1.88,2.6),COLD.darkened(0.55),false,true)
	for k in [-1,0,1]:
		box(Vector3(s*8.84,1.91,z+k*1.3),Vector3(0.11,2,0.08),IRON)
		box(Vector3(s*8.84,1.91+k*0.94,z),Vector3(0.12,0.08,2.72),IRON)
	box(Vector3(s*8.71,0.91,z),Vector3(0.46,0.08,2.94),PLASTER)
	lamp(Vector3(s*8,2,z),COLD,2.5,4)
	var fabric: Color = ENAMEL[(num+level)%5].lightened(0.13)
	var bed := Vector3(s*7,0,z+1.96*flip)
	box(bed+Vector3.UP*0.23,Vector3(2.28,0.44,1.53),TIMBER,true)
	box(bed+Vector3.UP*0.53,Vector3(2.24,0.2,1.49),PLASTER)
	box(bed+Vector3.UP*0.6,Vector3(1.5,0.15,1.51),fabric)
	box(bed+Vector3(0.86*s,0.69,0),Vector3(0.44,0.15,1),PLASTER)
	for i in 3:
		var cabinet := Vector3(s*(5.95+i*0.91),0.96,z-2.53*flip)
		box(cabinet,Vector3(0.89,1.92,0.69),TIMBER,true)
		box(cabinet+Vector3(0.31,0,0.37*flip),Vector3(0.035,0.29,0.06),IRON)
	var centre := Vector3(s*3.59,0,z+1.48*flip)
	box(centre+Vector3.UP*0.022,Vector3(2.7,0.018,2.55),RED)
	box(centre+Vector3.UP*0.033,Vector3(2.53,0.01,2.38),fabric)
	if kind%2 == 0:
		box(centre+Vector3.UP*0.75,Vector3(1.53,0.09,0.86),TIMBER)
		solid(centre+Vector3.UP*0.4,Vector3(1.53,0.8,0.86))
		for a in [-1,1]:
			for b in [-1,1]:
				box(centre+Vector3(0.65*a,0.38,0.33*b),Vector3(0.07,0.76,0.07),TIMBER)
			box(centre+Vector3(0.38*a,0.81,0),Vector3(0.31,0.024,0.31),PLASTER)
		chair(centre+Vector3(0,0,flip*0.84),flip,level>=2)
	else:
		box(centre+Vector3.UP*0.29,Vector3(2.2,0.56,0.94),fabric,true)
		box(centre+Vector3(0,0.68,flip*0.42),Vector3(2.2,0.71,0.22),fabric)
		for a in [-1,1]:
			box(centre+Vector3(a,0.56,0),Vector3(0.22,0.39,1),fabric)
		var tv := Vector3(s*4.3,0.62,z-2.53*flip)
		box(tv,Vector3(1.17,1.23,0.74),TIMBER,true)
		box(tv+Vector3(0,0.22,0.38*flip),Vector3(1.02,0.67,0.04),DARK)
		var screen := MeshInstance3D.new()
		screen.mesh = tv_mesh
		screen.position = tv + Vector3(0, 0.22, 0.402 * flip)
		screen.rotation.y = PI if flip < 0 else 0.0
		body.add_child(screen)
		var speaker := AudioStreamPlayer3D.new()
		speaker.stream = tv_noise
		speaker.volume_db = -19
		speaker.max_distance = 5.5
		screen.add_child(speaker)
		tv_speakers.append(speaker)
	var bulb := WARM if kind%2==0 else COLD
	if level >= 3 and num%3 != 0:
		bulb = ALARM
	box(Vector3(s*3.8,2.82,z),Vector3(0.03,0.56,0.03),IRON)
	box(Vector3(s*3.8,2.52,z),Vector3(0.39,0.17,0.39),bulb,false,true)
	lamp(Vector3(s*3.8,2.29,z),bulb,1.9,3.8)


func prepare_tv() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://tv_static.gdshader")
	tv_mesh.size = Vector2(0.96, 0.61)
	tv_mesh.material = material

	tv_noise.format = AudioStreamWAV.FORMAT_16_BITS
	tv_noise.mix_rate = 22050
	tv_noise.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tv_noise.loop_end = tv_noise.mix_rate * 3
	var samples := PackedByteArray()
	samples.resize(tv_noise.loop_end * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 4209
	for i in tv_noise.loop_end:
		samples.encode_s16(i * 2, noise.randi_range(-16000, 16000))
	tv_noise.data = samples

func prop(parent: Node3D,p: Vector3,size: Vector3,tint: Color,round_shape := false) -> void:
	var part := MeshInstance3D.new()
	part.mesh = SphereMesh.new() if round_shape else BoxMesh.new()
	part.position = p
	part.scale = size
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	part.material_override = material
	parent.add_child(part)

func chair(p: Vector3,side: int,levitate: bool) -> void:
	var seat := Node3D.new()
	body.add_child(seat)
	seat.position = p
	prop(seat,Vector3(0,0.46,0),Vector3(0.52,0.07,0.5),TIMBER)
	for a in [-1,1]:
		for b in [-1,1]:
			var h := 1.02 if b==side else 0.46
			prop(seat,Vector3(0.21*a,h/2,0.2*b),Vector3(0.05,h,0.05),TIMBER)
	prop(seat,Vector3(0,0.92,0.2*side),Vector3(0.5,0.17,0.05),TIMBER)
	if levitate:
		floating.append(seat)
	else:
		solid(p+Vector3.UP*0.36,Vector3(0.49,0.72,0.49))

func watcher(p: Vector3) -> void:
	var ghost := Node3D.new()
	body.add_child(ghost)
	ghost.position = p
	var void_color := Color("050305")
	prop(ghost,Vector3(0,1.24,0),Vector3(0.46,1.32,0.29),void_color,true)
	prop(ghost,Vector3(0.07,1.93,0),Vector3(0.29,0.45,0.33),void_color,true)
	for s in [-1,1]:
		prop(ghost,Vector3(0.24*s,1.13,0),Vector3(0.105,1.36,0.14),void_color,true)
		prop(ghost,Vector3(0.105*s,0.52,0),Vector3(0.16,1.1,0.18),void_color,true)
	var gown := MeshInstance3D.new()
	var cloth := CylinderMesh.new()
	cloth.top_radius = 0.195
	cloth.bottom_radius = 0.285
	cloth.height = 1.23
	var black := StandardMaterial3D.new()
	black.albedo_color = void_color
	cloth.material = black
	gown.mesh = cloth
	gown.position.y = 0.99
	ghost.add_child(gown)
	figures.append(ghost)

func haunting() -> void:
	if level == 0:
		# A wet track runs out of the wall and stops at the stairs.
		for i in 16:
			box(Vector3(0.14*(-1 if i%2 else 1),0.018,3+i*0.53),
				Vector3(0.115,0.012,0.28),IRON,false,false,0.11 if i%2 else -0.11)
		return
	var caretaker := CARETAKER.instantiate() as Node3D
	body.add_child(caretaker)
	caretaker.doorways = doorways
	caretakers.append(caretaker)
	player.footfall.connect(caretaker.hear)
	# The same end apartment changes on each return upstairs.
	if level >= 2:
		for j in 5:
			var offset := 0.19*j
			box(Vector3(-7.3+offset,1.78,-14.89),Vector3(0.029,0.51,0.025),RED,false,false)
		if level >= 3:
			watcher(Vector3(-7,0,-12))
		chair(Vector3(-0.74,0,11),1,true)
		if level < 4:
			for i in level*9:
				var x := rng.randf_range(-1.6,1.6)
				var h := rng.randf_range(0.3,2.1)
				box(Vector3(x,3.1-h/2,-14.895),Vector3(rng.randf_range(0.015,0.09),h,0.02),RED)
			sign_text("DON'T TURN AROUND",Vector3(0,0.72,-14.84),0.21)
	if level >= 3:
		for i in 7:
			watcher(Vector3(1.27*(-1 if i%2 else 1),0,9-i*3))
		for i in 16:
			var z := 13.3-i*0.46
			box(Vector3(-0.32 if i%2 else -0.06,3.085,z),Vector3(0.14,0.02,0.28),RED)
		sign_text("THEY FOLLOWED YOU",Vector3(1.69,1.91,12.0),0.14,-PI/2,RED)
	if level == 4:
		for j in 9:
			chair(Vector3(sin(j*2.7),0,8-j*2.35),1,true)
		for j in 5:
			watcher(Vector3((j-2)*0.63,0,-13.6))
		sign_text("←  1301",Vector3(-1.31,1.65,-14.87),0.14)

func _process(delta: float) -> void:
	elapsed += delta
	var here := to_local(player.global_position)
	var floor_id := clampi(roundi(here.y/STOREY),0,4)
	for speaker in tv_speakers:
		var offset := speaker.global_position - player.global_position
		var audible := absf(offset.y) < STOREY * 0.5 and offset.length() < speaker.max_distance
		if audible != speaker.playing:
			speaker.playing = audible
	for i in lamps.size():
		var n := floori(i/6.0)
		var blackout := n == 4 and here.z < -10 and floor_id == 4
		strips[i].emission_energy_multiplier = lamps[i].advance(delta, blackout, n == floor_id)
	for i in floating.size():
		var seat := floating[i]
		var phase := elapsed*0.83+i*3.61
		seat.position.y = 1.26+sin(phase)*0.39
		seat.rotation = Vector3(sin(phase)*0.54,phase*0.47,cos(phase)*0.6)
	for i in figures.size():
		var ghost := figures[i]
		var d := player.global_position.distance_to(ghost.global_position)
		ghost.visible = d > 3.3 and d < 24
		ghost.scale.y = 1.0+0.07*sin(elapsed*1.7+i)
		if floor_id==4 and -15 < here.z and here.z < -10 and absf(here.x)<1.8 and absf(ghost.position.x)<1.8 and ghost.get_parent().name == "Floor13":
			ghost.visible = true
			ghost.position.z = move_toward(ghost.position.z,here.z+2.6,delta*3.8)






var flash := OmniLight3D.new()
var thunder: AudioStreamPlayer3D
var storm := 14.0

func _physics_process(delta: float) -> void:
	var here := to_local(player.global_position)
	var floor_id := clampi(roundi(here.y/STOREY),0,4)
	if flash.visible or (floor_id > 0 and absf(here.x)<9 and absf(here.z)<16):
		storm -= delta
	if storm <= 0 and not flash.visible:
		flash.position = Vector3(0, floor_id*STOREY+2.45, clampf(here.z,-12,13))
		flash.show()
		thunder.play()
	if flash.visible:
		flash.light_energy = 12.0*exp(12*storm)
		if storm < -0.38 or floor_id == 0:
			flash.hide()
			storm = randf_range(18,31)
	for monster in caretakers:
		var same_floor := absf(player.global_position.y - monster.global_position.y) < STOREY * 0.5
		var struck := flash.visible and (not monster.visible or monster.global_position.distance_to(flash.global_position)<flash.omni_range)
		monster.encounter(delta, player, same_floor and here.z > -15, struck)


func patient_room() -> void:
	wall(-9,-12,0.17,6)
	box(Vector3(-5.4,0,-12),Vector3(7,0.02,5.8),Color("726657"))
	box(Vector3(-8.88,1.85,-12),Vector3(0.07,1.7,2.6),COLD.darkened(0.65),false,true)
	for j in range(-3,4):
		box(Vector3(-8.8,1.85,-12+j*0.42),Vector3(0.055,1.84,0.055),IRON)
	lamp(Vector3(-8,2,-12),COLD,3,5)
	var seat := Vector3(-4.9,0,-12)
	var table := preload("res://illness.gd").FILE
	lamp(table+Vector3.UP*2.15,WARM if level < 3 else COLD,5,4.4)
	if level < 3:
		chair(seat,-1,false)
		if level > 0:
			box(seat+Vector3.UP*0.51,Vector3(0.33,0.022,0.22),PLASTER,false,false,0.3)
		if level == 2:
			for i in 5:
				box(seat+Vector3(0.04*i-0.09,0.524,sin(i)*0.045),Vector3(0.055,0.004,0.04),RED,false,false,i)
	else:
		box(seat+Vector3.UP*0.43,Vector3(1.05,0.09,2.23),IRON,true)
		box(seat+Vector3.UP*0.58,Vector3(1,0.22,2.16),PLASTER,true)
		box(seat+Vector3(0,0.71,-0.77),Vector3(0.81,0.16,0.41),PLASTER)
		box(seat+Vector3(0,0.69,0.38),Vector3(1.02,0.12,1.44),ENAMEL[0])
		for end in [-1,1]:
			for side in [-1,1]:
				box(seat+Vector3(side*0.5,0.54,end*1.1),Vector3(0.045,1.08,0.045),IRON)
			for h in [0.87,1.06]:
				box(seat+Vector3(0,h,end*1.1),Vector3(1.03,0.04,0.04),IRON)
		sign_text("WARD   B    /    ISOLATION",Vector3(-4.9,1.95,-14.87),0.16)
	if level >= 2:
		box(table+Vector3.UP*0.42,Vector3(1,0.84,0.62),TIMBER,true)
		for j in 3:
			var bottle := table + Vector3(-0.4+0.12*j,0.84,-0.1+j*0.09)
			box(bottle+Vector3.UP*0.09,Vector3(0.09,0.18,0.09),Color("66381c"))
			box(bottle+Vector3.UP*0.19,Vector3(0.06,0.03,0.06),IRON)
			box(bottle+Vector3.UP*0.075,Vector3(0.092,0.06,0.092),PLASTER)
	if level >= 3:
		box(table+Vector3(0.16,0.858,0),Vector3(0.36,0.035,0.46),PLASTER)
		box(table+Vector3(0.16,0.88,-0.14),Vector3(0.3,0.008,0.045),RED)
	if level == 4:
		sign_text("013",table+Vector3(0,1.28,-0.91),0.24)
		sign_text("ISOLATION   /   013",Vector3(-1.66,1.65,-12.63),0.12,PI/2)
		for j in 13:
			box(Vector3(-5.38,0.08+0.124*j,-14.88),Vector3(6.96,0.12,0.02),ENAMEL[0],false,false)
