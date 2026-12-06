class_name Organism
extends RefCounted

const MOVEMENT_STRUCTURES: Array[String] = ["pseudopodia", "flagella", "cilia"]
const FEEDING_STRUCTURES: Array[String] = ["pseudopodia", "cilia"]

var genome: OrganismGenome
var phenotype: OrganismPhenotype
var stats: OrganismStats
var state: OrganismState
var history := LifeHistory.new()
var behavior := OrganismBehavior.new()
var position: Vector2
var _usage: Dictionary[String, float] = {}


func _init(source: OrganismGenome, id: int, species: int, parent: int = 0, depth: int = 0) -> void:
	genome = source.clone()
	phenotype = OrganismPhenotype.new(genome)
	stats = OrganismStats.new(genome, phenotype)
	state = OrganismState.new(stats, id, species, 0.0, parent, depth)


func advance(dt: float, grid: WorldGrid, food: FoodSystem, rng: RandomNumberGenerator) -> void:
	if not state.alive:
		return
	dt = minf(dt, stats.max_age - state.age)
	_usage.clear()
	behavior.rethink_in -= dt
	if behavior.rethink_in <= 0.0:
		stats.recalculate()
		behavior.decide(state, position, grid, rng)
		if behavior.sensed_light:
			_usage["photoreceptor"] = 1.0
	var travelled := move(dt, grid)
	var i := grid.index_at(position)
	var cost := state.spend_energy(stats.basal_energy_cost * dt)
	cost += state.spend_energy(stats.movement_energy_cost * travelled / maxf(stats.max_speed, 0.01))
	if cost > 0.0:
		food.deposit(i, cost * 0.04, 0.0)
	feed(dt, grid, food, i)
	var thermal := stats.get_effective_temperature_stress(grid.temperature[i])
	var cold := thermal if grid.temperature[i] < stats.optimal_temperature else 0.0
	var heat := thermal - cold
	var chemical := stats.get_effective_chemical_stress(grid.toxicity(i))
	var starving := state.energy < stats.max_energy * 0.1
	if genome.has_structure("protective_shell") and (thermal > 0.0 or chemical > 0.0):
		_usage["protective_shell"] = 1.0
	# Ограничение времени пластичности запасом энергии покрывает максимальную скорость затрат.
	var adapt_time := minf(dt, state.energy * 0.5)
	var adaptation := phenotype.update_adaptation(adapt_time, cold, heat, chemical, float(starving), grid.light[i])
	adaptation += phenotype.update_structures(adapt_time, _usage)
	state.spend_energy(adaptation)
	state.advance_age(dt)
	history.damage_received += state.damage(thermal * 2.4 * dt, OrganismState.Death.THERMAL_STRESS)
	history.damage_received += state.damage(chemical * 1.7 * dt, OrganismState.Death.CHEMICAL_DAMAGE)
	if state.energy <= 0.0:
		history.damage_received += state.damage(2.0 * dt, OrganismState.Death.STARVATION)
	if state.action == OrganismState.Action.REST and state.energy > stats.max_energy * 0.3:
		state.spend_energy(state.heal(0.8 * dt) * 0.65)
	if state.energy >= stats.max_energy * 0.65:
		state.division_progress += dt / stats.division_time
	if state.can_divide():
		state.action = OrganismState.Action.DIVIDE
	history.record_step(dt, travelled, starving, cold, heat, chemical, grid.light[i], _usage)


func move(dt: float, grid: WorldGrid) -> float:
	var moving := false
	match state.action:
		OrganismState.Action.WANDER, OrganismState.Action.SEEK_FOOD, OrganismState.Action.ESCAPE:
			moving = true
	var target_speed := stats.max_speed if moving else 0.0
	state.speed = move_toward(state.speed, target_speed, stats.acceleration * dt)
	var angle := rotate_toward(state.direction.angle(), behavior.desired_direction.angle(), stats.turn_speed * dt)
	state.direction = Vector2.from_angle(angle)
	var previous := position
	position = grid.bound_position(position + state.direction * state.speed * dt)
	var travelled := previous.distance_to(position)
	if travelled > 0.0:
		for id: String in MOVEMENT_STRUCTURES:
			if genome.has_structure(id):
				_usage[id] = 1.0
	return travelled


func feed(dt: float, grid: WorldGrid, food: FoodSystem, i: int) -> void:
	if state.action == OrganismState.Action.FEED:
		var needed := (stats.max_energy - state.energy) / stats.feeding_efficiency
		var raw := food.consume(i, minf(needed, stats.digestion_rate * 6.0 * dt))
		history.food_energy += state.gain_energy(stats.get_food_energy(raw))
		if raw > 0.0:
			for id: String in FEEDING_STRUCTURES:
				if genome.has_structure(id):
					_usage[id] = 1.0
	var photo := state.gain_energy(stats.get_photosynthesis_income(grid.light[i]) * dt)
	history.photosynthesis_energy += photo
	if photo > 0.0:
		_usage["chloroplasts"] = 1.0


func divide(id: int, grid: WorldGrid, rng: RandomNumberGenerator) -> Organism:
	if not state.can_divide():
		return null
	# Точка подключения будущего MutationEngine: родительская история доступна до рождения.
	var child := Organism.new(genome, id, state.species_id, state.organism_id, state.generation + 1)
	state.spend_energy(stats.division_energy_cost)
	child.state.energy = state.spend_energy(state.energy * 0.5)
	var axis := Vector2.RIGHT.rotated(rng.randf() * TAU)
	var offset := axis * (stats.body_radius + child.stats.body_radius) * 1.05
	var candidate := position + offset
	if candidate.x < 0.0 or candidate.x >= grid.extent.x:
		offset.x = -offset.x
	if candidate.y < 0.0 or candidate.y >= grid.extent.y:
		offset.y = -offset.y
	child.position = grid.bound_position(position + offset)
	axis = offset.normalized()
	child.state.direction = axis
	state.direction = -axis
	state.division_progress = 0.0
	history.reproductions += 1
	behavior.rethink_in = 0.0
	return child
