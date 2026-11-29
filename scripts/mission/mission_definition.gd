class_name MissionDefinition
extends RefCounted
## One mission's GAMEPLAY data, parsed and checked from a mission file.
##
## Presentation text (name, story, reflection) is not here: it lives in
## data/translations/ and is looked up by mission id. Campaign-level facts
## (order, concept, tutorial flags) live in data/campaign.json. This split keeps
## each mission file a pure, deterministic description of a puzzle.
##
## [method from_dict] is strict (unknown keys, wrong types and bad maps are all
## reported) but only STRUCTURAL: whether the puzzle is actually solvable, has a
## reachable bonus bolt, and so on is MissionValidator's job.
##
## File format (same as the PRD's Mission 4 baseline):
##   schema_version, id, world, layout, start_heading, allowed_blocks,
##   [repeat {min, max, allow_nesting}], block_count_policy, bonus_policy,
##   max_blocks, par_blocks, reference (a list of program blocks)

const SCHEMA_VERSION: int = 1
const BONUS_POLICY_COLLECT_ON_ENTRY: String = "collect_on_entry"

const _KEYS: Array[String] = [
	"schema_version", "id", "world", "layout", "start_heading", "allowed_blocks", "repeat",
	"block_count_policy", "bonus_policy", "max_blocks", "par_blocks", "reference",
]


## Result of [method from_dict]. Check [method is_ok] before using `mission`.
class ParseResult extends RefCounted:
	var mission: MissionDefinition = null
	var errors: PackedStringArray = PackedStringArray()

	func is_ok() -> bool:
		return mission != null and errors.is_empty()


var id: String = ""
var world: int = 1
var grid: WorldGrid = null
var start_heading: int = Heading.EAST
## Which blocks, how many, and the Repeat range, ready for ProgramValidator.
var rules: ProgramRules = null
## Blocks (all_nodes rule) a program may use at most to earn the par star.
var par_blocks: int = 0
var bonus_policy: String = BONUS_POLICY_COLLECT_ON_ENTRY
## The author's solution. Always run through the real pipeline by the validator.
var reference: Program = null


## The most blocks a program may contain.
func max_blocks() -> int:
	return rules.max_blocks


func allows_repeat() -> bool:
	return rules.allows(ProgramSchema.TYPE_REPEAT)


## The layout as text rows, for comparing and displaying maps.
func layout_rows() -> PackedStringArray:
	return grid.to_layout_rows()


static func from_dict(raw: Variant) -> ParseResult:
	var result := ParseResult.new()
	var errors := PackedStringArray()
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("A mission must be an object.")
		result.errors = errors
		return result
	var data: Dictionary = raw

	for key: Variant in data.keys():
		if typeof(key) != TYPE_STRING or not _KEYS.has(key):
			errors.append("Unknown mission field '%s'." % str(key))

	var mission := MissionDefinition.new()

	var version: Variant = ProgramSchema.integral(data.get("schema_version"))
	if version == null or int(version) != SCHEMA_VERSION:
		errors.append("'schema_version' must be %d." % SCHEMA_VERSION)

	var id_value: Variant = data.get("id")
	if typeof(id_value) != TYPE_STRING or not ProgramSchema.is_valid_id(id_value):
		errors.append("'id' must be 1 to %d characters of A-Z a-z 0-9 _ -." % ProgramSchema.MAX_ID_LENGTH)
	else:
		mission.id = id_value

	var world_value: Variant = ProgramSchema.integral(data.get("world"))
	if world_value == null or int(world_value) < 1:
		errors.append("'world' must be a whole number from 1.")
	else:
		mission.world = world_value

	var grid_result: WorldGrid.ParseResult = WorldGrid.parse(data.get("layout"))
	if grid_result.is_ok():
		mission.grid = grid_result.grid
	else:
		for message: String in grid_result.errors:
			errors.append("layout: " + message)

	var heading_value: Variant = data.get("start_heading")
	var heading: int = Heading.from_letter(heading_value) if typeof(heading_value) == TYPE_STRING else -1
	if heading < 0:
		errors.append("'start_heading' must be one of E, S, W, N.")
	else:
		mission.start_heading = heading

	# Reads id, allowed_blocks, max_blocks, block_count_policy and repeat.
	var rules_result: ProgramRules.Result = ProgramRules.from_mission_dict(data)
	if rules_result.is_ok():
		mission.rules = rules_result.rules
	else:
		errors.append_array(rules_result.errors)

	# Compare only after checking the type: mission data is untrusted (see D25).
	var policy: Variant = data.get("bonus_policy")
	if typeof(policy) != TYPE_STRING or policy != BONUS_POLICY_COLLECT_ON_ENTRY:
		errors.append("'bonus_policy' must be '%s'." % BONUS_POLICY_COLLECT_ON_ENTRY)

	var par_value: Variant = ProgramSchema.integral(data.get("par_blocks"))
	if par_value == null or int(par_value) < 1 or int(par_value) > ProgramSchema.MAX_TREE_NODES:
		errors.append("'par_blocks' must be a whole number from 1 to %d." % ProgramSchema.MAX_TREE_NODES)
	else:
		mission.par_blocks = par_value

	var reference_value: Variant = data.get("reference")
	if typeof(reference_value) != TYPE_ARRAY:
		errors.append("'reference' must be a list of blocks.")
	elif mission.id != "":
		var parsed: ProgramParser.ParseResult = ProgramParser.parse({
			ProgramSchema.KEY_SCHEMA_VERSION: ProgramSchema.VERSION,
			ProgramSchema.KEY_MISSION: mission.id,
			ProgramSchema.KEY_BLOCKS: reference_value,
		})
		if parsed.is_ok():
			mission.reference = parsed.program
		else:
			for line: String in parsed.report.describe_all():
				errors.append("reference: " + line)

	if errors.is_empty():
		result.mission = mission
	result.errors = errors
	return result
