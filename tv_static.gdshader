shader_type spatial;

float noise_at(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec2 cell = UV * vec2(192.0, 122.0);
	float frame = floor(TIME * 30.0);
	float snow = noise_at(vec3(floor(cell), frame));
	float row = noise_at(vec3(0.0, floor(cell.y), frame));
	// Fade the scanlines before they alias at a distance.
	float lines = 1.0 - 0.18 * cos(TAU * cell.y) * (1.0 - smoothstep(0.2, 0.5, fwidth(cell.y)));
	vec2 edge = UV * 2.0 - 1.0;
	float glass = 1.0 - 0.22 * dot(edge, edge);
	ALBEDO = vec3(0.01);
	EMISSION = vec3(0.77, 0.9, 1.0) * (0.008 + 1.65 * snow * snow) * (0.75 + 0.5 * row) * lines * glass;
}
