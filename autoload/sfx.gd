extends Node
## Sonido sintetizado en tiempo de ejecución (sin archivos de audio).
## Cada aterrizaje toca una nota de una escala pentatónica, así las rachas "tocan" una melodía.

const RATE := 22050
const PAD_RATE := 16000
## Pentatónica de La menor, dos octavas.
const SCALE := [220.0, 261.63, 293.66, 329.63, 392.0, 440.0, 523.25, 587.33, 659.25, 783.99, 880.0, 1046.5]

var _notes: Array[AudioStreamWAV] = []
var _coin: AudioStreamWAV
var _death: AudioStreamWAV
var _jump: AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music := AudioStreamPlayer.new()
var _thread: Thread


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for f in SCALE:
		_notes.append(_bell(f))
	_coin = _make(0.12, func(t): return (sin(TAU * 1318.5 * t) if t < 0.05 else sin(TAU * 1975.5 * t)) * exp(-t * 18.0) * 0.35)
	_death = _make(0.6, func(t): return sin(TAU * (300.0 - 380.0 * t) * t) * exp(-t * 4.0) * 0.4 + (randf() * 2.0 - 1.0) * exp(-t * 8.0) * 0.15)
	_jump = _make(0.08, func(t): return sin(TAU * (500.0 + 2500.0 * t) * t) * exp(-t * 40.0) * 0.18)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music.volume_db = -14.0
	add_child(_music)
	apply_sound()
	_thread = Thread.new()
	_thread.start(_build_pad)


func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()


func apply_sound() -> void:
	AudioServer.set_bus_mute(0, not Save.sound)


func note(i: int) -> void:
	_play(_notes[posmod(i, _notes.size())])


func coin() -> void:
	_play(_coin)


func death() -> void:
	_play(_death)


func jump() -> void:
	_play(_jump, -6.0)


func _play(s: AudioStream, db := 0.0) -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = s
	p.volume_db = db
	p.play()


func _bell(f: float) -> AudioStreamWAV:
	return _make(0.9, _bell_sample.bind(f))


func _bell_sample(t: float, f: float) -> float:
	var env := exp(-t * 5.0) * minf(1.0, t * 400.0)
	return (sin(TAU * f * t) * 0.6 + sin(TAU * f * 2.0 * t) * 0.25 * exp(-t * 6.0) + sin(TAU * f * 3.01 * t) * 0.1 * exp(-t * 10.0)) * env * 0.45


func _make(seconds: float, fn: Callable, rate := RATE) -> AudioStreamWAV:
	var n := int(seconds * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := clampf(fn.call(float(i) / rate), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


## Pad ambiental en bucle: cuatro acordes suaves, generado en otro hilo para no congelar el arranque.
func _build_pad() -> void:
	var chords := [[110.0, 164.81, 220.0, 261.63], [87.31, 130.81, 174.61, 220.0], [130.81, 196.0, 261.63, 329.63], [98.0, 146.83, 196.0, 246.94]]
	var seg := 4.0
	var n := int(seg * chords.size() * PAD_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / PAD_RATE
		var ci := int(t / seg)
		var lt := t - ci * seg
		var fade := minf(1.0, lt / 1.2) * minf(1.0, (seg - lt) / 1.2)
		var v := 0.0
		for k in 4:
			var f: float = chords[ci][k]
			v += sin(TAU * f * t + sin(TAU * 0.3 * t + k) * 0.6) * (0.5 if k == 0 else 0.3)
		v *= fade * 0.22 * (0.8 + 0.2 * sin(TAU * 0.125 * t))
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = PAD_RATE
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	call_deferred("_start_music", w)


func _start_music(w: AudioStreamWAV) -> void:
	_music.stream = w
	_music.play()
