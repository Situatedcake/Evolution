
extends Control

const NORMAL_COLOR := Color("#F4FFFF")
const HOVER_COLOR := Color("#80F2DF")
const HOVER_SCALE: float = 1.08
const ANIMATION_DURATION: float = 0.18

var button_tweens: Dictionary = {}

@onready var display_mode: OptionButton = \
	$Center/Content/DisplayModeRow/DisplayMode

@onready var resolution_option: OptionButton = \
	$Center/Content/ResolutionRow/Resolution

@onready var apply_button: Button = \
	$Center/Content/ApplyButton

@onready var back_button: Button = \
	$Center/Content/BackButton


func _ready() -> void:
	setup_options()

	display_mode.item_selected.connect(
		_on_display_mode_selected
	)

	apply_button.pressed.connect(
		_on_apply_pressed
	)

	back_button.pressed.connect(
		_on_back_pressed
	)
	setup_button(apply_button)
	setup_button(back_button)


func setup_options() -> void:
	display_mode.clear()
	display_mode.add_item("Windowed")
	display_mode.add_item("Fullscreen")

	display_mode.select(
		1 if GameSettings.fullscreen else 0
	)

	resolution_option.clear()

	for resolution in GameSettings.RESOLUTIONS:
		resolution_option.add_item(
			"%d x %d" % [
				resolution.x,
				resolution.y
			]
		)

	var index := GameSettings.RESOLUTIONS.find(
		GameSettings.resolution
	)

	resolution_option.select(maxi(index, 0))

	resolution_option.disabled = GameSettings.fullscreen


func _on_display_mode_selected(index: int) -> void:
	resolution_option.disabled = index == 1


func _on_apply_pressed() -> void:
	GameSettings.fullscreen = (
		display_mode.selected == 1
	)

	GameSettings.resolution = \
		GameSettings.RESOLUTIONS[
			resolution_option.selected
		]

	GameSettings.apply_settings()
	GameSettings.save_settings()
	show_apply_feedback()


func _on_back_pressed() -> void:
	queue_free()


func setup_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(
			state,
			StyleBoxEmpty.new()
		)

	for state in [
		"font_color",
		"font_hover_color",
		"font_pressed_color",
		"font_focus_color",
        "font_hover_pressed_color"
	]:
		button.add_theme_color_override(
			state,
			Color.WHITE
		)

	button.self_modulate = NORMAL_COLOR

	update_pivot(button)

	button.resized.connect(
		update_pivot.bind(button)
	)

	button.mouse_entered.connect(
		animate_button.bind(button, true)
	)

	button.mouse_exited.connect(
		animate_button.bind(button, false)
	)


func update_pivot(button: Button) -> void:
	button.pivot_offset = button.size / 2.0


func animate_button(
	button: Button,
	is_hovered: bool
) -> void:

	if button_tweens.has(button):
		var previous: Tween = button_tweens[button]

		if previous.is_valid():
			previous.kill()

	var target_scale := Vector2.ONE
	var target_color := NORMAL_COLOR

	if is_hovered:
		target_scale *= HOVER_SCALE
		target_color = HOVER_COLOR

	var tween := create_tween()

	button_tweens[button] = tween

	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)

	tween.tween_property(
		button,
		"scale",
		target_scale,
		ANIMATION_DURATION
	)

	tween.tween_property(
		button,
		"self_modulate",
		target_color,
		ANIMATION_DURATION
	)
func show_apply_feedback() -> void:
	apply_button.text = "APPLIED!"
	apply_button.disabled = true

	await get_tree().create_timer(1.2).timeout

	apply_button.text = "APPLY"
	apply_button.disabled = false
