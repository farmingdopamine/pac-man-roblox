-- Client composition root. The shared simulation owns gameplay state; this
-- script adapts that state to the client presentation modules.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LevelData = require(Shared:WaitForChild("LevelData"))
local Simulation = require(Shared:WaitForChild("Simulation"))

local Client = script.Parent
local WorldView = require(Client:WaitForChild("WorldView"))
local EntityView = require(Client:WaitForChild("EntityView"))
local HudView = require(Client:WaitForChild("HudView"))
local Input = require(Client:WaitForChild("Input"))
local Audio = require(Client:WaitForChild("Audio"))

local gridSize = (Config.Physics and Config.Physics.GridSize) or 2
local physicsConfig = Config.Physics or {}
local rows = LevelData.Rows or LevelData.rows or {}
local width = LevelData.Width or LevelData.width or 0
for _, row in ipairs(rows) do
	width = math.max(width, #row)
end
local function toSimulationPosition(position)
	return {
		x = position.x or position.X or position[1],
		y = position.y or position.Y or position[2],
	}
end

local function toSimulationLevel(level)
	local converted = {
		Rows = level.Rows or level.rows or level.Layout or level.layout,
		Width = level.Width or level.width,
		Height = level.Height or level.height,
		PlayerSpawn = toSimulationPosition(level.PlayerSpawn or level.playerSpawn or { x = 2, y = 2 }),
		Ghosts = {},
		-- Simulation reads collectibles from Rows. Passing these lists as well
		-- would add every collectible twice.
		PelletScore = level.PelletScore or Config.PelletScore,
		PowerPelletScore = level.PowerPelletScore or Config.PowerPelletScore,
		GhostScore = level.GhostScore or Config.GhostScore,
		PowerDuration = level.PowerDuration or Config.PowerDuration,
		DeathDuration = level.DeathDuration or Config.DeathPause,
		GhostSpeedFactor = level.GhostSpeedFactor or Config.GhostSpeedFactor,
		Lives = level.Lives or Config.StartingLives,
	}
	for _, ghost in ipairs(level.GhostSpawns or level.ghosts or level.ghostSpawns or {}) do
		local spawn = toSimulationPosition(ghost)
		spawn.Id = ghost.Id or ghost.id or ghost.Name or ghost.name
		spawn.Direction = ghost.Direction or ghost.direction
		table.insert(converted.Ghosts, spawn)
	end
	return converted
end

local function toWorldPosition(position)
	return {
		-- EntityView owns grid-to-world placement and expects zero-based cells.
		x = (position.x or position.X or 1) - 1,
		y = (position.y or position.Y or 1) - 1,
	}
end

local function visualState(state)
	local actor = state.PacMan or state.Player or state.player or {}
	local player = toWorldPosition(actor)
	player.direction = actor.direction or actor.Direction

	local ghosts = {}
	for index, ghost in ipairs(state.Ghosts or state.ghosts or {}) do
		local position = toWorldPosition(ghost)
		position.id = ghost.id or ghost.Id or ("ghost" .. tostring(index))
		position.direction = ghost.direction or ghost.Direction
		position.frightened = (state.PowerTimer or state.poweredFor or 0) > 0
		position.respawning = (ghost.respawn or ghost.Respawn or 0) > 0
		table.insert(ghosts, position)
	end

	local pellets = {}
	for key in pairs(state.Pellets or state.pellets or {}) do
		local x, y = string.match(tostring(key), "^([^,]+),([^,]+)$")
		if x and y then
			local position = toWorldPosition({ x = tonumber(x), y = tonumber(y) })
			position.id = "pellet_" .. key
			table.insert(pellets, position)
		end
	end
	local powerPellets = {}
	for key in pairs(state.PowerPellets or state.powerPellets or {}) do
		local x, y = string.match(tostring(key), "^([^,]+),([^,]+)$")
		if x and y then
			local position = toWorldPosition({ x = tonumber(x), y = tonumber(y) })
			position.id = "power_" .. key
			table.insert(powerPellets, position)
		end
	end

	return {
		player = player,
		ghosts = ghosts,
		pellets = pellets,
		powerPellets = powerPellets,
		score = state.Score or state.score or 0,
		lives = state.Lives or state.lives or 0,
		phase = string.lower(tostring(state.Status or state.Phase or state.phase or "playing")),
		poweredFor = state.PowerTimer or state.poweredFor or 0,
		won = string.lower(tostring(state.Status or state.Phase or state.phase or "")) == "won",
		gameOver = string.lower(tostring(state.Status or state.Phase or state.phase or "")) == "gameover",
	}
end

local function simulationConfig(config)
	local physics = config.Physics or {}
	return {
		Physics = {
			MoveSpeed = physics.MoveSpeed or 8,
			GridSize = gridSize,
			MaxDelta = physics.MaxDelta or 0.05,
		},
	}
end

local player = Players.LocalPlayer
local worldView = WorldView.new(Config, LevelData)
worldView:Build()

local entityView = EntityView.new(Config, LevelData, worldView)
local hudView = HudView.new(player, Config)
local input = Input.new()
local audio = Audio.new(Config.Audio)
local simulation = Simulation.new(toSimulationLevel(LevelData), simulationConfig(Config))

local paused = false
local stopped = false
local renderConnection

local function destroyIfSupported(object)
	if object and type(object.Destroy) == "function" then
		object:Destroy()
	end
end

local function stop()
	if stopped then
		return
	end
	stopped = true

	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end

	-- Views are released before the world they are parented to.
	destroyIfSupported(audio)
	destroyIfSupported(input)
	destroyIfSupported(hudView)
	destroyIfSupported(entityView)
	destroyIfSupported(worldView)
end

local function render(deltaTime)
	local frameTime = math.max(0, math.min(deltaTime, physicsConfig.MaxDelta or 0.05))
	local command = input:Update()
	local simulationState = simulation:GetState()
	local status = simulationState.Status or simulationState.Phase or "Playing"
	local finished = status == "GameOver" or status == "Won"

	if command.PausePressed and not finished then
		paused = not paused
		hudView:SetPaused(paused)
	end

	if not paused then
		local direction = command.Direction
		local requestedDirection = direction and { x = direction.X, y = direction.Y } or nil
		simulation:Step(frameTime, { Direction = requestedDirection })
	end

	local state = visualState(simulation:GetState())
	entityView:Update(state, frameTime)
	hudView:Update(state, frameTime)
	audio:Update(simulation:GetState())
end

entityView:Update(visualState(simulation:GetState()), 0)
hudView:Build()
hudView:Update(visualState(simulation:GetState()), 0)
audio:Play()
audio:Update(simulation:GetState())

renderConnection = RunService.RenderStepped:Connect(render)
script.Destroying:Connect(stop)
