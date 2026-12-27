shader_type spatial;

uniform sampler2D finish : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt : repeat_enable, filter_linear_mipmap;
uniform vec2 repeats;
uniform int surface;
uniform vec3 dye;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 st = UV * repeats;
	vec3 color = texture(finish, st).rgb;
	vec3 props = texture(arm, st).rgb;
	vec3 n = texture(relief, st).rgb;
	float depth = min(UV.y,1.0-UV.y) * repeats.y;
	float stain = texture(dirt, st * vec2(0.61,0.27)).g;
	float fine = texture(dirt, st * 2.8).r;
	float cavity = 0.6 + 0.4 * smoothstep(0.0,0.1,depth);
	float wear = smoothstep(0.08,0.4,stain*0.7+fine*0.3);
	float wet = 0.0;
	if (surface == 0) {
		// Irregular puddles between the ceramic joints.
		float pool = texture(dirt, world.xz * 0.19).r;
		wet = smoothstep(0.47,0.56, pool + fine*0.14) * props.r;
		cavity *= 0.45 + 0.55 * smoothstep(0.0,0.22,min(UV.x,1.0-UV.x)*repeats.x);
		color *= 1.0 - 0.39*wet;
	} else if (surface == 1) {
		// Desaturate the old paint, retaining the warmer exposed undercoat.
		color = mix(color, vec3(dot(color,vec3(0.3,0.55,0.15))),0.89);
		float leak = texture(dirt, st * vec2(2.0,0.19)).r;
		color *= 1.0 - smoothstep(0.34,0.64,leak) * (1.0-UV.y) * 0.78;
	} else if (surface == 2) {
		color *= 1.0 - 0.58*smoothstep(0.65,1.0,UV.y);
	}
	ALBEDO = color * dye * cavity * mix(0.51,1.04,wear);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = mix(1.05,0.48,wet);
	AO = props.r;
	ROUGHNESS = mix(clamp(props.g*(surface==2 ? 0.53 : 0.89),0.26,0.94),0.14,wet);
	METALLIC = props.b * 0.35;
}
