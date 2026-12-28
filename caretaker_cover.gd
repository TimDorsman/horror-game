extends RefCounted

# Search for a bend in a walkable route. The player can walk to the bend,
# the Caretaker can rush it, but the two can't see each other yet.
const HIDE_LIGHT := 0.24
const RUSH_RANGE := 5.2
const BODY_RADIUS := 0.92 # Includes the idle sway and hooked fingers.
const HEIGHT := 2.4
const MIN_DISTANCE := 4.5
const SEARCH_STEP := 0.25
const MAX_TRAVEL := 10.5
const SCAN_USEC := 1000

var floor_root: Node3D
var space: PhysicsDirectSpaceState3D
var ray := PhysicsRayQueryParameters3D.new()
var query := PhysicsShapeQueryParameters3D.new()
var standing := CylinderShape3D.new()
var lane := BoxShape3D.new()
var lights: Array[OmniLight3D] = []

# Keep the search local and spread physics queries across ticks, even when
# the player is in a large empty space with no usable cover.
var directions: Array[Vector3] = []
var searching: bool:
	get:
		return not directions.is_empty()
var origin: Vector3
var eye: Vector3
var heading: Vector3
var travel: float
var preferred: float
var best: Vector3
var best_bend: Vector3
var best_score: float


func _init(floor_node: Node3D, player: CharacterBody3D) -> void:
	floor_root = floor_node
	space = player.get_world_3d().direct_space_state
	ray.collision_mask = 1
	ray.exclude = [player.get_rid()]
	query.collision_mask = 1
	query.exclude = ray.exclude
	standing.radius = BODY_RADIUS
	standing.height = HEIGHT
	gather_lights()


func gather_lights() -> void:
	lights.clear()
	for lamp: OmniLight3D in floor_root.find_children("*", "OmniLight3D", true, false):
		if not lamp.is_in_group(&"caretaker_fill"):
			lights.append(lamp)


func cancel() -> void:
	directions.clear()
	best = Vector3.INF


func exposure(point: Vector3) -> float:
	var total := 0.0
	var torso := point + Vector3.UP * 1.6
	for lamp in lights:
		if not is_instance_valid(lamp) or not lamp.is_visible_in_tree():
			continue
		var d := lamp.global_position.distance_to(torso)
		if d < lamp.omni_range:
			total += lamp.light_energy * (1.0 - pow(d / lamp.omni_range, 4)) / pow(maxf(d, 0.5), lamp.omni_attenuation)
	return total


func supported(point: Vector3) -> bool:
	ray.from = point + Vector3.UP * 0.16
	ray.to = point - Vector3.UP * 0.08
	var hit := space.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y > 0.98 and absf(hit.position.y - point.y) < 0.05


func fits(point: Vector3) -> bool:
	query.shape = standing
	query.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * (HEIGHT / 2 + 0.05))
	if not space.intersect_shape(query, 1).is_empty() or not supported(point):
		return false
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		if not supported(point + side * 0.32):
			return false
	return true


func has_floor(start: Vector3, end: Vector3) -> bool:
	var steps := ceili(start.distance_to(end) / 0.5)
	for i in range(1, steps):
		if not supported(start.lerp(end, float(i) / steps)):
			return false
	return true


func clear_path(start: Vector3, end: Vector3, approach := false) -> bool:
	# Check the whole lane, including low furniture. While scanning the
	# approach, each successive bend already tests the floor beneath it.
	var offset := end - start
	lane.size = Vector3(0.9 if not approach else 0.52, 2.1, offset.length() + 0.02)
	query.shape = lane
	query.transform = Transform3D(Basis(Vector3.UP, atan2(offset.x, offset.z)), (start + end) / 2 + Vector3.UP * 1.1)
	return space.intersect_shape(query, 1).is_empty() and (approach or has_floor(start, end))


func unobstructed(start: Vector3, end: Vector3) -> bool:
	# Hearing and sight can pass over low furniture, a running body cannot.
	ray.from = start
	ray.to = end
	return space.intersect_ray(ray).is_empty()


func concealed(view: Vector3, point: Vector3) -> bool:
	# A wall must cover the silhouette even if the player turns around.
	# Sample the centre first so that exposed positions fail cheaply.
	var across := (point - view).cross(Vector3.UP).normalized() * BODY_RADIUS
	ray.from = view
	for height in [1.5, HEIGHT, 0.08]:
		for side in [0.0, -1.0, 1.0, -0.5, 0.5]:
			ray.to = point + Vector3.UP * height + across * side
			if space.intersect_ray(ray).is_empty():
				return false
	return true


func begin(start: Vector3, view: Vector3, direction: Vector3) -> void:
	gather_lights()
	origin = start
	eye = view
	heading = direction
	best = Vector3.INF
	best_score = -INF
	preferred = randf_range(5.5, 8.5)
	travel = 0.0
	# Test the actual heading first, then alternatives for turns and dead ends.
	var axis := snappedf(Vector3.FORWARD.signed_angle_to(heading, Vector3.UP), PI / 8)
	directions.assign([heading])
	for i in range(16):
		var alternative := Vector3.FORWARD.rotated(Vector3.UP, axis + i * PI / 8)
		if alternative.dot(heading) < 0.999:
			directions.append(alternative)


func result(player_position: Vector3, view: Vector3) -> Vector3:
	# Revalidate against the live camera, light and geometry after the scan.
	if not best.is_finite() or player_position.distance_to(best) < MIN_DISTANCE:
		return Vector3.INF
	if not concealed(view, best) or not fits(best) or exposure(best) > HIDE_LIGHT:
		return Vector3.INF
	if not clear_path(best, best_bend) or not clear_path(player_position, best_bend, true):
		return Vector3.INF
	return best


func advance() -> bool:
	var deadline := Time.get_ticks_usec() + SCAN_USEC
	while not directions.is_empty():
		var forward := directions[0]
		var alignment := forward.dot(heading) * 5.0
		travel += SEARCH_STEP
		var bend := origin + forward * travel
		if alignment < best_score or travel > MAX_TRAVEL or not supported(bend) or not clear_path(origin, bend, true):
			directions.pop_front()
			travel = 0.0
		elif travel >= 2.0:
			var score := alignment - absf(travel - preferred) * 0.45
			if score > best_score:
				check_turns(bend, forward, score)
		if Time.get_ticks_usec() >= deadline:
			break
	return directions.is_empty()


func check_turns(bend: Vector3, forward: Vector3, approach_score: float) -> void:
	# An angled rush can start farther behind a door frame.
	for angle in [90, -90, 85, -85, 95, -95]:
		var turn := forward.rotated(Vector3.UP, deg_to_rad(angle))
		ray.from = bend + Vector3.UP
		ray.to = ray.from + turn * 2.55
		if not space.intersect_ray(ray).is_empty():
			continue
		for reach: float in [2.6, 3.0, 3.4, 3.8, 4.2, 4.6, 5.0]:
			var point := bend + turn * reach
			if origin.distance_to(point) < MIN_DISTANCE or not concealed(eye, point):
				continue
			if not clear_path(bend, point):
				break
			if not fits(point):
				continue
			var light := exposure(point)
			var score := approach_score - light * 12.0 - absf(reach - 3.6) * 0.5
			if light > HIDE_LIGHT or score <= best_score:
				continue
			# Prefer cover that lasts until the player nears the turn.
			if not concealed(eye + forward * travel * 0.55, point):
				score -= 2.0
			if score > best_score:
				best_score = score
				best = point
				best_bend = bend
