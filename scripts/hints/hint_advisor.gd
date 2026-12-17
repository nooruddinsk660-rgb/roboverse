class_name HintAdvisor
extends RefCounted
## Chooses the right hint for the child's current program and last run. Pure:
## it reads its arguments and the map, and returns a Hint. It never touches a
## live run and never changes anything.
##
## DECISION ORDER (the first rule that applies wins):
##   1. empty program                       -> EMPTY_PROGRAM
##   2. the program was not run as it is now (stale or never run)
##        Repeat is taught here, unused and the program nearly full -> TRY_REPEAT
##        otherwise                         -> NOT_RUN_YET
##   3. the last run solved it              -> SOLVED
##   4. it failed, Repeat is available but unused -> TRY_REPEAT
##   5. BUMP: after reaching the goal       -> BUMPED_AFTER_GOAL, else BUMPED
##   6. NOT_AT_GOAL: left the goal again    -> PASSED_GOAL, else STOPPED_SHORT
##   7. CAP_EXCEEDED                        -> TOO_MANY_MOVES
##   8. anything else                       -> NOT_RUN_YET
## Level 1 is a nudge and NEVER carries an action. A hint highlights at most one
## program block and one palette block, and its sentence names at most one block,
## so it can never hand over a whole solution.

const MAX_LEVEL: int = 2


static func advise(mission: MissionDefinition, program: Program, attempt: MissionScore,
		attempted_program: Program, level: int) -> Hint:
	var hint: Hint = _choose(mission, program, attempt, attempted_program)
	hint.level = clampi(level, 1, MAX_LEVEL)
	hint.mission_id = mission.id
	if hint.level < 2:
		hint.action = HintAction.none()
	return hint


# ----------------------------------------------------------------- internals --

static func _choose(mission: MissionDefinition, program: Program, attempt: MissionScore,
		attempted_program: Program) -> Hint:
	var grid: WorldGrid = mission.grid

	# 1. Nothing built yet: suggest where a route starts.
	if program == null or program.blocks.is_empty():
		var first: String = _first_block_type(mission)
		return _make(Hint.Situation.EMPTY_PROGRAM, first, HintAction.palette(first))

	# 2. The last run is about some other program (or there was no run).
	var fresh: bool = attempt != null and not attempt.rejected \
			and attempt.outcome != SimOutcome.Result.NONE \
			and attempted_program != null and program.equals(attempted_program)
	if not fresh:
		if mission.allows_repeat() and not _has_repeat(program) \
				and ProgramMetrics.count_blocks(program.blocks) >= mission.max_blocks() - 1:
			return _make(Hint.Situation.TRY_REPEAT, ProgramSchema.TYPE_REPEAT,
					HintAction.palette(ProgramSchema.TYPE_REPEAT))
		return _make(Hint.Situation.NOT_RUN_YET, "", HintAction.run_button())

	# 3. Solved.
	if attempt.is_complete():
		return _make(Hint.Situation.SOLVED, "", HintAction.none())

	# 4. Failed, and the child has not tried the loop the mission teaches.
	if mission.allows_repeat() and not _has_repeat(program):
		return _make(Hint.Situation.TRY_REPEAT, ProgramSchema.TYPE_REPEAT,
				HintAction.palette(ProgramSchema.TYPE_REPEAT))

	match attempt.outcome:
		SimOutcome.Result.BUMP:
			# 5. Bumped. If Pip was already standing on the flag, the extra block is the problem.
			if attempt.last_safe_position == grid.get_goal():
				return _make(Hint.Situation.BUMPED_AFTER_GOAL, "",
						HintAction.program_block(attempt.failing_block_id))
			var turn: String = allowed_type(mission,
					RouteFinder.next_command(grid, attempt.last_safe_position, attempt.last_safe_heading))
			return _make(Hint.Situation.BUMPED, turn,
					HintAction.program_block(attempt.failing_block_id, turn))
		SimOutcome.Result.NOT_AT_GOAL:
			# 6. Did not end on the flag: either it walked off the flag, or it stopped early.
			if attempt.passed_goal and not attempt.left_goal_block_id.is_empty():
				return _make(Hint.Situation.PASSED_GOAL, "",
						HintAction.program_block(attempt.left_goal_block_id))
			var next_type: String = allowed_type(mission,
					RouteFinder.next_command(grid, attempt.final_position, attempt.final_heading))
			return _make(Hint.Situation.STOPPED_SHORT, next_type, HintAction.palette(next_type))
		SimOutcome.Result.CAP_EXCEEDED:
			# 7. Too many moves: point at the biggest loop.
			return _make(Hint.Situation.TOO_MANY_MOVES, "",
					HintAction.program_block(_biggest_repeat_id(program)))
	# 8. Anything unexpected: invite another run.
	return _make(Hint.Situation.NOT_RUN_YET, "", HintAction.run_button())


static func _make(situation: int, suggested: String, action: HintAction) -> Hint:
	var hint := Hint.new()
	hint.situation = situation
	hint.suggested_block_type = suggested
	hint.action = action
	return hint


static func _has_repeat(program: Program) -> bool:
	var stack: Array[BlockNode] = program.blocks.duplicate()
	var visited: int = 0
	while not stack.is_empty() and visited < ProgramSchema.MAX_TREE_NODES:
		var node: BlockNode = stack.pop_back()
		visited += 1
		if node.is_repeat():
			return true
		stack.append_array(node.body)
	return false


## Block type for a route command, but only when this mission lets the child use
## it. Empty when the command is unknown (-1) or not available.
static func allowed_type(mission: MissionDefinition, command: int) -> String:
	if not SimCommand.is_valid(command):
		return ""
	var block_type: String = SimCommand.id_of(command)
	return block_type if mission.rules.allows(block_type) else ""


## The block type that starts the shortest route from the map's start.
static func _first_block_type(mission: MissionDefinition) -> String:
	var route: Variant = RouteFinder.find(mission.grid, mission.grid.get_start(),
			mission.start_heading, false, false)
	if typeof(route) == TYPE_ARRAY and not (route as Array).is_empty():
		var wanted: String = allowed_type(mission, (route as Array[int])[0])
		if not wanted.is_empty():
			return wanted
	return ProgramSchema.TYPE_FORWARD if mission.rules.allows(ProgramSchema.TYPE_FORWARD) else ""


## The Repeat with the highest count (the first one on a tie); with no Repeat,
## the last top-level block. Empty for an empty program.
static func _biggest_repeat_id(program: Program) -> String:
	var best_id: String = ""
	var best_count: int = -1
	for node: BlockNode in program.blocks:
		if node.is_repeat() and node.count > best_count:
			best_count = node.count
			best_id = node.id
	if best_id.is_empty() and not program.blocks.is_empty():
		best_id = program.blocks.back().id
	return best_id
