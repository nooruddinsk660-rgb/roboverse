class_name DiffDrive
extends RefCounted
## Differential-drive kinematics in screen coordinates.
##
## Screen convention: X east, Y south, positive angular velocity is CLOCKWISE.
##
##   v     = (vL + vR) / 2
##   omega = (vL - vR) / W            W = SimConst.WHEELBASE_TILES
##   x    += v * cos(theta) * dt
##   y    += v * sin(theta) * dt
##   theta += omega * dt
##
## These functions are pure maths with no scene-tree access, so they run
## identically in the game, in headless tests and in Prediction Mode dry runs.


static func linear_velocity(left_speed: float, right_speed: float) -> float:
	return (left_speed + right_speed) / 2.0


## Positive result means clockwise on screen (a right turn).
static func angular_velocity(left_speed: float, right_speed: float) -> float:
	return (left_speed - right_speed) / SimConst.WHEELBASE_TILES


## Advances the ANIMATION pose of [param robot] by one step of [param dt].
##
## Writes only pos_x, pos_y and theta. The authoritative grid pose is never
## touched here; SimKernel commits it separately at the end of each command.
static func integrate(robot: RobotState, left_speed: float, right_speed: float, dt: float = SimConst.DT) -> void:
	var v := linear_velocity(left_speed, right_speed)
	var omega := angular_velocity(left_speed, right_speed)
	# Position uses the heading from the START of the step (explicit Euler).
	# Forward has omega = 0 and turns have v = 0, so for every command the game
	# actually uses, this is exact rather than an approximation.
	robot.pos_x += v * cos(robot.theta) * dt
	robot.pos_y += v * sin(robot.theta) * dt
	robot.theta += omega * dt
