-- Pure grid and collision helpers. Maze rows are strings, with `#` marking a
-- blocked tile; columns and rows are one-based to match Luau array indexing.
local Physics = {}

local DEFAULT_GRID_SIZE = 2
local DEFAULT_RADIUS = 0.6

local function round(value)
	return math.floor(value + 0.5)
end

function Physics.WorldToGrid(x, z, gridSize)
	local size = gridSize or DEFAULT_GRID_SIZE
	assert(size > 0, "gridSize must be positive")
	return round(x / size) + 1, round(z / size) + 1
end

function Physics.GridToWorld(column, row, gridSize)
	local size = gridSize or DEFAULT_GRID_SIZE
	assert(size > 0, "gridSize must be positive")
	return (column - 1) * size, (row - 1) * size
end

function Physics.IsWalkable(maze, column, row)
	local rows = maze.Rows or maze.rows or maze
	if column < 1 or row < 1 or row > #rows then
		return false
	end

	local line = rows[row]
	if type(line) ~= "string" or column > #line then
		return false
	end

	local cell = string.sub(line, column, column)
	return cell ~= "#" and cell ~= "X"
end

function Physics.CanMove(maze, column, row, deltaColumn, deltaRow)
	if math.abs(deltaColumn) + math.abs(deltaRow) ~= 1 then
		return false
	end
	return Physics.IsWalkable(maze, column + deltaColumn, row + deltaRow)
end

function Physics.MoveGrid(maze, column, row, deltaColumn, deltaRow)
	if Physics.CanMove(maze, column, row, deltaColumn, deltaRow) then
		return column + deltaColumn, row + deltaRow
	end
	return column, row
end

function Physics.CanOccupy(maze, x, z, radius, gridSize)
	local bodyRadius = radius or DEFAULT_RADIUS
	local size = gridSize or DEFAULT_GRID_SIZE
	assert(bodyRadius >= 0, "radius must not be negative")
	assert(size > 0, "gridSize must be positive")

	-- Checking all four corners of the axis-aligned collision box prevents the
	-- player from clipping through a wall while its center remains in a tile.
	for _, offsetX in ipairs({ -bodyRadius, bodyRadius }) do
		for _, offsetZ in ipairs({ -bodyRadius, bodyRadius }) do
			local column, row = Physics.WorldToGrid(x + offsetX, z + offsetZ, size)
			if not Physics.IsWalkable(maze, column, row) then
				return false
			end
		end
	end
	return true
end

function Physics.Move(maze, x, z, deltaX, deltaZ, radius, gridSize)
	local nextX = x + deltaX
	local nextZ = z + deltaZ
	local movedX = x
	local movedZ = z

	-- Resolve axes separately so movement can slide along a wall.
	if Physics.CanOccupy(maze, nextX, z, radius, gridSize) then
		movedX = nextX
	end
	if Physics.CanOccupy(maze, movedX, nextZ, radius, gridSize) then
		movedZ = nextZ
	end
	return movedX, movedZ
end

return Physics
