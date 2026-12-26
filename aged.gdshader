shader_type spatial;
render_mode world_vertex_coords;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float metal;
uniform float glow;
varying vec3 pos;
varying vec3 axis;
void vertex(){
	pos = VERTEX;
	axis = abs(normalize(NORMAL));
}
void fragment(){
	vec2 uv = axis.y > 0.7 ? pos.xz : vec2(pos.x + pos.z, pos.y);
	float damp = texture(grain, uv * vec2(0.13,0.07)).r;
	float grit = texture(grain, uv * 1.8).r;
	vec3 paint = pow(COLOR.rgb, vec3(2.1));
	ALBEDO = paint * (0.55 + damp * 0.56 + grit * 0.32) * mix(0.49,1.0,smoothstep(0.25,0.38,damp+0.08*grit));
	ROUGHNESS = axis.y > 0.7 ? 0.22 + 0.5*damp : 0.74;
	METALLIC = metal * 0.55;
	EMISSION = glow * paint * 3.2;
}

