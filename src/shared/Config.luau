local Config = {
	Physics = {
		MoveSpeed = 8,
		GridSize = 2,
		PlayerRadius = 0.6,
		MaxDelta = 0.05,
	},
	Camera = { Height = 34, OffsetZ = 26, FieldOfView = 55 },
	Colors = {
		Background = { 12, 14, 28 },
		Maze = { 40, 48, 82 },
		PacMan = { 255, 209, 92 },
		Ghost = { 255, 92, 122 },
		Pellet = { 255, 240, 180 },
	},
}

return Config
