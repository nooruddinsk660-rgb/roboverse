extends GutTest
## Wheel kinematics and the geometric contract between the SimConst values.

const TOL: float = 1e-9


func _fresh(grid_x: int, grid_y: int, heading: int) -> RobotState:
	var robot := RobotState.new()
	robot.place(grid_x, grid_y, heading)
	return robot


func _integrate_ticks(robot: RobotState, left: float, right: float, ticks: int) -> void:
	for _i: int in ticks:
		DiffDrive.integrate(robot, left, right, SimConst.DT)


# ---------------------------------------------------------- formulas --

func test_linear_velocity_is_mean_of_wheels() -> void:
	assert_eq(DiffDrive.linear_velocity(2.0, 2.0), 2.0)
	assert_eq(DiffDrive.linear_velocity(1.0, 3.0), 2.0)
	assert_eq(DiffDrive.linear_velocity(-1.0, 1.0), 0.0)


func test_angular_velocity_positive_is_clockwise() -> void:
	# Left wheel faster than right wheel turns the robot to the right (clockwise).
	assert_gt(DiffDrive.angular_velocity(1.0, -1.0), 0.0)
	assert_lt(DiffDrive.angular_velocity(-1.0, 1.0), 0.0)
	assert_eq(DiffDrive.angular_velocity(2.0, 2.0), 0.0, "equal wheels go straight")


func test_angular_velocity_divides_by_wheelbase() -> void:
	assert_almost_eq(DiffDrive.angular_velocity(0.6, 0.0), 1.0, TOL)


func test_turn_wheel_speeds_give_pi_rad_per_second() -> void:
	var omega: float = DiffDrive.angular_velocity(SimConst.TURN_WHEEL_SPEED, -SimConst.TURN_WHEEL_SPEED)
	assert_almost_eq(omega, PI, TOL)


# ------------------------------------------- the geometric contract --

func test_constants_make_one_forward_command_exactly_one_tile() -> void:
	var distance: float = SimConst.FORWARD_WHEEL_SPEED * SimConst.ACTION_TICKS * SimConst.DT
	assert_almost_eq(distance, 1.0, TOL)


func test_constants_make_one_turn_command_exactly_a_quarter_turn() -> void:
	var omega: float = DiffDrive.angular_velocity(SimConst.TURN_WHEEL_SPEED, -SimConst.TURN_WHEEL_SPEED)
	var turned: float = omega * SimConst.ACTION_TICKS * SimConst.DT
	assert_almost_eq(turned, PI / 2.0, TOL)


func test_constants_make_a_bump_travel_point_three_tiles() -> void:
	var distance: float = SimConst.FORWARD_WHEEL_SPEED * SimConst.BUMP_TICKS * SimConst.DT
	assert_almost_eq(distance, 0.3, TOL)


func test_tick_rate_and_timestep_agree() -> void:
	assert_eq(SimConst.TICKS_PER_SECOND, 60)
	assert_almost_eq(SimConst.DT * SimConst.TICKS_PER_SECOND, 1.0, TOL)


# ---------------------------------------------------- integration --

func test_forward_moves_one_tile_in_every_heading() -> void:
	for heading: int in Heading.COUNT:
		var robot: RobotState = _fresh(5, 5, heading)
		var left: float = SimCommand.left_wheel_speed(SimCommand.Type.FORWARD)
		var right: float = SimCommand.right_wheel_speed(SimCommand.Type.FORWARD)
		_integrate_ticks(robot, left, right, SimCommand.duration_ticks(SimCommand.Type.FORWARD))
		var step: Vector2i = Heading.delta(heading)
		assert_almost_eq(robot.pos_x, 5.0 + step.x, TOL, "x, heading %d" % heading)
		assert_almost_eq(robot.pos_y, 5.0 + step.y, TOL, "y, heading %d" % heading)
		assert_almost_eq(robot.theta, Heading.angle(heading), TOL, "theta unchanged, heading %d" % heading)


func test_right_turn_rotates_exactly_ninety_degrees_clockwise() -> void:
	for heading: int in Heading.COUNT:
		var robot: RobotState = _fresh(3, 3, heading)
		var left: float = SimCommand.left_wheel_speed(SimCommand.Type.TURN_RIGHT)
		var right: float = SimCommand.right_wheel_speed(SimCommand.Type.TURN_RIGHT)
		_integrate_ticks(robot, left, right, SimConst.ACTION_TICKS)
		assert_almost_eq(robot.theta, Heading.angle(heading) + PI / 2.0, TOL, "heading %d" % heading)
		assert_eq(robot.pos_x, 3.0, "a turn does not translate (x)")
		assert_eq(robot.pos_y, 3.0, "a turn does not translate (y)")


func test_left_turn_rotates_exactly_ninety_degrees_counter_clockwise() -> void:
	for heading: int in Heading.COUNT:
		var robot: RobotState = _fresh(3, 3, heading)
		var left: float = SimCommand.left_wheel_speed(SimCommand.Type.TURN_LEFT)
		var right: float = SimCommand.right_wheel_speed(SimCommand.Type.TURN_LEFT)
		_integrate_ticks(robot, left, right, SimConst.ACTION_TICKS)
		assert_almost_eq(robot.theta, Heading.angle(heading) - PI / 2.0, TOL, "heading %d" % heading)
		assert_eq(robot.pos_x, 3.0)
		assert_eq(robot.pos_y, 3.0)


func test_forward_does_not_rotate() -> void:
	var robot: RobotState = _fresh(0, 0, Heading.SOUTH)
	_integrate_ticks(robot, 2.0, 2.0, 30)
	assert_eq(robot.theta, Heading.angle(Heading.SOUTH), "omega is exactly zero")


func test_turn_directions_are_mirror_images() -> void:
	var right_robot: RobotState = _fresh(0, 0, Heading.EAST)
	var left_robot: RobotState = _fresh(0, 0, Heading.EAST)
	_integrate_ticks(right_robot, SimConst.TURN_WHEEL_SPEED, -SimConst.TURN_WHEEL_SPEED, 30)
	_integrate_ticks(left_robot, -SimConst.TURN_WHEEL_SPEED, SimConst.TURN_WHEEL_SPEED, 30)
	assert_almost_eq(right_robot.theta, -left_robot.theta, TOL)


func test_integration_is_bit_for_bit_deterministic() -> void:
	var a: RobotState = _fresh(2, 2, Heading.NORTH)
	var b: RobotState = _fresh(2, 2, Heading.NORTH)
	for _round: int in 3:
		_integrate_ticks(a, 2.0, 2.0, 30)
		_integrate_ticks(a, SimConst.TURN_WHEEL_SPEED, -SimConst.TURN_WHEEL_SPEED, 30)
		_integrate_ticks(b, 2.0, 2.0, 30)
		_integrate_ticks(b, SimConst.TURN_WHEEL_SPEED, -SimConst.TURN_WHEEL_SPEED, 30)
	assert_eq(a.pos_x, b.pos_x)
	assert_eq(a.pos_y, b.pos_y)
	assert_eq(a.theta, b.theta)


func test_integrate_never_touches_the_discrete_pose() -> void:
	var robot: RobotState = _fresh(4, 4, Heading.EAST)
	_integrate_ticks(robot, 2.0, 2.0, 30)
	assert_eq(robot.grid_x, 4)
	assert_eq(robot.grid_y, 4)
	assert_eq(robot.heading, Heading.EAST)


# ------------------------------------------------- command tables --

func test_command_wheel_speeds_match_spec() -> void:
	assert_eq(SimCommand.left_wheel_speed(SimCommand.Type.FORWARD), 2.0)
	assert_eq(SimCommand.right_wheel_speed(SimCommand.Type.FORWARD), 2.0)
	assert_almost_eq(SimCommand.left_wheel_speed(SimCommand.Type.TURN_RIGHT), 0.3 * PI, TOL)
	assert_almost_eq(SimCommand.right_wheel_speed(SimCommand.Type.TURN_RIGHT), -0.3 * PI, TOL)
	assert_almost_eq(SimCommand.left_wheel_speed(SimCommand.Type.TURN_LEFT), -0.3 * PI, TOL)
	assert_almost_eq(SimCommand.right_wheel_speed(SimCommand.Type.TURN_LEFT), 0.3 * PI, TOL)


func test_command_ids_round_trip() -> void:
	for t: int in SimCommand.COUNT:
		assert_eq(SimCommand.from_id(SimCommand.id_of(t)), t)
	assert_eq(SimCommand.id_of(SimCommand.Type.FORWARD), "forward")
	assert_eq(SimCommand.id_of(SimCommand.Type.TURN_LEFT), "turn_left")
	assert_eq(SimCommand.id_of(SimCommand.Type.TURN_RIGHT), "turn_right")
	assert_eq(SimCommand.from_id("repeat"), -1, "repeat is not a primitive")
	assert_eq(SimCommand.from_id(""), -1)
	assert_eq(SimCommand.id_of(99), "")


func test_invalid_command_types_have_no_motion() -> void:
	assert_false(SimCommand.is_valid(-1))
	assert_false(SimCommand.is_valid(3))
	assert_eq(SimCommand.left_wheel_speed(99), 0.0)
	assert_eq(SimCommand.right_wheel_speed(99), 0.0)
	assert_eq(SimCommand.duration_ticks(99), 0)


# ------------------------------------------------------ RobotState --

func test_place_snaps_float_pose_exactly() -> void:
	var robot := RobotState.new()
	robot.place(3, 7, Heading.NORTH)
	assert_eq(robot.pos_x, 3.0)
	assert_eq(robot.pos_y, 7.0)
	assert_eq(robot.theta, Heading.angle(Heading.NORTH))
	assert_eq(robot.left_wheel_speed, 0.0)
	assert_eq(robot.right_wheel_speed, 0.0)


func test_snap_removes_accumulated_error() -> void:
	var robot: RobotState = _fresh(1, 1, Heading.EAST)
	_integrate_ticks(robot, 2.0, 2.0, 17)  # deliberately mid-action
	robot.snap_to_grid()
	assert_eq(robot.pos_x, 1.0)
	assert_eq(robot.pos_y, 1.0)
	assert_eq(robot.theta, 0.0)


func test_duplicate_state_is_independent() -> void:
	var robot: RobotState = _fresh(2, 3, Heading.WEST)
	var copy: RobotState = robot.duplicate_state()
	copy.grid_x = 9
	copy.heading = Heading.NORTH
	assert_eq(robot.grid_x, 2)
	assert_eq(robot.heading, Heading.WEST)
	assert_false(robot.pose_equals(copy))


func test_pose_equals_ignores_floats() -> void:
	var a: RobotState = _fresh(2, 2, Heading.SOUTH)
	var b: RobotState = _fresh(2, 2, Heading.SOUTH)
	b.pos_x += 0.25
	assert_true(a.pose_equals(b))
	assert_false(a.pose_equals(null))
