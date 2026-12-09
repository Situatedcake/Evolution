
extends Control

@onready var game_identity: Control = $GameIdentity
@onready var time_controls: Control = $TimeControls
@onready var population_stats: Control = $PopulationStats


func _ready() -> void:
	play_intro()


func play_intro() -> void:
	var panels: Array[Control] = [
		game_identity,
		time_controls,
		population_stats
	]

	for i in range(panels.size()):
		var panel: Control = panels[i]

		var original_position: Vector2 = panel.position

		panel.position.y -= 12.0
		panel.modulate.a = 0.0

		var tween: Tween = create_tween()

		tween.set_parallel(true)
		tween.set_trans(Tween.TRANS_CUBIC)
		tween.set_ease(Tween.EASE_OUT)

		tween.tween_property(
			panel,
			"position",
			original_position,
			0.35
		).set_delay(i * 0.06)

		tween.tween_property(
			panel,
			"modulate:a",
			1.0,
			0.35
		).set_delay(i * 0.06)
