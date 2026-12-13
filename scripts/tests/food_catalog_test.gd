extends SceneTree


func _initialize() -> void:
	var ids := FoodCatalog.all_ids()
	assert(ids == FoodCatalog.IDS)
	for id in ids:
		var definition := FoodCatalog.get_definition(id)
		assert(definition != null and FoodCatalog.is_valid_id(id))
		assert(definition.energy_density > 0.0 and definition.digestibility > 0.0)
		assert(not FoodCatalog.get_generation_parameters(id).is_empty())
		assert(not FoodCatalog.get_visual_parameters(id).is_empty())
	assert(FoodCatalog.get_energy_density(FoodCatalog.MICROALGAE) == 3.0)
	var detritus := FoodCatalog.get_definition(FoodCatalog.DETRITUS)
	assert(detritus.decay_rate == 0.01 and detritus.energy_density == 4.0 and detritus.digestibility == 0.75)
	assert(FoodCatalog.grid_ids().size() == 3 and FoodCatalog.object_ids().size() == 1)
	assert(not FoodCatalog.is_valid_id(&"not_a_food"))
	var extension := FoodDefinition.new({"id": &"catalog_test", "display_name": "Test",
		"description": "Extensibility check", "energy_density": 4.0, "digestibility": 0.5,
		"storage_mode": FoodDefinition.StorageMode.GRID, "base_capacity": 10.0, "spawn_density": 1.0,
		"initial_stock_multiplier": 1.0, "noise_frequency": 0.03, "noise_threshold": 0.0,
		"noise_octaves": 2, "patch_contrast": 1.0, "preferred_temperature": 24.0,
		"temperature_tolerance": 10.0, "light_dependency": 0.0, "chemical_signal_strength": 0.0,
		"regeneration_rate": 0.0, "decay_rate": 0.0, "visual_color": Color.WHITE,
		"visual_size": 2.0, "visual_density": 0.5, "visual_variant": 0})
	assert(FoodCatalog.register_definition(extension))
	assert(not FoodCatalog.register_definition(extension))
	assert(FoodCatalog.all_ids().has(&"catalog_test") and FoodCatalog.grid_ids().has(&"catalog_test"))
	print("FOOD CATALOG TESTS PASSED")
	quit()
