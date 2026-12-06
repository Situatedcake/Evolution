extends Node2D

@export_group("Cilia")
@export_range(8, 200, 1) var cilia_count: int = 80
@export var cilia_length: float = 9.0
@export var cilia_width: float = 1.2
@export var cilia_color: Color = Color("#B4D3D0CC")

@export_group("Animation")
@export var beat_speed: float = 16.0
@export var beat_amplitude: float = 0.8
@export var wave_count: float = 5.0

@onready var visual: Node2D = get_parent()

var elapsed_time: float = 0.0
var _redraw_timer := 0.0


func _process(delta: float) -> void:
	var activity := float(
		visual.get("current_activity")
	)

	elapsed_time += delta * activity
	_redraw_timer -= delta
	if _redraw_timer <= 0.0:
		_redraw_timer = 1.0 / 30.0
		queue_redraw()


func _draw() -> void:
	var activity := float(
		visual.get("current_activity")
	)

	for i in range(cilia_count):
		var angle := TAU * float(i) / float(cilia_count)

		draw_cilium(angle, activity)


func draw_cilium(
	angle: float,
	activity: float
) -> void:

	# Точка крепления реснички
	var root: Vector2 = visual.call(
		"get_body_point",
		angle
	)

	# Соседние точки мембраны
	var previous: Vector2 = visual.call(
		"get_body_point",
		angle - 0.01
	)

	var next: Vector2 = visual.call(
		"get_body_point",
		angle + 0.01
	)

	# Касательная к поверхности
	var tangent := (
		next - previous
	).normalized()

	# Нормаль к поверхности
	var normal := Vector2(
		tangent.y,
		-tangent.x
	)

	# Фаза колебания
	var phase := (
		angle * wave_count
		- elapsed_time * beat_speed
	)

	var swing := (
		sin(phase)
		* beat_amplitude
		* clampf(activity, 0.0, 1.5)
	)

	var middle := (
		root
		+ normal * cilia_length * 0.5
		+ tangent * swing * cilia_length * 0.2
	)

	var tip := (
		root
		+ normal * cilia_length
		+ tangent * swing * cilia_length
	)

	draw_line(root, middle, cilia_color, cilia_width, true)
	draw_line(middle, tip, cilia_color, cilia_width, true)
