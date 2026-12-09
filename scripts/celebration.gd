class_name Celebration
## Goal celebrations. Every team has five of its own (in Data.TEAMS) and one is picked at
## random for each goal. An entry is [name, motion, effect, pose, face]: the motion says
## how the players move, the effect what flies around them.

const RUN_IN := 0.7     # seconds spent running to the celebration spot
const LENGTH := 3.4


## Chosen the moment the goal goes in.
static func pick(g: Game, team: int, scorer: Player) -> void:
	var list: Array = g.teams[team]["celebrations"]
	g.cel = list[randi() % list.size()]
	g.cel_team = team
	g.cel_star = scorer
	g.cel_time = 0.0


## Sets the scene when the camera cuts to the cutscene: the team runs in from both sides.
static func stage(g: Game) -> void:
	var team := g.cel_team
	var scorer: Player = g.cel_star
	g.cel_time = 0.0
	var anchor := scorer.pos
	anchor.x = clampf(anchor.x, 90.0, Data.W - 90.0)
	anchor.y = clampf(anchor.y, 70.0, Data.H - 60.0)
	g.cel_anchor = anchor
	g.cel_crew.clear()
	g.cel_crew.append(scorer)
	for p: Player in g.team_players[team]:
		if p != scorer and p.role != Player.Role.KEEPER:
			g.cel_crew.append(p)
	for p: Player in g.cel_crew:
		p.state = Player.State.RUN
		p.st = 0.0
		p.frozen = false
		p.z = 0.0
		p.vz = 0.0
		p.pose_override = ""
		p.face_override = ""
		p.alpha = 1.0
	var n := g.cel_crew.size()
	var motion: String = g.cel[1]
	for j in n:
		var p: Player = g.cel_crew[j]
		var side := -1.0 if j % 2 == 0 else 1.0
		p.pos = _slot(g, j, n, motion) + Vector2(side * (70.0 + j * 12.0), 0.0)
		p.pos.x = clampf(p.pos.x, 6.0, Data.W - 6.0)
		p.facing = Vector2(-side, 0.0)


static func _conga(a: Vector2, t: float) -> Vector2:
	return a + Vector2(t * 40.0 - 50.0, sin(t * 4.0) * 16.0)


static func _slot(g: Game, j: int, n: int, motion: String) -> Vector2:
	var a := g.cel_anchor
	match motion:
		"orbit", "dig", "lift":
			if motion == "lift" and j == 0:
				return a
			var ang := TAU * float(j) / float(n)
			return a + Vector2(cos(ang) * 28.0, sin(ang) * 15.0)
		"pile":
			return a + Vector2((j - 1.5) * 4.0 if j > 0 else 0.0, j * 0.2)
		"tower":
			return a + Vector2(0.0, j * 0.2)
		"conga":
			return _conga(a, -j * 0.3)
	var offsets := [0.0, -18.0, 18.0, -36.0, 36.0]
	return a + Vector2(offsets[j % offsets.size()], 0.0)


static func update(g: Game, dt: float) -> void:
	g.cel_time += dt
	var t := g.cel_time
	var motion: String = g.cel[1]
	var n := g.cel_crew.size()
	for j in n:
		var p: Player = g.cel_crew[j]
		var target := _slot(g, j, n, motion)
		if t < RUN_IN:
			var to := target - p.pos
			if to.length() > 1.0:
				p.vel = to.normalized() * 170.0
				p.pos += to.normalized() * minf(to.length(), 170.0 * dt)
				p.facing = to.normalized()
			else:
				p.vel = Vector2.ZERO
				p.pos = target
			p.anim += p.vel.length() * dt
			continue
		p.state = Player.State.CHEER
		p.vel = Vector2.ZERO
		_motion(g, p, j, n, t - RUN_IN, motion, target, dt)
	if t >= RUN_IN:
		_effect(g, String(g.cel[2]), t - RUN_IN, dt)


static func _motion(g: Game, p: Player, j: int, n: int, t2: float, motion: String,
		target: Vector2, dt: float) -> void:
	var a := g.cel_anchor
	p.face_override = "front"
	p.pose_override = "cheer"
	p.pos = target
	p.z = 0.0
	match motion:
		"wave":
			p.z = maxf(0.0, sin(t2 * 8.0 - j * 1.1)) * 14.0
		"bounce":
			p.z = absf(sin(t2 * 7.0 + j * PI / 2.0)) * 9.0
			p.pose_override = "cheer" if int(t2 * 4.0 + j) % 2 == 0 else "idle"
		"spin", "fastspin":
			var faces := ["front", "right", "back", "left"]
			var rate := 22.0 if motion == "fastspin" else 12.0
			p.face_override = faces[int(t2 * rate + j) % 4]
			p.pose_override = "idle"
			p.z = absf(sin(t2 * 5.0)) * 4.0
		"robot":
			var beat := int(t2 * 4.0 + j)
			p.face_override = "right" if beat % 2 == 0 else "left"
			p.pose_override = "kick" if int(t2 * 4.0) % 2 == 0 else "idle"
		"freeze", "laser":
			if g.cel.size() > 3:
				p.pose_override = g.cel[3]
				p.face_override = g.cel[4]
		"shake":
			p.pos = target + Vector2(float(randi_range(-1, 1)), 0.0)
		"orbit":
			var ang := t2 * 3.2 + TAU * float(j) / float(n)
			p.pos = a + Vector2(cos(ang) * 28.0, sin(ang) * 15.0)
			p.facing = Vector2(-sin(ang), cos(ang)).normalized()
			p.face_override = ""
			p.pose_override = "run%d" % (int(t2 * 10.0) % 4)
		"conga":
			var tj := t2 - j * 0.3
			p.pos = _conga(a, tj)
			p.facing = (_conga(a, tj + 0.05) - p.pos).normalized()
			p.face_override = ""
			p.pose_override = "run%d" % (int(t2 * 10.0) % 4)
		"pile":
			p.pose_override = "down"
			p.face_override = "right" if j % 2 == 0 else "left"
			if j > 0:
				var land := clampf((t2 - j * 0.12) * 4.0, 0.0, 1.0)
				p.z = (2.0 + j * 5.0) * land + sin(land * PI) * 14.0
		"tower":
			p.pos = target + Vector2(sin(t2 * 3.0 + j) * 1.5 * j, 0.0)
			p.z = j * 13.0
			p.pose_override = "cheer" if j == n - 1 else "idle"
		"slide":
			var dirx := 1.0 if a.x < Data.W / 2.0 else -1.0
			if t2 < 1.0:
				p.pos = target + Vector2(t2 * 60.0 * dirx, 0.0)
				p.pose_override = "dive"
				p.face_override = "right" if dirx > 0.0 else "left"
			else:
				p.pos = target + Vector2(60.0 * dirx, 0.0)
				p.z = absf(sin((t2 - 1.0) * 7.0)) * 10.0
		"reboot":
			if t2 < 1.1:
				p.pose_override = "down"
				p.face_override = "right"
			else:
				p.z = absf(sin((t2 - 1.1) * 7.0 + j)) * 10.0
		"dig":
			var hidden := sin(t2 * 3.5 + j * 1.7) > 0.35
			var was_hidden := p.alpha < 0.5
			p.alpha = 0.0 if hidden else 1.0
			if hidden != was_hidden:
				g.burst(p.pos, 8, Color("#8a5a34"), 60.0, 0.4)
		"lift":
			if j == 0:
				p.z = 22.0 + sin(t2 * 6.0) * 4.0
			else:
				p.z = absf(sin(t2 * 6.0 + j)) * 4.0
	var _unused := dt


static func _spawn(g: Game, at: Vector2, vel: Vector2, col: Color, life: float, size: int, grav := 0.0) -> void:
	if g.fx.size() > 520:
		return
	var f := {"pos": at, "vel": vel, "life": life, "max": life, "col": col, "size": size}
	if grav != 0.0:
		f["grav"] = grav
	g.fx.append(f)


static func _effect(g: Game, kind: String, t2: float, dt: float) -> void:
	var crew := g.cel_crew
	if crew.is_empty():
		return
	var p: Player = crew[randi() % crew.size()]
	var feet := p.pos
	var head := p.pos + Vector2(0.0, -20.0 - p.z)
	var kit: Array = g.teams[g.cel_team]["kit"]
	match kind:
		"splash":
			if randf() < 0.5:
				_spawn(g, feet, Vector2(randf_range(-50, 50), randf_range(-110, -50)),
					Color("#7fd3ff") if randf() < 0.6 else Color.WHITE, 0.6, 2, 260.0)
		"notes":
			if randf() < 0.18:
				_spawn(g, head, Vector2(randf_range(-12, 12), -28.0), Color("#fff4a8"), 1.0, 2)
		"sparks":
			if randf() < 0.5:
				_spawn(g, head, Vector2(randf_range(-80, 80), randf_range(-80, 40)),
					Color("#ffe14d") if randf() < 0.5 else Color("#59e6f0"), 0.3, 1)
		"bubbles":
			if randf() < 0.25:
				_spawn(g, feet + Vector2(randf_range(-10, 10), 0), Vector2(randf_range(-6, 6), -22.0),
					Color("#bfefff"), 1.2, 3 if randf() < 0.4 else 2)
		"flies":
			if randf() < 0.3:
				var ang := randf() * TAU
				_spawn(g, head + Vector2(cos(ang), sin(ang)) * 10.0, Vector2(-sin(ang), cos(ang)) * 40.0,
					Color("#2a2233"), 0.4, 1)
		"leaves":
			if randf() < 0.3:
				_spawn(g, g.cel_anchor + Vector2(randf_range(-40, 40), -50.0),
					Vector2(randf_range(-20, 20), 15.0), Color("#ec7f2f") if randf() < 0.5 else Color("#a34f1f"), 1.6, 2)
		"stars":
			if randf() < 0.3:
				_spawn(g, head, Vector2(randf_range(-70, 70), randf_range(-90, -20)), Color("#ffe14d"), 0.5, 3, 120.0)
		"confetti":
			if randf() < 0.7:
				_spawn(g, g.cel_anchor + Vector2(randf_range(-60, 60), -70.0),
					Vector2(randf_range(-15, 15), randf_range(10, 40)), kit[randi() % 2], 1.6, 2)
		"dust":
			if randf() < 0.5:
				_spawn(g, feet, Vector2(randf_range(-30, 30), randf_range(-25, -5)), Color("#e6e0c8"), 0.4, 2)
		"lasers":
			if randf() < 0.6:
				var cols := [Color("#ff4d4d"), Color("#59e6f0"), Color("#9df06a"), Color("#ff5fd2")]
				var dir := Vector2(randf_range(-1, 1), randf_range(-1, -0.2)).normalized()
				_spawn(g, head, dir * 260.0, cols[randi() % cols.size()], 0.35, 2)
		"smoke":
			if randf() < 0.4:
				_spawn(g, head, Vector2(randf_range(-8, 8), -20.0), Color(0.55, 0.55, 0.6, 0.8), 1.0, 3)
		"dirt":
			if randf() < 0.45:
				_spawn(g, feet, Vector2(randf_range(-60, 60), randf_range(-100, -40)),
					Color("#8a5a34") if randf() < 0.6 else Color("#5c3a20"), 0.6, 2, 260.0)
		"crumbs":
			if randf() < 0.45:
				_spawn(g, head, Vector2(randf_range(-50, 50), randf_range(-80, -20)), Color("#f5c542"), 0.7, 2, 220.0)
		"drips":
			var top: Player = crew[crew.size() - 1]
			if randf() < 0.35:
				_spawn(g, top.pos + Vector2(randf_range(-6, 6), -18.0 - top.z), Vector2(0, 30.0),
					Color("#ffd23f"), 1.0, 2, 140.0)
		"flash":
			# Two camera flashes, like a team photo.
			for at: float in [0.35, 1.3]:
				if t2 >= at and t2 - dt < at:
					g.flash = 0.3
					Sfx.play("perfect")
