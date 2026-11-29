class_name MissionValidator
extends RefCounted
## Decides whether a parsed mission is a sound puzzle.
##
## MissionDefinition.from_dict already guarantees the file is well formed (valid
## map symbols, exactly one start and goal, at most one bolt, valid rules, a
## parseable reference). This validator checks what only the game can answer:
##   * Pip can actually move (Move Forward is allowed);
##   * the map has a bonus bolt (every mission has one), and both the goal and
##     the bolt are reachable;
##   * par fits within the block limit;
##   * the REFERENCE SOLUTION is valid for the mission's own rules and, when run
##     through the real interpreter and simulation, ends in SUCCESS, collects the
##     bolt and fits within par.
## A puzzle is never assumed to be solvable: it is proved by running it.


static func validate(mission: MissionDefinition) -> MissionReport:
	var report := MissionReport.new()

	if not mission.rules.allows(ProgramSchema.TYPE_FORWARD):
		report.add(MissionIssue.Code.NO_FORWARD_BLOCK, "Pip could never move")

	if not mission.grid.has_bonus():
		report.add(MissionIssue.Code.NO_BONUS_BOLT, "every mission needs one bonus bolt")
	elif not mission.grid.is_bonus_reachable():
		report.add(MissionIssue.Code.BONUS_UNREACHABLE, "no walkable route from the start to the bolt")

	if not mission.grid.is_goal_reachable():
		report.add(MissionIssue.Code.GOAL_UNREACHABLE, "no walkable route from the start to the goal")

	if mission.par_blocks > mission.max_blocks():
		report.add(MissionIssue.Code.PAR_ABOVE_MAX, "par %d is above the limit of %d" % [mission.par_blocks, mission.max_blocks()])

	var reference_report: ValidationReport = ProgramValidator.validate(mission.reference, mission.rules)
	if not reference_report.is_valid():
		report.add(MissionIssue.Code.REFERENCE_INVALID, "; ".join(reference_report.describe_all()))
		return report  # an invalid program cannot be run

	var score: MissionScore = MissionPlay.evaluate(mission, mission.reference)
	if not score.is_complete():
		report.add(MissionIssue.Code.REFERENCE_DOES_NOT_REACH_GOAL, "the run ended with %s" % SimOutcome.id_of(score.outcome))
	elif not score.bonus_collected:
		report.add(MissionIssue.Code.REFERENCE_MISSES_BONUS, "the reference does not collect the bolt, so three stars are impossible")
	if score.block_count > mission.par_blocks:
		report.add(MissionIssue.Code.REFERENCE_OVER_PAR, "the reference uses %d blocks but par is %d" % [score.block_count, mission.par_blocks])
	return report
