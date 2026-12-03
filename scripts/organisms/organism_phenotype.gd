class_name OrganismPhenotype
extends RefCounted


const ADAPTATION_RATE: float = 0.025
const RECOVERY_RATE: float = 0.01


var genome: OrganismGenome

var cold_adaptation: float = 0.0
var heat_adaptation: float = 0.0
var chemical_adaptation: float = 0.0
var starvation_adaptation: float = 0.0
var light_adaptation: float = 0.0


func _init(source_genome: OrganismGenome) -> void:
	genome = source_genome


func get_plasticity_factor() -> float:
	var normalized := inverse_lerp(
		1.0,
		10.0,
		float(genome.get_trait("plasticity"))
	)

	return lerpf(0.5, 1.5, normalized)


func update_adaptation(
	delta: float,
	cold_stress: float,
	heat_stress: float,
	chemical_stress: float,
	starvation_stress: float,
	light_intensity: float
) -> void:

	if delta <= 0.0:
		return

	cold_adaptation = adapt(
		cold_adaptation,
		cold_stress,
		delta
	)

	heat_adaptation = adapt(
		heat_adaptation,
		heat_stress,
		delta
	)

	chemical_adaptation = adapt(
		chemical_adaptation,
		chemical_stress,
		delta
	)

	starvation_adaptation = adapt(
		starvation_adaptation,
		starvation_stress,
		delta
	)

	var light_target: float = 0.0

	if genome.has_structure("chloroplasts"):
		light_target = light_intensity

	light_adaptation = adapt(
		light_adaptation,
		light_target,
		delta
	)


func adapt(
	current: float,
	target: float,
	delta: float
) -> float:

	target = clampf(target, 0.0, 1.0)

	var rate: float = RECOVERY_RATE

	if target > current:
		rate = ADAPTATION_RATE
		rate *= get_plasticity_factor()

	var weight := 1.0 - exp(-rate * delta)

	return clampf(
		lerpf(current, target, weight),
		0.0,
		1.0
	)


func reset() -> void:
	cold_adaptation = 0.0
	heat_adaptation = 0.0
	chemical_adaptation = 0.0
	starvation_adaptation = 0.0
	light_adaptation = 0.0


func get_adaptations() -> Dictionary:
	return {
		"cold": cold_adaptation,
		"heat": heat_adaptation,
		"chemical": chemical_adaptation,
		"starvation": starvation_adaptation,
		"light": light_adaptation
	}
