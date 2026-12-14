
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

const Glass := preload("res://scripts/ui/glass_panel.gd")
const SETTINGS_SCENE := preload("res://scenes/menus/settings_menu.tscn")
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

var structure_summary: HFlowContainer
var structure_labels: Dictionary
var settings_overlay: Control

var selected_trait: String = "thermotolerance"


func _ready() -> void:
	species_name.text = tr("Species 001")
	create_trait_rows()
	connect_signals()
	_style_creator()
	_layout_creator()
	GameSettings.settings_changed.connect(update_interface)

	update_interface()
	show_trait_description(selected_trait)
	organism_preview.set_genome(genome)


func _style_creator() -> void:
	var footer := $MainMargin/Layout/Footer
	var settings := Button.new()
	settings.add_theme_font_size_override("font_size", 22)
	settings.text = "Settings"
	settings.pressed.connect(func():
		if not is_instance_valid(settings_overlay):
			settings_overlay = SETTINGS_SCENE.instantiate()
			add_child(settings_overlay))
	footer.add_child(settings)
	var description := $MainMargin/Layout/TraitDescription/Margin/Content
	var heading := Label.new()
	heading.text = "Structure genes (read-only)"
	heading.add_theme_font_size_override("font_size", 21)
	heading.add_theme_color_override("font_color", Color("#A49AE0"))
	description.add_child(heading)
	structure_summary = HFlowContainer.new()
	structure_summary.add_theme_constant_override("h_separation", 13)
	description.add_child(structure_summary)
	for id: String in StructureCatalog.IDS:
		var chip := Label.new()
		chip.add_theme_font_size_override("font_size", 14)
		chip.add_theme_color_override("font_color", Color("#A49AE0"))
		structure_summary.add_child(chip)
		structure_labels[id] = chip



func _layout_creator() -> void:
	var layout := $MainMargin/Layout
	var body := layout.get_node("EditorBody") as HBoxContainer
	var preview := body.get_node("PreviewContainer") as PanelContainer
	var preview_view := preview.get_node("PreviewViewportContainer") as SubViewportContainer

	# ========================================
	# ORGANISM PREVIEW
	# ========================================

	var center := VBoxContainer.new()
	center.add_theme_constant_override("separation", 12)

	preview.add_child(center)
	preview_view.reparent(center, false)
	preview_view.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var heading := Label.new()
	heading.text = "Organism preview"
	heading.add_theme_font_size_override("font_size", 22)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	center.add_child(heading)
	center.move_child(heading, 0)

	species_name.reparent(center, false)
	species_name.custom_minimum_size = Vector2(0, 42)
	species_name.add_theme_font_size_override("font_size", 22)

	# ========================================
	# HEADER
	# ========================================

	layout.get_node("Header/NameCenter").hide()

	layout.get_node("Header/TitleGroup/Title").add_theme_font_size_override(
		"font_size", 29
	)

	points_value.add_theme_font_size_override("font_size", 28)

	# ========================================
	# MAIN LAYOUT
	# ========================================

	for edge in ["left", "right", "top", "bottom"]:
		$MainMargin.add_theme_constant_override(
			"margin_" + edge, 32
		)

	layout.add_theme_constant_override("separation", 16)
	body.add_theme_constant_override("separation", 24)

	preview.custom_minimum_size = Vector2(0, 140)
	preview.size_flags_stretch_ratio = 4

	# ========================================
	# TRAIT COLUMNS
	# ========================================

	for column: VBoxContainer in [physical_traits, biological_traits]:
		var place := column.get_index()

		var card := PanelContainer.new()

		body.add_child(card)
		body.move_child(card, place)

		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_stretch_ratio = 3

		card.add_theme_stylebox_override(
			"panel", StyleBoxEmpty.new()
		)

		var inset := MarginContainer.new()

		for edge in ["left", "right", "top", "bottom"]:
			inset.add_theme_constant_override(
				"margin_" + edge, 12
			)

		card.add_child(inset)

		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 16)

		inset.add_child(stack)

		var title := column.get_node("Title") as Label

		title.reparent(stack, false)
		title.add_theme_font_size_override("font_size", 22)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		# Scrollable trait list

		var scroll := ScrollContainer.new()

		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE

		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

		stack.add_child(scroll)

		var scroll_inset := MarginContainer.new()

		scroll_inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		scroll_inset.add_theme_constant_override(
			"margin_right", 8
		)

		scroll.add_child(scroll_inset)

		column.reparent(scroll_inset, false)

		column.custom_minimum_size = Vector2.ZERO
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		column.add_theme_constant_override(
			"separation", 18
		)

	# ========================================
	# TRAIT ROWS
	# ========================================

	for row: TraitRow in trait_rows.values():
		row.custom_minimum_size = Vector2(0, 72)

		row.add_theme_constant_override(
			"separation", 6
		)

		var caption := row.get_node("Header/TraitName") as Label

		caption.add_theme_font_size_override(
			"font_size", 23
		)

		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		var value := row.get_node("Header/TraitValue") as Label

		value.add_theme_font_size_override(
			"font_size", 21
		)

		for path in [
			"Controls/DecreaseButton",
			"Controls/IncreaseButton"
		]:
			var button: Button = row.get_node(path)

			button.custom_minimum_size = Vector2(34, 32)

			button.add_theme_font_size_override(
				"font_size", 25
			)

		row.get_node("Controls").add_theme_constant_override(
			"separation", 7
		)

	# ========================================
	# TRAIT DESCRIPTION
	# ========================================

	description_title.add_theme_font_size_override(
		"font_size", 22
	)

	description_text.add_theme_font_size_override(
		"font_size", 20
	)

	# ========================================
	# FOOTER BUTTONS
	# ========================================

	for action in layout.get_node("Footer").get_children():
		if action is Button:
			action.custom_minimum_size = Vector2(0, 44)

			action.add_theme_font_size_override(
				"font_size", 22
			)

			action.size_flags_horizontal = Control.SIZE_EXPAND_FILL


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
	$MainMargin/Layout/Footer/DemoGenomeButton.pressed.connect(
		apply_demo_genome_preset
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

	for id: String in structure_labels:
		var chip: Label = structure_labels[id]
		chip.text = "%s · %d" % [tr(StructureCatalog.get_display_name(id)), genome.get_structure_level(id)]
		chip.tooltip_text = tr(StructureCatalog.get_description(id))
	update_start_button()


func update_start_button() -> void:
	var valid_name := (
		not species_name.text.strip_edges().is_empty()
	)

	start_button.tooltip_text = "Spend all available points and enter a name to start."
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
	GameSession.demo_seed_selected = false

	genome.try_change_creator_trait(
		trait_id,
		amount
	)


func _on_species_name_changed(
	_new_text: String
) -> void:
	update_start_button()


func _on_reset_pressed() -> void:
	GameSession.demo_seed_selected = false
	genome.reset_traits()
	for structure_id: String in StructureCatalog.IDS:
		genome.set_structure_level(structure_id, StructureCatalog.create_default_structures()[structure_id])

	species_name.text = tr("Species 001")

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
	if new_species_name.is_empty() or has_node("WorldConfiguration"):
		return
	var overlay := preload("res://scripts/ui/world_configuration_menu.gd").new()
	overlay.name = "WorldConfiguration"
	overlay.initial_demo = GameSession.demo_seed_selected
	var editor_layout := $MainMargin
	overlay.canceled.connect(func():
		editor_layout.show()
		start_button.grab_focus())
	overlay.confirmed.connect(func(config: Dictionary):
		if not GameSession.start_new_session(new_species_name, genome, int(config.seed), config):
			push_error("Failed to initialize configured simulation session")
			overlay.queue_free()
			editor_layout.show()
			return
		var result := get_tree().change_scene_to_file(SIMULATION_PATH)
		if result != OK:
			GameSession.clear_session()
			push_error("Failed to open simulation: %s" % error_string(result))
			overlay.queue_free()
			editor_layout.show())
	editor_layout.hide()
	add_child(overlay)


func apply_demo_genome_preset() -> void:
	var preset := {
		"thermotolerance": 2, "mobility": 5, "size": 2,
		"membrane_strength": 2, "plasticity": 2, "metabolism": 2,
		"division_rate": 3, "feeding_efficiency": 6,
		"chemical_resistance": 2, "sensitivity": 4
	}
	for trait_id: String in preset:
		genome.set_trait_value(trait_id, preset[trait_id])
	for structure_id: String in StructureCatalog.IDS:
		genome.set_structure_level(structure_id, 3 if structure_id == "pseudopodia" else 0)
	species_name.text = tr("Demo lineage")
	GameSession.demo_seed_selected = true
	selected_trait = "feeding_efficiency"
	show_trait_description(selected_trait)
	update_interface()
	organism_preview.set_genome(genome)
