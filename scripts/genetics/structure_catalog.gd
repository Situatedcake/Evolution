class_name StructureCatalog
extends RefCounted


const MIN_LEVEL: int = 0
const MAX_LEVEL: int = 5


const PSEUDOPODIA: String = "pseudopodia"
const FLAGELLA: String = "flagella"
const CILIA: String = "cilia"
const PROTECTIVE_SHELL: String = "protective_shell"
const PHOTORECEPTOR: String = "photoreceptor"
const CHLOROPLASTS: String = "chloroplasts"


const IDS: Array[String] = [
	PSEUDOPODIA,
	FLAGELLA,
	CILIA,
	PROTECTIVE_SHELL,
	PHOTORECEPTOR,
	CHLOROPLASTS
]


const DATA: Dictionary = {
	PSEUDOPODIA: {
		"name": "Pseudopodia",
		"description": "Movement and food capture.",
		"initial_level": 1
	},

	FLAGELLA: {
		"name": "Flagella",
		"description": "Increases movement speed.",
		"initial_level": 0
	},

	CILIA: {
		"name": "Cilia",
		"description": "Improves maneuverability and feeding.",
		"initial_level": 0
	},

	PROTECTIVE_SHELL: {
		"name": "Protective shell",
		"description": "Provides additional protection.",
		"initial_level": 0
	},

	PHOTORECEPTOR: {
		"name": "Photoreceptor",
		"description": "Enables light detection.",
		"initial_level": 0
	},

	CHLOROPLASTS: {
		"name": "Chloroplasts",
		"description": "Enables photosynthesis.",
		"initial_level": 0
	}
}


static func has_structure(structure_id: String) -> bool:
	return DATA.has(structure_id)


static func get_display_name(
	structure_id: String
) -> String:

	if not has_structure(structure_id):
		return structure_id

	return str(DATA[structure_id]["name"])


static func get_description(
	structure_id: String
) -> String:

	if not has_structure(structure_id):
		return ""

	return str(DATA[structure_id]["description"])


static func create_default_structures() -> Dictionary:
	var structures: Dictionary = {}

	for structure_id in IDS:
		structures[structure_id] = int(
			DATA[structure_id]["initial_level"]
		)

	return structures
