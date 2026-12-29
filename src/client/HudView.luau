-- Arcade-style HUD for score, remaining lives, pause, and round completion.
local HudView = {}
HudView.__index = HudView

local function colorFrom(values, fallback)
	if type(values) == "table" and #values >= 3 then
		return Color3.fromRGB(values[1], values[2], values[3])
	end
	return fallback
end

local function firstNumber(source, keys, default)
	if type(source) ~= "table" then
		return default
	end
	for _, key in ipairs(keys) do
		local value = source[key]
		if type(value) == "number" then
			return value
		end
	end
	return default
end

local function makeLabel(parent, name, text, size, position, fontSize, color)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Size = size
	label.Position = position
	label.Font = Enum.Font.Arcade
	label.Text = text
	label.TextColor3 = color
	label.TextSize = fontSize
	label.TextStrokeColor3 = Color3.fromRGB(4, 5, 15)
	label.TextStrokeTransparency = 0.2
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.ZIndex = 2
	label.Parent = parent
	return label
end

function HudView.new(player, config)
	local self = setmetatable({}, HudView)
	self.Player = player
	self.Config = config or {}
	self.Paused = false
	self.Finished = false
	self.Gui = nil
	return self
end

function HudView:Build()
	if self.Gui then
		return
	end

	local playerGui = self.Player:WaitForChild("PlayerGui")
	local colors = self.Config.Colors or {}
	local background = colorFrom(colors.Background, Color3.fromRGB(12, 14, 28))
	local maze = colorFrom(colors.Maze, Color3.fromRGB(40, 48, 82))
	local pacman = colorFrom(colors.PacMan, Color3.fromRGB(255, 209, 92))
	local gui = Instance.new("ScreenGui")
	gui.Name = "PacManHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	self.Gui = gui

	local top = Instance.new("Frame")
	top.Name = "ScorePanel"
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 12)
	top.Size = UDim2.new(0.72, 0, 0, 48)
	top.BackgroundColor3 = background
	top.BackgroundTransparency = 0.16
	top.BorderSizePixel = 0
	top.ZIndex = 1
	top.Parent = gui
	local topConstraint = Instance.new("UISizeConstraint")
	topConstraint.MinSize = Vector2.new(300, 48)
	topConstraint.MaxSize = Vector2.new(680, 48)
	topConstraint.Parent = top
	local stroke = Instance.new("UIStroke")
	stroke.Color = maze
	stroke.Thickness = 2
	stroke.Transparency = 0.12
	stroke.Parent = top

	makeLabel(
		top,
		"ScoreTitle",
		"1UP",
		UDim2.new(0.28, 0, 1, 0),
		UDim2.new(0, 18, 0, 0),
		16,
		Color3.fromRGB(255, 255, 255)
	)
	local score = makeLabel(top, "Score", "000000", UDim2.new(0.38, 0, 1, 0), UDim2.new(0.28, 0, 0, 0), 20, pacman)
	score.TextXAlignment = Enum.TextXAlignment.Center
	local best = makeLabel(
		top,
		"HighScoreTitle",
		"HIGH SCORE",
		UDim2.new(0.32, -14, 1, 0),
		UDim2.new(0.66, 0, 0, 0),
		12,
		Color3.fromRGB(116, 220, 255)
	)
	best.TextXAlignment = Enum.TextXAlignment.Right
	self.ScoreLabel = score

	local livesPanel = Instance.new("Frame")
	livesPanel.Name = "LivesPanel"
	livesPanel.AnchorPoint = Vector2.new(0, 1)
	livesPanel.Position = UDim2.new(0, 16, 1, -14)
	livesPanel.Size = UDim2.new(0, 190, 0, 38)
	livesPanel.BackgroundTransparency = 1
	livesPanel.Parent = gui
	makeLabel(
		livesPanel,
		"LivesTitle",
		"LIVES",
		UDim2.new(0, 75, 1, 0),
		UDim2.new(0, 0, 0, 0),
		13,
		Color3.fromRGB(255, 255, 255)
	)
	local lives = makeLabel(livesPanel, "Lives", "", UDim2.new(1, -76, 1, 0), UDim2.new(0, 76, 0, 0), 22, pacman)
	lives.TextXAlignment = Enum.TextXAlignment.Left
	self.LivesLabel = lives

	local overlay = Instance.new("Frame")
	overlay.Name = "StatusOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = background
	overlay.BackgroundTransparency = 0.18
	overlay.Visible = false
	overlay.ZIndex = 5
	overlay.Parent = gui
	local card = Instance.new("Frame")
	card.Name = "StatusCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.new(0.82, 0, 0, 160)
	card.BackgroundColor3 = background
	card.BorderSizePixel = 0
	card.ZIndex = 6
	card.Parent = overlay
	local cardConstraint = Instance.new("UISizeConstraint")
	cardConstraint.MinSize = Vector2.new(280, 160)
	cardConstraint.MaxSize = Vector2.new(560, 160)
	cardConstraint.Parent = card
	local cardStroke = Instance.new("UIStroke")
	cardStroke.Color = maze
	cardStroke.Thickness = 3
	cardStroke.Parent = card
	local title =
		makeLabel(card, "StatusTitle", "PAUSED", UDim2.new(1, -24, 0, 58), UDim2.new(0, 12, 0, 28), 30, pacman)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.ZIndex = 7
	local hint = makeLabel(
		card,
		"StatusHint",
		"PRESS P TO RESUME",
		UDim2.new(1, -24, 0, 34),
		UDim2.new(0, 12, 0, 94),
		13,
		Color3.fromRGB(255, 255, 255)
	)
	hint.TextXAlignment = Enum.TextXAlignment.Center
	hint.ZIndex = 7
	self.Overlay = overlay
	self.StatusTitle = title
	self.StatusHint = hint
	self:RefreshOverlay()
end

function HudView:RefreshOverlay()
	if not self.Overlay then
		return
	end
	self.Overlay.Visible = self.Paused or self.Finished
	if self.Finished then
		self.StatusTitle.Text = self.Won and "MAZE CLEARED!" or "GAME OVER"
		self.StatusTitle.TextColor3 = self.Won and Color3.fromRGB(116, 220, 255) or Color3.fromRGB(255, 92, 122)
		self.StatusHint.Text = "FINAL SCORE  " .. tostring(self.LastScore or 0)
	elseif self.Paused then
		self.StatusTitle.Text = "PAUSED"
		self.StatusTitle.TextColor3 = colorFrom((self.Config.Colors or {}).PacMan, Color3.fromRGB(255, 209, 92))
		self.StatusHint.Text = "PRESS P TO RESUME"
	end
end

function HudView:SetPaused(paused)
	self.Paused = paused == true
	self:RefreshOverlay()
end

function HudView:Update(state)
	if not state then
		return
	end
	local score = firstNumber(state, { "Score", "score" }, 0)
	local lives = firstNumber(state, { "Lives", "lives" }, 0)
	if type(state.Player) == "table" then
		score = firstNumber(state.Player, { "Score", "score" }, score)
		lives = firstNumber(state.Player, { "Lives", "lives" }, lives)
	end
	if self.ScoreLabel then
		self.ScoreLabel.Text = string.format("%06d", math.max(0, math.floor(score)))
	end
	if self.LivesLabel then
		self.LivesLabel.Text = string.rep("●  ", math.clamp(math.floor(lives), 0, 8))
	end

	local status = string.lower(tostring(state.Status or state.Phase or state.phase or ""))
	local finished = state.GameOver == true
		or state.Finished == true
		or status == "gameover"
		or status == "game_over"
		or status == "won"
		or status == "complete"
	if finished and not self.Finished then
		self.Finished = true
		self.Won = state.Won == true or status == "won" or status == "complete"
		self.LastScore = score
		self:RefreshOverlay()
	end
end

function HudView:Destroy()
	if self.Gui then
		self.Gui:Destroy()
		self.Gui = nil
	end
end

return HudView
