extends Control
class_name WorldScaleRuler

var camera: Camera2D
const PANEL_COLOR := Color(0.035, 0.12, 0.16, 0.82)
const TEXT_COLOR := Color("#e8f4f5")

func _ready() -> void:
	custom_minimum_size = Vector2(164.0, 40.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PANEL_COLOR, true)
	if camera == null or camera.zoom.x <= 0.0:
		return
	var target_world := 90.0 / camera.zoom.x
	var magnitude := pow(10.0, floorf(log(maxf(target_world, 0.001)) / log(10.0)))
	var normalized := target_world / magnitude
	var factor := 1.0 if normalized < 2.0 else 2.0 if normalized < 5.0 else 5.0
	var world_length := factor * magnitude
	var pixels := world_length * camera.zoom.x
	var start := Vector2(14.0, size.y - 14.0)
	draw_line(start, start + Vector2(pixels, 0.0), TEXT_COLOR, 2.0, true)
	draw_line(start + Vector2(0, -5), start + Vector2(0, 4), TEXT_COLOR, 2.0, true)
	draw_line(start + Vector2(pixels, -5), start + Vector2(pixels, 4), TEXT_COLOR, 2.0, true)
	draw_string(ThemeDB.fallback_font, Vector2(12.0, 15.0), tr("%.0f world units") % world_length,
		HORIZONTAL_ALIGNMENT_LEFT, size.x - 20.0, 12, TEXT_COLOR)


func refresh() -> void:
	queue_redraw()