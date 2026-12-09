extends RefCounted

# Reaction period, targeting error, and speed relative to human movement.
const PROFILES := [
	Vector3(0.32, 91, 0.64), Vector3(0.23, 57, 0.82), Vector3(0.16, 36, 0.95),
	Vector3(0.10, 18, 1.02), Vector3(0.055, 7, 1.09)
]

var cooldown := 0.0
var target := 350.0

func drive(paddle: Node, ball: Node, level: int, delta: float, special: bool) -> void:
	var profile: Vector3 = PROFILES[clampi(level, 0, PROFILES.size() - 1)]
	cooldown -= delta
	var oncoming: bool = (paddle.position.x - ball.position.x) * ball.velocity.x > 0.0
	if cooldown <= 0.0:
		cooldown = profile.x
		target = 350.0
		if oncoming:
			var seconds: float = (paddle.position.x - ball.position.x) / ball.velocity.x
			var future: float = ball.position.y + seconds * ball.velocity.y
			target = 111.0 + pingpong(future - 111.0, 478.0)
			target += randf_range(-profile.y, profile.y)
		target = clampf(target, 155.0, 545.0)
	var difference: float = target - paddle.position.y
	paddle.ai_axis = 0.0 if absf(difference) < 12.0 else signf(difference)
	paddle.ai_speed = profile.z
	paddle.ai_dash = level >= 2 and oncoming and absf(difference) > 115.0
	paddle.ai_charge = special and level >= 2 and oncoming and absf(paddle.position.x - ball.position.x) < 320.0
