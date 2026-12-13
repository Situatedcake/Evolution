extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var seed := 52
	var grid := WorldGenerator.generate(seed)
	var manager := SimulationManager.new(grid, seed)
	var founder := OrganismGenome.new()
	for id: String in TraitCatalog.DATA:
		founder.set_trait_value(id, 3)
	founder.set_trait_value("feeding_efficiency", 6)
	founder.set_trait_value("mobility", 5)
	founder.set_trait_value("chemical_resistance", 2)
	founder.set_trait_value("sensitivity", 4)
	founder.set_trait_value("size", 2)
	founder.set_trait_value("plasticity", 2)
	founder.set_trait_value("metabolism", 2)
	founder.set_structure_level("pseudopodia", 3)
	founder.set_trait_value("thermotolerance", 2)
	founder.set_trait_value("membrane_strength", 2)
	manager.seed_population(founder, 25, 1, grid.center)
	print("POP_RUN,seed=%d,founder=%s,structures=%s,start=%d,limit=%d" % [seed, str(founder.get_traits()), str(founder.get_structures()), manager.organisms.size(), manager.population_limit])
	var sample_at := 60.0
	for tick in 12000:
		manager.step(0.05)
		if manager.simulation_time >= sample_at:
			var energy := 0.0
			var action_totals := {}
			for cell: Organism in manager.organisms.values():
				energy += cell.state.energy
				action_totals[cell.state.action] = action_totals.get(cell.state.action, 0) + 1
			print("POP_SAMPLE,t=%.0f,n=%d,births=%d,deaths=%d,generation=%d,mutations=%d,mean_energy=%.3f,actions=%s,causes=%s" % [
				manager.simulation_time, manager.organisms.size(), manager.births, manager.deaths,
				manager.highest_generation, manager.mutation_count, energy / maxf(1, manager.organisms.size()),
				str(action_totals), str(manager.death_causes)])
			sample_at += 60.0
	print("POP_RESULT,t=%.2f,n=%d,births=%d,deaths=%d,max_generation=%d,mutations=%d,causes=%s" % [
		manager.simulation_time, manager.organisms.size(), manager.births, manager.deaths,
		manager.highest_generation, manager.mutation_count, str(manager.death_causes)])
	for cell: Organism in manager.organisms.values():
		if cell.state.generation >= 3 or not cell.mutation_history.is_empty() or not cell.phenotype.trait_bonus.is_empty():
			print("LINEAGE,id=%d,parent=%d,gen=%d,genome=%s,adapt=%s,lifetimes=%s,mutations=%s" % [
				cell.state.organism_id, cell.state.parent_id, cell.state.generation, str(cell.genome.get_traits()),
				str(cell.phenotype.trait_bonus), str(cell.completed_lifetimes), str(cell.mutation_history)])
	quit()



