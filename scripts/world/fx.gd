class_name Fx
extends RefCounted
## One-shot and looping particle effects. Every effect is self-contained and frees itself when finished.

static func _particles(amount: int, lifetime: float, one_shot: bool, mat: ParticleProcessMaterial, quad: float, draw_mat: Material) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = one_shot
	p.explosiveness = 1.0 if one_shot else 0.0
	p.process_material = mat
	var q := QuadMesh.new(); q.size = Vector2(quad, quad); q.material = draw_mat
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	if one_shot:
		p.emitting = true
		p.finished.connect(p.queue_free)
	return p

static func _curve(points: Array) -> CurveTexture:
	var c := Curve.new()
	for pt in points: c.add_point(Vector2(pt[0], pt[1]))
	var t := CurveTexture.new(); t.curve = c
	return t

static func _grad(cols: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(cols.map(func(c): return c[0]))
	g.colors = PackedColorArray(cols.map(func(c): return c[1]))
	var t := GradientTexture1D.new(); t.gradient = g
	return t

## Looping fire with embers and a flickering light. `big` adds a taller column (beacons).
static func fire(pos: Vector3, size := 1.0, big := false) -> Node3D:
	var root := Node3D.new(); root.position = pos
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.25 * size
	m.direction = Vector3.UP; m.spread = 12.0
	m.initial_velocity_min = 1.0 * size; m.initial_velocity_max = 2.2 * size * (1.6 if big else 1.0)
	m.gravity = Vector3(0, 1.2, 0)
	m.scale_min = 0.6; m.scale_max = 1.2
	m.scale_curve = _curve([[0.0, 0.4], [0.25, 1.0], [1.0, 0.0]])
	m.color_ramp = _grad([[0.0, Color(1.0, 0.9, 0.6, 1)], [0.3, Color(1.0, 0.45, 0.1, 0.9)], [0.7, Color(0.7, 0.15, 0.05, 0.5)], [1.0, Color(0.1, 0.05, 0.05, 0)]])
	m.turbulence_enabled = true; m.turbulence_noise_strength = 0.6
	var flames := _particles(int(60 * size * (2 if big else 1)), 0.9, false, m, 0.9 * size, Mats.soft_particle(Color(1, 1, 1, 1), 3.0, true))
	root.add_child(flames)
	var em := ParticleProcessMaterial.new()
	em.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; em.emission_sphere_radius = 0.3 * size
	em.direction = Vector3.UP; em.spread = 25.0
	em.initial_velocity_min = 1.5; em.initial_velocity_max = 4.0 * size
	em.gravity = Vector3(0.3, 0.5, 0)
	em.turbulence_enabled = true; em.turbulence_noise_strength = 2.0
	em.color = Color(1.0, 0.55, 0.2)
	em.scale_curve = _curve([[0.0, 1.0], [1.0, 0.0]])
	root.add_child(_particles(int(24 * size), 2.5, false, em, 0.06, Mats.soft_particle(Color(1, 1, 1, 1), 6.0, true)))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.22)
	light.light_energy = 3.0 * size
	light.omni_range = 9.0 * size * (1.8 if big else 1.0)
	light.shadow_enabled = big
	light.light_volumetric_fog_energy = 2.5
	light.position.y = 0.6 * size
	light.set_script(load("res://scripts/world/flicker.gd"))
	root.add_child(light)
	return root

static func smoke_column(pos: Vector3) -> GPUParticles3D:
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP; m.spread = 8.0
	m.initial_velocity_min = 0.6; m.initial_velocity_max = 1.1
	m.gravity = Vector3(0.5, 0.15, 0)
	m.scale_curve = _curve([[0.0, 0.3], [1.0, 1.0]])
	m.color_ramp = _grad([[0.0, Color(0.5, 0.5, 0.55, 0.0)], [0.15, Color(0.45, 0.45, 0.5, 0.35)], [1.0, Color(0.3, 0.3, 0.35, 0.0)]])
	var p := _particles(30, 8.0, false, m, 2.2, Mats.soft_particle(Color(1, 1, 1, 1), 1.0))
	p.position = pos
	return p

## Big burst: flash, fireball, smoke, sparks and a light pop.
static func explosion(parent: Node, pos: Vector3, radius := 4.0, color := Color(1.0, 0.55, 0.2)) -> void:
	var root := Node3D.new(); parent.add_child(root); root.global_position = pos
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = radius * 0.2
	m.direction = Vector3.UP; m.spread = 180.0
	m.initial_velocity_min = radius * 1.5; m.initial_velocity_max = radius * 3.0
	m.damping_min = radius * 2.0; m.damping_max = radius * 3.0
	m.scale_min = 0.8; m.scale_max = 1.6
	m.scale_curve = _curve([[0.0, 0.5], [0.2, 1.0], [1.0, 0.2]])
	m.color_ramp = _grad([[0.0, Color(1, 0.95, 0.8, 1)], [0.2, color], [0.6, Color(0.25, 0.1, 0.05, 0.6)], [1.0, Color(0.1, 0.1, 0.1, 0)]])
	root.add_child(_particles(40, 0.9, true, m, radius * 0.7, Mats.soft_particle(Color.WHITE, 3.0, true)))
	var s := ParticleProcessMaterial.new()
	s.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; s.emission_sphere_radius = radius * 0.3
	s.direction = Vector3.UP; s.spread = 90.0
	s.initial_velocity_min = 1.0; s.initial_velocity_max = radius
	s.damping_min = 1.0; s.damping_max = 2.0; s.gravity = Vector3(0, 0.8, 0)
	s.scale_curve = _curve([[0.0, 0.4], [1.0, 1.0]])
	s.color_ramp = _grad([[0.0, Color(0.2, 0.2, 0.22, 0.0)], [0.1, Color(0.18, 0.18, 0.2, 0.6)], [1.0, Color(0.15, 0.15, 0.18, 0)]])
	root.add_child(_particles(24, 3.5, true, s, radius * 1.1, Mats.soft_particle(Color.WHITE, 1.0)))
	sparks(root, Vector3.ZERO, 60, radius * 4.0, color)
	var l := OmniLight3D.new(); l.light_color = color; l.light_energy = 16.0; l.omni_range = radius * 5.0
	l.light_volumetric_fog_energy = 4.0
	root.add_child(l)
	var tw := root.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.5)
	tw.tween_callback(root.queue_free)
	shockwave(parent, pos, radius * 1.6, color)

static func sparks(parent: Node, local_pos: Vector3, amount: int, speed: float, color: Color) -> void:
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP; m.spread = 180.0
	m.initial_velocity_min = speed * 0.4; m.initial_velocity_max = speed
	m.gravity = Vector3(0, -12, 0)
	m.color = color
	m.scale_curve = _curve([[0.0, 1.0], [1.0, 0.0]])
	m.collision_mode = ParticleProcessMaterial.COLLISION_RIGID; m.collision_bounce = 0.3
	var p := _particles(amount, 1.4, true, m, 0.08, Mats.soft_particle(Color.WHITE, 8.0, true))
	p.position = local_pos
	p.trail_enabled = false
	parent.add_child(p)

static func shockwave(parent: Node, pos: Vector3, radius: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.92; tm.outer_radius = 1.0; tm.rings = 48
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, 0.8)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi); mi.global_position = pos + Vector3(0, 0.3, 0)
	mi.scale = Vector3.ONE * 0.2
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.5, radius), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(mi.queue_free)

## Puff of material-coloured dust when blocks crack or heroes land in snow.
static func puff(parent: Node, pos: Vector3, color: Color, size := 1.0) -> void:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = 0.4 * size
	m.direction = Vector3.UP; m.spread = 70.0
	m.initial_velocity_min = 1.0; m.initial_velocity_max = 3.5 * size
	m.damping_min = 2.0; m.damping_max = 4.0
	m.gravity = Vector3(0, -1.5, 0)
	m.scale_curve = _curve([[0.0, 0.4], [1.0, 1.0]])
	m.color_ramp = _grad([[0.0, Color(color, 0.7)], [1.0, Color(color, 0.0)]])
	var p := _particles(int(14 * size) + 4, 1.6, true, m, 1.0 * size, Mats.soft_particle(Color.WHITE, 1.0))
	parent.add_child(p); p.global_position = pos

static func frost_burst(parent: Node, pos: Vector3, radius: float) -> void:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = 0.5
	m.direction = Vector3.UP; m.spread = 180.0
	m.initial_velocity_min = radius * 1.5; m.initial_velocity_max = radius * 2.5
	m.damping_min = radius * 2.0; m.damping_max = radius * 3.0
	m.color_ramp = _grad([[0.0, Color(0.9, 0.97, 1.0, 1)], [0.5, Color(0.5, 0.8, 1.0, 0.6)], [1.0, Color(0.4, 0.7, 1.0, 0)]])
	m.scale_curve = _curve([[0.0, 0.3], [1.0, 1.0]])
	parent.add_child(_particles(80, 1.2, true, m, 0.8, Mats.soft_particle(Color.WHITE, 2.5, true)))
	var last := parent.get_child(parent.get_child_count() - 1) as Node3D
	last.global_position = pos
	shockwave(parent, pos, radius, Color(0.6, 0.9, 1.0))
	var l := OmniLight3D.new(); l.light_color = Color(0.5, 0.85, 1.0); l.light_energy = 10.0; l.omni_range = radius * 3.0
	parent.add_child(l); l.global_position = pos
	var tw := l.create_tween(); tw.tween_property(l, "light_energy", 0.0, 0.8); tw.tween_callback(l.queue_free)

## A glowing ribbon of particles that follows a hero in flight.
static func trail(color: Color) -> GPUParticles3D:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = 0.2
	m.gravity = Vector3(0, 0.3, 0)
	m.initial_velocity_min = 0.0; m.initial_velocity_max = 0.3
	m.scale_curve = _curve([[0.0, 1.0], [1.0, 0.0]])
	m.color_ramp = _grad([[0.0, Color(color, 0.7)], [0.4, Color(color.lightened(0.5), 0.25)], [1.0, Color(1, 1, 1, 0)]])
	var p := _particles(200, 0.55, false, m, 0.16, Mats.soft_particle(Color.WHITE, 2.0, true))
	p.local_coords = false
	return p

## Floating score text that rises and fades.
static func popup(parent: Node, pos: Vector3, text: String, color := Color(1.0, 0.82, 0.45), size := 64) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = load("res://assets/fonts/Cinzel.ttf")
	l.font_size = size
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = Color(0.05, 0.03, 0.02, 0.8)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.pixel_size = 0.012
	parent.add_child(l); l.global_position = pos
	l.scale = Vector3.ONE * 0.3
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "global_position", pos + Vector3(0, 2.5, 0), 1.4).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.9)
	tw.chain().tween_callback(l.queue_free)
