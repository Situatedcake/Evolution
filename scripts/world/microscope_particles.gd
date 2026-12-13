extends Control

const COUNT := 29
var origins := PackedVector2Array()
var elapsed := 0.0
var refresh_in := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var visual_rng := RandomNumberGenerator.new()
	visual_rng.seed = 923
	for index in COUNT:
		origins.append(Vector2(visual_rng.randf(), visual_rng.randf()))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	elapsed += delta
	refresh_in -= delta
	if refresh_in <= 0.0:
		refresh_in = 1.0 / 24.0
		queue_redraw()


func _draw() -> void:
	for index in origins.size():
		var origin := origins[index]
		var position_on_screen := Vector2(
			fposmod(origin.x + sin(elapsed * 0.19 + index) * 0.02, 1.0),
			fposmod(origin.y - elapsed * (0.006 + float(index % 4) * 0.001), 1.0)) * size
		if GameSettings.options.preset == 1 and index % 2 == 1:
			continue
		if index < 8:
			if not GameSettings.options.bubbles:
				continue
			draw_arc(position_on_screen, 5.0 + float(index % 4) * 3.0, 0, TAU, 18, Color(0.68, 0.87, 0.94, 0.20), 1, true)
		elif not GameSettings.options.suspension:
			continue
		elif index < 15:
			for ring in range(3, 0, -1):
				draw_circle(position_on_screen, float(ring) * 4.0, Color(0.59, 0.79, 0.90, 0.025), true, -1, true)
		else:
			draw_line(position_on_screen, position_on_screen + Vector2(3.0, -1.0), Color(0.78, 0.87, 0.94, 0.19), 1, true)
