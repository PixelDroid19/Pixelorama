extends GdUnitTestSuite
# gdUnit4 reads the test_parameters argument by name.
# gdlint: disable=unused-argument
## The size fields of the Scale Image dialog take what a user types, with or without the unit,
## when Enter is pressed and when they lose focus.

const Fixture := preload("res://test/helpers/project_fixture.gd")
const Mouse := preload("res://test/helpers/mouse.gd")

var project: Project
var dialog: Window


func before_test() -> void:
	await Fixture.prepare_window()
	project = Fixture.open(Vector2i(64, 64))
	await Fixture.frames()
	Global.top_menu_container.scale_image_dialog.popup()
	await Fixture.frames(6)
	dialog = Global.top_menu_container.scale_image_dialog.node


func after_test() -> void:
	dialog.hide()
	Global.dialog_open(false)
	Fixture.close(project)


func test_typed_size(
	field: String,
	typed: String,
	expected: float,
	test_parameters := [
		["WidthValuePerc", "50 %", 50.0],
		["WidthValuePerc", "50%", 50.0],
		# 15 % of 64 pixels is rounded to 10 pixels, which are 15.63 %.
		["WidthValuePerc", "10 + 5 %", 15.63],
		["WidthValuePerc", "50", 50.0],
		["HeightValuePerc", "50 %", 50.0],
		["HeightValuePerc", "10 + 5 %", 15.63],
		["WidthValue", "50", 50.0],
		["WidthValue", "80 px", 80.0],
		# A percentage is not a size in pixels, so the pixel field keeps its value.
		["WidthValue", "50 %", 64.0],
	]
) -> void:
	var spin_box: SpinBox = dialog.find_child(field, true, false)
	for submit_with in ["enter", "focus"]:
		spin_box.value = 100 if field.ends_with("Perc") else 64
		await Fixture.frames()
		var line_edit := spin_box.get_line_edit()
		dialog.grab_focus()
		line_edit.grab_focus()
		line_edit.edit()
		# The field shows its value for editing on the next frame; the user types after that.
		await Fixture.frames()
		line_edit.text = typed
		if submit_with == "enter":
			await Mouse.press_key(KEY_ENTER)
		else:
			line_edit.release_focus()
		await Fixture.frames(4)
		var message := "%s after %s: %s" % [typed, submit_with, spin_box.value]
		assert_float(spin_box.value).override_failure_message(message).is_equal_approx(
			expected, 0.01
		)
