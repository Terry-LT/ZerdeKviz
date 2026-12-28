extends Node2D

const Sprite = preload("res://fighter_sprite.gd")
const RED := Color("#ff233b")
const GOLD := Color("#ffcc72")
var burst := 0.0
var landing := Vector2.ZERO
var slam := false
var hit_sound: Callable

func start(attacker: Sprite, defender: Sprite, move: String, sound: Callable) -> Tween:
	hit_sound = sound
	var origin := attacker.position
	var direction := 1.0 if move == "peck" else -1.0
	var distance := absf(defender.get_rect().get_center().x - attacker.get_rect().get_center().x)
	var reach := distance - 135.0
	attacker.hold_pose = true
	attacker.pivot_offset = attacker.size * Vector2(0.5, 0.75)
	var animation := create_tween().bind_node(self)
	slam = move == "slam"
	if slam:
		attacker.set_pose(Sprite.Pose.WINDUP)
		animation.tween_property(attacker, "position", origin + Vector2(-reach * 0.53, -67), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		animation.tween_callback(attacker.set_pose.bind(Sprite.Pose.STRIKE))
		animation.tween_property(attacker, "position", origin + Vector2(-reach, 0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		landing = defender.get_rect().get_center() + Vector2(58, defender.size.y * 0.45)
		animation.tween_callback(impact.bind(defender, direction))
		animation.tween_interval(0.20)
	else:
		attacker.set_pose(Sprite.Pose.GUARD)
		attacker.red_eyes = true
		attacker.queue_redraw()
		animation.tween_property(attacker, "position:x", origin.x - 24, 0.16)
		animation.tween_property(attacker, "position:x", origin.x + reach, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		landing = defender.get_rect().get_center() + Vector2(-55, -22)
		for count in 2:
			animation.tween_property(attacker, "rotation", 0.35, 0.08)
			animation.tween_callback(impact.bind(defender, direction))
			animation.tween_property(attacker, "rotation", -0.10, 0.09)
	animation.tween_property(attacker, "position", origin, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animation.parallel().tween_property(attacker, "rotation", 0.0, 0.22)
	animation.tween_callback(func():
		attacker.red_eyes = false
		attacker.hold_pose = false
		attacker.queue_redraw()
		attacker.set_pose(Sprite.Pose.GUARD)
	)
	return animation

func impact(defender: Sprite, direction: float) -> void:
	hit_sound.call()
	defender.play_action(false)
	var x := defender.position.x
	var reaction := create_tween().bind_node(self)
	defender.modulate = Color("#ffac9e")
	reaction.tween_property(defender, "position:x", x + direction * 13.0, 0.06)
	reaction.tween_property(defender, "position:x", x, 0.09)
	reaction.parallel().tween_property(defender, "modulate", Color.WHITE, 0.10)
	burst = 1.0
	queue_redraw()

func _process(delta: float) -> void:
	if burst > 0.0:
		burst = maxf(0.0, burst - delta * (3.0 if slam else 6.0))
		queue_redraw()

func _draw() -> void:
	if burst <= 0.0:
		return
	var radius := 12.0 + (1.0 - burst) * 67.0
	if slam:
		for i in 32:
			var angle := TAU * i / 32.0
			var point := landing + Vector2(cos(angle) * radius, sin(angle) * radius * 0.20)
			draw_rect(Rect2(point.round(), Vector2(9, 4)), Color(GOLD, burst))
	for i in 10:
		var angle := TAU * i / 10.0
		var point := landing + Vector2(cos(angle), sin(angle)) * radius
		if slam and point.y > landing.y:
			continue
		draw_rect(Rect2(point.round(), Vector2(5, 5)), Color(GOLD if i % 2 == 0 else RED, burst))

