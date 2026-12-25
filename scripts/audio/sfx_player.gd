class_name SfxPlayer
extends Node
## Plays the game's sounds. One player per sound so effects can overlap, and a
## looping motor hum whose pitch follows how fast Pip is moving. Muting stops
## everything and keeps it stopped.

var muted: bool = false:
	set(value):
		muted = value
		if muted:
			stop_motor()

var _players: Dictionary = {}
var _motor_on: bool = false


func _ready() -> void:
	for sound: String in Sfx.NAMES:
		var player := AudioStreamPlayer.new()
		player.name = sound.capitalize()
		player.stream = Sfx.get_stream(sound)
		player.volume_db = -6.0
		add_child(player)
		_players[sound] = player
	(_players["motor"] as AudioStreamPlayer).volume_db = -14.0


## Plays a one-shot sound by name. `semitones` shifts its pitch (each semitone multiplies the
## frequency by 2^(1/12)): a run of rising stars uses 0, 2, 4. Unknown names and a muted player do nothing.
func play(sound: String, semitones: float = 0.0) -> void:
	if muted or sound == "motor" or not _players.has(sound):
		return
	var player: AudioStreamPlayer = _players[sound]
	player.pitch_scale = pow(2.0, semitones / 12.0)
	player.play()


## Keeps the motor hum going; `speed` is how fast Pip's wheels turn (0 = silent).
func set_motor(speed: float) -> void:
	if muted or not _players.has("motor"):
		return
	var player: AudioStreamPlayer = _players["motor"]
	if speed > 0.01:
		player.pitch_scale = clampf(0.85 + speed * 0.25, 0.8, 1.6)
		if not _motor_on:
			player.play()
			_motor_on = true
	else:
		stop_motor()


func stop_motor() -> void:
	if _motor_on and _players.has("motor"):
		(_players["motor"] as AudioStreamPlayer).stop()
	_motor_on = false


func is_motor_on() -> bool:
	return _motor_on
