extends Control

const Glass := preload("res://scripts/ui/glass_panel.gd")
const HUD_THEME := preload("res://assets/ui/themes/simulation_hud_theme.tres")
const SECTIONS := ["General", "Graphics", "Interface", "Controls"]
const QUALITY := ["Low", "Medium", "High", "Custom"]

@onready var display_mode: OptionButton = $Center/Content/DisplayModeRow/DisplayMode
@onready var resolution_option: OptionButton = $Center/Content/ResolutionRow/Resolution
@onready var apply_button: Button = $Center/Content/ApplyButton
@onready var back_button: Button = $Center/Content/BackButton

var draft: Dictionary
var previous_display: Dictionary
var fields: Dictionary
var pages: Array[VBoxContainer]
var status: Label
var panel: PanelContainer
var timeout: Timer
var confirmation: ConfirmationDialog
var remaining := 0
var resolutions: Array[Vector2i]


func _ready() -> void:
	theme = HUD_THEME
	draft = GameSettings.options.duplicate()
	resolutions = GameSettings.available_resolutions()
	$Center/Content.hide()
	panel = PanelContainer.new()
	$Center.add_child(panel)
	Glass.apply(panel)
	var margin := MarginContainer.new()
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	margin.add_child(layout)
	var heading := Label.new()
	heading.text = "Settings"
	heading.add_theme_font_size_override("font_size", 28)
	heading.add_theme_color_override("font_color", Color("#62DFE5"))
	layout.add_child(heading)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(body)
	var navigation := VBoxContainer.new()
	navigation.custom_minimum_size.x = 142
	body.add_child(navigation)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	for index in SECTIONS.size():
		var tab := Button.new()
		tab.text = SECTIONS[index]
		tab.toggle_mode = true
		tab.button_pressed = index == 0
		navigation.add_child(tab)
		tab.pressed.connect(func():
			for page_index in pages.size():
				pages[page_index].visible = page_index == index
				var navigation_button := navigation.get_child(page_index) as Button
				navigation_button.set_pressed_no_signal(page_index == index)
			scroll.scroll_vertical = 0)
		var page := VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		page.add_theme_constant_override("separation", 8)
		scroll.add_child(page)
		page.visible = index == 0
		pages.append(page)
	_build_fields()
	status = _note(layout, "")
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(actions)
	_button(actions, "Reset to defaults", func():
		draft = GameSettings.validated(GameSettings.DEFAULTS)
		_sync_fields())
	_button(actions, "Cancel", close_menu)
	apply_button.reparent(actions, false)
	apply_button.flat = false
	apply_button.text = "Apply"
	apply_button.pressed.connect(_apply)
	back_button.reparent(actions, false)
	back_button.flat = false
	back_button.text = "Back"
	back_button.pressed.connect(close_menu)
	get_viewport().size_changed.connect(_layout_window)
	_layout_window()
	_sync_fields()


func _layout_window() -> void:
	var visible_size := get_viewport_rect().size
	panel.custom_minimum_size = Vector2(minf(940.0, visible_size.x - 32.0), minf(660.0, visible_size.y - 36.0))


func _build_fields() -> void:
	_choices(pages[0], "Language", "language", ["Русский", "English"], ["ru", "en"])
	_note(pages[0], "Changes to language apply to the current game without restarting.")
	_choices(pages[1], "Display mode", "mode", ["Windowed", "Fullscreen", "Borderless"], [0, 1, 2], display_mode)
	var labels: Array[String] = []
	for resolution in resolutions:
		labels.append("%d × %d" % [resolution.x, resolution.y])
	_choices(pages[1], "Resolution", "resolution", labels, resolutions, resolution_option)
	_choices(pages[1], "FPS limit", "fps_limit", ["Unlimited", "30", "60", "120", "144"], GameSettings.FPS_LIMITS)
	_toggle(pages[1], "Vertical sync", "vsync")
	_note(pages[1], "VSync can cap FPS at the monitor refresh rate. The FPS limit can lower it further.")
	_choices(pages[1], "Graphics quality", "preset", QUALITY, [0, 1, 2, 3])
	_choices(pages[1], "Organism detail", "organism_detail", QUALITY.slice(0, 3), [0, 1, 2])
	_choices(pages[1], "Food particle detail", "food_detail", QUALITY.slice(0, 3), [0, 1, 2])
	var water_toggle := CheckButton.new()
	_field(pages[1], "Water effects", water_toggle)
	fields["water_effects_group"] = water_toggle
	water_toggle.toggled.connect(func(enabled: bool):
		for effect in ["bubbles", "suspension", "rays", "ripples", "vignette"]:
			draft[effect] = enabled
		draft.preset = 3
		_sync_fields())
	for pair in [
		["Bubbles", "bubbles"], ["Suspended particles", "suspension"], ["Light rays", "rays"],
		["Water shimmer", "ripples"], ["Vignette", "vignette"], ["Water texture", "water_texture"],
		["Glass panels", "glass"], ["MSAA 4×", "msaa"]
	]:
		_toggle(pages[1], pair[0], pair[1])
	_slider(pages[2], "HUD scale", "hud_scale", 80, 125)
	_slider(pages[2], "Panel opacity", "panel_opacity", 65, 100)
	for pair in [
		["Interface animations", "animations"], ["Show FPS", "show_fps"], ["Control hints", "controls_hint"],
		["Organism trajectory", "trajectory"], ["Selection glow", "selection_glow"]
	]:
		_toggle(pages[2], pair[0], pair[1])
	_note(pages[3], "WASD / arrows: pan  ·  wheel: zoom\nMiddle drag: pan  ·  left click: inspect")


func _field(page: VBoxContainer, title: String, widget: Control) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 35
	page.add_child(row)
	var title_label := _note(row, title)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	widget.custom_minimum_size.x = 150
	if widget.get_parent() == null:
		row.add_child(widget)
	else:
		widget.reparent(row, false)


func _choices(page: VBoxContainer, title: String, key: String, labels: Array, values: Array, existing: OptionButton = null) -> void:
	var choice := existing if existing != null else OptionButton.new()
	_field(page, title, choice)
	for index in labels.size():
		choice.add_item(labels[index])
		choice.set_item_metadata(index, values[index])
	fields[key] = choice
	choice.item_selected.connect(func(index: int):
		_change(key, choice.get_item_metadata(index)))


func _toggle(page: VBoxContainer, title: String, key: String) -> void:
	var toggle := CheckButton.new()
	_field(page, title, toggle)
	fields[key] = toggle
	toggle.toggled.connect(func(value: bool): _change(key, value))


func _slider(page: VBoxContainer, title: String, key: String, minimum: int, maximum: int) -> void:
	var box := HBoxContainer.new()
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 1
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(slider)
	var value_label := _note(box, "")
	value_label.custom_minimum_size.x = 47
	slider.set_meta("caption", value_label)
	_field(page, title, box)
	fields[key] = slider
	slider.value_changed.connect(func(value: float):
		value_label.text = "%d%%" % int(value)
		_change(key, int(value)))


func _note(parent: Control, message: String) -> Label:
	var label := Label.new()
	label.text = message
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("#E1F0F3"))
	parent.add_child(label)
	return label


func _button(parent: Control, title: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = title
	parent.add_child(button)
	button.pressed.connect(callback)


func _change(key: String, value: Variant) -> void:
	draft[key] = value
	if key == "preset":
		GameSettings.quality_options(int(value), draft)
	elif key in GameSettings.QUALITY_KEYS:
		draft.preset = 3
	_sync_fields()


func _sync_fields() -> void:
	for key in fields:
		var widget: Control = fields[key]
		if key == "water_effects_group":
			widget.set_pressed_no_signal(draft.bubbles or draft.suspension or draft.rays or draft.ripples or draft.vignette)
		elif widget is OptionButton:
			for index in widget.item_count:
				if widget.get_item_metadata(index) == draft[key]:
					widget.select(index)
		elif widget is CheckButton:
			widget.set_pressed_no_signal(draft[key])
		elif widget is HSlider:
			widget.set_value_no_signal(draft[key])
			widget.get_meta("caption").text = "%d%%" % draft[key]
	resolution_option.disabled = draft.mode != 0


func _apply() -> void:
	var screen_changed: bool = draft.mode != GameSettings.options.mode or draft.resolution != GameSettings.options.resolution
	var previous := GameSettings.options.duplicate()
	GameSettings.commit(draft, screen_changed)
	if not screen_changed or DisplayServer.get_name() == "headless":
		_save()
		return
	previous_display = previous
	confirmation = ConfirmationDialog.new()
	confirmation.title = tr("Keep display settings?")
	confirmation.ok_button_text = tr("Keep")
	confirmation.cancel_button_text = tr("Revert")
	confirmation.confirmed.connect(_confirm_display)
	confirmation.canceled.connect(_revert_display)
	add_child(confirmation)
	timeout = Timer.new()
	timeout.wait_time = 1
	timeout.timeout.connect(_tick_confirmation)
	add_child(timeout)
	remaining = 12
	_update_countdown()
	preload("res://scripts/ui/dialog_style.gd").apply(confirmation)
	confirmation.popup_centered(Vector2i(460, 160))
	timeout.start()


func _save() -> void:
	status.text = "Settings saved" if GameSettings.save_settings() == OK else "Could not save settings"
	draft = GameSettings.options.duplicate()
	_sync_fields()


func _update_countdown() -> void:
	confirmation.dialog_text = tr("Previous display settings will be restored in %d s.") % remaining


func _tick_confirmation() -> void:
	remaining -= 1
	if remaining <= 0:
		_revert_display()
	else:
		_update_countdown()


func _finish_confirmation() -> void:
	timeout.stop()
	timeout.queue_free()
	confirmation.hide()
	confirmation.queue_free()
	previous_display.clear()


func _confirm_display() -> void:
	_finish_confirmation()
	_save()


func _revert_display() -> void:
	GameSettings.commit(previous_display, true)
	draft = GameSettings.options.duplicate()
	_finish_confirmation()
	_sync_fields()


func close_menu() -> void:
	if not previous_display.is_empty():
		_revert_display()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_menu()
