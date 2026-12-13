extends Node2D

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var seed_value := 52
	var grid := WorldGenerator.generate(seed_value)
	var manager := SimulationManager.new(grid, seed_value)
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
	manager.seed_demo_ecosystem()
	var next_sample := 60.0
	while manager.simulation_time < 600.0:
		manager.step(0.05)
		if manager.simulation_time >= next_sample:
			var counts := {1: 0, 2: 0, 3: 0}
			var energy := {1: 0.0, 2: 0.0, 3: 0.0}
			var predator_detritus := 0.0
			for cell: Organism in manager.organisms.values():
				counts[cell.state.species_id] += 1
				energy[cell.state.species_id] += cell.state.energy
				if cell.state.species_id == 3:
					predator_detritus += cell.history.food_mass_by_type.get(FoodCatalog.DETRITUS, 0.0)
			print("DECAY_PROBE t=%.0f counts=%s energy=%s predator_detritus_consumed=%.2f births=%d deaths=%d generation=%d attacks=%d causes=%s" % [
				manager.simulation_time, str(counts), str(energy), predator_detritus, manager.births,
				manager.deaths, manager.highest_generation, manager.predation_attacks, str(manager.death_causes)])
			next_sample += 60.0
	print("DECAY_PROBE_RESULT seed=%d duration=%.1f counts=%s births=%d deaths=%d generation=%d mutations=%d attacks=%d" % [
		seed_value, manager.simulation_time, str(_counts(manager)), manager.births, manager.deaths,
		manager.highest_generation, manager.mutation_count, manager.predation_attacks])
	get_tree().quit()

func _counts(manager: SimulationManager) -> Dictionary:
	var counts := {1: 0, 2: 0, 3: 0}
	for cell: Organism in manager.organisms.values():
		counts[cell.state.species_id] += 1
	return counts
