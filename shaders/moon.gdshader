shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// Procedural moon disc with maria and a soft halo, billboarded by the script.

uniform vec3 tint : source_color = vec3(0.85, 0.9, 1.0);
uniform float energy = 3.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.743); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.1; a *= 0.5; } return v; }

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float disc = smoothstep(0.42, 0.40, r);
	float maria = fbm(uv * 3.5 + 2.0);
	float shade = mix(0.72, 1.0, smoothstep(0.45, 0.65, maria));
	float limb = sqrt(max(0.0, 1.0 - pow(r / 0.41, 2.0)));
	vec3 moon = tint * shade * (0.55 + 0.45 * limb) * disc;
	float halo = exp(-max(r - 0.38, 0.0) * 7.0) * (1.0 - disc) * 0.35;
	ALBEDO = (moon + tint * halo) * energy;
}
