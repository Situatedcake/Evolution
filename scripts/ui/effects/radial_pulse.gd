
class_name RadialPulse
extends Control


var progress: float = 0.0

var pulse_color: Color = Color("#80F2DF")
var start_radius: float = 5.0
var end_radius: float = 32.0
var duration: float = 0.42
var fill_opacity: float = 0.3


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)

	tween.tween_method(
		update_progress,
		0.0,
		1.0,
		duration
	)

	tween.tween_callback(queue_free)


func update_progress(value: float) -> void:
	progress = value
	queue_redraw()


func _draw() -> void:
	var radius := lerpf(
		start_radius,
		end_radius,
		progress
	)

	var color := pulse_color
	color.a *= fill_opacity * (1.0 - progress)

	draw_circle(
		size / 2.0,
		radius,
		color,
		true,
		-1.0,
		true
	)
