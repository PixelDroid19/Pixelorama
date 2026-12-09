extends GdUnitTestSuite
# gdUnit4 reads the test_parameters argument by name.
# gdlint: disable=unused-argument
## Moving selected content and confirming it in the ways the editor does (the confirm action, a
## layer or frame switch, a tool switch, adding a frame) keeps the canvas and the cel textures in
## agreement with the cel images, also after undoing and redoing it.

const Fixture := preload("res://test/helpers/project_fixture.gd")
const Mouse := preload("res://test/helpers/mouse.gd")
const SIZE := Vector2i(256, 256)
## Columns where the red square of the moved cel can be: where it starts, and moved by MOVE.
const START_X := 10
const MOVED_X := 138
const MOVE := Vector2(128, 0)

var project: Project


func before_test() -> void:
	project = Fixture.open(SIZE)
	await Fixture.frames()


func after_test() -> void:
	Fixture.close(project)


func test_move_selected_content(
	layer_case: String,
	confirm_with: String,
	test_parameters := [
		["pixel", "confirm"],
		["outline", "confirm"],
		["group", "confirm"],
		["groupnormal", "confirm"],
		["child", "confirm"],
		["clip", "confirm"],
		["ptclip", "confirm"],
		["tilemap", "confirm"],
		["linked", "confirm"],
		["clip", "layer"],
		["child", "layer"],
		["tilemap", "layer"],
		["pixel", "frame"],
		["clip", "frame"],
		["pixel", "addframe"],
		["clip", "addframe"],
	]
) -> void:
	var moved_cel := await _start_moving(layer_case, true)
	_confirm(confirm_with)
	await Fixture.frames(5)
	_assert_state("after confirming with " + confirm_with)
	# Only the selection outline moves in the outline case.
	var moved_x := START_X if layer_case == "outline" else MOVED_X
	assert_array(_red_columns(moved_cel)).is_equal([moved_x])

	if layer_case == "linked":
		# The linked cel of another frame, with another layer selected.
		project.selected_cels = [[0, 1]]
		project.change_cel(0, 1)
		await Fixture.frames(5)
		_assert_state("showing another frame of the linked cel")

	project.undo_redo.undo()
	await Fixture.frames(5)
	_assert_state("after undo")
	assert_array(_red_columns(moved_cel)).is_equal([START_X])
	project.undo_redo.redo()
	await Fixture.frames(5)
	_assert_state("after redo")
	assert_array(_red_columns(moved_cel)).is_equal([moved_x])

	Global.canvas.selection.select_all()
	await Fixture.frames()
	_assert_state("after selecting all")
	project.undo_redo.undo()
	await Fixture.frames()
	_assert_state("after undoing select all")


## While the content of a selected layer or group moves, the canvas shows it where it goes.
func test_moving_content_shows_it_on_its_way(
	layer_case: String, test_parameters := [["pixel"], ["group"], ["groupnormal"]]
) -> void:
	await Fixture.prepare_window()
	Global.camera.fit_to_frame(project.size)
	await _start_moving(layer_case, true)

	var shown: Color = (await Fixture.screen_colors([Vector2(MOVED_X + 0.5, 10.5)]))[0]
	# The moving content is drawn see-through over the canvas, so it is reddish, not red.
	(
		assert_bool(shown.r - shown.g > 0.3 and shown.r - shown.b > 0.3)
		. override_failure_message(
			"the red content is not shown on its way: %s" % Fixture.color_text(shown)
		)
		. is_true()
	)


## Dragging the selected content of a group with the move tool, or with a selection tool inside
## the selection, moves the content of its child.
func test_drag_selected_content_with_a_group_selected(
	tool_name: String, test_parameters := [["Move"], ["RectSelect"]]
) -> void:
	await Fixture.prepare_window()
	Global.camera.fit_to_frame(project.size)
	var group_index := await _build_layers("group")
	_paint_cels()
	project.change_cel(0, group_index)
	project.selected_cels = [[0, group_index]]
	Global.canvas.draw_layers(true)
	var selection := Global.canvas.selection
	selection.select_rect(Rect2i(0, 0, 64, 64))
	project.selection_map_changed()
	Tools.assign_tool(tool_name, MOUSE_BUTTON_LEFT)
	await Fixture.frames()

	await Mouse.drag(Vector2(32.5, 32.5), Vector2(32.5, 32.5) + MOVE)
	selection.transform_content_confirm()
	await Fixture.frames(5)

	var child_cel := project.frames[0].cels[1]
	assert_array(_red_columns(child_cel)).is_equal([MOVED_X])
	_assert_state("after dragging")
	project.undo_redo.undo()
	await Fixture.frames(5)
	assert_array(_red_columns(child_cel)).is_equal([START_X])
	_assert_state("after undo")
	Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT)
	# The selection tool leaves the tree on the next frame; closing the project before that
	# would make it look for the tree it is leaving.
	await Fixture.frames()


## A pasted image goes into the selected cel only: with a group selected, it is not copied into
## each of its children.
func test_pasting_with_a_group_selected_leaves_its_children_alone() -> void:
	var group_index := await _build_layers("group")
	_paint_cels()
	var selection := Global.canvas.selection
	project.change_cel(0, 0)
	project.selected_cels = [[0, 0]]
	selection.select_rect(Rect2i(0, 0, 64, 64))
	project.selection_map_changed()
	selection.copy()
	project.change_cel(0, group_index)
	project.selected_cels = [[0, group_index]]
	await Fixture.frames()
	var child_before := project.frames[0].cels[1].get_image().get_data()

	selection.paste()
	selection.transform_content_confirm()
	await Fixture.frames(5)

	assert_bool(project.frames[0].cels[1].get_image().get_data() == child_before).is_true()
	_assert_state("after pasting")


## The canvas stays in agreement with the cels when the move is not confirmed (a tool switch keeps
## it pending) or when the selected cel is not the current one.
func test_canvas_follows_pending_or_unselected_moves(
	layer_case: String,
	confirm_with: String,
	select_cel: bool,
	test_parameters := [
		["pixel", "tool", true],
		["group", "tool", true],
		["clip", "confirm", false],
		["ptclip", "confirm", false],
		["tilemap", "confirm", false],
	]
) -> void:
	await _start_moving(layer_case, select_cel)
	_confirm(confirm_with)
	await Fixture.frames(5)
	_assert_state("after " + confirm_with)
	project.undo_redo.undo()
	await Fixture.frames(5)
	_assert_state("after undo")
	project.undo_redo.redo()
	await Fixture.frames(5)
	_assert_state("after redo")


## Builds the layers of [param layer_case] in three frames, selects a square of the red content and
## starts moving it by [constant MOVE]. Returns the cel whose content moves.
func _start_moving(layer_case: String, select_cel: bool) -> BaseCel:
	var target := await _build_layers(layer_case)
	for i in 2:
		Global.animation_timeline.add_frame()
	await Fixture.frames()
	_paint_cels()
	if layer_case == "linked":
		_link_first_layer_cels()
	project.change_cel(-1, target)
	if select_cel:
		project.selected_cels = [[project.current_frame, target]]
	Global.canvas.draw_layers(true)
	await Fixture.frames(5)
	_assert_state("before moving")
	var selection := Global.canvas.selection
	selection.select_rect(Rect2i(0, 0, 64, 64))
	project.selection_map_changed()
	await Fixture.frames()
	if layer_case == "outline":
		selection.transformation_handles.begin_transform(null, project, false, true)
	else:
		selection.transformation_handles.begin_transform()
	selection.transformation_handles.move_transform(MOVE)
	await Fixture.frames()
	# A selected group moves the content of its child.
	var moved_layer := 1 if layer_case in ["group", "groupnormal"] else target
	return project.frames[project.current_frame].cels[moved_layer]


## Adds the layers of [param layer_case] and returns the index of the layer whose content moves.
func _build_layers(layer_case: String) -> int:
	match layer_case:
		"group", "groupnormal":
			var group := await Fixture.add_layer(project, GroupLayer.new(project, "G"), 1)
			if layer_case == "groupnormal":
				group.blend_mode = BaseLayer.BlendModes.NORMAL
			await Fixture.add_layer(project, PixelLayer.new(project, "C"), 1, group)
			return 2
		"child":
			var group := await Fixture.add_layer(project, GroupLayer.new(project, "G"), 1)
			await Fixture.add_layer(project, PixelLayer.new(project, "C"), 1, group)
			return 1
		"clip":
			var mask := await Fixture.add_layer(project, PixelLayer.new(project, "M"), 1)
			mask.clipping_mask = true
		"ptclip":
			var group := await Fixture.add_layer(project, GroupLayer.new(project, "G"), 1)
			await Fixture.add_layer(project, PixelLayer.new(project, "C"), 1, group)
			project.layers[2].blend_mode = BaseLayer.BlendModes.PASS_THROUGH
			var mask := await Fixture.add_layer(project, PixelLayer.new(project, "M"), 3)
			mask.clipping_mask = true
			return 1
		"linked":
			await Fixture.add_layer(project, PixelLayer.new(project, "P"), 1)
		"tilemap":
			var tileset := TileSetCustom.new(Vector2i(16, 16), "ts")
			await Fixture.add_layer(project, LayerTileMap.new(project, tileset, "A"), 1)
			await Fixture.add_layer(project, LayerTileMap.new(project, tileset, "B"), 2)
			return 1
	return 0


## Paints a red square and a blue band in the layers whose content moves, green in the clipping
## masks and a red square in the other tilemap layer.
func _paint_cels() -> void:
	for frame_index in project.frames.size():
		for layer_index in project.layers.size():
			if project.frames[frame_index].cels[layer_index] is not PixelCel:
				continue
			var image := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
			match project.layers[layer_index].name:
				"M":
					image.fill(Color.GREEN)
				"B":
					image.fill_rect(Rect2i(0, 0, 64, 64), Color.RED)
				"P":
					pass
				_:
					image.fill_rect(Rect2i(0, 0, 64, 64), Color.RED)
					image.fill_rect(Rect2i(0, 192, 256, 64), Color.BLUE)
			Fixture.fill_cel(project, frame_index, layer_index, image)


## Links the cels of the first layer in every frame, as the timeline's link action does.
func _link_first_layer_cels() -> void:
	var link_set := {}
	var first_cel := project.frames[0].cels[0]
	project.layers[0].link_cel(first_cel, link_set)
	for frame_index in range(1, project.frames.size()):
		var cel := project.frames[frame_index].cels[0]
		project.layers[0].link_cel(cel, link_set)
		cel.set_content(first_cel.get_content(), first_cel.image_texture)


func _confirm(confirm_with: String) -> void:
	match confirm_with:
		"confirm":
			Global.canvas.selection.transform_content_confirm()
		"layer":
			# The timeline buttons confirm the transformation before they select another cel.
			Global.transform_content_confirmed.emit()
			var other := 1 if project.current_layer == 0 else 0
			project.selected_cels = [[project.current_frame, other]]
			project.change_cel(-1, other)
		"frame":
			Global.transform_content_confirmed.emit()
			project.selected_cels = [[0, project.current_layer]]
			project.change_cel(0, -1)
		"tool":
			Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT)
		"addframe":
			Global.animation_timeline.add_frame()


func _assert_state(step: String) -> void:
	var mismatches := Fixture.canvas_mismatches(project)
	assert_array(mismatches).override_failure_message("%s: %s" % [step, mismatches]).is_empty()


func _red_columns(cel: BaseCel) -> Array:
	var columns := []
	var image := cel.get_image()
	for x in [START_X, MOVED_X]:
		var local := Vector2i(x, 10) - cel.offset
		if (
			Rect2i(Vector2i.ZERO, image.get_size()).has_point(local)
			and image.get_pixelv(local).r > 0.5
		):
			columns.append(x)
	return columns
