shader_type spatial;

uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform sampler2D pits : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D corrosion : repeat_enable, filter_linear_mipmap;
uniform bool batched;
uniform vec3 color;
uniform float metal;
uniform float rough;
varying vec3 coord;
varying vec3 axis;
varying vec3 paint;

void vertex() {
	coord = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	axis = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL));
	paint = batched ? COLOR.rgb : color;
}

void fragment() {
	vec2 st = axis.y > 0.7 ? coord.xz : vec2(coord.x + coord.z,coord.y);
	vec3 chip = texture(patina,st*0.68).rgb;
	vec3 rust = texture(corrosion,st*0.52).rgb;
	float dirt = texture(corrosion,st*2.7).g;
	float edge = batched ? smoothstep(0.478,0.5,max(abs(UV.x-0.5),abs(UV.y-0.5))) : 0.0;
	float scratch = smoothstep(0.11,0.27,chip.r-chip.g) + edge*smoothstep(0.35,0.59,dirt);
	vec3 base = OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
	vec3 oxide = OUTPUT_IS_SRGB ? rust : pow(rust,vec3(2.2));
	// Discoloured enamel on the worktops and equipment housings.
	float mottling = smoothstep(0.13,0.41,rust.g+0.12*dirt);
	float wear = (0.36+chip.g*1.15+dirt*0.46) * mix(0.53,1.08,mottling);
	ALBEDO = mix(base*wear,oxide,clamp(scratch,0.,0.9));
	NORMAL_MAP = texture(pits, st*0.68).rgb;
	NORMAL_MAP_DEPTH = 0.5;
	METALLIC = metal;
	ROUGHNESS = clamp(rough+0.4*(rust.g-0.32)+scratch*0.2,0.12,0.93);
	SPECULAR = 0.47;
}
