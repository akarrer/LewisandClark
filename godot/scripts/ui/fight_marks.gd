class_name FightMarks
extends Control
## What the Leader sees of his own rifle and his own hurts in a Skirmish: sights
## that open as he moves, a ring that closes as he loads, and red at the edges
## of his sight when he is struck.

var spread := 8.0      # how far off the mark he may shoot, in pixels
var loaded := 1.0
var hurt := 0.0        # the blow itself, fading
var wounds := 0
var _edge: GradientTexture2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.40, 0.95])
	g.colors = PackedColorArray([Color(0.45, 0.03, 0.02, 0.0), Color(0.45, 0.03, 0.02, 0.0), Color(0.30, 0.01, 0.01, 1.0)])
	_edge = GradientTexture2D.new()
	_edge.gradient = g
	_edge.fill = GradientTexture2D.FILL_RADIAL
	_edge.fill_from = Vector2(0.5, 0.5)
	_edge.fill_to = Vector2(1.0, 1.0)


func follow(field: SkirmishField, delta: float) -> void:
	visible = true
	var half := tan(deg_to_rad(field.leader.camera.fov * 0.5))
	spread = lerpf(spread, maxf(5.0, tan(2.0 * field.wander()) / half * size.y * 0.5), clampf(delta * 10.0, 0.0, 1.0))
	loaded = 1.0 - field.rules.reload / float(field.rules.rules["reload"])
	wounds = field.wounds
	hurt = field.hurt
	queue_redraw()


func _draw() -> void:
	var red := clampf(hurt * 0.9 + wounds * 0.30, 0.0, 0.95)
	if red > 0.01:
		draw_texture_rect(_edge, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, red))
	var mid := size * 0.5
	var ready := loaded >= 1.0
	var ink := Color(1.0, 0.93, 0.72, 0.95 if ready else 0.45)
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		for line: Array in [[Color(0, 0, 0, 0.5), 4.0], [ink, 2.0]]:
			draw_line(mid + way * spread, mid + way * (spread + 9.0), line[0], line[1], true)
	if ready:
		draw_circle(mid, 1.6, ink)
	else:
		var r := 30.0
		draw_arc(mid, r, 0.0, TAU, 48, Color(0, 0, 0, 0.35), 4.0, true)
		draw_arc(mid, r, -PI / 2.0, -PI / 2.0 + TAU * loaded, 48, Color(1.0, 0.86, 0.5, 0.95), 3.0, true)
