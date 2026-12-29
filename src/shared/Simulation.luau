-- Deterministic, presentation-free game state for the maze.
-- Level coordinates are integer grid cells (x increases right, y increases down).
local Simulation = {}
Simulation.__index = Simulation

local DEFAULT_LIVES = 3
local DEFAULT_POWER_TIME = 8
local DEFAULT_GHOST_EAT_SCORE = 200
local function coord(value)
	if type(value) ~= "table" then
		return nil, nil
	end
	return value.x or value.X or value[1], value.y or value.Y or value[2]
end

local function key(x, y)
	return tostring(x) .. "," .. tostring(y)
end

local function directionFrom(command)
	if type(command) ~= "table" then
		return nil
	end
	local direction = command.Direction or command.direction or command.MoveDirection
	local x, y = coord(direction)
	if x == nil and y == nil then
		x, y = command.X or command.x or command.DirectionX, command.Y or command.y or command.DirectionY
	end
	if x == nil or y == nil then
		return nil
	end
	if math.abs(x) > math.abs(y) then
		return { x = if x > 0 then 1 else -1, y = 0 }
	elseif math.abs(y) > 0 then
		return { x = 0, y = if y > 0 then 1 else -1 }
	end
	return nil
end

function Simulation.new(levelData, config)
	assert(type(levelData) == "table", "LevelData must be a table")
	local self = setmetatable({}, Simulation)
	self.LevelData = levelData
	self.Config = config or { Physics = { MoveSpeed = 4, GridSize = 1, MaxDelta = 0.05 } }
	self.Physics = self.Config.Physics or {}
	self.Walls = {}
	self.PelletStarts = {}
	self.PowerPelletStarts = {}
	self.GhostStarts = {}
	self:_readLevel()
	self:_resetState(false)
	return self
end

function Simulation:_readLevel()
	local level = self.LevelData
	local maze = level.Maze or level.maze or level.Rows or level.rows
	if type(maze) == "table" then
		for rowIndex, row in ipairs(maze) do
			local y = rowIndex - 1
			if type(row) == "string" then
				for column = 1, #row do
					local x = column - 1
					local tile = string.sub(row, column, column)
					if tile == "#" or tile == "X" then
						self.Walls[key(x, y)] = true
					elseif tile == "." or tile == "p" then
						table.insert(self.PelletStarts, { x = x, y = y })
					elseif tile == "o" or tile == "O" then
						table.insert(self.PowerPelletStarts, { x = x, y = y })
					end
				end
			elseif type(row) == "table" then
				for column, tile in ipairs(row) do
					local x = column - 1
					if tile == true or tile == "#" or tile == "wall" then
						self.Walls[key(x, y)] = true
					elseif tile == "." or tile == "pellet" then
						table.insert(self.PelletStarts, { x = x, y = y })
					elseif tile == "o" or tile == "power" then
						table.insert(self.PowerPelletStarts, { x = x, y = y })
					end
				end
			end
		end
	end
	for _, wall in ipairs(level.Walls or level.walls or {}) do
		local x, y = coord(wall)
		if x and y then
			self.Walls[key(x, y)] = true
		end
	end
	for _, pellet in ipairs(level.Pellets or level.pellets or {}) do
		local x, y = coord(pellet)
		if x and y then
			table.insert(self.PelletStarts, { x = x, y = y })
		end
	end
	for _, pellet in ipairs(level.PowerPellets or level.powerPellets or {}) do
		local x, y = coord(pellet)
		if x and y then
			table.insert(self.PowerPelletStarts, { x = x, y = y })
		end
	end
	local ghosts = level.Ghosts or level.ghosts or level.GhostSpawns or level.ghostSpawns or {}
	for index, ghost in ipairs(ghosts) do
		local spawn = ghost.Spawn or ghost.spawn or ghost.Position or ghost.position or ghost
		local x, y = coord(spawn)
		if x and y then
			table.insert(
				self.GhostStarts,
				{ x = x, y = y, id = ghost.Id or ghost.id or ghost.Name or index, direction = { x = 0, y = -1 } }
			)
		end
	end
	self.PlayerStart = level.PacManSpawn
		or level.PlayerSpawn
		or level.Spawn
		or level.pacManSpawn
		or level.playerSpawn
		or { x = 1, y = 1 }
	local sx, sy = coord(self.PlayerStart)
	self.PlayerStart = { x = sx or 1, y = sy or 1 }
	self.Width = level.Width or level.width or (type(maze) == "table" and type(maze[1]) == "string" and #maze[1])
	self.Height = level.Height or level.height or (type(maze) == "table" and #maze)
end

function Simulation:_isWall(x, y)
	if self.Walls[key(x, y)] then
		return true
	end
	if self.Width and (x < 0 or x >= self.Width) then
		return true
	end
	if self.Height and (y < 0 or y >= self.Height) then
		return true
	end
	local rows = self.LevelData.Rows or self.LevelData.rows
	if rows then
		local row = rows[math.floor(y + 0.5) + 1]
		if not row then
			return true
		end
		local tile = string.sub(row, math.floor(x + 0.5) + 1, math.floor(x + 0.5) + 1)
		return tile == "#" or tile == "X"
	end
	return false
end

function Simulation:_newGhosts()
	local ghosts = {}
	for _, start in ipairs(self.GhostStarts) do
		table.insert(ghosts, { id = start.id, x = start.x, y = start.y, direction = { x = 0, y = -1 }, mode = "chase" })
	end
	return ghosts
end

function Simulation:_resetState(preserveScore)
	local score = if preserveScore and self.State then self.State.Score else 0
	local lives = if preserveScore and self.State then self.State.Lives else (self.LevelData.Lives or DEFAULT_LIVES)
	self.State = {
		Status = "Playing",
		Score = score,
		Lives = lives,
		PacMan = {
			x = self.PlayerStart.x,
			y = self.PlayerStart.y,
			direction = { x = 0, y = 0 },
			desiredDirection = { x = 0, y = 0 },
		},
		Ghosts = self:_newGhosts(),
		Pellets = {},
		PowerPellets = {},
		PowerTimer = 0,
		DeathTimer = 0,
		Time = 0,
	}
	for _, p in ipairs(self.PelletStarts) do
		self.State.Pellets[key(p.x, p.y)] = true
	end
	for _, p in ipairs(self.PowerPelletStarts) do
		self.State.PowerPellets[key(p.x, p.y)] = true
	end
	self:_collectAt(self.State.PacMan.x, self.State.PacMan.y)
end

function Simulation:_collectAt(x, y)
	local state = self.State
	local tile = key(math.floor(x + 0.5), math.floor(y + 0.5))
	if state.Pellets[tile] then
		state.Pellets[tile] = nil
		state.Score += self.LevelData.PelletScore or 10
	end
	if state.PowerPellets[tile] then
		state.PowerPellets[tile] = nil
		state.Score += self.LevelData.PowerPelletScore or 50
		state.PowerTimer = self.LevelData.PowerDuration or DEFAULT_POWER_TIME
	end
	if next(state.Pellets) == nil and next(state.PowerPellets) == nil then
		state.Status = "Won"
	end
end

function Simulation:_move(entity, direction, distance)
	if direction.x == 0 and direction.y == 0 then
		return
	end
	local nx, ny = entity.x + direction.x * distance, entity.y + direction.y * distance
	local row = math.floor(ny + 0.5)
	if self.Width and (nx < -0.5 or nx > self.Width - 0.5) then
		local tunnel = false
		for _, tunnelRow in ipairs(self.LevelData.TunnelRows or {}) do
			if tunnelRow == row then
				tunnel = true
				break
			end
		end
		if tunnel then
			nx = if nx < -0.5 then nx + self.Width else nx - self.Width
		end
	end
	local cx, cy = math.floor(nx + 0.5), math.floor(ny + 0.5)
	if self:_isWall(cx, cy) then
		return
	end
	entity.x, entity.y = nx, ny
	entity.direction = { x = direction.x, y = direction.y }
end

function Simulation:_ghostDirection(ghost)
	local pac = self.State.PacMan
	local dirs = { { x = 0, y = -1 }, { x = -1, y = 0 }, { x = 1, y = 0 }, { x = 0, y = 1 } }
	local best, bestDistance
	for _, direction in ipairs(dirs) do
		local x, y = ghost.x + direction.x, ghost.y + direction.y
		if not self:_isWall(math.floor(x + 0.5), math.floor(y + 0.5)) then
			local distance = math.abs(pac.x - x) + math.abs(pac.y - y)
			if
				bestDistance == nil
				or (if self.State.PowerTimer > 0 then distance > bestDistance else distance < bestDistance)
			then
				best, bestDistance = direction, distance
			end
		end
	end
	return best or ghost.direction
end

function Simulation:_collisions()
	local pac = self.State.PacMan
	for index, ghost in ipairs(self.State.Ghosts) do
		if math.abs(pac.x - ghost.x) + math.abs(pac.y - ghost.y) < 0.55 then
			if self.State.PowerTimer > 0 then
				local spawn = self.GhostStarts[index]
				if spawn then
					ghost.x, ghost.y = spawn.x, spawn.y
				end
				self.State.Score += self.LevelData.GhostScore or DEFAULT_GHOST_EAT_SCORE
			else
				self.State.Lives -= 1
				if self.State.Lives <= 0 then
					self.State.Lives = 0
					self.State.Status = "GameOver"
				else
					self.State.Status = "Dying"
					self.State.DeathTimer = self.LevelData.DeathDuration or 1
				end
				return
			end
		end
	end
end

function Simulation:Step(deltaTime, command)
	local state = self.State
	if type(command) == "table" and (command.RestartPressed or command.Restart) then
		self:_resetState(false)
		return self:GetState()
	end
	if state.Status == "GameOver" or state.Status == "Won" then
		return self:GetState()
	end
	local maxDelta = self.Physics.MaxDelta or 0.05
	local dt = math.max(0, math.min(tonumber(deltaTime) or 0, maxDelta))
	state.Time += dt
	if state.Status == "Dying" then
		state.DeathTimer -= dt
		if state.DeathTimer <= 0 then
			state.PacMan.x, state.PacMan.y = self.PlayerStart.x, self.PlayerStart.y
			state.PacMan.direction = { x = 0, y = 0 }
			state.PacMan.desiredDirection = { x = 0, y = 0 }
			state.Ghosts = self:_newGhosts()
			state.Status = "Playing"
		end
		return self:GetState()
	end
	local pac = state.PacMan
	local desired = directionFrom(command)
	if desired then
		pac.desiredDirection = desired
	end
	local speed = (self.Physics.MoveSpeed or 4) / (self.Physics.GridSize or 1)
	local distance = speed * dt
	if pac.desiredDirection.x ~= 0 or pac.desiredDirection.y ~= 0 then
		self:_move(pac, pac.desiredDirection, distance)
	end
	self:_collectAt(pac.x, pac.y)
	if state.Status == "Won" then
		return self:GetState()
	end
	state.PowerTimer = math.max(0, state.PowerTimer - dt)
	for _, ghost in ipairs(state.Ghosts) do
		local direction = self:_ghostDirection(ghost)
		self:_move(ghost, direction, distance * (self.LevelData.GhostSpeedFactor or 0.72))
	end
	self:_collisions()
	return self:GetState()
end

function Simulation:GetState()
	return self.State
end

function Simulation:Restart()
	self:_resetState(false)
	return self:GetState()
end

return Simulation
