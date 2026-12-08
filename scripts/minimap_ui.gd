extends Control

var player_pos := Vector2.ZERO
var world_size := Vector2(800, 480)
var markers := [] # [{pos:Vector2,color:Color,label:String}]
var mode_name := ""

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08,0.1,0.08,0.75))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.9,0.85,0.7,0.8), false, 1.0)
	if world_size.x <= 0 or world_size.y <= 0:
		return
	for m in markers:
		var p = _map_to_local(m.pos)
		draw_circle(p, 3.0, m.color)
	# player
	var pp = _map_to_local(player_pos)
	draw_circle(pp, 3.5, Color(0.3,1.0,0.4))
	draw_circle(pp, 3.5, Color(0,0,0), false, 1.0)

func _map_to_local(p: Vector2) -> Vector2:
	var x = clampf((p.x / world_size.x) * size.x, 4, size.x - 4)
	var y = clampf((p.y / world_size.y) * size.y, 4, size.y - 4)
	return Vector2(x, y)
