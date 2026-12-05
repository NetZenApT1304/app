-- Creates every RemoteEvent / RemoteFunction the client talks to.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FUNCTIONS = { "SlotsSpin", "Blackjack", "RouletteSpin", "RaceBet", "ClaimBonus", "GetState", "Shop", "Poker", "PvP", "Plinko", "HiLo", "Mines" }
local EVENTS = { "Notify", "RaceState", "RaceProgress", "PvPEvent" }

local folder = Instance.new("Folder")
folder.Name = "Remotes"

local Remotes = {
	Functions = {} :: { [string]: RemoteFunction },
	Events = {} :: { [string]: RemoteEvent },
}

for _, name in FUNCTIONS do
	local rf = Instance.new("RemoteFunction")
	rf.Name = name
	rf.Parent = folder
	Remotes.Functions[name] = rf
end

for _, name in EVENTS do
	local re = Instance.new("RemoteEvent")
	re.Name = name
	re.Parent = folder
	Remotes.Events[name] = re
end

folder.Parent = ReplicatedStorage

-- Show a toast message to one player. kind: "info" | "win" | "error"
function Remotes.Toast(player: Player, text: string, kind: string?)
	Remotes.Events.Notify:FireClient(player, text, kind or "info")
end

return Remotes
