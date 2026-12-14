class_name FoodRenderer
extends Node2D

var grid: WorldGrid
var food_system: FoodSystem
var _points_by_cell: Dictionary[int, Dictionary] = {}
var _slots_by_cell: Dictionary[int, Dictionary] = {}
var _free_slots_by_type: Dictionary[StringName, Array] = {}
var _cell_type_offsets: Dictionary[StringName, int] = {}
var _visible_objects: Array[FoodObject] = []
var _visible_limits := Rect2i(-1, -1, 0, 0)
var _particle_texture: ImageTexture
var _particle_textures: Dictionary[StringName, Texture2D] = {}
var world_seed := 0
var quality_level := 2
var _organic_outlines: Dictionary[int, PackedVector2Array] = {}
var _organic_shapes: Dictionary[int, PackedVector2Array] = {}
var _detritus_origins: Dictionary[int, Vector2] = {}
var _multimesh_by_type: Dictionary[StringName, MultiMesh] = {}
var _detail_level := -1
var _visible_particle_count := 0
var _particle_multimesh := MultiMesh.new()
const PARTICLE_ZOOM_THRESHOLD := 0.8
const PARTICLE_FULL_DETAIL_ZOOM := 1.8
const PARTICLE_MEDIUM_DETAIL_ZOOM := 1.05


func _ready() -> void:
	for id in FoodCatalog.grid_ids():
		var definition := FoodCatalog.get_definition(id)
		_particle_textures[id] = _make_particle_texture(definition.visual_variant)
	for id in FoodCatalog.grid_ids():
		var multimesh := _create_multimesh()
		_multimesh_by_type[id] = multimesh
	_particle_multimesh = _multimesh_by_type[FoodCatalog.BACTERIOPLANKTON]
	_particle_texture = _particle_textures[FoodCatalog.BACTERIOPLANKTON]


func _make_particle_texture(variant: int) -> ImageTexture:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var offset := Vector2(float(x) - 15.5, float(y) - 15.5) / 14.5
			var shape := offset.length()
			match variant:
				0:
					shape = Vector2(offset.x * 1.05, offset.y * 1.05).length()
				1:
					shape = minf(Vector2((offset.x + 0.25) * 1.7, offset.y * 1.45).length(),
						minf(Vector2((offset.x - 0.36) * 1.9, (offset.y + 0.20) * 1.65).length(),
						Vector2((offset.x - 0.18) * 1.9, (offset.y - 0.38) * 1.7).length()))
				2:
					var angle := atan2(offset.y, offset.x)
					shape *= 0.82 + 0.12 * sin(angle * 3.0) + 0.06 * cos(angle * 5.0)
				3:
					var a := atan2(offset.y, offset.x)
					shape = offset.length() / (0.78 + sin(a * 5.0) * 0.12 + cos(a * 3.0) * 0.10)
			var alpha := 1.0 - smoothstep(0.66, 1.0, shape)
			var tone := 1.0
			if variant == 1 or variant == 3:
				tone = clampf(0.82 - offset.y * 0.19 + sin(offset.x * 19.0 + offset.y * 7.0) * 0.10, 0.52, 1.0)
			if variant == 3:
				# Dark fractures, not a second resource or a simulated corpse.
				alpha *= 0.55 if absf(offset.y - offset.x * 0.44 + 0.13) < 0.075 else 1.0
			image.set_pixel(x, y, Color(tone, tone, tone, alpha))
	return ImageTexture.create_from_image(image)


func _create_multimesh() -> MultiMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.mesh = quad
	return multimesh


func _clear_visible() -> void:
	for id in _multimesh_by_type:
		(_multimesh_by_type[id] as MultiMesh).instance_count = 0
	_points_by_cell.clear()
	_slots_by_cell.clear()
	_free_slots_by_type.clear()
	_cell_type_offsets.clear()
	_visible_objects.clear()
	_visible_limits = Rect2i(-1, -1, 0, 0)
	_detail_level = -1
	_visible_particle_count = 0


func refresh() -> void:
	if grid == null or food_system == null:
		return
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var zoom := camera.zoom.x
	if zoom < PARTICLE_ZOOM_THRESHOLD:
		var had_food := _visible_particle_count > 0 or not _visible_objects.is_empty()
		_clear_visible()
		grid.food_disturbed.clear()
		if had_food:
			queue_redraw()
		return
	var detail := 2 if zoom >= PARTICLE_FULL_DETAIL_ZOOM else 1 if zoom >= PARTICLE_MEDIUM_DETAIL_ZOOM else 0
	detail = mini(detail, quality_level)
	var view := get_canvas_transform().affine_inverse()
	var first := grid.cell_at(view * Vector2.ZERO)
	var last := grid.cell_at(view * get_viewport_rect().size)
	var limits := Rect2i(first, last - first + Vector2i.ONE)
	var view_dirty := limits != _visible_limits or detail != _detail_level
	if view_dirty and detail == _detail_level and _can_shift_visible_cache(limits):
		_shift_visible_cache(limits, detail)
		_visible_limits = limits
		food_system.fill_objects_in_cell_range(_visible_objects, first, last, FoodCatalog.RICH_ORGANIC_MATTER)
		grid.food_disturbed.clear()
		queue_redraw()
		return
	var dirty_visible: Array[int] = []
	if not view_dirty:
		for index in grid.food_disturbed:
			var x := index % WorldGrid.SIDE
			@warning_ignore("integer_division")
			var y := index / WorldGrid.SIDE
			if x >= first.x and x <= last.x and y >= first.y and y <= last.y:
				dirty_visible.append(index)
	if not view_dirty and dirty_visible.is_empty():
		grid.food_disturbed.clear()
		return
	_visible_limits = limits
	_detail_level = detail
	if view_dirty:
		_points_by_cell.clear()
		_slots_by_cell.clear()
		_free_slots_by_type.clear()
		_cell_type_offsets.clear()
		_visible_particle_count = 0
		for id in FoodCatalog.grid_ids():
			_free_slots_by_type[id] = []
			(_multimesh_by_type[id] as MultiMesh).instance_count = 0
		for y in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var index := y * WorldGrid.SIDE + x
				_store_cell_points(index, detail)
		_build_visible_multimeshes()
	else:
		for index in dirty_visible:
			_update_dirty_cell(index, detail)
	food_system.fill_objects_in_cell_range(_visible_objects, first, last, FoodCatalog.RICH_ORGANIC_MATTER)
	grid.food_disturbed.clear()
	queue_redraw()


func _store_cell_points(index: int, detail: int) -> void:
	var points_by_type: Dictionary = _points_by_cell.get(index, {})
	for id in FoodCatalog.grid_ids():
		var definition := FoodCatalog.get_definition(id)
		var amount := grid.get_food_amount(id, index)
		if id == FoodCatalog.DETRITUS and amount <= 0.0:
			_detritus_origins.erase(index)
		var count := _particle_count(amount, definition, detail)
		var points: Array = points_by_type.get(id, [])
		points.clear()
		for particle in count:
			var point := _particle_position(index, particle, id)
			points.append(point)
		points_by_type[id] = points
	_points_by_cell[index] = points_by_type


func _build_visible_multimeshes() -> void:
	var instance_counts: Dictionary[StringName, int] = {}
	for id in FoodCatalog.grid_ids():
		instance_counts[id] = 0
	for cell_points in _points_by_cell.values():
		for id in FoodCatalog.grid_ids():
			instance_counts[id] += (cell_points[id] as Array).size()
	for id in FoodCatalog.grid_ids():
		(_multimesh_by_type[id] as MultiMesh).instance_count = instance_counts[id]
	for index in _points_by_cell:
		var slots: Dictionary = {}
		var cell_points: Dictionary = _points_by_cell[index]
		for id in FoodCatalog.grid_ids():
			var slot_ids: Array[int] = []
			var points: Array = cell_points[id]
			var definition := FoodCatalog.get_definition(id)
			var multimesh: MultiMesh = _multimesh_by_type[id]
			for point in points:
				var instance := int(_cell_type_offsets.get(id, 0))
				_cell_type_offsets[id] = instance + 1
				_set_instance(multimesh, instance, point, definition)
				slot_ids.append(instance)
			slots[id] = slot_ids
			_visible_particle_count += points.size()
		_slots_by_cell[index] = slots


func _update_dirty_cell(index: int, detail: int) -> void:
	var previous_slots: Dictionary = _slots_by_cell.get(index, {})
	for id in FoodCatalog.grid_ids():
		var multimesh: MultiMesh = _multimesh_by_type[id]
		var slots: Array = previous_slots.get(id, [])
		for instance in slots:
			multimesh.set_instance_transform_2d(instance, Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO))
			(_free_slots_by_type[id] as Array).append(instance)
		_visible_particle_count -= slots.size()
		slots.clear()
	_store_cell_points(index, detail)
	var current_points: Dictionary = _points_by_cell[index]
	var current_slots := previous_slots
	for id in FoodCatalog.grid_ids():
		var points: Array = current_points[id]
		var slot_ids: Array = current_slots.get(id, [])
		slot_ids.clear()
		var multimesh: MultiMesh = _multimesh_by_type[id]
		var definition := FoodCatalog.get_definition(id)
		for point in points:
			var free_slots: Array = _free_slots_by_type[id]
			var instance: int
			if not free_slots.is_empty():
				instance = free_slots.pop_back()
			else:
				instance = multimesh.instance_count
				var previous_buffer := multimesh.buffer
				multimesh.instance_count += 1
				if not previous_buffer.is_empty():
					previous_buffer.resize(multimesh.instance_count * 12)
					multimesh.buffer = previous_buffer
			_set_instance(multimesh, instance, point, definition)
			slot_ids.append(instance)
		current_slots[id] = slot_ids
		_visible_particle_count += points.size()
	_slots_by_cell[index] = current_slots


func _can_shift_visible_cache(limits: Rect2i) -> bool:
	if _visible_limits.size.x <= 0 or _visible_limits.size.y <= 0:
		return false
	var intersection_start := _visible_limits.position.max(limits.position)
	var intersection_end := (_visible_limits.position + _visible_limits.size).min(limits.position + limits.size)
	var intersection := (intersection_end - intersection_start).max(Vector2i.ZERO)
	var overlap_area := intersection.x * intersection.y
	var previous_area := _visible_limits.size.x * _visible_limits.size.y
	return previous_area > 0 and float(overlap_area) / previous_area >= 0.45


func _shift_visible_cache(limits: Rect2i, detail: int) -> void:
	for index in _points_by_cell.keys():
		var cell_index := int(index)
		var x: int = cell_index % WorldGrid.SIDE
		@warning_ignore("integer_division")
		var y: int = cell_index / WorldGrid.SIDE
		if limits.has_point(Vector2i(x, y)):
			continue
		var old_slots: Dictionary = _slots_by_cell.get(cell_index, {})
		for id in FoodCatalog.grid_ids():
			var multimesh: MultiMesh = _multimesh_by_type[id]
			var slots: Array = old_slots.get(id, [])
			for instance in slots:
				multimesh.set_instance_transform_2d(instance, Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO))
				(_free_slots_by_type[id] as Array).append(instance)
				_visible_particle_count -= 1
		_points_by_cell.erase(cell_index)
		_slots_by_cell.erase(cell_index)
	for y in range(limits.position.y, limits.position.y + limits.size.y):
		for x in range(limits.position.x, limits.position.x + limits.size.x):
			var index := y * WorldGrid.SIDE + x
			if not _points_by_cell.has(index):
				_update_dirty_cell(index, detail)
	for index in grid.food_disturbed:
		var x := index % WorldGrid.SIDE
		@warning_ignore("integer_division")
		var y := index / WorldGrid.SIDE
		if limits.has_point(Vector2i(x, y)) and _points_by_cell.has(index):
			_update_dirty_cell(index, detail)


func _set_instance(multimesh: MultiMesh, instance: int, point: Vector2,
		definition: FoodDefinition) -> void:
	var particle_size := definition.visual_size
	var tint := definition.visual_color
	if definition.id == FoodCatalog.DETRITUS:
		particle_size = detritus_visual_size(grid.get_food_amount_at(definition.id, point))
		tint = Color(0.85, 0.68, 0.44, 0.88)
		tint.a *= clampf(grid.get_food_amount_at(definition.id, point) / 2.0, 0.0, 1.0)
	elif definition.id == FoodCatalog.MICROALGAE:
		particle_size *= 1.7
	multimesh.set_instance_transform_2d(instance,
		Transform2D(Vector2.RIGHT * particle_size, Vector2.DOWN * particle_size, point))
	multimesh.set_instance_color(instance, tint)


static func detritus_visual_size(amount: float) -> float:
	return clampf(3.0 + sqrt(maxf(0.0, amount)) * 1.45, 3.0, 18.0)


func _particle_count(amount: float, definition: FoodDefinition, detail: int) -> int:
	var maximum := 4 if detail == 2 else 2 if detail == 1 else 1
	var per_particle := 11.0 / maxf(definition.visual_density, 0.05)
	if definition.id == FoodCatalog.MICROALGAE:
		per_particle = 9.0
	elif definition.id == FoodCatalog.DETRITUS:
		per_particle = 12.0
	return mini(maximum, ceili(amount / per_particle))


func remember_detritus_origin(point: Vector2, mass: float) -> void:
	if grid != null and mass > 0.0:
		_detritus_origins[grid.index_at(point)] = point


func _particle_position(index: int, particle: int, id: StringName) -> Vector2:
	if id == FoodCatalog.DETRITUS and particle == 0 and _detritus_origins.has(index):
		return _detritus_origins[index]
	# Keep algae particles visibly clustered in a section instead of uniform scatter.
	if id == FoodCatalog.MICROALGAE:
		var section_x := index % WorldGrid.SIDE
		var section_y := floori(float(index) / WorldGrid.SIDE)
		var phase := fposmod(float(index) * 0.618 + float(world_seed) * 0.137, TAU)
		var cell_noise := float(index) * 127.1 + float(world_seed) * 31.7
		var center := Vector2(
			0.19 + 0.62 * fposmod(sin(cell_noise) * 43758.5453, 1.0),
			0.19 + 0.62 * fposmod(sin(cell_noise + 42.8) * 15473.271, 1.0))
		var jitter := Vector2.from_angle(phase + particle * 2.4) * (0.035 + 0.031 * particle)
		var local := (center + jitter).clamp(Vector2.ONE * 0.05, Vector2.ONE * 0.95)
		return (Vector2(section_x, section_y) + local) * grid.cell_size
	var type_seed := float(FoodCatalog.IDS.find(id) + 1) * 97.17
	var seed_value := float(index) * 127.1 + float(particle) * 311.7 + float(world_seed) * 74.7 + type_seed
	var horizontal := fposmod(sin(seed_value) * 43758.5453, 1.0)
	var vertical := fposmod(sin(seed_value + 39.346) * 24634.6345, 1.0)
	var x := index % WorldGrid.SIDE
	@warning_ignore("integer_division")
	var y := index / WorldGrid.SIDE
	return (Vector2(x, y) + Vector2(horizontal, vertical)) * grid.cell_size


func _draw() -> void:
	if grid == null or food_system == null:
		return
	var camera := get_viewport().get_camera_2d()
	if camera == null or camera.zoom.x < PARTICLE_ZOOM_THRESHOLD:
		return
	for id in FoodCatalog.grid_ids():
		var multimesh: MultiMesh = _multimesh_by_type[id]
		if multimesh.instance_count > 0:
			draw_multimesh(multimesh, _particle_textures[id])
	if not _visible_objects.is_empty():
		var definition := FoodCatalog.get_definition(FoodCatalog.RICH_ORGANIC_MATTER)
		for object in _visible_objects:
			var fraction := object.current_mass / maxf(object.initial_mass, 0.001)
			var radius := object.radius * sqrt(clampf(fraction, 0.0, 1.0))
			if radius <= 0.1:
				continue
			var tint := definition.visual_color
			tint.a *= clampf(0.4 + fraction * 0.6, 0.0, 1.0)
			# Triangulate the unit contour. Tiny world-space polygons lose precision far from the origin.
			var key := posmod(object.id, 17)
			_prepare_organic_shape(key)
			var phase := float(posmod(object.id * 37, 360)) * PI / 180.0
			draw_set_transform(object.position, phase, Vector2.ONE * radius)
			draw_colored_polygon(_organic_shapes[key], tint.darkened(0.20))
			if quality_level > 0:
				draw_circle(Vector2(-0.15, -0.15), 0.46, tint.lightened(0.12))
				draw_circle(Vector2(0.22, 0.21), 0.20, tint.darkened(0.35))
			if radius * camera.zoom.x >= 2.0:
				draw_polyline(_organic_outlines[key], Color(1.0, 0.83, 0.62, tint.a), 1.0 / radius, true)
		draw_set_transform(Vector2.ZERO)


func _prepare_organic_shape(key: int) -> void:
	if _organic_shapes.has(key):
		return
	var points := PackedVector2Array()
	for edge in 9:
		var angle := TAU * float(edge) / 9.0
		var irregularity := 0.78 + 0.18 * float(posmod(key * (edge + 5), 17)) / 16.0
		points.append(Vector2.from_angle(angle) * irregularity)
	_organic_shapes[key] = points
	points.append(points[0])
	_organic_outlines[key] = points