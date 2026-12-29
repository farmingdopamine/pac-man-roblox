local Simulation = require("../src/shared/Simulation")

local function equal(actual, expected, label)
	assert(actual == expected, string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
end

local function fixture(overrides)
	local level = {
		Width = 7,
		Height = 5,
		Rows = { "#######", "#     #", "#     #", "#     #", "#######" },
		PlayerSpawn = { X = 1, Y = 1 },
		Pellets = { { X = 2, Y = 1 }, { X = 5, Y = 3 } },
		PowerPellets = { { X = 3, Y = 1 } },
		GhostSpawns = {},
	}
	for name, value in pairs(overrides or {}) do
		level[name] = value
	end
	return Simulation.new(level, { Physics = { MoveSpeed = 2, GridSize = 1, MaxDelta = 0.5 } })
end

do
	local sim = fixture()
	local state = sim:Step(0.5, { Direction = { X = 1, Y = 0 } })
	equal(state.PacMan.x, 2, "Pac-Man moves one cell")
	equal(state.Score, 10, "pellet adds score")
	equal(state.Pellets["2,1"], nil, "pellet is removed")
	state = sim:Step(0.5, { Direction = { X = 1, Y = 0 } })
	equal(state.PacMan.x, 3, "Pac-Man reaches power pellet")
	equal(state.Score, 60, "power pellet adds score")
	assert(state.PowerTimer > 0, "power pellet activates timer")
	state = sim:Step(0.5, { Direction = { X = 0, Y = 1 } })
	equal(state.PacMan.y, 2, "Pac-Man turns")
	sim:Restart()
	state = sim:GetState()
	equal(state.PacMan.x, 1, "restart restores player")
	equal(state.Score, 0, "restart clears score")
	equal(state.Lives, 3, "restart restores lives")
	equal(state.Pellets["2,1"], true, "restart restores pellets")
	equal(state.PowerPellets["3,1"], true, "restart restores power pellets")
end

do
	local sim = fixture({ Rows = { "#######", "# #   #", "#     #", "#     #", "#######" } })
	local state = sim:Step(0.5, { Direction = { X = 1, Y = 0 } })
	equal(state.PacMan.x, 1, "wall blocks movement")
	state = sim:Step(10, {})
	equal(state.Time, 1, "delta is capped deterministically")
end

do
	local sim = fixture({
		Rows = { "#######", "       ", "#     #", "#     #", "#######" },
		PlayerSpawn = { X = 0, Y = 1 },
		Pellets = { { X = 5, Y = 3 } },
		PowerPellets = {},
		TunnelRows = { 1 },
	})
	local state = sim:Step(0.5, { Direction = { X = -1, Y = 0 } })
	equal(state.PacMan.x, 6, "tunnel wraps across the maze")
end

do
	local sim = fixture({
		Pellets = { { X = 5, Y = 3 } },
		PowerPellets = {},
		GhostSpawns = { { X = 1, Y = 1 } },
		DeathDuration = 0.2,
	})
	local state = sim:Step(0.1, {})
	equal(state.Lives, 2, "ghost collision costs a life")
	equal(state.Status, "Dying", "collision starts death pause")
	state = sim:Step(0.5, {})
	state = sim:Step(0.5, {})
	equal(state.Status, "Playing", "player respawns after death pause")
	equal(state.PacMan.x, 1, "respawn returns to player start")
	sim:Restart()
	equal(sim:GetState().Lives, 3, "restart restores lives")
	equal(sim:GetState().Score, 0, "restart clears score")
end

do
	local sim = fixture({
		Pellets = { { X = 5, Y = 3 } },
		PowerPellets = { { X = 1, Y = 1 } },
		GhostSpawns = { { X = 1, Y = 1 } },
	})
	local state = sim:Step(0.1, {})
	equal(state.Lives, 3, "power pellet protects Pac-Man")
	equal(state.Score, 250, "eating ghost adds score")
	assert(state.PowerTimer > 0, "power timer remains active")
end

do
	local sim = fixture({
		Lives = 1,
		Pellets = { { X = 5, Y = 3 } },
		PowerPellets = {},
		GhostSpawns = { { X = 1, Y = 1 } },
	})
	local state = sim:Step(0.1, {})
	equal(state.Lives, 0, "final collision consumes last life")
	equal(state.Status, "GameOver", "last life ends the run")
	state = sim:Step(0.1, { RestartPressed = true })
	equal(state.Status, "Playing", "restart command leaves game over")
	equal(state.Lives, 1, "restart restores configured lives")
	equal(state.Score, 0, "restart clears score")
end

do
	local sim = fixture({ Pellets = { { X = 5, Y = 3 } }, PowerPellets = {}, GhostSpawns = { { X = 4, Y = 2 } } })
	local other = fixture({ Pellets = { { X = 5, Y = 3 } }, PowerPellets = {}, GhostSpawns = { { X = 4, Y = 2 } } })
	for _ = 1, 5 do
		sim:Step(0.1, {})
		other:Step(0.1, {})
	end
	equal(sim:GetState().Ghosts[1].x, other:GetState().Ghosts[1].x, "ghost path is deterministic")
	equal(sim:GetState().Ghosts[1].y, other:GetState().Ghosts[1].y, "ghost path is deterministic")
	assert(sim:GetState().Ghosts[1].x < 4 or sim:GetState().Ghosts[1].y < 2, "ghost moves toward Pac-Man")
end

do
	local sim = fixture({
		Lives = 1,
		DeathDuration = 0.1,
		Pellets = { { X = 5, Y = 3 } },
		PowerPellets = {},
		GhostSpawns = { { X = 1, Y = 1 } },
	})
	local state = sim:Step(0.1, {})
	equal(state.Status, "GameOver", "last collision ends the game")
	equal(state.Lives, 0, "game over has no remaining lives")
	state = sim:Step(0.1, {})
	equal(state.Status, "GameOver", "game over is stable until restart")
	sim:Step(0, { RestartPressed = true })
	equal(sim:GetState().Status, "Playing", "restart returns to play")
end

print("simulation tests passed")
