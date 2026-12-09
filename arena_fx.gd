extends Node2D

const NAMES := ["Cyberpunk", "Inferno", "Void", "Matrix", "Glacier", "Retro 1980", "Overdrive"]
const PALETTES := [
	[Color("#07101f"), Color("#152741"), Color("#27e9fc"), Color("#ff4789")],
	[Color("#190a12"), Color("#401923"), Color("#ff9139"), Color("#ff3f60")],
	[Color("#0c0923"), Color("#29204c"), Color("#9f73ff"), Color("#62ddff")],
	[Color("#06160d"), Color("#163322"), Color("#71ff94"), Color("#bcf86d")],
	[Color("#071626"), Color("#1a344b"), Color("#a1ecff"), Color("#5f92ff")],
	[Color("#190c26"), Color("#391b45"), Color("#fb5fcb"), Color("#ffac69")],
	[Color("#0b1024"), Color("#252b54"), Color("#6a87ff"), Color("#fd4fe5")]
]
const FIELD := Rect2(0, 100, 1152, 500)
const POST := preload("res://arcade_post.gdshader")

var settings: Dictionary
var theme_index := 0
var intensity := 0.0
var phase := 0.0
var flash := 0.0
var distortion := 0.0
var tint := Color.WHITE
var shake := Vector2.ZERO
var goal_side := 0
var goal_pulse := 0.0
var shield_left := false
var shield_right := false
var victory_time := 0.0
var victory_color := Color.WHITE
var particles: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var material_fx := ShaderMaterial.new()

func _ready() -> void:
	z_index = -3
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	var overlay := ColorRect.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	material_fx.shader = POST
	overlay.material = material_fx
	layer.add_child(overlay)

func tick(delta: float, rally: int, camera: Camera2D) -> void:
	var reduced: bool = settings.reduced_motion
	phase += delta * (0.16 if reduced else 1.0)
	var target := 0.0
	if rally >= 6:
		target = clampf(float(rally - 2) / 29.0, 0.0, 1.0)
	intensity = move_toward(intensity, target, delta * 0.65)
	flash = move_toward(flash, 0.0, delta * 2.6)
	distortion = move_toward(distortion, 0.0, delta * 3.2)
	goal_pulse = move_toward(goal_pulse, 0.0, delta * 1.2)
	victory_time = maxf(0.0, victory_time - delta)
	shake = shake.move_toward(Vector2.ZERO, delta * 72.0)
	camera.offset = Vector2.ZERO if reduced else shake * sin(phase * 135.0) * float(settings.shake)
	for i in range(particles.size() - 1, -1, -1):
		var item := particles[i]
		item.age += delta
		item.pos += item.velocity * delta
		item.velocity *= pow(0.12, delta)
		if item.age >= item.life:
			particles.remove_at(i)
	for i in range(rings.size() - 1, -1, -1):
		rings[i].age += delta
		if rings[i].age >= 0.46:
			rings.remove_at(i)
	material_fx.set_shader_parameter("scanlines", 0.13 if settings.crt else 0.0)
	material_fx.set_shader_parameter("split", (distortion * 0.5 + 0.12) if settings.chromatic and not reduced else 0.0)
	material_fx.set_shader_parameter("pulse", distortion if not reduced else 0.0)
	queue_redraw()

func impact(at: Vector2, COLOR: Color, strength: float, direction: Vector2, goal: int = 0) -> void:
	if not settings.impacts:
		return
	tint = COLOR
	shake = direction.normalized() * (2.0 + 9.0 * strength)
	flash = 0.0 if settings.reduced_flashing else minf(0.16, strength * 0.15)
	distortion = 0.18 * strength
	if goal != 0:
		goal_side = goal
		goal_pulse = 1.0
	if rings.size() >= 30:
		rings.pop_front()
	rings.append({"pos": at, "age": 0.0, "tint": COLOR, "size": 28.0 + 75.0 * strength})
	var count := int((5.0 + 29.0 * strength) * float(settings.particles) / 2.0)
	for i in range(mini(count, 300 - particles.size())):
		var velocity := Vector2.from_angle(randf() * TAU) * randf_range(70.0, 200.0 + strength * 260.0)
		particles.append({"pos": at, "velocity": velocity, "age": 0.0,
			"life": randf_range(0.14, 0.44), "tint": COLOR, "size": randf_range(1.0, 3.2)})

func clear() -> void:
	particles.clear()
	rings.clear()
	flash = 0.0
	distortion = 0.0
	shake = Vector2.ZERO
	goal_pulse = 0.0
	victory_time = 0.0

func celebrate(color: Color) -> void:
	if settings.impacts:
		victory_time = 1.8
		victory_color = color

func _draw() -> void:
	if settings.is_empty():
		return
	var palette: Array = PALETTES[clampi(theme_index, 0, PALETTES.size() - 1)]
	var accent: Color = palette[2]
	var accent2: Color = palette[3]
	var base: Color = palette[0]
	var grid: Color = palette[1]
	if theme_index == 6:
		accent = Color.from_hsv(fposmod(phase * 0.055 + 0.5, 1.0), 0.65, 1.0)
	accent = accent.lerp(Color("#c56bff"), clampf((intensity - 0.4) * 1.7, 0.0, 0.65))
	draw_rect(Rect2(-32, -32, 1216, 712), base)
	var pulse := (0.5 + 0.5 * sin(phase * (2.3 + intensity))) * intensity
	for y in range(100, 600, 25):
		var heat := float(y - 100) / 500.0
		draw_rect(Rect2(-2, y, 1156, 25), base.lerp(grid, 0.23 + heat * 0.30 + pulse * 0.09))
	for x in range(-48, 1200, 48):
		var offset := fposmod(phase * (5.0 + intensity * 6.0), 48.0)
		draw_line(Vector2(x + offset * 0.3, 102), Vector2(x + offset, 599), Color(accent, 0.085 + intensity * 0.065))
	for y in range(101, 599, 32):
		var y_pos := 101.0 + fposmod(float(y - 101) + phase * 6.0, 496.0)
		draw_line(Vector2(0, y_pos), Vector2(1152, y_pos), Color(accent, 0.075 + pulse * 0.07))
	var center := Vector2(576, 350)
	if theme_index == 2:
		draw_circle(center, 48.0, Color("#090719"), true, -1.0, true)
		for i in range(5):
			var orbit := phase * 0.18 + float(i) * 1.10
			draw_arc(center, 48.0 + i * 7.0, orbit, orbit + PI * 0.91, 26, Color(accent, 0.16), 2.4, true)
	elif theme_index == 5:
		for i in range(8):
			var line_y := 247.0 + i * 10.0
			var stripe := 77.0 - i * 5.0
			draw_line(Vector2(576.0 - stripe, line_y), Vector2(576.0 + stripe, line_y), Color(accent2, 0.19), 3.0, true)
	for i in range(4):
		var spin := phase * (0.11 + i * 0.04) * (1.0 if i % 2 == 0 else -1.0)
		var radius := 59.0 + i * 19.0
		draw_arc(center, radius, spin, spin + TAU, 60, Color(accent, 0.08 + pulse * 0.11), 1.0, true)
		draw_arc(center, radius, spin + i, spin + i + PI * 0.68, 24, Color(accent2, 0.20 + pulse * 0.19), 2.0, true)
	for y in range(102, 580, 24):
		var y_pos := y + fposmod(phase * 18.0, 24.0)
		draw_line(Vector2(576, y_pos), Vector2(576, y_pos + 9.0), Color(accent, 0.28 + pulse * 0.22), 1.5)
	for y in [100.0, 600.0]:
		for width in [13.0, 7.0, 3.0]:
			draw_line(Vector2(0, y), Vector2(1152, y), Color(accent, (0.07 + intensity * 0.034) * settings.glow), width)
		draw_line(Vector2(0, y), Vector2(1152, y), Color(accent.lerp(Color.WHITE, 0.48), 0.72), 1.6, true)
		var pos := fposmod(phase * (125.0 + intensity * 250.0) + y, 1250.0) - 70.0
		draw_line(Vector2(pos, y), Vector2(pos + 64.0, y), Color(accent2, 0.7), 3.0, true)
	for i in range(2):
		var x := float(i * 1149 + 1)
		var side_color := accent if i == 0 else accent2
		var energy := goal_pulse if goal_side == i + 1 else 0.0
		draw_line(Vector2(x, 101), Vector2(x, 599), Color(side_color, 0.28 + energy * 0.62), 4.0 + 9.0 * energy)
		if (shield_left if i == 0 else shield_right):
			var inward := 14.0 if i == 0 else -14.0
			draw_line(Vector2(x + inward, 105), Vector2(x + inward, 595), Color(side_color, 0.77), 3.0, true)
	if intensity > 0.61:
		for i in range(8):
			var x_pos := 128.0 + i * 128.0
			var warning := 0.24 if settings.reduced_flashing else 0.20 + sin(phase * 4.0 + i) * 0.16
			for rail in [108, 592]:
				draw_rect(Rect2(x_pos - 5, rail - 1, 10, 2), Color(accent2, warning * intensity))
	var ambient := int(settings.particles) * 20
	for i in range(ambient):
		var dx := 10.0 + fposmod(float(i * 157) + phase * (4.0 + i % 7) * (1.0 + intensity), 1132.0)
		var dy := 104.0 + fposmod(float(i * 83) + phase * (20.0 if theme_index == 3 else 4.0) * (1.0 + intensity), 488.0)
		var dot := Vector2(dx, dy)
		match theme_index:
			1: draw_line(dot, dot + Vector2(-2, 6), Color(accent2, 0.37), 1.4)
			3: draw_line(dot, dot + Vector2(0, 8 + i % 11), Color(accent, 0.21), 1.0)
			4: draw_circle(dot, 1.0 + i % 3 * 0.4, Color.WHITE * Color(1, 1, 1, 0.42))
			_: draw_circle(dot, 1.0 + i % 3 * 0.26, Color(accent2, 0.29 + intensity * 0.21))
	if intensity > 0.65 and not settings.reduced_motion:
		for i in range(12):
			var dx := fposmod(i * 139.0 + phase * 780.0, 1210.0) - 60.0
			var dy := 110.0 + fposmod(i * 73.0, 476.0)
			draw_line(Vector2(dx, dy), Vector2(dx + 48.0, dy), Color(accent, (intensity - 0.65) * 0.55), 1.5)
	for ring in rings:
		var fraction: float = ring.age / 0.46
		draw_arc(ring.pos, 4.0 + ring.size * fraction, 0.0, TAU, 32, Color(ring.tint, (1.0 - fraction) * 0.65), 2.0, true)
	for item in particles:
		var life: float = 1.0 - item.age / item.life
		draw_line(item.pos, item.pos - item.velocity * 0.026, Color(item.tint, life), item.size * life, true)
	if flash > 0.0:
		draw_rect(FIELD, Color(tint, flash))
	if victory_time > 0.0:
		var reveal := 1.0 - victory_time / 1.8
		for i in range(4):
			var spread := 35.0 + i * 29.0 + (95.0 * reveal if not settings.reduced_motion else 0.0)
			draw_arc(center, spread, reveal * PI + i * 0.4, reveal * PI + i * 0.4 + TAU * 0.72, 48,
				Color(victory_color, victory_time * (0.08 if settings.reduced_flashing else 0.21)), 2.0, true)
