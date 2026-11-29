class_name MissionScore
extends RefCounted
## The result of running one program on one mission, and the stars it earns.
##
## STARS (PRD section 10), three independent conditions:
##   GOAL  Pip finished the program standing on the goal tile (SUCCESS)
##   PAR   the program uses no more blocks than the mission's par
##   BONUS Pip collected the bonus bolt
## A star is only EARNED by a completed mission: if the run did not end in
## SUCCESS, no star is earned at all, even if the bolt was collected on the way
## or the program was short. The three stars are separate bits so that a child
## who earned the par star on one try and the bolt on another keeps both.
##
## This class holds facts and bit logic only. It never decides a verdict:
## `outcome` comes from the simulation.

const STAR_GOAL: int = 1
const STAR_PAR: int = 2
const STAR_BONUS: int = 4
const ALL_STARS: int = 7

var outcome: int = SimOutcome.Result.NONE
## Blocks in the program under the shared all_nodes rule.
var block_count: int = 0
var par: int = 0
## The bolt was collected during the run (a fact, independent of the verdict).
var bonus_collected: bool = false
## Primitive commands the run started, and simulation ticks it took.
var primitive_count: int = 0
var ticks: int = 0
var final_position: Vector2i = SimConst.NO_TILE
var final_heading: int = -1
## True when the program was refused before running (it failed validation).
var rejected: bool = false
## Why it was refused, when `rejected`.
var report: ValidationReport = null


## Pip ended on the goal: the mission is complete.
func is_complete() -> bool:
	return outcome == SimOutcome.Result.SUCCESS


func is_within_par() -> bool:
	return par > 0 and block_count <= par


## The stars this run earns, as a bit mask. Zero unless the mission is complete.
func earned_mask() -> int:
	if not is_complete():
		return 0
	var mask: int = STAR_GOAL
	if is_within_par():
		mask |= STAR_PAR
	if bonus_collected:
		mask |= STAR_BONUS
	return mask


## How many stars this run earns, 0 to 3.
func stars() -> int:
	return star_count(earned_mask())


## Number of stars in a mask. Bits above the three star bits are ignored.
static func star_count(mask: int) -> int:
	var count: int = 0
	for bit: int in [STAR_GOAL, STAR_PAR, STAR_BONUS]:
		if mask & bit != 0:
			count += 1
	return count


## Combines previously earned stars with a new run's. Stars are never lost, so
## replaying a mission can only add to what was earned before.
static func merge(old_mask: int, new_mask: int) -> int:
	return (old_mask | new_mask) & ALL_STARS
