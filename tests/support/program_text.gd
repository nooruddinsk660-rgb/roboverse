class_name ProgramText
extends RefCounted
## Test fixture: builds programs from a compact notation.
##
##   F = forward, L = turn_left, R = turn_right
##   <n>[ ... ] = Repeat n times around the blocks inside the brackets
##   spaces are ignored
##
## "FF4[FRFL]" is forward, forward, then Repeat 4 of (forward, right, forward, left).
## Blocks get ids b1, b2, ... in document order (a Repeat takes its number before its children).

const MISSION: String = "test_mission"
const ALL_BLOCKS: Array[String] = ["forward", "turn_left", "turn_right", "repeat"]


static func rules(allowed: Array[String] = ALL_BLOCKS, max_blocks: int = 12) -> ProgramRules:
	return ProgramRules.create(MISSION, allowed, max_blocks)


## Raw JSON-style dictionary (what a save file or mission file would hold).
static func dict(text: String, mission: String = MISSION) -> Dictionary:
	var state: Dictionary = {"pos": 0, "next_id": 1, "text": text.replace(" ", "")}
	var blocks: Array = _parse_sequence(state, false)
	return {
		"schema_version": 1,
		"mission": mission,
		"blocks": blocks,
	}


## Typed Program. Fails the test run loudly if the notation or the data is bad.
static func program(text: String, mission: String = MISSION) -> Program:
	var result: ProgramParser.ParseResult = ProgramParser.parse(dict(text, mission))
	if not result.is_ok():
		push_error("ProgramText: '%s' did not parse: %s" % [text, ", ".join(result.report.describe_all())])
		return null
	return result.program


static func _parse_sequence(state: Dictionary, inside_brackets: bool) -> Array:
	var out: Array = []
	var text: String = state["text"]
	while state["pos"] < text.length():
		var c: String = text[state["pos"]]
		if c == "]":
			if inside_brackets:
				return out
			push_error("ProgramText: unexpected ']' in '%s'" % text)
			return out
		if c >= "0" and c <= "9":
			var digits: String = ""
			while state["pos"] < text.length() and text[state["pos"]] >= "0" and text[state["pos"]] <= "9":
				digits += text[state["pos"]]
				state["pos"] += 1
			if state["pos"] >= text.length() or text[state["pos"]] != "[":
				push_error("ProgramText: a count must be followed by '[' in '%s'" % text)
				return out
			state["pos"] += 1
			var repeat_id: String = "b%d" % state["next_id"]
			state["next_id"] += 1
			var body: Array = _parse_sequence(state, true)
			state["pos"] += 1  # the closing ]
			out.append({"id": repeat_id, "t": "repeat", "n": int(digits), "body": body})
			continue
		var block_type: String = ""
		match c:
			"F":
				block_type = "forward"
			"L":
				block_type = "turn_left"
			"R":
				block_type = "turn_right"
			_:
				push_error("ProgramText: unknown letter '%s' in '%s'" % [c, text])
				return out
		out.append({"id": "b%d" % state["next_id"], "t": block_type})
		state["next_id"] += 1
		state["pos"] += 1
	return out
