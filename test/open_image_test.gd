extends GdUnitTestSuite
## Opening an image: it takes the place of the empty project the editor starts with, and is
## offered for import when another project is open.

const Fixture := preload("res://test/helpers/project_fixture.gd")

var image: Image
var path: String
var project: Project


func before_test() -> void:
	await Fixture.prepare_window()
	image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	path = create_temp_dir("open_image").path_join("red16.png")
	image.save_png(path)


func after_test() -> void:
	for dialog in OpenSave.preview_dialogs.duplicate():
		dialog.hide()
	await Fixture.frames()
	Fixture.close(project)


func test_replaces_the_empty_start_project() -> void:
	var start := Fixture.open(Vector2i(Global.default_width, Global.default_height))
	# Only this project is open, as at start.
	while Global.projects.size() > 1:
		Global.tabs.delete_tab(1 if Global.projects[0] == start else 0)
	await Fixture.frames()

	OpenSave.handle_loading_image(path, image)
	await Fixture.frames(5)

	assert_int(Global.projects.size()).is_equal(1)
	assert_object(Global.current_project.size).is_equal(Vector2i(16, 16))
	assert_array(OpenSave.preview_dialogs).is_empty()
	# The image's project stays open as the start project of the next tests.


func test_offers_import_into_another_project() -> void:
	project = Fixture.open(Vector2i(128, 64))
	await Fixture.frames()
	var open_projects := Global.projects.size()

	OpenSave.handle_loading_image(path, image)
	await Fixture.frames(5)

	assert_int(Global.projects.size()).is_equal(open_projects)
	assert_object(Global.current_project).is_same(project)
	assert_int(OpenSave.preview_dialogs.size()).is_equal(1)
