extends GutTest
## Cross-checks run feedback and hints against an independent plain replay
## (tests/support/plain_replay.gd), over seeded random maps and programs, and
## proves that a child who only follows level-2 hints solves the early missions.

const H = preload("res://tests/support/sim_test_helpers.gd")
const MF = preload("res://tests/support/mission_fixtures.gd")
const PR = preload("res://tests/support/plain_replay.gd")

const HEADING_LETTERS: Array[String] = ["E", "S", "W", "N"]

var _text: Translations = null


func before_all() -> void:
	_text = Translations.load_file("res://data/translations/en.json").table


func _mission_for(rows: Array, heading: int) -> MissionDefinition:
	var data: Dictionary = MF.base_dict()
	data["layout"] = rows
	data["start_heading"] = HEADING_LETTERS[heading]
	data["allowed_blocks"] = ["forward", "turn_left", "turn_right", "repeat"]
	data["repeat"] = {"min": 2, "max": 9, "allow_nesting": false}
	data["max_blocks"] = 64
	data["par_blocks"] = 3
	return MF.mission(data)


## A random program as text: single-level loops and primitives.
func _random_text(rng: RandomNumberGenerator, with_loops: bool) -> String:
	var out: String = ""
	var items: int = rng.randi_range(1, 9)
	for _i: int in items:
		if with_loops and rng.randf() < 0.3:
			out += "%d[" % rng.randi_range(2, 9)
			for _j: int in rng.randi_range(1, 4):
				out += "FLR"[rng.randi_range(0, 2)]
			out += "]"
		else:
			out += "FLR"[rng.randi_range(0, 2)]
	return out


func _has_repeat(program: Program) -> bool:
	for block: BlockNode in program.blocks:
		if block.is_repeat():
			return true
	return false


func _expected_kind(oracle: Dictionary) -> int:
	match oracle["outcome"]:
		"success":
			return FeedbackMessage.Kind.SUCCESS
		"cap":
			return FeedbackMessage.Kind.CAP_EXCEEDED
		"bump":
			var after_goal: bool = oracle["safe_x"] == oracle["goal_x"] and oracle["safe_y"] == oracle["goal_y"]
			if after_goal:
				return FeedbackMessage.Kind.BUMP_AFTER_GOAL
			return FeedbackMessage.Kind.BUMP_EDGE if oracle["reason"] == "edge" else FeedbackMessage.Kind.BUMP_WALL
		"not_at_goal":
			if oracle["passed_goal"] and oracle["left_number"] > 0:
				return FeedbackMessage.Kind.PASSED_GOAL
			return FeedbackMessage.Kind.STOPPED_SHORT
	return FeedbackMessage.Kind.UNKNOWN


func _goal_of(rows: Array) -> Vector2i:
	for row: int in rows.size():
		var col: int = (rows[row] as String).find("G")
		if col >= 0:
			return Vector2i(col, row)
	return Vector2i(-1, -1)


func test_run_feedback_matches_the_plain_replay_on_random_runs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260216
	var kinds_seen: Dictionary = {}
	var checked: int = 0
	for _round: int in 900:
		if checked >= 500:
			break
		var rows: Array = H.random_rows(rng, rng.randi_range(3, 7))
		var heading: int = rng.randi_range(0, 3)
		var mission: MissionDefinition = _mission_for(rows, heading)
		if mission == null:
			continue
		var program: Program = MF.program_for(mission, _random_text(rng, true))
		var score: MissionScore = MissionPlay.evaluate(mission, program)
		if score.rejected:
			continue
		checked += 1
		var message: FeedbackMessage = RunFeedback.describe(mission, program, score)
		var oracle: Dictionary = PR.run(rows, heading, program)
		var goal: Vector2i = _goal_of(rows)
		oracle["goal_x"] = goal.x
		oracle["goal_y"] = goal.y
		var label: String = "%s %s heading %d" % [str(rows), program.blocks.size(), heading]
		var expected: int = _expected_kind(oracle)
		assert_eq(message.kind, expected, label)
		kinds_seen[message.kind] = true
		match message.kind:
			FeedbackMessage.Kind.BUMP_WALL, FeedbackMessage.Kind.BUMP_EDGE, FeedbackMessage.Kind.BUMP_AFTER_GOAL:
				assert_eq(message.instruction, oracle["fail_number"], label + " instruction")
				assert_eq(message.highlight_block_id, oracle["fail_block"], label + " highlight")
				assert_eq(message.repeat_pass, oracle["pass_no"], label + " pass")
				assert_eq(message.repeat_total, oracle["pass_total"], label + " total")
			FeedbackMessage.Kind.PASSED_GOAL:
				assert_eq(message.instruction, oracle["left_number"], label + " instruction")
				assert_eq(message.highlight_block_id, oracle["left_block"], label + " highlight")
			FeedbackMessage.Kind.CAP_EXCEEDED:
				assert_eq(message.instruction, oracle["fail_number"], label + " instruction")
		# The score facts agree with the replay as well.
		assert_eq(score.passed_goal, oracle["passed_goal"], label + " passed goal")
		assert_eq(score.final_position, Vector2i(oracle["final_x"], oracle["final_y"]), label + " final position")
		assert_eq(score.bonus_collected, oracle["bolt"], label + " bolt")
	assert_eq(checked, 500)
	for kind: int in [FeedbackMessage.Kind.SUCCESS, FeedbackMessage.Kind.BUMP_WALL, FeedbackMessage.Kind.BUMP_EDGE,
			FeedbackMessage.Kind.BUMP_AFTER_GOAL, FeedbackMessage.Kind.STOPPED_SHORT, FeedbackMessage.Kind.PASSED_GOAL]:
		assert_true(kinds_seen.has(kind), "the random runs reached %s" % FeedbackMessage.kind_id(kind))


func test_suggested_blocks_really_move_pip_closer_to_the_flag() -> void:
	# Whenever feedback or a hint names a block to try, applying that one block at the
	# right moment must bring Pip exactly one step closer to the flag.
	var rng := RandomNumberGenerator.new()
	rng.seed = 777001
	var suggestions: int = 0
	for _round: int in 1200:
		if suggestions >= 150:
			break
		var rows: Array = H.random_rows(rng, rng.randi_range(3, 7))
		var heading: int = rng.randi_range(0, 3)
		var mission: MissionDefinition = _mission_for(rows, heading)
		if mission == null:
			continue
		var program: Program = MF.program_for(mission, _random_text(rng, true))
		var score: MissionScore = MissionPlay.evaluate(mission, program)
		if score.rejected:
			continue
		var message: FeedbackMessage = RunFeedback.describe(mission, program, score)
		if message.suggested_block_type.is_empty():
			continue
		var state: Array
		if message.kind == FeedbackMessage.Kind.STOPPED_SHORT:
			state = [score.final_position.x, score.final_position.y, score.final_heading]
		else:
			state = [score.last_safe_position.x, score.last_safe_position.y, score.last_safe_heading]
		var before: int = PR.distance_to_goal(rows, state[0], state[1], state[2])
		var after_state: Array = PR.apply_command(rows, state[0], state[1], state[2], message.suggested_block_type)
		assert_false(after_state.is_empty(), "the suggested block can be done: %s" % str(rows))
		if after_state.is_empty():
			continue
		var after: int = PR.distance_to_goal(rows, after_state[0], after_state[1], after_state[2])
		assert_gt(before, 0)
		assert_eq(after, before - 1, "the suggestion is a shortest-route step: %s" % str(rows))
		suggestions += 1
	assert_eq(suggestions, 150, "enough suggestions were checked")


func test_hints_are_consistent_and_safe_on_random_runs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var checked: int = 0
	var names: PackedStringArray = PackedStringArray(["Move Forward", "Turn Left", "Turn Right", "Repeat"])
	for _round: int in 900:
		if checked >= 400:
			break
		var rows: Array = H.random_rows(rng, rng.randi_range(3, 7))
		var heading: int = rng.randi_range(0, 3)
		var mission: MissionDefinition = _mission_for(rows, heading)
		if mission == null:
			continue
		var program: Program = MF.program_for(mission, _random_text(rng, true))
		var score: MissionScore = MissionPlay.evaluate(mission, program)
		if score.rejected:
			continue
		checked += 1
		var label: String = str(rows) + " " + str(heading)
		var level_one: Hint = HintAdvisor.advise(mission, program, score, program, 1)
		var hint: Hint = HintAdvisor.advise(mission, program, score, program, 2)
		assert_true(level_one.action.is_none(), label + " level 1 carries no action")
		assert_eq(level_one.situation, hint.situation, label + " the situation does not depend on the level")

		var oracle: Dictionary = PR.run(rows, heading, program)
		var expected: int
		if oracle["outcome"] == "success":
			expected = Hint.Situation.SOLVED
		elif not _has_repeat(program):
			expected = Hint.Situation.TRY_REPEAT  # Repeat is available and unused
		else:
			match oracle["outcome"]:
				"cap":
					expected = Hint.Situation.TOO_MANY_MOVES
				"bump":
					var goal: Vector2i = _goal_of(rows)
					expected = Hint.Situation.BUMPED_AFTER_GOAL if (oracle["safe_x"] == goal.x and oracle["safe_y"] == goal.y) else Hint.Situation.BUMPED
				_:
					expected = Hint.Situation.PASSED_GOAL if (oracle["passed_goal"] and oracle["left_number"] > 0) else Hint.Situation.STOPPED_SHORT
		assert_eq(hint.situation, expected, label + " situation")

		match hint.action.type:
			HintAction.Type.PROGRAM_BLOCK:
				assert_not_null(program.find_block(hint.action.block_id), label + " glows a block that exists")
			HintAction.Type.PALETTE_BLOCK:
				assert_true(mission.rules.allows(hint.action.block_type), label + " glows an allowed block")
		if not hint.suggested_block_type.is_empty():
			assert_true(mission.rules.allows(hint.suggested_block_type), label + " suggests an allowed block")
		var sentence: String = hint.render(_text)
		assert_ne(sentence, "", label + " has words")
		var mentioned: int = 0
		for block_name: String in names:
			mentioned += sentence.count(block_name)
		assert_lte(mentioned, 1, label + " names at most one block: " + sentence)
	assert_eq(checked, 400)


# ----------------------------------------------------- following the hints solves it --

func _lifted(mission_id: String) -> MissionDefinition:
	var data: Dictionary = MF.real_mission_dict(mission_id)
	data["max_blocks"] = 64
	return MF.mission(data)


## A child who only does what the level-2 hint highlights: add the glowing palette
## block at the end, or take away the glowing program block. Returns the steps
## used, or -1 when the mission was not solved in time.
func _follow_hints(mission: MissionDefinition, program: Program) -> int:
	var next_id: int = 1000
	for step: int in 40:
		var attempt: MissionScore = null
		if not program.blocks.is_empty():
			attempt = MissionPlay.evaluate(mission, program)
		var hint: Hint = HintAdvisor.advise(mission, program, attempt, program, 2)
		match hint.action.type:
			HintAction.Type.NONE:
				return step if hint.situation == Hint.Situation.SOLVED else -1
			HintAction.Type.PALETTE_BLOCK:
				next_id += 1
				program.blocks.append(BlockNode.primitive("n%d" % next_id, hint.action.block_type))
			HintAction.Type.PROGRAM_BLOCK:
				var target: BlockNode = program.find_block(hint.action.block_id)
				if target == null:
					return -1
				program.blocks.erase(target)
			_:
				return -1
	return -1


func _programs_up_to(length: int, letters: Array) -> Array[String]:
	var all: Array[String] = []
	var layer: Array[String] = [""]
	for _n: int in length:
		var next_layer: Array[String] = []
		for prefix: String in layer:
			for letter: String in letters:
				next_layer.append(prefix + letter)
		all.append_array(next_layer)
		layer = next_layer
	return all


func test_following_level_two_hints_solves_the_first_three_missions() -> void:
	var cases: Array = [
		["w1_m1_wake_up_pip", ["F"]],
		["w1_m2_turn_at_the_sign", ["F", "L", "R"]],
		["w1_m3_follow_the_route", ["F", "L", "R"]],
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var solved: int = 0
	for entry: Array in cases:
		var mission: MissionDefinition = _lifted(entry[0])
		assert_not_null(mission)
		var starts: Array[String] = _programs_up_to(4, entry[1])
		for _i: int in 60:
			var text: String = ""
			for _j: int in rng.randi_range(5, 12):
				text += (entry[1] as Array)[rng.randi_range(0, (entry[1] as Array).size() - 1)]
			starts.append(text)
		for start: String in starts:
			var program: Program = Program.new()
			program.mission_id = mission.id
			if not start.is_empty():
				program = MF.program_for(mission, start)
			var steps: int = _follow_hints(mission, program)
			assert_gt(steps, -1, "%s from '%s' is solved by following the hints" % [mission.id, start])
			if steps > -1:
				solved += 1
				assert_true(MissionPlay.evaluate(mission, program).is_complete(), "%s '%s' really succeeds" % [mission.id, start])
	assert_gt(solved, 300, "many starting programs were tried")


func test_following_hints_from_an_empty_program_builds_the_shortest_route() -> void:
	for mission_id: String in ["w1_m1_wake_up_pip", "w1_m2_turn_at_the_sign", "w1_m3_follow_the_route"]:
		var mission: MissionDefinition = _lifted(mission_id)
		var program := Program.new()
		program.mission_id = mission.id
		assert_gt(_follow_hints(mission, program), -1, mission_id)
		var rows: Array = MF.real_mission_dict(mission_id)["layout"]
		var start: Vector2i = mission.grid.get_start()
		var shortest: int = PR.distance_to_goal(rows, start.x, start.y, mission.start_heading)
		assert_eq(ProgramMetrics.count_blocks(program.blocks), shortest, mission_id + " uses exactly the shortest route")
