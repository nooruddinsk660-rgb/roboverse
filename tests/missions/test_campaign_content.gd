extends GutTest
## The REAL campaign: PRD numbers, design properties proved by the solver,
## hand-derived wrong-program verdicts, and the child-facing text.

const MF = preload("res://tests/support/mission_fixtures.gd")

const M1: String = "w1_m1_wake_up_pip"
const M2: String = "w1_m2_turn_at_the_sign"
const M3: String = "w1_m3_follow_the_route"
const M4: String = "w1_m4_repeat_the_steps"
const M5: String = "w1_m5_workshop_delivery"
const ORDER: Array[String] = [M1, M2, M3, M4, M5]
## Missions added after the PRD's five (proved in test_more_missions.gd).
const LATER: Array[String] = ["w1_m6_round_the_shed", "w1_m7_left_lane", "w1_m8_crate_maze", "w1_m9_long_hall",
		"w1_m10_square_patrol", "w1_m11_big_stairs", "w1_m12_zigzag_dock", "w1_m13_two_halls",
		"w1_m14_stairs_and_hall", "w1_m15_grand_delivery"]

## The Mission 4 baseline exactly as written in the PRD (section 7).
const PRD_MISSION_FOUR: String = """{
  "schema_version": 1,
  "id": "w1_m4_repeat_the_steps",
  "world": 1,
  "layout": [
    "S.####",
    "#..###",
    "##*.##",
    "###..#",
    "####G#"
  ],
  "start_heading": "E",
  "allowed_blocks": [
    "forward",
    "turn_left",
    "turn_right",
    "repeat"
  ],
  "repeat": {
    "min": 2,
    "max": 9,
    "allow_nesting": false
  },
  "block_count_policy": "all_nodes",
  "bonus_policy": "collect_on_entry",
  "max_blocks": 8,
  "par_blocks": 5,
  "reference": [
    {
      "id": "reference_repeat",
      "t": "repeat",
      "n": 4,
      "body": [
        {
          "id": "reference_forward_1",
          "t": "forward"
        },
        {
          "id": "reference_right",
          "t": "turn_right"
        },
        {
          "id": "reference_forward_2",
          "t": "forward"
        },
        {
          "id": "reference_left",
          "t": "turn_left"
        }
      ]
    }
  ]
}"""

var _campaign: Campaign = null


func before_all() -> void:
	_campaign = MF.real_campaign()
	assert_not_null(_campaign, "the real campaign loads")


func _mission(id: String) -> MissionDefinition:
	return _campaign.get_mission(id)


func _play(id: String, text: String) -> MissionScore:
	var mission: MissionDefinition = _mission(id)
	return MissionPlay.evaluate(mission, MF.program_for(mission, text))


# --------------------------------------------------------------------- structure --

func test_the_campaign_has_the_three_worlds_of_the_prd() -> void:
	var worlds: Array[Campaign.World] = _campaign.get_worlds()
	assert_eq(worlds.size(), 3)
	assert_eq(worlds[0].id, "w1_workshop_yard")
	assert_eq(worlds[0].number, 1)
	assert_true(worlds[0].is_playable())
	assert_eq(worlds[1].id, "w2_sensor_garden")
	assert_eq(worlds[2].id, "w3_harbour_helpers")
	for world: Campaign.World in [worlds[1], worlds[2]]:
		assert_false(world.is_playable(), "%s is informational only" % world.id)
		assert_true(world.mission_ids.is_empty(), "%s holds no fake missions" % world.id)


func test_world_one_starts_with_the_five_missions_in_prd_order() -> void:
	var all: Array[String] = []
	all.append_array(ORDER)
	all.append_array(LATER)
	assert_eq(_campaign.get_world_mission_ids(1), all)
	assert_eq(_campaign.all_mission_ids(), all)
	assert_eq(_campaign.get_first_mission_id(), M1)
	for i: int in all.size():
		assert_eq(_campaign.get_mission_number(all[i]), i + 1)
		assert_eq(_campaign.next_mission_id(all[i]), all[i + 1] if i + 1 < all.size() else "")


func test_prd_limits_for_every_mission() -> void:
	# [id, par, max, allowed blocks]
	var table: Array = [
		[M1, 3, 6, ["forward"]],
		[M2, 5, 8, ["forward", "turn_left", "turn_right"]],
		[M3, 9, 12, ["forward", "turn_left", "turn_right"]],
		[M4, 5, 8, ["forward", "turn_left", "turn_right", "repeat"]],
		[M5, 8, 12, ["forward", "turn_left", "turn_right", "repeat"]],
	]
	for row: Array in table:
		var mission: MissionDefinition = _mission(row[0])
		assert_eq(mission.par_blocks, row[1], "%s par" % row[0])
		assert_eq(mission.max_blocks(), row[2], "%s max" % row[0])
		assert_eq(mission.rules.allowed_blocks, row[3] as Array[String], "%s blocks" % row[0])
		assert_eq(mission.world, 1)
		assert_eq(mission.rules.count_policy, "all_nodes")
		assert_eq(mission.bonus_policy, "collect_on_entry")


func test_repeat_is_only_available_from_mission_four() -> void:
	for id: String in [M1, M2, M3]:
		assert_false(_mission(id).allows_repeat(), id)
	for id: String in [M4, M5]:
		assert_true(_mission(id).allows_repeat(), id)
		assert_eq(_mission(id).rules.repeat_min, 2)
		assert_eq(_mission(id).rules.repeat_max, 9)


func test_each_mission_teaches_its_own_concept() -> void:
	var expected: Dictionary = {M1: "motors", M2: "direction", M3: "sequence", M4: "loops", M5: "delivery"}
	for id: String in expected:
		assert_eq(_campaign.get_mission_meta(id).concept, expected[id], id)


func test_only_mission_one_has_the_guided_tutorial_and_only_five_the_package() -> void:
	for id: String in ORDER:
		assert_eq(_campaign.get_mission_meta(id).guided_tutorial, id == M1, id)
		assert_eq(_campaign.get_mission_meta(id).package_attached, id == M5, id)


# ------------------------------------------------ Mission 4 is exactly the PRD baseline --

func test_mission_four_file_is_exactly_the_prd_baseline() -> void:
	var on_disk: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/w1_m4_repeat_the_steps.json"))
	var from_prd: Variant = JSON.parse_string(PRD_MISSION_FOUR)
	assert_typeof(on_disk, TYPE_DICTIONARY)
	assert_eq(JSON.stringify(on_disk, "", true), JSON.stringify(from_prd, "", true), "not one field of the PRD's reference map has changed")


# --------------------------------------------------------- the maps and references --

func test_every_mission_validates_and_its_reference_earns_three_stars() -> void:
	for id: String in ORDER:
		var mission: MissionDefinition = _mission(id)
		var report: MissionReport = MissionValidator.validate(mission)
		assert_true(report.is_valid(), "%s: %s" % [id, ", ".join(report.describe_all())])
		var score: MissionScore = MissionPlay.evaluate(mission, mission.reference)
		assert_eq(score.earned_mask(), MissionScore.ALL_STARS, id)
		assert_eq(score.block_count, mission.par_blocks, "%s: the reference sits exactly at par" % id)


func test_reference_runs_end_exactly_where_hand_calculation_says() -> void:
	# [id, final tile, final heading, primitive commands, ticks]: worked out by hand from each map.
	var table: Array = [
		[M1, Vector2i(4, 1), Heading.EAST, 3, 90],
		[M2, Vector2i(3, 3), Heading.EAST, 5, 150],
		[M3, Vector2i(4, 2), Heading.NORTH, 9, 270],
		[M4, Vector2i(4, 4), Heading.EAST, 16, 480],
		[M5, Vector2i(9, 4), Heading.EAST, 13, 390],
	]
	for row: Array in table:
		var mission: MissionDefinition = _mission(row[0])
		var score: MissionScore = MissionPlay.evaluate(mission, mission.reference)
		assert_eq(score.final_position, row[1], "%s final tile" % row[0])
		assert_eq(score.final_heading, row[2], "%s final heading" % row[0])
		assert_eq(score.primitive_count, row[3], "%s commands" % row[0])
		assert_eq(score.ticks, row[4], "%s ticks" % row[0])
		assert_true(score.bonus_collected, "%s collects the bolt" % row[0])


func test_all_five_maps_are_distinct_and_within_limits() -> void:
	var seen: Dictionary = {}
	for id: String in ORDER:
		var mission: MissionDefinition = _mission(id)
		var key: String = "\n".join(mission.layout_rows())
		assert_false(seen.has(key), "%s repeats the map of %s" % [id, seen.get(key, "")])
		seen[key] = id
		assert_lte(mission.grid.get_width(), SimConst.MAX_GRID_DIMENSION)
		assert_lte(mission.grid.get_height(), SimConst.MAX_GRID_DIMENSION)
		assert_true(mission.grid.has_bonus(), "%s has a bonus bolt" % id)
		assert_true(mission.grid.is_goal_reachable(), id)
		assert_true(mission.grid.is_bonus_reachable(), id)
	assert_eq(seen.size(), 5)


func test_the_bonus_bolt_is_on_the_route_in_every_mission() -> void:
	# Collecting the bolt costs nothing extra, so three stars never need a detour.
	for id: String in ORDER:
		var mission: MissionDefinition = _mission(id)
		var without: int = RouteFinder.shortest_length(mission.grid, mission.start_heading, false)
		var with_bolt: int = RouteFinder.shortest_length(mission.grid, mission.start_heading, true)
		assert_gt(without, 0, id)
		assert_eq(with_bolt, without, id)


# --------------------------------------------------- design properties (the solver) --

func test_missions_one_to_three_are_solvable_in_exactly_par_without_loops() -> void:
	var expected: Dictionary = {M1: 3, M2: 5, M3: 9}
	for id: String in expected:
		var mission: MissionDefinition = _mission(id)
		var shortest: int = RouteFinder.shortest_length(mission.grid, mission.start_heading, true)
		assert_eq(shortest, expected[id], "%s: the shortest possible program" % id)
		assert_eq(shortest, mission.par_blocks, "%s: par is the true optimum, so the par star rewards an efficient route" % id)
		assert_lte(shortest, mission.max_blocks(), "%s is solvable inside its block limit" % id)


func test_missions_four_and_five_cannot_be_solved_flat_within_the_limit() -> void:
	# This is what makes Repeat necessary rather than optional.
	var expected: Dictionary = {M4: 15, M5: 13}
	for id: String in expected:
		var mission: MissionDefinition = _mission(id)
		var flat: int = RouteFinder.shortest_length(mission.grid, mission.start_heading, true)
		assert_eq(flat, expected[id], "%s: shortest flat program" % id)
		assert_gt(flat, mission.max_blocks(), "%s: it does not fit the block limit, so a loop is required" % id)


func test_mission_two_needs_both_turn_directions() -> void:
	var mission: MissionDefinition = _mission(M2)
	var path: Array[int] = RouteFinder.shortest(mission.grid, mission.start_heading, true)
	assert_true(path.has(SimCommand.Type.TURN_LEFT), "a left turn is required")
	assert_true(path.has(SimCommand.Type.TURN_RIGHT), "and a right turn")


func test_mission_three_has_a_real_zig_zag() -> void:
	var mission: MissionDefinition = _mission(M3)
	var path: Array[int] = RouteFinder.shortest(mission.grid, mission.start_heading, true)
	var turns: int = 0
	for command: int in path:
		if command != SimCommand.Type.FORWARD:
			turns += 1
	assert_gte(turns, 3, "multiple turns")
	assert_true(path.has(SimCommand.Type.TURN_LEFT) and path.has(SimCommand.Type.TURN_RIGHT))


func test_mission_three_has_exactly_one_route() -> void:
	# A corridor with no shortcuts: removing the reference's route leaves nothing to walk on.
	var mission: MissionDefinition = _mission(M3)
	var walkable: int = 0
	for y: int in mission.grid.get_height():
		for x: int in mission.grid.get_width():
			if mission.grid.is_walkable(x, y):
				walkable += 1
	assert_eq(walkable, 7, "7 tiles: start, 6 steps; every one is on the path")


## The map's walkable shape with start, goal and bolt ignored, as one string.
func _shape_key(rows: Array) -> String:
	var out: Array[String] = []
	for row: String in rows:
		out.append(row.replace("S", ".").replace("G", ".").replace("*", "."))
	return "\n".join(out)


## A map rotated 90 degrees clockwise.
func _rotate(rows: Array) -> Array:
	var height: int = rows.size()
	var width: int = (rows[0] as String).length()
	var out: Array = []
	for x: int in width:
		var line: String = ""
		for y: int in range(height - 1, -1, -1):
			line += (rows[y] as String)[x]
		out.append(line)
	return out


func _mirror(rows: Array) -> Array:
	var out: Array = []
	for row: String in rows:
		out.append(row.reverse())
	return out


## The same shape under every rotation and reflection collapses to one canonical string.
func _canonical_shape(rows: Array) -> String:
	var best: String = ""
	var current: Array = rows
	for _turn: int in 4:
		for variant: Array in [current, _mirror(current)]:
			var key: String = _shape_key(variant)
			if best == "" or key < best:
				best = key
		current = _rotate(current)
	return best


func test_no_map_is_a_rotated_or_mirrored_copy_of_another() -> void:
	var seen: Dictionary = {}
	for id: String in ORDER:
		var key: String = _canonical_shape(Array(_mission(id).layout_rows()))
		assert_false(seen.has(key), "%s is the same shape as %s (possibly turned or flipped)" % [id, seen.get(key, "")])
		seen[key] = id
	assert_eq(seen.size(), 5)


func test_the_shape_check_really_sees_turned_and_flipped_copies() -> void:
	# Guard against a vacuous distinctness test: a rotated or mirrored map must collapse to the same shape.
	var rows: Array = Array(_mission(M3).layout_rows())
	assert_eq(_canonical_shape(_rotate(rows)), _canonical_shape(rows))
	assert_eq(_canonical_shape(_mirror(rows)), _canonical_shape(rows))
	assert_eq(_canonical_shape(_rotate(_rotate(_mirror(rows)))), _canonical_shape(rows))
	assert_ne(_canonical_shape(Array(_mission(M2).layout_rows())), _canonical_shape(rows))


# ------------------------------------------------------- wrong programs, by hand --
# Block ids from ProgramText are b1, b2, ... in document order (a Repeat takes its number first).

func test_mission_one_wrong_programs() -> void:
	var short: MissionScore = _play(M1, "FF")
	assert_eq(short.outcome, SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(short.final_position, Vector2i(3, 1))
	assert_eq(short.stars(), 0)
	var long: MissionScore = _play(M1, "FFFF")
	assert_eq(long.outcome, SimOutcome.Result.BUMP, "the fourth forward hits the wall")
	assert_eq(long.final_position, Vector2i(4, 1), "Pip stays on the goal tile it bumped from")
	assert_eq(long.stars(), 0, "reaching the goal and then bumping is not a completed mission")
	var forbidden: MissionScore = _play(M1, "R")
	assert_true(forbidden.rejected)
	assert_true(forbidden.report.has_code(ProgramIssue.Code.BLOCK_NOT_ALLOWED))
	var too_long: MissionScore = _play(M1, "FFFFFFF")
	assert_true(too_long.rejected)
	assert_true(too_long.report.has_code(ProgramIssue.Code.TOO_MANY_BLOCKS))


func test_mission_one_extra_blocks_within_the_limit_cannot_win_after_overshooting() -> void:
	var six: MissionScore = _play(M1, "FFFFFF")
	assert_eq(six.outcome, SimOutcome.Result.BUMP)
	assert_eq(six.stars(), 0)


func test_mission_two_wrong_programs() -> void:
	var stops_on_the_bolt: MissionScore = _play(M2, "FRF")
	assert_eq(stops_on_the_bolt.outcome, SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(stops_on_the_bolt.final_position, Vector2i(2, 3))
	assert_true(stops_on_the_bolt.bonus_collected)
	var straight: MissionScore = _play(M2, "FF")
	assert_eq(straight.outcome, SimOutcome.Result.BUMP, "(3,2) is a wall")
	var wrong_way: MissionScore = _play(M2, "FLFF")
	assert_eq(wrong_way.outcome, SimOutcome.Result.BUMP, "left at the sign leads into the dead end")
	var swapped: MissionScore = _play(M2, "FRFRF")
	assert_eq(swapped.outcome, SimOutcome.Result.BUMP, "a second right turn faces the wall")


func test_mission_two_extra_blocks_cost_only_the_par_star() -> void:
	var score: MissionScore = _play(M2, "FRFLFRL")  # the reference plus a right and a left at the end
	assert_true(score.is_complete())
	assert_eq(score.block_count, 7)
	assert_eq(score.earned_mask(), MissionScore.STAR_GOAL | MissionScore.STAR_BONUS)


func test_mission_three_wrong_programs() -> void:
	var early_turn: MissionScore = _play(M3, "FLF")
	assert_eq(early_turn.outcome, SimOutcome.Result.BUMP, "left at the first corner faces the wall")
	var short: MissionScore = _play(M3, "FRFFLFF")
	assert_eq(short.outcome, SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(short.final_position, Vector2i(4, 3))
	assert_true(short.bonus_collected)
	var wrong_last_turn: MissionScore = _play(M3, "FRFFLFFRF")
	assert_eq(wrong_last_turn.outcome, SimOutcome.Result.BUMP)
	var padded: MissionScore = _play(M3, "FRFFLFFLFRL")  # the reference plus two harmless turns
	assert_eq(padded.earned_mask(), MissionScore.STAR_GOAL | MissionScore.STAR_BONUS)


func test_mission_five_wrong_programs() -> void:
	var too_far: MissionScore = _play(M5, "5[F]")
	assert_eq(too_far.outcome, SimOutcome.Result.BUMP)
	assert_eq(too_far.final_position, Vector2i(5, 1))
	var short_last_loop: MissionScore = _play(M5, "4[F]R3[F]L3[F]")
	assert_eq(short_last_loop.outcome, SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(short_last_loop.final_position, Vector2i(8, 4))
	assert_true(short_last_loop.bonus_collected)
	var into_the_dead_end: MissionScore = _play(M5, "FFRFFF")
	assert_eq(into_the_dead_end.outcome, SimOutcome.Result.BUMP, "the decoy branch at (3,1) goes nowhere")
	assert_eq(into_the_dead_end.final_position, Vector2i(3, 3))


func test_mission_five_partial_loops_still_win_but_not_efficiently() -> void:
	# 4[F] R FFF L FFFF = 11 blocks: a valid win, but well over par (8).
	var score: MissionScore = _play(M5, "4[F]RFFFLFFFF")
	assert_true(score.is_complete())
	assert_eq(score.block_count, 11)
	assert_eq(score.earned_mask(), MissionScore.STAR_GOAL | MissionScore.STAR_BONUS)


func test_mission_five_cannot_be_written_without_loops() -> void:
	var flat: MissionScore = _play(M5, "FFFFRFFFLFFFF")  # 13 blocks against a limit of 12
	assert_true(flat.rejected)
	assert_true(flat.report.has_code(ProgramIssue.Code.TOO_MANY_BLOCKS))


# --------------------------------------------------------------------------- text --

func _translations() -> Translations:
	var result: Translations.LoadResult = Translations.load_file("res://data/translations/en.json")
	assert_true(result.is_ok(), ", ".join(result.errors))
	return result.table


func test_every_mission_has_all_its_text() -> void:
	var table: Translations = _translations()
	for id: String in ORDER:
		for field: String in Translations.MISSION_FIELDS:
			var text: String = table.mission_text(id, field)
			assert_ne(text.strip_edges(), "", "%s.%s is missing or empty" % [id, field])
			assert_eq(text, text.strip_edges(), "%s.%s has stray spaces" % [id, field])


func test_text_is_short_enough_for_a_child() -> void:
	var table: Translations = _translations()
	var limits: Dictionary = {"name": 28, "story_1": 60, "story_2": 60, "task": 60, "target": 40, "concept": 20, "reflection": 70}
	for id: String in ORDER:
		for field: String in limits:
			var text: String = table.mission_text(id, field)
			assert_lte(text.length(), limits[field], "%s.%s is %d characters: '%s'" % [id, field, text.length(), text])


func test_text_is_plain_and_finished() -> void:
	var table: Translations = _translations()
	# Check the text as the child sees it: placeholders replaced by typical short values.
	var sample: Dictionary = {"instruction": 12, "block": "Move Forward", "pass": 5, "total": 9,
			"suggested": "Turn Right", "par": 10, "min": 2, "max": 9, "limit": 64, "a": 12, "b": 8}
	for key: Variant in table.keys():
		var text: String = table.format(key, sample)
		for banned: String in ["todo", "tbd", "lorem", "xxx", "placeholder", "fixme"]:
			assert_false(text.to_lower().contains(banned), "%s contains '%s'" % [key, banned])
		for word: String in text.split(" ", false):
			assert_lte(word.length(), 12, "%s has a very long word '%s'" % [key, word])
	for id: String in ORDER:
		for field: String in ["story_1", "story_2", "task", "target", "reflection"]:
			var text: String = table.mission_text(id, field)
			assert_true(text.ends_with(".") or text.ends_with("!"), "%s.%s should be a finished sentence: '%s'" % [id, field, text])


func test_the_story_is_two_lines() -> void:
	var table: Translations = _translations()
	for id: String in ORDER:
		assert_ne(table.mission_text(id, "story_1"), table.mission_text(id, "story_2"), id)
		assert_false(table.mission_text(id, "story_1").contains("\n"))
		assert_false(table.mission_text(id, "story_2").contains("\n"))


func test_the_prd_reflection_example_is_used_for_mission_one() -> void:
	assert_eq(_translations().mission_text(M1, "reflection"), "Motors turn the wheels and help Pip move.")


func test_concept_names_match_the_campaign_concepts() -> void:
	var table: Translations = _translations()
	var names: Dictionary = {"motors": "Motors", "direction": "Direction", "sequence": "Sequences", "loops": "Loops", "delivery": "Delivery"}
	for id: String in ORDER:
		var concept: String = _campaign.get_mission_meta(id).concept
		assert_eq(table.mission_text(id, "concept"), names[concept], id)


func test_every_world_has_a_name_and_coming_soon_is_defined() -> void:
	var table: Translations = _translations()
	assert_eq(table.text(Translations.world_key("w1_workshop_yard")), "Workshop Yard")
	assert_eq(table.text(Translations.world_key("w2_sensor_garden")), "Sensor Garden")
	assert_eq(table.text(Translations.world_key("w3_harbour_helpers")), "Harbour Helpers")
	assert_ne(table.text("ui.coming_soon"), "")


func test_mission_names_match_the_prd() -> void:
	var table: Translations = _translations()
	assert_eq(table.mission_text(M1, "name"), "Wake Up, Pip")
	assert_eq(table.mission_text(M2, "name"), "Turn at the Sign")
	assert_eq(table.mission_text(M3, "name"), "Follow the Route")
	assert_eq(table.mission_text(M4, "name"), "Repeat the Steps")
	assert_eq(table.mission_text(M5, "name"), "Workshop Delivery")


func test_there_is_no_text_for_things_that_do_not_exist() -> void:
	var table: Translations = _translations()
	var known_fields: Array[String] = Translations.MISSION_FIELDS
	for key: Variant in table.keys():
		var parts: PackedStringArray = (key as String).split(".")
		if parts[0] == "mission":
			assert_eq(parts.size(), 3, key)
			assert_true(ORDER.has(parts[1]) or LATER.has(parts[1]) or parts[1] == FreeYard.ID, "%s belongs to no mission" % key)
			assert_true(known_fields.has(parts[2]), "%s is not a known field" % key)
		elif parts[0] == "world":
			var world_ids: Array[String] = []
			for world: Campaign.World in _campaign.get_worlds():
				world_ids.append(world.id)
			assert_true(world_ids.has(parts[1]), "%s belongs to no world" % key)
