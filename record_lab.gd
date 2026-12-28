extends SceneTree
# Godot movie maker: --rendering-method gl_compatibility --resolution 1152x648
# --fixed-fps 20 --write-movie walkthrough.avi --script res://record_lab.gd
var lab
var player
var cam
var frame := 0
var shots := [
	[0,Vector3(0,1.63,-18.95),Vector3(-.2,1.65,-22.3),Vector3(0,1.36,-28),59],
	[4,Vector3(-3.76,1.68,-20.4),Vector3(-4.14,1.48,-20.98),Vector3(-4.16,1.34,-22.1),48],
	[10,Vector3(2.26,1.66,-21.76),Vector3(2.37,1.48,-22.42),Vector3(2.33,.79,-23.4),45],
	[19,Vector3(3.43,1.47,-24.99),Vector3(2.81,1.56,-25.28),Vector3(2.85,1.43,-26.12),56],
	[24,Vector3(-.57,1.61,-25),Vector3(.06,1.55,-25.6),Vector3(-.18,1.38,-27),52],
	[31,Vector3(-4.0,1.69,-24.9),Vector3(-4.46,1.45,-25.9),Vector3(-4.46,1.32,-26.9),53],
	[39,Vector3(-4.45,1.46,-25.9),Vector3(-4.45,1.55,-28.52),Vector3(-4.46,1.12,-31),53],
	[42,Vector3(-2.2,1.49,-28.56),Vector3(-.84,1.33,-28.29),Vector3(0,1.09,-29.6),53],
	[47]
]

func _initialize():
	setup.call_deferred()

func setup():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var wing = scene.get_node("WingB")
	wing.set_physics_process(false)
	player = wing.player
	player.set_physics_process(false)
	cam = player.camera
	lab = wing.get_node("Floor13/LabControls")
	lab.set_physics_process(false)
	var fill := OmniLight3D.new()
	fill.light_color = Color("dbeeff")
	fill.omni_range = 4
	fill.light_energy = 1.15
	cam.add_child(fill)
	for light in wing.get_node("Floor13").get_children():
		if light is OmniLight3D: light.shadow_enabled = false

func _process(_delta):
	if not lab: return false
	var t := frame/20.0
	if t>=47:
		print("Recorded ",lab.evidence.found," / open ",lab.evidence.opened)
		root.get_node("NinthFloor").free()
		quit()
		return false
	var i := 0
	while t>=shots[i+1][0]: i+=1
	var shot = shots[i]
	var k := smoothstep(0,1,(t-shot[0])/(shots[i+1][0]-shot[0]))
	var eye:Vector3 = shot[1].lerp(shot[2],k)
	player.global_position = lab.to_global(Vector3(eye.x,0,eye.z))
	cam.position.y = eye.y
	cam.fov = shot[4]
	cam.look_at(lab.to_global(shot[3]))
	var press := frame in [110,230,314,404,502,652,891]
	lab.update_controls(true,press)
	if press: print(t," ",lab.focused.prompt if lab.focused else "MISS")
	for j in 4:
		if frame==684+j*17:
			var key := InputEventKey.new()
			key.keycode = KEY_0 + [2,7,3,6][j]
			key.pressed = true
			Input.parse_input_event(key)
	frame += 1
	return false
