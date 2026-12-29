-- Classic single-screen maze. Tile coordinates are one-based: x grows right
-- and y grows down. # = wall, . = small pellet, o = power pellet,
-- G = ghost spawn, = = ghost-house door, and space = pellet-free floor.
local rows = {
	"############################",
	"#............##............#",
	"#.####.#####.##.#####.####.#",
	"#o####.#####.##.#####.####o#",
	"#.####.#####.##.#####.####.#",
	"#..........................#",
	"#.####.##.########.##.####.#",
	"#.####.##.########.##.####.#",
	"#......##....##....##......#",
	"######.##### ## #####.######",
	"######.##### ## #####.######",
	"######.##          ##.######",
	"######.## ###==### ##.######",
	"######.## #      # ##.######",
	"............GGGG............",
	"######.## #      # ##.######",
	"######.## ######## ##.######",
	"######.##          ##.######",
	"######.## ######## ##.######",
	"######.## ######## ##.######",
	"#............##............#",
	"#.####.#####.##.#####.####.#",
	"#.####.#####.##.#####.####.#",
	"#o..##.......  .......##..o#",
	"###.##.##.########.##.##.###",
	"###.##.##.########.##.##.###",
	"#......##....##....##......#",
	"#.##########.##.##########.#",
	"#.##########.##.##########.#",
	"#..........................#",
	"############################",
}

local width = 28
local height = 31
local pellets = {}
local powerPellets = {}
local ghostSpawns = {
	{ Name = "Blinky", X = 13, Y = 15, name = "Blinky", x = 13, y = 15, personality = "chase" },
	{ Name = "Pinky", X = 14, Y = 15, name = "Pinky", x = 14, y = 15, personality = "ambush" },
	{ Name = "Inky", X = 15, Y = 15, name = "Inky", x = 15, y = 15, personality = "vector" },
	{ Name = "Clyde", X = 16, Y = 15, name = "Clyde", x = 16, y = 15, personality = "wander" },
}

for y, row in ipairs(rows) do
	assert(#row == width, string.format("Maze row %d must contain %d tiles", y, width))
	for x = 1, #row do
		local tile = row:sub(x, x)
		if tile == "." then
			table.insert(pellets, { X = x, Y = y, x = x, y = y })
		elseif tile == "o" then
			table.insert(powerPellets, { X = x, Y = y, x = x, y = y })
		end
	end
end

assert(#rows == height, string.format("Maze must contain %d rows", height))
assert(#powerPellets == 4, "Maze must contain four power pellets")

local ghostTileCount = 0
for _, row in ipairs(rows) do
	for x = 1, #row do
		if row:sub(x, x) == "G" then
			ghostTileCount += 1
		end
	end
end
assert(ghostTileCount == #ghostSpawns, "Every marked ghost tile must have one spawn")
for _, spawn in ipairs(ghostSpawns) do
	assert(rows[spawn.Y]:sub(spawn.X, spawn.X) == "G", "Ghost spawn must match a G tile")
end

local playerSpawn = { X = 14, Y = 24, x = 14, y = 24 }
assert(rows[playerSpawn.Y]:sub(playerSpawn.X, playerSpawn.X) ~= "#", "Player spawn must be walkable")

return {
	Width = width,
	Height = height,
	TileSize = 2,
	Rows = rows,
	Pellets = pellets,
	PowerPellets = powerPellets,
	PlayerSpawn = playerSpawn,
	GhostSpawns = ghostSpawns,
	GhostHouseDoor = { X = 14, Y = 13 },
	TunnelRows = { 15 },
	-- Lowercase aliases are the shared simulation's input contract.
	width = width,
	height = height,
	rows = rows,
	pellets = pellets,
	powerPellets = powerPellets,
	playerSpawn = { x = playerSpawn.x, y = playerSpawn.y },
	ghosts = ghostSpawns,
}
