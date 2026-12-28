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
	// Three uneven finger trails in the dirt on the observation pane.
	float mark = 0.0;
	for(int i=0;i<3;i++){
		float t = float(i);
		float y = (UV.y-0.31+sin(2.1*t)*0.024)/(0.27+t*0.024);
		float x = UV.x-0.342-0.012*t-0.018*y*y+0.0016*sin(y*13.0);
		float w = (0.0044-0.002*y)+(dust-0.5)*0.003;
		mark = max(mark, (1.0-smoothstep(w*0.58,w,abs(x)))*smoothstep(-0.02,0.02,y)*(1.0-smoothstep(0.61,1.0,y)));
	}
	mark *= clamp(dust+0.45,0.0,1.0);
	ALBEDO = mix(ALBEDO,vec3(0.31,0.036,0.012),mark);
	ALPHA = mix(ALPHA,0.96,mark);
}
