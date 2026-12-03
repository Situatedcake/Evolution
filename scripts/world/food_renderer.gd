class_name FoodRenderer
extends Node2D

var grid: WorldGrid
var _visible_food: Array[Vector2] = []
var _visible_limits := Rect2i(-1, -1, 0, 0)
var _food_signature := 0
var _particle_color := Color(0.78, 0.98, 0.64, 0.65)


func refresh() -> void:
	if grid == null:
		return
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var view := get_canvas_transform().affine_inverse()
	var first := grid.cell_at(view * Vector2.ZERO)
	var last := grid.cell_at(view * get_viewport_rect().size)
	var limits := Rect2i(first, last - first + Vector2i.ONE)
	var signature: int = 0
	for index in grid.disturbed:
		@warning_ignore("integer_division")
		var position := grid.cell_at(Vector2(float(index % WorldGrid.SIDE), float(index / WorldGrid.SIDE)) * grid.cell_size)
		if position.x < first.x or position.x > last.x or position.y < first.y or position.y > last.y:
			continue
		signature = hash(Vector2i(index, roundi(grid.food[index] * 4.0))) ^ signature
	if limits == _visible_limits and signature == _food_signature:
		return
	_visible_limits = limits
	_food_signature = signature
	_visible_food.clear()
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var index := y * WorldGrid.SIDE + x
			var count := clampi(ceili(grid.food[index] / 24.0), 0, 4)
			for particle in count:
				var seed := index * 4 + particle
				var horizontal: int = posmod(seed * 73 + 19, 256)
				var vertical: int = posmod(seed * 151 + 47, 256)
				var offset := Vector2(float(horizontal), float(vertical)) / 256.0
				_visible_food.append((Vector2(x, y) + offset) * grid.cell_size)
	queue_redraw()


func _draw() -> void:
	if grid == null:
		return
	var view := get_canvas_transform().affine_inverse()
	for point in _visible_food:
		draw_circle(point, 1.3, _particle_color, true, -1, true)
