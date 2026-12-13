extends Control

signal resume_requested
signal settings_requested
signal leave_requested
signal exit_requested

const Glass := preload("res://scripts/ui/glass_panel.gd")


func _ready() -> void:
	theme = preload("res://assets/ui/themes/simulation_hud_theme.tres")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("#081c2cba")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 340
	center.add_child(panel)
	Glass.apply(panel)
	var margin := MarginContainer.new()
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)
	var heading := Label.new()
	heading.text = "EVOLUTION"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", Color("#62DFE5"))
	heading.add_theme_font_size_override("font_size", 25)
	layout.add_child(heading)
	var subtitle := Label.new()
	subtitle.text = "Simulation paused"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(subtitle)
	layout.add_child(HSeparator.new())
	for item: Array in [
		["Resume", resume_requested.emit], ["Settings", settings_requested.emit],
		["Main Menu", leave_requested.emit], ["Exit game", exit_requested.emit]
	]:
		var button := Button.new()
		button.text = item[0]
		button.custom_minimum_size.y = 48
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(item[1])
		layout.add_child(button)
	layout.add_child(HSeparator.new())
	var hint := Label.new()
	hint.text = "Esc — return to simulation"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(hint)
