class_name SaveData
extends RefCounted
## Everything that is remembered between launches. Plain data; a file is never
## trusted, so each entry is checked on its own and a bad one is simply dropped.

const VERSION: int = 1
const ALL_STARS_MASK: int = 7
const DEFAULT_SETTINGS: Dictionary = {"sound": true, "reduced_motion": false, "large_text": false, "fast": false}

var stars: Dictionary = {}      # mission id -> earned star mask (1..7)
var programs: Dictionary = {}   # mission id -> program dictionary, validated when opened
var settings: Dictionary = DEFAULT_SETTINGS.duplicate()
var last_mission: String = ""
var yard: Dictionary = {}        # the Free Yard the child built; checked when opened
var paint: int = 0              # which of Pip's paints is chosen


func to_dict() -> Dictionary:
	return {"version": VERSION, "stars": stars.duplicate(), "programs": programs.duplicate(true),
			"settings": settings.duplicate(), "last_mission": last_mission, "paint": paint,
			"yard": yard.duplicate(true)}


## The version a parsed file claims, or 0 when it is not a save at all.
static func version_of(raw: Variant) -> int:
	if typeof(raw) != TYPE_DICTIONARY:
		return 0
	var version: Variant = ProgramSchema.integral((raw as Dictionary).get("version"))
	return 0 if version == null else maxi(int(version), 0)


## Null when this is not a save of this version.
static func from_dict(raw: Variant) -> SaveData:
	if version_of(raw) != VERSION:
		return null
	var source: Dictionary = raw
	var data := SaveData.new()
	var raw_stars: Variant = source.get("stars")
	if typeof(raw_stars) == TYPE_DICTIONARY:
		for id: Variant in raw_stars:
			var mask: Variant = ProgramSchema.integral(raw_stars[id])
			if typeof(id) == TYPE_STRING and mask != null and int(mask) > 0 and int(mask) <= ALL_STARS_MASK:
				data.stars[id] = int(mask)
	var raw_programs: Variant = source.get("programs")
	if typeof(raw_programs) == TYPE_DICTIONARY:
		for id: Variant in raw_programs:
			if typeof(id) == TYPE_STRING and typeof(raw_programs[id]) == TYPE_DICTIONARY:
				data.programs[id] = raw_programs[id]
	var raw_settings: Variant = source.get("settings")
	if typeof(raw_settings) == TYPE_DICTIONARY:
		for key: String in DEFAULT_SETTINGS:
			if typeof(raw_settings.get(key)) == TYPE_BOOL:
				data.settings[key] = raw_settings[key]
	if typeof(source.get("last_mission")) == TYPE_STRING:
		data.last_mission = source["last_mission"]
	if typeof(source.get("yard")) == TYPE_DICTIONARY:
		data.yard = source["yard"]
	var raw_paint: Variant = ProgramSchema.integral(source.get("paint"))
	if raw_paint != null and int(raw_paint) >= 0 and int(raw_paint) < Progress.PAINTS.size():
		data.paint = int(raw_paint)
	return data


## The parent's "start over": stars and programs go, settings stay.
func clear_progress() -> void:
	stars.clear()
	programs.clear()
	last_mission = ""
	paint = 0
	yard = {}
