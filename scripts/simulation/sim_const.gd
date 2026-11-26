class_name SimConst
extends RefCounted
## Every tuning value of the deterministic simulation lives here and only here.
##
## These numbers are a contract: together they guarantee that one Forward
## command moves exactly one tile and one turn rotates exactly 90 degrees.
## See docs/SIMULATION_SPEC.md before changing any of them. Changing one value
## alone will break the geometry; the unit tests in tests/unit/test_diff_drive.gd
## exist to catch that.

## Fixed simulation rate. The simulation never reads wall-clock time or frame time.
const TICKS_PER_SECOND: int = 60
## Seconds per tick.
const DT: float = 1.0 / 60.0

## Distance between the two drive wheels, in tiles.
const WHEELBASE_TILES: float = 0.6

## Rim speed of both wheels during a Forward command, in tiles per second.
## 2.0 tiles/s * 30 ticks / 60 ticks/s = 1.0 tile.
const FORWARD_WHEEL_SPEED: float = 2.0
## Magnitude of each wheel's rim speed during a turn, in tiles per second.
## omega = (vL - vR) / W = (0.6 * PI) / 0.6 = PI rad/s; PI * 0.5 s = PI / 2.
const TURN_WHEEL_SPEED: float = 0.3 * PI

## Length of every successful primitive command, in ticks (0.5 s).
const ACTION_TICKS: int = 30
## Length of a blocked Forward command before it stops, in ticks.
## 9 ticks at 2.0 tiles/s covers exactly 0.3 tile.
const BUMP_TICKS: int = 9

## Hard cap on primitive commands in a single run (spec section 8).
const MAX_PRIMITIVE_COMMANDS: int = 500

## Largest grid edge accepted by WorldGrid. Bounds BFS and drawing cost.
const MAX_GRID_DIMENSION: int = 32

## Largest allowed gap between the integrated float pose and the discrete pose
## at the moment of snapping. Anything above this means the constants above no
## longer agree with each other, which is a programming error, not a gameplay event.
const SNAP_DRIFT_TOLERANCE: float = 1e-6

## Sentinel for "no tile" in Vector2i fields.
const NO_TILE: Vector2i = Vector2i(-1, -1)
