extends Node

const Rules := preload("res://scripts/core/world_configuration.gd")
const LOG_PATH := "user://world_configuration_test.log"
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
		title.text = "EVOLUTION / WORLD CONFIGURATION TEST"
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
	_line("WORLD CONFIGURATION TEST PASSED" if failed == 0 else "WORLD CONFIGURATION TEST FAILED")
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
	_line("STAGE 1: configuration validation")
	var demo := Rules.preset(0, 123)
	_check(Rules.is_valid(demo) and demo.seed == 52 and Rules.initial_count(demo) == 47, "Demo preset: 47 cells, seed 52")
	var standard := Rules.preset(2, 123)
	_check(Rules.is_valid(standard) and Rules.initial_count(standard) == 113, "Standard preset: 113 cells")
	for preset_index in 4:
		_check(not Rules.preset(preset_index, 52).cannibalism_enabled, "Cannibalism off in preset %d" % preset_index)
	var legacy := standard.duplicate()
	legacy.erase("cannibalism_enabled")
	_check(Rules.is_valid(legacy), "Older configurations without cannibalism remain valid")
	var invalid := standard.duplicate()
	invalid.cannibalism_enabled = "false"
	_check(not Rules.is_valid(invalid), "Reject non-boolean cannibalism setting")
	invalid = standard.duplicate()
	invalid.passive = 300
	_check(not Rules.is_valid(invalid), "Reject population overflow")
	invalid = standard.duplicate()
	invalid.seed = -1
	_check(not Rules.is_valid(invalid), "Reject negative seed")
	invalid = standard.duplicate()
	invalid.limit = 200
	_check(not Rules.is_valid(invalid), "Reject unsupported limit")
	_line("STAGE 2: session and genome")
	var genome := OrganismGenome.new()
	for id: String in TraitCatalog.DATA:
		genome.set_trait_value(id, 3)
	if not _check(genome.is_creator_complete(), "Valid 30-point genome"):
		return
	standard.cannibalism_enabled = true
	if not _check(GameSession.start_new_session("Test", genome, 123, standard), "Start configured session"):
		return
	_check(GameSession.world_configuration.get("limit", -1) == 300, "Session population limit")
	standard.limit = 1000
	_check(GameSession.world_configuration.get("limit", -1) == 300, "Session stores independent configuration")
	_check(not GameSession.start_new_session("Test", genome, 123, invalid), "Invalid session rejected")
	if not _check(GameSession.world_configuration.get("limit", -1) == 300, "Invalid session preserves previous settings"):
		return
	_line("STAGE 3: generating world")
	var grid := WorldGenerator.generate(GameSession.world_seed)
	if not _check(grid != null, "World generated"):
		return
	var bacteria := grid.get_food_field(FoodCatalog.BACTERIOPLANKTON)
	if not _check(bacteria != null and bacteria.amounts.size() == WorldGrid.COUNT, "Bacteria field available"):
		return
	var initial_amounts := bacteria.amounts.duplicate()
	Rules.apply_food(grid, demo)
	_check(bacteria.amounts == initial_amounts, "Normal food preserves initial stocks")
	var low := GameSession.world_configuration.duplicate()
	low.food = 0
	Rules.apply_food(grid, low)
	var correct := true
	for i in WorldGrid.COUNT:
		if not is_equal_approx(bacteria.amounts[i], initial_amounts[i] * 0.65) or bacteria.amounts[i] < 0.0 or bacteria.amounts[i] > bacteria.capacities[i]:
			_line("Food mismatch at index %d: amount=%s expected=%s capacity=%s" % [i, bacteria.amounts[i], initial_amounts[i] * 0.65, bacteria.capacities[i]])
			correct = false
			break
	_check(correct, "Low food = 65%, stocks within capacity")
	_line("STAGE 4: creating population")
	var manager := SimulationManager.new(grid, GameSession.world_seed)
	Rules.seed_manager(manager, GameSession.initial_genome, GameSession.world_configuration)
	_check(manager.cannibalism_enabled, "World setting reaches the simulation manager")
	_check(manager.population_limit == 300, "Manager limit = 300")
	_check(manager.organisms.size() == 113, "Initial population = 113 (actual %d)" % manager.organisms.size())
	var counts := {1: 0, 2: 0, 3: 0}
	for cell: Organism in manager.organisms.values():
		var species: int = cell.state.species_id
		counts[species] = int(counts.get(species, 0)) + 1
	_check(counts == {1: 25, 2: 80, 3: 8}, "Group counts: " + str(counts))
	_line("STAGE 5: population cap")
	manager.seed_population(genome, 300, 1, grid.center)
	_check(manager.organisms.size() == 300, "Population capped at 300 (actual %d)" % manager.organisms.size())
	_line("STAGE 6: session cleanup and legacy mode")
	GameSession.clear_session()
	_check(GameSession.world_configuration.is_empty() and not GameSession.session_active, "Session cleared")
	_check(GameSession.start_new_session("Legacy", genome, 52), "Legacy session starts")
	_check(GameSession.world_configuration.is_empty(), "Legacy configuration remains empty")
