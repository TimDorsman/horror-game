shader_type spatial;
render_mode cull_disabled;

uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float roughness = 0.62;
uniform float relief = 0.0016;
uniform vec3 dye = vec3(1.0);
uniform float fade_color = 0.0;

void fragment() {
	vec3 texel = texture(surface, UV).rgb;
	float grain = dot(texel, vec3(0.35, 0.5, 0.15));
	ALBEDO = mix(texel, vec3(grain), fade_color) * dye * COLOR.rgb;
	ROUGHNESS = clamp(roughness + 0.16 * grain, 0.14, 1.0);
	SPECULAR = 0.45 * smoothstep(0.001, 0.041, grain);

	// Bump from the local height gradient in view space. It stays attached
	// to the leather as the jaw stretches and to the skin as the arms flex.
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 r1 = cross(dFdy(VERTEX), n);
	vec3 r2 = cross(n, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), r1);
	vec3 gradient = dFdx(grain) * r1 + dFdy(grain) * r2;
	NORMAL = normalize(n - gradient * relief * sign(det) / max(1e-10, abs(det)));
}
