-- Sapphire Nights server entry point. The whole game is played in on-screen
-- menus, so there is no map and players never get an avatar in the world.
local Players = game:GetService("Players")

Players.CharacterAutoLoads = false

local Remotes = require(script.Parent.Remotes) -- creates ReplicatedStorage.Remotes first
local Economy = require(script.Parent.Economy)
local Slots = require(script.Parent.Slots)
local Blackjack = require(script.Parent.Blackjack)
local Roulette = require(script.Parent.Roulette)
local Poker = require(script.Parent.Poker)
local PvP = require(script.Parent.PvP)
local Plinko = require(script.Parent.Plinko)
local HiLo = require(script.Parent.HiLo)
local Mines = require(script.Parent.Mines)
local HorseRacing = require(script.Parent.HorseRacing)
local Leaderboards = require(script.Parent.Leaderboards)
local Shop = require(script.Parent.Shop)

Economy.Init()
Slots.Init()
Blackjack.Init()
Roulette.Init()
Poker.Init()
PvP.Init()
Plinko.Init()
HiLo.Init()
Mines.Init()
HorseRacing.Init()
Leaderboards.Init()
Shop.Init()

-- One remote for "give me the current state of X"
Remotes.Functions.GetState.OnServerInvoke = function(player: Player, what: any)
	if what == "Race" then
		return HorseRacing.PublicState(player)
	elseif what == "Leaderboards" then
		return Leaderboards.Get()
	end
	return nil
end

print("[Sapphire Nights] Doors are open.")
