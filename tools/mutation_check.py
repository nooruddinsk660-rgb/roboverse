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
  GODOT=/path/to/godot python3 tools/mutation_check.py /tmp/rv_mut 18 24   # ... and so on up to 52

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
