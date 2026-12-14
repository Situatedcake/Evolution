extends Node

const LOG_PATH := "user://world_environment_navigator_test.log"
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
		title.text = "EVOLUTION / WORLD ENVIRONMENT & NAVIGATOR TEST"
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
	_line("RESULT: %d passed / %d failed" % [passed, failed])
	_line("WORLD ENVIRONMENT & NAVIGATOR TEST PASSED" if failed == 0 else "WORLD ENVIRONMENT & NAVIGATOR TEST FAILED")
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


const Rules := preload("res://scripts/core/world_configuration.gd")
const Clusters := preload("res://scripts/ui/navigator_clusters.gd")

func _run() -> void:
	_line("STAGE 1: initial detritus")
	var demo := WorldGrid.new()
	Rules.apply_food(demo, Rules.preset(0, 52))
	_check(is_zero_approx(demo.total_food_amount(FoodCatalog.DETRITUS)), "Legacy demo has no additional detritus")
	var world := WorldGrid.new()
	var replay := WorldGrid.new()
	var different := WorldGrid.new()
	Rules.apply_food(world, Rules.preset(2, 52))
	Rules.apply_food(replay, Rules.preset(2, 52))
	Rules.apply_food(different, Rules.preset(2, 123))
	var field := world.get_food_field(FoodCatalog.DETRITUS)
	_check(world.total_food_amount(FoodCatalog.DETRITUS) > 0.0, "Configured world contains real detritus")
	_check(field.amounts == replay.get_food_field(FoodCatalog.DETRITUS).amounts, "Same seed reproduces deposits")
	_check(field.amounts != different.get_food_field(FoodCatalog.DETRITUS).amounts, "Different seed changes deposits")
	var bounded := true
	var count := 0
	var adjacent := 0
	for i in WorldGrid.COUNT:
		if field.amounts[i] > 0.0:
			count += 1
			bounded = bounded and field.amounts[i] <= field.capacities[i]
			if i % WorldGrid.SIDE + 1 < WorldGrid.SIDE and field.amounts[i + 1] > 0.0:
				adjacent += 1
			if i + WorldGrid.SIDE < WorldGrid.COUNT and field.amounts[i + WorldGrid.SIDE] > 0.0:
				adjacent += 1
	_check(bounded and count > 192 and count < WorldGrid.COUNT / 10 and adjacent > count / 2,
		"Seeded detritus forms sparse adjacent patches within capacity")
	_check(FoodRenderer.detritus_visual_size(30.0) > FoodRenderer.detritus_visual_size(1.0), "Visual size follows real detritus mass")
	_line("STAGE 2: actual death and consumption")
	var grid := WorldGrid.new()
	grid.temperature.fill(24.0)
	grid.light.fill(0.5)
	var manager := SimulationManager.new(grid, 52)
	var dead := Organism.new(SimulationManager.make_passive_genome(), 1, 2)
	dead.position = grid.center + Vector2(30, 25)
	dead.biomass_energy = 20.0
	dead.state.energy = 10.0
	manager.register(dead)
	var index := grid.index_at(dead.position)
	var expected := (dead.biomass_energy + dead.state.energy * 0.8) / FoodCatalog.get_energy_density(FoodCatalog.DETRITUS)
	var events: Array[Vector2] = []
	var amounts: Array[float] = []
	manager.detritus_deposited.connect(func(point: Vector2, mass: float):
		events.append(point)
		amounts.append(mass))
	dead.state.die(OrganismState.Death.OLD_AGE)
	manager.step(0.05)
	var actual := grid.get_food_amount(FoodCatalog.DETRITUS, index)
	_check(manager.organisms.is_empty() and manager.deaths == 1, "Death queue processes the cell once")
	_check(is_equal_approx(actual, expected), "Death deposits actual residual energy as detritus")
	_check(events.size() == 1 and events[0].is_equal_approx(dead.position) and is_equal_approx(amounts[0], expected), "Visual hint reports real death position and mass")
	manager.step(0.05)
	_check(is_equal_approx(grid.get_food_amount(FoodCatalog.DETRITUS, index), actual) and events.size() == 1, "No duplicate death deposit")
	var consumed := manager.food.consume(index, actual, FoodCatalog.DETRITUS)
	_check(is_equal_approx(consumed, actual) and is_zero_approx(grid.get_food_amount(FoodCatalog.DETRITUS, index)), "Consumption removes the same grid stock")
	_line("STAGE 3: navigation data and camera")
	var nav_manager := SimulationManager.new(WorldGrid.new(), 123)
	var center := nav_manager.grid.center
	for id in range(1, 6):
		var species := 1 if id <= 2 else 2 if id <= 4 else 3
		var cell := Organism.new(SimulationManager.make_passive_genome(), id, species)
		cell.position = center + Vector2(1000 * (species - 1) + 10 * id, 20)
		nav_manager.register(cell)
	var groups: Array[Dictionary] = Clusters.collect(nav_manager)
	_check(groups.size() == 2, "Two live clusters; singleton is not a colony")
	var filtered: Array[Dictionary] = Clusters.collect(nav_manager, 2)
	_check(filtered.size() == 1 and filtered[0].count == 2, "Group filter returns the passive colony")
	var camera := SimulationCamera.new()
	add_child(camera)
	camera.setup(nav_manager.grid.extent)
	var target: Organism = nav_manager.organisms[3]
	var original := target.position
	camera.jump_to(original)
	_check(camera.position.is_equal_approx(original), "Camera jumps to target")
	camera.follow_organism(target)
	_check(camera.follow_cell == target, "Camera follows live organism")
	camera.jump_to(center)
	_check(camera.follow_cell == null and camera.position.is_equal_approx(center), "Home clears follow")
	_check(target.position.is_equal_approx(original) and nav_manager.simulation_time == 0.0, "Navigation does not move organisms or advance biology")
	camera.queue_free()
