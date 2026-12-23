class_name Game
extends Node2D
## One match: rules, physics and immediate-mode rendering. step() is deterministic
## enough to run headless, which is how tests/sim.gd plays whole matches.

signal finished(result: Dictionary)
signal quit_requested

enum Phase { READY, PLAY, GOAL, END, REPLAY }

const BASE_SPEED := 88.0
const FORMATION := [
	Vector2(0.56, 0.5),   # captain
	Vector2(0.44, 0.2),
	Vector2(0.44, 0.8),
	Vector2(0.24, 0.5),
]

var teams: Array = [null, null]
var humans: Array = [[], []]     # action prefixes per team
var skill: Array = [null, null]
var arena := 0
var bumpers: Array[Vector3] = []
var bump_flash: Array[float] = []

var players: Array[Player] = []
var team_players: Array = [[], []]
var keepers: Array[Player] = []
var active: Array = [null, null]
var ball := Ball.new()

var score := [0, 0]
var meter := [0.0, 0.0]
var item := [Data.Item.NONE, Data.Item.NONE]
var item_think := [1.0, 1.0]
var soda := [0.0, 0.0]
var stats := {"shots": [0, 0], "saves": [0, 0], "tackles": [0, 0], "bonks": [0, 0],
	"comets": [0, 0], "passes": [0, 0], "items": [0, 0], "possession": [0.0, 0.0], "perfects": [0, 0], "one_timers": [0, 0]}

var phase := Phase.READY
var ptimer := 2.0
var clock := 180.0
var overtime := false
var over := false
var freeze := 0.0
var paused := false
var pause_row := 0
var kick_team := 0

var crates: Array[Dictionary] = []
var crate_t := 8.0
var shots: Array[Dictionary] = []    # thrown bombs / snowballs
var pads: Array[Dictionary] = []
var fx: Array[Dictionary] = []
var floaters: Array[Dictionary] = []
var banner := ""
var banner2 := ""
var banner_t := 0.0
var banner_col := Color.WHITE
var flash := 0.0
var hype := 0.0
var time_s := 0.0
var show_hints := false
var touch_hints := false
var vw := 480.0
var vh := 270.0

var cam := Vector2(Data.W / 2.0, Data.H / 2.0)
var shake := 0.0
var _prev: Array = [{}, {}]
var _switch_cool := [0.0, 0.0]
var _draw_list: Array = []

# Goal celebration + replay
var cel: Array = []
var cel_team := 0
var cel_time := 0.0
var cel_anchor := Vector2.ZERO
var cel_crew: Array[Player] = []
var cel_star: Player
var cel_props: Array = []
var cel_fw: Array = []        # celebration fireworks in flight
var cel_fw_t := 0.0
var cel_finish := false
var cel_by := ""   # the named scorer shown in the cutscene, if any
var goal_t := 0.0            # time since the goal, before the cut to the cutscene
var cine := false            # celebration cutscene is showing
var zoom := 1.0
var cut_t := 0.0             # REPLAY wipe
const GOAL_HOLD := 1.3
const CUT_LEN := 0.5
var rec: Array = []           # last few seconds of play, one snapshot per tick
var rep_frames: Array = []
var rep_pos := 0.0
var skip_req := false         # set by a tap on touch screens
var _skip_prev: Dictionary = {}
const REPLAY_TICKS := 180
const SKIP_ACTIONS := ["p1_pass", "p1_shoot", "p2_pass", "p2_shoot", "m_ok"]


func setup(cfg: Dictionary) -> void:
	var t0: int = cfg["team0"]
	var t1: int = cfg["team1"]
	teams = [Data.TEAMS[t0], Data.TEAMS[t1]]
	humans = cfg.get("humans", [[], []])
	var diff: int = cfg.get("difficulty", 1)
	var normal: Dictionary = Data.DIFFICULTY[1]
	skill[0] = normal if humans[0].size() > 0 else Data.DIFFICULTY[diff]
	skill[1] = normal if humans[1].size() > 0 else Data.DIFFICULTY[diff]
	arena = cfg.get("arena", 0)
	clock = float(cfg.get("minutes", 3)) * 60.0
	show_hints = humans[0].size() > 0 or humans[1].size() > 0

	bumpers = [Vector3(0, 0, 24), Vector3(Data.W, 0, 24), Vector3(0, Data.H, 24), Vector3(Data.W, Data.H, 24)]
	for v: Vector3 in (Data.ARENAS[arena]["bumpers"] as Array):
		bumpers.append(v)
	bump_flash.resize(bumpers.size())
	bump_flash.fill(0.0)

	for team in 2:
		var td: Dictionary = teams[team]
		var kit: Array = td["kit"]
		var kit_key := "%d" % (t0 if team == 0 else t1)
		if team == 1 and t0 == t1:
			kit = td["alt"]
			kit_key += "alt"
		for i in 5:
			var p := Player.new()
			p.team = team
			p.idx = i
			p.species = td["species"]
			p.speed = td["speed"]
			p.power = td["power"]
			p.tackle = td["tackle"]
			if td.has("squad"):
				var sq: Dictionary = td["squad"][i]
				p.species = sq["species"]
				p.style = sq.get("style", "")
				p.pname = sq.get("name", "")
				p.speed = sq["speed"]
				p.power = sq["power"]
				p.tackle = sq["tackle"]
			if i == 4:
				p.role = Player.Role.KEEPER
				p.kit = td["gk"]
				p.kit_key = kit_key + "gk"
				keepers.append(p)
			else:
				p.role = Player.Role.CAPTAIN if i == 0 else Player.Role.MATE
				p.kit = kit
				p.kit_key = kit_key
				p.home = FORMATION[i]
			players.append(p)
			(team_players[team] as Array).append(p)
	active[0] = team_players[0][0]
	active[1] = team_players[1][0]
	Sfx.crowd(true)
	_kickoff(randi() % 2)


func attack_dir(team: int) -> float:
	return 1.0 if team == 0 else -1.0


func own_goal_x(team: int) -> float:
	return 0.0 if team == 0 else Data.W


func enemy_goal_x(team: int) -> float:
	return Data.W if team == 0 else 0.0


func nearest_opponent(p: Player) -> Player:
	return nearest_opponent_to(p.pos, p.team)


func nearest_opponent_to(at: Vector2, team: int) -> Player:
	var best: Player = null
	var bd := 9e12
	for q: Player in team_players[1 - team]:
		if q.role == Player.Role.KEEPER or q.state == Player.State.STUN:
			continue
		var d := q.pos.distance_squared_to(at)
		if d < bd:
			bd = d
			best = q
	return best


func best_mate(p: Player, dir: Vector2) -> Player:
	var best: Player = null
	var best_s := -9e9
	for m: Player in team_players[p.team]:
		if m == p or m.role == Player.Role.KEEPER or m.state == Player.State.STUN:
			continue
		var to := m.pos - p.pos
		var d := to.length()
		if d < 16.0:
			continue
		var s := to.normalized().dot(dir) * 100.0 - d * 0.1
		var near := nearest_opponent(m)
		if near != null:
			s += minf(near.pos.distance_to(m.pos), 60.0) * 0.5
		if s > best_s:
			best_s = s
			best = m
	return best


# ---------------------------------------------------------------- flow

func _kickoff(team: int) -> void:
	kick_team = team
	phase = Phase.READY
	ptimer = 1.6
	ball.clear_shot()
	ball.in_net = false
	ball.holder = null
	ball.z = 0.0
	ball.vz = 0.0
	ball.vel = Vector2.ZERO
	ball.pass_target = null
	shots.clear()
	for p: Player in players:
		var s := attack_dir(p.team)
		p.state = Player.State.RUN
		p.frozen = false
		p.pose_override = ""
		p.face_override = ""
		p.alpha = 1.0
		p.one_touch = ""
		p.vel = Vector2.ZERO
		p.z = 0.0
		p.vz = 0.0
		p.charging = false
		p.charge = 0.0
		p.i_move = Vector2.ZERO
		p.facing = Vector2(s, 0.0)
		if p.role == Player.Role.KEEPER:
			p.pos = Vector2(own_goal_x(p.team) + s * 12.0, Data.H / 2.0)
		else:
			var nx: float = minf(p.home.x, 0.44) * 0.9
			var wx := nx * Data.W if s > 0.0 else (1.0 - nx) * Data.W
			p.pos = Vector2(wx, p.home.y * Data.H)
	var cap: Player = team_players[team][0]
	cap.pos = Vector2(Data.W / 2.0 - attack_dir(team) * 8.0, Data.H / 2.0)
	ball.holder = cap
	ball.pos = cap.pos
	ball.last_team = team
	active[team] = cap
	_banner("GET READY", Color.WHITE, 1.3)


func _banner(s: String, col: Color, t: float, sub := "") -> void:
	banner = s
	banner2 = sub
	banner_col = col
	banner_t = t


func _physics_process(dt: float) -> void:
	if Input.is_action_just_pressed("m_pause") and not over:
		paused = not paused
		pause_row = 0
		Sfx.play("blip")
	elif paused:
		if Input.is_action_just_pressed("m_up") or Input.is_action_just_pressed("m_down"):
			pause_row = 1 - pause_row
			Sfx.play("blip")
		if Input.is_action_just_pressed("m_ok"):
			Sfx.play("ok")
			if pause_row == 0:
				paused = false
			else:
				quit_requested.emit()
	if not paused:
		step(dt * Data.GAME_SPEED)


func toggle_pause() -> void:
	if over:
		return
	paused = not paused
	pause_row = 0
	Sfx.play("blip")


## A tap while paused picks a pause-menu row.
func touch_tap(at: Vector2) -> void:
	for i in 2:
		var y := vh / 2.0 - 1.0 + i * 16.0
		if absf(at.y - (y + 4.0)) <= 8.0 and absf(at.x - vw / 2.0) < 90.0:
			Sfx.play("ok")
			if i == 0:
				paused = false
			else:
				quit_requested.emit()
			return


func _process(_dt: float) -> void:
	queue_redraw()


func step(dt: float) -> void:
	time_s += dt
	_update_fx(dt)
	if freeze > 0.0:
		freeze -= dt
		return
	if over:
		return
	match phase:
		Phase.READY:
			ptimer -= dt
			if ptimer <= 0.0:
				phase = Phase.PLAY
				show_hints = false
				Sfx.play("whistle")
		Phase.PLAY:
			clock -= dt / Data.GAME_SPEED   # the clock stays in real seconds
			if clock <= 0.0 and not overtime:
				clock = 0.0
				if score[0] == score[1]:
					overtime = true
					_banner("SUDDEN BONK!", Color("#ffd23f"), 2.0, "NEXT GOAL WINS")
					Sfx.play("whistle")
				else:
					_end_match()
			if overtime:
				clock = 0.0
			if ball.holder != null:
				stats["possession"][ball.holder.team] += dt
		Phase.GOAL:
			_update_ball(dt)
			if not cine:
				goal_t += dt
				_update_cam(dt)
				if _skip_wanted() and goal_t > 0.4:
					_start_replay()
				elif goal_t >= GOAL_HOLD:
					_start_cine()
				return
			Celebration.update(self, dt)
			_update_cam(dt, cel_anchor + Vector2(0.0, -12.0))
			if cel_time >= Celebration.LENGTH or _skip_wanted():
				_start_replay()
			return
		Phase.REPLAY:
			if _skip_wanted():
				rep_pos = 1e9
			_replay_step(dt)
			return
		Phase.END:
			ptimer -= dt
			if ptimer <= 0.0 and not over:
				over = true
				Sfx.crowd(false)
				finished.emit({"score": score, "stats": stats, "teams": teams, "humans": humans, "overtime": overtime})
			return
	if over:
		return

	if phase == Phase.PLAY:
		for team in 2:
			_read_human(team, dt)
			_assign_humans(team)
			AI.think_team(self, team, dt)
	else:
		for p: Player in players:
			p.i_move = Vector2.ZERO
			p.i_shoot = false

	for team in 2:
		soda[team] = maxf(0.0, soda[team] - dt)
	for p: Player in players:
		_update_player(p, dt)
	_separate()
	_update_ball(dt)
	if phase == Phase.PLAY:
		_update_keepers()
		_keeper_shove()
		_update_capture()
	_update_shots(dt)
	_update_pads(dt)
	_update_crates(dt)
	for p: Player in players:
		p.clear_events()
	if phase == Phase.PLAY:
		for team in 2:
			_sync_holder(team)
		_record()
	_update_cam(dt)


## Whoever on a human team has the ball is always the one under control.
func _sync_holder(team: int) -> void:
	if humans[team].is_empty() or ball.holder == null:
		return
	if ball.holder.team == team and ball.holder.role != Player.Role.KEEPER:
		_set_active(team, ball.holder)


func _end_match() -> void:
	phase = Phase.END
	ptimer = 2.6
	var msg := "FULL TIME"
	_banner(msg, Color.WHITE, 2.6)
	Sfx.play("whistle")
	hype = 3.0
	for p: Player in players:
		var won: bool = score[p.team] > score[1 - p.team]
		p.state = Player.State.CHEER if won else Player.State.SAD
		p.vel = Vector2.ZERO
		p.charging = false


# ---------------------------------------------------------------- human input

func _pressed(team: int, what: String) -> bool:
	for pfx: String in humans[team]:
		if Input.is_action_pressed(pfx + what):
			return true
	return false


func _strength(team: int, what: String) -> float:
	var best := 0.0
	for pfx: String in humans[team]:
		best = maxf(best, Input.get_action_strength(pfx + what))
	return best


func _edge(team: int, what: String) -> bool:
	var now := _pressed(team, what)
	var was: bool = _prev[team].get(what, false)
	_prev[team][what] = now
	return now and not was


func _read_human(team: int, dt: float) -> void:
	for p: Player in team_players[team]:
		p.is_human = false
	if humans[team].is_empty():
		return
	_switch_cool[team] = maxf(0.0, _switch_cool[team] - dt)
	var p: Player = active[team]
	var mv := Vector2.ZERO
	mv.x = _strength(team, "right") - _strength(team, "left")
	mv.y = _strength(team, "down") - _strength(team, "up")
	p.i_move = mv.limit_length(1.0) if mv.length() > 0.2 else Vector2.ZERO
	if p.i_move.length() > 0.85:
		p.i_move = p.i_move.normalized()
	# An idle receiver steps toward an incoming pass.
	p.auto_move = false
	if p.i_move == Vector2.ZERO and ball.holder == null and ball.pass_target == p:
		var to_ball := ball.pos + ball.vel * 0.15 - p.pos
		if to_ball.length() > 4.0:
			p.i_move = to_ball.normalized()
			p.auto_move = true
	p.i_shoot = _pressed(team, "shoot")
	p.e_shoot = _edge(team, "shoot")
	p.e_pass = _edge(team, "pass")
	p.e_lob = _edge(team, "lob")
	p.e_item = _edge(team, "item")
	p.e_dash = _edge(team, "dash")
	p.e_dash = false
	p.i_sprint = _pressed(team, "dash")
	p.is_human = true


## Moves the human's cursor on a pass, a pickup, or a manual switch.
func _assign_humans(team: int) -> void:
	if humans[team].is_empty():
		return
	var cur: Player = active[team]
	if ball.holder != null and ball.holder.team == team and ball.holder.role != Player.Role.KEEPER:
		_set_active(team, ball.holder)
	elif ball.holder == null and ball.pass_target != null and ball.pass_target.team == team:
		_set_active(team, ball.pass_target)
	elif cur.e_pass and ball.holder != cur:
		var best: Player = _closest_to_ball(team, cur)
		if best != null:
			_set_active(team, best)
			Sfx.play("blip", -6.0)
			cur.e_pass = false
	elif cur.state == Player.State.STUN and _switch_cool[team] <= 0.0:
		var best2: Player = _closest_to_ball(team, cur)
		if best2 != null:
			_set_active(team, best2)
	elif ball.holder == null and ball.shot_kind == 0 and _switch_cool[team] <= 0.0:
		# Loose ball: jump to whoever is clearly nearer.
		var best3: Player = _closest_to_ball(team, cur)
		if best3 != null and best3.pos.distance_to(ball.pos) < cur.pos.distance_to(ball.pos) - 50.0:
			_set_active(team, best3)


func _set_active(team: int, p: Player) -> void:
	if active[team] == p:
		return
	var old: Player = active[team]
	old.is_human = false
	old.i_shoot = false
	old.i_sprint = false
	old.clear_events()
	active[team] = p
	p.is_human = true
	_switch_cool[team] = 0.5


func _closest_to_ball(team: int, not_p: Player) -> Player:
	var best: Player = null
	var bd := 9e12
	for q: Player in team_players[team]:
		if q == not_p or q.role == Player.Role.KEEPER or q.state == Player.State.STUN:
			continue
		var d := q.pos.distance_squared_to(ball.pos)
		if d < bd:
			bd = d
			best = q
	return best


# ---------------------------------------------------------------- players

func _update_player(p: Player, dt: float) -> void:
	p.anim += p.vel.length() * dt
	p.cool_slide = maxf(0.0, p.cool_slide - dt)
	p.cool_check = maxf(0.0, p.cool_check - dt)
	p.cool_dash = maxf(0.0, p.cool_dash - dt)
	p.dash_t = maxf(0.0, p.dash_t - dt)
	p.sprint_t = maxf(0.0, p.sprint_t - dt)
	p.kick_t = maxf(0.0, p.kick_t - dt)

	if p.z > 0.0 or p.vz != 0.0:
		p.z += p.vz * dt
		p.vz -= Data.GRAVITY * 1.2 * dt
		if p.z <= 0.0:
			p.z = 0.0
			p.vz = 0.0

	match p.state:
		Player.State.RUN:
			_actions(p, dt)
			if p.state == Player.State.RUN:
				var sp: float = BASE_SPEED * p.speed
				if not p.is_human:
					sp *= float(skill[p.team]["speed"])
				if soda[p.team] > 0.0:
					sp *= 1.28
				if ball.holder == p:
					sp *= 0.9
				if p.charging:
					sp *= 0.55
				var want_sprint := (p.i_sprint or p.sprint_t > 0.0) and p.i_move.length() > 0.2
				if p.winded and p.stamina > 0.35:
					p.winded = false
				if want_sprint and not p.winded and p.stamina > 0.0:
					sp *= 1.55
					p.stamina = maxf(0.0, p.stamina - dt / 1.8)
					p.dash_t = 0.06
					if p.stamina <= 0.0:
						p.winded = true
				else:
					p.stamina = minf(1.0, p.stamina + dt / 2.6)
				if p.role == Player.Role.KEEPER:
					sp *= 1.05
				p.vel = p.vel.move_toward(p.i_move * sp, 1100.0 * dt)
				if p.i_move.length() > 0.1:
					p.facing = p.i_move.normalized()
				if p.dash_t > 0.0:
					_flames(p)
		Player.State.SLIDE:
			p.st -= dt
			if not (p.style == "brawler" and p.z > 0.0):
				p.vel = p.vel.move_toward(Vector2.ZERO, 340.0 * dt)
				_slide_dust(p)
			if p.style == "brawler":
				_body_slam(p)
			else:
				_contacts(p)
			if p.st <= 0.0 and p.z <= 0.0:
				p.state = Player.State.RECOVER
				p.st = 0.24
				p.vel *= 0.3
		Player.State.CHECK:
			p.st -= dt
			p.vel = p.vel.move_toward(Vector2.ZERO, 600.0 * dt)
			_contacts(p)
			if p.st <= 0.0:
				p.state = Player.State.RECOVER
				p.st = 0.12
		Player.State.RECOVER:
			p.st -= dt
			p.vel = p.vel.move_toward(Vector2.ZERO, 500.0 * dt)
			if p.st <= 0.0:
				p.state = Player.State.RUN
				p.slid = false
		Player.State.STUN:
			p.st -= dt
			p.vel = p.vel.move_toward(Vector2.ZERO, 420.0 * dt)
			if p.st <= 0.0 and p.z <= 0.0:
				p.state = Player.State.RUN
				p.frozen = false
		Player.State.DIVE:
			p.st -= dt
			p.vel = p.vel.move_toward(Vector2.ZERO, 220.0 * dt)
			if p.st <= 0.0:
				p.state = Player.State.RECOVER
				p.st = 0.3
		Player.State.HOLD:
			p.st -= dt
			p.vel = Vector2.ZERO
			if p.st <= 0.0:
				_keeper_throw(p)
		Player.State.CHEER:
			p.vel = Vector2.ZERO
			if p.z <= 0.0 and randf() < dt * 2.5:
				p.vz = randf_range(70.0, 120.0)
				p.z = 0.5
		Player.State.SAD:
			p.vel = Vector2.ZERO

	_move_player(p, dt)


func incoming_pass(p: Player) -> bool:
	return ball.holder == null and ball.pass_target == p and ball.pass_from != null and ball.pass_from.team == p.team and not ball.comet


func _actions(p: Player, dt: float) -> void:
	if p.role == Player.Role.KEEPER:
		return
	var has_ball := ball.holder == p
	if p.e_item:
		_use_item(p)
	if p.e_dash:
		p.sprint_t = 0.9   # AI taps sprint for a short burst
	if has_ball:
		if p.e_shoot and not p.charging:
			p.charging = true
			p.charge = 0.0
		if p.charging:
			if p.i_shoot:
				p.charge = minf(1.0, p.charge + dt / Data.CHARGE_TIME)
				if meter[p.team] >= 100.0:
					burst(p.pos, 1, Color("#ffb03a"), 30.0 + 60.0 * p.charge, 0.3)
					if p.charge >= 1.0:
						_shoot(p)
						return
			else:
				_shoot(p)
				return
		if p.e_pass:
			_pass(p, false)
		elif p.e_lob:
			_through(p)
	else:
		p.charging = false
		p.charge = 0.0
		if incoming_pass(p):
			# A pass is on its way: the buttons line up a first-time strike instead.
			var want := "SHOT" if p.e_shoot else ("PASS" if p.e_pass else ("THRU" if p.e_lob else ""))
			if want != "" and want != p.one_touch:
				p.one_touch = want
				Sfx.play("blip", -4.0)
			return
		p.one_touch = ""
		if p.e_shoot and p.cool_slide <= 0.0:
			p.state = Player.State.SLIDE
			p.st = 0.42
			p.slid = true
			p.cool_slide = 1.0
			p.vel = p.facing * 245.0 * p.tackle
			if p.style == "brawler":
				# Body slam: leap, then flatten everyone near the landing spot.
				p.vz = 130.0
				p.z = 0.5
				p.st = 0.9
				p.vel = p.facing * 70.0 * p.tackle   # a ~60px hop
				p.slammed = false
			elif p.style == "racket":
				# Belly slide: further and flatter.
				p.st = 0.55
				p.vel = p.facing * 275.0 * p.tackle
			burst(p.pos, 4, Color("#d8e8c8"), 30.0, 0.3)
			Sfx.play("wall")
		elif p.e_lob and p.cool_check <= 0.0:
			p.state = Player.State.CHECK
			p.st = 0.14
			p.cool_check = 0.7
			p.vel = p.facing * 200.0
			Sfx.play("wall")


## Fire licking off the boots while sprinting.
func _flames(p: Player) -> void:
	if fx.size() > 520:
		return
	var back := -p.facing.normalized()
	var cols := [Color("#fff4a8"), Color("#ffd23f"), Color("#ff8a2a"), Color("#e8413c")]
	for i in 2:
		fx.append({"pos": p.pos + back * 3.0 + Vector2(randf_range(-3, 3), randf_range(-1, 1)),
			"vel": back * randf_range(30, 70) + Vector2(randf_range(-10, 10), randf_range(-45, -20)),
			"life": randf_range(0.18, 0.32), "max": 0.32, "col": cols[randi() % cols.size()],
			"size": 2 if randf() < 0.6 else 3})


## Turf kicked up behind a slide tackle.
func _slide_dust(p: Player) -> void:
	if fx.size() > 520 or randf() > 0.7:
		return
	var back := -p.facing.normalized()
	var c := Color("#e6e0c8") if randf() < 0.5 else (Data.ARENAS[arena]["grass"][0] as Color).lightened(0.25)
	fx.append({"pos": p.pos + back * 6.0 + Vector2(randf_range(-2, 2), randf_range(-1, 1)),
		"vel": back * randf_range(10, 40) + Vector2(randf_range(-12, 12), randf_range(-30, -8)),
		"life": randf_range(0.2, 0.4), "max": 0.4, "col": c, "size": 2})


func _move_player(p: Player, dt: float) -> void:
	p.pos += p.vel * dt
	var hit := false
	var r := 6.0
	if p.pos.x < r:
		p.pos.x = r
		hit = true
	elif p.pos.x > Data.W - r:
		p.pos.x = Data.W - r
		hit = true
	if p.pos.y < r:
		p.pos.y = r
		hit = true
	elif p.pos.y > Data.H - r:
		p.pos.y = Data.H - r
		hit = true
	for i in bumpers.size():
		var b: Vector3 = bumpers[i]
		var c := Vector2(b.x, b.y)
		var rr := b.z + 5.0
		if p.pos.distance_squared_to(c) < rr * rr:
			p.pos = c + (p.pos - c).normalized() * rr
			if p.state == Player.State.STUN and p.vel.length() > 90.0:
				p.vel = (p.pos - c).normalized() * 200.0
				bump_flash[i] = 0.2
				Sfx.play("bumper")
	if hit and p.state == Player.State.STUN and p.vel.length() > 95.0:
		_bonk(p)
		p.vel *= -0.3


## Being knocked into the wall is the big payoff for playing rough.
func _bonk(p: Player) -> void:
	p.st += 0.55
	shake = maxf(shake, 3.0)
	burst(p.pos, 10, Color("#ffe14d"), 90.0, 0.35)
	float_text(p.pos, "BONK!", Color("#ffe14d"))
	Sfx.play("bonk")
	if p.knock_team >= 0:
		add_meter(p.knock_team, 5.0)
		stats["bonks"][p.knock_team] += 1


func _separate() -> void:
	for i in players.size():
		var a: Player = players[i]
		for j in range(i + 1, players.size()):
			var b: Player = players[j]
			var d := a.pos - b.pos
			var l := d.length_squared()
			if l < 81.0 and l > 0.01:
				var len := sqrt(l)
				var push := d / len * (9.0 - len) * 0.5
				a.pos += push
				b.pos -= push


func _contacts(p: Player) -> void:
	for q: Player in team_players[1 - p.team]:
		if q.state == Player.State.STUN or q.z > 6.0 or q.state == Player.State.HOLD:
			continue
		var reach := 12.0 if p.state == Player.State.SLIDE else 14.0
		if p.style == "bat":
			reach += 6.0       # the bat reaches further
		elif p.style == "racket" and p.state == Player.State.CHECK:
			reach += 4.0
		if p.pos.distance_to(q.pos) > reach:
			continue
		var dir := q.pos - p.pos
		dir = p.facing if dir.length() < 0.5 else dir.normalized()
		var had := ball.holder == q
		if p.state == Player.State.CHECK and p.style == "brawler":
			# A punch knocks the opponent flat instead of poking the ball.
			knock(q, dir, 150.0 * p.tackle, 0.55, p.team)
			p.state = Player.State.RECOVER
			p.st = 0.2
			p.vel *= 0.3
			if had:
				stats["tackles"][p.team] += 1
				add_meter(p.team, 3.0)
			float_text(q.pos, "POW!", Color("#ffe14d"))
			burst(q.pos, 8, Color("#ffe14d"), 80.0, 0.3)
			Sfx.play("bonk", -4.0)
			shake = maxf(shake, 2.0)
			return
		if p.state == Player.State.CHECK:
			_standing_tackle(p, q, dir, had)
			return
		var loose_far: bool = not had and q.pos.distance_to(ball.pos) > 45.0
		knock(q, dir, 185.0 * p.tackle, 0.75, p.team)
		p.vel *= 0.5
		Sfx.play("tackle")
		shake = maxf(shake, 1.5)
		burst(q.pos, 7, Color("#f7f4ea"), 70.0, 0.3)
		if had:
			stats["tackles"][p.team] += 1
			add_meter(p.team, 3.0)
		elif loose_far:
			# Off-ball cheap shot: no whistle, but the victim's team is compensated.
			float_text(q.pos, "CHEAP SHOT!", Color("#ff8a8a"))
			add_meter(q.team, 3.0)
			if item[q.team] == Data.Item.NONE:
				_give_item(q.team, q.pos)


func _body_slam(p: Player) -> void:
	if p.slammed or p.z > 0.0:
		return
	p.slammed = true
	p.vel = Vector2.ZERO
	for q: Player in team_players[1 - p.team]:
		if q.state == Player.State.STUN or q.state == Player.State.HOLD or q.z > 6.0:
			continue
		var d := q.pos - p.pos
		if d.length() > 26.0:
			continue
		var had := ball.holder == q
		knock(q, p.facing if d.length() < 0.5 else d.normalized(), 200.0, 0.9, p.team)
		if had:
			stats["tackles"][p.team] += 1
			add_meter(p.team, 3.0)
	float_text(p.pos + Vector2(0, -16), "SLAM!", Color("#ff8a2a"))
	burst(p.pos, 16, Color("#e6e0c8"), 110.0, 0.4)
	Sfx.play("boom", -4.0)
	shake = maxf(shake, 4.0)


## Standing tackle: a quick poke at the ball. A clean win takes the ball outright and
## leaves the carrier staggering; it never knocks anyone over, so it's never a cheap shot.
func _standing_tackle(p: Player, q: Player, dir: Vector2, had: bool) -> void:
	p.state = Player.State.RECOVER
	p.st = 0.2
	p.vel *= 0.3
	if not had:
		q.vel += dir * 70.0
		return
	if randf() > 0.7 * p.tackle:
		q.vel += dir * 60.0
		float_text(q.pos, "DODGED!", Color("#d8d4e8"))
		Sfx.play("wall")
		return
	ball.clear_shot()
	ball.holder = p
	ball.vel = Vector2.ZERO
	ball.z = 0.0
	ball.vz = 0.0
	ball.pass_target = null
	ball.pass_from = null
	ball.last_team = p.team
	ball.last_touch = p
	q.charging = false
	q.charge = 0.0
	q.state = Player.State.RECOVER
	q.st = 0.35
	q.vel = dir * 80.0
	p.hold_t = 0.0
	p.pass_after = randf_range(0.9, 2.6)
	p.think = randf_range(0.05, 0.2)
	stats["tackles"][p.team] += 1
	add_meter(p.team, 3.0)
	var steal_word: String = {"bat": "THWACK!", "racket": "SWAT!"}.get(p.style, "STOLEN!")
	float_text(p.pos, steal_word, Color("#9df06a"))
	if p.style == "bat" or p.style == "racket":
		Sfx.play("bonk", -6.0)
	burst(q.pos, 5, Color("#f7f4ea"), 50.0, 0.25)
	Sfx.play("tackle", -4.0)


## The kit a team is actually wearing (the away side switches to its alt kit in a mirror match).
func team_kit(team: int) -> Array:
	return team_players[team][0].kit


func knock(q: Player, dir: Vector2, power: float, stun: float, by_team: int) -> void:
	if ball.holder == q:
		_drop_ball(q, dir)
	q.charging = false
	q.charge = 0.0
	q.state = Player.State.STUN
	q.st = stun
	q.vel = dir * power
	q.knock_team = by_team


func _drop_ball(p: Player, dir: Vector2) -> void:
	ball.holder = null
	ball.vel = dir.rotated(randf_range(-0.7, 0.7)) * randf_range(50.0, 90.0)
	ball.vz = 40.0
	ball.z = 1.0
	ball.lock_p = p
	ball.lock = 0.5
	ball.clear_shot()


func add_meter(team: int, amount: float) -> void:
	meter[team] = minf(100.0, meter[team] + amount)


# ---------------------------------------------------------------- kicks

func _pass(p: Player, lob: bool) -> void:
	var dir := p.i_move if p.i_move.length() > 0.1 else p.facing
	var m := best_mate(p, dir.normalized())
	if m == null:
		return
	var d := p.pos.distance_to(m.pos)
	var spd := clampf(d * 1.5 + 90.0, 170.0, 330.0)
	var target := m.pos + m.vel * (d / spd) * 0.8
	var to := target - p.pos
	ball.holder = null
	ball.clear_shot()
	if lob:
		var flight := clampf(to.length() / 175.0, 0.45, 1.5)
		ball.vel = to / flight
		ball.vz = Data.GRAVITY * flight * 0.5
		ball.z = 2.0
		Sfx.play("kick", -3.0)
	else:
		ball.vel = to.normalized() * spd
		ball.vz = 0.0
		ball.z = 0.0
		Sfx.play("pass")
	ball.pos = p.pos + to.normalized() * 8.0
	ball.pass_from = p
	ball.pass_target = m
	ball.last_team = p.team
	ball.last_touch = p
	ball.lock_p = p
	ball.lock = 0.3
	p.kick_t = 0.18
	p.charging = false
	p.facing = to.normalized()
	stats["passes"][p.team] += 1
	if p.style == "bat":
		Sfx.play("bonk", -10.0)


## Through pass: a firm ground ball into the space ahead of a teammate, toward goal.
func _through(p: Player) -> void:
	var s := attack_dir(p.team)
	var fwd := Vector2(s, 0.0)
	var dir := p.i_move if p.i_move.length() > 0.1 else fwd
	var m := best_mate(p, (dir.normalized() + fwd).normalized())
	if m == null:
		return
	var target := m.pos + fwd * 72.0 + Vector2(0.0, (Data.H / 2.0 - m.pos.y) * 0.15)
	target.x = clampf(target.x, 20.0, Data.W - 20.0)
	target.y = clampf(target.y, 20.0, Data.H - 20.0)
	var to := target - p.pos
	var spd := clampf(to.length() * 1.3 + 110.0, 200.0, 340.0)
	ball.holder = null
	ball.clear_shot()
	ball.vel = to.normalized() * spd
	ball.vz = 0.0
	ball.z = 0.0
	ball.pos = p.pos + to.normalized() * 8.0
	ball.pass_from = p
	ball.pass_target = m
	ball.last_team = p.team
	ball.last_touch = p
	ball.lock_p = p
	ball.lock = 0.3
	p.kick_t = 0.18
	p.charging = false
	p.facing = to.normalized()
	stats["passes"][p.team] += 1
	Sfx.play("kick", -2.0)


## style: "STRAIGHT", "CURVE" or "TRIVELA"; empty picks one at random.
func _shoot(p: Player, style := "") -> void:
	var c := p.charge
	p.charging = false
	p.charge = 0.0
	p.kick_t = 0.25
	var goal_x := enemy_goal_x(p.team)
	var dist := p.pos.distance_to(Vector2(goal_x, Data.H / 2.0))
	var perfect := c >= Data.PERFECT_LO and c <= Data.PERFECT_HI
	var keeper: Player = keepers[1 - p.team]
	var aim_input := p.i_move.y
	if absf(aim_input) < 0.2:
		aim_input = -0.8 if keeper.pos.y > Data.H / 2.0 else 0.8
	var spread := 34.0
	if perfect:
		spread = 3.0
	elif c >= Data.PERFECT_HI:
		spread = 15.0
	elif c >= 0.4:
		spread = 22.0
	var tgt_y := Data.H / 2.0 + clampf(aim_input, -1.0, 1.0) * (Data.MOUTH - 10.0) + randf_range(-spread, spread)
	var target := Vector2(goal_x + attack_dir(p.team) * 8.0, tgt_y)
	var dir := (target - p.pos).normalized()

	ball.holder = null
	ball.clear_shot()
	ball.shot_team = p.team
	ball.shooter = p
	ball.shot_from = p.pos
	ball.last_team = p.team
	ball.last_touch = p
	ball.lock_p = p
	ball.lock = 0.3
	ball.pass_target = null
	ball.pos = p.pos + dir * 8.0
	stats["shots"][p.team] += 1

	if meter[p.team] >= 100.0 and c >= 1.0:
		_launch_comet(p, dir)
		return

	var spd := lerpf(190.0, 365.0, c) * p.power
	if style == "":
		style = pick_shot_style()
	ball.shot_style = style
	if style == "STRAIGHT":
		spd *= 1.06
	else:
		dir = _bend_shot(p, target, dir, spd, style)
	if perfect:
		spd *= 1.1
		add_meter(p.team, 12.0)
		stats["perfects"][p.team] += 1
		float_text(p.pos, "PERFECT!", Color("#7df0ff"))
		burst(ball.pos, 10, Color("#7df0ff"), 100.0, 0.35)
		Sfx.play("perfect")
	ball.vel = dir * spd
	ball.z = 2.0
	ball.vz = randf_range(10.0, 50.0) + (65.0 if c > Data.PERFECT_HI else 0.0)
	ball.shot_kind = 3 if perfect else (2 if c >= 0.4 else 1)
	Sfx.play("shot" if c >= 0.4 else "kick")
	if p.style == "bat":
		Sfx.play("bonk", -6.0)
		float_text(p.pos + Vector2(0, -12), "CRACK!", Color("#ffe14d"))
	shake = maxf(shake, 1.0 + c)
	if style != "STRAIGHT":
		float_text(p.pos + Vector2(0, -10 if perfect else 0), style + "!", _style_col(style))


func pick_shot_style() -> String:
	var r := randf()
	if r < 0.4:
		return "STRAIGHT"
	return "CURVE" if r < 0.75 else "TRIVELA"


func _style_col(style: String) -> Color:
	return Color("#b8ff7a") if style == "CURVE" else Color("#ff9df0")


## Sets the ball spinning and returns the launch direction. The ball travels a circular
## arc whose chord points at the target, so it still arrives roughly where it was aimed.
## A CURVE starts outside the target and curls in toward the middle of the goal; a
## TRIVELA (outside of the boot) starts inside and swerves out, bending harder.
func _bend_shot(p: Player, target: Vector2, dir: Vector2, spd: float, style: String) -> Vector2:
	var flight := clampf(p.pos.distance_to(target) / spd, 0.15, 1.4)
	var perp := dir.rotated(PI / 2.0)
	var inward := perp.dot(Vector2(target.x, Data.H / 2.0) - target)
	var s := signf(inward) if absf(inward) > 4.0 else (1.0 if randf() < 0.5 else -1.0)
	var arc := 0.55
	if style == "TRIVELA":
		s = -s
		arc = 0.75
	ball.bend = s * arc / flight
	ball.bend_t = flight * 1.1
	return dir.rotated(-ball.bend * flight / 2.0)


func _launch_comet(p: Player, dir: Vector2) -> void:
	var td: Dictionary = teams[p.team]
	meter[p.team] = 0.0
	stats["comets"][p.team] += 1
	ball.comet = true
	ball.comet_style = td["comet"]
	ball.comet_base = ball.pos
	ball.comet_dir = dir
	ball.comet_speed = 300.0
	ball.comet_t = 0.0
	ball.shot_kind = 4
	ball.z = 0.0
	ball.vz = 0.0
	match ball.comet_style:
		"OVERCLOCK": ball.comet_speed = 480.0
		"ZIGZAG": ball.comet_speed = 275.0
		"DIVER": ball.comet_speed = 320.0
		"LEAP": ball.comet_speed = 280.0
		"FONDUE": ball.comet_speed = 255.0
	ball.vel = dir * ball.comet_speed
	freeze = 0.45
	flash = 0.5
	shake = 5.0
	hype = 1.5
	_banner(td["comet_name"], Color("#ffb03a"), 1.2)
	burst(ball.pos, 26, Color("#ffb03a"), 160.0, 0.5)
	Sfx.play("comet")


func _keeper_throw(k: Player) -> void:
	var s := attack_dir(k.team)
	var m := best_mate(k, Vector2(s, 0.0))
	k.state = Player.State.RUN
	ball.holder = null
	ball.clear_shot()
	ball.lock_p = k
	ball.lock = 0.5
	ball.last_team = k.team
	ball.last_touch = k
	ball.pos = k.pos + Vector2(s * 8.0, 0.0)
	k.kick_t = 0.2
	if m == null:
		ball.vel = Vector2(s * 200.0, 0.0)
		return
	var to := m.pos + m.vel * 0.4 - ball.pos
	var flight := clampf(to.length() / 190.0, 0.4, 1.3)
	ball.vel = to / flight
	ball.vz = Data.GRAVITY * flight * 0.5
	ball.z = 3.0
	ball.pass_target = m
	ball.pass_from = k
	Sfx.play("kick")


# ---------------------------------------------------------------- ball

func _update_ball(dt: float) -> void:
	var b := ball
	b.lock = maxf(0.0, b.lock - dt)
	if b.holder != null:
		var h := b.holder
		var touch := 7.0 + sin(h.anim * 0.3) * 1.5
		b.pos = h.pos + h.facing * touch
		if h.state == Player.State.HOLD:
			b.pos = h.pos + Vector2(attack_dir(h.team) * 5.0, 0.0)
		b.z = 0.0
		b.vel = h.vel
		b.spin += h.vel.length() * dt * 0.15
		return

	b.spin += b.vel.length() * dt * 0.15

	if b.comet:
		_update_comet(dt)
		return

	if b.bend_t > 0.0 and not b.in_net:
		b.bend_t -= dt
		if b.shot_kind == 0 or b.holder != null:
			b.bend_t = 0.0
		else:
			b.vel = b.vel.rotated(b.bend * dt)
			if randf() < 0.6:
				var tc := _style_col(b.shot_style)
				fx.append({"pos": b.pos + Vector2(0, -b.z - 3.0), "vel": -b.vel * 0.05, "life": 0.25,
					"max": 0.25, "col": Color(tc, 0.8), "size": 1})

	if b.in_net:
		b.vel *= exp(-6.0 * dt)
		b.pos += b.vel * dt
		var inset := Data.NET - 5.0
		b.pos.x = clampf(b.pos.x, -inset, Data.W + inset)
		b.z = maxf(0.0, b.z - 40.0 * dt)
		return

	b.pos += b.vel * dt
	if b.z > 0.0 or b.vz != 0.0:
		b.z += b.vz * dt
		b.vz -= Data.GRAVITY * dt
		if b.z <= 0.0:
			b.z = 0.0
			if absf(b.vz) > 40.0:
				b.vz = -b.vz * 0.45
				b.vel *= 0.82
				b.z = 0.1
				if phase == Phase.PLAY:
					Sfx.play("wall", -10.0)
			else:
				b.vz = 0.0
	if b.z <= 0.0:
		b.vel *= exp(-0.95 * dt)
	if b.shot_kind > 0 and b.vel.length() < 120.0:
		b.clear_shot()
	if b.vel.length() < 30.0 and b.z <= 0.0:
		b.pass_target = null
	_ball_walls()


func _ball_walls() -> void:
	var b := ball
	var r := 3.0
	var mouth_top := Data.H / 2.0 - Data.MOUTH
	var mouth_bot := Data.H / 2.0 + Data.MOUTH
	if b.pos.x < 0.0 or b.pos.x > Data.W:
		var right := b.pos.x > Data.W
		if b.pos.y > mouth_top and b.pos.y < mouth_bot and b.z < Data.BAR:
			if phase == Phase.PLAY:
				_goal_scored(0 if right else 1)
			else:
				b.in_net = true
				b.vel *= 0.3
			return
		b.pos.x = Data.W - 0.1 if right else 0.1
		b.vel.x = -b.vel.x * 0.75
		_wall_hit()
	if b.pos.y < r:
		b.pos.y = r
		b.vel.y = absf(b.vel.y) * 0.75
		_wall_hit()
	elif b.pos.y > Data.H - r:
		b.pos.y = Data.H - r
		b.vel.y = -absf(b.vel.y) * 0.75
		_wall_hit()
	if b.z < 22.0:
		for i in bumpers.size():
			var v: Vector3 = bumpers[i]
			var c := Vector2(v.x, v.y)
			var rr := v.z + r
			if b.pos.distance_squared_to(c) < rr * rr:
				var n := (b.pos - c).normalized()
				b.pos = c + n * rr
				var spd := maxf(b.vel.length() * 1.08, 170.0)
				b.vel = b.vel.bounce(n).normalized().lerp(n, 0.4).normalized() * minf(spd, 400.0)
				bump_flash[i] = 0.2
				burst(b.pos, 6, Data.ARENAS[arena]["bumper"], 70.0, 0.25)
				Sfx.play("bumper")


func _wall_hit() -> void:
	if ball.vel.length() > 120.0:
		burst(ball.pos, 3, Color("#f7f4ea"), 50.0, 0.2)
		Sfx.play("wall", -4.0)
	ball.pass_target = null


func _update_comet(dt: float) -> void:
	var b := ball
	b.comet_t += dt
	b.comet_base += b.comet_dir * b.comet_speed * dt
	var side := b.comet_dir.orthogonal()
	var goal_x := enemy_goal_x(b.shot_team)
	var left := absf(b.comet_base.x - goal_x)
	b.pos = b.comet_base
	b.z = 2.0
	b.hidden = false
	var col := Color("#ffb03a")
	match b.comet_style:
		"LEAP":
			b.z = absf(sin(b.comet_t * 7.0)) * 44.0 * clampf(left / 90.0, 0.0, 1.0)
			col = Color("#9df06a")
		"ZIGZAG":
			b.pos += side * sin(b.comet_t * 13.0) * 34.0 * clampf((left - 60.0) / 120.0, 0.0, 1.0)
			col = Color("#ff7a2f")
		"OVERCLOCK":
			col = Color("#59e6f0")
		"FONDUE":
			# A slow, wobbling glob that glues everyone nearby to the turf.
			b.pos += side * sin(b.comet_t * 5.0) * 16.0 * clampf(left / 110.0, 0.0, 1.0)
			col = Color("#ffd23f") if randf() < 0.6 else Color("#fff1c1")
			for q: Player in team_players[1 - b.shot_team]:
				if q.state == Player.State.STUN or q in b.stuck_checked:
					continue
				if q.pos.distance_to(b.pos) > 24.0:
					continue
				b.stuck_checked.append(q)
				# Keepers have a coin-flip chance to stay clean.
				if q.role == Player.Role.KEEPER and randf() < 0.5:
					continue
				knock(q, Vector2.ZERO, 0.0, 1.3, b.shot_team)
				burst(q.pos, 8, Color("#ffd23f"), 40.0, 0.4)
				float_text(q.pos, "STUCK!", Color("#ffd23f"))
				Sfx.play("spring", -6.0)
		"DIVER":
			if left > 50.0:
				b.hidden = true
				b.z = 0.0
				col = Color("#a9794f")
			else:
				b.z = clampf(left / 50.0, 0.0, 1.0) * 10.0
				col = Color("#ffcf33")
	b.vel = b.comet_dir * b.comet_speed
	# Trail
	var n := 3 if not b.hidden else 2
	for i in n:
		fx.append({"pos": b.pos + Vector2(randf_range(-3, 3), randf_range(-3, 3) - b.z),
			"vel": -b.vel * 0.08 + Vector2(randf_range(-18, 18), randf_range(-18, 18)),
			"life": 0.35, "max": 0.35, "col": col, "size": 3 if randf() < 0.5 else 2})
	# Bowl over anyone in the way, unless the ball is airborne or underground.
	if not b.hidden and b.z < 16.0:
		for q: Player in team_players[1 - b.shot_team]:
			if q.role == Player.Role.KEEPER or q.state == Player.State.STUN:
				continue
			if q.pos.distance_to(b.pos) < 12.0:
				knock(q, (b.comet_dir + side * randf_range(-0.8, 0.8)).normalized(), 240.0, 0.9, b.shot_team)
				burst(q.pos, 8, col, 90.0, 0.3)
				Sfx.play("tackle")
				shake = maxf(shake, 2.5)
	if b.pos.x < 0.0 or b.pos.x > Data.W:
		var y_ok: bool = b.pos.y > Data.H / 2.0 - Data.MOUTH and b.pos.y < Data.H / 2.0 + Data.MOUTH
		if y_ok and phase == Phase.PLAY:
			_goal_scored(b.shot_team)
		else:
			b.clear_shot()
			b.vel = Vector2(-attack_dir(b.shot_team) * 120.0, randf_range(-60, 60))
			b.pos.x = clampf(b.pos.x, 2.0, Data.W - 2.0)
	if b.pos.y < 3.0 or b.pos.y > Data.H - 3.0:
		b.pos.y = clampf(b.pos.y, 3.0, Data.H - 3.0)


func _goal_scored(team: int) -> void:
	score[team] += 1
	phase = Phase.GOAL
	ptimer = 2.8
	kick_team = 1 - team
	var scorer := ball.last_touch
	var own_goal: bool = scorer != null and scorer.team != team
	ball.in_net = true
	ball.comet = false
	ball.hidden = false
	ball.vel *= 0.35
	ball.shot_kind = 0
	ball.z = minf(ball.z, 8.0)
	add_meter(1 - team, 15.0)
	item_think = [1.0, 1.0]
	var td: Dictionary = teams[team]
	var headline := "OWN GOAL!" if own_goal else "GOAL!"
	if not own_goal and scorer != null and scorer.pname != "":
		headline = scorer.pname + " SCORES!"   # named players get their own call
	cel_by = scorer.pname if not own_goal and scorer != null else ""
	_banner(headline, (team_kit(team)[0] as Color).lightened(0.25), 2.6, td["name"])
	flash = 0.35
	shake = 6.0
	hype = 3.0
	Sfx.play("goal")
	Sfx.crowd(true, true)
	for i in 90:
		var cc: Color = team_kit(team)[randi() % 2]
		fx.append({"pos": ball.pos + Vector2(randf_range(-8, 8), randf_range(-30, 30)),
			"vel": Vector2(attack_dir(1 - team) * randf_range(-30, 230), randf_range(-170, 170)),
			"life": randf_range(0.7, 1.6), "max": 1.6, "col": cc, "size": 2, "grav": 90.0})
	for p: Player in players:
		p.charging = false
		if p.state != Player.State.STUN:
			p.state = Player.State.CHEER if p.team == team else Player.State.SAD
		p.vel = Vector2.ZERO
	var star: Player = scorer if scorer != null and scorer.team == team and scorer.role != Player.Role.KEEPER else team_players[team][0]
	Celebration.pick(self, team, star)
	goal_t = 0.0
	_prime_skip()


## Keepers don't put up with crowding: an attacker who gets right next to one is shoved over.
func _keeper_shove() -> void:
	for k: Player in keepers:
		if k.state != Player.State.RUN or k.cool_check > 0.0:
			continue
		for q: Player in team_players[1 - k.team]:
			if q.role == Player.Role.KEEPER or q.state == Player.State.STUN or q.z > 4.0:
				continue
			if k.pos.distance_to(q.pos) > (20.0 if k.style == "baby" else 13.0):
				continue
			var dir := q.pos - k.pos
			dir = Vector2(attack_dir(k.team), 0.0) if dir.length() < 0.5 else dir.normalized()
			knock(q, dir, 170.0, 0.7, k.team)
			k.cool_check = 1.0
			k.kick_t = 0.25
			k.facing = dir
			float_text(q.pos, "SHOVED!", Color("#ff8a8a"))
			burst(q.pos, 6, Color("#f7f4ea"), 60.0, 0.3)
			Sfx.play("tackle")
			shake = maxf(shake, 1.5)
			break


func _record() -> void:
	var fr: Array = []
	for p: Player in players:
		fr.append(PackedFloat32Array([p.pos.x, p.pos.y, p.z, p.facing.x, p.facing.y, float(p.state), p.st,
			p.kick_t, 1.0 if p.frozen else 0.0, p.anim, p.dash_t, 1.0 if p.slid else 0.0, p.vel.x, p.vel.y]))
	fr.append(PackedFloat32Array([ball.pos.x, ball.pos.y, ball.z, 1.0 if ball.hidden else 0.0,
		1.0 if ball.comet else 0.0, ball.spin]))
	rec.append(fr)
	if rec.size() > REPLAY_TICKS:
		rec.pop_front()


func _apply_frame(fr: Array) -> void:
	for i in players.size():
		var d: PackedFloat32Array = fr[i]
		var p: Player = players[i]
		p.pos = Vector2(d[0], d[1])
		p.z = d[2]
		p.facing = Vector2(d[3], d[4])
		p.state = int(d[5]) as Player.State
		p.st = d[6]
		p.kick_t = d[7]
		p.frozen = d[8] > 0.5
		p.anim = d[9]
		p.dash_t = d[10]
		p.slid = d[11] > 0.5
		p.vel = Vector2(d[12], d[13])
		p.charging = false
		p.pose_override = ""
		p.face_override = ""
		p.alpha = 1.0
	var b: PackedFloat32Array = fr[players.size()]
	ball.holder = null
	ball.in_net = false
	ball.pos = Vector2(b[0], b[1])
	ball.z = b[2]
	ball.hidden = b[3] > 0.5
	ball.comet = b[4] > 0.5
	ball.spin = b[5]


## Hard cut from the goal to a close-up, letterboxed celebration.
func _start_cine() -> void:
	Celebration.stage(self)
	cine = true
	zoom = 3.0   # smash zoom; the celebration eases it back to 2x
	banner_t = 0.0
	shake = 0.0
	flash = 0.3
	cam = cel_anchor + Vector2(0.0, -12.0)
	_update_cam(0.0, cam)


func _start_replay() -> void:
	cine = false
	zoom = 1.0
	shake = 0.0
	flash = 0.0
	banner_t = 0.0
	rep_frames = rec.duplicate()
	rec.clear()
	for p: Player in players:
		p.pose_override = ""
		p.face_override = ""
		p.alpha = 1.0
	if rep_frames.size() < 20:
		_after_goal()
		return
	phase = Phase.REPLAY
	rep_pos = 0.0
	cut_t = CUT_LEN
	_apply_frame(rep_frames[0])
	cam = ball.pos
	_update_cam(0.0)
	_prime_skip()


## Plays the last three seconds back, dropping to slow motion for the finish.
func _replay_step(dt: float) -> void:
	var n := rep_frames.size()
	if rep_pos >= n - 1:
		rep_frames.clear()
		_after_goal()
		return
	if cut_t > 0.0:
		cut_t -= dt
		return
	var rate := 1.0 if rep_pos < n - 50 else 0.4
	rep_pos += dt * 60.0 * rate
	if rep_pos >= n - 1:
		rep_frames.clear()
		_after_goal()
		return
	_apply_frame(rep_frames[int(rep_pos)])
	if ball.comet and randf() < 0.8:
		burst(ball.pos + Vector2(0, -ball.z), 1, Color("#ffb03a"), 30.0, 0.3)
	_update_cam(dt)


func _after_goal() -> void:
	cine = false
	zoom = 1.0
	cut_t = 0.0
	for p: Player in players:
		p.pose_override = ""
		p.face_override = ""
		p.alpha = 1.0
	if overtime or (clock <= 0.0 and score[0] != score[1]):
		_end_match()
	else:
		_kickoff(kick_team)


## Remember which skip buttons are already down, so a held button doesn't skip.
func _prime_skip() -> void:
	skip_req = false
	for a: String in SKIP_ACTIONS:
		_skip_prev[a] = Input.is_action_pressed(a)


func _skip_wanted() -> bool:
	var want := skip_req
	skip_req = false
	for a: String in SKIP_ACTIONS:
		var now := Input.is_action_pressed(a)
		if now and not bool(_skip_prev.get(a, true)):
			want = true
		_skip_prev[a] = now
	return want


func cutscene() -> bool:
	return phase == Phase.GOAL or phase == Phase.REPLAY


func _update_keepers() -> void:
	var b := ball
	if b.holder != null:
		return
	for k: Player in keepers:
		if k.state == Player.State.STUN or k.state == Player.State.HOLD or k in b.beaten:
			continue
		if b.lock > 0.0 and b.lock_p == k:
			continue
		if b.hidden or b.z >= Data.BAR:
			continue
		var reach := 20.0 if k.state == Player.State.DIVE else 15.0
		if k.style == "baby":
			reach *= 1.45   # a giant baby covers a lot of goal
		if k.pos.distance_to(b.pos) > reach:
			continue
		var enemy_shot := b.shot_kind > 0 and b.shot_team != k.team
		if not enemy_shot:
			if b.vel.length() < 300.0:
				_keeper_catch(k)
				return
			continue
		var chance := 1.0
		match b.shot_kind:
			1: chance = 0.96
			2: chance = 0.92
			3: chance = 0.76
			4: chance = 0.36
		# Long shots give the keeper time to read them; close-range shots are hard to stop.
		var dist := b.shot_from.distance_to(Vector2(own_goal_x(k.team), Data.H / 2.0))
		var range_bonus := clampf((dist - 140.0) / 260.0, -0.15, 1.0) * (0.18 if b.shot_kind == 4 else 0.38)
		# Every save tires the keeper a little, so scoring gets slightly easier as the match goes on.
		var fatigue := minf(0.25, float(stats["saves"][k.team]) * 0.03)
		var caught_out := 0.07 if b.one_timer else 0.0
		chance = clampf(chance * float(skill[k.team]["keeper"]) + range_bonus - fatigue - caught_out, 0.0, 0.98)
		if randf() > chance:
			b.beaten.append(k)
			continue
		stats["saves"][k.team] += 1
		add_meter(k.team, 2.0)
		if b.shot_kind == 4:
			var overclock := b.comet_style == "OVERCLOCK"
			b.comet = false
			b.hidden = false
			knock(k, Vector2(-attack_dir(b.shot_team), 0.0), 40.0, 1.2 if overclock else 0.7, b.shot_team)
			b.vel = Vector2(attack_dir(k.team) * 120.0, randf_range(-110, 110))
			b.clear_shot()
			float_text(k.pos, "SAVED!", Color("#7df0ff"))
			shake = 4.0
			Sfx.play("save")
		elif b.vel.length() < 215.0:
			_keeper_catch(k)
			float_text(k.pos, "SAVE!", Color("#7df0ff"))
			Sfx.play("save")
		else:
			# Parry it out.
			var out := Vector2(attack_dir(k.team), randf_range(-1.0, 1.0)).normalized()
			b.vel = out * b.vel.length() * 0.42
			b.vz = 60.0
			b.z = 2.0
			b.clear_shot()
			b.lock_p = k
			b.lock = 0.4
			float_text(k.pos, "PARRY!", Color("#7df0ff"))
			burst(b.pos, 6, Color.WHITE, 70.0, 0.25)
			Sfx.play("save")
		return


func _keeper_catch(k: Player) -> void:
	var b := ball
	b.clear_shot()
	b.holder = k
	b.vel = Vector2.ZERO
	b.vz = 0.0
	b.z = 0.0
	b.pass_target = null
	k.state = Player.State.HOLD
	k.st = randf_range(0.55, 0.85)
	k.facing = Vector2(attack_dir(k.team), 0.0)
	k.vel = Vector2.ZERO


func _update_capture() -> void:
	var b := ball
	if b.holder != null or b.comet or b.z >= 15.0:
		return
	var best: Player = null
	var best_d := 11.0
	for p: Player in players:
		if p.role == Player.Role.KEEPER or p.state == Player.State.STUN or p.z > 8.0:
			continue
		if b.lock > 0.0 and b.lock_p == p:
			continue
		if b.shot_kind >= 2 and b.shot_team == p.team:
			continue
		var d := p.pos.distance_to(b.pos)
		if d < best_d:
			best_d = d
			best = p
	if best == null:
		return
	# A hard shot can flatten a blocker rather than be trapped.
	if b.shot_kind >= 2 and b.vel.length() > 240.0:
		if randf() < 0.65:
			knock(best, b.vel.normalized(), 110.0, 0.55, b.shot_team)
			b.vel = b.vel.rotated(randf_range(-0.8, 0.8)) * 0.55
			b.vz = 50.0
			b.z = 2.0
			b.lock_p = best
			b.lock = 0.3
			Sfx.play("tackle")
			return
	if best.state == Player.State.SLIDE:
		# Sliding through the ball pokes it on rather than controlling it.
		b.vel = best.vel * 0.9
		b.lock_p = best
		b.lock = 0.2
		return
	var was_pass: bool = b.pass_from != null and b.pass_from.team == best.team and b.pass_target != null
	if was_pass:
		add_meter(best.team, 1.5)
	b.holder = best
	b.vel = Vector2.ZERO
	b.vz = 0.0
	b.z = 0.0
	b.clear_shot()
	b.pass_target = null
	b.pass_from = null
	b.last_team = best.team
	b.last_touch = best
	best.hold_t = 0.0
	best.pass_after = randf_range(0.9, 2.6)
	best.think = randf_range(0.05, 0.2)
	Sfx.play("kick", -8.0)
	if not was_pass:
		best.one_touch = ""
		return
	if not best.is_human and best.one_touch == "":
		# CPU one-timers: more likely within shooting range and on harder levels.
		var sk: Dictionary = skill[best.team]
		var gd := best.pos.distance_to(Vector2(enemy_goal_x(best.team), Data.H / 2.0))
		if gd < float(sk["range"]) and randf() < 0.2 + 0.35 * float(sk["perfect"]):
			best.one_touch = "SHOT"
			best.i_move = Vector2(0.0, randf_range(-1.0, 1.0))
		elif gd > 200.0 and randf() < 0.1:
			best.one_touch = "PASS"
	if best.one_touch != "":
		_one_touch(best)


## First-time strike off an incoming pass. One-timer shots are quicker and the keeper
## isn't set for them.
func _one_touch(p: Player) -> void:
	var kind := p.one_touch
	p.one_touch = ""
	if p.i_move.length() < 0.1 or (p.is_human and p.auto_move):
		p.i_move = Vector2.ZERO
		p.facing = Vector2(attack_dir(p.team), 0.0)
	var label := Vector2(0.0, -22.0)
	match kind:
		"SHOT":
			p.charge = 0.7
			_shoot(p)
			if ball.holder == null and not ball.comet:
				ball.one_timer = true
				ball.vel *= 1.1
				stats["one_timers"][p.team] += 1
				float_text(p.pos + label, "ONE-TIMER!", Color("#ffe14d"))
				burst(ball.pos, 8, Color("#ffe14d"), 90.0, 0.3)
		"PASS", "THRU":
			if kind == "PASS":
				_pass(p, false)
			else:
				_through(p)
			if ball.holder == null:
				ball.vel *= 1.08
				add_meter(p.team, 2.0)
				float_text(p.pos + label, "ONE-TOUCH!", Color("#9df06a"))


# ---------------------------------------------------------------- items

func _give_item(team: int, at: Vector2) -> void:
	var k: int = randi() % 4
	item[team] = k
	item_think[team] = randf_range(0.6, 1.5)
	float_text(at, Data.ITEM_NAMES[k], Color("#fff4c2"))
	Sfx.play("pickup")


func _use_item(p: Player) -> void:
	var k: int = item[p.team]
	if k == Data.Item.NONE:
		return
	item[p.team] = Data.Item.NONE
	stats["items"][p.team] += 1
	match k:
		Data.Item.BOMB:
			shots.append({"kind": k, "pos": p.pos + p.facing * 8.0, "vel": p.facing * 170.0,
				"z": 8.0, "vz": 110.0, "t": 1.05, "team": p.team})
			Sfx.play("kick")
		Data.Item.SNOW:
			var target: Player = ball.holder if ball.holder != null and ball.holder.team != p.team else nearest_opponent(p)
			shots.append({"kind": k, "pos": p.pos + p.facing * 8.0, "vel": p.facing * 150.0,
				"z": 8.0, "vz": 0.0, "t": 2.6, "team": p.team, "target": target})
			Sfx.play("freeze")
		Data.Item.SODA:
			soda[p.team] = 6.0
			float_text(p.pos, "TURBO!", Color("#ff8a8a"))
			Sfx.play("soda")
		Data.Item.SPRING:
			pads.append({"pos": p.pos - p.facing * 12.0, "t": 14.0, "team": p.team, "sprung": 0.0})
			Sfx.play("blip")


func _update_shots(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		s["t"] -= dt
		var pos: Vector2 = s["pos"]
		var vel: Vector2 = s["vel"]
		if s["kind"] == Data.Item.BOMB:
			s["z"] = maxf(0.0, s["z"] + s["vz"] * dt)
			s["vz"] -= Data.GRAVITY * dt
			if s["z"] <= 0.0:
				s["vz"] = 0.0
				vel *= exp(-5.0 * dt)
			pos += vel * dt
			pos.x = clampf(pos.x, 4.0, Data.W - 4.0)
			pos.y = clampf(pos.y, 4.0, Data.H - 4.0)
			s["pos"] = pos
			s["vel"] = vel
			if s["t"] <= 0.0:
				_explode(pos, s["team"])
				shots.remove_at(i)
		else:
			var tgt: Player = s.get("target")
			if tgt != null:
				var want := (tgt.pos - pos).normalized() * 235.0
				vel = vel.move_toward(want, 620.0 * dt)
			pos += vel * dt
			s["pos"] = pos
			s["vel"] = vel
			if randf() < 0.5:
				fx.append({"pos": pos + Vector2(0, -8), "vel": Vector2.ZERO, "life": 0.25, "max": 0.25,
					"col": Color("#c9efff"), "size": 2})
			var hit := false
			for q: Player in team_players[1 - int(s["team"])]:
				if q.role != Player.Role.KEEPER and q.pos.distance_to(pos) < 10.0 and q.state != Player.State.STUN:
					knock(q, vel.normalized(), 20.0, 1.5, s["team"])
					q.frozen = true
					burst(q.pos, 10, Color("#c9efff"), 60.0, 0.4)
					float_text(q.pos, "BRRR!", Color("#c9efff"))
					Sfx.play("freeze")
					hit = true
					break
			if hit or s["t"] <= 0.0:
				shots.remove_at(i)


func _explode(at: Vector2, team: int) -> void:
	shake = 6.0
	flash = 0.15
	Sfx.play("boom")
	burst(at, 30, Color("#ffb03a"), 170.0, 0.5)
	burst(at, 14, Color("#fff4c2"), 90.0, 0.3)
	for p: Player in players:
		var d := p.pos.distance_to(at)
		if d < 46.0 and p.state != Player.State.HOLD:
			knock(p, (p.pos - at).normalized(), 260.0 * (1.1 - d / 60.0), 1.0, team)
	if ball.holder == null and ball.pos.distance_to(at) < 60.0 and not ball.comet:
		ball.vel = (ball.pos - at).normalized() * 240.0
		ball.vz = 110.0
		ball.z = 1.0
		ball.clear_shot()


func _update_pads(dt: float) -> void:
	for i in range(pads.size() - 1, -1, -1):
		var pad: Dictionary = pads[i]
		pad["t"] -= dt
		pad["sprung"] = maxf(0.0, pad["sprung"] - dt)
		if pad["t"] <= 0.0:
			pads.remove_at(i)
			continue
		if pad["sprung"] > 0.0:
			continue
		var at: Vector2 = pad["pos"]
		for q: Player in team_players[1 - int(pad["team"])]:
			if q.state != Player.State.STUN and q.z <= 0.0 and q.role != Player.Role.KEEPER and q.pos.distance_to(at) < 10.0:
				knock(q, Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized(), 70.0, 1.1, pad["team"])
				q.vz = 190.0
				q.z = 1.0
				pad["sprung"] = 0.5
				pad["t"] = minf(pad["t"], 0.5)
				float_text(q.pos, "BOING!", Color("#ffd23f"))
				Sfx.play("spring")
				break


func _update_crates(dt: float) -> void:
	if phase == Phase.PLAY:
		crate_t -= dt
		if crate_t <= 0.0 and crates.size() < 2:
			crate_t = randf_range(13.0, 22.0)
			crates.append({"pos": Vector2(randf_range(90.0, Data.W - 90.0), randf_range(50.0, Data.H - 50.0)),
				"z": 130.0, "vz": 0.0})
	for i in range(crates.size() - 1, -1, -1):
		var c: Dictionary = crates[i]
		if c["z"] > 0.0:
			c["vz"] -= Data.GRAVITY * 0.7 * dt
			c["z"] = maxf(0.0, c["z"] + c["vz"] * dt)
			if c["z"] <= 0.0:
				burst(c["pos"], 6, Color("#fff4c2"), 40.0, 0.25)
			continue
		var at: Vector2 = c["pos"]
		for p: Player in players:
			if p.role != Player.Role.KEEPER and p.state != Player.State.STUN and p.pos.distance_to(at) < 12.0:
				if item[p.team] == Data.Item.NONE:
					_give_item(p.team, at)
				else:
					add_meter(p.team, 6.0)
					float_text(at, "+SPARK", Color("#ffe14d"))
					Sfx.play("pickup", -4.0)
				burst(at, 10, Color("#ffb03a"), 70.0, 0.3)
				crates.remove_at(i)
				break


# ---------------------------------------------------------------- fx + camera

func burst(at: Vector2, n: int, col: Color, spd: float, life: float) -> void:
	if fx.size() > 500:
		return
	for i in n:
		var a := randf() * TAU
		fx.append({"pos": at + Vector2(0, -4), "vel": Vector2(cos(a), sin(a)) * randf_range(spd * 0.3, spd),
			"life": randf_range(life * 0.5, life), "max": life, "col": col, "size": 2 if randf() < 0.5 else 1})


func float_text(at: Vector2, s: String, col: Color) -> void:
	floaters.append({"pos": at + Vector2(0, -24), "text": s, "col": col, "t": 0.9})


func _update_fx(dt: float) -> void:
	for i in range(fx.size() - 1, -1, -1):
		var f: Dictionary = fx[i]
		f["life"] -= dt
		if f["life"] <= 0.0:
			fx.remove_at(i)
			continue
		f["pos"] += f["vel"] * dt
		if f.has("grav"):
			f["vel"] += Vector2(0.0, f["grav"]) * dt
		if f.has("flut"):
			# Paper drifts: air drag caps the fall and it sways side to side.
			var v: Vector2 = f["vel"]
			v.x = lerpf(v.x, sin(float(f["flut"]) + float(f["life"]) * 6.0) * 22.0, 2.0 * dt)
			if v.y > 38.0:
				v.y = lerpf(v.y, 38.0, 4.0 * dt)
			f["vel"] = v
	for i in range(floaters.size() - 1, -1, -1):
		var t: Dictionary = floaters[i]
		t["t"] -= dt
		t["pos"] += Vector2(0, -16.0) * dt
		if t["t"] <= 0.0:
			floaters.remove_at(i)
	banner_t = maxf(0.0, banner_t - dt)
	flash = maxf(0.0, flash - dt)
	shake = maxf(0.0, shake - dt * 12.0)
	if hype > 0.0:
		hype -= dt
		if hype <= 0.0:
			Sfx.crowd(not over, false)
	for i in bump_flash.size():
		bump_flash[i] = maxf(0.0, bump_flash[i] - dt)


func _update_cam(dt: float, focus: Variant = null) -> void:
	var target := ball.pos
	target.y -= ball.z * 0.5
	if focus is Vector2:
		target = focus
	cam = cam.lerp(target, 1.0 - exp(-5.5 * dt))
	if is_inside_tree():
		var vs := get_viewport_rect().size
		vw = vs.x
		vh = vs.y
	var hw := vw / (2.0 * zoom)
	var hh := vh / (2.0 * zoom)
	cam.x = clampf(cam.x, -Data.MX + hw, Data.W + Data.MX - hw)
	cam.y = clampf(cam.y, -Data.TOP + hh, Data.H + Data.BOT - hh)


# ---------------------------------------------------------------- rendering

func _draw() -> void:
	var vs := get_viewport_rect().size
	vw = vs.x
	vh = vs.y
	var off := (cam - vs / (2.0 * zoom)).floor()
	if shake > 0.0:
		off += Vector2(randf_range(-shake, shake), randf_range(-shake, shake)).floor()
	draw_set_transform(-off * zoom, 0.0, Vector2(zoom, zoom))
	_draw_world()
	draw_set_transform(Vector2.ZERO)
	draw_texture(Art.vignette(int(vw), int(vh)), Vector2.ZERO)
	_draw_hud()


func _draw_world() -> void:
	var a: Dictionary = Data.ARENAS[arena]
	draw_texture(Art.pitch(arena), Vector2(-Data.MX, -Data.TOP))
	var fps := 7.0 if hype > 0.0 else 2.0
	draw_texture(Art.crowd(arena, int(time_s * fps)), Vector2(-Data.MX, -Data.TOP))

	# Nets go under everything.
	var my := Data.H / 2.0 - Data.MOUTH
	var mh := Data.MOUTH * 2.0
	var bar := float(Data.BAR)
	for side in 2:
		# Floor netting, roof netting raised to crossbar height, then the frame.
		var net := Art.net(side == 1)
		var nx := -Data.NET if side == 0 else Data.W
		draw_texture(net, Vector2(nx, my))
		draw_texture(net, Vector2(nx, my - bar), Color(1, 1, 1, 0.4))
		var rail := Color(0.78, 0.8, 0.88, 0.85)
		for y: float in [my, my - bar, my + mh, my + mh - bar]:
			draw_rect(Rect2(nx, y - 1.0, Data.NET, 1.0), rail)
		var back := -Data.NET if side == 0 else Data.W + Data.NET - 1.0
		draw_rect(Rect2(back, my - bar, 1.0, mh + bar), rail.darkened(0.25))
		var gx := -2.0 if side == 0 else Data.W - 1.0
		draw_rect(Rect2(gx - 1.0, my - bar - 2.0, 5.0, mh + bar + 3.0), Art.OUTLINE)
		draw_rect(Rect2(gx, my - bar - 1.0, 3.0, mh + bar + 1.0), Color("#f7f4ea"))
		draw_rect(Rect2(gx + 2.0, my - bar - 1.0, 1.0, mh + bar + 1.0), Color("#c9c6d6"))

	for i in bumpers.size():
		var v: Vector3 = bumpers[i]
		var col: Color = a["bumper"]
		var tex := Art.bumper(int(v.z), Color.WHITE if bump_flash[i] > 0.0 else col)
		draw_texture(Art.shadow(int(v.z) * 2 + 6), Vector2(v.x - v.z - 1, v.y - v.z / 2.0))
		# A struck bumper squashes down into its housing for a moment.
		var sink := 3.0 if bump_flash[i] > 0.0 else 0.0
		draw_texture(tex, Vector2(v.x - v.z, v.y - v.z - Art.BUMP_LIFT + sink))

	for pad: Dictionary in pads:
		var ptex := Art.spring_pad(pad["sprung"] > 0.0)
		draw_texture(ptex, (pad["pos"] as Vector2) - Vector2(6, ptex.get_height() - 3))

	if cine:
		Celebration.draw_back(self)
	# Shadows
	for p: Player in players:
		if cine and not cel_crew.has(p):
			continue
		if p.style == "baby":
			draw_texture(Art.shadow(26), (p.pos - Vector2(13, 4)).floor())
		else:
			draw_texture(Art.shadow(14), (p.pos - Vector2(7, 2)).floor())
	for team in 2:
		if humans[team].is_empty() or cine:
			continue
		var ap: Player = active[team]
		var rc := Color("#ffe14d") if team == 0 else Color("#7df0ff")
		if int(time_s * 4.0) % 2 == 0:
			rc = rc.lightened(0.35)
		draw_texture(Art.ring(rc), (ap.pos - Vector2(10, 4)).floor())
	for c: Dictionary in crates:
		draw_texture(Art.shadow(12), ((c["pos"] as Vector2) - Vector2(6, 1)).floor())
	if not ball.hidden and not cine:
		draw_texture(Art.shadow(8), (ball.pos - Vector2(4, 1)).floor())

	# Y-sorted actors
	_draw_list.clear()
	for p: Player in players:
		if cine and not cel_crew.has(p):
			continue
		_draw_list.append([p.pos.y, 0, p])
	for c: Dictionary in crates:
		_draw_list.append([(c["pos"] as Vector2).y, 1, c])
	for s: Dictionary in shots:
		_draw_list.append([(s["pos"] as Vector2).y, 2, s])
	if not ball.hidden and not cine:
		_draw_list.append([ball.pos.y + 0.5, 3, ball])
	_draw_list.sort_custom(func(l: Array, r: Array) -> bool: return l[0] < r[0])
	for e: Array in _draw_list:
		match e[1]:
			0: _draw_player(e[2])
			1:
				var cd: Dictionary = e[2]
				var bob := sin(time_s * 5.0) * 1.0 if cd["z"] <= 0.0 else 0.0
				draw_texture(Art.crate(), ((cd["pos"] as Vector2) - Vector2(6, 12 + cd["z"] + bob)).floor())
			2:
				var sd: Dictionary = e[2]
				var ic := Art.item_icon(sd["kind"])
				var mod := Color.WHITE
				if sd["kind"] == Data.Item.BOMB and sd["t"] < 0.5 and int(time_s * 16.0) % 2 == 0:
					mod = Color(2.0, 0.7, 0.5)
				draw_texture(ic, ((sd["pos"] as Vector2) - Vector2(5, 8 + sd["z"])).floor(), mod)
			3:
				var spd := ball.vel.length()
				if spd > 200.0 and ball.holder == null:
					# Speed streak: fading puffs strung out behind a hard-hit ball.
					var back := -ball.vel / spd
					var tc := Color("#fff4c2") if not ball.comet else Color("#ffb03a")
					for k in range(1, 5):
						var tp := ball.pos + back * (k * 5.0 * spd / 300.0) - Vector2(0, 3 + ball.z)
						var sz := 4.0 - k * 0.7
						draw_rect(Rect2((tp - Vector2(sz, sz) / 2.0).floor(), Vector2(sz, sz).ceil()), Color(tc, 0.55 - k * 0.12))
				draw_texture(Art.ball(int(ball.spin)), (ball.pos - Vector2(4, 7 + ball.z)).floor())

	if cine:
		Celebration.draw_front(self)
	# Goal frames in front of the actors
	var post := Color("#f7f7f2")
	for side in 2:
		var x := -Data.NET if side == 0 else Data.W
		draw_rect(Rect2(x, my - 2, Data.NET, 2), post)
		draw_rect(Rect2(x, my + Data.MOUTH * 2.0, Data.NET, 2), post)
		var bx := -2.0 if side == 0 else Data.W
		draw_rect(Rect2(bx, my - 2, 2, Data.MOUTH * 2.0 + 4.0), post)

	for f: Dictionary in fx:
		var sz: int = f["size"]
		var c: Color = f["col"]
		c.a = clampf(float(f["life"]) / float(f["max"]) * 1.6, 0.0, 1.0)
		if f.has("flut"):
			# Confetti tumbles: a wide strip, a thin edge, then the dark back side.
			var ph := int((float(f["flut"]) + float(f["life"]) * 14.0)) % 4
			var fs: Vector2 = [Vector2(3, 1), Vector2(2, 2), Vector2(1, 2), Vector2(2, 2)][ph]
			draw_rect(Rect2((f["pos"] as Vector2).floor(), fs), c if ph != 3 else c.darkened(0.35))
			continue
		draw_rect(Rect2((f["pos"] as Vector2).floor(), Vector2(sz, sz)), c)

	for pl: Player in players:
		if pl.charging and ball.holder == pl:
			_draw_charge(pl)
	_draw_cursors()
	for p: Player in players:
		if p.one_touch != "" and p.is_human and incoming_pass(p):
			var c := Color("#ffe14d") if int(time_s * 8.0) % 2 == 0 else Color.WHITE
			var s := "1-TOUCH " + p.one_touch
			var half := Art.text_width(s) / 2.0 + 3.0
			var x := clampf(p.pos.x, cam.x - vw / 2.0 + half, cam.x + vw / 2.0 - half)
			Art.text_c(self, x, floorf(p.pos.y - 34.0 - p.z), s, c)
	for t: Dictionary in floaters:
		var col: Color = t["col"]
		col.a = clampf(float(t["t"]) * 2.5, 0.0, 1.0)
		Art.text_c(self, (t["pos"] as Vector2).x, floorf((t["pos"] as Vector2).y), t["text"], col)


func _draw_player(p: Player) -> void:
	var f := "right" if p.facing.x >= 0.0 else "left"
	if absf(p.facing.y) > absf(p.facing.x) * 1.2:
		f = "front" if p.facing.y > 0.0 else "back"
	var pose := "idle"
	match p.state:
		Player.State.SLIDE:
			pose = "slide0" if p.st > 0.34 else "slide1"
			match p.style:
				"bat": pose = "swing"
				"racket": pose = "dive"
				"brawler": pose = "dive" if p.z > 0.5 else "down"
			f = "right" if p.facing.x >= 0.0 else "left"
		Player.State.RECOVER when p.slid:
			pose = "slide0"
			match p.style:
				"bat": pose = "idle"
				"racket", "brawler": pose = "down"
			f = "right" if p.facing.x >= 0.0 else "left"
		Player.State.DIVE:
			pose = "dive"
			f = "right" if p.facing.x >= 0.0 else "left"
		Player.State.STUN:
			pose = "idle" if p.frozen else "down"
			f = "right" if p.facing.x >= 0.0 else "left"
			if p.frozen:
				f = "front"
		Player.State.CHEER:
			pose = "cheer"
			f = "front"
		Player.State.SAD:
			pose = "idle"
			f = "front"
		_:
			if p.kick_t > 0.0 or p.state == Player.State.CHECK:
				pose = "kick"
				if p.style == "bat":
					pose = "swing"
				elif p.state == Player.State.CHECK and p.style == "racket":
					pose = "swat"
				elif p.state == Player.State.CHECK and p.style == "brawler":
					pose = "punch"
				if f == "front" or f == "back":
					f = "right" if p.facing.x >= 0.0 else "left"
			elif p.vel.length() > 12.0:
				pose = "run%d" % (int(p.anim * 0.14) % 4)
	if p.pose_override != "":
		pose = p.pose_override
	if p.face_override != "":
		f = p.face_override
	var tex := Art.player(p.species, p.kit, p.kit_key, p.role, f, pose)
	var mod := Color.WHITE
	if p.frozen:
		mod = Color(0.55, 0.85, 1.35)
	elif soda[p.team] > 0.0 and int(time_s * 14.0) % 2 == 0:
		mod = Color(1.35, 1.0, 0.85)
	elif p.state == Player.State.STUN and p.st < 0.3 and int(time_s * 20.0) % 2 == 0:
		mod = Color(1, 1, 1, 0.5)
	if p.alpha < 1.0:
		mod.a *= p.alpha
	if p.dash_t > 0.0 and p.state == Player.State.RUN:
		# Flickering flame tongues trailing the boots.
		var back := -p.facing.normalized()
		var base := (p.pos + back * 4.0).floor()
		var fl := float(int(time_s * 30.0) % 3)
		draw_rect(Rect2((base + back * (7.0 + fl)).floor() - Vector2(1, 3), Vector2(3, 3)), Color("#e8413c"))
		draw_rect(Rect2((base + back * (4.0 + fl * 0.5)).floor() - Vector2(2, 4), Vector2(4, 4)), Color("#ff8a2a"))
		draw_rect(Rect2(base - Vector2(2, 4), Vector2(4, 3)), Color("#ffe14d"))
	if p.style == "baby":
		# The giant baby is drawn at double size.
		draw_texture_rect(tex, Rect2((p.pos - Vector2(24, 44 + p.z)).floor(), Vector2(48, 48)), false, mod)
	else:
		var bob := 0.0
		if p.style == "racket" and pose.begins_with("run"):
			bob = floorf(absf(sin(p.anim * 0.22)) * 4.0)   # goofy bouncing run
		draw_texture(tex, (p.pos - Vector2(12, 22 + p.z + bob)).floor(), mod)
	if p.state == Player.State.STUN and not p.frozen:
		var ang := time_s * 9.0
		for i in 3:
			var o := Vector2(cos(ang + i * 2.1) * 7.0, sin(ang + i * 2.1) * 2.5)
			draw_rect(Rect2((p.pos + o + Vector2(0, -14 - p.z)).floor(), Vector2(2, 2)), Color("#ffe14d"))


func _draw_charge(p: Player) -> void:
	var w := 26
	var at := (p.pos + Vector2(-w / 2.0, 5.0)).floor()
	draw_rect(Rect2(at - Vector2.ONE, Vector2(w + 2, 5)), Color("#1a1423"))
	draw_rect(Rect2(at, Vector2(w, 3)), Color("#4a4458"))
	var lo := Data.PERFECT_LO * w
	var hi := Data.PERFECT_HI * w
	draw_rect(Rect2(at + Vector2(lo, 0), Vector2(hi - lo, 3)), Color("#2f8fa8"))
	var perfect := p.charge >= Data.PERFECT_LO and p.charge <= Data.PERFECT_HI
	var col := Color("#7df0ff") if perfect else (Color("#ffb03a") if p.charge < Data.PERFECT_LO else Color("#ff5a5a"))
	if meter[p.team] >= 100.0:
		col = Color("#fff4c2") if int(time_s * 12.0) % 2 == 0 else Color("#ffb03a")
		Art.text_c(self, p.pos.x, at.y + 5.0, "SPECIAL", col)
	draw_rect(Rect2(at, Vector2(floorf(p.charge * w), 3)), col)


func _draw_cursors() -> void:
	for team in 2:
		if humans[team].is_empty():
			continue
		var p: Player = active[team]
		var col := Color("#ffe14d") if team == 0 else Color("#7df0ff")
		var y := p.pos.y - 28.0 - p.z + sin(time_s * 7.0) * 1.5
		var x := floorf(p.pos.x)
		if p.stamina < 1.0 and not p.charging:
			var sw := 14.0
			var sa := (p.pos + Vector2(-sw / 2.0, 4.0)).floor()
			draw_rect(Rect2(sa - Vector2.ONE, Vector2(sw + 2.0, 3.0)), Color("#1a1423"))
			draw_rect(Rect2(sa, Vector2(floorf(sw * p.stamina), 1.0)), Color("#ff8a8a") if p.winded else Color("#9df06a"))
		var tag := "P1" if team == 0 else "P2"
		if humans[0].size() + humans[1].size() > 2:
			Art.text_c(self, x, floorf(y) - 9, tag, col)


func _draw_hud() -> void:
	if cine:
		_draw_cine_hud()
		return
	# Scoreboard: kit chips, short names and a big score, with the clock tab below.
	var t0: Dictionary = teams[0]
	var t1: Dictionary = teams[1]
	var kit0: Array = team_kit(0)
	var kit1: Array = team_kit(1)
	var score_s := "%d-%d" % [score[0], score[1]]
	var bw := Art.text_width(score_s, 2) + 96.0
	var bx := floorf(vw / 2.0 - bw / 2.0)
	Art.panel(self, Rect2(bx, 2, bw, 20))
	for side in 2:
		var kit: Array = kit0 if side == 0 else kit1
		var chip_x := bx + 4.0 if side == 0 else bx + bw - 10.0
		draw_rect(Rect2(chip_x - 1.0, 5, 8, 14), Art.OUTLINE)
		draw_rect(Rect2(chip_x, 6, 6, 12), kit[0])
		draw_rect(Rect2(chip_x, 12, 6, 2), kit[1])
		var short: String = (t0 if side == 0 else t1)["short"]
		var nx := bx + 14.0 if side == 0 else bx + bw - 14.0 - Art.text_width(short)
		Art.text(self, Vector2(nx, 8), short, Color.WHITE)
	Art.text_c(self, vw / 2.0, 5, score_s, Color("#ffe14d"), 2)
	var clock_s := "SUDDEN BONK" if overtime else "%d:%02d" % [int(ceilf(clock)) / 60, int(ceilf(clock)) % 60]
	var clock_col := Color("#ff8a8a") if overtime or clock < 20.0 else Color.WHITE
	var cw := Art.text_width(clock_s) + 10.0
	Art.panel(self, Rect2(floorf(vw / 2.0 - cw / 2.0), 23, cw, 11))
	Art.text_c(self, vw / 2.0, 25, clock_s, clock_col)

	_draw_meter(0, 4.0)
	_draw_meter(1, vw - 4.0 - 104.0 - (26.0 if touch_hints else 0.0))
	_draw_minimap()

	if banner_t > 0.0 and banner != "":
		var sc := 3 if banner.length() < 11 else 2
		var y := floorf(vh * 0.34)
		var band := Rect2(0, y - 8, vw, 24 + 8 * sc + (10 if banner2 != "" else 0))
		draw_rect(band, Color(0.05, 0.04, 0.09, 0.72))
		draw_rect(Rect2(0, band.position.y, vw, 2), banner_col)
		draw_rect(Rect2(0, band.end.y - 2, vw, 2), banner_col)
		Art.text_c(self, vw / 2.0, y, banner, banner_col, sc)
		if banner2 != "":
			Art.text_c(self, vw / 2.0, y + 8 * sc + 4, banner2, Color.WHITE)

	if show_hints and touch_hints:
		Art.text_c(self, vw / 2.0, floorf(vh * 0.62), "LEFT THUMB MOVES. HOLD SHOOT AND", Color("#fff4c2"))
		Art.text_c(self, vw / 2.0, floorf(vh * 0.62) + 10, "LET GO WHEN THE BAR IS IN THE BLUE.", Color("#fff4c2"))
	elif show_hints:
		Art.text_c(self, vw / 2.0, vh - 70, "J PASS/SWAP   K SHOOT/SLIDE   L THRU/TACKLE", Color("#fff4c2"))
		Art.text_c(self, vw / 2.0, vh - 60, "HOLD SPACE SPRINT   FULL SPARK: HOLD K   U ITEM", Color("#fff4c2"))

	if phase == Phase.REPLAY:
		if int(time_s * 2.5) % 2 == 0:
			draw_circle(Vector2(10, 43), 3.0, Color("#ff3b3b"))
		Art.text(self, Vector2(16, 39), "REPLAY", Color.WHITE)
	if phase == Phase.REPLAY and cut_t > 0.0:
		# Cut to a REPLAY card that wipes off to the right.
		var p := 1.0 - cut_t / CUT_LEN
		var x := floorf(vw * maxf(0.0, (p - 0.45) / 0.55) ** 2)
		draw_rect(Rect2(x, 0, vw, vh), Color("#14101f"))
		draw_rect(Rect2(x, 0, 3, vh), Color.WHITE)
		var kit: Color = team_kit(cel_team)[0]
		draw_rect(Rect2(x, vh / 2.0 - 22.0, vw, 44), kit.darkened(0.35))
		Art.text_c(self, x + vw / 2.0, vh / 2.0 - 12.0, "REPLAY", Color.WHITE, 3)
	if cutscene():
		var hint := "TAP TO SKIP" if touch_hints else "PRESS J TO SKIP"
		Art.text_c(self, vw / 2.0, vh - 58.0, hint, Color(1, 1, 1, 0.75))
	if flash > 0.0:
		draw_rect(Rect2(0, 0, vw, vh), Color(1, 1, 1, clampf(flash, 0.0, 0.5)))

	if paused:
		draw_rect(Rect2(0, 0, vw, vh), Color(0.03, 0.02, 0.07, 0.72))
		Art.text_c(self, vw / 2.0, vh / 2.0 - 45.0, "PAUSED", Color.WHITE, 3)
		var opts := ["RESUME", "QUIT MATCH"]
		for i in 2:
			var c := Color("#ffe14d") if pause_row == i else Color("#a8a4b8")
			Art.text_c(self, vw / 2.0, vh / 2.0 - 1.0 + i * 16, ("> " + opts[i] + " <") if pause_row == i else opts[i], c)


func _draw_cine_hud() -> void:
	var td: Dictionary = teams[cel_team]
	var kit: Array = team_kit(cel_team)
	var k0: Color = kit[0]
	var k1: Color = kit[1]
	# Vignette pulls the eye to the middle.
	var vg := Color(0.04, 0.02, 0.08, 0.55)
	var clear := Color(vg, 0.0)
	var edge := 70.0
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(edge, 0), Vector2(edge, vh), Vector2(0, vh)]), PackedColorArray([vg, clear, clear, vg]))
	draw_polygon(PackedVector2Array([Vector2(vw - edge, 0), Vector2(vw, 0), Vector2(vw, vh), Vector2(vw - edge, vh)]), PackedColorArray([clear, vg, vg, clear]))
	var bar := floorf(32.0 * clampf(cel_time * 5.0, 0.0, 1.0))
	draw_rect(Rect2(0, 0, vw, bar), Color("#0c0814"))
	draw_rect(Rect2(0, vh - bar, vw, bar), Color("#0c0814"))
	draw_rect(Rect2(0, bar, vw, 2), k0)
	draw_rect(Rect2(0, bar + 2, vw, 1), Color(k1, 0.8))
	draw_rect(Rect2(0, vh - bar - 2, vw, 2), k0)
	draw_rect(Rect2(0, vh - bar - 3, vw, 1), Color(k1, 0.8))
	if bar >= 32.0:
		# Name card: crest, team and score up top.
		var nw := Art.text_width(td["name"]) + 30.0
		var star_name := cel_by
		Art.panel(self, Rect2(6, 6, nw, 19), k0, 0.95)
		draw_rect(Rect2(10, 10, 11, 11), Art.OUTLINE)
		draw_rect(Rect2(11, 11, 9, 9), k0)
		draw_rect(Rect2(13, 13, 5, 5), k1)
		Art.text(self, Vector2(25, 12), td["name"], Color.WHITE)
		if star_name != "":
			Art.text(self, Vector2(nw + 14, 12), "GOAL BY " + star_name, Color("#ffe14d"))
		var sc := "%d-%d" % [score[0], score[1]]
		var sw := Art.text_width(sc, 2)
		Art.panel(self, Rect2(vw - sw - 18, 5, sw + 12, 21), Color("#ffe14d"), 0.95)
		Art.text(self, Vector2(vw - sw - 12, 8), sc, Color("#ffe14d"), 2)
		# The celebration's name on a slanted band that slides in.
		var reveal := clampf((cel_time - 0.35) * 3.0, 0.0, 1.0)
		if reveal > 0.0:
			var name := String(cel[0])
			var bw := Art.text_width(name, 2) + 40.0
			var cx := vw / 2.0
			var x0 := cx - bw / 2.0 - (1.0 - reveal) * vw
			var y0 := vh - 29.0
			var band := PackedVector2Array([Vector2(x0 + 8, y0), Vector2(x0 + bw + 8, y0), Vector2(x0 + bw - 8, y0 + 22), Vector2(x0 - 8, y0 + 22)])
			var ol := PackedVector2Array([Vector2(x0 + 7, y0 - 1), Vector2(x0 + bw + 10, y0 - 1), Vector2(x0 + bw - 7, y0 + 23), Vector2(x0 - 10, y0 + 23)])
			draw_colored_polygon(ol, Art.OUTLINE)
			draw_colored_polygon(band, k0.darkened(0.25))
			draw_rect(Rect2(x0 + 6, y0, bw, 2), k0.lightened(0.3))
			draw_rect(Rect2(x0 - 7, y0 + 20, bw, 2), k1)
			var shine := fmod(cel_time * 0.7, 1.0) * (bw + 60.0) - 30.0
			draw_colored_polygon(PackedVector2Array([Vector2(x0 + shine, y0), Vector2(x0 + shine + 8, y0), Vector2(x0 + shine, y0 + 22), Vector2(x0 + shine - 8, y0 + 22)]), Color(1, 1, 1, 0.18))
			Art.text_c(self, x0 + bw / 2.0, y0 + 3, name, Color.WHITE, 2)
		var hint := "TAP TO SKIP" if touch_hints else "J TO SKIP"
		Art.text(self, Vector2(vw - 6 - Art.text_width(hint), vh - 9), hint, Color(1, 1, 1, 0.4))
	if cel_finish:
		# The team name slams in on a slanted banner over the freeze-frame.
		var k := clampf((cel_time - (Celebration.LENGTH - Celebration.FINISH)) * 7.0, 0.0, 1.0)
		var ox := floorf((1.0 - k) * vw)
		var y := floorf(vh * 0.6)
		var sl := 14.0
		draw_colored_polygon(PackedVector2Array([Vector2(ox - 20, y - 9 + sl), Vector2(ox + vw + 20, y - 9 - sl * 0.2),
			Vector2(ox + vw + 20, y + 31 - sl * 0.2), Vector2(ox - 20, y + 31 + sl)]), Art.OUTLINE)
		draw_colored_polygon(PackedVector2Array([Vector2(ox - 20, y - 6 + sl), Vector2(ox + vw + 20, y - 6 - sl * 0.2),
			Vector2(ox + vw + 20, y + 28 - sl * 0.2), Vector2(ox - 20, y + 28 + sl)]), k0.darkened(0.15))
		draw_line(Vector2(ox - 20, y - 5 + sl), Vector2(ox + vw + 20, y - 5 - sl * 0.2), k1, 3.0)
		draw_line(Vector2(ox - 20, y + 27 + sl), Vector2(ox + vw + 20, y + 27 - sl * 0.2), k1, 3.0)
		var t3 := cel_time - (Celebration.LENGTH - Celebration.FINISH)
		var sh := ox + t3 * vw * 1.6 - 60.0
		draw_colored_polygon(PackedVector2Array([Vector2(sh, y - 6), Vector2(sh + 22, y - 6), Vector2(sh + 6, y + 32), Vector2(sh - 16, y + 32)]), Color(1, 1, 1, 0.22))
		var slam := String(td["name"]) + "!"
		var sx := ox + vw / 2.0
		var ty := y + 2 + sl * 0.4
		for o: Vector2 in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(3, 3)]:
			Art.text_c(self, sx + o.x, ty + o.y, slam, Art.OUTLINE, 3, false)
		Art.text_c(self, sx, ty, slam, Color.WHITE, 3, false)
		var tw := Art.text_width(slam, 3) / 2.0
		for side: float in [-1.0, 1.0]:
			var sp := Vector2(sx + side * (tw + 16.0), ty + 10)
			var spin := cel_time * 6.0 * side
			for i in 4:
				var ang := spin + i * PI / 2.0
				draw_line(sp, sp + Vector2(cos(ang), sin(ang)) * 7.0, Color("#ffe14d"), 2.0)
			draw_rect(Rect2(sp - Vector2(2, 2), Vector2(4, 4)), Color.WHITE)
	if flash > 0.0:
		draw_rect(Rect2(0, 0, vw, vh), Color(1, 1, 1, clampf(flash, 0.0, 0.5)))


func _draw_meter(team: int, x: float) -> void:
	var y := 30.0 if touch_hints else vh - 12.0
	var w := 76.0
	var full: bool = meter[team] >= 100.0
	var box := x if team == 0 else x + 104.0 - 18.0
	var mx := x + 20.0 if team == 0 else x
	if touch_hints:
		Art.panel(self, Rect2(x - 3.0, y - 12.0, 110.0, 23.0), Color(0, 0, 0, 0), 0.55)
	# Item slot
	Art.panel(self, Rect2(box, y - 10.0, 18, 18), team_kit(team)[0])
	if item[team] != Data.Item.NONE:
		draw_texture(Art.item_icon(item[team]), Vector2(box + 4.0, y - 6.0))
	# Spark bar
	draw_rect(Rect2(mx - 1.0, y - 1.0, w + 4.0, 10), Art.OUTLINE)
	draw_rect(Rect2(mx, y, w + 2.0, 8), Color("#2a2438"))
	var col := Color("#ffb03a")
	if full:
		col = Color("#fff4c2") if int(time_s * 9.0) % 2 == 0 else Color("#ff7a2f")
	var fill: float = w * meter[team] / 100.0
	draw_rect(Rect2(mx + 1.0, y + 1.0, fill, 6), col)
	draw_rect(Rect2(mx + 1.0, y + 1.0, fill, 1), col.lightened(0.45))
	draw_rect(Rect2(mx + 1.0, y + 6.0, fill, 1), col.darkened(0.3))
	for q in range(1, 4):
		draw_rect(Rect2(mx + 1.0 + w * q / 4.0, y + 1.0, 1, 6), Color(0, 0, 0, 0.35))
	Art.text(self, Vector2(mx, y - 10.0), "COMET!" if full else "SPARK", col if full else Color("#d8d4e8"))


func _draw_minimap() -> void:
	var mw := 80.0
	var mh := 42.0
	var at := Vector2(floorf(vw / 2.0 - mw / 2.0), vh - mh - 3.0)
	var sc := Vector2(mw / Data.W, mh / Data.H)
	var ar: Dictionary = Data.ARENAS[arena]
	var line := Color(ar["line"], 0.65)
	Art.panel(self, Rect2(at - Vector2(5, 3), Vector2(mw + 10.0, mh + 6.0)), Color(0, 0, 0, 0), 0.6)
	draw_rect(Rect2(at, Vector2(mw, mh)), Color((ar["grass"][0] as Color).darkened(0.1), 0.7))
	for k in range(1, 10, 2):
		draw_rect(Rect2(at.x + k * mw / 10.0, at.y, mw / 10.0, mh), Color(1, 1, 1, 0.04))
	# Touchline, halfway line, centre circle, penalty boxes, six-yard boxes and goals.
	draw_rect(Rect2(at, Vector2(mw, mh)), line, false, 1.0)
	draw_line(at + Vector2(mw / 2.0, 0), at + Vector2(mw / 2.0, mh), line, 1.0)
	draw_arc(at + Vector2(mw, mh) / 2.0, 56.0 * sc.y, 0.0, TAU, 20, line, 1.0)
	for side in 2:
		var bx := 0.0 if side == 0 else Data.W - 104.0
		draw_rect(Rect2(at + Vector2(bx, Data.H / 2.0 - 104.0) * sc, Vector2(104.0, 208.0) * sc), line, false, 1.0)
		var sx := 0.0 if side == 0 else Data.W - 40.0
		draw_rect(Rect2(at + Vector2(sx, Data.H / 2.0 - 68.0) * sc, Vector2(40.0, 136.0) * sc), line, false, 1.0)
		var gx := at.x - 3.0 if side == 0 else at.x + mw
		draw_rect(Rect2(gx, at.y + (Data.H / 2.0 - Data.MOUTH) * sc.y, 3.0, Data.MOUTH * 2.0 * sc.y), Color(1, 1, 1, 0.85))
	# Dots in each side's own kit colour, outlined so they read on any turf.
	var dot := [team_kit(0)[0] as Color, team_kit(1)[0] as Color]
	var c0: Color = dot[0]
	var c1: Color = dot[1]
	if Vector3(c0.r - c1.r, c0.g - c1.g, c0.b - c1.b).length() < 0.4:
		dot[1] = Color("#7df0ff")   # kits too alike to tell apart at this size
	for p: Player in players:
		var pt := (at + p.pos * sc).floor()
		var ring := Color.WHITE if active[p.team] == p and humans[p.team].size() > 0 else Art.OUTLINE
		draw_rect(Rect2(pt - Vector2.ONE, Vector2(4, 4)), ring)
		draw_rect(Rect2(pt, Vector2(2, 2)), dot[p.team])
	var bp := (at + ball.pos * sc).floor()
	draw_rect(Rect2(bp - Vector2.ONE, Vector2(4, 4)), Color("#1a1423"))
	draw_rect(Rect2(bp, Vector2(2, 2)), Color.WHITE)
