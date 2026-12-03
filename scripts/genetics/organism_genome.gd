
class_name OrganismGenome
extends Resource


const MIN_TRAIT: int = 1
const MAX_TRAIT: int = 10
const POINT_BUDGET: int = 30


@export_group("Physical Traits")

@export_range(1, 10, 1)
var thermotolerance: int = 1

@export_range(1, 10, 1)
var mobility: int = 1

@export_range(1, 10, 1)
var size: int = 1

@export_range(1, 10, 1)
var membrane_strength: int = 1

@export_range(1, 10, 1)
var plasticity: int = 1


@export_group("Biological Traits")

@export_range(1, 10, 1)
var metabolism: int = 1

@export_range(1, 10, 1)
var division_rate: int = 1

@export_range(1, 10, 1)
var feeding_efficiency: int = 1

@export_range(1, 10, 1)
var chemical_resistance: int = 1

@export_range(1, 10, 1)
var sensitivity: int = 1

@export_group("Structural Genes")

@export var structures: Dictionary = (
	StructureCatalog.create_default_structures()
)

@export_group("Morphological Genes")

@export var pigmentation: Color = Color("#729C76")

@export_range(0.5, 2.0, 0.01)
var body_aspect_ratio: float = 1.0

func get_total_points() -> int:
	return (
		thermotolerance
		+ mobility
		+ size
		+ membrane_strength
		+ plasticity
		+ metabolism
		+ division_rate
		+ feeding_efficiency
		+ chemical_resistance
		+ sensitivity
	)


func get_available_points() -> int:
	return POINT_BUDGET - get_total_points()


func get_traits() -> Dictionary:
	return {
		"thermotolerance": thermotolerance,
		"mobility": mobility,
		"size": size,
		"membrane_strength": membrane_strength,
		"plasticity": plasticity,
		"metabolism": metabolism,
		"division_rate": division_rate,
		"feeding_efficiency": feeding_efficiency,
		"chemical_resistance": chemical_resistance,
		"sensitivity": sensitivity
	}


func is_valid() -> bool:
	for value in get_traits().values():
		if value < MIN_TRAIT or value > MAX_TRAIT:
			return false

	for structure_id in structures:
		if not StructureCatalog.has_structure(structure_id):
			return false

	for structure_id in StructureCatalog.IDS:
		if not structures.has(structure_id):
			return false

		if typeof(structures[structure_id]) != TYPE_INT:
			return false

		var level := get_structure_level(structure_id)

		if level < StructureCatalog.MIN_LEVEL:
			return false

		if level > StructureCatalog.MAX_LEVEL:
			return false

	if not is_finite(body_aspect_ratio):
		return false

	if body_aspect_ratio < 0.5 or body_aspect_ratio > 2.0:
		return false

	return true


func is_valid_for_creator() -> bool:
	return (
		is_valid()
		and get_total_points() <= POINT_BUDGET
	)

func has_trait(trait_id: String) -> bool:
	return TraitCatalog.DATA.has(trait_id)


func get_trait(trait_id: String) -> int:
	if not has_trait(trait_id):
		push_error("Unknown trait: " + trait_id)
		return MIN_TRAIT

	return int(get(trait_id))


func try_change_creator_trait(
	trait_id: String,
	amount: int
) -> bool:
	if not has_trait(trait_id):
		return false

	var current_value := get_trait(trait_id)
	var new_value := current_value + amount

	if new_value < MIN_TRAIT:
		return false

	if new_value > MAX_TRAIT:
		return false

	if get_total_points() + amount > POINT_BUDGET:
		return false

	set(trait_id, new_value)

	emit_changed()

	return true


func reset_traits() -> void:
	for trait_id in get_traits().keys():
		set(trait_id, MIN_TRAIT)

	emit_changed()


func is_creator_complete() -> bool:
	return (
		is_valid()
		and get_total_points() == POINT_BUDGET
	)
	
func set_trait_value(
	trait_id: String,
	new_value: int
) -> bool:

	if not has_trait(trait_id):
		return false

	if new_value < MIN_TRAIT:
		return false

	if new_value > MAX_TRAIT:
		return false

	if get_trait(trait_id) == new_value:
		return true

	set(trait_id, new_value)

	emit_changed()

	return true

func clone() -> OrganismGenome:
	return duplicate(true) as OrganismGenome
	
func get_structure_level(
	structure_id: String
) -> int:

	return int(structures.get(structure_id, 0))


func has_structure(structure_id: String) -> bool:
	return get_structure_level(structure_id) > 0


func set_structure_level(
	structure_id: String,
	new_level: int
) -> bool:

	if not StructureCatalog.has_structure(structure_id):
		return false

	if new_level < StructureCatalog.MIN_LEVEL:
		return false

	if new_level > StructureCatalog.MAX_LEVEL:
		return false

	if get_structure_level(structure_id) == new_level:
		return true

	structures[structure_id] = new_level

	emit_changed()

	return true


func get_structures() -> Dictionary:
	return structures.duplicate(true)


func get_active_structures() -> Array[String]:
	var active: Array[String] = []

	for structure_id in StructureCatalog.IDS:
		if has_structure(structure_id):
			active.append(structure_id)

	return active
