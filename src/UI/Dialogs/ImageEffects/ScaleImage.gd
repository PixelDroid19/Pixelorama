extends ConfirmationDialog

var aspect_ratio := 1.0

@onready var width_value: SpinBox = find_child("WidthValue")
@onready var height_value: SpinBox = find_child("HeightValue")
@onready var width_value_perc: SpinBox = find_child("WidthValuePerc")
@onready var height_value_perc: SpinBox = find_child("HeightValuePerc")
@onready var interpolation_type: OptionButton = find_child("InterpolationType")
@onready var ratio_box: BaseButton = find_child("AspectRatioButton")


func _ready() -> void:
	interpolation_type.add_item("Nearest", Image.INTERPOLATE_NEAREST)
	interpolation_type.add_item("Bilinear", Image.INTERPOLATE_BILINEAR)
	interpolation_type.add_item("Cubic", Image.INTERPOLATE_CUBIC)
	interpolation_type.add_item("Trilinear", Image.INTERPOLATE_TRILINEAR)
	interpolation_type.add_item("Lanczos", Image.INTERPOLATE_LANCZOS)
	interpolation_type.add_item("Scale3X", DrawingAlgos.Interpolation.SCALE3X)
	interpolation_type.add_item("cleanEdge", DrawingAlgos.Interpolation.CLEANEDGE)
	interpolation_type.add_item("OmniScale", DrawingAlgos.Interpolation.OMNISCALE)
	for percent_spin_box: SpinBox in [width_value_perc, height_value_perc]:
		var line_edit := percent_spin_box.get_line_edit()
		line_edit.gui_input.connect(_on_percent_line_edit_gui_input.bind(line_edit))
		line_edit.editing_toggled.connect(_on_percent_line_edit_editing_toggled.bind(line_edit))


## Since Godot 4.8, SpinBox no longer ignores its suffix when it evaluates typed text,
## so a typed "50 %" is read as an incomplete modulo expression and rejected.
func _remove_typed_percent_sign(line_edit: LineEdit) -> void:
	line_edit.text = line_edit.text.strip_edges().trim_suffix("%")


func _on_percent_line_edit_gui_input(event: InputEvent, line_edit: LineEdit) -> void:
	if event.is_action_pressed("ui_text_submit"):
		_remove_typed_percent_sign(line_edit)


func _on_percent_line_edit_editing_toggled(toggled_on: bool, line_edit: LineEdit) -> void:
	if not toggled_on:
		_remove_typed_percent_sign(line_edit)


func _on_ScaleImage_about_to_show() -> void:
	Global.transform_content_confirmed.emit()
	aspect_ratio = float(Global.current_project.size.x) / float(Global.current_project.size.y)
	width_value.value = Global.current_project.size.x
	height_value.value = Global.current_project.size.y
	width_value_perc.value = 100
	height_value_perc.value = 100


func _on_ScaleImage_confirmed() -> void:
	var width: int = width_value.value
	var height: int = height_value.value
	var interpolation: int = interpolation_type.selected
	DrawingAlgos.scale_project(width, height, interpolation)


func _on_visibility_changed() -> void:
	Global.dialog_open(false)


func _on_WidthValue_value_changed(value: float) -> void:
	if ratio_box.button_pressed:
		height_value.value = width_value.value / aspect_ratio
	width_value_perc.value = (value * 100) / Global.current_project.size.x


func _on_HeightValue_value_changed(value: float) -> void:
	if ratio_box.button_pressed:
		width_value.value = height_value.value * aspect_ratio
	height_value_perc.value = (value * 100) / Global.current_project.size.y


func _on_WidthValuePerc_value_changed(value: float) -> void:
	width_value.value = (Global.current_project.size.x * value) / 100


func _on_HeightValuePerc_value_changed(value: float) -> void:
	height_value.value = (Global.current_project.size.y * value) / 100


func _on_AspectRatioButton_toggled(button_pressed: bool) -> void:
	if button_pressed:
		aspect_ratio = width_value.value / height_value.value
