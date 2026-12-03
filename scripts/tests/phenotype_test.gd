extends Node


func _ready() -> void:
	run_tests()


func run_tests() -> void:
	var genome := OrganismGenome.new()

	var phenotype := OrganismPhenotype.new(genome)

	# Начальное состояние.
	assert(phenotype.cold_adaptation == 0.0)

	# Воздействие холода в течение 60 секунд.
	for i in range(600):
		phenotype.update_adaptation(
			0.1, 1.0, 0.0, 0.0, 0.0, 0.0
		)

	assert(phenotype.cold_adaptation > 0.0)
	assert(phenotype.cold_adaptation < 1.0)

	var previous := phenotype.cold_adaptation

	# Исчезновение температурного стресса.
	for i in range(600):
		phenotype.update_adaptation(
			0.1, 0.0, 0.0, 0.0, 0.0, 0.0
		)

	assert(phenotype.cold_adaptation < previous)

	# Геном не изменился.
	assert(genome.get_trait("plasticity") == 1)
	assert(genome.get_total_points() == 10)

	# Проверяем влияние пластичности.
	var flexible_genome := genome.clone()
	flexible_genome.set_trait_value("plasticity", 10)

	var flexible := OrganismPhenotype.new(
		flexible_genome
	)

	phenotype.reset()

	phenotype.update_adaptation(
		60.0, 1.0, 0.0, 0.0, 0.0, 0.0
	)

	flexible.update_adaptation(
		60.0, 1.0, 0.0, 0.0, 0.0, 0.0
	)

	assert(
		flexible.cold_adaptation
		> phenotype.cold_adaptation
	)

	# Без хлоропластов световая адаптация невозможна.
	phenotype.update_adaptation(
		60.0, 0.0, 0.0, 0.0, 0.0, 1.0
	)

	assert(phenotype.light_adaptation == 0.0)

	# Добавляем хлоропласты.
	genome.set_structure_level("chloroplasts", 1)

	phenotype.update_adaptation(
		60.0, 0.0, 0.0, 0.0, 0.0, 1.0
	)

	assert(phenotype.light_adaptation > 0.0)

	# Потомок начинает жизнь без приобретённых адаптаций.
	var child := OrganismPhenotype.new(
		genome.clone()
	)

	assert(child.cold_adaptation == 0.0)
	assert(child.light_adaptation == 0.0)
	assert(child.genome.has_structure("chloroplasts"))

	# Проверяем независимость от размера шага.
	var first := OrganismPhenotype.new(genome)
	var second := OrganismPhenotype.new(genome)

	first.update_adaptation(
		60.0, 1.0, 0.0, 0.0, 0.0, 0.0
	)

	for i in range(600):
		second.update_adaptation(
			0.1, 1.0, 0.0, 0.0, 0.0, 0.0
		)

	assert(
		is_equal_approx(
			first.cold_adaptation,
			second.cold_adaptation
		)
	)

	print("==============================")
	print("PHENOTYPE TESTS PASSED")
	print("==============================")
	print("Adaptations: ", phenotype.get_adaptations())
