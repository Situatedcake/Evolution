extends Control

signal confirmed(configuration: Dictionary)
signal canceled

const Rules := preload("res://scripts/core/world_configuration.gd")
const HUD_THEME := preload("res://assets/ui/themes/simulation_hud_theme.tres")
const Glass := preload("res://scripts/ui/glass_panel.gd")
const TEXTS := {
	"title": ["World configuration", "Настройки мира"],
	"subtitle": ["EVOLUTION / NEW SIMULATION", "EVOLUTION / НОВАЯ СИМУЛЯЦИЯ"],
	"preset": ["World preset", "Пресет мира"],
	"demo": ["Demonstration (seed 52)", "Демонстрационный (seed 52)"],
	"small": ["Small", "Малый"],
	"standard": ["Standard", "Стандартный"],
	"experimental": ["Experimental", "Экспериментальный"],
	"custom": ["Custom", "Пользовательский"],
	"seed": ["World seed (0–2147483647)", "Seed мира (0–2147483647)"],
	"random": ["Random", "Случайный"],
	"limit": ["Population limit", "Предел популяции"],
	"population": ["Initial ecosystem", "Начальная экосистема"],
	"player": ["Player lineage", "Линия игрока"],
	"passive": ["Passive organisms", "Мирные организмы"],
	"predator": ["Predators", "Хищники"],
	"cannibalism": ["Cannibalism", "Каннибализм"],
	"cannibalism_note": ["Experimental. After 20 s of hunger without other food, hunters may attack smaller members of their own lineage. Close relatives are excluded.", "Экспериментальная опция. После 20 с голода при отсутствии другой пищи хищники могут нападать на более мелких особей своей линии, кроме близких родственников."],
	"food": ["Initial food abundance", "Начальное изобилие пищи"],
	"low": ["Low (65%)", "Низкое (65%)"],
	"normal": ["Normal (100%)", "Нормальное (100%)"],
	"high": ["High (135%, capped)", "Высокое (135%, с ограничением)"],
	"food_note": ["Changes initial resource stocks and local capacity, not feeding or regeneration rules.", "Меняет начальные запасы и локальную ёмкость, но не правила питания и восстановления."],
	"distribution": ["Initial distribution", "Начальное расселение"],
	"local": ["Local (legacy demonstration)", "Локальное (старый демо-сценарий)"],
	"colonies": ["Distributed colonies", "Распределённые колонии"],
	"uniform": ["Dispersed (individual cells)", "Равномерное (отдельные клетки)"],
	"safe_start": ["Safe starting area", "Безопасная стартовая область"],
	"distribution_note": ["Predators start in small groups away from prey. Safe start also keeps them away from the player at the start.", "Хищники появляются небольшими группами вдали от добычи. Безопасный старт дополнительно отдаляет их от игрока в начале симуляции."],
	"local_note": ["Original local placement. Safe start is unavailable in this mode.", "Исходное локальное размещение. Безопасный старт в этом режиме недоступен."],
	"total": ["Initial population: %d / %d", "Начальная популяция: %d / %d"],
	"reserve": ["Free slots for reproduction: %d", "Свободных мест для размножения: %d"],
	"bad_seed": ["Enter an integer seed from 0 to 2147483647.", "Введите целое число от 0 до 2147483647."],
	"overflow": ["Initial population exceeds the limit. Reduce the counts or raise the limit.", "Начальная численность превышает предел. Уменьшите численность или увеличьте предел."],
	"full": ["No free slots for reproduction at the start.", "На старте нет свободных мест для размножения."],
	"warning": ["High population limits are experimental and may slow simulation time.", "Высокие пределы популяции экспериментальны и могут замедлять симуляцию."],
	"ok": ["Configuration is valid.", "Конфигурация допустима."],
	"back": ["Back to genome", "Назад к геному"],
	"start": ["Start simulation", "Начать симуляцию"],
}

var initial_demo := false
var _rng := RandomNumberGenerator.new()
var _translations: Array[Translation] = []
var _preset: OptionButton
var _seed: LineEdit
var _limit: OptionButton
var _food: OptionButton
var _distribution: OptionButton
var _safe_start: CheckButton
var _cannibalism: CheckButton
var _distribution_note: Label
var _counts: Dictionary = {}
var _count_labels: Dictionary = {}
var _total: Label
var _reserve: Label
var _status: Label
var _start: Button
var _syncing := false
var _closing := false


func _ready() -> void:
	_rng.randomize()
	_register_translations()
	theme = HUD_THEME
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.018, 0.045, 0.065, 0.82)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	add_child(panel)
	panel.anchor_left = 0.16
	panel.anchor_right = 0.84
	panel.anchor_top = 0.06
	panel.anchor_bottom = 0.94
	panel.offset_left = 0
	panel.offset_right = 0
	panel.offset_top = 0
	panel.offset_bottom = 0
	Glass.apply(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)
	_label(layout, _t("subtitle"), 14, Color("#9EB3BE"))
	_label(layout, _t("title"), 28, Color("#62DFE5"))
	layout.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	layout.add_child(scroll)
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_right", 10)
	scroll.add_child(inset)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	inset.add_child(content)
	_preset = _options(content, "preset", ["demo", "small", "standard", "experimental", "custom"])
	_preset.item_selected.connect(_select_preset)
	_label(content, _t("seed"), 18)
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	content.add_child(seed_row)
	_seed = LineEdit.new()
	_seed.max_length = 10
	_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(_seed)
	_seed.text_changed.connect(func(_value: String): _changed())
	_button(seed_row, "random", func():
		_seed.text = str(_random_seed())
		_changed())
	_limit = OptionButton.new()
	_label(content, _t("limit"), 18)
	content.add_child(_limit)
	for value: int in Rules.LIMITS:
		_limit.add_item(str(value), value)
	_limit.item_selected.connect(func(_index: int): _changed())
	content.add_child(HSeparator.new())
	_label(content, _t("population"), 22, Color("#62DFE5"))
	_count_slider(content, "player", 5, 100, Color("#94E8E2"))
	_count_slider(content, "passive", 0, 300, Color("#C8EAA1"))
	_count_slider(content, "predator", 0, 40, Color("#EFB49A"))
	_cannibalism = CheckButton.new()
	_cannibalism.name = "Cannibalism"
	_cannibalism.text = _t("cannibalism")
	content.add_child(_cannibalism)
	_cannibalism.toggled.connect(func(_value: bool): _changed())
	_label(content, _t("cannibalism_note"), 14, Color("#9EB3BE"))
	_food = _options(content, "food", ["low", "normal", "high"])
	_food.item_selected.connect(func(_index: int): _changed())
	_label(content, _t("food_note"), 14, Color("#9EB3BE"))
	_distribution = _options(content, "distribution", ["local", "colonies", "uniform"])
	_distribution.item_selected.connect(_distribution_changed)
	_safe_start = CheckButton.new()
	_safe_start.text = _t("safe_start")
	content.add_child(_safe_start)
	_safe_start.toggled.connect(func(_value: bool): _changed())
	_distribution_note = _label(content, "", 14, Color("#9EB3BE"))
	_total = _label(content, "", 22, Color("#E1F0F3"))
	_reserve = _label(content, "", 18, Color("#9EB3BE"))
	_status = _label(layout, "", 16, Color("#9EB3BE"))
	layout.add_child(HSeparator.new())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	layout.add_child(footer)
	var back := _button(footer, "back", _cancel)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start = _button(footer, "start", _confirm)
	_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var active := StyleBoxFlat.new()
	active.bg_color = Color("#246D7D")
	active.border_color = Color("#82B5C4")
	active.set_border_width_all(1)
	active.set_corner_radius_all(8)
	active.content_margin_left = 12
	active.content_margin_right = 12
	_start.add_theme_stylebox_override("normal", active)
	_select_preset(0 if initial_demo else 2)
	back.grab_focus()


func _register_translations() -> void:
	for i in 2:
		var translation := Translation.new()
		translation.locale = "en" if i == 0 else "ru"
		for key: String in TEXTS:
			translation.add_message(StringName("world_config." + key), TEXTS[key][i])
		TranslationServer.add_translation(translation)
		_translations.append(translation)


func _exit_tree() -> void:
	for translation in _translations:
		TranslationServer.remove_translation(translation)


func _t(key: String) -> String:
	return tr(StringName("world_config." + key))


func _label(parent: Control, text_value: String, font_size: int, color: Color = Color("#E1F0F3")) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _options(parent: Control, title_key: String, keys: Array) -> OptionButton:
	_label(parent, _t(title_key), 18)
	var option := OptionButton.new()
	for key: String in keys:
		option.add_item(_t(key))
	parent.add_child(option)
	return option


func _button(parent: Control, key: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = _t(key)
	button.custom_minimum_size.y = 42
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _count_slider(parent: Control, key: String, minimum: int, maximum: int, color: Color) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	_label(row, _t(key), 18, color)
	var number := Label.new()
	number.custom_minimum_size.x = 50
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.add_theme_color_override("font_color", color)
	row.add_child(number)
	_count_labels[key] = number
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 1
	slider.custom_minimum_size.y = 24
	parent.add_child(slider)
	_counts[key] = slider
	slider.value_changed.connect(func(_value: float): _changed())


func _random_seed() -> int:
	return _rng.randi_range(0, 2147483647)


func _select_preset(index: int) -> void:
	if index == 4:
		_refresh()
		return
	_syncing = true
	var config := Rules.preset(index, _random_seed())
	_preset.select(index)
	_seed.text = str(config.seed)
	_limit.select(Rules.LIMITS.find(config.limit))
	_food.select(config.food)
	_distribution.select(config.distribution)
	_safe_start.set_pressed_no_signal(config.safe_start)
	_cannibalism.set_pressed_no_signal(config.cannibalism_enabled)
	_update_distribution_controls()
	for key in _counts:
		_counts[key].value = config[key]
	_syncing = false
	_refresh()


func _configuration() -> Dictionary:
	var seed_text := _seed.text.strip_edges()
	return {
		"seed": int(seed_text) if seed_text.is_valid_int() else -1,
		"limit": _limit.get_selected_id(),
		"player": int(_counts.player.value),
		"passive": int(_counts.passive.value),
		"predator": int(_counts.predator.value),
		"food": _food.selected,
		"distribution": _distribution.selected,
		"safe_start": _safe_start.button_pressed,
		"cannibalism_enabled": _cannibalism.button_pressed,
	}


func _update_distribution_controls() -> void:
	var is_local := _distribution.selected == Rules.DISTRIBUTION_DEMO
	_safe_start.disabled = is_local
	if is_local:
		_safe_start.set_pressed_no_signal(false)
	_distribution_note.text = _t("local_note" if is_local else "distribution_note")


func _distribution_changed(_index: int) -> void:
	if _distribution.selected != Rules.DISTRIBUTION_DEMO and _safe_start.disabled:
		_safe_start.set_pressed_no_signal(true)
	_update_distribution_controls()
	_changed()


func _changed() -> void:
	if _syncing:
		return
	_preset.select(4)
	_refresh()


func _refresh() -> void:
	var config := _configuration()
	for key in _count_labels:
		_count_labels[key].text = str(config[key])
	var total := Rules.initial_count(config)
	var reserve: int = int(config.limit) - total
	_total.text = _t("total") % [total, config.limit]
	_reserve.text = _t("reserve") % maxi(0, reserve)
	var valid := Rules.is_valid(config)
	_start.disabled = not valid
	var message := "ok"
	if config.seed < 0 or config.seed > 2147483647:
		message = "bad_seed"
	elif reserve < 0:
		message = "overflow"
	elif reserve == 0:
		message = "full"
	elif config.limit >= 500:
		message = "warning"
	_status.text = _t(message)
	_status.add_theme_color_override("font_color", Color("#E38282") if not valid else (Color("#E7CA76") if message != "ok" else Color("#78D99A")))


func _confirm() -> void:
	if _closing:
		return
	var config := _configuration()
	if not Rules.is_valid(config):
		_refresh()
		return
	_closing = true
	confirmed.emit(config)


func _cancel() -> void:
	if _closing:
		return
	_closing = true
	canceled.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _closing:
		# Let an open OptionButton popup handle Escape first.
		for option in [_preset, _limit, _food, _distribution]:
			if is_instance_valid(option) and option.get_popup().visible:
				return
		get_viewport().set_input_as_handled()
		_cancel()
