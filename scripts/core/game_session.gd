extends Node

var species_name: String = ""
var initial_genome: OrganismGenome
var world_seed: int = 0

var session_active: bool = false


func start_new_session(
	new_species_name: String,
	genome: OrganismGenome
) -> bool:

	if genome == null:
		return false

	if not genome.is_creator_complete():
		return false

	if new_species_name.strip_edges().is_empty():
		return false

	species_name = new_species_name.strip_edges()

	initial_genome = genome.duplicate(true) as OrganismGenome

	world_seed = randi()

	session_active = true

	return true


func clear_session() -> void:
	species_name = ""
	initial_genome = null
	world_seed = 0
	session_active = false	
