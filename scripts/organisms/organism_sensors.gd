class_name OrganismSensors
extends RefCounted

var allow_cannibalism := false
var fallback_prey := false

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
var failed_prey_id := 0
var retry_prey_at := 0.0
var vulnerable_prey := false
var prey_position := Vector2.ZERO
var threat_id := 0
var threat_position := Vector2.ZERO
var passive_food_target := Vector2.ZERO
var passive_food_score := 0.0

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
	vulnerable_prey = false
	fallback_prey = false
	var fallback_id := 0
	var fallback_position := Vector2.ZERO
	var fallback_distance := INF
	var may_cannibalize := allow_cannibalism and not local_food and memory.food.is_empty()
	threat_id = 0
	var prey_distance := INF
	var threat_distance := INF
	var can_hunt := stats.genome.get_structure_level("pseudopodia") >= 3
	var first := grid.cell_at(point - Vector2.ONE * radius)
	var last := grid.cell_at(point + Vector2.ONE * radius)
	for y in range(first.y, last.y+1):
		for x in range(first.x, last.x+1):
			var nearby = spatial.get(Vector2i(x, y))
			if nearby == null:
				continue
			for other: Organism in nearby:
				var offset := point - other.position
				if not other.state.alive or other.state.organism_id == state.organism_id or offset.length_squared() > radius * radius:
					continue
				neighbors += 1
				var distance := offset.length()
				var other_lineage := other.state.species_id != state.species_id
				var close_relative := other.state.parent_id == state.organism_id or state.parent_id == other.state.organism_id or (state.parent_id > 0 and state.parent_id == other.state.parent_id)
				var eligible_fallback := may_cannibalize and not other_lineage and not close_relative
				if other_lineage or eligible_fallback:
					if can_hunt and (now >= retry_prey_at or failed_prey_id != other.state.organism_id) and other.stats.body_radius <= stats.body_radius * 0.9 and distance < (prey_distance if other_lineage else fallback_distance):
						var travel_time := distance / maxf(0.01, stats.max_speed)
						var effective_damage := other.stats.get_received_damage(stats.attack_damage_per_second())
						var kill_time := other.state.health / maxf(0.01, effective_damage)
						var detritus := FoodCatalog.get_definition(FoodCatalog.DETRITUS)
						var expected_energy := (other.biomass_energy + other.state.energy * 0.8) * detritus.digestibility * stats.feeding_efficiency * OrganismStats.PREY_ASSIMILATION_FACTOR
						var hunt_cost := travel_time * (stats.basal_energy_cost + stats.movement_energy_cost + OrganismStats.PURSUIT_COST_PER_SECOND) + kill_time * (stats.basal_energy_cost + OrganismStats.ATTACK_COST_PER_SECOND)
						if expected_energy > hunt_cost + 0.12 and state.energy > hunt_cost + 0.12:
							if other_lineage:
								prey_id = other.state.organism_id
								vulnerable_prey = other.state.health < other.stats.max_health * 0.35
								prey_position = other.position
								prey_distance = distance
							else:
								fallback_id = other.state.organism_id
								fallback_position = other.position
								fallback_distance = distance
					# Distant, satiated foragers should not interrupt every division attempt.
					var imminent := distance <= (stats.body_radius + other.stats.body_radius) * 2.0 or other.state.action == OrganismState.Action.HUNT or other.state.energy < other.stats.max_energy * 0.55
					if imminent and other.genome.get_structure_level("pseudopodia") >= 3 and other.stats.body_radius > stats.body_radius * 1.1 and distance < threat_distance:
						threat_id = other.state.organism_id
						threat_position = other.position
						threat_distance = distance
				var clearance := stats.body_radius + other.stats.body_radius
				if neighbors <= 12:
					separation += offset.normalized() * maxf(0.0, 1.0-offset.length()/clearance)
				# A crowded group must not hide profitable prey from a hunter.
				if neighbors >= 12 and not can_hunt:
					return
	if prey_id == 0 and fallback_id != 0:
		prey_id = fallback_id
		prey_position = fallback_position
		fallback_prey = true


# A bounded local scan, no chemical-gradient or memory-table work. Neighbor
# lookup uses the same spatial index as the full policy, never camera bounds.
func scan_passive(state: OrganismState, point: Vector2, grid: WorldGrid, food: FoodSystem) -> void:
	var stats := state.stats
	var i := grid.index_at(point)
	var sees_light := stats.structure_factor("photoreceptor") > 0.0
	temperature = grid.temperature[i]
	toxicity = grid.toxicity(i)
	danger = stats.get_effective_temperature_stress(temperature) + stats.get_effective_chemical_stress(toxicity)
	brightness = grid.light[i] if sees_light else 0.0
	local_food = _passive_food_rate(stats, grid, i) > 0.0
	passive_food_target = point
	passive_food_score = 0.0
	gradient = Vector2.ZERO
	safest = point
	brightest = point
	explore = point
	var safe_score := danger
	var light_score := brightness - danger * 0.7
	var explore_score := -INF
	var radius := stats.detection_radius
	var phase := float(state.organism_id) * 2.399963 + floorf(state.age / 3.0) * 0.63
	for n in 8:
		var direction := Vector2.from_angle(phase + float(n) * TAU / 8.0)
		var sample := grid.bound_position(point + radius * direction)
		if sample.distance_squared_to(point) < 1.0:
			continue
		var j := grid.index_at(sample)
		var risk := stats.get_effective_temperature_stress(grid.temperature[j]) + stats.get_effective_chemical_stress(grid.toxicity(j))
		if risk < safe_score:
			safe_score = risk
			safest = sample
		if sees_light:
			var score := grid.light[j] - risk * 0.7
			if grid.light[j] > brightness and score > light_score:
				light_score = score
				brightest = sample
		if j != i:
			var rate := _passive_food_rate(stats, grid, j) - risk * 2.0
			if rate > passive_food_score:
				passive_food_score = rate
				passive_food_target = sample
		var novelty := direction.dot(state.direction) * 0.12 - risk - (0.25 if j == i else 0.0)
		if novelty > explore_score:
			explore_score = novelty
			explore = sample
	var object := food.find_object(point, maxf(radius, stats.body_radius + 12.0))
	if object != null:
		var distance := point.distance_to(object.position)
		if distance <= stats.body_radius + 12.0:
			local_food = true
		elif distance <= radius:
			var definition := FoodCatalog.get_definition(object.food_type)
			var j := grid.index_at(object.position)
			var risk := stats.get_effective_temperature_stress(grid.temperature[j]) + stats.get_effective_chemical_stress(grid.toxicity(j))
			var rate := minf(object.current_mass * 0.5, stats.capture_rate(object.food_type)) * definition.energy_density * definition.digestibility * stats.feeding_efficiency - risk * 2.0
			if rate > passive_food_score:
				passive_food_score = rate
				passive_food_target = object.position
	# Clear old hunting information: a non-hunter must not keep stale prey.
	prey_id = 0
	threat_id = 0
	neighbors = 0
	separation = Vector2.ZERO
	var nearest_threat := INF
	var first := grid.cell_at(point - Vector2.ONE * radius)
	var last := grid.cell_at(point + Vector2.ONE * radius)
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var nearby = spatial.get(Vector2i(x, y))
			if nearby == null:
				continue
			for other: Organism in nearby:
				if not other.state.alive or other.state.organism_id == state.organism_id:
					continue
				var offset := point - other.position
				var distance_squared := offset.length_squared()
				if distance_squared > radius * radius:
					continue
				neighbors += 1
				var is_hunter := other.genome.get_structure_level("pseudopodia") >= 3
				var reach := (stats.body_radius + other.stats.body_radius) * 2.0
				var imminent := distance_squared <= reach * reach or other.state.action == OrganismState.Action.HUNT or other.state.energy < other.stats.max_energy * 0.55
				if is_hunter and imminent and other.state.species_id != state.species_id and other.stats.body_radius > stats.body_radius * 1.1 and distance_squared < nearest_threat:
					nearest_threat = distance_squared
					threat_id = other.state.organism_id
					threat_position = other.position
				if neighbors <= 12:
					var clearance := stats.body_radius + other.stats.body_radius
					separation += offset.normalized() * maxf(0.0, 1.0 - sqrt(distance_squared) / clearance)


func _passive_food_rate(stats: OrganismStats, grid: WorldGrid, index: int) -> float:
	var best := 0.0
	for id in FoodCatalog.grid_ids():
		var mass := grid.get_food_amount(id, index)
		if mass <= 0.001:
			continue
		var definition := FoodCatalog.get_definition(id)
		var rate := minf(mass * 0.5, stats.capture_rate(id)) * definition.energy_density * definition.digestibility * stats.feeding_efficiency
		best = maxf(best, rate)
	return best
