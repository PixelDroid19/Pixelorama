extends GdUnitTestSuite
## Frames dragged in the timeline with the mouse: onto another frame of the same project, with Ctrl
## to swap them, and over another project's tab onto its frames, which copies them there.

const Fixture := preload("res://test/helpers/project_fixture.gd")
const Mouse := preload("res://test/helpers/mouse.gd")
const COLORS: Array[Color] = [Color.RED, Color.GREEN, Color.BLUE]

var source: Project
var target: Project
var last_position := Vector2.ZERO


func before_test() -> void:
	await Fixture.prepare_window()
	source = Fixture.open(Vector2i(64, 64))
	Global.animation_timeline.add_frame()
	Global.animation_timeline.add_frame()
	await Fixture.frames()
	for frame in COLORS.size():
		_fill_frame(source, frame, COLORS[frame])
	await Fixture.frames()


func after_test() -> void:
	Fixture.close(target)
	Fixture.close(source)


func test_drag_a_frame_after_another() -> void:
	await _drag(_frame_point(0, 0.5), _frame_point(2, 0.8))
	assert_array(_frame_colors(source)).is_equal([Color.GREEN, Color.BLUE, Color.RED])


func test_ctrl_drag_swaps_two_frames() -> void:
	var ctrl := InputEventKey.new()
	ctrl.keycode = KEY_CTRL
	ctrl.physical_keycode = KEY_CTRL
	ctrl.pressed = true
	Input.parse_input_event(ctrl)
	await Fixture.frames()
	await _drag(_frame_point(0, 0.5), _frame_point(2, 0.5))
	var release: InputEventKey = ctrl.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	await Fixture.frames()
	assert_array(_frame_colors(source)).is_equal([Color.BLUE, Color.GREEN, Color.RED])


func test_drop_a_frame_into_another_project() -> void:
	target = await _open_target(Vector2i(64, 64))
	await _drag_to_target(1)
	assert_array(_frame_colors(target)).is_equal([Color.YELLOW, Color.GREEN])
	assert_array(_frame_colors(source)).is_equal(COLORS)
	target.undo_redo.undo()
	await Fixture.frames()
	assert_int(target.frames.size()).is_equal(1)


func test_drop_a_frame_into_a_project_of_another_size_and_layers() -> void:
	target = await _open_target(Vector2i(32, 48), 2)
	await _drag_to_target(0)
	assert_array(_frame_colors(target)).is_equal([Color.YELLOW, Color.RED])
	assert_int(target.frames[1].cels.size()).is_equal(target.layers.size())


## Opens a yellow project with [param layers] layers and goes back to the source project.
func _open_target(size: Vector2i, layers := 1) -> Project:
	var project := Fixture.open(size)
	_fill_frame(project, 0, Color.YELLOW)
	await Fixture.frames()
	for layer in range(1, layers):
		await Fixture.add_layer(project, PixelLayer.new(project), layer)
	Global.tabs.current_tab = Global.projects.find(source)
	await Fixture.frames(6)
	return project


## Drags a frame of the source project over the target's tab, which shows the target, and drops it
## after the target's first frame.
func _drag_to_target(frame: int) -> void:
	var start := _frame_point(frame, 0.5)
	var tab_bar := Global.tabs
	var tab_rect := tab_bar.get_tab_rect(Global.projects.find(target))
	var tab := _window_point(tab_bar.get_global_rect().position + tab_rect.get_center())
	await _move(start)
	await Mouse.press_in_window(start, true)
	for step in range(1, 7):
		await _move(start.lerp(tab, step / 6.0), true)
	for step in 6:
		await _move(tab + Vector2(step % 2, 0), true)
	assert_object(Global.current_project).is_same(target)
	await Fixture.frames(6)
	var drop := _frame_point(0, 0.8)
	for step in range(1, 7):
		await _move(tab.lerp(drop, step / 6.0), true)
	await Mouse.press_in_window(drop, false)
	await Fixture.frames(8)


func _drag(from: Vector2, to: Vector2) -> void:
	await _move(from)
	await Mouse.press_in_window(from, true)
	for step in range(1, 7):
		await _move(from.lerp(to, step / 6.0), true)
	await Fixture.frames(4)
	await Mouse.press_in_window(to, false)
	await Fixture.frames(6)


## Moves the pointer as [method Mouse.move_in_window] does, with the distance it moved: a drag
## starts once the motion of the events that carry the pressed button adds up to its threshold,
## and the motion Xvfb sends for the warp carries no button.
func _move(position: Vector2, pressed := false) -> void:
	Input.warp_mouse(position)
	await Fixture.frames(1)
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	event.relative = position - last_position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	last_position = position
	Input.parse_input_event(event)
	await Fixture.frames(2)


## A point of a frame button of the current project, [param across] its width from the left.
func _frame_point(frame: int, across: float) -> Vector2:
	var button: Control = Global.animation_timeline.frame_hbox.get_child(frame)
	var rect := button.get_global_rect()
	return _window_point(rect.position + Vector2(rect.size.x * across, rect.size.y * 0.5))


func _window_point(point: Vector2) -> Vector2:
	return (Engine.get_main_loop() as SceneTree).root.get_final_transform() * point


func _fill_frame(project: Project, frame: int, color: Color) -> void:
	var image := Image.create(project.size.x, project.size.y, false, Image.FORMAT_RGBA8)
	image.fill(color)
	Fixture.fill_cel(project, frame, 0, image)


## The colour of the first layer in each frame.
func _frame_colors(project: Project) -> Array:
	var colors := []
	for frame in project.frames:
		var cel := frame.cels[0]
		var image := project.crop_image_to_project_size(cel.get_image(), cel.offset)
		colors.append(image.get_pixel(5, 5))
	return colors
