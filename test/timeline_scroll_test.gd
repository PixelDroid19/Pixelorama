extends GdUnitTestSuite
## Horizontal scrolling of the timeline frames with the two finger pan gesture of a touchpad.

const Fixture := preload("res://test/helpers/project_fixture.gd")
const Mouse := preload("res://test/helpers/mouse.gd")

var project: Project


func before_test() -> void:
	await Fixture.prepare_window()
	project = Fixture.open(Vector2i(16, 16))
	for i in 60:
		Global.animation_timeline.add_frame()
	await Fixture.frames()


func after_test() -> void:
	Fixture.close(project)


# Touchpads of laptops send pan gestures, and those laptops usually have no touchscreen.
func test_pan_gesture_scrolls_the_frames_without_a_touchscreen() -> void:
	var frames: Control = Global.animation_timeline.find_child("FrameScrollContainer")
	var scroll_bar: HScrollBar = frames.h_scroll_bar
	assert_float(scroll_bar.max_value - scroll_bar.page).is_greater(0.0)
	scroll_bar.value = 0.0
	await Fixture.frames()
	var pan := InputEventPanGesture.new()
	pan.position = Mouse.control_center(frames)
	pan.delta = Vector2(1, 0)
	Input.parse_input_event(pan)
	await Fixture.frames()
	assert_float(scroll_bar.value).is_greater(0.0)
