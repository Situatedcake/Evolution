class_name FoodCatalog
extends RefCounted

const BACTERIOPLANKTON: StringName = &"bacterioplankton"
const MICROALGAE: StringName = &"microalgae"
const RICH_ORGANIC_MATTER: StringName = &"rich_organic_matter"
const DETRITUS: StringName = &"detritus"
const IDS: Array[StringName] = [BACTERIOPLANKTON, MICROALGAE, RICH_ORGANIC_MATTER, DETRITUS]

static var _definitions: Dictionary[StringName, FoodDefinition] = {}
static var _extra_ids: Array[StringName] = []
static var _grid_ids_cache: Array[StringName] = []
static var _feeding_ids_cache: Array[StringName] = []


static func _ensure_definitions() -> void:
	if not _definitions.is_empty():
		return
	_register(FoodDefinition.new({"id": BACTERIOPLANKTON, "display_name": "Бактериопланктон",
	"description": "Распространённый, но кластерный ресурс", "energy_density": 1.0, "digestibility": 0.97,
	"storage_mode": FoodDefinition.StorageMode.GRID, "base_capacity": 210.0, "spawn_density": 1.0,
	"initial_stock_multiplier": 1.12,
	"noise_frequency": 0.024, "noise_threshold": 0.52, "noise_octaves": 3,
	"noise_seed_offset": 15485863, "domain_warp_amplitude": 12.0, "patch_contrast": 1.0,
	"patch_density": 1.0, "max_local_capacity": 310.0,
		"preferred_temperature": 24.0, "temperature_tolerance": 24.0, "light_dependency": 0.0,
		"chemical_signal_strength": 0.0, "regeneration_rate": 0.0, "decay_rate": 0.0,
		"visual_color": Color(0.42, 0.88, 0.68, 0.78), "visual_size": 2.8, "visual_density": 0.45, "visual_variant": 0}))
	_register(FoodDefinition.new({"id": MICROALGAE, "display_name": "Микроводоросли",
		"description": "Пятнистые колонии, зависящие от освещения и температуры", "energy_density": 3.0,
		"digestibility": 0.72, "storage_mode": FoodDefinition.StorageMode.GRID, "base_capacity": 28.0,
	"spawn_density": 0.82, "initial_stock_multiplier": 1.0,
	"noise_frequency": 0.032, "noise_threshold": 0.55, "noise_octaves": 3,
	"noise_seed_offset": 32452843, "domain_warp_amplitude": 8.0, "patch_contrast": 1.1,
	"patch_density": 1.0, "max_local_capacity": 88.0,
		"preferred_temperature": 25.0, "temperature_tolerance": 11.0,
		"light_dependency": 0.72, "chemical_signal_strength": 0.0, "regeneration_rate": 0.0,
		"decay_rate": 0.0, "visual_color": Color(0.78, 0.9, 0.3, 0.88), "visual_size": 3.5,
		"visual_density": 0.26, "visual_variant": 1}))
	_register(FoodDefinition.new({"id": RICH_ORGANIC_MATTER, "display_name": "Богатое органическое вещество",
		"description": "Редкие локальные скопления с частичным потреблением", "energy_density": 8.0,
		"digestibility": 0.58, "storage_mode": FoodDefinition.StorageMode.OBJECT, "base_capacity": 180.0,
	"spawn_density": 0.08, "initial_stock_multiplier": 1.0,
	"noise_frequency": 0.055, "noise_threshold": 0.56, "noise_octaves": 3,
	"noise_seed_offset": 49979687, "domain_warp_amplitude": 5.0, "patch_contrast": 1.4,
	"patch_density": 1.0, "max_local_capacity": 190.0,
		"preferred_temperature": 24.0, "temperature_tolerance": 30.0,
		"light_dependency": 0.0, "chemical_signal_strength": 0.0, "regeneration_rate": 0.0,
		"decay_rate": 0.0, "visual_color": Color(0.95, 0.48, 0.23, 0.96), "visual_size": 7.0,
		"visual_density": 0.75, "visual_variant": 2}))
	_register(FoodDefinition.new({"id": DETRITUS, "display_name": "Детрит",
		"description": "Остатки клеток и отходы, накапливающиеся в ходе симуляции", "energy_density": 4.0,
		"digestibility": 0.75, "storage_mode": FoodDefinition.StorageMode.GRID, "base_capacity": 120.0,
	"spawn_density": 0.0, "initial_stock_multiplier": 1.0,
	"noise_frequency": 0.03, "noise_threshold": 1.0, "noise_octaves": 1,
	"noise_seed_offset": 0, "domain_warp_amplitude": 0.0, "patch_density": 1.0, "max_local_capacity": 120.0,
		"patch_contrast": 0.0, "preferred_temperature": 24.0, "temperature_tolerance": 40.0,
		"light_dependency": 0.0, "chemical_signal_strength": 0.0, "regeneration_rate": 0.0,
		"decay_rate": 0.01, "visual_color": Color(0.73, 0.59, 0.42, 0.86), "visual_size": 3.2,
		"visual_density": 0.3, "visual_variant": 3}))


static func _register(definition: FoodDefinition) -> void:
	if not IDS.has(definition.id) and not _extra_ids.has(definition.id):
		_extra_ids.append(definition.id)
	_definitions[definition.id] = definition
	_grid_ids_cache.clear()
	_feeding_ids_cache.clear()


static func register_definition(definition: FoodDefinition) -> bool:
	_ensure_definitions()
	if definition == null or definition.id == &"" or _definitions.has(definition.id):
		return false
	_register(definition)
	return true


static func get_definition(id: StringName) -> FoodDefinition:
	_ensure_definitions()
	return _definitions.get(id) as FoodDefinition


static func all_ids() -> Array[StringName]:
	_ensure_definitions()
	var result := IDS.duplicate()
	result.append_array(_extra_ids)
	return result


static func grid_ids() -> Array[StringName]:
	_ensure_definitions()
	if not _grid_ids_cache.is_empty():
		return _grid_ids_cache
	for id in all_ids():
		if _definitions[id].storage_mode == FoodDefinition.StorageMode.GRID:
			_grid_ids_cache.append(id)
	return _grid_ids_cache


static func feeding_ids() -> Array[StringName]:
	_ensure_definitions()
	if _feeding_ids_cache.is_empty():
		_feeding_ids_cache = grid_ids().duplicate()
		_feeding_ids_cache.sort_custom(func(a: StringName, b: StringName) -> bool:
			var da := _definitions[a]
			var db := _definitions[b]
			return da.energy_density * da.digestibility > db.energy_density * db.digestibility)
	return _feeding_ids_cache


static func object_ids() -> Array[StringName]:
	_ensure_definitions()
	var result: Array[StringName] = []
	for id in all_ids():
		if _definitions[id].storage_mode == FoodDefinition.StorageMode.OBJECT:
			result.append(id)
	return result


static func is_valid_id(id: StringName) -> bool:
	return get_definition(id) != null


static func get_energy_density(id: StringName) -> float:
	var definition := get_definition(id)
	return definition.energy_density if definition != null else 0.0


static func get_generation_parameters(id: StringName) -> Dictionary:
	var definition := get_definition(id)
	if definition == null:
		return {}
	return {"base_capacity": definition.base_capacity, "spawn_density": definition.spawn_density,
		"noise_frequency": definition.noise_frequency, "noise_threshold": definition.noise_threshold,
		"noise_octaves": definition.noise_octaves, "patch_contrast": definition.patch_contrast,
		"noise_seed_offset": definition.noise_seed_offset,
		"domain_warp_amplitude": definition.domain_warp_amplitude,
		"patch_density": definition.patch_density,
		"max_local_capacity": definition.max_local_capacity,
		"preferred_temperature": definition.preferred_temperature,
		"temperature_tolerance": definition.temperature_tolerance,
		"light_dependency": definition.light_dependency,
		"initial_stock_multiplier": definition.initial_stock_multiplier}


static func get_visual_parameters(id: StringName) -> Dictionary:
	var definition := get_definition(id)
	if definition == null:
		return {}
	return {"color": definition.visual_color, "size": definition.visual_size,
		"density": definition.visual_density, "variant": definition.visual_variant}


