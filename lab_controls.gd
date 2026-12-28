extends Node3D

const Foley = preload("res://encounter_audio.gd")
const REACH := 2.25

class Target:
	var bounds: AABB
	var prompt: String
	var use: Callable
	var busy := false
	var spin: Tween

var targets: Array[Target] = []
var player: CharacterBody3D
var prompt := Label.new()
var page := PanelContainer.new()
var reading: Target
var focused: Target
var evidence := preload("res://lab_evidence.gd").new()
var lock: Target


func _ready() -> void:
	add_child(evidence)
	var hud := CanvasLayer.new()
	add_child(hud)
	hud.add_child(prompt)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt.offset_top = 124
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_theme_font_size_override("font_size", 17)
	prompt.add_theme_color_override("font_color", Color("ffe4b2"))
	prompt.add_theme_constant_override("outline_size", 6)
	var center := CenterContainer.new()
	hud.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(page)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("d3c5a4")
	paper.set_content_margin_all(30)
	paper.shadow_size = 12
	page.add_theme_stylebox_override("panel", paper)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.custom_minimum_size.x = 375
	text.add_theme_color_override("default_color", Color("31291f"))
	text.text = """[color=#852e1d][b]СОВ. СЕКРЕТНО                     НИИ–13[/b][/color]

[b]DOSSIER 03    /    17 NOV 1957[/b]

[code]01:12[/code]    Twee polsbanden doorgesneden.
              Proefpersoon 03 afgevoerd.

[code]01:15[/code]    Band 01 registreert ademhaling.

[code]01:18[/code]    Ik tikte één keer op het glas.
              Er werd drie keer teruggeklopt.

[code]01:20[/code]    Stroom uit. Stoel vastgeschroefd.
              Hij draaide opnieuw.

[color=#852e1d][b]Geef geen antwoord op het glas.[/b][/color]

[center][b]E[/b]    Opbergen[/center]"""
	page.add_child(text)
	page.hide()


func target(center: Vector3, size: Vector3, words: String) -> Target:
	var item := Target.new()
	item.bounds = AABB(center - size/2, size)
	item.prompt = words
	targets.append(item)
	return item


func sound(p: Vector3, cue: String) -> AudioStreamPlayer3D:
	var source := Foley.source(self, cue)
	source.set_meta("cue",cue)
	source.position = p
	source.max_distance = 8
	return source


func aim() -> Target:
	var camera: Camera3D = player.camera
	var start := to_local(camera.global_position)
	if start.z > -17 or absf(start.y - 1.6) > 1.5 or player.held:
		return null
	var end := to_local(camera.global_position - camera.global_basis.z * REACH)
	# Clip the interaction ray at real walls, worktops and observation glass.
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, to_global(end))
	ray.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		end = to_local(hit.position)
	var best: Target
	for item in targets:
		var point = item.bounds.intersects_segment(start, end)
		if point != null:
			best = item
			end = point
	return best


func _physics_process(_delta: float) -> void:
	update_controls(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, Input.is_action_just_pressed("interact"))


func update_controls(captured: bool, pressed: bool) -> void:
	focused = aim() if captured else null
	if reading:
		# Looking away slightly should not dismiss the page mid-sentence.
		var eye := to_local(player.camera.global_position)
		if pressed or not captured or player.held or eye.distance_to(reading.bounds.get_center()) > REACH + 0.6:
			reading.use.call()
	elif pressed and focused and not focused.busy:
		focused.use.call()
	var eye_pos := to_local(player.camera.global_position)
	var inside := eye_pos.z < -18.7 and absf(eye_pos.y-1.6)<1.5
	if evidence.opened: lock.busy = true
	evidence.update_hud(inside and captured and not reading,focused == lock)
	prompt.visible = focused != null and not focused.busy and not reading and not evidence.typing
	if prompt.visible:
		prompt.text = "[ E ]   " + focused.prompt


func recorder(deck: Vector3, reels: Array[Node3D], button: Node3D, first: bool) -> void:
	var title := "Band 01 afspelen" if first else "Band 02 afspelen"
	var item := target(deck + Vector3.BACK*0.1, Vector3(1.37,0.83,0.83), title)
	var tape := sound(deck, "tape_breath" if first else "tape_knocks")
	var click := sound(deck, "switch")
	var rest := button.position.z
	var stop := func():
		item.spin.kill()
		item.prompt = title
		click.play()
		create_tween().tween_property(button,"position:z",rest,0.08)
	tape.finished.connect(stop)
	item.use = func():
		if tape.playing:
			tape.stop()
			stop.call()
			return
		item.prompt = "Band stoppen"
		click.play()
		tape.play()
		if first: evidence.collect(evidence.TAPE)
		create_tween().tween_property(button,"position:z",rest-0.045,0.08)
		item.spin = create_tween().set_parallel()
		for i in reels.size():
			item.spin.tween_property(reels[i],"rotation:z", -TAU*(4.0+i*0.65),tape.stream.get_length()).as_relative()


func rack(p: Vector3, needles: Array[Node3D]) -> void:
	var item := target(p+Vector3(0,1.04,0.34), Vector3(1.16,2,0.5), "Meters testen")
	var relay := sound(p+Vector3.UP,"relay")
	item.use = func():
		item.busy = true
		relay.play()
		evidence.collect(evidence.METERS)
		var sweep := create_tween().set_parallel()
		for i in needles.size():
			var needle := needles[i]
			var rest := needle.rotation.z
			sweep.tween_property(needle,"rotation:z",-1.12,0.17).set_delay(i*0.025)
			sweep.tween_property(needle,"rotation:z",rest,0.84).set_delay(0.55+i*0.025).set_trans(Tween.TRANS_ELASTIC)
		sweep.chain().tween_callback(func(): item.busy = false)


func observation(chair: Node3D, glass: Vector3) -> void:
	var pane := target(glass, Vector3(4,1.64,0.22), "Op het glas tikken")
	var seat := target(chair.position+Vector3.UP, Vector3(1.23,1.85,1.34), "Stoel draaien")
	var tap := sound(glass,"tap")
	var answer := sound(chair.position+Vector3.UP,"knock")
	var squeak := sound(chair.position+Vector3.UP*0.55,"swivel")
	var turn := func(from_glass: bool):
		seat.busy = true
		pane.busy = true
		var motion := create_tween()
		if from_glass:
			tap.play()
			motion.tween_interval(1.15)
			motion.tween_callback(answer.play)
			motion.tween_callback(evidence.collect.bind(evidence.GLASS))
			motion.tween_interval(1.1)
		motion.tween_callback(squeak.play)
		motion.tween_property(chair,"rotation:y",PI,1.65).as_relative().set_trans(Tween.TRANS_SINE)
		motion.tween_callback(func():
			pane.busy = false
			seat.busy = false)
	pane.use = turn.bind(true)
	seat.use = turn.bind(false)


func dossier(folder: Node3D) -> void:
	var item := target(folder.position,Vector3(0.9,0.39,0.74),"Dossier 03 lezen")
	var rustle := sound(folder.position,"paper")
	item.use = func():
		rustle.play()
		if reading:
			reading = null
			page.hide()
			folder.show()
			evidence.collect(evidence.FILE)
		else:
			reading = item
			folder.hide()
			page.show()
			create_tween().tween_property(page,"modulate:a",1.0,0.17).from(0.0)


func _exit_tree() -> void:
	for item in targets:
		item.use = Callable()
