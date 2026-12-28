extends SceneTree

# Run the real Wing B physics loop, with an isolated capture bus for each arm.
var captures: Array[AudioEffectCapture] = []


func _initialize():
	run.call_deferred()


func monitor(source: AudioStreamPlayer3D) -> void:
	var bus := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "Tentacle%d" % bus)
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


func approach(player, monster):
	player.global_position = monster.get_parent().to_global(Vector3(0, 0.01, 14.7))
	player.velocity = Vector3.ZERO
	await create_timer(1.3).timeout
	assert(monster.visible and monster.breath.playing)
	assert(not player.held and not monster.hunting and not monster.tendrils.visible)
	assert(monster.cover.concealed(player.camera.global_position, monster.global_position))
	var spot = monster.global_position
	player.velocity = Vector3.FORWARD * player.walk_speed
	for tick in 220:
		player.position += player.velocity / 60.0
		await physics_frame
		if monster.hunting:
			break
		assert(monster.global_position == spot)
	player.velocity = Vector3.ZERO
	assert(monster.hunting and monster.shriek.playing and not monster.breath.playing)
	print("Ambush from ", spot, " at ", player.position)


func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var wing = scene.get_node("WingB")
	var player = scene.get_node("Player")
	var monster = wing.caretakers[0]
	var arms = monster.tendrils
	player.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for lamp in wing.lamps:
		lamp.remaining = 90
	wing.storm = 90
	for source in arms.slurps:
		monitor(source)
	monitor(monster.breath)
	monitor(monster.shriek)
	monitor(monster.step)
	var start_view = player.camera.transform
	await approach(player, monster)
	var started := 0
	var deadline := Time.get_ticks_msec() + 7000
	while monster.visible and Time.get_ticks_msec() < deadline:
		await physics_frame
		var active = arms.multimesh.visible_instance_count
		while started < active:
			var onset: float = 0.34 + arms.REACHES[started].w
			print("arm ", started, " grip ", monster.grip, " expected ", onset)
			assert(player.held and arms.slurps[started].playing)
			assert(absf(monster.grip - onset) < 0.018)
			started += 1
	assert(started == 6 and monster.cooldown > 7)
	assert(not player.held and not arms.visible and player.camera.transform == start_view)
	for i in captures.size():
		var level := peak(captures[i])
		var cue = "tentacle %d" % i if i < 6 else ["breath", "shriek", "step"][i - 6]
		print(cue, " captured peak ", level)
		assert(level > 0.001)
	print("Complete grab and release passed")
	# Seize a second time and interrupt mid-grab.
	monster.cooldown = 0
	await approach(player, monster)
	await create_timer(0.6).timeout
	await create_timer(0.82).timeout
	assert(player.held and arms.visible)
	wing.storm = 0
	await create_timer(0.12).timeout
	assert(not player.held and not monster.visible and not arms.visible)
	assert(arms.multimesh.visible_instance_count == 0 and player.camera.transform == start_view)
	for source in arms.slurps:
		assert(not source.playing)
	print("Lightning release and audio reset passed")
	player.position.y = 0
	await create_timer(0.6).timeout
	assert(not monster.visible and not monster.shriek.playing and not monster.breath.playing)
	print("Floor isolation passed")
	scene.queue_free()
	await create_timer(0.25).timeout
	quit()
