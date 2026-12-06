
extends Node


signal settings_changed


const SAVE_PATH: String = "user://settings.cfg"

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1024, 576),
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160)
]


var fullscreen: bool = false
var resolution: Vector2i = Vector2i(1280, 720)


func _ready() -> void:
	load_settings()
	apply_settings()


func apply_settings() -> void:
	var window := get_window()

	if fullscreen:
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		window.size = resolution

		var screen := DisplayServer.screen_get_usable_rect(
			window.current_screen
		)

		window.position = screen.position + (
			Vector2i((screen.size - window.size) / 2.0)
		)

	settings_changed.emit()


func save_settings() -> void:
	var config := ConfigFile.new()

	config.set_value(
		"display",
		"fullscreen",
		fullscreen
	)

	config.set_value(
		"display",
		"resolution",
		resolution
	)

	var error := config.save(SAVE_PATH)

	if error != OK:
		push_warning("Не удалось сохранить настройки")


func load_settings() -> void:
	var config := ConfigFile.new()

	if config.load(SAVE_PATH) != OK:
		return

	fullscreen = config.get_value(
		"display",
		"fullscreen",
		false
	)

	resolution = config.get_value(
		"display",
		"resolution",
		Vector2i(1280, 720)
	)

	if resolution not in RESOLUTIONS:
		resolution = Vector2i(1280, 720)
