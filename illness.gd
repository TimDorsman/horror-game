extends CanvasLayer

const DRY = preload("res://ward_dry.wav")
const WET = preload("res://ward_wet.wav")
const BREATH = preload("res://ward_breath.wav")
const LINE = preload("res://ward_bed.wav")
const FILE = Vector3(-3.45, 0, -13.94)
const PATIENT = "A. VORONOV"
var wing
var player
var stage := 0
var stamina := 1.0
var exhausted := false
var echo_heard := false
var first := true
var due := INF
var warning := false
var recovery := 0.0
var fit := -1.0
var bloody := false
var ending := false
var finished := false
var next_breath := 0.0
var at_file := false
var voice := AudioStreamPlayer.new()
var lungs := AudioStreamPlayer.new()
var echo := AudioStreamPlayer3D.new()
var tint := ColorRect.new()
var hand := TextureRect.new()
var hint := Label.new()
var sheet := Label.new()
var black := ColorRect.new()

func _ready() -> void:
	wing = get_parent()
	player = wing.player
	player.illness = self
	for sound in [voice, lungs, echo]:
		add_child(sound)
	echo.stream = DRY
	echo.unit_size = 3
	echo.max_distance = 15
	lungs.stream = BREATH
	lungs.volume_db = -12
	for item in [tint, hand, hint, sheet, black]:
		add_child(item)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.hide()
	for rect in [tint, black]:
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.color = Color.BLACK
	hand.texture = preload("res://ward_hand.svg")
	var band := Label.new()
	band.text = PATIENT
	band.position = Vector2(260, 568)
	band.rotation = -0.26
	band.add_theme_font_size_override("font_size", 19)
	band.modulate = Color("332e26")
	hand.add_child(band)
	for label in [hint, sheet]:
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_constant_override("outline_size", 6)
	hint.offset_top = -120
	hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	sheet.text = "WARD   B     /     ISOLATION\n_________________________\n\nPATIENT   013     ·     " + PATIENT + "\n\nPulmonary tuberculosis\n\nSTATUS     /     DECEASED\n\n_________________________\n\n[ E ]    Close record"
	sheet.modulate = Color("efdcc0")

func sprint(delta: float, requested: bool) -> bool:
	if stage < 2:
		return requested
	if requested and not exhausted:
		stamina = maxf(0, stamina - delta / (9.0 - 1.6 * stage))
		exhausted = stamina <= 0
		if stamina < 0.7:
			recovery = stage + 1
		return not exhausted
	stamina = minf(1, stamina + delta / (3 + stage))
	if stamina >= 0.8:
		exhausted = false
	return false

func _physics_process(delta: float) -> void:
	if ending:
		return
	if player.held:
		hint.hide()
		hand.hide()
		return
	var p: Vector3 = wing.to_local(player.global_position)
	var floor_id := clampi(roundi(p.y / wing.STOREY), 0, 4)
	if absf(p.x) < 9 and absf(p.y - floor_id * wing.STOREY) < 0.45:
		if not echo_heard and floor_id == 0 and p.z > 3 and absf(p.x) < 1.8:
			echo_heard = true
			echo.global_position = wing.to_global(Vector3(-2.2,1.55,7.1))
			echo.play()
		if floor_id > stage:
			stage = floor_id
			due = minf(due, 1.2 if first else 3.2)
			if first:
				wing.lamps[11].remaining = 0.42
	hint.hide()
	at_file = floor_id == 4 and p.slide(Vector3.UP).distance_to(FILE) < 1.65
	if at_file:
		prompt("[ E ]    Read patient record")
	if stage == 0:
		return
	due -= delta
	if not first and due <= 1.6 and fit < 0 and not warning:
		warning = true
		lungs.play()
	if warning and not at_file:
		prompt("Hold C   ·   Suppress cough")
	var holding := warning and Input.is_physical_key_pressed(KEY_C)
	if fit < 0 and due <= 0 and (not holding or due <= -3):
		cough(holding)
	if fit >= 0:
		fit += delta
		var kick := 0.0
		for beat in ([0.12,0.54,1.02,2.4] if bloody else [0.1,0.42,0.9]):
			kick += exp(-absf(fit - beat) * 17)
		player.camera.v_offset = -0.046 * kick
		player.camera.h_offset = 0.009 * kick
		if bloody and fit > 0.72:
			var size := get_viewport().get_visible_rect().size
			hand.scale = Vector2.ONE * size.y / 1250
			var lift := smoothstep(0.72,1.3,fit) - smoothstep(2.85,3.55,fit)
			hand.position = size * Vector2(0.43, 1 - lift * 0.54 + kick * 0.02)
			hand.show()
		if fit >= (3.6 if bloody else 1.7):
			fit = -1
			hand.hide()
			player.camera.v_offset = 0
			player.camera.h_offset = 0
			recovery = maxf(recovery, 1.5)
	recovery -= delta
	next_breath -= delta
	if (recovery > 0 or stage == 4) and next_breath <= 0 and fit < 0 and not warning and not lungs.playing:
		next_breath = randf_range(2.6, 3.4)
		lungs.pitch_scale = randf_range(0.83,1.02)
		lungs.play()
	if stage >= 3:
		var pulse := 0.5 + 0.5 * sin(wing.elapsed * 2.2)
		tint.color = Color(0.48,0.12,0.06, (stage - 2) * (0.025 + pulse * 0.023))
		tint.show()
		player.camera.fov = 74 + pulse * (stage - 2) * 0.45

func prompt(words: String) -> void:
	hint.text = words
	hint.show()

func cough(loud: bool) -> void:
	bloody = stage >= 3 and not first
	fit = 0
	lungs.stop()
	voice.stream = WET if bloody else DRY
	voice.volume_db = 1 if loud else -6
	voice.play()
	for monster in wing.caretakers:
		monster.hear_cough(player, loud)
	due = randf_range(0.83,1.25) * [0,110,29,18,11][stage]
	first = false
	warning = false

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or player.held and not ending:
		return
	if event.physical_keycode == KEY_E:
		if at_file and not ending:
			read_record()
		elif sheet.visible:
			finale()
	if finished and event.physical_keycode == KEY_R:
		get_tree().paused = false
		get_tree().reload_current_scene()

func read_record() -> void:
	ending = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	player.seize()
	player.camera.v_offset = 0
	player.camera.h_offset = 0
	for item in [hand,hint,tint]:
		item.hide()
	voice.stop()
	lungs.stop()
	get_tree().paused = true
	black.color.a = 0.9
	black.show()
	move_child(sheet,-1)
	sheet.show()

func finale() -> void:
	sheet.hide()
	black.hide()
	var keeper = wing.caretakers.back()
	keeper.figure.position = Vector3.ZERO
	keeper.position = Vector3(-1.85,0,-10.9)
	keeper.figure.look_at(player.global_position.slide(Vector3.UP) + Vector3.UP * keeper.global_position.y,Vector3.UP,true)
	keeper.show()
	keeper.fill.show()
	keeper.pose(0,0,0)
	await get_tree().create_timer(1.6).timeout
	echo.global_position = player.global_position + Vector3(1.2, -wing.STOREY, 2)
	echo.play()
	var aim: Transform3D = player.camera.global_transform.looking_at(keeper.global_position + Vector3.UP * 1.6)
	var turn := create_tween()
	turn.tween_property(player.camera,"global_transform",aim,1.8).set_trans(Tween.TRANS_SINE)
	await turn.finished
	voice.stream = LINE
	voice.volume_db = -3
	voice.play()
	prompt("“You're supposed to be in bed.”")
	await voice.finished
	hint.hide()
	black.color.a = 1
	black.show()
	move_child(hint,-1)
	await get_tree().create_timer(1.5).timeout
	finished = true
	prompt("[ R ]    Return to floor 09")
