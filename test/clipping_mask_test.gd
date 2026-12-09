extends GdUnitTestSuite
## A clipping mask over a pass-through group clips to the group's content, and keeps clipping when
## it is moved into the group, out of it again and when that move is undone.

const Fixture := preload("res://test/helpers/project_fixture.gd")
const Mouse := preload("res://test/helpers/mouse.gd")
const SIZE := Vector2i(64, 64)
## The group's art covers the top half.
const POINTS: Array[Vector2] = [
	Vector2(60.5, 4.5), Vector2(20.5, 20.5), Vector2(20.5, 40.5), Vector2(60.5, 60.5)
]
const MASKED := [true, true, false, false]
const UNMASKED := [true, true, true, true]

var project: Project


func before_test() -> void:
	await Fixture.prepare_window()
	project = Fixture.open(SIZE)
	Global.camera.fit_to_frame(SIZE)
	await Fixture.frames()


func after_test() -> void:
	Fixture.close(project)


func test_mask_over_a_pass_through_group_follows_layer_moves() -> void:
	var timeline := Global.animation_timeline
	timeline.on_add_layer_list_id_pressed(Global.LayerTypes.GROUP)
	await Fixture.frames()
	timeline.on_add_layer_list_id_pressed(Global.LayerTypes.PIXEL)
	await Fixture.frames()
	var art := project.layers[project.current_layer]
	var group := art.parent
	assert_object(group).is_not_null()
	assert_int(group.blend_mode).is_equal(BaseLayer.BlendModes.PASS_THROUGH)
	Fixture.fill_cel(
		project,
		0,
		art.index,
		Fixture.rect_image(project, Rect2i(0, 0, SIZE.x, SIZE.y / 2), Color.GREEN)
	)
	var mask := await Fixture.add_layer(project, PixelLayer.new(project, "mask"), group.index + 1)
	Fixture.fill_cel(
		project, 0, mask.index, Fixture.rect_image(project, Rect2i(Vector2i.ZERO, SIZE), Color.BLUE)
	)
	await Fixture.redraw_canvas()
	assert_array(await _blue_points()).is_equal([UNMASKED, UNMASKED])

	# Turn the clipping mask on from the layer button menu.
	var button: Node
	for layer_button in timeline.layer_vbox.get_children():
		if layer_button.layer_index == mask.index:
			button = layer_button
	button._on_popup_menu_id_pressed(button.MenuOptions.CLIPPING_MASK)
	assert_array(await _blue_points()).is_equal([MASKED, MASKED])

	project.change_cel(-1, mask.index)
	timeline.change_layer_order(false)
	await Fixture.frames()
	assert_object(mask.parent).is_same(group)
	assert_array(await _blue_points()).is_equal([MASKED, MASKED])

	timeline.change_layer_order(true)
	await Fixture.frames()
	assert_object(mask.parent).is_null()
	assert_array(await _blue_points()).is_equal([MASKED, MASKED])

	project.undo_redo.undo()
	await Fixture.frames()
	assert_object(mask.parent).is_same(group)
	assert_array(await _blue_points()).is_equal([MASKED, MASKED])


## Whether the canvas and the export show the mask's blue at each point.
func _blue_points() -> Array:
	await Fixture.frames(6)
	var shown: Array = await Fixture.screen_colors(POINTS)
	var exported := Fixture.export_image(project)
	var in_canvas := []
	var in_export := []
	for i in POINTS.size():
		in_canvas.append(shown[i].is_equal_approx(Color.BLUE))
		in_export.append(exported.get_pixelv(POINTS[i]).is_equal_approx(Color.BLUE))
	return [in_canvas, in_export]
