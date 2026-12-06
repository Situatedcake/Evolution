extends SceneTree

const BASELINE_ENERGY := {42: 3192824.9, 52: 3253328.1, 123: 3193552.2, 2026: 3258488.9}
const RESOURCE_IDS := [FoodCatalog.BACTERIOPLANKTON, FoodCatalog.MICROALGAE]


func _initialize() -> void:
	run.call_deferred()


func occupied_count(field: PackedFloat32Array) -> int:
	var result := 0
	for amount in field:
		if amount > 0.01:
			result += 1
	return result


func component_count(field: PackedFloat32Array) -> int:
	var visited := PackedByteArray()
	visited.resize(WorldGrid.COUNT)
	var queue: Array[int] = []
	var components := 0
	for start in WorldGrid.COUNT:
		if visited[start] != 0 or field[start] <= 0.01:
			continue
		components += 1
		queue.clear()
		queue.append(start)
		visited[start] = 1
		var cursor := 0
		while cursor < queue.size():
			var index := queue[cursor]
			cursor += 1
			var x := index % WorldGrid.SIDE
			@warning_ignore("integer_division")
			var y := index / WorldGrid.SIDE
			if x > 0:
				_add_neighbor(index - 1, field, visited, queue)
			if x + 1 < WorldGrid.SIDE:
				_add_neighbor(index + 1, field, visited, queue)
			if y > 0:
				_add_neighbor(index - WorldGrid.SIDE, field, visited, queue)
			if y + 1 < WorldGrid.SIDE:
				_add_neighbor(index + WorldGrid.SIDE, field, visited, queue)
	return components


func _add_neighbor(index: int, field: PackedFloat32Array, visited: PackedByteArray,
		queue: Array[int]) -> void:
	if visited[index] == 0 and field[index] > 0.01:
		visited[index] = 1
		queue.append(index)


func run() -> void:
	var summary := PackedStringArray()
	for seed in BASELINE_ENERGY:
		var grid := WorldGenerator.generate(seed)
		var repeat := WorldGenerator.generate(seed)
		var bacteria := grid.get_food_field(FoodCatalog.BACTERIOPLANKTON).amounts
		var algae := grid.get_food_field(FoodCatalog.MICROALGAE).amounts
		assert(bacteria == repeat.get_food_field(FoodCatalog.BACTERIOPLANKTON).amounts)
		assert(algae == repeat.get_food_field(FoodCatalog.MICROALGAE).amounts)
		assert(grid.initial_food_objects.size() == repeat.initial_food_objects.size())
		for i in grid.initial_food_objects.size():
			assert(grid.initial_food_objects[i].position == repeat.initial_food_objects[i].position)
		var bacteria_coverage := float(occupied_count(bacteria)) / WorldGrid.COUNT
		var algae_coverage := float(occupied_count(algae)) / WorldGrid.COUNT
		assert(bacteria_coverage >= 0.30 and bacteria_coverage <= 0.50)
		assert(algae_coverage > 0.08 and algae_coverage < 0.4)
		assert(component_count(bacteria) > 1 and component_count(bacteria) < 100)
		assert(component_count(algae) > 10)
		var empty := 0
		for i in WorldGrid.COUNT:
			if bacteria[i] <= 0.01 and algae[i] <= 0.01:
				empty += 1
		var empty_percent := float(empty) / WorldGrid.COUNT * 100.0
		assert(empty_percent > 10.0 and empty_percent < 70.0)
		var distinct := 0
		for i in WorldGrid.COUNT:
			if (bacteria[i] > 0.01) != (algae[i] > 0.01):
				distinct += 1
		assert(distinct > WorldGrid.COUNT * 0.1)
		assert(grid.initial_food_objects.size() > 200)
		var energy := FoodSystem.new(grid).total_potential_energy()
		var ratio := energy / float(BASELINE_ENERGY[seed])
		assert(ratio > 0.8 and ratio < 1.4)
		var center := grid.index_at(grid.center)
		assert(grid.get_food_amount(FoodCatalog.BACTERIOPLANKTON, center) > 0.0)
		summary.append("%d:empty=%.1f%%,bacteria=%.1f%%,algae=%.1f%%,energy=%.2f×" % [
			seed, empty_percent, bacteria_coverage * 100.0, algae_coverage * 100.0, ratio])
	print("FOOD DISTRIBUTION TESTS PASSED | " + " | ".join(summary))
	quit()
