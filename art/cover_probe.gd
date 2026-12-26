extends SceneTree

# Run with godot --headless --script res://check.gd
const STEP := 1.0 / 60.0
var player


func _initialize():
	run.call_deferred()


func plan(monster):
	for tick in 120:
		monster.encounter(STEP, player, true, false)
		if monster.next_search > 0:
			return
	assert(false, "Cover search did not finish")


func check_halls(wing):
	for monster in wing.caretakers:
		var storey = monster.get_parent()
		for direction in [Vector3.FORWARD, Vector3.BACK]:
			for speed in [player.walk_speed, player.sprint_speed]:
				monster.vanish(player, 0)
				player.global_position = storey.to_global(-direction * 14.2 + Vector3.UP * 0.01)
				player.velocity = direction * speed
				plan(monster)
				var spot = monster.global_position
				print(storey.name, " ", direction, " speed ", speed," visible ",monster.visible, " pos ",monster.position, " best ",monster.cover.best)
				assert(monster.visible and not monster.hunting and not monster.fill.visible)
				assert(monster.cover.concealed(player.camera.global_position, spot))
				assert(monster.cover.fits(spot) and monster.cover.exposure(spot) <= monster.cover.HIDE_LIGHT)
				assert((spot - player.position).dot(direction) > 0)
				for tick in 250:
					player.position += player.velocity * STEP
					monster.encounter(STEP, player, true, false)
					if monster.hunting:
						break
					assert(monster.global_position == spot)
				assert(monster.hunting and monster.fill.visible and monster.shriek.playing)
				assert(monster.cover.clear_path(spot, player.position - Vector3.UP * 0.01))
				monster.encounter(STEP, player, false, false)
				assert(not monster.visible and not monster.shriek.playing)
	print("Both directions at walking and sprint speed passed on all four haunted floors")


func box(parent, centre: Vector3, size: Vector3) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = size
	collider.position = centre
	parent.add_child(collider)
	return collider


func check_expansion(scene):
	# A translated, rotated extension with no baked data or hiding markers.
	var room := StaticBody3D.new()
	scene.add_child(room)
	room.position = Vector3(80, 7, 10)
	room.rotation.y = 0.2
	box(room, Vector3.DOWN * 0.1, Vector3(40, 0.2, 40))
	var monster = load("res://caretaker.tscn").instantiate()
	room.add_child(monster)
	var lamp := OmniLight3D.new()
	lamp.position.y = 2.0
	lamp.omni_range = 25.0
	lamp.hide()
	room.add_child(lamp)
	player.global_transform = room.global_transform.translated(Vector3.UP * 0.01)
	player.velocity = Vector3.ZERO
	await physics_frame
	plan(monster)
	assert(not monster.visible and not monster.breath.playing)
	var wall := box(room, Vector3(-1.5, 1.5, 1), Vector3(0.2, 3.0, 12))
	await physics_frame
	monster.next_search = 0
	plan(monster)
	assert(monster.visible and monster.position.x < -1.6 and monster.position.z < 0)
	var first = monster.global_position
	# Retreat in the other direction while the original breath is audible.
	monster.breath.play()
	player.position += room.global_basis.z * 2.5
	player.velocity = room.global_basis.z * 3.2
	for tick in 60:
		monster.encounter(STEP, player, true, false)
	assert(monster.global_position == first and not monster.cover.searching)
	monster.breath.stop()
	monster.next_breath = 99
	plan(monster)
	assert(monster.position.z > 0 and monster.cover.concealed(player.camera.global_position, monster.global_position))
	# Take the cover away. An exposed monster must not switch spots in view.
	wall.disabled = true
	await physics_frame
	player.position += room.global_basis.z * 2.5
	var second = monster.global_position
	player.velocity = -room.global_basis.z * 3.2
	for tick in 60:
		monster.encounter(STEP, player, true, false)
	assert(monster.visible and monster.global_position == second and not monster.cover.searching)
	# Move the wall to the opposite side. Light prevents both waiting and spawning.
	lamp.light_energy = 500
	lamp.show()
	monster.encounter(STEP, player, true, false)
	assert(not monster.visible and monster.cooldown > 0)
	wall.position.x = 1.5
	wall.disabled = false
	player.position = room.global_position + Vector3.UP * 0.01
	await physics_frame
	monster.cooldown = 0
	plan(monster)
	assert(not monster.visible)
	lamp.hide()
	monster.next_search = 0
	plan(monster)
	assert(monster.visible and monster.position.x > 1.6 and monster.position.z < 0)
	monster.encounter(STEP, player, true, true)
	assert(not monster.visible)
	print("Open space, new and moved walls, backtracking, breath lock, visibility and light passed")


func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var wing = scene.get_node("WingB")
	wing.set_process(false)
	wing.set_physics_process(false)
	player = scene.get_node("Player")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await physics_frame
	seed(143)
	check_halls(wing)
	await check_expansion(scene)
	scene.queue_free()
	await create_timer(0.1).timeout
	quit()
