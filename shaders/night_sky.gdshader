shader_type sky;
// Procedural night sky: deep gradient, crisp twinkling stars, a faint galactic band,
// and the HDRI reduced to soft moonlit cloud cover.

uniform sampler2D panorama : source_color, filter_linear;
uniform float energy = 0.35;
uniform vec3 tint : source_color = vec3(0.55, 0.7, 1.0);
uniform vec3 zenith : source_color = vec3(0.004, 0.008, 0.025);
uniform vec3 horizon : source_color = vec3(0.03, 0.055, 0.12);
uniform float cloud_amount = 0.35;
uniform float star_density = 1.0;

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

float stars(vec3 dir, float scale, float thresh) {
	vec3 p = dir * scale;
	vec3 cell = floor(p);
	vec3 h = hash3(cell);
	vec3 center = cell + h;
	float d = length(p - center);
	float on = step(thresh, h.x);
	return on * smoothstep(0.12, 0.0, d) * (0.4 + h.y * 0.6);
}

void sky() {
	vec3 dir = EYEDIR;
	float h = clamp(dir.y, -0.2, 1.0);
	vec3 col = mix(horizon, zenith, pow(smoothstep(-0.05, 0.6, h), 0.7));
	// galactic band
	float band = exp(-pow(dot(dir, normalize(vec3(0.4, 0.5, -0.75))) * 3.2, 2.0));
	col += vec3(0.03, 0.035, 0.06) * band * smoothstep(0.0, 0.3, h);
	// stars, more of them inside the band
	float tw = 0.75 + 0.25 * sin(TIME * 2.3 + dot(floor(dir * 300.0), vec3(1.7, 9.2, 3.1)));
	float s = stars(dir, 260.0, 0.93 - band * 0.05) + stars(dir, 520.0, 0.96) * 0.6 + stars(dir, 90.0, 0.985) * 2.0;
	col += vec3(0.85, 0.9, 1.0) * s * tw * star_density * smoothstep(0.0, 0.15, h);
	// HDRI as soft, desaturated cloud light
	vec3 c = texture(panorama, SKY_COORDS).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	col += vec3(l) * tint * cloud_amount * smoothstep(-0.05, 0.2, h);
	COLOR = col * energy * 1.8;
}
