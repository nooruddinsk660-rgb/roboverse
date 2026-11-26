class_name ProgramRules
extends RefCounted
## The mission-specific rules a program must satisfy: which blocks are allowed,
## the Repeat range and the block limit. Built from mission data, never from
## the player's program.
##
## Nested Repeat is forbidden in v1 by the language itself (ProgramSchema.MAX_DEPTH),
## so there is no per-mission switch for it; mission data that tries to enable
## nesting is rejected.

## Result of [method from_mission_dict]. Check [method is_ok] first.
class Result extends RefCounted:
	var rules: ProgramRules = null
	var errors: PackedStringArray = PackedStringArray()

	func is_ok() -> bool:
		return rules != null and errors.is_empty()


var mission_id: String = ""
var allowed_blocks: Array[String] = []
var repeat_min: int = ProgramSchema.REPEAT_MIN
var repeat_max: int = ProgramSchema.REPEAT_MAX
var max_blocks: int = ProgramSchema.MAX_TREE_NODES
var count_policy: String = ProgramSchema.COUNT_POLICY_ALL_NODES


## Convenience constructor for code and tests. Does not validate its arguments;
## use [method from_mission_dict] for untrusted mission data.
static func create(id: String, allowed: Array[String], block_limit: int,
		min_repeat: int = ProgramSchema.REPEAT_MIN, max_repeat: int = ProgramSchema.REPEAT_MAX) -> ProgramRules:
	var rules := ProgramRules.new()
	rules.mission_id = id
	rules.allowed_blocks = allowed.duplicate()
	rules.max_blocks = block_limit
	rules.repeat_min = min_repeat
	rules.repeat_max = max_repeat
	return rules


func allows(block_type: String) -> bool:
	return allowed_blocks.has(block_type)


## Reads `id`, `allowed_blocks`, `max_blocks`, `block_count_policy` and the
## optional `repeat` {min, max, allow_nesting} from a mission dictionary.
## Other mission fields are ignored here. Every problem found is reported.
static func from_mission_dict(mission: Variant) -> Result:
	var result := Result.new()
	var errors := PackedStringArray()
	if typeof(mission) != TYPE_DICTIONARY:
		errors.append("The mission must be an object.")
		result.errors = errors
		return result
	var data: Dictionary = mission

	var rules := ProgramRules.new()

	var id: Variant = data.get("id")
	if typeof(id) != TYPE_STRING or (id as String).is_empty():
		errors.append("The mission needs a non-empty text 'id'.")
	else:
		rules.mission_id = id

	var allowed: Variant = data.get("allowed_blocks")
	if typeof(allowed) != TYPE_ARRAY or (allowed as Array).is_empty():
		errors.append("'allowed_blocks' must be a non-empty list.")
	else:
		for entry: Variant in allowed as Array:
			if typeof(entry) != TYPE_STRING or not ProgramSchema.is_known_type(entry):
				errors.append("'allowed_blocks' contains an unknown block '%s'." % str(entry))
			elif rules.allowed_blocks.has(entry):
				errors.append("'allowed_blocks' lists '%s' twice." % entry)
			else:
				rules.allowed_blocks.append(entry)

	var limit: Variant = ProgramSchema.integral(data.get("max_blocks"))
	if limit == null or int(limit) < 1 or int(limit) > ProgramSchema.MAX_TREE_NODES:
		errors.append("'max_blocks' must be a whole number from 1 to %d." % ProgramSchema.MAX_TREE_NODES)
	else:
		rules.max_blocks = limit

	# Compare only after checking the type: GDScript raises on some mixed-type
	# comparisons (for example text against a bool), and mission data is untrusted.
	var policy: Variant = data.get("block_count_policy")
	if typeof(policy) != TYPE_STRING or policy != ProgramSchema.COUNT_POLICY_ALL_NODES:
		errors.append("'block_count_policy' must be '%s'." % ProgramSchema.COUNT_POLICY_ALL_NODES)

	if data.has("repeat"):
		var repeat_config: Variant = data["repeat"]
		if typeof(repeat_config) != TYPE_DICTIONARY:
			errors.append("'repeat' must be an object.")
		else:
			var config: Dictionary = repeat_config
			var low: Variant = ProgramSchema.integral(config.get("min"))
			var high: Variant = ProgramSchema.integral(config.get("max"))
			if low == null or high == null \
					or int(low) < ProgramSchema.REPEAT_MIN or int(high) > ProgramSchema.REPEAT_MAX or int(low) > int(high):
				errors.append("'repeat' needs whole numbers min <= max within %d to %d." % [ProgramSchema.REPEAT_MIN, ProgramSchema.REPEAT_MAX])
			else:
				rules.repeat_min = low
				rules.repeat_max = high
			if config.has("allow_nesting"):
				var nesting: Variant = config["allow_nesting"]
				if typeof(nesting) != TYPE_BOOL or nesting:
					errors.append("Nested Repeat is not available in this version; 'allow_nesting' must be false.")

	if errors.is_empty():
		result.rules = rules
	result.errors = errors
	return result
