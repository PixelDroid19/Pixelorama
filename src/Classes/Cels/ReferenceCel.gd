class_name ReferenceCel
extends BaseCel
## The cel of a [ReferenceLayer]. It has no content of its own; the layer holds the image.


func _init(_opacity := 1.0) -> void:
	opacity = _opacity
	image_texture = ImageTexture.new()


func get_image() -> Image:
	return Global.current_project.new_empty_image()


func get_class_name() -> String:
	return "ReferenceCel"
