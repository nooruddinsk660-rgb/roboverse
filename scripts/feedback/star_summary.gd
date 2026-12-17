class_name StarSummary
extends RefCounted
## The three star goals of a mission, each with its sentence and whether a run
## earned it. Used by the mission card before a run and by the completion screen
## after one.

const BITS: Array[int] = [MissionScore.STAR_GOAL, MissionScore.STAR_PAR, MissionScore.STAR_BONUS]
const _KEYS: Array[String] = ["star.goal", "star.par", "star.bonus"]


## Three entries {bit, earned, text}, in the order GOAL, PAR, BONUS. A missing
## score means nothing is earned yet.
static func lines(score: MissionScore, mission: MissionDefinition, translations: Translations) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var mask: int = score.earned_mask() if score != null else 0
	var par: int = mission.par_blocks if mission != null else 0
	for i: int in BITS.size():
		var text: String = ""
		if translations != null:
			text = translations.format(_KEYS[i], {"par": par})
		out.append({"bit": BITS[i], "earned": (mask & BITS[i]) != 0, "text": text})
	return out
