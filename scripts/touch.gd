class_name TouchPad
extends Node2D
## On-screen joystick and buttons for tablets. It presses the same input actions as
## the keyboard (p1_*), so the match code never needs to know touch exists.

const STICK_R := 30.0
const DEAD := 0.18

var main: Node = null
var _touches: Dictionary = {}    # touch index -> "stick" or a button id
var _stick_on := false
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO


## [id, action, centre, radius, label with the ball, label without it]
func _buttons() -> Array:
	var s := get_viewport_rect().size
	return [
		["shoot", "p1_shoot", Vector2(s.x - 44, s.y - 50), 23.0, "SHOOT", "SLIDE"],
		["pass", "p1_pass", Vector2(s.x - 98, s.y - 30), 18.0, "PASS", "SWAP"],
		["lob", "p1_lob", Vector2(s.x - 32, s.y - 108), 19.0, "THRU", "TACKLE"],
		["dash", "p1_dash", Vector2(s.x - 92, s.y - 90), 20.0, "SPRINT", "SPRINT"],
		["item", "p1_item", Vector2(s.x - 146, s.y - 24), 14.0, "ITEM", "ITEM"],
	]


func _pause_center() -> Vector2:
	return Vector2(get_viewport_rect().size.x - 14.0, 27.0)


func _game() -> Game:
	if main == null or main.game == null or main.screen != main.Screen.MATCH:
		return null
	return main.game


func _has_human(g: Game) -> bool:
	return "p1_" in (g.humans[0] as Array)


func portrait() -> bool:
	var s := get_viewport_rect().size
	return s.y > s.x


func _input(event: InputEvent) -> void:
	var g := _game()
	if g == null:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			_touch_down(g, e.index, e.position)
		else:
			_touch_up(e.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _touches.get(d.index, "") == "stick":
			_stick_pos = d.position
			_apply_stick()


func _touch_down(g: Game, index: int, at: Vector2) -> void:
	main.touch_mode = true
	g.touch_hints = true
	get_viewport().set_input_as_handled()
	if portrait() or g.over:
		return
	if g.cutscene():
		g.skip_req = true
		return
	if g.paused:
		g.touch_tap(at)
		return
	if at.distance_to(_pause_center()) <= 16.0:
		g.toggle_pause()
		release_all()
		return
	if not _has_human(g):
		return
	for b: Array in _buttons():
		if at.distance_to(b[2]) <= float(b[3]) + 6.0:
			_touches[index] = b[0]
			Input.action_press(b[1])
			return
	if at.x < get_viewport_rect().size.x * 0.55:
		_touches[index] = "stick"
		_stick_on = true
		_stick_origin = at
		_stick_pos = at
		_apply_stick()


func _touch_up(index: int) -> void:
	if not _touches.has(index):
		return
	var id: String = _touches[index]
	_touches.erase(index)
	if id == "stick":
		_stick_on = false
		_apply_stick()
		return
	for b: Array in _buttons():
		if b[0] == id:
			Input.action_release(b[1])


func release_all() -> void:
	for index: int in _touches.keys():
		_touch_up(index)
	_touches.clear()
	_stick_on = false
	_apply_stick()


func _apply_stick() -> void:
	var v := Vector2.ZERO
	if _stick_on:
		var off := _stick_pos - _stick_origin
		# The base follows a thumb that slides past the rim.
		if off.length() > STICK_R:
			_stick_origin = _stick_pos - off.normalized() * STICK_R
			off = _stick_pos - _stick_origin
		v = off / STICK_R
		if v.length() < DEAD:
			v = Vector2.ZERO
	_axis("p1_right", v.x)
	_axis("p1_left", -v.x)
	_axis("p1_down", v.y)
	_axis("p1_up", -v.y)


func _axis(action: String, amount: float) -> void:
	if amount > 0.05:
		Input.action_press(action, clampf(amount, 0.0, 1.0))
	else:
		Input.action_release(action)


func _process(_dt: float) -> void:
	var g := _game()
	if g == null or g.over or g.paused or g.cutscene():
		if not _touches.is_empty() or _stick_on:
			release_all()
	if g != null and portrait() and not g.paused:
		g.toggle_pause()
	queue_redraw()


func _draw() -> void:
	var s := get_viewport_rect().size
	if portrait():
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.05, 0.04, 0.09, 0.96))
		Art.text_c(self, s.x / 2.0, s.y / 2.0 - 14.0, "TURN YOUR", Color("#ffd23f"), 2)
		Art.text_c(self, s.x / 2.0, s.y / 2.0 + 6.0, "IPAD SIDEWAYS", Color("#ffd23f"), 2)
		return
	var g := _game()
	if g == null or g.over or main == null or not main.touch_mode:
		return
	# Pause button
	var pc := _pause_center()
	draw_circle(pc, 10.0, Color(0.05, 0.04, 0.09, 0.7))
	draw_rect(Rect2(pc + Vector2(-4, -4), Vector2(3, 8)), Color.WHITE)
	draw_rect(Rect2(pc + Vector2(1, -4), Vector2(3, 8)), Color.WHITE)
	if g.paused or not _has_human(g) or g.cutscene():
		return
	# Joystick
	if _stick_on:
		draw_circle(_stick_origin, STICK_R + 4.0, Color(1, 1, 1, 0.12))
		draw_arc(_stick_origin, STICK_R + 4.0, 0.0, TAU, 40, Color(1, 1, 1, 0.45), 1.0)
		var knob := _stick_origin + (_stick_pos - _stick_origin).limit_length(STICK_R)
		draw_circle(knob, 13.0, Color(1, 1, 1, 0.55))
	else:
		var home := Vector2(64, s.y - 62)
		draw_arc(home, STICK_R + 4.0, 0.0, TAU, 40, Color(1, 1, 1, 0.25), 1.0)
		Art.text_c(self, home.x, home.y - 4.0, "MOVE", Color(1, 1, 1, 0.45))
	# Buttons
	var p: Player = g.active[0]
	var has_ball: bool = g.ball.holder == p or g.incoming_pass(p)
	var held := {}
	for id: String in _touches.values():
		held[id] = true
	var cols := {"shoot": Color("#ff7a2f"), "pass": Color("#59c96b"), "lob": Color("#4fb3e8"),
		"dash": Color("#c9c9d6"), "item": Color("#ffd23f")}
	for b: Array in _buttons():
		var id: String = b[0]
		var c: Vector2 = b[2]
		var r: float = b[3]
		var col: Color = cols[id]
		var on: bool = held.has(id)
		var dim := false
		if id == "item" and g.item[0] == Data.Item.NONE:
			dim = true
		var fill := col
		fill.a = 0.75 if on else (0.22 if dim else 0.42)
		draw_circle(c, r, fill)
		draw_arc(c, r, 0.0, TAU, 32, Color(col.lightened(0.4), 0.3 if dim else 0.9), 1.0)
		if id == "item" and not dim:
			draw_texture(Art.item_icon(g.item[0]), (c - Vector2(5, 5)).floor())
			continue
		var label: String = b[4] if has_ball else b[5]
		if id == "shoot" and has_ball and g.meter[0] >= 100.0:
			label = "SPECIAL"
		if id == "dash" and p.stamina < 1.0:
			draw_arc(c, r + 3.0, -PI / 2.0, -PI / 2.0 + TAU * p.stamina, 32, Color("#ff8a8a") if p.winded else Color("#9df06a"), 2.0)
		Art.text_c(self, c.x, floorf(c.y - 4.0), label, Color(1, 1, 1, 0.5 if dim else 1.0))
		# Charge ring around SHOOT while it's held.
		if id == "shoot" and p.charging:
			draw_arc(c, r + 3.0, -PI / 2.0, -PI / 2.0 + TAU * p.charge, 32, Color("#7df0ff"), 2.0)
