
extends Control

const SIMULATION_PATH : String = (
	"res://scenes/simulation/simulation.tscn"
)

const MAIN_MENU_PATH: String = (
    "res://scenes/menus/main_menu.tscn"
)

const TRAIT_ROW_SCENE: PackedScene = preload(
    "res://scenes/interface/trait_row.tscn"
)

const AVAILABLE_POINTS_COLOR := Color("#80F2DF")
const NO_POINTS_COLOR := Color("#F4FFFF")


@onready var physical_traits: VBoxContainer = (
	$MainMargin/Layout/EditorBody/PhysicalTraits
)

@onready var biological_traits: VBoxContainer = (
	$MainMargin/Layout/EditorBody/BiologicalTraits
)

@onready var points_value: Label = (
	$MainMargin/Layout/Header/PointsGroup/PointsValue
)

@onready var species_name: LineEdit = (
	$MainMargin/Layout/Header/NameCenter/SpeciesName
)

@onready var description_title: Label = (
	$MainMargin/Layout/TraitDescription/Margin/Content/TraitName
)

@onready var description_text: Label = (
	$MainMargin/Layout/TraitDescription/Margin/Content/Description
)

@onready var back_button: Button = (
	$MainMargin/Layout/Footer/BackButton
)

@onready var reset_button: Button = (
	$MainMargin/Layout/Footer/ResetButton
)

@onready var start_button: Button = (
	$MainMargin/Layout/Footer/StartButton
)

@onready var organism_preview: GenomeVisualController = (
	$MainMargin/Layout/EditorBody/PreviewContainer/PreviewViewportContainer/PreviewViewport/PreviewWorld/Organism
)


var genome: OrganismGenome = OrganismGenome.new()

var trait_rows: Dictionary = {}

var selected_trait: String = "thermotolerance"


func _ready() -> void:
	create_trait_rows()
	connect_signals()

	update_interface()
	show_trait_description(selected_trait)
	organism_preview.set_genome(genome)


func create_trait_rows() -> void:
	for trait_id in TraitCatalog.PHYSICAL:
		create_trait_row(
			trait_id,
			physical_traits
		)

	for trait_id in TraitCatalog.BIOLOGICAL:
		create_trait_row(
			trait_id,
			biological_traits
		)


func create_trait_row(
	trait_id: String,
	parent: VBoxContainer
) -> void:
	var row := TRAIT_ROW_SCENE.instantiate() as TraitRow

	row.name = trait_id

	parent.add_child(row)

	row.setup(
		trait_id,
		TraitCatalog.get_display_name(trait_id)
	)

	row.change_requested.connect(
		_on_trait_change_requested
	)

	row.trait_hovered.connect(
		show_trait_description
	)

	trait_rows[trait_id] = row


func connect_signals() -> void:
	genome.changed.connect(update_interface)

	back_button.pressed.connect(
		_on_back_pressed
	)

	reset_button.pressed.connect(
		_on_reset_pressed
	)

	start_button.pressed.connect(
		_on_start_pressed
	)

	species_name.text_changed.connect(
		_on_species_name_changed
	)


func update_interface() -> void:
	var available_points := genome.get_available_points()

	var total_available := (
		OrganismGenome.POINT_BUDGET
		- TraitCatalog.DATA.size()
		* OrganismGenome.MIN_TRAIT
	)

	points_value.text = "%d / %d" % [
		available_points,
		total_available
	]

	var points_color := AVAILABLE_POINTS_COLOR

	if available_points == 0:
		points_color = NO_POINTS_COLOR

	points_value.add_theme_color_override(
		"font_color",
		points_color
	)

	for trait_id in trait_rows.keys():
		var row: TraitRow = trait_rows[trait_id]

		row.set_value(
			genome.get_trait(trait_id),
			available_points
		)

	update_start_button()


func update_start_button() -> void:
	var valid_name := (
		not species_name.text.strip_edges().is_empty()
	)

	start_button.disabled = (
		not genome.is_creator_complete()
		or not valid_name
	)


func show_trait_description(
	trait_id: String
) -> void:
	if not genome.has_trait(trait_id):
		return

	selected_trait = trait_id

	description_title.text = (
		TraitCatalog.get_display_name(trait_id)
	)

	description_text.text = (
		TraitCatalog.get_description(trait_id)
	)


func _on_trait_change_requested(
	trait_id: String,
	amount: int
) -> void:
	show_trait_description(trait_id)

	genome.try_change_creator_trait(
		trait_id,
		amount
	)


func _on_species_name_changed(
	_new_text: String
) -> void:
	update_start_button()


func _on_reset_pressed() -> void:
	genome.reset_traits()

	species_name.text = "Species 001"

	show_trait_description("thermotolerance")

	update_interface()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(
		MAIN_MENU_PATH
	)


func _on_start_pressed() -> void:
	if not genome.is_creator_complete():
		return

	var new_species_name := species_name.text.strip_edges()

	if new_species_name.is_empty():
		return

	var success := GameSession.start_new_session(
		new_species_name,
		genome
	)

	if not success:
		push_error("Failed to initialize simulation session")
		return

	get_tree().change_scene_to_file(SIMULATION_PATH)

	if species_name.text.strip_edges().is_empty():
		return

	print("Starting evolution...")
	print("Species: ", species_name.text.strip_edges())
	print("Genome: ", genome.get_traits())
