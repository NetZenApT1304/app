-- Sapphire Casino server entry point.
local Remotes = require(script.Parent.Remotes) -- creates ReplicatedStorage.Remotes first
local MapBuilder = require(script.Parent.MapBuilder)
local Economy = require(script.Parent.Economy)
local Slots = require(script.Parent.Slots)
local Blackjack = require(script.Parent.Blackjack)
local Roulette = require(script.Parent.Roulette)
local HorseRacing = require(script.Parent.HorseRacing)

local _ = Remotes
local track = MapBuilder.Build()

Economy.Init()
Slots.Init()
Blackjack.Init()
Roulette.Init()
HorseRacing.Init(track)

print("[Sapphire Casino] Doors are open.")
