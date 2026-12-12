class_name Bot
extends RefCounted
## Plays a level the way a decent player would. It aims ballistically at a shade (or Perchta),
## fires with a little human error, triggers the hero's ability near the target, and reports
## the result. Used by `--autotest=bot:<id|all>`.

const G := 9.8

static func solve_pitch(from: Vector3, to: Vector3, speed: float, high := false) -> float:
	var d := Vector2(to.x - from.x, to.z - from.z).length()
	var h := to.y - from.y
	var v2 := speed * speed
	var disc := v2 * v2 - G * (G * d * d + 2.0 * h * v2)
	if disc < 0.0: return NAN
	var r := sqrt(disc)
	return atan((v2 + r) / (G * d)) if high else atan((v2 - r) / (G * d))

static func pick_target(level: Level) -> Node3D:
	# prefer the witch, then the most exposed (highest) minion, then the nearest
	var best: Node3D = null
	var best_score := -INF
	for n in level.get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e == null or e.dead: continue
		if e.boss: return e
		var sc := e.global_position.y * 2.0 - e.global_position.distance_to(level.sling.global_position) * 0.1
		if e.roam: sc += 6.0 if e.walk_vel.length() < 0.1 else -4.0  # hit raiders while they stand still
		if sc > best_score: best_score = sc; best = e
	return best

## Aims like a player: points at the target (with some hand error) and picks a pull.
## A lob is just a softer pull; the sling solves the arc either way.
static func aim(level: Level, target: Node3D, rng: RandomNumberGenerator, error_m := 0.6, lob := false) -> bool:
	level._mouse_aim = false
	level._aim_locked = false
	var lead := (target as Enemy).walk_vel * 1.6 if target is Enemy else Vector3.ZERO
	level.aim_point = target.global_position + lead + Vector3(rng.randf_range(-error_m, error_m), 0.6 + rng.randf_range(-error_m, error_m) * 0.5, rng.randf_range(-error_m, error_m))
	var pull := rng.randf_range(0.3, 0.45) if lob else rng.randf_range(0.8, 1.0)
	level.sling.pull = pull
	return true

static func play(main: Node, level: Level, rng: RandomNumberGenerator) -> Dictionary:
	var fps_samples: Array[float] = []
	var shots := 0
	var t0 := Time.get_ticks_msec()
	var tries := {}
	while level.state not in ["won", "lost"] and Time.get_ticks_msec() - t0 < 240000:
		if level.state == "aim":
			var tgt := pick_target(level)
			if tgt == null:
				await main.get_tree().create_timer(0.5).timeout; continue
			var k := tgt.get_instance_id()
			tries[k] = int(tries.get(k, 0)) + 1
			aim(level, tgt, rng, 0.6, tries[k] % 2 == 0)  # after a miss, lob over cover
			await main.get_tree().create_timer(0.4).timeout
			if level.state != "aim": continue
			fps_samples.append(Engine.get_frames_per_second())
			level.fire(); shots += 1
			var h := level.current
			var used := false
			while level.state == "flying" and is_instance_valid(h):
				await main.get_tree().physics_frame
				if not used and h.can_use_ability() and is_instance_valid(tgt):
					var d := h.global_position.distance_to(tgt.global_position)
					var lead := 7.0 if h.type in ["reindeer", "elf"] else 3.2
					if h.type == "santa": lead = 2.2
					if d < lead and (h.type != "santa" or h.global_position.y > tgt.global_position.y):
						h.use_ability(); used = true
				fps_samples.append(Engine.get_frames_per_second())
		else:
			await main.get_tree().create_timer(0.25).timeout
	var fps := 0.0
	var lo := INF
	for f in fps_samples: fps += f; lo = minf(lo, f)
	fps /= maxf(fps_samples.size(), 1)
	var alive: Array = []
	for n in level.get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e and not e.dead:
			var p := e.global_position
			alive.append("%s hp%d @(%.0f,%.1f,%.0f)" % [e.kind, int(e.hp), p.x, p.y, p.z])
	var stars := 0
	for th in level.data.stars:
		if level.score >= th: stars += 1
	return {"id": str(level.data.id), "result": level.state, "shots": shots, "heroes": level.roster.size(), "score": level.score,
		"stars": stars if level.state == "won" else 0, "fps": int(fps), "fps_min": int(lo), "left": level.enemies_left, "alive": alive}
