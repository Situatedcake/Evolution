
extends HBoxContainer

signal speed_changed(speed: int)
signal pause_changed(paused: bool)

@onready var pause_button: Button = $PauseButton

@onready var indicator: Panel = \
	$SpeedPanel/SpeedArea/ActiveIndicator

@onready var speed_buttons: HBoxContainer = \
	$SpeedPanel/SpeedArea/SpeedButtons

@onready var speed_1: Button = speed_buttons.get_node("Speed1")
@onready var speed_2: Button = speed_buttons.get_node("Speed2")
@onready var speed_4: Button = speed_buttons.get_node("Speed4")
@onready var speed_8: Button = speed_buttons.get_node("Speed8")

const PAUSE_ICON: Texture2D = preload(
	"res://assets/ui/icons/pause.svg"
)

const PLAY_ICON: Texture2D = preload(
	"res://assets/ui/icons/play.svg"
)

var current_speed: int = 1
var is_paused: bool = false

var indicator_tween: Tween
var realized_status: Label


func _ready() -> void:
	realized_status = Label.new()
	realized_status.name = "RealizedSimulationRate"
	realized_status.custom_minimum_size = Vector2(140.0, 44.0)
	realized_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	realized_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	realized_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	realized_status.add_theme_font_size_override("font_size", 11)
	add_child(realized_status)
	set_realized_speed(1.0, 0.0, 0.0, 0.0, false)

	speed_1.pressed.connect(_select_speed.bind(1))
	speed_2.pressed.connect(_select_speed.bind(2))
	speed_4.pressed.connect(_select_speed.bind(4))
	speed_8.pressed.connect(_select_speed.bind(8))

	pause_button.toggled.connect(_on_pause_toggled)
	custom_minimum_size.x = 565.0
	speed_buttons.resized.connect(_sync_indicator)

	speed_1.set_pressed_no_signal(true)

	_sync_indicator.call_deferred()
	pause_button.text = ""
	pause_button.icon = PAUSE_ICON


func _select_speed(speed: int) -> void:
	if current_speed == speed:
		return

	current_speed = speed

	_move_indicator(_get_speed_button(speed), true)

	speed_changed.emit(speed)


func _get_speed_button(speed: int) -> Button:
	match speed:
		1:
			return speed_1
		2:
			return speed_2
		4:
			return speed_4
		8:
			return speed_8

	return speed_1


func _move_indicator(
	target: Button,
	animated: bool
) -> void:
	var target_position: Vector2 = (
		target.global_position
		- indicator.get_parent().global_position
	)

	if indicator_tween and indicator_tween.is_valid():
		indicator_tween.kill()

	if not animated or not GameSettings.options.animations:
		indicator.position = target_position
		indicator.size = target.size
		return

	indicator_tween = create_tween()
	indicator_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	indicator_tween.set_parallel(true)
	indicator_tween.set_trans(Tween.TRANS_CUBIC)
	indicator_tween.set_ease(Tween.EASE_OUT)

	indicator_tween.tween_property(
		indicator,
		"position",
		target_position,
		0.18
	)

	indicator_tween.tween_property(
		indicator,
		"size",
		target.size,
		0.18
	)


func _sync_indicator() -> void:
	_move_indicator(
		_get_speed_button(current_speed),
		false
	)


func _on_pause_toggled(toggled_on: bool) -> void:
	is_paused = toggled_on

	pause_button.icon = (
		PLAY_ICON if is_paused else PAUSE_ICON
	)

	pause_changed.emit(is_paused)


func set_realized_speed(requested: float, actual: float, backlog: float, dropped: float, paused: bool) -> void:
	if realized_status == null:
		return
	var heading := tr("Paused") if paused else tr("Actual %.1f× / %.1f×") % [actual, requested]
	realized_status.text = heading + "\n" + (tr("Queue %.2f s · lost %.2f s") % [backlog, dropped])
	var throttled := not paused and actual + 0.25 < requested
	realized_status.add_theme_color_override("font_color", Color("#f0ad72") if throttled else Color("#b5d9dd"))
	realized_status.tooltip_text = tr("Requested %.2f×; measured %.2f×; simulation backlog %.3f s; dropped simulation time %.3f s.") % [requested, actual, backlog, dropped]