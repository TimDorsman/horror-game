shader_type spatial;
render_mode world_vertex_coords;

// Both ceiling fixtures share one surface in the imported hallway.
uniform float near_power = 1.0;
uniform float far_power = 1.0;
varying float world_z;
void vertex() {
	world_z = VERTEX.z;
}
void fragment() {
	ALBEDO = vec3(0.16);
	EMISSION = vec3(0.71, 1.0, 0.84) * (world_z > -11.0 ? near_power : far_power);
}
