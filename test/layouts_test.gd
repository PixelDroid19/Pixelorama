extends GdUnitTestSuite
## Every layout the editor ships can be chosen and shows the canvas and the tools.


func test_every_layout_shows_the_canvas_and_the_tools() -> void:
	var menus := Global.top_menu_container
	var previous: int = menus.selected_layout
	var missing := []
	for index in Global.layouts.size():
		menus.set_layout(index)
		await get_tree().create_timer(0.4).timeout
		var shown := []
		for panel in Global.control.main_ui.get_tabs():
			if panel.is_visible_in_tree():
				shown.append(String(panel.name))
		for needed in ["Main Canvas", "Tools"]:
			if needed not in shown:
				missing.append("%s: %s" % [Global.layouts[index].resource_path.get_file(), needed])
	menus.set_layout(previous)
	await get_tree().create_timer(0.4).timeout
	assert_int(Global.layouts.size()).is_greater(1)
	assert_array(missing).is_empty()
