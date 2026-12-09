extends GdUnitTestSuite
## The Reference Viewer panel shows an image beside the canvas: it is hidden until it is chosen
## from the Panels menu, picks colours with the mouse buttons, zooms and pans without touching the
## canvas, and shows the last image again at the next start.

const Fixture := preload("res://test/helpers/project_fixture.gd")
const Mouse := preload("res://test/helpers/mouse.gd")
const ViewerScene := preload("res://src/UI/ReferenceViewer/ReferenceViewer.tscn")

var project: Project
var viewer: Control
var image_path: String
var saved_path: String
var saved_colors: Array[Color]


func before_test() -> void:
	await Fixture.prepare_window()
	project = Fixture.open(Vector2i(64, 64))
	Global.camera.fit_to_frame(project.size)
	viewer = Global.control.find_child("Reference Viewer", true, false)
	saved_path = Global.config_cache.get_value("reference_viewer", "image_path", "")
	saved_colors = [
		Tools.get_assigned_color(MOUSE_BUTTON_LEFT), Tools.get_assigned_color(MOUSE_BUTTON_RIGHT)
	]
	# Red on the left half, blue on the right half.
	var image := Image.create(40, 20, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0, 0, 20, 20), Color.RED)
	image.fill_rect(Rect2i(20, 0, 20, 20), Color.BLUE)
	image_path = create_temp_dir("reference_viewer").path_join("reference viewer.png")
	image.save_png(image_path)


func after_test() -> void:
	if viewer.open_dialog.visible:
		viewer.open_dialog.hide()
	Global.control.main_ui.set_control_hidden(viewer, true)
	Global.config_cache.set_value("reference_viewer", "image_path", saved_path)
	Tools.assign_color(saved_colors[0], MOUSE_BUTTON_LEFT)
	Tools.assign_color(saved_colors[1], MOUSE_BUTTON_RIGHT)
	Fixture.close(project)


func test_is_hidden_until_chosen_from_the_panels_menu() -> void:
	var main_ui: DockableContainer = Global.control.main_ui
	assert_bool(main_ui.is_control_hidden(viewer)).is_true()
	var panels: PopupMenu = Global.top_menu_container.panels_submenu
	var index := -1
	for item in panels.item_count:
		if panels.get_item_text(item) == "Reference Viewer":
			index = item
	assert_int(index).is_not_equal(-1)
	panels.id_pressed.emit(panels.get_item_id(index))
	await Fixture.frames()
	assert_bool(main_ui.is_control_hidden(viewer)).is_false()
	panels.id_pressed.emit(panels.get_item_id(index))
	await Fixture.frames()
	assert_bool(main_ui.is_control_hidden(viewer)).is_true()


func test_picks_zooms_and_pans_without_touching_the_canvas() -> void:
	await _show_viewer()
	viewer.open_dialog.file_selected.emit(image_path)
	await Fixture.frames(6)
	assert_object(viewer.image).is_not_null()
	_assert_fits_its_view(viewer)
	var remembered: String = Global.config_cache.get_value("reference_viewer", "image_path", "")
	assert_str(remembered).is_equal(image_path)

	var red_point: Vector2 = viewer.image_position + Vector2(5.5, 10.5) * viewer.zoom
	var blue_point: Vector2 = viewer.image_position + Vector2(30.5, 10.5) * viewer.zoom
	await Mouse.click_in_window(_to_window(red_point), MOUSE_BUTTON_LEFT)
	await Mouse.click_in_window(_to_window(blue_point), MOUSE_BUTTON_RIGHT)
	assert_object(Tools.get_assigned_color(MOUSE_BUTTON_LEFT)).is_equal(Color.RED)
	assert_object(Tools.get_assigned_color(MOUSE_BUTTON_RIGHT)).is_equal(Color.BLUE)

	# The wheel zooms in and keeps the pixel under the pointer in place.
	var zoom: float = viewer.zoom
	var pixel: Vector2i = viewer.get_image_pixel(blue_point)
	await Mouse.click_in_window(_to_window(blue_point), MOUSE_BUTTON_WHEEL_UP)
	assert_float(viewer.zoom).is_greater(zoom)
	assert_object(viewer.get_image_pixel(blue_point)).is_equal(pixel)

	# The middle button pans the image with the pointer.
	var position: Vector2 = viewer.image_position
	var start := _to_window(red_point)
	var moved := Vector2(20, 10)
	await Mouse.press_in_window(start, true, MOUSE_BUTTON_MIDDLE)
	for step in range(1, 6):
		await Mouse.move_in_window(start + moved * step / 5.0)
	await Mouse.press_in_window(start + moved, false, MOUSE_BUTTON_MIDDLE)
	var scale := (Engine.get_main_loop() as SceneTree).root.get_final_transform().get_scale()
	var panned: Vector2 = viewer.image_position - position
	assert_vector(panned).is_equal_approx(moved / scale, Vector2(1, 1))

	assert_int(_opaque_pixel_count()).is_equal(0)


func test_its_input_leaves_the_canvas_alone() -> void:
	Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT)
	Tools.assign_color(Color.BLACK, MOUSE_BUTTON_LEFT)
	await _show_viewer()
	viewer.load_image(image_path)
	await Fixture.frames()
	var camera_zoom := Global.camera.zoom
	var camera_offset := Global.camera.offset
	var middle := _to_window(viewer.view.size / 2.0)
	for button in [
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_MIDDLE
	]:
		await Mouse.click_in_window(middle, button)
	assert_vector(Global.camera.zoom).is_equal(camera_zoom)
	assert_vector(Global.camera.offset).is_equal(camera_offset)

	# The Open button shows the file dialog; once it is closed, the canvas takes the pointer again.
	await Mouse.click_control(viewer.find_child("OpenButton", true, false) as Control)
	await Fixture.frames(6)
	assert_bool(viewer.open_dialog.visible).is_true()
	viewer.open_dialog.hide()
	await Fixture.frames(6)
	await Mouse.drag(Vector2(10.5, 10.5), Vector2(30.5, 10.5))
	assert_int(_opaque_pixel_count()).is_equal(21)


func test_shows_the_last_image_at_the_next_start() -> void:
	Global.config_cache.set_value("reference_viewer", "image_path", image_path)
	# A viewer made as at start, in a panel that is still hidden.
	var holder: Control = auto_free(Control.new())
	holder.visible = false
	holder.size = Vector2(400, 300)
	Global.control.add_child(holder)
	var started: Control = ViewerScene.instantiate()
	holder.add_child(started)
	started.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await Fixture.frames(4)
	assert_object(started.image).is_not_null()
	assert_object(started.image.get_size()).is_equal(Vector2i(40, 20))
	holder.visible = true
	await Fixture.frames(8)
	_assert_fits_its_view(started)


func _show_viewer() -> void:
	Global.control.main_ui.set_control_hidden(viewer, false)
	await Fixture.frames()
	Global.control.main_ui.set_control_as_current_tab(viewer)
	await Fixture.frames(6)


## The whole image is shown and touches two sides of the view.
func _assert_fits_its_view(shown_in: Control) -> void:
	var shown: Vector2 = Vector2(shown_in.image.get_size()) * shown_in.zoom
	var view_size: Vector2 = shown_in.view.size
	var message := "image shown at %s in a view of %s" % [shown, view_size]
	var inside := shown.x <= view_size.x + 0.5 and shown.y <= view_size.y + 0.5
	var touching := shown.x >= view_size.x - 1.0 or shown.y >= view_size.y - 1.0
	assert_bool(inside and touching).override_failure_message(message).is_true()


func _to_window(view_point: Vector2) -> Vector2:
	var root := (Engine.get_main_loop() as SceneTree).root
	return root.get_final_transform() * (viewer.view.get_global_rect().position + view_point)


func _opaque_pixel_count() -> int:
	var cel := project.frames[0].cels[0]
	var image := project.crop_image_to_project_size(cel.get_image(), cel.offset)
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				count += 1
	return count
