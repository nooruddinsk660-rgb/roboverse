extends GutTest
## MusicTheory, MusicBuilder and MusicDirector: exact tuning, the right notes at the right
## time, a seamless loop, sane loudness, deterministic output.

var _stream: AudioStreamWAV = null
var _samples := PackedFloat32Array()


func before_all() -> void:
	var builder := MusicBuilder.new(11)
	_stream = builder.build()
	_samples = Sfx.samples_of(_stream)


# ----------------------------------------------------------------------- theory --

func test_a440_is_midi_69() -> void:
	assert_almost_eq(MusicTheory.midi_to_frequency(69.0), 440.0, 1.0e-9)


func test_middle_c_is_261_626_hertz() -> void:
	assert_almost_eq(MusicTheory.midi_to_frequency(60.0), 261.6256, 0.001)


func test_an_octave_doubles_the_frequency() -> void:
	for note: int in [24, 40, 60, 77]:
		assert_almost_eq(MusicTheory.midi_to_frequency(note + 12.0) / MusicTheory.midi_to_frequency(float(note)), 2.0, 1.0e-9)


func test_a_semitone_is_the_twelfth_root_of_two() -> void:
	assert_almost_eq(MusicTheory.midi_to_frequency(61.0) / MusicTheory.midi_to_frequency(60.0), pow(2.0, 1.0 / 12.0), 1.0e-9)


func test_a_perfect_fifth_is_close_to_three_halves() -> void:
	assert_almost_eq(MusicTheory.midi_to_frequency(67.0) / MusicTheory.midi_to_frequency(60.0), 1.5, 0.002)


func test_frequency_and_midi_round_trip() -> void:
	for note: float in [21.0, 48.0, 60.0, 69.5, 100.0]:
		assert_almost_eq(MusicTheory.frequency_to_midi(MusicTheory.midi_to_frequency(note)), note, 1.0e-9)


func test_triads_have_the_right_intervals() -> void:
	assert_eq(MusicTheory.triad(60), [60, 64, 67] as Array[int])
	assert_eq(MusicTheory.triad(57, true), [57, 60, 64] as Array[int])


func test_the_pentatonic_scale_spans_octaves() -> void:
	assert_eq(MusicTheory.pentatonic(60, 1), [60, 62, 64, 67, 69] as Array[int])
	assert_eq(MusicTheory.pentatonic(60, 2).size(), 10)
	assert_eq(MusicTheory.pentatonic(60, 2)[5], 72)


func test_goertzel_finds_a_pure_tone_and_its_amplitude() -> void:
	var rate: float = 22050.0
	var samples := PackedFloat32Array()
	for i: int in 22050:
		samples.append(0.6 * sin(TAU * 440.0 * i / rate))
	assert_almost_eq(MusicTheory.goertzel(samples, 0, 22050, 440.0, rate), 0.6, 0.01)
	assert_lt(MusicTheory.goertzel(samples, 0, 22050, 523.25, rate), 0.01, "no energy at another note")


func test_goertzel_separates_two_tones() -> void:
	var rate: float = 22050.0
	var samples := PackedFloat32Array()
	for i: int in 22050:
		samples.append(0.5 * sin(TAU * 330.0 * i / rate) + 0.25 * sin(TAU * 660.0 * i / rate))
	assert_almost_eq(MusicTheory.goertzel(samples, 0, 22050, 330.0, rate), 0.5, 0.01)
	assert_almost_eq(MusicTheory.goertzel(samples, 0, 22050, 660.0, rate), 0.25, 0.01)


# ---------------------------------------------------------------------- the loop --

func test_the_timing_is_exact_whole_samples() -> void:
	assert_eq(MusicBuilder.RATE % MusicBuilder.BPM, 0, "90 BPM divides 22050 Hz exactly")
	assert_eq(MusicBuilder.BEAT_SAMPLES, 14700)
	assert_eq(MusicBuilder.LENGTH, 14700 * 16)


func test_the_stream_is_a_looping_mono_16_bit_wave_of_the_exact_length() -> void:
	assert_eq(_stream.format, AudioStreamWAV.FORMAT_16_BITS)
	assert_eq(_stream.mix_rate, 22050)
	assert_false(_stream.stereo)
	assert_eq(_stream.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_eq(_stream.loop_begin, 0)
	assert_eq(_stream.loop_end, MusicBuilder.LENGTH)
	assert_eq(_samples.size(), MusicBuilder.LENGTH)


func test_the_loop_is_about_ten_and_a_half_seconds() -> void:
	assert_almost_eq(float(MusicBuilder.LENGTH) / MusicBuilder.RATE, 10.667, 0.01)


func test_the_loop_seam_has_no_click() -> void:
	# The jump across the seam must be no bigger than the ordinary sample-to-sample change.
	var seam: float = absf(_samples[0] - _samples[_samples.size() - 1])
	var typical: float = 0.0
	for i: int in range(1000, 60000):
		typical = maxf(typical, absf(_samples[i + 1] - _samples[i]))
	assert_lte(seam, typical * 1.5 + 1.0e-4, "seam jump %.5f vs ordinary %.5f" % [seam, typical])


func test_a_note_that_rings_past_the_end_wraps_to_the_start() -> void:
	# The pad of bar 4 rings through the end and must still be sounding at the very start of bar 1.
	var start_energy: float = 0.0
	for i: int in 400:
		start_energy += absf(_samples[i])
	assert_gt(start_energy / 400.0, 0.001)


func test_loudness_is_safe_and_audible() -> void:
	var peak: float = 0.0
	var total: float = 0.0
	var squares: float = 0.0
	for value: float in _samples:
		peak = maxf(peak, absf(value))
		total += value
		squares += value * value
	assert_almost_eq(peak, MusicBuilder.PEAK, 0.005)
	assert_gt(sqrt(squares / _samples.size()), 0.04, "audible")
	assert_lt(sqrt(squares / _samples.size()), 0.2, "not harsh")
	assert_lt(absf(total / _samples.size()), 0.004, "no DC offset")


func test_no_sample_is_invalid() -> void:
	for value: float in _samples:
		assert_false(is_nan(value) or is_inf(value))
		assert_true(absf(value) <= 1.0)


func _band(bar: int, midi_note: int) -> float:
	var bar_len: int = MusicBuilder.BEAT_SAMPLES * 4
	return MusicTheory.goertzel(_samples, bar * bar_len, bar_len, MusicTheory.midi_to_frequency(float(midi_note)), 22050.0)


func test_each_bar_plays_its_chord() -> void:
	# C major (C E G), A minor (A C E), F major (F A C), G major (G B D), heard an octave below middle
	# register by the pad. Chord tones must stand well above notes that are not in the key at all.
	var chords: Array = [[48, 52, 55], [45, 48, 52], [41, 45, 48], [43, 47, 50]]
	for bar: int in 4:
		var chord_strength: float = 0.0
		for note: int in chords[bar]:
			chord_strength += _band(bar, note)
		chord_strength /= 3.0
		var wrong: float = (_band(bar, 49) + _band(bar, 51) + _band(bar, 54) + _band(bar, 56) + _band(bar, 58)) / 5.0  # C#, D#, F#, G#, A#
		assert_gt(chord_strength, wrong * 4.0, "bar %d: chord %.5f vs out-of-key %.5f" % [bar + 1, chord_strength, wrong])


func test_each_chord_has_the_right_third() -> void:
	# The third makes a chord major or minor: E (not Eb) in C, C (not C#) in A minor,
	# A (not Ab) in F, B (not Bb) in G.
	var thirds: Array = [[52, 51], [48, 49], [45, 44], [47, 46]]
	for bar: int in 4:
		var right: float = _band(bar, thirds[bar][0])
		var other: float = _band(bar, thirds[bar][1])
		assert_gt(right, other * 3.0, "bar %d: %.5f vs %.5f" % [bar + 1, right, other])


func test_the_bass_plays_the_chord_root() -> void:
	# Bass roots two octaves below: C2 (36), A1 (33), F1 (29), G1 (31).
	var roots: Array[int] = [36, 33, 29, 31]
	for bar: int in 4:
		var root: float = _band(bar, roots[bar] + 0)
		var tritone: float = _band(bar, roots[bar] + 6)
		assert_gt(root, tritone * 3.0, "bar %d" % (bar + 1))


func test_the_music_stays_in_the_key_overall() -> void:
	var in_key: float = 0.0
	for note: int in [60, 62, 64, 65, 67, 69, 71]:  # C D E F G A B
		in_key += MusicTheory.goertzel(_samples, 0, _samples.size(), MusicTheory.midi_to_frequency(float(note)), 22050.0)
	var out_of_key: float = 0.0
	for note: int in [61, 63, 66, 68, 70]:  # C# D# F# G# A#
		out_of_key += MusicTheory.goertzel(_samples, 0, _samples.size(), MusicTheory.midi_to_frequency(float(note)), 22050.0)
	# Measured with the shipped seed: in-key notes are about 3.1 times stronger on average, since
	# the bell overtones and the leakage of a finite window put a little energy everywhere.
	assert_gt(in_key / 7.0, (out_of_key / 5.0) * 2.5)


func test_the_same_seed_gives_identical_music_and_another_seed_differs() -> void:
	var again: AudioStreamWAV = MusicBuilder.new(11).build()
	assert_eq(hash(again.data), hash(_stream.data))
	var other: AudioStreamWAV = MusicBuilder.new(12).build()
	assert_ne(hash(other.data), hash(_stream.data))


func test_building_in_slices_gives_the_same_result_as_building_at_once() -> void:
	var builder := MusicBuilder.new(11)
	var stream: AudioStreamWAV = await builder.build_async(self, 2.0)
	assert_eq(hash(stream.data), hash(_stream.data))


func test_there_is_a_sensible_number_of_jobs_to_spread_over_frames() -> void:
	var count: int = MusicBuilder.new(11).job_count()
	assert_gt(count, 200, "many small jobs, so no single one freezes a frame")
	assert_lt(count, 1200)


# --------------------------------------------------------------------- director --

func test_decibel_conversions() -> void:
	assert_almost_eq(MusicDirector.db_to_amplitude(0.0), 1.0, 1.0e-9)
	assert_almost_eq(MusicDirector.db_to_amplitude(-6.0206), 0.5, 0.0001)
	assert_almost_eq(MusicDirector.db_to_amplitude(-20.0), 0.1, 1.0e-9)
	assert_almost_eq(MusicDirector.amplitude_to_db(0.1), -20.0, 1.0e-9)
	assert_almost_eq(MusicDirector.amplitude_to_db(0.0), MusicDirector.SILENT_DB, 1.0e-9)


func test_the_decibel_conversion_round_trips() -> void:
	for db: float in [-40.0, -21.0, -13.0, -3.0]:
		assert_almost_eq(MusicDirector.amplitude_to_db(MusicDirector.db_to_amplitude(db)), db, 1.0e-9)


func _director() -> MusicDirector:
	var director := MusicDirector.new()
	add_child_autofree(director)
	return director


func test_the_director_is_silent_until_music_is_ready() -> void:
	var director: MusicDirector = _director()
	assert_eq(director.target_amplitude(), 0.0)
	assert_false(director.is_playing())


func test_ready_music_fades_in_to_the_normal_level() -> void:
	var director: MusicDirector = _director()
	director.set_stream(_stream)
	assert_true(director.is_ready())
	for _i: int in 240:
		director._process(1.0 / 60.0)
	assert_almost_eq(director.current_db(), MusicDirector.NORMAL_DB, 0.3)
	assert_true(director.is_playing())


func test_ducking_lowers_the_volume_and_unducking_restores_it() -> void:
	var director: MusicDirector = _director()
	director.set_stream(_stream)
	for _i: int in 240:
		director._process(1.0 / 60.0)
	director.duck(true)
	for _i: int in 240:
		director._process(1.0 / 60.0)
	assert_almost_eq(director.current_db(), MusicDirector.DUCKED_DB, 0.3)
	director.duck(false)
	for _i: int in 240:
		director._process(1.0 / 60.0)
	assert_almost_eq(director.current_db(), MusicDirector.NORMAL_DB, 0.3)


func test_the_volume_moves_smoothly_not_in_a_jump() -> void:
	var director: MusicDirector = _director()
	director.set_stream(_stream)
	for _i: int in 240:
		director._process(1.0 / 60.0)
	director.duck(true)
	director._process(1.0 / 60.0)
	assert_gt(director.current_db(), MusicDirector.DUCKED_DB + 3.0, "one frame later it has not jumped all the way")


func test_muting_fades_out_and_stops_the_player() -> void:
	var director: MusicDirector = _director()
	director.set_stream(_stream)
	for _i: int in 120:
		director._process(1.0 / 60.0)
	director.set_muted(true)
	for _i: int in 400:
		director._process(1.0 / 60.0)
	assert_false(director.is_playing())
	assert_lt(director.current_db(), -40.0)


func test_unmuting_brings_the_music_back() -> void:
	var director: MusicDirector = _director()
	director.set_stream(_stream)
	director.set_muted(true)
	for _i: int in 400:
		director._process(1.0 / 60.0)
	director.set_muted(false)
	for _i: int in 300:
		director._process(1.0 / 60.0)
	assert_true(director.is_playing())
	assert_almost_eq(director.current_db(), MusicDirector.NORMAL_DB, 0.5)
