shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Aurora curtains on a curved ribbon: a bright, wavy lower hem with rays fading upward,
// folds that drift sideways, and soft edges everywhere so no straight line ever shows.

uniform vec3 color_a : source_color = vec3(0.1, 1.0, 0.55);
uniform vec3 color_b : source_color = vec3(0.45, 0.25, 1.0);
uniform float intensity = 1.2;
uniform float speed = 0.02;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }

void fragment() {
	float t = TIME * speed;
	float x = UV.x * 6.0;
	// the hem of the curtain snakes up and down along the ribbon
	float hem = 0.18 + fbm(vec2(x * 0.45 + t, t * 0.7)) * 0.38 + sin(x * 1.3 + t * 4.0) * 0.05;
	float h = UV.y - hem;
	// fine vertical rays that shimmer and drift
	float rays = fbm(vec2(x * 11.0 + t * 5.0 + fbm(vec2(x * 2.0, t)) * 3.0, UV.y * 0.6 - t));
	rays = smoothstep(0.25, 0.85, rays);
	// bright soft hem, long exponential fade above it, quick soft falloff below it
	float above = exp(-max(h, 0.0) * 3.2);
	float below = smoothstep(-0.07, 0.0, h);
	float hem_glow = exp(-abs(h) * 28.0) * 0.8;
	// large folds: brightness varies slowly along the ribbon so it reads as several curtains
	float folds = smoothstep(0.25, 0.75, fbm(vec2(x * 0.35 - t * 0.6, 3.1)));
	// fade at ribbon ends and at the very top
	float edge = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x) * smoothstep(1.0, 0.7, UV.y);
	vec3 col = mix(color_a, color_b, smoothstep(0.08, 0.55, h));
	float a = below * (above * (0.25 + rays * 0.9) + hem_glow) * (0.3 + folds * 0.9) * edge;
	ALBEDO = col * a * intensity;
}
