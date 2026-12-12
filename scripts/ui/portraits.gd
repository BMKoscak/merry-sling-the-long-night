class_name Portraits
extends Node
## Renders live 3D hero portraits in isolated SubViewports (transparent background).

static var _instance: Portraits
var _cache := {}

static func get_tex(parent: Node, hero: String) -> Texture2D:
	if _instance == null or not is_instance_valid(_instance):
		_instance = Portraits.new()
		parent.get_tree().root.add_child.call_deferred(_instance)
	return _instance._make(hero)

func _make(hero: String) -> Texture2D:
	if _cache.has(hero): return _cache[hero].get_texture()
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 256)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.6, 0.85); e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	vp.add_child(env)
	var key := DirectionalLight3D.new(); key.light_energy = 1.6; key.light_color = Color(1.0, 0.85, 0.7); key.rotation_degrees = Vector3(-30, 35, 0)
	vp.add_child(key)
	var rim := DirectionalLight3D.new(); rim.light_energy = 2.2; rim.light_color = Color(0.5, 0.75, 1.0); rim.rotation_degrees = Vector3(-10, 200, 0)
	vp.add_child(rim)
	var path := "res://assets/characters/%s.glb" % hero
	var spin := Node3D.new()
	vp.add_child(spin)
	if ResourceLoader.exists(path):
		var m: Node3D = (load(path) as PackedScene).instantiate()
		spin.add_child(m)
	var cam := Camera3D.new()
	cam.fov = 30
	var cp := Vector3(0, 0.8, 3.4)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0, 0.72, 0) - cp), cp)
	vp.add_child(cam)
	spin.rotation.y = deg_to_rad(18)
	_cache[hero] = vp
	return vp.get_texture()
