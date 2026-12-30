extends GutTest
## The save file must survive damage, interruption and newer versions.

const PATH: String = "user://test_store.json"


func before_each() -> void:
	_wipe()


func after_all() -> void:
	_wipe()


func _wipe() -> void:
	for suffix: String in ["", ".tmp", ".bak", ".damaged"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _put(text: String, suffix: String = "") -> void:
	var file: FileAccess = FileAccess.open(PATH + suffix, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _sample(mask: int = 7) -> SaveData:
	var data := SaveData.new()
	data.stars = {"m1": mask}
	data.programs = {"m1": {"schema_version": 1, "mission_id": "m1", "blocks": []}}
	data.settings["sound"] = false
	data.last_mission = "m1"
	return data


func _load() -> SaveStore.Loaded:
	return SaveStore.new(PATH).load_data()


func test_no_file_means_a_fresh_start() -> void:
	var loaded: SaveStore.Loaded = _load()
	assert_eq(loaded.status, SaveStore.Status.NEW)
	assert_eq(loaded.data.stars, {})
	assert_eq(loaded.data.settings, SaveData.DEFAULT_SETTINGS)


func test_what_is_written_comes_back() -> void:
	assert_true(SaveStore.new(PATH).write(_sample()))
	var loaded: SaveStore.Loaded = _load()
	assert_eq(loaded.status, SaveStore.Status.LOADED)
	assert_eq(loaded.data.stars, {"m1": 7})
	assert_eq(loaded.data.last_mission, "m1")
	assert_false(loaded.data.settings["sound"])


func test_a_damaged_file_falls_back_to_the_spare() -> void:
	var store := SaveStore.new(PATH)
	store.write(_sample(1))
	store.write(_sample(3))
	_put("{\"version\": 1, \"sta")
	var loaded: SaveStore.Loaded = _load()
	assert_eq(loaded.status, SaveStore.Status.RECOVERED)
	assert_eq(loaded.data.stars, {"m1": 1}, "the one before")
	assert_true(FileAccess.file_exists(PATH + ".damaged"), "the bad file is kept")


func test_killed_between_the_two_renames_keeps_the_newest() -> void:
	_put(JSON.stringify(_sample(7).to_dict()), ".tmp")
	_put(JSON.stringify(_sample(1).to_dict()), ".bak")
	var loaded: SaveStore.Loaded = _load()
	assert_eq(loaded.status, SaveStore.Status.RECOVERED)
	assert_eq(loaded.data.stars, {"m1": 7})


func test_nothing_readable_starts_fresh_and_says_so() -> void:
	_put("garbage")
	_put("[1,2,3]", ".bak")
	var loaded: SaveStore.Loaded = _load()
	assert_eq(loaded.status, SaveStore.Status.DAMAGED)
	assert_eq(loaded.data.stars, {})


func test_a_damaged_file_never_replaces_the_good_spare() -> void:
	_put(JSON.stringify(_sample(3).to_dict()), ".bak")
	_put("garbage")
	SaveStore.new(PATH).write(_sample(7))
	_put("garbage")
	assert_eq(_load().data.stars, {"m1": 3})


func test_a_newer_games_save_is_never_overwritten() -> void:
	var newer: String = "{\"version\": 2, \"treasure\": true}"
	_put(newer)
	var store := SaveStore.new(PATH)
	assert_eq(store.load_data().status, SaveStore.Status.NEWER)
	assert_false(store.write(_sample()))
	assert_eq(FileAccess.get_file_as_string(PATH), newer)


func test_bad_entries_are_dropped_one_by_one() -> void:
	_put(JSON.stringify({"version": 1, "stars": {"good": 5, "big": 99, "half": 1.5, "word": "three", "zero": 0},
			"programs": {"good": {}, "bad": 4}, "settings": {"sound": "no", "fast": true, "extra": true},
			"last_mission": 12}))
	var data: SaveData = _load().data
	assert_eq(data.stars, {"good": 5})
	assert_eq(data.programs.keys(), ["good"])
	assert_true(data.settings["sound"], "a wrong type keeps the default")
	assert_true(data.settings["fast"])
	assert_false(data.settings.has("extra"))
	assert_eq(data.last_mission, "")


func test_a_file_cut_off_anywhere_never_breaks_loading() -> void:
	var whole: String = JSON.stringify(_sample().to_dict())
	for length: int in range(0, whole.length(), 3):
		_wipe()
		_put(whole.left(length))
		var loaded: SaveStore.Loaded = _load()
		assert_eq(loaded.data.stars, {}, "cut at %d" % length)


func test_starting_over_keeps_the_settings() -> void:
	var data: SaveData = _sample()
	data.clear_progress()
	assert_eq(data.stars, {})
	assert_eq(data.programs, {})
	assert_eq(data.last_mission, "")
	assert_false(data.settings["sound"])
