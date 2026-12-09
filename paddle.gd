extends CharacterBody2D

signal dash_started

const SPEED := 430.0
const DASH_SPEED := 850.0
const ACCELERATION := 3800.0
const DASH_TIME := 0.16
const DASH_COOLDOWN := 1.4

@export var up_action: StringName = &"p1_up"
@export var down_action: StringName = &"p1_down"
@export var dash_action: StringName = &"p1_dash"
@export var tint: Color = Color(0.2, 0.9, 1.0)
var dash_remaining := 0.0
var cooldown_remaining := 0.0
var dash_direction := 0.0
var locked := false
var ai_enabled := false
var ai_axis := 0.0
var ai_speed := 1.0
var ai_dash := false
var ai_charge := false
var dash_enabled := true
var charge_enabled := false
var charge_action: StringName = &"p1_charge"
var charge := 0.0
var freeze := false
var speed_scale := 1.0
var height_scale := 1.0
var impact := 0.0
var clock := 0.0
var effects: Dictionary = {}
var afterimages: Array[Vector2] = []

func _ready() -> void:
	var collider: CollisionShape2D = $CollisionShape2D
	collider.shape = collider.shape.duplicate()

func set_height(value: float) -> void:
	if is_equal_approx(height_scale, value):
		return
	height_scale = value
	var shape: RectangleShape2D = $CollisionShape2D.shape
	shape.size = Vector2(18, 116 * height_scale)

func _physics_process(delta: float) -> void:
	clock += delta
	impact = maxf(0.0, impact - delta * 8.0)
	afterimages.append(position)
	if afterimages.size() > 9:
		afterimages.pop_front()
	cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	dash_remaining = maxf(0.0, dash_remaining - delta)
	if locked or freeze:
		velocity = Vector2.ZERO
		queue_redraw()
		return
	var direction := ai_axis if ai_enabled else Input.get_axis(up_action, down_action)
	var wants_dash := ai_dash if ai_enabled else Input.is_action_just_pressed(dash_action)
	var wants_charge := ai_charge if ai_enabled else Input.is_action_pressed(charge_action)
	charge = move_toward(charge, 1.0 if charge_enabled and wants_charge else 0.0, delta * (1.55 if wants_charge else 3.5))
	if dash_enabled and wants_dash and cooldown_remaining <= 0.0 and direction != 0.0:
		dash_direction = direction
		dash_remaining = DASH_TIME
		cooldown_remaining = DASH_COOLDOWN
		dash_started.emit()
	if dash_remaining > 0.0:
		velocity.y = dash_direction * DASH_SPEED
	else:
		velocity.y = move_toward(velocity.y, direction * SPEED * speed_scale * (ai_speed if ai_enabled else 1.0), ACCELERATION * delta)
	velocity.x = 0.0
	move_and_slide()
	queue_redraw()

func reset_paddle() -> void:
	position.y = 350.0
	velocity = Vector2.ZERO
	dash_remaining = 0.0
	cooldown_remaining = 0.0
	locked = false
	charge = 0.0
	afterimages.clear()
	impact = 0.0
	queue_redraw()

func _draw() -> void:
	var height := 58.0 * height_scale
	var width := 9.0 + impact * 5.0
	var rect := Rect2(-width, -height + impact * 4.0, width * 2.0, height * 2.0 - impact * 8.0)
	if not effects.get("reduced_motion", false):
		for i in range(afterimages.size()):
			var alpha := (0.20 if dash_remaining > 0.0 else 0.065) * i / maxf(1.0, afterimages.size())
			draw_rect(Rect2(afterimages[i] - position + rect.position, rect.size), Color(tint, alpha))
	for i in range(4, 0, -1):
		var a := (0.045 if dash_remaining <= 0.0 else 0.12) * float(effects.get("glow", 1.0))
		draw_rect(rect.grow(i * 4.0), Color(tint.r, tint.g, tint.b, a))
	draw_rect(rect, tint.lerp(Color.WHITE, impact * 0.6))
	draw_rect(Rect2(-3, -height + 7.0, 6, height * 2.0 - 14.0), tint.lerp(Color.WHITE, 0.62))
	if not effects.get("reduced_motion", false):
		var flow := fposmod(clock * (72.0 + 140.0 * charge), height * 2.0 - 20.0)
		draw_rect(Rect2(-4, -height + 8.0 + flow, 8, 5), Color.WHITE)
	if charge > 0.0:
		draw_arc(Vector2.ZERO, 16.0 + charge * 8.0, -PI / 2.0, -PI / 2.0 + charge * TAU, 28, Color(tint, 0.8), 2.0, true)
	var meter := clampf(1.0 - cooldown_remaining / DASH_COOLDOWN, 0.0, 1.0)
	if dash_enabled:
		draw_rect(Rect2(-15, height + 8, 30, 3), Color(0.22, 0.27, 0.36))
		draw_rect(Rect2(-15, height + 8, 30 * meter, 3), tint)
