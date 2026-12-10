class_name AI
## Team brains. AI writes the same intents a human would, so it plays by the same rules.

static func think_team(g: Game, team: int, dt: float) -> void:
	var skill: Dictionary = g.skill[team]
	var mates: Array = g.team_players[team]
	var b: Ball = g.ball
	var look := b.pos + b.vel * 0.25
	var holder := b.holder

	# Rank outfielders by distance to the ball.
	var ranked: Array = []
	for p: Player in mates:
		if p.role != Player.Role.KEEPER and p.state != Player.State.STUN:
			ranked.append(p)
	ranked.sort_custom(func(x: Player, y: Player) -> bool:
		return x.pos.distance_squared_to(look) < y.pos.distance_squared_to(look))

	var chaser: Player = ranked[0] if ranked.size() > 0 else null
	var second: Player = ranked[1] if ranked.size() > 1 else null
	# When a human is already nearest, teammates stop crowding the ball.
	if chaser != null and chaser.is_human:
		chaser = null

	for p: Player in mates:
		if p.is_human:
			continue
		if p.role == Player.Role.KEEPER:
			_keeper(g, p, skill)
			continue
		p.i_shoot = false
		if p.state != Player.State.RUN:
			p.i_move = Vector2.ZERO
			continue
		if holder == p:
			_attack(g, p, skill, dt)
		elif b.pass_target == p and b.holder == null:
			_go(p, b.pos + b.vel * 0.2)
		elif holder != null and holder.team == team:
			_support(g, p)
		elif p == chaser:
			_chase(g, p, skill, dt)
		elif p == second and holder != null:
			_cut_off(g, p)
		else:
			_formation(g, p)
	_items(g, team, skill, dt)


static func _go(p: Player, target: Vector2, ease_px := 6.0) -> void:
	var to := target - p.pos
	var d := to.length()
	p.i_move = Vector2.ZERO if d < ease_px else to / d


static func _spot(g: Game, p: Player, push := 0.0) -> Vector2:
	var b: Ball = g.ball
	var s := g.attack_dir(p.team)
	var ball_n := b.pos.x / Data.W
	if s < 0.0:
		ball_n = 1.0 - ball_n
	var x := p.home.x + (ball_n - 0.5) * 0.55 + push
	x = clampf(x, 0.08, 0.93)
	var y := p.home.y + (b.pos.y / Data.H - 0.5) * 0.28
	var wx := x * Data.W if s > 0.0 else (1.0 - x) * Data.W
	return Vector2(wx, clampf(y, 0.08, 0.92) * Data.H)


static func _formation(g: Game, p: Player) -> void:
	_go(p, _spot(g, p), 10.0)


static func _support(g: Game, p: Player) -> void:
	var spot := _spot(g, p, 0.14)
	# Slide away from the closest defender so there's a passing lane.
	var near := g.nearest_opponent(p)
	if near != null:
		var gap := p.pos.distance_to(near.pos)
		if gap < 50.0:
			spot += (p.pos - near.pos).normalized() * (50.0 - gap)
	_go(p, spot, 10.0)


static func _cut_off(g: Game, p: Player) -> void:
	var own := Vector2(g.own_goal_x(p.team), Data.H / 2.0)
	_go(p, g.ball.pos.lerp(own, 0.32), 8.0)


static func _chase(g: Game, p: Player, skill: Dictionary, dt: float) -> void:
	var b: Ball = g.ball
	var holder := b.holder
	if holder == null:
		_go(p, b.pos + b.vel * 0.22, 1.0)
		if p.pos.distance_to(b.pos) > 110.0 and p.stamina > 0.7 and randf() < dt * 2.0:
			p.e_dash = true
		return
	var lead := holder.pos + holder.vel * 0.2
	_go(p, lead, 1.0)
	var d := p.pos.distance_to(holder.pos)
	if d > 34.0:
		p.react_t = 0.0
		return
	p.react_t += dt
	if p.react_t < float(skill["react"]):
		return
	if d < 30.0 and d > 10.0 and p.cool_slide <= 0.0 and randf() < float(skill["tackle"]) * dt * 3.0:
		p.facing = (lead - p.pos).normalized()
		p.e_shoot = true
		p.react_t = 0.0
	elif d <= 15.0 and p.cool_check <= 0.0 and randf() < float(skill["tackle"]) * dt * 3.5:
		p.facing = (holder.pos - p.pos).normalized()
		p.e_lob = true
		p.react_t = 0.0


static func _attack(g: Game, p: Player, skill: Dictionary, dt: float) -> void:
	var s := g.attack_dir(p.team)
	var goal := Vector2(g.enemy_goal_x(p.team), Data.H / 2.0)
	var to_goal := goal - p.pos
	var dist := to_goal.length()
	var near := g.nearest_opponent(p)
	var near_d := 999.0 if near == null else p.pos.distance_to(near.pos)

	if p.charging:
		p.i_shoot = p.charge < p.charge_target
		p.i_move = Vector2(s * 0.4, p.aim)
		return

	var want := to_goal / maxf(dist, 1.0)
	if near != null and near_d < 52.0:
		var away := (p.pos - near.pos).normalized()
		want = (want + away * clampf((52.0 - near_d) / 26.0, 0.0, 1.3)).normalized()
	# Keep off the side walls.
	if p.pos.y < 24.0:
		want.y = absf(want.y) + 0.4
	elif p.pos.y > Data.H - 24.0:
		want.y = -absf(want.y) - 0.4
	p.i_move = want.normalized()

	p.hold_t += dt
	p.think -= dt
	if p.think > 0.0:
		return
	p.think = randf_range(0.1, 0.24)

	var comet_ready: bool = g.meter[p.team] >= 100.0 and randf() < float(skill["comet"])
	var rng: float = float(skill["range"]) + 25.0
	if comet_ready:
		rng = 390.0
	if dist < rng and (near_d > 20.0 or randf() < 0.4):
		p.i_shoot = true
		p.e_shoot = true
		if comet_ready:
			p.charge_target = 1.1   # hold until the special fires itself
		elif randf() < float(skill["perfect"]):
			p.charge_target = randf_range(Data.PERFECT_LO + 0.015, Data.PERFECT_HI - 0.02)
		else:
			p.charge_target = randf_range(0.4, 0.76)
		# Aim for the side the keeper isn't covering.
		var k: Player = g.keepers[1 - p.team]
		p.aim = -0.85 if k.pos.y > Data.H / 2.0 else 0.85
		if absf(k.pos.y - Data.H / 2.0) < 6.0 and randf() < 0.5:
			p.aim = -p.aim
		return
	var mate := g.best_mate(p, Vector2(s, 0.0))
	if mate == null:
		return
	if near_d < 34.0 and randf() < 0.45:
		_pass_to(p, mate, near_d, near)
		return
	if near_d < 28.0 and p.cool_dash <= 0.0 and randf() < 0.3:
		p.e_dash = true
		return
	if p.hold_t > p.pass_after:
		_pass_to(p, mate, near_d, near)


static func _pass_to(p: Player, mate: Player, near_d: float, near: Player) -> void:
	p.i_move = (mate.pos - p.pos).normalized()
	# Lob when the defender is standing on the lane.
	var lane_blocked := false
	if near != null and near_d < 44.0:
		var to_m := (mate.pos - p.pos).normalized()
		lane_blocked = to_m.dot((near.pos - p.pos).normalized()) > 0.75
	if lane_blocked or randf() < 0.12:
		p.e_lob = true
	else:
		p.e_pass = true
	p.hold_t = 0.0
	p.pass_after = randf_range(0.9, 2.6)


static func _items(g: Game, team: int, _skill: Dictionary, dt: float) -> void:
	if g.item[team] == Data.Item.NONE:
		return
	if g.humans[team].size() > 0:
		return
	g.item_think[team] -= dt
	if g.item_think[team] > 0.0:
		return
	g.item_think[team] = randf_range(0.5, 1.2)
	var b: Ball = g.ball
	var user: Player = b.holder if b.holder != null and b.holder.team == team else null
	if user == null:
		var best := 9e9
		for p: Player in g.team_players[team]:
			if p.role == Player.Role.KEEPER or not p.can_act():
				continue
			var d := p.pos.distance_squared_to(b.pos)
			if d < best:
				best = d
				user = p
	if user == null:
		return
	var near := g.nearest_opponent(user)
	var near_d := 999.0 if near == null else user.pos.distance_to(near.pos)
	var they_have: bool = b.holder != null and b.holder.team != team
	var use := false
	match g.item[team]:
		Data.Item.SODA:
			use = b.holder == user
		Data.Item.SNOW:
			use = they_have or near_d < 80.0
		Data.Item.BOMB:
			use = near_d < 70.0 and near_d > 26.0
			if use:
				user.facing = (near.pos - user.pos).normalized()
		Data.Item.SPRING:
			use = near_d < 60.0
	if use:
		user.e_item = true


## Keeper positioning: stand on the line from the ball to the middle of the goal, come
## further off the line when the ball is central (to narrow the angle) and hug the near
## post when it's wide. Rush loose balls and close down a dribbler bearing in on goal.
static func _keeper(g: Game, k: Player, skill: Dictionary) -> void:
	k.i_shoot = false
	if k.state != Player.State.RUN:
		k.i_move = Vector2.ZERO
		return
	var b: Ball = g.ball
	var gx := g.own_goal_x(k.team)
	var s := g.attack_dir(k.team)
	var goal := Vector2(gx, Data.H / 2.0)
	var to_ball := b.pos - goal
	var d := to_ball.length()
	var dir := to_ball / maxf(d, 1.0)
	if dir.x * s < 0.15:
		dir = Vector2(s * 0.15, signf(dir.y) if dir.y != 0.0 else 1.0).normalized()
	var central := absf(dir.x)          # 1 = straight on, 0 = from the corner flag
	var out := lerpf(10.0, 38.0, central)
	if d > 420.0:
		out = 30.0                       # ball far away: relaxed, a step off the line
	elif d < 170.0:
		out += (170.0 - d) * 0.12 * central   # attacker closing in centrally: step up
	var target := goal + dir * out
	# From wide angles, shut the near post.
	var post_lean := clampf((1.0 - central) * 1.5, 0.0, 1.0)
	target.y = lerpf(target.y, Data.H / 2.0 + signf(dir.y) * (Data.MOUTH - 8.0), post_lean)
	target.y = clampf(target.y, Data.H / 2.0 - Data.MOUTH + 6.0, Data.H / 2.0 + Data.MOUTH - 6.0)

	if b.holder == null and b.shot_kind > 0 and b.shot_team != k.team and absf(b.vel.x) > 1.0:
		# Follow the ball's flight forward (bend included) to where it meets the keeper's line.
		var tt := -1.0
		var pp := b.pos
		var pv := b.vel
		var bt := b.bend_t
		for i in 48:
			if (k.pos.x - pp.x) * signf(b.vel.x) <= 0.0:
				tt = i / 60.0
				break
			if bt > 0.0:
				pv = pv.rotated(b.bend / 60.0)
				bt -= 1.0 / 60.0
			pp += pv / 60.0
		if tt > 0.0 and tt < 0.75:
			var pred := pp.y
			pred = clampf(pred, Data.H / 2.0 - Data.MOUTH - 8.0, Data.H / 2.0 + Data.MOUTH + 8.0)
			target.y = pred
			if tt < 0.32 and absf(pred - k.pos.y) > 10.0 and not (k in b.beaten):
				k.state = Player.State.DIVE
				k.st = 0.42
				k.vel = Vector2(0.0, signf(pred - k.pos.y)) * 225.0 * float(skill["keeper"])
				k.facing = Vector2(s, 0.0)
				return
	elif b.holder == null and b.shot_kind == 0 and absf(b.pos.x - gx) < 100.0 and absf(b.pos.y - Data.H / 2.0) < 100.0:
		# Rush a loose ball in the box when no attacker will get there first.
		var mine := k.pos.distance_to(b.pos)
		var near := g.nearest_opponent_to(b.pos, k.team)
		if near == null or near.pos.distance_to(b.pos) > mine * 0.8:
			target = b.pos
	elif b.holder != null and b.holder.team != k.team and d < 120.0 and central > 0.5:
		# One-on-one: charge the dribbler to smother the shot.
		target = b.holder.pos + b.holder.vel * 0.15
	# Never wander out of the penalty box.
	target.x = gx + s * clampf((target.x - gx) * s, 4.0, 100.0)
	target.y = clampf(target.y, Data.H / 2.0 - 100.0, Data.H / 2.0 + 100.0)
	_go(k, target, 2.0)
