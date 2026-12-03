class_name SimulationManager
extends RefCounted

signal environment_changed(indices: Array[int])
signal organism_removed(id: int)
signal organism_added(id: int)
signal cell_divided(parent_id: int, child_id: int)

var grid: WorldGrid
var food: FoodSystem
var environment: EnvironmentSystem
var rng := RandomNumberGenerator.new()
var organisms: Dictionary[int, Organism] = {}
var lineage: Dictionary[int, int] = {}
var death_causes: Dictionary[OrganismState.Death, int] = {}
var spatial: Dictionary[Vector2i, Array] = {}
var births := 0
var deaths := 0
var simulation_time := 0.0
var paused := false
var speed := 1.0
var steps_per_second := 20
var _accumulator := 0.0
var _environment_time := 0.0
var _next_id := 1
var _birth_queue: Array[Organism] = []
var _death_queue: Array[Organism] = []


func _init(source: WorldGrid, world_seed: int) -> void:
	grid = source
	food = FoodSystem.new(grid)
	environment = EnvironmentSystem.new(grid)
	rng.seed = world_seed


func advance(real_delta: float) -> void:
	if paused or real_delta <= 0.0 or not is_finite(real_delta):
		return
	_accumulator += real_delta * speed
	var dt := 1.0 / clampi(steps_per_second, 1, 120)
	while _accumulator + 1e-10 >= dt:
		_accumulator = maxf(0.0, _accumulator - dt)
		step(dt)


func seed_population(genome: OrganismGenome, count: int, species: int, origin: Vector2) -> void:
	for n in count:
		var offset := Vector2.RIGHT.rotated(rng.randf() * TAU) * sqrt(rng.randf()) * grid.cell_size * 3.8
		var cell := Organism.new(genome, _next_id, species)
		_next_id += 1
		cell.state.energy = cell.stats.max_energy * rng.randf_range(0.52, 0.74)
		cell.state.direction = Vector2.RIGHT.rotated(rng.randf() * TAU)
		cell.position = grid.bound_position(origin + offset)
		register(cell)


func register(cell: Organism) -> void:
	organisms[cell.state.organism_id] = cell
	lineage[cell.state.organism_id] = cell.state.parent_id
	var bucket := grid.cell_at(cell.position)
	if not spatial.has(bucket):
		spatial[bucket] = []
	spatial[bucket].append(cell)
	organism_added.emit(cell.state.organism_id)


func move_index(cell: Organism, previous: Vector2i) -> void:
	var current := grid.cell_at(cell.position)
	if current == previous:
		return
	remove_from_bucket(cell, previous)
	if not spatial.has(current):
		spatial[current] = []
	spatial[current].append(cell)


func remove_from_bucket(cell: Organism, key: Vector2i) -> void:
	spatial[key].erase(cell)
	if spatial[key].is_empty():
		spatial.erase(key)


func nearest(point: Vector2, radius: float) -> Organism:
	var first := grid.cell_at(point - Vector2.ONE * radius)
	var last := grid.cell_at(point + Vector2.ONE * radius)
	var limit := radius * radius
	var found: Organism
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for cell: Organism in spatial.get(Vector2i(x, y), []):
				var distance := point.distance_squared_to(cell.position)
				if distance <= limit:
					limit = distance
					found = cell
	return found


func step(dt: float) -> void:
	simulation_time += dt
	for id in organisms:
		var cell := organisms[id]
		var previous := grid.cell_at(cell.position)
		cell.advance(dt, grid, food, rng)
		move_index(cell, previous)
		if not cell.state.alive:
			_death_queue.append(cell)
		elif cell.state.can_divide():
			_birth_queue.append(cell.divide(_next_id, grid, rng))
			_next_id += 1
	for cell in _death_queue:
		var cause := cell.state.death_cause
		death_causes[cause] = death_causes.get(cause, 0) + 1
		deaths += 1
		food.deposit(grid.index_at(cell.position), 0.0, cell.stats.body_radius + cell.state.energy * 0.4)
		remove_from_bucket(cell, grid.cell_at(cell.position))
		organisms.erase(cell.state.organism_id)
		organism_removed.emit(cell.state.organism_id)
	for child in _birth_queue:
		register(child)
		births += 1
		cell_divided.emit(child.state.parent_id, child.state.organism_id)
	_death_queue.clear()
	_birth_queue.clear()
	_environment_time += dt
	if _environment_time + 1e-10 >= 1.0:
		environment_changed.emit(environment.advance(_environment_time))
		_environment_time = 0.0
