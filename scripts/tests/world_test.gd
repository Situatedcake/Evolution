extends SceneTree


func _initialize() -> void:
	run.call_deferred()


func reference_food_energy(seed: int) -> float:
	var noise := FastNoiseLite.new()
	noise.seed = wrapi(seed + 2 * 7919, -2147483648, 2147483648)
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.025
	var total := 0.0
	for y in WorldGrid.SIDE:
		for x in WorldGrid.SIDE:
			var distance := Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * WorldGrid.SIDE * 0.5)
			var risk := smoothstep(5.0, 100.0, distance)
			var fertile := clampf(0.5 + noise.get_noise_2d(x, y), 0.0, 1.0)
			total += lerpf(54.0 + fertile * 28.0, 3.0 + fertile * 75.0, risk)
	return total


func run() -> void:
	var started := Time.get_ticks_usec()
	var grid := WorldGenerator.generate(42)
	var generated := Time.get_ticks_usec()
	var same := WorldGenerator.generate(42)
	var other := WorldGenerator.generate(43)
	assert(FoodCatalog.all_ids().size() == 4)
	assert(FoodCatalog.grid_ids().size() == 3 and FoodCatalog.object_ids().size() == 1)
	assert(grid.extent == Vector2.ONE * 12288.0 and grid.food_fields.size() == 3)
	for id in FoodCatalog.grid_ids():
		var field := grid.get_food_field(id)
		assert(field.amounts.size() == WorldGrid.COUNT and field.capacities.size() == WorldGrid.COUNT)
		assert(field.amounts == same.get_food_field(id).amounts)
		if id != FoodCatalog.DETRITUS:
			assert(grid.get_food_field(id).amounts != other.get_food_field(id).amounts)
		for index in WorldGrid.COUNT:
			var amount := field.amounts[index]
			var capacity := field.capacities[index]
			assert(is_finite(amount) and amount >= 0.0)
			assert(is_finite(capacity) and capacity >= amount)
	assert(grid.temperature == same.temperature and grid.temperature != other.temperature)
	assert(Array(grid.temperature).min() < 12.0 and Array(grid.temperature).max() > 36.0)
	assert(Array(grid.light).min() < 0.3 and Array(grid.natural_toxicity).max() > 0.7)
	assert(grid.initial_food_objects.size() > 0 and grid.initial_food_objects.size() == same.initial_food_objects.size())
	var algae_values := grid.get_food_field(FoodCatalog.MICROALGAE).amounts
	assert(Array(algae_values).max() > 0.0 and Array(algae_values).min() == 0.0)
	var food := FoodSystem.new(grid)
	var ratios: Array[float] = []
	for seed in [42, 43, 123]:
		var sample_grid := grid if seed == 42 else WorldGenerator.generate(seed)
		var sample_food := food if seed == 42 else FoodSystem.new(sample_grid)
		var sample_ratio := sample_food.total_potential_energy() / reference_food_energy(seed)
		ratios.append(sample_ratio)
		assert(sample_ratio > 0.8 and sample_ratio < 1.4)
	var ratio := food.total_potential_energy() / reference_food_energy(42)
	var i := grid.index_at(grid.center)
	var bacteria_start := grid.get_food_amount(FoodCatalog.BACTERIOPLANKTON, i)
	var algae_start := grid.get_food_amount(FoodCatalog.MICROALGAE, i)
	var taken := food.consume(i, 100000.0, FoodCatalog.BACTERIOPLANKTON)
	assert(taken == bacteria_start and grid.get_food_amount(FoodCatalog.BACTERIOPLANKTON, i) == 0.0)
	assert(grid.get_food_amount(FoodCatalog.MICROALGAE, i) == algae_start)
	assert(grid.food_disturbed.has(i) and grid.disturbed.is_empty())
	assert(food.consume(i, -1.0, FoodCatalog.MICROALGAE) == 0.0)
	var partial := i + 1
	food.consume(partial, 12.0, FoodCatalog.BACTERIOPLANKTON)
	var remaining := grid.get_food_amount(FoodCatalog.BACTERIOPLANKTON, partial)
	food.deposit(2.0, 3.0, i)
	assert(grid.toxicity(i) > grid.natural_toxicity[i])
	var env := EnvironmentSystem.new(grid)
	env.advance(1.0)
	assert(grid.get_food_amount(FoodCatalog.BACTERIOPLANKTON, i) <= 0.011)
	assert(absf(grid.get_food_amount(FoodCatalog.BACTERIOPLANKTON, partial) - remaining) <= 0.011)
	assert(grid.get_food_amount(FoodCatalog.DETRITUS, i) > 0.0 and grid.waste[i] < 2.0)
	var object := food.find_object(grid.center, grid.extent.length())
	assert(object != null and object.available and object.initial_mass == object.current_mass)
	var object_before := object.current_mass
	var object_take_1 := food.consume_object(object.id, object_before * 0.4)
	var object_take_2 := food.consume_object(object.id, object_before * 0.8)
	assert(is_equal_approx(object_take_1 + object_take_2, object_before))
	assert(not object.available and object.current_mass == 0.0)
	assert(food.consume_object(object.id, 1.0) == 0.0)
	var new_object := food.create_object(FoodCatalog.RICH_ORGANIC_MATTER, grid.center, 10.0, 4.0)
	assert(new_object != null and food.find_object(grid.center, 5.0) == new_object)
	var camera := SimulationCamera.new()
	root.add_child(camera)
	camera.setup(grid.extent)
	camera.position = grid.extent * 2.0
	camera.constrain()
	assert(camera.position.x < grid.extent.x and camera.position.y < grid.extent.y)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	for n in 20:
		camera._unhandled_input(wheel)
	assert(camera.target_zoom == camera.maximum_zoom)
	camera._process(0.1)
	assert(camera.zoom.x > 1.7 and camera.zoom.x < camera.maximum_zoom)
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for n in 40:
		camera._unhandled_input(wheel)
	assert(camera.target_zoom == camera.minimum_zoom)
	camera.position = grid.center
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	drag.relative = Vector2(60.0, -30.0)
	camera._unhandled_input(drag)
	assert(camera.position.x < grid.center.x and camera.position.y > grid.center.y)
	var food_renderer := FoodRenderer.new()
	root.add_child(food_renderer)
	food_renderer.grid = grid
	food_renderer.food_system = food
	camera.position = grid.center
	var visible_object := food.create_object(FoodCatalog.RICH_ORGANIC_MATTER, grid.center, 12.0, 6.0)
	assert(visible_object != null)
	camera.make_current()
	camera.zoom = Vector2.ONE * 1.5
	await process_frame
	food_renderer.refresh()
	assert(food_renderer._visible_particle_count > 0)
	var bacteria_particles := 0
	var algae_particles := 0
	for points_by_type in food_renderer._points_by_cell.values():
		bacteria_particles += (points_by_type[FoodCatalog.BACTERIOPLANKTON] as Array).size()
		algae_particles += (points_by_type[FoodCatalog.MICROALGAE] as Array).size()
	assert(bacteria_particles > 0 and algae_particles > 0)
	var particle_a := food_renderer._particle_position(i, 0, FoodCatalog.BACTERIOPLANKTON)
	assert(particle_a == food_renderer._particle_position(i, 0, FoodCatalog.BACTERIOPLANKTON))
	assert(particle_a != food_renderer._particle_position(i + 1, 0, FoodCatalog.BACTERIOPLANKTON))
	var particle_buckets: Dictionary[int, bool] = {}
	for sample_index in 64:
		var sample_cell := (sample_index * 997) % WorldGrid.COUNT
		var point := food_renderer._particle_position(sample_cell, 0, FoodCatalog.BACTERIOPLANKTON)
		var local := point / grid.cell_size - Vector2(floorf(point.x / grid.cell_size), floorf(point.y / grid.cell_size))
		var bucket := floori(local.x * 256.0) + floori(local.y * 256.0) * 256
		particle_buckets[bucket] = true
	assert(particle_buckets.size() == 64)
	var center_food_index := -1
	for visible_index in food_renderer._points_by_cell:
		if grid.get_food_amount(FoodCatalog.BACTERIOPLANKTON, visible_index) > 1.0:
			center_food_index = visible_index
			break
	assert(center_food_index >= 0)
	var center_bacteria_before := grid.get_food_amount(FoodCatalog.BACTERIOPLANKTON, center_food_index)
	assert(food.consume(center_food_index, 1.0, FoodCatalog.BACTERIOPLANKTON) == 1.0)
	food_renderer.refresh()
	assert(is_equal_approx(grid.get_food_amount(FoodCatalog.BACTERIOPLANKTON, center_food_index), center_bacteria_before - 1.0))
	var cached_particle_count := 0
	for points_by_type in food_renderer._points_by_cell.values():
		for type_id in FoodCatalog.grid_ids():
			cached_particle_count += (points_by_type[type_id] as Array).size()
	assert(cached_particle_count == food_renderer._visible_particle_count)
	var previous_limits := food_renderer._visible_limits
	camera.position += Vector2.RIGHT * grid.cell_size
	camera.force_update_scroll()
	await process_frame
	food_renderer.refresh()
	assert(food_renderer._visible_limits != previous_limits and food_renderer._visible_particle_count > 0)
	var shifted_particle_count := 0
	for points_by_type in food_renderer._points_by_cell.values():
		for type_id in FoodCatalog.grid_ids():
			shifted_particle_count += (points_by_type[type_id] as Array).size()
	assert(shifted_particle_count == food_renderer._visible_particle_count)
	assert(not food_renderer._visible_objects.is_empty())
	var energy_before_zoom := food.total_potential_energy()
	camera.zoom = Vector2.ONE * 0.7
	await process_frame
	food_renderer.refresh()
	assert(food_renderer._particle_multimesh.instance_count == 0 and food_renderer._visible_particle_count == 0)
	assert(food.total_potential_energy() == energy_before_zoom)
	var water := EnvironmentRenderer.new()
	root.add_child(water)
	var render_started := Time.get_ticks_usec()
	water.setup(grid)
	var render_us := Time.get_ticks_usec() - render_started
	print("WORLD TESTS PASSED | generation %.1f ms | energy ratios %.2f/%.2f/%.2f | objects %d | water texture %.1f ms" % [
		(generated - started) / 1000.0, ratios[0], ratios[1], ratios[2], grid.initial_food_objects.size(), render_us / 1000.0])
	quit()
