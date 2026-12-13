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
var development: Dictionary[String, float] = {}
var activity: Dictionary[String, float] = {}
# Whole inherited-compatible trait levels earned during the current lifetime.
var trait_bonus: Dictionary[String, int] = {}
var trait_experience: Dictionary[String, float] = {}


func expressed_level(id: String) -> float:
	return genome.get_structure_level(id) * development.get(id, 1.0) * activity.get(id, 1.0)


# Уровни доступны отрисовке; вызов возвращает затраченную энергию.
func update_structures(delta: float, usage: Dictionary[String, float]) -> float:
	var cost := 0.0
	for id in StructureCatalog.IDS:
		if not genome.has_structure(id):
			continue
		var demand := clampf(usage.get(id, 0.0), 0.0, 1.0)
		var previous: float = development.get(id, 1.0)
		var previous_activity: float = activity.get(id, 1.0)
		development[id] = adapt(previous, lerpf(0.55, 1.0, demand), delta)
		activity[id] = adapt(previous_activity, lerpf(0.5, 1.0, demand), delta * 4.0)
		cost += absf(development[id] - previous) + absf(activity[id] - previous_activity)
	return cost


func _init(source_genome: OrganismGenome) -> void:
	genome = source_genome


func get_plasticity_factor() -> float:
	var normalized := inverse_lerp(
		1.0,
		10.0,
		clampf(float(genome.get_trait("plasticity") + trait_bonus.get("plasticity", 0)), 1.0, 10.0)
	)

	return lerpf(0.5, 1.5, normalized)


func update_adaptation(
	delta: float,
	cold_stress: float,
	heat_stress: float,
	chemical_stress: float,
	starvation_stress: float,
	light_intensity: float
) -> float:

	if not is_finite(delta) or delta <= 0.0:
		return 0.0

	var old_cold := cold_adaptation
	var old_heat := heat_adaptation
	var old_chemical := chemical_adaptation
	var old_starvation := starvation_adaptation
	var old_light := light_adaptation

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
	# Обратная акклиматизация пассивна; оплачиваем только приобретение.
	return (maxf(0.0, cold_adaptation - old_cold) + maxf(0.0, heat_adaptation - old_heat)
		+ maxf(0.0, chemical_adaptation - old_chemical)
		+ maxf(0.0, starvation_adaptation - old_starvation)
		+ maxf(0.0, light_adaptation - old_light))


func adapt(
	current: float,
	target: float,
	delta: float
) -> float:

	if not is_finite(target) or not is_finite(delta) or delta <= 0.0:
		return current
	target = clampf(target, 0.0, 1.0)

	if current == target:
		return current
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
	development.clear()
	activity.clear()
	trait_bonus.clear()
	trait_experience.clear()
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
