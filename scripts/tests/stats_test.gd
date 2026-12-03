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

	print("==============================")
	print("STATS TESTS PASSED")
	print("==============================")

	for stat_id in stats.get_stats():
		print(stat_id, ": ", stats.get_stats()[stat_id])
