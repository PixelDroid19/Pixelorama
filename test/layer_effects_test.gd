extends GdUnitTestSuite
## Layer effects: the brush indicator follows the pixels an effect moves, and an effect parameter
## can be keyed, randomized from the keyframe timeline and undone, as a user does it.

const Fixture := preload("res://test/helpers/project_fixture.gd")
const Mouse := preload("res://test/helpers/mouse.gd")
const OffsetShader := preload("res://src/Shaders/Effects/OffsetPixels.gdshaderinc")
const InvertShader := preload("res://src/Shaders/Effects/Invert.gdshaderinc")

var project: Project


func before_test() -> void:
	await Fixture.prepare_window()
	project = Fixture.open(Vector2i(64, 64))
	Global.camera.fit_to_frame(project.size)
	Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT)


func after_test() -> void:
	var timeline := Global.animation_timeline
	if timeline.keyframe_timeline.randomize_dialog.visible:
		timeline.keyframe_timeline.randomize_dialog.hide()
	if timeline.keyframe_timeline.visible:
		timeline.keyframe_timeline_button.pressed.emit()
	Fixture.close(project)


func test_indicator_follows_the_pixel_moved_by_an_offset() -> void:
	var layer := project.layers[0]
	var cel := project.frames[0].cels[0]
	var pixel := Vector2i(10, 10)
	assert_object(layer.get_effect_displaced_rect(cel, pixel)).is_equal(Rect2i())

	var offset := LayerEffect.new("Offset & Scale", OffsetShader, "Transform")
	layer.add_effect(offset)
	offset.params["offset"] = Vector2i(5, 3)
	await Fixture.frames()
	assert_object(layer.get_effect_displaced_rect(cel, pixel)).is_equal(Rect2i(15, 13, 1, 1))
	offset.params["offset"] = Vector2i(-2, 7)
	assert_object(layer.get_effect_displaced_rect(cel, pixel)).is_equal(Rect2i(8, 17, 1, 1))
	offset.enabled = false
	assert_object(layer.get_effect_displaced_rect(cel, pixel)).is_equal(Rect2i())
	offset.enabled = true

	# A color effect changes the pixel, so it can't be followed.
	var invert := LayerEffect.new("Invert", InvertShader, "Color")
	layer.add_effect(invert)
	assert_object(layer.get_effect_displaced_rect(cel, pixel)).is_equal(Rect2i())


func test_randomize_a_keyframe_value_and_undo_it() -> void:
	var layer := project.layers[0]
	Fixture.fill_cel(project, 0, 0, Fixture.rect_image(project, Rect2i(20, 20, 8, 8), Color.RED))
	var effects_panel: Node = Global.control.find_child("Layer FX", true, false)
	Global.control.main_ui.set_control_hidden(effects_panel, false)
	await Fixture.frames()
	Global.control.main_ui.set_control_as_current_tab(effects_panel)
	await Fixture.frames()

	# Add the effect from its menu entry.
	var transform_menu: PopupMenu = effects_panel.category_submenus["Transform"]
	for i in transform_menu.item_count:
		if transform_menu.get_item_text(i) == "Offset & Scale":
			transform_menu.index_pressed.emit(i)
	await Fixture.frames()
	assert_int(layer.effects.size()).is_equal(1)
	var effect := layer.effects[0]
	assert_str(effect.name).is_equal("Offset & Scale")

	# Unfold it and key its offset with the keyframe button next to the parameter.
	var foldable: Control = effects_panel.effect_container.get_child(0)
	await Mouse.click_in_window(_to_window(foldable.get_global_rect().position + Vector2(40, 12)))
	assert_bool(foldable.folded).is_false()
	var parameter_row := _parameter_row(foldable, "offset")
	assert_object(parameter_row).is_not_null()
	var key_button: Control = parameter_row.get_child(2)
	_scroll_to(key_button)
	await Fixture.frames()
	await Mouse.click_control(key_button)
	assert_bool(effect.animated_params.has("offset")).is_true()
	var value_before: Variant = effect.animated_params["offset"][0]["value"]

	# Show the keyframe timeline and open the keyframe's menu with a right click.
	var keyframe_timeline: KeyframeTimeline = Global.animation_timeline.keyframe_timeline
	await Mouse.click_control(Global.animation_timeline.keyframe_timeline_button)
	await Fixture.frames()
	assert_bool(keyframe_timeline.is_visible_in_tree()).is_true()
	var keyframe := _keyframe_button("offset")
	assert_object(keyframe).is_not_null()
	_scroll_to(keyframe)
	await Fixture.frames()
	var canvas_before: Array = await _canvas_colors()
	await Mouse.click_control(keyframe, MOUSE_BUTTON_RIGHT)
	var menu: PopupMenu
	for child in keyframe.get_children():
		if child is PopupMenu:
			menu = child
	assert_object(menu).is_not_null()
	assert_bool(menu.visible).is_true()
	var items := []
	for i in menu.item_count:
		items.append(menu.get_item_text(i))
	assert_array(items).contains(["Randomize value"])

	# Choose "Randomize value" with the keyboard.
	menu.set_focused_item(items.find("Randomize value"))
	await Mouse.press_key(KEY_ENTER)
	var dialog: ConfirmationDialog = keyframe_timeline.randomize_dialog
	assert_bool(dialog.visible).is_true()
	# Tool shortcuts typed while the dialog is open don't change the tool.
	await Mouse.press_action_key(&"left_eraser_tool")
	await Mouse.press_action_key(&"left_bucket_tool")
	assert_str(Tools._slots[MOUSE_BUTTON_LEFT].tool_node.name).is_equal("Pencil")

	keyframe_timeline.randomize_spread_slider.value = 4.0
	seed(7)
	await Mouse.click_control(dialog.get_ok_button())
	await Fixture.frames()
	var value_after: Variant = effect.animated_params["offset"][0]["value"]
	assert_that(value_after).is_not_equal(value_before)
	assert_that(_parameter_value(parameter_row)).is_equal(value_after)
	assert_that(effect.params["offset"]).is_equal(value_after)
	assert_array(await _canvas_colors()).is_not_equal(canvas_before)

	project.undo_redo.undo()
	await Fixture.frames()
	assert_that(effect.animated_params["offset"][0]["value"]).is_equal(value_before)
	assert_that(_parameter_value(parameter_row)).is_equal(value_before)
	assert_that(effect.params["offset"]).is_equal(value_before)
	assert_array(await _canvas_colors()).is_equal(canvas_before)


## The colours of the canvas around the red square, with the pointer away from the canvas so
## that the brush indicator is not drawn.
func _canvas_colors() -> Array:
	await Mouse.move_in_window(
		Mouse.control_center(Global.animation_timeline.keyframe_timeline_button)
	)
	await Fixture.redraw_canvas()
	var points := []
	for y in range(14, 36, 2):
		for x in range(14, 36, 2):
			points.append(Vector2(x + 0.5, y + 0.5))
	return await Fixture.screen_colors(points)


func _parameter_row(foldable: Control, parameter: String) -> HBoxContainer:
	for row in foldable.get_child(0).get_children():
		if row is HBoxContainer and row.get_child_count() > 2:
			if _parameter_node(row).name == parameter:
				return row
	return null


func _parameter_node(row: HBoxContainer) -> Node:
	var node := row.get_child(1)
	if node is Container and not node is BasisSliders:
		node = node.get_child(0)
	return node


func _parameter_value(row: HBoxContainer) -> Variant:
	return _parameter_node(row).value


func _keyframe_button(parameter: String) -> Control:
	for button in get_tree().get_nodes_in_group(&"KeyframeButtons"):
		if button.param_name == parameter and button.is_visible_in_tree():
			return button
	return null


func _scroll_to(control: Control) -> void:
	var parent := control.get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	if parent:
		parent.ensure_control_visible(control)


func _to_window(position: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * position
