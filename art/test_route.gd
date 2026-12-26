extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var p = scene.get_node("Player")
	p.set_physics_process(false)
	var route = [Vector2(0.5,-10),Vector2(-16.9,-10)]
	for i in 4:
		route.append_array([Vector2(-16,-10),Vector2(-16,4)])
		route.append_array([Vector2(-16.9,4.6),Vector2(-16.9,9),Vector2(-15.1,9),Vector2(-15.1,4),Vector2(-16.9,4)])
	route.append(Vector2(-16,-23))
	var back = route.duplicate()
	back.reverse()
	route.append_array(back)
	for to in route:
		for i in 600:
			await physics_frame
			var diff = to-Vector2(p.position.x,p.position.z)
			if diff.length()<0.06: break
			var v = diff.normalized()*3.2
			p.velocity = Vector3(v.x,p.velocity.y-9.8/60,v.y)
			p.move_and_slide()
			if i==599:
				print("BLOCKED ",to," ",p.position)
				quit(1)
				return
		print(p.position)
	for level in 5:
		for num in range(1,11):
			if level == 0 and num == 6: continue
			var s = -1 if num%2 else 1
			var flip = 1 if (num+level)%4 < 2 else -1
			var z = -22 + 6*floori((num-1)/2.0) - 1.1*flip
			p.position = Vector3(-16,level*3.3+0.01,z)
			for i in 124:
				await physics_frame
				p.velocity = Vector3(s*3.2,p.velocity.y-9.8/60,0)
				p.move_and_slide()
			if abs(p.position.x+16)<6.3:
				print("BLOCKED ",level+9," ",num," ",p.position)
				quit(1)
				return
	print("49 entrances passed")
	quit()


