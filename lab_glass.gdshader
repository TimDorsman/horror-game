shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D film : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 dist = abs(UV-0.5);
	float rim = smoothstep(0.34,0.52,max(dist.x,dist.y));
	float dust = texture(film,UV * vec2(2.4,1.1)).r;
	float trail = texture(film,UV * vec2(5.4,0.42)).g;
	float deposit = smoothstep(0.44,0.82,dust*0.6+trail*0.8);
	ALBEDO = vec3(0.125,0.19,0.16) + vec3(0.21,0.19,0.16)*deposit;
	ROUGHNESS = 0.12+0.52*deposit;
	ALPHA = 0.085 + deposit*0.22 + rim*(0.14+deposit*0.44);
}
