extends Control

const SIZE := Vector2(960, 540)
const PHASES := ["Morning", "Day", "Evening", "Night"]
const TINTS := [Color("#ffd3ab"), Color.WHITE, Color("#ecad83"), Color("#4b638c")]
const WEATHER := ["Clear", "Rain", "Snow", "Wind"]
var elapsed := 22.0
var weather := 0
var weather_after := 8.0
var weather_strength := 0.0
var previous_weather := 0
var rng := RandomNumberGenerator.new()
var motes: Array[Vector3] = []
var courtyard: Texture2D
var lighting: ShaderMaterial
var scenery: TextureRect
var animate_weather := true
var protected_header := Rect2()
var protected_dialog := Rect2()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/arcade/plaza.png"):
		courtyard = load("res://assets/arcade/plaza.png")
		scenery = TextureRect.new()
		scenery.texture = courtyard
		scenery.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		scenery.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		scenery.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		scenery.show_behind_parent = true
		scenery.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lighting = ShaderMaterial.new()
		lighting.shader = preload("res://assets/courtyard_light.gdshader")
		scenery.material = lighting
		add_child(scenery)
		scenery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rng.randomize()
	weather = rng.randi_range(0, WEATHER.size() - 1)
	for index in 160:
		motes.append(Vector3(rng.randf_range(0, 980), rng.randf_range(0, 560), rng.randf()))

func _process(delta: float) -> void:
	elapsed += delta
	weather_after -= delta
	if weather_after <= 0.0:
		previous_weather = weather
		weather = (weather + rng.randi_range(1, WEATHER.size() - 1)) % WEATHER.size()
		weather_after = rng.randf_range(14.0, 25.0)
		weather_strength = 0.0
	weather_strength = minf(1.0, weather_strength + delta)
	queue_redraw()

func set_art(texture: Texture2D, animate: bool) -> void:
	scenery.texture = texture
	scenery.material = lighting if animate else null
	animate_weather = animate
	protected_header = Rect2()
	protected_dialog = Rect2()

func protect_interface(header: Rect2, dialog: Rect2) -> void:
	protected_header = header
	protected_dialog = dialog
	lighting.set_shader_parameter("protected_header", shader_rect(header))
	lighting.set_shader_parameter("protected_dialog", shader_rect(dialog))

func shader_rect(rect: Rect2) -> Vector4:
	return Vector4(rect.position.x / SIZE.x, rect.position.y / SIZE.y, rect.end.x / SIZE.x, rect.end.y / SIZE.y)

func allows_weather(rect: Rect2) -> bool:
	return rect.position.y >= 28.0 and not protected_header.intersects(rect) and not protected_dialog.intersects(rect)

func phase() -> String:
	return PHASES[int(elapsed / 22.0) % PHASES.size()]

func conditions() -> String:
	return "%s   /   %s" % [phase(), WEATHER[weather]]

func _draw() -> void:
	if not animate_weather:
		return
	var cycle := elapsed / 22.0
	var phase_index := int(cycle) % PHASES.size()
	var transition := smoothstep(0.65, 1.0, fposmod(cycle, 1.0))
	var tint: Color = TINTS[phase_index].lerp(TINTS[(phase_index + 1) % PHASES.size()], transition)
	var night := (1.0 - transition if phase_index == 3 else transition if phase_index == 2 else 0.0)
	var daylight_levels := [0.46, 0.0, 0.0, 0.0]
	var daylight := lerpf(daylight_levels[phase_index], daylight_levels[(phase_index + 1) % PHASES.size()], transition)
	if lighting:
		lighting.set_shader_parameter("illumination", tint)
		lighting.set_shader_parameter("daylight", daylight)
		lighting.set_shader_parameter("night", night)
	else:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#293765") * tint)
	lighting.set_shader_parameter("weather_haze", lerpf([0.0, 0.20, 0.24, 0.06][previous_weather], [0.0, 0.20, 0.24, 0.06][weather], weather_strength))
	for band in 3:
		var x := snappedf(fposmod(elapsed * (6 + band) + band * 211, 1100.0) - 100, 2)
		var y := 38.0 + band * 17
		if not allows_weather(Rect2(x, y - 12, 108, 18)):
			continue
		var cloud := Color(0.84, 0.91, 1.0, 0.09)
		draw_rect(Rect2(x, y, 108, 6), cloud)
		draw_rect(Rect2(x + 19, y - 6, 62, 6), cloud)
		draw_rect(Rect2(x + 42, y - 12, 31, 6), cloud)
	if night > 0.0:
		for i in 32:
			var star := motes[i]
			var glint := Rect2(182 + fposmod(star.x, 595), 25 + fposmod(star.y, 160), 2, 2)
			if not allows_weather(glint):
				continue
			draw_rect(glint,
				Color(0.87, 0.94, 1.0, night * (0.53 + 0.39 * sin(elapsed * 2 + i))))
	_draw_weather(previous_weather, 1.0 - weather_strength)
	_draw_weather(weather, weather_strength)

func _draw_weather(mode: int, strength: float) -> void:
	if strength <= 0:
		return
	for mote in motes:
		var speed: float = [15.0, 392.0, 39.0, 45.0][mode] * (0.6 + mote.z)
		var point := Vector2(fposmod(mote.x * size.x / SIZE.x + elapsed * ([9.0, -117.0, 18.0, 158.0][mode]), size.x + 20),
			fposmod(mote.y * size.y / SIZE.y + elapsed * speed, size.y + 20)).snapped(Vector2(2, 2))
		if not allows_weather(Rect2(point - Vector2(4, 0), Vector2(8, 15))):
			continue
		match mode:
			0:
				if mote.z > 0.89 and point.y > 260:
					draw_rect(Rect2(point, Vector2(2, 2)), Color(1, 0.89, 0.54, 0.6 * strength))
			1:
				draw_line(point, point + Vector2(-4, 14), Color(0.63, 0.81, 1, 0.56 * strength), 1.5)
			2:
				draw_rect(Rect2(point, Vector2.ONE * (2 if mote.z < 0.7 else 3)), Color(0.9, 0.95, 1, 0.75 * strength))
			3:
				if mote.z > 0.64:
					draw_rect(Rect2(point, Vector2(4, 2)), Color(1, 0.73, 0.34, 0.72 * strength))












