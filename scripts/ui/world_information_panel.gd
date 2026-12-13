extends PanelContainer
class_name WorldInformationPanel

var environment_label: Label

func _ready() -> void:
	custom_minimum_size = Vector2(360.0, 170.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 5)
	margin.add_child(layout)
	var title := Label.new()
	title.text = "Environment"
	title.add_theme_color_override("font_color", Color("#62DFE5"))
	layout.add_child(title)
	environment_label = Label.new()
	environment_label.text = "Temperature —   Light —   Toxicity —"
	environment_label.add_theme_font_size_override("font_size", 14)
	layout.add_child(environment_label)
	var legend_title := Label.new()
	legend_title.text = "Food & Resources"
	legend_title.add_theme_color_override("font_color", Color("#62DFE5"))
	layout.add_child(legend_title)
	var legend := HFlowContainer.new()
	legend.add_theme_constant_override("h_separation", 10)
	legend.add_theme_constant_override("v_separation", 3)
	layout.add_child(legend)
	for id in FoodCatalog.IDS:
		var definition := FoodCatalog.get_definition(id)
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		legend.add_child(item)
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(10.0, 10.0)
		swatch.color = definition.visual_color
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(swatch)
		var label := Label.new()
		label.text = "food." + String(id)
		label.add_theme_font_size_override("font_size", 11)
		item.add_child(label)
	var controls := Label.new()
	controls.text = "WASD / arrows: pan  ·  wheel: zoom\nMiddle drag: pan  ·  left click: inspect"
	controls.name = "ControlHints"
	controls.add_theme_font_size_override("font_size", 11)
	var update_hints := func(): controls.visible = GameSettings.options.controls_hint
	GameSettings.settings_changed.connect(update_hints)
	tree_exiting.connect(func(): GameSettings.settings_changed.disconnect(update_hints))
	update_hints.call()
	layout.add_child(controls)


func update_sample(sample: Dictionary, point: Vector2) -> void:
	if environment_label == null:
		return
	environment_label.text = tr("At (%.0f, %.0f) wu  ·  %.1f °C\nLight %.0f%%  ·  Toxicity %.0f%%") % [
		point.x, point.y, float(sample.get("temperature", 0.0)),
		float(sample.get("light", 0.0)) * 100.0, float(sample.get("toxicity", 0.0)) * 100.0]