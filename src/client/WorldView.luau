-- Static maze geometry, arcade lighting, and camera framing.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local WorldView = {}
WorldView.__index = WorldView

local FALLBACK_ROWS = {
	"#####################",
	"#.........#.........#",
	"#.##.###..#..###.##.#",
	"#...................#",
	"#.##.#.#####.#.##.#.#",
	"#....#...#...#....#.#",
	"####.### # ###.####.#",
	"   #.#       #.#   #.#",
	"####.# ## ## #.####.#",
	"     . #   # .      .",
	"####.# ##### #.####.#",
	"   #.#       #.#   #.#",
	"####.# ##### #.####.#",
	"#.........#.........#",
	"#.##.###..#..###.##.#",
	"#...#...........#...#",
	"###.#.#.#####.#.#.###",
	"#.....#...#...#.....#",
	"#.#######.#.#######.#",
	"#...................#",
	"#####################",
}

local function rowsFrom(level)
	local source = level
	if type(level) == "table" then
		source = level.Rows or level.rows or level.Layout or level.layout or level.Maze or level.maze or level
	end
	if type(source) ~= "table" then
		return table.clone(FALLBACK_ROWS)
	end

	local rows = {}
	for _, row in ipairs(source) do
		if type(row) == "string" then
			table.insert(rows, row)
		elseif type(row) == "table" then
			local cells = {}
			for _, cell in ipairs(row) do
				table.insert(cells, (cell == true or cell == 1 or cell == "#" or cell == "wall") and "#" or ".")
			end
			table.insert(rows, table.concat(cells))
		end
	end
	if #rows == 0 then
		return table.clone(FALLBACK_ROWS)
	end
	return rows
end

local function isWall(char)
	return char == "#" or char == "W" or char == "X" or char == "1"
end

local function colorFrom(value, fallback)
	if typeof(value) == "Color3" then
		return value
	end
	if type(value) == "table" and #value >= 3 then
		return Color3.fromRGB(value[1], value[2], value[3])
	end
	return fallback
end

local function makePart(parent, name, size, position, color, material, collidable)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = collidable == true
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.Position = position
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function WorldView.new(config, levelData)
	config = config or {}
	local rows = rowsFrom(levelData)
	local width = 0
	for _, row in ipairs(rows) do
		width = math.max(width, #row)
	end

	return setmetatable({
		Config = config,
		Rows = rows,
		Width = width,
		Height = #rows,
		GridSize = (config.Physics and config.Physics.GridSize) or 2,
		Folder = nil,
		Effects = {},
		Camera = nil,
		PreviousCamera = nil,
		PreviousLighting = nil,
	}, WorldView)
end

function WorldView:Build()
	if self.Folder and self.Folder.Parent then
		return self
	end

	local palette = self.Config.Colors or {}
	local floorColor = colorFrom(palette.Background, Color3.fromRGB(12, 14, 28))
	local wallColor = colorFrom(palette.Maze, Color3.fromRGB(40, 48, 82))
	local grid = self.GridSize
	-- Simulation coordinates are one based, so cell (column,row) is at (column,row)*grid.
	local center = Vector3.new((self.Width + 1) * grid / 2, 0, (self.Height + 1) * grid / 2)
	local folder = Instance.new("Folder")
	folder.Name = "PacManWorld"
	folder.Parent = Workspace
	self.Folder = folder

	makePart(
		folder,
		"MidnightFloor",
		Vector3.new(self.Width * grid + 6, 0.5, self.Height * grid + 6),
		center + Vector3.new(0, -0.35, 0),
		floorColor,
		nil,
		true
	)
	for rowIndex, row in ipairs(self.Rows) do
		for column = 1, self.Width do
			local x, z = column * grid, rowIndex * grid
			if isWall(row:sub(column, column)) then
				makePart(
					folder,
					"MazeWall",
					Vector3.new(grid * 0.94, 0.62, grid * 0.94),
					Vector3.new(x, 0.26, z),
					wallColor,
					Enum.Material.Neon,
					true
				)
				makePart(
					folder,
					"WallCap",
					Vector3.new(grid * 0.70, 0.08, grid * 0.70),
					Vector3.new(x, 0.61, z),
					Color3.fromRGB(88, 145, 255),
					nil,
					false
				)
			else
				makePart(
					folder,
					"MazeTile",
					Vector3.new(grid, 0.12, grid),
					Vector3.new(x, -0.05, z),
					floorColor,
					nil,
					true
				)
			end
		end
	end

	self.PreviousLighting = {
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		Brightness = Lighting.Brightness,
		ClockTime = Lighting.ClockTime,
	}
	for _, name in ipairs({ "PacManAtmosphere", "PacManBloom", "PacManColorGrade" }) do
		local existing = Lighting:FindFirstChild(name)
		if existing then
			existing:Destroy()
		end
	end
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "PacManAtmosphere"
	atmosphere.Color = Color3.fromRGB(102, 122, 255)
	atmosphere.Decay = Color3.fromRGB(18, 22, 58)
	atmosphere.Density = 0.16
	atmosphere.Glare = 0.12
	atmosphere.Haze = 0.55
	atmosphere.Parent = Lighting
	table.insert(self.Effects, atmosphere)
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "PacManBloom"
	bloom.Intensity = 0.32
	bloom.Size = 20
	bloom.Threshold = 1.2
	bloom.Parent = Lighting
	table.insert(self.Effects, bloom)
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "PacManColorGrade"
	grade.Brightness = -0.01
	grade.Contrast = 0.1
	grade.Saturation = 0.1
	grade.TintColor = Color3.fromRGB(218, 225, 255)
	grade.Parent = Lighting
	table.insert(self.Effects, grade)
	Lighting.Ambient = Color3.fromRGB(78, 87, 142)
	Lighting.OutdoorAmbient = Color3.fromRGB(35, 40, 90)
	Lighting.Brightness = 2
	Lighting.ClockTime = 0

	local camera = Workspace.CurrentCamera
	if camera then
		self.Camera = camera
		self.PreviousCamera = { Type = camera.CameraType, CFrame = camera.CFrame, FieldOfView = camera.FieldOfView }
		local settings = self.Config.Camera or {}
		local baseHeight = settings.Height or 34
		local baseOffset = settings.OffsetZ or 26
		local baseDistance = math.sqrt(baseHeight * baseHeight + baseOffset * baseOffset)
		local viewport = camera.ViewportSize
		local aspect = if viewport.Y > 0 then viewport.X / viewport.Y else 16 / 9
		local fov = settings.FieldOfView or 55
		local halfWidth = self.Width * grid * 0.5 + grid
		local halfDepth = self.Height * grid * 0.5 + grid
		local requiredHalfSpan = math.max(halfDepth, halfWidth / math.max(aspect, 0.5))
		local fitDistance = requiredHalfSpan / math.tan(math.rad(fov) * 0.5) * 1.08
		local scale = math.max(1, fitDistance / baseDistance)
		local height = baseHeight * scale
		local zOffset = baseOffset * scale
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = fov
		camera.CFrame = CFrame.lookAt(center + Vector3.new(0, height, zOffset), center)
	end
	return self
end

function WorldView:Update(_state, _deltaTime)
	-- Geometry and camera framing are static for this game.
end

function WorldView:Destroy()
	if self.Folder then
		self.Folder:Destroy()
		self.Folder = nil
	end
	for _, effect in ipairs(self.Effects) do
		if effect.Parent then
			effect:Destroy()
		end
	end
	self.Effects = {}
	if self.PreviousLighting then
		Lighting.Ambient = self.PreviousLighting.Ambient
		Lighting.OutdoorAmbient = self.PreviousLighting.OutdoorAmbient
		Lighting.Brightness = self.PreviousLighting.Brightness
		Lighting.ClockTime = self.PreviousLighting.ClockTime
	end
	if self.Camera and self.Camera.Parent and self.PreviousCamera then
		self.Camera.CameraType = self.PreviousCamera.Type
		self.Camera.CFrame = self.PreviousCamera.CFrame
		self.Camera.FieldOfView = self.PreviousCamera.FieldOfView
	end
end

return WorldView
