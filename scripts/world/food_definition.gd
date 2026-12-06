class_name FoodDefinition
extends RefCounted

enum StorageMode { GRID, OBJECT }

var id: StringName
var display_name: String
var description: String
var energy_density: float
var digestibility: float
var storage_mode: StorageMode
var base_capacity: float
var spawn_density: float
var initial_stock_multiplier: float
var noise_frequency: float
var noise_threshold: float
var noise_octaves: int
var noise_seed_offset: int
var domain_warp_amplitude: float
var patch_contrast: float
var patch_density: float
var max_local_capacity: float
var preferred_temperature: float
var temperature_tolerance: float
var light_dependency: float
var chemical_signal_strength: float
var regeneration_rate: float
var decay_rate: float
var visual_color: Color
var visual_size: float
var visual_density: float
var visual_variant: int


func _init(values: Dictionary) -> void:
	id = StringName(values.id)
	display_name = str(values.display_name)
	description = str(values.description)
	energy_density = maxf(0.0, float(values.energy_density))
	digestibility = clampf(float(values.digestibility), 0.0, 1.0)
	storage_mode = int(values.storage_mode)
	base_capacity = maxf(0.0, float(values.base_capacity))
	spawn_density = clampf(float(values.spawn_density), 0.0, 1.0)
	initial_stock_multiplier = maxf(0.0, float(values.initial_stock_multiplier))
	noise_frequency = maxf(0.0001, float(values.noise_frequency))
	noise_threshold = clampf(float(values.noise_threshold), -1.0, 1.0)
	noise_octaves = maxi(1, int(values.noise_octaves))
	noise_seed_offset = int(values.get("noise_seed_offset", 0))
	domain_warp_amplitude = maxf(0.0, float(values.get("domain_warp_amplitude", 0.0)))
	patch_contrast = maxf(0.0, float(values.patch_contrast))
	patch_density = maxf(0.0, float(values.get("patch_density", 1.0)))
	max_local_capacity = maxf(0.0, float(values.get("max_local_capacity", base_capacity)))
	preferred_temperature = float(values.preferred_temperature)
	temperature_tolerance = maxf(0.1, float(values.temperature_tolerance))
	light_dependency = clampf(float(values.light_dependency), 0.0, 1.0)
	chemical_signal_strength = maxf(0.0, float(values.chemical_signal_strength))
	regeneration_rate = maxf(0.0, float(values.regeneration_rate))
	decay_rate = maxf(0.0, float(values.decay_rate))
	visual_color = values.visual_color
	visual_size = maxf(0.1, float(values.visual_size))
	visual_density = clampf(float(values.visual_density), 0.0, 1.0)
	visual_variant = int(values.visual_variant)
