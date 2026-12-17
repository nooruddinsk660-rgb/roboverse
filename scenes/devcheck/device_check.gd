extends Control
## BUILD CHECK SCREEN. The first thing the debug APK shows on a phone.
##
## It proves, on the device itself, that the game data was packed into the build
## and that the real logic runs there: the campaign loads and validates, every
## mission's reference solution earns all three stars, and a sample failed run
## produces the kind feedback and both hint levels. It is a diagnostic, not the
## product UI; later milestones replace it with the real start screen.
##
## Nothing here decides anything: it only calls the game's own classes and prints
## what they return.

const DEMO_SCENE: String = "res://scenes/spike/m0_spike.tscn"
const TEXT_PATH: String = "res://data/translations/en.json"
const FONT_SIZE: int = 26

var _report: Label = null


## The report as lines of plain text. Static and UI-free so tests can read it.
static func build_report() -> Array[String]:
	var lines: Array[String] = []
	var failures: int = 0
	lines.append("RoboVerse build check")
	lines.append("Godot %s" % Engine.get_version_info().get("string", "?"))

	var loaded: Campaign.LoadResult = Campaign.load_default()
	if not loaded.is_ok():
		lines.append("Campaign did NOT load:")
		for message: String in loaded.errors:
			lines.append("  " + message)
		lines.append("CHECK FAILED")
		return lines
	var campaign: Campaign = loaded.campaign
	var ids: Array[String] = campaign.all_mission_ids()
	lines.append("Campaign: %d missions loaded" % ids.size())

	for id: String in ids:
		var mission: MissionDefinition = campaign.get_mission(id)
		var score: MissionScore = MissionPlay.evaluate(mission, mission.reference)
		var ok: bool = score.stars() == 3
		if not ok:
			failures += 1
		lines.append("Mission %d: %d of 3 stars with %d blocks%s" % [
			campaign.get_mission_number(id), score.stars(), score.block_count, "" if ok else "  <-- CHECK"])

	var translations: Translations.LoadResult = Translations.load_file(TEXT_PATH)
	if not translations.is_ok():
		lines.append("Text table did NOT load.")
		lines.append("CHECK FAILED")
		return lines
	var text: Translations = translations.table
	lines.append("Text: %d entries" % translations.table.keys().size())

	# A sample failed run on Mission 2: two Move Forward blocks bump into the wall.
	var mission_two: MissionDefinition = campaign.get_mission(ids[1])
	var attempt := Program.new()
	attempt.mission_id = mission_two.id
	attempt.blocks.append(BlockNode.primitive("b1", "forward"))
	attempt.blocks.append(BlockNode.primitive("b2", "forward"))
	var result: MissionScore = MissionPlay.evaluate(mission_two, attempt)
	var feedback: RunFeedback.Lines = RunFeedback.render(RunFeedback.describe(mission_two, attempt, result), text)
	lines.append("Sample run (Mission 2, two Move Forward blocks):")
	lines.append("  " + feedback.what)
	lines.append("  " + feedback.which)
	lines.append("  " + feedback.try_this)
	for level: int in [1, 2]:
		lines.append("  Hint %d: %s" % [level, HintAdvisor.advise(mission_two, attempt, result, attempt, level).render(text)])
	if feedback.what.is_empty() or feedback.try_this.is_empty():
		failures += 1

	lines.append("All checks passed" if failures == 0 else "%d CHECK(S) FAILED" % failures)
	return lines


func _ready() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	_report = Label.new()
	_report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_report.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_report.add_theme_font_size_override("font_size", FONT_SIZE)
	_report.text = "\n".join(build_report())
	scroll.add_child(_report)

	var demo := Button.new()
	demo.text = "Open the Pip demo"
	demo.custom_minimum_size = Vector2(0, 96)
	demo.add_theme_font_size_override("font_size", FONT_SIZE + 4)
	demo.pressed.connect(_on_demo_pressed)
	column.add_child(demo)


func get_report_text() -> String:
	return _report.text if _report != null else ""


func _on_demo_pressed() -> void:
	get_tree().change_scene_to_file(DEMO_SCENE)
