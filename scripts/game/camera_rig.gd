class_name CameraRig
extends Camera3D
## Cinematic gameplay camera: aim, chase, overview, kill-cam and flyover, with trauma shake.

var mode := "aim"
var sling: Sling
var target: Node3D
var focus := Vector3(0, 2, -45)
var trauma := 0.0
var _orbit := 0.0
var _desired := Transform3D()
var _noise := FastNoiseLite.new()
var _t := 0.0
var flyover_from := Transform3D()
var flyover_to := Transform3D()
var flyover_t := 0.0
var flyover_len := 4.0
var smooth := 5.0

func _ready() -> void:
	fov = 62.0
	near = 0.1
	far = 9000.0
	_noise.frequency = 1.5

func add_trauma(a: float) -> void:
	trauma = clamp(trauma + a * Game.settings.camera_shake, 0.0, 1.0)

func start_flyover(from: Transform3D, to: Transform3D, length: float) -> void:
	mode = "flyover"; flyover_from = from; flyover_to = to; flyover_t = 0.0; flyover_len = length
	global_transform = from

func _process(dt: float) -> void:
	_t += dt
	var real_dt := dt / maxf(Engine.time_scale, 0.05)
	match mode:
		"aim":
			if sling:
				# Steady framing from behind and above the sling: the sling sits low in frame,
				# the fort sits in the upper middle. The camera never follows the aim, so the
				# point under the cursor stays put while the player moves the mouse.
				var pivot := sling.to_global(sling.rest_point())
				var to_fort := focus - pivot; to_fort.y = 0
				var fwd := to_fort.normalized() if to_fort.length() > 1.0 else Vector3(0, 0, -1)
				var dist := clampf(to_fort.length(), 20.0, 80.0)
				var pos := pivot - fwd * 6.5 + Vector3(0, 3.4, 0)
				var look := pivot + fwd * dist * 0.8
				look.y = focus.y + 0.5
				_desired = Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)
				smooth = 6.0
				fov = lerpf(fov, 44.0 - sling.pull * 2.0, real_dt * 4.0)
		"chase":
			if is_instance_valid(target):
				var v: Vector3 = target.linear_velocity if target is RigidBody3D else Vector3.ZERO
				var flat := Vector3(v.x, 0, v.z)
				var back := -flat.normalized() if flat.length() > 1.0 else Vector3(0, 0, 1)
				var pos := target.global_position + back * 9.0 + Vector3(0, 3.5, 0) + Vector3(2.5, 0, 0)
				var look := target.global_position + v * 0.25
				_desired = Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)
				smooth = 6.0
				fov = lerp(fov, 68.0, real_dt * 3.0)
		"overview":
			_orbit += real_dt * 0.06
			var pos := focus + Vector3(sin(_orbit) * 10.0 + 6.0, 9.0, 26.0)
			_desired = Transform3D(Basis.looking_at(focus + Vector3(0, -1.5, 0) - pos, Vector3.UP), pos)
			smooth = 2.2
			fov = lerp(fov, 60.0, real_dt * 2.0)
		"killcam":
			_orbit += real_dt * 0.55
			var pos := focus + Vector3(sin(_orbit) * 7.0, 2.5, cos(_orbit) * 7.0)
			_desired = Transform3D(Basis.looking_at(focus - pos, Vector3.UP), pos)
			smooth = 4.0
			fov = lerp(fov, 48.0, real_dt * 3.0)
		"flyover":
			flyover_t += real_dt / flyover_len
			var k := smoothstep(0.0, 1.0, clampf(flyover_t, 0.0, 1.0))
			_desired = flyover_from.interpolate_with(flyover_to, k)
			smooth = 30.0
		"free":
			pass
	global_transform = global_transform.interpolate_with(_desired, clamp(real_dt * smooth, 0.0, 1.0))
	# handheld sway + trauma shake
	trauma = max(trauma - real_dt * 1.4, 0.0)
	var shake := trauma * trauma
	var sway := 0.004 if mode != "flyover" else 0.0
	h_offset = _noise.get_noise_2d(_t * 40.0, 0.0) * shake * 0.6
	v_offset = _noise.get_noise_2d(0.0, _t * 40.0) * shake * 0.6
	rotate_object_local(Vector3.FORWARD, _noise.get_noise_2d(_t * 30.0, 50.0) * shake * 0.05)
	rotate_object_local(Vector3.RIGHT, sin(_t * 0.7) * sway)
	rotate_object_local(Vector3.UP, sin(_t * 0.43) * sway)
