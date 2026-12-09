extends Node2D

enum Mode { TIMELINE, SPRITESHEET }
var mode := Mode.TIMELINE
## Use this material only when the animation of the canvas preview is playing
## This way we optimize drawing when the frame being shown is the same as the main canvas
var animation_material := material as ShaderMaterial
var h_frames := 1
var v_frames := 1
var start_sprite_sheet_frame := 1
var end_sprite_sheet_frame := 1
var frame_index := 0:
	set(value):
		frame_index = value
		if mode == Mode.SPRITESHEET:
			return
		if frame_index == Global.current_project.current_frame:  # Animation not playing
			if material != Global.canvas.material:
				material = Global.canvas.material
		else:  # The animation of the canvas preview is playing
			if material != animation_material:
				material = animation_material

@onready var animation_timer := $AnimationTimer as Timer
@onready var transparent_checker = get_parent().get_node("TransparentChecker") as ColorRect


func _ready() -> void:
	Global.cel_switched.connect(_cel_switched)
	material = Global.canvas.material


func _draw() -> void:
	var project := Global.current_project
	match mode:
		Mode.TIMELINE:
			if frame_index >= project.frames.size():
				frame_index = project.current_frame
			if animation_timer.is_stopped():
				frame_index = project.current_frame
			var frame := project.frames[frame_index]
			animation_timer.wait_time = frame.get_duration_in_seconds(project.fps)
			# Placeholder so we can have a material here.
			var image_to_draw := project.empty_image_texture
			draw_texture(image_to_draw, Vector2.ZERO)
			if material == animation_material:
				# Only use a unique material if the animation of the canvas preview is playing
				# Otherwise showing a different frame than the main canvas is impossible
				_draw_layers()
		Mode.SPRITESHEET:
			var slices := _get_sheet_rects(project.size, h_frames, v_frames)
			# Limit start and end values.
			if end_sprite_sheet_frame > slices.size():
				end_sprite_sheet_frame = slices.size()
			if start_sprite_sheet_frame < 0:
				start_sprite_sheet_frame = 0
			if frame_index >= end_sprite_sheet_frame:
				frame_index = start_sprite_sheet_frame - 1
			var src_rect := slices[frame_index]
			var rect := Rect2(Vector2.ZERO, src_rect.size)
			# Placeholder so we can have a material here.
			var image_to_draw := project.empty_image_texture
			draw_texture_rect_region(image_to_draw, rect, src_rect)
			transparent_checker.fit_rect(rect)


func _draw_layers() -> void:
	var project := Global.current_project
	var frame := project.frames[frame_index]
	# Cels can have their own z-index, so the layers are ordered for the shown frame, and the
	# order of the current frame is restored afterwards.
	var previous_ordered_layers: Array[int] = project.ordered_layers
	project.order_layers(frame_index)
	var textures: Array[Image] = []
	# Nx4 texture, where N is the number of layers and the first row are the blend modes,
	# the second are the opacities, the third are the origins and the fourth are the
	# clipping mask booleans.
	var metadata_image := Image.create(project.layers.size(), 4, false, Image.FORMAT_R8)
	# Draw the layers of the shown frame as the canvas does.
	for i in project.layers.size():
		var layer := project.layers[project.ordered_layers[i]]
		var cel := frame.cels[layer.index]
		var cel_image := Image.new()
		Canvas.get_canvas_cel_image(cel, layer, cel_image, frame)
		textures.append(cel_image)
		# A layer that its group blends is already in the image of the group.
		var include := not layer.is_blended_by_ancestor()
		var references_slot := Canvas.get_references_slot(project, layer)
		if references_slot != -1:
			# As in the canvas, the group is drawn from that slot with its reference layers.
			include = false
			textures[references_slot] = Canvas.get_image_with_references(layer, frame)
			DrawingAlgos.set_layer_metadata_image(layer, cel, metadata_image, references_slot, true)
		DrawingAlgos.set_layer_metadata_image(layer, cel, metadata_image, i, include)
	project.ordered_layers = previous_ordered_layers
	var texture_array := Texture2DArray.new()
	texture_array.create_from_images(textures)
	material.set_shader_parameter("layers", texture_array)
	material.set_shader_parameter("metadata", ImageTexture.create_from_image(metadata_image))


func _on_AnimationTimer_timeout() -> void:
	match mode:
		Mode.TIMELINE:
			var project := Global.current_project
			var first_frame := 0
			var last_frame := project.frames.size() - 1

			if Global.play_only_tags:
				for tag in project.animation_tags:
					if project.current_frame + 1 >= tag.from && project.current_frame + 1 <= tag.to:
						first_frame = tag.from - 1
						last_frame = mini(project.frames.size() - 1, tag.to - 1)

			if frame_index < last_frame:
				frame_index += 1
			else:
				frame_index = first_frame
			var frame := project.frames[frame_index]
			animation_timer.wait_time = frame.get_duration_in_seconds(project.fps)

		Mode.SPRITESHEET:
			frame_index += 1
			animation_timer.wait_time = 1.0 / Global.current_project.fps
	animation_timer.set_one_shot(true)
	animation_timer.start()
	queue_redraw()


func _cel_switched() -> void:
	queue_redraw()


func _get_sheet_rects(sheet_size: Vector2i, horiz: int, vert: int) -> Array[Rect2]:
	var result: Array[Rect2] = []
	horiz = mini(horiz, sheet_size.x)
	vert = mini(vert, sheet_size.y)
	var frame_width := sheet_size.x / horiz
	var frame_height := sheet_size.y / vert
	for yy in range(vert):
		for xx in range(horiz):
			result.append(Rect2(frame_width * xx, frame_height * yy, frame_width, frame_height))
	return result
