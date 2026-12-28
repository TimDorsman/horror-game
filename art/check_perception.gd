extends SceneTree

# godot --headless --script res://art/check_perception.gd
const STEP := 1.0 / 60.0
const Keeper = preload("res://caretaker.gd")
var player
var keeper: Keeper
var storey: Node3D
var captures := {}


func _initialize():
	run.call_deferred()


func monitor(source: AudioStreamPlayer3D, label: String) -> void:
	var bus := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, label)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 9.0
	AudioServer.add_bus_effect(bus, capture)
	source.bus = label
	captures[label] = capture


func check_sound(label: String) -> void:
	var capture: AudioEffectCapture = captures[label]
	var peak := 0.0
	for sample in capture.get_buffer(capture.get_frames_available()):
		peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
	print(label, " peak ", peak)
	assert(peak > 0.001)


func tick(count := 1):
	for i in count:
		keeper.encounter(STEP, player, true, false)


func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var wing = scene.get_node("WingB")
	wing.set_process(false)
	wing.set_physics_process(false)
	player = scene.get_node("Player")
	player.set_physics_process(false)
	player.illness.set_physics_process(false)
	keeper = wing.caretakers[0]
	storey = keeper.get_parent()
	monitor(keeper.notice, "Notice")
	monitor(keeper.step, "Approach")
	monitor(keeper.sniff, "Sniff")
	seed(143)
	player.global_position = storey.to_global(Vector3(0,0.01,14.2))
	player.velocity = Vector3.FORWARD * player.walk_speed
	await physics_frame
	for i in 120:
		tick()
		if keeper.visible:
			break
	assert(keeper.visible and keeper.corner.is_finite())
	var spot := keeper.global_position
	var corner := keeper.corner
	var start := corner + Vector3.BACK * 5.2
	assert(keeper.cover.concealed(start + Vector3.UP * 1.6, spot))
	keeper.hear(start + Vector3.UP * wing.STOREY, 15)
	keeper.hear(start, 8)
	assert(keeper.state == Keeper.State.AMBUSH)
	# Exercise the real path from movement to audio contact to hearing.
	for speed in [player.walk_speed, player.sprint_speed]:
		await physics_frame
		player.global_position = start + Vector3.UP * 0.01
		player.velocity = Vector3(0,-1,-speed)
		player.move_and_slide()
		player.step_distance = 0
		player.update_steps(STEP)
		assert(player.is_on_floor())
		if speed == player.walk_speed:
			assert(keeper.state == Keeper.State.AMBUSH)
	assert(keeper.state == Keeper.State.LISTEN and keeper.notice.playing)
	var heard := keeper.clue
	assert(heard.distance_to(start) < 0.1)
	for i in 42:
		await physics_frame
		tick()
		if i % 12 == 0:
			keeper.hear(heard, 10)
		assert(keeper.global_position == spot)
	assert(keeper.state == Keeper.State.INVESTIGATE)
	check_sound("Notice")
	# The player slips away. No more footfalls arrive. The sound stays put.
	player.global_position = corner + Vector3.FORWARD * 12 + Vector3.UP * 0.01
	player.velocity = Vector3.ZERO
	var passed_corner := false
	for i in 370:
		if i < 50:
			await physics_frame
		tick()
		if keeper.global_position.distance_to(corner) < 0.1:
			passed_corner = true
		if keeper.state == Keeper.State.SEARCH:
			break
		assert(keeper.clue == heard and not keeper.hunting)
	assert(passed_corner and keeper.global_position.distance_to(heard) < 0.4)
	assert(keeper.state == Keeper.State.SEARCH and keeper.sniff.playing)
	assert(not keeper.clue.is_finite())
	player.global_position = heard + Vector3.FORWARD * 6 + Vector3.UP * 0.01
	await create_timer(0.9).timeout
	check_sound("Approach")
	check_sound("Sniff")
	print("Muffled hearing, contact timing, repeated steps and doorway investigation passed")

	# Look around, then forget. A quiet player behind the body stays undetected.
	player.global_position = corner + Vector3.FORWARD * 12
	var yaw := keeper.figure.global_rotation.y
	tick(28)
	var first := angle_difference(yaw, keeper.figure.global_rotation.y)
	tick(70)
	var second := angle_difference(yaw, keeper.figure.global_rotation.y)
	assert(first * second < -0.5)
	tick(107)
	assert(keeper.state == Keeper.State.AMBUSH and keeper.alert == 0)
	assert(keeper.visible)
	player.global_position = keeper.global_position + Vector3.FORWARD * 3
	tick()
	assert(not keeper.hunting)
	player.jumping = true
	player.velocity = Vector3.DOWN
	player._physics_process(STEP)
	assert(not player.jumping and keeper.state == Keeper.State.LISTEN)
	tick(50)
	assert(keeper.hunting)
	print("Search sweep, forgetting, blind spot and landing alert passed")

	# Break line of sight during a charge. A hidden player cannot steer it.
	keeper.vanish(player, 0)
	keeper.position = Vector3(0,0,6)
	keeper.figure.rotation.y = PI
	keeper.show()
	player.global_position = storey.to_global(Vector3(0,0.01,2))
	tick()
	assert(keeper.hunting)
	var seen := keeper.clue
	player.global_position = spot
	tick(40)
	assert(keeper.state == Keeper.State.SEARCH and not player.held)
	assert(keeper.global_position.distance_to(seen) < 0.4)
	player.global_position = keeper.global_position + keeper.figure.global_basis.z * 2.5
	tick()
	assert(keeper.hunting and keeper.shriek.playing and not keeper.sniff.playing)
	keeper.encounter(STEP, player, false, false)
	assert(not keeper.visible and not keeper.clue.is_finite())
	assert(not keeper.notice.playing and not keeper.sniff.playing)
	print("Lost sight, reacquisition and floor reset passed")

	# A long sighting leads to a measured approach before the rush.
	keeper.position = Vector3(0,0,0.1)
	keeper.figure.rotation.y = 0
	keeper.show()
	player.global_position = storey.to_global(Vector3(0,0.01,8.1))
	tick(90)
	assert(keeper.state == Keeper.State.AMBUSH)
	tick(42)
	assert(keeper.state == Keeper.State.STALK and keeper.position.z > 1.0)
	assert(not keeper.shriek.playing and not keeper.fill.visible)
	tick(62)
	assert(keeper.hunting and keeper.fill.visible and keeper.shriek.playing)
	print("Watch, stalk and rush passed")

	# Investigate a new sound in a flat, starting outside its doorway.
	keeper.vanish(player, 0)
	keeper.position = Vector3(0,0,0.1)
	keeper.show()
	player.global_position = storey.to_global(Vector3(0,0.01,-13))
	assert(not keeper.cover.clear_path(keeper.global_position, spot))
	keeper.hear(spot, 15)
	var crossed := false
	for i in 420:
		var before := keeper.global_position
		tick()
		assert(before.distance_to(keeper.global_position) <= 1.86 * STEP)
		if absf(keeper.position.x) > 1.75:
			crossed = true
		if keeper.state == Keeper.State.SEARCH:
			break
	assert(crossed and keeper.global_position.distance_to(spot) < 0.4)
	assert(keeper.state == Keeper.State.SEARCH)
	keeper.hear(corner, 12)
	assert(keeper.state == Keeper.State.LISTEN and not keeper.sniff.playing)
	keeper.encounter(STEP, player, true, true)
	assert(not keeper.visible and not keeper.notice.playing and not keeper.clue.is_finite())
	print("Apartment entry, new sound during search and lightning interruption passed")
	scene.queue_free()
	await create_timer(0.5).timeout
	quit()
