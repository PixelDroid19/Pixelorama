extends VBoxContainer
## A panel that shows an image next to the canvas, to look at it and to pick colors from it.
## The image is not part of the project and is never exported.

const ZOOM_STEP := 1.25
const MIN_ZOOM := 0.02
const MAX_ZOOM := 64.0

var image: Image
var texture: ImageTexture
var zoom := 1.0
## Position of the top-left corner of the image inside the view.
var image_position := Vector2.ZERO
var _is_panning := false
var _picking_button := MOUSE_BUTTON_NONE
## While true, the image is fitted again whenever the panel changes size, e.g. when it is
## shown for the first time after being hidden at startup. Zooming or panning turns it off.
var _keeps_fitting := false

@onready var view: Control = %View
@onready var hint_label: Label = %HintLabel
@onready var open_dialog: FileDialog = %OpenDialog


func _ready() -> void:
	open_dialog.use_native_dialog = Global.use_native_file_dialogs
	var filters := PackedStringArray()
	for image_type in Global.SUPPORTED_IMAGE_TYPES:
		filters.append("*." + image_type)
	open_dialog.filters = filters
	view.draw.connect(_on_view_draw)
	view.gui_input.connect(_on_view_gui_input)
	view.resized.connect(_fit_if_kept)
	view.visibility_changed.connect(_fit_if_kept)
	var path: String = Global.config_cache.get_value("reference_viewer", "image_path", "")
	if not path.is_empty() and FileAccess.file_exists(path):
		load_image.call_deferred(path)


func load_image(path: String) -> void:
	var new_image := Image.new()
	var err := new_image.load(path)
	if err != OK:
		Global.popup_error(tr("Can't load file '%s'.\nError code: %s") % [path, str(err)])
		return
	new_image.convert(Image.FORMAT_RGBA8)
	image = new_image
	texture = ImageTexture.create_from_image(image)
	hint_label.visible = false
	Global.config_cache.set_value("reference_viewer", "image_path", path)
	fit_image()


func fit_image() -> void:
	if not is_instance_valid(texture):
		return
	_keeps_fitting = true
	if not view.is_visible_in_tree() or not view.get_rect().has_area():
		return
	var image_size := Vector2(image.get_size())
	zoom = clampf(minf(view.size.x / image_size.x, view.size.y / image_size.y), MIN_ZOOM, MAX_ZOOM)
	image_position = ((view.size - image_size * zoom) / 2.0).floor()
	view.queue_redraw()


## Returns the pixel of the image under [param view_position], or [code](-1, -1)[/code].
func get_image_pixel(view_position: Vector2) -> Vector2i:
	if not is_instance_valid(image):
		return Vector2i(-1, -1)
	var pixel := Vector2i(((view_position - image_position) / zoom).floor())
	if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel):
		return Vector2i(-1, -1)
	return pixel


func _fit_if_kept() -> void:
	if _keeps_fitting:
		fit_image()


func _on_view_draw() -> void:
	if not is_instance_valid(texture):
		return
	# Show the pixels sharply when zoomed in, and smoothly when zoomed out.
	if zoom >= 1.0:
		view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view.draw_texture_rect(texture, Rect2(image_position, Vector2(image.get_size()) * zoom), false)


func _on_view_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		if _is_panning:
			_keeps_fitting = false
			image_position += event.relative
			view.queue_redraw()
		elif _picking_button != MOUSE_BUTTON_NONE:
			_pick_color(event.position, _picking_button)
	elif event is InputEventMagnifyGesture:
		_zoom_at(event.position, zoom * event.factor)
	elif event is InputEventPanGesture:
		_keeps_fitting = false
		image_position -= event.delta * 10.0
		view.queue_redraw()
	else:
		return
	view.accept_event()


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				_zoom_at(event.position, zoom * ZOOM_STEP)
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				_zoom_at(event.position, zoom / ZOOM_STEP)
		MOUSE_BUTTON_MIDDLE:
			_is_panning = event.pressed
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_picking_button = event.button_index
				_pick_color(event.position, event.button_index)
			elif event.button_index == _picking_button:
				_picking_button = MOUSE_BUTTON_NONE


func _zoom_at(view_position: Vector2, new_zoom: float) -> void:
	if not is_instance_valid(texture):
		return
	_keeps_fitting = false
	new_zoom = clampf(new_zoom, MIN_ZOOM, MAX_ZOOM)
	# Keep the image pixel under the cursor in place.
	image_position = view_position - (view_position - image_position) * (new_zoom / zoom)
	zoom = new_zoom
	view.queue_redraw()


func _pick_color(view_position: Vector2, button: MouseButton) -> void:
	var pixel := get_image_pixel(view_position)
	if pixel == Vector2i(-1, -1):
		return
	Tools.assign_color(image.get_pixelv(pixel), button)


func _on_open_button_pressed() -> void:
	open_dialog.popup_centered_clamped()
	Global.dialog_open(true, true)


func _on_open_dialog_visibility_changed() -> void:
	if not open_dialog.visible:
		Global.dialog_open(false, true)
