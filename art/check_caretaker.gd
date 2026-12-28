extends SceneTree

var monster
var player
var tracing := "--trace" in OS.get_cmdline_user_args()

func _initialize():
	run.call_deferred()

func shot(label: String):
	if DisplayServer.get_name() == "headless":
		return
	if tracing and label != "CaretakerPull":
		return
	if tracing:
		label = "CaretakerTrace"
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png("res://art/%s.png" % label)
	print(label, "  distance ", player.camera.global_position.distance_to(monster.mask.global_position), " grip ", monster.grip)

func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	if tracing:
		scene.toggle_tracing()
		if not scene.tracing:
			quit(1)
			return
	var wing = scene.get_node("WingB")
	player = scene.get_node("Player")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	wing.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for lamp in wing.lamps:
		lamp.remaining = 99
	monster = wing.caretakers[0]
	# Stage the model in the open for the reference shots. check_rush.gd
	# exercises the real approach from behind cover.
	monster.position = Vector3(-0.3, 0, 5.5)
	var mark = monster.global_position
	monster.show()
	monster.fill.show()
	player.position = mark + Vector3(0,0.01,5.6)
	await physics_frame
	monster.encounter(0.01,player,true,false)
	assert(monster.visible and not monster.hunting)
	assert(monster.mask.get_blend_shape_value(monster.jaw) > 0.6)
	await shot("CaretakerView")
	player.position.z = mark.z + 2.45
	monster.figure.rotation.y = 1.17
	await shot("CaretakerSide")
	monster.figure.rotation.y = 0.0
	await shot("CaretakerFront")
	player.position.z = mark.z + 5.0
	for i in 30:
		monster.encounter(1.0/60,player,true,false)
	assert(monster.hunting and not player.held)
	await shot("CaretakerRush")
	for i in 20:
		monster.encounter(1.0/60,player,true,false)
	assert(player.held and monster.mask.get_blend_shape_value(monster.jaw) < 0.01)
	await shot("CaretakerGrip")
	for i in 34:
		monster.encounter(1.0/60,player,true,false)
	await shot("CaretakerReach")
	for i in 32:
		monster.encounter(1.0/60,player,true,false)
	await shot("CaretakerAttack")
	for i in 36:
		monster.encounter(1.0/60,player,true,false)
	assert(monster.tendrils.multimesh.visible_instance_count == 6)
	await shot("CaretakerPull")
	if tracing:
		print(scene.tracing.stats)
		assert(scene.tracing.rt_supported and scene.tracing.stats.tlas_instances > 0)
		scene.toggle_tracing()
		assert(not scene.tracing.enabled and scene.shadow_lights[0].shadow_enabled)
	monster.encounter(0.02,player,true,true)
	assert(not player.held and not monster.visible)
	monster.encounter(0.01,player,true,false)
	assert(not monster.visible)
	print("Idle, chase, grip, lightning and cooldown passed")
	await create_timer(0.8).timeout
	scene.queue_free()
	await create_timer(0.25).timeout
	quit()
