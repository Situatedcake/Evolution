extends RefCounted

static func collect(manager: SimulationManager, species_filter: int = 0) -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	var bin_size: float = manager.grid.cell_size * 4.0
	var buckets: Dictionary = {}
	for cell: Organism in manager.organisms.values():
		if not cell.state.alive or (species_filter != 0 and species_filter != cell.state.species_id):
			continue
		var sector := Vector2i((cell.position / bin_size).floor())
		var key := Vector3i(sector.x, sector.y, cell.state.species_id)
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(cell)
	var visited: Dictionary = {}
	for key: Vector3i in buckets:
		if visited.has(key):
			continue
		var pending: Array[Vector3i] = [key]
		visited[key] = true
		var ids: Array[int] = []
		var sum := Vector2.ZERO
		while not pending.is_empty():
			var current: Vector3i = pending.pop_back()
			for cell: Organism in buckets[current]:
				ids.append(cell.state.organism_id)
				sum += cell.position
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var neighbor := current + Vector3i(dx, dy, 0)
					if buckets.has(neighbor) and not visited.has(neighbor):
						visited[neighbor] = true
						pending.append(neighbor)
		if ids.size() >= 2:
			ids.sort()
			groups.append({"ids": ids, "id": ids[0], "species": key.z, "center": sum / float(ids.size()), "count": ids.size()})
	groups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.id) < int(b.id))
	return groups
