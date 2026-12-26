shader_type spatial;

uniform sampler2D tissue : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float elapsed;
uniform vec3 eye;
varying float cup;
varying float depth;

// Feed the curled tip out first. The base stays in a narrow channel until it
// clears the teeth, then the bend travels outwards along the exposed muscle.
vec3 spine(float u, float age, vec4 arm) {
	float side = arm.x;
	float row = arm.y;
	float phase = arm.w * 13.0;
	vec3 root = vec3(side * 0.019, -0.127 + 0.037 * row, 0.15);
	vec3 gate = root + vec3(side * 0.003, 0.0, 0.112);
	if (u <= 0.18) {
		return mix(root, gate, u / 0.18);
	}
	float v = (u - 0.18) / 0.82;
	float wave = 4.7 * age + phase;
	float distal = smoothstep(0.4, 1.0, v);
	float bend = smoothstep(0.0, 0.64, v) * sin(7.7 * v - age * 7.0 + phase);
	float sweep = 0.05 * sin(phase + 2.0);
	vec3 tip = eye + vec3(side * (0.118 + sweep + 0.024 * cos(wave)),
		0.085 * row + 0.031 * sin(wave * 1.24), -0.128 + 0.025 * cos(wave * 1.3));
	vec3 first = gate + vec3(0.005 * side, 0.0, 0.108);
	vec3 second = vec3(side * (0.355 - sweep + 0.053 * cos(wave)),
		-0.071 + row * (0.248 + side * 0.048) + 0.067 * sin(wave), 0.394);
	vec3 p = mix(mix(gate, first, v), mix(first, second, v), v);
	vec3 q = mix(mix(first, second, v), mix(second, tip, v), v);
	vec3 centre = mix(p, q, v);
	centre.xy += vec2(side * 0.020, 0.028) * bend;
	// The last section hooks inward independently instead of moving in lockstep.
	float curl = 9.5 * v + phase - age * 4.1;
	centre.xy += distal * vec2(side * 0.026 * cos(curl), 0.03 * sin(curl));
	return centre;
}

void vertex() {
	vec4 arm = INSTANCE_CUSTOM;
	float age = max(elapsed - arm.w, 0.0);
	float growth = smoothstep(0.0, 1.0, age / arm.z);
	float along = UV.y / 3.2;
	float u = along + growth - 1.0;
	vec3 centre = spine(max(u, 0.0), age, arm);
	vec3 tangent = normalize(spine(u + 0.003, age, arm) - spine(u - 0.003, age, arm));
	vec3 plane = normalize(vec3(-arm.x, -0.65 * arm.y, 0.0));
	vec3 across = normalize(cross(tangent, plane));
	vec3 inside = cross(across, tangent);
	float twist = 1.13 * sin(4.5 * u - 2.8 * age + arm.w * 17.0) + arm.y * 0.72;
	mat3 frame = mat3(inside * cos(twist) + across * sin(twist),
		across * cos(twist) - inside * sin(twist), tangent);
	float girth = mix(0.027, 0.018 + 0.003 * arm.x * arm.y, abs(arm.y));
	float pulse = 1.0 + 0.047 * sin(27.0 * u - 8.0 * age) + 0.022 * cos(74.0 * along);
	float radius = girth * pulse * (1.0 - 0.74 * pow(along, 1.85));
	radius *= mix(0.79, 1.12, smoothstep(0.16, 0.44, u));
	radius *= (1.0 - smoothstep(0.91, 1.0, along)) * smoothstep(0.0, 0.085, u);
	vec2 radial = (VERTEX.xy + vec2(0.0, 0.127)) / 0.018;
	VERTEX = centre + frame * vec3(radial * radius, 0.0);
	NORMAL = normalize(frame * NORMAL);
	cup = 1.0 - COLOR.a;
	depth = smoothstep(0.09, 0.28, u);
	UV.y += arm.w * 2.0;
}

void fragment() {
	vec3 skin = texture(tissue, UV).rgb;
	vec3 color = mix(skin * vec3(0.93, 0.86, 0.58),
		vec3(0.275, 0.102, 0.064) * (0.25 + 2.0 * skin.r), cup);
	ALBEDO = color * COLOR.rgb * mix(0.14, 1.0, depth);
	ROUGHNESS = 0.22 + 0.14 * skin.r + 0.055 * cup;
	SPECULAR = 0.42 * depth;
	float height = dot(skin, vec3(0.52, 0.33, 0.15));
	vec3 r1 = cross(dFdy(VERTEX), NORMAL);
	vec3 r2 = cross(NORMAL, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), r1);
	NORMAL = normalize(NORMAL - 0.00052 * sign(det) *
		(dFdx(height)*r1 + dFdy(height)*r2) / max(1e-10, abs(det)));
}
