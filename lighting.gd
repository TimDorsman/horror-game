extends Node3D

@onready var environment: Environment = $WorldEnvironment.environment
const Flicker = preload("res://flicker.gd")
var tubes := ShaderMaterial.new()
@onready var near_tube := Flicker.new($Lights/TubeA, 1.8, 3.6)
@onready var far_tube := Flicker.new($Lights/TubeB, 3.5, 5.2)


func _ready() -> void:
	tubes.shader = preload("res://fluorescent.gdshader")
	# The Blender export strips the wet terrazzo's procedural roughness map.
	for instance: MeshInstance3D in $Geometry.find_children("*", "MeshInstance3D", true, false):
		for surface in instance.mesh.get_surface_count():
			var material := instance.get_active_material(surface) as StandardMaterial3D
			if material and material.resource_name.begins_with("Wet terrazzo"):
				var tile := material.duplicate() as StandardMaterial3D
				tile.roughness = 0.29
				instance.set_surface_override_material(surface, tile)
			elif material and material.resource_name == "Fluorescent":
				instance.set_surface_override_material(surface, tubes)
			elif material and material.emission_enabled:
				var dim := material.duplicate() as StandardMaterial3D
				dim.emission_energy_multiplier *= 0.13
				instance.set_surface_override_material(surface, dim)
	# Only full-height wall segments, never doorways or furniture.
	for collider: CollisionShape3D in $Collision.get_children():
		var box := collider.shape as BoxShape3D
		if box and is_equal_approx(box.size.y, 3.1):
			var shape := BoxOccluder3D.new()
			shape.size = box.size
			var instance := OccluderInstance3D.new()
			instance.occluder = shape
			collider.add_child(instance)


func _process(delta: float) -> void:
	tubes.set_shader_parameter("near_power", near_tube.advance(delta))
	tubes.set_shader_parameter("far_power", far_tube.advance(delta))


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_F7:
		toggle_tracing()
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_F6:
		environment.sdfgi_enabled = not environment.sdfgi_enabled
		environment.ssr_enabled = environment.sdfgi_enabled

const RT = preload("res://addons/True_Ray_Tracing/RayTracing.gd")
var tracing: CompositorEffect
var shadow_lights: Array[Light3D] = []

func setup_tracing() -> void:
	if not RT.hardware_supported():
		return
	var effect := RT.new()
	effect.hybrid_mode = true
	effect.quality_preset = RT.QualityPreset.LOW
	effect.rt_radius = 11
	effect.bubble_rescan_distance = 2
	effect.bubble_fade = 3
	effect.max_multimesh_instances = 4096
	tracing = effect
	var compositor := Compositor.new()
	compositor.compositor_effects = [effect]
	$WorldEnvironment.compositor = compositor
	for light: Light3D in find_children("*", "Light3D", true, false):
		if light.shadow_enabled:
			shadow_lights.append(light)
			light.shadow_enabled = false

func toggle_tracing() -> void:
	if tracing == null:
		setup_tracing()
		print("Ray tracing on" if tracing else "Ray tracing unavailable")
		return
	tracing.enabled = not tracing.enabled
	for light in shadow_lights:
		light.shadow_enabled = not tracing.enabled
	print("Ray tracing ", "on" if tracing.enabled else "off")


