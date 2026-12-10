class_name Celebration
## Goal celebrations. Every team has five of its own (in Data.TEAMS) and one is picked at
## random for each goal. An entry is [name, motion, effect, pose, face]: the motion says
## how the players move, the effect what flies around them.

const RUN_IN := 0.7     # seconds spent running to the celebration spot
const LENGTH := 4.4
const FINISH := 0.7    # the last stretch is a freeze-frame with the team name slammed in


## Chosen the moment the goal goes in.
static func pick(g: Game, team: int, scorer: Player) -> void:
	var list: Array = g.teams[team]["celebrations"]
	g.cel = list[randi() % list.size()]
	g.cel_team = team
	g.cel_star = scorer
	g.cel_time = 0.0
	pick_props(g)


## Sets the scene when the camera cuts to the cutscene: the team runs in from both sides.
static func stage(g: Game) -> void:
	var team := g.cel_team
	var scorer: Player = g.cel_star
	g.cel_time = 0.0
	g.cel_fw.clear()
	g.cel_fw_t = 0.3
	g.cel_finish = false
	var anchor := scorer.pos
	anchor.x = clampf(anchor.x, 90.0, Data.W - 90.0)
	anchor.y = clampf(anchor.y, 70.0, Data.H - 60.0)
	g.cel_anchor = anchor
	g.cel_crew.clear()
	g.cel_crew.append(scorer)
	for p: Player in g.team_players[team]:
		if p != scorer and p.role != Player.Role.KEEPER:
			g.cel_crew.append(p)
	# Big Baby waddles up from goal to join the Backyard Kids (always last in the crew).
	for p: Player in g.team_players[team]:
		if p.style == "baby":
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
	var at := a + Vector2(t * 40.0 - 50.0, sin(t * 4.0) * 16.0)
	at.x = clampf(at.x, 10.0, Data.W - 10.0)   # a long line stays on the pitch
	return at


## True when the crew's last member is Big Baby, who gets a spot of his own.
static func _has_baby(g: Game) -> bool:
	return not g.cel_crew.is_empty() and g.cel_crew[g.cel_crew.size() - 1].style == "baby"


static func _slot(g: Game, j: int, n: int, motion: String) -> Vector2:
	var a := g.cel_anchor
	if _has_baby(g) and motion != "conga" and motion != "pile":
		if j == n - 1:
			match motion:
				"orbit": return a
				"lift": return a + Vector2(46.0 if a.x < Data.W / 2.0 else -46.0, -4.0)
			return a + Vector2(0.0, -20.0)
		n -= 1   # the kids share the usual spots without him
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
	if g.zoom > 2.0 and t > 0.22:
		g.zoom = 2.0   # end of the smash zoom
	_fireworks(g, dt)
	if t >= LENGTH - FINISH:
		if not g.cel_finish:
			g.cel_finish = true
			_finale(g)
		return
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
		var t2 := t - RUN_IN
		_effect(g, String(g.cel[2]), t2, dt)
		_prop_fx(g)
		for at: float in [0.0, 1.5]:
			if t2 >= at and t2 - dt < at:
				_cannons(g)


static func _motion(g: Game, p: Player, j: int, n: int, t2: float, motion: String,
		target: Vector2, dt: float) -> void:
	var a := g.cel_anchor
	p.face_override = "front"
	p.pose_override = "cheer"
	p.pos = target
	p.z = 0.0
	if p.style == "baby" and motion != "conga" and motion != "pile":
		# Big Baby bounces and claps in the middle of it all.
		var was := p.z
		p.z = absf(sin(t2 * 4.5)) * 7.0
		p.pose_override = "cheer" if int(t2 * 4.5 / PI) % 2 == 0 else "idle"
		if p.z < 1.0 and was >= 0.0 and randf() < 0.15:
			g.burst(p.pos, 3, Color("#e6e0c8"), 30.0, 0.3)
		return
	if _has_baby(g) and p.style != "baby":
		n -= 1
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
				var delay := j * 0.12 + (0.35 if p.style == "baby" else 0.0)
				var land := clampf((t2 - delay) * 4.0, 0.0, 1.0)
				p.z = (2.0 + j * 5.0) * land + sin(land * PI) * (30.0 if p.style == "baby" else 14.0)
				if p.style == "baby" and land >= 1.0 and clampf((t2 - dt - delay) * 4.0, 0.0, 1.0) < 1.0:
					g.shake = maxf(g.shake, 5.0)
					g.burst(p.pos, 18, Color("#e6e0c8"), 120.0, 0.45)
					g.float_text(p.pos + Vector2(0.0, -40.0 - p.z), "BOOF!", Color("#ffe14d"))
					Sfx.play("boom", -6.0)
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


static func _spawn(g: Game, at: Vector2, vel: Vector2, col: Color, life: float, size: int, grav := 0.0, flutter := false) -> void:
	if g.fx.size() > 800:
		return
	var f := {"pos": at, "vel": vel, "life": life, "max": life, "col": col, "size": size}
	if flutter:
		f["flut"] = randf() * TAU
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
	var kit: Array = g.team_kit(g.cel_team)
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
					Vector2(randf_range(-15, 15), randf_range(10, 40)), kit[randi() % 2], 1.6, 2, 0.0, true)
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


# ---------------------------------------------------------------- spectacle and props

## Props each celebration always brings; one or two EXTRAS are added at random.
const THEMED := {
	"LILY PAD LEAP": ["lilypads"], "CROAK CHOIR": ["guitar"], "BELLY FLOP": ["puddle"],
	"MOON HOWL": ["moon"], "SLY SHUFFLE": ["shades"],
	"ROBOT DANCE": ["discoball"], "SYSTEM REBOOT": ["battery"], "LASER SHOW": ["discoball"],
	"DIG DIG DIG": ["mounds"], "HARD HAT HOP": ["cones"], "DRILL SPIN": ["drill"],
	"SAY CHEESE": ["camera"], "CHEESE WHEEL": ["wheel"], "FONDUE FALLS": ["fondue"],
	"GRATE SHAKE": ["grater"], "BIG CHEESE": ["crown"],
	"HOME RUN TROT": ["flag"], "AIR GUITAR": ["guitar"], "VICTORY LAP": ["balloons"], "SHOW OFF": ["trophy"],
}
const EXTRAS := ["crown", "shades", "trophy", "flag", "boombox", "balloons", "megaphone"]


static func pick_props(g: Game) -> void:
	var props: Array = (THEMED.get(String(g.cel[0]), []) as Array).duplicate()
	var pool: Array = EXTRAS.duplicate()
	pool.shuffle()
	var extra := 2 if randf() < 0.45 else 1
	for pr: String in pool:
		if extra <= 0:
			break
		if not props.has(pr):
			props.append(pr)
			extra -= 1
	g.cel_props = props


## Rockets go up from around the team and burst in its colours.
static func _fireworks(g: Game, dt: float) -> void:
	var t2 := g.cel_time - RUN_IN
	g.cel_fw_t -= dt
	if t2 > 0.0 and t2 < LENGTH - RUN_IN - FINISH + 0.2 and g.cel_fw_t <= 0.0:
		g.cel_fw_t = randf_range(0.32, 0.55)
		g.cel_fw.append({"pos": g.cel_anchor + Vector2(randf_range(-90.0, 90.0), 20.0),
			"vy": randf_range(-200.0, -150.0), "fuse": randf_range(0.4, 0.58)})
		Sfx.play("spring", -16.0)
	var keep: Array = []
	var kit: Array = g.team_kit(g.cel_team)
	for r: Dictionary in g.cel_fw:
		r["fuse"] = float(r["fuse"]) - dt
		var pos: Vector2 = r["pos"]
		pos.y += float(r["vy"]) * dt
		r["pos"] = pos
		_spawn(g, pos, Vector2(randf_range(-8.0, 8.0), 20.0), Color("#ffd27a"), 0.25, 1)
		if float(r["fuse"]) > 0.0:
			keep.append(r)
			continue
		var cols := [kit[0], kit[1], Color("#ffe14d"), Color.WHITE]
		var big := randf() < 0.3
		var n := 34 if big else 24
		for i in n:
			var ang := TAU * i / n
			var sp := randf_range(70.0, 100.0) * (1.4 if big else 1.0)
			_spawn(g, pos, Vector2(cos(ang), sin(ang)) * sp, cols[i % cols.size()], randf_range(0.7, 1.0), 2, 60.0)
		g.flash = maxf(g.flash, 0.06)
		g.shake = maxf(g.shake, 1.5)
		Sfx.play("boom", -12.0)
	g.cel_fw = keep


static func _cannons(g: Game) -> void:
	var kit: Array = g.team_kit(g.cel_team)
	var cols := [kit[0], kit[1], Color("#ffe14d"), Color.WHITE, Color("#7df0ff")]
	for s: float in [-1.0, 1.0]:
		var mouth := g.cel_anchor + Vector2(s * 90.0, -8.0)
		for i in 45:
			_spawn(g, mouth, Vector2(-s * randf_range(40.0, 170.0), randf_range(-230.0, -110.0)),
				cols[randi() % cols.size()], randf_range(1.0, 1.6), 2, 240.0, true)
		for i in 6:
			_spawn(g, mouth, Vector2(-s * randf_range(5.0, 30.0), randf_range(-30.0, -5.0)), Color(0.85, 0.85, 0.9, 0.7), 0.6, 3)
	Sfx.play("boom", -8.0)
	g.shake = maxf(g.shake, 2.5)


## Freeze-frame finish: a flash, a bang and a ring of confetti.
static func _finale(g: Game) -> void:
	g.flash = 0.4
	g.shake = 3.0
	Sfx.play("perfect")
	Sfx.play("boom", -6.0)
	var kit: Array = g.team_kit(g.cel_team)
	var cols := [kit[0], kit[1], Color("#ffe14d")]
	for i in 70:
		var ang := randf() * TAU
		_spawn(g, g.cel_anchor + Vector2(0.0, -14.0), Vector2(cos(ang), sin(ang)) * randf_range(60.0, 200.0),
			cols[i % 3], randf_range(0.6, 1.2), 2, 120.0, true)


static func _prop_fx(g: Game) -> void:
	for pr: String in g.cel_props:
		match pr:
			"boombox":
				if randf() < 0.12:
					_spawn(g, g.cel_anchor + Vector2(-36.0, -6.0), Vector2(randf_range(-10.0, 10.0), -26.0), Color("#fff4a8"), 1.0, 2)
			"discoball":
				if randf() < 0.5:
					var ang := randf() * TAU
					var cols := [Color("#ff5fd2"), Color("#59e6f0"), Color("#ffe14d")]
					_spawn(g, g.cel_anchor + Vector2(0.0, -50.0), Vector2(cos(ang), sin(ang)) * 120.0, cols[randi() % 3], 0.4, 1)
			"megaphone":
				if randf() < 0.08:
					g.float_text(_hand(g.cel_crew[0], 1) + Vector2(14.0, -6.0), "WOO!", Color("#ffe14d"))


# ---- drawing (called from Game._draw_world while the cutscene is up)

static func _head(p: Player) -> Vector2:
	return p.pos + Vector2(0.0, -22.0 - p.z)


static func _hand(p: Player, side: int) -> Vector2:
	return p.pos + Vector2(7.0 * side, -16.0 - p.z)


static func _shows_head(p: Player) -> bool:
	return p.alpha > 0.5 and p.pose_override != "down" and p.pose_override != "dive"


static func _ellipse(g: Game, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * i / 18.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	g.draw_colored_polygon(pts, col)


static func _ring(g: Game, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 29:
		var a := TAU * i / 28.0
		pts.append((c + Vector2(cos(a) * rx, sin(a) * ry)).floor())
	g.draw_polyline(pts, col, 1.0)


static func _box(g: Game, r: Rect2, col: Color) -> void:
	r = Rect2(r.position.floor(), r.size)
	g.draw_rect(r.grow(1.0), Art.OUTLINE)
	g.draw_rect(r, col)


## Behind the players: sunburst, spotlights and props that sit on the ground.
static func draw_back(g: Game) -> void:
	var t := g.cel_time
	var fade := clampf(t * 3.0, 0.0, 1.0)
	var c := g.cel_anchor
	var a := c + Vector2(0.0, -14.0)
	var kit: Array = g.team_kit(g.cel_team)
	var rays := 20
	for i in rays:
		var a0 := t * 0.45 + TAU * i / rays
		var a1 := a0 + TAU / rays * 0.62
		var rc: Color = kit[0] if i % 2 == 0 else Color(kit[1]).lerp(Color.WHITE, 0.3)
		var inner := Color(rc, (0.34 if i % 2 == 0 else 0.2) * fade)
		var outer := Color(rc, 0.0)
		g.draw_polygon(PackedVector2Array([a, a + Vector2(cos(a0), sin(a0)) * 320.0,
			a + Vector2(cos(a1), sin(a1)) * 320.0]), PackedColorArray([inner, outer, outer]))
	# Stage glow on the grass.
	for k in 4:
		_ellipse(g, c + Vector2(0, 2), 74.0 - k * 16.0, 26.0 - k * 5.5, Color(1, 1, 0.85, 0.05 * fade))
	var pulse := fmod(t * 1.4, 1.0)
	_ring(g, c + Vector2(0, 2), 40.0 + pulse * 40.0, 13.0 + pulse * 13.0, Color(kit[1], 0.5 * (1.0 - pulse) * fade))
	_ring(g, c + Vector2(0, 2), 56.0, 19.0, Color(1, 1, 1, 0.22 * fade))
	g.draw_circle(a, 46.0, Color(kit[1], 0.08 * fade))
	g.draw_circle(a, 26.0, Color(1, 1, 1, 0.1 * fade))
	for s: float in [-1.0, 1.0]:
		var src := a + Vector2(s * 150.0, -160.0)
		var tip := c + Vector2(sin(t * 1.6 + s) * 34.0, 4.0)
		var beam := Color(1, 1, 0.85, 0.16 * fade)
		g.draw_polygon(PackedVector2Array([src + Vector2(-3, 0), src + Vector2(3, 0),
			tip + Vector2(20, 0), tip + Vector2(-20, 0)]), PackedColorArray([Color(beam, 0.02), Color(beam, 0.02), beam, beam]))
		_ellipse(g, tip, 22.0, 7.0, Color(1, 1, 0.85, 0.14 * fade))
		_ellipse(g, tip, 14.0, 4.0, Color(1, 1, 0.9, 0.12 * fade))
	for pr: String in g.cel_props:
		match pr:
			"lilypads":
				for p: Player in g.cel_crew:
					_ellipse(g, p.pos + Vector2(0, 1), 11.0, 4.5, Color("#1f6b2c"))
					_ellipse(g, p.pos, 10.0, 4.0, Color("#3fae4a"))
					g.draw_colored_polygon(PackedVector2Array([p.pos, p.pos + Vector2(10, -2), p.pos + Vector2(10, 2)]), Color("#1f6b2c"))
			"puddle":
				var dirx := 1.0 if c.x < Data.W / 2.0 else -1.0
				var pc := c + Vector2(dirx * 60.0, 2.0)
				_ellipse(g, pc, 30.0, 8.0, Color("#2f7fb8"))
				_ellipse(g, pc + Vector2(-2, -1), 26.0, 6.0, Color("#4fb3e8"))
				_ellipse(g, pc + Vector2(-10, -2), 6.0, 1.5, Color(1, 1, 1, 0.6))
			"mounds":
				for p: Player in g.cel_crew:
					_ellipse(g, p.pos + Vector2(0, 1), 10.0, 4.0, Color("#4a2e18"))
					_ellipse(g, p.pos + Vector2(0, -1), 8.0, 3.0, Color("#7a4f2c"))
			"moon":
				var m := c + Vector2(0, -56)
				g.draw_circle(m, 21.0, Color(1, 0.97, 0.75, 0.25))
				g.draw_circle(m, 16.0, Color("#fff4c2"))
				g.draw_circle(m + Vector2(-5, -3), 3.0, Color("#e6d8a0"))
				g.draw_circle(m + Vector2(4, 5), 2.0, Color("#e6d8a0"))
				g.draw_circle(m + Vector2(6, -5), 1.5, Color("#e6d8a0"))
			"wheel":
				var w := c + Vector2(0, -14)
				g.draw_circle(w, 17.0, Art.OUTLINE)
				g.draw_circle(w, 16.0, Color("#f5c542"))
				g.draw_circle(w, 11.0, Color("#ffd86b"))
				for h: Vector2 in [Vector2(-6, -4), Vector2(5, 3), Vector2(-2, 7), Vector2(7, -6)]:
					g.draw_circle(w + h, 2.0, Color("#d9a520"))
				g.draw_colored_polygon(PackedVector2Array([w, w + Vector2(16, -4), w + Vector2(14, 8)]), Color("#e8a91a"))
			"cones":
				for k in 4:
					var cp := c + Vector2(-48.0 + k * 32.0, 24.0 if k % 2 == 0 else -22.0)
					g.draw_colored_polygon(PackedVector2Array([cp + Vector2(-5, 0), cp + Vector2(5, 0), cp + Vector2(0, -12)]), Color("#ff7a2f"))
					g.draw_rect(Rect2(cp + Vector2(-3, -6), Vector2(6, 2)), Color.WHITE)
					g.draw_rect(Rect2(cp + Vector2(-6, 0), Vector2(12, 2)), Color("#c4501c"))


## In front of the players: cannons, rockets and props they hold or wear.
static func draw_front(g: Game) -> void:
	if g.cel_crew.is_empty():
		return
	var t := g.cel_time
	var c := g.cel_anchor
	var star: Player = g.cel_crew[0]
	var crew := g.cel_crew
	var kit: Array = g.team_kit(g.cel_team)
	var since := t - RUN_IN
	if since >= 1.5:
		since -= 1.5
	var kick := 0.0 if since < 0.0 else maxf(0.0, 1.0 - since * 5.0) * 3.0
	for s: float in [-1.0, 1.0]:
		_cannon(g, c + Vector2(s * (96.0 + kick), 4.0), s, kit, t)
	for r: Dictionary in g.cel_fw:
		var rp: Vector2 = r["pos"]
		g.draw_rect(Rect2(rp - Vector2(1, 2), Vector2(2, 4)), Color("#fff4c2"))
	for pr: String in g.cel_props:
		match pr:
			"crown":
				if _shows_head(star):
					_crown(g, _head(star))
			"shades":
				for p: Player in crew:
					if _shows_head(p) and p.face_override == "front" and p.style != "baby":
						var y := p.pos.y - 15.0 - p.z
						g.draw_rect(Rect2(p.pos.x - 5.0, y, 4, 2), Color("#111018"))
						g.draw_rect(Rect2(p.pos.x + 1.0, y, 4, 2), Color("#111018"))
						g.draw_rect(Rect2(p.pos.x - 1.0, y, 2, 1), Color("#111018"))
						g.draw_rect(Rect2(p.pos.x - 4.0, y, 1, 1), Color(1, 1, 1, 0.8))
						g.draw_rect(Rect2(p.pos.x + 2.0, y, 1, 1), Color(1, 1, 1, 0.8))
			"trophy":
				if _shows_head(star):
					_trophy(g, _head(star) + Vector2(0.0, -10.0 + sin(t * 8.0) * 1.5))
			"flag":
				var fp: Player = crew[1] if crew.size() > 1 else star
				_flag(g, _hand(fp, 1), kit, t)
			"boombox":
				_boombox(g, c + Vector2(-36, 8), t)
			"balloons":
				_balloons(g, _hand(crew[crew.size() - 1], -1), t)
			"megaphone":
				var h := _hand(star, 1)
				g.draw_colored_polygon(PackedVector2Array([h + Vector2(0, -1), h + Vector2(9, -6), h + Vector2(10, 1), h + Vector2(0, 1)]), Color("#e8413c"))
				g.draw_line(h + Vector2(9, -6), h + Vector2(10, 1), Color.WHITE, 1.0)
			"guitar":
				var gb := star.pos + Vector2(-2.0, -10.0 - star.z)
				g.draw_line(gb, gb + Vector2(11, -9), Color("#6b4426"), 2.0)
				g.draw_rect(Rect2(gb + Vector2(10, -11), Vector2(3, 3)), Color("#3b2414"))
				_ellipse(g, gb, 5.0, 4.0, Color("#c8692a"))
				g.draw_circle(gb + Vector2(1, 0), 1.5, Color("#3b2414"))
			"discoball":
				_discoball(g, c + Vector2(0, -50), t)
			"battery":
				var fill := clampf((t - RUN_IN) / 1.1, 0.0, 1.0)
				for p: Player in crew:
					var bp := _head(p) + Vector2(-5, -9)
					_box(g, Rect2(bp, Vector2(10, 5)), Color("#2a2233"))
					g.draw_rect(Rect2(bp + Vector2(10, 1), Vector2(1, 3)), Color("#c9c9d6"))
					var bc := Color("#ff4a3d").lerp(Color("#5ee05a"), fill)
					if fill < 1.0 or int(t * 6.0) % 2 == 0:
						g.draw_rect(Rect2(bp + Vector2(1, 1), Vector2(8.0 * fill, 3)), bc)
			"drill":
				var dh := _hand(star, 1)
				_box(g, Rect2(dh + Vector2(-1, -3), Vector2(6, 4)), Color("#ffd23f"))
				g.draw_rect(Rect2(dh + Vector2(0, 1), Vector2(2, 3)), Color("#2a2233"))
				var stripe := Color("#c9c9d6") if int(t * 20.0) % 2 == 0 else Color("#8a84a0")
				g.draw_colored_polygon(PackedVector2Array([dh + Vector2(5, -3), dh + Vector2(5, 1), dh + Vector2(12, -1)]), stripe)
			"camera":
				var cam_at := c + Vector2(0, 34)
				for leg: Vector2 in [Vector2(-5, 8), Vector2(5, 8), Vector2(0, 9)]:
					g.draw_line(cam_at, cam_at + leg, Color("#3b3550"), 1.0)
				_box(g, Rect2(cam_at + Vector2(-6, -8), Vector2(12, 8)), Color("#2a2233"))
				g.draw_circle(cam_at + Vector2(0, -4), 2.5, Color("#59e6f0"))
				g.draw_rect(Rect2(cam_at + Vector2(-4, -11), Vector2(4, 3)), Color.WHITE if g.flash > 0.1 else Color("#8a84a0"))
			"fondue":
				var fo := c + Vector2(0, 6)
				g.draw_circle(fo + Vector2(0, 6), 3.0, Color("#ff8a2a") if int(t * 10.0) % 2 == 0 else Color("#ffd23f"))
				_ellipse(g, fo, 10.0, 5.0, Color("#3b3550"))
				_ellipse(g, fo + Vector2(0, -2), 8.0, 3.0, Color("#ffd23f"))
			"grater":
				var gh := _hand(star, 1)
				_box(g, Rect2(gh + Vector2(0, -8), Vector2(5, 9)), Color("#c9c9d6"))
				for k in 3:
					g.draw_rect(Rect2(gh + Vector2(1 + (k % 2) * 2, -7 + k * 3), Vector2(1, 1)), Color("#5b566e"))


static func _cannon(g: Game, base: Vector2, s: float, kit: Array, t: float) -> void:
	base = base.floor()
	var dir := Vector2(-s * 0.5, -1.0).normalized()
	var tip := base + Vector2(0, -4) + dir * 15.0
	var root := base + Vector2(0, -4) - dir * 2.0
	# Cart
	_box(g, Rect2(base + Vector2(-7, -4), Vector2(14, 5)), Color("#8a5a34"))
	g.draw_rect(Rect2(base + Vector2(-7, -4), Vector2(14, 1)), Color("#b07a48"))
	g.draw_rect(Rect2(base + Vector2(-7, 0), Vector2(14, 1)), Color("#5c3a20"))
	# Barrel
	g.draw_line(root, tip, Art.OUTLINE, 9.0)
	g.draw_line(root, tip, Color(kit[0]).darkened(0.2), 7.0)
	g.draw_line(root + Vector2(-s, 0), tip + Vector2(-s, 0), kit[0], 4.0)
	g.draw_line(root + Vector2(-s * 2.0, -1), tip + Vector2(-s * 2.0, -1), Color(kit[0]).lightened(0.45), 1.0)
	for f: float in [0.35, 0.7]:
		var band := root.lerp(tip, f)
		var nrm := Vector2(-dir.y, dir.x)
		g.draw_line(band - nrm * 4.0, band + nrm * 4.0, kit[1], 2.0)
	g.draw_circle(tip, 4.5, Art.OUTLINE)
	g.draw_circle(tip, 3.5, Color("#3b3550"))
	g.draw_circle(tip, 2.0, Color("#15101c"))
	# Wheels
	for wx: float in [-5.0, 5.0]:
		var w := base + Vector2(wx, 2)
		g.draw_circle(w, 4.0, Art.OUTLINE)
		g.draw_circle(w, 3.0, Color("#6b4426"))
		var sp := t * 3.0 * s
		for k in 2:
			var ang := sp + k * PI / 2.0
			g.draw_line(w - Vector2(cos(ang), sin(ang)) * 2.5, w + Vector2(cos(ang), sin(ang)) * 2.5, Color("#3b2414"), 1.0)
		g.draw_circle(w, 1.0, Color("#c9c9d6"))


static func _crown(g: Game, h: Vector2) -> void:
	var b := h + Vector2(-5, -1)
	var gold := Color("#ffd23f")
	var pts := PackedVector2Array([b, b + Vector2(10, 0), b + Vector2(10, -6), b + Vector2(7.5, -3),
		b + Vector2(5, -7), b + Vector2(2.5, -3), b + Vector2(0, -6)])
	g.draw_colored_polygon(pts, gold)
	pts.append(b)
	g.draw_polyline(pts, Art.OUTLINE, 1.0)
	g.draw_rect(Rect2(b + Vector2(4, -3), Vector2(2, 2)), Color("#e8413c"))
	g.draw_rect(Rect2(b + Vector2(1, -2), Vector2(1, 1)), Color("#3d8bff"))
	g.draw_rect(Rect2(b + Vector2(8, -2), Vector2(1, 1)), Color("#3d8bff"))


static func _trophy(g: Game, at: Vector2) -> void:
	var gold := Color("#ffd23f")
	var dark := Color("#c9971a")
	_box(g, Rect2(at + Vector2(-4, -9), Vector2(8, 6)), gold)
	g.draw_rect(Rect2(at + Vector2(-6, -8), Vector2(2, 3)), gold)
	g.draw_rect(Rect2(at + Vector2(4, -8), Vector2(2, 3)), gold)
	g.draw_rect(Rect2(at + Vector2(-1, -3), Vector2(2, 2)), dark)
	_box(g, Rect2(at + Vector2(-3, -1), Vector2(6, 2)), dark)
	g.draw_rect(Rect2(at + Vector2(-3, -8), Vector2(1, 4)), Color(1, 1, 1, 0.7))


static func _flag(g: Game, hand: Vector2, kit: Array, t: float) -> void:
	g.draw_line(hand, hand + Vector2(0, -24), Color("#d8d4e8"), 1.0)
	for i in 6:
		var wave := sin(t * 9.0 + i * 0.8) * 1.5
		var x := hand.x + 1.0 + i * 2.0
		g.draw_rect(Rect2(x, hand.y - 24.0 + wave, 2, 4), kit[0])
		g.draw_rect(Rect2(x, hand.y - 20.0 + wave, 2, 3), kit[1])


static func _boombox(g: Game, at: Vector2, t: float) -> void:
	var pulse := 1.0 if int(t * 4.0) % 2 == 0 else 0.0
	g.draw_line(at + Vector2(-4, -6), at + Vector2(4, -6), Color("#8a84a0"), 1.0)
	_box(g, Rect2(at + Vector2(-9, -5), Vector2(18, 10)), Color("#3b3550"))
	for s: float in [-1.0, 1.0]:
		g.draw_circle(at + Vector2(s * 5.0, 0), 3.0 + pulse, Color("#8a84a0"))
		g.draw_circle(at + Vector2(s * 5.0, 0), 2.0 + pulse * 0.5, Color("#1a1423"))
	g.draw_rect(Rect2(at + Vector2(-2, -3), Vector2(4, 2)), Color("#59e6f0"))


static func _balloons(g: Game, hand: Vector2, t: float) -> void:
	var cols := [Color("#ff4a3d"), Color("#ffe14d"), Color("#3d8bff")]
	for i in 3:
		var bp := hand + Vector2(-6.0 + i * 6.0, -26.0 - (i % 2) * 5.0 + sin(t * 3.0 + i) * 1.5)
		g.draw_line(hand, bp + Vector2(0, 4), Color(1, 1, 1, 0.6), 1.0)
		g.draw_circle(bp, 5.0, Art.OUTLINE)
		g.draw_circle(bp, 4.0, cols[i])
		g.draw_rect(Rect2(bp + Vector2(-2, -2), Vector2(1, 2)), Color(1, 1, 1, 0.7))


static func _discoball(g: Game, at: Vector2, t: float) -> void:
	g.draw_line(at + Vector2(0, -40), at + Vector2(0, -8), Color("#8a84a0"), 1.0)
	g.draw_circle(at, 9.0, Art.OUTLINE)
	g.draw_circle(at, 8.0, Color("#c9c9d6"))
	var cols := [Color.WHITE, Color("#8a84a0"), Color("#59e6f0"), Color("#ff5fd2")]
	for i in 4:
		for j in 4:
			var o := Vector2(-6.0 + i * 3.0, -6.0 + j * 3.0)
			if (o + Vector2(1, 1)).length() < 7.5:
				g.draw_rect(Rect2(at + o, Vector2(2, 2)), cols[(i + j + int(t * 8.0)) % cols.size()])
