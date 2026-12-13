extends SceneTree


func _initialize() -> void:
	run.call_deferred()


func expect_death(cause: OrganismState.Death) -> bool:
	var grid := WorldGenerator.generate(38)
	var manager := SimulationManager.new(grid, 38)
	manager.seed_population(OrganismGenome.new(), 1, 1, grid.center)
	var cell := manager.organisms[1]
	var i := grid.index_at(cell.position)
	cell.state.health = 0.01
	match cause:
		OrganismState.Death.THERMAL_STRESS:
			grid.temperature[i] = -12.0
		OrganismState.Death.CHEMICAL_DAMAGE:
			grid.natural_toxicity[i] = 1.0
		OrganismState.Death.STARVATION:
			grid.set_food_amount(FoodCatalog.BACTERIOPLANKTON, i, 0.0)
			cell.state.energy = 0.0
		OrganismState.Death.OLD_AGE:
			cell.state.age = cell.stats.max_age - 0.01
		OrganismState.Death.PREDATION:
			cell.state.damage(100.0, cause)
	manager.advance(0.1)
	return (cell.state.death_cause == cause and manager.deaths == 1
		and manager.death_causes.get(cause, 0) == 1 and manager.organisms.is_empty()
		and manager.spatial.is_empty() and grid.get_food_amount(FoodCatalog.DETRITUS, i) > 0.0)


func run() -> void:
	var genome := OrganismGenome.new()
	for id in TraitCatalog.DATA:
		genome.set_trait_value(id, 3)
	assert(genome.is_creator_complete())
	var grid := WorldGenerator.generate(52)
	var manager := SimulationManager.new(grid, 52)
	manager.seed_population(genome, 25, 1, grid.center)
	var twin := SimulationManager.new(WorldGenerator.generate(52), 52)
	twin.seed_population(genome, 25, 1, twin.grid.center)
	for frame in 60:
		manager.advance(1.0 / 60.0)
	for frame in 24:
		twin.advance(1.0 / 24.0)
	for id in manager.organisms:
		var cell := manager.organisms[id]
		var same := twin.organisms[id]
		assert(cell.position == same.position and cell.state.energy == same.state.energy)
		assert(cell.position.distance_to(grid.center) <= grid.cell_size * 4.0)
		assert(cell.genome != genome and cell.genome != same.genome)
		assert(cell.history.food_energy > 0.0 and cell.history.photosynthesis_energy == 0.0)
		assert(not cell.history.food_mass_by_type.is_empty())
		var recorded_energy := 0.0
		for type_id in cell.history.food_mass_by_type:
			assert(cell.history.food_mass_by_type[type_id] > 0.0)
			assert(cell.history.food_mass_by_type[type_id] == same.history.food_mass_by_type.get(type_id, 0.0))
			recorded_energy += cell.history.food_energy_by_type.get(type_id, 0.0)
		assert(is_equal_approx(recorded_energy, cell.history.food_energy))
	var first := manager.organisms[1]
	var second := manager.organisms[2]
	assert(first.phenotype != second.phenotype and first.history != second.history and first.state != second.state)
	var probe := Organism.new(genome, 1000, 1)
	var fixture := SimulationManager.new(WorldGenerator.generate(12), 12)
	probe.position = fixture.grid.center
	probe.state.energy = probe.stats.max_energy
	probe.state.division_progress = 1.0
	probe.phenotype.cold_adaptation = 0.8
	var available := probe.state.energy - probe.stats.division_energy_cost
	var child := probe.divide(1001, fixture.grid, fixture.rng)
	assert(is_equal_approx(probe.state.energy + child.state.energy, available))
	assert(child.state.energy == probe.state.energy and child.state.generation == 1 and child.state.parent_id == 1000)
	assert(child.phenotype.cold_adaptation == 0.0 and child.history.reproductions == 0 and probe.history.reproductions == 0 and probe.completed_lifetimes.back().offspring_count == 1)
	child.genome.set_structure_level("chloroplasts", 4)
	assert(not probe.genome.has_structure("chloroplasts"))
	child.stats.recalculate()
	child.advance(0.05, fixture.grid, fixture.food, fixture.rng)
	assert(child.history.photosynthesis_energy > 0.0 and child.history.use_count["chloroplasts"] == 1)
	var behavior_grid := fixture.grid
	var navigator := Organism.new(genome, 2000, 1)
	navigator.position = behavior_grid.center + Vector2.ONE * behavior_grid.cell_size * 0.5
	var i := behavior_grid.index_at(navigator.position)
	behavior_grid.set_food_amount(FoodCatalog.BACTERIOPLANKTON, i, 0.0)
	behavior_grid.set_food_amount(FoodCatalog.MICROALGAE, i, 0.0)
	navigator.advance(0.05, behavior_grid, fixture.food, fixture.rng)
	assert(navigator.state.action in [OrganismState.Action.EXPLORE, OrganismState.Action.SEEK_FOOD])
	behavior_grid.temperature[i] = 65.0
	navigator.state.energy = 20.0
	navigator.behavior.rethink_in = 0.0
	navigator.advance(0.05, behavior_grid, fixture.food, fixture.rng)
	assert(navigator.state.action == OrganismState.Action.ESCAPE and navigator.history.heat_dose > 0.0)
	assert(navigator.phenotype.heat_adaptation > 0.0 and navigator.history.damage_received > 0.0)
	behavior_grid.temperature[i] = 24.0
	navigator.state.energy = navigator.stats.max_energy
	navigator.behavior.rethink_in = 0.0
	var injured := navigator.state.health
	navigator.advance(0.05, behavior_grid, fixture.food, fixture.rng)
	assert(navigator.state.action == OrganismState.Action.REST and navigator.state.health > injured)
	for cause: OrganismState.Death in [OrganismState.Death.STARVATION, OrganismState.Death.THERMAL_STRESS,
			OrganismState.Death.CHEMICAL_DAMAGE, OrganismState.Death.OLD_AGE, OrganismState.Death.PREDATION]:
		assert(expect_death(cause))
	var background_manager := SimulationManager.new(WorldGenerator.generate(54), 54)
	background_manager.offscreen_biology_enabled = true
	background_manager.seed_population(genome, 1, 1, background_manager.grid.center)
	var background_cell: Organism = background_manager.organisms[1]
	var background_energy := background_manager.food.total_potential_energy()
	background_manager.set_visible_bounds(Rect2(Vector2.ZERO, Vector2.ONE * 64.0))
	for n in 19:
		background_manager.step(0.05)
	assert(background_cell.state.age < 1.0)
	background_manager.step(0.05)
	assert(background_cell.state.age <= 1.0)
	assert(background_manager.food.total_potential_energy() <= background_energy)
	background_manager.set_visible_bounds(Rect2(background_cell.position - Vector2.ONE * 100.0, Vector2.ONE * 200.0))
	background_manager.step(0.05)
	assert(is_equal_approx(background_cell.state.age, 1.05))
	var capped := SimulationManager.new(WorldGenerator.generate(55), 55)
	capped.seed_population(genome, 1, 1, capped.grid.center)
	capped.speed = 8.0
	capped.max_steps_per_frame = 8
	capped.advance(0.25)
	assert(capped._last_advance_steps == 8 and is_equal_approx(capped._accumulator + capped.simulation_time, 2.0))
	for speed_value in [1.0, 2.0, 4.0, 8.0]:
		var speed_manager := SimulationManager.new(WorldGrid.new(), int(speed_value * 100))
		speed_manager.seed_population(genome, 1, 1, speed_manager.grid.center)
		speed_manager.speed = speed_value
		for frame in 60:
			speed_manager.advance(1.0 / 60.0)
		assert(is_equal_approx(speed_manager.simulation_time + speed_manager._accumulator, speed_value))
		assert(speed_manager._last_advance_steps <= speed_manager.max_steps_per_frame)
	var start := Time.get_ticks_msec()
	for n in 10000:
		manager.advance(0.05)
	assert(manager.organisms.size() == 25 + manager.births - manager.deaths)
	assert(manager.births > 0 and manager.deaths > 0)
	assert(first.history.distance > 0.0 and manager.lineage.size() == 25 + manager.births)
	for id in manager.organisms:
		var cell := manager.organisms[id]
		assert(cell.state.alive and cell.state.energy >= 0.0 and cell.state.health > 0.0)
		assert(manager.spatial[grid.cell_at(cell.position)].has(cell))
		if cell.state.generation > 0:
			assert(manager.lineage[id] > 0 or not cell.completed_lifetimes.is_empty())
	print("LIFECYCLE TESTS PASSED | %.0f s | living %d, births %d, deaths %d | %d ms" % [
		manager.simulation_time, manager.organisms.size(), manager.births, manager.deaths, Time.get_ticks_msec() - start])
	quit()

