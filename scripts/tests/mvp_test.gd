extends SceneTree


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	assert(SimulationManager.new(WorldGrid.new(), 11).population_limit == 150)
	var grid := WorldGrid.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var genome := OrganismGenome.new()
	for id: String in TraitCatalog.DATA:
		genome.set_trait_value(id, 3)
	var breeder := Organism.new(genome, 9, 1)
	breeder.position = grid.center
	grid.temperature[grid.index_at(breeder.position)] = 24.0
	var empty_food := FoodSystem.new(grid)
	breeder.behavior.rethink_in = 100.0
	breeder.state.energy = breeder.stats.max_energy * 0.5
	breeder.advance(1.0, grid, empty_food, rng)
	assert(breeder.state.division_progress == 0.0)
	for tick in 100:
		breeder.state.energy = breeder.stats.max_energy
		breeder.advance(0.05, grid, empty_food, rng)
	assert(breeder.state.division_progress > 0.0)
	var observer := Organism.new(genome, 8, 1)
	observer.position = grid.center
	observer.state.energy = observer.stats.max_energy
	observer.state.action = OrganismState.Action.REST
	observer.behavior.rethink_in = 100.0
	var section_at_center := grid.index_at(observer.position)
	grid.temperature[section_at_center] = 24.0
	grid.natural_toxicity[section_at_center] = 1.0
	observer.advance(0.05, grid, empty_food, rng)
	observer.advance(0.05, grid, empty_food, rng)
	assert(observer.phenotype.trait_experience.get("plasticity", 0.0) == 0.0)
	grid.temperature[section_at_center] = 28.0
	observer.advance(0.05, grid, empty_food, rng)
	assert(observer.phenotype.trait_experience.get("plasticity", 0.0) > 0.0)
	grid.natural_toxicity[section_at_center] = 0.0
	var parent := Organism.new(genome, 10, 1)
	parent.position = grid.center
	var baseline_plasticity := parent.phenotype.get_plasticity_factor()
	parent.phenotype.trait_bonus["plasticity"] = 1
	assert(parent.phenotype.get_plasticity_factor() > baseline_plasticity)
	parent.phenotype.trait_bonus.clear()
	parent.state.energy = parent.stats.max_energy
	parent.numeric_mutation_chance = 0.0
	parent.structural_mutation_chance = 0.0
	var old_speed := parent.stats.max_speed
	parent.phenotype.trait_experience["mobility"] = 0.99
	parent._accumulate_experience(5.0, 1000.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
	assert(parent.phenotype.trait_bonus.get("mobility", 0) == 1)
	assert(parent.stats.max_speed > old_speed)
	assert(parent.state.energy < parent.stats.max_energy)
	parent.state.energy = parent.stats.max_energy
	parent.state.division_progress = 1.0
	var energy_available := parent.state.energy - parent.stats.division_energy_cost
	var biomass_before := parent.biomass_energy
	var child := parent.divide(11, grid, rng, 42.0)
	assert(child != null and child.genome != parent.genome and child.founder_genome != parent.founder_genome)
	assert(child.genome.mobility == 4 and parent.genome.mobility == 4)
	assert(child.founder_genome.mobility == 3 and parent.founder_genome.mobility == 3)
	var founder_copy := parent.founder_genome
	founder_copy.set_trait_value("mobility", 9)
	assert(parent.founder_genome.mobility == 3 and child.founder_genome.mobility == 3)
	assert(child.phenotype.trait_bonus.is_empty() and parent.phenotype.trait_bonus.is_empty())
	assert(child.state.generation == 1 and parent.state.generation == 1 and child.state.parent_id == 10)
	assert(parent.state.energy + child.state.energy <= energy_available + 0.001)
	assert(is_equal_approx(parent.biomass_energy + child.biomass_energy, biomass_before))
	child.genome.set_trait_value("mobility", 5)
	assert(parent.genome.mobility == 4 and genome.mobility == 3)
	assert(parent.completed_lifetimes.back().trait_adaptation.mobility == 1)
	child.numeric_mutation_chance = 1.0
	child.structural_mutation_chance = 1.0
	child._mutate(rng, 43.0, 10)
	assert(child.new_mutations == 2 and child.mutation_history.size() == 2)
	for event: Dictionary in child.mutation_history:
		assert(event.previous_value != event.new_value and event.organism_id == 11)
		assert(event.parent_id == 10 and event.generation == 1 and event.simulation_time == 43.0)
		if event.mutation_type == "numeric":
			assert(child.genome.get_trait(event.gene_id) == event.new_value)
		else:
			assert(child.genome.get_structure_level(event.gene_id) == event.new_value)
	assert(child.genome.is_valid())
	var discovered_chloroplast := false
	for seed_value in 100:
		var candidate := Organism.new(genome, 300 + seed_value, 1)
		candidate.numeric_mutation_chance = 0.0
		candidate.structural_mutation_chance = 1.0
		var mutation_rng := RandomNumberGenerator.new()
		mutation_rng.seed = seed_value
		candidate._mutate(mutation_rng, 1.0, 0)
		var event: Dictionary = candidate.mutation_history[0]
		if event.gene_id == "chloroplasts" and event.previous_value == 0 and event.new_value == 1:
			assert(candidate.stats.get_photosynthesis_income(1.0) > 0.0)
			assert(candidate.stats.basal_energy_cost > Organism.new(genome, 999, 1).stats.basal_energy_cost)
			discovered_chloroplast = true
			break
	assert(discovered_chloroplast)
	parent.position = grid.center
	parent.previous_position = parent.position
	parent.state.action = OrganismState.Action.WANDER
	parent.behavior.target = grid.center + Vector2(1000, 0)
	parent.behavior.rethink_in = 100.0
	parent.advance(1.0, grid, FoodSystem.new(grid), rng)
	assert(not parent.movement_history.is_empty())
	parent.movement_history.clear()
	for index in 256:
		parent.movement_history.append(Vector2(-1000 + index, -1000))
	parent.advance(1.0, grid, FoodSystem.new(grid), rng)
	assert(parent.movement_history.size() == 256 and parent.movement_history[0] == Vector2(-999, -1000))
	var view := parent.research_snapshot()
	var research_fields := ["organism_id", "parent_id", "species_id", "generation", "age",
		"energy", "max_energy", "health", "max_health", "reproduction_progress", "action",
		"reproduction_energy_fraction", "target", "speed", "energy_income", "energy_expenditure",
		"biomass_energy", "founder_genome", "individual_genome", "founder_structures",
		"structures", "adaptation", "trait_adaptation", "adaptation_experience", "effective_stats",
		"mutation_history", "food_consumption", "distance", "offspring_count", "path"]
	for field in research_fields:
		assert(view.has(field), "Missing research snapshot field: %s" % field)
	assert(view.organism_id == parent.state.organism_id)
	view.path.clear()
	assert(not parent.movement_history.is_empty())
	var genetics_manager := SimulationManager.new(WorldGrid.new(), 123)
	var reproducer := Organism.new(genome, 1, 1)
	reproducer.position = genetics_manager.grid.center
	reproducer.numeric_mutation_chance = 1.0
	reproducer.structural_mutation_chance = 1.0
	reproducer.state.energy = reproducer.stats.max_energy
	reproducer.state.division_progress = 1.0
	reproducer.reproduction_energy_fraction = 0.95
	reproducer.state.energy = reproducer.stats.max_energy * 0.94
	assert(not reproducer.can_divide())
	reproducer.state.energy = reproducer.stats.max_energy
	assert(reproducer.can_divide())
	genetics_manager.register(reproducer)
	genetics_manager._next_id = 2
	genetics_manager.step(0.05)
	assert(genetics_manager.births == 1 and genetics_manager.organisms.size() == 2)
	assert(genetics_manager.mutation_count == 4 and genetics_manager.mutation_events.size() == 4)
	assert(genetics_manager.organisms[2].genome != reproducer.genome)
	genetics_manager.population_limit = 2
	reproducer.state.energy = reproducer.stats.max_energy
	reproducer.state.division_progress = 1.0
	genetics_manager.step(0.05)
	assert(genetics_manager.organisms.size() == 2 and genetics_manager.births == 1)
	assert(genetics_manager.population_limit_hits == 1 and reproducer.state.division_progress == 0.0)
	assert(reproducer.reproduction_retry_remaining >= 5.0 and not reproducer.can_divide())
	var manager := SimulationManager.new(WorldGrid.new(), 99)
	var predator_genome := genome.clone()
	predator_genome.set_trait_value("size", 8)
	predator_genome.set_structure_level("pseudopodia", 4)
	var prey_genome := genome.clone()
	prey_genome.set_trait_value("size", 2)
	var predator := Organism.new(predator_genome, 101, 3)
	var prey := Organism.new(prey_genome, 102, 2)
	predator.position = manager.grid.center
	prey.position = predator.position + Vector2(2, 0)
	predator.state.energy = predator.stats.max_energy * 0.5
	prey.state.energy = 0.0
	prey.state.health = 0.1
	manager.register(predator)
	manager.register(prey)
	# Dead entries in a bucket must not consume the limited live-neighbor budget.
	var bucket: Array = manager.spatial[manager.grid.cell_at(predator.position)]
	var dead_neighbors: Array[Organism] = []
	for index in 12:
		var dead := Organism.new(prey_genome, 500 + index, 2)
		dead.position = predator.position
		dead.state.die(OrganismState.Death.STARVATION)
		dead_neighbors.append(dead)
		bucket.insert(1, dead)
	predator.behavior.sensors.spatial = manager.spatial
	predator.behavior.sensors.scan(predator.state, predator.position, manager.grid, manager.food)
	assert(predator.behavior.sensors.prey_id == 102)
	for dead in dead_neighbors:
		bucket.erase(dead)
	var player_hunter := Organism.new(predator_genome, 103, 1)
	player_hunter.position = predator.position
	player_hunter.state.energy = player_hunter.stats.max_energy * 0.5
	player_hunter.behavior.sensors.spatial = manager.spatial
	player_hunter.behavior.sensors.scan(player_hunter.state, player_hunter.position, manager.grid, manager.food)
	assert(player_hunter.behavior.sensors.prey_id == 102)
	player_hunter.state.energy = 0.0
	player_hunter.behavior.sensors.scan(player_hunter.state, player_hunter.position, manager.grid, manager.food)
	assert(player_hunter.behavior.sensors.prey_id == 0)
	player_hunter.behavior.sensors.spatial = {}
	predator.behavior.sensors.spatial = {}
	predator.state.action = OrganismState.Action.HUNT
	predator.state.energy = predator.stats.max_energy * 0.98
	var hunter_energy := predator.state.energy
	manager._attack(predator, 1.0)
	assert(not prey.state.alive and prey.state.death_cause == OrganismState.Death.PREDATION)
	assert(predator.state.energy > hunter_energy)
	assert(predator.history.prey_kills == 1 and predator.history.predation_energy > 0.0)
	assert(prey.biomass_energy < prey.stats.body_radius * 2.0)
	var section := manager.grid.index_at(prey.position)
	manager.step(0.05)
	var detritus := manager.grid.get_food_amount(FoodCatalog.DETRITUS, section)
	assert(manager.deaths == 1 and detritus > 0.0 and manager.death_records.size() == 1)
	assert(manager.death_records[0].death_cause == "Predation")
	assert(manager.death_records[0].organism_id == 102 and manager.death_records[0].death_cause == "Predation")
	assert(is_equal_approx(detritus * FoodCatalog.get_energy_density(FoodCatalog.DETRITUS), prey.biomass_energy))
	manager.step(0.05)
	assert(manager.deaths == 1 and manager.grid.get_food_amount(FoodCatalog.DETRITUS, section) <= detritus)
	# A hungry hunter should use available detritus even with prey in memory.
	manager.grid.temperature[section] = 24.0
	predator.position = prey.position + Vector2(manager.grid.cell_size * 1.5, 0.0)
	var scavenger_section := manager.grid.index_at(predator.position)
	predator.behavior.chosen_at = -10.0
	predator.behavior.last_scan = predator.state.age
	predator.behavior.rethink_in = 0.0
	predator.behavior.sensors.prey_id = 102
	predator.behavior.sensors.danger = 0.0
	predator.state.energy = predator.stats.max_energy * 0.25
	manager.grid.temperature[scavenger_section] = 24.0
	predator.behavior.decide(predator.state, predator.position, manager.grid, manager.food, manager.rng)
	assert(predator.behavior.sensors.local_food)
	assert(predator.state.action == OrganismState.Action.FEED)
	var before_feeding := predator.state.energy
	predator.feed(1.0, manager.grid, manager.food, scavenger_section)
	assert(predator.state.energy > before_feeding)
	assert(manager.grid.get_food_amount(FoodCatalog.DETRITUS, section) < detritus)
	manager._collect_statistics()
	assert(manager.population_counts.get(3, 0) == 1 and not manager.population_counts.has(2))
	assert(manager.population_genomes[3]["size"] == 8.0)
	assert(manager.population_structures[3]["pseudopodia"] == 4.0)
	assert(manager.statistics_history.back().deaths == 1)
	var combat_screen := SimulationManager.new(WorldGrid.new(), 7)
	var combat_offscreen := SimulationManager.new(WorldGrid.new(), 7)
	for simulation in [combat_screen, combat_offscreen]:
		var attacker := Organism.new(predator_genome, 201, 3)
		var victim := Organism.new(prey_genome, 202, 2)
		attacker.position = simulation.grid.center
		victim.position = attacker.position + Vector2(2, 0)
		attacker.state.energy = attacker.stats.max_energy * 0.8
		attacker.state.action = OrganismState.Action.HUNT
		attacker.behavior.rethink_in = 100.0
		attacker.behavior.target = attacker.position
		attacker.behavior.sensors.prey_id = victim.state.organism_id
		simulation.grid.temperature[simulation.grid.index_at(attacker.position)] = 24.0
		simulation.register(attacker)
		simulation.register(victim)
	for step in 20:
		combat_screen._attack(combat_screen.organisms[201], 0.05)
	var background_hunter: Organism = combat_offscreen.organisms[201]
	background_hunter.advance_offscreen(1.0, combat_offscreen.grid, combat_offscreen.food,
		combat_offscreen.rng, combat_offscreen._attack)
	assert(is_equal_approx(combat_screen.organisms[202].state.health, combat_offscreen.organisms[202].state.health))
	var visible_sim := SimulationManager.new(WorldGrid.new(), 777)
	var hidden_sim := SimulationManager.new(WorldGrid.new(), 777)
	visible_sim.seed_population(genome, 3, 1, visible_sim.grid.center)
	hidden_sim.seed_population(genome, 3, 1, hidden_sim.grid.center)
	hidden_sim.set_visible_bounds(Rect2(Vector2.ZERO, Vector2.ONE))
	for tick in 40:
		visible_sim.step(0.05)
		hidden_sim.step(0.05)
	for id in visible_sim.organisms:
		var visible_cell: Organism = visible_sim.organisms[id]
		var hidden_cell: Organism = hidden_sim.organisms[id]
		assert(visible_cell.position == hidden_cell.position)
		assert(visible_cell.state.energy == hidden_cell.state.energy)
		assert(visible_cell.state.health == hidden_cell.state.health)
	var throttled := SimulationManager.new(WorldGrid.new(), 2)
	throttled.population_limit = 2
	throttled.seed_population(genome, 3, 1, throttled.grid.center)
	assert(throttled.organisms.size() == 2 and throttled.population_limit_hits == 1)
	throttled.speed = 8.0
	throttled.advance(10.0)
	assert(throttled._last_advance_steps == 8 and throttled._accumulator <= 2.0)
	assert(throttled.dropped_simulation_time > 0.0)
	throttled.frame_budget_usec = 1
	var before_budget := throttled.simulation_time
	throttled.advance(0.01)
	assert(throttled._last_advance_steps == 1)
	assert(is_equal_approx(throttled.simulation_time - before_budget, 0.05))
	assert(throttled._accumulator > 0.0)
	print("MVP TESTS PASSED")
	quit()







