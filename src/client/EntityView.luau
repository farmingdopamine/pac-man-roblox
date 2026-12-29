-- Converts simulation state into Pac-Man, ghost, collectible, and effect visuals.
local Workspace = game:GetService("Workspace")

local EntityView = {}
EntityView.__index = EntityView

local function color(value, fallback)
	if typeof(value) == "Color3" then
		return value
	end
	if type(value) == "table" and #value >= 3 then
		return Color3.fromRGB(value[1], value[2], value[3])
	end
	return fallback
end

local function part(parent, name, shape, size, tint, material)
	local object = Instance.new("Part")
	object.Name = name
	object.Shape = shape
	object.Size = size
	object.Color = tint
	object.Material = material or Enum.Material.Neon
	object.Anchored = true
	object.CanCollide = false
	object.CanTouch = false
	object.CanQuery = false
	object.CastShadow = false
	object.TopSurface = Enum.SurfaceType.Smooth
	object.BottomSurface = Enum.SurfaceType.Smooth
	object.Parent = parent
	return object
end

local function get(object, ...)
	if type(object) ~= "table" then
		return nil
	end
	for index = 1, select("#", ...) do
		local value = object[select(index, ...)]
		if value ~= nil then
			return value
		end
	end
	return nil
end

local function xy(value)
	if typeof(value) == "Vector3" then
		return value.X, value.Z
	end
	if type(value) == "table" then
		return tonumber(value.x or value.X or value[1]), tonumber(value.y or value.Y or value.z or value.Z or value[2])
	end
	return nil, nil
end

local function angle(direction)
	if type(direction) == "string" then
		local headings = { Right = 0, Down = math.pi / 2, Left = math.pi, Up = -math.pi / 2 }
		return headings[direction] or 0
	end
	local x, y = xy(direction)
	if not x or (x == 0 and y == 0) then
		return 0
	end
	return math.atan2(y, x)
end

local function values(source)
	if type(source) ~= "table" then
		return {}
	end
	if #source > 0 then
		return source
	end
	local result = {}
	for key, value in pairs(source) do
		if type(value) == "table" then
			table.insert(result, {
				id = value.id or value.Id or key,
				position = value.position or value.Position or value.pos or value.Pos or value,
			})
		elseif value == true then
			local x, y = tostring(key):match("^(-?%d+),(-?%d+)$")
			if x and y then
				table.insert(result, { id = key, x = tonumber(x), y = tonumber(y) })
			end
		end
	end
	return result
end

local function cell(raw, fallbackId)
	if type(raw) ~= "table" then
		return nil
	end
	local position = get(raw, "position", "Position", "pos", "Pos") or raw
	local x, y = xy(position)
	if x == nil or y == nil then
		return nil
	end
	return { id = get(raw, "id", "Id") or fallbackId, x = x, y = y }
end

function EntityView.new(config, levelData, worldView)
	local suppliedFolder = typeof(config) == "Instance" and config:IsA("Folder") and config or nil
	if suppliedFolder then
		worldView = levelData
		levelData = nil
		config = {}
	end
	config = config or {}
	local physics = config.Physics or {}
	local gridSize = physics.GridSize or (levelData and levelData.TileSize) or 2
	local width = worldView and worldView.Width or (levelData and levelData.Width) or 0
	local height = worldView and worldView.Height or (levelData and levelData.Height) or 0
	local folder = Instance.new("Folder")
	folder.Name = "PacManEntities"
	folder.Parent = suppliedFolder or (worldView and worldView.Folder) or Workspace
	local palette = config.Colors or {}
	return setmetatable({
		Folder = folder,
		GridSize = gridSize,
		WorldCoordinates = suppliedFolder ~= nil,
		CenterX = math.max(width - 1, 0) * gridSize / 2,
		CenterZ = math.max(height - 1, 0) * gridSize / 2,
		Colors = {
			PacMan = color(palette.PacMan, Color3.fromRGB(255, 209, 92)),
			Ghost = color(palette.Ghost, Color3.fromRGB(255, 92, 122)),
			Pellet = color(palette.Pellet, Color3.fromRGB(255, 240, 180)),
			Power = color(palette.PowerPellet, Color3.new(1, 1, 1)),
			Effect = color(palette.Effect, Color3.fromRGB(105, 220, 255)),
		},
		Pellets = {},
		PowerPellets = {},
		Ghosts = {},
		Effects = {},
		EffectPool = {},
		SeenEffects = {},
	}, EntityView)
end

function EntityView:_position(point, y)
	local x, z = xy(point)
	if x == nil or z == nil then
		return nil
	end
	-- Simulation actor and collectible coordinates are zero-based maze cells.
	if self.WorldCoordinates then
		return Vector3.new(x, y or 0.48, z)
	end
	return Vector3.new(x * self.GridSize - self.CenterX, y or 0.48, z * self.GridSize - self.CenterZ)
end

function EntityView:_actor()
	local model = Instance.new("Model")
	model.Name = "PacMan"
	model.Parent = self.Folder
	return {
		Model = model,
		Body = part(model, "Body", Enum.PartType.Ball, Vector3.new(1.45, 1.45, 1.45), self.Colors.PacMan),
		Mouth = part(
			model,
			"Mouth",
			Enum.PartType.Wedge,
			Vector3.new(0.68, 0.74, 0.76),
			Color3.fromRGB(12, 14, 28),
			Enum.Material.SmoothPlastic
		),
	}
end

function EntityView:_ghost(id)
	local model = Instance.new("Model")
	model.Name = "Ghost_" .. tostring(id)
	model.Parent = self.Folder
	local eyeLeft = part(
		model,
		"EyeLeft",
		Enum.PartType.Ball,
		Vector3.new(0.38, 0.4, 0.17),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic
	)
	local eyeRight = part(
		model,
		"EyeRight",
		Enum.PartType.Ball,
		Vector3.new(0.38, 0.4, 0.17),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic
	)
	local pupilLeft = part(
		model,
		"PupilLeft",
		Enum.PartType.Ball,
		Vector3.new(0.16, 0.2, 0.1),
		Color3.fromRGB(36, 92, 230),
		Enum.Material.SmoothPlastic
	)
	local pupilRight = part(
		model,
		"PupilRight",
		Enum.PartType.Ball,
		Vector3.new(0.16, 0.2, 0.1),
		Color3.fromRGB(36, 92, 230),
		Enum.Material.SmoothPlastic
	)
	return {
		Model = model,
		Body = part(model, "Body", Enum.PartType.Ball, Vector3.new(1.3, 1.35, 1.3), self.Colors.Ghost),
		Skirt = part(model, "Skirt", Enum.PartType.Cylinder, Vector3.new(1.3, 0.62, 1.3), self.Colors.Ghost),
		Eyes = { eyeLeft, eyeRight, pupilLeft, pupilRight },
		Color = self.Colors.Ghost,
	}
end

function EntityView:Build()
	if not self.Player then
		self.Player = self:_actor()
	end
end

function EntityView:_collectibles(state)
	local function draw(source, storage, label, size, tint, y)
		local active = {}
		for index, item in ipairs(values(source)) do
			local point = cell(item, index)
			if point then
				local id = point.id or index
				active[id] = true
				local object = storage[id]
				if not object then
					object = part(self.Folder, label, Enum.PartType.Ball, size, tint)
					storage[id] = object
				end
				object.CFrame = CFrame.new(self:_position(point, y))
				object.Transparency = 0
			end
		end
		for id, object in pairs(storage) do
			if not active[id] then
				object.Transparency = 1
			end
		end
	end
	draw(
		get(state, "Pellets", "pellets", "RemainingPellets"),
		self.Pellets,
		"Pellet",
		Vector3.new(0.34, 0.34, 0.34),
		self.Colors.Pellet,
		0.35
	)
	draw(
		get(state, "PowerPellets", "powerPellets", "RemainingPowerPellets"),
		self.PowerPellets,
		"PowerPellet",
		Vector3.new(0.78, 0.78, 0.78),
		self.Colors.Power,
		0.42
	)
	local pulse = 0.82 + 0.18 * math.sin(os.clock() * 6)
	for _, object in pairs(self.PowerPellets) do
		if object.Transparency < 1 then
			object.Size = Vector3.new(0.78, 0.78, 0.78) * pulse
		end
	end
end

function EntityView:_drawGhosts(state)
	local active = {}
	for index, data in ipairs(values(get(state, "Ghosts", "ghosts", "Enemies"))) do
		local id = get(data, "id", "Id", "name", "Name") or index
		local position = get(data, "position", "Position", "pos", "Pos") or data
		local world = self:_position(position, 0.7)
		if world then
			active[id] = true
			local ghost = self.Ghosts[id]
			if not ghost then
				ghost = self:_ghost(id)
				self.Ghosts[id] = ghost
			end
			local transform = CFrame.new(world)
				* CFrame.Angles(0, -angle(get(data, "direction", "Direction")) - math.pi / 2, 0)
			ghost.Body.CFrame = transform * CFrame.new(0, 0.18, 0)
			ghost.Skirt.CFrame = transform * CFrame.new(0, -0.37, 0) * CFrame.Angles(0, 0, math.pi / 2)
			local frightened = get(data, "frightened", "Frightened") == true
				or (tonumber(get(state, "PowerTimer", "powerTimer", "poweredFor")) or 0) > 0
			local tint = if frightened then Color3.fromRGB(64, 112, 255) else ghost.Color
			ghost.Body.Color = tint
			ghost.Skirt.Color = tint
			local left, right = transform * CFrame.new(-0.25, 0.28, -0.55), transform * CFrame.new(0.25, 0.28, -0.55)
			ghost.Eyes[1].CFrame, ghost.Eyes[2].CFrame = left, right
			ghost.Eyes[3].CFrame, ghost.Eyes[4].CFrame =
				left * CFrame.new(0, -0.02, -0.11), right * CFrame.new(0, -0.02, -0.11)
		end
	end
	for id, ghost in pairs(self.Ghosts) do
		if not active[id] then
			ghost.Model:Destroy()
			self.Ghosts[id] = nil
		end
	end
end

function EntityView:_drawEffects(state, dt)
	local visible = {}
	for index, data in ipairs(values(get(state, "Effects", "effects"))) do
		local id = get(data, "id", "Id") or index
		visible[id] = true
		if not self.SeenEffects[id] then
			local world = self:_position(get(data, "position", "Position", "pos", "Pos") or data, 0.7)
			if world then
				local object = table.remove(self.EffectPool)
					or part(
						self.Folder,
						"PooledEffect",
						Enum.PartType.Ball,
						Vector3.new(0.35, 0.35, 0.35),
						self.Colors.Effect
					)
				object.Transparency = 0
				object.CFrame = CFrame.new(world)
				table.insert(
					self.Effects,
					{ Part = object, Age = 0, Duration = tonumber(get(data, "duration", "Duration")) or 0.35 }
				)
			end
		end
	end
	self.SeenEffects = visible
	for index = #self.Effects, 1, -1 do
		local entry = self.Effects[index]
		entry.Age += dt
		local alpha = math.clamp(entry.Age / entry.Duration, 0, 1)
		entry.Part.Size = Vector3.new(0.35, 0.35, 0.35) * (1 + alpha * 2)
		entry.Part.Transparency = alpha
		if alpha >= 1 then
			table.insert(self.EffectPool, entry.Part)
			table.remove(self.Effects, index)
		end
	end
end

function EntityView:Update(state, deltaTime)
	self:Build()
	state = state or {}
	local player = get(state, "PacMan", "pacman", "Player", "player") or state
	local world = self:_position(get(player, "position", "Position", "pos", "Pos") or player, 0.72)
	if world then
		local transform = CFrame.new(world)
			* CFrame.Angles(0, -angle(get(player, "direction", "Direction")) - math.pi / 2, 0)
		self.Player.Body.CFrame = transform
		self.Player.Mouth.Transparency = if math.abs(math.sin(os.clock() * 12)) > 0.25 then 0 else 1
		self.Player.Mouth.CFrame = transform * CFrame.new(0, 0, -0.52) * CFrame.Angles(0, 0, math.rad(45))
	end
	self:_collectibles(state)
	self:_drawGhosts(state)
	self:_drawEffects(state, deltaTime or 0)
end

function EntityView:Destroy()
	if self.Folder then
		self.Folder:Destroy()
		self.Folder = nil
	end
end

return EntityView
