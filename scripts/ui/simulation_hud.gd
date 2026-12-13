class_name SimulationHUD
extends CanvasLayer

@onready var species: Label = %Species
@onready var clock: Label = %Clock
@onready var living: Label = %LivingValue
@onready var births: Label = %BirthsValue
@onready var deaths: Label = %DeathsValue
@onready var subject: Label = %Subject
@onready var detail: Label = %Detail
@onready var meters: VBoxContainer = %Meters
@onready var first_label: Label = %FirstLabel
@onready var second_label: Label = %SecondLabel
@onready var first_meter: ProgressBar = %FirstMeter
@onready var second_meter: ProgressBar = %SecondMeter
@onready var pause_button: Button = %Pause
@onready var speed_button: Button = %Speed
@onready var menu_button: Button = %Menu
@onready var population_card = \
	$TopBar/PopulationStats/Population

@onready var species_card = \
	$TopBar/PopulationStats/ActiveSpecies

@onready var births_card = \
	$TopBar/PopulationStats/Births

@onready var deaths_card = \
	$TopBar/PopulationStats/Deaths

@onready var clock_label: Label = \
	$TopBar/ClockPanel/ClockLabel



func show_population(
	name_text: String,
	manager: SimulationManager
) -> void:
	var population_count: int = manager.organisms.size()

	# Update the new HUD.
	population_card.set_value(str(population_count))
	births_card.set_value(str(manager.births))
	deaths_card.set_value(str(manager.deaths))

	var active_species := {}
	for organism: Organism in manager.organisms.values():
		active_species[organism.state.species_id] = true
	species_card.set_value(str(active_species.size()))

	# Keep the legacy HUD synchronized temporarily.
	species.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	species.text = name_text
	species.tooltip_text = name_text

	var seconds := floori(manager.simulation_time)

	@warning_ignore("integer_division")
	clock.text = "%02d:%02d" % [
		seconds / 60,
		seconds % 60
	]
	@warning_ignore("integer_division")
	var hours: int = seconds / 3600

	@warning_ignore("integer_division")
	var minutes: int = (seconds % 3600) / 60

	var remaining_seconds: int = seconds % 60

	clock_label.text = "%02d:%02d:%02d" % [
	hours,
	minutes,
	remaining_seconds
]

	living.text = str(population_count)
	births.text = str(manager.births)
	deaths.text = str(manager.deaths)



func show_cell(cell: Organism, dividing: bool) -> void:
	subject.text = tr("Cell %d   ·   Gen %d") % [cell.state.organism_id, cell.state.generation]
	var action := tr("action.DIVIDE") if dividing else tr("action." + OrganismState.Action.keys()[cell.state.action])
	detail.text = tr("%s   ·   Cold %d%%   Heat %d%%   Chemical %d%%") % [action,
		roundi(cell.phenotype.cold_adaptation * 100), roundi(cell.phenotype.heat_adaptation * 100),
		roundi(cell.phenotype.chemical_adaptation * 100)]
	show_meters(tr("Energy   %.1f / %.0f") % [cell.state.energy, cell.stats.max_energy], cell.state.energy / cell.stats.max_energy,
		tr("Health   %.1f / %.0f") % [cell.state.health, cell.stats.max_health], cell.state.health / cell.stats.max_health)


func show_water(sample: Dictionary) -> void:
	subject.text = "Water sample"
	detail.text = "%.1f °C   ·   Toxicity %d%%" % [sample.temperature, roundi(sample.toxicity * 100)]
	show_meters(tr("Food   %.1f / %.1f") % [sample.food, sample.capacity], sample.food / maxf(sample.capacity, 0.001),
		tr("Light   %d%%") % roundi(sample.light * 100), sample.light)


func show_navigation() -> void:
	subject.text = "Click a cell or water to inspect"
	detail.text = "WASD or arrows to pan   ·   Scroll to zoom"
	meters.hide()


func show_meters(first: String, first_ratio: float, second: String, second_ratio: float) -> void:
	meters.show()
	first_label.text = first
	first_meter.value = first_ratio
	second_label.text = second
	second_meter.value = second_ratio
