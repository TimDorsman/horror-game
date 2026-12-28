extends SceneTree

# Run the real Wing B physics loop, with an isolated capture bus for each voice.
var captures: Array[AudioEffectCapture] = []


func _initialize():
	run.call_deferred()


func monitor(source) -> void:
	var bus := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "Ward%d" % bus)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 10.0
	AudioServer.add_bus_effect(bus, capture)
	source.bus = AudioServer.get_bus_name(bus)
	captures.append(capture)


func peak(capture: AudioEffectCapture) -> float:
	var result := 0.0
	for sample in capture.get_buffer(capture.get_frames_available()):
		result = maxf(result, maxf(absf(sample.x), absf(sample.y)))
	return result


func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var wing = scene.get_node("WingB")
	var player = scene.get_node("Player")
	var illness = player.illness
	for source in [illness.echo, illness.voice, illness.lungs]:
		monitor(source)
	wing.storm = 100
	for keeper in wing.caretakers:
		keeper.cooldown = 100
	player.global_position = wing.to_global(Vector3(0,0.04,4))
	await create_timer(1.6).timeout
	check_sound(0,"door")
	player.global_position = wing.to_global(Vector3(0,3.34,13))
	await create_timer(3.9).timeout
	check_sound(1,"dry")
	check_sound(2,"recovery")
	player.global_position = wing.to_global(Vector3(0,6.64,13))
	await create_timer(0.2).timeout
	assert(illness.stage == 2 and not illness.sprint(6,true))
	player.global_position = wing.to_global(Vector3(0,9.94,13))
	await create_timer(0.2).timeout
	var keeper = wing.caretakers[2]
	keeper.position = Vector3(0,0,6)
	keeper.show()
	var hold := InputEventKey.new()
	hold.physical_keycode = KEY_C
	hold.pressed = true
	Input.parse_input_event(hold)
	illness.due = 0.1
	await create_timer(0.35).timeout
	assert(illness.warning and illness.fit < 0 and keeper.alert == 0)
	illness.due = -2.95
	await create_timer(0.15).timeout
	assert(keeper.alert > 0 and illness.voice.volume_db > 0)
	assert(wing.caretakers[1].alert == 0)
	keeper.hide()
	var release = hold.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	print("Suppression and alert passed")
	await create_timer(1.7).timeout
	assert(illness.hand.visible)
	check_sound(1,"wet")
	player.global_position = wing.to_global(Vector3(0,3.34,13))
	await create_timer(0.15).timeout
	assert(illness.stage == 3)
	player.global_position = wing.to_global(Vector3(-3.45,13.24,-13))
	await create_timer(0.15).timeout
	assert(illness.at_file)
	press(KEY_E)
	await create_timer(0.2).timeout
	assert(paused and illness.sheet.visible)
	press(KEY_E)
	await create_timer(7.6).timeout
	check_sound(0,"echo")
	check_sound(1,"line")
	assert(illness.black.visible and illness.hint.visible)
	assert(illness.finished)
	press(KEY_R)
	await create_timer(0.6).timeout
	assert(not paused and not is_instance_valid(scene))
	assert(current_scene.get_node("Player").illness.stage == 0)
	print("Ending and restart passed")
	current_scene.queue_free()
	await process_frame
	quit()

func check_sound(index, cue):
	var level = peak(captures[index])
	print(cue," peak ",level)
	assert(level > 0.001)

func press(key):
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	var release = event.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
