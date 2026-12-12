shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Conifer branch cards: alpha-cut needles, snow settling on upward faces, wind sway, translucency.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float snow = 0.55;
uniform vec3 snow_color : source_color = vec3(0.86, 0.9, 0.98);
uniform float wind = 0.6;
uniform float cutoff = 0.42;

varying vec3 wnrm;
varying float hgt;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float sway = sin(TIME * 1.3 + origin.x * 0.21 + origin.z * 0.17) * 0.5 + sin(TIME * 2.7 + wp.y * 0.5) * 0.25;
	// COLOR.r = distance along branch (0 trunk, 1 tip): tips move most
	VERTEX.xz += sway * wind * COLOR.r * 0.08 * vec2(1.0, 0.6);
	VERTEX.y += sin(TIME * 3.1 + wp.x) * wind * COLOR.r * 0.03;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	hgt = COLOR.g;
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	vec3 base = t.rgb * tint * (0.65 + 0.35 * hgt);
	// snow sits on the upper side, broken up per needle by hash noise
	float n = hash(floor(UV * 90.0));
	float up = FRONT_FACING ? wnrm.y : -wnrm.y;
	float s = smoothstep(0.15, 0.6, up) * smoothstep(0.25, 0.75, n + snow * 0.6) * snow;
	ALBEDO = mix(base, snow_color, s);
	ROUGHNESS = mix(0.75, 0.55, s);
	SPECULAR = 0.35;
	BACKLIGHT = vec3(0.12, 0.2, 0.1) * (1.0 - s);
	AO = 0.6 + 0.4 * hgt;
	AO_LIGHT_AFFECT = 0.5;
}
