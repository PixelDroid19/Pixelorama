extends GdUnitTestSuite
## A project saved as .pxo opens again with the same layers, frames and pixels.

const Fixture := preload("res://test/helpers/project_fixture.gd")
const SIZE := Vector2i(32, 32)

var project: Project
var opened: Project


func before_test() -> void:
	project = Fixture.open(SIZE)
	for i in 3:
		await Fixture.add_layer(project, PixelLayer.new(project, "L%d" % (i + 1)), i + 1)
	for i in 3:
		Global.animation_timeline.add_frame()
	await Fixture.frames()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for frame in project.frames.size():
		for layer in project.layers.size():
			var image := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
			for k in 20:
				var color := Color(rng.randf(), rng.randf(), rng.randf(), 1)
				image.set_pixel(rng.randi() % SIZE.x, rng.randi() % SIZE.y, color)
			Fixture.fill_cel(project, frame, layer, image)


func after_test() -> void:
	Fixture.close(opened)
	Fixture.close(project)


func test_saved_project_opens_with_same_content() -> void:
	var path := create_temp_dir("pxo").path_join("project.pxo")
	assert_bool(OpenSave.save_pxo_file(path, false, project)).is_true()
	OpenSave.open_pxo_file(path)
	await Fixture.frames()
	opened = Global.current_project
	assert_object(opened).is_not_same(project)
	assert_array(_layer_names(opened)).is_equal(_layer_names(project))
	assert_int(opened.frames.size()).is_equal(project.frames.size())
	for frame in project.frames.size():
		for layer in project.layers.size():
			var saved := project.frames[frame].cels[layer].get_image()
			var loaded := opened.frames[frame].cels[layer].get_image()
			(
				assert_bool(loaded.get_data() == saved.get_data())
				. override_failure_message("cel %d,%d changed" % [frame, layer])
				. is_true()
			)


func _layer_names(p: Project) -> Array:
	return p.layers.map(func(layer: BaseLayer) -> String: return layer.name)
