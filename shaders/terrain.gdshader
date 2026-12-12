shader_type spatial;
// Snow + rock terrain blended by slope and height, triplanar on steep faces, with
// a glittering snow sparkle and wind-swept detail.

uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_rough : hint_roughness_g, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_rough : hint_roughness_g, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float snow_scale = 0.12;
uniform float rock_scale = 0.05;
uniform float slope_start = 0.62;
uniform float slope_end = 0.78;
uniform vec3 snow_tint : source_color = vec3(0.92, 0.95, 1.0);
uniform vec3 rock_tint : source_color = vec3(0.6, 0.62, 0.68);
uniform float sparkle = 1.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec4 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec3 w = pow(abs(wnrm), vec3(6.0));
	w /= (w.x + w.y + w.z);
	float slope = wnrm.y;
	// break up the slope line with large-scale noise from the rock albedo
	float breakup = texture(rock_albedo, wpos.xz * 0.006).r;
	float snow_amt = smoothstep(slope_start, slope_end, slope + (breakup - 0.5) * 0.25);

	vec2 suv = wpos.xz * snow_scale;
	vec3 s_alb = texture(snow_albedo, suv).rgb * snow_tint;
	// second octave kills tiling
	s_alb = mix(s_alb, texture(snow_albedo, suv * 0.23).rgb * snow_tint, 0.5);
	// lift the dark tracks baked into the scan so the snowfield reads clean
	s_alb = mix(s_alb, snow_tint * 0.82, 0.45);
	vec3 s_nrm = texture(snow_normal, suv).rgb;
	float s_r = texture(snow_rough, suv).g;

	vec3 rp = wpos * rock_scale;
	vec3 r_alb = tri(rock_albedo, rp, w).rgb * rock_tint;
	vec3 r_nrm = tri(rock_normal, rp, w).rgb;
	float r_r = tri(rock_rough, rp, w).g;

	ALBEDO = mix(r_alb, s_alb, snow_amt);
	NORMAL_MAP = mix(r_nrm, s_nrm, snow_amt);
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = mix(r_r, s_r * 0.85, snow_amt);
	SPECULAR = mix(0.4, 0.55, snow_amt);
	// snow sparkle: tiny view-dependent glints
	vec2 cell = floor(wpos.xz * 22.0);
	float h = hash(cell);
	vec3 v = normalize(VIEW);
	float glint = step(0.985, h) * pow(max(0.0, sin(dot(v, vec3(h * 40.0, 7.0, h * 13.0)) * 6.0)), 16.0);
	EMISSION = vec3(0.7, 0.85, 1.0) * glint * snow_amt * sparkle * 0.8;
	// sub-surface feel for snow
	SSS_STRENGTH = snow_amt * 0.3;
}
