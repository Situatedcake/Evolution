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
var recovery_until := 0.0
var light_share := 1.0
var failed_food_position := Vector2.ZERO
var retry_food_at := 0.0


func _avoids_food(state: OrganismState, point: Vector2, grid: WorldGrid) -> bool:
	return state.age < retry_food_at and grid.index_at(point) == grid.index_at(failed_food_position)


func _recover(state: OrganismState, point: Vector2, grid: WorldGrid, rng: RandomNumberGenerator) -> bool:
	if state.age >= recovery_until:
		return false
	if sensors.threat_id != 0 or sensors.danger > 0.38 or sensors.local_food:
		recovery_until = 0.0
		return false
	state.action = OrganismState.Action.EXPLORE
	var turn := rng.randf_range(1.0, 2.4)
	desired_direction = state.direction.rotated(turn if rng.randf() < 0.5 else -turn)
	target = grid.bound_position(point + desired_direction * state.stats.detection_radius)
	if target.distance_to(point) < state.stats.body_radius:
		target = grid.bound_position(point - desired_direction * state.stats.detection_radius)
	desired_direction = point.direction_to(target)
	target_source = "recovery search"
	reason = "EXPLORE"
	rethink_in = 1.2
	return true


func decide(state: OrganismState, point: Vector2, grid: WorldGrid, food: FoodSystem, rng: RandomNumberGenerator) -> void:
	# Recovery is evaluated after perception so escape and feeding take priority.
	# A peaceful founder uses a cheap reactive policy. Evolved hunters retain
	# the full utility/memory policy, irrespective of their original lineage.
	var hunts := state.stats.genome.get_structure_level("pseudopodia") >= 3
	if not hunts and state.stats.can_photosynthesize():
		_decide_passive(state, point, grid, food, rng)
		return
	var scan_interval := lerpf(1.0, 0.45, state.stats.trait_factor("sensitivity"))
	if hunts or state.action == OrganismState.Action.HUNT or state.age - last_scan >= scan_interval or rethink_in <= -0.5 or sensors.danger > 0.38 or state.stats.get_effective_temperature_stress(grid.temperature[grid.index_at(point)]) > 0.38:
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
	if _recover(state, point, grid, rng):
		return
	var nearby_detritus := 0.0
	if hunts:
		# Match the existing scavenging reach in Organism.feed, including
		# when plankton is present. No resource is created by a decision.
		var detritus_field := grid.get_food_field(FoodCatalog.DETRITUS)
		var center := grid.cell_at(point)
		var first_x := maxi(0, center.x - 2)
		var end_x := mini(WorldGrid.SIDE, center.x + 3)
		for y in range(maxi(0, center.y - 2), mini(WorldGrid.SIDE, center.y + 3)):
			var row := y * WorldGrid.SIDE
			for neighbor_index in range(row + first_x, row + end_x):
				nearby_detritus += detritus_field.amounts[neighbor_index]
		if nearby_detritus > 0.001:
			sensors.local_food = true
	var stats := state.stats
	rethink_in = rng.randf_range(0.55, 1.0)
	sensed_light = stats.structure_factor("photoreceptor") > 0.0
	var hunger := 1.0 - state.energy / stats.max_energy
	var injury := 1.0 - state.health / stats.max_health
	var best_gain := 0.0
	var best_key: Variant = null
	for key in sensors.memory.food:
		var record: Dictionary = sensors.memory.food[key]
		if _avoids_food(state, record.position, grid):
			continue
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
	utilities[a.REST] = clampf(injury * 3.0 * float(hunger < 0.7) + (0.25 if hunger < 0.05 else 0.0),0,1)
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
	if stats.can_photosynthesize() and hunger > 0.05 and stats.get_photosynthesis_income(grid.light[grid.index_at(point)] * light_share) >= stats.basal_energy_cost:
		utilities[a.PHOTOSYNTHESIS] = 0.65 + hunger * 0.2
	if sensors.prey_id != 0 and hunger > 0.15:
		if sensors.fallback_prey:
			if hunger > 0.72 and not sensors.local_food and best_key == null:
				utilities[a.HUNT] = 0.77
		elif not sensors.local_food and (sensors.vulnerable_prey or hunger > 0.60 or (best_key == null and hunger > 0.45)):
			utilities[a.HUNT] = 0.82 + hunger * 0.15
		elif hunts and sensors.vulnerable_prey and hunger >= 0.25:
			var detritus := FoodCatalog.get_definition(FoodCatalog.DETRITUS)
			var scavenging_energy := nearby_detritus * detritus.energy_density * detritus.digestibility * stats.feeding_efficiency
			# Prefer sufficient carrion; traces of plankton alone must not
			# suppress a profitable hunt. The sensor still enforces affordability.
			if scavenging_energy < stats.basal_energy_cost * 2.0:
				utilities[a.HUNT] = 0.94 + hunger * 0.04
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
	if sensors.threat_id != 0 or sensors.danger > 0.38:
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
			if sensors.threat_id != 0:
				target = grid.bound_position(point + (point - sensors.threat_position).normalized() * stats.detection_radius)
				target_source = "predator"
			else:
				target = sensors.safest
				target_source = "stress"
		a.HUNT:
			target = sensors.prey_position
			target_source = "prey"
		a.SEEK_LIGHT:
			target = sensors.brightest
			target_source = "light"
		a.EXPLORE, a.WANDER:
			if changed or point.distance_to(target) < stats.body_radius or state.age - chosen_at > 4.0 or target == Vector2.ZERO:
				target = sensors.explore
				if hunger >= 0.85 and sensors.threat_id == 0:
					target = grid.bound_position(point + point.direction_to(target).rotated(rng.randf_range(-0.9, 0.9)) * stats.detection_radius)
				target_source = "exploration"
				chosen_at = state.age
		_:
			target = point
			target_source = "local"
	if target != point:
		desired_direction = point.direction_to(target)


# Low-cost reactive behavior for non-hunting passive lineages. This does not
# change their physiology, resources, mutation rules or biological timestep.
func _decide_passive(state: OrganismState, point: Vector2, grid: WorldGrid,
		food: FoodSystem, rng: RandomNumberGenerator) -> void:
	var stats := state.stats
	var a := OrganismState.Action
	sensors.scan_passive(state, point, grid, food)
	last_scan = state.age
	rethink_in = rng.randf_range(0.65, 1.1)
	sensed_light = stats.structure_factor("photoreceptor") > 0.0
	var hunger := 1.0 - state.energy / stats.max_energy
	var injury := 1.0 - state.health / stats.max_health
	if _recover(state, point, grid, rng):
		return
	var current_photo := stats.get_photosynthesis_income(grid.light[grid.index_at(point)] * light_share)
	var better_photo := stats.get_photosynthesis_income(grid.light[grid.index_at(sensors.brightest)])
	var sustainable := stats.can_photosynthesize() and current_photo >= stats.basal_energy_cost * 1.05
	var better_light := sensed_light and stats.can_photosynthesize() and stats.max_speed > 0.01 and better_photo > current_photo + maxf(0.02, stats.basal_energy_cost * 0.12)
	var choice: int = a.EXPLORE
	var next_target := sensors.explore
	var source := "exploration"
	# Escape takes priority over reproduction or energy collection.
	if sensors.threat_id != 0 or sensors.danger > 0.38:
		choice = a.ESCAPE
		if sensors.threat_id != 0:
			var away := (point - sensors.threat_position).normalized()
			if away.is_zero_approx():
				away = -state.direction
			next_target = grid.bound_position(point + away * stats.detection_radius)
			source = "predator"
		else:
			next_target = sensors.safest
			source = "stress"
	elif state.can_divide():
		choice = a.DIVIDE
		next_target = point
		source = "local"
	elif injury > 0.35 and hunger < 0.30:
		choice = a.REST
		next_target = point
		source = "local"
	elif sustainable and (hunger < 0.30 or not sensors.local_food):
		choice = a.PHOTOSYNTHESIS
		next_target = point
		source = "local"
	elif better_light and (not sensors.local_food or (hunger < 0.40 and better_photo >= stats.basal_energy_cost * 1.05)):
		choice = a.SEEK_LIGHT
		next_target = sensors.brightest
		source = "light"
	elif sensors.local_food and hunger > 0.05:
		choice = a.FEED
		next_target = point
		source = "local"
	elif hunger > 0.05 and sensors.passive_food_score > 0.0 and stats.max_speed > 0.01 and not _avoids_food(state, sensors.passive_food_target, grid):
		choice = a.SEEK_FOOD
		next_target = sensors.passive_food_target
		source = "local food scan"
	elif hunger < 0.05:
		choice = a.REST
		next_target = point
		source = "local"
	elif current_photo > 0.0 and stats.max_speed <= 0.01:
		choice = a.PHOTOSYNTHESIS
		next_target = point
		source = "local"
	if choice == a.EXPLORE and hunger > 0.85:
		next_target = grid.bound_position(point + state.direction.rotated(rng.randf_range(-1.3, 1.3)) * stats.detection_radius)
	if choice != state.action:
		chosen_at = state.age
	state.action = choice
	utilities.clear()
	# The passive policy is priority-based, not a utility ranking. Expose
	# only its selected action; do not fabricate utility scores for others.
	utilities[choice] = 1.0
	reason = str(a.keys()[choice])
	target = next_target
	target_source = source
	target_key = null
	if target != point:
		desired_direction = point.direction_to(target)
