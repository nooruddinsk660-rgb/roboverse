class_name MusicDirector
extends Node
## Plays the soundtrack and looks after its volume: fades in when ready, ducks
## (quietens) while Pip is running so the sound effects stand out, and goes silent
## when muted. The volume moves by an exact critically damped spring in the
## AMPLITUDE domain (not decibels), so fades sound smooth to the ear.
##
## Decibels: db = 20 log10(amplitude), so halving the amplitude is about -6 dB.

const NORMAL_DB: float = -13.0
const DUCKED_DB: float = -21.0
const SILENT_DB: float = -80.0

var muted: bool = false
var _ducked: bool = false
var _ready_to_play: bool = false
var _player: AudioStreamPlayer = null
var _level := Spring.new(4.0, 1.0, 0.0)


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "Music"
	_player.volume_db = SILENT_DB
	add_child(_player)


## Builds the loop a bit at a time over many frames, then starts playing and fades in.
func start_building() -> void:
	var builder := MusicBuilder.new()
	var stream: AudioStreamWAV = await builder.build_async(self)
	set_stream(stream)


func set_stream(stream: AudioStreamWAV) -> void:
	_player.stream = stream
	_ready_to_play = true
	_update_target()
	if not muted:
		_player.play()


func duck(on: bool) -> void:
	_ducked = on
	_update_target()


func set_muted(value: bool) -> void:
	muted = value
	if _player == null:
		return
	if muted:
		_update_target()
	elif _ready_to_play:
		if not _player.playing:
			_player.play()
		_update_target()


func is_ready() -> bool:
	return _ready_to_play


func is_playing() -> bool:
	return _player != null and _player.playing


func is_ducked() -> bool:
	return _ducked


## The amplitude (0..1) the volume is heading for.
func target_amplitude() -> float:
	if muted or not _ready_to_play:
		return 0.0
	return db_to_amplitude(DUCKED_DB if _ducked else NORMAL_DB)


static func db_to_amplitude(db: float) -> float:
	return pow(10.0, db / 20.0)


static func amplitude_to_db(amplitude: float) -> float:
	return maxf(20.0 * log(maxf(amplitude, 1.0e-4)) / log(10.0), SILENT_DB)


func current_db() -> float:
	return amplitude_to_db(_level.value)


func _update_target() -> void:
	_level.target = target_amplitude()


func _process(delta: float) -> void:
	_level.step(delta)
	if _player == null:
		return
	_player.volume_db = amplitude_to_db(_level.value)
	if muted and _player.playing and _level.value < 0.002:
		_player.stop()
