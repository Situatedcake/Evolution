extends SceneTree

func _initialize() -> void:
	var grid := WorldGrid.new()
	var id := FoodCatalog.BACTERIOPLANKTON
	var i := grid.index_at(grid.center)
	grid.temperature[i] = 24.0
	grid.fertility[i] = 1.0
	for kind in [id, FoodCatalog.MICROALGAE]:
		grid.set_food_capacity(kind, i, 20.0)
		grid.set_food_amount(kind, i, 10.0)
	var food := FoodSystem.new(grid)
	var env := EnvironmentSystem.new(grid, food)
	food.consume(i, 1.0, id)
	food.deposit(0.0, 10.0, i)
	env.advance(1.0)
	assert(grid.get_food_amount(id, i) > 9.0)
	assert(is_equal_approx(grid.get_food_amount(id, i) - 9.0, env.converted_detritus))
	assert(grid.get_food_amount(FoodCatalog.MICROALGAE, i) == 10.0)
	grid.light[i] = 1.0
	env.advance(1.0)
	assert(env.photosynthetic_energy > 0.0)
	grid.temperature[i] = 100.0
	var before := grid.get_food_amount(id, i)
	env.advance(10.0)
	assert(grid.get_food_amount(id, i) == before)
	food.deposit(0.0, 80.0, i)
	var energy := food.total_potential_energy()
	env.advance(1.0)
	assert(food.objects_by_section.has(i))
	assert(food.total_potential_energy() <= energy)
	var signals := env.signals
	var tile_center := grid.center + Vector2.ONE * grid.cell_size * 4.0
	var neighbor := tile_center + Vector2.RIGHT * grid.cell_size * 8.0
	assert(signals.concentration(id, tile_center) > signals.concentration(id, neighbor))
	assert(signals.gradient(id, neighbor).x < 0.0)
	assert(signals.concentration(id, Vector2.ZERO) == 0.0)
	assert(signals.diagnostic_image(id).get_width() == ChemicalSignals.SIDE)
	var peak := signals.concentration(id, tile_center)
	food.consume(i, 100.0, id)
	env.advance(40.0)
	assert(signals.concentration(id, tile_center) < peak)
	assert(grid.get_food_amount(id, i) == 0.0)
	# Isolated patches must persist even after their transient waste is gone.
	var idle_grid := WorldGrid.new()
	var idle_food := FoodSystem.new(idle_grid)
	var idle := EnvironmentSystem.new(idle_grid, idle_food)
	idle_food.deposit(1.0, 12.0, i)
	idle_food.deposit(0.0, 0.0005, i + 1)
	var trace := idle_grid.get_food_amount(FoodCatalog.DETRITUS, i + 1)
	for step in 120:
		idle.advance(1.0)
	assert(idle_grid.get_food_amount(FoodCatalog.DETRITUS, i) == 12.0)
	assert(idle_grid.get_food_amount(FoodCatalog.DETRITUS, i + 1) == trace)
	assert(idle_grid.disturbed.is_empty() and idle.decayed_mass == 0.0)
	assert(idle_food.consume(i, 2.0, FoodCatalog.DETRITUS) == 2.0)
	assert(idle_grid.get_food_amount(FoodCatalog.DETRITUS, i) == 10.0)
	print("ECOLOGY TESTS PASSED")
	quit()
