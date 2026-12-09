extends CharacterBody2D

signal impact(at: Vector2, paddle_hit: bool, new_speed: float, tint: Color)
signal contact_recovered(paddle_hit: bool)

const START_SPEED := 420.0
const MAX_SPEED := 1080.0
const SPEED_GAIN := 42.0
const CENTER := Vector2(576, 350)
const RADIUS := 11.0

var is_resetting := true
var serve_remaining := 0.0
var serve_direction := 1
var ball_speed := START_SPEED
var trail: Array[Vector2] = []
var tint := Color(0.85, 0.96, 1.0)
var base_tint := tint
var start_speed := START_SPEED
var max_speed := MAX_SPEED
var speed_factor := 1.0
var curve := 0.0
var gravity := 0.0
var hit_stop := 0.0
var slow_time := 0.0
var last_player := 0
var last_power := 0.0
var perfect := false
var hidden_ball := false
var previous_position := CENTER
var effects: Dictionary = {}

func reset_ball(direction: int = 0, stopped: bool = false) -> void:
	global_position = CENTER
	velocity = Vector2.ZERO
	ball_speed = start_speed
	trail.clear()
	tint = base_tint
	previous_position = CENTER
	last_player = 0
	last_power = 0.0
	perfect = false
	curve = 0.0
	hit_stop = 0.0
	slow_time = 0.0
	serve_direction = direction if direction != 0 else (1 if randf() < 0.5 else -1)
	is_resetting = true
	serve_remaining = 0.0 if stopped else 0.9
	queue_redraw()

func _physics_process(delta: float) -> void:
	previous_position = position
	if hit_stop > 0.0:
		hit_stop = maxf(0.0, hit_stop - delta)
		return
	if is_resetting:
		if serve_remaining > 0.0:
			serve_remaining = maxf(0.0, serve_remaining - delta)
			if serve_remaining <= 0.0:
				var angle := randf_range(0.19, 0.48) * (1.0 if randf() < 0.5 else -1.0)
				velocity = Vector2(float(serve_direction) * cos(angle), sin(angle)) * ball_speed
				is_resetting = false
		queue_redraw()
		return

	slow_time = maxf(0.0, slow_time - delta)
	trail.append(global_position)
	var max_trail := clampi(8 + int(ball_speed / 62.0), 8, 30)
	if trail.size() > max_trail:
		trail.pop_front()
	while trail.size() > max_trail:
		trail.pop_front()
	if not is_zero_approx(curve) or not is_zero_approx(gravity):
		var steered := velocity.rotated(curve * delta) + Vector2(0, gravity * delta)
		var horizontal := maxf(absf(steered.x), absf(steered.y) * 0.41)
		velocity = Vector2(horizontal * signf(velocity.x), steered.y).normalized() * ball_speed
		curve = move_toward(curve, 0.0, delta * 0.6)

	var remaining := delta * speed_factor * (0.55 if slow_time > 0.0 else 1.0)
	for iteration in range(3):
		if remaining <= 0.00001:
			break
		var motion := velocity * remaining
		var start := global_transform
		var hit := move_and_collide(motion)
		if hit == null:
			# Overlap recovery can move the ball without returning a bounce.
			if iteration == 0 and global_position.distance_to(start.origin + motion) > safe_margin:
				var contact := KinematicCollision2D.new()
				if test_move(start, Vector2.ZERO, contact, safe_margin, true):
					var collider := contact.get_collider() as Node
					contact_recovered.emit(collider != null and collider.is_in_group("paddles"))
			break
		remaining *= clampf(hit.get_remainder().length() / maxf(motion.length(), 0.001), 0.0, 1.0)
		var other := hit.get_collider()
		var normal := hit.get_normal()
		if other is CharacterBody2D and other.is_in_group("paddles"):
			var paddle := other as CharacterBody2D
			var side := 1.0 if paddle.global_position.x < CENTER.x else -1.0
			if absf(normal.x) > 0.5:
				side = signf(normal.x)
			var offset := clampf((global_position.y - paddle.global_position.y) / (58.0 * paddle.height_scale), -1.0, 1.0)
			var angle := clampf(offset * 1.02 + paddle.velocity.y / 950.0 * 0.20, -1.12, 1.12)
			last_power = paddle.charge if paddle.charge >= 0.68 else 0.0
			perfect = absf(offset) <= 0.12 and absf(paddle.velocity.y) > 90.0
			ball_speed = minf(max_speed, ball_speed + SPEED_GAIN + last_power * 170.0 + (25.0 if perfect else 0.0))
			velocity = Vector2(side * cos(angle), sin(angle)) * ball_speed
			last_player = 1 if paddle.global_position.x < CENTER.x else 2
			tint = paddle.tint
			paddle.charge = 0.0
			paddle.impact = 1.0
			if last_power > 0.0:
				curve = clampf(paddle.velocity.y / 370.0, -1.2, 1.2) * side
			impact.emit(hit.get_position(), true, ball_speed, tint)
		else:
			velocity = velocity.bounce(normal).normalized() * ball_speed
			impact.emit(hit.get_position(), false, ball_speed, tint)
	queue_redraw()

func _draw() -> void:
	if hidden_ball:
		draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 24, Color(tint, 0.22), 1.0, true)
		return
	var reduced: bool = effects.get("reduced_motion", false)
	if effects.get("trail", true) and not reduced:
		for i in range(trail.size() - 1):
			var weight := float(i + 1) / maxi(1, trail.size())
			var p := to_local(trail[i])
			draw_line(p, to_local(trail[i + 1]), Color(tint, weight * 0.32), 1.0 + 12.0 * weight, true)
			if i % 4 == 0 and effects.get("particles", 2) > 0:
				draw_circle(p + Vector2(0, sin(i * 1.7) * 10.0), 1.4, Color(tint, weight * 0.48))
	for i in range(3, 0, -1):
		draw_circle(Vector2.ZERO, RADIUS + i * 5.0, Color(tint, 0.035 * (4 - i) * effects.get("glow", 1.0)), true, -1.0, true)
	if not reduced and velocity.length_squared() > 1.0:
		draw_set_transform(Vector2.ZERO, velocity.angle(), Vector2(1.0 + (ball_speed - 260.0) / 2150.0, 0.91))
	draw_circle(Vector2.ZERO, RADIUS, base_tint.lerp(tint, 0.58), true, -1.0, true)
	draw_circle(Vector2(-2, -2), 5.5, Color(0.98, 1.0, 1.0), true, -1.0, true)
