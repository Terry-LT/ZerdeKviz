extends Polygon2D

# Each pose records the head, torso, left hand and right hand in that order.
const READY := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
const PENGUIN_KEYS := [
	READY,
	[Vector2(1, -2), Vector2(0, -2), Vector2(2, 1), Vector2(-1, -2)],
	[Vector2(1, -3), Vector2(0, -3), Vector2(3, 0), Vector2(-2, -3)],
	[Vector2(0, -1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, -1)],
	[Vector2(-1, 1), Vector2(0, 1), Vector2(-1, -1), Vector2(1, 1)],
]
const KOALA_KEYS := [
	READY,
	[Vector2(-1, -1), Vector2(0, -2), Vector2(-1, -2), Vector2(1, 0)],
	[Vector2(-1, -2), Vector2(0, -3), Vector2(-2, -4), Vector2(1, -2)],
	[Vector2(0, -1), Vector2(0, -1), Vector2(-1, -2), Vector2(0, -1)],
	[Vector2(1, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1)],
]
const KEY_TIME := 0.39

var rest := PackedVector2Array()
var joint_groups := PackedInt32Array()
var keys: Array
var elapsed := 0.0
var entrance := 0.0
var entrance_direction := 0.0
var action_running := false
var action_time := 0.0
var action_strikes := false
var action_direction := 0.0

func configure(art: Texture2D, art_rect: Rect2, bounds: Rect2, joints: Array, boss: bool,
		enter_from := 0.0) -> void:
	texture = art
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	keys = KOALA_KEYS if boss else PENGUIN_KEYS
	elapsed = 0.56 if boss else 0.0
	entrance_direction = enter_from

	# Keep the patch edges and stance fixed. Interior control points follow joints.
	for i in 7:
		var y := lerpf(bounds.position.y, bounds.end.y, i / 6.0)
		add_point(Vector2(bounds.position.x, y), -1)
		add_point(Vector2(bounds.end.x, y), -1)
	for i in range(1, 7):
		var x := lerpf(bounds.position.x, bounds.end.x, i / 7.0)
		add_point(Vector2(x, bounds.position.y), -1)
		add_point(Vector2(x, bounds.end.y), -1)
	for group in joints.size():
		var box: Rect2 = joints[group]
		add_point(box.get_center(), group)
		add_point(box.position, group)
		add_point(Vector2(box.end.x, box.position.y), group)
		add_point(Vector2(box.position.x, box.end.y), group)
		add_point(box.end, group)

	polygon = rest
	var source_uv := PackedVector2Array()
	for point in rest:
		source_uv.append((point - art_rect.position) / art_rect.size * art.get_size())
	uv = source_uv
	var indices := Geometry2D.triangulate_delaunay(rest)
	var faces: Array[PackedInt32Array] = []
	for index in range(0, indices.size(), 3):
		faces.append(indices.slice(index, index + 3))
	polygons = faces

func add_point(point: Vector2, group: int) -> void:
	rest.append(point)
	joint_groups.append(group)

func play_action(strikes: bool, direction: float) -> void:
	action_running = true
	action_time = 0.0
	action_strikes = strikes
	action_direction = direction

func _process(delta: float) -> void:
	elapsed += delta
	entrance += delta
	var key_position := elapsed / KEY_TIME
	var key_index := int(key_position) % keys.size()
	var next_index := (key_index + 1) % keys.size()
	var weight := smoothstep(0.0, 1.0, fposmod(key_position, 1.0))
	var offsets: Array[Vector2] = []
	for group in 4:
		offsets.append(keys[key_index][group].lerp(keys[next_index][group], weight))
	var slide := entrance_direction * (1.0 - smoothstep(0.0, 0.40, entrance))
	for group in 4:
		offsets[group].x += slide
	if action_running:
		action_time += delta
		apply_action(offsets)
	var frame := rest.duplicate()
	for index in rest.size():
		var group := joint_groups[index]
		if group >= 0:
			frame[index] += offsets[group].round()
	polygon = frame

func apply_action(offsets: Array[Vector2]) -> void:
	var progress := action_time / 0.52
	if progress >= 1.0:
		action_running = false
		return
	if action_strikes:
		var windup := 1.0 - smoothstep(0.0, 0.17, absf(progress - 0.15))
		var thrust := 1.0 - smoothstep(0.0, 0.26, absf(progress - 0.42))
		var forward := action_direction * (10.0 * thrust - 3.0 * windup)
		var hand := 3 if action_direction > 0 else 2
		offsets[hand] += Vector2(forward, -4.0 * thrust)
		offsets[0] += Vector2(forward * 0.42, 0.0)
		offsets[1] += Vector2(forward * 0.58, thrust * 2.0)
	else:
		var flinch := 1.0 - smoothstep(0.0, 0.40, absf(progress - 0.53))
		offsets[0] += Vector2(8.0 * action_direction, -4.0) * flinch
		offsets[1] += Vector2(5.0 * action_direction, -1.0) * flinch
		offsets[2] += Vector2(-2.0, -4.0) * flinch
		offsets[3] += Vector2(2.0, -3.0) * flinch
