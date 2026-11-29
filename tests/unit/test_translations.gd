extends GutTest
## Translations: the flat text table.


func test_loads_a_valid_table() -> void:
	var result: Translations.LoadResult = Translations.from_dict({"a.b": "Hello", "c": "World"})
	assert_true(result.is_ok())
	assert_true(result.table.has("a.b"))
	assert_eq(result.table.text("a.b"), "Hello")
	assert_eq(result.table.text("c"), "World")
	assert_eq(result.table.keys().size(), 2)


func test_a_missing_key_gives_empty_text_not_a_crash() -> void:
	var table: Translations = Translations.from_dict({"a": "x"}).table
	assert_false(table.has("nope"))
	assert_eq(table.text("nope"), "")
	assert_eq(table.text(""), "")


func test_rejects_bad_tables() -> void:
	for bad: Variant in [null, 5, "text", []]:
		var result: Translations.LoadResult = Translations.from_dict(bad)
		assert_false(result.is_ok(), str(bad))
		assert_null(result.table)
	assert_false(Translations.from_dict({"a": 5}).is_ok(), "a value must be text")
	assert_false(Translations.from_dict({"a": null}).is_ok())
	assert_false(Translations.from_dict({"a": ["x"]}).is_ok())
	assert_false(Translations.from_dict({"": "x"}).is_ok(), "a key must be non-empty")
	assert_false(Translations.from_dict({7: "x"}).is_ok(), "a key must be text")


func test_every_bad_entry_is_reported() -> void:
	var result: Translations.LoadResult = Translations.from_dict({"a": 1, "b": 2, "": "x"})
	assert_false(result.is_ok())
	assert_eq(result.errors.size(), 3)


func test_key_helpers_build_the_documented_keys() -> void:
	assert_eq(Translations.mission_key("w1_m1_wake_up_pip", "name"), "mission.w1_m1_wake_up_pip.name")
	assert_eq(Translations.world_key("w1_workshop_yard"), "world.w1_workshop_yard.name")


func test_mission_text_looks_up_by_mission_and_field() -> void:
	var table: Translations = Translations.from_dict({"mission.m1.name": "Wake Up"}).table
	assert_eq(table.mission_text("m1", "name"), "Wake Up")
	assert_eq(table.mission_text("m1", "task"), "")
	assert_eq(table.mission_text("m2", "name"), "")


func test_the_table_does_not_alias_its_input() -> void:
	var data: Dictionary = {"a": "one"}
	var table: Translations = Translations.from_dict(data).table
	data["a"] = "changed"
	data["b"] = "new"
	assert_eq(table.text("a"), "one")
	assert_false(table.has("b"))


func test_a_missing_file_is_an_error() -> void:
	var result: Translations.LoadResult = Translations.load_file("res://data/translations/nope.json")
	assert_false(result.is_ok())
	assert_true(" ".join(result.errors).contains("Missing translation file"))


func test_the_real_english_file_loads() -> void:
	var result: Translations.LoadResult = Translations.load_file("res://data/translations/en.json")
	assert_true(result.is_ok(), ", ".join(result.errors))
	assert_gt(result.table.keys().size(), 30)


func test_unicode_text_survives() -> void:
	var table: Translations = Translations.from_dict({"k": "Pip’s big day — café"}).table
	assert_eq(table.text("k"), "Pip’s big day — café")
