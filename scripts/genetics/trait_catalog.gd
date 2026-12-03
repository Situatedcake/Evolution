
class_name TraitCatalog
extends RefCounted


const PHYSICAL: Array[String] = [
	"thermotolerance",
	"mobility",
	"size",
	"membrane_strength",
    "plasticity"
]


const BIOLOGICAL: Array[String] = [
	"metabolism",
	"division_rate",
	"feeding_efficiency",
	"chemical_resistance",
    "sensitivity"
]


const DATA: Dictionary = {
	"thermotolerance": {
		"name": "Thermotolerance",
		"description": (
            "Increases resistance to temperature stress. "
			+ "Requires additional energy for cellular maintenance."
		)
	},

	"mobility": {
		"name": "Mobility",
		"description": (
            "Increases movement speed and exploration ability. "
			+ "Increases energy consumption during movement."
		)
	},

	"size": {
		"name": "Size",
		"description": (
            "Increases cell size and potential resource storage. "
			+ "Requires more resources to grow and divide."
		)
	},

	"membrane_strength": {
		"name": "Membrane strength",
		"description": (
            "Improves resistance to physical damage. "
			+ "May reduce flexibility and increase maintenance costs."
		)
	},

	"plasticity": {
		"name": "Plasticity",
		"description": (
            "Improves the ability to change shape and form pseudopodia. "
			+ "Requires additional energy for deformation."
		)
	},

	"metabolism": {
		"name": "Metabolism",
		"description": (
            "Increases the potential rate of energy processing. "
			+ "Increases baseline energy requirements."
		)
	},

	"division_rate": {
		"name": "Division rate",
		"description": (
            "Reduces the minimum time required for cell division. "
			+ "Increases resource demands during reproduction."
		)
	},

	"feeding_efficiency": {
		"name": "Feeding efficiency",
		"description": (
            "Improves energy extraction from consumed food. "
			+ "Requires investment in digestive machinery."
		)
	},

	"chemical_resistance": {
		"name": "Chemical resistance",
		"description": (
            "Improves survival in chemically aggressive environments. "
			+ "Increases cellular maintenance costs."
		)
	},

	"sensitivity": {
		"name": "Sensitivity",
		"description": (
            "Improves detection of food, threats and environmental changes. "
			+ "Requires additional energy for sensory processes."
		)
	}
}


static func get_display_name(trait_id: String) -> String:
	if not DATA.has(trait_id):
		return trait_id

	return DATA[trait_id]["name"]


static func get_description(trait_id: String) -> String:
	if not DATA.has(trait_id):
		return ""

	return DATA[trait_id]["description"]
