class_name MusicTheory
extends RefCounted
## The small amount of music theory the soundtrack needs, as exact maths.
##
## Equal temperament: the octave is split into 12 equal semitones, so a note n
## semitones above A4 (MIDI note 69, 440 Hz) has the frequency
##     f(n) = 440 * 2^((n - 69) / 12)
## and every semitone multiplies the frequency by 2^(1/12) = 1.0594631.

const A4_MIDI: float = 69.0
const A4_HZ: float = 440.0
const MAJOR_TRIAD: Array[int] = [0, 4, 7]
const MINOR_TRIAD: Array[int] = [0, 3, 7]
const MAJOR_PENTATONIC: Array[int] = [0, 2, 4, 7, 9]


static func midi_to_frequency(midi_note: float) -> float:
	return A4_HZ * pow(2.0, (midi_note - A4_MIDI) / 12.0)


static func frequency_to_midi(frequency: float) -> float:
	return A4_MIDI + 12.0 * log(frequency / A4_HZ) / log(2.0)


## The notes of a triad on `root` (MIDI numbers).
static func triad(root: int, minor: bool = false) -> Array[int]:
	var notes: Array[int] = []
	for interval: int in (MINOR_TRIAD if minor else MAJOR_TRIAD):
		notes.append(root + interval)
	return notes


## Notes of the major pentatonic scale on `root` across `octaves` octaves.
static func pentatonic(root: int, octaves: int = 2) -> Array[int]:
	var notes: Array[int] = []
	for octave: int in octaves:
		for interval: int in MAJOR_PENTATONIC:
			notes.append(root + 12 * octave + interval)
	return notes


## The Goertzel algorithm: the strength of ONE frequency in a signal, much cheaper than a full
## transform. Returns the amplitude of the sine wave component at `frequency` (a pure sine of
## amplitude A gives about A). Used by tests to check which notes are really in the audio.
static func goertzel(samples: PackedFloat32Array, start: int, length: int, frequency: float, rate: float) -> float:
	var omega: float = TAU * frequency / rate
	var coefficient: float = 2.0 * cos(omega)
	var s_prev: float = 0.0
	var s_prev2: float = 0.0
	var end: int = mini(start + length, samples.size())
	for i: int in range(start, end):
		var s: float = samples[i] + coefficient * s_prev - s_prev2
		s_prev2 = s_prev
		s_prev = s
	var count: int = end - start
	var power: float = s_prev * s_prev + s_prev2 * s_prev2 - coefficient * s_prev * s_prev2
	return 2.0 * sqrt(maxf(power, 0.0)) / maxf(count, 1)
