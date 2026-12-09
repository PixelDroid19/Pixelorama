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
		# A layer blended by its group is drawn through the group's image, which is compared too;
		# its own slot is not drawn, and changing the group's mode refreshes every slot.
		if project.layers[layer_index].is_blended_by_ancestor():
			continue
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


## Gets the editor ready for tests that look at the window or send input to it: the window has the
## size of a desktop window, the dialogs of the first start are closed and nothing is paused.
static func prepare_window() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.size = Vector2i(1600, 900)
	for window: Window in Global.control.find_children("*", "Window", true, false):
		if window.visible:
			window.hide()
	Global.dialog_open(false)
	Global.pause_when_unfocused = false
	tree.paused = false
	await frames()


static func redraw_canvas() -> void:
	Global.canvas.update_all_layers = true
	Global.canvas.queue_redraw()
	await frames(4)


## The image of a frame as it is exported.
static func export_image(project: Project, frame := -1) -> Image:
	if frame == -1:
		frame = project.current_frame
	var image := Image.create(project.size.x, project.size.y, false, Image.FORMAT_RGBA8)
	DrawingAlgos.blend_layers(image, project.frames[frame], Vector2i.ZERO, project)
	return image


## A reference layer that shows a red 32x32 square at (16, 16).
static func red_reference(project: Project) -> ReferenceLayer:
	var red := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	red.fill(Color.RED)
	var layer := ReferenceLayer.new(project, "ref")
	layer.image = red
	layer.image_scale = 1.0
	layer.image_position = Vector2i(16, 16)
	return layer


## Converts a pixel position of the canvas to a position in the window.
static func canvas_to_window(point: Vector2) -> Vector2:
	var viewport := Global.canvas.get_viewport() as SubViewport
	var container := viewport.get_parent() as SubViewportContainer
	var in_viewport: Vector2 = Global.canvas.get_global_transform_with_canvas() * point
	var in_root := (
		container.get_global_transform_with_canvas() * (in_viewport / container.stretch_shrink)
	)
	return (Engine.get_main_loop() as SceneTree).root.get_final_transform() * in_root


## Returns the colours that the window shows at the canvas pixels [param points].
static func screen_colors(points: Array) -> Array:
	await frames(8)
	var shot := (Engine.get_main_loop() as SceneTree).root.get_texture().get_image()
	return points.map(
		func(point: Vector2) -> Color: return shot.get_pixelv(Vector2i(canvas_to_window(point)))
	)


static func color_text(color: Color) -> String:
	return "(%.2f, %.2f, %.2f, %.2f)" % [color.r, color.g, color.b, color.a]


static func colors_text(colors: Array) -> Array:
	return colors.map(color_text)
