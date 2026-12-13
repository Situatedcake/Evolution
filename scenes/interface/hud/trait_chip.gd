
@tool
extends PanelContainer

@export var trait_title: String = "Motile":
	set(new_value):
		trait_title = new_value
		_update_chip()

@export var trait_color: Color = Color("#62DFE5"):
	set(new_value):
		trait_color = new_value
		_update_chip()

@export var trait_icon: Texture2D:
	set(new_value):
		trait_icon = new_value
		_update_chip()

var chip_style: StyleBoxFlat


func _ready() -> void:
	var original_style := get_theme_stylebox("panel")

	if original_style is StyleBoxFlat:
		chip_style = original_style.duplicate() as StyleBoxFlat
	else:
		chip_style = StyleBoxFlat.new()
		chip_style.set_corner_radius_all(14)
		chip_style.set_border_width_all(1)

	add_theme_stylebox_override("panel", chip_style)

	_update_chip()


func _update_chip() -> void:
	if not is_node_ready():
		return

	var title: Label = $MarginContainer/Content/Title
	var icon: TextureRect = $MarginContainer/Content/Icon

	title.text = trait_title
	title.add_theme_color_override(
		"font_color", trait_color
	)

	icon.texture = trait_icon
	icon.self_modulate = trait_color
	icon.visible = trait_icon != null

	if chip_style != null:
		chip_style.bg_color = Color(
			trait_color.r,
			trait_color.g,
			trait_color.b,
			0.10
		)

		chip_style.border_color = Color(
			trait_color.r,
			trait_color.g,
			trait_color.b,
			0.55
		)
