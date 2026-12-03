extends Node2D

const CREATOR_PATH := "res://scenes/menus/organism_creator.tscn"

@onready var debug_label: Label = $Interface/DebugLabel


func _ready() -> void:
	if not GameSession.session_active:
		get_tree().call_deferred(
			"change_scene_to_file",
			CREATOR_PATH
		)
		return

	show_session_information()


func show_session_information() -> void:
	var lines := PackedStringArray()

	lines.append("EVOLUTION")
	lines.append("Simulation initialized")
	lines.append("")
	lines.append("Species: " + GameSession.species_name)
	lines.append("Seed: " + str(GameSession.world_seed))
	lines.append("")
	lines.append("Initial genome:")

	var traits := GameSession.initial_genome.get_traits()

	for trait_id in traits:
		lines.append(
			str(trait_id) + ": " + str(traits[trait_id])
		)

	debug_label.text = "\n".join(lines)
