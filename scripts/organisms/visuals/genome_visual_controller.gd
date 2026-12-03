
class_name GenomeVisualController
extends Node2D


@export_group("Transitions")
@export var transition_duration: float = 0.35

@export_group("Cell Size")
@export var min_cell_scale: float = 0.85
@export var max_cell_scale: float = 1.65

@export_group("Membrane")
@export var min_membrane_width: float = 1.5
@export var max_membrane_width: float = 4.5

@export_group("Plasticity")
@export var min_deformation: float = 4.0
@export var max_deformation: float = 18.0

@export var min_pseudopodia_length: float = 10.0
@export var max_pseudopodia_length: float = 35.0

@export_group("Mobility")
@export var min_pseudopodia_speed: float = 0.8
@export var max_pseudopodia_speed: float = 3.2

@export_group("Organelles")
@export var min_mitochondria: int = 2
@export var max_mitochondria: int = 8

@export var min_vacuoles: int = 1
@export var max_vacuoles: int = 6


@onready var visual: Node2D = $AmoebaVisual
@onready var organelles = $AmoebaVisual/Organelles

var genome: OrganismGenome

var transition_tween: Tween


func set_genome(new_genome: OrganismGenome) -> void:
	if genome != null:
		if genome.changed.is_connected(update_visual):
			genome.changed.disconnect(update_visual)

	genome = new_genome

	if genome == null:
		return

	genome.changed.connect(update_visual)

	update_visual()


func normalize_trait(trait_id: String) -> float:
	return inverse_lerp(
		1.0,
		10.0,
		float(genome.get_trait(trait_id))
	)


func update_visual() -> void:
	if genome == null:
		return

	var size_factor := normalize_trait("size")

	var strength_factor := normalize_trait(
        "membrane_strength"
	)

	var plasticity_factor := normalize_trait(
        "plasticity"
	)

	var mobility_factor := normalize_trait(
        "mobility"
	)

	var target_scale := lerpf(
		min_cell_scale,
		max_cell_scale,
		size_factor
	)

	var target_membrane_width := lerpf(
		min_membrane_width,
		max_membrane_width,
		strength_factor
	)

	var target_deformation := lerpf(
		min_deformation,
		max_deformation,
		plasticity_factor
	)

	var target_pseudopodia_length := lerpf(
		min_pseudopodia_length,
		max_pseudopodia_length,
		plasticity_factor
	)

	var target_pseudopodia_speed := lerpf(
		min_pseudopodia_speed,
		max_pseudopodia_speed,
		mobility_factor
	)

	if transition_tween != null:
		if transition_tween.is_valid():
			transition_tween.kill()

	transition_tween = create_tween()

	transition_tween.set_parallel(true)
	transition_tween.set_trans(Tween.TRANS_CUBIC)
	transition_tween.set_ease(Tween.EASE_OUT)

	transition_tween.tween_property(
		visual,
		"scale",
		Vector2.ONE * target_scale,
		transition_duration
	)

	transition_tween.tween_property(
		visual,
		"membrane_width",
		target_membrane_width,
		transition_duration
	)

	transition_tween.tween_property(
		visual,
		"deformation",
		target_deformation,
		transition_duration
	)

	transition_tween.tween_property(
		visual,
		"pseudopodia_length",
		target_pseudopodia_length,
		transition_duration
	)

	transition_tween.tween_property(
		visual,
		"pseudopodia_speed",
		target_pseudopodia_speed,
		transition_duration
	)
	update_organelles()

func update_organelles() -> void:
	var metabolism_factor := normalize_trait("metabolism")

	var feeding_factor := normalize_trait(
		"feeding_efficiency"
	)

	var mitochondria_count := roundi(
		lerpf(
			float(min_mitochondria),
			float(max_mitochondria),
			metabolism_factor
		)
	)

	var vacuole_count := roundi(
		lerpf(
			float(min_vacuoles),
			float(max_vacuoles),
			feeding_factor
		)
	)

	organelles.set_organelle_counts(
		mitochondria_count,
		vacuole_count
	)
