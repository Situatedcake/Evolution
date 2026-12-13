extends SceneTree


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var seed := 52
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed=") and argument.trim_prefix("--seed=").is_valid_int():
			seed = int(argument.trim_prefix("--seed="))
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
	manager.seed_demo_ecosystem()
	print("PREDATION_AUDIT_START | seed=%d | population=%s | founder=%s | structures=%s" % [
		seed, str(manager.population_counts), str(founder.get_traits()), str(founder.get_structures())])
	var sample_at := 30.0
	for tick in 12000:
		manager.step(0.05)
		if manager.simulation_time + 1e-8 >= sample_at:
			var counts: Dictionary = {}
			for cell: Organism in manager.organisms.values():
				counts[cell.state.species_id] = counts.get(cell.state.species_id, 0) + 1
			print("ECOSYSTEM_SAMPLE | t=%.0f | counts=%s | births=%d | deaths=%d | F%d | mutations=%d | contact_ticks=%d" % [
				manager.simulation_time, str(counts), manager.births, manager.deaths,
				manager.highest_generation, manager.mutation_count, manager.predation_attacks])
			for cell: Organism in manager.organisms.values():
				if cell.state.species_id != 3:
					continue
				var snapshot := cell.research_snapshot()
				print("PREDATOR_LIVE | id=%d | parent=%d | gen=%d | born_e=%.2f | energy=%.2f/%.2f | basal=%.3f | movement_spent=%.2f | attack_spent=%.2f | hunt=%s | food=%s | age=%.1f | action=%s" % [
					cell.state.organism_id, cell.state.parent_id, cell.state.generation,
					cell.energy_at_birth, cell.state.energy, cell.stats.max_energy,
					cell.stats.basal_energy_cost, cell.history.movement_energy_spent,
					cell.history.attack_energy_spent, str(snapshot.hunting),
					str(cell.history.food_mass_by_type), cell.state.age,
					OrganismState.Action.keys()[cell.state.action]])
			sample_at += 30.0
	for record: Dictionary in manager.death_records:
		if int(record.get("species_id", 0)) != 3:
			continue
		print("PREDATOR_DEATH | id=%d | parent=%d | gen=%d | born_e=%.2f | final_e=%.2f | basal=%.3f | costs=%s | hunt=%s | food=%s | cause=%s | t=%.1f" % [
			int(record.get("organism_id", 0)), int(record.get("parent_id", 0)),
			int(record.get("generation", 0)), float(record.get("energy_at_birth", 0.0)),
			float(record.get("final_energy", 0.0)),
			float(record.get("effective_stats", {}).get("basal_energy_cost", 0.0)),
			str(record.get("energy_costs", {})), str(record.get("hunting", {})),
			str(record.get("food_consumption", {})), str(record.get("death_cause", "N/A")),
			float(record.get("death_time", 0.0))])
	print("PREDATION_AUDIT_FINAL | t=%.1f | counts=%s | births=%d | deaths=%d | F%d | mutations=%d | attacks=%d | deaths_by_species=%s | death_records=%d" % [
		manager.simulation_time, str(manager.population_counts), manager.births, manager.deaths,
		manager.highest_generation, manager.mutation_count, manager.predation_attacks,
		str(manager.deaths_by_species), manager.death_records.size()])
	quit()
