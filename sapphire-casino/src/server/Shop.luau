-- The Sapphire Boutique: buy cosmetics with chips and equip them. Everything
-- is on-screen: a title next to your name, the back of your cards, and the
-- felt on your tables. Purchases are saved with the rest of the player's data
-- in Economy; what's equipped is mirrored into player attributes
-- (TitleId, CardBack, Felt) so every client can draw it.
local MarketplaceService = game:GetService("MarketplaceService")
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
	if item.Exclusive then
		return fail("That one is bought with Robux") -- the client shows the Game Pass prompt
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

-- Exclusive (Robux) items --------------------------------------------------
-- Ownership comes from Roblox Game Passes. Owned passes are also recorded in
-- the player's save so they show up instantly next time.

local byPass: { [number]: any } = {}
for _, item in Config.Shop.Items do
	if item.Exclusive and type(item.GamePassId) == "number" and item.GamePassId > 0 then
		byPass[item.GamePassId] = item
	end
end

local function ownsPass(player: Player, passId: number): boolean
	local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
	return ok and owns == true
end

local function grantExclusive(player: Player, item, equip: boolean)
	if not Economy.Owns(player, item.Id) then
		Economy.Grant(player, item.Id)
	end
	if equip then
		Economy.SetEquipped(player, item.Category, item.Id)
		Shop.Apply(player)
	end
end

local function syncPasses(player: Player)
	for passId, item in byPass do
		if not Economy.Owns(player, item.Id) and ownsPass(player, passId) then
			grantExclusive(player, item, false)
		end
	end
end

function Shop.Init()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		local item = byPass[passId]
		if purchased and item and Economy.IsReady(player) and ownsPass(player, passId) then
			grantExclusive(player, item, true)
			Remotes.Toast(player, "Thanks! " .. item.Name .. " is yours and equipped.", "win")
		end
	end)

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

	-- Show saved cosmetics as soon as the player's inventory has loaded,
	-- then pick up any Game Passes bought outside the game.
	local function ready(player: Player)
		Shop.Apply(player)
		task.spawn(syncPasses, player)
	end
	Economy.Loaded:Connect(ready)
	for _, p in Players:GetPlayers() do
		if Economy.IsReady(p) then
			ready(p)
		end
	end
end

return Shop
