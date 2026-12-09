extends GdUnitTestSuite
## The image of a frame, as exported and as the Offset and Scale effect blends it, stacks the cels
## by their z-index, with each layer's opacity.

const Fixture := preload("res://test/helpers/project_fixture.gd")
const OffsetScaleImage := preload("res://src/UI/Dialogs/ImageEffects/OffsetScaleImage.tscn")
const SIZE := Vector2i(64, 64)
## One point in each quarter of the image: top left, top right, bottom left, bottom right.
const QUARTERS: Array[Vector2i] = [
	Vector2i(16, 16), Vector2i(48, 16), Vector2i(16, 48), Vector2i(48, 48)
]
const WHITE_UNDER_HALF_RED := "(1.00, 0.50, 0.50, 1.00)"
const BLUE_UNDER_HALF_RED := "(0.50, 0.00, 0.50, 1.00)"
const GREEN_UNDER_HALF_RED := "(0.50, 0.50, 0.00, 1.00)"
const BLUE := "(0.00, 0.00, 1.00, 1.00)"
const GREEN := "(0.00, 1.00, 0.00, 1.00)"
const HALF_RED := "(1.00, 0.00, 0.00, 0.50)"

var project: Project


## White background, then half transparent red, green in the top half and blue in the left half,
## in two frames. In frame 0 the red cel has a z-index that puts it above the other two.
func before_test() -> void:
	project = Fixture.open(SIZE)
	Global.animation_timeline.add_frame()
	await Fixture.frames()
	var red := await Fixture.add_layer(project, PixelLayer.new(project, "red"), 1)
	await Fixture.add_layer(project, PixelLayer.new(project, "green"), 2)
	await Fixture.add_layer(project, PixelLayer.new(project, "blue"), 3)
	red.opacity = 0.5
	for frame in 2:
		Fixture.fill_cel(
			project, frame, 0, Fixture.rect_image(project, Rect2i(Vector2i.ZERO, SIZE), Color.WHITE)
		)
		Fixture.fill_cel(
			project, frame, 1, Fixture.rect_image(project, Rect2i(Vector2i.ZERO, SIZE), Color.RED)
		)
		Fixture.fill_cel(
			project, frame, 2, Fixture.rect_image(project, Rect2i(0, 0, 64, 32), Color.GREEN)
		)
		Fixture.fill_cel(
			project, frame, 3, Fixture.rect_image(project, Rect2i(0, 0, 32, 64), Color.BLUE)
		)
	project.frames[0].cels[1].z_index = 5
	project.order_layers()


func after_test() -> void:
	Fixture.close(project)


func test_export_stacks_cels_by_z_index() -> void:
	assert_array(_quarters(_export(0))).is_equal(
		[BLUE_UNDER_HALF_RED, GREEN_UNDER_HALF_RED, BLUE_UNDER_HALF_RED, WHITE_UNDER_HALF_RED]
	)
	assert_array(_quarters(_export(1))).is_equal([BLUE, GREEN, BLUE, WHITE_UNDER_HALF_RED])


func test_export_of_selected_cels_and_layers_keeps_opacity() -> void:
	project.selected_cels = [[0, 1]]
	var only_red := [HALF_RED, HALF_RED, HALF_RED, HALF_RED]
	assert_array(_quarters(_export(0, true, false))).is_equal(only_red)
	assert_array(_quarters(_export(0, false, true))).is_equal(only_red)


func test_offset_and_scale_effect_stacks_cels_by_z_index() -> void:
	var dialog: Node = auto_free(OffsetScaleImage.instantiate())
	add_child(dialog)
	await Fixture.frames(2)
	var image := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	var params := {
		"offset": Vector2.ZERO, "scale_amount": 1.0, "wrap_around": false, "selection": null
	}
	dialog.blend_layers(image, project.frames[0], params)
	assert_array(_quarters(image)).is_equal(
		[BLUE_UNDER_HALF_RED, GREEN_UNDER_HALF_RED, BLUE_UNDER_HALF_RED, WHITE_UNDER_HALF_RED]
	)


func _export(frame: int, only_selected_cels := false, only_selected_layers := false) -> Image:
	var image := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	DrawingAlgos.blend_layers(
		image,
		project.frames[frame],
		Vector2i.ZERO,
		project,
		only_selected_cels,
		only_selected_layers
	)
	return image


func _quarters(image: Image) -> Array:
	return QUARTERS.map(
		func(point: Vector2i) -> String:
			var c := image.get_pixelv(point)
			return "(%.2f, %.2f, %.2f, %.2f)" % [c.r, c.g, c.b, c.a]
	)
