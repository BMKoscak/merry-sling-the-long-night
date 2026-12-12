shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
// Overlay that draws spreading cracks as a block takes damage (instance uniform `damage` 0..1).

instance uniform float damage = 0.0;
instance uniform float seed = 0.0;
uniform vec3 crack_color : source_color = vec3(0.02, 0.015, 0.01);
uniform vec3 glow_color : source_color = vec3(0.0);

varying vec3 opos;
varying vec3 onrm;

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float voronoi_edge(vec2 x) {
	vec2 n = floor(x), f = fract(x);
	vec2 mg, mr; float md = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j));
		vec2 o = hash2(n + g);
		vec2 r = g + o - f;
		float d = dot(r, r);
		if (d < md) { md = d; mr = r; mg = g; }
	}
	md = 8.0;
	for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
		vec2 g = mg + vec2(float(i), float(j));
		vec2 o = hash2(n + g);
		vec2 r = g + o - f;
		if (dot(mr - r, mr - r) > 0.00001) md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
	}
	return md;
}

void fragment() {
	if (damage < 0.05) discard;
	vec3 a = abs(onrm);
	vec2 uv = a.x > a.y && a.x > a.z ? opos.zy : (a.y > a.z ? opos.xz : opos.xy);
	uv = uv * 2.2 + seed * 13.0;
	float e = voronoi_edge(uv);
	float width = 0.015 + damage * 0.05;
	// cracks spread outward from a seed point as damage rises
	float reach = length(fract(uv * 0.15) - 0.5);
	float mask = smoothstep(width, width * 0.4, e) * step(reach, damage * 0.9 + 0.1);
	if (mask < 0.05) discard;
	ALBEDO = crack_color + glow_color * mask;
	ALPHA = mask * 0.9;
}
