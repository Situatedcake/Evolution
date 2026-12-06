class_name OrganismBehavior
extends RefCounted

var sensors := OrganismSensors.new()
var desired_direction := Vector2.RIGHT
var rethink_in := 0.0
var sensed_light := false


var utilities: Dictionary = {}
var target := Vector2.ZERO
var target_source := ""
var chosen_at := -10.0
var reason := ""
var last_scan := -100.0
var background := false
var target_key: Variant = null

func decide(state: OrganismState, point: Vector2, grid: WorldGrid, food: FoodSystem, rng: RandomNumberGenerator) -> void:
	var scan_interval := lerpf(1.0, 0.45, state.stats.trait_factor("sensitivity"))
	if background:
		scan_interval *= 2.0
	if state.age - last_scan >= scan_interval or rethink_in <= -0.5 or sensors.danger > 0.38 or state.stats.get_effective_temperature_stress(grid.temperature[grid.index_at(point)]) > 0.38:
		sensors.scan(state, point, grid, food)
		last_scan = state.age
	else:
		# Ближний запас и опасность проверяются при каждом решении.
		var index := grid.index_at(point)
		sensors.danger = state.stats.get_effective_temperature_stress(grid.temperature[index]) + state.stats.get_effective_chemical_stress(grid.toxicity(index))
		sensors.local_food = false
		for id in FoodCatalog.grid_ids():
			sensors.local_food = sensors.local_food or grid.get_food_amount(id, index) > 0.001
		sensors.local_food = sensors.local_food or food.find_object(point, state.stats.body_radius + 12.0) != null
	var stats := state.stats
	rethink_in = rng.randf_range(0.55, 1.0) * (1.6 if background else 1.0)
	sensed_light = stats.structure_factor("photoreceptor") > 0.0
	var hunger := 1.0 - state.energy / stats.max_energy
	var injury := 1.0 - state.health / stats.max_health
	var best_gain := 0.0
	var best_key: Variant = null
	for key in sensors.memory.food:
		var record: Dictionary = sensors.memory.food[key]
		var definition := FoodCatalog.get_definition(record.id)
		var distance := point.distance_to(record.position)
		var travel := distance / maxf(0.01, stats.max_speed)
		var value := definition.energy_density * definition.digestibility * stats.feeding_efficiency
		var mass := minf(record.mass / (1.0 + sensors.neighbors * 0.1), minf(stats.capture_rate(record.id) * 2.0, hunger * stats.max_energy / maxf(value,0.01)))
		var gain := mass * value * sensors.memory.confidence(record,state.age)
		gain -= travel * (stats.basal_energy_cost + stats.movement_energy_cost + float(record.risk))
		gain /= maxf(0.1, travel + mass / maxf(0.01, stats.capture_rate(record.id)))
		if key == target_key:
			gain *= 1.15
		if gain > best_gain:
			best_key = key
			best_gain = gain
	var a := OrganismState.Action
	utilities.clear()
	utilities[a.WANDER] = 0.12 + 0.10 * (1.0-hunger)
	utilities[a.REST] = clampf(injury * 3.0 + (0.25 if hunger < 0.05 else 0.0),0,1)
	utilities[a.EXPLORE] = clampf(0.25 + hunger * 0.45,0,1) if best_key == null else 0.08
	if best_key != null:
		utilities[a.SEEK_FOOD] = clampf(0.25 + hunger + 0.20 * best_gain / (1.0 + best_gain),0,0.90)
	if sensors.local_food and hunger > 0.05:
		utilities.erase(a.SEEK_FOOD)
		utilities[a.FEED] = 0.76 + hunger * 0.22
	if stats.can_photosynthesize() and sensed_light and sensors.brightest != point:
		utilities[a.SEEK_LIGHT] = hunger * (1.0 - sensors.brightness)
	if sensors.danger > 0.05:
		utilities[a.ESCAPE] = clampf(sensors.danger * 2.0, 0, 1)
	if state.can_divide():
		utilities[a.DIVIDE] = 1.0
	var choice := int(state.action)
	var best := -1.0
	for candidate: int in utilities:
		var score := float(utilities[candidate])
		if candidate == state.action:
			score += 0.045
		if score > best:
			best = score
			choice = candidate
	if sensors.danger > 0.38:
		choice = a.ESCAPE
	elif state.action != a.ESCAPE and state.age - chosen_at < 0.6 and utilities.has(state.action):
		choice = state.action
	var changed := choice != state.action
	if changed:
		chosen_at = state.age
	state.action = choice
	reason = str(a.keys()[choice])
	match choice:
		a.SEEK_FOOD:
			target = sensors.memory.food[best_key].position
			target_key = best_key
			target_source = "food memory"
		a.ESCAPE:
			target = sensors.safest
			target_source = "stress"
		a.SEEK_LIGHT:
			target = sensors.brightest
			target_source = "light"
		a.EXPLORE, a.WANDER:
			if changed or point.distance_to(target) < stats.body_radius or state.age - chosen_at > 4.0 or target == Vector2.ZERO:
				target = sensors.explore
				target_source = "exploration"
				chosen_at = state.age
		_:
			target = point
			target_source = "local"
	if target != point:
		desired_direction = point.direction_to(target)


