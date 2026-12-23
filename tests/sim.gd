extends SceneTree
## Headless checks. Run with:  godot --headless --script res://tests/sim.gd
## 1. Plays full CPU-vs-CPU matches and reports the numbers.
## 2. Drives the human input path with synthetic button presses.

var failures := 0


func _init() -> void:
	Controls.setup()
	_sim_matches()
	_test_controls()
	_test_comet_styles()
	_test_cup()
	_test_holder_control()
	_test_keeper_range()
	_test_keeper_play()
	_test_goal_cutscene()
	_test_shot_styles()
	_test_one_touch()
	_test_backyard_kids()
	print("RESULT: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


func _new_game(cfg: Dictionary) -> Game:
	var g := Game.new()
	g.setup(cfg)
	return g


func _sim_matches() -> void:
	print("--- CPU vs CPU, 3 minute matches ---")
	var total_goals := 0
	var n := 0
	for diff in 3:
		for pair in [[0, 1], [2, 3], [1, 2], [3, 4], [4, 5], [5, 0]]:
			seed(1000 + diff * 10 + n)
			var g := _new_game({"team0": pair[0], "team1": pair[1], "difficulty": diff, "arena": n % 3, "minutes": 3})
			var ticks := 0
			var stuck := 0.0
			var max_stuck := 0.0
			var last_ball := g.ball.pos
			var broke_bounds := false
			while not g.over and ticks < 60 * 60 * 12:
				g.step(1.0 / 60.0)
				ticks += 1
				if g.phase == Game.Phase.PLAY:
					if g.ball.pos.distance_to(last_ball) < 0.05:
						stuck += 1.0 / 60.0
						max_stuck = maxf(max_stuck, stuck)
					else:
						stuck = 0.0
				last_ball = g.ball.pos
				for p: Player in g.players:
					if p.pos.x < 0 or p.pos.x > Data.W or p.pos.y < 0 or p.pos.y > Data.H:
						broke_bounds = true
			var s: Dictionary = g.stats
			print("  %-5s %s %d-%d %s | shots %d/%d saves %d/%d perf %d/%d comets %d/%d tackles %d/%d bonks %d/%d items %d/%d passes %d/%d stuck %.1fs" % [
				Data.DIFFICULTY[diff]["name"], g.teams[0]["short"], g.score[0], g.score[1], g.teams[1]["short"],
				s["shots"][0], s["shots"][1], s["saves"][0], s["saves"][1], s["perfects"][0], s["perfects"][1],
				s["comets"][0], s["comets"][1], s["tackles"][0], s["tackles"][1], s["bonks"][0], s["bonks"][1],
				s["items"][0], s["items"][1], s["passes"][0], s["passes"][1], max_stuck])
			_check(g.over, "match ends")
			_check(not broke_bounds, "players stay on the pitch")
			_check(max_stuck < 6.0, "ball never sits idle for 6s")
			_check(g.score[0] != g.score[1], "a winner is decided")
			total_goals += g.score[0] + g.score[1]
			n += 1
			g.free()
	var avg := float(total_goals) / n
	print("  average goals per match: %.1f" % avg)
	_check(avg >= 2.0 and avg <= 12.0, "scoring rate is sensible")


func _test_holder_control() -> void:
	print("--- control follows the ball ---")
	seed(77)
	var g := _new_game({"team0": 0, "team1": 3, "humans": [["p1_"], []], "difficulty": 1, "minutes": 2})
	var ticks := 0
	var bad := 0
	var held := 0
	while not g.over and ticks < 60 * 200:
		# Let the AI drive the human team's controlled player too.
		g.humans[0] = []
		AI.think_team(g, 0, 0.0)
		g.humans[0] = ["p1_"]
		g.step(1.0 / 60.0)
		ticks += 1
		var h := g.ball.holder
		if g.phase == Game.Phase.PLAY and h != null and h.team == 0 and h.role != Player.Role.KEEPER:
			held += 1
			if g.active[0] != h:
				bad += 1
	_check(held > 200 and bad == 0, "the ball carrier is always the controlled player (%d ticks with the ball, %d wrong)" % [held, bad])
	g.free()


func _test_keeper_range() -> void:
	print("--- keeper vs shot distance ---")
	var goals := {}
	for dist in [110.0, 380.0]:
		seed(9)
		var scored := 0
		for attempt in 60:
			var g := _new_game({"team0": 1, "team1": 2, "difficulty": 1, "minutes": 3})
			g._kickoff(0)
			_run_to_play(g)
			for q: Player in g.team_players[1]:
				if q.role != Player.Role.KEEPER:
					q.state = Player.State.STUN
					q.st = 999.0
			var sh: Player = g.team_players[0][0]
			sh.pos = Vector2(Data.W - dist, Data.H / 2.0 + randf_range(-40.0, 40.0))
			g.ball.holder = sh
			sh.charge = 0.6
			g._shoot(sh)
			var guard := 0
			while g.phase == Game.Phase.PLAY and g.ball.shot_kind > 0 and guard < 240:
				g.step(1.0 / 60.0)
				guard += 1
			if g.score[0] == 1:
				scored += 1
			g.free()
		goals[dist] = scored
		print("  charged shots from %d px: %d/60 scored" % [int(dist), scored])
	_check(goals[110.0] > goals[380.0] + 8, "close shots beat the keeper far more often than long ones")


func _test_keeper_play() -> void:
	print("--- keeper positioning and shoves ---")
	seed(3)
	# Team 1's keeper defends the right-hand goal (x = W).
	var g := _new_game({"team0": 1, "team1": 2, "humans": [["p1_"], []], "difficulty": 1, "minutes": 3})
	g._kickoff(0)
	_run_to_play(g)
	var k: Player = g.keepers[1]
	var att: Player = g.team_players[0][0]
	for q: Player in g.players:
		if q != k and q != att:
			q.state = Player.State.STUN
			q.st = 999.0
	att.pos = Vector2(Data.W - 210.0, Data.H / 2.0)
	g.ball.holder = att
	for i in 90:
		att.state = Player.State.RUN
		att.vel = Vector2.ZERO
		att.pos = Vector2(Data.W - 210.0, Data.H / 2.0)
		g.step(1.0 / 60.0)
	var off_line := Data.W - k.pos.x
	_check(off_line > 24.0, "keeper steps off the line for a central attacker (%.0f px out)" % off_line)
	att.pos = Vector2(Data.W - 60.0, 30.0)
	for i in 90:
		att.state = Player.State.RUN
		att.vel = Vector2.ZERO
		att.pos = Vector2(Data.W - 60.0, 30.0)
		g.step(1.0 / 60.0)
	var near_post: bool = k.pos.y < Data.H / 2.0 - Data.MOUTH + 16.0 and Data.W - k.pos.x < 20.0
	_check(near_post, "keeper covers the near post for a wide attacker (%.0f, %.0f)" % [k.pos.x, k.pos.y])
	# Walk the attacker right up to the keeper.
	k.cool_check = 0.0
	att.state = Player.State.RUN
	att.pos = k.pos + Vector2(-10.0, 0.0)
	g.ball.holder = att
	g.step(1.0 / 60.0)
	_check(att.state == Player.State.STUN and g.ball.holder != att, "keeper shoves over an attacker who crowds him")
	g.free()


func _test_goal_cutscene() -> void:
	print("--- goal celebration and replay ---")
	seed(21)
	var names := {}
	for attempt in 40:
		var g := _new_game({"team0": attempt % Data.TEAMS.size(), "team1": 2, "humans": [["p1_"], []], "difficulty": 1, "minutes": 3})
		g._kickoff(0)
		_run_to_play(g)
		_ticks(g, 120)
		g._goal_scored(0)
		names[g.cel[0]] = true
		if attempt == 0:
			_check(g.phase == Game.Phase.GOAL and g.cel.size() >= 3, "a goal starts a celebration (%s)" % g.cel[0])
			_ticks(g, 60)
			_hold("p1_pass", 2, g)
			_check(g.phase == Game.Phase.REPLAY, "J skips the celebration into the replay")
			_ticks(g, 30)
			_hold("p1_pass", 2, g)
			_ticks(g, 1)
			_check(g.phase == Game.Phase.READY, "J skips the replay to the kickoff")
		elif attempt == 1:
			var guard := 0
			var saw_replay := false
			var cine_before_replay := false
			while g.phase != Game.Phase.READY and guard < 60 * 15:
				g.step(1.0 / 60.0)
				if g.cine and g.zoom > 1.5 and not saw_replay:
					cine_before_replay = true
				saw_replay = saw_replay or g.phase == Game.Phase.REPLAY
				guard += 1
			_check(cine_before_replay, "the celebration plays as a zoomed cutscene before the replay")
			_check(saw_replay and g.phase == Game.Phase.READY, "unskipped, the celebration and replay play out (%.1fs)" % (guard / 60.0))
		g.free()
	var per_team := 0
	for t: Dictionary in Data.TEAMS:
		per_team += (t["celebrations"] as Array).size()
	_check(per_team == 5 * Data.TEAMS.size(), "five celebrations for each team")
	_check(names.size() >= 15, "celebrations are picked at random (%d different seen)" % names.size())


func _test_shot_styles() -> void:
	print("--- shot styles ---")
	seed(8)
	var g := _new_game({"team0": 1, "team1": 2, "humans": [["p1_"], []], "difficulty": 1, "minutes": 3})
	var counts := {"STRAIGHT": 0, "CURVE": 0, "TRIVELA": 0}
	for i in 400:
		counts[g.pick_shot_style()] += 1
	_check(counts["STRAIGHT"] > 100 and counts["CURVE"] > 80 and counts["TRIVELA"] > 60,
		"normal shots are a random mix %s" % str(counts))
	var bends := {}
	for style: String in ["STRAIGHT", "CURVE", "TRIVELA"]:
		g._kickoff(0)
		_run_to_play(g)
		var att: Player = g.team_players[0][0]
		for q: Player in g.players:
			if q != att:
				q.state = Player.State.STUN
				q.st = 999.0
				q.pos.y = 20.0
		att.state = Player.State.RUN
		att.pos = Vector2(Data.W - 190.0, Data.H / 2.0 + 60.0)
		att.i_move = Vector2(0, -1)   # aim at the top post
		att.charge = 0.85
		g.ball.holder = att
		g._shoot(att, style)
		var start := g.ball.pos
		var path: Array[Vector2] = []
		var most := 0.0
		var cross_y := -1.0
		for t in 90:
			g.step(1.0 / 60.0)
			if cross_y < 0.0:
				path.append(g.ball.pos)
			if cross_y < 0.0 and g.ball.pos.x >= Data.W - 1.0:
				cross_y = g.ball.pos.y
			if g.phase != Game.Phase.PLAY:
				break
		# Furthest the ball strayed from the straight line between strike and goal line.
		var line := (path[path.size() - 1] - start).normalized()
		for pt: Vector2 in path:
			var off := (pt - start).cross(line)
			if absf(off) > absf(most):
				most = off
		bends[style] = most
		var on_target := absf(cross_y - Data.H / 2.0) < Data.MOUTH + 12.0
		_check(on_target, "%s shot still reaches the goal (crossed at y %.0f, bent %.0f px)" % [style, cross_y, most])
	_check(absf(bends["STRAIGHT"]) < 4.0, "straight shots fly straight")
	_check(absf(bends["CURVE"]) > 8.0 and absf(bends["TRIVELA"]) > 8.0, "curves and trivelas bend")
	_check(signf(bends["CURVE"]) != signf(bends["TRIVELA"]), "a trivela bends the opposite way to a curve")
	g.free()


func _test_one_touch() -> void:
	print("--- one-time passes and shots ---")
	seed(12)
	for kind: String in ["SHOT", "PASS", "THRU"]:
		var g := _new_game({"team0": 1, "team1": 2, "humans": [["p1_"], []], "difficulty": 1, "minutes": 3})
		g._kickoff(0)
		_run_to_play(g)
		var a: Player = g.team_players[0][1]
		var r: Player = g.team_players[0][0]
		for q: Player in g.team_players[1]:
			q.state = Player.State.STUN
			q.st = 999.0
			q.pos.y = 15.0
		a.pos = Vector2(Data.W - 330.0, Data.H / 2.0 + 70.0)
		r.pos = Vector2(Data.W - 190.0, Data.H / 2.0 - 10.0)
		a.state = Player.State.RUN
		r.state = Player.State.RUN
		g.ball.holder = a
		g._set_active(0, a)
		a.facing = (r.pos - a.pos).normalized()
		g._pass(a, false)
		var receiver: Player = g.ball.pass_target
		_ticks(g, 4)
		_check(g.active[0] == receiver, "%s: control jumps to the receiver" % kind)
		var action := {"SHOT": "p1_shoot", "PASS": "p1_pass", "THRU": "p1_lob"}[kind] as String
		_hold(action, 3, g)
		var queued := receiver.one_touch
		var slid := receiver.state == Player.State.SLIDE or receiver.state == Player.State.CHECK
		_check(queued == kind and not slid, "%s: pressing it on an incoming pass lines up a first-time %s (not a tackle)" % [kind, kind.to_lower()])
		var held_ever := false
		var struck := false
		for t in 120:
			g.step(1.0 / 60.0)
			if g.ball.holder == receiver:
				held_ever = true
			if g.ball.last_touch == receiver and g.ball.holder == null:
				struck = true
				break
		if kind == "SHOT":
			_check(struck and not held_ever and g.ball.one_timer and g.ball.vel.x > 0.0, "one-timer shot goes straight at goal without stopping the ball")
		else:
			var m: Player = g.ball.pass_target
			_check(struck and not held_ever and m != null and m != receiver and g.ball.pass_from == receiver, "one-touch %s goes straight on to a teammate" % kind.to_lower())
		g.free()
	# The CPU uses them too.
	var total := 0
	for i in 5:
		var cg := _new_game({"team0": i, "team1": (i + 1) % Data.TEAMS.size(), "difficulty": 2, "minutes": 3})
		cg._kickoff(0)
		for t in 60 * 150:
			cg.step(1.0 / 60.0)
		total += int(cg.stats["one_timers"][0]) + int(cg.stats["one_timers"][1])
		cg.free()
	_check(total > 0, "the CPU hits one-timers too (%d in five long spells of play)" % total)


func _test_backyard_kids() -> void:
	print("--- backyard kids ---")
	seed(31)
	var kid := Data.TEAMS.size() - 1
	var g := _new_game({"team0": kid, "team1": 1, "humans": [["p1_"], []], "difficulty": 1, "minutes": 3})
	var squad: Array = g.team_players[0]
	var styles: Array = []
	for p: Player in squad:
		styles.append(p.species + "/" + p.style)
	_check(styles == ["girl/", "batboy/bat", "goofy/racket", "brawler/brawler", "baby/baby"], "squad is the striker, bat, racket, brawler and baby %s" % str(styles))
	var girl: Player = squad[0]
	var best := true
	for p: Player in g.players:
		if p != girl and (p.speed >= girl.speed or p.power >= girl.power):
			best = false
	_check(best, "the striker is faster and stronger than everyone else")
	# Brawler body slam flattens a cluster.
	g._kickoff(0)
	_run_to_play(g)
	var br: Player = squad[3]
	br.pos = Vector2(300, 200)
	br.facing = Vector2(1, 0)
	br.state = Player.State.RUN
	br.cool_slide = 0.0
	br.e_shoot = true
	var foes: Array = g.team_players[1]
	(foes[0] as Player).pos = Vector2(358, 196)
	(foes[1] as Player).pos = Vector2(358, 206)
	for q: Player in foes:
		if q.role != Player.Role.KEEPER:
			q.state = Player.State.RUN
			q.speed = 0.0   # stand still for the test
	g.ball.holder = foes[0]
	g._actions(br, 1.0 / 60.0)
	var airborne := false
	for t in 50:
		g.step(1.0 / 60.0)
		airborne = airborne or br.z > 4.0
	var flat := (foes[0] as Player).state == Player.State.STUN and (foes[1] as Player).state == Player.State.STUN
	_check(airborne and flat, "the body slam leaps and flattens both opponents")
	# Brawler punch knocks the carrier down.
	g._kickoff(0)
	_run_to_play(g)
	br.pos = Vector2(300, 200)
	br.facing = Vector2(1, 0)
	br.state = Player.State.CHECK
	br.st = 0.14
	var carrier: Player = foes[0]
	carrier.state = Player.State.RUN
	carrier.pos = Vector2(310, 200)
	g.ball.holder = carrier
	g._contacts(br)
	_check(carrier.state == Player.State.STUN and g.ball.holder != carrier, "a punch knocks the carrier flat")
	# Bat reaches further than a normal standing tackle.
	var bat: Player = squad[1]
	_check(bat.style == "bat", "top wing swings a bat")
	var baby: Player = squad[4]
	_check(baby.role == Player.Role.KEEPER and baby.style == "baby", "the keeper is the giant baby")
	var names: Array = []
	for p: Player in squad:
		names.append(p.pname)
	_check(names == ["LINNAEA", "LIAM", "JACE", "JARED", "BIG BABY"], "the kids have their names %s" % str(names))
	g._kickoff(0)
	_run_to_play(g)
	g.ball.last_touch = girl
	g._goal_scored(0)
	_check(g.banner == "LINNAEA SCORES!", "a goal by Linnaea is called \"LINNAEA SCORES!\" (%s)" % g.banner)
	_check(g.cel_by == "LINNAEA", "the cutscene credits Linnaea")
	Celebration.stage(g)
	_check(g.cel_crew.has(squad[4]) and g.cel_crew.size() == 5, "Big Baby joins the Kids' celebration")
	g._kickoff(0)
	_run_to_play(g)
	g.ball.last_touch = squad[4]
	g._goal_scored(0)
	_check(g.cel_by == "BIG BABY" and g.banner == "BIG BABY SCORES!", "a Big Baby goal credits Big Baby, not the captain (%s)" % g.cel_by)
	g._kickoff(1)
	_run_to_play(g)
	g.ball.last_touch = g.team_players[1][0]
	g._goal_scored(0)
	_check(g.cel_by == "", "an own goal by the other team credits nobody")
	g.free()
	# Mirror match: the away side wears its alt kit, and its goals are celebrated in it.
	var m := _new_game({"team0": kid, "team1": kid, "humans": [[], []], "difficulty": 1, "minutes": 3})
	m._kickoff(0)
	_run_to_play(m)
	m.ball.last_touch = m.team_players[1][0]
	m._goal_scored(1)
	var alt: Array = Data.TEAMS[kid]["alt"]
	_check(m.team_kit(1) == alt and m.banner_col.is_equal_approx((alt[0] as Color).lightened(0.25)), "a mirror-match away goal uses the alt kit colours")
	m.free()


func _run_to_play(g: Game) -> void:
	var guard := 0
	while g.phase != Game.Phase.PLAY and guard < 600:
		g.step(1.0 / 60.0)
		guard += 1


func _ticks(g: Game, n: int) -> void:
	for i in n:
		g.step(1.0 / 60.0)


func _hold(action: String, n: int, g: Game) -> void:
	Input.action_press(action)
	_ticks(g, n)
	Input.action_release(action)


func _test_controls() -> void:
	print("--- human controls ---")
	seed(5)
	var g := _new_game({"team0": 1, "team1": 2, "humans": [["p1_", "p2_"], []], "difficulty": 0, "minutes": 3})
	g.kick_team = 0
	g._kickoff(0)
	_run_to_play(g)
	var cap: Player = g.team_players[0][0]
	_check(g.ball.holder == cap and g.active[0] == cap, "human starts with the kickoff")

	var x0 := cap.pos.x
	_hold("p1_right", 20, g)
	_check(cap.pos.x > x0 + 15.0, "D moves the active player right")

	# Keep AI out of the way for deterministic button tests.
	for q: Player in g.team_players[1]:
		q.state = Player.State.STUN
		q.st = 999.0
	g.ball.holder = cap

	Input.action_press("p1_shoot")
	_ticks(g, 30)
	_check(cap.charging and cap.charge > 0.3, "holding K charges a shot")
	Input.action_release("p1_shoot")
	_ticks(g, 2)
	_check(g.ball.holder != cap and g.ball.vel.length() > 100.0, "releasing K fires the ball")

	# Pass: restart from a clean kickoff so the shot's outcome can't interfere.
	g._kickoff(0)
	_run_to_play(g)
	for q: Player in g.team_players[1]:
		q.state = Player.State.STUN
		q.st = 999.0
	_ticks(g, 2)
	_hold("p1_pass", 2, g)
	var target := g.ball.pass_target
	_check(g.ball.holder != cap and target != null, "J passes to a teammate")
	_check(g.active[0] == target, "control follows the pass")
	_ticks(g, 120)
	_check(g.ball.holder != null and g.ball.holder.team == 0, "the pass arrives")

	# Lob
	var h: Player = g.ball.holder
	if h != null and h.role != Player.Role.KEEPER:
		g.active[0] = h
		_ticks(g, 2)
		_hold("p1_lob", 2, g)
		_check(g.ball.holder != h and g.ball.z <= 0.0 and g.ball.pass_target != null, "L plays a through pass along the ground")
	_ticks(g, 120)

	# Slide tackle and switch without the ball
	var me: Player = g.team_players[0][1]
	var foe: Player = g.team_players[1][1]
	for q: Player in g.team_players[1]:
		q.state = Player.State.RUN
		q.st = 0.0
	g.active[0] = me
	me.state = Player.State.RUN
	me.pos = Vector2(300, 200)
	me.facing = Vector2.RIGHT
	foe.pos = Vector2(326, 200)
	foe.vel = Vector2.ZERO
	g.ball.clear_shot()
	g.ball.pass_target = null
	g.ball.holder = foe
	_ticks(g, 1)
	_hold("p1_shoot", 2, g)
	_check(me.state == Player.State.SLIDE or foe.state == Player.State.STUN, "K without the ball slides")
	_ticks(g, 18)
	_check(foe.state == Player.State.STUN and g.ball.holder != foe, "slide tackle knocks the ball loose")

	g.ball.holder = g.team_players[1][2]
	g.team_players[1][2].state = Player.State.RUN
	var was: Player = g.active[0]
	_ticks(g, 2)
	_hold("p1_pass", 2, g)
	_check(g.active[0] != was, "J without the ball switches player")

	# Item buttons
	for kind in 4:
		g.item[0] = kind
		var a: Player = g.active[0]
		a.state = Player.State.RUN
		a.z = 0.0
		_ticks(g, 1)
		_hold("p1_item", 2, g)
		_check(g.item[0] == Data.Item.NONE, "U uses %s" % Data.ITEM_NAMES[kind])
		_ticks(g, 90)

	# Standing tackle: L without the ball pokes it away cleanly (seeded, so repeatable).
	var wins := 0
	for attempt in 10:
		g._kickoff(0)
		_run_to_play(g)
		var tk: Player = g.team_players[0][1]
		var carrier: Player = g.team_players[1][1]
		for q: Player in g.team_players[1]:
			q.state = Player.State.STUN
			q.st = 999.0
		carrier.state = Player.State.RUN
		carrier.st = 0.0
		g.ball.holder = carrier
		g.active[0] = tk
		tk.state = Player.State.RUN
		tk.pos = Vector2(300, 200)
		tk.facing = Vector2.RIGHT
		carrier.pos = Vector2(312, 200)
		_ticks(g, 1)
		_hold("p1_lob", 2, g)
		_ticks(g, 10)
		if g.ball.holder == tk and carrier.state != Player.State.STUN:
			wins += 1
	_check(wins >= 4, "L without the ball is a standing tackle that steals (%d/10)" % wins)

	# Special: holding shoot on a full bar fires the comet without letting go.
	g._kickoff(0)
	_run_to_play(g)
	for q: Player in g.team_players[1]:
		q.state = Player.State.STUN
		q.st = 999.0
	var sc: Player = g.ball.holder
	sc.pos = Vector2(Data.W - 200.0, Data.H / 2.0)
	g.meter[0] = 100.0
	Input.action_press("p1_shoot")
	_ticks(g, 62)
	var fired := g.ball.comet
	Input.action_release("p1_shoot")
	_check(fired and g.meter[0] == 0.0, "holding K on a full bar fires the special")
	_ticks(g, 200)

	# Sprint: holding it is faster and drains stamina.
	g._kickoff(0)
	_run_to_play(g)
	var run: Player = g.active[0]
	run.stamina = 1.0
	Input.action_press("p1_up")
	_ticks(g, 20)
	var walk_v := run.vel.length()
	Input.action_press("p1_dash")
	_ticks(g, 20)
	var sprint_v := run.vel.length()
	Input.action_release("p1_dash")
	Input.action_release("p1_up")
	_check(sprint_v > walk_v * 1.3 and run.stamina < 0.9, "holding SPACE sprints and uses stamina (%.0f -> %.0f)" % [walk_v, sprint_v])

	# Wall bonk
	var victim: Player = g.team_players[1][3]
	victim.state = Player.State.RUN
	victim.pos = Vector2(400, 12)
	g.knock(victim, Vector2.UP, 220.0, 0.7, 0)
	var before: int = g.stats["bonks"][0]
	_ticks(g, 6)
	_check(g.stats["bonks"][0] == before + 1, "knockback into the wall bonks")
	g.free()


func _test_comet_styles() -> void:
	print("--- comet shots ---")
	for team in Data.TEAMS.size():
		seed(40 + team)
		var scored := 0
		var fired := 0
		for attempt in 12:
			var g := _new_game({"team0": team, "team1": (team + 1) % Data.TEAMS.size(), "humans": [["p1_"], []], "difficulty": 1, "minutes": 3})
			g._kickoff(0)
			_run_to_play(g)
			var cap: Player = g.team_players[0][0]
			cap.pos = Vector2(Data.W - 180.0, Data.H / 2.0)
			g.meter[0] = 100.0
			g.active[0] = cap
			g.ball.holder = cap
			cap.charging = true
			cap.charge = 1.0
			g._shoot(cap)
			if g.ball.comet:
				fired += 1
			var guard := 0
			while g.phase == Game.Phase.PLAY and g.ball.comet and guard < 300:
				g.step(1.0 / 60.0)
				guard += 1
			if g.score[0] == 1:
				scored += 1
			g.free()
		print("  %s: fired %d/12, scored %d/12" % [Data.TEAMS[team]["comet_name"], fired, scored])
		_check(fired == 12, "%s fires with a full meter" % Data.TEAMS[team]["comet_name"])
		_check(scored >= 8, "%s usually scores" % Data.TEAMS[team]["comet_name"])


func _test_cup() -> void:
	print("--- clobber cup ---")
	for team in Data.TEAMS.size():
		seed(70 + team)
		var c := Cup.new()
		c.start(team)
		# Three different rivals, drawn from the other teams.
		var rivals := c.seeds.slice(1)
		var fair := rivals.size() == 3
		for r: int in rivals:
			fair = fair and r != team and r >= 0 and r < Data.TEAMS.size() and rivals.count(r) == 1
		_check(c.seeds[0] == team and fair, "%s cup draws three other teams" % Data.TEAMS[team]["short"])
		_check(c.arenas[0] != c.arenas[1], "semi and final use different arenas")

		# Win the semi, then the final.
		var semi_opp := c.next_opponent()
		c.record(3, 1)
		_check(c.stage == Cup.Round.FINAL and c.results.size() == 2, "semi win reaches the final")
		var fin := c.next_opponent()
		_check(fin == Cup.winner(c.results[1]) and fin != semi_opp and fin != team, "final is against the other semi's winner")
		c.record(2, 1, true)
		_check(c.won() and c.champion() == team and c.results[2]["ot"], "winning the final wins the cup")

		# Lose the semi: the cup still finishes with a champion.
		var c2 := Cup.new()
		c2.start(team)
		c2.record(0, 2)
		_check(c2.stage == Cup.Round.DONE and not c2.won(), "semi loss knocks you out")
		_check(c2.results.size() == 3 and c2.champion() != team and c2.champion() >= 0, "the cup still crowns a champion")

	seed(99)
	var draws := 0
	for i in 500:
		var r := Cup.simulate(i % 4, (i + 1) % 4)
		if r["sa"] == r["sb"]:
			draws += 1
	_check(draws == 0, "off-screen matches never end level")

	# A real cup match runs through Game with the cup's opponent and arena.
	seed(123)
	var c3 := Cup.new()
	c3.start(0)
	var g := _new_game({"team0": 0, "team1": c3.next_opponent(), "difficulty": 1, "arena": c3.next_arena(), "minutes": 1})
	var ticks := 0
	var got: Dictionary = {}
	g.finished.connect(func(res: Dictionary) -> void: got.merge(res))
	while not g.over and ticks < 60 * 60 * 6:
		g.step(1.0 / 60.0)
		ticks += 1
	_check(not got.is_empty() and got.has("overtime"), "match result reports overtime")
	c3.record(got["score"][0], got["score"][1], got["overtime"])
	_check(c3.results[0]["b"] == c3.seeds[1], "cup records the match it played")
	g.free()
