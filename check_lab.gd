extends SceneTree

# godot --headless --script res://check_lab.gd
var wing
var player
var access


func _initialize() -> void:
	run.call_deferred()


func place(p: Vector3) -> void:
	player.global_position = wing.to_global(p + Vector3.UP * 0.02)


func gate_blocks() -> bool:
	place(Vector3(0, 4 * wing.STOREY, -13.6))
	return player.test_move(player.global_transform, Vector3.FORWARD * 3)


func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	wing = scene.get_node("WingB")
	player = wing.player
	access = wing.access
	wing.set_physics_process(false)
	player.set_physics_process(false)
	await physics_frame
	assert(gate_blocks())
	var count := 0
	for i in [3,0,1,2,4]:
		var key: Node3D = access.keys[i]
		var side := signf(key.position.x)
		# Approach through the centre of the marked doorway.
		var flip := signf(key.basis.z.z)
		var hall := Vector3(1.25 * side, wing.STOREY*i, key.position.z + 0.34*flip)
		place(hall)
		await physics_frame
		assert(access.remaining == 5-count)
		assert(not player.test_move(player.global_transform, Vector3.RIGHT*side*1.25))
		place(hall + Vector3.RIGHT * side * 0.95)
		await physics_frame
		await physics_frame
		count += 1
		assert(access.remaining == 5-count and not key.visible and access.pickup.playing)
		await physics_frame
		assert(access.remaining == 5-count)
		if count < 5:
			assert(gate_blocks())
	assert(access.motor.playing)
	await create_timer(2).timeout
	assert(not gate_blocks())
	assert(not player.test_move(player.global_transform, Vector3.FORWARD * 12))
	# Traverse the airlock and trigger the knock in the gallery.
	place(Vector3(0, 4 * wing.STOREY, -22.9))
	await physics_frame
	await physics_frame
	var knock = wing.get_node("Floor13/Knock")
	await create_timer(0.13).timeout
	assert(knock.playing)
	assert(player.test_move(player.global_transform, Vector3.FORWARD*5))
	place(Vector3(-4.45, 4 * wing.STOREY, -25))
	assert(player.test_move(player.global_transform, Vector3.FORWARD*5))
	var puzzle = wing.get_node("Floor13/LabControls").evidence
	for i in [3,0,1,1,2]: puzzle.collect(i)
	assert(puzzle.found.size()==4)
	puzzle.begin()
	for c in "2736": puzzle.digit(c)
	await create_timer(2).timeout
	assert(not player.test_move(player.global_transform, Vector3.FORWARD*5))
	place(Vector3(0, 4 * wing.STOREY, -25))
	assert(not player.test_move(player.global_transform, Vector3.BACK * 12))
	assert(not wing.get_node("Floor13/KnockTrigger").monitoring)
	# Check the actual capsule can move between the furniture and reach
	# both tape decks, the bank of meters and the chair.
	for path in [Vector4(0,-25.4,-4.43,-25.4), Vector4(-4.43,-25.4,-4.43,-28.6),
			Vector4(-4.43,-28.6,2.4,-28.6), Vector4(0,-25.5,4.1,-25.5),
			Vector4(0,-21.03,-4.36,-21.03), Vector4(0,-22.25,3.8,-22.25)]:
		place(Vector3(path.x,4 * wing.STOREY,path.y))
		var travel := Vector3(path.z-path.x,0,path.w-path.y)
		assert(not player.test_move(player.global_transform, travel), "Obstructed route %s" % path)
	print("Five unique keys, door collision, sound triggers, glass and furnished lab routes passed")
	scene.queue_free()
	await create_timer(0.2).timeout
	quit()
