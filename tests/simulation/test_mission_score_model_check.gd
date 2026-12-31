extends GutTest
## Cross-checks MissionPlay / MissionScore against an independent calculation:
## SimOracle runs the program's raw dictionary (plain recursion), a plain
## recursive count gives the block total, and the star rules are applied by hand.
##
## Corpus: random valid programs and mutated reference solutions for every real
## mission, plus a crafted mission whose bolt is OFF the route (so the goal-only
## and goal-plus-par outcomes occur too).

const MF = preload("res://tests/support/mission_fixtures.gd")
const Oracle = preload("res://tests/support/sim_oracle.gd")

const _PRIMITIVES: Array[String] = ["forward", "turn_left", "turn_right"]


func _side_bolt_mission() -> MissionDefinition:
	var data: Dictionary = MF.base_dict()
	data["layout"] = ["#####", "#S.G#", "#.*.#", "#####"]
	data["allowed_blocks"] = ["forward", "turn_left", "turn_right", "repeat"]
	data["max_blocks"] = 8
	data["par_blocks"] = 4
	data["reference"] = [{"id": "a", "t": "forward"}, {"id": "b", "t": "forward"}]
	return MF.mission(data)


func _missions() -> Array[MissionDefinition]:
	var out: Array[MissionDefinition] = []
	var campaign: Campaign = MF.real_campaign()
	for id: String in campaign.all_mission_ids():
		out.append(campaign.get_mission(id))
	out.append(_side_bolt_mission())
	return out


func _count_blocks(blocks: Array) -> int:
	var total: int = 0
	for block: Dictionary in blocks:
		total += 1
		if block.has("body"):
			total += _count_blocks(block["body"])
	return total


func _random_blocks(rng: RandomNumberGenerator, rules: ProgramRules, budget: int, prefix: String) -> Array:
	var blocks: Array = []
	var next_id: int = 1
	var remaining: int = budget
	var primitives: Array[String] = []
	for type_id: String in _PRIMITIVES:
		if rules.allows(type_id):
			primitives.append(type_id)
	while remaining > 0:
		if rules.allows("repeat") and remaining >= 3 and rng.randf() < 0.3:
			var children: int = rng.randi_range(1, mini(4, remaining - 1))
			var repeat_id: String = "%s%d" % [prefix, next_id]
			next_id += 1
			var body: Array = []
			for _j: int in children:
				body.append({"id": "%s%d" % [prefix, next_id], "t": primitives[rng.randi_range(0, primitives.size() - 1)]})
				next_id += 1
			blocks.append({"id": repeat_id, "t": "repeat", "n": rng.randi_range(rules.repeat_min, rules.repeat_max), "body": body})
			remaining -= 1 + children
		else:
			blocks.append({"id": "%s%d" % [prefix, next_id], "t": primitives[rng.randi_range(0, primitives.size() - 1)]})
			next_id += 1
			remaining -= 1
		if rng.randf() < 0.1:
			break
	return blocks


## A near-solution: the reference with a few random blocks added, one removed, or a loop count changed.
func _mutated_reference(rng: RandomNumberGenerator, mission: MissionDefinition) -> Array:
	var blocks: Array = (mission.reference.to_dict()["blocks"] as Array).duplicate(true)
	var primitives: Array[String] = []
	for type_id: String in _PRIMITIVES:
		if mission.rules.allows(type_id):
			primitives.append(type_id)
	match rng.randi_range(0, 3):
		0:  # add up to a few primitives at random top-level positions
			for i: int in rng.randi_range(1, 3):
				blocks.insert(rng.randi_range(0, blocks.size()), {"id": "x%d" % i, "t": primitives[rng.randi_range(0, primitives.size() - 1)]})
		1:  # remove one top-level block
			if blocks.size() > 1:
				blocks.remove_at(rng.randi_range(0, blocks.size() - 1))
		2:  # change a repeat count by one, if there is a repeat
			for block: Dictionary in blocks:
				if block["t"] == "repeat":
					block["n"] = clampi(int(block["n"]) + [-1, 1][rng.randi_range(0, 1)], mission.rules.repeat_min, mission.rules.repeat_max)
					break
		3:  # swap the first two top-level blocks
			if blocks.size() >= 2:
				var tmp: Variant = blocks[0]
				blocks[0] = blocks[1]
				blocks[1] = tmp
	return blocks


## Runs one program on one mission both ways and compares. Returns the star mask, or -1 after reporting a failure.
func _check(mission: MissionDefinition, blocks: Array, label: String) -> int:
	var program_dict: Dictionary = {"schema_version": 1, "mission": mission.id, "blocks": blocks}
	var parsed: ProgramParser.ParseResult = ProgramParser.parse(program_dict)
	if not parsed.is_ok():
		fail_test("%s: the generator made unparseable data: %s" % [label, ", ".join(parsed.report.describe_all())])
		return -1
	var program: Program = parsed.program
	var score: MissionScore = MissionPlay.evaluate(mission, program)

	if not ProgramValidator.validate(program, mission.rules).is_valid():
		if not score.rejected or score.stars() != 0:
			fail_test("%s: an invalid program must be rejected and earn nothing" % label)
			return -1
		return 0

	var expected: Dictionary = Oracle.run_program(Array(mission.layout_rows()), mission.start_heading, program_dict)
	var count: int = _count_blocks(blocks)
	var expected_mask: int = 0
	if expected["outcome"] == "success":
		expected_mask = 1
		if count <= mission.par_blocks:
			expected_mask |= 2
		if expected["bonus"]:
			expected_mask |= 4
	var problems: Array[String] = []
	if score.rejected:
		problems.append("rejected although valid")
	if SimOutcome.id_of(score.outcome) != expected["outcome"]:
		problems.append("outcome %s vs %s" % [SimOutcome.id_of(score.outcome), expected["outcome"]])
	if score.earned_mask() != expected_mask:
		problems.append("stars %d vs %d" % [score.earned_mask(), expected_mask])
	if score.block_count != count:
		problems.append("block count %d vs %d" % [score.block_count, count])
	if score.bonus_collected != expected["bonus"]:
		problems.append("bonus %s vs %s" % [str(score.bonus_collected), str(expected["bonus"])])
	if score.primitive_count != expected["commands"] or score.ticks != expected["ticks"]:
		problems.append("commands/ticks %d/%d vs %d/%d" % [score.primitive_count, score.ticks, expected["commands"], expected["ticks"]])
	if score.final_position != Vector2i(expected["x"], expected["y"]) or score.final_heading != expected["heading"]:
		problems.append("final pose differs")
	if not problems.is_empty():
		fail_test("%s: %s. Program: %s" % [label, "; ".join(problems), JSON.stringify(blocks)])
		return -1
	return expected_mask


func test_random_and_near_solution_programs_score_exactly_as_the_independent_calculation() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261127
	var seen_masks: Dictionary = {}
	var checked: int = 0
	for mission: MissionDefinition in _missions():
		for round_index: int in 120:
			var budget: int = rng.randi_range(1, mission.max_blocks())
			var label: String = "[%s random %d]" % [mission.id, round_index]
			var mask: int = _check(mission, _random_blocks(rng, mission.rules, budget, "g"), label)
			if mask < 0:
				return
			seen_masks[mask] = true
			checked += 1
		for round_index: int in 120:
			var label: String = "[%s near-solution %d]" % [mission.id, round_index]
			var mask: int = _check(mission, _mutated_reference(rng, mission), label)
			if mask < 0:
				return
			seen_masks[mask] = true
			checked += 1
	assert_eq(checked, 16 * 240)
	# Guard against a vacuous check: failures, full marks, and every partial combination must all occur.
	for expected_mask: int in [0, 1, 3, 5, 7]:
		assert_true(seen_masks.has(expected_mask), "star mask %d occurred (saw %s)" % [expected_mask, str(seen_masks.keys())])


func test_the_references_themselves_score_exactly_what_the_independent_calculation_says() -> void:
	for mission: MissionDefinition in _missions():
		var blocks: Array = mission.reference.to_dict()["blocks"]
		var mask: int = _check(mission, blocks, "[%s reference]" % mission.id)
		if mask < 0:
			return
		if mission.id != "test_mission":
			assert_eq(mask, 7, mission.id)
