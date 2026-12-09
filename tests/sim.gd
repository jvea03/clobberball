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
		for pair in [[0, 1], [2, 3], [1, 2], [3, 0]]:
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
		_check(g.ball.z > 0.0 or g.ball.vz != 0.0, "L lobs the ball into the air")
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
			var g := _new_game({"team0": team, "team1": (team + 1) % 4, "humans": [["p1_"], []], "difficulty": 1, "minutes": 3})
			g._kickoff(0)
			_run_to_play(g)
			var cap: Player = g.team_players[0][0]
			cap.pos = Vector2(Data.W - 180.0, Data.H / 2.0)
			g.meter[0] = 100.0
			g.active[0] = cap
			g.ball.holder = cap
			cap.charging = true
			cap.charge = 0.85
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
		var rivals := c.seeds.slice(1)
		rivals.sort()
		var expect: Array[int] = []
		for i in Data.TEAMS.size():
			if i != team:
				expect.append(i)
		_check(c.seeds[0] == team and rivals == expect, "%s cup draws the other three teams" % Data.TEAMS[team]["short"])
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
