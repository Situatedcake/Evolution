extends Node2D

const CHUNK := 192.0
var world_seed := 0
var extent := Vector2.ZERO
var _limits := Rect2i(-1, -1, 0, 0)
var _enabled := false

func _process(_delta: float) -> void:
	var enabled: bool = GameSettings.options.suspension and GameSettings.options.food_detail > 0
	if not enabled:
		if _enabled:
			_enabled = false
			queue_redraw()
		return
	if extent == Vector2.ZERO:
		return
	var view := get_canvas_transform().affine_inverse()
	var a := (view * Vector2.ZERO).clamp(Vector2.ZERO, extent)
	var b := (view * get_viewport_rect().size).clamp(Vector2.ZERO, extent)
	var first := Vector2i((a / CHUNK).floor())
	var last := Vector2i((b / CHUNK).floor())
	var limits := Rect2i(first, last - first + Vector2i.ONE)
	if not _enabled or limits != _limits:
		_enabled = true
		_limits = limits
		queue_redraw()

func _draw() -> void:
	if not _enabled:
		return
	# Private deterministic RNG, no global RNG or biological grid writes.
	var rng := RandomNumberGenerator.new()
	for y in range(_limits.position.y, _limits.end.y):
		for x in range(_limits.position.x, _limits.end.x):
			rng.seed = world_seed + x * 73856093 + y * 19349663 + 2719
			if rng.randf() > 0.64:
				continue
			var p := (Vector2(x, y) + Vector2(rng.randf(), rng.randf())) * CHUNK
			if not Rect2(Vector2.ZERO, extent).has_point(p):
				continue
			var angle := rng.randf() * TAU
			var direction := Vector2.from_angle(angle)
			var length := rng.randf_range(9.0, 28.0)
			var tint := Color(0.65, 0.73, 0.64, 0.12)
			if rng.randf() < 0.5:
				var points := PackedVector2Array([p, p + direction * length * 0.45 + direction.orthogonal() * 3.0,
					p + direction * length])
				draw_polyline(points, tint, 1.0, true)
			else:
				var points := PackedVector2Array([p, p + direction * length * 0.5,
					p + direction * length * 0.28 + direction.orthogonal() * 5.0])
				draw_colored_polygon(points, tint)
