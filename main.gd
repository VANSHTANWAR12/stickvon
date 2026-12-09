extends Node2D

const Profile := preload("res://arcade_profile.gd")
const Arena := preload("res://arena_fx.gd")
const Audio := preload("res://arcade_audio.gd")
const PaddleAI := preload("res://paddle_ai.gd")
const Powers := preload("res://power_grid.gd")
const Interface := preload("res://arcade_ui.gd")
const K := Powers.Kind
const MODES := ["Classic", "Overdrive", "Survival", "Chaos", "Boss Rush", "Local Multiplayer", "Practice"]
const BOSSES := ["VECTOR", "PHANTOM", "APEX"]
const BOSS_MOVES := [K.BOOST, K.SHRINK, K.FIREBALL]

var profile := Profile.new()
var arena := Arena.new()
var arcade_audio := Audio.new()
var power_grid := Powers.new()
var ui := Interface.new()
var ai1 := PaddleAI.new()
var ai2 := PaddleAI.new()
var mode := "Classic"
var solo := true
var demo := true
var paused := false
var game_over := false
var rally := 0
var best_rally := 0
var p1_score := 0
var p2_score := 0
var wave := 1
var boss_human := 0
var boss_cpu := 0
var boss_returns := 0
var countdown := 0.0
var countdown_tick := 0
var power_timer := 0.0
var notice_time := 0.0
var elapsed := 0.0
var hits := 0
var max_speed := 0.0
var perfect_returns := 0
var powers_collected := 0
var dashes := 0
var balls: Array = []
var round_serial := 0
var scored_this_frame := false
var overdrive := false
var sudden := false
var winner := 0
var quitting := false

@onready var ball = $ball
@onready var player1 = $player1
@onready var player2 = $player2
@onready var camera: Camera2D = $Camera2D

func _ready() -> void:
	get_tree().auto_accept_quit = false
	profile.load_profile()
	profile.apply_settings(get_window())
	add_child(arcade_audio)
	arena.settings = profile.values
	add_child(arena)
	power_grid.z_index = 1
	add_child(power_grid)
	power_grid.collected.connect(_on_power)
	power_grid.expired.connect(_on_expired)
	player2.charge_action = &"p2_charge"
	player1.dash_started.connect(_on_dash)
	player2.dash_started.connect(_on_dash)
	_connect_ball(ball)
	ui.game = self
	add_child(ui)
	show_menu()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		quit_game()

func quit_game() -> void:
	if quitting:
		return
	quitting = true
	arcade_audio.stop_all()
	arcade_audio.stop_music()
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()

func show_menu() -> void:
	pause_match(false)
	demo = true
	mode = "Classic"
	solo = true
	new_match()
	_set_hud_visible(false)
	ui.open_home()

func start_match(selected: String, against_ai: bool) -> void:
	demo = false
	mode = selected
	solo = against_ai
	pause_match(false)
	ui.close_panel()
	_set_hud_visible(true)
	new_match()

func new_match() -> void:
	arcade_audio.stop_all()
	ui.clear_callouts()
	round_serial += 1
	_clear_extra_balls()
	power_grid.clear()
	arena.clear()
	p1_score = 0
	p2_score = 0
	rally = 0
	best_rally = 0
	winner = 0
	wave = 1
	boss_human = 0
	boss_cpu = 0
	boss_returns = 0
	hits = 0
	max_speed = 0.0
	perfect_returns = 0
	powers_collected = 0
	dashes = 0
	elapsed = 0.0
	scored_this_frame = false
	game_over = false
	overdrive = false
	sudden = false
	power_timer = 7.0
	notice_time = 0.0
	$score1.scale = Vector2.ONE
	$score2.scale = Vector2.ONE
	player1.reset_paddle()
	player2.reset_paddle()
	player1.ai_enabled = demo
	player2.ai_enabled = solo or demo
	apply_profile()
	_apply_powers()
	ball.reset_ball(0, not demo)
	countdown = 0.0 if demo else 3.0
	countdown_tick = 0
	update_hud()

func apply_profile() -> void:
	var settings := profile.values
	arena.theme_index = int(settings.theme)
	player1.tint = settings.paddle1
	player2.tint = settings.paddle2
	for paddle in [player1, player2]:
		paddle.dash_enabled = settings.dash
		paddle.charge_enabled = mode in ["Overdrive", "Chaos", "Survival", "Boss Rush", "Practice"]
		paddle.effects = settings
	for active_ball in balls:
		active_ball.start_speed = settings.ball_speed
		active_ball.max_speed = maxf(1080.0, float(settings.ball_speed) + 370.0)
		active_ball.effects = settings
		active_ball.base_tint = settings.ball_color
		if active_ball.last_player == 0:
			active_ball.tint = settings.ball_color
	update_control_hints()

func update_control_hints() -> void:
	if OS.has_feature("mobile"):
		$Controls1.text = "PLAYER 1"
		$Controls2.text = "" if solo else "PLAYER 2"
	else:
		$Controls1.text = ui.control_hint(1, player1.charge_enabled, player1.dash_enabled)
		$Controls2.text = "CPU   /   %s" % ["EASY", "NORMAL", "HARD", "EXPERT", "IMPOSSIBLE"][int(profile.values.difficulty)] if solo else ui.control_hint(2, player2.charge_enabled, player2.dash_enabled)

func pause_match(value: bool) -> void:
	paused = value
	get_tree().paused = value

func toggle_pause() -> void:
	if demo or game_over:
		return
	arcade_audio.play(&"resume" if paused else &"pause")
	pause_match(not paused)
	if paused:
		ui.open_pause()
	else:
		ui.close_panel()

func _physics_process(delta: float) -> void:
	if game_over or quitting:
		return
	if demo:
		ai1.drive(player1, ball, 2, delta, false)
		ai2.drive(player2, ball, 3, delta, false)
	elif solo:
		var challenge := int(profile.values.difficulty)
		if mode == "Survival" or mode == "Boss Rush":
			challenge = mini(4, challenge + int((wave - 1) / (2 if mode == "Survival" else 1)))
		ai2.drive(player2, ball, challenge, delta, player2.charge_enabled)
	if countdown > 0.0:
		countdown = maxf(0.0, countdown - delta)
		var tick := ceili(countdown)
		if tick != countdown_tick:
			countdown_tick = tick
			arcade_audio.play(&"start" if tick == 0 else &"countdown", 1.0 + (3 - tick) * 0.08)
			if tick == 0:
				ball.reset_ball()
				announce("SERVE", 0.7)
		return
	elapsed += delta
	if _powers_enabled():
		power_timer -= delta
		if power_timer <= 0.0:
			power_timer = 5.5 if mode == "Chaos" else 8.0
			if mode == "Chaos":
				power_grid.activate(randi_range(0, Powers.NAMES.size() - 1), randi_range(1, 2))
			else:
				power_grid.spawn()
	power_grid.tick(delta, balls, 1 if ball.velocity.x >= 0.0 else 2)
	_apply_powers()

func _process(delta: float) -> void:
	arena.tick(delta, rally, camera)
	arena.shield_left = power_grid.has(K.SHIELD, 1)
	arena.shield_right = power_grid.has(K.SHIELD, 2)
	arcade_audio.set_intensity(arena.intensity, delta)
	notice_time = maxf(0.0, notice_time - delta)
	update_hud()

func _powers_enabled() -> bool:
	return not demo and profile.values.powers and (mode in ["Overdrive", "Chaos", "Boss Rush", "Survival"])

func _connect_ball(body: Node) -> void:
	balls.append(body)
	body.impact.connect(_on_ball_impact.bind(body))
	body.contact_recovered.connect(_on_ball_contact_recovered)

func _clear_extra_balls() -> void:
	while balls.size() > 1:
		var extra: Node = balls.pop_back()
		extra.is_resetting = true
		extra.queue_free()

func _on_left_goal_body_entered(body: Node2D) -> void:
	_goal(body, 2)

func _on_right_goal_body_entered(body: Node2D) -> void:
	_goal(body, 1)

func _goal(body: Node2D, player: int) -> void:
	if game_over or scored_this_frame or body not in balls or body.get("is_resetting"):
		return
	var defender := 3 - player
	if power_grid.has(K.SHIELD, defender):
		power_grid.consume(K.SHIELD, defender)
		body.set("is_resetting", true)
		_bounce_shield.call_deferred(body, defender, round_serial)
		return
	scored_this_frame = true
	for active_ball in balls:
		active_ball.is_resetting = true
		active_ball.velocity = Vector2.ZERO
	award_point(player, body)

func _bounce_shield(body: Node2D, defender: int, serial: int) -> void:
	if not is_instance_valid(body) or serial != round_serial:
		return
	body.position.x = 32.0 if defender == 1 else 1120.0
	body.set("velocity", Vector2((1.0 if defender == 1 else -1.0) * float(body.get("ball_speed")), 0))
	body.set("is_resetting", false)
	announce("SHIELD SAVE")
	arcade_audio.play(&"wall", 0.85)

func award_point(player: int, outgoing: Node = null) -> void:
	var points := 2 if power_grid.has(K.DOUBLE, player) else 1
	var was_powerful := outgoing != null and float(outgoing.get("last_power")) >= 0.68
	var goal_y := clampf(outgoing.position.y if outgoing != null else ball.position.y, 110, 590)
	var side_color: Color = player1.tint if player == 1 else player2.tint
	arena.impact(Vector2(1135 if player == 1 else 17, goal_y), side_color, 1.0, Vector2(1 if player == 1 else -1, 0), 3 - player)
	rally = 0
	overdrive = false
	if not demo and mode != "Practice":
		if player == 1:
			p1_score += points
		else:
			p2_score += points
		var score_label: Label = $score1 if player == 1 else $score2
		score_label.pivot_offset = score_label.size * 0.5
		if not profile.values.reduced_motion:
			score_label.scale = Vector2.ONE * 1.23
			create_tween().tween_property(score_label, "scale", Vector2.ONE, 0.29).set_trans(Tween.TRANS_BACK)
		_advance_match(player)
	if not game_over and not demo:
		arcade_audio.play(&"power_score" if was_powerful else &"score")
		if mode != "Practice":
			var word := "DOUBLE POINTS!" if points == 2 else ("POWER GOAL!" if was_powerful else "GOAL!")
			ui.impact_callout(word, Vector2(1060 if player == 1 else 92, goal_y), side_color, true)
		if sudden:
			announce("SUDDEN DEATH")
		elif _has_match_point():
			announce("MATCH POINT")
		elif mode == "Practice":
			announce("NEXT SERVE", 0.7)
	_reset_rally.call_deferred(player, round_serial)

func _reset_rally(player: int, serial: int) -> void:
	if serial != round_serial:
		return
	_clear_extra_balls()
	ball.reset_ball(1 if player == 1 else -1, game_over)
	scored_this_frame = false

func _advance_match(player: int) -> void:
	if mode == "Survival":
		if p2_score >= 3:
			_finish(2)
		elif p1_score >= 8:
			_finish(1)
		elif player == 1:
			wave = p1_score + 1
			announce("WAVE %02d" % wave, 1.4)
		return
	if mode == "Boss Rush":
		boss_human += int(player == 1)
		boss_cpu += int(player == 2)
		if boss_cpu >= 3:
			_finish(2)
		elif boss_human >= 3:
			if wave >= BOSSES.size():
				_finish(1)
			else:
				wave += 1
				boss_human = 0
				boss_cpu = 0
				boss_returns = 0
				power_grid.clear()
				announce("CHALLENGER  /  " + BOSSES[wave - 1], 1.6)
		return
	var target := int(profile.values.win_score)
	if maxi(p1_score, p2_score) >= target:
		_finish(player)
	elif p1_score == target - 1 and p2_score == target - 1:
		sudden = true

func _has_match_point() -> bool:
	if mode == "Boss Rush":
		return boss_human == 2 or boss_cpu == 2
	if mode == "Survival":
		return p1_score == 7 or p2_score == 2
	return mode != "Practice" and maxi(p1_score, p2_score) == int(profile.values.win_score) - 1

func _finish(player: int) -> void:
	game_over = true
	winner = player
	player1.locked = true
	player2.locked = true
	arena.celebrate(player1.tint if winner == 1 else player2.tint)
	arcade_audio.play(&"defeat" if solo and winner == 2 else &"victory")
	profile.record_match(winner, hits, best_rally, powers_collected)
	ui.open_results()

func _on_ball_impact(at: Vector2, paddle_hit: bool, speed: float, tint: Color, source: Node) -> void:
	var strength := clampf((speed - 340.0) / 800.0, 0.17, 1.0)
	if demo:
		arena.impact(at, tint, strength * 0.35, source.velocity)
		return
	arcade_audio.play(&"hit" if paddle_hit else &"wall", 0.94 + strength * 0.58)
	arena.impact(at, tint, strength if paddle_hit else strength * 0.48, source.velocity)
	if not paddle_hit:
		if speed >= 900.0:
			ui.impact_callout("RICOCHET!", at, tint)
		return
	rally += 1
	hits += 1
	max_speed = maxf(max_speed, speed)
	best_rally = maxi(best_rally, rally)
	var word := ""
	if source.perfect:
		perfect_returns += 1
		word = "PERFECT RETURN!"
	elif absf(at.y - 350.0) > 223.0 and speed > 710.0:
		word = "CRITICAL SAVE!"
		if profile.values.get("slowmo", false) and not profile.values.reduced_motion:
			source.slow_time = 0.20
	elif rally > 0 and rally % 5 == 0:
		word = "COMBO ×%d!" % rally
	var fireball := power_grid.has(K.FIREBALL, source.last_player)
	if fireball:
		power_grid.consume(K.FIREBALL, source.last_player)
		source.last_power = 1.0
		source.ball_speed = minf(source.max_speed, source.ball_speed + 230.0)
		source.velocity = source.velocity.normalized() * source.ball_speed
	if power_grid.has(K.CURVE, source.last_player):
		power_grid.consume(K.CURVE, source.last_player)
		source.curve = 1.4 if at.y < 350.0 else -1.4
	if source.last_power >= 0.68:
		arcade_audio.play(&"charge")
		word = "FIREBALL!" if fireball else "SMASH!"
		if not profile.values.reduced_motion:
			source.hit_stop = 0.030
		arena.impact(at, tint, 1.0, source.velocity)
	if not word.is_empty():
		ui.impact_callout(word, at, tint, source.last_power >= 0.68)
	if rally >= 30 and not overdrive:
		overdrive = true
		arcade_audio.play(&"overdrive")
		announce("OVERDRIVE", 2.3)
	if mode == "Boss Rush" and source.last_player == 2 and profile.values.powers:
		boss_returns += 1
		if boss_returns % 3 == 0:
			power_grid.activate(BOSS_MOVES[wave - 1], 2)

func _on_ball_contact_recovered(paddle_hit: bool) -> void:
	if not demo:
		arcade_audio.play(&"hit" if paddle_hit else &"wall")

func _on_dash() -> void:
	if not demo and not quitting:
		dashes += 1
		arcade_audio.play(&"dash")

func _on_power(kind: int, owner: int) -> void:
	powers_collected += 1
	announce("POWER UP  /  " + Powers.NAMES[kind], 1.35)
	arcade_audio.play(StringName("pickup_%d" % kind))
	var paddle: Node = player1 if owner == 1 else player2
	arena.impact(paddle.position, power_grid.color_for(kind), 0.64, Vector2.UP)
	match kind:
		K.MULTIBALL: _spawn_extra.call_deferred(round_serial)
		K.TELEPORT:
			paddle.position.y = clampf(ball.position.y, 174.0, 526.0)
		K.RECHARGE:
			paddle.cooldown_remaining = 0.0

func _on_expired(kind: int, owner: int) -> void:
	if kind == K.MULTIBALL and not power_grid.has(K.MULTIBALL):
		_clear_extra_balls.call_deferred()
	var paddle: Node = player1 if owner == 1 else player2
	arena.impact(paddle.position, power_grid.color_for(kind), 0.20, Vector2.ZERO)
	if not demo and not game_over and notice_time <= 0.0:
		announce("P%d  /  %s OFFLINE" % [owner, Powers.NAMES[kind]], 0.86)
		arcade_audio.play(&"nav", 0.68)

func _spawn_extra(serial: int) -> void:
	if serial != round_serial or ball.is_resetting or balls.size() >= 3:
		return
	var extra := ball.duplicate(Node.DUPLICATE_SCRIPTS) as CharacterBody2D
	add_child(extra)
	extra.position = ball.position
	extra.velocity = ball.velocity.rotated(0.53 if balls.size() == 1 else -0.53)
	extra.set("ball_speed", ball.ball_speed)
	extra.set("last_player", ball.last_player)
	extra.set("is_resetting", false)
	_connect_ball(extra)
	apply_profile()

func _apply_powers() -> void:
	for player in range(1, 3):
		var target: Node = player1 if player == 1 else player2
		var size := 1.38 if power_grid.has(K.GIANT, player) else 1.0
		if power_grid.has(K.SHRINK, 3 - player):
			size *= 0.70
		target.set_height(size)
		target.freeze = power_grid.has(K.FREEZE, 3 - player)
		target.speed_scale = 1.33 if power_grid.has(K.BOOST, player) else 1.0
	for active_ball in balls:
		active_ball.speed_factor = 0.72 if power_grid.has(K.SLOW) else 1.0
		active_ball.gravity = (180.0 if power_grid.has(K.GRAVITY, 1) else -180.0) if power_grid.has(K.GRAVITY) else 0.0
		active_ball.hidden_ball = power_grid.has(K.INVISIBLE) and absf(active_ball.position.x - 576.0) < 370.0

func announce(message: String, duration: float = 1.1) -> void:
	if demo:
		return
	$Message.text = message
	$Message.scale = Vector2.ONE
	$Message.pivot_offset = $Message.size * 0.5
	if not profile.values.reduced_motion:
		$Message.scale = Vector2.ONE * 1.13
		create_tween().tween_property($Message, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD)
	notice_time = duration

func update_hud() -> void:
	var profile_values := profile.values
	$P1Label.text = str(profile_values.name1).to_upper()
	$P2Label.text = ("CPU  /  " + BOSSES[wave - 1]) if mode == "Boss Rush" else ("CPU" if solo else str(profile_values.name2).to_upper())
	$P1Label.modulate = player1.tint
	$P2Label.modulate = player2.tint
	$score1.modulate = player1.tint.lerp(Color.WHITE, 0.73)
	$score2.modulate = player2.tint.lerp(Color.WHITE, 0.73)
	$score1.text = "%02d" % (boss_human if mode == "Boss Rush" else p1_score)
	$score2.text = "%02d" % (boss_cpu if mode == "Boss Rush" else p2_score)
	$Title.text = "PONG  /  " + ("OVERDRIVE" if overdrive else mode.to_upper())
	$Status.text = "RALLY %02d    SPEED %04d    BEST %02d" % [rally, int(ball.ball_speed * ball.speed_factor), best_rally]
	if mode in ["Survival", "Boss Rush"]:
		$Rules.text = "WAVE  %02d    /    %02d" % [wave, 8 if mode == "Survival" else BOSSES.size()]
	else:
		$Rules.text = "PRACTICE" if mode == "Practice" else "TARGET  %02d" % int(profile_values.win_score)
	if countdown > 0.0:
		$Message.text = "%d" % ceili(countdown)
	elif notice_time <= 0.0:
		$Message.text = ""
	var tags := PackedStringArray()
	for entry in power_grid.active:
		tags.append("P%d %s %ds" % [entry.owner, Powers.NAMES[entry.kind], ceili(entry.time)])
	$Submessage.text = "   ·   ".join(tags) if not tags.is_empty() else ""
	ui.update_hud()

func _set_hud_visible(value: bool) -> void:
	for node in [$P1Label, $P2Label, $score1, $score2, $Status, $Title, $Message, $Submessage, $Rules, $Controls1, $Controls2]:
		node.visible = value
