shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

void fragment() {
	vec2 d = abs(UV*2.0-1.0);
	float r = length(max(d-vec2(0.39),vec2(0.0)));
	ALBEDO = vec3(0.003,0.004,0.005);
	ALPHA = (1.0 - smoothstep(0.0,0.61,r))*0.64;
}
