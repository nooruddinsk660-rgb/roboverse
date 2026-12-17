class_name Translations
extends RefCounted
## The text table: a flat dictionary of key -> string, loaded from
## data/translations/<language>.json. v1.0 ships English only, but all
## child-facing mission text goes through here so adding a language never
## touches gameplay data.
##
## Mission keys:  mission.<mission_id>.<field>
## World keys:    world.<world_id>.name

## The text every mission has (shown on the brief and the completion card).
const MISSION_FIELDS: Array[String] = [
	"name", "story_1", "story_2", "task", "target", "concept", "reflection",
]


## Result of loading. Check [method is_ok] before using `table`.
class LoadResult extends RefCounted:
	var table: Translations = null
	var errors: PackedStringArray = PackedStringArray()

	func is_ok() -> bool:
		return table != null and errors.is_empty()


var _entries: Dictionary = {}


static func mission_key(mission_id: String, field: String) -> String:
	return "mission.%s.%s" % [mission_id, field]


static func world_key(world_id: String) -> String:
	return "world.%s.name" % world_id


static func from_dict(raw: Variant) -> LoadResult:
	var result := LoadResult.new()
	var errors := PackedStringArray()
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("The translation table must be an object.")
		result.errors = errors
		return result
	var table := Translations.new()
	for key: Variant in (raw as Dictionary).keys():
		var value: Variant = (raw as Dictionary)[key]
		if typeof(key) != TYPE_STRING or (key as String).is_empty():
			errors.append("A translation key must be non-empty text, got '%s'." % str(key))
		elif typeof(value) != TYPE_STRING:
			errors.append("The text for '%s' must be a string." % str(key))
		else:
			table._entries[key] = value
	if errors.is_empty():
		result.table = table
	result.errors = errors
	return result


static func load_file(path: String) -> LoadResult:
	if not FileAccess.file_exists(path):
		var missing := LoadResult.new()
		missing.errors.append("Missing translation file %s." % path)
		return missing
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return from_dict(parsed)


func has(key: String) -> bool:
	return _entries.has(key)


## The text for a key, or an empty string when it does not exist.
func text(key: String) -> String:
	return _entries.get(key, "")


func mission_text(mission_id: String, field: String) -> String:
	return text(mission_key(mission_id, field))


func keys() -> Array:
	return _entries.keys()


## The text for a key with every {name} replaced from `params`. A placeholder
## with no matching parameter is LEFT VISIBLE (so tests can catch a missing
## parameter); a missing key gives an empty string. Replacement is a single
## pass, so a parameter value that itself contains braces is never re-expanded.
func format(key: String, params: Dictionary = {}) -> String:
	if not _entries.has(key):
		return ""
	var source: String = _entries[key]
	var out: String = ""
	var i: int = 0
	while i < source.length():
		var c: String = source[i]
		if c == "{":
			var close: int = source.find("}", i + 1)
			if close > i + 1:
				var name: String = source.substr(i + 1, close - i - 1)
				if _is_placeholder_name(name):
					if params.has(name):
						out += str(params[name])
					else:
						out += "{" + name + "}"
					i = close + 1
					continue
		out += c
		i += 1
	return out


## The placeholder names used in a text, in order of first appearance, each once.
static func placeholders_in(text: String) -> PackedStringArray:
	var found := PackedStringArray()
	var i: int = 0
	while i < text.length():
		if text[i] == "{":
			var close: int = text.find("}", i + 1)
			if close > i + 1:
				var name: String = text.substr(i + 1, close - i - 1)
				if _is_placeholder_name(name):
					if not found.has(name):
						found.append(name)
					i = close + 1
					continue
		i += 1
	return found


static func _is_placeholder_name(name: String) -> bool:
	if name.is_empty():
		return false
	for k: int in name.length():
		var c: String = name[k]
		if not ((c >= "a" and c <= "z") or c == "_"):
			return false
	return true
