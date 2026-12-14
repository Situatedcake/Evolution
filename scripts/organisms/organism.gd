class_name Organism
extends RefCounted

const MOVEMENT_STRUCTURES: Array[String] = ["pseudopodia", "flagella", "cilia"]
const FEEDING_STRUCTURES: Array[String] = ["pseudopodia", "cilia"]

var genome: OrganismGenome
var phenotype: OrganismPhenotype
var stats: OrganismStats
var state: OrganismState
var biomass_energy := 0.0
var energy_at_birth := -1.0
var history := LifeHistory.new()
var _founder_genome: OrganismGenome
var founder_genome: OrganismGenome:
	get:
		return _founder_genome.clone() if _founder_genome != null else null
	set(value):
		_founder_genome = value.clone() if value != null else null
var mutation_history: Array[Dictionary] = []
var completed_lifetimes: Array[Dictionary] = []
var offspring_count := 0
var new_mutations := 0
var numeric_mutation_chance := 0.04
var structural_mutation_chance := 0.02
var adaptation_inheritance := 1.0
var reproduction_energy_fraction := 0.90
var reproduction_retry_remaining := 0.0
var hunger_streak := 0.0
var reproduction_neighbors := 0
var reproduction_rate_factor := 1.0
var _steering_stall := 0.0
var _search_time := 0.0
var _search_origin := Vector2.ZERO
var _search_distance := 0.0
var fatigue := 0.0
var emergency_effort := 0.0
var search_resets := 0
var unproductive_seconds := 0.0
var _steering_goal := Vector2(INF, INF)
var movement_history: Array[Vector2] = []
var _path_sample_time := 0.0
var _adaptation_time := 0.0
var _previous_conditions := Vector3.ZERO
var _has_previous_conditions := false
const PATH_SAMPLE_INTERVAL := 1.0
const PATH_MIN_DISTANCE := 5.0
const PATH_MAX_POINTS := 256
var behavior := OrganismBehavior.new()
var previous_position: Vector2
var position: Vector2
var action_time: Dictionary[int, float] = {}
var spent_energy := 0.0
var _usage: Dictionary[String, float] = {}


func _init(source: OrganismGenome, id: int, species: int, parent: int = 0, depth: int = 0) -> void:
	genome = source.clone()
	founder_genome = source
	phenotype = OrganismPhenotype.new(genome)
	stats = OrganismStats.new(genome, phenotype)
	biomass_energy = stats.body_radius * 2.0
	state = OrganismState.new(stats, id, species, 0.0, parent, depth)


func advance(dt: float, grid: WorldGrid, food: FoodSystem, rng: RandomNumberGenerator) -> void:
	if not state.alive:
		return
	# Adaptation may have lowered the lifespan since the previous step.
	if state.age >= stats.max_age:
		state.die(OrganismState.Death.OLD_AGE)
		return
	dt = minf(dt, stats.max_age - state.age)
	state.reproduction_energy_fraction = clampf(reproduction_energy_fraction, 0.0, 1.0)
	_usage.clear()
	behavior.rethink_in -= dt
	if behavior.rethink_in <= 0.0:
		stats.recalculate()
		behavior.decide(state, position, grid, food, rng)
		if behavior.sensed_light:
			_usage["photoreceptor"] = 1.0
	action_time[state.action] = action_time.get(state.action, 0.0) + dt
	_update_effort(dt)
	var travelled := move(dt, grid)
	_check_steering_progress(dt)
	_path_sample_time += dt
	if _path_sample_time >= PATH_SAMPLE_INTERVAL:
		_path_sample_time = fmod(_path_sample_time, PATH_SAMPLE_INTERVAL)
		if movement_history.is_empty() or movement_history.back().distance_to(position) >= PATH_MIN_DISTANCE:
			if movement_history.size() >= PATH_MAX_POINTS:
				movement_history.pop_front()
			movement_history.append(position)
	var i := grid.index_at(position)
	var basal_cost := state.spend_energy(stats.basal_energy_cost * dt)
	var movement_cost := state.spend_energy(stats.movement_energy_cost * travelled / maxf(stats.max_speed, 0.01))
	if state.action == OrganismState.Action.HUNT and travelled > 0.001:
		movement_cost += state.spend_energy(OrganismStats.PURSUIT_COST_PER_SECOND * dt)
	if emergency_effort > 0.0:
		movement_cost += state.spend_energy(emergency_effort * stats.movement_energy_cost * dt)
	var cost := basal_cost + movement_cost
	history.basal_energy_spent += basal_cost
	history.movement_energy_spent += movement_cost
	spent_energy += cost
	if cost > 0.0:
		food.deposit(cost * 0.04, 0.0, i)
	var food_before := history.food_energy
	var photo_before := history.photosynthesis_energy
	feed(dt, grid, food, i)
	var food_gained := history.food_energy - food_before
	# Rebuild divided tissue only from assimilated energy, retaining its value on death.
	var deficit := stats.body_radius * 2.0 - biomass_energy
	if deficit > 0.0 and state.energy > stats.max_energy * 0.4:
		var assimilated := food_gained + (history.photosynthesis_energy - photo_before)
		biomass_energy += state.spend_energy(minf(deficit, assimilated * 0.08))
	var thermal := stats.get_effective_temperature_stress(grid.temperature[i])
	var cold := thermal if grid.temperature[i] < stats.optimal_temperature else 0.0
	var heat := thermal - cold
	var toxicity := grid.toxicity(i)
	var chemical := stats.get_effective_chemical_stress(toxicity)
	var conditions := Vector3(grid.temperature[i] / 24.0, toxicity, grid.light[i])
	var environmental_change := conditions.distance_to(_previous_conditions) if _has_previous_conditions else 0.0
	_previous_conditions = conditions
	_has_previous_conditions = true
	var starving := state.energy < stats.max_energy * 0.1
	hunger_streak = hunger_streak + dt if state.energy < stats.max_energy * 0.28 else 0.0
	if genome.has_structure("protective_shell") and (thermal > 0.0 or chemical > 0.0):
		_usage["protective_shell"] = 1.0
	# Ограничение времени пластичности запасом энергии покрывает максимальную скорость затрат.
	var adapt_time := minf(dt, state.energy * 0.5)
	var adaptation := phenotype.update_adaptation(adapt_time, cold, heat, chemical, float(starving), grid.light[i])
	adaptation += phenotype.update_structures(adapt_time, _usage)
	spent_energy += state.spend_energy(adaptation)
	state.advance_age(dt)
	var damage_before := history.damage_received
	history.damage_received += state.damage(thermal * 2.4 * dt, OrganismState.Death.THERMAL_STRESS)
	history.damage_received += state.damage(chemical * 1.7 * dt, OrganismState.Death.CHEMICAL_DAMAGE)
	if state.energy <= 0.0:
		history.damage_received += state.damage(2.0 * dt, OrganismState.Death.STARVATION)
	if state.action == OrganismState.Action.REST and state.energy > stats.max_energy * 0.3:
		spent_energy += state.spend_energy(state.heal(0.8 * dt) * 0.65)
	reproduction_retry_remaining = maxf(0.0, reproduction_retry_remaining - dt)
	reproduction_rate_factor = clampf(state.health / maxf(stats.max_health, 0.01), 0.0, 1.0)
	reproduction_rate_factor /= 1.0 + 0.22 * float(maxi(0, reproduction_neighbors - 3)) + thermal + chemical
	var progress_before := state.division_progress
	if reproduction_retry_remaining <= 0.0 and state.energy >= stats.max_energy * reproduction_energy_fraction:
		var rate := lerpf(0.5, 2.0, stats.trait_factor("division_rate"))
		var chance := 1.0 - exp(-rate * dt)
		if rng.randf() < chance:
			state.division_progress += dt * reproduction_rate_factor / (chance * stats.division_time)
	if can_divide():
		state.action = OrganismState.Action.DIVIDE
	history.record_step(dt, travelled, starving, cold, heat, chemical, grid.light[i], _usage)
	_accumulate_experience(dt, travelled, food_gained, cold + heat, chemical,
		history.damage_received - damage_before, state.division_progress - progress_before, environmental_change)


func _accumulate_experience(dt: float, distance: float, food_energy: float,
		thermal: float, chemical: float, damage: float, division_gain: float, environmental_change: float) -> void:
	if not state.alive:
		return
	var plasticity := phenotype.get_plasticity_factor()
	_learn("mobility", distance * 0.0018 * plasticity)
	_learn("feeding_efficiency", food_energy * 0.012 * plasticity)
	_learn("metabolism", food_energy * 0.0084 * plasticity)
	_learn("thermotolerance", thermal * dt * 0.036 * plasticity)
	_learn("chemical_resistance", chemical * dt * 0.036 * plasticity)
	_learn("membrane_strength", damage * 0.06 * plasticity)
	if state.action == OrganismState.Action.EXPLORE or state.action == OrganismState.Action.SEEK_FOOD:
		_learn("sensitivity", distance * 0.0012 * plasticity)
	_learn("division_rate", division_gain * 1.2 * plasticity)
	_learn("plasticity", environmental_change * 0.24 * plasticity)
	if food_energy > 0.0:
		_learn("size", food_energy * 0.0036 * plasticity)
	_adaptation_time += dt
	if _adaptation_time < 5.0:
		return
	_adaptation_time = fmod(_adaptation_time, 5.0)
	var changed := false
	for id: String in phenotype.trait_experience:
		var bonus: int = phenotype.trait_bonus.get(id, 0)
		var specialization := maxf(0.0, genome.get_trait(id) + bonus - 4.0)
		var threshold := 1.0 + specialization * 0.36 + specialization * specialization * 0.08
		var adaptation_cost := 0.4 + specialization * 0.12
		if phenotype.trait_experience[id] >= threshold and bonus < 2 and genome.get_trait(id) + bonus < 10 and state.energy >= adaptation_cost:
			phenotype.trait_experience[id] -= threshold
			phenotype.trait_bonus[id] = bonus + 1
			spent_energy += state.spend_energy(adaptation_cost)
			changed = true
	if changed:
		stats.recalculate()
		if state.age >= stats.max_age:
			state.die(OrganismState.Death.OLD_AGE)


func _learn(id: String, amount: float) -> void:
	if amount > 0.0:
		# Level 9 needs 4.8 experience to reach 10.
		phenotype.trait_experience[id] = minf(5.0, phenotype.trait_experience.get(id, 0.0) + amount)


func advance_offscreen(dt: float, grid: WorldGrid, food: FoodSystem, rng: RandomNumberGenerator,
		attack_step: Callable = Callable()) -> void:
	behavior.background = true
	var remaining := dt
	var spatial_limit := grid.cell_size * 0.4 / maxf(1.0, stats.max_speed)
	var hunter := genome.get_structure_level("pseudopodia") >= 3
	var max_step := minf(0.1, spatial_limit)
	while remaining > 0.000001 and state.alive:
		var step_size := minf(remaining, max_step)
		advance(step_size, grid, food, rng)
		if hunter and attack_step.is_valid():
			attack_step.call(self, step_size)
		remaining -= step_size
	previous_position = position
	behavior.background = false


func _update_effort(dt: float) -> void:
	var searching := state.action == OrganismState.Action.EXPLORE or state.action == OrganismState.Action.SEEK_FOOD
	var urgent := state.action == OrganismState.Action.ESCAPE or (searching and (hunger_streak > 6.0 or state.energy < stats.max_energy * 0.15))
	var reserve := clampf(state.energy / (stats.max_energy * 0.12), 0.0, 1.0)
	emergency_effort = (1.0 - fatigue) * reserve if urgent and stats.max_speed > 0.0 else 0.0
	fatigue = clampf(fatigue + dt * (0.12 if urgent else -0.07), 0.0, 1.0)


func move(dt: float, grid: WorldGrid) -> float:
	var moving := false
	match state.action:
		OrganismState.Action.EXPLORE, OrganismState.Action.SEEK_LIGHT, OrganismState.Action.WANDER, OrganismState.Action.SEEK_FOOD, OrganismState.Action.ESCAPE, OrganismState.Action.HUNT:
			moving = true
	previous_position = position
	var target_speed := stats.max_speed if moving else 0.0
	var course := behavior.desired_direction
	if moving:
		var distance := position.distance_to(behavior.target)
		course = position.direction_to(behavior.target) if distance > 0.01 else state.direction
		course += behavior.sensors.separation.limit_length(1.0) * 0.45
		if state.action == OrganismState.Action.WANDER:
			target_speed *= 0.55
		elif state.action != OrganismState.Action.ESCAPE:
			target_speed = minf(target_speed, sqrt(2.0 * stats.acceleration * distance))
		if state.action != OrganismState.Action.ESCAPE:
			target_speed *= lerpf(0.65, 1.0, state.energy / stats.max_energy)
	if course.length_squared() < 0.0001:
		course = state.direction
	if moving and (state.action == OrganismState.Action.HUNT or state.action == OrganismState.Action.SEEK_FOOD):
		var alignment := maxf(0.0, state.direction.dot(course.normalized()))
		target_speed *= alignment * alignment
	state.speed = move_toward(state.speed, target_speed, stats.acceleration * dt)
	var turn_multiplier := 1.0 + emergency_effort
	var angle := rotate_toward(state.direction.angle(), course.angle(), stats.turn_speed * dt * turn_multiplier)
	state.direction = Vector2.from_angle(angle)
	var previous := position
	position = grid.bound_position(position + state.direction * state.speed * dt)
	var travelled := previous.distance_to(position)
	if travelled > 0.0:
		for id: String in MOVEMENT_STRUCTURES:
			if genome.has_structure(id):
				_usage[id] = 1.0
	return travelled


func _check_steering_progress(dt: float) -> void:
	# Detect closed paths even when alternating between different food targets.
	if state.action == OrganismState.Action.SEEK_FOOD or state.action == OrganismState.Action.EXPLORE:
		if _search_time == 0.0:
			_search_origin = previous_position
		_search_time += dt
		_search_distance += previous_position.distance_to(position)
		if _search_time >= 6.0:
			var trapped := position.distance_to(_search_origin) < maxf(_search_distance * 0.15, stats.body_radius * 0.5)
			if trapped and stats.max_speed > 0.0 and behavior.sensors.threat_id == 0:
				unproductive_seconds += _search_time
				_restart_search()
				return
			_search_time = 0.0
			_search_distance = 0.0
	else:
		_search_time = 0.0
		_search_distance = 0.0
	if state.action != OrganismState.Action.SEEK_FOOD and state.action != OrganismState.Action.HUNT:
		_steering_stall = 0.0
		_steering_goal = Vector2(INF, INF)
		return
	var goal := behavior.target
	if state.action == OrganismState.Action.HUNT:
		goal = Vector2(float(behavior.sensors.prey_id), -1.0)
	if goal != _steering_goal:
		_steering_goal = goal
		_steering_stall = 0.0
		return
	var progress := previous_position.distance_to(behavior.target) - position.distance_to(behavior.target)
	var in_attack_range := state.action == OrganismState.Action.HUNT and position.distance_squared_to(behavior.target) <= pow(stats.body_radius * 1.9 + 4.0, 2.0)
	_steering_stall = maxf(0.0, _steering_stall - dt * 2.0) if progress > dt * 0.4 or in_attack_range else _steering_stall + dt
	if _steering_stall < 4.0:
		return
	unproductive_seconds += _steering_stall
	_restart_search()


func _restart_search() -> void:
	search_resets += 1
	_search_time = 0.0
	_search_distance = 0.0
	if state.action == OrganismState.Action.SEEK_FOOD:
		behavior.failed_food_position = behavior.target
		behavior.retry_food_at = state.age + 8.0
		if behavior.target_key != null:
			behavior.sensors.memory.food.erase(behavior.target_key)
			behavior.target_key = null
	elif state.action == OrganismState.Action.HUNT:
		behavior.sensors.failed_prey_id = behavior.sensors.prey_id
		behavior.sensors.retry_prey_at = state.age + 8.0
	behavior.rethink_in = 0.0
	behavior.recovery_until = state.age + 1.2
	state.action = OrganismState.Action.EXPLORE
	_steering_stall = 0.0


func feed(dt: float, grid: WorldGrid, food: FoodSystem, i: int) -> void:
	if state.action == OrganismState.Action.FEED:
		var consumed_any := false
		var nearby_object: FoodObject = food.find_object(position, stats.body_radius + 12.0)
		var mass_budget := stats.digestion_rate * 6.0 * dt
		if nearby_object != null:
			mass_budget = _feed_type(nearby_object.food_type, mass_budget, food, i, nearby_object)
			consumed_any = mass_budget < stats.digestion_rate * 6.0 * dt
		for type_id in FoodCatalog.feeding_ids():
			if type_id == FoodCatalog.RICH_ORGANIC_MATTER or grid.get_food_amount(type_id, i) <= 0.0:
				continue
			if mass_budget <= 0.0 or state.energy >= stats.max_energy:
				break
			var before := mass_budget
			mass_budget = _feed_type(type_id, mass_budget, food, i)
			consumed_any = consumed_any or mass_budget < before
		# Scavengers may reach a carcass across a nearby grid-cell boundary.
		if genome.get_structure_level("pseudopodia") >= 3 and mass_budget > 0.0:
			var detritus_field := grid.get_food_field(FoodCatalog.DETRITUS)
			var center := grid.cell_at(position)
			var first_x := maxi(0, center.x - 2)
			var end_x := mini(WorldGrid.SIDE, center.x + 3)
			for y in range(maxi(0, center.y - 2), mini(WorldGrid.SIDE, center.y + 3)):
				if mass_budget <= 0.0 or state.energy >= stats.max_energy:
					break
				var row := y * WorldGrid.SIDE
				for neighbor_index in range(row + first_x, row + end_x):
					if mass_budget <= 0.0 or state.energy >= stats.max_energy:
						break
					if neighbor_index == i or detritus_field.amounts[neighbor_index] <= 0.0:
						continue
					var before := mass_budget
					mass_budget = _feed_type(FoodCatalog.DETRITUS, mass_budget, food, neighbor_index)
					consumed_any = consumed_any or mass_budget < before
		if consumed_any:
			for id: String in FEEDING_STRUCTURES:
				if genome.has_structure(id):
					_usage[id] = 1.0
	var photo := state.gain_energy(stats.get_photosynthesis_income(grid.light[i] * behavior.light_share) * dt)
	history.photosynthesis_energy += photo
	if photo > 0.0:
		_usage["chloroplasts"] = 1.0


func _feed_type(type_id: StringName, mass_budget: float, food: FoodSystem, i: int,
		object: FoodObject = null) -> float:
	if mass_budget <= 0.0 or state.energy >= stats.max_energy:
		return mass_budget
	var definition := FoodCatalog.get_definition(type_id)
	var feeding_modifier := 1.0
	var energy_per_mass := definition.energy_density * definition.digestibility * stats.feeding_efficiency * feeding_modifier
	if energy_per_mass <= 0.0:
		return mass_budget
	var deficit_mass := (stats.max_energy - state.energy) / energy_per_mass
	var capture := stats.capture_rate(type_id) / maxf(0.001, stats.digestion_rate * 6.0)
	var requested := minf(mass_budget * capture, deficit_mass)
	var raw_mass := food.consume_object(object.id, requested) if object != null else food.consume(i, requested, type_id)
	if raw_mass <= 0.0:
		return mass_budget
	var assimilated := state.gain_energy(stats.get_food_energy(raw_mass * definition.energy_density * definition.digestibility * feeding_modifier))
	history.record_food(type_id, raw_mass, assimilated)
	if type_id == FoodCatalog.DETRITUS:
		history.detritus_mass_ingested += raw_mass
	return maxf(0.0, mass_budget - raw_mass / capture)


func research_snapshot() -> Dictionary:
	return {
		"organism_id": state.organism_id, "parent_id": state.parent_id,
		"species_id": state.species_id, "generation": state.generation,
		"age": state.age, "energy": state.energy, "max_energy": stats.max_energy,
		"energy_at_birth": energy_at_birth if energy_at_birth >= 0.0 else state.energy,
		"health": state.health, "max_health": stats.max_health,
		"reproduction_progress": state.division_progress,
		"reproduction_energy_fraction": reproduction_energy_fraction, "action": state.action,
		"target": behavior.target, "speed": state.speed,
		"energy_income": history.food_energy + history.photosynthesis_energy,
		"energy_expenditure": spent_energy, "biomass_energy": biomass_energy,
		"founder_genome": founder_genome.get_traits(), "individual_genome": genome.get_traits(),
		"founder_structures": founder_genome.get_structures(),
		"structures": genome.get_structures(), "adaptation": phenotype.get_adaptations(),
		"trait_adaptation": phenotype.trait_bonus.duplicate(),
		"adaptation_experience": phenotype.trait_experience.duplicate(),
		"effective_stats": stats.get_stats(), "mutation_history": mutation_history.duplicate(true),
		"food_consumption": history.food_mass_by_type.duplicate(),
		"distance": history.distance, "offspring_count": offspring_count,
		"path": movement_history.duplicate(),
		"hunting": {"time": history.hunt_time, "search_time": history.hunt_search_time,
			"pursuit_time": history.hunt_pursuit_time, "contact_time": history.hunt_contact_time,
			"damage": history.predation_damage, "kills": history.prey_kills,
			"prey_energy_consumed": history.prey_energy_consumed,
			"prey_biomass_consumed": history.prey_biomass_consumed,
			"predation_energy": history.predation_energy,
			"attack_energy_spent": history.attack_energy_spent,
			"detritus_mass_ingested": history.detritus_mass_ingested},
		"energy_costs": {"basal": history.basal_energy_spent,
			"movement": history.movement_energy_spent, "total": spent_energy}
	}


func _diet_bias() -> Dictionary:
	# Only ingested algae select for additional chloroplasts. Light is not food.
	var algae := float(history.food_energy_by_type.get(FoodCatalog.MICROALGAE, 0.0))
	var rich := float(history.food_energy_by_type.get(FoodCatalog.RICH_ORGANIC_MATTER, 0.0))
	var bacteria := float(history.food_energy_by_type.get(FoodCatalog.BACTERIOPLANKTON, 0.0))
	var detritus := float(history.food_energy_by_type.get(FoodCatalog.DETRITUS, 0.0))
	var prey := history.predation_energy
	var total := algae + rich + bacteria + detritus + prey + history.photosynthesis_energy
	var denominator := maxf(total, 25.0)
	return {
		"chloroplasts": 5.0 * algae / denominator, "photoreceptor": 2.0 * (algae + history.photosynthesis_energy) / denominator,
		"pseudopodia": (3.0 * rich + 4.0 * prey + detritus) / denominator,
		"flagella": 2.0 * prey / denominator, "cilia": 3.0 * bacteria / denominator,
		"feeding_efficiency": (rich + bacteria + detritus) * 2.0 / denominator,
		"chemical_resistance": 2.0 * detritus / denominator,
		"mobility": 2.0 * prey / denominator, "sensitivity": 2.0 * prey / denominator,
	}


func _mutation_gene(rng: RandomNumberGenerator, genes: Array, structural: bool, direction: int, bias: Dictionary) -> String:
	var minimum := StructureCatalog.MIN_LEVEL if structural else OrganismGenome.MIN_TRAIT
	var maximum := StructureCatalog.MAX_LEVEL if structural else OrganismGenome.MAX_TRAIT
	var candidates: Array[String] = []
	var weights: Array[float] = []
	var total := 0.0
	for gene: String in genes:
		var level := genome.get_structure_level(gene) if structural else genome.get_trait(gene)
		if level + direction < minimum or level + direction > maximum:
			continue
		var weight := 1.0 + float(bias.get(gene, 0.0)) if direction > 0 else 1.0
		candidates.append(gene)
		weights.append(weight)
		total += weight
	if candidates.is_empty():
		return ""
	var roll := rng.randf() * total
	for index in candidates.size():
		roll -= weights[index]
		if roll <= 0.0:
			return candidates[index]
	return candidates.back()


func _mutate(rng: RandomNumberGenerator, simulation_time: float, parent_id: int, bias: Dictionary = {}) -> void:
	for structural in [false, true]:
		var chance := structural_mutation_chance if structural else numeric_mutation_chance
		if rng.randf() >= chance:
			continue
		var direction := 1 if rng.randi_range(0, 1) == 1 else -1
		var genes := Array(StructureCatalog.IDS) if structural else TraitCatalog.DATA.keys()
		var gene := _mutation_gene(rng, genes, structural, direction, bias)
		if gene.is_empty():
			direction = -direction
			gene = _mutation_gene(rng, genes, structural, direction, bias)
		if gene.is_empty():
			continue
		var before := genome.get_structure_level(gene) if structural else genome.get_trait(gene)
		if structural:
			genome.set_structure_level(gene, before + direction)
		else:
			genome.set_trait_value(gene, before + direction)
		_record_mutation("structural" if structural else "numeric", gene, before,
			before + direction, simulation_time, parent_id)
		mutation_history.back()["diet_bias"] = float(bias.get(gene, 0.0)) if direction > 0 else 0.0
	stats.recalculate()


func _record_mutation(type: String, gene: String, before: int, after: int,
		simulation_time: float, parent_id: int) -> void:
	new_mutations += 1
	mutation_history.append({"mutation_type": type, "gene_id": gene, "previous_value": before,
		"new_value": after, "organism_id": state.organism_id, "parent_id": parent_id,
		"generation": state.generation, "simulation_time": simulation_time})
	if mutation_history.size() > 64:
		mutation_history.pop_front()


func can_divide() -> bool:
	state.reproduction_energy_fraction = clampf(reproduction_energy_fraction, 0.0, 1.0)
	return reproduction_retry_remaining <= 0.0 and state.can_divide()


func defer_reproduction(simulation_time: float) -> void:
	state.division_progress = 0.0
	reproduction_retry_remaining = 5.0 + fmod(float(state.organism_id) * 0.618 + simulation_time * 0.13, 5.0)
	if state.action == OrganismState.Action.DIVIDE:
		state.action = OrganismState.Action.REST


func divide(id: int, grid: WorldGrid, rng: RandomNumberGenerator, simulation_time: float = 0.0) -> Organism:
	if not can_divide():
		return null
	var diet_bias := _diet_bias()
	var inherited := genome.clone()
	for trait_id: String in phenotype.trait_bonus:
		var inherited_bonus := roundi(float(phenotype.trait_bonus[trait_id]) * clampf(adaptation_inheritance, 0.0, 1.0))
		inherited.set_trait_value(trait_id, mini(10, inherited.get_trait(trait_id) + inherited_bonus))
	var parent_id := state.organism_id
	completed_lifetimes.append({"generation": state.generation, "age": state.age,
		"distance": history.distance, "food_energy": history.food_energy,
		"energy_income": history.food_energy + history.photosynthesis_energy,
		"energy_expenditure": spent_energy, "offspring_count": history.reproductions + 1,
		"trait_adaptation": phenotype.trait_bonus.duplicate(),
		"adaptation_experience": phenotype.trait_experience.duplicate()})
	if completed_lifetimes.size() > 64:
		completed_lifetimes.pop_front()
	var next_generation := state.generation + 1
	var child := Organism.new(inherited, id, state.species_id, parent_id, next_generation)
	child.founder_genome = _founder_genome
	child.numeric_mutation_chance = numeric_mutation_chance
	child.structural_mutation_chance = structural_mutation_chance
	child.adaptation_inheritance = adaptation_inheritance
	child.reproduction_energy_fraction = reproduction_energy_fraction
	child.mutation_history.assign(mutation_history.duplicate(true))
	var cost := state.spend_energy(stats.division_energy_cost)
	spent_energy += cost
	completed_lifetimes.back().energy_expenditure = spent_energy
	var energy_share := state.energy * 0.5
	biomass_energy *= 0.5
	child.biomass_energy = biomass_energy
	genome = inherited.clone()
	phenotype.genome = genome
	stats.genome = genome
	phenotype.reset()
	state.generation = next_generation
	state.age = 0.0
	_search_time = 0.0
	_search_distance = 0.0
	_steering_stall = 0.0
	search_resets = 0
	unproductive_seconds = 0.0
	fatigue = 0.0
	hunger_streak = 0.0
	new_mutations = 0
	_mutate(rng, simulation_time, parent_id, diet_bias)
	child._mutate(rng, simulation_time, parent_id, diet_bias)
	state.energy = energy_share
	child.state.energy = energy_share
	energy_at_birth = energy_share
	child.energy_at_birth = energy_share
	state.health = state.health
	var axis := Vector2.RIGHT.rotated(rng.randf() * TAU)
	var offset := axis * (stats.body_radius + child.stats.body_radius) * 1.05
	var candidate := position + offset
	if candidate.x < 0.0 or candidate.x >= grid.extent.x:
		offset.x = -offset.x
	if candidate.y < 0.0 or candidate.y >= grid.extent.y:
		offset.y = -offset.y
	child.position = grid.bound_position(position + offset)
	axis = offset.normalized()
	child.state.direction = axis
	state.direction = -axis
	state.division_progress = 0.0
	offspring_count += 1
	history = LifeHistory.new()
	spent_energy = 0.0
	action_time.clear()
	var chemical_signals := behavior.sensors.signals
	behavior = OrganismBehavior.new()
	behavior.sensors.signals = chemical_signals
	movement_history.clear()
	_path_sample_time = 0.0
	_adaptation_time = 0.0
	_has_previous_conditions = false
	return child





