extends CanvasLayer

# Chronological order matches the four entries in File 03, regardless of search order.
enum { FILE, TAPE, GLASS, METERS }
const NOTES = [
	["01:12", "Dossier 03", "2", "Twee polsbanden doorgesneden. Het bloed op de bladzijde is nog kleverig."],
	["01:15", "Band 01", "7", "Band van verhoor 7. De stoel is leeg. Toch hoor ik hem ademen."],
	["01:18", "Observatieglas", "3", "Drie bloedstrepen aan de binnenkant. Drie kloppen terug."],
	["01:20", "Stroommeters", "6", "Zes elektroden. Op het paneel staat: ‘Blijf doorgaan tot hij bekent.’"]
]
const HINTS = ["de open lade rechts", "band 01 links", "het observatieraam", "de stroommeters"]
var found: Array[int] = []
var opened := false
var typing := false
var journal := false
var entry := ""
var door := AnimatableBody3D.new()
var readout := Label3D.new()
var motor: AudioStreamPlayer3D
var switch: AudioStreamPlayer3D
var relay: AudioStreamPlayer3D
var status := Label.new()
var notes := Label.new()
var card := PanelContainer.new()
var title := Label.new()
var detail := Label.new()
var time_left := 0.0
var active := false

func _ready():
	var hud := Control.new()
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for label in [status,notes]:
		hud.add_child(label)
		label.add_theme_constant_override("outline_size",5)
		label.add_theme_font_size_override("font_size",17)
		label.add_theme_color_override("font_color",Color("ffe7ba"))
	status.position = Vector2(28,24)
	notes.position = Vector2(28,59)
	notes.add_theme_constant_override("line_spacing",8)
	hud.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.offset_top = -40
	card.offset_bottom = -40
	var style := StyleBoxFlat.new()
	style.bg_color = Color(.025,.045,.049,.95)
	style.border_color = Color("c49c64")
	style.border_width_left = 3
	style.set_content_margin_all(15)
	card.add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new()
	card.add_child(column)
	column.add_child(title)
	column.add_child(detail)
	title.add_theme_color_override("font_color",Color("f7c582"))
	title.add_theme_font_size_override("font_size",17)
	detail.add_theme_font_size_override("font_size",19)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.hide()
	hide()

func mount(wing, lab):
	door.name = "Block03"
	door.position = Vector3(-4.46,1.17,-27)
	wing.body.add_child(door)
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	hit.shape.size = Vector3(1.68,2.34,.12)
	door.add_child(hit)
	wing.prop(door,Vector3.ZERO,hit.shape.size,Color("263635"))
	wing.prop(door,Vector3(0,0,.065),Vector3(1.54,2.21,.025),Color("53635b"))
	for y in [-.91,-.77,.91]:
		wing.prop(door,Vector3(0,y,.09),Vector3(1.6,.068,.04),Color("212729"))
	for x in [-.69,.69]:
		wing.prop(door,Vector3(x,0,.086),Vector3(.046,2.1,.04),Color("323732"))
	wing.prop(door,Vector3(0,.15,.1),Vector3(.59,.87,.09),Color("171d1f"))
	for i in 10:
		var x := 0.0 if i==9 else (i%3-1)*.14
		var p := Vector3(x,.23-floorf(i/3.0)*.13,.16)
		wing.prop(door,p,Vector3(.105,.093,.045),Color("706859"))
		var digit := Label3D.new()
		digit.text = str((i+1)%10)
		digit.position = p+Vector3.BACK*.024
		digit.pixel_size = .0018
		digit.outline_size = 0
		door.add_child(digit)
	readout.position = Vector3(0,.44,.155)
	readout.pixel_size = .0024
	readout.modulate = Color("ffae56")
	readout.text = "–   –   –   –"
	door.add_child(readout)
	wing.lamp(Vector3(-4.46,2.2,-26.2),Color("ffb977"),2.6,2.6)
	motor = lab.sound(door.position,"steel")
	switch = lab.sound(door.position,"switch")
	relay = lab.sound(door.position,"relay")
	var lock = lab.target(door.position+Vector3.BACK*.13,Vector3(1.64,2.3,.28),"Code invoeren")
	lock.use = func(): begin()
	return lock

func message(heading:String,body:String):
	title.text = heading
	detail.text = body
	card.show()
	time_left = 5.0

func collect(id:int):
	if opened: return
	if id not in found: found.append(id)
	var r = NOTES[id]
	message("%s     /     %s      •      CIJFER  %s" % [r[0],r[1].to_upper(),r[2]],r[3])

func begin():
	if typing:
		cancel()
		return
	switch.play()
	if found.size()<NOTES.size():
		message("BLOK 03     /     VERGRENDELD","Onderzoek "+next_hint()+". Elk spoor geeft een cijfer voor de deur.")
		return
	typing = true
	entry = ""
	refresh()

func next_hint()->String:
	for i in [TAPE,FILE,METERS,GLASS]:
		if i not in found: return HINTS[i]
	return "de deur links van het raam"

func refresh():
	readout.text = "  ".join(entry.rpad(4,"–").split(""))
	message("BLOK 03     /     "+readout.text,"Typ de cijfers van vroeg naar laat.     Backspace  ·  Wis      E  ·  Sluit")

func cancel():
	typing = false
	time_left = 0
	readout.text = "–   –   –   –"

func _unhandled_key_input(e:InputEvent):
	if not active or not e.pressed or e.echo: return
	if e.keycode==KEY_J: journal = not journal
	if not typing: return
	if e.keycode==KEY_BACKSPACE:
		switch.play()
		entry = entry.left(-1)
		refresh()
	elif e.keycode>=KEY_0 and e.keycode<=KEY_9: digit(str(e.keycode-KEY_0))
	elif e.keycode>=KEY_KP_0 and e.keycode<=KEY_KP_9: digit(str(e.keycode-KEY_KP_0))

func digit(c:String):
	if not typing: return
	switch.play()
	entry += c
	refresh()
	if entry.length()<4: return
	var code := ""
	for r in NOTES: code += r[2]
	if entry!=code:
		relay.play()
		entry = ""
		readout.text = "×   ×   ×   ×"
		message("CODE ONJUIST","Probeer opnieuw. Begin bij het vroegste tijdstip.")
		return
	opened = true
	typing = false
	journal = false
	time_left = 0
	readout.text = "OPEN"
	readout.modulate = Color("99ffc4")
	motor.play()
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(door,"position:x",-2.73,1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func update_hud(in_lab:bool,at_lock:bool):
	active = in_lab and not opened
	if typing and (not active or not at_lock): cancel()
	visible = active
	if not active: return
	detail.custom_minimum_size.x = minf(750,get_viewport().get_visible_rect().size.x-90)
	status.text = "BLOK 03     /     %d VAN 4 SPOREN       [J]  LOGBOEK" % found.size()
	notes.visible = journal or typing
	if notes.visible:
		notes.text = ""
		for i in found:
			var r = NOTES[i]
			notes.text += "%s     %s     /     %s\n"%[r[0],r[1],r[2]]
		if not typing: notes.text += "\nOnderzoek "+next_hint()+"."
	time_left -= get_process_delta_time() if not Engine.is_in_physics_frame() else get_physics_process_delta_time()
	card.visible = typing or time_left>0
