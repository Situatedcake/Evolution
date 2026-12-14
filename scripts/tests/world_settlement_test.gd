extends Node

const Rules := preload("res://scripts/core/world_configuration.gd")
const LOG_PATH := "user://world_settlement_test.log"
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
		title.text = "EVOLUTION / WORLD SETTLEMENT TEST"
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
	GameSession.clear_session()
	_line("RESULT: %d passed / %d failed" % [passed, failed])
	_line("WORLD SETTLEMENT TEST PASSED" if failed == 0 else "WORLD SETTLEMENT TEST FAILED")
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
	var genome := OrganismGenome.new()
	for id: String in TraitCatalog.DATA:
		genome.set_trait_value(id, 3)
	var demo := Rules.preset(0, 123)
	var standard := Rules.preset(2, 123)
	_line("STAGE 1: configuration and backward compatibility")
	_check(demo.distribution == Rules.DISTRIBUTION_DEMO and not demo.safe_start, "Demo selects legacy layout")
	_check(standard.distribution == Rules.DISTRIBUTION_COLONIES and standard.safe_start, "Standard selects safe colonies")
	var invalid := standard.duplicate()
	invalid.distribution = 3
	_check(not Rules.is_valid(invalid), "Reject unknown distribution")
	invalid = standard.duplicate()
	invalid.safe_start = 1
	_check(not Rules.is_valid(invalid), "Reject non-boolean safety")
	invalid = demo.duplicate()
	invalid.safe_start = true
	_check(not Rules.is_valid(invalid), "Reject contradictory demo safety")
	var legacy := demo.duplicate()
	legacy.erase("distribution")
	legacy.erase("safe_start")
	_check(Rules.is_valid(legacy), "v2.7.1 configuration remains valid")
	_line("STAGE 2: original demo (seed 52)")
	var grid := WorldGenerator.generate(52)
	var original := SimulationManager.new(grid, 52)
	original.seed_population(genome, 25, 1, grid.center)
	original.seed_demo_ecosystem(18, 4)
	var configured := SimulationManager.new(grid, 52)
	Rules.seed_manager(configured, genome, demo)
	_check(configured.organisms.size() == 47 and configured.population_limit == 150, "Demo count and limit")
	_check(_packs_valid(configured), "Demo: separated predator pairs")
	_check(_signature(original) == _signature(configured), "Demo matches direct seeding positions and energy")
	var legacy_manager := SimulationManager.new(grid, 52)
	Rules.seed_manager(legacy_manager, genome, legacy)
	_check(_packs_valid(legacy_manager), "Legacy configuration: separated predator pairs")
	_check(_signature(original) == _signature(legacy_manager), "Old dictionaries preserve local positions")
	original = null
	configured = null
	legacy_manager = null
	_line("STAGE 3: standard colonies on seeds 52, 123, 2026")
	for seed_value: int in [52, 123, 2026]:
		if seed_value != 52:
			grid = WorldGenerator.generate(seed_value)
		var config := Rules.preset(2, seed_value)
		var manager := SimulationManager.new(grid, seed_value)
		Rules.seed_manager(manager, genome, config)
		var prefix := "Seed %d: " % seed_value
		_check(_counts(manager) == {1: 25, 2: 80, 3: 8}, prefix + "113 cells in correct groups")
		_check(_safe(manager), prefix + "All predators outside safety radius")
		_check(_bounded(manager), prefix + "All cells within map")
		_check(_packs_valid(manager), prefix + "Predators in small packs outside perception range")
		_check(_sectors(manager, 2) >= 4, prefix + "Passive colonies occupy multiple sectors")
		_check(_sectors(manager, 3) >= 4, prefix + "Predators occupy multiple sectors")
		_check(_spatial_valid(manager), prefix + "Spatial index consistent")
		_check(manager.births == 0 and manager.deaths == 0, prefix + "No artificial births or deaths")
		if seed_value == 123:
			var replay := SimulationManager.new(grid, seed_value)
			Rules.seed_manager(replay, genome, config)
			_check(_signature(manager) == _signature(replay), "Same seed reproduces layout and energy")
	_line("STAGE 4: uniform distribution and edge configurations")
	var uniform := Rules.preset(2, 2026)
	uniform.distribution = Rules.DISTRIBUTION_UNIFORM
	var uniform_manager := SimulationManager.new(grid, 2026)
	Rules.seed_manager(uniform_manager, genome, uniform)
	_check(_counts(uniform_manager) == {1: 25, 2: 80, 3: 8}, "Uniform: exact counts")
	_check(_sectors(uniform_manager, 2) >= 8 and _safe(uniform_manager), "Uniform: dispersed and safe")
	_check(_bounded(uniform_manager) and _packs_valid(uniform_manager), "Uniform: safe packs outside prey range")
	var no_prey := Rules.preset(2, 2026)
	no_prey.passive = 0
	var isolated := SimulationManager.new(grid, 2026)
	Rules.seed_manager(isolated, genome, no_prey)
	_check(_counts(isolated) == {1: 25, 2: 0, 3: 8}, "Zero passive: no artificial prey")
	_check(_safe(isolated) and _bounded(isolated) and _packs_valid(isolated), "Zero passive: predators placed safely")
	var odd := Rules.preset(2, 2026)
	odd.predator = 5
	var odd_manager := SimulationManager.new(grid, 2026)
	Rules.seed_manager(odd_manager, genome, odd)
	_check(_counts(odd_manager)[3] == 5 and _packs_valid(odd_manager), "Five predators form a pair and a trio")
	var no_hunters := Rules.preset(2, 2026)
	no_hunters.predator = 0
	var peaceful := SimulationManager.new(grid, 2026)
	Rules.seed_manager(peaceful, genome, no_hunters)
	_check(_counts(peaceful) == {1: 25, 2: 80, 3: 0}, "Zero predators: no artificial hunters")
	var empty := no_prey.duplicate()
	empty.predator = 0
	var player_only := SimulationManager.new(grid, 2026)
	Rules.seed_manager(player_only, genome, empty)
	_check(_counts(player_only) == {1: 25, 2: 0, 3: 0}, "Player-only configuration")
	var crowded := Rules.preset(1, 2026)
	crowded.player = 5
	crowded.passive = 1
	crowded.predator = 40
	var sparse := SimulationManager.new(grid, 2026)
	Rules.seed_manager(sparse, genome, crowded)
	_check(_counts(sparse) == {1: 5, 2: 1, 3: 40} and _safe(sparse) and _packs_valid(sparse), "One prey and forty predators: exact counts and safety")
	var unsafe_config := uniform.duplicate()
	unsafe_config.safe_start = false
	var unsafe_manager := SimulationManager.new(grid, 2026)
	Rules.seed_manager(unsafe_manager, genome, unsafe_config)
	_check(Rules.is_valid(unsafe_config) and _counts(unsafe_manager) == {1: 25, 2: 80, 3: 8}, "Safety can be disabled")
	var large := Rules.preset(3, 2026)
	var large_manager := SimulationManager.new(grid, 2026)
	Rules.seed_manager(large_manager, genome, large)
	_check(_counts(large_manager) == {1: 50, 2: 250, 3: 20} and large_manager.population_limit == 1000, "Experimental: 320 founders and limit 1000")
	_check(_safe(large_manager) and _bounded(large_manager) and _packs_valid(large_manager), "Experimental: safe positions")
	large_manager.seed_population(genome, 1000, 1, grid.center)
	_check(large_manager.organisms.size() == 1000, "Population cap still enforced")


func _counts(manager: SimulationManager) -> Dictionary:
	var result := {1: 0, 2: 0, 3: 0}
	for cell: Organism in manager.organisms.values():
		var species: int = cell.state.species_id
		result[species] = int(result.get(species, 0)) + 1
	return result


func _safe(manager: SimulationManager) -> bool:
	var radius: float = preload("res://scripts/core/world_settlement.gd").safe_radius(manager.grid)
	for cell: Organism in manager.organisms.values():
		if cell.state.species_id == 3 and cell.position.distance_to(manager.grid.center) < radius - 0.001:
			return false
	return true


func _bounded(manager: SimulationManager) -> bool:
	for cell: Organism in manager.organisms.values():
		if not Rect2(Vector2.ZERO, manager.grid.extent).has_point(cell.position):
			return false
	return true


func _packs_valid(manager: SimulationManager) -> bool:
	var closest := INF
	var count := 0
	for hunter: Organism in manager.organisms.values():
		if hunter.state.species_id != 3:
			continue
		count += 1
		var companions := 0
		for other: Organism in manager.organisms.values():
			if other == hunter:
				continue
			var d := hunter.position.distance_to(other.position)
			if other.state.species_id == 3:
				if d < hunter.stats.body_radius + other.stats.body_radius:
					return false
				if d <= 2.0 * manager.grid.cell_size:
					companions += 1
			else:
				closest = minf(closest, d)
				if d < maxf(6.0 * manager.grid.cell_size, hunter.stats.detection_radius * 2.5):
					return false
		if companions < 1 or companions > 2:
			return false
	_line("PACKS hunters=%d closest non-hunter=%.1f" % [count, closest])
	return true


func _sectors(manager: SimulationManager, species: int) -> int:
	var occupied := {}
	var sector_size := manager.grid.extent / 4.0
	for cell: Organism in manager.organisms.values():
		if cell.state.species_id == species:
			occupied[Vector2i(cell.position / sector_size)] = true
	return occupied.size()


func _spatial_valid(manager: SimulationManager) -> bool:
	var total := 0
	for key in manager.spatial:
		for cell: Organism in manager.spatial[key]:
			if manager.grid.cell_at(cell.position) != key:
				return false
			total += 1
	return total == manager.organisms.size()


func _signature(manager: SimulationManager) -> Array:
	var result := []
	for cell: Organism in manager.organisms.values():
		result.append([cell.state.organism_id, cell.state.species_id, cell.position, cell.state.energy])
	return result
