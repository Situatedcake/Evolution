extends Control

# Настройки анимации
const HOVER_SCALE: float = 1.08
const ANIMATION_DURATION: float = 0.18

const NORMAL_COLOR := Color("#F4FFFF")
const HOVER_COLOR := Color("#80F2DF")
const UNAVAILABLE_COLOR := Color("#718B99")
const SETTINGS_SCENE := preload(
    "res://scenes/menus/settings_menu.tscn"
)
const CREATOR_SCENE: PackedScene = preload(
    "res://scenes/menus/organism_creator.tscn"
)

# Ссылки на кнопки
@onready var simulation_button: Button = $MenuCenter/Content/SimulationModeButton
@onready var free_mode_button: Button = $MenuCenter/Content/FreeModeButton
@onready var settings_button: Button = $MenuCenter/Content/SettingsButton
@onready var exit_button: Button = $MenuCenter/Content/ExitButton
@onready var toast_notification = $ToastNotification

# Активные анимации кнопок
var button_tweens: Dictionary = {}

func _ready() -> void:
	setup_buttons()
	_apply_menu_fonts()
	GameSettings.settings_changed.connect(_apply_menu_fonts)

func _apply_menu_fonts() -> void:
	var inter := preload("res://assets/fonts/Inter-Regular.ttf")
	for button: Button in [simulation_button, free_mode_button, settings_button, exit_button]:
		button.custom_maximum_size.x = 520
		if TranslationServer.get_locale() == "ru":
			button.add_theme_font_override("font", inter)
		else:
			button.remove_theme_font_override("font")


func setup_buttons() -> void:
	var buttons: Array[Button] = [
		simulation_button,
		free_mode_button,
		settings_button,
		exit_button
	]

	for button in buttons:
		setup_button(button)

	simulation_button.pressed.connect(
		_on_simulation_pressed
	)

	free_mode_button.pressed.connect(
		_on_free_mode_pressed
	)

	settings_button.pressed.connect(
		_on_settings_pressed
	)

	exit_button.pressed.connect(
		_on_exit_pressed
	)

func setup_button(button: Button) -> void:
	var base_color := NORMAL_COLOR

	if button == free_mode_button:
		base_color = UNAVAILABLE_COLOR
		
	button.flat = true

	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(
			state, StyleBoxEmpty.new()
		)

	# Устанавливаем одинаковый цвет текста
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

	button.self_modulate = base_color

	# Центр масштабирования кнопки
	update_pivot(button)

	button.resized.connect(
		update_pivot.bind(button)
	)

	# Подключаем события мыши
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

	# Останавливаем предыдущую анимацию
	if button_tweens.has(button):
		var previous: Tween = button_tweens[button]

		if previous.is_valid():
			previous.kill()

	var highlighted := is_hovered

	var target_scale := Vector2.ONE
	var target_color := NORMAL_COLOR

	if button == free_mode_button:
		target_color = UNAVAILABLE_COLOR

	if highlighted:
		target_scale = Vector2.ONE * HOVER_SCALE
		target_color = HOVER_COLOR

	if not GameSettings.options.animations:
		button.self_modulate = target_color
		return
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

func _on_simulation_pressed() -> void:
	get_tree().change_scene_to_packed(CREATOR_SCENE)

func _on_free_mode_pressed() -> void:
	toast_notification.show_notification(
		tr("Work in progress")
	)

func _on_settings_pressed() -> void:
	if get_node_or_null("SettingsMenu") == null:
		var settings := SETTINGS_SCENE.instantiate()
		add_child(settings)


func _on_exit_pressed() -> void:
	var dialog := ConfirmationDialog.new()

	dialog.title = tr("Exit")
	dialog.dialog_text = tr("Exit the game?")
	dialog.ok_button_text = tr("Exit")
	dialog.cancel_button_text = tr("Cancel")

	dialog.confirmed.connect(get_tree().quit)
	dialog.canceled.connect(dialog.queue_free)

	add_child(dialog)

	preload("res://scripts/ui/dialog_style.gd").apply(dialog)

	dialog.popup_centered(Vector2i(460, 160))
