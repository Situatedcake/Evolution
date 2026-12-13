class_name OrganismSensors
extends RefCounted

var memory := OrganismMemory.new()
var local_food := false
var danger := 0.0
var temperature := 0.0
var toxicity := 0.0
var brightness := 0.0
var neighbors := 0
var separation := Vector2.ZERO
var safest := Vector2.ZERO
var brightest := Vector2.ZERO
var explore := Vector2.ZERO
var gradient := Vector2.ZERO
var signals: ChemicalSignals
var spatial: Dictionary
var prey_id := 0
var prey_position := Vector2.ZERO
var threat_id := 0
var threat_position := Vector2.ZERO

func scan(state: OrganismState, point: Vector2, grid: WorldGrid, food: FoodSystem) -> void:
	var stats := state.stats
	var now := state.age
	var i := grid.index_at(point)
	memory.expire(now)
	temperature = grid.temperature[i]
	toxicity = grid.toxicity(i)
	danger = stats.get_effective_temperature_stress(temperature) + stats.get_effective_chemical_stress(toxicity)
	var sees_light := stats.structure_factor("photoreceptor") > 0.0
	brightness = grid.light[i] if sees_light else 0.0
	var safe_score := INF
	var light_score := -1.0
	var explore_score := -INF
	var radius := stats.detection_radius
	local_food = false
	gradient = Vector2.ZERO
	if signals != null:
		for id in FoodCatalog.IDS:
			var g := signals.gradient(id, point)
			if g.length() > lerpf(0.00015, 0.00001, stats.trait_factor("sensitivity")):
				gradient += g * FoodCatalog.get_energy_density(id)
	var gradient_direction := gradient.normalized()
	var phase := state.organism_id * 2.4 + floorf(now / 5.0) * 0.27
	for n in 9:
		var direction := Vector2.from_angle(phase + n * TAU / 8.0)
		var sample := point if n == 8 else grid.bound_position(point + radius * direction)
		var j := grid.index_at(sample)
		var risk := stats.get_effective_temperature_stress(grid.temperature[j]) + stats.get_effective_chemical_stress(grid.toxicity(j))
		if risk > 0.38:
			memory.remember(memory.danger, j, {"position":sample, "risk":risk}, now, 6)
		if n < 8:
			if risk < safe_score:
				safe_score = risk
				safest = sample
			if sees_light and grid.light[j] > light_score:
				light_score = grid.light[j]
				brightest = sample
			var novelty := direction.dot(state.direction) * 0.15 - risk + direction.dot(gradient_direction) * 0.3
			if memory.visited.has(j):
				novelty -= memory.confidence(memory.visited[j], now)
			if memory.danger.has(j):
				novelty -= memory.confidence(memory.danger[j], now)
			if novelty > explore_score:
				explore_score = novelty
				explore = sample
		for id in FoodCatalog.grid_ids():
			var mass := grid.get_food_amount(id, j)
			var key := j * 4 + FoodCatalog.IDS.find(id)
			if mass > 0.001:
				memory.remember(memory.food, key, {"position":sample,"id":id,"mass":mass,"risk":risk}, now, 12)
				if n == 8:
					local_food = true
			else:
				memory.food.erase(key)
	for key: int in memory.food.keys():
		if key < 0 and point.distance_to(memory.food[key].position) <= radius:
			var known := food.get_object(-key)
			if known == null or not known.available:
				memory.food.erase(key)
	var object: FoodObject = food.find_object(point, radius)
	if object != null and point.distance_to(object.position) <= radius:
		memory.remember(memory.food, -object.id, {"position":object.position,"id":object.food_type,"mass":object.current_mass,"risk":danger}, now, 12)
		local_food = local_food or point.distance_to(object.position) <= stats.body_radius + 12.0
	memory.remember(memory.visited, i, {"position":point}, now, 24)
	separation = Vector2.ZERO
	neighbors = 0
	prey_id = 0
	threat_id = 0
	var prey_distance := INF
	var threat_distance := INF
	var can_hunt := state.species_id == 3 or stats.genome.get_structure_level("pseudopodia") >= 3
	var first := grid.cell_at(point - Vector2.ONE * radius)
	var last := grid.cell_at(point + Vector2.ONE * radius)
	for y in range(first.y, last.y+1):
		for x in range(first.x, last.x+1):
			if not spatial.has(Vector2i(x,y)):
				continue
			for other: Organism in spatial[Vector2i(x,y)]:
				var offset := point - other.position
				if not other.state.alive or other.state.organism_id == state.organism_id or offset.length_squared() > radius * radius:
					continue
				neighbors += 1
				var distance := offset.length()
				if other.state.alive and other.state.species_id != state.species_id:
					if can_hunt and other.stats.body_radius <= stats.body_radius * 0.9 and distance < prey_distance:
						var travel_time := distance / maxf(0.01, stats.max_speed)
						var effective_damage := other.stats.get_received_damage(2.5 + stats.body_radius * 0.25)
						var kill_time := other.state.health / maxf(0.01, effective_damage)
						var detritus := FoodCatalog.get_definition(FoodCatalog.DETRITUS)
						var expected_energy := (other.biomass_energy + other.state.energy * 0.8) * detritus.digestibility * stats.feeding_efficiency
						var hunt_cost := travel_time * (stats.basal_energy_cost + stats.movement_energy_cost) + kill_time * (stats.basal_energy_cost + 0.4)
						if expected_energy > hunt_cost + 0.12 and state.energy > hunt_cost + 0.12:
							prey_id = other.state.organism_id
							prey_position = other.position
							prey_distance = distance
					if (other.state.species_id == 3 or other.genome.get_structure_level("pseudopodia") >= 3) and other.stats.body_radius > stats.body_radius * 1.1 and distance < threat_distance:
						threat_id = other.state.organism_id
						threat_position = other.position
						threat_distance = distance
				var clearance := stats.body_radius + other.stats.body_radius
				separation += offset.normalized() * maxf(0.0, 1.0-offset.length()/clearance)
				if neighbors >= 12:
					return

