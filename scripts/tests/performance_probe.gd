extends Node2D

const SAMPLE_FRAMES := 120
const WARMUP_FRAMES := 30
const POPULATIONS := [25, 100, 250, 500]
const SPEEDS := [1.0, 2.0, 4.0, 8.0]


func _ready() -> void:
	run.call_deferred()


func percentile(samples: Array[float], value: float) -> float:
	var sorted := samples.duplicate()
	sorted.sort()
	var index := clampi(ceili(float(sorted.size() - 1) * value), 0, sorted.size() - 1)
	return sorted[index]


func run() -> void:
	var genome := OrganismGenome.new()
	for trait_id in TraitCatalog.DATA:
		genome.set_trait_value(trait_id, 3)
	print("BIO_PROFILE,world_seed=52,frames=%d,frame_ms,mean,median,p95,p99,max,sim_steps" % SAMPLE_FRAMES)
	for population in POPULATIONS:
		for speed_value in SPEEDS:
			var grid := WorldGenerator.generate(52)
			var manager := SimulationManager.new(grid, 52)
			# Benchmark the requested populations without changing the shipped cap.
			manager.population_limit = maxi(manager.population_limit, population)
			manager.seed_population(genome, population, 1, grid.center)
			manager.speed = speed_value
			for warmup in WARMUP_FRAMES:
				manager.advance(1.0 / 60.0)
			var samples: Array[float] = []
			var steps := 0
			for frame in SAMPLE_FRAMES:
				var started := Time.get_ticks_usec()
				manager.advance(1.0 / 60.0)
				samples.append(float(Time.get_ticks_usec() - started) / 1000.0)
				steps += manager._last_advance_steps
			var total := 0.0
			for sample in samples:
				total += sample
			print("BIO_PROFILE,%d,%.0f,%d,%.3f,%.3f,%.3f,%.3f,%.3f,%d" % [
				population, speed_value, SAMPLE_FRAMES, total / samples.size(), percentile(samples, 0.5),
				percentile(samples, 0.95), percentile(samples, 0.99), samples.max(), steps])
	print("ACHIEVED_SPEED_PROFILE,population,requested_x,realized_x,mean_ms,p95_ms,max_ms,steps,backlog,dropped")
	for speed_value in SPEEDS:
		var speed_manager := SimulationManager.new(WorldGenerator.generate(52), 52)
		speed_manager.frame_budget_usec = 10000
		speed_manager.seed_population(genome, 150, 1, speed_manager.grid.center)
		speed_manager.speed = speed_value
		for warmup in WARMUP_FRAMES:
			speed_manager.advance(1.0 / 60.0)
		var speed_samples: Array[float] = []
		var speed_steps := 0
		for frame in SAMPLE_FRAMES:
			var started := Time.get_ticks_usec()
			speed_manager.advance(1.0 / 60.0)
			speed_samples.append(float(Time.get_ticks_usec() - started) / 1000.0)
			speed_steps += speed_manager._last_advance_steps
		var realized_speed := float(speed_steps) / 20.0 / (float(SAMPLE_FRAMES) / 60.0)
		print("ACHIEVED_SPEED_PROFILE,150,%.0f,%.3f,%.3f,%.3f,%.3f,%d,%.3f,%.3f" % [
			speed_value, realized_speed, _avg(speed_samples), percentile(speed_samples, 0.95),
			speed_samples.max(), speed_steps, speed_manager._accumulator,
			speed_manager.dropped_simulation_time])
	print("ENVIRONMENT_PROFILE,dirty_sections,elapsed_ms,remaining_dirty")
	for dirty_count in [25, 100, 500, 1000, 5000]:
		var env_grid := WorldGrid.new()
		var food := FoodSystem.new(env_grid)
		var environment := EnvironmentSystem.new(env_grid)
		for index in dirty_count:
			food.deposit(1.0, 1.0, index * 3)
		var started := Time.get_ticks_usec()
		var _changed := environment.advance(1.0)
		var elapsed := float(Time.get_ticks_usec() - started) / 1000.0
		print("ENVIRONMENT_PROFILE,%d,%.3f,%d" % [dirty_count, elapsed, env_grid.disturbed.size()])
	var render_grid := WorldGenerator.generate(52)
	var render_food := FoodSystem.new(render_grid)
	var camera := SimulationCamera.new()
	add_child(camera)
	camera.setup(render_grid.extent)
	camera.position = render_grid.center
	camera.make_current()
	var renderer := FoodRenderer.new()
	add_child(renderer)
	renderer.grid = render_grid
	renderer.food_system = render_food
	await get_tree().process_frame
	print("FOOD_RENDER_PROFILE,zoom,view_build_mean_ms,view_build_p95_ms,dirty_cell_mean_ms,dirty_cell_p95_ms,cache_hit_mean_ms,visible_particles")
	for zoom in [0.7, 1.0, 1.5, 4.0]:
		camera.zoom = Vector2.ONE * zoom
		var rebuild_samples: Array[float] = []
		for sample_index in 12:
			renderer._visible_limits = Rect2i(-1, -1, 0, 0)
			var started := Time.get_ticks_usec()
			renderer.refresh()
			rebuild_samples.append(float(Time.get_ticks_usec() - started) / 1000.0)
		var hit_samples: Array[float] = []
		for sample_index in 60:
			var started := Time.get_ticks_usec()
			renderer.refresh()
			hit_samples.append(float(Time.get_ticks_usec() - started) / 1000.0)
		var dirty_samples: Array[float] = []
		var dirty_index := render_grid.index_at(render_grid.center)
		for sample_index in 60:
			render_grid.food_disturbed[dirty_index] = true
			var started := Time.get_ticks_usec()
			renderer.refresh()
			dirty_samples.append(float(Time.get_ticks_usec() - started) / 1000.0)
		var rebuild_total := 0.0
		var hit_total := 0.0
		var dirty_total := 0.0
		for sample in rebuild_samples:
			rebuild_total += sample
		for sample in hit_samples:
			hit_total += sample
		for sample in dirty_samples:
			dirty_total += sample
		var instances := renderer._visible_particle_count
		print("FOOD_RENDER_PROFILE,%.1f,%.3f,%.3f,%.3f,%.3f,%.3f,%d" % [
			zoom, rebuild_total / rebuild_samples.size(), percentile(rebuild_samples, 0.95),
			dirty_total / dirty_samples.size(), percentile(dirty_samples, 0.95),
			hit_total / hit_samples.size(), instances])
	camera.zoom = Vector2.ONE * 1.5
	camera.position = render_grid.center
	camera.force_update_scroll()
	await get_tree().process_frame
	renderer._visible_limits = Rect2i(-1, -1, 0, 0)
	renderer.refresh()
	var pan_samples: Array[float] = []
	for sample_index in 12:
		camera.position += Vector2.RIGHT * render_grid.cell_size
		camera.force_update_scroll()
		await get_tree().process_frame
		var started := Time.get_ticks_usec()
		renderer.refresh()
		pan_samples.append(float(Time.get_ticks_usec() - started) / 1000.0)
	print("FOOD_PAN_PROFILE,one_cell_camera_shift,mean_ms=%.3f,p95_ms=%.3f,max_ms=%.3f" % [
		_avg(pan_samples), percentile(pan_samples, 0.95), pan_samples.max()])
	var offscreen_manager := SimulationManager.new(WorldGenerator.generate(52), 52)
	offscreen_manager.offscreen_biology_enabled = true
	offscreen_manager.population_limit = 500
	offscreen_manager.seed_population(genome, 500, 1, offscreen_manager.grid.center)
	offscreen_manager.speed = 8.0
	offscreen_manager.set_visible_bounds(Rect2(offscreen_manager.grid.center + Vector2.ONE * 1000.0, Vector2.ONE * 100.0))
	for warmup in WARMUP_FRAMES:
		offscreen_manager.advance(1.0 / 60.0)
	var offscreen_samples: Array[float] = []
	var offscreen_steps := 0
	for frame in SAMPLE_FRAMES:
		var started := Time.get_ticks_usec()
		offscreen_manager.advance(1.0 / 60.0)
		offscreen_samples.append(float(Time.get_ticks_usec() - started) / 1000.0)
		offscreen_steps += offscreen_manager._last_advance_steps
	print("OFFSCREEN_PROFILE,population=500,speed=8,mean=%.3f,p95=%.3f,p99=%.3f,max=%.3f,sim_steps=%d" % [
		_avg(offscreen_samples), percentile(offscreen_samples, 0.95), percentile(offscreen_samples, 0.99),
		offscreen_samples.max(), offscreen_steps])
	offscreen_manager.speed = 8.0
	var hitch_started := Time.get_ticks_usec()
	offscreen_manager.advance(0.25)
	print("HITCH_PROFILE,requested_delta=0.25,speed=8,elapsed_ms=%.3f,steps=%d,backlog=%.3f" % [
		float(Time.get_ticks_usec() - hitch_started) / 1000.0,
		offscreen_manager._last_advance_steps, offscreen_manager._accumulator])
	print("ENGINE_PROFILE,process_ms=%.3f,physics_ms=%.3f,nodes=%d,objects=%d" % [
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_COUNT)])
	get_tree().quit()


func _avg(samples: Array[float]) -> float:
	var total := 0.0
	for sample in samples:
		total += sample
	return total / maxf(float(samples.size()), 1.0)


