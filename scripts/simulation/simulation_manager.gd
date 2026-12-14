class_name SimulationManager
extends RefCounted

signal environment_changed(indices: Array[int])
signal organism_removed(id: int)
signal detritus_deposited(point: Vector2, mass: float)
signal organism_added(id: int)
signal cell_divided(parent_id: int, child_id: int)

var grid: WorldGrid
var food: FoodSystem
var environment: EnvironmentSystem
var rng := RandomNumberGenerator.new()
var organisms: Dictionary[int, Organism] = {}
var lineage: Dictionary[int, int] = {}
var death_causes: Dictionary[OrganismState.Death, int] = {}
var spatial: Dictionary[Vector2i, Array] = {}
var births := 0
var deaths := 0
var simulation_time := 0.0
var paused := false
var speed := 1.0
var steps_per_second := 20
var offscreen_update_interval := 1.0
var offscreen_biology_enabled := false
var frame_budget_usec := 0 # Unlimited in deterministic throughput probes.
var max_steps_per_frame := 8
var max_backlog_seconds := 2.0
var dropped_simulation_time := 0.0
var population_limit := 150
var population_limit_hits := 0
var mutation_count := 0
var highest_generation := 0
var predation_attacks := 0
var death_records: Array[Dictionary] = []
var births_by_species: Dictionary = {}
var deaths_by_species: Dictionary = {}
var mutation_events: Array[Dictionary] = []
var statistics_history: Array[Dictionary] = []
var population_genomes: Dictionary = {}
var population_structures: Dictionary = {}
var population_counts: Dictionary = {}
var _statistics_time := 0.0
var _visible_bounds := Rect2()
var _visibility_culling_enabled := false
var _accumulator := 0.0
var _environment_time := 0.0
var _next_id := 1
var _birth_queue: Array[Organism] = []
var _death_queue: Array[Organism] = []
var _organism_cells: Array[Organism] = []
var _offscreen_elapsed: Dictionary[int, float] = {}
var _offscreen_delay: Dictionary[int, float] = {}
var _last_advance_steps := 0
var effective_speed := 0.0
var _batch_environment_signals := false
var _batched_environment_indices: Dictionary[int, bool] = {}


func _init(source: WorldGrid, world_seed: int) -> void:
	grid = source
	food = FoodSystem.new(grid)
	environment = EnvironmentSystem.new(grid, food)
	rng.seed = world_seed


func advance(real_delta: float) -> void:
	_last_advance_steps = 0
	effective_speed = 0.0
	if paused or real_delta <= 0.0 or not is_finite(real_delta):
		return
	_accumulator += real_delta * speed
	if _accumulator > max_backlog_seconds:
		dropped_simulation_time += _accumulator - max_backlog_seconds
		_accumulator = max_backlog_seconds
	var dt := 1.0 / clampi(steps_per_second, 1, 120)
	_batch_environment_signals = true
	_batched_environment_indices.clear()
	var started := Time.get_ticks_usec()
	while _accumulator + 1e-10 >= dt and _last_advance_steps < maxi(1, max_steps_per_frame):
		_accumulator = maxf(0.0, _accumulator - dt)
		step(dt, true)
		_last_advance_steps += 1
		if frame_budget_usec > 0 and Time.get_ticks_usec() - started >= frame_budget_usec:
			break
	_batch_environment_signals = false
	if not _batched_environment_indices.is_empty():
		environment_changed.emit(_batched_environment_indices.keys())
	effective_speed = float(_last_advance_steps) * dt / real_delta


func seed_population(genome: OrganismGenome, count: int, species: int, origin: Vector2, scatter_radius: float = -1.0) -> void:
	var available := maxi(0, population_limit - organisms.size())
	var requested := maxi(0, count)
	if requested > available:
		population_limit_hits += requested - available
	var spread := grid.cell_size * 3.8 if scatter_radius < 0.0 else scatter_radius
	for n in mini(requested, available):
		# Keep legacy RNG order and arithmetic for the demonstration.
		var offset := Vector2.RIGHT.rotated(rng.randf() * TAU) * sqrt(rng.randf())
		if scatter_radius < 0.0:
			offset = offset * grid.cell_size * 3.8
		else:
			offset *= spread
		var cell := Organism.new(genome, _next_id, species)
		_next_id += 1
		cell.state.energy = cell.stats.max_energy * rng.randf_range(0.52, 0.74)
		cell.energy_at_birth = cell.state.energy
		cell.state.direction = Vector2.RIGHT.rotated(rng.randf() * TAU)
		cell.position = grid.bound_position(origin + offset)
		cell.behavior.target = grid.bound_position(cell.position + cell.state.direction * grid.cell_size)
		cell.behavior.rethink_in = rng.randf_range(0.0, 0.5)
		register(cell)


# Shared founding genomes: identical to the legacy scenario.
static func make_passive_genome() -> OrganismGenome:
	var passive := OrganismGenome.new()
	for id: String in TraitCatalog.DATA:
		passive.set_trait_value(id, 3)
	passive.set_trait_value("size", 2)
	passive.set_trait_value("mobility", 2)
	passive.set_structure_level("chloroplasts", 3)
	passive.set_structure_level("photoreceptor", 2)
	return passive


static func make_predator_genome() -> OrganismGenome:
	var predator := OrganismGenome.new()
	for id: String in TraitCatalog.DATA:
		predator.set_trait_value(id, 3)
	predator.set_trait_value("size", 7)
	predator.set_trait_value("feeding_efficiency", 8)
	predator.set_trait_value("metabolism", 2)
	predator.set_trait_value("mobility", 6)
	predator.set_trait_value("sensitivity", 6)
	predator.set_structure_level("pseudopodia", 4)
	predator.set_structure_level("flagella", 3)
	return predator


func seed_demo_ecosystem(passive_count: int = 18, predator_count: int = 4) -> void:
	seed_population(make_passive_genome(), passive_count, 2, grid.center + Vector2(220.0, 0.0))
	var layout := RandomNumberGenerator.new()
	layout.seed = rng.seed + 739391
	preload("res://scripts/core/world_settlement.gd").seed_packs(self, predator_count, layout, 0.0, true)



func register(cell: Organism) -> void:
	if cell.energy_at_birth < 0.0:
		cell.energy_at_birth = cell.state.energy
	cell.behavior.sensors.signals = environment.signals
	highest_generation = maxi(highest_generation, cell.state.generation)
	organisms[cell.state.organism_id] = cell
	_organism_cells.append(cell)
	cell.previous_position = cell.position
	_offscreen_elapsed[cell.state.organism_id] = 0.0
	_offscreen_delay[cell.state.organism_id] = rng.randf() * maxf(offscreen_update_interval, 0.01)
	lineage[cell.state.organism_id] = cell.state.parent_id
	var bucket := grid.cell_at(cell.position)
	if not spatial.has(bucket):
		spatial[bucket] = []
	spatial[bucket].append(cell)
	organism_added.emit(cell.state.organism_id)


func move_index(cell: Organism, previous: Vector2i) -> void:
	var current := grid.cell_at(cell.position)
	if current == previous:
		return
	remove_from_bucket(cell, previous)
	if not spatial.has(current):
		spatial[current] = []
	spatial[current].append(cell)


func set_visible_bounds(bounds: Rect2, enabled: bool = true) -> void:
	_visible_bounds = bounds
	_visibility_culling_enabled = enabled


func remove_from_bucket(cell: Organism, key: Vector2i) -> void:
	spatial[key].erase(cell)
	if spatial[key].is_empty():
		spatial.erase(key)


func _attack(hunter: Organism, delta: float) -> void:
	if not hunter.state.alive or hunter.state.action != OrganismState.Action.HUNT \
			or hunter.genome.get_structure_level("pseudopodia") < 3:
		return
	hunter.history.hunt_time += delta
	var prey: Organism = organisms.get(hunter.behavior.sensors.prey_id)
	if prey == null or prey == hunter or not prey.state.alive:
		hunter.history.hunt_search_time += delta
		return
	if prey.state.species_id == hunter.state.species_id:
		if not cannibalism_enabled or not hunter.behavior.sensors.fallback_prey or hunter.hunger_streak < 20.0 \
				or hunter.state.energy >= hunter.stats.max_energy * 0.28 \
				or not hunter.behavior.sensors.memory.food.is_empty():
			return
		var index := grid.index_at(hunter.position)
		for resource in FoodCatalog.grid_ids():
			if grid.get_food_amount(resource, index) > 0.001:
				return
		if food.find_object(hunter.position, hunter.stats.detection_radius) != null:
			return
	if prey.stats.body_radius > hunter.stats.body_radius * 0.9:
		hunter.history.hunt_search_time += delta
		return
	var reach := hunter.stats.body_radius + prey.stats.body_radius + 4.0
	if hunter.position.distance_squared_to(prey.position) > reach * reach:
		hunter.history.hunt_pursuit_time += delta
		return
	hunter.history.hunt_contact_time += delta
	var required := OrganismStats.ATTACK_COST_PER_SECOND * delta
	if hunter.state.energy + 1e-8 < required:
		return
	var attack_spent := hunter.state.spend_energy(required)
	hunter.history.attack_energy_spent += attack_spent
	hunter.spent_energy += attack_spent
	predation_attacks += 1
	var strength := hunter.stats.attack_damage_per_second()
	var damage := prey.state.damage(strength * delta, OrganismState.Death.PREDATION)
	prey.history.damage_received += damage
	hunter.history.predation_damage += damage
	if not prey.state.alive and prey.state.death_cause == OrganismState.Death.PREDATION:
		hunter.history.prey_kills += 1
		_transfer_prey_energy(hunter, prey)


func _transfer_prey_energy(hunter: Organism, prey: Organism) -> float:
	var efficiency := FoodCatalog.get_definition(FoodCatalog.DETRITUS).digestibility * hunter.stats.feeding_efficiency * OrganismStats.PREY_ASSIMILATION_FACTOR
	if efficiency <= 0.0 or hunter.state.energy >= hunter.stats.max_energy:
		return 0.0
	var carcass_energy := maxf(0.0, prey.biomass_energy) + maxf(0.0, prey.state.energy) * 0.8
	var raw_budget := minf(carcass_energy, (hunter.stats.max_energy - hunter.state.energy) / efficiency)
	if raw_budget <= 0.0:
		return 0.0
	var biomass_taken := minf(prey.biomass_energy, raw_budget)
	prey.biomass_energy = maxf(0.0, prey.biomass_energy - biomass_taken)
	var energy_budget := maxf(0.0, raw_budget - biomass_taken)
	var prey_energy_taken := minf(prey.state.energy, energy_budget / 0.8)
	prey.state.energy = maxf(0.0, prey.state.energy - prey_energy_taken)
	var consumed_energy := biomass_taken + prey_energy_taken * 0.8
	var gained := hunter.state.gain_energy(consumed_energy * efficiency)
	hunter.history.prey_energy_consumed += consumed_energy
	hunter.history.prey_biomass_consumed += biomass_taken
	hunter.history.predation_energy += gained
	hunter.history.food_energy += gained
	hunter.history.food_mass_by_type[&"prey"] = hunter.history.food_mass_by_type.get(&"prey", 0.0) + consumed_energy
	hunter.history.food_energy_by_type[&"prey"] = hunter.history.food_energy_by_type.get(&"prey", 0.0) + gained
	return gained


func _record_new_mutations(cell: Organism) -> void:
	mutation_count += cell.new_mutations
	for index in range(cell.mutation_history.size() - cell.new_mutations, cell.mutation_history.size()):
		mutation_events.append(cell.mutation_history[index].duplicate(true))
		if mutation_events.size() > 4096:
			mutation_events.pop_front()
	cell.new_mutations = 0


func _collect_statistics() -> void:
	var totals: Dictionary = {}
	var structure_totals: Dictionary = {}
	var counts: Dictionary = {}
	var maximum_generation := 0
	for cell: Organism in _organism_cells:
		var species := cell.state.species_id
		counts[species] = counts.get(species, 0) + 1
		maximum_generation = maxi(maximum_generation, cell.state.generation)
		if not totals.has(species):
			totals[species] = {}
			structure_totals[species] = {}
		for trait_id: String in TraitCatalog.DATA:
			totals[species][trait_id] = totals[species].get(trait_id, 0.0) + cell.genome.get_trait(trait_id)
		for structure_id: String in StructureCatalog.IDS:
			structure_totals[species][structure_id] = structure_totals[species].get(structure_id, 0.0) + cell.genome.get_structure_level(structure_id)
	population_genomes.clear()
	population_structures.clear()
	population_counts = counts
	for species in totals:
		var mean: Dictionary = {}
		for trait_id in totals[species]:
			mean[trait_id] = totals[species][trait_id] / counts[species]
		population_genomes[species] = mean
		var mean_structures: Dictionary = {}
		for structure_id in structure_totals[species]:
			mean_structures[structure_id] = structure_totals[species][structure_id] / counts[species]
		population_structures[species] = mean_structures
	var food_mass: Dictionary = {}
	for food_id in FoodCatalog.grid_ids():
		food_mass[food_id] = grid.total_food_amount(food_id)
	for object in food.objects_by_id.values():
		if object.available:
			food_mass[object.food_type] = food_mass.get(object.food_type, 0.0) + object.current_mass
	var food_energy := 0.0
	for food_id in food_mass:
		food_energy += food_mass[food_id] * FoodCatalog.get_energy_density(food_id)
	statistics_history.append({"time": simulation_time, "population": organisms.size(),
		"species": counts.duplicate(), "births": births, "deaths": deaths,
		"death_causes": death_causes.duplicate(), "maximum_generation": maximum_generation,
		"highest_generation": highest_generation,
		"mutation_count": mutation_count, "predation_attacks": predation_attacks,
		"mean_genomes": population_genomes.duplicate(true), "mean_structures": population_structures.duplicate(true),
		"consumed_mass": food.consumed_mass.duplicate(), "food_mass": food_mass,
		"food_energy": food_energy, "births_by_species": births_by_species.duplicate(),
		"deaths_by_species": deaths_by_species.duplicate()})
	if statistics_history.size() > 256:
		statistics_history.pop_front()


func nearest(point: Vector2, radius: float) -> Organism:
	var first := grid.cell_at(point - Vector2.ONE * radius)
	var last := grid.cell_at(point + Vector2.ONE * radius)
	var limit := radius * radius
	var found: Organism
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for cell: Organism in spatial.get(Vector2i(x, y), []):
				var distance := point.distance_squared_to(cell.position)
				if distance <= limit:
					limit = distance
					found = cell
	return found


var cannibalism_enabled := false
var _division_priority := 0
var remains_delay := 0.0
const MAX_PENDING_REMAINS := 4096
var pending_remains: Array[Dictionary] = []
var pending_detritus_mass := 0.0
var detritus_mass_released := 0.0
var detritus_mass_overflow := 0.0


func step(dt: float, defer_environment_signal: bool = false) -> void:
	simulation_time += dt
	while not pending_remains.is_empty() and float(pending_remains[0].ready_at) <= simulation_time:
		var entry: Dictionary = pending_remains.pop_front()
		pending_detritus_mass = maxf(0.0, pending_detritus_mass - float(entry.mass))
		_deposit_remains(entry.point, entry.mass, entry.record)
	for cell: Organism in _organism_cells:
		var cell_delta := dt
		var id := cell.state.organism_id
		if _visibility_culling_enabled and offscreen_biology_enabled and not _visible_bounds.has_point(cell.position):
			var elapsed: float = float(_offscreen_elapsed.get(id, 0.0)) + dt
			var delay := float(_offscreen_delay.get(id, offscreen_update_interval))
			if elapsed + 1e-10 < delay:
				_offscreen_elapsed[id] = elapsed
				continue
			cell_delta = elapsed
			_offscreen_elapsed[id] = 0.0
			_offscreen_delay[id] = maxf(offscreen_update_interval, 0.01)
		elif _offscreen_elapsed[id] > 0.0:
			cell_delta += _offscreen_elapsed.get(id, 0.0)
			_offscreen_elapsed[id] = 0.0
		if cell.state.action == OrganismState.Action.HUNT:
			var prey: Organism = organisms.get(cell.behavior.sensors.prey_id)
			if prey != null and prey.state.alive:
				cell.behavior.target = prey.position
			else:
				cell.behavior.rethink_in = 0.0
		var deciding := cell.behavior.rethink_in <= cell_delta + 1e-8
		if deciding:
			cell.behavior.sensors.spatial = spatial
			cell.behavior.sensors.allow_cannibalism = cannibalism_enabled and cell.hunger_streak >= 20.0
			var radius := maxf(24.0, cell.stats.body_radius * 3.0)
			var radius_squared := radius * radius
			var first := grid.cell_at(cell.position - Vector2.ONE * radius)
			var last := grid.cell_at(cell.position + Vector2.ONE * radius)
			cell.reproduction_neighbors = 0
			var shade := 0.0
			for y in range(first.y, last.y + 1):
				for x in range(first.x, last.x + 1):
					var nearby = spatial.get(Vector2i(x, y))
					if nearby == null:
						continue
					for neighbor: Organism in nearby:
						if neighbor == cell or not neighbor.state.alive:
							continue
						var d2 := cell.position.distance_squared_to(neighbor.position)
						if d2 <= radius_squared:
							cell.reproduction_neighbors += 1
							if neighbor.stats.can_photosynthesize():
								shade += 1.0 - d2 / radius_squared
			cell.behavior.light_share = 1.0 / (1.0 + 0.75 * shade)
		var previous := grid.cell_at(cell.position)
		if _visibility_culling_enabled and offscreen_biology_enabled and not _visible_bounds.has_point(cell.position):
			cell.advance_offscreen(cell_delta, grid, food, rng, _attack)
		else:
			cell.advance(cell_delta, grid, food, rng)
			_attack(cell, cell_delta)
		if deciding:
			cell.behavior.sensors.spatial = {}
		move_index(cell, previous)
	for cell: Organism in _organism_cells:
		if not cell.state.alive:
			_death_queue.append(cell)
	var available := maxi(0, population_limit - organisms.size() + _death_queue.size())
	var count := _organism_cells.size()
	var next_priority := _division_priority
	for offset in count:
		var index := posmod(_division_priority + offset, count)
		var parent := _organism_cells[index]
		if not parent.state.alive or not parent.can_divide():
			continue
		if available == 0:
			parent.defer_reproduction(simulation_time)
			population_limit_hits += 1
			continue
		var child := parent.divide(_next_id, grid, rng, simulation_time)
		if child == null:
			continue
		_birth_queue.append(child)
		_next_id += 1
		available -= 1
		next_priority = index + 1
		_record_new_mutations(parent)
		_record_new_mutations(child)
	_division_priority = next_priority
	for cell in _death_queue:
		var cause := cell.state.death_cause
		death_causes[cause] = death_causes.get(cause, 0) + 1
		deaths += 1
		deaths_by_species[cell.state.species_id] = deaths_by_species.get(cell.state.species_id, 0) + 1
		var death_record := cell.research_snapshot()
		death_record["death_cause"] = OrganismState.DEATH_NAMES[cause]
		death_record["final_energy"] = cell.state.energy
		death_record["final_health"] = cell.state.health
		death_record["death_time"] = simulation_time
		death_records.append(death_record)
		if death_records.size() > 512:
			death_records.pop_front()
		var detritus_density := FoodCatalog.get_energy_density(FoodCatalog.DETRITUS)
		var remains := (cell.biomass_energy + cell.state.energy * 0.8) / detritus_density
		death_record["detritus_pending"] = 0.0
		if remains > 0.0:
			if remains_delay > 0.0 and pending_remains.size() < MAX_PENDING_REMAINS:
				pending_remains.append({"point": cell.position, "mass": remains,
					"ready_at": simulation_time + remains_delay, "record": death_record})
				pending_detritus_mass += remains
				death_record["detritus_pending"] = remains
			else:
				_deposit_remains(cell.position, remains, death_record)
		remove_from_bucket(cell, grid.cell_at(cell.position))
		organisms.erase(cell.state.organism_id)
		_organism_cells.erase(cell)
		_offscreen_elapsed.erase(cell.state.organism_id)
		_offscreen_delay.erase(cell.state.organism_id)
		organism_removed.emit(cell.state.organism_id)
	for child in _birth_queue:
		register(child)
		births += 1
		births_by_species[child.state.species_id] = births_by_species.get(child.state.species_id, 0) + 1
		cell_divided.emit(child.state.parent_id, child.state.organism_id)
	_death_queue.clear()
	_birth_queue.clear()
	_statistics_time += dt
	if _statistics_time >= 10.0:
		_statistics_time = fmod(_statistics_time, 10.0)
		_collect_statistics()
	_environment_time += dt
	if _environment_time + 1e-10 >= 1.0:
		var environment_delta := floorf(_environment_time + 1e-10)
		_environment_time = maxf(0.0, _environment_time - environment_delta)
		var changed := environment.advance(environment_delta)
		if _batch_environment_signals and defer_environment_signal:
			for index in changed:
				_batched_environment_indices[index] = true
		elif not changed.is_empty():
			environment_changed.emit(changed)

func _deposit_remains(point: Vector2, mass: float, record: Dictionary) -> void:
	var index := grid.index_at(point)
	var before := grid.get_food_amount(FoodCatalog.DETRITUS, index)
	var ceiling := FoodCatalog.get_definition(FoodCatalog.DETRITUS).max_local_capacity
	food.deposit(0.0, minf(mass, maxf(0.0, ceiling - before)), index)
	var deposited := maxf(0.0, grid.get_food_amount(FoodCatalog.DETRITUS, index) - before)
	var overflow := maxf(0.0, mass - deposited)
	record["detritus_pending"] = 0.0
	record["detritus_released"] = deposited
	record["detritus_overflow"] = overflow
	detritus_mass_released += deposited
	detritus_mass_overflow += overflow
	if deposited > 0.0:
		detritus_deposited.emit(point, deposited)
