extends RefCounted
## Sends input to the window as a user's mouse and keyboard do, at pixel positions of the canvas or
## of the window.

const Fixture := preload("res://test/helpers/project_fixture.gd")


static func move(point: Vector2, pressure := 1.0, pressed := false) -> void:
	await move_in_window(Fixture.canvas_to_window(point), pressed, pressure)


static func press(point: Vector2, down: bool) -> void:
	await press_in_window(Fixture.canvas_to_window(point), down)


## Drags with the left button from [param from] to [param to] in five steps.
static func drag(from: Vector2, to: Vector2) -> void:
	await move(from)
	await press(from, true)
	for i in range(1, 6):
		await move(from.lerp(to, i / 5.0), 1.0, true)
	await press(to, false)
	await Fixture.frames()


static func move_in_window(position: Vector2, pressed := false, pressure := 1.0) -> void:
	Input.warp_mouse(position)
	await Fixture.frames(1)
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	event.pressure = pressure
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(event)
	await Fixture.frames(2)


static func press_in_window(position: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	Input.warp_mouse(position)
	await Fixture.frames(1)
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = button
	event.pressed = down
	event.button_mask = (1 << (button - 1)) if down else 0
	Input.parse_input_event(event)
	await Fixture.frames(2)


static func click_in_window(position: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	await press_in_window(position, true, button)
	await Fixture.frames(1)
	await press_in_window(position, false, button)
	await Fixture.frames(1)


static func click_control(control: Control, button := MOUSE_BUTTON_LEFT) -> void:
	await click_in_window(control_center(control), button)


## The centre of [param control] in the window, also when it is in an embedded window.
static func control_center(control: Control) -> Vector2:
	var center := control.get_global_rect().get_center()
	var root := (Engine.get_main_loop() as SceneTree).root
	if control.get_window() != root:
		center += Vector2(control.get_window().position)
	return root.get_final_transform() * center


## Presses and releases the first key assigned to [param action].
static func press_action_key(action: StringName) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			for down in [true, false]:
				var key: InputEventKey = event.duplicate()
				key.pressed = down
				Input.parse_input_event(key)
				await Fixture.frames(2)
			return


static func press_key(keycode: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.physical_keycode = keycode
		key.pressed = down
		Input.parse_input_event(key)
		await Fixture.frames(2)
