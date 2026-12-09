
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


func _ready() -> void:
	speed_1.pressed.connect(_select_speed.bind(1))
	speed_2.pressed.connect(_select_speed.bind(2))
	speed_4.pressed.connect(_select_speed.bind(4))
	speed_8.pressed.connect(_select_speed.bind(8))

	pause_button.toggled.connect(_on_pause_toggled)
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

	if not animated:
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
