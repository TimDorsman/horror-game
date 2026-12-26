extends SceneTree
func _initialize():
    var model = load("res://caretaker_3d.glb").instantiate()
    root.add_child(model)
    model.print_tree()
    quit()
