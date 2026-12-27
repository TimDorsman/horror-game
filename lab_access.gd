extends Node

const Foley = preload("res://encounter_audio.gd")
const ROOMS := [5, 8, 3, 6, 2]
const GOLD := Color("ffbd51")
const GREEN := Color("74f8b8")
var keys: Array[Node3D] = []
var indicators: Array[StandardMaterial3D] = []
var gate := AnimatableBody3D.new()
var beacon: OmniLight3D
var pickup: AudioStreamPlayer3D
var motor: AudioStreamPlayer3D
var notice := Label.new()
var remaining := ROOMS.size()
var show_time := 0.0
@onready var player = get_parent().player


func _ready() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	hud.add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	notice.offset_bottom = -68
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.add_theme_font_size_override("font_size", 19)
	notice.add_theme_color_override("font_color", Color("ffe4b2"))
	notice.add_theme_constant_override("outline_size", 6)
	pickup = Foley.source(get_parent().player, "key")
	pickup.position.y = 1.35


func room_id(index: int) -> String:
	return "%02d%02d" % [index + 9, ROOMS[index]]


func mount_key(wing, side: int, door: float, hinge: float, flip: int) -> void:
	# Face the opening, just inside the flat. Mark the same door from both
	# directions along the hall with a projecting brass number plate.
	var plate := Vector3(side * 1.43, 1.97, door + flip * 0.72)
	wing.box(plate, Vector3(0.57, 0.29, 0.06), wing.DARK)
	for face in [-1, 1]:
		wing.sign_text(room_id(wing.level), plate + Vector3(0, 0, face * 0.035),
				0.16, PI if face < 0 else 0.0, GOLD)
	var key := Node3D.new()
	key.name = "Key" + room_id(wing.level)
	key.position = Vector3(side * 2.5, 1.42, hinge + flip * 0.22)
	key.rotation.y = -side * PI / 3 if flip > 0 else -side * 2 * PI / 3
	wing.box(key.position + Vector3(0,0.06,-flip*0.075), Vector3(0.026,0.026,0.22), wing.IRON)
	wing.body.add_child(key)
	keys.append(key)
	var bow := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.055
	ring.outer_radius = 0.082
	bow.mesh = ring
	bow.rotation.x = PI / 2
	key.add_child(bow)
	wing.prop(key, Vector3(0,-0.17,0), Vector3(0.03,0.22,0.03), GOLD)
	for y in [-0.20, -0.26]:
		wing.prop(key, Vector3(0.035,y,0), Vector3(0.07,0.035,0.03), GOLD)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = GOLD
	brass.emission_enabled = true
	brass.emission = GOLD
	for part: MeshInstance3D in key.get_children():
		part.material_override = brass
	var glow := OmniLight3D.new()
	glow.position.z = 0.23
	glow.omni_range = 1.3
	glow.light_color = GOLD
	glow.light_energy = 0.35
	key.add_child(glow)


func build_gate(wing) -> void:
	gate.name = "Home"
	gate.position = Vector3(0, 1.19, -14.77)
	wing.body.add_child(gate)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.64, 2.38, 0.2)
	collider.shape = shape
	gate.add_child(collider)
	wing.prop(gate, Vector3.ZERO, shape.size, wing.IRON)
	wing.prop(gate, Vector3(0,0,0.11), Vector3(1.43,2.18,0.05), wing.RED)
	for y in [-0.86, -0.65, 0.8]:
		wing.prop(gate, Vector3(0,y,0.15), Vector3(1.56,0.08,0.04), wing.DARK)
	var title := Label3D.new()
	title.text = "HOME"
	title.position = Vector3(0,0.42,0.15)
	title.font_size = 80
	title.pixel_size = 0.003
	title.outline_size = 0
	gate.add_child(title)
	wing.box(Vector3(0,2.45,-14.77), Vector3(3.5,0.12,0.25), wing.IRON)
	wing.sign_text("13", Vector3(0,2.77,-14.89), 0.34)
	for i in ROOMS.size():
		var led := MeshInstance3D.new()
		led.mesh = BoxMesh.new()
		led.scale = Vector3(0.12,0.055,0.03)
		led.position = Vector3((i - 2)*0.22,0,0.15)
		var material := StandardMaterial3D.new()
		material.emission_enabled = true
		material.emission = wing.ALARM
		led.material_override = material
		gate.add_child(led)
		indicators.append(material)
	beacon = wing.lamp(Vector3(0,1.8,-13.7),wing.ALARM,5,4)
	motor = Foley.source(gate, "steel")
	motor.position.z = 0.3


func _physics_process(delta: float) -> void:
	show_time -= delta
	if remaining > 0 and not player.held:
		var here: Vector3 = get_parent().to_local(player.global_position)
		var floor_id := clampi(roundi(here.y / get_parent().STOREY), 0, 4)
		var key := keys[floor_id]
		if key.visible:
			var offset := here - key.position
			if (absf(here.y - floor_id * get_parent().STOREY) < 1.1 and absf(here.x) > 1.8
					and Vector2(offset.x, offset.z).length() < 0.95
					and has_sightline(key)):
				collect(floor_id)
			elif (absf(here.x) < 1.8 and here.z > 12) or (
					floor_id == 0 and absf(here.z) < 1.5 and here.x > 3 and here.x < 10):
				message("KEY   •   " + room_id(floor_id) + "     /     HOME   ↑   13", 2)
		if remaining and floor_id == 4 and here.z < -11 and here.z > -15 and absf(here.x) < 1.75:
			var missing := PackedStringArray()
			for i in keys.size():
				if keys[i].visible:
					missing.append(room_id(i))
			message("LOCKED     /     " + "   ·   ".join(missing), 2)
	notice.visible = show_time > 0


func has_sightline(key: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(player.camera.global_position, key.global_position)
	ray.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func message(words: String, seconds: float) -> void:
	notice.text = words
	show_time = seconds


func collect(index: int) -> void:
	keys[index].hide()
	indicators[index].emission = GREEN
	remaining -= 1
	pickup.play()
	message("KEY   %s     /     %d OF %d" % [room_id(index), ROOMS.size()-remaining, ROOMS.size()], 3)
	if remaining == 0:
		message("HOME   •   FLOOR 13   /   OPEN", 5)
		beacon.light_color = GREEN
		motor.play()
		var slide := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		slide.tween_property(gate, "position:x", 1.68, 1.8).set_trans(Tween.TRANS_SINE)
