extends Control


@export_group("Timing")
@export var display_duration: float = 2.0
@export var animation_duration: float = 0.3

@export_group("Layout")
@export var screen_margin: float = 24.0
@export var notification_spacing: float = 10.0
@export_range(1, 10, 1) var max_notifications: int = 5

@onready var panel_template: PanelContainer = $Panel

var notifications: Array[PanelContainer] = []
var position_tweens: Dictionary = {}


func _ready() -> void:
	panel_template.hide()
	resized.connect(update_positions)


func show_notification(message: String) -> void:
	# Не превышаем максимальное количество
	if notifications.size() >= max_notifications:
		return

	# Создаём копию шаблона
	var panel := panel_template.duplicate() as PanelContainer
	add_child(panel)

	var label: Label = panel.get_node("Margin/Message")
	label.text = message

	panel.show()
	panel.reset_size()

	# Начальная позиция за пределами экрана
	panel.position = Vector2(
		size.x - panel.size.x - screen_margin,
		size.y + screen_margin
	)

	# Новое уведомление помещаем в начало массива
	notifications.push_front(panel)

	update_positions()

	# Индивидуальное время жизни уведомления
	await get_tree().create_timer(
		animation_duration + display_duration
	).timeout

	if is_instance_valid(panel):
		remove_notification(panel)


func update_positions() -> void:
	var current_y := size.y - screen_margin

	for panel in notifications:
		current_y -= panel.size.y

		var target_position := Vector2(
			size.x - panel.size.x - screen_margin,
			current_y
		)

		animate_position(panel, target_position)

		current_y -= notification_spacing


func animate_position(
	panel: PanelContainer,
	target_position: Vector2
) -> Tween:

	# Останавливаем старую анимацию позиции
	if position_tweens.has(panel):
		var previous: Tween = position_tweens[panel]

		if previous.is_valid():
			previous.kill()

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		panel,
		"position",
		target_position,
		animation_duration
	)

	position_tweens[panel] = tween

	return tween


func remove_notification(panel: PanelContainer) -> void:
	if not notifications.has(panel):
		return

	notifications.erase(panel)

	var target_position := Vector2(
		panel.position.x,
		size.y + screen_margin
	)

	var tween := animate_position(
		panel,
		target_position
	)

	# Плавное исчезновение при движении вниз
	tween.parallel().tween_property(
		panel,
		"modulate:a",
		0.0,
		animation_duration
	)

	update_positions()

	await tween.finished

	position_tweens.erase(panel)
	panel.queue_free()
