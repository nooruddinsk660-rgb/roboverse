extends GutTest
## The child-facing text of Component 5 (hints, run feedback, edit feedback, star
## goals): every case has words, and the words follow the PRD language rules.

const MAX_SENTENCE_CHARS: int = 80
const MAX_SENTENCE_WORDS: int = 14
const MAX_WORD_LETTERS: int = 12
const MAX_SENTENCES: int = 2
const FORBIDDEN: Array[String] = [
	"wrong", "fail", "failed", "failure", "error", "bad", "stupid", "dumb", "incorrect",
	"invalid", "illegal", "mistake", "fault", "silly", "obviously", "null", "none", "undefined",
	"exception", "bug", "crash",
]
const SAMPLE: Dictionary = {
	"instruction": 12, "block": "Move Forward", "pass": 5, "total": 9,
	"suggested": "Turn Right", "par": 10, "min": 2, "max": 9, "limit": 64,
}

var _text: Translations = null


func before_all() -> void:
	_text = Translations.load_file("res://data/translations/en.json").table


func _child_keys() -> Array[String]:
	var keys: Array[String] = []
	for key: Variant in _text.keys():
		var name: String = String(key)
		if name.begins_with("hint.") or name.begins_with("feedback.") or name.begins_with("edit.") or name.begins_with("star."):
			keys.append(name)
	return keys


func _filled(key: String) -> String:
	return _text.format(key, SAMPLE)


func _sentences(text: String) -> Array[String]:
	var out: Array[String] = []
	var current: String = ""
	for i: int in text.length():
		var c: String = text[i]
		current += c
		if (c == "." or c == "!" or c == "?") and (i == text.length() - 1 or text[i + 1] == " "):
			out.append(current.strip_edges())
			current = ""
	if not current.strip_edges().is_empty():
		out.append(current.strip_edges())
	return out


func _words(sentence: String) -> Array[String]:
	var out: Array[String] = []
	var word: String = ""
	for i: int in sentence.length():
		var c: String = sentence[i]
		if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or c == "'" or (c >= "0" and c <= "9"):
			word += c
		elif not word.is_empty():
			out.append(word)
			word = ""
	if not word.is_empty():
		out.append(word)
	return out


# ------------------------------------------------------------------ completeness --

func test_every_hint_situation_has_level_one_and_level_two_text() -> void:
	for situation: int in Hint.situation_count():
		var id: String = Hint.situation_id(situation)
		assert_true(_text.has("hint.%s.1" % id), "hint.%s.1" % id)
		assert_true(_text.has("hint.%s.2" % id), "hint.%s.2" % id)


func test_situations_that_name_a_block_have_a_suggestion_sentence() -> void:
	for id: String in ["empty", "bumped", "stopped_short", "try_repeat"]:
		assert_true(_text.has("hint.%s.2s" % id), "hint.%s.2s" % id)


func test_suggestion_sentences_use_the_suggested_block_name() -> void:
	for key: String in _child_keys():
		if key.ends_with(".2s"):
			assert_true(Translations.placeholders_in(_text.text(key)).has("suggested"), key)


func test_only_suggestion_sentences_use_the_suggested_placeholder() -> void:
	# The plain texts are shown when no block can be named, so they must not need one.
	for key: String in _child_keys():
		if key.begins_with("hint.") and not key.ends_with(".2s"):
			assert_false(Translations.placeholders_in(_text.text(key)).has("suggested"), key)


func test_every_feedback_kind_has_its_sentences() -> void:
	for kind: int in FeedbackMessage.kind_count():
		var base: String = "feedback.%s" % FeedbackMessage.kind_id(kind)
		assert_true(_text.has(base + ".what"), base + ".what")
		if kind == FeedbackMessage.Kind.SUCCESS:
			assert_true(_text.has(base + ".try_par"), base + ".try_par")
			assert_true(_text.has(base + ".try_bonus"), base + ".try_bonus")
		else:
			assert_true(_text.has(base + ".try"), base + ".try")


func test_kinds_about_an_instruction_have_a_which_sentence() -> void:
	for id: String in ["bump_wall", "bump_edge", "bump_after_goal", "passed_goal"]:
		assert_true(_text.has("feedback.%s.which" % id), id)
	for id: String in ["bump_wall", "bump_edge", "bump_after_goal"]:
		assert_true(_text.has("feedback.%s.which_loop" % id), id)


func test_route_kinds_have_a_suggestion_sentence() -> void:
	for id: String in ["bump_wall", "bump_edge", "stopped_short"]:
		assert_true(_text.has("feedback.%s.try_suggest" % id), id)


func test_every_editor_refusal_has_a_sentence() -> void:
	for reason: int in range(1, 12):
		var id: String = EditResult.reason_id(reason)
		assert_ne(id, "", "reason %d has an id" % reason)
		assert_true(_text.has("edit.%s" % id), "edit.%s" % id)


func test_every_block_type_has_a_display_name() -> void:
	for type: String in ProgramSchema.ALL_TYPES:
		assert_true(_text.has("block.%s" % type), "block.%s" % type)


func test_every_star_goal_has_a_sentence() -> void:
	for key: String in ["star.goal", "star.par", "star.bonus"]:
		assert_true(_text.has(key), key)


# ---------------------------------------------------------------- language rules --

func test_the_text_table_has_child_facing_text_to_check() -> void:
	assert_gt(_child_keys().size(), 80, "the checks below must not pass on an empty set")


func test_no_text_leaves_a_placeholder_unfilled() -> void:
	for key: String in _child_keys():
		var filled: String = _filled(key)
		assert_false(filled.contains("{") or filled.contains("}"), "%s: %s" % [key, filled])


func test_sentences_are_short() -> void:
	for key: String in _child_keys():
		for sentence: String in _sentences(_filled(key)):
			assert_lte(sentence.length(), MAX_SENTENCE_CHARS, "%s: %s" % [key, sentence])
			assert_lte(_words(sentence).size(), MAX_SENTENCE_WORDS, "%s: %s" % [key, sentence])


func test_words_are_short() -> void:
	for key: String in _child_keys():
		for word: String in _words(_filled(key)):
			assert_lte(word.length(), MAX_WORD_LETTERS, "%s: %s" % [key, word])


func test_texts_are_at_most_two_sentences() -> void:
	for key: String in _child_keys():
		assert_lte(_sentences(_filled(key)).size(), MAX_SENTENCES, key)


func test_every_sentence_ends_properly_and_starts_with_a_capital() -> void:
	for key: String in _child_keys():
		for sentence: String in _sentences(_filled(key)):
			assert_true(sentence.ends_with(".") or sentence.ends_with("!") or sentence.ends_with("?"), "%s: %s" % [key, sentence])
			var first: String = sentence.substr(0, 1)
			assert_true(first == first.to_upper() and first != first.to_lower() or (first >= "0" and first <= "9"),
					"%s starts with a capital: %s" % [key, sentence])


func test_no_text_shames_or_scolds() -> void:
	for key: String in _child_keys():
		for word: String in _words(_filled(key).to_lower()):
			assert_false(FORBIDDEN.has(word), "%s uses a discouraging word '%s'" % [key, word])


func test_no_text_leaks_a_technical_token() -> void:
	for key: String in _child_keys():
		var filled: String = _filled(key)
		assert_false(filled.contains("_"), "%s has an underscore: %s" % [key, filled])
		assert_false(filled.contains("::"), key)
		assert_false(filled.contains("  "), "%s has a double space" % key)
		assert_eq(filled, filled.strip_edges(), "%s has stray whitespace" % key)


func test_no_text_shouts() -> void:
	for key: String in _child_keys():
		for word: String in _words(_filled(key)):
			if word.length() > 1 and not (word[0] >= "0" and word[0] <= "9"):
				assert_ne(word, word.to_upper(), "%s shouts: %s" % [key, word])


func test_error_exclamation_marks_are_not_stacked() -> void:
	for key: String in _child_keys():
		assert_false(_filled(key).contains("!!"), key)
		assert_false(_filled(key).contains("?!"), key)


func test_every_rendered_message_for_every_situation_is_clean() -> void:
	# Render each hint situation at both levels through the real path, with and without a suggestion.
	for mission_id: String in ["", "w1_m1_wake_up_pip", "w1_m2_turn_at_the_sign", "w1_m3_follow_the_route"]:
		for situation: int in Hint.situation_count():
			for level: int in [1, 2]:
				for suggested: String in ["", "forward", "turn_left", "turn_right", "repeat"]:
					var hint := Hint.new()
					hint.level = level
					hint.situation = situation
					hint.mission_id = mission_id
					hint.suggested_block_type = suggested
					var sentence: String = hint.render(_text)
					assert_ne(sentence, "", "%s/%d/%d/%s" % [mission_id, situation, level, suggested])
					assert_false(sentence.contains("{"), sentence)


# ------------------------------------------------------------- interface labels --

func _ui_keys() -> Array[String]:
	var keys: Array[String] = []
	for key: Variant in _text.keys():
		if String(key).begins_with("ui."):
			keys.append(String(key))
	return keys


func test_the_interface_has_labels_to_check() -> void:
	assert_gte(_ui_keys().size(), 18)


func test_interface_labels_are_short_and_plain() -> void:
	for key: String in _ui_keys():
		var filled: String = _text.format(key, {"used": 12, "limit": 64, "pass": 5, "total": 9, "a": 12, "b": 8, "min": 9})
		assert_lte(filled.length(), 40, "%s is short enough for a button: %s" % [key, filled])
		assert_false(filled.contains("{"), key)
		assert_false(filled.contains("_"), key)
		assert_eq(filled, filled.strip_edges(), key)
		for word: String in _words(filled):
			assert_lte(word.length(), MAX_WORD_LETTERS, "%s: %s" % [key, word])
			assert_false(FORBIDDEN.has(word.to_lower()), "%s uses a discouraging word: %s" % [key, word])


func test_every_interface_label_the_screen_needs_exists() -> void:
	for key: String in ["ui.blocks", "ui.program", "ui.blocks_used", "ui.empty_program", "ui.run", "ui.running",
			"ui.reset", "ui.hint", "ui.undo", "ui.delete", "ui.clear", "ui.speed_1", "ui.speed_2", "ui.sound_on",
			"ui.sound_off", "ui.next", "ui.again", "ui.complete", "ui.add_inside", "ui.times",
			"ui.drop_remove", "ui.pass_of",
			"ui.redo", "ui.settings", "ui.motion_full", "ui.motion_less", "ui.text_normal", "ui.text_large",
			"ui.start_over", "ui.close", "ui.grownups", "ui.gate_question", "ui.erase_question", "ui.keep", "ui.erase"]:
		assert_true(_text.has(key), key)
