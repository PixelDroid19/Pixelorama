extends GdUnitTestSuite
## A selected reference image takes the drags on the canvas to move it, and a tool shortcut or
## Escape lets go of it, so that the same drags draw again.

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


func test_a_selected_reference_image_moves_with_a_drag() -> void:
	_select_reference()
	await Fixture.frames()
	await Mouse.drag(Vector2(20.5, 20.5), Vector2(30.5, 20.5))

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
