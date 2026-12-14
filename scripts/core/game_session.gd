extends Node

const WorldConfigRules := preload("res://scripts/core/world_configuration.gd")
const DEMO_SEED := 52

var species_name: String = ""
var initial_genome: OrganismGenome
var world_seed: int = 0
var demo_seed_selected := false
var session_active: bool = false
# Empty configuration preserves legacy/test callers and exported scene counts.
var world_configuration: Dictionary = {}


func start_new_session(
	new_species_name: String,
	genome: OrganismGenome,
	requested_seed: int = -1,
	configuration: Dictionary = {}
) -> bool:
	if genome == null or not genome.is_creator_complete():
		return false
	if new_species_name.strip_edges().is_empty():
		return false
	if not configuration.is_empty() and not WorldConfigRules.is_valid(configuration):
		return false
	var next_seed: int = int(configuration.seed) if not configuration.is_empty() else (requested_seed if requested_seed >= 0 else randi())
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			var argument_seed := argument.trim_prefix("--seed=")
			if argument_seed.is_valid_int():
				var parsed := int(argument_seed)
				if configuration.is_empty() or (parsed >= 0 and parsed <= 2147483647):
					next_seed = parsed
	species_name = new_species_name.strip_edges()
	initial_genome = genome.duplicate(true) as OrganismGenome
	world_seed = next_seed
	world_configuration = configuration.duplicate(true)
	if not world_configuration.is_empty():
		world_configuration.seed = world_seed
	session_active = true
	return true


func clear_session() -> void:
	species_name = ""
	initial_genome = null
	world_seed = 0
	demo_seed_selected = false
	world_configuration.clear()
	session_active = false
