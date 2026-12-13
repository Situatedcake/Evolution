
extends RefCounted

const HUD_THEME = preload(
	"res://assets/ui/themes/simulation_hud_theme.tres"
)

const FONT = preload(
	"res://assets/fonts/Inter-Regular.ttf"
)


static func apply(dialog: ConfirmationDialog) -> void:
	var theme := HUD_THEME.duplicate() as Theme

	theme.default_font = FONT
	theme.default_font_size = 18

	# Основная панель
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#102B39")
	panel.border_color = Color("#528796")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(12)

	panel.content_margin_left = 24
	panel.content_margin_right = 24
	panel.content_margin_top = 20
	panel.content_margin_bottom = 20

	theme.set_stylebox(
		"panel", "AcceptDialog", panel
	)

	# Рамка и заголовок окна
	var frame := panel.duplicate() as StyleBoxFlat
	frame.bg_color = Color("#193D49")
	frame.expand_margin_top = 40

	theme.set_stylebox(
		"embedded_border", "Window", frame
	)

	theme.set_stylebox(
		"embedded_unfocused_border", "Window", frame
	)

	theme.set_font("title_font", "Window", FONT)
	theme.set_font_size("title_font_size", "Window", 20)
	theme.set_constant("title_height", "Window", 40)
	theme.set_constant("close_h_offset", "Window", 30)
	theme.set_constant("close_v_offset", "Window", 28)
	theme.set_color(
		"title_color", "Window", Color("#E1F0F3")
	)

	# Текст
	theme.set_font_size("font_size", "Label", 20)
	theme.set_color(
		"font_color", "Label", Color("#D5E9EC")
	)
	panel.corner_radius_top_left = 0
	panel.corner_radius_top_right = 0

	# Кнопки
	theme.set_font_size("font_size", "Button", 19)

	theme.set_constant(
		"buttons_min_width", "AcceptDialog", 150
	)

	theme.set_constant(
		"buttons_min_height", "AcceptDialog", 42
	)

	theme.set_constant(
		"buttons_separation", "AcceptDialog", 16
	)

	# Подсветка фокуса клавиатуры
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("#62DFE5")
	focus.set_border_width_all(1)
	focus.set_corner_radius_all(8)

	theme.set_stylebox("focus", "Button", focus)

	dialog.theme = theme
	dialog.transparent_bg = true
	dialog.min_size = Vector2i(460, 150)
	dialog.dialog_autowrap = true
	dialog.unresizable = true
