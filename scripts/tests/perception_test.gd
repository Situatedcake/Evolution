extends SceneTree

func _initialize() -> void:
	var grid := WorldGrid.new()
	var cell := Organism.new(OrganismGenome.new(), 1, 1)
	var point := grid.center
	var food := FoodSystem.new(grid)
	food.create_object(FoodCatalog.RICH_ORGANIC_MATTER, point + Vector2.RIGHT * 1000, 10, 4)
	var sensors := cell.behavior.sensors
	sensors.scan(cell.state, point, grid, food)
	assert(sensors.memory.food.is_empty())
	var source := food.create_object(FoodCatalog.RICH_ORGANIC_MATTER, point, 10, 4)
	sensors.scan(cell.state, point, grid, food)
	assert(sensors.local_food and sensors.memory.food.has(-source.id))
	assert(sensors.brightness == 0.0)
	var memory := sensors.memory
	for n in 40:
		memory.remember(memory.visited,n,{"position":point},n,24)
	assert(memory.visited.size() == 24)
	memory.expire(100)
	assert(memory.food.is_empty() and memory.visited.is_empty())
	assert(Organism.new(cell.genome, 2, 1).behavior.sensors.memory != memory)
	print("PERCEPTION TESTS PASSED")
	quit()
