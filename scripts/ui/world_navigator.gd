extends PanelContainer

signal cell_requested(id: int)
const Clusters := preload("res://scripts/ui/navigator_clusters.gd")
const Glass := preload("res://scripts/ui/glass_panel.gd")
var manager: SimulationManager
var camera: SimulationCamera
var bookmarks: Dictionary = {}
var filter: OptionButton
var mode: OptionButton
var search: LineEdit
var entries: ItemList
var map_view: Control
var note: Label
var follow_button: Button
var mark_button: Button
var _refresh_in := 0.0
var _map_in := 0.0
var _localized: Array[Dictionary] = []
var _last_rows: Array[String] = []

func _l(ru: String, en: String) -> String:
	return ru if GameSettings.options.language == "ru" else en

func _label(control: Control, ru: String, en: String) -> void:
	control.set("text", _l(ru, en))
	_localized.append({"node": control, "ru": ru, "en": en})

func _button(parent: Container, ru: String, en: String, callback: Callable) -> Button:
	var button := Button.new()
	_label(button, ru, en)
	button.add_theme_font_size_override("font_size", 16)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 12)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	var scroller := ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	margin.add_child(scroller)
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroller.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	_label(title, "Навигатор мира", "World navigator")
	title.add_theme_color_override("font_color", Color("#62DFE5"))
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_button(header, "Закрыть", "Close", hide).size_flags_horizontal = Control.SIZE_SHRINK_END
	map_view = Control.new()
	map_view.custom_minimum_size = Vector2(0, 100)
	map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_view.mouse_filter = Control.MOUSE_FILTER_STOP
	map_view.draw.connect(_draw_map)
	map_view.gui_input.connect(_map_input)
	layout.add_child(map_view)
	var selectors := HBoxContainer.new()
	layout.add_child(selectors)
	filter = OptionButton.new()
	filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter.item_selected.connect(func(_i: int): refresh_entries())
	selectors.add_child(filter)
	mode = OptionButton.new()
	mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode.item_selected.connect(func(_i: int): refresh_entries())
	selectors.add_child(mode)
	var search_row := HBoxContainer.new()
	layout.add_child(search_row)
	search = LineEdit.new()
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_submitted.connect(func(_value: String): _search_id())
	search_row.add_child(search)
	_button(search_row, "Найти ID", "Find ID", _search_id).size_flags_horizontal = Control.SIZE_SHRINK_END
	entries = ItemList.new()
	entries.custom_minimum_size = Vector2(0, 64)
	entries.size_flags_vertical = Control.SIZE_EXPAND_FILL
	entries.add_theme_font_size_override("font_size", 15)
	entries.item_activated.connect(func(_i: int): _jump_entry())
	layout.add_child(entries)
	var actions := HBoxContainer.new()
	layout.add_child(actions)
	_button(actions, "Перейти", "Go to", _jump_entry)
	follow_button = _button(actions, "Следить", "Follow", _follow_entry)
	mark_button = _button(actions, "Закладка", "Bookmark", _bookmark_entry)
	var bottom := HBoxContainer.new()
	layout.add_child(bottom)
	_button(bottom, "К старту", "Home", _home)
	_button(bottom, "Обновить", "Refresh", refresh_entries)
	note = Label.new()
	note.add_theme_font_size_override("font_size", 13)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(note)
	_localize()
	GameSettings.settings_changed.connect(_localize)
	Glass.apply(self)
	hide()

func _localize() -> void:
	for entry in _localized:
		entry.node.text = _l(entry.ru, entry.en)
	var f := maxi(0, filter.selected)
	var m := maxi(0, mode.selected)
	filter.clear()
	for title in [_l("Все группы", "All groups"), _l("Игрок", "Player"), _l("Мирные", "Passive"), _l("Хищники", "Predators")]:
		filter.add_item(title)
	filter.select(f)
	mode.clear()
	for title in [_l("Колонии", "Colonies"), _l("Организмы", "Organisms"), _l("Закладки", "Bookmarks")]:
		mode.add_item(title)
	mode.select(m)
	search.placeholder_text = _l("ID организма", "Organism ID")
	_refresh_note()
	if visible:
		refresh_entries()

func open() -> void:
	show()
	_refresh_in = 0.0
	refresh_entries()
	map_view.queue_redraw()

func _process(delta: float) -> void:
	if not visible or manager == null or camera == null:
		return
	_refresh_in -= delta
	_map_in -= delta
	if _refresh_in <= 0.0:
		_refresh_in = 1.0
		refresh_entries()
		_refresh_note()
	if _map_in <= 0.0:
		_map_in = 0.25
		map_view.queue_redraw()

func _group(species: int) -> String:
	match species:
		1: return _l("Игрок", "Player")
		2: return _l("Мирные", "Passive")
		3: return _l("Хищники", "Predators")
	return str(species)

func _color(species: int) -> Color:
	match species:
		1: return Color("#94E8E2")
		2: return Color("#C8EAA1")
		3: return Color("#EFB49A")
	return Color.WHITE

func _refresh_note() -> void:
	if camera != null and camera.follow_cell != null and camera.follow_cell.state.alive:
		note.text = _l("Слежение: #", "Following: #") + str(camera.follow_cell.state.organism_id)
		follow_button.text = _l("Стоп", "Stop")
	else:
		note.text = _l("Колонии — текущие скопления; метки меняются при миграции.", "Colonies are live clusters; labels can change during migration.")
		follow_button.text = _l("Следить", "Follow")

func refresh_entries() -> void:
	if manager == null or entries == null:
		return
	var selected := _entry()
	var selected_id := int(selected.get("id", -1))
	var rows: Array[Dictionary] = []
	var species_filter := filter.selected
	if mode.selected == 0:
		for group in Clusters.collect(manager, species_filter):
			rows.append({"title": "%s · #%d · %d" % [_group(group.species), group.id, group.count], "data": group})
	else:
		var ids: Array = manager.organisms.keys()
		if mode.selected == 2:
			ids = bookmarks.keys()
		ids.sort()
		for id in ids:
			var cell: Organism = manager.organisms.get(id)
			if cell == null or not cell.state.alive:
				if mode.selected == 2:
					rows.append({"title": "#%d · %s" % [id, _l("Погиб", "Dead")], "data": {"id": id, "species": 0}})
				continue
			if species_filter != 0 and species_filter != cell.state.species_id:
				continue
			rows.append({"title": "#%d · %s · F%d" % [id, _group(cell.state.species_id), cell.state.generation],
				"data": {"id": id, "species": cell.state.species_id}})
	var titles: Array[String] = []
	for row in rows:
		titles.append(str(row.title))
	if titles == _last_rows and entries.item_count == rows.size():
		# Positions/membership can change without changing visible titles.
		for i in rows.size():
			entries.set_item_metadata(i, rows[i].data)
		return
	_last_rows = titles
	var old_scroll := entries.get_v_scroll_bar().value
	entries.clear()
	for row in rows:
		_add_entry(row.title, row.data, selected_id)
	entries.get_v_scroll_bar().value = old_scroll

func _add_entry(title: String, data: Dictionary, selected_id: int) -> void:
	var i := entries.add_item(title)
	entries.set_item_metadata(i, data)
	entries.set_item_custom_fg_color(i, _color(int(data.species)))
	if int(data.id) == selected_id:
		entries.select(i)

func _entry() -> Dictionary:
	var selected := entries.get_selected_items()
	return entries.get_item_metadata(selected[0]) if not selected.is_empty() else {}

func _live(id: int) -> Organism:
	var cell: Organism = manager.organisms.get(id)
	return cell if cell != null and cell.state.alive else null

func _go_cell(id: int, follow: bool = false) -> void:
	var cell := _live(id)
	if cell == null:
		note.text = _l("Организм не найден или погиб.", "Organism not found or dead.")
		return
	camera.jump_to(cell.position)
	if follow:
		camera.follow_organism(cell)
	cell_requested.emit(id)
	entries.release_focus()
	search.release_focus()
	_refresh_note()
	map_view.queue_redraw()

func _search_id() -> void:
	if not search.text.strip_edges().is_valid_int():
		note.text = _l("Введите целочисленный ID.", "Enter an integer ID.")
		return
	_go_cell(int(search.text.strip_edges()))
	search.release_focus()

func _jump_entry() -> void:
	var entry := _entry()
	if entry.is_empty():
		return
	if entry.has("ids"):
		var center := Vector2.ZERO
		var count := 0
		for id in entry.ids:
			var cell := _live(int(id))
			if cell != null:
				center += cell.position
				count += 1
		if count > 0:
			camera.jump_to(center / float(count))
			_refresh_note()
			map_view.queue_redraw()
	else:
		_go_cell(int(entry.id))

func _follow_entry() -> void:
	if camera.follow_cell != null:
		camera.stop_following_cell()
		_refresh_note()
		return
	var entry := _entry()
	if not entry.is_empty():
		_go_cell(int(entry.id), true)

func _bookmark_entry() -> void:
	var entry := _entry()
	if entry.is_empty():
		return
	var id := int(entry.id)
	if bookmarks.has(id):
		bookmarks.erase(id)
	elif _live(id) != null:
		bookmarks[id] = true
	refresh_entries()
	mark_button.text = _l("Закладка ✓", "Bookmark ✓") if bookmarks.has(id) else _l("Закладка", "Bookmark")

func _home() -> void:
	camera.jump_to(manager.grid.center)
	_refresh_note()
	map_view.queue_redraw()

func _map_rect() -> Rect2:
	var available := (map_view.size - Vector2.ONE * 12.0).max(Vector2.ONE)
	var scale_factor := minf(available.x / manager.grid.extent.x, available.y / manager.grid.extent.y)
	var dimensions := manager.grid.extent * scale_factor
	return Rect2((map_view.size - dimensions) * 0.5, dimensions)

func _draw_map() -> void:
	if manager == null or camera == null:
		return
	var rect := _map_rect()
	map_view.draw_rect(Rect2(Vector2.ZERO, map_view.size), Color("#081C2C"))
	map_view.draw_rect(rect, Color("#183E49"))
	for cell: Organism in manager.organisms.values():
		if cell.state.alive and (filter.selected == 0 or filter.selected == cell.state.species_id):
			var point := rect.position + cell.position / manager.grid.extent * rect.size
			map_view.draw_circle(point, 2.4 if cell.state.species_id == 3 else 1.6, _color(cell.state.species_id))
	var bounds_size := camera.get_viewport_rect().size / camera.zoom
	var world_bounds := Rect2(camera.get_screen_center_position() - bounds_size * 0.5, bounds_size).intersection(Rect2(Vector2.ZERO, manager.grid.extent))
	var frame := Rect2(rect.position + world_bounds.position / manager.grid.extent * rect.size, world_bounds.size / manager.grid.extent * rect.size)
	map_view.draw_rect(frame, Color("#62DFE5"), false, 1.5)
	map_view.draw_rect(rect, Color("#528796"), false, 1.0)

func _map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var rect := _map_rect()
		if rect.has_point(event.position):
			camera.jump_to((event.position - rect.position) / rect.size * manager.grid.extent)
			_refresh_note()
			map_view.queue_redraw()
		map_view.accept_event()