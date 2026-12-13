extends Node2D

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	for case_name in ["heterotroph", "candidate", "photosynthetic"]:
		var world_seed := 52
		var grid := WorldGenerator.generate(world_seed)
		var manager := SimulationManager.new(grid, world_seed)
		var genome := OrganismGenome.new()
		for id: String in TraitCatalog.DATA:
			genome.set_trait_value(id, 3)
		if case_name == "candidate":
			for id: String in TraitCatalog.DATA:
				genome.set_trait_value(id, 3)
			genome.set_trait_value("thermotolerance", 2)
			genome.set_trait_value("mobility", 5)
			genome.set_trait_value("size", 2)
			genome.set_trait_value("membrane_strength", 2)
			genome.set_trait_value("plasticity", 2)
			genome.set_trait_value("metabolism", 2)
			genome.set_trait_value("division_rate", 3)
			genome.set_trait_value("feeding_efficiency", 6)
			genome.set_trait_value("chemical_resistance", 2)
			genome.set_trait_value("sensitivity", 4)
			genome.set_structure_level("pseudopodia", 3)
		if case_name == "photosynthetic":
			genome.set_structure_level("chloroplasts", 3)
			genome.set_structure_level("photoreceptor", 3)
		var origin := grid.center
		if case_name == "photosynthetic":
			var darkest_light := INF
			for index in WorldGrid.COUNT:
				var temperature := grid.temperature[index]
				if grid.toxicity(index) > 0.05 or absf(temperature - 24.0) > 5.0:
					continue
				if grid.light[index] < darkest_light:
					darkest_light = grid.light[index]
					origin = Vector2(
						float(index % WorldGrid.SIDE) + 0.5,
						float(floori(float(index) / float(WorldGrid.SIDE))) + 0.5
					) * grid.cell_size
		manager.seed_population(genome, 1, 1, origin)
		var cell: Organism = manager.organisms[1]
		if case_name == "photosynthetic":
			var previous_bucket := grid.cell_at(cell.position)
			cell.position = grid.bound_position(origin)
			cell.previous_position = cell.position
			manager.move_index(cell, previous_bucket)
		print("SOLO,%s,seed=%d,initial_energy=%.3f,max_energy=%.3f,basal_per_s=%.3f,movement_per_unit=%.3f,light=%.3f,temp=%.3f,toxicity=%.3f" % [
			case_name, world_seed, cell.state.energy, cell.stats.max_energy, cell.stats.basal_energy_cost,
			cell.stats.movement_energy_cost, grid.light[grid.index_at(cell.position)],
			grid.temperature[grid.index_at(cell.position)], grid.toxicity(grid.index_at(cell.position))])
		var last_births := 0
		for tick in 12000:
			manager.step(0.05)
			if tick % 200 == 0:
				if not manager.organisms.has(1):
					print("SOLO_END,%s,time=%.2f,deaths=%d,causes=%s" % [case_name, manager.simulation_time, manager.deaths, str(manager.death_causes)])
					break
				cell = manager.organisms[1]
				var actions := cell.action_time.duplicate()
				var food_mass := cell.history.food_mass_by_type.duplicate()
				var target_index := grid.index_at(cell.behavior.target)
				print("SOLO_SAMPLE,%s,time=%.2f,energy=%.3f,health=%.3f,age=%.2f,progress=%.3f,action=%s,target_source=%s,target=%s,brightest=%s,brightness=%.3f,target_light=%.3f,actions=%s,food_energy=%.3f,photosynthesis=%.3f,spent=%.3f,food=%s,distance=%.2f,adapt=%s,gen=%d,births=%d,mutations=%d" % [
					case_name, manager.simulation_time, cell.state.energy, cell.state.health, cell.state.age,
					cell.state.division_progress, OrganismState.Action.keys()[cell.state.action], cell.behavior.target_source,
					str(cell.behavior.target), str(cell.behavior.sensors.brightest), grid.light[grid.index_at(cell.position)],
					grid.light[target_index], str(actions),
					cell.history.food_energy, cell.history.photosynthesis_energy, cell.spent_energy,
					str(food_mass), cell.history.distance, str(cell.phenotype.trait_bonus),
					cell.state.generation, manager.births, manager.mutation_count])
				if manager.births != last_births:
					last_births = manager.births
					for descendant: Organism in manager.organisms.values():
						if descendant.state.parent_id == 1:
							print("LINEAGE,%s,id=%d,parent=%d,generation=%d,traits=%s,adapt=%s,mutations=%s" % [case_name, descendant.state.organism_id, descendant.state.parent_id, descendant.state.generation, str(descendant.genome.get_traits()), str(descendant.phenotype.trait_bonus), str(descendant.mutation_history)])
				if manager.simulation_time >= 600.0:
					break
		print("SOLO_RESULT,%s,time=%.2f,population=%d,births=%d,deaths=%d,causes=%s,generation=%d" % [
			case_name, manager.simulation_time, manager.organisms.size(), manager.births, manager.deaths,
			str(manager.death_causes), manager.highest_generation])
	get_tree().quit()

