class_name MusicBuilder
extends RefCounted
## Builds the background music: a calm four-bar workshop loop (C - Am - F - G at 90
## beats per minute) from maths alone. Four voices: a soft bass, a sustained pad
## that plays the chord, a bell-like melody on the pentatonic scale, and a very quiet
## off-beat tick.
##
## SEAMLESS LOOP: every note is added into a circular buffer, so a note that rings
## past the end of bar 4 wraps round to the start of bar 1, exactly as it would in a
## real loop. The result has no click at the seam.
##
## TIMING: 90 BPM at 22050 Hz is exactly 14700 samples per beat, so beats fall on
## whole samples and the loop length is exactly bars * 4 * 14700.
##
## Built one note at a time ([method jobs]) so a phone can spread the work over many
## frames ([method build_async]) instead of freezing for a second.

const RATE: int = 22050
const BPM: int = 90
const BEAT_SAMPLES: int = RATE * 60 / BPM
const BEATS_PER_BAR: int = 4
const BARS: int = 4
const LENGTH: int = BEAT_SAMPLES * BEATS_PER_BAR * BARS
const PEAK: float = 0.33
## Samples rendered by one job. Small enough that one job fits in a few milliseconds on a phone.
const CHUNK: int = 2048
const BELL_SECONDS: float = 1.1

## Chord roots (MIDI) for the four bars, and whether each is minor: C, Am, F, G.
const ROOTS: Array[int] = [60, 57, 53, 55]
const MINOR: Array[bool] = [false, true, false, false]

var seed_value: int = 11
var _buffer := PackedFloat32Array()
var _jobs: Array[Callable] = []
var _rng := RandomNumberGenerator.new()


func _init(music_seed: int = 11) -> void:
	seed_value = music_seed
	_buffer.resize(LENGTH)
	_rng.seed = seed_value
	_plan()


func job_count() -> int:
	return _jobs.size()


## Builds the whole loop in one go (used by tests and tools).
func build() -> AudioStreamWAV:
	for job: Callable in _jobs:
		job.call()
	return _finish()


## Builds the loop a few milliseconds at a time, one note per step, awaiting a frame in between.
## `host` must be inside the scene tree. Emits nothing; just returns the stream when done.
func build_async(host: Node, budget_ms: float = 4.0) -> AudioStreamWAV:
	var index: int = 0
	while index < _jobs.size():
		var started: int = Time.get_ticks_usec()
		while index < _jobs.size() and (Time.get_ticks_usec() - started) / 1000.0 < budget_ms:
			_jobs[index].call()
			index += 1
		await host.get_tree().process_frame
	return await _finish_async(host)


## The raw samples so far (before the final scaling), for tests.
func get_buffer() -> PackedFloat32Array:
	return _buffer


# ------------------------------------------------------------------- the score --

func _plan() -> void:
	var bar_samples: int = BEAT_SAMPLES * BEATS_PER_BAR
	for bar: int in BARS:
		var root: int = ROOTS[bar]
		var chord: Array[int] = MusicTheory.triad(root, MINOR[bar])
		var start: int = bar * bar_samples
		# Bass: root on beats 1 and 3, an octave-and-a-half below the chord.
		for beat: int in [0, 2]:
			var note: int = root - 24
			_add_note_jobs(MusicTheory.midi_to_frequency(note), start + beat * BEAT_SAMPLES, 1.6, 0.30, 2.4, 0.004, [1.0, 0.5, 0.18])
		# Pad: the chord, softly held for the whole bar.
		for chord_note: int in chord:
			_add_note_jobs(MusicTheory.midi_to_frequency(chord_note - 12), start, 4.0, 0.075, 0.55, 0.12, [1.0, 0.25])
		# Melody: eight bell notes per bar. Strong beats use chord tones, the in-between ones any pentatonic note.
		var scale: Array[int] = MusicTheory.pentatonic(60, 2)
		var previous: int = chord[0] + 12
		for step: int in 8:
			if _rng.randf() < 0.18:
				continue  # a rest now and then, so it breathes
			var pick: int
			if step % 2 == 0:
				pick = chord[_rng.randi_range(0, 2)] + 12
			else:
				pick = scale[_rng.randi_range(0, scale.size() - 1)]
				# Prefer to move by small steps from the last note.
				if absi(pick - previous) > 7:
					pick = clampi(previous + (2 if pick > previous else -2), 60, 84)
			previous = pick
			var when: int = start + step * (BEAT_SAMPLES / 2)
			var bell_samples: int = int(BELL_SECONDS * RATE)
			for from: int in range(0, bell_samples, CHUNK):
				_jobs.append(_bell.bind(MusicTheory.midi_to_frequency(pick), when, 0.095 if step % 2 == 0 else 0.065,
						from, mini(from + CHUNK, bell_samples)))
		# A soft tick on every off-beat.
		for beat: int in BEATS_PER_BAR:
			_jobs.append(_tick.bind(start + beat * BEAT_SAMPLES + BEAT_SAMPLES / 2))


## Splits a sustained note into chunk-sized jobs.
func _add_note_jobs(frequency: float, start: int, seconds: float, amplitude: float, decay: float, attack: float, partials: Array) -> void:
	var count: int = int(seconds * RATE)
	for from: int in range(0, count, CHUNK):
		_jobs.append(_note.bind(frequency, start, seconds, amplitude, decay, attack, partials, from, mini(from + CHUNK, count)))


## Samples [from, to) of a sustained, softly attacking tone made of sine partials: frequency, start
## sample, length in seconds, amplitude, decay rate (1/s), attack seconds, partial amplitudes.
func _note(frequency: float, start: int, seconds: float, amplitude: float, decay: float, attack: float, partials: Array,
		from: int, to: int) -> void:
	var count: int = int(seconds * RATE)
	for i: int in range(from, to):
		var t: float = float(i) / RATE
		var envelope: float = exp(-t * decay) * minf(t / maxf(attack, 0.0005), 1.0)
		var tail: float = minf(float(count - i) / (RATE * 0.02), 1.0)
		var value: float = 0.0
		for p: int in partials.size():
			value += float(partials[p]) * sin(TAU * frequency * (p + 1) * t)
		_add(start + i, value * envelope * tail * amplitude)


## Samples [from, to) of a bell/marimba-like tone: strong fundamental plus inharmonic overtones
## that die away faster.
func _bell(frequency: float, start: int, amplitude: float, from: int, to: int) -> void:
	var count: int = int(BELL_SECONDS * RATE)
	for i: int in range(from, to):
		var t: float = float(i) / RATE
		var attack: float = minf(t / 0.004, 1.0)
		var tail: float = minf(float(count - i) / (RATE * 0.03), 1.0)
		var body: float = sin(TAU * frequency * t) * exp(-t * 3.2)
		var shimmer: float = 0.28 * sin(TAU * frequency * 3.98 * t) * exp(-t * 9.0)
		var click: float = 0.06 * sin(TAU * frequency * 10.2 * t) * exp(-t * 30.0)
		_add(start + i, (body + shimmer + click) * attack * tail * amplitude)


## A very short, very quiet burst of deterministic noise, like a brush on a drum.
func _tick(start: int) -> void:
	var count: int = int(0.04 * RATE)
	var state: int = 7919 + start
	for i: int in count:
		state = (state * 1103515245 + 12345) & 0x7fffffff
		var noise: float = float(state) / float(0x7fffffff) * 2.0 - 1.0
		var t: float = float(i) / RATE
		_add(start + i, noise * exp(-t * 110.0) * 0.018)


## Adds into the circular buffer: indices past the end wrap round to the start.
func _add(index: int, value: float) -> void:
	var wrapped: int = index % LENGTH
	_buffer[wrapped] += value


## Scales the loop to its target peak and wraps it as a looping stream.
func _finish() -> AudioStreamWAV:
	var scale: float = _scale_factor()
	var bytes := PackedByteArray()
	bytes.resize(LENGTH * 2)
	_encode(bytes, scale, 0, LENGTH)
	return _wrap(bytes)


## The same as [method _finish], in slices with a frame between them.
func _finish_async(host: Node) -> AudioStreamWAV:
	var scale: float = _scale_factor()
	var bytes := PackedByteArray()
	bytes.resize(LENGTH * 2)
	for from: int in range(0, LENGTH, CHUNK * 8):
		await host.get_tree().process_frame
		_encode(bytes, scale, from, mini(from + CHUNK * 8, LENGTH))
	return _wrap(bytes)


func _scale_factor() -> float:
	var peak: float = 0.0
	for value: float in _buffer:
		peak = maxf(peak, absf(value))
	return PEAK / peak if peak > 0.0 else 1.0


func _encode(bytes: PackedByteArray, scale: float, from: int, to: int) -> void:
	for i: int in range(from, to):
		bytes.encode_s16(i * 2, clampi(int(round(_buffer[i] * scale * 32767.0)), -32768, 32767))


func _wrap(bytes: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = LENGTH
	return stream
