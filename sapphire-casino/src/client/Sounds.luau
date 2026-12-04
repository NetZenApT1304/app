-- Plays the casino's sound effects (all on the client, so each player only
-- hears their own game, plus the race at the track). IDs live in Config.Sounds.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)

local Sounds = {}

local muted = false
local music: Sound? = nil
local rng = Random.new()

local function make(name: string, speed: number?): Sound?
	local def = Config.Sounds[name]
	if not def or def.Id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = def.Id
	s.Volume = def.Volume or 0.5
	-- A little random pitch keeps repeated sounds from feeling robotic
	s.PlaybackSpeed = (speed or def.Speed or 1) * rng:NextNumber(0.96, 1.04)
	return s
end

local function playAndClean(s: Sound)
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay(10, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

-- Play a sound for this player only. `speed` overrides the configured pitch.
function Sounds.Play(name: string, speed: number?)
	if muted then
		return
	end
	local s = make(name, speed)
	if s then
		s.Parent = SoundService
		playAndClean(s)
	end
end

-- Play a 3D sound from a part: louder the closer you are.
function Sounds.PlayAt(name: string, part: BasePart?, maxDistance: number?)
	if muted or not part then
		return
	end
	local s = make(name)
	if s then
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 20
		s.RollOffMaxDistance = maxDistance or 160
		s.Parent = part
		playAndClean(s)
	end
end

function Sounds.StartMusic()
	local def = Config.Sounds.Music
	if not def or def.Id == "" or music then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "CasinoMusic"
	s.SoundId = def.Id
	s.Volume = def.Volume or 0.2
	s.Looped = true
	s.Parent = SoundService
	music = s
	if not muted then
		s:Play()
	end
end

function Sounds.SetMuted(value: boolean)
	muted = value
	if music then
		if muted then
			music:Pause()
		else
			music:Resume()
		end
	end
end

function Sounds.IsMuted(): boolean
	return muted
end

-- Load every sound up front so the first spin isn't silent.
function Sounds.Preload()
	local list = {}
	for _, def in Config.Sounds do
		if def.Id ~= "" then
			local s = Instance.new("Sound")
			s.SoundId = def.Id
			table.insert(list, s)
		end
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
		for _, s in list do
			s:Destroy()
		end
	end)
end

return Sounds
