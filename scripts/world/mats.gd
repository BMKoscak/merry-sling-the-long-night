class_name Mats
extends RefCounted
## Shared PBR materials built from the CC0 Poly Haven texture sets.

static var _cache := {}

static func tex(set_name: String, map: String) -> Texture2D:
	var p := "res://assets/textures/%s/%s_%s.jpg" % [set_name, set_name, map]
	return load(p) if ResourceLoader.exists(p) else null

static func pbr(set_name: String, scale := 1.0, tint := Color.WHITE, triplanar := true) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [set_name, scale, tint, triplanar]
	if _cache.has(key): return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(set_name, "diff")
	m.albedo_color = tint
	var n := tex(set_name, "nor_gl")
	if n:
		m.normal_enabled = true; m.normal_texture = n; m.normal_scale = 1.0
	var arm := tex(set_name, "arm")
	if arm:
		m.roughness_texture = arm; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.ao_enabled = true; m.ao_texture = arm; m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.4
	else:
		var r := tex(set_name, "rough")
		if r: m.roughness_texture = r
	m.roughness = 1.0
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_triplanar_sharpness = 4.0
		m.uv1_scale = Vector3.ONE * scale
	else:
		m.uv1_scale = Vector3(scale, scale, 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m

static func block(kind: String) -> Material:
	match kind:
		"wood": return pbr("weathered_planks", 0.45, Color(1.0, 0.92, 0.85))
		"stone": return pbr("castle_brick_07", 0.32, Color(0.85, 0.87, 0.92))
		"ice": return ice()
		"frozen": return frozen()
		"dark_wood": return pbr("brown_planks_04", 0.5, Color(0.7, 0.6, 0.55))
	return pbr("weathered_planks", 0.5)

static func ice() -> Material:
	if _cache.has("ice"): return _cache.ice
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.84, 0.98, 0.62)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.metallic_specular = 0.9
	m.roughness = 0.06
	m.clearcoat_enabled = true; m.clearcoat = 1.0; m.clearcoat_roughness = 0.02
	m.rim_enabled = true; m.rim = 0.6; m.rim_tint = 0.2
	m.emission_enabled = true; m.emission = Color(0.12, 0.35, 0.55); m.emission_energy_multiplier = 0.35
	var n := tex("rock_face_03", "nor_gl")
	if n:
		m.normal_enabled = true; m.normal_texture = n; m.normal_scale = 0.35
		m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * 0.4
	m.refraction_enabled = true; m.refraction_scale = 0.04
	_cache.ice = m
	return m

static func frozen() -> Material:
	if _cache.has("frozen"): return _cache.frozen
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.8, 0.93, 1.0)
	m.roughness = 0.1
	m.clearcoat_enabled = true; m.clearcoat = 1.0
	m.emission_enabled = true; m.emission = Color(0.35, 0.7, 1.0); m.emission_energy_multiplier = 1.2
	m.rim_enabled = true; m.rim = 1.0
	_cache.frozen = m
	return m

static func emissive(c: Color, energy := 4.0) -> StandardMaterial3D:
	var key := "em|%s|%s" % [c, energy]
	if _cache.has(key): return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cache[key] = m
	return m

static func soft_particle(c: Color, energy := 1.0, additive := false) -> StandardMaterial3D:
	var key := "sp|%s|%s|%s" % [c, energy, additive]
	if _cache.has(key): return _cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy, c.a)
	m.albedo_texture = radial_texture()
	m.proximity_fade_enabled = true; m.proximity_fade_distance = 0.6
	_cache[key] = m
	return m

static func radial_texture() -> Texture2D:
	if _cache.has("radial"): return _cache.radial
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.55))
	var t := GradientTexture2D.new()
	t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	t.width = 64; t.height = 64
	_cache.radial = t
	return t
