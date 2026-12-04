-- The Sapphire Boutique: buy cosmetics with chips and equip them. Everything
-- is on-screen: a title next to your name, the back of your cards, and the
-- felt on your tables. Purchases are saved with the rest of the player's data
-- in Economy; what's equipped is mirrored into player attributes
-- (TitleId, CardBack, Felt) so every client can draw it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Economy = require(script.Parent.Economy)
local Remotes = require(script.Parent.Remotes)

local Shop = {}

-- Which attribute each equippable category is shown through
local ATTRIBUTES = { Title = "TitleId", CardBack = "CardBack", Felt = "Felt" }

-- Mirror the player's equipped cosmetics into attributes.
function Shop.Apply(player: Player)
	local _, equipped = Economy.GetInventory(player)
	for category, attribute in ATTRIBUTES do
		local id = equipped[category]
		local item = id and Config.ShopById[id]
		player:SetAttribute(attribute, if item and item.Category == category then id else nil)
	end
end

local function state(player: Player, message: string?)
	local owned, equipped = Economy.GetInventory(player)
	return { ok = true, owned = owned, equipped = equipped, balance = Economy.Get(player), message = message }
end

local function fail(message: string)
	return { ok = false, message = message }
end

local actions = {}

function actions.List(player: Player)
	return state(player)
end

function actions.Buy(player: Player, id: any)
	local item = type(id) == "string" and Config.ShopById[id]
	if not item then
		return fail("That item doesn't exist")
	end
	if Economy.Owns(player, item.Id) then
		return fail("You already own " .. item.Name)
	end
	if not Economy.TryDebit(player, item.Price) then
		return fail("You need " .. Util.FormatChips(item.Price - Economy.Get(player)) .. " more chips")
	end
	Economy.Grant(player, item.Id)
	if item.Category == "Pass" then
		return state(player, "Welcome to the club! " .. item.Name .. " unlocked.")
	end
	Economy.SetEquipped(player, item.Category, item.Id) -- use it straight away
	Shop.Apply(player)
	return state(player, "Bought " .. item.Name .. "!")
end

function actions.Equip(player: Player, id: any)
	local item = type(id) == "string" and Config.ShopById[id]
	if not item or not Economy.Owns(player, item.Id) then
		return fail("You don't own that")
	end
	if item.Category == "Pass" then
		return fail("Passes are always active")
	end
	Economy.SetEquipped(player, item.Category, item.Id)
	Shop.Apply(player)
	return state(player)
end

function actions.Unequip(player: Player, category: any)
	if type(category) ~= "string" or not ATTRIBUTES[category] then
		return fail("Unknown category")
	end
	Economy.SetEquipped(player, category, nil)
	Shop.Apply(player)
	return state(player)
end

function Shop.Init()
	Remotes.Functions.Shop.OnServerInvoke = function(player: Player, action: any, arg: any)
		if not Economy.IsReady(player) then
			return fail("Still loading...")
		end
		local handler = type(action) == "string" and actions[action]
		if not handler then
			return fail("Unknown action")
		end
		return handler(player, arg)
	end

	-- Show saved cosmetics as soon as the player's inventory has loaded.
	Economy.Loaded:Connect(Shop.Apply)
	for _, p in Players:GetPlayers() do
		if Economy.IsReady(p) then
			Shop.Apply(p)
		end
	end
end

return Shop
