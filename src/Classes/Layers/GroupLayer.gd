class_name GroupLayer
extends BaseLayer
## A class for group layer properties

var expanded := true
var _group_cache: Dictionary
var _cache_texture_data: Array[PackedByteArray]
var _blend_generator := ShaderImageEffect.new()


func _init(_project: Project, _name := "") -> void:
	super(_project, _name)
	blend_mode = BlendModes.PASS_THROUGH


## Blends all of the images of children layer of the group layer into a single image.
## Blends the children of the group. Reference layers are only included when
## [param show_references] is [code]true[/code], which only the canvas does.
func blend_children(
	frame: Frame, animate_params := true, apply_effects := true, show_references := false
) -> Image:
	var image := ImageExtended.create_custom(
		project.size.x, project.size.y, false, project.get_image_format(), project.is_indexed()
	)
	var children := get_children(false)
	if children.size() <= 0:
		return image
	var textures: Array[Image] = []
	_cache_texture_data.clear()
	var metadata_image := Image.create(children.size(), 4, false, Image.FORMAT_R8)
	# Corresponding to the index of texture in textures. This is not the layer index
	var current_metadata_index := 0
	for i in children.size():
		var layer := children[i]
		if layer is GroupLayer:
			current_metadata_index = _blend_child_group(
				image,
				layer,
				frame,
				textures,
				metadata_image,
				current_metadata_index,
				animate_params,
				apply_effects,
				show_references
			)
			# NOTE: incrementation of current_metadata_index is done internally in
			# _blend_child_group(), so we don't have to use current_metadata_index += 1 here
		else:
			_include_child_in_blending(
				image,
				layer,
				frame,
				textures,
				metadata_image,
				current_metadata_index,
				animate_params,
				apply_effects,
				show_references
			)
			current_metadata_index += 1

	if DisplayServer.get_name() != "headless" and textures.size() > 0:
		var texture_array := Texture2DArray.new()
		texture_array.create_from_images(textures)
		var blend_params := {
			"layers": texture_array,
			"metadata": ImageTexture.create_from_image(metadata_image),
		}
		var c_key := [_cache_texture_data, metadata_image.get_data()]
		if _group_cache.has(c_key):
			# Don't waste time re-generating for groups that have remained unchanged
			var cache_image := Image.create_from_data(
				project.size.x,
				project.size.y,
				false,
				project.get_image_format(),
				_group_cache[c_key]
			)
			image.blit_rect(
				cache_image, Rect2i(Vector2i.ZERO, cache_image.get_size()), Vector2i.ZERO
			)
		else:
			_group_cache.clear()
			_blend_generator.generate_image(
				image, DrawingAlgos.blend_layers_shader, blend_params, project.size, true, false
			)
			_group_cache[c_key] = image.get_data()
		if apply_effects:
			image = display_effects(frame.cels[index], animate_params, image)
	return image


func _include_child_in_blending(
	image: ImageExtended,
	layer: BaseLayer,
	frame: Frame,
	textures: Array[Image],
	metadata_image: Image,
	i: int,
	animate_params: bool,
	apply_effects: bool,
	show_references: bool
) -> void:
	var cel := frame.cels[layer.index]
	if DisplayServer.get_name() == "headless":
		DrawingAlgos.blend_layers_headless(image, project, layer, cel, Vector2i.ZERO)
	else:
		var cel_image: Image
		if show_references and layer is ReferenceLayer:
			cel_image = (layer as ReferenceLayer).get_canvas_image()
		elif apply_effects:
			cel_image = layer.display_effects(cel, animate_params)
			if layer.use_cel_image_for_effects:
				cel_image = project.crop_image_to_project_size(cel_image, cel.offset)
		else:
			cel_image = project.crop_image_to_project_size(cel.get_image(), cel.offset)
		textures.append(cel_image)
		_cache_texture_data.append(cel_image.get_data())
		DrawingAlgos.set_layer_metadata_image(layer, cel, metadata_image, i, true, animate_params)


## Include a child group in the blending process.
## If the child group is set to pass through mode, loop through its children
## and include them as separate images, instead of blending them all together.
## Gets called recursively if the child group has children groups of its own,
## and they are also set to pass through mode.
func _blend_child_group(
	image: ImageExtended,
	layer: BaseLayer,
	frame: Frame,
	textures: Array[Image],
	metadata_image: Image,
	i: int,
	animate_params: bool,
	apply_effects: bool,
	show_references: bool
) -> int:
	var new_i := i
	var blend_rect := Rect2i(Vector2i.ZERO, project.size)
	var cel := frame.cels[layer.index]
	if layer.blend_mode == BlendModes.PASS_THROUGH:
		var children := layer.get_children(false)
		for j in children.size():
			var child := children[j]
			if child is GroupLayer:
				new_i = _blend_child_group(
					image,
					child,
					frame,
					textures,
					metadata_image,
					new_i,
					animate_params,
					apply_effects,
					show_references
				)
			else:
				metadata_image.crop(metadata_image.get_width() + 1, metadata_image.get_height())
				_include_child_in_blending(
					image,
					child,
					frame,
					textures,
					metadata_image,
					new_i,
					animate_params,
					apply_effects,
					show_references
				)
				new_i += 1
		if layer.needs_image_for_clipping():
			# Not drawn, only clipped to by the clipping mask above the group.
			metadata_image.crop(metadata_image.get_width() + 1, metadata_image.get_height())
			var clipping_base := (layer as GroupLayer).blend_children(
				frame, animate_params, apply_effects
			)
			textures.append(clipping_base)
			_cache_texture_data.append(clipping_base.get_data())
			DrawingAlgos.set_layer_metadata_image(
				layer, cel, metadata_image, new_i, true, animate_params
			)
			new_i += 1
	else:
		var blended_children := (layer as GroupLayer).blend_children(
			frame, true, true, show_references
		)
		if DisplayServer.get_name() == "headless":
			image.blend_rect(blended_children, blend_rect, Vector2i.ZERO)
		else:
			textures.append(blended_children)
			_cache_texture_data.append(blended_children.get_data())
			DrawingAlgos.set_layer_metadata_image(
				layer, cel, metadata_image, i, true, animate_params
			)
			if show_references and layer.needs_image_without_references():
				# Not drawn, only clipped to by the clipping mask above the group, which clips to
				# the art and not to the reference layers, as in the export.
				new_i += 1
				metadata_image.crop(metadata_image.get_width() + 1, metadata_image.get_height())
				var clipping_base := (layer as GroupLayer).blend_children(frame, true, true)
				textures.append(clipping_base)
				_cache_texture_data.append(clipping_base.get_data())
				DrawingAlgos.set_layer_metadata_image(
					layer, cel, metadata_image, new_i, true, animate_params
				)
				metadata_image.set_pixel(new_i, 1, Color())  # No opacity, so it is not drawn.
		new_i += 1
	return new_i


# Overridden Methods:


func serialize() -> Dictionary:
	var data := super.serialize()
	data["type"] = get_layer_type()
	data["expanded"] = expanded
	return data


func deserialize(dict: Dictionary) -> void:
	super.deserialize(dict)
	expanded = dict.expanded


func get_layer_type() -> int:
	return Global.LayerTypes.GROUP


func new_empty_cel() -> BaseCel:
	return GroupCel.new()


func get_default_name(number: int) -> String:
	return tr("Group") + " %s" % number


func accepts_child(_layer: BaseLayer) -> bool:
	return true


func is_blender() -> bool:
	return blend_mode != BlendModes.PASS_THROUGH


## Returns [code]true[/code] when the group is in pass through mode and the next layer above it
## in its parent, leaving reference layers aside, is a clipping mask. Such a group draws its
## children one by one and has no image of its own, so its children are only blended into one
## for the clipping mask to clip to.
func needs_image_for_clipping() -> bool:
	return not is_blender() and _is_clipped_to()


## Returns [code]true[/code] when the group blends its children, a visible reference layer is
## among them, and the next layer above it is a clipping mask. As in the export, that mask clips to
## the art of the group, so it gets the image of the group without the references to clip to.
func needs_image_without_references() -> bool:
	return is_blender() and _has_visible_reference_layers() and _is_clipped_to()


## Returns [code]true[/code] when the next layer above the group in its parent, leaving reference
## layers aside, is a clipping mask.
func _is_clipped_to() -> bool:
	for i in range(index + 1, project.layers.size()):
		var layer := project.layers[i]
		if layer == parent:
			return false
		if layer.parent != parent or layer is ReferenceLayer:
			continue
		return layer.clipping_mask
	return false


func _has_visible_reference_layers() -> bool:
	for child in get_children(true):
		if child is ReferenceLayer and child.is_visible_in_hierarchy():
			return true
	return false
