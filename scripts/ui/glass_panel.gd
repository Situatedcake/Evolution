extends RefCounted

const SHADER := preload("res://assets/shaders/glass_panel.gdshader")


static func apply(panel: Control, radius: float = 12.0) -> void:
	var original := panel.get_theme_stylebox("panel")
	var spacing := StyleBoxEmpty.new()
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		spacing.set_content_margin(side, original.get_margin(side))
	panel.add_theme_stylebox_override("panel", spacing)
	# A Node2D wrapper keeps the backdrop out of Container layout.
	var backdrop := Node2D.new()
	backdrop.name = "GlassBackdrop"
	backdrop.show_behind_parent = true
	panel.add_child(backdrop)
	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glass := ShaderMaterial.new()
	glass.shader = SHADER
	glass.set_shader_parameter("corner_radius", radius)
	surface.material = glass
	backdrop.add_child(surface)
	var flat := ColorRect.new()
	flat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(flat)
	var update_quality := func():
		var opacity := float(GameSettings.options.panel_opacity) / 100.0
		glass.set_shader_parameter("opacity", opacity)
		surface.visible = GameSettings.options.glass
		flat.visible = not surface.visible
		flat.color = Color(0.063, 0.169, 0.224, opacity)
	GameSettings.settings_changed.connect(update_quality)
	backdrop.tree_exiting.connect(func(): GameSettings.settings_changed.disconnect(update_quality))
	update_quality.call()
	var resize := func():
		surface.size = panel.size
		flat.size = panel.size
		glass.set_shader_parameter("panel_size", panel.size.max(Vector2.ONE))
	panel.resized.connect(resize)
	resize.call()


static func fade(panel: Control, opening: bool) -> void:
	var previous: Tween = panel.get_meta("visibility_transition", null) if panel.has_meta("visibility_transition") else null
	if previous != null:
		previous.kill()
	if not GameSettings.options.animations:
		panel.modulate.a = 1.0
		panel.visible = opening
		return
	if opening and not panel.visible:
		panel.modulate.a = 0.0
		panel.show()
	elif not panel.visible:
		return
	var transition := panel.create_tween().set_trans(Tween.TRANS_SINE).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	panel.set_meta("visibility_transition", transition)
	transition.tween_property(panel, "modulate:a", 1.0 if opening else 0.0, 0.16)
	if not opening:
		transition.tween_callback(panel.hide)
