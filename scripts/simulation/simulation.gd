extends Node2D

const CREATOR_PATH := "res://scenes/menus/organism_creator.tscn"
const MENU_PATH := "res://scenes/menus/main_menu.tscn"
const INSPECTOR_SCENE: PackedScene = preload("res://scenes/interface/hud/organism_inspector.tscn")
const Glass := preload("res://scripts/ui/glass_panel.gd")
const SETTINGS_SCENE := preload("res://scenes/menus/settings_menu.tscn")
const PauseMenu := preload("res://scripts/ui/simulation_pause_menu.gd")
const MicroscopeParticles := preload("res://scripts/world/microscope_particles.gd")
const SPEEDS := [1.0, 2.0, 4.0, 8.0]
const Navigator := preload("res://scripts/ui/world_navigator.gd")

@export_range(1, 120) var steps_per_second := 20
@export_range(0.25, 5.0, 0.25) var offscreen_update_interval := 1.0
@export var offscreen_biology_enabled := false
@export_range(16.0, 128.0, 1.0) var cell_size: float = WorldGrid.DEFAULT_CELL_SIZE
@export_range(0, 200) var passive_count := 18
@export_range(0, 200) var predator_count := 4
@onready var camera: SimulationCamera = $World/Camera2D
@onready var water: EnvironmentRenderer = $World/Water
@onready var particles: FoodRenderer = $World/Food
@onready var cells: OrganismLayer = $World/OrganismLayer
@onready var hud: SimulationHUD = $Interface
@onready var time_controls = $Interface/TopBar/TimeControls
var manager: SimulationManager
var speed_index := 0
var refresh_in := 0.0
var rate_sample_usec := 0
var rate_sample_time := 0.0
var displayed_rate := 0.0
var inspected_point: Vector2
var has_selection := false
var inspector: OrganismInspector
var trajectory: OrganismTrajectory
var statistics_panel: SimulationStatisticsPanel
var statistics_button: Button
var navigator: Navigator
var navigator_button: Button
var world_information: WorldInformationPanel
var scale_ruler: WorldScaleRuler
var optics: CanvasLayer
var light_surface: ColorRect
var vignette_surface: ColorRect
var effects_particles: Control
var fps_label: Label
var modal_layer: CanvasLayer
var pause_menu: Control
var settings_menu: Control
var exit_dialog: ConfirmationDialog
var paused_before_menu := false
var extinction_panel: PanelContainer
var cap_notice: Label
var extinction_message: Label
var extinction_state := 0
var extinction_dismissed := 0
var player_ids: Dictionary[int, bool] = {}
var watch_player_extinction := false


func _ready() -> void:
	if not GameSession.session_active:
		get_tree().call_deferred("change_scene_to_file", CREATOR_PATH)
		return
	var grid := WorldGenerator.generate(GameSession.world_seed, cell_size)
	preload("res://scripts/core/world_configuration.gd").apply_food(grid, GameSession.world_configuration)
	manager = SimulationManager.new(grid, GameSession.world_seed)
	manager.remains_delay = 2.5
	manager.frame_budget_usec = 10000
	manager.steps_per_second = steps_per_second
	manager.offscreen_update_interval = offscreen_update_interval
	manager.offscreen_biology_enabled = offscreen_biology_enabled
	preload("res://scripts/core/world_configuration.gd").seed_manager(manager, GameSession.initial_genome, GameSession.world_configuration, passive_count, predator_count)
	inspected_point = grid.center
	camera.setup(grid.extent)
	water.setup(grid)
	particles.grid = grid
	particles.food_system = manager.food
	particles.world_seed = GameSession.world_seed
	manager.detritus_deposited.connect(particles.remember_detritus_origin)
	var scenery := preload("res://scripts/world/organic_scenery.gd").new()
	scenery.world_seed = GameSession.world_seed
	scenery.extent = grid.extent
	$World.add_child(scenery)
	$World.move_child(scenery, particles.get_index())
	cells.setup(manager)
	trajectory = OrganismTrajectory.new()
	$World.add_child(trajectory)
	_setup_inspector()
	_setup_statistics()
	_setup_navigator()
	_setup_world_panels()
	_setup_visual_layers()
	_setup_fps_label()
	_setup_world_notices()
	_style_hud()
	modal_layer = CanvasLayer.new()
	modal_layer.layer = 3
	add_child(modal_layer)
	GameSettings.settings_changed.connect(_apply_presentation)
	_apply_presentation()
	get_viewport().size_changed.connect(_layout_overlays)
	_layout_overlays()
	manager.environment_changed.connect(water.refresh)
	for organism: Organism in manager.organisms.values():
		if organism.state.species_id == 1:
			player_ids[organism.state.organism_id] = true
	watch_player_extinction = not player_ids.is_empty()
	manager.organism_added.connect(_on_organism_added)
	manager.organism_removed.connect(_on_organism_removed)
	time_controls.pause_changed.connect(_on_pause_changed)
	time_controls.speed_changed.connect(_on_speed_changed)
	hud.menu_button.pressed.connect(_confirm_exit.bind(false))
	update_hud()


func _setup_inspector() -> void:
	inspector = INSPECTOR_SCENE.instantiate() as OrganismInspector
	inspector.position = Vector2(16.0, 132.0)
	inspector.visible = false
	inspector.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(inspector)
	inspector.close_requested.connect(_close_inspector)
	inspector.navigate_requested.connect(_navigate_selection)
	inspector.minimum_size_changed.connect(func(): _layout_overlays.call_deferred())


func _setup_statistics() -> void:
	statistics_panel = SimulationStatisticsPanel.new()
	statistics_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	statistics_panel.offset_left = -650.0
	statistics_panel.offset_right = -20.0
	statistics_panel.offset_top = 112.0
	statistics_panel.offset_bottom = 650.0
	statistics_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(statistics_panel)
	statistics_panel.close_requested.connect(_toggle_statistics)
	statistics_button = Button.new()
	statistics_button.name = "StatisticsButton"
	statistics_button.text = "Statistics"
	statistics_button.tooltip_text = "Open population and genome history"
	statistics_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	statistics_button.offset_left = -160.0
	statistics_button.offset_right = -20.0
	statistics_button.offset_top = 64.0
	statistics_button.offset_bottom = 104.0
	statistics_button.pressed.connect(_toggle_statistics)
	hud.add_child(statistics_button)


func _setup_navigator() -> void:
	navigator = Navigator.new()
	navigator.manager = manager
	navigator.camera = camera
	navigator.theme = hud.get_node("TopBar").theme
	hud.add_child(navigator)
	navigator.cell_requested.connect(_navigator_select)
	navigator_button = Button.new()
	navigator_button.theme = hud.get_node("TopBar").theme
	navigator_button.pressed.connect(_toggle_navigator)
	hud.add_child(navigator_button)


func _navigator_select(id: int) -> void:
	if not manager.organisms.has(id):
		return
	cells.selected_id = id
	has_selection = false
	update_hud()


func _toggle_navigator() -> void:
	if navigator.visible:
		navigator.hide()
		return
	if statistics_panel.visible:
		statistics_panel.hide()
		world_information.show()
	# Bring it over the inspector without changing its layout.
	hud.move_child(navigator, hud.get_child_count() - 1)
	navigator.open()
	_layout_overlays()
	_layout_overlays.call_deferred()


func _setup_world_panels() -> void:
	world_information = WorldInformationPanel.new()
	world_information.size = Vector2(360.0, 202.0)
	hud.add_child(world_information)
	scale_ruler = WorldScaleRuler.new()
	scale_ruler.camera = camera
	hud.add_child(scale_ruler)
	_layout_overlays()


func _setup_visual_layers() -> void:
	optics = CanvasLayer.new()
	optics.name = "MicroscopeEffects"
	optics.layer = 1
	hud.layer = 2
	add_child(optics)
	for effect: Shader in [preload("res://assets/shaders/microscope_light.gdshader"),
			preload("res://assets/shaders/microscope_edge.gdshader")]:
		var surface := ColorRect.new()
		surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var shader_material := ShaderMaterial.new()
		shader_material.shader = effect
		surface.material = shader_material
		optics.add_child(surface)
		if light_surface == null:
			light_surface = surface
		else:
			vignette_surface = surface
		surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	effects_particles = MicroscopeParticles.new()
	optics.add_child(effects_particles)
	effects_particles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _setup_fps_label() -> void:
	fps_label = Label.new()
	fps_label.name = "FpsCounter"
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_label.add_theme_font_size_override("font_size", 13)
	hud.add_child(fps_label)


func _setup_world_notices() -> void:
	cap_notice = Label.new()
	cap_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap_notice.add_theme_color_override("font_color", Color("#E7CA76"))
	cap_notice.add_theme_font_size_override("font_size", 14)
	hud.add_child(cap_notice)
	extinction_panel = PanelContainer.new()
	extinction_panel.hide()
	hud.add_child(extinction_panel)
	var margin := MarginContainer.new()
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	extinction_panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	margin.add_child(content)
	extinction_message = Label.new()
	extinction_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(extinction_message)
	var actions := HFlowContainer.new()
	content.add_child(actions)
	for action: Array in [
		["Keep observing", _dismiss_extinction],
		["Restart simulation", _restart_simulation],
		["Main Menu", _confirm_exit.bind(false)]
	]:
		var button := Button.new()
		button.text = action[0]
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(action[1])
		actions.add_child(button)


func _dismiss_extinction() -> void:
	extinction_dismissed = extinction_state
	extinction_panel.hide()


func _restart_simulation() -> void:
	get_tree().reload_current_scene()


func _update_world_notices() -> void:
	cap_notice.visible = manager.organisms.size() >= manager.population_limit
	if cap_notice.visible:
		cap_notice.text = tr("Population limit reached (%d).") % manager.population_limit
	extinction_state = 2 if manager.organisms.is_empty() else 1 if watch_player_extinction and player_ids.is_empty() else 0
	extinction_panel.visible = extinction_state > extinction_dismissed
	if extinction_panel.visible:
		extinction_message.text = "All organisms have died." if extinction_state == 2 else "Player lineage is extinct."


func _style_hud() -> void:
	var top := hud.get_node("TopBar")
	for panel: Control in [top.get_node("GameIdentity/Background"), top.get_node("TimeControls/SpeedPanel"),
			top.get_node("ClockPanel"), inspector, statistics_panel, world_information, extinction_panel]:
		Glass.apply(panel)
	for card: Control in top.get_node("PopulationStats").get_children():
		Glass.apply(card)
	for overlay: Control in [statistics_button, world_information, statistics_panel, extinction_panel]:
		overlay.theme = top.theme


func _apply_presentation() -> void:
	var options := GameSettings.options
	cells.quality_level = options.organism_detail
	cells.show_selection = options.selection_glow
	particles.quality_level = options.food_detail
	hud.transform = Transform2D(0.0, Vector2.ONE * (float(options.hud_scale) / 100.0), 0.0, Vector2.ZERO)
	hud.get_node("TopBar")._apply_responsive_layout()
	light_surface.visible = options.rays or options.ripples
	(light_surface.material as ShaderMaterial).set_shader_parameter("rays_enabled", float(options.rays))
	(light_surface.material as ShaderMaterial).set_shader_parameter("shimmer_enabled", float(options.ripples))
	vignette_surface.visible = options.vignette
	effects_particles.visible = options.bubbles or options.suspension
	(water.material as ShaderMaterial).set_shader_parameter("texture_strength", float(options.water_texture))
	fps_label.visible = options.show_fps
	if not options.trajectory:
		trajectory.clear_path()
	_layout_overlays()
	update_hud()
	if statistics_panel.visible:
		statistics_panel.update_statistics(manager)


func _layout_overlays() -> void:
	if not is_inside_tree() or hud == null:
		return
	var view_size := get_viewport_rect().size / (float(GameSettings.options.hud_scale) / 100.0)
	var compact := view_size.x < 1900.0
	if cap_notice != null:
		cap_notice.size = Vector2(365, 25)
		cap_notice.position = Vector2((view_size.x - 365.0) * 0.5, 151.0 if compact else 120.0)
		if compact:
			cap_notice.position.y = view_size.y - 78.0
	if extinction_panel != null:
		extinction_panel.size = Vector2(385, 92)
		extinction_panel.position = Vector2((view_size.x - 385.0) * 0.5, view_size.y - 174.0)
	var inspector_top := 184.0 if compact else 132.0
	var inspector_width := minf(425.0, view_size.x - 32.0)
	if fps_label != null:
		fps_label.position = Vector2(16.0, view_size.y - 30.0)
	var inspector_height := maxf(260.0, view_size.y - inspector_top - 56.0)
	if inspector != null:
		inspector.position = Vector2(16.0, inspector_top)
		inspector.custom_minimum_size = Vector2(inspector_width, minf(670.0, inspector_height))
		inspector.size = inspector.custom_minimum_size
		inspector_width = maxf(inspector_width, inspector.size.x)
	var button_top := 184.0 if compact else 88.0
	statistics_button.size = Vector2(150.0, 38.0)
	statistics_button.position = Vector2(view_size.x - statistics_button.size.x - 20.0, button_top)
	if navigator_button != null:
		navigator_button.text = "Навигатор" if GameSettings.options.language == "ru" else "Navigator"
		navigator_button.size = Vector2(150.0, 38.0)
		navigator_button.position = statistics_button.position - Vector2(158.0, 0.0)
	if navigator != null:
		var nav_size := Vector2(minf(520.0, view_size.x - 32.0), minf(610.0, view_size.y - 32.0))
		navigator.size = nav_size
		navigator.position = (view_size - navigator.size) * 0.5
	var panel_top := button_top + 44.0
	var panel_size := Vector2(minf(630.0, view_size.x - inspector_width - 54.0), minf(520.0, view_size.y - panel_top - 56.0))
	statistics_panel.custom_minimum_size = Vector2(panel_size.x, 0)
	statistics_panel.size = panel_size
	statistics_panel.position = Vector2(view_size.x - panel_size.x - 20.0, panel_top)
	if world_information != null:
		world_information.size = Vector2(minf(360.0, view_size.x - 32.0), 202.0)
		world_information.position = view_size - world_information.size - Vector2(16.0, 58.0)
	if scale_ruler != null:
		scale_ruler.position = Vector2(maxf(16.0, view_size.x - 180.0), view_size.y - 52.0)
		scale_ruler.size = Vector2(164.0, 40.0)


func _process(delta: float) -> void:
	if manager == null:
		return
	var focused := get_viewport().gui_get_focus_owner()
	camera.input_blocked = is_instance_valid(settings_menu) or is_instance_valid(pause_menu) \
		or is_instance_valid(exit_dialog) or focused is LineEdit or focused is Range \
		or (navigator != null and navigator.visible and focused is ItemList)
	var view := get_canvas_transform().affine_inverse()
	var viewport_size := get_viewport_rect().size
	var visible_bounds := Rect2(view * Vector2.ZERO, Vector2.ZERO).expand(view * viewport_size).grow(90.0)
	manager.set_visible_bounds(visible_bounds)
	manager.advance(delta)
	cells.refresh()
	particles.refresh()
	particles.visible = camera.zoom.x >= FoodRenderer.PARTICLE_ZOOM_THRESHOLD
	refresh_in -= delta
	if refresh_in <= 0.0:
		refresh_in = 0.22
		var now := Time.get_ticks_usec()
		if rate_sample_usec > 0:
			displayed_rate = (manager.simulation_time - rate_sample_time) * 1000000.0 / maxf(1.0, now - rate_sample_usec)
		rate_sample_usec = now
		rate_sample_time = manager.simulation_time
		update_hud()
		var selected: Organism = manager.organisms.get(cells.selected_id)
		if GameSettings.options.trajectory:
			trajectory.show_organism(selected)
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()
		if statistics_panel.visible:
			statistics_panel.update_statistics(manager)
		if scale_ruler != null:
			scale_ruler.refresh()


func toggle_pause() -> void:
	manager.paused = not manager.paused
	hud.pause_button.text = "Resume" if manager.paused else "Pause"


func change_speed() -> void:
	speed_index = (speed_index + 1) % SPEEDS.size()
	manager.speed = SPEEDS[speed_index]
	hud.speed_button.text = "%d×" % int(manager.speed)


func _toggle_pause_menu() -> void:
	if pause_menu != null:
		pause_menu.hide()
		pause_menu.queue_free()
		pause_menu = null
		manager.paused = paused_before_menu
		return
	paused_before_menu = manager.paused
	manager.paused = true
	var overlay := PauseMenu.new()
	pause_menu = overlay
	overlay.resume_requested.connect(_toggle_pause_menu)
	overlay.settings_requested.connect(_open_settings)
	overlay.leave_requested.connect(_confirm_exit.bind(false))
	overlay.exit_requested.connect(_confirm_exit.bind(true))
	modal_layer.add_child(overlay)


func _open_settings() -> void:
	if is_instance_valid(settings_menu):
		return
	var was_paused := manager.paused
	manager.paused = true
	settings_menu = SETTINGS_SCENE.instantiate()
	settings_menu.tree_exited.connect(func():
		settings_menu = null
		manager.paused = was_paused)
	modal_layer.add_child(settings_menu)


func _confirm_exit(quit_game: bool) -> void:
	if is_instance_valid(exit_dialog):
		return
	var was_paused := manager.paused
	manager.paused = true
	exit_dialog = ConfirmationDialog.new()
	exit_dialog.title = tr("Exit the game?" if quit_game else "Return to the main menu?")
	exit_dialog.dialog_text = tr("The current world will be lost.")
	exit_dialog.ok_button_text = tr("Leave simulation")
	exit_dialog.cancel_button_text = tr("Cancel")
	exit_dialog.canceled.connect(func():
		manager.paused = was_paused
		exit_dialog.queue_free())
	exit_dialog.confirmed.connect(func():
		if quit_game:
			get_tree().quit()
		else:
			return_to_menu())
	modal_layer.add_child(exit_dialog)
	preload("res://scripts/ui/dialog_style.gd").apply(exit_dialog)
	exit_dialog.popup_centered(Vector2i(460, 160))


func return_to_menu() -> void:
	GameSession.clear_session()
	get_tree().change_scene_to_file(MENU_PATH)


func _unhandled_input(event: InputEvent) -> void:
	if manager == null or settings_menu != null or is_instance_valid(exit_dialog):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if navigator != null and navigator.visible and pause_menu == null:
			navigator.hide()
			return
		_toggle_pause_menu()
		return
	if pause_menu != null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		inspected_point = manager.grid.bound_position(get_canvas_transform().affine_inverse() * event.position)
		var cell := manager.nearest(inspected_point, 20.0 / camera.zoom.x + 8.0)
		cells.selected_id = cell.state.organism_id if cell != null else 0
		has_selection = cell == null
		if cell == null:
			inspector.organism_id = 0
			Glass.fade(inspector, false)
			trajectory.clear_path()
		update_hud()


func update_hud() -> void:
	hud.show_population(GameSession.species_name, manager)
	time_controls.tooltip_text = tr("Requested %.2f×; measured %.2f×; simulation backlog %.3f s; dropped simulation time %.3f s.") % [manager.speed, displayed_rate, manager._accumulator, manager.dropped_simulation_time]
	time_controls.set_realized_speed(manager.speed, displayed_rate, manager._accumulator, manager.dropped_simulation_time, manager.paused)
	_update_world_notices()
	var cell: Organism = manager.organisms.get(cells.selected_id)
	if cell != null:
		inspected_point = cell.position
		hud.show_cell(cell, cells.divisions.has(cells.selected_id))
		if not inspector.visible or inspector.organism_id != cell.state.organism_id:
			Glass.fade(inspector, true)
		inspector.show_organism(cell, manager.paused)
	elif has_selection:
		hud.show_water(manager.food.sample(inspected_point))
	else:
		hud.show_navigation()
	world_information.update_sample(manager.grid.sample(inspected_point), inspected_point)


func _close_inspector() -> void:
	cells.selected_id = 0
	has_selection = false
	inspector.organism_id = 0
	Glass.fade(inspector, false)
	trajectory.clear_path()
	update_hud()


func _navigate_selection(direction: int) -> void:
	var ids: Array = manager.organisms.keys()
	ids.sort()
	if ids.is_empty():
		_close_inspector()
		return
	var current := ids.find(cells.selected_id)
	if current < 0:
		current = 0
	else:
		current = posmod(current + direction, ids.size())
	cells.selected_id = int(ids[current])
	has_selection = false
	update_hud()


func _on_organism_added(id: int) -> void:
	if manager.organisms[id].state.species_id == 1:
		player_ids[id] = true


func _on_organism_removed(id: int) -> void:
	if camera.follow_cell != null and camera.follow_cell.state.organism_id == id:
		camera.stop_following_cell()
	player_ids.erase(id)
	# OrganismLayer may clear selected_id first from the same removal signal.
	if id != cells.selected_id and id != inspector.organism_id:
		return
	cells.selected_id = 0
	has_selection = false
	inspector.visible = false
	trajectory.clear_path()
	update_hud()


func _toggle_statistics() -> void:
	if navigator != null:
		navigator.hide()
	var opening := world_information.visible
	world_information.visible = not opening
	Glass.fade(statistics_panel, opening)
	if opening:
		statistics_panel.update_statistics(manager)


func _on_pause_changed(paused: bool) -> void:
	manager.paused = paused


func _on_speed_changed(speed: int) -> void:
	if speed not in [1, 2, 4, 8]:
		return
	manager.speed = float(speed)