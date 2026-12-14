extends PanelContainer
class_name OrganismInspector

signal close_requested
signal navigate_requested(direction: int)

const SPECIES_NAMES := {1: "Player lineage", 2: "Passive", 3: "Predator"}
const TRAIT_NAMES := {
	"thermotolerance": "Thermotolerance", "mobility": "Mobility", "size": "Size",
	"membrane_strength": "Membrane strength", "plasticity": "Plasticity",
	"metabolism": "Metabolism", "division_rate": "Division rate",
	"feeding_efficiency": "Feeding efficiency", "chemical_resistance": "Chemical resistance",
	"sensitivity": "Sensitivity"
}
const STRUCTURE_NAMES := {
	"pseudopodia": "Pseudopodia", "flagella": "Flagella", "cilia": "Cilia",
	"chloroplasts": "Chloroplasts", "photoreceptor": "Photoreceptor",
	"protective_shell": "Protective shell"
}

@onready var id_label: Label = $MarginContainer/Content/Header/OrganismNavigation/OrganismInformation/OrganismID
@onready var name_label: Label = $MarginContainer/Content/Header/OrganismNavigation/OrganismInformation/OrganismName
@onready var type_label: Label = $MarginContainer/Content/Header/OrganismNavigation/OrganismInformation/OrganismType
@onready var status_tab: Control = $MarginContainer/Content/TabContent/StatusTab
@onready var behavior_tab: Control = $MarginContainer/Content/TabContent/BehaivorTab
@onready var genome_tab: Control = $MarginContainer/Content/TabContent/GenomeTab
@onready var organism_preview: OrganismPreview = $MarginContainer/Content/Header/OrganismNavigation/OrganismPreview
var _tab_scroll: ScrollContainer
var _rate_organism_id := 0
var _rate_elapsed := 0.0
var _rate_income := 0.0
var _rate_expenditure := 0.0
@onready var energy_row = $MarginContainer/Content/TabContent/StatusTab/VitalStats/EnergyRow
@onready var health_row = $MarginContainer/Content/TabContent/StatusTab/VitalStats/HealthRow
@onready var age_row = $MarginContainer/Content/TabContent/StatusTab/VitalStats/AgeRow
@onready var generation_row = $MarginContainer/Content/TabContent/StatusTab/VitalStats/GenerationRow
@onready var species_row = $MarginContainer/Content/TabContent/StatusTab/VitalStats/SpeciesRow
@onready var action_row = $MarginContainer/Content/TabContent/StatusTab/VitalStats/ActionRow
@onready var hunger_row = $MarginContainer/Content/TabContent/StatusTab/NeedsSection/NeedsRows/HungerRow
@onready var reproduction_row = $MarginContainer/Content/TabContent/StatusTab/NeedsSection/NeedsRows/ReproductionRow
@onready var stress_row = $MarginContainer/Content/TabContent/StatusTab/NeedsSection/NeedsRows/StressRow
const STAT_ROW := preload("res://scenes/interface/hud/stat_row.tscn")
var behavior_rows: Dictionary
var gene_rows: Dictionary
var structure_rows: Dictionary
var history_sections: Dictionary
var mutation_rows: Array[Label]
var tab_transition: Tween
var history_button: Button
var history_tab: Control
var organism_id := 0


func _ready() -> void:
	$MarginContainer/Content/Header/HeaderActions/CloseButton.pressed.connect(func(): close_requested.emit())
	$MarginContainer/Content/Header/OrganismNavigation/PreviousButton.pressed.connect(func(): navigate_requested.emit(-1))
	$MarginContainer/Content/Header/OrganismNavigation/NextButton.pressed.connect(func(): navigate_requested.emit(1))
	$MarginContainer/Content/TabButtons/StatusButton.pressed.connect(func(): _show_tab(status_tab))
	$MarginContainer/Content/TabButtons/BehaviorButton.pressed.connect(func(): _show_tab(behavior_tab))
	$MarginContainer/Content/TabButtons/GenomeButton.pressed.connect(func(): _show_tab(genome_tab))
	history_button = $MarginContainer/Content/TabButtons/GenomeButton.duplicate() as Button
	history_button.name = "HistoryButton"
	history_button.text = "History"
	$MarginContainer/Content/TabButtons.add_child(history_button)
	history_button.pressed.connect(func(): _show_tab(history_tab))
	history_tab = VBoxContainer.new()
	history_tab.name = "HistoryTab"
	history_tab.visible = false
	history_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tab_content: Control = $MarginContainer/Content/TabContent
	_tab_scroll = ScrollContainer.new()
	_tab_scroll.name = "TabScroll"
	_tab_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tab_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_tab_scroll.offset_right = -8.0
	tab_content.add_child(_tab_scroll)
	for page in [status_tab, behavior_tab, genome_tab]:
		tab_content.remove_child(page)
		page.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_tab_scroll.add_child(page)
	_tab_scroll.add_child(history_tab)
	_prepare_pages()
	energy_row.stat_icon = preload("res://assets/ui/icons/energy.svg")
	energy_row.bar_color = Color("#E7CA76")
	health_row.stat_icon = preload("res://assets/ui/icons/health.svg")
	hunger_row.stat_icon = energy_row.stat_icon
	reproduction_row.stat_icon = preload("res://assets/ui/icons/births.svg")
	stress_row.stat_icon = preload("res://assets/ui/icons/deaths.svg")
	age_row.stat_icon = preload("res://assets/ui/icons/age.svg")
	generation_row.stat_icon = reproduction_row.stat_icon
	species_row.stat_icon = preload("res://assets/ui/icons/species.svg")


func _section(page: Control, title: String, tint: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#102b39d6")
	background.set_corner_radius_all(8)
	background.set_content_margin_all(9)
	panel.add_theme_stylebox_override("panel", background)
	page.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 5)
	panel.add_child(rows)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_color_override("font_color", tint)
	heading.add_theme_font_size_override("font_size", 15)
	rows.add_child(heading)
	return rows


func _label(parent: Control, caption: String = "") -> Label:
	var label := Label.new()
	label.text = caption
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("#E1F0F3"))
	parent.add_child(label)
	return label


func _prepare_pages() -> void:
	for page in [behavior_tab, genome_tab, history_tab]:
		page.add_theme_constant_override("separation", 8)
	var accent := Color("#62DFE5")
	for section: Array in [
		["Current behavior", ["Action", "Target"]],
		["Movement", ["Current speed", "Maximum speed", "Perception", "Distance"]],
		["Energy balance", ["Accumulated income", "Current income rate", "Accumulated expenditure", "Current expenditure rate", "Basal cost", "Movement cost"]],
		["Feeding", ["Food consumed", "Detritus ingested", "Photosynthesis"]],
		["Predation", ["Prey killed", "Hunting", "Predation income", "Attack cost"]]
	]:
		var color := accent
		if section[0] == "Energy balance":
			color = Color("#E7CA76")
		elif section[0] == "Predation":
			color = Color("#E38282")
		var rows := _section(behavior_tab, section[0], color)
		for title: String in section[1]:
			var row = STAT_ROW.instantiate()
			row.stat_title = title
			row.show_separator = false
			row.get_node("Content/Icon").hide()
			rows.add_child(row)
			behavior_rows[title] = row
	var genes := _section(genome_tab, "Individual genome", Color("#A49AE0"))
	var legend := _label(genes, "Founder → inherited  ·  bonus  ·  effective")
	legend.add_theme_color_override("font_color", Color("#9EB3BE"))
	for gene: String in TraitCatalog.DATA:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		genes.add_child(row)
		var caption := _label(row)
		var bar := ProgressBar.new()
		bar.max_value = 10.0
		bar.show_percentage = false
		bar.custom_minimum_size.y = 5
		var track := StyleBoxFlat.new()
		track.bg_color = Color("#081C2C")
		track.set_corner_radius_all(3)
		var fill := track.duplicate() as StyleBoxFlat
		bar.add_theme_stylebox_override("background", track)
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		gene_rows[gene] = [caption, bar, fill]
	var structures := _section(genome_tab, "Structures · founder → current", Color("#A49AE0"))
	for structure: String in StructureCatalog.IDS:
		structure_rows[structure] = _label(structures)
	for title in ["Lineage", "Lifetime activity", "Consumed resources", "Lifetime adaptations", "Recent mutations"]:
		var color := accent if title not in ["Lifetime adaptations", "Recent mutations"] else Color("#A49AE0")
		var section := _section(history_tab, title, color)
		history_sections[title] = _label(section)
		if title == "Recent mutations":
			for index in 8:
				mutation_rows.append(_label(section))


func _show_tab(selected: Control) -> void:
	if tab_transition != null:
		tab_transition.kill()
	for page in [status_tab, behavior_tab, genome_tab, history_tab]:
		page.visible = page == selected
	_tab_scroll.scroll_vertical = 0
	var buttons := $MarginContainer/Content/TabButtons
	var index := [status_tab, behavior_tab, genome_tab, history_tab].find(selected)
	var tab_buttons := buttons.get_children()
	for tab_index in tab_buttons.size():
		tab_buttons[tab_index].set_pressed_no_signal(tab_index == index)
	selected.modulate.a = 1.0
	if not GameSettings.options.animations:
		return
	selected.modulate.a = 0.35
	tab_transition = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tab_transition.tween_property(selected, "modulate:a", 1.0, 0.14)


func show_organism(cell: Organism, paused: bool = false) -> void:
	if cell == null or not cell.state.alive:
		return
	organism_id = cell.state.organism_id
	organism_preview.show_organism(cell)
	id_label.text = tr("ID %d  ·  Parent %d") % [cell.state.organism_id, cell.state.parent_id]
	name_label.text = SPECIES_NAMES.get(cell.state.species_id, tr("Group %d") % cell.state.species_id)
	type_label.text = "%s · %s" % [tr("Generation F%d") % cell.state.generation, _feeding_role(cell)]
	_update_status(cell)
	_update_behavior(cell, paused)
	_update_genome(cell)
	_update_history(cell)


func _feeding_role(cell: Organism) -> String:
	var russian := TranslationServer.get_locale().begins_with("ru")
	var hunts := cell.genome.get_structure_level("pseudopodia") >= 3
	if cell.stats.can_photosynthesize():
		if hunts:
			return "Миксотроф, может охотиться" if russian else "Mixotroph, can hunt"
		return "Миксотроф" if russian else "Mixotroph"
	if hunts:
		return "Может охотиться" if russian else "Can hunt"
	return "Гетеротроф" if russian else "Heterotroph"


static func _key_traits(cell: Organism, ru: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var h := cell.history
	var total := h.food_energy + h.photosynthesis_energy
	var stats := cell.stats
	if total >= 25.0:
		var diets := [
			[h.photosynthesis_energy, "Фототроф", "Phototroph"],
			[h.predation_energy, "Хищник", "Predator"],
			[h.food_energy_by_type.get(FoodCatalog.DETRITUS, 0.0), "Детритофаг", "Detritivore"],
			[h.food_energy_by_type.get(FoodCatalog.MICROALGAE, 0.0), "Альгофаг", "Algae grazer"],
			[h.food_energy_by_type.get(FoodCatalog.BACTERIOPLANKTON, 0.0), "Бактериофагия", "Bacteria grazer"],
			[h.food_energy_by_type.get(FoodCatalog.RICH_ORGANIC_MATTER, 0.0), "Органотроф", "Organic feeder"]]
		for diet: Array in diets:
			var share := float(diet[0]) / total
			if share > 0.5:
				result.append({"label": diet[1] if ru else diet[2], "hint": ("Источник дал %.0f%% энергии за жизнь. Порог >50%% при доходе ≥25 E." if ru else "Source supplied %.0f%% of lifetime energy. Requires >50%% of at least 25 E.") % (100.0 * share)})
				break
		if result.is_empty():
			result.append({"label": "Смешанный рацион" if ru else "Mixed diet", "hint": "Доход ≥25 E, ни один источник не дал больше половины." if ru else "At least 25 E gained, no source supplied over half."})
	if stats.can_photosynthesize():
		result.append({"label": ("Фотосинтез" if ru else "Photosynthesis"), "hint": "Хлоропласты дают энергию на свету, но снижают скорость пищеварения." if ru else "Chloroplasts harvest light but slow digestion."})
	if cell.genome.get_structure_level("pseudopodia") >= 3:
		result.append({"label": "Захват добычи" if ru else "Prey capture", "hint": "Ложноножки ≥3 позволяют атаковать меньшую добычу." if ru else "Pseudopodia ≥3 enable attacks on smaller prey."})
	if stats.damage_resistance >= 0.4:
		result.append({"label": "Защищённый" if ru else "Armored", "hint": ("Снижение урона %.0f%%, порог 40%%." if ru else "Damage reduction %.0f%%, threshold 40%%.") % (stats.damage_resistance * 100.0)})
	if stats.max_speed >= 60.0:
		result.append({"label": "Быстроходный" if ru else "Swift", "hint": ("Скорость %.1f ед/с, порог 60." if ru else "Speed %.1f wu/s, threshold 60.") % stats.max_speed})
	return result


func _update_status(cell: Organism) -> void:
	var russian := TranslationServer.get_locale().begins_with("ru")
	energy_row.set_values(cell.state.energy, cell.stats.max_energy)
	health_row.set_values(cell.state.health, cell.stats.max_health)
	age_row.set_value(tr("%.1f s") % cell.state.age)
	generation_row.set_value("F%d" % cell.state.generation)
	species_row.stat_title = "Происхождение" if russian else "Origin"
	species_row.set_value(tr(SPECIES_NAMES.get(cell.state.species_id, "Group %d" % cell.state.species_id)))
	action_row.set_value(tr("action." + OrganismState.Action.keys()[cell.state.action]))
	hunger_row.set_values((1.0 - cell.state.energy / maxf(0.001, cell.stats.max_energy)) * 100.0, 100.0)
	reproduction_row.set_values(cell.state.division_progress * 100.0, 100.0)
	var stress := clampf(cell.behavior.sensors.danger, 0.0, 1.0) * 100.0
	stress_row.set_values(stress, 100.0)
	stress_row.tooltip_text = ("Утомление %.0f%% · голод %.1f с · смен поиска %d" if russian else "Fatigue %.0f%% · hunger %.1f s · search resets %d") % [cell.fatigue * 100.0, cell.hunger_streak, cell.search_resets]
	var traits := $MarginContainer/Content/TabContent/TabScroll/StatusTab/TraitsSection/TraitsFlow
	var ranks := _key_traits(cell, russian)
	for index in traits.get_child_count():
		var chip = traits.get_child(index)
		chip.visible = index < ranks.size()
		if chip.visible:
			chip.trait_title = ranks[index].label
			chip.tooltip_text = ranks[index].hint
	if cell.reproduction_retry_remaining > 0.0:
		reproduction_row.stat_title = "Предел популяции" if russian else "Population cap"
		reproduction_row.tooltip_text = tr("%.1f s") % cell.reproduction_retry_remaining
	else:
		reproduction_row.stat_title = tr("Reproduction")
		if cell.state.energy < cell.stats.max_energy * cell.reproduction_energy_fraction:
			reproduction_row.tooltip_text = "Недостаточно энергии для подготовки к делению" if russian else "Too little energy to prepare for division"
		else:
			reproduction_row.tooltip_text = ("Темп подготовки: %.0f%% · соседей: %d" if russian else "Preparation rate: %.0f%% · neighbors: %d") % [cell.reproduction_rate_factor * 100.0, cell.reproduction_neighbors]


func _cumulative_energy_income(cell: Organism) -> float:
	var total := 0.0
	for lifetime: Dictionary in cell.completed_lifetimes:
		total += float(lifetime.get("energy_income", lifetime.get("food_energy", 0.0)))
	return total + cell.history.food_energy + cell.history.photosynthesis_energy


func _cumulative_energy_expenditure(cell: Organism) -> float:
	var total := 0.0
	for lifetime: Dictionary in cell.completed_lifetimes:
		total += float(lifetime.get("energy_expenditure", 0.0))
	return total + cell.spent_energy


func _energy_rates(cell: Organism, paused: bool) -> Vector2:
	var income := _cumulative_energy_income(cell)
	var expenditure := _cumulative_energy_expenditure(cell)
	var elapsed_total := cell.history.lifetime
	for lifetime: Dictionary in cell.completed_lifetimes:
		elapsed_total += float(lifetime.get("age", 0.0))
	var elapsed := 0.0
	if _rate_organism_id == cell.state.organism_id:
		elapsed = maxf(0.0, elapsed_total - _rate_elapsed)
	var rates := Vector2.ZERO
	if not paused and elapsed > 0.0001 and _rate_organism_id == cell.state.organism_id:
		rates.x = maxf(0.0, income - _rate_income) / elapsed
		rates.y = maxf(0.0, expenditure - _rate_expenditure) / elapsed
	_rate_organism_id = cell.state.organism_id
	_rate_elapsed = elapsed_total
	_rate_income = income
	_rate_expenditure = expenditure
	return rates


func _update_behavior(cell: Organism, paused: bool = false) -> void:
	var history := cell.history
	var food_total := 0.0
	for mass in history.food_mass_by_type.values():
		food_total += float(mass)
	var rates := _energy_rates(cell, paused)
	var values := {
		"Action": tr("action." + OrganismState.Action.keys()[cell.state.action]),
		"Target": tr("(%.1f, %.1f) wu") % [cell.behavior.target.x, cell.behavior.target.y],
		"Current speed": tr("%.2f wu/sim s") % cell.state.speed,
		"Maximum speed": tr("%.2f wu/sim s") % cell.stats.max_speed,
		"Perception": tr("%.1f wu") % cell.stats.detection_radius,
		"Distance": tr("%.1f wu") % history.distance,
		"Accumulated income": tr("%.2f E") % _cumulative_energy_income(cell),
		"Current income rate": tr("%.2f E/sim s") % rates.x,
		"Accumulated expenditure": tr("%.2f E") % _cumulative_energy_expenditure(cell),
		"Current expenditure rate": tr("%.2f E/sim s") % rates.y,
		"Basal cost": tr("%.2f E") % history.basal_energy_spent,
		"Movement cost": tr("%.2f E") % history.movement_energy_spent,
		"Food consumed": tr("%.2f mass units") % food_total,
		"Detritus ingested": tr("%.2f mass units") % history.detritus_mass_ingested,
		"Photosynthesis": tr("%.2f E") % history.photosynthesis_energy,
		"Prey killed": str(history.prey_kills),
		"Hunting": tr("%.1f sim s") % history.hunt_time,
		"Predation income": tr("%.2f E") % history.predation_energy,
		"Attack cost": tr("%.2f E") % history.attack_energy_spent
	}
	for title: String in values:
		behavior_rows[title].set_value(values[title])


func _update_genome(cell: Organism) -> void:
	var founder_genome := cell.founder_genome
	for gene: String in gene_rows:
		var founder := founder_genome.get_trait(gene)
		var inherited := cell.genome.get_trait(gene)
		var bonus: int = cell.phenotype.trait_bonus.get(gene, 0)
		var effective := mini(10, inherited + bonus)
		var color := Color("#A49AE0")
		if inherited > founder or (inherited == founder and bonus > 0):
			color = Color("#78D99A")
		elif inherited < founder:
			color = Color("#E38282")
		var widgets: Array = gene_rows[gene]
		widgets[0].text = "%s   %d → %d  ·  %+d  ·  %d" % [tr(TRAIT_NAMES.get(gene, gene)), founder, inherited, bonus, effective]
		var delta_label := "Изменение от основателя" if TranslationServer.get_locale().begins_with("ru") else "Change from founder"
		widgets[0].tooltip_text = "%s  %+d" % [delta_label, effective - founder]
		widgets[0].add_theme_color_override("font_color", color)
		widgets[1].value = effective
		widgets[2].bg_color = color
	for structure: String in structure_rows:
		var founder := founder_genome.get_structure_level(structure)
		var current := cell.genome.get_structure_level(structure)
		var caption: Label = structure_rows[structure]
		caption.text = "%s   %d → %d" % [tr(STRUCTURE_NAMES.get(structure, structure)), founder, current]
		caption.add_theme_color_override("font_color", Color("#A49AE0"))


func _update_history(cell: Organism) -> void:
	var h := cell.history
	history_sections["Lineage"].text = tr("Parent ID %d  ·  F%d  ·  %d offspring") % [cell.state.parent_id, cell.state.generation, cell.offspring_count]
	history_sections["Lifetime activity"].text = tr("Observed %.1f sim s  ·  Moving %.1f sim s\nTravelled %.1f wu  ·  Hunting %.1f sim s") % [h.lifetime, h.moving_time, h.distance, h.hunt_time]
	var resources := PackedStringArray()
	for id: StringName in h.food_mass_by_type:
		resources.append(tr("%s   %.2f mass units") % [tr("food." + String(id)), h.food_mass_by_type[id]])
	history_sections["Consumed resources"].text = "\n".join(resources) if not resources.is_empty() else "No food recorded yet"
	var adaptations := PackedStringArray()
	for gene: String in cell.phenotype.trait_bonus:
		adaptations.append("%s   +%d" % [tr(TRAIT_NAMES.get(gene, gene)), cell.phenotype.trait_bonus[gene]])
	history_sections["Lifetime adaptations"].text = "\n".join(adaptations) if not adaptations.is_empty() else "No adaptations recorded yet"
	var start := maxi(0, cell.mutation_history.size() - mutation_rows.size())
	var count := cell.mutation_history.size() - start
	var empty_message: Label = history_sections["Recent mutations"]
	empty_message.text = "No mutations recorded yet"
	empty_message.visible = count == 0
	for index in mutation_rows.size():
		var label := mutation_rows[index]
		label.visible = index < count
		if not label.visible:
			continue
		var event := cell.mutation_history[start + index]
		var gene: String = event.get("gene_id", "?")
		var before: int = event.get("previous_value", 0)
		var after: int = event.get("new_value", 0)
		var tint := Color("#A49AE0")
		if TRAIT_NAMES.has(gene):
			tint = Color("#78D99A") if after > before else Color("#E38282")
		label.text = "F%d   %s   %d → %d" % [event.get("generation", 0), tr(TRAIT_NAMES.get(gene, STRUCTURE_NAMES.get(gene, gene))), before, after]
		label.add_theme_color_override("font_color", tint)
