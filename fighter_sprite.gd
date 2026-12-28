extends TextureRect

enum Pose { GUARD, BREATHE, BLINK, WINDUP, STRIKE, RECOIL }

const CELL := Vector2(192, 192)
const LOOP_LENGTH := 3.8

var frames: Array[AtlasTexture] = []
var current_pose := -1
var elapsed := 0.0
var action_time := 0.0
var action_running := false
var striking := false
var hold_pose := false
var red_eyes := false

func configure(sheet: Texture2D, feet: Vector2, height: float, phase: float) -> void:
	elapsed = phase
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ONE * height
	position = feet - Vector2(height * 0.5, height)
	for index in 6:
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(Vector2(index % 3, floori(index / 3.0)) * CELL, CELL)
		frame.filter_clip = true
		frames.append(frame)
	set_pose(Pose.GUARD)

func set_pose(pose: int) -> void:
	if pose != current_pose:
		current_pose = pose
		texture = frames[pose]

func play_action(attacks: bool) -> void:
	action_running = true
	striking = attacks
	action_time = 0.0
	if striking:
		set_pose(Pose.WINDUP)

func _draw() -> void:
	if not red_eyes:
		return
	# Eye outlines in the Penguin guard frame, in sprite-sheet pixels.
	draw_set_transform(Vector2.ZERO, 0.0, size / CELL)
	draw_colored_polygon(PackedVector2Array([
		Vector2(91, 70), Vector2(108, 78), Vector2(105, 85), Vector2(96, 85), Vector2(91, 80)
	]), Color("#ff223b"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(121, 78), Vector2(131, 70), Vector2(131, 82), Vector2(126, 85)
	]), Color("#ff223b"))
	draw_rect(Rect2(101, 79, 3, 3), Color("#ffdfad"))
	draw_rect(Rect2(126, 77, 3, 3), Color("#ffdfad"))

func _process(delta: float) -> void:
	if hold_pose:
		return
	if action_running:
		action_time += delta
		if action_time >= 0.52:
			action_running = false
			elapsed = 0.0
		elif striking:
			if action_time < 0.14:
				set_pose(Pose.WINDUP)
			elif action_time < 0.30:
				set_pose(Pose.STRIKE)
			else:
				set_pose(Pose.GUARD)
			return
		else:
			set_pose(Pose.RECOIL if action_time >= 0.18 else Pose.GUARD)
			return

	elapsed = fposmod(elapsed + delta, LOOP_LENGTH)
	# Held cels keep the stance grounded and the blink brief.
	if elapsed < 0.68:
		set_pose(Pose.GUARD)
	elif elapsed < 1.22:
		set_pose(Pose.BREATHE)
	elif elapsed < 1.59:
		set_pose(Pose.GUARD)
	elif elapsed < 1.72:
		set_pose(Pose.BLINK)
	elif elapsed < 2.45:
		set_pose(Pose.GUARD)
	elif elapsed < 3.02:
		set_pose(Pose.BREATHE)
	else:
		set_pose(Pose.GUARD)

