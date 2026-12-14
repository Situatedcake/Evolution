class_name GenomeVisualController
extends Node2D

@export_group("Transitions")
@export var transition_duration: float = 0.35
@export_group("Cell Size")
@export var min_cell_scale: float = 1.2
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

@onready var visual = $AmoebaVisual
@onready var organelles = $AmoebaVisual/Organelles
var genome: OrganismGenome
var transition_tween: Tween


func _ready() -> void:
	visual.show()
	visual.process_mode = Node.PROCESS_MODE_INHERIT
	visual.detailed_membrane = true
	visual.detailed_cytoplasm = true
	visual.detailed_structures = true
	organelles.detailed_nucleus = true
	organelles.detailed_mitochondria = true
	organelles.detailed_vacuoles = true
	organelles.detailed_structures = true
	GameSettings.settings_changed.connect(update_visual)
	get_viewport().size_changed.connect(update_preview_fit)
	visual.update_shape()
	organelles.queue_redraw()
	update_preview_fit()


func set_genome(new_genome: OrganismGenome) -> void:
	if genome != null and genome.changed.is_connected(update_visual):
		genome.changed.disconnect(update_visual)
	genome = new_genome
	if genome == null:
		return
	genome.changed.connect(update_visual)
	update_visual()


func normalize_trait(trait_id: String) -> float:
	return clampf(inverse_lerp(1.0, 10.0, float(genome.get_trait(trait_id))), 0.0, 1.0)


func update_visual() -> void:
	if genome == null or not is_node_ready():
		return
	visual.set_visual_genome(genome)
	var target_scale := lerpf(min_cell_scale, max_cell_scale, normalize_trait("size"))
	var targets := {
		"scale": Vector2(genome.body_aspect_ratio, 1.0) * target_scale,
		"membrane_width": lerpf(min_membrane_width, max_membrane_width, normalize_trait("membrane_strength")),
		"deformation": lerpf(min_deformation, max_deformation, normalize_trait("plasticity")),
		"pseudopodia_length": lerpf(min_pseudopodia_length, max_pseudopodia_length, normalize_trait("plasticity")),
		"pseudopodia_speed": lerpf(min_pseudopodia_speed, max_pseudopodia_speed, normalize_trait("mobility"))
	}
	if transition_tween != null:
		transition_tween.kill()
		transition_tween = null
	var animated: bool = GameSettings.options.animations
	visual.set_process(animated)
	organelles.set_process(animated)
	if animated:
		transition_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		for property in targets:
			transition_tween.tween_property(visual, NodePath(property), targets[property], transition_duration)
	else:
		for property in targets:
			visual.set(property, targets[property])
		visual.update_shape()
	update_organelles()
	if not animated:
		organelles.update_organelle_visibility(organelles.mitochondria, organelles.target_mitochondria_count, 10.0)
		organelles.update_organelle_visibility(organelles.vacuoles, organelles.target_vacuole_count, 10.0)
		organelles.queue_redraw()
	update_preview_fit()


func update_organelles() -> void:
	var mitochondria_count := roundi(lerpf(float(min_mitochondria), float(max_mitochondria), normalize_trait("metabolism")))
	var vacuole_count := roundi(lerpf(float(min_vacuoles), float(max_vacuoles), normalize_trait("feeding_efficiency")))
	organelles.set_organelle_counts(mitochondria_count, vacuole_count)


func update_preview_fit() -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return
	var camera := get_viewport().get_camera_2d()
	var camera_zoom := camera.zoom if camera != null else Vector2.ONE
	var available := viewport_size / camera_zoom * 0.46
	var pseudo := genome.get_structure_level("pseudopodia") if genome != null else 1
	var flagella := genome.get_structure_level("flagella") if genome != null else 0
	var cilia := genome.get_structure_level("cilia") if genome != null else 0
	var shell := genome.get_structure_level("protective_shell") if genome != null else 0
	var aspect := genome.body_aspect_ratio if genome != null else 1.0
	# Conservative maximum reach, independent of the current numerical size gene.
	var body_radius := float(visual.radius) + max_deformation + max_membrane_width * 0.5
	var extension := max_pseudopodia_length * (0.75 + 0.15 * float(pseudo)) if pseudo > 0 else 0.0
	var rim := (2.0 + float(shell) * 0.85 if shell > 0 else 0.0) + (3.5 + float(cilia) * 1.1 if cilia > 0 else 0.0)
	var tail := 22.0 + float(flagella) * 8.0 if flagella > 0 else 0.0
	var x_reach := (body_radius + maxf(extension + rim, tail + 2.0)) * max_cell_scale * aspect
	var y_reach := (body_radius + extension + rim) * max_cell_scale
	var fit := minf(1.0, minf(available.x / maxf(x_reach, 1.0), available.y / maxf(y_reach, 1.0)))
	scale = Vector2.ONE * fit
