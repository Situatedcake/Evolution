extends SceneTree


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	print("seed,simulated_seconds,player,passive,predator,births,deaths,predation_deaths,mutations,max_generation,food_energy,cpu_ms")
	for seed in [42, 52, 123]:
		var grid := WorldGenerator.generate(seed)
		var manager := SimulationManager.new(grid, seed)
		var founder := OrganismGenome.new()
		for id: String in TraitCatalog.DATA:
			founder.set_trait_value(id, 3)
		if seed == 52:
			founder.set_trait_value("feeding_efficiency", 5)
			founder.set_trait_value("mobility", 4)
			founder.set_trait_value("chemical_resistance", 2)
			founder.set_trait_value("thermotolerance", 2)
			founder.set_trait_value("membrane_strength", 2)
		elif seed == 123:
			founder.set_structure_level("chloroplasts", 2)
			founder.set_structure_level("photoreceptor", 2)
		assert(founder.is_creator_complete())
		manager.seed_population(founder, 25, 1, grid.center)
		manager.seed_demo_ecosystem()
		manager.set_visible_bounds(Rect2(grid.center - Vector2(400, 300), Vector2(800, 600)))
		var started := Time.get_ticks_msec()
		var max_generation := 0
		for tick in 12000:
			manager.step(0.05)
			if tick % 200 == 0:
				for cell: Organism in manager.organisms.values():
					max_generation = maxi(max_generation, cell.state.generation)
			if manager.organisms.is_empty():
				break
		var counts := {}
		for cell: Organism in manager.organisms.values():
			counts[cell.state.species_id] = counts.get(cell.state.species_id, 0) + 1
			max_generation = maxi(max_generation, cell.state.generation)
		print("DETAIL,seed=%d,attacks=%d,causes=%s,births_by_species=%s,deaths_by_species=%s" % [seed, manager.predation_attacks, str(manager.death_causes), str(manager.births_by_species), str(manager.deaths_by_species)])
		print("%d,%.2f,%d,%d,%d,%d,%d,%d,%d,%d,%.2f,%d" % [
			seed, manager.simulation_time, counts.get(1, 0), counts.get(2, 0),
			counts.get(3, 0), manager.births, manager.deaths,
			manager.death_causes.get(OrganismState.Death.PREDATION, 0), manager.mutation_count,
			maxi(max_generation, manager.highest_generation), manager.food.total_potential_energy(), Time.get_ticks_msec() - started])
	quit()
