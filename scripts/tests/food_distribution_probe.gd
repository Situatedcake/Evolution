extends SceneTree

const MAP_DIR := "res://docs/images"
const SEEDS := [42, 52, 123, 2026, 7, 81, 314, 901]
const TYPE_COLORS := {
	FoodCatalog.BACTERIOPLANKTON: Color(0.12, 0.68, 0.91),
	FoodCatalog.MICROALGAE: Color(0.30, 0.82, 0.32),
	FoodCatalog.RICH_ORGANIC_MATTER: Color(1.0, 0.46, 0.12),
	FoodCatalog.DETRITUS: Color(0.70, 0.55, 0.36)
}


func _initialize() -> void:
	run.call_deferred()


func connected_components(field: PackedFloat32Array, threshold: float = 0.01) -> Dictionary:
	var visited := PackedByteArray()
	visited.resize(WorldGrid.COUNT)
	var queue: Array[int] = []
	var sizes: Array[int] = []
	for start in WorldGrid.COUNT:
		if visited[start] != 0 or field[start] <= threshold:
			continue
		queue.clear()
		queue.append(start)
		visited[start] = 1
		var cursor := 0
		var size := 0
		while cursor < queue.size():
			var index := queue[cursor]
			cursor += 1
			size += 1
			var x := index % WorldGrid.SIDE
			@warning_ignore("integer_division")
			var y := index / WorldGrid.SIDE
			if x > 0:
				_add_neighbor(index - 1, field, visited, queue, threshold)
			if x + 1 < WorldGrid.SIDE:
				_add_neighbor(index + 1, field, visited, queue, threshold)
			if y > 0:
				_add_neighbor(index - WorldGrid.SIDE, field, visited, queue, threshold)
			if y + 1 < WorldGrid.SIDE:
				_add_neighbor(index + WorldGrid.SIDE, field, visited, queue, threshold)
		sizes.append(size)
	var total := 0
	for size in sizes:
		total += size
	sizes.sort()
	return {"count": sizes.size(), "occupied": total,
		"min": sizes[0] if not sizes.is_empty() else 0,
		"median": sizes[sizes.size() / 2] if not sizes.is_empty() else 0,
		"max": sizes[-1] if not sizes.is_empty() else 0}


func _add_neighbor(index: int, field: PackedFloat32Array, visited: PackedByteArray,
		queue: Array[int], threshold: float) -> void:
	if visited[index] == 0 and field[index] > threshold:
		visited[index] = 1
		queue.append(index)


func field_for_type(grid: WorldGrid, id: StringName) -> PackedFloat32Array:
	if grid.get_food_field(id) != null:
		return grid.get_food_field(id).amounts
	var result := PackedFloat32Array()
	result.resize(WorldGrid.COUNT)
	for object in grid.initial_food_objects:
		result[object.section.y * WorldGrid.SIDE + object.section.x] += object.current_mass
	return result


func resource_stats(grid: WorldGrid, id: StringName) -> Dictionary:
	var field := field_for_type(grid, id)
	var total := 0.0
	var occupied := 0
	var max_amount := 0.0
	var start_mass := 0.0
	var start_cells := 0
	var start_objects := 0
	var radius_cells := 6.0
	for i in WorldGrid.COUNT:
		var amount := field[i]
		total += amount
		if amount > 0.01:
			occupied += 1
			max_amount = maxf(max_amount, amount)
			var cell := Vector2(i % WorldGrid.SIDE, i / WorldGrid.SIDE)
			if cell.distance_to(Vector2.ONE * WorldGrid.SIDE * 0.5) <= radius_cells:
				start_mass += amount
				start_cells += 1
	if id == FoodCatalog.RICH_ORGANIC_MATTER:
		for object in grid.initial_food_objects:
			if Vector2(object.section).distance_to(Vector2.ONE * WorldGrid.SIDE * 0.5) <= radius_cells:
				start_objects += 1
	return {"mass": total, "occupied": occupied, "max": max_amount,
		"components": connected_components(field), "start_mass": start_mass,
		"start_cells": start_cells, "start_objects": start_objects}


func save_maps(grid: WorldGrid, food: FoodSystem, prefix: String) -> void:
	var absolute_dir := ProjectSettings.globalize_path(MAP_DIR)
	DirAccess.make_dir_recursive_absolute(absolute_dir)
	var combined := Image.create(WorldGrid.SIDE, WorldGrid.SIDE, false, Image.FORMAT_RGBA8)
	for id in [FoodCatalog.BACTERIOPLANKTON, FoodCatalog.MICROALGAE, FoodCatalog.RICH_ORGANIC_MATTER]:
		var single := Image.create(WorldGrid.SIDE, WorldGrid.SIDE, false, Image.FORMAT_RGBA8)
		var field := field_for_type(grid, id)
		var maximum := 0.0
		for amount in field:
			maximum = maxf(maximum, amount)
		var tint: Color = TYPE_COLORS[id]
		for y in WorldGrid.SIDE:
			for x in WorldGrid.SIDE:
				var index := y * WorldGrid.SIDE + x
				var amount := field[index]
				var strength := sqrt(amount / maxf(maximum, 0.001)) if amount > 0.01 else 0.0
				var color := tint * strength
				color.a = 1.0
				single.set_pixel(x, y, color)
				var existing := combined.get_pixel(x, y)
				var mix_strength := clampf(amount / maxf(maximum, 0.001), 0.0, 1.0) if amount > 0.01 else 0.0
				combined.set_pixel(x, y, Color(
					minf(1.0, existing.r + tint.r * mix_strength),
					minf(1.0, existing.g + tint.g * mix_strength),
					minf(1.0, existing.b + tint.b * mix_strength), 1.0))
		single.resize(1024, 1024, Image.INTERPOLATE_NEAREST)
		single.save_png(absolute_dir.path_join("%s_%s.png" % [prefix, id]))
	combined.resize(1024, 1024, Image.INTERPOLATE_NEAREST)
	combined.save_png(absolute_dir.path_join("%s_combined.png" % prefix))


func run() -> void:
	print("FOOD_DISTRIBUTION,seed,type,total_mass,potential_energy,occupied_percent,components,component_median_cells,component_max_cells,start_mass,start_cells,start_objects,total_objects")
	for seed in SEEDS:
		var grid := WorldGenerator.generate(seed)
		var food := FoodSystem.new(grid)
		var occupied_any: Dictionary[int, bool] = {}
		for id in [FoodCatalog.BACTERIOPLANKTON, FoodCatalog.MICROALGAE, FoodCatalog.RICH_ORGANIC_MATTER]:
			var stats := resource_stats(grid, id)
			var components: Dictionary = stats.components
			var definition := FoodCatalog.get_definition(id)
			var resource_field := field_for_type(grid, id)
			for i in WorldGrid.COUNT:
				if resource_field[i] > 0.01:
					occupied_any[i] = true
			print("FOOD_DISTRIBUTION,%d,%s,%.1f,%.1f,%.2f,%d,%d,%d,%.1f,%d,%d,%d" % [
				seed, id, stats.mass, stats.mass * definition.energy_density,
				float(stats.occupied) / WorldGrid.COUNT * 100.0, components.count,
				components.median, components.max, stats.start_mass, stats.start_cells,
				stats.start_objects, grid.initial_food_objects.size() if id == FoodCatalog.RICH_ORGANIC_MATTER else 0])
		print("FOOD_EMPTY,%d,%.2f" % [seed, float(WorldGrid.COUNT - occupied_any.size()) / WorldGrid.COUNT * 100.0])
		print("FOOD_ENERGY,%d,%.1f" % [seed, food.total_potential_energy()])
		if seed == 52 and "--maps" in OS.get_cmdline_user_args():
			save_maps(grid, food, "simulation_refinement")
	quit()
