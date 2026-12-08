class_name Controls
## Registers every input action in code so the project has no asset dependencies.

static var _done := false


static func setup() -> void:
	if _done:
		return
	_done = true
	# Player 1: WASD + J K L U Space, gamepad 0
	_player("p1_", 0,
		[KEY_W], [KEY_S], [KEY_A], [KEY_D],
		[KEY_J], [KEY_K], [KEY_L], [KEY_U], [KEY_SPACE])
	# Player 2 (and the alternate solo layout): arrows + Z X C V B or numpad, gamepad 1
	_player("p2_", 1,
		[KEY_UP], [KEY_DOWN], [KEY_LEFT], [KEY_RIGHT],
		[KEY_Z, KEY_KP_1], [KEY_X, KEY_KP_2], [KEY_C, KEY_KP_3], [KEY_V, KEY_KP_0], [KEY_B, KEY_KP_ENTER])

	_action("m_up", [KEY_W, KEY_UP])
	_action("m_down", [KEY_S, KEY_DOWN])
	_action("m_left", [KEY_A, KEY_LEFT])
	_action("m_right", [KEY_D, KEY_RIGHT])
	_action("m_ok", [KEY_ENTER, KEY_SPACE, KEY_J, KEY_Z])
	_action("m_back", [KEY_ESCAPE, KEY_BACKSPACE])
	_action("m_pause", [KEY_ESCAPE, KEY_P])
	_pad_btn("m_up", -1, JOY_BUTTON_DPAD_UP)
	_pad_btn("m_down", -1, JOY_BUTTON_DPAD_DOWN)
	_pad_btn("m_left", -1, JOY_BUTTON_DPAD_LEFT)
	_pad_btn("m_right", -1, JOY_BUTTON_DPAD_RIGHT)
	_pad_btn("m_ok", -1, JOY_BUTTON_A)
	_pad_btn("m_back", -1, JOY_BUTTON_B)
	_pad_btn("m_pause", -1, JOY_BUTTON_START)


static func _player(pfx: String, device: int, up: Array, down: Array, left: Array, right: Array,
		pass_k: Array, shoot: Array, lob: Array, item: Array, dash: Array) -> void:
	_action(pfx + "up", up)
	_action(pfx + "down", down)
	_action(pfx + "left", left)
	_action(pfx + "right", right)
	_action(pfx + "pass", pass_k)
	_action(pfx + "shoot", shoot)
	_action(pfx + "lob", lob)
	_action(pfx + "item", item)
	_action(pfx + "dash", dash)
	_pad_axis(pfx + "up", device, JOY_AXIS_LEFT_Y, -1.0)
	_pad_axis(pfx + "down", device, JOY_AXIS_LEFT_Y, 1.0)
	_pad_axis(pfx + "left", device, JOY_AXIS_LEFT_X, -1.0)
	_pad_axis(pfx + "right", device, JOY_AXIS_LEFT_X, 1.0)
	_pad_btn(pfx + "up", device, JOY_BUTTON_DPAD_UP)
	_pad_btn(pfx + "down", device, JOY_BUTTON_DPAD_DOWN)
	_pad_btn(pfx + "left", device, JOY_BUTTON_DPAD_LEFT)
	_pad_btn(pfx + "right", device, JOY_BUTTON_DPAD_RIGHT)
	_pad_btn(pfx + "pass", device, JOY_BUTTON_A)
	_pad_btn(pfx + "shoot", device, JOY_BUTTON_X)
	_pad_btn(pfx + "lob", device, JOY_BUTTON_B)
	_pad_btn(pfx + "item", device, JOY_BUTTON_Y)
	_pad_btn(pfx + "dash", device, JOY_BUTTON_RIGHT_SHOULDER)


static func _action(name: String, keys: Array) -> void:
	if not InputMap.has_action(name):
		InputMap.add_action(name, 0.35)
	for k: int in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(name, ev)


static func _pad_btn(name: String, device: int, button: int) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = button as JoyButton
	InputMap.action_add_event(name, ev)


static func _pad_axis(name: String, device: int, axis: int, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = device
	ev.axis = axis as JoyAxis
	ev.axis_value = value
	InputMap.action_add_event(name, ev)
