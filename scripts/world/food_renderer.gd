class_name FoodRenderer
extends Node2D

var grid: WorldGrid
var _visible_food: Array[Vector2] = []
var _visible_limits := Rect2i(-1, -1, 0, 0)
var _particle_color := Color(0.78, 0.98, 0.64, 0.65)
var _particle_texture: ImageTexture
var _particle_multimesh := MultiMesh.new()
var _detail_level := -1
const PARTICLE_ZOOM_THRESHOLD := 0.8
const PARTICLE_FULL_DETAIL_ZOOM := 1.8
const PARTICLE_MEDIUM_DETAIL_ZOOM := 1.05


func _ready() -> void:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var offset := Vector2(float(x) - 7.5, float(y) - 7.5)
			var alpha := 1.0 - smoothstep(0.68, 1.0, offset.length() / 8.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	_particle_texture = ImageTexture.create_from_image(image)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_particle_multimesh.transform_format = MultiMesh.TRANSFORM_2D
	_particle_multimesh.use_colors = true
	_particle_multimesh.mesh = quad


func refresh() -> void:
	if grid == null:
		return
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var zoom := camera.zoom.x
	if zoom < PARTICLE_ZOOM_THRESHOLD:
		var had_food := not _visible_food.is_empty()
		_visible_food.clear()
		_particle_multimesh.instance_count = 0
		_visible_limits = Rect2i(-1, -1, 0, 0)
		_detail_level = -1
		grid.food_disturbed.clear()
		if had_food:
			queue_redraw()
		return
	var detail := 2 if zoom >= PARTICLE_FULL_DETAIL_ZOOM else 1 if zoom >= PARTICLE_MEDIUM_DETAIL_ZOOM else 0
	var view := get_canvas_transform().affine_inverse()
	var first := grid.cell_at(view * Vector2.ZERO)
	var last := grid.cell_at(view * get_viewport_rect().size)
	var limits := Rect2i(first, last - first + Vector2i.ONE)
	var view_dirty := limits != _visible_limits or detail != _detail_level
	var visible_food_changed := view_dirty
	for index in grid.food_disturbed:
		var x := index % WorldGrid.SIDE
		@warning_ignore("integer_division")
		var y := index / WorldGrid.SIDE
		if x >= first.x and x <= last.x and y >= first.y and y <= last.y:
			visible_food_changed = true
			break
	if not visible_food_changed:
		grid.food_disturbed.clear()
		return
	_visible_limits = limits
	_detail_level = detail
	_visible_food.clear()
	var foods := grid.food
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var index := y * WorldGrid.SIDE + x
			var count := 0
			match detail:
				2:
					count = clampi(ceili(foods[index] / 24.0), 0, 4)
				1:
					count = clampi(ceili(foods[index] / 48.0), 0, 2)
				0:
					count = 1 if foods[index] > 0.0 else 0
			for particle in count:
				var seed := index * 4 + particle
				var horizontal: int = posmod(seed * 73 + 19, 256)
				var vertical: int = posmod(seed * 151 + 47, 256)
				var offset := Vector2(float(horizontal), float(vertical)) / 256.0
				_visible_food.append((Vector2(x, y) + offset) * grid.cell_size)
	_particle_multimesh.instance_count = _visible_food.size()
	var diameter := 2.6
	for i in range(_visible_food.size()):
		var point := _visible_food[i]
		var transform := Transform2D(Vector2.RIGHT * diameter, Vector2.DOWN * diameter, point)
		_particle_multimesh.set_instance_transform_2d(i, transform)
		_particle_multimesh.set_instance_color(i, _particle_color)
	grid.food_disturbed.clear()
	queue_redraw()


func _draw() -> void:
	if grid == null:
		return
	var camera := get_viewport().get_camera_2d()
	if camera == null or camera.zoom.x < PARTICLE_ZOOM_THRESHOLD:
		return
	if _particle_multimesh.instance_count > 0:
		draw_multimesh(_particle_multimesh, _particle_texture)
