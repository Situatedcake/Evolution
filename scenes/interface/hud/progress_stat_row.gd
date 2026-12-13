
@tool
extends VBoxContainer

@export var stat_title: String = "Energy":
	set(new_value):
		stat_title = new_value
		_update_row()

@export var stat_icon: Texture2D:
	set(new_value):
		stat_icon = new_value
		_update_row()

@export var icon_color: Color = Color("#B5D9DD"):
	set(new_value):
		icon_color = new_value
		_update_row()

@export var bar_color: Color = Color("#78D99A"):
	set(new_value):
		bar_color = new_value
		_update_row()

@export var current_value: float = 78.0:
	set(new_value):
		current_value = new_value
		_update_row()

@export var maximum_value: float = 100.0:
	set(new_value):
		maximum_value = maxf(new_value, 0.001)
		_update_row()

@export var show_value: bool = true:
	set(new_value):
		show_value = new_value
		_update_row()

@export var show_separator: bool = true:
	set(new_value):
		show_separator = new_value
		_update_row()
		
@export var bar_width: float = 180.0:
	set(new_value):
		bar_width = maxf(new_value, 0.0)
		_update_row()

var progress_tween: Tween
var fill_style: StyleBoxFlat


func _ready() -> void:
	var progress_bar: ProgressBar = $Content/ProgressBar
	var original_style := progress_bar.get_theme_stylebox("fill")

	if original_style is StyleBoxFlat:
		fill_style = original_style.duplicate() as StyleBoxFlat
	else:
		fill_style = StyleBoxFlat.new()

	progress_bar.add_theme_stylebox_override(
		"fill", fill_style
	)

	_update_row()


func _update_row() -> void:
	if not is_node_ready():
		return

	var progress_bar: ProgressBar = $Content/ProgressBar
	progress_bar.custom_minimum_size.x = bar_width

	$Content/Title.text = stat_title
	$Content/Icon.texture = stat_icon
	$Content/Icon.self_modulate = icon_color

	$Content/Value.visible = show_value
	$Separator.visible = show_separator

	if fill_style != null:
		fill_style.bg_color = bar_color
		fill_style.shadow_color = Color(
			bar_color.r,
			bar_color.g,
			bar_color.b,
			0.2
		)

	$Content/Value.text = "%d / %d" % [
		roundi(current_value),
		roundi(maximum_value)
	]

	var target := clampf(
		current_value / maximum_value * 100.0,
		0.0,
		100.0
	)

	if Engine.is_editor_hint():
		progress_bar.value = target
		return

	if is_equal_approx(progress_bar.value, target):
		if progress_tween and progress_tween.is_valid():
			progress_tween.kill()
		progress_bar.value = target
		return

	if progress_tween and progress_tween.is_valid():
		progress_tween.kill()

	progress_tween = create_tween()
	progress_tween.set_trans(Tween.TRANS_CUBIC)
	progress_tween.set_ease(Tween.EASE_OUT)
	progress_tween.set_pause_mode(
		Tween.TWEEN_PAUSE_PROCESS
	)

	progress_tween.tween_property(
		progress_bar,
		"value",
		target,
		0.18
	)


func set_values(value: float, maximum: float) -> void:
	maximum_value = maximum
	current_value = value
