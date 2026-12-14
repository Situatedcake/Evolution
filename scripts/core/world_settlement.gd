extends RefCounted

# All distances are expressed in world units. The safe radius scales with
# section size. Pack clearance is measured from the nearest real founder.
const SAFE_SECTIONS := 37.5
const COLONY_TARGET := 10
const SITE_TRIALS := 24
const PACK_TRIALS := 48


static func safe_radius(grid: WorldGrid) -> float:
	return grid.cell_size * SAFE_SECTIONS


static func populate(manager: SimulationManager, world_seed: int, passive_count: int,
		predator_count: int, distribution: int, safe_start: bool) -> void:
	var grid := manager.grid
	# Dedicated RNG: layout sampling must not consume the biological RNG.
	var layout_rng := RandomNumberGenerator.new()
	layout_rng.seed = world_seed + 739391
	var passive_genome := SimulationManager.make_passive_genome()
	# Preserve the original passive colony sites for an existing seed.
	var predator_genome := SimulationManager.make_predator_genome()
	var predator_stats := OrganismStats.new(predator_genome, OrganismPhenotype.new(predator_genome))
	var passive_stats := OrganismStats.new(passive_genome, OrganismPhenotype.new(passive_genome))
	var exclusion := safe_radius(grid) if safe_start else 0.0
	var colony_mode := distribution == 1
	var spread := grid.cell_size * 3.0 if colony_mode else 0.0
	var group_count := ceili(float(passive_count) / COLONY_TARGET) if colony_mode else passive_count
	var sites := _sites(grid, layout_rng, group_count, passive_stats, spread,
		exclusion, predator_stats.detection_radius + 8.0)
	for i in group_count:
		var count := floori(float(passive_count) / group_count)
		if i < passive_count % group_count:
			count += 1
		manager.seed_population(passive_genome, count, 2, sites[i], spread)
	seed_packs(manager, predator_count, layout_rng, exclusion, false)


static func seed_packs(manager: SimulationManager, count: int, rng: RandomNumberGenerator,
		exclusion: float, local: bool) -> void:
	if count <= 0:
		return
	var grid := manager.grid
	var genome := SimulationManager.make_predator_genome()
	var stats := OrganismStats.new(genome, OrganismPhenotype.new(genome))
	var gap := maxf(grid.cell_size * 6.0, stats.detection_radius * 2.5)
	var radius := maxf(grid.cell_size * 0.6, stats.body_radius * 1.4)
	var margin := radius + stats.body_radius + 4.0
	var prey := PackedVector2Array()
	for cell: Organism in manager.organisms.values():
		if cell.state.species_id != 3:
			prey.append(cell.position)
	# Pairs, with one trio for odd totals. One requested hunter stays alone.
	var packs := maxi(1, count >> 1)
	var centers := PackedVector2Array()
	var anchors := PackedVector2Array()
	if not local:
		anchors = _sites(grid, rng, packs, stats, radius, exclusion, 0.0)
	for i in packs:
		var members := 1 if count == 1 else (3 if i == 0 and count % 2 == 1 else 2)
		var center := Vector2.ZERO
		var best := -INF
		for trial in PACK_TRIALS:
			if local and trial == (PACK_TRIALS >> 1) and best > -INF:
				break
			var candidate: Vector2
			if local and trial < (PACK_TRIALS >> 1):
				var angle := PI + TAU * i / packs + rng.randf_range(-0.3, 0.3)
				candidate = grid.center + Vector2.from_angle(angle) * gap * rng.randf_range(1.9, 2.8)
			elif not local and trial == 0:
				candidate = anchors[i]
			else:
				candidate = Vector2(rng.randf(), rng.randf()) * grid.extent
			if not _legal(grid, candidate, margin, exclusion + radius):
				continue
			if _nearest(candidate, prey) < gap + radius or _nearest(candidate, centers) < radius * 6.0:
				continue
			var score := _quality(grid, candidate, stats)
			if score > best:
				best = score
				center = candidate
			if not local and trial == 0:
				break
		if best == -INF:
			# Deterministic fallback for unusually dense custom layouts.
			var clearance := -INF
			for y in 24:
				for x in 24:
					var candidate := (Vector2(x, y) + Vector2.ONE * 0.5) * grid.extent / 24.0
					if not _legal(grid, candidate, margin, exclusion + radius):
						continue
					var distance := minf(_nearest(candidate, prey), _nearest(candidate, centers))
					if distance > clearance:
						clearance = distance
						center = candidate
		centers.append(center)
		var phase := rng.randf() * TAU
		for j in members:
			var offset := Vector2.from_angle(phase + TAU * j / members) * radius
			manager.seed_population(genome, 1, 3, center + offset, 0.0)


# Stratified, seeded placement: one site per shuffled sector where possible.
# Rank a bounded number of candidates by local light, food and environmental fit.
static func _sites(grid: WorldGrid, rng: RandomNumberGenerator, count: int,
		stats: OrganismStats, spread: float, exclusion: float, extra_clearance: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	if count <= 0:
		return result
	var side := maxi(2, ceili(sqrt(float(count))))
	var sector_size := grid.extent / float(side)
	var sectors: Array[int] = []
	for i in side * side:
		sectors.append(i)
	# Do not use Array.shuffle(): it uses global randomness.
	for i in range(sectors.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var old := sectors[i]
		sectors[i] = sectors[j]
		sectors[j] = old
	var margin := spread + maxf(stats.body_radius + 8.0, grid.cell_size)
	var min_distance := exclusion + spread + extra_clearance if exclusion > 0.0 else 0.0
	for n in count:
		var sector := sectors[n]
		var origin := Vector2(sector % side, floori(float(sector) / side)) * sector_size
		var best := Vector2(margin, margin)
		var best_score := -INF
		# Try the assigned sector first; global fallback only if it has no legal point.
		for attempt in SITE_TRIALS * 2:
			if attempt == SITE_TRIALS and best_score > -INF:
				break
			var unit := Vector2(rng.randf(), rng.randf())
			var point := origin + unit * sector_size if attempt < SITE_TRIALS else unit * grid.extent
			if not _legal(grid, point, margin, min_distance):
				continue
			var score := _quality(grid, point, stats)
			# Penalize duplicate/nearby sites without rejecting a valid configuration.
			var nearest := _nearest(point, result)
			score -= maxf(0.0, 1.0 - nearest / maxf(grid.cell_size * 2.0, spread * 2.0)) * 2.0
			if score > best_score:
				best_score = score
				best = point
		# Finite deterministic fallback, outside the scaled central safety circle.
		if best_score == -INF:
			var corners := [Vector2(margin, margin), Vector2(grid.extent.x - margin, margin),
				grid.extent - Vector2.ONE * margin, Vector2(margin, grid.extent.y - margin)]
			best = corners[n % corners.size()]
		result.append(best)
	return result


static func _legal(grid: WorldGrid, point: Vector2, margin: float, exclusion: float) -> bool:
	return (point.x >= margin and point.y >= margin
		and point.x <= grid.extent.x - margin and point.y <= grid.extent.y - margin
		and point.distance_squared_to(grid.center) >= exclusion * exclusion)


static func _nearest(point: Vector2, others: PackedVector2Array) -> float:
	var best := INF
	for other in others:
		best = minf(best, point.distance_squared_to(other))
	return sqrt(best)


static func _quality(grid: WorldGrid, point: Vector2, stats: OrganismStats) -> float:
	var index := grid.index_at(point)
	var food := grid.get_food_amount(FoodCatalog.BACTERIOPLANKTON, index)
	food += grid.get_food_amount(FoodCatalog.MICROALGAE, index) * 3.0
	var food_fit := food / (food + 15.0)
	var light_weight := 1.5 if stats.photosynthesis_rate > 0.0 else 0.15
	var thermal := maxf(0.0, absf(grid.temperature[index] - stats.optimal_temperature) - stats.temperature_tolerance) / 20.0
	var chemical := maxf(0.0, grid.toxicity(index) - stats.chemical_resistance)
	return food_fit + grid.light[index] * light_weight - thermal * 2.0 - chemical * 2.0
