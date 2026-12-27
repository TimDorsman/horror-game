shader_type spatial;
render_mode cull_disabled;
uniform sampler2D dirt : repeat_enable, filter_linear_mipmap;
uniform int kind;
varying float seed;

void vertex() {
	seed = fract(MODEL_MATRIX[3].x*17.53);
}

float box(vec2 p, vec2 size) {
	vec2 d = abs(p)-size;
	return 1.0-smoothstep(0.0,0.006,max(d.x,d.y));
}

void fragment() {
	vec2 p = UV - 0.5;
	float stain = texture(dirt,UV*0.32 + seed).g;
	float grain = texture(dirt,UV*1.8).r;
	vec3 ink = vec3(0.06,0.046,0.035);
	vec3 c = vec3(0.91,0.843,0.68)*(0.65+0.52*stain+0.2*grain);
	if(kind == 0) {
		// Pressure gauge. The zero and redline span the travel of the needle.
		float r = length(p);
		float a = atan(p.x,-p.y);
		float graduations = abs(fract(a*13.0+0.5)-0.5);
		float major = abs(fract(a*2.6+0.5)-0.5);
		float mark = max(1.0-smoothstep(0.045,0.1,graduations),
				1.0-smoothstep(0.018,0.038,major));
		float ticks = (major<0.043 ? 0.31 : 0.372);
		if (abs(a)<1.56 && r>ticks && r<0.428) c = mix(c,ink,mark);
		if (abs(a)<1.56 && r>0.42 && r<0.433) c = ink;
		if (a>0.97 && a<1.56 && r>0.433 && r<0.463) c=vec3(0.65,0.06,0.03);
		c *= 1.0-0.62*smoothstep(0.39,0.5,r);
		if (r>0.495) discard;
	} else if (kind == 1) {
		// Carbon copy with uneven line lengths, a report number and red stamp.
		float row = floor(UV.y*42.);
		float width = 0.52 + fract(sin(row*227.0+seed)*1337.)*0.3;
		float line = step(fract(UV.y*42.),0.38)*step(UV.x,width+0.09);
		float letters = step(0.2,fract(UV.x*77.+sin(row)));
		if (row>7. && row<34. && mod(row,8.)>0.5 && UV.x>0.09) c *= 1.-0.68*line*letters;
		c = mix(c,ink,box(p+vec2(0.17,0.395),vec2(0.22,0.018)));
		c *= 1.0-0.72*box(p+vec2(0.,0.35),vec2(0.41,0.004));
		vec2 q = mat2(vec2(0.97,-0.23),vec2(0.23,0.97)) * (p-vec2(0.18,0.28));
		float stamp = box(q,vec2(0.17,0.046))-box(q,vec2(0.155,0.031));
		c = mix(c,vec3(0.46,0.12,0.04),stamp);
	} else {
		// Separate worn heel and sole. Let missing tread expose the tiles.
		float toe = length((p+vec2(0.,0.152))*vec2(2.22,3.14));
		float heel = length((p-vec2(0.01,0.321))*vec2(2.86,6.21));
		if (min(toe,heel)>0.84+stain*0.3 || grain<0.31 || fract(18.*p.y+abs(p.x)*1.5)<0.14) discard;
		c = vec3(0.28,0.075,0.041)*(0.45+stain);
	}
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
	ROUGHNESS = kind==2 ? 0.21 : 0.67;
}
