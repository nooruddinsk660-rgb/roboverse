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
