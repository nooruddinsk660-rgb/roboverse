class_name MissionFixtures
extends RefCounted
## Test helpers for mission tests.

const MISSIONS_DIR: String = "res://data/missions/"


## A small, valid mission to mutate: a corridor "#S*.G#" where three forwards win.
static func base_dict() -> Dictionary:
	return {
		"schema_version": 1,
		"id": "test_mission",
		"world": 1,
		"layout": ["######", "#S*.G#", "######"],
		"start_heading": "E",
		"allowed_blocks": ["forward"],
		"block_count_policy": "all_nodes",
		"bonus_policy": "collect_on_entry",
		"max_blocks": 6,
		"par_blocks": 3,
		"reference": [
			{"id": "ref_1", "t": "forward"},
			{"id": "ref_2", "t": "forward"},
			{"id": "ref_3", "t": "forward"},
		],
	}


## Parses a mission dictionary and returns the definition (null if it is rejected).
static func mission(data: Dictionary) -> MissionDefinition:
	return MissionDefinition.from_dict(data).mission


static func load_json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


static func real_mission_dict(mission_id: String) -> Dictionary:
	return load_json(MISSIONS_DIR + mission_id + ".json")


## The real campaign (fails the calling test run loudly if it does not load).
static func real_campaign() -> Campaign:
	var result: Campaign.LoadResult = Campaign.load_default()
	if not result.is_ok():
		push_error("The real campaign did not load: %s" % ", ".join(result.errors))
		return null
	return result.campaign


## A program for a mission from compact notation (see ProgramText), using the mission's id.
static func program_for(target: MissionDefinition, text: String) -> Program:
	const PT = preload("res://tests/support/program_text.gd")
	return PT.program(text, target.id)
