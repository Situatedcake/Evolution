extends Node

var species_name: String = ""
var initial_genome: OrganismGenome
var world_seed: int = 0
var demo_seed_selected := false
const DEMO_SEED := 52

var session_active: bool = false


func start_new_session(
	new_species_name: String,
	genome: OrganismGenome,
	requested_seed: int = -1
) -> bool:

	if genome == null:
		return false

	if not genome.is_creator_complete():
		return false

	if new_species_name.strip_edges().is_empty():
		return false

	species_name = new_species_name.strip_edges()

	initial_genome = genome.duplicate(true) as OrganismGenome

	world_seed = requested_seed if requested_seed >= 0 else randi()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			var argument_seed := argument.trim_prefix("--seed=")
			if argument_seed.is_valid_int():
				world_seed = int(argument_seed)

	session_active = true

	return true


func clear_session() -> void:
	species_name = ""
	initial_genome = null
	world_seed = 0
	demo_seed_selected = false
	session_active = false	
