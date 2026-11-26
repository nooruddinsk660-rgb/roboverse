class_name SimOracle
extends RefCounted
## An independent, deliberately naive re-implementation of the DISCRETE game
## rules, used to cross-check SimKernel.
##
## It shares no code with the production classes (no Heading, WorldGrid or
## SimKernel): it parses the layout text itself and tracks only integers. If the
## kernel and the oracle ever disagree, one of them is wrong, and the test
## names the exact program that exposed it.
##
## Rules mirrored here (see docs/SIMULATION_SPEC.md):
##   * Forward into a wall or off the map -> BUMP after 9 ticks, run ends.
##   * Every other command takes 30 ticks.
##   * Bonus bolt is collected when Pip enters its tile, once.
##   * Command number 501 fails the run with CAP_EXCEEDED.
##   * A program that ends without failing is SUCCESS iff Pip stands on 'G'.

const DX: Array[int] = [1, 0, -1, 0]
const DY: Array[int] = [0, 1, 0, -1]

## command codes use SimCommand.Type values: 0 forward, 1 turn left, 2 turn right.


static func run(rows: Array, start_heading: int, program: Array[int]) -> Dictionary:
	var height: int = rows.size()
	var width: int = (rows[0] as String).length()
	var x: int = -1
	var y: int = -1
	for row: int in height:
		for col: int in width:
			if rows[row][col] == "S":
				x = col
				y = row
	var heading: int = start_heading
	var ticks: int = 0
	var started: int = 0
	var bonus: bool = false
	var outcome: String = "none"

	for i: int in program.size():
		if started >= 500:
			outcome = "cap_exceeded"
			break
		started += 1
		var cmd: int = program[i]
		if cmd == 0:
			var nx: int = x + DX[heading]
			var ny: int = y + DY[heading]
			var blocked: bool = nx < 0 or ny < 0 or nx >= width or ny >= height or rows[ny][nx] == "#"
			if blocked:
				ticks += 9
				outcome = "bump"
				break
			x = nx
			y = ny
			ticks += 30
			if rows[y][x] == "*":
				bonus = true
		elif cmd == 1:
			heading = (heading + 3) % 4
			ticks += 30
		else:
			heading = (heading + 1) % 4
			ticks += 30

	if outcome == "none":
		outcome = "success" if rows[y][x] == "G" else "not_at_goal"
	return {
		"x": x,
		"y": y,
		"heading": heading,
		"ticks": ticks,
		"commands": started if outcome != "cap_exceeded" else started,
		"bonus": bonus,
		"outcome": outcome,
	}


## Expands a raw dictionary AST (the JSON program format) into primitive
## command codes, with Repeat unrolled by plain recursion. Written separately
## from ProgramInterpreter on purpose: it reads the dictionaries directly and
## uses its own literals, so the two can disagree and expose a bug.
static func expand(blocks: Array) -> Array[int]:
	var out: Array[int] = []
	for block: Dictionary in blocks:
		match block["t"]:
			"forward":
				out.append(0)
			"turn_left":
				out.append(1)
			"turn_right":
				out.append(2)
			"repeat":
				for _i: int in int(block["n"]):
					out.append_array(expand(block["body"]))
	return out


## Convenience: expand a program dictionary and run it on a map.
static func run_program(rows: Array, start_heading: int, program_dict: Dictionary) -> Dictionary:
	return run(rows, start_heading, expand(program_dict["blocks"]))
