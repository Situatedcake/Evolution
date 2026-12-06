extends SceneTree


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var started := Time.get_ticks_usec()
	var grid := WorldGenerator.generate(42)
	var generated := Time.get_ticks_usec()
	var same := WorldGenerator.generate(42)
	var other := WorldGenerator.generate(43)
	assert(grid.food.size() == 65536 and grid.extent == Vector2.ONE * 12288.0)
	for id: String in ["temperature", "light", "capacity", "food", "natural_toxicity", "waste", "detritus", "turbidity"]:
		assert(grid.get(id) == same.get(id))
	assert(grid.temperature != other.temperature and grid.food != other.food)
	assert(Array(grid.temperature).min() < 12.0 and Array(grid.temperature).max() > 36.0)
	assert(Array(grid.light).min() < 0.3 and Array(grid.natural_toxicity).max() > 0.7)
	for offset: Vector2 in [Vector2.ZERO, Vector2(140, 0), Vector2(-60, 120)]:
		var sample := grid.sample(grid.center + offset)
		assert(absf(sample.temperature - 24.0) < 2.0 and sample.light >= 0.8)
		assert(sample.toxicity < 0.01 and sample.food >= 54.0)
	assert(grid.index_at(Vector2(-20, -40)) == 0)
	assert(grid.index_at(grid.extent * 1.5) == WorldGrid.COUNT - 1)
	var food := FoodSystem.new(grid)
	var env := EnvironmentSystem.new(grid)
	var i := grid.index_at(grid.center)
	assert(food.consume(i, 100000.0) == grid.capacity[i] and grid.food[i] == 0.0)
	assert(grid.food_disturbed.has(i) and grid.disturbed.is_empty())
	assert(food.consume(i, -1.0) == 0.0)
	var partial := i + 1
	food.consume(partial, 12.0)
	assert(grid.food_disturbed.has(partial))
	var remaining := grid.food[partial]
	assert(grid.disturbed.is_empty())
	food.deposit(i, 2.0, 3.0)
	assert(grid.toxicity(i) > grid.natural_toxicity[i])
	env.advance(1.0)
	assert(grid.food[i] == 0.0 and grid.food[partial] == remaining)
	assert(grid.detritus[i] < 3.0 and grid.waste[i] < 2.0)
	env.advance(1000.0)
	assert(grid.food[i] == 0.0 and grid.food[partial] == remaining and grid.disturbed.is_empty())
	var camera := SimulationCamera.new()
	root.add_child(camera)
	camera.setup(grid.extent)
	camera.position = grid.extent * 2.0
	camera.constrain()
	assert(camera.position.x < grid.extent.x and camera.position.y < grid.extent.y)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	for n in 20:
		camera._unhandled_input(wheel)
	assert(camera.target_zoom == camera.maximum_zoom)
	camera._process(0.1)
	assert(camera.zoom.x > 1.7 and camera.zoom.x < camera.maximum_zoom)
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for n in 40:
		camera._unhandled_input(wheel)
	assert(camera.target_zoom == camera.minimum_zoom)
	camera.position = grid.center
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	drag.relative = Vector2(60.0, -30.0)
	camera._unhandled_input(drag)
	assert(camera.position.x < grid.center.x and camera.position.y > grid.center.y)
	var food_renderer := FoodRenderer.new()
	root.add_child(food_renderer)
	food_renderer.grid = grid
	camera.make_current()
	camera.zoom = Vector2.ONE * 1.5
	await process_frame
	food_renderer.refresh()
	assert(food_renderer._particle_multimesh.instance_count == food_renderer._visible_food.size())
	assert(food_renderer._particle_multimesh.instance_count > 0)
	camera.zoom = Vector2.ONE * 0.7
	await process_frame
	food_renderer.refresh()
	assert(food_renderer._particle_multimesh.instance_count == 0 and food_renderer._visible_food.is_empty())
	var water := EnvironmentRenderer.new()
	root.add_child(water)
	var render_started := Time.get_ticks_usec()
	water.setup(grid)
	var render_us := Time.get_ticks_usec() - render_started
	assert(water.texture.get_width() == WorldGrid.SIDE)
	print("WORLD TESTS PASSED | generation %.1f ms | water texture %.1f ms" % [
		(generated - started) / 1000.0, render_us / 1000.0])
	quit()
