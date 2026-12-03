extends Node


func _ready() -> void:
	run_tests()


func run_tests() -> void:
	var parent := OrganismGenome.new()

	# Проверяем стартовый геном.
	assert(parent.is_valid())
	assert(parent.get_total_points() == 10)
	assert(parent.get_structure_level("pseudopodia") == 1)
	assert(parent.get_structure_level("chloroplasts") == 0)

	# Создаём потомка.
	var child := parent.clone()

	assert(child != parent)

	# Проверяем числовые мутации.
	assert(child.set_trait_value("metabolism", 10))
	assert(child.get_trait("metabolism") == 10)
	assert(parent.get_trait("metabolism") == 1)

	# Проверяем структурные мутации.
	assert(child.set_structure_level("chloroplasts", 1))
	assert(child.has_structure("chloroplasts"))
	assert(not parent.has_structure("chloroplasts"))

	# Проверяем ограничения.
	assert(not child.set_trait_value("metabolism", 11))
	assert(not child.set_structure_level("chloroplasts", 6))
	assert(not child.set_structure_level("unknown", 1))

	# Проверяем деградацию структуры.
	assert(child.set_structure_level("pseudopodia", 0))
	assert(not child.has_structure("pseudopodia"))
	assert(parent.has_structure("pseudopodia"))

	# Проверяем отсутствие бюджета при эволюции.
	for trait_id in child.get_traits().keys():
		assert(child.set_trait_value(trait_id, 5))

	assert(child.get_total_points() == 50)
	assert(child.is_valid())
	assert(not child.is_creator_complete())

	# Проверяем независимость нового генома.
	var another := OrganismGenome.new()
	assert(another.get_structure_level("chloroplasts") == 0)

	print("==============================")
	print("GENOME TESTS PASSED")
	print("==============================")
	print("Parent points: ", parent.get_total_points())
	print("Child points: ", child.get_total_points())
	print("Parent structures: ", parent.get_active_structures())
	print("Child structures: ", child.get_active_structures())
