extends GdUnitTestSuite
## The canvas preview shows every frame as the canvas does, reference layers included, while the
## animation plays and while it is stopped. The export and the Offset and Scale effect show the same
## images without the reference layers.
# gdUnit4 reads the test_parameters argument by name.
# gdlint: disable=unused-argument

const Fixture := preload("res://test/helpers/project_fixture.gd")
const OffsetScaleImage := preload("res://src/UI/Dialogs/ImageEffects/OffsetScaleImage.tscn")
const SIZE := Vector2i(64, 64)
## One point in each quarter of the image: top left, top right, bottom left, bottom right.
const POINTS: Array[Vector2] = [
	Vector2(16.5, 16.5), Vector2(48.5, 16.5), Vector2(16.5, 48.5), Vector2(48.5, 48.5)
]
const WHITE := "(1.00, 1.00, 1.00, 1.00)"
const RED := "(1.00, 0.00, 0.00, 1.00)"
const GREEN := "(0.00, 1.00, 0.00, 1.00)"
const BLUE := "(0.00, 0.00, 1.00, 1.00)"
const LIGHT_GREEN := "(0.50, 1.00, 0.50, 1.00)"
const HALF_RED_OVER_WHITE := "(1.00, 0.50, 0.50, 1.00)"
const HALF_RED_OVER_GREEN := "(0.50, 0.50, 0.00, 1.00)"
const HALF_RED_OVER_BLUE := "(0.50, 0.00, 0.50, 1.00)"
## For each layer setup, what frames 0 and 1 show in the export and in the canvas preview.
const EXPECTED := {
	"zorder":
	{
		"export":
		[
			[HALF_RED_OVER_BLUE, HALF_RED_OVER_GREEN, HALF_RED_OVER_BLUE, HALF_RED_OVER_WHITE],
			[BLUE, GREEN, BLUE, HALF_RED_OVER_WHITE]
		],
	},
	"group":
	{
		"export":
		[[LIGHT_GREEN, LIGHT_GREEN, WHITE, WHITE], [WHITE, WHITE, LIGHT_GREEN, LIGHT_GREEN]]
	},
	"clipgroup":
	{
		"export":
		[
			[HALF_RED_OVER_WHITE, WHITE, HALF_RED_OVER_WHITE, WHITE],
			[WHITE, HALF_RED_OVER_WHITE, WHITE, HALF_RED_OVER_WHITE]
		]
	},
	"ptclip": {"export": [[RED, RED, WHITE, WHITE], [WHITE, WHITE, RED, RED]]},
	"ref":
	{
		"export": [[GREEN, GREEN, WHITE, WHITE], [WHITE, WHITE, GREEN, GREEN]],
		"shown":
		[[HALF_RED_OVER_GREEN, GREEN, WHITE, WHITE], [HALF_RED_OVER_WHITE, WHITE, GREEN, GREEN]],
	},
	"refgroup":
	{
		"export": [[GREEN, GREEN, WHITE, WHITE], [WHITE, WHITE, GREEN, GREEN]],
		"shown":
		[[HALF_RED_OVER_GREEN, GREEN, WHITE, WHITE], [HALF_RED_OVER_WHITE, WHITE, GREEN, GREEN]],
	},
	# The mask above the group clips to its art, not to the reference shown in it.
	"refgroupclip":
	{
		"export": [[BLUE, BLUE, WHITE, WHITE], [WHITE, WHITE, BLUE, BLUE]],
		"shown": [[BLUE, BLUE, WHITE, WHITE], [HALF_RED_OVER_WHITE, WHITE, BLUE, BLUE]],
	},
}

var project: Project
var preview: Node2D


func before_test() -> void:
	await Fixture.prepare_window()
	project = Fixture.open(SIZE)
	Global.camera.fit_to_frame(project.size)
	var panel: Control = Global.control.find_child("Canvas Preview", true, false)
	Global.control.main_ui.set_control_hidden(panel, false)
	await Fixture.frames()
	Global.control.main_ui.set_control_as_current_tab(panel)
	await Fixture.frames(10)
	preview = panel.find_child("CanvasPreview", true, false)
	Global.animation_timeline.add_frame()
	await Fixture.frames()
	for frame in 2:
		Fixture.fill_cel(project, frame, 0, _rect(Rect2i(Vector2i.ZERO, SIZE), Color.WHITE))


func after_test() -> void:
	preview.animation_timer.stop()
	Fixture.close(project)


func test_preview_and_export_show_each_frame(
	layer_case: String,
	test_parameters := [
		["zorder"], ["group"], ["clipgroup"], ["ptclip"], ["ref"], ["refgroup"], ["refgroupclip"]
	]
) -> void:
	await _build_layers(layer_case)
	project.change_cel(1, 0)
	project.order_layers()
	await Fixture.redraw_canvas()
	preview.get_parent().find_child("CameraPreview", true, false).fit_to_frame(project.size)
	var expected: Dictionary = EXPECTED[layer_case]
	var shown: Array = expected.get("shown", expected["export"])
	for frame in 2:
		var exported := Fixture.colors_text(_quarters(Fixture.export_image(project, frame)))
		assert_array(exported).override_failure_message("export of frame %d" % frame).is_equal(
			expected["export"][frame]
		)
	assert_array(_offset_effect_quarters(0)).is_equal(expected["export"][0])

	assert_array(await _preview_quarters(1, false)).is_equal(shown[1])
	(
		assert_array(await _preview_quarters(0, true))
		. override_failure_message("playing frame 0")
		. is_equal(shown[0])
	)
	preview.animation_timer.stop()
	project.change_cel(0, 0)
	await Fixture.redraw_canvas()
	assert_array(await _preview_quarters(0, false)).is_equal(shown[0])
	(
		assert_array(await _preview_quarters(1, true))
		. override_failure_message("playing frame 1")
		. is_equal(shown[1])
	)


func _build_layers(layer_case: String) -> void:
	var full := Rect2i(Vector2i.ZERO, SIZE)
	var top := Rect2i(0, 0, SIZE.x, SIZE.y / 2)
	var bottom := Rect2i(0, SIZE.y / 2, SIZE.x, SIZE.y / 2)
	var left := Rect2i(0, 0, SIZE.x / 2, SIZE.y)
	var right := Rect2i(SIZE.x / 2, 0, SIZE.x / 2, SIZE.y)
	match layer_case:
		"zorder":
			var red := await Fixture.add_layer(project, PixelLayer.new(project, "red"), 1)
			await Fixture.add_layer(project, PixelLayer.new(project, "green"), 2)
			await Fixture.add_layer(project, PixelLayer.new(project, "blue"), 3)
			red.opacity = 0.5
			for frame in 2:
				Fixture.fill_cel(project, frame, 1, _rect(full, Color.RED))
				Fixture.fill_cel(project, frame, 2, _rect(top, Color.GREEN))
				Fixture.fill_cel(project, frame, 3, _rect(left, Color.BLUE))
			project.frames[0].cels[1].z_index = 5
		"group":
			var group := await Fixture.add_layer(project, GroupLayer.new(project, "G"), 1)
			group.blend_mode = BaseLayer.BlendModes.NORMAL
			group.opacity = 0.5
			await Fixture.add_layer(project, PixelLayer.new(project, "child"), 1, group)
			Fixture.fill_cel(project, 0, 1, _rect(top, Color.GREEN))
			Fixture.fill_cel(project, 1, 1, _rect(bottom, Color.GREEN))
		"clipgroup":
			var group := await Fixture.add_layer(project, GroupLayer.new(project, "G"), 1)
			group.blend_mode = BaseLayer.BlendModes.NORMAL
			group.opacity = 0.5
			await Fixture.add_layer(project, PixelLayer.new(project, "base"), 1, group)
			var mask := await Fixture.add_layer(project, PixelLayer.new(project, "mask"), 2, group)
			mask.clipping_mask = true
			Fixture.fill_cel(project, 0, 1, _rect(left, Color.BLUE))
			Fixture.fill_cel(project, 1, 1, _rect(right, Color.BLUE))
			for frame in 2:
				Fixture.fill_cel(project, frame, 2, _rect(full, Color.RED))
		"ptclip":
			var group := await Fixture.add_layer(project, GroupLayer.new(project, "G"), 1)
			await Fixture.add_layer(project, PixelLayer.new(project, "child"), 1, group)
			var mask := await Fixture.add_layer(project, PixelLayer.new(project, "mask"), 3)
			mask.clipping_mask = true
			Fixture.fill_cel(project, 0, 1, _rect(top, Color.GREEN))
			Fixture.fill_cel(project, 1, 1, _rect(bottom, Color.GREEN))
			for frame in 2:
				Fixture.fill_cel(project, frame, 3, _rect(full, Color.RED))
		"ref":
			await Fixture.add_layer(project, PixelLayer.new(project, "green"), 1)
			Fixture.fill_cel(project, 0, 1, _rect(top, Color.GREEN))
			Fixture.fill_cel(project, 1, 1, _rect(bottom, Color.GREEN))
			await Fixture.add_layer(project, Fixture.red_reference(project), 2)
		"refgroup":
			var group := await Fixture.add_layer(project, GroupLayer.new(project, "G"), 1)
			group.blend_mode = BaseLayer.BlendModes.NORMAL
			await Fixture.add_layer(project, PixelLayer.new(project, "child"), 1, group)
			await Fixture.add_layer(project, Fixture.red_reference(project), 2, group)
			Fixture.fill_cel(project, 0, 1, _rect(top, Color.GREEN))
			Fixture.fill_cel(project, 1, 1, _rect(bottom, Color.GREEN))
		"refgroupclip":
			var group := await Fixture.add_layer(project, GroupLayer.new(project, "G"), 1)
			group.blend_mode = BaseLayer.BlendModes.NORMAL
			await Fixture.add_layer(project, PixelLayer.new(project, "child"), 1, group)
			await Fixture.add_layer(project, Fixture.red_reference(project), 2, group)
			var mask := await Fixture.add_layer(project, PixelLayer.new(project, "mask"), 4)
			mask.clipping_mask = true
			Fixture.fill_cel(project, 0, 1, _rect(top, Color.GREEN))
			Fixture.fill_cel(project, 1, 1, _rect(bottom, Color.GREEN))
			for frame in 2:
				Fixture.fill_cel(project, frame, 4, _rect(full, Color.BLUE))


func _rect(rect: Rect2i, color: Color) -> Image:
	return Fixture.rect_image(project, rect, color)


func _quarters(image: Image) -> Array:
	return POINTS.map(func(point: Vector2) -> Color: return image.get_pixelv(Vector2i(point)))


func _offset_effect_quarters(frame: int) -> Array:
	var dialog: Node = auto_free(OffsetScaleImage.instantiate())
	add_child(dialog)
	var image := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	var params := {
		"offset": Vector2.ZERO, "scale_amount": 1.0, "wrap_around": false, "selection": null
	}
	dialog.blend_layers(image, project.frames[frame], params)
	return Fixture.colors_text(_quarters(image))


## What the preview shows of [param frame] at [constant POINTS], playing or stopped.
func _preview_quarters(frame: int, playing: bool) -> Array:
	if playing:
		preview.animation_timer.start(1000.0)
	preview.frame_index = frame
	preview.queue_redraw()
	await Fixture.frames(6)
	var image := preview.get_viewport().get_texture().get_image()
	var area := Rect2i(Vector2i.ZERO, image.get_size())
	var colors := []
	for point in POINTS:
		var at := Vector2i(preview.get_global_transform_with_canvas() * point)
		colors.append(Fixture.color_text(image.get_pixelv(at)) if area.has_point(at) else "outside")
	return colors
