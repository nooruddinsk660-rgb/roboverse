extends GutTest
## Translations.format and placeholders_in.


func _table(entries: Dictionary) -> Translations:
	return Translations.from_dict(entries).table


func test_a_placeholder_is_replaced() -> void:
	var t: Translations = _table({"k": "Hello {name}!"})
	assert_eq(t.format("k", {"name": "Pip"}), "Hello Pip!")


func test_every_occurrence_is_replaced() -> void:
	var t: Translations = _table({"k": "{n} and {n} again, {m}."})
	assert_eq(t.format("k", {"n": 3, "m": "ok"}), "3 and 3 again, ok.")


func test_a_missing_parameter_stays_visible() -> void:
	var t: Translations = _table({"k": "Pass {pass} of {total}."})
	assert_eq(t.format("k", {"pass": 2}), "Pass 2 of {total}.")


func test_a_missing_key_gives_an_empty_string() -> void:
	assert_eq(_table({}).format("nothing", {"a": 1}), "")


func test_no_parameters_leaves_every_placeholder_visible() -> void:
	var t: Translations = _table({"k": "A {x} B"})
	assert_eq(t.format("k"), "A {x} B")


func test_numbers_and_other_values_become_text() -> void:
	var t: Translations = _table({"k": "{a}|{b}|{c}"})
	assert_eq(t.format("k", {"a": 7, "b": 2.5, "c": true}), "7|2.5|true")


func test_a_value_containing_braces_is_not_expanded_again() -> void:
	var t: Translations = _table({"k": "{a} {b}"})
	assert_eq(t.format("k", {"a": "{b}", "b": "X"}), "{b} X")


func test_text_that_only_looks_like_a_placeholder_is_left_alone() -> void:
	var t: Translations = _table({"k": "Set {} and {Upper} and {a b} and {open"})
	assert_eq(t.format("k", {"Upper": "no", "a b": "no"}), "Set {} and {Upper} and {a b} and {open")


func test_a_text_with_no_placeholders_is_returned_unchanged() -> void:
	assert_eq(_table({"k": "Plain."}).format("k", {"a": 1}), "Plain.")


func test_placeholders_are_listed_once_in_order() -> void:
	assert_eq(Translations.placeholders_in("{b} then {a} then {b}"), PackedStringArray(["b", "a"]))


func test_placeholders_in_plain_text_is_empty() -> void:
	assert_true(Translations.placeholders_in("Nothing here.").is_empty())
	assert_true(Translations.placeholders_in("").is_empty())


func test_placeholders_ignore_things_that_are_not_names() -> void:
	assert_true(Translations.placeholders_in("{} {A} {1} {a b} {unclosed").is_empty())


func test_every_placeholder_the_text_table_uses_is_one_the_game_fills() -> void:
	var table: Translations = Translations.load_file("res://data/translations/en.json").table
	var allowed: PackedStringArray = PackedStringArray(
			["instruction", "block", "pass", "total", "suggested", "par", "min", "max", "limit", "used", "a", "b"])
	for key: Variant in table.keys():
		for name: String in Translations.placeholders_in(table.text(key)):
			assert_true(allowed.has(name), "%s uses unknown placeholder {%s}" % [key, name])
