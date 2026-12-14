class_name OrganismStats
extends RefCounted

const ATTACK_COST_PER_SECOND := 0.55
const PREY_ASSIMILATION_FACTOR := 0.85
const PURSUIT_COST_PER_SECOND := 0.20


func attack_damage_per_second() -> float:
	return 2.0 + body_radius * 0.15


var genome: OrganismGenome
var phenotype: OrganismPhenotype


# Physical properties
var body_radius: float = 0.0
var max_speed: float = 0.0
var acceleration: float = 0.0
var turn_speed: float = 0.0
var detection_radius: float = 0.0


# Vital capacity
var max_energy: float = 0.0
var max_health: float = 0.0
var max_age: float = 0.0


# Energy consumption
var basal_energy_cost: float = 0.0
var movement_energy_cost: float = 0.0


# Environmental resistance
var optimal_temperature: float = 24.0
var temperature_tolerance: float = 0.0
var chemical_resistance: float = 0.0
var damage_resistance: float = 0.0


# Feeding
var feeding_efficiency: float = 0.0
var digestion_rate: float = 0.0
var photosynthesis_rate: float = 0.0


# Reproduction
var division_time: float = 0.0
var division_energy_cost: float = 0.0
var reproduction_threshold: float = 0.0


func _init(
	source_genome: OrganismGenome,
	source_phenotype: OrganismPhenotype
) -> void:

	genome = source_genome
	phenotype = source_phenotype

	recalculate()


func trait_factor(trait_id: String) -> float:
	return inverse_lerp(
		1.0,
		10.0,
		clampf(float(genome.get_trait(trait_id) + phenotype.trait_bonus.get(trait_id, 0)), 1.0, 10.0)
	)


func structure_factor(structure_id: String) -> float:
	return phenotype.expressed_level(structure_id) / float(StructureCatalog.MAX_LEVEL)

func recalculate() -> void:
	calculate_physical_stats()
	calculate_vital_stats()
	calculate_energy_stats()
	calculate_resistance_stats()
	calculate_feeding_stats()
	calculate_reproduction_stats()

func calculate_physical_stats() -> void:
	var size_factor := trait_factor("size")
	var mobility := trait_factor("mobility")
	var membrane := trait_factor("membrane_strength")
	var plasticity := trait_factor("plasticity")
	var sensitivity := trait_factor("sensitivity")

	var pseudopodia := structure_factor("pseudopodia")
	var flagella := structure_factor("flagella")
	var cilia := structure_factor("cilia")
	var shell := structure_factor("protective_shell")

	body_radius = lerpf(8.0, 24.0, size_factor)

	var base_speed := lerpf(20.0, 92.0, mobility)

	var propulsion := (
		pseudopodia * 0.8
		+ flagella * 1.8
		+ cilia * 1.2
	)

	var size_penalty := lerpf(
		1.0, 0.65, size_factor
	)

	var membrane_penalty := lerpf(
		1.0, 0.8, membrane
	)

	var shell_penalty := lerpf(
		1.0, 0.65, shell
	)

	max_speed = (
		base_speed
		* propulsion
		* size_penalty
		* membrane_penalty
		* shell_penalty
	)

	acceleration = max_speed * lerpf(
		1.0, 3.0, mobility
	)

	turn_speed = lerpf(
		1.0, 4.0, plasticity
	)

	turn_speed *= 1.0 + cilia * 0.8

	detection_radius = lerpf(
		35.0, 180.0, sensitivity
	)
	detection_radius *= 1.0 + 0.2 * structure_factor("photoreceptor")
	
func calculate_vital_stats() -> void:
	var size_factor := trait_factor("size")
	var membrane := trait_factor("membrane_strength")
	var metabolism := trait_factor("metabolism")

	max_energy = lerpf(
		60.0, 200.0, size_factor
	)

	max_health = lerpf(
		40.0, 140.0, size_factor
	)

	max_health *= lerpf(
		1.0, 1.25, membrane
	)

	max_age = lerpf(
		525.0, 825.0, size_factor
	)

	max_age *= lerpf(
		1.0, 0.75, metabolism
	)
	
func calculate_energy_stats() -> void:
	var size_factor := trait_factor("size")
	var metabolism := trait_factor("metabolism")
	var mobility := trait_factor("mobility")
	var membrane := trait_factor("membrane_strength")

	var maintenance: float = 0.0

	maintenance += trait_factor("thermotolerance") * 0.12
	maintenance += trait_factor("plasticity") * 0.10
	maintenance += trait_factor("chemical_resistance") * 0.12
	maintenance += trait_factor("sensitivity") * 0.08
	maintenance += trait_factor("feeding_efficiency") * 0.08
	maintenance += membrane * 0.10

	var structure_cost: float = 0.0

	for structure_id in StructureCatalog.IDS:
		structure_cost += (
			structure_factor(structure_id) * 0.08
		)

	basal_energy_cost = (
		0.2
		+ size_factor * 0.4
		+ metabolism * 0.5
		+ maintenance
		+ structure_cost
	)

	basal_energy_cost *= (
		1.0 - phenotype.starvation_adaptation * 0.25
	)

	movement_energy_cost = lerpf(
		0.08, 0.45, mobility
	)

	movement_energy_cost *= lerpf(
		1.0, 2.0, size_factor
	)

func calculate_resistance_stats() -> void:
	var thermal := trait_factor("thermotolerance")
	var chemical := trait_factor("chemical_resistance")
	var membrane := trait_factor("membrane_strength")
	var shell := structure_factor("protective_shell")

	temperature_tolerance = lerpf(
		3.0, 16.0, thermal
	)

	chemical_resistance = lerpf(
		0.05, 0.65, chemical
	)

	chemical_resistance += shell * 0.15

	damage_resistance = (
		membrane * 0.4
		+ shell * 0.4
	)

	chemical_resistance = clampf(
		chemical_resistance, 0.0, 0.85
	)

	damage_resistance = clampf(
		damage_resistance, 0.0, 0.85
	)

func get_temperature_stress(
	temperature: float
) -> float:

	var difference := (
		temperature - optimal_temperature
	)

	var excess := maxf(
		0.0,
		absf(difference) - temperature_tolerance
	)

	return clampf(excess / 20.0, 0.0, 1.0)


func get_effective_temperature_stress(
	temperature: float
) -> float:

	var stress := get_temperature_stress(
		temperature
	)

	var adaptation := phenotype.cold_adaptation

	if temperature > optimal_temperature:
		adaptation = phenotype.heat_adaptation

	return stress * (1.0 - adaptation * 0.35)


func get_chemical_stress(toxicity: float) -> float:
	return (
		clampf(toxicity, 0.0, 1.0)
		* (1.0 - chemical_resistance)
	)


func get_effective_chemical_stress(
	toxicity: float
) -> float:

	return (
		get_chemical_stress(toxicity)
		* (1.0 - phenotype.chemical_adaptation * 0.30)
	)


func get_received_damage(raw_damage: float) -> float:
	return (
		maxf(0.0, raw_damage)
		* (1.0 - damage_resistance)
	)
	
func calculate_feeding_stats() -> void:
	var feeding := trait_factor("feeding_efficiency")
	var metabolism := trait_factor("metabolism")

	var pseudopodia := structure_factor("pseudopodia")
	var cilia := structure_factor("cilia")
	var chloroplasts := structure_factor("chloroplasts")

	feeding_efficiency = lerpf(
		0.35, 0.85, feeding
	)

	feeding_efficiency += pseudopodia * 0.08
	feeding_efficiency += cilia * 0.07

	feeding_efficiency = clampf(
		feeding_efficiency, 0.0, 1.0
	)

	digestion_rate = lerpf(
		0.5, 3.0, metabolism
	)

	# Photosynthetic membranes occupy space otherwise available for digestion.
	digestion_rate /= 1.0 + chloroplasts * 0.45
	photosynthesis_rate = (
		# Independent light capture sites give diminishing returns as coverage grows.
		(2.0 * chloroplasts / (1.0 + chloroplasts))
		* lerpf(1.65, 3.8, metabolism)
	)

	# Capture structures compete with light collection for the same surface.
	# Use inherited capacity, so briefly idle appendages cannot erase the cost.
	var capture_load := float(genome.get_structure_level("pseudopodia") + genome.get_structure_level("cilia")) / StructureCatalog.MAX_LEVEL
	photosynthesis_rate *= (1.0 + phenotype.light_adaptation * 0.20) / (1.0 + capture_load)

func can_photosynthesize() -> bool:
	return genome.has_structure("chloroplasts")


func get_photosynthesis_income(
	light_intensity: float
) -> float:

	if not can_photosynthesize():
		return 0.0

	return (
		photosynthesis_rate
		* clampf(light_intensity, 0.0, 1.0)
	)


func get_food_energy(raw_energy: float) -> float:
	return (
		maxf(0.0, raw_energy)
		* feeding_efficiency
	)

func calculate_reproduction_stats() -> void:
	var division := trait_factor("division_rate")
	var size_factor := trait_factor("size")

	division_time = lerpf(
		120.0, 25.0, division
	)

	division_time *= lerpf(
		1.0, 1.5, size_factor
	)

	division_energy_cost = (
		max_energy * lerpf(0.10, 0.25, division)
	)

	reproduction_threshold = max_energy * 0.9

func get_stats() -> Dictionary:
	return {
		"body_radius": body_radius,
		"max_speed": max_speed,
		"acceleration": acceleration,
		"turn_speed": turn_speed,
		"detection_radius": detection_radius,

		"max_energy": max_energy,
		"max_health": max_health,
		"max_age": max_age,

		"basal_energy_cost": basal_energy_cost,
		"movement_energy_cost": movement_energy_cost,

		"optimal_temperature": optimal_temperature,
		"temperature_tolerance": temperature_tolerance,
		"chemical_resistance": chemical_resistance,
		"damage_resistance": damage_resistance,

		"feeding_efficiency": feeding_efficiency,
		"digestion_rate": digestion_rate,
		"photosynthesis_rate": photosynthesis_rate,

		"division_time": division_time,
		"division_energy_cost": division_energy_cost,
		"reproduction_threshold": reproduction_threshold
	}

func capture_rate(id: StringName) -> float:
	var structure := "pseudopodia" if id == FoodCatalog.RICH_ORGANIC_MATTER else "cilia"
	return digestion_rate * 6.0 * (1.0 + 0.4 * structure_factor(structure))
