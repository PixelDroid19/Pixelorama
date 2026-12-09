extends GdUnitTestSuite
## Drawing and navigating the canvas with the pointer, as a user does.

const Fixture := preload("res://test/helpers/project_fixture.gd")
const Mouse := preload("res://test/helpers/mouse.gd")

var project: Project
var vertical_zoom: ValueSlider


func before_test() -> void:
	await Fixture.prepare_window()
	project = Fixture.open(Vector2i(64, 64))
	vertical_zoom = Global.top_menu_container.get_node("%VerticalZoomSlider")
	Global.camera.camera_angle = 0.0
	Global.camera.fit_to_frame(project.size)
	Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT)
	Tools.assign_color(Color.BLACK, MOUSE_BUTTON_LEFT)
	await Fixture.frames()


func after_test() -> void:
	Input.action_release("draw_create_line")
	Tools.dynamics_size = Tools.Dynamics.NONE
	vertical_zoom.value = 100.0
	Global.camera.camera_angle = 0.0
	Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT)
	Fixture.close(project)


func test_the_pointer_draws_the_pixel_under_it() -> void:
	await Mouse.move(Vector2(10.5, 20.5))
	assert_vector(Global.canvas.current_pixel.floor()).is_equal(Vector2(10, 20))
	await Mouse.press(Vector2(10.5, 20.5), true)
	await Mouse.press(Vector2(10.5, 20.5), false)
	assert_array(_drawn_pixels()).is_equal([Vector2i(10, 20)])


func test_vertical_zoom_keeps_the_pointer_on_its_pixel() -> void:
	var scale_before := Global.canvas.get_viewport().canvas_transform.get_scale()
	vertical_zoom.value = 200.0
	await Fixture.frames(10)
	var scale_after := Global.canvas.get_viewport().canvas_transform.get_scale()
	assert_vector(scale_after).is_equal_approx(
		Vector2(scale_before.x, scale_before.y * 2.0), Vector2(0.001, 0.001)
	)

	await Mouse.move(Vector2(40.5, 36.5))
	assert_vector(Global.canvas.current_pixel.floor()).is_equal(Vector2(40, 36))
	await Mouse.press(Vector2(40.5, 36.5), true)
	await Mouse.press(Vector2(40.5, 36.5), false)
	assert_array(_drawn_pixels()).is_equal([Vector2i(40, 36)])


func test_create_line_held_mid_stroke_locks_it_to_its_direction() -> void:
	await Mouse.move(Vector2(5.5, 30.5))
	await Mouse.press(Vector2(5.5, 30.5), true)
	for x in range(6, 14):
		await Mouse.move(Vector2(x + 0.5, 30.5), 1.0, true)
	Input.action_press("draw_create_line")
	await Fixture.frames(2)
	# The pointer goes down and right, but the stroke goes on along its row.
	for i in range(1, 12):
		await Mouse.move(Vector2(14.5 + i, 30.5 + i), 1.0, true)
	await Mouse.press(Vector2(26.5, 41.5), false)
	Input.action_release("draw_create_line")
	await Fixture.frames()

	var pixels := _drawn_pixels()
	var rows := {}
	for pixel in pixels:
		rows[pixel.y] = true
	assert_array(rows.keys()).is_equal([30])
	assert_int(pixels.front().x).is_equal(5)
	assert_int(pixels.back().x).is_greater(13)
	assert_int(pixels.size()).is_equal(pixels.back().x - 4)


func test_pressure_resizes_the_brush_where_it_stands() -> void:
	Tools.dynamics_size = Tools.Dynamics.PRESSURE
	Tools.brush_size_max_increment = 4
	var point := Vector2(32.5, 10.5)
	await Mouse.move(point, 0.0)
	await Mouse.press(point, true)
	await Mouse.move(point, 0.0, true)
	var light := _drawn_pixels().size()
	for pressure in [0.3, 0.6, 1.0]:
		await Mouse.move(point, pressure, true)
	var full := _drawn_pixels().size()
	await Mouse.press(point, false)

	# Size 1 with no pressure, 1 + 4 at full pressure, with the default square brush.
	assert_int(light).is_equal(1)
	assert_int(full).is_equal(25)


func test_pan_tool_moves_the_canvas_with_the_pointer() -> void:
	Tools.assign_tool("Pan", MOUSE_BUTTON_LEFT)
	await Fixture.frames()
	var centre := Vector2(project.size) / 2.0
	var start := Fixture.canvas_to_window(centre)
	await Mouse.move_in_window(start)
	await Mouse.press_in_window(start, true)
	for i in range(1, 5):
		await Mouse.move_in_window(start + Vector2(20 * i, 0), true)
	await Mouse.press_in_window(start + Vector2(80, 0), false)
	await Fixture.frames()

	assert_vector(Fixture.canvas_to_window(centre)).is_equal_approx(
		start + Vector2(80, 0), Vector2(1.5, 1.5)
	)


func test_pan_tool_turns_the_canvas_with_change_tool_mode() -> void:
	Tools.assign_tool("Pan", MOUSE_BUTTON_LEFT)
	await Fixture.frames()
	var centre := Fixture.canvas_to_window(Vector2(project.size) / 2.0)
	var arm := Vector2(150, 0)
	await Mouse.move_in_window(centre + arm)
	await Mouse.press_in_window(centre + arm, true)
	Input.action_press("change_tool_mode")
	for i in range(1, 7):
		await Mouse.move_in_window(centre + arm.rotated(deg_to_rad(10.0 * i)), true)
	Input.action_release("change_tool_mode")
	await Mouse.press_in_window(centre + arm.rotated(deg_to_rad(60.0)), false)

	# The pointer went 60 degrees clockwise around the canvas, and the canvas turned with it.
	assert_float(rad_to_deg(Global.camera.camera_angle)).is_equal_approx(-60.0, 1.0)


func _drawn_pixels() -> Array:
	var cel := project.frames[0].cels[0]
	var image := project.crop_image_to_project_size(cel.get_image(), cel.offset)
	var pixels := []
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				pixels.append(Vector2i(x, y))
	return pixels
