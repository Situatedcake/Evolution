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


func show_population(name_text: String, manager: SimulationManager) -> void:
	species.text = name_text
	species.tooltip_text = name_text
	var seconds := floori(manager.simulation_time)
	@warning_ignore("integer_division")
	clock.text = "%02d:%02d" % [seconds / 60, seconds % 60]
	living.text = str(manager.organisms.size())
	births.text = str(manager.births)
	deaths.text = str(manager.deaths)


func show_cell(cell: Organism, dividing: bool) -> void:
	subject.text = "Cell %d   ·   Gen %d" % [cell.state.organism_id, cell.state.generation]
	var action := "Dividing" if dividing else String(OrganismState.Action.keys()[cell.state.action]).capitalize()
	detail.text = "%s   ·   Cold %d%%   Heat %d%%   Chemical %d%%" % [action,
		roundi(cell.phenotype.cold_adaptation * 100), roundi(cell.phenotype.heat_adaptation * 100),
		roundi(cell.phenotype.chemical_adaptation * 100)]
	detail.tooltip_text = "Target %s · Speed %.1f · Food memories %d · Travel and basal cost %.1f" % [cell.behavior.target_source, cell.state.speed, cell.behavior.sensors.memory.food.size(), cell.spent_energy]
	show_meters("Energy   %.1f / %.0f" % [cell.state.energy, cell.stats.max_energy], cell.state.energy / cell.stats.max_energy,
		"Health   %.1f / %.0f" % [cell.state.health, cell.stats.max_health], cell.state.health / cell.stats.max_health)


func show_water(sample: Dictionary) -> void:
	subject.text = "Water sample"
	var amounts: Dictionary = sample.get("food_amounts", {})
	detail.text = "%.1f °C · Tox %d%% · Bact %.1f · Algae %.1f · Rich %.1f · Detritus %.1f" % [
		sample.temperature, roundi(sample.toxicity * 100),
		amounts.get(FoodCatalog.BACTERIOPLANKTON, 0.0), amounts.get(FoodCatalog.MICROALGAE, 0.0),
		amounts.get(FoodCatalog.RICH_ORGANIC_MATTER, 0.0), amounts.get(FoodCatalog.DETRITUS, 0.0)]
	var capacities: Dictionary = sample.get("food_capacities", {})
	var bacteria_capacity: float = capacities.get(FoodCatalog.BACTERIOPLANKTON, 0.0)
	show_meters("Bacterioplankton   %.1f / %.1f" % [amounts.get(FoodCatalog.BACTERIOPLANKTON, 0.0), bacteria_capacity],
		amounts.get(FoodCatalog.BACTERIOPLANKTON, 0.0) / maxf(bacteria_capacity, 0.001),
		"Light   %d%%" % roundi(sample.light * 100), sample.light)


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
