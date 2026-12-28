extends Control

const SIZE := Vector2(960, 540)
const MINT := Color("#72e4ce")
const GOLD := Color("#ffcc72")
var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()

func _draw() -> void:
	var strength := minf(1.0, progress * 9.0)
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.03, 0.10, 0.19, strength * 0.78))
	for i in 12:
		var y := 18.0 + i * 44.0
		var length := 100.0 + (i % 5) * 46.0
		var x := snappedf(fposmod(1100.0 - progress * (1050 + (i % 4) * 194) + i * 161, 1220.0) - 190.0, 4)
		var bar := (MINT if i % 3 != 0 else GOLD)
		bar.a = strength * (0.25 + 0.14 * (i % 4))
		draw_rect(Rect2(x, y, length, (i % 3 + 1) * 3), bar)
	for i in 3:
		var x := snappedf(546.0 + i * 53.0 - progress * 216.0, 4)
		var glow := MINT if i == 1 else GOLD
		glow.a = strength * (1.0 - i * 0.19)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + 24, 164), Vector2(x, 184), Vector2(x + 24, 204)]), glow)

