extends Control
class_name OrganismPreview

const Detail := preload("res://scripts/organisms/visuals/detailed_cell_view.gd")
const HUD_THEME := preload("res://assets/ui/themes/simulation_hud_theme.tres")
const MICRO_LABELS := {
	"TITLE": ["Microscope", "Микроскоп"],
	"OPEN": ["Click to examine the cell", "Нажмите, чтобы рассмотреть клетку"],
	"HINT": ["Hover over an organelle · Esc to close", "Наведите на органеллу · Esc — закрыть"],
	"CLOSE": ["Close", "Закрыть"],
	"Nucleus": ["Nucleus — genetic material", "Ядро — генетический материал"],
	"Nucleolus": ["Nucleolus — ribosome assembly", "Ядрышко — сборка рибосомных субъединиц"],
	"Mitochondria": ["Mitochondrion — energy metabolism", "Митохондрия — энергетический обмен"],
	"Vacuoles": ["Vacuole — internal compartment", "Вакуоль — внутриклеточная полость"],
	"Chloroplasts": ["Chloroplast — photosynthesis", "Хлоропласт — фотосинтез"],
	"Photoreceptor": ["Photoreceptor — light detection", "Фоторецептор — восприятие света"],
	"Membrane": ["Membrane — cell boundary", "Мембрана — граница клетки"],
	"Cytoplasm": ["Cytoplasm — internal medium", "Цитоплазма — внутренняя среда клетки"]
}
static var _translations_installed := false
var organism: Organism
var appearance: Node2D
var microscope_mode := false
var _window: Control
var _modal_layer: CanvasLayer
var _panel: PanelContainer
var _large_preview: Control
var _feature_label: Label
var _header: Label

static func _install_translations() -> void:
	if _translations_installed:
		return
	_translations_installed = true
	for language in ["en", "ru"]:
		var resource := Translation.new()
		resource.locale = language
		for key in MICRO_LABELS:
			resource.add_message("MICRO_" + key, MICRO_LABELS[key][0 if language == "en" else 1])
		TranslationServer.add_translation(resource)

func _ready() -> void:
	_install_translations()
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW if microscope_mode else Control.CURSOR_POINTING_HAND
	clip_contents = true
	appearance = Detail.new()
	add_child(appearance)
	appearance.hide()
	resized.connect(_fit)
	_update_language()
	GameSettings.settings_changed.connect(_update_language)

func _update_language() -> void:
	tooltip_text = "" if microscope_mode else tr("MICRO_OPEN")

func show_organism(cell: Organism) -> void:
	organism = cell
	if not is_node_ready():
		return
	appearance.call("bind_cell", organism)
	_fit()

func _fit() -> void:
	if is_instance_valid(appearance):
		appearance.call("fit_in", size, microscope_mode)

func _process(delta: float) -> void:
	if not is_visible_in_tree() or organism == null or not organism.state.alive:
		if is_instance_valid(appearance):
			appearance.hide()
		if is_instance_valid(_window):
			_release_window()
		return
	appearance.show()
	appearance.call("refresh", delta)
	_fit()
	if is_instance_valid(_window) and _window.visible:
		if is_instance_valid(_large_preview) and _large_preview.get("organism") != organism:
			_large_preview.call("show_organism", organism)
		if is_instance_valid(_header):
			_header.text = "%s  ·  #%d  ·  F%d" % [tr("MICRO_TITLE"), organism.state.organism_id, organism.state.generation]
		if is_instance_valid(_feature_label) and is_instance_valid(_large_preview):
			var key: String = _large_preview.call("hovered_feature")
			_feature_label.text = tr("MICRO_HINT") if key.is_empty() else tr("MICRO_" + key)

func hovered_feature() -> String:
	if not Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()) or not is_instance_valid(appearance):
		return ""
	var body: Node2D = appearance.get("body")
	return appearance.call("feature_at", body.get_local_mouse_position()) if is_instance_valid(body) else ""

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not microscope_mode and organism != null and organism.state.alive:
			_open_microscope()

func _open_microscope() -> void:
	if is_instance_valid(_window):
		return
	# A viewport-sized overlay avoids embedded Window/content-scale mismatches.
	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 90
	add_child(_modal_layer)
	var overlay := ColorRect.new()
	overlay.name = "MicroscopeWindow"
	overlay.color = Color(0.025, 0.065, 0.09, 0.32)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.theme = HUD_THEME
	_modal_layer.add_child(overlay)
	_window = overlay
	_window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_window.add_to_group("evolution_microscope")
	_window.resized.connect(_fit_window)
	var panel := PanelContainer.new()
	_panel = panel
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#102B39")
	style.border_color = Color("#528796")
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, 18)
	panel.add_theme_stylebox_override("panel", style)
	_window.add_child(panel)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)
	var top := HBoxContainer.new()
	layout.add_child(top)
	_header = Label.new()
	_header.text = "%s  ·  #%d  ·  F%d" % [tr("MICRO_TITLE"), organism.state.organism_id, organism.state.generation]
	_header.add_theme_font_size_override("font_size", 24)
	_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_header)
	var close := Button.new()
	close.text = tr("MICRO_CLOSE")
	close.pressed.connect(_release_window)
	top.add_child(close)
	layout.add_child(HSeparator.new())
	var stage := PanelContainer.new()
	var stage_style := StyleBoxFlat.new()
	stage_style.bg_color = Color("#081C2C")
	stage_style.set_corner_radius_all(10)
	stage.add_theme_stylebox_override("panel", stage_style)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(stage)
	_large_preview = get_script().new() as Control
	_large_preview.set("microscope_mode", true)
	_large_preview.custom_minimum_size = Vector2(100, 100)
	_large_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.add_child(_large_preview)
	_large_preview.call("show_organism", organism)
	_feature_label = Label.new()
	_feature_label.text = tr("MICRO_HINT")
	_feature_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feature_label.custom_minimum_size.y = 52
	_feature_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feature_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feature_label.add_theme_color_override("font_color", Color("#D5E9EC"))
	_feature_label.add_theme_font_size_override("font_size", 19)
	layout.add_child(_feature_label)
	_fit_window.call_deferred()

func _fit_window() -> void:
	if not is_instance_valid(_window) or not is_instance_valid(_panel):
		return
	var available := _window.size
	if available.x < 1.0 or available.y < 1.0:
		return
	var target := Vector2(minf(850.0, available.x * 0.88), minf(680.0, available.y * 0.88))
	_panel.size = target
	_panel.position = (available - _panel.size) * 0.5

func _input(event: InputEvent) -> void:
	if not is_instance_valid(_window) or not _window.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_release_window()

func _release_window() -> void:
	if is_instance_valid(_window):
		_window.remove_from_group("evolution_microscope")
		_window.hide()
	if is_instance_valid(_modal_layer):
		_modal_layer.queue_free()
	_modal_layer = null
	_window = null
	_panel = null
	_large_preview = null
	_feature_label = null
	_header = null
