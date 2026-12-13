extends SceneTree


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	print("seed,mode,seconds,living,births,deaths,max_generation,mean_energy,food_consumed,cpu_ms")
	for seed in [42, 52, 123]:
		var reference: Array = []
		for mode in ["full", "hidden_default", "background"]:
			var grid := WorldGenerator.generate(seed)
			var simulation := SimulationManager.new(grid, seed)
			var founder := OrganismGenome.new()
			for id: String in TraitCatalog.DATA:
				founder.set_trait_value(id, 3)
			simulation.seed_population(founder, 25, 1, grid.center)
			if mode != "full":
				simulation.offscreen_biology_enabled = mode == "background"
				simulation.set_visible_bounds(Rect2(Vector2.ZERO, Vector2.ONE))
			var started := Time.get_ticks_msec()
			for tick in 6000:
				simulation.step(0.05)
				if simulation.organisms.is_empty():
					break
			var energy := 0.0
			for cell: Organism in simulation.organisms.values():
				energy += cell.state.energy
			var consumed := 0.0
			for amount: float in simulation.food.consumed_mass.values():
				consumed += amount
			var result := [simulation.organisms.keys(), simulation.births, simulation.deaths, energy, consumed]
			if mode == "full":
				reference = result
			elif mode == "hidden_default":
				assert(reference == result)
			print("%d,%s,%.2f,%d,%d,%d,%d,%.3f,%.3f,%d" % [seed, mode, simulation.simulation_time,
				simulation.organisms.size(), simulation.births, simulation.deaths, simulation.highest_generation,
				energy / maxi(1, simulation.organisms.size()), consumed, Time.get_ticks_msec() - started])
	quit()
