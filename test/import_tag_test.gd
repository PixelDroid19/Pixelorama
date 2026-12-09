extends GdUnitTestSuite
## Importing an animation tag from another project adds the tag's frames to the current project,
## also when the projects have other sizes or layers, and brings the reference layers along.

const Fixture := preload("res://test/helpers/project_fixture.gd")

var source: Project
var target: Project


func before_test() -> void:
	source = Fixture.open(Vector2i(64, 64))
	_fill_frame(source, 0, Color.RED)
	await Fixture.frames()


func after_test() -> void:
	Fixture.close(target)
	Fixture.close(source)


func test_imports_the_frames_and_the_tag() -> void:
	Global.animation_timeline.add_frame()
	await Fixture.frames()
	_fill_frame(source, 1, Color.GREEN)
	source.animation_tags.append(AnimationTag.new("walk", Color.ORANGE, 1, 2))
	target = Fixture.open(Vector2i(64, 64))
	_fill_frame(target, 0, Color.YELLOW)

	await _import_first_tag(true)

	assert_array(_frame_colors(target)).is_equal([Color.YELLOW, Color.RED, Color.GREEN])
	assert_array(_tags(target)).is_equal([["walk", 2, 3]])
	target.undo_redo.undo()
	await Fixture.frames()
	assert_int(target.frames.size()).is_equal(1)
	assert_array(target.animation_tags).is_empty()


func test_fits_the_frames_to_a_project_of_another_size_and_layers() -> void:
	source.animation_tags.append(AnimationTag.new("walk", Color.ORANGE, 1, 1))
	target = Fixture.open(Vector2i(32, 48))
	_fill_frame(target, 0, Color.YELLOW)
	await Fixture.add_layer(target, PixelLayer.new(target), 1)

	await _import_first_tag(false)

	assert_int(target.layers.size()).is_equal(2)
	assert_int(target.frames[1].cels.size()).is_equal(2)
	assert_array(_frame_colors(target)).is_equal([Color.YELLOW, Color.RED])
	assert_object(target.size).is_equal(Vector2i(32, 48))


func test_brings_the_reference_layers_along() -> void:
	await Fixture.add_layer(source, Fixture.red_reference(source), 1)
	source.animation_tags.append(AnimationTag.new("all", Color.ORANGE, 1, 1))
	target = Fixture.open(Vector2i(64, 64))

	await _import_first_tag(false)

	assert_int(target.frames.size()).is_equal(2)
	assert_int(target.layers.size()).is_equal(2)
	var reference := target.layers[1] as ReferenceLayer
	assert_object(reference).is_not_null()
	assert_object(reference.image.get_size()).is_equal(Vector2i(32, 32))


func _import_first_tag(create_new_tags: bool) -> void:
	await Fixture.frames()
	var dialog = Global.control.find_child("ImportTagDialog", true, false)
	dialog.from_project = source
	dialog.frame = 0
	dialog.tag_id = 0
	dialog.create_new_tags = create_new_tags
	dialog.confirmed.emit()
	await Fixture.frames(6)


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


func _tags(project: Project) -> Array:
	var tags := []
	for tag in project.animation_tags:
		tags.append([tag.name, tag.from, tag.to])
	return tags
