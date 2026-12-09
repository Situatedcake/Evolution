class_name WorldGenerator
extends RefCounted


static func generate(world_seed: int, cell_size: float = WorldGrid.DEFAULT_CELL_SIZE) -> WorldGrid:
	var grid := WorldGrid.new(cell_size)
	var layers: Array[FastNoiseLite] = []
	for n in 5:
		var noise := FastNoiseLite.new()
		noise.seed = wrapi(world_seed + n * 7919, -2147483648, 2147483648)
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.019 + 0.003 * n
		layers.append(noise)
	for y in WorldGrid.SIDE:
		for x in WorldGrid.SIDE:
			var i := y * WorldGrid.SIDE + x
			var distance := Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * WorldGrid.SIDE * 0.5)
			var risk := smoothstep(5.0, 100.0, distance)
			var thermal := clampf(layers[0].get_noise_2d(x, y) * 2.8, -1.0, 1.0)
			var sun := clampf(0.5 + layers[1].get_noise_2d(x, y), 0.0, 1.0)
			var fertile := clampf(0.5 + layers[2].get_noise_2d(x, y), 0.0, 1.0)
			var chemical := clampf(0.35 + layers[3].get_noise_2d(x, y) * 1.7, 0.0, 1.0)
			var cloud := clampf(0.5 + layers[4].get_noise_2d(x, y), 0.0, 1.0)
			grid.temperature[i] = 24.0 + thermal * lerpf(1.8, 24.0, risk)
			grid.light[i] = lerpf(0.82 + sun * 0.16, sun, risk)
			grid.capacity[i] = lerpf(54.0 + fertile * 28.0, 3.0 + fertile * 75.0, risk)
			grid.food[i] = grid.capacity[i]
			grid.natural_toxicity[i] = chemical * risk
			grid.turbidity[i] = cloud * lerpf(0.15, 1.0, risk)
	return grid
