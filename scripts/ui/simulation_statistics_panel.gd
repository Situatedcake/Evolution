extends PanelContainer
class_name SimulationStatisticsPanel

signal close_requested

class PopulationChart extends Control:
	var history: Array[Dictionary] = []
	var genetic := false
	var genes: Array[String] = ["mobility", "feeding_efficiency", "thermotolerance"]
	const COLORS := [Color("#62dfe5"), Color("#78d99a"), Color("#b09af4")]
	func _draw() -> void:
		var rect := Rect2(Vector2(52, 18), size - Vector2(64, 46))
		if rect.size.x <= 1.0 or rect.size.y <= 1.0:
			return
		var max_value := 10.0 if genetic else 4.0
		if not genetic:
			for sample in history:
				var groups: Dictionary = sample.get("species", {})
				for value in groups.values():
					max_value = maxf(max_value, float(value))
		if not genetic:
			max_value = ceilf(max_value / 4.0) * 4.0
		for tick in 5:
			var ratio := float(tick) / 4.0
			var y := rect.end.y - rect.size.y * ratio
			draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(0.55, 0.72, 0.76, 0.22), 1.0)
			var tick_value := max_value * ratio
			var tick_text := "%.1f" % tick_value if genetic else "%d" % roundi(tick_value)
			draw_string(get_theme_default_font(), Vector2(2, y + 4), tick_text, HORIZONTAL_ALIGNMENT_RIGHT, 44, 10, Color("#b5d9dd"))
		var y_axis := tr("Mean gene level (0–10)") if genetic else tr("Organisms (cells)")
		draw_string(ThemeDB.fallback_font, Vector2(2, 12), y_axis, HORIZONTAL_ALIGNMENT_LEFT, size.x - 4, 10, Color("#b5d9dd"))
		var first_time := float(history.front().get("time", 0.0)) if not history.is_empty() else 0.0
		var last_time := float(history.back().get("time", first_time)) if not history.is_empty() else first_time
		draw_string(ThemeDB.fallback_font, Vector2(rect.position.x, size.y - 1), tr("%.0f s") % first_time, HORIZONTAL_ALIGNMENT_LEFT, 48, 10, Color("#b5d9dd"))
		draw_string(ThemeDB.fallback_font, Vector2(rect.end.x - 52, size.y - 1), tr("%.0f s") % last_time, HORIZONTAL_ALIGNMENT_RIGHT, 52, 10, Color("#b5d9dd"))
		if history.size() < 2:
			draw_string(ThemeDB.fallback_font, rect.position + Vector2(8, 24), tr("Collecting simulation history…"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#b5d9dd"))
			return
		draw_string(ThemeDB.fallback_font, Vector2(rect.position.x, size.y - 1), tr("Simulation time (s)"),
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 11, Color("#E1F0F3"))
		var series_count := genes.size() if genetic else 3
		for series in series_count:
			var previous := Vector2.ZERO
			for i in history.size():
				var sample := history[i]
				var value := 0.0
				if genetic:
					var genome: Dictionary = sample.get("mean_genomes", {}).get(1, {})
					value = float(genome.get(genes[series], 0.0))
				else:
					value = float(sample.get("species", {}).get(series + 1, 0))
				var time := float(sample.get("time", first_time))
				if genetic and not sample.get("mean_genomes", {}).has(1):
					previous = Vector2.INF
					continue
				var point := Vector2(rect.position.x + rect.size.x * (time - first_time) / maxf(last_time - first_time, 0.001),
					rect.end.y - rect.size.y * clampf(value / max_value, 0.0, 1.0))
				if i > 0 and previous != Vector2.INF:
					draw_line(previous, point, COLORS[series], 2.2, true)
				previous = point
			var label := tr(TraitCatalog.get_display_name(genes[series])) if genetic else tr(["Player", "Passive", "Predator"][series])
			draw_string(ThemeDB.fallback_font, Vector2(rect.position.x + series * rect.size.x / 3.0, size.y - 13.0), label, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x / 3.0 - 4.0, 11, COLORS[series])


@onready var title_label: Label
@onready var summary_label: Label
@onready var population_chart: PopulationChart
@onready var genetics_chart: PopulationChart
func _ready() -> void:
	custom_minimum_size = Vector2(0, 0)
	visible = false
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	margin.add_child(scroll)
	var layout := VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 8)
	scroll.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	title_label = Label.new()
	title_label.text = "Population statistics"
	title_label.add_theme_font_size_override("font_size", 21)
	title_label.add_theme_color_override("font_color", Color("#62DFE5"))
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(close_requested.emit)
	header.add_child(close)
	summary_label = Label.new()
	summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_label.mouse_filter = Control.MOUSE_FILTER_STOP
	layout.add_child(summary_label)
	var pop_title := Label.new()
	pop_title.text = "Group population over simulation time"
	layout.add_child(pop_title)
	population_chart = _make_chart(layout, false)
	var gene_title := Label.new()
	gene_title.text = "Mean player genome"
	layout.add_child(gene_title)
	genetics_chart = _make_chart(layout, true)


func _make_chart(parent: VBoxContainer, genetic: bool) -> PopulationChart:
	var chart := PopulationChart.new()
	chart.custom_minimum_size = Vector2(0, 110)
	chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart.history = []
	chart.genetic = genetic
	parent.add_child(chart)
	return chart


func update_statistics(manager: SimulationManager) -> void:
	if manager == null:
		return
	population_chart.history = manager.statistics_history
	genetics_chart.history = manager.statistics_history
	var player_genes: Dictionary = manager.population_genomes.get(1, {})
	var species: Dictionary = {}
	var hunters := 0
	var photosynthesizers := 0
	for organism: Organism in manager.organisms.values():
		hunters += int(organism.genome.get_structure_level("pseudopodia") >= 3)
		photosynthesizers += int(organism.stats.can_photosynthesize())
		species[organism.state.species_id] = int(species.get(organism.state.species_id, 0)) + 1
	summary_label.text = tr("Total %d   Player %d   Passive %d   Predator %d\nBirths %d   Deaths %d   Highest generation F%d   Mutations %d\nPlayer means: mobility %.2f   feeding %.2f   thermotolerance %.2f") % [
		manager.organisms.size(), int(species.get(1,0)), int(species.get(2,0)), int(species.get(3,0)),
		manager.births, manager.deaths, manager.highest_generation, manager.mutation_count,
		float(player_genes.get("mobility",0.0)), float(player_genes.get("feeding_efficiency",0.0)),
		float(player_genes.get("thermotolerance",0.0))]
	if not species.has(1) and manager.simulation_time > 0.0:
		summary_label.text = summary_label.text.get_slice("\n", 0) + "\n" + summary_label.text.get_slice("\n", 1) + "\n" + tr("Player lineage is extinct.")
	var abilities := "Могут охотиться: %d · Могут фотосинтезировать: %d" if TranslationServer.get_locale().begins_with("ru") else "Can hunt: %d · Can photosynthesize: %d"
	summary_label.text += "\n" + (abilities % [hunters, photosynthesizers])
	var causes := PackedStringArray()
	for cause: int in manager.death_causes:
		var name_key: String = OrganismState.Death.keys()[cause]
		causes.append("%s: %d" % [tr("death." + name_key), manager.death_causes[cause]])
	summary_label.tooltip_text = "\n".join(causes)
	population_chart.queue_redraw()
	genetics_chart.queue_redraw()