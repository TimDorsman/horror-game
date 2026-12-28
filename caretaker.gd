extends Node3D


const Foley = preload("res://encounter_audio.gd")
const Cover = preload("res://caretaker_cover.gd")

@onready var figure: Node3D = $Figure
@onready var breath: AudioStreamPlayer3D = $Breath
@onready var shriek: AudioStreamPlayer3D = $Shriek
@onready var torso: Node3D = $Figure/Torso
@onready var mask: MeshInstance3D = $Figure/Torso/Mask
@onready var fill: OmniLight3D = $Figure/MaskFill
@onready var jaw := mask.find_blend_shape_by_name("Drawn")
var alert := 0.0
var listening := 0.0
var grip := -1.0
var cooldown := 0.0
var next_breath := 0.0
var hunting := false
var trail: Array[Vector3] = []
var stride := 0.0
var foot := 1.0
var cover: Cover
var next_search := 0.0
var last_search: Vector3
var tendrils := preload("res://tendrils.gd").new()
@onready var step := Foley.source(self,"step")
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
	last_search = target
	next_breath = randf_range(0.35, 0.85)
	show()

func vanish(player, delay: float) -> void:
	alert = 0
	if grip >= 0:
		player.release_grip()
		tendrils.reset()
	impact.stop()
	step.stop()
	shriek.stop()
	breath.stop()
	grip = -1
	hunting = false
	trail.clear()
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
	var offset: Vector3 = player.global_position - global_position
	if visible and not hunting and absf(offset.y) < 1.15 and offset.length() < (15 if loud else 10):
		alert = 4.0 if loud else 3.0
		next_search = alert
		listening = 0.8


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
	if not hunting and not lightning:
		choose_cover(player, target)
	if not visible:
		return
	var offset := target-global_position
	var distance := offset.length()
	var light := cover.exposure(global_position)
	if lightning or light > 0.62 or (not hunting and light > Cover.HIDE_LIGHT):
		hiss.play()
		vanish(player,2.4)
		return
	if grip >= 0:
		grapple(player,delta)
		return
	if distance > 24:
		vanish(player,0)
		return
	if distance > 0.01:
		figure.global_rotation.y = atan2(offset.x,offset.z)
	if not hunting:
		next_breath -= delta
		if next_breath <= 0 and distance < 15 and not breath.playing:
			breath.pitch_scale = randf_range(0.73,0.95)
			breath.play(0.77)
			next_breath = randf_range(4.5,6.4)
		var phase := breath.get_playback_position() if breath.playing else 0.0
		pose(smoothstep(0.8,1.8,phase)-smoothstep(1.8,2.5,phase),sin(phase*52)*exp(-absf(phase-1.88)*13),0)
		if alert > 0:
			alert = maxf(0, alert - delta)
			if listening > 0:
				listening -= delta
				mask.rotation.y += 0.6 * smoothstep(0, 0.8, listening)
				if distance > Cover.RUSH_RANGE:
					return
		if distance > (9.0 if alert > 0 else Cover.RUSH_RANGE) or not cover.clear_path(global_position, target):
			return
		hunting = true
		fill.show()
		breath.stop()
		shriek.pitch_scale = randf_range(0.76,0.91)
		shriek.play()
		stride = 0
	# Keep the player's last visible route when they round a doorway.
	if cover.clear_path(global_position, target):
		trail.clear()
		if distance <= 1.26:
			player.seize()
			grip = 0
			impact.volume_db = 0.0
			impact.play()
			grapple(player,delta)
			return
	elif trail.is_empty() or not cover.clear_path(global_position, trail[0]):
		vanish(player,3)
		return
	if trail.is_empty() or trail.back().distance_to(target)>0.13:
		trail.append(target)
	if trail.size()>1 and global_position.distance_to(trail[0])<0.08:
		trail.pop_front()
	var direction := trail[0]-global_position
	figure.global_rotation.y = atan2(direction.x,direction.z)
	global_position = global_position.move_toward(trail[0],6.1*delta)
	stride += delta
	if stride >= 0.24:
		stride -= 0.24
		foot *= -1
		step.pitch_scale = randf_range(0.8,1.1)
		step.play()
	var gait := sin(PI*stride/0.24)
	figure.position.y = 0.085*gait
	pose(0,0.14*gait,1.0-smoothstep(1.3,3.9,distance),gait*foot)




