-- Sapphire Casino server entry point.
local Remotes = require(script.Parent.Remotes) -- creates ReplicatedStorage.Remotes first
local MapBuilder = require(script.Parent.MapBuilder)
local Economy = require(script.Parent.Economy)
local Slots = require(script.Parent.Slots)
local Blackjack = require(script.Parent.Blackjack)
local Roulette = require(script.Parent.Roulette)
local HorseRacing = require(script.Parent.HorseRacing)
local Leaderboards = require(script.Parent.Leaderboards)
local Shop = require(script.Parent.Shop)
local VIPLounge = require(script.Parent.VIPLounge)

local map = MapBuilder.Build()

Economy.Init()
Slots.Init()
Blackjack.Init()
Roulette.Init()
HorseRacing.Init(map.Track)
Leaderboards.Init(map.Leaderboards)
Shop.Init()
VIPLounge.Init(map.Lounge)

-- One remote for "give me the current state of X"
Remotes.Functions.GetState.OnServerInvoke = function(player: Player, what: any)
	if what == "Race" then
		return HorseRacing.PublicState(player)
	elseif what == "Leaderboards" then
		return Leaderboards.Get()
	end
	return nil
end

print("[Sapphire Casino] Doors are open.")
