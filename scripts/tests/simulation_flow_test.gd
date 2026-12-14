extends Node

const MainMenu := preload("res://scripts/ui/main_menu.gd")
const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
const Creator := preload("res://scripts/ui/organism_creator.gd")
const Simulation := preload("res://scripts/simulation/simulation.gd")


func _ready() -> void:
	var probe := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--settings-probe="):
			probe = argument.trim_prefix("--settings-probe=")
	if probe.is_empty():
		run.call_deferred()
	else:
		_settings_restart_probe.call_deferred(probe)


func _settings_restart_probe(mode: String) -> void:
	var path := OS.get_temp_dir().path_join("evolution-v24-restart-probe.cfg")
	if mode == "write":
		var changed := GameSettings.DEFAULTS.duplicate()
		changed.language = "en"
		changed.fps_limit = 120
		changed.hud_scale = 115
		GameSettings.quality_options(1, changed)
		GameSettings.commit(changed)
		assert(GameSettings.save_settings(path) == OK)
	else:
		GameSettings.load_settings(path)
		GameSettings.apply_settings()
		assert(TranslationServer.get_locale() == "en")
		assert(Engine.max_fps == 120 and GameSettings.options.hud_scale == 115)
		assert(GameSettings.options.preset == 1 and not GameSettings.options.msaa)
		assert(DirAccess.remove_absolute(path) == OK)
	print("V24 SETTINGS RESTART %s PASSED" % mode)
	get_tree().quit()


func run() -> void:
	var tree := get_tree()
	var original_settings := GameSettings.options.duplicate()
	GameSettings.commit(GameSettings.DEFAULTS)
	assert(TranslationServer.get_locale() == "ru")
	assert(tr("action.SEEK_FOOD") == "Поиск пищи")
	# Оставляем тестовый узел в корне на время штатных переходов между сценами.
	tree.current_scene = null
	tree.change_scene_to_file(Simulation.MENU_PATH)
	await tree.scene_changed
	var menu := tree.current_scene as MainMenu
	if _captures_enabled():
		await _capture("01_menu_ru")
	menu.settings_button.pressed.emit()
	var settings := menu.get_child(-1) as SettingsMenu
	assert(settings.resolution_option.item_count == GameSettings.available_resolutions().size())
	settings._change("language", "en")
	GameSettings.commit(settings.draft)
	assert(tr("action.SEEK_FOOD") == "Seeking food")
	if _captures_enabled():
		for index in 3:
			for page_index in settings.pages.size():
				settings.pages[page_index].visible = page_index == index
			await _capture(["05_general", "06_graphics", "07_interface"][index])
	settings.back_button.pressed.emit()
	if _captures_enabled():
		await _capture("02_menu_en")
	menu.free_mode_button.pressed.emit()
	assert(menu.toast_notification.notifications.size() == 1)
	menu.simulation_button.pressed.emit()
	await tree.scene_changed
	var creator := tree.current_scene as Creator
	assert(creator.start_button.disabled and creator.trait_rows.size() == 10)
	creator.apply_demo_genome_preset()
	assert(creator.genome.get_total_points() == 30)
	assert(creator.genome.get_traits() == {"thermotolerance": 2, "mobility": 5, "size": 2,
		"membrane_strength": 2, "plasticity": 2, "metabolism": 2, "division_rate": 3,
		"feeding_efficiency": 6, "chemical_resistance": 2, "sensitivity": 4})
	assert(creator.genome.get_structure_level("pseudopodia") == 3)
	assert(GameSession.demo_seed_selected)
	creator.reset_button.pressed.emit()
	assert(not GameSession.demo_seed_selected and creator.genome.get_structure_level("pseudopodia") == 1)
	var first_row: TraitRow = creator.trait_rows["size"]
	first_row.increase_button.pressed.emit()
	creator.reset_button.pressed.emit()
	assert(creator.genome.get_total_points() == 10)
	for id in creator.trait_rows:
		var row: TraitRow = creator.trait_rows[id]
		row.increase_button.pressed.emit()
		row.increase_button.pressed.emit()
	assert(not creator.start_button.disabled and creator.genome.get_total_points() == 30)
	creator.apply_demo_genome_preset()
	assert(creator.genome.get_total_points() == 30 and GameSession.demo_seed_selected)
	var expected_demo_genome := creator.genome.get_traits()
	if _captures_enabled():
		await _capture("04_creator_en")
		var russian := GameSettings.DEFAULTS.duplicate()
		GameSettings.commit(russian)
		await _capture("03_creator_ru")
		get_window().size = Vector2i(1280, 720)
		get_window().content_scale_size = Vector2i(1280, 720)
		await _capture("03_creator_ru_720")
		assert(creator.start_button.get_global_rect().end.y <= creator.get_viewport_rect().size.y)
		get_window().size = Vector2i(2560, 1440)
		get_window().content_scale_size = Vector2i(2560, 1440)
		await _capture("03_creator_ru_1440")
		get_window().size = Vector2i(1920, 1080)
		get_window().content_scale_size = Vector2i(1920, 1080)
		russian.language = "en"
		GameSettings.commit(russian)
	creator.start_button.pressed.emit()
	creator.get_node("WorldConfiguration")._confirm()
	await tree.scene_changed
	var sim := tree.current_scene as Simulation
	sim.set_process(false)
	sim._toggle_navigator()
	await tree.process_frame
	await tree.process_frame
	var nav_rect := sim.navigator.get_global_rect()
	assert(sim.navigator.visible and nav_rect.position.x >= 0.0 and nav_rect.position.y >= 0.0)
	assert(nav_rect.end.x <= sim.get_viewport_rect().size.x and nav_rect.end.y <= sim.get_viewport_rect().size.y)
	sim._toggle_navigator()
	assert(not sim.navigator.visible)
	sim.set_process(true)
	assert(sim != null and sim.manager.organisms.size() == 47)
	assert(GameSession.world_seed == GameSession.DEMO_SEED)
	assert(sim.manager.organisms[1].genome.get_traits() == expected_demo_genome)
	assert(sim.manager.organisms[1].genome.get_structure_level("pseudopodia") == 3)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed=") and argument.trim_prefix("--seed=").is_valid_int():
			assert(GameSession.world_seed == int(argument.trim_prefix("--seed=")))
	sim.time_controls.pause_button.button_pressed = not sim.time_controls.pause_button.button_pressed
	var stamp := sim.manager.simulation_time
	sim.manager.advance(1.0)
	assert(sim.manager.paused and stamp == sim.manager.simulation_time)
	sim.time_controls.pause_button.button_pressed = not sim.time_controls.pause_button.button_pressed
	for requested in [2, 4, 8, 1, 2]:
		sim.time_controls._get_speed_button(requested).pressed.emit()
		assert(sim.manager.speed == float(requested))
	sim.manager.advance(0.5)
	assert(is_equal_approx(sim.manager.simulation_time - stamp + sim.manager._accumulator, 1.0))
	assert(sim.manager._accumulator > 0.0)
	if _captures_enabled():
		sim.manager.paused = true
		await tree.process_frame
		sim.manager.paused = false
	var cell := sim.manager.organisms[1]
	assert(sim.manager.nearest(cell.position, 1.0) == cell)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = sim.get_canvas_transform() * cell.position
	tree.root.push_input(click, true)
	assert(sim.cells.selected_id == 1 and "Energy" in sim.hud.first_label.text and "Gen 0" in sim.hud.subject.text)
	assert(sim.inspector.visible and sim.inspector.organism_id == 1)
	assert("Mobility" in sim.inspector.gene_rows["mobility"][0].text)
	assert(sim.inspector.organism_preview.organism == cell)
	var pause_action := InputEventAction.new()
	pause_action.action = "ui_cancel"
	pause_action.pressed = true
	tree.root.push_input(pause_action, true)
	assert(sim.manager.paused and is_instance_valid(sim.pause_menu))
	if _captures_enabled():
		GameSettings.commit(GameSettings.DEFAULTS)
		await _capture("08_pause")
	sim._open_settings()
	var game_settings := sim.settings_menu as SettingsMenu
	game_settings._change("language", "ru")
	game_settings._change("preset", 0)
	GameSettings.commit(game_settings.draft)
	assert(sim.inspector.organism_id == 1 and sim.manager.organisms[1] == cell)
	assert(not sim.light_surface.visible and not sim.vignette_surface.visible)
	assert("Подвижность" in sim.inspector.gene_rows["mobility"][0].text)
	game_settings._change("food_detail", 1)
	assert(game_settings.draft.preset == 3)
	var settings_path := OS.get_temp_dir().path_join("evolution-settings-%d.cfg" % OS.get_process_id())
	assert(GameSettings.save_settings(settings_path) == OK)
	GameSettings.commit(GameSettings.DEFAULTS)
	GameSettings.load_settings(settings_path)
	assert(GameSettings.options.language == "ru" and GameSettings.options.preset == 0)
	DirAccess.remove_absolute(settings_path)
	var english := GameSettings.DEFAULTS.duplicate()
	english.language = "en"
	GameSettings.commit(english)
	game_settings.close_menu()
	await game_settings.tree_exited
	assert(sim.manager.paused and sim.manager.speed == 2.0)
	sim._toggle_pause_menu()
	assert(not sim.manager.paused)
	assert(not sim.hud.get_node("Inspector").visible)
	assert(not sim.hud.has_node("BottomControls"))
	sim.inspector.navigate_requested.emit(1)
	assert(sim.inspector.organism_id != cell.state.organism_id)
	sim.inspector.navigate_requested.emit(-1)
	assert(sim.inspector.organism_id == cell.state.organism_id)
	if _captures_enabled():
		await _capture("04_status")
	sim.inspector.get_node("MarginContainer/Content/TabButtons/BehaviorButton").pressed.emit()
	assert(sim.inspector.behavior_tab.visible and "wu/sim s" in sim.inspector.behavior_rows["Current speed"].stat_value)
	if _captures_enabled():
		await _capture("05_behavior")
	sim.inspector.get_node("MarginContainer/Content/TabButtons/GenomeButton").pressed.emit()
	assert(sim.inspector.genome_tab.visible and sim.inspector.structure_rows.size() == StructureCatalog.IDS.size())
	if _captures_enabled():
		await _capture("06_genome")
	sim.inspector.history_button.pressed.emit()
	assert(sim.inspector.history_tab.visible and "Parent ID" in sim.inspector.history_sections["Lineage"].text)
	if _captures_enabled():
		await _capture("07_history")
	cell.movement_history.assign([cell.position, cell.position + Vector2(6.0, 0.0)])
	sim.trajectory.show_organism(cell)
	assert(sim.trajectory.points.size() == 2 and sim.trajectory.organism_id == cell.state.organism_id)
	if _captures_enabled():
		sim.manager._collect_statistics()
		await tree.create_timer(0.65).timeout
	sim._toggle_statistics()
	sim.manager._collect_statistics()
	sim.statistics_panel.update_statistics(sim.manager)
	assert(sim.statistics_panel.visible and "Player means" in sim.statistics_panel.summary_label.text)
	assert(sim.statistics_panel.population_chart.history.size() > 0)
	if _captures_enabled():
		await _capture("08_statistics")
	sim._close_inspector()
	assert(sim.cells.selected_id == 0 and not sim.trajectory.visible)
	click.position = sim.get_canvas_transform() * cell.position
	tree.root.push_input(click, true)
	assert(sim.cells.selected_id == 1 and sim.inspector.visible)
	var water_point := sim.manager.grid.center + Vector2(420, 180)
	for offset in [Vector2(420, 180), Vector2(-420, 180), Vector2(0, 360), Vector2(420, -180)]:
		var candidate: Vector2 = sim.manager.grid.center + offset
		if sim.manager.nearest(candidate, 20.0 / sim.camera.zoom.x + 8.0) == null:
			water_point = candidate
			break
	assert(sim.manager.nearest(water_point, 20.0 / sim.camera.zoom.x + 8.0) == null)
	click.position = sim.get_canvas_transform() * water_point
	tree.root.push_input(click, true)
	assert("Water" in sim.hud.subject.text and sim.hud.living.text == str(sim.manager.organisms.size()))
	assert(sim.hud.meters.visible and "Food" in sim.hud.first_label.text)
	sim.camera.position = sim.manager.grid.extent * 0.15
	var age := cell.state.age
	sim.manager.advance(1.0)
	assert(cell.state.age > age)
	if DisplayServer.get_name() != "headless":
		sim.manager.speed = 1.0
		sim.manager.paused = false
		var normal_started := Time.get_ticks_usec()
		for frame in 60:
			await tree.process_frame
		var normal_ms := (Time.get_ticks_usec() - normal_started) / 60000.0
		print("ACTIVE SIMULATION SAMPLE | %d organisms | 60 frames | %.2f ms/frame | %.1f FPS" % [sim.manager.organisms.size(), normal_ms, 1000.0 / normal_ms])
		sim.manager.paused = true
	sim.camera.position = sim.manager.grid.center
	var visual_index := sim.manager.grid.index_at(sim.manager.grid.center)
	sim.manager.grid.set_food_capacity(FoodCatalog.MICROALGAE, visual_index, 24.0)
	sim.manager.grid.set_food_amount(FoodCatalog.MICROALGAE, visual_index, 24.0)
	assert(sim.manager.food.create_object(FoodCatalog.RICH_ORGANIC_MATTER,
		sim.manager.grid.center, 14.0, 7.0) != null)
	var almost_eaten := sim.manager.food.create_object(FoodCatalog.RICH_ORGANIC_MATTER,
		sim.manager.grid.center + Vector2(30, 0), 14.0, 7.0)
	assert(almost_eaten != null)
	almost_eaten.current_mass = 0.012
	sim.manager.paused = true
	sim.camera.zoom = Vector2.ONE * 1.5
	sim.camera.force_update_scroll()
	await tree.process_frame
	await tree.process_frame
	sim.particles.refresh()
	assert(sim.particles._multimesh_by_type[FoodCatalog.MICROALGAE].instance_count > 0)
	assert(not sim.particles._visible_objects.is_empty())
	var food_energy_before_zoom := sim.manager.food.total_potential_energy()
	sim.camera.zoom = Vector2.ONE * 0.7
	sim.particles.refresh()
	assert(sim.particles._particle_multimesh.instance_count == 0)
	assert(sim.manager.food.total_potential_energy() == food_energy_before_zoom)
	sim.camera.zoom = Vector2.ONE * 1.5
	sim.camera.force_update_scroll()
	sim.particles.refresh()
	sim.manager.paused = true
	if DisplayServer.get_name() != "headless":
		var remaining_slots := maxi(0, sim.manager.population_limit - sim.manager.organisms.size() - 1)
		if remaining_slots > 0:
			sim.manager.seed_population(cell.genome, remaining_slots, 1, sim.manager.grid.center)
			print("RENDER POPULATION | %d organisms | technical cap %d" % [
				sim.manager.organisms.size(), sim.manager.population_limit])
			sim.manager.speed = 1.0
			sim.manager.paused = false
			var max_active_started := Time.get_ticks_usec()
			for active_frame in 60:
				await tree.process_frame
			var max_active_ms := (Time.get_ticks_usec() - max_active_started) / 60000.0
			print("ACTIVE SIMULATION SAMPLE | %d organisms | 60 frames | %.2f ms/frame | %.1f FPS" % [sim.manager.organisms.size(), max_active_ms, 1000.0 / max_active_ms])
			sim.manager.paused = true
			var started := Time.get_ticks_usec()
			for frame in 60:
				await tree.process_frame
			var frame_ms := (Time.get_ticks_usec() - started) / 60000.0
			print("RENDER SAMPLE | 60 frames | %.2f ms/frame | %.1f FPS" % [frame_ms, 1000.0 / frame_ms])
			await RenderingServer.frame_post_draw
			if OS.has_environment("EVOLUTION_TEST_CAPTURE"):
				var screenshot := get_viewport().get_texture().get_image()
				assert(screenshot.save_png(OS.get_environment("EVOLUTION_TEST_CAPTURE")) == OK)
			if OS.has_environment("EVOLUTION_TEST_CAPTURE_CLOSE"):
				sim.camera.position = sim.manager.grid.center
				sim.camera.zoom = Vector2.ONE * sim.camera.maximum_zoom
				sim.camera.force_update_scroll()
				await tree.process_frame
				await tree.process_frame
				sim.particles.refresh()
				await RenderingServer.frame_post_draw
				var close_screenshot := get_viewport().get_texture().get_image()
				assert(close_screenshot.save_png(OS.get_environment("EVOLUTION_TEST_CAPTURE_CLOSE")) == OK)
	sim.manager.paused = false
	# Гарантируем одно настоящее деление и проверяем переходы в симуляционном времени.
	sim.set_process(false)
	sim.manager.speed = 1.0
	sim.manager._accumulator = 0.0
	sim.cells._render_timer = 0.0
	cell.state.energy = cell.stats.max_energy
	cell.state.division_progress = 1.0
	var before := sim.manager.births
	sim.manager.step(0.05)
	var pair := sim.cells.divisions[cell.state.organism_id]
	assert(sim.manager.births == before + 1 and sim.cells.divisions[pair.child_id] == pair)
	var daughter: Organism = sim.manager.organisms[pair.child_id]
	assert(cell.position.distance_to(daughter.position) >= cell.stats.body_radius + daughter.stats.body_radius - 0.01)
	assert(sim.manager.organisms.size() == sim.manager.population_limit if DisplayServer.get_name() != "headless" else sim.manager.organisms.size() == 48)
	sim.time_controls.pause_button.button_pressed = not sim.time_controls.pause_button.button_pressed
	sim.manager.advance(10.0)
	sim.cells._render_timer = 0.0
	sim.cells.refresh()
	assert(pair.started_at == sim.manager.simulation_time and sim.cells.divisions.size() == 2)
	sim.time_controls.pause_button.button_pressed = not sim.time_controls.pause_button.button_pressed
	sim.manager.speed = 2.0
	sim.camera.position = (cell.position + sim.manager.organisms[pair.child_id].position) * 0.5
	sim.camera.target_zoom = sim.camera.maximum_zoom
	sim.camera.zoom = Vector2.ONE * sim.camera.maximum_zoom
	sim.camera.force_update_scroll()
	if _captures_enabled():
		await _capture("09_closeup")
	var capture_dir := OS.get_environment("EVOLUTION_DIVISION_CAPTURE_DIR")
	# At the 150-cell budget, requested 2× may be throttled; wait in simulation time.
	for frame in 80:
		sim.cells.refresh()
		if frame == 15:
			assert(sim.cells.divisions.has(pair.parent_id))
			if _captures_enabled():
				sim.cells.queue_redraw()
				await _capture("14_division")
		if DisplayServer.get_name() != "headless" and not capture_dir.is_empty():
			await tree.process_frame
			await RenderingServer.frame_post_draw
			var full_frame := get_viewport().get_texture().get_image()
			var center := Vector2i(full_frame.get_size() * 0.5)
			var crop := full_frame.get_region(Rect2i(center - Vector2i(142, 110), Vector2i(284, 220)))
			assert(crop.save_png(capture_dir.path_join("division_%02d.png" % frame)) == OK)
		sim.manager.advance(0.05)
	assert(sim.cells.divisions.is_empty() and sim.manager.births == before + 1)
	var doomed_id := int(sim.manager.organisms.keys()[1])
	var doomed: Organism = sim.manager.organisms[doomed_id]
	sim.cells.selected_id = doomed_id
	sim.inspector.visible = true
	sim.inspector.show_organism(doomed)
	assert(doomed.state.die(OrganismState.Death.STARVATION))
	sim.manager.step(0.05)
	assert(sim.cells.selected_id == 0 and not sim.inspector.visible and not sim.trajectory.visible)
	sim.manager.paused = true
	await tree.process_frame
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	tree.root.push_input(escape, true)
	assert(is_instance_valid(sim.pause_menu))
	sim.pause_menu.leave_requested.emit()
	assert(is_instance_valid(sim.exit_dialog))
	sim.exit_dialog.confirmed.emit()
	await tree.scene_changed
	assert(tree.current_scene is MainMenu and not GameSession.session_active)
	var returned_menu := tree.current_scene as MainMenu
	returned_menu.simulation_button.pressed.emit()
	await tree.scene_changed
	var restarted_creator := tree.current_scene as Creator
	restarted_creator.apply_demo_genome_preset()
	restarted_creator.start_button.pressed.emit()
	var world_menu := restarted_creator.get_node("WorldConfiguration")
	var toggle := world_menu.get("_cannibalism") as CheckButton
	assert(toggle != null and not toggle.button_pressed and not toggle.disabled)
	toggle.button_pressed = true
	assert(world_menu._configuration().cannibalism_enabled)
	world_menu._select_preset(0)
	assert(not toggle.button_pressed)
	toggle.button_pressed = true
	world_menu._confirm()
	await tree.scene_changed
	var restarted_sim := tree.current_scene as Simulation
	assert(restarted_sim != null and restarted_sim.manager.organisms.size() == 47)
	assert(GameSession.world_seed == GameSession.DEMO_SEED)
	assert(restarted_sim.manager.cannibalism_enabled)
	await _verify_extinction_and_restarts(restarted_sim)
	restarted_sim = tree.current_scene as Simulation
	if DisplayServer.get_name() != "headless":
		await _measure_requested_graphical_matrix(restarted_sim)
	GameSettings.commit(original_settings)
	print("SIMULATION FLOW TESTS PASSED")
	tree.quit()


func _verify_extinction_and_restarts(sim: Simulation) -> void:
	var tree := get_tree()
	sim.set_process(false)
	for id: int in sim.player_ids.keys():
		var organism: Organism = sim.manager.organisms[id]
		organism.state.die(OrganismState.Death.STARVATION)
	sim.manager.step(0.05)
	sim.update_hud()
	assert(sim.player_ids.is_empty() and not sim.manager.organisms.is_empty() and sim.extinction_state == 1)
	assert(sim.extinction_panel.visible)
	sim._dismiss_extinction()
	assert(not sim.extinction_panel.visible)
	for organism: Organism in sim.manager.organisms.values():
		organism.state.die(OrganismState.Death.STARVATION)
	sim.manager.step(0.05)
	sim.update_hud()
	assert(sim.manager.organisms.is_empty() and sim.extinction_state == 2 and sim.extinction_panel.visible)
	var owner_id := sim.get_instance_id()
	sim._restart_simulation()
	await tree.scene_changed
	var replacement := tree.current_scene as Simulation
	assert(replacement.get_instance_id() != owner_id)
	assert(replacement.manager.cannibalism_enabled)
	assert(replacement.manager.organisms.size() == 47 and replacement.player_ids.size() == 25)
	assert(replacement.manager.statistics_history.is_empty() and replacement.cells.selected_id == 0)
	assert(not replacement.extinction_panel.visible and not replacement.manager.paused)
	replacement._open_settings()
	replacement.settings_menu.close_menu()
	await replacement.settings_menu.tree_exited
	assert(not replacement.manager.paused)
	replacement.return_to_menu()
	await tree.scene_changed
	var menu := tree.current_scene as MainMenu
	menu.simulation_button.pressed.emit()
	await tree.scene_changed
	var creator := tree.current_scene as Creator
	creator.apply_demo_genome_preset()
	creator.start_button.pressed.emit()
	creator.get_node("WorldConfiguration")._confirm()
	await tree.scene_changed
	var final := tree.current_scene as Simulation
	assert(final.manager.organisms.size() == 47 and final.manager.simulation_time == 0.0)
	assert(not final.trajectory.visible and not final.manager.paused and not final.extinction_panel.visible)
	assert(final.manager.statistics_history.is_empty() and GameSession.world_seed == GameSession.DEMO_SEED)
	assert(not final.manager.cannibalism_enabled)
	print("CANNIBALISM TOGGLE, RESTART AND NEW WORLD PASSED")
	print("V25 EXTINCTION AND RESTARTS PASSED")


func _captures_enabled() -> bool:
	return DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture-v251")


func _capture(stem: String) -> void:
	await get_tree().create_timer(0.27).timeout
	await RenderingServer.frame_post_draw
	var folder := "res://docs/v251"
	DirAccess.make_dir_recursive_absolute(folder)
	var picture := get_viewport().get_texture().get_image()
	assert(picture.save_png(folder.path_join(stem + ".png")) == OK)


func _measure_requested_graphical_matrix(first: Simulation) -> void:
	var sim := first
	var expanded := OS.get_cmdline_user_args().has("--profile-v30")
	var options := GameSettings.DEFAULTS.duplicate()
	options.vsync = false
	for quality: int in ([1] if expanded else [0, 1, 2]):
		GameSettings.quality_options(quality, options)
		GameSettings.commit(options)
		if quality > 0:
			get_tree().change_scene_to_file("res://scenes/simulation/simulation.tscn")
			await get_tree().scene_changed
			sim = get_tree().current_scene as Simulation
		sim.cells.selected_id = 1
		sim.update_hud()
		sim._toggle_statistics()
		if _captures_enabled():
			await _capture("13_quality_%d" % quality)
		for count: int in ([150, 300, 500, 1000] if expanded else [47, 100, 150]):
			if expanded:
				sim.manager.population_limit = count
			if sim.manager.organisms.size() < count:
				var remaining := count - sim.manager.organisms.size()
				if expanded:
					var hunters := roundi(remaining * 0.10)
					var passive := roundi(remaining * 0.70)
					sim.manager.seed_population(SimulationManager.make_passive_genome(), passive, 2, sim.manager.grid.center + Vector2(220, 0), 180.0)
					sim.manager.seed_population(SimulationManager.make_predator_genome(), hunters, 3, sim.manager.grid.center - Vector2(220, 0), 180.0)
					remaining -= hunters + passive
				sim.manager.seed_population(GameSession.initial_genome, remaining, 1, sim.manager.grid.center)
			for speed: float in ([1.0, 2.0, 4.0, 8.0] if expanded else ([1.0] if count == 47 else [1.0, 4.0])):
				sim.manager.speed = speed
				sim.manager.paused = false
				sim.manager._accumulator = 0.0
				sim.camera.target_zoom = 1.35
				for frame in 30:
					await get_tree().process_frame
				var begin_sim := sim.manager.simulation_time
				var begin_drop := sim.manager.dropped_simulation_time
				var begin_count := sim.manager.organisms.size()
				var frame_times := PackedFloat64Array()
				var draw_calls := 0
				var start := Time.get_ticks_usec()
				var previous := start
				for frame in 120:
					var progress := float(frame) / 119.0
					sim.camera.target_zoom = lerpf(0.7, 4.0, sin(progress * PI))
					sim.camera.position = sim.manager.grid.center + Vector2(sin(progress * TAU) * 120.0, 0)
					await get_tree().process_frame
					var now := Time.get_ticks_usec()
					frame_times.append((now - previous) / 1000.0)
					previous = now
					draw_calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				var elapsed := (previous - start) / 1000000.0
				frame_times.sort()
				print("V25 PERF | %d %d %.0f | %.2f fps %.3f ms %.3f p95 %.1f draw | %.3f actual %.3f queue %.3f lost" % [
					quality, count, speed, 120.0 / elapsed, elapsed * 1000.0 / 120.0, frame_times[113], draw_calls / 120.0,
					(sim.manager.simulation_time - begin_sim) / elapsed, sim.manager._accumulator, sim.manager.dropped_simulation_time - begin_drop])
				if expanded:
					print("V30 PERF DETAIL | %d @ %.0fx | %d → %d live | %.3f p99 %.3f max" % [
						count, speed, begin_count, sim.manager.organisms.size(), frame_times[118], frame_times[119]])
	sim.manager.paused = true
	for locale in ["ru", "en"]:
		options.language = locale
		options.hud_scale = 125
		GameSettings.commit(options)
		for resolution in [Vector2i(1280, 720), Vector2i(1500, 850), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
			get_window().size = resolution
			get_window().content_scale_size = resolution
			await get_tree().process_frame
			await get_tree().process_frame
			var logical := sim.get_viewport_rect().size / 1.25
			for control: Control in [sim.statistics_panel, sim.inspector, sim.world_information]:
				var actual := control.get_global_rect()
				assert(actual.position.x >= 0.0 and actual.position.y >= 0.0)
				assert(actual.end.x <= logical.x + 0.5 and actual.end.y <= logical.y + 0.5,
					"%s %s %s -> %s / %s" % [locale, resolution, control.name, actual, logical])
			assert(not sim.statistics_panel.get_global_rect().intersects(sim.inspector.get_global_rect()))
			assert(not sim.statistics_button.get_global_rect().intersects(sim.hud.deaths_card.get_global_rect()))
			sim._toggle_navigator()
			await get_tree().process_frame
			await get_tree().process_frame
			var navigator_rect := sim.navigator.get_global_rect()
			assert(navigator_rect.position.x >= 0.0 and navigator_rect.position.y >= 0.0)
			assert(navigator_rect.end.x <= logical.x + 0.5 and navigator_rect.end.y <= logical.y + 0.5)
			sim._toggle_navigator()
			print("V24 LAYOUT | %s %s 125%% OK" % [locale, resolution])
		if _captures_enabled() and locale == "ru":
			options.hud_scale = 100
			GameSettings.commit(options)
			await _capture("12_statistics_ru")
			sim._toggle_statistics()
			await _capture("09_hud_ru")
			sim.inspector.get_node("MarginContainer/Content/TabButtons/GenomeButton").pressed.emit()
			await _capture("10_genome_ru")
			sim.inspector.history_button.pressed.emit()
			await _capture("11_history_ru")
