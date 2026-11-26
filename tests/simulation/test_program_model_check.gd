extends GutTest
## Cross-checks the whole program pipeline (parser -> validator -> interpreter
## -> runner -> kernel) against SimOracle, an independent re-implementation
## that expands the raw dictionary AST by plain recursion.
##
## Three layers, all deterministic and bounded:
##   1. exhaustive: every program of up to 3 items drawn from a small block set;
##   2. seeded random valid trees on seeded random maps;
##   3. seeded random MUTATIONS and corruptions: the pipeline must never crash,
##      invalid programs must never reach the kernel, and any mutant that still
##      validates must run to a verdict and still match the oracle.

const H = preload("res://tests/support/sim_test_helpers.gd")
const P = preload("res://tests/support/program_text.gd")
const Oracle = preload("res://tests/support/sim_oracle.gd")

const MAZE: Array[String] = [
	"S..#..",
	".#...#",
	"...*..",
	".##.#.",
	"....G.",
	"#.....",
]


## Runs a program dictionary through the real pipeline. Returns the same summary
## shape as SimOracle.run, or an empty dictionary if the program was refused.
func _pipeline_summary(rows: Array, heading: int, program_dict: Dictionary, rules: ProgramRules) -> Dictionary:
	var parsed: ProgramParser.ParseResult = ProgramParser.parse(program_dict)
	if not parsed.is_ok():
		return {}
	var runner := ProgramRunner.new()
	if not runner.load_run(H.grid_from(rows), heading, parsed.program, rules):
		return {}
	runner.start()
	runner.run_to_end()
	var kernel: SimKernel = runner.get_kernel()
	var pos: Vector2i = kernel.get_grid_position()
	return {
		"x": pos.x, "y": pos.y, "heading": kernel.get_heading(),
		"ticks": kernel.get_tick_count(), "commands": kernel.get_commands_started(),
		"bonus": kernel.is_bonus_collected(), "outcome": SimOutcome.id_of(kernel.get_outcome()),
	}


func _matches_oracle(rows: Array, heading: int, program_dict: Dictionary, rules: ProgramRules, label: String) -> bool:
	var actual: Dictionary = _pipeline_summary(rows, heading, program_dict, rules)
	if actual.is_empty():
		fail_test("%s: a program that should be valid was refused: %s" % [label, str(program_dict)])
		return false
	var expected: Dictionary = Oracle.run_program(rows, heading, program_dict)
	for key: String in ["x", "y", "heading", "ticks", "commands", "bonus", "outcome"]:
		if expected[key] != actual[key]:
			fail_test("pipeline and oracle disagree on '%s' for %s: pipeline=%s oracle=%s" % [key, label, str(actual[key]), str(expected[key])])
			return false
	return true


# ------------------------------------------------------------------ exhaustive --

## Every item a program may be built from: 3 primitives, plus Repeat 2 around 1 or 2 primitives.
func _item_texts() -> Array[String]:
	var prims: Array[String] = ["F", "L", "R"]
	var items: Array[String] = prims.duplicate()
	for a: String in prims:
		items.append("2[%s]" % a)
	for a: String in prims:
		for b: String in prims:
			items.append("2[%s%s]" % [a, b])
	return items


func test_exhaustive_all_programs_of_up_to_three_items() -> void:
	var items: Array[String] = _item_texts()
	assert_eq(items.size(), 15)
	var rules: ProgramRules = P.rules(P.ALL_BLOCKS, 12)
	var checked: int = 0
	var programs: Array[String] = []
	for a: String in items:
		programs.append(a)
		for b: String in items:
			programs.append(a + b)
			for c: String in items:
				programs.append(a + b + c)
	assert_eq(programs.size(), 15 + 225 + 3375)
	for text: String in programs:
		for heading: int in [Heading.EAST, Heading.SOUTH]:
			if not _matches_oracle(MAZE, heading, P.dict(text), rules, "'%s' heading %d" % [text, heading]):
				return
			checked += 1
	assert_eq(checked, programs.size() * 2)


# --------------------------------------------------------------- random valid --

func _random_primitive(rng: RandomNumberGenerator) -> String:
	return ["forward", "turn_left", "turn_right"][rng.randi_range(0, 2)]


## A valid random program using at most `budget` blocks (all_nodes rule).
func _random_valid_program(rng: RandomNumberGenerator, budget: int) -> Dictionary:
	var blocks: Array = []
	var next_id: int = 1
	var remaining: int = budget
	while remaining > 0:
		if remaining >= 3 and rng.randf() < 0.35:
			var children: int = rng.randi_range(1, mini(4, remaining - 1))
			var repeat_id: String = "b%d" % next_id
			next_id += 1
			var body: Array = []
			for _j: int in children:
				body.append({"id": "b%d" % next_id, "t": _random_primitive(rng)})
				next_id += 1
			blocks.append({"id": repeat_id, "t": "repeat", "n": rng.randi_range(2, 9), "body": body})
			remaining -= 1 + children
		else:
			blocks.append({"id": "b%d" % next_id, "t": _random_primitive(rng)})
			next_id += 1
			remaining -= 1
		if rng.randf() < 0.12:
			break
	return {"schema_version": 1, "mission": P.MISSION, "blocks": blocks}


func test_seeded_random_valid_programs_match_the_oracle() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261126
	var rules: ProgramRules = P.rules(P.ALL_BLOCKS, 12)
	var verdicts: Dictionary = {}
	for round_index: int in 200:
		var rows: Array = H.random_rows(rng, rng.randi_range(3, 8))
		var heading: int = rng.randi_range(0, 3)
		var program_dict: Dictionary = _random_valid_program(rng, rng.randi_range(1, 12))
		var label: String = "round %d heading %d program %s on %s" % [round_index, heading, JSON.stringify(program_dict["blocks"]), str(rows)]
		if not _matches_oracle(rows, heading, program_dict, rules, label):
			return
		verdicts[Oracle.run_program(rows, heading, program_dict)["outcome"]] = true
	assert_true(verdicts.has("bump") and verdicts.has("not_at_goal"), "the corpus reaches both common failures: %s" % str(verdicts.keys()))


func test_valid_programs_never_exceed_what_the_counting_rule_predicts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var rules: ProgramRules = P.rules(P.ALL_BLOCKS, 12)
	for round_index: int in 150:
		var program_dict: Dictionary = _random_valid_program(rng, rng.randi_range(1, 12))
		var parsed: ProgramParser.ParseResult = ProgramParser.parse(program_dict)
		assert_true(parsed.is_ok())
		assert_true(ProgramValidator.validate(parsed.program, rules).is_valid(), "round %d" % round_index)
		var expanded: Array[int] = Oracle.expand(program_dict["blocks"])
		assert_eq(ProgramMetrics.count_primitives(parsed.program.blocks), expanded.size(), "round %d" % round_index)
		assert_lte(ProgramMetrics.count_blocks(parsed.program.blocks), 12)
		# And the interpreter alone dispatches exactly that many primitives, in that order.
		var interpreter := ProgramInterpreter.new()
		assert_true(interpreter.load_program(parsed.program, rules))
		interpreter.start()
		var dispatched: Array[int] = []
		while true:
			var request: PrimitiveRequest = interpreter.step()
			if request == null:
				break
			dispatched.append(request.command_type)
			interpreter.notify_command_completed()
		assert_eq(dispatched, expanded, "round %d: same primitives in the same order" % round_index)
		assert_true(interpreter.is_finished())


# ------------------------------------------------------------ mutation / fuzz --

const _JUNK: Array = [null, "x", 5, 2.5, -1, [], {}, true, NAN, INF, "forward", {"a": 1}, "", 1000000]
const _TYPES: Array = ["repeat", "forward", "jump", "", "turn_left", "FORWARD", "turn_right"]


func _all_block_dicts(blocks: Variant, out: Array) -> void:
	if typeof(blocks) != TYPE_ARRAY:
		return
	for block: Variant in blocks as Array:
		if typeof(block) == TYPE_DICTIONARY:
			out.append(block)
			_all_block_dicts((block as Dictionary).get("body"), out)


## Applies one random corruption to a deep copy of a program dictionary. Earlier
## corruptions may already have broken it (missing keys, wrong types), so every
## access here checks what it is touching.
func _mutate(rng: RandomNumberGenerator, source: Dictionary) -> Dictionary:
	var program: Dictionary = source.duplicate(true)
	var all_blocks: Array = []
	_all_block_dicts(program.get("blocks"), all_blocks)
	var target: Dictionary = all_blocks[rng.randi_range(0, all_blocks.size() - 1)] if not all_blocks.is_empty() else {}
	var junk: Variant = _JUNK[rng.randi_range(0, _JUNK.size() - 1)]
	var keys: Array = ["id", "t", "n", "body"]
	var top_keys: Array = ["schema_version", "mission", "blocks"]
	var top_blocks: Variant = program.get("blocks")
	match rng.randi_range(0, 10):
		0:
			target.erase(keys[rng.randi_range(0, 3)])
		1:
			target[keys[rng.randi_range(0, 3)]] = junk
		2:
			target["t"] = _TYPES[rng.randi_range(0, _TYPES.size() - 1)]
		3:
			target["n"] = rng.randi_range(-5, 15)
		4:
			if typeof(top_blocks) == TYPE_ARRAY and not all_blocks.is_empty():
				(top_blocks as Array).append(target.duplicate(true))  # duplicate ids
		5:
			if typeof(top_blocks) == TYPE_ARRAY and not (top_blocks as Array).is_empty():
				var list: Array = top_blocks
				var index: int = rng.randi_range(0, list.size() - 1)
				list[index] = {"id": "wrap", "t": "repeat", "n": 2, "body": [list[index]]}
		6:
			program["blocks"] = []
		7:
			target["unexpected"] = junk
		8:
			program.erase(top_keys[rng.randi_range(0, 2)])
		9:
			program[top_keys[rng.randi_range(0, 2)]] = junk
		10:
			var many: Array = []
			for i: int in 70:
				many.append({"id": "m%d" % i, "t": "forward"})
			program["blocks"] = many
	return program


func test_mutated_and_corrupted_programs_never_crash_and_never_reach_the_kernel_when_invalid() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var rules: ProgramRules = P.rules(P.ALL_BLOCKS, 12)
	var parse_rejected: int = 0
	var validator_rejected: int = 0
	var ran: int = 0
	var codes_seen: Dictionary = {}

	for round_index: int in 500:
		var base: Dictionary = _random_valid_program(rng, rng.randi_range(1, 12))
		var mutant: Dictionary = base
		for _m: int in rng.randi_range(1, 3):
			mutant = _mutate(rng, mutant)
		var label: String = "round %d" % round_index

		var parsed: ProgramParser.ParseResult = ProgramParser.parse(mutant)
		if not parsed.is_ok():
			parse_rejected += 1
			assert_null(parsed.program, label)
			for code: int in parsed.report.codes():
				codes_seen[code] = true
			continue

		var report: ValidationReport = ProgramValidator.validate(parsed.program, rules)
		var rows: Array = H.random_rows(rng, 5)
		var runner := ProgramRunner.new()
		var loaded: bool = runner.load_run(H.grid_from(rows), rng.randi_range(0, 3), parsed.program, rules)
		assert_eq(loaded, report.is_valid(), "%s: the runner agrees with the validator" % label)

		if not report.is_valid():
			validator_rejected += 1
			for code: int in report.codes():
				codes_seen[code] = true
			assert_null(runner.get_kernel().get_grid(), "%s: an invalid program left the kernel untouched" % label)
			assert_eq(runner.get_kernel().get_record_count(), 0, label)
			assert_eq(runner.get_kernel().get_tick_count(), 0, label)
			assert_false(runner.start(), label)
			continue

		# The mutant is still a valid program: it must run to a verdict, within bounds, and match the oracle.
		ran += 1
		runner.start()
		var outcome: int = runner.run_to_end()
		assert_ne(outcome, SimOutcome.Result.NONE, "%s: every valid run ends with a verdict" % label)
		assert_lte(runner.get_kernel().get_record_count(), SimConst.MAX_PRIMITIVE_COMMANDS, label)
		assert_lte(runner.get_kernel().get_tick_count(), SimConst.MAX_PRIMITIVE_COMMANDS * SimConst.ACTION_TICKS, label)
		var expected: Dictionary = Oracle.run_program(rows, runner.get_kernel().get_start_heading(), mutant)
		assert_eq(SimOutcome.id_of(outcome), expected["outcome"], "%s: verdict matches the oracle" % label)
		assert_eq(runner.get_kernel().get_tick_count(), expected["ticks"], label)

	# Guard against a vacuous fuzz run: all three paths were exercised, with variety.
	assert_gt(parse_rejected, 50, "many mutants fail at parsing (%d)" % parse_rejected)
	assert_gt(validator_rejected, 20, "many mutants fail validation (%d)" % validator_rejected)
	assert_gt(ran, 20, "a fair number of mutants remain valid and run (%d)" % ran)
	assert_gte(codes_seen.size(), 8, "a variety of rejection reasons occurred: %d distinct" % codes_seen.size())
