class_name WorldGenerator
extends RefCounted


static func generate(world_seed: int, cell_size: float = WorldGrid.DEFAULT_CELL_SIZE) -> WorldGrid:
	var grid := WorldGrid.new(cell_size)
	var layers: Array[FastNoiseLite] = []
	var configured_food: Array[FoodDefinition] = [
		FoodCatalog.get_definition(FoodCatalog.BACTERIOPLANKTON),
		FoodCatalog.get_definition(FoodCatalog.MICROALGAE),
		FoodCatalog.get_definition(FoodCatalog.RICH_ORGANIC_MATTER)]
	for n in 5:
		var noise := FastNoiseLite.new()
		noise.seed = wrapi(world_seed + n * 7919, -2147483648, 2147483648)
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.019 + 0.003 * n
		layers.append(noise)
	var resource_fields: Array[FastNoiseLite] = []
	var warp_x := FastNoiseLite.new()
	warp_x.seed = wrapi(world_seed + 104729, -2147483648, 2147483648)
	warp_x.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	warp_x.frequency = 0.014
	var warp_y := FastNoiseLite.new()
	warp_y.seed = wrapi(world_seed + 130363, -2147483648, 2147483648)
	warp_y.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	warp_y.frequency = 0.014
	for definition in configured_food:
		var resource_noise := FastNoiseLite.new()
		resource_noise.seed = wrapi(world_seed + definition.noise_seed_offset, -2147483648, 2147483648)
		resource_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		resource_noise.frequency = definition.noise_frequency
		resource_noise.fractal_octaves = definition.noise_octaves
		resource_noise.fractal_lacunarity = 2.0
		resource_noise.fractal_gain = 0.5
		resource_fields.append(resource_noise)
	var random := RandomNumberGenerator.new()
	random.seed = world_seed
	var bacteria := FoodCatalog.get_definition(FoodCatalog.BACTERIOPLANKTON)
	var algae := FoodCatalog.get_definition(FoodCatalog.MICROALGAE)
	var rich := FoodCatalog.get_definition(FoodCatalog.RICH_ORGANIC_MATTER)
	var bacteria_field := grid.get_food_field(FoodCatalog.BACTERIOPLANKTON)
	var algae_field := grid.get_food_field(FoodCatalog.MICROALGAE)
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
			var warp_x_value := warp_x.get_noise_2d(x, y)
			var warp_y_value := warp_y.get_noise_2d(x, y)
			grid.fertility[i] = fertile
			grid.temperature[i] = 24.0 + thermal * lerpf(1.8, 24.0, risk)
			grid.light[i] = lerpf(0.82 + sun * 0.16, sun, risk)
			grid.natural_toxicity[i] = chemical * risk
			grid.turbidity[i] = cloud * lerpf(0.15, 1.0, risk)
			var bacteria_noise := _sample_resource(resource_fields[0], warp_x_value, warp_y_value, x, y, bacteria)
			var bacteria_patch := _patch_strength(bacteria_noise, bacteria)
			var bacteria_variation := lerpf(0.25, 1.0, bacteria_patch)
			var bacteria_capacity := minf(bacteria.base_capacity * bacteria_variation
				* lerpf(0.85, 1.15, fertile) * bacteria.initial_stock_multiplier,
				bacteria.max_local_capacity) * bacteria_patch * bacteria.patch_density
			if distance < 8.0:
				bacteria_capacity = maxf(bacteria_capacity, 100.0 * (1.0 - distance / 8.0))
			bacteria_field.capacities[i] = bacteria_capacity
			bacteria_field.amounts[i] = bacteria_capacity
			var algae_noise := _sample_resource(resource_fields[1], warp_x_value, warp_y_value, x, y, algae)
			var temp_fit := clampf(1.0 - absf(grid.temperature[i] - algae.preferred_temperature) / algae.temperature_tolerance, 0.0, 1.0)
			var light_fit := lerpf(1.0, smoothstep(0.15, 0.72, grid.light[i]), algae.light_dependency)
			var colony := _patch_strength(algae_noise, algae)
			var algae_capacity := minf(algae.base_capacity * lerpf(0.25, 1.0, colony) * algae.initial_stock_multiplier,
				algae.max_local_capacity) * colony * temp_fit * light_fit * algae.patch_density
			algae_field.capacities[i] = maxf(0.0, algae_capacity)
			algae_field.amounts[i] = algae_field.capacities[i]
			if algae_field.amounts[i] < 0.01:
				algae_field.amounts[i] = 0.0
				algae_field.capacities[i] = 0.0
			var rich_noise := _sample_resource(resource_fields[2], warp_x_value, warp_y_value, x, y, rich)
			var rich_patch := _patch_strength(rich_noise, rich)
			var spawn_chance := rich.spawn_density * rich_patch
			if spawn_chance > 0.0 and random.randf() < spawn_chance:
				var offset := Vector2(random.randf(), random.randf()) * grid.cell_size
				var mass := rich.base_capacity * random.randf_range(0.12, 0.38)
				var radius := rich.visual_size * random.randf_range(0.8, 1.35)
				var point := (Vector2(x, y) + offset / grid.cell_size) * grid.cell_size
				var cell := Vector2i(x, y)
				grid.initial_food_objects.append(FoodObject.new(grid.initial_food_objects.size() + 1,
					rich.id, point, cell, mass, rich.energy_density, radius, rich.visual_variant))
	return grid


static func _sample_resource(noise: FastNoiseLite, warp_x: float, warp_y: float,
		x: int, y: int, definition: FoodDefinition) -> float:
	var warped_x := float(x) + warp_x * definition.domain_warp_amplitude
	var warped_y := float(y) + warp_y * definition.domain_warp_amplitude
	return clampf(0.5 + noise.get_noise_2d(warped_x, warped_y) * 0.5, 0.0, 1.0)


static func _patch_strength(value: float, definition: FoodDefinition) -> float:
	var edge := clampf(definition.noise_threshold + 0.18, definition.noise_threshold + 0.01, 1.0)
	var mask := smoothstep(definition.noise_threshold, edge, value)
	return pow(mask, definition.patch_contrast)
