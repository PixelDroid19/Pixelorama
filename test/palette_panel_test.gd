extends GdUnitTestSuite
## The palette swatches grow to fill the panel while its expand buttons are on, and go back to their
## size when they are off.

const Fixture := preload("res://test/helpers/project_fixture.gd")
const PalettePanelScene := preload("res://src/Palette/PalettePanel.tscn")
const PALETTE_NAME := "expand test"

var previous_palette: String


func before_test() -> void:
	previous_palette = Palettes.current_palette.name
	Palettes.create_new_palette(
		Palettes.NewPalettePresetType.EMPTY, PALETTE_NAME, "", 4, 2, false, 0, true
	)
	await Fixture.frames()
	Palettes.select_palette(PALETTE_NAME)
	await Fixture.frames()


func after_test() -> void:
	Palettes.select_palette(previous_palette)


func test_expand_buttons_grow_the_swatches() -> void:
	var holder: Control = auto_free(Control.new())
	holder.position = Vector2(20, 20)
	holder.size = Vector2(500, 600)
	Global.control.add_child(holder)
	var panel: Control = PalettePanelScene.instantiate()
	holder.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _layout()
	var grid = panel.find_child("PaletteGrid", true, false)
	var vertical: BaseButton = panel.find_child("ExpandSwatchesV", true, false)
	var horizontal: BaseButton = panel.find_child("ExpandSwatchesH", true, false)
	var start: Vector2 = grid.swatches[0].size

	vertical.button_pressed = true
	await _layout()
	var tall: Vector2 = grid.swatches[0].size
	horizontal.button_pressed = true
	await _layout()
	var large: Vector2 = grid.swatches[0].size
	vertical.button_pressed = false
	horizontal.button_pressed = false
	await _layout()

	assert_float(tall.x).is_equal(start.x)
	assert_float(tall.y).is_greater(start.y)
	assert_float(large.x).is_greater(start.x)
	assert_float(large.y).is_greater(start.y)
	assert_vector(grid.swatches[0].size).is_equal(start)


func _layout() -> void:
	await get_tree().create_timer(0.3).timeout
