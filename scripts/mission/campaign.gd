class_name Campaign
extends RefCounted
## The whole game's mission structure: worlds, their missions in order, and
## each mission's gameplay data. Built from data/campaign.json plus one file per
## mission in data/missions/.
##
## Loading is all-or-nothing and strict. A campaign is only returned when every
## mission file parses, passes MissionValidator (including running its reference
## solution through the real simulation), and the campaign as a whole is
## consistent: unique mission ids, one concept per mission, distinct maps, and
## coming-soon worlds that hold no missions.
##
## Progress (stars, unlocks) is NOT stored here; the progression system owns it.

const CAMPAIGN_PATH: String = "res://data/campaign.json"
const MISSIONS_DIR: String = "res://data/missions/"

const STATUS_PLAYABLE: String = "playable"
const STATUS_COMING_SOON: String = "coming_soon"

## The five ideas the campaign teaches, one per mission. They match the journal cards.
const CONCEPTS: Array[String] = ["motors", "direction", "sequence", "loops", "delivery"]

const _CAMPAIGN_KEYS: Array[String] = ["schema_version", "worlds"]
const _WORLD_KEYS: Array[String] = ["id", "number", "status", "missions"]
const _ENTRY_KEYS: Array[String] = ["id", "concept", "guided_tutorial", "package_attached"]


## A world on the map.
class World extends RefCounted:
	var id: String = ""
	var number: int = 0
	var status: String = STATUS_COMING_SOON
	var mission_ids: Array[String] = []

	func is_playable() -> bool:
		return status == STATUS_PLAYABLE


## Campaign-level facts about one mission (kept out of the gameplay file).
class MissionMeta extends RefCounted:
	## One of Campaign.CONCEPTS: the idea this mission teaches.
	var concept: String = ""
	## Show the guided, dismissible first-time tutorial (Mission 1).
	var guided_tutorial: bool = false
	## Pip starts with the package attached (Mission 5). Cosmetic only.
	var package_attached: bool = false


## Result of loading. Check [method is_ok] before using `campaign`.
class LoadResult extends RefCounted:
	var campaign: Campaign = null
	var errors: PackedStringArray = PackedStringArray()

	func is_ok() -> bool:
		return campaign != null and errors.is_empty()


var _worlds: Array[World] = []
var _missions: Dictionary = {}
var _meta: Dictionary = {}


## Loads data/campaign.json and the mission files it lists.
static func load_default() -> LoadResult:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMPAIGN_PATH)) if FileAccess.file_exists(CAMPAIGN_PATH) else null
	var mission_dicts: Dictionary = {}
	if typeof(raw) == TYPE_DICTIONARY and typeof((raw as Dictionary).get("worlds")) == TYPE_ARRAY:
		for world_raw: Variant in (raw as Dictionary)["worlds"]:
			if typeof(world_raw) != TYPE_DICTIONARY or typeof((world_raw as Dictionary).get("missions")) != TYPE_ARRAY:
				continue
			for entry: Variant in (world_raw as Dictionary)["missions"]:
				if typeof(entry) == TYPE_DICTIONARY and typeof((entry as Dictionary).get("id")) == TYPE_STRING:
					var mission_id: String = (entry as Dictionary)["id"]
					var path: String = MISSIONS_DIR + mission_id + ".json"
					if ProgramSchema.is_valid_id(mission_id) and FileAccess.file_exists(path):
						mission_dicts[mission_id] = JSON.parse_string(FileAccess.get_file_as_string(path))
	return from_data(raw, mission_dicts)


## Builds a campaign from already-loaded data: the campaign dictionary and a
## dictionary of mission id -> mission dictionary. Used by tests and tools.
static func from_data(raw: Variant, mission_dicts: Dictionary) -> LoadResult:
	var result := LoadResult.new()
	var errors := PackedStringArray()
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("campaign: the campaign file is missing or is not an object.")
		result.errors = errors
		return result
	var data: Dictionary = raw

	for key: Variant in data.keys():
		if typeof(key) != TYPE_STRING or not _CAMPAIGN_KEYS.has(key):
			errors.append("campaign: unknown field '%s'." % str(key))
	var version: Variant = ProgramSchema.integral(data.get("schema_version"))
	if version == null or int(version) != 1:
		errors.append("campaign: 'schema_version' must be 1.")
	if typeof(data.get("worlds")) != TYPE_ARRAY or (data["worlds"] as Array).is_empty():
		errors.append("campaign: 'worlds' must be a non-empty list.")
		result.errors = errors
		return result

	var campaign := Campaign.new()
	var seen_layouts: Dictionary = {}
	var seen_concepts: Dictionary = {}
	var seen_world_numbers: Dictionary = {}
	var seen_world_ids: Dictionary = {}

	for world_raw: Variant in data["worlds"] as Array:
		campaign._add_world(world_raw, mission_dicts, seen_layouts, seen_concepts, seen_world_numbers, seen_world_ids, errors)

	if errors.is_empty():
		result.campaign = campaign
	result.errors = errors
	return result


func _add_world(world_raw: Variant, mission_dicts: Dictionary, seen_layouts: Dictionary,
		seen_concepts: Dictionary, seen_world_numbers: Dictionary, seen_world_ids: Dictionary,
		errors: PackedStringArray) -> void:
	if typeof(world_raw) != TYPE_DICTIONARY:
		errors.append("campaign: every world must be an object.")
		return
	var data: Dictionary = world_raw
	for key: Variant in data.keys():
		if typeof(key) != TYPE_STRING or not _WORLD_KEYS.has(key):
			errors.append("campaign: unknown world field '%s'." % str(key))

	var world := World.new()
	var id_value: Variant = data.get("id")
	if typeof(id_value) != TYPE_STRING or not ProgramSchema.is_valid_id(id_value):
		errors.append("campaign: a world needs a valid 'id'.")
	elif seen_world_ids.has(id_value):
		errors.append("campaign: world id '%s' is used twice." % id_value)
	else:
		world.id = id_value
		seen_world_ids[id_value] = true

	var number: Variant = ProgramSchema.integral(data.get("number"))
	if number == null or int(number) < 1:
		errors.append("campaign: world '%s' needs a 'number' from 1." % world.id)
	elif seen_world_numbers.has(int(number)):
		errors.append("campaign: world number %d is used twice." % int(number))
	else:
		world.number = number
		seen_world_numbers[int(number)] = true

	var status: Variant = data.get("status")
	if typeof(status) != TYPE_STRING or (status != STATUS_PLAYABLE and status != STATUS_COMING_SOON):
		errors.append("campaign: world '%s' status must be '%s' or '%s'." % [world.id, STATUS_PLAYABLE, STATUS_COMING_SOON])
	else:
		world.status = status

	var entries: Variant = data.get("missions")
	if typeof(entries) != TYPE_ARRAY:
		errors.append("campaign: world '%s' needs a 'missions' list (empty for coming soon)." % world.id)
		_worlds.append(world)
		return
	if world.status == STATUS_COMING_SOON and not (entries as Array).is_empty():
		errors.append("campaign: coming-soon world '%s' must not list missions." % world.id)
	if world.status == STATUS_PLAYABLE and (entries as Array).is_empty():
		errors.append("campaign: playable world '%s' needs at least one mission." % world.id)

	for entry: Variant in entries as Array:
		_add_mission(world, entry, mission_dicts, seen_layouts, seen_concepts, errors)
	_worlds.append(world)


func _add_mission(world: World, entry: Variant, mission_dicts: Dictionary, seen_layouts: Dictionary,
		seen_concepts: Dictionary, errors: PackedStringArray) -> void:
	if typeof(entry) != TYPE_DICTIONARY:
		errors.append("campaign: every mission entry in world '%s' must be an object." % world.id)
		return
	var data: Dictionary = entry
	for key: Variant in data.keys():
		if typeof(key) != TYPE_STRING or not _ENTRY_KEYS.has(key):
			errors.append("campaign: unknown mission entry field '%s'." % str(key))

	var id_value: Variant = data.get("id")
	if typeof(id_value) != TYPE_STRING or not ProgramSchema.is_valid_id(id_value):
		errors.append("campaign: a mission entry in world '%s' needs a valid 'id'." % world.id)
		return
	var mission_id: String = id_value
	if _missions.has(mission_id):
		errors.append("campaign: mission '%s' is listed twice." % mission_id)
		return

	var meta := MissionMeta.new()
	var concept: Variant = data.get("concept")
	if typeof(concept) != TYPE_STRING or not CONCEPTS.has(concept):
		errors.append("campaign: mission '%s' needs a 'concept' from %s." % [mission_id, str(CONCEPTS)])
	elif seen_concepts.has(concept):
		errors.append("campaign: concept '%s' is taught by both '%s' and '%s'." % [concept, seen_concepts[concept], mission_id])
	else:
		meta.concept = concept
		seen_concepts[concept] = mission_id
	for flag: String in ["guided_tutorial", "package_attached"]:
		if data.has(flag) and typeof(data[flag]) != TYPE_BOOL:
			errors.append("campaign: '%s' of mission '%s' must be true or false." % [flag, mission_id])
	# Type first, then value: comparing a non-bool with `== true` raises in GDScript (D25).
	meta.guided_tutorial = typeof(data.get("guided_tutorial")) == TYPE_BOOL and data["guided_tutorial"]
	meta.package_attached = typeof(data.get("package_attached")) == TYPE_BOOL and data["package_attached"]

	if not mission_dicts.has(mission_id):
		errors.append("campaign: the file for mission '%s' is missing or is not valid JSON." % mission_id)
		return
	var parsed: MissionDefinition.ParseResult = MissionDefinition.from_dict(mission_dicts[mission_id])
	if not parsed.is_ok():
		for message: String in parsed.errors:
			errors.append("mission %s: %s" % [mission_id, message])
		return
	var mission: MissionDefinition = parsed.mission
	if mission.id != mission_id:
		errors.append("mission %s: the file says its id is '%s'." % [mission_id, mission.id])
		return
	if mission.world != world.number:
		errors.append("mission %s: it says world %d but is listed in world %d." % [mission_id, mission.world, world.number])
	var report: MissionReport = MissionValidator.validate(mission)
	for line: String in report.describe_all():
		errors.append("mission %s: %s" % [mission_id, line])

	var layout_key: String = "\n".join(mission.layout_rows())
	if seen_layouts.has(layout_key):
		errors.append("mission %s: its map is identical to the map of '%s'; every mission needs its own." % [mission_id, seen_layouts[layout_key]])
	else:
		seen_layouts[layout_key] = mission_id

	_missions[mission_id] = mission
	_meta[mission_id] = meta
	world.mission_ids.append(mission_id)


# ======================================================================= queries ==

## Worlds in file order.
func get_worlds() -> Array[World]:
	return _worlds


## The world with this number, or null.
func get_world(number: int) -> World:
	for world: World in _worlds:
		if world.number == number:
			return world
	return null


## Mission ids of a world in play order. Empty for coming-soon or unknown worlds.
func get_world_mission_ids(world_number: int) -> Array[String]:
	var world: World = get_world(world_number)
	return world.mission_ids.duplicate() if world != null else ([] as Array[String])


func has_mission(mission_id: String) -> bool:
	return _missions.has(mission_id)


func get_mission(mission_id: String) -> MissionDefinition:
	return _missions.get(mission_id)


func get_mission_meta(mission_id: String) -> MissionMeta:
	return _meta.get(mission_id)


## Every mission id in play order, world by world.
func all_mission_ids() -> Array[String]:
	var ids: Array[String] = []
	for world: World in _worlds:
		ids.append_array(world.mission_ids)
	return ids


## The first mission of the first playable world, or empty.
func get_first_mission_id() -> String:
	for world: World in _worlds:
		if world.is_playable() and not world.mission_ids.is_empty():
			return world.mission_ids[0]
	return ""


## 1-based position of a mission within its world, or 0 if unknown.
func get_mission_number(mission_id: String) -> int:
	for world: World in _worlds:
		var index: int = world.mission_ids.find(mission_id)
		if index >= 0:
			return index + 1
	return 0


## The mission after this one in the same world, or empty at the end of a world.
func next_mission_id(mission_id: String) -> String:
	for world: World in _worlds:
		var index: int = world.mission_ids.find(mission_id)
		if index >= 0:
			return world.mission_ids[index + 1] if index + 1 < world.mission_ids.size() else ""
	return ""
