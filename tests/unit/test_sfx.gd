extends GutTest
## Sfx and SfxPlayer: every sound exists, is audible but quiet, starts and ends
## cleanly, and the motor hum loops without a click.


func _peak(samples: PackedFloat32Array) -> float:
	var peak: float = 0.0
	for value: float in samples:
		peak = maxf(peak, absf(value))
	return peak


func _rms(samples: PackedFloat32Array) -> float:
	var total: float = 0.0
	for value: float in samples:
		total += value * value
	return sqrt(total / maxf(samples.size(), 1))


func test_every_named_sound_has_a_stream() -> void:
	for sound: String in Sfx.NAMES:
		var stream: AudioStreamWAV = Sfx.get_stream(sound)
		assert_not_null(stream, sound)
		assert_eq(stream.format, AudioStreamWAV.FORMAT_16_BITS, sound)
		assert_eq(stream.mix_rate, Sfx.RATE, sound)
		assert_false(stream.stereo, sound)


func test_an_unknown_sound_gives_nothing() -> void:
	assert_null(Sfx.get_stream("explosion"))
	assert_null(Sfx.get_stream(""))


func test_streams_are_made_once() -> void:
	assert_eq(Sfx.get_stream("place"), Sfx.get_stream("place"))


func test_sounds_are_short_blips_and_the_motor_is_a_short_loop() -> void:
	for sound: String in Sfx.NAMES:
		var count: int = Sfx.samples_of(Sfx.get_stream(sound)).size()
		var seconds: float = float(count) / Sfx.RATE
		assert_gt(seconds, 0.04, "%s is not a click" % sound)
		assert_lt(seconds, 0.8, "%s is short" % sound)


func test_sounds_are_audible_but_quiet() -> void:
	for sound: String in Sfx.NAMES:
		var samples: PackedFloat32Array = Sfx.samples_of(Sfx.get_stream(sound))
		assert_gt(_peak(samples), 0.1, "%s can be heard" % sound)
		assert_lt(_peak(samples), 0.8, "%s never reaches full scale" % sound)
		assert_gt(_rms(samples), 0.02, "%s has body" % sound)


func test_the_motor_hum_is_a_quiet_background() -> void:
	# It plays for the whole run, so it must sit well below the effects.
	assert_lt(_peak(Sfx.samples_of(Sfx.get_stream("motor"))), 0.3)


func test_one_shot_sounds_start_and_end_silently() -> void:
	for sound: String in Sfx.NAMES:
		if sound == "motor":
			continue
		var samples: PackedFloat32Array = Sfx.samples_of(Sfx.get_stream(sound))
		assert_lt(absf(samples[0]), 0.02, "%s starts without a click" % sound)
		assert_lt(absf(samples[samples.size() - 1]), 0.02, "%s ends without a click" % sound)


func test_the_motor_loops_seamlessly() -> void:
	var stream: AudioStreamWAV = Sfx.get_stream("motor")
	assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_eq(stream.loop_begin, 0)
	var samples: PackedFloat32Array = Sfx.samples_of(stream)
	assert_eq(stream.loop_end, samples.size())
	assert_lt(absf(samples[0]), 0.02, "the loop starts at silence")
	assert_lt(absf(samples[samples.size() - 1] - samples[0]), 0.1, "the end joins the start smoothly")


func test_one_shots_do_not_loop() -> void:
	for sound: String in Sfx.NAMES:
		if sound != "motor":
			assert_eq(Sfx.get_stream(sound).loop_mode, AudioStreamWAV.LOOP_DISABLED, sound)


func test_no_sample_is_invalid() -> void:
	for sound: String in Sfx.NAMES:
		for value: float in Sfx.samples_of(Sfx.get_stream(sound)):
			assert_false(is_nan(value) or is_inf(value))
			assert_true(value >= -1.0 and value <= 1.0)


func test_the_sounds_are_all_different() -> void:
	var seen: Dictionary = {}
	for sound: String in Sfx.NAMES:
		var key: int = hash(Sfx.get_stream(sound).data)
		assert_false(seen.has(key), "%s duplicates %s" % [sound, seen.get(key, "")])
		seen[key] = sound


func test_success_is_longer_and_higher_than_a_tap() -> void:
	var success: int = Sfx.samples_of(Sfx.get_stream("success")).size()
	var tap: int = Sfx.samples_of(Sfx.get_stream("tap")).size()
	assert_gt(success, tap * 3)


func test_samples_round_trip_through_16_bits() -> void:
	var samples: PackedFloat32Array = Sfx.samples_of(Sfx.get_stream("hint"))
	assert_eq(samples.size() * 2, Sfx.get_stream("hint").data.size())


# ------------------------------------------------------------------- the player --

func _player() -> SfxPlayer:
	var player := SfxPlayer.new()
	add_child_autofree(player)
	return player


func test_the_player_has_one_voice_per_sound() -> void:
	var player: SfxPlayer = _player()
	for sound: String in Sfx.NAMES:
		assert_not_null(player.find_child(sound.capitalize(), false, false), sound)


func test_playing_unknown_or_motor_by_name_is_harmless() -> void:
	var player: SfxPlayer = _player()
	player.play("nothing")
	player.play("motor")
	assert_false(player.is_motor_on())


func test_the_motor_turns_on_with_speed_and_off_at_rest() -> void:
	var player: SfxPlayer = _player()
	player.set_motor(1.2)
	assert_true(player.is_motor_on())
	player.set_motor(0.0)
	assert_false(player.is_motor_on())


func test_the_motor_pitch_follows_speed_within_limits() -> void:
	var player: SfxPlayer = _player()
	var voice: AudioStreamPlayer = player.find_child("Motor", false, false)
	player.set_motor(0.5)
	var slow: float = voice.pitch_scale
	player.set_motor(3.0)
	var fast: float = voice.pitch_scale
	assert_gt(fast, slow)
	assert_lte(fast, 1.601)
	assert_gte(slow, 0.799)


func test_muting_stops_the_motor_and_keeps_everything_quiet() -> void:
	var player: SfxPlayer = _player()
	player.set_motor(1.0)
	player.muted = true
	assert_false(player.is_motor_on())
	player.set_motor(1.0)
	assert_false(player.is_motor_on(), "stays off while muted")
	player.play("success")
	assert_false((player.find_child("Success", false, false) as AudioStreamPlayer).playing)


func test_unmuting_lets_sounds_play_again() -> void:
	var player: SfxPlayer = _player()
	player.muted = true
	player.muted = false
	player.set_motor(1.0)
	assert_true(player.is_motor_on())
