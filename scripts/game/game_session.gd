class_name GameSession
extends Node
## One play session: the current mission, the program being built, the run, the
## kind feedback and the hints. It joins the game's tested classes together and
## holds NO rules of its own; screens listen to its signals and call its methods.
##
## A new SimDriver (and so a new simulation) is made for every mission, so
## nothing from the last mission can leak into the next.

signal mission_opened(mission_id: String)
signal program_edited()
signal edit_refused(text: String)
signal run_started()
signal run_finished(report: RunReport)
signal run_reset()
signal hint_given(hint: Hint, text: String)
signal pulse_changed(pulsing: bool)

var _campaign: Campaign = null
var _text: Translations = null
var _mission: MissionDefinition = null
var _editor: ProgramEditor = null
var _tracker: HintTracker = null
var _driver: SimDriver = null
var _program_run: Program = null
var _last_report: RunReport = null
var _best: Dictionary = {}
## What is remembered. Without a store (tests, tools) it lives only in memory.
var _save: SaveData = SaveData.new()
var _store: SaveStore = null
var _load_status: int = SaveStore.Status.NEW
var _save_failed: bool = false


## `campaign` and `text` are injected so tests can use small fixtures; use
## [method create_default] in the game.
func setup(campaign: Campaign, text: Translations) -> void:
	_campaign = campaign
	_text = text


## Loads the shipped campaign and English text. Returns null (with the reason
## pushed as an error) when either fails to load.
static func create_default() -> GameSession:
	var loaded: Campaign.LoadResult = Campaign.load_default()
	if not loaded.is_ok():
		push_error("GameSession: campaign failed to load: %s" % ", ".join(loaded.errors))
		return null
	var text: Translations.LoadResult = Translations.load_file("res://data/translations/en.json")
	if not text.is_ok():
		push_error("GameSession: text table failed to load")
		return null
	var session := GameSession.new()
	session.setup(loaded.campaign, text.table)
	return session


# ----------------------------------------------------------------------- saving --

## Loads what was remembered and keeps it up to date from now on.
func attach_store(store: SaveStore) -> void:
	_store = store
	var loaded: SaveStore.Loaded = store.load_data()
	_save = loaded.data
	_load_status = loaded.status
	_best = _save.stars.duplicate()


func get_load_status() -> int:
	return _load_status


func has_save_failed() -> bool:
	return _save_failed


func get_last_mission_id() -> String:
	if _campaign.has_mission(_save.last_mission):
		return _save.last_mission
	return get_mission_ids()[0]


func get_setting(key: String) -> bool:
	return _save.settings[key]


func set_setting(key: String, value: bool) -> void:
	_save.settings[key] = value
	_persist()


func get_paint() -> int:
	return _save.paint


## Only a paint whose stars have been earned can be chosen.
func set_paint(index: int) -> bool:
	if not Progress.paint_unlocked(self, index):
		return false
	_save.paint = index
	_persist()
	return true


## Erases stars and programs and goes back to the first mission.
func reset_progress() -> void:
	_save.clear_progress()
	_best.clear()
	open_mission(get_mission_ids()[0])  # opening a mission writes the file


func _persist() -> void:
	if _store != null:
		_save_failed = not _store.write(_save)


# --------------------------------------------------------------------- missions --

func get_campaign() -> Campaign:
	return _campaign


func get_text() -> Translations:
	return _text


func get_mission() -> MissionDefinition:
	return _mission


func get_mission_ids() -> Array[String]:
	return _campaign.all_mission_ids()


## Opens a mission with the program last built for it. Returns false for an unknown id.
func open_mission(mission_id: String) -> bool:
	if _campaign == null or not _campaign.has_mission(mission_id):
		return false
	_save.last_mission = mission_id
	return _open(_campaign.get_mission(mission_id))


## The child's own map. It earns no stars and does not move the campaign place.
func open_free_yard(definition: MissionDefinition) -> bool:
	return definition != null and definition.id == FreeYard.ID and _open(definition)


func get_yard() -> Dictionary:
	return _save.yard


func set_yard(value: Dictionary) -> void:
	_save.yard = value
	_persist()


func _open(definition: MissionDefinition) -> bool:
	_mission = definition
	var mission_id: String = definition.id
	_editor = ProgramEditor.new(_mission.rules)
	if _save.programs.has(mission_id):
		_editor.load_from_dict(_save.programs[mission_id])  # refused if it breaks the rules
	_persist()
	_editor.program_changed.connect(_on_program_changed)
	_tracker = HintTracker.new()
	_tracker.changed.connect(_on_tracker_changed)
	_last_report = null
	_program_run = null
	if _driver != null:
		remove_child(_driver)
		_driver.queue_free()
	_driver = SimDriver.new()
	add_child(_driver)
	_driver.run_finished.connect(_on_driver_finished)
	if _save.settings["fast"]:
		_driver.set_speed(SimDriver.SPEED_2X)
	mission_opened.emit(mission_id)
	return true


func open_next_mission() -> bool:
	if _mission == null:
		return false
	var next_id: String = _campaign.next_mission_id(_mission.id)
	return not next_id.is_empty() and open_mission(next_id)


func has_next_mission() -> bool:
	return _mission != null and not _campaign.next_mission_id(_mission.id).is_empty()


func get_mission_number() -> int:
	return _campaign.get_mission_number(_mission.id) if _mission != null else 0


## Best stars earned so far this session, as a bit mask (see MissionScore).
func get_best_mask(mission_id: String) -> int:
	return int(_best.get(mission_id, 0))


func get_best_stars(mission_id: String) -> int:
	return MissionScore.star_count(get_best_mask(mission_id))


# ---------------------------------------------------------------------- editing --

func get_editor() -> ProgramEditor:
	return _editor


func get_driver() -> SimDriver:
	return _driver


func get_kernel() -> SimKernel:
	return _driver.get_kernel() if _driver != null else null


func is_running() -> bool:
	return _driver != null and _driver.is_running()


func tap_add(block_type: String) -> EditResult:
	return _edit(_editor.tap_add(block_type) if _can_edit() else EditResult.success(false))


func add_block(block_type: String, parent_id: String, index: int) -> EditResult:
	return _edit(_editor.add_block(block_type, parent_id, index) if _can_edit() else EditResult.success(false))


func move_block(block_id: String, parent_id: String, index: int) -> EditResult:
	return _edit(_editor.move_block(block_id, parent_id, index) if _can_edit() else EditResult.success(false))


func delete_selected() -> EditResult:
	return _edit(_editor.delete_selected() if _can_edit() else EditResult.success(false))


func remove_block(block_id: String) -> EditResult:
	return _edit(_editor.remove_block(block_id) if _can_edit() else EditResult.success(false))


func undo() -> EditResult:
	return _edit(_editor.undo() if _can_edit() else EditResult.success(false))


func redo() -> EditResult:
	return _edit(_editor.redo() if _can_edit() else EditResult.success(false))


func clear_program() -> EditResult:
	return _edit(_editor.clear() if _can_edit() else EditResult.success(false))


func change_repeat_count(block_id: String, delta: int) -> EditResult:
	return _edit(_editor.change_repeat_count(block_id, delta) if _can_edit() else EditResult.success(false))


func select_block(block_id: String) -> EditResult:
	return _editor.select_block(block_id) if _can_edit() else EditResult.success(false)


func select_destination(repeat_id: String) -> EditResult:
	return _editor.select_destination(repeat_id) if _can_edit() else EditResult.success(false)


func select_top_level() -> void:
	if _can_edit():
		_editor.select_top_level()


# -------------------------------------------------------------------------- run --

## Presses Run. A program the mission refuses is reported (kindly) and never
## runs. Otherwise the run starts and [signal run_finished] follows when it ends.
func run() -> void:
	if _mission == null or is_running():
		return
	var program: Program = _editor.get_program()
	if not _driver.load_run(_mission.grid, _mission.start_heading, program, _mission.rules):
		var refused: MissionScore = MissionPlay.score_rejected(_mission, program, _driver.get_runner().get_report())
		_publish(_build_report(refused, program, true), program)
		return
	_program_run = program
	_driver.start()
	run_started.emit()


## Puts Pip back on the start tile and clears the last result.
func reset_run() -> void:
	if _driver != null:
		_driver.reset()
	_last_report = null
	run_reset.emit()


func get_last_report() -> RunReport:
	return _last_report


func set_speed(multiplier: int) -> bool:
	if _driver == null or not _driver.set_speed(multiplier):
		return false
	set_setting("fast", multiplier == SimDriver.SPEED_2X)
	return true


func get_speed() -> int:
	return _driver.get_speed() if _driver != null else SimDriver.SPEED_1X


# ------------------------------------------------------------------------ hints --

func get_tracker() -> HintTracker:
	return _tracker


## The child tapped the hint button.
func request_hint() -> Hint:
	var hint: Hint = _tracker.request_hint(_mission, _editor.get_program())
	hint_given.emit(hint, hint.render(_text))
	return hint


func should_pulse() -> bool:
	return _tracker != null and _tracker.should_pulse()


# ------------------------------------------------------------------------- text --

## Mission texts from the table, empty when missing.
func mission_text(part: String) -> String:
	return _text.text("mission.%s.%s" % [_mission.id, part]) if _mission != null else ""


func block_name(block_type: String) -> String:
	return _text.text("block.%s" % block_type)


func star_lines_for(score: MissionScore) -> Array[Dictionary]:
	return StarSummary.lines(score, _mission, _text)


# -------------------------------------------------------------------- internals --

func _can_edit() -> bool:
	return _editor != null and not is_running()


func _edit(result: EditResult) -> EditResult:
	if not result.ok:
		edit_refused.emit(EditFeedback.render(result, _mission.rules, _text))
	return result


func _on_program_changed(_kind: int, _block_id: String) -> void:
	var program: Program = _editor.get_program()
	if program.blocks.is_empty():
		_save.programs.erase(_mission.id)
	else:
		_save.programs[_mission.id] = program.to_dict()
	_persist()
	# Editing after a run puts Pip back at the start and clears the old result.
	if _driver != null and (_last_report != null or _driver.get_runner().is_loaded()):
		_driver.reset()
		_last_report = null
	program_edited.emit()


func _on_driver_finished(_outcome: int) -> void:
	var program: Program = _program_run if _program_run != null else _editor.get_program()
	var score: MissionScore = MissionPlay.score_run(_mission, program, _driver.get_runner())
	_publish(_build_report(score, program, false), program)


func _build_report(score: MissionScore, program: Program, refused: bool) -> RunReport:
	var report := RunReport.new()
	report.score = score
	report.refused = refused
	report.message = RunFeedback.describe(_mission, program, score)
	report.lines = RunFeedback.render(report.message, _text)
	report.star_lines = StarSummary.lines(score, _mission, _text)
	report.highlight_block_id = report.message.highlight_block_id
	report.suggested_block_type = report.message.suggested_block_type
	return report


func _publish(report: RunReport, program: Program) -> void:
	_last_report = report
	if not report.refused:
		_best[_mission.id] = MissionScore.merge(get_best_mask(_mission.id), report.score.earned_mask())
		if _best[_mission.id] > 0 and _campaign.has_mission(_mission.id):
			_save.stars[_mission.id] = _best[_mission.id]
			_persist()
	_tracker.record_run(report.score, program)
	run_finished.emit(report)


func _on_tracker_changed() -> void:
	pulse_changed.emit(_tracker.should_pulse())
