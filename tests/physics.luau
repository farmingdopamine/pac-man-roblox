local Physics = require("../src/shared/Physics")

local maze = {
	"#####",
	"#...#",
	"#.#.#",
	"#...#",
	"#####",
}

local function equal(actual, expected, label)
	assert(actual == expected, string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
end

local function near(actual, expected, label)
	assert(
		math.abs(actual - expected) < 1e-9,
		string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual))
	)
end

local column, row = Physics.WorldToGrid(4, 2, 2)
equal(column, 3, "world x maps to one-based column")
equal(row, 2, "world z maps to one-based row")

local x, z = Physics.GridToWorld(column, row, 2)
near(x, 4, "grid column maps to world x")
near(z, 2, "grid row maps to world z")

equal(Physics.IsWalkable(maze, 2, 2), true, "open tile is walkable")
equal(Physics.IsWalkable({ Rows = maze }, 2, 2), true, "level Rows are accepted")
equal(Physics.IsWalkable(maze, 3, 3), false, "wall tile is blocked")
equal(Physics.IsWalkable(maze, 0, 2), false, "outside maze is blocked")
equal(Physics.CanMove(maze, 2, 2, 1, 0), true, "adjacent open tile permits movement")
equal(Physics.CanMove(maze, 2, 2, 0, -1), false, "adjacent wall blocks movement")
equal(Physics.CanMove(maze, 2, 2, 1, 1), false, "diagonal grid movement is rejected")

column, row = Physics.MoveGrid(maze, 2, 2, 1, 0)
equal(column, 3, "grid move advances along open tile")
equal(row, 2, "grid move preserves the other axis")
column, row = Physics.MoveGrid(maze, 2, 2, 0, -1)
equal(column, 2, "blocked grid move preserves column")
equal(row, 2, "blocked grid move preserves row")

equal(Physics.CanOccupy(maze, 2, 2, 0.6, 2), true, "player fits in open tile")
equal(Physics.CanOccupy(maze, 0, 2, 0.6, 2), false, "player cannot occupy wall boundary")

x, z = Physics.Move(maze, 2, 2, 0, 1, 0.6, 2)
near(x, 2, "blocked movement keeps x")
near(z, 3, "open movement advances z")
x, z = Physics.Move(maze, 6, 2, 2, 1, 0.6, 2)
near(x, 6, "movement stops at wall")
near(z, 3, "movement slides along wall")

print("physics tests passed")
