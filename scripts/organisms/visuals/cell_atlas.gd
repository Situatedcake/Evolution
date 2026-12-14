extends RefCounted

const LIMIT := 96
const EXTENT := 1.65
const MEMBRANE := Color("#a6d8b8")
const SHELL := Color("#98c6d9")
static var textures: Dictionary = {}
static var order: Array[String] = []


static func texture_for(style: PackedInt32Array, lod: int) -> Texture2D:
	var group := clampi(style[9], 1, 3) if style.size() > 9 else 1
	var key := str(lod) + ":" + str(style) if lod > 0 else "silhouette:" + str(group)
	var texture: Texture2D = textures.get(key)
	if texture != null:
		return texture
	texture = _bake(style, lod)
	if order.size() >= LIMIT:
		textures.erase(order.pop_front())
	textures[key] = texture
	order.append(key)
	return texture


static func _bake(style: PackedInt32Array, lod: int) -> Texture2D:
	var size := [40, 76, 128, 288][lod] as int
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var group := clampi(style[9], 1, 3) if style.size() > 9 else 1
	var body_dark := Color("#237177")
	var body_light := Color("#94e8e2")
	var membrane_tint := Color("#9fe4df")
	if group == 2:
		body_dark = Color("#527835")
		body_light = Color("#c8eaa1")
		membrane_tint = Color("#c6e7a5")
	elif group == 3:
		body_dark = Color("#96504c")
		body_light = Color("#efb49a")
		membrane_tint = Color("#f0bd9e")
	var step := EXTENT * 2.0 / size
	var phase := float(style[0]) * 0.79 if lod > 0 else 0.0
	var pseudopodia := float(style[2]) if lod > 0 else 0.0
	var rim_width := 0.038 + float(style[1]) * 0.006 if lod > 0 else 0.055
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5) * step - Vector2.ONE * EXTENT
			var radius := p.length()
			var angle := p.angle()
			var lobes := 0.07 * sin(angle * 3.0 + phase) + 0.035 * cos(angle * 5.0 - phase)
			var front := pow(maxf(0.0, cos(angle - 0.17)), 7.0)
			var side := pow(maxf(0.0, cos(angle + 1.05)), 9.0)
			var boundary := 0.97 + lobes + pseudopodia * (0.075 * front + 0.037 * side)
			var distance := boundary - radius
			if distance < -0.22:
				continue
			var alpha := smoothstep(-step, step * 0.6, distance)
			var depth := clampf(distance * 1.35, 0.0, 1.0)
			var light := clampf(0.64 - p.dot(Vector2(0.32, 0.46)), 0.18, 1.0)
			var grain := float((x * 73 ^ y * 157 ^ x * y * 7) & 31) / 31.0 - 0.5
			var clarity := lerpf(0.46, 0.70, depth) + grain * (0.055 if lod >= 2 else 0.015)
			var color := body_dark.lerp(body_light, light * 0.66 + depth * 0.22)
			var lining := 1.0 - smoothstep(rim_width, rim_width + step, distance)
			color = color.lerp(membrane_tint, clampf(lining * (0.53 + 0.25 * light), 0.0, 1.0))
			var inset := 1.0 - smoothstep(step * 0.4, step * 1.5, absf(distance - rim_width * 1.45))
			color = color.lerp(membrane_tint.lightened(0.3), inset * 0.36 if lod > 0 else 0.0)
			color.a = alpha * clampf(clarity + 0.25 * lining, 0.0, 0.9)
			if lod > 0 and style[4] > 0:
				var shell_offset := 0.055 + float(style[4]) * 0.013
				var shell := 1.0 - smoothstep(step * 0.45, step * 1.7, absf(distance + shell_offset))
				color = color.blend(Color(SHELL, shell * 0.76))
			if lod > 0 and style[3] > 0:
				var rays := 11.0 + style[3] * 2.0
				var comb := 1.0 - smoothstep(0.025, 0.18, absf(fract(angle / TAU * rays + radius * 2.1) - 0.5))
				var cilia := smoothstep(-0.15 - float(style[3]) * 0.014, -0.025, distance) * (1.0 - smoothstep(-0.035, step, distance))
				color = color.blend(Color("#c5dad6") * Color(1, 1, 1, comb * cilia * 0.78))
			if lod >= 2 and distance > 0.10:
				var scattering := exp(-15.0 * p.distance_squared_to(Vector2(-0.46, -0.43)))
				color = color.blend(Color(0.82, 0.98, 0.96, scattering * 0.15))
			if color.a > 0.001:
				image.set_pixel(x, y, color)
	if lod > 0:
		_stamp(image, step, Vector2(-0.15, 0.06), Vector2(0.34, 0.30), 0.2, Color("#6a579e"), Color("#c1acf1"), Color("#342e64"), 0)
		var total := 2 + style[7] * 2
		if lod == 1:
			total = mini(total, 3)
		for index in total:
			var angle := phase + TAU * (float(index) / total) + 0.15
			var point := Vector2.from_angle(angle) * (0.58 + 0.095 * sin(float(index) * 5.1 + phase))
			_stamp(image, step, point, Vector2(0.17, 0.070), angle + PI * 0.55, Color("#af6351"), Color("#f6c887"), Color("#7d433e"), 1)
		var vacuoles := mini(2 + style[8], 5) if lod >= 2 else 2
		for index in vacuoles:
			var angle := phase + TAU * (float(index) + 0.46) / vacuoles
			var point := Vector2.from_angle(angle) * (0.56 + 0.11 * cos(float(index) * 3.7))
			_stamp(image, step, point, Vector2(0.105, 0.105), angle, Color("#438c96"), Color("#bce9e6"), Color("#28545e"), 2)
		for index in style[6]:
			var angle := phase + TAU * (float(index) + 0.28) / style[6]
			var point := Vector2.from_angle(angle) * 0.68
			_stamp(image, step, point, Vector2(0.15, 0.087), angle + PI / 2.0, Color("#3d995d"), Color("#99df83"), Color("#266948"), 3)
		if style[5] > 0:
			var eye := 0.105 + float(style[5]) * 0.012
			_stamp(image, step, Vector2(0.71, -0.16), Vector2(eye, eye * 0.82), -0.15, Color("#d89c49"), Color("#ffde8a"), Color("#8a555d"), 0)
	return ImageTexture.create_from_image(image)


static func _stamp(image: Image, step: float, point: Vector2, radii: Vector2, angle: float,
		mid: Color, rim: Color, dark: Color, pattern: int) -> void:
	var center := (point + Vector2.ONE * EXTENT) / step
	var reach := ceili((maxf(radii.x, radii.y) + step) / step)
	var bounds := image.get_width()
	for y in range(maxi(0, floori(center.y) - reach), mini(bounds, ceili(center.y) + reach)):
		for x in range(maxi(0, floori(center.x) - reach), mini(bounds, ceili(center.x) + reach)):
			var p := ((Vector2(x + 0.5, y + 0.5) - center) * step).rotated(-angle) / radii
			var d := p.length()
			if d > 1.14 or image.get_pixel(x, y).a < 0.15:
				continue
			var edge := smoothstep(0.69, 0.99, d)
			var light := clampf(0.49 - p.dot(Vector2(0.24, 0.36)), 0.0, 1.0)
			var color := dark.lerp(mid, 0.35 + light * 0.62)
			if pattern == 0:
				var core_distance := (p + Vector2(0.18, 0.13)).length()
				var core := 1.0 - smoothstep(0.28, 0.35, core_distance)
				var halo := 1.0 - smoothstep(0.02, 0.064, absf(core_distance - 0.36))
				color = color.lerp(dark.darkened(0.22), core * 0.91).lerp(rim, halo * 0.31)
			elif pattern == 1:
				# Wavy cristae inside a double boundary, not simple stripes.
				var ridge := absf(sin(p.x * 12.0 + sin(p.y * 3.2) * 1.35))
				var folds := (1.0 - smoothstep(0.12, 0.36, ridge)) * (1.0 - smoothstep(0.66, 0.82, d))
				var inner_rim := 1.0 - smoothstep(0.035, 0.095, absf(d - 0.73))
				color = color.lerp(dark, folds * 0.85).lerp(rim, inner_rim * 0.5)
			elif pattern == 3:
				var stacks := 0.5 + 0.5 * sin(p.x * 15.0)
				color = color.lerp(rim, smoothstep(0.55, 0.88, stacks) * (1.0 - edge) * 0.65)
			else:
				var glint := 1.0 - smoothstep(0.12, 0.32, (p + Vector2(0.34, 0.34)).length())
				color = color.lerp(dark, (1.0 - edge) * 0.47).lerp(rim, glint * 0.8)
			color = color.lerp(rim, edge * (0.42 + light * 0.48))
			color.a = (1.0 - smoothstep(0.89, 1.12, d)) * 0.89
			image.set_pixel(x, y, image.get_pixel(x, y).blend(color))


static func fract(value: float) -> float:
	return value - floorf(value)
