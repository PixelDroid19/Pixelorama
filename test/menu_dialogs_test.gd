extends GdUnitTestSuite
## Every dialog of the top menus opens, and what an image effect changes goes away when it is
## undone.

const Fixture := preload("res://test/helpers/project_fixture.gd")

var project: Project


func before_test() -> void:
	await Fixture.prepare_window()
	project = Fixture.open(Vector2i(64, 64))
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0, 0, 32, 32), Color.RED)
	image.fill_rect(Rect2i(32, 0, 32, 32), Color(0.2, 0.6, 0.9))
	image.fill_rect(Rect2i(0, 32, 32, 16), Color.YELLOW)
	Fixture.fill_cel(project, 0, 0, image)
	await Fixture.frames()


func after_test() -> void:
	Fixture.close(project)


func test_every_menu_dialog_opens_and_effects_undo() -> void:
	var menus := Global.top_menu_container
	var original := Fixture.export_image(project).get_data()
	var opened := []
	for property in menus.get_property_list():
		var dialog = menus.get(property.name)
		if not (dialog is Object and dialog != null and "scene_path" in dialog):
			continue
		if "Backup" in dialog.scene_path:
			continue
		var dialog_name: String = dialog.scene_path.get_file()
		dialog.popup()
		await Fixture.frames(6)
		var window: Window = dialog.node
		assert_bool(window.visible).override_failure_message(dialog_name + " not shown").is_true()
		if window is ImageEffect:
			window.get_ok_button().pressed.emit()
			await Fixture.frames(4)
			if project.undo_redo.has_undo():
				project.undo_redo.undo()
				await Fixture.frames(2)
			var undone := Fixture.export_image(project).get_data() == original
			assert_bool(undone).override_failure_message(dialog_name + " not undone").is_true()
		window.hide()
		Global.dialog_open(false)
		await Fixture.frames(2)
		opened.append(dialog_name)
	assert_array(opened).contains(["ScaleImage.tscn", "HSVDialog.tscn", "PreferencesDialog.tscn"])
