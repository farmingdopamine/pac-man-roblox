-- Collects keyboard, gamepad, and on-screen touch controls for the simulation.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Input = {}
Input.__index = Input

local ACTIONS = {
	Up = { Enum.KeyCode.W, Enum.KeyCode.Up, Enum.KeyCode.DPadUp },
	Down = { Enum.KeyCode.S, Enum.KeyCode.Down, Enum.KeyCode.DPadDown },
	Left = { Enum.KeyCode.A, Enum.KeyCode.Left, Enum.KeyCode.DPadLeft },
	Right = { Enum.KeyCode.D, Enum.KeyCode.Right, Enum.KeyCode.DPadRight },
}

local TOUCH_ACTIONS = {
	{ Name = "PacManUp", Label = "▲", Position = UDim2.new(0, 92, 1, -174), Direction = "Up" },
	{ Name = "PacManDown", Label = "▼", Position = UDim2.new(0, 92, 1, -74), Direction = "Down" },
	{ Name = "PacManLeft", Label = "◀", Position = UDim2.new(0, 42, 1, -124), Direction = "Left" },
	{ Name = "PacManRight", Label = "▶", Position = UDim2.new(0, 142, 1, -124), Direction = "Right" },
}

local function directionForKey(keyCode)
	for direction, keyCodes in pairs(ACTIONS) do
		for _, candidate in ipairs(keyCodes) do
			if keyCode == candidate then
				return direction
			end
		end
	end
	return nil
end

local function vectorForDirection(direction)
	if direction == "Up" then
		return Vector2.new(0, -1)
	end
	if direction == "Down" then
		return Vector2.new(0, 1)
	end
	if direction == "Left" then
		return Vector2.new(-1, 0)
	end
	if direction == "Right" then
		return Vector2.new(1, 0)
	end
	return nil
end

local DIRECTIONS = { "Up", "Down", "Left", "Right" }

function Input.new()
	local self = setmetatable({
		Held = {},
		LastDirection = nil,
		PauseQueued = false,
		AbilityQueued = false,
		Connections = {},
		TouchGui = nil,
	}, Input)

	table.insert(
		self.Connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed or UserInputService:GetFocusedTextBox() then
				return
			end
			local direction = directionForKey(input.KeyCode)
			if direction then
				self.Held[direction] = true
				self.LastDirection = direction
			elseif
				input.KeyCode == Enum.KeyCode.Escape
				or input.KeyCode == Enum.KeyCode.P
				or input.KeyCode == Enum.KeyCode.ButtonStart
			then
				self.PauseQueued = true
			elseif input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonX then
				self.AbilityQueued = true
			end
		end)
	)
	table.insert(
		self.Connections,
		UserInputService.InputEnded:Connect(function(input)
			local direction = directionForKey(input.KeyCode)
			if direction then
				self.Held[direction] = nil
			end
		end)
	)
	table.insert(
		self.Connections,
		UserInputService.InputChanged:Connect(function(input, processed)
			if processed or input.KeyCode ~= Enum.KeyCode.Thumbstick1 then
				return
			end
			local x, y = input.Position.X, input.Position.Y
			if math.max(math.abs(x), math.abs(y)) < 0.45 then
				self.StickDirection = nil
				return
			end
			local direction
			if math.abs(x) > math.abs(y) then
				direction = if x < 0 then "Left" else "Right"
			else
				direction = if y > 0 then "Up" else "Down"
			end
			if direction ~= self.StickDirection then
				self.StickDirection = direction
				self.LastDirection = direction
			end
		end)
	)

	if UserInputService.TouchEnabled then
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local screenGui = Instance.new("ScreenGui")
		screenGui.Name = "PacManTouchControls"
		screenGui.ResetOnSpawn = false
		screenGui.DisplayOrder = 10
		screenGui.Parent = playerGui
		self.TouchGui = screenGui
		for _, touchAction in ipairs(TOUCH_ACTIONS) do
			local button = Instance.new("TextButton")
			button.Name = touchAction.Name
			button.AnchorPoint = Vector2.new(0.5, 0.5)
			button.Position = touchAction.Position
			button.Size = UDim2.fromOffset(58, 58)
			button.BackgroundColor3 = Color3.fromRGB(24, 34, 72)
			button.BackgroundTransparency = 0.18
			button.TextColor3 = Color3.fromRGB(255, 255, 255)
			button.Text = touchAction.Label
			button.TextScaled = true
			button.Font = Enum.Font.GothamBold
			button.AutoButtonColor = true
			button.Parent = screenGui
			local direction = touchAction.Direction
			table.insert(
				self.Connections,
				button.InputBegan:Connect(function(input)
					if
						input.UserInputType == Enum.UserInputType.Touch
						or input.UserInputType == Enum.UserInputType.MouseButton1
					then
						self.Held[direction] = true
						self.LastDirection = direction
					end
				end)
			)
			table.insert(
				self.Connections,
				button.InputEnded:Connect(function(input)
					if
						input.UserInputType == Enum.UserInputType.Touch
						or input.UserInputType == Enum.UserInputType.MouseButton1
					then
						self.Held[direction] = nil
					end
				end)
			)
		end
	end

	return self
end

function Input:Update()
	local direction = self.LastDirection
	if direction and not self.Held[direction] and direction ~= self.StickDirection then
		direction = nil
		self.LastDirection = nil
	end
	if not direction then
		for _, candidate in ipairs(DIRECTIONS) do
			if self.Held[candidate] then
				direction = candidate
				self.LastDirection = candidate
				break
			end
		end
	end

	local command = {
		Direction = vectorForDirection(direction),
		PausePressed = self.PauseQueued,
		AbilityPressed = self.AbilityQueued,
	}
	self.PauseQueued = false
	self.AbilityQueued = false
	return command
end

function Input:Destroy()
	for _, connection in ipairs(self.Connections) do
		connection:Disconnect()
	end
	if self.TouchGui then
		self.TouchGui:Destroy()
	end
	table.clear(self.Connections)
	table.clear(self.Held)
end

return Input
