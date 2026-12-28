extends RefCounted

# Floor 13 continues north through a service tunnel into the instrument
# gallery. The opening to the left of the glass leads behind the partition.
const TILE := Color("587873")
const BONE := Color("d7cdb1")
const RUST := Color("894a2f")
const STEEL := Color("393937")
const BLACK := Color("191c1b")
const ICE := Color("a6ffed")
const AMBER := Color("ffac53")
const BLOOD := Color("511d17")
var wing
var rng := RandomNumberGenerator.new()
var cylinders := {}
var dressing := preload("res://lab_dressing.gd").new()
var controls := preload("res://lab_controls.gd").new()


func build(builder) -> void:
	wing = builder
	controls.name = "LabControls"
	controls.player = wing.player
	wing.body.add_child(controls)
	rng.seed = 1957
	wing.box(Vector3(0,-0.1,-17), Vector3(3.2,0.2,4), STEEL, true)
	wing.box(Vector3(0,2.85,-17), Vector3(3.2,0.2,4), STEEL, true)
	for side in [-1,1]:
		wing.wall(side*1.5,-17,0.2,4)
		wing.wall(side*3.75,-19,4.5,0.2)
		wing.wall(side*6,-25.5,0.2,13)
		for z in [-15.3,-17,-18.7]:
			wing.box(Vector3(1.33*side,1.4,z), Vector3(0.16,2.8,0.16), STEEL)
			wing.box(Vector3(0.64*side,2.63,z), Vector3(1.28,0.22,0.16), STEEL)
		for x in [1.14,1.3]:
			cylinder(Vector3(side*x,2.38,-17),0.075,4,RUST,PI/2)
		for x in [4.5,4.78]:
			cylinder(Vector3(side*x,2.78,-25.5),0.105,13,RUST,PI/2)
			for joint in [-30.3,-26.74,-23.4,-20.3]:
				cylinder(Vector3(side*x,2.78,joint),0.129,0.08,STEEL,PI/2)
		for z in range(-31,-19,2):
			wing.box(Vector3(side*4.65,2.64,z),Vector3(0.92,0.06,0.12),STEEL)
			wing.box(Vector3(side*4.65,2.87,z),Vector3(0.055,0.45,0.06),STEEL)
	wing.wall(0,-32,12,0.2)
	wing.box(Vector3(0,3.2,-25.5),Vector3(12,0.2,13),STEEL,true)
	wing.box(Vector3(0,-0.1,-25.5),Vector3(12,0.2,13),BLACK,true)
	dressing.build(wing)
	# A faded line leads through the airlock.
	for i in 12:
		wing.box(Vector3(-0.88,0.012,-15.4-i*0.52),Vector3(0.09,0.005,0.4),RUST)
	wing.box(Vector3(0,2.48,-18.8), Vector3(2.5,0.49,0.14), BLACK)
	wing.sign_text("СССР   ★   НИИ–13     /     1957",Vector3(0,2.48,-18.72),0.129,0,BONE)
	wing.sign_text("ВЫХОД",Vector3(0,2.56,-15.11),0.14,PI)
	wing.box(Vector3(0,2.71,-16.8),Vector3(0.79,0.05,0.1),AMBER,false,true)
	wing.lamp(Vector3(0,2.38,-16.8),AMBER,3.7,3.5)
	observation()
	controls.lock = controls.evidence.mount(wing,controls)
	bench(Vector3(-3.4,0,-22.3))
	bench(Vector3(3.4,0,-24.3))
	rack(Vector3(4.05,0,-26.5))
	rack(Vector3(2.85,0,-26.5))
	rack(Vector3(-3.0,0,-26.5))
	wing.sign_text("СОВ. СЕКРЕТНО",Vector3(3.55,2.48,-26.88),0.22,0,Color("c44731"))
	wing.sign_text("←   БЛОК  03",Vector3(-3.95,2.6,-26.88),0.18)
	wing.sign_text("ЛАБОРАТОРИЯ   № 13",Vector3(0,2.78,-26.88),0.25)
	for p in [Vector3(-3.4,2.85,-22.3),Vector3(3.4,2.85,-24.3)]:
		wing.box(p,Vector3(1.95,0.16,0.42),STEEL)
		for z in [-0.12,0.12]:
			wing.box(p+Vector3(0,-0.1,z),Vector3(1.76,0.055,0.055),ICE,false,true)
		wing.lamp(p-Vector3.UP*0.35,ICE,5.6,5.5).shadow_enabled = true
	disarray()
	# A scattered file and the same wet footprints as downstairs. They stop
	# at the observation glass, on the wrong side of the sealed window.
	for i in 31:
		var p := Vector3(rng.randf_range(-2.6,1.25),0.013+i*0.0002,rng.randf_range(-25,-22))
		dressing.printed(p,rng.randf_range(-2,2),1)
	for i in 11:
		dressing.printed(Vector3(-0.14 if i%2 else 0.14,0.023,-21.5-i*0.5),0.11 if i%2 else -0.11,2)
	wing.lamp(Vector3(0,2.41,-25.94),ICE,2.4,4.1)
	var knock := preload("res://encounter_audio.gd").source(wing.body,"knock")
	knock.name = "Knock"
	knock.position = Vector3(0,1.5,-27.2)
	knock.max_distance = 9
	var trigger := Area3D.new()
	trigger.name = "KnockTrigger"
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(11.9,3,1)
	trigger.position = Vector3(0,1.5,-23)
	trigger.add_child(shape)
	wing.body.add_child(trigger)
	trigger.body_entered.connect(func(body):
		if body == builder.player:
			knock.play()
			trigger.set_deferred("monitoring",false))


func cylinder(p: Vector3, radius: float, height: float, tint: Color, tilt := 0.0) -> void:
	var part := MeshInstance3D.new()
	var key := [radius, height, tint]
	if not cylinders.has(key):
		cylinders[key] = make_cylinder(radius, height, tint)
	part.mesh = cylinders[key]
	part.position = p
	part.rotation.x = tilt
	wing.body.add_child(part)


func make_cylinder(radius: float, height: float, tint: Color) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 20
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.material = dressing.hardware(tint,0.56 if tint==STEEL else 0.21,0.37)
	return mesh


func bench(p: Vector3) -> void:
	wing.solid(p+Vector3.UP*0.49,Vector3(3.3,0.98,1.12))
	wing.box(p+Vector3.UP*0.92,Vector3(3.3,0.12,1.12),BONE)
	for side in [-1,1]:
		var base := p+Vector3(side*1.04,0,0)
		wing.box(base+Vector3.UP*0.43,Vector3(0.98,0.86,0.99),STEEL)
		for i in 3:
			wing.box(base+Vector3(0,0.19+i*0.26,0.51),Vector3(0.94,0.244,0.06),TILE)
			wing.box(base+Vector3(0,0.23+i*0.26,0.57),Vector3(0.26,0.035,0.07),BLACK)
	# Bakelite reel recorder.
	var deck := p+Vector3(-0.76,1.34,-0.1)
	dressing.place("recorder_body",deck)
	var reels: Array[Node3D] = []
	for side in [-1,1]:
		var reel := dressing.place("tape_reel",deck+Vector3(side*0.268,0.068,0.34))
		reels.append(reel)
		for mesh in reel.find_children("*","MeshInstance3D",true,false):
			mesh.add_to_group(&"rt_dynamic")
	var button := Node3D.new()
	button.position = deck+Vector3(-0.22,-0.23,0.35)
	wing.body.add_child(button)
	wing.prop(button,Vector3.ZERO,Vector3(0.07,0.08,0.08),RUST)
	for s in [-1,1]:
		for y in [-0.29,0.29]:
			cylinder(deck+Vector3(0.536*s,y,0.304),0.014,0.018,STEEL,PI/2)
		var knob := deck+Vector3(0.401*s,-0.224,0.321)
		cylinder(knob,0.057,0.054,BLACK,PI/2)
		cylinder(knob+Vector3.BACK*0.03,0.041,0.016,BONE,PI/2)
		wing.box(knob+Vector3(0,0.021,0.04),Vector3(0.005,0.03,0.005),BLACK)
	wing.sign_text("М А Г  –  5 6",deck+Vector3(0,-0.109,0.31),0.032,0,BONE)
	wing.box(deck+Vector3(0,-0.148,0.33),Vector3(0.64,0.009,0.013),RUST)
	controls.recorder(deck,reels,button,p.x < 0)
	if p.x<0:
		wing.box(deck+Vector3(0,.026,.338),Vector3(.096,.166,.009),BONE)
		wing.sign_text("7",deck+Vector3(0,.026,.346),.094,0,BLOOD)
		trace_mark(wing.body,deck+Vector3(-.2,-.214,.398),Vector2(.23,.18))
	for i in 4:
		var vial := p+Vector3(0.12+i*0.29,0.98,-0.37)
		var h := rng.randf_range(0.19,0.39)
		cylinder(vial+Vector3.UP*h/2,0.092,h,RUST if i%2 else BLACK)
		cylinder(vial+Vector3.UP*(h+0.05),0.05,0.1,STEEL)
		cylinder(vial+Vector3.UP*h*0.56,0.094,0.09,BONE)
		wing.sign_text("№ %02d" % (i+3),vial+Vector3(0,h*0.56,0.096),0.028,0,BLACK)


func rack(p: Vector3) -> void:
	var needles: Array[Node3D] = []
	wing.box(p+Vector3.UP*1.02,Vector3(1.17,2.04,0.74),STEEL,true)
	for i in 3:
		var panel := p+Vector3(0,0.4+0.64*i,0.38)
		wing.box(panel,Vector3(1.1,0.6,0.04),TILE)
		for side in [-1,1]:
			var dial := panel+Vector3(0.26*side,0.08,0.035)
			cylinder(dial,0.163,0.045,BLACK,PI/2)
			cylinder(dial+Vector3.BACK*0.025,0.136,0.01,BONE,PI/2)
			dressing.printed(dial+Vector3.BACK*0.031,0.0,0)
			wing.sign_text("мА" if i==1 else "кВ",dial+Vector3(0,-0.072,0.034),0.031,0,BLACK)
			cylinder(dial+Vector3(0,-0.035,0.042),0.017,0.017,STEEL,PI/2)
			var needle := Node3D.new()
			needle.position = dial+Vector3(0,-0.035,0.035)
			needle.rotation.z = rng.randf_range(-0.94,0.94)
			wing.body.add_child(needle)
			needles.append(needle)
			wing.prop(needle,Vector3(0,0.064,0),Vector3(0.006,0.13,0.005),BLACK)
			cylinder(dial+Vector3(0,-0.26,0.022),0.051,0.077,BLACK,PI/2)
		wing.box(panel+Vector3(0,-0.17,0.044),Vector3(0.065,0.04,0.04),AMBER,false,i==1)

		for side in [-1,1]:
			for y in [-0.245,0.245]:
				cylinder(panel+Vector3(0.505*side,y,0.02),0.016,0.018,STEEL,PI/2)
		for j in 6:
			wing.box(panel+Vector3(0,-0.026+j*0.041,0.023),Vector3(0.127,0.014,0.008),BLACK)
	wing.sign_text("ВУ–57",p+Vector3(0,1.975,0.417),0.044,0,BONE)
	controls.rack(p,needles)
	trace_mark(wing.body,p+Vector3(.295,1.52,.484),Vector2(.38,.28))
	wing.box(p+Vector3(0,1.33,.42),Vector3(.61,.084,.012),BONE)
	wing.sign_text("6   /   ДО ПРИЗНАНИЯ",p+Vector3(0,1.33,.429),.038,0,BLOOD)


func observation() -> void:
	wing.wall(-5.65,-27,0.7,0.2)
	wing.wall(-2.81,-27,1.62,0.2)
	wing.wall(4,-27,4,0.2)
	wing.box(Vector3(-4.46,2.72,-27),Vector3(1.7,0.76,0.2),TILE,true)
	wing.box(Vector3(0,0.43,-27),Vector3(4,0.86,0.2),TILE,true)
	wing.box(Vector3(0,2.8,-27),Vector3(4,0.6,0.2),TILE,true)
	wing.solid(Vector3(0,1.68,-27),Vector3(4,1.64,0.11))
	var pane := MeshInstance3D.new()
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://lab_glass.gdshader")
	glass.set_shader_parameter("film",preload("res://lab_assets/rust_coarse_01_Diffuse.jpg"))
	pane.mesh = QuadMesh.new()
	pane.scale = Vector3(4,1.64,1)
	pane.material_override = glass
	pane.position = Vector3(0,1.68,-27)
	wing.body.add_child(pane)
	for x in [-2,-1,1,2]:
		wing.box(Vector3(x,1.68,-27),Vector3(0.065,1.72,0.21),STEEL)
	for y in [0.86,2.5]:
		wing.box(Vector3(0,y,-27),Vector3(4.1,0.095,0.36),STEEL)
		for i in 12:
			cylinder(Vector3(-1.925+i*0.35,y,-26.814),0.015,0.019,STEEL,PI/2)
	# Examination chair under a suspended surgical lamp.
	var chair := Vector3(0,0,-29.63)
	wing.solid(chair+Vector3.UP*0.57,Vector3(1.1,1.14,1.04))
	cylinder(chair+Vector3.UP*0.08,0.54,0.16,STEEL)
	cylinder(chair+Vector3.UP*0.35,0.12,0.41,BONE)
	for h in [0.19,0.43,0.49]:
		cylinder(chair+Vector3.UP*h,0.149,0.034,STEEL)
	var swivel := Node3D.new()
	swivel.name = "Chair"
	swivel.position = chair
	wing.body.add_child(swivel)
	controls.observation(swivel,pane.position)
	dressing.upholster(swivel)
	for side in [-1,1]:
		trace_mark(swivel,Vector3(.432*side,1.091,.055),Vector2(.154,.235),-PI/2)
	var hood := chair+Vector3(0,2.54,0.57)
	cylinder(hood+Vector3.UP*0.3,0.046,0.6,STEEL)
	cylinder(hood,0.56,0.21,TILE)
	cylinder(hood+Vector3.UP*0.13,0.42,0.08,STEEL)
	cylinder(hood-Vector3.UP*0.085,0.57,0.035,STEEL)
	cylinder(hood-Vector3.UP*0.112,0.15,0.085,STEEL)
	var bulb := StandardMaterial3D.new()
	bulb.emission_enabled = true
	bulb.emission = Color("fff3db")
	bulb.emission_energy_multiplier = 3.2
	var lens := CylinderMesh.new()
	lens.height = 0.02
	lens.top_radius = 0.098
	lens.bottom_radius = 0.098
	lens.material = bulb
	for i in 7:
		var socket := hood+Vector3(0.34*cos(TAU*i/7),-0.11,0.34*sin(TAU*i/7))
		cylinder(socket,0.12,0.054,STEEL)
		var emitter := MeshInstance3D.new()
		emitter.mesh = lens
		emitter.position = socket-Vector3.UP*0.026
		wing.body.add_child(emitter)
	wing.lamp(hood-Vector3.UP*0.28,Color("fff1cb"),6.4,4.1).shadow_enabled = true
	wing.sign_text("03",Vector3(2.12,1.86,-31.88),1.22,0,RUST)
	wing.sign_text("17   •   XI   •   1957",Vector3(2.12,1.12,-31.88),0.16)
	wing.lamp(Vector3(-4.4,2.2,-29),wing.ALARM,3.8,4.7)
	wing.box(Vector3(-4.4,2.97,-29), Vector3(0.34,0.19,0.34),wing.ALARM,false,true)
	wing.lamp(Vector3(0,1.55,-31),ICE,3.8,4.0)
	# The other half of the tracks, leading from the chair to the window.
	for i in 4:
		dressing.printed(Vector3(0.18 if i%2 else -0.12,0.019,-28.8+i*0.47),PI+(0.12 if i%2 else -0.08),2)


func disarray() -> void:
	# A chair thrown on its side, a drawer pulled out, a spilled tray.
	var fallen := Node3D.new()
	wing.body.add_child(fallen)
	fallen.position = Vector3(-2.66,0.3,-23.78)
	fallen.rotation = Vector3(0,-0.47,PI/2)
	wing.prop(fallen,Vector3(0,0.52,0),Vector3(0.56,0.085,0.52),RUST)
	for s in [-1,1]:
		for t in [-1,1]:
			var h := 1.01 if t == 1 else 0.52
			wing.prop(fallen,Vector3(0.22*s,h/2,0.21*t),Vector3(0.053,h,0.053),BONE)
	wing.prop(fallen,Vector3(0,0.89,0.21),Vector3(0.56,0.18,0.07),RUST)
	wing.solid(Vector3(-3.06,0.27,-24),Vector3(0.98,0.54,0.57))
	wing.box(Vector3(2.36,0.62,-23.45),Vector3(0.94,0.08,0.65),STEEL)
	wing.box(Vector3(2.36,0.7,-23.14),Vector3(0.96,0.25,0.07),TILE,true)
	wing.box(Vector3(2.36,0.77,-23.07),Vector3(0.26,0.04,0.08),BLACK)
	for side in [-1,1]:
		wing.box(Vector3(2.36+0.45*side,0.71,-23.45),Vector3(0.04,0.18,0.6),STEEL)
	var folder := Node3D.new()
	folder.position = Vector3(2.33,0.79,-23.4)
	folder.rotation.y = -0.25
	wing.body.add_child(folder)
	wing.prop(folder,Vector3.ZERO,Vector3(0.29,0.06,0.35),RUST)
	wing.prop(folder,Vector3.UP*0.033,Vector3(0.26,0.012,0.32),BONE)
	for i in 5:
		wing.prop(folder,Vector3(0,0.04,-0.07+i*0.03),Vector3(0.19,0.002,0.009),STEEL)
	wing.prop(folder,Vector3(0.045,0.04,0.106),Vector3(0.105,0.002,0.047),BLOOD)
	trace_mark(folder,Vector3(-.037,.044,.02),Vector2(.19,.26),-PI/2)
	controls.dossier(folder)
	for i in 4:
		var pos := Vector3(1.37+i*0.24,0.09,-22.51+sin(i*2)*0.37)
		cylinder(pos,0.076,0.24,RUST,PI/2)
		cylinder(pos+Vector3.BACK*0.14,0.04,0.068,STEEL,PI/2)
	# Paired power conduits feeding the switchboxes.
	for z in [-21.42,-22.05]:
		for offset in [-0.06,0.06]:
			cylinder(Vector3(5.77,2.42,z+offset),0.023,1.05,STEEL)
			cylinder(Vector3(5.77,0.76,z+offset),0.023,1.52,STEEL)
		for h in [0.28,1.04,2.43,2.92]:
			wing.box(Vector3(5.8,h,z),Vector3(0.12,0.035,0.22),STEEL)
	# Frayed cables hang down from the broken conduit above the right desk.
	for i in 5:
		var cable := Curve3D.new()
		var x := 4.2 + i*0.095
		cable.add_point(Vector3(x,2.77,-21.6),Vector3.ZERO,Vector3(0,-1.3,0))
		cable.add_point(Vector3(x-0.8,2.77,-24.4),Vector3(0,-rng.randf_range(0.9,1.95),0))
		var path := Path3D.new()
		path.curve = cable
		wing.body.add_child(path)
		var cord := CSGPolygon3D.new()
		var profile := PackedVector2Array()
		for j in 8:
			profile.append(Vector2.from_angle(j*TAU/8)*0.017)
		cord.polygon = profile
		cord.mode = CSGPolygon3D.MODE_PATH
		cord.path_node = NodePath("..")
		cord.path_interval = 0.1
		var rubber := StandardMaterial3D.new()
		rubber.albedo_color = BLACK
		cord.material = rubber
		path.add_child(cord)

# Place the marks on the object itself so the file carries its stain.
func trace_mark(parent:Node3D,p:Vector3,size:Vector2,angle:=0.0):
	var mesh := MeshInstance3D.new()
	mesh.mesh = QuadMesh.new()
	mesh.mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = preload("res://lab_assets/trace.png")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = .62
	mesh.material_override = mat
	mesh.position = p
	mesh.rotation.x = angle
	parent.add_child(mesh)
