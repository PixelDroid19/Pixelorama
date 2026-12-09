extends GdUnitTestSuite
## Reference layers show an image over the canvas to draw from. They are never drawn on, exported,
## ghosted by onion skinning, clipped to or changed by layer effects, and they keep their place on
## the art when the canvas changes size.
# gdUnit4 reads the test_parameters argument by name.
# gdlint: disable=unused-argument

const Fixture := preload("res://test/helpers/project_fixture.gd")
const Mouse := preload("res://test/helpers/mouse.gd")
const SIZE := Vector2i(64, 64)
const TOP_HALF := Rect2i(0, 0, 64, 32)
## The art covers the top half and the reference the square from (16, 16) to (48, 48).
const ART_AND_REFERENCE := Vector2(20.5, 20.5)
const REFERENCE_ONLY := Vector2(20.5, 40.5)
const ART_ONLY := Vector2(60.5, 4.5)
const NOTHING := Vector2(60.5, 60.5)
const POINTS: Array[Vector2] = [ART_AND_REFERENCE, REFERENCE_ONLY, ART_ONLY, NOTHING]
const DRAWING_TOOLS: Array[String] = [
	"Pencil", "Eraser", "Bucket", "Shading", "LineTool", "CurveTool", "RectangleTool", "EllipseTool"
]
const VIEWING_TOOLS: Array[String] = ["RectSelect", "Zoom", "Pan", "ColorPicker"]

var project: Project
## The colour picker, the tool left on a reference layer, can change the colour of the left tool.
var left_color: Color


func before_test() -> void:
	left_color = Tools.get_assigned_color(MOUSE_BUTTON_LEFT)
	await Fixture.prepare_window()
	project = Fixture.open(SIZE)
	Global.camera.fit_to_frame(SIZE)
	Fixture.fill_cel(project, 0, 0, _rect(TOP_HALF, Color.GREEN))
	await Fixture.redraw_canvas()


func after_test() -> void:
	Fixture.close(project)
	Tools.assign_color(left_color, MOUSE_BUTTON_LEFT)


func test_added_from_the_menu_shows_in_the_canvas_only() -> void:
	var before: Array = await Fixture.screen_colors(POINTS)
	var export_before := Fixture.export_image(project).get_data()
	var path := create_temp_dir("reference").path_join("red.png")
	_red_image(32).save_png(path)
	var dialog: FileDialog = Global.animation_timeline.reference_layer_file_dialog
	Global.animation_timeline.on_add_layer_list_id_pressed(Global.LayerTypes.REFERENCE)
	await Fixture.frames()
	assert_bool(dialog.visible).is_true()
	dialog.file_selected.emit(path)
	dialog.hide()
	await Fixture.frames()

	var reference := project.layers[project.current_layer] as ReferenceLayer
	assert_object(reference).is_not_null()
	# A small image is centred on the canvas at its own size.
	assert_vector(Vector2(reference.image_position)).is_equal(Vector2(16, 16))
	assert_float(reference.image_scale).is_equal(1.0)
	_assert_colors(await Fixture.screen_colors(POINTS), _with_reference(before, reference.opacity))
	assert_bool(Fixture.export_image(project).get_data() == export_before).is_true()

	project.undo_redo.undo()
	await Fixture.redraw_canvas()
	assert_int(project.layers.size()).is_equal(1)
	_assert_colors(await Fixture.screen_colors(POINTS), before)
	project.undo_redo.redo()
	await Fixture.redraw_canvas()
	assert_bool(project.layers[1] is ReferenceLayer).is_true()
	_assert_colors(await Fixture.screen_colors(POINTS), _with_reference(before, reference.opacity))


func test_cannot_be_drawn_on() -> void:
	await _add_reference(1)
	for tool_name in DRAWING_TOOLS:
		(
			assert_bool(Tools.tools[tool_name].button_node.visible)
			. override_failure_message("%s is offered" % tool_name)
			. is_false()
		)
	for tool_name in VIEWING_TOOLS:
		(
			assert_bool(Tools.tools[tool_name].button_node.visible)
			. override_failure_message("%s is not offered" % tool_name)
			. is_true()
		)
	var art_before := project.frames[0].cels[0].get_image().get_data()
	var export_before := Fixture.export_image(project).get_data()

	await Mouse.press_action_key(&"left_pencil_tool")
	await Mouse.drag(Vector2(10.5, 50.5), Vector2(50.5, 50.5))

	assert_str(Tools._slots[MOUSE_BUTTON_LEFT].tool_node.name).is_not_equal("Pencil")
	assert_bool(project.frames[0].cels[0].get_image().get_data() == art_before).is_true()
	assert_bool(Fixture.export_image(project).get_data() == export_before).is_true()


func test_layers_above_blend_with_it_in_the_canvas_only() -> void:
	await _add_reference(1)
	var with_reference: Array = await Fixture.screen_colors(POINTS)
	var tint_color := Color(1, 0.5, 1)
	var tint := await Fixture.add_layer(project, PixelLayer.new(project, "tint"), 2)
	tint.blend_mode = BaseLayer.BlendModes.MULTIPLY
	Fixture.fill_cel(project, 0, 2, _rect(Rect2i(Vector2i.ZERO, SIZE), tint_color))
	await Fixture.redraw_canvas()

	var shown: Array = await Fixture.screen_colors([ART_AND_REFERENCE])
	_assert_colors(shown, [with_reference[0] * tint_color])
	_assert_colors(
		[Fixture.export_image(project).get_pixelv(ART_AND_REFERENCE)], [Color.GREEN * tint_color]
	)

	# A clipping mask clips to the art under the reference, not to the reference.
	tint.clipping_mask = true
	await Fixture.redraw_canvas()
	shown = await Fixture.screen_colors([REFERENCE_ONLY, ART_ONLY])
	_assert_colors(shown, [with_reference[1], Color.GREEN * tint_color])
	var exported := Fixture.export_image(project)
	_assert_colors(
		[exported.get_pixelv(REFERENCE_ONLY), exported.get_pixelv(ART_ONLY)],
		[Color(0, 0, 0, 0), Color.GREEN * tint_color]
	)


func test_layer_properties_scale_and_move_it_with_undo() -> void:
	var reference := await _add_reference(1)
	var properties: Node = Global.control.find_child("LayerProperties", true, false)
	properties.layer_indices = PackedInt32Array([reference.index])

	properties._on_reference_scale_slider_value_changed(200.0)
	await Fixture.frames()
	assert_float(reference.image_scale).is_equal(2.0)
	project.undo_redo.undo()
	await Fixture.frames()
	assert_float(reference.image_scale).is_equal(1.0)
	assert_object(reference.get_canvas_image().get_used_rect()).is_equal(Rect2i(16, 16, 32, 32))

	properties._on_reference_position_slider_value_changed(Vector2(-8, 40))
	await Fixture.frames()
	assert_object(reference.get_canvas_image().get_used_rect()).is_equal(Rect2i(0, 40, 24, 24))
	project.undo_redo.undo()
	await Fixture.frames()
	assert_object(reference.get_canvas_image().get_used_rect()).is_equal(Rect2i(16, 16, 32, 32))
	properties.layer_indices = PackedInt32Array()


func test_inside_a_group_shows_in_the_canvas_only() -> void:
	var before: Array = await Fixture.screen_colors(POINTS)
	var export_before := Fixture.export_image(project).get_data()
	var group := await Fixture.add_layer(project, GroupLayer.new(project, "group"), 1)
	var reference := await Fixture.add_layer(project, Fixture.red_reference(project), 1, group)
	await Fixture.redraw_canvas()

	_assert_colors(await Fixture.screen_colors(POINTS), _with_reference(before, reference.opacity))
	assert_bool(Fixture.export_image(project).get_data() == export_before).is_true()


func test_survives_saving_and_opening_the_project() -> void:
	var reference := await _add_reference(1)
	reference.opacity = 0.7
	await Fixture.redraw_canvas()
	var shown: Array = await Fixture.screen_colors(POINTS)
	var exported := Fixture.export_image(project).get_data()
	var path := create_temp_dir("reference_pxo").path_join("project.pxo")
	assert_bool(OpenSave.save_pxo_file(path, false, project)).is_true()

	OpenSave.open_pxo_file(path)
	await Fixture.frames()
	var reopened := Global.current_project
	assert_object(reopened).is_not_same(project)
	var copy := reopened.layers[1] as ReferenceLayer
	assert_object(copy).is_not_null()
	assert_vector(Vector2(copy.image.get_size())).is_equal(Vector2(32, 32))
	assert_vector(Vector2(copy.image_position)).is_equal(Vector2(16, 16))
	assert_float(copy.image_scale).is_equal(1.0)
	assert_float(copy.opacity).is_equal_approx(0.7, 0.001)
	assert_bool(Fixture.export_image(reopened).get_data() == exported).is_true()
	Global.camera.fit_to_frame(reopened.size)
	await Fixture.redraw_canvas()
	_assert_colors(await Fixture.screen_colors(POINTS), shown)
	Fixture.close(reopened)


func test_flattening_all_layers_keeps_it() -> void:
	await Fixture.add_layer(project, PixelLayer.new(project, "more art"), 1)
	Fixture.fill_cel(project, 0, 1, _rect(Rect2i(40, 40, 8, 8), Color.BLUE))
	await _add_reference(2)
	var exported := Fixture.export_image(project).get_data()

	Global.animation_timeline.flatten_layers(PackedInt32Array([0]))
	await Fixture.frames()

	assert_int(project.layers.size()).is_equal(2)
	assert_bool(project.layers[0] is PixelLayer).is_true()
	assert_bool(project.layers[1] is ReferenceLayer).is_true()
	assert_bool(Fixture.export_image(project).get_data() == exported).is_true()


func test_stays_on_the_art_when_the_canvas_changes() -> void:
	# The art and the reference cover the same square.
	Fixture.fill_cel(project, 0, 0, _rect(Rect2i(16, 16, 32, 32), Color.GREEN))
	var reference := await _add_reference(1)
	_assert_on_art(reference, Vector2i(64, 64), 1.0)

	DrawingAlgos.resize_canvas(96, 80, 10, 6)
	await Fixture.frames()
	_assert_on_art(reference, Vector2i(96, 80), 1.0)
	project.undo_redo.undo()
	await Fixture.frames()
	_assert_on_art(reference, Vector2i(64, 64), 1.0)
	project.undo_redo.redo()
	await Fixture.frames()
	_assert_on_art(reference, Vector2i(96, 80), 1.0)
	project.undo_redo.undo()
	await Fixture.frames()

	DrawingAlgos.scale_project(128, 128, Image.INTERPOLATE_NEAREST)
	await Fixture.frames()
	_assert_on_art(reference, Vector2i(128, 128), 2.0)
	project.undo_redo.undo()
	await Fixture.frames()
	_assert_on_art(reference, Vector2i(64, 64), 1.0)

	# Stretched one way, the reference keeps its proportions, fits the narrow side and stays
	# centred on the art.
	DrawingAlgos.scale_project(128, 64, Image.INTERPOLATE_NEAREST)
	await Fixture.frames()
	assert_float(reference.image_scale).is_equal(1.0)
	var art := _art_rect()
	assert_object(art).is_equal(Rect2i(32, 16, 64, 32))
	assert_object(reference.get_canvas_image().get_used_rect().get_center()).is_equal(
		art.get_center()
	)
	project.undo_redo.undo()
	await Fixture.frames()

	DrawingAlgos.crop_to_content()
	await Fixture.frames()
	_assert_on_art(reference, Vector2i(32, 32), 1.0)
	project.undo_redo.undo()
	await Fixture.frames()
	_assert_on_art(reference, Vector2i(64, 64), 1.0)


func test_layer_effects_are_not_offered_nor_applied() -> void:
	var reference := await _add_reference(1)
	var shown: Array = await Fixture.screen_colors(POINTS)
	var effects_panel: Node = Global.control.find_child("Layer FX", true, false)
	assert_bool(effects_panel.effect_list.disabled).is_true()
	assert_bool(effects_panel.enabled_button.disabled).is_true()

	var invert := LayerEffect.new(
		"Invert", load("res://src/Shaders/Effects/Invert.gdshaderinc"), "Color"
	)
	reference.effects.append(invert)
	reference.effects_enabled = true
	await Fixture.redraw_canvas()
	_assert_colors(await Fixture.screen_colors(POINTS), shown)

	project.change_cel(-1, 0)
	await Fixture.frames()
	assert_bool(effects_panel.effect_list.disabled).is_false()
	assert_bool(effects_panel.enabled_button.disabled).is_false()


func test_onion_skinning_does_not_ghost_it() -> void:
	var settings := [
		Global.onion_skinning,
		Global.onion_skinning_past_rate,
		Global.onion_skinning_future_rate,
		Global.onion_skinning_blue_red
	]
	var reference := await _add_reference(1)
	reference.opacity = 1.0
	Global.animation_timeline.add_frame()
	await Fixture.frames()
	assert_int(project.current_frame).is_equal(1)
	Global.onion_skinning_past_rate = 1
	Global.onion_skinning_future_rate = 0
	Global.onion_skinning_blue_red = true
	Global.onion_skinning = false
	Global.canvas.refresh_onion()
	await Fixture.redraw_canvas()
	var off: Array = await Fixture.screen_colors(POINTS)
	Global.onion_skinning = true
	Global.canvas.refresh_onion()
	await Fixture.redraw_canvas()
	var on: Array = await Fixture.screen_colors(POINTS)

	Global.onion_skinning = settings[0]
	Global.onion_skinning_past_rate = settings[1]
	Global.onion_skinning_future_rate = settings[2]
	Global.onion_skinning_blue_red = settings[3]
	Global.canvas.refresh_onion()
	# The art of the previous frame is ghosted; the reference, in every frame, is not.
	assert_bool(on[2] == off[2]).override_failure_message("no ghost of the art").is_false()
	_assert_colors([on[1], on[3]], [off[1], off[3]])


func test_clipping_masks_skip_it(
	layer_case: String,
	normal_groups: bool,
	test_parameters := [
		["noref", false],
		["top", false],
		["bottom", false],
		["group", false],
		["group", true],
		["groupnoref", false],
		["groupnoref", true],
		["ingroupnoref", false],
		["ingroupnoref", true],
		["groupclip", false],
		["groupclip", true],
		["ptrefin", false],
		["ptrefin", true],
		["nestedref", false],
		["nestedref", true],
		["nestedpt", false],
		["nestedpt", true],
		["ptclipgroup", false],
		["ptclipgroup", true],
		["pttwo", false],
		["pttwo", true],
		["nestedtwo", false],
		["nestedtwo", true],
		["groupbase", false],
		["groupbase", true],
		["hiddenbase", false],
	]
) -> void:
	var clip := await _build_clipping_case(layer_case)
	if normal_groups:
		for layer in project.layers:
			if layer is GroupLayer:
				layer.blend_mode = BaseLayer.BlendModes.NORMAL
	await Fixture.redraw_canvas()
	var shown: Array = await Fixture.screen_colors(POINTS)
	var exported := Fixture.export_image(project)
	clip.visible = false
	await Fixture.redraw_canvas()
	var hidden: Array = await Fixture.screen_colors(POINTS)
	var exported_hidden := Fixture.export_image(project)

	for i in POINTS.size():
		var point := POINTS[i]
		var where := "%s at %s" % [layer_case, point]
		if layer_case == "hiddenbase" or (layer_case == "groupclip" and not normal_groups):
			# Whatever a mask over a hidden layer, or a pass through group marked as a mask, whose
			# children are drawn one by one, shows, the canvas shows what is exported.
			var canvas_changed: bool = shown[i] != hidden[i]
			var export_changed := exported.get_pixelv(point) != exported_hidden.get_pixelv(point)
			assert_bool(canvas_changed).override_failure_message(where).is_equal(export_changed)
			continue
		var on_art := _is_on_art(layer_case, point)
		var expected_shown: Color = Color.BLUE if on_art else hidden[i]
		var expected_export: Color = Color.BLUE if on_art else exported_hidden.get_pixelv(point)
		_assert_colors([shown[i]], [expected_shown], "canvas, " + where)
		_assert_colors([exported.get_pixelv(point)], [expected_export], "export, " + where)

	# The mask follows the art when it changes, as after a stroke on it.
	clip.visible = true
	await Fixture.redraw_canvas()
	var art_index := _art_index()
	if layer_case == "bottom":
		return
	Fixture.fill_cel(project, 0, art_index, _rect(Rect2i(0, 32, 64, 32), Color.GREEN))
	project.selected_cels = [[0, art_index]]
	Global.canvas.queue_redraw()
	await Fixture.frames(6)
	var live: Array = await Fixture.screen_colors(POINTS)
	var exported_live := Fixture.export_image(project)
	for i in POINTS.size():
		var is_blue: bool = live[i] == Color.BLUE
		var exported_blue := exported_live.get_pixelv(POINTS[i]) == Color.BLUE
		var message := (
			"%s after the art changed, at %s: canvas %s, export %s"
			% [layer_case, POINTS[i], live[i], exported_live.get_pixelv(POINTS[i])]
		)
		assert_bool(is_blue).override_failure_message(message).is_equal(exported_blue)


## Whether the mask's base, which leaves the reference out, has art at [param point]: the art covers
## the top half, and a second art layer the bottom left quarter.
func _is_on_art(layer_case: String, point: Vector2) -> bool:
	if layer_case == "bottom":
		return false
	if layer_case in ["pttwo", "nestedtwo"] and point.x < 32:
		return true
	return point.y < 32


## The layer named "art", or the first layer, which has the art when there is none.
func _art_index() -> int:
	for layer in project.layers:
		if layer.name == "art":
			return layer.index
	return 0


func _build_clipping_case(layer_case: String) -> BaseLayer:
	var clip: BaseLayer
	if layer_case not in ["noref", "top", "bottom", "hiddenbase", "groupclip"]:
		# The art goes in a group, so the first layer is left empty.
		Fixture.fill_cel(
			project, 0, 0, Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
		)
	match layer_case:
		"noref":
			clip = await Fixture.add_layer(project, PixelLayer.new(project, "clip"), 1)
		"top":
			await _add_reference(1)
			clip = await Fixture.add_layer(project, PixelLayer.new(project, "clip"), 2)
		"bottom":
			await Fixture.add_layer(project, Fixture.red_reference(project), 0)
			clip = project.layers[1]
		"group":
			var group := await _add_group_with_art(1)
			await Fixture.add_layer(project, Fixture.red_reference(project), 2, group)
			clip = await Fixture.add_layer(project, PixelLayer.new(project, "clip"), 3, group)
		"groupnoref":
			await _add_group_with_art(1)
			clip = await Fixture.add_layer(project, PixelLayer.new(project, "clip"), 3)
		"ingroupnoref":
			var group := await _add_group_with_art(1)
			clip = await Fixture.add_layer(project, PixelLayer.new(project, "clip"), 2, group)
		"groupclip":
			# The group is the mask, with the blue in its child.
			clip = await Fixture.add_layer(project, GroupLayer.new(project, "clip group"), 1)
			await Fixture.add_layer(project, PixelLayer.new(project, "blue"), 1, clip)
			Fixture.fill_cel(project, 0, 1, _rect(Rect2i(Vector2i.ZERO, SIZE), Color.BLUE))
		"ptrefin":
			var group := await _add_group_with_art(1)
			await Fixture.add_layer(project, Fixture.red_reference(project), 2, group)
			clip = await Fixture.add_layer(project, PixelLayer.new(project, "clip"), 4)
		"nestedpt", "nestedtwo":
			var outer := await Fixture.add_layer(project, GroupLayer.new(project, "outer"), 1)
			outer.blend_mode = BaseLayer.BlendModes.NORMAL
			var inner := await _add_group_with_art(1, outer)
			var above_inner := 3
			if layer_case == "nestedtwo":
				await _add_second_art(2, inner)
				above_inner = 4
			clip = await Fixture.add_layer(
				project, PixelLayer.new(project, "clip"), above_inner, outer
			)
		"nestedref":
			# The reference is beside the art in a group, inside a Normal group with the mask.
			var outer := await Fixture.add_layer(project, GroupLayer.new(project, "outer"), 1)
			outer.blend_mode = BaseLayer.BlendModes.NORMAL
			var inner := await _add_group_with_art(1, outer)
			await Fixture.add_layer(project, Fixture.red_reference(project), 2, inner)
			clip = await Fixture.add_layer(project, PixelLayer.new(project, "clip"), 4, outer)
		"ptclipgroup":
			await _add_group_with_art(1)
			var masks := GroupLayer.new(project, "clip group")
			clip = await Fixture.add_layer(project, masks, 3)
			clip.blend_mode = BaseLayer.BlendModes.NORMAL
			await Fixture.add_layer(project, PixelLayer.new(project, "blue"), 3, clip)
			Fixture.fill_cel(project, 0, 3, _rect(Rect2i(Vector2i.ZERO, SIZE), Color.BLUE))
		"pttwo":
			var group := await _add_group_with_art(1)
			await _add_second_art(2, group)
			clip = await Fixture.add_layer(project, PixelLayer.new(project, "clip"), 4)
		"groupbase":
			await _add_group_with_art(1)
			await Fixture.add_layer(project, Fixture.red_reference(project), 3)
			clip = await Fixture.add_layer(project, PixelLayer.new(project, "clip"), 4)
		"hiddenbase":
			var hidden := await Fixture.add_layer(project, PixelLayer.new(project, "hidden"), 1)
			Fixture.fill_cel(project, 0, 1, _rect(Rect2i(0, 0, 32, 64), Color.RED))
			hidden.visible = false
			clip = await Fixture.add_layer(project, PixelLayer.new(project, "clip"), 2)
	clip.clipping_mask = true
	if clip is PixelLayer:
		Fixture.fill_cel(project, 0, clip.index, _rect(Rect2i(Vector2i.ZERO, SIZE), Color.BLUE))
	return clip


## Adds a pass through group at [param index] with a green "art" layer over the top half.
func _add_group_with_art(index: int, parent: BaseLayer = null) -> GroupLayer:
	var group := await Fixture.add_layer(project, GroupLayer.new(project, "group"), index, parent)
	await Fixture.add_layer(project, PixelLayer.new(project, "art"), index, group)
	Fixture.fill_cel(project, 0, index, _rect(TOP_HALF, Color.GREEN))
	return group as GroupLayer


## Adds a second art layer over the bottom left quarter.
func _add_second_art(index: int, group: BaseLayer) -> void:
	await Fixture.add_layer(project, PixelLayer.new(project, "art2"), index, group)
	Fixture.fill_cel(project, 0, index, _rect(Rect2i(0, 32, 32, 32), Color.GREEN))


func _add_reference(index: int) -> ReferenceLayer:
	var reference := await Fixture.add_layer(project, Fixture.red_reference(project), index)
	await Fixture.redraw_canvas()
	return reference as ReferenceLayer


func _assert_on_art(reference: ReferenceLayer, size: Vector2i, image_scale: float) -> void:
	assert_vector(Vector2(project.size)).is_equal(Vector2(size))
	assert_float(reference.image_scale).is_equal_approx(image_scale, 0.001)
	assert_object(reference.get_canvas_image().get_used_rect()).is_equal(_art_rect())


func _art_rect() -> Rect2i:
	var cel := project.frames[0].cels[0]
	return project.crop_image_to_project_size(cel.get_image(), cel.offset).get_used_rect()


func _with_reference(colors: Array, opacity: float) -> Array:
	return [
		colors[0].lerp(Color.RED, opacity), colors[1].lerp(Color.RED, opacity), colors[2], colors[3]
	]


func _assert_colors(actual: Array, expected: Array, what := "") -> void:
	var near := actual.size() == expected.size()
	for i in mini(actual.size(), expected.size()):
		var a: Color = actual[i]
		var b: Color = expected[i]
		near = near and absf(a.r - b.r) < 0.02 and absf(a.g - b.g) < 0.02 and absf(a.b - b.b) < 0.02
		near = near and absf(a.a - b.a) < 0.02
	(
		assert_bool(near)
		. override_failure_message(
			(
				"%s expected %s but was %s"
				% [what, Fixture.colors_text(expected), Fixture.colors_text(actual)]
			)
		)
		. is_true()
	)


func _rect(rect: Rect2i, color: Color) -> Image:
	return Fixture.rect_image(project, rect, color)


func _red_image(size: int) -> Image:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	return image
