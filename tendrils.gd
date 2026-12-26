extends MultiMeshInstance3D

# Side, mouth row, time to reach full extension, onset after the jaw opens.
# The same onset drives the mesh and the spatial cue.
const REACHES := [
	Vector4(-1, 0, 0.63, 0.00),
	Vector4(1, 1, 0.70, 0.09),
	Vector4(1, -1, 0.54, 0.24),
	Vector4(-1, 1, 0.76, 0.39),
	Vector4(1, 0, 0.58, 0.48),
	Vector4(-1, -1, 0.71, 0.65),
]
const SIDES := 24
const RINGS := 96
const CUP_SIDES := 12
static var skin: ArrayMesh
var slurps: Array[AudioStreamPlayer3D] = []
var muscle := ShaderMaterial.new()


func _ready() -> void:
	add_to_group(&"rt_dynamic")
	if not skin:
		skin = build_skin()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = skin
	multimesh.instance_count = REACHES.size()
	multimesh.visible_instance_count = 0
	# Include the displacement in the vertex shader in the culling bounds.
	multimesh.custom_aabb = AABB(Vector3(-0.5, -0.5, 0), Vector3(1, 1, 0.85))
	muscle.shader = preload("res://tendrils.gdshader")
	muscle.set_shader_parameter("tissue", preload("res://caretaker_tissue.png"))
	material_override = muscle
	for i in REACHES.size():
		var reach: Vector4 = REACHES[i]
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(reach.x, reach.y, reach.z, reach.w))
		var sound := preload("res://encounter_audio.gd").source(self, "wet")
		sound.position = Vector3(reach.x * 0.02, -0.13 + reach.y * 0.037, 0.2)
		sound.pitch_scale = 0.54 / reach.z
		slurps.append(sound)
	hide()


func reset() -> void:
	hide()
	multimesh.visible_instance_count = 0
	for sound in slurps:
		sound.stop()


func writhe(t: float, eye: Vector3) -> void:
	show()
	muscle.set_shader_parameter("elapsed", t)
	muscle.set_shader_parameter("eye", eye)
	var count := multimesh.visible_instance_count
	while count < REACHES.size() and t >= REACHES[count].w:
		slurps[count].play()
		count += 1
	multimesh.visible_instance_count = count


static func stitch(tool: SurfaceTool, start: int, sides: int) -> void:
	for j in sides:
		var a := start + j
		var b := a + 1
		for idx in [a, a+sides+1, b, b, a+sides+1, b+sides+1]:
			tool.add_index(idx)


# Keep the undeformed mesh inside the throat for renderers which use the
# CPU geometry for their shadow rays. UV.y stores the longitudinal coordinate.
static func rest_point(p: Vector3) -> Vector3:
	return Vector3(0.018 * p.x, -0.127 + 0.018 * p.y, 0.12 + 0.1 * p.z)


# One straight arm shared by all floors, including each suction cup.
static func build_skin() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RINGS + 1:
		var u := float(i) / RINGS
		for j in SIDES + 1:
			var a := TAU * j / SIDES
			var ridge := 0.047 * sin(7 * a + 3 * u) + 0.026 * sin(11 * a - 7 * u)
			var radial := Vector3(cos(a), sin(a), 0)
			tool.set_normal(radial)
			tool.set_uv(Vector2(float(j) / SIDES, 3.2 * u))
			var belly := smoothstep(-0.1, 1.0, radial.x)
			tool.set_color(Color(0.54, 0.35, 0.5).lerp(Color(1.0, 0.84, 0.73), belly))
			tool.add_vertex(rest_point(radial * (1.0 + ridge) + Vector3.BACK * u))
		if i > 0:
			stitch(tool, (i - 1) * (SIDES + 1), SIDES)

	# Flared lips with a dark recessed centre. Stagger the two rows and
	# reduce the spacing toward the finer end of the arm.
	var start := (RINGS + 1) * (SIDES + 1)
	for i in 34:
		var fraction := i / 33.0
		var u := 0.12 + 0.79 * (1.35 * fraction - 0.35 * fraction * fraction)
		var a := (0.44 if i % 2 else -0.44) + 0.04 * sin(i * 7.3)
		var outward := Vector3(cos(a), sin(a), 0)
		var across := Vector3(-sin(a), cos(a), 0)
		var scale_z := 0.039 * (1.0 - 0.69 * u)
		# Radius, height, normal angle, pigmentation.
		var profile := [
			Vector4(0.46, 0.78, 1.32, 0.34), Vector4(0.31, 1.08, 1.05, 0.61),
			Vector4(0.26, 1.17, 0.42, 0.93), Vector4(0.18, 1.16, -0.5, 0.85),
			Vector4(0.13, 1.04, -1.42, 0.23), Vector4(0, 1.01, 0, 0.06),
		]
		for k in profile.size():
			var ring: Vector4 = profile[k]
			for j in CUP_SIDES + 1:
				var b := TAU * j / CUP_SIDES
				var side := across * cos(b)
				var along := Vector3.BACK * sin(b)
				var lip := 1.0 + 0.087 * sin(3 * b + i) + 0.11 * sin(2.6 * i)
				var p := outward * ring.y + (side + along * scale_z) * ring.x * lip
				tool.set_normal(outward * cos(ring.z) + (side + along) * sin(ring.z))
				tool.set_color(Color(ring.w, ring.w, ring.w, 0))
				tool.set_uv(Vector2(a / TAU + 0.05 * cos(b), (u + p.z) * 3.2))
				tool.add_vertex(rest_point(p + Vector3.BACK * u))
			if k > 0:
				stitch(tool, start - CUP_SIDES - 1, CUP_SIDES)
			start += CUP_SIDES + 1
	return tool.commit()
