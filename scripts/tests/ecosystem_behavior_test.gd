extends Node

const LOG_PATH := "user://ecosystem_behavior_test.log"
var report: RichTextLabel
var log_file: FileAccess
var passed := 0
var failed := 0


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		var canvas := CanvasLayer.new()
		add_child(canvas)
		var background := ColorRect.new()
		background.color = Color("#102B39")
		canvas.add_child(background)
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var margin := MarginContainer.new()
		background.add_child(margin)
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for edge in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + edge, 24)
		var content := VBoxContainer.new()
		margin.add_child(content)
		var title := Label.new()
		title.text = "EVOLUTION / ECOSYSTEM BEHAVIOR TEST"
		title.add_theme_font_size_override("font_size", 26)
		content.add_child(title)
		report = RichTextLabel.new()
		report.size_flags_vertical = Control.SIZE_EXPAND_FILL
		report.add_theme_font_size_override("normal_font_size", 19)
		report.scroll_following = true
		content.add_child(report)
		var close := Button.new()
		close.text = "Close test / Закрыть тест"
		close.pressed.connect(func(): get_tree().quit(0 if failed == 0 else 1))
		content.add_child(close)
	log_file = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	_line("START: " + Time.get_datetime_string_from_system())
	_line("Log: " + ProjectSettings.globalize_path(LOG_PATH))
	await get_tree().process_frame
	_run()
	_release_regressions()
	_stabilization()
	_diet_offspring()
	_cannibalism_fallback()
	_line("RESULT: %d passed / %d failed" % [passed, failed])
	_line("ECOSYSTEM BEHAVIOR TEST PASSED" if failed == 0 else "ECOSYSTEM BEHAVIOR TEST FAILED")
	if log_file != null:
		log_file.close()
	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if failed == 0 else 1)


func _line(message: String) -> void:
	print(message)
	if report != null:
		report.add_text(message + "\n")
	if log_file != null:
		log_file.store_line(message)
		log_file.flush()


func _check(condition: bool, description: String) -> bool:
	if condition:
		passed += 1
		_line("PASS: " + description)
	else:
		failed += 1
		_line("FAIL: " + description)
	return condition


func _run() -> void:
	var a := OrganismState.Action
	var grid := WorldGrid.new()
	grid.temperature.fill(24.0)
	grid.light.fill(0.0)
	var manager := SimulationManager.new(grid, 52)
	var aged := Organism.new(SimulationManager.make_passive_genome(), 999, 2)
	aged.state.age = aged.stats.max_age + 1.0
	var reserve := aged.state.energy
	aged.advance(0.05, grid, manager.food, RandomNumberGenerator.new())
	_check(not aged.state.alive and aged.state.death_cause == OrganismState.Death.OLD_AGE and aged.state.energy == reserve, "Reduced lifespan cannot produce a negative time step or immortal survivor")
	var point := grid.center + Vector2.ONE * grid.cell_size * 0.5
	var index := grid.index_at(point)
	var genome := SimulationManager.make_passive_genome()
	genome.set_structure_level("chloroplasts", 5)
	genome.set_structure_level("photoreceptor", 3)
	var peaceful := Organism.new(genome, 1, 2)
	peaceful.position = point
	peaceful.state.energy = peaceful.stats.max_energy * 0.65
	manager.register(peaceful)
	_line("STAGE 1: passive decision policy")
	grid.light.fill(1.0)
	grid.light[index] = 0.0
	_decide(peaceful, manager)
	_check(peaceful.state.action == a.SEEK_LIGHT and grid.light[grid.index_at(peaceful.behavior.target)] > grid.light[index], "Dark patch -> brighter target")
	grid.light[index] = 1.0
	_decide(peaceful, manager)
	_check(peaceful.state.action == a.PHOTOSYNTHESIS, "Sufficient light -> photosynthesis")
	_check(peaceful.behavior.sensors.memory.food.is_empty() and peaceful.behavior.sensors.memory.visited.is_empty(), "Passive scan does not build food/visit memory")
	grid.light.fill(0.0)
	grid.add_food(FoodCatalog.BACTERIOPLANKTON, index, 30.0)
	_decide(peaceful, manager)
	_check(peaceful.state.action == a.FEED, "Dark patch with food -> feed")
	var previous_energy := peaceful.state.energy
	var previous_food := grid.get_food_amount(FoodCatalog.BACTERIOPLANKTON, index)
	peaceful.feed(0.25, grid, manager.food, index)
	_check(peaceful.state.energy > previous_energy and grid.get_food_amount(FoodCatalog.BACTERIOPLANKTON, index) < previous_food, "Feeding consumes real food and restores energy")
	grid.set_food_amount(FoodCatalog.BACTERIOPLANKTON, index, 0.0)
	_decide(peaceful, manager)
	_check(peaceful.state.action == a.EXPLORE, "No food or light -> explore")
	var hunter := Organism.new(SimulationManager.make_predator_genome(), 2, 3)
	hunter.position = point + Vector2.RIGHT * 18.0
	hunter.state.energy = hunter.stats.max_energy * 0.65
	manager.register(hunter)
	_decide(peaceful, manager)
	_check(peaceful.state.action == a.ESCAPE and peaceful.behavior.target.distance_to(hunter.position) > point.distance_to(hunter.position), "Nearby predator -> escape away from threat")
	var evolved_genome := genome.clone()
	evolved_genome.set_structure_level("pseudopodia", 3)
	var evolved := Organism.new(evolved_genome, 3, 2)
	evolved.position = point + Vector2(400.0, 0.0)
	evolved.state.energy = evolved.stats.max_energy * 0.65
	manager.register(evolved)
	_decide(evolved, manager)
	_check(not evolved.behavior.sensors.memory.visited.is_empty(), "Evolved passive hunter retains full perception and memory")
	_line("STAGE 2: predation and scavenging")
	peaceful.state.health = 1.0
	peaceful.state.energy = peaceful.stats.max_energy * 0.6
	var hunter_index := grid.index_at(hunter.position)
	grid.add_food(FoodCatalog.BACTERIOPLANKTON, hunter_index, 20.0)
	_decide(hunter, manager)
	_check(hunter.behavior.sensors.prey_id == peaceful.state.organism_id and hunter.state.action == a.HUNT, "Profitable prey is not hidden by ordinary food")
	grid.add_food(FoodCatalog.DETRITUS, hunter_index, 20.0)
	_reset_decision(hunter)
	_decide(hunter, manager)
	_check(hunter.state.action == a.FEED, "Available substantial detritus takes priority over hunting")
	var detritus_before := grid.get_food_amount(FoodCatalog.DETRITUS, hunter_index)
	hunter.feed(0.25, grid, manager.food, hunter_index)
	_check(grid.get_food_amount(FoodCatalog.DETRITUS, hunter_index) < detritus_before, "Scavenging consumes real detritus")
	grid.set_food_amount(FoodCatalog.DETRITUS, hunter_index, 0.0)
	_reset_decision(hunter)
	_decide(hunter, manager)
	_check(hunter.state.action == a.HUNT, "Hunting resumes after carrion is exhausted")
	var prey_store := peaceful.biomass_energy + peaceful.state.energy * 0.8
	var hunter_store := hunter.state.energy
	manager._attack(hunter, 1.0)
	_check(not peaceful.state.alive and hunter.history.prey_kills == 1, "A real reachable prey is killed through the existing attack routine")
	var remaining := peaceful.biomass_energy + peaceful.state.energy * 0.8
	_check(remaining <= prey_store and hunter.state.energy - hunter_store <= prey_store - remaining + 0.001, "Predation cannot create energy from nothing")
	_reset_decision(hunter)
	_decide(hunter, manager)
	_check(hunter.behavior.sensors.prey_id == 0 and hunter.state.action != a.HUNT, "Dead prey is not pursued")
	_line("STAGE 3: camera independence")
	var left := _small_fixture(123)
	var right := _small_fixture(123)
	left.set_visible_bounds(Rect2(Vector2.ZERO, Vector2(300, 300)), true)
	right.set_visible_bounds(Rect2(right.grid.center - Vector2(100, 100), Vector2(200, 200)), true)
	for tick in 80:
		left.step(0.05)
		right.step(0.05)
	_check(_signature(left) == _signature(right), "Different camera bounds do not alter biology with offscreen approximation disabled")
	_check(left.organisms.size() == 6 + left.births - left.deaths, "Population accounting remains consistent")


func _reset_decision(cell: Organism) -> void:
	cell.state.action = OrganismState.Action.WANDER
	cell.behavior.chosen_at = -10.0
	cell.behavior.rethink_in = 0.0


func _decide(cell: Organism, manager: SimulationManager) -> void:
	cell.behavior.sensors.spatial = manager.spatial
	cell.behavior.decide(cell.state, cell.position, manager.grid, manager.food, manager.rng)
	cell.behavior.sensors.spatial = {}


func _small_fixture(seed_value: int) -> SimulationManager:
	var grid := WorldGrid.new()
	grid.temperature.fill(24.0)
	grid.light.fill(0.8)
	var manager := SimulationManager.new(grid, seed_value)
	manager.seed_population(OrganismGenome.new(), 2, 1, grid.center, 30.0)
	manager.seed_population(SimulationManager.make_passive_genome(), 3, 2, grid.center + Vector2(90, 0), 30.0)
	manager.seed_population(SimulationManager.make_predator_genome(), 1, 3, grid.center + Vector2(140, 0), 0.0)
	return manager


func _signature(manager: SimulationManager) -> Array:
	var result: Array = []
	var ids := manager.organisms.keys()
	ids.sort()
	for id in ids:
		var cell: Organism = manager.organisms[id]
		result.append([id, cell.position, cell.state.energy, cell.state.health, cell.state.action, cell.state.age, cell.genome.get_traits(), cell.genome.get_structures()])
	return result

func _release_regressions() -> void:
	var cell := Organism.new(OrganismGenome.new(), 1, 1)
	cell.history.food_energy_by_type[FoodCatalog.MICROALGAE] = 100.0
	var bias := cell._diet_bias()
	var neutral := RandomNumberGenerator.new()
	var algae := RandomNumberGenerator.new()
	neutral.seed = 52
	algae.seed = 52
	var neutral_hits := 0
	var algae_hits := 0
	for index in 1000:
		neutral_hits += int(cell._mutation_gene(neutral, StructureCatalog.IDS, true, 1, {}) == "chloroplasts")
		algae_hits += int(cell._mutation_gene(algae, StructureCatalog.IDS, true, 1, bias) == "chloroplasts")
	_line("DIET SAMPLE: algae=%d neutral=%d" % [algae_hits, neutral_hits])
	_check(algae_hits > neutral_hits + 100, "Algae history biases positive chloroplast mutation")
	cell.state.energy = cell.stats.max_energy
	cell.state.division_progress = 1.0
	var reserve := cell.state.energy
	cell.defer_reproduction(10.0)
	_check(not cell.can_divide() and cell.state.division_progress == 0.0, "Cap refusal resets readiness and starts cooldown")
	_check(cell.state.energy == reserve and cell.state.generation == 0 and cell.mutation_history.is_empty(), "Cap refusal leaves energy, lineage and mutations unchanged")
	var grid := WorldGrid.new()
	var manager := SimulationManager.new(grid, 52)
	manager.remains_delay = 2.5
	manager.seed_population(cell.genome, 1, 1, grid.center, 0)
	var doomed: Organism = manager.organisms.values()[0]
	var index := grid.index_at(doomed.position)
	doomed.state.die(OrganismState.Death.STARVATION)
	manager.step(0.05)
	_check(manager.organisms.is_empty() and manager.pending_detritus_mass > 0.0
		and grid.get_food_amount(FoodCatalog.DETRITUS, index) == 0.0, "Death releases slot immediately and leaves exactly one inaccessible pending stock")
	var queued := manager.pending_detritus_mass
	for tick in 50:
		manager.step(0.05)
	manager.step(0.05)
	_check(manager.pending_detritus_mass == 0.0 and is_equal_approx(queued, manager.detritus_mass_released + manager.detritus_mass_overflow),
		"Pending detritus is transferred once and capacity losses are recorded")
	var ceiling := FoodCatalog.get_definition(FoodCatalog.DETRITUS).max_local_capacity
	grid.set_food_capacity(FoodCatalog.DETRITUS, index, ceiling)
	grid.set_food_amount(FoodCatalog.DETRITUS, index, ceiling - 1.0)
	var record := {}
	manager._deposit_remains(doomed.position, 4.0, record)
	_check(is_equal_approx(grid.get_food_amount(FoodCatalog.DETRITUS, index), ceiling)
		and is_equal_approx(record.detritus_released, 1.0) and is_equal_approx(record.detritus_overflow, 3.0),
		"Crowded carcass deposits respect field capacity and record overflow")


func _stabilization() -> void:
	var a := OrganismState.Action
	var grid := WorldGrid.new()
	grid.temperature.fill(24.0)
	grid.light.fill(1.0)
	var manager := SimulationManager.new(grid, 52)
	var cell := Organism.new(SimulationManager.make_passive_genome(), 1, 2)
	cell.position = grid.center
	cell.state.action = a.SEEK_FOOD
	for i in 12:
		cell.previous_position = cell.position
		cell.position += Vector2.RIGHT * (10.0 if i % 2 == 0 else -10.0)
		cell.behavior.target = cell.position + Vector2.UP * float(i)
		cell._check_steering_progress(0.5)
	_check(cell.search_resets == 1 and cell.state.action == a.EXPLORE, "Alternating food goals cannot hide a closed search path")
	for i in 12:
		cell.previous_position = cell.position
		cell.position += Vector2.RIGHT * 10.0
		cell._check_steering_progress(0.5)
	_check(cell.search_resets == 1, "Directed migration does not trigger a reset")
	cell.state.action = a.SEEK_FOOD
	cell.behavior.target = cell.position + Vector2.UP * 100.0
	cell.previous_position = cell.position
	for i in 10:
		cell._check_steering_progress(0.5)
	_check(cell.search_resets == 2, "Stationary food search times out")
	var failed_goal := cell.behavior.target
	_check(cell.behavior._avoids_food(cell.state, failed_goal, grid) and not cell.behavior._avoids_food(cell.state, cell.position, grid), "Unreachable food is skipped without blacklisting other areas")
	cell.state.age += 8.1
	_check(not cell.behavior._avoids_food(cell.state, failed_goal, grid), "Unreachable food can be retried after cooldown")
	cell.state.energy = 0.1 * cell.stats.max_energy
	cell._update_effort(0.1)
	_check(cell.emergency_effort > 0.0, "Critical hunger mobilizes search")
	for i in 100:
		cell._update_effort(0.1)
	_check(cell.emergency_effort == 0.0 and cell.fatigue == 1.0, "Emergency effort is finite")
	cell.state.action = a.REST
	cell._update_effort(5.0)
	_check(cell.fatigue < 1.0, "Rest reduces fatigue")
	cell.behavior.recovery_until = cell.state.age + 1.2
	cell.behavior.sensors.threat_id = 9
	_check(not cell.behavior._recover(cell.state, cell.position, grid, RandomNumberGenerator.new()), "Escape takes priority over recovery")
	cell.behavior.sensors.threat_id = 0
	cell.state.action = a.ESCAPE
	cell.behavior.rethink_in = 1.0
	cell.behavior.target = cell.position + Vector2.RIGHT * 100.0
	var before_move := cell.history.movement_energy_spent
	var old_position := cell.position
	cell.advance(0.05, grid, manager.food, RandomNumberGenerator.new())
	var regular_cost := cell.stats.movement_energy_cost * cell.position.distance_to(old_position) / maxf(cell.stats.max_speed, 0.01)
	_check(cell.history.movement_energy_spent - before_move > regular_cost, "Emergency maneuver spends more energy than routine movement")
	var mixed := cell.genome.clone()
	mixed.set_structure_level("pseudopodia", 4)
	var generalist := Organism.new(mixed, 128, 1)
	_check(generalist.stats.get_photosynthesis_income(1.0) < cell.stats.get_photosynthesis_income(1.0), "Light capture competes with feeding structures")
	generalist.history.photosynthesis_energy = 500.0
	_check(generalist._diet_bias().chloroplasts == 0.0 and generalist._diet_bias().photoreceptor > 0.0, "Sunlight alone does not count as an algae diet")
	var clone := cell.genome.clone()
	clone.set_structure_level("chloroplasts", 0)
	var plain := Organism.new(clone, 42, 2)
	_check(cell.stats.digestion_rate < plain.stats.digestion_rate and cell.stats.get_photosynthesis_income(0.0) == 0.0, "Photosynthesis trades digestion capacity for light income")
	var inspector := preload("res://scripts/ui/organism_inspector.gd")
	plain.history.food_energy = 40.0
	plain.history.food_energy_by_type[FoodCatalog.DETRITUS] = 30.0
	_check(inspector._key_traits(plain, false)[0].label == "Detritivore", "Observed diet determines specialization regardless of origin")
	plain.history.food_energy_by_type[FoodCatalog.MICROALGAE] = 80.0
	_check(plain._diet_bias().chloroplasts > 0.0, "Algae intake biases chloroplast evolution")
	for i in 4:
		var resident := Organism.new(SimulationManager.make_passive_genome(), i + 10, 2)
		resident.position = grid.center
		manager.register(resident)
	var focal: Organism = manager.organisms[10]
	manager.step(0.05)
	var sparse := focal.reproduction_rate_factor
	var share := focal.behavior.light_share
	cell.position = grid.center
	manager.register(cell)
	focal.behavior.rethink_in = 0.0
	manager.step(0.05)
	_check(focal.reproduction_neighbors == 4 and focal.reproduction_rate_factor < sparse, "Fourth live neighbor slows division")
	_check(focal.behavior.light_share < share, "Local photosynthetic competitors share light")
	var dark := Organism.new(SimulationManager.make_passive_genome(), 98, 2)
	dark.position = grid.center
	grid.light.fill(0.0)
	dark.state.energy = dark.stats.max_energy * 0.08
	var headings := {}
	for seed_id in 5:
		manager.rng.seed = seed_id + 1
		dark.behavior.sensors.spatial = {}
		dark.behavior.decide(dark.state, dark.position, grid, manager.food, manager.rng)
		headings[dark.behavior.target] = true
	_check(headings.size() >= 3, "Critical hunger varies passive search headings")
	var doomed := Organism.new(clone, 99, 2)
	doomed.position = grid.center
	doomed.state.energy = 0.0
	doomed.state.health = 0.001
	doomed.state.action = a.REST
	doomed.behavior.rethink_in = 1.0
	manager.remains_delay = 2.5
	manager.register(doomed)
	manager.step(0.05)
	_check(doomed.state.death_cause == OrganismState.Death.STARVATION and is_equal_approx(manager.pending_detritus_mass * FoodCatalog.get_energy_density(FoodCatalog.DETRITUS), doomed.biomass_energy), "Starvation queues exactly the remaining tissue energy")


func _diet_offspring() -> void:
	# Controlled diet in isolation. Keep the real mutation probabilities and
	# division threshold, supply food in one patch, and remove movement.
	var grid := WorldGrid.new()
	var manager := SimulationManager.new(grid, 52)
	var patch := grid.index_at(grid.center)
	var founder := SimulationManager.make_predator_genome()
	var counts: Array[int] = []
	for nutrient: StringName in [FoodCatalog.MICROALGAE, FoodCatalog.BACTERIOPLANKTON]:
		var hits := 0
		var divisions := 0
		var rng := RandomNumberGenerator.new()
		rng.seed = 52
		for i in 512:
			var parent := Organism.new(founder, 1, 3)
			parent.position = grid.center
			parent.state.action = OrganismState.Action.FEED
			grid.add_food(nutrient, patch, 1000.0)
			for second in 120:
				parent.state.advance_age(1.0)
				parent.state.spend_energy(parent.stats.basal_energy_cost)
				parent.feed(1.0, grid, manager.food, patch)
			grid.set_food_amount(nutrient, patch, 0.0)
			# Isolate inheritance from the probabilistic division timer.
			parent.state.division_progress = 1.0
			if not parent.can_divide() or parent.history.food_energy < 25.0:
				continue
			var child := parent.divide(2, grid, rng)
			divisions += 1
			hits += int(parent.stats.can_photosynthesize()) + int(child.stats.can_photosynthesize())
		_line("DIET OFFSPRING: %s divisions=%d chloroplasts=%d" % [nutrient, divisions, hits])
		_check(divisions == 512, "Each isolated feeder funds division from its diet")
		counts.append(hits)
	_check(counts[0] > 0 and counts[0] < 1024, "Algae specialists acquire chloroplasts without forcing a mutation")


func _cannibalism_fallback() -> void:
	var grid := WorldGrid.new()
	grid.temperature.fill(24.0)
	var manager := SimulationManager.new(grid, 52)
	var hunter := Organism.new(SimulationManager.make_predator_genome(), 1, 3)
	var prey := Organism.new(SimulationManager.make_passive_genome(), 2, 3)
	hunter.position = grid.center
	prey.position = grid.center + Vector2(2.0, 0.0)
	hunter.state.energy = hunter.stats.max_energy * 0.27
	prey.state.health = 0.1
	manager.register(hunter)
	manager.register(prey)
	_decide(hunter, manager)
	_check(not manager.cannibalism_enabled and hunter.behavior.sensors.prey_id == 0,
		"Cannibalism is off by default")
	manager.cannibalism_enabled = true
	hunter.hunger_streak = 21.0
	hunter.behavior.sensors.allow_cannibalism = true
	prey.state.parent_id = hunter.state.organism_id
	_reset_decision(hunter)
	_decide(hunter, manager)
	_check(hunter.behavior.sensors.prey_id == 0, "Cannibalism does not target direct offspring")
	prey.state.parent_id = 0
	_reset_decision(hunter)
	_decide(hunter, manager)
	_check(hunter.behavior.sensors.prey_id == 2 and hunter.behavior.sensors.fallback_prey,
		"A hungry hunter can select a profitable non-relative as fallback")
	hunter.state.action = OrganismState.Action.HUNT
	var index := grid.index_at(hunter.position)
	grid.add_food(FoodCatalog.DETRITUS, index, 10.0)
	manager._attack(hunter, 0.05)
	_check(prey.state.alive, "Newly available food cancels a cached cannibal attack")
	grid.set_food_amount(FoodCatalog.DETRITUS, index, 0.0)
	manager._attack(hunter, 0.05)
	_check(not prey.state.alive and hunter.history.prey_kills == 1 and hunter.history.predation_energy > 0.0,
		"Cannibal fallback uses the shared predation transfer")
