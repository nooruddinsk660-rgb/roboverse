class_name SaveStore
extends RefCounted
## Reads and writes the save file so that closing or killing the app at any
## moment leaves a readable file:
##   1. write the new data to <file>.tmp
##   2. move the current good file to <file>.bak
##   3. move .tmp into place
## Loading tries the file, then .tmp (killed between 2 and 3), then .bak.

const DEFAULT_PATH: String = "user://save.json"
const MAX_BYTES: int = 1_000_000

enum Status { NEW, LOADED, RECOVERED, DAMAGED, NEWER }


class Loaded extends RefCounted:
	var data: SaveData = SaveData.new()
	var status: int = Status.NEW


var path: String = DEFAULT_PATH
## Set when the file comes from a newer version of the game: it is never overwritten.
var read_only: bool = false


func _init(file_path: String = DEFAULT_PATH) -> void:
	path = file_path


static func _read(file_path: String) -> Variant:
	if not FileAccess.file_exists(file_path):
		return null
	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return null
	var json := JSON.new()  # JSON.parse_string would log an engine error for a damaged file
	if json.parse(file.get_as_text()) != OK:
		return null
	return json.data


func load_data() -> Loaded:
	var result := Loaded.new()
	read_only = false
	var main: Variant = _read(path)
	if SaveData.version_of(main) > SaveData.VERSION:
		read_only = true
		result.status = Status.NEWER
		return result
	var data: SaveData = SaveData.from_dict(main)
	if data != null:
		result.data = data
		result.status = Status.LOADED
		return result
	var damaged: bool = FileAccess.file_exists(path)
	for other: String in [path + ".tmp", path + ".bak"]:
		data = SaveData.from_dict(_read(other))
		if data != null:
			result.data = data
			result.status = Status.RECOVERED
			break
	if result.status == Status.NEW and (damaged or FileAccess.file_exists(path + ".bak")):
		result.status = Status.DAMAGED
	if damaged:  # keep the unreadable file for a grown-up or a bug report
		DirAccess.rename_absolute(path, path + ".damaged")
	return result


## False when nothing could be written; the game carries on and tries next time.
func write(data: SaveData) -> bool:
	if read_only:
		return false
	var file: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data.to_dict()))
	file.flush()
	var failed: bool = file.get_error() != OK
	file.close()
	if failed:
		return false
	if SaveData.from_dict(_read(path)) != null:  # never replace a good backup with a bad file
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path) == OK
