extends Node

const SAMPLE_RATE := 32000
const PADDLE_HIT := preload("res://audio/paddle_hit.wav")
const GOAL := preload("res://audio/goal.wav")

const CUES := {
	&"charge": [196.0, 392.0, 784.0], &"power_score": [392.0, 587.33, 880.0],
	&"countdown": [523.25],
	&"start": [523.25, 783.99, 1046.50], &"defeat": [523.25, 415.30, 261.63],
	&"nav": [670.0], &"select": [523.25, 783.99], &"pause": [659.25, 440.0],
	&"resume": [440.0, 659.25], &"overdrive": [220.0, 440.0, 659.25, 987.77],
}

var players: Dictionary[StringName, AudioStreamPlayer] = {}
var music := AudioStreamPlayer.new()
var rhythm := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music)
	add_child(rhythm)
	add_sound(&"hit", PADDLE_HIT, 32)
	add_sound(&"score", GOAL)

	var samples := make_buffer(0.120)
	add_voice(samples, 0.0, 0.116, 980.0, 730.0, 0.27, 0.52)
	add_voice(samples, 0.0, 0.048, 1580.0, 1190.0, 0.10, 0.33)
	add_sound(&"wall", make_stream(samples), 32)

	samples = make_buffer(0.160)
	add_voice(samples, 0.000, 0.145, 156.0, 850.0, 0.19, 0.80)
	add_voice(samples, 0.027, 0.132, 295.0, 1700.0, 0.13, 0.55)
	add_dash_noise(samples)
	add_sound(&"dash", make_stream(samples))

	samples = make_buffer(0.960)
	add_voice(samples, 0.000, 0.152, 523.25, 523.25, 0.23, 0.60)
	add_voice(samples, 0.110, 0.152, 659.25, 659.25, 0.23, 0.60)
	add_voice(samples, 0.220, 0.180, 783.99, 783.99, 0.25, 0.60)
	add_voice(samples, 0.360, 0.596, 1046.50, 1046.50, 0.24, 0.60)
	add_voice(samples, 0.360, 0.576, 783.99, 783.99, 0.11, 0.42)
	add_voice(samples, 0.360, 0.563, 659.25, 659.25, 0.11, 0.42)
	add_voice(samples, 0.360, 0.593, 261.63, 261.63, 0.17, 0.28)
	add_sound(&"victory", make_stream(samples))
	for cue in CUES:
		var notes: Array = CUES[cue]
		var step := 0.11 if cue in [&"defeat", &"overdrive", &"power_score"] else 0.044
		samples = make_buffer(step * notes.size() + 0.10)
		for index in range(notes.size()):
			add_voice(samples, step * index, step + 0.098, notes[index], notes[index] * 0.98, 0.26, 0.50)
		add_sound(cue, make_stream(samples))
	for kind in range(14):
		var root_hz := 300.0 * pow(2.0, float(kind) / 17.0)
		var fifth := root_hz * (1.5 if kind % 2 == 0 else 1.25)
		samples = make_buffer(0.23)
		add_voice(samples, 0.0, 0.10, root_hz, root_hz, 0.23, 0.75)
		add_voice(samples, 0.073, 0.152, fifth, fifth * (1.16 if kind % 3 == 0 else 1.0), 0.26, 0.43)
		add_sound(StringName("pickup_%d" % kind), make_stream(samples))
	if AudioServer.get_driver_name() != "Dummy":
		build_music()


func play(sound_name: StringName, pitch: float = 1.0) -> void:
	var player := players[sound_name]
	player.pitch_scale = pitch
	player.play()


func stop_all() -> void:
	for player in players.values():
		player.stop()

func stop_music() -> void:
	music.stop()
	rhythm.stop()


func make_buffer(duration: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(roundi(duration * SAMPLE_RATE))
	return samples


func add_voice(samples: PackedFloat32Array, offset: float, duration: float,
		start_hz: float, end_hz: float, gain: float, brightness: float) -> void:
	var start := roundi(offset * SAMPLE_RATE)
	var length := mini(roundi(duration * SAMPLE_RATE), samples.size() - start)
	var phase := 0.0
	for i in range(length):
		var progress := float(i) / float(length - 1)
		var frequency := lerpf(start_hz, end_hz, progress)
		phase += TAU * frequency / SAMPLE_RATE
		var attack := minf(float(i) / (0.004 * SAMPLE_RATE), 1.0)
		var decay := (1.0 - progress) * (1.0 - progress)
		var harmonics := 0.34 * sin(phase * 2.0) + 0.22 * sin(phase * 3.0)
		samples[start + i] += gain * attack * decay * (sin(phase) + brightness * harmonics)


func add_dash_noise(samples: PackedFloat32Array) -> void:
	var noise := RandomNumberGenerator.new()
	noise.seed = 1279
	var low := 0.0
	for i in range(samples.size()):
		var progress := float(i) / float(samples.size() - 1)
		var value := noise.randf_range(-1.0, 1.0)
		low = lerpf(low, value, 0.20)
		var envelope := sin(PI * progress) * (1.0 - progress)
		samples[i] += 0.20 * envelope * (value - low)


func make_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in range(samples.size()):
		pcm.encode_s16(i * 2, roundi(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = pcm
	return stream


func add_sound(sound_name: StringName, stream: AudioStream, polyphony: int = 2) -> void:
	var player := AudioStreamPlayer.new()
	player.name = sound_name
	player.stream = stream
	player.bus = &"SFX"
	player.max_polyphony = polyphony
	players[sound_name] = player
	add_child(player)


func build_music() -> void:
	# Two synchronized loops share a 120 BPM, four-bar progression.
	var bass := make_buffer(8.0)
	var beat := make_buffer(8.0)
	var roots := [110.0, 87.307, 130.813, 98.0]
	for i in range(32):
		var note: float = roots[int(i / 8.0)] * (2.0 if i % 4 == 3 else 1.0)
		var at := i * 0.25
		add_voice(bass, at, 0.25, note, note, 0.17, 0.46)
		if i % 2 == 0:
			add_voice(beat, at, 0.14, 105.0, 49.0, 0.3, 0.15)
		else:
			add_voice(beat, at, 0.065, 3890.0, 2740.0, 0.11, 0.13)
		var lead := note * (4.0 if i % 4 == 1 else 3.0)
		add_voice(beat, at, 0.22, lead, lead, 0.12, 0.30)
	for pair in [[music, bass, -12.0], [rhythm, beat, -52.0]]:
		var player: AudioStreamPlayer = pair[0]
		var stream := make_stream(pair[1])
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = pair[1].size()
		player.stream = stream
		player.bus = &"Music"
		player.volume_db = pair[2]
		player.play()


func set_intensity(value: float, delta: float) -> void:
	rhythm.volume_db = move_toward(rhythm.volume_db, lerpf(-52.0, -11.0, value), delta * 37.0)
