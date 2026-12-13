extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	print("seed,mode,interval,seconds,living,births,deaths,mean_energy,food_mass,distance,cpu_ms")
	var long_run := "--long" in OS.get_cmdline_user_args()
	var duration := 1800 if long_run else 20
	for seed in ([42,52,81,123,314,901] if long_run else [42,52]):
		for mode in ["full","mixed","background"]:
			for interval in [0.25,0.5,1.0,2.0]:
				if long_run and (mode != "mixed" or interval != 1.0):
					continue
				if mode == "full" and interval != 1.0:
					continue
				var grid := WorldGenerator.generate(seed)
				var sim := SimulationManager.new(grid,seed)
				sim.offscreen_biology_enabled = mode != "full"
				sim.offscreen_update_interval = interval
				var genome := OrganismGenome.new()
				for id in TraitCatalog.DATA:
					genome.set_trait_value(id,3)
				if long_run:
					match seed:
						52:
							genome.set_trait_value("feeding_efficiency",8)
						81:
							genome.set_trait_value("mobility",9)
							genome.set_trait_value("metabolism",8)
						123:
							genome.set_trait_value("sensitivity",9)
						314:
							genome.set_trait_value("chemical_resistance",9)
						901:
							genome.set_structure_level("chloroplasts",3)
				sim.seed_population(genome,25,1,grid.center)
				if mode == "mixed":
					sim.set_visible_bounds(Rect2(grid.center-Vector2(300,0),Vector2(600,300)))
				elif mode == "background":
					sim.set_visible_bounds(Rect2(Vector2.ZERO,Vector2.ONE))
				var cohort := sim.organisms.values()
				var start := Time.get_ticks_msec()
				for tick in duration * 20:
					sim.step(0.05)
					if sim.organisms.is_empty() and long_run:
						break
				var energy := 0.0
				var distance := 0.0
				var mass := 0.0
				for cell: Organism in sim.organisms.values():
					energy += cell.state.energy
				for cell: Organism in cohort:
					distance += cell.history.distance
				for amount in sim.food.consumed_mass.values():
					mass += float(amount)
				print("%d,%s,%.2f,%.2f,%d,%d,%d,%.3f,%.3f,%.3f,%d" % [seed,mode,interval,sim.simulation_time,sim.organisms.size(),sim.births,sim.deaths,energy/maxi(1,sim.organisms.size()),mass,distance,Time.get_ticks_msec()-start])
	quit()
