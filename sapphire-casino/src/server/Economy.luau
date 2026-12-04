-- Chip balances: loading, saving, debiting and crediting.
-- Every game goes through TryDebit / Credit, so balances never go negative
-- and the client never decides how many chips anyone has.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local Remotes = require(script.Parent.Remotes)
local Leaderboards = require(script.Parent.Leaderboards)

type Profile = {
	Chips: number,
	LastDaily: number,
	LastRefill: number,
	LastVIPDaily: number,
	BiggestWin: number,
	Owned: { [string]: boolean }, -- shop item ids
	Equipped: { [string]: string }, -- category -> item id
	Loaded: boolean, -- false if the DataStore failed: we must not overwrite their save
}

local Economy = {}

local profiles: { [Player]: Profile } = {}

-- Fires (player) once a player's profile has loaded.
local loadedEvent = Instance.new("BindableEvent")
Economy.Loaded = loadedEvent.Event

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[Sapphire] DataStore unavailable, chips will not save:", result)
	end
end

local function key(player: Player): string
	return "player_" .. player.UserId
end

local function syncLeaderstats(player: Player)
	local profile = profiles[player]
	local stats = player:FindFirstChild("leaderstats")
	if profile and stats then
		local chips = stats:FindFirstChild("Chips") :: IntValue?
		if chips then
			chips.Value = profile.Chips
		end
		local best = stats:FindFirstChild("Biggest Win") :: IntValue?
		if best then
			best.Value = profile.BiggestWin
		end
	end
	if profile then
		player:SetAttribute("Chips", profile.Chips)
		player:SetAttribute("BiggestWin", profile.BiggestWin)
		player:SetAttribute("VIP", profile.Owned[Config.VIP.PassId] == true)
	end
end

local function load(player: Player)
	local profile: Profile = {
		Chips = Config.StartingChips,
		LastDaily = 0,
		LastRefill = 0,
		LastVIPDaily = 0,
		BiggestWin = 0,
		Owned = {},
		Equipped = {},
		Loaded = store == nil, -- no store at all (e.g. Studio without API access): play locally
	}

	if store then
		local ok, data = false, nil
		for attempt = 1, 3 do
			ok, data = pcall(function()
				return (store :: DataStore):GetAsync(key(player))
			end)
			if ok then
				break
			end
			task.wait(attempt)
		end
		if ok then
			profile.Loaded = true
			if type(data) == "table" then
				profile.Chips = tonumber(data.Chips) or profile.Chips
				profile.LastDaily = tonumber(data.LastDaily) or 0
				profile.LastRefill = tonumber(data.LastRefill) or 0
				profile.LastVIPDaily = tonumber(data.LastVIPDaily) or 0
				profile.BiggestWin = tonumber(data.BiggestWin) or 0
				if type(data.Owned) == "table" then
					for id, owned in data.Owned do
						if type(id) == "string" and owned == true then
							profile.Owned[id] = true
						end
					end
				end
				if type(data.Equipped) == "table" then
					for category, id in data.Equipped do
						if type(category) == "string" and type(id) == "string" and profile.Owned[id] then
							profile.Equipped[category] = id
						end
					end
				end
			end
		else
			warn("[Sapphire] Could not load data for", player.Name, data)
			Remotes.Toast(player, "Couldn't load your saved chips. Progress this session won't be saved.", "error")
		end
	end

	profiles[player] = profile

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local chips = Instance.new("IntValue")
	chips.Name = "Chips"
	chips.Parent = leaderstats
	local best = Instance.new("IntValue")
	best.Name = "Biggest Win"
	best.Parent = leaderstats
	leaderstats.Parent = player

	syncLeaderstats(player)
	loadedEvent:Fire(player)
end

local function save(player: Player)
	local profile = profiles[player]
	if not profile or not store or not profile.Loaded then
		return
	end
	local data = {
		Chips = profile.Chips,
		LastDaily = profile.LastDaily,
		LastRefill = profile.LastRefill,
		LastVIPDaily = profile.LastVIPDaily,
		BiggestWin = profile.BiggestWin,
		Owned = profile.Owned,
		Equipped = profile.Equipped,
	}
	local ok, err = pcall(function()
		(store :: DataStore):SetAsync(key(player), data, { player.UserId })
	end)
	if not ok then
		warn("[Sapphire] Save failed for", player.Name, err)
	end
	Leaderboards.Submit(player, data.Chips, data.BiggestWin)
end

function Economy.Get(player: Player): number
	local profile = profiles[player]
	return if profile then profile.Chips else 0
end

function Economy.IsReady(player: Player): boolean
	return profiles[player] ~= nil
end

-- Shop inventory ------------------------------------------------------------

function Economy.Owns(player: Player, itemId: string): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.Owned[itemId] == true
end

function Economy.Grant(player: Player, itemId: string)
	local profile = profiles[player]
	if profile then
		profile.Owned[itemId] = true
		syncLeaderstats(player) -- updates the VIP attribute if this was the pass
	end
end

function Economy.IsVIP(player: Player): boolean
	return Economy.Owns(player, Config.VIP.PassId)
end

-- A copy of what the player owns and has equipped.
function Economy.GetInventory(player: Player): ({ [string]: boolean }, { [string]: string })
	local profile = profiles[player]
	if not profile then
		return {}, {}
	end
	return table.clone(profile.Owned), table.clone(profile.Equipped)
end

-- Equip an owned item in a category, or pass nil to take that category off.
function Economy.SetEquipped(player: Player, category: string, itemId: string?)
	local profile = profiles[player]
	if profile then
		profile.Equipped[category] = itemId
	end
end

-- Returns a whole-number bet, or nil if the value isn't a valid bet.
function Economy.CleanBet(value: any, min: number, max: number): number?
	if type(value) ~= "number" or value ~= value then -- NaN check
		return nil
	end
	local n = math.floor(value)
	if n < min or n > max then
		return nil
	end
	return n
end

function Economy.TryDebit(player: Player, amount: number): boolean
	local profile = profiles[player]
	if not profile or amount <= 0 or profile.Chips < amount then
		return false
	end
	profile.Chips -= amount
	syncLeaderstats(player)
	return true
end

function Economy.Credit(player: Player, amount: number)
	local profile = profiles[player]
	if not profile or amount <= 0 then
		return
	end
	profile.Chips += math.floor(amount)
	syncLeaderstats(player)
end

-- Call with the total paid back on a winning bet (stake included) and the stake.
function Economy.RecordWin(player: Player, payout: number, stake: number)
	local profile = profiles[player]
	local profit = payout - stake
	if profile and profit > profile.BiggestWin then
		profile.BiggestWin = profit
		syncLeaderstats(player)
	end
end

-- kind: "Daily" or "Refill"
function Economy.Claim(player: Player, kind: string): (boolean, string)
	local profile = profiles[player]
	if not profile then
		return false, "Still loading..."
	end
	local now = os.time()
	if kind == "Daily" then
		local wait = profile.LastDaily + Config.DailyBonusCooldown - now
		if wait > 0 then
			return false, string.format("Daily bonus ready in %dh %dm", wait // 3600, (wait % 3600) // 60)
		end
		profile.LastDaily = now
		Economy.Credit(player, Config.DailyBonus)
		return true, "Daily bonus: +" .. Util.FormatChips(Config.DailyBonus) .. " chips!"
	elseif kind == "VIPDaily" then
		if not profile.Owned[Config.VIP.PassId] then
			return false, "The VIP bar is for VIP Lounge Pass holders."
		end
		local wait = profile.LastVIPDaily + Config.VIP.DailyBonusCooldown - now
		if wait > 0 then
			return false, string.format("Your next VIP drink is ready in %dh %dm", wait // 3600, (wait % 3600) // 60)
		end
		profile.LastVIPDaily = now
		Economy.Credit(player, Config.VIP.DailyBonus)
		return true, "🍸 Cheers, VIP! +" .. Util.FormatChips(Config.VIP.DailyBonus) .. " chips."
	elseif kind == "Refill" then
		if profile.Chips >= Config.BrokeRefillBelow then
			return false, "Refills are only for players under " .. Config.BrokeRefillBelow .. " chips."
		end
		local wait = profile.LastRefill + Config.BrokeRefillCooldown - now
		if wait > 0 then
			return false, string.format("Next refill in %dm %ds", wait // 60, wait % 60)
		end
		profile.LastRefill = now
		Economy.Credit(player, Config.BrokeRefillAmount)
		return true, "The house spots you " .. Config.BrokeRefillAmount .. " chips. Good luck!"
	end
	return false, "Unknown bonus"
end

function Economy.Init()
	Players.PlayerAdded:Connect(load)
	for _, p in Players:GetPlayers() do
		task.spawn(load, p)
	end

	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
	end)

	game:BindToClose(function()
		for _, p in Players:GetPlayers() do
			task.spawn(save, p)
		end
		task.wait(3)
	end)

	task.spawn(function()
		while true do
			task.wait(Config.AutosaveInterval)
			for _, p in Players:GetPlayers() do
				task.spawn(save, p)
			end
		end
	end)

	Remotes.Functions.ClaimBonus.OnServerInvoke = function(player, kind)
		if type(kind) ~= "string" then
			return false, "Bad request"
		end
		return Economy.Claim(player, kind)
	end
end

return Economy
