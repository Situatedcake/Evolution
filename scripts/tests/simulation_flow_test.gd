extends Node

const MainMenu := preload("res://scripts/ui/main_menu.gd")
const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
const Creator := preload("res://scripts/ui/organism_creator.gd")
const Simulation := preload("res://scripts/simulation/simulation.gd")


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var tree := get_tree()
	# Оставляем тестовый узел в корне на время штатных переходов между сценами.
	tree.current_scene = null
	tree.change_scene_to_file(Simulation.MENU_PATH)
	await tree.scene_changed
	var menu := tree.current_scene as MainMenu
	menu.settings_button.pressed.emit()
	var settings := menu.get_child(-1) as SettingsMenu
	assert(settings.resolution_option.item_count == GameSettings.RESOLUTIONS.size())
	settings.back_button.pressed.emit()
	menu.free_mode_button.pressed.emit()
	assert(menu.toast_notification.notifications.size() == 1)
	menu.simulation_button.pressed.emit()
	await tree.scene_changed
	var creator := tree.current_scene as Creator
	assert(creator.start_button.disabled and creator.trait_rows.size() == 10)
	var first_row: TraitRow = creator.trait_rows["size"]
	first_row.increase_button.pressed.emit()
	creator.reset_button.pressed.emit()
	assert(creator.genome.get_total_points() == 10)
	for id in creator.trait_rows:
		var row: TraitRow = creator.trait_rows[id]
		row.increase_button.pressed.emit()
		row.increase_button.pressed.emit()
	assert(not creator.start_button.disabled and creator.genome.get_total_points() == 30)
	creator.start_button.pressed.emit()
	await tree.scene_changed
	var sim := tree.current_scene as Simulation
	assert(sim != null and sim.manager.organisms.size() == 25)
	sim.hud.pause_button.pressed.emit()
	var stamp := sim.manager.simulation_time
	sim.manager.advance(1.0)
	assert(sim.manager.paused and stamp == sim.manager.simulation_time)
	sim.hud.pause_button.pressed.emit()
	sim.hud.speed_button.pressed.emit()
	sim.manager.advance(0.5)
	assert(is_equal_approx(sim.manager.simulation_time - stamp, 1.0))
	var cell := sim.manager.organisms[1]
	assert(sim.manager.nearest(cell.position, 1.0) == cell)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = sim.get_canvas_transform() * cell.position
	tree.root.push_input(click, true)
	assert(sim.cells.selected_id == 1 and "Energy" in sim.hud.first_label.text and "Gen 0" in sim.hud.subject.text)
	click.position = sim.get_canvas_transform() * (sim.manager.grid.center + Vector2(260, 120))
	tree.root.push_input(click, true)
	assert("Water" in sim.hud.subject.text and sim.hud.living.text == "25")
	assert(sim.hud.meters.visible and "Food" in sim.hud.first_label.text)
	sim.camera.position = sim.manager.grid.extent * 0.15
	var age := cell.state.age
	sim.manager.advance(1.0)
	assert(cell.state.age > age)
	sim.camera.position = sim.manager.grid.center
	await tree.process_frame
	await tree.process_frame
	if DisplayServer.get_name() != "headless" and OS.has_environment("EVOLUTION_TEST_CAPTURE"):
		var started := Time.get_ticks_usec()
		for frame in 60:
			await tree.process_frame
		print("RENDER SAMPLE | 60 frames | %.2f ms/frame" % ((Time.get_ticks_usec() - started) / 60000.0))
		await RenderingServer.frame_post_draw
		var screenshot := get_viewport().get_texture().get_image()
		assert(screenshot.save_png(OS.get_environment("EVOLUTION_TEST_CAPTURE")) == OK)
	# Гарантируем одно настоящее деление и проверяем переходы в симуляционном времени.
	sim.set_process(false)
	sim.cells._render_timer = 0.0
	sim.cells._render_timer = 0.0
	cell.state.energy = cell.stats.max_energy
	cell.state.division_progress = 1.0
	var before := sim.manager.births
	sim.manager.step(0.05)
	var pair := sim.cells.divisions[cell.state.organism_id]
	assert(sim.manager.births == before + 1 and sim.cells.divisions[pair.child_id] == pair)
	sim.hud.pause_button.pressed.emit()
	sim.manager.advance(10.0)
	sim.cells._render_timer = 0.0
	sim.cells._render_timer = 0.0
	sim.cells.refresh()
	assert(pair.started_at == sim.manager.simulation_time and sim.cells.divisions.size() == 2)
	sim.hud.pause_button.pressed.emit()
	sim.camera.position = (cell.position + sim.manager.organisms[pair.child_id].position) * 0.5
	sim.camera.target_zoom = sim.camera.maximum_zoom
	sim.camera.zoom = Vector2.ONE * sim.camera.maximum_zoom
	sim.camera.force_update_scroll()
	var capture_dir := OS.get_environment("EVOLUTION_DIVISION_CAPTURE_DIR")
	for frame in 36:
		sim.cells.refresh()
		if frame == 15:
			assert(sim.cells.divisions.has(pair.parent_id))
		if DisplayServer.get_name() != "headless" and not capture_dir.is_empty():
			await tree.process_frame
			await RenderingServer.frame_post_draw
			var full_frame := get_viewport().get_texture().get_image()
			var center := Vector2i(full_frame.get_size() * 0.5)
			var crop := full_frame.get_region(Rect2i(center - Vector2i(142, 110), Vector2i(284, 220)))
			assert(crop.save_png(capture_dir.path_join("division_%02d.png" % frame)) == OK)
		sim.manager.advance(0.05)
	assert(sim.cells.divisions.is_empty() and sim.manager.births == before + 1)
	sim.hud.menu_button.pressed.emit()
	await tree.scene_changed
	assert(tree.current_scene is MainMenu and not GameSession.session_active)
	print("SIMULATION FLOW TESTS PASSED")
	tree.quit()
