extends SceneTree

# Run with godot --headless --script res://check_controls.gd
var lab
var player
var peaks := {}


func _initialize():
	run.call_deferred()


func _process(_delta):
	for cue in peaks:
		var bus := AudioServer.get_bus_index(cue)
		peaks[cue] = maxf(peaks[cue], maxf(AudioServer.get_bus_peak_volume_left_db(bus,0),
			AudioServer.get_bus_peak_volume_right_db(bus,0)))
	return false


func approach(x: float, z: float, spot: Vector3, expected: String):
	player.global_position = lab.to_global(Vector3(x,0.02,z))
	player.camera.look_at(lab.to_global(spot))
	await physics_frame
	await physics_frame
	var item = lab.aim()
	print(expected," -> ",item.prompt if item else "none")
	assert(item and item.prompt == expected)
	return item


func press():
	lab.update_controls(true,true)
	await physics_frame
	await physics_frame
	lab.update_controls(true,false)
	await physics_frame


func keypress(code:int):
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await process_frame


func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var wing = scene.get_node("WingB")
	wing.set_physics_process(false)
	player = wing.player
	player.set_physics_process(false)
	lab = wing.get_node("Floor13/LabControls")
	for source in lab.get_children():
		if source is AudioStreamPlayer3D:
			var cue = source.get_meta("cue")
			if not peaks.has(cue):
				AudioServer.add_bus()
				AudioServer.set_bus_name(AudioServer.bus_count-1,cue)
				peaks[cue] = -200.0
			source.bus = cue
	lab.set_physics_process(false)
	await physics_frame
	var puzzle = lab.evidence
	await approach(-4.46,-25.5,Vector3(-4.46,1.3,-26.85),"Code invoeren")
	await press()
	assert(not puzzle.typing and not puzzle.opened)
	assert(player.test_move(player.global_transform,Vector3.FORWARD*3))
	var left = await approach(-4.2,-20.7,Vector3(-4.16,1.4,-22),"Band 01 afspelen")
	await press()
	await create_timer(0.35).timeout
	assert(left.prompt == "Band stoppen" and left.spin.is_running())
	await press()
	assert(left.prompt == "Band 01 afspelen")
	var other = await approach(2.6,-22.3,Vector3(2.64,1.4,-24),"Band 02 afspelen")
	await press()
	await create_timer(0.4).timeout
	assert(other.prompt == "Band stoppen")
	await approach(2.35,-22.3,Vector3(2.33,0.8,-23.4),"Dossier 03 lezen")
	await press()
	await create_timer(0.45).timeout
	assert(lab.page.visible)
	player.camera.rotation.x = 0.0
	lab.update_controls(true,false)
	assert(lab.page.visible)
	await press()
	assert(not lab.page.visible)
	for x in [-3.0,2.85,4.05]:
		var rack = await approach(x,-25.5,Vector3(x,1.5,-26),"Meters testen")
		await press()
		assert(rack.busy)
		await create_timer(0.25).timeout
	await create_timer(2.6).timeout
	assert(other.prompt == "Band 02 afspelen")
	var pane = await approach(0,-25.5,Vector3(0,1.55,-27),"Op het glas tikken")
	var chair = lab.get_node("../Chair")
	lab.update_controls(false,true)
	assert(not pane.busy and not lab.prompt.visible)
	await press()
	assert(pane.busy)
	await create_timer(3.1).timeout
	assert(absf(chair.rotation.y) > 0.1)
	await create_timer(1.0).timeout
	assert(not pane.busy and is_equal_approx(absf(chair.rotation.y),PI))
	assert(puzzle.found == [1,0,3,2])
	await approach(-4.46,-25.5,Vector3(-4.46,1.3,-26.85),"Code invoeren")
	await press()
	assert(puzzle.typing)
	for c in "1234": puzzle.digit(c)
	assert(not puzzle.opened and puzzle.entry.is_empty())
	assert(player.test_move(player.global_transform,Vector3.FORWARD*3))
	await keypress(KEY_KP_9)
	assert(puzzle.entry=="9")
	await keypress(KEY_BACKSPACE)
	assert(puzzle.entry.is_empty())
	await keypress(KEY_2)
	await press()
	assert(not puzzle.typing)
	await press()
	assert(puzzle.entry.is_empty())
	for code in [KEY_2,KEY_KP_7,KEY_3,KEY_6]: await keypress(code)
	assert(puzzle.opened and puzzle.motor.playing)
	await create_timer(2.1).timeout
	assert(not player.test_move(player.global_transform,Vector3.FORWARD*3))
	await approach(0,-28,Vector3(0,1.15,-29.63),"Stoel draaien")
	await press()
	await create_timer(1.9).timeout
	assert(chair.basis.is_equal_approx(Basis.IDENTITY))
	player.global_position = lab.to_global(Vector3(0,0,-18))
	await physics_frame
	assert(not lab.aim())
	print("Audio peaks (dB) ",peaks)
	for value in peaks.values():
		assert(value > -70)
	peaks.clear()
	print("Lab controls passed")
	scene.queue_free()
	await create_timer(0.2).timeout
	quit()
