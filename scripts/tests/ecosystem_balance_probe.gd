extends Node

const Rules := preload("res://scripts/core/world_configuration.gd")
const Settlement := preload("res://scripts/core/world_settlement.gd")
const DT := 0.05
const SAMPLE_FRAMES := 120
@export var performance_mode := false
@export var run_seconds := 600
var report: RichTextLabel
var log_file: FileAccess
var failed := 0
var running := true


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		var canvas := CanvasLayer.new()
		add_child(canvas)
		var bg := ColorRect.new()
		bg.color = Color("#102B39")
		canvas.add_child(bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var margin := MarginContainer.new()
		bg.add_child(margin)
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for edge in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + edge, 24)
		var content := VBoxContainer.new()
		margin.add_child(content)
		var title := Label.new()
		title.text = "EVOLUTION / PERFORMANCE PROBE" if performance_mode else "EVOLUTION / ECOSYSTEM BALANCE PROBE"
		title.add_theme_font_size_override("font_size", 26)
		content.add_child(title)
		report = RichTextLabel.new()
		report.size_flags_vertical = Control.SIZE_EXPAND_FILL
		report.add_theme_font_size_override("normal_font_size", 19)
		report.scroll_following = true
		content.add_child(report)
		var close := Button.new()
		close.text = "Stop / Остановить" 
		close.pressed.connect(func():
			if running:
				_line("ABORTED BY USER: incomplete diagnostic")
			get_tree().quit(2 if running else (0 if failed == 0 else 1)))
		content.add_child(close)
	var path := "user://ecosystem_performance_probe.log" if performance_mode else "user://ecosystem_balance_probe.log"
	path = path.get_basename() + "_%d.log" % OS.get_process_id()
	log_file = FileAccess.open(path, FileAccess.WRITE)
	_line("START: " + Time.get_datetime_string_from_system())
	_line("Log: " + ProjectSettings.globalize_path(path))
	await get_tree().process_frame
	if performance_mode:
		await _profile()
	else:
		await _long_runs()
	running = false
	_line("DIAGNOSTIC COMPLETE: invariant failures = %d" % failed)
	_line("Survival and speed metrics are observations, not proof of balanced ecology or rendered FPS.")
	if log_file != null:
		log_file.close()
	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if failed == 0 else 1)


func _line(message: String) -> void:
	print(message)
	if report != null:
		report.add_text(message + "\n")
	if log_file != null and log_file.is_open():
		log_file.store_line(message)
		log_file.flush()


func _founder() -> OrganismGenome:
	var genome := OrganismGenome.new()
	for id: String in TraitCatalog.DATA:
		genome.set_trait_value(id, 3)
	genome.set_trait_value("thermotolerance", 2)
	genome.set_trait_value("mobility", 5)
	genome.set_trait_value("size", 2)
	genome.set_trait_value("membrane_strength", 2)
	genome.set_trait_value("plasticity", 2)
	genome.set_trait_value("metabolism", 2)
	genome.set_trait_value("division_rate", 3)
	genome.set_trait_value("feeding_efficiency", 6)
	genome.set_trait_value("chemical_resistance", 2)
	genome.set_trait_value("sensitivity", 4)
	genome.set_structure_level("pseudopodia", 3)
	return genome


func _counts(manager: SimulationManager) -> Dictionary:
	var counts := {1: 0, 2: 0, 3: 0}
	for cell: Organism in manager.organisms.values():
		counts[cell.state.species_id] = counts.get(cell.state.species_id, 0) + 1
	return counts


func _invariants(manager: SimulationManager, initial: int) -> bool:
	if manager.organisms.size() != initial + manager.births - manager.deaths or manager.organisms.size() > manager.population_limit:
		return false
	var count := 0
	for key: Vector2i in manager.spatial:
		for cell: Organism in manager.spatial[key]:
			count += 1
			if manager.grid.cell_at(cell.position) != key or manager.organisms.get(cell.state.organism_id) != cell:
				return false
	if count != manager.organisms.size():
		return false
	for cell: Organism in manager.organisms.values():
		if not cell.state.alive or cell.state.age > cell.stats.max_age + DT or not cell.position.is_finite() or not is_finite(cell.state.energy) or not is_finite(cell.state.health):
			return false
		if cell.state.energy < 0.0 or cell.state.health <= 0.0 or not cell.position.is_equal_approx(manager.grid.bound_position(cell.position)):
			return false
	return true


func _long_runs() -> void:
	var founder := _founder()
	var seeds: Array[int] = [52, 123, 2026]
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			seeds.assign([int(argument.trim_prefix("--seed="))])
		elif argument.begins_with("--seconds="):
			run_seconds = maxi(1, int(argument.trim_prefix("--seconds=")))
	for seed_value: int in seeds:
		_line("SEED %d: generating standard world" % seed_value)
		await get_tree().process_frame
		var grid := WorldGenerator.generate(seed_value)
		var config := Rules.preset(2, seed_value)
		Rules.apply_food(grid, config)
		var manager := SimulationManager.new(grid, seed_value)
		manager.remains_delay = 2.5
		Rules.seed_manager(manager, founder, config)
		var initial := manager.organisms.size()
		var started := Time.get_ticks_msec()
		_line("Initial: " + str(_counts(manager)))
		var total_ticks := roundi(float(run_seconds) / DT)
		for tick in total_ticks:
			manager.step(DT)
			if (tick + 1) % 1200 == 0 or tick + 1 == total_ticks:
				var counts := _counts(manager)
				_line("t=%.0f s | player=%d passive=%d predator=%d | births=%d deaths=%d F%d mutations=%d attacks=%d cap_hits=%d" % [manager.simulation_time, counts[1], counts[2], counts[3], manager.births, manager.deaths, manager.highest_generation, manager.mutation_count, manager.predation_attacks, manager.population_limit_hits])
				if (tick + 1) % 6000 == 0 or tick + 1 == total_ticks:
					_report_ecology(manager)
				if not _invariants(manager, initial):
					failed += 1
					_line("FAIL: population/spatial/state invariant")
			if (tick + 1) % 20 == 0:
				await get_tree().process_frame
		var final_counts := _counts(manager)
		_line("FINAL seed=%d wall_seconds=%.2f alive=%s death_causes=%s births_by_group=%s deaths_by_group=%s" % [seed_value, float(Time.get_ticks_msec() - started) / 1000.0, str(final_counts), str(manager.death_causes), str(manager.births_by_species), str(manager.deaths_by_species)])
		_line("DETRITUS pending=%.3f released=%.3f overflow=%.3f" % [manager.pending_detritus_mass, manager.detritus_mass_released, manager.detritus_mass_overflow])
		_report_genomes(manager)
		if final_counts[1] == 0 or final_counts[2] == 0 or final_counts[3] == 0:
			_line("BALANCE WARNING: one or more groups extinct; no artificial respawn applied")
		if manager.highest_generation < 3:
			_line("BALANCE WARNING: fewer than three generations")
		if manager.mutation_count == 0:
			_line("BALANCE WARNING: no mutations recorded")
		if manager.predation_attacks == 0:
			_line("BALANCE WARNING: no attacks recorded")
		manager = null
		grid = null
		await get_tree().process_frame


func _report_ecology(manager: SimulationManager) -> void:
	var hunters := 0
	var photosynthetic := 0
	var stalled := 0
	var reserve := 0.0
	var diets := {}
	var observed := 0.0
	var unproductive := 0.0
	var resets := 0
	var acquired_photo := 0
	var intake := 0.0
	var spent := 0.0
	for cell: Organism in manager.organisms.values():
		observed += cell.history.lifetime
		unproductive += cell.unproductive_seconds
		resets += cell.search_resets
		var dominant := "none"
		var peak := 0.0
		var sources := cell.history.food_energy_by_type.duplicate()
		for source in sources:
			if sources[source] > peak:
				peak = sources[source]
				dominant = str(source)
		if cell.history.photosynthesis_energy > peak:
			peak = cell.history.photosynthesis_energy
			dominant = "light"
		if cell.history.predation_energy > peak:
			dominant = "prey"
		diets[dominant] = diets.get(dominant, 0) + 1
		acquired_photo += int(cell.state.species_id != 2 and cell.stats.can_photosynthesize())
		intake += cell.history.food_energy + cell.history.photosynthesis_energy
		spent += cell.spent_energy
		hunters += int(cell.genome.get_structure_level("pseudopodia") >= 3)
		photosynthetic += int(cell.stats.can_photosynthesize())
		stalled += int(cell._steering_stall >= 2.0)
		reserve += cell.state.energy + cell.biomass_energy
	_line("SEARCH living_resets=%d stalled_window_seconds=%.2f observed_seconds=%.2f fraction=%.6f" % [resets, unproductive, observed, unproductive / maxf(observed, 0.001)])
	var stocks := {}
	_line("DIETS %s non_founder_photo=%d living_income=%.2f living_spent=%.2f" % [str(diets), acquired_photo, intake, spent])
	for id: StringName in FoodCatalog.grid_ids():
		stocks[id] = manager.grid.total_food_amount(id)
	stocks[FoodCatalog.RICH_ORGANIC_MATTER] = manager.food.total_object_food_energy() / FoodCatalog.get_energy_density(FoodCatalog.RICH_ORGANIC_MATTER)
	_line("ECOLOGY hunters=%d photosynthetic=%d stalled_now=%d stored_E=%.2f stocks_mass=%s consumed_mass=%s regenerated_algae_E=%.2f detritus_converted=%.2f decayed_mass=%.2f" % [hunters, photosynthetic, stalled, reserve, str(stocks), str(manager.food.consumed_mass), manager.environment.photosynthetic_energy, manager.environment.converted_detritus, manager.environment.decayed_mass])


func _report_genomes(manager: SimulationManager) -> void:
	var cohorts := {}
	for cell: Organism in manager.organisms.values():
		var key := Vector2i(cell.state.species_id, cell.state.generation)
		if not cohorts.has(key):
			cohorts[key] = {"traits": [], "inherited": [], "chloroplasts": 0, "cells": 0}
		var cohort: Dictionary = cohorts[key]
		cohort.cells += 1
		cohort.chloroplasts += int(cell.stats.can_photosynthesize())
		for gene: String in TraitCatalog.DATA:
			var inherited := cell.genome.get_trait(gene)
			cohort.inherited.append(inherited)
			cohort.traits.append(mini(10, inherited + int(cell.phenotype.trait_bonus.get(gene, 0))))
	for key: Vector2i in cohorts:
		var cohort: Dictionary = cohorts[key]
		var effective: Array = cohort.traits
		effective.sort()
		var total := 0
		for value: int in effective:
			total += value
		var center := effective.size() >> 1
		var median := 0.5 * float(effective[center] + effective[(effective.size() - 1) >> 1])
		_line("GENOMES group=%d F%d cells=%d chloroplasts=%d mean=%.2f median=%.1f inherited_max=%.1f%% effective_max=%.1f%%" % [key.x, key.y, cohort.cells, cohort.chloroplasts, float(total) / effective.size(), median, 100.0 * cohort.inherited.count(10) / effective.size(), 100.0 * effective.count(10) / effective.size()])


func _profile() -> void:
	var founder := _founder()
	_line("CPU SIMULATION ONLY | warmup=30 frames, sample=120, virtual 60 Hz input, frame budget=10 ms")
	_line("population,requested_x,realized_x,mean_ms,p95_ms,p99_ms,max_ms,backlog_s,dropped_s")
	for population: int in [150, 300, 500, 1000]:
		for requested: float in [1.0, 2.0, 4.0, 8.0]:
			await get_tree().process_frame
			var grid := WorldGenerator.generate(52)
			var manager := SimulationManager.new(grid, 52)
			manager.population_limit = population
			var player := roundi(population * 0.20)
			var predators := roundi(population * 0.10)
			manager.seed_population(founder, player, 1, grid.center)
			Settlement.populate(manager, 52, population - player - predators, predators, 1, true)
			if manager.organisms.size() != population:
				failed += 1
				_line("FAIL: profile population count")
			manager.frame_budget_usec = 10000
			manager.speed = requested
			for frame in 30:
				manager.advance(1.0 / 60.0)
			var start_time := manager.simulation_time
			var start_dropped := manager.dropped_simulation_time
			var samples: Array[float] = []
			var total := 0.0
			for frame in SAMPLE_FRAMES:
				var started := Time.get_ticks_usec()
				manager.advance(1.0 / 60.0)
				var elapsed := float(Time.get_ticks_usec() - started) / 1000.0
				samples.append(elapsed)
				total += elapsed
				if frame % 10 == 0:
					await get_tree().process_frame
			samples.sort()
			var p95 := samples[ceili(float(SAMPLE_FRAMES - 1) * 0.95)]
			var p99 := samples[ceili(float(SAMPLE_FRAMES - 1) * 0.99)]
			var realized := (manager.simulation_time - start_time) / (float(SAMPLE_FRAMES) / 60.0)
			_line("%d,%.0f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f" % [population, requested, realized, total / SAMPLE_FRAMES, p95, p99, samples.back(), manager._accumulator, manager.dropped_simulation_time - start_dropped])
			manager = null
			grid = null
