
class_name ButtonFeedback
extends Button


@export_group("Hover")
@export var hover_enabled: bool = true
@export var hover_scale: float = 1.05
@export var hover_color: Color = Color("#80F2DF")
@export var normal_color: Color = Color("#F4FFFF")
@export var hover_duration: float = 0.18

@export_group("Press")
@export var press_enabled: bool = true
@export var press_scale: float = 0.94
@export var press_duration: float = 0.08

@export_group("Radial Pulse")
@export var pulse_enabled: bool = true
@export var pulse_radius: float = 32.0
@export var pulse_duration: float = 0.42
@export var pulse_color: Color = Color("#80F2DF")
@export var pulse_opacity: float = 0.3


var animation_tween: Tween
var pointer_hovered: bool = false


func _ready() -> void:
	self_modulate = normal_color

	update_pivot()

	resized.connect(update_pivot)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	pressed.connect(_on_pressed)


func update_pivot() -> void:
	pivot_offset = size / 2.0


func animate_button(
	target_scale: float,
	target_color: Color,
	duration: float
) -> void:

	if animation_tween != null:
		if animation_tween.is_valid():
			animation_tween.kill()

	animation_tween = create_tween()

	animation_tween.set_parallel(true)
	animation_tween.set_trans(Tween.TRANS_CUBIC)
	animation_tween.set_ease(Tween.EASE_OUT)

	animation_tween.tween_property(
		self,
		"scale",
		Vector2.ONE * target_scale,
		duration
	)

	animation_tween.tween_property(
		self,
		"self_modulate",
		target_color,
		duration
	)


func restore_state() -> void:
	var highlighted := (
		pointer_hovered
		and hover_enabled
		and not disabled
	)

	animate_button(
		hover_scale if highlighted else 1.0,
		hover_color if highlighted else normal_color,
		hover_duration
	)


func _on_mouse_entered() -> void:
	pointer_hovered = true

	if not is_pressed():
		restore_state()


func _on_mouse_exited() -> void:
	pointer_hovered = false

	if not is_pressed():
		restore_state()


func _on_button_down() -> void:
	if disabled or not press_enabled:
		return

	animate_button(
		press_scale,
		hover_color if hover_enabled else normal_color,
		press_duration
	)


func _on_button_up() -> void:
	restore_state()


func _on_pressed() -> void:
	restore_state()

	if pulse_enabled:
		play_pulse()


func play_pulse() -> void:
	var pulse := RadialPulse.new()

	pulse.pulse_color = pulse_color
	pulse.duration = pulse_duration
	pulse.end_radius = pulse_radius
	pulse.fill_opacity = pulse_opacity

	add_child(pulse)

	pulse.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
