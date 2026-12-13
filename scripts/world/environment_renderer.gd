class_name EnvironmentRenderer
extends Sprite2D

var grid: WorldGrid
var pixels: Image
var water_texture: ImageTexture


func setup(source: WorldGrid) -> void:
	grid = source
	pixels = Image.create_empty(WorldGrid.SIDE, WorldGrid.SIDE, false, Image.FORMAT_RGB8)
	for y in WorldGrid.SIDE:
		for x in WorldGrid.SIDE:
			pixels.set_pixel(x, y, water_color(y * WorldGrid.SIDE + x))
	water_texture = ImageTexture.create_from_image(pixels)
	texture = water_texture
	var water_material := ShaderMaterial.new()
	water_material.shader = preload("res://assets/shaders/world_water.gdshader")
	material = water_material
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	centered = false
	scale = Vector2.ONE * grid.cell_size


func water_color(i: int) -> Color:
	var depth := float(i / float(WorldGrid.SIDE * WorldGrid.SIDE))
	var base := Color("#103A48").lerp(Color("#081C2C"), depth * 0.55)
	base = base.lerp(Color("#217C89"), grid.light[i] * 0.56)
	var deviation := grid.temperature[i] - 24.0
	var thermal := Color("#263853") if deviation < 0.0 else Color("#503047")
	base = base.lerp(thermal, absf(deviation) / 28.0)
	base = base.lerp(Color("#365641"), grid.toxicity(i) * 0.8)
	base = base.lerp(Color("#253b45"), grid.turbidity[i] * 0.58)
	return base.darkened(0.5 * (1.0 - grid.light[i]))


func refresh(indices: Array[int]) -> void:
	if indices.is_empty():
		return
	for i in indices:
		@warning_ignore("integer_division")
		pixels.set_pixel(i % WorldGrid.SIDE, i / WorldGrid.SIDE, water_color(i))
	water_texture.update(pixels)
