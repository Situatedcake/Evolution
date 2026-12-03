
extends Node2D


@export_group("Population")
@export_range(0, 300, 1) var bubble_count: int = 45

@export_group("Size")
@export var min_radius: float = 2.0
@export var max_radius: float = 12.0

@export_group("Movement")
@export var min_speed: float = 8.0
@export var max_speed: float = 35.0
@export var sway_amplitude: float = 15.0
@export var sway_speed: float = 0.7

@export_group("Appearance")
@export var bubble_color: Color = Color("#B5E5EF")
@export var min_opacity: float = 0.08
@export var max_opacity: float = 0.3


class Bubble:
	var position: Vector2
	var radius: float
	var speed: float
	var phase: float
	var opacity: float


var bubbles: Array[Bubble] = []
var elapsed_time: float = 0.0


func _ready() -> void:
	generate_bubbles()


func generate_bubbles() -> void:
	bubbles.clear()

	for i in range(bubble_count):
		bubbles.append(create_bubble(true))


func create_bubble(random_height: bool) -> Bubble:
	var bubble := Bubble.new()
	var screen_size := get_viewport_rect().size

	bubble.radius = randf_range(
		min_radius,
		max_radius
	)

	bubble.speed = randf_range(
		min_speed,
		max_speed
	)

	bubble.opacity = randf_range(
		min_opacity,
		max_opacity
	)

	bubble.phase = randf_range(0.0, TAU)

	bubble.position.x = randf_range(
		0.0,
		screen_size.x
	)

	if random_height:
		bubble.position.y = randf_range(
			0.0,
			screen_size.y
		)
	else:
		bubble.position.y = (
			screen_size.y + bubble.radius * 2.0
		)

	return bubble


func _process(delta: float) -> void:
	elapsed_time += delta

	var screen_size := get_viewport_rect().size

	for i in range(bubbles.size()):
		var bubble := bubbles[i]

		bubble.position.y -= bubble.speed * delta

		if bubble.position.y < -bubble.radius * 2.0:
			bubbles[i] = create_bubble(false)

		elif bubble.position.x > screen_size.x:
			bubble.position.x = randf_range(
				0.0,
				screen_size.x
			)

	queue_redraw()


func _draw() -> void:
	for bubble in bubbles:
		draw_bubble(bubble)


func draw_bubble(bubble: Bubble) -> void:
	var center := bubble.position

	center.x += sin(
		elapsed_time * sway_speed + bubble.phase
	) * sway_amplitude

	var outline_color := bubble_color
	outline_color.a = bubble.opacity

	var fill_color := bubble_color
	fill_color.a = bubble.opacity * 0.15

	var highlight_color := Color.WHITE
	highlight_color.a = bubble.opacity * 1.6

	# Полупрозрачное заполнение
	draw_circle(
		center,
		bubble.radius,
		fill_color,
		true,
		-1.0,
		true
	)

	# Внешний контур
	draw_arc(
		center,
		bubble.radius,
		0.0,
		TAU,
		32,
		outline_color,
		1.0,
		true
	)

	# Световой блик
	draw_arc(
		center,
		bubble.radius * 0.75,
		PI * 1.15,
		PI * 1.55,
		12,
		highlight_color,
		1.5,
		true
	)
