extends GutTest
## WorldGrid parsing, validation and BFS queries.

const M4_LAYOUT: Array[String] = [
	"S.####",
	"#..###",
	"##*.##",
	"###..#",
	"####G#",
]


func _parse(rows: Variant) -> WorldGrid.ParseResult:
	return WorldGrid.parse(rows)


func _assert_error_mentions(result: WorldGrid.ParseResult, fragment: String) -> void:
	assert_false(result.is_ok(), "expected a parse failure")
	assert_null(result.grid, "a failed parse must not return a grid")
	var joined: String = " | ".join(result.errors)
	assert_true(joined.contains(fragment), "errors should mention '%s' but were: %s" % [fragment, joined])


# ------------------------------------------------------------ happy path --

func test_parses_mission_four_reference_map() -> void:
	var result: WorldGrid.ParseResult = _parse(M4_LAYOUT)
	assert_true(result.is_ok(), ", ".join(result.errors))
	var grid: WorldGrid = result.grid
	assert_eq(grid.get_width(), 6)
	assert_eq(grid.get_height(), 5)
	assert_eq(grid.get_start(), Vector2i(0, 0))
	assert_eq(grid.get_goal(), Vector2i(4, 4))
	assert_eq(grid.get_bonus(), Vector2i(2, 2))
	assert_true(grid.has_bonus())
	assert_true(grid.is_valid())


func test_accepts_packed_string_array() -> void:
	var result: WorldGrid.ParseResult = _parse(PackedStringArray(["S.G"]))
	assert_true(result.is_ok())
	assert_eq(result.grid.get_width(), 3)


func test_tile_queries_on_mission_four() -> void:
	var grid: WorldGrid = _parse(M4_LAYOUT).grid
	assert_true(grid.is_walkable(0, 0), "start is walkable")
	assert_true(grid.is_walkable(1, 0))
	assert_true(grid.is_wall(2, 0))
	assert_false(grid.is_walkable(2, 0))
	assert_true(grid.is_walkable(4, 4), "goal is walkable")
	assert_true(grid.is_walkable(2, 2), "bonus tile is walkable floor")
	assert_true(grid.is_goal(4, 4))
	assert_false(grid.is_goal(3, 3))
	assert_true(grid.is_bonus(2, 2))
	assert_false(grid.is_bonus(2, 1))


func test_bounds_checks_are_exact_at_every_edge() -> void:
	var grid: WorldGrid = _parse(M4_LAYOUT).grid
	assert_true(grid.is_in_bounds(0, 0))
	assert_true(grid.is_in_bounds(5, 4))
	assert_false(grid.is_in_bounds(-1, 0))
	assert_false(grid.is_in_bounds(0, -1))
	assert_false(grid.is_in_bounds(6, 0))
	assert_false(grid.is_in_bounds(0, 5))


func test_out_of_bounds_is_neither_wall_nor_walkable() -> void:
	var grid: WorldGrid = _parse(M4_LAYOUT).grid
	assert_false(grid.is_wall(-1, 0), "bounds and walls are reported separately")
	assert_false(grid.is_walkable(-1, 0))
	assert_false(grid.is_wall(99, 99))


func test_map_without_bonus_is_allowed() -> void:
	var result: WorldGrid.ParseResult = _parse(["S.G"])
	assert_true(result.is_ok())
	assert_false(result.grid.has_bonus())
	assert_eq(result.grid.get_bonus(), SimConst.NO_TILE)
	assert_false(result.grid.is_bonus(0, 0), "no bonus anywhere, even at (0,0)")
	assert_false(result.grid.is_bonus_reachable())


func test_layout_round_trips() -> void:
	var grid: WorldGrid = _parse(M4_LAYOUT).grid
	var rebuilt: PackedStringArray = grid.to_layout_rows()
	assert_eq(Array(rebuilt), Array(M4_LAYOUT))
	var again: WorldGrid = _parse(rebuilt).grid
	assert_eq(Array(again.to_layout_rows()), Array(M4_LAYOUT))


func test_single_row_and_single_column_maps() -> void:
	assert_true(_parse(["SG"]).is_ok())
	assert_true(_parse(["S", ".", "G"]).is_ok())


# --------------------------------------------------------- invalid maps --

func test_rejects_non_array_input() -> void:
	_assert_error_mentions(_parse("S.G"), "list of text rows")
	_assert_error_mentions(_parse(null), "list of text rows")
	_assert_error_mentions(_parse(42), "list of text rows")


func test_rejects_empty_layout() -> void:
	_assert_error_mentions(_parse([]), "no rows")


func test_rejects_empty_row() -> void:
	_assert_error_mentions(_parse(["S.G", ""]), "Row 2 is empty")


func test_rejects_non_text_row() -> void:
	_assert_error_mentions(_parse(["S.G", 5]), "Row 2 is not text")


func test_rejects_ragged_rows() -> void:
	_assert_error_mentions(_parse(["S.G", ".."]), "same length")


func test_rejects_unknown_symbols_with_position() -> void:
	var result: WorldGrid.ParseResult = _parse(["S.G", ".X."])
	_assert_error_mentions(result, "Row 2, column 2")
	_assert_error_mentions(result, "'X'")


func test_symbols_are_case_sensitive() -> void:
	_assert_error_mentions(_parse(["s.G"]), "'s'")
	_assert_error_mentions(_parse(["S.g"]), "'g'")


func test_rejects_missing_start() -> void:
	_assert_error_mentions(_parse(["..G"]), "no start")


func test_rejects_missing_goal() -> void:
	_assert_error_mentions(_parse(["S.."]), "no goal")


func test_rejects_duplicate_start() -> void:
	_assert_error_mentions(_parse(["S.SG"]), "2 start tiles")


func test_rejects_duplicate_goal() -> void:
	_assert_error_mentions(_parse(["SGG"]), "2 goal tiles")


func test_rejects_multiple_bonus_bolts() -> void:
	_assert_error_mentions(_parse(["S*.*G"]), "2 bonus bolts")


func test_reports_every_problem_at_once() -> void:
	var result: WorldGrid.ParseResult = _parse(["..X", "..."])
	assert_false(result.is_ok())
	assert_true(result.errors.size() >= 3, "bad symbol, no start, no goal: %s" % ", ".join(result.errors))


func test_error_list_is_capped() -> void:
	var result: WorldGrid.ParseResult = _parse(["XXXXXXXXXX", "XXXXXXXXXX", "XXXXXXXXXX"])
	assert_false(result.is_ok())
	assert_lte(result.errors.size(), WorldGrid.MAX_REPORTED_ERRORS + 1)
	assert_true(" ".join(result.errors).contains("more problems"))


func test_rejects_grid_wider_than_limit() -> void:
	var too_wide: String = "S" + ".".repeat(SimConst.MAX_GRID_DIMENSION - 1) + "G"
	_assert_error_mentions(_parse([too_wide]), "wide")


func test_accepts_grid_exactly_at_limit() -> void:
	var row: String = "S" + ".".repeat(SimConst.MAX_GRID_DIMENSION - 2) + "G"
	assert_eq(row.length(), SimConst.MAX_GRID_DIMENSION)
	assert_true(_parse([row]).is_ok())


func test_rejects_grid_taller_than_limit() -> void:
	var rows: Array = []
	for _i: int in SimConst.MAX_GRID_DIMENSION + 1:
		rows.append(".")
	_assert_error_mentions(_parse(rows), "rows")


func test_default_constructed_grid_is_not_valid() -> void:
	var grid := WorldGrid.new()
	assert_false(grid.is_valid())
	assert_false(grid.is_in_bounds(0, 0))


# ------------------------------------------------------------------ BFS --

func test_shortest_path_on_mission_four_is_eight_steps() -> void:
	var grid: WorldGrid = _parse(M4_LAYOUT).grid
	assert_eq(grid.shortest_path_length(grid.get_start(), grid.get_goal()), 8)
	assert_eq(grid.shortest_path_length(grid.get_start(), grid.get_bonus()), 4)
	assert_true(grid.is_goal_reachable())
	assert_true(grid.is_bonus_reachable())


func test_shortest_path_to_self_is_zero() -> void:
	var grid: WorldGrid = _parse(M4_LAYOUT).grid
	assert_eq(grid.shortest_path_length(Vector2i(1, 1), Vector2i(1, 1)), 0)


func test_unreachable_goal_is_detected() -> void:
	var grid: WorldGrid = _parse(["S#G"]).grid
	assert_false(grid.is_goal_reachable())
	assert_eq(grid.shortest_path_length(grid.get_start(), grid.get_goal()), -1)


func test_goal_sealed_off_in_two_dimensions() -> void:
	var grid: WorldGrid = _parse([
		"S.#..",
		"..#.G",
		"..#..",
	]).grid
	assert_false(grid.is_goal_reachable())


func test_diagonal_is_not_a_route() -> void:
	var grid: WorldGrid = _parse([
		"S#",
		"#G",
	]).grid
	assert_false(grid.is_goal_reachable(), "4-neighbour moves only")


func test_path_length_requires_walkable_endpoints() -> void:
	var grid: WorldGrid = _parse(M4_LAYOUT).grid
	assert_eq(grid.shortest_path_length(Vector2i(2, 0), Vector2i(4, 4)), -1, "start inside a wall")
	assert_eq(grid.shortest_path_length(Vector2i(0, 0), Vector2i(-1, 0)), -1, "target out of bounds")
	assert_eq(grid.shortest_path_length(Vector2i(0, 0), Vector2i(2, 0)), -1, "target is a wall")


func test_bfs_takes_the_shorter_of_two_routes() -> void:
	var grid: WorldGrid = _parse([
		"S...G",
		".###.",
		".....",
	]).grid
	# Top corridor is 4 steps; the detour underneath would be 8.
	assert_eq(grid.shortest_path_length(grid.get_start(), grid.get_goal()), 4)


func test_bfs_navigates_a_serpentine_maze() -> void:
	var grid: WorldGrid = _parse([
		"S....",
		"####.",
		".....",
		".####",
		"....G",
	]).grid
	# 4 right + 2 down... path length: (0,0)->(4,0)=4, down to (4,2)=2, left to (0,2)=4, down to (0,4)=2, right to (4,4)=4 => 16
	assert_eq(grid.shortest_path_length(grid.get_start(), grid.get_goal()), 16)
