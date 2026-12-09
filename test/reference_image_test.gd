extends GdUnitTestSuite
## A reference image shows over the art at its own opacity. When selected, it takes the drags on
## the canvas to move it, and a tool shortcut or Escape lets go of it, so that the same drags draw
## again.

const Fixture := preload("res://test/helpers/project_fixture.gd")
const Mouse := preload("res://test/helpers/mouse.gd")

var project: Project
var reference: ReferenceImage


func before_test() -> void:
	await Fixture.prepare_window()
	project = Fixture.open(Vector2i(64, 64))
	Global.camera.fit_to_frame(project.size)
	Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT)
	Tools.assign_color(Color.BLACK, MOUSE_BUTTON_LEFT)
	var red := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	red.fill(Color.RED)
	OpenSave.import_reference_image_from_image(red)
	await Fixture.frames()
	reference = project.reference_images[-1]
	reference.position = Vector2(16, 16)
	await Fixture.frames()


func after_test() -> void:
	project.set_reference_image_index(-1)
	Fixture.close(project)


func test_shows_over_the_art_at_its_opacity() -> void:
	Fixture.fill_cel(project, 0, 0, Fixture.rect_image(project, Rect2i(0, 0, 64, 32), Color.GREEN))
	await Fixture.redraw_canvas()
	# The pointer is moved off the canvas, where the brush indicator would cover the pixels.
	await Mouse.move_in_window(Vector2.ONE)
	var points: Array[Vector2] = [
		Vector2(60.5, 4.5), Vector2(20.5, 20.5), Vector2(20.5, 40.5), Vector2(60.5, 60.5)
	]
	var colors: Array = await Fixture.screen_colors(points)
	var nothing: Color = colors[3]
	var red := Color(Color.RED, reference.modulate.a)

	assert_bool(reference.modulate.a < 1.0).is_true()
	_assert_color(colors[0], Color.GREEN, "art only")
	_assert_color(colors[1], Color.GREEN.blend(red), "art and reference")
	_assert_color(colors[2], nothing.blend(red), "reference only")


func test_a_selected_reference_image_moves_with_a_drag() -> void:
	_select_reference()
	await Fixture.frames()
	# The drag is 10.5 pixels long, so that the floored position is not on a pixel boundary,
	# where the float error of the canvas zoom could change it.
	await Mouse.drag(Vector2(20.25, 20.5), Vector2(30.75, 20.5))

	assert_vector(reference.position).is_equal(Vector2(26, 16))
	assert_int(_drawn_pixels()).is_equal(0)
	assert_int(project.reference_index).is_equal(_reference_index())


func test_a_tool_shortcut_lets_go_of_the_reference_image() -> void:
	_select_reference()
	await Fixture.frames()
	await Mouse.press_action_key(&"left_pencil_tool")
	assert_int(project.reference_index).is_equal(-1)

	await Mouse.drag(Vector2(20.5, 24.5), Vector2(30.5, 24.5))

	assert_int(_drawn_pixels()).is_equal(11)
	assert_vector(reference.position).is_equal(Vector2(16, 16))


func test_escape_lets_go_of_the_reference_image() -> void:
	_select_reference()
	await Fixture.frames()
	await Mouse.press_key(KEY_ESCAPE)
	assert_int(project.reference_index).is_equal(-1)

	await Mouse.drag(Vector2(20.5, 28.5), Vector2(30.5, 28.5))
	assert_int(_drawn_pixels()).is_equal(11)
	assert_vector(reference.position).is_equal(Vector2(16, 16))

	# Selected again, it still moves.
	_select_reference()
	await Fixture.frames()
	await Mouse.drag(Vector2(30.5, 20.5), Vector2(30.5, 30.5))
	assert_vector(reference.position).is_equal(Vector2(16, 26))
	assert_int(_drawn_pixels()).is_equal(11)


func _select_reference() -> void:
	project.set_reference_image_index(_reference_index())


func _reference_index() -> int:
	return project.reference_images.find(reference)


func _drawn_pixels() -> int:
	var image := project.frames[0].cels[0].get_image()
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				count += 1
	return count


func _assert_color(shown: Color, expected: Color, where: String) -> void:
	var message := "%s: %s, expected %s" % [where, shown, expected]
	assert_bool(_close(shown, expected)).override_failure_message(message).is_true()


## Within one step of 8 bits per channel, as the window image stores the colours.
func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01
