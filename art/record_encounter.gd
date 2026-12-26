extends SceneTree

# Demonstration only. The encounter, camera struggle and sound are the main scene.
func _initialize():
	run.call_deferred()

func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var wing = scene.get_node("WingB")
	var player = scene.get_node("Player")
	var monster = wing.caretakers[0]
	# Use the same open sight line as the reference shots.
	monster.position = Vector3(-0.3, 0, 5.5)
	var mark = monster.global_position
	monster.show()
	monster.fill.show()
	player.global_position = mark + Vector3(0.13,0.01,6.45)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for lamp in wing.lamps:
		lamp.remaining = 20
	for tick in 345:
		await physics_frame
		if tick < 125:
			player.position.z = mark.z + 6.45 - 1.36 * smoothstep(62.0,125.0,tick)
		if tick % 30 == 0:
			print(tick," visible ",monster.visible," grip ",monster.grip)
	quit()
