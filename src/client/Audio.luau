-- Plays optional project-provided audio and reacts to simulation state changes.
-- Sound assets can be supplied in Config.Audio or as Sounds under SoundService
-- named PacManMusic, PacManPellet, PacManPower, PacManGhost, PacManDeath,
-- PacManWin, and PacManGameOver.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Audio = {}
Audio.__index = Audio

local SOUND_NAMES = {
	Music = "PacManMusic",
	Pellet = "PacManPellet",
	Power = "PacManPower",
	Ghost = "PacManGhost",
	Death = "PacManDeath",
	Win = "PacManWin",
	GameOver = "PacManGameOver",
}

local function firstValue(state, names)
	if type(state) ~= "table" then
		return nil
	end
	for _, name in ipairs(names) do
		if state[name] ~= nil then
			return state[name]
		end
	end
	return nil
end

local function readConfig()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local configModule = shared and shared:FindFirstChild("Config")
	if not configModule then
		return {}
	end
	local ok, config = pcall(require, configModule)
	if ok and type(config) == "table" and type(config.Audio) == "table" then
		return config.Audio
	end
	return {}
end

local function makeSound(key, name, settings)
	local existing = SoundService:FindFirstChild(name)
	if existing and existing:IsA("Sound") then
		return existing, false
	end
	local source = settings[key] or settings[name]
	if typeof(source) == "Instance" and source:IsA("Sound") then
		local clone = source:Clone()
		clone.Name = name
		clone.Parent = SoundService
		return clone, true
	end
	if type(source) == "table" then
		source = source.SoundId or source.Id or source.AssetId
	end
	if type(source) == "number" then
		source = "rbxassetid://" .. tostring(source)
	end
	if type(source) ~= "string" or source == "" then
		return nil, false
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = source
	sound.Parent = SoundService
	return sound, true
end

local function countItems(pellets)
	if type(pellets) == "table" then
		local count = 0
		for _ in pairs(pellets) do
			count += 1
		end
		return count
	end
	if type(pellets) == "number" then
		return pellets
	end
	return nil
end

local function countFrom(state)
	local count = countItems(firstValue(state, { "Pellets", "RemainingPellets", "PelletCount", "pellets" }))
	local powers = countItems(firstValue(state, { "powerPellets", "PowerPellets", "RemainingPowerPellets" }))
	if count == nil and powers == nil then
		return firstValue(state, { "PelletsEaten", "Collected" })
	end
	return (count or 0) + (powers or 0)
end

local function phaseFrom(state)
	return firstValue(state, { "Phase", "Status", "GameState", "phase" })
end

function Audio.new(settings)
	settings = settings or readConfig()
	local self = setmetatable({ Sounds = {}, Owned = {}, Previous = nil }, Audio)
	for key, name in pairs(SOUND_NAMES) do
		local sound, owned = makeSound(key, name, settings)
		self.Sounds[key] = sound
		if sound and owned then
			table.insert(self.Owned, sound)
		end
	end
	return self
end

function Audio:_play(key)
	local sound = self.Sounds[key]
	if sound and sound.Parent then
		if key ~= "Music" then
			sound.TimePosition = 0
		end
		sound:Play()
	end
end

function Audio:Play()
	local music = self.Sounds.Music
	if music and music.Parent then
		music.Looped = true
		if not music.IsPlaying then
			music:Play()
		end
	end
end

function Audio:Update(state)
	if type(state) ~= "table" then
		return
	end
	local snapshot = {
		Pellets = countFrom(state),
		Score = firstValue(state, { "Score", "score" }),
		Lives = firstValue(state, { "Lives", "LifeCount", "lives" }),
		PoweredFor = firstValue(state, { "poweredFor", "PoweredFor" }),
		Powered = firstValue(state, { "Powered", "PowerMode", "PowerActive" }),
		Phase = phaseFrom(state),
	}
	local previous = self.Previous
	if previous then
		if snapshot.Pellets ~= nil and previous.Pellets ~= nil and snapshot.Pellets < previous.Pellets then
			self:_play("Pellet")
		elseif snapshot.Score ~= nil and previous.Score ~= nil and snapshot.Score > previous.Score then
			local delta = snapshot.Score - previous.Score
			local config = firstValue(state, { "config", "Config" })
			local ghostScore = type(config) == "table" and (config.ghostScore or config.GhostScore) or 200
			self:_play(if delta >= ghostScore then "Ghost" else "Pellet")
		end
		if
			(snapshot.PoweredFor ~= nil and previous.PoweredFor ~= nil and snapshot.PoweredFor > previous.PoweredFor)
			or (snapshot.Powered and not previous.Powered)
		then
			self:_play("Power")
		end
		local lostLife = snapshot.Lives ~= nil and previous.Lives ~= nil and snapshot.Lives < previous.Lives
		if lostLife then
			self:_play("Death")
		end
		local phase = string.lower(tostring(snapshot.Phase or ""))
		local oldPhase = string.lower(tostring(previous.Phase or ""))
		if phase ~= oldPhase then
			if string.find(phase, "win", 1, true) or string.find(phase, "clear", 1, true) then
				self:_play("Win")
			elseif string.find(phase, "over", 1, true) then
				self:_play("GameOver")
			elseif not lostLife and (string.find(phase, "dying", 1, true) or string.find(phase, "dead", 1, true)) then
				self:_play("Death")
			end
		end
	end
	self.Previous = snapshot
end

function Audio:Destroy()
	for _, sound in ipairs(self.Owned) do
		if sound.Parent then
			sound:Destroy()
		end
	end
	table.clear(self.Owned)
	table.clear(self.Sounds)
end

return Audio
