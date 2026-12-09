extends GdUnitTestSuite
## The top bar leaves the labels clear of the quick access buttons, and does not lay itself out
## again and again while the editor is idle.

const Fixture := preload("res://test/helpers/project_fixture.gd")

var labels: Control
var quick_access: Control
var quick_access_was_visible: bool


func before_test() -> void:
	await Fixture.prepare_window()
	labels = Global.top_menu_container.find_child("TopLabels", true, false)
	quick_access = Global.top_menu_container.find_child("QuickAccessButtons", true, false)
	quick_access_was_visible = quick_access.visible
	quick_access.visible = true
	await get_tree().create_timer(0.5).timeout


func after_test() -> void:
	quick_access.visible = quick_access_was_visible


func test_quick_access_buttons_leave_the_labels_clear() -> void:
	assert_bool(quick_access.get_global_rect().intersects(labels.get_global_rect())).is_false()


func test_stays_still_while_idle() -> void:
	var layouts := [0]
	var count_layout := func() -> void: layouts[0] += 1
	labels.get_parent().sort_children.connect(count_layout)
	await get_tree().create_timer(1.0).timeout
	labels.get_parent().sort_children.disconnect(count_layout)
	assert_int(layouts[0]).is_equal(0)
