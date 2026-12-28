extends Node3D


const Foley = preload("res://encounter_audio.gd")
const Cover = preload("res://caretaker_cover.gd")

enum State { AMBUSH, STALK, LISTEN, INVESTIGATE, SEARCH, CHASE }
const WATCH_TIME := 1.6
const CHASE_MEMORY := 1.8
const LISTEN_TIME := 0.68
const SEARCH_TIME := 3.4
const SIGHT_RANGE := 9.0
const VIEW_COS := 0.34 # About 140 degrees across.

@onready var figure: Node3D = $Figure
@onready var breath: AudioStreamPlayer3D = $Breath
@onready var shriek: AudioStreamPlayer3D = $Shriek
@onready var torso: Node3D = $Figure/Torso
@onready var mask: MeshInstance3D = $Figure/Torso/Mask
@onready var fill: OmniLight3D = $Figure/MaskFill
@onready var jaw := mask.find_blend_shape_by_name("Drawn")

var state := State.AMBUSH
var hunting: bool:
	get: return state == State.CHASE
var tracking := false
var alert := 0.0
var state_time := 0.0
var clue := Vector3.INF
var corner := Vector3.INF
var waypoint := Vector3.INF
var scan_origin := 0.0
var scan_side := 1.0
var idle_time := 0.0
var watch_time := 0.0
var doorways: Array[Vector3] = []

var grip := -1.0
var cooldown := 0.0
var next_breath := 0.0
var stride := 0.0
var foot := 1.0
var cover: Cover
var next_search := 0.0
var last_search: Vector3
var tendrils := preload("res://tendrils.gd").new()
@onready var step := Foley.source(self,"step")
@onready var notice := Foley.source(self,"notice")
@onready var sniff := Foley.source(self,"sniff")
@onready var impact := Foley.source(self,"grab")
@onready var hiss := Foley.source(self,"hiss")

static var surfaces := {}

static func textured_surface(texture: Texture2D, roughness: float, dye := Vector3.ONE, fade_color := 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://caretaker_surface.gdshader")
	mat.set_shader_parameter("surface", texture)
	mat.set_shader_parameter("roughness", roughness)
	mat.set_shader_parameter("dye", dye)
	mat.set_shader_parameter("fade_color", fade_color)
	return mat

func _ready() -> void:
	add_to_group(&"rt_dynamic")
	if surfaces.is_empty():
		var tissue := preload("res://caretaker_tissue.png")
		surfaces["mask"] = textured_surface(preload("res://caretaker_mask.png"), 0.58)
		surfaces["canvas"] = textured_surface(preload("res://caretaker_canvas.png"), 0.81, Vector3(0.73, 0.83, 1.03))
		surfaces["hide"] = textured_surface(tissue, 0.49, Vector3(2.5, 2.2, 1.9), 0.84)
		surfaces["nail"] = textured_surface(tissue, 0.32, Vector3(0.72, 0.44, 0.32), 0.78)
		surfaces["bone"] = textured_surface(tissue, 0.31, Vector3(5.5, 4.3, 2.8), 0.94)
		surfaces["gum"] = textured_surface(tissue, 0.33, Vector3(0.89, 0.41, 0.31))
	for piece: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		piece.add_to_group(&"rt_dynamic")
		for index in piece.mesh.get_surface_count():
			var base := piece.mesh.surface_get_material(index) as StandardMaterial3D
			if base.resource_name in surfaces:
				piece.set_surface_override_material(index, surfaces[base.resource_name])
	mask.add_child(tendrils)
	notice.position.y = 1.8
	sniff.position.y = 1.8
	shriek.position.y = 1.72
	impact.position.y = 1.55
	hiss.position.y = 1.8
	fill.add_to_group(&"caretaker_fill")
	fill.hide()
	pose(0, 0, 0)
	hide()

func pose(inhale: float, spasm: float, reach: float, arc: float = 0.0) -> void:
	torso.rotation = Vector3(0.045 + 0.07 * inhale + 0.28 * reach, 0.15 * spasm, 0.045 * (inhale - arc))
	mask.rotation = Vector3(0.04 - 0.26 * reach, spasm * 0.32, -0.36 * (1.0 - reach) + spasm * 0.20)
	mask.set_blend_shape_value(jaw, (0.94 - 0.26 * inhale) * (1.0 - reach))
	# Keep the hands tucked inside the clearance tested at the hiding spot.
	var tuck := 0.12 if not hunting else 0.0
	var sway := inhale * 0.35 if not hunting else inhale
	for side in [-1, 1]:
		var arm: Node3D = $Figure/Torso/ArmL if side < 0 else $Figure/Torso/ArmR
		var fore: Node3D = arm.get_child(0)
		var hand: Node3D = fore.get_child(0)
		var swing: float = side * (0.13 + 0.31 * arc * (1.0 - reach))
		arm.rotation = Vector3(-0.1 * sway - 1.6 * reach + swing, -side * reach * 0.25, side * (0.08 * sway + 0.14 * arc - tuck))
		fore.rotation.x = -0.16 * sway - reach * (0.29 + side * 0.14) - 0.21 * arc * (1.0 - reach)
		hand.rotation = Vector3(0.18 * spasm + reach * 0.25, side * 0.46 * reach, side * (0.12 * sway + 0.36 * reach))
	$Figure/Skirt.rotation.x = -0.18 * arc
	$Figure/LegL.rotation.x = -0.46 * arc
	$Figure/LegR.rotation.x = 0.62 * arc


func choose_cover(player, target: Vector3) -> void:
	if next_search > 0:
		return
	var heading: Vector3 = player.velocity.slide(Vector3.UP)
	var eye: Vector3 = player.camera.global_position
	if absf(player.global_position.y - target.y) > 0.15:
		cover.cancel()
		return
	if visible:
		# Commit to the ambush. Only reconsider after the player has gone
		# the other way, out of reach, with the old spot still out of sight.
		var offset := global_position - target
		var leaving := heading.dot(offset) < 0 and last_search.distance_to(target) >= 2.0
		var committed := not leaving or breath.playing or offset.length() <= Cover.RUSH_RANGE
		if committed or not cover.concealed(eye, global_position):
			cover.cancel()
			return
	elif heading.length_squared() < 0.25:
		heading = -player.camera.global_basis.z.slide(Vector3.UP)
	if not cover.searching:
		cover.begin(target, eye, heading.normalized())
	if not cover.advance():
		return
	next_search = 0.65
	var point := cover.result(target, eye)
	if not point.is_finite():
		return
	global_position = point
	# Face the opening, even if the player changes direction behind the wall.
	corner = cover.best_bend
	figure.global_rotation.y = bearing(corner)
	last_search = target
	next_breath = randf_range(0.35, 0.85)
	show()

func vanish(player, delay: float) -> void:
	state = State.AMBUSH
	tracking = false
	alert = 0
	state_time = 0
	watch_time = 0
	clue = Vector3.INF
	corner = Vector3.INF
	waypoint = Vector3.INF
	notice.stop()
	sniff.stop()
	if grip >= 0:
		player.release_grip()
		tendrils.reset()
	impact.stop()
	step.stop()
	shriek.stop()
	breath.stop()
	grip = -1
	cooldown = delay
	if cover:
		cover.cancel()
	next_search = 0
	next_breath = 0
	figure.position = Vector3.ZERO
	fill.hide()
	hide()

func grapple(player, delta: float) -> void:
	grip += delta
	if grip >= 2.46:
		hiss.play()
		vanish(player,8)
		return
	var pull := smoothstep(0,0.35,grip)
	# Keep the initial impact, then make room for the wet sounds at the jaw.
	impact.volume_db = -19.0 * smoothstep(0.15, 0.52, grip)
	pose(0.23*sin(15*grip),0.065*sin(22*grip),1)
	mask.rotation.x = -torso.rotation.x + 0.015
	mask.rotation.z += 0.11 * sin(3.2 * grip) * smoothstep(0.0, 0.6, grip)
	var eye: Vector3 = player.global_transform * player.rest_view.origin
	var distance := lerpf(0.70, 0.624, smoothstep(0.5, 1.8, grip))
	var target := eye - figure.global_basis.z * distance - Vector3.UP * 0.02
	figure.global_position += (target-mask.global_position)*pull
	player.struggle(mask.global_position,grip)
	if grip > 0.34:
		tendrils.writhe(grip-0.34,mask.to_local(player.camera.global_position))

func hear_cough(player, loud: bool) -> void:
	hear(player.global_position, 15.0 if loud else 10.0)


func hear(at: Vector3, radius: float) -> void:
	if not visible or grip >= 0 or absf(at.y - global_position.y) >= 1.15:
		return
	var distance := global_position.distance_to(at)
	if distance > radius:
		return
	if cover and not cover.unobstructed(global_position + Vector3.UP * 1.8, at + Vector3.UP):
		if distance > radius * 0.75:
			return
	# A live visual lock takes priority over footsteps. Repeated sounds can
	# redirect a search, but cannot hold the monster in its listening pose.
	if tracking:
		return
	clue = Vector3(at.x, global_position.y, at.z)
	waypoint = Vector3.INF
	alert = 0.9 + radius * 0.49
	if state == State.AMBUSH or state == State.SEARCH:
		state = State.LISTEN
		watch_time = 0
		state_time = 0
		if cover:
			cover.cancel()
		breath.stop()
		sniff.stop()
		notice.play()
	elif hunting or state == State.STALK:
		state = State.INVESTIGATE
		fill.hide()


func bearing(point: Vector3) -> float:
	var offset := point - global_position
	return atan2(offset.x, offset.z) if offset.length_squared() > 0.001 else figure.global_rotation.y


func sees(target: Vector3, eye: Vector3, distance: float) -> bool:
	if distance > (18.0 if hunting else SIGHT_RANGE):
		return false
	# At touching distance the player can brush against the Caretaker from behind.
	if distance > 1.5 and figure.global_basis.z.dot(target - global_position) < distance * VIEW_COS:
		return false
	return cover.unobstructed(global_position + Vector3.UP * 1.85, eye)


func remember_visible(target: Vector3) -> void:
	clue = target
	waypoint = clue
	alert = CHASE_MEMORY
	tracking = true


func wait_in_cover(delta: float, distance: float, watching: bool, target: Vector3) -> void:
	next_breath -= delta
	if next_breath <= 0 and distance < 15 and not breath.playing:
		breath.pitch_scale = randf_range(0.73,0.95)
		breath.play(0.77)
		next_breath = randf_range(4.5,6.4)
	var phase := breath.get_playback_position() if breath.playing else 0.0
	var inhale := smoothstep(0.8,1.8,phase)-smoothstep(1.8,2.5,phase)
	pose(inhale, sin(phase*52)*exp(-absf(phase-1.88)*13), 0)
	if watching:
		figure.global_rotation.y = rotate_toward(figure.global_rotation.y, bearing(target), delta * 2.4)
		watch_time += delta
		mask.rotation.z += 0.35 * smoothstep(0, 0.8, watch_time)
		if watch_time >= WATCH_TIME and cover.clear_path(global_position, target):
			state = State.STALK
			remember_visible(target)
			cover.cancel()
			stride = 0
			breath.stop()
	else:
		watch_time = 0
		# Uneven, independent movements between audible breaths.
		mask.rotation.y += 0.16 * sin(idle_time * 1.3) + 0.09 * sin(idle_time * 2.1)
		torso.rotation.z += 0.022 * sin(idle_time * 1.7)


func listen(delta: float) -> void:
	var turn := angle_difference(figure.global_rotation.y, bearing(clue))
	var tilt := smoothstep(0, 0.19, state_time) - smoothstep(0.32, LISTEN_TIME, state_time)
	figure.global_rotation.y += clampf(turn, -delta * 3, delta * 3)
	pose(0.35 * tilt, 0, 0)
	mask.rotation.z += 0.65 * tilt
	mask.rotation.y += clampf(turn, -0.65, 0.65) * tilt
	if state_time >= LISTEN_TIME:
		state = State.INVESTIGATE
		stride = 0


func start_search() -> void:
	state = State.SEARCH
	corner = Vector3.INF
	watch_time = 0
	state_time = 0
	alert = 0
	clue = Vector3.INF
	waypoint = Vector3.INF
	scan_origin = figure.global_rotation.y
	scan_side = -1.0 if randf() < 0.5 else 1.0
	figure.position.y = 0
	fill.hide()
	sniff.play()


func scan(player) -> void:
	# The mask leads the shoulders. Sweep both sides before giving up.
	var t := state_time
	var sweep := smoothstep(0, 0.4, t) - 2 * smoothstep(0.6, 1.55, t) + smoothstep(2.25, SEARCH_TIME, t)
	figure.global_rotation.y = scan_origin + scan_side * sweep * 1.08
	var draw := exp(-absf(t - 0.17) * 11) + exp(-absf(t - 0.83) * 11)
	pose(draw, 0, 0)
	mask.rotation.y += scan_side * (0.32 * sweep - 0.52 * sin(PI * smoothstep(0.5, 1.25, t)))
	mask.rotation.x -= 0.13 * draw
	if t >= SEARCH_TIME:
		if cover.concealed(player.camera.global_position, global_position):
			vanish(player, 3.0)
		else:
			state = State.AMBUSH
			last_search = player.global_position
			next_breath = 1.5


func start_chase() -> void:
	state = State.CHASE
	corner = Vector3.INF
	cover.cancel()
	notice.stop()
	sniff.stop()
	breath.stop()
	fill.show()
	shriek.pitch_scale = randf_range(0.76,0.91)
	shriek.play()
	stride = 0


func advance_to(point: Vector3, delta: float) -> void:
	var speed := 6.1 if hunting else 1.85
	var interval := 0.24 if hunting else 0.54
	var yaw := bearing(point)
	figure.global_rotation.y = rotate_toward(figure.global_rotation.y, yaw, delta * 6.0)
	if absf(angle_difference(figure.global_rotation.y, yaw)) > 0.55:
		pose(0, 0, 0)
		return
	global_position = global_position.move_toward(point, speed * delta)
	stride += delta
	if stride >= interval:
		stride -= interval
		foot *= -1
		step.volume_db = 0 if hunting else -5
		step.pitch_scale = randf_range(0.8,1.1) if hunting else randf_range(0.66,0.78)
		step.play()
	var gait := sin(PI * stride / interval) * (1.0 if hunting else 0.58)
	figure.position.y = 0.085 * gait
	var reach := 1.0 - smoothstep(1.3,3.9,global_position.distance_to(point)) if hunting else 0.0
	pose(0,0.14*gait,reach,gait*foot)


func next_turn() -> Vector3:
	if cover.clear_path(global_position, clue):
		return clue
	# Leave the hiding place by the same opening, then try the entrances
	# to the other flats. Door points are on the centre line of the hall.
	if corner.is_finite() and global_position.distance_to(corner) > 0.1:
		if cover.clear_path(global_position, corner):
			return corner
	var best := Vector3.INF
	var shortest := INF
	for door in doorways:
		var turn: Vector3 = get_parent().to_global(door)
		var length := global_position.distance_to(turn) + turn.distance_to(clue)
		if length >= shortest or global_position.distance_to(turn) < 0.1:
			continue
		if cover.clear_path(turn, clue) and cover.clear_path(global_position, turn):
			best = turn
			shortest = length
	return best


func investigate(delta: float) -> void:
	if alert <= 0 or global_position.distance_to(clue) < 0.35:
		start_search()
		return
	if corner.is_finite() and global_position.distance_to(corner) < 0.1:
		corner = Vector3.INF
	if not waypoint.is_finite() or global_position.distance_to(waypoint) < 0.06:
		waypoint = next_turn()
		if not waypoint.is_finite():
			start_search()
			return
	elif not cover.clear_path(global_position, waypoint):
		start_search()
		return
	advance_to(waypoint, delta)


func encounter(delta: float, player, same_floor: bool, lightning: bool) -> void:
	cooldown = maxf(0,cooldown-delta)
	next_search = maxf(0, next_search - delta)
	var target: Vector3 = player.global_position
	target.y = get_parent().global_position.y
	if not same_floor or absf(player.global_position.y - target.y) > 1.15:
		if visible or (cover and cover.searching):
			vanish(player, 0)
		return
	if cooldown > 0:
		return
	if not cover:
		cover = Cover.new(get_parent(), player)
	if lightning and not visible:
		cover.cancel()
		return
	if state == State.AMBUSH and not lightning:
		choose_cover(player, target)
	if not visible:
		return
	var offset := target-global_position
	var distance := offset.length()
	var light := cover.exposure(global_position)
	if lightning or light > 0.62 or (state == State.AMBUSH and light > Cover.HIDE_LIGHT):
		hiss.play()
		vanish(player,2.4)
		return
	if grip >= 0:
		grapple(player,delta)
		return
	if distance > 24:
		vanish(player,0)
		return
	idle_time += delta
	state_time += delta
	alert = maxf(0, alert - delta)
	tracking = false
	var seen := sees(target, player.camera.global_position, distance)
	var rush := hunting or state in [State.INVESTIGATE, State.SEARCH] or distance <= Cover.RUSH_RANGE
	if seen and (rush or state == State.STALK) and cover.clear_path(global_position, target):
		remember_visible(target)
		if rush and not hunting:
			start_chase()
		if distance <= 1.26:
			player.seize()
			grip = 0
			impact.volume_db = 0.0
			impact.play()
			grapple(player,delta)
			return
		advance_to(clue, delta)
		return
	match state:
		State.AMBUSH:
			wait_in_cover(delta, distance, seen, target)
		State.LISTEN:
			listen(delta)
		State.STALK, State.INVESTIGATE, State.CHASE:
			investigate(delta)
		State.SEARCH:
			scan(player)
