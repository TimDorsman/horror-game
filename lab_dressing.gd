extends RefCounted

# Prop coordinates are in Floor13 space. The gallery, patient room and
# airlock share an origin so surface contacts don't shift on a new storey.
var wing
var contact := ShaderMaterial.new()
var panels := {}
var props := Node3D.new()

const FINISHES := [
	["square_tiles_03", 3.6, Vector3(1.18,1.35,1.48)],
	["peeling_painted_wall", 2.75, Vector3(1.2,1.18,1.02)],
	["grey_tiles", 1.08, Vector3(0.77,1.32,1.5)],
	["concrete_wall_007", 3.25, Vector3(0.72,0.78,0.82)]
]


func build(builder) -> void:
	wing = builder
	props.name = "LabEquipment"
	wing.body.add_child(props)
	contact.shader = preload("res://lab_contact.gdshader")
	shell()
	storage()
	benches()
	ward()
	power()
	lighting()


func panel(p: Vector3, size: Vector2, angles: Vector3, kind: int) -> void:
	var key := Vector3(size.x,size.y,kind)
	if not panels.has(key):
		var info: Array = FINISHES[kind]
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://lab_surface.gdshader")
		var base := "res://lab_assets/%s_" % info[0]
		mat.set_shader_parameter("finish",load(base+"Diffuse.jpg"))
		mat.set_shader_parameter("relief",load(base+"nor_gl.jpg"))
		mat.set_shader_parameter("arm",load(base+"arm.jpg"))
		mat.set_shader_parameter("dirt",preload("res://lab_assets/rust_coarse_01_Diffuse.jpg"))
		mat.set_shader_parameter("repeats",size/info[1])
		mat.set_shader_parameter("surface",kind)
		mat.set_shader_parameter("dye",info[2])
		var quad := QuadMesh.new()
		quad.size = size
		quad.material = mat
		panels[key] = quad
	var face := MeshInstance3D.new()
	face.mesh = panels[key]
	face.position = p
	face.rotation = angles
	props.add_child(face)


func cladding(x: float, z: float, width: float, yaw: float) -> void:
	var turn := Vector3(0,yaw,0)
	panel(Vector3(x,0.81,z),Vector2(width,1.62),turn,2)
	panel(Vector3(x,2.36,z),Vector2(width,1.48),turn,1)
	var span := Vector3(width,0.057,0.05) if absf(sin(yaw)) < 0.5 else Vector3(0.05,0.057,width)
	wing.box(Vector3(x,1.62,z),span,wing.IRON)


func shell() -> void:
	panel(Vector3(0,0.008,-25.5),Vector2(12,13),Vector3(-PI/2,0,0),0)
	panel(Vector3(0,3.094,-25.5),Vector2(12,13),Vector3(PI/2,0,0),3)
	cladding(0,-31.89,11.8,0)
	for s in [-1,1]:
		cladding(s*5.89,-25.5,12.8,-s*PI/2)
		cladding(s*3.75,-19.11,4.5,PI)
		cladding(s*1.39,-17,4,-s*PI/2)
	for segment in [[-5.65,0.7],[-2.81,1.62],[4.0,4.0]]:
		for s in [-1,1]:
			cladding(segment[0],-27+s*0.11,segment[1],PI if s < 0 else 0.0)
	for z in [-19.32,-22.75,-26.8,-30.7]:
		wing.box(Vector3(0,3.02,z),Vector3(11.76,0.15,0.16),wing.IRON)
		for s in [-1,1]:
			wing.box(Vector3(s*5.77,2.92,z),Vector3(0.26,0.3,0.2),wing.IRON)


func place(asset: String, p: Vector3, yaw := 0.0, scale := 1.0) -> Node3D:
	var scene: PackedScene = load("res://lab_assets/"+asset+".glb")
	var item := scene.instantiate() as Node3D
	item.transform = Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale),p) * item.transform
	props.add_child(item)
	return item


func shade(p: Vector3, width: float, depth: float, yaw := 0.0) -> void:
	var patch := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width,depth)
	quad.material = contact
	patch.mesh = quad
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.position = p+Vector3.UP*0.002
	patch.rotation = Vector3(-PI/2,yaw,0)
	props.add_child(patch)


func block(x: float, z: float, size: Vector3) -> void:
	wing.solid(Vector3(x,size.y/2,z),size)
	shade(Vector3(x,0.009,z),size.x+0.65,size.z+0.65)


func storage() -> void:
	# Two bays at the entrance and a matched pair behind the chair.
	for x in [-4.94,-3.79,3.54,4.69]:
		var z := -19.43 if x < 0 else -31.56
		var yaw := PI if x < 0 else 0.0
		place("steel_frame_shelves_01",Vector3(x,0.01,z),yaw,0.1)
		block(x,z,Vector3(1.08,2.12,0.49))
		place("old_military_crate",Vector3(x,0.143,z),yaw,0.96)
		if absf(x) > 4:
			for i in 3:
				var can := Vector3(x+(i-1)*0.32,0.649,z)
				place("metal_jerrycan_green",can,yaw+PI/2+0.08*i,0.88)
		else:
			place("metal_toolbox",Vector3(x-0.21,0.649,z),yaw-0.08)
			place("metal_jug",Vector3(x+0.28,0.649,z),yaw-0.34)
		place("medical_box",Vector3(x-0.18,1.155,z),yaw+0.04)
		place("metal_jug",Vector3(x+0.29,1.155,z),yaw+1.4*x)
		if x > 4 or x < -4:
			place("metal_toolbox",Vector3(x,1.662,z),yaw)
		else:
			place("old_military_crate",Vector3(x,1.662,z),yaw,0.95)
	for i in 3:
		place("old_military_crate",Vector3(-2.51,0.01+0.3*i,-19.65),PI-0.07*i)
	block(-2.51,-19.65,Vector3(0.83,0.89,0.5))
	place("metal_stool_03",Vector3(-3.52,0.01,-20.4),-0.49,0.86)
	block(-3.52,-20.4,Vector3(0.34,0.61,0.34))


func benches() -> void:
	for s in [-1,1]:
		var x: float = 3.4*s
		var z := -22.3 if s < 0 else -24.3
		shade(Vector3(x,0.009,z),3.97,1.76)
		place("vintage_microscope",Vector3(x+0.61,0.982,z+0.05),-0.6*s,1.34)
		place("medical_tape",Vector3(x+0.36,0.994,z+0.31),0.3,1.18)
		place("binder_notebook",Vector3(x+1.19,0.983,z+0.29),0.13*s)
		place("metal_jug",Vector3(x+1.4,0.98,z-0.27),0.8*s)
		shade(Vector3(x+0.61,0.98,z+0.05),0.3,0.38)
		shade(Vector3(x-0.76,0.98,z-0.1),1.42,0.73)
	place("desk_lamp_arm_01",Vector3(-1.88,0.98,-22.72),-0.93,0.91)
	place("wheelchair_01",Vector3(1.96,0.01,-20.42),-1.0)
	block(1.96,-20.42,Vector3(0.86,0.93,0.86))
	# Monitoring station beside the corridor to the treatment room.
	place("metal_office_desk",Vector3(-5.35,0.01,-24.94),PI/2)
	block(-5.35,-24.94,Vector3(0.89,0.79,1.98))
	place("vintage_radio_transceiver",Vector3(-5.47,0.799,-24.51),1.4,1.14)
	place("binder_notebook",Vector3(-5.14,0.8,-25.13),1.69)
	place("medical_box",Vector3(-5.53,0.8,-25.56),1.48)
	wing.box(Vector3(-5.76,2.025,-25.22),Vector3(0.26,0.043,0.068),wing.IRON)
	place("old_gas_mask",Vector3(-5.66,1.96,-25.22),1.57,1.04)
	place("wall_clock",Vector3(-5.88,2.36,-24.58),PI/2,1.37)


func ward() -> void:
	for p in [Vector3(-1.12,0.01,-29.97),Vector3(4.21,0.01,-28.52)]:
		place("iv_stand",p,-0.4)
		block(p.x,p.z,Vector3(0.23,1.95,0.23))
	for i in 2:
		var x := 3.44+1.51*i
		place("old_bed_frame",Vector3(x,0.011,-29.06),PI)
		block(x,-29.06,Vector3(0.9,0.75,2))
	place("metal_office_desk",Vector3(-2.63,0.01,-31.33))
	block(-2.63,-31.33,Vector3(1.97,0.79,0.91))
	place("vintage_microscope",Vector3(-2.54,0.8,-31.26),-0.51,1.3)
	place("metal_jug",Vector3(-3.28,0.8,-31.56))
	place("medical_box",Vector3(-1.99,0.8,-31.31),-0.12)
	place("medical_tape",Vector3(-2.22,0.91,-31.3))
	place("desk_lamp_arm_01",Vector3(-3.04,0.8,-31.75),0.86)
	place("metal_stool_03",Vector3(-2.42,0.01,-30.29),-0.7,0.78)
	block(-2.42,-30.29,Vector3(0.34,0.61,0.34))
	place("wheelchair_01",Vector3(-4.84,0.01,-30.99),0.65)
	block(-4.84,-30.99,Vector3(0.91,0.93,0.89))
	shade(Vector3(0,0.009,-29.63),1.53,1.53)


func power() -> void:
	# The compressor model's origin is offset from the centre of its frame.
	place("old_military_compressor",Vector3(5.74,0.014,-16.71))
	block(5.32,-20.93,Vector3(0.6,1.17,1.67))
	place("utility_box_02",Vector3(3.88,0.011,-19.37),PI)
	block(3.88,-19.37,Vector3(0.92,1.1,0.42))
	place("power_box_01",Vector3(5.81,1.75,-21.42),-PI/2)
	place("power_box_01",Vector3(5.81,1.75,-22.05),-PI/2)
	for i in 3:
		place("propane_tank",Vector3(5.49,0.01,-22.28-0.49*i),-1.7*i,1.24)
	block(5.49,-22.77,Vector3(0.39,0.69,1.38))
	place("old_gas_mask",Vector3(2.5,1.94,-19.34),PI)
	place("old_gas_mask",Vector3(2.95,1.94,-19.34),PI-0.11)
	wing.box(Vector3(2.72,2.04,-19.21),Vector3(1.13,0.09,0.21),wing.IRON)


func lighting() -> void:
	for p in [Vector3(-4.16,2.47,-31.87),Vector3(2.05,2.32,-26.87),Vector3(4.21,2.35,-19.13)]:
		var facing := PI if p.z > -20 else 0.0
		place("industrial_wall_lamp",p,facing)
		var light: OmniLight3D = wing.lamp(p+Vector3.BACK.rotated(Vector3.UP,facing)*0.33,Color("ffb365"),4.7,4.1)
		light.shadow_enabled = true
	for p in [Vector3(-3.75,2.32,-24.47),Vector3(3.65,2.62,-29.6),Vector3(0,2.7,-20.3),Vector3(2.24,2.15,-22.55),Vector3(-3.31,2.13,-20.81)]:
		wing.lamp(p,Color("badad9"),2.55,5.4)


var finishes := {}
var prints := {}


func hardware(tint: Color, metal: float, rough: float, batched := false) -> ShaderMaterial:
	var key := [tint,metal,rough,batched]
	if not finishes.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://lab_hardware.gdshader")
		mat.set_shader_parameter("patina",preload("res://lab_assets/green_metal_rust_Diffuse.jpg"))
		mat.set_shader_parameter("pits",preload("res://lab_assets/green_metal_rust_nor_gl.jpg"))
		mat.set_shader_parameter("corrosion",preload("res://lab_assets/rust_coarse_01_Diffuse.jpg"))
		mat.set_shader_parameter("color",Vector3(tint.r,tint.g,tint.b))
		mat.set_shader_parameter("metal",metal)
		mat.set_shader_parameter("rough",rough)
		mat.set_shader_parameter("batched",batched)
		finishes[key] = mat
	return finishes[key]


func printed(p: Vector3, yaw: float, kind: int) -> void:
	if not prints.has(kind):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://lab_print.gdshader")
		mat.set_shader_parameter("dirt",preload("res://lab_assets/rust_coarse_01_Diffuse.jpg"))
		mat.set_shader_parameter("kind",kind)
		var quad := QuadMesh.new()
		quad.size = [Vector2(0.274,0.274),Vector2(0.21,0.29),Vector2(0.123,0.283)][kind]
		quad.material = mat
		prints[kind] = quad
	var item := MeshInstance3D.new()
	item.mesh = prints[kind]
	item.position = p
	item.rotation = Vector3(0 if kind == 0 else -PI/2,yaw,0)
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props.add_child(item)


func upholster(swivel: Node3D) -> void:
	var model := preload("res://lab_assets/treatment_chair.glb").instantiate()
	swivel.add_child(model)
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		part.add_to_group(&"rt_dynamic")
		for i in part.mesh.get_surface_count():
			var base := part.get_active_material(i) as StandardMaterial3D
			if base.resource_name in ["Binding","Harness","Hide","Pad"]:
				var leather := base.duplicate() as StandardMaterial3D
				leather.uv1_triplanar = true
				leather.uv1_scale = Vector3.ONE*2.7
				leather.albedo_texture = preload("res://lab_assets/brown_leather_Diffuse.jpg")
				leather.albedo_color = Color({"Binding":"544b45","Hide":"88685b","Harness":"e18b4d","Pad":"fff9dc"}[base.resource_name])
				leather.normal_enabled = true
				leather.normal_texture = preload("res://lab_assets/brown_leather_nor_gl.jpg")
				leather.roughness_texture = preload("res://lab_assets/brown_leather_arm.jpg")
				leather.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				leather.roughness = 0.73
				part.set_surface_override_material(i,leather)
			else:
				part.set_surface_override_material(i,hardware(base.albedo_color,base.metallic,base.roughness))
