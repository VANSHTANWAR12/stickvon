extends Node2D

signal collected(kind: int, owner: int)
signal expired(kind: int, owner: int)

enum Kind { MULTIBALL, GIANT, SHRINK, BOOST, SLOW, FREEZE, SHIELD, TELEPORT, GRAVITY, FIREBALL, CURVE, DOUBLE, RECHARGE, INVISIBLE }
const NAMES := ["MULTIBALL", "GIANT", "SHRINK", "BOOST", "SLOW BALL", "FREEZE", "SHIELD", "TELEPORT", "GRAVITY", "FIREBALL", "CURVE", "DOUBLE", "RECHARGE", "PHASE"]
const ICONS := ["M", "+", "−", "»", "S", "*", "O", "T", "G", "F", "~", "2", "R", "Ø"]
const DURATIONS := [8.0, 8.0, 6.0, 6.0, 5.0, 1.2, 8.0, 1.2, 6.0, 7.0, 7.0, 8.0, 1.2, 2.6]

var active: Array[Dictionary] = []
var pickup := -1
var pickup_position := Vector2.ZERO
var phase := 0.0
var age := 0.0

func tick(delta: float, balls: Array, player: int) -> void:
	phase += delta
	for i in range(active.size() - 1, -1, -1):
		active[i].time -= delta
		if active[i].time <= 0.0:
			var entry := active[i]
			active.remove_at(i)
			expired.emit(entry.kind, entry.owner)
	if pickup >= 0:
		age += delta
		for ball in balls:
			if ball.is_resetting:
				continue
			var previous: Vector2 = ball.previous_position
			var current: Vector2 = ball.position
			if Geometry2D.get_closest_point_to_segment(pickup_position, previous, current).distance_to(pickup_position) < 36.0:
				var owner: int = ball.last_player if ball.last_player > 0 else player
				var kind := pickup
				pickup = -1
				activate(kind, owner)
				break
		if age > 7.0:
			pickup = -1
	queue_redraw()

func spawn() -> void:
	pickup = randi_range(0, NAMES.size() - 1)
	pickup_position = Vector2(randf_range(400, 752), randf_range(228, 472))
	age = 0.0

func activate(kind: int, owner: int) -> void:
	consume(kind, owner)
	active.append({"kind": kind, "owner": owner, "time": DURATIONS[kind]})
	collected.emit(kind, owner)

func has(kind: int, owner: int = 0) -> bool:
	for entry in active:
		if entry.kind == kind and (owner == 0 or entry.owner == owner):
			return true
	return false

func consume(kind: int, owner: int) -> void:
	for i in range(active.size() - 1, -1, -1):
		if active[i].kind == kind and active[i].owner == owner:
			active.remove_at(i)

func clear() -> void:
	active.clear()
	pickup = -1
	queue_redraw()

func color_for(kind: int) -> Color:
	return Color.from_hsv(float(kind) / NAMES.size(), 0.63, 1.0)

func _draw() -> void:
	if pickup < 0:
		return
	var tint := color_for(pickup)
	var radius := 23.0 + sin(phase * 5.0) * 3.0
	var vertices := PackedVector2Array()
	for i in range(6):
		vertices.append(pickup_position + Vector2.from_angle(TAU * i / 6.0 + phase * 0.65) * radius)
	draw_colored_polygon(vertices, Color(tint, 0.25))
	vertices.append(vertices[0])
	draw_polyline(vertices, tint, 2.5, true)
	draw_arc(pickup_position, radius + 8.0, phase * 2.0, phase * 2.0 + PI * 1.45, 24, Color(tint, 0.57), 2.0, true)
	var font := ThemeDB.fallback_font
	var mark: String = ICONS[pickup]
	draw_string(font, pickup_position + Vector2(-font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x / 2.0, 8), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
