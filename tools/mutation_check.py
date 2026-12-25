#!/usr/bin/env python3
"""Mutation check for the programming core: injects known bugs one at a time and
confirms the test suite notices each one.

RUN THIS ONLY ON A THROWAWAY COPY OF THE REPOSITORY, never on your working tree:
it edits source files in place (and restores them), and an interrupted run can
leave a bug injected. It refuses to start if the copy has uncommitted changes.

  cp -r roboverse /tmp/rv_mut && cd /tmp/rv_mut && git checkout -- .
  GODOT=/path/to/godot python3 tools/mutation_check.py /tmp/rv_mut 0 6    # mutants 0..5
  GODOT=/path/to/godot python3 tools/mutation_check.py /tmp/rv_mut 6 12
  GODOT=/path/to/godot python3 tools/mutation_check.py /tmp/rv_mut 12 18
  GODOT=/path/to/godot python3 tools/mutation_check.py /tmp/rv_mut 18 24   # ... and so on up to 120

Each mutant runs the full suite (about 10-50 s) with a 55 s hard kill, so run a
few at a time. A mutant that hangs the suite counts as killed. Any SURVIVED line
is a gap in the tests (or an equivalent mutant that cannot change behaviour).
"""
import os, re, subprocess, sys

GODOT = os.environ.get("GODOT", "godot")
ROOT = sys.argv[1]
LO, HI = int(sys.argv[2]), int(sys.argv[3])

MUTANTS = [
 ("interp: extra loop iteration", "scripts/programming/program_interpreter.gd", "frame.iteration + 1 < frame.total", "frame.iteration + 1 <= frame.total"),
 ("interp: cap allows 501st command", "scripts/programming/program_interpreter.gd", "if _dispatched >= SimConst.MAX_PRIMITIVE_COMMANDS:", "if _dispatched > SimConst.MAX_PRIMITIVE_COMMANDS:"),
 ("interp: parent id lost in requests", "scripts/programming/program_interpreter.gd", "request.parent_block_id = parent_id", "request.parent_block_id = \"\""),
 ("interp: completed counter not updated", "scripts/programming/program_interpreter.gd", "	_completed += 1\n", ""),
 ("interp: report_failure accepts any verdict", "scripts/programming/program_interpreter.gd", "	if outcome != SimOutcome.Result.BUMP and outcome != SimOutcome.Result.CAP_EXCEEDED \\\n			and outcome != SimOutcome.Result.INVALID_PROGRAM:\n		return false\n", ""),
 ("interp: step ignores pause", "scripts/programming/program_interpreter.gd", "if _state != State.RUNNING or _paused:\n		return null", "if _state != State.RUNNING:\n		return null"),
 ("validator: duplicate ids not detected", "scripts/programming/program_validator.gd", "elif walk.seen_ids.has(node.id):", "elif false:"),
 ("validator: repeat max off by one", "scripts/programming/program_validator.gd", "node.count > rules.repeat_max", "node.count >= rules.repeat_max"),
 ("validator: nested repeat allowed", "scripts/programming/program_validator.gd", "		if parent_is_repeat:\n			report.add(ProgramIssue.Code.NESTED_REPEAT", "		if false:\n			report.add(ProgramIssue.Code.NESTED_REPEAT"),
 ("validator: mission identity ignored", "scripts/programming/program_validator.gd", "if program.mission_id != rules.mission_id:", "if false:"),
 ("validator: whitelist ignored", "scripts/programming/program_validator.gd", "if not rules.allows(node.type):", "if false:"),
 ("metrics: containers not counted", "scripts/programming/program_metrics.gd", "		total += 1\n		if total > ProgramSchema.MAX_TREE_NODES:", "		if not node.is_repeat():\n			total += 1\n		if total > ProgramSchema.MAX_TREE_NODES:"),
 ("parser: node limit disabled", "scripts/programming/program_parser.gd", "if budget.nodes > ProgramSchema.MAX_TREE_NODES:", "if budget.nodes > 1000000:"),
 ("parser: depth limit disabled", "scripts/programming/program_parser.gd", "		if depth >= ProgramSchema.MAX_DEPTH:\n			report.add(ProgramIssue.Code.TOO_DEEP", "		if false:\n			report.add(ProgramIssue.Code.TOO_DEEP"),
 ("runner: never concludes the kernel", "scripts/core/program_runner.gd", "	if _interpreter.is_finished():\n		_kernel.conclude_program()\n		_finish()", "	if _interpreter.is_finished():\n		_finish()"),
 ("runner: configures kernel before validating", "scripts/core/program_runner.gd", "	if not _interpreter.load_program(program, rules):\n		return false\n	if _kernel.setup(grid, start_heading) != OK:", "	_kernel.setup(grid, start_heading)\n	if not _interpreter.load_program(program, rules):\n		return false\n	if _kernel.setup(grid, start_heading) != OK:"),
 ("runner: step does not pause after command", "scripts/core/program_runner.gd", "	elif _pause_after_command:\n		_pause_after_command = false\n		pause()", "	elif false:\n		pass"),
 ("rules: nested repeat can be enabled", "scripts/programming/program_rules.gd", "if typeof(nesting) != TYPE_BOOL or nesting:", "if typeof(nesting) != TYPE_BOOL:"),
 # ---- block editor (ProgramEditor) ----
 ("editor: undo forgets the selection", "scripts/programming/program_editor.gd", "	_selected_id = state.selected_id if _locate(state.selected_id) != null else \"\"", "	_selected_id = \"\""),
 ("editor: history limit too generous", "scripts/programming/program_editor.gd", "if _undo_stack.size() > HISTORY_LIMIT:", "if _undo_stack.size() > HISTORY_LIMIT + 5:"),
 ("editor: new edit keeps the redo history", "scripts/programming/program_editor.gd", "	_redo_stack.clear()\n	program_changed.emit(kind, block_id)", "	program_changed.emit(kind, block_id)"),
 ("editor: block limit off by one", "scripts/programming/program_editor.gd", "if get_block_count() >= _rules.max_blocks:", "if get_block_count() > _rules.max_blocks:"),
 ("editor: same-list move index not adjusted", "scripts/programming/program_editor.gd", "	if location.parent_id == parent_id and slot > location.index:\n		slot -= 1  # everything after the removed block shifted left by one", "	if false:\n		slot -= 1"),
 ("editor: a repeat may be moved into a repeat", "scripts/programming/program_editor.gd", "	if node.is_repeat() and parent_id != \"\":\n		return EditResult.refused(EditResult.Reason.NESTED_REPEAT, block_id)", "	if false:\n		return EditResult.refused(EditResult.Reason.NESTED_REPEAT, block_id)"),
 ("editor: removed ids are handed out again", "scripts/programming/program_editor.gd", "var candidate: String = \"%s%03d\" % [ID_PREFIX, _next_number]", "var candidate: String = \"%s%03d\" % [ID_PREFIX, get_block_count() + 1 + 0 * _next_number]"),
 ("editor: removing a repeat keeps it as the destination", "scripts/programming/program_editor.gd", "	if _destination_id != \"\" and _find_repeat(_destination_id) == null:\n		_destination_id = \"\"\n	_finish_edit(before, EditKind.REMOVE, block_id)", "	_finish_edit(before, EditKind.REMOVE, block_id)"),
 ("editor: repeat count range not enforced", "scripts/programming/program_editor.gd", "if count < _rules.repeat_min or count > _rules.repeat_max:", "if false:"),
 ("editor: clear keeps the selection", "scripts/programming/program_editor.gd", "	_program.blocks.clear()\n	_selected_id = \"\"\n	_destination_id = \"\"", "	_program.blocks.clear()"),
 ("editor: load keeps undo history", "scripts/programming/program_editor.gd", "	_undo_stack.clear()\n	_redo_stack.clear()\n	_next_number", "	_next_number"),
 ("editor: dropping a block just after itself counts as a move", "scripts/programming/program_editor.gd", "(slot == location.index or slot == location.index + 1)", "(slot == location.index)"),
 ("editor: a new repeat is not the destination", "scripts/programming/program_editor.gd", "	if node.is_repeat():\n		_destination_id = node.id", "	if false:\n		_destination_id = node.id"),
 ("editor: palette ignores the destination", "scripts/programming/program_editor.gd", "var check: EditResult = can_add(block_type, _destination_id, APPEND)", "var check: EditResult = can_add(block_type, \"\", APPEND)"),
 ("editor: load accepts programs for other missions", "scripts/programming/program_editor.gd", "	if not report.is_valid() and not only_empty:\n		return report", "	if false:\n		return report"),
 ("editor: get_program exposes the internal program", "scripts/programming/program_editor.gd", "func get_program() -> Program:\n	return _program.duplicate_tree()", "func get_program() -> Program:\n	return _program"),
 # ---- mission system ----
 ("score: par boundary exclusive", "scripts/mission/mission_score.gd", "return par > 0 and block_count <= par", "return par > 0 and block_count < par"),
 ("score: stars earned without completing", "scripts/mission/mission_score.gd", "	if not is_complete():\n		return 0\n	var mask: int = STAR_GOAL", "	if false:\n		return 0\n	var mask: int = STAR_GOAL"),
 ("score: replay keeps only stars earned both times", "scripts/mission/mission_score.gd", "return (old_mask | new_mask) & ALL_STARS", "return (old_mask & new_mask) & ALL_STARS"),
 ("score: bonus star never awarded", "scripts/mission/mission_score.gd", "	if bonus_collected:\n		mask |= STAR_BONUS", "	if false:\n		mask |= STAR_BONUS"),
 ("play: start heading ignored", "scripts/mission/mission_play.gd", "runner.load_run(mission.grid, mission.start_heading, program, mission.rules)", "runner.load_run(mission.grid, Heading.EAST, program, mission.rules)"),
 ("play: block count not measured", "scripts/mission/mission_play.gd", "score.block_count = ProgramMetrics.count_blocks(program.blocks)", "score.block_count = 0"),
 ("mission validator: unreachable goal not reported", "scripts/mission/mission_validator.gd", "if not mission.grid.is_goal_reachable():", "if false:"),
 ("mission validator: reference may skip the bolt", "scripts/mission/mission_validator.gd", "	elif not score.bonus_collected:", "	elif false:"),
 ("mission validator: reference may exceed par", "scripts/mission/mission_validator.gd", "	if score.block_count > mission.par_blocks:", "	if false:"),
 ("mission validator: invalid reference gets run anyway", "scripts/mission/mission_validator.gd", "	if not reference_report.is_valid():", "	if false:"),
 ("mission validator: par above the limit ignored", "scripts/mission/mission_validator.gd", "if mission.par_blocks > mission.max_blocks():", "if false:"),
 ("campaign: identical maps allowed", "scripts/mission/campaign.gd", "	if seen_layouts.has(layout_key):", "	if false:"),
 ("campaign: one concept taught twice allowed", "scripts/mission/campaign.gd", "	elif seen_concepts.has(concept):", "	elif false:"),
 ("campaign: next mission off by one", "scripts/mission/campaign.gd", "return world.mission_ids[index + 1] if index + 1 < world.mission_ids.size() else \"\"", "return world.mission_ids[index] if index + 1 < world.mission_ids.size() else \"\""),
 ("campaign: coming-soon worlds may hold missions", "scripts/mission/campaign.gd", "	if world.status == STATUS_COMING_SOON and not (entries as Array).is_empty():", "	if false:"),
 ("mission file: bonus policy unchecked", "scripts/mission/mission_definition.gd", "if typeof(policy) != TYPE_STRING or policy != BONUS_POLICY_COLLECT_ON_ENTRY:", "if false:"),
 ("mission file: reference stamped with the wrong mission", "scripts/mission/mission_definition.gd", "ProgramSchema.KEY_MISSION: mission.id,", "ProgramSchema.KEY_MISSION: \"other\","),
 ("translations: non-text values accepted", "scripts/mission/translations.gd", "		elif typeof(value) != TYPE_STRING:", "		elif false:"),
 ('route: bolt ignored at the goal', 'scripts/mission/route_finder.gd', 'if grid.is_goal(x, y) and (bolt == 1 or not require_bonus):', 'if grid.is_goal(x, y):'),
 ('route: start on the bolt not counted', 'scripts/mission/route_finder.gd', 'var holds_bolt: int = 1 if (bolt_collected or grid.is_bonus(position.x, position.y)) else 0', 'var holds_bolt: int = 1 if bolt_collected else 0'),
 ('route: Forward into walls allowed', 'scripts/mission/route_finder.gd', 'if grid.is_walkable(x + step.x, y + step.y):', 'if grid.is_in_bounds(x + step.x, y + step.y):'),
 ('route: right turn tried before left', 'scripts/mission/route_finder.gd', '\t\tneighbours.append([_encode(x, y, Heading.turn_left(facing), bolt, width), SimCommand.Type.TURN_LEFT])\n\t\tneighbours.append([_encode(x, y, Heading.turn_right(facing), bolt, width), SimCommand.Type.TURN_RIGHT])\n', '\t\tneighbours.append([_encode(x, y, Heading.turn_right(facing), bolt, width), SimCommand.Type.TURN_RIGHT])\n\t\tneighbours.append([_encode(x, y, Heading.turn_left(facing), bolt, width), SimCommand.Type.TURN_LEFT])\n'),
 ('route: shortest_length off by one', 'scripts/mission/route_finder.gd', 'return path.size() if not path.is_empty() else -1', 'return path.size() + 1 if not path.is_empty() else -1'),
 ('route: wall start accepted', 'scripts/mission/route_finder.gd', '\tif not grid.is_walkable(position.x, position.y):\n\t\treturn null\n', ''),
 ('route: invalid heading accepted', 'scripts/mission/route_finder.gd', 'or not Heading.is_valid(heading):', 'or false:'),
 ('route: next_command gives the last step', 'scripts/mission/route_finder.gd', 'return -1 if commands.is_empty() else commands[0]', 'return -1 if commands.is_empty() else commands[commands.size() - 1]'),
 ('program: display number off by one', 'scripts/programming/program.gd', '\t\tif node.id == block_id:\n\t\t\treturn visited', '\t\tif node.id == block_id:\n\t\t\treturn visited - 1'),
 ('program: display number reads children backwards', 'scripts/programming/program.gd', '\t\t\treturn visited\n\t\tfor i: int in range(node.body.size() - 1, -1, -1):', '\t\t\treturn visited\n\t\tfor i: int in range(node.body.size()):'),
 ('program: display number walk unbounded', 'scripts/programming/program.gd', '\tvar visited: int = 0\n\twhile not stack.is_empty() and visited < ProgramSchema.MAX_TREE_NODES:\n\t\tvar node: BlockNode = stack.pop_back()\n\t\tvisited += 1\n\t\tif node.id == block_id:', '\tvar visited: int = 0\n\twhile not stack.is_empty():\n\t\tvar node: BlockNode = stack.pop_back()\n\t\tvisited += 1\n\t\tif node.id == block_id:'),
 ('translations: missing parameter vanishes', 'scripts/mission/translations.gd', '\t\t\t\t\t\tout += "{" + name + "}"', '\t\t\t\t\t\tout += ""'),
 ('translations: missing key not empty', 'scripts/mission/translations.gd', '\tif not _entries.has(key):\n\t\treturn ""\n\tvar source: String = _entries[key]', '\tvar source: String = _entries.get(key, key)'),
 ('translations: placeholder listed twice', 'scripts/mission/translations.gd', '\t\t\t\t\tif not found.has(name):\n\t\t\t\t\t\tfound.append(name)', '\t\t\t\t\tif true:\n\t\t\t\t\t\tfound.append(name)'),
 ('translations: capitals allowed in names', 'scripts/mission/translations.gd', 'if not ((c >= "a" and c <= "z") or c == "_"):', 'if not ((c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or c == "_"):'),
 ('play: unfinished run gets a verdict', 'scripts/mission/mission_play.gd', 'if runner == null or not runner.is_loaded() or runner.is_active():', 'if runner == null or not runner.is_loaded():'),
 ('play: first departure from the goal kept', 'scripts/mission/mission_play.gd', '\t\tif record.start_position == goal and record.end_position != goal:\n', '\t\tif record.start_position == goal and record.end_position != goal and score.left_goal_block_id.is_empty():\n'),
 ('play: last safe tile is the attempted tile', 'scripts/mission/mission_play.gd', 'score.last_safe_position = last.start_position', 'score.last_safe_position = last.attempted_position'),
 ('play: last safe heading dropped', 'scripts/mission/mission_play.gd', 'score.last_safe_heading = last.start_heading', 'score.last_safe_heading = -1'),
 ('play: loop pass not recorded', 'scripts/mission/mission_play.gd', 'score.repeat_pass = interpreter.get_active_repeat_iteration()', 'score.repeat_pass = 0'),
 ('play: loop total not recorded', 'scripts/mission/mission_play.gd', 'score.repeat_total = interpreter.get_active_repeat_total()', 'score.repeat_total = 0'),
 ('play: cap failure block not recorded', 'scripts/mission/mission_play.gd', '\telif score.outcome == SimOutcome.Result.CAP_EXCEEDED:', '\telif false:'),
 ('play: refused program not marked refused', 'scripts/mission/mission_play.gd', '\tscore.rejected = true\n', '\tscore.rejected = false\n'),
 ('play: refused program has a run verdict', 'scripts/mission/mission_play.gd', '\tscore.outcome = SimOutcome.Result.INVALID_PROGRAM\n', '\tscore.outcome = SimOutcome.Result.NONE\n'),
 ('play: goal passes never recorded', 'scripts/mission/mission_play.gd', '\t\tif record.end_position == goal:\n\t\t\tscore.passed_goal = true', '\t\tif false:\n\t\t\tscore.passed_goal = true'),
 ('advisor: level one carries an action', 'scripts/hints/hint_advisor.gd', '\tif hint.level < 2:\n\t\thint.action = HintAction.none()', '\tif false:\n\t\thint.action = HintAction.none()'),
 ('advisor: level not clamped', 'scripts/hints/hint_advisor.gd', 'hint.level = clampi(level, 1, MAX_LEVEL)', 'hint.level = level'),
 ('advisor: stale run trusted', 'scripts/hints/hint_advisor.gd', 'and attempted_program != null and program.equals(attempted_program)', 'and attempted_program != null'),
 ('advisor: refused run trusted', 'scripts/hints/hint_advisor.gd', 'var fresh: bool = attempt != null and not attempt.rejected \\', 'var fresh: bool = attempt != null \\'),
 ('advisor: repeat nudge in missions without repeat', 'scripts/hints/hint_advisor.gd', '\tif mission.allows_repeat() and not _has_repeat(program):\n\t\treturn _make(Hint.Situation.TRY_REPEAT', '\tif not _has_repeat(program):\n\t\treturn _make(Hint.Situation.TRY_REPEAT'),
 ('advisor: repeat nudge although repeat is used', 'scripts/hints/hint_advisor.gd', '\tif mission.allows_repeat() and not _has_repeat(program):\n\t\treturn _make(Hint.Situation.TRY_REPEAT', '\tif mission.allows_repeat():\n\t\treturn _make(Hint.Situation.TRY_REPEAT'),
 ('advisor: nearly-full threshold off by one', 'scripts/hints/hint_advisor.gd', '>= mission.max_blocks() - 1:', '>= mission.max_blocks():'),
 ('advisor: bump after the flag not detected', 'scripts/hints/hint_advisor.gd', 'if attempt.last_safe_position == grid.get_goal():', 'if false:'),
 ('advisor: passed-flag hint never given', 'scripts/hints/hint_advisor.gd', 'if attempt.passed_goal and not attempt.left_goal_block_id.is_empty():', 'if false:'),
 ('advisor: stopped-short suggestion from the start tile', 'scripts/hints/hint_advisor.gd', 'RouteFinder.next_command(grid, attempt.final_position, attempt.final_heading))', 'RouteFinder.next_command(grid, grid.get_start(), mission.start_heading))'),
 ("advisor: suggestion ignores the mission's blocks", 'scripts/hints/hint_advisor.gd', 'return block_type if mission.rules.allows(block_type) else ""', 'return block_type'),
 ('advisor: biggest loop is never chosen', 'scripts/hints/hint_advisor.gd', 'if node.is_repeat() and node.count > best_count:', 'if node.is_repeat() and node.count < best_count:'),
 ('advisor: a tie picks the last loop', 'scripts/hints/hint_advisor.gd', 'if node.is_repeat() and node.count > best_count:', 'if node.is_repeat() and node.count >= best_count:'),
 ('advisor: first block always Forward', 'scripts/hints/hint_advisor.gd', 'var wanted: String = allowed_type(mission, (route as Array[int])[0])', 'var wanted: String = ProgramSchema.TYPE_FORWARD'),
 ('advisor: solved gets a run-button action', 'scripts/hints/hint_advisor.gd', 'return _make(Hint.Situation.SOLVED, "", HintAction.none())', 'return _make(Hint.Situation.SOLVED, "", HintAction.run_button())'),
 ('hint: mission wording ignored at level one', 'scripts/hints/hint.gd', '\t\tif not mission_id.is_empty():\n\t\t\tkeys.append(specific + ".1")', '\t\tif false:\n\t\t\tkeys.append(specific + ".1")'),
 ('hint: suggestion sentences never chosen', 'scripts/hints/hint.gd', '\tif not suggested_block_type.is_empty():\n\t\tif not mission_id.is_empty():\n\t\t\tkeys.append(specific + ".2s")', '\tif false:\n\t\tif not mission_id.is_empty():\n\t\t\tkeys.append(specific + ".2s")'),
 ('hint: suggestion sentence used without a block name', 'scripts/hints/hint.gd', 'if key.ends_with(".2s") and name.is_empty():', 'if key.ends_with(".2s") and false:'),
 ('tracker: pulse one run late', 'scripts/hints/hint_tracker.gd', 'return _failed_runs_since_hint >= PULSE_AFTER_FAILED_RUNS', 'return _failed_runs_since_hint > PULSE_AFTER_FAILED_RUNS'),
 ('tracker: asking does not stop the pulse', 'scripts/hints/hint_tracker.gd', '\t_total_requests += 1\n\t_failed_runs_since_hint = 0\n', '\t_total_requests += 1\n'),
 ('tracker: a new run keeps the old level', 'scripts/hints/hint_tracker.gd', '\t_last_program = program.duplicate_tree()\n\t_level = 0\n', '\t_last_program = program.duplicate_tree()\n'),
 ('tracker: success keeps the failures', 'scripts/hints/hint_tracker.gd', '\tif score.is_complete():\n\t\t_failed_runs_since_hint = 0\n', '\tif score.is_complete():\n\t\tpass\n'),
 ('tracker: refused programs count as runs', 'scripts/hints/hint_tracker.gd', 'if score == null or program == null or score.rejected:', 'if score == null or program == null:'),
 ('tracker: level has no ceiling', 'scripts/hints/hint_tracker.gd', '_level = mini(_level + 1, MAX_LEVEL)', '_level = _level + 1'),
 ("tracker: keeps the child's own program object", 'scripts/hints/hint_tracker.gd', '_last_program = program.duplicate_tree()', '_last_program = program'),
 ('tracker: unfinished runs counted', 'scripts/hints/hint_tracker.gd', '\tif score.outcome == SimOutcome.Result.NONE:\n\t\treturn\n', ''),
 ('feedback: bump after the flag called a wall bump', 'scripts/feedback/run_feedback.gd', '\tif score.last_safe_position == mission.grid.get_goal():', '\tif false:'),
 ('feedback: edge bump called a wall bump', 'scripts/feedback/run_feedback.gd', 'if score.failure_reason == ActionRecord.BumpReason.OUT_OF_BOUNDS:', 'if false:'),
 ('feedback: par never reported missing', 'scripts/feedback/run_feedback.gd', 'message.par_missing = not score.is_within_par()', 'message.par_missing = false'),
 ('feedback: bolt never reported missing', 'scripts/feedback/run_feedback.gd', 'message.bonus_missing = mission.grid.has_bonus() and not score.bonus_collected', 'message.bonus_missing = false'),
 ('feedback: loop sentence never used', 'scripts/feedback/run_feedback.gd', 'if message.repeat_pass > 0 and message.repeat_total > 0 and translations.has(loop_key):', 'if false:'),
 ('feedback: suggestion sentence never used', 'scripts/feedback/run_feedback.gd', 'if not message.suggested_block_type.is_empty() and not name.is_empty() and translations.has(suggest_key):', 'if false:'),
 ('feedback: empty program refusal lost', 'scripts/feedback/run_feedback.gd', '\tif report.has_code(ProgramIssue.Code.EMPTY_PROGRAM):\n', '\tif false:\n'),
 ('feedback: nested refusal ignores nesting', 'scripts/feedback/run_feedback.gd', 'if report.has_code(ProgramIssue.Code.NESTED_REPEAT) or report.has_code(ProgramIssue.Code.TOO_DEEP):', 'if report.has_code(ProgramIssue.Code.TOO_DEEP):'),
 ('feedback: passed-flag never reported', 'scripts/feedback/run_feedback.gd', 'if score.passed_goal and not score.left_goal_block_id.is_empty():', 'if false:'),
 ('feedback: passed-flag points at the wrong block', 'scripts/feedback/run_feedback.gd', '_point_at(message, program, score.left_goal_block_id)', '_point_at(message, program, score.failing_block_id)'),
 ('edit feedback: success gets a message', 'scripts/feedback/edit_feedback.gd', 'if result == null or result.ok or translations == null:', 'if result == null or translations == null:'),
 ('edit feedback: wrong upper repeat number', 'scripts/feedback/edit_feedback.gd', 'params["max"] = rules.repeat_max', 'params["max"] = rules.repeat_min'),
 ('stars: par star always earned', 'scripts/feedback/star_summary.gd', '"earned": (mask & BITS[i]) != 0', '"earned": true'),
 ('stars: par sentence loses its number', 'scripts/feedback/star_summary.gd', 'translations.format(_KEYS[i], {"par": par})', 'translations.format(_KEYS[i])'),
 ('message: refusals not recognised', 'scripts/feedback/feedback_message.gd', 'return kind >= Kind.REJECTED_EMPTY', 'return kind > Kind.REJECTED_EMPTY'),
 ('3d: Pip turns the wrong way', 'scripts/presentation/pip_model.gd', 'Basis(Vector3.UP, -theta)', 'Basis(Vector3.UP, theta)'),
 ('3d: wheels spin backwards', 'scripts/presentation/pip_model.gd', '_left_wheel.rotation.z -= (speeds.x / WHEEL_RADIUS) * delta', '_left_wheel.rotation.z += (speeds.x / WHEEL_RADIUS) * delta'),
 ('3d: right wheel follows the left speed', 'scripts/presentation/pip_model.gd', '_right_wheel.rotation.z -= (speeds.y / WHEEL_RADIUS) * delta', '_right_wheel.rotation.z -= (speeds.x / WHEEL_RADIUS) * delta'),
 ('3d: faces not pointed outwards', 'scripts/presentation/mesh_kit.gd', '\tif normal.dot(centre - inside) < 0.0:', '\tif false:'),
 ('3d: faces wound the wrong way', 'scripts/presentation/mesh_kit.gd', 'for index: int in [0, 2, 1, 0, 3, 2]:', 'for index: int in [0, 1, 2, 0, 2, 3]:'),
 ('3d: bevel does not inset the top', 'scripts/presentation/mesh_kit.gd', '\t\tvar ix0: float = x0 + b', '\t\tvar ix0: float = x0'),
 ('3d: camera ignores the margin', 'scripts/presentation/yard_view.gd', 'if absf(ndc_x) > 1.0 - margin or absf(ndc_y) > 1.0 - margin:', 'if absf(ndc_x) > 1.0 or absf(ndc_y) > 1.0:'),
 ('3d: camera ignores the screen shape', 'scripts/presentation/yard_view.gd', 'var ndc_x: float = local.x / (depth * tan_half * aspect)', 'var ndc_x: float = local.x / (depth * tan_half)'),
 ("3d: Pip's x and y swapped", 'scripts/presentation/yard_view.gd', '_pip.set_pose(_kernel.get_animation_x(), _kernel.get_animation_y(), _kernel.get_animation_theta())', '_pip.set_pose(_kernel.get_animation_y(), _kernel.get_animation_x(), _kernel.get_animation_theta())'),
 ('3d: collected bolt never disappears', 'scripts/presentation/yard_view.gd', '\t\tif _bolt_pop >= 1.0:', '\t\tif false:'),
 ('3d: goal flag on the wrong tile', 'scripts/presentation/yard_builder.gd', '\tmarker.position = Yard.tile_to_world(goal)', '\tmarker.position = Vector3.ZERO'),
 ('3d: walls and floor swapped', 'scripts/presentation/yard_builder.gd', '\t\t\tif grid.is_wall(x, y):', '\t\t\tif not grid.is_wall(x, y):'),
 ('3d: yard centre off by half', 'scripts/presentation/yard.gd', 'return Vector3((grid_width - 1) * 0.5 * TILE,', 'return Vector3(grid_width * 0.5 * TILE,'),
 ('game: editing allowed while running', 'scripts/game/game_session.gd', '\treturn _editor != null and not is_running()', '\treturn _editor != null'),
 ('game: best stars overwritten, not combined', 'scripts/game/game_session.gd', '_best[_mission.id] = MissionScore.merge(get_best_mask(_mission.id), report.score.earned_mask())', '_best[_mission.id] = report.score.earned_mask()'),
 ('game: editing after a run leaves Pip where it ended', 'scripts/game/game_session.gd', '\tif _driver != null and (_last_report != null or _driver.get_runner().is_loaded()):', '\tif false:'),
 ('screen: bump does not wobble Pip', 'scenes/game/game_screen.gd', '\t\t_yard.wobble()', '\t\tpass'),
 ('screen: result always shows three stars', 'scenes/game/game_screen.gd', '(icons[star] as StarIcon).earned = star < report.stars()', '(icons[star] as StarIcon).earned = true'),
 ('screen: next button always offered', 'scenes/game/game_screen.gd', '\t_next_button.visible = session.has_next_mission()', '\t_next_button.visible = true'),
 ('screen: full-program block cannot be tapped', 'scenes/game/game_screen.gd', '\t\t\tbutton.disabled = running\n', '\t\t\tbutton.disabled = running or not entry.enabled\n'),
 ('screen: hint never highlights a block', 'scenes/game/game_screen.gd', '\t\t\t_glow_block_id = hint.action.block_id', '\t\t\t_glow_block_id = ""'),
 ('audio: muted player still plays', 'scripts/audio/sfx_player.gd', '\tif muted or sound == "motor" or not _players.has(sound):', '\tif sound == "motor" or not _players.has(sound):'),
 ('audio: motor does not loop', 'scripts/audio/sfx.gd', '\tstream.loop_mode = AudioStreamWAV.LOOP_FORWARD', '\tstream.loop_mode = AudioStreamWAV.LOOP_DISABLED'),
 ('audio: motor far too loud', 'scripts/audio/sfx.gd', 'out.append((hum + whirr) * 0.22)', 'out.append((hum + whirr) * 0.9)'),
 ('picture check: only one colour channel compared', 'scripts/presentation/render_probe.gd', 'return absf(a.r - b.r) > tolerance or absf(a.g - b.g) > tolerance or absf(a.b - b.b) > tolerance', 'return absf(a.r - b.r) > tolerance'),
 ('picture check: ignores a denser screen', 'scripts/presentation/render_probe.gd', 'var scale := Vector2(image.get_width() / canvas_size.x, image.get_height() / canvas_size.y)', 'var scale := Vector2.ONE'),
 ('picture check: health threshold off by one', 'scripts/presentation/render_probe.gd', 'return fraction >= minimum', 'return fraction > minimum'),
 ('fallback: switches after one blank check', 'scenes/game/game_screen.gd', '\tif _probe_blank >= 2:', '\tif _probe_blank >= 1:'),
 ('fallback: a healthy picture is not remembered', 'scenes/game/game_screen.gd', '\tif fraction < 0.0 or _probe_healthy:', '\tif fraction < 0.0:'),
 ('fallback: 3D not hidden when the flat view takes over', 'scenes/game/game_screen.gd', '\t_yard.visible = false\n\t_flat.visible = true\n\tvar mission', '\t_flat.visible = true\n\tvar mission'),
 ('fallback: camera not told the picture area', 'scenes/game/game_screen.gd', '\t_yard.set_screen_region(screen, region)', '\t_yard.set_view_size(screen)'),
 ('camera: map not centred in the picture area', 'scripts/presentation/yard_view.gd', '\tvar shift := Vector2(middle_point.x - centre_x * tan_half * aspect, middle_point.y - centre_y * tan_half)', '\tvar shift := Vector2.ZERO'),
 ('camera: margin ignored', 'scripts/presentation/yard_view.gd', '\tvar box_w: float = (right - left) * (1.0 - 2.0 * margin)', '\tvar box_w: float = (right - left)'),
 ('camera: screen shape ignored', 'scripts/presentation/yard_view.gd', 'if extent.size.x / (tan_half * aspect) <= box_w and extent.size.y / tan_half <= box_h:', 'if extent.size.x / tan_half <= box_w and extent.size.y / tan_half <= box_h:'),
 ('scene: reflections switched back on', 'scripts/presentation/yard_view.gd', '\tenvironment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED', '\tenvironment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY'),
 ('flat view: tiles too big for the area', 'scripts/presentation/flat_yard_view.gd', '\tvar tile: float = minf(area.x / (columns + 1.2), area.y / (rows + 1.2))', '\tvar tile: float = maxf(area.x / (columns + 1.2), area.y / (rows + 1.2))'),
 ('flat view: tile centre off by half a tile', 'scripts/presentation/flat_yard_view.gd', '\treturn origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * tile', '\treturn origin + Vector2(x, y) * tile'),
 ('spring: underdamped ignores damping in the sine term', 'scripts/feel/spring.gd', 'var b: float = (v0 + z * w * e0) / wd', 'var b: float = v0 / wd'),
 ('spring: underdamped velocity loses the damping term', 'scripts/feel/spring.gd', '((z * w * v0 + w * w * e0) / wd)', '((w * w * e0) / wd)'),
 ('spring: critical case ignores stiffness', 'scripts/feel/spring.gd', 'var c: float = v0 + w * e0', 'var c: float = v0'),
 ('spring: overdamped second constant wrong', 'scripts/feel/spring.gd', 'var c2: float = e0 - c1', 'var c2: float = e0'),
 ('spring: overshoot formula wrong', 'scripts/feel/spring.gd', 'return exp(-PI * damping_ratio / sqrt(1.0 - damping_ratio * damping_ratio))', 'return exp(-damping_ratio / sqrt(1.0 - damping_ratio * damping_ratio))'),
 ('ease: back-out loses its overshoot shape', 'scripts/feel/ease.gd', 'return 1.0 + (overshoot + 1.0) * x * x * x + overshoot * x * x', 'return 1.0 + (overshoot + 1.0) * x * x * x - overshoot * x * x'),
 ('ease: half-life smoothing inverted', 'scripts/feel/ease.gd', 'return 1.0 - pow(0.5, dt / half_life)', 'return pow(0.5, dt / half_life)'),
 ('shake: strength not squared', 'scripts/feel/shake.gd', 'return trauma * trauma', 'return trauma'),
 ('noise: linear instead of smooth', 'scripts/feel/smooth_noise.gd', 'var u: float = f * f * f * (f * (f * 6.0 - 15.0) + 10.0)', 'var u: float = f'),
 ('particles: terminal velocity sign', 'scripts/feel/particle_system.gd', 'var terminal: float = a / k', 'var terminal: float = -a / k'),
 ('particles: small-drag series sign', 'scripts/feel/particle_system.gd', 'var velocity: float = v + a * t - k * (v * t + a * t2 / 2.0)', 'var velocity: float = v + a * t + k * (v * t + a * t2 / 2.0)'),
 ('particles: bounce keeps all its speed', 'scripts/feel/particle_system.gd', 'vy[i] = -vy[i] * bounce[i]', 'vy[i] = -vy[i]'),
 ('particles: cone not uniform', 'scripts/feel/particle_system.gd', 'var cos_theta: float = lerpf(cos_max, 1.0, _rng.randf())', 'var cos_theta: float = cos(spread * _rng.randf())'),
 ("particles: removal keeps the dead one's size", 'scripts/feel/particle_system.gd', 'size_start[i] = size_start[last]', 'size_start[i] = size_start[i]'),
 ('particles: no fade out', 'scripts/feel/particle_system.gd', 'clampf((1.0 - f) / 0.35, 0.0, 1.0)', '1.0'),
 ('particles: quads wound backwards', 'scripts/feel/particle_system.gd', 'for corner: Vector3 in [a, c, b, a, d, c]:', 'for corner: Vector3 in [a, b, c, a, c, d]:'),
 ('body: centripetal acceleration wrong', 'scripts/feel/body_dynamics.gd', '_accel_lat = _speed * _yaw_rate', '_accel_lat = _speed'),
 ('body: leans into the turn', 'scripts/feel/body_dynamics.gd', 'roll.target = clampf(-k_roll * _accel_lat,', 'roll.target = clampf(k_roll * _accel_lat,'),
 ('body: nose dips when speeding up', 'scripts/feel/body_dynamics.gd', 'pitch.target = clampf(k_pitch * _accel_long,', 'pitch.target = clampf(-k_pitch * _accel_long,'),
 ('body: angle does not take the short way', 'scripts/feel/body_dynamics.gd', 'var d: float = fposmod(to_angle - from_angle + PI, TAU) - PI', 'var d: float = to_angle - from_angle'),
 ('body: squash not volume preserving', 'scripts/feel/body_dynamics.gd', 'var other: float = 1.0 / sqrt(sx)', 'var other: float = 1.0'),
 ('body: a teleport makes it lurch', 'scripts/feel/body_dynamics.gd', 'if not _has_previous or position.distance_to(_previous_position) > TELEPORT_DISTANCE:', 'if not _has_previous:'),
 ('camera: push-in goes too far', 'scripts/feel/camera_rig.gd', 'zoom_spring.target = PUSH_ZOOM', 'zoom_spring.target = 0.9'),
 ('quality: drops on the first slow moment', 'scripts/feel/quality_monitor.gd', 'if _slow_for >= down_seconds and tier > Tier.LOW:', 'if _slow_for >= 0.0 and tier > Tier.LOW:'),
 ('quality: percentile rank off by one', 'scripts/feel/quality_monitor.gd', 'var rank: int = clampi(int(ceil(p / 100.0 * _filled)) - 1, 0, _filled - 1)', 'var rank: int = clampi(int(ceil(p / 100.0 * _filled)), 0, _filled - 1)'),
 ('quality: ignores the allowed maximum', 'scripts/feel/quality_monitor.gd', 'and tier < max_tier:', 'and tier < Tier.HIGH:'),
 ('music: wrong semitone ratio', 'scripts/audio/music_theory.gd', 'return A4_HZ * pow(2.0, (midi_note - A4_MIDI) / 12.0)', 'return A4_HZ * pow(2.0, (midi_note - A4_MIDI) / 11.0)'),
 ('music: tails cut off instead of wrapping', 'scripts/audio/music_builder.gd', 'var wrapped: int = index % LENGTH', 'var wrapped: int = mini(index, LENGTH - 1)'),
 ('music: A minor played as major', 'scripts/audio/music_builder.gd', 'const MINOR: Array[bool] = [false, true, false, false]', 'const MINOR: Array[bool] = [false, false, false, false]'),
 ('music: never ducks', 'scripts/audio/music_director.gd', 'DUCKED_DB if _ducked else NORMAL_DB', 'NORMAL_DB'),
 ('effects: no dust while driving', 'scripts/feel/feel_director.gd', '_dust_carry += DUST_RATE * minf(speed / 1.5, 1.0) * delta', '_dust_carry += 0.0'),
 ('effects: only one confetti burst', 'scripts/feel/feel_director.gd', 'while _confetti_next < CONFETTI_TIMES.size() and', 'while _confetti_next < 1 and'),
 ('effects: bolt announced every frame', 'scripts/feel/feel_director.gd', '_was_collected = collected', '_was_collected = false'),
 ('screen: confetti not cleared with the result', 'scenes/game/game_screen.gd', '\t\t_confetti.stop()', '\t\tpass'),
 ('screen: stars all pop at once', 'scenes/game/game_screen.gd', 'var t: float = (_star_clock - 0.3 - 0.3 * star) / 0.35', 'var t: float = (_star_clock - 0.3) / 0.35'),
 ('screen: blank shadows stay on', 'scenes/game/game_screen.gd', '\t\tfeel.quality.forced_tier = QualityMonitor.Tier.MID\n\t\tfeel.quality.tier = QualityMonitor.Tier.MID', '\t\tpass'),
]

def git_dirty():
    return subprocess.run(["git", "status", "--short"], capture_output=True, text=True, cwd=ROOT).stdout.strip()

def run_suite():
    cmd = ["timeout", "-s", "KILL", "55", GODOT, "--headless", "--path", ROOT,
           "-s", "addons/gut/gut_cmdln.gd", "-gdir=res://tests", "-ginclude_subdirs", "-gexit"]
    r = subprocess.run(cmd, capture_output=True, text=True, cwd=ROOT)
    if r.returncode in (124, 137):
        return None, r.returncode          # hung: killed by the OS-level timeout
    out = re.sub(r"\x1b\[[0-9;]*m", "", r.stdout + r.stderr)
    m = re.search(r"Failing Tests\s+(\d+)", out)
    return (int(m.group(1)) if m else 0), r.returncode

if git_dirty():
    print("ABORT: mutation copy is not clean:\n" + git_dirty()); sys.exit(2)

for idx, (name, path, old, new) in enumerate(MUTANTS):
    if not (LO <= idx < HI):
        continue
    full = f"{ROOT}/{path}"
    src = open(full).read()
    if old not in src:
        print(f"SKIP (pattern not found): {name}", flush=True); continue
    open(full, "w").write(src.replace(old, new, 1))
    try:
        failing, code = run_suite()
    finally:
        open(full, "w").write(src)           # always restore
    if failing is None:
        status, detail = "KILLED", "hung (killed after 55s)"
    elif failing > 0 or code != 0:
        status, detail = "KILLED", f"{failing} failing tests"
    else:
        status, detail = "SURVIVED", "all tests passed"
    line = f"{status:8} {detail:26} {name}"
    print(line, flush=True)
print("done; tree clean:", not git_dirty(), flush=True)
