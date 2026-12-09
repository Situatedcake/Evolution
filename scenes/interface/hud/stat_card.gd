
@tool
extends PanelContainer

@export var stat_title: String = "Population":
	set(new_value):
		stat_title = new_value
		_update_card()

@export var stat_value: String = "25":
	set(new_value):
		stat_value = new_value
		_update_card()

@export var stat_icon: Texture2D:
	set(new_value):
		stat_icon = new_value
		_update_card()

@export var icon_color: Color = Color("#62DFE5"):
	set(new_value):
		icon_color = new_value
		_update_card()


func _ready() -> void:
	_update_card()


func _update_card() -> void:
	if not is_node_ready():
		return

	$MarginContainer/Content/Information/Title.text = stat_title
	$MarginContainer/Content/Information/Value.text = stat_value
	$MarginContainer/Content/Icon.texture = stat_icon
	$MarginContainer/Content/Icon.self_modulate = icon_color


func set_value(new_value: String) -> void:
	stat_value = new_value
