extends Node2D

const CREATOR_PATH := "res://scenes/menus/organism_creator.tscn"
const MENU_PATH := "res://scenes/menus/main_menu.tscn"
const SPEEDS := [1.0, 2.0, 4.0, 8.0]

@export_range(1, 120) var steps_per_second := 20
@export_range(16.0, 128.0, 1.0) var cell_size: float = WorldGrid.DEFAULT_CELL_SIZE
@onready var camera: SimulationCamera = $World/Camera2D
@onready var water: EnvironmentRenderer = $World/Water
@onready var particles: FoodRenderer = $World/Food
@onready var cells: OrganismLayer = $World/OrganismLayer
@onready var hud: SimulationHUD = $Interface
var manager: SimulationManager
var speed_index := 0
var refresh_in := 0.0
var inspected_point: Vector2
var has_selection := false
var previous_view := Transform2D()


func _ready() -> void:
	if not GameSession.session_active:
		get_tree().call_deferred("change_scene_to_file", CREATOR_PATH)
		return
	var grid := WorldGenerator.generate(GameSession.world_seed, cell_size)
	manager = SimulationManager.new(grid, GameSession.world_seed)
	manager.steps_per_second = steps_per_second
	manager.seed_population(GameSession.initial_genome, 25, 1, grid.center)
	camera.setup(grid.extent)
	water.setup(grid)
	particles.grid = grid
	cells.setup(manager)
	manager.environment_changed.connect(water.refresh)
	hud.pause_button.pressed.connect(toggle_pause)
	hud.speed_button.pressed.connect(change_speed)
	hud.menu_button.pressed.connect(return_to_menu)
	update_hud()


func _process(delta: float) -> void:
	if manager == null:
		return
	manager.advance(delta)
	cells.refresh()
	particles.refresh()
	refresh_in -= delta
	if refresh_in <= 0.0:
		refresh_in = 0.22
		update_hud()
	if previous_view != get_canvas_transform():
		previous_view = get_canvas_transform()


func toggle_pause() -> void:
	manager.paused = not manager.paused
	hud.pause_button.text = "Resume" if manager.paused else "Pause"


func change_speed() -> void:
	speed_index = (speed_index + 1) % SPEEDS.size()
	manager.speed = SPEEDS[speed_index]
	hud.speed_button.text = "%d×" % int(manager.speed)


func return_to_menu() -> void:
	GameSession.clear_session()
	get_tree().change_scene_to_file(MENU_PATH)


func _unhandled_input(event: InputEvent) -> void:
	if manager == null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		inspected_point = manager.grid.bound_position(get_canvas_transform().affine_inverse() * event.position)
		var cell := manager.nearest(inspected_point, 20.0 / camera.zoom.x + 8.0)
		cells.selected_id = cell.state.organism_id if cell != null else 0
		has_selection = true
		update_hud()


func update_hud() -> void:
	hud.show_population(GameSession.species_name, manager)
	var cell: Organism = manager.organisms.get(cells.selected_id)
	if cell != null:
		inspected_point = cell.position
		hud.show_cell(cell, cells.divisions.has(cells.selected_id))
	elif has_selection:
		hud.show_water(manager.grid.sample(inspected_point))
	else:
		hud.show_navigation()
