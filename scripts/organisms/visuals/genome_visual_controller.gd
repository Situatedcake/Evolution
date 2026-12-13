
class_name GenomeVisualController
extends Node2D


@export_group("Transitions")
@export var transition_duration: float = 0.35

@export_group("Cell Size")
@export var min_cell_scale: float = 1.8
@export var max_cell_scale: float = 2.2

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


@onready var visual = $AmoebaVisual
@onready var organelles = $AmoebaVisual/Organelles

var genome: OrganismGenome
var transition_tween: Tween




func _ready() -> void:
	visual.show()
	visual.process_mode = Node.PROCESS_MODE_INHERIT

	# Detailed cell rendering
	visual.detailed_membrane = true
	visual.detailed_cytoplasm = true
	organelles.detailed_nucleus = true

	visual.update_shape()
	organelles.queue_redraw()

	GameSettings.settings_changed.connect(update_visual)
	get_viewport().size_changed.connect(update_preview_fit)

	update_preview_fit()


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
	return clampf(
		inverse_lerp(
			1.0,
			10.0,
			float(genome.get_trait(trait_id))
		),
		0.0,
		1.0
	)


func update_visual() -> void:
	if genome == null:
		return

	var size_factor := normalize_trait("size")
	var strength_factor := normalize_trait("membrane_strength")
	var plasticity_factor := normalize_trait("plasticity")
	var mobility_factor := normalize_trait("mobility")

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

	visual.pseudopodia_enabled = (
		genome.get_structure_level("pseudopodia") > 0
	)

	if transition_tween != null:
		transition_tween.kill()
		transition_tween = null

	var animated: bool = GameSettings.options.animations

	visual.set_process(animated)
	organelles.set_process(animated)

	var targets := {
		"scale": Vector2.ONE * target_scale,
		"membrane_width": target_membrane_width,
		"deformation": target_deformation,
		"pseudopodia_length": target_pseudopodia_length,
		"pseudopodia_speed": target_pseudopodia_speed
	}

	if animated:
		transition_tween = create_tween()
		transition_tween.set_parallel(true)
		transition_tween.set_trans(Tween.TRANS_CUBIC)
		transition_tween.set_ease(Tween.EASE_OUT)

		for property in targets:
			transition_tween.tween_property(
				visual,
				NodePath(property),
				targets[property],
				transition_duration
			)
	else:
		for property in targets:
			visual.set(property, targets[property])

		visual.update_shape()

	update_organelles()

	if not animated:
		organelles.update_organelle_visibility(
			organelles.mitochondria,
			organelles.target_mitochondria_count,
			10.0
		)

		organelles.update_organelle_visibility(
			organelles.vacuoles,
			organelles.target_vacuole_count,
			10.0
		)

		organelles.queue_redraw()

	update_preview_fit()


func update_organelles() -> void:
	var metabolism_factor := normalize_trait("metabolism")
	var feeding_factor := normalize_trait("feeding_efficiency")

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


func update_preview_fit() -> void:
	var viewport_size := get_viewport_rect().size

	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return

	var camera := get_viewport().get_camera_2d()
	var camera_zoom := Vector2.ONE

	if camera != null:
		camera_zoom = camera.zoom

	var available_radius := minf(
		viewport_size.x / camera_zoom.x,
		viewport_size.y / camera_zoom.y
	) * 0.46

	var maximum_radius := (
		float(visual.radius)
		+ max_deformation
		+ max_pseudopodia_length
		+ max_membrane_width * 0.5
	) * max_cell_scale

	var fit := minf(
		1.0,
		available_radius / maximum_radius
	)

	scale = Vector2.ONE * fit
