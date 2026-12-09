class_name ReferenceLayer
extends BaseLayer
## A layer that shows an image to draw over or under, at its place in the layer stack.
## The image is only shown in the canvas. It is never drawn on, exported, merged or
## picked from, because the cels of this layer have no content of their own.
## The same image is shown in every frame.

const MIN_SCALE := 0.01
const MAX_SCALE := 64.0

## The image shown by the layer, in its original size.
var image: Image:
	set(value):
		image = value
		_canvas_image = null
## The position of the top-left corner of the image, in canvas pixels.
var image_position := Vector2i.ZERO:
	set(value):
		image_position = value
		_canvas_image = null
## How many canvas pixels each pixel of the image covers.
var image_scale := 1.0:
	set(value):
		image_scale = clampf(value, MIN_SCALE, MAX_SCALE)
		_canvas_image = null
## The image as it is shown in the canvas, made again only when something changes,
## so that changing frames does not resize the image each time.
var _canvas_image: Image


func _init(_project: Project, _name := "") -> void:
	super(_project, _name)
	opacity = 0.5


## Returns the scale that makes [param of_image] fit in the canvas, never above 100%.
func get_fit_scale(of_image: Image) -> float:
	var image_size := Vector2(of_image.get_size())
	var canvas_size := Vector2(project.size)
	return minf(1.0, minf(canvas_size.x / image_size.x, canvas_size.y / image_size.y))


## Returns the position that centers [param of_image] in the canvas at [param at_scale].
func get_centered_position(of_image: Image, at_scale: float) -> Vector2i:
	var image_size := Vector2(of_image.get_size())
	return Vector2i(((Vector2(project.size) - image_size * at_scale) / 2.0).floor())


## Returns the [member image_position] and [member image_scale] that keep the image over the
## same part of the art when the canvas is scaled by [param ratio]. The image keeps its
## proportions, so when the width and the height are scaled differently it takes the smaller
## ratio and stays centered over the same part of the art.
func get_placement_for_canvas_scale(ratio: Vector2) -> Dictionary:
	var new_scale := image_scale * minf(ratio.x, ratio.y)
	var image_size := Vector2.ZERO
	if is_instance_valid(image):
		image_size = Vector2(image.get_size())
	var center := (Vector2(image_position) + image_size * image_scale / 2.0) * ratio
	var new_position := Vector2i((center - image_size * new_scale / 2.0).round())
	return {"image_position": new_position, "image_scale": new_scale}


## Scales the image down so that it fits in the canvas, and centers it.
func fit_image_to_canvas() -> void:
	image_scale = get_fit_scale(image)
	image_position = get_centered_position(image, image_scale)


## Returns the image placed in a canvas-sized image, as the canvas shows it.
func get_canvas_image() -> Image:
	if is_instance_valid(_canvas_image) and _canvas_image.get_size() == project.size:
		return _canvas_image
	_canvas_image = project.new_empty_image()
	if not is_instance_valid(image) or image.is_empty():
		return _canvas_image
	# Only resize the part of the image that ends up inside the canvas.
	var placed := Rect2(image_position, Vector2(image.get_size()) * image_scale)
	var visible_rect := Rect2i(placed.intersection(Rect2(Vector2.ZERO, project.size)))
	if not visible_rect.has_area():
		return _canvas_image
	var source_rect := Rect2i(
		Vector2i(((Vector2(visible_rect.position) - placed.position) / image_scale).floor()),
		Vector2i((Vector2(visible_rect.size) / image_scale).ceil())
	)
	source_rect = source_rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if not source_rect.has_area():
		return _canvas_image
	var part := image.get_region(source_rect)
	part.convert(_canvas_image.get_format())
	var interpolation := Image.INTERPOLATE_NEAREST
	if image_scale < 1.0:
		interpolation = Image.INTERPOLATE_BILINEAR
	part.resize(visible_rect.size.x, visible_rect.size.y, interpolation)
	_canvas_image.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), visible_rect.position)
	return _canvas_image


# Overridden Methods:
func serialize() -> Dictionary:
	var data := super.serialize()
	data["type"] = get_layer_type()
	data["reference_position"] = image_position
	data["reference_scale"] = image_scale
	return data


func deserialize(dict: Dictionary) -> void:
	super.deserialize(dict)
	var saved_position = dict.get("reference_position", image_position)
	if typeof(saved_position) == TYPE_STRING:
		saved_position = str_to_var("Vector2i" + saved_position)
	image_position = saved_position
	image_scale = dict.get("reference_scale", image_scale)


func get_layer_type() -> int:
	return Global.LayerTypes.REFERENCE


func new_empty_cel() -> ReferenceCel:
	return ReferenceCel.new()


func get_default_name(number: int) -> String:
	return tr("Reference") + " %s" % text_server.format_number(str(number))
