
@tool
extends VBoxContainer

@export var stat_title: String = "Age":
	set(new_value):
		stat_title = new_value
		_update_row()

@export var stat_value: String = "3.7 min":
	set(new_value):
		stat_value = new_value
		_update_row()

@export var stat_icon: Texture2D:
	set(new_value):
		stat_icon = new_value
		_update_row()

@export var icon_color: Color = Color("#B5D9DD"):
	set(new_value):
		icon_color = new_value
		_update_row()

@export var show_separator: bool = true:
	set(new_value):
		show_separator = new_value
		_update_row()


func _ready() -> void:
	_update_row()


func _update_row() -> void:
	if not is_node_ready():
		return

	$Content/Title.text = stat_title
	$Content/Value.text = stat_value
	$Content/Icon.texture = stat_icon
	$Content/Icon.self_modulate = icon_color
	$Separator.visible = show_separator


func set_value(new_value: String) -> void:
	stat_value = new_value
