extends RefCounted
## Builds the projects that the suites work on in the ways the editor does, so that every test
## starts from a project of its own and leaves the others untouched.


## Opens a new project with one empty pixel layer and one frame, as the New Image dialog does.
static func open(size: Vector2i) -> Project:
	var project := Project.new([], "test", size)
	project.layers.append(PixelLayer.new(project))
	project.frames.append(project.new_empty_frame())
	Global.projects.append(project)
	Global.tabs.current_tab = Global.tabs.get_tab_count() - 1
	return project


static func close(project: Project) -> void:
	var index := Global.projects.find(project)
	if index != -1:
		Global.tabs.delete_tab(index)


static func frames(count := 3) -> void:
	for i in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


## Adds [param layer] at [param index] as one undoable action, as the timeline does.
static func add_layer(
	project: Project, layer: BaseLayer, index: int, parent: BaseLayer = null
) -> BaseLayer:
	layer.parent = parent
	var cels := []
	for frame in project.frames:
		cels.append(layer.new_empty_cel())
	project.undo_redo.create_action("Add Layer")
	project.undo_redo.add_do_method(project.add_layers.bind([layer], [index], [cels]))
	project.undo_redo.add_undo_method(project.remove_layers.bind([index]))
	project.undo_redo.add_do_method(project.change_cel.bind(-1, index))
	project.undo_redo.add_undo_method(project.change_cel.bind(-1, project.current_layer))
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	project.undo_redo.commit_action()
	await frames()
	return project.layers[index]


static func fill_cel(project: Project, frame: int, layer: int, image: Image) -> void:
	var cel := project.frames[frame].cels[layer]
	cel.blit_image_to_cel(image)
	if cel is CelTileMap:
		cel.update_tilemap()
	cel.update_texture()


static func rect_image(project: Project, rect: Rect2i, color: Color) -> Image:
	var image := Image.create(project.size.x, project.size.y, false, Image.FORMAT_RGBA8)
	image.fill_rect(rect, color)
	return image


## Returns the differences between what the canvas shows for the current frame and the images of
## its cels, and between every cel texture and its image. Empty when they all agree.
static func canvas_mismatches(project: Project) -> Array:
	var mismatches := []
	var frame := project.frames[project.current_frame]
	for layer_index in project.layers.size():
		var expected := Image.new()
		Canvas.get_canvas_cel_image(
			frame.cels[layer_index], project.layers[layer_index], expected, frame
		)
		var array_index := project.ordered_layers.find(layer_index)
		var shown := Global.canvas.layer_texture_array.get_layer_data(array_index)
		expected.convert(shown.get_format())
		if expected.get_size() != shown.get_size() or expected.get_data() != shown.get_data():
			mismatches.append("canvas shows another image for layer %d" % layer_index)
	for frame_index in project.frames.size():
		for layer_index in project.layers.size():
			var cel := project.frames[frame_index].cels[layer_index]
			if cel is not PixelCel:
				continue
			var texture_image := cel.image_texture.get_image()
			if texture_image == null or texture_image.get_data() != cel.get_image().get_data():
				mismatches.append("texture of cel %d,%d is stale" % [frame_index, layer_index])
	return mismatches
