extends RefCounted

const LIMITS := [150, 300, 500, 1000]
const FOOD_FACTORS := [0.65, 1.0, 1.35]
const Settlement := preload("res://scripts/core/world_settlement.gd")
const DISTRIBUTION_DEMO := 0
const DISTRIBUTION_COLONIES := 1
const DISTRIBUTION_UNIFORM := 2


static func preset(index: int, seed_value: int) -> Dictionary:
	match index:
		0:
			return {"seed": 52, "limit": 150, "player": 25, "passive": 18, "predator": 4, "food": 1, "cannibalism_enabled": false, "distribution": DISTRIBUTION_DEMO, "safe_start": false}
		1:
			return {"seed": seed_value, "limit": 150, "player": 25, "passive": 40, "predator": 4, "food": 1, "cannibalism_enabled": false, "distribution": DISTRIBUTION_COLONIES, "safe_start": true}
		3:
			return {"seed": seed_value, "limit": 1000, "player": 50, "passive": 250, "predator": 20, "food": 1, "cannibalism_enabled": false, "distribution": DISTRIBUTION_COLONIES, "safe_start": true}
	return {"seed": seed_value, "limit": 300, "player": 25, "passive": 80, "predator": 8, "food": 1, "cannibalism_enabled": false, "distribution": DISTRIBUTION_COLONIES, "safe_start": true}


static func initial_count(config: Dictionary) -> int:
	return int(config.get("player", 0)) + int(config.get("passive", 0)) + int(config.get("predator", 0))


static func is_valid(config: Dictionary) -> bool:
	for key in ["seed", "limit", "player", "passive", "predator", "food"]:
		if not config.has(key) or typeof(config[key]) != TYPE_INT:
			return false
	# v2.7.1 dictionaries remain valid and retain the local layout.
	if config.has("distribution"):
		if typeof(config.distribution) != TYPE_INT or config.distribution not in [0, 1, 2]:
			return false
	if config.has("cannibalism_enabled") and typeof(config.cannibalism_enabled) != TYPE_BOOL:
		return false
	if config.has("safe_start") and typeof(config.safe_start) != TYPE_BOOL:
		return false
	if int(config.get("distribution", 0)) == DISTRIBUTION_DEMO and bool(config.get("safe_start", false)):
		return false
	return (
		config.seed >= 0 and config.seed <= 2147483647
		and config.limit in LIMITS
		and config.player >= 5 and config.player <= 100
		and config.passive >= 0 and config.passive <= 300
		and config.predator >= 0 and config.predator <= 40
		and config.food >= 0 and config.food < FOOD_FACTORS.size()
		and initial_count(config) <= config.limit
	)


# Apply only to the initial world, before FoodSystem indexes its resources.
# Normal preserves existing food stocks; only non-demo worlds receive the new initial detritus.
static func apply_food(grid: WorldGrid, config: Dictionary) -> void:
	if config.is_empty() or not is_valid(config):
		return
	_seed_initial_detritus(grid, config)
	if config.food == 1:
		return
	var factor: float = FOOD_FACTORS[config.food]
	for id in [FoodCatalog.BACTERIOPLANKTON, FoodCatalog.MICROALGAE]:
		var field := grid.get_food_field(id)
		var ceiling := FoodCatalog.get_definition(id).max_local_capacity
		for i in WorldGrid.COUNT:
			var capacity := minf(field.capacities[i] * factor, maxf(ceiling, field.capacities[i]))
			field.capacities[i] = capacity
			field.amounts[i] = minf(field.amounts[i] * factor, capacity)
	var rich_ceiling := FoodCatalog.get_definition(FoodCatalog.RICH_ORGANIC_MATTER).max_local_capacity
	for item: FoodObject in grid.initial_food_objects:
		if item.food_type == FoodCatalog.RICH_ORGANIC_MATTER:
			item.initial_mass = minf(item.initial_mass * factor, maxf(rich_ceiling, item.initial_mass))
			item.current_mass = item.initial_mass
			item.available = item.current_mass > 0.0


# Modest, initial external resource stock. Legacy/demo is untouched.
# Call only during world generation, before FoodSystem is constructed.
static func _seed_initial_detritus(grid: WorldGrid, config: Dictionary) -> void:
	if int(config.get("distribution", DISTRIBUTION_DEMO)) == DISTRIBUTION_DEMO:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(config.seed) + 818173
	var factor: float = FOOD_FACTORS[config.food]
	# Irregular seed patches with different radii and orientation.
	for sy in 8:
		for sx in 8:
			var anchor := Vector2i(sx * 32 + rng.randi_range(3, 28), sy * 32 + rng.randi_range(3, 28))
			var radius := rng.randf_range(1.2, 3.2)
			var aspect := rng.randf_range(0.55, 1.0)
			var rotation := rng.randf_range(0.0, TAU)
			var density := rng.randf_range(4.0, 12.0) * factor
			for y in range(-4, 5):
				for x in range(-4, 5):
					var offset := Vector2(x, y).rotated(rotation)
					var distance := Vector2(offset.x, offset.y / aspect).length()
					var irregular_radius := radius * rng.randf_range(0.80, 1.18)
					if distance >= irregular_radius:
						continue
					var point := anchor + Vector2i(x, y)
					if point.x < 0 or point.y < 0 or point.x >= WorldGrid.SIDE or point.y >= WorldGrid.SIDE:
						continue
					var index := point.y * WorldGrid.SIDE + point.x
					var amount := density * (1.0 - distance / irregular_radius)
					var old := grid.get_food_amount(FoodCatalog.DETRITUS, index)
					if old < amount:
						grid.add_food(FoodCatalog.DETRITUS, index, amount - old)
						grid.disturbed[index] = true


# Legacy callers and the explicit demo keep the original spawn sequence.
static func seed_manager(manager: SimulationManager, genome: OrganismGenome, config: Dictionary,
		legacy_passive: int = 18, legacy_predator: int = 4) -> void:
	if config.is_empty() or not is_valid(config):
		manager.seed_population(genome, 25, 1, manager.grid.center)
		manager.seed_demo_ecosystem(legacy_passive, legacy_predator)
		return
	manager.cannibalism_enabled = config.get("cannibalism_enabled", false)
	manager.population_limit = config.limit
	manager.seed_population(genome, config.player, 1, manager.grid.center)
	var distribution: int = int(config.get("distribution", DISTRIBUTION_DEMO))
	if distribution == DISTRIBUTION_DEMO:
		manager.seed_demo_ecosystem(config.passive, config.predator)
	else:
		Settlement.populate(manager, config.seed, config.passive, config.predator,
			distribution, bool(config.get("safe_start", true)))
