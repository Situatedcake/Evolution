class_name OrganismState
extends RefCounted

enum Action { WANDER, SEEK_FOOD, FEED, ESCAPE, REST, DIVIDE, EXPLORE, SEEK_LIGHT, PHOTOSYNTHESIS, HUNT }
enum Death { NONE, STARVATION, THERMAL_STRESS, CHEMICAL_DAMAGE, PREDATION, OLD_AGE }
const DEATH_NAMES := ["", "Starvation", "Thermal stress", "Chemical damage", "Predation", "Old age"]

var organism_id: int
var species_id: int
var parent_id: int
var generation: int
var stats: OrganismStats
var age := 0.0:
	set(value):
		if is_finite(value):
			age = maxf(0.0, value)
var energy: float:
	set(value):
		if is_finite(value):
			energy = clampf(value, 0.0, stats.max_energy)
var health: float:
	set(value):
		if is_finite(value):
			health = clampf(value, 0.0, stats.max_health)
var division_progress := 0.0:
	set(value):
		if is_finite(value):
			division_progress = clampf(value, 0.0, 1.0)
var direction := Vector2.RIGHT:
	set(value):
		if value.is_finite() and not value.is_zero_approx():
			direction = value.normalized()
var speed := 0.0:
	set(value):
		if is_finite(value):
			speed = maxf(0.0, value)
var reproduction_energy_fraction := 0.9
var action := Action.WANDER
var alive := true
var death_cause := Death.NONE


func _init(capabilities: OrganismStats, id: int, species: int, initial_energy: float,
		parent: int = 0, depth: int = 0) -> void:
	stats = capabilities
	organism_id = id
	species_id = species
	parent_id = parent
	generation = depth
	health = stats.max_health
	energy = initial_energy


func gain_energy(amount: float) -> float:
	var before := energy
	if alive and is_finite(amount) and amount > 0.0:
		energy += amount
	return energy - before


func spend_energy(amount: float) -> float:
	var before := energy
	if alive and is_finite(amount) and amount > 0.0:
		energy -= amount
	return before - energy


func damage(amount: float, cause: Death) -> float:
	var before := health
	if alive and is_finite(amount) and amount > 0.0 and cause != Death.NONE:
		health -= stats.get_received_damage(amount)
		if health <= 0.0:
			die(cause)
	return before - health


func heal(amount: float) -> float:
	var before := health
	if alive and is_finite(amount) and amount > 0.0:
		health += amount
	return health - before


func advance_age(delta: float) -> void:
	if alive and is_finite(delta) and delta > 0.0:
		age = minf(stats.max_age, age + delta)
		if age >= stats.max_age:
			die(Death.OLD_AGE)


func can_divide() -> bool:
	return alive and division_progress >= 1.0 and energy >= maxf(stats.division_energy_cost, stats.max_energy * clampf(reproduction_energy_fraction, 0.0, 1.0))


func die(cause: Death) -> bool:
	if not alive or cause == Death.NONE:
		return false
	alive = false
	death_cause = cause
	speed = 0.0
	return true
