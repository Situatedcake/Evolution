class_name ChemicalSignals
extends RefCounted

# One signal tile covers 8 x 8 biological sections. Four independent channels.
const STRIDE := 8
const SIDE := WorldGrid.SIDE / STRIDE
const COUNT := SIDE * SIDE
var sources: Array[PackedFloat32Array] = []
var current: Array[PackedFloat32Array] = []
var next: Array[PackedFloat32Array] = []
var grid: WorldGrid

func _init(world: WorldGrid) -> void:
	grid = world
	for id in FoodCatalog.IDS:
		var buffer := PackedFloat32Array()
		buffer.resize(COUNT)
		sources.append(buffer)
		current.append(buffer.duplicate())
		next.append(buffer.duplicate())
		var field := grid.get_food_field(id)
		if field != null:
			for i in WorldGrid.COUNT:
				sources[-1][_tile(i)] += field.amounts[i]
	for object in grid.initial_food_objects:
		sources[2][_tile(grid.index_at(object.position))] += object.current_mass

func _tile(i: int) -> int:
	@warning_ignore("integer_division")
	return (i / WorldGrid.SIDE / STRIDE) * SIDE + i % WorldGrid.SIDE / STRIDE

func sync_section(index: int, food: FoodSystem) -> void:
	var tile := _tile(index)
	for channel in 4:
		sources[channel][tile] = 0.0
	var x0 := tile % SIDE * STRIDE
	@warning_ignore("integer_division")
	var y0 := tile / SIDE * STRIDE
	var bacteria := grid.get_food_field(FoodCatalog.BACTERIOPLANKTON)
	var algae := grid.get_food_field(FoodCatalog.MICROALGAE)
	var detritus := grid.get_food_field(FoodCatalog.DETRITUS)
	for y in range(y0, y0 + STRIDE):
		for x in range(x0, x0 + STRIDE):
			var i := y * WorldGrid.SIDE + x
			sources[0][tile] += bacteria.amounts[i]
			sources[1][tile] += algae.amounts[i]
			sources[3][tile] += detritus.amounts[i]
			if food.objects_by_section.has(i):
				for object_id in food.objects_by_section[i]:
					sources[2][tile] += food.get_object(object_id).current_mass

func advance() -> void:
	for c in 4:
		var a := current[c]
		var b := next[c]
		for i in COUNT:
			var left := i - 1 if i % SIDE > 0 else i
			var right := i + 1 if i % SIDE < SIDE - 1 else i
			b[i] = 0.48 * a[i] + 0.10 * (a[left] + a[right] + a[i if i < SIDE else i - SIDE] + a[i + SIDE if i + SIDE < COUNT else i]) + 0.12 * sources[c][i] / (64.0 + sources[c][i])
		current[c] = b
		next[c] = a

func concentration(id: StringName, point: Vector2) -> float:
	var c := FoodCatalog.IDS.find(id)
	if c < 0:
		return 0.0
	var p := (point / (grid.cell_size * STRIDE) - Vector2.ONE * 0.5).clampf(0, SIDE - 1)
	var x := floori(p.x)
	var y := floori(p.y)
	var i := y * SIDE + x
	var right := mini(x + 1, SIDE - 1)
	var down := mini(y + 1, SIDE - 1) * SIDE
	var a := current[c]
	return lerpf(lerpf(a[i], a[y * SIDE + right], p.x-x), lerpf(a[down+x], a[down+right], p.x-x), p.y-y)

func gradient(id: StringName, point: Vector2) -> Vector2:
	var h := grid.cell_size
	return Vector2(concentration(id, point + Vector2.RIGHT*h) - concentration(id, point - Vector2.RIGHT*h),
		concentration(id, point + Vector2.DOWN*h) - concentration(id, point - Vector2.DOWN*h)) / (2.0*h)

func diagnostic_image(id: StringName) -> Image:
	var result := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	var c := FoodCatalog.IDS.find(id)
	if c >= 0:
		for i in COUNT:
			result.set_pixel(i % SIDE, floori(float(i)/SIDE), Color.WHITE * current[c][i])
	return result
