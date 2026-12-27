extends Node2D
## Title, how-to-play, match setup and results screens.

enum Screen { TITLE, HELP, SETUP, MATCH, RESULT, BRACKET }

var screen := Screen.TITLE
var game: Game = null
var row := 0
var t := 0.0
var mode := 0   # 0 vs CPU, 1 two player, 2 watch, 3 Clobber Cup
var team_a := 0
var team_b := 2
var arena := 0
var minutes := 3
var difficulty := 1
var result: Dictionary = {}
var cup: Cup = null
var _shot_dir := ""
var _shot_n := 0
var _shot_t := 0.0
var _shot_max := 8
var _shot_gap := 2.0
var touch_mode := false
var touch: TouchPad = null

const TITLE_OPTS := ["1P VS CPU", "2P VERSUS", "WATCH CPU", "CLOBBER CUP", "HOW TO PLAY", "QUIT"]
const HELP_ROW := 4
## Menus are laid out on a 480x270 card centred in whatever screen we get.
const CARD := Vector2(480, 270)
const SETUP_ROWS := ["TEAM A", "TEAM B", "ARENA", "LENGTH", "CPU LEVEL", "KICK OFF!"]
## The cup picks your opponents and arenas itself, so its setup skips those rows.
const CUP_ROWS := [0, 3, 4, 5]
const CUP_LABELS := ["YOUR TEAM", "", "", "LENGTH", "CPU LEVEL", "START CUP!"]


func _ready() -> void:
	Controls.setup()
	Sfx.setup(self)
	touch = TouchPad.new()
	touch.main = self
	touch.z_index = 10
	add_child(touch)
	var args := OS.get_cmdline_user_args()
	touch_mode = DisplayServer.is_touchscreen_available() or "--touch" in args
	for a in args:
		if a.begins_with("--shot="):
			_shot_dir = a.substr(7)
		elif a.begins_with("--shot-max="):
			_shot_max = a.substr(11).to_int()
		elif a.begins_with("--shot-gap="):
			_shot_gap = a.substr(11).to_float()
		elif a.begins_with("--teams="):
			var tp := a.substr(8).split(",")
			team_a = tp[0].to_int()
			team_b = tp[1].to_int()
		elif a == "--screen=help":
			screen = Screen.HELP
		elif a == "--screen=setup":
			screen = Screen.SETUP
		elif a == "--screen=cup":
			mode = 3
			screen = Screen.SETUP
		elif a.begins_with("--screen=bracket"):
			# Screenshot aid: a cup after a semi-final win (or loss with "-lost").
			mode = 3
			cup = Cup.new()
			cup.start(team_a)
			if a.ends_with("-lost"):
				cup.record(1, 2)
			else:
				cup.record(3, 1, true)
				if a.ends_with("-won"):
					cup.record(4, 2)
			screen = Screen.BRACKET
	if "--demo" in args or "--demo1p" in args:
		mode = 0 if "--demo1p" in args else 2
		arena = 1 if "--arena1" in args else (2 if "--arena2" in args else 0)
		_start_match()
	elif _shot_dir == "":
		Sfx.music(true)


func _start_match() -> void:
	screen = Screen.MATCH
	Sfx.music(true)
	var hum: Array = [[], []]
	var opp := team_b
	var where := arena
	if mode == 3:
		opp = cup.next_opponent()
		where = cup.next_arena()
	if mode == 0 or mode == 3:
		hum = [["p1_", "p2_"], []]
	elif mode == 1:
		hum = [["p1_"], ["p2_"]]
	game = Game.new()
	game.finished.connect(_on_finished)
	game.quit_requested.connect(_on_quit)
	add_child(game)
	game.touch_hints = touch_mode
	game.setup({"team0": team_a, "team1": opp, "humans": hum, "difficulty": difficulty,
		"arena": where, "minutes": minutes})
	queue_redraw()


func _on_finished(res: Dictionary) -> void:
	result = res
	var won: bool = res["score"][0] > res["score"][1]
	if won and mode == 0:
		_arcade_win("d%d" % difficulty)
	if mode == 3 and cup != null:
		var sc: Array = res["score"]
		result["cup_round"] = cup.round_name()
		cup.record(sc[0], sc[1], res.get("overtime", false))
		if won:
			_arcade_win("cup" if cup.won() else "final")
	_close_game()
	screen = Screen.RESULT
	row = 0


## Remembers a win where the Little Guy Arcade page (same site) looks for it, to give out stars.
func _arcade_win(key: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{const w=JSON.parse(localStorage.getItem('lga-clob')||'{}');w['%s']=1;localStorage.setItem('lga-clob',JSON.stringify(w))}catch(e){}" % key, true)


func _on_quit() -> void:
	_close_game()
	cup = null
	screen = Screen.TITLE
	row = 0


func _close_game() -> void:
	if game != null:
		game.queue_free()
		game = null
	Sfx.crowd(false)


func _process(dt: float) -> void:
	t += dt
	if _shot_dir != "":
		_shot_t += dt
		if _shot_t >= _shot_gap:
			_shot_t = 0.0
			_take_shot()
	match screen:
		Screen.TITLE: _title_input()
		Screen.HELP: _help_input()
		Screen.SETUP: _setup_input()
		Screen.RESULT: _result_input()
		Screen.BRACKET: _bracket_input()
	if screen != Screen.MATCH:
		queue_redraw()


func _take_shot() -> void:
	_shot_n += 1
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/shot_%02d.png" % [_shot_dir, _shot_n])
	if _shot_n >= _shot_max:
		get_tree().quit()


func _title_opts() -> Array:
	if OS.has_feature("web") or OS.has_feature("mobile"):
		return TITLE_OPTS.slice(0, HELP_ROW + 1)
	return TITLE_OPTS


func _title_input() -> void:
	var n := _title_opts().size()
	if Input.is_action_just_pressed("m_up"):
		row = wrapi(row - 1, 0, n)
		Sfx.play("blip")
	if Input.is_action_just_pressed("m_down"):
		row = wrapi(row + 1, 0, n)
		Sfx.play("blip")
	if Input.is_action_just_pressed("m_ok"):
		_title_pick(row)


func _title_pick(i: int) -> void:
	row = i
	Sfx.play("ok")
	match row:
		0, 1, 2, 3:
			mode = row
			screen = Screen.SETUP
			row = 0
		HELP_ROW:
			screen = Screen.HELP
		5:
			get_tree().quit()


func _help_input() -> void:
	if Input.is_action_just_pressed("m_ok") or Input.is_action_just_pressed("m_back"):
		Sfx.play("ok")
		screen = Screen.TITLE
		row = HELP_ROW


func _setup_input() -> void:
	if Input.is_action_just_pressed("m_back"):
		Sfx.play("blip")
		screen = Screen.TITLE
		row = 0
		return
	var n := _setup_rows().size()
	if Input.is_action_just_pressed("m_up"):
		row = wrapi(row - 1, 0, n)
		Sfx.play("blip")
	if Input.is_action_just_pressed("m_down"):
		row = wrapi(row + 1, 0, n)
		Sfx.play("blip")
	var d := 0
	if Input.is_action_just_pressed("m_left"): d = -1
	if Input.is_action_just_pressed("m_right"): d = 1
	if d != 0:
		_setup_change(d)
	if Input.is_action_just_pressed("m_ok"):
		_setup_ok()


## The setup rows shown for the current mode, as indexes into SETUP_ROWS.
func _setup_rows() -> Array:
	return CUP_ROWS if mode == 3 else range(SETUP_ROWS.size())


func _setup_change(d: int) -> void:
	Sfx.play("blip")
	match _setup_rows()[row]:
		0: team_a = wrapi(team_a + d, 0, Data.TEAMS.size())
		1: team_b = wrapi(team_b + d, 0, Data.TEAMS.size())
		2: arena = wrapi(arena + d, 0, Data.ARENAS.size())
		3: minutes = clampi(minutes + d, 1, 8)
		4: difficulty = wrapi(difficulty + d, 0, Data.DIFFICULTY.size())


func _setup_ok() -> void:
	var last := _setup_rows().size() - 1
	if row != last:
		row = last
		Sfx.play("blip")
		return
	Sfx.play("ok")
	if mode == 3:
		cup = Cup.new()
		cup.start(team_a)
		screen = Screen.BRACKET
		row = 0
	else:
		_start_match()


func _card_offset() -> Vector2:
	return ((get_viewport_rect().size - CARD) / 2.0).floor()


## Tapping works on every menu: rows are tapped directly, values change with the
## left or right half of their text, and the bottom line is the back button.
func _input(event: InputEvent) -> void:
	if screen == Screen.MATCH or not (event is InputEventScreenTouch):
		return
	var e := event as InputEventScreenTouch
	if not e.pressed:
		return
	touch_mode = true
	get_viewport().set_input_as_handled()
	if touch != null and touch.portrait():
		return
	var at := e.position - _card_offset()
	match screen:
		Screen.TITLE:
			for i in _title_opts().size():
				if absf(at.y - (100 + i * 16)) <= 8.0 and absf(at.x - 240.0) < 90.0:
					_title_pick(i)
		Screen.HELP:
			Sfx.play("ok")
			screen = Screen.TITLE
			row = HELP_ROW
		Screen.SETUP:
			if at.y >= 236.0:
				Sfx.play("blip")
				screen = Screen.TITLE
				row = 0
				return
			var n := _setup_rows().size()
			for i in n:
				var y := 130 + i * 18
				var h := 12.0 if i == n - 1 else 8.0
				if at.y < y - 5.0 or at.y > y + h + 5.0:
					continue
				row = i
				if i == n - 1:
					_setup_ok()
				elif at.x >= 200.0:
					_setup_change(-1 if at.x < 300.0 else 1)
				else:
					Sfx.play("blip")
		Screen.RESULT:
			if at.y >= 226.0:
				Sfx.play("ok")
				if mode == 3 and cup != null:
					screen = Screen.BRACKET
				else:
					screen = Screen.SETUP if at.x < 240.0 else Screen.TITLE
				row = 0
		Screen.BRACKET:
			if at.y >= 226.0:
				if at.x < 240.0 and not _cup_over():
					_cup_play()
				else:
					_cup_leave()


func _result_input() -> void:
	if mode == 3 and cup != null:
		if Input.is_action_just_pressed("m_ok") or Input.is_action_just_pressed("m_back"):
			Sfx.play("ok")
			screen = Screen.BRACKET
			row = 0
		return
	if Input.is_action_just_pressed("m_ok") or Input.is_action_just_pressed("m_back"):
		Sfx.play("ok")
		screen = Screen.SETUP if not Input.is_action_just_pressed("m_back") else Screen.TITLE
		row = 0


func _cup_over() -> bool:
	return cup == null or cup.stage == Cup.Round.DONE


func _bracket_input() -> void:
	if Input.is_action_just_pressed("m_back"):
		_cup_leave()
	elif Input.is_action_just_pressed("m_ok"):
		if _cup_over():
			_cup_leave()
		else:
			_cup_play()


func _cup_play() -> void:
	Sfx.play("ok")
	_start_match()


func _cup_leave() -> void:
	Sfx.play("ok")
	cup = null
	screen = Screen.TITLE
	row = 3


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if screen == Screen.MATCH:
		return
	_draw_backdrop()
	draw_set_transform(_card_offset())
	match screen:
		Screen.TITLE: _draw_title()
		Screen.HELP: _draw_help()
		Screen.SETUP: _draw_setup()
		Screen.RESULT: _draw_result()
		Screen.BRACKET: _draw_bracket()


func _draw_backdrop() -> void:
	var a := Color("#378a44")
	var b := Color("#3f9b4c")
	var off := fmod(t * 16.0, 96.0)
	var s := get_viewport_rect().size
	for i in range(-1, int(s.x / 96.0) + 2):
		draw_rect(Rect2(i * 96 + off - 48.0, 0, 48, s.y), a)
		draw_rect(Rect2(i * 96 + off, 0, 48, s.y), b)
	# A stand of fans along the top, then the boards.
	var crowd := Art.crowd(0, int(t * 2.0))
	var cw := crowd.get_width()
	for i in range(0, int(s.x / cw) + 2):
		draw_texture(crowd, Vector2(i * cw - fmod(t * 6.0, cw), 0))
	draw_rect(Rect2(0, 46, s.x, 10), Color("#6b4a32"))
	draw_rect(Rect2(0, 46, s.x, 1), Color("#9a7254"))
	draw_rect(Rect2(0, 55, s.x, 2), Color("#3a2718"))
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.05, 0.03, 0.1, 0.45))
	# Darken the edges a touch.
	for k in 6:
		var e := 6.0 + k * 6.0
		var c := Color(0.02, 0.01, 0.05, 0.05)
		draw_rect(Rect2(0, 0, e, s.y), c)
		draw_rect(Rect2(s.x - e, 0, e, s.y), c)
		draw_rect(Rect2(0, s.y - e, s.x, e), c)


func _team_sprite(team: int, x: float, y: float, facing: String, pose: String, kit_alt := false) -> void:
	var td: Dictionary = Data.TEAMS[team]
	var kit: Array = td["alt"] if kit_alt else td["kit"]
	var key := "%d%s" % [team, "alt" if kit_alt else ""]
	var tex := Art.player(td["species"], kit, key, Player.Role.CAPTAIN, facing, pose)
	draw_texture_rect(Art.shadow(14), Rect2(x + 10, y + 40, 28, 8), false)
	draw_texture_rect(tex, Rect2(x, y, 48, 48), false)


func _draw_title() -> void:
	var bob := floorf(sin(t * 2.5) * 2.0)
	var lx := floorf(240 - Art.text_width("CLOBBERBALL", 4) / 2.0)
	for o: Vector2 in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 6), Vector2(-2, 6), Vector2(2, 6), Vector2(-2, 4), Vector2(2, 4)]:
		Art.text(self, Vector2(lx, 26 + bob) + o, "CLOBBERBALL", Art.OUTLINE, 4, false)
	Art.text(self, Vector2(lx, 30 + bob), "CLOBBERBALL", Color("#e8662a"), 4, false)
	Art.text(self, Vector2(lx, 28 + bob), "CLOBBERBALL", Color("#ffb03a"), 4, false)
	Art.text(self, Vector2(lx, 26 + bob), "CLOBBERBALL", Color("#ffe14d"), 4, false)
	Art.text_c(self, 240, 66, "NO WHISTLES. NO MERCY. ALL GOALS.", Color("#f7f4ea"))
	# A little parade across the title.
	for i in Data.TEAMS.size():
		var x := fposmod(t * 34.0 + i * 560.0 / Data.TEAMS.size(), 560.0) - 50.0
		var f := "run%d" % (int(t * 9.0 + i) % 4)
		_team_sprite(i, x, 208, "right", f)
	var bx := fposmod(t * 34.0 + 62.0, 560.0) - 50.0
	var hop := absf(sin(t * 6.0)) * 18.0
	draw_texture_rect(Art.ball(int(t * 8.0)), Rect2(bx, 240 - hop, 16, 16), false)
	var opts := _title_opts()
	Art.panel(self, Rect2(168, 89, 144, opts.size() * 16 + 6), Color("#ffd23f"), 0.85)
	for i in opts.size():
		var sel := row == i and not touch_mode
		var label: String = opts[i]
		Art.text_c(self, 240, 96 + i * 16, ("> " + label + " <") if sel else label,
			Color("#ffe14d") if sel else Color("#d8d4e8"), 1)
	Art.text_c(self, 240, 194, "TAP TO CHOOSE" if touch_mode else "W/S OR ARROWS, THEN ENTER", Color("#a8a4b8"))


func _draw_help() -> void:
	Art.panel(self, Rect2(14, 10, 452, 250), Color("#ffd23f"), 0.93)
	Art.text_c(self, 240, 16, "HOW TO PLAY", Color("#ffd23f"), 2)
	var y := 38
	var lines := [
		["", "P1     SOLO ALT  P2     PAD", Color("#7df0ff")],
		["MOVE", "WASD   ARROWS    ARROWS STICK", Color.WHITE],
		["PASS", "J      Z         NUM1   A", Color.WHITE],
		["SHOOT", "K      X         NUM2   X", Color.WHITE],
		["THRU", "L      C         NUM3   B", Color.WHITE],
		["ITEM", "U      V         NUM0   Y", Color.WHITE],
		["SPRINT", "SPACE  B         ENTER  RB", Color.WHITE],
	]
	for l: Array in lines:
		Art.text(self, Vector2(30, y), l[0], Color("#ffe14d"))
		Art.text(self, Vector2(84, y), l[1], l[2])
		y += 11
	y += 5
	var tips := [
		"NO BALL? PASS SWITCHES PLAYER, SHOOT IS A SLIDE",
		"TACKLE AND THRU IS A STANDING TACKLE THAT STEALS.",
		"THRU PASS PLAYS A TEAMMATE INTO SPACE AHEAD. PRESS",
		"A BUTTON AS A PASS ARRIVES TO STRIKE IT FIRST TIME.",
		"HOLD SHOOT AND RELEASE IN THE BLUE ZONE FOR A",
		"PERFECT SHOT. HOLD UP OR DOWN TO AIM.",
		"PASSES, TACKLES AND PERFECTS BUILD SPARK. WHEN",
		"IT'S FULL, KEEP HOLDING SHOOT TO FIRE YOUR TEAM'S",
		"SPECIAL COMET. HOLD SPRINT TO RUN, IT USES STAMINA.",
		"KNOCK RIVALS INTO THE WALL FOR A BONK. HIT SOMEONE",
		"FAR FROM THE BALL AND THEIR TEAM GETS AN ITEM.",
	]
	for s: String in tips:
		Art.text(self, Vector2(30, y), s, Color("#e8e4f4"))
		y += 10
	Art.text_c(self, 240, 248, "TAP TO GO BACK" if touch_mode else "ENTER TO GO BACK", Color("#a8a4b8"))


func _draw_setup() -> void:
	Art.panel(self, Rect2(14, 10, 452, 250), Color("#ffd23f"), 0.93)
	var modes := ["1P VS CPU", "2P VERSUS", "WATCH CPU", "CLOBBER CUP"]
	Art.text_c(self, 240, 16, modes[mode], Color("#ffd23f"), 2)
	if mode == 3:
		_draw_cup_setup()
		return

	var ta: Dictionary = Data.TEAMS[team_a]
	var tb: Dictionary = Data.TEAMS[team_b]
	var alt := team_a == team_b
	var f := "run%d" % (int(t * 8.0) % 4)
	_team_sprite(team_a, 60, 44, "right", f)
	_team_sprite(team_b, 372, 44, "left", f, alt)
	Art.text_c(self, 84, 96, ta["name"], Color.WHITE)
	Art.text_c(self, 396, 96, tb["name"], Color.WHITE)
	Art.text_c(self, 240, 62, "VS", Color("#ffe14d"), 3)

	var active_team: Dictionary = tb if row == 1 else ta
	Art.text_c(self, 240, 110, active_team["blurb"], Color("#7df0ff"))

	var values := [ta["name"], tb["name"], Data.ARENAS[arena]["name"], "%d MIN" % minutes,
		Data.DIFFICULTY[difficulty]["name"], ""]
	for i in SETUP_ROWS.size():
		var sel := row == i
		var col := Color("#ffe14d") if sel else Color("#d8d4e8")
		var y := 130 + i * 18
		if i == SETUP_ROWS.size() - 1:
			if sel and int(t * 5.0) % 2 == 0:
				col = Color.WHITE
			Art.text_c(self, 240, y, SETUP_ROWS[i], col, 2)
		else:
			Art.text(self, Vector2(112, y), SETUP_ROWS[i], col)
			var v: String = values[i]
			Art.text_c(self, 300, y, ("< " + v + " >") if sel or touch_mode else v, col)
	Art.text_c(self, 240, 248, "< BACK" if touch_mode else "ESC TO GO BACK", Color("#a8a4b8"))


func _draw_result() -> void:
	Art.panel(self, Rect2(14, 10, 452, 250), Color("#ffd23f"), 0.93)
	var sc: Array = result["score"]
	var tms: Array = result["teams"]
	var st: Dictionary = result["stats"]
	var winner := 0 if sc[0] > sc[1] else 1
	var wt: Dictionary = tms[winner]
	Art.text_c(self, 240, 18, "%s WIN!" % wt["name"], Color("#ffd23f"), 2)
	Art.text_c(self, 240, 40, "%d - %d" % [sc[0], sc[1]], Color.WHITE, 3)
	_team_sprite(Data.TEAMS.find(tms[0]), 40, 26, "front", "cheer" if winner == 0 else "idle")
	_team_sprite(Data.TEAMS.find(tms[1]), 392, 26, "front", "cheer" if winner == 1 else "idle", tms[0] == tms[1])
	var rows := [
		["SHOTS", "shots"], ["PERFECTS", "perfects"], ["SAVES", "saves"], ["TACKLES", "tackles"],
		["BONKS", "bonks"], ["COMETS", "comets"], ["PASSES", "passes"], ["ITEMS USED", "items"],
	]
	var y := 80
	for r: Array in rows:
		var vals: Array = st[r[1]]
		Art.text_c(self, 150, y, str(vals[0]), Color.WHITE)
		Art.text_c(self, 240, y, r[0], Color("#a8a4b8"))
		Art.text_c(self, 330, y, str(vals[1]), Color.WHITE)
		y += 13
	var pos: Array = st["possession"]
	var total: float = maxf(0.01, pos[0] + pos[1])
	Art.text_c(self, 150, y, "%d%%" % int(pos[0] / total * 100.0), Color.WHITE)
	Art.text_c(self, 240, y, "POSSESSION", Color("#a8a4b8"))
	Art.text_c(self, 330, y, "%d%%" % int(pos[1] / total * 100.0), Color.WHITE)
	if mode == 3 and cup != null:
		var stage: String = result.get("cup_round", "")
		var msg := "%s WON!" % stage if winner == 0 else "KNOCKED OUT IN THE %s" % stage
		Art.text_c(self, 240, 226, msg, Color("#7df0ff") if winner == 0 else Color("#ff8a8a"))
		Art.text_c(self, 240, 240, "TAP TO CONTINUE" if touch_mode else "ENTER: CONTINUE", Color("#ffe14d"))
	elif touch_mode:
		Art.text_c(self, 130, 240, "REMATCH", Color("#ffe14d"), 1)
		Art.text_c(self, 350, 240, "TITLE", Color("#ffe14d"), 1)
	else:
		Art.text_c(self, 240, 240, "ENTER: REMATCH SETUP    ESC: TITLE", Color("#ffe14d"))


func _draw_cup_setup() -> void:
	var ta: Dictionary = Data.TEAMS[team_a]
	var f := "run%d" % (int(t * 8.0) % 4)
	_team_sprite(team_a, 216, 34, "front", f)
	Art.text_c(self, 240, 84, ta["name"], Color.WHITE)
	Art.text_c(self, 240, 96, ta["blurb"], Color("#7df0ff"))
	Art.text_c(self, 240, 110, "WIN THE SEMI AND THE FINAL TO LIFT THE CUP", Color("#a8a4b8"))
	var values := {0: ta["name"], 3: "%d MIN" % minutes, 4: Data.DIFFICULTY[difficulty]["name"], 5: ""}
	var rows := _setup_rows()
	for i in rows.size():
		var key: int = rows[i]
		var sel := row == i
		var col := Color("#ffe14d") if sel else Color("#d8d4e8")
		var y := 130 + i * 18
		if i == rows.size() - 1:
			if sel and int(t * 5.0) % 2 == 0:
				col = Color.WHITE
			Art.text_c(self, 240, y, CUP_LABELS[key], col, 2)
		else:
			Art.text(self, Vector2(112, y), CUP_LABELS[key], col)
			var v: String = values[key]
			Art.text_c(self, 300, y, ("< " + v + " >") if sel or touch_mode else v, col)
	Art.text_c(self, 240, 248, "< BACK" if touch_mode else "ESC TO GO BACK", Color("#a8a4b8"))


func _draw_bracket() -> void:
	Art.panel(self, Rect2(14, 10, 452, 250), Color("#ffd23f"), 0.93)
	if cup.won():
		var cols := [Color("#ffd23f"), Color("#ff5fd2"), Color("#5ff5ff"), Color("#7ccf5a")]
		for i in 40:
			var cx := fposmod(i * 53.0 + sin(t + i) * 8.0, 452.0) + 14.0
			var cy := fposmod(t * (30.0 + i % 7 * 6.0) + i * 37.0, 240.0) + 10.0
			draw_rect(Rect2(cx, cy, 2, 3), cols[i % 4])
	Art.text_c(self, 240, 16, "CLOBBER CUP", Color("#ffd23f"), 2)
	var res := cup.results
	var line := Color("#a8a4b8")

	Art.text(self, Vector2(30, 42), "SEMI 1  " + Data.ARENAS[cup.arenas[0]]["name"], line)
	_cup_box(30, 52, cup.seeds[0], cup.seeds[1], res[0] if res.size() > 0 else {})
	Art.text(self, Vector2(30, 122), "SEMI 2", line)
	_cup_box(30, 132, cup.seeds[2], cup.seeds[3], res[1] if res.size() > 1 else {})
	Art.text(self, Vector2(186, 82), "FINAL  " + Data.ARENAS[cup.arenas[1]]["name"], line)
	var fa := Cup.winner(res[0]) if res.size() > 0 else -1
	var fb := Cup.winner(res[1]) if res.size() > 1 else -1
	_cup_box(186, 92, fa, fb, res[2] if res.size() > 2 else {})

	# Bracket lines
	draw_rect(Rect2(166, 67, 10, 1), line)
	draw_rect(Rect2(166, 147, 10, 1), line)
	draw_rect(Rect2(176, 67, 1, 81), line)
	draw_rect(Rect2(176, 107, 10, 1), line)
	draw_rect(Rect2(322, 107, 14, 1), line)

	var champ := cup.champion()
	Art.text_c(self, 395, 42, "CHAMPION", line)
	if champ >= 0:
		_draw_trophy(395, 56)
		var pose := "cheer" if int(t * 4.0) % 2 == 0 else "idle"
		_team_sprite(champ, 371, 88, "front", pose)
		Art.text_c(self, 395, 140, Data.TEAMS[champ]["name"], Color("#ffd23f"))
	else:
		Art.text_c(self, 395, 92, "?", Color("#d8d4e8"), 4)

	if cup.won():
		var blink := Color("#ffd23f") if int(t * 4.0) % 2 == 0 else Color.WHITE
		Art.text_c(self, 240, 176, "YOU WON THE CLOBBER CUP!", blink, 2)
	elif _cup_over():
		var who: String = Data.TEAMS[champ]["name"] if champ >= 0 else "SOMEONE ELSE"
		Art.text_c(self, 240, 178, "KNOCKED OUT!", Color("#ff8a8a"), 2)
		Art.text_c(self, 240, 198, "%s TAKE THE CUP." % who, Color("#d8d4e8"))
	else:
		var opp: Dictionary = Data.TEAMS[cup.next_opponent()]
		Art.text_c(self, 240, 176, "NEXT: %s" % cup.round_name(), Color("#7df0ff"), 2)
		Art.text_c(self, 240, 198, "VS %s AT %s" % [opp["name"], Data.ARENAS[cup.next_arena()]["name"]], Color.WHITE)

	if _cup_over():
		Art.text_c(self, 240, 240, "TAP TO FINISH" if touch_mode else "ENTER: BACK TO TITLE", Color("#ffe14d"))
	elif touch_mode:
		Art.text_c(self, 130, 240, "PLAY", Color("#ffe14d"), 1)
		Art.text_c(self, 350, 240, "QUIT CUP", Color("#ffe14d"), 1)
	else:
		Art.text_c(self, 240, 240, "ENTER: PLAY    ESC: QUIT CUP", Color("#ffe14d"))


## One bracket slot. Team -1 means not decided yet; r is the match result, if played.
func _cup_box(x: float, y: float, a: int, b: int, r: Dictionary) -> void:
	draw_rect(Rect2(x, y, 136, 30), Color(0.12, 0.1, 0.2, 0.95))
	draw_rect(Rect2(x, y, 136, 30), Color("#3a3352"), false)
	var played := not r.is_empty()
	var win := Cup.winner(r) if played else -1
	for i in 2:
		var team := a if i == 0 else b
		var ty := y + 5 + i * 12
		var label: String = "?" if team < 0 else Data.TEAMS[team]["name"]
		var col := Color("#d8d4e8")
		if played:
			col = Color.WHITE if team == win else Color("#6e6a80")
		if team == cup.you:
			label = "> " + label
			if not played or team == win:
				col = Color("#7df0ff")
		Art.text(self, Vector2(x + 6, ty), label, col)
		if played:
			var goals: int = r["sa"] if i == 0 else r["sb"]
			Art.text(self, Vector2(x + 124, ty), str(goals), col)
	if played and r["ot"]:
		Art.text(self, Vector2(x + 104, y + 11), "OT", Color("#ffd23f"))


func _draw_trophy(cx: float, y: float) -> void:
	var gold := Color("#ffd23f")
	var dark := Color("#c98a1a")
	draw_rect(Rect2(cx - 13, y, 26, 4), dark)
	draw_rect(Rect2(cx - 12, y + 1, 24, 12), gold)
	draw_rect(Rect2(cx - 10, y + 13, 20, 3), gold)
	draw_rect(Rect2(cx - 7, y + 16, 14, 2), dark)
	draw_rect(Rect2(cx - 18, y + 2, 4, 9), gold, false)
	draw_rect(Rect2(cx + 14, y + 2, 4, 9), gold, false)
	draw_rect(Rect2(cx - 2, y + 18, 4, 6), dark)
	draw_rect(Rect2(cx - 9, y + 24, 18, 4), gold)
	draw_rect(Rect2(cx - 8, y + 3, 3, 8), Color(1, 1, 1, 0.6))
