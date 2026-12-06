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
var previous_position: Vector2
var position: Vector2
var action_time: Dictionary[int, float] = {}
var spent_energy := 0.0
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
		behavior.decide(state, position, grid, food, rng)
		if behavior.sensed_light:
			_usage["photoreceptor"] = 1.0
	action_time[state.action] = action_time.get(state.action, 0.0) + dt
	var travelled := move(dt, grid)
	var i := grid.index_at(position)
	var cost := state.spend_energy(stats.basal_energy_cost * dt)
	cost += state.spend_energy(stats.movement_energy_cost * travelled / maxf(stats.max_speed, 0.01))
	spent_energy += cost
	if cost > 0.0:
		food.deposit(cost * 0.04, 0.0, i)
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


func advance_offscreen(dt: float, grid: WorldGrid, food: FoodSystem, rng: RandomNumberGenerator) -> void:
	behavior.background = true
	var remaining := dt
	var spatial_limit := grid.cell_size * 0.4 / maxf(1.0, stats.max_speed)
	var max_step := minf(0.5, spatial_limit)
	while remaining > 0.000001 and state.alive:
		var step_size := minf(remaining, max_step)
		advance(step_size, grid, food, rng)
		remaining -= step_size
	previous_position = position
	behavior.background = false


func move(dt: float, grid: WorldGrid) -> float:
	var moving := false
	match state.action:
		OrganismState.Action.EXPLORE, OrganismState.Action.SEEK_LIGHT, OrganismState.Action.WANDER, OrganismState.Action.SEEK_FOOD, OrganismState.Action.ESCAPE:
			moving = true
	previous_position = position
	var target_speed := stats.max_speed if moving else 0.0
	var course := behavior.desired_direction
	if moving:
		var distance := position.distance_to(behavior.target)
		course = position.direction_to(behavior.target) if distance > 0.01 else state.direction
		course += behavior.sensors.separation.limit_length(1.0) * 0.45
		if state.action == OrganismState.Action.WANDER:
			target_speed *= 0.55
		elif state.action != OrganismState.Action.ESCAPE:
			target_speed = minf(target_speed, sqrt(2.0 * stats.acceleration * distance))
		if state.action != OrganismState.Action.ESCAPE:
			target_speed *= lerpf(0.65, 1.0, state.energy / stats.max_energy)
	if course.length_squared() < 0.0001:
		course = state.direction
	state.speed = move_toward(state.speed, target_speed, stats.acceleration * dt)
	var angle := rotate_toward(state.direction.angle(), course.angle(), stats.turn_speed * dt)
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
		var consumed_any := false
		var nearby_object := food.find_object(position, stats.body_radius + 12.0)
		var mass_budget := stats.digestion_rate * 6.0 * dt
		if nearby_object != null:
			mass_budget = _feed_type(nearby_object.food_type, mass_budget, food, i, nearby_object)
			consumed_any = mass_budget < stats.digestion_rate * 6.0 * dt
		for type_id in FoodCatalog.feeding_ids():
			if type_id == FoodCatalog.RICH_ORGANIC_MATTER or grid.get_food_amount(type_id, i) <= 0.0:
				continue
			if mass_budget <= 0.0 or state.energy >= stats.max_energy:
				break
			var before := mass_budget
			mass_budget = _feed_type(type_id, mass_budget, food, i)
			consumed_any = consumed_any or mass_budget < before
		if consumed_any:
			for id: String in FEEDING_STRUCTURES:
				if genome.has_structure(id):
					_usage[id] = 1.0
	var photo := state.gain_energy(stats.get_photosynthesis_income(grid.light[i]) * dt)
	history.photosynthesis_energy += photo
	if photo > 0.0:
		_usage["chloroplasts"] = 1.0


func _feed_type(type_id: StringName, mass_budget: float, food: FoodSystem, i: int,
		object: FoodObject = null) -> float:
	if mass_budget <= 0.0 or state.energy >= stats.max_energy:
		return mass_budget
	var definition := FoodCatalog.get_definition(type_id)
	var energy_per_mass := definition.energy_density * definition.digestibility * stats.feeding_efficiency
	if energy_per_mass <= 0.0:
		return mass_budget
	var deficit_mass := (stats.max_energy - state.energy) / energy_per_mass
	var capture := stats.capture_rate(type_id) / maxf(0.001, stats.digestion_rate * 6.0)
	var requested := minf(mass_budget * capture, deficit_mass)
	var raw_mass := food.consume_object(object.id, requested) if object != null else food.consume(i, requested, type_id)
	if raw_mass <= 0.0:
		return mass_budget
	var assimilated := state.gain_energy(stats.get_food_energy(raw_mass * definition.energy_density * definition.digestibility))
	history.record_food(type_id, raw_mass, assimilated)
	return maxf(0.0, mass_budget - raw_mass / capture)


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
