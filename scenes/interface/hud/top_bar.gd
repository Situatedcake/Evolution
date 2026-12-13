extends Control

@onready var game_identity: Control = $GameIdentity
@onready var time_controls: Control = $TimeControls
@onready var population_stats: Control = $PopulationStats
@onready var clock_panel: Control = $ClockPanel


func _ready() -> void:
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()
	if GameSettings.options.animations:
		play_intro()


func _apply_responsive_layout() -> void:
	var viewport_width := get_viewport_rect().size.x / _hud_scale()
	anchors_preset = Control.PRESET_TOP_WIDE
	offset_left = 0.0
	offset_right = 0.0
	offset_bottom = 180.0
	if viewport_width >= 1900.0:
		game_identity.position = Vector2(16.0, 16.0)
		game_identity.size = Vector2(580.0, 68.0)
		time_controls.position = Vector2(viewport_width - 1305.0, 26.0)
		time_controls.size = Vector2(565.0, 48.0)
		population_stats.position = Vector2(viewport_width - 726.0, 20.0)
		population_stats.size = Vector2(710.0, 60.0)
		clock_panel.position = Vector2(viewport_width * 0.5 - 68.0, 86.0)
		return
	var stats_width := minf(710.0, viewport_width - 32.0)
	game_identity.position = Vector2(16.0, 10.0)
	game_identity.size = Vector2(minf(440.0, viewport_width * 0.55), 56.0)
	clock_panel.position = Vector2(maxf(16.0, viewport_width - 152.0), 12.0)
	clock_panel.size = Vector2(136.0, 34.0)
	time_controls.position = Vector2(maxf(16.0, (viewport_width - 565.0) * 0.5), 66.0)
	time_controls.size = Vector2(minf(565.0, viewport_width - 32.0), 48.0)
	population_stats.position = Vector2(maxf(16.0, (viewport_width - stats_width) * 0.5), 122.0)
	population_stats.size = Vector2(stats_width, 54.0)


func _hud_scale() -> float:
	return float(GameSettings.options.hud_scale) / 100.0


func play_intro() -> void:
	var panels: Array[Control] = [game_identity, time_controls, population_stats]
	for i in range(panels.size()):
		var panel := panels[i]
		var original_position := panel.position
		panel.position.y -= 12.0
		panel.modulate.a = 0.0
		var tween := create_tween()
		tween.set_parallel(true)
		tween.set_trans(Tween.TRANS_CUBIC)
		tween.set_ease(Tween.EASE_OUT)
		tween.tween_property(panel, "position", original_position, 0.35).set_delay(i * 0.06)
		tween.tween_property(panel, "modulate:a", 1.0, 0.35).set_delay(i * 0.06)
