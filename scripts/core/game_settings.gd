extends Node

signal settings_changed

const SAVE_PATH := "user://settings.cfg"
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1024, 576), Vector2i(1280, 720), Vector2i(1366, 768),
	Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)
]
const FPS_LIMITS := [0, 30, 60, 120, 144]
const DEFAULTS := {
	"language": "ru", "mode": 0, "resolution": Vector2i(1280, 720), "vsync": true,
	"fps_limit": 0, "preset": 2, "organism_detail": 2, "food_detail": 2,
	"bubbles": true, "suspension": true, "rays": true, "ripples": true,
	"vignette": true, "water_texture": true, "glass": true, "animations": true,
	"msaa": true, "hud_scale": 100, "panel_opacity": 96, "show_fps": false,
	"controls_hint": true, "trajectory": true, "selection_glow": true
}
const QUALITY_KEYS := [
	"organism_detail", "food_detail", "bubbles", "suspension", "rays",
	"ripples", "vignette", "water_texture", "glass", "animations", "msaa"
]
var options := DEFAULTS.duplicate()


func _ready() -> void:
	TranslationServer.add_translation(preload("res://assets/localization/en.po"))
	TranslationServer.add_translation(preload("res://assets/localization/ru.po"))
	load_settings()
	apply_settings(true)


func quality_options(level: int, draft: Dictionary) -> void:
	draft.preset = level
	if level == 3:
		return
	for key in QUALITY_KEYS:
		draft[key] = DEFAULTS[key]
	draft.organism_detail = level
	draft.food_detail = level
	if level < 2:
		for key in ["suspension", "ripples", "msaa"]:
			draft[key] = false
	if level == 0:
		for key in ["bubbles", "rays", "vignette", "water_texture", "glass", "animations"]:
			draft[key] = false


func available_resolutions() -> Array[Vector2i]:
	if DisplayServer.get_name() == "headless":
		return RESOLUTIONS.duplicate()
	var available: Array[Vector2i] = []
	var desktop := DisplayServer.screen_get_usable_rect(get_window().current_screen).size
	for candidate in RESOLUTIONS:
		if candidate.x <= desktop.x and candidate.y <= desktop.y:
			available.append(candidate)
	if available.is_empty():
		available.append(desktop)
	return available


func apply_settings(change_screen: bool = false) -> void:
	TranslationServer.set_locale(options.language)
	Engine.max_fps = options.fps_limit
	var window := get_window()
	window.msaa_2d = Viewport.MSAA_4X if options.msaa else Viewport.MSAA_DISABLED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if options.vsync else DisplayServer.VSYNC_DISABLED)
		if change_screen:
			window.mode = Window.MODE_FULLSCREEN if options.mode == 1 else Window.MODE_WINDOWED
			if options.mode != 1:
				var bounds := DisplayServer.screen_get_usable_rect(window.current_screen)
				window.borderless = options.mode == 2
				window.size = bounds.size if window.borderless else options.resolution
				window.position = bounds.position + (bounds.size - window.size) / 2
	settings_changed.emit()


func commit(new_values: Dictionary, change_screen: bool = false) -> void:
	options = validated(new_values)
	apply_settings(change_screen)


func validated(source: Dictionary) -> Dictionary:
	var result := DEFAULTS.duplicate()
	for key in DEFAULTS:
		var candidate: Variant = source.get(key, DEFAULTS[key])
		if typeof(candidate) == typeof(DEFAULTS[key]):
			result[key] = candidate
	if result.language not in ["ru", "en"]:
		result.language = "ru"
	if result.fps_limit not in FPS_LIMITS:
		result.fps_limit = 0
	var available := available_resolutions()
	if result.resolution not in available:
		result.resolution = DEFAULTS.resolution if DEFAULTS.resolution in available else available.front()
	result.mode = clampi(result.mode, 0, 2)
	result.preset = clampi(result.preset, 0, 3)
	result.organism_detail = clampi(result.organism_detail, 0, 2)
	result.food_detail = clampi(result.food_detail, 0, 2)
	result.hud_scale = clampi(result.hud_scale, 80, 125)
	result.panel_opacity = clampi(result.panel_opacity, 65, 100)
	return result


func save_settings(path: String = SAVE_PATH) -> Error:
	var config := ConfigFile.new()
	for key in options:
		config.set_value("settings", key, options[key])
	var result := config.save(path)
	if result != OK:
		push_warning("Could not save settings: %s" % error_string(result))
	return result


func load_settings(path: String = SAVE_PATH) -> void:
	var config := ConfigFile.new()
	var stored := DEFAULTS.duplicate()
	if config.load(path) == OK:
		stored.mode = 1 if config.get_value("display", "fullscreen", false) else 0
		stored.resolution = config.get_value("display", "resolution", stored.resolution)
		stored.language = config.get_value("display", "language", stored.language)
		for key in DEFAULTS:
			stored[key] = config.get_value("settings", key, stored[key])
	options = validated(stored)