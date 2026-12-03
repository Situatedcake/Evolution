
class_name TraitRow
extends VBoxContainer


signal change_requested(trait_id: String, amount: int)
signal trait_hovered(trait_id: String)


const SEGMENT_COUNT: int = 10

@export_group("Appearance")
@export var active_color: Color = Color("#80F2DF")
@export var inactive_color: Color = Color("#FFFFFF1A")
@export var segment_height: float = 18.0
@export var segment_corner_radius: int = 2

@export_group("Click Feedback")
@export var pulse_enabled: bool = true
@export var pulse_duration: float = 0.38
@export var pulse_radius: float = 30.0
@export var pulse_color: Color = Color("#80F2DF")

@export_group("Segment Animation")
@export var fill_duration: float = 0.22


@onready var trait_name: Label = $Header/TraitName
@onready var trait_value: Label = $Header/TraitValue

@onready var decrease_button: Button = (
	$Controls/DecreaseButton
)

@onready var increase_button: Button = (
	$Controls/IncreaseButton
)

@onready var segments_container: HBoxContainer = (
	$Controls/Segments
)


var trait_id: String = ""
var current_value: int = 1

var segments: Array[Panel] = []

var segment_fills: Array[Panel] = []
var segment_tweens: Dictionary = {}

var active_style: StyleBoxFlat
var inactive_style: StyleBoxFlat


func _ready() -> void:
	create_styles()
	create_segments()
	connect_signals()
	update_display()


func create_styles() -> void:
	active_style = StyleBoxFlat.new()
	active_style.bg_color = active_color
	active_style.set_corner_radius_all(
		segment_corner_radius
	)

	inactive_style = StyleBoxFlat.new()
	inactive_style.bg_color = inactive_color
	inactive_style.set_corner_radius_all(
		segment_corner_radius
	)



func create_segments() -> void:
	for i in range(SEGMENT_COUNT):
		var segment := Panel.new()

		segment.name = "Segment%d" % (i + 1)

		segment.custom_minimum_size = Vector2(
			0.0,
			segment_height
		)

		segment.size_flags_horizontal = (
			Control.SIZE_EXPAND_FILL
		)

		segment.mouse_filter = (
			Control.MOUSE_FILTER_IGNORE
		)

		segment.add_theme_stylebox_override(
			"panel",
			inactive_style
		)

		segments_container.add_child(segment)
		segments.append(segment)

		# Создаём анимируемый слой заполнения.
		var fill := Panel.new()

		fill.name = "Fill"

		fill.mouse_filter = (
			Control.MOUSE_FILTER_IGNORE
		)

		fill.add_theme_stylebox_override(
			"panel",
			active_style
		)

		segment.add_child(fill)

		fill.set_anchors_and_offsets_preset(
			Control.PRESET_FULL_RECT
		)

		fill.scale = Vector2(
			1.0 if i < current_value else 0.0,
			1.0
		)

		segment_fills.append(fill)



func connect_signals() -> void:
	decrease_button.pressed.connect(
		_on_decrease_pressed
	)

	increase_button.pressed.connect(
		_on_increase_pressed
	)

	mouse_entered.connect(_on_trait_hovered)

	$Header.mouse_entered.connect(
		_on_trait_hovered
	)

	$Controls.mouse_entered.connect(
		_on_trait_hovered
	)

	decrease_button.mouse_entered.connect(
		_on_trait_hovered
	)

	increase_button.mouse_entered.connect(
		_on_trait_hovered
	)

	decrease_button.focus_entered.connect(
		_on_trait_hovered
	)

	increase_button.focus_entered.connect(
		_on_trait_hovered
	)


func setup(
	id: String,
	display_name: String
) -> void:
	trait_id = id
	trait_name.text = display_name



func set_value(
	value: int,
	available_points: int
) -> void:
	var new_value := clampi(
		value,
		1,
		SEGMENT_COUNT
	)

	var value_changed := (
		current_value != new_value
	)

	current_value = new_value

	decrease_button.disabled = (
		current_value <= 1
	)

	increase_button.disabled = (
		current_value >= SEGMENT_COUNT
		or available_points <= 0
	)

	if value_changed:
		update_display()


	decrease_button.disabled = (
		current_value <= 1
	)

	increase_button.disabled = (
		current_value >= SEGMENT_COUNT
		or available_points <= 0
	)

	update_display()


func update_display() -> void:
	trait_value.text = "%d / %d" % [
		current_value,
		SEGMENT_COUNT
	]

	for i in range(segment_fills.size()):
		animate_segment(
			i,
			i < current_value
		)


func _on_decrease_pressed() -> void:
	play_click_feedback(decrease_button)
	change_requested.emit(trait_id, -1)


func _on_increase_pressed() -> void:
	play_click_feedback(increase_button)
	change_requested.emit(trait_id, 1)


func _on_trait_hovered() -> void:
	trait_hovered.emit(trait_id)


func play_click_feedback(button: Button) -> void:
	if not pulse_enabled:
		return

	var pulse := RadialPulse.new()

	pulse.pulse_color = pulse_color
	pulse.duration = pulse_duration
	pulse.end_radius = pulse_radius

	button.add_child(pulse)

	pulse.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)


func animate_segment(
	index: int,
	is_active: bool
) -> void:
	var fill: Panel = segment_fills[index]

	var target_scale := (
		1.0 if is_active else 0.0
	)

	# Останавливаем предыдущую анимацию.
	if segment_tweens.has(index):
		var previous: Tween = segment_tweens[index]

		if previous.is_valid():
			previous.kill()

		segment_tweens.erase(index)

	if is_equal_approx(fill.scale.x, target_scale):
		return

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)

	tween.tween_property(
		fill,
		"scale:x",
		target_scale,
		fill_duration
	)

	segment_tweens[index] = tween
