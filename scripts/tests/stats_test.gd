extends Node


func _ready() -> void:
	run_tests()


func run_tests() -> void:
	var genome := OrganismGenome.new()
	var phenotype := OrganismPhenotype.new(genome)
	var stats := OrganismStats.new(genome, phenotype)

	# Initial stats
	assert(stats.max_energy > 0.0)
	assert(stats.max_health > 0.0)
	assert(stats.max_speed > 0.0)
	assert(stats.basal_energy_cost > 0.0)

	# Size
	var old_energy := stats.max_energy
	var old_radius := stats.body_radius

	genome.set_trait_value("size", 10)
	stats.recalculate()

	assert(stats.max_energy > old_energy)
	assert(stats.body_radius > old_radius)

	# Mobility
	var old_speed := stats.max_speed
	var old_movement_cost := stats.movement_energy_cost

	genome.set_trait_value("mobility", 10)
	stats.recalculate()

	assert(stats.max_speed > old_speed)
	assert(stats.movement_energy_cost > old_movement_cost)

	# Structural movement
	genome.set_structure_level("pseudopodia", 0)
	stats.recalculate()

	assert(is_zero_approx(stats.max_speed))

	genome.set_structure_level("flagella", 3)
	stats.recalculate()

	assert(stats.max_speed > 0.0)

	# Photosynthesis
	assert(not stats.can_photosynthesize())
	assert(stats.get_photosynthesis_income(1.0) == 0.0)

	genome.set_structure_level("chloroplasts", 3)
	stats.recalculate()

	assert(stats.can_photosynthesize())
	assert(stats.get_photosynthesis_income(1.0) > 0.0)
	assert(stats.get_photosynthesis_income(0.0) == 0.0)

	# Starvation adaptation
	var old_cost := stats.basal_energy_cost

	phenotype.starvation_adaptation = 1.0
	stats.recalculate()

	assert(is_equal_approx(
		stats.basal_energy_cost,
		old_cost * 0.75
	))

	# Temperature
	assert(stats.get_temperature_stress(24.0) == 0.0)
	assert(stats.get_temperature_stress(0.0) > 0.0)

	var old_stress := (
		stats.get_effective_temperature_stress(0.0)
	)

	phenotype.cold_adaptation = 1.0

	assert(
		stats.get_effective_temperature_stress(0.0)
		< old_stress
	)

	# Chemical resistance
	var old_chemical := stats.get_chemical_stress(1.0)

	genome.set_trait_value("chemical_resistance", 10)
	stats.recalculate()

	assert(stats.get_chemical_stress(1.0) < old_chemical)

	# Protection
	var old_damage := stats.get_received_damage(10.0)

	genome.set_structure_level("protective_shell", 5)
	stats.recalculate()

	assert(stats.get_received_damage(10.0) < old_damage)

	# Reproduction
	var old_division_time := stats.division_time
	var old_division_cost := stats.division_energy_cost

	genome.set_trait_value("division_rate", 10)
	stats.recalculate()

	assert(stats.division_time < old_division_time)
	assert(stats.division_energy_cost > old_division_cost)

	# Numerical safety
	for value in stats.get_stats().values():
		assert(is_finite(float(value)))
		assert(float(value) >= 0.0)

	var usage: Dictionary[String, float] = {"flagella": 1.0}
	var rested_speed := stats.max_speed
	assert(phenotype.update_structures(8.0, {}) > 0.0)
	stats.recalculate()
	assert(stats.max_speed < rested_speed)
	assert(phenotype.expressed_level("pseudopodia") == 0.0)
	var rested := phenotype.expressed_level("flagella")
	phenotype.update_structures(8.0, usage)
	assert(phenotype.expressed_level("flagella") > rested)
	assert(genome.get_structure_level("flagella") == 3)
	var newborn := OrganismPhenotype.new(genome.clone())
	assert(newborn.expressed_level("flagella") == 3.0)

	var state := OrganismState.new(stats, 1, 1, 12.0)
	assert(state.spend_energy(2000.0) == 12.0)
	assert(state.gain_energy(INF) == 0.0)
	state.energy = NAN
	assert(state.energy == 0.0)
	assert(state.gain_energy(2000.0) == stats.max_energy)
	state.division_progress = 2.0
	assert(state.can_divide())
	var injury := state.damage(10.0, OrganismState.Death.PREDATION)
	assert(injury > 0.0 and is_equal_approx(state.heal(100.0), injury))
	state.advance_age(stats.max_age)
	assert(not state.can_divide() and not state.die(OrganismState.Death.PREDATION))
	assert(state.death_cause == OrganismState.Death.OLD_AGE)

	var history := LifeHistory.new()
	for i in 2:
		history.record_step(0.5, 2.0, true, 0.2, 0.0, 0.1, 0.8, usage)
	assert(history.distance == 4.0 and history.starvation_time == 1.0)
	assert(history.use_count["flagella"] == 1 and history.use_time["flagella"] == 1.0)
	assert(history.cold_dose == 0.2 and history.light_exposure == 0.8)
	assert(history.photosynthesis_energy == 0.0 and history.heat_time == 0.0)

	print("==============================")
	print("STATS TESTS PASSED")
	print("==============================")

	for stat_id in stats.get_stats():
		print(stat_id, ": ", stats.get_stats()[stat_id])
