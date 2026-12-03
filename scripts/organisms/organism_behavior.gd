class_name OrganismBehavior
extends RefCounted

var desired_direction := Vector2.RIGHT
var rethink_in := 0.0
var sensed_light := false


func decide(state: OrganismState, point: Vector2, grid: WorldGrid, rng: RandomNumberGenerator) -> void:
	var stats := state.stats
	rethink_in = rng.randf_range(0.55, 1.0)
	var i := grid.index_at(point)
	var danger := hazard(stats, grid, i)
	var hungry := state.energy < stats.max_energy * 0.91
	var escape := danger > 0.38
	sensed_light = stats.genome.has_structure("photoreceptor")
	if state.can_divide() and not escape:
		state.action = OrganismState.Action.DIVIDE
		return
	if hungry and not escape and grid.food[i] > 0.5:
		state.action = OrganismState.Action.FEED
		return
	if not hungry and not escape:
		if state.health < stats.max_health or rng.randf() < 0.28:
			state.action = OrganismState.Action.REST
		else:
			state.action = OrganismState.Action.WANDER
			desired_direction = state.direction.rotated(rng.randf_range(-1.1, 1.1))
		return
	state.action = OrganismState.Action.ESCAPE if escape else OrganismState.Action.SEEK_FOOD
	var best := -INF
	var angle := rng.randf() * TAU
	for n in 8:
		var direction := Vector2.RIGHT.rotated(angle + TAU * n / 8.0)
		var sampled := point + direction * stats.detection_radius
		if grid.bound_position(sampled) != sampled:
			continue
		var j := grid.index_at(sampled)
		var score := minf(1.0, grid.food[j] / 36.0) - hazard(stats, grid, j) * (8.0 if escape else 2.0)
		if sensed_light and stats.can_photosynthesize():
			score += grid.light[j] * 0.25
		if score > best:
			best = score
			desired_direction = direction


func hazard(stats: OrganismStats, grid: WorldGrid, index: int) -> float:
	return stats.get_effective_temperature_stress(grid.temperature[index]) + stats.get_effective_chemical_stress(grid.toxicity(index))
